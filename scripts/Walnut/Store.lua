-- The old seven-day simulator has its own save. Never import its money into a ranked run.
-- Two checked snapshots for each local profile, independent of the TapTap high score.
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
local function unpackSave(self,raw)
    local x=cjson.decode(raw)
    assert((x.v==2 or x.v==3) and x.uid==self.uid and x.rev>0 and x.rev%1==0)
    assert(check(x.payload..x.uid..tostring(math.floor(x.rev)))==x.check)
    local d=cjson.decode(x.payload)
    migrateLegacyPerk(d)
    assert(G.valid(d.run) and type(d.best)=="number" and d.best>=0 and d.best<=2147483647 and d.best==math.floor(d.best))
    assert(type(d.prefs)=="table" and type(d.games)=="number" and type(d.history)=="table")
    if x.v==3 then assert(M.valid(d)) end
    return {data=d,rev=x.rev,sum=x.check}
end
local function readSlot(self,n)
    local name=path(self,n)
    if not fileSystem:FileExists(name) then return nil end
    local f=assert(File(name,FILE_READ))
    assert(f:IsOpen())
    local text=f:ReadString()
    f:Close()
    return unpackSave(self,text)
end
local function latest(self)
    local a,x=pcall(readSlot,self,1)
    local b,y=pcall(readSlot,self,2)
    if not a then x=nil end
    if not b then y=nil end
    if x and y and x.rev==y.rev and x.sum~=y.sum then return nil,true end
    if x and (not y or x.rev>y.rev) then return x,not b end
    return y,not a or not b
end
function M.valid(d)
    if not (d.run and not d.run.business and G.valid(d.run) and d.business and d.business.business==true and G.valid(d.business)) then return false end
    if type(d.tickets)~="table" or type(d.daily)~="table" then return false end
    if d.daily.day~=nil then
        if type(d.daily.day)~="string" or not d.daily.day:match("^%d%d%d%d%d%d%d%d$") or
            type(d.daily.profit)~="number" or d.daily.profit%1~=0 or d.daily.profit< -G.START or
            d.daily.profit>2147482646 then return false end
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
function M.upgrade(d,seed)
    -- Older runs, including a half-opened fruit, remain resumable in the arena.
    if not d.business then
        d.business=G.new((seed+64123)%2147483647,true)
        d.tickets,d.daily={},{}
        d.started=d.run.stage~="end" and (d.run.opened>0 or d.run.paid>0)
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
    local self=setmetatable({uid=account(),rev=0,seed=seed},{__index=M})
    local d,bad=latest(self)
    if d then self.data,self.rev,self.sum=d.data,d.rev,d.sum end
    self.recovered=bad and d~=nil
    self.locked=bad and d==nil
    self.data=self.data or {run=G.new(seed),prefs={sound=true,music=true},best=0,games=0,history={}}
    M.upgrade(self.data,seed)
    self.status=self.locked and "本机存档异常，暂不覆盖" or self.recovered and "已恢复上份本机存档" or "交易后保存在本机"
    return self
end
function M:commit()
    if self.locked or self.uid~=account() then return false end
    local ok=pcall(function()
        assert(M.valid(self.data))
        local d,err=latest(self)
        if (not d and (err or self.rev~=0)) or d and (d.rev~=self.rev or d.sum~=self.sum) then
            self.locked=true
            error("save changed")
        end
        local rev=self.rev+1
        local raw=cjson.encode(self.data)
        local packet={v=3,uid=self.uid,rev=rev,payload=raw,check=check(raw..self.uid..tostring(rev))}
        local target=rev%2+1
        local f=assert(File(path(self,target),FILE_WRITE))
        assert(f:IsOpen())
        f:WriteString(cjson.encode(packet))
        f:Close()
        local read=assert(readSlot(self,target))
        assert(read.rev==rev and read.sum==packet.check)
        self.rev,self.sum=rev,packet.check
    end)
    self.dirty=not ok
    self.status=ok and "已保存到本机" or self.locked and "存档已变化，请重新进入" or "本机保存失败，可再试"
    return ok
end
function M:finish(day)
    local d=self.data
    if not G.leave(d.run) then return false end
    local score=d.run.final
    d.started=false
    d.games=d.games+1
    d.run.record=d.games==1 or score>d.best
    d.run.profit=score-G.baseCapital(d.run)
    d.run.day=day
    if day and (d.daily.day~=day or d.run.profit>d.daily.profit) then
        d.daily={day=day,profit=d.run.profit}
        d.run.dayRecord=true
    end
    d.best=math.max(d.best,score)
    table.insert(d.history,1,{score=score,pairs=d.run.pairs,count=d.run.opened,day=day})
    if #d.history>10 then table.remove(d.history) end
    self:commit()
    return true
end
return M
