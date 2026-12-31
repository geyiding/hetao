-- Appended only to the staging copy by tests/preview.py. Does not touch disk saves or platform scores.
local Game=require("Walnut/GameState")
local Data=require("Walnut/Data")
local startNormal=Start
local qaMode=nil
local mode="market"
for _,a in ipairs(GetArguments()) do mode=a:match("^%-walnut=(.+)$") or mode end
local function chooseSeed()
    local wantRibs=mode=="ribs3" and 3 or mode=="ribs4" and 4
    local half=mode=="half" or mode=="halfTip"
    for seed=17760,23760 do
        local s=Game.new(seed)
        local w=s.stock[2]
        if half then
            if w.shortRib and w.value<w.cost then return s end
        elseif wantRibs then
            if w.ribs==wantRibs and w.defect==0 then return s end
        elseif mode=="yellow" then
            if w.defect==3 then return s end
        elseif mode=="shop" or mode=="pair" or mode=="play" or mode=="patina" or mode:match("^compare") then
            if w.value>w.cost and w.defect==0 then
                Game.buy(s,2) Game.cut(s) Game.strip(s) Game.finishClean(s) Game.dispose(s,true)
                for _,f in ipairs(s.shop) do
                    local idx,p=Game.bestMatch(s,f)
                    if idx and p and p.mult>=2 and f.cost<s.cash then return Game.new(seed) end
                end
            end
        elseif mode=="rubLoss" then
            if w.defect==2 then return s end
        elseif mode=="loss" and w.defect==2 or mode~="loss" and w.value>w.cost*3 and w.defect==0 and w.cost<350 then return s end
    end
    error("test seed not found")
