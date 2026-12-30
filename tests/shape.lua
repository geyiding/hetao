local Data=require("Walnut/Data")
local Shape=require("Walnut/Shape")
local Game=require("Walnut/GameState")
local Guide=require("Walnut/Guide")
local keys,counts={},{}
local function check(w)
    local tags,price=Shape.read(w)
    assert(#tags==10 and price==w.value)
    local names={}
    for i,trait in ipairs(tags) do names[i]=trait.name end
    local key=table.concat(names,"|")
    assert(not keys[key] or keys[key]==w.value,"same tags, different prices")
    keys[key]=w.value
    local clone={}
    for k,v in pairs(w) do clone[k]=v end
    clone.type=clone.type%6+1
    clone.seed=clone.seed+19
    clone.tone=.25 clone.grade="irrelevant" clone.cost=1 clone.bid=17
    Shape.set(clone)
    local updated=Shape.traits(clone)
    assert(Shape.edgeCode(clone)==Shape.edgeCode(w))
    for i=1,9 do assert(updated[i].k==tags[i].k) end
    updated[10]=tags[10]
    assert(Shape.price(updated)==w.value)
    local band=Guide.tier(w)
    counts[band]=(counts[band] or 0)+1
end
for i=1,2000 do
    local s=Game.new(i*4781)
    s.opened=i%12
    s.cash=9999
    s.perks[6]=i%2==1
    s.perks[5]=i%3==1
    local batch=Data.basket(s)
    s.bag={batch[2]}
    for _,w in ipairs(batch) do check(w) end
    for _,w in ipairs(Data.shop(s)) do check(w) end
    check(Game.cardPair(batch[1]).b)
end
for i=1,10 do check(Guide.sample(i)) end
local top=Guide.sample(1)
local f={}
for k,v in pairs(top) do f[k]=v end
f.pattern=1
Shape.set(f)
assert(f.ribs==4 and f.value==68388 and top.value==113980)
print("Same 48.2mm four-rib shape, coarse vs flowing grain",top.value,f.value)
f.defect=2 Shape.set(f)
assert(f.value==6839)
print("Flowing grain after crack",f.value)
local n=0
for _ in pairs(keys) do n=n+1 end
print("PASS: 14010 draws, "..n.." distinct label combinations, no appraisal mismatch")
