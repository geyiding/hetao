-- ============================================================================
-- scripts/Walnut/StageWidget.lua
-- 自定义 NanoVG 交互画布控件：
--   1. WalnutStageWidget: 果摊相面台 / 控刀切皮 / 硬毛刷净果 / 游标卡尺验果 / 七日阴干 / 双果配对 / 十年盘玩预览
--   2. WalnutThumbWidget: 果摊青皮与百宝阁仓库单果的高精度迷你缩略图控件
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
-- 1. 迷你核桃缩略图控件 (WalnutThumbWidget)
-- ============================================================================

---@class WalnutThumbWidget : Widget
---@field walnut Walnut|nil
---@field isGreen boolean
---@field viewMode string
---@field selected boolean
local WalnutThumbWidget = UI.Widget:Extend("WalnutThumbWidget")

function WalnutThumbWidget:Init(props)
    props = props or {}
    props.width = props.width or 58
    props.height = props.height or 58
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self.walnut = props.walnut
    self.isGreen = props.isGreen == true
    self.viewMode = props.viewMode or "front"
    self.selected = props.selected == true
end

function WalnutThumbWidget:Render(nvg)
    local w = self.walnut
    if not w then return end
    local x, y, width, height = self:GetAbsoluteRect()
    local cx = x + width * 0.5
    local cy = y + height * 0.5
    local r = math.min(width, height) * 0.40
    if self.isGreen then
        Renderer.DrawGreenWalnut(nvg, cx, cy, r, w, {
            highlight = self.selected,
            compact = true,
        })
    else
        Renderer.DrawWalnutShell(nvg, cx, cy, r, w, self.viewMode, 0)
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
---@field viewMode string "front"|"bottom"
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
    props.height = props.height or 230
    props.borderRadius = props.borderRadius or 12
    props.overflow = "hidden"
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)

    self.mode = props.mode or "bench"
    self.viewMode = props.viewMode or "front"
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
    self.viewMode = (self.viewMode == "front") and "bottom" or "front"
    Audio.Play("walnut_tap", 0.7)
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

---@param cx number
---@param cy number
---@param count integer
---@param kind string "peel"|"residue"|"gold"|"scar"
function WalnutStageWidget:SpawnBurst(cx, cy, count, kind)
    for _ = 1, count do
        local ang = math.random() * math.pi * 2.0
        local spd = 45 + math.random() * 115
        local r, g, b = 128, 184, 72
        local size = 2.5 + math.random() * 3.0
        if kind == "residue" then
            r, g, b = 82, 108, 48
            size = 2.0 + math.random() * 2.2
        elseif kind == "gold" then
            r, g, b = 255, 214, 96
            spd = 60 + math.random() * 140
            size = 2.8 + math.random() * 3.5
        elseif kind == "scar" then
            r, g, b = 246, 98, 72
            size = 2.8 + math.random() * 2.5
        end
        local life = 0.35 + math.random() * 0.38
        table.insert(self.particles_, {
            x = cx + (math.random() - 0.5) * 18,
            y = cy + (math.random() - 0.5) * 18,
            vx = math.cos(ang) * spd,
            vy = math.sin(ang) * spd - 25,
            size = size,
            r = r, g = g, b = b,
            life = life,
            maxLife = life,
        })
    end
end

--- 快捷“稳健下刀”按钮可调用的方法（保证手残党/桌面鼠标也能爽玩）
function WalnutStageWidget:PerformSafeCutStep()
    local op = GameState.state.opening
    if not op or op.step ~= "carving" then return end
    local x, y, w, h = self:GetAbsoluteRect()
    local cx, cy = x + w * 0.5, y + h * 0.52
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
    self:SpawnBurst(cx, cy, 12, "peel")
    Audio.Play("walnut_cut", 0.9)

    op.cutProgress = Clamp(op.cutProgress + 0.27, 0.0, 1.0)
    if op.cutProgress >= 1.0 then
        GameState.CompleteCarvingCurrent()
        if self.onProgressChange then self.onProgressChange("carved") end
    else
        if self.onProgressChange then self.onProgressChange("cut_step", op.cutProgress) end
    end
end

