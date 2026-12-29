-- Object-space skin depth. The rows use printable bytes so cjson can store them
-- without float arrays or an extra binary codec. Longitude wraps, poles are shared.
local D=require("Walnut/Data")
local R={W=144,H=72}
local W,H=R.W,R.H
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local pi,sin,cos=math.pi,math.sin,math.cos
local sx,sz,sy,ring={},{},{},{}
local total=0
for i=0,W-1 do sx[i]=sin(i*2*pi/W) sz[i]=-cos(i*2*pi/W) end
for j=0,H do
    local lat=(j/H-.5)*pi
    sy[j],ring[j]=sin(lat),cos(lat)
    total=total+W*ring[j]
end
local empty=string.rep("0",W)
local function blank(w,tip)
    local r={rows={},events={},seen={},area=0,offer=tip and w.bid or w.cost,rev=0,cap=tip or false}
    for j=1,H+1 do r.rows[j]=empty end
    if tip then
        r.seen.tip=true
        r.events[1]={label=D.tipClue(w),delta=w.bid-w.cost,key="tip"}
        r.area=.048
    end
    w.rub=r
    return r
end
function R.quickTip(w)
    if not w.rub then return end
    local r=w.rub
    r.cap=true
    r.rotation=nil
    r.seen.tip=true
    r.offer=w.bid
    r.area=.048
    r.events={{key="tip",label=D.tipClue(w),delta=w.bid-w.cost}}
end
function R.valid(r)
    if not r then return true end
    if type(r)~="table" or type(r.rows)~="table" or #r.rows~=H+1
        or type(r.seen)~="table" or type(r.events)~="table" or #r.events>3
        or type(r.area)~="number" or r.area<0 or r.area>1.01 or type(r.rev)~="number"
        or type(r.offer)~="number" or r.offer<1 or r.offer%1~=0 then return false end
    if r.rotation then
        if type(r.rotation)~="table" or #r.rotation~=4 then return false end
        local length=0
        for _,v in ipairs(r.rotation) do
            if type(v)~="number" then return false end
            length=length+v*v
        end
        if abs(length-1)>.01 then return false end
    end
    for _,row in ipairs(r.rows) do
        if type(row)~="string" or #row~=W or row:find("[^0-o]") then return false end
    end
    for _,e in ipairs(r.events) do
        if type(e.label)~="string" or type(e.delta)~="number" then return false end
    end
    return true
end
-- Only findings in a freshly exposed area may affect the dealer's offer.
local function finding(w,x,y,z)
    if y>.974 then return "tip",D.tipClue(w) end
    if w.defect==1 and .27*z+.17*x-.15*y>.264 then return "bad","阴皮吃进纹沟" end
    if w.defect==2 and z>.5 and abs(x-.23-.12*sin(y*5))<.12 then return "bad","背面露出暗裂" end
    if w.defect==4 and z>.65 and (x-.34)^2+(y-.14)^2<.023 then return "bad","见虫眼，壳已受损" end
    if w.shortRib and z<-.82 and abs(x)<.14 and y<.39 and y>-.1 then return "half","第三道棱断在半腰" end
    if y<-.81 then return "base",w.edge>=44 and "底座宽，边量足" or "底座收得紧" end
    if y>.46 then return x<0 and "ls" or "rs",w.height/w.edge<.90 and "肩饱满，桩偏矮" or "肩线偏高" end
    if abs(x)<.26 and z<0 then return "front",w.ribs>2 and "主棱延伸到腰" or "正面主棱显露" end
    if z>.65 then return "back","背面纹路显露" end
    return x<0 and "left" or "right",(x<0 and "左肚" or "右肚").." · "..D.patterns[w.pattern]
