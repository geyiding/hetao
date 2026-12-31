-- 《开个核桃》 TapTap Maker / UrhoX
local UI=require("urhox-libs/UI")
local Telemetry=require("Walnut/Telemetry")
local App=require("Walnut/App")
local Store=require("Walnut/Store")
local Audio=require("Walnut/Audio")
local Stage=require("Walnut/StageWidget")
local View=require("Walnut/UIBuilder")
local app,surface
local function scale() return app.scale end
local function layout(force)
    local w,h=graphics:GetWidth(),graphics:GetHeight()
    if w<1 or h<1 then return end
    local safe=GetSafeAreaInsets and GetSafeAreaInsets(false)
    local left=safe and safe.min.x or 0
    local right=safe and safe.max.x or 0
    local top=safe and safe.min.y or 0
    local bottom=safe and safe.max.y or 0
    if top>h*.18 then top=0 end
    if bottom>h*.18 then bottom=0 end
    if sdk and sdk.GetNativeExitMenuRect then
        local ok,menu=pcall(sdk.GetNativeExitMenuRect,sdk)
        if ok and type(menu)=="table" and menu.bottom then
            local below=menu.bottom*h
            if below>0 and below<h*.15 then top=math.max(top,below) end
        end
    end
    local available=h-top-bottom
    local span=w-left-right
    if available/span<1.75 then span=available*390/844 end
    span=math.min(span,available*390/684)
    local factor=span/390
    local x=math.floor(left+(w-left-right-span)*.5+.5)
    if not force and app.w==w and app.height==h and app.scale==factor and app.top==top and app.bottom==bottom and app.x==x then return end
    app.w,app.height,app.x,app.top,app.bottom=w,h,x,top,bottom
    app.scale,app.h,app.ox,app.oy=factor,available/factor,x/factor,top/factor
    if surface then
        app:cancelPointer()
        UI.SetScale(scale)
        surface:SetStyle({left=app.ox,top=app.oy,width=390,height=app.h})
        View.syncRenameInput(app)
        UI.Layout()
    end
    Stage.resize(x,math.floor(top+.5),math.floor(span+.5),math.floor(available+.5),app.h)
end
function Start()
    graphics.windowTitle="开个核桃"
    -- Earliest safe lifecycle initialization for GameGrowth SDK:
    -- read minimal save progress first (default 2,000 start cash is NOT progress),
    -- and always initialize before 3D scene / UI / audio setup.
    local okApp, appOrErr = pcall(App.new)
    local isOldUser = nil
    if okApp and appOrErr and appOrErr.store and appOrErr.store.data then
        local d = appOrErr.store.data
        local bizOpened = d.business and (d.business.opened or 0) or 0
        local runOpened = d.run and (d.run.opened or 0) or 0
        local games = d.games or 0
        isOldUser = (bizOpened > 0 or runOpened > 0 or games > 0)
    end
    Telemetry.init(isOldUser)
    if not okApp then error(appOrErr) end
    app = appOrErr
    app:syncPage()
    Telemetry.milestone("new_user", "进入市集")

    Stage.init()
    layout(true)
    UI.Init({theme="default-dark",scale=scale,fonts={
        {family="sans",weights={normal="Fonts/MiSans-Regular.ttf",bold="Fonts/MiSans-Bold.ttf"}},
        {family="serif",weights={normal="Fonts/MarketSerif.ttf"}},
        {family="brush",weights={normal="Fonts/MarketBrush.ttf"}},
    }})
    Audio.init(Stage.scene,app.store.data.prefs)
    local root
    root,surface=View.create(app)
    UI.SetRoot(root)
    app:pose()
    SubscribeToEvent("Update","WalnutUpdate")
    SubscribeToEvent("InputFocus","WalnutFocus")
    app.rank:sync(false)
    print("[Walnut] ready")
end
function WalnutUpdate(_,ev)
    local dt=math.max(0,ev["TimeStep"]:GetFloat())
    if time.frameNumber%20==0 or graphics:GetWidth()~=app.w or graphics:GetHeight()~=app.height then layout(false) end
    if app.store.uid~=Store.account() then
        app.rank.epoch=app.rank.epoch+1
        app.renameEpoch=(app.renameEpoch or 0)+1
        if UI.GetFocus()==app.renameInput then UI.ClearFocus() end
        local nextApp=App.new()
        surface.app=nextApp
        nextApp.surround=app.surround
        nextApp.surround.owner=nextApp
        nextApp.renameInput=app.renameInput
        app=nextApp
        app.rank:sync(false)
        Audio.prefs=app.store.data.prefs
        Audio.refresh()
        layout(true)
    end
    app:tick(math.min(.05,dt),dt)
    View.syncRenameInput(app)
end
function WalnutFocus(_,ev)
    local focus=ev:GetBool("Focus") and not ev:GetBool("Minimized")
    app.paused=not focus
    Audio.paused=not focus
    app:cancelPointer()
    if not focus and UI.GetFocus()==app.renameInput then UI.ClearFocus() end
    Audio.refresh()
    if not focus then
        if app.store.dirty then app.store:commit() end
        Telemetry.flush()
    end
    if focus then app.rank:sync(app.modal=="rank" and app.boardTab~="local") end
end
function Stop()
    if app then app:cancelPointer() end
    if app and app.store.dirty then app.store:commit() end
    Telemetry.flush()
    if app then app.rank.epoch=app.rank.epoch+1 end
    Audio.paused=true
    if Audio.prefs then Audio.refresh() end
    UI.Shutdown()
    app,surface=nil,nil
end
