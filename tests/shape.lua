local Data=require("Walnut/Data")
local Shape=require("Walnut/Shape")
local Game=require("Walnut/GameState")
local Guide=require("Walnut/Guide")
local keys,counts={},0
local function check(w)
    local tags,price=Shape.read(w)
    assert(#tags==15 and price==w.value)
    local names={}
    for i,trait in ipairs(tags) do names[i]=trait.name end
    local key=w.type.."|"..tags.repair.."|"..table.concat(names,"|")
    assert(not keys[key] or keys[key]==w.value,"same tags, different prices")
    keys[key]=w.value
    local clone={}
    for k,v in pairs(w) do clone[k]=v end
    -- Keep the cultivar and shapeSeed: changing cultivar also changes
    -- which tips and bases the market generates from that seed.
    clone.seed=clone.seed+19
    clone.tone=.25 clone.grade="irrelevant" clone.cost=1 clone.bid=17
    Shape.set(clone)
    assert(Shape.edgeCode(clone)==Shape.edgeCode(w))
    assert(clone.value==w.value)
    counts=counts+1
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
    local pair=Game.cardPair(batch[1])
    if pair then check(pair.b) else assert(batch[1].value==0) end
end
local g=Guide.open({s={stage="market"}})
for id=1,#Data.varieties do
    Guide.action(g,"pickVariety",id)
    check(g.mix.w)
end
-- Keep a fixed out-of-sample fruit to test continuation and flaw ratios.
local f={type=6,shapeSeed=81159,seed=81159,ribs=4,pattern=4,edge=48.2,
    height=49.1,belly=48,defect=0,previewCodes={6,3,1,3},previewThickness=2}
local base=math.floor(90*5500/1500*1.31^5.2+.5)
local function expected(grain,flaw)
    return math.floor(base*32*1.65*grain*1.51*1.31*flaw+.5)
end
assert(Shape.set(f).value==expected(1.75,1))
f.pattern=1
assert(Shape.set(f).value==expected(1.05,1))
f.defect=2
assert(Shape.set(f).value==expected(1.05,.10))
local n=0
for _ in pairs(keys) do n=n+1 end
print("PASS: "..counts.." draws, "..n.." distinct label combinations, no appraisal mismatch")
