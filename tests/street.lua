local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local A=require("Walnut/Ads")
local function clone(s) return cjson.decode(cjson.encode(s)) end
local s=G.new(21023,true)
assert(G.buy(s,2) and G.strip(s) and G.finishClean(s) and G.dispose(s,true))
local seed,cash=s.seed,s.cash
assert(G.openStreet(s) and not G.openStreet(s))
local found,discount,high=0,0,0
assert(G.STANDS==32)
local pool=G.matchPool(s)
for i=1,G.STANDS do
    local goods=G.stand(s,i)
    assert(#goods==3)
    local reload=G.stand(clone(s),i)
    for j,w in ipairs(goods) do
        assert(w.retail and not w.b and w.seed==reload[j].seed and w.cost==reload[j].cost)
        local id=G.bestMatch(s,w)
        assert(id==G.bestMatch(s,w,pool[w.type] or {}))
        if id then found=found+1 end
        if w.cost<w.value then discount=discount+1 end
        if w.cost>w.value*1.6 then high=high+1 end
    end
end
assert(found>0 and found<60 and s.seed==seed and cash==s.cash)
local w=G.stand(s,20)[3]
local id,pair=G.bestMatch(s,w)
assert(id==1 and pair and not G.combine(s,1,2,true))
s.bag[1].reserved="reserved"
assert(not G.bestMatch(s,w))
s.bag[1].reserved=nil
assert(G.order(s,3,20,w) and s.cash==cash-w.cost and #s.bag==2 and s.pairs==0)
assert(not G.order(s,3,20,w))
assert(#G.stand(clone(s),20)==2 and s.seed==seed and G.valid(s))
assert(G.combine(s,1,2,false) and #s.bag==1 and s.bag[1].value==pair.value)
local rich=clone(s)
rich.cash=rich.cash+100000000
rich.sold=rich.sold+100000000
for i=1,3 do assert(G.order(rich,1,8)) end
assert(#G.stand(rich,8)==0 and not G.order(rich,1,8) and G.valid(rich))
local arena=G.new(21023)
assert(not G.openStreet(arena) and not G.refreshStreet(arena) and #G.stand(arena,2)==0)
local telemetry=require("Walnut/Telemetry")
local old=telemetry.showRewardVideoAd
local lastCb=nil
local nextAccept=true
telemetry.showRewardVideoAd=function(_,cb)
    lastCb=cb
    return nextAccept
end
local before=s.street
local times=0
local opts={tag="finished_street_refresh",onReward=function()
    times=times+1
    assert(G.refreshStreet(s))
end}
-- 1) Accepted, closed before completion (success=false): no reward, still tracks ad_view via GameAlgo.ShowRewardVideoAd
assert(A.watch(opts) and not A.watch(opts))
lastCb({success=false,code=0})
assert(before==s.street and times==0)
-- 2) Host rejects request (accepted=false): recovers cleanly & auto-tracks ad_fail
nextAccept=false
assert(not A.watch(opts) and not A.busy() and before==s.street and times==0)
-- 3) Accepted & completed (success=true, missing trackId + duplicate callback): rewards exactly once!
nextAccept=true
assert(A.watch(opts))
local cb=lastCb
cb({success=true})
cb({success=true})
assert(times==1 and before~=s.street and #G.stand(s,20)==3 and G.valid(s))
assert(s.seed==seed and not G.order(s,3,20,w))
telemetry.showRewardVideoAd=old
print("PASS: 32 stalls, single sales, sold out, save replay, separate RNG, mock ad failure, cancellation and one reward",found,discount,high)
