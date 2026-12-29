-- ============================================================================
-- scripts/Walnut/Modals.lua
-- 规范化游戏弹窗模块（遵循 @CTM_game-ui-design 清晰大字层级与开关缩放动画）：
--   1. 行话宝典（14~16pt 舒适阅读）
--   2. 品种产地与行家攻略弹窗
--   3. 单果详鉴 & 十年盘玩包浆模拟器
--   4. 掌柜账房（战绩统计 / 音效开关 / 体验补贴 / 清档重开）
-- ============================================================================

local UI = require("urhox-libs/UI")
local Data = require("Walnut.Data")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")
local StageWidget = require("Walnut.StageWidget")

local Modals = {}

-- 高对比温润文玩色板（结合 @CTM_game-ui-design 6级品质色）
local C = {
    cardBg = { 46, 33, 24, 255 },
    cardBorder = { 196, 154, 86, 150 },
    gold = { 255, 224, 102, 255 },
    ivory = { 252, 244, 228, 255 },
    sub = { 216, 198, 170, 255 },
    green = { 162, 255, 148, 255 },
    cyan = { 114, 242, 245, 255 },
    red = { 255, 102, 86, 255 },
    warn = { 255, 204, 86, 255 },
}

--- 遵循 @CTM_game-ui-design 的 0.22s easeOutCubic 弹出动画
---@param modal Modal
local function OpenWithAnim(modal)
    modal:Open()
    modal:Animate({
        keyframes = {
            [0] = { opacity = 0, scale = 0.88 },
            [1] = { opacity = 1, scale = 1.0 },
        },
        duration = 0.22,
        easing = "easeOutCubic",
        fillMode = "forwards",
    })
end

--- 打开【品种攻略详情】弹窗（把品种长简介从主屏移入这里，保持主屏清爽！）
---@param varietyId string
function Modals.OpenVarietyInfo(varietyId)
    Audio.Play("walnut_tap", 0.75)
    local v = Data.VARIETY_MAP[varietyId] or Data.VARIETIES[1]

    local modal = UI.Modal {
        title = v.name .. " · 品种档案",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onClose = function(self) self:Destroy() end,
    }

    modal:AddContent(UI.Panel {
        width = "100%",
        gap = 10,
        children = {
            UI.Label {
                text = string.format("产地：%s ｜ 定位：%s", v.origin, v.tier),
                fontSize = 15,
                fontWeight = "bold",
                fontColor = C.gold,
            },
            UI.Label {
                text = string.format("青皮单价：¥%d / 颗 （按对 ¥%d）", v.price, v.price * 2),
                fontSize = 15,
                fontWeight = "bold",
                fontColor = C.green,
            },
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 6,
                backgroundColor = C.cardBg,
                borderRadius = 8,
                borderWidth = 1,
                borderColor = C.cardBorder,
                children = {
                    UI.Label { text = "品种特征", fontSize = 14, fontWeight = "bold", fontColor = C.gold },
                    UI.Label { text = v.feature, fontSize = 14, fontColor = C.ivory, whiteSpace = "normal", lineHeight = 1.45 },
                },
            },
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 6,
                backgroundColor = { 54, 34, 24, 255 },
                borderRadius = 8,
                borderWidth = 1,
                borderColor = C.warn,
                children = {
                    UI.Label { text = "老玩家挑果口诀", fontSize = 14, fontWeight = "bold", fontColor = C.warn },
                    UI.Label { text = v.riskTip, fontSize = 14, fontColor = C.ivory, whiteSpace = "normal", lineHeight = 1.45 },
                },
            },
        },
    })

    modal:SetFooter(UI.Button {
        text = "知道了",
        variant = "primary",
        width = "100%",
        height = 44,
        fontSize = 16,
        onClick = function() modal:Close() end,
    })

    OpenWithAnim(modal)
end