end
local function quote(w,r)
    local seen=r.seen
    local gain=0
    if seen.ls or seen.rs then gain=gain+(w.height/w.edge<.9 and .105 or -.055) end
    if seen.ls and seen.rs then gain=gain+.035 end
    if seen.left or seen.right then gain=gain+(w.belly/w.edge>.95 and .09 or -.075) end
    if seen.left and seen.right then gain=gain+.04 end
    if seen.base then gain=gain+(w.edge>=44 and .18 or -.04) end
    if seen.front then gain=gain+(w.ribs>2 and .20 or .055) end
    if seen.back then gain=gain+.05 end
    local p=w.cost
    local base=seen.tip and w.bid or .66*p+.34*w.bid
    local price=base+p*gain
    if seen.tip and w.defect==3 then price=min(price,w.bid*.86,.87*w.value+.09*p) end
    if seen.half then price=min(price,.85*w.value+.12*p,p*.83) end
    if seen.bad then price=min(price,w.value*.94+.027*p) end
    -- When most of the shell is visible the information premium disappears.
    local a=min(1,r.area/.87)
    return max(1,floor(price*(1-a)+w.value*a+.5))
end
local function record(w,r,key,label)
    local previous=r.offer
    local first=not r.seen[key]
    if first and (key=="ls" or key=="rs") then
        if r.seen.ls or r.seen.rs then label="两肩高低相称"
        else label=(key=="ls" and "左肩" or "右肩")..(w.height/w.edge<.9 and "丰满，桩矮" or "偏高") end
    elseif first and (key=="left" or key=="right") then
        if r.seen.left or r.seen.right then label="两肚纹路相合"
        else label=(w.belly/w.edge>.95 and "肚饱满" or "肚偏窄").." · "..D.patterns[w.pattern] end
    end
    r.seen[key]=true
    r.offer=quote(w,r)
    local delta=r.offer-previous
    local list=r.events
    if delta==0 and #list>0 then return false end
    if list[1] and (not first or list[1].key==key) then
        list[1].delta=list[1].delta+delta
    else
        table.insert(list,1,{key=key,label=label,delta=delta})
        list[4]=nil
    end
    return true
end
function R.stamp(s,x,y,z,radius,depth)
    if not (s.stage=="knife" or s.stage=="window") then return false end
    local w=s.current
    local r=w.rub or blank(w,s.stage=="window")
    local latitude=math.asin(max(-1,min(1,y)))
    local low=max(0,floor((latitude-radius)*H/pi+H*.5))
    local high=min(H,math.ceil((latitude+radius)*H/pi+H*.5))
    local outer=cos(radius)
    local range=cos(radius*.56)-outer
    local added,changed=0,false
    local key,label,priority,damage,half
    local scores={bad=6,half=5,tip=4,front=3,base=2}
    for j=low,high do
        local prev=r.rows[j+1]
        local row
        if not (r.cap and sy[j]>.89) then
            for i=0,W-1 do
                local dot=y*sy[j]+ring[j]*(x*sx[i]+z*sz[i])
                if dot>outer then
                    local strength=floor(min(1,(dot-outer)/range)*depth+.5)
                    local old=prev:byte(i+1)-48
                    if strength>old then
                        if not row then row={prev:byte(1,W)} end
                        row[i+1]=48+strength
                        if old<45 and strength>=45 then
                            added=added+ring[j]
                            local k,v=finding(w,sx[i]*ring[j],sy[j],sz[i]*ring[j])
                            local rank=(scores[k] or 1)+(r.seen[k] and 0 or 8)+dot*.5
                            if not priority or rank>priority then key,label,priority=k,v,rank end
                            if k=="bad" then damage=v elseif k=="half" then half=v end
                        end
                    end
                end
            end
        end
        if row then
            r.rows[j+1]=string.char(table.unpack(row))
            changed=true
        end
    end
    if not changed then return false end
    r.rev=r.rev+1
    local reported=false
    if added>0 then
        r.area=min(1,r.area+added/total)
        s.stage="window"
        if damage and not r.seen.bad then key,label="bad",damage
        elseif half and not r.seen.half then key,label="half",half end
        reported=record(w,r,key,label)
    end
    return true,reported
end
return R