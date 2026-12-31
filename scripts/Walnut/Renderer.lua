-- Shared ink, brass and lacquer primitives for the stall. All coordinates in 390-wide design units.
local UI=require("urhox-libs/UI")
local Num=require("ui/NumberFont")
local P={}
local floor,min,max,cos,sin,pi=math.floor,math.min,math.max,math.cos,math.sin,math.pi
local vg
P.ink=0x20150E
P.white=0xFFF2DA
P.gold=0xFFDB8C
P.soft=0xD8BFA0
P.jade=0x94E9C1
P.red=0xFF9874
local function c(rgb,a)
    return nvgRGBA((rgb>>16)&255,(rgb>>8)&255,rgb&255,floor(max(0,min(255,a or 255))))
end
P.color=c
function P.begin(v,a)
    vg=v
    P.app=a
    P.hits=a.hits
    P.count=0
    P.muted=false
end
function P.hit(id,x,y,w,h,action,param)
    if P.muted then return end
    P.count=P.count+1
    local b=P.hits[P.count] or {}
    b.id,b.x,b.y,b.w,b.h,b.action,b.param=id,x,y,w,h,action or id,param
    P.hits[P.count]=b
end
function P.endFrame()
    for i=#P.hits,P.count+1,-1 do P.hits[i]=nil end
end
local function paint(color,alpha)
    nvgFillColor(vg,c(color,alpha)) nvgFill(vg)
end
function P.fill(x,y,w,h,color,a,r)
    nvgBeginPath(vg)
    if r then nvgRoundedRect(vg,x,y,w,h,r) else nvgRect(vg,x,y,w,h) end
    paint(color,a)
end
function P.fade(x,y,w,h,color,a,b)
    nvgBeginPath(vg) nvgRect(vg,x,y,w,h)
    nvgFillPaint(vg,nvgLinearGradient(vg,x,y,x,y+h,c(color,a),c(color,b)))
    nvgFill(vg)
end
function P.line(x,y,X,Y,col,width,alpha)
    nvgBeginPath(vg) nvgMoveTo(vg,x,y) nvgLineTo(vg,X,Y)
    nvgStrokeWidth(vg,width or 1) nvgStrokeColor(vg,c(col,alpha)) nvgStroke(vg)
end
function P.circle(x,y,r,col,a,stroke)
    nvgBeginPath(vg) nvgCircle(vg,x,y,r)
    if stroke then nvgStrokeColor(vg,c(col,a)) nvgStrokeWidth(vg,stroke) nvgStroke(vg) else paint(col,a) end
end
function P.glow(x,y,r,col,a)
    nvgBeginPath(vg) nvgCircle(vg,x,y,r)
    nvgFillPaint(vg,nvgRadialGradient(vg,x,y,0,r,c(col,a),c(col,0))) nvgFill(vg)
end
function P.polygon(points,col,alpha,stroke,open)
    nvgBeginPath(vg)
    nvgMoveTo(vg,points[1],points[2])
    for i=3,#points,2 do nvgLineTo(vg,points[i],points[i+1]) end
    if not open then nvgClosePath(vg) end
    if stroke then nvgStrokeColor(vg,c(col,alpha)) nvgStrokeWidth(vg,stroke) nvgStroke(vg)
    else paint(col,alpha) end
end
function P.money(n)
    local sign=n<0 and "-" or ""
    local str=tostring(math.floor(math.abs(n)))
    return sign..str:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end
function P.signed(n) return (n>0 and "+" or "")..P.money(n) end
function P.text(x,y,str,size,col,align,face,maxW,alpha,shadow)
    if not str or str=="" then return end
    str=tostring(str)
    local font=face=="brush" and "brush" or face=="serif" and "serif" or "sans"
    nvgFontFace(vg,UI.Theme.FontFace(font,face=="bold" and "bold" or "normal"))
    nvgTextAlign(vg,(align=="l" and NVG_ALIGN_LEFT or align=="r" and NVG_ALIGN_RIGHT or NVG_ALIGN_CENTER)+NVG_ALIGN_MIDDLE)
    nvgFontSize(vg,size)
    if maxW then
        local width=nvgTextBounds(vg,0,0,str)
        if width and width>maxW then nvgFontSize(vg,size*maxW/width) end
    end
    if shadow then
        nvgFillColor(vg,c(0x160C04,(alpha or 255)*.93))
        nvgText(vg,x+1,y+2,str)
        nvgText(vg,x-1,y+1,str)
    end
    nvgFillColor(vg,c(col or P.white,alpha))
    nvgText(vg,x,y,str)
