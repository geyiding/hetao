-- ============================================================================
-- scripts/Walnut/Renderer.lua
-- NanoVG 高精度文玩核桃专业矢量绘制引擎
-- 支持：青皮相面(皮色/斑点/果蒂/鼓棱) · 控刀剥青皮 · 硬毛刷净果 ·
--       正面桩型/宽边/纹路 · 底/顶视图(二/三/四/五棱/连体/菊花底) ·
--       全部瑕疵与10年盘玩包浆演进 · 游标卡尺 · 敲击声波
-- ============================================================================

local Data = require("Walnut.Data")

local Renderer = {}

local PI = math.pi
local TWO_PI = math.pi * 2.0

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function Lerp(a, b, t)
    return a + (b - a) * t
end

local function FillRGBA(nvg, r, g, b, a)
    r = math.floor(Clamp(r, 0, 255))
    g = math.floor(Clamp(g, 0, 255))
    b = math.floor(Clamp(b, 0, 255))
    a = math.floor(Clamp(a or 255, 0, 255))
    if nvgFillColorRGBA then
        nvgFillColorRGBA(nvg, r, g, b, a)
    else
        nvgFillColor(nvg, nvgRGBA(r, g, b, a))
    end
end

local function StrokeRGBA(nvg, r, g, b, a)
    r = math.floor(Clamp(r, 0, 255))
    g = math.floor(Clamp(g, 0, 255))
    b = math.floor(Clamp(b, 0, 255))
    a = math.floor(Clamp(a or 255, 0, 255))
    if nvgStrokeColorRGBA then
        nvgStrokeColorRGBA(nvg, r, g, b, a)
    else
        nvgStrokeColor(nvg, nvgRGBA(r, g, b, a))
    end
end

--- 柔和底座木案背景与聚光灯（支持单托盘 / 双果对称双托盘）
---@param nvg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param dualPad? boolean
---@param centerYRatio? number
function Renderer.DrawWoodTableBg(nvg, x, y, w, h, dualPad, centerYRatio)
    local cyRatio = centerYRatio or 0.53
    -- 紫檀暗木底色渐变
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    local bg = nvgRadialGradient(nvg, x + w * 0.5, y + h * 0.45, w * 0.08, math.max(w, h) * 0.72,
        nvgRGBA(68, 46, 32, 255), nvgRGBA(24, 16, 12, 255))
    nvgFillPaint(nvg, bg)
    nvgFill(nvg)

    -- 淡淡的红木案台木纹线条
    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    StrokeRGBA(nvg, 110, 74, 46, 20)
    nvgStrokeWidth(nvg, 1.2)
    local rows = 14
    for i = 1, rows do
        local ly = y + (h / (rows + 1)) * i
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x, ly)
        nvgBezierTo(nvg,
            x + w * 0.33, ly + math.sin(i * 1.7) * 5,
            x + w * 0.66, ly - math.cos(i * 1.3) * 5,
            x + w, ly)
        nvgStroke(nvg)
    end

    local function DrawSinglePad(pcx, pcy, padR)
        nvgBeginPath(nvg)
        nvgCircle(nvg, pcx, pcy, padR)
        local padGrad = nvgRadialGradient(nvg, pcx, pcy - padR * 0.12, padR * 0.1, padR,
            nvgRGBA(52, 37, 29, 210), nvgRGBA(28, 19, 14, 180))
        nvgFillPaint(nvg, padGrad)
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgCircle(nvg, pcx, pcy, padR)
        StrokeRGBA(nvg, 202, 164, 96, 75)
        nvgStrokeWidth(nvg, 1.2)
        nvgStroke(nvg)

        nvgBeginPath(nvg)
        nvgCircle(nvg, pcx, pcy, padR - 4)
        StrokeRGBA(nvg, 202, 164, 96, 35)
        nvgStrokeWidth(nvg, 0.8)
        nvgStroke(nvg)
    end

    if dualPad then
        local padR = math.min(w * 0.21, h * 0.36)
        local cy = y + h * cyRatio
        DrawSinglePad(x + w * 0.29, cy, padR)
        DrawSinglePad(x + w * 0.71, cy, padR)
    else
        local padR = math.min(w, h) * 0.42
        DrawSinglePad(x + w * 0.5, y + h * cyRatio, padR)
    end
    nvgRestore(nvg)
end

--- 绘制多瓣/有机轮廓路径（公共辅助）
---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param rx number
---@param ry number
---@param lobeCount integer 0=椭圆, 3/4/5=多棱瓣
---@param lobeAmp number 瓣幅度(0..0.18)
---@param skew number 歪斜度
---@param topPinch number 顶部收尖系数(>0尖, <0闷尖内凹)
local function BuildOrganicContour(nvg, cx, cy, rx, ry, lobeCount, lobeAmp, skew, topPinch)
    local segs = 48
    nvgBeginPath(nvg)
    for i = 0, segs do
        local a = (i / segs) * TWO_PI - PI * 0.5
        local ca = math.cos(a)
        local sa = math.sin(a)
        local rMod = 1.0
        if lobeCount >= 3 then
            rMod = rMod + math.cos((a + PI * 0.5) * lobeCount) * lobeAmp
        end
        -- 顶部尖/闷尖调整 (sa < 0 是上方)
        local yStretch = 1.0
        local xPinch = 1.0
        if sa < 0 then
            local topFactor = (-sa) ^ 2.2
            if topPinch > 0 then
                yStretch = 1.0 + topPinch * topFactor
                xPinch = 1.0 - topPinch * 0.45 * topFactor
            elseif topPinch < 0 then
                -- 闷尖：顶部微微平缓略凹
                yStretch = 1.0 + topPinch * topFactor
            end
        end
        local px = cx + ca * rx * rMod * xPinch + sa * skew * rx
        local py = cy + sa * ry * rMod * yStretch
        if i == 0 then
            nvgMoveTo(nvg, px, py)
        else
            nvgLineTo(nvg, px, py)
        end
    end
    nvgClosePath(nvg)
end

-- ============================================================================
-- 1. 青皮核桃绘制（果摊 / 相面台 / 切皮底层）
-- ============================================================================

