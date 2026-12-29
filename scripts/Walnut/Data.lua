-- ============================================================================
-- scripts/Walnut/Data.lua
-- 文玩核桃「赌青皮」专业数据模型、品种库、瑕疵库、相面线索生成、阴干缩尺与配对估价引擎
-- ============================================================================

local Data = {}

---@class VarietyDef
---@field id string
---@field name string
---@field shortName string
---@field origin string
---@field tier string
---@field price integer 单颗青皮价
---@field baseValue integer 40mm标准普品干果单只基准价
---@field meanEdge number 干果平均边宽(mm)
---@field edgeSpread number 尺寸标准差
---@field pileBias number 桩高/边宽均值(越小越矮桩)
---@field wideEdgeChance number 大宽边概率
---@field menJianChance number 闷尖概率
---@field chrysanthemumChance number 菊花底概率
---@field mutantChance number 多棱/连体突变总概率
---@field defectRate number 基础瑕疵概率
---@field yellowTipBias number 黄尖/白尖倾向(白狮子高)
---@field thickSkinRate number 厚皮小核陷阱率
---@field skinColor integer[] 白茬基底色 RGB
---@field patinaColor integer[] 十年老包浆目标色 RGB
---@field feature string 一句话专业特征
---@field riskTip string 挑果行家提示

---@type VarietyDef[]
Data.VARIETIES = {
    {
        id = "baishizi",
        name = "白狮子头",
        shortName = "白狮子",
        origin = "河北涞水",
        tier = "入门热门",
        price = 45,
        baseValue = 65,
        meanEdge = 40.8,
        edgeSpread = 2.4,
        pileBias = 0.87,
        wideEdgeChance = 0.45,
        menJianChance = 0.55,
        chrysanthemumChance = 0.15,
        mutantChance = 0.045,
        defectRate = 0.30,
        yellowTipBias = 0.48,
        thickSkinRate = 0.18,
        skinColor = { 214, 186, 138 },
        patinaColor = { 158, 34, 22 },
        feature = "天然矮桩、宽边十字尖、上色极快如红玛瑙",
        riskTip = "白尖/黄尖发生率高，但盘玩可慢慢追色；切忌碰暗褐阴皮。",
    },
    {
        id = "mopan",
        name = "磨盘狮子头",
        shortName = "磨盘狮",
        origin = "北京门头沟",
        tier = "经典稳健",
        price = 68,
        baseValue = 95,
        meanEdge = 41.5,
        edgeSpread = 2.3,
        pileBias = 0.86,
        wideEdgeChance = 0.52,
        menJianChance = 0.60,
        chrysanthemumChance = 0.20,
        mutantChance = 0.05,
        defectRate = 0.24,
        yellowTipBias = 0.22,
        thickSkinRate = 0.20,
        skinColor = { 198, 162, 114 },
        patinaColor = { 132, 32, 18 },
        feature = "老款矮桩闷尖、纹路深邃浑厚、出果较稳",
        riskTip = "皮质厚实耐盘，重点掂分量、防厚皮大傻个。",
    },
    {
        id = "guanmao",
        name = "闷尖老官帽",
        shortName = "老官帽",
        origin = "天津蓟县",
        tier = "赌桩博弈",
        price = 85,
        baseValue = 110,
        meanEdge = 42.4,
        edgeSpread = 2.7,
        pileBias = 0.96,
        wideEdgeChance = 0.68,
        menJianChance = 0.36,
        chrysanthemumChance = 0.10,
        mutantChance = 0.055,
        defectRate = 0.28,
        yellowTipBias = 0.25,
        thickSkinRate = 0.22,
        skinColor = { 204, 170, 120 },
        patinaColor = { 142, 38, 20 },
        feature = "大宽边如古人官帽、器型端庄，赌出矮桩翻倍涨",
        riskTip = "常规偏高桩，专挑青皮矮胖圆墩的果子博“矮桩闷尖”！",
    },
    {
        id = "sizuolou",
        name = "老树四座楼",
        shortName = "四座楼",
        origin = "河北涞水",
        tier = "市场硬通",
        price = 128,
        baseValue = 190,
        meanEdge = 42.8,
        edgeSpread = 2.9,
        pileBias = 0.89,
        wideEdgeChance = 0.56,
        menJianChance = 0.58,
        chrysanthemumChance = 0.88,
        mutantChance = 0.07,
        defectRate = 0.32,
        yellowTipBias = 0.20,
        thickSkinRate = 0.25,
        skinColor = { 206, 172, 118 },
        patinaColor = { 148, 28, 16 },
        feature = "标志性“菊花底”放射纹，45mm+大果精对炙手可热",
        riskTip = "青皮底平宽者菊花底更舒展；谨防捂果阴皮和湿果缩尺。",
    },
    {
        id = "nanjiangshi",
        name = "南疆石狮子头",
        shortName = "南疆石",
        origin = "河北涿鹿",
        tier = "高端老树",
        price = 260,
        baseValue = 420,
        meanEdge = 42.0,
        edgeSpread = 3.1,
        pileBias = 0.90,
        wideEdgeChance = 0.50,
        menJianChance = 0.48,
        chrysanthemumChance = 0.25,
        mutantChance = 0.085,
        defectRate = 0.38,
        yellowTipBias = 0.16,
        thickSkinRate = 0.32,
        skinColor = { 188, 146, 98 },
        patinaColor = { 118, 20, 14 },
        feature = "骨质如铁、压手瓷实、敲击如玉石，藏家顶级硬核品种",
        riskTip = "老树果青皮厚薄悬殊、阴皮与厚皮陷阱多，切好一对直破万元！",
    },
    {
        id = "malaosi",
        name = "深山野生马老四",
        shortName = "野生老树",
        origin = "燕山深处",
        tier = "孤品豪赌",
        price = 460,
        baseValue = 680,
        meanEdge = 42.6,
        edgeSpread = 3.6,
        pileBias = 0.88,
        wideEdgeChance = 0.58,
        menJianChance = 0.52,
        chrysanthemumChance = 0.32,
        mutantChance = 0.16,
        defectRate = 0.45,
        yellowTipBias = 0.14,
        thickSkinRate = 0.30,
        skinColor = { 182, 138, 92 },
        patinaColor = { 105, 16, 12 },
        feature = "纯野孤树，三棱/四棱/五棱/连体奇果频出，一刀暴富或归零",
        riskTip = "野生虫眼、歪果与极品异形并存！看准鼓棱、掂沉重再落刀。",
    },
}

