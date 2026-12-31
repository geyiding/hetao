-- Business warehouse square-grid layout (3 categories: sealed / single / pair; 3x3 square slots + detail card).
-- All tabs are sorted by descending price, paginated 9 slots per page so large inventories stay fast.
local D=require("Walnut/Data")
local G=require("Walnut/GameState")
local M={}
local PER_PAGE=9
M.PER_PAGE=PER_PAGE

local function sortKey(s,w,sealed,idx)
    if sealed then
        return w.cost or 0,w.guarantee or 0,w.outer or 0,idx
    end
    local live=G.worth(s,w)
    local base=w.value or 0
    local tie=w.b and D.pairPct(w) or ((w.edge or 0)+(w.belly or 0)+(w.height or 0))
    return live,base,tie,idx
end

local function compareEntry(a,b)
    if a.p1~=b.p1 then return a.p1>b.p1 end
    if a.p2~=b.p2 then return a.p2>b.p2 end
    if a.p3~=b.p3 then return a.p3>b.p3 end
    return a.idx>b.idx
end

function M.counts(s)
    local single,pair=0,0
    for _,w in ipairs(s.bag) do
        if w.b then pair=pair+1 else single=single+1 end
    end
    return #s.sealed,single,pair
end

function M.defaultFilter(s,preferred)
    if preferred=="sealed" or preferred=="single" or preferred=="pair" then
        return preferred
    end
    local sealedN,singleN,pairN=M.counts(s)
    if singleN>0 then return "single" end
    if pairN>0 then return "pair" end
    if sealedN>0 then return "sealed" end
    return "single"
end

function M.items(s,filter)
    local f=M.defaultFilter(s,filter)
    local out={}
    if f=="sealed" then
        for i=1,#s.sealed do
            local w=s.sealed[i]
            local p1,p2,p3=sortKey(s,w,true,i)
            out[#out+1]={fruit=w,idx=i,sealed=true,p1=p1,p2=p2,p3=p3}
        end
    else
        for i=1,#s.bag do
            local w=s.bag[i]
            local ok=(f=="pair" and w.b) or (f=="single" and not w.b)
            if ok then
                local p1,p2,p3=sortKey(s,w,false,i)
                out[#out+1]={fruit=w,idx=i,sealed=false,p1=p1,p2=p2,p3=p3}
            end
        end
    end
    table.sort(out,compareEntry)
    return out
end

-- Bag indices sorted in the same descending price order for single/pair inspection navigation.
function M.sortIndices(s,isPair)
    local items=M.items(s,isPair and "pair" or "single")
    local indices={}
    for i,it in ipairs(items) do indices[i]=it.idx end
    return indices
end

function M.page(app)
    app.filter=M.defaultFilter(app.s,app.filter)
    local list=M.items(app.s,app.filter)
    local pages=math.max(1,math.ceil(#list/PER_PAGE))
    if app.catalogLocate and app.catalogFruit then
        for pos,it in ipairs(list) do
            if it.fruit==app.catalogFruit then
                app.catalogPage=math.floor((pos-1)/PER_PAGE)+1
                break
            end
        end
        app.catalogLocate=nil
    end
    app.catalogPage=math.max(1,math.min(app.catalogPage or 1,pages))
    local h=app.h
    local dockH=74
    local top=112
    local cardH=math.max(194,math.min(212,math.floor(h*.252)))
    local pagerH=28
    local cardY=h-dockH-cardH-6
    local pagerY=cardY-pagerH-4
    local availH=math.max(180,pagerY-top-8)
    local gap=8
    local cell=math.min(116,math.floor((availH-gap*2)/3))
    local gridW=cell*3+gap*2
    local gridH=cell*3+gap*2
    local startX=math.floor((390-gridW)*.5)
    local startY=top+math.floor((availH-gridH)*.5)

    local slots={}
    local offset=(app.catalogPage-1)*PER_PAGE
    for j=1,PER_PAGE do
        local item=list[offset+j]
        if not item then break end
        local col=(j-1)%3
        local row=math.floor((j-1)/3)
        -- Compute better-partner check only for the visible slots on this page.
        local better=(not item.sealed and item.fruit.b) and G.betterForPair(app.s,item.idx) or nil
        slots[j]={
            slotIndex=j,
            fruit=item.fruit,
            idx=item.idx,
            sealed=item.sealed,
            better=better,
            x=startX+col*(cell+gap),
            y=startY+row*(cell+gap),
            size=cell,
            height=cell,
        }
    end

    -- Resolve selected slot (preserve selection by fruit reference if possible, otherwise default to 1).
    local sel=nil
    if app.catalogFruit then
        for _,sl in ipairs(slots) do
            if sl.fruit==app.catalogFruit then sel=sl break end
        end
    end
    if not sel then
        local si=math.max(1,math.min(app.catalogSel or 1,#slots))
        sel=slots[si]
    end
    if sel then
        app.catalogSel=sel.slotIndex
        app.catalogFruit=sel.fruit
    else
        app.catalogSel=1
        app.catalogFruit=nil
    end

    return {
        slots=slots,
        selected=sel,
        pages=pages,
        total=#list,
        top=startY,
        cell=cell,
        gap=gap,
        gridBottom=startY+gridH,
        pagerY=pagerY,
        cardY=cardY,
        cardH=cardH,
    }
end

return M
