-- A run owns all offers and all outcomes. Views cannot spend balances or issue scores.
local D=require("Walnut/Data")
local Rub=require("Walnut/Rub")
local Care=require("Walnut/Care")
local Telemetry=require("Walnut/Telemetry")
local G={LIMIT=12,START=1000,BIZ_START=2000,LEGACY_START=1000,MAX_AD_EXTRA=2,MAX_AD_FUND=2}
local function bestAffordable(s)
    for _,i in ipairs({2,1,3}) do if s.stock[i].cost<=s.cash then return i end end
    return 1
end
function G.new(seed,business)
    local startCash=business and G.BIZ_START or G.START
    local s={business=business or nil,seed=math.max(1,math.floor(seed)%2147483647),startCash=startCash,cash=startCash,opened=0,stage="market",
        pairs=0,bag={},sealed={},shop={},stock={},perks={false,false,false,false,false,false},offers={},
        high=0,highName="",paid=0,sold=0,full=0,rerolled=false,taughtPair=false}
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    s.shop=D.shop(s)
    return s
end
function G.worth(s,w)
    if not w then return 0 end
    if s and s.business then return Care.appraise(w) end
    return w.value or 0
end
function G.total(s)
    local n=s.cash
    for _,w in ipairs(s.bag) do n=n+G.worth(s,w) end
    return n
end
function G.limit(s) return G.LIMIT+(s.extraLimit or 0) end
function G.baseCapital(s) return (s and s.startCash or G.LEGACY_START)+(s and s.adFund or 0) end
function G.closed(s) return not s.business and s.opened>=G.limit(s) end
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
    Telemetry.spendGold(s,amount)
end
local function earn(s,amount)
    s.cash=s.cash+amount
    s.sold=s.sold+amount
    Telemetry.gainGold(s,amount,"gameplay")
end
function G.buy(s,i,stash)
    if s.stage~="market" or G.closed(s) then return false end
    local w=s.stock[i]
    if not w or w.cost>s.cash or (stash and not s.business) then return false end
    pay(s,w.cost)
    if s.business then
        -- Only replace the sold lot. A change of offers is otherwise explicit.
        -- Legacy clients protected all three slots. Retire that one legacy
        -- batch on purchase; current offers only replace the bought slot.
        local legacy=(s.lossStreak or 0)>=5 and not s.stock[1].relief
        if w.relief or legacy then
            w.relief=nil
            s.lossStreak=0
        end
        local incoming=D.basket(s,true)
        if legacy then s.stock=incoming else s.stock[i]=incoming[i] end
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
function G.canStash(s)
    local w=s.current
    if not s.business or s.stage~="knife" or not w then return false end
    local r=w.rub
    return not r or (not r.cap and r.area==0 and not next(r.seen))
