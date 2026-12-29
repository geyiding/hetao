-- ============================================================================
-- scripts/Walnut/UIBuilder.lua
-- 手机竖屏稳定常驻 UI 架构（彻底根治全量重建与跳屏 + 对照 @CTM_game-ui-design 大字层级与6级品质色）
--   • 三个主 Tab 页面开机一次性创建并常驻，切换只改 SetVisible
--   • 果摊 & 开果案台均为「一屏全容纳、零上下滚动」，所有点击只原地 SetText / SetStyle / SetWalnut
--   • 百宝阁勾选配对时原地刷新选中状态，不重建 ScrollView、不复位滚动位置
-- ============================================================================

local UI = require("urhox-libs/UI")
local Data = require("Walnut.Data")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")
local StageWidget = require("Walnut.StageWidget")
local Modals = require("Walnut.Modals")

local UIBuilder = {}

-- 配色体系（温暖紫檀红木 + @CTM_game-ui-design 6 级标准品质色）
local C = {
    bg         = { 24, 17, 13, 255 },
    barBg      = { 38, 26, 19, 255 },
    card       = { 48, 34, 25, 255 },
    cardAlt    = { 60, 43, 31, 255 },
    cardSel    = { 78, 56, 32, 255 },
    border     = { 192, 150, 86, 125 },
    borderGold = { 255, 214, 92, 240 },
    ivory      = { 252, 244, 228, 255 },
    sub        = { 216, 198, 170, 255 },
    muted      = { 166, 148, 124, 255 },
    btnActive  = { 188, 132, 44, 255 },
    btnDark    = { 58, 42, 31, 255 },
    btnDone    = { 44, 78, 48, 255 },
    strokeDark = { 54, 34, 18, 255 },

    -- @CTM_game-ui-design 6 级品质色
    q1Common   = { 181, 181, 181, 255 }, -- 普通
    q2Good     = { 162, 255, 148, 255 }, -- 优质/绿
    q3Rare     = { 114, 242, 245, 255 }, -- 稀有/青
    q4Epic     = { 239, 121, 255, 255 }, -- 史诗/紫 (三棱)
    q5Legend   = { 255, 237, 0, 255 },   -- 传说/金 (精配/大赚/金币)
    q6Mythic   = { 255, 86, 76, 255 },   -- 至臻/红 (五棱/连体/警示)
    warn       = { 255, 198, 72, 255 },
}

local STROKE_TITLE = { width = 2, color = { 48, 28, 14, 255 } }

-- 顶栏 & 底栏常驻引用
---@type Label|nil
local moneyLabel_ = nil
---@type Label|nil
local netLabel_ = nil
---@type table<string, Button>
local navButtons_ = {}

-- 三大常驻主页面容器
---@type Panel|nil
local stallView_ = nil
---@type Panel|nil
local benchView_ = nil
---@type Panel|nil
local vaultView_ = nil

-- ============================================================================
-- 果摊页常驻控件引用（零重建！）
-- ============================================================================
local stallRefs_ = {
    ---@type Label|nil
    varTitle = nil,
    ---@type Label|nil
    varSub = nil,
    ---@type WalnutStageWidget|nil
    stage = nil,
    ---@type table<string, Button>
    inspectBtns = {},
    ---@type Button|nil
    pickFocusBtn = nil,
    ---@type Button|nil
    buyBtn = nil,
    ---@type { card: Panel, thumb: WalnutThumbWidget, title: Label, sub: Label }[]
    slots = {},
}

-- ============================================================================
-- 开果案台页常驻控件引用（零重建！）
-- ============================================================================
local benchRefs_ = {
    ---@type Panel|nil
    emptyBox = nil,
    ---@type Panel|nil
    workBox = nil,
    ---@type { box: Panel, label: Label }[]
    stepPills = {},
    ---@type WalnutStageWidget|nil
    stage = nil,

    -- 各阶段常驻面板
    ---@type Panel|nil
    carveBox = nil,
    ---@type Label|nil
    carveTitle = nil,
    ---@type ProgressBar|nil
    carveBar = nil,
    ---@type Label|nil
    carveHint = nil,

    ---@type Panel|nil
    brushBox = nil,
    ---@type Label|nil
    brushTitle = nil,
    ---@type ProgressBar|nil
    brushBar = nil,

    ---@type Panel|nil
    measureBox = nil,
    ---@type Label|nil
    measureTitle = nil,
    ---@type Label|nil
    measureVal = nil,
    ---@type Label|nil
    measureDims = nil,
    ---@type Label|nil
    measureTags = nil,
    ---@type Button|nil
    measureNextBtn = nil,

    ---@type Panel|nil
    dryBox = nil,
    ---@type Label|nil
    dryTitle = nil,
    ---@type ProgressBar|nil
    dryBar = nil,

    ---@type Panel|nil
    summaryBox = nil,
    ---@type Panel|nil
    summaryBanner = nil,
    ---@type Label|nil
    summaryGrade = nil,
    ---@type Label|nil
    summaryProfit = nil,
    ---@type Label|nil
    summarySub = nil,
    ---@type Label|nil
    summaryLine1 = nil,
    ---@type Label|nil
    summaryLine2 = nil,
    ---@type Button|nil
    sumDetail1Btn = nil,
    ---@type Button|nil
    sumDetail2Btn = nil,
    ---@type Panel|nil
    sumSplitRow = nil,
    ---@type Button|nil
    sumSell1Btn = nil,
    ---@type Button|nil
    sumStore1Btn = nil,
    ---@type Button|nil
    sumSell2Btn = nil,
    ---@type Button|nil
    sumStore2Btn = nil,
    ---@type Button|nil
    sumAllSellBtn = nil,
    ---@type Button|nil
    sumAllStoreBtn = nil,
}

-- ============================================================================
-- 百宝阁页常驻控件引用（勾选配对时零重建！）
-- ============================================================================
local vaultRefs_ = {
    ---@type Label|nil
    statsLabel = nil,
    ---@type Button|nil
    tabSinglesBtn = nil,
    ---@type Button|nil
    tabPairsBtn = nil,
    ---@type Panel|nil
    pairPreviewBox = nil,
    ---@type WalnutStageWidget|nil
    pairStage = nil,
    ---@type Label|nil
    pairGrade = nil,
    ---@type Label|nil
    pairDiff = nil,
    ---@type Button|nil
    pairConfirmBtn = nil,
    ---@type Label|nil
    pairTipLabel = nil,
    ---@type Panel|nil
    listContainer = nil,
    ---@type string
    lastSignature = "",
    ---@type table<integer, { card: Panel, selBtn: Button }>
    singleCardMap = {},
}

-- ============================================================================
-- 辅助工具
-- ============================================================================

local function IsPickedInStall(id)
    for _, pid in ipairs(GameState.state.stallPickedIds) do
        if pid == id then return true end
    end
    return false
end

local function IsSelectedInVault(id)
    for _, sid in ipairs(GameState.state.vaultSelectedIds) do
        if sid == id then return true end
    end
    return false
end

