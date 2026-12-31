local UI=require("urhox-libs/UI")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local Compare=require("Walnut/Compare")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local Notes=require("Walnut/UpdateNotes")
local Modals=require("Walnut/Modals")
local U={}
local Arena=require("Walnut/ArenaView")
local Guide=require("Walnut/Guide")
local drawBench=require("Walnut/CareView")
local Care=require("Walnut/Care")
local drawGuide=require("Walnut/GuideView")
local text,button,money,signed=P.text,P.button,P.money,P.signed
local white,gold,soft,jade,red=P.white,P.gold,P.soft,P.jade,P.red
local min,max,abs,sin=math.min,math.max,math.abs,math.sin
local Store=require("Walnut/Store")
local Ads=require("Walnut/Ads")
local businessNav={{"market","市集"},{"bag","仓库"},{"guide","图鉴"},{"arena","竞技场"},{"rank","盈利榜"}}
local function dock(app)
    local y=app.h-73
    P.fade(0,y-8,390,81,0x0F0C09,34,247)
    P.line(14,y,376,y,0xCCA772,1,116)
    local business=app.s.business
    local inventory=app.store.data.business
    local count=#inventory.bag+#inventory.sealed
    for i,v in ipairs(businessNav) do
        local x=39+78*(i-1)
        local inCat=(app.modal=="catalog")
        local active=(not business and v[1]=="arena") or business and (
            (v[1]=="bag" and (inCat or app.page=="bag")) or
            (not inCat and (v[1]==app.page or v[1]=="market" and app.page=="shop"))
        )
        local col=active and gold or 0xDBC8AC
        if active then
            P.glow(x,y+29,45,0xF7AD40,52)
            P.line(x-23,y,x+23,y,gold,2,235)
        end
        P.icon(v[1],x,y+23,col)
        text(x,y+49,v[2],13,col,nil,active and "bold" or "sans")
        local action=v[1]
        if not business then
            if action=="market" then action="toBusiness"
            elseif action=="bag" then action="toWarehouse"
            elseif action=="arena" then action=app.s.stage=="end" and "again" or "arenaHub" end
        end
        P.hit("nav"..i,x-37,y+1,74,64,action)
        if v[1]=="bag" and count>0 then
            P.circle(x+15,y+14,9,0xAD3220) text(x+15,y+14,(count>99 and "99+" or count),11,white,nil,"bold",17)
        elseif v[1]=="arena" and business and app.store.data.started then P.circle(x+14,y+12,4,0xFF5841) end
    end
end
local function top(app)
    local s=app.s
    P.fade(0,0,390,124,0x160F09,207,0)
    local roll=app.cashRoll
    local pulse=roll and sin(min(1,roll.t/roll.dur)*math.pi) or 0
    local shown=math.floor((app.cashDisplay or s.cash)+.5)
    local coinCol=pulse>0 and (roll.dir>0 and 0xFFF4B0 or 0xFF8B7B) or gold
    if pulse>0 then
        P.glow(30,32,20+10*pulse,roll.dir>0 and 0xFFE578 or 0xFF6B5B,math.floor(110*pulse))
    end
    P.coin(30,32,13+1.8*pulse)
    text(51,30,money(shown),math.floor(29+3.5*pulse+.5),coinCol,"l","bold",120,255,true)
    local count=s.opened
    local opening=s.stage=="knife" or s.stage=="window" or s.stage=="clean"
    if s.stage=="market" then
        if app.page=="market" or app.page=="shop" then
            button("greens",14,52,80,37,"青皮摊",app.page=="market" and "jade" or "dark","market",nil,15)
            button("shop",98,52,80,37,"成品摊",app.page=="shop" and "gold" or "dark","shop",nil,15)
        elseif s.business then
            button("backCatalog",14,51,92,37,"‹ 回仓库","dark","catalog",nil,15)
        else
            text(17,69,"本局藏品",22,gold,"l","brush",151,255,true)
        end
        local owned=s.business and app.page=="bag" and s.bag[app.index]
        if app.booth then
            text(313,29,"成品街",24,gold,nil,"brush",124,255,true)
            text(213,70,G.STANDS.." 摊",15,gold,nil,"bold",60,255,true)
        elseif owned and owned.retail and app.streetPageNumber and app.single then
            button("backStreet",181,51,91,37,"继续逛摊","jade","shop",nil,15)
        elseif s.business and app.spec.pair and not app.overlay then
            button("bareHold",181,51,91,37,app.rawHold and "松开还原" or "按住看白茬",app.rawHold and "gold" or "dark",nil,nil,14)
        else
            text(220,69,owned and Care.label(owned) or s.business and "经营中" or "竞技余"..math.max(0,G.limit(s)-s.opened).."颗",14,s.business and jade or gold,nil,"bold",98,255,true)
        end
    end
    P.circle(186,30,12,0x231508,148)
    P.circle(186,30,11,gold,185,1)
    text(186,29,"?",16,gold,nil,"bold")
    P.hit("help",166,9,40,42)
    if s.stage=="market" then
        P.circle(232,30,16,0x231508,186)
        P.icon("settings",232,30,gold)
        P.hit("settings",211,9,42,41)
        if Notes.HasUnread(app.store.data.prefs) then P.circle(245,18,4,0xFB4D39) end
        if app.booth then
            button("adStreet",249,51,128,38,Ads.label("看广告全街换货"),Ads.busy() and "dull" or "jade",nil,nil,15)
        elseif s.business then
            local count=Store.cardCount(app.store.data)
            button("cards",277,50,99,38,"配对卡  "..count,count>0 and "gold" or "ink",nil,nil,15)
        else button("exit",284,50,90,38,"结账离场","ink",nil,nil,15) end
    elseif s.stage~="end" then
        text(370,67,(s.business and "经营" or "竞技").." · 第 "..count.." 颗",15,gold,"r","bold",133,255,true)
    end
    if #s.bag>0 and not opening and not app.spec.pair and app.page=="market" then
        text(371,106,(s.business and "库存值 " or "本局藏品 ")..money(G.total(s)-s.cash),13,white,"r",nil,177,255,true)
    end
end
local function marker(x,y,price,idx,chosen)
    local w=chosen and 94 or 75
    P.plaque(x-w/2,y-15,w,30,chosen and "gold" or "ink",6)
    text(x,y-1,"¥ "..money(price),chosen and 18 or 15,chosen and 0x53260E or gold,nil,"bold",w-11)
    P.hit("choice"..idx,x-w*.5-2,y-22,w+4,44,"choice",idx)