---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param w Walnut
---@param opts? { highlight?: boolean, showClueRings?: boolean, shakeAngle?: number, compact?: boolean }
function Renderer.DrawGreenWalnut(nvg, cx, cy, radius, w, opts)
    opts = opts or {}
    local clues = w.clues
    local aspect = Clamp(clues.outerHeight / math.max(25.0, clues.outerDia), 0.78, 1.18)
    local rx = radius * (aspect > 1.0 and (1.0 / math.sqrt(aspect)) or 1.0)
    local ry = radius * (aspect > 1.0 and math.sqrt(aspect) or aspect)

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    if opts.shakeAngle and opts.shakeAngle ~= 0 then
        nvgRotate(nvg, opts.shakeAngle)
    end

    -- 底座阴影
    nvgBeginPath(nvg)
    nvgEllipse(nvg, 0, ry * 0.88, rx * 0.82, ry * 0.24)
    local sh = nvgRadialGradient(nvg, 0, ry * 0.88, 2, rx * 0.85,
        nvgRGBA(0, 0, 0, 145), nvgRGBA(0, 0, 0, 0))
    nvgFillPaint(nvg, sh)
    nvgFill(nvg)

    -- 确定青皮色板（严格反映皮色风险！）
    local hiR, hiG, hiB = 162, 208, 108
    local midR, midG, midB = 82, 136, 56
    local loR, loG, loB = 38, 72, 28
    if clues.skinColorRisk == 1 then
        -- 泛浅嫩黄（早摘）
        hiR, hiG, hiB = 204, 214, 114
        midR, midG, midB = 136, 158, 62
        loR, loG, loB = 74, 88, 34
    elseif clues.skinColorRisk == 2 then
        -- 暗褐预警
        hiR, hiG, hiB = 140, 174, 92
        midR, midG, midB = 78, 112, 48
        loR, loG, loB = 40, 56, 26
    elseif clues.skinColorRisk == 3 then
        -- 重淤高危
        hiR, hiG, hiB = 112, 136, 72
        midR, midG, midB = 62, 82, 40
        loR, loG, loB = 32, 36, 22
    end

    -- 轮廓参数（反映鼓棱 / 连体 / 歪斜 / 高矮桩）
    local lobeCount = 0
    local lobeAmp = 0.0
    local skew = 0.0
    local topPinch = 0.04
    if clues.bulgeHint == 2 then
        lobeCount, lobeAmp = 3, 0.075
    elseif clues.bulgeHint == 3 then
        lobeCount, lobeAmp = 4, 0.070
    elseif clues.bulgeHint == 5 then
        skew = 0.14
    elseif clues.bulgeHint == 1 then
        topPinch = 0.14
    elseif clues.bulgeHint == 0 then
        topPinch = -0.05
    end

    -- 绘制青皮主体
    if clues.bulgeHint == 4 then
        -- 双联连体青皮
        local off = rx * 0.36
        for _, dx in ipairs({ -off, off }) do
            nvgBeginPath(nvg)
            nvgEllipse(nvg, dx, 0, rx * 0.72, ry * 0.90)
            local g = nvgRadialGradient(nvg, dx - rx * 0.22, -ry * 0.28, rx * 0.08, rx * 1.1,
                nvgRGBA(hiR, hiG, hiB, 255), nvgRGBA(loR, loG, loB, 255))
            nvgFillPaint(nvg, g)
            nvgFill(nvg)
        end
        nvgBeginPath(nvg)
        nvgEllipse(nvg, -off, 0, rx * 0.72, ry * 0.90)
        StrokeRGBA(nvg, 34, 58, 22, 180)
        nvgStrokeWidth(nvg, 1.4)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgEllipse(nvg, off, 0, rx * 0.72, ry * 0.90)
        nvgStroke(nvg)
    else
        BuildOrganicContour(nvg, 0, 0, rx, ry, lobeCount, lobeAmp, skew, topPinch)
        local g = nvgRadialGradient(nvg, -rx * 0.28, -ry * 0.32, rx * 0.08, math.max(rx, ry) * 1.28,
            nvgRGBA(hiR, hiG, hiB, 255), nvgRGBA(loR, loG, loB, 255))
        nvgFillPaint(nvg, g)
        nvgFill(nvg)

        -- 中间一层翠绿饱满过渡
        BuildOrganicContour(nvg, 0, 0, rx * 0.96, ry * 0.96, lobeCount, lobeAmp, skew, topPinch)
        local g2 = nvgRadialGradient(nvg, -rx * 0.18, -ry * 0.22, rx * 0.15, math.max(rx, ry) * 0.95,
            nvgRGBA(midR, midG, midB, 90), nvgRGBA(loR, loG, loB, 40))
        nvgFillPaint(nvg, g2)
        nvgFill(nvg)

        -- 外描边
        BuildOrganicContour(nvg, 0, 0, rx, ry, lobeCount, lobeAmp, skew, topPinch)
        StrokeRGBA(nvg, 28, 52, 20, 210)
        nvgStrokeWidth(nvg, opts.compact and 1.2 or 1.8)
        nvgStroke(nvg)
    end

    -- 真实青皮表皮浅色细密毛孔斑点（确定性种子）
    local rng = RandomGenerator()
    rng:SetSeed(w.seed + 331)
    local dotCount = opts.compact and 14 or 32
    FillRGBA(nvg, 224, 240, 185, 85)
    for _ = 1, dotCount do
        local ang = rng:Range(0, TWO_PI)
        local dist = math.sqrt(rng:Range(0.02, 0.72))
        local dx = math.cos(ang) * rx * dist
        local dy = math.sin(ang) * ry * dist
        local dr = rng:Range(0.7, opts.compact and 1.5 or 2.4)
        nvgBeginPath(nvg)
        nvgCircle(nvg, dx, dy, dr)
        nvgFill(nvg)
    end

    -- 若是薄皮，加一道细腻透亮反光带；若厚皮，表面偏哑光粗糙
    if clues.skinFeelLevel == 1 then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, -rx * 0.30, -ry * 0.30, rx * 0.22, ry * 0.12)
        FillRGBA(nvg, 228, 250, 196, 85)
        nvgFill(nvg)
    elseif clues.skinFeelLevel == 3 then
        -- 厚皮微凸疙瘩感
        StrokeRGBA(nvg, 42, 68, 26, 65)
        nvgStrokeWidth(nvg, 1.0)
        for _ = 1, 5 do
            local bx = rng:Range(-rx * 0.45, rx * 0.45)
            local by = rng:Range(-ry * 0.40, ry * 0.40)
            nvgBeginPath(nvg)
            nvgCircle(nvg, bx, by, radius * 0.08)
            nvgStroke(nvg)
        end
    end

    -- 暗褐/黑青磕碰淤伤（阴皮可视化线索！）
    if clues.skinColorRisk >= 2 then
        local spotCount = clues.skinColorRisk == 3 and 3 or 1
        for i = 1, spotCount do
            local sx = rng:Range(-rx * 0.38, rx * 0.42)
            local sy = rng:Range(-ry * 0.25, ry * 0.40)
            local sr = radius * (clues.skinColorRisk == 3 and rng:Range(0.24, 0.36) or rng:Range(0.16, 0.24))
            nvgBeginPath(nvg)
            nvgCircle(nvg, sx, sy, sr)
            local sp = nvgRadialGradient(nvg, sx, sy, sr * 0.15, sr,
                nvgRGBA(38, 24, 14, clues.skinColorRisk == 3 and 220 or 175),
                nvgRGBA(56, 42, 20, 0))
            nvgFillPaint(nvg, sp)
            nvgFill(nvg)

            if opts.showClueRings and clues.inspected.color then
                nvgBeginPath(nvg)
                nvgCircle(nvg, sx, sy, sr * 0.95)
                StrokeRGBA(nvg, 240, 88, 68, 220)
                nvgStrokeWidth(nvg, 1.6)
                nvgStroke(nvg)
            end
        end
    end

    -- 鼓棱隐约高光脊线（三棱/四棱相面视觉提示！）
    if clues.bulgeHint == 2 or clues.bulgeHint == 3 then
        local lines = clues.bulgeHint == 2 and 3 or 4
        StrokeRGBA(nvg, 212, 245, 155, opts.showClueRings and clues.inspected.shape and 180 or 75)
        nvgStrokeWidth(nvg, opts.showClueRings and clues.inspected.shape and 2.2 or 1.4)
        for k = 0, lines - 1 do
            local a = (k / lines) * TWO_PI - PI * 0.5
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, math.cos(a) * rx * 0.22, math.sin(a) * ry * 0.22)
            nvgLineTo(nvg, math.cos(a) * rx * 0.86, math.sin(a) * ry * 0.86)
            nvgStroke(nvg)
        end
    end

    -- 底部木质果蒂（连接树枝的圆疤）
    nvgBeginPath(nvg)
    nvgEllipse(nvg, skew * rx * 0.5, ry * 0.86, rx * 0.17, ry * 0.09)
    FillRGBA(nvg, 92, 66, 38, 240)
    nvgFill(nvg)
    StrokeRGBA(nvg, 52, 36, 20, 220)
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)

    -- 顶部青尖小点
    nvgBeginPath(nvg)
    nvgCircle(nvg, -skew * rx * 0.4, -ry * 0.90, math.max(1.8, radius * 0.055))
    FillRGBA(nvg, 64, 96, 36, 220)
    nvgFill(nvg)

    -- 选中外金环
    if opts.highlight then
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, 0, radius * 1.09)
        StrokeRGBA(nvg, 242, 198, 92, 235)
        nvgStrokeWidth(nvg, 2.2)
        nvgStroke(nvg)
    end

    nvgRestore(nvg)
