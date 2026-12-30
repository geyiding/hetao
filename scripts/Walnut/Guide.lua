-- Free-build walnut reference workbench with "品种" as primary category #1
-- and cultivar-bounded anatomy options matching real Wenwan genetics.
local Data=require("Walnut/Data")
local Shape=require("Walnut/Shape")
local M={}

-- d == 0 is "品种" (primary category); d == 1..10 are anatomy & trait categories.
M.choices={Shape.rib,Shape.frame,Shape.grain,Shape.pile,Shape.belly,Shape.tip,Shape.base,false,Shape.flaw,Shape.thickness}
local geneFields={[3]="grains",[4]="piles",[5]="bellies",[6]="tips",[7]="bases"}
function M.options(w,d)
    return d==10 and Shape.edges(w) or M.choices[d]
end
function M.optionAllowed(variety,d,idx)
    local field=geneFields[d]
    if not field then return true end
    return Shape.allows(variety,field,idx)
end
M.steps={-10,-1,1,10}

local function round(n) return math.floor(n*10+.5)/10 end

local defaultSample_
function M.defaultSample()
    if not defaultSample_ then
        local sim={seed=142654456,opened=9,bag={},cash=9999,perks={}}
        local w=Data.fruit(sim,11,2,true) -- 默认以热门秦闷展示
        w.ripe,w.defect=0,0
        Shape.set(w)
        defaultSample_=w
    end
    return defaultSample_
end

local function clampToVariety(m,applyDefaults)
    local g=Shape.gene(m.variety)
    local p=m.picks
    if applyDefaults and g.def then
        p[3]=g.def.grain
        p[4]=g.def.pile
        p[5]=g.def.belly
        p[6]=g.def.tip
        p[7]=g.def.base
    else
        for d,field in pairs(geneFields) do
            if not Shape.allows(m.variety,field,p[d]) then
                p[d]=g[field][1]
            end
        end
    end
end

local function build(m)
    local s=m.source
    local p=m.picks
    local w={type=m.variety,seed=s.seed,tone=s.tone,form=s.form,tint=s.tint,spots=s.spots,
        edge=p[8]/10,pattern=p[3],defect=p[9]-1,shortRib=p[1]==2,ripe=0,
        ribs=p[1]<=2 and 2 or p[1]<=4 and 3 or 4,previewCodes={p[1],p[2],p[6],p[7]},previewThickness=p[10]}
    local function dim(i,key,ratios)
        if m.variety==s.type and p[i]==m.initial[i] and p[8]==m.initial[8] then return s[key] end
        return round(w.edge*ratios[p[i]])
    end
    local vInfo=Data.varieties[m.variety]
    local hiRatio=(vInfo and vInfo.pile and vInfo.pile>1.05) and vInfo.pile or 1.015
    w.height=dim(4,"height",{hiRatio,.93,.83})
    w.belly=dim(5,"belly",{.915,.96,1.00})
    Shape.set(w)
    m.tags,m.value=Shape.read(w)
    m.w,m.delta=w,m.value-m.original
end

local function startMix(g,source)
    local tags,value=Shape.read(source)
    local m={source=source,variety=source.type,initial={},picks={},original=value,detail=0}
    for i=1,10 do
        local t=tags[i]
        if i==8 then m.initial[i]=math.floor(source.edge*10+.5)
        else
            for j,option in ipairs(M.options(source,i)) do
                if option==t then m.initial[i]=j break end
            end
        end
        m.picks[i]=m.initial[i] or 1
    end
    clampToVariety(m,false)
    build(m)
    m.face=1
    g.mix=m
end

function M.open(app)
    local s=app.s
    local item
    if s.stage=="result" then item=s.current
    elseif app.soldReveal then item=app.soldReveal.fruit
    elseif s.stage=="market" and app.page=="bag" then item=s.bag[app.index]
    elseif s.stage=="market" and app.page=="shop" then item=s.shop[app.index]
    else item=s.latest or s.star end
    local mine=item and (item.a or item)
    local g={mine=mine,age=0,dealer=app.page=="shop"}
    startMix(g,mine or M.defaultSample())
    return g
end

function M.action(g,k,i)
    local m=g.mix
    if not m then return end
    if k=="resetMix" then startMix(g,m.source) return
    elseif k=="switchBase" and g.mine then
        startMix(g,m.source==g.mine and M.defaultSample() or g.mine) return
    elseif k=="look" then m.face=i m.manual=true
    elseif k=="category" then
        m.detail=i
        m.face=i==0 and 1 or m.tags[i].face
        m.manual=nil
    elseif k=="pickVariety" and Data.varieties[i] then
        m.variety=i
        clampToVariety(m,true)
        build(m)
        m.face=1
        m.manual=nil
    elseif k=="kindPrev" or k=="kindNext" then
        m.variety=(m.variety-1+(k=="kindNext" and 1 or -1))%#Data.varieties+1
        clampToVariety(m,true)
        build(m)
        return
    elseif k=="option" then
        local d=m.detail
        if d==0 then return end
        if d==8 then m.picks[d]=math.max(280,math.min(520,m.picks[d]+M.steps[i]))
        elseif M.options(m.w,d)[i] and M.optionAllowed(m.variety,d,i) then m.picks[d]=i
        else return end
        build(m)
        if d~=9 then return end
        m.manual=nil
        m.face=m.tags[d].face
    else return end
    m.spin=nil
end

function M.pose(g)
    local m=g.mix
    local w=m.w
    local face=m.face
    local yaw=face==5 and 180 or face==2 and 90 or 0
    local tilt=face==3 and -90 or face==4 and 90 or 0
    if not m.manual then
        if m.detail==7 then tilt=58
        elseif m.detail==3 then yaw=180/Data.tipRibs(w)
        elseif m.detail==6 then tilt=-16 end
    end
    return {place="study",fruit=w,face=face,kind="bare",
        yaw=yaw,tilt=tilt,spin=m.spin,lift=11,
        zoom=.55+w.edge*.0094}
end

return M
