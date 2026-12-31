-- The skin must line up with the actual carved meshes, not with a stall tag.
local Game=require("Walnut/GameState")
local Shape=require("Walnut/Shape")
local Compare=require("Walnut/Compare")
local Husk=require("Walnut/Husk")
local function rise(p,angle,y)
    local r=math.sqrt(1-y*y)
    return Husk.rise(p,r*math.sin(angle),y,-r*math.cos(angle))
end
local function peaks(p,y)
    local function h(i) return rise(p,math.rad(i),y) end
    local count=0
    for i=0,359 do
        if h(i)>.025 and h(i)>h(i-1) and h(i)>=h(i+1) then count=count+1 end
    end
    return count
end
local function sample(seed,slot)
    return Game.new(seed,true).stock[slot or 3]
end
for _,w in ipairs({sample(14043,1),sample(14000),sample(14347,2)}) do
    assert(w.ribs==3 and not Husk.profile(w)) -- thin, medium, deep flesh
end
local half=Husk.profile(sample(14037))
assert(peaks(half,.62)==3 and peaks(half,-.42)==2)
assert(rise(half,0,.62)>.05 and rise(half,0,-.42)<.001)
local straight=sample(15047)
local p=Husk.profile(straight)
assert(p.lean==0 and Husk.profile(sample(14132)).lean>0)
local maxRise=rise(p,0,0)
straight.outer=straight.edge+14
assert(rise(Husk.profile(straight),0,0)<maxRise*.6)
straight.outer=nil
assert(not Husk.profile(straight))

-- The first component of the baked UV stores the flank sign in its
-- high half. A negative-to-positive transition crosses a raised seam.
local function checkMesh(w)
    local profile=assert(Husk.profile(w))
    local file=assert(io.open("assets/Models/Pit"..Compare.index(w)..".mdl","rb"))
    local bytes=file:read("*a")
    file:close()
    local mirror=Compare.variant(w)
    local box=Compare.bounds(w)
    local function flank(col)
        local pos=25+32*(74*241+col%240)
        local x,_,z=string.unpack("<fff",bytes,pos)
        if mirror%2==1 then x=box[1]+box[2]-x end
        if mirror>=2 then z=box[5]+box[6]-z end
        return string.unpack("<f",bytes,pos+24)>=.5,x,z*1.045*w.belly/w.edge
    end
    local count=0
    for i=0,239 do
        local neg,x,z=flank(i)
        if not neg and flank(i-1) then
            local angle=math.atan(x,-z)
            assert(rise(profile,angle,0)>.72*profile.height[1],w.grade.." seam "..i)
            count=count+1
        end
    end
    assert(count==w.ribs and peaks(profile,0)==count)
end
for _,seed in ipairs({14007,14299,15047,14514,15368}) do
    local w=sample(seed)
    checkMesh(w)
    w.seed=w.seed+1 -- alternate mesh reflection, preserving shapeSeed
    checkMesh(w)
end
local uneven=sample(14007)
uneven.previewThickness=4
local a=Husk.profile(uneven)
assert(peaks(a,0)==1)
uneven.seed=uneven.seed+2
local b=Husk.profile(uneven)
assert(math.abs(rise(a,0,0)-rise(b,math.pi,0))<.0001)

-- No writes to the fruit, no additional draw, no reappraisal on purchase.
local s=Game.new(15047,true)
local control=Game.new(15047,true)
assert(Game.buy(control,3) and Game.stash(control))
local w=s.stock[3]
local original=cjson.encode(w)
assert(w.cost==487 and Husk.profile(w))
assert(Game.buy(s,3) and Game.stash(s))
local resumed=cjson.decode(cjson.encode(s))
assert(Game.unseal(resumed,1))
local restored=Husk.profile(resumed.current)
assert(cjson.encode(w)==original and resumed.cash==Game.baseCapital(resumed)-w.cost)
assert(resumed.current.value==w.value and resumed.current.cost==w.cost)
assert(rise(restored,0,0)==maxRise and resumed.seed==s.seed)
assert(control.seed==s.seed and control.cash==s.cash)
for i,nextFruit in ipairs(control.stock) do
    assert(nextFruit.seed==s.stock[i].seed and nextFruit.cost==s.stock[i].cost)
end
print("PASS: husk visibility, baked seam alignment, short and unequal ribs, original price and sealed recovery")
