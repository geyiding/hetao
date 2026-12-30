-- Object-space skin depth & strict zero-leak live appraisal engine.
-- The rows use printable bytes so cjson can store them without float arrays.
-- Live offers use the exact same 10-factor tariff as Shape.lua, reading ONLY
-- traits from already-exposed anatomy and never peeking at unexposed defects,
-- unverified ribs or final w.value.
local D=require("Walnut/Data")
local Shape=require("Walnut/Shape")
local R={W=144,H=72}
local W,H=R.W,R.H
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local pi,sin,cos=math.pi,math.sin,math.cos
local sx,sz,sy,ring={},{},{},{}
local total,backTotal=0,0
for i=0,W-1 do sx[i]=sin(i*2*pi/W) sz[i]=-cos(i*2*pi/W) end
for j=0,H do
    local lat=(j/H-.5)*pi
    sy[j],ring[j]=sin(lat),cos(lat)
    total=total+W*ring[j]
    for i=0,W-1 do
        if sz[i]*ring[j]>.25 then backTotal=backTotal+ring[j] end
    end
end
local empty=string.rep("0",W)
local function cleanMap(r,legacy)
    if r.clean then return end
    r.clean={}
    r.cleanArea=legacy and r.area or 0
    for j=1,H+1 do
        if legacy and r.cap and sy[j-1]>.89 then r.clean[j]=string.rep("o",W)
        elseif legacy then r.clean[j]=r.rows[j]:gsub(".",function(c) return c:byte()>=93 and "o" or "0" end)
        else r.clean[j]=empty end
    end
end
-- Compute how much of the back hemisphere (z > 0.25) has been rubbed open,
-- purely from r.rows — never touching w.defect.
local function backCoverage(r)
    if not r or not r.rows or backTotal<=0 then return 0 end
    local cov=0
    for j=0,H do
        local row=r.rows[j+1]
        local rj=ring[j]
        for i=0,W-1 do
            if sz[i]*rj>.25 and row:byte(i+1)>=93 then
                cov=cov+rj
            end
        end
    end
    return min(1,cov/backTotal)