---@type table<string, VarietyDef>
Data.VARIETY_MAP = {}
for _, v in ipairs(Data.VARIETIES) do
    Data.VARIETY_MAP[v.id] = v
end

---@class DefectDef
---@field id string
---@field name string
---@field fatal boolean 是否致命硬伤
---@field mult number 价值乘数
---@field desc string 行家白话解释

---@type table<string, DefectDef>
Data.DEFECTS = {
    yinpi_heavy = {
        id = "yinpi_heavy",
        name = "大面积阴皮",
        fatal = true,
        mult = 0.08,
        desc = "青皮磕碰捂烂，墨绿黑汁渗入核桃骨髓。盘一辈子也盘不掉，且越盘越黑！",
    },
    yinpi_spot = {
        id = "yinpi_spot",
        name = "局部阴皮斑",
        fatal = true,
        mult = 0.30,
        desc = "表皮浸染深褐黑斑，形成永久色差硬伤，老玩家基本一票否决。",
    },
    wormhole = {
        id = "wormhole",
        name = "虫眼蛀空",
        fatal = true,
        mult = 0.05,
        desc = "生长期被核桃举肢蛾等害虫蛀穿孔洞，内部中空无法盘玩，直接报废。",
    },
    hollow = {
        id = "hollow",
        name = "空壳糠籽",
        fatal = true,
        mult = 0.06,
        desc = "发育不良或早死果，轻飘飘如木炭泡沫，毫无骨质油性，敲击闷响。",
    },
    crack_big = {
        id = "crack_big",
        name = "贯穿大裂",
        fatal = true,
        mult = 0.08,
        desc = "天生或阴干失水过急导致的贯穿裂缝，结构毁坏，基本失去文玩价值。",
    },
    deformed = {
        id = "deformed",
        name = "严重歪嘴畸形",
        fatal = true,
        mult = 0.16,
        desc = "非观赏异形，而是发育塌陷、左右严重不对称的歪瓜裂枣，难以配对。",
    },
    knife_scar = {
        id = "knife_scar",
        name = "剥皮刀伤",
        fatal = true,
        mult = 0.24,
        desc = "开青皮时下刀过猛过深，削伤核桃主棱或壳面，留下不可逆白痕硬伤！",
    },
    yellow_tip = {
        id = "yellow_tip",
        name = "黄尖/白尖",
        fatal = false,
        mult = 0.72,
        desc = "尖端成熟度略欠，呈浅白/淡黄色（白狮子常见）。长期盘玩可慢慢追色过渡。",
    },
    yellow_skin = {
        id = "yellow_skin",
        name = "轻度黄皮",
        fatal = false,
        mult = 0.76,
        desc = "下树偏早留下的浅黄斑纹，比阴皮温和得多，汗手盘久了色差会逐渐缩小。",
    },
    weak_tip = {
        id = "weak_tip",
        name = "轻微虚尖",
        fatal = false,
        mult = 0.82,
        desc = "顶尖内部略空较脆，文盘轻揉无大碍，切忌武盘磕碰断尖。",
    },
    bottom_leak = {
        id = "bottom_leak",
        name = "脐部微漏底",
        fatal = false,
        mult = 0.78,
        desc = "底部果脐处有微小细孔或浅纹，不影响手感，但收藏级玩家会挑剔。",
    },
}

-- 异形/棱数定义
Data.RIB_INFO = {
    [2] = { name = "标准二棱", short = "二棱", mult = 1.0, rarity = "common", desc = "经典对开双主棱，讲究对称与六面精配。" },
    [3] = { name = "天然三棱", short = "三棱", mult = 5.5, rarity = "epic", desc = "基因突变长出三条贯穿主棱，俯视似奔驰车标，单只即可翻数倍大赚！" },
    [4] = { name = "珍稀四棱", short = "四棱", mult = 11.0, rarity = "legendary", desc = "万中挑一的天然四条主棱，十字星俯视造型，高端藏家重金追捧！" },
    [5] = { name = "绝世五棱", short = "五棱", mult = 24.0, rarity = "mythic", desc = "凤毛麟角的五星连珠神果，文玩核桃界“帝王绿”级史诗孤品！" },
    [6] = { name = "连体双胞胎", short = "连体", mult = 18.0, rarity = "mythic", desc = "两颗核桃天然生长连为一体的绝版异形奇珍，可遇不可求！" },
}

-- 骨质皮质等级
Data.QUALITY_LEVELS = {
    [1] = { name = "夹生糠骨", mult = 0.35, sound = "hollow", desc = "未熟透，发轻发糠，敲击闷响，阴干极易开裂。" },
    [2] = { name = "偏轻薄骨", mult = 0.70, sound = "mid", desc = "骨质一般，盘玩上色偏慢，手感较轻。" },
    [3] = { name = "标准姜黄皮", mult = 1.00, sound = "mid", desc = "成熟度合格，皮色自然，中规中矩的日常盘玩料。" },
    [4] = { name = "油润红皮硬骨", mult = 1.45, sound = "good", desc = "油性充足、分量压手，敲击声清脆，盘后红润透亮。" },
    [5] = { name = "老树玉化瓷骨", mult = 2.10, sound = "good", desc = "顶级老树密度，沉如顽石，互敲如玉磬清响，盘出牛筋红玛瑙！" },
}

