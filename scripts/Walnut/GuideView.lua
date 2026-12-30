-- Walnut reference workbench (direct free-mix view, no 10-tier clutter).
local Guide=require("Walnut/Guide")
local Data=require("Walnut/Data")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local text,button=P.text,P.button
local white,gold,jade,soft=P.white,P.gold,P.jade,P.soft
local names={"棱形","对称","筋纹","桩型","肚形","尖型","底座","尺寸","瑕疵","棱厚"}
local order={1,10,3,2,4,5,6,7,8,9}
local rowStart={1,4,8}
local function cell(n)
    local row=n<=3 and 0 or n<=7 and 1 or 2
    local width=row==1 and 93.75 or 125
    return 10+width*(n-rowStart[row+1]),row,width-5
end
local function factor(i,t)
    if i==8 then return P.money(t.k).." 金" end
    return "×"..string.format("%.3f",t.k):gsub("0+$",""):gsub("%.$","")
end

return function(app)
    local g,h=app.guide,app.h
    local base=Stage.layout(h)
    local m=g.mix
    local w=m.w
    local d=m.detail
    local gap=h-base

    P.fade(0,0,390,150,0x081923,227,0)
    P.fade(0,base-20,390,76,0x081923,0,242)
    P.fill(0,base+56,390,h-base-56,0x081923,242)

    button("backGuide",12,15,78,38,"返回","ink",nil,nil,15)
    text(195,34,"核桃图鉴",31,white,nil,"brush",180,255,true)
    button("resetMix",300,15,78,38,"重置","dark",nil,nil,15)

    for j,q in ipairs({{1,"正面"},{3,"看尖"},{4,"看底"},{2,"侧面"},{5,"背面"}}) do
        button("view"..j,10+75*(j-1),72,70,36,q[2],m.face==q[1] and not m.spin and "jade" or "dark","look",q[1],15)
    end
    P.hit("guideFruit",4,109,382,base-110)
    P.arrow("prev",26,base-104,"kindPrev")
    P.arrow("next",364,base-104,"kindNext")
    if g.mine then
        button("switchBase",266,base-39,113,34,m.source==g.mine and "用标准样本" or g.dealer and "用摊上这颗" or "用我的核桃","ink",nil,nil,13)
    end

    P.plaque(78,base+1,234,32,"ink")
    text(195,base+16,Data.title(w).."  ·  "..Data.grade(w),17,gold,nil,"serif",218)
    text(195,base+53,"单只估价  "..P.money(m.value).." 金币",23,gold,nil,"bold",357,255,true)
    local source=m.source==g.mine and (g.dealer and "摊上原果" or "我的原果") or "参考样本"
    text(195,base+80,m.delta==0 and "自由搭配各项形制，实时看估价变化" or "比"..source.."  "..P.signed(m.delta).." 金币",
        14,m.delta==0 and soft or m.delta>0 and jade or P.red,nil,"bold",362)

    local row=math.min(53,(gap-240)/3)
    for n,i in ipairs(order) do
        local t=m.tags[i]
        local x,line,width=cell(n)
        local y=base+97+row*line
        local on=i==d
        P.fill(x,y,width,row-5,on and 0xF3CA81 or 0x173A39,251,5)
        text(x+8,y+(row-5)*.5,names[i],12,on and 0x734321 or soft,"l",nil,28)
        local label=i==8 and string.format("%.1f mm",w.edge) or t.name
        text(x+width-8,y+(row-5)*.5,label,16,on and 0x3E210D or white,"r","bold",width-47)
        if m.picks[i]~=m.initial[i] then P.circle(x+6,y+5,2.5,on and 0xAB4922 or jade) end
        P.hit("category"..i,x,y,width,row-4,"category",i)
    end

    local top=base+97+3*row
    local ht=(h-top-43)/2
    text(195,top+13,m.tags[d].why,14,white,nil,nil,366)
    top=top+33
    if d==8 then
        text(195,top+ht*.43,string.format("边宽 %.1f mm   ·   底价 %s 金币",w.edge,P.money(m.tags[d].k)),17,gold,nil,"bold",350)
        for i,amount in ipairs(Guide.steps) do
            local locked=amount<0 and m.picks[8]<=280 or amount>0 and m.picks[8]>=520
            button("option"..i,11+93*(i-1),top+ht,88,ht-5,(amount>0 and "+" or "")..string.format("%g",amount/10),
                locked and "dull" or amount>0 and "jade" or "dark","option",i,17)
        end
    else
        local options=Guide.options(w,d)
        local cols=#options==4 and 2 or 3
        local width=372/cols
        for i,t in ipairs(options) do
            local on=i==m.picks[d]
            local x=11+(i-1)%cols*width
            local y=top+math.floor((i-1)/cols)*ht
            local tall=#options<=3
            local height=(tall and 2 or 1)*ht-5
            P.plaque(x,y,width-5,height,on and "gold" or "dark")
            local cx=x+(width-5)*.5
            text(cx,y+height*(tall and .36 or .32),t.name,tall and 18 or 15,on and 0x40220C or white,nil,"bold",width-17)
            text(cx,y+height*(tall and .69 or .73),factor(d,t),tall and 15 or 12,on and 0x663217 or gold,nil,"bold",width-17)
            P.hit("option"..i,x,y,width-5,height,"option",i)
        end
    end
end