end

-- ============================================================================
-- 2. 白茬 / 包浆核桃真容绘制（正面主视图 + 底部棱数/菊花底视图）
-- ============================================================================

--- 计算当前盘玩年份对应的核桃壳颜色 (0 = 新开白茬, 10 = 十年老玛瑙玉化)
---@param w Walnut
---@param patinaYears number
---@return number r, number g, number b, number specAlpha
local function ComputeShellColor(w, patinaYears)
    local vdef = Data.VARIETY_MAP[w.varietyId] or Data.VARIETY_MAP["sizuolou"]
    local t = Clamp((patinaYears or 0) / 10.0, 0.0, 1.0)
    -- 骨质越好，上色越快越红润、油光越足；夹生糠籽越盘越发灰暗
    local qFactor = Clamp(0.45 + (w.quality - 1) * 0.16, 0.45, 1.15)
    local colorT = Clamp(t * qFactor, 0.0, 1.0)

    local baseR, baseG, baseB = vdef.skinColor[1], vdef.skinColor[2], vdef.skinColor[3]
    local patR, patG, patB = vdef.patinaColor[1], vdef.patinaColor[2], vdef.patinaColor[3]
    if w.quality <= 1 then
        -- 糠籽发灰白发暗
        baseR, baseG, baseB = 182, 170, 148
        patR, patG, patB = 112, 92, 74
    end

    local r = Lerp(baseR, patR, colorT)
    local g = Lerp(baseG, patG, colorT)
    local b = Lerp(baseB, patB, colorT)
    local specAlpha = (w.quality >= 4 and 45 or 20) + colorT * (w.quality >= 4 and 110 or 55)
    return r, g, b, specAlpha
end

--- 在核桃本体上叠加绘制真实瑕疵（并按盘玩年限真实演进！）
---@param nvg NVGContextWrapper
---@param rx number
---@param ry number
---@param w Walnut
---@param patinaYears number
local function DrawDefectsOverlay(nvg, rx, ry, w, patinaYears)
    local t = Clamp((patinaYears or 0) / 10.0, 0.0, 1.0)
    for _, dv in ipairs(w.defectVisuals) do
        local px = dv.nx * rx
        local py = dv.ny * ry
        local pr = dv.nr * math.min(rx, ry)

        if dv.kind == "yinpi_heavy" or dv.kind == "yinpi_spot" then
            -- 阴皮：刚开是深墨绿褐，越盘越发黑且绝对盘不掉！
            local r = Lerp(42, 18, t)
            local g = Lerp(52, 14, t)
            local b = Lerp(28, 12, t)
            local alpha = Lerp(dv.kind == "yinpi_heavy" and 215 or 190, 245, t)
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, pr)
            local sp = nvgRadialGradient(nvg, px, py, pr * 0.25, pr,
                nvgRGBA(math.floor(r), math.floor(g), math.floor(b), math.floor(alpha)),
                nvgRGBA(math.floor(r), math.floor(g), math.floor(b), 0))
            nvgFillPaint(nvg, sp)
            nvgFill(nvg)
        elseif dv.kind == "yellow_tip" or dv.kind == "yellow_skin" then
            -- 黄尖/黄皮：白茬期发浅白黄，但盘玩多年后颜色会追近红褐，色差大幅减弱！
            local r = Lerp(248, 178, t)
            local g = Lerp(236, 92, t)
            local b = Lerp(178, 52, t)
            local alpha = Lerp(195, 58, t)
            nvgBeginPath(nvg)
            if dv.kind == "yellow_tip" then
                nvgEllipse(nvg, 0, -ry * 0.80, rx * 0.26, ry * 0.20)
            else
                nvgCircle(nvg, px, py, pr)
            end
            local sp = nvgRadialGradient(nvg, dv.kind == "yellow_tip" and 0 or px,
                dv.kind == "yellow_tip" and (-ry * 0.80) or py, pr * 0.15, pr * 1.1,
                nvgRGBA(math.floor(r), math.floor(g), math.floor(b), math.floor(alpha)),
                nvgRGBA(math.floor(r), math.floor(g), math.floor(b), 0))
            nvgFillPaint(nvg, sp)
            nvgFill(nvg)
        elseif dv.kind == "wormhole" then
            -- 虫眼：焦黑外圈 + 深黑圆洞
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, pr * 1.45)
            FillRGBA(nvg, 52, 32, 18, 190)
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, pr)
            FillRGBA(nvg, 14, 9, 6, 255)
            nvgFill(nvg)
            StrokeRGBA(nvg, 110, 74, 42, 180)
            nvgStrokeWidth(nvg, 1.2)
            nvgStroke(nvg)
        elseif dv.kind == "crack_big" then
            -- 贯穿大裂：锯齿深黑裂缝
            nvgSave(nvg)
            nvgTranslate(nvg, px, py)
            nvgRotate(nvg, dv.rot)
            local len = pr * 1.35
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, 0, 0)
            nvgLineTo(nvg, 4, len * 0.28)
            nvgLineTo(nvg, -5, len * 0.54)
            nvgLineTo(nvg, 3, len * 0.78)
            nvgLineTo(nvg, -2, len)
            StrokeRGBA(nvg, 18, 10, 6, 245)
            nvgStrokeWidth(nvg, 3.0)
            nvgLineJoin(nvg, NVG_ROUND)
            nvgStroke(nvg)
            -- 裂口微白边缘
            StrokeRGBA(nvg, 218, 188, 148, 120)
            nvgStrokeWidth(nvg, 0.9)
            nvgStroke(nvg)
            nvgRestore(nvg)
        elseif dv.kind == "knife_scar" then
            -- 人工刀伤：斜切露白硬痕
            nvgSave(nvg)
            nvgTranslate(nvg, px, py)
            nvgRotate(nvg, dv.rot)
            local halfL = pr * 0.75
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, -halfL, 0)
            nvgQuadTo(nvg, 0, -4, halfL, 0)
            StrokeRGBA(nvg, 245, 232, 206, 235)
            nvgStrokeWidth(nvg, 3.4)
            nvgLineCap(nvg, NVG_ROUND)
            nvgStroke(nvg)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, -halfL * 0.85, 1)
            nvgQuadTo(nvg, 0, -2, halfL * 0.85, 1)
            StrokeRGBA(nvg, 88, 46, 24, 210)
            nvgStrokeWidth(nvg, 1.3)
            nvgStroke(nvg)
            nvgRestore(nvg)
        end
    end
