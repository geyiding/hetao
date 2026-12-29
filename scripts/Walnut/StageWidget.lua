-- ============================================================================
-- scripts/Walnut/StageWidget.lua
-- 自定义 NanoVG 交互画布控件（常驻不重建 + 清晰大字高对比度标注）：
--   1. WalnutStageWidget: 果摊相面台 / 控刀切皮 / 硬毛刷净果 / 游标卡尺验果 / 七日阴干 / 双果配对 / 十年盘玩预览
--   2. WalnutThumbWidget: 支持 SetWalnut() 原地刷新的高精度迷你缩略图控件
-- ============================================================================

local UI = require("urhox-libs/UI")
local Data = require("Walnut.Data")
local Renderer = require("Walnut.Renderer")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")

local StageWidget = {}

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function FillRGBA(nvg, r, g, b, a)
    if nvgFillColorRGBA then
        nvgFillColorRGBA(nvg, math.floor(r), math.floor(g), math.floor(b), math.floor(a or 255))
    else
        nvgFillColor(nvg, nvgRGBA(math.floor(r), math.floor(g), math.floor(b), math.floor(a or 255)))
    end
end

local function StrokeRGBA(nvg, r, g, b, a)
    if nvgStrokeColorRGBA then
        nvgStrokeColorRGBA(nvg, math.floor(r), math.floor(g), math.floor(b), math.floor(a or 255))
    else
        nvgStrokeColor(nvg, nvgRGBA(math.floor(r), math.floor(g), math.floor(b), math.floor(a or 255)))
    end
end

-- ============================================================================
-- 1. 迷你核桃缩略图控件 (WalnutThumbWidget) — 支持原地更新，零重建
-- ============================================================================

---@class WalnutThumbWidget : Widget
---@field walnut_ Walnut|nil
---@field isGreen_ boolean
---@field viewMode_ string
---@field selected_ boolean
local WalnutThumbWidget = UI.Widget:Extend("WalnutThumbWidget")

function WalnutThumbWidget:Init(props)
    props = props or {}
    props.width = props.width or 62
    props.height = props.height or 62
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self.walnut_ = props.walnut
    self.isGreen_ = props.isGreen == true
    self.viewMode_ = props.viewMode or "front"
    self.selected_ = props.selected == true
end

---@param w Walnut|nil
---@param isGreen? boolean
---@param selected? boolean
---@param viewMode? string
function WalnutThumbWidget:SetWalnut(w, isGreen, selected, viewMode)
    self.walnut_ = w
    if isGreen ~= nil then self.isGreen_ = isGreen end
    if selected ~= nil then self.selected_ = selected end
    if viewMode ~= nil then self.viewMode_ = viewMode end
end

function WalnutThumbWidget:Render(nvg)
    local w = self.walnut_
    if not w then return end
    local x, y, width, height = self:GetAbsoluteRect()
    local cx = x + width * 0.5
    local cy = y + height * 0.5
    local r = math.min(width, height) * 0.42
    if self.isGreen_ then
        Renderer.DrawGreenWalnut(nvg, cx, cy, r, w, {
            highlight = self.selected_,
            compact = true,
        })
    else
        Renderer.DrawWalnutShell(nvg, cx, cy, r, w, self.viewMode_, 0)
    end
end

StageWidget.Thumb = WalnutThumbWidget

-- ============================================================================
-- 2. 核心案台交互画布 (WalnutStageWidget)
-- ============================================================================

---@class StageParticle
---@field x number
---@field y number
---@field vx number
---@field vy number
---@field size number
---@field r number
---@field g number
---@field b number
---@field life number
---@field maxLife number

---@class CutLine
---@field x1 number
---@field y1 number
---@field x2 number
---@field y2 number
---@field life number
---@field danger boolean

---@class WalnutStageWidget : Widget
---@field mode string "stall"|"bench"|"pair"|"patina"
---@field viewMode_ string "front"|"bottom"
---@field patinaYears number
---@field singleWalnut Walnut|nil
---@field pairA Walnut|nil
---@field pairB Walnut|nil
---@field onProgressChange fun(kind: string, payload?: any)|nil
---@field dragging_ boolean
---@field lastX_ number
---@field lastY_ number
---@field brushX_ number|nil
---@field brushY_ number|nil
---@field depthRisk_ number
---@field shakeTimer_ number
---@field knockTimer_ number
---@field knockQuality_ integer
---@field caliperAnim_ number
---@field cutSfxCooldown_ number
---@field brushSfxCooldown_ number
---@field cutLines_ CutLine[]
---@field particles_ StageParticle[]
local WalnutStageWidget = UI.Widget:Extend("WalnutStageWidget")

