-- Daily-paced patina & real-world aging system with variety-specific color, translucency & value appreciation.
local Data=require("Walnut/Data")
local C={AIR=180,BASE=100,MAX=1000}
local min,max,floor,ceil=math.min,math.max,math.floor,math.ceil
C.stages={"新剥","白茬","走色","挂瓷","包浆"}

-- 4 authentic Wenwan patina finishes using real collector terminology.
C.styles={
    {
        id=1, name="鸡油黄", tag="干手慢盘 · 姜黄蜜蜡", finish="鸡油黄 · 老蜜蜡",
        glassFinish="玻璃底 · 鸡油黄",
        swatch=0xE0A83B,
        beads={0xD5A258, 0xE6C68C, 0xE3B04A, 0xD19228, 0xB37218},
    },
    {
        id=2, name="牛津红", tag="文盘通透 · 樱桃牛津红", finish="牛津红 · 润透包浆",
        glassFinish="玻璃底 · 牛津红",
        swatch=0xD4502A,
        beads={0xD39246, 0xE4BE82, 0xDA7432, 0xC84D24, 0xA8321A},
    },
    {
        id=3, name="玛瑙枣红", tag="武盘厚瓷 · 老玛瑙枣红", finish="玛瑙枣红 · 厚瓷玉化",
        glassFinish="玻璃底 · 玛瑙枣红",
        swatch=0xA63322,
        beads={0xCA7C38, 0xE3BC80, 0xBE5E2E, 0x9F381F, 0x7A1E15},
    },
    {
        id=4, name="紫檀老棕", tag="古法沉香 · 乌紫老包浆", finish="紫檀老棕 · 沉香古韵",
        glassFinish="老紫檀 · 玉润包浆",
        swatch=0x7F4834,
        beads={0xBA8B54, 0xDEC08E, 0x9F6B40, 0x7A472D, 0x562B20},
    },
}

local function localDayNum(ts)
    local d=os.date("*t",floor(ts))
    local noon=os.time({year=d.year,month=d.month,day=d.day,hour=12,min=0,sec=0})
    return floor(noon/86400)
end

function C.dayKey(now)
    local d=os.date("*t",floor(now or os.time()))
    return d.year*10000+d.month*100+d.day
end

function C.variety(w)
    return Data.varieties[(w and w.type) or 1] or Data.varieties[1]
end

function C.totalDays(w)
    local v=C.variety(w)
    return max(1,(v and v.patinaDays) or 6)
end

function C.dayQuota(w)
    return ceil(C.MAX/C.totalDays(w))
end

function C.style(w)
    if not w then return 2 end
    local s=w.patinaStyle
    if type(s)=="number" and s>=1 and s<=#C.styles then return s end
    local v=C.variety(w)
    local base=(v and v.patinaStyle) or 2
    if base==2 and (w.tone or .5)<.30 then return 1 end
    return base
end

function C.styleInfo(w)
    return C.styles[C.style(w)]
end

function C.fresh(w,now)
    local t=now or os.time()
    w.airUntil=t+C.AIR
    w.careStamp=w.airUntil
end

function C.initAging(w,now)
    if not w then return end
    if w.b then C.initAging(w.a,now) C.initAging(w.b,now) return end
    if not w.careStamp then
        w.careStamp=now or os.time()
    end
end

function C.wet(w,now)
    if not w or not w.airUntil then return 0 end
    return min(1,max(0,(w.airUntil-(now or os.time()))/C.AIR))
end

function C.dry(w,now)
    if not w or not w.airUntil then return false end
    w.airUntil=nil
    w.careStamp=now or os.time()
    return true
end

local function valid(v,limit)
    return v==nil or type(v)=="number" and v>=0 and v<=limit and v%1==0
end

