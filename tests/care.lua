local C=require("Walnut/Care")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local function reload(x)
    return cjson.decode(cjson.encode(x))
end
local now=os.time()
local DAY=86400
local home=G.new(451223,true)
home.stock[2]=D.fruit(home,7,1,true) -- 沈阳鸡心: 3 天玉化 (quota=334/day)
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
assert(not C.stroke(w,"brush",0,now))

-- Day 1: rub up to today's daily quota -> hits 100% of today and locks until tomorrow!
local q=C.dayQuota(w)
assert(q==334 and C.todayPct(w,now)==0 and not C.doneToday(w,now))
assert(C.stroke(w,"rub",120,now) and C.todayPct(w,now)>30 and C.todayPct(w,now)<100)
local day1MidVal=C.appraise(w,now)
assert(day1MidVal>price)
assert(C.stroke(w,"rub",500,now)) -- clamped strictly to today's quota!
assert(C.doneToday(w,now) and C.todayPct(w,now)==100 and w.ridge==q and w.furrow==q)
assert(not C.stroke(w,"rub",10,now) and not C.stroke(w,"hand",10,now+3600)) -- still locked same day!
local day1Val=C.appraise(w,now)
assert(day1Val>day1MidVal and C.stage(w,now)==3)

-- Check raw/full material previews do not mutate state
local prev=cjson.encode(w)
assert(select(2,C.material(w,"raw",now))==0 and select(2,C.material(w,true,now))==1)
assert(prev==cjson.encode(w))

local pair=G.cardPair(w)
local before=D.pair(w,pair.b,home.perks)
assert(pair.b.ridge==w.ridge and pair.b.furrow==w.furrow)
home.bag={pair}

-- Day 2 & Day 3: each calendar day unlocks next quota until 100% full patina on Day 3!
local t2=now+DAY
assert(not C.doneToday(w,t2) and C.todayPct(w,t2)==0)
assert(C.stroke(w,"rub",500,t2) and C.doneToday(w,t2) and C.stage(w,t2)==4)
assert(C.appraise(w,t2)>day1Val)
assert(not C.stroke(w,"rub",50,t2)) -- locked again for Day 2!

local t3=now+2*DAY
assert(not C.doneToday(w,t3) and C.todayPct(w,t3)==0)
assert(C.stroke(w,"rub",500,t3) and C.stage(w,t3)==5 and C.progress(w,t3)==100)
assert(not C.stroke(w,"rub",1,t3) and not C.stroke(w,"rub",1,now+5*DAY))
assert(pair.b.ridge==q and pair.b.furrow==q) -- partner untouched by rubbing a!
assert(w.value==price and home.seed==seed and home.cash==cash and G.valid(home))

local loaded=reload(home)
assert(G.valid(loaded) and C.stage(loaded.bag[1].a,t3)==5 and C.stage(loaded.bag[1].b,t3)==3)
local payout=C.appraise(loaded.bag[1])
assert(payout>pair.value and G.sell(loaded,1) and loaded.cash==cash+payout)

-- Skipped days warehouse passive oxidation: leaving a walnut untouched for 3 full days gently ages it without consuming today's quota.
local idleW=D.fruit(home,2,1,true) -- 磨盘: 5天玉化 (quota=200/day, idle=100/skipped day)
idleW.ripe,idleW.defect=0,0
C.fresh(idleW,now) C.dry(idleW,now)
assert(C.progress(idleW,now+3600)==0) -- same day: 0 passive gain!
local tLater=now+3*DAY -- 2 full skipped days -> +200 passive, today's 200 quota still fresh!
assert(C.progress(idleW,tLater)==20 and not C.doneToday(idleW,tLater) and C.todayRemaining(idleW,tLater)==200)
assert(C.stroke(idleW,"rub",200,tLater) and C.progress(idleW,tLater)==40 and C.doneToday(idleW,tLater))

-- Invalid field corruption checks (including careDay & careToday)
home.bag={w}
for _,field in ipairs({"ridge","furrow","airUntil","careDay","careToday"}) do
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
print("PASS: daily patina quota, same-day lock, next-day unlock, passive skipped-day aging, live price appreciation, save validation")