end
-- Strict zero-peek live appraisal built directly on Shape.traits(w).
-- Hidden traits use public husk priors until their anatomical zone is exposed.
local function quote(w,r)
    local seen=r.seen
    local tags=Shape.traits(w)
    -- tags order from Shape.traits:
    -- 1:rib 2:frame 3:grain 4:pile 5:belly 6:tip 7:base 8:edgePrice 9:flaw 10:thickness

    -- 1) Base edge width price:
    -- Before base or both cheeks (or >=45% shell) are exposed, estimate inner
    -- edge ONLY from visible husk diameter & visible skin firmness (no peeking!).
    local edgeKnown=seen.base or (seen.left and seen.right) or (r.area or 0)>=.45
    local thickCue=(w.skin=="果皮发硬" or w.skin=="果皮偏厚发硬")
    local edgePrice
    if edgeKnown then
        edgePrice=tags[8].k
    else
        local peelDeduct=thickCue and 14.8 or 12.2
        local estEdge=max(34,min(51,(w.outer or 53)-peelDeduct))
        edgePrice=Shape.edgePrice(w.type,estEdge)
    end

    -- 2) Rib count & through-to-base verification (the make-or-break factor!):
    -- Seeing 3/4 ribs at the tip/front creates suspense (could still stop short at half rib).
    -- The base confirms the cultivar-specific premium or exposes a short rib.
    local ribK=1.0
    local tipRibs=D.tipRibs(w)
    if seen.half then
        ribK=Shape.rib[2].k -- 0.8: confirmed broken third rib (massive drop!)
    elseif seen.base then
        -- Base completely confirms true rib symmetry & through-to-base status
        ribK=tags[1].k
    elseif seen.tip or seen.front then
        if w.type==12 then
            ribK=1 -- no angular premium until the base is exposed
        elseif tipRibs==3 then
            -- Guaranteed 3-rib contract has much higher prior probability of passing base check
            ribK=(w.guarantee==2) and 5.2 or 3.0
        elseif tipRibs==4 then
            ribK=7.0
        else
            ribK=1.0
        end
    end

    -- 3) Frame symmetry (偏肩 0.63 / 平肩 1.0 / 板正 1.65; unbiased prior ~1.06)
    local frameK=1.06
    if (seen.ls and seen.rs) or (seen.tip and seen.base) then
        frameK=tags[2].k
    elseif seen.ls or seen.rs then
        frameK=1.06+(tags[2].k-1.06)*.55
    end

    -- 4) Surface grain (密细 0.88 / 流水 1.05 / 疙瘩 1.12 / 大粗筋 1.75; prior ~1.18)
    local grainK=1.18
    if seen.left or seen.right or seen.front or seen.back then
        grainK=tags[3].k
    end

    -- 5) Pile height ratio (高桩 0.86 / 中桩 1.0 / 矮桩 1.42; prior ~1.07)
    local pileK=1.07
    if (seen.tip and seen.base) or (seen.ls and seen.rs) or (seen.left and seen.right) then
        pileK=tags[4].k
    elseif seen.ls or seen.rs or seen.base then
        pileK=1.07+(tags[4].k-1.07)*.55
    end

    -- 6) Belly fullness (瘪肚 0.73 / 饱肚 1.08 / 圆肚 1.51; prior ~1.08)
    local bellyK=1.08
    if seen.left and seen.right then
        bellyK=tags[5].k
    elseif seen.left or seen.right then
        bellyK=1.08+(tags[5].k-1.08)*.55
    end

    -- 7) Tip shape (高尖 0.88 / 圆尖 1.0 / 闷尖 1.38; prior ~1.06)
    local tipK=seen.tip and tags[6].k or 1.06

    -- 8) Base shape (圆底 0.88 / 凹底 1.0 / 大平底 1.31; prior ~1.05)
    local baseK=seen.base and tags[7].k or 1.05

    -- 9) Seam thickness (薄棱 0.96 / 中棱 1.0 / 厚棱 1.06 / 厚薄不均 0.90)
    local thickK=(seen.front or seen.base) and tags[10].k or 1.0

    -- 10) Maturity with strict specimen threshold & strict zero-peek!
    -- 空壳糠籽 -> ×0 everywhere.
    -- 夹生嫩果 -> ONLY reaches ×0.12 if clean of fatal flaws AND (>=45mm OR through-to-base 3/4-rib);
    --            ordinary unripe fruits below threshold drop straight to ×0 (¥0)!
    local ripeK
    if seen.ripe or (r.area or 0)>.01 then
        local ripe=w.ripe or 0
        if ripe==0 then
            ripeK=1.0
        elseif ripe==2 then
            ripeK=0
        else
            -- w.ripe == 1 (夹生): decide strictly from exposed clues (zero peeking at hidden back defect/edge/base!)
            if seen.bad then
                ripeK=0
            else
                local confirmedMulti=seen.base and not w.shortRib and Shape.rareRibs(w)
                local confirmedGiant=edgeKnown and (w.edge or 0)>=45.0
                if confirmedMulti or confirmedGiant then
                    ripeK=.12
                else
                    local peelDeduct=thickCue and 14.8 or 12.2
                    local estEdge=max(34,min(51,(w.outer or 53)-peelDeduct))
                    local multiPossible=w.type~=12 and (not seen.base and not seen.half) and ((seen.tip or seen.front) and tipRibs>=3 or (not seen.tip and not seen.front and (w.guarantee==2 or w.guarantee==3)))
                    local giantPossible=(not edgeKnown) and estEdge>=43.8
                    ripeK=(multiPossible or giantPossible) and .05 or 0
                end
            end
        end
    else
        local g=w.guarantee or 0
        ripeK=(g==1 or g==2) and .96 or ((w.tint or .5)<.44 and .66 or .89)
    end

    -- 11) Defects & strict zero-peek back-side risk discount:
    -- Physically coupled with visible husk bruise / pinhole — NEVER reads w.defect!
    local tipFlawK=1.0
    if seen.tip then
        tipFlawK=(w.defect==3) and Shape.flaw[4].k or 1.0
    else
        tipFlawK=((w.tint or .5)<.46) and .92 or .98
    end

    local backFlawK
    if seen.bad then
        -- Fatal back defect actually uncovered: immediate crash (0.16 / 0.10 / 0.065)!
        backFlawK=(w.defect==1 or w.defect==2 or w.defect==4) and tags[9].k or 1.0
    else
        -- NEVER read w.defect here! Discount strictly from visible husk signs & back coverage.
        local backCov=r.backCov or backCoverage(r)
        local baseRisk
        if w.huskPinhole then
            baseRisk=.34 -- Visible pinhole on back: high wormhole risk, huge upside if unpierced!
        elseif w.huskBruise or (w.spots and w.spots>.8) then
            baseRisk=.46 -- Visible dark bruise on back: high yinpi risk, huge upside if clean!
        else
            baseRisk=.84 -- Clean husk: only invisible natural crack risk remains
        end
        local cleared=min(1,backCov/.82)
        backFlawK=baseRisk+(1.0-baseRisk)*cleared
    end

    local premium=Shape.premium(ribK,tags[12].k,
        (seen.front or seen.left or seen.right) and tags[13].k or 1,
        seen.base and tags[14].k or 1,seen.left and seen.right and tags[15].k or 1)
    local raw=edgePrice*premium*frameK*grainK*pileK*bellyK*tipK*baseK*thickK*ripeK*tipFlawK*backFlawK

    -- Market stall event bonuses (only applied on publicly visible/discovered facts)
    local ev=w.stallEvent
    if ev==5 then raw=raw*1.12 end
    if ev==4 and edgeKnown and w.edge>=45 and not seen.bad and (w.ripe or 0)==0 and not (seen.tip and w.defect==3) then
        raw=raw*1.15
    end

    -- Dealer uncertainty spread shrinks to zero as the walnut is uncovered,
    -- preventing blind tip-flip arbitrage while keeping sharp swings on real clues.
    local area=r.area or 0
    local clean=r.cleanArea or 0
    local dealerSpread=.92+.08*min(1,area/.75)
    -- Stable per offer. A public, small risk preference fades with exposure.
    local uncertainty=max(0,1-area/.75)
    dealerSpread=dealerSpread*(1+.03*((w.dealer or 2)-2)*uncertainty)
    -- Pulp clarity factor: rubbing already gets ~90% accuracy; brushing clears
    -- furrow pulp to converge the final 10% cleanly to exact w.value at full clear.
    local clarity=area>.001 and min(1,clean/max(.05,area*.78)) or 0
    local fog=.90+.10*clarity
    local result=raw<=0 and 0 or max(1,floor(raw*dealerSpread*fog+.5))

    -- When completely rubbed & brushed clean (all zones exposed, back clear or seen),
    -- ensure exact convergence to w.value so there is no rounding drift.
    local fullyRevealed=area>=.94 and clean>=.90 and seen.tip and seen.base and seen.ls and seen.rs
        and seen.left and seen.right and seen.front and seen.back
        and (seen.bad or (w.defect~=1 and w.defect~=2 and w.defect~=4))
    if fullyRevealed and ev~=4 and ev~=5 then
        result=w.value
    end

    -- Apply stall guarantee refund floor once triggering fault is actually exposed!
    local gFloor=D.guaranteeFloor(w,seen)
    if gFloor>result then result=gFloor end
    return result
