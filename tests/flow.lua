-- Native UI callback coordinates, real file API under a private, randomly ported test game_path.
local onFrame=WalnutUpdate
local function target(name)
    for _,h in ipairs(app.hits) do if h.id==name then return h end end
    error("No action "..name.." on "..app.s.stage.." / "..app.page)
end
local function pointer(name,x,y)
    local a,b=surface:GetAbsoluteRect()
    surface["OnPointer"..name](surface,{x=x+a,y=y+b,pointerId=31,button=0})
end
local function tap(name)
    local t=target(name)
    local x,y=t.x+t.w*.5,t.y+t.h*.5
    assert(app:pick(x,y).id==name,"obstructed "..name)
    pointer("Down",x,y)
    pointer("Up",x,y)
end
local function reload()
    local st=Store.open(938)
    assert(st.rev==app.store.rev and st.rev>0 and not st.locked,"save revision")
    assert(st.data.run.stage==app.s.stage and st.data.run.cash==app.s.cash and st.data.best==app.store.data.best,"save stage")
    return st.data.run
end
-- Follow the same local point under the cursor, using the live camera projection.
local function dragChecks(label,count)
    local s=app.s
    local before,amount=s.stage,s.cash
    local _,_,y=Stage.layout(app.h)
    local x=count==2 and 103 or 195
    local draws=0
    local function drag(dx,dy,measure)
        local x0=x-dx*.5
        local y0=y-dy*.5
        if math.abs(dx)>80 then x0=x end
        pointer("Down",x0,y0)
        assert(app.down and app.down.id=="fruit","missing fruit target "..label)
        local sample={}
        for i=1,count do
            local node=Stage.actors[i].node
            local near=node.position+Vector3(0,0,-.80)
            sample[i]={node:WorldToLocal(near),Stage.camera:WorldToScreenPoint(near)}
        end
        pointer("Move",x0+dx,y0+dy)
        app:pose()
        pointer("Up",x0+dx,y0+dy)
        if measure then
            for i=1,count do
                local obj=Stage.actors[i].node
                local p=Stage.camera:WorldToScreenPoint(obj:LocalToWorld(sample[i][1]))
                local d=p-sample[i][2]
                assert(dx==0 and d.y*dy>0 or dy==0 and d.x*dx>0,"wrong direction "..label.." "..dx.."/"..dy)
                if dx~=0 then assert(app.velocity*dx<0,"inertia sign") end
                draws=draws+1
            end
        end
        assert(s.stage==before and s.cash==amount,"inspection changed transaction")
    end
    for i=1,4 do
        drag(16,0,true) drag(-16,0,true) drag(0,16,true) drag(0,-16,true)
        if i<3 then drag(145,0) elseif i==3 then drag(0,145) end
    end
    drag(0,-145)
    print("[DragTest] "..label.." passed "..draws.." projected displacements")
