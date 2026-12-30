local C=require("Walnut/Care")
local D=require("Walnut/Data")
local P=require("Walnut/Renderer")
local text,btn=P.text,P.button
local gold,white,soft,jade=P.gold,P.white,P.soft,P.jade
local colors={0xCA7C30,0xE3BC80,0xC66328,0xB63716,0x86170F}
local lessons={
    {"新剥有水光","刚刷净的壳面还带水分，收在阴凉处慢慢干。"},
    {"白茬见底色","水光退去，壳色偏浅黄。用干刷清理深沟。"},
    {"凸棱先走色","手掌先碰到凸棱，沟底还浅，就该换刷子了。"},
    {"挂瓷是抛光","反复盘刷让棱面渐亮，转到光下最容易看清。"},
    {"日久成包浆","盘久了渐红发亮，深浅各异，无需额外涂油。"},
}
local function lineOfTime(stage,y,lesson)
    for i,name in ipairs(C.stages) do
        local x=47+74*(i-1)
        local active=i==stage
        if i>1 then P.line(x-56,y,x-18,y,gold,1,i<=stage and 217 or 55) end
        if active then
            P.glow(x,y,26,0xEA9940,91)
            P.circle(x,y,15,gold,245,1.55)
        end
        local r=active and 11 or 8
        P.circle(x,y+1,r+1,0x3B190A)
        P.circle(x,y,r,colors[i])
        P.circle(x,y,r,0xFDD28B,175,.75)
        P.circle(x-r*.3,y-r*.36,r*.44,0xFFF1C4,63)
        P.circle(x-r*.35,y-r*.45,r*.16,white,204)
        if lesson==i then P.line(x-18,y+45,x+18,y+45,jade,1.5) end
        P.hit("careStep"..i,x-34,y-18,68,61,"careStep",i)
        text(x,y+31,name,active and 17 or 14,active and gold or soft,nil,active and "bold" or "sans")
    end
end
local function meter(x,y,label,score,color)
    local pct=math.floor((score or 0)/10)
    text(x,y,label,15,white,"l","bold",88)
    text(x+153,y,pct.."%",15,color,"r","bold",56)
    P.fill(x,y+16,153,5,0x624336,185,3)
    if pct>0 then P.fill(x,y+16,math.max(4,153*pct/100),5,color,241,3) end
end
local function tip(b)
    local w=b.w
    if b.lesson then return table.unpack(lessons[b.lesson]) end
    if b.compare then return "白茬对照","松开回到当前皮色" end
    if b.stage==1 then
        if b.airy then return "阴干中","水光慢慢褪去，露出浅黄的底色" end
        return "新核先阴干","入库后自动阴干，离线也计时"
    end
    if b.stage==5 then return "枣红透亮","拖动赏玩，按住右上角对照最初的白茬" end
    if (w.furrow or 0)<C.BASE then return "干刷打底","在核桃上来回刷，沟纹刷到 10% 再上手" end
    if (b.tool=="brush" and (w.furrow or 0) or w.ridge or 0)>=C.limit(w,b.tool) then
        if b.tool=="brush" then return "该换手盘了","沟里已经刷匀，换净手盘亮凸棱" end
        return "该刷沟了","棱面走色更快，换鬃刷赶一赶沟底"
    end
    if b.tool=="brush" then return "鬃刷入沟","在核桃上来回刷，拖动空白处转到背面" end
    return "净手揉盘","在核桃上打圈揉转，凸棱会先红起来"
end
return function(app)
    local b,h=app.bench,app.h
    local w=b.w
    local y=h*.49
    local bottom=h-145
    local compact=h<786
    local top=y+(compact and 51 or 72)
    local space=bottom-top
    P.fade(0,0,390,128,0x0F0804,217,0)
    P.hit("careFruit",0,0,390,y+37)
    btn("careBack",13,16,87,39,"回藏品","dark",nil,nil,15)
    text(195,36,"盘玩台",32,gold,nil,"brush",140,255,true)
    btn("original",285,16,92,39,b.compare and "松开还原" or "按住对照",b.compare and "gold" or "ink",nil,nil,15)
    text(195,83,D.title(w),23,white,nil,"serif",206,255,true)
    if b.item.b then
        for i,name in ipairs({"甲","乙"}) do
            btn("side"..i,i==1 and 37 or 300,68,53,37,name,b.side==i and "gold" or "dark","side",i,17)
        end
    end
    if b.cursor then
        local x,t=b.cursor.x,b.cursor.y
        if b.tool=="brush" then P.scrub(x,t,b.age)
        else P.circle(x,t,17,gold,148,1.3) P.glow(x,t,23,0xFFD186,85) end
    end
    P.fade(0,y+28,390,54,0x170D08,0,235)
    P.fill(0,y+82,390,h-y-82,0x170D08,235)
    lineOfTime(b.compare and 2 or b.stage,top,b.lesson)
    local title,hint=tip(b)
    local headline=top+space*.39
    text(195,headline,title,compact and 24 or 28,gold,nil,"brush",332,255,true)
    text(195,headline+(compact and 24 or 31),hint,compact and 14 or 15,white,nil,"sans",354)
    local meterY=bottom-(compact and 45 or 55)
    if b.stage==1 then
        local remaining=math.max(0,(w.airUntil or 0)-os.time())
        local pct=1-C.wet(w)
        if b.airy then pct=1-b.airy*math.max(0,1-(b.age-b.start)/2.4) end
        local eta=string.format("%02d:%02d",math.floor(remaining/60),remaining%60)
        text(195,meterY,b.airy and "时光流转" or "还需  "..eta,17,jade,nil,"bold",300)
        P.fill(42,meterY+19,306,5,0x644733,210,3)
        P.fill(42,meterY+19,math.max(3,pct*306),5,jade,247,3)
        btn("dryFast",18,bottom,354,54,b.airy and "正在阴干" or "快进阴干",b.airy and "dull" or "jade")
    else
        meter(27,meterY,"棱面",w.ridge,gold)
        meter(209,meterY,"沟纹",w.furrow,jade)
        if b.stage==5 then
            if b.item.b and C.stage(b.side==1 and b.item.b or b.item.a)<5 then
                btn("careOther",18,bottom,354,54,"接着盘另一颗","jade","side",3-b.side)
            else btn("putAway",18,bottom,354,54,"收回仓库","jade","bag") end
        else
            local canHand=(w.furrow or 0)>=C.BASE
            btn("careBrush",16,bottom,174,54,"鬃刷清沟",b.tool=="brush" and "jade" or "dark")
            btn("careHand",200,bottom,174,54,"净手盘玩",not canHand and "dull" or b.tool=="hand" and "lacquer" or "dark")
        end
    end
    if app.toastTime>0 then
        P.plaque(25,y-48,340,40,"ink")
        text(195,y-28,app.toast,15,white,nil,"bold",318)
    end
end
