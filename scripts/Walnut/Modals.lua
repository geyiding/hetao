-- ============================================================================
-- scripts/Walnut/Modals.lua
-- 专业弹窗模块：
--   1. 行话宝典（4大类18条真实赌青皮专业术语科普）
--   2. 单果详鉴 & 十年盘玩包浆模拟器（实时拖动滑块体验白茬→牛筋红玛瑙 & 阴皮越盘越黑 vs 黄尖追色！）
--   3. 试玩资金/重置档案弹窗
-- ============================================================================

local UI = require("urhox-libs/UI")
local Data = require("Walnut.Data")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")
local StageWidget = require("Walnut.StageWidget")

local Modals = {}

local C = {
    cardBg = { 40, 29, 22, 255 },
    cardBorder = { 176, 138, 76, 125 },
    gold = { 244, 202, 108, 255 },
    ivory = { 246, 238, 222, 255 },
    sub = { 196, 178, 150, 255 },
    green = { 122, 218, 132, 255 },
    red = { 242, 102, 84, 255 },
    warn = { 248, 186, 86, 255 },
}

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
            fontSize = 14,
            fontWeight = "bold",
            fontColor = C.gold,
            marginTop = 8,
            marginBottom = 4,
        })
        for _, item in ipairs(sec.items) do
            table.insert(listChildren, UI.Panel {
                width = "100%",
                padding = 10,
                gap = 4,
                backgroundColor = C.cardBg,
                borderRadius = 8,
                borderWidth = 1,
                borderColor = C.cardBorder,
                children = {
                    UI.Label {
                        text = item.term,
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = C.ivory,
                        whiteSpace = "normal",
                    },
                    UI.Label {
                        text = item.text,
                        fontSize = 12,
                        fontColor = C.sub,
                        whiteSpace = "normal",
                        lineHeight = 1.45,
                    },
                },
            })
        end
    end

    modal:AddContent(UI.ScrollView {
        width = "100%",
        height = 420,
        scrollY = true,
        children = {
            UI.Panel {
                width = "100%",
                gap = 6,
                paddingRight = 6,
                children = listChildren,
            },
        },
    })

    modal:SetFooter(UI.Button {
        text = "懂了，回案台实战",
        variant = "primary",
        width = "100%",
        height = 40,
        onClick = function() modal:Close() end,
    })

    modal:Open()
end