-- 行话宝典分类数据（科普专业性核心！）
Data.GLOSSARY = {
    {
        category = "一、挑青皮“相面”门道",
        items = {
            { term = "赌青皮（一刀富一刀穷）", text = "刚下树的文玩核桃包着厚绿色果肉（青皮），先交钱再切皮揭晓结果，形同文玩界赌石。" },
            { term = "观皮色（避暗褐黑斑）", text = "鲜果青白有光泽；若青皮有磕碰黑斑或发软发暗，汁液极易渗入壳内形成致命“阴皮”。" },
            { term = "摸皮厚（防厚皮大傻个）", text = "有些青皮看着 55mm 巨大，其实青皮厚达 1.5cm，剥完核桃只有 37mm，叫“厚皮小核”。" },
            { term = "看鼓棱（博三棱四棱）", text = "青皮若有三向/四向对称鼓包，可能藏着珍稀三棱/四棱，但也可能是发育畸形的歪果。" },
            { term = "掂重听声（辨骨质）", text = "同等大小越压手骨质越密实；轻飘或摇晃有空响，极可能是空壳糠籽或虫蛀果。" },
        },
    },
    {
        category = "二、好核桃五大标尺（对/个/形/质/纹）",
        items = {
            { term = "矮桩 vs 高桩", text = "“桩”指核桃高度。高度明显矮于边宽、胖嘟嘟圆润的叫“矮桩”，身价远高于瘦长“高桩”。" },
            { term = "闷尖 & 大宽边", text = "顶部尖儿内收不扎手叫“闷尖”；两条主棱宽厚气派叫“大宽边”，都是高溢价加分项。" },
            { term = "菊花底", text = "核桃底部果脐四周纹路如菊花放射舒展，是“四座楼”品种最值钱的标志性特征。" },
            { term = "尺寸暴涨曲线", text = "40~43mm 是主流通货；45mm 以上步入精品；48mm~50mm+ 巨无霸每大 1mm 价格呈指数级暴涨！" },
            { term = "六面精配（核心灵魂）", text = "核桃成对盘玩！两颗三围误差≤0.5mm、克重差≤0.5g、纹路对称叫“六面精配”，总价是单只的 2.5~3.5 倍！" },
        },
    },
    {
        category = "三、致命硬伤 vs 可救瑕疵",
        items = {
            { term = "阴皮（头号杀手）", text = "黑绿青皮汁浸入壳体。行话“宁要黄尖不要阴皮”——阴皮盘十年也消不掉，反而越盘越黑！" },
            { term = "黄尖 / 黄皮（轻度）", text = "下树偏早导致局部木质未全熟，色偏白黄。虽打 7 折，但长期盘玩上色后能自然过渡追近。" },
            { term = "剥皮刀伤", text = "切青皮用力过猛切进核桃壳里，留下不可逆刀口，好果直接变残次。" },
            { term = "虫眼 / 糠籽 / 大裂", text = "虫蛀空洞、空壳发飘、贯穿裂纹都属于致命废品，直接开垮归零。" },
        },
    },
    {
        category = "四、湿果阴干的“二次开奖”",
        items = {
            { term = "缩尺（缩水 3%~5%）", text = "刚剥出的湿果含水饱满，阴干 7 天后会缩小 1~2mm！湿果量出 45.2mm 干后跌破 44mm 很常见。" },
            { term = "掉称（减重 8%~15%）", text = "水分蒸发导致克重下降。干后依然压手瓷实才是真好骨质。" },
            { term = "阴干开裂", text = "没长熟的夹生果或见风太急，在阴干途中会“啪”地爆裂，所以老玩家说“不干透不算赢”。" },
        },
    },
}

-- ============================================================================
-- 随机工具（确定性友好的局部工具函数）
-- ============================================================================
local nextId_ = 100

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function Round1(v)
    return math.floor(v * 10 + 0.5) / 10
end

local function RandNormal(mean, std)
    local u1 = math.max(1e-6, math.random())
    local u2 = math.random()
    local z = math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2)
    return mean + z * std
end

-- ============================================================================
-- 核桃生成（先生成真实内在属性，再反推因果一致的青皮相面线索！）
-- ============================================================================

---@class WalnutClues
---@field outerDia number 青皮外径 mm
---@field outerHeight number 青皮外高 mm
---@field skinFeel string "薄皮贴骨"|"皮厚适中"|"厚皮发木"
---@field skinFeelLevel integer 1=薄 2=中 3=厚
---@field skinColorTag string "青白鲜亮"|"泛浅嫩黄"|"局部暗褐斑"|"黑青淤伤"
---@field skinColorRisk integer 0=鲜亮 1=略嫩 2=暗褐预警 3=重淤高危
---@field shapeTag string 外观形态描述
---@field bulgeHint integer 0=圆润 1=略瘦长 2=三向隐棱 3=四向/多向鼓包 4=双联凸起 5=略显歪斜
---@field weightGrams number 青皮湿重(克)
---@field weightTag string "沉甸压手"|"分量适中"|"轻飘发空"
---@field shakeSound string "实心无响"|"隐约微晃"|"明显空响"
---@field inspected table<string, boolean> 已执行的相面手段

---@class Walnut
---@field id integer
---@field varietyId string
---@field varietyName string
---@field origin string
---@field seed integer 渲染纹路固定随机种子
---@field ribs integer 2/3/4/5/6(6=连体)
---@field buyPrice integer 买这颗青皮花了多少钱
---@field skinThickness number 单侧青皮厚度 mm
---@field wetEdge number 湿果边宽
---@field wetBelly number 湿果肚宽
---@field wetHeight number 湿果桩高
---@field wetWeight number 湿果克重
---@field dryEdge number 干果边宽
---@field dryBelly number 干果肚宽
---@field dryHeight number 干果桩高
---@field dryWeight number 干果克重
---@field shrinkRate number 缩尺率
---@field weightDropRate number 掉称率
---@field pileRatio number 桩高/边宽
---@field pileType string "极品大矮桩"|"标准矮桩"|"端正中桩"|"瘦长高桩"
---@field tipType string "闷尖"|"圆尖"|"尖嘴"
---@field edgeType string "大宽边"|"厚实边"|"普通边"
---@field hasChrysanthemum boolean 是否菊花底
---@field fullMeat boolean 是否满肉饱满
---@field quality integer 1..5 骨质皮质等级
---@field patternScore number 0.7..1.35 纹路清晰深邃度
---@field defects string[] 瑕疵 id 列表
---@field willCrackOnDry boolean 阴干时是否会开裂
---@field isDried boolean 是否已完成阴干
---@field stage string "stall"|"carving"|"brushing"|"measured"|"dried"
---@field estimatedValue integer 当前估值
---@field valueBreakdown string[] 估价拆解明细
---@field verdictTag string 盈亏评语
---@field clues WalnutClues 青皮相面外观线索
---@field defectVisuals table[] 渲染用瑕疵坐标点（阴皮斑/虫眼/刀伤/裂纹位置）

