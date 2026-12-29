-- ============================================================================
-- scripts/Walnut/UIBuilder.lua
-- 手机竖屏主界面构建与交互协调器
-- 三大主界面：【核农果摊】选树相面 · 【开果案台】4步沉浸剥皮验果阴干 · 【百宝阁】仓库与六面精配工坊
-- ============================================================================

local UI = require("urhox-libs/UI")
local Data = require("Walnut.Data")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")
local StageWidget = require("Walnut.StageWidget")
local Modals = require("Walnut.Modals")

local UIBuilder = {}

-- 中式紫檀文玩配色系统
local C = {
    bg = { 21, 15, 12, 255 },
    barBg = { 30, 21, 16, 255 },
    card = { 38, 28, 21, 255 },
    cardAlt = { 48, 35, 26, 255 },
    cardSel = { 62, 46, 28, 255 },
    border = { 166, 130, 72, 95 },
    borderGold = { 232, 188, 96, 220 },
    gold = { 244, 202, 106, 255 },
    ivory = { 248, 240, 224, 255 },
    sub = { 194, 176, 148, 255 },
    muted = { 142, 126, 104, 255 },
    green = { 118, 218, 128, 255 },
    red = { 240, 98, 82, 255 },
    warn = { 246, 186, 84, 255 },
    mythic = { 226, 146, 255, 255 },
    btnActive = { 184, 128, 44, 255 },
    btnDark = { 54, 40, 30, 255 },
}

---@type Panel|nil
local contentHost_ = nil
---@type Label|nil
local moneyLabel_ = nil
---@type Label|nil
local netLabel_ = nil
---@type Button|nil
local muteBtn_ = nil
---@type table<string, Button>
local navButtons_ = {}

-- 用于切皮/刷果时平滑更新进度条而无需整屏重建
---@type ProgressBar|nil
local activeProgressBar_ = nil
---@type Label|nil
local activeProgressLabel_ = nil
---@type WalnutStageWidget|nil
local activeStage_ = nil

local function TagColor(tagKind)
    if tagKind == "mythic" then return C.mythic end
    if tagKind == "gold" then return C.gold end
    if tagKind == "success" then return C.green end
    if tagKind == "warning" then return C.warn end
    if tagKind == "error" then return C.red end
    return C.sub
end

local function MakeTagChip(text, kind)
    local col = TagColor(kind)
    return UI.Panel {
        paddingHorizontal = 7,
        paddingVertical = 2,
        borderRadius = 4,
        backgroundColor = { math.floor(col[1] * 0.22), math.floor(col[2] * 0.22), math.floor(col[3] * 0.22), 230 },
        borderWidth = 1,
        borderColor = { col[1], col[2], col[3], 150 },
        children = {
            UI.Label {
                text = text,
                fontSize = 10.5,
                fontColor = col,
            },
        },
    }
end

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

-- ============================================================================
-- 1. 顶部账房栏 & 底部导航栏刷新
-- ============================================================================