end
function Start()
    local s=chooseSeed()
    if mode=="stallTouch" then
        local open=Store.open
        local st=open(802)
        assert(st.rev==0 and st.uid=="guest" and not st.locked)
        st.data.prefs={music=false,sound=false}
        assert(Game.buy(st.data.business,1) and st:commit())
        Store.open=function() return st end
        startNormal()
        Store.open=open
        qaMode=mode
        return
    end
    if mode=="play" then
        local original=Store.open
        local profile=original(123)
        assert(profile.uid=="guest" and profile.rev==0,"QA requires offline mode and new slots, guest="..tostring(profile.uid=="guest").." rev="..tostring(profile.rev))
        profile.data.run=s
        profile.data.started=true
        profile.data.prefs={music=false,sound=true}
        Store.open=function() return profile end
        startNormal()
        Store.open=original
        app.rank.sync=function(b) b.status="离线验证" end
        qaMode="start"
        return
    end
    local testStore={data={run=s,prefs={music=false,sound=false},best=0,history={},games=0},uid=Store.account(),
        status="交易后保存在本机",commit=function() return true end}
    Store.upgrade(testStore.data,802)
    testStore.finish=Store.finish
    Store.open=function() return testStore end
    startNormal()
    app.rank.sync=function(b) b.status="登录 TapTap 后可查看云榜" end
    if mode=="stallTap" or mode=="stallOffer" then
        local biz=app.s
        assert(Game.buy(biz,1))
        app:resetView()
        app:pose()
        qaMode=mode
        return
    end
    if mode:match("^street") then
        local biz=Game.new(21023,true)
        app.store.data.business=biz
        app:switchMode(biz)
        if mode~="streetEmpty" then
            assert(Game.buy(biz,2) and Game.strip(biz) and Game.finishClean(biz) and Game.dispose(biz,true))
        end
        if mode=="streetMulti" then
            local mate={}
            for key,v in pairs(biz.bag[1]) do mate[key]=v end
            biz.bag[2]=mate
        end
        app:act("shop")
        if mode=="streetSingle" then app:act("pickGood",3) end
        if mode=="streetDetail" then app:act("pickGood",2) end
        if mode=="streetOnly" then app:act("onlyMatched") end
        if mode=="streetMulti" then
            app:act("pickGood",2)
            local found=assert(app.booth.detail.match)
            local id=found.idx
            app:act("streetMate")
            assert(id~=found.idx)
        end
        if mode=="streetMiss" then app:act("next") end
        if mode=="streetFlow" then qaMode=mode end
        return
    end
    if mode=="emptyCard" then
        local w=app.s.shop[1]
        w.ripe,w.value=2,0
        app.s.bag={w}
        testStore.data.tickets.d20261229="ready"
        app:act("cards")
        return
    end
    if mode=="collector" or mode=="collectorBook" then
        local biz=app.s
        for attempt=1,100000 do
            local w=Data.fruit(biz,7,1)
            if Data.bounty(w)>0 and w.cost<=biz.cash then
                biz.stock[1]=w
                assert(Game.buy(biz,1) and Game.strip(biz) and Game.finishClean(biz))
                if mode=="collectorBook" then
                    app:act("guide")
                    assert(app.guide.mix.value==w.value)
                    app:act("tab",4)
                end
                return
            end
        end
        error("no matching Shenji offer")
    end
    if mode:match("^book") then
        app:act("guide")
        local typ=tonumber(mode:match("(%d+)"))
        if typ then app:act("pickVariety",typ) end
        if mode:match("Floor") then app:act("preset",1) end
        if mode:match("Top") then app:act("preset",4) end
        if mode:match("Glass") then app:act("preset",5) end
        if mode:match("Material") then app:act("category",13) end
        if mode:match("Age") then app:act("category",17) end
        if mode:match("Ripe") then app:act("category",11) end
        if mode:match("Pair") then app:act("hold") end
        if mode:match("Fix") then app:act("category",18) app:act("option",4) end
        if mode:match("Ribs") then app:act("category",1) end
        if mode:match("Mismatch") then
            app:act("category",1) app:act("option",4)
            app:act("hold") app:act("category",1) app:act("option",3)
            app:act("category",18) app:act("option",4) app:act("tab",3)
        end
        if mode:match("Target") then app:act("contractExample") end
        if mode:match("Info") then app:act("info") app:act("study",7) end
        if mode:match("Grain") then app:act("category",3) end
        if mode:match("Size") then app:act("category",8) end
        if mode:match("Tip") then app:act("category",6) end
        if mode:match("Edge") then app:act("category",10) end
        if mode:match("Sheet") then app:act("prices") app:act("sheet",typ) end
        if mode:match("Price") or mode:match("Quote") then
            if typ==7 then
                app:act("category",7) app:act("option",2)
                app:act("category",8)
                for _=1,6 do app:act("option",4) end
            end
            if mode:match("Price") then app:act("prices") end
        end
        return
    end
    if mode:match("^mix") then
        if mode=="mixMine" then app:act("buy") app:act("strip") app.fx=nil Game.finishClean(app.s) end
        app:act("guide")
        if mode=="mixTouch" then qaMode="mixTouch" return end
        app:act("mix")
        if mode~="mixStart" then app:act("option",4) end
        if mode=="mixSize" then app:act("category",8) app:act("option",4) end
        if mode=="mixMine" then app:act("category",9) app:act("option",3) end
        if mode=="mixGrain" then app:act("category",3) app:act("option",2) end
        local category,k=mode:match("^mix(%a+)(%d)$")
        if k then
            if category=="Hat" then for j=1,3 do app:act("kindPrev") end end
            app:act("category",({Relief=3,Foot=7,Edge=10,Hat=10})[category])
            app:act("option",tonumber(k))
        end
        return
    end
    if mode:match("^guide") then
        if mode=="guideMine" or mode=="guideEntry" then
            app:act("buy") app:act("strip") app.fx=nil Game.finishClean(app.s)
            if mode=="guideEntry" then return end
        end
        app:act("guide")
        local tier=tonumber(mode:match("%d+"))
        if tier then app:act("tier",tier) end
        return
    end
    if mode:match("^care") then
        local C=require("Walnut/Care")
        local w=s.stock[2]
        w.defect=0
        local k=tonumber(mode:match("%d+")) or 1
        app.s.bag={w}
        if k==1 then C.fresh(w)
        elseif k>2 then w.ridge=({0,0,420,760,1000})[k] w.furrow=({0,0,270,640,1000})[k] end
        if mode:find("Pair") then
            app.s.bag[1]=Game.cardPair(w)
            app.s.bag[1].b.ridge=nil app.s.bag[1].b.furrow=nil
        end
        app:act("bag")
        if mode:find("Grid") then
            local list=app.s.bag
            for i=2,5 do
                list[i]=Data.fruit(app.s,i,1,true)
                list[i].ridge=(i-2)*300 list[i].furrow=(i-2)*280
            end
            return
        end
        app:act("selectStock",1)
        if mode=="carePairVerify5" then qaMode="carePairVerify" return end
        if mode:find("Detail") then return end
        app:act("care")
        if mode:find("Prior") or mode:find("Study") then
            -- Fixed specimen, angle and light for comparing two sculpt revisions.
            app.bench.spin=mode:find("Side") and Quaternion(0,71,0) or Quaternion(0,-10,0)*Quaternion(0,0,34)
        end
        if mode:find("Before") then app.bench.compare=true end
        if mode:find("Brush") then app.bench.tool="brush" app.bench.cursor={x=234,y=285} end
        return
    end
    if mode=="market" or mode=="business" then return end
    if mode=="greenShelf" or mode=="sealed" or mode=="afterBuy" then
        local biz=app.s
        app:act("buySealed")
        if mode=="afterBuy" then return end
        app:act("bag")
        if mode=="sealed" then app:act("selectGreen",1) end
        return
    end
    if mode=="buyNow" then app:act("buy") return end
    if mode=="dealer" then app:act("shop") return end
    if mode=="arena" then app:act("arena") return end
    if mode=="cards" or mode=="cardConfirm" or mode=="warehouse" or mode=="catalog" or mode=="cardPair" then
        local d=testStore.data
        d.tickets.d20261229="ready"
        for i=1,4 do d.business.bag[i]=Data.fruit(d.business,i,1,true) end
        app:go("bag",1)
        if mode=="cardPair" then
            d.business.bag[4].reserved="test-only"
            assert(Game.applyTicket(d.business,"test-only")==4)
            d.tickets={}
            app:go("bag",4) return
        end
        if mode=="catalog" then
            d.business.bag[2]=Game.cardPair(d.business.bag[2])
            d.business.sealed={d.business.stock[1],d.business.stock[3]}
            for i=5,9 do d.business.bag[i]=Data.fruit(d.business,i%6+1,1,true) end
            d.business.bag[7]=Game.cardPair(d.business.bag[7])
            app:act("catalog") return
        end
        if mode~="warehouse" then app:act("cards") end
        if mode=="cardConfirm" then app:act("pickCard",1) end
        return
    end
    if mode=="total" or mode=="cloud" then
        app:act(mode=="total" and "total" or "rank")
        app.rank.all=16572 app.rank.today=1031
        local stride=mode=="total" and 720 or 130
        local best=mode=="total" and 16572 or 1031
        for i=1,11 do app.rank.rows[i]={score=best+(4-i)*stride,me=i==4,name=i==4 and "我" or "核友"..i} end
        app.rank.mine=4
        return
    end
    if mode=="settings" or mode=="help" or mode=="rank" or mode=="notes" then app:act(mode) return end
    testStore.data.started=true
    app:switchMode(s)
    if mode=="contest" then return end
    if mode=="full" then
        for turn=1,12 do
            if s.stage=="perk" then app:act("skill",1) end
            if s.stock[1].cost>s.cash then break end
            s.selected=1
            app:act("buy") app:act("cut") app:act("strip") Game.finishClean(s) app:act("sellResult")
        end
        assert(s.opened==12,"twelve openings")
        return
    end
    if mode=="empty" then app:act("bag") return end
    app:act("buy")
    if mode=="knife" then return end
    if mode:match("^rub") then
        app:pose()
        local _,r,y=Stage.layout(app.h)
        y=y+11
        if mode=="rubLoss" then
            app:stamp(195,y,63)
            app.cleaning=true
            for _=1,6 do app:stamp(195,y,63) end
            app.cleaning=false
            app.spin=Quaternion(17,180,0)
            app:pose()
            for j=0,9 do app:stamp(195-3.2*j,y+14,63) end
        elseif mode=="rubPole" then
            app.spin=Quaternion(-73,0,0)
            app:pose()
            app:stamp(195,y,63)
        else
            for j=-5,6 do
                app:stamp(195+j*6,y-10+math.sin(j*.44)*16,63)
            end
        end
        if mode=="rubBrushed" or mode=="rubHalf" or mode=="rubTool" or mode=="rubLoss" then
            app.cleaning=true
            if mode=="rubLoss" then
                for j=0,9 do app:stamp(195-3.2*j,y+14,63) end
            else
                for j=-5,(mode=="rubBrushed" and 6 or 0) do
                    app:stamp(195+j*6,y-10+math.sin(j*.44)*16,63)
                end
            end
        end
        if mode~="rubLive" and mode~="rubTool" then app.brush=nil end
        if mode=="rubTurn" then app.spin=Quaternion(12,-33,0)
        elseif mode=="rubBack" then app.spin=Quaternion(0,180,0) end
        app:pose()
        return
    end
    app:act("cut")
    if mode=="ribs3" or mode=="ribs4" or mode=="sideCut" or mode=="topCut" or mode=="yellow" or mode=="halfTip" or mode=="window" then
        if mode=="sideCut" then app.spin=Quaternion(42,-16,0) end
        if mode=="topCut" then app.spin=Quaternion(-22,0,0) end
        return
    end
    app:act("strip")
    app.fx=nil
    if mode=="wash" then return end
    if mode=="washing" or mode:match("^brush") then
        app.cleaning=true app:pose()
        local _,r,y=Stage.layout(app.h)
        for sweep=1,tonumber(mode:match("%d")) or 3 do
            local pass={}
            for j=-10,8 do app:stamp(195+j*6,y,63,pass) end
        end
        return
    end
    Game.finishClean(s)
    if mode=="result" or mode=="loss" or mode=="half" then app.lastTurn=mode=="loss" and 165 or mode=="half" and 10 or 22 return end
    if mode=="big" then app:startFx("big",.2) return end
    app:act("keep")
    app.toastTime=0
    if mode=="exit" then app:act("exit") return end
    if mode=="end" then app:act("exit") app:act("confirm") return end
    if mode=="bag" then app:act("bag") return end
    if mode=="perk" then
        for i=2,4 do app:act("buy") app:act("cut") app:act("takeBid") end
        return
    end
    if mode:match("^compare") then
        app:act("shop")
        local a,b=s.bag[1],s.shop[app.index]
        a.type,b.type=2,2
        a.ribs,b.ribs=2,2
        a.defect,b.defect=0,0
        a.edge,a.belly,a.height,a.weight=40.2,36.7,32.9,14.7
        b.edge,b.belly,b.height,b.weight=38.6,36.7,34.6,12.6
        a.value,b.value,b.cost=45,107,161
        s.perks[4]=true
        s.cash=90
        app.face=tonumber(mode:match("%d")) or 1
        app.overlay=mode:find("Overlay")~=nil
        return
    end
    if mode=="shop" or mode=="pair" or mode=="patina" then
        app:act("shop")
        if mode~="shop" then app:act("order") app:act("combine") assert(s.pairs==1) if mode=="patina" then app:act("patina") end end
        return
    end
end
