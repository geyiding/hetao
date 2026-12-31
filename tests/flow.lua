-- Native UI callback coordinates, real file API under a private, randomly ported test game_path.
local onFrame=WalnutUpdate
local function target(name)
    for _,h in ipairs(app.hits) do if h.id==name then return h end end
    error("No action "..name.." on "..app.s.stage.." / "..app.page)
end
local function pointer(name,x,y)
    local a,b=surface:GetAbsoluteRect()
    surface["OnPointer"..name](surface,{x=x+a,y=y+b,pointerId=31,button=0})
end
local function tap(name)
    local nav={market="nav1",guide="nav3",arena="nav4",home="nav1",rank="nav5"}
    if name=="bag" and app.s.business then name="nav2" end
    if name=="guide" and app.s.business and app.s.stage=="result" then name="guide" else name=nav[name] or name end
    local t=target(name)
    local x,y=t.x+t.w*.5,t.y+t.h*.5
    assert(app:pick(x,y).id==name,"obstructed "..name)
    pointer("Down",x,y)
    pointer("Up",x,y)
end
local function reload()
    local st=Store.open(938)
    assert(st.rev==app.store.rev and st.rev>0 and not st.locked,"save revision")
    assert(st.data.run.stage==app.s.stage and st.data.run.cash==app.s.cash and st.data.best==app.store.data.best,"save stage")
    return st.data.run
end
-- Follow the same local point under the cursor, using the live camera projection.
local function dragChecks(label,count)
    local s=app.s
    local before,amount=s.stage,s.cash
    local _,_,y=Stage.layout(app.h)
    local x=count==2 and 103 or 195
    local draws=0
    local function drag(dx,dy,measure)
        local x0=x-dx*.5
        local y0=y-dy*.5
        if math.abs(dx)>80 then x0=x end
        if math.abs(dy)>80 then y0=y end
        pointer("Down",x0,y0)
        assert(app.down and app.down.id=="fruit","missing fruit target "..label)
        local sample={}
        for i=1,count do
            local node=Stage.actors[app.spec.lots and app.s.selected or i].node
            local near=node.position+Vector3(0,0,-.80)
            sample[i]={node:WorldToLocal(near),Stage.camera:WorldToScreenPoint(near)}
        end
        pointer("Move",x0+dx,y0+dy)
        app:pose()
        pointer("Up",x0+dx,y0+dy)
        if measure then
            for i=1,count do
                local obj=Stage.actors[app.spec.lots and app.s.selected or i].node
                local p=Stage.camera:WorldToScreenPoint(obj:LocalToWorld(sample[i][1]))
                local d=p-sample[i][2]
                assert(dx==0 and d.y*dy>0 or dy==0 and d.x*dx>0,"wrong direction "..label.." "..dx.."/"..dy)
                if dx~=0 then assert(app.velocity*dx<0,"inertia sign") end
                draws=draws+1
            end
        end
        assert(s.stage==before and s.cash==amount,"inspection changed transaction")
    end
    for i=1,4 do
        drag(16,0,true) drag(-16,0,true) drag(0,16,true) drag(0,-16,true)
        if i<3 then drag(145,0) elseif i==3 then drag(0,145) end
    end
    drag(0,-145)
    print("[DragTest] "..label.." passed "..draws.." projected displacements")
end
local manualStep=0
local qaFaces
local bookStep=0
local original
local n=0
local function rubShell(rounds)
    local obj=Stage.actors[1].node
    local y=app.h*.5-obj.position.y*100
    pointer("Down",139,y)
    assert(app.down and app.down.tool==app.bench.tool,"not touching the shell")
    for i=1,rounds do pointer("Move",i%2==0 and 139 or 251,y) end
    pointer("Up",rounds%2==0 and 139 or 251,y)
