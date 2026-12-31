local Profiles=require("Walnut/Profiles")
local D=require("Walnut/Data")
local C={}
local Shape=require("Walnut/Shape")
local abs,max,min=math.abs,math.max,math.min
function C.index(w)
    if w.shortRib then return 9 end
    if w.ribs<3 then
        local v=D.varieties[w.type]
        return (v and v.mesh) or math.min(6,math.max(1,w.type or 1))
    end
    local rib=Shape.codes(w)
    if rib==3 then return 10 elseif rib==5 then return 11 end
    return w.ribs+4
end
-- Stable per specimen. The back of a full two-rib shell is a different
-- set of branches. Keep the short third rib and crown-facing landmarks put.
function C.variant(w)
    local seed=w.seed or 0
    return (seed+1)%((w.ribs==2 and not w.shortRib) and 4 or 2)
end
function C.bounds(w) return Profiles[C.index(w)].bounds end
function C.dims(w,face)
    if face==2 then return w.belly,w.height end
    if face>=3 then return w.edge,w.belly end
    return w.edge,w.height
end
function C.scale(a,b,base,overlay)
    return min((overlay and 260 or 162)/max(a.edge,a.belly,b.edge,b.belly),
        (base-174)/max(a.height,b.height,a.belly,b.belly))
end
-- The same pixels/mm for both pieces. Off-centre mesh origins need compensating.
function C.fit(w,face,unit)
    local t=Profiles[C.index(w)].bounds
    local sx,sy,sz=unit*w.edge/(t[2]-t[1]),unit*w.height/(t[4]-t[3]),unit*w.belly/(t[6]-t[5])
    local x=face==2 and (t[5]+t[6])*sz/2 or (t[1]+t[2])*sx/2
    local y=face==3 and t[5]*sz or face==4 and -t[6]*sz or t[3]*sy
    return sx,sy,sz,x,y
end
function C.outline(w,face,unit,x,bottom)
    local profile=Profiles[C.index(w)][min(face,3)]
    local width,height=C.dims(w,face)
    local poly={}
    local variant=C.variant(w)
    local xSign=variant%2==1 and -1 or 1
    local zSign=variant>=2 and -1 or 1
    local x0,y0,x1,y1=1,1,-1,-1
    for j,r in ipairs(profile) do
        local angle=(j-1)*math.pi/48
        local dx=(face==2 and zSign or xSign)*r*math.cos(angle)
        local dy=(face>=3 and zSign or 1)*(face==4 and -1 or 1)*r*math.sin(angle)
        x0,y0,x1,y1=min(x0,dx),min(y0,dy),max(x1,dx),max(y1,dy)
        poly[2*j-1],poly[2*j]=dx,dy
    end
    for i=1,#poly,2 do
        poly[i]=x+unit*width*((poly[i]-x0)/(x1-x0)-.5)
        poly[i+1]=bottom-unit*height*(poly[i+1]-y0)/(y1-y0)
    end
    return poly
end
function C.summary(a,b)
    if a.type~=b.type then return "品种不同，先找同品种的单只" end
    if a.ribs~=b.ribs or (a.shortRib or false)~=(b.shortRib or false) then return "棱数不一致，不能配成一对" end
    if not D.validForPair(a) or not D.validForPair(b) then return "存在硬伤，不宜配对" end
    if (a.pattern or 1)~=(b.pattern or 1) then
        return "甲 "..(D.patterns[a.pattern or 1] or "异纹").." · 乙 "..(D.patterns[b.pattern or 1] or "异纹").."（筋纹不同，无法配对）"
    end
    local parts={}
    for _,spec in ipairs({{"edge","宽","窄"},{"height","高","矮"},{"belly","厚","薄"}}) do
        local d=b[spec[1]]-a[spec[1]]
        if abs(d)>.05 then parts[#parts+1]={abs(d),(d>0 and spec[2] or spec[3])..string.format("%.1f",abs(d))} end
    end
    table.sort(parts,function(l,r) return l[1]>r[1] end)
    local tone=abs(a.tone-b.tone)<.24 and "底色近" or "底色有差"
    local grain=D.patterns[a.pattern or 1] or "同纹"
    if #parts==0 then return "三围相同  ·  同为"..grain.."，"..tone end
    return "乙比甲"..parts[1][2]..(parts[2] and "、"..parts[2][2] or "").." mm  ·  同为"..grain.."，"..tone
end
return C
