-- ============================================================================
-- scripts/Walnut/GameState.lua
-- 游戏全局状态机：资金/账本、果摊选果、开果案台流程、百宝阁仓库与精对收藏、本地存档
-- ============================================================================

local Data = require("Walnut.Data")

local GameState = {}

local SAVE_FILE = "walnut_demo_save_v1.json"

---@class PairedCollectionItem
---@field id integer
---@field walnutA Walnut
---@field walnutB Walnut
---@field eval PairEval
---@field createdAt integer

---@class ActiveOpeningSession
---@field walnuts Walnut[] 1颗(单补)或2颗(按对赌)
---@field currentIndex integer 当前正在处理的颗数 1 or 2
---@field totalCost integer 本次买青皮花费
---@field step string "carving"|"brushing"|"measured"|"drying"|"summary"
---@field cutProgress number 0..1 当前颗切皮进度
---@field brushProgress number 0..1 当前颗刷果进度
---@field dryProgress number 0..1 七日阴干动画进度
---@field dryDay integer 1..7
---@field dryCracked boolean[] 阴干是否开裂记录
---@field pairEval PairEval|nil 当买了一对且两颗都干透时的即时配对精算
---@field soldFlags boolean[] 每颗是否已处理（卖掉或入库）
---@field pairSettled boolean 成对是否已结算

---@class PlayerState
---@field money integer 当前资金
---@field totalSpent integer 累计投入青皮款
---@field totalEarned integer 累计变现收入
---@field totalOpened integer 累计开青皮颗数
---@field bestSingleValue integer 开出过的单果最高估价
---@field bestPairValue integer 配出过的精对最高估价
---@field mutantCount integer 开出异形(三棱及以上/连体)总数
---@field currentTab string "stall"|"bench"|"vault"
---@field selectedVarietyId string 当前所选品种
---@field stallBasket Walnut[] 当前果摊 6 颗青皮
---@field stallPickedIds integer[] 在果摊选中的青皮id（最多2颗）
---@field stallFocusId integer|nil 当前相面聚焦查看的青皮id
---@field opening ActiveOpeningSession|nil 正在案台处理的青皮会话
---@field vaultSingles Walnut[] 百宝阁单果仓库
---@field vaultPairs PairedCollectionItem[] 百宝阁精对珍藏
---@field vaultSelectedIds integer[] 百宝阁配对工坊选中的单果id（最多2颗）
---@field vaultSubTab string "singles"|"pairs"

---@type PlayerState
GameState.state = {
    money = 1200,
    totalSpent = 0,
    totalEarned = 0,
    totalOpened = 0,
    bestSingleValue = 0,
    bestPairValue = 0,
    mutantCount = 0,
    currentTab = "stall",
    selectedVarietyId = "sizuolou",
    stallBasket = {},
    stallPickedIds = {},
    stallFocusId = nil,
    opening = nil,
    vaultSingles = {},
    vaultPairs = {},
    vaultSelectedIds = {},
    vaultSubTab = "singles",
}

local nextPairId_ = 1

---@param seed? integer
function GameState.Init(seed)
    math.randomseed(seed or os.time())
    -- 预热几步随机数
    for _ = 1, 5 do math.random() end

    local loaded = GameState.Load()
    if not loaded then
        GameState.ResetAll()
    else
        -- 确保果摊有货
        if #GameState.state.stallBasket == 0 then
            GameState.RefreshBasket(GameState.state.selectedVarietyId, true)
        end
    end
end

function GameState.ResetAll()
    local s = GameState.state
    s.money = 1200
    s.totalSpent = 0
    s.totalEarned = 0
    s.totalOpened = 0
    s.bestSingleValue = 0
    s.bestPairValue = 0
    s.mutantCount = 0
    s.currentTab = "stall"
    s.selectedVarietyId = "sizuolou"
    s.opening = nil
    s.vaultSingles = {}
    s.vaultPairs = {}
    s.vaultSelectedIds = {}
    s.vaultSubTab = "singles"
    GameState.RefreshBasket("sizuolou", true)
    GameState.Save()
    print("[WalnutState] Fresh game initialized with ¥1200")
end

--- 破产典当补贴（试玩 Demo 友好，防止卡死）
function GameState.GrantBailout()
    GameState.state.money = GameState.state.money + 800
    GameState.Save()
    print("[WalnutState] Granted bailout +¥800, now ¥" .. tostring(GameState.state.money))