end
function P.number(x,y,n,h,maxW)
    local str=(n>0 and "+" or "")..tostring(floor(n))
    local w=Num.Measure("crit",str,h)
    h=min(h,h*(maxW or 220)/max(1,w))
    if Num.Draw(vg,"crit",str,x,y,h,{align="center",valign="middle"})==0 then
        P.text(x,y,str,h*.8,P.gold,nil,"bold",maxW,255,true)
    end
end
local function notch(x,y,w,h,r)
    nvgBeginPath(vg)
    nvgMoveTo(vg,x+r,y) nvgLineTo(vg,x+w-r,y)
    nvgLineTo(vg,x+w,y+r) nvgLineTo(vg,x+w,y+h-r)
    nvgLineTo(vg,x+w-r,y+h) nvgLineTo(vg,x+r,y+h)
    nvgLineTo(vg,x,y+h-r) nvgLineTo(vg,x,y+r) nvgClosePath(vg)
end
local function stroke(col,a,w)
    nvgStrokeColor(vg,c(col,a)) nvgStrokeWidth(vg,w) nvgStroke(vg)
end
local skins={
    lacquer={0xBF4525,0x902015,0xF8C977,0xFFF5DA},
    jade={0x2D6854,0x104638,0xDEC484,0xFFFFDF},
    dark={0x3E3022,0x211A14,0xB89561,0xFFE4B0},
    gold={0xFFE4A2,0xDFAC5A,0xFFF0B2,0x47270F},
    board={0x30221A,0x170F0C,0xD2A36A,0xFFF2DA},
    dull={0x534940,0x332E27,0x847561,0xB4A595},
    ink={0x193936,0x0D2524,0xB08B57,0xFFE8B4},
}
function P.plaque(x,y,w,h,style,cut)
    local k=skins[style] or skins.dark
    local r=cut or min(9,h*.21)
    notch(x,y+3,w,h,r) paint(0x160B04,184)
    notch(x,y,w,h,r)
    nvgFillPaint(vg,nvgLinearGradient(vg,x,y,x,y+h,c(k[1],250),c(k[2],252)))
    nvgFill(vg) stroke(k[3],240,1.35)
    notch(x+3,y+3,w-6,h-6,max(2,r-1.5)) stroke(k[3],110,.75)
    P.line(x+r+3,y+1,w+x-r-3,y+1,0xFFF5CF,.8,110)
end
function P.button(id,x,y,w,h,label,style,action,param,s)
    local press=P.app.down and P.app.down.id==id
    local color=(skins[style] or skins.dark)[4]
    if press then x=x+1.5 y=y+2 w=w-3 h=h-3 end
    P.plaque(x,y,w,h,style)
    local big=h>=48 and w>=135
    P.text(x+w*.5,y+h*.49,label,s or (big and 21 or 16),color,nil,big and "serif" or "bold",w-17)
    if style~="dull" then P.hit(id,x,y,w,h,action,param) end
end
function P.coin(x,y,r)
    P.circle(x,y+1,r+1,0x4C2816)
    P.circle(x,y,r,0xF4B659)
    P.circle(x,y,r-1,0xFFE6A2,255,1.4)
    P.circle(x,y,r*.7,0xAC5B23,255,1)
    P.fill(x-r*.34,y-r*.34,r*.68,r*.68,0x8C4F17,255,1)
    P.fill(x-r*.23,y-r*.23,r*.48,r*.48,0x482411,255,1)
