-- Independent initial offers, then 600 business runs. Sell after fully
-- stripping. No pair trading, ads, manual rerolls or player save access.
local D=require("Walnut/Data")
local G=require("Walnut/GameState")
local function add(stats,w)
    local t=stats[w.type] or {v={},c={},loss=0,win=0,zero=0,big=0,huge=0,x10=0,round=0,multi=0,contracts=0}
    stats[w.type]=t
    local v,c=D.payout(w),w.cost
    local n=#t.v+1
    t.v[n],t.c[n]=v,c
    if v<c then t.loss=t.loss+1 elseif v>c then t.win=t.win+1 end
    if v==0 then t.zero=t.zero+1 end
    if v>=c*2 then t.big=t.big+1 end
    if v>=c*10 then t.x10=t.x10+1 end
    if v-c>=1000 then t.huge=t.huge+1 end
    if w.ribs>2 or w.shortRib then t.multi=t.multi+1 end
    if w.belly>=w.edge*.98 then t.round=t.round+1 end
    if D.bounty(w)>0 then t.contracts=t.contracts+1 end
end
local function report(stats)
    print("cultivar  n  medianCost  medianPayout  p99  max  loss  win  zero  x2  x10  net1000  round  unusualRibs  collector")
    for i,info in ipairs(D.varieties) do
        local t=stats[i]
        if t then
            table.sort(t.c) table.sort(t.v)
            local n=#t.v
            local j=math.ceil(n/2)
            print(info.short,n,t.c[j],t.v[j],t.v[math.ceil(n*.99)],t.v[n],t.loss,t.win,t.zero,t.big,t.x10,t.huge,t.round,t.multi,t.contracts)
        end
    end
    local t=stats[7]
    assert(t.multi==0 and t.round>0 and t.huge>0 and t.zero>0)
end
local stats={}
local s={seed=1475381,cash=1000,opened=0,business=true,bag={},perks={}}
for i=1,100000 do
    for _,w in ipairs(D.basket(s)) do add(stats,w) end
end
report(stats)
stats={}
for i=1,600 do
    s=G.new(i*83987,true)
    for j=1,40 do
        if not G.canBuy(s) then if not G.rescue(s) then G.shuffle(s) end end
        if s.stock[1].cost>s.cash then break end
        add(stats,s.stock[1])
        assert(G.buy(s,1) and G.strip(s) and G.finishClean(s) and G.dispose(s,false))
    end
end
report(stats)
