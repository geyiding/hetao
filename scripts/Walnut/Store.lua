-- The old seven-day simulator has its own save. Never import its money into a ranked run.
-- Checked local generations, independent of the TapTap high score.
local G=require("Walnut/GameState")
local M={}
local offline=false
if GetArguments then
    for _,arg in ipairs(GetArguments()) do
        if arg=="-walnut-offline" or arg=="-skip_login" then offline=true end
    end
end
local function account()
    if offline then return "guest" end
    local c=_G.clientCloud
    local id=c and c.userId
    if id and tostring(id):match("^%d+$") and tostring(id)~="0" then return tostring(id) end
    return "guest"
end
M.account=account
local function check(raw)
    local sum=17
    for i=1,#raw do sum=(sum*131+raw:byte(i))%2147483647 end
    return sum
end
local function path(self,n) return "walnut_run_v2_"..self.uid.."_"..n..".json" end
local function migrateLegacyPerk(d)
    -- Old saves may have been paused on the removed "学一手" perk modal.
    -- Recover them cleanly back to the market so players never lose progress.
    local D=require("Walnut/Data")
    for _,s in ipairs({d.run,d.business}) do
        if type(s)=="table" then
            if type(s.perks)=="table" then
                for i=1,#s.perks do s.perks[i]=false end
            end
            if s.stage=="perk" then
                s.stage="market"
                s.offers={}
                s.current=nil
                if not G.closed(s) and (#(s.stock or {})==0) then
                    s.stock=D.basket(s)
                    s.selected=1
                end
                if #(s.shop or {})==0 then s.shop=D.shop(s) end
            end
        end
    end
end
-- Each index is a complete generation. The third name is a spare for
-- interrupted writes; never reuse a slot that could not be interpreted.
local PAGE=48
local lists={"bag","sealed"}
local function readText(name)
    if not fileSystem:FileExists(name) and not fileSystem:FileExists(name) then return nil end
    local f=assert(File(name,FILE_READ))
    assert(f:IsOpen())
    local ok,text=pcall(f.ReadString,f)
    f:Close()
    assert(ok and type(text)=="string" and #text>0,"unreadable file")
    return text
end
local function put(name,text)
    local f=assert(File(name,FILE_WRITE))
    assert(f:IsOpen())
    local ok=pcall(f.WriteString,f,text)
    f:Close()
    assert(ok and readText(name)==text,"readback mismatch")
end
local function partName(self,key,i,slot)
    assert(slot==1 or slot==2 or slot==3 or slot==4)
    return path(self,key.."_"..i.."_"..math.floor(slot))
end
local function hydrate(self,d,cache)
    local pages=assert(d.inventory)
    for _,key in ipairs(lists) do
        local list={}
        for i,ref in ipairs(pages[key]) do
            local name=partName(self,key,i,ref.slot)
            local buf=cache[name]
            if not buf then
                local function validCopy(file)
                    local ok,bytes=pcall(readText,file)
                    if ok and bytes and check(bytes..name)==ref.sum then return bytes end
                end
                local primary=validCopy(name)
                local mirror=validCopy(name..".bak")
                if not primary or not mirror then self.degraded[name]=true end
                buf=assert(primary or mirror,"inventory unavailable")
                cache[name]=buf
            end
            assert(ref.sum==self.sums[name] or self.sums[name]==nil)
            self.sums[name]=ref.sum
            local items=self.decoded[name]
            if not items then
                items=cjson.decode(buf)
                self.decoded[name]=items
            end
            assert(#items==ref.count and #items>0 and #items<=PAGE)
            for _,w in ipairs(items) do list[#list+1]=w end
        end
        assert(#list==pages[key.."Count"])
        d.business[key]=list
    end
    d.inventory=nil
    return pages
end
local function unpackSave(self,raw,cache)
    local x=cjson.decode(raw)
    assert((x.v==2 or x.v==3 or x.v==4 or x.v==5) and x.uid==self.uid and x.rev>0 and x.rev%1==0)
    assert(check(x.payload..x.uid..tostring(math.floor(x.rev)))==x.check)
    local d=cjson.decode(x.payload)
    local pages=x.v>=4 and hydrate(self,d,cache) or nil
    migrateLegacyPerk(d)
    assert(G.valid(d.run) and type(d.best)=="number" and d.best>=0 and d.best<=2147483647 and d.best==math.floor(d.best))
    assert(type(d.prefs)=="table" and type(d.games)=="number" and type(d.history)=="table")
    if x.v>=3 then assert(M.valid(d)) end
    return {data=d,rev=x.rev,sum=x.check,pages=pages}
end
local function latest(self)
    local winner,broken,unknown
    for n=1,3 do
        local name=path(self,n)
        local ok,raw=pcall(readText,name)
        if not ok then
            unknown=true
        elseif raw then
            self.headers[n]=raw
            local valid,x=pcall(unpackSave,self,raw,self.cache)
            if not valid then
                broken=true
                -- A malformed, repeatably truncated packet is kept in place.
                -- A readable header with inaccessible pages, foreign owner or
                -- unsupported version must never be replaced by a fallback.
                local again,second=pcall(readText,name)
                local parsed=pcall(cjson.decode,raw)
                if not again or second~=raw or parsed then unknown=true end
            else
                self.roots[n]={rev=x.rev,pages=x.pages}
                if winner and winner.rev==x.rev and winner.sum~=x.sum then unknown=true end
                if not winner or x.rev>winner.rev then winner=x self.active=n end
            end
        end
    end
    return winner,broken or unknown,unknown
end
local function shallow(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
local function targetSlot(self)
    local oldest
    for _,n in ipairs({2,1,3}) do
        if n~=self.active then
            if not self.headers[n] then return n end
            local slot=self.roots[n]
            if slot and (not oldest or slot.rev<self.roots[oldest].rev) then oldest=n end
        end
    end
    return oldest
end
local function checkBaseline(self)
    for n=1,3 do
        if readText(path(self,n))~=self.headers[n] then
            self.locked=true
            error("revision changed")
        end
    end
end
-- v4 readers concatenate by count, but v4 writers assume fixed offsets
-- for care and rubbing. Keep the old format for regular layouts; any short
-- interior page needs a v5 fence so an older writer will protect the save.
local function version(pages)
    for _,key in ipairs(lists) do
        local refs=pages[key]
        for i=1,#refs-1 do if refs[i].count~=PAGE then return 5 end end
    end
    return 4
end
-- Retain the original boundaries of unaffected pages on
-- removal instead of shifting every later item. Object identity is local
-- to this session; never use the (non-unique) fruit seed as an identifier.
local function partition(list,old,refs)
    local lengths={}
    local cursor=1
    if old and #list>0 then
        local positions
        if #list<#old then
            positions={}
            for j,w in ipairs(list) do positions[w]=j end
        end
        local last=0
        for i,ref in ipairs(refs) do
            if cursor>#list then break end
            last=last+ref.count
            local limit=math.min(cursor+PAGE-1,#list)
            local stop=math.min(limit,last)
            if positions then
                stop=nil
                for j=last,last-ref.count+1,-1 do
                    local pos=positions[old[j]]
                    if pos and pos>=cursor and pos<=limit then stop=pos break end
                end
                -- Borrow from the next page if this one became empty.
                -- Never emit an empty v4 page or skip a live entry.
                if not stop then stop=math.min(limit,cursor+math.floor(((refs[i+1] or ref).count)/2)-1) end
                stop=math.max(cursor,stop)
            end
            -- The tail is the only place new entries are appended.
            if i==#refs then stop=limit end
            lengths[i]=stop-cursor+1
            cursor=stop+1
        end
    end
    while cursor<=#list do
        lengths[#lengths+1]=math.min(PAGE,#list-cursor+1)
        cursor=cursor+PAGE
    end
    return lengths
end
local function snapshot(b)
    local copy={}
    for _,key in ipairs(lists) do
        local a={}
        for i,w in ipairs(b[key]) do a[i]=w end
        copy[key]=a
    end
    return copy
end
local function sameRange(list,first,old,start,count)
    for j=0,count-1 do
        if list[first+j]~=old[start+j] then return false end
    end
    return true
end
local function prepare(self,scope,index)
    local data=shallow(self.data)
    local b=shallow(data.business)
    data.business=b
    local pages={}
    data.inventory=pages
    local previous=self.roots[self.active]
    previous=previous and previous.pages
    local changed=not previous
    for _,key in ipairs(lists) do
        local list=b[key]
        local refs={}
        pages[key],pages[key.."Count"]=refs,#list
        b[key]=nil
        local old=self.members and self.members[key]
        if not old or #old~=#list then changed=true end
        local prev=previous and previous[key]
        local first,start=1,1
        for i,count in ipairs(partition(list,old,prev)) do
            local prior=prev and prev[i]
            local name=prior and partName(self,key,i,prior.slot)
            local last=first+count-1
            local touched=scope=="care" and key=="bag" and index>=first and index<=last
            local same=prior and prior.count==count and sameRange(list,first,old,start,count)
            if not same then changed=true end
            local reuse=scope and not touched and same
            local bytes
            if not reuse then
                local chunk={}
                for j=first,last do
                    if scope then assert(G.validStored(list[j],key=="sealed")) end
                    chunk[#chunk+1]=list[j]
                end
                bytes=cjson.encode(chunk)
                -- After JSON decoding, field iteration order can change. Compare
                -- to that session's encoding, not to the original disk layout.
                reuse=prior and (self.normalized[name] or self.cache[name])==bytes
            end
            first=last+1
            start=start+(prior and prior.count or 0)
            if reuse and self.degraded[name] then
                bytes=self.cache[name]
                reuse=false
            end
            if reuse then
                -- Unmodified pages are immutable and already verified. Both
                -- independent copies must still exist. The index is checked
                -- byte for byte before and after preparing a new generation.
                assert(self.cache[name] and fileSystem:FileExists(name) and fileSystem:FileExists(name..".bak"))
                if not scope and readText(name)~=self.cache[name] and readText(name..".bak")~=self.cache[name] then
                    self.locked=true
                    error("inventory changed")
                end
                refs[i]=prior
            else
                -- Neither a failed write nor a subsequent retry may touch a
                -- page referenced by any still-readable generation.
                local used={}
                for _,root in pairs(self.roots) do
                    local ref=root.pages and root.pages[key][i]
                    if ref then used[ref.slot]=true end
                end
                local slot=1
                while used[slot] do slot=slot+1 end
                name=partName(self,key,i,slot)
                put(name,bytes)
                put(name..".bak",bytes)
                self.degraded[name]=nil
                self.cache[name]=bytes
                self.normalized[name]=nil
                refs[i]={slot=slot,count=count,sum=check(bytes..name)}
            end
        end
        assert(first==#list+1,"incomplete inventory")
    end
    return data,pages,changed
end
local function valid(d,scoped)
    if not (d.run and not d.run.business and G.valid(d.run) and d.business and d.business.business==true and G.valid(d.business,scoped)) then return false end
    if type(d.tickets)~="table" or type(d.daily)~="table" then return false end
    if d.bestProfit~=nil and (type(d.bestProfit)~="number" or d.bestProfit%1~=0 or math.abs(d.bestProfit)>2147483647) then return false end
    if d.daily.day~=nil then
        if type(d.daily.day)~="string" or not d.daily.day:match("^%d%d%d%d%d%d%d%d$") or
            type(d.daily.profit)~="number" or d.daily.profit%1~=0 or d.daily.profit< -2147483647 or
            d.daily.profit>2147483647 then return false end
    end
    for day,status in pairs(d.tickets) do
        if type(day)~="string" or not day:match("^d%d%d%d%d%d%d%d%d$") or status~="ready" then return false end
    end
    if d.pending then
        local n=0
        for _,w in ipairs(d.business.bag) do if w.reserved==d.pending.token and not w.b then n=n+1 end end
        if n~=1 or type(d.pending.token)~="string" or d.tickets[d.pending.day]~="ready" then return false end
    end
    return true
end
function M.valid(d) return valid(d,false) end
function M.upgrade(d,seed)
    -- Older runs, including a half-opened fruit, remain resumable in the arena.
    if not d.business then
        d.business=G.new((seed+64123)%2147483647,true)
        d.tickets,d.daily={},{}
        d.started=d.run.stage~="end" and (d.run.opened>0 or d.run.paid>0)
    end
    -- Only the last completed run and daily net have trustworthy capital
    -- information in legacy saves. Keep older gross history explicitly gross.
    if d.bestProfit==nil then
        d.bestProfit=d.daily.profit
        if d.run.stage=="end" and d.run.profit then
            local net=d.run.profit
            d.bestProfit=math.max(d.bestProfit or net,net)
            if d.history[1] and d.history[1].score==d.run.final then
                d.history[1].capital=G.baseCapital(d.run)
                d.history[1].profit=net
            end
        end
    end
    -- Only refresh unsold offers. An already paid-for piece retains its original
    -- contract value; the guide explicitly shows its appraisal at the new rate.
    local shape=require("Walnut/Shape")
    for _,s in ipairs({d.business,d.run}) do
        s.sealed=s.sealed or {}
        for _,w in ipairs(s.stock) do
            shape.set(w)
            w.stallEvent=w.stallEvent or s.event
        end
        for _,w in ipairs(s.shop) do
            local previous=w.value
            shape.set(w)
            if previous~=w.value then
                w.cost=math.max(1,math.floor(w.value*w.cost/math.max(1,previous)+.5))
            end
        end
    end
    return d
end
function M.cardCount(d)
    local n,first=0,nil
    for date,state in pairs(d.tickets) do
        if state=="ready" then n=n+1 if not first or date<first then first=date end end
    end
    return n,first
end
function M.open(seed)
    local self=setmetatable({uid=account(),rev=0,seed=seed,headers={},roots={},cache={},normalized={},sums={},degraded={},decoded={}},{__index=M})
    local d,bad,unknown=latest(self)
    if d and d.pages then
        self.members=snapshot(d.data.business)
        for _,key in ipairs(lists) do
            for i,ref in ipairs(d.pages[key]) do
                local name=partName(self,key,i,ref.slot)
                local ok,packed=pcall(cjson.encode,self.decoded[name])
                if not ok then unknown=true
                elseif packed~=self.cache[name] then self.normalized[name]=packed end
            end
        end
    end
    self.decoded,self.sums=nil,nil
    if d then self.data,self.rev,self.sum=d.data,d.rev,d.sum end
    self.recovered=(bad or next(self.degraded)~=nil) and d~=nil
    self.locked=unknown or (bad and not d) or not targetSlot(self)
    self.data=self.data or {run=G.new(seed),prefs={sound=true,music=true},best=0,games=0,history={}}
    M.upgrade(self.data,seed)
    self.status=self.locked and "本机存档待核实，已保护，请重新进入" or self.recovered and "已从可用副本恢复" or "交易后保存在本机"
    return self
end
function M:commit(scope,index)
    if self.locked or self.uid~=account() then return false end
    local start=os.clock and os.clock()
    local target=targetSlot(self)
    local writing=false
    local ok=pcall(function()
        local known=scope=="arena" or scope=="rub" or scope=="inventory" or
            (scope=="care" and type(index)=="number" and index%1==0 and index>=1 and index<=#self.data.business.bag)
        if self.dirty or not known or not self.members then scope=nil end
        assert(target and valid(self.data,scope~=nil))
        checkBaseline(self)
        local snap,pages,changed=prepare(self,scope,index)
        local members=changed and snapshot(self.data.business) or self.members
        local rev=self.rev+1
        local raw=cjson.encode(snap)
        local packet={v=version(pages),uid=self.uid,rev=rev,payload=raw,check=check(raw..self.uid..tostring(rev))}
        local bytes=cjson.encode(packet)
        checkBaseline(self)
        assert(self.uid==account())
        writing=true
        put(path(self,target),bytes)
        self.members=members
        self.headers[target]=bytes
        self.roots[target]={rev=rev,pages=pages}
        self.active,self.rev,self.sum=target,rev,packet.check
    end)
    if not ok and writing then
        -- A failed acknowledgement may still mean the new index exists.
        -- Never blindly retry across an ambiguous commit.
        local readable,raw=pcall(readText,path(self,target))
        if not readable then self.locked=true
        elseif raw~=self.headers[target] then
            if raw and not pcall(cjson.decode,raw) then
                self.headers[target]=raw
                self.roots[target]=nil
                if not targetSlot(self) then self.locked=true end
            else self.locked=true end
        end
    end
    if ok and start then
        local cost=math.max(0,os.clock()-start)
        self.saveCost=(self.saveCost or cost)*.8+cost*.2
        self.quiet=math.min(.85,math.max(.3,.25+12*self.saveCost))
    end
    self.dirty=not ok
    self.status=ok and "已保存到本机" or self.locked and "存档待核实，已保护，请重新进入" or "本机保存失败，可再试"
    return ok
end
-- Replace the entire local save with a pristine fresh save (keeping only audio/notes prefs).
-- Cloud leaderboard scores remain authoritative on TapTap cloud and resync cleanly on next sync.
function M:reset(seed)
    if self.locked or self.uid~=account() then return false end
    local oldPrefs=self.data and self.data.prefs or {}
    local freshPrefs={sound=oldPrefs.sound~=false,music=oldPrefs.music~=false}
    if oldPrefs.notes~=nil then freshPrefs.notes=oldPrefs.notes end
    if type(oldPrefs.nickname)=="string" and #oldPrefs.nickname>0 then
        freshPrefs.nickname=oldPrefs.nickname
        if oldPrefs.nickPending then freshPrefs.nickPending=true end
    end
    local fresh={
        business=G.new(seed,true),
        run=G.new((seed+64123)%2147483647),
        started=false,
        prefs=freshPrefs,
        best=0,
        bestProfit=nil,
        games=0,
        history={},
        daily={},
        tickets={},
        pending=nil,
    }
    local prev=self.data
    self.data=fresh
    if not self:commit() then
        self.data=prev
        return false
    end
    self.cache,self.normalized={},{}
    self.degraded={}
    return true
end
function M:finish(day)
    local d=self.data
    local run=d.run
    local pending=shallow(d)
    local finished=shallow(run)
    if not G.leave(finished) then return false end
    local score,capital=finished.final,G.baseCapital(finished)
    local profit=score-capital
    pending.run=finished
    pending.started=false
    pending.games=d.games+1
    finished.record=not d.bestProfit or profit>d.bestProfit
    finished.profit,finished.day=profit,day
    if day and (d.daily.day~=day or profit>d.daily.profit) then
        pending.daily={day=day,profit=profit}
        finished.dayRecord=true
    end
    pending.best=math.max(d.best,score) -- legacy gross field, never submitted
    pending.bestProfit=math.max(d.bestProfit or profit,profit)
    pending.history={{score=score,capital=capital,profit=profit,pairs=run.pairs,count=run.opened,day=day}}
    for i=1,math.min(9,#d.history) do pending.history[i+1]=d.history[i] end
    self.data=pending
    local saved=self:commit("arena")
    self.data=d
    if not saved then return false end
    for k,v in pairs(finished) do run[k]=v end
    pending.run=run
    for k,v in pairs(pending) do d[k]=v end
    return true
end
return M
