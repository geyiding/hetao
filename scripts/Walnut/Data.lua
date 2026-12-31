-- 价格为游戏内摊市报价。三围为干果边、肚、高，单位毫米。
-- 青皮外表（嫩熟色、重量、背面淤斑、背面针眼）与内部瑕疵（夹生/糠籽、阴皮、虫眼）严格因果一致。
local D = {}
local Shape=require("Walnut/Shape")
local profiles=require("Walnut/GuideProfiles")
local abs, floor, max, min = math.abs, math.floor, math.max, math.min
D.varieties = {
    -- Keep original IDs 1..6 untouched for 100% save compatibility; new popular varieties appended as 7..12.
    {name="白狮子头",   short="白狮子",   origin="河北涞水",   price=72,  edge=40.8, pile=.87, risk=.21, mesh=1, morph=0, patinaStyle=1, translucency=.74, patinaDays=4,  patinaBonus=1.55, patinaDesc="上色极快，干手易出温润鸡油黄", note="矮桩宽边讨喜，早摘易出黄尖"},
    {name="磨盘狮子头", short="磨盘",     origin="北京门头沟", price=118, edge=41.5, pile=.84, risk=.19, mesh=2, morph=0, patinaStyle=2, translucency=.68, patinaDays=5,  patinaBonus=1.60, patinaDesc="皮质厚实，盘透走红润牛津红", note="闷尖矮桩，看着大也得防厚皮"},
    {name="闷尖老官帽", short="老官帽",   origin="天津蓟州",   price=188, edge=42.4, pile=.99, risk=.27, mesh=3, morph=0, patinaStyle=2, translucency=.82, patinaDays=6,  patinaBonus=1.70, patinaDesc="薄边透光，盘透泛通透牛津红", note="宽边撑得开，桩越矮越难得"},
    {name="老树四座楼", short="四座楼",   origin="北京平谷",   price=286, edge=42.8, pile=.91, risk=.27, mesh=4, morph=0, patinaStyle=3, translucency=.76, patinaDays=6,  patinaBonus=1.75, patinaDesc="油性足挂瓷快，走沉稳玛瑙枣红", note="看底座舒不舒展，大尺寸好找买家"},
    {name="南疆石狮子头",short="南疆石",  origin="河北涿鹿",   price=460, edge=42.0, pile=.92, risk=.36, mesh=5, morph=0, patinaStyle=3, translucency=1.00, patinaDays=10, patinaBonus=2.00, patinaDesc="慢工出奇迹，盘透呈玻璃底玛瑙枣红", note="骨质瓷实才压手，防厚皮和阴皮"},
    {name="深山马老四", short="马老四",   origin="天津蓟州",   price=738, edge=42.6, pile=.98, risk=.44, mesh=6, morph=0, patinaStyle=4, translucency=.58, patinaDays=9,  patinaBonus=1.85, patinaDesc="野果油重，走沉香紫檀老棕包浆", note="鼓棱多出异形，野果暗伤也多"},
    -- Newly expanded popular market varieties (7..12; reuse existing high-res Pit meshes without shader distortion):
    {name="沈阳鸡心",   short="沈鸡",     origin="辽宁沈阳",   price=152, edge=39.5, pile=1.02,risk=.22, mesh=3, morph=0, patinaStyle=2, translucency=.88, patinaDays=3,  patinaBonus=1.65, patinaDesc="心形高尖，3天速出玻璃底牛津红", note="直播间热款，高尖饱满易红透"},
    {name="满天星狮子头",short="满天星",  origin="北京百花山",   price=235, edge=41.8, pile=.86, risk=.24, mesh=1, morph=0, patinaStyle=1, translucency=.75, patinaDays=5,  patinaBonus=1.68, patinaDesc="细密星纹，走凝脂鸡油黄老蜜蜡", note="密集小疙瘩相连，厚边凹底"},
    {name="麦穗虎头",   short="麦穗虎头", origin="北京房山",   price=355, edge=42.5, pile=.93, risk=.30, mesh=4, morph=0, patinaStyle=3, translucency=.70, patinaDays=7,  patinaBonus=1.80, patinaDesc="四大名核之一，粗筋厚瓷玛瑙枣红", note="纹路如饱满麦穗，宽肩厚实大气"},
    {name="公子帽",     short="公子帽",   origin="天津盘山",   price=410, edge=42.9, pile=.98, risk=.32, mesh=3, morph=0, patinaStyle=2, translucency=.92, patinaDays=8,  patinaBonus=1.90, patinaDesc="四大名核之一，大耳薄边玻璃底牛津红", note="飘逸大耳出尖俏丽，玻璃底极品"},
    {name="秦闷狮子头", short="秦闷",     origin="陕西秦岭", price=320, edge=42.2, pile=.84, risk=.25, mesh=2, morph=0, patinaStyle=2, translucency=.86, patinaDays=5,  patinaBonus=1.82, patinaDesc="极致矮桩闷尖，易出玻璃底牛津红", note="小山字尖，细筋分叉如珊瑚"},
    {name="野生铁核桃", short="铁核",     origin="西南山区",   price=95,  edge=39.2, pile=.94, risk=.34, mesh=6, morph=0, patinaStyle=4, translucency=.62, patinaDays=11, patinaBonus=1.95, patinaDesc="硬骨压手耐盘，久盘呈厚瓷紫檀老棕", note="纹路偏浅，多棱果也能见到"},
}
D.tierPools={
    {1, 2, 7, 12},      -- Band 1: 白狮子、磨盘、沈鸡、铁核
    {3, 8, 4, 11, 9},   -- Band 2: 老官帽、满天星、四座楼、秦闷、麦穗虎头
    {10, 5, 6},         -- Band 3: 公子帽、南疆石、马老四
}
D.guarantees = {
    [0] = {short="不保熟", name="不保熟 · 赌毛果", rule="便宜两成自担夹生/糠籽，细看皮色与分量"},
    [1] = {short="保熟",   name="保熟果",          rule="保足熟，开出夹生或糠籽退八成本金（不保暗伤）"},
    [2] = {short="保三棱", name="保通底三棱",      rule="高价保通底三棱，若成两棱半全额退本（不保暗伤）"},
    [3] = {short="不保棱", name="鼓棱 · 不保通底", rule="外形鼓棱博异形，通不通底自负盈亏"},
}
D.perks={
    {name="熟客价",desc="以后每颗青皮便宜一成"},
    {name="好口才",desc="开窗转手时，摊主多出两成"},
    {name="老行家",desc="选果时能多看一条内里的线索"},
    {name="牵红线",desc="之后配成的对子再涨两成"},
    {name="留后手",desc="以后开窗报价至少是买价的四成"},
    {name="追大货",desc="以后高价青皮买入时便宜一成半"},
}
D.events={
    {name="开市",desc="挑青皮，转动细看背面淤斑与针眼"},
    {name="老树专场",desc="这批青皮更容易开出三棱、四棱"},
    {name="雨后到货",desc="青皮打了折，背面淤斑阴皮也多"},
    {name="大户收果",desc="边宽满 45 毫米，完好果开窗多报一成半"},
    {name="抢青皮",desc="这摊的开窗回收价比平时高一成二"},
    {name="同树一筐",desc="这筐同品种，挑一颗给手里的配对"},
}
D.faults={"背面阴皮","背面暗裂","黄尖","虫眼"}
D.patterns={}
for i,tag in ipairs(Shape.grain) do D.patterns[i]=tag.name end
function D.rand(s)
    s.seed=s.seed*48271%2147483647
    return s.seed/2147483647
