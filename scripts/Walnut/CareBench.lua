-- Private to the business warehouse. Daily-capped smooth progressive patina workbench.
local C=require("Walnut/Care")
local D=require("Walnut/Data")
local Audio=require("Walnut/Audio")
local Stage=require("Walnut/StageWidget")
local Telemetry=require("Walnut/Telemetry")
local B={}
local min,max,sin=math.min,math.max,math.sin

local function selectSide(app,side,returnTo)
    local item=app.s.bag[app.index]
    local w=side==2 and item.b or item.a or item
    local prev=app.bench
    local spin=prev and prev.spin or Quaternion(0,0,39)*Quaternion(0,-16,0)
    app.bench={
        item=item,w=w,side=side,
        tool="rub",stage=C.stage(w),doneToday=C.doneToday(w),age=0,spin=spin,
        returnTo=returnTo or (prev and prev.returnTo) or "detail",
        autoRub=false,
    }
    app.down=nil
    app.velocity=0
end

function B.enter(app,returnTo)
    local item=app.s.bag[app.index]
    if not app.s.business or app.s.stage~="market" or app.page~="bag" or not item or app.modal then return end
    if item.reserved then app:message("配对核实后再来盘玩") return end
    app.fx=nil
    selectSide(app,1,returnTo or "detail")
end

function B.save(app,coalesce)
    local b=app.bench
    if b and b.dirty then
        if coalesce and b.lastSave and b.age-b.lastSave<(app.store.quiet or .4) then return end
        b.dirty,b.since=nil,nil
        b.lastSave=b.age
        if not app.store:commit("care",app.index) then app:message(app.store.status) end
    end
end

function B.cancel(app,coalesce)
    local b=app.bench
    if b then
        b.point,b.compare,b.cursor=nil,nil,nil
        B.save(app,coalesce)
    end
end

local function leaveBench(app,forceCatalog)
    local b=app.bench
    local target=forceCatalog and "catalog" or (b and b.returnTo) or "detail"
    local item=b and b.item
    B.save(app)
    app.bench=nil
    if target=="catalog" then
        app.modal="catalog"
        if item then
            app.catalogFruit=item
            app.catalogLocate=true
        end
    end
end

function B.act(app,k,i)
    local b=app.bench
    B.cancel(app)
    if k=="careStep" then
        b.lesson=b.lesson~=i and i or nil
        b.lessonEnd=b.age+5.5
    elseif k=="side" and b.item.b then
        selectSide(app,i,b.returnTo)
    elseif k=="dryFast" then
        if not b.airy and C.wet(b.w)>0 then
            b.airy=C.wet(b.w)
            b.start=b.age
        end
    elseif k=="patinaStyle" and i>=1 and i<=#C.styles then
        b.w.patinaStyle=i
        b.dirty=true
        B.save(app)
        Audio.play("pick",.45)
    elseif k=="autoRub" then
        if C.wet(b.w)>0 then
            b.airy=C.wet(b.w)
            b.start=b.age
        elseif b.stage>=5 then
            app:message("已玉化大成，无需再盘")
        elseif C.doneToday(b.w) then
            app:message("今日盘玩已完成，明天再来继续养色")
        else
            b.autoRub=not b.autoRub
            Audio.play("pick",.45)
        end
    elseif k=="careBack" then
        leaveBench(app,false)
        return true
    elseif k=="putAway" then
        leaveBench(app,true)
        return true
    else
        leaveBench(app,false)
        return false
    end
    return true
end

