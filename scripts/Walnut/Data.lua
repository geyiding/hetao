-- 价格为游戏内摊市报价。三围为干果边、肚、高，单位毫米。
local D = {}
local abs, floor, max, min = math.abs, math.floor, math.max, math.min
D.varieties = {
    {name="白狮子头", short="白狮子", origin="河北涞水",price=72, edge=40.8,pile=.87, risk=.21, note="矮桩宽边讨喜，尖上容易泛黄"},
    {name="磨盘狮子头",short="磨盘", origin="北京门头沟",price=118,edge=41.5,pile=.84, risk=.19, note="闷尖矮桩，看着大也得防厚皮"},
    {name="闷尖老官帽",short="老官帽",origin="天津蓟州",price=188,edge=42.4,pile=.99, risk=.27, note="宽边撑得开，桩越矮越难得"},
    {name="老树四座楼",short="四座楼",origin="河北涞水",price=286,edge=42.8,pile=.91, risk=.27, note="看底座舒不舒展，大尺寸好找买家"},
    {name="南疆石狮子头",short="南疆石",origin="河北涿鹿",price=460,edge=42,pile=.92, risk=.36, note="骨质瓷实才压手，防厚皮和阴皮"},
    {name="深山马老四",short="马老四",origin="燕山深处",price=738,edge=42.6,pile=.98, risk=.44, note="鼓棱多出异形，野果暗伤也多"},
}
D.perks={
    {name="熟客价",desc="以后每颗青皮便宜一成"},
    {name="好口才",desc="开窗转手时，摊主多出两成"},
    {name="老行家",desc="选果时能多看一条内里的线索"},
    {name="牵红线",desc="之后配成的对子再涨两成"},
    {name="留后手",desc="以后剥完至少值买价的四成"},
    {name="追大货",desc="剥完值三倍以上，再涨三成"},
}
D.events={
    {name="开市",desc="挑青皮，开窗后能卖也能继续剥"},
    {name="老树专场",desc="这批青皮更容易开出三棱、四棱"},
    {name="雨后到货",desc="青皮打了折，也更容易出阴皮"},
    {name="大户收果",desc="边宽满 45 毫米，完好单只多卖三成"},
    {name="抢青皮",desc="这摊的开窗回收价比平时高两成"},
    {name="同树一筐",desc="这筐同品种，挑一颗给手里的配对"},
}
D.faults={"背面阴皮","背面暗裂","黄尖","虫眼"}
D.patterns={"流水纹","疙瘩纹","密纹","龙筋纹"}
function D.rand(s)
    s.seed=s.seed*48271%2147483647
    return s.seed/2147483647
end
local function range(s,a,b) return a+(b-a)*D.rand(s) end
local function int(s,a,b) return floor(range(s,a,b+1)) end
local function tenth(x) return floor(x*10+.5)*.1 end
local function round(x) return floor(x+.5) end
local function chance(s,p) return D.rand(s)<p end
local function clamp(x,lo,hi) return min(hi,max(lo,x)) end
function D.title(w) return D.varieties[w.type].name end
function D.tipRibs(w) return w.shortRib and 3 or w.ribs end
function D.grade(w)
    if w.defect>0 then return D.faults[w.defect] end
    if w.shortRib then return "两棱半" end
    if w.ribs==4 then return "四棱奇珍" end
    if w.ribs==3 then return "三棱异形" end
    return w.grade
end
function D.validForPair(w) return w and not w.b and (w.defect==0 or w.defect==3) end
-- The cut exposes the blossom end only. Derive the description even for an
-- existing run, which may still contain the previous side-window text.
function D.tipClue(w)
    local ribs=({"","两道棱","三道棱","四道棱"})[D.tipRibs(w)]
    if w.defect==3 then return ribs.."，尖上有一块发黄" end
    if D.tipRibs(w)>2 then return "尖上露出"..ribs.."，像是异形" end
    return "尖色匀净，露出两道主棱"
end
function D.reason(w)
    if w.defect>0 then return ({"墨斑吃进沟底，背面失色","暗裂穿过主棱，品相大打折扣","尖部色浅，压了些价","虫眼蛀进壳里，几乎没人要"})[w.defect] end
    if w.shortRib then return "第三道棱断在半腰，算不上整三棱" end
    if w.ribs>2 then return w.ribs.." 条主棱，异形完好难得一见" end
    return w.why
