-- In-memory filesystem and platform. Never submit test results to a live board.
local S=require("Walnut/Store")
local G=require("Walnut/GameState")
local R=require("Walnut/Rank")
local disk,truncate,offline={},false,false
FILE_READ,FILE_WRITE=0,1
fileSystem={FileExists=function(_,k) return disk[k]~=nil end}
function File(k,mode)
    assert(k:match("^walnut_run_v2_"))
    return {
        IsOpen=function() return not offline end,
        ReadString=function() return disk[k] end,
        WriteString=function(_,contents) assert(mode==1) disk[k]=truncate and "{" or contents end,
        Close=function() end
    }
end
local st=S.open(94713)
assert(st.rev==0 and st.data.run.cash==1000)
local s=st.data.run
assert(G.buy(s,2) and st:commit())
local value=s.current.value
assert(G.cut(s) and st:commit())
st=S.open(82)
s=st.data.run
assert(s.stage=="window" and s.current.value==value)
truncate=true
assert(G.strip(s) and not st:commit())
truncate=false
st=S.open(124)
s=st.data.run
assert(st.recovered and s.stage=="window" and s.current.value==value)
assert(G.strip(s) and st:commit() and G.dispose(s,true) and st:commit())
local stale=S.open(124)
local sum=G.total(s)
assert(st:finish() and not st:finish() and st.data.best==sum)
assert(not stale:commit() and stale.locked)
st=S.open(123)
assert(st.data.best==sum and st.data.run.final==sum and st.data.games==1)
offline=true
local limited=S.open(113)
assert(limited.locked and not limited:commit())
offline=false
local user=413
local key=R.key
local writes=0
local score=2301
clientCloud={
    userId=user,
    GetUserRank=function(_,id,k,h) assert(id==user and k==key) h.ok(score and 1 or nil,score) end,
    SetInt=function(_,k,i,h) assert(k==key and i==math.floor(i)) writes=writes+1 score=i h.ok() end,
    GetRankList=function(_,k,start,count,h) assert(start==0 and k==key)
        h.ok({{userId=user,iscore={[key]=score}},{userId=100,iscore={[key]=1103}}}) end,
}
GetUserNickname=function(args) args.onSuccess({{userId=100,nickname="核桃藏家"}}) end
assert(not st:commit())
local t=S.open(818)
assert(t.data.best==0 and t.data.run.cash==1000)
local rank=R.new(t)
t.data.best=1302
rank:sync(true)
assert(not rank.busy and rank.rows[1].me and rank.rows[2].name=="核桃藏家" and writes==0)
t.data.best=3502
rank:sync(true)
assert(writes==1 and score==3502 and rank.mine==1)
rank:sync(true)
assert(writes==1)
local holder
clientCloud.GetUserRank=function(_,id,k,h) holder=h end
rank:sync(false)
rank:update(11)
holder.ok(nil,nil)
assert(writes==1 and not rank.busy)
rank:sync(true)
clientCloud.userId=999
holder.ok(nil,nil)
assert(writes==1 and not t:commit())
clientCloud.userId=user
clientCloud.GetUserRank=function(_,id,k,h) h.error(-429,"rate") end
rank=R.new(t)
rank:sync(false)
assert(not rank.busy and writes==1)
print("storage and cloud mock passed")