---@param w Walnut
---@return string
local function BuildShortTagLine(w)
    local tags = Data.GetFeatureTags(w)
    local parts = {}
    for i = 1, math.min(5, #tags) do
        table.insert(parts, tags[i].text)
    end
    return table.concat(parts, " · ")
end

---@param w Walnut
---@return RGBAColor
local function GetWalnutQualityColor(w)
    if Data.HasFatalDefect(w) then return C.q6Mythic end
    if w.ribs >= 5 then return C.q6Mythic end
    if w.ribs == 4 or w.estimatedValue >= w.buyPrice * 6 then return C.q5Legend end
    if w.ribs == 3 or w.estimatedValue >= w.buyPrice * 3 then return C.q4Epic end
    if w.estimatedValue >= w.buyPrice * 1.4 then return C.q3Rare end
    if w.estimatedValue >= w.buyPrice * 0.9 then return C.q2Good end
    return C.q1Common
end

local function GetVarietyIndex(varId)
    for i, v in ipairs(Data.VARIETIES) do
        if v.id == varId then return i end
    end
    return 1
end

-- ============================================================================
-- 1. 原地同步函数（全部零 ClearChildren 整屏重建！）
-- ============================================================================

local function SyncTopAndNav()
    local s = GameState.state
    if moneyLabel_ then
        moneyLabel_:SetText("¥" .. tostring(s.money))
    end
    if netLabel_ then
        local net = s.totalEarned - s.totalSpent
        local sign = net >= 0 and "+" or ""
        netLabel_:SetText(string.format("净盈亏 %s¥%d", sign, net))
        netLabel_:SetFontColor(net >= 0 and C.q2Good or C.q6Mythic)
    end

    local tabMeta = {
        stall = "核农果摊",
        bench = s.opening and "开果案台 ●" or "开果案台",
        vault = string.format("百宝阁(%d)", #s.vaultSingles + #s.vaultPairs),
    }
    for key, btn in pairs(navButtons_) do
        btn:SetText(tabMeta[key])
        local active = (s.currentTab == key)
        btn:SetStyle({
            backgroundColor = active and C.btnActive or C.btnDark,
            borderColor = active and C.borderGold or C.border,
            borderWidth = active and 2 or 1,
        })
    end

    if stallView_ then stallView_:SetVisible(s.currentTab == "stall") end
    if benchView_ then benchView_:SetVisible(s.currentTab == "bench") end
    if vaultView_ then vaultView_:SetVisible(s.currentTab == "vault") end
end

--- 原地更新【核农果摊】（零跳动、零滚动复位！）
local function SyncStallUI()
    local s = GameState.state
    local curVar = Data.VARIETY_MAP[s.selectedVarietyId] or Data.VARIETIES[1]
    local vIdx = GetVarietyIndex(curVar.id)
    local focusW = (s.stallFocusId and GameState.FindStallWalnut(s.stallFocusId)) or s.stallBasket[1]
    if focusW then s.stallFocusId = focusW.id end

    if stallRefs_.varTitle then
        stallRefs_.varTitle:SetText(string.format("%s · ¥%d/颗 (%d/%d)", curVar.name, curVar.price, vIdx, #Data.VARIETIES))
    end
    if stallRefs_.varSub then
        stallRefs_.varSub:SetText(string.format("%s · %s", curVar.origin, curVar.tier))
    end

    -- 更新 4 个相面按钮状态
    local insp = focusW and focusW.clues.inspected or {}
    local labels = { color = "看皮", caliper = "量尺", shape = "观棱", weight = "听声" }
    for key, btn in pairs(stallRefs_.inspectBtns) do
        local done = insp[key] == true
        btn:SetText(done and ("✓" .. labels[key]) or labels[key])
        btn:SetStyle({
            backgroundColor = done and C.btnDone or C.cardAlt,
            borderColor = done and C.q2Good or C.border,
        })
    end

    if stallRefs_.pickFocusBtn and focusW then
        local picked = IsPickedInStall(focusW.id)
        stallRefs_.pickFocusBtn:SetText(picked and "✓已选(点取消)" or "+选入落刀")
        stallRefs_.pickFocusBtn:SetStyle({
            backgroundColor = picked and C.btnDone or C.btnActive,
            borderColor = picked and C.q2Good or C.borderGold,
        })
    end

    -- 原地更新 6 颗青皮槽位
    for i = 1, 6 do
        local slot = stallRefs_.slots[i]
        local w = s.stallBasket[i]
        if slot and w then
            local isPicked = IsPickedInStall(w.id)
            local isFocus = (s.stallFocusId == w.id)
            slot.thumb:SetWalnut(w, true, isPicked, "front")
            slot.card:SetStyle({
                backgroundColor = isPicked and C.cardSel or (isFocus and C.cardAlt or C.card),
                borderWidth = isPicked and 2 or (isFocus and 1.5 or 1),
                borderColor = isPicked and C.borderGold or (isFocus and C.q3Rare or C.border),
            })

            if isPicked then
                slot.title:SetText(string.format("✓ #%d已选", i))
                slot.title:SetFontColor(C.q5Legend)
            elseif isFocus then
                slot.title:SetText(string.format("#%d 相面中", i))
                slot.title:SetFontColor(C.q3Rare)
            else
                slot.title:SetText(string.format("#%d号青皮", i))
                slot.title:SetFontColor(C.ivory)
            end

            local subTxt = "轻点相面"
            local subCol = C.muted
            if w.clues.inspected.color and w.clues.skinColorRisk >= 2 then
                subTxt = "⚠有暗斑!"
                subCol = C.q6Mythic
            elseif w.clues.inspected.shape and (w.clues.bulgeHint == 2 or w.clues.bulgeHint == 3 or w.clues.bulgeHint == 4) then
                subTxt = "★鼓棱异相"
                subCol = C.q5Legend
            elseif w.clues.inspected.caliper then
                subTxt = string.format("外%.1fmm", w.clues.outerDia)
                subCol = w.clues.skinFeelLevel == 1 and C.q2Good or (w.clues.skinFeelLevel == 3 and C.warn or C.sub)
            elseif w.clues.inspected.color then
                subTxt = "青白鲜亮"
                subCol = C.q2Good
            end
            slot.sub:SetText(subTxt)
            slot.sub:SetFontColor(subCol)
        end
    end

    -- 底部大按钮
    if stallRefs_.buyBtn then
        local cnt = #s.stallPickedIds
        local cost = cnt * curVar.price
        if cnt == 0 then
            stallRefs_.buyBtn:SetText("先点上方选 1~2 颗青皮")
            stallRefs_.buyBtn:SetDisabled(true)
        elseif cnt == 1 then
            stallRefs_.buyBtn:SetText(string.format("付钱落刀 · 单补 (¥%d)", cost))
            stallRefs_.buyBtn:SetDisabled(false)
        else
            stallRefs_.buyBtn:SetText(string.format("付钱落刀 · 赌一对 (¥%d)", cost))
            stallRefs_.buyBtn:SetDisabled(false)
        end
    end
end

--- 原地更新【开果案台】（所有阶段原地切换 SetVisible，画布永不重建！）
local function SyncBenchUI()
    local op = GameState.state.opening
    local hasOp = (op ~= nil)
    if benchRefs_.emptyBox then benchRefs_.emptyBox:SetVisible(not hasOp) end
    if benchRefs_.workBox then benchRefs_.workBox:SetVisible(hasOp) end
    if not op then return end

    -- 更新 4 步进度胶囊
    local stepIdx = 1
    if op.step == "brushing" then stepIdx = 2
    elseif op.step == "measured" then stepIdx = 3
    elseif op.step == "drying" or op.step == "summary" then stepIdx = 4 end

    for i, pill in ipairs(benchRefs_.stepPills) do
        local isNow = (i == stepIdx)
        local isDone = (i < stepIdx) or (op.step == "summary")
        pill.box:SetStyle({
            backgroundColor = isNow and C.btnActive or (isDone and C.btnDone or C.card),
            borderColor = isNow and C.borderGold or (isDone and C.q2Good or C.border),
        })
        pill.label:SetFontColor(isNow and C.ivory or (isDone and C.q2Good or C.muted))
    end

    -- 切换 5 个阶段控制面板显隐
    if benchRefs_.carveBox then benchRefs_.carveBox:SetVisible(op.step == "carving") end
    if benchRefs_.brushBox then benchRefs_.brushBox:SetVisible(op.step == "brushing") end
    if benchRefs_.measureBox then benchRefs_.measureBox:SetVisible(op.step == "measured") end
    if benchRefs_.dryBox then benchRefs_.dryBox:SetVisible(op.step == "drying") end
    if benchRefs_.summaryBox then benchRefs_.summaryBox:SetVisible(op.step == "summary") end

    local aw = GameState.GetActiveWalnut()

    if op.step == "carving" and aw then
        if benchRefs_.carveTitle then
            benchRefs_.carveTitle:SetText(string.format("剥青皮 %d%% · 青皮厚 %.1fmm（防切太猛伤壳）",
                math.floor(op.cutProgress * 100), aw.skinThickness))
        end
        if benchRefs_.carveBar then benchRefs_.carveBar:SetValue(op.cutProgress) end
        if benchRefs_.carveHint then
            if op.currentIndex == 2 and op.walnuts[1] then
                local w1 = op.walnuts[1]
                benchRefs_.carveHint:SetText(string.format("🔥第1颗已出 %.1fmm！第2颗落在 %.1f~%.1fmm 即成六面精配！",
                    w1.wetEdge, w1.wetEdge - 0.5, w1.wetEdge + 0.5))
                benchRefs_.carveHint:SetFontColor(C.q5Legend)
            else
                benchRefs_.carveHint:SetText("直接用手指在青皮上稳健滑动，或点下方按钮安全落刀")
                benchRefs_.carveHint:SetFontColor(C.sub)
            end
        end

    elseif op.step == "brushing" and aw then
        if benchRefs_.brushTitle then
            benchRefs_.brushTitle:SetText(string.format("硬毛刷净果 %d%% · 擦净绿渣露出真容！",
                math.floor(op.brushProgress * 100)))
        end
        if benchRefs_.brushBar then benchRefs_.brushBar:SetValue(op.brushProgress) end

    elseif op.step == "measured" and aw then
        local ribInfo = Data.RIB_INFO[aw.ribs]
        if benchRefs_.measureTitle then
            benchRefs_.measureTitle:SetText(string.format("%s · %s", aw.varietyName, ribInfo.name))
            benchRefs_.measureTitle:SetFontColor(GetWalnutQualityColor(aw))
        end
        if benchRefs_.measureVal then
            benchRefs_.measureVal:SetText(string.format("初估 ¥%d", aw.estimatedValue))
            benchRefs_.measureVal:SetFontColor(C.q5Legend)
        end
        if benchRefs_.measureDims then
            benchRefs_.measureDims:SetText(string.format("湿尺：边%.1f · 肚%.1f · 高%.1fmm ｜ 重%.1fg",
                aw.wetEdge, aw.wetBelly, aw.wetHeight, aw.wetWeight))
        end
        if benchRefs_.measureTags then
            benchRefs_.measureTags:SetText(BuildShortTagLine(aw))
            benchRefs_.measureTags:SetFontColor(Data.HasFatalDefect(aw) and C.q6Mythic or C.q2Good)
        end
        if benchRefs_.measureNextBtn then
            local txt = (op.currentIndex < #op.walnuts)
                and "剥第 2 颗青皮（赌配对！）"
                or "入袋阴干 7 日（测缩尺/防裂）"
            benchRefs_.measureNextBtn:SetText(txt)
        end

    elseif op.step == "drying" then
        if benchRefs_.dryTitle then
            benchRefs_.dryTitle:SetText(string.format("密封袋阴干第 %d / 7 天 · 水分蒸发缩尺掉称中…", op.dryDay))
        end
        if benchRefs_.dryBar then
            benchRefs_.dryBar:SetValue(op.dryProgress)
        end

    elseif op.step == "summary" then
        local pe = op.pairEval
        local isTwo = (#op.walnuts == 2)
        local isPaired = (isTwo and pe ~= nil and pe.canPair)
        local totalVal = isPaired and pe.pairValue or (isTwo and (op.walnuts[1].estimatedValue + op.walnuts[2].estimatedValue) or op.walnuts[1].estimatedValue)
        local profit = totalVal - op.totalCost

        if benchRefs_.summaryBanner then
            benchRefs_.summaryBanner:SetStyle({
                borderColor = isPaired and C.q5Legend or (profit >= 0 and C.q2Good or C.q6Mythic),
            })
        end
        if benchRefs_.summaryGrade then
            if isTwo and pe then
                local multTxt = isPaired and string.format(" ×%.1f倍!", pe.multiplier) or ""
                benchRefs_.summaryGrade:SetText(pe.grade .. multTxt)
                benchRefs_.summaryGrade:SetFontColor(isPaired and C.q5Legend or C.warn)
            else
                benchRefs_.summaryGrade:SetText(op.walnuts[1].varietyName .. " · " .. op.walnuts[1].verdictTag)
                benchRefs_.summaryGrade:SetFontColor(GetWalnutQualityColor(op.walnuts[1]))
            end
        end
        if benchRefs_.summaryProfit then
            benchRefs_.summaryProfit:SetText(string.format("总估 ¥%d (%s¥%d)", totalVal, profit >= 0 and "+" or "", profit))
            benchRefs_.summaryProfit:SetFontColor(profit >= 0 and C.q2Good or C.q6Mythic)
        end
        if benchRefs_.summarySub then
            if isTwo and pe then
                benchRefs_.summarySub:SetText(string.format("误差：Δ边%.1f · Δ肚%.1f · Δ高%.1fmm ｜ Δ重%.1fg",
                    pe.dEdge, pe.dBelly, pe.dHeight, pe.dWeight))
            else
                local w1 = op.walnuts[1]
                benchRefs_.summarySub:SetText(string.format("干尺：边%.1f(缩-%.1f) · 肚%.1f · 高%.1fmm ｜ %.1fg",
                    w1.dryEdge, w1.wetEdge - w1.dryEdge, w1.dryBelly, w1.dryHeight, w1.dryWeight))
            end
        end

        -- 精简 1~2 行结果摘要（不再堆满屏小字！）
        local w1 = op.walnuts[1]
        if benchRefs_.summaryLine1 then
            local crack1 = op.dryCracked[1] and " [阴干暴裂!]" or ""
            benchRefs_.summaryLine1:SetText(string.format("#1 边%.1fmm ¥%d · %s%s",
                w1.dryEdge, w1.estimatedValue, BuildShortTagLine(w1), crack1))
            benchRefs_.summaryLine1:SetFontColor(GetWalnutQualityColor(w1))
        end
        if benchRefs_.summaryLine2 then
            if isTwo then
                local w2 = op.walnuts[2]
                local crack2 = op.dryCracked[2] and " [阴干暴裂!]" or ""
                benchRefs_.summaryLine2:SetVisible(true)
                benchRefs_.summaryLine2:SetText(string.format("#2 边%.1fmm ¥%d · %s%s",
                    w2.dryEdge, w2.estimatedValue, BuildShortTagLine(w2), crack2))
                benchRefs_.summaryLine2:SetFontColor(GetWalnutQualityColor(w2))
            else
                benchRefs_.summaryLine2:SetVisible(false)
            end
        end
        if benchRefs_.sumDetail2Btn then
            benchRefs_.sumDetail2Btn:SetVisible(isTwo)
        end

        -- 如果买了 2 颗但没配成对，显示拆单处理按钮（卖烂果、留好果找媳妇！）
        local showSplit = isTwo and (not isPaired)
        if benchRefs_.sumSplitRow then
            benchRefs_.sumSplitRow:SetVisible(showSplit)
        end
        if showSplit then
            if benchRefs_.sumSell1Btn then
                benchRefs_.sumSell1Btn:SetText(op.soldFlags[1] and "#1已结" or string.format("#1卖¥%d", w1.estimatedValue))
                benchRefs_.sumSell1Btn:SetDisabled(op.soldFlags[1])
            end
            if benchRefs_.sumStore1Btn then
                benchRefs_.sumStore1Btn:SetDisabled(op.soldFlags[1])
            end
            local w2 = op.walnuts[2]
            if benchRefs_.sumSell2Btn then
                benchRefs_.sumSell2Btn:SetText(op.soldFlags[2] and "#2已结" or string.format("#2卖¥%d", w2.estimatedValue))
                benchRefs_.sumSell2Btn:SetDisabled(op.soldFlags[2])
            end
            if benchRefs_.sumStore2Btn then
                benchRefs_.sumStore2Btn:SetDisabled(op.soldFlags[2])
            end
        end

        -- 底部两大整批按钮
        local remainVal = isPaired and pe.pairValue or 0
        if not isPaired then
            for i, dw in ipairs(op.walnuts) do
                if not op.soldFlags[i] then remainVal = remainVal + dw.estimatedValue end
            end
        end
        if benchRefs_.sumAllSellBtn then
            benchRefs_.sumAllSellBtn:SetText(isPaired and string.format("精对变现 ¥%d", remainVal) or string.format("全部卖出 ¥%d", remainVal))
        end
        if benchRefs_.sumAllStoreBtn then
            benchRefs_.sumAllStoreBtn:SetText(isPaired and "精对收入百宝阁" or "收入百宝阁配对")
        end
    end
end

--- 仅原地更新百宝阁配对预览 & 选中边框（绝不重建 ScrollView、绝不弹回顶部！）
local function SyncVaultSelectionOnly()
    local s = GameState.state
    for id, refs in pairs(vaultRefs_.singleCardMap) do
        local sel = IsSelectedInVault(id)
        refs.card:SetStyle({
            backgroundColor = sel and C.cardSel or C.card,
            borderWidth = sel and 2 or 1,
            borderColor = sel and C.borderGold or C.border,
        })
        refs.selBtn:SetText(sel and "✓已选" or "配对")
        refs.selBtn:SetStyle({
            backgroundColor = sel and C.btnActive or C.btnDark,
            borderColor = sel and C.borderGold or C.border,
        })
    end

    local isSingles = (s.vaultSubTab == "singles")
    local pe, wa, wb = GameState.GetVaultPairPreview()
    local showPreview = isSingles and pe ~= nil and wa ~= nil and wb ~= nil

    if vaultRefs_.pairPreviewBox then vaultRefs_.pairPreviewBox:SetVisible(showPreview) end
    if vaultRefs_.pairTipLabel then vaultRefs_.pairTipLabel:SetVisible(isSingles and not showPreview) end

    if showPreview and pe and wa and wb then
        if vaultRefs_.pairStage then
            vaultRefs_.pairStage.pairA = wa
            vaultRefs_.pairStage.pairB = wb
        end
        if vaultRefs_.pairGrade then
            local mult = pe.canPair and string.format(" ×%.1f倍 → ¥%d", pe.multiplier, pe.pairValue) or " · 不可配对"
            vaultRefs_.pairGrade:SetText(pe.grade .. mult)
            vaultRefs_.pairGrade:SetFontColor(pe.canPair and C.q5Legend or C.q6Mythic)
        end
        if vaultRefs_.pairDiff then
            vaultRefs_.pairDiff:SetText(string.format("Δ边%.1f · Δ肚%.1f · Δ高%.1fmm ｜ Δ重%.1fg",
                pe.dEdge, pe.dBelly, pe.dHeight, pe.dWeight))
        end
        if vaultRefs_.pairConfirmBtn then
            vaultRefs_.pairConfirmBtn:SetText(pe.canPair and string.format("结成精对 (估值 ¥%d!)", pe.pairValue) or "误差过大/不匹配")
            vaultRefs_.pairConfirmBtn:SetDisabled(not pe.canPair)
        end
    end
end

--- 计算仓库列表签名，只有增删物品或切换子页签时才重建列表内容！
local function ComputeVaultSignature()
    local s = GameState.state
    local parts = { s.vaultSubTab }
    if s.vaultSubTab == "singles" then
        for _, w in ipairs(s.vaultSingles) do table.insert(parts, tostring(w.id)) end
    else
        for _, p in ipairs(s.vaultPairs) do table.insert(parts, tostring(p.id)) end
    end
    return table.concat(parts, ",")
end

local function SyncVaultUI(forceList)
    local s = GameState.state
    if vaultRefs_.statsLabel then
        vaultRefs_.statsLabel:SetText(string.format("开果 %d ｜ 最高单果 ¥%d ｜ 最高精对 ¥%d ｜ 异形 %d",
            s.totalOpened, s.bestSingleValue, s.bestPairValue, s.mutantCount))
    end
    if vaultRefs_.tabSinglesBtn then
        local act = (s.vaultSubTab == "singles")
        vaultRefs_.tabSinglesBtn:SetText(string.format("单果库·配对 (%d)", #s.vaultSingles))
        vaultRefs_.tabSinglesBtn:SetStyle({
            backgroundColor = act and C.btnActive or C.btnDark,
            borderColor = act and C.borderGold or C.border,
        })
    end
    if vaultRefs_.tabPairsBtn then
        local act = (s.vaultSubTab == "pairs")
        vaultRefs_.tabPairsBtn:SetText(string.format("精对珍藏 (%d)", #s.vaultPairs))
        vaultRefs_.tabPairsBtn:SetStyle({
            backgroundColor = act and C.btnActive or C.btnDark,
            borderColor = act and C.borderGold or C.border,
        })
    end

    local sig = ComputeVaultSignature()
    if forceList or sig ~= vaultRefs_.lastSignature then
        vaultRefs_.lastSignature = sig
        vaultRefs_.singleCardMap = {}
        if vaultRefs_.listContainer then
            vaultRefs_.listContainer:ClearChildren()
            if s.vaultSubTab == "singles" then
                if #s.vaultSingles == 0 then
                    vaultRefs_.listContainer:AddChild(UI.Panel {
                        width = "100%",
                        padding = 28,
                        alignItems = "center",
                        children = {
                            UI.Label {
                                text = "单果库暂无存货 · 去【果摊】开出好果存进来找媳妇吧！",
                                fontSize = 14.5,
                                fontColor = C.muted,
                                whiteSpace = "normal",
                                textAlign = "center",
                            },
                        },
                    })
                else
                    for _, w in ipairs(s.vaultSingles) do
                        local selBtn = UI.Button {
                            text = "配对",
                            flexGrow = 1,
                            flexBasis = 0,
                            height = 38,
                            fontSize = 14,
                            onClick = function()
                                Audio.Play("walnut_tap", 0.75)
                                GameState.ToggleVaultSelect(w.id)
                                SyncVaultSelectionOnly() -- 原地刷新，零重建、零跳动！
                            end,
                        }
                        local card = UI.Panel {
                            width = "100%",
                            padding = 12,
                            gap = 8,
                            backgroundColor = C.card,
                            borderRadius = 10,
                            borderWidth = 1,
                            borderColor = C.border,
                            children = {
                                UI.Row {
                                    width = "100%",
                                    gap = 12,
                                    alignItems = "center",
                                    children = {
                                        StageWidget.Thumb { walnut = w, isGreen = false, viewMode = w.ribs >= 3 and "bottom" or "front", width = 66, height = 66 },
                                        UI.Panel {
                                            flexGrow = 1,
                                            flexShrink = 1,
                                            flexBasis = 0,
                                            gap = 4,
                                            children = {
                                                UI.Row {
                                                    width = "100%",
                                                    justifyContent = "space-between",
                                                    alignItems = "center",
                                                    children = {
                                                        UI.Label { text = w.varietyName, fontSize = 15.5, fontWeight = "bold", fontColor = C.ivory },
                                                        UI.Label { text = "¥" .. tostring(w.estimatedValue), fontSize = 17, fontWeight = "bold", fontColor = C.q5Legend },
                                                    },
                                                },
                                                UI.Label {
                                                    text = string.format("边%.1f · 肚%.1f · 高%.1fmm ｜ %.1fg",
                                                        w.dryEdge, w.dryBelly, w.dryHeight, w.dryWeight),
                                                    fontSize = 13.5,
                                                    fontColor = C.sub,
                                                },
                                                UI.Label {
                                                    text = BuildShortTagLine(w),
                                                    fontSize = 13,
                                                    fontColor = GetWalnutQualityColor(w),
                                                    whiteSpace = "normal",
                                                },
                                            },
                                        },
                                    },
                                },
                                UI.Row {
                                    width = "100%",
                                    gap = 8,
                                    children = {
                                        selBtn,
                                        UI.Button {
                                            text = "盘玩详鉴",
                                            variant = "secondary",
                                            flexGrow = 1,
                                            flexBasis = 0,
                                            height = 38,
                                            fontSize = 14,
                                            onClick = function() Modals.OpenWalnutDetail(w) end,
                                        },
                                        UI.Button {
                                            text = "卖出",
                                            variant = "secondary",
                                            width = 76,
                                            height = 38,
                                            fontSize = 14,
                                            onClick = function()
                                                local rev = GameState.SellVaultSingle(w.id)
                                                Audio.Play("walnut_coin", 0.9)
                                                UI.Toast.InfoGlobal("已卖出入账 ¥" .. tostring(rev), 2.0)
                                                UIBuilder.Refresh()
                                            end,
                                        },
                                    },
                                },
                            },
                        }
                        vaultRefs_.singleCardMap[w.id] = { card = card, selBtn = selBtn }
                        vaultRefs_.listContainer:AddChild(card)
                    end
                end
            else
                if #s.vaultPairs == 0 then
                    vaultRefs_.listContainer:AddChild(UI.Panel {
                        width = "100%",
                        padding = 28,
                        alignItems = "center",
                        children = {
                            UI.Label {
                                text = "尚未收藏精对 · 去开一对双胞胎或在【单果库】配成精对吧！",
                                fontSize = 14.5,
                                fontColor = C.muted,
                                whiteSpace = "normal",
                                textAlign = "center",
                            },
                        },
                    })
                else
                    for _, item in ipairs(s.vaultPairs) do
                        local ev = item.eval
                        vaultRefs_.listContainer:AddChild(UI.Panel {
                            width = "100%",
                            padding = 12,
                            gap = 8,
                            backgroundColor = C.card,
                            borderRadius = 10,
                            borderWidth = 1.8,
                            borderColor = C.borderGold,
                            children = {
                                UI.Row {
                                    width = "100%",
                                    justifyContent = "space-between",
                                    alignItems = "center",
                                    children = {
                                        UI.Label { text = item.walnutA.varietyName .. " · " .. ev.grade, fontSize = 15.5, fontWeight = "bold", fontColor = C.q5Legend },
                                        UI.Label { text = "¥" .. tostring(ev.pairValue), fontSize = 18, fontWeight = "bold", fontColor = C.q2Good },
                                    },
                                },
                                UI.Row {
                                    width = "100%",
                                    gap = 10,
                                    alignItems = "center",
                                    children = {
                                        StageWidget.Thumb { walnut = item.walnutA, isGreen = false, width = 62, height = 62 },
                                        StageWidget.Thumb { walnut = item.walnutB, isGreen = false, width = 62, height = 62 },
                                        UI.Panel {
                                            flexGrow = 1,
                                            flexShrink = 1,
                                            flexBasis = 0,
                                            gap = 4,
                                            children = {
                                                UI.Label { text = string.format("配对翻倍 ×%.1f", ev.multiplier), fontSize = 14.5, fontWeight = "bold", fontColor = C.ivory },
                                                UI.Label {
                                                    text = string.format("边%.1f/%.1f · Δ边%.1fmm",
                                                        item.walnutA.dryEdge, item.walnutB.dryEdge, ev.dEdge),
                                                    fontSize = 13,
                                                    fontColor = C.sub,
                                                },
                                            },
                                        },
                                    },
                                },
                                UI.Row {
                                    width = "100%",
                                    gap = 8,
                                    children = {
                                        UI.Button {
                                            text = string.format("出给藏家 ¥%d", ev.pairValue),
                                            variant = "primary",
                                            flexGrow = 1,
                                            flexBasis = 0,
                                            height = 40,
                                            fontSize = 14.5,
                                            onClick = function()
                                                local rev = GameState.SellVaultPair(item.id)
                                                Audio.Play("walnut_coin", 0.95)
                                                UI.Toast.SuccessGlobal("精对高价成交！入账 ¥" .. tostring(rev), 2.5)
                                                UIBuilder.Refresh()
                                            end,
                                        },
                                        UI.Button {
                                            text = "盘玩",
                                            variant = "secondary",
                                            width = 72,
                                            height = 40,
                                            fontSize = 14,
                                            onClick = function() Modals.OpenWalnutDetail(item.walnutA) end,
                                        },
                                        UI.Button {
                                            text = "拆对",
                                            variant = "secondary",
                                            width = 64,
                                            height = 40,
                                            fontSize = 14,
                                            onClick = function()
                                                GameState.SplitVaultPair(item.id)
                                                UI.Toast.InfoGlobal("已拆回单果库", 1.8)
                                                UIBuilder.Refresh()
                                            end,
                                        },
                                    },
                                },
                            },
                        })
                    end
                end
            end
        end
    end

    SyncVaultSelectionOnly()
end

--- 全局状态同步入口（只做原地属性同步，绝不清空重造根视图！）
function UIBuilder.Refresh()
    SyncTopAndNav()
    local tab = GameState.state.currentTab
    if tab == "stall" then
        SyncStallUI()
    elseif tab == "bench" then
        SyncBenchUI()
    else
        SyncVaultUI(false)
    end
end

-- ============================================================================
-- 2. 一次性构建三大常驻页面（开机只建一次！）
-- ============================================================================

local function CreateStallView()
    stallRefs_.varTitle = UI.Label {
        text = "老树四座楼 · ¥128/颗",
        fontSize = 16,
        fontWeight = "bold",
        fontColor = C.q5Legend,
        textAlign = "center",
    }
    stallRefs_.varSub = UI.Label {
        text = "河北涞水 · 市场硬通",
        fontSize = 13,
        fontColor = C.sub,
        textAlign = "center",
    }

    local function SwitchVariety(delta)
        local curIdx = GetVarietyIndex(GameState.state.selectedVarietyId)
        local nxt = ((curIdx - 1 + delta) % #Data.VARIETIES) + 1
        Audio.Play("walnut_tap", 0.75)
        GameState.RefreshBasket(Data.VARIETIES[nxt].id, true)
        SyncStallUI()
    end

    -- 品种切换条（固定位置、绝不弹跳！）
    local varietyBar = UI.Row {
        width = "100%",
        height = 50,
        gap = 6,
        alignItems = "center",
        children = {
            UI.Button {
                text = "◀",
                variant = "secondary",
                width = 44,
                height = 46,
                fontSize = 16,
                onClick = function() SwitchVariety(-1) end,
            },
            UI.Panel {
                flexGrow = 1,
                flexBasis = 0,
                height = 46,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = C.card,
                borderRadius = 8,
                borderWidth = 1,
                borderColor = C.borderGold,
                onClick = function() Modals.OpenVarietyInfo(GameState.state.selectedVarietyId) end,
                children = { stallRefs_.varTitle, stallRefs_.varSub },
            },
            UI.Button {
                text = "▶",
                variant = "secondary",
                width = 44,
                height = 46,
                fontSize = 16,
                onClick = function() SwitchVariety(1) end,
            },
            UI.Button {
                text = "攻略",
                variant = "secondary",
                width = 58,
                height = 46,
                fontSize = 14,
                paddingHorizontal = 4,
                onClick = function() Modals.OpenVarietyInfo(GameState.state.selectedVarietyId) end,
            },
        },
    }

    -- 超大相面案台（自适应撑满中间黄金视觉区！）
    stallRefs_.stage = StageWidget.Stage {
        mode = "stall",
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        minHeight = 195,
    }

    -- 4 个大号相面按钮 + 选入落刀按钮
    local function MakeInspectBtn(key, label)
        local btn = UI.Button {
            text = label,
            flexGrow = 1,
            flexBasis = 0,
            height = 40,
            fontSize = 14,
            borderRadius = 7,
            paddingHorizontal = 4,
            onClick = function()
                local fw = GameState.InspectFocusedStall(key)
                if fw then
                    if key == "weight" then
                        if stallRefs_.stage then stallRefs_.stage:TriggerShake() end
                        Audio.Play("walnut_knock_mid", 0.7)
                    elseif key == "caliper" then
                        Audio.Play("walnut_caliper", 0.8)
                    else
                        Audio.Play("walnut_tap", 0.8)
                    end
                    SyncStallUI() -- 仅原地刷新按钮与胶囊，画布绝不重建！
                end
            end,
        }
        stallRefs_.inspectBtns[key] = btn
        return btn
    end

    stallRefs_.pickFocusBtn = UI.Button {
        text = "+选入落刀",
        width = 112,
        height = 40,
        fontSize = 13.5,
        borderRadius = 7,
        paddingHorizontal = 6,
        onClick = function()
            if GameState.state.stallFocusId then
                Audio.Play("walnut_tap", 0.8)
                GameState.TogglePickStallWalnut(GameState.state.stallFocusId)
                SyncStallUI()
            end
        end,
    }

    local toolRow = UI.Row {
        width = "100%",
        gap = 6,
        children = {
            MakeInspectBtn("color", "看皮"),
            MakeInspectBtn("caliper", "量尺"),
            MakeInspectBtn("shape", "观棱"),
            MakeInspectBtn("weight", "听声"),
            stallRefs_.pickFocusBtn,
        },
    }

    -- 6 颗青皮果篮（3列×2行，开机建好永久常驻！）
    local gridCards = {}
    stallRefs_.slots = {}
    for i = 1, 6 do
        local thumb = StageWidget.Thumb { isGreen = true, width = 58, height = 58 }
        local title = UI.Label { text = "#" .. tostring(i) .. "号", fontSize = 14, fontWeight = "bold", fontColor = C.ivory }
        local sub = UI.Label { text = "轻点相面", fontSize = 12.5, fontColor = C.muted }
        local card = UI.Panel {
            width = "100%",
            paddingVertical = 8,
            paddingHorizontal = 4,
            gap = 2,
            alignItems = "center",
            borderRadius = 9,
            backgroundColor = C.card,
            borderWidth = 1,
            borderColor = C.border,
            onClick = function()
                local w = GameState.state.stallBasket[i]
                if not w then return end
                Audio.Play("walnut_tap", 0.7)
                if GameState.state.stallFocusId == w.id then
                    GameState.TogglePickStallWalnut(w.id)
                else
                    GameState.state.stallFocusId = w.id
                    if #GameState.state.stallPickedIds == 0 then
                        GameState.TogglePickStallWalnut(w.id)
                    end
                end
                SyncStallUI() -- 零重建、零闪跳！
            end,
            children = { thumb, title, sub },
        }
        stallRefs_.slots[i] = { card = card, thumb = thumb, title = title, sub = sub }
        table.insert(gridCards, card)
    end

    local basketGrid = UI.SimpleGrid {
        width = "100%",
        columns = 3,
        gap = 8,
        children = gridCards,
    }

    stallRefs_.buyBtn = UI.Button {
        text = "付钱落刀",
        variant = "primary",
        flexGrow = 1,
        flexBasis = 0,
        height = 50,
        fontSize = 16.5,
        onClick = function()
            local ok, msg = GameState.BuyAndStartOpening()
            if ok then
                Audio.Play("walnut_coin", 0.85)
                if benchRefs_.stage then
                    benchRefs_.stage:ClearEffects()
                    benchRefs_.stage:SetViewMode("front")
                end
                UI.Toast.SuccessGlobal(msg, 2.0)
                UIBuilder.Refresh()
            else
                UI.Toast.WarningGlobal(msg, 2.4)
            end
        end,
    }

    local bottomRow = UI.Row {
        width = "100%",
        gap = 8,
        children = {
            UI.Button {
                text = "换筐 ¥10",
                variant = "secondary",
                width = 104,
                height = 50,
                fontSize = 14.5,
                onClick = function()
                    local ok, msg = GameState.RefreshBasket(GameState.state.selectedVarietyId, false)
                    Audio.Play("walnut_tap", 0.8)
                    if ok then
                        UI.Toast.InfoGlobal(msg, 1.6)
                        SyncTopAndNav()
                        SyncStallUI()
                    else
                        UI.Toast.WarningGlobal(msg, 2.2)
                    end
                end,
            },
            stallRefs_.buyBtn,
        },
    }

    return UI.Panel {
        width = "100%",
        height = "100%",
        gap = 8,
        children = {
            varietyBar,
            stallRefs_.stage,
            toolRow,
            basketGrid,
            bottomRow,
        },
    }
end

local function CreateBenchView()
    -- 空置提示页
    benchRefs_.emptyBox = UI.Panel {
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        gap = 16,
        padding = 24,
        children = {
            UI.Label { text = "开果案台已清理干净", fontSize = 20, fontWeight = "bold", fontColor = C.q5Legend, textStroke = STROKE_TITLE },
            UI.Label {
                text = "先去【核农果摊】挑好 1~2 颗青皮落刀吧！",
                fontSize = 15,
                fontColor = C.sub,
                textAlign = "center",
                whiteSpace = "normal",
            },
            UI.Button {
                text = "去果摊挑青皮",
                variant = "primary",
                width = 220,
                height = 50,
                fontSize = 16.5,
                onClick = function()
                    Audio.Play("walnut_tap", 0.75)
                    GameState.state.currentTab = "stall"
                    UIBuilder.Refresh()
                end,
            },
        },
    }

    -- 4 步进度条（常驻）
    local stepNames = { "①剥皮", "②刷果", "③验尺", "④阴干" }
    local stepWidgets = {}
    benchRefs_.stepPills = {}
    for i, nm in ipairs(stepNames) do
        local lb = UI.Label { text = nm, fontSize = 13.5, fontWeight = "bold", fontColor = C.muted }
        local box = UI.Panel {
            flexGrow = 1,
            flexBasis = 0,
            height = 32,
            borderRadius = 6,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = C.card,
            borderWidth = 1,
            borderColor = C.border,
            children = { lb },
        }
        benchRefs_.stepPills[i] = { box = box, label = lb }
        table.insert(stepWidgets, box)
    end

    -- 超大常驻交互画布（绝不重建！）
    benchRefs_.stage = StageWidget.Stage {
        mode = "bench",
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        minHeight = 250,
        onProgressChange = function(kind, payload)
            if kind == "cut_step" then
                if benchRefs_.carveBar then benchRefs_.carveBar:SetValue(payload) end
                if benchRefs_.carveTitle then
                    local aw = GameState.GetActiveWalnut()
                    benchRefs_.carveTitle:SetText(string.format("剥青皮 %d%% · 青皮厚 %.1fmm",
                        math.floor(payload * 100), aw and aw.skinThickness or 4.5))
                end
            elseif kind == "brush_step" then
                if benchRefs_.brushBar then benchRefs_.brushBar:SetValue(payload) end
                if benchRefs_.brushTitle then
                    benchRefs_.brushTitle:SetText(string.format("硬毛刷净果 %d%% · 擦净绿渣露出真容！",
                        math.floor(payload * 100)))
                end
            elseif kind == "dry_tick" then
                if benchRefs_.dryTitle then
                    benchRefs_.dryTitle:SetText(string.format("密封袋阴干第 %d / 7 天 · 缩尺掉称考验中…", payload))
                end
                local op = GameState.state.opening
                if benchRefs_.dryBar and op then benchRefs_.dryBar:SetValue(op.dryProgress) end
            elseif kind == "knife_scar" then
                UI.Toast.ErrorGlobal("下刀过猛！核桃壳已留下永久刀伤！", 2.6)
            elseif kind == "carved" then
                UI.Toast.InfoGlobal("青皮剥离！用毛刷刷净绿渣！", 1.8)
                SyncBenchUI()
            elseif kind == "brushed" then
                local aw = GameState.GetActiveWalnut()
                if aw and aw.ribs >= 3 then
                    UI.Toast.SuccessGlobal("大涨！！惊现" .. Data.RIB_INFO[aw.ribs].name .. "！！", 3.2)
                elseif aw and Data.HasFatalDefect(aw) then
                    UI.Toast.ErrorGlobal("糟了！刷出致命硬伤…", 2.6)
                end
                SyncBenchUI()
            elseif kind == "dried" then
                if payload == true then
                    UI.Toast.ErrorGlobal("啪嚓！阴干途中发生开裂！", 2.8)
                else
                    UI.Toast.SuccessGlobal("七日阴干完成！最终干尺已锁定！", 2.2)
                end
                SyncBenchUI()
            end
        end,
    }

    -- 阶段 1：切青皮常驻区
    benchRefs_.carveTitle = UI.Label { text = "剥青皮 0%", fontSize = 15, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.carveBar = UI.ProgressBar { width = "100%", height = 16, value = 0, max = 1, variant = "success", borderRadius = 8 }
    benchRefs_.carveHint = UI.Label { text = "", fontSize = 13.5, fontColor = C.sub, whiteSpace = "normal", lineHeight = 1.4 }
    benchRefs_.carveBox = UI.Panel {
        width = "100%",
        padding = 14,
        gap = 10,
        backgroundColor = C.card,
        borderRadius = 10,
        borderWidth = 1,
        borderColor = C.border,
        children = {
            benchRefs_.carveTitle,
            benchRefs_.carveBar,
            benchRefs_.carveHint,
            UI.Button {
                text = "稳健下一刀（安全剥皮）",
                variant = "primary",
                width = "100%",
                height = 48,
                fontSize = 16,
                onClick = function()
                    if benchRefs_.stage then benchRefs_.stage:PerformSafeCutStep() end
                end,
            },
        },
    }

    -- 阶段 2：刷果常驻区
    benchRefs_.brushTitle = UI.Label { text = "硬毛刷净果 0%", fontSize = 15, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.brushBar = UI.ProgressBar { width = "100%", height = 16, value = 0, max = 1, variant = "warning", borderRadius = 8 }
    benchRefs_.brushBox = UI.Panel {
        width = "100%",
        padding = 14,
        gap = 10,
        backgroundColor = C.card,
        borderRadius = 10,
        borderWidth = 1,
        borderColor = C.border,
        children = {
            benchRefs_.brushTitle,
            benchRefs_.brushBar,
            UI.Label { text = "手指在核桃上来回擦拭，把青汁残渣刷干净！", fontSize = 13.5, fontColor = C.sub, whiteSpace = "normal" },
            UI.Button {
                text = "硬毛刷快刷清理",
                variant = "primary",
                width = "100%",
                height = 48,
                fontSize = 16,
                onClick = function()
                    if benchRefs_.stage then benchRefs_.stage:PerformQuickBrushStep() end
                end,
            },
        },
    }

    -- 阶段 3：湿尺初验常驻区
    benchRefs_.measureTitle = UI.Label { text = "", fontSize = 17, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.measureVal = UI.Label { text = "", fontSize = 17, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.measureDims = UI.Label { text = "", fontSize = 14.5, fontWeight = "bold", fontColor = C.ivory, whiteSpace = "normal" }
    benchRefs_.measureTags = UI.Label { text = "", fontSize = 14, fontColor = C.q2Good, whiteSpace = "normal" }
    benchRefs_.measureNextBtn = UI.Button {
        text = "入袋阴干 7 日",
        variant = "primary",
        flexGrow = 1,
        flexBasis = 0,
        height = 48,
        fontSize = 15.5,
        onClick = function()
            Audio.Play("walnut_tap", 0.8)
            GameState.AdvanceAfterMeasure()
            if benchRefs_.stage then
                benchRefs_.stage:ClearEffects()
                benchRefs_.stage:SetViewMode("front")
            end
            SyncBenchUI()
        end,
    }
    benchRefs_.measureBox = UI.Panel {
        width = "100%",
        padding = 14,
        gap = 8,
        backgroundColor = C.card,
        borderRadius = 10,
        borderWidth = 1.5,
        borderColor = C.borderGold,
        children = {
            UI.Row {
                width = "100%",
                justifyContent = "space-between",
                alignItems = "center",
                children = { benchRefs_.measureTitle, benchRefs_.measureVal },
            },
            benchRefs_.measureDims,
            benchRefs_.measureTags,
            UI.Label {
                text = "⚠ 湿果阴干会缩尺 3%~5%，夹生果还可能开裂！",
                fontSize = 13,
                fontColor = C.warn,
                whiteSpace = "normal",
            },
            UI.Row {
                width = "100%",
                gap = 8,
                children = {
                    UI.Button {
                        text = "敲击听声",
                        variant = "secondary",
                        width = 100,
                        height = 48,
                        fontSize = 14.5,
                        onClick = function()
                            local aw = GameState.GetActiveWalnut()
                            if aw and benchRefs_.stage then benchRefs_.stage:TriggerKnock(aw.quality) end
                        end,
                    },
                    benchRefs_.measureNextBtn,
                },
            },
        },
    }

    -- 阶段 4：阴干中常驻区
    benchRefs_.dryTitle = UI.Label { text = "密封袋阴干第 1 / 7 天…", fontSize = 16, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.dryBar = UI.ProgressBar { width = "100%", height = 16, value = 0, max = 1, variant = "primary", borderRadius = 8 }
    benchRefs_.dryBox = UI.Panel {
        width = "100%",
        padding = 16,
        gap = 10,
        backgroundColor = C.card,
        borderRadius = 10,
        borderWidth = 1.5,
        borderColor = C.borderGold,
        alignItems = "center",
        children = {
            benchRefs_.dryTitle,
            benchRefs_.dryBar,
            UI.Label {
                text = "老玩家铁律：湿果不算数，阴干不裂、稳住大尺寸才算真赢！",
                fontSize = 13.5,
                fontColor = C.sub,
                whiteSpace = "normal",
                textAlign = "center",
            },
        },
    }

    -- 阶段 5：终评结算常驻区（一屏精简大字！）
    benchRefs_.summaryGrade = UI.Label { text = "", fontSize = 17, fontWeight = "bold", fontColor = C.q5Legend }
    benchRefs_.summaryProfit = UI.Label { text = "", fontSize = 16.5, fontWeight = "bold", fontColor = C.q2Good }
    benchRefs_.summarySub = UI.Label { text = "", fontSize = 13.5, fontColor = C.ivory, whiteSpace = "normal" }
    benchRefs_.summaryLine1 = UI.Label { text = "", fontSize = 13.5, fontColor = C.sub, whiteSpace = "normal" }
    benchRefs_.summaryLine2 = UI.Label { text = "", fontSize = 13.5, fontColor = C.sub, whiteSpace = "normal" }

    benchRefs_.sumDetail1Btn = UI.Button {
        text = "#1 详鉴/盘玩",
        variant = "secondary",
        flexGrow = 1,
        flexBasis = 0,
        height = 38,
        fontSize = 13.5,
        onClick = function()
            local op = GameState.state.opening
            if op and op.walnuts[1] then Modals.OpenWalnutDetail(op.walnuts[1]) end
        end,
    }
    benchRefs_.sumDetail2Btn = UI.Button {
        text = "#2 详鉴/盘玩",
        variant = "secondary",
        flexGrow = 1,
        flexBasis = 0,
        height = 38,
        fontSize = 13.5,
        onClick = function()
            local op = GameState.state.opening
            if op and op.walnuts[2] then Modals.OpenWalnutDetail(op.walnuts[2]) end
        end,
    }

    local function MakeSplitBtn(idx, act, label)
        return UI.Button {
            text = label,
            variant = "secondary",
            flexGrow = 1,
            flexBasis = 0,
            height = 36,
            fontSize = 13,
            paddingHorizontal = 4,
            onClick = function()
                local msg, closed = GameState.SettleSessionOne(idx, act)
                if msg ~= "" then
                    Audio.Play(act == "sell" and "walnut_coin" or "walnut_tap", 0.85)
                    UI.Toast.InfoGlobal(msg, 2.0)
                    if closed then
                        GameState.state.currentTab = (act == "store") and "vault" or "stall"
                    end
                    UIBuilder.Refresh()
                end
            end,
        }
    end
    benchRefs_.sumSell1Btn = MakeSplitBtn(1, "sell", "#1卖")
    benchRefs_.sumStore1Btn = MakeSplitBtn(1, "store", "#1入库")
    benchRefs_.sumSell2Btn = MakeSplitBtn(2, "sell", "#2卖")
    benchRefs_.sumStore2Btn = MakeSplitBtn(2, "store", "#2入库")
    benchRefs_.sumSplitRow = UI.Row {
        width = "100%",
        gap = 6,
        children = {
            benchRefs_.sumSell1Btn,
            benchRefs_.sumStore1Btn,
            benchRefs_.sumSell2Btn,
            benchRefs_.sumStore2Btn,
        },
    }

    benchRefs_.sumAllSellBtn = UI.Button {
        text = "全部卖出",
        variant = "primary",
        flexGrow = 1,
        flexBasis = 0,
        height = 48,
        fontSize = 15.5,
        onClick = function()
            local rev = GameState.SellSessionAll()
            Audio.Play("walnut_coin", 0.95)
            UI.Toast.SuccessGlobal("已变现入账 ¥" .. tostring(rev) .. "！", 2.2)
            UIBuilder.Refresh()
        end,
    }
    benchRefs_.sumAllStoreBtn = UI.Button {
        text = "收入百宝阁",
        variant = "secondary",
        flexGrow = 1,
        flexBasis = 0,
        height = 48,
        fontSize = 15.5,
        onClick = function()
            local op = GameState.state.opening
            local asPair = (op ~= nil and #op.walnuts == 2 and op.pairEval ~= nil and op.pairEval.canPair)
            local msg = GameState.StoreSessionToVault(asPair)
            Audio.Play("walnut_tap", 0.85)
            UI.Toast.SuccessGlobal(msg, 2.2)
            UIBuilder.Refresh()
        end,
    }

    benchRefs_.summaryBanner = UI.Panel {
        width = "100%",
        padding = 12,
        gap = 6,
        backgroundColor = C.card,
        borderRadius = 10,
        borderWidth = 1.8,
        borderColor = C.borderGold,
        children = {
            UI.Row {
                width = "100%",
                justifyContent = "space-between",
                alignItems = "center",
                children = { benchRefs_.summaryGrade, benchRefs_.summaryProfit },
            },
            benchRefs_.summarySub,
            benchRefs_.summaryLine1,
            benchRefs_.summaryLine2,
            UI.Row { width = "100%", gap = 8, children = { benchRefs_.sumDetail1Btn, benchRefs_.sumDetail2Btn } },
            benchRefs_.sumSplitRow,
        },
    }

    benchRefs_.summaryBox = UI.Panel {
        width = "100%",
        gap = 8,
        children = {
            benchRefs_.summaryBanner,
            UI.Row { width = "100%", gap = 8, children = { benchRefs_.sumAllSellBtn, benchRefs_.sumAllStoreBtn } },
        },
    }

    benchRefs_.workBox = UI.Panel {
        width = "100%",
        height = "100%",
        gap = 8,
        children = {
            UI.Row { width = "100%", gap = 6, children = stepWidgets },
            benchRefs_.stage,
            benchRefs_.carveBox,
            benchRefs_.brushBox,
            benchRefs_.measureBox,
            benchRefs_.dryBox,
            benchRefs_.summaryBox,
        },
    }

    return UI.Panel {
        width = "100%",
        height = "100%",
        children = {
            benchRefs_.emptyBox,
            benchRefs_.workBox,
        },
    }
end

local function CreateVaultView()
    vaultRefs_.statsLabel = UI.Label {
        text = "开果 0 ｜ 最高单果 ¥0",
        fontSize = 13.5,
        fontColor = C.q5Legend,
        textAlign = "center",
    }
    vaultRefs_.tabSinglesBtn = UI.Button {
        text = "单果库·配对 (0)",
        flexGrow = 1,
        flexBasis = 0,
        height = 42,
        fontSize = 14.5,
        onClick = function()
            Audio.Play("walnut_tap", 0.7)
            GameState.state.vaultSubTab = "singles"
            SyncVaultUI(true)
        end,
    }
    vaultRefs_.tabPairsBtn = UI.Button {
        text = "精对珍藏 (0)",
        flexGrow = 1,
        flexBasis = 0,
        height = 42,
        fontSize = 14.5,
        onClick = function()
            Audio.Play("walnut_tap", 0.7)
            GameState.state.vaultSubTab = "pairs"
            SyncVaultUI(true)
        end,
    }

    -- 顶部固定配对工坊比对栏（选中 2 颗时显现，绝不让下方列表跳动！）
    vaultRefs_.pairStage = StageWidget.Stage { mode = "pair", width = "100%", height = 136 }
    vaultRefs_.pairGrade = UI.Label { text = "", fontSize = 15.5, fontWeight = "bold", fontColor = C.q5Legend }
    vaultRefs_.pairDiff = UI.Label { text = "", fontSize = 13.5, fontColor = C.ivory }
    vaultRefs_.pairConfirmBtn = UI.Button {
        text = "结成精对",
        variant = "primary",
        flexGrow = 1,
        flexBasis = 0,
        height = 42,
        fontSize = 14.5,
        onClick = function()
            local ok, msg = GameState.ConfirmVaultPair()
            if ok then
                Audio.Play("walnut_jackpot", 0.95)
                UI.Toast.SuccessGlobal(msg, 3.0)
                UIBuilder.Refresh()
            else
                UI.Toast.WarningGlobal(msg, 2.4)
            end
        end,
    }
    vaultRefs_.pairPreviewBox = UI.Panel {
        width = "100%",
        padding = 10,
        gap = 6,
        visible = false,
        backgroundColor = C.cardAlt,
        borderRadius = 10,
        borderWidth = 1.6,
        borderColor = C.borderGold,
        children = {
            vaultRefs_.pairStage,
            vaultRefs_.pairGrade,
            vaultRefs_.pairDiff,
            UI.Row {
                width = "100%",
                gap = 8,
                children = {
                    UI.Button {
                        text = "取消",
                        variant = "secondary",
                        width = 76,
                        height = 42,
                        fontSize = 14,
                        onClick = function()
                            GameState.state.vaultSelectedIds = {}
                            SyncVaultSelectionOnly()
                        end,
                    },
                    vaultRefs_.pairConfirmBtn,
                },
            },
        },
    }

    vaultRefs_.pairTipLabel = UI.Label {
        text = "💡 勾选任意 2 颗同品种、尺寸接近的单果即可结成【六面精配】，身价翻 2~3.5 倍！",
        fontSize = 13.5,
        fontColor = C.sub,
        whiteSpace = "normal",
        lineHeight = 1.4,
    }

    vaultRefs_.listContainer = UI.Panel {
        width = "100%",
        gap = 10,
        paddingBottom = 10,
    }

    return UI.Panel {
        width = "100%",
        height = "100%",
        gap = 8,
        children = {
            UI.Panel {
                width = "100%",
                paddingVertical = 8,
                paddingHorizontal = 10,
                backgroundColor = C.card,
                borderRadius = 8,
                borderWidth = 1,
                borderColor = C.border,
                children = { vaultRefs_.statsLabel },
            },
            UI.Row { width = "100%", gap = 8, children = { vaultRefs_.tabSinglesBtn, vaultRefs_.tabPairsBtn } },
            vaultRefs_.pairPreviewBox,
            vaultRefs_.pairTipLabel,
            UI.ScrollView {
                width = "100%",
                flexGrow = 1,
                flexBasis = 0,
                scrollY = true,
                children = { vaultRefs_.listContainer },
            },
        },
    }
end

-- ============================================================================
-- 3. 根界面装配（一次性挂载三个常驻视图）
-- ============================================================================

---@return Panel
function UIBuilder.BuildRoot()
    moneyLabel_ = UI.Label {
        text = "¥1200",
        fontSize = 22,
        fontWeight = "bold",
        fontColor = C.q5Legend,
        textStroke = STROKE_TITLE,
    }
    netLabel_ = UI.Label {
        text = "净盈亏 +¥0",
        fontSize = 13,
        fontColor = C.q2Good,
    }

    local topBar = UI.Panel {
        width = "100%",
        height = 60,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "space-between",
        paddingHorizontal = 12,
        backgroundColor = C.barBg,
        borderBottomWidth = 1,
        borderBottomColor = C.border,
        children = {
            UI.Panel {
                gap = 1,
                children = {
                    UI.Row {
                        gap = 8,
                        alignItems = "center",
                        children = {
                            UI.Label { text = "青皮开核录", fontSize = 15, fontWeight = "bold", fontColor = C.ivory },
                            moneyLabel_,
                        },
                    },
                    netLabel_,
                },
            },
            UI.Row {
                gap = 8,
                alignItems = "center",
                children = {
                    UI.Button {
                        text = "行话宝典",
                        variant = "primary",
                        height = 38,
                        fontSize = 14,
                        paddingHorizontal = 12,
                        onClick = function() Modals.OpenGlossary() end,
                    },
                    UI.Button {
                        text = "账房",
                        variant = "secondary",
                        height = 38,
                        fontSize = 14,
                        paddingHorizontal = 12,
                        onClick = function() Modals.OpenAccountModal(UIBuilder.Refresh) end,
                    },
                },
            },
        },
    }

    stallView_ = CreateStallView()
    benchView_ = CreateBenchView()
    vaultView_ = CreateVaultView()

    local contentHost = UI.Panel {
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        paddingHorizontal = 10,
        paddingVertical = 8,
        overflow = "hidden",
        children = {
            stallView_,
            benchView_,
            vaultView_,
        },
    }

    local function MakeNavBtn(key, label)
        local btn = UI.Button {
            text = label,
            flexGrow = 1,
            flexBasis = 0,
            height = 46,
            fontSize = 15,
            borderRadius = 9,
            onClick = function()
                if GameState.state.currentTab ~= key then
                    Audio.Play("walnut_tap", 0.75)
                    GameState.state.currentTab = key
                    UIBuilder.Refresh()
                end
            end,
        }
        navButtons_[key] = btn
        return btn
    end

    local bottomNav = UI.Panel {
        width = "100%",
        height = 62,
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 10,
        gap = 8,
        backgroundColor = C.barBg,
        borderTopWidth = 1,
        borderTopColor = C.border,
        children = {
            MakeNavBtn("stall", "核农果摊"),
            MakeNavBtn("bench", "开果案台"),
            MakeNavBtn("vault", "百宝阁(0)"),
        },
    }

    local root = UI.Panel {
        id = "walnutGameRoot",
        width = "100%",
        height = "100%",
        backgroundColor = C.bg,
        borderRadius = 0,
        pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                edges = "all",
                flexDirection = "column",
                children = {
                    topBar,
                    contentHost,
                    bottomNav,
                },
            },
        },
    }

    UIBuilder.Refresh()
    return root
end

return UIBuilder