function WalnutStageWidget:Init(props)
    props = props or {}
    props.width = props.width or "100%"
    props.height = props.height or 250
    props.borderRadius = props.borderRadius or 12
    props.overflow = "hidden"
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)

    self.mode = props.mode or "bench"
    self.viewMode_ = props.viewMode or "front"
    self.patinaYears = props.patinaYears or 0.0
    self.singleWalnut = props.singleWalnut
    self.pairA = props.pairA
    self.pairB = props.pairB
    self.onProgressChange = props.onProgressChange

    self.dragging_ = false
    self.lastX_ = 0.0
    self.lastY_ = 0.0
    self.brushX_ = nil
    self.brushY_ = nil
    self.depthRisk_ = 0.0
    self.shakeTimer_ = 0.0
    self.knockTimer_ = 0.0
    self.knockQuality_ = 3
    self.caliperAnim_ = 0.0
    self.cutSfxCooldown_ = 0.0
    self.brushSfxCooldown_ = 0.0
    self.cutLines_ = {}
    self.particles_ = {}
end

function WalnutStageWidget:ToggleViewMode()
    self.viewMode_ = (self.viewMode_ == "front") and "bottom" or "front"
    Audio.Play("walnut_tap", 0.7)
end

function WalnutStageWidget:SetViewMode(m)
    self.viewMode_ = m
end

function WalnutStageWidget:TriggerShake()
    self.shakeTimer_ = 0.55
end

function WalnutStageWidget:TriggerKnock(quality)
    self.knockQuality_ = quality or 3
    self.knockTimer_ = 1.0
    Audio.PlayKnock(self.knockQuality_)
end

function WalnutStageWidget:ResetCaliperAnim()
    self.caliperAnim_ = 0.0
end

function WalnutStageWidget:ClearEffects()
    self.cutLines_ = {}
    self.particles_ = {}
    self.depthRisk_ = 0.0
    self.brushX_ = nil
    self.brushY_ = nil
    self.dragging_ = false
end

---@param cx number
---@param cy number
---@param count integer
---@param kind string "peel"|"residue"|"gold"|"scar"
function WalnutStageWidget:SpawnBurst(cx, cy, count, kind)
    for _ = 1, count do
        local ang = math.random() * math.pi * 2.0
        local spd = 48 + math.random() * 125
        local r, g, b = 136, 198, 78
        local size = 3.0 + math.random() * 3.2
        if kind == "residue" then
            r, g, b = 88, 118, 52
            size = 2.4 + math.random() * 2.4
        elseif kind == "gold" then
            r, g, b = 255, 234, 48
            spd = 70 + math.random() * 150
            size = 3.2 + math.random() * 3.8
        elseif kind == "scar" then
            r, g, b = 255, 92, 72
            size = 3.2 + math.random() * 2.8
        end
        local life = 0.36 + math.random() * 0.40
        table.insert(self.particles_, {
            x = cx + (math.random() - 0.5) * 18,
            y = cy + (math.random() - 0.5) * 18,
            vx = math.cos(ang) * spd,
            vy = math.sin(ang) * spd - 28,
            size = size,
            r = r, g = g, b = b,
            life = life,
            maxLife = life,
        })
    end
end

--- 快捷“稳健下一刀”
function WalnutStageWidget:PerformSafeCutStep()
    local op = GameState.state.opening
    if not op or op.step ~= "carving" then return end
    local x, y, w, h = self:GetAbsoluteRect()
    local cx, cy = x + w * 0.5, y + h * 0.53
    local rad = math.min(w, h) * 0.30
    local ang = math.random() * math.pi
    local dx = math.cos(ang) * rad * 0.85
    local dy = math.sin(ang) * rad * 0.85

    table.insert(self.cutLines_, {
        x1 = cx - dx, y1 = cy - dy,
        x2 = cx + dx, y2 = cy + dy,
        life = 1.0,
        danger = false,
    })
    self.depthRisk_ = 0.45
    self:SpawnBurst(cx, cy, 14, "peel")
    Audio.Play("walnut_cut", 0.9)

    op.cutProgress = Clamp(op.cutProgress + 0.27, 0.0, 1.0)
    if op.cutProgress >= 1.0 then
        GameState.CompleteCarvingCurrent()
        if self.onProgressChange then self.onProgressChange("carved") end
    else
        if self.onProgressChange then self.onProgressChange("cut_step", op.cutProgress) end
    end
