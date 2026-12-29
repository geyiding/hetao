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
        elseif mode=="shop" or mode=="pair" or mode=="play" or mode=="patina" then
            if w.value>w.cost and w.defect==0 then
                Game.buy(s,2) Game.cut(s) Game.strip(s) Game.dispose(s,true)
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
    if mode=="play" then
        local original=Store.open
        local profile=original(123)
        assert(profile.uid=="guest" and profile.rev==0,"QA requires offline mode and new slots, guest="..tostring(profile.uid=="guest").." rev="..tostring(profile.rev))
        profile.data.run=s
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
    testStore.finish=Store.finish
    Store.open=function() return testStore end
    startNormal()
    app.rank.sync=function(b) b.status="登录 TapTap 后可查看云榜" end
    if mode=="cloud" then
        app:act("rank")
        for i=1,11 do app.rank.rows[i]={score=1500000-i*10561,me=i==4,name=i==4 and "我" or "核友"..i} end
        app.rank.mine=4
        return
    end
    if mode=="market" then return end
    if mode=="settings" or mode=="help" or mode=="rank" or mode=="notes" then app:act(mode) return end
    if mode=="full" then
        for turn=1,12 do
            if s.stage=="perk" then app:act("skill",1) end
            if s.stock[1].cost>s.cash then break end
            s.selected=1
            app:act("buy") app:act("cut") app:act("strip") app:act("sellResult")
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
        if mode~="rubLive" then app.brush=nil end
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
    if mode=="shop" or mode=="pair" or mode=="patina" then
        app:act("shop")
        if mode~="shop" then app:act("buyPair") assert(s.pairs==1) if mode=="patina" then app:act("patina") end end
        return
    end
end