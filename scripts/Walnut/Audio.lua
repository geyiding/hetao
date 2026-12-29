-- ============================================================================
-- scripts/Walnut/Audio.lua
-- 程序化文玩核桃音效引擎（基于 urhox-libs/Audio/SoundSynth + SoundPlayer）
-- ============================================================================

local SoundSynth = require("urhox-libs/Audio/SoundSynth")
local SoundPlayer = require("urhox-libs/Audio/SoundPlayer")

local Audio = {}

---@type Scene|nil
local audioScene_ = nil
local initialized_ = false
local muted_ = false
local recipesDefined_ = false

local SOUND_NAMES = {
    "walnut_tap",
    "walnut_cut",
    "walnut_scar",
    "walnut_brush",
    "walnut_knock_good",
    "walnut_knock_mid",
    "walnut_knock_hollow",
    "walnut_caliper",
    "walnut_crack",
    "walnut_jackpot",
    "walnut_bust",
    "walnut_coin",
}

local function DefineRecipes()
    if recipesDefined_ then return end
    recipesDefined_ = true

    -- 温润红木按键声
    SoundSynth.Define("walnut_tap", {
        sampleRate = 32000, variants = 3, peak = 0.45,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.06)
            buf:Mix(T.Thump(r, 0.05, 620 + ctx.variant * 40, 220, 0.012, 0.014), 0, 0.8)
            buf:Mix(T.Burst(r, ctx.rng, 0.02, 0.005, { bandpass = 2400, q = 2.0 }), 0, 0.35)
            return buf:Decay(0.018)
        end,
    })

    -- 刀切新鲜青皮果肉（脆爽纤维切裂声）
    SoundSynth.Define("walnut_cut", {
        sampleRate = 32000, variants = 3, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.16)
            buf:Mix(T.Burst(r, ctx.rng, 0.12, 0.032, { bandpass = 1850 + ctx.variant * 160, q = 1.4 }), 0, 0.9)
            buf:Mix(T.Burst(r, ctx.rng, 0.08, 0.02, { highpass = 3400 }), 0.02, 0.55)
            buf:Mix(T.Thump(r, 0.07, 420, 140, 0.02, 0.025), 0, 0.45)
            return buf:Decay(0.055)
        end,
    })

    -- 刀刃划伤硬核桃壳（刺耳刮擦警告）
    SoundSynth.Define("walnut_scar", {
        sampleRate = 32000, variants = 2, peak = 0.80,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.22)
            buf:Mix(T.Chirp(r, 0.16, 2900, 1550, true), 0, 0.65)
            buf:Mix(T.Burst(r, ctx.rng, 0.18, 0.05, { bandpass = 3600, q = 3.5 }), 0, 0.85)
            return buf:Decay(0.07)
        end,
    })

    -- 硬毛刷清理绿渣（沙沙摩擦声）
    SoundSynth.Define("walnut_brush", {
        sampleRate = 32000, variants = 3, peak = 0.50,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.12)
            buf:Mix(T.Burst(r, ctx.rng, 0.11, 0.035, { highpass = 2800, lowpass = 7200, attack = 0.01 }), 0, 0.95)
            return buf:Decay(0.045)
        end,
    })

    -- 顶级玉骨核桃轻敲（清脆如玉石叮咚）
    SoundSynth.Define("walnut_knock_good", {
        sampleRate = 32000, variants = 3, peak = 0.82,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.26)
            local base = 1520 + ctx.variant * 65
            buf:Mix(AudioBuffer(r, 0.24):AddOscillator(WAVE_SINE, base, 0, 1):Decay(0.065, 0.0005), 0, 0.85)
            buf:Mix(AudioBuffer(r, 0.22):AddOscillator(WAVE_SINE, base * 1.49, 0, 1):Decay(0.05, 0.0005), 0, 0.55)
            buf:Mix(AudioBuffer(r, 0.18):AddOscillator(WAVE_SINE, base * 2.34, 0, 1):Decay(0.032, 0.0005), 0, 0.30)
            buf:Mix(T.Burst(r, ctx.rng, 0.015, 0.004, { highpass = 3000 }), 0, 0.50)
            return buf
        end,
    })

    -- 普通核桃轻敲（清脆木质嗒嗒声）
    SoundSynth.Define("walnut_knock_mid", {
        sampleRate = 32000, variants = 3, peak = 0.75,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.14)
            local base = 860 + ctx.variant * 45
            buf:Mix(AudioBuffer(r, 0.12):AddOscillator(WAVE_SINE, base, 0, 1):Decay(0.028, 0.0006), 0, 0.85)
            buf:Mix(AudioBuffer(r, 0.10):AddOscillator(WAVE_SINE, base * 1.72, 0, 1):Decay(0.018, 0.0006), 0, 0.40)
            buf:Mix(T.Burst(r, ctx.rng, 0.02, 0.006, { bandpass = 1800, q = 1.6 }), 0, 0.45)
            return buf
        end,
    })

    -- 空壳糠籽轻敲（闷空木壳噗噗声）
    SoundSynth.Define("walnut_knock_hollow", {
        sampleRate = 32000, variants = 2, peak = 0.75,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.15)
            buf:Mix(T.Thump(r, 0.12, 340, 185, 0.02, 0.032), 0, 0.95)
            buf:Mix(T.Burst(r, ctx.rng, 0.05, 0.015, { lowpass = 950 }), 0, 0.55)
            return buf
        end,
    })

    -- 游标卡尺精密刻度声
    SoundSynth.Define("walnut_caliper", {
        sampleRate = 32000, variants = 2, peak = 0.50,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.07)
            buf:Mix(T.Burst(r, ctx.rng, 0.025, 0.006, { bandpass = 4200, q = 4.0 }), 0, 0.8)
            buf:Mix(T.Chirp(r, 0.04, 2400, 3200, true), 0.005, 0.35)
            return buf
        end,
    })

    -- 阴干暴裂声（啪嚓！）
    SoundSynth.Define("walnut_crack", {
        sampleRate = 32000, variants = 2, peak = 0.88,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.28)
            buf:Mix(T.Burst(r, ctx.rng, 0.06, 0.012, { highpass = 1400 }), 0, 1.0)
            buf:Mix(T.Burst(r, ctx.rng, 0.09, 0.020, { bandpass = 2600, q = 1.5 }), 0.045, 0.85)
            buf:Mix(T.Thump(r, 0.14, 380, 95, 0.03, 0.045), 0, 0.65)
            return buf
        end,
    })

    -- 开出暴涨/异形/精配（古风五声金钟琶音）
    SoundSynth.Define("walnut_jackpot", {
        sampleRate = 32000, variants = 1, peak = 0.82,
        build = function(ctx)
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.95)
            local notes = { 523.25, 659.25, 783.99, 1046.50, 1318.51 } -- C5 E5 G5 C6 E6
            for i, freq in ipairs(notes) do
                local t0 = (i - 1) * 0.085
                local dur = 0.45
                local n = AudioBuffer(r, dur)
                    :AddOscillator(WAVE_SINE, freq, 0, 1)
                    :AddOscillator(WAVE_SINE, freq * 2.0, 0, 0.28)
                    :Decay(0.16, 0.002)
                buf:Mix(n, t0, 0.55)
            end
            return buf
        end,
    })

    -- 开垮低沉叹息音
    SoundSynth.Define("walnut_bust", {
        sampleRate = 32000, variants = 1, peak = 0.65,
        build = function(ctx)
            local T = ctx.toolbox
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.52)
            buf:Mix(T.Chirp(r, 0.45, 310, 155, true), 0, 0.75)
            buf:Mix(T.Thump(r, 0.35, 190, 98, 0.12, 0.14), 0.04, 0.55)
            return buf
        end,
    })

    -- 成交收钱铜钱叮当声
    SoundSynth.Define("walnut_coin", {
        sampleRate = 32000, variants = 2, peak = 0.72,
        build = function(ctx)
            local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.35)
            local n1 = AudioBuffer(r, 0.18):AddOscillator(WAVE_SINE, 1760, 0, 1):Decay(0.055, 0.001)
            local n2 = AudioBuffer(r, 0.24):AddOscillator(WAVE_SINE, 2349, 0, 1):Decay(0.075, 0.001)
            buf:Mix(n1, 0, 0.7)
            buf:Mix(n2, 0.075, 0.85)
            return buf
        end,
    })
