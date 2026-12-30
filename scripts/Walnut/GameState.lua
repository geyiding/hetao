-- A run owns all offers and all outcomes. Views cannot spend balances or issue scores.
local D=require("Walnut/Data")
local Rub=require("Walnut/Rub")
local Care=require("Walnut/Care")
local G={LIMIT=12,START=1000}
local function bestAffordable(s)
    for _,i in ipairs({2,1,3}) do if s.stock[i].cost<=s.cash then return i end end
    return 1
end
function G.new(seed,business)
    local s={business=business or nil,seed=math.max(1,math.floor(seed)%2147483647),cash=G.START,opened=0,stage="market",
        pairs=0,bag={},sealed={},shop={},stock={},perks={false,false,false,false,false,false},offers={},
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
function G.closed(s) return not s.business and s.opened>=G.LIMIT end
function G.canBuy(s)
    if G.closed(s) then return false end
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
function G.buy(s,i,stash)
    if s.stage~="market" or G.closed(s) then return false end
    local w=s.stock[i]
    if not w or w.cost>s.cash or (stash and not s.business) then return false end
    pay(s,w.cost)
    if s.business then
        -- Only replace the sold lot. A change of offers is otherwise explicit.
        local incoming=D.basket(s)
        s.stock[i]=incoming[i]
        s.selected=i%3+1
        if s.stock[s.selected].cost>s.cash then s.selected=bestAffordable(s) end
        s.rerolled=false
    else s.stock={} end
    if stash then
        s.sealed[#s.sealed+1]=w
    else
        s.opened=s.opened+1
        s.current,s.stage=w,"knife"
    end
    return true
end
function G.stash(s)
    if not s.business or s.stage~="knife" or not s.current or s.current.rub then return false end
    s.sealed[#s.sealed+1]=s.current
    s.current,s.stage=nil,"market"
    s.opened=s.opened-1
    if #s.stock==0 then s.stock=D.basket(s) s.selected=bestAffordable(s) end
    return true
end
function G.unseal(s,index)
    if not s.business or s.stage~="market" or not s.sealed[index] then return false end
    s.current=table.remove(s.sealed,index)
    s.opened=s.opened+1
    s.stage="knife"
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
    Rub.expose(s.current,s.stage=="window")
    s.stage="clean"
    s.full=s.full+1
    return true
end
function G.finishClean(s)
    if s.stage~="clean" then return false end
    s.current.rub=nil
    s.latest=s.current
    s.stage="result"
    if not s.star or s.current.value>s.star.value then s.star=s.current end
    return true
end
local function refresh(s)
    if not s.business or #s.stock==0 then
        s.stock=not G.closed(s) and D.basket(s) or {}
        s.selected=#s.stock>0 and bestAffordable(s) or 1
    end
    s.shop=D.shop(s)
    s.rerolled=false
end
function G.dispose(s,keep)
    local w=s.current
    if not w or not (s.stage=="result" or s.stage=="window" and not keep) then return false end
    local value=s.stage=="window" and G.offer(w) or w.value
    if s.stage=="window" and not s.star then s.bestWindow=w end
    if keep then
        if s.business then Care.fresh(w) end
        s.bag[#s.bag+1]=w
    else earn(s,value) end
    record(s,value-w.cost,D.title(w))
    s.current=nil
    s.stage="market"
    if not s.business and (s.opened==4 or s.opened==8) and G.total(s)>=60 then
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
    if s.stage~="market" or G.closed(s) then return false end
    local free=s.business and not G.canBuy(s) and s.cash>=60
    if not free and (s.rerolled or s.cash<85) then return false end
    pay(s,free and 0 or 25)
    s.rerolled=true
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    return true
end
function G.sell(s,i)
    if s.stage~="market" or not s.bag[i] or s.bag[i].reserved then return false end
    earn(s,table.remove(s.bag,i).value)
    if s.business and not G.canBuy(s) and s.cash>=60 then s.rerolled=false end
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
    if a and a.reserved or b and b.reserved then return false end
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
-- A rescue never credits an arena run, nor can it be claimed with saleable stock.
function G.rescue(s)
    if not s.business or s.stage~="market" or #s.bag>0 or #s.sealed>0 or G.canBuy(s) or s.cash>=60 then return false end
    earn(s,150-s.cash)
    s.rerolled=false
    return true
end
function G.cardPair(a)
    if not a or a.b then return end
    local b={}
    for k,v in pairs(a) do if k~="reserved" and k~="rub" then b[k]=v end end
    b.cost,b.seed,b.cardMate=0,a.seed%98000+1,true
    local mult=a.ribs>2 and 3.65 or 3.15
    local value=math.floor(2*a.value*mult+.5)
    return {a=a,b=b,grade="六面精配",mult=mult,value=value,cost=a.cost,gain=value-2*a.value,card=true}
end
function G.applyTicket(s,token)
    if not s.business or not token then return false end
    for i,a in ipairs(s.bag) do
        if a.reserved==token and not a.b then
            a.reserved=nil
            s.bag[i]=G.cardPair(a)
            s.pairs=s.pairs+1
            return i
        end
    end
    return false
end
function G.leave(s)
    if s.business or s.stage~="market" then return false end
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
    return Care.valid(w) and Rub.valid(w.rub) and D.varieties[w.type] and amount(w.seed) and amount(w.bid) and w.ribs>=2 and w.ribs<=4 and
        w.edge>0 and w.height>0 and w.belly>0 and w.weight>0 and w.form>0 and w.defect>=0 and w.defect<=4
end
function G.valid(s)
    if type(s)~="table" or not amount(s.cash) or not amount(s.opened) or (not s.business and s.opened>G.LIMIT)
        or not amount(s.seed) or s.seed==0 or not amount(s.sold) or not amount(s.paid)
        or G.START+s.sold-s.paid~=s.cash or type(s.perks)~="table" or #s.perks~=6
        or not amount(s.full) or s.full>s.opened or not amount(s.high) or not amount(s.pairs) then return false end
    for _,name in ipairs({"bag","shop","stock","offers"}) do if type(s[name])~="table" then return false end end
    if s.sealed~=nil then
        if type(s.sealed)~="table" or not s.business and #s.sealed>0 then return false end
        for _,v in ipairs(s.sealed) do if v.b or v.rub or not fruit(v) then return false end end
    end
    if #s.shop>3 or not s.business and #s.bag>52 then return false end
    for _,list in ipairs({s.bag,s.shop,s.stock}) do for _,w in ipairs(list) do if not fruit(w) then return false end end end
    if s.latest and (s.latest.b or not fruit(s.latest)) then return false end
    if s.star and not fruit(s.star) or s.bestWindow and not fruit(s.bestWindow) then return false end
    if s.business and (s.stage=="end" or s.stage=="perk") then return false end
    if s.stage=="end" then return s.cash==s.final and #s.bag==0 end
    if s.stage=="market" then return s.current==nil and #s.stock==(G.closed(s) and 0 or 3) and D.events[s.event]~=nil end
    if s.stage=="perk" then return #s.offers==3 and (s.opened==4 or s.opened==8) end
    return (s.stage=="knife" or s.stage=="window" or s.stage=="clean" and s.current and s.current.rub and s.current.rub.clean or s.stage=="result") and fruit(s.current) and (#s.stock==0 or s.business and #s.stock==3)
end
return G