end
-- Green flags are statistical evidence, never a reroll. The inside, the offer and the price
-- are all fixed when this basket arrives. Reopening a save or looking from another angle is safe.
function D.fruit(s,typ,band,finished)
    local v=D.varieties[typ]
    local high=band==3
    local level=floor(s.opened/4)
    local event=finished and 0 or s.event
    local scale=band==1 and 1 or band==2 and 1+level*.21 or 1+level*.66
    local nominal=v.price*scale
    local w={type=typ,seed=int(s,1,98000),band=band}
    local heavy=chance(s,.44)
    local marks=chance(s,.31)
    local bulge=chance(s,.24)
    local thick=chance(s,heavy and .17 or .33)
    local edgeRoll=range(s,-3.7,3.9)+range(s,-1.6,1.6)+(heavy and .55 or -.16)
    local edge=v.edge+edgeRoll-(thick and 1.35 or 0)
    local form=range(s,-.066,.070)
    w.edge=tenth(edge)
    w.belly=tenth(edge*range(s,.90,1.005))
    w.height=tenth(edge*(v.pile+form))
    w.weight=tenth((edge/42)^3*range(s,13.8,17.2)+(heavy and 1 or 0))
    w.outer=tenth(edge+range(s,10,14)+(thick and 5.2 or 0))
    w.grams=round((w.outer/55)^3*range(s,55,63)+(heavy and 6 or -2))
    w.form=clamp(.98+form+(v.pile-.92)*.4,.88,1.11)
    w.tint=range(s,.17,.86)
    w.spots=marks and .96 or range(s,.07,.4)
    w.tone=range(s,.1,.87)
    w.pattern=int(s,1,4)
    local risk=clamp(v.risk+(marks and .18 or -.065)+(event==3 and .095 or 0)+(heavy and -.04 or .02),.08,.78)
    if chance(s,risk) then
        local roll=D.rand(s)
        w.defect=roll<.35 and 1 or roll<.61 and 2 or roll<.86 and 3 or 4
    else w.defect=0 end
    local rare=(high and .046 or .016)+(bulge and .08 or 0)+(event==2 and .065 or 0)
    w.ribs=chance(s,rare) and (chance(s,.18) and 4 or 3) or 2
    -- A partial third rib can be mistaken for a full one through the small opening.
    -- This draw uses the specimen seed, leaving the existing market sequence intact.
    if not finished and w.ribs==2 and w.defect==0 and w.seed%41==0 then w.shortRib=true end
    local quality=D.rand(s)+.022*(edge-v.edge)+(heavy and .027 or -.012)
    local multiple
    if quality<.29 then
        w.grade="普品" w.why=thick and "厚皮藏小核，实际尺寸吃亏" or "纹浅肉少，桩形普通"
        multiple=range(s,.36,.73)
    elseif quality<.68 then
        w.grade="正品" w.why="主棱周正，皮色匀净"
        multiple=range(s,.83,1.19)
    elseif quality<.91 then
        w.grade="上品" w.why=form<0 and "桩矮肚饱，主棱宽厚" or "骨质扎实，两肩饱满"
        multiple=range(s,1.34,2.08)
    elseif quality<1.005 then
        w.grade="精品" w.why="沟深肉厚，满尖满底"
        multiple=range(s,2.35,high and 4.7 or 3.3)
    else
        w.grade="藏家级" w.why="大尺寸配上好皮质，藏家抢着收"
        multiple=range(s,high and 5.3 or 3.1,high and 8.2 or 4.5)
    end
    local damage=({.16,.10,.64,.065})[w.defect] or 1
    if w.ribs>2 then multiple=max(multiple,1.08)*(w.ribs==4 and 6.0 or 3.25) end
    if event==4 and edge>=45 and w.defect==0 then multiple=multiple*1.3 end
    local sticker=nominal*range(s,.89,1.13)*(marks and .93 or 1)*(heavy and 1.045 or 1)*(bulge and 1.06 or 1)
    w.cost=round(sticker*(event==3 and .85 or 1)*(s.perks[1] and .9 or 1))
    w.value=max(3,round(nominal*multiple*damage))
    w.clue=(heavy and "压手" or "偏轻").."，"..(bulge and "侧面鼓棱" or form<0 and "底宽桩矮" or "两肩饱满")
    w.skin=marks and "皮上有黑斑" or thick and "果皮发硬" or w.tint>.56 and "黄绿熟皮" or "青皮紧实"
    w.insight=(thick and "皮厚，内核可能偏小" or marks and "斑在背面，提防阴皮" or D.tipRibs(w)>2 and "侧棱走向少见" or heavy and "骨质有分量" or "肚量偏小")
    -- The offer is fixed before the cut. Only the tip is exposed.
    local signal=.62*min(2.8,multiple)+range(s,-.44,.49)+(w.defect==3 and -.2 or 0)
    if D.tipRibs(w)>2 then signal=max(signal,1.12)+.42 end
    w.chase=chance(s,.17)
    w.bid=round(nominal*clamp(.45+.44*signal,.34,1.86)*(w.chase and 1.48 or 1)*(event==5 and 1.2 or 1)*(s.perks[2] and 1.2 or 1))
    if not finished then
        if s.perks[5] then w.value=max(w.value,round(w.cost*.4)) end
        if s.perks[6] and w.value>=3*w.cost then w.value=round(w.value*1.3) end
    end
    return w
