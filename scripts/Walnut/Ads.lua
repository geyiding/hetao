-- Unified rewarded-video ad manager using sdk.RewardedVideoAd.
-- Enforces single in-flight lock, one-shot settlement, isEnded==true-only reward,
-- timeout watchdog recovery, and clean listener disposal.
local Ads={}

Ads.state="idle" -- "idle" | "loading" | "showing"
Ads.tag=nil
Ads.elapsed=0
Ads.active=nil

local LOAD_TIMEOUT=15.0
local SHOW_TIMEOUT=90.0

function Ads.busy()
    return Ads.state~="idle"
end

function Ads.label(defaultText)
    if Ads.state=="loading" then return "广告加载中..." end
    if Ads.state=="showing" then return "广告播放中..." end
    return defaultText
end

local function safeDestroy(ad)
    if not ad then return end
    pcall(function()
        ad:offClose()
        ad:offError()
        ad:destroy()
    end)
end

function Ads.dispose()
    if Ads.active then
        Ads.active.cancelled=true
        Ads.active=nil
    end
    Ads.state="idle"
    Ads.tag=nil
    Ads.elapsed=0
    if sdk and sdk.RewardedVideoAd then
        safeDestroy(sdk.RewardedVideoAd)
    end
end

---@param opts { tag: string, onReward: fun(), onFail?: fun(msg: string) }
---@return boolean
function Ads.watch(opts)
    if Ads.busy() then
        return false
    end
    local ad=sdk and sdk.RewardedVideoAd
    if not ad then
        if opts.onFail then opts.onFail("当前环境暂不支持广告") end
        return false
    end

    local session={
        tag=opts.tag,
        completed=false,
        cancelled=false,
        ad=ad,
    }
    Ads.active=session
    Ads.state="loading"
    Ads.tag=opts.tag
    Ads.elapsed=0

    local function finish(isEnded,reason)
        if session.completed then return end
        session.completed=true
        if Ads.active==session then
            Ads.active=nil
            Ads.state="idle"
            Ads.tag=nil
            Ads.elapsed=0
        end
        safeDestroy(ad)
        if session.cancelled then return end
        if isEnded==true then
            if opts.onReward then opts.onReward() end
        else
            if opts.onFail then opts.onFail(reason or "未完整观看广告，未能获得奖励") end
        end
    end
    session.finish=finish

    ad:onClose(function(result)
        local ended=type(result)=="table" and result.isEnded==true
        if not ended then
            print("[Ads] closed before completion:", session.tag)
        end
        finish(ended, ended and nil or "需完整观看广告才能获得奖励")
    end)

    ad:onError(function(err)
        local code=type(err)=="table" and err.code or -1
        local msg=type(err)=="table" and err.message or "unknown"
        print("[Ads] error:", session.tag, code, msg)
        finish(false,"广告加载失败，请稍后重试")
    end)

    local ok,callErr=pcall(function()
        ad:load(function(result)
            if session.completed or session.cancelled then return end
            if type(result)=="table" and result.success==true then
                Ads.state="showing"
                Ads.elapsed=0
                local showOk,showErr=pcall(function() ad:show() end)
                if not showOk then
                    print("[Ads] show exception:", session.tag, showErr)
                    finish(false,"广告展示失败，请稍后重试")
                end
            else
                local code=type(result)=="table" and result.code or -1
                local msg=type(result)=="table" and result.message or "load failed"
                print("[Ads] load failed:", session.tag, code, msg)
                finish(false,"暂无合适广告，请稍后重试")
            end
        end)
    end)
    if not ok then
        print("[Ads] load exception:", session.tag, callErr)
        finish(false,"广告暂不可用，请稍后重试")
        return false
    end
    return true
end

function Ads.tick(dt)
    if not Ads.active then return end
    Ads.elapsed=Ads.elapsed+(dt or 0)
    local limit=Ads.state=="loading" and LOAD_TIMEOUT or SHOW_TIMEOUT
    if Ads.elapsed>=limit then
        local session=Ads.active
        print("[Ads] watchdog timeout:", session.tag, Ads.state, Ads.elapsed)
        if session and session.finish then
            session.finish(false,"广告响应超时，请稍后重试")
        end
    end
end

return Ads
