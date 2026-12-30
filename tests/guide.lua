local Book=require("Walnut/Guide")
local Shape=require("Walnut/Shape")
local Data=require("Walnut/Data")
local G=require("Walnut/GameState")
local s=G.new(81234,true)
local before=cjson.encode(s)
local app={s=s,page="market"}
local g=Book.open(app)
local function act(k,i) Book.action(g,k,i) return g.mix end
local function verify(m)
    assert(m.w.type==m.variety and m.w.value==m.value and m.w.ripe==0)
    assert(m.value==Shape.price(m.tags) and m.delta==m.value-m.original)
    for d=1,10 do
        local code=m.picks[d]
        assert(Book.optionAllowed(m.variety,d,code))
        if d==8 then assert(math.abs(m.w.edge-code/10)<.01)
        else
            assert(m.tags[d]==Book.options(m.w,d)[code],m.variety.." / "..d)
            assert(#Book.label(m,d,code)>0)
        end
    end
    assert(Book.pose(g).fruit==m.w)
end
assert(#Book.profiles==12 and #Data.varieties==12)
local seen,rejected,checks=0,0,0
for id,p in ipairs(Book.profiles) do
    act("category",0)
    local m=act("pickVariety",id)
    assert(m.variety==id and m.delta==0 and m.picks[8]==p.size[2])
    verify(m)
    for d=1,10 do
        act("category",d)
        if d==8 then
            for _,step in ipairs({1,4}) do
                for _=1,30 do act("option",step) verify(m) end
                assert(m.picks[8]==p.size[step==1 and 1 or 3])
            end
            for _=p.size[1],p.size[3] do
                act("option",2) verify(m) checks=checks+1
            end
        else
            for k in ipairs(Book.options(m.w,d)) do
                local original=m.w
                act("option",k)
                if Book.optionAllowed(id,d,k) then
                    assert(m.w~=original and m.picks[d]==k)
                    seen=seen+1
                else assert(m.w==original) rejected=rejected+1 end
                verify(m)
            end
        end
    end
    m=act("resetMix")
    assert(m.variety==id and m.delta==0)
    act("info")
    for _,k in ipairs({4,6,7,3,10}) do act("study",k) assert(m.detail==k) verify(m) end
    act("info") assert(m.detail==0)
    act("kindNext") assert(g.mix.variety==id%12+1)
    act("kindPrev") assert(g.mix.variety==id)
    local source=Data.fruit({seed=7199,opened=9,perks={}},id,1,true)
    source.edge=55 source.ripe=2 source.ribs=4 source.shortRib=false
    local frozen=cjson.encode(source)
    local other=Book.open({s={stage="result",current=source}})
    assert(other.mix.adapted and other.mix.w~=source and other.mix.w.edge==p.size[3]/10)
    Book.action(other,"kindNext")
    Book.action(other,"switchBase")
    assert(other.mix.variety==id and other.mix.fromItem and cjson.encode(source)==frozen)
end
local m=act("pickVariety",2)
assert(m.picks[4]==3 and m.picks[6]==3)
act("category",7) act("look",2) m.spin={}
local q=m.spin
act("option",2)
assert(m.spin==q and Book.pose(g).yaw==90)
assert(not Book.optionAllowed(2,4,1) and not Book.optionAllowed(7,6,3))
assert(not Book.optionAllowed(11,1,6) and Book.optionAllowed(12,1,6))
assert(Book.profiles[7].height>1.15 and Book.profiles[7].depth>1)
assert(Book.profiles[3].height>Book.profiles[10].height)
assert(cjson.encode(app.s)==before)
print("PASS: 12 cultivars,",seen,"allowed,",rejected,"rejected,",checks,"size steps, views, reset, source isolation")
