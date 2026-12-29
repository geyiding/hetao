local UI=require("urhox-libs/UI")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local Notes=require("Walnut/UpdateNotes")
local Modals=require("Walnut/Modals")
local U={}
local text,button,money,signed=P.text,P.button,P.money,P.signed
local white,gold,soft,jade,red=P.white,P.gold,P.soft,P.jade,P.red
local min,max,abs,sin=math.min,math.max,math.abs,math.sin
local nav={{"market","青皮摊"},{"shop","成品摊"},{"bag","核桃匣"},{"rank","身家榜"},{"settings","设置"}}
local function dock(app)
    local y=app.h-73
    P.fade(0,y-8,390,81,0x0F0C09,34,247)
    P.line(14,y,376,y,0xCCA772,1,116)
    for i,v in ipairs(nav) do
        local x=39+78*(i-1)
        local active=v[1]==app.page
        local col=active and gold or 0xDBC8AC
        if active then
            P.glow(x,y+29,45,0xF7AD40,52)
            P.line(x-23,y,x+23,y,gold,2,235)
        end
        P.icon(v[1],x,y+23,col)
        text(x,y+49,v[2],13,col,nil,active and "bold" or "sans")
        P.hit(v[1],x-37,y+1,74,64)
        if v[1]=="bag" and #app.s.bag>0 then
            P.circle(x+15,y+14,9,0xAD3220) text(x+15,y+14,#app.s.bag,11,white,nil,"bold")
        elseif v[1]=="settings" and Notes.HasUnread(app.store.data.prefs) then P.circle(x+14,y+12,4,0xFF5841) end
    end
end
local function top(app)
    local s=app.s
    P.fade(0,0,390,124,0x160F09,207,0)
    P.coin(30,32,13)
    text(51,30,money(s.cash),29,gold,"l","bold",116,255,true)
    local count=s.opened
    local opening=s.stage=="knife" or s.stage=="window"
    if not opening then
    if count<12 then
        text(17,65,"还可开 "..(12-count).." 颗",14,white,"l","bold",120,255,true)
    else text(17,65,"本局已开满",14,gold,"l","bold",120,255,true) end
    for i=1,12 do P.fill(18+(i-1)*10.8,81,8,3,i<=count and 0x897456 or gold,230,1.2) end
    end
    P.circle(186,30,12,0x231508,148)
    P.circle(186,30,11,gold,185,1)
    text(186,29,"?",16,gold,nil,"bold")
    P.hit("help",166,9,40,42)
    if s.stage=="market" then
        button("exit",284,50,90,38,"结账离场","ink",nil,nil,15)
    elseif s.stage~="end" and s.stage~="perk" then
        text(370,67,"第 "..count.." 颗",16,gold,"r","bold",112,255,true)
    end
    if #s.bag>0 and not opening then
        text(371,106,"匣中另有  "..money(G.total(s)-s.cash),13,white,"r",nil,177,255,true)
    end
end
local function marker(x,y,price,idx,chosen)
    local w=chosen and 94 or 75
    P.plaque(x-w/2,y-15,w,30,chosen and "gold" or "ink",6)
    text(x,y-1,"¥ "..money(price),chosen and 18 or 15,chosen and 0x53260E or gold,nil,"bold",w-11)
    P.hit("choice"..idx,x-w*.5-2,y-22,w+4,44,"choice",idx)
end
local function pairFacts(a,b,top,bot)
    local size=14
    for j,label in ipairs({"边宽","肚宽","高度","重量"}) do text(81+(j-1)*78,top,label,13,soft) end
    for i,w in ipairs({a,b}) do
        local y=top+(bot-top)*i/2
        text(25,y,i==1 and "甲" or "乙",size,i==1 and jade or gold,"l","serif")
        for j,k in ipairs({"edge","belly","height","weight"}) do
            local col=(abs(a[k]-b[k])>(j==4 and 1.2 or .6)) and red or white
            text(81+(j-1)*78,y,string.format("%.1f",w[k]),size,col,nil,"bold")
        end
    end
end
local function tagLine(str,y,col)
    text(195,y,str,15,col or soft,nil,"sans",350,255,true)
end
local function flags(s,w)
    local a=w.shortRib and "两棱半" or w.ribs==2 and "双棱" or w.ribs==3 and "三棱" or "四棱"
    return a.."  ·  "..D.patterns[w.pattern].."  ·  "..(w.height/w.edge<.9 and "矮桩" or "高桩")
end
local function facts(w,y)
    text(195,y,string.format("边 %.1f    肚 %.1f    高 %.1f mm      %.1f g",w.edge,w.belly,w.height,w.weight),15,white,nil,"bold",350)
end
local function heading(str,y,limit)
    text(195,y,str,35,white,nil,"brush",limit or 342,255,true)
end
local function mainAction(id,x,width,y,label,skin,enabled)
    button(id,x,y,width,56,label,enabled==false and "dull" or skin,nil,nil,width<160 and 17 or 21)
end
local function tabMarket(app,base,r,cy,topY,act)
    local s=app.s
    local w=s.stock[s.selected]
    if not w then
        heading("收摊了",topY+18)
        tagLine("十二颗已经开完，匣里的核桃还能找对",topY+61)
        text(195,act-45,"离场可得  "..money(G.total(s)),23,gold,nil,"bold")
        mainAction("bag",16,132,act,"看核桃匣","ink")
        mainAction("exit",158,216,act,"结账离场","lacquer")
        return
    end
    local l,ri=(s.selected+1)%3+1,s.selected%3+1
    P.hit("fruit",195-r-5,cy-r-5,2*r+10,2*r+10)
    for _,v in ipairs({{47,l},{343,ri}}) do
        local x,i=v[1],v[2]
        P.hit("fruit"..i,x-45,base-111,90,124,"choice",i)
        text(x,base-104,D.varieties[s.stock[i].type].short,15,white,nil,"bold",84,255,true)
        marker(x,base+2,s.stock[i].cost,i,false)
    end
    marker(195,base+17,w.cost,s.selected,true)
    local v=D.varieties[w.type]
    local y=topY+15
    local titleWidth=utf8.len(v.name)*34
    text(183,y,v.name,35,white,nil,"brush",282,255,true)
    P.seal(187+titleWidth*.5+15,y,"青皮")
    local d=(act-y)/5
    text(195,y+d*1.02,string.format("%s     %.1f mm     %d g",v.origin,w.outer,w.grams),16,gold,nil,"bold",350,255,true)
    P.rule(y+d*1.56,300)
    tagLine(w.clue.."，"..w.skin,y+d*2.15,white)
    tagLine(s.perks[3] and w.insight or v.note,y+d*2.98,s.perks[3] and jade or soft)
    if not G.canBuy(s) then
        tagLine(#s.bag>0 and "现钱不够，卖出匣里的核桃可回款" or "现钱不够再买一颗，结账后再来",y+d*4,red)
    elseif w.cost>s.cash then tagLine("现钱不够，换一颗看看",y+d*4,red)
    else
        local ev=D.events[s.event]
        tagLine(s.event==1 and (s.opened==0 and "点左右换果，拖动细看青皮" or "点两旁换果，拖动转看背面") or ev.desc,y+d*4,jade)
    end
    local reroll=not s.rerolled and s.cash>=85
    mainAction("shuffle",16,112,act,s.rerolled and "已换过" or "换摊  25","dark",reroll)
    if w.cost<=s.cash then
        mainAction("buy",139,235,act,"买下这颗   ¥"..money(w.cost),"lacquer")
    elseif #s.bag>0 then mainAction("bag",139,235,act,"去匣里卖货","jade")
    elseif not G.canBuy(s) then mainAction("exit",139,235,act,"结账离场","lacquer")
    else mainAction("cheaper",139,235,act,"挑便宜些的","jade") end
end
local function readings(app,w,open)
    local rub=w.rub
    local items=rub and rub.events
    local quote=G.offer(w)
    local delta=quote-w.cost
    local pulse=app.readTime and max(0,1-(app.clock-app.readTime)/.38) or 0
    local height=rub and #rub.events==3 and 93 or 82
    local left=14
    P.fill(left,51,214,height,0x100F0B,209,8)
    P.fill(left,53,3,height-4,open and (delta>=0 and jade or red) or gold,240,2)
    if pulse>0 then P.fill(left,51,214,height,delta>=0 and jade or red,pulse*44,8) end
    if not open then
        text(27,70,"擦窗验货",17,gold,"l","serif")
        text(27,96,rub and "青皮已磨薄，继续擦" or "按住果面，想擦哪就擦哪",14,white,"l",nil,193)
        text(27,118,"拖动空白处转核桃",13,soft,"l")
        return
    end
    text(26,68,"转手盈亏",14,white,"l","bold")
    text(215,68,(delta>0 and "赚 " or delta<0 and "亏 " or "持平  ")..money(math.abs(delta)),
        20+pulse*2,delta>=0 and jade or red,"r","bold",122)
    P.line(25,83,215,83,gold,1,75)
    for i=1,3 do
        local e=items and items[i]
        if not rub and i==1 then e={label=D.tipClue(w),delta=delta} end
        if e then
            local y=height==93 and 95+18*(i-1) or 98+21*(i-1)
            text(26,y,e.label,14,i==1 and white or soft,"l",nil,140,i==3 and 202 or 255)
            text(217,y,signed(e.delta),14,e.delta>=0 and jade or red,"r","bold",50,i==3 and 202 or 255)
        elseif i==2 then text(26,119,"换个位置再擦，报价还会变",12,soft,"l") end
    end
end
local function workbench(app,w,r,cy,y,act)
    local rub=w.rub
    local open=app.s.stage=="window"
    local quote=G.offer(w)
    local d=(act-y)/5
    readings(app,w,open)
    if app.brush then
        local b=app.brush
        local radius=r*app.spec.zoom*app.radius
        P.circle(b.x,b.y,radius,0x20140B,172,3.6)
        P.circle(b.x,b.y,radius,0xFFF0AF,250,1.6)
        if app.clock-(app.lastGrit or -1)<.2 then
            for j=1,8 do
                local a=j*2.4
                local q=(app.clock*2.9+j*.34)%1
                local dist=radius*(.8+.86*q)
                P.circle(b.x+math.cos(a)*dist,b.y+sin(a)*dist+q*q*13,1.6*(1-q)+.5,j%2==0 and gold or jade,193*(1-q))
            end
        end
    end
    local progress=rub and math.floor(rub.area*100+.5) or open and 5 or 0
    text(367,100,"买入 ¥"..money(w.cost),14,white,"r","bold",127,255,true)
    text(367,122,"已擦开 "..(progress==0 and open and "不足 1" or progress).."%",13,gold,"r","bold",127,255,true)
    if open then
        text(195,y,"摊主出价",24,white,nil,"brush",340,255,true)
        text(195,y+d*1.12,"¥ "..money(quote),33,gold,nil,"bold",340,255,true)
    else
        heading("擦青皮",y+3)
        tagLine(D.title(w).."   ·   "..w.skin,y+d*1.14,white)
    end
    local hint=open and "继续擦可能掉价，拖空白处换一面" or "细擦看局部，宽擦看整片纹路"
    if open and rub and rub.seen.half then hint="第三道棱断在半腰，算不上整三棱"
    elseif open and rub and rub.seen.bad then hint="已见硬伤，摊主重新估了价"
    elseif open and D.tipRibs(w)>2 and (not rub or rub.seen.tip) then hint="沿棱往下擦，看它能不能通到底" end
    if app.inspectOnly then hint="拖动果面转看，选细擦或宽擦继续" end
    tagLine(hint,y+d*2.16,soft)
    local ty=y+d*3.35-20
    button("fine",21,ty,108,42,"细擦",not app.inspectOnly and app.radius<.2 and "jade" or "dark")
    button("wide",141,ty,108,42,"宽擦",not app.inspectOnly and app.radius>=.2 and "jade" or "dark")
    button("turn",261,ty,108,42,"只转动",app.inspectOnly and "jade" or "dark")
    if open then mainAction("takeBid",16,166,act,"转手 "..money(quote),"jade")
    else mainAction("cut",16,166,act,"一刀开尖","ink") end
    mainAction("strip",193,181,act,"直接全剥","lacquer")
    text(195,app.h-35,open and "全剥后按品相定价，当前报价作废" or "先擦一小块看看，也可以直接全剥",13,soft,nil,nil,350)
end
local function inspect(app,base,r,cy,topY,act)
    local s=app.s
    local w=s.current
    local y=topY+18
    local d=(act-y)/5
    P.hit("fruit",3,app.s.stage=="result" and 100 or 134,384,base-(app.s.stage=="result" and 55 or 90))
    if app.fx and (app.fx.kind=="peel" or app.fx.kind=="cut" and app.fx.t<.56) then
        heading(app.fx.kind=="peel" and "正在揭皮" or "揭开尖皮",y)
        tagLine(D.title(w).."   ·   买入 "..money(w.cost),y+60,gold)
        return
    end
    if s.stage=="knife" or s.stage=="window" then
        workbench(app,w,r,cy,y,act)
        return
    else
        local gain=w.value-w.cost
        local rich=gain>0
        local title=rich and (w.value>=3*w.cost and "一刀暴涨" or "切涨了") or (gain<0 and "切垮了" or "平出")
        P.plaque(104,base+5,182,35,"ink",6)
        text(195,base+22,D.title(w).."  ·  "..D.grade(w),16,gold,nil,"serif",164)
        local amount=app.fx and app.fx.kind~="cash" and app.fx.t or 2
        local val=math.floor(gain*(1-(1-min(1,amount/.58))^3)+.5)
        text(195,y,title,36,rich and gold or white,nil,"brush",320,255,true)
        if rich then P.number(195,y+d*1.24,val,43,300)
        else text(195,y+d*1.23,signed(val),33,red,nil,"bold") end
        tagLine("买入 "..money(w.cost).."     现在值 "..money(w.value),y+d*2.18,white)
        facts(w,y+d*3)
        tagLine(D.reason(w),y+d*4,rich and jade or red)
        mainAction("keep",16,136,act,"留着配对","dark")
        mainAction("sellResult",163,211,act,"卖出  ¥"..money(w.value),"lacquer")
    end
    text(195,app.h-42,"转一转核桃，看看背面和底座",14,soft)
end
local function goods(app,base,r,cy,topY,act)
    local shop=app.page=="shop"
    local s=app.s
    local list=shop and s.shop or s.bag
    local w=list[app.index]
    local y=topY+14
    local d=(act-y)/5
    if not w then
        heading(shop and "今天卖空了" or "匣里还没有核桃",y)
        tagLine(shop and "再开一颗，摊主就会换货" or "剥完选「留着配对」，就能在这里找对",y+d*1.7,white)
        tagLine("离场时，匣里的核桃会一起折现",y+d*3.1)
        mainAction("market",16,358,act,"回青皮摊","jade")
        return
    end
    local match,matchedIndex=app:partner()
    local pair,reason=D.pair(match,w,s.perks)
    local a,b=w.a or match or w,w.b or (match and w)
    if #list>1 then
        P.arrow("prev",27,cy-62,"prev")
        P.arrow("next",363,cy-62,"next")
    end
    P.hit("fruit",51,114,288,base-91)
    if b then
        text(102,base+14,"甲  "..D.varieties[a.type].short,16,white,nil,"bold",152,255,true)
        text(287,base+14,"乙  "..D.varieties[b.type].short,16,white,nil,"bold",152,255,true)
    else
        text(195,base+15,flags(s,w),16,white,nil,"bold",300,255,true)
    end
    if w.b then
        heading(w.grade,y)
        text(195,y+d*1.18,"成对值 "..money(w.value).."   涨了 "..money(w.gain),19,gold,nil,"bold",350)
        pairFacts(a,b,y+d*2.21,y+d*4.08)
        mainAction("patina",16,132,act,app.patina and "看白茬" or "看包浆","dark")
        mainAction("sellBag",159,215,act,"卖一对  "..money(w.value),"lacquer")
    elseif match then
        heading(pair and pair.grade or reason,y)
        local line=pair and ("合价 "..money(pair.value).."    多卖 "..money(pair.gain)) or ("甲 "..flags(s,a).."     乙 "..flags(s,b))
        text(195,y+d*1.07,line,17,pair and gold or red,nil,"bold",351)
        pairFacts(a,b,y+d*1.86,y+d*3.41)
        if shop then
            tagLine("买乙 "..money(w.cost).."   单卖 "..money(w.value).."   "..(pair and "净增 "..signed(pair.value-match.value-w.cost) or "对不上"),y+d*4.27,soft)
        else tagLine("单卖甲 "..money(match.value).."     单卖乙 "..money(w.value),y+d*4.25) end
        local canSwap=false
        for i,v in ipairs(s.bag) do
            if not v.b and i~=matchedIndex and (shop and not v.retail or not shop and i~=app.index) then canSwap=true break end
        end
        if canSwap then mainAction("other",16,124,act,"换一颗甲","dark")
        elseif #list>1 then mainAction("next",16,124,act,shop and "换件成品" or "换一颗乙","dark")
        else mainAction(shop and "bag" or "shop",16,124,act,shop and "看核桃匣" or "逛成品摊","dark") end
        if pair then
            mainAction(shop and "buyPair" or "combine",151,223,act,shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买下配对 "..money(w.cost)) or "合成一对","lacquer",not shop or w.cost<=s.cash)
        else
            mainAction(shop and "order" or "sellBag",151,223,act,shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买单只 "..money(w.cost)) or ("卖掉乙 "..money(w.value)),"jade",not shop or w.cost<=s.cash)
        end
    else
        heading(D.title(w),y)
        text(195,y+d*1.06,(shop and "开价  "..money(w.cost).."     " or "").."单只值  "..money(w.value),20,gold,nil,"bold",350)
        facts(w,y+d*2.1)
        tagLine(D.grade(w).."   ·   "..D.reason(w),y+d*3.02,white)
        tagLine(shop and "有自己开的单只，才能试配成品" or D.validForPair(w) and "两颗同品种、近尺寸的核桃才有机会" or "有硬伤，单只折现更合适",y+d*4)
        mainAction(shop and "bag" or "shop",16,121,act,shop and "看核桃匣" or "逛成品摊","dark")
        mainAction(shop and "order" or "sellBag",148,226,act,shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买单只 "..money(w.cost)) or ("卖出  "..money(w.value)),shop and "jade" or "lacquer",not shop or s.cash>=w.cost)
    end
    if not w.b and not shop and match then
        button("justOne",139,base+32,112,30,"只看乙","ink",nil,nil,13)
    end
end
local function endPage(app)
    local s,h=app.s,app.h
    local y=h*.55
    P.fade(0,0,390,160,0x22180E,233,16)
    text(195,86,s.record and "创下新高" or s.final>=1000 and "满载而归" or "下回再战",41,gold,nil,"brush",340,255,true)
    text(195,y+6,"本局离场身家",18,white,nil,"serif")
    text(195,y+54,"¥ "..money(s.final),40,gold,nil,"bold",350,255,true)
    tagLine("本金 1,000    本局盈亏 "..signed(s.final-1000),y+95,s.final>=1000 and jade or red)
    P.rule(y+121)
    tagLine("开窗 "..s.opened.." 颗     全剥 "..s.full.." 颗     配成 "..s.pairs.." 对",y+146,white)
    tagLine(s.high>0 and ("最赚一手   "..s.highName.."  +"..money(s.high)) or "见好就收，留得本钱再来",y+175)
    text(195,h-111,"本机最高 "..money(app.store.data.best).."   ·   "..app.rank.status,13,soft,nil,nil,350)
    mainAction("rank",16,120,h-84,"身家榜","ink")
    mainAction("again",147,227,h-84,"再闯一局","lacquer")
end
function U.draw(vg,app)
    P.begin(vg,app)
    local h,s=app.h,app.s
    local base,r,cy=Stage.layout(h)
    local act=h-145
    local y=h*.546
    P.fade(0,h*.517,390,h*.263,0x140D08,0,143)
    P.fill(0,h*.78,390,h*.22,0x140D08,143)
    if s.stage=="end" then endPage(app)
    else
        top(app)
        if s.stage=="perk" then
            -- The perk panel owns the screen until one choice is made.
        elseif s.stage=="market" then
            local list=app.page=="shop" and s.shop or s.bag
            local label=app.page=="market" and (s.opened==12 and "市集打烊" or s.event==1 and "青皮摊" or D.events[s.event].name)
                or (app.page=="shop" and "成品摊" or "核桃匣")
            local y0=math.max(108,(cy-r+65)*.5)
            text(195,y0,label,32,white,nil,"brush",232,255,true)
            if app.page~="market" and #list>1 then
                text(195,y0+26,app.index.."  /  "..#list,14,gold,nil,"bold",95,255,true)
            end
            if app.page=="market" then tabMarket(app,base,r,cy,y,act)
            else goods(app,base,r,cy,y,act) end
            dock(app)
        else
            inspect(app,base,r,cy,y,h-111)
        end
    end
    P.fx(app,cy,r)
    if app.modal or s.stage=="perk" then
        P.count=0
        Modals.draw(app)
    end
    if app.toast and app.toastTime>0 then
        local ty=(app.modal or s.stage=="perk") and h*.16 or h*.54
        P.plaque(31,ty-20,328,40,"ink")
        text(195,ty,app.toast,15,white,nil,"bold",307)
    end
    P.endFrame()
end
-- Keep the central tray at a phone aspect ratio on wide screens. Continue the wood into the margins.
local Surround=UI.Widget:Extend("StallSurround")
function Surround:Render(vg)
    local a=self.owner
    local x0,x1=a.ox,a.ox+390
    local w,h=a.w/a.scale,a.height/a.scale
    if math.max(x0,w-x1)<1 then return end
    if not self.bg or self.bg<=0 then self.bg=nvgCreateImage(vg,"Textures/Market.png",0) end
    for side=1,2 do
        local x,b=side==1 and 0 or x1,side==1 and x0 or w-x1
        if b>0 then
            nvgBeginPath(vg) nvgRect(vg,x,0,b,h)
            if self.bg and self.bg>0 then
                local width=math.max(b*2,h*.7)
                nvgFillPaint(vg,nvgImagePattern(vg,side==1 and 0 or w-width,0,width,h*1.23,0,self.bg,1))
            else nvgFillColor(vg,P.color(0x342315)) end
            nvgFill(vg)
            nvgBeginPath(vg) nvgRect(vg,x,0,b,h)
            nvgFillColor(vg,P.color(0x100C09,177)) nvgFill(vg)
            local edge=side==1 and x0-3 or x1+2
            nvgBeginPath(vg) nvgRect(vg,edge,0,1,h)
            nvgFillColor(vg,P.color(0xAB8657,190)) nvgFill(vg)
        end
    end
end
local Surface=UI.Widget:Extend("WalnutSurface")
function Surface:Init(props)
    self.app=props.app
    props.app=nil
    for _,v in ipairs({"Down","Up","Move","Cancel"}) do
        props["onPointer"..v]=function(e,widget)
            local x,y=widget:GetAbsoluteRect()
            widget.app:pointer(v,e.x-x,e.y-y,e.pointerId or 0)
        end
    end
    UI.Widget.Init(self,props)
end
function Surface:Render(vg)
    local x,y=self:GetAbsoluteRect()
    nvgSave(vg)
    nvgTranslate(vg,x,y)
    U.draw(vg,self.app)
    nvgRestore(vg)
end
function U.create(app)
    local surface=Surface:new{app=app,position="absolute",left=app.ox,top=app.oy,width=390,height=app.h,pointerEvents="auto"}
    local surround=Surround:new{position="absolute",left=0,top=0,width="100%",height="100%",pointerEvents="none"}
    surround.owner=app
    app.surround=surround
    local root=UI.Panel{width="100%",height="100%",pointerEvents="box-none",children={surround,surface}}
    return root,surface
end
return U