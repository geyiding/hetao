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
do
    local shelf=S.open(41015)
    local biz=shelf.data.business
    assert(G.buy(biz,2) and G.strip(biz) and G.finishClean(biz) and G.dispose(biz,true))
    assert(G.openStreet(biz) and shelf:commit())
    local pickSlot,w
    for idx,item in ipairs(G.stand(biz,20)) do
        if item.cost<=biz.cash then pickSlot,w=idx,item break end
    end
    assert(pickSlot and G.order(biz,pickSlot,20,w) and shelf:commit())
    local loaded=S.open(12)
    local saved=loaded.data.business
    assert(#G.stand(saved,20)==2 and saved.cash==biz.cash and saved.bag[2].seed==w.seed)
    assert(G.refreshStreet(saved) and loaded:commit())
    local fresh=S.open(98).data.business
    assert(#G.stand(fresh,20)==3 and fresh.street.seed==saved.street.seed)
    print("PASS: purchased single, sold slot and new street survive actual Store commits")
    disk={}
end
local st=S.open(94713)
assert(st.rev==0 and st.data.run.cash==G.START)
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
assert(G.strip(s) and st:commit() and not G.dispose(s,true))
st=S.open(912)
s=st.data.run
local Rub=require("Walnut/Rub")
assert(Rub.stamp(s,0,0,-1,.34,18,true))
local partial=table.concat(s.current.rub.clean)
assert(partial:find("[^0]") and st:commit())
st=S.open(913)
s=st.data.run
assert(s.stage=="clean" and table.concat(s.current.rub.clean)==partial)
assert(not G.dispose(s,false) and not G.dispose(s,true))
assert(Rub.stamp(s,0,0,-1,.34,18,true) and table.concat(s.current.rub.clean)~=partial)
print("Partial brushing restored, both premature sales and storage blocked")
assert(s.stage=="clean" and G.finishClean(s) and G.dispose(s,true) and st:commit())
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
-- Fake platform storage. Each Fetch returns a fresh copy, never a live reference.
local function clone(v) return cjson.decode(cjson.encode(v)) end
local user=413
local ts=1798646399
ts=ts-((ts+28800)%86400)+86399
common={get_server_time=function() return ts end}
local values,ints,top,writeCount={},{},{},0
local drop,late,skip,offlineRead=false,nil,false,false
clientCloud={userId=user}
function clientCloud:BatchGet()
    local q={}
    function q:Key(k) return self end
    function q:Fetch(h)
        if skip then late=h return end
        if offlineRead then h.error(-429,"busy") return end
        h.ok(clone(values),clone(ints))
    end
    return q
end
function clientCloud:BatchSet()
    local q={v={},n={}}
    function q:Set(k,v) self.v[k]=clone(v) return self end
    function q:SetInt(k,n) assert(n%1==0 and n>0) self.n[k]=n return self end
    function q:Save(_,h)
        writeCount=writeCount+1
        for k,v in pairs(self.v) do values[k]=v end
        for k,n in pairs(self.n) do ints[k]=n end
        if drop then late=h return end
        h.ok()
    end
    return q
end
function clientCloud:GetUserRank(id,k,h)
    assert(id==user)
    h.ok(ints[k] and 1 or nil,ints[k])
end
function clientCloud:GetRankList(k,start,count,h)
    assert(start==0 and (count==30 or count==1))
    local list={}
    if ints[k] then
        list[1]={userId=top[k] or user,iscore={[k]=ints[k]}}
        if count>1 then list[2]={userId=100,iscore={[k]=900}} end
    end
    h.ok(list)
end
GetUserNickname=function(args) args.onSuccess({{userId=100,nickname="核桃藏家"}}) end
assert(not st:commit())
local t=S.open(818)
assert(t.data.best==0 and t.data.business.business and t.data.business.cash==G.BIZ_START)
local rank=R.new(t)
local function finish(net)
    local s=G.new(943)
    t.data.run=s
    s.opened=1
    s.cash=G.START+net
    s.sold=math.max(0,net)
    s.paid=math.max(0,-net)
    assert(t:finish(R.day(t.uid)) and not t.dirty)
    rank:sync(true,"daily")
    assert(not rank.busy and not rank.failed,rank.status)
end
local day=rank.dayId
local key=R.dailyKey(day)
finish(-45)
assert(rank.rows[1].score==-45 and rank.rows[2].name=="核桃藏家")
finish(420)
local writes=writeCount
finish(20) finish(420)
assert(ints[key]-R.offset==420 and ints[R.allKey]-R.offset==420 and writeCount==writes)
finish(755)
assert(rank.mine==1 and rank.rows[1].me and rank:best("total")==755)
assert(S.cardCount(t.data)==0)
ts=ts+1
rank:update(1.1)
assert(rank.dayId~=day and rank:best("daily")==nil and rank:best("total")==755)
assert(S.cardCount(t.data)==1 and rank.reward)
rank:sync(true,"daily")
assert(S.cardCount(t.data)==1 and #rank.rows==0)
finish(121)
rank:sync(true,"total")
assert(rank.rows[1].score==755 and ints[key]-R.offset==755)
local yesterday=R.dailyKey(rank.dayId)
top[yesterday]=100
local b=t.data.business
local item=b.shop[2]
item.defect=2
assert(G.order(b,2) and t:commit())
local before=b.cash
drop=true
assert(rank:redeem(1) and not rank:redeem(1))
assert(not G.sell(b,1) and t.data.pending)
rank:update(11)
assert(rank.failed and not rank.busy)
drop=false
t=S.open(998)
rank=R.new(t)
assert(t.data.pending)
rank:sync(false)
assert(not t.data.pending and S.cardCount(t.data)==0)
local pair=t.data.business.bag[1]
assert(pair.card and pair.a.defect==2 and pair.a.edge==pair.b.edge and pair.a.seed~=pair.b.seed)
assert(before==t.data.business.cash and not rank:redeem(1))
late.ok()
rank:sync(false)
assert(t.data.business.pairs==1)
ts=ts+86400*4
rank:update(1.1)
assert(S.cardCount(t.data)==0 and not rank.reward)
finish(625)
assert(rank:best("total")==755 and rank:best("daily")==625)
ts=ts+86400*7
rank=R.new(t)
rank:sync(false)
assert(S.cardCount(t.data)==1)
rank:sync(false)
assert(S.cardCount(t.data)==1)
skip=true
rank:sync(true)
rank:update(11)
local n=writeCount
late.ok({}, {})
assert(writeCount==n and not rank.busy)
rank:sync(true)
clientCloud.userId=999
late.ok({}, {})
assert(writeCount==n and not t:commit())
clientCloud.userId=user
skip=false offlineRead=true
rank=R.new(t)
rank:sync(false)
assert(rank.failed and not rank.busy and writeCount==n)
ts=0
rank:sync(false)
assert(not rank.busy and writeCount==n and R.day(t.uid)==nil)
-- Preserve genuine losses even when the existing remote score encoding
-- cannot represent them. A later, representable score must still upload.
ts=1798646399
user=712
clientCloud.userId=user
offlineRead=false
values,ints,top={},{},{}
local test=S.open(732)
local board=R.new(test)
local tag=R.dailyKey(board.dayId)
local function topup(cash)
    local q=G.new(43)
    test.data.run=q
    q.adFund=1000 q.cash=cash q.opened=1
    local cap=G.baseCapital(q)
    q.paid=math.max(0,cap-cash) q.sold=math.max(0,cash-cap)
    assert(test:finish(board.dayId))
    board:sync(true,"daily")
    assert(not board.failed)
end
topup(G.START+1000-1510)
assert(board:best("daily")==-1510 and board:best("total")==-1510)
assert(not ints[tag] and not ints[R.allKey])
topup(G.START+1000+381)
assert(ints[tag]-R.offset==381 and ints[R.allKey]-R.offset==381)
local today="d"..board.dayId
for _,receipt in ipairs({"ready","claim-zero","another-device"}) do
    local state=test.data.business
    local w=state.shop[1]
    w.value=0 w.ripe=2
    state.bag={w}
    test.data.tickets={[today]="ready"}
    values[R.bookKey]={uid=test.uid,entries={[today]=receipt}}
    assert(not G.cardPair(w) and not board:redeem(1))
    w.reserved="claim-zero"
    test.data.pending={day=today,token=w.reserved}
    assert(test:commit())
    board:sync(false)
    assert(not board.failed and not test.data.pending and not w.reserved and not w.b)
    local other=receipt=="another-device"
    assert(S.cardCount(test.data)==(other and 0 or 1))
    assert(values[R.bookKey].entries[today]==(other and receipt or "ready"))
    local loaded=S.open(838)
    assert(not loaded.locked and not loaded.data.pending and S.cardCount(loaded.data)==S.cardCount(test.data))
end
print("PASS: net score encoding, blocked zero card and legacy pending receipt recovery")
print("PASS: isolated users, daily/all-time max, Beijing midnight, negative profit, champion catch-up, re-entry, interrupted card redemption, stale callbacks, offline")
