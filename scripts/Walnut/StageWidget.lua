-- A standing orthographic camera, one layer of uncut fruit and independently animated peel sectors.
local Stage = {}
local Data=require("Walnut/Data")
local Care=require("Walnut/Care")
local Shape=require("Walnut/Shape")
local Rub=require("Walnut/Rub")
local Compare=require("Walnut/Compare")
local Husk=require("Walnut/Husk")
local sin, cos, min, max, pi = math.sin, math.cos, math.min, math.max, math.pi
local paths = {
    "Models/Pit1.mdl","Models/Pit2.mdl","Models/Pit3.mdl","Models/Pit4.mdl",
    "Models/Pit5.mdl","Models/Pit6.mdl","Models/Pit7.mdl","Models/Pit8.mdl","Models/Pit9.mdl","Models/Pit10.mdl","Models/Pit11.mdl",
}
-- The warehouse can show twelve pieces at once. Their low-resolution meshes
-- are sampled from the same carved surfaces and carry both material masks.
local drawerPaths = {
    "Models/DrawerPit1.mdl","Models/DrawerPit2.mdl","Models/DrawerPit3.mdl","Models/DrawerPit4.mdl",
    "Models/DrawerPit5.mdl","Models/DrawerPit6.mdl","Models/DrawerPit7.mdl","Models/DrawerPit8.mdl",
    "Models/DrawerPit9.mdl","Models/DrawerPit10.mdl","Models/DrawerPit11.mdl",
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
Stage.places={
    market={"Textures/Market.png",1}, dealer={"Textures/Dealer.jpg",.81},
    vault={"Textures/Vault.jpg",.964}, arena={"Textures/Arena.jpg",.87},
    study={"Textures/Study.jpg",.916}, bench={"Textures/Vault.jpg",.964},
}
function Stage.place(key)
    if Stage.placeKey==key then return end
    local info=Stage.places[key]
    local tex=cache:GetResource("Texture2D",info[1])
    if not tex then return end
    Stage.placeKey=key
    Stage.bg:SetSurfaceTexture("market_tex",tex)
    uniform(Stage.bg,"u_scene",info[2],key=="arena" and 1 or 0,key=="bench" and 2 or key=="vault" and 1 or 0,key=="study" and 1 or 0)
end
function Stage.init()
    local s=Scene()
    Stage.scene=s
    Stage.octree=s:CreateComponent("Octree")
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
    Stage.placeKey=nil
    Stage.table=mesh(s,"Models/Backdrop.mdl",bg)
    Stage.table.position=Vector3(0,0,5)
    Stage.bg=bg
    Stage.place("market")
    local steel=material(shader)
    uniform(steel,"u_fruit",4,0,0,0)
    Stage.knife=mesh(s,"Models/Knife.mdl",steel)
    Stage.actors={actor(s),actor(s),actor(s)}
    -- This is numeric vertex data. Read the original bytes without sRGB
    -- conversion, mip generation or texture quality scaling.
    local reliefImg=cache:GetResource("Image","Textures/ShellRelief.png")
    if reliefImg then
        Stage.relief=Texture2D:new()
        Stage.relief:SetNumLevels(1)
        Stage.relief:SetSRGB(false)
        Stage.relief:SetFilterMode(FILTER_NEAREST)
        Stage.relief:SetData(reliefImg,false)
    else
        Stage.relief=cache:GetResource("Texture2D","Textures/ShellRelief.png")
        if Stage.relief then
            Stage.relief:SetFilterMode(FILTER_NEAREST)
        end
    end
    Stage.mask=Image:new()
    Stage.mask:SetSize(Rub.W+1,Rub.H+1,4)
    Stage.texture=Texture2D:new()
    Stage.texture:SetNumLevels(1)
    Stage.texture:SetSRGB(false)
    Stage.texture:SetFilterMode(FILTER_BILINEAR)
    Stage.maskRows,Stage.cleanRows={},{}
    Stage.ink={}
    for i=0,63 do Stage.ink[i]=Color(i/63,0,0,1) end
    Stage.texture:SetData(Stage.mask,false)
    Stage.actors[1].core:SetSurfaceTexture("rub_depth",Stage.texture)
    Stage.actors[1].skin:SetSurfaceTexture("rub_depth",Stage.texture)
    Stage.thumbs={}
    Stage.slotCards={}
    Stage.slotTex={}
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
function Stage.contact(x,y,initial)
    local actor=Stage.actors[1]
    local node=actor.node
    local p=Vector3((x-195)*.01,(Stage.h*.5-y)*.01,0)
    local a=node:WorldToLocal(p)
    local d=(node:WorldToLocal(p+Vector3(0,0,-1))-a):Normalized()
    local b=a:DotProduct(d)
    local det=1-a:DotProduct(a)+b*b
    -- A spherical envelope alone over-picks the hollow at the stem and the
    -- irregular rim. Confirm the initial gesture against the displayed mesh.
    local profile=actor.envelope
    local radius=1
    local missed=false
    if initial and det<.38 then
        if det<-.32 then return nil end
        local hit=Stage.octree:RaycastSingle(Ray(p+Vector3(0,0,-5),Vector3(0,0,1)),RAY_TRIANGLE,8,DRAWABLE_GEOMETRY)
        if hit and hit.drawable then
            local base=node:WorldToLocal(hit.position)
            if not profile then return base:Normalized() end
            radius=math.sqrt(base:DotProduct(base))
        elseif not profile then return nil
        else missed=true end
    end
    if profile then
        -- Engine triangle picks see only the neutral mesh. Refine the ray
        -- against the shader envelope, including a raised rim outside it.
        local closest=a-d*b
        local distance2=closest:DotProduct(closest)
        if distance2>1.32 then return nil end
        local t=math.sqrt(max(0,radius*radius-distance2))
        for _=1,3 do
            local inv=1/math.sqrt(max(.000001,distance2+t*t))
            local rise=Husk.rise(profile,(closest.x+d.x*t)*inv,(closest.y+d.y*t)*inv,(closest.z+d.z*t)*inv)
            local r=radius*(1+rise)
            if r*r<distance2 or (missed and rise<=0) then return nil end
            t=math.sqrt(r*r-distance2)
        end
        return (closest+d*t):Normalized()
    end
    if det<0 then return nil end
    return a+d*(math.sqrt(det)-b)
end
-- Only the actual shell can be rubbed. A drag starting outside rotates the model.
function Stage.shellPoint(x,y)
    local p=Vector3((x-195)*.01,(Stage.h*.5-y)*.01,-5)
    local hit=Stage.octree:RaycastSingle(Ray(p,Vector3(0,0,1)),RAY_TRIANGLE,7,DRAWABLE_GEOMETRY)
    if hit and hit.drawable then return Stage.actors[1].pit:WorldToLocal(hit.position):Normalized() end
end
local function upload(r)
    if Stage.source==r and Stage.revision==r.rev then return end
    if Stage.source~=r then Rub.repairCapLip(r) end
    for j,row in ipairs(r.rows) do
        local clean=r.clean and r.clean[j] or false
        if row~=Stage.maskRows[j] or clean~=Stage.cleanRows[j] then
            local old,oldClean=Stage.maskRows[j],Stage.cleanRows[j]
            for i=0,Rub.W do
                local k=i%Rub.W+1
                if not old or old:byte(k)~=row:byte(k) or (not oldClean)~=(not clean)
                    or (clean and oldClean:byte(k)~=clean:byte(k)) then
                    local ink=Stage.ink[row:byte(k)-48]
                    ink.g=clean and (clean:byte(k)-48)/63 or 1
                    Stage.mask:SetPixel(i,j-1,ink)
                end
            end
            Stage.maskRows[j],Stage.cleanRows[j]=row,clean
        end
    end
    Stage.texture:SetData(Stage.mask,false)
    Stage.source,Stage.revision=r,r.rev
end
local function varietyShaderParams(f)
    local v=Data.varieties[f.type or 1]
    local trans=(v and v.translucency) or .75
    return Care.style(f)-1, trans, 0, f.ripe or 0
end
-- Cultivar relief slots follow devtools/sculpt.mjs. Never sample a relief
-- baked for a different topology (especially on short or uneven ribs).
local function studyTile(f,idx)
    if not f.tree then return 0 end
    if f.type==12 then return (f.pattern==2 and 5 or 11)+idx-6 end
    if f.type==7 and f.pattern==1 then return 1 end
    local tri=idx==7 and 0 or idx==9 and 1 or idx==10 and 2
    if f.type==8 and f.pattern==3 then return tri and 17+tri or 2 end
    if f.type==9 and f.pattern==4 then return tri and 20+tri or 3 end
    if f.type==11 and f.pattern==2 then return 4 end
    return 0
end
local function shell(mat,f,idx)
    mat:SetSurfaceTexture("shell_relief",Stage.relief)
    local tile=studyTile(f,idx)
    if tile>0 then
        if not Stage.studyRelief then
            local tex=Texture2D:new()
            tex:SetNumLevels(1)
            tex:SetSRGB(false)
            tex:SetFilterMode(FILTER_NEAREST)
            tex:SetData(cache:GetResource("Image","Textures/GuideRelief.png"),false)
            Stage.studyRelief=tex
        end
        mat:SetSurfaceTexture("study_relief",Stage.studyRelief)
    end
    uniform(mat,"u_study",f.tree and f.type or 0,tile,(f.skinGrade or 2)-2,(f.oil or 2)-2)
    uniform(mat,"u_fruit",1,f.tone,f.defect,f.seed*.001)
    uniform(mat,"u_ripe",varietyShaderParams(f))
    uniform(mat,"u_shape",Shape.codes(f))
    local b=Compare.bounds(f)
    uniform(mat,"u_min",b[1],b[3],b[5],idx-1)
    uniform(mat,"u_max",b[2],b[4],b[6],Shape.edgeTrait(f).spread)
end
local function huskParams(mat,f)
    uniform(mat,"u_ripe",f.huskBruise and 1 or 0,f.huskPinhole and 1 or 0,(f.tint or .5)<.44 and 1 or 0,0)
    local p=Husk.profile(f)
    if not p then
        uniform(mat,"u_husk",0,0,0,0)
        return
    end
    uniform(mat,"u_railX",table.unpack(p.x))
    uniform(mat,"u_railZ",table.unpack(p.z))
    uniform(mat,"u_lift",table.unpack(p.height))
    uniform(mat,"u_husk",p.sharp,p.short and 1 or 0,p.lean,0)
    return p
end
local function bind(o,f)
    if o.f==f then return end
    o.f=f
    o.wear=nil
    local idx=Compare.index(f)
    o.variant=Compare.variant(f)
    o.obj.model=cache:GetResource("Model",paths[idx])
    uniform(o.skin,"u_fruit",0,f.tint,f.spots,f.seed*.001)
    o.husk=huskParams(o.skin,f)
    shell(o.core,f,idx)
end
local function finish(mat,w,look,motion)
    local water,top,low=Care.material(w,look)
    uniform(mat,"u_care",water,top,low,motion or 0)
    uniform(mat,"u_ripe",varietyShaderParams(w))
end
local function pileOf(f)
    return (f.shortRib or (f.ribs or 2)>2) and .95 or Data.varieties[f.type].pile
end
-- Approximate support of the oriented shell on the mat. The model origin
-- varies by cultivar and the base is usually flatter than the crown.
function Stage.restHeight(f,spin,yaw,tilt)
    local t=Compare.bounds(f)
    local base=Quaternion(tilt,yaw,0)
    local q=spin and spin*base or base
    local x=(q*Vector3(1,0,0)).y
    local y=(q*Vector3(0,1,0)).y
    local z=(q*Vector3(0,0,1)).y
    x=x*.92*t[x>=0 and 1 or 2]
    y=y*.92*f.height/(f.edge*(pileOf(f)+.025))*t[y>=0 and 3 or 4]
    z=z*.92*f.belly/f.edge*1.045*t[z>=0 and 5 or 6]
    return math.sqrt(x*x+y*y+z*z)
end
local function pose(o,f,x,y,r,yaw,tilt,kind,time,sweep,patina,spin)
    if o.visible~=(f~=nil) then o.node:SetDeepEnabled(f~=nil) o.visible=f~=nil end
    if not f then return end
    bind(o,f)
    local green=kind=="green"
    local wash=kind=="wash"
    local bare=kind=="bare" or wash
    o.envelope=not bare and o.husk or nil
    local lifting=kind=="split"
    local strip=kind=="strip"
    local rub=(wash or not bare) and not green and (f.rub or (strip and o.wear)) or nil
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
        local pile=pileOf(f)
        local height=.89/(pile+.059)
        local natural=.92*shape/(f.form*(pile+.025))
        local py,pz=height+(natural-height)*unveil,k*f.belly/f.edge*1.045
        if f.tree then
            local b=Compare.bounds(f)
            local span=k*(b[2]-b[1])
            py=py+(span*shape/(f.form*(b[4]-b[3]))-py)*unveil
            pz=pz+(span*f.belly/f.edge/(b[6]-b[5])-pz)*unveil
        end
        o.pit.scale=Vector3(k,py,pz)
        local wet=rub and rub.clean and (wash and 1-Stage.sweepClean or 1) or 0
        uniform(o.core,"u_pulp",k,py,pz,wet)
        uniform(o.core,"u_finish",o.variant,sweep or -2,sweep and .75 or 0,f.pattern)
        finish(o.core,f,kind~="bare" and "wet" or patina,Stage.motion)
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
-- Inventory miniatures use the very same shell, shape and pigment as inspection.
-- Only visible slots allocate nodes, shared between the warehouse and street.
local function preview(id,w,green,x,y,r,front)
    local item=Stage.thumbs[id]
    if not w then if item then item.root.enabled=false end return end
    if not item then
        local mat=material(shader)
        local n,obj=mesh(Stage.scene,"Models/Green.mdl",mat)
        item={root=n,obj=obj,mat=mat}
        Stage.thumbs[id]=item
    end
    item.root.enabled=true
    if item.w~=w or item.green~=green then
        item.w,item.green=w,green
        local mat=item.mat
        if green then
            item.obj.model=cache:GetResource("Model","Models/Green.mdl")
            uniform(mat,"u_fruit",0,w.tint,w.spots,w.seed*.001)
            huskParams(mat,w)
        else
            item.obj.model=cache:GetResource("Model",drawerPaths[Compare.index(w)])
            shell(mat,w,Compare.index(w))
            uniform(mat,"u_finish",Compare.variant(w),-2,0,w.pattern)
        end
    end
    if not green then finish(item.mat,w) end
    local scale=r*.01
    local k=green and w.form or math.min(1.15,w.height/w.edge)
    item.root.scale=Vector3(scale,k*scale,scale)
    item.root.position=Vector3((x-195)*.01,(Stage.h*.5-y)*.01,front and -4 or -1)
    item.root.rotation=front and Quaternion(-12,0,0) or Quaternion(-22,id%2==0 and -18 or 18,0)
end
local SLOT_BGS={
    sealed="image/slot_bg/sealed_20261230072314.png",
    common="image/slot_bg/common_20261230072258.png",
    fine="image/slot_bg/fine_20261230072300.png",
    rare="image/slot_bg/rare_20261230072255.png",
    epic="image/slot_bg/epic_20261230072257.png",
    legendary="image/slot_bg/legendary_20261230072257.png",
}
local function slotTier(entry)
    if entry.sealed then return "sealed" end
    local v=(entry.fruit and Care.appraise(entry.fruit)) or 0
    if v>=6000 then return "legendary" end
    if v>=2000 then return "epic" end
    if v>=600 then return "rare" end
    if v>=200 then return "fine" end
    return "common"
end
local function slotCard(j,entry,selected)
    local card=Stage.slotCards[j]
    if not entry then
        if card then card.node.enabled=false end
        return
    end
    if not card then
        local mat=material("Shaders/BLGL/SlotCard.shader")
        local n=mesh(Stage.scene,"Models/Backdrop.mdl",mat)
        card={node=n,mat=mat,tier=nil}
        Stage.slotCards[j]=card
    end
    card.node.enabled=true
    local tier=entry.market and (entry.match and "fine" or "common") or slotTier(entry)
    if card.tier~=tier then
        local tex=Stage.slotTex[tier]
        if not tex then
            tex=cache:GetResource("Texture2D",SLOT_BGS[tier])
            Stage.slotTex[tier]=tex
        end
        if tex then
            card.mat:SetSurfaceTexture("card_tex",tex)
            card.tier=tier
        end
    end
    local sz=entry.size or entry.height or 84
    local height=entry.height or sz
    local cx,cy=entry.x+sz*.5,entry.y+height*.5
    card.node.position=Vector3((cx-195)*.01,(Stage.h*.5-cy)*.01,entry.front and -2.5 or .5)
    card.node.scale=Vector3(sz*.01,height*.01,1)
    uniform(card.mat,"u_card",selected and 1 or 0,(entry.fruit and entry.fruit.b) and 1 or 0,0,0)
end
local function drawSlots(drawers)
    if drawers and drawers.street and Stage.drawers==drawers then return end
    local prev=Stage.drawers
    Stage.drawers=drawers
    if drawers and drawers.street then
        for j=1,math.max(18,#drawers.slots,prev and #prev.slots or 0) do
            local e=drawers.slots[j]
            slotCard(j,e,e and e.match~=nil)
            if e then
                local w=e.fruit
                local radius=e.front and 47 or min(32,(e.height-31)*.425)
                preview(j,w,false,e.x+e.size/2,e.y+e.height/2,radius/max(1,w.height/w.edge),e.front)
            else preview(j,nil) end
        end
        return
    end
    if prev and prev.street then
        for j=10,#prev.slots do slotCard(j,nil) preview(j,nil) end
    end
    for j=1,9 do
        local entry=drawers and drawers.slots[j]
        local selected=(entry~=nil and drawers.selected==entry)
        slotCard(j,entry,selected)
        local w=entry and entry.fruit
        local cx,cy,sz=0,0,84
        if entry then
            sz=entry.size or entry.height or 84
            cx,cy=entry.x+sz*.5,entry.y+sz*.5
        end
        local pair=w and w.b
        local offX=pair and sz*.165 or 0
        local offY=pair and sz*.105 or 0
        local rad=pair and sz*.240 or sz*.322
        preview(j*2-1,w and (w.a or w),entry and entry.sealed,cx-offX,cy-offY,rad)
        preview(j*2,pair,false,cx+offX,cy+offY,sz*.240)
    end
end
function Stage.show(spec)
    drawSlots(spec.drawers)
    Stage.sweepClean=spec.sweepClean or 0
    Stage.motion=spec.motion or 0
    if spec.contact or Stage.touching then
        local q=spec.contact
        uniform(Stage.actors[1].core,"u_touch",q and q.x or 0,q and q.y or 0,q and q.z or 0,q and 1 or 0)
        Stage.touching=q~=nil
    end
    Stage.place(spec.place or "market")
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
    local mode=spec.place=="bench" and "care" or spec.lots and "lots" or not spec.fruit and "empty" or pair and "pair" or present and "green" or "single"
    if Stage.mode~=mode or Stage.lastH~=h then
        Stage.mode,Stage.lastH=mode,h
        uniform(Stage.bg,"u_shadow",spec.fruit and .5 or -1,spec.lots and (base-23)/h or mode=="care" and .49 or base/h,spec.lots and .14 or pair and .02 or .26,pair and .001 or .026)
        uniform(Stage.bg,"u_other",spec.lots and 1/6 or pair and .264 or present and .122 or -1,spec.lots and (base-23)/h or pair and base/h or .437,pair and .20 or .13,pair and .031 or .017)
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
    if spec.lots then
        for i=1,3 do
            local active=i==spec.selected
            local radius=active and 56 or 43
            local y=base-25-radius*(spec.lots[i].form*.94)-(active and 11 or 0)
            pose(a[i],spec.lots[i],65+130*(i-1),y,radius,active and yaw or 16*i,-14,"green",0,nil,false,active and spec.spin or nil)
        end
    elseif pair and spec.overlay then
        for i=1,3 do pose(a[i],nil) end
    elseif pair then
        local unit=Compare.scale(spec.fruit,pair,base,false)*size
        local face=spec.face or 1
        local bump=spec.pairBump or 0
        for i=1,2 do
            local w=i==1 and spec.fruit or pair
            local sx,sy,sz,ox,oy=Compare.fit(w,face,unit)
            local x=(i==1 and (103+bump) or (287-bump))+dx-ox
            local y=base-12+oy-lift
            pose(a[i],w,x,y,100,yaw,tilt,"bare",t,spec.sweep,spec.patina,spec.spin)
            a[i].pit.scale=Vector3(sx*.01,sy*.01/w.form,sz*.01)
        end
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
