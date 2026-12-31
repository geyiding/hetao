local C=require("Walnut/Care")
local D=require("Walnut/Data")
local P=require("Walnut/Renderer")
local text,btn=P.text,P.button
local gold,white,soft,jade=P.gold,P.white,P.soft,P.jade

local lessons={
    {"新剥有水光","刚刷净的壳面还带水分，阴干后露出浅黄底色。"},
    {"白茬见底色","水光褪去露出白茬，每天转两下完成今日盘玩进度。"},
    {"渐入走色期","每日定量揉搓与隔夜静置让核桃慢慢变润变暖，身价同步上涨。"},
    {"挂瓷渐玉化","壳面泛出温润瓷光，按住右上角可随时对比最初白茬。"},
    {"玉化大包浆","通透圆润、光华内敛，身价达到满级包浆加成。"},
}

local function lineOfTime(stage,y,lesson,beads)
    for i,name in ipairs(C.stages) do
        local x=47+74*(i-1)
        local active=i==stage
        if i>1 then P.line(x-56,y,x-18,y,gold,1,i<=stage and 217 or 55) end
        if active then
            P.glow(x,y,26,beads[i],95)
            P.circle(x,y,15,gold,245,1.6)
        end
        local r=active and 11 or 8
        P.circle(x,y+1,r+1,0x2C1509)
        P.circle(x,y,r,beads[i])
        P.circle(x,y,r,0xFDD28B,175,.75)
        P.circle(x-r*.3,y-r*.36,r*.44,0xFFF1C4,63)
        P.circle(x-r*.35,y-r*.45,r*.16,white,204)
        if lesson==i then P.line(x-18,y+44,x+18,y+44,jade,1.5) end
        P.hit("careStep"..i,x-34,y-18,68,60,"careStep",i)
        text(x,y+30,name,active and 16.5 or 13.5,active and gold or soft,nil,active and "bold" or "sans")
    end
end

local function tip(b,st,doneToday)
    if b.lesson then return table.unpack(lessons[b.lesson]) end
    if b.compare then return "白茬对照","松开即可回到当前包浆色" end
    if b.stage==1 then
        if b.airy then return "阴干退水","水光慢慢褪去，露出浅黄底色" end
        return "先阴干再盘","点下方「快进阴干」，立即开始今日盘玩"
    end
    if b.stage==5 then
        return C.termTitle(b.w),"已玉化大成！可拖动赏玩玻璃底瓷光或切换走色风格"
    end
    if doneToday then
        return "今日盘玩已完成","皮色已润深一层，按住「对照白茬」看变化，明天继续养"
    end
    if b.autoRub then
        return "正在盘玩今日进度 · "..st.name,"颜色正慢慢变润，身价随包浆进度自然上涨"
    end
    local doneD,totD=C.daysDone(b.w)
    local nextDay=math.min(totD,doneD+1)
    if b.stage==2 then
        return string.format("今日可盘（第 %d/%d 天）",nextDay,totD),"转两下揉搓核桃，或点下方按钮完成今日 100% 进度"
    end
    return C.termTitle(b.w),string.format("今日第 %d/%d 天可继续盘玩，转两下即可完成当日进度",nextDay,totD)
end