--- 打开【行话宝典】弹窗
function Modals.OpenGlossary()
    Audio.Play("walnut_tap", 0.75)

    local modal = UI.Modal {
        title = "文玩赌青皮 · 行话宝典",
        size = "fullscreen",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onClose = function(self) self:Destroy() end,
    }

    local listChildren = {}
    for _, sec in ipairs(Data.GLOSSARY) do
        table.insert(listChildren, UI.Label {
            text = sec.category,
            fontSize = 16,
            fontWeight = "bold",
            fontColor = C.gold,
            marginTop = 10,
            marginBottom = 4,
        })
        for _, item in ipairs(sec.items) do
            table.insert(listChildren, UI.Panel {
                width = "100%",
                padding = 12,
                gap = 5,
                backgroundColor = C.cardBg,
                borderRadius = 9,
                borderWidth = 1,
                borderColor = C.cardBorder,
                children = {
                    UI.Label {
                        text = item.term,
                        fontSize = 15,
                        fontWeight = "bold",
                        fontColor = C.ivory,
                        whiteSpace = "normal",
                    },
                    UI.Label {
                        text = item.text,
                        fontSize = 13.5,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                        lineHeight = 1.5,
                    },
                },
            })
        end
    end

    modal:AddContent(UI.ScrollView {
        width = "100%",
        height = 500,
        scrollY = true,
        children = {
            UI.Panel {
                width = "100%",
                gap = 8,
                paddingRight = 6,
                children = listChildren,
            },
        },
    })

    modal:SetFooter(UI.Button {
        text = "懂了，回案台实战",
        variant = "primary",
        width = "100%",
        height = 46,
        fontSize = 16,
        onClick = function() modal:Close() end,
    })

    OpenWithAnim(modal)
end

