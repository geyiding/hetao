local Care=require("Walnut/Care")
local P=require("Walnut/Renderer")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local Notes=require("Walnut/UpdateNotes")
local M={}
local Drawers=require("Walnut/Drawers")
local Store=require("Walnut/Store")
local Ads=require("Walnut/Ads")
local text,btn,white,gold,soft,jade,red=P.text,P.button,P.white,P.gold,P.soft,P.jade,P.red
local function line(y,s,col,size)
    text(195,y,s,size or 15,col or white,nil,nil,304)
end
local function box(app,title,height,close,yOverride)
    local y=yOverride or math.floor((app.h-height)*.5)
    P.fill(0,0,390,app.h,0x080C0C,132)
    P.plaque(17,y,356,height,"board",15)
    text(195,y+39,title,30,gold,nil,"brush",249)
    if close~=false then
        P.circle(342,y+31,15,gold,145,1)
        P.line(336,y+25,348,y+37,gold,1.5)
        P.line(336,y+37,348,y+25,gold,1.5)
        P.hit("close",320,y+9,45,45)
    end
    P.rule(y+69,300)
    return y
end
M.RENAME_INPUT={x=39,dy=118,w=312,h=44}
function M.renameBoxY(app)
    return math.max(24,math.floor(((app.h or 844)-336)*.42))
end
local function profit(n)
    return n~=nil and P.signed(n) or "暂无"
