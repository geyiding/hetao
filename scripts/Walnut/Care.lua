-- Cosmetic patina belongs to the individual shell, including after pairing.
-- Simplified single-gesture progressive patina with 4 authentic Wenwan color palettes.
local C={AIR=180,BASE=100,MAX=1000}
local min,max=math.min,math.max
C.stages={"新剥","白茬","走色","挂瓷","包浆"}

-- 4 authentic Wenwan patina finishes (no longer locked to harsh blood-red).
C.styles={
    {
        id=1, name="蜜蜡黄", tag="干手慢盘 · 鸡油蜜蜡", finish="蜜蜡温润",
        swatch=0xD89B38,
        beads={0xD5A258, 0xE6C68C, 0xDDA244, 0xC98526, 0xA86819},
    },
    {
        id=2, name="琥珀橘", tag="文盘玉化 · 冰糖琥珀", finish="琥珀透亮",
        swatch=0xD9722E,
        beads={0xD39246, 0xE4BE82, 0xD88336, 0xC66020, 0xA34214},
    },
    {
        id=3, name="玛瑙红", tag="武盘上色 · 温润玛瑙", finish="玛瑙玉化",
        swatch=0xB84426,
        beads={0xCA7C38, 0xE3BC80, 0xC66A32, 0xAF4823, 0x8C2C18},
    },
    {
        id=4, name="紫金棕", tag="古法沉香 · 紫檀老棕", finish="紫金古韵",
        swatch=0x8B5634,
        beads={0xBA8B54, 0xDEC08E, 0xA97542, 0x86532D, 0x62391E},
    },
}

local defaultStyleByVariety={1, 2, 2, 3, 3, 4}

function C.style(w)
    if not w then return 2 end
    local s=w.patinaStyle
    if type(s)=="number" and s>=1 and s<=#C.styles then return s end
    local base=defaultStyleByVariety[w.type or 1] or 2
    -- Light-toned shells naturally lean toward honey-amber; darker shells toward warm brown.
    if base==2 and (w.tone or .5)<.32 then return 1 end
    return base
end

function C.styleInfo(w)
    return C.styles[C.style(w)]
end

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
        and (w.patinaStyle==nil or (type(w.patinaStyle)=="number" and w.patinaStyle>=1 and w.patinaStyle<=#C.styles and w.patinaStyle%1==0))
end

function C.progress(w)
    local a,b=w.ridge or 0,w.furrow or 0
    return math.floor((a+b)/(2*C.MAX)*100+.5)
end

function C.stage(w,now)
    if C.wet(w,now)>0 then return 1 end
    local a,b=w.ridge or 0,w.furrow or 0
    local lo=min(a,b)
    if lo>=C.MAX then return 5 end
    if lo>=550 then return 4 end
    if a>=120 or b>=120 then return 3 end
    return 2
end

function C.label(w)
    local a=C.stage(w.a or w)
    if w.b and a~=C.stage(w.b) then return "盘色不同" end
    return C.stages[a]
end

-- Legacy helpers kept for test compatibility, without dead-locking manual play.
function C.limit(w,tool)
    return C.MAX
end

function C.nextTool(w)
    return "hand"
end

-- Smooth single-gesture patina progression:
-- Rubbing advances both projecting ridges and recessed furrows harmoniously
-- (ridges warm slightly earlier, furrows catch up smoothly — zero frustrating locks!).
function C.stroke(w,tool,points,now)
    if w.reserved or w.b or C.wet(w,now)>0 or points<1 then return false end
    local r,b=w.ridge or 0,w.furrow or 0
    if r>=C.MAX and b>=C.MAX then return false end
    local step=math.max(1,math.floor(points))
    local nr,nb
    if tool=="brush" then
        nb=min(C.MAX,b+step)
        nr=min(C.MAX,r+math.floor(step*.65+.5))
    elseif tool=="hand" then
        nr=min(C.MAX,r+step)
        -- Furrows follow naturally so players never hit a confusing stall wall.
        local catchup=r>b and math.max(step,math.floor((r-b)*.22)+step) or step
        nb=min(C.MAX,b+math.floor(catchup*.92+.5))
    else
        -- Unified effortless patina gesture ("rub" / auto).
        nr=min(C.MAX,r+step)
        nb=min(C.MAX,b+(r>=120 and step or math.floor(step*.85+.5)))
    end
    if nr<=r and nb<=b then return false end
    w.airUntil=nil
    w.ridge=nr
    w.furrow=nb
    return true
end

function C.material(w,look)
    if look==true then return 0,1,1 end
    if look=="raw" then return 0,0,0 end
    if look=="wet" then return 1,0,0 end
    local wet=type(look)=="number" and look or C.wet(w)
    local r,b=(w.ridge or 0)/C.MAX,(w.furrow or 0)/C.MAX
    return wet,r*.86+b*.14,b*.95+r*.05
end

return C