end
local function tipLabel(w)
    if (w.ripe or 0)==2 then return "壳灰发空，竟是空壳糠籽！" end
    if (w.ripe or 0)==1 then return "壳色惨白，竟是夹生嫩果！" end
    local _,_,tipCode=Shape.codes(w)
    local tipName=Shape.tip[tipCode].name
    local tr=D.tipRibs(w)
    if w.defect==3 then
        local rtxt=tr>2 and (tr==4 and "四道棱" or "三道棱") or "两道棱"
        return rtxt.."·黄尖("..tipName..")"
    end
    if tr==4 then return "尖现四道棱("..tipName..")，待验通底" end
    if tr==3 then return "尖现三道棱("..tipName..")，待验通底" end
    return tipName.."·两道主棱，尖色匀净"
end
local function baseLabel(w)
    local ribCode,_,_,baseCode=Shape.codes(w)
    local bName=Shape.base[baseCode].name
    if w.shortRib then
        return "底脐只见两棱！坐实两棱半"
    end
    if w.ribs>=3 then
        return Shape.rib[ribCode].name.."通底！"..bName
    end
    local edgeDiff=w.edge-((w.outer or 53)-12.2)
    if edgeDiff<=-2.2 then
        return "厚皮小核("..string.format("%.1fmm",w.edge)..")·"..bName
    elseif edgeDiff>=2.0 or w.edge>=45 then
        return "薄皮大边("..string.format("%.1fmm",w.edge)..")·"..bName
    end
    return bName.." · 实边"..string.format("%.1fmm",w.edge)