end
function G.stash(s)
    if not G.canStash(s) then return false end
    s.current.rub=nil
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
-- Batch-open every sealed green walnut in the business warehouse.
-- Guarantee refunds pay cash immediately so players never lose refund coverage;
-- valuable walnuts enter s.bag with fresh Care state; ¥0 waste walnuts are discarded.
function G.openAllSealed(s)
    if not s or not s.business or s.stage~="market" or not s.sealed or #s.sealed==0 then return nil end
    local batch=s.sealed
    s.sealed={}
    local prevStreak=s.lossStreak or 0
    local pending=s.stock[1] and s.stock[1].relief
    local summary={
        total=#batch,
        kept={},
        keptValue=0,
        refundCount=0,
        refundCash=0,
        wasteCount=0,
        totalCost=0,
        best=nil,
        records={},
    }
    for _,w in ipairs(batch) do
        w.rub=nil
        s.opened=s.opened+1
        s.full=s.full+1
        s.latest=w
        if not s.star or w.value>s.star.value then s.star=w end
        local cost=w.cost or 0
        summary.totalCost=summary.totalCost+cost
        local pay,refundReason,isRefund=D.payout(w)
        local settleVal,settleWay
        if isRefund and pay>0 then
            earn(s,pay)
            summary.refundCount=summary.refundCount+1
            summary.refundCash=summary.refundCash+pay
            settleVal=pay
            settleWay=refundReason or "担保退赔"
        elseif (w.value or 0)>0 then
            Care.fresh(w)
            s.bag[#s.bag+1]=w
            summary.kept[#summary.kept+1]=w
            summary.keptValue=summary.keptValue+w.value
            if not summary.best or w.value>summary.best.value then summary.best=w end
            settleVal=w.value
            settleWay="一键全开入库"
        else
            summary.wasteCount=summary.wasteCount+1
            settleVal=0
            settleWay="一键全开丢弃"
        end
        local won=(cost==0 and settleVal>0) or (cost>0 and settleVal>cost)
        local lost=(settleVal==0) or (cost>0 and settleVal<cost)
        if not pending then
            if won then s.lossStreak=0
            elseif lost then s.lossStreak=(s.lossStreak or 0)+1 end
        end
        record(s,settleVal-cost,D.title(w))
        summary.records[#summary.records+1]={
            fruit=w,
            payout=settleVal,
            way=settleWay,
            won=settleVal>=cost,
        }
    end
    table.sort(summary.kept,function(a,b)
        if a.value~=b.value then return a.value>b.value end
        return ((a.edge or 0)+(a.belly or 0)+(a.height or 0))>((b.edge or 0)+(b.belly or 0)+(b.height or 0))
    end)
    if not pending and ((s.lossStreak or 0)>=2 or (prevStreak>=2 and (s.lossStreak or 0)==0)) then
        s.stock=D.basket(s)
        s.selected=bestAffordable(s)
        if s.street then
            s.shop=D.shop({seed=s.seed,bag=s.bag,business=true,opened=s.opened,taughtPair=s.taughtPair})
        end
        s.rerolled=false
    else
        s.stock=(#s.stock==0) and D.basket(s) or s.stock
        if #s.stock>0 and not s.stock[s.selected] then s.selected=bestAffordable(s) end
        s.shop=D.shop(s)
        s.rerolled=false
    end
    return summary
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
    local value
    if s.stage=="window" then
        value=G.offer(w)
    elseif keep then
        value=w.value
    else
        value=D.payout(w)
    end
    if s.stage=="window" and not s.star then s.bestWindow=w end
    if keep then
        if s.business then Care.fresh(w) end
        s.bag[#s.bag+1]=w
    else earn(s,value) end
    -- PRD loss-streak pity tracker: increments on loss, resets immediately on win!
    local prevStreak=s.lossStreak or 0
    local pending=s.business and s.stock[1] and s.stock[1].relief
    local won=(w.cost==0 and value>0) or (w.cost>0 and value>w.cost)
    local lost=(value==0) or (w.cost>0 and value<w.cost)
    if not pending then
        if won then s.lossStreak=0
        elseif lost then s.lossStreak=prevStreak+1 end
    end
    record(s,value-w.cost,D.title(w))
    s.current=nil
    s.stage="market"
    -- Refresh business stock when pity tier activates/advances or resets after a win,
    -- without generating a second bonus while the first is still on the stall.
    if s.business and not pending and ((s.lossStreak or 0)>=2 or (prevStreak>=2 and (s.lossStreak or 0)==0)) then
        s.stock=D.basket(s)
        s.selected=bestAffordable(s)
        if s.street then
            -- Restock the local dealer even when the green batch was replaced.
            s.shop=D.shop({seed=s.seed,bag=s.bag,business=true,opened=s.opened,taughtPair=s.taughtPair})
        end
        s.rerolled=false
    else
        refresh(s)
    end
    return true
end
function G.choose(s,i)
    return false
end
function G.shuffle(s)
    if s.stage~="market" or G.closed(s) then return false end
    if s.business then
        -- Browsing the market in business mode is always free and unlimited.
        if (s.lossStreak or 0)>=5 then s.lossStreak=0 end
        s.stock=D.basket(s,true)
        s.selected=bestAffordable(s)
        s.rerolled=false
        return true
    end
    if s.rerolled or s.cash<85 then return false end
    pay(s,25)
    s.rerolled=true
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    return true
end
function G.sell(s,i)
    if s.stage~="market" or not s.bag[i] or s.bag[i].reserved then return false end
    local item=table.remove(s.bag,i)
    earn(s,G.worth(s,item))
    if s.business and not G.canBuy(s) and s.cash>=60 then s.rerolled=false end
    return true
end
-- Stall one is the original dealer, who restocks as the player opens fruit.
-- The rest of the street uses a private draw stream. Revisiting a stall never
-- rerolls it, advances green-fruit RNG or serializes 69 extra fruit per save.
G.standNames={
    "老街口","松风阁","老陈文玩","清赏堂","石桥摊","山里人家",
    "双松斋","小满堂","葫芦巷","郑记核桃","竹影轩","西街老周",
    "藏趣阁","听雨铺","槐树下","秦岭小铺","同好堂","河畔摊",
    "南门张记","桃源斋","拾珍铺","东篱小馆","如意坊","巷尾老铺",
    "山泉居","老赵核桃","藏春阁","南山堂","燕北斋","古槐铺","山前小院","桥头李记",
}
G.STANDS=#G.standNames
local function streetBatch(s,seed)
    local targets={}
    for i=#s.bag,1,-1 do
        local a=s.bag[i]
        if not a.retail and not a.reserved and D.validForPair(a) then
            targets[#targets+1]={type=a.type,defect=a.defect,edge=a.edge,height=a.height,belly=a.belly,
                ribs=a.ribs,shortRib=a.shortRib,bone=a.bone,pattern=a.pattern,tone=a.tone}
            if #targets==G.STANDS-1 then break end
        end
    end
    return {seed=seed,targets=targets,sold={}}
end
function G.openStreet(s)
    if not s.business or s.stage~="market" or s.street then return false end
    s.street=streetBatch(s,s.seed)
    return true
end
local function stockAt(batch,n)
    local seed=(batch.seed+n*104729)%2147483646+1
    local draw={seed=seed,business=true,opened=8,bag={}}
    -- Some dealers carry pieces near the player's measurements, while
    -- the other tables keep their independent assortment of cultivars.
    if #batch.targets>0 and (n==1 or D.rand(draw)<.40) then
        draw.bag[1]=batch.targets[(n-1)%#batch.targets+1]
    end
    local goods=D.shop(draw)
    local slot=1+math.floor(D.rand(draw)*3)
    goods[2],goods[slot]=goods[slot],goods[2]
    for j=3,1,-1 do
        local w=goods[j]
        local key="s"..n.."_"..j
        -- A few dealers misprice singles. Their actual appraisal stays intact.
        local roll=D.rand(draw)
        if roll<.04 then w.cost=math.max(1,math.floor(w.value*.88+.5))
        elseif roll>.96 then w.cost=math.floor(w.value*1.75+.5) end
        if batch.sold[key] then table.remove(goods,j) else w.stallKey=key end
    end
    return goods
end
function G.stand(s,n)
    if not n or n==1 then return s.shop end
    if not s.business or not s.street or n<2 or n>G.STANDS or n%1~=0 then return {} end
    return stockAt(s.street,n)
end
function G.refreshStreet(s)
    if not s.business or s.stage~="market" or not s.street then return false end
    s.street=streetBatch(s,s.street.seed*48271%2147483647)
    s.shop=stockAt(s.street,1)
    for _,w in ipairs(s.shop) do w.stallKey=nil end
    return true
end
function G.order(s,i,n,shown)
    if s.stage~="market" then return false end
    local list=G.stand(s,n)
    local w=list[i]
    if not w or w.b or (shown and (shown.seed~=w.seed or shown.cost~=w.cost or shown.stallKey~=w.stallKey)) then return false end
    if w.cost>s.cash then return false end
    pay(s,w.cost)
    local bought=table.remove(list,i)
    if bought.stallKey then
        s.street.sold[bought.stallKey]=true
        bought.stallKey=nil
    end
    if s.business then Care.initAging(bought) end
    s.bag[#s.bag+1]=bought
    return true
end
function G.combine(s,i,j,fromShop)
    if s.stage~="market" then return false end
    local a,b=s.bag[i],(fromShop and s.shop or s.bag)[j]
    if (fromShop and s.business) or a and a.reserved or b and b.reserved then return false end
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
function G.matchPool(s)
    local pool={}
    for i,a in ipairs(s.bag) do
        if not a.retail and not a.reserved and D.validForPair(a) then
            local bucket=pool[a.type] or {}
            bucket[#bucket+1]=i
            pool[a.type]=bucket
        end
    end
    return pool
end
function G.bestMatch(s,w,pool)
    local best,idx,count=nil,nil,0
    for j=1,#(pool or s.bag) do
        local i=pool and pool[j] or j
        local a=s.bag[i]
        if w and not a.b and not a.reserved and a.type==w.type and a.ribs==w.ribs and (a.pattern or 1)==(w.pattern or 1) and math.abs(a.edge-w.edge)<=1.81 then
            local p=D.pair(a,w,s.perks)
            if p then
                count=count+1
                if not best or p.matchPct>best.matchPct or (p.matchPct==best.matchPct and p.gain>best.gain) then best,idx=p,i end
            end
        end
    end
    return idx,best,count
end
-- List candidate partners in bag for single w (same variety singles first, then other singles).
function G.candidates(s,w,excludeIdx,fromShop)
    ---@type table[]
    local out={}
    if not w or w.b then return out end
    for i,a in ipairs(s.bag) do
        if not a.b and not a.reserved and (fromShop and not a.retail or not fromShop and i~=excludeIdx) then
            local p,reason,pct=D.pair(a,w,s.perks)
            if p or a.type==w.type then
                out[#out+1]={idx=i,fruit=a,pair=p,pct=p and p.matchPct or pct or 0,reason=reason}
            end
        end
    end
    table.sort(out,function(x,y)
        if (x.pair~=nil)~=(y.pair~=nil) then return x.pair~=nil end
        return x.idx<y.idx
    end)
    return out
end
-- Check whether any single in bag can achieve a strictly higher matchPct with either half of an existing pair.
function G.betterForPair(s,pairIdx)
    local p=s.bag[pairIdx]
    if not p or not p.b or p.card or p.reserved then return nil end
    local oldPct=D.pairPct(p)
    local best=nil
    for i,v in ipairs(s.bag) do
        if i~=pairIdx and not v.b and not v.reserved then
            for side=1,2 do
                local keeper=side==1 and p.a or p.b
                local np=D.pair(keeper,v,s.perks)
                if np and np.matchPct>oldPct+.05 then
                    if not best or np.matchPct>best.newPair.matchPct then
                        best={singleIdx=i,keepSide=side,newPair=np,oldPct=oldPct,deltaPct=math.floor((np.matchPct-oldPct)*10+.5)/10}
                    end
                end
            end
        end
    end
    return best
end
-- Split a player-matched pair back into its two singles so they can be re-paired with better mates.
function G.split(s,i)
    if s.stage~="market" then return false end
    local p=s.bag[i]
    if not p or not p.b or p.card or p.reserved then return false end
    if not s.business and #s.bag+1>52 then return false end
    table.remove(s.bag,i)
    s.bag[#s.bag+1]=p.a
    s.bag[#s.bag+1]=p.b
    return true
end
-- Replace one walnut in an existing pair with a better-matching single from the bag; return old mate to bag.
function G.recombine(s,pairIdx,keepSide,singleIdx)
    if s.stage~="market" or pairIdx==singleIdx then return nil end
    local p,v=s.bag[pairIdx],s.bag[singleIdx]
    if not p or not p.b or p.card or p.reserved or not v or v.b or v.reserved then return nil end
    local keeper=keepSide==1 and p.a or p.b
    local dropped=keepSide==1 and p.b or p.a
    local np=D.pair(keeper,v,s.perks)
    if not np then return nil end
    table.remove(s.bag,math.max(pairIdx,singleIdx))
    table.remove(s.bag,math.min(pairIdx,singleIdx))
    s.bag[#s.bag+1]=dropped
    s.bag[#s.bag+1]=np
    if not s.star or np.value>s.star.value then s.star=np end
    record(s,np.value-np.cost,D.title(keeper).." · "..np.grade)
    return #s.bag
end
-- A rescue never credits an arena run, nor can it be claimed with saleable stock.
function G.rescue(s)
    if not s.business or s.stage~="market" or #s.bag>0 or #s.sealed>0 or G.canBuy(s) or s.cash>=60 then return false end
    earn(s,150-s.cash)
    s.rerolled=false
    return true
end
function G.canCard(a)
    return a and not a.b and (a.value or 0)>0
end
function G.cardPair(a)
    if not G.canCard(a) then return end
    local b={}
    for k,v in pairs(a) do if k~="reserved" and k~="rub" then b[k]=v end end
    b.cost,b.seed,b.cardMate=0,a.seed%98000+1,true
    local mult=require("Walnut/Shape").rareRibs(a) and 5.45 or 4.90
    local value=math.floor(2*a.value*mult+.5)
    return {a=a,b=b,grade="双生绝配",mult=mult,matchPct=100.0,value=value,cost=a.cost,gain=value-2*a.value,card=true}
end
function G.applyTicket(s,token)
    if not s.business or not token then return false end
    for i,a in ipairs(s.bag) do
        if a.reserved==token and G.canCard(a) then
            a.reserved=nil
            local pair=G.cardPair(a)
            s.bag[i]=pair
            s.pairs=s.pairs+1
            Telemetry.trackPair(s,pair,D.title(a),"配对卡合成")
            Telemetry.milestone("new_user","首次配成对子")
            return i
        end
    end
    return false
end
-- Rewarded ad #1: Arena reached opening limit -> watch ad for +6 more walnuts (max 2 times per run).
function G.adExtraUsed(s) return math.floor(((s and s.extraLimit) or 0)/6) end
function G.adExtraLeft(s) return math.max(0,G.MAX_AD_EXTRA-G.adExtraUsed(s)) end
function G.adArenaExtra(s)
    if s.business or s.stage~="market" or not G.closed(s) or G.adExtraLeft(s)<=0 then return false end
    s.extraLimit=(s.extraLimit or 0)+6
    s.stock=D.basket(s)
    s.selected=bestAffordable(s)
    s.rerolled=false
    return true
end
-- Rewarded ad #2: Arena cannot afford the selected walnut (or any walnut) -> watch ad for +1,000 chips (max 2 times per run).
function G.adFundUsed(s) return math.floor(((s and s.adFund) or 0)/1000) end
function G.adFundLeft(s) return math.max(0,G.MAX_AD_FUND-G.adFundUsed(s)) end
function G.needsArenaFund(s)
    if not s or s.business or s.stage~="market" or G.closed(s) or G.adFundLeft(s)<=0 then return false end
    local w=s.stock and s.stock[s.selected]
    return not G.canBuy(s) or (w~=nil and w.cost>s.cash)
end
function G.adArenaFund(s)
    if not G.needsArenaFund(s) then return false end
    s.adFund=(s.adFund or 0)+1000
    s.cash=s.cash+1000
    if not s.stock[s.selected] then s.selected=bestAffordable(s) end
    return true
end
-- Rewarded ad #3: Warehouse "未开" filter -> watch ad for 3 random sealed green walnuts.
function G.adFreeSealed(s)
    if not s.business or s.stage~="market" then return false end
    local savedEvent=s.event
    local batch=D.basket(s,true)
    s.event=savedEvent
    for i=1,3 do
        local w=batch[i]
        if w then
            w.cost=0
            w.guarantee=0
            w.insight=D.guaranteeInfo(w).rule
            s.sealed[#s.sealed+1]=w
        end
    end
    return true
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
    if w.repair~=nil and (not amount(w.repair) or w.repair<1 or w.repair>4) then return false end
    if w.tree~=nil or w.skinGrade~=nil or w.bone~=nil or w.oil~=nil then
        if not (amount(w.tree) and w.tree>=1 and w.tree<=4 and amount(w.skinGrade) and w.skinGrade>=1 and w.skinGrade<=4
            and amount(w.bone) and w.bone>=1 and w.bone<=3 and amount(w.oil) and w.oil>=1 and w.oil<=3) then return false end
    end
    return Care.valid(w) and Rub.valid(w.rub) and D.varieties[w.type] and amount(w.seed) and amount(w.bid) and w.ribs>=2 and w.ribs<=4 and
        w.edge>0 and w.height>0 and w.belly>0 and w.weight>0 and w.form>0 and w.defect>=0 and w.defect<=4 and
        (w.ripe==nil or (w.ripe>=0 and w.ripe<=2)) and (w.guarantee==nil or (w.guarantee>=0 and w.guarantee<=3))
end
function G.validStored(w,sealed)
    return (not sealed or (not w.b and not w.rub)) and fruit(w)
end
-- Only the store can supply a verified inventory baseline. In that case it
-- validates changed chunks separately, before publishing the new index.
function G.valid(s,checkPagesSeparately)
    if type(s)~="table" or not amount(s.cash) or not amount(s.opened)
        or (s.startCash~=nil and (not amount(s.startCash) or s.startCash<1000 or s.startCash>100000))
        or (s.extraLimit~=nil and not amount(s.extraLimit))
        or (s.adFund~=nil and not amount(s.adFund))
        or (s.lossStreak~=nil and not amount(s.lossStreak))
        or (not s.business and s.opened>G.limit(s))
        or not amount(s.seed) or s.seed==0 or not amount(s.sold) or not amount(s.paid)
        or G.baseCapital(s)+s.sold-s.paid~=s.cash or type(s.perks)~="table" or #s.perks~=6
        or not amount(s.full) or s.full>s.opened or not amount(s.high) or not amount(s.pairs) then return false end
    for _,name in ipairs({"bag","shop","stock","offers"}) do if type(s[name])~="table" then return false end end
    if s.sealed~=nil then
        if type(s.sealed)~="table" or not s.business and #s.sealed>0 then return false end
        if not checkPagesSeparately then
            for _,v in ipairs(s.sealed) do if not G.validStored(v,true) then return false end end
        end
    end
    if s.street then
        local b=s.street
        if not s.business or type(b)~="table" or not amount(b.seed) or b.seed<1 or
            type(b.sold)~="table" or type(b.targets)~="table" or #b.targets>=G.STANDS then return false end
        for _,w in ipairs(b.targets) do
            if not D.varieties[w.type] or not amount(w.ribs) or w.edge<=0 or w.height<=0 or w.belly<=0
                or not amount(w.pattern) or type(w.tone)~="number" then return false end
        end
    end
    if #s.shop>3 or not s.business and #s.bag>52 then return false end
    if not checkPagesSeparately then
        for _,w in ipairs(s.bag) do if not fruit(w) then return false end end
    end
    for _,list in ipairs({s.shop,s.stock}) do for _,w in ipairs(list) do if not fruit(w) then return false end end end
    if s.latest and (s.latest.b or not fruit(s.latest)) then return false end
    if s.star and not fruit(s.star) or s.bestWindow and not fruit(s.bestWindow) then return false end
    if s.business and s.stage=="end" then return false end
    if s.stage=="end" then return s.cash==s.final and #s.bag==0 end
    if s.stage=="market" then return s.current==nil and #s.stock==(G.closed(s) and 0 or 3) and D.events[s.event]~=nil end
    if s.stage=="perk" then return false end
    return (s.stage=="knife" or s.stage=="window" or s.stage=="clean" and s.current and s.current.rub and s.current.rub.clean or s.stage=="result") and fruit(s.current) and (#s.stock==0 or s.business and #s.stock==3)
end
return G
