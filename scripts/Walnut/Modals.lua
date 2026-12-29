local P=require("Walnut/Renderer")
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local Notes=require("Walnut/UpdateNotes")
local M={}
local text,btn,white,gold,soft,jade,red=P.text,P.button,P.white,P.gold,P.soft,P.jade,P.red
local function line(y,s,col,size)
    text(195,y,s,size or 15,col or white,nil,nil,304)
end
local function box(app,title,height,close)
    local y=math.floor((app.h-height)*.5)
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
local function rank(app)
    local y=box(app,"离场身家榜",527)
    local board=app.rank
    local online=app.boardTab=="cloud"
    btn("cloud",38,y+83,151,39,"云端最高",online and "jade" or "dark")
    btn("local",200,y+83,151,39,"最近十局",not online and "jade" or "dark")
    local rows=online and board.rows or app.store.data.history
    local start=(app.boardPage-1)*5
    local maxPage=math.max(1,math.ceil(#rows/5))
    if #rows==0 then
        text(195,y+225,online and board.busy and "正在查榜" or online and "暂无云端成绩" or "还没有离场记录",23,white,nil,"serif")
        line(y+276,online and board.status or "开一颗青皮，结账后就会记录成绩",soft)
        if online then btn("retryRank",114,y+315,162,43,"重新查询",board.busy and "dull" or "jade") end
    else
        for i=1,5 do
            local r=rows[i+start]
            if r then
                local rowY=y+137+(i-1)*48
                if r.me then P.fill(34,rowY,322,46,0x2E6757,130,3) end
                local col=r.me and jade or white
                text(52,rowY+23,tostring(i+start),17,gold,nil,"bold")
                text(79,rowY+23,online and r.name or ("开 "..r.count.." 颗   配 "..r.pairs.." 对"),15,col,"l","sans",144)
                text(337,rowY+23,P.money(r.score),17,gold,"r","bold",109)
                P.line(40,rowY+46,350,rowY+46,gold,1,45)
            end
        end
        if maxPage>1 then
            if app.boardPage>1 then P.arrow("prev",84,y+404,"boardPrev") end
            text(195,y+404,app.boardPage.." / "..maxPage,15,soft)
            if app.boardPage<maxPage then P.arrow("next",306,y+404,"boardNext") end
        end
    end
    P.rule(y+437,298)
    line(y+462,"本机最高  "..P.money(app.store.data.best)..(online and board.mine and ("    云榜第 "..board.mine.." 名") or ""),gold,17)
    line(y+495,online and "按每位玩家的最高离场金额排名" or "仅记录在这台设备上结账的对局",soft,14)
end
local function prefs(app)
    local y=box(app,"设置",526)
    local p=app.store.data.prefs
    for i,k in ipairs({"music","sound"}) do
        local yy=y+103+(i-1)*52
        text(48,yy,i==1 and "市集配乐" or "游戏音效",17,white,"l","serif")
        P.fill(281,yy-14,57,28,p[k] and 0x38866A or 0x635548,255,14)
        P.circle(p[k] and 323 or 296,yy,11,white)
        P.hit(k,42,yy-24,305,48)
    end
    P.rule(y+191,305)
    line(y+215,app.store.status,soft)
    line(y+239,"对局只保存在本机，离场最高分同步到云榜",soft,13)
    btn("save",39,y+263,150,41,"保存游戏",app.store.locked and "dull" or "jade")
    btn("notes",201,y+263,150,41,"更新公告","dark")
    if Notes.HasUnread(p) then P.circle(348,y+265,5,0xF2533D) end
    btn("help",39,y+319,150,41,"玩法说明","ink")
    btn("restart",201,y+319,150,41,"放弃本局","dark")
    P.rule(y+386,305)
    line(y+415,"喜欢游戏的话，麻烦帮忙在 TapTap 平台给一个",soft,13)
    line(y+438,"客观的评价，这对我很重要，谢谢！",soft,13)
    line(y+466,"想要入群与其他玩家交流的可以加群",soft,13)
    line(y+491,"852010189",gold,16)
end
local function help(app)
    local y=box(app,"开果门道",548)
    local tips={
        {"挑果","本金一千，最多买十二颗。点左右两颗换果。","压手可能是好骨质，也可能只是青皮厚。"},
        {"下刀","按住果面自由擦皮，拖空白处转动核桃。","左上角看新发现和盈亏，可转手或全剥。"},
        {"找对","留好单只，进核桃匣或成品摊对尺寸。","同种同棱才好配。边、肚、高越近越值钱。"},
        {"离场","卖果回款能接着开。入匣的核桃结账时折现。","只比单局身家，所有金额均为游戏内虚拟资金。"},
    }
    for i,t in ipairs(tips) do
        local r=y+99+(i-1)*94
        text(42,r,t[1],20,gold,"l","serif")
        text(42,r+29,t[2],14,white,"l",nil,303)
        text(42,r+52,t[3],14,soft,"l",nil,303)
    end
    btn("close",66,y+478,258,46,"去挑一颗","jade")
end
function M.draw(app)
    local m,s=app.modal,app.s
    if s.stage=="perk" then
        local y=box(app,"学一手",448,false)
        line(y+98,"开了 "..s.opened.." 颗，挑一招用到本局收摊",soft)
        for i,index in ipairs(s.offers) do
            local yy=y+127+(i-1)*99
            local t=D.perks[index]
            P.plaque(37,yy,316,85,i==1 and "jade" or "ink",9)
            text(55,yy+24,t.name,22,gold,"l","serif")
            text(55,yy+56,t.desc,15,white,"l",nil,269)
            P.icon("next",331,yy+40,gold)
            P.hit("skill"..i,37,yy,316,85,"skill",i)
        end
    elseif m=="rank" then rank(app)
    elseif m=="settings" then prefs(app)
    elseif m=="help" then help(app)
    elseif m=="notes" then
        local y=box(app,"更新公告",378)
        local note=Notes.Latest()
        line(y+104,note.date.."    "..note.title,gold,18)
        for i,str in ipairs(note.items) do text(43,y+114+36*i,"·   "..str,15,white,"l",nil,304) end
        btn("close",75,y+305,240,45,"知道了","jade")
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
        line(y+253,"本局盈亏  "..P.signed(G.total(s)-1000),G.total(s)>=1000 and jade or red,18)
        local paired=false
        for _,w in ipairs(s.bag) do if G.bestMatch(s,w) then paired=true break end end
        line(y+295,paired and "匣中还有能配对的单只，先看看？" or "确认后整匣卖出，本局结束",soft)
        btn("close",39,y+339,139,53,"先不走","dark")
        btn("confirm",190,y+339,160,53,"全部折现","lacquer")
    end
end
return M