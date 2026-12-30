local N={entries={{date="2026-12-30",title="开摊与竞技",items={
    "青皮可以先入库，买走哪颗只补哪颗",
    "独立赛台比净利，随时回市集续玩",
    "日榜冠军次日可用配对卡配成一对",
    "空白处转动，果面反复刷洗才显纹",
    "图鉴可试搭十项，主棱厚薄也计入估价",
    "四种筋纹各有起伏，切换底座保留视角",
    "在仓库阴干新核，交替盘刷养出红润包浆",
}},{date="2026-12-29",title="青皮开市",items={
    "带一千入市，十二颗青皮看眼力",
    "擦开后换刷子，清掉粘在沟里的果肉",
    "左上角看新发现和当前转手盈亏",
    "小心两棱半，第三道棱可能断在半腰",
    "配对可同步转看四面、叠比轮廓",
    "每局离场后，用最高身家打榜",
}}}}
function N.Latest() return N.entries[1] end
function N.LatestId()
    local e=N.Latest()
    local h=0
    for _,c in utf8.codes(e.date.."|"..e.title.."|"..table.concat(e.items,"|")) do h=(h*131+c)%2147483647 end
    return e.date.."#"..h
end
function N.HasUnread(p) return p.seen~=N.LatestId() end
function N.MarkRead(p)
    if N.HasUnread(p) then p.seen=N.LatestId() return true end
    return false
end
return N
