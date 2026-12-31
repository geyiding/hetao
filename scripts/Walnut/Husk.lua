-- Low frequency pressure of the shell against the uncut green skin.
-- All directions are local to the fruit, with the front at -Z as in sculpt.mjs.
local Shape=require("Walnut/Shape")
local Compare=require("Walnut/Compare")
local H={}
local sin,cos,sqrt,max,min=math.sin,math.cos,math.sqrt,math.max,math.min
local function smooth(x)
    x=min(1,max(0,x))
    return x*x*(3-2*x)
end

-- The uneven sculpts warp the longitude *before* evaluating the seam.
-- Invert that warp once, leaving the tiny wood grain fluctuations under the skin.
local axes={}
for i,code in ipairs({2,3,3,3,4,4}) do
    local list={}
    for j=0,code-1 do
        local target=2*math.pi*j/code
        local a=target
        if i==3 or i==5 then
            for _=1,5 do
                a=a-(a+.47*sin(a)+.13*sin(2*a+.5)-target)/(1+.47*cos(a)+.26*cos(2*a+.5))
            end
        end
        list[j+1]={sin(a),-cos(a)}
    end
    axes[i]=list
end

-- Computed on binding, never written to a fruit or rolled from the market RNG.
function H.profile(w)
    local edge=Shape.edgeCode(w)
    if edge<3 or not w.outer or not w.edge then return end
    -- Diameter difference is two layers of flesh. Thick flesh damps both
    -- the projection of the rails and the off-centre shoulder silhouette.
    local gap=(w.outer-w.edge)*.5
    local lift=.094*(1-smooth((gap-4.6)/4.3))
    if lift<.003 then return end
    local rib,frame=Shape.codes(w)
    local flip=Compare.variant(w)
    local sx=flip%2==1 and -1 or 1
    local sz=flip>=2 and -1 or 1
    local depth=.916*1.045/1.015*(w.belly or w.edge)/w.edge
    local p={x={0,0,0,0},z={0,0,0,0},height={0,0,0,0},
        short=rib==2,lean=lift*(3-frame)*.48,sharp=rib>=5 and 4 or 3}
    for j,d in ipairs(axes[rib]) do
        local x,z=d[1]*sx,d[2]*sz*depth
        local len=sqrt(x*x+z*z)
        p.x[j],p.z[j]=x/len,z/len
        -- The uneven-width shell widens the front rail before reflection.
        p.height[j]=lift*(edge==4 and smooth((-d[2]-.12)/.88) or 1)
    end
    return p
end

-- Same radial deformation as Fruit.shader. Used only for rubbing on a raised
-- envelope; keep the original normalized direction for the persistent mask.
function H.rise(p,x,y,z)
    local shoulder=p.lean*smooth((y+.12)/.84)
    x=x-shoulder*(1-y*y)
    local span=sqrt(x*x+z*z)
    if span<.001 then return 0 end
    local u,v=x/span,z/span
    local spread=p.short and smooth((y+.11)/.82) or 1
    local sum=.68*shoulder*u
    for j=1,4 do
        local weight=p.height[j]
        if weight>0 then
            local dx,dz=p.x[j],p.z[j]
            if p.short then
                if j==1 then weight=weight*smooth((y+.05)/.48)
                else
                    dz=dz*spread
                    dx=(dx<0 and -1 or 1)*sqrt(1-dz*dz)
                end
            end
            local distance=p.sharp*(1-u*dx-v*dz)
            local a,b=max(0,1-distance),max(0,1-4*distance)
            sum=sum+weight*(.72*a*a*a+.28*b*b*b)
        end
    end
    return sum*(1-y*y*y*y)
end
return H
