local N={entries={{date="2026-12-31",title="理库留名",items={
    "仓库未开、单只与对子均按价格从高到低排序",
    "仓库支持逐页翻页与左右滑页，藏品多也流畅",
    "未开青皮新增「一键全开」，自动入库并核算退赔",
    "设置新增「改名」，审核通过后同步云端盈利榜",
}},{date="2026-12-31",title="逛摊寻伴",items={
    "成品街 32 摊同场摆货，一屏 24 颗",
    "点「只看可配」筛全街，点核桃看搭档和契合度",
    "买下只收这一颗，回仓库试配再决定是否合对",
    "完整观看广告，可为整条街换一批新货",
    "青皮起伏随内部粗棱变化，厚皮会遮住棱线",
}},{date="2026-12-30",title="开摊与竞技",items={
    "青皮可以先入库，买走哪颗只补哪颗",
    "竞技按实际本金计分，擦皮和盘玩合并保存",
    "日榜冠军次日可用配对卡配成一对",
    "开窗报价看已露线索，未露核可原封入库",
    "图鉴从废果试到顶配，可试盘、试配和看悬赏",
    "开果看树源、皮质、骨质与油性，藏家收购翻倍",
    "多棱分品种估价，试配能查形差和修整",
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