local function UpdateTopAndNav()
    local s = GameState.state
    if moneyLabel_ then
        moneyLabel_:SetText("¥" .. tostring(s.money))
    end
    if netLabel_ then
        local net = s.totalEarned - s.totalSpent
        local sign = net >= 0 and "+" or ""
        netLabel_:SetText(string.format("净盈亏 %s¥%d", sign, net))
        netLabel_:SetFontColor(net >= 0 and C.green or C.red)
    end
    if muteBtn_ then
        muteBtn_:SetText(Audio.IsMuted() and "静音" or "音效")
    end

    local tabMeta = {
        stall = "核农果摊",
        bench = s.opening and "开果案台●" or "开果案台",
        vault = string.format("百宝阁(%d)", #s.vaultSingles + #s.vaultPairs),
    }
    for key, btn in pairs(navButtons_) do
        btn:SetText(tabMeta[key])
        local active = (s.currentTab == key)
        btn:SetStyle({
            backgroundColor = active and C.btnActive or C.btnDark,
            borderColor = active and C.borderGold or C.border,
            borderWidth = active and 1.5 or 1,
        })
    end
end

-- ============================================================================
-- 2. 界面一：【核农果摊】（选品种 → 四维相面挑青皮 → 付钱落刀）
-- ============================================================================

local function BuildStallView()
    local s = GameState.state
    local curVar = Data.VARIETY_MAP[s.selectedVarietyId] or Data.VARIETIES[1]
    local focusW = (s.stallFocusId and GameState.FindStallWalnut(s.stallFocusId)) or s.stallBasket[1]
    if focusW then s.stallFocusId = focusW.id end

    -- 2.1 横向滚动的 6 大品种选树条
    local varChips = {}
    for _, v in ipairs(Data.VARIETIES) do
        local isSel = (v.id == s.selectedVarietyId)
        table.insert(varChips, UI.Button {
            text = string.format("%s ¥%d", v.shortName, v.price),
            height = 34,
            fontSize = 12,
            paddingHorizontal = 10,
            borderRadius = 8,
            backgroundColor = isSel and C.btnActive or C.cardAlt,
            borderWidth = 1,
            borderColor = isSel and C.borderGold or C.border,
            textColor = isSel and C.ivory or C.sub,
            onClick = function()
                if v.id ~= s.selectedVarietyId then
                    Audio.Play("walnut_tap", 0.75)
                    GameState.RefreshBasket(v.id, true)
                    UIBuilder.Refresh()
                end
            end,
        })
    end

    local varietyStrip = UI.ScrollView {
        width = "100%",
        height = 42,
        scrollX = true,
        scrollY = false,
        showScrollbar = false,
        children = {
            UI.Row {
                gap = 6,
                paddingHorizontal = 2,
                alignItems = "center",
                children = varChips,
            },
        },
    }

    -- 2.2 当前品种行家简介条
    local varietyBanner = UI.Panel {
        width = "100%",
        paddingHorizontal = 10,
        paddingVertical = 7,
        backgroundColor = C.card,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = C.border,
        gap = 2,
        children = {
            UI.Row {
                width = "100%",
                justifyContent = "space-between",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = string.format("%s · %s (%s)", curVar.name, curVar.origin, curVar.tier),
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = C.gold,
                    },
                    UI.Label {
                        text = string.format("青皮 ¥%d/颗", curVar.price),
                        fontSize = 12,
                        fontWeight = "bold",
                        fontColor = C.green,
                    },
                },
            },
            UI.Label {
                text = curVar.feature .. " ｜ " .. curVar.riskTip,
                fontSize = 11,
                fontColor = C.sub,
                whiteSpace = "normal",
                lineHeight = 1.35,
            },
        },
    }

    -- 2.3 相面案台画布
    local stallStage = StageWidget.Stage {
        mode = "stall",
        width = "100%",
        height = 176,
    }

    -- 2.4 四大真实行家相面按钮
    local inspected = focusW and focusW.clues.inspected or {}
    local function MakeInspectBtn(toolKey, label)
        local done = inspected[toolKey] == true
        return UI.Button {
            text = done and ("✓" .. label) or label,
            flexGrow = 1,
            flexBasis = 0,
            height = 32,
            fontSize = 11.5,
            borderRadius = 6,
            paddingHorizontal = 4,
            backgroundColor = done and { 48, 72, 46, 255 } or C.cardAlt,
            borderWidth = 1,
            borderColor = done and C.green or C.border,
            textColor = done and C.green or C.ivory,
            onClick = function()
                local fw = GameState.InspectFocusedStall(toolKey)
                if fw then
                    if toolKey == "weight" then
                        stallStage:TriggerShake()
                        Audio.Play("walnut_knock_mid", 0.65)
                    elseif toolKey == "caliper" then
                        Audio.Play("walnut_caliper", 0.75)
                    else
                        Audio.Play("walnut_tap", 0.75)
                    end
                    UIBuilder.Refresh()
                end
            end,
        }
    end

    local inspectBar = UI.Row {
        width = "100%",
        gap = 6,
        children = {
            MakeInspectBtn("color", "观皮色"),
            MakeInspectBtn("caliper", "量皮厚"),
            MakeInspectBtn("shape", "看蒂棱"),
            MakeInspectBtn("weight", "掂重听"),
        },
    }

    -- 2.5 相面结果报告卡
    local focusIdx = 1
    for i, bw in ipairs(s.stallBasket) do
        if focusW and bw.id == focusW.id then focusIdx = i break end
    end
    local focusPicked = focusW and IsPickedInStall(focusW.id) or false

    local clueLines = {}
    if focusW then
        local cl = focusW.clues
        local c1 = cl.inspected.color and ("皮色：" .. cl.skinColorTag) or "皮色：未查（点【观皮色】防阴皮）"
        local c2 = cl.inspected.caliper
            and string.format("外径：%.1f×高%.1fmm · %s", cl.outerDia, cl.outerHeight, cl.skinFeel)
            or "尺寸皮厚：未查（点【量皮厚】防厚皮小核）"
        local c3 = cl.inspected.shape and ("形态：" .. cl.shapeTag) or "蒂部轮廓：未查（点【看蒂棱】找矮桩/三棱）"
        local c4 = cl.inspected.weight
            and string.format("手感：%.1fg %s · %s", cl.weightGrams, cl.weightTag, cl.shakeSound)
            or "分量听声：未查（点【掂重听】排糠籽空壳）"

        local colColor = (cl.inspected.color and cl.skinColorRisk >= 2) and C.red
            or ((cl.inspected.color and cl.skinColorRisk == 1) and C.warn or C.ivory)
        local calColor = (cl.inspected.caliper and cl.skinFeelLevel == 3) and C.warn
            or ((cl.inspected.caliper and cl.skinFeelLevel == 1) and C.green or C.ivory)
        local shpColor = (cl.inspected.shape and (cl.bulgeHint == 2 or cl.bulgeHint == 3 or cl.bulgeHint == 4)) and C.gold
            or ((cl.inspected.shape and cl.bulgeHint == 5) and C.red or C.ivory)
        local wgtColor = (cl.inspected.weight and cl.shakeSound ~= "实心无响" and cl.shakeSound ~= "实心瓷实、毫无晃感") and C.red
            or C.ivory

        clueLines = {
            UI.Row {
                width = "100%",
                justifyContent = "space-between",
                alignItems = "center",
                marginBottom = 2,
                children = {
                    UI.Label {
                        text = string.format("正在相面：#%d号青皮", focusIdx),
                        fontSize = 12,
                        fontWeight = "bold",
                        fontColor = C.gold,
                    },
                    UI.Row {
                        gap = 6,
                        children = {
                            UI.Button {
                                text = "全相面",
                                variant = "secondary",
                                height = 24,
                                fontSize = 10.5,
                                paddingHorizontal = 8,
                                onClick = function()
                                    focusW.clues.inspected.color = true
                                    focusW.clues.inspected.caliper = true
                                    focusW.clues.inspected.shape = true
                                    focusW.clues.inspected.weight = true
                                    Audio.Play("walnut_caliper", 0.75)
                                    UIBuilder.Refresh()
                                end,
                            },
                            UI.Button {
                                text = focusPicked and "✓已选(取消)" or "+选入落刀",
                                variant = focusPicked and "secondary" or "primary",
                                height = 24,
                                fontSize = 10.5,
                                paddingHorizontal = 8,
                                onClick = function()
                                    Audio.Play("walnut_tap", 0.8)
                                    GameState.TogglePickStallWalnut(focusW.id)
                                    UIBuilder.Refresh()
                                end,
                            },
                        },
                    },
                },
            },
            UI.Label { text = c1, fontSize = 11.5, fontColor = cl.inspected.color and colColor or C.muted, whiteSpace = "normal" },
            UI.Label { text = c2, fontSize = 11.5, fontColor = cl.inspected.caliper and calColor or C.muted, whiteSpace = "normal" },
            UI.Label { text = c3, fontSize = 11.5, fontColor = cl.inspected.shape and shpColor or C.muted, whiteSpace = "normal" },
            UI.Label { text = c4, fontSize = 11.5, fontColor = cl.inspected.weight and wgtColor or C.muted, whiteSpace = "normal" },
        }
    end

    local cluePanel = UI.Panel {
        width = "100%",
        padding = 9,
        gap = 3,
        backgroundColor = C.card,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = C.border,
        children = clueLines,
    }

    -- 2.6 一筐 6 颗青皮（3 列 × 2 行）
    local gridCards = {}
    for idx, w in ipairs(s.stallBasket) do
        local isPicked = IsPickedInStall(w.id)
        local isFocus = (s.stallFocusId == w.id)
        local statusTxt = isPicked and "✓已选" or (isFocus and "相面中" or ("#" .. tostring(idx) .. "号"))
        local subTxt = w.clues.inspected.caliper and string.format("外%.1fmm", w.clues.outerDia)
            or (w.clues.inspected.color and (w.clues.skinColorRisk >= 2 and "有暗斑!" or "鲜青") or "点击相面")

        table.insert(gridCards, UI.Panel {
            width = "100%",
            padding = 6,
            gap = 2,
            alignItems = "center",
            borderRadius = 8,
            backgroundColor = isPicked and C.cardSel or (isFocus and C.cardAlt or C.card),
            borderWidth = isPicked and 2 or 1,
            borderColor = isPicked and C.borderGold or (isFocus and C.gold or C.border),
            onClick = function()
                Audio.Play("walnut_tap", 0.7)
                if s.stallFocusId == w.id then
                    -- 再点已聚焦果：勾选/取消勾选（凑对或单买）
                    GameState.TogglePickStallWalnut(w.id)
                else
                    s.stallFocusId = w.id
                    -- 如果还没选任何果，首次点击顺带设为聚焦并方便直接勾选
                    if #s.stallPickedIds == 0 then
                        GameState.TogglePickStallWalnut(w.id)
                    end
                end
                UIBuilder.Refresh()
            end,
            children = {
                StageWidget.Thumb { walnut = w, isGreen = true, selected = isPicked, width = 54, height = 54 },
                UI.Label {
                    text = statusTxt,
                    fontSize = 11.5,
                    fontWeight = isPicked and "bold" or "normal",
                    fontColor = isPicked and C.gold or (isFocus and C.ivory or C.sub),
                },
                UI.Label {
                    text = subTxt,
                    fontSize = 10,
                    fontColor = (w.clues.inspected.color and w.clues.skinColorRisk >= 2) and C.red or C.muted,
                },
            },
        })
    end

    local basketGrid = UI.SimpleGrid {
        width = "100%",
        columns = 3,
        gap = 8,
        children = gridCards,
    }

    -- 2.7 底部操作条（选1颗单补 / 选2颗赌配对）
    local pickCount = #s.stallPickedIds
    local cost = pickCount * curVar.price
    local buyText = "请点击上方青皮挑选"
    if pickCount == 1 then
        buyText = string.format("付钱落刀 · 单颗补配 (¥%d)", cost)
    elseif pickCount == 2 then
        buyText = string.format("付钱落刀 · 按对赌青皮 (¥%d)", cost)
    end

    local actionBar = UI.Row {
        width = "100%",
        gap = 8,
        paddingTop = 6,
        children = {
            UI.Button {
                text = "换一筐 ¥10",
                variant = "secondary",
                width = 96,
                height = 42,
                fontSize = 12,
                onClick = function()
                    local ok, msg = GameState.RefreshBasket(s.selectedVarietyId, false)
                    Audio.Play("walnut_tap", 0.8)
                    if ok then
                        UI.Toast.InfoGlobal(msg, 1.8)
                        UIBuilder.Refresh()
                    else
                        UI.Toast.WarningGlobal(msg, 2.2)
                    end
                end,
            },
            UI.Button {
                text = buyText,
                variant = "primary",
                flexGrow = 1,
                flexBasis = 0,
                height = 42,
                fontSize = 13,
                disabled = (pickCount == 0),
                onClick = function()
                    local ok, msg = GameState.BuyAndStartOpening()
                    if ok then
                        Audio.Play("walnut_coin", 0.85)
                        UI.Toast.SuccessGlobal(msg, 2.0)
                        UIBuilder.Refresh()
                    else
                        UI.Toast.WarningGlobal(msg, 2.5)
                    end
                end,
            },
        },
    }

    return UI.Panel {
        width = "100%",
        height = "100%",
        gap = 6,
        children = {
            varietyStrip,
            UI.ScrollView {
                width = "100%",
                flexGrow = 1,
                flexBasis = 0,
                scrollY = true,
                children = {
                    UI.Panel {
                        width = "100%",
                        gap = 7,
                        paddingBottom = 6,
                        children = {
                            varietyBanner,
                            stallStage,
                            inspectBar,
                            cluePanel,
                            UI.Label {
                                text = "同树青皮果篮（轻点相面 · 再点勾选，选1颗单补或2颗赌配对）",
                                fontSize = 11,
                                fontColor = C.gold,
                                whiteSpace = "normal",
                            },
                            basketGrid,
                        },
                    },
                },
            },
            actionBar,
        },
    }