end

--- 绘制正面核桃的天然深邃有机沟壑纹路（流水/麒麟脑回纹质感）
local function DrawFrontGrooves(nvg, rx, ry, w, baseR, baseG, baseB)
    local rng = RandomGenerator()
    rng:SetSeed(w.seed + 109)

    local grooveDarkR = baseR * 0.40
    local grooveDarkG = baseG * 0.36
    local grooveDarkB = baseB * 0.31
    local grooveHiR = math.min(255, baseR * 1.24)
    local grooveHiG = math.min(255, baseG * 1.19)
    local grooveHiB = math.min(255, baseB * 1.12)

    nvgLineCap(nvg, NVG_ROUND)
    nvgLineJoin(nvg, NVG_ROUND)

    -- 1. 左右两侧顺着核桃球面弧度蜿蜒的纵向流水主沟（从尖向底发散）
    for _, side in ipairs({ -1, 1 }) do
        local lanes = w.fullMeat and { 0.24, 0.50, 0.72 } or { 0.28, 0.58 }
        for li, lane in ipairs(lanes) do
            local x0 = side * rx * (lane * 0.55)
            local y0 = -ry * (0.76 - li * 0.06)
            local c1x = side * rx * Clamp(lane + rng:Range(-0.08, 0.14), 0.12, 0.84)
            local c1y = -ry * rng:Range(0.22, 0.42)
            local c2x = side * rx * Clamp(lane + rng:Range(-0.14, 0.12), 0.12, 0.84)
            local c2y = ry * rng:Range(0.18, 0.42)
            local x3 = side * rx * (lane * 0.62)
            local y3 = ry * (0.75 - li * 0.06)

            -- 亮面肉脊边
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, x0 - side * 1.4, y0)
            nvgBezierTo(nvg, c1x - side * 1.4, c1y, c2x - side * 1.4, c2y, x3 - side * 1.4, y3)
            StrokeRGBA(nvg, grooveHiR, grooveHiG, grooveHiB, 115)
            nvgStrokeWidth(nvg, math.max(1.2, rx * 0.048))
            nvgStroke(nvg)

            -- 深邃沟壑主线
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, x0, y0)
            nvgBezierTo(nvg, c1x, c1y, c2x, c2y, x3, y3)
            StrokeRGBA(nvg, grooveDarkR, grooveDarkG, grooveDarkB, 165)
            nvgStrokeWidth(nvg, math.max(1.5, rx * 0.044 * w.patternScore))
            nvgStroke(nvg)
        end

        -- 2. 有机卷曲的枝杈短凹纹（麒麟/满肉点状连纹）
        local branchCount = w.fullMeat and 6 or 4
        for bi = 1, branchCount do
            local bt = (bi / (branchCount + 1))
            local by = Lerp(-ry * 0.56, ry * 0.56, bt)
            local maxW = math.sqrt(math.max(0.12, 1.0 - (by / ry) ^ 2))
            local bx1 = side * rx * rng:Range(0.16, 0.36) * maxW
            local bx2 = side * rx * rng:Range(0.50, 0.78) * maxW
            local bcy = by + rng:Range(-ry * 0.16, ry * 0.16)
            local by2 = by + rng:Range(-ry * 0.10, ry * 0.14)

            nvgBeginPath(nvg)
            nvgMoveTo(nvg, bx1, by - 1.3)
            nvgQuadTo(nvg, (bx1 + bx2) * 0.5, bcy - 1.3, bx2, by2 - 1.3)
            StrokeRGBA(nvg, grooveHiR, grooveHiG, grooveHiB, 100)
            nvgStrokeWidth(nvg, math.max(1.0, rx * 0.026))
            nvgStroke(nvg)

            nvgBeginPath(nvg)
            nvgMoveTo(nvg, bx1, by)
            nvgQuadTo(nvg, (bx1 + bx2) * 0.5, bcy, bx2, by2)
            StrokeRGBA(nvg, grooveDarkR, grooveDarkG, grooveDarkB, 145)
            nvgStrokeWidth(nvg, math.max(1.3, rx * 0.036 * w.patternScore))
            nvgStroke(nvg)
        end
    end
end