--- 依据核桃内在属性生成瑕疵的固定渲染点位（确保视觉与逻辑严格对应）
local function BuildDefectVisuals(seed, defects)
    local rng = RandomGenerator()
    rng:SetSeed(seed + 7919)
    local visuals = {}
    for _, dId in ipairs(defects) do
        if dId == "yinpi_heavy" then
            for i = 1, 3 do
                table.insert(visuals, {
                    kind = "yinpi_heavy",
                    nx = rng:Range(-0.48, 0.48),
                    ny = rng:Range(-0.45, 0.45),
                    nr = rng:Range(0.24, 0.38),
                    rot = rng:Range(0, 6.28),
                })
            end
        elseif dId == "yinpi_spot" then
            table.insert(visuals, {
                kind = "yinpi_spot",
                nx = rng:Range(-0.42, 0.42),
                ny = rng:Range(-0.35, 0.40),
                nr = rng:Range(0.14, 0.22),
                rot = rng:Range(0, 6.28),
            })
        elseif dId == "yellow_skin" then
            table.insert(visuals, {
                kind = "yellow_skin",
                nx = rng:Range(-0.42, 0.42),
                ny = rng:Range(-0.35, 0.38),
                nr = rng:Range(0.18, 0.28),
                rot = rng:Range(0, 6.28),
            })
        elseif dId == "yellow_tip" then
            table.insert(visuals, { kind = "yellow_tip", nx = 0, ny = -0.82, nr = 0.24, rot = 0 })
        elseif dId == "wormhole" then
            table.insert(visuals, {
                kind = "wormhole",
                nx = rng:Range(-0.35, 0.35),
                ny = rng:Range(-0.25, 0.35),
                nr = rng:Range(0.08, 0.12),
                rot = 0,
            })
        elseif dId == "crack_big" then
            table.insert(visuals, {
                kind = "crack_big",
                nx = rng:Range(-0.20, 0.20),
                ny = rng:Range(-0.55, -0.35),
                nr = rng:Range(0.75, 1.05),
                rot = rng:Range(-0.28, 0.28),
            })
        elseif dId == "knife_scar" then
            table.insert(visuals, {
                kind = "knife_scar",
                nx = rng:Range(-0.30, 0.30),
                ny = rng:Range(-0.25, 0.25),
                nr = rng:Range(0.32, 0.48),
                rot = rng:Range(-0.9, 0.9),
            })
        end
    end
    return visuals
end

--- 计算单只核桃估价与详细专业拆解
---@param w Walnut
function Data.RecalculateValuation(w)
    local vdef = Data.VARIETY_MAP[w.varietyId] or Data.VARIETIES[1]
    local edge = w.isDried and w.dryEdge or w.wetEdge
    local breakdown = {}

    -- 1. 尺寸系数：40mm 以下递减，40mm 以上每 +1mm 显著抬升，45mm+ 指数飙升
    local sizeMult = 1.0
    if edge < 38.0 then
        sizeMult = math.max(0.28, 0.55 - (38.0 - edge) * 0.08)
    elseif edge < 40.0 then
        sizeMult = 0.55 + (edge - 38.0) * 0.225
    elseif edge <= 43.0 then
        sizeMult = 1.0 + (edge - 40.0) * 0.38
    elseif edge <= 46.0 then
        sizeMult = 2.14 + (edge - 43.0) * 0.85
    elseif edge <= 49.0 then
        sizeMult = 4.69 + (edge - 46.0) * 1.95
    else
        sizeMult = 10.54 + (edge - 49.0) * 3.80
    end
    table.insert(breakdown, string.format("品种底价 ¥%d × 尺寸(%.1fmm) ×%.2f", vdef.baseValue, edge, sizeMult))

    -- 2. 桩型 + 尖型 + 宽边 + 菊花底
    local shapeMult = 1.0
    if w.pileType == "极品大矮桩" then
        shapeMult = shapeMult * 1.65
    elseif w.pileType == "标准矮桩" then
        shapeMult = shapeMult * 1.25
    elseif w.pileType == "瘦长高桩" then
        shapeMult = shapeMult * 0.65
    end
    if w.tipType == "闷尖" then
        shapeMult = shapeMult * 1.20
    elseif w.tipType == "尖嘴" then
        shapeMult = shapeMult * 0.82
    end
    if w.edgeType == "大宽边" then
        shapeMult = shapeMult * 1.22
    elseif w.edgeType == "厚实边" then
        shapeMult = shapeMult * 1.08
    end
    if w.hasChrysanthemum then
        shapeMult = shapeMult * (w.varietyId == "sizuolou" and 1.28 or 1.15)
    end
    if w.fullMeat then
        shapeMult = shapeMult * 1.14
    end
    local shapeTags = w.pileType .. "·" .. w.tipType .. "·" .. w.edgeType
    if w.hasChrysanthemum then shapeTags = shapeTags .. "·菊花底" end
    table.insert(breakdown, string.format("形制(%s) ×%.2f", shapeTags, shapeMult))

    -- 3. 骨质与纹路
    local qInfo = Data.QUALITY_LEVELS[w.quality] or Data.QUALITY_LEVELS[3]
    local qMult = qInfo.mult * w.patternScore
    table.insert(breakdown, string.format("骨质(%s)与纹路 ×%.2f", qInfo.name, qMult))

    -- 4. 棱数 / 异形突变
    local ribInfo = Data.RIB_INFO[w.ribs] or Data.RIB_INFO[2]
    local ribMult = ribInfo.mult
    if w.ribs ~= 2 then
        table.insert(breakdown, string.format("珍稀异形(%s) ×%.1f！", ribInfo.name, ribMult))
    end

    -- 5. 瑕疵折损
    local defectMult = 1.0
    local hasFatal = false
    if #w.defects == 0 then
        defectMult = 1.18
        table.insert(breakdown, "全品无瑕(无黄无阴无裂) ×1.18")
    else
        local names = {}
        for _, dId in ipairs(w.defects) do
            local d = Data.DEFECTS[dId]
            if d then
                defectMult = defectMult * d.mult
                if d.fatal then hasFatal = true end
                table.insert(names, d.name)
            end
        end
        table.insert(breakdown, string.format("瑕疵折损(%s) ×%.2f", table.concat(names, "/"), defectMult))
    end

    local rawVal = vdef.baseValue * sizeMult * shapeMult * qMult * ribMult * defectMult
    if hasFatal then
        rawVal = math.min(rawVal, math.max(15, w.buyPrice * 0.45))
    end
    w.estimatedValue = math.max(5, math.floor(rawVal + 0.5))
    w.valueBreakdown = breakdown

    -- 盈亏判定标签
    local ratio = w.estimatedValue / math.max(1, w.buyPrice)
    if hasFatal or ratio < 0.35 then
        w.verdictTag = "彻底开垮"
    elseif ratio < 0.85 then
        w.verdictTag = "小亏试手"
    elseif ratio < 1.35 then
        w.verdictTag = "稳健保本"
    elseif ratio < 3.0 then
        w.verdictTag = "喜迎小涨"
    elseif ratio < 8.0 then
        w.verdictTag = "一刀大赚！"
    else
        w.verdictTag = "史诗暴涨！"
    end

    return w.estimatedValue