end

-- ============================================================================
-- 3. 界面二：【开果案台】（控刀切皮 → 硬毛刷净 → 湿尺验果 → 七日阴干 → 终评结算）
-- ============================================================================

--- 构建单颗核桃终评简卡（用于结算页展示单颗缩尺、词条、单颗操作）
local function BuildSummaryWalnutCard(w, idx, cracked, alreadySettled, allowIndividualAction)
    local tags = Data.GetFeatureTags(w)
    local tagChips = {}
    for _, tg in ipairs(tags) do
        table.insert(tagChips, MakeTagChip(tg.text, tg.color))
    end

    local cardChildren = {
        UI.Row {
            width = "100%",
            justifyContent = "space-between",
            alignItems = "center",
            children = {
                UI.Label {
                    text = string.format("#%d %s · %s", idx, w.varietyName, w.verdictTag),
                    fontSize = 13.5,
                    fontWeight = "bold",
                    fontColor = Data.HasFatalDefect(w) and C.red or (w.estimatedValue >= w.buyPrice * 2 and C.gold or C.ivory),
                },
                UI.Label {
                    text = string.format("单估 ¥%d", w.estimatedValue),
                    fontSize = 14,
                    fontWeight = "bold",
                    fontColor = C.gold,
                },
            },
        },
        UI.Label {
            text = string.format("干尺：边%.1f · 肚%.1f · 高%.1fmm ｜ 重%.1fg（湿边%.1f缩-%.1fmm）",
                w.dryEdge, w.dryBelly, w.dryHeight, w.dryWeight, w.wetEdge, w.wetEdge - w.dryEdge),
            fontSize = 11.5,
            fontColor = C.sub,
            whiteSpace = "normal",
        },
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            flexWrap = "wrap",
            gap = 5,
            children = tagChips,
        },
    }

    if cracked then
        table.insert(cardChildren, UI.Label {
            text = "⚠ 阴干途中因骨质未熟透发生“阴干暴裂”，直接开垮！",
            fontSize = 11.5,
            fontWeight = "bold",
            fontColor = C.red,
            whiteSpace = "normal",
        })
    end

    -- 简明估价构成 + 详鉴按钮
    local rowBtns = {
        UI.Button {
            text = "详鉴 / 十年盘玩模拟",
            variant = "secondary",
            flexGrow = 1,
            flexBasis = 0,
            height = 30,
            fontSize = 11,
            onClick = function() Modals.OpenWalnutDetail(w) end,
        },
    }
    if allowIndividualAction and not alreadySettled then
        table.insert(rowBtns, UI.Button {
            text = string.format("单卖 ¥%d", w.estimatedValue),
            variant = "secondary",
            width = 86,
            height = 30,
            fontSize = 11,
            onClick = function()
                local msg, closed = GameState.SettleSessionOne(idx, "sell")
                Audio.Play("walnut_coin", 0.9)
                UI.Toast.SuccessGlobal(msg, 2.0)
                if closed then GameState.state.currentTab = "stall" end
                UIBuilder.Refresh()
            end,
        })
        table.insert(rowBtns, UI.Button {
            text = "入库找媳妇",
            variant = "primary",
            width = 88,
            height = 30,
            fontSize = 11,
            onClick = function()
                local msg, closed = GameState.SettleSessionOne(idx, "store")
                Audio.Play("walnut_tap", 0.85)
                UI.Toast.InfoGlobal(msg, 2.0)
                if closed then GameState.state.currentTab = "vault" end
                UIBuilder.Refresh()
            end,
        })
    elseif alreadySettled then
        table.insert(rowBtns, UI.Label { text = "已处理", fontSize = 11.5, fontColor = C.muted })
    end

    table.insert(cardChildren, UI.Row { width = "100%", gap = 6, alignItems = "center", children = rowBtns })

    return UI.Panel {
        width = "100%",
        padding = 10,
        gap = 5,
        backgroundColor = C.card,
        borderRadius = 9,
        borderWidth = 1,
        borderColor = Data.HasFatalDefect(w) and { 188, 72, 62, 130 } or C.border,
        children = cardChildren,
    }
