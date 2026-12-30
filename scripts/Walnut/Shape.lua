-- One tariff for every new single. No hidden rolls, stem price, or
-- slot bonuses after the visible traits have been evaluated. Factors are game rules.
local S={}
local Prices=require("Walnut/PriceBook")
local profiles=require("Walnut/GuideProfiles")
local floor=math.floor
local function t(name,factor,why,face)
    return {name=name,k=factor,why=why,face=face or 1}
end
S.rib={
    t("双棱",1,"从尖到脐有两条完整主棱，是常见的基础形。",3),
    t("两棱半",.8,"第三道棱只到半腰，不能按贯通的三棱算。",3),
    t("偏三棱",3.2,"三棱都通底，但三个夹角大小不同。",3),
    t("正奔三棱",12,"三条主棱贯通，俯看从核尖约 120° 均分。",3),
    t("偏四棱",6,"四棱通底，但开角不匀，四瓣大小不同。",3),
    t("十字四棱",32,"四棱通底，俯看近直角均分，四瓣匀称。",3)}
S.frame={t("偏肩",.63,"尖偏向一侧，两肩一高一低。"),t("平肩",1,"左右肩高接近，尖略偏离底脐。"),t("板正",1.65,"尖和底脐基本在一条中线上，两肩齐平。")}
-- Iron walnuts regularly occur with extra ribs. Reward geometry once,
-- at the existing symmetry premium, without the rare-mahetao multiplier.
local ironRibs={
    S.rib[1],S.rib[2],
    t("偏三棱",1,"三棱在铁核桃中也能见到，偏棱不另加价。",3),
    t("正奔三棱",S.frame[3].k,"三道棱夹角均匀，只计分布匀称的加成。",3),
    t("偏四棱",1,"四棱开角不匀，不按稀有麻核桃加价。",3),
    t("十字四棱",S.frame[3].k,"四瓣匀称，只计分布匀称的加成。",3)}
function S.rareRibs(w)
    return w.type~=12 and (w.ribs or 2)>2
end
S.tip={t("高尖",.88,"核尖高出两肩，轮廓收成尖顶。"),t("圆尖",1,"核尖圆缓，略高于两肩。"),t("闷尖",1.38,"尖头短，藏在两边鼓起的肩膀之间。")}
S.base={t("圆底",.88,"底部弧度大，底脐周围收得快。",4),t("凹底",1,"脐眼内收，周围留有一圈底座。",4),t("大平底",1.31,"底座向两边铺开，侧看底缘宽平。",4)}
S.grain={t("流水纹",1.05,"纹沟连成弯曲长线，像顺势流动的水。"),t("疙瘩纹",1.12,"纹肉一团团隆起，形成分明的块状纹。"),t("密细纹",.88,"沟纹间距小，凸筋细而密。"),t("大粗筋",1.75,"纹肉成条，筋宽肉厚，沟与沟之间隆起明显。")}
S.pile={t("高桩",.86,"高度超过边宽的 97%，侧面偏高。",2),t("中桩",1,"高度在边宽的 89% 到 97% 之间。",2),t("矮桩",1.42,"高度低于边宽的 89%，横宽竖矮。",2)}
S.belly={t("瘪肚",.73,"肚宽不足边宽的 94%，侧面收窄。",2),t("饱肚",1.08,"肚宽达到边宽的 94%，侧面鼓起。",2),t("圆肚",1.51,"肚宽达到边宽的 98%，侧面圆润。",2)}
-- These are small game adjustments, not real-world market quotations.
-- The hat's naturally thin flanges are characteristic, not a fault.
local function edge(name,k,why,spread)
    local tag=t(name,k,why,3)
    tag.spread=spread
    return tag
end
S.thickness={
    edge("薄棱",.96,"主棱偏薄，棱线窄而清楚。",-.34),
    edge("中棱",1,"主棱厚薄适中，各道棱宽窄相近。",0),
    edge("厚棱",1.06,"主棱宽厚饱满，各道棱匀称。",.36),
    edge("厚薄不均",.90,"同一颗上有粗有细，棱边不匀会压价。",2)}
local hat={
    edge("薄棱合型",1,"帽形核桃的薄边舒展，合乎品种特征。",-.34),
    S.thickness[2],
    edge("厚棱匀称",1.02,"帽形核桃看边形，厚实匀称略加价。",.36),
    S.thickness[4]}