end

--- 生成一颗青皮核桃（含完整内在真实数据 + 因果一致的青皮线索）
---@param varietyId string
---@return Walnut
function Data.GenerateGreenWalnut(varietyId)
    local vdef = Data.VARIETY_MAP[varietyId] or Data.VARIETIES[1]
    nextId_ = nextId_ + 1
    local seed = math.random(10000, 999999)

    -- 1. 决定棱数/异形
    local ribs = 2
    local mRoll = math.random()
    if mRoll < vdef.mutantChance then
        local sub = math.random()
        if sub < 0.62 then
            ribs = 3 -- 三棱
        elseif sub < 0.84 then
            ribs = 4 -- 四棱
        elseif sub < 0.94 then
            ribs = 6 -- 连体双胞胎
        else
            ribs = 5 -- 五棱神品
        end
    end

    -- 2. 决定干果尺寸（干果为真实内在，再反推湿果）
    local dryEdge = Clamp(RandNormal(vdef.meanEdge, vdef.edgeSpread), 34.5, 51.8)
    -- 偶尔出现巨无霸爆发
    if math.random() < 0.06 then
        dryEdge = Clamp(dryEdge + math.random() * 3.5 + 1.5, 44.5, 52.5)
    end
    local dryBelly = Clamp(dryEdge + RandNormal(-0.8, 1.3), dryEdge - 3.5, dryEdge + 2.8)
    local pileRatio = Clamp(RandNormal(vdef.pileBias, 0.075), 0.74, 1.15)
    local dryHeight = Clamp(dryEdge * pileRatio, 30.0, 54.0)

    dryEdge = Round1(dryEdge)
    dryBelly = Round1(dryBelly)
    dryHeight = Round1(dryHeight)
    pileRatio = dryHeight / dryEdge

    -- 缩尺率（3.0% ~ 5.5%）反推湿果尺寸
    local shrinkRate = 0.030 + math.random() * 0.025
    local wetEdge = Round1(dryEdge / (1.0 - shrinkRate))
    local wetBelly = Round1(dryBelly / (1.0 - shrinkRate))
    local wetHeight = Round1(dryHeight / (1.0 - shrinkRate))

    -- 3. 桩型、尖型、边型、菊花底、满肉
    local pileType = "端正中桩"
    if pileRatio <= 0.84 then
        pileType = "极品大矮桩"
    elseif pileRatio <= 0.92 then
        pileType = "标准矮桩"
    elseif pileRatio > 1.00 then
        pileType = "瘦长高桩"
    end

    local tipType = "圆尖"
    local tRoll = math.random()
    if tRoll < vdef.menJianChance then
        tipType = "闷尖"
    elseif tRoll > 0.82 then
        tipType = "尖嘴"
    end

    local edgeType = "普通边"
    local eRoll = math.random()
    if eRoll < vdef.wideEdgeChance * 0.55 then
        edgeType = "大宽边"
    elseif eRoll < vdef.wideEdgeChance then
        edgeType = "厚实边"
    end

    local hasChrysanthemum = math.random() < vdef.chrysanthemumChance
    local fullMeat = math.random() < 0.52

    -- 4. 骨质与克重
    local qRoll = math.random()
    local quality = 3
    if qRoll < 0.10 then
        quality = 1
    elseif qRoll < 0.28 then
        quality = 2
    elseif qRoll < 0.65 then
        quality = 3
    elseif qRoll < 0.89 then
        quality = 4
    else
        quality = 5
    end
    -- 南疆石和老树骨质整体更高一档
    if (varietyId == "nanjiangshi" or varietyId == "malaosi") and quality < 5 and math.random() < 0.45 then
        quality = quality + 1
    end

    local volFactor = (dryEdge * dryBelly * dryHeight) / (41.0 * 40.0 * 37.0)
    local densityBase = 13.5 + quality * 3.1 + (fullMeat and 1.8 or 0.0)
    local dryWeight = Round1(Clamp(volFactor * densityBase + RandNormal(0, 1.1), 8.5, 42.0))
    local weightDropRate = 0.08 + math.random() * 0.075
    local wetWeight = Round1(dryWeight / (1.0 - weightDropRate))

    local patternScore = Round1(Clamp(0.82 + math.random() * 0.48 + (fullMeat and 0.08 or 0), 0.72, 1.35))

    -- 5. 瑕疵生成
    ---@type string[]
    local defects = {}
    local hasDefect = function(id)
        for _, d in ipairs(defects) do
            if d == id then return true end
        end
        return false
    end

    if quality == 1 and math.random() < 0.55 then
        table.insert(defects, "hollow")
        dryWeight = Round1(dryWeight * 0.58)
        wetWeight = Round1(wetWeight * 0.65)
    end

    if math.random() < vdef.defectRate then
        local dRoll = math.random()
        if dRoll < 0.20 then
            table.insert(defects, "yinpi_heavy")
        elseif dRoll < 0.36 then
            table.insert(defects, "yinpi_spot")
        elseif dRoll < 0.46 then
            table.insert(defects, "wormhole")
        elseif dRoll < 0.55 and ribs == 2 then
            table.insert(defects, "deformed")
        elseif dRoll < 0.55 + vdef.yellowTipBias * 0.35 then
            table.insert(defects, "yellow_tip")
        elseif dRoll < 0.78 then
            table.insert(defects, "yellow_skin")
        elseif dRoll < 0.90 then
            table.insert(defects, "weak_tip")
        else
            table.insert(defects, "bottom_leak")
        end
    end
    -- 白狮子额外黄尖倾向
    if vdef.yellowTipBias > 0.35 and not hasDefect("yellow_tip") and math.random() < 0.22 then
        table.insert(defects, "yellow_tip")
    end

    -- 阴干是否开裂（骨质差/夹生果高危，正常好果极低）
    local willCrackOnDry = false
    if quality == 1 then
        willCrackOnDry = math.random() < 0.42
    elseif quality == 2 then
        willCrackOnDry = math.random() < 0.14
    else
        willCrackOnDry = math.random() < 0.03
    end

    -- 6. 决定青皮厚度（薄皮贴骨 vs 厚皮大傻个陷阱！）
    local skinThickness = 4.2 + math.random() * 1.8
    local skinFeelLevel = 2
    local skinFeel = "皮厚适中"
    if math.random() < vdef.thickSkinRate then
        -- 厚皮小核陷阱！单侧青皮厚达 6.5 ~ 8.8 mm（外径比内果多 13~17mm）
        skinThickness = 6.5 + math.random() * 2.3
        skinFeelLevel = 3
        skinFeel = "厚皮发木（慎防小核）"
    elseif math.random() < 0.34 then
        -- 优质薄皮
        skinThickness = 2.6 + math.random() * 1.3
        skinFeelLevel = 1
        skinFeel = "薄皮贴骨（出大果）"
    end

    local outerDia = Round1(wetEdge + skinThickness * 2.0 + RandNormal(0, 0.4))
    local outerHeight = Round1(wetHeight + skinThickness * 2.0 + RandNormal(0, 0.4))

    -- 7. 因果一致地反推青皮外观线索（留约 15% 的赌石迷雾！）
    local skinColorRisk = 0
    local skinColorTag = "青白鲜亮"
    if hasDefect("yinpi_heavy") then
        if math.random() < 0.80 then
            skinColorRisk = 3
            skinColorTag = "黑青淤伤（极易阴皮！）"
        else
            skinColorRisk = 2
            skinColorTag = "局部暗褐斑（高风险）"
        end
    elseif hasDefect("yinpi_spot") then
        if math.random() < 0.72 then
            skinColorRisk = 2
            skinColorTag = "局部暗褐斑（疑似阴皮）"
        else
            skinColorRisk = 0
            skinColorTag = "青白鲜亮" -- 暗藏阴皮的赌性
        end
    elseif hasDefect("yellow_tip") or hasDefect("yellow_skin") then
        if math.random() < 0.72 then
            skinColorRisk = 1
            skinColorTag = "泛浅嫩黄（采摘偏早）"
        end
    elseif math.random() < 0.08 then
        -- 假警报：青皮表层擦伤但未渗进壳内
        skinColorRisk = 2
        skinColorTag = "表皮微褐（虚惊或阴皮）"
    end

    local bulgeHint = 0
    local shapeTag = "圆胖端正、底蒂宽平"
    if ribs == 3 then
        bulgeHint = 2
        shapeTag = "隐现三向对称鼓棱！"
    elseif ribs == 4 or ribs == 5 then
        bulgeHint = 3
        shapeTag = "顶部呈多向方棱鼓包！"
    elseif ribs == 6 then
        bulgeHint = 4
        shapeTag = "罕见双联并蒂凸起！"
    elseif hasDefect("deformed") then
        -- 歪果也可能冒充鼓包诱惑新手，或明显歪斜
        if math.random() < 0.35 then
            bulgeHint = 2
            shapeTag = "侧面异样鼓包（异形或畸形？）"
        else
            bulgeHint = 5
            shapeTag = "蒂偏嘴歪、左右失衡"
        end
    elseif pileType == "瘦长高桩" then
        bulgeHint = 1
        shapeTag = "青皮偏长如橄榄（恐出高桩）"
    elseif pileType == "极品大矮桩" then
        bulgeHint = 0
        shapeTag = "圆墩扁胖、平底宽蒂（矮桩相）"
    end

    -- 青皮总重量（湿核重 + 青皮果肉重）
    local skinMass = (outerDia * outerDia * outerHeight - wetEdge * wetBelly * wetHeight) * 0.00058
    local greenWeight = Round1(math.max(24.0, wetWeight + skinMass))
    local expectedMass = (outerDia * outerDia * outerHeight) * 0.00068
    local weightRatio = greenWeight / math.max(1.0, expectedMass)

    local weightTag = "分量适中"
    local shakeSound = "实心无响"
    if hasDefect("hollow") or hasDefect("wormhole") then
        greenWeight = Round1(greenWeight * 0.72)
        weightTag = "轻飘发空（谨防糠籽/虫蛀）"
        shakeSound = math.random() < 0.80 and "明显空响（危险！）" or "隐约微晃"
    elseif quality >= 4 and weightRatio >= 0.96 then
        weightTag = "沉甸压手（骨质极佳）"
        shakeSound = "实心瓷实、毫无晃感"
    elseif quality <= 2 then
        weightTag = "手感略轻（骨质偏薄）"
        shakeSound = math.random() < 0.45 and "隐约微晃" or "实心无响"
    end

    ---@type Walnut
    local w = {
        id = nextId_,
        varietyId = vdef.id,
        varietyName = vdef.name,
        origin = vdef.origin,
        seed = seed,
        ribs = ribs,
        buyPrice = vdef.price,
        skinThickness = Round1(skinThickness),
        wetEdge = wetEdge,
        wetBelly = wetBelly,
        wetHeight = wetHeight,
        wetWeight = wetWeight,
        dryEdge = dryEdge,
        dryBelly = dryBelly,
        dryHeight = dryHeight,
        dryWeight = dryWeight,
        shrinkRate = shrinkRate,
        weightDropRate = weightDropRate,
        pileRatio = pileRatio,
        pileType = pileType,
        tipType = tipType,
        edgeType = edgeType,
        hasChrysanthemum = hasChrysanthemum,
        fullMeat = fullMeat,
        quality = quality,
        patternScore = patternScore,
        defects = defects,
        willCrackOnDry = willCrackOnDry,
        isDried = false,
        stage = "stall",
        estimatedValue = 0,
        valueBreakdown = {},
        verdictTag = "",
        clues = {
            outerDia = outerDia,
            outerHeight = outerHeight,
            skinFeel = skinFeel,
            skinFeelLevel = skinFeelLevel,
            skinColorTag = skinColorTag,
            skinColorRisk = skinColorRisk,
            shapeTag = shapeTag,
            bulgeHint = bulgeHint,
            weightGrams = greenWeight,
            weightTag = weightTag,
            shakeSound = shakeSound,
            inspected = {},
        },
        defectVisuals = BuildDefectVisuals(seed, defects),
    }

    Data.RecalculateValuation(w)
    return w
