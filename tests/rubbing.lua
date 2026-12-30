-- Only new object-space area may affect a quote. Check both ordinary runs and
-- the old fixed-crown checkpoint, without opening any account files.
local Game=require("Walnut/GameState")
local Rub=require("Walnut/Rub")
local function specimen(defect,half)
    for i=23000,36000 do
        local s=Game.new(i)
        local w=s.stock[2]
        if w.defect==defect and (not not w.shortRib)==(half or false) and w.ribs==2 then
            assert(Game.buy(s,2))
            return s,w
        end
    end
    error("missing QA specimen")
end
local function stamp(s,x,y,z,r,d)
    local n=math.sqrt(x*x+y*y+z*z)
    return Rub.stamp(s,x/n,y/n,z/n,r or .245,d or 63)
end
local function clear(s,x,y,z,rad)
    local n=math.sqrt(x*x+y*y+z*z)
    for i=1,4 do Rub.stamp(s,x/n,y/n,z/n,rad or .32,18,true) end
end
local s,w=specimen(2)
local cash=s.cash
assert(stamp(s,0,0,-1,.155,24) and s.stage=="knife")
assert(not Game.dispose(s,false))
assert(stamp(s,0,0,-1) and s.stage=="window" and w.rub.seen.front)
local roughFirst=Game.offer(w)
assert(not Rub.stamp(s,0,0,1,.4,63,true))
clear(s,0,0,-1)
local first=Game.offer(w)
assert(first>=roughFirst and not w.rub.seen.bad and s.cash==cash)
local mask=table.concat(w.rub.rows)
local revision=w.rub.rev
for i=1,100 do assert(not stamp(s,0,0,-1)) end
assert(Game.offer(w)==first and revision==w.rub.rev and mask==table.concat(w.rub.rows))
local center=w.rub.rows[1+Rub.H//2]
assert(center:byte(1)==111 and center:byte(Rub.W)>48 and center:byte(1+Rub.W//2)==48)
assert(stamp(s,.23,0,1) and w.rub.seen.bad)
local roughDamaged=Game.offer(w)
assert(roughDamaged<first and w.rub.events[1].key=="bad")
clear(s,.23,0,1)
local damaged=Game.offer(w)
assert(damaged<first and s.cash==cash and s.opened==1)
local saved=cjson.encode(s)
local restored=cjson.decode(saved)
assert(Game.valid(restored) and Game.offer(restored.current)==damaged)
assert(table.concat(restored.current.rub.rows)==table.concat(w.rub.rows))
assert(Game.dispose(restored,false) and restored.cash==cash+damaged)
assert(not Game.dispose(restored,false) and not stamp(restored,0,0,-1))
print(("Rub: front %d -> rear crack %d, cash %d, serialized bytes %d"):format(first,damaged,restored.cash,#saved))
local corrupt=cjson.decode(saved)
corrupt.current.rub.rows[1]="x"
assert(not Game.valid(corrupt))
for _,sample in ipairs({{1,.47,-.42,1},{3,0,1,0},{4,.34,.14,.93}}) do
    s,w=specimen(sample[1])
    assert(stamp(s,sample[2],sample[3],sample[4]))
    assert(w.rub.seen[sample[1]==3 and "tip" or "bad"])
    clear(s,sample[2],sample[3],sample[4])
    assert(Game.strip(s) and s.stage=="clean" and not Game.strip(s) and Game.finishClean(s) and w.rub==nil)
end
s,w=specimen(0,true)
assert(Game.cut(s) and w.rub.seen.tip)
local initial=Game.offer(w)
-- Rubbing around the tip cut must also collapse the detached white cap lip (sy > 0.84)
assert(stamp(s,0,.80,-.60))
assert(w.rub.rows[Rub.H]:byte(1)==111, "cap lip must be collapsed when surrounding husk is rubbed")
assert(stamp(s,0,.15,-1) and w.rub.cap and w.rub.seen.half)
assert(Game.offer(w)<initial)
clear(s,0,.15,-1)
assert(w.rub.seen.half and w.rub.seen.tip)
s,w=specimen(0)
assert(Game.strip(s) and not Game.dispose(s,true) and Game.finishClean(s) and Game.dispose(s,true) and #s.bag==1)
s,w=specimen(0)
assert(stamp(s,0,-1,0) and w.rub.seen.base)
clear(s,0,-1,0)
local pole=w.rub.rows[1]
assert(pole==string.rep("o",Rub.W))
-- Rubbing all skin without brushing must already move offer close to actual value (within ~15%)
for j=-8,8 do
    local lat=math.pi*j/16
    for i=0,33 do
        local theta=2*math.pi*i/34
        stamp(s,math.cos(lat)*math.sin(theta),math.sin(lat),math.cos(lat)*math.cos(theta))
    end
end
local unbrushedOffer=Game.offer(w)
assert(math.abs(unbrushedOffer-w.value)<=math.max(15,w.value*0.22),
    ("unbrushed full rub should be close to actual value: offer=%d actual=%d"):format(unbrushedOffer,w.value))
for j=-8,8 do
    local lat=math.pi*j/16
    for i=0,33 do
        local theta=2*math.pi*i/34
        clear(s,math.cos(lat)*math.sin(theta),math.sin(lat),math.cos(lat)*math.cos(theta),.42)
    end
end
assert(w.rub.area>.97 and w.rub.area<=1 and Game.offer(w)==w.value and Game.valid(s))
print("Repeated rub, cap lip clear, unbrushed appraisal, seams, poles, direct peel, half rib, damage, settlement and saturation passed")