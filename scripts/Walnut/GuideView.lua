local Guide=require("Walnut/Guide")
local Data=require("Walnut/Data")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local text,button=P.text,P.button
local white,gold,jade,soft=P.white,P.gold,P.jade,P.soft
local names={"棱形","对称","筋纹","桩型","肚形","尖型","底座","尺寸","瑕疵","棱厚"}
-- Keep main seams, thickness and surface relief together. Short two-character
-- traits share the middle row, leaving room for dimensions on the last row.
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
local function tierGrid(g,h)
    local top=h-130
    for i,b in ipairs(Guide.bands) do
        local x=10+75*((i-1)%5)
        local y=top+58*math.floor((i-1)/5)
        local on=i==g.index
        local own=g.mineTier==i
        P.plaque(x,y,69,51,on and "gold" or own and "jade" or "ink",6)
        text(x+34.5,y+15,b.name,16,on and 0x49280F or white,nil,"serif")
        text(x+34.5,y+35,b.from,13,on and 0x64320E or gold,nil,"bold",60)
        if own then P.circle(x+58,y+12,3.4,on and 0x22624A or jade) end
        P.hit("tier"..i,x,y,69,51,"tier",i)
    end
end
local function display(g,h,base,w)
    local b=Guide.bands[g.index]
    local gap=(h-154-base-59)/4.65
    P.plaque(83,base+2,224,34,"ink",7)
    text(195,base+18,b.name.."  ·  "..Data.title(w),18,gold,nil,"serif",206)
    text(195,base+57,"单只估价  "..P.money(g.value).." 金币",23,gold,nil,"bold",350,255,true)
    for n,i in ipairs(order) do
        local t=g.tags[i]
        local x,row,width=cell(n)
        local y=base+57+gap*(1+row)
        local on=i==g.detail
        local ht=math.min(35,gap-3)
        P.fill(x,y-ht/2,width,ht,on and 0xF1C47C or 0x183B39,246,5)
        text(x+6,y,t.name,14,on and 0x3B1D0F or white,"l","bold",row==1 and 29 or i==8 and 61 or 58)
        text(x+width-6,y,factor(i,t),13,on and 0x663017 or t.k<1 and P.red or gold,"r","bold",i==8 and 44 or 46)
        P.hit("trait"..i,x,y-ht/2,width,ht,"trait",i)
    end
    local selected=g.tags[g.detail]
    text(195,base+57+gap*3.94,selected.why,15,white,nil,"bold",366)
    text(195,h-149,"点标签看判据   ·   边宽底价乘其余九项，取整",13,soft,nil,nil,354)
    tierGrid(g,h)
end
local function compare(g,h,base,w)
    local m=g.mine
    local y0=base+66
    local dy=(h-y0-94)/#order
    for i,item in ipairs({w,m}) do
        local x=i==1 and 103 or 287
        local col=i==1 and gold or jade
        local band=Guide.bands[i==1 and g.index or g.mineTier]
        local label=i==1 and "图鉴" or g.dealer and "摊上" or "我的"
        text(x,base+6,label.." · "..band.name,16,col,nil,"bold",155,255,true)
        text(x,base+35,Data.varieties[item.type].short.."  "..P.money(i==1 and g.value or g.mineValue).." 金",16,col,nil,"bold",171,255,true)
    end
    for n,i in ipairs(order) do
        local t=g.tags[i]
        local own=g.mineTags[i]
        local same=t.name==own.name
        local y=y0+dy*(n-1)
        P.fill(12,y-dy*.45,366,dy*.89,i==g.detail and 0x28554F or 0x0F252A,i==g.detail and 243 or 154,3)
        text(195,y,names[i],13,soft,nil,"sans")
        for j,tag in ipairs({t,own}) do
            local x=j==1 and 91 or 299
            text(x,y,tag.name.."  "..factor(i,tag),14,same and white or j==1 and gold or jade,nil,"bold",147)
        end
        P.hit("trait"..i,12,y-dy*.46,366,dy*.92,"trait",i)
    end
    text(195,h-78,g.tags[g.detail].why,14,white,nil,nil,357)
    local nextBand=g.mineTier==1 and "已到最高价档" or "距"..Guide.bands[g.mineTier-1].name.."差 "..P.money(Guide.bands[g.mineTier-1].min-g.mineValue).." 金币"
    if m.value~=g.mineValue then nextBand="旧藏原价 "..P.money(m.value).."，上表为新估值" end
    text(16,h-37,nextBand,14,jade,"l","bold",235)
    if g.items then button("swapMine",259,h-54,116,36,"换另一只","ink",nil,nil,14)
    else button("sameTier",259,h-54,116,36,"回到同档","ink","tier",g.mineTier,14) end