end

--- 生成一筐 6 颗青皮（保证同一筐里有天然接近可赌“配对”的，也有带诱惑线索的高风险果）
---@param varietyId string
---@return Walnut[]
function Data.GenerateStallBasket(varietyId)
    ---@type Walnut[]
    local basket = {}
    for i = 1, 6 do
        basket[i] = Data.GenerateGreenWalnut(varietyId)
    end
    -- 让第 1、2 颗或随机两颗有更高概率出现外观接近的双胞胎，还原“同一棵树挑配对”的真实乐趣
    if math.random() < 0.70 then
        local a = basket[1]
        local b = basket[2]
        if a.ribs == 2 and b.ribs == 2 then
            local targetEdge = Round1(Clamp(a.dryEdge + RandNormal(0, 0.35), 35.0, 51.5))
            local targetBelly = Round1(Clamp(a.dryBelly + RandNormal(0, 0.30), 34.0, 52.0))
            local targetHeight = Round1(Clamp(a.dryHeight + RandNormal(0, 0.25), 31.0, 52.0))
            b.dryEdge = targetEdge
            b.dryBelly = targetBelly
            b.dryHeight = targetHeight
            b.wetEdge = Round1(targetEdge / (1.0 - b.shrinkRate))
            b.wetBelly = Round1(targetBelly / (1.0 - b.shrinkRate))
            b.wetHeight = Round1(targetHeight / (1.0 - b.shrinkRate))
            b.pileRatio = b.dryHeight / b.dryEdge
            if b.pileRatio <= 0.84 then b.pileType = "极品大矮桩"
            elseif b.pileRatio <= 0.92 then b.pileType = "标准矮桩"
            elseif b.pileRatio > 1.00 then b.pileType = "瘦长高桩"
            else b.pileType = "端正中桩" end
            b.clues.outerDia = Round1(b.wetEdge + b.skinThickness * 2.0 + RandNormal(0, 0.35))
            b.clues.outerHeight = Round1(b.wetHeight + b.skinThickness * 2.0 + RandNormal(0, 0.35))
            Data.RecalculateValuation(b)
        end
    end
    -- 打乱顺序，避免玩家永远只点第1、2颗
    for i = #basket, 2, -1 do
        local j = math.random(1, i)
        basket[i], basket[j] = basket[j], basket[i]
    end
    return basket
