-- Shared slots for the UI and the 3D props rendered in the left of each drawer.
local M={}
function M.page(app)
    local s=app.s
    local cache=app.drawerCache
    local sealed=s.sealed or {}
    if cache and cache.owner==s and cache.h==app.h and cache.rev==app.store.rev and
        cache.filter==app.filter and cache.page==app.catalogPage and cache.n==#s.bag and cache.green==#sealed then return cache end
    local picks={}
    if app.filter=="all" or app.filter=="sealed" then
        for i=#sealed,1,-1 do picks[#picks+1]={fruit=sealed[i],idx=i,sealed=true} end
    end
    for i=#s.bag,1,-1 do
        local w=s.bag[i]
        if app.filter=="all" or (w.b and app.filter=="pair") or (not w.b and app.filter=="single") then
            picks[#picks+1]={fruit=w,idx=i}
        end
    end
    local pages=math.max(1,math.ceil(#picks/6))
    app.catalogPage=math.min(app.catalogPage or 1,pages)
    local top=app.h*.285+56
    local step=(app.h-top-151)/3
    local data={owner=s,h=app.h,rev=app.store.rev,n=#s.bag,green=#sealed,filter=app.filter,
        page=app.catalogPage,pages=pages,top=top,step=step,slots={}}
    for j=1,6 do
        local slot=picks[(app.catalogPage-1)*6+j]
        if slot then
            slot.x=10+187*((j-1)%2)
            slot.y=top+math.floor((j-1)/2)*step
            slot.height=step-7
            data.slots[j]=slot
        end
    end
    app.drawerCache=data
    return data
end
return M
