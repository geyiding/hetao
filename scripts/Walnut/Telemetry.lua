-- GameGrowth (GameAlgo) telemetry & rewarded-ad wrapper using TapTap Maker built-in urhox-libs/GameAlgo (2.7.0-lua).
local okSdk, GameAlgo = pcall(require, "urhox-libs.GameAlgo")
if not okSdk or not GameAlgo then
    -- A missing optional SDK must not interrupt a payment or card settlement
    -- while resolving a method before safeCall can guard it.
    GameAlgo = {}
    print("[GameGrowth] urhox-libs.GameAlgo unavailable")
end

local T = {}

T.BASE_URL = "https://game-algo-sdk.dictapis.cn"
T.APP_VERSION = "1.0.0"
T.INTEGRATION_VERSION = 1
T.GAME_KEY = "ga_live_cca3b2b6865f13180f8c00f60abae1cfd3776ee39f27b100"

-- Registered GameGrowth rewarded-video ad placement IDs (CNY, active).
T.AD_PLACEMENTS = {
    finished_street_refresh = "gap_f21296a824584b92bedc0d7efec02f0c",
    arena_extra6            = "gap_9843102f4174422b97e0b667cf02055e",
    arena_fund1000          = "gap_33cf7b468d4b4f0aad569be7ff22121d",
    warehouse_sealed3       = "gap_6952f023a32c4d3981c4c735b7bc0335",
}

T.AD_PAGE_NAMES = {
    finished_street_refresh = "广告-成品街换货",
    arena_extra6            = "广告-竞技场加开",
    arena_fund1000          = "广告-竞技场补筹码",
    warehouse_sealed3       = "广告-领未开青皮",
}

local initialized_ = false
local attemptSeq_ = 0
local attemptRngSeeded_ = false
local curPage_ = nil
local curPhase_ = nil
local lastStateKey_ = nil
local activeAttempt_ = nil   -- current walnut opening attempt
local arenaAttempt_ = nil    -- current arena run attempt

local function safeCall(fn, ...)
    if not initialized_ or not GameAlgo or type(fn) ~= "function" then return false end
    local ok, a, b = pcall(fn, ...)
    if not ok then
        print("[GameGrowth] call error:", tostring(a))
        return false
    end
    return a, b
end

-- Headless-safe unique attempt ID generator (never calls bare os.time() without pcall).
function T.newAttemptId(prefix)
    if not attemptRngSeeded_ then
        attemptRngSeeded_ = true
        local okTime, ts = pcall(function()
            local sys = time and tonumber(time.systemTime) or nil
            if sys then return math.floor(sys * 1000) end
            return os.time()
        end)
        local addr = tonumber((tostring({}):match("0x(%x+)") or "0"), 16) or 0
        pcall(math.randomseed, math.floor(((okTime and tonumber(ts)) or 0) + addr))
    end
    attemptSeq_ = attemptSeq_ + 1
    local function randHex4()
        return string.format("%04x", math.random(0, 65535))
    end
    local addrTail = (tostring({}):match("(%x%x%x%x)$")) or "0000"
    return string.format("%s_%s%s%s_%d", prefix or "att", randHex4(), randHex4(), addrTail, attemptSeq_)
end

---@param isOldUser boolean|nil
function T.init(isOldUser)
    if initialized_ then return true end
    if not GameAlgo or type(GameAlgo.Init) ~= "function" then
        print("[GameGrowth] Init skipped: SDK module missing")
        return false
    end
    local opts = {
        baseUrl = T.BASE_URL,
        gameKey = T.GAME_KEY,
        appVersion = T.APP_VERSION,
        experimentIntegrationVersion = T.INTEGRATION_VERSION,
        isDebug = false,
        device = { runtime = "taptap_mini_game" },
    }
    if type(isOldUser) == "boolean" then
        opts.isOldUser = isOldUser
    end
    local ok, err = pcall(GameAlgo.Init, opts)
    if not ok then
        print("[GameGrowth] Init failed:", tostring(err))
        return false
    end
    initialized_ = true
    print("[GameGrowth] initialized (builtin 2.7.0-lua, integrationVersion=" .. tostring(T.INTEGRATION_VERSION) .. ")")
    return true
end

function T.isReady()
    return initialized_ and GameAlgo ~= nil
end