end
local function blank(w,tip)
    local r={rows={},events={},seen={},area=0,offer=w.cost,rev=0,cap=tip or false,backCov=0}
    for j=1,H+1 do r.rows[j]=empty end
    cleanMap(r,tip)
    if tip then
        r.seen.tip=true
        r.area=.048
        r.offer=quote(w,r)
        r.events[1]={label=tipLabel(w),delta=r.offer-w.cost,key="tip"}
    end
    w.rub=r
    return r
end
function R.quickTip(w)
    local r=w.rub or blank(w,false)
    cleanMap(r,false)
    r.cap,r.rotation,r.area=true,nil,max(r.area or 0,.048)
    r.backCov=backCoverage(r)
    r.seen.tip=true
    r.seen.ripe=true
    r.offer=quote(w,r)
    local _,gMsg=D.guaranteeFloor(w,r.seen)
    r.events={{key="tip",label=gMsg or tipLabel(w),delta=r.offer-w.cost}}
end
function R.expose(w,wasTip)
    local r=w.rub or blank(w,wasTip)
    cleanMap(r,true)
    r.rotation=nil
    return r
end
function R.repairCapLip(r)
    if not r or not r.cap or not r.rows then return false end
    -- Strictly idempotent: read ONLY below the cut rim (0.86 < sy <= 0.89),
    -- write ONLY strictly above the cut rim (sy > 0.89), with ZERO lateral spread.
    local cols
    for j=0,H do
        if sy[j]>.86 and sy[j]<=.89 then
            local row=r.rows[j+1]
            for i=0,W-1 do
                if row:byte(i+1)>=93 then
                    cols=cols or {}
                    cols[i]=true
                end
            end
        end
    end
    if not cols then return false end
    local touched=false
    for j=0,H do
        if sy[j]>.89 then
            local prev=r.rows[j+1]
            local row
            for i in pairs(cols) do
                if prev:byte(i+1)<111 then
                    if not row then row={prev:byte(1,W)} end
                    row[i+1]=111
                end
            end
            if row then
                r.rows[j+1]=string.char(table.unpack(row))
                touched=true
            end
        end
    end
    if touched then r.rev=(r.rev or 0)+1 r.backCov=backCoverage(r) end
    return touched
end
function R.valid(r)
    if not r then return true end
    if type(r)~="table" or type(r.rows)~="table" or #r.rows~=H+1
        or type(r.seen)~="table" or type(r.events)~="table" or #r.events>3
        or type(r.area)~="number" or r.area<0 or r.area>1.01 or type(r.rev)~="number"
        or type(r.offer)~="number" or r.offer<0 or r.offer%1~=0 then return false end
    if r.clean then
        if type(r.clean)~="table" or #r.clean~=H+1 or type(r.cleanArea)~="number"
            or r.cleanArea<0 or r.cleanArea>1.01 then return false end
        for _,row in ipairs(r.clean) do
            if type(row)~="string" or #row~=W or row:find("[^0-o]") then return false end
        end
    end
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
    if y>.965 then return "tip",tipLabel(w) end
    if w.defect==1 and .27*z+.17*x-.15*y>.264 then return "bad","背面现大阴皮！" end
    if w.defect==2 and z>.5 and abs(x-.23-.12*sin(y*5))<.13 then return "bad","背面现贯穿暗裂！" end
    if w.defect==4 and z>.62 and (x-.34)^2+(y-.14)^2<.032 then return "bad","背面现虫眼蛀孔！" end
    if w.shortRib and z<-.82 and abs(x)<.15 and y<.39 and y>-.15 then return "half","第三道棱断在半腰！" end
    if y<-.78 then
        if w.shortRib then return "base","底脐只见两棱！坐实两棱半" end
        return "base",baseLabel(w)
    end
    if y>.46 then
        local _,fCode=Shape.codes(w)
        local fName=Shape.frame[fCode].name
        local pName=w.height/w.edge<.89 and "矮桩" or w.height/w.edge>.97 and "高桩" or "中桩"
        return x<0 and "ls" or "rs",fName.." · "..pName
    end
    if abs(x)<.26 and z<0 then
        local et=Shape.edgeTrait(w).name
        local tr=D.tipRibs(w)
        if tr>2 then return "front",et.." · 正面显多棱" end
        return "front",et.." · "..D.patterns[w.pattern]
    end
    if z>.55 then return "back","背面暂未见伤，风险略降" end
    local bName=w.belly/w.edge>=.98 and "圆肚" or w.belly/w.edge>=.94 and "饱肚" or "瘪肚"
    return x<0 and "left" or "right",bName.." · "..D.patterns[w.pattern]
