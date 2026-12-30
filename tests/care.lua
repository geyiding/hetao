local C=require("Walnut/Care")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local function reload(x)
    return cjson.decode(cjson.encode(x))
end
local now=os.time()
local home=G.new(451223,true)
home.stock[2]=D.fruit(home,7,1,true)
home.stock[2].cost=100
assert(G.buy(home,2) and G.strip(home) and G.finishClean(home))
local w=home.current
assert(G.dispose(home,true) and C.wet(w)>.9 and G.valid(home))
local cash,total,seed,price=home.cash,G.total(home),home.seed,w.value
C.fresh(w,now)
assert(C.wet(w,now-9999)==1 and C.wet(w,now+90)==.5 and C.stage(w,now+180)==2)
assert(not C.stroke(w,"hand",30,now) and not C.stroke(w,"brush",30,now))
assert(C.wet(reload(home).bag[1],now+180)==0)
assert(C.dry(w,now) and not C.dry(w,now))
assert(not C.stroke(w,"brush",0) and C.stroke(w,"brush",100))
assert(C.stroke(w,"hand",200) and w.ridge==265 and w.furrow==284)
local wet,r,b=C.material(w)
assert(wet==0 and b>r and C.stage(w)==3)
local prev=cjson.encode(w)
assert(select(2,C.material(w,"raw"))==0 and select(2,C.material(w,true))==1)
assert(prev==cjson.encode(w))
local pair=G.cardPair(w)
local before=D.pair(w,pair.b,home.perks)
assert(pair.b.ridge==w.ridge and pair.b.furrow==w.furrow)
home.bag={pair}
local seen={}
for i=1,110 do
    C.stroke(w,C.nextTool(w),55)
    seen[C.stage(w)]=true
    assert(C.valid(w) and w==pair.a and w.ridge<=1000 and w.furrow<=1000)
end
assert(seen[3] and seen[4] and seen[5] and pair.b.ridge==265 and pair.b.furrow==284)
assert(not C.stroke(w,"hand",1) and not C.stroke(w,"brush",1))
assert(w.value==price and home.seed==seed and home.cash==cash and G.valid(home))
local loaded=reload(home)
assert(G.valid(loaded) and C.stage(loaded.bag[1].a)==5 and C.stage(loaded.bag[1].b)==3)
local payout=C.appraise(loaded.bag[1])
assert(payout>pair.value and G.sell(loaded,1) and loaded.cash==cash+payout)
home.bag={w}
local after=D.pair(w,pair.b,home.perks)
assert(G.total(home)==cash+C.appraise(w) and G.total(home)>total and (before and before.value)==(after and after.value))
for _,field in ipairs({"ridge","furrow","airUntil"}) do
    local old=w[field]
    for _,invalid in ipairs({-1,"1",12.5,10000000000}) do
        w[field]=invalid
        assert(not G.valid(home),field)
    end
    w[field]=old
end
local arena=G.new(451223)
assert(G.buy(arena,2) and G.strip(arena) and G.finishClean(arena) and G.dispose(arena,true))
assert(not arena.bag[1].airUntil and G.valid(arena))
local old=G.new(352,true).shop[1]
assert(C.valid(old) and C.stage(old)==2 and C.nextTool(old)=="hand")
print("PASS: air-dry offline, limits, colour/gloss, pair histories, old saves, corrupt fields, price and arena isolation")
