-- The competition has its own scoreboard and lot line-up. Global navigation
-- is shared with the business, while these controls stay inside the match.
local P=require("Walnut/Renderer")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local Ads=require("Walnut/Ads")
local A={}
local text,btn,gold,white=P.text,P.button,P.gold,P.white
local function flag(x,y,w,h)
    P.polygon({x,y,x+w,y,x+w-7,y+h-5,x+w/2,y+h,x+7,y+h-5},0x86241D,249)
    P.line(x+6,y+h-8,x+w/2,y+h-3,gold,1,215)
    P.line(x+w/2,y+h-3,x+w-6,y+h-8,gold,1,215)
end
function A.header(app)
    local s=app.s
    P.fade(0,0,390,179,0x071020,242,0)
    flag(11,0,156,49)
    text(89,22,"竞技场 · 比赛中",18,gold,nil,"serif",134,255,true)
    P.hit("raceMenu",11,0,156,48,"arenaHub")
    if s.stage~="market" then
        text(222,24,"第 "..s.opened.." 颗",15,white,nil,"bold",87,255,true)
        return
    end
    P.icon("settings",196,24,gold) P.hit("settings",174,4,43,40)
    P.circle(243,24,11,gold,190,1)
    text(243,23,"?",16,gold,nil,"bold") P.hit("help",222,4,43,40)
    if app.page~="market" then
        btn("backRace",12,53,116,39,"返回赛台","lacquer","market")
        text(194,73,app.page=="shop" and "配对区" or "本局藏品",18,white,nil,"serif")
        btn("exit",267,53,111,39,"结账离场","ink")
        return
    end
    local p=G.total(s)-G.baseCapital(s)
    local roll=app.cashRoll
    local pulse=roll and math.sin(math.min(1,roll.t/roll.dur)*math.pi) or 0
    local shownCash=math.floor((app.cashDisplay or s.cash)+.5)
    local cashCol=pulse>0 and (roll.dir>0 and 0xA8FFD4 or 0xFF9688) or white
    P.fill(10,55,370,63,0x071624,225,7)
    text(67,70,"可用本金",13,P.soft)
    text(67,94,P.money(shownCash),math.floor(21+2.5*pulse+.5),cashCol,nil,"bold",104)
    P.line(126,64,126,107,0xDDB675,1,98)
    text(192,70,"预计净盈利",13,P.soft)
    text(192,94,P.signed(p),22,p>=0 and P.jade or P.red,nil,"bold",116)
    btn("exit",261,65,110,41,"结账离场","gold")
    local lim=G.limit(s)
    text(14,137,"已开 "..s.opened.." / "..lim,14,gold,"l","bold",95,255,true)
    local step=264/lim
    local bw=math.max(4,step-4)
    for i=1,lim do
        local x=111+(i-1)*step
        P.fill(x,132,bw,9,0x160E09,238,2)
        P.fill(x+1,133,math.max(2,bw-2),7,i<=s.opened and 0xF4BC5B or 0x435776,255,2)
    end
