local D=require("Walnut/Data")
local Bench=require("Walnut/CareBench")
local Guide=require("Walnut/Guide")
local Rub=require("Walnut/Rub")
local G=require("Walnut/GameState")
local Stage=require("Walnut/StageWidget")
local Audio=require("Walnut/Audio")
local Store=require("Walnut/Store")
local Rank=require("Walnut/Rank")
local Drawers=require("Walnut/Drawers")
local Notes=require("Walnut/UpdateNotes")
local Ads=require("Walnut/Ads")
local Telemetry=require("Walnut/Telemetry")
local App={}
App.__index=App
local min,max,abs,sin=math.min,math.max,math.abs,math.sin
local function seed()
    local ticks=time and time.systemTime or 0
    return (os.time()%2147483647+math.floor(tonumber(ticks) or 0)+math.random(1,90000000))%2147483647
end
function App.new(st)
    local self=setmetatable({clock=0,hits={},lock=0,store=st or Store.open(seed()),index=1,boardPage=1,page="market",
        yaw=0,tilt=14,velocity=0,age=0,toastTime=0,dx=0,selectedAt=0,spec={},modalStack={},openOrigin="market",renameEpoch=0},App)
    self.radius=.245
    self.face=1
    self.s=self.store.data.business
    self:syncCashAnchor()
    self.rank=Rank.new(self.store)
    local active=self.s.current
    local q=active and active.rub and active.rub.rotation
    if q then self.spin=Quaternion(q[1],q[2],q[3],q[4]):Normalized() end
    if self.store.locked or self.store.recovered then self:message(self.store.status) end
    return self
end
function App:message(str)
    self.toast=str
    self.toastTime=1.78
end
-- Keep money-change animation anchored to the active mode without false triggers on mode switch/reset.
function App:syncCashAnchor()
    local c=(self.s and self.s.cash) or 0
    self.cashTrackState=self.s
    self.cashLast=c
    self.cashDisplay=c
    self.cashRoll=nil
    self.cashFxList={}
end
function App:checkCashChange()
    local s=self.s
    if not s then return end
    if self.cashTrackState~=s then
        self:syncCashAnchor()
        return
    end
    local nowCash=s.cash or 0
    local prev=self.cashLast
    if prev==nil then
        self.cashLast=nowCash
        self.cashDisplay=nowCash
        return
    end
    local delta=nowCash-prev
    if delta==0 then return end
    self.cashLast=nowCash
    local amt=abs(delta)
    local dur=amt>=500 and .48 or .32
    self.cashRoll={from=self.cashDisplay or prev,to=nowCash,t=0,dur=dur,dir=delta>0 and 1 or -1}
    -- Choose target coin badge position based on active screen (business top-left vs arena capital bar).
    local h=self.h or 844
    local inArenaBar=(not s.business and s.stage=="market" and self.page=="market" and not self.modal)
    local tx=inArenaBar and 67 or 30
    local ty=inArenaBar and 94 or 32
    local fxX=inArenaBar and 126 or (self.modal=="catalog" and 195 or 96)
    local fxY=inArenaBar and 122 or (self.modal=="catalog" and 94 or (delta>0 and 108 or 96))
    local sx=self.modal=="catalog" and 290 or 195
    local sy=self.modal=="catalog" and (h-112) or (h*.72)
    local coins=delta>0 and (amt>=1000 and 14 or amt>=300 and 10 or 6) or (amt>=400 and 7 or 4)
    self.cashFxList=self.cashFxList or {}
    self.cashFxList[#self.cashFxList+1]={
        delta=delta,t=0,dur=delta>0 and 1.15 or .92,
        tx=tx,ty=ty,fx=fxX,fy=fxY,sx=sx,sy=sy,coins=coins,
    }
    if #self.cashFxList>4 then table.remove(self.cashFxList,1) end
    if delta>0 then
        Audio.play(amt>=300 and "cash_big" or "cash",amt>=300 and .86 or .82)
    else
        Audio.play("spend",.78)
    end
end
function App:resetView()
    if self.bench then Bench.cancel(self) self.bench=nil end
    self.down=nil
    self.soldReveal=nil
    self.yaw,self.tilt,self.velocity=0,15,0
    self.spin,self.grabYaw,self.grabTilt=nil,nil,nil
    self.inspectOnly=false
    self.cleaning=false
    self.face=1
    self.overlay=false
    self.brush=nil
    self.readTime=nil
    self.rubDirty,self.rubSince,self.lastRubSave=false,nil,nil
    self.manual=nil
    self.trial=nil
    self.rawHold=nil
    self.patina=false
    self.single=false
    self.selectedAt=self.clock
    self.age=0
end
function App:recordTrial(anchor,mate,pair,pct,pairSwap)
    local tr=self.trial
    if not tr or tr.anchor~=anchor or ((tr.pairSwap~=nil)~=(pairSwap~=nil)) then
        tr={anchor=anchor,tried={},bestPct=0,bestFruit=nil,lastPct=nil,prevPct=0,curPct=0,at=self.clock,isNewBest=false,pairSwap=pairSwap}
        self.trial=tr
    end
    local prev=tr.curPct or 0
    local shownPct=pct or (pair and pair.matchPct) or 0
    local alreadyTried=tr.tried[mate]~=nil
    if not alreadyTried and tr.curPct>0 then tr.lastPct=tr.curPct end
    if alreadyTried and tr.curPct>0 and tr.curFruit~=mate then tr.lastPct=tr.curPct end
    tr.tried[mate]=shownPct
    local newBest=false
    local baseLine=pairSwap and pairSwap.oldPct or tr.bestPct
    if pair and shownPct>baseLine+.05 then
        newBest=true
    end
    if pair and shownPct>tr.bestPct then
        tr.bestPct=shownPct
        tr.bestFruit=mate
    end
    tr.prevPct=prev
    tr.curPct=shownPct
    tr.curFruit=mate
    tr.at=self.clock
    tr.isNewBest=newBest
    return tr
