-- Deterministic, real shop draws. The isolated random state never advances a run.
local Data=require("Walnut/Data")
local Shape=require("Walnut/Shape")
local M={}
M.bands={
    {min=100000,name="一档",from="10万起",seed=142654456,slot=3,detail=1},
    {min=40000,name="二档",from="4万起",seed=23115002,slot=3,detail=1},
    {min=16000,name="三档",from="1.6万起",seed=164073921,slot=3,detail=1},
    {min=6000,name="四档",from="6千起",seed=2121469,slot=3,detail=1},
    {min=2500,name="五档",from="2500起",seed=155629,slot=2,detail=3},
    {min=1000,name="六档",from="1千起",seed=8191,slot=3,detail=8},
    {min=500,name="七档",from="500起",seed=32764,slot=3,detail=5},
    {min=250,name="八档",from="250起",seed=8191,slot=2,detail=2},
    {min=100,name="九档",from="100起",seed=16382,slot=2,detail=4},
    {min=0,name="十档",from="低于100",seed=8191,slot=1,detail=8},
}
function M.tier(w)
    local value=w.value
    if w.edge then local _,n=Shape.read(w) value=n end
    for i,b in ipairs(M.bands) do if value>=b.min then return i end end
    return #M.bands
end
local samples={}
function M.sample(i)
    if not samples[i] then
        local b=M.bands[i]
        local sim={seed=b.seed,opened=9,bag={},cash=9999,perks={}}
        samples[i]=Data.basket(sim)[b.slot]
    end
    return samples[i]
end
local function refresh(g)
    local w=M.sample(g.index)
    g.tags,g.value=Shape.read(w)
    g.detail=M.bands[g.index].detail
    if g.mine then
        g.mineTags,g.mineValue=Shape.read(g.mine)
        g.mineTier=M.tier(g.mine)
        if g.compare then
            local biggest=0
            for i,t in ipairs(g.tags) do
                local diff=math.abs(math.log(t.k/g.mineTags[i].k))
                if diff>biggest then g.detail=i biggest=diff end
            end
        end
    end
    g.face=g.tags[g.detail].face
end
function M.open(app)
    local s=app.s
    local item
    if s.stage=="result" then item=s.current
    elseif s.stage=="market" and app.page=="bag" then item=s.bag[app.index]
    elseif s.stage=="market" and app.page=="shop" then item=s.shop[app.index]
    else item=s.latest or s.star end
    local mine=item and (item.a or item)
    local focus=s.stage=="result" or app.page=="bag" or app.page=="shop"
    local g={mine=mine,items=item and item.b and item or nil,index=focus and mine and M.tier(mine) or 1,
        compare=focus and mine~=nil,age=0,dealer=app.page=="shop"}
    refresh(g)
    return g
end
-- The workbench operates on a private copy. Replace it after every edit:
-- the renderer binds the model and defect uniforms by object identity.
M.choices={Shape.rib,Shape.frame,Shape.grain,Shape.pile,Shape.belly,Shape.tip,Shape.base,false,Shape.flaw,Shape.thickness}
function M.options(w,d)
    return d==10 and Shape.edges(w) or M.choices[d]
end
M.steps={-10,-1,1,10}
local function round(n) return math.floor(n*10+.5)/10 end
local function build(m)
    local s=m.source
    local p=m.picks
    local w={type=m.variety,seed=s.seed,tone=s.tone,form=s.form,tint=s.tint,spots=s.spots,
        edge=p[8]/10,pattern=p[3],defect=p[9]-1,shortRib=p[1]==2,
        ribs=p[1]<=2 and 2 or p[1]<=4 and 3 or 4,previewCodes={p[1],p[2],p[6],p[7]},previewThickness=p[10]}
    local function dim(i,key,ratios)
        if p[i]==m.initial[i] and p[8]==m.initial[8] then return s[key] end
        return round(w.edge*ratios[p[i]])
    end
    w.height=dim(4,"height",{1.025,.93,.84})
    w.belly=dim(5,"belly",{.91,.96,1})
    Shape.set(w)
    m.tags,m.value=Shape.read(w)
    m.w,m.tier,m.delta=w,M.tier(w),m.value-m.original
end
local function startMix(g,source)
    local tags,value=Shape.read(source)
    local m={source=source,variety=source.type,initial={},picks={},original=value,detail=1}
    for i,t in ipairs(tags) do
        if i==8 then m.initial[i]=math.floor(source.edge*10+.5)
        else for j,option in ipairs(M.options(source,i)) do if option==t then m.initial[i]=j break end end end
        m.picks[i]=m.initial[i]
    end
    build(m)
    m.face=m.tags[1].face
    g.mix=m
end
local function edit(g,k,i)
    local m=g.mix
    if k=="backMix" then g.mix=nil return
    elseif k=="resetMix" then startMix(g,m.source) return
    elseif k=="switchBase" and g.mine then
        startMix(g,m.source==g.mine and M.sample(g.index) or g.mine) return
    elseif k=="look" then m.face=i m.manual=true
    elseif k=="category" then m.detail=i m.face=m.tags[i].face m.manual=nil
    elseif k=="kindPrev" or k=="kindNext" then
        m.variety=(m.variety-1+(k=="kindNext" and 1 or -1))%#Data.varieties+1
        build(m) return
    elseif k=="option" then
        local d=m.detail
        if d==8 then m.picks[d]=math.max(280,math.min(520,m.picks[d]+M.steps[i]))
        elseif M.options(m.w,d)[i] then m.picks[d]=i else return end
        build(m)
        -- Preserve the exact manual view during comparisons. Defect locations
        -- vary between tip and back so they need their own inspection angle.
        if d~=9 then return end
        m.manual=nil
        m.face=m.tags[d].face
    else return end
    m.spin=nil
end
function M.action(g,k,i)
    if g.mix then edit(g,k,i) return end
    if k=="mix" then startMix(g,g.compare and g.mine or M.sample(g.index)) return end
    if k=="tier" then g.index=i
    elseif k=="samplePrev" then g.index=math.max(1,g.index-1)
    elseif k=="sampleNext" then g.index=math.min(#M.bands,g.index+1)
    elseif k=="look" then g.face=i
    elseif k=="trait" then g.detail=i g.face=g.tags[i].face
    elseif k=="compareMine" and g.mine then
        g.compare=not g.compare
        if g.compare then g.index=M.tier(g.mine) end
    elseif k=="swapMine" and g.items then
        g.mine=g.mine==g.items.a and g.items.b or g.items.a
        g.compare=true g.index=M.tier(g.mine)
    else return end
    if k~="look" and k~="trait" then refresh(g) end
    g.manual=k=="look"
    g.spin=nil g.age=0
end
function M.pose(g)
    local m=g.mix or g
    local w=m.w or M.sample(g.index)
    local face=m.face
    local yaw=face==5 and 180 or face==2 and 90 or 0
    local tilt=face==3 and -90 or face==4 and 90 or 0
    if not m.manual then
        if m.detail==7 then tilt=58
        elseif m.detail==3 then yaw=180/Data.tipRibs(w)
        elseif m.detail==6 then tilt=-16 end
    end
    return {place="study",fruit=w,pair=not g.mix and g.compare and g.mine or nil,face=face,kind="bare",
        yaw=yaw,tilt=tilt,spin=m.spin,lift=g.mix and 11 or 0,
        zoom=g.mix and .55+w.edge*.0094 or 1-.05*math.exp(-g.age*13)}
end
return M