end
local function range(s,a,b) return a+(b-a)*D.rand(s) end
local function int(s,a,b) return floor(range(s,a,b+1)) end
local function tenth(x) return floor(x*10+.5)*.1 end
local function round(x) return floor(x+.5) end
local function clamp(x,lo,hi) return min(hi,max(lo,x)) end
local function chance(s,p) return D.rand(s)<p end
function D.title(w) return D.varieties[w.type].name end
function D.tipRibs(w) return w.shortRib and 3 or w.ribs end
function D.guaranteeInfo(w) return D.guarantees[w.guarantee or 0] or D.guarantees[0] end
local TAG_STYLES={
    -- Tier 3 (highest price weight): largest font & vivid accent
    ["侧面鼓棱"]={weight=3,fg=0xFFE38A,bg=0x5B370A,bd=0xF3C669},
    ["背面见细针眼"]={weight=3,fg=0xFF8B78,bg=0x5C1B17,bd=0xE86352},
    ["背面带暗褐淤斑"]={weight=3,fg=0xFF8B78,bg=0x5C1B17,bd=0xE86352},
    ["明显发轻"]={weight=3,fg=0xFF9B7E,bg=0x521E18,bd=0xE46C55},
    -- Tier 2 (significant price weight): medium font & clear tint
    ["底宽桩矮"]={weight=2,fg=0x82E8C4,bg=0x133B33,bd=0x54B896},
    ["果皮偏厚发硬"]={weight=2,fg=0xF2C278,bg=0x3E2A15,bd=0xC79248},
    ["果皮发硬"]={weight=2,fg=0xF2C278,bg=0x3E2A15,bd=0xC79248},
    ["翠绿嫩青皮"]={weight=2,fg=0xF3B97A,bg=0x422616,bd=0xCA8848},
    ["压手"]={weight=2,fg=0x8CE3C4,bg=0x143D32,bd=0x5AB896},
    -- Tier 1 (baseline/mild info): compact font & muted neutral
    ["黄绿老熟皮"]={weight=1,fg=0xE4D5B7,bg=0x261E16,bd=0x857154},
    ["两肩饱满"]={weight=1,fg=0xDCD2BE,bg=0x261E16,bd=0x7F6E56},
    ["青皮紧实"]={weight=1,fg=0xC9C0AC,bg=0x241D16,bd=0x736652},
    ["偏轻"]={weight=1,fg=0xDCAE8B,bg=0x2D1F18,bd=0x966D52},
}
local GUARANTEE_STYLES={
    [0]={text="不保熟",weight=2,fg=0xF7A489,bg=0x4C221A,bd=0xD66E54,help=true},
    [1]={text="保熟",weight=2,fg=0x7CE6BE,bg=0x114536,bd=0x4DC79B,help=true},
    [2]={text="保三棱",weight=3,fg=0xFFE89E,bg=0x6E3E08,bd=0xF5C75B,help=true},
    [3]={text="不保棱",weight=3,fg=0xFFCA7A,bg=0x5E2E0E,bd=0xE59647,help=true},
}
local TAG_INFO={
    ["保熟"]={
        badge="重要权重 · 摊位担保",
        what="摊主承诺此果已经长熟，剥出夹生嫩果或空壳糠籽时，卖出兜底退还八成买价。",
        tip="门票略高一成半，但大大降低了开出白壳嫩果或空壳血本无归的风险。",
        guarantee=true,
    },
    ["不保熟"]={
        badge="重要权重 · 摊位担保",
        what="摊主不担保成熟度，按毛果便宜约两成出售；若开出夹生或糠籽，风险全部自担。",
        tip="一定要结合皮色（黄绿老熟 vs 翠绿嫩皮）和手感克重（压手 vs 明显发轻）来判断。",
        guarantee=true,
    },
    ["保三棱"]={
        badge="极高权重 · 顶级担保",
        what="高价精品摊位的通底契约：若开到底部发现未通底（两棱半或双棱），全额退还买价。",
        tip="不保背面阴皮、暗裂或虫眼！上手前务必转动青皮细看背面有无淤斑或针眼。",
        guarantee=true,
    },
    ["不保棱"]={
        badge="极高权重 · 风险赌局",
        what="青皮侧面已显鼓棱，但摊主不保它能通到底；门票比保三棱低一大截，赌的是通不通底。",
        tip="多棱的稀缺程度因品种而异。第三道棱若在半腰中断，不按贯通三棱计价。",
        guarantee=true,
    },
    ["侧面鼓棱"]={
        badge="极高权重 · 异形信号",
        what="青皮边缘鼓起，可能有多棱。还需开到底部确认是否贯通。",
        tip="看棱是否通底、开角是否均匀。铁核桃较常见多棱，不套用麻核桃的稀有加价。",
    },
    ["背面见细针眼"]={
        badge="极高权重 · 致命预警",
        what="青皮背面留有蛀虫钻孔的微小黑点，拖动旋转青皮即可在背面亲眼看到。",
        tip="大概率已蛀透内核成虫眼（贬值九成以上）；少数仅伤及外皮未蛀透，翻背无伤即是捡漏！",
    },
    ["背面带暗褐淤斑"]={
        badge="极高权重 · 重伤预警",
        what="青皮背面表皮沤黑或磕伤形成的暗褐淤斑，翻到背面肉眼可见。",
        tip="约七成概率黑汁已渗入内壳形成大阴皮（大幅贬值）；若未渗入则不影响内核品相。",
    },
    ["明显发轻"]={
        badge="极高权重 · 空壳预警",
        what="同尺寸下克重明显偏轻，极可能是核仁干瘪未灌浆的「空壳糠籽」，或已被虫蛀空。",
        tip="糠籽壳色枯灰几乎不值钱，遇到「不保熟」又「明显发轻」的青皮务必谨慎下手。",
    },
    ["底宽桩矮"]={
        badge="形态线索 · 桩型",
        what="青皮底宽，内核可能偏扁，开出后还要结合品种看。",
        tip="磨盘看矮桩宽底，沈鸡看高桩出尖。图鉴可查看各款估价依据。",
    },
    ["果皮偏厚发硬"]={
        badge="重要权重 · 缩水提示",
        what="青皮果肉层比普通青皮更厚实坚硬，同样的外径去皮后，实际留下的内核边宽会小一圈。",
        tip="同样的外径，去掉厚皮后，内核可能低一个尺寸档。",
    },
    ["果皮发硬"]={
        badge="重要权重 · 缩水提示",
        what="青皮果肉层比普通青皮更厚实坚硬，同样的外径去皮后，实际留下的内核边宽会小一圈。",
        tip="同样的外径，去掉厚皮后，内核可能低一个尺寸档。",
    },
    ["翠绿嫩青皮"]={
        badge="重要权重 · 偏嫩提示",
        what="青皮颜色偏鲜嫩翠绿，说明下树时间偏早，果仁与骨质尚未完全老熟。",
        tip="约四成概率开出夹生或空壳；普通夹生果直接归零无残值，无保熟时务必当心。",
    },
    ["压手"]={
        badge="重要权重 · 饱满利好",
        what="拿在手里沉甸甸的很有分量，说明果仁饱满、骨质密度高，不会是夹生或空壳。",
        tip="沉手果熟度极稳，极少踩成熟度大坑，盘玩起来上色与手感也更出众。",
    },
    ["黄绿老熟皮"]={
        badge="常规参考 · 成熟特征",
        what="青皮已自然转微黄并带成熟斑点，表明挂树时间充足、自然老熟。",
        tip="成熟度较稳，不易出夹生嫩果，但仍需转动观察背面是否有淤斑或针眼。",
    },
    ["两肩饱满"]={
        badge="常规参考 · 轮廓特征",
        what="青皮上半部圆润饱满，属于规整均衡的常见外轮廓，中规中矩。",
        tip="最终品相要看开皮后的边宽、对称度（板正/偏肩）与筋纹深浅。",
    },
    ["青皮紧实"]={
        badge="常规参考 · 正常皮质",
        what="青皮厚度与紧致度都处于正常范围，没有明显的厚皮缩水或早摘发嫩迹象。",
        tip="可按常规去皮厚度估算内核尺寸，重点结合尺寸、克重与背面外观综合判断。",
    },
    ["偏轻"]={
        badge="常规参考 · 分量提示",
        what="相比沉手果略轻，既可能是皮薄/中密度熟果，也涵盖了绝大多数未熟透的夹生嫩果。",
        tip="不是必定不熟，但若叠加「翠绿嫩青皮」与「不保熟」，开出夹生废果（¥0）的风险会明显升高。",
    },
}
function D.tagExplain(label)
    local info=TAG_INFO[label]
    if info then return info end
    return {badge="青皮线索",what="来自青皮外观或手感的公开特征，可辅助判断内部内核品相。",tip="可拖动旋转青皮全方位观察后再决定是否下手。"}