---@param pageName string
---@param phase? string
function T.setPage(pageName, phase)
    if not pageName or (pageName == curPage_ and phase == curPhase_) then return end
    curPage_, curPhase_ = pageName, phase
    if GameAlgo and type(GameAlgo.SetPage) == "function" then
        safeCall(GameAlgo.SetPage, pageName, phase and { phase = phase } or nil)
    end
end

function T.restorePage()
    if curPage_ and GameAlgo and type(GameAlgo.SetPage) == "function" then
        safeCall(GameAlgo.SetPage, curPage_, curPhase_ and { phase = curPhase_ } or nil)
    end
end

function T.setAdPage(tag)
    local name = T.AD_PAGE_NAMES[tag] or "激励广告"
    if GameAlgo and type(GameAlgo.SetPage) == "function" then
        safeCall(GameAlgo.SetPage, name, { phase = "monetization" })
    end
end

---@param s table
function T.syncSessionState(s)
    if not s or not GameAlgo or type(GameAlgo.SetSessionState) ~= "function" then return end
    local mode = s.business and "经营模式" or "竞技场"
    local opened = math.floor(s.opened or 0)
    local cash = math.floor(s.cash or 0)
    local bagN = #(s.bag or {})
    local key = mode .. "|" .. opened .. "|" .. cash .. "|" .. bagN
    if key == lastStateKey_ then return end
    lastStateKey_ = key
    safeCall(GameAlgo.SetSessionState, {
        mode = mode,
        opened = opened,
        cash = cash,
        bag_count = bagN,
    })
end

---@param milestoneType string
---@param milestonePoint string
---@param payload? table
function T.milestone(milestoneType, milestonePoint, payload)
    if not GameAlgo or type(GameAlgo.TrackMilestone) ~= "function" then return end
    local ok, err = safeCall(GameAlgo.TrackMilestone, milestoneType, milestonePoint, payload)
    if ok == false and err ~= nil and err ~= "duplicate milestone" then
        print("[GameGrowth] milestone error:", milestoneType, milestonePoint, tostring(err))
    end
end

---@param s table
---@param w table
---@param varietyName string
---@param guaranteeName string
function T.startWalnutOpen(s, w, varietyName, guaranteeName)
    if not s or not w then return end
    local attId = T.newAttemptId("open")
    local mode = s.business and "经营开果" or "竞技开果"
    local levelId = "variety_" .. tostring(w.type or 1)
    local levelNo = math.floor(s.opened or 1)
    activeAttempt_ = {
        id = attId,
        level_id = levelId,
        level_no = levelNo,
        mode = mode,
        variety = varietyName or "核桃",
        cost = math.floor(w.cost or 0),
        fruit = w,
    }
    safeCall(GameAlgo.TrackLevelStart, {
        level_attempt_id = attId,
        level_id = levelId,
        level_no = levelNo,
        mode = mode,
        variety = activeAttempt_.variety,
        cost = activeAttempt_.cost,
        guarantee = guaranteeName or "不保熟",
    })
end

---@param w table
---@param result string "win"|"lose"|"quit"
---@param payout number
---@param settleWay string
function T.endWalnutOpen(w, result, payout, settleWay)
    local att = activeAttempt_
    if not att then return end
    activeAttempt_ = nil
    local pay = math.floor(payout or 0)
    local cost = att.cost or 0
    local ribs = math.floor((w and w.ribs) or 2)
    safeCall(GameAlgo.TrackLevelEnd, {
        level_attempt_id = att.id,
        level_id = att.level_id,
        level_no = att.level_no,
        mode = att.mode,
        result = result,
        variety = att.variety,
        cost = cost,
        payout = pay,
        net_profit = pay - cost,
        settle_way = settleWay,
        ribs = ribs,
    })
end

function T.startArenaRun(startCash)
    local attId = T.newAttemptId("arena")
    arenaAttempt_ = {
        id = attId,
        cost = math.floor(startCash or 1000),
    }
    safeCall(GameAlgo.TrackLevelStart, {
        level_attempt_id = attId,
        level_id = "arena_run",
        level_no = 1,
        mode = "竞技场整局",
        cost = arenaAttempt_.cost,
    })
end