end

--- 快捷“毛刷快刷”
function WalnutStageWidget:PerformQuickBrushStep()
    local op = GameState.state.opening
    if not op or op.step ~= "brushing" then return end
    local x, y, w, h = self:GetAbsoluteRect()
    local cx, cy = x + w * 0.5, y + h * 0.53
    self:SpawnBurst(cx, cy, 12, "residue")
    Audio.Play("walnut_brush", 0.85)

    op.brushProgress = Clamp(op.brushProgress + 0.35, 0.0, 1.0)
    if op.brushProgress >= 1.0 then
        GameState.CompleteBrushingCurrent()
        self:ResetCaliperAnim()
        Audio.Play("walnut_caliper", 0.85)
        local activeW = GameState.GetActiveWalnut()
        if activeW and (activeW.ribs >= 3 or (not Data.HasFatalDefect(activeW) and activeW.estimatedValue >= activeW.buyPrice * 2.5)) then
            self:SpawnBurst(cx, cy, 28, "gold")
            Audio.Play("walnut_jackpot", 0.9)
        elseif activeW and Data.HasFatalDefect(activeW) then
            Audio.Play("walnut_bust", 0.85)
        end
        if self.onProgressChange then self.onProgressChange("brushed") end
    else
        if self.onProgressChange then self.onProgressChange("brush_step", op.brushProgress) end
    end
end

function WalnutStageWidget:OnPointerDown(event)
    self.dragging_ = true
    self.lastX_ = event.x
    self.lastY_ = event.y

    local x, y, w, h = self:GetAbsoluteRect()
    -- 右上角「切底视/切正视」大触控热区 (126x40)
    if self.mode ~= "stall" and event.x >= x + w - 130 and event.y <= y + 44 then
        local op = GameState.state.opening
        if self.mode ~= "bench" or (op and (op.step == "measured" or op.step == "summary" or op.step == "drying")) then
            self:ToggleViewMode()
            self.dragging_ = false
            return
        end
    end

    if self.mode == "stall" then
        self:TriggerShake()
        Audio.Play("walnut_knock_mid", 0.65)
        return
    end

    if self.mode == "bench" then
        local op = GameState.state.opening
        if not op then return end
        if op.step == "brushing" then
            self.brushX_ = event.x
            self.brushY_ = event.y
        elseif op.step == "measured" or op.step == "summary" then
            local aw = GameState.GetActiveWalnut()
            if aw then
                self:TriggerKnock(aw.quality)
            end
        end
    elseif self.mode == "patina" and self.singleWalnut then
        self:TriggerKnock(self.singleWalnut.quality)
    elseif self.mode == "pair" and self.pairA then
        self:TriggerKnock(self.pairA.quality)
    end
end

