-- A standing orthographic camera, one layer of uncut fruit and independently animated peel sectors.
local Stage = {}
local Rub=require("Walnut/Rub")
local sin, cos, min, max, pi = math.sin, math.cos, math.min, math.max, math.pi
local paths = {
    "Models/Pit1.mdl","Models/Pit2.mdl","Models/Pit3.mdl","Models/Pit4.mdl",
    "Models/Pit5.mdl","Models/Pit6.mdl","Models/Pit7.mdl","Models/Pit8.mdl","Models/Pit9.mdl",
}
local slices = {"Models/Peel0.mdl","Models/Peel1.mdl","Models/Peel2.mdl",
    "Models/Peel3.mdl","Models/Peel4.mdl","Models/Peel5.mdl"}
local shader = "Shaders/BLGL/Fruit.shader"
local function material(path)
    local m=Material:new()
    assert(m:SetSurfaceShader(path), "无法载入 "..path)
    return m
end
local function uniform(m,key,x,y,z,w)
    m:SetShaderParameter(key,Variant(Vector4(x,y,z,w)))
end
local function mesh(n,path,m)
    local child=n:CreateChild(path)
    local obj=child:CreateComponent("StaticModel")
    obj.model=cache:GetResource("Model",path)
    obj.material=m
    return child,obj
end
local function actor(scene)
    local root=scene:CreateChild("核桃")
    local skin,core,wood=material(shader),material(shader),material(shader)
    uniform(wood,"u_fruit",2,0,0,0)
    local g=mesh(root,"Models/Green.mdl",skin)
    local cap=mesh(root,"Models/Crown.mdl",skin)
    local stem=mesh(root,"Models/Stem.mdl",wood)
    local leafMat=material(shader)
    uniform(leafMat,"u_fruit",3,0,0,0)
    local leaf=mesh(root,"Models/Leaf.mdl",leafMat)
    local pit,obj=mesh(root,paths[1],core)
    local parts={}
    for i,path in ipairs(slices) do parts[i]=mesh(root,path,skin) end
    return {node=root,cap=cap,skin=skin,core=core,green=g,pit=pit,obj=obj,stem=stem,leaf=leaf,parts=parts}
end
function Stage.init()
    local s=Scene()
    Stage.scene=s
    s:CreateComponent("Octree")
    local zone=s:CreateChild("Room"):CreateComponent("Zone")
    zone.boundingBox=BoundingBox(Vector3(-60,-60,-60),Vector3(60,60,60))
    zone.fogStart,zone.fogEnd=40,80
    zone.fogColor=Color(.015,.01,.005)
    local node=s:CreateChild("Lens")
    node.position=Vector3(0,0,-12)
    local camera=node:CreateComponent("Camera")
    camera.orthographic=true
    camera.nearClip,camera.farClip=.1,60
    local vp=Viewport:new(s,camera)
    renderer:SetViewport(0,vp)
    Stage.camera,Stage.vp=camera,vp
    local bg=material("Shaders/BLGL/Market.shader")
    local tex=cache:GetResource("Texture2D","Textures/Market.png")
    -- Market.xml carries the sRGB flag at texture creation.
    bg:SetSurfaceTexture("market_tex",tex)
    Stage.table=mesh(s,"Models/Backdrop.mdl",bg)
    Stage.table.position=Vector3(0,0,5)
    Stage.bg=bg
    local steel=material(shader)
    uniform(steel,"u_fruit",4,0,0,0)
    Stage.knife=mesh(s,"Models/Knife.mdl",steel)
    Stage.actors={actor(s),actor(s),actor(s)}
    Stage.mask=Image:new()
    Stage.mask:SetSize(Rub.W+1,Rub.H+1,4)
    Stage.texture=Texture2D:new()
    Stage.texture:SetNumLevels(1)
    Stage.texture:SetSRGB(false)
    Stage.texture:SetFilterMode(FILTER_BILINEAR)
    Stage.maskRows={}
    Stage.ink={}
    for i=0,63 do Stage.ink[i]=Color(i/63,0,0,1) end
    Stage.texture:SetData(Stage.mask,false)
    Stage.actors[1].skin:SetSurfaceTexture("rub_depth",Stage.texture)
    Stage.light=-1
