-- The book is an isolated workbench. Market generation, appraisal and owned
-- pieces keep their original data. All picker paths use the same validation.
local Data=require("Walnut/Data")
local Care=require("Walnut/Care")
local Shape=require("Walnut/Shape")
local profiles=require("Walnut/GuideProfiles")
local M={profiles=profiles,steps={-10,-1,1,10}}
function M.options(w,d)
    return Shape.options(w.type,d)
end
function M.optionAllowed(variety,d,idx)
    local p=profiles[variety]
    if not p or type(idx)~="number" or idx%1~=0 then return false end
    if d==8 then return idx>=p.size[1] and idx<=p.size[3] end
    for _,code in ipairs(p.options[d] or {}) do if code==idx then return true end end
    return false
end
function M.label(m,d,code)
    local p=profiles[m.variety]
    local alias=p.aliases and p.aliases[d]
    return alias and alias[code] or M.options(m.w,d)[code].name
end
local function clampSize(p,n)
    return math.max(p.size[1],math.min(p.size[3],n))
end
local function build(m)
    local s,p=m.source,m.picks
    local w={type=m.variety,seed=s.seed,form=1,tint=s.tint,spots=s.spots,cost=0,
        edge=p[8]/10,pattern=p[3],defect=p[9]-1,shortRib=p[1]==2,ripe=p[11]-1,
        ribs=p[1]<=2 and 2 or p[1]<=4 and 3 or 4,previewCodes={p[1],p[2],p[6],p[7]},previewThickness=p[10],
        tree=p[12],skinGrade=p[13],bone=p[14],oil=p[15],tone=Shape.tones[p[16]],
        ridge=Shape.progress[p[17]],furrow=Shape.progress[p[17]],repair=p[18]}
    local function unchanged(i)
        return m.fromItem and p[i]==m.initial[i] and not m.adjusted[i]
    end
    w.height=unchanged(4) and unchanged(8) and s.height or Shape.dimension(w.type,w.edge,4,p[4])
    w.belly=unchanged(5) and unchanged(8) and s.belly or Shape.dimension(w.type,w.edge,5,p[5])
    if unchanged(16) then w.tone=s.tone w.patinaStyle=s.patinaStyle end
    if unchanged(17) then w.ridge,w.furrow=m.ridge,m.furrow end
    w.weight=Shape.weight(w)
    if unchanged(4) and unchanged(5) and unchanged(8) and unchanged(9) and unchanged(11) and unchanged(14) then
        w.weight=s.weight or w.weight
    end
    Shape.set(w)
    m.tags,m.value=Shape.traits(w),w.value
    m.live=Care.appraise(w)
    m.original=m.original or m.live
    m.w,m.delta=w,m.live-m.original
    m.checks,m.bounty=Data.contract(w)
    m.quality=Data.quality(w)
end

local function resetView(m,d)
    m.detail=d
    m.face=d==0 and 1 or (m.tags[d] or M.options(m.w,d)[m.picks[d]]).face
    m.spin,m.manual=nil,nil
end
local function start(g,typ,source,d,info)
    local profile=profiles[typ]
    if not profile then return end
    local m={variety=typ,initial={},picks={},adjusted={},info=info,tab=0,
        fromItem=source~=nil,source=source or {type=typ,seed=7318+typ*200,tone=.47,tint=.5,spots=.2}}
    local tags=source and Shape.traits(source)
    if source then m.ridge,m.furrow=Care.effective(source) end
    for i=1,18 do
        local choices=profile.options[i]
        local code=i==8 and profile.size[2] or choices[1]
        if tags then
            if i==8 then
                local original=math.floor(source.edge*10+.5)
                code=clampSize(profile,original)
                if original~=code then m.adjusted[i]=true end
            elseif i==11 then code=(source.ripe or 0)+1
            elseif i==18 then code=source.repair or 1
            elseif i==16 then code=source.tone<.33 and 1 or source.tone<.66 and 2 or 3
            elseif i==17 then
                local q=(m.ridge+m.furrow)/2
                code=q>=1000 and 5 or q>=800 and 4 or q>=550 and 3 or q>=120 and 2 or 1
            else
                for j,option in ipairs(M.options(source,i)) do
                    if option==tags[i] then
                        if M.optionAllowed(typ,i,j) then code=j else m.adjusted[i]=true end
                        break
                    end
                end
            end
        end
        m.initial[i],m.picks[i]=code,code
    end
    m.adapted=source and (not source.tree or next(m.adjusted)~=nil)
    if not source then m.preset=2 end
    build(m)
    resetView(m,d or 0)
    g.mix=m
end
M.presets={"废果","标准","上品","顶配","满浆顶配"}
local function preset(g,i)
    if not M.presets[i] then return end
    local old=g.mix
    start(g,old.variety)
    local m=g.mix
    local p,profile=m.picks,profiles[m.variety]
    if i==1 then
        p[8],p[11],p[13],p[14],p[15]=profile.size[1],3,1,1,1
    elseif i==3 then
        p[8]=math.floor((profile.size[2]+profile.size[3])/2)
        p[12],p[13],p[14],p[15]=2,3,3,3
    elseif i>=4 then
        for d=1,15 do
            if d~=8 and d~=11 then p[d]=Shape.best(m.variety,d) end
        end
        p[8]=profile.size[3]
        if i==5 then p[17]=5 end
    end
    m.preset=i
    build(m)