end
local function pairFacts(a,b,top,bot)
    local step=(bot-top)/3
    local keys={"edge","belly","height","weight"}
    for j,label in ipairs({"边宽","肚宽","高度","重量"}) do
        local x=83+(j-1)*78
        local key=keys[j]
        local diff=abs(a[key]-b[key])
        local col=diff<.05 and jade or diff>(j==4 and 1.2 or .61) and red or gold
        text(x,top,label,13,soft)
        text(x,top+step,string.format("%.1f",a[key]),14,white,nil,"bold")
        text(x,top+2*step,string.format("%.1f",b[key]),14,white,nil,"bold")
        text(x,bot,diff<.05 and "相同" or string.format("%.1f",diff)..(j==4 and "g" or "mm"),13,col,nil,"bold")
    end
    text(30,top+step,"甲",14,jade,nil,"bold")
    text(30,top+2*step,"乙",14,gold,nil,"bold")
    text(30,bot,"差",14,soft,nil,"bold")
end
local function drawMatchHalo(app,a,b,pair,pct,isExisting,pairSwap,base)
    local tr=app.trial
    local shownPct=pct or 0
    local pulse=0
    if tr and tr.at then
        local dt=app.clock-tr.at
        if dt>=0 and dt<.30 then
            local q=1-(1-dt/.30)^3
            shownPct=(tr.prevPct or 0)+(shownPct-(tr.prevPct or 0))*q
            pulse=1-dt/.30
        elseif dt>=.30 and dt<.75 then
            pulse=(1-(dt-.30)/.45)*.35
        end
    end
    local valid=(pair~=nil or isExisting)
    local high=valid and shownPct>=95.5
    local mid=valid and shownPct>=88.0
    local accent=not valid and red or high and gold or mid and jade or 0xE6C896
    local bgCol=not valid and 0x3D1614 or high and 0x5C3409 or mid and 0x103F33 or 0x261B12
    local cy=app.overlay and 180 or 184
    -- Energy resonance bridge linking left and right walnuts when not in overlay mode.
    if not app.overlay and valid then
        local bridgeAlpha=math.floor((high and 185 or 115)+pulse*70)
        P.line(108,cy+16,142,cy+2,accent,high and 2.0 or 1.3,bridgeAlpha)
        P.line(282,cy+16,248,cy+2,accent,high and 2.0 or 1.3,bridgeAlpha)
    end
    if pulse>0 and valid then
        P.glow(195,cy,44+pulse*26,accent,math.floor((high and 125 or 80)*pulse))
    end
    -- Central match-rate emblem.
    local bw,bh=116,46
    local bx,by=195-bw*.5,cy-bh*.5
    P.fill(bx,by,bw,bh,bgCol,238,10)
    P.polygon({bx+8,by,bx+bw-8,by,bx+bw,by+8,bx+bw,by+bh-8,bx+bw-8,by+bh,bx+8,by+bh,bx,by+bh-8,bx,by+8},accent,245,high and 2.0 or 1.3)
    local pctText=shownPct>0 and string.format("%.1f%%",shownPct) or "--"
    text(195,by+18,pctText,25,not valid and red or high and 0xFFF2B8 or white,nil,"bold",108,255,true)
    if not isExisting then
        local maxW=max(a.weight or 0,b.weight or 0)
        local maxDw=min(1.51,max(.85,maxW*.12+.01))
        local title=(pair and pair.grade)
            or (a.type~=b.type and "品种不同")
            or ((a.ribs~=b.ribs or (a.shortRib or false)~=(b.shortRib or false)) and "棱数不同")
            or ((a.pattern or 1)~=(b.pattern or 1) and "筋纹不同")
            or (abs((a.weight or 0)-(b.weight or 0))>maxDw and "分量失衡")
            or "尺寸差太大"
        local multTxt=pair and pair.mult and (" · ×"..string.format("%.2f",pair.mult)) or ""
        text(195,by+36,title..multTxt,11,accent,nil,"bold",110)
    else
        local title=(pair and pair.grade) or ""
        local multTxt=pair and pair.mult and (" · ×"..string.format("%.2f",pair.mult)) or ""
        text(195,by+36,title..multTxt,11,accent,nil,"bold",110)
    end

    -- Emotional comparison banner right below the emblem during active trial / swap.
    if not isExisting then
        local msg,pillBg,pillCol=nil,0x201710,soft
        if pairSwap then
            local delta=math.floor(((pct or 0)-pairSwap.oldPct)*10+.5)/10
            if pair and delta>0 then
                local gainDelta=pair.value-pairSwap.oldValue
                msg=string.format("破纪录！比原配高 +%.1f%%（%s%s）",delta,gainDelta>=0 and "+" or "",money(gainDelta))
                pillBg,pillCol=0x7A360D,0xFFF0B5
            elseif pair then
                msg=string.format("原配 %.1f%%  ·  这颗 %s%.1f%%",pairSwap.oldPct,delta>=0 and "+" or "",delta)
                pillBg,pillCol=0x261B12,soft
            else
                local badMsg=(a.pattern or 1)~=(b.pattern or 1) and "筋纹不同无法配对，换一颗再试" or "尺寸或分量不合，换一颗再试"
                msg=badMsg
                pillBg,pillCol=0x3B1715,red
            end
        elseif tr then
            local triedN=0
            for _ in pairs(tr.tried) do triedN=triedN+1 end
            if tr.isNewBest and triedN>=2 and tr.lastPct then
                local diff=math.floor((tr.curPct-tr.lastPct)*10+.5)/10
                msg=string.format("★ 新高突破！比上一对 %s%.1f%%",diff>=0 and "+" or "",diff)
                pillBg,pillCol=0x7A3E0A,0xFFF1B8
            elseif pair and triedN>=2 and tr.bestFruit==tr.curFruit then
                msg=string.format("★ 本轮最高契合 %.1f%% · 建议拍板！",tr.bestPct)
                pillBg,pillCol=0x134B3C,0xC6FFE8
            elseif triedN>=2 and tr.bestPct>(pct or 0)+.05 then
                msg=string.format("▼ 低于本轮最高 %.1f%%（可点 ★ 切回）",tr.bestPct)
                pillBg,pillCol=0x2D1A12,0xF2B89B
            elseif pair and (pct or 0)>=95.5 then
                msg="极品契合！也可点下方伴侣槽再比一比"
                pillBg,pillCol=0x5C3409,0xFFEBA8
            end
        end
        if msg then
            local py=by+bh+4
            P.fill(62,py,266,20,pillBg,236,10)
            text(195,py+10,msg,11.5,pillCol,nil,"bold",256)
        end
    end
