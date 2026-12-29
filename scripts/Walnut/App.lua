local D=require("Walnut/Data")
local Rub=require("Walnut/Rub")
local G=require("Walnut/GameState")
local Stage=require("Walnut/StageWidget")
local Audio=require("Walnut/Audio")
local Store=require("Walnut/Store")
local Rank=require("Walnut/Rank")
local Notes=require("Walnut/UpdateNotes")
local App={}
App.__index=App
local min,max,abs,sin=math.min,math.max,math.abs,math.sin
local function seed()
    local ticks=time and time.systemTime or 0
    return (os.time()%2147483647+math.floor(tonumber(ticks) or 0)+math.random(1,90000000))%2147483647
end
function App.new(st)
    local self=setmetatable({clock=0,hits={},lock=0,store=st or Store.open(seed()),index=1,boardPage=1,page="market",
        yaw=0,tilt=14,velocity=0,age=0,toastTime=0,dx=0,selectedAt=0,spec={}},App)
    self.radius=.245
    self.s=self.store.data.run
    self.rank=Rank.new(self.store)
    local active=self.s.current
    local q=active and active.rub and active.rub.rotation
    if q then self.spin=Quaternion(q[1],q[2],q[3],q[4]):Normalized() end
    if self.store.locked or self.store.recovered then self:message(self.store.status) end
    return self
end
function App:message(str)
    self.toast=str
    self.toastTime=1.78
end
function App:resetView()
    self.down=nil
    self.yaw,self.tilt,self.velocity=0,15,0
    self.spin,self.grabYaw,self.grabTilt=nil,nil,nil
    self.inspectOnly=false
    self.brush=nil
    self.readTime=nil
    self.rubDirty=false
    self.manual=nil
    self.patina=false
    self.single=false
    self.selectedAt=self.clock
    self.age=0