end

function Audio.Init()
    if initialized_ then return end
    local ok, err = pcall(function()
        DefineRecipes()
        audioScene_ = Scene()
        SoundPlayer.Init({
            scene = audioScene_,
            voices = { SFX = 10 },
        })
        for _, name in ipairs(SOUND_NAMES) do
            SoundPlayer.Register(name, { bus = "SFX", max = 3, priority = 5 })
        end
        SoundSynth.Prepare(SOUND_NAMES)
        initialized_ = true
    end)
    if not ok then
        print("[WalnutAudio] Init skipped/failed: " .. tostring(err))
    else
        print("[WalnutAudio] Procedural audio initialized (" .. tostring(#SOUND_NAMES) .. " sounds)")
    end
end

---@param name string
---@param gain? number
---@param pitch? number
function Audio.Play(name, gain, pitch)
    if muted_ or not initialized_ then return end
    pcall(function()
        SoundPlayer.Play(name, { gain = gain or 0.85, pitch = pitch or 1.0 })
    end)
end

---@param quality integer 1..5
function Audio.PlayKnock(quality)
    if quality >= 4 then
        Audio.Play("walnut_knock_good", 0.95)
    elseif quality >= 2 then
        Audio.Play("walnut_knock_mid", 0.9)
    else
        Audio.Play("walnut_knock_hollow", 0.9)
    end
end

function Audio.ToggleMute()
    muted_ = not muted_
    return muted_
end

function Audio.IsMuted()
    return muted_
end

function Audio.Shutdown()
    if initialized_ then
        pcall(function() SoundPlayer.Shutdown() end)
        initialized_ = false
    end
    audioScene_ = nil
end

return Audio