end

--- 给核桃添加剥皮刀伤（玩家控刀失误时调用）
---@param w Walnut
function Data.ApplyKnifeDamage(w)
    for _, d in ipairs(w.defects) do
        if d == "knife_scar" then return false end
    end
    table.insert(w.defects, "knife_scar")
    w.defectVisuals = BuildDefectVisuals(w.seed, w.defects)
    Data.RecalculateValuation(w)
    return true
end

--- 执行阴干结算（缩尺、掉称、阴干开裂检定）
---@param w Walnut
---@return boolean cracked 是否阴干开裂
function Data.FinishDrying(w)
    w.isDried = true
    w.stage = "dried"
    local cracked = false
    if w.willCrackOnDry then
        local already = false
        for _, d in ipairs(w.defects) do
            if d == "crack_big" then already = true end
        end
        if not already then
            table.insert(w.defects, "crack_big")
            w.defectVisuals = BuildDefectVisuals(w.seed, w.defects)
            cracked = true
        end
    end
    Data.RecalculateValuation(w)
    return cracked
end

-- ============================================================================
-- 双果配对精算（核心灵魂：展示六面精配如何让总价值暴涨 2.5~3.5 倍！）
-- ============================================================================

---@class PairEval
---@field canPair boolean
---@field grade string
---@field gradeCode string "perfect"|"great"|"normal"|"poor"|"invalid"
---@field multiplier number
---@field dEdge number
---@field dBelly number
---@field dHeight number
---@field dWeight number
---@field sumDiff number
---@field singleSum integer
---@field pairValue integer
---@field summary string