--- 绘制底/顶俯视图（展示二棱/三棱/四棱/五棱/连体 + 四座楼菊花底！）
local function DrawBottomTopView(nvg, radius, w, baseR, baseG, baseB, specAlpha, patinaYears)
    local ribs = w.ribs
    local hiR = math.min(255, baseR * 1.28)
    local hiG = math.min(255, baseG * 1.24)
    local hiB = math.min(255, baseB * 1.18)
    local loR, loG, loB = baseR * 0.52, baseG * 0.46, baseB * 0.40

    if ribs == 6 then
        -- 连体双胞胎底视图（双果脐8字相连）
        local off = radius * 0.40
        for _, dx in ipairs({ -off, off }) do
            nvgBeginPath(nvg)
            nvgCircle(nvg, dx, 0, radius * 0.64)
            local g = nvgRadialGradient(nvg, dx - radius * 0.14, -radius * 0.18, 2, radius * 0.72,
                nvgRGBA(math.floor(hiR), math.floor(hiG), math.floor(hiB), 255),
                nvgRGBA(math.floor(loR), math.floor(loG), math.floor(loB), 255))
            nvgFillPaint(nvg, g)
            nvgFill(nvg)
            StrokeRGBA(nvg, loR * 0.7, loG * 0.7, loB * 0.7, 230)
            nvgStrokeWidth(nvg, 1.8)
            nvgStroke(nvg)

            -- 各自果脐
            nvgBeginPath(nvg)
            nvgEllipse(nvg, dx, 0, radius * 0.13, radius * 0.09)
            FillRGBA(nvg, 62, 42, 24, 240)
            nvgFill(nvg)
        end
        DrawDefectsOverlay(nvg, radius * 0.9, radius * 0.7, w, patinaYears)
        return
    end

    -- 二棱 / 三棱 / 四棱 / 五棱底视图轮廓
    local rx = radius * (ribs == 2 and 0.98 or 0.94)
    local ry = radius * (ribs == 2 and 0.86 or 0.94)
    local lobeAmp = (ribs == 3 and 0.13) or (ribs == 4 and 0.10) or (ribs == 5 and 0.085) or 0.0

    -- 稀有异形柔和金光背景
    if ribs >= 3 then
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, 0, radius * 1.18)
        local aura = nvgRadialGradient(nvg, 0, 0, radius * 0.55, radius * 1.18,
            nvgRGBA(246, 200, 88, 72), nvgRGBA(246, 200, 88, 0))
        nvgFillPaint(nvg, aura)
        nvgFill(nvg)
    end

    BuildOrganicContour(nvg, 0, 0, rx, ry, ribs >= 3 and ribs or 0, lobeAmp, 0, 0)
    local g = nvgRadialGradient(nvg, -rx * 0.22, -ry * 0.22, rx * 0.08, radius * 1.15,
        nvgRGBA(math.floor(hiR), math.floor(hiG), math.floor(hiB), 255),
        nvgRGBA(math.floor(loR), math.floor(loG), math.floor(loB), 255))
    nvgFillPaint(nvg, g)
    nvgFill(nvg)
    StrokeRGBA(nvg, loR * 0.65, loG * 0.65, loB * 0.65, 235)
    nvgStrokeWidth(nvg, 2.0)
    nvgStroke(nvg)

    -- 四座楼经典“菊花底”放射纹！
    if w.hasChrysanthemum then
        local petals = 18
        for k = 0, petals - 1 do
            local a = (k / petals) * TWO_PI
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, math.cos(a) * radius * 0.18, math.sin(a) * radius * 0.18)
            nvgLineTo(nvg, math.cos(a) * rx * 0.78, math.sin(a) * ry * 0.78)
            StrokeRGBA(nvg, loR * 0.85, loG * 0.80, loB * 0.72, 145)
            nvgStrokeWidth(nvg, math.max(1.2, radius * 0.032))
            nvgStroke(nvg)
        end
    else
        -- 普通底纹
        local spokes = 10
        for k = 0, spokes - 1 do
            local a = (k / spokes) * TWO_PI + 0.2
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, math.cos(a) * radius * 0.24, math.sin(a) * radius * 0.24)
            nvgQuadTo(nvg, math.cos(a + 0.18) * rx * 0.55, math.sin(a + 0.18) * ry * 0.55,
                math.cos(a) * rx * 0.74, math.sin(a) * ry * 0.74)
            StrokeRGBA(nvg, loR * 0.85, loG * 0.80, loB * 0.72, 115)
            nvgStrokeWidth(nvg, math.max(1.1, radius * 0.03))
            nvgStroke(nvg)
        end
    end

    -- 贯穿主棱线（二棱横贯 / 三棱奔驰标 / 四棱十字 / 五棱五星）
    local ribWidth = (w.edgeType == "大宽边" and radius * 0.13) or (w.edgeType == "厚实边" and radius * 0.095) or (radius * 0.072)
    nvgLineCap(nvg, NVG_ROUND)
    for k = 0, ribs - 1 do
        local a = (ribs == 2) and (k * PI) or ((k / ribs) * TWO_PI - PI * 0.5)
        local ex = math.cos(a) * rx * (1.0 + lobeAmp * 0.85)
        local ey = math.sin(a) * ry * (1.0 + lobeAmp * 0.85)
        -- 宽边底托
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, 0, 0)
        nvgLineTo(nvg, ex, ey)
        StrokeRGBA(nvg, hiR, hiG, hiB, 230)
        nvgStrokeWidth(nvg, ribWidth)
        nvgStroke(nvg)
        -- 棱缝暗线
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, 0, 0)
        nvgLineTo(nvg, ex, ey)
        StrokeRGBA(nvg, loR * 0.65, loG * 0.60, loB * 0.55, 220)
        nvgStrokeWidth(nvg, math.max(1.5, ribWidth * 0.28))
        nvgStroke(nvg)
    end

    -- 中央果脐（气门）
    nvgBeginPath(nvg)
    nvgEllipse(nvg, 0, 0, radius * 0.18, radius * 0.13)
    FillRGBA(nvg, 74, 52, 30, 245)
    nvgFill(nvg)
    StrokeRGBA(nvg, hiR, hiG, hiB, 175)
    nvgStrokeWidth(nvg, 1.5)
    nvgStroke(nvg)

    -- 瑕疵叠加
    DrawDefectsOverlay(nvg, rx, ry, w, patinaYears)

    -- 玉化包浆高光
    if specAlpha > 30 then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, -rx * 0.28, -ry * 0.30, rx * 0.24, ry * 0.14)
        FillRGBA(nvg, 255, 244, 220, specAlpha * 0.65)
        nvgFill(nvg)
    end
end

