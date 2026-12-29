-- One player, one best settled total. Unfinished balances are never posted.
local Store=require("Walnut/Store")
local R={key="walnut_exit_v2"}
function R.new(store)
    return setmetatable({store=store,rows={},status="尚未查询",epoch=0},{__index=R})
end
local function safeName(s)
    if type(s)~="string" then return nil end
    s=s:gsub("[%c]","")
    local ok,p=pcall(utf8.offset,s,10)
    return ok and s:sub(1,p and p-1 or -1) or nil
end
function R:sync(show)
    if self.busy then self.wantsList=self.wantsList or show return end
    local st=self.store
    local id=st.uid
    local cloud=_G.clientCloud
    if id=="guest" or not cloud or Store.account()~=id then
        self.status="登录 TapTap 后可查看云榜"
        return
    end
    self.busy,self.time,self.wantsList=true,0,show
    self.epoch=self.epoch+1
    local e=self.epoch
    self.status="正在查询云榜…"
    local function live() return self.epoch==e and Store.account()==id end
    local function fail()
        if not live() then return end
        self.busy=false
        self.epoch=self.epoch+1
        self.status="暂时连不上云榜，可重试"
    end
    local function events(cb)
        return {ok=function(...)
            if live() and not pcall(cb,...) then fail() end
        end,error=fail,timeout=fail}
    end
    local function done()
        if not live() then return end
        self.busy=false
        self.status="已同步个人最高身家"
        if not st.locked and not st.dirty and st.data.best<=2147483647 and st.data.best>(self.remote or 0) then self:sync(self.wantsList) end
    end
    local function fetch()
        if not self.wantsList then done() return end
        cloud:GetRankList(R.key,0,30,events(function(list)
            assert(type(list)=="table")
            local rows,ids={},{}
            for i,row in ipairs(list) do
                local me=tostring(row.userId)==id
                local score=row.iscore and row.iscore[R.key]
                if type(score)=="number" and score>=0 then
                    rows[#rows+1]={score=score,me=me,id=tostring(row.userId),name=me and "我" or "核友"}
                    ids[#ids+1]=row.userId
                end
            end
            self.rows=rows
            if #ids>0 and GetUserNickname then
                pcall(GetUserNickname,{userIds=ids,onSuccess=function(info)
                    if not live() then return end
                    local names={}
                    for _,v in ipairs(info or {}) do names[tostring(v.userId)]=safeName(v.nickname) end
                    for _,v in ipairs(rows) do if not v.me then v.name=names[v.id] or v.name end end
                end,onError=function() end})
            end
            done()
        end))
    end
    local ok=pcall(function()
        cloud:GetUserRank(cloud.userId,R.key,events(function(rank,score)
            self.mine=rank
            if rank~=nil then assert(type(score)=="number") end
            self.remote=score or 0
            local best=math.floor(st.data.best)
            if best>self.remote and best<=2147483647 and not st.locked and not st.dirty then
                cloud:SetInt(R.key,best,events(function()
                    self.remote=best
                    self.mine=nil
                    if self.wantsList then
                        cloud:GetUserRank(cloud.userId,R.key,events(function(pos) self.mine=pos fetch() end))
                    else done() end
                end))
            else fetch() end
        end))
    end)
    if not ok then fail() end
end
function R:update(dt)
    if not self.busy then return end
    self.time=self.time+dt
    if self.time>=10 or self.store.uid~=Store.account() then
        self.epoch=self.epoch+1
        self.busy=false
        self.status="云榜查询超时，可重试"
    end
end
return R