---@param a Walnut
---@param b Walnut
---@return PairEval
function Data.EvaluatePair(a, b)
    local dEdge = Round1(math.abs(a.dryEdge - b.dryEdge))
    local dBelly = Round1(math.abs(a.dryBelly - b.dryBelly))
    local dHeight = Round1(math.abs(a.dryHeight - b.dryHeight))
    local dWeight = Round1(math.abs(a.dryWeight - b.dryWeight))
    local sumDiff = Round1(dEdge + dBelly + dHeight)
    local singleSum = a.estimatedValue + b.estimatedValue

    if a.varietyId ~= b.varietyId then
        return {
            canPair = false, grade = "品种不同·不可配对", gradeCode = "invalid",
            multiplier = 1.0, dEdge = dEdge, dBelly = dBelly, dHeight = dHeight, dWeight = dWeight,
            sumDiff = sumDiff, singleSum = singleSum, pairValue = singleSum,
            summary = "文玩配对讲究同树同种，不同品种上色和纹路不同步，无法成对。",
        }
    end
    if a.ribs ~= b.ribs then
        return {
            canPair = false, grade = "棱数不同·不可配对", gradeCode = "invalid",
            multiplier = 1.0, dEdge = dEdge, dBelly = dBelly, dHeight = dHeight, dWeight = dWeight,
            sumDiff = sumDiff, singleSum = singleSum, pairValue = singleSum,
            summary = "二棱与三棱/四棱无法凑对；若能凑齐一对同棱三棱/四棱，将是天价绝配！",
        }
    end
    if a.ribs == 6 then
        return {
            canPair = false, grade = "连体孤品·独玩珍藏", gradeCode = "invalid",
            multiplier = 1.0, dEdge = dEdge, dBelly = dBelly, dHeight = dHeight, dWeight = dWeight,
            sumDiff = sumDiff, singleSum = singleSum, pairValue = singleSum,
            summary = "连体双胞胎属于单只独玩观赏奇珍，本身已自带超高孤品身价。",
        }
    end

    -- 检查是否存在致命硬伤
    local function hasFatal(w)
        for _, dId in ipairs(w.defects) do
            local d = Data.DEFECTS[dId]
            if d and d.fatal then return true end
        end
        return false
    end
    if hasFatal(a) or hasFatal(b) then
        return {
            canPair = false, grade = "含致命硬伤·配对失败", gradeCode = "poor",
            multiplier = 1.0, dEdge = dEdge, dBelly = dBelly, dHeight = dHeight, dWeight = dWeight,
            sumDiff = sumDiff, singleSum = singleSum, pairValue = singleSum,
            summary = "其中至少一颗存在阴皮/虫眼/裂纹/刀伤等致命硬伤，拆成单只更划算。",
        }
    end

    -- 配对等级判定（贴合真实文玩卡尺误差标准！）
    local grade, gradeCode, mult, summary
    if dEdge <= 0.5 and dBelly <= 0.5 and dHeight <= 0.4 and sumDiff <= 1.2 and dWeight <= 1.2 then
        grade = "天作之合 · 六面精配"
        gradeCode = "perfect"
        mult = (a.ribs >= 3) and 3.8 or 3.1
        if a.pileType == b.pileType and a.tipType == b.tipType then
            mult = mult + 0.3
        end
        summary = "边、肚、高三围严丝合缝，克重与桩型如双胞胎！收藏级精配，身价暴涨！"
    elseif dEdge <= 1.0 and dBelly <= 1.0 and dHeight <= 0.8 and sumDiff <= 2.4 then
        grade = "上品佳配"
        gradeCode = "great"
        mult = (a.ribs >= 3) and 2.6 or 2.1
        summary = "三围差距很小，上手协调舒适，属于市场热销的高品质对子。"
    elseif sumDiff <= 4.2 and dEdge <= 1.8 then
        grade = "日常普配"
        gradeCode = "normal"
        mult = 1.4
        summary = "肉眼基本协调，略有毫厘差，适合日常文盘把玩，略有配对溢价。"
    else
        return {
            canPair = false, grade = "大小悬殊·配不成对", gradeCode = "poor",
            multiplier = 1.0, dEdge = dEdge, dBelly = dBelly, dHeight = dHeight, dWeight = dWeight,
            sumDiff = sumDiff, singleSum = singleSum, pairValue = singleSum,
            summary = string.format("三围总差达 %.1fmm，一大一小手感别扭！建议先收入百宝阁，再去挑一颗尺寸相近的给它配“媳妇”！", sumDiff),
        }
    end

    local pairValue = math.floor(singleSum * mult + 0.5)
    return {
        canPair = true,
        grade = grade,
        gradeCode = gradeCode,
        multiplier = mult,
        dEdge = dEdge,
        dBelly = dBelly,
        dHeight = dHeight,
        dWeight = dWeight,
        sumDiff = sumDiff,
        singleSum = singleSum,
        pairValue = pairValue,
        summary = summary,
    }
end

--- 返回核桃是否含有致命硬伤
---@param w Walnut
---@return boolean
function Data.HasFatalDefect(w)
    for _, dId in ipairs(w.defects) do
        local d = Data.DEFECTS[dId]
        if d and d.fatal then return true end
    end
    return false
end

--- 返回简短特色标签列表（用于卡片/详情展示）
---@param w Walnut
---@return { text: string, color: string }[]
function Data.GetFeatureTags(w)
    local tags = {}
    if w.ribs >= 3 then
        local info = Data.RIB_INFO[w.ribs]
        table.insert(tags, { text = info.name, color = "mythic" })
    end
    if w.pileType == "极品大矮桩" then
        table.insert(tags, { text = "大矮桩", color = "gold" })
    elseif w.pileType == "标准矮桩" then
        table.insert(tags, { text = "矮桩", color = "success" })
    elseif w.pileType == "瘦长高桩" then
        table.insert(tags, { text = "高桩", color = "muted" })
    end
    if w.tipType == "闷尖" then
        table.insert(tags, { text = "闷尖", color = "gold" })
    end
    if w.edgeType == "大宽边" then
        table.insert(tags, { text = "大宽边", color = "success" })
    end
    if w.hasChrysanthemum then
        table.insert(tags, { text = "菊花底", color = "gold" })
    end
    if w.quality >= 5 then
        table.insert(tags, { text = "老树玉骨", color = "gold" })
    elseif w.quality == 4 then
        table.insert(tags, { text = "油润红皮", color = "success" })
    elseif w.quality == 1 then
        table.insert(tags, { text = "夹生糠骨", color = "error" })
    end
    if #w.defects == 0 then
        table.insert(tags, { text = "全品无瑕", color = "success" })
    else
        for _, dId in ipairs(w.defects) do
            local d = Data.DEFECTS[dId]
            if d then
                table.insert(tags, { text = d.name, color = d.fatal and "error" or "warning" })
            end
        end
    end
    return tags
end

return Data