end
local function rank(app)
    local y=box(app,"竞技盈利榜",560)
    local board,tab=app.rank,app.boardTab
    local online=tab~="local"
    for i,v in ipairs({{"daily","当日盈利"},{"total","总盈利"},{"local","我的战绩"}}) do
        btn(v[1],37+(i-1)*108,y+84,100,40,v[2],tab==v[1] and "jade" or "dark",nil,nil,15)
    end
    local rows=online and board.rows or app.store.data.history
    local maxPage=math.max(1,math.ceil(#rows/5))
    app.boardPage=math.min(app.boardPage,maxPage)
    local start=(app.boardPage-1)*5
    line(y+150,tab=="daily" and "今日最高单局净盈利  ·  北京时间零点换榜" or
        online and "历史最高单局净盈利  ·  每人只取一局" or "最近十局 · 净利已扣追加本金，旧局显示离场额",soft,13)
    if #rows==0 then
        text(195,y+246,online and board.busy and "正在查榜" or online and "暂无云端成绩" or "还没有离场记录",22,white,nil,"serif")
        line(y+284,online and board.status or "去竞技场开一局，离场后记入战绩",soft)
        if online then btn("retryRank",118,y+327,154,42,"刷新榜单",board.busy and "dull" or "jade") end
    else
        for i=1,5 do
            local row=rows[i+start]
            if row then
                local ry=y+168+(i-1)*45
                if row.me then P.fill(34,ry,322,43,0x2E6757,145,4) end
                text(52,ry+22,i+start,17,gold,nil,"bold")
                local desc=online and ((row.me and row.name~="我") and (row.name.." (我)") or row.name) or ("开 "..row.count.." 颗    配 "..row.pairs.." 对")
                text(79,ry+22,desc,15,row.me and jade or white,"l",nil,141)
                local net=online and row.score or row.profit
                text(337,ry+22,net and profit(net) or "离场 "..P.money(row.score),17,net and net<0 and red or gold,"r","bold",112)
                P.line(40,ry+44,350,ry+44,gold,1,45)
            end
        end
        if maxPage>1 then
            if app.boardPage>1 then P.arrow("prev",84,y+420,"boardPrev") end
            if app.boardPage<maxPage then P.arrow("next",306,y+420,"boardNext") end
        end
        text(195,y+420,app.boardPage.." / "..maxPage,14,soft)
    end
    P.rule(y+449,298)
    line(y+475,(tab=="daily" and "今日最佳  " or "历史最佳  ")..profit(board:best(tab=="daily" and tab or "total"))..
        (online and board.mine and ("    云榜第 "..board.mine.." 名") or ""),gold,17)
    if online and board.failed and #rows>0 then btn("retryRank",111,y+502,168,39,"同步失败，重试","dark")
    else line(y+519,"日榜第一名获得 1 张配对卡",jade,15) end
end
local function arena(app)
    local h=app.h
    local d,s=app.store.data,app.store.data.run
    P.fade(0,0,390,136,0x060F20,187,0)
    btn("close",14,15,74,38,"返回","ink")
    text(195,89,"核桃竞技场",39,gold,nil,"brush",312,255,true)
    text(195,131,"千金入场    ·    十二颗定胜负",16,white,nil,"serif",342,255,true)
    local y=h*.405
    local gap=(h-y-91)/7.6
    P.fade(0,y-50,390,98,0x070E1C,0,211)
    P.fill(0,y+48,390,h-y-48,0x070E1C,211)
    P.plaque(26,y,338,gap*1.88,"board",13)
    for j,tab in ipairs({"daily","total"}) do
        local x=j==1 and 111 or 279
        text(x,y+gap*.52,j==1 and "今日最佳" or "历史最佳",15,soft)
        text(x,y+gap*1.24,profit(app.rank:best(tab)),24,gold,nil,"bold",140)
    end
    P.line(195,y+10,195,y+gap*1.88-10,gold,1,84)
    line(y+gap*2.68,"每天不限场次，只取最高单局净盈利",white)
    line(y+gap*3.47,"系统配发 1,000 筹码，离场仅记战绩，不进经营余额",soft)
    P.rule(y+gap*4.15,317)
    line(y+gap*4.99,"日榜第一名   奖励配对卡 × 1",gold,19)
    line(y+gap*5.80,"北京时间零点换榜，次日联网自动核发",soft,14)
    line(y+gap*6.92,d.started and ("未完场次   已开 "..s.opened.." 颗    余额 "..P.money(s.cash)) or
        (app.store.uid=="guest" and "本地试玩仅记录本机战绩" or app.rank.status),jade,14)
    btn("rank",19,h-83,125,54,"看榜单","ink")
    btn("enter",156,h-83,215,54,d.started and "继续本局" or "免费参赛","lacquer")
end
local function cards(app)
    local d=app.store.data
    local count=Store.cardCount(d)
    local y=box(app,"配对卡",502)
    line(y+101,"持有 "..count.." 张    ·    日榜第一名次日获得",gold,16)
    line(y+132,"按估价从高到低排序，选一颗生成绝配成对",soft,13.5)
    local picks={}
    for i,w in ipairs(d.business.bag) do
        if G.canCard(w) then
            local live=Care.appraise(w)
            local cp=G.cardPair(w)
            local pairedVal=cp and Care.appraise(cp) or live
            picks[#picks+1]={idx=i,w=w,price=live,paired=pairedVal}
        end
    end
    table.sort(picks,function(a,b)
        if a.price~=b.price then return a.price>b.price end
        if a.paired~=b.paired then return a.paired>b.paired end
        return a.idx<b.idx
    end)
    if d.pending then
        line(y+236,"上次的配对正在核实",white,19)
        line(y+276,app.rank.status,soft)
        btn("retryCards",91,y+355,208,47,"重新核对",app.rank.busy and "dull" or "jade")
    elseif count==0 or #picks==0 then
        line(y+239,count==0 and "还没有配对卡" or "暂无可配对的非零价单只",white,21)
        line(y+275,count==0 and "竞技场每天都能参加，不限次数" or "剥完刷净后选择「存入仓库」",soft)
        btn("arena",49,y+359,140,48,"去竞技场","lacquer")
        btn("retryCards",200,y+359,141,48,"核对奖励",app.rank.busy and "dull" or "ink")
        line(y+446,app.rank.status,soft,13)
    else
        local pages=math.ceil(#picks/4)
        app.cardPage=math.min(app.cardPage or 1,pages)
        for j=1,4 do
            local entry=picks[(app.cardPage-1)*4+j]
            if entry then
                local idx,w=entry.idx,entry.w
                local t=y+157+(j-1)*66
                P.plaque(34,t,322,58,"ink")
                text(46,t+17,D.title(w).."  "..D.grade(w),14.5,gold,"l","bold",186)
                text(330,t+17,"¥"..P.money(entry.price),15.5,0xFFF0A6,"r","bold",92)
                text(46,t+40,string.format("边%.1f  肚%.1f  高%.1fmm",w.edge,w.belly,w.height),12,white,"l",nil,174)
                text(330,t+40,"成对 ¥"..P.money(entry.paired),12,jade,"r","bold",112)
                P.icon("next",343,t+29,gold)
                P.hit("mate"..idx,34,t,322,58,"pickCard",idx)
            end
        end
        if app.cardPage>1 then P.arrow("prev",79,y+453,"cardsPrev") end
        if app.cardPage<pages then P.arrow("next",311,y+453,"cardsNext") end
        line(y+453,app.cardPage.." / "..pages,soft)
    end
end
local function catalog(app)
    local s=app.s
    local layout=Drawers.page(app)
    local pages=layout.pages
    P.fade(0,0,390,118,0x170B07,228,175)
    btn("market",12,12,72,34,"回市集","dark",nil,nil,14)
    text(195,29,"我的仓库",28,gold,nil,"brush",180,255,true)
    local cCount=Store.cardCount(app.store.data)
    btn("cards",276,12,102,34,"配对卡 "..cCount,cCount>0 and "gold" or "ink",nil,nil,14)
    text(195,57,"成品 "..#s.bag.." 件   ·   青皮 "..#s.sealed.." 颗   ·   成品值 ¥"..P.money(G.total(s)-s.cash),13,white,nil,"bold",366,245,true)
    local sealedN,singleN,pairN=Drawers.counts(s)
    local tabs={
        {"sealed","未开 "..sealedN},
        {"single","单只 "..singleN},
        {"pair","对子 "..pairN},
    }
    for i,v in ipairs(tabs) do
        btn("filter"..i,12+(i-1)*124,71,118,33,v[2],app.filter==v[1] and "gold" or "dark","filter",v[1],14.5)
    end

    local adBusy=Ads.busy()
    if #layout.slots==0 then
        local ey=layout.top+16
        local eh=math.max(176,layout.cardY-ey-12)
        P.plaque(16,ey,358,eh,"board",12)
        local emptyTitle=app.filter=="sealed" and "暂无未开青皮" or app.filter=="pair" and "暂无已成对子" or "暂无成品单只"
        text(195,ey+eh*.26,emptyTitle,26,gold,nil,"brush")
        if app.filter=="sealed" then
            line(ey+eh*.47,"看一次激励视频，随机免费领 3 颗未开青皮入库",white,13.5)
            btn("adFreeSealedEmpty",44,ey+eh*.62,302,44,Ads.label("看广告随机领 3 颗未开青皮"),adBusy and "dull" or "gold","adFreeSealed",nil,15)
            btn("visitMarket",115,ey+eh*.82,160,34,"去市集挑青皮","dark","market",nil,13.5)
        else
            line(ey+eh*.52,app.filter=="pair" and "在「单只」中挑选相近的两颗核桃试配即可成对" or "在市集买青皮剥净存入，或去「未开」取出开皮",soft,13.5)
            btn("visitMarket",100,ey+eh*.72,190,44,"去挑青皮","jade","market")
        end
    else
        for _,slot in ipairs(layout.slots) do
            local w,x,t,sz=slot.fruit,slot.x,slot.y,slot.size
            local selected=(layout.selected==slot)
            local right,bot=x+sz,t+sz
            local val=(not slot.sealed and Care.appraise(w)) or 0
            local tierCol=slot.sealed and jade
                or val>=6000 and 0xFF7B59
                or val>=2000 and gold
                or val>=600 and 0xC98BFF
                or val>=200 and 0x67B8E8
                or 0xA88A64
            -- Opaque brocade card sits behind the 3D walnut in 3D space; draw crisp frame only.
            if selected then
                P.polygon({x,t,right,t,right,bot,x,bot},0xFFE9A0,255,2.6)
                P.polygon({x+3,t+3,right-3,t+3,right-3,bot-3,x+3,bot-3},gold,180,1.0)
            else
                P.polygon({x,t,right,t,right,bot,x,bot},tierCol,205,1.3)
            end
            -- Subtle corner badges that never obscure the walnut body.
            if slot.sealed then
                P.fill(right-38,t+4,34,17,0x0D3D30,238,4)
                text(right-21,t+12.5,"未开",10.5,jade,nil,"bold",32)
            elseif w.b then
                local pct=D.pairPct(w)
                local bCol=pct>=95.5 and 0x8F530B or 0x134B3C
                local tCol=pct>=95.5 and 0xFFE9A3 or jade
                P.fill(right-46,t+4,42,17,bCol,242,4)
                text(right-25,t+12.5,string.format("%.0f%%",pct),11,tCol,nil,"bold",40)
                if slot.better then
                    P.fill(x+4,t+4,38,17,0x9B2B1C,244,4)
                    text(x+23,t+12.5,"↑换伴",10,0xFFE9A3,nil,"bold",36)
                end
            elseif w.reserved then
                P.fill(right-38,t+4,34,17,0x4B3316,238,4)
                text(right-21,t+12.5,"核实",10.5,gold,nil,"bold",32)
            end
            P.hit("catSlot"..slot.slotIndex,x,t,sz,sz,"selectCatalog",slot.slotIndex)
        end
    end

    -- Compact pager bar directly below the square grid.
    local py=layout.pagerY+13
    if pages>1 then
        if app.catalogPage>1 then P.arrow("prev",42,py,"catalogPrev") end
        if app.catalogPage<pages then P.arrow("next",348,py,"catalogNext") end
        text(195,py,"第 "..app.catalogPage.." / "..pages.." 页   ·   共 "..layout.total.." 件",13,soft,nil,"bold",240)
    elseif layout.total>0 then
        text(195,py,"共 "..layout.total.." 件藏品   ·   按价格排序   ·   点选查看",13,soft,nil,nil,346)
    end

    -- Unified fixed detail card below the grid for the currently selected walnut.
    local cy,ch=layout.cardY,layout.cardH
    P.plaque(12,cy,366,ch,"board",12)
    local sel=layout.selected
    if not sel then
        text(195,cy+ch*.44,"选一颗核桃查看详情与操作",17,soft,nil,"serif",320)
        text(195,cy+ch*.64,"单只可试配找对，对子可实时换伴提升匹配度",13,soft,nil,nil,330)
        return
    end
    local w=sel.fruit
    local btnY=cy+ch-54
    if sel.sealed then
        local gInfo=D.guaranteeInfo(w)
        text(26,cy+26,D.title(w),22,white,"l","serif",176)
        local tagCol=w.guarantee==2 and 0x8F530B or w.guarantee==1 and 0x165B47 or 0x7A2B20
        P.fill(26+math.min(165,utf8.len(D.title(w))*20)+8,cy+15,62,22,tagCol,235,5)
        text(26+math.min(165,utf8.len(D.title(w))*20)+39,cy+26,gInfo.short,12,0xFFF0C4,nil,"bold",58)
        text(364,cy+26,"¥ "..P.money(w.cost),19,gold,"r","bold",110)
        P.line(24,cy+47,366,cy+47,gold,1,58)
        text(26,cy+66,string.format("青皮外径 %.1f mm   ·   重 %d g   ·   %s",w.outer,w.grams,w.clue),13.5,white,"l","bold",338)
        text(26,cy+91,"外观："..w.skin.."   ·   原封保存，内部品相不变",13,soft,"l",nil,338)
        text(26,cy+115,gInfo.name.."："..gInfo.rule,13,w.guarantee==2 and gold or jade,"l","bold",338)
        if app.filter=="sealed" then
            btn("catOpenGreen",24,btnY,102,44,"取出开皮","lacquer","openStoredDirect",sel.idx,14)
            btn("catOpenAll",134,btnY,108,44,"一键全开","jade","openAllSealedPrompt",nil,14)
            btn("adFreeSealed",250,btnY,116,44,Ads.label("广告领 3 颗"),adBusy and "dull" or "gold","adFreeSealed",nil,13.5)
        else
            btn("catOpenGreen",24,btnY,342,44,"取出开皮（已付，不重复扣款）","lacquer","openStoredDirect",sel.idx,15)
        end
    elseif w.b then
        local pct=D.pairPct(w)
        local pctCol=pct>=95.5 and gold or jade
        local liveVal=Care.appraise(w)
        local patMult=Care.valueMult(w)
        text(26,cy+25,D.title(w.a).." · "..w.grade,20,white,"l","serif",218)
        P.fill(248,cy+13,118,24,pct>=95.5 and 0x6E3E0B or 0x134B3C,238,6)
        text(307,cy+25,string.format("匹配度 %.1f%%",pct),13.5,pctCol,nil,"bold",112)
        P.line(24,cy+46,366,cy+46,gold,1,58)
        local de=math.abs(w.a.edge-w.b.edge)
        local db=math.abs(w.a.belly-w.b.belly)
        local dh=math.abs(w.a.height-w.b.height)
        local valDesc=patMult>1.005
            and string.format("现值 ¥%s（包浆×%.2f · 裸价¥%s）",P.money(liveVal),patMult,P.money(w.value))
            or string.format("单(¥%s+¥%s)×%.2f = 合价 ¥%s（+%s）",P.money(w.a.value),P.money(w.b.value),w.mult or 1,P.money(w.value),P.money(w.gain))
        text(26,cy+62,valDesc,13.5,gold,"l","bold",342)
        text(26,cy+85,string.format("三围差：边 %.1f  肚 %.1f  高 %.1f mm · %s(%d%%)",de,db,dh,Care.label(w),Care.progress(w)),13,white,"l",nil,338)
        if sel.better then
            P.fill(24,cy+103,342,26,0x5E2812,225,6)
            text(195,cy+116,string.format("发现更绝配！库中单只换伴可达 %.1f%%（+%.1f%%）",sel.better.newPair.matchPct,sel.better.deltaPct),12.5,0xFFE8A6,nil,"bold",332)
        else
            local doneA,doneB=Care.doneToday(w.a),Care.doneToday(w.b)
            local fullBoth=(Care.stage(w.a)==5 and Care.stage(w.b)==5)
            local noteStr=fullBoth and "双核已玉化大成，身价达满级包浆加成"
                or (doneA and doneB) and "今日两颗均已盘玩完成，明天继续养色增值"
                or "每天盘玩推进当日养色进度，身价随包浆自然上涨"
            text(26,cy+114,noteStr,12.5,fullBoth and jade or soft,"l",nil,338)
        end
        btn("catCare",24,btnY,104,44,"盘玩养护","jade","catalogCare",sel.idx,14)
        btn("catPair",136,btnY,116,44,sel.better and "换伴提配 ↑" or (w.card and "鉴赏对子" or "对子/换伴"),sel.better and "gold" or "ink","selectStock",sel.idx,14)
        btn("catSell",260,btnY,106,44,"卖 ¥"..P.money(liveVal),"lacquer","catalogSell",sel.idx,13.5)
    else
        local cands=G.candidates(s,w,sel.idx,false)
        local bestPct=0
        local validCount=0
        for _,c in ipairs(cands) do
            if c.pair then
                validCount=validCount+1
                if c.pct>bestPct then bestPct=c.pct end
            end
        end
        local liveVal=Care.appraise(w)
        local patMult=Care.valueMult(w)
        local prog=Care.progress(w)
        text(26,cy+25,D.title(w).." · "..D.grade(w),20,white,"l","serif",230)
        text(364,cy+25,"¥ "..P.money(liveVal),20,gold,"r","bold",112)
        P.line(24,cy+46,366,cy+46,gold,1,58)
        text(26,cy+64,string.format("边 %.1f   肚 %.1f   高 %.1f mm   ·   %.1f g",w.edge,w.belly,w.height,w.weight),13.5,white,"l","bold",338)
        local careLine=patMult>1.005
            and string.format("%s(%d%%) · 包浆增值 ×%.2f（裸价 ¥%s）",Care.label(w),prog,patMult,P.money(w.value))
            or (D.reason(w).." · "..Care.label(w))
        if (w.repair or 1)>1 then careLine=require("Walnut/Shape").options(w.type,18)[w.repair].name.." · "..careLine end
        text(26,cy+88,careLine,13,patMult>1.005 and jade or soft,"l",nil,338)
        if w.reserved then
            text(26,cy+114,"配对卡核实中，完成后将自动合成双生绝配",13,gold,"l","bold",338)
        elseif validCount>0 then
            P.fill(24,cy+104,342,24,0x103D31,225,5)
            text(195,cy+116,string.format("库中有 %d 颗可试配单只（最高契合 %.1f%%）· 去试配比一比！",validCount,bestPct),12.5,jade,nil,"bold",332)
        else
            local doneD,totD=Care.daysDone(w)
            local statusStr
            if Care.stage(w)==5 then
                statusStr="已玉化大成 100%，身价达满级包浆加成"
            elseif Care.doneToday(w) then
                statusStr=string.format("今日盘玩已完成（已养 %d/%d 天），明天继续养色增值",doneD,totD)
            else
                local vInfo=D.varieties[w.type or 1]
                statusStr=D.validForPair(w)
                    and string.format("今日可盘（已养 %d/%d 天）· 满包浆身价×%.2f",doneD,totD,(vInfo and vInfo.patinaBonus) or 1.60)
                    or "此果有硬伤或未熟透，单只折现或每日盘玩收藏"
            end
            text(26,cy+114,statusStr,12.5,Care.stage(w)==5 and jade or soft,"l",nil,338)
        end
        btn("catCare",24,btnY,104,44,"盘玩养护",w.reserved and "dull" or "jade","catalogCare",sel.idx,14)
        btn("catMatch",136,btnY,116,44,validCount>0 and "去试配找对" or "鉴赏详情",validCount>0 and "gold" or "ink","catalogMatch",sel.idx,14)
        btn("catSell",260,btnY,106,44,liveVal>0 and ("卖出 ¥"..P.money(liveVal)) or "丢弃 ¥0",w.reserved and "dull" or (liveVal>0 and "lacquer" or "dark"),"catalogSell",sel.idx,13.5)
    end
end
local function prefs(app)
    local y=box(app,"设置",576)
    local p=app.store.data.prefs
    local ny=y+101
    local shownName,hasCustom=app.rank:displayName()
    text(48,ny,"榜单昵称",17,white,"l","serif")
    text(266,ny,shownName,15,hasCustom and gold or soft,"r",hasCustom and "bold" or nil,136)
    btn("rename",276,ny-17,72,34,"改名",app.renameUnsupported and "dull" or "gold",nil,nil,14)
    for i,k in ipairs({"music","sound"}) do
        local yy=y+151+(i-1)*50
        text(48,yy,i==1 and "市集配乐" or "游戏音效",17,white,"l","serif")
        P.fill(281,yy-14,57,28,p[k] and 0x38866A or 0x635548,255,14)
        P.circle(p[k] and 323 or 296,yy,11,white)
        P.hit(k,42,yy-24,305,48)
    end
    P.rule(y+237,305)
    line(y+261,app.store.status,soft)
    line(y+285,"金币、仓库和对局存本机，竞技成绩同步云榜",soft,13)
    btn("save",39,y+309,150,41,"保存游戏",app.store.locked and "dull" or "jade")
    btn("notes",201,y+309,150,41,"更新公告","dark")
    if Notes.HasUnread(p) then P.circle(348,y+311,5,0xF2533D) end
    btn("help",39,y+365,150,41,"玩法说明","ink")
    if app.s.business then btn("resetGamePrompt",201,y+365,150,41,"重置游戏","dark")
    else btn("restart",201,y+365,150,41,"放弃本局","dark") end
    P.rule(y+432,305)
    line(y+461,"喜欢游戏的话，麻烦帮忙在 TapTap 平台给一个",soft,13)
    line(y+484,"客观的评价，这对我很重要，谢谢！",soft,13)
    line(y+512,"想要入群与其他玩家交流的可以加群",soft,13)
    line(y+537,"852010189",gold,16)
end
local function renameModal(app)
    local y=box(app,"修改昵称",336,not app.renameBusy,M.renameBoxY(app))
    line(y+95,"新昵称将展示在竞技盈利榜（1~8 字）",soft,14)
    local r=M.RENAME_INPUT
    P.fill(r.x,y+r.dy,r.w,r.h,0x1A110B,230,8)
    if app.renameBusy then
        line(y+186,"正在审核昵称，请稍候…",gold,13.5)
    elseif app.renameError then
        line(y+186,app.renameError,red,13.5)
    elseif app.renameUnsupported then
        line(y+186,"当前环境暂不支持修改昵称",red,13.5)
    elseif app.store.uid=="guest" then
        line(y+186,"本地试玩不参与云榜，登录后可修改昵称",soft,13.5)
    else
        local cur=app.rank:myNickname()
        line(y+186,cur and ("当前榜单昵称："..cur) or "审核通过后同步到云端盈利榜",cur and jade or soft,13.5)
    end
    line(y+214,"请勿包含违规内容或特殊控制字符",soft,12.5)
    btn("close",39,y+252,142,48,"取消",app.renameBusy and "dull" or "dark")
    local canSave=(not app.renameBusy) and (not app.renameUnsupported) and (app.store.uid~="guest")
    btn("confirmRename",193,y+252,158,48,app.renameBusy and "审核中…" or "保存昵称",canSave and "jade" or "dull")
end
local function help(app)
    local y=box(app,"开果门道",590)
    local tips={
        {"经营","买下入库可原封保存，买走哪颗就补哪颗。","未露核可原封入库，开窗出价随摊主略有浮动。"},
        {"下刀","按住青皮擦开，拖动任何空白处转动。","来回刷去果肉，或全剥后一键刷洗。"},
        {"找对","成品街点「只看可配」，再点核桃看搭档。","左右滑动翻页，完整看广告可换全街。"},
        {"盘玩","在经营仓库选成品，阴干后继续盘刷。","盘玩可增值，图鉴能预览满包浆效果。"},
        {"竞技","每局一千，最多十二颗。随时离场，净利打榜。","一天可玩多局，日榜冠军次日获配对卡。"},
    }
    for i,t in ipairs(tips) do
        local r=y+87+(i-1)*86
        text(42,r,t[1],20,gold,"l","serif")
        text(42,r+29,t[2],14,white,"l",nil,303)
        text(42,r+52,t[3],14,soft,"l",nil,303)
    end
    btn("close",66,y+518,258,46,"知道了","jade")
end
local function openAllConfirm(app)
    local n=#app.s.sealed
    local y=box(app,"一键全开青皮",312)
    line(y+104,"确定一次性剥开库中全部 "..n.." 颗青皮？",gold,17)
    line(y+142,"有价成品自动存入「单只」，按价格降序排好",white,13.5)
    line(y+170,"保熟/保棱退赔自动返现，¥0 废果自动清理",soft,13.5)
    btn("close",39,y+224,140,48,"先不开了","dark")
    btn("confirmOpenAll",191,y+224,160,48,"确认全开","lacquer")
end
local function openAllResult(app)
    local sum=app.openAllSummary
    if not sum then return end
    local kept=sum.kept or {}
    local shown=math.min(4,#kept)
    local extraNote=(#kept>4) and 24 or 0
    local hBox=shown>0 and (316+shown*46+extraNote) or 334
    local y=box(app,"开果战报",hBox)
    local net=(sum.keptValue or 0)+(sum.refundCash or 0)-(sum.totalCost or 0)
    line(y+92,string.format("共开 %d 颗青皮   ·   成本 ¥%s",sum.total,P.money(sum.totalCost or 0)),soft,13.5)
    P.fill(34,y+110,322,64,0x241911,240,8)
    P.line(195,y+120,195,y+164,gold,1,68)
    text(114,y+128,"入库成品 "..#kept.." 颗",13,soft,nil,nil,146)
    text(114,y+154,"¥ "..P.money(sum.keptValue or 0),18.5,gold,nil,"bold",146)
    if (sum.refundCount or 0)>0 then
        text(276,y+128,"担保退赔 "..sum.refundCount.." 颗",13,jade,nil,nil,146)
        text(276,y+154,"+¥ "..P.money(sum.refundCash or 0),18.5,jade,nil,"bold",146)
    else
        text(276,y+128,"本批总盈亏",13,soft,nil,nil,146)
        text(276,y+154,P.signed(net),18.5,net>=0 and jade or red,nil,"bold",146)
    end
    local notes={}
    if (sum.refundCount or 0)>0 then notes[#notes+1]="净盈亏 "..P.signed(net) end
    if (sum.wasteCount or 0)>0 then notes[#notes+1]="已自动清理 ¥0 废果 "..sum.wasteCount.." 颗" end
    if #notes==0 then notes[1]="全部成材入库，无废果" end
    line(y+192,table.concat(notes,"   ·   "),(sum.refundCount or 0)>0 and (net>=0 and jade or red) or soft,12.5)
    P.rule(y+210,298)
    if shown>0 then
        text(195,y+228,"本批高价出货（按价格排序）",13.5,gold,nil,"bold",300)
        for i=1,shown do
            local w=kept[i]
            local ry=y+244+(i-1)*46
            P.fill(34,ry,322,40,i==1 and 0x352514 or 0x201610,235,6)
            text(46,ry+14,D.title(w).." · "..D.grade(w),13.5,i==1 and gold or white,"l","bold",196)
            text(46,ry+31,string.format("边 %.1f  肚 %.1f  高 %.1f mm",w.edge,w.belly,w.height),11.5,soft,"l",nil,196)
            text(344,ry+20,"¥ "..P.money(w.value),16,i==1 and 0xFFE8A0 or gold,"r","bold",96)
        end
        if #kept>4 then
            text(195,y+244+shown*46+10,"其余 "..(#kept-4).." 颗成品已按价格排入「单只」",12.5,soft,nil,nil,310)
        end
    else
        line(y+240,(sum.refundCount or 0)>0 and "本批未出可留成品，担保退赔已自动到账" or "本批皆为无残值废果，已自动清理",soft,14)
    end
    local btnY=y+hBox-60
    if #kept>0 then
        btn("close",34,btnY,140,46,"知道了","dark")
        btn("openAllGoSingle",184,btnY,172,46,"去单只看货","gold")
    else
        btn("close",95,btnY,200,46,"知道了","jade")
    end
end
M.drawCatalog=catalog
function M.draw(app)
    local m,s=app.modal,app.s
    if m=="arena" then arena(app)
    elseif m=="catalog" then catalog(app)
    elseif m=="openAllConfirm" then openAllConfirm(app)
    elseif m=="openAllResult" then openAllResult(app)
    elseif m=="sealed" then
        local y=box(app,"原封青皮",342,false)
        local w=s.sealed[app.greenIndex]
        line(y+105,D.title(w).."  ·  "..string.format("%.1f mm   %d g",w.outer,w.grams),gold,18)
        line(y+146,w.clue.."，"..w.skin,white)
        line(y+184,"已付 "..P.money(w.cost).." 金币，取出不再扣款",jade)
        line(y+220,"原封保存，内部品相不变",soft)
        btn("cancelStored",39,y+264,128,49,"继续存放","dark")
        btn("openStored",177,y+264,174,49,"取出开皮","lacquer")
    elseif m=="raceMenu" then
        local y=box(app,"竞技场 · 比赛中",316)
        line(y+110,"第 "..s.opened.." 颗   ·   剩余 "..math.max(0,G.limit(s)-s.opened).." 颗",gold,18)
        line(y+149,"返回经营会保留比赛进度",soft)
        btn("close",39,y+214,140,49,"继续比赛","jade")
        btn("toBusiness",190,y+214,162,49,"暂停回市集","dark")
    elseif m=="cards" then cards(app)
    elseif m=="cardConfirm" then
        local w=app.cardTarget
        local pair=G.cardPair(w)
        local y=box(app,"使用配对卡？",342)
        if not pair then line(y+145,"这颗核桃无法使用配对卡",white,17) return end
        line(y+111,D.title(w).."   ·   "..D.grade(w),gold,20)
        line(y+153,string.format("边 %.1f    肚 %.1f    高 %.1f mm",w.edge,w.belly,w.height),soft)
        line(y+196,"配成一对后价值 "..P.money(pair.value).." 金币",jade,18)
        line(y+235,"消耗一张卡，原核桃和新核桃一起入库",soft,14)
        btn("close",39,y+266,127,49,"重选","dark")
        btn("useCard",179,y+266,172,49,"确认配对",app.rank.busy and "dull" or "lacquer")
    elseif m=="rank" then rank(app)
    elseif m=="settings" then prefs(app)
    elseif m=="rename" then renameModal(app)
    elseif m=="help" then help(app)
    elseif m=="tagHelp" then
        local tag=app.tagHelpItem or {text="青皮特征",fg=gold,bg=0x2B1E12,bd=gold,weight=2}
        local info=D.tagExplain(tag.text)
        local isG=info.guarantee==true
        local noStart={["）"]=true,["。"]=true,["，"]=true,["；"]=true,["」"]=true,["！"]=true,[")"]=true}
        local function wrap(str,maxChars)
            local lines,cur,n={}, "", 0
            for _,c in utf8.codes(str) do
                local ch=utf8.char(c)
                if n>=maxChars and not noStart[ch] then
                    lines[#lines+1]=cur cur=ch n=1
                else
                    cur=cur..ch n=n+1
                end
            end
            if #cur>0 then lines[#lines+1]=cur end
            return lines
        end
        local wLines=wrap(info.what,17)
        local tLines=wrap(info.tip,19)
        local hBox=218+#wLines*24+#tLines*22+(isG and 158 or 0)
        local y=box(app,tag.text,hBox)
        -- Weight & category pill
        P.fill(95,y+84,200,26,tag.bg or 0x281B12,240,8)
        P.polygon({101,y+84,289,y+84,295,y+90,295,y+104,289,y+110,101,y+110,95,y+104,95,y+90},tag.bd or gold,230,1.1)
        text(195,y+97,info.badge,13,tag.fg or gold,nil,"bold",190)
        local cy=y+134
        for _,ln in ipairs(wLines) do
            text(195,cy,ln,15,white,nil,"bold",316)
            cy=cy+24
        end
        cy=cy+6
        P.rule(cy,280)
        cy=cy+20
        for _,ln in ipairs(tLines) do
            text(195,cy,ln,13.5,soft,nil,nil,316)
            cy=cy+22
        end
        if isG then
            cy=cy+8
            P.rule(cy,280)
            cy=cy+20
            text(195,cy,"全部摊位担保对照",13.5,gold,nil,"bold",240)
            local rows={
                {"保熟",jade,"夹生/糠籽兜底退八成买价"},
                {"不保熟",red,"便宜两成，夹生/糠籽自担"},
                {"保三棱",gold,"底部未通底全额退买价（不保暗伤）"},
                {"不保棱",0xFFCA7A,"鼓棱不保通底，赌通底大赚"},
            }
            for idx,item in ipairs(rows) do
                local ry=cy+26+(idx-1)*29
                P.fill(34,ry-10,58,21,0x241911,235,5)
                text(63,ry+.5,item[1],12.5,item[2],nil,"bold",54)
                text(102,ry+.5,item[3],12.5,white,"l",nil,252)
            end
        end
        btn("close",85,y+hBox-60,220,44,"明白了","jade")
    elseif m=="guaranteeHelp" then
        local w=s.stock[s.selected]
        local cur=w and D.guaranteeInfo(w)
        local y=box(app,"摊位担保说明",438)
        if cur then
            P.fill(34,y+84,322,52,0x271A10,235,8)
            text(195,y+100,"当前青皮："..cur.short,16,gold,nil,"bold",300)
            text(195,y+122,cur.rule,13,white,nil,nil,308)
        end
        local rows={
            {"保熟",jade,"剥出夹生或空壳糠籽时","卖出兜底退还八成买价"},
            {"不保熟",red,"价格便宜约两成","夹生/糠籽风险自担，细看分量皮色"},
            {"保三棱",gold,"高价精品担保契约","若底部未通底，全额退还买价"},
            {"不保棱",0xFFCA7A,"外皮鼓棱但不保通底","赌通底可大赚，断棱自担"},
        }
        for idx,item in ipairs(rows) do
            local ry=y+162+(idx-1)*52
            P.fill(34,ry-12,64,26,0x241911,235,6)
            text(66,ry+1,item[1],13.5,item[2],nil,"bold",60)
            text(108,ry-6,item[3],13,white,"l","bold",246)
            text(108,ry+11,item[4],12,soft,"l",nil,246)
        end
        btn("close",85,y+374,220,44,"明白了","jade")
    elseif m=="notes" then
        local y=box(app,"更新公告",410)
        local note=Notes.Latest()
        line(y+104,note.date.."    "..note.title,gold,18)
        for i,str in ipairs(note.items) do text(43,y+119+math.min(36,202/#note.items)*i,"·   "..str,15,white,"l",nil,304) end
        btn("close",75,y+343,240,45,"知道了","jade")
    elseif m=="resetGameConfirm" then
        local y=box(app,"确认重置游戏？",326)
        line(y+108,"本机经营存档、仓库核桃与本机战绩全部清空",red,15.5)
        line(y+144,"重置后将以 2,000 金币建立全新存档",white,15)
        line(y+178,"仅保留音效设置与 TapTap 云端盈利榜成绩",soft,13.5)
        local blocked=(app.store.data.pending~=nil or app.rank.busy)
        btn("close",41,y+236,141,49,"我再想想","ink")
        btn("confirmResetGame",201,y+236,146,49,"确认重置",blocked and "dull" or "lacquer")
    elseif m=="restart" then
        local y=box(app,"放弃本局？",304)
        line(y+113,"当前这局的资金和核桃都会清空",red,17)
        line(y+149,"不会记入排行榜，已结账的纪录保留",soft)
        btn("close",41,y+217,141,49,"继续玩","ink")
        btn("reset",201,y+217,146,49,"放弃重开","lacquer")
    elseif m=="exit" then
        local y=box(app,"结账离场",418)
        line(y+105,"本局共开 "..s.opened.." 颗，配成 "..s.pairs.." 对",soft)
        line(y+145,"现钱 "..P.money(s.cash).."   +   匣中折现 "..P.money(G.total(s)-s.cash),white)
        text(195,y+205,"¥ "..P.money(G.total(s)),40,gold,nil,"bold",300)
        local cap=G.baseCapital(s)
        line(y+253,"本局盈亏  "..P.signed(G.total(s)-cap),G.total(s)>=cap and jade or red,18)
        local paired=false
        for _,w in ipairs(s.bag) do if G.bestMatch(s,w) then paired=true break end end
        line(y+295,paired and "匣中还有能配对的单只，先看看？" or "确认后整匣卖出，本局结束",soft)
        btn("close",39,y+339,139,53,"先不走","dark")
        btn("confirm",190,y+339,160,53,"全部折现","lacquer")
    end
end
return M