function WalnutStageWidget:OnPointerMove(event)
    if not self.dragging_ then return end
    local dx = event.x - self.lastX_
    local dy = event.y - self.lastY_
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 2.0 then return end

    local x, y, w, h = self:GetAbsoluteRect()
    local cx, cy = x + w * 0.5, y + h * 0.53
    local rad = math.min(w, h) * 0.34
    local distToCenter = math.sqrt((event.x - cx) * (event.x - cx) + (event.y - cy) * (event.y - cy))

    if self.mode == "bench" then
        local op = GameState.state.opening
        if not op then return end
        local aw = op.walnuts[op.currentIndex]
        if not aw then return end

        if op.step == "carving" and distToCenter <= rad * 1.30 then
            local speedRisk = Clamp(dist / 36.0, 0.0, 1.0)
            self.depthRisk_ = Clamp(self.depthRisk_ * 0.55 + speedRisk * 0.65, 0.0, 1.0)
            local danger = self.depthRisk_ >= 0.86

            table.insert(self.cutLines_, {
                x1 = self.lastX_, y1 = self.lastY_,
                x2 = event.x, y2 = event.y,
                life = 0.85,
                danger = danger,
            })

            if danger then
                if math.random() < 0.22 and Data.ApplyKnifeDamage(aw) then
                    self:SpawnBurst(event.x, event.y, 16, "scar")
                    Audio.Play("walnut_scar", 0.95)
                    if self.onProgressChange then self.onProgressChange("knife_scar") end
                end
            else
                self:SpawnBurst(event.x, event.y, 2, "peel")
                if self.cutSfxCooldown_ <= 0 then
                    Audio.Play("walnut_cut", 0.75)
                    self.cutSfxCooldown_ = 0.14
                end
            end

            op.cutProgress = Clamp(op.cutProgress + dist / 330.0, 0.0, 1.0)
            if op.cutProgress >= 1.0 then
                self.dragging_ = false
                GameState.CompleteCarvingCurrent()
                if self.onProgressChange then self.onProgressChange("carved") end
            else
                if self.onProgressChange then self.onProgressChange("cut_step", op.cutProgress) end
            end

        elseif op.step == "brushing" and distToCenter <= rad * 1.30 then
            self.brushX_ = event.x
            self.brushY_ = event.y
            self:SpawnBurst(event.x, event.y, 2, "residue")
            if self.brushSfxCooldown_ <= 0 then
                Audio.Play("walnut_brush", 0.75)
                self.brushSfxCooldown_ = 0.12
            end

            op.brushProgress = Clamp(op.brushProgress + dist / 360.0, 0.0, 1.0)
            if op.brushProgress >= 1.0 then
                self.dragging_ = false
                self.brushX_ = nil
                self.brushY_ = nil
                GameState.CompleteBrushingCurrent()
                self:ResetCaliperAnim()
                Audio.Play("walnut_caliper", 0.85)
                if aw.ribs >= 3 or (not Data.HasFatalDefect(aw) and aw.estimatedValue >= aw.buyPrice * 2.5) then
                    self:SpawnBurst(cx, cy, 28, "gold")
                    Audio.Play("walnut_jackpot", 0.9)
                elseif Data.HasFatalDefect(aw) then
                    Audio.Play("walnut_bust", 0.85)
                end
                if self.onProgressChange then self.onProgressChange("brushed") end
            else
                if self.onProgressChange then self.onProgressChange("brush_step", op.brushProgress) end
            end
        end
    end

    self.lastX_ = event.x
    self.lastY_ = event.y
end

function WalnutStageWidget:OnPointerUp(event)
    self.dragging_ = false
    self.brushX_ = nil
    self.brushY_ = nil
end

function WalnutStageWidget:OnPointerCancel(event)
    self.dragging_ = false
    self.brushX_ = nil
    self.brushY_ = nil
end

function WalnutStageWidget:Update(dt)
    if self.shakeTimer_ > 0 then
        self.shakeTimer_ = math.max(0.0, self.shakeTimer_ - dt)
    end
    if self.knockTimer_ > 0 then
        self.knockTimer_ = math.max(0.0, self.knockTimer_ - dt * 1.15)
    end
    if self.cutSfxCooldown_ > 0 then
        self.cutSfxCooldown_ = self.cutSfxCooldown_ - dt
    end
    if self.brushSfxCooldown_ > 0 then
        self.brushSfxCooldown_ = self.brushSfxCooldown_ - dt
    end
    if not self.dragging_ and self.depthRisk_ > 0 then
        self.depthRisk_ = math.max(0.0, self.depthRisk_ - dt * 1.8)
    end

    if self.caliperAnim_ < 1.0 then
        self.caliperAnim_ = math.min(1.0, self.caliperAnim_ + dt * 2.8)
    end

    -- 推进七日阴干动画（1.6 秒演完 7 天缩尺心跳过程）
    if self.mode == "bench" then
        local op = GameState.state.opening
        if op and op.step == "drying" then
            op.dryProgress = op.dryProgress + dt * 0.62
            local newDay = math.min(7, math.floor(op.dryProgress * 7.0) + 1)
            if newDay ~= op.dryDay then
                op.dryDay = newDay
                Audio.Play("walnut_caliper", 0.35, 0.9 + newDay * 0.04)
                if self.onProgressChange then
                    self.onProgressChange("dry_tick", newDay)
                end
            end
            if op.dryProgress >= 1.0 then
                local anyCracked = GameState.FinalizeDryingSession()
                self:ResetCaliperAnim()
                if anyCracked then
                    Audio.Play("walnut_crack", 0.95)
                elseif op.pairEval and op.pairEval.canPair and op.pairEval.multiplier >= 2.0 then
                    local x, y, w, h = self:GetAbsoluteRect()
                    self:SpawnBurst(x + w * 0.5, y + h * 0.5, 32, "gold")
                    Audio.Play("walnut_jackpot", 0.95)
                else
                    Audio.Play("walnut_caliper", 0.8)
                end
                if self.onProgressChange then
                    self.onProgressChange("dried", anyCracked)
                end
            end
        end
    end

    for i = #self.cutLines_, 1, -1 do
        local ln = self.cutLines_[i]
        ln.life = ln.life - dt * 2.4
        if ln.life <= 0 then
            table.remove(self.cutLines_, i)
        end
    end
    for i = #self.particles_, 1, -1 do
        local p = self.particles_[i]
        p.life = p.life - dt
        p.x = p.x + p.vx * dt
        p.y = p.y + p.vy * dt
        p.vy = p.vy + 220.0 * dt
        if p.life <= 0 then
            table.remove(self.particles_, i)
        end
    end