function T.endArenaRun(s, baseCapital)
    local att = arenaAttempt_
    if not att then
        att = { id = T.newAttemptId("arena"), cost = math.floor(baseCapital or 1000) }
        safeCall(GameAlgo.TrackLevelStart, {
            level_attempt_id = att.id,
            level_id = "arena_run",
            level_no = 1,
            mode = "竞技场整局",
            cost = att.cost,
        })
    end
    arenaAttempt_ = nil
    local cap = math.floor(baseCapital or att.cost or 1000)
    local finalAmt = math.floor((s and (s.final or s.cash)) or 0)
    local net = finalAmt - cap
    safeCall(GameAlgo.TrackLevelEnd, {
        level_attempt_id = att.id,
        level_id = "arena_run",
        level_no = 1,
        mode = "竞技场整局",
        result = net >= 0 and "win" or "lose",
        cost = cap,
        payout = finalAmt,
        net_profit = net,
        opened_count = math.floor((s and s.opened) or 0),
        pairs_count = math.floor((s and s.pairs) or 0),
    })
    T.flush()
end

function T.trackPair(s, pair, varietyName, actionName)
    if not pair then return end
    safeCall(GameAlgo.TrackEvent, "walnut_pair", {
        mode = (s and s.business) and "经营模式" or "竞技场",
        variety = varietyName or "核桃",
        grade = pair.grade or "顺手对",
        match_pct = tonumber(pair.matchPct) or 0,
        mult = tonumber(pair.mult) or 1,
        pair_value = math.floor(pair.value or 0),
        gain = math.floor(pair.gain or 0),
        action = actionName or "新配成对",
    })
end

function T.trackCareDailyDone(varietyName, styleName, totalPct, stageName, appraisedValue)
    safeCall(GameAlgo.TrackEvent, "walnut_care_daily_done", {
        variety = varietyName or "核桃",
        patina_style = styleName or "牛津红",
        total_progress = math.floor(totalPct or 0),
        stage_name = stageName or "走色",
        appraised_value = math.floor(appraisedValue or 0),
    })
end

-- Business-mode gold economy tracking (standard currency_summary, exempt from ordinary event quota).
function T.gainGold(s, amount, source)
    if not s or not s.business or not amount or amount <= 0 then return end
    if GameAlgo and type(GameAlgo.TrackCurrencyGain) == "function" then
        safeCall(GameAlgo.TrackCurrencyGain, "gold", math.floor(amount), source or "gameplay", math.floor(s.cash or 0))
    end
end

function T.spendGold(s, amount)
    if not s or not s.business or not amount or amount <= 0 then return end
    if GameAlgo and type(GameAlgo.TrackCurrencySpend) == "function" then
        safeCall(GameAlgo.TrackCurrencySpend, "gold", math.floor(amount), math.floor(s.cash or 0))
    end
end

-- Ad offer exposure (discrete UI entry points ONLY, never inside render/update loops).
function T.trackAdOffer(tag, scene)
    local placementId = T.AD_PLACEMENTS[tag]
    if not placementId or not GameAlgo or type(GameAlgo.TrackAdOffer) ~= "function" then return end
    safeCall(GameAlgo.TrackAdOffer, placementId, scene and { scene = scene } or nil)
end

-- Sole official Maker rewarded-video wrapper (replaces all raw sdk ad calls; auto-tracks ad_view & ad_fail).
---@param tag string
---@param callback fun(result: table|nil)
---@param payload? table
---@return boolean accepted
---@return string|nil err
function T.showRewardVideoAd(tag, callback, payload)
    local placementId = T.AD_PLACEMENTS[tag]
    if not placementId then
        return false, "未知广告位"
    end
    if not GameAlgo or type(GameAlgo.ShowRewardVideoAd) ~= "function" then
        return false, "当前环境暂不支持广告"
    end
    T.setAdPage(tag)
    local ok, accepted, err = pcall(GameAlgo.ShowRewardVideoAd, placementId, function(result)
        T.restorePage()
        if type(callback) == "function" then
            callback(result)
        end
        T.flush()
    end, payload)
    if not ok then
        T.restorePage()
        return false, tostring(accepted)
    end
    if accepted ~= true then
        T.restorePage()
    end
    return accepted == true, err
end

function T.flush()
    if GameAlgo and type(GameAlgo.Flush) == "function" then
        safeCall(GameAlgo.Flush)
    end
end

return T