--- 打开【单果详鉴 & 十年盘玩模拟】弹窗
---@param w Walnut
function Modals.OpenWalnutDetail(w)
    Audio.Play("walnut_tap", 0.75)

    local modal = UI.Modal {
        title = w.varietyName .. " · 详鉴与盘玩",
        size = "fullscreen",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onClose = function(self) self:Destroy() end,
    }

    local stage = StageWidget.Stage {
        mode = "patina",
        singleWalnut = w,
        patinaYears = 0.0,
        width = "100%",
        height = 215,
    }

    local patinaDescLabel = UI.Label {
        text = "0.0 年（新开白茬）— 拖动滑块体验十年包浆与瑕疵演进",
        fontSize = 14,
        fontColor = C.gold,
        whiteSpace = "normal",
        lineHeight = 1.4,
    }

    local function GetPatinaNote(years)
        local hasYinpi = false
        local hasYellow = false
        for _, dId in ipairs(w.defects) do
            if dId == "yinpi_heavy" or dId == "yinpi_spot" then hasYinpi = true end
            if dId == "yellow_tip" or dId == "yellow_skin" then hasYellow = true end
        end
        if years < 0.2 then
            return "0.0 年（白茬干果）— 刚阴干定型，尚未挂瓷上色。"
        elseif years < 2.0 then
            local extra = hasYinpi and "【注意】阴皮黑斑已开始变黑变重！" or
                (hasYellow and "黄尖/黄皮色差正缓慢追赶过渡。" or "表面开始打底挂瓷，渐显温润油光。")
            return string.format("盘玩 %.1f 年：%s", years, extra)
        elseif years < 6.0 then
            local extra = hasYinpi and "【硬伤实证】阴皮不但没消，反而越盘越漆黑！" or
                (hasYellow and "黄尖色差明显缩小，逐步融合红润。" or "逐渐走红呈深枣红，骨质越密越透亮！")
            return string.format("盘玩 %.1f 年：%s", years, extra)
        else
            local extra = hasYinpi and "【铁律】盘了十年阴皮依旧漆黑刺眼——“宁要黄尖不要阴皮”！" or
                (w.quality >= 4 and "顶级玉化包浆！透亮牛筋红老玛瑙质感，藏家挚爱！" or "十年老包浆温润沉稳。")
            return string.format("盘玩 %.1f 年：%s", years, extra)
        end
    end

    local slider = UI.Slider {
        width = "100%",
        min = 0,
        max = 10,
        step = 0.5,
        value = 0,
        onChange = function(_, val)
            stage.patinaYears = val
            patinaDescLabel:SetText(GetPatinaNote(val))
        end,
    }

    local detailChildren = {
        stage,
        UI.Panel {
            width = "100%",
            padding = 12,
            gap = 8,
            backgroundColor = C.cardBg,
            borderRadius = 9,
            borderWidth = 1,
            borderColor = C.cardBorder,
            children = {
                UI.Row {
                    width = "100%",
                    justifyContent = "space-between",
                    alignItems = "center",
                    children = {
                        UI.Label { text = "十年盘玩模拟", fontSize = 15, fontWeight = "bold", fontColor = C.ivory },
                        UI.Row {
                            gap = 8,
                            children = {
                                UI.Button {
                                    text = "敲击听音",
                                    variant = "secondary",
                                    height = 34,
                                    fontSize = 13,
                                    paddingHorizontal = 10,
                                    onClick = function() stage:TriggerKnock(w.quality) end,
                                },
                                UI.Button {
                                    text = "切底/正视",
                                    variant = "secondary",
                                    height = 34,
                                    fontSize = 13,
                                    paddingHorizontal = 10,
                                    onClick = function() stage:ToggleViewMode() end,
                                },
                            },
                        },
                    },
                },
                slider,
                patinaDescLabel,
            },
        },
        UI.Panel {
            width = "100%",
            padding = 12,
            gap = 6,
            backgroundColor = C.cardBg,
            borderRadius = 9,
            borderWidth = 1,
            borderColor = C.cardBorder,
            children = {
                UI.Label {
                    text = string.format("干尺：边 %.1f · 肚 %.1f · 高 %.1f mm ｜ %.1f g",
                        w.dryEdge, w.dryBelly, w.dryHeight, w.dryWeight),
                    fontSize = 14.5,
                    fontWeight = "bold",
                    fontColor = C.ivory,
                    whiteSpace = "normal",
                },
                UI.Label {
                    text = string.format("阴干缩尺：湿边 %.1f → %.1f mm (-%.1fmm)",
                        w.wetEdge, w.dryEdge, w.wetEdge - w.dryEdge),
                    fontSize = 13.5,
                    fontColor = C.sub,
                    whiteSpace = "normal",
                },
                UI.Label {
                    text = string.format("单果估价：¥%d （成本 ¥%d · %s）",
                        w.estimatedValue, w.buyPrice, w.verdictTag),
                    fontSize = 16,
                    fontWeight = "bold",
                    fontColor = C.gold,
                    whiteSpace = "normal",
                },
            },
        },
    }

    local bdItems = {
        UI.Label { text = "行家估价拆解", fontSize = 15, fontWeight = "bold", fontColor = C.gold },
    }
    for _, line in ipairs(w.valueBreakdown) do
        table.insert(bdItems, UI.Label {
            text = "• " .. line,
            fontSize = 13.5,
            fontColor = C.sub,
            whiteSpace = "normal",
            lineHeight = 1.4,
        })
    end
    table.insert(detailChildren, UI.Panel {
        width = "100%",
        padding = 12,
        gap = 5,
        backgroundColor = C.cardBg,
        borderRadius = 9,
        borderWidth = 1,
        borderColor = C.cardBorder,
        children = bdItems,
    })

    if #w.defects > 0 then
        local dfItems = {
            UI.Label { text = "瑕疵鉴定说明", fontSize = 15, fontWeight = "bold", fontColor = C.red },
        }
        for _, dId in ipairs(w.defects) do
            local d = Data.DEFECTS[dId]
            if d then
                table.insert(dfItems, UI.Label {
                    text = string.format("[%s·%s] %s", d.name, d.fatal and "致命硬伤" or "轻度瑕疵", d.desc),
                    fontSize = 13.5,
                    fontColor = d.fatal and C.red or C.warn,
                    whiteSpace = "normal",
                    lineHeight = 1.45,
                })
            end
        end
        table.insert(detailChildren, UI.Panel {
            width = "100%",
            padding = 12,
            gap = 6,
            backgroundColor = { 54, 26, 24, 255 },
            borderRadius = 9,
            borderWidth = 1,
            borderColor = { 218, 86, 74, 160 },
            children = dfItems,
        })
    end

    modal:AddContent(UI.ScrollView {
        width = "100%",
        height = 500,
        scrollY = true,
        children = {
            UI.Panel {
                width = "100%",
                gap = 10,
                paddingRight = 4,
                children = detailChildren,
            },
        },
    })

    modal:SetFooter(UI.Button {
        text = "关闭详鉴",
        variant = "secondary",
        width = "100%",
        height = 44,
        fontSize = 15,
        onClick = function() modal:Close() end,
    })

    OpenWithAnim(modal)
