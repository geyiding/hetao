local G=require("Walnut/GameState")
local Rub=require("Walnut/Rub")
local D=require("Walnut/Data")
local function run(seed,policy)
    local s=G.new(seed)
    local function check()
        assert(G.valid(s),s.stage)
        assert(s.cash==G.baseCapital(s)+s.sold-s.paid)
    end
    check()
    assert(not G.strip(s) and not G.cut(s) and not G.sell(s,1))
    local big,ruin=0,0
    for turn=1,12 do
        local i=policy=="low" and 1 or policy=="middle" and 2 or 3
        while i>0 and s.stock[i].cost>s.cash do
            if #s.bag>0 then assert(G.sell(s,1)) else i=i-1 end
        end
        if i==0 then break end
        assert(G.buy(s,i) and not G.buy(s,i))
        check()
        assert(G.cut(s) and not G.cut(s) and not G.leave(s))
        local w=s.current
        for pass=1,3 do Rub.stamp(s,0,1,0,.33,22,true) end
        local bid=G.offer(w)
        check()
        if policy=="bid" or (policy=="read" and (bid>w.cost*1.24 or w.spots>.8 and bid>w.cost*.67)) then
            assert(G.dispose(s,false))
        else
            assert(G.strip(s) and not G.strip(s) and not G.dispose(s,false))
            assert(G.finishClean(s) and not G.finishClean(s))
            if w.value>=w.cost*3 then big=big+1 end
            if w.value<w.cost*.25 then ruin=ruin+1 end
            local save=policy=="pair" and D.validForPair(w) and s.cash>w.cost*.7
            assert(G.dispose(s,save))
        end
        assert(not G.dispose(s,false))
        assert(s.stage~="perk", "perk stage must be removed")
        check()
        if policy=="pair" then
            for j=3,1,-1 do
                local b=s.shop[j]
                local idx,p=G.bestMatch(s,b)
                if p and b.cost<=s.cash and p.value>s.bag[idx].value+b.cost then
                    assert(G.combine(s,idx,j,true))
                    assert(G.sell(s,#s.bag))
                end
            end
            if #s.bag>1 then assert(G.sell(s,1)) end
        end
        check()
    end
    local total=G.total(s)
    assert(G.leave(s) and not G.leave(s) and not G.buy(s,1))
    check()
    assert(s.cash==total)
    return total,s.opened,big,ruin
end
for _,method in ipairs({"low","middle","high","bid","read","pair"}) do
    local a,sum,cuts,wins,losses,negative={},0,0,0,0,0
    local n=1000
    for i=1,n do
        local final,opened,big,ruin=run((i*8191+994023)%2147483647,method)
        a[i]=final
        sum=sum+final
        cuts=cuts+opened
        wins=wins+big
        losses=losses+ruin
        if final<G.START then negative=negative+1 end
    end
    table.sort(a)
    print(("%s n=%d mean=%.1f median=%d p95=%d loss=%.1f%% cuts=%.2f 3x=%d bust=%d"):format(method,n,sum/n,a[n//2],a[n*95//100],100*negative/n,cuts/n,wins,losses))
end
local s=G.new(12345)
assert(G.shuffle(s) and not G.shuffle(s) and s.cash==G.START-25)
local w=s.stock[1]
local b={}
for k,v in pairs(w) do b[k]=v end
w.defect,b.defect,w.ripe,b.ripe=0,0,0,0
require("Walnut/Shape").set(w) require("Walnut/Shape").set(b)
s.bag={w,b}
assert(G.combine(s,1,2,false) and #s.bag==1 and s.bag[1].grade=="双生绝配" and s.bag[1].matchPct==100)
assert(not G.combine(s,1,1,false) and G.sell(s,1))
s.cash=0
assert(not G.buy(s,1) and not G.order(s,1))
-- Half ribs are persisted as two continuous seams plus one that stops short.
local specimen
for seed=17760,23760 do
    local candidate=G.new(seed)
    local x=candidate.stock[2]
    if x.shortRib and x.defect==0 and x.ripe==0 and x.cost<=candidate.cash and x.value<x.cost then specimen=candidate break end
end
assert(specimen and G.buy(specimen,2) and G.cut(specimen))
local old=specimen.current
local look=D.tipClue(old)
assert(D.tipRibs(old)==3 and old.ribs==2)
specimen=cjson.decode(cjson.encode(specimen))
assert(G.valid(specimen) and D.tipClue(specimen.current)==look)
assert(G.strip(specimen) and G.finishClean(specimen) and D.grade(specimen.current)=="两棱半")
local full=cjson.decode(cjson.encode(old))
full.shortRib=nil
assert(not D.pair(full,old,{}))
full.ribs=3
assert(D.tipClue(full)==look and not D.pair(full,old,{}))
assert(D.pair(specimen.current,old,{}))
assert(specimen.current.bid==old.bid and specimen.current.value==old.value)
print(("Half rib: cost %d, offer %d, full %d"):format(old.cost,old.bid,old.value))
print("rules passed")