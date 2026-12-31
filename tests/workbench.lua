local D=require("Walnut/Data")
local S=require("Walnut/Shape")
local G=require("Walnut/GameState")
local C=require("Walnut/Care")
local B=require("Walnut/Guide")
local g=B.open({s={stage="market"}})
local function act(k,i) B.action(g,k,i) return g.mix end
local function check(w)
    local replica=B.open({s={stage="result",current=w}}).mix
    assert(not replica.adapted and replica.value==w.value and replica.live==C.appraise(w),"replay "..w.type)
    for d=1,18 do
        assert(B.optionAllowed(w.type,d,replica.picks[d]),"illegal trait "..w.type.."/"..d)
    end
    assert(replica.w.repair==(w.repair or 1))
    local a=S.traits(w)
    for d=1,15 do assert(a[d].name==replica.tags[d].name) end
    assert(w.edge==replica.w.edge and w.height==replica.w.height and w.belly==replica.w.belly)
    assert(w.weight==replica.w.weight and w.tone==replica.w.tone)
    if w.guarantee==2 or w.guarantee==3 then assert(#B.profiles[w.type].ribs>1) end
end
local checked=0
for id,p in ipairs(B.profiles) do
    act("pickVariety",id)
    local row=B.presetPrices(id)
    assert(row[1]==0 and row[2]>0 and row[3]>row[2] and row[4]>=row[3] and row[5]>row[4])
    for j=1,5 do
        local m=act("preset",j)
        assert(m.live==row[j] and m.live==C.appraise(m.w))
        check(m.w)
    end
    -- Independent exhaustive dimension sweep about the ceiling. The
    -- remaining factors are separable and monotone at full maturity.
    for d=1,18 do
        local m=act("preset",5)
        act("category",d)
        if d==8 then
            for k=p.size[3],p.size[1],-1 do
                assert(m.live<=row[5] and m.picks[8]==k)
                act("option",2)
            end
        else
            for _,i in ipairs(p.options[d]) do
                act("option",i)
                assert(m.picks[d]==i and m.live<=row[5],id.." option "..d.."/"..i)
            end
        end
    end
    act("preset",5) act("hold")
    assert(g.pct==100 and g.pairPrice==C.appraise(g.pair))
    local pairPrice=g.pairPrice
    act("category",9) act("option",3)
    assert(not g.pair and g.hold.defect==0)
    act("swap") assert(g.hold.defect==2 and g.mix.w.defect==0)
    act("release")
    local m=act("contractExample")
    assert(m.bounty==2*m.value and D.payout(m.w)==m.bounty)
    print("range",id,table.concat(row," "),pairPrice,m.bounty)
    act("category",11) act("option",3)
    assert(m.value==0 and m.bounty==0)
    local s={seed=391*id,opened=7,business=true,perks={},bag={},cash=9999}
    for j=1,240 do
        s.lossStreak=j%7 s.event=j%5+1
        local fruit=D.fruit(s,id,j%3+1)
        check(fruit)
        assert(fruit.value<=row[4])
        checked=checked+1
        if j%12==0 then
            s.bag={fruit}
            for _,v in ipairs(D.shop(s)) do check(v) checked=checked+1 end
        end
    end
end
local s=G.new(73199,true)
local target
for i=1,100000 do
    local w=D.fruit(s,7,1)
    if D.bounty(w)>0 then target=w break end
end
assert(target)
s.cash=math.max(G.baseCapital(s),target.cost) s.sold=s.cash-G.baseCapital(s)
s.stock[1]=target
local cost,cash,pay=target.cost,s.cash,D.payout(target)
assert(G.buy(s,1) and G.strip(s) and G.finishClean(s))
s=cjson.decode(cjson.encode(s))
assert(G.valid(s) and D.payout(s.current)==pay and pay==2*target.value)
assert(G.dispose(s,false) and not G.dispose(s,false) and s.cash==cash-cost+pay and G.valid(s))
print("PASS",checked,"market samples replayed, 12 ranges, pair, collector sale and reload",cost,pay)