end
function P.seal(x,y,str,bgCol)
    local n=utf8.len(str) or 2
    nvgSave(vg) nvgTranslate(vg,x,y) nvgRotate(vg,-.08)
    if n<=2 then
        P.fill(-10,-17,20,34,bgCol or 0xAA2E1C,246,3)
        P.text(0,-7,str:sub(1,3),13,0xFFE0B9,nil,"serif")
        P.text(0,7,str:sub(4),13,0xFFE0B9,nil,"serif")
    else
        P.fill(-11,-20,22,40,bgCol or 0xAA2E1C,246,3)
        local c1=str:sub(1,3)
        local c2=str:sub(4,6)
        local c3=str:sub(7,9)
        P.text(0,-12,c1,11,0xFFE0B9,nil,"serif")
        P.text(0,0,c2,11,0xFFE0B9,nil,"serif")
        P.text(0,12,c3,11,0xFFE0B9,nil,"serif")
    end
    nvgRestore(vg)
end
function P.rule(y,w)
    w=w or 346
    P.line(195-w*.5,y,188,y,P.gold,1,84) P.line(202,y,195+w*.5,y,P.gold,1,84)
    P.polygon({191,y,195,y-3,199,y,195,y+3},P.gold,173)
end
function P.icon(key,x,y,col)
    nvgSave(vg) nvgTranslate(vg,x,y)
    local function l(a,b,d,e) P.line(a,b,d,e,col,1.6) end
    local function path(t) P.polygon(t,col,255,1.65,true) end
    if key=="market" then
        path({-12,-2,-9,-10,9,-10,12,-2})
        for j=-1,1 do local x0=j*8 path({x0-4,-2,x0-2,1,x0+2,1,x0+4,-2}) end
        path({-9,2,-9,10,9,10,9,2}) l(-4,-9,-5,-3) l(4,-9,5,-3) l(-9,5,8,5)
    elseif key=="shop" then
        for j=-1,1,2 do
            P.circle(j*6,1,5.8,col,255,1.6)
            path({j*6,6,j*7,2,j*5,-1,j*6,-5})
        end
        l(-10,10,10,10) path({-3,-7,0,-10,3,-7})
    elseif key=="bag" then
        path({-12,-4,-9,-9,9,-9,12,-4,11,9,-11,9,-12,-4,12,-4})
        l(-11,0,11,0) P.fill(-2.4,-3,4.8,7,col,255,1.2)
    elseif key=="guide" then
        path({0,-7,-5,-10,-12,-10,-12,7,-5,7,0,10,5,7,12,7,12,-10,5,-10,0,-7,0,10})
        l(-9,-5,-4,-4) l(-9,0,-4,1) l(4,-4,9,-5) l(4,1,9,0)
    elseif key=="arena" then
        path({-8,-10,-8,-5,6,9,9,6,-5,-8,-8,-10})
        path({8,-10,8,-5,-6,9,-9,6,5,-8,8,-10})
        l(-10,2,-2,10) l(10,2,2,10)
    elseif key=="home" then
        path({-12,0,0,-10,12,0}) path({-9,-1,-9,10,-3,10,-3,3,3,3,3,10,9,10,9,-1})
    elseif key=="rank" then
        path({-7,-10,7,-10,6,0,3,4,-3,4,-6,0,-7,-10})
        path({-7,-7,-12,-7,-10,-2,-6,0}) path({7,-7,12,-7,10,-2,6,0})
        l(0,4,0,9) l(-6,10,6,10)
    elseif key=="settings" then
        for i=0,7 do local a=i*pi/4 l(cos(a)*8,sin(a)*8,cos(a)*12,sin(a)*12) end
        P.circle(0,0,8.8,col,255,1.8) P.circle(0,0,3.4,col,255,1.6)
    elseif key=="prev" or key=="next" then
        local k=key=="prev" and -1 or 1
        path({-4*k,-8,4*k,0,-4*k,8})
    end
    nvgRestore(vg)
