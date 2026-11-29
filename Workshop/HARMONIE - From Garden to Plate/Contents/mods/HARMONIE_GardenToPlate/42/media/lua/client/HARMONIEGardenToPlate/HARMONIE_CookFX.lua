--[[
    HARMONIE - From Garden to Plate: the cooking tab's sounds, speech lines
    and buff notices (client, 0.13.1).

    Sounds (owner: "เสียงมินิเกมมีไหม"): this mod's own synthesized sounds
    (tools/gen_cook_sounds.py), played the way The Way To Attack's are heard:
    short UI one-shots, a working sound played again whenever the last one
    ends. Loudness is picked by file (GTPC_X_v25 .. _v150) from the guide's
    settings (Cooking sounds), 0 = off.

    Speech (owner: "เวลาเกิดอะไรขึ้น หรือมีคำอธิบาย อยากให้เปลี่ยนเป็นบทพูด ... เหมือน
    ตัวละครพูด แนะนำ หรืออุทาน"): a line is picked at random from
    IGUI_GTPC_Say_<key>_1, _2, ... (as many as the translation has).

    Buffs: the authority (SP, or the MP server -- HARMONIE_CookBuffs.lua)
    says when one starts or wears off; the character says so too.
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookCore"
require "HARMONIEGardenToPlate/HARMONIE_CookBuffs"
require "HARMONIEGardenToPlate/HARMONIE_CookSoundLengths"

HARMONIE_GTP = HARMONIE_GTP or {}
HARMONIE_GTP.CookFX = HARMONIE_GTP.CookFX or {}
local FX = HARMONIE_GTP.CookFX
local K = HARMONIE_GTP.Cook
local log = function(fmt, ...) K.log(fmt, ...) end

local function T(key, ...)
    local ok, s = pcall(getText, key, ...)
    return ok and s or key
end

-- ------------------------------------------------------------------ sound
FX.volume = FX.volume or (GTPGuide and GTPGuide.soundPct) or 100   -- percent; the guide's prefs (sound=)

function FX.play(name)
    if not name or (isServer and isServer()) then return end
    local v = tonumber(FX.volume) or 100
    if v <= 0 then return end
    local best, bestD = 100, math.huge
    for _, lvl in ipairs(HARMONIE_GTP.CookSoundLevels or { 100 }) do
        local d = math.abs(lvl - v)
        if d < bestD then best, bestD = lvl, d end
    end
    local full = "GTPC_" .. name .. (best ~= 100 and ("_v" .. best) or "")
    local sm = getSoundManager and getSoundManager()
    if sm and sm.playUISound then
        local ok, err = pcall(sm.playUISound, sm, full)
        if not ok then K.logOnce("snd:" .. full, "could not play sound %s: %s", full, tostring(err)) end
    end
    K.logOnce("sndfirst:" .. name, "first cooking sound %s (volume %d%%, repeats not logged)", name, v)
end

-- call every frame while the work goes on: plays again when the last ends
function FX.keep(state, name)
    if not name then return end
    local now = getTimestampMs and getTimestampMs() or 0
    state.fxNext = state.fxNext or {}
    if now >= (state.fxNext[name] or 0) then
        FX.play(name)
        local len = (HARMONIE_GTP.CookSoundLength or {})["GTPC_" .. name] or 400
        state.fxNext[name] = now + math.max(120, len - 30)
    end
end

-- ------------------------------------------------------------------ speech
local counts = {}
-- how many lines a key has in this language (IGUI_GTPC_Say_<key>_1..n)
local function lineCount(key)
    if counts[key] then return counts[key] end
    local n = 0
    for i = 1, 12 do
        local k = "IGUI_GTPC_Say_" .. key .. "_" .. i
        if T(k) == k then break end
        n = i
    end
    counts[key] = n
    if n == 0 then K.logOnce("noline:" .. key, "no speech lines for %s", key) end
    return n
end

local last = {}
-- a random line (never the same twice in a row), or nil
function FX.line(key, ...)
    local n = lineCount(key)
    if n == 0 then return nil end
    local i = ZombRand(n) + 1
    if n > 1 and i == last[key] then i = i % n + 1 end
    last[key] = i
    return T("IGUI_GTPC_Say_" .. key .. "_" .. i, ...)
end

-- the character says it over their head (the world, not a window)
function FX.say(player, key, ...)
    local s = FX.line(key, ...)
    if s and player and player.Say then pcall(player.Say, player, s) end
    return s
end

-- ------------------------------------------------------------------ buffs
-- GTP 1.11.0: two buffs -- MAIN (no hunger / thirst, every dish of level
-- low+) and EXTRA (a recipe's kind); 1.11.2: several extras at once, one per
-- kind, each with its own real clock.
-- What this client knows (MP: the server's notices; clocks on this machine):
-- { tier, mainUntil, xs = { [kind] = { tier, rec, untilMs } } }
K.myBuff = nil
local function nowT()
    local okT, t = pcall(getTimestampMs)
    return okT and tonumber(t) or 0
end
-- the buffs now: { tier, mainLeft, xs = { { kind, tier, rec, left }, ... }
-- (K.EXTRA_ORDER order), kind = the first extra's kind } -- real minutes
-- left; nil when nothing is on
function K.myBuffNow(player)
    local out
    if not (isClient and isClient()) then
        local b = player and K.activeBuff and K.activeBuff(player)
        if not b then return nil end
        out = { tier = tonumber(b.tier) or 1, mainLeft = K.mainOn(b) and K.mainLeftMin(b) or 0, xs = {} }
        local now = nowT()
        for _, kind in ipairs(K.extrasOn(b)) do
            local x = b.xs[kind]
            out.xs[#out.xs + 1] = { kind = kind, tier = tonumber(x.tier) or 1, rec = x.rec, left = math.max(0, ((tonumber(x.untilMs) or 0) - now) / 60000) }
        end
    else
        local b = K.myBuff
        if not b then return nil end
        local now = nowT()
        out = { tier = b.tier or 1, mainLeft = math.max(0, ((tonumber(b.mainUntil) or 0) - now) / 60000), xs = {} }
        for _, kind in ipairs(K.EXTRA_ORDER or {}) do
            local x = b.xs and b.xs[kind]
            local left = x and math.max(0, ((tonumber(x.untilMs) or 0) - now) / 60000) or 0
            if left > 0 then out.xs[#out.xs + 1] = { kind = kind, tier = x.tier or 1, rec = x.rec, left = left } end
        end
    end
    if out.mainLeft <= 0 and #out.xs == 0 then return nil end
    out.kind = out.xs[1] and out.xs[1].kind or nil
    return out
end
-- "1 h 05 min" / "12 min"
function K.minutesText(mins)
    local m = math.max(0, math.floor((tonumber(mins) or 0) + 0.5))
    if m >= 60 then return T("IGUI_GTPP_TimeHM", tostring(math.floor(m / 60)), tostring(m % 60)) end
    return T("IGUI_GTPP_TimeM", tostring(m))
end
function K.onBuffNotice(player, args)
    player = player or (getPlayer and getPlayer())
    if type(args) ~= "table" then return end
    local now = nowT()
    local w = args.what
    if w == "on" or w == "now" then
        local xs = {}
        for kind, x in pairs(type(args.xs) == "table" and args.xs or {}) do
            xs[kind] = { tier = tonumber(x.tier) or 1, rec = x.rec, untilMs = now + (tonumber(x.left) or 0) * 60000 }
        end
        K.myBuff = { tier = tonumber(args.tier) or 1, mainUntil = now + (tonumber(args.mainLeft) or 0) * 60000, xs = xs }
    elseif w == "off" or w == "none" then
        K.myBuff = nil
    end
    local n = 0
    for _ in pairs(type(args.xs) == "table" and args.xs or {}) do n = n + 1 end
    log("buff notice: %s (main %.1f min, %d extra buff(s)%s)", tostring(w), tonumber(args.mainLeft) or 0, n, args.gain and (", new " .. tostring(args.gain)) or "")
    if w == "on" and player then
        local fn = HaloTextHelper and (HaloTextHelper.addGoodText or HaloTextHelper.addText)
        local tierName = K.tierName and K.tierName(args.tier) or tostring(args.tier)
        if fn then pcall(fn, player, T("IGUI_GTPP_HaloMain", tierName, K.minutesText(args.mainLeft))) end
        local g = args.gain and type(args.xs) == "table" and args.xs[args.gain]
        if g then
            if fn then pcall(fn, player, T("IGUI_GTPP_HaloExtra", T("IGUI_GTPC_Buff_" .. tostring(args.gain)), K.minutesText(g.left))) end
            FX.say(player, "Buff_" .. tostring(args.gain))
        else
            FX.say(player, "BuffMain")
        end
        FX.play("Excellent")
    elseif w == "off" and player then
        FX.say(player, "BuffOff")
    elseif w == "bad" and player then
        if HaloTextHelper and HaloTextHelper.addBadText then pcall(HaloTextHelper.addBadText, player, T("IGUI_GTPC_BadDishHalo")) end
        FX.play("Bad")
    end
end
if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= K.BUFF_NET then return end
        if command == "chef" then
            -- GTP 1.7.0 (#39): someone enjoyed a dish this player cooked
            local p = getPlayer and getPlayer()
            log("chef notice: %s enjoyed your dish (level %s)", tostring(args and args.eater), tostring(args and args.tier))
            if p and HaloTextHelper then
                local fn = HaloTextHelper.addGoodText or HaloTextHelper.addText
                if fn then pcall(fn, p, T("IGUI_GTPP_ChefHalo", tostring(args and args.eater or "?"))) end
            end
            return
        end
        if command ~= "buff" then return end
        K.onBuffNotice(getPlayer and getPlayer(), args)
    end)
end

-- MP: ask the server once what buff this character already has
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function()
        if isClient and isClient() and sendClientCommand and getPlayer and getPlayer() then
            sendClientCommand(getPlayer(), K.BUFF_NET, "get", {})
            log("asked the server for this character's dish buff")
        end
    end)
end

-- GTP 1.1.0: an old half-made dish's ingredients were given back
if HARMONIE_GTP.CookRefund then
    HARMONIE_GTP.CookRefund.onRefunded = function(args)
        local p = getPlayer and getPlayer()
        local n = tonumber(args and args.n) or 0
        if p and n > 0 and HaloTextHelper then
            local fn = HaloTextHelper.addGoodText or HaloTextHelper.addText
            if fn then pcall(fn, p, T("IGUI_GTPP_Refunded", tostring(n))) end
        end
    end
end