--- 主入口：绘制白茬/包浆核桃真容
---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param w Walnut
---@param viewMode? string "front"|"bottom"
---@param patinaYears? number 0..10
function Renderer.DrawWalnutShell(nvg, cx, cy, radius, w, viewMode, patinaYears)
    viewMode = viewMode or "front"
    patinaYears = patinaYears or 0

    local baseR, baseG, baseB, specAlpha = ComputeShellColor(w, patinaYears)
    local hiR = math.min(255, baseR * 1.28)
    local hiG = math.min(255, baseG * 1.22)
    local hiB = math.min(255, baseB * 1.15)
    local loR, loG, loB = baseR * 0.48, baseG * 0.42, baseB * 0.36

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)

    -- 底座阴影
    nvgBeginPath(nvg)
    nvgEllipse(nvg, 0, radius * 0.90, radius * 0.80, radius * 0.22)
    local sh = nvgRadialGradient(nvg, 0, radius * 0.90, 2, radius * 0.82,
        nvgRGBA(0, 0, 0, 145), nvgRGBA(0, 0, 0, 0))
    nvgFillPaint(nvg, sh)
    nvgFill(nvg)

    if viewMode == "bottom" then
        DrawBottomTopView(nvg, radius, w, baseR, baseG, baseB, specAlpha, patinaYears)
        nvgRestore(nvg)
        return
    end

    -- 正面主视图：严格反映桩高比 (pileRatio)、尖型、宽边、畸形、连体！
    local pRatio = Clamp(w.pileRatio or 0.90, 0.74, 1.15)
    local rx = radius * (pRatio > 1.0 and (1.0 / math.sqrt(pRatio)) or 1.0)
    local ry = radius * (pRatio > 1.0 and math.sqrt(pRatio) or pRatio)

    local topPinch = 0.03
    if w.tipType == "闷尖" then
        topPinch = -0.08
    elseif w.tipType == "尖嘴" then
        topPinch = 0.22
    end

    local skew = 0.0
    for _, dId in ipairs(w.defects) do
        if dId == "deformed" then skew = 0.20 end
    end

    -- 稀有异形柔和金光
    if w.ribs >= 3 then
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, 0, radius * 1.16)
        local aura = nvgRadialGradient(nvg, 0, 0, radius * 0.55, radius * 1.16,
            nvgRGBA(246, 198, 86, 68), nvgRGBA(246, 198, 86, 0))
        nvgFillPaint(nvg, aura)
        nvgFill(nvg)
    end

    if w.ribs == 6 then
        -- 连体双胞胎正面视图
        local off = rx * 0.36
        for _, dx in ipairs({ -off, off }) do
            nvgSave(nvg)
            nvgTranslate(nvg, dx, 0)
            BuildOrganicContour(nvg, 0, 0, rx * 0.68, ry * 0.90, 0, 0, 0, topPinch)
            local g = nvgRadialGradient(nvg, -rx * 0.16, -ry * 0.24, 2, radius * 0.95,
                nvgRGBA(math.floor(hiR), math.floor(hiG), math.floor(hiB), 255),
                nvgRGBA(math.floor(loR), math.floor(loG), math.floor(loB), 255))
            nvgFillPaint(nvg, g)
            nvgFill(nvg)
            DrawFrontGrooves(nvg, rx * 0.65, ry * 0.85, w, baseR, baseG, baseB)
            BuildOrganicContour(nvg, 0, 0, rx * 0.68, ry * 0.90, 0, 0, 0, topPinch)
            StrokeRGBA(nvg, loR * 0.65, loG * 0.60, loB * 0.55, 230)
            nvgStrokeWidth(nvg, 1.8)
            nvgStroke(nvg)
            nvgRestore(nvg)
        end
        DrawDefectsOverlay(nvg, rx, ry, w, patinaYears)
        nvgRestore(nvg)
        return
    end

    -- 1. 外圈宽边主棱（大宽边画得特别厚实气派！）
    local edgeExtra = (w.edgeType == "大宽边" and 1.10) or (w.edgeType == "厚实边" and 1.055) or 1.02
    BuildOrganicContour(nvg, 0, 0, rx * edgeExtra, ry * 1.01, 0, 0, skew, topPinch)
    local edgeGrad = nvgLinearGradient(nvg, -rx, -ry, rx, ry,
        nvgRGBA(math.floor(hiR), math.floor(hiG), math.floor(hiB), 255),
        nvgRGBA(math.floor(loR), math.floor(loG), math.floor(loB), 255))
    nvgFillPaint(nvg, edgeGrad)
    nvgFill(nvg)
    StrokeRGBA(nvg, loR * 0.65, loG * 0.60, loB * 0.55, 235)
    nvgStrokeWidth(nvg, 1.8)
    nvgStroke(nvg)

    -- 2. 核桃主肚子本体
    BuildOrganicContour(nvg, 0, 0, rx * 0.93, ry * 0.96, 0, 0, skew, topPinch)
    local bodyGrad = nvgRadialGradient(nvg, -rx * 0.25, -ry * 0.26, rx * 0.08, math.max(rx, ry) * 1.15,
        nvgRGBA(math.floor(hiR), math.floor(hiG), math.floor(hiB), 255),
        nvgRGBA(math.floor(loR), math.floor(loG), math.floor(loB), 255))
    nvgFillPaint(nvg, bodyGrad)
    nvgFill(nvg)

    -- 3. 多棱核桃在正面也能看到居中的那条突出主棱！
    if w.ribs >= 3 then
        local ridgeCount = (w.ribs == 3) and 1 or 2
        for idx = 1, ridgeCount do
            local rdx = (ridgeCount == 1) and 0 or ((idx == 1) and -rx * 0.30 or rx * 0.30)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, rdx, -ry * 0.90)
            nvgQuadTo(nvg, rdx * 1.35, 0, rdx, ry * 0.88)
            StrokeRGBA(nvg, hiR, hiG, hiB, 230)
            nvgStrokeWidth(nvg, math.max(3.5, rx * 0.12))
            nvgLineCap(nvg, NVG_ROUND)
            nvgStroke(nvg)

            nvgBeginPath(nvg)
            nvgMoveTo(nvg, rdx, -ry * 0.88)
            nvgQuadTo(nvg, rdx * 1.35, 0, rdx, ry * 0.86)
            StrokeRGBA(nvg, loR * 0.7, loG * 0.65, loB * 0.58, 200)
            nvgStrokeWidth(nvg, math.max(1.2, rx * 0.032))
            nvgStroke(nvg)
        end
    end

    -- 4. 雕刻深邃纹路
    DrawFrontGrooves(nvg, rx * 0.90, ry * 0.92, w, baseR, baseG, baseB)

    -- 5. 底部平底果脐（若是微漏底则画小孔）
    nvgBeginPath(nvg)
    nvgEllipse(nvg, skew * rx * 0.5, ry * 0.90, rx * 0.18, ry * 0.08)
    FillRGBA(nvg, 66, 46, 26, 235)
    nvgFill(nvg)
    for _, dId in ipairs(w.defects) do
        if dId == "bottom_leak" then
            nvgBeginPath(nvg)
            nvgCircle(nvg, skew * rx * 0.5, ry * 0.90, math.max(2.5, rx * 0.06))
            FillRGBA(nvg, 15, 10, 6, 255)
            nvgFill(nvg)
        end
    end

    -- 6. 瑕疵叠加层
    DrawDefectsOverlay(nvg, rx, ry, w, patinaYears)

    -- 7. 玉化包浆高光
    if specAlpha > 25 then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, -rx * 0.28, -ry * 0.30, rx * 0.22, ry * 0.12)
        FillRGBA(nvg, 255, 245, 224, specAlpha * 0.72)
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

