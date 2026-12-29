-- A run owns all offers and all outcomes. Views cannot spend balances or issue scores.
local D=require("Walnut/Data")
local Rub=require("Walnut/Rub")
local G={LIMIT=12,START=1000}
local function bestAffordable(s)
    for _,i in ipairs({2,1,3}) do if s.stock[i].cost<=s.cash then return i end end
    return 1
end
function G.new(seed)
    local s={seed=math.max(1,math.floor(seed)%2147483647),cash=G.START,opened=0,stage="market",
        pairs=0,bag={},shop={},stock={},perks={false,false,false,false,false,false},offers={},
        high=0,highName="",paid=0,sold=0,full=0,rerolled=false,taughtPair=false}
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    s.shop=D.shop(s)
    return s
end
function G.total(s)
    local n=s.cash
    for _,w in ipairs(s.bag) do n=n+w.value end
    return n
end
function G.canBuy(s)
    if s.opened>=G.LIMIT then return false end
    for _,w in ipairs(s.stock) do if w.cost<=s.cash then return true end end
    return false
end
local function record(s,profit,name)
    if profit>s.high then s.high,s.highName=profit,name end
end
local function pay(s,amount)
    s.cash=s.cash-amount
    s.paid=s.paid+amount
end
local function earn(s,amount)
    s.cash=s.cash+amount
    s.sold=s.sold+amount
end
function G.buy(s,i)
    if s.stage~="market" or s.opened>=G.LIMIT then return false end
    local w=s.stock[i]
    if not w or w.cost>s.cash then return false end
    pay(s,w.cost)
    s.opened=s.opened+1
    s.stock,s.current,s.stage={},w,"knife"
    return true
end
function G.offer(w) return w.rub and w.rub.offer or w.bid end
function G.cut(s)
    if s.stage~="knife" then return false end
    Rub.quickTip(s.current)
    s.stage="window"
    return true
end
function G.strip(s)
    if s.stage~="window" and s.stage~="knife" then return false end
    s.current.rub=nil
    s.stage="result"
    s.full=s.full+1
    if not s.star or s.current.value>s.star.value then s.star=s.current end
    return true
end
local function refresh(s)
    s.stock=s.opened<G.LIMIT and D.basket(s) or {}
    s.selected=#s.stock>0 and bestAffordable(s) or 1
    s.shop=D.shop(s)
    s.rerolled=false
end
function G.dispose(s,keep)
    local w=s.current
    if not w or not (s.stage=="result" or s.stage=="window" and not keep) then return false end
    local value=s.stage=="window" and G.offer(w) or w.value
    if s.stage=="window" and not s.star then s.bestWindow=w end
    if keep then s.bag[#s.bag+1]=w else earn(s,value) end
    record(s,value-w.cost,D.title(w))
    s.current=nil
    s.stage="market"
    if (s.opened==4 or s.opened==8) and G.total(s)>=60 then
        local pool={}
        for i=1,#D.perks do if not s.perks[i] then pool[#pool+1]=i end end
        for i=1,3 do s.offers[i]=table.remove(pool,1+math.floor(D.rand(s)*#pool)) end
        s.stage="perk"
    else refresh(s) end
    return true
end
function G.choose(s,i)
    if s.stage~="perk" or not s.offers[i] then return false end
    s.perks[s.offers[i]]=true
    s.offers={}
    s.stage="market"
    refresh(s)
    return true
end
function G.shuffle(s)
    if s.stage~="market" or s.rerolled or s.cash<85 or s.opened>=G.LIMIT then return false end
    pay(s,25)
    s.rerolled=true
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    return true
end
function G.sell(s,i)
    if s.stage~="market" or not s.bag[i] then return false end
    earn(s,table.remove(s.bag,i).value)
    return true
end
function G.order(s,i)
    if s.stage~="market" then return false end
    local w=s.shop[i]
    if not w or w.cost>s.cash then return false end
    pay(s,w.cost)
    s.bag[#s.bag+1]=table.remove(s.shop,i)
    return true
end
function G.combine(s,i,j,fromShop)
    if s.stage~="market" then return false end
    local a,b=s.bag[i],(fromShop and s.shop or s.bag)[j]
    local pair=D.pair(a,b,s.perks)
    if not pair or (fromShop and s.cash<b.cost) then return false end
    if fromShop then
        pay(s,b.cost)
        table.remove(s.shop,j)
        table.remove(s.bag,i)
    else
        table.remove(s.bag,math.max(i,j))
        table.remove(s.bag,math.min(i,j))
    end
    s.pairs=s.pairs+1
    if not s.star or pair.value>s.star.value then s.star=pair end
    s.bag[#s.bag+1]=pair
    record(s,pair.value-pair.cost,D.title(a).." · "..pair.grade)
    return true
end
function G.bestMatch(s,w)
    local best,idx=nil,nil
    for i,a in ipairs(s.bag) do
        local p=D.pair(a,w,s.perks)
        if p and (not best or p.gain>best.gain) then best,idx=p,i end
    end
    return idx,best
end
function G.leave(s)
    if s.stage~="market" then return false end
    s.liquidated=G.total(s)-s.cash
    earn(s,s.liquidated)
    s.stage,s.final="end",s.cash
    s.bag,s.stock,s.shop={},{},{}
    return true
end
local function amount(n)
    return type(n)=="number" and n>=0 and n<=2147483647 and n%1==0
end
local function fruit(w)
    if type(w)~="table" or not amount(w.value) or not amount(w.cost) then return false end
    if w.b then return not w.a.b and not w.b.b and fruit(w.a) and fruit(w.b) and w.cost==w.a.cost+w.b.cost and w.value>w.a.value+w.b.value end
    return Rub.valid(w.rub) and D.varieties[w.type] and amount(w.seed) and amount(w.bid) and w.ribs>=2 and w.ribs<=4 and
        w.edge>0 and w.height>0 and w.belly>0 and w.weight>0 and w.form>0 and w.defect>=0 and w.defect<=4
end
function G.valid(s)
    if type(s)~="table" or not amount(s.cash) or not amount(s.opened) or s.opened>G.LIMIT
        or not amount(s.seed) or s.seed==0 or not amount(s.sold) or not amount(s.paid)
        or G.START+s.sold-s.paid~=s.cash or type(s.perks)~="table" or #s.perks~=6
        or not amount(s.full) or s.full>s.opened or not amount(s.high) or not amount(s.pairs) then return false end
    for _,name in ipairs({"bag","shop","stock","offers"}) do if type(s[name])~="table" then return false end end
    if #s.shop>3 or #s.bag>52 then return false end
    for _,list in ipairs({s.bag,s.shop,s.stock}) do for _,w in ipairs(list) do if not fruit(w) then return false end end end
    if s.star and not fruit(s.star) or s.bestWindow and not fruit(s.bestWindow) then return false end
    if s.stage=="end" then return s.cash==s.final and #s.bag==0 end
    if s.stage=="market" then return s.current==nil and #s.stock==(s.opened==G.LIMIT and 0 or 3) and D.events[s.event]~=nil end
    if s.stage=="perk" then return #s.offers==3 and (s.opened==4 or s.opened==8) end
    return (s.stage=="knife" or s.stage=="window" or s.stage=="result") and fruit(s.current) and #s.stock==0
end
return G