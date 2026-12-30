local Book=require("Walnut/Guide")
local G=require("Walnut/GameState")
local s=G.new(81234,true)
local seed=s.seed
local a={s=s,page="market"}
assert(Book.open(a).index==1 and not Book.open(a).mine)
local prev=math.huge
for i,b in ipairs(Book.bands) do
    local w=Book.sample(i)
    assert(w.value<prev and Book.tier(w)==i)
    assert(Book.tier({value=b.min})==i)
    if i<#Book.bands then assert(Book.tier({value=b.min-1})==i+1) end
    prev=w.value
    print("guide",i,w.type,w.ribs,w.grade,w.value)
end
assert(s.seed==seed and s.cash==1000 and s.opened==0)
assert(G.buy(s,1) and G.strip(s) and G.finishClean(s))
local g=Book.open(a)
assert(g.compare and g.mine==s.current and g.index==Book.tier(s.current))
local net=s.current.value
assert(G.dispose(s,false) and Book.open(a).mine.value==net)
assert(G.valid(s))
print("PASS: ten tier boundaries, deterministic samples, result and last sold single")

local Shape=require("Walnut/Shape")
local function act(k,i) Book.action(g,k,i) end
local sample=Book.sample(1)
local snapshot=cjson.encode(sample)
local before=cjson.encode(s)
g=Book.open(a)
act("tier",1)
act("mix")
local m=g.mix
assert(m.w~=sample and m.value==sample.value and m.delta==0)
for i=1,10 do
    act("category",i)
    if i~=8 then
        for j,opt in ipairs(Book.options(m.w,i)) do
            local prior=Book.pose(g).fruit
            act("option",j)
            assert(m.tags[i]==opt and m.w~=prior and m.face==opt.face)
            assert(Shape.price(m.tags)==m.value and m.tier==Book.tier(m.w))
        end
    end
end
act("category",8)
for _,dir in ipairs({1,4}) do
    for j=1,28 do act("option",dir) end
    assert(m.w.edge==(dir==1 and 28 or 52))
    for i=1,10 do if i~=8 then assert(m.tags[i]==Book.options(m.w,i)[m.picks[i]]) end end
end
act("option",2) assert(m.w.edge==51.9)
act("kindNext") assert(m.variety==sample.type%6+1)
act("category",7)
for i=1,3 do act("option",i) assert(Book.pose(g).tilt==58) end
act("look",2) m.spin={}
local rotation=m.spin
act("option",1) assert(m.spin==rotation and Book.pose(g).yaw==90 and Book.pose(g).tilt==0)
act("category",10) assert(not m.spin and Book.pose(g).tilt==-90)
act("option",1)
local thin=m.tags[10].k
act("kindNext") act("kindNext")
assert(m.w.type==3 and m.tags[10].k==1 and thin<1 and m.picks[10]==1)
act("category",3)
local yaw=Book.pose(g).yaw
for i=1,4 do act("option",i) assert(Book.pose(g).yaw==yaw) end
act("resetMix") assert(g.mix.value==sample.value and g.mix.delta==0)
act("switchBase") assert(g.mix.source==g.mine)
act("backMix") assert(not g.mix and g.index==1)
assert(cjson.encode(sample)==snapshot and cjson.encode(s)==before)
print("PASS: all custom options, sizes, camera, valuation, reset and source isolation")
