-- Walnut reference workbench: "品种" first (12 varieties), then cultivar-constrained anatomy traits.
local Guide=require("Walnut/Guide")
local Prices=require("Walnut/PriceBook")
local Shape=require("Walnut/Shape")
local Data=require("Walnut/Data")
local P=require("Walnut/Renderer")
local Stage=require("Walnut/StageWidget")
local text,button=P.text,P.button
local white,gold,jade,soft=P.white,P.gold,P.jade,P.soft

local Care=require("Walnut/Care")
local names={[0]="品种","棱形","对称","筋纹","桩型","肚形","尖型","底座","尺寸","瑕疵","棱厚",
    "成熟","树源","皮质","骨质","油性","底色","盘玩","修整"}
local anatomy={{1,10,3},{2,4,5,6},{7,8,9}}
local material={{12,11},{13,14,15},{16,17,18}}
local pages={"品种","外形","料质","试配","悬赏"}
local function factor(i,t)
    if i==8 then return P.money(t.k).." 金" end
    if (i==1 or i>=12 and i<=15) and t.k>1 then return string.format("+%.0f%%",(t.k-1)*100) end
    return "×"..string.format("%.3f",t.k):gsub("0+$",""):gsub("%.$","")
end

local observations={{4,"桩与肚","shape"},{6,"看核尖","apex"},{7,"看底脐","foot"},{3,"看筋纹","skin"},{10,"看棱边"}}
local function details(m,p,v,base,h)
    local w=m.w
    text(195,base+54,v.origin.."  ·  "..p.summary,15,gold,nil,"bold",364)
    text(195,base+79,string.format("边宽 %.1f    肚宽 %.1f    桩高 %.1f mm",w.edge,w.belly,w.height),14,white,nil,"bold",357)
    local gap=(h-base-192)/5
    for j,q in ipairs(observations) do
        local y=base+99+(j-1)*gap
        local active=m.detail==q[1] and not m.manual and not m.spin
        local hint=p[q[3]] or (m.tags[10].name.." · "..m.tags[10].why)
        P.fill(10,y,370,gap-5,active and 0xF3CA81 or 0x173A39,251,6)
        text(19,y+(gap-5)/2,q[2],14,active and 0x49280F or gold,"l","bold",48)
        text(73,y+(gap-5)/2,hint,14,active and 0x49280F or white,"l",nil,296)
        P.hit("study"..q[1],10,y,370,gap-5,"study",q[1])
    end
    text(195,h-75,"点上方条目转看典型部位，拖动可自由观察",13,soft,nil,nil,360)
    text(195,h-50,string.format("试搭边宽 %g–%g mm   ·   满包浆 ×%.2f",p.size[1]/10,p.size[3]/10,v.patinaBonus),14,jade,nil,"bold",361)
    text(195,h-25,v.patinaDesc,14,white,nil,nil,355)
end