-- ============================================================================
-- 3. 切青皮阶段绘制（逐步剥离青皮瓣 + 刀痕 + 下刀深度安全仪）
-- ============================================================================

---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param w Walnut
---@param cutProgress number 0..1
---@param cutLines table[]
---@param depthRisk number 0..1 当前划刀力度深度(>=0.85红区伤壳)
function Renderer.DrawCarvingView(nvg, cx, cy, radius, w, cutProgress, cutLines, depthRisk)
    -- 底层先露出一点湿漉漉的白茬核桃
    Renderer.DrawWalnutShell(nvg, cx, cy, radius * 0.78, w, "front", 0)

    -- 湿核桃表面自带一层半透明青汁
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, radius * 0.79)
    FillRGBA(nvg, 66, 98, 42, math.floor(130 * (1.0 - cutProgress * 0.35)))
    nvgFill(nvg)

    -- 4 片青皮外瓣随 cutProgress 逐片裂开飞退
    local peelCount = 4
    for i = 1, peelCount do
        local startT = (i - 1) / peelCount
        local localT = Clamp((cutProgress - startT) * peelCount, 0.0, 1.0)
        if localT < 0.99 then
            local a0 = ((i - 1) / peelCount) * TWO_PI - PI * 0.75
            local a1 = (i / peelCount) * TWO_PI - PI * 0.75
            local midA = (a0 + a1) * 0.5
            local drift = localT * radius * 0.55
            local alpha = math.floor(255 * (1.0 - localT))

            nvgSave(nvg)
            nvgTranslate(nvg, cx + math.cos(midA) * drift, cy + math.sin(midA) * drift)
            nvgRotate(nvg, (i % 2 == 0 and 1 or -1) * localT * 0.45)

            nvgBeginPath(nvg)
            nvgMoveTo(nvg, 0, 0)
            nvgArc(nvg, 0, 0, radius, a0, a1, NVG_CW)
            nvgClosePath(nvg)
            local pg = nvgRadialGradient(nvg, -radius * 0.2, -radius * 0.2, radius * 0.1, radius,
                nvgRGBA(146, 192, 96, alpha), nvgRGBA(52, 92, 36, alpha))
            nvgFillPaint(nvg, pg)
            nvgFill(nvg)

            -- 切口淡绿色果肉截面
            StrokeRGBA(nvg, 206, 232, 152, alpha)
            nvgStrokeWidth(nvg, 2.2)
            nvgStroke(nvg)
            nvgRestore(nvg)
        end
    end

    -- 划刀轨迹刀光
    for _, line in ipairs(cutLines) do
        local a = math.floor(Clamp(line.life * 255, 0, 255))
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, line.x1, line.y1)
        nvgLineTo(nvg, line.x2, line.y2)
        if line.danger then
            StrokeRGBA(nvg, 255, 86, 68, a)
        else
            StrokeRGBA(nvg, 238, 252, 215, a)
        end
        nvgStrokeWidth(nvg, 3.0)
        nvgLineCap(nvg, NVG_ROUND)
        nvgStroke(nvg)
    end

    -- 引导虚线环提示玩家在此滑动切皮
    if cutProgress < 0.95 then
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, radius * 1.12)
        StrokeRGBA(nvg, 214, 180, 108, 90)
        nvgStrokeWidth(nvg, 1.4)
        nvgStroke(nvg)
    end

    -- 右侧垂直「下刀深度安全仪」（过深红区会伤壳！）
    local barX = cx + radius * 1.24
    local barW = 10
    local barH = radius * 1.4
    local barY = cy - barH * 0.5
    -- 槽底
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, barX, barY, barW, barH, 5)
    FillRGBA(nvg, 28, 20, 16, 210)
    nvgFill(nvg)
    -- 顶部伤壳红区 (前 22%)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, barX + 1, barY + 1, barW - 2, barH * 0.22, 3)
    FillRGBA(nvg, 224, 62, 54, 175)
    nvgFill(nvg)
    -- 中间安全绿区
    nvgBeginPath(nvg)
    nvgRect(nvg, barX + 1, barY + barH * 0.24, barW - 2, barH * 0.54)
    FillRGBA(nvg, 88, 178, 86, 130)
    nvgFill(nvg)
    -- 实时力度指针
    local py = barY + barH * (1.0 - Clamp(depthRisk or 0, 0, 1))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, barX - 3, py - 3, barW + 6, 6, 3)
    if (depthRisk or 0) >= 0.78 then
        FillRGBA(nvg, 255, 86, 68, 255)
    else
        FillRGBA(nvg, 248, 220, 132, 255)
    end
    nvgFill(nvg)

    -- 刻度旁专业文字标注（大字清晰高对比）
    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 13)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT | NVG_ALIGN_MIDDLE)
    FillRGBA(nvg, 255, 112, 94, 245)
    nvgText(nvg, barX + barW + 7, barY + barH * 0.11, "过猛伤壳!", nil)
    FillRGBA(nvg, 152, 246, 152, 240)
    nvgText(nvg, barX + barW + 7, barY + barH * 0.50, "稳健切皮", nil)
    FillRGBA(nvg, 214, 198, 172, 215)
    nvgText(nvg, barX + barW + 7, barY + barH * 0.90, "轻刀", nil)
end

-- ============================================================================
-- 4. 硬毛刷净果阶段绘制（逐步刷掉青褐果肉残渣露出真容）
-- ============================================================================

