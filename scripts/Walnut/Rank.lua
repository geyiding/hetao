-- Daily keys close at Beijing midnight. A higher settled run replaces the previous
-- score on each board independently. Encoding reserves zero for no score.
local Store=require("Walnut/Store")
local Game=require("Walnut/GameState")
local R={allKey="walnut_profit_v3",bookKey="walnut_season_v3",nameKey="walnut_nick_v1",offset=Game.LEGACY_START+1}
function R.day(uid)
    local sec
    if uid=="guest" then sec=os.time()
    elseif common and common.get_server_time then
        local ok,t=pcall(common.get_server_time)
        if ok then sec=t end
    end
    if type(sec)=="number" and sec>0 then return os.date("!%Y%m%d",sec+28800) end
end
function R.dailyKey(day) return "walnut_d_"..day end
function R.new(st)
    return setmetatable({store=st,rows={},status="尚未查询",epoch=0,tab="daily",dayId=R.day(st.uid),clock=0},{__index=R})
end
local function score(x)
    if x==nil or x==0 then return nil end
    assert(type(x)=="number" and x>=1 and x<=2147483647 and x%1==0)
    return x-R.offset
end
local function higher(a,b)
    if not a then return b end
    if not b then return a end
    return math.max(a,b)
end
function R:best(which)
    local d=self.store.data
    if which=="total" then
        return higher(self.all,d.bestProfit)
    end
    return higher(self.today,self.dayId and self.dayId==d.daily.day and d.daily.profit or nil)
end
local function trimSpaces(s)
    local prev
    repeat
        prev=s
        s=s:gsub("^%s+",""):gsub("%s+$",""):gsub("^\u{3000}+",""):gsub("\u{3000}+$","")
    until s==prev
    return s
end
local function name(s,maxChars)
    if type(s)~="string" then return nil end
    s=trimSpaces(s:gsub("[%c]",""))
    if #s==0 then return nil end
    local okLen,len=pcall(utf8.len,s)
    if not okLen or not len or len<=0 then return nil end
    local limit=maxChars or 9
    if len<=limit then return s end
    local ok,p=pcall(utf8.offset,s,limit+1)
    return ok and p and s:sub(1,p-1) or nil
end
R.cleanName=name
function R:myNickname()
    local d=self.store and self.store.data
    return d and d.prefs and name(d.prefs.nickname,8) or nil
end
function R:displayName()
    local custom=self:myNickname()
    if custom then return custom,true end
    if self.tapName then return self.tapName,false end
    return "核友（默认）",false
end
function R:applyLocalNameToRows(nick)
    if not nick then return end
    for _,row in ipairs(self.rows or {}) do
        if row.me then
            row.name=nick
            row.hasCustom=true
        end
    end
end
function R:fetchSelfTapName()
    if self.tapName or self.tapQueried then return end
    local st=self.store
    local id=st and st.uid
    local c=_G.clientCloud
    if not id or id=="guest" or not c or not GetUserNickname or Store.account()~=id then return end
    self.tapQueried=true
    pcall(GetUserNickname,{
        userIds={c.userId},
        onSuccess=function(items)
            if Store.account()~=id then return end
            for _,v in ipairs(items or {}) do
                if tostring(v.userId)==id then
                    local clean=name(v.nickname)
                    if clean then self.tapName=clean end
                    break
                end
            end
        end,
        onError=function() self.tapQueried=false end,
    })
end
function R:saveNickname(nick,onDone)
    local st=self.store
    local d,id=st.data,st.uid
    self:applyLocalNameToRows(nick)
    local c=_G.clientCloud
    if id=="guest" or not c or Store.account()~=id then
        if onDone then onDone(false) end
        return
    end
    local done=false
    local function finish(ok)
        if done then return end
        done=true
        if ok and Store.account()==id and d.prefs.nickname==nick and d.prefs.nickPending then
            d.prefs.nickPending=nil
            if not st.locked then st:commit("rub") end
        end
        if onDone then onDone(ok) end
    end
    local okCall=pcall(function()
        c:Set(R.nameKey,nick,{
            ok=function() finish(true) end,
            error=function() finish(false) end,
            timeout=function() finish(false) end,
        })
    end)
    if not okCall then finish(false) end