local function pricing(m,base,h)
    local notes=Prices.notes[m.variety]
    local step=(h-base-97)/13
    local function y(row) return base+42+row*step end
    local tableInfo=Prices.tables[m.sheet]
    if tableInfo then
        text(195,y(.8),tableInfo.title,16,gold,nil,"bold",360)
        text(20,y(1.92),"以"..tableInfo.unit.."为基准",13,soft,"l",nil,163)
        text(255,y(1.92),"元 / 对",13,soft,"r")
        text(365,y(1.92),"相对倍数",13,soft,"r")
        local pitch=math.min(46,9.25*step/#tableInfo.rows)
        for j,row in ipairs(tableInfo.rows) do
            local at=y(2.52)+pitch*(j-.5)
            local name=type(row[1])=="number" and row[1].." mm" or row[1]
            P.fill(12,at-pitch*.46,366,pitch*.92,j%2==0 and 0x13302F or 0x1B403B,250,4)
            text(21,at,name,14,white,"l","bold",154)
            text(255,at,string.format("%.2f",row[2]),14,gold,"r","bold",84)
            text(365,at,string.format("%.2f×",row[2]/tableInfo.ref),14,jade,"r","bold",90)
        end
        text(195,y(12.42),tableInfo.note,13,soft,nil,nil,365)
    else
        text(195,y(1),"白茬估价  "..P.money(m.value).." 金币",22,gold,nil,"bold",360)
        local mult=Shape.multiplier(m.tags)
        text(195,y(2.15),string.format("边宽 %.1f mm　底价 %d × 综合系数 %.4f",m.w.edge,m.tags[8].k,mult),15,white,nil,"bold",364)
        text(195,y(3.1),m.tags[8].why.." · 棱形与料质加成相加，折价相乘",13,soft,nil,nil,352)
        P.fill(10,y(3.9),370,step*3.6,0x173A39,252,7)
        text(24,y(4.65),notes[1].."怎么挑",16,jade,"l","bold",341)
        for i=2,3 do text(24,y(3.8+i),notes[i],14,white,"l",nil,342) end
        text(18,y(8.5),notes[4],16,gold,"l","bold",354)
        for i=5,6 do text(18,y(4.7+i),notes[i],14,white,"l",nil,354) end
        text(195,y(12.15),"对价仅供比较，不按人民币折算游戏金币",13,soft,nil,nil,360)
    end
    local pitch=375/(#Prices.tables+1)
    button("priceNotes",10,h-47,pitch-5,37,"本品种",not tableInfo and "gold" or "ink","sheet",0,14)
    for j,sheet in ipairs(Prices.tables) do
        button("sheet"..j,10+j*pitch,h-47,pitch-5,37,sheet.name,m.sheet==j and "gold" or "ink","sheet",j,14)
    end
end

local function pairView(g,y,h)
    local m=g.mix
    if not g.hold then
        text(195,y+29,"用当前核桃找一颗搭档",19,gold,nil,"bold")
        text(195,y+65,"固定甲后，改外形、料质或盘色来试搭乙。",14,white,nil,nil,354)
        text(195,y+95,"同品种、同棱数，三围和克重越接近越好。",14,soft,nil,nil,354)
        text(195,y+125,"试搭只看估价，不消耗藏品或配对卡。",14,soft)
        button("hold",44,h-74,302,51,"固定甲，复制为乙","gold",nil,nil,17)
        return
    end
    local gap=(h-y-62)/6
    local a,b=g.hold,m.w
    local pair=g.pair
    text(195,y+gap*.47,pair and (pair.grade.."  ·  "..string.format("%.1f%%",g.pct)) or g.reason,16,pair and jade or P.red,nil,"bold",362)
    for i,w in ipairs({a,b}) do
        local x=i==1 and 11 or 198
        P.fill(x,y+gap,181,gap*3.15,0x173A39,250,6)
        text(x+90,y+gap*1.55,(i==1 and "甲  " or "乙  ")..Data.varieties[w.type].short.."  "..P.money(Care.appraise(w)),15,i==1 and gold or jade,nil,"bold",168)
        text(x+90,y+gap*2.43,string.format("%.1f × %.1f × %.1f mm",w.edge,w.belly,w.height),13,white,nil,nil,166)
        text(x+90,y+gap*3.38,string.format("%.1f g · ",w.weight)..Shape.edgeTrait(w).name.." · "..Care.stages[Care.stage(w)],13,soft,nil,nil,168)
    end
    text(195,y+gap*4.77,pair and ("白茬合价 "..P.money(pair.value).."  ·  盘玩 ×"..Care.valueMult(pair)) or "换一只同品种、棱形相合的核桃再试",14,white,nil,nil,357)
    local faces=g.dims and g.dims[5].differences
    local hint=faces and #faces>0 and ("两只不同处 · "..table.concat(faces,"、")) or "外形和料质页修改乙，互换后可调整甲"
    text(195,y+gap*5.62,hint,13,soft,nil,nil,345)
    button("swap",11,h-54,115,42,"互换甲乙","jade",nil,nil,15)
    button("changeB",137,h-54,115,42,"修改乙","gold","tab",1,15)
    button("release",263,h-54,115,42,"取消试配","dark",nil,nil,15)
end
local function contractView(m,y,h)
    local gap=(h-y-64)/6
    text(195,y+gap*.47,Data.varieties[m.variety].short.." · 藏家寻配",17,gold,nil,"bold")
    for j,check in ipairs(m.checks) do
        local top=y+gap*j
        P.fill(11,top,368,gap-4,0x173A39,248,6)
        text(23,top+gap*.45,check[1],14,white,"l","bold",267)
        text(366,top+gap*.45,check[2] and "符合" or "未达到",14,check[2] and jade or P.red,"r","bold",74)
    end
    text(195,y+gap*5.46,"自己开出后当场卖，按白茬价两倍收购，不叠加盘玩",13,soft,nil,nil,362)
    button("contractExample",11,h-54,178,42,"试搭悬赏样本","gold",nil,nil,15)
    button("work",202,h-54,177,42,"调整料质","jade","tab",2,15)
end
return function(app)
    local g,h=app.guide,app.h
    local base=Stage.layout(h)
    local m=g.mix
    local w=m.w
    local d=m.detail
    local gap=h-base
    local vInfo=Data.varieties[m.variety]
    local profile=Guide.profiles[m.variety]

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
    if m.tab~=3 or not g.hold then
        P.arrow("prev",26,base-104,"kindPrev")
        P.arrow("next",364,base-104,"kindNext")
    end
    if g.mine and not (m.tab==3 and g.hold) then
        button("switchBase",274,base-39,105,34,m.fromItem and not m.copy and "用标准样本" or g.dealer and "用摊上这颗" or "用我的核桃","ink",nil,nil,13)
    end

    P.plaque(10,base+1,188,35,"ink")
    local grade=w.ripe==0 and w.ribs==2 and not w.shortRib and w.defect==0 and m.tags[2].name.."·"..Guide.label(m,6,m.picks[6]) or Data.grade(w)
    local sheet=m.prices and Prices.tables[m.sheet]
    text(104,base+18,sheet and ("行情对照 · "..sheet.name) or Data.title(w).." · "..grade,15,gold,nil,"bold",175)
    button("info",204,base+1,82,35,m.info and "回试搭" or "看特征",m.info and "gold" or "jade",nil,nil,14)
    button("prices",292,base+1,87,35,m.prices and "返回" or "估价依据",m.prices and "gold" or "jade",nil,nil,14)
    if m.prices then pricing(m,base,h) return end
    if m.info then details(m,profile,vInfo,base,h) return end
    local title=(g.hold and "乙估价  " or "单只估价  ")..P.money(m.live).." 金币"
    local subInfo=m.delta==0 and "与起始样本同价" or "比起始样本  "..P.signed(m.delta).." 金币"
    if m.tab==0 then
        subInfo=m.preset and m.preset~=2 and (Guide.presets[m.preset].."  ·  "..m.quality) or profile.summary
        if m.fromItem or w.repair>1 then subInfo=m.quality.."  ·  "..Care.label(w) end
        if m.adapted then subInfo="旧果按相近样本试搭，原价 "..P.money(m.source.value).." 金币" end
    elseif m.tab==2 then
        subInfo=string.format("白茬 %s  ·  盘玩 ×%.2f  ·  %.1f g",P.money(m.value),Care.valueMult(w),w.weight)
        if w.ripe>0 then subInfo=m.tags[11].name.."  ·  "..string.format("%.1f g",w.weight).."  ·  "..(m.value>0 and "保留标本残值" or "无残值") end
    elseif m.tab==3 and g.hold then
        title=g.pair and ("对子估价  "..P.money(g.pairPrice).." 金币") or "尚未配成"
        subInfo="左甲  ·  右乙    试配不写入仓库"
    elseif m.tab==4 then
        title=m.bounty>0 and ("藏家出价  "..P.money(m.bounty).." 金币") or "尚未达到悬赏条件"
        subInfo="白茬价  "..P.money(m.value).."  ·  当场收购 ×2"
    end
    text(195,base+54,title,21,gold,nil,"bold",365,255,true)
    text(195,base+79,subInfo,13.5,soft,nil,"bold",367)
    for j,name in ipairs(pages) do
        button("tab"..(j-1),10+(j-1)*75,base+96,70,36,name,m.tab==j-1 and "gold" or "ink","tab",j-1,15)
    end
    local top=base+142
    if m.tab==3 then pairView(g,top,h) return end
    if m.tab==4 then contractView(m,top,h) return end
    if m.tab==0 then
        local prices=Guide.presetPrices(w.type)
        for i,name in ipairs(Guide.presets) do
            local x=10+(i-1)*75
            local on=m.preset==i
            P.plaque(x,top,70,47,on and "gold" or "jade",6)
            text(x+35,top+14,name,14,on and 0x3E210D or white,nil,"bold",62)
            text(x+35,top+33,P.money(prices[i]),13,on and 0x663217 or gold,nil,"bold",60)
            P.hit("preset"..i,x,top,70,47,"preset",i)
        end
        top=top+56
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
            text(cx,y+(ch-5)*.74,v.origin,11,on and 0x6E3B16 or soft,nil,nil,cw-10)
            P.hit("pickVariety"..idx,x,y,cw-5,ch-5,"pickVariety",idx)
        end
    else
        local row=math.min(45,(gap-279)/3)
        for line,list in ipairs(m.tab==1 and anatomy or material) do
            local col=375/#list
            for j,i in ipairs(list) do
                local x,y,width=10+(j-1)*col,top+(line-1)*row,col-5
                local on=i==d
                P.fill(x,y,width,row-5,on and 0xF3CA81 or 0x173A39,251,5)
                text(x+7,y+(row-5)/2,names[i],12,on and 0x734321 or soft,"l",nil,27)
                local label=i==8 and string.format("%.1f mm",w.edge) or Guide.label(m,i,m.picks[i])
                text(x+width-7,y+(row-5)/2,label,15,on and 0x3E210D or white,"r","bold",width-40)
                if m.picks[i]~=m.initial[i] then P.circle(x+5,y+5,2.3,on and 0xAB4922 or jade) end
                P.hit("category"..i,x,y,width,row-4,"category",i)
            end
        end
        top=top+row*3
        local ht=(h-top-41)/2
        local hint=(m.tags[d] or Guide.options(w,d)[m.picks[d]]).why
        if d==8 then hint=string.format("%s试搭边宽  %g–%g mm",vInfo.short,profile.size[1]/10,profile.size[3]/10)
        elseif d==11 and w.type==12 and m.picks[d]==2 then hint="夹生铁核须满 45 mm 且无致命伤才留标本价。"
        elseif d==1 and w.type==12 then hint="铁核多棱较常见，匀称加价，不另奖棱数。"
        elseif d==1 and w.type==10 then hint="盘山系较易出三棱，三道通底且均分才算正奔。"
        elseif d==1 and #profile.ribs==1 then hint="本款只试搭双棱，重点看尺寸、皮质和骨质。"
        elseif d==1 and m.picks[d]==1 then hint="双棱是常见形态，多棱属于少见异形。"
        elseif d==3 then hint=profile.skin
        elseif d==6 then hint=profile.apex
        elseif d==7 then hint=profile.foot
        elseif d==4 then hint=string.format("桩高 %.1f mm，占边宽的 %.1f%%",w.height,w.height/w.edge*100)
        elseif d==5 then hint=string.format("肚宽 %.1f mm，占边宽的 %.1f%%",w.belly,w.belly/w.edge*100) end
        text(195,top+12,hint,13.5,white,nil,nil,366)
        top=top+30
        if d==8 then
            text(195,top+ht*.43,string.format("边宽 %.1f mm   ·   底价 %s 金币",w.edge,P.money(m.tags[d].k)),17,gold,nil,"bold",350)
            for i,amount in ipairs(Guide.steps) do
                local change=math.max(profile.size[1]-m.picks[8],math.min(profile.size[3]-m.picks[8],amount))
                local locked=change==0
                button("option"..i,11+93*(i-1),top+ht,88,ht-5,(amount>0 and "+" or "")..string.format("%g",(locked and amount or change)/10),
                    locked and "dull" or amount>0 and "jade" or "dark","option",i,17)
            end
        else
            local options=Guide.options(w,d)
            local ids=profile.options[d]
            local cols=#ids==4 and 2 or math.min(#ids,3)
            local width=372/cols
            for j,i in ipairs(ids) do
                local t=options[i]
                local on=i==m.picks[d]
                local x=11+(j-1)%cols*width
                local y=top+math.floor((j-1)/cols)*ht
                local tall=#ids<=3
                local height=(tall and 2 or 1)*ht-5
                local fixed=#ids==1
                local amount=factor(d,t)
                if d==18 then
                    local k=Shape.repairFactor(m.tags,i)
                    amount=k<1 and string.format("去溢价 ×%.3f",k) or (i==1 and "按原貌计价" or "本项无溢价")
                elseif Shape.repairedPart(w,d) and t.k>1 then amount="修整后 ×1" end
                if d==11 and i==2 and Shape.specimenEligible({type=w.type,ripe=1,defect=w.defect,ribs=w.ribs,shortRib=w.shortRib,edge=w.edge}) then amount="×0.12" end
                if d==16 then amount=({"偏浅","适中","偏深"})[i] end
                if d==17 then amount=string.format("×%.2f",Care.valueMult({type=w.type,value=w.value,ridge=Shape.progress[i],furrow=Shape.progress[i]})) end
                P.plaque(x,y,width-5,height,fixed and "ink" or on and "gold" or "dark")
                local cx=x+(width-5)*.5
                text(cx,y+height*(tall and .36 or .32),Guide.label(m,d,i),tall and 18 or 15,on and not fixed and 0x40220C or white,nil,"bold",width-17)
                text(cx,y+height*(tall and .69 or .73),(fixed and "本款固定  ·  " or "")..amount,tall and 15 or 12,on and not fixed and 0x663217 or gold,nil,"bold",width-17)
                if not fixed then P.hit("option"..i,x,y,width-5,height,"option",i) end
            end
        end
    end
end