end

local function BuildBenchView()
    local op = GameState.state.opening
    activeProgressBar_ = nil
    activeProgressLabel_ = nil
    activeStage_ = nil

    if not op then
        return UI.Panel {
            width = "100%",
            height = "100%",
            justifyContent = "center",
            alignItems = "center",
            gap = 12,
            padding = 24,
            children = {
                UI.Label { text = "开果案台已清理干净", fontSize = 17, fontWeight = "bold", fontColor = C.gold },
                UI.Label {
                    text = "请先前往【核农果摊】选好品种，用四大行家相面手法挑 1 颗或 2 颗青皮，付钱落刀！",
                    fontSize = 13,
                    fontColor = C.sub,
                    textAlign = "center",
                    whiteSpace = "normal",
                },
                UI.Button {
                    text = "去核农果摊挑青皮",
                    variant = "primary",
                    width = 200,
                    height = 42,
                    onClick = function()
                        Audio.Play("walnut_tap", 0.75)
                        GameState.state.currentTab = "stall"
                        UIBuilder.Refresh()
                    end,
                },
            },
        }
    end

    -- 顶部 4 步工艺进度条
    local stepIdx = 1
    if op.step == "brushing" then stepIdx = 2
    elseif op.step == "measured" then stepIdx = 3
    elseif op.step == "drying" or op.step == "summary" then stepIdx = 4 end

    local stepLabels = { "①控刀剥皮", "②毛刷净果", "③卡尺验湿", "④七日阴干" }
    local stepNodes = {}
    for i, lb in ipairs(stepLabels) do
        local isNow = (i == stepIdx)
        local isDone = (i < stepIdx) or (op.step == "summary")
        table.insert(stepNodes, UI.Panel {
            flexGrow = 1,
            flexBasis = 0,
            paddingVertical = 4,
            borderRadius = 5,
            alignItems = "center",
            backgroundColor = isNow and C.btnActive or (isDone and { 42, 64, 42, 230 } or C.card),
            borderWidth = 1,
            borderColor = isNow and C.borderGold or (isDone and C.green or C.border),
            children = {
                UI.Label {
                    text = lb,
                    fontSize = 10.5,
                    fontWeight = isNow and "bold" or "normal",
                    fontColor = isNow and C.ivory or (isDone and C.green or C.muted),
                },
            },
        })
    end

    local stageHeight = (op.step == "carving" or op.step == "brushing") and 268 or 232
    local benchStage = StageWidget.Stage {
        mode = "bench",
        width = "100%",
        height = stageHeight,
        onProgressChange = function(kind, payload)
            if kind == "cut_step" then
                if activeProgressBar_ then activeProgressBar_:SetValue(payload) end
                if activeProgressLabel_ then
                    activeProgressLabel_:SetText(string.format("剥青皮进度：%d%%", math.floor(payload * 100)))
                end
            elseif kind == "brush_step" then
                if activeProgressBar_ then activeProgressBar_:SetValue(payload) end
                if activeProgressLabel_ then
                    activeProgressLabel_:SetText(string.format("刷洗净果进度：%d%%", math.floor(payload * 100)))
                end
            elseif kind == "knife_scar" then
                UI.Toast.ErrorGlobal("哎呀！下刀过猛划伤核桃壳，留下永久刀伤！", 2.8)
            elseif kind == "carved" then
                UI.Toast.InfoGlobal("青皮剥离！用硬毛刷刷掉绿色果肉残渣吧！", 2.0)
                UIBuilder.Refresh()
            elseif kind == "brushed" then
                local aw = GameState.GetActiveWalnut()
                if aw and aw.ribs >= 3 then
                    UI.Toast.SuccessGlobal("大涨！！惊现" .. Data.RIB_INFO[aw.ribs].name .. "！！", 3.5)
                elseif aw and Data.HasFatalDefect(aw) then
                    UI.Toast.ErrorGlobal("糟了！刷出致命硬伤，这颗怕是要开垮…", 2.8)
                end
                UIBuilder.Refresh()
            elseif kind == "dried" then
                if payload == true then
                    UI.Toast.ErrorGlobal("啪嚓！阴干失水途中发生开裂！", 3.0)
                else
                    UI.Toast.SuccessGlobal("七日阴干定型完毕！查看最终干尺与估价！", 2.5)
                end
                UIBuilder.Refresh()
            end
        end,
    }
    activeStage_ = benchStage

    local aw = GameState.GetActiveWalnut()
    local panelChildren = {}

    if op.step == "carving" and aw then
        activeProgressLabel_ = UI.Label {
            text = string.format("剥青皮进度：%d%%（稳健划动青皮，切忌太快冲进右侧红区伤壳！）", math.floor(op.cutProgress * 100)),
            fontSize = 12,
            fontColor = C.gold,
            whiteSpace = "normal",
        }
        activeProgressBar_ = UI.ProgressBar {
            width = "100%",
            height = 14,
            value = op.cutProgress,
            max = 1.0,
            variant = "success",
            borderRadius = 7,
        }
        panelChildren = {
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 8,
                backgroundColor = C.card,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = C.border,
                children = {
                    activeProgressLabel_,
                    activeProgressBar_,
                    UI.Label {
                        text = string.format("行家技巧：实测这颗青皮厚度约 %.1fmm。真剥皮讲究顺着缝合线落刀，用力过猛直接把主棱削白，价值瞬间跌去七成！",
                            aw.skinThickness),
                        fontSize = 11.5,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                        lineHeight = 1.4,
                    },
                    UI.Button {
                        text = "稳健下一刀（快捷剥皮·零伤壳）",
                        variant = "primary",
                        width = "100%",
                        height = 42,
                        onClick = function() benchStage:PerformSafeCutStep() end,
                    },
                },
            },
        }
        -- 本次赌果战况卡（尤其当开第 2 颗时，制造赌配对的极致心跳！）
        local dossierLines = {
            UI.Label {
                text = string.format("本次赌果档案 · %s ｜ 已付成本 ¥%d", aw.varietyName, op.totalCost),
                fontSize = 12,
                fontWeight = "bold",
                fontColor = C.gold,
            },
        }
        if op.currentIndex == 2 and op.walnuts[1] then
            local w1 = op.walnuts[1]
            table.insert(dossierLines, UI.Label {
                text = string.format("🔥 第 1 颗已剥出：湿边 %.1fmm · %s · %s（初估 ¥%d）",
                    w1.wetEdge, w1.pileType, Data.RIB_INFO[w1.ribs].name, w1.estimatedValue),
                fontSize = 11.5,
                fontColor = C.green,
                whiteSpace = "normal",
            })
            table.insert(dossierLines, UI.Label {
                text = string.format("🎯 配对目标：第 2 颗只要无硬伤且湿边落在 %.1f~%.1fmm 之间，就有望凑成【六面精配】身价翻 3 倍！",
                    w1.wetEdge - 0.5, w1.wetEdge + 0.5),
                fontSize = 11.5,
                fontColor = C.ivory,
                whiteSpace = "normal",
                lineHeight = 1.4,
            })
        else
            table.insert(dossierLines, UI.Label {
                text = (#op.walnuts == 2)
                    and "本轮按对挑了 2 颗同树青皮：先剥第 1 颗定底气，再剥第 2 颗博双胞胎精配！"
                    or "本轮为单颗补配模式：剥完阴干后可进【百宝阁】和已有孤品凑对！",
                fontSize = 11.5,
                fontColor = C.sub,
                whiteSpace = "normal",
            })
        end
        table.insert(panelChildren, UI.Panel {
            width = "100%",
            padding = 10,
            gap = 4,
            backgroundColor = C.cardAlt,
            borderRadius = 9,
            borderWidth = 1,
            borderColor = C.border,
            children = dossierLines,
        })

    elseif op.step == "brushing" and aw then
        activeProgressLabel_ = UI.Label {
            text = string.format("刷洗净果进度：%d%%（手指在核桃上来回擦拭，把绿渣刷净！）", math.floor(op.brushProgress * 100)),
            fontSize = 12,
            fontColor = C.gold,
            whiteSpace = "normal",
        }
        activeProgressBar_ = UI.ProgressBar {
            width = "100%",
            height = 14,
            value = op.brushProgress,
            max = 1.0,
            variant = "warning",
            borderRadius = 7,
        }
        panelChildren = {
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 8,
                backgroundColor = C.card,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = C.border,
                children = {
                    activeProgressLabel_,
                    activeProgressBar_,
                    UI.Label {
                        text = "行家技巧：剥完青皮后纹路里满是粘稠果肉残渣，必须立刻趁湿刷净，否则青汁干涸渗进壳面极易发黑变花皮！",
                        fontSize = 11.5,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                        lineHeight = 1.4,
                    },
                    UI.Button {
                        text = "硬毛刷快刷清理",
                        variant = "primary",
                        width = "100%",
                        height = 42,
                        onClick = function() benchStage:PerformQuickBrushStep() end,
                    },
                },
            },
        }

    elseif op.step == "measured" and aw then
        local tags = Data.GetFeatureTags(aw)
        local chips = {}
        for _, tg in ipairs(tags) do table.insert(chips, MakeTagChip(tg.text, tg.color)) end
        local qInfo = Data.QUALITY_LEVELS[aw.quality]
        local ribInfo = Data.RIB_INFO[aw.ribs]
        local nextBtnText = (op.currentIndex < #op.walnuts)
            and "剥开第 2 颗青皮（赌能不能配成对！）"
            or "密封入袋 · 七日阴干（迎战缩尺与开裂！）"

        panelChildren = {
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 6,
                backgroundColor = C.card,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = C.borderGold,
                children = {
                    UI.Row {
                        width = "100%",
                        justifyContent = "space-between",
                        alignItems = "center",
                        children = {
                            UI.Label {
                                text = string.format("%s · %s", aw.varietyName, ribInfo.name),
                                fontSize = 15,
                                fontWeight = "bold",
                                fontColor = aw.ribs >= 3 and C.mythic or C.gold,
                            },
                            UI.Label {
                                text = string.format("湿果初估 ¥%d", aw.estimatedValue),
                                fontSize = 14,
                                fontWeight = "bold",
                                fontColor = C.green,
                            },
                        },
                    },
                    UI.Label {
                        text = string.format("湿果卡尺：边 %.1f · 肚 %.1f · 高 %.1f mm ｜ 湿重 %.1f g",
                            aw.wetEdge, aw.wetBelly, aw.wetHeight, aw.wetWeight),
                        fontSize = 12.5,
                        fontWeight = "bold",
                        fontColor = C.ivory,
                    },
                    UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 5, children = chips },
                    UI.Label {
                        text = string.format("骨质：%s — %s", qInfo.name, qInfo.desc),
                        fontSize = 11.5,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                    },
                    UI.Label {
                        text = "⚠ 提醒：当前为湿果尺寸！阴干七日后会正常缩尺 3%~5%（约1~2mm），夹生果甚至可能暴裂，干透才算真正落袋为安！",
                        fontSize = 11,
                        fontColor = C.warn,
                        whiteSpace = "normal",
                    },
                    UI.Row {
                        width = "100%",
                        gap = 8,
                        children = {
                            UI.Button {
                                text = "轻敲听音",
                                variant = "secondary",
                                width = 96,
                                height = 40,
                                fontSize = 12,
                                onClick = function() benchStage:TriggerKnock(aw.quality) end,
                            },
                            UI.Button {
                                text = nextBtnText,
                                variant = "primary",
                                flexGrow = 1,
                                flexBasis = 0,
                                height = 40,
                                fontSize = 12.5,
                                onClick = function()
                                    Audio.Play("walnut_tap", 0.8)
                                    GameState.AdvanceAfterMeasure()
                                    UIBuilder.Refresh()
                                end,
                            },
                        },
                    },
                },
            },
        }

    elseif op.step == "drying" then
        panelChildren = {
            UI.Panel {
                width = "100%",
                padding = 14,
                gap = 8,
                backgroundColor = C.card,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = C.borderGold,
                alignItems = "center",
                children = {
                    UI.Label { text = "正在阴凉密封袋缓慢阴干（防风防晒）…", fontSize = 14, fontWeight = "bold", fontColor = C.gold },
                    UI.Label {
                        text = "行家规矩：刚开的白茬核桃含水率高，严禁吹风暴晒，必须阴干一周让水分均匀散出。此时最心跳的两件事：一是掉不掉出关键大尺寸门槛（如 45mm），二是会不会咔嚓开裂！",
                        fontSize = 12,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                        lineHeight = 1.45,
                    },
                },
            },
        }

    elseif op.step == "summary" then
        local pe = op.pairEval
        -- 1) 若买了 2 颗：重磅配对精算卡！
        if #op.walnuts == 2 and pe then
            local profit = (pe.canPair and pe.pairValue or pe.singleSum) - op.totalCost
            local pColor = pe.canPair and C.gold or C.warn
            table.insert(panelChildren, UI.Panel {
                width = "100%",
                padding = 12,
                gap = 5,
                backgroundColor = pe.canPair and { 54, 40, 22, 255 } or C.cardAlt,
                borderRadius = 10,
                borderWidth = 1.5,
                borderColor = pColor,
                children = {
                    UI.Row {
                        width = "100%",
                        justifyContent = "space-between",
                        alignItems = "center",
                        children = {
                            UI.Label { text = pe.grade, fontSize = 15, fontWeight = "bold", fontColor = pColor },
                            UI.Label {
                                text = pe.canPair and string.format("配对倍率 ×%.1f！", pe.multiplier) or "拆单处理",
                                fontSize = 13,
                                fontWeight = "bold",
                                fontColor = pe.canPair and C.green or C.red,
                            },
                        },
                    },
                    UI.Label {
                        text = string.format("三围误差：Δ边 %.1f · Δ肚 %.1f · Δ高 %.1f mm ｜ Δ重 %.1f g",
                            pe.dEdge, pe.dBelly, pe.dHeight, pe.dWeight),
                        fontSize = 12,
                        fontColor = C.ivory,
                        whiteSpace = "normal",
                    },
                    UI.Label { text = pe.summary, fontSize = 11.5, fontColor = C.sub, whiteSpace = "normal", lineHeight = 1.4 },
                    UI.Label {
                        text = string.format("本次成本 ¥%d → 终评总值 ¥%d（%s¥%d）",
                            op.totalCost,
                            pe.canPair and pe.pairValue or pe.singleSum,
                            profit >= 0 and "大赚 +" or "亏损 ",
                            profit),
                        fontSize = 13.5,
                        fontWeight = "bold",
                        fontColor = profit >= 0 and C.green or C.red,
                    },
                },
            })
        else
            local singleW = op.walnuts[1]
            local profit = singleW.estimatedValue - op.totalCost
            table.insert(panelChildren, UI.Panel {
                width = "100%",
                padding = 10,
                gap = 4,
                backgroundColor = C.cardAlt,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = profit >= 0 and C.borderGold or C.border,
                children = {
                    UI.Label {
                        text = string.format("单颗开果终评：%s ｜ 成本 ¥%d → 估值 ¥%d (%s¥%d)",
                            singleW.verdictTag, op.totalCost, singleW.estimatedValue, profit >= 0 and "+" or "", profit),
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = profit >= 0 and C.green or C.red,
                        whiteSpace = "normal",
                    },
                },
            })
        end

        -- 2) 每颗的独立明细卡片（如果未成精对，允许一颗卖废品、另一颗留入库找媳妇！）
        local allowSplit = (#op.walnuts == 2) and (not (pe and pe.canPair))
        for i, dw in ipairs(op.walnuts) do
            table.insert(panelChildren, BuildSummaryWalnutCard(dw, i, op.dryCracked[i], op.soldFlags[i], allowSplit))
        end

        -- 3) 整批快捷结算按钮
        if #op.walnuts == 2 and pe and pe.canPair then
            table.insert(panelChildren, UI.Row {
                width = "100%",
                gap = 8,
                children = {
                    UI.Button {
                        text = string.format("成对变现 ¥%d", pe.pairValue),
                        variant = "primary",
                        flexGrow = 1,
                        flexBasis = 0,
                        height = 42,
                        fontSize = 13,
                        onClick = function()
                            local rev = GameState.SellSessionAll()
                            Audio.Play("walnut_coin", 0.95)
                            UI.Toast.SuccessGlobal(string.format("精对高价成交！入账 ¥%d！", rev), 2.5)
                            UIBuilder.Refresh()
                        end,
                    },
                    UI.Button {
                        text = "精对收入百宝阁",
                        variant = "secondary",
                        flexGrow = 1,
                        flexBasis = 0,
                        height = 42,
                        fontSize = 13,
                        onClick = function()
                            local msg = GameState.StoreSessionToVault(true)
                            Audio.Play("walnut_tap", 0.85)
                            UI.Toast.SuccessGlobal(msg, 2.5)
                            UIBuilder.Refresh()
                        end,
                    },
                },
            })
        else
            local remainVal = 0
            for i, dw in ipairs(op.walnuts) do
                if not op.soldFlags[i] then remainVal = remainVal + dw.estimatedValue end
            end
            table.insert(panelChildren, UI.Row {
                width = "100%",
                gap = 8,
                children = {
                    UI.Button {
                        text = string.format("全部卖给核商 ¥%d", remainVal),
                        variant = "secondary",
                        flexGrow = 1,
                        flexBasis = 0,
                        height = 42,
                        fontSize = 12.5,
                        onClick = function()
                            local rev = GameState.SellSessionAll()
                            Audio.Play("walnut_coin", 0.9)
                            UI.Toast.InfoGlobal(string.format("已变现 ¥%d，继续去挑下一对！", rev), 2.2)
                            UIBuilder.Refresh()
                        end,
                    },
                    UI.Button {
                        text = "全部收入百宝阁(配对)",
                        variant = "primary",
                        flexGrow = 1,
                        flexBasis = 0,
                        height = 42,
                        fontSize = 12.5,
                        onClick = function()
                            local msg = GameState.StoreSessionToVault(false)
                            Audio.Play("walnut_tap", 0.85)
                            UI.Toast.SuccessGlobal(msg, 2.4)
                            UIBuilder.Refresh()
                        end,
                    },
                },
            })
        end
    end

    return UI.Panel {
        width = "100%",
        height = "100%",
        gap = 7,
        children = {
            UI.Row { width = "100%", gap = 5, children = stepNodes },
            benchStage,
            UI.ScrollView {
                width = "100%",
                flexGrow = 1,
                flexBasis = 0,
                scrollY = true,
                children = {
                    UI.Panel {
                        width = "100%",
                        gap = 8,
                        paddingBottom = 8,
                        children = panelChildren,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 4. 界面三：【文玩百宝阁】（单果库 + 六面精配工坊 + 精对珍藏）
-- ============================================================================

local function BuildVaultView()
    local s = GameState.state

    -- 顶部藏家履历条
    local statsBar = UI.Panel {
        width = "100%",
        padding = 9,
        backgroundColor = C.card,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = C.border,
        children = {
            UI.Label {
                text = string.format("已开 %d 颗 ｜ 最高单果 ¥%d ｜ 最高精对 ¥%d ｜ 异形奇果 %d",
                    s.totalOpened, s.bestSingleValue, s.bestPairValue, s.mutantCount),
                fontSize = 11.5,
                fontColor = C.gold,
                textAlign = "center",
            },
        },
    }

    -- 子页签：单果仓库 / 精对珍藏
    local subTabs = UI.Row {
        width = "100%",
        gap = 8,
        children = {
            UI.Button {
                text = string.format("单果库·配对工坊 (%d)", #s.vaultSingles),
                flexGrow = 1,
                flexBasis = 0,
                height = 34,
                fontSize = 12,
                backgroundColor = (s.vaultSubTab == "singles") and C.btnActive or C.cardAlt,
                borderWidth = 1,
                borderColor = (s.vaultSubTab == "singles") and C.borderGold or C.border,
                onClick = function()
                    Audio.Play("walnut_tap", 0.7)
                    s.vaultSubTab = "singles"
                    UIBuilder.Refresh()
                end,
            },
            UI.Button {
                text = string.format("精对珍藏 (%d)", #s.vaultPairs),
                flexGrow = 1,
                flexBasis = 0,
                height = 34,
                fontSize = 12,
                backgroundColor = (s.vaultSubTab == "pairs") and C.btnActive or C.cardAlt,
                borderWidth = 1,
                borderColor = (s.vaultSubTab == "pairs") and C.borderGold or C.border,
                onClick = function()
                    Audio.Play("walnut_tap", 0.7)
                    s.vaultSubTab = "pairs"
                    UIBuilder.Refresh()
                end,
            },
        },
    }

    local listNodes = {}

    if s.vaultSubTab == "singles" then
        -- 实时配对工坊面板（当选中 2 颗单果时展开！）
        local pe, wa, wb = GameState.GetVaultPairPreview()
        if pe and wa and wb then
            table.insert(listNodes, UI.Panel {
                width = "100%",
                padding = 10,
                gap = 6,
                backgroundColor = C.cardAlt,
                borderRadius = 10,
                borderWidth = 1.5,
                borderColor = pe.canPair and C.borderGold or C.red,
                children = {
                    StageWidget.Stage {
                        mode = "pair",
                        pairA = wa,
                        pairB = wb,
                        width = "100%",
                        height = 148,
                    },
                    UI.Row {
                        width = "100%",
                        justifyContent = "space-between",
                        alignItems = "center",
                        children = {
                            UI.Label { text = pe.grade, fontSize = 14, fontWeight = "bold", fontColor = pe.canPair and C.gold or C.red },
                            UI.Label {
                                text = pe.canPair and string.format("¥%d → ¥%d (×%.1f)", pe.singleSum, pe.pairValue, pe.multiplier) or "不可配对",
                                fontSize = 12.5,
                                fontWeight = "bold",
                                fontColor = pe.canPair and C.green or C.red,
                            },
                        },
                    },
                    UI.Label {
                        text = string.format("卡尺精测：Δ边%.1fmm(≤0.5优) · Δ肚%.1fmm · Δ高%.1fmm · Δ重%.1fg",
                            pe.dEdge, pe.dBelly, pe.dHeight, pe.dWeight),
                        fontSize = 11,
                        fontColor = C.ivory,
                        whiteSpace = "normal",
                    },
                    UI.Label { text = pe.summary, fontSize = 11, fontColor = C.sub, whiteSpace = "normal" },
                    UI.Row {
                        width = "100%",
                        gap = 8,
                        children = {
                            UI.Button {
                                text = "取消选择",
                                variant = "secondary",
                                width = 88,
                                height = 36,
                                fontSize = 12,
                                onClick = function()
                                    s.vaultSelectedIds = {}
                                    UIBuilder.Refresh()
                                end,
                            },
                            UI.Button {
                                text = pe.canPair and string.format("结成精对（估值 ¥%d！）", pe.pairValue) or "无法配对",
                                variant = "primary",
                                flexGrow = 1,
                                flexBasis = 0,
                                height = 36,
                                fontSize = 12.5,
                                disabled = not pe.canPair,
                                onClick = function()
                                    local ok, msg = GameState.ConfirmVaultPair()
                                    if ok then
                                        Audio.Play("walnut_jackpot", 0.95)
                                        UI.Toast.SuccessGlobal(msg, 3.2)
                                    else
                                        UI.Toast.WarningGlobal(msg, 2.5)
                                    end
                                    UIBuilder.Refresh()
                                end,
                            },
                        },
                    },
                },
            })
        else
            table.insert(listNodes, UI.Label {
                text = "💡 玩法核心：在下方勾选 2 颗同品种、三围误差≤0.5mm 的单果，即可结成【六面精配】，身价直接翻 2~3.5 倍！",
                fontSize = 11.5,
                fontColor = C.sub,
                whiteSpace = "normal",
                lineHeight = 1.4,
            })
        end

        if #s.vaultSingles == 0 then
            table.insert(listNodes, UI.Panel {
                width = "100%",
                padding = 24,
                alignItems = "center",
                children = {
                    UI.Label { text = "单果库空空如也，去【核农果摊】开出好果存进来吧！", fontSize = 12.5, fontColor = C.muted, whiteSpace = "normal" },
                },
            })
        else
            for _, w in ipairs(s.vaultSingles) do
                local isSel = IsSelectedInVault(w.id)
                local tags = Data.GetFeatureTags(w)
                local chips = {}
                for idx = 1, math.min(4, #tags) do
                    table.insert(chips, MakeTagChip(tags[idx].text, tags[idx].color))
                end
                table.insert(listNodes, UI.Panel {
                    width = "100%",
                    padding = 9,
                    gap = 6,
                    backgroundColor = isSel and C.cardSel or C.card,
                    borderRadius = 9,
                    borderWidth = isSel and 1.8 or 1,
                    borderColor = isSel and C.borderGold or C.border,
                    children = {
                        UI.Row {
                            width = "100%",
                            gap = 10,
                            alignItems = "center",
                            children = {
                                StageWidget.Thumb { walnut = w, isGreen = false, viewMode = w.ribs >= 3 and "bottom" or "front", width = 56, height = 56 },
                                UI.Panel {
                                    flexGrow = 1,
                                    flexShrink = 1,
                                    flexBasis = 0,
                                    gap = 3,
                                    children = {
                                        UI.Row {
                                            width = "100%",
                                            justifyContent = "space-between",
                                            children = {
                                                UI.Label { text = w.varietyName, fontSize = 13, fontWeight = "bold", fontColor = C.ivory },
                                                UI.Label { text = "¥" .. tostring(w.estimatedValue), fontSize = 13.5, fontWeight = "bold", fontColor = C.gold },
                                            },
                                        },
                                        UI.Label {
                                            text = string.format("边%.1f · 肚%.1f · 高%.1fmm ｜ %.1fg",
                                                w.dryEdge, w.dryBelly, w.dryHeight, w.dryWeight),
                                            fontSize = 11,
                                            fontColor = C.sub,
                                        },
                                        UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 4, children = chips },
                                    },
                                },
                            },
                        },
                        UI.Row {
                            width = "100%",
                            gap = 6,
                            children = {
                                UI.Button {
                                    text = isSel and "✓已选入配对" or "选入配对",
                                    variant = isSel and "primary" or "secondary",
                                    flexGrow = 1,
                                    flexBasis = 0,
                                    height = 30,
                                    fontSize = 11.5,
                                    onClick = function()
                                        Audio.Play("walnut_tap", 0.75)
                                        GameState.ToggleVaultSelect(w.id)
                                        UIBuilder.Refresh()
                                    end,
                                },
                                UI.Button {
                                    text = "盘玩详鉴",
                                    variant = "secondary",
                                    width = 76,
                                    height = 30,
                                    fontSize = 11.5,
                                    onClick = function() Modals.OpenWalnutDetail(w) end,
                                },
                                UI.Button {
                                    text = "单卖",
                                    variant = "secondary",
                                    width = 58,
                                    height = 30,
                                    fontSize = 11.5,
                                    onClick = function()
                                        local rev = GameState.SellVaultSingle(w.id)
                                        Audio.Play("walnut_coin", 0.9)
                                        UI.Toast.InfoGlobal("单果已售出，入账 ¥" .. tostring(rev), 2.0)
                                        UIBuilder.Refresh()
                                    end,
                                },
                            },
                        },
                    },
                })
            end
        end

    else
        -- 精对珍藏列表
        if #s.vaultPairs == 0 then
            table.insert(listNodes, UI.Panel {
                width = "100%",
                padding = 24,
                alignItems = "center",
                children = {
                    UI.Label {
                        text = "尚未收藏精对核桃！去开一对双胞胎青皮，或在【单果库】亲手配出六面精对吧！",
                        fontSize = 12.5,
                        fontColor = C.muted,
                        whiteSpace = "normal",
                        textAlign = "center",
                    },
                },
            })
        else
            for _, item in ipairs(s.vaultPairs) do
                local ev = item.eval
                table.insert(listNodes, UI.Panel {
                    width = "100%",
                    padding = 10,
                    gap = 6,
                    backgroundColor = C.card,
                    borderRadius = 10,
                    borderWidth = 1.5,
                    borderColor = C.borderGold,
                    children = {
                        UI.Row {
                            width = "100%",
                            justifyContent = "space-between",
                            alignItems = "center",
                            children = {
                                UI.Label {
                                    text = item.walnutA.varietyName .. " · " .. ev.grade,
                                    fontSize = 13.5,
                                    fontWeight = "bold",
                                    fontColor = C.gold,
                                },
                                UI.Label {
                                    text = "¥" .. tostring(ev.pairValue),
                                    fontSize = 15,
                                    fontWeight = "bold",
                                    fontColor = C.green,
                                },
                            },
                        },
                        UI.Row {
                            width = "100%",
                            gap = 8,
                            alignItems = "center",
                            children = {
                                StageWidget.Thumb { walnut = item.walnutA, isGreen = false, width = 52, height = 52 },
                                StageWidget.Thumb { walnut = item.walnutB, isGreen = false, width = 52, height = 52 },
                                UI.Panel {
                                    flexGrow = 1,
                                    flexShrink = 1,
                                    flexBasis = 0,
                                    gap = 2,
                                    children = {
                                        UI.Label {
                                            text = string.format("配对倍率 ×%.1f（原单只合计 ¥%d）", ev.multiplier, ev.singleSum),
                                            fontSize = 11.5,
                                            fontColor = C.ivory,
                                        },
                                        UI.Label {
                                            text = string.format("边%.1f/%.1f · Δ边%.1f · Δ高%.1fmm",
                                                item.walnutA.dryEdge, item.walnutB.dryEdge, ev.dEdge, ev.dHeight),
                                            fontSize = 11,
                                            fontColor = C.sub,
                                        },
                                    },
                                },
                            },
                        },
                        UI.Row {
                            width = "100%",
                            gap = 6,
                            children = {
                                UI.Button {
                                    text = string.format("高价卖给藏家 ¥%d", ev.pairValue),
                                    variant = "primary",
                                    flexGrow = 1,
                                    flexBasis = 0,
                                    height = 34,
                                    fontSize = 12,
                                    onClick = function()
                                        local rev = GameState.SellVaultPair(item.id)
                                        Audio.Play("walnut_coin", 0.95)
                                        UI.Toast.SuccessGlobal("藏家重金收走精对！入账 ¥" .. tostring(rev) .. "！", 2.6)
                                        UIBuilder.Refresh()
                                    end,
                                },
                                UI.Button {
                                    text = "盘玩#1",
                                    variant = "secondary",
                                    width = 64,
                                    height = 34,
                                    fontSize = 11,
                                    onClick = function() Modals.OpenWalnutDetail(item.walnutA) end,
                                },
                                UI.Button {
                                    text = "拆对",
                                    variant = "secondary",
                                    width = 54,
                                    height = 34,
                                    fontSize = 11,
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

    return UI.Panel {
        width = "100%",
        height = "100%",
        gap = 7,
        children = {
            statsBar,
            subTabs,
            UI.ScrollView {
                width = "100%",
                flexGrow = 1,
                flexBasis = 0,
                scrollY = true,
                children = {
                    UI.Panel {
                        width = "100%",
                        gap = 8,
                        paddingBottom = 8,
                        children = listNodes,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 5. 主根界面装配与状态刷新
-- ============================================================================

function UIBuilder.Refresh()
    UpdateTopAndNav()
    if not contentHost_ then return end
    contentHost_:ClearChildren()
    local tab = GameState.state.currentTab
    if tab == "stall" then
        contentHost_:AddChild(BuildStallView())
    elseif tab == "bench" then
        contentHost_:AddChild(BuildBenchView())
    else
        contentHost_:AddChild(BuildVaultView())
    end
end

---@return Panel
function UIBuilder.BuildRoot()
    moneyLabel_ = UI.Label {
        text = "¥1200",
        fontSize = 18,
        fontWeight = "bold",
        fontColor = C.gold,
    }
    netLabel_ = UI.Label {
        text = "净盈亏 +¥0",
        fontSize = 11,
        fontColor = C.green,
    }
    muteBtn_ = UI.Button {
        text = "音效",
        variant = "secondary",
        height = 30,
        fontSize = 11.5,
        paddingHorizontal = 8,
        onClick = function()
            local m = Audio.ToggleMute()
            UpdateTopAndNav()
            UI.Toast.InfoGlobal(m and "音效已静音" or "程序化文玩音效已开启", 1.5)
        end,
    }

    local topBar = UI.Panel {
        width = "100%",
        height = 54,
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
                        gap = 6,
                        alignItems = "center",
                        children = {
                            UI.Label { text = "青皮开核录", fontSize = 13, fontWeight = "bold", fontColor = C.ivory },
                            moneyLabel_,
                        },
                    },
                    netLabel_,
                },
            },
            UI.Row {
                gap = 6,
                alignItems = "center",
                children = {
                    UI.Button {
                        text = "行话宝典",
                        variant = "primary",
                        height = 30,
                        fontSize = 11.5,
                        paddingHorizontal = 9,
                        onClick = function() Modals.OpenGlossary() end,
                    },
                    muteBtn_,
                    UI.Button {
                        text = "账房",
                        variant = "secondary",
                        height = 30,
                        fontSize = 11.5,
                        paddingHorizontal = 8,
                        onClick = function() Modals.OpenAccountModal(UIBuilder.Refresh) end,
                    },
                },
            },
        },
    }

    contentHost_ = UI.Panel {
        width = "100%",
        flexGrow = 1,
        flexBasis = 0,
        paddingHorizontal = 10,
        paddingVertical = 8,
        overflow = "hidden",
    }

    local function MakeNavBtn(key, label)
        local btn = UI.Button {
            text = label,
            flexGrow = 1,
            flexBasis = 0,
            height = 42,
            fontSize = 13,
            borderRadius = 8,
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
        height = 58,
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

    -- 外层全屏暗木底色（铺满刘海/圆角区），内层 SafeAreaView 自动避让手机安全区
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
                    contentHost_,
                    bottomNav,
                },
            },
        },
    }

    UIBuilder.Refresh()
    return root
end

return UIBuilder