end
local function record(w,r,key,label)
    local previous=r.offer
    local first=key and not r.seen[key] or false
    local firstRipe=not r.seen.ripe
    r.seen.ripe=true
    if key=="base" and w.shortRib then
        r.seen.half=true
    end
    if firstRipe and (w.ripe or 0)>0 then
        local _,gMsg=D.guaranteeFloor(w,r.seen)
        label=gMsg or ((w.ripe==2) and "壳灰发空，竟是空壳糠籽！" or "壳色惨白，竟是夹生嫩果！")
    elseif key=="base" and w.guarantee==2 and w.ribs<3 then
        label="保三棱违约！底部未通，全额退本"
    elseif first and (key=="ls" or key=="rs") then
        local _,fCode=Shape.codes(w)
        local fName=Shape.frame[fCode].name
        local pName=w.height/w.edge<.89 and "矮桩" or w.height/w.edge>.97 and "高桩" or "中桩"
        if r.seen.ls or r.seen.rs then
            label="双肩齐出 · "..fName.."("..pName..")"
        else
            label=(key=="ls" and "左肩" or "右肩").." · "..fName.."("..pName..")"
        end
    elseif first and key=="back" and r.seen.bad then
        label="背面其余纹路显露"
    elseif first and (key=="left" or key=="right") then
        local bName=w.belly/w.edge>=.98 and "圆肚" or w.belly/w.edge>=.94 and "饱肚" or "瘪肚"
        if r.seen.left or r.seen.right then
            label="两肚见全 · "..bName.." "..string.format("%.1fmm",w.edge)
        else
            label=bName.." · "..D.patterns[w.pattern]
        end
    end
    if w.tree and first and w.ripe==0 then
        if key=="base" and w.guarantee~=2 then
            label=label.." · "..Shape.options(w.type,14)[w.bone].name
        elseif (key=="left" and r.seen.right) or (key=="right" and r.seen.left) then
            label=Shape.options(w.type,15)[w.oil].name.." · "..string.format("%.1f mm",w.edge)
        elseif (key=="front" or key=="left" or key=="right") and not (r.seen.front or r.seen.left or r.seen.right) then
            label=Shape.options(w.type,13)[w.skinGrade].name.." · "..label
        end
    end
    if key then r.seen[key]=true end
    r.offer=quote(w,r)
    local delta=r.offer-previous
    local list=r.events
    if delta==0 and #list>0 and not first then return false end
    if not key then
        if delta==0 then return false end
        if list[1] and list[1].key=="clarity" then
            list[1].delta=list[1].delta+delta
        else
            table.insert(list,1,{key="clarity",label=label or "刷净沟纹，看清品相",delta=delta})
            list[4]=nil
        end
        return true
    end
    if delta==0 and not first then return false end
    if list[1] and (not first or list[1].key==key) then
        list[1].delta=list[1].delta+delta
        if first and label then list[1].label=label end
    else
        table.insert(list,1,{key=key,label=label,delta=delta})
        list[4]=nil
    end
    return true
end
-- When the transverse tip cut is present and husk immediately bordering the
-- cut rim (0.86 < sy <= 0.89) is rubbed away, collapse ONLY the cut-face lip
-- strictly above those exact longitudes (sy > 0.89, zero lateral spread).
local function clearCapLip(r,cols)
    if not r.cap then return false end
    local touched=false
    for j=0,H do
        if sy[j]>.89 then
            local prev=r.rows[j+1]
            local row
            for i in pairs(cols) do
                if prev:byte(i+1)<111 then
                    if not row then row={prev:byte(1,W)} end
                    row[i+1]=111
                end
            end
            if row then
                r.rows[j+1]=string.char(table.unpack(row))
                touched=true
            end
        end
    end
    return touched
end
-- A pass can touch a texel many times as input is interpolated. Only its
-- strongest contact counts. Start a new pass after a real change of direction.
function R.stroke(d,x,y)
    if not d.pass then d.pass={} d.px,d.py=d.x,d.y end
    local dx,dy=x-d.px,y-d.py
    local len=math.sqrt(dx*dx+dy*dy)
    if len>=9 then
        dx,dy=dx/len,dy/len
        if d.ux and dx*d.ux+dy*d.uy<-.35 then d.pass={} end
        d.ux,d.uy,d.px,d.py=dx,dy,x,y
    end
    return d.pass
