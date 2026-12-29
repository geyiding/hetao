local N={entries={{date="2026-12-29",title="青皮开市",items={
    "带一千入市，十二颗青皮看眼力",
    "按住果面自由擦皮，随时转动换面",
    "左上角看新发现和当前转手盈亏",
    "小心两棱半，第三道棱可能断在半腰",
    "成品摊找对儿，试试六面精配",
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