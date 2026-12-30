-- Walnut reference workbench: "品种" first (12 varieties), then cultivar-constrained anatomy traits.
local Guide=require("Walnut/Guide")
local Data=require("Walnut/Data")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local text,button=P.text,P.button
local white,gold,jade,soft=P.white,P.gold,P.jade,P.soft

-- Category 0 = 品种 (always slot #1!), followed by the 10 anatomy/trait categories (total 11 slots across 3 rows: 3 + 4 + 4).
local names={[0]="品种","棱形","对称","筋纹","桩型","肚形","尖型","底座","尺寸","瑕疵","棱厚"}
local order={0,1,10, 3,2,4,5, 6,7,8,9}
local rowStart={1,4,8}
local function cell(n)
    local row=n<=3 and 0 or n<=7 and 1 or 2
    local cols=row==0 and 3 or 4
    local width=375/cols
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
    local vInfo=Data.varieties[m.variety]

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

    P.plaque(72,base+1,246,32,"ink")
    text(195,base+16,Data.title(w).."  ·  "..Data.grade(w),16.5,gold,nil,"serif",232)
    text(195,base+52,"单只估价  "..P.money(m.value).." 金币",22,gold,nil,"bold",357,255,true)
    local subInfo=d==0
        and string.format("%s · %s（满包浆×%.2f）",vInfo.origin,vInfo.patinaDesc,vInfo.patinaBonus)
        or (m.delta==0 and "已按「"..vInfo.short.."」真实品种基因约束外形范围"
            or "比"..(m.source==g.mine and (g.dealer and "摊上原果" or "我的原果") or "参考样本").."  "..P.signed(m.delta).." 金币")
    text(195,base+78,subInfo,13,d==0 and jade or (m.delta==0 and soft or m.delta>0 and jade or P.red),nil,"bold",366)

    local row=math.min(48,(gap-236)/3)
    for n,i in ipairs(order) do
        local x,line,width=cell(n)
        local y=base+94+row*line
        local on=i==d
        P.fill(x,y,width,row-5,on and 0xF3CA81 or (i==0 and 0x1D4A40 or 0x173A39),251,5)
        text(x+7,y+(row-5)*.5,names[i],11.5,on and 0x734321 or (i==0 and jade or soft),"l",nil,28)
        local label
        if i==0 then
            label=vInfo.short
        elseif i==8 then
            label=string.format("%.1f",w.edge)
        else
            label=m.tags[i].name
        end
        text(x+width-7,y+(row-5)*.5,label,i==0 and 15 or 14,on and 0x3E210D or white,"r","bold",width-40)
        if i>0 and m.picks[i]~=m.initial[i] then P.circle(x+5,y+5,2.3,on and 0xAB4922 or jade) end
        P.hit("category"..i,x,y,width,row-4,"category",i)
    end

    local top=base+94+3*row
    if d==0 then
        -- Primary category #1: All 12 Wenwan varieties in a clean 4x3 grid!
        text(195,top+12,"先选品种（12大名核），再按本品种真实基因搭配外形",13,white,nil,"bold",366)
        top=top+28
        local cols,rows=4,3
        local cw=372/cols
        local ch=(h-top-10)/rows
        for idx,v in ipairs(Data.varieties) do
            local on=idx==m.variety
            local x=11+(idx-1)%cols*cw
            local y=top+math.floor((idx-1)/cols)*ch
            P.plaque(x,y,cw-5,ch-5,on and "gold" or "dark")
            local cx=x+(cw-5)*.5
            text(cx,y+(ch-5)*.38,v.short,14.5,on and 0x3E200B or white,nil,"bold",cw-12)
            text(cx,y+(ch-5)*.74,v.origin,10.5,on and 0x6E3B16 or soft,nil,nil,cw-10)
            P.hit("pickVariety"..idx,x,y,cw-5,ch-5,"pickVariety",idx)
        end
    else
        local ht=(h-top-41)/2
        text(195,top+12,m.tags[d].why,13.5,white,nil,nil,366)
        top=top+30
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
                local allowed=Guide.optionAllowed(m.variety,d,i)
                local x=11+(i-1)%cols*width
                local y=top+math.floor((i-1)/cols)*ht
                local tall=#options<=3
                local height=(tall and 2 or 1)*ht-5
                if allowed then
                    P.plaque(x,y,width-5,height,on and "gold" or "dark")
                    local cx=x+(width-5)*.5
                    text(cx,y+height*(tall and .36 or .32),t.name,tall and 18 or 15,on and 0x40220C or white,nil,"bold",width-17)
                    text(cx,y+height*(tall and .69 or .73),factor(d,t),tall and 15 or 12,on and 0x663217 or gold,nil,"bold",width-17)
                    P.hit("option"..i,x,y,width-5,height,"option",i)
                else
                    -- Locked anatomy trait outside this cultivar's natural genetics
                    P.fill(x,y,width-5,height,0x141F24,180,6)
                    P.polygon({x+5,y,x+width-10,y,x+width-5,y+5,x+width-5,y+height-5,x+width-10,y+height,x+5,y+height,x,y+height-5,x,y+5},0x465963,115,1)
                    local cx=x+(width-5)*.5
                    text(cx,y+height*(tall and .36 or .32),t.name,tall and 16 or 13.5,0x6C7E87,nil,"sans",width-17)
                    text(cx,y+height*(tall and .69 or .73),"非本品种",tall and 12 or 10.5,0x586B75,nil,nil,width-14)
                end
            end
        end
    end
end
