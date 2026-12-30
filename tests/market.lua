local G=require("Walnut/GameState")
local Rub=require("Walnut/Rub")
local s=G.new(11882,true)
local function fund(n)
    s.cash=s.cash+n s.sold=s.sold+n
end
fund(3000)
local original={table.unpack(s.stock)}
local cash=s.cash
for i=1,3 do
    local w=original[i]
    assert(w==s.stock[i] and G.buy(s,i,true))
    cash=cash-w.cost
    assert(s.cash==cash and s.sealed[i]==w and G.valid(s))
    for j=i+1,3 do assert(s.stock[j]==original[j]) end
end
assert(s.opened==0 and #s.sealed==3 and G.total(s)==cash and not G.rescue(s))
local ids={}
for i,w in ipairs(s.stock) do ids[i]=w.seed end
s=cjson.decode(cjson.encode(s))
assert(G.valid(s) and G.unseal(s,2) and not G.unseal(s,1))
assert(s.current.seed==original[2].seed and s.cash==cash and s.opened==1)
assert(G.stash(s) and s.opened==0 and not G.stash(s))
assert(G.unseal(s,3) and G.cut(s) and not G.stash(s))
assert(G.strip(s) and G.finishClean(s) and G.dispose(s,true))
for i,w in ipairs(s.stock) do assert(w.seed==ids[i]) end
assert(#s.sealed==2 and #s.bag==1 and s.bag[1].value==original[2].value)
assert(G.sell(s,1) and G.valid(s))
for i,w in ipairs(s.stock) do assert(w.seed==ids[i]) end
local a=G.new(342)
assert(not G.buy(a,1,true) and G.buy(a,1) and not G.stash(a))
assert(G.strip(a))
local r=a.current.rub
local d={x=0,y=0}
local function clean() return r.clean[Rub.H//2+1]:byte(1)-48 end
for sweep=1,5 do
    for i=1,120 do
        local px=sweep%2==1 and i or 120-i
        local pass=Rub.stroke(d,px,0)
        Rub.stamp(a,0,0,-1,.26,13,true,pass)
    end
    assert(clean()==math.min(63,13*sweep),"pass dose "..sweep.." got "..clean())
    print("Pass "..sweep.." clean depth "..clean().." / 63")
end
assert(a.stage=="clean" and r.effort<.1)
print("PASS: retain original 3 offers, sealed restore, pay once, item unchanged, no repeat wash per pixel")