end
local function compareView(app,a,b,base,list,pair,pct,isExisting,pairSwap)
    local face=app.face
    local bottom=base-12
    local scale=Compare.scale(a,b,base,app.overlay)
    local ax,bx=103,287
    local showGuide=not app.spin and (not app.fx or app.fx.t>1)
    if app.overlay then
        local left=Compare.outline(a,face,scale,195,bottom)
        local right=Compare.outline(b,face,scale,195,bottom)
        P.fill(50,159,290,bottom-149,0x0E1815,205,10)
        for k=-2,2 do
            P.line(195+k*10*scale,164,195+k*10*scale,bottom,soft,1,33)
        end
        for k=0,5 do
            local line=bottom-k*10*scale
            if line>161 then P.line(54,line,336,line,soft,1,52) end
        end
        P.polygon(left,jade,44)
        P.polygon(right,gold,29)
        P.polygon(left,jade,248,3.5)
        P.polygon(right,gold,255,1.6)
        text(80,184,"甲",22,jade,nil,"serif")
        text(310,184,"乙",22,gold,nil,"serif")
        text(76,bottom-11,"10 mm",11,soft,nil,nil,48)
    else
        P.hit("fruit",4,158,382,base-154)
        if showGuide then
            P.line(15,bottom,375,bottom,white,1,118)
            for i,w in ipairs({a,b}) do
                local x=i==1 and ax or bx
                local width,height=Compare.dims(w,face)
                local span=width*scale*.5
                local ty=bottom-height*scale
                local col=i==1 and jade or gold
                P.line(x-span,ty,x+span,ty,col,1,167)
                for _,k in ipairs({-1,1}) do
                    P.line(x+k*span,ty-2,x+k*span,ty+9,col,1.4,200)
                    P.line(x+k*span,bottom-8,x+k*span,bottom+2,col,1.4,200)
                end
            end
        end
    end
    for i,label in ipairs({"正面","侧面","看尖","看底",app.overlay and "并排" or "叠比"}) do
        button("angle"..i,12+(i-1)*74,104,70,37,label,
            i==5 and "gold" or i==face and not app.spin and "jade" or "ink","face",i,15)
    end
    local nav=app:bagNavInfo()
    if nav.canStep then
        P.arrow("prev",23,166,"prev")
        P.arrow("next",367,166,"next")
    end
    drawMatchHalo(app,a,b,pair,pct,isExisting,pairSwap,base)
    local leftLabel=pairSwap and (pairSwap.keepSide==1 and "留甲 " or "留乙 ") or "甲 "
    local rightLabel=pairSwap and "新伴 " or "乙 "
    if (a.repair or 1)>1 then leftLabel=leftLabel..require("Walnut/Shape").options(a.type,18)[a.repair].name.." " end
    if (b.repair or 1)>1 then rightLabel=rightLabel..require("Walnut/Shape").options(b.type,18)[b.repair].name.." " end
    text(ax,base+8,leftLabel..D.varieties[a.type].short.." · ¥"..money(a.value),14,jade,nil,"bold",174,255,true)
    text(bx,base+8,rightLabel..D.varieties[b.type].short.." · ¥"..money(b.value),14,gold,nil,"bold",174,255,true)
end
local function tagLine(str,y,col)
    text(195,y,str,15,col or soft,nil,"sans",350,255,true)