end
local function mixView(g,h,base)
    local m=g.mix
    local w=m.w
    local d=m.detail
    local gap=h-base
    button("backMix",12,15,78,38,"回图鉴","ink",nil,nil,15)
    text(195,34,"自由搭配",31,white,nil,"brush",180,255,true)
    button("resetMix",300,15,78,38,"重置","dark",nil,nil,15)
    for j,q in ipairs({{1,"正面"},{3,"看尖"},{4,"看底"},{2,"侧面"},{5,"背面"}}) do
        button("view"..j,10+75*(j-1),72,70,36,q[2],m.face==q[1] and not m.spin and "jade" or "dark","look",q[1],15)
    end
    P.hit("guideFruit",4,109,382,base-110)
    P.arrow("prev",26,base-104,"kindPrev")
    P.arrow("next",364,base-104,"kindNext")
    if g.mine then
        button("switchBase",266,base-39,113,34,m.source==g.mine and "用图鉴样本" or g.dealer and "用摊上这颗" or "用我的核桃","ink",nil,nil,13)
    end
    P.plaque(81,base+1,228,32,"ink")
    text(195,base+16,Data.title(w).."  ·  "..Guide.bands[m.tier].name,17,gold,nil,"serif",212)
    text(195,base+53,"单只估价  "..P.money(m.value).." 金币",23,gold,nil,"bold",357,255,true)
    local source=m.source==g.mine and (g.dealer and "摊上原果" or "我的原果") or "图鉴样本"
    text(195,base+80,m.delta==0 and "与"..source.."同价  ·  仅供试搭" or "比"..source.."  "..P.signed(m.delta).." 金币",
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
return function(app)
    local g,h=app.guide,app.h
    local base=Stage.layout(h)
    local w=Guide.sample(g.index)
    P.fade(0,0,390,150,0x081923,227,0)
    P.fade(0,base-20,390,76,0x081923,0,242)
    P.fill(0,base+56,390,h-base-56,0x081923,242)
    if g.mix then mixView(g,h,base) return end
    button("backGuide",15,15,70,37,"返回","ink")
    button("mix",282,15,97,37,"自由搭配","jade",nil,nil,15)
    text(195,35,"核桃图鉴",32,white,nil,"brush",184,255,true)
    for j,q in ipairs({{1,"正面"},{3,"看尖"},{4,"看底"},{2,"侧面"}}) do
        button("look"..j,10+66*(j-1),76,62,36,q[2],g.face==q[1] and not g.spin and "jade" or "dark","look",q[1],14)
    end
    if g.mine then button("compareMine",275,76,105,36,g.compare and "只看图鉴" or "对照我的","gold",nil,nil,14)
    else text(327,94,"拖动转看",15,gold,nil,"bold",100,255,true) end
    P.hit("guideFruit",5,114,380,base-114)
    if g.index>1 then P.arrow("prev",24,base-117,"samplePrev") end
    if g.index<#Guide.bands then P.arrow("next",366,base-117,"sampleNext") end
    if g.compare and g.mine then compare(g,h,base,w) else display(g,h,base,w) end
end