end
function App:pushModal(name)
    if self.modal and self.modal~=name then
        self.modalStack[#self.modalStack+1]=self.modal
    end
    self.modal=name
end
function App:popModal()
    local prev=table.remove(self.modalStack)
    self.modal=prev
end
-- Sync current business page, session state, and discrete ad-entry offers (never called inside render/update loops).
function App:syncPage()
    local s=self.s
    if not s then return end
    local page,phase="经营市集","lobby"
    local offerTag,offerScene=nil,nil
    if self.bench then
        page,phase="盘玩台","gameplay"
    elseif self.guide then
        page,phase="核桃图鉴","lobby"
    elseif self.modal=="catalog" or self.modal=="openAllConfirm" or self.modal=="openAllResult" then
        page,phase="我的仓库","lobby"
        if s.business and self.modal=="catalog" and self.filter=="sealed" then
            offerTag,offerScene="warehouse_sealed3","仓库未开匣"
        end
    elseif self.modal=="rank" then
        page,phase="盈利榜","lobby"
    elseif self.modal=="arena" or self.modal=="raceMenu" then
        page,phase="竞技场入口","lobby"
    elseif self.booth then
        page,phase="成品街","lobby"
        if s.business then offerTag,offerScene="finished_street_refresh","成品街" end
    elseif s.stage=="knife" or s.stage=="window" then
        page,phase="开皮擦窗","gameplay"
    elseif s.stage=="clean" then
        page,phase="刷洗核桃","gameplay"
    elseif s.stage=="result" then
        page,phase="开果结算","settlement"
    elseif s.stage=="end" then
        page,phase="竞技场结算","settlement"
    elseif not s.business then
        page,phase="竞技场市集","gameplay"
        if s.stage=="market" and self.page=="market" then
            if G.closed(s) then
                if G.adExtraLeft(s)>0 then
                    offerTag,offerScene="arena_extra6","竞技场收摊"
                end
            elseif G.needsArenaFund(s) then
                offerTag,offerScene="arena_fund1000","竞技场缺筹码"
            end
        end
    elseif self.page=="bag" then
        local w=s.bag[self.index]
        page=(not self.single or (w and w.b)) and "仓库配对" or "藏品鉴赏"
        phase="gameplay"
    end
    Telemetry.setPage(page,phase)
    Telemetry.syncSessionState(s)
    local offerKey=offerTag and (offerTag..":"..page..":"..tostring(self.filter or "")..":"..tostring(s.opened or 0)) or nil
    if offerTag and offerKey~=self.lastOfferKey then
        self.lastOfferKey=offerKey
        Ads.offer(offerTag,offerScene)
    elseif not offerTag then
        self.lastOfferKey=nil
    end
end
function App:openCatalog(filter,keepFruit)
    self:go("bag")
    self.modalStack={}
    local chosen=filter
    if not chosen and keepFruit then
        if keepFruit.b then chosen="pair"
        else
            local foundSealed=false
            for _,v in ipairs(self.s.sealed) do if v==keepFruit then foundSealed=true break end end
            chosen=foundSealed and "sealed" or "single"
        end
    end
    if not chosen then
        -- Keep last valid filter if it has items, otherwise smart-pick a non-empty category.
        local prev=self.filter
        if prev=="sealed" or prev=="single" or prev=="pair" then
            if #Drawers.items(self.s,prev)>0 then chosen=prev end
        end
    end
    self.filter=Drawers.defaultFilter(self.s,chosen)
    self.catalogPage=1
    self.catalogSel=1
    self.catalogFruit=keepFruit
    self.catalogLocate=(keepFruit~=nil)
    self.modal="catalog"
end
-- Keep the original stand and position for checkout, even when filtered.
local pageSize=24
function App:streetPage(number)
    local b=self.booth
    local rows=b.only and b.hits or b.all
    b.pages=max(1,math.ceil(#rows/pageSize))
    b.page=(number-1)%b.pages+1
    self.streetPageNumber=b.page
    b.detail,b.layout=nil,nil
    self.index=nil
    b.visible={}
    for i=(b.page-1)*pageSize+1,min(b.page*pageSize,#rows) do
        b.visible[#b.visible+1]=rows[i]
    end
end
function App:loadStreet(page)
    local b={all={},hits={},only=self.onlyMatched}
    self.booth=b
    local pool=G.matchPool(self.s)
    for n=1,G.STANDS do
        for slot,w in ipairs(G.stand(self.s,n)) do
            local row={n=n,slot=slot,w=w,id=#b.all+1}
            b.all[row.id]=row
            local idx,p,count=G.bestMatch(self.s,w,pool[w.type] or {})
            if p then
                row.match={idx=idx,pair=p,count=count}
                b.hits[#b.hits+1]=row
            end
        end
    end
    table.sort(b.hits,function(l,r)
        local x,y=l.match.pair.matchPct,r.match.pair.matchPct
        if x==y then return l.id<r.id end
        return x>y
    end)
    local pages=math.ceil(#(b.only and b.hits or b.all)/pageSize)
    self:streetPage(max(1,min(page,pages)))
end
function App:streetLayout()
    local b=self.booth
    if b.layout and b.layout.h==self.h then return b.layout end
    local slots={}
    local pitch=(self.h-244)/6
    local h=min(112,pitch-5)
    for i,row in ipairs(b.visible) do
        slots[i]={fruit=row.w,x=12+(i-1)%4*93,y=99+math.floor((i-1)/4)*pitch,
            size=87,height=h,market=true,match=row.match}
    end
    local grid={slots=slots,street=true,h=self.h}
    if b.detail then
        local w,m=b.detail.w,b.detail.match
        local top=math.floor((self.h-338)/2)
        grid.top=top
        local function image(f,x)
            slots[#slots+1]={fruit=f,x=x,y=top+54,size=132,height=127,market=true,front=true}
        end
        if m then image(m.pair.a,53) end
        image(w,m and 205 or 129)
    end
    b.layout=grid
    return grid
end
function App:go(page,i)
    self:resetView()
    self.page=page
    self.booth=nil
    self.modal=nil
    self.modalStack={}
    local s=self.s
    if page=="shop" and s.business then
        self:loadStreet(self.streetPageNumber or 1)
        return
    end
    if page=="shop" then
        local best=0
        for j,w in ipairs(s.shop) do
            local _,p=G.bestMatch(s,w)
            if p and p.matchPct>best then best=p.matchPct i=j end
        end
    end
    self.index=i or (page=="bag" and max(1,#s.bag) or 1)
    if page=="bag" and s.business and s.bag[self.index] then self.single=not s.bag[self.index].b end
end
function App:partner()
    local s=self.s
    if self.trial and self.trial.pairSwap then
        local sw=self.trial.pairSwap
        local v=s.bag[sw.singleIdx]
        return v,sw.singleIdx
    end
    if self.single then return nil end
    if self.booth then return end
    local w=(self.page=="shop" and s.shop or s.bag)[self.index]
    if not w or w.b then return nil end
    local idx=self.manual
    if not idx then
        -- Start with the first candidate (so the player discovers higher % by trying mates!).
        local cands=G.candidates(s,w,self.index,self.page=="shop")
        if #cands>0 then idx=cands[1].idx
        elseif self.page=="shop" then
            for i=#s.bag,1,-1 do if not s.bag[i].b and not s.bag[i].retail then idx=i break end end
        end
    end
    return s.bag[idx],idx
end
-- Keep warehouse views strictly separated:
-- single inspection steps only among singles, pair view steps only among pairs,
-- and trial/swap matching steps only among candidate mates (never jumping back to single view!).
function App:bagNavInfo()
    local s=self.s
    if self.page=="shop" then
        local n=#s.shop
        return {mode="shop",pos=self.index,total=n,canStep=n>1,label=n>1 and (self.index.." / "..n) or nil}
    end
    local w=s.bag[self.index]
    if not w then return {mode="empty",pos=0,total=0,canStep=false} end
    if w.b and self.trial and self.trial.pairSwap then
        local sw=self.trial.pairSwap
        local keeper=sw.keepSide==1 and w.a or w.b
        local cands=G.candidates(s,keeper,sw.pairIdx,false)
        local pos=1
        for ci,c in ipairs(cands) do if c.idx==sw.singleIdx then pos=ci break end end
        return {mode="pairSwap",cands=cands,pos=pos,total=#cands,canStep=#cands>1,label="换伴试配 · 实时调优"}
    elseif w.b then
        local indices=Drawers.sortIndices(s,true)
        local pos=1
        for k,idx in ipairs(indices) do if idx==self.index then pos=k break end end
        local n=#indices
        return {mode="pair",indices=indices,pos=pos,total=n,canStep=n>1,label=n>1 and ("对子 "..pos.." / "..n) or "已成对子"}
    elseif not self.single then
        local cands=G.candidates(s,w,self.index,false)
        local _,matchedIdx=self:partner()
        local pos=1
        for ci,c in ipairs(cands) do if c.idx==matchedIdx then pos=ci break end end
        local n=#cands
        return {mode="match",cands=cands,pos=pos,total=n,canStep=n>1,label=n>1 and ("配对试碰 · 候选 "..pos.." / "..n) or "配对试碰"}
    else
        local indices=Drawers.sortIndices(s,false)
        local pos=1
        for k,idx in ipairs(indices) do if idx==self.index then pos=k break end end
        local n=#indices
        return {mode="single",indices=indices,pos=pos,total=n,canStep=n>1,label=n>1 and ("单只 "..pos.." / "..n) or nil}
    end
end
-- 5-tier emotional outcome classification:
-- 1="ruin"(归零/大赔), 2="loss"(小赔), 3="even"(平), 4="win"(小涨), 5="big"(切大涨)
local function outcomeTier(w)
    local pay,_,isRefund=D.payout(w)
    local cost=w.cost or 0
    if pay==0 then return "ruin" end
    if cost<=0 then
        if pay>=500 then return "big" end
        if pay>=120 then return "win" end
        return "even"
    end
    local ratio=pay/cost
    local net=pay-cost
    if ratio>=2.5 and net>=120 then return "big" end
    if ratio>1.15 and net>=15 then return "win" end
    if ratio>=.90 or (isRefund and ratio>=.99) then return "even" end
    if ratio>.45 then return "loss" end
    return "ruin"
end
local function tierAudio(tier)
    if tier=="big" then return "big",1.0
    elseif tier=="win" then return "ding",.90
    elseif tier=="even" then return "pick",.85
    elseif tier=="loss" then return "drop",.58
    else return "drop",1.0 end
end
function App:startFx(kind,lock,coins)
    self.fx={kind=kind,t=0,coins=coins}
    self.lock=lock or .16
end
function App:switchMode(s)
    self:cancelPointer()
    Ads.dispose()
    self.s=s
    self:syncCashAnchor()
    self:go("market")
    self.fx=nil
    local q=s.current and s.current.rub and s.current.rub.rotation
    if q then self.spin=Quaternion(q[1],q[2],q[3],q[4]):Normalized() end
    self.lock=.25
end
function App:fresh()
    Ads.dispose()
    local d=self.store.data
    d.run=G.new(seed())
    d.started=true
    Telemetry.milestone("global","首次开启竞技场")
    Telemetry.startArenaRun(d.run.startCash or G.START)
    self:switchMode(d.run)
    if not self.store:commit("arena") then self:message(self.store.status) end
end
function App:watchAd(tag,grantFn,successMsg)
    if Ads.busy() then
        self:message("广告加载中，请稍候")
        return
    end
    local targetState=self.s
    local st=self.store
    Ads.watch({
        tag=tag,
        onReward=function()
            if self.s~=targetState or st.uid~=Store.account() or st.locked then return end
            if grantFn(targetState) then
                if not st:commit(targetState.business and "inventory" or "arena") then self:message(st.status)
                else self:message(successMsg) end
                Audio.play("big")
                self:pose()
            end
        end,
        onFail=function(msg)
            self:message(msg or "广告暂不可用，请稍后重试")
        end,
    })
end
function App:act(k,i)
    local s,st=self.s,self.store
    if st.uid~=Store.account() then return end
    if st.locked and not self.guide and k~="settings" and k~="guide" and k~="close" and k~="help" then
        self:message(st.status)
        return
    end
    local changed=false
    local cue="tap"
    self.lock=.12
    self.toastTime=0
    if k=="adStreet" and self.booth and not self.guide and not self.modal then
        local batch=s.street
        self:watchAd("finished_street_refresh",function(run)
            if run.street~=batch or not G.refreshStreet(run) then return false end
            self.streetPageNumber=1
            if self.booth then self:loadStreet(1) end
            return true
        end,G.STANDS.." 个摊位已换新货")
        return
    elseif k=="adArenaExtra" then
        if s.business or s.stage~="market" or not G.closed(s) then return end
        if G.adExtraLeft(s)<=0 then
            self:message("本局加开次数已用完（限 "..G.MAX_AD_EXTRA.." 次）")
            return
        end
        self:watchAd("arena_extra6",function(run)
            if G.adArenaExtra(run) then
                self:resetView()
                return true
            end
            return false
        end,"奖励已发放！本局可再开 6 颗青皮")
        return
    elseif k=="adArenaFund" then
        if s.business or s.stage~="market" or G.closed(s) then return end
        if G.adFundLeft(s)<=0 then
            self:message("本局领筹码次数已用完（限 "..G.MAX_AD_FUND.." 次）")
            return
        end
        if not G.needsArenaFund(s) then return end
        self:watchAd("arena_fund1000",function(run)
            if G.adArenaFund(run) then
                self:resetView()
                return true
            end
            return false
        end,"筹码已到账！已补充 1,000 竞技筹码")
        return
    elseif k=="adFreeSealed" then
        if not s.business or s.stage~="market" then return end
        self:watchAd("warehouse_sealed3",function(biz)
            if G.adFreeSealed(biz) then
                self.filter="sealed"
                self.catalogPage=1
                self.catalogSel=1
                self.catalogFruit=biz.sealed[#biz.sealed]
                self.catalogLocate=true
                return true
            end
            return false
        end,"已获赠 3 颗随机未开青皮，存入未开匣！")
        return
    end
    if Ads.busy() then
        self:message("广告加载中，请稍候")
        return
    end
    if self.bench and Bench.act(self,k,i) then
        self:syncPage()
        self:pose()
        Audio.play("tap")
        return
    end
    if k=="care" then
        Bench.enter(self,"detail")
        self:syncPage()
        self:pose()
        Audio.play("pick")
        return
    elseif self.guide then
        if k=="backGuide" then self.guide=nil else Guide.action(self.guide,k,i) end
        self:syncPage()
        self:pose()
        Audio.play("tap")
        return
    elseif k=="guide" then
        self.guide=Guide.open(self)
        self:syncPage()
        self:pose()
        cue="slide"
    elseif k=="arena" and s.business then
        self.modalStack={}
        self.modal="arena"
        self.rank:sync(false)
    elseif k=="enter" and s.business and self.modal=="arena" then
        if st.data.started then self:switchMode(st.data.run) else self:fresh() end
    elseif k=="home" then
        self:switchMode(st.data.business)
    elseif k=="rescue" then
        if G.rescue(s) then changed=true self:message("周转金已补至 150 金币") cue=nil end
    elseif k=="catalog" and s.business then
        local keepFruit=(self.page=="bag" and s.bag[self.index]) or nil
        self:openCatalog(nil,keepFruit)
    elseif k=="filter" then
        self.filter=i self.catalogPage=1 self.catalogSel=1 self.catalogFruit=nil self.catalogLocate=nil
    elseif k=="selectCatalog" and self.modal=="catalog" then
        local layout=Drawers.page(self)
        local sl=layout.slots[i]
        if sl then
            self.catalogSel=i
            self.catalogFruit=sl.fruit
            cue="pick"
        end
    elseif k=="openStoredDirect" and self.modal=="catalog" then
        if G.unseal(s,i) then
            local w=s.current
            if w then
                Telemetry.milestone("new_user","买下首颗青皮")
                Telemetry.startWalnutOpen(s,w,D.title(w),D.guaranteeInfo(w).short)
            end
            self.catalogFruit=nil
            self.openOrigin="sealed"
            self:go("market") self.lock=.25 changed=true cue="pick"
        end
    elseif k=="openAllSealedPrompt" and self.modal=="catalog" and s.business then
        if #s.sealed>0 then
            self:pushModal("openAllConfirm")
        else
            cue=nil
        end
    elseif k=="confirmOpenAll" and self.modal=="openAllConfirm" and s.business then
        local sum=G.openAllSealed(s)
        if sum then
            Telemetry.milestone("new_user","买下首颗青皮")
            Telemetry.milestone("new_user","首次一刀开尖")
            Telemetry.milestone("new_user","首次卖出或入库")
            if (s.opened or 0)>=10 then Telemetry.milestone("global","累计开果十颗") end
            for _,rec in ipairs(sum.records) do
                local w=rec.fruit
                Telemetry.startWalnutOpen(s,w,D.title(w),D.guaranteeInfo(w).short)
                Telemetry.endWalnutOpen(w,rec.won and "win" or "lose",rec.payout,rec.way)
            end
            print(string.format("[Walnut] openAllSealed total=%d kept=%d keptVal=%d refund=%d/%d waste=%d",
                sum.total,#sum.kept,sum.keptValue,sum.refundCount,sum.refundCash,sum.wasteCount))
            self.openAllSummary=sum
            self.catalogPage=1
            self.catalogSel=1
            self.catalogFruit=nil
            self.catalogLocate=nil
            self.modal="openAllResult"
            changed=true
            local net=(sum.keptValue or 0)+(sum.refundCash or 0)-(sum.totalCost or 0)
            if (sum.best and sum.best.value>=2000) or net>=500 then cue="big"
            elseif #sum.kept>0 then cue="ding"
            elseif sum.refundCash>0 then cue=nil
            else cue="slide" end
        else
            self:popModal()
            cue=nil
        end
    elseif k=="openAllGoSingle" and self.modal=="openAllResult" then
        local best=self.openAllSummary and self.openAllSummary.best or nil
        self.openAllSummary=nil
        self:openCatalog("single",best)
        cue="pick"
    elseif k=="catalogCare" and self.modal=="catalog" and s.bag[i] then
        if s.bag[i].reserved then self:message("正在核对配对卡，请稍后再试") return end
        local targetFruit=s.bag[i]
        self:go("bag",i)
        self.catalogFruit=targetFruit
        Bench.enter(self,"catalog")
        self:syncPage()
        self:pose()
        Audio.play("pick")
        return
    elseif k=="catalogMatch" and self.modal=="catalog" and s.bag[i] then
        local w=s.bag[i]
        self:go("bag",i)
        if not w.b then
            local cands=G.candidates(s,w,i,false)
            if #cands>0 then
                self.single=false
                self.manual=cands[1].idx
                local p,_,pct=D.pair(cands[1].fruit,w,s.perks)
                self:recordTrial(w,cands[1].fruit,p,pct)
                cue=(p and p.matchPct>=95.5) and "ding" or "pick"
            else
                self.single=true
                cue="pick"
            end
        end
    elseif k=="catalogSell" and self.modal=="catalog" and s.bag[i] then
        if s.bag[i].reserved then self:message("正在核对配对卡，请稍后再试") return end
        local val=G.worth(s,s.bag[i])
        if G.sell(s,i) then
            self.catalogFruit=nil
            if val>0 then
                self:message("已卖出，进账 ¥"..val)
                cue=nil
            else
                self:message("已丢弃废果")
                cue="slide"
            end
            changed=true
        end
    elseif k=="selectStock" and self.modal=="catalog" and s.bag[i] then
        self:go("bag",i)
    elseif k=="catalogPrev" then
        local cur=self.catalogPage or 1
        if cur>1 then
            self.catalogPage=cur-1
            self.catalogSel=1
            self.catalogFruit=nil
            self.catalogLocate=nil
        else
            cue=nil
        end
    elseif k=="catalogNext" then
        local pages=Drawers.page(self).pages
        local cur=self.catalogPage or 1
        if cur<pages then
            self.catalogPage=cur+1
            self.catalogSel=1
            self.catalogFruit=nil
            self.catalogLocate=nil
        else
            cue=nil
        end
    elseif k=="cards" and s.business then
        self.cardPage=1
        self:pushModal("cards")
        self.rank:sync(false)
    elseif k=="pickCard" and s.business then
        local w=s.bag[i]
        if not G.canCard(w) or w.reserved then return end
        local prevStack=self.modalStack
        local prevModal=self.modal
        self:go("bag",i)
        self.modalStack=prevStack
        if prevModal then self.modalStack[#self.modalStack+1]=prevModal end
        self.single=true self.cardTarget=w self.modal="cardConfirm"
    elseif k=="useCard" and s.business and self.modal=="cardConfirm" then
        if self.cardTarget==s.bag[self.index] and self.rank:redeem(self.index) then
            self.modal=nil self.modalStack={} self:message(self.rank.failed and self.rank.status or "正在核对配对卡")
        else self:message(st.dirty and st.status or "暂时无法使用，请稍后再试") end
    elseif k=="cardsPrev" then self.cardPage=math.max(1,self.cardPage-1)
    elseif k=="cardsNext" then self.cardPage=self.cardPage+1
    elseif k=="choice" then
        if not s.stock[i] then return end
        s.selected=i
        self:resetView()
        cue="pick"
    elseif k=="cheaper" then
        for j,v in ipairs(s.stock) do if v.cost<=s.cash then s.selected=j break end end
        self:resetView()
    elseif k=="buySealed" then
        if G.buy(s,s.selected,true) then
            Telemetry.milestone("new_user","买下首颗青皮")
            self:resetView() self:message("原封存入仓库，另两颗还在摊上")
            self.lock=.36 changed=true cue=nil
        end
    elseif k=="stash" then
        local stashedFruit=s.current
        if G.stash(s) then
            if stashedFruit then Telemetry.endWalnutOpen(stashedFruit,"quit",stashedFruit.cost or 0,"原封存回") end
            local fromSealed=(s.business and self.openOrigin=="sealed")
            self.openOrigin="market"
            if fromSealed then self:openCatalog("sealed") else self:go("market") end
            self:message("已原封存回仓库") changed=true cue="pick"
        end
    elseif k=="selectGreen" and self.modal=="catalog" then
        self.greenIndex=i self:pushModal("sealed")
    elseif k=="openStored" and self.modal=="sealed" then
        if G.unseal(s,self.greenIndex) then
            local w=s.current
            if w then
                Telemetry.milestone("new_user","买下首颗青皮")
                Telemetry.startWalnutOpen(s,w,D.title(w),D.guaranteeInfo(w).short)
            end
            self.openOrigin="sealed"
            self:go("market") self.lock=.25 changed=true cue="pick"
        end
    elseif k=="cancelStored" then self:popModal()
    elseif k=="buy" then
        if G.buy(s,s.selected) then
            local w=s.current
            if w then
                Telemetry.milestone("new_user","买下首颗青皮")
                Telemetry.startWalnutOpen(s,w,D.title(w),D.guaranteeInfo(w).short)
            end
            self.openOrigin="market"
            self:resetView()
            changed=true cue=nil self.lock=.26
        end
    elseif k=="face" then
        if i==5 then self.overlay=not self.overlay else self.face=i end
        self.spin,self.grabYaw,self.grabTilt,self.velocity=nil,nil,nil,0
    elseif k=="brush" then
        if s.stage=="window" then self.cleaning=true self.inspectOnly=false end
    elseif k=="sweep" and s.stage=="clean" then
        self:finishSweep() cue="slide"
    elseif k=="fine" then self.radius=.155 self.cleaning=false self.inspectOnly=false
    elseif k=="wide" then self.radius=.245 self.cleaning=false self.inspectOnly=false
    elseif k=="cut" then
        if G.cut(s) then
            Telemetry.milestone("new_user","首次一刀开尖")
            self:resetView()
            self:startFx("cut",.64)
            changed=true cue="cut"
        end
    elseif k=="strip" then
        local theta=self.spec.tilt
        local orientation=self.spin
        if G.strip(s) then
            Telemetry.milestone("new_user","首次一刀开尖")
            self:resetView()
            self:startFx("peel",.74)
            self.fx.fromSpin=orientation
            self.fx.pitch=theta
            changed=true cue="peel"
        end
    elseif k=="closeReveal" then
        local backSealed=(s.business and self.soldReveal and self.soldReveal.returnOrigin=="sealed")
        self.soldReveal=nil
        if backSealed then
            self:openCatalog("sealed")
        else
            self:resetView()
        end
        cue="tap"
    elseif k=="takeBid" or k=="keep" or k=="sellResult" then
        local keep=k=="keep"
        local wasWindow=(k=="takeBid" and s.stage=="window")
        local soldFruit=s.current
        local dealPrice=wasWindow and (soldFruit and G.offer(soldFruit) or 0) or (soldFruit and D.payout(soldFruit) or 0)
        local origin=self.openOrigin
        if G.dispose(s,keep) then
            if soldFruit then
                local settlePayout=wasWindow and dealPrice or (keep and (soldFruit.value or 0) or dealPrice)
                local settleWay=wasWindow and "开窗转手" or keep and "存入仓库" or (dealPrice==0 and "丢弃废果" or "全剥卖出")
                local res=(settlePayout>=(soldFruit.cost or 0)) and "win" or "lose"
                Telemetry.endWalnutOpen(soldFruit,res,settlePayout,settleWay)
                Telemetry.milestone("new_user","首次卖出或入库")
                if s.business and (s.opened or 0)>=10 then Telemetry.milestone("global","累计开果十颗") end
            end
            self.openOrigin="market"
            if wasWindow and soldFruit then
                self:go("market")
                -- Unstripped resale: immediately reveal what the boss peeled open.
                self.soldReveal={fruit=soldFruit,sold=dealPrice,cost=soldFruit.cost,actual=soldFruit.value,at=self.clock,returnOrigin=origin}
                local diff=dealPrice-soldFruit.value
                local revKind
                if dealPrice==0 and soldFruit.value==0 then revKind="ruin"
                elseif diff>=120 or (soldFruit.value==0 and dealPrice>0) then revKind="big"
                elseif diff>0 then revKind="win"
                elseif diff==0 then revKind="even"
                elseif -diff>=180 or (dealPrice>0 and soldFruit.value>=dealPrice*2) then revKind="ruin"
                else revKind="loss" end
                local sfx,vol=tierAudio(revKind)
                Audio.play(sfx,vol)
                cue=nil
                self:startFx(revKind,.28)
            else
                if s.business and origin=="sealed" then
                    self:openCatalog("sealed")
                else
                    self:go("market")
                end
                if keep then
                    cue="pick"
                    local found=false
                    for _,w in ipairs(s.shop) do if G.bestMatch(s,w) then found=true break end end
                    self:message(found and "成品摊有能配对的，去比一比" or s.business and "已存入仓库" or "已收入核桃匣")
                elseif dealPrice>0 then
                    cue=nil
                else
                    -- Discarding a ¥0 waste walnut NEVER plays coin FX or cash audio!
                    cue="slide"
                    self:startFx("discard",.20)
                    self:message("已丢弃废果")
                end
            end
            changed=true self.lock=.28
        end
    elseif k=="shuffle" then
        if G.shuffle(s) then self:resetView() cue="slide" changed=true end
    elseif k=="toBusiness" or k=="toWarehouse" then
        self:switchMode(st.data.business)
        if k=="toWarehouse" and self.s.stage=="market" then
            self:openCatalog()
        end
    elseif k=="arenaHub" then
        self:pushModal("raceMenu")
    elseif k=="shop" and s.business and s.stage=="market" then
        changed=G.openStreet(s)
        self:go("shop")
        Telemetry.milestone("global","首次逛成品街")
        cue=#self.booth.hits>0 and "ding" or "slide"
    elseif self.booth and k=="streetMate" then
        local row=self.booth.detail
        local m=row and row.match
        if not m or m.count<2 then return end
        local candidates=G.candidates(s,row.w,nil,true)
        for j,c in ipairs(candidates) do
            if c.idx==m.idx then
                local mate=candidates[j+1]
                if not mate or not mate.pair then mate=candidates[1] end
                m.idx,m.pair=mate.idx,mate.pair
                self.booth.layout=nil
                cue="ding"
                break
            end
        end
    elseif self.booth and k=="pickGood" then
        local row=self.booth.visible[i]
        if not row then return end
        self.booth.detail,self.booth.layout=row,nil
        cue=row.match and "ding" or "pick"
    elseif self.booth and k=="dismissGood" then
        self.booth.detail,self.booth.layout=nil,nil
    elseif self.booth and k=="onlyMatched" then
        self.onlyMatched=not self.onlyMatched
        self.booth.only=self.onlyMatched
        self:streetPage(1)
        cue="pick"
    elseif self.booth and (k=="prev" or k=="next") then
        self:streetPage(self.booth.page+(k=="prev" and -1 or 1))
        cue="slide"
    elseif k=="market" or k=="shop" or k=="bag" then
        if k=="bag" and s.business then
            self:openCatalog()
        else self:go(k) end
        cue="slide"
    elseif k=="next" or k=="prev" then
        local step=k=="next" and 1 or -1
        local nav=self:bagNavInfo()
        if nav.mode=="match" then
            -- Pairing screen stays strictly in pairing screen: arrows cycle candidate mates only!
            local w=s.bag[self.index]
            local cands=nav.cands
            if not w or not cands or #cands<=1 then return end
            local nextPos=(nav.pos-1+step)%#cands+1
            local nextIdx=cands[nextPos].idx
            local mate=s.bag[nextIdx]
            if not mate or mate.b then return end
            self.manual=nextIdx
            local np,_,pct=D.pair(mate,w,s.perks)
            local tr=self:recordTrial(w,mate,np,pct)
            Audio.play(tr.isNewBest and (pct>=96.5 and "big" or "ding") or (np and (pct>=95.5 and "ding" or "pick") or "tap"))
            return
        elseif nav.mode=="pairSwap" then
            local sw=self.trial and self.trial.pairSwap
            local p=sw and s.bag[sw.pairIdx]
            local cands=nav.cands
            if not p or not p.b or not cands or #cands<=1 then return end
            local keeper=sw.keepSide==1 and p.a or p.b
            local nextPos=(nav.pos-1+step)%#cands+1
            local nextIdx=cands[nextPos].idx
            local v=s.bag[nextIdx]
            if not v or v.b then return end
            sw.singleIdx=nextIdx
            local np,_,pct=D.pair(keeper,v,s.perks)
            local tr=self:recordTrial(keeper,v,np,pct,sw)
            Audio.play(tr.isNewBest and (pct>=97 and "big" or "ding") or (np and "pick" or "tap"))
            return
        elseif nav.mode=="pair" or nav.mode=="single" then
            -- Pairs only step among pairs; singles only step among singles — never mix!
            local indices=nav.indices
            if not indices or #indices<=1 then return end
            local nextPos=(nav.pos-1+step)%#indices+1
            self.index=indices[nextPos]
            local face,overlay=self.face,self.overlay
            self:resetView()
            self.face,self.overlay=face,overlay
            self.single=(nav.mode=="single")
            cue="pick"
        else
            local list=self.page=="shop" and s.shop or s.bag
            if #list<=1 then return end
            self.index=(self.index-1+step)%#list+1
            local face,overlay=self.face,self.overlay
            self:resetView()
            self.face,self.overlay=face,overlay
            cue="pick"
        end
    elseif k=="other" or k=="pickMate" then
        if self.trial and self.trial.pairSwap then
            local sw=self.trial.pairSwap
            local p=s.bag[sw.pairIdx]
            if not p or not p.b then self.trial=nil return end
            local keeper=sw.keepSide==1 and p.a or p.b
            local cands=G.candidates(s,keeper,sw.pairIdx,false)
            if #cands==0 then self:message("仓库里暂无同品种可试配单只") return end
            local nextIdx=i
            if k=="other" then
                local pos=1
                for ci,c in ipairs(cands) do if c.idx==sw.singleIdx then pos=ci break end end
                nextIdx=cands[pos%#cands+1].idx
            end
            local v=s.bag[nextIdx]
            if not v or v.b then return end
            sw.singleIdx=nextIdx
            local np,_,pct=D.pair(keeper,v,s.perks)
            local tr=self:recordTrial(keeper,v,np,pct,sw)
            Audio.play(tr.isNewBest and (pct>=97 and "big" or "ding") or (np and "pick" or "tap"))
            return
        end
        local w=(self.page=="shop" and s.shop or s.bag)[self.index]
        if not w or w.b then return end
        local cands=G.candidates(s,w,self.index,self.page=="shop")
        local nextIdx=i
        if k=="other" then
            local _,idx=self:partner()
            if #cands>1 then
                local pos=0
                for ci,c in ipairs(cands) do if c.idx==idx then pos=ci break end end
                nextIdx=cands[pos%#cands+1].idx
            else
                self:message("库中没有别的同品种单只可试配")
                return
            end
        end
        if not nextIdx or not s.bag[nextIdx] or s.bag[nextIdx].b then
            self:message("匣中没有别的可选单只")
            return
        end
        self.manual=nextIdx
        local mate=s.bag[nextIdx]
        local np,_,pct=D.pair(mate,w,s.perks)
        local tr=self:recordTrial(w,mate,np,pct)
        Audio.play(tr.isNewBest and (pct>=96.5 and "big" or "ding") or (np and (pct>=95.5 and "ding" or "pick") or "tap"))
        return
    elseif k=="enterSwap" then
        local p=s.bag[self.index]
        if not p or not p.b or p.card or p.reserved then return end
        local better=G.betterForPair(s,self.index)
        local keepSide=better and better.keepSide or 1
        local keeper=keepSide==1 and p.a or p.b
        local cands=G.candidates(s,keeper,self.index,false)
        if #cands==0 then
            keepSide=keepSide==1 and 2 or 1
            keeper=keepSide==1 and p.a or p.b
            cands=G.candidates(s,keeper,self.index,false)
        end
        if #cands==0 then
            self:message("仓库里暂无同品种单只可试配换伴")
            return
        end
        local startIdx=better and better.singleIdx or cands[1].idx
        local sw={pairIdx=self.index,keepSide=keepSide,singleIdx=startIdx,oldPct=D.pairPct(p),oldValue=p.value}
        local v=s.bag[startIdx]
        local np,_,pct=D.pair(keeper,v,s.perks)
        local tr=self:recordTrial(keeper,v,np,pct,sw)
        cue=tr.isNewBest and "ding" or "pick"
    elseif k=="swapKeepSide" and self.trial and self.trial.pairSwap then
        local sw=self.trial.pairSwap
        local p=s.bag[sw.pairIdx]
        if not p or not p.b then self.trial=nil return end
        sw.keepSide=sw.keepSide==1 and 2 or 1
        local keeper=sw.keepSide==1 and p.a or p.b
        local v=s.bag[sw.singleIdx]
        if not v or v.b then
            local cands=G.candidates(s,keeper,sw.pairIdx,false)
            if #cands==0 then self.trial=nil return end
            sw.singleIdx=cands[1].idx
            v=s.bag[sw.singleIdx]
        end
        local np,_,pct=D.pair(keeper,v,s.perks)
        local tr=self:recordTrial(keeper,v,np,pct,sw)
        cue=tr.isNewBest and "ding" or "pick"
    elseif k=="cancelSwap" then
        self.trial=nil
        cue="tap"
    elseif k=="confirmRecombine" and self.trial and self.trial.pairSwap then
        local sw=self.trial.pairSwap
        local newIdx=G.recombine(s,sw.pairIdx,sw.keepSide,sw.singleIdx)
        if newIdx then
            local np=s.bag[newIdx]
            Telemetry.trackPair(s,np,D.title(np.a),"换伴重组")
            Telemetry.milestone("new_user","首次配成对子")
            self:go("bag",newIdx)
            self:startFx("pair",.68)
            self:message(string.format("换伴重组成功！%s · %.1f%%（老伴已退回仓库）",np.grade,D.pairPct(np)))
            changed=true cue="big"
        else
            self:message("这两颗尺寸相差太大，无法换伴重组")
        end
    elseif k=="splitPair" then
        local p=s.bag[self.index]
        if not p or not p.b or p.card or p.reserved then return end
        if G.split(s,self.index) then
            self:go("bag",#s.bag)
            self.single=false
            self:message("已拆回两颗单只，可自由重新试配")
            changed=true cue="slide"
        end
    elseif k=="showMatch" then
        self.single=false
        local w=(self.page=="shop" and s.shop or s.bag)[self.index]
        local mate=self:partner()
        if w and mate then
            local np,_,pct=D.pair(mate,w,s.perks)
            self:recordTrial(w,mate,np,pct)
            cue=(np and pct>=95.5) and "ding" or "pick"
        end
    elseif k=="justOne" then self.single=true self.trial=nil
    elseif k=="patina" and not s.business then self.overlay=false self.patina=not self.patina
    elseif k=="order" then
        if self.booth then
            local b=self.booth
            local row=b.detail
            if row and G.order(s,row.slot,row.n,row.w) then
                self:loadStreet(b.page)
                self:message("单只已入库")
                changed=true cue=nil self.lock=.3
            end
        elseif self.page=="shop" then
            local _,mateIndex=self:partner()
            if G.order(s,self.index) then
                self:go("bag",#s.bag)
                self.manual=mateIndex
                self:message("单只已收入核桃匣")
                changed=true cue=nil self.lock=.33
            end
        end
    elseif k=="combine" and self.page=="bag" then
        local _,idx=self:partner()
        if s.bag[idx] and s.bag[idx].reserved or k=="combine" and s.bag[self.index].reserved then self:message("配对卡待核实，暂不能合对") return end
        if G.combine(s,idx,self.index,false) then
            local np=s.bag[#s.bag]
            Telemetry.trackPair(s,np,D.title(np.a),"新配成对")
            Telemetry.milestone("new_user","首次配成对子")
            self:go("bag",#s.bag)
            self:startFx("pair",.68)
            self:message(string.format("结缘成对！%s · %.1f%%（合价 ¥%d）",np.grade,D.pairPct(np),np.value))
            changed=true cue="big"
        end
    elseif k=="sellBag" then
        if s.bag[self.index] and s.bag[self.index].reserved then self:message("正在核对配对卡，请稍后再试") return end
        local soldItem=s.bag[self.index]
        local wasPair=soldItem and soldItem.b~=nil
        local soldVal=soldItem and G.worth(s,soldItem) or 0
        if G.sell(s,self.index) then
            if s.business then
                self:openCatalog(wasPair and "pair" or "single")
            else
                self:go(#s.bag>0 and "bag" or "market",max(1,min(self.index,#s.bag)))
            end
            if soldVal>0 then
                cue=nil
            else
                self:startFx("discard",.20)
                self:message("已丢弃废果")
                cue="slide"
            end
            changed=true
        end
    elseif k=="exit" and not s.business then
        if s.opened<1 and s.paid==0 then self:message("先挑一颗青皮，再结账离场")
        else self:pushModal("exit") end
    elseif k=="confirm" and not s.business and self.modal=="exit" then
        local cap=G.baseCapital(s)
        if st:finish(Rank.day(st.uid)) then
            Telemetry.endArenaRun(s,cap)
            Telemetry.milestone("global","完成首局竞技结算")
            self:go("market")
            self.rank:sync(false)
            if s.record or s.final>=1500 then self:startFx("finish",.55) cue="big" else cue="cash" end
        else self:message(st.status) end
    elseif (k=="again" or k=="reset") and not s.business then
        self:fresh() cue="pick" self.lock=.32
    elseif k=="resetGamePrompt" and s.business then
        self:pushModal("resetGameConfirm")
    elseif k=="confirmResetGame" and self.modal=="resetGameConfirm" then
        if st.data.pending or self.rank.busy then
            self:message("配对卡核实中，请稍后再重置")
            return
        end
        self:cancelPointer()
        Ads.dispose()
        if not st:reset(seed()) then
            self:message(st.status)
            return
        end
        -- Wipe every transient UI/session field so memory matches a brand-new install cleanly.
        self.bench=nil
        self.guide=nil
        self.booth=nil
        self.onlyMatched=nil
        self.soldReveal=nil
        self.filter=nil
        self.catalogPage=1
        self.catalogSel=1
        self.catalogFruit=nil
        self.catalogLocate=nil
        self.openAllSummary=nil
        self.renameBusy=false
        self.renameError=nil
        self.renameDraft=nil
        self.renameEpoch=(self.renameEpoch or 0)+1
        self.streetPageNumber=1
        self.openOrigin="market"
        self.cardTarget=nil
        self.cardPage=1
        self.greenIndex=nil
        self.tagHelpItem=nil
        self.boardPage=1
        self.boardTab=nil
        self.lastOfferKey=nil
        self.s=st.data.business
        self.rank.epoch=self.rank.epoch+1
        self.rank=Rank.new(st)
        self:syncCashAnchor()
        self:go("market")
        self.fx=nil
        self.lock=.32
        self.rank:sync(false)
        self:message("已清空本机存档，重新以 ¥2,000 开局")
        cue="slide"
    elseif k=="tagHelp" and i then
        self.tagHelpItem=i
        self:pushModal("tagHelp")
    elseif k=="settings" then
        self.rank:fetchSelfTapName()
        self:pushModal("settings")
    elseif k=="rename" then
        if self.renameUnsupported then
            self:message("当前环境暂不支持修改昵称")
            cue=nil
        else
            self:openRename()
        end
    elseif k=="confirmRename" and self.modal=="rename" then
        self:submitRename()
        cue=nil
    elseif k=="help" or k=="restart" or k=="guaranteeHelp" then
        self:pushModal(k)
    elseif k=="close" then
        if self.modal=="rename" then
            if self.renameBusy then cue=nil
            else
                self.renameEpoch=(self.renameEpoch or 0)+1
                self.renameError=nil
                self:popModal()
            end
        elseif self.modal=="openAllResult" then
            self.openAllSummary=nil
            self:popModal()
        else
            self:popModal()
        end
    elseif k=="rank" or k=="daily" or k=="total" or k=="retryRank" then
        self.boardPage=1
        self.boardTab=k=="total" and "total" or k=="retryRank" and self.boardTab or "daily"
        self:pushModal("rank")
        self.rank:sync(true,self.boardTab)
    elseif k=="retryCards" then
        if st.dirty then st:commit() end
        self.rank:sync(false)
    elseif k=="local" then self.boardPage=1 self.boardTab="local"
    elseif k=="boardPrev" then self.boardPage=max(1,self.boardPage-1)
    elseif k=="boardNext" then self.boardPage=self.boardPage+1
    elseif k=="save" then
        self:captureRub()
        if st:commit() then
            self.rubDirty,self.rubSince=false,nil
            self.rank:sync(false)
        end
        self:message(st.status)
    elseif k=="music" or k=="sound" then
        st.data.prefs[k]=not st.data.prefs[k]
        Audio.refresh()
        changed=true
    elseif k=="notes" then
        self:pushModal("notes")
        changed=Notes.MarkRead(st.data.prefs)
    end
    -- Arena actions only change the inline run. These business actions
    -- append, remove or replace whole items, never edit surviving items.
    local scope
    if not s.business then scope="arena"
    elseif k=="shuffle" or k=="cut" or k=="strip" or k=="buy" or k=="takeBid" or k=="sellResult" then scope="rub"
    elseif k=="sellBag" or k=="catalogSell" or k=="combine" or k=="splitPair" or k=="confirmRecombine"
        or k=="order" or k=="keep" or k=="buySealed" or k=="stash" or k=="openStored"
        or k=="openStoredDirect" or k=="confirmOpenAll" then scope="inventory" end
    if changed and not st:commit(scope) then self:message(st.status) end
    self:checkCashChange()
    self:syncPage()
    if cue then Audio.play(cue) end
end
function App:openRename()
    local cur=self.rank:myNickname() or ""
    self.renameDraft=cur
    self.renameError=nil
    self.renameBusy=false
    self.renameEpoch=(self.renameEpoch or 0)+1
    local field=self.renameInput
    if field then
        field:SetValue(cur)
        local okLen,n=pcall(utf8.len,cur)
        field:SetState({cursorPos=(okLen and n) or 0,selectionStart=nil,selectionEnd=nil})
    end
    self:pushModal("rename")
end
function App:submitRename()
    if self.renameBusy then return end
    if self.renameUnsupported then
        self.renameError="当前环境暂不支持修改昵称"
        return
    end
    local st=self.store
    local uid=st.uid
    if uid=="guest" or Store.account()~=uid then
        self.renameError="请先登录 TapTap 账号后再修改昵称"
        return
    end
    if st.locked then
        self.renameError=st.status
        return
    end
    local raw=(self.renameInput and self.renameInput:GetValue()) or self.renameDraft or ""
    if raw:find("[%c]") then
        self.renameError="昵称含无效控制字符，请重新输入"
        return
    end
    local trimmed=raw
    local prev
    repeat
        prev=trimmed
        trimmed=trimmed:gsub("^%s+",""):gsub("%s+$",""):gsub("^\u{3000}+",""):gsub("\u{3000}+$","")
    until trimmed==prev
    if #trimmed==0 then
        self.renameError="请输入 1~8 个字的昵称"
        return
    end
    local okLen,charLen=pcall(utf8.len,trimmed)
    if not okLen or not charLen or charLen<=0 then
        self.renameError="昵称含无效字符，请重新输入"
        return
    end
    if charLen>8 then
        self.renameError="昵称最多 8 个字，请缩短后重试"
        return
    end
    local clean=Rank.cleanName(trimmed,8)
    if not clean then
        self.renameError="昵称无效，请重新输入"
        return
    end
    if clean==self.rank:myNickname() then
        self.renameError="新昵称与当前一致"
        return
    end
    if not CheckText then
        self.renameUnsupported=true
        self.renameError="当前环境暂不支持修改昵称"
        return
    end
    self.renameBusy=true
    self.renameError=nil
    self.renameEpoch=(self.renameEpoch or 0)+1
    local reqEpoch=self.renameEpoch
    print("[Walnut] rename check start:",clean)
    coroutine.start(function()
        local allowed,reason=CheckText(clean)
        print("[Walnut] rename check done:",tostring(allowed),tostring(reason))
        if self.renameEpoch~=reqEpoch or self.store~=st or st.uid~=uid or Store.account()~=uid then return end
        self.renameBusy=false
        if allowed then
            local prefs=st.data.prefs
            local oldNick,oldPending=prefs.nickname,prefs.nickPending
            prefs.nickname=clean
            prefs.nickPending=true
            if not st:commit("rub") then
                prefs.nickname,prefs.nickPending=oldNick,oldPending
                self.renameError=st.status
                return
            end
            self.rank:saveNickname(clean)
            self.renameDraft=clean
            self.renameError=nil
            if self.modal=="rename" then self:popModal() end
            self:message("榜单昵称已改为："..clean)
            Audio.play("ding")
        elseif reason=="reject" or reason=="review" then
            self.renameError="该昵称未通过审核，请换一个"
        elseif reason=="UNSUPPORTED_ENVIRONMENT" then
            self.renameUnsupported=true
            self.renameError="当前环境暂不支持修改昵称"
        elseif reason=="NOT_LOGGED_IN" or reason=="NO_PROJECT_ID" or reason=="UNAUTHORIZED" then
            self.renameError="请先登录 TapTap 账号后再修改昵称"
        elseif reason=="TEXT_TOO_LARGE" then
            self.renameError="昵称过长，请缩短后重试"
        elseif reason=="EMPTY_TEXT" or reason=="INVALID_TEXT" then
            self.renameError="昵称含无效字符，请重新输入"
        elseif reason=="BUSY" or reason=="RATE_LIMITED" then
            self.renameError="操作太频繁，请稍后再试"
        else
            self.renameError="昵称审核失败，请稍后重试"
        end
    end)
end
function App:pick(x,y)
    for i=#self.hits,1,-1 do
        local b=self.hits[i]
        if x>=b.x and y>=b.y and x<=b.x+b.w and y<=b.y+b.h then return b end
    end
end
function App:captureRub()
    local w=self.s.current
    if w and w.rub then
        local q=self.spin
        w.rub.rotation=q and {q.w,q.x,q.y,q.z} or nil
    end
end
function App:saveRub(coalesce)
    if not self.rubDirty then return end
    self:captureRub()
    if coalesce and self.lastRubSave and self.clock-self.lastRubSave<(self.store.quiet or .4) then return end
    self.lastRubSave=self.clock
    self.rubDirty,self.rubSince=false,nil
    if not self.store:commit("rub") then self:message(self.store.status) end
end
function App:finishSweep()
    if self.s.stage~="clean" or self.fx then return end
    self:cancelPointer()
    self:startFx("sweep",1.05)
    self.fx.spin=self.spin
end
function App:stamp(x,y,depth,pass,initial)
    local p=initial or Stage.contact(x,y)
    if not p then self.brush=nil return end
    local s=self.s
    local wash=s.stage=="clean" or self.cleaning
    local radius=wash and (s.stage=="clean" and .26 or .195) or self.radius
    local changed,reported=Rub.stamp(s,p.x,p.y,p.z,radius,wash and 13 or depth,wash,pass)
    local b=self.brush or {}
    b.x,b.y,b.depth,b.wash=x,y,depth,wash
    self.brush=b
    if not changed then return end
    self.rubSince=self.rubSince or self.clock
    self.rubDirty=true
    self.lastGrit=self.clock
    if reported then
        local e=s.current.rub.events[1]
        self.readTime=self.clock
        if self.clock-(self.lastRubCue or -1)>.25 then
            self.lastRubCue=self.clock
            Audio.play(e.delta>0 and "ding" or "drop",.54)
        end
    elseif self.clock-(self.lastScrape or -1)>.18 then
        self.lastScrape=self.clock Audio.play("slide",.9)
    end
end
function App:cancelPointer()
    self.rawHold=nil
    if self.bench then Bench.cancel(self) end
    self.down=nil
    self.brush=nil
    self.velocity=0
    self:saveRub()
end
function App:pointer(phase,x,y,id)
    if self.paused or self.store.uid~=Store.account() then return end
    local down=self.down
    if phase=="Cancel" then self:cancelPointer() return end
    if phase=="Down" then
        if down then return end
        Audio.unlock()
        if self.lock>0 then
            if self.fx and self.fx.kind=="sweep" then return end
            if self.fx and self.fx.kind=="peel" then self.fx.t=.64
            elseif self.fx and self.fx.t>.12 then self.lock=0 self.fx.t=1.55 end
            return
        end
        local b=self:pick(x,y)
        if not b and self.modal=="catalog" then
            local layout=Drawers.page(self)
            if y>=layout.top-8 and y<=layout.gridBottom+8 then
                b={id="catSwipe"}
            end
        end
        if not b and not self.modal and not self.guide and (self.soldReveal or (self.s.stage~="market" and self.s.stage~="end")) then
            b={id="fruit"}
        end
        if not b then return end
        if b.id=="fruit" then
            self.grabYaw,self.grabTilt=self.spec.yaw,self.spec.tilt
            self.velocity=0
        end
        self.down={id=b.id,key=b.action,param=b.param,x=x,y=y,lx=x,ly=y,pid=id,dist=0}
        if b.id=="bareHold" then self.rawHold=true return end
        if self.bench then Bench.down(self,self.down,x,y) return end
        local contact=not self.store.locked and not self.soldReveal and b.id=="fruit" and (self.s.stage=="knife" or self.s.stage=="window" or self.s.stage=="clean") and Stage.contact(x,y,true)
        if contact then
            self.down.rub=true
            self.down.wash=self.cleaning or self.s.stage=="clean"
            self.down.held=0
            self.down.lastStamp=self.clock
            if not self.down.wash then self:stamp(x,y,25,nil,contact) else self.brush={x=x,y=y,wash=true,depth=0} end
        end
        return
    end
    if not down or id~=down.pid then return end
    local dx,dy=x-down.lx,y-down.ly
    down.lx,down.ly=x,y
    down.dist=max(down.dist,((x-down.x)^2+(y-down.y)^2)^.5)
    if down.id=="bareHold" then
        if phase=="Up" then self.rawHold=nil self.down=nil end
        return
    end
    if self.bench and Bench.drag(self,down,x,y,dx,dy,phase) then return end
    if down.id=="guideFruit" and self.guide then
        if dx~=0 or dy~=0 then
            local q=Quaternion(-dy*.62,0,0)*Quaternion(0,-dx*.62,0)
            local model=self.guide.mix or self.guide
            model.spin=model.spin and (q*model.spin):Normalized() or q
        end
        if phase=="Up" then self.down=nil end
        return
    end
    if down.id~="fruit" and down.dist>10 and not self.modal and not self.guide and
        (self.s.stage=="knife" or self.s.stage=="window" or self.s.stage=="clean") then
        -- A tap still operates controls, but a drag starting over the HUD is a turn.
        down.id="fruit"
        self.grabYaw,self.grabTilt=self.spec.yaw,self.spec.tilt
        self.velocity=0
        dx,dy=x-down.x,y-down.y
    end
    if down.rub then
        if dx~=0 or dy~=0 then
            local pass=down.wash and Rub.stroke(down,x,y) or nil
            local steps=min(90,math.ceil(math.sqrt(dx*dx+dy*dy)/5))
            for j=1,steps do
                local q=1-j/steps
                if not down.wash or down.dist>=3 then self:stamp(x-dx*q,y-dy*q,min(63,25+down.dist*3),pass) end
            end
            down.lastStamp=self.clock
        end
        if phase=="Up" then
            self.down=nil
            self.brush=nil
            self:saveRub(true)
            if self.s.stage=="clean" and (self.s.current.rub.effort or 0)>=.995 then self:finishSweep() end
        end
        return
    end
    if down.id=="fruit" and (dx~=0 or dy~=0) then
        -- Camera looks down +Z. Apply each drag in view space so the near surface
        -- follows the pointer even after inspecting the back or either pole.
        local delta=Quaternion(-dy*.62,0,0)*Quaternion(0,-dx*.62,0)
        self.spin=self.spin and (delta*self.spin):Normalized() or delta
        self.velocity=dx==0 and 0 or max(-155,min(155,-dx*13))
        down.movedAt=self.clock
    end
    if phase=="Up" then
        self.down=nil
        if down.id=="fruit" then
            if down.dist<6 then self.velocity=0 Audio.play("pick")
            elseif self.clock-(down.movedAt or 0)>.07 then self.velocity=0 end
            return
        end
        if self.booth and down.key=="pickGood" and not self.booth.detail and self.booth.pages>1
            and abs(x-down.x)>42 and abs(x-down.x)>abs(y-down.y)*1.3 then
            self:act(x<down.x and "next" or "prev")
            return
        end
        if self.modal=="catalog" and (down.key=="selectCatalog" or down.id=="catSwipe")
            and abs(x-down.x)>42 and abs(x-down.x)>abs(y-down.y)*1.3 then
            if Drawers.page(self).pages>1 then
                self:act(x<down.x and "catalogNext" or "catalogPrev")
            end
            return
        end
        local hit=self:pick(x,y)
        if down.dist<18 and hit and hit.id==down.id then self:act(down.key,down.param) end
    end
end
function App:tick(dt,real)
    self.rank:update(real)
    Ads.tick(dt)
    self:checkCashChange()
    if self.cashRoll then
        local r=self.cashRoll
        r.t=r.t+dt
        local u=min(1,r.t/r.dur)
        local ease=1-(1-u)^3
        self.cashDisplay=r.from+(r.to-r.from)*ease
        if u>=1 then
            self.cashDisplay=r.to
            self.cashRoll=nil
        end
    else
        self.cashDisplay=self.s and self.s.cash or 0
    end
    if self.cashFxList and #self.cashFxList>0 then
        for i=#self.cashFxList,1,-1 do
            local fx=self.cashFxList[i]
            fx.t=fx.t+dt
            if fx.t>fx.dur then table.remove(self.cashFxList,i) end
        end
    end
    if self.paused then return end
    if self.rubDirty and (self.clock-self.rubSince>=2.5 or
        not self.down and self.clock-self.lastGrit>=(self.store.quiet or .4)) then
        self:saveRub()
    end
    if self.guide or self.bench then
        if self.bench then Bench.tick(self,dt) else self.guide.age=self.guide.age+dt end
        self.toastTime=self.toastTime-dt
        self.lock=max(0,self.lock-dt)
        Audio.t=Audio.t+dt
        self.clock=self.clock+dt
        self:pose()
        return
    end
    if self.booth and self.rank.paired then self:loadStreet(self.booth.page) end
    if self.rank.paired then
        local i=self.rank.paired
        self.rank.paired=nil
        if self.s.business and self.s.stage=="market" and self.s.bag[i] then
            self:go("bag",i)
            self:startFx("pair",.68) Audio.play("big")
        end
        self:message("配对成功，已存入经营仓库")
    elseif self.rank.failed and self.store.data.pending and self.rank.epoch~=self.lastRetryWarning then
        self.lastRetryWarning=self.rank.epoch
        self:message("配对待确认，请在配对卡页面重试")
    elseif self.rank.reward then
        self.rank.reward=nil self:message("日榜夺冠，配对卡已到账")
    elseif self.rank.conflict then self.rank.conflict=nil self:message("这张卡已经使用，单只已保留")
    end
    self.clock=self.clock+dt
    self.age=self.age+dt
    self.lock=max(0,self.lock-dt)
    self.toastTime=self.toastTime-dt
    Audio.t=self.clock
    local d=self.down
    if d and d.rub and self.clock-d.lastStamp>=.045 then
        d.lastStamp=self.clock
        d.held=d.held+.05
        if not d.wash and (not self.brush or self.brush.depth<63) then self:stamp(d.lx,d.ly,min(63,25+d.held*220)) end
    end
    if not self.down then
        if self.spin and abs(self.velocity)>.15 then
            self.spin=(Quaternion(0,self.velocity*dt,0)*self.spin):Normalized()
            self.velocity=self.velocity*math.exp(-8*dt)
        end
    end
    local v=self.fx
    if v then
        v.t=v.t+dt
        if v.kind=="peel" and v.t>.62 then
            self.fx=nil
            self.cleaning=true
        elseif v.kind=="sweep" and v.t>=1 then
            self:resetView()
            assert(G.finishClean(self.s))
            if not self.store:commit("rub") then self:message(self.store.status) end
            local w=self.s.current
            Telemetry.milestone("new_user","首次剥出成品")
            if w and (w.ribs or 2)>=3 then Telemetry.milestone("global","首次开出多棱") end
            if self.s.business and (self.s.opened or 0)>=10 then Telemetry.milestone("global","累计开果十颗") end
            self:syncPage()
            local tier=outcomeTier(w)
            self.fx={t=0,kind=tier}
            self.lock=tier=="big" and .52 or tier=="ruin" and .34 or .22
            local sfx,vol=tierAudio(tier)
            Audio.play(sfx,vol)
        elseif v.kind=="sweep" and math.floor(v.t*6)~=math.floor((v.t-dt)*6) then Audio.play("slide",.95)
        elseif v.t>1.82 then self.fx=nil end
    end
    self:pose()
end
function App:pose()
    if self.bench then Bench.pose(self) return end
    if self.guide then Stage.show(Guide.pose(self.guide)) return end
    local s=self.s
    local t=self.age
    local spec=self.spec
    local modal=self.modal
    local inCatalog=(modal=="catalog" or modal=="openAllConfirm" or modal=="openAllResult")
    local place=(modal=="arena" or modal=="rank" or not s.business) and "arena" or
        (self.page=="bag" or inCatalog or modal=="cards" or modal=="cardConfirm") and "vault" or
        self.page=="shop" and "dealer" or "market"
    if modal=="arena" or modal=="rank" or inCatalog or modal=="sealed" then
        self.spec={kind="bare",place=place}
        if inCatalog then self.spec.drawers=Drawers.page(self) end
        Stage.show(self.spec)
        return
    end
    if self.booth then
        self.spec={kind="bare",place="dealer",drawers=self:streetLayout()}
        Stage.show(self.spec)
        return
    end
    spec.place=place
    spec.drawers=nil spec.lots=nil
    local yaw=self.yaw+sin(t*.58)*5
    local tilt=self.tilt+sin(t*.81)*1.1
    local f,other,left,right,kind
    local fx=self.fx
    local event=fx and fx.kind
    local elapsed=fx and fx.t or 0
    local light,lift,dx=0,0,0
    local zoom=1-.065*math.exp(-t*14)
    local sweep
    if self.soldReveal then
        f=self.soldReveal.fruit
        kind="bare"
        local endYaw=(f.defect==1 or f.defect==2 or f.defect==4) and 165 or 28
        local age=min(1,max(0,(self.clock-self.soldReveal.at)/.7))
        yaw=yaw+endYaw*(1-(1-age)^3)
    elseif s.stage=="end" or (s.stage=="market" and self.page=="market" and #s.stock==0) then
        local star=s.star or s.bestWindow
        if star then f,other=star.a or star,star.b end
        kind=s.star and "bare" or "window"
        if not f then kind="green" f=s.stock[2] end
    elseif s.stage=="market" then
        if self.page=="market" then
            f=s.stock[s.selected]
            if s.business then
                left=s.stock[(s.selected+1)%3+1]
                right=s.stock[s.selected%3+1]
            else spec.lots=s.stock spec.selected=s.selected end
            kind="green"
        else
            local w=(self.page=="shop" and s.shop or s.bag)[self.index]
            if w then
                if w.b and self.trial and self.trial.pairSwap then
                    local sw=self.trial.pairSwap
                    f=sw.keepSide==1 and w.a or w.b
                    other=s.bag[sw.singleIdx]
                    if not other then f,other=w.a,w.b end
                elseif w.b then f,other=w.a,w.b
                else f=self:partner() if f then other=w else f=w end end
            end
            kind="bare"
        end
    else
        f=s.current
        kind=s.stage=="knife" and "knife" or s.stage=="window" and (event=="cut" and "split" or "window")
            or event=="peel" and "strip" or s.stage=="clean" and "wash" or "bare"
        if s.stage=="result" then
            if event=="peel" then yaw=sin(elapsed*5)*14 zoom=.99-.07*sin(elapsed*5)
            elseif event=="win" or event=="big" or event=="loss" or event=="ruin" or event=="even" then
                local endYaw=(f.defect==1 or f.defect==2 or f.defect==4) and 165 or 28
                yaw=yaw+endYaw*(1-(1-min(1,elapsed/.7))^3)
                self.lastTurn=endYaw
            else yaw=yaw+(self.lastTurn or 25) end
        else self.lastTurn=nil end
    end
    if event=="big" or event=="pair" or event=="finish" or event=="win" then
        local power=event=="win" and .42 or 1
        light=power*max(0,1-elapsed/1.56)
        lift=sin(min(1,elapsed/.75)*math.pi)*18*power
        zoom=zoom+power*.19*math.exp(-3.4*elapsed)*sin(12*elapsed)
        dx=power*sin(elapsed*86)*5*math.exp(-8*elapsed)
        if elapsed<.72 then sweep=-1.5+elapsed*4.6 end
    elseif event=="even" then
        lift=sin(min(1,elapsed/.55)*math.pi)*4
    elseif event=="ruin" then
        -- Heavy sinking drop + harsh rattle with zero celebratory glow.
        lift=-sin(min(1,elapsed/.42)*math.pi)*10
        dx=sin(elapsed*96)*7*math.exp(-6.5*elapsed)
    elseif event=="loss" then
        lift=-sin(min(1,elapsed/.38)*math.pi)*4
        dx=sin(elapsed*64)*2.5*math.exp(-7*elapsed)
    end
    local freshWindow=kind=="window" and f and f.rub and not f.rub.cap
    if kind=="knife" or freshWindow then
        yaw,tilt=0,-17
        zoom=1.17
        lift=-11
    elseif kind=="split" or kind=="window" then
        local q=kind=="knife" and 0 or kind=="split" and min(1,max(0,(elapsed-.21)/.4)) or 1
        q=q*q*(3-2*q)
        tilt=-17-51*q
        yaw=0
        zoom=1+.115*q
        lift=5*q
    elseif kind=="strip" then
        local q=min(1,elapsed/.60)
        local start=fx.pitch or -68
        tilt=start+(15-start)*q
        zoom=1.115-.115*q
    end
    spec.sweepClean=0
    spec.spin=self.spin
    if self.grabYaw then yaw,tilt=self.grabYaw,self.grabTilt end
    if kind=="strip" and fx.fromSpin then
        spec.spin=fx.fromSpin:Slerp(Quaternion(0,0,0),min(1,elapsed/.60))
    end
    if kind=="wash" then
        local t=event=="sweep" and min(1,elapsed) or 0
        yaw,tilt=360*t,14
        zoom=1.14-.14*t
        spec.sweepClean=t
        if event=="sweep" and fx.spin then spec.spin=fx.spin:Slerp(Quaternion(0,0,0),t) end
    end
    if other then
        local face=self.face
        yaw=face==2 and 90 or 0
        tilt=face==3 and -90 or face==4 and 90 or 0
    end
    local pairBump=0
    if other and self.trial and self.trial.at then
        local dtTrial=self.clock-self.trial.at
        if dtTrial>=0 and dtTrial<.45 then
            pairBump=sin(dtTrial/.45*math.pi)*15*math.exp(-dtTrial*3.5)
            if self.trial.isNewBest and light==0 then
                light=.48*(1-dtTrial/.45)
                if not sweep and dtTrial<.35 then sweep=-1.1+dtTrial*7.2 end
            end
        end
    end
    spec.face=self.face
    spec.overlay=other and self.overlay or false
    spec.fruit,spec.left,spec.right,spec.pair=f,left,right,other
    spec.kind,spec.t,spec.yaw,spec.tilt=kind,elapsed,yaw,tilt
    spec.dx,spec.light,spec.lift,spec.zoom,spec.sweep=dx,light,lift,zoom,sweep
    spec.pairBump=pairBump
    spec.patina=self.rawHold and "raw" or (s.stage=="result" or self.soldReveal) and "wet" or self.patina
    Stage.show(spec)
end
return App