end
function D.basket(s)
    local event=s.opened==0 and 1 or int(s,1,5)
    local candidate
    for i=#s.bag,1,-1 do if D.validForPair(s.bag[i]) then candidate=s.bag[i] break end end
    if candidate and s.cash>1.1*D.varieties[candidate.type].price and chance(s,.17) then event=6 end
    s.event=event
    local ids={int(s,1,2),int(s,3,4),int(s,5,6)}
    local a={}
    for i=1,3 do
        local typ=event==6 and candidate.type or ids[i]
        a[i]=D.fruit(s,typ,i)
        if event==6 then
            local factor=({.72,1,1.44})[i]
            for _,key in ipairs({"cost","value","bid"}) do a[i][key]=round(a[i][key]*factor) end
        end
    end
    -- There is always an accessible low-stakes offer while the player has at least 60.
    if a[1].cost>s.cash and s.cash>=60 then
        a[1]=D.fruit(s,1,1)
        if event==6 then s.event=1 end
        a[1].cost=min(a[1].cost,s.cash)
    end
    return a
end
function D.pair(a,b,perks)
    if not a or not b or a==b or a.b or b.b then return nil,"先挑两颗单只" end
    if a.retail and b.retail then return nil,"至少要有一颗自己开的核桃" end
    if a.type~=b.type then return nil,"品种不同" end
    if a.ribs~=b.ribs or (a.shortRib or false)~=(b.shortRib or false) then return nil,"棱数不同" end
    if not D.validForPair(a) or not D.validForPair(b) then return nil,"有硬伤，不能配对" end
    local de,db,dh,dw=abs(a.edge-b.edge),abs(a.belly-b.belly),abs(a.height-b.height),abs(a.weight-b.weight)
    local diff=de+db+dh
    if de>1.81 or db>2.21 or dh>2.21 or diff>4.21 or dw>3.21 then return nil,"尺寸或分量相差太大" end
    local match=a.pattern==b.pattern and abs(a.tone-b.tone)<.24
    local grade,mult="顺手对",1.40
    if diff<2.41 and max(de,db,dh)<1.01 and dw<2.01 then grade,mult="上品佳配",2.02 end
    if diff<1.31 and max(de,db,dh)<.61 and dw<1.21 and match then grade,mult="六面精配",3.15 end
    if a.ribs>2 then mult=mult+.5 end
    if perks[4] then mult=mult*1.2 end
    local sum=a.value+b.value
    return {a=a,b=b,grade=grade,mult=mult,value=round(sum*mult),cost=a.cost+b.cost,gain=round(sum*mult)-sum}
end
-- Finished singles have a dealer spread. Only a match with a player's own single earns a premium.
function D.shop(s)
    local list,candidates={},{}
    for _,w in ipairs(s.bag) do if D.validForPair(w) and not w.retail then candidates[#candidates+1]=w end end
    local target=candidates[#candidates]
    for i=1,3 do
        local a=target and (i==2 and target or candidates[int(s,1,#candidates)])
        local use=a and (i==2 or chance(s,.38))
        local w=D.fruit(s,use and a.type or int(s,1,6),1,true)
        w.retail=true
        if use and (i==2 and (not s.taughtPair or chance(s,.26)) or chance(s,.09)) then
            local spread=not s.taughtPair and 1.18 or range(s,.48,2.35)
            for _,key in ipairs({"edge","height","belly","weight"}) do w[key]=tenth(a[key]+range(s,-spread,spread)) end
            w.ribs,w.defect,w.shortRib=a.ribs,0,a.shortRib
            if chance(s,.63) then w.pattern,w.tone=a.pattern,clamp(a.tone+range(s,-.15,.15),0,1) end
            w.value=round(clamp(a.value*range(s,.63,1.12),D.varieties[a.type].price*.48,D.varieties[a.type].price*3.2))
            w.grade,w.why="好品","皮色干净，三围周正"
            s.taughtPair=true
        elseif w.defect~=0 then
            w.defect,w.grade,w.value=0,"正品",round(D.varieties[w.type].price*range(s,.81,1.27))
        end
        w.cost=round(w.value*(chance(s,.024) and .96 or range(s,1.19,1.55)))
        list[#list+1]=w
    end
    return list
end
return D