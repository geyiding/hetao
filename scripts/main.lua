-- ============================================================================
-- scripts/main.lua
-- 《青皮开核录》—— 文玩核桃「赌青皮」专业模拟器（手机竖屏 Demo）
-- 基于 UrhoX urhox-libs/UI (Yoga Flexbox + NanoVG) + 程序化音效
-- ============================================================================

local UI = require("urhox-libs/UI")
local Audio = require("Walnut.Audio")
local GameState = require("Walnut.GameState")
local UIBuilder = require("Walnut.UIBuilder")

---@type Panel|nil
local uiRoot_ = nil

local CONFIG = {
    Title = "青皮开核录 · 文玩赌青皮模拟器",
}

-- ============================================================================
-- 生命周期函数
-- ============================================================================

function Start()
    graphics.windowTitle = CONFIG.Title
    print("=== Starting " .. CONFIG.Title .. " ===")

    -- 1. 初始化定制中式紫檀鎏金 UI 主题 + 移动端响应式缩放
    local baseTheme = UI.Theme.GetRegisteredTheme("game-dark") --[[@as table]]
    local walnutTheme = UI.Theme.ExtendTheme(baseTheme, {
        colors = {
            primary = { 196, 138, 46, 255 },
            primaryHover = { 218, 160, 66, 255 },
            primaryPressed = { 158, 108, 32, 255 },
            primaryText = { 244, 202, 106, 255 },
            primaryGlow = { 240, 192, 92, 255 },
            background = { 21, 15, 12, 255 },
            surface = { 34, 25, 19, 248 },
            surfaceAlt = { 46, 34, 25, 248 },
            text = { 248, 240, 224, 255 },
            textSecondary = { 194, 176, 148, 255 },
            border = { 176, 138, 76, 110 },
            borderFocus = { 238, 196, 102, 220 },
        },
        components = {
            Button = {
                variantTextColor = {
                    primary = { 255, 250, 236, 255 },
                },
                variantBackgroundGradient = {
                    primary = { direction = "to-bottom", from = { 216, 160, 64, 255 }, to = { 166, 110, 32, 255 } },
                },
                variantHoverBackgroundGradient = {
                    primary = { direction = "to-bottom", from = { 232, 178, 82, 255 }, to = { 184, 126, 42, 255 } },
                },
                variantPressedBackgroundGradient = {
                    primary = { direction = "to-bottom", from = { 152, 102, 28, 255 }, to = { 152, 102, 28, 255 } },
                },
                variantBoxShadow = {
                    primary = { { x = 0, y = 2, blur = 14, color = { 212, 154, 52, 72 } } },
                },
                variantHoverBoxShadow = {
                    primary = { { x = 0, y = 2, blur = 18, color = { 236, 182, 76, 110 } } },
                },
                variantPressedBoxShadow = {
                    primary = { { x = 0, y = 1, blur = 8, color = { 180, 122, 36, 60 } } },
                },
            },
        },
    })

    UI.Init({
        theme = walnutTheme,
        fonts = {
            {
                family = "sans",
                weights = {
                    normal = "Fonts/MiSans-Regular.ttf",
                },
            },
        },
        scale = UI.Scale.DEFAULT,
    })

    -- 将 Toast 固定在顶部（避开底部操作栏）
    local toastInst = UI.Toast.GetGlobal({ position = "top", maxToasts = 2 })
    if toastInst then
        toastInst:SetPosition("top")
    end

    -- 2. 初始化程序化音效
    Audio.Init()

    -- 3. 初始化游戏状态（读档或开新档）
    GameState.Init()

    -- 4. 构建竖屏 UI 根控件并挂载
    uiRoot_ = UIBuilder.BuildRoot()
    UI.SetRoot(uiRoot_)

    -- 5. 订阅快捷键（桌面端方便调试与体验）
    SubscribeToEvent("KeyDown", "HandleKeyDown")

    -- 首次欢迎提示
    if GameState.state.totalOpened == 0 then
        UI.Toast.InfoGlobal("欢迎来到核农果摊！先点青皮“相面”，挑好 1~2 颗再付钱落刀！", 3.5)
    end

    print(string.format("[Main] UI ready (viewport: %dx%d, dpr=%.2f, scale=%.2f)",
        graphics:GetWidth(), graphics:GetHeight(), graphics:GetDPR(), UI.GetScale()))
end

function Stop()
    Audio.Shutdown()
    UI.Shutdown()
    uiRoot_ = nil
    print("=== Stopped " .. CONFIG.Title .. " ===")
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    local key = eventData["Key"]:GetInt()
    if key == KEY_1 then
        GameState.state.currentTab = "stall"
        UIBuilder.Refresh()
    elseif key == KEY_2 then
        GameState.state.currentTab = "bench"
        UIBuilder.Refresh()
    elseif key == KEY_3 then
        GameState.state.currentTab = "vault"
        UIBuilder.Refresh()
    end
end