---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param w Walnut
---@param brushProgress number 0..1
---@param brushX number|nil
---@param brushY number|nil
function Renderer.DrawBrushingView(nvg, cx, cy, radius, w, brushProgress, brushX, brushY)
    Renderer.DrawWalnutShell(nvg, cx, cy, radius * 0.90, w, "front", 0)

    -- 覆盖在纹路上的绿褐色青皮果肉残渣，随 brushProgress 逐步被刷干净
    local remain = Clamp(1.0 - brushProgress, 0.0, 1.0)
    if remain > 0.01 then
        local rng = RandomGenerator()
        rng:SetSeed(w.seed + 557)
        local blobs = 26
        for i = 1, blobs do
            local threshold = (i - 1) / blobs
            if remain > threshold * 0.85 then
                local ang = rng:Range(0, TWO_PI)
                local dist = math.sqrt(rng:Range(0.0, 0.72))
                local bx = cx + math.cos(ang) * radius * 0.85 * dist
                local by = cy + math.sin(ang) * radius * 0.82 * dist
                local br = radius * rng:Range(0.11, 0.24) * math.min(1.0, remain * 1.4)
                nvgBeginPath(nvg)
                nvgCircle(nvg, bx, by, br)
                local g = nvgRadialGradient(nvg, bx, by, br * 0.2, br,
                    nvgRGBA(68, 92, 42, math.floor(230 * remain)),
                    nvgRGBA(52, 70, 32, 0))
                nvgFillPaint(nvg, g)
                nvgFill(nvg)
            else
                -- 消耗同数量随机调用，保证斑块不抖动
                rng:Range(0, 1); rng:Range(0, 1); rng:Range(0, 1)
            end
        end
    end

    -- 正在摩擦时绘制硬毛刷触点效果
    if brushX and brushY then
        nvgBeginPath(nvg)
        nvgCircle(nvg, brushX, brushY, 18)
        StrokeRGBA(nvg, 240, 210, 138, 175)
        nvgStrokeWidth(nvg, 2.0)
        nvgStroke(nvg)
        -- 刷毛短线
        StrokeRGBA(nvg, 232, 206, 152, 160)
        nvgStrokeWidth(nvg, 1.3)
        for k = -2, 2 do
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, brushX + k * 5, brushY - 10)
            nvgLineTo(nvg, brushX + k * 5 - 3, brushY + 10)
            nvgStroke(nvg)
        end
    end
end

-- ============================================================================
-- 5. 精密游标卡尺与敲击声波
-- ============================================================================

---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param edgeVal number
---@param heightVal number
---@param animT number 0..1
---@param isDried boolean
function Renderer.DrawCaliperOverlay(nvg, cx, cy, radius, edgeVal, heightVal, animT, isDried)
    local t = Clamp(animT, 0.0, 1.0)
    local jawSpread = Lerp(radius * 1.35, radius * 0.96, t)
    local railY = cy - radius * 1.18

    -- 顶部金属主尺身
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - radius * 1.35, railY - 7, radius * 2.70, 14, 3)
    local metal = nvgLinearGradient(nvg, cx, railY - 7, cx, railY + 7,
        nvgRGBA(212, 216, 222, 230), nvgRGBA(132, 138, 148, 230))
    nvgFillPaint(nvg, metal)
    nvgFill(nvg)
    StrokeRGBA(nvg, 70, 74, 82, 220)
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)

    -- 毫米刻度细线
    StrokeRGBA(nvg, 45, 48, 55, 200)
    nvgStrokeWidth(nvg, 1.0)
    local tickStart = cx - radius * 1.20
    local tickEnd = cx + radius * 1.20
    local idx = 0
    local tx = tickStart
    while tx <= tickEnd do
        local th = (idx % 5 == 0) and 7 or 4
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, tx, railY + 7)
        nvgLineTo(nvg, tx, railY + 7 - th)
        nvgStroke(nvg)
        tx = tx + 6
        idx = idx + 1
    end

    -- 左右两个精密金属卡爪夹住核桃边缘
    for _, side in ipairs({ -1, 1 }) do
        local jx = cx + side * jawSpread
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, jx, railY + 6)
        nvgLineTo(nvg, jx, cy + radius * 0.25)
        nvgLineTo(nvg, jx + side * 8, cy + radius * 0.05)
        nvgLineTo(nvg, jx + side * 8, railY + 6)
        nvgClosePath(nvg)
        FillRGBA(nvg, 196, 202, 212, 225)
        nvgFill(nvg)
        StrokeRGBA(nvg, 75, 80, 90, 220)
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
    end

    -- 卡尺数显框（显示精确边宽，清晰大字）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - 76, railY - 31, 152, 26, 6)
    FillRGBA(nvg, 18, 24, 20, 242)
    nvgFill(nvg)
    StrokeRGBA(nvg, 238, 196, 106, 235)
    nvgStrokeWidth(nvg, 1.4)
    nvgStroke(nvg)

    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 14)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    if isDried then
        FillRGBA(nvg, 255, 234, 90, 255)
        nvgText(nvg, cx, railY - 18, string.format("干尺 边%.1f 高%.1f", edgeVal, heightVal), nil)
    else
        FillRGBA(nvg, 162, 255, 148, 255)
        nvgText(nvg, cx, railY - 18, string.format("湿尺 边%.1f 高%.1f", edgeVal, heightVal), nil)
    end
end

--- 绘制敲击听音的声波扩散环
---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param radius number
---@param timer number 0..1 (1刚开始, 0结束)
---@param quality integer 1..5
function Renderer.DrawSoundWave(nvg, cx, cy, radius, timer, quality)
    if timer <= 0 then return end
    local prog = 1.0 - timer
    local r = radius * (0.8 + prog * 0.95)
    local alpha = math.floor(timer * 235)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r)
    if quality >= 4 then
        StrokeRGBA(nvg, 255, 234, 72, alpha)
    elseif quality >= 2 then
        StrokeRGBA(nvg, 114, 242, 245, alpha)
    else
        StrokeRGBA(nvg, 224, 132, 112, alpha)
    end
    nvgStrokeWidth(nvg, quality >= 4 and 3.4 or 2.4)
    nvgStroke(nvg)

    -- 拟声词大号清晰气泡
    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 17)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    local label = quality >= 4 and "叮咚！玉石清响·好骨质" or (quality >= 2 and "嗒嗒 · 脆木标准声" or "噗噗… 发闷空壳预警!")
    local ty = cy - radius * (1.02 + prog * 0.24)
    -- 深棕描边阴影保证极高可读性
    FillRGBA(nvg, 24, 14, 8, alpha)
    nvgText(nvg, cx + 1.5, ty + 1.5, label, nil)
    if quality >= 4 then
        FillRGBA(nvg, 255, 237, 0, alpha)
    elseif quality >= 2 then
        FillRGBA(nvg, 114, 242, 245, alpha)
    else
        FillRGBA(nvg, 255, 108, 92, alpha)
    end
    nvgText(nvg, cx, ty, label, nil)
end

--- 绘制颗粒特效（绿皮碎屑 / 金色暴涨星芒）
---@param nvg NVGContextWrapper
---@param particles table[]
function Renderer.DrawParticles(nvg, particles)
    for _, p in ipairs(particles) do
        local a = math.floor(Clamp(p.life / math.max(0.01, p.maxLife), 0, 1) * 255)
        nvgBeginPath(nvg)
        nvgCircle(nvg, p.x, p.y, p.size)
        FillRGBA(nvg, p.r, p.g, p.b, a)
        nvgFill(nvg)
    end
end

return Renderer