end
function R.stamp(s,x,y,z,radius,depth,brushing,pass)
    local full=s.stage=="clean"
    if not (s.stage=="knife" or s.stage=="window" or full and brushing) then return false end
    if brushing and s.stage=="knife" then return false end
    local w=s.current
    local r=w.rub or blank(w,s.stage=="window")
    cleanMap(r,true)
    r.backCov=r.backCov or backCoverage(r)
    local target=brushing and r.clean or r.rows
    local latitude=math.asin(max(-1,min(1,y)))
    local low=max(0,floor((latitude-radius)*H/pi+H*.5))
    local high=min(H,math.ceil((latitude+radius)*H/pi+H*.5))
    local outer=cos(radius)
    local longitude=math.atan(x,-z)*W/(2*pi)
    local horizontal=math.sqrt(x*x+z*z)
    local range=cos(radius*.56)-outer
    local added,changed,effort=0,false,0
    local key,label,priority,damage,half
    local scores={bad=7,half=6,base=5,tip=4,front=3,back=2}
    local lipCols
    for j=low,high do
        local prev=target[j+1]
        local row
        local cap=r.cap and sy[j]>.89
        local span=ring[j]*horizontal
        local first,last=0,W-1
        if span>1e-7 then
            local bound=(outer-y*sy[j])/span
            if bound>=1 then last=-1
            elseif bound> -1 then
                local halfArc=math.acos(bound)*W/(2*pi)
                first=math.ceil(longitude-halfArc)
                last=math.min(first+W-1,floor(longitude+halfArc))
            end
        end
        for column=first,last do
            local i=column%W
            local dot=y*sy[j]+ring[j]*(x*sx[i]+z*sz[i])
            if dot>outer and (not brushing or full or cap or r.rows[j+1]:byte(i+1)>=93) then
                local strength=floor(min(1,(dot-outer)/range)*depth+.5)
                local old=prev:byte(i+1)-48
                if brushing then
                    if pass then
                        local cell=j*W+i
                        local prior=pass[cell] or 0
                        if strength>prior then pass[cell]=strength end
                        strength=max(0,strength-prior)
                    end
                    strength=min(63,old+strength)
                    effort=effort+(strength-old)*ring[j]
                end
                if strength>old then
                    if not row then row={prev:byte(1,W)} end
                    row[i+1]=48+strength
                    if not brushing and r.cap and sy[j]>.86 and sy[j]<=.89 and strength>=45 then
                        lipCols=lipCols or {}
                        lipCols[i]=true
                    end
                    if old<45 and strength>=45 then
                        if not brushing and sz[i]*ring[j]>.25 then
                            r.backCov=min(1,r.backCov+ring[j]/backTotal)
                        end
                        if brushing or not cap then
                            added=added+ring[j]
                            if not full then
                                local k,v=finding(w,sx[i]*ring[j],sy[j],sz[i]*ring[j])
                                local rank=(scores[k] or 1)+(r.seen[k] and 0 or 10)+dot*.5
                                if not priority or rank>priority then key,label,priority=k,v,rank end
                                if k=="bad" then damage=v elseif k=="half" then half=v end
                            end
                        end
                    end
                end
            end
        end
        if row then
            target[j+1]=string.char(table.unpack(row))
            changed=true
        end
    end
    if lipCols and clearCapLip(r,lipCols) then changed=true r.backCov=backCoverage(r) end
    if not changed then return false end
    if brushing then r.effort=min(1,(r.effort or r.cleanArea)+effort/(63*total)) end
    r.rev=r.rev+1
    local reported=false
    if added>0 then
        if not brushing then
            r.area=min(1,r.area+added/total)
            if s.stage=="knife" then s.stage="window" end
            if damage and not r.seen.bad then key,label="bad",damage
            elseif half and not r.seen.half then key,label="half",half end
            reported=record(w,r,key,label)
            return true,reported
        end
        r.cleanArea=min(1,r.cleanArea+added/total)
        if full then return true,false end
        if damage and not r.seen.bad then key,label="bad",damage
        elseif half and not r.seen.half then key,label="half",half end
        if key and not r.seen[key] then
            reported=record(w,r,key,label)
        else
            reported=record(w,r,nil,"刷净沟纹，看清品相")
        end
    end
    return true,reported
end
return R
