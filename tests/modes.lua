local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local Store=require("Walnut/Store")
local run=G.new(31415)
assert(G.buy(run,1) and G.cut(run))
local old={run=run,games=3,best=1960,prefs={sound=false},history={{score=1960}}}
Store.upgrade(old,8291)
assert(old.started and old.run==run and old.business.business and old.run.stage=="window")
assert(old.games==3 and old.best==1960 and not old.prefs.sound)
local biz=old.business
-- Already paid, unopened and held pieces retain their old contracts.
-- Only an unsold offer can be reappraised at load time.
do
    local Shape=require("Walnut/Shape")
    local copy=cjson.decode(cjson.encode(old))
    local held=copy.run.current
    local market=copy.business
    assert(G.buy(market,1,true))
    local sealed=market.sealed[1]
    local stock,shop=market.stock[1],market.shop[1]
    held.value,sealed.value,stock.value,shop.value=333,334,335,336
    local cash,seed=market.cash,market.seed
    Store.upgrade(copy,123)
    assert(held.value==333 and sealed.value==334)
    assert(market.cash==cash and market.seed==seed)
    assert(stock.value==Shape.price(Shape.traits(stock)) and shop.value==Shape.price(Shape.traits(shop)))
    local ask=shop.cost
    Store.upgrade(copy,123)
    assert(shop.cost==ask and sealed.value==334 and held.value==333)
end
assert(biz.cash==1000 and not G.leave(biz))
local opening=run.current
for i=1,120 do
    if i<=60 then
        local w=biz.stock[1]
        w.bone=2 -- plain sale fixture, no collector bonus
        w.value=w.cost+3
        assert(G.buy(biz,1) and G.strip(biz) and G.finishClean(biz) and G.dispose(biz,false))
    else
        local w=biz.stock[1]
        w.cost=5
        assert(G.buy(biz,1) and G.strip(biz) and G.finishClean(biz) and G.dispose(biz,true))
    end
    assert(biz.stage=="market" and #biz.stock==3 and G.valid(biz))
end
assert(#biz.bag==60 and biz.opened==120 and biz.cash==880)
assert(old.run.current==opening and run.opened==1)
assert(not G.applyTicket(run,"receipt") and not G.rescue(run))
local w=biz.bag[55]
w.reserved="receipt"
assert(not G.sell(biz,55) and not G.combine(biz,55,1,false))
assert(G.applyTicket(biz,"receipt")==55 and not G.applyTicket(biz,"receipt"))
assert(#biz.bag==60 and biz.bag[55].a==w and not w.reserved and G.valid(biz))
local prior=biz.cash
local value=biz.bag[55].value
assert(G.sell(biz,55) and biz.cash==prior+value and G.valid(biz))
local poor=G.new(942,true)
poor.cash=0 poor.paid=1000
assert(G.rescue(poor) and not G.rescue(poor) and G.canBuy(poor) and G.valid(poor))
assert(G.strip(run) and G.finishClean(run) and G.dispose(run,true))
assert(G.leave(run) and #biz.bag==59)
assert(Store.valid(old))
print("PASS: old arena resume, separate wallet, 120 openings, 60 held, reserved item, guaranteed pair, resale and rescue")
-- Natural unmodified stalls across many long sessions, including bankruptcies.
local opens,rescues=0,0
for i=1,60 do
    local s=G.new(7781*i,true)
    for turn=1,50 do
        if not G.canBuy(s) and s.cash<60 then
            assert(G.rescue(s))
            rescues=rescues+1
        end
        if not G.canBuy(s) then assert(G.shuffle(s)) end
        local k=3
        while k>1 and s.stock[k].cost>s.cash do k=k-1 end
        assert(G.buy(s,k) and G.strip(s) and G.finishClean(s) and G.dispose(s,false))
        assert(G.valid(s) and s.cash>=0)
        opens=opens+1
    end
end
print("PASS: "..opens.." continuous business trades in 60 saves, "..rescues.." working-capital rescues")
