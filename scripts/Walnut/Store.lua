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
local function unpackSave(self,raw)
    local x=cjson.decode(raw)
    assert(x.v==2 and x.uid==self.uid and x.rev>0 and x.rev%1==0)
    assert(check(x.payload..x.uid..tostring(math.floor(x.rev)))==x.check)
    local d=cjson.decode(x.payload)
    assert(G.valid(d.run) and type(d.best)=="number" and d.best>=0 and d.best<=2147483647 and d.best==math.floor(d.best))
    assert(type(d.prefs)=="table" and type(d.games)=="number" and type(d.history)=="table")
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
function M.open(seed)
    local self=setmetatable({uid=account(),rev=0,seed=seed},{__index=M})
    local d,bad=latest(self)
    if d then self.data,self.rev,self.sum=d.data,d.rev,d.sum end
    self.recovered=bad and d~=nil
    self.locked=bad and d==nil
    self.data=self.data or {run=G.new(seed),prefs={sound=true,music=true},best=0,games=0,history={}}
    self.status=self.locked and "本机存档异常，暂不覆盖" or self.recovered and "已恢复上份本机存档" or "交易后保存在本机"
    return self
end
function M:commit()
    if self.locked or self.uid~=account() then return false end
    local ok=pcall(function()
        assert(G.valid(self.data.run))
        local d,err=latest(self)
        if (not d and (err or self.rev~=0)) or d and (d.rev~=self.rev or d.sum~=self.sum) then
            self.locked=true
            error("save changed")
        end
        local rev=self.rev+1
        local raw=cjson.encode(self.data)
        local packet={v=2,uid=self.uid,rev=rev,payload=raw,check=check(raw..self.uid..tostring(rev))}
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
function M:finish()
    local d=self.data
    if not G.leave(d.run) then return false end
    local score=d.run.final
    d.games=d.games+1
    d.run.record=score>d.best
    d.best=math.max(d.best,score)
    table.insert(d.history,1,{score=score,pairs=d.run.pairs,count=d.run.opened})
    if #d.history>10 then table.remove(d.history) end
    self:commit()
    return true
end
return M