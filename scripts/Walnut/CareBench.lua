-- Private to the business warehouse. A pair keeps two independent histories.
local C=require("Walnut/Care")
local Audio=require("Walnut/Audio")
local Stage=require("Walnut/StageWidget")
local B={}
local min,max,sin=math.min,math.max,math.sin

local function selectSide(app,side)
    local item=app.s.bag[app.index]
    local w=side==2 and item.b or item.a or item
    -- Let the broad edge cross the light. Keep the same angle when swapping
    -- sides so the two pieces can be inspected without reorienting them.
    local spin=app.bench and app.bench.spin or Quaternion(0,0,39)*Quaternion(0,-16,0)
    app.bench={item=item,w=w,side=side,tool=C.nextTool(w),stage=C.stage(w),age=0,spin=spin}
    app.down=nil
    app.velocity=0
end
function B.enter(app)
    local item=app.s.bag[app.index]
    if not app.s.business or app.s.stage~="market" or app.page~="bag" or not item or app.modal then return end
    if item.reserved then app:message("配对核实后再来盘玩") return end
    app.fx=nil
    selectSide(app,1)
end
function B.save(app)
    local b=app.bench
    if b and b.dirty then
        b.dirty=nil
        if not app.store:commit() then app:message(app.store.status) end
    end
end
function B.cancel(app)
    local b=app.bench
    if b then
        b.point,b.compare,b.cursor=nil,nil,nil
        B.save(app)
    end
end
function B.act(app,k,i)
    local b=app.bench
    B.cancel(app)
    if k=="careStep" then
        b.lesson=b.lesson~=i and i or nil
        b.lessonEnd=b.age+5.5
    elseif k=="side" and b.item.b then selectSide(app,i)
    elseif k=="dryFast" then
        if not b.airy and C.wet(b.w)>0 then
            b.airy=C.wet(b.w)
            b.start=b.age
        end
    elseif k=="careBrush" or k=="careHand" then
        b.tool=k=="careHand" and "hand" or "brush"
    else
        app.bench=nil
        return k=="careBack"
    end
    return true
end
function B.down(app,d,x,y)
    local b=app.bench
    if d.key~="careStep" then b.lesson=nil end
    if d.id=="original" then b.compare=true return end
    if d.id~="careFruit" then return end
    d.touched=Stage.shellPoint(x,y)~=nil
    d.tool=d.touched and not b.airy and C.wet(b.w)<=0 and b.stage~=5 and b.tool or nil
    d.savedAt=app.clock
    d.spare=0
end
function B.drag(app,d,x,y,dx,dy,phase)
    local b=app.bench
    if d.id=="original" then
        if phase=="Up" then b.compare=nil app.down=nil end
        return true
    end
    if d.id~="careFruit" then return false end
    if dx~=0 or dy~=0 then
        if d.tool~="brush" then
            local k=d.tool=="hand" and .46 or .62
            local delta=Quaternion(-dy*k,0,0)*Quaternion(0,-dx*k,0)
            b.spin=b.spin and (delta*b.spin):Normalized() or delta
        end
        if d.tool then
            local point=Stage.shellPoint(x,y)
            b.point=point
            b.cursor=point and {x=x,y=y} or nil
            if point and d.touched and d.dist>3 then
                local w=b.w
                local len=min(138,math.sqrt(dx*dx+dy*dy))
                d.spare=d.spare+len*.55
                local units=math.floor(d.spare)
                d.spare=d.spare-units
                if C.stroke(w,d.tool,units) then
                    b.dirty=true
                    b.last=b.age
                    if b.age-(b.sound or -1)>.27 then
                        Audio.play(d.tool=="brush" and "slide" or "pick",.32)
                        b.sound=b.age
                    end
                end
            end
            d.touched=point~=nil
        end
    end
    if phase=="Up" then
        app.down=nil
        B.cancel(app)
    end
    return true
end
function B.tick(app,dt)
    local b=app.bench
    b.age=b.age+dt
    if b.lesson and b.age>=b.lessonEnd then b.lesson=nil end
    if b.airy and (b.age-b.start>=2.4 or C.wet(b.w)==0) then
        b.airy=nil
        b.dirty=C.dry(b.w)
        B.save(app)
    end
    if app.down and app.down.savedAt and app.clock-app.down.savedAt>2.5 then
        B.save(app)
        app.down.savedAt=app.clock
    end
    local stage=C.stage(b.w)
    if stage~=b.stage then
        b.stage,b.reveal=stage,b.age
        Audio.play(stage==5 and "big" or "ding",.7)
    end
end
function B.pose(app)
    local b=app.bench
    local age=b.age
    local look=b.compare and "raw" or b.airy and b.airy*max(0,1-(age-b.start)/2.4) or nil
    local t=b.reveal and age-b.reveal or 10
    local size=math.min(1.33,(app.h*.486-106)/214)
    local _,r,cy=Stage.layout(app.h)
    local support=Stage.restHeight(b.w,b.spin,19,-10)
    local cy2=app.h*.49-r*size*support+2
    local spec={kind="bare",place="bench",fruit=b.w,spin=b.spin,zoom=size,yaw=19,tilt=-10,
        patina=look,motion=sin(age*.95)*.57,lift=cy-cy2,t=t,contact=b.point}
    if t<.92 then spec.sweep=-1.55+3.1*t/.92 end
    Stage.show(spec)
end
return B
