-- Isolated snapshots and deterministic market cases, no real account or I/O.
local G=require("Walnut/GameState")
local D=require("Walnut/Data")
local S=require("Walnut/Store")
local Rank=require("Walnut/Rank")
local Rub=require("Walnut/Rub")
local Shape=require("Walnut/Shape")
local function copy(t) return cjson.decode(cjson.encode(t)) end
local oldFS,oldFile,oldCloud=fileSystem,File,clientCloud
clientCloud=nil
local disk,denied,miss,truncate,writes={},nil,nil,nil,0
FILE_READ,FILE_WRITE=0,1
fileSystem={FileExists=function(_,name)
    if name==miss then miss=nil return false end
    return disk[name]~=nil
end}
function File(name,mode)
    return {IsOpen=function() return mode~=0 or name~=denied end,
        ReadString=function()return disk[name] end,
        WriteString=function(_,x) writes=writes+1 disk[name]=truncate and name:find(truncate,1,true) and "{" or x end,
        Close=function()end}
end
local st=S.open(822)
local s=st.data.business
assert(st:commit() and G.buy(s,1,true) and st:commit())
local last="walnut_run_v2_guest_"..st.active..".json"
local raw=disk[last]
local before=writes
denied=last
for i=1,2 do
    local bad=S.open(i)
    assert(bad.locked and not bad:commit() and not bad:commit("rub"))
    assert(writes==before and disk[last]==raw)
end
denied=nil miss=last
st=S.open(102)
assert(not st.locked and st.rev==2 and #st.data.business.sealed==1 and st.data.business.cash==s.cash)
-- First full snapshot, page reuse, a changed page, interruption and mirror recovery.
s=st.data.business
for i=1,130 do s.bag[i]=D.fruit(s,4,2,true) end
assert(st:commit())
before=writes
assert(G.buy(s,1) and Rub.stamp(s,0,0,-1,.245,63,false) and st:commit("rub"))
assert(writes==before+1)
local seen=st.rev
local restored=S.open(120)
assert(restored.rev==seen and #restored.data.business.bag==130)
assert(restored.data.business.current.rub.rev==s.current.rub.rev)
s.bag[51].ridge=223
before=writes
assert(st:commit("care",51) and writes==before+3)
assert(S.open(120).data.business.bag[51].ridge==223)
truncate="_bag_"
s.bag[52].ridge=337
assert(not st:commit("care",52))
assert(S.open(121).data.business.bag[52].ridge==nil)
truncate=nil
assert(st:commit())
local ref=st.roots[st.active].pages.bag[2]
local name="walnut_run_v2_guest_bag_2_"..math.floor(ref.slot)..".json"
local original=disk[name]
assert(original and original==disk[name..".bak"])
disk[name]="{"
local mirror=S.open(3)
assert(mirror.recovered and not mirror.locked and mirror.data.business.bag[52].ridge==337)
disk[name..".bak"]="{"
local protected=S.open(4)
assert(protected.locked and not protected:commit())
disk[name],disk[name..".bak"]=original,original
-- Read a valid v3 packet and migrate without touching the only good file.
local function digest(str)
    local n=17
    for i=1,#str do n=(n*131+str:byte(i))%2147483647 end
    return n
end
local legacy=cjson.encode(st.data)
disk={[last]=cjson.encode({uid="guest",rev=2,payload=legacy,check=digest(legacy.."guest2"),v=3})}
local old=disk[last]
local migrant=S.open(9)
assert(not migrant.locked and migrant.rev==2 and #migrant.data.business.bag==130)
assert(migrant:commit() and disk[last]==old and #S.open(1).data.business.bag==130)
print("PASS: read faults, unchanged-page reuse, failed page, independent mirror, v3 migration")

-- Earned protection is tied to one affordable lot, including a direct stash.
s=G.new(1102788,true)
s.opened=5 s.lossStreak=5
s.stock=D.basket(s)
assert(s.stock[1].relief and not s.stock[2].relief and not s.stock[3].relief)
s=copy(s)
assert(G.adFreeSealed(s))
for _,v in ipairs(s.sealed) do assert(not v.relief) end
assert(G.buy(s,1,true) and s.lossStreak==0 and not s.sealed[4].relief)
for j=1,10 do
    assert(G.shuffle(s))
    for _,v in ipairs(s.stock) do assert(not v.relief) end
end
s.lossStreak=5 s.stock=D.basket(s)
assert(G.shuffle(s) and s.lossStreak==0 and not s.stock[1].relief)
assert(G.buy(s,1))
local seed=s.current.seed
assert(Rub.stamp(s,0,0,-1,.245,25,false) and G.canStash(s))
assert(G.stash(s) and G.unseal(s,#s.sealed) and not s.current.rub and s.current.seed==seed)
assert(Rub.stamp(s,0,0,-1,.245,63,false) and not G.canStash(s) and not G.stash(s))
local item=D.fruit(s,7,1,true)
item.outer,item.skin,item.ripe,item.defect,item.stallEvent=49,"青皮紧实",0,0,1
local function test(edge,dealer)
    local w=copy(item)
    w.edge,w.belly,w.height,w.dealer=edge,edge,edge*1.2,dealer
    Shape.set(w)
    local state={current=w,stage="knife"}
    Rub.stamp(state,-1,0,0,.245,63,false)
    local price=G.offer(w)
    assert(w.rub.seen.left and not w.rub.seen.right and w.rub.area<.01)
    local r=copy(state)
    assert(r.current.dealer==dealer and G.offer(r.current)==price)
    Rub.stamp(state,1,0,0,.245,63,false)
    return price,G.offer(w)
end
local a,b=test(35,2)
local c,d=test(39,2)
assert(a==c and b~=d)
assert(test(35,1)<=a and test(35,3)>=a)
assert(test(35,3)-test(35,1)<=a*.061+1)
print("PASS: one protected lot, resealing, hidden size isolation and dealer spread",a,c,b,d)
-- Use the same real seeded runs that previously produced +1000 phantom
-- profit and an unsaveable daily record. No ad SDK or online calls here.
for _,seed in ipairs({1798,3596}) do
    disk={}
    st=S.open(seed)
    s=st.data.run
    local function sell()
        for i=3,1,-1 do
            if s.stock[i].cost<=s.cash then
                assert(G.buy(s,i) and G.strip(s) and G.finishClean(s) and G.dispose(s,false))
                return true
            end
        end
    end
    while G.canBuy(s) do assert(sell()) end
    assert(G.adArenaFund(s) and sell())
    if seed==3596 then assert(sell() and s.cash==490) end
    assert(st:commit())
    local amount=s.cash
    local prevRev=st.rev
    truncate=".json"
    assert(not st:finish("20261230") and s.stage=="market" and st.rev==prevRev and st.data.games==0)
    truncate=nil
    assert(st:finish("20261230") and st.data.games==1 and not st:finish("20261230"))
    local reloaded=S.open(837)
    local net=amount-2000
    assert(reloaded.data.run.profit==net and reloaded.data.history[1].profit==net)
    assert(reloaded.data.history[1].capital==2000 and reloaded.data.daily.profit==net)
    assert(Rank.new(reloaded):best("total")==net and reloaded:commit())
    print("PASS: additional funding, interrupted settlement, retry, actual net",seed,net)
end
fileSystem,File,clientCloud=oldFS,oldFile,oldCloud