function B.down(app,d,x,y)
    local b=app.bench
    if d.key~="careStep" then b.lesson=nil end
    if d.id=="original" then b.compare=true return end
    if d.id~="careFruit" then return end
    d.touched=Stage.shellPoint(x,y)~=nil
    d.tool=d.touched and not b.airy and C.wet(b.w)<=0 and b.stage~=5 and not C.doneToday(b.w) and "rub" or nil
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
        local k=d.tool and .48 or .62
        local delta=Quaternion(-dy*k,0,0)*Quaternion(0,-dx*k,0)
        b.spin=b.spin and (delta*b.spin):Normalized() or delta
        if d.tool then
            local point=Stage.shellPoint(x,y)
            b.point=point
            b.cursor=point and {x=x,y=y} or nil
            if point and d.touched and d.dist>3 then
                local w=b.w
                local len=min(140,math.sqrt(dx*dx+dy*dy))
                -- Normalized so a few relaxed rubs (~320px drag) cleanly reach 100% of today's quota.
                local rate=max(.35,C.dayQuota(w)/320)
                d.spare=d.spare+len*rate
                local units=math.floor(d.spare)
                d.spare=d.spare-units
                if units>=1 and C.stroke(w,"rub",units) then
                    b.dirty=true
                    b.since=b.since or b.age
                    b.last=b.age
                    if b.age-(b.sound or -1)>.24 then
                        Audio.play("pick",.30)
                        b.sound=b.age
                    end
                end
            end
            d.touched=point~=nil
        end
    end
    if phase=="Up" then
        app.down=nil
        B.cancel(app,true)
    end
    return true
end

function B.tick(app,dt)
    local b=app.bench
    b.age=b.age+dt
    if b.lesson and b.age>=b.lessonEnd then b.lesson=nil end
    if b.airy and (b.age-b.start>=2.0 or C.wet(b.w)==0) then
        b.airy=nil
        b.dirty=C.dry(b.w)
        b.doneToday=C.doneToday(b.w)
        B.save(app)
    end
    -- Effortless daily auto-rub: turns walnut smoothly and finishes today's 100% quota in ~2.6s.
    if b.autoRub and not b.airy and C.wet(b.w)<=0 and b.stage<5 and not C.doneToday(b.w) then
        local q=Quaternion(dt*18,dt*52,0)
        b.spin=b.spin and (q*b.spin):Normalized() or q
        local speed=max(45,C.dayQuota(b.w)/2.6)
        b.autoSpare=(b.autoSpare or 0)+dt*speed
        local units=math.floor(b.autoSpare)
        if units>=1 then
            b.autoSpare=b.autoSpare-units
            if C.stroke(b.w,"rub",units) then
                b.dirty=true
                if b.age-(b.sound or -1)>.40 then
                    Audio.play("pick",.22)
                    b.sound=b.age
                end
            end
        end
    end
    if b.dirty then
        b.since=b.since or b.age
        local idle=not app.down and not b.autoRub and b.age-(b.last or 0)>=(app.store.quiet or .4)
        if idle or b.age-b.since>=(b.autoRub and 1.2 or 2) then B.save(app) end
    end
    local stage=C.stage(b.w)
    local doneNow=C.doneToday(b.w)
    if stage~=b.stage then
        b.stage,b.reveal=stage,b.age
        if stage==5 then
            b.autoRub=false
            b.doneToday=true
            B.save(app)
            Telemetry.trackCareDailyDone(D.title(b.w),C.styleInfo(b.w).name,C.progress(b.w),C.stages[stage],C.appraise(b.w))
            Telemetry.milestone("new_user","首次完成今日盘玩")
            app:message("已玉化大成！身价涨至 ¥"..tostring(C.appraise(b.w)))
        end
        Audio.play(stage==5 and "big" or "ding",.7)
    elseif doneNow and not b.doneToday then
        b.doneToday=true
        b.autoRub=false
        b.reveal=b.age
        B.save(app)
        Telemetry.trackCareDailyDone(D.title(b.w),C.styleInfo(b.w).name,C.progress(b.w),C.stages[stage],C.appraise(b.w))
        Telemetry.milestone("new_user","首次完成今日盘玩")
        Audio.play("ding",.75)
        app:message("今日盘玩已完成！皮色已润深，明天再来继续养")
    end
end

function B.pose(app)
    local b=app.bench
    local age=b.age
    local look=b.compare and "raw" or b.airy and b.airy*max(0,1-(age-b.start)/2.0) or nil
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