end
function Stage.resize(x,y,w,h,logicalH)
    Stage.vp:SetRect(IntRect(x,y,x+w,y+h))
    Stage.camera.orthoSize=logicalH*.01
    Stage.table.scale=Vector3(3.901,logicalH*.01+.002,1)
    Stage.h=logicalH
end
function Stage.layout(h)
    local base=h*.458
    local r=min(104,(base-123)*.455)
    return base,r,base-r*.91
end
-- Orthographic hit test in the fruit's local space, including its height and spin.
-- The outer envelope stays selectable after the surface has been rubbed away.
function Stage.contact(x,y)
    local node=Stage.actors[1].node
    local p=Vector3((x-195)*.01,(Stage.h*.5-y)*.01,0)
    local a=node:WorldToLocal(p)
    local d=(node:WorldToLocal(p+Vector3(0,0,-1))-a):Normalized()
    local b=a:DotProduct(d)
    local det=1-a:DotProduct(a)+b*b
    if det<0 then return nil end
    return a+d*(math.sqrt(det)-b)
end
local function upload(r)
    if Stage.source==r and Stage.revision==r.rev then return end
    for j,row in ipairs(r.rows) do
        if row~=Stage.maskRows[j] then
            for i=0,Rub.W do
                local k=i%Rub.W+1
                Stage.mask:SetPixel(i,j-1,Stage.ink[row:byte(k)-48])
            end
            Stage.maskRows[j]=row
        end
    end
    Stage.texture:SetData(Stage.mask,false)
    Stage.source,Stage.revision=r,r.rev
end
local function bind(o,f)
    if o.f==f then return end
    o.f=f
    o.wear=nil
    local idx=f.shortRib and 9 or f.ribs>2 and (f.ribs+4) or f.type
    o.obj.model=cache:GetResource("Model",paths[idx])
    uniform(o.skin,"u_fruit",0,f.tint,f.spots,f.seed*.001)
    uniform(o.core,"u_fruit",1,f.tone,f.defect,f.seed*.001)
end
local function pose(o,f,x,y,r,yaw,tilt,kind,time,sweep,patina,spin)
    if o.visible~=(f~=nil) then o.node:SetDeepEnabled(f~=nil) o.visible=f~=nil end
    if not f then return end
    bind(o,f)
    local green=kind=="green"
    local bare=kind=="bare"
    local lifting=kind=="split"
    local strip=kind=="strip"
    local rub=not bare and not green and (f.rub or (strip and o.wear)) or nil
    if rub then upload(rub) end
    if o.wear~=rub then
        o.wear=rub
        uniform(o.skin,"u_fruit",rub and -1 or 0,f.tint,f.spots,f.seed*.001)
    end
    local closed=kind=="knife" or (rub and not rub.cap and not strip and not lifting)
    if not strip then o.wasClosed=closed end
    local s=r*.01
    o.node.position=Vector3((x-195)*.01,(Stage.h*.5-y)*.01,0)
    local base=Quaternion(tilt,yaw,0)
    o.node.rotation=spin and spin*base or base
    o.node.scale=Vector3(s,s*f.form,s)
    o.green.enabled=green
    o.pit.enabled=not green and (not closed or rub~=nil) and (not lifting or time>.165)
    o.stem.enabled=green
    o.leaf.enabled=green and r>50 and f.tint<.81
    local lift=lifting and min(1,max(0,(time-.18)/.38)) or strip and min(1,time/.4) or 0
    o.cap.enabled=closed or (lifting or strip and o.wasClosed) and lift<1 or false
    if o.cap.enabled then
        o.cap.position=Vector3(-.94*lift,1.1*lift-.46*lift*lift,-.47*lift)
        o.cap.rotation=Quaternion(-16*lift,0,31*lift)
        local shrink=1-lift^3
        o.cap.scale=Vector3(shrink,shrink,shrink)
    end
    if not green then
        local unveil=bare and 1 or strip and min(1,time/.62) or 0
        local k=.714+.206*unveil
        local shape=f.height/f.edge
        local pile=(f.shortRib or f.ribs>2) and .95 or ({.91,.84,1.02,.96,.94,1.02})[f.type]
        local height=.89/(pile+.059)
        local natural=.92*shape/(f.form*(pile+.025))
        o.pit.scale=Vector3(k,height+(natural-height)*unveil,k*f.belly/f.edge*1.045)
        uniform(o.core,"u_finish",patina and 1 or unveil<.72 and (rub and -2 or -1) or 0,sweep or -2,sweep and .75 or 0,f.pattern)
    end
    for i,part in ipairs(o.parts) do
        local t=strip and min(1,max(0,(time-.035*math.abs(4-i))/.51)) or 0
        part.enabled=not green and not bare and t<1
        if part.enabled then
            local a=(i-1)*pi/3
            local dx=sin(a)*1.42*t
            local dz=-cos(a)*1.42*t
            part.position=Vector3(dx,.28*t-2.5*t*t,dz)
            part.rotation=Quaternion(t*97*cos(a),t*43,-t*110*sin(a))
            local k=1-.98*t*t*t
            part.scale=Vector3(k,k,k)
        end
    end
