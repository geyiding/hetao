local A={}
local files={market="audio/music_1798685307205.ogg",cut="Audio/cut.mp3",peel="Audio/peel.mp3",cash="Audio/cash.mp3",
    cash_big="audio/sfx/walnut_cash_big.mp3",spend="audio/sfx/walnut_spend.mp3",
    big="Audio/big.mp3",tap="Audio/tap.wav",pick="Audio/pick.wav",ding="Audio/ding.wav",drop="Audio/drop.wav",slide="Audio/slide.wav"}
local tracks={}
local function sound(k)
    if not tracks[k] then tracks[k]=cache:GetResource("Sound",files[k]) end
    return tracks[k]
end
function A.init(scene,prefs)
    A.prefs=prefs
    local n=scene:CreateChild("市声")
    A.voices,A.last,A.t,A.slot={}, {},0,0
    for i=1,6 do
        local src=n:CreateComponent("SoundSource")
        src.soundType=SOUND_EFFECT
        A.voices[i]=src
    end
    A.music=n:CreateComponent("SoundSource")
    A.music.soundType=SOUND_MUSIC
end
function A.refresh()
    if not A.prefs.sound or A.paused then for _,s in ipairs(A.voices) do s:Stop() end end
    if not A.prefs.music or A.paused then A.music:Stop() return end
    if A.unlocked and not A.music.playing then
        local m=sound("market")
        if m then m.looped=true A.music:Play(m,0,.28) end
    end
end
function A.unlock()
    if A.unlocked then return end
    A.unlocked=true
    if audio and audio.initialized and not audio.playing then audio:Play() end
    A.refresh()
end
function A.play(k,gain)
    if not A.unlocked or A.paused or not A.prefs.sound or A.t-(A.last[k] or -1)<.055 then return end
    local snd=sound(k)
    if not snd then return end
    A.last[k]=A.t
    A.slot=A.slot%#A.voices+1
    A.voices[A.slot]:Play(snd,0,gain or .78)
end
return A