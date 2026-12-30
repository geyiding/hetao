local P=require("Walnut/PriceBook")
local S=require("Walnut/Shape")
local B=require("Walnut/Guide")
local D=require("Walnut/Data")
local function close(a,b) assert(math.abs(a-b)<1e-8,tostring(a).." ~= "..tostring(b)) end
for i,v in ipairs(D.varieties) do
    assert(P.notes[i][1]==v.name and #P.notes[i]==6)
    local prev=0
    for k=280,520 do
        local base=S.edgePrice(i,k/10)
        assert(base>=prev and base>=1)
        prev=base
    end
    local p=B.profiles[i]
    for d=3,7 do assert(S.options(i,d)[p.options[d][1]].k>=1) end
end
local quotes={150,260,300,500,800,1500,3500,4500,5500}
for i,amount in ipairs(quotes) do close(P.edge(6,34+i)/P.edge(6,37),amount/300) end
close(P.edge(1,42)/P.edge(1,40),425/200)
close(P.edge(6,39.5)/P.edge(6,40),1150/1500)
local g=B.open({s={stage="market"}})
B.action(g,"pickVariety",7)
local m=g.mix
B.action(g,"category",8)
for i=1,6 do B.action(g,"option",4) end
B.action(g,"category",7)
B.action(g,"option",2)
assert(m.w.edge==40.5 and m.tags[8].k==397 and m.value==1039)
assert(m.tags[4].k==1 and m.tags[6].k==1 and m.tags[7].k==1)
local n,maximum=0,0
local function visit(d)
    if d==11 then n=n+1 maximum=math.max(maximum,m.value) return end
    if d==8 then
        B.action(g,"category",8)
        for i=1,11 do B.action(g,"option",1) end
        for edge=300,405 do
            assert(m.picks[8]==edge)
            visit(d+1)
            B.action(g,"category",8)
            B.action(g,"option",3)
        end
    else
        for _,idx in ipairs(B.profiles[7].options[d]) do
            B.action(g,"category",d)
            B.action(g,"option",idx)
            visit(d+1)
        end
    end
end
visit(1)
assert(n==38160 and maximum==1039)
print("PASS: 12 price notes, 2892 size checks, 11 quotes, 38160 Shenji anatomy combinations, standard material max",maximum)