end
function A.draw(app,base,act)
    local s=app.s
    local w=s.stock[s.selected]
    if w then
        for i,f in ipairs(s.stock) do
            local x=(i-1)*130+65
            local selected=s.selected==i
            local y=base-159
            if selected then P.glow(x,base-53,76,0xFEC34A,47) end
            local gTag=D.guaranteeInfo(f).short
            text(x,y,D.varieties[f.type].short.."·"..gTag,selected and 16 or 13,selected and gold or white,nil,"bold",120,255,true)
            P.hit(selected and "fruit" or "pick"..i,x-62,y+12,124,123,selected and "fruit" or "choice",i)
            P.plaque(x-48,base-20,96,32,selected and "gold" or "ink",6)
            text(x,base-5,"¥ "..P.money(f.cost),17,selected and 0x462006 or white,nil,"bold",83)
            P.hit("choice"..i,x-57,base-24,114,41,"choice",i)
        end
    end
    local y=base+31
    P.fade(0,y-8,390,47,0x081225,0,244)
    P.fill(0,y+39,390,app.h-y-39,0x081225,244)
    btn("bag",15,y,173,39,"本局藏品  "..#s.bag,"ink")
    btn("shop",201,y,173,39,"配对区  "..#s.shop,"ink")
    local space=act-y-39
    local busy=Ads.busy()
    if not w then
        local lim=G.limit(s)
        local extraLeft=G.adExtraLeft(s)
        text(195,y+39+space*.26,lim.." 颗已开完",28,gold,nil,"brush")
        if extraLeft>0 then
            text(195,y+39+space*.58,string.format("看广告可再开 6 颗冲榜（本局剩 %d/%d 次），或折现离场",extraLeft,G.MAX_AD_EXTRA),14,white,nil,nil,362)
            btn("adArenaExtra",14,act,206,55,Ads.label(string.format("广告再开6颗 (%d/%d)",extraLeft,G.MAX_AD_EXTRA)),busy and "dull" or "jade","adArenaExtra",nil,14.5)
            btn("finalExit",228,act,148,55,"折现 ¥"..P.money(G.total(s)),busy and "dull" or "lacquer","exit",nil,15.5)
        else
            text(195,y+39+space*.58,"本局加开次数已用完（限 "..G.MAX_AD_EXTRA.." 次），请折现离场结算",14,white,nil,nil,354)
            btn("finalExit",44,act,302,55,"结账折现   ¥"..P.money(G.total(s)),"lacquer","exit",nil,16.5)
        end
        return
    end
    text(195,y+39+space*.15,D.title(w),24,white,nil,"brush",340)
    text(195,y+39+space*.39,string.format("%.1f mm   ·   %d g",w.outer,w.grams),14.5,gold,nil,"bold",340)
    P.huskTagCloud(D.huskTags(w),y+39+space*.74,364,true)
    local fundLeft=G.adFundLeft(s)
    if w.cost<=s.cash then
        btn("shuffle",14,act,117,54,s.rerolled and "已换过" or "换一组 25",not s.rerolled and s.cash>=85 and "dark" or "dull")
        btn("buy",142,act,233,54,"开第 "..(s.opened+1).." 颗   ¥"..P.money(w.cost),"lacquer")
    elseif G.canBuy(s) then
        -- Selected lot exceeds remaining chips while a cheaper lot exists: let player pick cheaper or watch ad (if quota remains).
        if fundLeft>0 then
            btn("cheaper",14,act,117,54,"选能买的","ink",nil,nil,16)
            btn("adArenaFund",142,act,233,54,Ads.label(string.format("广告领1000筹码 (%d/%d)",fundLeft,G.MAX_AD_FUND)),busy and "dull" or "jade","adArenaFund",nil,14.5)
        else
            btn("cheaper",14,act,174,54,"选能买的","jade",nil,nil,16)
            if #s.bag>0 then
                btn("sellLots",198,act,177,54,"卖藏品补筹码","dark","bag",nil,15)
            else
                btn("adArenaFund",198,act,177,54,"领筹码已用完 (0/"..G.MAX_AD_FUND..")","dull","adArenaFund",nil,13.5)
            end
        end
    else
        -- Arena chips cannot afford any lot on table: offer rewarded ad (if quota remains) alongside sell/exit.
        if fundLeft>0 then
            btn("adArenaFund",14,act,224,54,Ads.label(string.format("广告领1000筹码 (%d/%d)",fundLeft,G.MAX_AD_FUND)),busy and "dull" or "jade","adArenaFund",nil,14.5)
            if #s.bag>0 then
                btn("sellLots",246,act,130,54,"卖藏品","dark","bag",nil,16)
            else
                btn("shortExit",246,act,130,54,"结账离场","lacquer","exit",nil,16)
            end
        elseif #s.bag>0 then
            btn("sellLots",14,act,175,54,"卖藏品补筹码","jade","bag",nil,15.5)
            btn("shortExit",200,act,175,54,"结账离场","lacquer","exit",nil,15.5)
        else
            btn("shortExit",44,act,302,54,"筹码不足 · 结账离场","lacquer","exit",nil,16)
        end
    end
end
return A
