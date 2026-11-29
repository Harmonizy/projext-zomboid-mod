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
-- low+) and EXTRA (a recipe's kind) -- each with its own real clock.
-- What this client knows (MP: the server's notices; clocks on this machine):
-- { tier, mainUntil, kind, rec, xTier, extraUntil }
K.myBuff = nil
local function nowT()
    local okT, t = pcall(getTimestampMs)
    return okT and tonumber(t) or 0
end
-- the buffs now: { tier, mainLeft, kind, rec, xTier, extraLeft } (real
-- minutes left; 0 = that one is off), or nil when neither is on
function K.myBuffNow(player)
    if not (isClient and isClient()) then
        local b = player and K.activeBuff and K.activeBuff(player)
        if not b then return nil end
        local out = { tier = tonumber(b.tier) or 1, mainLeft = K.mainOn(b) and K.mainLeftMin(b) or 0, extraLeft = 0 }
        if K.extraOn(b) then out.kind, out.rec, out.xTier, out.extraLeft = b.x.kind, b.x.rec, tonumber(b.x.tier) or 1, K.extraLeftMin(b) end
        return out
    end
    local b = K.myBuff
    if not b then return nil end
    local now = nowT()
    local mLeft = math.max(0, ((tonumber(b.mainUntil) or 0) - now) / 60000)
    local xLeft = math.max(0, ((tonumber(b.extraUntil) or 0) - now) / 60000)
    if mLeft <= 0 and xLeft <= 0 then return nil end
    return { tier = b.tier or 1, mainLeft = mLeft, kind = xLeft > 0 and b.kind or nil, rec = b.rec, xTier = b.xTier, extraLeft = xLeft }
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
        K.myBuff = { tier = tonumber(args.tier) or 1, mainUntil = now + (tonumber(args.mainLeft) or 0) * 60000,
            kind = args.kind, rec = args.rec, xTier = tonumber(args.xTier), extraUntil = args.kind and (now + (tonumber(args.extraLeft) or 0) * 60000) or 0 }
    elseif w == "off" or w == "none" then
        K.myBuff = nil
    elseif w == "mainOff" and K.myBuff then
        K.myBuff.mainUntil = 0
    elseif w == "extraOff" and K.myBuff then
        K.myBuff.extraUntil, K.myBuff.kind = 0, nil
    end
    log("buff notice: %s (main %.1f min, extra %s %.1f min)", tostring(w), tonumber(args.mainLeft) or 0, tostring(args.kind), tonumber(args.extraLeft) or 0)
    if w == "on" and player then
        local fn = HaloTextHelper and (HaloTextHelper.addGoodText or HaloTextHelper.addText)
        local tierName = K.tierName and K.tierName(args.tier) or tostring(args.tier)
        if fn then pcall(fn, player, T("IGUI_GTPP_HaloMain", tierName, K.minutesText(args.mainLeft))) end
        if args.kind then
            if fn then pcall(fn, player, T("IGUI_GTPP_HaloExtra", T("IGUI_GTPC_Buff_" .. tostring(args.kind)), K.minutesText(args.extraLeft))) end
            FX.say(player, "Buff_" .. tostring(args.kind))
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