end
local function validBook(book,uid)
    assert(type(book)=="table" and book.uid==uid and type(book.entries)=="table")
    for key,v in pairs(book.entries) do
        assert(type(key)=="string" and key:match("^d%d%d%d%d%d%d%d%d$") and type(v)=="string")
    end
    return book
end
-- Persist the choice before requesting redemption. Re-read the same cloud receipt
-- after interruption. The reserved walnut cannot be sold between the two steps.
function R:redeem(i)
    local st=self.store
    local d=st.data
    if self.busy or st.locked or st.dirty or st.uid=="guest" or not R.day(st.uid) or d.pending then return false end
    local _,day=Store.cardCount(d)
    local w=d.business.bag[i]
    if not day or not Game.canCard(w) or w.reserved or d.business.stage~="market" then return false end
    local token=string.format("use_%s_%d_%d_%d",day,w.seed,st.rev,math.random(1,999999999))
    d.pending={day=day,token=token}
    w.reserved=token
    if not st:commit() then
        d.pending=nil w.reserved=nil
        return false
    end
    self:sync(false)
    return true
end
function R:sync(show,tab)
    if tab and tab~=self.tab then self.tab=tab self.rows={} self.mine=nil end
    if self.busy then self.again=true self.show=self.show or show return end
    local st=self.store
    local d,id=st.data,st.uid
    local c=_G.clientCloud
    local day=R.day(id)
    if self.dayId~=day then self.rows={} self.mine=nil self.today=nil self.dayId=day end
    if id=="guest" or not c or Store.account()~=id then self.status="本地试玩不参与云榜" return end
    if not day then self.status="等待服务器校时" return end
    if st.locked or st.dirty then self.status="请先保存，再同步" return end
    local daily=R.dailyKey(day)
    local key=self.tab=="total" and R.allKey or daily
    self.busy,self.time,self.show,self.again=true,0,show,false
    self.epoch=self.epoch+1
    local e=self.epoch
    self.status="正在同步成绩…"
    local function live()
        return self.busy and self.epoch==e and Store.account()==id
    end
    local function fail()
        if not live() then return end
        self.busy=false
        self.status=d.pending and "配对待核实，点此重试" or "云榜暂不可用，请重试"
        self.failed=true
    end
    local function events(cb)
        local used=false
        return {ok=function(...)
            if used or not live() then return end
            used=true
            if R.day(id)~=day then self.busy=false self:sync(self.show) return end
            if not pcall(cb,...) then fail() end
        end,error=function() if not used then fail() end end,timeout=function() if not used then fail() end end}
    end
    local localOnly=false
    local function done()
        self.status=localOnly and "超出榜单范围的净亏已记在本机" or "已同步云榜"
        self.busy,self.failed=false,false
        if self.again then self:sync(self.show) end
    end
    local function ranks()
        if self.again or not self.show then done() return end
        c:GetUserRank(c.userId,key,events(function(pos)
            self.mine=pos
            c:GetRankList(key,0,30,events(function(list)
                assert(type(list)=="table")
                local rows,ids={},{}
                local myNick=self:myNickname()
                for _,v in ipairs(list) do
                    local n=score(v.iscore and v.iscore[key])
                    if n then
                        local me=tostring(v.userId)==id
                        local custom=name(v.score and v.score[R.nameKey])
                        if me and myNick then custom=myNick end
                        local display=custom or (me and (self.tapName or "我") or "核友")
                        rows[#rows+1]={id=tostring(v.userId),score=n,me=me,name=display,hasCustom=custom~=nil}
                        if not custom then ids[#ids+1]=v.userId end
                    end
                end
                if self.again then done() return end
                self.rows=rows
                if #ids>0 and GetUserNickname then
                    pcall(GetUserNickname,{userIds=ids,onSuccess=function(items)
                        if self.epoch~=e or Store.account()~=id then return end
                        local names={}
                        for _,v in ipairs(items or {}) do
                            local clean=name(v.nickname)
                            if clean then
                                local uidStr=tostring(v.userId)
                                names[uidStr]=clean
                                if uidStr==id then self.tapName=clean end
                            end
                        end
                        for _,v in ipairs(rows) do
                            if not v.hasCustom and names[v.id] then
                                v.name=names[v.id]
                            end
                        end
                    end,onError=function() end})
                end
                done()
            end),R.nameKey)
        end))
    end
    local function apply(book,nickDownload,nickConfirmed)
        if not live() or st.dirty or st.locked then fail() return end
        local cards,changed={},false
        local reward,paired,conflict=false,nil,false
        for k,state in pairs(book.entries) do
            if state=="ready" then
                cards[k]="ready"
                if not d.tickets[k] then reward=true changed=true end
            end
        end
        local p=d.pending
        local reserved
        if p then
            local receipt=book.entries[p.day]
            assert(receipt and receipt~="check")
            if receipt==p.token then
                paired=assert(Game.applyTicket(d.business,p.token))
            else
                for _,w in ipairs(d.business.bag) do if w.reserved==p.token then reserved=w w.reserved=nil end end
                if receipt=="ready" then
                    assert(reserved and not Game.canCard(reserved))
                else conflict=true end
            end
            d.pending=nil changed=true
        end
        for k in pairs(d.tickets) do if not cards[k] then changed=true end end
        local old=d.tickets
        local oldNick,oldPending=d.prefs.nickname,d.prefs.nickPending
        d.tickets=cards
        if nickConfirmed and d.prefs.nickname==nickConfirmed and d.prefs.nickPending then
            d.prefs.nickPending=nil
            changed=true
        end
        if nickDownload and not d.prefs.nickPending and d.prefs.nickname~=nickDownload then
            d.prefs.nickname=nickDownload
            changed=true
        end
        if changed and not st:commit() then
            -- Keep the original reservation retriable when the cloud receipt has
            -- arrived but the local pair could not be written.
            d.pending,d.tickets=p,old
            d.prefs.nickname,d.prefs.nickPending=oldNick,oldPending
            if reserved then reserved.reserved=p.token end
            if paired then
                local original=d.business.bag[paired].a
                original.reserved=p.token
                d.business.bag[paired]=original
                d.business.pairs=d.business.pairs-1
            end
            fail() return
        end
        if reward then self.reward=true end
        if paired then self.paired=paired end
        if conflict then self.conflict=true end
        ranks()
    end
    local function merge(values,ints)
        assert(type(values)=="table" and type(ints)=="table")
        local remote=values[R.bookKey]
        if not remote then
            assert(not next(d.tickets) and not d.pending and not ints[R.allKey] and not ints[daily])
            remote={uid=id,entries={}}
        end
        local book=validBook(remote,id)
        local entries=book.entries
        local oldDay,oldAll=score(ints[daily]),score(ints[R.allKey])
        -- Sync player-customized leaderboard nickname between local prefs and cloud.
        local localNick=name(d.prefs.nickname,8)
        local remoteNick=name(values[R.nameKey],8)
        local nickUpload,nickDownload,nickClearPending=nil,nil,nil
        if d.prefs.nickPending and localNick then
            if localNick~=remoteNick then nickUpload=localNick else nickClearPending=localNick end
        elseif remoteNick and remoteNick~=localNick then
            nickDownload=remoteNick
        elseif localNick and not remoteNick then
            nickUpload=localNick
        end
        -- Historical v2 scores were gross exit funds, with the same 1,000 entry.
        local legacy=ints.walnut_exit_v2
        -- Zero means no entry on the existing positive-integer boards.
        -- Keep unrepresentable losses locally without inflating their rank.
        local function eligible(net)
            if net and (net+R.offset<1 or net+R.offset>2147483647) then
                localOnly=true
                return nil
            end
            return net
        end
        local today=higher(oldDay,eligible(d.daily.day==day and d.daily.profit or nil))
        local all=higher(oldAll,higher(today,eligible(d.bestProfit)))
        if legacy and legacy>0 then all=higher(all,legacy-Game.LEGACY_START) end
        local dateKey="d"..day
        local changed=false
        if today and entries[dateKey]==nil then entries[dateKey]="check" changed=true end
        local pending=d.pending
        if pending then
            assert(entries[pending.day]~=nil)
            local target
            for _,w in ipairs(d.business.bag) do if w.reserved==pending.token then target=w break end end
            assert(target)
            if Game.canCard(target) then
                if entries[pending.day]=="ready" then entries[pending.day]=pending.token changed=true end
            elseif entries[pending.day]==pending.token then
                -- Only roll back our exact, unfulfillable legacy reservation.
                entries[pending.day]="ready"
                changed=true
            end
        end
        local function save()
            if st.locked or st.dirty or R.day(id)~=day then fail() return end
            if not changed and not nickUpload and today==oldDay and all==oldAll then
                self.today,self.all=today,all
                apply(book,nickDownload,nickClearPending) return
            end
            local batch=c:BatchSet()
            batch:Set(R.bookKey,book)
            if nickUpload then batch:Set(R.nameKey,nickUpload) end
            if today~=oldDay then batch:SetInt(daily,math.floor(today+R.offset)) end
            if all~=oldAll then batch:SetInt(R.allKey,math.floor(all+R.offset)) end
            batch:Save("核桃竞技成绩与冠军奖励",events(function()
                c:BatchGet():Key(R.bookKey):Key(daily):Key(R.allKey):Key(R.nameKey):Fetch(events(function(v,n)
                    local verified=validBook(v[R.bookKey],id)
                    assert(not today or score(n[daily])>=today)
                    assert(not all or score(n[R.allKey])>=all)
                    for k,state in pairs(entries) do
                        assert(verified.entries[k]==state or state=="ready" and verified.entries[k]~=nil)
                    end
                    self.today,self.all=score(n[daily]),score(n[R.allKey])
                    local nickConfirmed=(nickUpload and name(v[R.nameKey],8)==nickUpload) and nickUpload or nickClearPending
                    apply(verified,nickDownload,nickConfirmed)
                end))
            end))
        end
        -- Only check days for which this account actually submitted a run.
        local todo={}
        for k,state in pairs(entries) do
            if k<dateKey and state=="check" then todo[#todo+1]=k end
        end
        table.sort(todo)
        local function settle(i)
            local k=todo[i]
            if not k or i>5 then
                if k then self.again=true end
                save() return
            end
            local previous=R.dailyKey(k:sub(2))
            c:GetRankList(previous,0,1,events(function(list)
                local winner=list and list[1]
                if winner and winner.userId and score(winner.iscore and winner.iscore[previous]) then
                    entries[k]=tostring(winner.userId)==id and "ready" or "closed"
                    changed=true
                else
                    -- Empty / still settling. Leave the day pending for the next sync.
                    save() return
                end
                settle(i+1)
            end))
        end
        settle(1)
    end
    if not pcall(function()
        c:BatchGet():Key(R.bookKey):Key(daily):Key(R.allKey):Key("walnut_exit_v2"):Key(R.nameKey):Fetch(events(merge))
    end) then fail() end
end
function R:update(dt)
    self.clock=self.clock+dt
    if self.busy then
        self.time=self.time+dt
        if self.time>=10 or self.store.uid~=Store.account() then
            self.busy=false self.epoch=self.epoch+1 self.failed=true self.status="同步超时，请重试"
        end
    end
    if self.clock>=1 then
        self.clock=0
        if self.dayId~=R.day(self.store.uid) then
            self.epoch=self.epoch+1 self.busy=false self:sync(self.show)
        end
    end
end
return R