end
function Stage.cutLine(r,cy)
    -- Projection of the front lip of the transverse cut, at a 17 degree pitch.
    return 195-.45*r,195+.45*r,cy-.795*r
end
function Stage.show(spec)
    local h=Stage.h
    local base,r,cy=Stage.layout(h)
    local a=Stage.actors
    local t=spec.t or 0
    local yaw,tilt=spec.yaw or 0,spec.tilt or 12
    local light=spec.light or 0
    local lift=spec.lift or 0
    local dx=spec.dx or 0
    local pair=spec.pair
    local present=spec.kind=="green" and spec.left
    local mode=pair and "pair" or present and "green" or "single"
    if Stage.mode~=mode or Stage.lastH~=h then
        Stage.mode,Stage.lastH=mode,h
        uniform(Stage.bg,"u_shadow",.5,base/h,pair and .02 or .26,pair and .001 or .036)
        uniform(Stage.bg,"u_other",pair and .264 or present and .122 or -1,pair and base/h or .437,pair and .20 or .11,pair and .031 or .017)
    end
    if light~=Stage.light or light>0 then
        uniform(Stage.bg,"u_light",light,cy/h,t*2,0)
        Stage.light=light
    end
    local size=spec.zoom or 1
    local cutting=spec.kind=="split"
    Stage.knife.enabled=cutting and t<.345
    if Stage.knife.enabled then
        local q=cutting and min(1,t/.24) or 0
        local x0,x1,yy=Stage.cutLine(r,cy)
        local x=x0+(x1-x0)*q+max(0,t-.24)*1250
        local y=yy+sin(q*pi)*r*.079
        Stage.knife.position=Vector3((x-195)*.01,(h*.5-y)*.01,-1.29)
        Stage.knife.scale=Vector3(.95,.87,.95)
        Stage.knife.rotation=Quaternion(-7+q*12,3,9-q*5)
    end
    if pair then
        local rad=min(87,r*.9)
        local yy=base-rad*.91-lift
        pose(a[1],spec.fruit,103+dx,yy,rad*size,yaw-9,tilt,"bare",t,spec.sweep,spec.patina,spec.spin)
        pose(a[2],pair,287+dx,yy,rad*size,yaw+11,tilt,"bare",t,spec.sweep,spec.patina,spec.spin)
        pose(a[3],nil)
    else
        local side=present and 37 or 0
        if spec.kind=="green" then tilt=tilt-25 end
        pose(a[1],spec.fruit,195+dx,cy-lift,r*size,yaw,tilt,spec.kind,t,spec.sweep,spec.patina,spec.spin)
        pose(a[2],spec.left,47,.437*h-side*.89,side,-18,-18,"green",0)
        pose(a[3],spec.right,343,.437*h-side*.89,side,23,-17,"green",0)
    end
end
return Stage