end

--- 切换品种或换一筐青皮
---@param varietyId string
---@param free? boolean
---@return boolean ok, string msg
function GameState.RefreshBasket(varietyId, free)
    local s = GameState.state
    local refreshCost = free and 0 or 10
    if refreshCost > 0 and s.money < refreshCost then
        return false, "资金不足，换筐需 ¥10 挑果茶水费"
    end
    if refreshCost > 0 then
        s.money = s.money - refreshCost
        s.totalSpent = s.totalSpent + refreshCost
    end
    s.selectedVarietyId = varietyId
    s.stallBasket = Data.GenerateStallBasket(varietyId)
    s.stallPickedIds = {}
    s.stallFocusId = s.stallBasket[1] and s.stallBasket[1].id or nil
    print(string.format("[WalnutState] Refreshed basket for %s (%d walnuts)", varietyId, #s.stallBasket))
    return true, "已上新 6 颗刚下树新鲜青皮！"
end

---@param id integer
---@return Walnut|nil
function GameState.FindStallWalnut(id)
    for _, w in ipairs(GameState.state.stallBasket) do
        if w.id == id then return w end
    end
    return nil
end

--- 切换果摊某颗青皮的选中状态（最多选2颗凑对）
---@param id integer
---@return boolean selected
function GameState.TogglePickStallWalnut(id)
    local s = GameState.state
    s.stallFocusId = id
    for i, pid in ipairs(s.stallPickedIds) do
        if pid == id then
            table.remove(s.stallPickedIds, i)
            return false
        end
    end
    if #s.stallPickedIds >= 2 then
        table.remove(s.stallPickedIds, 1)
    end
    table.insert(s.stallPickedIds, id)
    return true
end

--- 对当前聚焦的青皮执行相面动作
---@param toolKey string "color"|"caliper"|"shape"|"weight"
---@return Walnut|nil
function GameState.InspectFocusedStall(toolKey)
    local s = GameState.state
    if not s.stallFocusId then return nil end
    local w = GameState.FindStallWalnut(s.stallFocusId)
    if not w then return nil end
    w.clues.inspected[toolKey] = true
    return w
end

--- 付钱落刀：购买选中的 1~2 颗青皮进入开果案台
---@return boolean ok, string msg
function GameState.BuyAndStartOpening()
    local s = GameState.state
    if s.opening ~= nil then
        return false, "案台上还有未处理完的青皮，请先去【开果案台】处理完毕！"
    end
    if #s.stallPickedIds == 0 then
        -- 若没勾选但有聚焦，自动买聚焦的那一颗
        if s.stallFocusId then
            table.insert(s.stallPickedIds, s.stallFocusId)
        else
            return false, "请先在果摊选中 1 颗或 2 颗青皮核桃"
        end
    end

    ---@type Walnut[]
    local bought = {}
    local totalCost = 0
    for _, pid in ipairs(s.stallPickedIds) do
        local w = GameState.FindStallWalnut(pid)
        if w then
            table.insert(bought, w)
            totalCost = totalCost + w.buyPrice
        end
    end
    if #bought == 0 then
        return false, "未找到选中的青皮"
    end
    if s.money < totalCost then
        return false, string.format("本金不足！需 ¥%d，当前仅 ¥%d（可卖仓库核桃或领体验补贴）", totalCost, s.money)
    end

    s.money = s.money - totalCost
    s.totalSpent = s.totalSpent + totalCost

    -- 从果摊移除已买的青皮并补货
    for _, bw in ipairs(bought) do
        bw.stage = "carving"
        for idx, sw in ipairs(s.stallBasket) do
            if sw.id == bw.id then
                s.stallBasket[idx] = Data.GenerateGreenWalnut(s.selectedVarietyId)
                break
            end
        end
    end
    s.stallPickedIds = {}
    s.stallFocusId = s.stallBasket[1] and s.stallBasket[1].id or nil

    local soldFlags = {}
    local dryCracked = {}
    for i = 1, #bought do
        soldFlags[i] = false
        dryCracked[i] = false
    end

    s.opening = {
        walnuts = bought,
        currentIndex = 1,
        totalCost = totalCost,
        step = "carving",
        cutProgress = 0.0,
        brushProgress = 0.0,
        dryProgress = 0.0,
        dryDay = 0,
        dryCracked = dryCracked,
        pairEval = nil,
        soldFlags = soldFlags,
        pairSettled = false,
    }
    s.currentTab = "bench"
    GameState.Save()
    print(string.format("[WalnutState] Bought %d walnut(s) for ¥%d -> bench carving", #bought, totalCost))
    return true, string.format("已付款 ¥%d！落刀无悔，开始切青皮！", totalCost)
end

--- 当前案台正在操作的单颗核桃
---@return Walnut|nil
function GameState.GetActiveWalnut()
    local op = GameState.state.opening
    if not op then return nil end
    return op.walnuts[op.currentIndex]
end

--- 切完当前这颗青皮，进入刷果
function GameState.CompleteCarvingCurrent()
    local op = GameState.state.opening
    if not op then return end
    op.cutProgress = 1.0
    local w = op.walnuts[op.currentIndex]
    if w then w.stage = "brushing" end
    op.step = "brushing"
    op.brushProgress = 0.0
    print(string.format("[WalnutState] Carved walnut #%d (%s)", op.currentIndex, w and w.varietyName or ""))
end

--- 刷净当前这颗核桃，进入湿尺卡尺测量
function GameState.CompleteBrushingCurrent()
    local op = GameState.state.opening
    if not op then return end
    op.brushProgress = 1.0
    local w = op.walnuts[op.currentIndex]
    if w then w.stage = "measured" end
    op.step = "measured"
    print(string.format("[WalnutState] Brushed walnut #%d: wet=%.1fmm ribs=%d defects=%d",
        op.currentIndex, w.wetEdge, w.ribs, #w.defects))
end

--- 从湿尺测量进入下一颗（若买了一对）或统一入袋七日阴干
---@return string nextStep
function GameState.AdvanceAfterMeasure()
    local op = GameState.state.opening
    if not op then return "none" end
    if op.currentIndex < #op.walnuts then
        op.currentIndex = op.currentIndex + 1
        op.step = "carving"
        op.cutProgress = 0.0
        op.brushProgress = 0.0
        return "carving_next"
    else
        op.step = "drying"
        op.dryProgress = 0.0
        op.dryDay = 1
        return "drying"
    end
end

--- 完成七日阴干结算（缩尺、掉称、开裂检定、统计记录、配对精算）
---@return boolean anyCracked
function GameState.FinalizeDryingSession()
    local s = GameState.state
    local op = s.opening
    if not op then return false end

    local anyCracked = false
    for i, w in ipairs(op.walnuts) do
        local cracked = Data.FinishDrying(w)
        op.dryCracked[i] = cracked
        if cracked then anyCracked = true end
        s.totalOpened = s.totalOpened + 1
        if w.estimatedValue > s.bestSingleValue then
            s.bestSingleValue = w.estimatedValue
        end
        if w.ribs >= 3 then
            s.mutantCount = s.mutantCount + 1
        end
    end

    if #op.walnuts == 2 then
        op.pairEval = Data.EvaluatePair(op.walnuts[1], op.walnuts[2])
        if op.pairEval.canPair and op.pairEval.pairValue > s.bestPairValue then
            s.bestPairValue = op.pairEval.pairValue
        end
    end

    op.dryProgress = 1.0
    op.dryDay = 7
    op.step = "summary"
    GameState.Save()
    print(string.format("[WalnutState] Drying finished. anyCracked=%s, pairCan=%s",
        tostring(anyCracked), tostring(op.pairEval and op.pairEval.canPair or false)))
    return anyCracked
end

--- 案台结算：直接把整批卖给核商（若是有效精对按配对价卖！）
---@return integer revenue
function GameState.SellSessionAll()
    local s = GameState.state
    local op = s.opening
    if not op then return 0 end

    local revenue = 0
    if #op.walnuts == 2 and op.pairEval and op.pairEval.canPair then
        revenue = op.pairEval.pairValue
    else
        for i, w in ipairs(op.walnuts) do
            if not op.soldFlags[i] then
                revenue = revenue + w.estimatedValue
            end
        end
    end

    s.money = s.money + revenue
    s.totalEarned = s.totalEarned + revenue
    s.opening = nil
    s.currentTab = "stall"
    GameState.Save()
    print(string.format("[WalnutState] Sold session for ¥%d, balance ¥%d", revenue, s.money))
    return revenue
end

--- 案台结算：单只收入百宝阁（或者有效成对直接存进精对珍藏）
---@param asPair boolean 如果成对，是否以精对形态收藏
---@return string msg
function GameState.StoreSessionToVault(asPair)
    local s = GameState.state
    local op = s.opening
    if not op then return "" end

    if asPair and #op.walnuts == 2 and op.pairEval and op.pairEval.canPair then
        nextPairId_ = nextPairId_ + 1
        table.insert(s.vaultPairs, 1, {
            id = nextPairId_,
            walnutA = op.walnuts[1],
            walnutB = op.walnuts[2],
            eval = op.pairEval,
            createdAt = os.time(),
        })
        s.opening = nil
        s.currentTab = "vault"
        s.vaultSubTab = "pairs"
        GameState.Save()
        return "已作为精对珍品存入【百宝阁】！"
    else
        local count = 0
        for i, w in ipairs(op.walnuts) do
            if not op.soldFlags[i] then
                table.insert(s.vaultSingles, 1, w)
                count = count + 1
            end
        end
        s.opening = nil
        s.currentTab = "vault"
        s.vaultSubTab = "singles"
        GameState.Save()
        return string.format("已将 %d 颗单果收入【百宝阁】，可随时找“媳妇”配精对！", count)
    end
end

--- 案台结算：拆开处理单颗（卖掉烂果、留下好单果入库！）
---@param index integer 1 or 2
---@param action string "sell"|"store"
---@return string msg, boolean sessionClosed
function GameState.SettleSessionOne(index, action)
    local s = GameState.state
    local op = s.opening
    if not op or not op.walnuts[index] or op.soldFlags[index] then
        return "", false
    end
    local w = op.walnuts[index]
    op.soldFlags[index] = true
    local msg = ""
    if action == "sell" then
        s.money = s.money + w.estimatedValue
        s.totalEarned = s.totalEarned + w.estimatedValue
        msg = string.format("第 %d 颗已变现 ¥%d", index, w.estimatedValue)
    else
        table.insert(s.vaultSingles, 1, w)
        msg = string.format("第 %d 颗已收入百宝阁待配对", index)
    end

    -- 检查是否全部处理完毕
    local allDone = true
    for i = 1, #op.walnuts do
        if not op.soldFlags[i] then allDone = false end
    end
    if allDone then
        s.opening = nil
    end
    GameState.Save()
    return msg, allDone
end

-- ============================================================================
-- 百宝阁：单果仓库 & 自由配对工坊
-- ============================================================================

---@param id integer
---@return Walnut|nil, integer|nil
function GameState.FindVaultSingle(id)
    for i, w in ipairs(GameState.state.vaultSingles) do
        if w.id == id then return w, i end
    end
    return nil, nil
end

---@param id integer
function GameState.ToggleVaultSelect(id)
    local sel = GameState.state.vaultSelectedIds
    for i, sid in ipairs(sel) do
        if sid == id then
            table.remove(sel, i)
            return
        end
    end
    if #sel >= 2 then
        table.remove(sel, 1)
    end
    table.insert(sel, id)
end

---@return PairEval|nil, Walnut|nil, Walnut|nil
function GameState.GetVaultPairPreview()
    local sel = GameState.state.vaultSelectedIds
    if #sel ~= 2 then return nil, nil, nil end
    local a = GameState.FindVaultSingle(sel[1])
    local b = GameState.FindVaultSingle(sel[2])
    if not a or not b then return nil, nil, nil end
    return Data.EvaluatePair(a, b), a, b
end

--- 将百宝阁选中的 2 颗单果正式结成精对
---@return boolean ok, string msg, PairedCollectionItem|nil
function GameState.ConfirmVaultPair()
    local eval, a, b = GameState.GetVaultPairPreview()
    if not eval or not a or not b then
        return false, "请先选择两颗单果核桃", nil
    end
    if not eval.canPair then
        return false, eval.grade .. "：" .. eval.summary, nil
    end

    local s = GameState.state
    -- 从单果库移除
    local _, ia = GameState.FindVaultSingle(a.id)
    if ia then table.remove(s.vaultSingles, ia) end
    local _, ib = GameState.FindVaultSingle(b.id)
    if ib then table.remove(s.vaultSingles, ib) end
    s.vaultSelectedIds = {}

    nextPairId_ = nextPairId_ + 1
    ---@type PairedCollectionItem
    local item = {
        id = nextPairId_,
        walnutA = a,
        walnutB = b,
        eval = eval,
        createdAt = os.time(),
    }
    table.insert(s.vaultPairs, 1, item)
    if eval.pairValue > s.bestPairValue then
        s.bestPairValue = eval.pairValue
    end
    s.vaultSubTab = "pairs"
    GameState.Save()
    return true, string.format("配对成功！%s，估值飙升至 ¥%d（×%.1f倍）！", eval.grade, eval.pairValue, eval.multiplier), item
end

--- 卖出一颗仓库单果
---@param id integer
---@return integer revenue
function GameState.SellVaultSingle(id)
    local w, idx = GameState.FindVaultSingle(id)
    if not w or not idx then return 0 end
    local s = GameState.state
    table.remove(s.vaultSingles, idx)
    for i, sid in ipairs(s.vaultSelectedIds) do
        if sid == id then
            table.remove(s.vaultSelectedIds, i)
            break
        end
    end
    s.money = s.money + w.estimatedValue
    s.totalEarned = s.totalEarned + w.estimatedValue
    GameState.Save()
    return w.estimatedValue
end

--- 卖出一对精对珍藏
---@param pairId integer
---@return integer revenue
function GameState.SellVaultPair(pairId)
    local s = GameState.state
    for i, item in ipairs(s.vaultPairs) do
        if item.id == pairId then
            local val = item.eval.pairValue
            table.remove(s.vaultPairs, i)
            s.money = s.money + val
            s.totalEarned = s.totalEarned + val
            GameState.Save()
            return val
        end
    end
    return 0
end

--- 拆开一对精对，退回单果库（万一后面开到更绝配的！）
---@param pairId integer
function GameState.SplitVaultPair(pairId)
    local s = GameState.state
    for i, item in ipairs(s.vaultPairs) do
        if item.id == pairId then
            table.remove(s.vaultPairs, i)
            table.insert(s.vaultSingles, 1, item.walnutA)
            table.insert(s.vaultSingles, 1, item.walnutB)
            s.vaultSubTab = "singles"
            GameState.Save()
            return true
        end
    end
    return false
end

-- ============================================================================
-- 本地 JSON 存档（仅存核心资产与仓库）
-- ============================================================================

function GameState.Save()
    pcall(function()
        local s = GameState.state
        local payload = {
            money = s.money,
            totalSpent = s.totalSpent,
            totalEarned = s.totalEarned,
            totalOpened = s.totalOpened,
            bestSingleValue = s.bestSingleValue,
            bestPairValue = s.bestPairValue,
            mutantCount = s.mutantCount,
            selectedVarietyId = s.selectedVarietyId,
            vaultSingles = s.vaultSingles,
            vaultPairs = s.vaultPairs,
            nextPairId = nextPairId_,
        }
        local file = File(SAVE_FILE, FILE_WRITE)
        if file and file:IsOpen() then
            file:WriteString(cjson.encode(payload))
            file:Close()
        end
    end)
end

---@return boolean
function GameState.Load()
    local ok = false
    pcall(function()
        if not fileSystem:FileExists(SAVE_FILE) then return end
        local file = File(SAVE_FILE, FILE_READ)
        if not file or not file:IsOpen() then return end
        local raw = file:ReadString()
        file:Close()
        local decoded = cjson.decode(raw)
        if type(decoded) ~= "table" or type(decoded.money) ~= "number" then return end

        local s = GameState.state
        s.money = math.floor(decoded.money)
        s.totalSpent = math.floor(decoded.totalSpent or 0)
        s.totalEarned = math.floor(decoded.totalEarned or 0)
        s.totalOpened = math.floor(decoded.totalOpened or 0)
        s.bestSingleValue = math.floor(decoded.bestSingleValue or 0)
        s.bestPairValue = math.floor(decoded.bestPairValue or 0)
        s.mutantCount = math.floor(decoded.mutantCount or 0)
        s.selectedVarietyId = decoded.selectedVarietyId or "sizuolou"
        s.vaultSingles = type(decoded.vaultSingles) == "table" and decoded.vaultSingles or {}
        s.vaultPairs = type(decoded.vaultPairs) == "table" and decoded.vaultPairs or {}
        nextPairId_ = math.floor(decoded.nextPairId or 10)
        ok = true
        print("[WalnutState] Loaded save: money=¥" .. tostring(s.money) .. ", singles=" .. tostring(#s.vaultSingles))
    end)
    return ok
end

return GameState