end
function App:go(page,i)
    self:resetView()
    self.page=page
    self.modal=nil
    local s=self.s
    if page=="shop" then
        local best=0
        for j,w in ipairs(s.shop) do
            local _,p=G.bestMatch(s,w)
            if p and p.gain>best then best=p.gain i=j end
        end
    end
    self.index=i or (page=="bag" and max(1,#s.bag) or 1)
end
function App:partner()
    local s=self.s
    if self.single then return nil end
    local w=(self.page=="shop" and s.shop or s.bag)[self.index]
    if not w or w.b then return nil end
    local idx=self.manual or G.bestMatch(s,w)
    if not idx and self.page=="shop" then
        for i=#s.bag,1,-1 do if not s.bag[i].b and not s.bag[i].retail then idx=i break end end
    end
    return s.bag[idx],idx
end
function App:startFx(kind,lock)
    self.fx={kind=kind,t=0}
    self.lock=lock or .16
end
function App:fresh()
    local s=G.new(seed())
    self.store.data.run=s
    self.s=s
    self:go("market")
    self.fx=nil
    self.store:commit()
end
function App:act(k,i)
    local s,st=self.s,self.store
    if st.uid~=Store.account() then return end
    local changed=false
    local cue="tap"
    self.lock=.12
    self.toastTime=0
    if k=="choice" then
        if not s.stock[i] then return end
        s.selected=i
        self:resetView()
        cue="pick"
    elseif k=="cheaper" then
        for j,v in ipairs(s.stock) do if v.cost<=s.cash then s.selected=j break end end
        self:resetView()
    elseif k=="buy" then
        if G.buy(s,s.selected) then
            self:resetView()
            changed=true cue="pick" self.lock=.26
        end
    elseif k=="turn" then self.inspectOnly=not self.inspectOnly
    elseif k=="fine" then self.radius=.155 self.inspectOnly=false
    elseif k=="wide" then self.radius=.245 self.inspectOnly=false
    elseif k=="cut" then
        if G.cut(s) then
            self:resetView()
            self:startFx("cut",.64)
            changed=true cue="cut"
        end
    elseif k=="strip" then
        local theta=self.spec.tilt
        local orientation=self.spin
        if G.strip(s) then
            self:resetView()
            self:startFx("peel",.74)
            self.fx.fromSpin=orientation
            self.fx.pitch=theta
            changed=true cue="peel"
        end
    elseif k=="takeBid" or k=="keep" or k=="sellResult" then
        local keep=k=="keep"
        if G.dispose(s,keep) then
            self:go("market")
            if keep then
                cue="pick"
                local found=false
                for _,w in ipairs(s.shop) do if G.bestMatch(s,w) then found=true break end end
                if s.stage~="perk" then self:message(found and "成品摊有能配对的，去比一比" or "已收入核桃匣") end
            else
                cue="cash"
                if s.stage~="perk" then self:startFx("cash",.25) end
            end
            if s.stage=="perk" then self.fx=nil end
            changed=true self.lock=.28
        end
    elseif k=="shuffle" then
        if G.shuffle(s) then self:resetView() cue="slide" changed=true end
    elseif k=="skill" then
        local perk=s.offers[i]
        if G.choose(s,i) then
            self:go("market")
            self:message("学会了「"..D.perks[perk].name.."」")
            changed=true cue="ding" self.lock=.25
        end
    elseif k=="market" or k=="shop" or k=="bag" then
        self:go(k)
        cue="slide"
    elseif k=="next" or k=="prev" then
        local list=self.page=="shop" and s.shop or s.bag
        if #list==0 then return end
        self.index=(self.index-1+(k=="next" and 1 or -1))%#list+1
        self:resetView()
        cue="pick"
    elseif k=="other" then
        local _,idx=self:partner()
        for j=1,#s.bag do
            local n=((idx or 0)-1+j)%#s.bag+1
            local a=s.bag[n]
            if not a.b and (self.page=="shop" and not a.retail or self.page=="bag" and n~=self.index) and n~=idx then
                self.manual=n
                Audio.play("pick")
                return
            end
        end
        self:message("匣中没有别的可选单只")
    elseif k=="justOne" then self.single=true
    elseif k=="patina" then self.patina=not self.patina
    elseif k=="order" then
        if G.order(s,self.index) then
            self:go("bag",#s.bag)
            self:message("单只已收入核桃匣")
            changed=true cue="pick" self.lock=.33
        end
    elseif k=="combine" or k=="buyPair" then
        local _,idx=self:partner()
        if G.combine(s,idx,self.index,k=="buyPair") then
            self:go("bag",#s.bag)
            self:startFx("pair",.68)
            changed=true cue="big"
        end
    elseif k=="sellBag" then
        if G.sell(s,self.index) then
            self:go(#s.bag>0 and "bag" or "market",max(1,min(self.index,#s.bag)))
            self:startFx("cash",.31)
            changed=true cue="cash"
        end
    elseif k=="exit" then
        if s.opened<1 and s.paid==0 then self:message("先挑一颗青皮，再结账离场")
        else self.modal="exit" end
    elseif k=="confirm" then
        if st:finish() then
            self:go("market")
            self.rank:sync(false)
            if s.record or s.final>=1500 then self:startFx("finish",.55) cue="big" else cue="cash" end
        end
    elseif k=="again" or k=="reset" then
        self:fresh() cue="pick" self.lock=.32
    elseif k=="settings" or k=="help" or k=="restart" then
        self.modal=k
    elseif k=="close" then
        self.modal=(self.modal=="notes" or self.modal=="restart") and "settings" or nil
    elseif k=="rank" or k=="cloud" or k=="retryRank" then
        self.boardPage=1 self.boardTab="cloud" self.modal="rank"
        self.rank:sync(true)
    elseif k=="local" then self.boardPage=1 self.boardTab="local"
    elseif k=="boardPrev" then self.boardPage=max(1,self.boardPage-1)
    elseif k=="boardNext" then self.boardPage=self.boardPage+1
    elseif k=="save" then st:commit() self:message(st.status)
    elseif k=="music" or k=="sound" then
        st.data.prefs[k]=not st.data.prefs[k]
        Audio.refresh()
        changed=true
    elseif k=="notes" then
        self.modal="notes"
        changed=Notes.MarkRead(st.data.prefs)
    end
    if changed and not st:commit() then self:message(st.status) end
    Audio.play(cue)
end
function App:pick(x,y)
    for i=#self.hits,1,-1 do
        local b=self.hits[i]
        if x>=b.x and y>=b.y and x<=b.x+b.w and y<=b.y+b.h then return b end
    end
end
function App:saveRub()
    if not self.rubDirty then return end
    self.rubDirty=false
    local w=self.s.current
    if w and w.rub then
        local q=self.spin
        w.rub.rotation=q and {q.w,q.x,q.y,q.z} or nil
    end
    if not self.store:commit() then self:message(self.store.status) end
end
function App:stamp(x,y,depth)
    local p=Stage.contact(x,y)
    if not p then self.brush=nil return end
    local s=self.s
    local changed,reported=Rub.stamp(s,p.x,p.y,p.z,self.radius,depth)
    local b=self.brush or {}
    b.x,b.y,b.depth=x,y,depth
    self.brush=b
    if not changed then return end
    self.rubDirty=true
    self.lastGrit=self.clock
    if reported then
        local e=s.current.rub.events[1]
        self.readTime=self.clock
        if self.clock-(self.lastRubCue or -1)>.25 then
            self.lastRubCue=self.clock
            Audio.play(e.delta>0 and "ding" or "drop",.54)
        end
    elseif self.clock-(self.lastScrape or -1)>.18 then
        self.lastScrape=self.clock Audio.play("slide",.9)
    end
end
function App:cancelPointer()
    self.down=nil
    self.brush=nil
    self.velocity=0
    self:saveRub()
end
function App:pointer(phase,x,y,id)
    if self.paused then return end
    local down=self.down
    if phase=="Cancel" then self:cancelPointer() return end
    if phase=="Down" then
        if down then return end
        Audio.unlock()
        if self.lock>0 then
            if self.fx and self.fx.kind=="peel" then self.fx.t=.64
            elseif self.fx and self.fx.t>.12 then self.lock=0 self.fx.t=1.55 end
            return
        end
        local b=self:pick(x,y)
        if not b then return end
        if b.id=="fruit" then
            self.grabYaw,self.grabTilt=self.spec.yaw,self.spec.tilt
            self.velocity=0
        end
        self.down={id=b.id,key=b.action,param=b.param,x=x,y=y,lx=x,ly=y,pid=id,dist=0}
        if b.id=="fruit" and (self.s.stage=="knife" or self.s.stage=="window") and
            not self.inspectOnly and Stage.contact(x,y) then
            self.down.rub=true
            self.down.held=0
            self.down.lastStamp=self.clock
            self.down.savedAt=self.clock
            self:stamp(x,y,25)
        end
        return
    end
    if not down or id~=down.pid then return end
    local dx,dy=x-down.lx,y-down.ly
    down.lx,down.ly=x,y
    down.dist=max(down.dist,((x-down.x)^2+(y-down.y)^2)^.5)
    if down.rub then
        if dx~=0 or dy~=0 then
            local steps=min(42,math.ceil(math.sqrt(dx*dx+dy*dy)/5))
            for j=1,steps do
                local q=1-j/steps
                self:stamp(x-dx*q,y-dy*q,min(63,25+down.dist*3))
            end
            down.lastStamp=self.clock
        end
        if phase=="Up" then
            self.down=nil
            self.brush=nil
            self:saveRub()
        end
        return
    end
    if down.id=="fruit" and (dx~=0 or dy~=0) then
        -- Camera looks down +Z. Apply each drag in view space so the near surface
        -- follows the pointer even after inspecting the back or either pole.
        local delta=Quaternion(-dy*.62,0,0)*Quaternion(0,-dx*.62,0)
        self.spin=self.spin and (delta*self.spin):Normalized() or delta
        self.velocity=dx==0 and 0 or max(-155,min(155,-dx*13))
        down.movedAt=self.clock
    end
    if phase=="Up" then
        self.down=nil
        if down.id=="fruit" then
            if down.dist<6 then self.velocity=0 Audio.play("pick")
            elseif self.clock-(down.movedAt or 0)>.07 then self.velocity=0 end
            return
        end
        local hit=self:pick(x,y)
        if down.dist<18 and hit and hit.id==down.id then self:act(down.key,down.param) end
    end
end
function App:tick(dt,real)
    self.rank:update(real)
    if self.paused then return end
    self.clock=self.clock+dt
    self.age=self.age+dt
    self.lock=max(0,self.lock-dt)
    self.toastTime=self.toastTime-dt
    Audio.t=self.clock
    local d=self.down
    if d and d.rub and self.clock-d.lastStamp>=.045 then
        d.lastStamp=self.clock
        d.held=d.held+.05
        if not self.brush or self.brush.depth<63 then self:stamp(d.lx,d.ly,min(63,25+d.held*220)) end
    end
    if d and d.rub and self.clock-d.savedAt>2.5 then
        self:saveRub()
        d.savedAt=self.clock
    end
    if not self.down then
        if self.spin and abs(self.velocity)>.15 then
            self.spin=(Quaternion(0,self.velocity*dt,0)*self.spin):Normalized()
            self.velocity=self.velocity*math.exp(-8*dt)
        end
    end
    local v=self.fx
    if v then
        v.t=v.t+dt
        if v.kind=="peel" and v.t>.62 then
            local w=self.s.current
            local big=w.value>=w.cost*2.5
            self.fx={t=0,kind=big and "big" or w.value>w.cost and "win" or "loss"}
            self.lock=big and .52 or .22
            Audio.play(big and "big" or w.value>w.cost and "ding" or "drop")
        elseif v.t>1.82 then self.fx=nil end
    end
    self:pose()
end
function App:pose()
    local s=self.s
    local t=self.age
    local spec=self.spec
    local yaw=self.yaw+sin(t*.58)*5
    local tilt=self.tilt+sin(t*.81)*1.1
    local f,other,left,right,kind
    local fx=self.fx
    local event=fx and fx.kind
    local elapsed=fx and fx.t or 0
    local light,lift,dx=0,0,0
    local zoom=1-.065*math.exp(-t*14)
    local sweep
    if s.stage=="end" or (s.stage=="market" and self.page=="market" and #s.stock==0) or s.stage=="perk" then
        local star=s.star or s.bestWindow
        if star then f,other=star.a or star,star.b end
        kind=s.star and "bare" or "window"
        if not f then kind="green" f=s.stock[2] end
    elseif s.stage=="market" then
        if self.page=="market" then
            f=s.stock[s.selected]
            left=s.stock[(s.selected+1)%3+1]
            right=s.stock[s.selected%3+1]
            kind="green"
        else
            local w=(self.page=="shop" and s.shop or s.bag)[self.index]
            if w then
                if w.b then f,other=w.a,w.b
                else f=self:partner() if f then other=w else f=w end end
            end
            kind="bare"
        end
    else
        f=s.current
        kind=s.stage=="knife" and "knife" or s.stage=="window" and (event=="cut" and "split" or "window")
            or event=="peel" and "strip" or "bare"
        if s.stage=="result" then
            if event=="peel" then yaw=sin(elapsed*5)*14 zoom=.99-.07*sin(elapsed*5)
            elseif event=="win" or event=="big" or event=="loss" then
                local endYaw=(f.defect==1 or f.defect==2 or f.defect==4) and 165 or 28
                yaw=yaw+endYaw*(1-(1-min(1,elapsed/.7))^3)
                self.lastTurn=endYaw
            else yaw=yaw+(self.lastTurn or 25) end
        else self.lastTurn=nil end
    end
    if event=="big" or event=="pair" or event=="finish" or event=="win" then
        local power=event=="win" and .44 or 1
        light=power*max(0,1-elapsed/1.56)
        lift=sin(min(1,elapsed/.75)*math.pi)*17*power
        zoom=zoom+power*.19*math.exp(-3.4*elapsed)*sin(12*elapsed)
        dx=power*sin(elapsed*86)*5*math.exp(-8*elapsed)
        if elapsed<.72 then sweep=-1.5+elapsed*4.6 end
    end
    local freshWindow=kind=="window" and f and f.rub and not f.rub.cap
    if kind=="knife" or freshWindow then
        yaw,tilt=0,-17
        zoom=1.17
        lift=-11
    elseif kind=="split" or kind=="window" then
        local q=kind=="knife" and 0 or kind=="split" and min(1,max(0,(elapsed-.21)/.4)) or 1
        q=q*q*(3-2*q)
        tilt=-17-51*q
        yaw=0
        zoom=1+.115*q
        lift=5*q
    elseif kind=="strip" then
        local q=min(1,elapsed/.60)
        local start=fx.pitch or -68
        tilt=start+(15-start)*q
        zoom=1.115-.115*q
    end
    spec.spin=self.spin
    if self.grabYaw then yaw,tilt=self.grabYaw,self.grabTilt end
    if kind=="strip" and fx.fromSpin then
        spec.spin=fx.fromSpin:Slerp(Quaternion(0,0,0),min(1,elapsed/.60))
    end
    spec.fruit,spec.left,spec.right,spec.pair=f,left,right,other
    spec.kind,spec.t,spec.yaw,spec.tilt=kind,elapsed,yaw,tilt
    spec.dx,spec.light,spec.lift,spec.zoom,spec.sweep=dx,light,lift,zoom,sweep
    spec.patina=self.patina
    Stage.show(spec)
end
return App