end
function P.huskTagCloud(tags,centerY,maxWidth,compact)
    local limit=maxWidth or 364
    local gapX=8
    local gapY=compact and 6 or 8
    local rows={{items={},w=0,h=0}}
    for _,t in ipairs(tags) do
        local w3=t.weight>=3
        local w2=t.weight==2
        local fs=compact
            and (w3 and 14.5 or w2 and 12.5 or 11.0)
            or  (w3 and 17.0 or w2 and 14.5 or 12.5)
        local ph=compact
            and (w3 and 26 or w2 and 23 or 20)
            or  (w3 and 32 or w2 and 28 or 24)
        local chars=utf8.len(t.text) or #t.text
        local textW=chars*fs*1.02
        local padX=w3 and 22 or 18
        local pw=math.floor(textW+padX+.5)
        local cur=rows[#rows]
        local nextW=cur.w+(#cur.items>0 and gapX or 0)+pw
        if #cur.items>0 and nextW>limit then
            cur={items={},w=0,h=0}
            rows[#rows+1]=cur
        end
        cur.items[#cur.items+1]={tag=t,w=pw,h=ph,fs=fs}
        cur.w=cur.w+(#cur.items>1 and gapX or 0)+pw
        if ph>cur.h then cur.h=ph end
    end
    local totalH=0
    for r,row in ipairs(rows) do
        totalH=totalH+row.h+(r>1 and gapY or 0)
    end
    local curY=centerY-totalH*.5
    local tagIdx=0
    for _,row in ipairs(rows) do
        local x=195-row.w*.5
        local rowMid=curY+row.h*.5
        for _,it in ipairs(row.items) do
            tagIdx=tagIdx+1
            local t=it.tag
            local y=rowMid-it.h*.5
            local r=math.min(8,it.h*.35)
            P.fill(x,y,it.w,it.h,t.bg,238,r)
            local stroke=t.weight>=3 and 1.55 or t.weight==2 and 1.2 or .95
            P.polygon({x+r,y,x+it.w-r,y,x+it.w,y+r,x+it.w,y+it.h-r,x+it.w-r,y+it.h,x+r,y+it.h,x,y+it.h-r,x,y+r},t.bd,235,stroke)
            P.text(x+it.w*.5,rowMid,t.text,it.fs,t.fg,nil,t.weight>=2 and "bold" or "sans",it.w-10)
            P.hit("huskTag"..tagIdx,x-2,y-3,it.w+4,it.h+6,"tagHelp",t)
            x=x+it.w+gapX
        end
        curY=curY+row.h+gapY
    end
end
function P.arrow(key,x,y,action)
    P.circle(x,y,18,0x21160F,205)
    P.circle(x,y,17,P.gold,208,1)
    P.icon(key,x,y,P.gold)
    P.hit(action,x-23,y-25,46,50)
end
local function star(x,y,r,a)
    P.polygon({x-r,y,x-r*.18,y-r*.17,x,y-r*1.4,x+r*.18,y-r*.17,x+r,y,x+r*.18,y+r*.17,x,y+r*1.4,x-r*.18,y+r*.17},0xFFF3B6,a)
end
function P.scrub(x,y,time)
    -- Round-ended rosewood handle, banded brass ferrule and spreading bristles.
    nvgSave(vg)
    nvgTranslate(vg,x,y)
    nvgRotate(vg,(x>245 and -.86 or .86)+.08*sin(time*24))
    P.fill(-9,-104,18,73,0x321707,255,8)
    P.fill(-7,-103,14,70,0x863D1D,255,7)
    P.fill(-5,-99,3,59,0xD17A3A,190,2)
    for i=0,29 do
        local a=(i/29-.5)
        local dx=sin(time*27)*4
        P.line(a*24,-27,a*39+dx,1+cos(i*4.1)*2,0x5C3714,2.6)
        P.line(a*23,-24,a*38+dx,cos(i*4.1)*2,i%3==0 and 0xF4D790 or 0xCDA462,1.25)
    end
    P.fill(-14,-39,28,15,0x8E5218,255,3)
    P.fill(-13,-37,26,10,0xDB9B40,255,1)
    P.fill(-8,-37,5,10,0xFFDA83)
    P.line(-12,-26,12,-26,0xF9D889,1.6)
    nvgRestore(vg)
end
function P.fx(app,cy,r)
    local v=app.fx
    if not v then return end
    local t,k=v.t,v.kind
    if k=="sweep" then return end
    if k=="cut" then
        local p=min(1,t/.24)
        local x,y=195+(.9*p-.45)*r,cy-.795*r+sin(p*pi)*r*.079
        local a=245*max(0,1-t/.32)
        P.glow(x,y,16,0xFFF7AE,a)
        star(x,y,7,a)
        return
    end
    -- Discard ¥0 waste: quiet fading dust puff, zero coins!
    if k=="discard" then
        local dur=.48
        if t>dur then return end
        local p=t/dur
        for i=1,10 do
            local a=i*2.399963
            local q=(i*37%71)/71
            local dist=(22+56*q)*p
            local alpha=140*(1-p)*(1-p)
            P.circle(195+cos(a)*dist,cy+sin(a)*dist*.6-12*p,2.5+4*q*(1-p),0x8A8378,alpha)
        end
        return
    end
    -- Coin fly-in on real sale income only (amount > 0).
    if k=="cash" then
        local dur=.78
        if t>dur then return end
        local p=t/dur
        local count=v.coins or 12
        for i=1,count do
            local q=(i*43%97)/97
            local u=max(0,min(1,p*1.6-i*.042))
            if u>0 and u<1 then
                P.coin(195-167*u+sin(i*41)*86*sin(pi*u),app.h*.75*(1-u)+u*36-125*sin(pi*u),5+q*4)
            end
        end
        return
    end
    -- Tier 1: Ruin / Heavy Loss (归零 / 大赔) — dark cold flash + sinking ash/shattered shards, ZERO gold!
    if k=="ruin" then
        local dur=1.18
        if t>dur then return end
        local p=t/dur
        local flash=max(0,1-t/.30)
        P.fill(0,0,390,app.h,0x2B0C0A,flash*96)
        P.fill(0,0,390,app.h,0x14171A,(1-p)*48)
        P.circle(195,cy,48+155*p,0x8F4338,88*(1-p)^2,2.2*(1-p)+.4)
        for i=1,28 do
            local angle=i*2.399963
            local q=(i*43%97)/97
            local alpha=210*min(1,(1-p)*1.8)
            local x=195+cos(angle)*(26+115*q)*min(1,p*1.5)
            local y=cy+sin(angle)*(18+55*q)*min(1,p*1.4)+p*p*(165+145*q)
            local col=i%3==0 and 0x5E5B55 or i%3==1 and 0x9E988C or 0x7E3B30
            nvgSave(vg) nvgTranslate(vg,x,y) nvgRotate(vg,i+t*3.2)
            P.fill(-2.2,-1.6,4.4+2*q,3.2+2*q,col,alpha,.5)
            nvgRestore(vg)
        end
        return
    end
    -- Tier 2: Small Loss (小赔) — muted cool mist + gentle falling dry flakes.
    if k=="loss" then
        local dur=.82
        if t>dur then return end
        local p=t/dur
        P.fill(0,0,390,app.h,0x181614,(1-p)*28)
        for i=1,14 do
            local angle=i*2.399963
            local q=(i*37%89)/89
            local alpha=170*min(1,(1-p)*2)
            local x=195+cos(angle)*(24+95*q)*p+sin(t*5+i)*6
            local y=cy+sin(angle)*(16+44*q)*p+p*p*(95+70*q)
            P.circle(x,y,1.6+2.2*q,i%2==0 and 0x8F836A or 0x6B685E,alpha)
        end
        return
    end
    -- Tier 3: Break-even (平出) — calm jade-ivory ripple + subtle floating motes.
    if k=="even" then
        local dur=.88
        if t>dur then return end
        local p=t/dur
        local ease=1-(1-p)^3
        P.circle(195,cy,52+135*ease,0xC6D8CE,105*(1-p)^2,1.8*(1-p)+.5)
        for i=1,10 do
            local angle=i*2.399963
            local q=(i*29%73)/73
            local alpha=165*sin(p*pi)
            local x=195+cos(angle)*(44+68*q)*ease
            local y=cy+sin(angle)*(38+54*q)*ease-18*p
            P.circle(x,y,1.6+1.8*q,i%2==0 and 0xCFE8D9 or 0xE6D8BA,alpha)
        end
        return
    end
    -- Tier 4: Small Win (小涨) — fresh jade + warm gold ring + rising sparkles.
    if k=="win" then
        local dur=1.22
        if t>dur then return end
        local p=t/dur
        local ease=1-(1-p)^3
        P.glow(195,cy,95+75*ease,0x6CD9A6,72*(1-p))
        P.circle(195,cy,62+205*ease,0x8EF0C4,125*(1-p)^2,2.6*(1-p)+.5)
        for i=1,36 do
            local angle=i*2.399963
            local q=(i*43%97)/97
            local alpha=235*min(1,(1-p)*2)
            local d=56+165*q
            local x=195+cos(angle)*d*ease
            local y=cy+sin(angle)*d*ease-p*96+p*p*205
            if i%4==0 then star(x,y,2.2+3.4*q,alpha)
            else P.circle(x,y,1.8+2.6*q,i%2==0 and 0x62D8A6 or 0xF7D070,alpha) end
        end
        return
    end
    -- Tier 5: Big Win / Pair / Finish (切大涨 / 天作之合) — grand golden starburst, twin shockwaves & foil shower!
    local dur=1.78
    if t>dur then return end
    local p=t/dur
    local glow=max(0,1-t/.28)
    P.fill(0,0,390,app.h,0xFFECB3,glow*108)
    P.circle(195,cy,72+335*(1-(1-p)^4),0xFFEDAD,155*(1-p)^3,4.2*(1-p)+.5)
    if p>.07 then
        local p2=min(1,(p-.07)/.93)
        P.circle(195,cy,56+260*(1-(1-p2)^3),0x7CE6BE,115*(1-p2)^3,2.5*(1-p2)+.4)
    end
    for i=1,96 do
        local angle=i*2.399963
        local q=(i*43%97)/97
        local alpha=252*min(1,(1-p)*2)
        local d=86+275*q
        local x=195+cos(angle)*d*(1-(1-p)^3)
        local y=cy+sin(angle)*d*(1-(1-p)^3)-p*148+p*p*410
        if i%3==0 then star(x,y,2.4+5.6*q,alpha)
        elseif i%7==0 then P.circle(x,y,2.2+3.2*q,0x6BE0AE,alpha)
        else
            nvgSave(vg) nvgTranslate(vg,x,y) nvgRotate(vg,i+t*5.5)
            P.fill(-1.8,-3.2,3.6,5.5+q*5.5,i%2==0 and 0xFFBB38 or 0xFFF0A6,alpha,.9)
            nvgRestore(vg)
        end
    end
end
-- Dedicated top-layer money change FX (independent of gameplay self.fx so it never gets overwritten):
-- Positive delta: golden coins arc from action area into the coin badge + starburst pulse + floating "+¥xxx" pill.
-- Negative delta: antique coins toss outward from the coin badge + coral flash + crisp "-¥xxx" float.
function P.cashFx(app)
    local list=app.cashFxList
    if not list or #list==0 then return end
    for idx=1,#list do
        local fx=list[idx]
        local t=fx.t
        local dur=fx.dur
        if t<=dur then
            local delta=fx.delta
            local gain=delta>0
            local amt=math.abs(delta)
            local big=amt>=300
            local tx,ty=fx.tx,fx.ty
            local sx,sy=fx.sx,fx.sy
            if gain then
                local flyDur=.72
                local count=fx.coins or 8
                for i=1,count do
                    local q=(i*43%97)/97
                    local delay=(i-1)*.032
                    local u=max(0,min(1,(t-delay)/(flyDur-delay*.4)))
                    if u>0 and u<1 then
                        local e=1-(1-u)^2.2
                        local arcX=sx+(tx-sx)*e+sin(i*3.7)*72*sin(pi*u)
                        local arcY=sy+(ty-sy)*e-(96+44*q)*sin(pi*u)
                        local rad=5.2+q*3.8+(big and 1.2 or 0)
                        P.glow(arcX,arcY,rad*2.2,0xFFD966,95*sin(pi*u))
                        P.coin(arcX,arcY,rad)
                    elseif u>=1 and t-delay<flyDur+.22 then
                        -- Arrival impact sparkle at coin badge
                        local imp=(t-delay-flyDur)/.22
                        local a=225*max(0,1-imp)
                        local ang=i*2.39996
                        star(tx+cos(ang)*16*imp,ty+sin(ang)*16*imp,3.0+2.4*(1-imp),a)
                    end
                end
                -- Impact warm glow halo on the coin badge as coins arrive
                local glowT=max(0,min(1,(t-.26)/.58))
                if t>.24 and glowT<1 then
                    local ga=sin(glowT*pi)*(big and 165 or 115)
                    P.glow(tx,ty,26+24*glowT,big and 0xFFE885 or 0x7CF5BE,ga)
                    P.circle(tx,ty,13+18*glowT,big and 0xFFF2AA or 0x8EF5C8,ga*.9,1.8*(1-glowT)+.4)
                end
                -- Floating "+¥xxx" delta badge
                local p=t/dur
                local pop=p<.16 and (.72+.44*sin((p/.16)*pi*.65)) or (1.0+.08*max(0,1-(p-.16)/.24))
                local alpha=p<.65 and 255 or 255*max(0,1-(p-.65)/.35)
                local fy=fx.fy-26*(1-(1-p)^2.4)-(idx-1)*18
                local label="+¥"..P.money(amt)
                local pw=max(76,#label*11+22)
                local ph=25
                local px=fx.fx-pw*.5
                local py=fy-ph*.5
                P.fill(px,py,pw,ph,big and 0x5C3408 or 0x0F3D2E,alpha*.90,12)
                P.polygon({px+6,py,px+pw-6,py,px+pw,py+6,px+pw,py+ph-6,px+pw-6,py+ph,px+6,py+ph,px,py+ph-6,px,py+6},
                    big and 0xFFE580 or 0x6EF0B8,alpha*.95,1.4)
                P.text(fx.fx,fy,label,math.floor((big and 18 or 16.5)*pop+.5),big and 0xFFF4B8 or 0x9DFFCF,nil,"bold",pw-8,alpha,true)
            else
                -- Spending coins: crisp coins toss out from wallet badge + coral pulse + "-¥xxx" float
                local tossDur=.54
                local count=fx.coins or 5
                for i=1,count do
                    local q=(i*37%89)/89
                    local delay=(i-1)*.028
                    local u=max(0,min(1,(t-delay)/tossDur))
                    if u>0 and u<1 then
                        local ang=.35+(i-1)*.38+q*.25
                        local dist=(28+58*q)*u
                        local cx=tx+cos(ang)*dist
                        local cy=ty+sin(ang)*dist*.65+u*u*(54+36*q)
                        local a=235*(1-u)*(1-u)
                        local rad=(4.6+2.6*q)*(1-.25*u)
                        P.glow(cx,cy,rad*1.8,0xFF9A68,a*.42)
                        if a>35 then P.coin(cx,cy,rad) end
                    end
                end
                if t<.36 then
                    local f=1-t/.36
                    P.glow(tx,ty,22+14*(1-f),0xFF6B5B,115*f)
                end
                local p=t/dur
                local pop=p<.14 and (.82+.28*(p/.14)) or 1.0
                local alpha=p<.60 and 255 or 255*max(0,1-(p-.60)/.40)
                local fy=fx.fy+22*(1-(1-p)^2.2)+(idx-1)*18
                local label="-¥"..P.money(amt)
                local pw=max(74,#label*11+20)
                local ph=24
                local px=fx.fx-pw*.5
                local py=fy-ph*.5
                P.fill(px,py,pw,ph,0x4D1714,alpha*.90,12)
                P.polygon({px+6,py,px+pw-6,py,px+pw,py+6,px+pw,py+ph-6,px+pw-6,py+ph,px+6,py+ph,px,py+ph-6,px,py+6},
                    0xFF7B6B,alpha*.92,1.2)
                P.text(fx.fx,fy,label,math.floor(16*pop+.5),0xFFB0A6,nil,"bold",pw-8,alpha,true)
            end
        end
    end
end
return P
