-- Unified rewarded-video ad manager routed exclusively through GameGrowth's official
-- GameAlgo.ShowRewardVideoAd wrapper (zero raw sdk ad calls).
-- Enforces single in-flight lock, one-shot settlement, result.success==true-only reward,
-- timeout watchdog recovery, and clean session cancellation on mode switch.
local Telemetry = require("Walnut/Telemetry")
local Ads = {}

Ads.state = "idle" -- "idle" | "showing"
Ads.tag = nil
Ads.elapsed = 0
Ads.active = nil

local SHOW_TIMEOUT = 90.0

function Ads.busy()
    return Ads.state ~= "idle"
end

function Ads.label(defaultText)
    if Ads.state == "showing" then return "广告播放中..." end
    return defaultText
end

-- Report discrete ad-entry exposure when the button becomes visible & clickable (never in render/update loops).
function Ads.offer(tag, scene)
    if Ads.busy() then return end
    Telemetry.trackAdOffer(tag, scene)
end

function Ads.dispose()
    if Ads.active then
        Ads.active.cancelled = true
        Ads.active = nil
    end
    Ads.state = "idle"
    Ads.tag = nil
    Ads.elapsed = 0
end

---@param opts { tag: string, onReward: fun(), onFail?: fun(msg: string), payload?: table }
---@return boolean
function Ads.watch(opts)
    if Ads.busy() then
        return false
    end

    local session = {
        tag = opts.tag,
        completed = false,
        cancelled = false,
    }
    Ads.active = session
    Ads.state = "showing"
    Ads.tag = opts.tag
    Ads.elapsed = 0

    local function finish(rewarded, reason)
        if session.completed then return end
        session.completed = true
        if Ads.active == session then
            Ads.active = nil
            Ads.state = "idle"
            Ads.tag = nil
            Ads.elapsed = 0
        end
        if session.cancelled then return end
        if rewarded == true then
            if opts.onReward then opts.onReward() end
        else
            if opts.onFail then opts.onFail(reason or "未完整观看广告，未能获得奖励") end
        end
    end
    session.finish = finish

    local accepted, reqErr = Telemetry.showRewardVideoAd(opts.tag, function(result)
        local rewarded = type(result) == "table" and result.success == true
        if not rewarded then
            print("[Ads] closed without reward:", session.tag)
        end
        finish(rewarded, rewarded and nil or "需完整观看广告才能获得奖励")
    end, opts.payload)

    if not accepted then
        print("[Ads] request not accepted:", session.tag, tostring(reqErr))
        local msg = (type(reqErr) == "string" and reqErr:find("unavailable", 1, true))
            and "当前环境暂不支持广告"
            or "暂无合适广告，请稍后重试"
        finish(false, msg)
        return false
    end
    return true
end

function Ads.tick(dt)
    if not Ads.active then return end
    Ads.elapsed = Ads.elapsed + (dt or 0)
    if Ads.elapsed >= SHOW_TIMEOUT then
        local session = Ads.active
        print("[Ads] watchdog timeout:", session.tag, Ads.elapsed)
        if session and session.finish then
            Telemetry.restorePage()
            session.finish(false, "广告响应超时，请稍后重试")
        end
    end
end

return Ads