end
local previewPrices={}
function M.presetPrices(typ)
    if not previewPrices[typ] then
        local sample={mix={variety=typ}}
        local row={}
        for i=1,#M.presets do
            preset(sample,i)
            row[i]=sample.mix.live
        end
        previewPrices[typ]=row
    end
    return previewPrices[typ]
end
local function tab(m,i)
    m.tab=i
    resetView(m,i==1 and (m.lastShape or 1) or i==2 and (m.lastQuality or 12) or 0)
end
local function match(g)
    local b=g.mix.w
    local a=g.hold
    g.pair,g.reason,g.pct,g.dims,g.pairPrice=nil,nil,nil,nil,nil
    if a then
        g.pair,g.reason,g.pct,g.dims=Data.pair(a,b,{})
        g.pairPrice=g.pair and Care.appraise(g.pair) or nil
    end
end
function M.open(app)
    local s=app.s
    local item
    if s.stage=="result" then item=s.current
    elseif app.soldReveal then item=app.soldReveal.fruit
    elseif app.modal=="catalog" then
        -- Do not expose unopened stock via the book.
        if app.filter~="sealed" then item=app.catalogFruit end
    elseif s.stage=="market" and app.page=="bag" then item=s.bag[app.index]
    elseif s.stage=="market" and app.page=="shop" then item=app.booth and app.booth.detail and app.booth.detail.w or s.shop[app.index]
    else item=s.latest or s.star end
    local mine=item and (item.a or item)
    local g={mine=mine,mate=item and item.b,age=0,dealer=app.page=="shop"}
    start(g,mine and mine.type or 11,mine)
    if g.mate then
        g.hold=g.mix.w
        start(g,g.mate.type,g.mate)
        tab(g.mix,3)
        match(g)
    end
    return g
end
function M.action(g,k,i)
    local m=g.mix
    if k=="resetMix" then
        g.hold=nil
        start(g,m.variety)
    elseif k=="switchBase" and g.mine then
        if m.fromItem and not m.copy then start(g,m.variety) else start(g,g.mine.type,g.mine) end
    elseif k=="look" and i and i>=1 and i<=5 then
        m.face,m.manual,m.spin=i,true,nil
    elseif k=="prices" then
        m.prices=not m.prices
        m.sheet=nil
    elseif k=="sheet" and m.prices then
        m.sheet=i
    elseif k=="info" then
        m.prices,m.sheet=false,nil
        if m.info then
            m.info=nil
            resetView(m,m.lastDetail or 0)
        else
            m.lastDetail=m.detail
            m.info=true
            resetView(m,0)
        end
    elseif k=="study" and m.info and (i==3 or i==4 or i==6 or i==7 or i==10) then
        resetView(m,i)
    elseif k=="kindPrev" or k=="kindNext" then
        local typ=(m.variety-1+(k=="kindNext" and 1 or -1))%#profiles+1
        start(g,typ,nil,m.detail,m.info)
        g.mix.prices,g.mix.tab,g.mix.lastDetail=m.prices,m.tab,m.lastDetail
    elseif m.info or m.prices then return
    elseif k=="tab" and i and i>=0 and i<=4 then tab(m,i)
    elseif k=="preset" then preset(g,i)
    elseif k=="hold" then
        g.hold=m.w
        build(m)
        tab(m,3)
    elseif k=="release" then g.hold=nil
    elseif k=="swap" and g.hold then
        local a=g.hold
        g.hold=m.w
        start(g,a.type,a)
        g.mix.copy=true
        tab(g.mix,3)
    elseif k=="contractExample" then
        preset(g,4)
        m=g.mix
        local p=profiles[m.variety]
        m.picks[1],m.picks[3],m.picks[4]=1,p.grains[1],p.piles[1]
        m.preset=nil
        build(m)
        tab(m,4)
    elseif k=="category" and i and i>=0 and i<=18 then
        if i>10 then m.lastQuality=i m.tab=2
        elseif i>0 then m.lastShape=i m.tab=1
        else m.tab=0 end
        resetView(m,i)
    elseif k=="pickVariety" and profiles[i] then
        if i~=m.variety then start(g,i) end
    elseif k=="option" then
        local d=m.detail
        if d==8 and M.steps[i] then
            local n=clampSize(profiles[m.variety],m.picks[d]+M.steps[i])
            if n==m.picks[d] then return end
            m.picks[d]=n
        elseif d~=8 and M.optionAllowed(m.variety,d,i) then m.picks[d]=i
        else return end
        m.preset=nil
        build(m)
        if d==9 or d==18 then resetView(m,d) end
    end
    match(g)
end

function M.pose(g)
    local m=g.mix
    local w,face=m.w,m.face
    local yaw=face==5 and 180 or face==2 and 90 or 0
    local tilt=face==3 and -90 or face==4 and 90 or 0
    if not m.manual then
        if m.detail==7 then tilt=70
        elseif m.detail==3 or (m.detail>=11 and m.detail~=18) then yaw=180/Data.tipRibs(w)
        elseif m.detail==6 or m.detail==0 then yaw=180/Data.tipRibs(w) end
    end
    if m.tab==3 and g.hold and not m.info and not m.prices then
        return {place="study",fruit=g.hold,pair=w,face=face,kind="bare",yaw=yaw,tilt=tilt,spin=m.spin,zoom=.84,lift=20}
    end
    return {place="study",fruit=w,face=face,kind="bare",
        yaw=yaw,tilt=tilt,spin=m.spin,lift=21,
        zoom=math.min(.47+w.edge*.011,.99/math.max(1,w.height/w.edge))}
end
return M
