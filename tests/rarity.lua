local D=require("Walnut/Data")
local G=require("Walnut/GameState")
local S=require("Walnut/Shape")
local B=require("Walnut/Guide")
local g=B.open({s={stage="market"}})
local function a(k,i) B.action(g,k,i) return g.mix end
for id=1,12 do
    a("pickVariety",id)
    local m=a("preset",4)
    local original=m.value
    a("category",18)
    for code=1,4 do
        a("option",code)
        assert(m.value<=original)
        local other=B.open({s={stage="result",current=m.w}})
        assert(other.mix.picks[18]==code and other.mix.value==m.value)
    end
    a("option",1)
    assert(m.value==original)
    a("hold")
    assert(g.pct==100)
    local maxPair=g.pairPrice
    a("category",18)
    a("option",4)
    assert(g.pct<100 and g.pairPrice<maxPair)
    assert(g.dims[5].differences[1]=="修整")
    a("option",1)
    assert(g.pct==100 and g.pairPrice==maxPair)
    a("release")
    a("contractExample")
    a("category",18)
    assert(g.mix.bounty>0)
    assert(a("option",2).bounty==0)
end
a("pickVariety",12)
a("category",1)
local regular=a("option",1).value
assert(a("option",3).value==regular and a("option",5).value==regular)
a("option",6)
assert(g.mix.tags[1].k==S.frame[3].k and g.mix.value<regular*2)
a("hold")
assert(g.pair.mult==4.90 and G.cardPair(g.hold).value==g.pair.value)
a("category",1) a("option",5)
assert(g.pct<100 and g.dims[5].differences[1]=="开角")
a("release")
a("pickVariety",1) a("category",1) a("option",6) a("hold")
assert(g.mix.tags[1].k==32 and g.pair.mult==5.45)
local s=G.new(649321,true)
s.opened=9 s.event=1
assert(not S.specimenEligible({ripe=1,type=12,ribs=4,edge=38}))
assert(S.specimenEligible({ripe=1,type=12,ribs=2,edge=45}))
assert(S.specimenEligible({ripe=1,type=1,ribs=3,edge=38}))
local n,k=0,0
for i=1,30000 do
    local w=D.fruit(s,10,3)
    if (w.tree==2 or w.tree==3) and w.guarantee<2 and not w.clue:find("鼓棱") then
        n=n+1
        if w.ribs==3 then k=k+1 end
    end
    if i<=500 then
        local iron=D.fruit(s,12,3)
        assert(iron.guarantee<2 and S.traits(iron)[1].k<=1.65)
    end
end
assert(n>4500 and math.abs(k/n-.08)<.015)
print("PASS: cultivar rib premiums, card and physical pairs, restoration, bounty. Selected graft three-rib draws",k,n,k/n)
local lot={seed=83492,cash=99999,opened=7,business=true,perks={},bag={}}
local sample=D.fruit(lot,7,1,true)
lot.bag={sample}
local events=0
for i=1,500 do
    local basket=D.basket(lot)
    if lot.event==6 then
        events=events+1
        for _,v in ipairs(basket) do
            assert(v.type==7 and v.tree==sample.tree and not v.clue:find("鼓棱"))
        end
    end
end
assert(events>0)
local count=0
for i=1,300 do
    for _,w in ipairs(D.shop(s)) do
        if w.repair then
            count=count+1
            local saved=cjson.decode(cjson.encode(w))
            local book=B.open({s={stage="market",shop={saved}},index=1,page="shop"})
            assert(book.mix.value==w.value and book.mix.picks[18]==w.repair)
        end
    end
end
assert(count>0)
print("PASS: retail disclosure and reappraisal",count)