end
local function flow()
    if not qaMode or app.lock>0 or #app.hits==0 then return end
    if qaMode=="streetFlow" then
        n=n+1
        local s=app.s
        local b=app.booth
        if n==1 then
            assert(#b.all==96 and #b.visible==24 and not b.detail and not app.spec.pair)
            tap("good3")
        elseif n==2 then
            assert(b.detail and not b.detail.match)
            tap("returnShelf")
        elseif n==3 then
            local g=target("good3")
            local x,y=g.x+45,g.y+30
            pointer("Down",x,y) pointer("Move",x-92,y) pointer("Up",x-92,y)
            assert(b.page==2 and not b.detail)
        elseif n==4 then
            tap("prev") assert(b.page==1)
        elseif n==5 then
            tap("good2")
            assert(math.abs(b.detail.match.pair.matchPct-85.8)<.01)
        elseif n==6 then
            tap("order")
            assert(#s.bag==2 and s.cash==303 and s.pairs==0 and #app.booth.all==95)
        elseif n==7 then
            tap("onlyMatched")
            assert(b.only and #b.hits>0)
            for j,row in ipairs(b.visible) do
                assert(row.match and (j==1 or row.match.pair.matchPct<=b.visible[j-1].match.pair.matchPct))
            end
        elseif n==8 then
            local ads=require("Walnut/Ads")
            local original=ads.watch
            local batch=s.street
            ads.watch=function(opts) opts.onFail("中断") end
            tap("adStreet")
            assert(batch==s.street)
            ads.watch=function(opts) opts.onReward() opts.onReward() end
            app:act("adStreet")
            ads.watch=original
            assert(s.street.seed==batch.seed*48271%2147483647 and #app.booth.all==96 and app.booth.only)
        elseif n==9 then
            tap("onlyMatched") assert(not b.only)
        elseif n==10 then
            tap("prev") assert(b.page==4)
        elseif n==11 then
            tap("next") assert(b.page==1)
        elseif n==12 then
            tap("greens")
        elseif n==13 then
            assert(not app.booth and not Stage.drawers and not Stage.thumbs[20].root.enabled)
            tap("shop")
        else
            assert(app.booth and #app.booth.visible==24 and not app.booth.detail)
            print("[StreetTest] PASSED")
            qaMode=nil
        end
        return
    end
    if qaMode=="stallTouch" or qaMode=="stallTap" or qaMode=="stallOffer" then
        n=n+1
        local s=app.s
        local _,_,cy=Stage.layout(app.h)
        if n==1 then
            app.auditSeed=s.current.seed
            pointer("Down",195,cy) pointer("Up",195,cy)
            assert(s.current.rub.area==0 and Game.canStash(s))
            if qaMode=="stallTap" then qaMode=nil end
        elseif n==2 then
            tap("stash") assert(#s.sealed==1 and not s.sealed[1].rub)
        elseif n==3 then
            app:act("catalog")
            app:act("openStoredDirect",1)
            assert(s.current.seed==app.auditSeed and #s.sealed==0)
            app:pose()
        elseif n==4 then
            pointer("Down",160,cy) pointer("Move",226,cy) pointer("Up",226,cy)
            assert(s.stage=="window" and not Game.canStash(s))
        else
            for _,hit in ipairs(app.hits) do assert(hit.id~="stash") end
            assert(target("takeBid"))
            print("[StallTest] PASSED tap, stash, unseal, rub and offer")
            if qaMode=="stallTouch" then
                local saved=app.store.rev
                local rev=s.current.rub.rev
                pointer("Down",195,cy-40) pointer("Move",220,cy-43) pointer("Up",220,cy-43)
                local rub=s.current.rub
                assert(rub.rev>rev and app.rubDirty and saved==app.store.rev)
                app:switchMode(app.store.data.run)
                local restored=Store.open(123)
                local old=restored.data.business
                assert(not restored.locked and restored.rev==saved+1 and old.cash==s.cash)
                assert(old.current.rub.rev==rub.rev and old.current.rub.offer==rub.offer)
                assert(old.current.seed==app.auditSeed and #old.sealed==0)
                local C=require("Walnut/Care")
                local B=require("Walnut/CareBench")
                local item=Data.fruit(old,4,2,true)
                old.bag={item}
                local temp={s=old,index=1,store=restored,bench={w=item,item=item,age=0,autoRub=true,stage=C.stage(item)}}
                assert(restored:commit())
                local at=restored.rev
                for j=1,68 do B.tick(temp,.05) end
                assert(restored.rev==at+2 and temp.bench.dirty)
                B.cancel(temp)
                assert(restored.rev==at+3 and Store.open(12).data.business.bag[1].ridge==item.ridge)
                print("[StallTest] RECOVERED mode switch, care checkpoints and cancel")
            end
            qaMode=nil
        end
        return
    end
    if qaMode=="mixTouch" then
        n=n+1
        local m=app.guide and app.guide.mix
        if n==1 then app.initialCash,app.initialSeed=app.s.cash,app.s.seed end
        if n<=12 then
            tap("pickVariety"..n)
            assert(app.guide.mix.variety==n and app.guide.mix.delta==0)
        elseif n==13 then tap("pickVariety2")
        elseif n==14 then tap("tab1")
        elseif n==15 then tap("category4")
        elseif n==16 then
            assert(m.picks[4]==3)
            for _,hit in ipairs(app.hits) do assert(not hit.id:find("^option")) end
            tap("category8")
        elseif n==17 then tap("option3")
        elseif n==18 then assert(m.picks[8]==411) tap("category10")
        elseif n==19 then tap("option1")
        elseif n==20 then app.thinPrice=m.value tap("option3")
        elseif n==21 then assert(m.value>app.thinPrice) tap("category7")
        elseif n==22 then
            local y=app.h*.32
            pointer("Down",170,y) pointer("Move",221,y+9) pointer("Up",221,y+9)
            assert(m.spin)
            app.testSpin=m.spin
            tap("option2")
        elseif n==23 then assert(m.face==4 and m.spin==app.testSpin and m.picks[7]==2) tap("info")
        elseif n==24 then assert(m.info) tap("study3")
        elseif n==25 then assert(m.detail==3) tap("study7")
        elseif n==26 then assert(m.detail==7 and m.face==4) tap("info")
        elseif n==27 then assert(not m.info) tap("kindNext")
        elseif n==28 then assert(m.variety==3 and m.picks[6]==3) tap("kindPrev")
        elseif n==29 then assert(m.variety==2) tap("resetMix")
        elseif n==30 then assert(m.detail==0 and m.delta==0 and m.picks[8]==410) tap("pickVariety7")
        elseif n==31 then tap("prices")
        elseif n==32 then assert(m.prices and m.variety==7) tap("sheet1")
        elseif n==33 then assert(m.sheet==1) tap("sheet2")
        elseif n==34 then assert(m.sheet==2) tap("sheet3")
        elseif n==35 then assert(m.sheet==3) tap("priceNotes")
        elseif n==36 then assert(m.sheet==0) tap("kindPrev")
        elseif n==37 then assert(m.prices and m.variety==6) tap("prices")
        elseif n==38 then assert(not m.prices) tap("pickVariety7")
        elseif n==39 then tap("preset1")
        elseif n==40 then assert(m.live==0 and m.w.ripe==2) tap("preset4")
        elseif n==41 then assert(m.value==6958) tap("preset5")
        elseif n==42 then assert(m.live>m.value) tap("tab2")
        elseif n==43 then tap("category13")
        elseif n==44 then tap("option2")
        elseif n==45 then assert(m.w.skinGrade==2 and m.live<11481) tap("tab3")
        elseif n==46 then tap("hold")
        elseif n==47 then assert(app.guide.pct==100) tap("changeB")
        elseif n==48 then tap("category9")
        elseif n==49 then tap("option3")
        elseif n==50 then tap("tab3")
        elseif n==51 then assert(not app.guide.pair) tap("swap")
        elseif n==52 then assert(app.guide.hold.defect==2 and m.w.defect==0) tap("release")
        elseif n==53 then tap("tab4")
        elseif n==54 then tap("contractExample")
        elseif n==55 then assert(m.bounty==m.value*2) tap("tab2")
        elseif n==56 then tap("category18")
        elseif n==57 then app.untrimmed=m.value tap("option4")
        elseif n==58 then assert(m.value<app.untrimmed and m.bounty==0) tap("option1")
        elseif n==59 then assert(m.value==app.untrimmed) tap("prices")
        elseif n==60 then tap("sheet4")
        elseif n==61 then assert(m.sheet==4) tap("prices")
        elseif n==62 then tap("backGuide")
        else
            assert(not m and app.s.cash==app.initialCash and app.s.seed==app.initialSeed)
            print("[MixTest] PASSED 63 stages, 12 cultivars, trait limits, price sources, study, drag, reset and return")
            qaMode=nil
        end
        return
    end
    if qaMode=="carePairVerify" then
        n=n+1
        local pair=app.s.bag[1]
        if n==1 then
            local t=target("bareHold")
            pointer("Down",t.x+30,t.y+20)
            assert(app.rawHold)
        elseif n==2 then
            assert(app.spec.patina=="raw" and pair.a.ridge==1000 and not pair.b.ridge)
            pointer("Up",350,80)
            assert(not app.rawHold)
            tap("care")
        elseif n==3 then
            assert(app.bench.side==1 and app.bench.stage==5)
            tap("careOther")
        elseif n==4 then
            assert(app.bench.side==2 and app.bench.stage==2)
            rubShell(3)
            assert(pair.a.furrow==1000 and pair.b.furrow>=100 and not pair.b.ridge)
            tap("side1")
        elseif n==5 then
            assert(app.bench.w==pair.a)
            tap("side2")
        elseif n==6 then
            assert(app.bench.w==pair.b and app.bench.tool=="hand")
            tap("careStep5")
        else
            assert(app.bench.lesson==5)
            print("[CarePairTest] PASSED held comparison, both sides and independent brush progress")
            qaMode=nil
        end
        return
    end
    if qaMode=="start" and bookStep==0 and not app.stallChecked then
        if app.page=="market" then
            assert(Stage.placeKey=="market") tap("shop")
        else
            assert(Stage.placeKey=="dealer") tap("greens") app.stallChecked=true
        end
        return
    end
    if qaMode=="start" and bookStep<5 then
        bookStep=bookStep+1
        if bookStep==1 then
            original={app.s.seed,app.s.cash,app.s.selected,app.store.rev}
            tap("guide") assert(app.guide.index==1 and not app.guide.mine)
        elseif bookStep==2 then
            assert(Stage.placeKey=="study") tap("tier10") assert(app.guide.index==10)
        elseif bookStep==3 then
            tap("samplePrev") assert(app.guide.index==9)
        elseif bookStep==4 then
            local y=app.h*.34
            pointer("Down",185,y) pointer("Move",213,y+6) pointer("Up",213,y+6)
            assert(app.guide.spin)
        else
            tap("backGuide")
            assert(not app.guide and app.s.seed==original[1] and app.s.cash==original[2] and app.s.selected==original[3] and app.store.rev==original[4])
        end
        return
    end
    if qaMode=="start" then
        assert(app.s.business)
        tap("arena") qaMode="entry" return
    elseif qaMode=="entry" then
        assert(Stage.placeKey=="arena") tap("enter") assert(not app.s.business)
        qaMode="running" return
    end
    n=n+1
    local s=app.s
    if n==1 then
        dragChecks("market",1)
        tap("choice1") assert(s.selected==1)
    elseif n==2 then
        tap("choice2") assert(s.selected==2)
    elseif n==3 then
        tap("buy") assert(s.stage=="knife" and s.opened==1)
        local before=s.cash
        tap("buy") assert(s.cash==before and s.opened==1)
        reload()
    elseif n==4 then
        local _,r,cy=Stage.layout(app.h)
        local y=cy+11
        local before=s.cash
        local center=Stage.actors[1].node
        local edge=center:LocalToWorld(Vector3(.90,0,0))
        assert(Stage.contact(195+edge.x*100,app.h*.5-edge.y*100,true),"surface edge missed")
        assert(not Stage.contact(195+r*1.26,y,true),"outside counted as a fruit hit")
        pointer("Down",12,y) pointer("Move",54,y) pointer("Up",54,y)
        assert(not s.current.rub and app.spin,"turning from the table must not carve")
        app:pose()
        pointer("Down",150,y) pointer("Move",207,y+8) pointer("Up",240,y+24)
        local r=s.current.rub
        assert(s.stage=="window" and r and #r.events>0 and r.area>0 and r.area<.12 and s.cash==before)
        local run=reload()
        local restored=run.current
        assert(Game.offer(s.current)==Game.offer(restored) and table.concat(restored.rub.rows)==table.concat(r.rows))
        assert(restored.rub.rotation and #restored.rub.rotation==4)
        local copy=App.new(Store.open(938))
        assert(copy.s.business)
        copy:switchMode(copy.store.data.run)
        local axis=Vector3(0,0,-1)
        assert((copy.spin*axis-app.spin*axis):Length()<.001,"orientation not restored")
        print("[RubTest] cut, rotated and restored",r.rev,r.offer,r.area)
    elseif n==5 then
        local old=s.current.rub.rev
        local _,r,y=Stage.layout(app.h)
        for _,pt in ipairs({{195,64},{11,y},{379,y},{195,y+r+55},{15,119}}) do
            pointer("Down",pt[1],pt[2]) assert(app.down and not app.down.rub)
            pointer("Move",pt[1]+32,pt[2]+12) pointer("Up",pt[1]+32,pt[2]+12)
        end
        print("[DragTest] above, below, sides and readings rotate without wear")
        assert(s.current.rub.rev==old)
        tap("strip") assert(s.stage=="clean" and s.current.value==reload().current.value)
    elseif n==6 then
        if s.stage=="clean" then
            if not app.fx then tap("sweep") end
            n=n-1 return
        end
        assert(s.stage=="result")
        if bookStep<10 then
            local Guide=require("Walnut/Guide")
            bookStep=bookStep+1
            if bookStep==6 then
                tap("guide") assert(app.guide.compare and app.guide.mine==s.current and app.guide.index==Guide.tier(s.current))
            elseif bookStep==7 then tap("trait2") assert(app.guide.mine==s.current and app.guide.detail==2)
            elseif bookStep==8 then tap("look2") assert(app.guide.face==3)
            elseif bookStep==9 then tap("compareMine") assert(not app.guide.compare)
            else tap("backGuide") assert(not app.guide and s.current==s.latest) end
            n=n-1 return
        end
        dragChecks("result",1)
        tap("keep") assert(#s.bag==1 and s.stage=="market")
    elseif n==7 then
        tap("shop") assert(app.page=="shop")
    elseif n==8 then
        if not qaFaces then qaFaces=1 end
        if qaFaces<=6 then
            local index=({2,3,4,5,5,1})[qaFaces]
            tap("angle"..index)
            if index==5 then assert((app.overlay or false)==(qaFaces==4)) else assert(app.face==index) end
            qaFaces=qaFaces+1
            n=n-1 return
        end
        dragChecks("shop",2)
        tap("order") app:act("combine") assert(s.pairs==1 and #s.bag==1 and app.page=="bag")
        assert(reload().bag[1].value==s.bag[1].value)
    elseif n==9 then
        if bookStep<13 then
            bookStep=bookStep+1
            if bookStep==11 then tap("guide") assert(app.guide.mine==s.bag[1].a)
            elseif bookStep==12 then tap("swapMine") assert(app.guide.mine==s.bag[1].b)
            else tap("backGuide") assert(not app.guide and app.page=="bag") end
            n=n-1 return
        end
        dragChecks("paired",2) tap("patina") assert(app.patina)
    elseif n==10 then
        local sum=Game.total(s)
        tap("sellBag") assert(#s.bag==0 and s.cash==sum)
    elseif n==11 then tap("buy")
    elseif n==12 then tap("cut")
    elseif n==13 then
        local _,_,cy=Stage.layout(app.h)
        pointer("Down",158,cy+18) pointer("Move",230,cy+36) pointer("Up",230,cy+36)
        assert(s.current.rub.cap and not s.current.rub.seen.tip)
        assert(Game.offer(reload().current)==Game.offer(s.current))
        local sum=s.cash+Game.offer(s.current)
        tap("takeBid") assert(s.cash==sum)
    elseif n==14 then tap("exit") assert(app.modal=="exit")
    elseif n==15 then tap("close") assert(not app.modal and s.stage=="market")
    elseif n==16 then tap("exit")
    elseif n==17 then
        tap("confirm") assert(s.stage=="end" and reload().final==s.final and app.store.data.games==1)
    elseif n==18 then tap("rank")
    elseif n==19 then tap("local") assert(app.store.data.history[1].score==s.final)
    elseif n==20 then tap("close")
    elseif n==21 then
        tap("again")
        assert(app.s.cash==1000 and app.s.opened==0 and reload().cash==1000)
    elseif n==22 then tap("settings")
    elseif n==23 then tap("notes") assert(app.store.data.prefs.seen)
    elseif n==24 then tap("close")
    elseif n==25 then tap("close")
    elseif n==26 then
        assert(not app.modal and app.page=="market" and Game.valid(app.s))
        tap("buy")
    elseif n==27 then
        tap("fine")
    elseif n==28 then
        local _,_,cy=Stage.layout(app.h)
        pointer("Down",185,cy+11)
        assert(app.down.rub and app.radius<.2)
    elseif n==29 then
        if app.down.held<.22 then n=n-1 return end
        local _,_,cy=Stage.layout(app.h)
        pointer("Cancel",185,cy+11)
        assert(not app.down and s.stage=="window" and reload().current.rub.area>0)
        local old=s.current.rub.rev
        pointer("Down",185,cy+11) pointer("Up",185,cy+11)
        assert(s.current.rub.rev==old,"repeating a cut should not award another finding")
        tap("brush")
    elseif n==30 then
        assert(app.cleaning)
        local _,_,cy=Stage.layout(app.h)
        assert(s.current.rub.cleanArea==0)
        pointer("Down",170,cy+11) pointer("Move",203,cy+11) pointer("Up",203,cy+11)
        assert(s.current.rub.cleanArea==0 and reload().current.rub.effort>0)
        pointer("Down",203,cy+11)
        for j=1,5 do pointer("Move",j%2==1 and 170 or 203,cy+11) end
        pointer("Up",170,cy+11)
        assert(s.current.rub.cleanArea>0 and reload().current.rub.cleanArea>0)
        local sum=s.cash+Game.offer(s.current)
        tap("takeBid")
        assert(sum==s.cash)
    elseif n==31 then tap("buy")
    elseif n==32 then tap("strip")
    elseif n==33 then
        assert(s.stage=="clean" and not Game.dispose(s,false))
        local _,_,cy=Stage.layout(app.h)
        if manualStep==0 then
            pointer("Down",135,cy) pointer("Move",255,cy) pointer("Up",255,cy)
            assert(reload().current.rub.cleanArea==0 and not app.fx)
        end
        if manualStep==0 then
            pointer("Down",153,cy-38)
            assert(app.down and app.down.wash,"start on the shell, not the upper-left air")
        end
        local row=math.floor(manualStep/24)
        local pass=math.floor(manualStep/4)
        local u=(manualStep%4+1)/4
        local x=pass%2==0 and 120+150*u or 270-150*u
        pointer("Move",x,cy+(row-2)*35)
        manualStep=manualStep+1
        if manualStep<120 then n=n-1 return end
        pointer("Up",120,cy+70)
        assert(s.current.rub.cleanArea>.105 and not app.fx and s.stage=="clean")
        print("[BrushTest] large manual patch, no automatic reveal",s.current.rub.effort)
        tap("sweep")
    elseif n==34 then
        assert(s.stage=="result" and s.current.rub==nil and reload().stage=="result")
        tap("sellResult")
    elseif n==35 then tap("home")
    elseif n==36 then
        assert(s.business and s.cash==1000 and #s.bag==0)
        tap("buy")
    elseif n==37 then tap("strip")
    elseif n==38 then tap("sweep")
    elseif n==39 then tap("keep")
    elseif n==40 then tap("bag")
    elseif n==41 then
        assert(#s.bag==1 and Store.open(912).data.business.bag[1].value==s.bag[1].value)
        assert(app.modal=="catalog" and Stage.placeKey=="vault")
        tap("cards")
    elseif n==42 then tap("close")
    elseif n==43 then tap("arena")
    elseif n==44 then tap("enter")
    elseif n==45 then
        assert(not s.business and s.opened==2)
        tap("home")
    elseif n==46 then
        assert(s.business and #s.bag==1 and s.cash<1000)
        tap("rank")
    elseif n==47 then tap("total")
    elseif n==48 then
        assert(app.boardTab=="total") tap("close")
    elseif n==49 then
        app.sample=s.stock[1] app.others={s.stock[2],s.stock[3]} tap("choice1")
    elseif n==50 then tap("buySealed") assert(s.sealed[1]==app.sample and s.stock[2]==app.others[1] and s.stock[3]==app.others[2])
    elseif n==51 then tap("bag")
    elseif n==52 then tap("filter2")
    elseif n==53 then tap("green1")
    elseif n==54 then tap("cancelStored")
    elseif n==55 then tap("green1")
    elseif n==56 then app.paidCash=s.cash tap("openStored") assert(s.current==app.sample and s.cash==app.paidCash)
    elseif n==57 then tap("stash") assert(s.sealed[1]==app.sample and #s.sealed==1 and s.cash==app.paidCash)
    elseif n==58 then
        local restored=Store.open(12).data.business
        assert(#restored.sealed==1 and restored.sealed[1].seed==app.sample.seed and restored.stock[2].seed==app.others[1].seed)
        assert(bookStep==13) print("[GuideTest] PASSED 13 guide actions and no game mutations")
        tap("bag")
    elseif n==59 then tap("stock1")
    elseif n==60 then
        assert(app.page=="bag" and s.business and app.single)
        app.prior={s.cash,s.seed,s.bag[1].value,Game.total(s)}
        tap("care")
    elseif n==61 then
        assert(app.bench and Stage.placeKey=="bench" and app.bench.stage==1)
        tap("careStep4")
        assert(app.bench.lesson==4 and not app.bench.w.ridge and not app.bench.w.furrow)
    elseif n==62 and app.bench.lesson then
        tap("dryFast")
        n=n-1
    elseif n==62 then
        if app.bench.airy then n=n-1 return end
        assert(app.bench.stage==2 and not s.bag[1].airUntil)
        local b=app.bench
        local cy=app.h*.5-Stage.actors[1].node.position.y*100
        pointer("Down",195,cy) pointer("Up",195,cy)
        assert(not b.w.furrow)
        local oldSpin=b.spin
        pointer("Down",22,cy) pointer("Move",195,cy) pointer("Up",195,cy)
        assert(b.spin and b.spin~=oldSpin and not b.w.furrow)
        -- The default display now begins diagonally. A near-side point must
        -- still follow the finger in screen space after turning to the back.
        app:pose()
        local node=Stage.actors[1].node
        local probe=node:WorldToLocal(node.position+Vector3(0,0,-.82))
        local start=Stage.camera:WorldToScreenPoint(node:LocalToWorld(probe))
        pointer("Down",24,cy) pointer("Move",39,cy+9) pointer("Up",39,cy+9)
        app:pose()
        local finish=Stage.camera:WorldToScreenPoint(node:LocalToWorld(probe))
        assert(finish.x>start.x and finish.y>start.y and not b.w.furrow)
        rubShell(3)
        assert(b.w.furrow>=100 and not b.w.ridge)
        assert(Store.open(33).data.business.bag[1].furrow==b.w.furrow)
    elseif n==63 then tap("careHand")
    elseif n==64 then
        rubShell(4)
        local w=app.bench.w
        assert(w.ridge>180 and Store.open(34).data.business.bag[1].ridge==w.ridge)
        local t=target("original")
        local x,y=t.x+t.w*.5,t.y+t.h*.5
        pointer("Down",x,y) assert(app.bench.compare)
        app:pose() pointer("Up",x,y) assert(not app.bench.compare)
        app.keptRidge=w.ridge
        tap("careBack")
    elseif n==65 then
        assert(app.page=="bag" and not app.bench)
        tap("care")
    elseif n==66 then
        local b=app.bench
        local w=b.w
        assert(w.ridge>=app.keptRidge)
        if b.stage~=5 then
            local nextTool=require("Walnut/Care").nextTool(w)
            if b.tool~=nextTool then tap(nextTool=="hand" and "careHand" or "careBrush")
            else rubShell(5) end
            n=n-1 return
        end
        assert(w.ridge==1000 and w.furrow==1000)
        -- The surface is drawn after Update. Wait for the celebration to play
        -- and the final action to replace the two tool buttons.
        if b.reveal and b.age-b.reveal<1 then n=n-1 return end
        tap("putAway")
    elseif n==67 then
        local restored=Store.open(34).data.business.bag[1]
        assert(not app.bench and app.modal=="catalog" and restored.ridge==1000 and restored.furrow==1000)
        assert(app.prior[1]==s.cash and app.prior[2]==s.seed and app.prior[3]==restored.value and app.prior[4]==Game.total(s))
        assert(#s.sealed==1 and not s.sealed[1].ridge and not s.sealed[1].furrow)
        print("[CareTest] PASSED real brush, hand, compare, reopen, finish, unchanged price & cash")
        print("[WalnutTest] PASSED 67 steps / local save revision "..app.store.rev)
        qaMode=nil
    end
end
function WalnutUpdate(event,data)
    onFrame(event,data)
    if qaMode then
        local ok,err=pcall(flow)
        if not ok then qaMode=nil error("step "..n.." "..tostring(err)) end
    end
end