end

--- 右上角绘制视角切换大药丸（正面主视 / 底部棱数与菊花底）
local function DrawViewTogglePill(nvg, x, y, w, viewMode)
    local pw, ph = 114, 30
    local px, py = x + w - pw - 10, y + 10
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, pw, ph, 15)
    FillRGBA(nvg, 42, 29, 20, 232)
    nvgFill(nvg)
    StrokeRGBA(nvg, 240, 198, 108, 210)
    nvgStrokeWidth(nvg, 1.4)
    nvgStroke(nvg)

    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 13.5)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    FillRGBA(nvg, 255, 234, 168, 255)
    local txt = (viewMode == "front") and "切底视(棱/底)" or "切正视(桩/纹)"
    nvgText(nvg, px + pw * 0.5, py + ph * 0.5, txt, nil)
end

--- 左上角绘制高对比大号角标
local function DrawCornerTag(nvg, x, y, text, r, g, b)
    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 13.5)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT | NVG_ALIGN_MIDDLE)
    local _, bounds = nvgTextBounds(nvg, 0, 0, text)
    local tw = (bounds and (bounds[3] - bounds[1]) or 100) + 20
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 10, y + 10, tw, 28, 7)
    FillRGBA(nvg, 22, 15, 11, 228)
    nvgFill(nvg)
    StrokeRGBA(nvg, r, g, b, 205)
    nvgStrokeWidth(nvg, 1.2)
    nvgStroke(nvg)
    FillRGBA(nvg, r, g, b, 255)
    nvgText(nvg, x + 20, y + 24, text, nil)
end

