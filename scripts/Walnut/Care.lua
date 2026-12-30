-- Cosmetic patina belongs to the individual shell, including after pairing.
-- Time is compressed game time. Neither the auction seed nor the appraisal changes.
local C={AIR=180,BASE=100,MAX=1000}
local min,max=math.min,math.max
C.stages={"新剥","白茬","走色","挂瓷","包浆"}
function C.fresh(w,now)
    w.airUntil=(now or os.time())+C.AIR
end
function C.wet(w,now)
    if not w.airUntil then return 0 end
    return min(1,max(0,(w.airUntil-(now or os.time()))/C.AIR))
end
function C.dry(w)
    if not w.airUntil then return false end
    w.airUntil=nil
    return true
end
local function valid(v,limit)
    return v==nil or type(v)=="number" and v>=0 and v<=limit and v%1==0
end
function C.valid(w)
    return valid(w.airUntil,9999999999) and valid(w.ridge,C.MAX) and valid(w.furrow,C.MAX)
end
function C.stage(w,now)
    if C.wet(w,now)>0 then return 1 end
    local a,b=w.ridge or 0,w.furrow or 0
    local lo=min(a,b)
    if lo==C.MAX then return 5 end
    if lo>=550 then return 4 end
    if a>=120 or b>=220 then return 3 end
    return 2
end
function C.label(w)
    local a=C.stage(w.a or w)
    if w.b and a~=C.stage(w.b) then return "盘色不同" end
    return C.stages[a]
end
function C.limit(w,tool)
    local r,b=w.ridge or 0,w.furrow or 0
    if tool=="hand" then return b<C.BASE and 0 or min(C.MAX,b+240) end
    return min(C.MAX,r+240)
end
function C.nextTool(w)
    local r,b=w.ridge or 0,w.furrow or 0
    if b<C.BASE or r>b then return "brush" end
    return "hand"
end
-- Input is length swept over the actual model, in logical pixels. Repeated taps
-- and leaving a finger still do not burnish anything.
function C.stroke(w,tool,points,now)
    if w.reserved or w.b or C.wet(w,now)>0 or points<1 then return false end
    if tool~="hand" and tool~="brush" then return false end
    local field=tool=="hand" and "ridge" or "furrow"
    local start=w[field] or 0
    local value=min(C.limit(w,tool),start+math.floor(points))
    if value<=start then return false end
    w.airUntil=nil
    w[field]=value
    return true
end
-- A wet surface reflects the window. Dry handling polishes projecting ridges
-- first, and the bristles reach the low points. Preserve per-specimen base tone.
function C.material(w,look)
    if look==true then return 0,1,1 end
    if look=="raw" then return 0,0,0 end
    if look=="wet" then return 1,0,0 end
    local wet=type(look)=="number" and look or C.wet(w)
    local r,b=(w.ridge or 0)/C.MAX,(w.furrow or 0)/C.MAX
    return wet,r*.86+b*.14,b*.95+r*.05
end
return C