return function(app)
    local b,h=app.bench,app.h
    local w=b.w
    local st=C.styleInfo(w)
    local doneToday=C.doneToday(w)
    local y=h*.475
    local bottom=h-145
    local compact=h<786
    local top=y+(compact and 40 or 52)

    P.fade(0,0,390,124,0x0F0804,217,0)
    P.hit("careFruit",0,0,390,y+32)
    local backLabel=b.returnTo=="catalog" and "回仓库" or (b.item.b and "回对子" or "回鉴赏")
    btn("careBack",13,16,86,38,backLabel,"dark",nil,nil,15)
    text(195,35,"盘玩台",31,gold,nil,"brush",140,255,true)
    btn("original",285,16,92,38,b.compare and "松开还原" or "对照白茬",b.compare and "gold" or "ink",nil,nil,14.5)
    text(195,80,D.title(w),22,white,nil,"serif",206,255,true)
    if b.item.b then
        for i,name in ipairs({"甲","乙"}) do
            btn("side"..i,i==1 and 34 or 303,65,53,36,name,b.side==i and "gold" or "dark","side",i,16)
        end
    end
    if b.cursor then
        local x,t=b.cursor.x,b.cursor.y
        P.circle(x,t,18,gold,160,1.4)
        P.glow(x,t,26,st.swatch,95)
    end

    P.fade(0,y+18,390,52,0x170D08,0,238)
    P.fill(0,y+70,390,h-y-70,0x170D08,238)
    lineOfTime(b.compare and 2 or b.stage,top,b.lesson,st.beads)

    local title,hint=tip(b,st,doneToday)
    local headY=top+(compact and 62 or 72)
    text(195,headY,title,compact and 22 or 25,doneToday and b.stage<5 and jade or gold,nil,"brush",350,255,true)
    text(195,headY+(compact and 22 or 26),hint,compact and 12.5 or 13.5,white,nil,"sans",360)

    -- 4 Wenwan patina finish selector (live switches shader palette!).
    local styleY=headY+(compact and 40 or 48)
    local swW=88
    local swGap=6
    local sx0=math.floor((390-(swW*4+swGap*3))*.5)
    for i,item in ipairs(C.styles) do
        local x=sx0+(i-1)*(swW+swGap)
        local active=(C.style(w)==i)
        P.fill(x,styleY,swW,30,active and 0x3D2512 or 0x1E140D,240,7)
        P.polygon({x+5,styleY,x+swW-5,styleY,x+swW,styleY+5,x+swW,styleY+25,x+swW-5,styleY+30,x+5,styleY+30,x,styleY+25,x,styleY+5},
            active and gold or 0x7A5E42,235,active and 1.7 or 1.0)
        P.circle(x+12,styleY+15,5.2,item.swatch)
        P.circle(x+12,styleY+15,5.2,0xFFE6B0,170,.7)
        text(x+52,styleY+15,item.name,11.5,active and 0xFFF2C2 or soft,nil,"bold",64)
        P.hit("patinaStyle"..i,x,styleY,swW,30,"patinaStyle",i)
    end

    -- Progress & live valuation section: clearly separates daily quota vs total patina & price growth.
    if b.stage==1 then
        local meterY=bottom-(compact and 36 or 42)
        local remaining=math.max(0,(w.airUntil or 0)-os.time())
        local pct=1-C.wet(w)
        if b.airy then pct=1-b.airy*math.max(0,1-(b.age-b.start)/2.0) end
        local eta=string.format("%02d:%02d",math.floor(remaining/60),remaining%60)
        text(24,meterY,"阴干进度",14,white,"l","bold",120)
        text(366,meterY,b.airy and "时光流转中..." or "剩余 "..eta,14,jade,"r","bold",160)
        P.fill(24,meterY+15,342,6,0x583E2E,210,3)
        P.fill(24,meterY+15,math.max(4,pct*342),6,jade,247,3)
        btn("dryFast",16,bottom,358,54,b.airy and "正在阴干..." or "快进阴干 · 开始今日盘玩",b.airy and "dull" or "jade")
    elseif b.stage==5 then
        local meterY=bottom-(compact and 36 or 42)
        local mult=C.valueMult(w)
        text(24,meterY,string.format("已玉化大成 100%% · 身价×%.2f",mult),14,jade,"l","bold",266)
        text(366,meterY,"¥"..P.money(C.appraise(w)),16,gold,"r","bold",92)
        P.fill(24,meterY+15,342,6,st.swatch,247,3)
        if b.item.b and C.stage(b.side==1 and b.item.b or b.item.a)<5 then
            local otherSide=3-b.side
            local otherW=otherSide==1 and b.item.a or b.item.b
            local otherDone=C.doneToday(otherW)
            btn("careOther",16,bottom,358,54,
                otherDone and ("查看另一颗（"..(otherSide==1 and "甲" or "乙").." · 今日已盘）") or ("接着盘另一颗（"..(otherSide==1 and "甲" or "乙").."）"),
                otherDone and "dark" or "jade","side",otherSide)
        else
            btn("putAway",16,bottom,358,54,"大功告成 · 收回仓库","jade")
        end
    else
        local totalPct=C.progress(w)
        local dayPct=C.todayPct(w)
        local mult=C.valueMult(w)
        local doneD,totD=C.daysDone(w)
        local row1Y=bottom-(compact and 50 or 56)
        local row2Y=bottom-(compact and 27 or 31)
        text(24,row1Y,string.format("总包浆 %d%%（已养 %d/%d 天）· 身价×%.2f",totalPct,doneD,totD,mult),13,gold,"l","bold",272)
        text(366,row1Y,"¥"..P.money(C.appraise(w)),15.5,gold,"r","bold",90)
        text(24,row2Y,doneToday and "今日盘玩 100% · 已完成" or string.format("今日盘玩 %d%%",dayPct),13,doneToday and jade or white,"l","bold",210)
        text(366,row2Y,doneToday and "明日解锁下一天" or "转两下即可盘满今日",12,doneToday and jade or soft,"r","sans",156)
        P.fill(24,row2Y+13,342,6,0x583E2E,210,3)
        if dayPct>0 then P.fill(24,row2Y+13,math.max(5,342*dayPct/100),6,doneToday and jade or st.swatch,247,3) end

        if doneToday then
            local otherSide=b.item.b and (3-b.side) or nil
            local otherW=otherSide and (otherSide==1 and b.item.a or b.item.b) or nil
            if otherW and C.stage(otherW)<5 and not C.doneToday(otherW) then
                btn("careOther",16,bottom,358,54,"今日已完成 · 接着盘另一颗（"..(otherSide==1 and "甲" or "乙").."）","jade","side",otherSide)
            else
                btn("putAway",16,bottom,358,54,"今日盘玩已完成 · 明日再来（回仓库）","dark")
            end
        else
            btn("autoRub",16,bottom,358,54,b.autoRub and "暂停自动盘玩（可随时手揉）" or "自动盘玩 · 完成今日进度",b.autoRub and "gold" or "jade")
        end
    end

    if app.toastTime>0 then
        P.plaque(25,y-48,340,40,"ink")
        text(195,y-28,app.toast,15,white,nil,"bold",318)
    end
end