--- 在案台底部居中绘制简洁醒目的相面胶囊条（彻底替代密密麻麻的小字多行报告！）
local function DrawCluePillRow(nvg, x, y, w, h, focusW)
    if not focusW then return end
    local cl = focusW.clues
    ---@type { text: string, r: integer, g: integer, b: integer }[]
    local pills = {}

    if cl.inspected.color then
        if cl.skinColorRisk >= 2 then
            table.insert(pills, { text = "⚠淤斑防阴皮", r = 255, g = 98, b = 86 })
        elseif cl.skinColorRisk == 1 then
            table.insert(pills, { text = "嫩黄防黄尖", r = 255, g = 212, b = 96 })
        else
            table.insert(pills, { text = "青白鲜亮", r = 162, g = 255, b = 148 })
        end
    end
    if cl.inspected.caliper then
        local t = string.format("外%.1fmm·%s", cl.outerDia,
            cl.skinFeelLevel == 1 and "薄皮" or (cl.skinFeelLevel == 3 and "厚皮!" or "皮中"))
        if cl.skinFeelLevel == 1 then
            table.insert(pills, { text = t, r = 162, g = 255, b = 148 })
        elseif cl.skinFeelLevel == 3 then
            table.insert(pills, { text = t, r = 255, g = 196, b = 72 })
        else
            table.insert(pills, { text = t, r = 244, g = 232, b = 204 })
        end
    end
    if cl.inspected.shape then
        if cl.bulgeHint == 2 then
            table.insert(pills, { text = "★三向鼓棱!", r = 255, g = 237, b = 0 })
        elseif cl.bulgeHint == 3 then
            table.insert(pills, { text = "★多棱鼓包!", r = 239, g = 121, b = 255 })
        elseif cl.bulgeHint == 4 then
            table.insert(pills, { text = "★双联连体!", r = 255, g = 88, b = 76 })
        elseif cl.bulgeHint == 5 then
            table.insert(pills, { text = "⚠蒂偏嘴歪", r = 255, g = 98, b = 86 })
        elseif cl.bulgeHint == 1 then
            table.insert(pills, { text = "偏长恐高桩", r = 196, g = 186, b = 168 })
        else
            table.insert(pills, { text = "矮胖平底", r = 114, g = 242, b = 245 })
        end
    end
    if cl.inspected.weight then
        local bad = (cl.shakeSound ~= "实心无响" and cl.shakeSound ~= "实心瓷实、毫无晃感")
        local txt = bad and string.format("⚠%.0fg发空!", cl.weightGrams)
            or string.format("%.0fg%s", cl.weightGrams, cl.weightTag == "沉甸压手（骨质极佳）" and "压手" or "实心")
        table.insert(pills, {
            text = txt,
            r = bad and 255 or 162,
            g = bad and 98 or 255,
            b = bad and 86 or 148,
        })
    end

    if #pills == 0 then
        nvgFontFace(nvg, "sans")
        nvgFontSize(nvg, 13.5)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_BOTTOM)
        FillRGBA(nvg, 218, 198, 162, 225)
        nvgText(nvg, x + w * 0.5, y + h - 10, "点下方 4 个相面工具查青皮真伪，或直接点核桃听声", nil)
        return
    end

    -- 排成一行或两行居中胶囊，超大清晰字号 13pt！
    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 13)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    local gap = 6
    local pillH = 26
    local widths = {}
    local totalW = 0
    for i, p in ipairs(pills) do
        local _, b = nvgTextBounds(nvg, 0, 0, p.text)
        local pw = (b and (b[3] - b[1]) or 70) + 16
        widths[i] = pw
        totalW = totalW + pw + (i > 1 and gap or 0)
    end

    local startX = x + (w - totalW) * 0.5
    local py = y + h - pillH - 8
    -- 如果 4 个总宽超过画布宽，拆成 2+2 两行
    if totalW > w - 16 and #pills >= 3 then
        local half = math.ceil(#pills / 2)
        for row = 1, 2 do
            local i0 = (row == 1) and 1 or (half + 1)
            local i1 = (row == 1) and half or #pills
            local rw = 0
            for i = i0, i1 do rw = rw + widths[i] + (i > i0 and gap or 0) end
            local cx = x + (w - rw) * 0.5
            local ry = (row == 1) and (y + h - pillH * 2 - 13) or (y + h - pillH - 7)
            for i = i0, i1 do
                local p = pills[i]
                local pw = widths[i]
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, cx, ry, pw, pillH, 6)
                FillRGBA(nvg, 24, 17, 13, 232)
                nvgFill(nvg)
                StrokeRGBA(nvg, p.r, p.g, p.b, 200)
                nvgStrokeWidth(nvg, 1.2)
                nvgStroke(nvg)
                FillRGBA(nvg, p.r, p.g, p.b, 255)
                nvgText(nvg, cx + pw * 0.5, ry + pillH * 0.5, p.text, nil)
                cx = cx + pw + gap
            end
        end
    else
        local cx = startX
        for i, p in ipairs(pills) do
            local pw = widths[i]
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx, py, pw, pillH, 6)
            FillRGBA(nvg, 24, 17, 13, 232)
            nvgFill(nvg)
            StrokeRGBA(nvg, p.r, p.g, p.b, 200)
            nvgStrokeWidth(nvg, 1.2)
            nvgStroke(nvg)
            FillRGBA(nvg, p.r, p.g, p.b, 255)
            nvgText(nvg, cx + pw * 0.5, py + pillH * 0.5, p.text, nil)
            cx = cx + pw + gap
        end
    end
end