end

--- 打开【掌柜账房 / 设置 / 补贴】弹窗
---@param onChanged fun()
function Modals.OpenAccountModal(onChanged)
    Audio.Play("walnut_tap", 0.75)
    local s = GameState.state
    local net = s.totalEarned - s.totalSpent

    local modal = UI.Modal {
        title = "掌柜账房 · 设置",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onClose = function(self) self:Destroy() end,
    }

    local muteToggleBtn = UI.Button {
        text = Audio.IsMuted() and "声音：已静音（点击开启）" or "声音：已开启（点击静音）",
        variant = "secondary",
        width = "100%",
        height = 42,
        fontSize = 14,
        onClick = function(self)
            local m = Audio.ToggleMute()
            self:SetText(m and "声音：已静音（点击开启）" or "声音：已开启（点击静音）")
            if not m then Audio.Play("walnut_tap", 0.8) end
        end,
    }

    modal:AddContent(UI.Panel {
        width = "100%",
        gap = 10,
        children = {
            UI.Label { text = string.format("流动本金：¥%d", s.money), fontSize = 18, fontWeight = "bold", fontColor = C.gold },
            UI.Label {
                text = string.format("累计开果 %d 颗 ｜ 投入 ¥%d ｜ 变现 ¥%d", s.totalOpened, s.totalSpent, s.totalEarned),
                fontSize = 13.5, fontColor = C.sub, whiteSpace = "normal",
            },
            UI.Label {
                text = string.format("现金净盈亏：%s¥%d", net >= 0 and "+" or "", net),
                fontSize = 15,
                fontWeight = "bold",
                fontColor = net >= 0 and C.green or C.red,
            },
            UI.Label {
                text = string.format("最高单果 ¥%d ｜ 最高精对 ¥%d ｜ 异形 %d 颗",
                    s.bestSingleValue, s.bestPairValue, s.mutantCount),
                fontSize = 13.5, fontColor = C.ivory, whiteSpace = "normal",
            },
            UI.Divider.Horizontal { color = C.cardBorder, spacing = 2 },
            muteToggleBtn,
            UI.Button {
                text = "领取试玩体验金 (+¥800)",
                variant = "primary",
                width = "100%",
                height = 44,
                fontSize = 15,
                onClick = function()
                    GameState.GrantBailout()
                    Audio.Play("walnut_coin", 0.9)
                    UI.Toast.SuccessGlobal("已补充试玩本金 +¥800！", 2.2)
                    modal:Close()
                    onChanged()
                end,
            },
            UI.Button {
                text = "清档重开（恢复 ¥1,200）",
                variant = "danger",
                width = "100%",
                height = 42,
                fontSize = 14,
                onClick = function()
                    GameState.ResetAll()
                    UI.Toast.InfoGlobal("已重置档案，祝您一刀暴涨！", 2.2)
                    modal:Close()
                    onChanged()
                end,
            },
        },
    })

    OpenWithAnim(modal)
end

return Modals