--- 打开【单果详鉴 & 十年盘玩模拟】弹窗
---@param w Walnut
function Modals.OpenWalnutDetail(w)
    Audio.Play("walnut_tap", 0.75)

    local modal = UI.Modal {
        title = w.varietyName .. " · 详鉴与盘玩预览",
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
        height = 195,
    }

    local patinaDescLabel = UI.Label {
        text = "当前：0.0 年（新开干果白茬）— 拖动滑块体验盘玩上色规律",
        fontSize = 12,
        fontColor = C.gold,
        whiteSpace = "normal",
    }

    -- 动态生成盘玩专业提示（展示阴皮越盘越黑 vs 黄尖逐渐追色！）
    local function GetPatinaNote(years)
        local hasYinpi = false
        local hasYellow = false
        for _, dId in ipairs(w.defects) do
            if dId == "yinpi_heavy" or dId == "yinpi_spot" then hasYinpi = true end
            if dId == "yellow_tip" or dId == "yellow_skin" then hasYellow = true end
        end
        if years < 0.2 then
            return "当前：0.0 年（白茬干果）— 刚阴干定型，尚未挂瓷上色。"
        elseif years < 2.0 then
            local extra = hasYinpi and "【看！】阴皮黑斑已开始发暗发黑！" or
                (hasYellow and "【看！】黄尖/黄皮处颜色正缓慢追赶。" or "表面开始“打底挂瓷”，渐显油润。")
            return string.format("盘玩 %.1f 年：%s", years, extra)
        elseif years < 6.0 then
            local extra = hasYinpi and "【硬伤警示】阴皮不但没消，反而越盘越黑越突兀！" or
                (hasYellow and "黄尖色差明显缩小，已自然过渡融合不少。" or "逐渐走红呈深棕红，骨质越好光泽越亮！")
            return string.format("盘玩 %.1f 年：%s", years, extra)
        else
            local extra = hasYinpi and "【铁律印证】盘了十年阴皮依旧漆黑刺眼，这就是为什么“宁要黄尖不要阴皮”！" or
                (w.quality >= 4 and "顶级玉化包浆！透亮牛筋红老玛瑙质感，价值倍增！" or "老包浆温润沉稳，尽显岁月痕迹。")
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

    -- 组装估价拆解与瑕疵详情
    local detailChildren = {
        stage,
        UI.Panel {
            width = "100%",
            padding = 10,
            gap = 6,
            backgroundColor = C.cardBg,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = C.cardBorder,
            children = {
                UI.Row {
                    width = "100%",
                    justifyContent = "space-between",
                    alignItems = "center",
                    children = {
                        UI.Label { text = "十年盘玩包浆模拟 (0~10年)", fontSize = 13, fontWeight = "bold", fontColor = C.ivory },
                        UI.Row {
                            gap = 6,
                            children = {
                                UI.Button {
                                    text = "敲击听音",
                                    variant = "secondary",
                                    height = 28,
                                    fontSize = 11,
                                    paddingHorizontal = 8,
                                    onClick = function() stage:TriggerKnock(w.quality) end,
                                },
                                UI.Button {
                                    text = "切正/底视",
                                    variant = "secondary",
                                    height = 28,
                                    fontSize = 11,
                                    paddingHorizontal = 8,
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
            padding = 10,
            gap = 4,
            backgroundColor = C.cardBg,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = C.cardBorder,
            children = {
                UI.Label {
                    text = string.format("干果三围：边 %.1f · 肚 %.1f · 高 %.1f mm ｜ 干重 %.1f g",
                        w.dryEdge, w.dryBelly, w.dryHeight, w.dryWeight),
                    fontSize = 12,
                    fontWeight = "bold",
                    fontColor = C.ivory,
                    whiteSpace = "normal",
                },
                UI.Label {
                    text = string.format("缩尺掉称：湿边 %.1f → 干边 %.1f mm (-%.1fmm) ｜ 湿重 %.1f → %.1fg",
                        w.wetEdge, w.dryEdge, w.wetEdge - w.dryEdge, w.wetWeight, w.dryWeight),
                    fontSize = 11.5,
                    fontColor = C.sub,
                    whiteSpace = "normal",
                },
                UI.Label {
                    text = string.format("单果估价：¥%d （买入成本 ¥%d · %s）",
                        w.estimatedValue, w.buyPrice, w.verdictTag),
                    fontSize = 13,
                    fontWeight = "bold",
                    fontColor = C.gold,
                    whiteSpace = "normal",
                },
            },
        },
    }

    -- 估价拆解行
    local bdItems = {
        UI.Label { text = "行家估价拆解：", fontSize = 12.5, fontWeight = "bold", fontColor = C.gold },
    }
    for _, line in ipairs(w.valueBreakdown) do
        table.insert(bdItems, UI.Label {
            text = "• " .. line,
            fontSize = 11.5,
            fontColor = C.sub,
            whiteSpace = "normal",
        })
    end
    table.insert(detailChildren, UI.Panel {
        width = "100%",
        padding = 10,
        gap = 3,
        backgroundColor = C.cardBg,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = C.cardBorder,
        children = bdItems,
    })

    -- 瑕疵专业解释（如有）
    if #w.defects > 0 then
        local dfItems = {
            UI.Label { text = "瑕疵鉴定说明：", fontSize = 12.5, fontWeight = "bold", fontColor = C.red },
        }
        for _, dId in ipairs(w.defects) do
            local d = Data.DEFECTS[dId]
            if d then
                table.insert(dfItems, UI.Label {
                    text = string.format("[%s·%s] %s", d.name, d.fatal and "致命硬伤" or "轻度瑕疵", d.desc),
                    fontSize = 11.5,
                    fontColor = d.fatal and C.red or C.warn,
                    whiteSpace = "normal",
                    lineHeight = 1.4,
                })
            end
        end
        table.insert(detailChildren, UI.Panel {
            width = "100%",
            padding = 10,
            gap = 4,
            backgroundColor = { 48, 24, 22, 255 },
            borderRadius = 8,
            borderWidth = 1,
            borderColor = { 188, 72, 62, 130 },
            children = dfItems,
        })
    end

    modal:AddContent(UI.ScrollView {
        width = "100%",
        height = 440,
        scrollY = true,
        children = {
            UI.Panel {
                width = "100%",
                gap = 8,
                paddingRight = 4,
                children = detailChildren,
            },
        },
    })

    modal:SetFooter(UI.Button {
        text = "关闭详鉴",
        variant = "secondary",
        width = "100%",
        height = 38,
        onClick = function() modal:Close() end,
    })

    modal:Open()
end

--- 打开【试玩补贴 / 重置账本】弹窗
---@param onChanged fun()
function Modals.OpenAccountModal(onChanged)
    Audio.Play("walnut_tap", 0.75)
    local s = GameState.state
    local net = s.totalEarned - s.totalSpent

    local modal = UI.Modal {
        title = "掌柜账房 · 试玩辅助",
        size = "sm",
        closeOnOverlay = true,
        closeOnEscape = true,
        showCloseButton = true,
        onClose = function(self) self:Destroy() end,
    }

    modal:AddContent(UI.Panel {
        width = "100%",
        gap = 8,
        children = {
            UI.Label { text = string.format("当前流动资金：¥%d", s.money), fontSize = 15, fontWeight = "bold", fontColor = C.gold },
            UI.Label {
                text = string.format("累计开果 %d 颗 ｜ 累计投入 ¥%d ｜ 累计变现 ¥%d", s.totalOpened, s.totalSpent, s.totalEarned),
                fontSize = 12, fontColor = C.sub, whiteSpace = "normal",
            },
            UI.Label {
                text = string.format("累计现金净盈亏：%s¥%d（不含百宝阁库存）", net >= 0 and "+" or "", net),
                fontSize = 12.5,
                fontColor = net >= 0 and C.green or C.red,
            },
            UI.Label {
                text = string.format("最高单果 ¥%d ｜ 最高精对 ¥%d ｜ 异形奇果 %d 颗",
                    s.bestSingleValue, s.bestPairValue, s.mutantCount),
                fontSize = 12, fontColor = C.ivory, whiteSpace = "normal",
            },
            UI.Divider.Horizontal { color = C.cardBorder, spacing = 4 },
            UI.Button {
                text = "领取试玩体验资金 (+¥800)",
                variant = "primary",
                width = "100%",
                height = 40,
                onClick = function()
                    GameState.GrantBailout()
                    Audio.Play("walnut_coin", 0.9)
                    UI.Toast.SuccessGlobal("已补充试玩本金 +¥800，继续去挑老树极品青皮！", 2.5)
                    modal:Close()
                    onChanged()
                end,
            },
            UI.Button {
                text = "清档重开（恢复初始 ¥1,200）",
                variant = "danger",
                width = "100%",
                height = 38,
                onClick = function()
                    GameState.ResetAll()
                    UI.Toast.InfoGlobal("已重置档案，祝您一刀暴涨！", 2.5)
                    modal:Close()
                    onChanged()
                end,
            },
        },
    })

    modal:Open()
end

return Modals