end
local function flags(s,w)
    local t=require("Walnut/Shape").traits(w)
    return t[1].name.."  ·  "..t[10].name.."  ·  "..t[3].name.."  ·  "..t[4].name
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
        mainAction("bag",16,132,act,"看本局藏品","ink")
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
    local y=topY+14
    text(195,y,v.name,33,white,nil,"brush",310,255,true)
    local d=(act-y)/5
    local tree=w.tree and (" · "..require("Walnut/Shape").options(w.type,12)[w.tree].name) or ""
    text(195,y+d*.98,string.format("%s%s  ·  %s  ·  %.1f mm  %d g",v.origin,tree,D.dealers[w.dealer or 2],w.outer,w.grams),15,gold,nil,"bold",354,255,true)
    P.rule(y+d*1.46,300)
    P.huskTagCloud(D.huskTags(w),y+d*2.68,364,false)
    local free=not G.canBuy(s) and s.cash>=60
    if free then tagLine("余额不够买这一组，可免费换一批看看",y+d*4,gold)
    elseif not G.canBuy(s) and #s.sealed>0 then tagLine("仓库里还有未开的青皮",y+d*4,jade)
    elseif s.business and not G.canBuy(s) and #s.bag==0 then
        tagLine("金币不够了，领取周转金继续经营",y+d*4,gold)
    elseif not G.canBuy(s) then
        tagLine(#s.bag>0 and "现钱不够，卖出核桃可回款" or "现钱不够再买一颗，结账后再来",y+d*4,red)
    elseif w.cost>s.cash then tagLine("现钱不够，换一颗看看",y+d*4,red)
    else
        local event=w.stallEvent or s.event
        local ev=D.events[event]
        tagLine(event==1 and (s.opened==0 and "点左右换果，拖动细看青皮" or "点两旁换果，拖动转看背面") or ev.desc,y+d*4,jade)
    end
    local reroll=s.business or (not s.rerolled and s.cash>=85)
    local rerollText=s.business and "换一批" or (s.rerolled and "已换过" or "换组 25")
    mainAction("shuffle",12,94,act,rerollText,"dark",reroll)
    if w.cost<=s.cash then
        mainAction("buySealed",113,110,act,"买下入库","jade")
        mainAction("buy",230,148,act,"买下即开","lacquer")
    elseif free then button("newBasket",115,act,260,56,"换一组青皮","jade","shuffle")
    elseif #s.bag>0 or #s.sealed>0 then mainAction("bag",115,263,act,"去仓库","jade")
    elseif s.business and not G.canBuy(s) then mainAction("rescue",139,235,act,"领取周转金","jade")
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
        text(27,96,rub and "还没露核，按住继续擦" or "按住果面，想擦哪就擦哪",14,white,"l",nil,193)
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
        elseif i==2 then text(26,119,rub and rub.cleanArea==0 and "继续擦报价即变，刷净更准" or "换个位置再擦，报价还会变",12,soft,"l") end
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
        local radius=r*app.spec.zoom*(b.wash and .195 or app.radius)
        P.circle(b.x,b.y,radius,0x20140B,172,3.6)
        P.circle(b.x,b.y,radius,0xFFF0AF,250,1.6)
        if b.wash then P.scrub(b.x,b.y,app.clock) end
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
        text(195,y,D.dealers[w.dealer or 2].."出价",22,white,nil,"bold",340,255,true)
        text(195,y+d*1.12,"¥ "..money(quote),33,gold,nil,"bold",340,255,true)
    else
        heading("擦青皮",y+3)
        tagLine(D.title(w).."   ·   "..w.skin,y+d*1.14,white)
    end
    local hint=open and "继续擦会实时估价，拖空白处换一面" or "细擦看局部，宽擦看整片纹路"
    if open and rub and rub.seen.half then hint="第三道棱断在半腰，算不上整三棱"
    elseif open and rub and rub.seen.bad then hint="已见硬伤，摊主压低了报价"
    elseif open and D.tipRibs(w)>2 and (not rub or rub.seen.tip) then hint="沿棱往下擦，看它能不能通到底"
    elseif open and rub and rub.clean and rub.cleanArea<.0001 and rub.area>=.25 then hint="大致已估出，换刷子可刷净看清细纹" end
    if app.inspectOnly then hint="拖动果面转看，选工具继续" end
    if app.cleaning and not app.inspectOnly then hint=open and "刷净纹沟残肉，看清品相并定准终价" or "先用细擦或宽擦开一扇窗" end
    tagLine(hint,y+d*2.16,soft)
    local ty=y+d*3.35-20
    for i,key in ipairs({"fine","wide","brush"}) do
        local chosen=app.inspectOnly and i==4 or not app.inspectOnly and
            (app.cleaning and i==3 or not app.cleaning and (app.radius<.2 and i==1 or app.radius>=.2 and i==2))
        button(key,16+(i-1)*122,ty,114,42,({"细擦","宽擦","刷子"})[i],i==3 and not open and "dull" or chosen and "jade" or "dark")
    end
    if open then mainAction("takeBid",16,166,act,quote==0 and "丢弃废果 ¥0" or ("转手 "..money(quote)),quote==0 and "dark" or "jade")
    else mainAction("cut",16,166,act,"一刀开尖","ink") end
    mainAction("strip",193,181,act,"直接全剥","lacquer")
    if G.canStash(app.s) then button("stash",93,app.h-49,204,37,"先不开，原封入库","ink",nil,nil,15)
    elseif app.s.business then text(195,app.h-35,"拖空白处转动，来回刷才能看清沟纹",13,soft,nil,nil,350) end
end
local function inspect(app,base,r,cy,topY,act)
    local s=app.s
    local w=s.current
    local y=topY+18
    local d=(act-y)/5
    -- The controller treats every non-control area as a turn surface.
    if app.fx and (app.fx.kind=="peel" or app.fx.kind=="cut" and app.fx.t<.56) then
        heading(app.fx.kind=="peel" and "正在揭皮" or "揭开尖皮",y)
        tagLine(D.title(w).."   ·   买入 "..money(w.cost),y+60,gold)
        return
    end
    if s.stage=="clean" then
        local sweeping=app.fx and app.fx.kind=="sweep"
        local p=sweeping and app.fx.t or min(1,w.rub.effort or w.rub.cleanArea)
        heading(sweeping and "刷去残肉" or "刷净看品相",y+3)
        tagLine("来回多刷几遍，拖动空白处翻面",y+d*1.28,white)
        P.fill(54,y+d*2.30,282,8,0x2B2015,230,4)
        P.fill(54,y+d*2.30,max(1,p*282),8,jade,240,4)
        tagLine(sweeping and "正在清理剩余果肉" or string.format("已刷 %.1f%%   ·   可随时一键擦洗",p*100),y+d*3.32,gold)
        if sweeping then
            P.scrub(195+sin(p*32)*62,cy+120*(p-.5),app.clock)
        elseif app.brush and app.brush.wash then
            P.scrub(app.brush.x,app.brush.y,app.clock)
        else P.scrub(263,cy+11+sin(app.clock*5)*4,app.clock) end
        mainAction("sweep",16,358,act,sweeping and "正在刷净" or "一键擦洗","jade",not sweeping)
        if s.business then text(195,app.h-35,"刷洗只去残肉，不改变核桃本身的品相",13,soft) end
        return
    end
    if s.stage=="knife" or s.stage=="window" then
        workbench(app,w,r,cy,y,act)
        return
    else
        local payAmt,payTag,isRefund=D.payout(w)
        local gain=payAmt-w.cost
        local rich=false
        local title
        if isRefund then
            title=payTag
        elseif payAmt==0 then
            title="彻底切废"
        elseif w.cost<=0 then
            if payAmt>=500 then title="一刀暴涨" rich=true
            elseif payAmt>=120 then title="切涨了" rich=true
            else title="免费开果" end
        else
            local ratio=payAmt/w.cost
            if ratio>=2.5 and gain>=120 then title="一刀暴涨" rich=true
            elseif ratio>1.15 and gain>=15 then title="切涨了" rich=true
            elseif ratio>=.90 then title="平出回本"
            elseif ratio>.45 then title="小亏一点"
            else title="血亏切垮" end
        end
        P.plaque(92,base+5,206,35,"ink",6)
        text(195,base+22,D.title(w).."  ·  "..D.grade(w),16,gold,nil,"serif",188)
        local amount=app.fx and app.fx.kind~="cash" and app.fx.t or 2
        local val=math.floor(gain*(1-(1-min(1,amount/.58))^3)+.5)
        local titleCol=(rich or isRefund) and gold or (payAmt==0 and red or white)
        text(195,y,title,34,titleCol,nil,"brush",330,255,true)
        if rich then P.number(195,y+d*1.24,val,43,300)
        elseif payAmt==0 then text(195,y+d*1.23,w.cost>0 and signed(val) or "¥ 0",33,red,nil,"bold")
        elseif val>=0 then text(195,y+d*1.23,signed(val),33,isRefund and jade or white,nil,"bold")
        else text(195,y+d*1.23,signed(val),33,isRefund and jade or red,nil,"bold") end
        local valLine=isRefund
            and ("实值 "..money(w.value).."   ·   触发"..payTag.."退 "..money(payAmt))
            or (payAmt==0 and ("买入 "..money(w.cost).."     残值 ¥0（无人收货）") or ("买入 "..money(w.cost).."     现在值 "..money(w.value)))
        if payTag and not isRefund then valLine="买入 "..money(w.cost).."  ·  白茬 "..money(w.value).."  ·  藏家收购 ×2" end
        tagLine(valLine,y+d*2.18,isRefund and jade or (payAmt==0 and red or white))
        facts(w,y+d*3)
        tagLine(w.tree and w.ripe==0 and w.defect==0 and D.quality(w) or D.reason(w),y+d*4,(rich or isRefund) and jade or red)
        mainAction("keep",16,136,act,s.business and "存入仓库" or "留着配对","dark")
        mainAction("sellResult",163,211,act,isRefund and ("领退赔  ¥"..money(payAmt)) or (payAmt==0 and "丢弃废果 ¥0" or ((payTag and "藏家收购  " or "卖出  ¥")..money(payAmt))),payAmt==0 and "dark" or "lacquer")
    end
    if s.business then button("guide",74,app.h-48,242,36,"自由试搭  ·  对照核桃图鉴","ink",nil,nil,15) end
end
local function soldRevealView(app,base,r,cy,topY,act)
    local rev=app.soldReveal
    local w=rev.fruit
    local sold,actual,cost=rev.sold,rev.actual,rev.cost
    local diff=sold-actual -- >0 表示卖得比实际价值高（赚了老板）；<0 表示卖早/卖飞了
    local net=sold-cost
    local y=topY+14
    local d=(act-y)/5

    P.plaque(92,base+5,206,35,"ink",6)
    text(195,base+22,D.title(w).."  ·  "..D.grade(w),16,gold,nil,"serif",188)

    local headline,headCol
    if diff>0 then
        headline=diff>=60 and "躲过一劫" or "卖在高点"
        headCol=jade
    elseif diff<0 then
        headline=(actual>=sold*1.6 or -diff>=150) and "卖飞大货" or "卖早了点"
        headCol=red
    else
        headline="估价精准"
        headCol=gold
    end
    text(195,y,headline,35,headCol,nil,"brush",320,255,true)

    -- 三栏对照牌：买入 / 转手价 / 老板全剥实际价值
    local cardY=y+d*.74
    local cardH=max(56,d*1.58)
    P.plaque(16,cardY,358,cardH,"board",8)
    local cols={
        {"买入成本","¥"..money(cost),white},
        {"转手成交","¥"..money(sold).." ("..signed(net)..")",net>=0 and jade or red},
        {"全开实值","¥"..money(actual),actual>sold and red or gold},
    }
    for i,item in ipairs(cols) do
        local cx=16+358*(i-.5)/3
        text(cx,cardY+cardH*.30,item[1],13,soft,nil,"sans",108)
        text(cx,cardY+cardH*.70,item[2],i==3 and 19 or 16,item[3],nil,"bold",112)
        if i<3 then P.line(16+358*i/3,cardY+10,16+358*i/3,cardY+cardH-10,gold,1,68) end
    end

    local verdict
    if diff>0 then
        verdict="老板剥完只值 ¥"..money(actual).."，你比实际多卖了 ¥"..money(diff)
    elseif diff<0 then
        verdict="老板全剥实值 ¥"..money(actual).."，比转手价高出 ¥"..money(-diff)
    else
        verdict="老板全剥实值 ¥"..money(actual).."，和你的转手价一分不差"
    end
    tagLine(verdict,y+d*2.72,diff>=0 and jade or red)
    facts(w,y+d*3.44)
    tagLine(D.reason(w).."  ·  拖动可细看全貌",y+d*4.14,soft)

    mainAction("closeReveal",16,358,act,rev.returnOrigin=="sealed" and "收钱回仓库" or "收钱回摊","jade")
end
local function drawCandidateStrip(app,cands,activeIdx,y,pairSwap)
    local tr=app.trial
    local n=#cands
    if n==0 then return false end
    local showN=min(n,4)
    local hasMore=n>4
    local slots=hasMore and 3 or showN
    -- Build window of candidates around activeIdx so current mate is always visible.
    local activePos=1
    for ci,c in ipairs(cands) do if c.idx==activeIdx then activePos=ci break end end
    local startPos=1
    if hasMore then
        startPos=max(1,min(activePos-1,n-slots+1))
    end
    local count=hasMore and 4 or slots
    local gap=6
    local wChip=math.floor((366-gap*(count-1))/count)
    local x0=12
    for k=1,slots do
        local ci=startPos+k-1
        local c=cands[ci]
        local x=x0+(k-1)*(wChip+gap)
        local active=(c.idx==activeIdx)
        local triedPct=tr and tr.tried[c.fruit]
        local isBest=tr and tr.bestFruit==c.fruit and triedPct~=nil and c.pair~=nil
        local bg=active and (c.pair and 0x7A470E or 0x52211C) or (isBest and 0x164A3B or 0x221811)
        local border=active and gold or (isBest and jade or 0x8F6E45)
        P.fill(x,y,wChip,34,bg,238,7)
        P.polygon({x+5,y,x+wChip-5,y,x+wChip,y+5,x+wChip,y+29,x+wChip-5,y+34,x+5,y+34,x,y+29,x,y+5},border,240,active and 1.8 or 1.0)
        local label
        if triedPct then
            label=(isBest and "★" or "")..string.format("%.1f%%",triedPct)
        else
            label=string.format("#%d 试碰",ci)
        end
        text(x+wChip*.5,y+17,label,13,active and 0xFFF3C4 or (isBest and jade or (triedPct and white or soft)),nil,"bold",wChip-8)
        P.hit("mateChip"..c.idx,x,y,wChip,34,"pickMate",c.idx)
    end
    if hasMore then
        local x=x0+slots*(wChip+gap)
        P.fill(x,y,wChip,34,0x271C13,236,7)
        P.polygon({x+5,y,x+wChip-5,y,x+wChip,y+5,x+wChip,y+29,x+wChip-5,y+34,x+5,y+34,x,y+29,x,y+5},gold,190,1.0)
        text(x+wChip*.5,y+17,"换伴("..n..")›",12.5,gold,nil,"bold",wChip-6)
        P.hit("mateMore",x,y,wChip,34,"other")
    end
    return true
end
local function street(app)
    local b=app.booth
    local grid=app:streetLayout()
    local y=app.h-140
    local pulse=.5+.5*sin(app.clock*4)
    for j,row in ipairs(b.visible) do
        local slot=grid.slots[j]
        local x,t,w,h=slot.x,slot.y,slot.size,slot.height
        -- UI is composited after 3D. Never paint shelf prices over the popup portraits.
        if not grid.top or t+h<grid.top+54 or t>grid.top+181 then
            local cx=x+w/2
            local match=row.match
            local frame=match and 0xFFDE84 or 0x996947
            P.polygon({x,t,x+w,t,x+w,t+h,x,t+h},frame,match and 255 or 190,match and 2 or 1)
            if match then
                P.fill(x+1,t+1,w-2,18,0x155441,252,3)
                P.glow(cx,t+10,38,0xFFDE84,25+35*pulse)
                text(cx,t+10,"点击查看匹配",12.5,0xFFF3BB,nil,"bold",w-4,255,true)
                P.circle(x+w-3,t+2,2+1.4*pulse,gold)
            end
            P.fill(x+1,t+h-19,w-2,18,0x1B1008,221,2)
            text(cx,t+h-10,"¥ "..money(row.w.cost),14,gold,nil,"bold",w-5)
            P.hit("good"..j,x,t,w,h,"pickGood",j)
        end
    end
    if #b.visible==0 then
        heading(b.only and "暂无可配单只" or "本批已售罄",app.h*.41)
        tagLine(b.only and "换一批货，或先把自开的单只存入仓库" or "看广告换货，或开青皮补充第一摊",app.h*.48)
    end
    button("prev",11,y,89,48,"‹ 上页",b.pages>1 and "dark" or "dull")
    button("onlyMatched",106,y,178,48,b.only and "查看全部  "..#b.all or "只看可配  "..#b.hits,b.only and "gold" or "jade",nil,nil,17)
    button("next",290,y,89,48,"下页 ›",b.pages>1 and "dark" or "dull")
    local notice=app.toastTime>0 and app.toast
    text(195,y+58,notice or (b.only and "按匹配度排序" or "全部单只").."    "..b.page.." / "..b.pages,13,notice and jade or soft,nil,"bold",360)
    dock(app)
    local row=b.detail
    if not row then return end
    P.count=0
    P.hit("dismissBackdrop",0,0,390,app.h,"dismissGood")
    local w,m=row.w,row.match
    local top=grid.top
    local function band(y0,height)
        P.fill(0,y0,390,height,0x070502,195)
    end
    -- The two images are real foreground models. Leave their viewports open.
    band(0,top)
    band(top+338,app.h-top-338)
    P.fill(0,top,25,338,0x070502,195)
    P.fill(365,top,25,338,0x070502,195)
    local panel=0x24170F
    local margin=m and 28 or 104
    P.fill(25,top,340,54,panel)
    P.fill(25,top+181,340,157,panel)
    P.fill(25,top+54,margin,127,panel)
    P.fill(365-margin,top+54,margin,127,panel)
    if m then P.fill(185,top+54,20,127,panel) end
    P.polygon({25,top,365,top,365,top+338,25,top+338},gold,230,2)
    P.hit("detailBody",25,top,340,338,"noop")
    text(191,top+27,G.standNames[row.n].." · "..D.title(w),19,gold,nil,"serif",270)
    text(343,top+25,"×",26,soft)
    P.hit("dismissGood",321,top+2,42,46)
    if m then
        text(119,top+196,"我的仓库",14,jade,nil,"bold",122)
        text(271,top+196,"摊上单只",14,gold,nil,"bold",122)
        text(195,top+227,string.format("匹配度 %.1f%%  ·  %s",m.pair.matchPct,m.pair.grade),21,jade,nil,"bold",308)
        text(195,top+257,"预计合价 "..money(G.worth(app.s,m.pair)).."   ·   单只估价 "..money(w.value),14,soft,nil,"bold",312)
    else
        text(195,top+207,D.grade(w),19,white,nil,"serif",310)
        text(195,top+237,"单只估价 "..money(w.value),17,gold)
        text(195,top+261,"仓库暂时没有合适的单只",14,soft)
    end
    local more=m and m.count>1
    button(more and "streetMate" or "returnShelf",39,top+281,113,43,more and "换个搭档" or "继续逛", "dark",more and "streetMate" or "dismissGood")
    button("order",160,top+281,191,43,w.cost<=app.s.cash and "买单只 "..money(w.cost) or "还差 "..money(w.cost-app.s.cash),w.cost<=app.s.cash and "lacquer" or "dull",nil,nil,17)
end
local function goods(app,base,r,cy,topY,act)
    local shop=app.page=="shop"
    local s=app.s
    local list=shop and s.shop or s.bag
    local w=list[app.index]
    local y=topY+14
    local d=(act-y)/5
    if not w then
        heading(shop and "今天卖空了" or s.business and "仓库里还没有核桃" or "匣里还没有核桃",y)
        tagLine(shop and "再开一颗，摊主就会换货" or (s.business and "剥完选「存入仓库」，以后随时能卖" or "剥完选「留着配对」，就能在这里找对"),y+d*1.7,white)
        tagLine(s.business and "竞技场日榜第一，可得一张配对卡" or "离场时，匣里的核桃会一起折现",y+d*3.1)
        mainAction("market",16,358,act,"回青皮摊","jade")
        return
    end
    local pairSwap=w.b and app.trial and app.trial.pairSwap or nil
    if pairSwap and (pairSwap.pairIdx~=app.index or not s.bag[pairSwap.singleIdx]) then
        app.trial=nil pairSwap=nil
    end
    local match,matchedIndex=app:partner()
    local a,b,pair,reason,pct
    if pairSwap then
        a=pairSwap.keepSide==1 and w.a or w.b
        b=s.bag[pairSwap.singleIdx]
        pair,reason,pct=D.pair(a,b,s.perks)
        if not app.trial.tried[b] then app:recordTrial(a,b,pair,pct,pairSwap) end
    elseif w.b then
        a,b=w.a,w.b
        pair=w
        pct=D.pairPct(w)
    elseif match then
        a,b=match,w
        pair,reason,pct=D.pair(match,w,s.perks)
        if not app.trial or app.trial.anchor~=w or not app.trial.tried[match] then
            app:recordTrial(w,match,pair,pct)
        end
    else
        a,b=w,nil
    end

    if b then
        local isExisting=(w.b~=nil and not pairSwap)
        compareView(app,a,b,base,list,pair,pct,isExisting,pairSwap)
        local head=base+28
        P.fade(0,base+16,390,14,0x120C06,0,227)
        P.fade(0,base+30,390,act-base-30,0x120C06,227,0)
        local cands=nil
        if pairSwap then
            cands=G.candidates(s,a,pairSwap.pairIdx,false)
        elseif not isExisting then
            cands=G.candidates(s,w,app.index,shop)
        end
        local better=isExisting and G.betterForPair(s,app.index) or nil
        local factsTop
        if cands and #cands>1 then
            drawCandidateStrip(app,cands,pairSwap and pairSwap.singleIdx or matchedIndex,head+2,pairSwap)
            factsTop=head+54
        elseif better then
            P.fill(16,head+2,358,34,0x6C320E,238,8)
            P.polygon({22,head+2,368,head+2,374,head+8,374,head+30,368,head+36,22,head+36,16,head+30,16,head+8},gold,245,1.5)
            text(195,head+19,string.format("发现更绝配！库中单只换伴可达 %.1f%%（+%.1f%%） 点此试配 ›",better.newPair.matchPct,better.deltaPct),12.5,0xFFF0B8,nil,"bold",346)
            P.hit("bannerSwap",16,head+2,358,34,"enterSwap")
            factsTop=head+54
        else
            tagLine(w.card and "配对卡天造双生 · 三围纹色 100% 满配" or Compare.summary(a,b),head+14,white)
            factsTop=head+40
        end
        local lineY=act-20
        local factsBot=max(factsTop+62,lineY-26)
        pairFacts(a,b,factsTop,factsBot)
        local detail=pair or (isExisting and w)
        local infoLine
        if pairSwap then
            if pair then
                local dv=pair.value-pairSwap.oldValue
                infoLine=string.format("(¥%s+¥%s)×%.2f=¥%s（比原配 %s¥%s）",money(a.value),money(b.value),pair.mult,money(pair.value),dv>=0 and "+" or "-",money(abs(dv)))
            else
                infoLine=reason or "尺寸差距过大"
            end
        elseif isExisting then
            infoLine=string.format("(¥%s+¥%s)×%.2f = 合价 ¥%s（多赚 +%s）",money(a.value),money(b.value),w.mult or 1,money(w.value),money(w.gain))
        elseif shop then
            infoLine=pair and string.format("(¥%s+¥%s)×%.2f=¥%s · 买乙¥%s 净增 %s",money(a.value),money(b.value),pair.mult,money(pair.value),money(w.cost),signed(pair.value-a.value-w.cost))
                or ("乙开价 ¥"..money(w.cost).."  ·  单卖 ¥"..money(w.value).."  ·  "..(reason or ""))
        else
            infoLine=pair and string.format("(¥%s+¥%s)×%.2f = 合价 ¥%s（多卖 +%s）",money(a.value),money(b.value),pair.mult,money(pair.value),money(pair.gain)) or (reason or "")
        end
        text(195,lineY,infoLine,13.5,detail and gold or red,nil,"bold",370,255,true)
    else
        local nav=app:bagNavInfo()
        if nav.canStep then
            P.arrow("prev",27,cy-62,"prev")
            P.arrow("next",363,cy-62,"next")
        end
        P.hit("fruit",51,114,288,base-91)
        text(195,base+15,flags(s,w),16,white,nil,"bold",300,255,true)
    end

    if pairSwap then
        button("swapKeepSide",12,act,86,56,pairSwap.keepSide==1 and "改留乙" or "改留甲","ink",nil,nil,15)
        button("cancelSwap",105,act,72,56,"返回","dark",nil,nil,15)
        mainAction("confirmRecombine",184,194,act,pair and string.format("拍板换伴 %.1f%%",pct) or "配不上",pair and "lacquer" or "dull",pair~=nil)
    elseif w.b then
        local better=G.betterForPair(s,app.index)
        local hasSwapCands=(not w.card and not w.reserved) and (#G.candidates(s,w.a,app.index,false)>0 or #G.candidates(s,w.b,app.index,false)>0)
        if not w.card and not w.reserved then
            local sellAmt=G.worth(s,w)
            if s.business then button("care",12,act,98,56,"盘玩养护","jade",nil,nil,15)
            else button("patina",12,act,98,56,app.patina and "看白茬" or "包浆","dark",nil,nil,15) end
            if hasSwapCands then
                button("enterSwap",117,act,114,56,better and "换伴提配 ↑" or "换伴试配",better and "gold" or "ink",nil,nil,15)
            else
                button("splitPair",117,act,114,56,"拆对重配","dark",nil,nil,15)
            end
            button("sellBag",238,act,140,56,"卖一对 ¥"..money(sellAmt),"lacquer",nil,nil,15)
        else
            local sellAmt=G.worth(s,w)
            if s.business then mainAction("care",16,132,act,"盘玩养护","jade")
            else mainAction("patina",16,132,act,app.patina and "看白茬" or "包浆预览","dark") end
            mainAction("sellBag",159,215,act,"卖一对  "..money(sellAmt),"lacquer")
        end
    elseif match then
        local cands=G.candidates(s,w,app.index,shop)
        local canSwap=#cands>1
        if canSwap then mainAction("other",16,124,act,"换一颗试碰","dark")
        elseif shop and #list>1 then mainAction("next",16,124,act,"换件成品","dark")
        else mainAction(shop and "bag" or (s.business and "catalog" or "shop"),16,124,act,shop and (s.business and "看仓库" or "本局藏品") or (s.business and "回仓库" or "逛成品摊"),"dark") end
        if pair then
            mainAction(shop and "order" or "combine",151,223,act,
                shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买单只 "..money(w.cost))
                or string.format("结成一对 %.1f%%",pct),
                "lacquer",not shop or w.cost<=s.cash)
        else
            mainAction(shop and "order" or "sellBag",151,223,act,shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买单只 "..money(w.cost)) or ("卖掉乙 "..money(w.value)),"jade",not shop or w.cost<=s.cash)
        end
    else
        heading(D.title(w),y)
        text(195,y+d*1.06,(shop and "开价  "..money(w.cost).."     " or "").."单只值  "..money(w.value),20,gold,nil,"bold",350)
        facts(w,y+d*2.1)
        tagLine(w.tree and w.ripe==0 and w.defect==0 and D.quality(w) or D.grade(w).."   ·   "..D.reason(w),y+d*3.02,white)
        tagLine(shop and "有自己开的单只，才能试配成品" or D.validForPair(w) and "两颗同品种、近尺寸的核桃才有机会" or "有硬伤或未熟透，单只折现更合适",y+d*4)
        local cands=not shop and G.candidates(s,w,app.index,false) or {}
        local liveAmt=shop and w.value or G.worth(s,w)
        if not shop and s.business then
            local canMatch=app.single and #cands>0
            mainAction("care",16,canMatch and 103 or 132,act,"盘玩养护","jade",not w.reserved)
            if canMatch then mainAction("showMatch",127,83,act,"试配","gold") end
            mainAction("sellBag",canMatch and 218 or 159,canMatch and 156 or 215,act,liveAmt>0 and ("卖出  "..money(liveAmt)) or "丢弃 ¥0",liveAmt>0 and "lacquer" or "dark",not w.reserved)
            return
        elseif not shop and app.single and #cands>0 then
            mainAction("showMatch",16,121,act,"匣内试配","jade")
        else
            mainAction(shop and "bag" or "shop",16,121,act,shop and (s.business and "看仓库" or "本局藏品") or "逛成品摊","dark")
        end
        mainAction(shop and "order" or "sellBag",148,226,act,shop and (w.cost>s.cash and "还差 "..money(w.cost-s.cash) or "买单只 "..money(w.cost)) or ("卖出  "..money(w.value)),shop and "jade" or "lacquer",not shop or s.cash>=w.cost)
    end
end
local function endPage(app)
    local s,h=app.s,app.h
    local y=h*.52
    P.fade(0,y-35,390,41,0x060F20,0,224)
    P.fill(0,y+6,390,h-y-6,0x060F20,224)
    P.fade(0,0,390,160,0x22180E,233,16)
    local cap=G.baseCapital(s)
    text(195,86,s.record and "创下新高" or s.final>=cap and "满载而归" or "下回再战",41,gold,nil,"brush",340,255,true)
    text(195,y+8,"竞技场 · 离场总额",18,white,nil,"serif")
    text(195,y+54,"¥ "..money(s.final),40,gold,nil,"bold",350,255,true)
    tagLine("本金 "..money(cap).."    本局盈亏 "..signed(s.final-cap),y+95,s.final>=cap and jade or red)
    P.rule(y+121)
    tagLine("开窗 "..s.opened.." 颗     全剥 "..s.full.." 颗     配成 "..s.pairs.." 对",y+146,white)
    if h>800 then tagLine(s.high>0 and ("最赚一手   "..s.highName.."  +"..money(s.high)) or "见好就收，留得本钱再来",y+175) end
    text(195,h-166,"今日最佳 "..(app.rank:best("daily") and signed(app.rank:best("daily")) or "暂无").."   ·   "..app.rank.status,13,soft,nil,nil,350)
    mainAction("home",14,141,h-145,"回经营","ink")
    mainAction("again",165,211,h-145,"再闯一局","lacquer")
    dock(app)
end
function U.draw(vg,app)
    P.begin(vg,app)
    if app.bench then drawBench(app) dock(app) P.endFrame() return end
    if app.guide then drawGuide(app) P.endFrame() return end
    local h,s=app.h,app.s
    local base,r,cy=Stage.layout(h)
    local act=h-145
    local y=h*.546
    if app.modal=="catalog" or app.modal=="openAllConfirm" or app.modal=="openAllResult" then
        if app.modal=="catalog" then
            Modals.draw(app)
            dock(app)
        else
            Modals.drawCatalog(app)
            dock(app)
            P.count=0
            Modals.draw(app)
        end
        if app.toast and app.toastTime>0 then
            local ty=h*.16
            P.plaque(31,ty-20,328,40,"ink")
            text(195,ty,app.toast,15,white,nil,"bold",307)
        end
        P.cashFx(app)
        P.endFrame()
        return
    end
    if app.booth and app.modal~="arena" and app.modal~="rank" then
        top(app)
        street(app)
        if app.modal then P.count=0 Modals.draw(app) end
        P.cashFx(app)
        P.endFrame()
        return
    end
    P.fade(0,h*.517,390,h*.263,0x140D08,0,143)
    P.fill(0,h*.78,390,h*.22,0x140D08,143)
    if app.modal=="arena" or app.modal=="rank" then
        Modals.draw(app)

        P.endFrame()
        return
    end
    if s.stage=="end" then endPage(app)
    else
        if s.business then top(app) else Arena.header(app) end
        if app.soldReveal then
            soldRevealView(app,base,r,cy,s.business and y or y-5,act)
            dock(app)
        elseif s.stage=="market" then
            local list=app.page=="shop" and s.shop or s.bag
            local label=app.page=="market" and (G.closed(s) and "市集打烊" or (s.stock[s.selected].stallEvent or s.event)==1 and "今日新货" or D.events[s.stock[s.selected].stallEvent or s.event].name)
                or (app.page=="shop" and "成品摊" or s.business and "仓库" or "本局藏品")
            local y0=math.max(108,(cy-r+65)*.5)
            if not s.business and app.page=="market" then
                Arena.draw(app,base,act)
            else
            local nav=(app.page~="market") and app:bagNavInfo() or nil
            if app.spec.pair then
                text(195,149,(nav and nav.label) or (app.index.." / "..#list),13,gold,nil,"bold",210,255,true)
            else text(195,y0,app.page=="bag" and "藏品鉴赏" or label,32,white,nil,"brush",232,255,true) end
            if not app.spec.pair and app.page~="market" and nav and nav.label then
                text(195,y0+26,nav.label,14,gold,nil,"bold",135,255,true)
            end
            if app.page=="market" then tabMarket(app,base,r,cy,y,act)
            else goods(app,base,r,cy,y,act) end
            end
            dock(app)
        else
            inspect(app,base,r,cy,s.business and y or y-5,s.business and h-111 or act)
            if not s.business then dock(app) end
        end
    end
    P.fx(app,cy,r)
    if app.modal then
        P.count=0
        Modals.draw(app)
    end
    if app.toast and app.toastTime>0 then
        local ty=app.modal and h*.16 or h*.54
        P.plaque(31,ty-20,328,40,"ink")
        text(195,ty,app.toast,15,white,nil,"bold",307)
    end
    P.cashFx(app)
    P.endFrame()
end
-- Keep the central tray at a phone aspect ratio on wide screens. Continue the wood into the margins.
local Surround=UI.Widget:Extend("StallSurround")
function Surround:Render(vg)
    local a=self.owner
    local x0,x1=a.ox,a.ox+390
    local w,h=a.w/a.scale,a.height/a.scale
    if math.max(x0,w-x1)<1 then return end
    local place=Stage.placeKey or "market"
    self.images=self.images or {}
    if not self.images[place] then self.images[place]=nvgCreateImage(vg,Stage.places[place][1],0) end
    self.bg=self.images[place]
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
function U.syncRenameInput(app)
    local field=app and app.renameInput
    if not field then return end
    local show=(app.modal=="rename") and (not app.bench) and (not app.guide)
    local dirty=false
    if show then
        local r=Modals.RENAME_INPUT
        local left=(app.ox or 0)+r.x
        local top=(app.oy or 0)+Modals.renameBoxY(app)+r.dy
        local disabled=(app.renameBusy==true) or (app.renameUnsupported==true) or (app.store.uid=="guest")
        if field._walnutLeft~=left or field._walnutTop~=top then
            field._walnutLeft,field._walnutTop=left,top
            field:SetStyle({left=left,top=top,width=r.w,height=r.h})
            dirty=true
        end
        if field.props.disabled~=disabled then
            field:SetDisabled(disabled)
            if disabled and UI.GetFocus()==field then UI.ClearFocus() end
        end
        field.props.error=(app.renameError~=nil)
        if not field.props.visible then
            field:SetVisible(true)
            dirty=true
        end
    else
        if field.props.visible then
            if UI.GetFocus()==field then UI.ClearFocus() end
            field:SetVisible(false)
            dirty=true
        end
    end
    if dirty then UI.Layout() end
end
function U.create(app)
    local surface=Surface:new{app=app,position="absolute",left=app.ox,top=app.oy,width=390,height=app.h,pointerEvents="auto"}
    local surround=Surround:new{position="absolute",left=0,top=0,width="100%",height="100%",pointerEvents="none"}
    surround.owner=app
    app.surround=surround
    local r=Modals.RENAME_INPUT
    local renameInput=UI.TextField{
        position="absolute",
        left=(app.ox or 0)+r.x,
        top=(app.oy or 0)+Modals.renameBoxY(app)+r.dy,
        width=r.w,
        height=r.h,
        visible=false,
        placeholder="输入新昵称（1~8 字）",
        maxLength=8,
        fontSize=13,
        fontFamily="sans",
        borderRadius=8,
        paddingHorizontal=12,
        backgroundColor={26,17,11,245},
        focusedBgColor={36,24,15,255},
        disabledBgColor={34,28,23,210},
        borderColor={171,134,87,195},
        focusedBorderColor={242,206,128,255},
        errorBorderColor={235,92,74,255},
        borderWidth=1.2,
        focusedBorderWidth=1.8,
        textColor={255,245,224,255},
        placeholderColor={168,149,124,200},
        disabledTextColor={160,145,130,210},
        cursorColor={242,206,128,255},
        selectionBgColor={171,134,87,115},
        onChange=function(_,value)
            local cur=surface.app
            if cur then
                cur.renameDraft=value
                if cur.renameError then cur.renameError=nil end
            end
        end,
        onSubmit=function(_,value)
            local cur=surface.app
            if cur and cur.modal=="rename" then
                cur.renameDraft=value
                cur:act("confirmRename")
            end
        end,
    }
    app.renameInput=renameInput
    local root=UI.Panel{width="100%",height="100%",pointerEvents="box-none",children={surround,surface,renameInput}}
    return root,surface
end
return U