function S.edges(w) return (w.type==3 or w.type==10) and hat or S.thickness end
function S.edgeCode(w)
    if w.previewThickness then return w.previewThickness end
    local n=floor((w.shapeSeed or w.seed or 0)/450)%10
    if w.tree then
        local edges=profiles[w.type].edges
        return edges[n==9 and #edges or n% (#edges-1)+1]
    end
    return n<4 and 2 or n<6 and 1 or n<9 and 3 or 4
end
function S.edgeTrait(w) return S.edges(w)[S.edgeCode(w)] end
S.flaw={t("无硬伤",1,"没见阴皮、裂、黄尖或虫眼，按原价算。"),
    t("阴皮",.16,"背面有成片深色斑块。",5),t("暗裂",.10,"背面细裂穿过主棱。",5),
    t("黄尖",.64,"核尖发浅，与周围的颜色不同。",3),t("虫眼",.065,"背面可见孔洞，壳体受损。",5)}
S.maturity={
    t("熟透",1,"果实成熟，按实际皮质、骨质和油性估价。"),
    t("夹生废果",0,"夹生且未达到标本条件，无残值。"),
    t("空壳糠籽",0,"核内发空，分量轻，无法出售。"),
    t("夹生标本",.12,"虽未熟透难盘，但属45mm+大果或罕见通底多棱，留有少量标本残值。"),
}
-- Provenance is recorded by the stall. It cannot be read from shell colour.
-- These grades are simulation rules, not quotations for a real tree.
local trees={
    t("普通嫁接",1,"普通果园批次，树源写在摊位凭据上。"),
    t("优选嫁接",1.4,"选育果园的分级批次，仍要看单果品相。"),
    t("一代嫁接",2.2,"有接穗来源记录，保留母树的部分特征。"),
    t("原树果",4,"原树采收有记录，不能只凭外形认定。")}
local wild={
    t("山采",1,"山场混收，未逐株记录。"),t("选采",1.4,"分区筛选的山场批次。"),
    t("老树采",2.2,"记录了老树所在的山场。"),t("单株留档",4,"单株采收，树号和批次可查。")}
local heritage={trees[1],trees[2],trees[3],
    t("老系留档",trees[4].k,"留有接穗谱系与采收记录，不指已毁母树的新果。")}
local repairs={
    t("原生无修",1,"保留天然尖、肩和底，瑕疵按实计价。"),
    t("修尖",1,"修过的核尖不计天然尖型溢价，黄尖仍计。",3),
    t("修底",1,"修过的底座不计天然底型溢价。",4),
    t("修肩",1,"修出的齐肩不计天然对称溢价。")}
local repairedPart={[2]=6,[3]=7,[4]=2}
function S.repairFactor(tags,code)
    local part=repairedPart[code]
    return part and 1/math.max(1,tags[part].k) or 1
end
function S.repairedPart(w,d)
    return repairedPart[w.repair or 1]==d
end
local skins={t("粗皮",.65,"孔隙明显，壳面偏干，擦开腹面辨认。"),
    t("细皮",1,"颗粒细匀，纹沟边缘清楚。"),t("瓷皮",1.6,"壳面细致，转动时能看到集中反光。"),
    t("油蜡皮",2.4,"光泽柔和，沟底也能看到温润的底色。")}
local bones={t("疏松",.6,"同尺寸分量偏轻，核壁疏松。"),t("瓷实",1,"骨质紧实，分量与三围相称。"),
    t("高密",1.8,"同尺寸更压手，不能只凭克重判断。")}
local oils={t("干涩",.75,"反光散，刷净后仍偏干。"),t("温润",1,"明暗过渡柔和，清理后显出底色。"),
    t("油足",1.5,"转动时亮带连贯，沟内也保留暖光。")}
local tones={t("浅黄",1,"浅黄底色，配对要看两只颜色是否接近。"),t("姜黄",1,"暖黄底色，盘玩后随品种走色。"),t("深褐",1,"底色较深，和阴皮斑块有区别。")}
local aging={t("白茬",1,"干燥白茬，按原价估算。"),t("走色",1,"盘刷进度 25%，底色渐深。"),
    t("挂瓷",1,"盘刷进度 55%，纹峰开始起光。"),t("润透",1,"盘刷进度 80%，光泽向沟底延伸。"),
    t("满包浆",1,"盘刷进度 100%，按本品种满包浆估价。")}
S.progress={0,250,550,800,1000}
S.tones={.19,.47,.82}
function S.weight(w)
    local volume=w.edge*w.height*w.belly/(42*39*40)
    local grams=({12.8,15.6,18.5})[w.bone or 2]
    local scale=w.ripe==2 and .62 or w.defect==4 and .80 or w.ripe==1 and .86 or 1
    return floor(volume*grams*scale*10+.5)/10
end
function S.dimension(typ,edge,d,code)
    local p=profiles[typ]
    local typical=code==p.options[d][1]
    local ratio=d==4 and (typical and p.height or ({1.035,.93,.85})[code])
        or (typical and p.depth or ({.915,.96,1})[code])
    return floor(edge*ratio*10+.5)/10
end
-- Unripe walnuts ONLY retain small specimen value if they pass a strict threshold:
-- no fatal flaw (yinpi/crack/wormhole) AND either through-to-base 3/4-rib OR edge >= 45.0mm.
function S.specimenEligible(w)
    if not w or (w.ripe or 0)~=1 then return false end
    local d=w.defect or 0
    if d==1 or d==2 or d==4 then return false end
    local throughMulti=S.rareRibs(w) and not w.shortRib
    return throughMulti or (w.edge or 0)>=45.0
end
function S.maturityTag(w)
    local ripe=w.ripe or 0
    if ripe==0 then return S.maturity[1] end
    if ripe==2 then return S.maturity[3] end
    return S.specimenEligible(w) and S.maturity[4] or S.maturity[2]
end
-- Legacy seed decoding only. Previously bought walnuts must retain the
-- same tip and base when opened in a newer version.
-- tips: 1=高尖,2=圆尖,3=闷尖 | bases: 1=圆底,2=凹底,3=大平底 | grains: 1=流水,2=疙瘩,3=密细,4=大粗筋
-- piles: 1=高桩,2=中桩,3=矮桩 | bellies: 1=瘪肚,2=饱肚,3=圆肚
S.varietyGenes={
    [1] ={piles={2,3},bellies={2,3},tips={2,3},bases={2,3},grains={1,2,4},pileSpan=.038,bMin=.935,bMax=1.000,def={pile=3,belly=2,tip=3,base=3,grain=1}}, -- 白狮子头
    [2] ={piles={2,3},bellies={2,3},tips={3,2},bases={3,2},grains={1,2,4},pileSpan=.035,bMin=.940,bMax=1.010,def={pile=3,belly=3,tip=3,base=3,grain=1}}, -- 磨盘狮子头
    [3] ={piles={1,2},bellies={1,2},tips={3,2},bases={2,3},grains={1,4,2},pileSpan=.038,bMin=.895,bMax=.968, def={pile=1,belly=2,tip=3,base=2,grain=1}}, -- 闷尖老官帽
    [4] ={piles={2,3},bellies={2,3},tips={2,3},bases={3,2},grains={4,2,1},pileSpan=.038,bMin=.935,bMax=1.002,def={pile=2,belly=2,tip=2,base=3,grain=4}}, -- 老树四座楼
    [5] ={piles={2,3},bellies={2,3},tips={1,2,3},bases={2,3},grains={2,4},pileSpan=.040,bMin=.930,bMax=.995, def={pile=2,belly=2,tip=2,base=2,grain=2}}, -- 南疆石狮子头
    [6] ={piles={1,2},bellies={1,2,3},tips={1,2},bases={1,2},grains={4,2,1},pileSpan=.046,bMin=.900,bMax=.990,def={pile=1,belly=2,tip=1,base=2,grain=4}}, -- 深山马老四
    [7] ={piles={1,2},bellies={1,2},tips={1,2},bases={1,2},grains={3,1,2},pileSpan=.035,bMin=.895,bMax=.962, def={pile=1,belly=2,tip=1,base=1,grain=3}}, -- 沈阳鸡心
    [8] ={piles={2,3},bellies={2,3},tips={2,3},bases={2,3},grains={3,2},  pileSpan=.034,bMin=.950,bMax=1.015,def={pile=3,belly=3,tip=2,base=2,grain=3}}, -- 满天星狮子头
    [9] ={piles={1,2},bellies={2,3},tips={1,2},bases={2,3},grains={4,2,1},pileSpan=.038,bMin=.930,bMax=.992, def={pile=2,belly=2,tip=1,base=3,grain=4}}, -- 麦穗虎头
    [10]={piles={1,2},bellies={1,2},tips={1,2},bases={2,1},grains={1,4,2},pileSpan=.036,bMin=.892,bMax=.965, def={pile=1,belly=2,tip=1,base=2,grain=1}}, -- 公子帽
    [11]={piles={3,2},bellies={2,3},tips={3,2},bases={3,2},grains={4,1,2},pileSpan=.030,bMin=.955,bMax=1.018,def={pile=3,belly=3,tip=3,base=3,grain=4}}, -- 秦闷狮子头
    [12]={piles={1,2},bellies={1,2},tips={1,2},bases={1,2},grains={2,3,4},pileSpan=.044,bMin=.900,bMax=.975, def={pile=2,belly=2,tip=1,base=1,grain=2}}, -- 野生铁核桃
}
function S.gene(typ)
    return S.varietyGenes[typ or 1] or S.varietyGenes[1]
end
function S.allows(typ,field,code)
    local list=profiles[typ][field]
    if not list then return true end
    for _,v in ipairs(list) do if v==code then return true end end
    return false
end
function S.codes(w)
    -- Free-build previews have explicit traits and never enter a save or a draw.
    if w.previewCodes then return table.unpack(w.previewCodes) end
    local id=w.shapeSeed or w.seed
    local g=w.tree and profiles[w.type] or S.gene(w.type)
    local upright=id%10
    local frame=upright<3 and 1 or upright<7 and 2 or 3
    local tip=g.tips[1+floor(id/10)%#g.tips]
    local base=g.bases[1+floor(id/30)%#g.bases]
    local regular=floor(id/90)%5<2
    local rib=w.shortRib and 2 or w.ribs==4 and (regular and 6 or 5)
        or w.ribs==3 and (regular and 4 or 3) or 1
    return rib,frame,tip,base
end
-- A cultivar's defining shape is never a generic defect. Don't assign a
-- premium to an out-of-profile trait just because another cultivar likes it.
-- Copy once per cultivar so UI and appraisal refer to identical tag objects.
local menus={}
for id,p in ipairs(profiles) do
    local menu={id==12 and ironRibs or S.rib,S.frame,S.grain,S.pile,S.belly,S.tip,S.base,false,S.flaw,S.edges({type=id})}
    menu[11]={S.maturity[1],t("夹生",0,"夹生仅在无致命伤且够大或多棱通底时有残值。"),S.maturity[3]}
    menu[12]=id==12 and wild or (id==4 or id==8) and heritage or trees
    menu[18]=repairs
    menu[13],menu[14],menu[15],menu[16],menu[17]=skins,bones,oils,tones,aging
    for d=3,7 do
        local allowed={}
        for _,code in ipairs(p.options[d]) do allowed[code]=true end
        local choices={}
        for i,tag in ipairs(menu[d]) do
            local neutral=(tag.k<1 and p.options[d][1]==i) or (tag.k>1 and not allowed[i])
            choices[i]=neutral and t(tag.name,1,tag.why,tag.face) or tag
        end
        menu[d]=choices
    end
    menus[id]=menu
end
function S.options(typ,d) return (menus[typ] or menus[1])[d] end
function S.best(typ,d)
    local ids=profiles[typ].options[d]
    local opts=S.options(typ,d)
    local code=ids[1]
    for _,i in ipairs(ids) do if opts[i].k>opts[code].k then code=i end end
    return code
end
function S.edgePrice(typ,mm)
    local n,why=Prices.edge(typ,mm)
    return math.max(1,floor(n+.5)),why
end
function S.traits(w)
    local r,f,a,b=S.codes(w)
    local e=floor(w.edge*10+.5)
    local h=floor(w.height*10+.5)*100
    local z=floor(w.belly*10+.5)*100
    local price,why=S.edgePrice(w.type,e/10)
    local menu=menus[w.type] or menus[1]
    local mat=S.maturityTag(w)
    local tags={menu[1][r],S.frame[f],menu[3][w.pattern],
        menu[4][h<89*e and 3 or h<=97*e and 2 or 1],
        menu[5][z>=98*e and 3 or z>=94*e and 2 or 1],menu[6][a],
        menu[7][b],t(string.format("边 %.1f mm",e/10),price,why),S.flaw[w.defect+1],S.edgeTrait(w),mat,
        menu[12][w.tree or 1],skins[w.skinGrade or 2],bones[w.bone or 2],oils[w.oil or 2]}
    tags.repair=w.repair or 1
    return tags
end
-- Avoid awarding several exponential premiums for correlated signs of
-- rarity. Positive rib/material premiums share one base. Losses compound.
function S.premium(rib,tree,skin,bone,oil)
    local sum,discount=1,1
    for _,k in ipairs({rib,tree,skin,bone,oil}) do
        if k>1 then sum=sum+(k-1) else discount=discount*k end
    end
    return sum*discount
end
function S.multiplier(tags)
    local n=S.premium(tags[1].k,tags[12].k,tags[13].k,tags[14].k,tags[15].k)
    for i=2,11 do if i~=8 then n=n*tags[i].k end end
    return n*S.repairFactor(tags,tags.repair)
end
function S.price(tags)
    local n=tags[8].k*S.multiplier(tags)
    if n<=0 then return 0 end
    return math.max(1,floor(n+.5))
end
function S.set(w)
    w.shapeSeed=w.shapeSeed or w.seed
    local tags=S.traits(w)
    w.value=S.price(tags)
    w.grade=tags[1].name
    local ripeTag=(w.ripe or 0)>0 and (" · "..tags[11].name) or ""
    w.why=tags[10].name.." · "..tags[5].name.." · "..tags[7].name.." · "..tags[9].name..ripeTag
    return w
end
function S.read(w)
    local tags=S.traits(w)
    return tags,S.price(tags)
end
return S
