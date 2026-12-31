local C=require("Walnut/Compare")
local D=require("Walnut/Data")
local function fruit()
    return {type=2,ribs=2,defect=0,edge=40.2,belly=36.7,height=32.9,weight=14.7,pattern=3,tone=.42,value=45,cost=60}
end
local a,b=fruit(),fruit()
-- 1) Different grain patterns must be rejected outright (authentic Wenwan rule).
b.edge,b.height,b.weight,b.value,b.cost,b.pattern=38.6,34.6,12.6,107,161,1
local pDiff,rDiff=D.pair(a,b,{[4]=true})
assert(not pDiff and rDiff=="筋纹不同，无法配对")
-- 2) Same grain but unbalanced weight (>1.5g / >12% of heavier) must also be rejected.
b.pattern=3
local pHeavy,rHeavy=D.pair(a,b,{})
assert(not pHeavy and rHeavy=="分量相差太大，手感失衡")
-- 3) Same grain & balanced weight within size tolerance forms a modest-premium 顺手对.
b.weight=13.5
local p=D.pair(a,b,{[4]=true})
assert(p and p.grade=="顺手对" and p.mult>=1.12 and p.mult<=1.35)
assert(C.summary(a,b):find("高1.7、窄1.6",1,true))
local left,right=fruit(),fruit()
for _,w in ipairs({left,right}) do w.tree,w.skinGrade,w.bone,w.oil=1,2,2,2 end
local perfect=D.pair(left,right,{})
right.skinGrade,right.oil=4,3
local other=D.pair(left,right,{})
assert(perfect.matchPct==100 and other.matchPct<perfect.matchPct and other.value<perfect.value)
assert(C.summary(a,b):find("高1.7、窄1.6",1,true))
local function near(x,y) assert(math.abs(x-y)<.0001) end
for i=1,11 do
    a.seed=i>=10 and 270 or 1
    a.type=i<=6 and i or 1
    a.ribs=(i==7 or i==10) and 3 or (i==8 or i==11) and 4 or 2
    a.shortRib=i==9
    assert(C.index(a)==i)
    for face=1,4 do
        local unit=C.scale(a,b,331,true)
        local points=C.outline(a,face,unit,195,320)
        local xl,xr,yt,yb=1e6,-1e6,1e6,-1e6
        for j=1,#points,2 do
            xl=math.min(xl,points[j]) xr=math.max(xr,points[j])
            yt=math.min(yt,points[j+1]) yb=math.max(yb,points[j+1])
        end
        local w,h=C.dims(a,face)
        near((xr-xl)/unit,w) near((yb-yt)/unit,h) near(yb,320)
        local sx,sy,sz=C.fit(a,face,unit)
        local bounds=C.bounds(a)
        near(sx*(bounds[2]-bounds[1])/unit,a.edge)
        near(sy*(bounds[4]-bounds[3])/unit,a.height)
        near(sz*(bounds[6]-bounds[5])/unit,a.belly)
    end
end
-- Verify the projected outline uses the same local axes as the material.
a.type,a.ribs,a.shortRib=2,2,false
for face=1,4 do
    a.seed=3
    local ref=C.outline(a,face,1,0,a.height)
    for variant=0,3 do
        a.seed=3+variant
        assert(C.variant(a)==variant)
        local path=C.outline(a,face,1,0,a.height)
        local _,height=C.dims(a,face)
        local sx=variant%2==1 and -1 or 1
        local sz=variant>=2 and -1 or 1
        local cy=a.height-height*.5
        for j=1,#ref,2 do
            near(path[j],ref[j]*(face==2 and sz or sx))
            near(path[j+1],cy+(ref[j+1]-cy)*(face>=3 and sz or 1))
        end
    end
end
a.shortRib=true
assert(C.variant(a)<2)
print("Comparison passed: 11 meshes x 4 views; 40.2 vs 38.6 sample net -1, material matching")