--- 快捷“用力快刷”按钮可调用的方法
function WalnutStageWidget:PerformQuickBrushStep()
    local op = GameState.state.opening
    if not op or op.step ~= "brushing" then return end
    local x, y, w, h = self:GetAbsoluteRect()
    local cx, cy = x + w * 0.5, y + h * 0.52
    self:SpawnBurst(cx, cy, 10, "residue")
    Audio.Play("walnut_brush", 0.85)

    op.brushProgress = Clamp(op.brushProgress + 0.35, 0.0, 1.0)
    if op.brushProgress >= 1.0 then
        GameState.CompleteBrushingCurrent()
        self:ResetCaliperAnim()
        Audio.Play("walnut_caliper", 0.85)
        local activeW = GameState.GetActiveWalnut()
        if activeW and (activeW.ribs >= 3 or (not Data.HasFatalDefect(activeW) and activeW.estimatedValue >= activeW.buyPrice * 2.5)) then
            self:SpawnBurst(cx, cy, 24, "gold")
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
    -- 右上角“切底视/正视”小热区判定（约 96x28）
    if self.mode ~= "stall" and event.x >= x + w - 104 and event.y <= y + 34 then
        local op = GameState.state.opening
        if self.mode ~= "bench" or (op and (op.step == "measured" or op.step == "summary" or op.step == "drying")) then
            self:ToggleViewMode()
            self.dragging_ = false
            return
        end
    end

    if self.mode == "stall" then
        self:TriggerShake()
        Audio.Play("walnut_tap", 0.7)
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
    local cx, cy = x + w * 0.5, y + h * 0.52
    local rad = math.min(w, h) * 0.34
    local distToCenter = math.sqrt((event.x - cx) * (event.x - cx) + (event.y - cy) * (event.y - cy))

    if self.mode == "bench" then
        local op = GameState.state.opening
        if not op then return end
        local aw = op.walnuts[op.currentIndex]
        if not aw then return end

        if op.step == "carving" and distToCenter <= rad * 1.25 then
            -- 根据单帧滑动速度计算下刀深度风险（划太猛太快会进红区伤壳！）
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
                -- 下刀过猛有概率真正划伤核桃壳！
                if math.random() < 0.22 and Data.ApplyKnifeDamage(aw) then
                    self:SpawnBurst(event.x, event.y, 14, "scar")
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

            op.cutProgress = Clamp(op.cutProgress + dist / 340.0, 0.0, 1.0)
            if op.cutProgress >= 1.0 then
                self.dragging_ = false
                GameState.CompleteCarvingCurrent()
                if self.onProgressChange then self.onProgressChange("carved") end
            else
                if self.onProgressChange then self.onProgressChange("cut_step", op.cutProgress) end
            end

        elseif op.step == "brushing" and distToCenter <= rad * 1.25 then
            self.brushX_ = event.x
            self.brushY_ = event.y
            self:SpawnBurst(event.x, event.y, 2, "residue")
            if self.brushSfxCooldown_ <= 0 then
                Audio.Play("walnut_brush", 0.75)
                self.brushSfxCooldown_ = 0.12
            end

            op.brushProgress = Clamp(op.brushProgress + dist / 390.0, 0.0, 1.0)
            if op.brushProgress >= 1.0 then
                self.dragging_ = false
                self.brushX_ = nil
                self.brushY_ = nil
                GameState.CompleteBrushingCurrent()
                self:ResetCaliperAnim()
                Audio.Play("walnut_caliper", 0.85)
                if aw.ribs >= 3 or (not Data.HasFatalDefect(aw) and aw.estimatedValue >= aw.buyPrice * 2.5) then
                    self:SpawnBurst(cx, cy, 26, "gold")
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

    -- 游标卡尺夹紧动画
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
            end
            if op.dryProgress >= 1.0 then
                local anyCracked = GameState.FinalizeDryingSession()
                self:ResetCaliperAnim()
                if anyCracked then
                    Audio.Play("walnut_crack", 0.95)
                elseif op.pairEval and op.pairEval.canPair and op.pairEval.multiplier >= 2.0 then
                    local x, y, w, h = self:GetAbsoluteRect()
                    self:SpawnBurst(x + w * 0.5, y + h * 0.5, 30, "gold")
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

    -- 更新刀光与颗粒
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

--- 右上角绘制视角切换小徽章（正面主视 / 底部棱数与菊花底）
local function DrawViewTogglePill(nvg, x, y, w, viewMode)
    local pw, ph = 92, 24
    local px, py = x + w - pw - 8, y + 8
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, pw, ph, 12)
    FillRGBA(nvg, 34, 24, 18, 215)
    nvgFill(nvg)
    StrokeRGBA(nvg, 212, 174, 98, 170)
    nvgStrokeWidth(nvg, 1.1)
    nvgStroke(nvg)

    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    FillRGBA(nvg, 245, 224, 168, 255)
    local txt = (viewMode == "front") and "切底视(棱/底)" or "切正视(桩/纹)"
    nvgText(nvg, px + pw * 0.5, py + ph * 0.5, txt, nil)
end