function C.valid(w)
    return valid(w.airUntil,9999999999) and valid(w.careStamp,9999999999)
        and valid(w.ridge,C.MAX) and valid(w.furrow,C.MAX)
        and valid(w.careDay,99999999) and valid(w.careToday,C.MAX)
        and (w.patinaStyle==nil or (type(w.patinaStyle)=="number" and w.patinaStyle>=1 and w.patinaStyle<=#C.styles and w.patinaStyle%1==0))
end

-- Real-time effective ridge/furrow:
-- Never adds passive points on the SAME calendar day (so completing today's quota stays capped until tomorrow).
-- For full skipped calendar days left sitting in the warehouse, applies gentle passive oxidation (50% of daily quota/day)
-- without consuming today's interactive rubbing quota.
function C.effective(w,now)
    if not w then return 0,0,0 end
    local t=now or os.time()
    local r,b=w.ridge or 0,w.furrow or 0
    if C.wet(w,t)>0 then return r,b,0 end
    local stamp=w.careStamp or w.airUntil
    if not stamp or stamp>=t then return r,b,0 end
    local calDiff=max(0,localDayNum(t)-localDayNum(stamp))
    local idleDays=max(0,calDiff-1)
    if idleDays<=0 then return r,b,calDiff end
    local idlePerDay=floor(C.dayQuota(w)*.5+.5)
    local autoPts=min(C.MAX,idleDays*idlePerDay)
    return min(C.MAX,r+autoPts), min(C.MAX,b+autoPts), calDiff
end

function C.daysAged(w,now)
    local _,_,days=C.effective(w.a or w,now)
    return days
end

function C.todayUsed(w,now)
    if not w then return 0 end
    local f=w.a or w
    if f.careDay~=C.dayKey(now) then return 0 end
    return f.careToday or 0
end

function C.todayRemaining(w,now)
    if not w or w.b then return 0 end
    local t=now or os.time()
    if C.wet(w,t)>0 then return 0 end
    local er,eb=C.effective(w,t)
    local need=C.MAX-min(er,eb)
    if need<=0 then return 0 end
    local quotaLeft=max(0,C.dayQuota(w)-C.todayUsed(w,t))
    return min(quotaLeft,need)
end

function C.todayPct(w,now)
    if not w or w.b then return 0 end
    local t=now or os.time()
    if C.wet(w,t)>0 then return 0 end
    local er,eb=C.effective(w,t)
    if min(er,eb)>=C.MAX then return 100 end
    local used=C.todayUsed(w,t)
    local rem=C.todayRemaining(w,t)
    if rem<=0 then return 100 end
    local cap=max(1,used+rem)
    return floor(min(1,used/cap)*100+.5)
end

function C.doneToday(w,now)
    if not w or w.b then return false end
    local t=now or os.time()
    return C.wet(w,t)<=0 and C.todayRemaining(w,t)<=0
end

function C.daysDone(w,now)
    local f=w.a or w
    local total=C.totalDays(f)
    local prog=C.progress(f,now)/100
    return min(total,floor(prog*total+.05)),total
end

function C.progress(w,now)
    if not w then return 0 end
    if w.b then
        return floor((C.progress(w.a,now)+C.progress(w.b,now))*.5+.5)
    end
    local r,b=C.effective(w,now)
    return floor((r+b)/(2*C.MAX)*100+.5)
end

function C.stage(w,now)
    if C.wet(w,now)>0 then return 1 end
    local a,b=C.effective(w,now)
    local lo=min(a,b)
    if lo>=C.MAX then return 5 end
    if lo>=550 then return 4 end
    if a>=120 or b>=120 then return 3 end
    return 2
end

function C.termTitle(w,now)
    local f=w.a or w
    local st=C.styleInfo(f)
    local v=C.variety(f)
    local highGlass=(v and (v.translucency or 0)>=.85)
    local sg=C.stage(f,now)
    if sg==5 then
        return highGlass and st.glassFinish or st.finish
    elseif sg==4 then
        return (highGlass and "玻璃底初现 · " or "挂瓷起光 · ")..st.name
    elseif sg==3 then
        return "走色打底 · "..st.name
    end
    return C.stages[sg]
end

function C.label(w,now)
    local a=C.stage(w.a or w,now)
    if w.b and a~=C.stage(w.b,now) then return "盘色不同" end
    if a==5 then
        local f=w.a or w
        local v=C.variety(f)
        local st=C.styleInfo(f)
        return ((v and (v.translucency or 0)>=.85) and "玻璃底" or "")..st.name
    elseif a==4 then
        return "挂瓷·"..C.styleInfo(w.a or w).name
    end
    return C.stages[a]
end

-- Value appreciation multiplier from patina (white base = 1.00, full patina = 1.55x..2.00x by variety!).
function C.valueMult(w,now)
    if not w or (w.value or 0)<=0 then return 1.0 end
    if w.b then
        local ma=C.valueMult(w.a,now)
        local mb=C.valueMult(w.b,now)
        local avg=(ma+mb)*.5
        -- Both sides fully patinated earn an extra +10% "双核同玉" bonus!
        if C.stage(w.a,now)==5 and C.stage(w.b,now)==5 then avg=avg*1.10 end
        return floor(avg*100+.5)/100
    end
    local prog=C.progress(w,now)/100
    if prog<=.01 then return 1.0 end
    local v=C.variety(w)
    local maxB=(v and v.patinaBonus) or 1.60
    local mult=1.0+(maxB-1.0)*(prog^1.15)
    return floor(mult*100+.5)/100
end

-- Live selling/appraised value including patina appreciation (base w.value stays untouched for accounting/pairing).
function C.appraise(w,now)
    if not w or (w.value or 0)<=0 then return 0 end
    return floor(w.value*C.valueMult(w,now)+.5)
end

-- Legacy helpers kept for test compatibility.
function C.limit(w,tool) return C.MAX end
function C.nextTool(w) return "hand" end

-- Daily-capped smooth patina progression:
-- Players can finish today's quota smoothly in a few rubs, immediately seeing color shift & value rise;
-- once today's quota hits 100%, remaining progress unlocks on the next real-world calendar day.
function C.stroke(w,tool,points,now)
    if w.reserved or w.b or C.wet(w,now)>0 or points<1 then return false end
    local t=now or os.time()
    local er,eb=C.effective(w,t)
    if er>=C.MAX and eb>=C.MAX then return false end
    -- Bake any passive aging elapsed from skipped days cleanly before applying today's strokes.
    w.ridge,w.furrow=er,eb
    w.careStamp=t
    local dk=C.dayKey(t)
    if w.careDay~=dk then
        w.careDay=dk
        w.careToday=0
    end
    local rem=C.todayRemaining(w,t)
    if rem<=0 then return false end
    local r,b=w.ridge,w.furrow
    local step=min(max(1,floor(points)),rem)
    local nr,nb
    if tool=="brush" then
        nb=min(C.MAX,b+step)
        nr=min(C.MAX,r+floor(step*.85+.5))
    else
        nr=min(C.MAX,r+step)
        nb=min(C.MAX,b+step)
    end
    if nr<=r and nb<=b then return false end
    w.airUntil=nil
    w.ridge=nr
    w.furrow=nb
    w.careToday=min(C.MAX,(w.careToday or 0)+step)
    return true
end

function C.material(w,look,now)
    if look==true then return 0,1,1 end
    if look=="raw" then return 0,0,0 end
    if look=="wet" then return 1,0,0 end
    local wet=type(look)=="number" and look or C.wet(w,now)
    local er,eb=C.effective(w,now)
    local r,b=er/C.MAX,eb/C.MAX
    return wet,r*.86+b*.14,b*.95+r*.05
end

return C