function WalnutStageWidget:Render(nvg)
    local x, y, w, h = self:GetAbsoluteRect()
    local isDual = false
    if self.mode == "pair" then
        isDual = true
    elseif self.mode == "stall" and #GameState.state.stallPickedIds == 2 then
        isDual = true
    elseif self.mode == "bench" and GameState.state.opening and #GameState.state.opening.walnuts == 2
        and (GameState.state.opening.step == "drying" or GameState.state.opening.step == "summary") then
        isDual = true
    end
    local cyRatio = (self.mode == "stall") and 0.48 or 0.54
    Renderer.DrawWoodTableBg(nvg, x, y, w, h, isDual, cyRatio)

    local cx = x + w * 0.5
    local cy = y + h * cyRatio
    local baseR = math.min(w, h) * (self.mode == "stall" and 0.27 or 0.30)

    if self.mode == "stall" then
        local s = GameState.state
        local picked = s.stallPickedIds
        local shakeAng = (self.shakeTimer_ > 0) and (math.sin(self.shakeTimer_ * 42.0) * 0.16 * self.shakeTimer_) or 0.0
        local focusW = (s.stallFocusId and GameState.FindStallWalnut(s.stallFocusId)) or s.stallBasket[1]

        if #picked == 2 then
            local wa = GameState.FindStallWalnut(picked[1])
            local wb = GameState.FindStallWalnut(picked[2])
            if wa and wb then
                local rSmall = math.min(w * 0.17, h * 0.25)
                Renderer.DrawGreenWalnut(nvg, x + w * 0.29, cy, rSmall, wa, {
                    highlight = (s.stallFocusId == wa.id),
                    showClueRings = true,
                    shakeAngle = shakeAng,
                })
                Renderer.DrawGreenWalnut(nvg, x + w * 0.71, cy, rSmall, wb, {
                    highlight = (s.stallFocusId == wb.id),
                    showClueRings = true,
                    shakeAngle = -shakeAng,
                })
                if wa.clues.inspected.caliper and wb.clues.inspected.caliper then
                    local diff = math.abs(wa.clues.outerDia - wb.clues.outerDia)
                    local tag = string.format("已选2颗 · 外径差 %.1fmm%s", diff, diff <= 2.0 and " ✓相近" or " (偏大)")
                    DrawCornerTag(nvg, x, y, tag, diff <= 2.0 and 162 or 255, diff <= 2.0 and 255 or 196, diff <= 2.0 and 148 or 82)
                else
                    DrawCornerTag(nvg, x, y, "已选2颗赌配对 · 点【量尺】测外径差", 255, 224, 128)
                end
            end
        elseif focusW then
            Renderer.DrawGreenWalnut(nvg, cx, cy + 4, baseR, focusW, {
                highlight = true,
                showClueRings = true,
                shakeAngle = shakeAng,
            })
            local idx = 1
            for i, bw in ipairs(s.stallBasket) do
                if bw.id == focusW.id then idx = i break end
            end
            DrawCornerTag(nvg, x, y, string.format("相面中：#%d号青皮", idx), 255, 224, 134)
        end

        -- 底部大字清晰相面胶囊（取代 5 行密密麻麻的小字！）
        DrawCluePillRow(nvg, x, y, w, h, focusW)

    elseif self.mode == "bench" then
        local op = GameState.state.opening
        if not op then
            nvgFontFace(nvg, "sans")
            nvgFontSize(nvg, 16)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
            FillRGBA(nvg, 224, 206, 174, 220)
            nvgText(nvg, cx, cy, "案台空置 · 请去【果摊】挑青皮落刀", nil)
        else
            local aw = op.walnuts[op.currentIndex]
            local countStr = (#op.walnuts == 2) and string.format("第%d/2颗 · ", op.currentIndex) or "单补 · "

            if op.step == "carving" and aw then
                Renderer.DrawCarvingView(nvg, cx - 22, cy, baseR * 1.02, aw, op.cutProgress, self.cutLines_, self.depthRisk_)
                DrawCornerTag(nvg, x, y, countStr .. "手指稳健划动剥青皮", 162, 255, 148)

            elseif op.step == "brushing" and aw then
                Renderer.DrawBrushingView(nvg, cx, cy, baseR * 1.02, aw, op.brushProgress, self.brushX_, self.brushY_)
                DrawCornerTag(nvg, x, y, countStr .. "来回擦拭刷净绿渣！", 255, 224, 112)

            elseif op.step == "measured" and aw then
                Renderer.DrawWalnutShell(nvg, cx, cy + 16, baseR * 0.90, aw, self.viewMode_, 0)
                Renderer.DrawCaliperOverlay(nvg, cx, cy + 16, baseR * 0.90, aw.wetEdge, aw.wetHeight, self.caliperAnim_, false)
                Renderer.DrawSoundWave(nvg, cx, cy + 16, baseR * 0.90, self.knockTimer_, self.knockQuality_)
                DrawCornerTag(nvg, x, y, countStr .. "湿果初验 · 点核桃听声", 114, 242, 245)
                DrawViewTogglePill(nvg, x, y, w, self.viewMode_)

            elseif op.step == "drying" then
                local p = Clamp(op.dryProgress, 0.0, 1.0)
                if #op.walnuts == 2 then
                    local rSmall = math.min(w * 0.16, h * 0.26)
                    for i, dw in ipairs(op.walnuts) do
                        local px = (i == 1) and (x + w * 0.29) or (x + w * 0.71)
                        local scaleShrink = 1.0 - p * dw.shrinkRate * 1.5
                        Renderer.DrawWalnutShell(nvg, px, cy + 4, rSmall * scaleShrink, dw, self.viewMode_, 0)
                    end
                elseif aw then
                    local scaleShrink = 1.0 - p * aw.shrinkRate * 1.5
                    local curEdge = aw.wetEdge + (aw.dryEdge - aw.wetEdge) * p
                    local curH = aw.wetHeight + (aw.dryHeight - aw.wetHeight) * p
                    Renderer.DrawWalnutShell(nvg, cx, cy + 16, baseR * 0.88 * scaleShrink, aw, self.viewMode_, 0)
                    Renderer.DrawCaliperOverlay(nvg, cx, cy + 16, baseR * 0.88 * scaleShrink, curEdge, curH, 1.0, false)
                end
                DrawCornerTag(nvg, x, y, string.format("密封阴干中 · 第 %d / 7 天", op.dryDay), 255, 214, 92)

            elseif op.step == "summary" then
                if #op.walnuts == 2 then
                    local rSmall = math.min(w * 0.165, h * 0.25)
                    local px1, px2 = x + w * 0.29, x + w * 0.71
                    Renderer.DrawWalnutShell(nvg, px1, cy - 2, rSmall, op.walnuts[1], self.viewMode_, 0)
                    Renderer.DrawWalnutShell(nvg, px2, cy - 2, rSmall, op.walnuts[2], self.viewMode_, 0)
                    nvgFontFace(nvg, "sans")
                    nvgFontSize(nvg, 13.5)
                    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_TOP)
                    FillRGBA(nvg, 255, 236, 186, 250)
                    nvgText(nvg, px1, cy + rSmall + 10,
                        string.format("#1 %.1fmm ¥%d", op.walnuts[1].dryEdge, op.walnuts[1].estimatedValue), nil)
                    nvgText(nvg, px2, cy + rSmall + 10,
                        string.format("#2 %.1fmm ¥%d", op.walnuts[2].dryEdge, op.walnuts[2].estimatedValue), nil)
                    local pe = op.pairEval
                    local tag = pe and pe.grade or "阴干完毕"
                    DrawCornerTag(nvg, x, y, tag,
                        (pe and pe.canPair) and 255 or 255,
                        (pe and pe.canPair) and 234 or 128,
                        (pe and pe.canPair) and 48 or 98)
                elseif aw then
                    Renderer.DrawWalnutShell(nvg, cx, cy + 16, baseR * 0.88, aw, self.viewMode_, 0)
                    Renderer.DrawCaliperOverlay(nvg, cx, cy + 16, baseR * 0.88, aw.dryEdge, aw.dryHeight, self.caliperAnim_, true)
                    Renderer.DrawSoundWave(nvg, cx, cy + 16, baseR * 0.88, self.knockTimer_, self.knockQuality_)
                    DrawCornerTag(nvg, x, y, "终评 · " .. aw.verdictTag, 255, 234, 72)
                end
                DrawViewTogglePill(nvg, x, y, w, self.viewMode_)
            end
        end

    elseif self.mode == "pair" then
        local rSmall = math.min(w * 0.165, h * 0.28)
        if self.pairA then
            Renderer.DrawWalnutShell(nvg, x + w * 0.29, cy + 4, rSmall, self.pairA, self.viewMode_, 0)
        end
        if self.pairB then
            Renderer.DrawWalnutShell(nvg, x + w * 0.71, cy + 4, rSmall, self.pairB, self.viewMode_, 0)
        end
        DrawCornerTag(nvg, x, y, "六面精配比对台", 255, 224, 112)
        DrawViewTogglePill(nvg, x, y, w, self.viewMode_)

    elseif self.mode == "patina" and self.singleWalnut then
        Renderer.DrawWalnutShell(nvg, cx, cy + 8, baseR * 0.94, self.singleWalnut, self.viewMode_, self.patinaYears)
        Renderer.DrawSoundWave(nvg, cx, cy + 8, baseR * 0.94, self.knockTimer_, self.knockQuality_)
        local yrTxt = (self.patinaYears < 0.1) and "新干白茬 (0年)" or string.format("净手盘玩 %.1f 年", self.patinaYears)
        DrawCornerTag(nvg, x, y, yrTxt, 255, 224, 112)
        DrawViewTogglePill(nvg, x, y, w, self.viewMode_)
    end

    Renderer.DrawParticles(nvg, self.particles_)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, 12)
    StrokeRGBA(nvg, 212, 172, 96, 155)
    nvgStrokeWidth(nvg, 1.4)
    nvgStroke(nvg)
end

StageWidget.Stage = WalnutStageWidget

return StageWidget