--- 左上角绘制角标文字
local function DrawCornerTag(nvg, x, y, text, r, g, b)
    nvgFontFace(nvg, "sans")
    nvgFontSize(nvg, 11.5)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT | NVG_ALIGN_MIDDLE)
    local _, bounds = nvgTextBounds(nvg, 0, 0, text)
    local tw = (bounds and (bounds[3] - bounds[1]) or 90) + 16
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 8, y + 8, tw, 24, 6)
    FillRGBA(nvg, 22, 16, 12, 210)
    nvgFill(nvg)
    StrokeRGBA(nvg, r, g, b, 180)
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
    FillRGBA(nvg, r, g, b, 255)
    nvgText(nvg, x + 16, y + 20, text, nil)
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
    Renderer.DrawWoodTableBg(nvg, x, y, w, h, isDual)

    local cx = x + w * 0.5
    local cy = y + h * 0.55
    local baseR = math.min(w, h) * 0.30

    if self.mode == "stall" then
        local s = GameState.state
        local picked = s.stallPickedIds
        local shakeAng = (self.shakeTimer_ > 0) and (math.sin(self.shakeTimer_ * 42.0) * 0.16 * self.shakeTimer_) or 0.0

        if #picked == 2 then
            local wa = GameState.FindStallWalnut(picked[1])
            local wb = GameState.FindStallWalnut(picked[2])
            if wa and wb then
                local rSmall = math.min(w * 0.17, h * 0.28)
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
                    local tag = string.format("双果配对挑选中 · 外径差 %.1fmm%s", diff, diff <= 2.0 and "(理想!)" or "(偏大)")
                    DrawCornerTag(nvg, x, y, tag, diff <= 2.0 and 144 or 244, diff <= 2.0 and 226 or 168, diff <= 2.0 and 138 or 86)
                else
                    DrawCornerTag(nvg, x, y, "双果配对挑选中 · 各点【量皮厚】可测外径差", 224, 198, 138)
                end
            end
        else
            local focusW = s.stallFocusId and GameState.FindStallWalnut(s.stallFocusId) or s.stallBasket[1]
            if focusW then
                Renderer.DrawGreenWalnut(nvg, cx, cy, baseR, focusW, {
                    highlight = true,
                    showClueRings = true,
                    shakeAngle = shakeAng,
                })
                DrawCornerTag(nvg, x, y, "相面台 · 点青皮可摇晃听声", 218, 198, 148)
            end
        end

    elseif self.mode == "bench" then
        local op = GameState.state.opening
        if not op then
            nvgFontFace(nvg, "sans")
            nvgFontSize(nvg, 14)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
            FillRGBA(nvg, 206, 188, 158, 200)
            nvgText(nvg, cx, cy, "案台空置 · 请先去【核农果摊】挑青皮落刀", nil)
        else
            local aw = op.walnuts[op.currentIndex]
            local countStr = (#op.walnuts == 2) and string.format("第%d/2颗 · ", op.currentIndex) or "单补 · "

            if op.step == "carving" and aw then
                Renderer.DrawCarvingView(nvg, cx, cy, baseR * 1.05, aw, op.cutProgress, self.cutLines_, self.depthRisk_)
                DrawCornerTag(nvg, x, y, countStr .. "手指稳健划动切青皮（右侧防过猛伤壳）", 158, 232, 142)

            elseif op.step == "brushing" and aw then
                Renderer.DrawBrushingView(nvg, cx, cy, baseR * 1.02, aw, op.brushProgress, self.brushX_, self.brushY_)
                DrawCornerTag(nvg, x, y, countStr .. "来回擦拭刷掉绿渣，揭晓纹路与瑕疵！", 242, 214, 128)

            elseif op.step == "measured" and aw then
                Renderer.DrawWalnutShell(nvg, cx, cy + 12, baseR * 0.92, aw, self.viewMode, 0)
                Renderer.DrawCaliperOverlay(nvg, cx, cy + 12, baseR * 0.92, aw.wetEdge, aw.wetHeight, self.caliperAnim_, false)
                Renderer.DrawSoundWave(nvg, cx, cy + 12, baseR * 0.92, self.knockTimer_, self.knockQuality_)
                DrawCornerTag(nvg, x, y, countStr .. "湿果初验 · 点核桃轻敲听骨质", 136, 224, 178)
                DrawViewTogglePill(nvg, x, y, w, self.viewMode)

            elseif op.step == "drying" then
                local p = Clamp(op.dryProgress, 0.0, 1.0)
                if #op.walnuts == 2 then
                    local rSmall = math.min(w * 0.16, h * 0.26)
                    for i, dw in ipairs(op.walnuts) do
                        local px = (i == 1) and (x + w * 0.29) or (x + w * 0.71)
                        local scaleShrink = 1.0 - p * dw.shrinkRate * 1.5
                        Renderer.DrawWalnutShell(nvg, px, cy, rSmall * scaleShrink, dw, self.viewMode, 0)
                    end
                elseif aw then
                    local scaleShrink = 1.0 - p * aw.shrinkRate * 1.5
                    local curEdge = aw.wetEdge + (aw.dryEdge - aw.wetEdge) * p
                    local curH = aw.wetHeight + (aw.dryHeight - aw.wetHeight) * p
                    Renderer.DrawWalnutShell(nvg, cx, cy + 12, baseR * 0.90 * scaleShrink, aw, self.viewMode, 0)
                    Renderer.DrawCaliperOverlay(nvg, cx, cy + 12, baseR * 0.90 * scaleShrink, curEdge, curH, 1.0, false)
                end
                DrawCornerTag(nvg, x, y, string.format("密封袋阴干中 · 第 %d / 7 天（缩尺掉称考验…）", op.dryDay), 248, 206, 108)

            elseif op.step == "summary" then
                if #op.walnuts == 2 then
                    local rSmall = math.min(w * 0.165, h * 0.26)
                    local px1, px2 = x + w * 0.29, x + w * 0.71
                    Renderer.DrawWalnutShell(nvg, px1, cy - 2, rSmall, op.walnuts[1], self.viewMode, 0)
                    Renderer.DrawWalnutShell(nvg, px2, cy - 2, rSmall, op.walnuts[2], self.viewMode, 0)
                    -- 下方标出各自干尺
                    nvgFontFace(nvg, "sans")
                    nvgFontSize(nvg, 11)
                    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_TOP)
                    FillRGBA(nvg, 240, 224, 186, 235)
                    nvgText(nvg, px1, cy + rSmall + 10,
                        string.format("#1 干边%.1fmm ¥%d", op.walnuts[1].dryEdge, op.walnuts[1].estimatedValue), nil)
                    nvgText(nvg, px2, cy + rSmall + 10,
                        string.format("#2 干边%.1fmm ¥%d", op.walnuts[2].dryEdge, op.walnuts[2].estimatedValue), nil)
                    local pe = op.pairEval
                    local tag = pe and pe.grade or "阴干完毕"
                    DrawCornerTag(nvg, x, y, tag,
                        (pe and pe.canPair) and 252 or 236,
                        (pe and pe.canPair) and 212 or 126,
                        (pe and pe.canPair) and 104 or 98)
                elseif aw then
                    Renderer.DrawWalnutShell(nvg, cx, cy + 12, baseR * 0.90, aw, self.viewMode, 0)
                    Renderer.DrawCaliperOverlay(nvg, cx, cy + 12, baseR * 0.90, aw.dryEdge, aw.dryHeight, self.caliperAnim_, true)
                    Renderer.DrawSoundWave(nvg, cx, cy + 12, baseR * 0.90, self.knockTimer_, self.knockQuality_)
                    DrawCornerTag(nvg, x, y, "干果终评 · " .. aw.verdictTag, 250, 212, 106)
                end
                DrawViewTogglePill(nvg, x, y, w, self.viewMode)
            end
        end

    elseif self.mode == "pair" then
        local rSmall = math.min(w * 0.165, h * 0.29)
        if self.pairA then
            Renderer.DrawWalnutShell(nvg, x + w * 0.29, cy, rSmall, self.pairA, self.viewMode, 0)
        end
        if self.pairB then
            Renderer.DrawWalnutShell(nvg, x + w * 0.71, cy, rSmall, self.pairB, self.viewMode, 0)
        end
        DrawCornerTag(nvg, x, y, "六面精配比对台", 248, 212, 118)
        DrawViewTogglePill(nvg, x, y, w, self.viewMode)

    elseif self.mode == "patina" and self.singleWalnut then
        Renderer.DrawWalnutShell(nvg, cx, cy + 6, baseR * 0.96, self.singleWalnut, self.viewMode, self.patinaYears)
        Renderer.DrawSoundWave(nvg, cx, cy + 6, baseR * 0.96, self.knockTimer_, self.knockQuality_)
        local yrTxt = (self.patinaYears < 0.1) and "刚阴干白茬（0年）" or string.format("净手盘玩 %.1f 年包浆模拟", self.patinaYears)
        DrawCornerTag(nvg, x, y, yrTxt, 250, 206, 116)
        DrawViewTogglePill(nvg, x, y, w, self.viewMode)
    end

    -- 粒子特效
    Renderer.DrawParticles(nvg, self.particles_)

    -- 案台精致金边外框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, 12)
    StrokeRGBA(nvg, 198, 158, 86, 125)
    nvgStrokeWidth(nvg, 1.2)
    nvgStroke(nvg)
end

StageWidget.Stage = WalnutStageWidget

return StageWidget