end
local n=0
local function flow()
    if not qaMode or app.lock>0 or #app.hits==0 then return end
    n=n+1
    local s=app.s
    if n==1 then
        dragChecks("market",1)
        tap("choice1") assert(s.selected==1)
    elseif n==2 then
        tap("choice2") assert(s.selected==2)
    elseif n==3 then
        tap("buy") assert(s.stage=="knife" and s.opened==1)
        local before=s.cash
        tap("buy") assert(s.cash==before and s.opened==1)
        reload()
    elseif n==4 then
        local _,r,cy=Stage.layout(app.h)
        local y=cy+11
        local before=s.cash
        pointer("Down",12,y) pointer("Move",54,y) pointer("Up",54,y)
        assert(not s.current.rub and app.spin,"turning from the table must not carve")
        app:pose()
        pointer("Down",150,y) pointer("Move",207,y+8) pointer("Up",240,y+24)
        local r=s.current.rub
        assert(s.stage=="window" and r and #r.events>0 and r.area>0 and r.area<.12 and s.cash==before)
        local run=reload()
        local restored=run.current
        assert(Game.offer(s.current)==Game.offer(restored) and table.concat(restored.rub.rows)==table.concat(r.rows))
        assert(restored.rub.rotation and #restored.rub.rotation==4)
        local copy=App.new({data={run=run}})
        local axis=Vector3(0,0,-1)
        assert((copy.spin*axis-app.spin*axis):Length()<.001,"orientation not restored")
        print("[RubTest] cut, rotated and restored",r.rev,r.offer,r.area)
    elseif n==5 then
        if not app.inspectOnly then tap("turn") n=n-1 return end
        assert(app.inspectOnly)
        local old=s.current.rub.rev
        dragChecks("window",1)
        assert(s.current.rub.rev==old)
        tap("strip") assert(s.stage=="result" and s.current.value==reload().current.value)
    elseif n==6 then
        dragChecks("result",1)
        tap("keep") assert(#s.bag==1 and s.stage=="market")
    elseif n==7 then
        tap("shop") assert(app.page=="shop")
    elseif n==8 then
        dragChecks("shop",2)
        tap("buyPair") assert(s.pairs==1 and #s.bag==1 and app.page=="bag")
        assert(reload().bag[1].value==s.bag[1].value)
    elseif n==9 then dragChecks("paired",2) tap("patina") assert(app.patina)
    elseif n==10 then
        local sum=Game.total(s)
        tap("sellBag") assert(#s.bag==0 and s.cash==sum)
    elseif n==11 then tap("buy")
    elseif n==12 then tap("cut")
    elseif n==13 then
        local _,_,cy=Stage.layout(app.h)
        pointer("Down",158,cy+18) pointer("Move",230,cy+36) pointer("Up",230,cy+36)
        assert(s.current.rub.cap)
        assert(Game.offer(reload().current)==Game.offer(s.current))
        local sum=s.cash+Game.offer(s.current)
        tap("takeBid") assert(s.cash==sum)
    elseif n==14 then tap("exit") assert(app.modal=="exit")
    elseif n==15 then tap("close") assert(not app.modal and s.stage=="market")
    elseif n==16 then tap("exit")
    elseif n==17 then
        tap("confirm") assert(s.stage=="end" and reload().final==s.final and app.store.data.games==1)
    elseif n==18 then tap("rank")
    elseif n==19 then tap("local") assert(app.store.data.history[1].score==s.final)
    elseif n==20 then tap("close")
    elseif n==21 then
        tap("again")
        assert(app.s.cash==1000 and app.s.opened==0 and reload().cash==1000)
    elseif n==22 then tap("settings")
    elseif n==23 then tap("notes") assert(app.store.data.prefs.seen)
    elseif n==24 then tap("close")
    elseif n==25 then tap("close")
    elseif n==26 then
        assert(not app.modal and app.page=="market" and Game.valid(app.s))
        tap("buy")
    elseif n==27 then
        tap("fine")
    elseif n==28 then
        local _,_,cy=Stage.layout(app.h)
        pointer("Down",185,cy+11)
        assert(app.down.rub and app.radius<.2)
    elseif n==29 then
        if app.down.held<.22 then n=n-1 return end
        local _,_,cy=Stage.layout(app.h)
        pointer("Cancel",185,cy+11)
        assert(not app.down and s.stage=="window" and reload().current.rub.area>0)
        local old=s.current.rub.rev
        pointer("Down",185,cy+11) pointer("Up",185,cy+11)
        assert(s.current.rub.rev==old,"repeating a cut should not award another finding")
        tap("wide")
    elseif n==30 then
        assert(app.radius>.2)
        local sum=s.cash+Game.offer(s.current)
        tap("takeBid")
        assert(sum==s.cash)
        print("[WalnutTest] PASSED 30 steps / local save revision "..app.store.rev)
        qaMode=nil
    end
end
function WalnutUpdate(event,data)
    onFrame(event,data)
    if qaMode then
        local ok,err=pcall(flow)
        if not ok then qaMode=nil error("step "..n.." "..tostring(err)) end
    end
end