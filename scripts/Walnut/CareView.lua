local C=require("Walnut/Care")
local D=require("Walnut/Data")
local P=require("Walnut/Renderer")
local text,btn=P.text,P.button
local gold,white,soft,jade=P.gold,P.white,P.soft,P.jade

local lessons={
    {"新剥有水光","刚刷净的壳面还带水分，阴干后露出浅黄底色。"},
    {"白茬见底色","水光褪去露出白茬，滑动核桃即可轻松盘玩上色。"},
    {"渐入走色期","油脂与微氧化让核桃慢慢变润变暖，过程肉眼可见。"},
    {"挂瓷渐玉化","壳面泛出温润瓷光，按住右上角可随时对比最初白茬。"},
    {"玉化大包浆","通透圆润、光华内敛，可任选 4 种文玩走色风格。"},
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

local function tip(b,st)
    if b.lesson then return table.unpack(lessons[b.lesson]) end
    if b.compare then return "白茬对照","松开即可回到当前包浆色" end
    if b.stage==1 then
        if b.airy then return "阴干退水","水光慢慢褪去，露出浅黄底色" end
        return "先阴干再盘","点下方「快进阴干」，立即体验渐变包浆"
    end
    if b.stage==5 then
        return C.termTitle(b.w),"拖动赏玩玻璃底瓷光，或切换下方色系体验不同皮色"
    end
    if b.autoRub then
        return "舒缓慢盘 · "..st.name,"正在慢慢走色挂瓷，也可直接划动核桃加速"
    end
    if b.stage==2 then return "划动开始盘玩","单指在核桃上来回揉搓，或点「自动慢盘」看它渐变" end
    if b.stage==3 then return C.termTitle(b.w),"继续揉搓或放仓库自然养色，皮色正逐渐沉淀" end
    return C.termTitle(b.w),"瓷光已现！再养片刻便成温润大包浆"
end

return function(app)
    local b,h=app.bench,app.h
    local w=b.w
    local st=C.styleInfo(w)
    local y=h*.475
    local bottom=h-145
    local compact=h<786
    local top=y+(compact and 44 or 56)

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

    local title,hint=tip(b,st)
    local headY=top+(compact and 66 or 76)
    text(195,headY,title,compact and 23 or 26,gold,nil,"brush",344,255,true)
    text(195,headY+(compact and 23 or 27),hint,compact and 13 or 14,white,nil,"sans",356)

    -- 4 Wenwan patina finish selector (live switches shader palette!).
    local styleY=headY+(compact and 44 or 52)
    local swW=88
    local swGap=6
    local sx0=math.floor((390-(swW*4+swGap*3))*.5)
    for i,item in ipairs(C.styles) do
        local x=sx0+(i-1)*(swW+swGap)
        local active=(C.style(w)==i)
        P.fill(x,styleY,swW,32,active and 0x3D2512 or 0x1E140D,240,7)
        P.polygon({x+5,styleY,x+swW-5,styleY,x+swW,styleY+5,x+swW,styleY+27,x+swW-5,styleY+32,x+5,styleY+32,x,styleY+27,x,styleY+5},
            active and gold or 0x7A5E42,235,active and 1.7 or 1.0)
        P.circle(x+12,styleY+16,5.5,item.swatch)
        P.circle(x+12,styleY+16,5.5,0xFFE6B0,170,.7)
        text(x+52,styleY+16,item.name,11.5,active and 0xFFF2C2 or soft,nil,"bold",64)
        P.hit("patinaStyle"..i,x,styleY,swW,32,"patinaStyle",i)
    end

    -- Single clean unified progress bar (no more confusing dual-bar stalls!).
    local meterY=bottom-(compact and 36 or 42)
    if b.stage==1 then
        local remaining=math.max(0,(w.airUntil or 0)-os.time())
        local pct=1-C.wet(w)
        if b.airy then pct=1-b.airy*math.max(0,1-(b.age-b.start)/2.0) end
        local eta=string.format("%02d:%02d",math.floor(remaining/60),remaining%60)
        text(24,meterY,"阴干进度",14,white,"l","bold",120)
        text(366,meterY,b.airy and "时光流转中..." or "剩余 "..eta,14,jade,"r","bold",160)
        P.fill(24,meterY+15,342,6,0x583E2E,210,3)
        P.fill(24,meterY+15,math.max(4,pct*342),6,jade,247,3)
        btn("dryFast",16,bottom,358,54,b.airy and "正在阴干..." or "快进阴干 · 开始盘玩",b.airy and "dull" or "jade")
    else
        local pct=C.progress(w)
        local mult=C.valueMult(w)
        local vInfo=C.variety(w)
        local infoStr=string.format("包浆 %d%% · 身价×%.2f（存库%d天玉化）",pct,mult,(vInfo and vInfo.patinaDays) or 6)
        text(24,meterY,infoStr,13.5,white,"l","bold",276)
        text(366,meterY,"¥"..P.money(C.appraise(w)),15,gold,"r","bold",86)
        P.fill(24,meterY+15,342,6,0x583E2E,210,3)
        if pct>0 then P.fill(24,meterY+15,math.max(5,342*pct/100),6,st.swatch,247,3) end
        if b.stage==5 then
            if b.item.b and C.stage(b.side==1 and b.item.b or b.item.a)<5 then
                btn("careOther",16,bottom,358,54,"接着盘另一颗（"..(b.side==1 and "乙" or "甲").."）","jade","side",3-b.side)
            else
                btn("putAway",16,bottom,358,54,"大功告成 · 收回仓库","jade")
            end
        else
            btn("autoRub",16,bottom,358,54,b.autoRub and "暂停自动慢盘（可随时手揉）" or "自动慢盘 · 观赏渐变包浆",b.autoRub and "gold" or "jade")
        end
    end

    if app.toastTime>0 then
        P.plaque(25,y-48,340,40,"ink")
        text(195,y-28,app.toast,15,white,nil,"bold",318)
    end
end