end
-- Build public husk tags ordered by price impact weight (zero peeking at hidden interior).
function D.huskTags(w)
    ---@type table[]
    local out={}
    local g=GUARANTEE_STYLES[w.guarantee or 0] or GUARANTEE_STYLES[0]
    out[#out+1]={text=g.text,weight=g.weight,fg=g.fg,bg=g.bg,bd=g.bd,order=1}
    local function push(label,ord)
        if not label or label=="" then return end
        local st=TAG_STYLES[label] or {weight=1,fg=0xDCD2BE,bg=0x261E16,bd=0x7F6E56}
        out[#out+1]={text=label,weight=st.weight,fg=st.fg,bg=st.bg,bd=st.bd,order=ord}
    end
    local clue=w.clue or ""
    local sep=clue:find("，")
    if sep then
        push(clue:sub(1,sep-1),2)
        push(clue:sub(sep+3),3)
    elseif clue~="" then
        push(clue,2)
    end
    push(w.skin,4)
    table.sort(out,function(a,b)
        if a.weight~=b.weight then return a.weight>b.weight end
        return a.order<b.order
    end)
    return out
end
function D.grade(w)
    if (w.ripe or 0)==2 then return "空壳糠籽" end
    if (w.ripe or 0)==1 then return Shape.specimenEligible(w) and "夹生标本" or "夹生废果" end
    if w.defect>0 then return D.faults[w.defect] end
    if w.shortRib then return "两棱半" end
    if w.ribs>2 then return Shape.rib[Shape.codes(w)].name end
    local _,f,a=Shape.codes(w)
    return Shape.frame[f].name.."·"..Shape.tip[a].name
end
function D.validForPair(w)
    return w and not w.b and (w.ripe or 0)==0 and (w.defect==0 or w.defect==3)
end
-- The collector wants a specific clean double-rib mate. Conditions are public;
-- the bonus is a sale offer, never folded into pairing or patina multipliers.
function D.contract(w)
    local p=profiles[w.type]
    local tags=Shape.traits(w)
    local wanted=p.size[3]-15
    local checks={
        {"边宽至少 "..string.format("%.1f",wanted/10).." mm",round(w.edge*10)>=wanted},
        {"熟透双棱，板正无伤无修",w.ripe==0 and w.ribs==2 and not w.shortRib and w.defect==0 and (w.repair or 1)==1 and tags[2]==Shape.frame[3]},
        {(p.aliases and p.aliases[3] and p.aliases[3][p.grains[1]] or Shape.grain[p.grains[1]].name).." · "..Shape.pile[p.piles[1]].name,
            w.pattern==p.grains[1] and tags[4]==Shape.options(w.type,4)[p.piles[1]]},
        {"瓷皮或油蜡皮，骨质高密",(w.skinGrade or 2)>=3 and w.bone==3},
    }
    local count=0
    for _,row in ipairs(checks) do if row[2] then count=count+1 end end
    return checks,count==#checks and round(w.value*2) or 0
end
function D.bounty(w)
    if w.b or not w.tree or w.retail or w.cardMate or w.defect~=0 or w.bone~=3 or w.skinGrade<3 then return 0 end
    local _,pay=D.contract(w)
    return pay
end
function D.quality(w)
    local tags=Shape.traits(w)
    local repair=(w.repair or 1)>1 and (Shape.options(w.type,18)[w.repair].name.." · ") or ""
    return repair..table.concat({tags[12].name,tags[13].name,tags[14].name,tags[15].name}," · ")
end
-- Actual payout when selling a fully stripped walnut, including stall guarantee refunds.
function D.payout(w)
    local g=w.guarantee or 0
    if g==1 and (w.ripe or 0)>0 then
        local refund=round(w.cost*.80)
        if refund>w.value then return refund,"保熟退八成",true end
    elseif g==2 and w.ribs<3 then
        if w.cost>w.value then return w.cost,"保三棱断棱全退",true end
    end
    local reward=D.bounty(w)
    if reward>w.value then return reward,"藏家收购",false end
    return w.value,nil,false
end
-- Live floor guaranteed once the triggering defect/maturity/rib fault is actually uncovered.
function D.guaranteeFloor(w,seen)
    local g=w.guarantee or 0
    if g==1 and seen.ripe and (w.ripe or 0)>0 then
        return round(w.cost*.80),"保熟兜底退八成"
    elseif g==2 and (seen.half or (seen.base and w.ribs<3)) then
        return w.cost,"保三棱违约退全款"
    end
    return 0,nil
end
-- The cut exposes the blossom end only.
function D.tipClue(w)
    local ribs=({"","两道棱","三道棱","四道棱"})[D.tipRibs(w)]
    if (w.ripe or 0)==2 then return "壳灰发空，竟是空壳糠籽" end
    if (w.ripe or 0)==1 then return "壳色惨白，下树偏早夹生" end
    if w.defect==3 then return ribs.."，尖上有一块发黄" end
    if D.tipRibs(w)>2 then return "尖上露出"..ribs.."，像是异形" end
    return "尖色匀净，露出两道主棱"
end
function D.reason(w)
    if (w.ripe or 0)==2 then return "发育坏死内里发空，送人都没人要（无残值）" end
    if (w.ripe or 0)==1 then
        if Shape.specimenEligible(w) then
            return "虽为夹生难盘，但属45mm+大果或通底多棱，留有少量标本残值"
        end
        return "普通夹生嫩果未达标本门槛，盘不红易开裂（无残值）"
    end
    if w.defect>0 then
        return ({"墨斑吃进沟底，背面失色","暗裂穿过主棱，品相大打折扣","尖部未足熟发黄，压了些价","虫从青皮针眼蛀进硬壳，几乎报废"})[w.defect]
    end
    if w.shortRib then return "第三道棱断在半腰，算不上整三棱" end
    if w.ribs>2 then return Shape.edgeTrait(w).name.." · "..Shape.options(w.type,1)[Shape.codes(w)].why end
    return w.shapeSeed and w.why or "旧藏保留原价，可查图鉴新估价"
end
local function choose(s,list) return list[int(s,1,#list)] end
local function grade(s,a,b,c)
    local r=D.rand(s)
    return r<a and 1 or r<b and 2 or c and r>=c and 4 or 3
end
local function setSize(w,edge,pile,belly)
    local p=profiles[w.type]
    w.edge=clamp(round(edge*10),p.size[1],p.size[3])/10
    w.height=Shape.dimension(w.type,w.edge,4,pile)
    w.belly=Shape.dimension(w.type,w.edge,5,belly)
    w.weight=Shape.weight(w)
end
-- Green flags are physically coupled evidence, never a reroll. The inside,
-- husk marks, maturity and guarantee contract are fixed when the basket arrives.
function D.fruit(s,typ,band,finished,lotTree,ordinary)
    local v=D.varieties[typ]
    local high=band==3
    local level=min(2,floor(s.opened/4))
    local event=finished and 0 or s.event
    local scale=band==1 and 1 or band==2 and 1+level*.21 or 1+level*.66
    local nominal=v.price*scale
    local w={type=typ,seed=int(s,1,98000),band=band}

    local heavy=chance(s,.44)
    local bulge=chance(s,high and .38 or band==2 and .24 or .14)
    local thick=chance(s,heavy and .17 or .33)

    -- 1. Decide stall guarantee contract BEFORE generating maturity/ribs so
    --    contract risk & pricing match reality with zero arbitrage loopholes.
    local guarantee=0
    if finished then
        guarantee=1
    elseif high then
        if bulge and chance(s,.36) then
            guarantee=2 -- 保通底三棱（高价高博弈，绝不廉价！）
        elseif bulge and chance(s,.55) then
            guarantee=3 -- 鼓棱·不保通底
        else
            guarantee=chance(s,.74) and 1 or 0
        end
    elseif band==2 then
        if bulge and chance(s,.24) then
            guarantee=3
        else
            guarantee=chance(s,.58) and 1 or 0
        end
    else
        guarantee=chance(s,.36) and 1 or 0
    end
    local profile=profiles[typ]
    if #profile.ribs==1 then bulge=false end
    if (#profile.ribs==1 or typ==12) and guarantee>=2 then guarantee=1 end
    w.guarantee=guarantee

    local biz=s.business==true
    local newbie=biz and (s.opened or 0)<3
    -- PRD (Pseudo-Random Distribution) loss-streak compensation:
    -- Softens risk on a losing streak. It does not guarantee a profitable sale.
    local streak=not ordinary and not finished and (s.lossStreak or 0) or 0
    local prdRisk,prdEdge
    if biz then
        prdRisk=(streak==0 and 1.38) or (streak==1 and 1.18) or (streak==2 and .88) or (streak==3 and .64) or (streak==4 and .40) or (streak>=5 and 0 or 1.0)
        prdEdge=(streak==0 and -1.25) or (streak==1 and -.65) or (streak==2 and -.20) or (streak==3 and .05) or (streak>=4 and .20 or 0)
    else
        prdRisk=(streak==0 and 1.55) or (streak==1 and 1.38) or (streak==2 and 1.12) or (streak==3 and .88) or (streak==4 and .62) or (streak==5 and .35) or (streak>=6 and 0 or 1.0)
        prdEdge=(streak==0 and -1.55) or (streak==1 and -1.05) or (streak==2 and -.55) or (streak==3 and -.15) or (streak==4 and .10) or (streak>=5 and .25 or 0)
    end
    local hardPity=(biz and streak>=5) or ((not biz) and streak>=6)
    if hardPity then thick=false end

    -- 2. Husk maturity color & real kernel maturity (0=熟透, 1=夹生, 2=糠籽)
    if finished or hardPity then
        w.tint=range(s,.55,.85)
        w.ripe=0
    elseif guarantee==1 or guarantee==2 then
        -- 保熟 / 保三棱老树货：外观黄绿偏熟，熟透率高，保留小概率漏网触发赔付
        w.tint=range(s,.50,.88)
        local rRoll=D.rand(s)
        local kRate=(biz and .012 or .02)*prdRisk
        local uRate=(biz and .050 or .075)*prdRisk
        w.ripe=rRoll<kRate and 2 or rRoll<uRate and 1 or 0
    else
        -- 不保熟毛果：混杂早摘嫩翠绿青皮与熟青皮，玩家可看色泽和重量分辨！
        local youngRate=clamp((newbie and .24 or biz and .36 or .46)*prdRisk,.04,.68)
        local young=chance(s,youngRate)
        w.tint=young and range(s,.14,.42) or range(s,.48,.84)
        local rRoll=D.rand(s)
        if young then
            local kRate=(biz and .055 or .09)*prdRisk
            local uRate=(biz and .30 or .41)*prdRisk
            w.ripe=rRoll<kRate and 2 or rRoll<uRate and 1 or 0
        else
            local kRate=(biz and .020 or .035)*prdRisk
            local uRate=(biz and .070 or .105)*prdRisk
            w.ripe=rRoll<kRate and 2 or rRoll<uRate and 1 or 0
        end
    end

    -- 3. Physical husk blemishes strictly coupled with internal yinpi & wormhole!
    local bScale=(newbie and .65 or biz and .82 or 1.0)*prdRisk
    local pScale=(newbie and .60 or biz and .80 or 1.0)*prdRisk
    local bruiseRate=clamp((v.risk*.58+(event==3 and .18 or 0))*bScale,0,.58)
    local pinholeRate=clamp((v.risk*.26+(typ==6 and .06 or 0))*pScale,0,.28)
    local huskBruise=(not finished) and chance(s,bruiseRate) or false
    local huskPinhole=(not finished) and (not huskBruise) and chance(s,pinholeRate) or false
    w.huskBruise=huskBruise
    w.huskPinhole=huskPinhole
    w.spots=huskBruise and .95 or huskPinhole and .62 or range(s,.06,.34)

    -- 4. Dimensions & weights strictly bounded by each cultivar's real genetic pool!
    local size=profile.size
    local pile,belly=choose(s,profile.piles),choose(s,profile.bellies)
    local offset=range(s,-3.7,3.9)+range(s,-1.6,1.6)+(heavy and .55 or -.16)+prdEdge
    local edge=v.edge+offset-(thick and 1.35 or 0)+(high and 1.4+level*.6 or band==1 and -3.55 or 0)
    -- Keep the whole playable range reachable, without piling oversized rolls on the cap.
    if typ==7 or typ==11 then edge=size[2]/10+offset*.85 end
    if chance(s,.075) then edge=int(s,size[1],size[3])/10 end
    edge=clamp(round(edge*10),size[1],size[3])/10
    w.outer=tenth(edge+range(s,10,14)+(thick and 5.2 or 0))
    w.form=clamp(.98+range(s,-.045,.045)+(v.pile-.92)*.4,.88,1.11)
    w.tone=range(s,.1,.87)
    w.pattern=choose(s,profile.grains)
    w.tree=grade(s,.68,.92,.989)
    if lotTree then w.tree=lotTree end
    w.skinGrade=grade(s,.24,.80,.965)
    w.bone=grade(s,heavy and .08 or .33,heavy and .68 or .92)
    w.oil=grade(s,.24,.84)
    -- Selected batches cluster large, dense, characteristic examples. They
    -- still roll shoulder symmetry, damage, maturity and ribs normally.
    if chance(s,.018) then
        local peel=w.outer-edge
        edge=int(s,size[3]-15,size[3])/10
        w.outer=tenth(edge+peel)
        pile=profile.piles[1]
        w.pattern=profile.grains[1]
        w.skinGrade=int(s,3,4)
        w.bone=3
        w.oil=3
    end

    -- 5. Defects derived from physical causes (NO invisible wormhole, NO bruise-less yinpi!)
    local defect=0
    if not finished then
        if huskPinhole and chance(s,.76) then
            defect=4 -- 虫从青皮针眼蛀入壳内（其余 24% 仅叮破表皮未蛀透）
        elseif huskBruise and chance(s,.68) then
            defect=1 -- 青皮背面淤斑渗入壳内成阴皮（其余 32% 仅表皮擦伤未渗入）
        elseif not hardPity then
            -- 暗裂（外皮不可见真暗雷，夹生果更易裂）与黄尖（嫩果高发）
            local cScale=(newbie and .55 or biz and .78 or 1.0)*prdRisk
            local crackChance=clamp((v.risk*.34+(w.ripe==1 and .10 or 0)+(heavy and -.02 or .02))*cScale,0,.38)
            local yellowChance=((w.tint<.46 or w.ripe==1) and (typ==1 and .28 or .18) or (typ==1 and .09 or .04))*prdRisk
            local roll=D.rand(s)
            if roll<crackChance then
                defect=2
            elseif roll<crackChance+yellowChance then
                defect=3
            end
        end
    end
    w.defect=defect

    -- Physical weight reflects bone density, maturity & worm hollowing!
    -- Unripe / hollow / worm-hollowed walnuts are NEVER marked "压手".
    local huskWeightFactor=(w.ripe==2 and .76) or (defect==4 and .85) or (w.ripe==1 and .92) or 1.0
    if defect==4 or w.ripe>0 then heavy=false end
    setSize(w,edge,pile,belly)
    w.grams=round(((w.outer/55)^3*range(s,55,63)+(heavy and 6 or -2))*huskWeightFactor)

    -- 6. Ribs & short-rib (two-and-a-half) aligned with guarantee contract!
    if guarantee==2 then
        -- 保通底三棱：94% 真三/四棱通底，6% 摊主看走眼成两棱半触发全额退本
        if chance(s,.06) then
            w.ribs=2
            w.shortRib=true
        else
            w.ribs=chance(s,.14) and 4 or 3
        end
    elseif guarantee==3 then
        -- 鼓棱不保通底：高概率出真异形，也混有大量两棱半与普通双棱！
        local mRoll=D.rand(s)
        if mRoll<.38 then
            w.ribs=chance(s,.16) and 4 or 3
        elseif mRoll<.68 then
            w.ribs=2
            w.shortRib=true
        else
            w.ribs=2
        end
    else
        local rare=(high and .046 or .016)+(bulge and .075 or 0)+(event==2 and .065 or 0)+(typ==12 and .030 or 0)
        -- The reported 8% refers to selected grafts, not sorted / guaranteed
        -- stock. Keep the original four-rib draw and special-event odds.
        if typ==10 and (w.tree==2 or w.tree==3) and not finished and event~=2 and not bulge then
            local roll=D.rand(s)
            w.ribs=roll<.08 and 3 or roll<.08+rare*.18 and 4 or 2
        else
            w.ribs=chance(s,rare) and (chance(s,.18) and 4 or 3) or 2
        end
        if not finished and w.ribs==2 and w.defect==0 and w.seed%37==0 then w.shortRib=true end
    end

    if #profile.ribs==1 then w.ribs,w.shortRib=2,nil
    elseif #profile.ribs==4 and w.ribs==4 then w.ribs=3 end
    Shape.set(w)

    -- 7. Fair, exploit-proof stall sticker pricing based strictly on visible traits & guarantee!
    local sticker=(high and .77 or 1.2)*nominal^0.64 * (150*1.24^(w.outer-54))^.36
    sticker=sticker*range(s,.90,1.12)*(heavy and 1.045 or 1)*(bulge and 1.06 or 1)
    if huskBruise then sticker=sticker*.80 end
    if huskPinhole then sticker=sticker*.74 end

    if guarantee==0 then
        sticker=sticker*(w.tint<.44 and .76 or .85) -- 不保熟毛果便宜买
    elseif guarantee==1 then
        sticker=sticker*1.16 -- 保熟加收合理保熟溢价
    elseif guarantee==2 then
        -- 保通底三棱：按青皮推测尺寸，套用相同品种的尺寸曲线和游戏担保系数。
        local estEdge=clamp(w.outer-(thick and 14.8 or 12.2),36,50)
        local expectedRibValue=Shape.edgePrice(typ,estEdge)*9.8*0.90*(huskBruise and .68 or 1)*(huskPinhole and .60 or 1)
        sticker=max(580,expectedRibValue*range(s,.92,1.14))
    elseif guarantee==3 then
        -- 鼓棱不保通底：比普通贵一截，但远低于保三棱门票，赌的就是通不通底！
        local estEdge=clamp(w.outer-(thick and 14.8 or 12.2),36,50)
        local expectedGambling=Shape.edgePrice(typ,estEdge)*3.2*0.86*(huskBruise and .75 or 1)*(huskPinhole and .68 or 1)
        sticker=max(sticker*1.60,expectedGambling*range(s,.90,1.12))
    end

    -- Business mode market gives regular-buyer wholesale pricing so newcomers can grow steadily,
    -- while Arena mode keeps strict hard-core odds for leaderboard competition.
    -- Provenance is the only new quality grade disclosed before purchase.
    sticker=sticker*Shape.options(typ,12)[w.tree].k
    local bizDiscount=biz and .84 or 1.0
    w.cost=round(sticker*bizDiscount*(event==3 and .85 or 1))
    -- Controlled PRD safety net: progressively nudges losing streaks toward a clean modest win
    -- The target remains bounded by the variety and the chosen traits.
    local nudgeProb=biz
        and ((streak==2 and .12) or (streak==3 and .32) or (streak==4 and .60) or (streak>=5 and 1.0) or 0)
        or  ((streak==2 and .05) or (streak==3 and .14) or (streak==4 and .30) or (streak==5 and .60) or (streak>=6 and 1.0) or 0)
    if nudgeProb>0 and not finished and w.value<=w.cost and chance(s,nudgeProb) then
        w.defect=0
        w.ripe=0
        w.shortRib=false
        heavy=true
        w.huskBruise=false
        w.huskPinhole=false
        huskBruise=false
        huskPinhole=false
        thick=false
        w.spots=range(s,.06,.26)
        Shape.set(w)
        local guard=0
        local targetVal=round(w.cost*range(s,1.06,1.22))
        while w.value<targetVal and guard<20 do
            guard=guard+1
            if guard==1 then w.pattern=Shape.best(typ,3)
            elseif w.edge<size[3]/10 then setSize(w,w.edge+.3,pile,belly)
            else break end
            Shape.set(w)
        end
        w.outer=tenth(w.edge+range(s,9.5,11.2))
        w.weight=Shape.weight(w)
        w.grams=round((w.outer/55)^3*60+5)
    end
    local wTag=heavy and "压手" or (w.ripe==2 or w.defect==4) and "明显发轻" or "偏轻"
    local sTag=bulge and "侧面鼓棱" or w.height/w.edge<.89 and "底宽桩矮" or "两肩饱满"
    w.clue=wTag.."，"..sTag
    if huskPinhole then
        w.skin="背面见细针眼"
    elseif huskBruise then
        w.skin="背面带暗褐淤斑"
    elseif thick then
        w.skin="果皮偏厚发硬"
    elseif w.tint<.44 then
        w.skin="翠绿嫩青皮"
    elseif w.tint>.56 then
        w.skin="黄绿老熟皮"
    else
        w.skin="青皮紧实"
    end
    w.insight=D.guaranteeInfo(w).rule

    local signal=range(s,.57,1.15)+(typ~=12 and D.tipRibs(w)>2 and .55 or 0)+(w.defect==3 and -.23 or 0)
    w.chase=chance(s,.17)
    w.bid=round(sticker*signal*(w.chase and 1.25 or 1)*(event==5 and 1.12 or 1))
    return w
end
function D.basket(s,ordinary)
    local event=s.opened==0 and 1 or int(s,1,5)
    local candidate
    for i=#s.bag,1,-1 do if D.validForPair(s.bag[i]) then candidate=s.bag[i] break end end
    if candidate and s.cash>1.1*D.varieties[candidate.type].price and chance(s,.17) then event=6 end
    s.event=event
    local ids={}
    for slot=1,3 do
        local pool=D.tierPools[slot]
        ids[slot]=pool[int(s,1,#pool)]
    end
    local a={}
    -- A business loss bonus belongs to one specific affordable lot. Restocks,
    -- free rerolls and ad gifts must not manufacture additional protected stock.
    local relief=s.business and not ordinary and (s.lossStreak or 0)>=5
    local dealer=s.seed%3+1
    for i=1,3 do
        local typ=event==6 and candidate.type or ids[i]
        local tree=event==6 and (candidate.tree or (a[1] and a[1].tree)) or nil
        a[i]=D.fruit(s,typ,i,false,tree,ordinary or (relief and i~=1))
        if event==6 then
            local factor=({.72,1,1.44})[i]
            if a[i].guarantee~=2 then
                for _,key in ipairs({"cost","bid"}) do a[i][key]=round(a[i][key]*factor) end
            end
        end
    end
    -- There is always an accessible low-stakes offer while the player has at least 60.
    -- Low-stakes fallback is strictly band=1 (never a guaranteed 3-rib!).
    if a[1].cost>s.cash and s.cash>=60 then
        a[1]=D.fruit(s,1,1,false,nil,ordinary)
        if a[1].guarantee==2 then a[1].guarantee=0 end
        if event==6 then s.event=1 end
        a[1].cost=min(a[1].cost,s.cash)
    end
    if relief then a[1].relief=true end
    for _,w in ipairs(a) do w.stallEvent=s.event w.dealer=dealer end
    return a
end
D.dealers={"谨慎摊主","稳健摊主","豪爽摊主"}
-- Preserve the six existing measurement bars. Resolve the morphology
-- portion of the pattern score against the physical faces in the book.
local function differences(a,b)
    local diff={}
    if (a.seed or a.shapeSeed or a.previewCodes) and (b.seed or b.shapeSeed or b.previewCodes) then
        local ar,af,at,ab=Shape.codes(a)
        local br,bf,bt,bb=Shape.codes(b)
        if ar~=br then diff[#diff+1]="开角" end
        if Shape.edgeCode(a)~=Shape.edgeCode(b) then diff[#diff+1]="棱厚" end
        if af~=bf then diff[#diff+1]="肩形" end
        if at~=bt then diff[#diff+1]="尖型" end
        if ab~=bb then diff[#diff+1]="底座" end
    end
    if (a.repair or 1)~=(b.repair or 1) then diff[#diff+1]="修整" end
    if a.defect~=b.defect then diff[#diff+1]="瑕疵" end
    return diff
end
function D.matchScore(a,b)
    if not a or not b or a==b or a.b or b.b then return 0,nil,"先挑两颗单只" end
    if a.retail and b.retail then return 0,nil,"至少要有一颗自己开的核桃" end
    if a.type~=b.type then return 0,nil,"品种不同，无法配对" end
    if a.ribs~=b.ribs or (a.shortRib or false)~=(b.shortRib or false) then return 0,nil,"棱形不同，无法配对" end
    if not D.validForPair(a) or not D.validForPair(b) then return 0,nil,"有硬伤或未熟透，不能配对" end
    local de,db,dh,dw=abs(a.edge-b.edge),abs(a.belly-b.belly),abs(a.height-b.height),abs(a.weight-b.weight)
    local dt=abs((a.tone or .5)-(b.tone or .5))
    local maxW=max(a.weight or 0,b.weight or 0)
    local maxDw=min(1.51,max(.85,maxW*.12+.01))
    local samePattern=(a.pattern or 1)==(b.pattern or 1)
    local se=28*clamp(1-(de/1.85)^1.15,0,1)
    local sb=22*clamp(1-(db/2.25)^1.15,0,1)
    local sh=22*clamp(1-(dh/2.25)^1.15,0,1)
    local sw=10*clamp(1-(dw/maxDw)^1.10,0,1)
    local sp=samePattern and 10 or 0
    -- Pattern and colour compatibility also depend on surface and oil.
    if a.tree and b.tree then
        sp=sp*(1-.14*abs(a.skinGrade-b.skinGrade))
        dt=dt+.05*abs(a.oil-b.oil)
    end
    local diffFaces=differences(a,b)
    sp=max(0,sp-2*#diffFaces)
    local st=8*clamp(1-dt/.45,0,1)
    local pct=tenth(clamp(se+sb+sh+sw+sp+st,10,100))
    local dims={
        {key="edge",name="边宽",diff=de,score=se/28},
        {key="belly",name="肚宽",diff=db,score=sb/22},
        {key="height",name="桩高",diff=dh,score=sh/22},
        {key="weight",name="克重",diff=dw,score=sw/10},
        {key="pattern",name="形纹",same=samePattern and #diffFaces==0,score=sp/10,differences=diffFaces},
        {key="tone",name="皮色",diff=dt,score=st/8},
    }
    if not samePattern then
        return pct,dims,"筋纹不同，无法配对"
    end
    local diff=de+db+dh
    if de>1.81 or db>2.21 or dh>2.21 or diff>4.21 then
        return pct,dims,"尺寸相差太大"
    end
    if dw>maxDw then
        return pct,dims,"分量相差太大，手感失衡"
    end
    return pct,dims,nil
end
function D.pairPct(p)
    if not p or not p.b then return 0 end
    if p.card then return 100.0 end
    if p.matchPct then return p.matchPct end
    local pct=D.matchScore(p.a,p.b)
    return pct>0 and pct or 90.0
end
function D.pair(a,b,perks)
    local pct,dims,reason=D.matchScore(a,b)
    if reason then return nil,reason,pct,dims end
    local grade,mult
    if pct>=98.5 then
        grade="双生绝配"
        mult=4.30+(pct-98.5)*.40
    elseif pct>=95.5 then
        grade="天作之合"
        mult=3.45+(pct-95.5)*.28
    elseif pct>=90.0 then
        grade="六面精配"
        mult=2.65+(pct-90.0)*.145
    elseif pct>=82.0 then
        grade="上品佳配"
        mult=1.75+(pct-82.0)*.10
    else
        grade="顺手对"
        mult=1.12+max(0,pct-60)*.014
    end
    if Shape.rareRibs(a) then mult=mult+.55 end
    mult=math.floor(mult*100+.5)/100
    local sum=a.value+b.value
    local val=round(sum*mult)
    return {a=a,b=b,grade=grade,mult=mult,matchPct=pct,value=val,cost=a.cost+b.cost,gain=val-sum,dims=dims},nil,pct,dims
end
-- Finished singles have a dealer spread. Only a match with a player's own single earns a premium.
function D.shop(s)
    local list,candidates={},{}
    for _,w in ipairs(s.bag) do if D.validForPair(w) and not w.retail then candidates[#candidates+1]=w end end
    local target=candidates[#candidates]
    for i=1,3 do
        local a=target and (i==2 and target or candidates[int(s,1,#candidates)])
        local use=a and (i==2 or chance(s,.38))
        local w=D.fruit(s,use and a.type or int(s,1,#D.varieties),1,true)
        w.retail=true
        if use and (i==2 and (not s.taughtPair or chance(s,.26)) or chance(s,.09)) then
            local spread=not s.taughtPair and 1.18 or range(s,.48,2.35)
            local p=profiles[w.type]
            local function closest(k,target)
                local best,dist=nil,math.huge
                for _,code in ipairs(p.options[k]) do
                    local delta=abs(Shape.dimension(w.type,a.edge,k,code)-target)
                    if delta<dist then best,dist=code,delta end
                end
                return best
            end
            if a.bone then w.bone=a.bone end
            setSize(w,a.edge+range(s,-spread,spread),closest(4,a.height),closest(5,a.belly))
            w.defect,w.ripe=0,0
            if a.ribs==2 and not a.shortRib or #p.ribs>=4 and (a.ribs<4 or #p.ribs==6) then
                w.ribs,w.shortRib=a.ribs,a.shortRib
            end
            local sameGrain=chance(s,.90)
            if (not s.taughtPair or sameGrain) and Shape.allows(w.type,"grains",a.pattern) then
                w.pattern,w.tone=a.pattern,clamp(a.tone+range(s,-.15,.15),0,1)
            end
            s.taughtPair=true
        elseif w.defect~=0 then
            w.defect=0
        end
        w.ripe=0
        -- Only a finished dealer piece can already have been worked. Keep
        -- the offer deterministic, with no extra draw from the market RNG.
        if i==3 and not use and w.seed%4==0 then
            w.repair=2+floor(w.seed/1000)%3
        end
        Shape.set(w)
        w.cost=round(w.value*(chance(s,.024) and .96 or range(s,1.19,1.55)))
        list[#list+1]=w
    end
    return list
end
return D
