--[[
    HARMONIE - From Garden to Plate: vitamin rest-day buffs (GTP 1.12.0).

    Owner 2026-11-29: "a vitamin day paid with a pause day gives a buff that
    is the OPPOSITE of that vitamin's deficiency, for 1 game day, checked
    every 24 game hours; each vitamin its own buff; all in one moodle".
    Values: the owner picked "half" of the first proposal; K = wounds heal
    faster (never raises health -- owner's HP rule). Never while that vitamin
    is afflicted (owner's choice). No endurance (owner: leave it alone).

      A  sharp eyes    hits on zombies +5 percent (+10 at night)  -- the
                       opposite of night blindness, done by the same hit
                       code (HARMONIE_VitaminANightBlind.lua, NB.modFor)
      B  steady mind   stress -2.5 (of 100) a game hour
      C  quick clot    every bleeding wound's bleeding time -12 percent a game hour
      D  loose muscles stiffness -5 (of 100) on every body part a game hour
      E  good mood     unhappiness -2.5 (of 100) a game hour
      K  fast healing  scratch / cut / deep wound heal time -25 percent a game hour

    The buff clock: VitData.ApplyDailyTick sets store[vit].restUntil = now +
    24 game hours when the day was paid with a pause day and the vitamin is
    not afflicted (VitData.RestLeft / RestOn). B..K below run with the other
    vitamin stat effects (VitaminChecker STAT_EFFECTS): single player here,
    MP on the server from the vitamins the client syncs (restUntil included
    in VitData.plainCopy). Applied in steps of at least 10 game minutes, the
    time passed since the last step (at most 2 game hours at once).
]]--

require "HARMONIEGardenToPlate/HARMONIE_VitaminConfig"
require "HARMONIEGardenToPlate/HARMONIE_VitaminData"
require "HARMONIEGardenToPlate/HARMONIE_VitaminEffects"

HARMONIE_GTP = HARMONIE_GTP or {}
local VR = HARMONIE_GTP.VitRest or {}
HARMONIE_GTP.VitRest = VR
local VitEffects = HARMONIE_GTP.VitEffects

VR.ORDER = { "A", "B", "C", "D", "E", "K" }
VR.HIT_DAY, VR.HIT_NIGHT = 0.05, 0.10   -- A: extra share of a hit's damage
VR.STRESS = 2.5        -- B, of 100 a game hour (stress is 0-1 in B42)
VR.BLEED = 0.12        -- C, share of the bleeding time a game hour
VR.STIFF = 5           -- D, of 100 a game hour, every body part
VR.UNHAPPY = 2.5       -- E, of 100 a game hour
VR.HEAL = 0.25         -- K, share of the heal times a game hour
VR.STEP_H = 1 / 6
VR.MAX_STEP_H = 2

local function log(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("VitRest", fmt, ...) end end
local function logOnce(key, fmt, ...) if HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("VitRest:" .. key, "VitRest", fmt, ...) end end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end

function VR.on(character, vit)
    if not HARMONIE_GTP.Config or not HARMONIE_GTP.Config.effectsEnabled then return false end
    local ok, on = pcall(HARMONIE_GTP.VitData.RestOn, character, vit)
    return ok and on == true
end

-- A: the extra share of a hit (0 when off)
function VR.hitBonus(character)
    if not VR.on(character, "A") then return 0 end
    local NB = HARMONIE_GTP.NightBlind
    local night = NB and NB.isNight and NB.isNight()
    return night and VR.HIT_NIGHT or VR.HIT_DAY
end

local function lowerStat(stats, name, by, scale)
    local stat = CharacterStat and CharacterStat[name]
    if not stat then logOnce("nostat:" .. name, "CharacterStat.%s missing -- that rest buff is skipped", name); return 0 end
    local v = tonumber(stats:get(stat)) or 0
    local nv = math.max(0, v - by * scale)
    if nv < v then stats:set(stat, nv) end
    return v - nv
end

-- each wound time on every body part x keep (only the ones that exist)
local function shrinkTimes(character, getters, keep)
    local bd = character:getBodyDamage()
    local parts = bd and bd:getBodyParts()
    local n = 0
    for i = 0, (parts and parts:size() or 0) - 1 do
        local bp = parts:get(i)
        for _, g in ipairs(getters) do
            local get, set = bp and bp[g[1]], bp and bp[g[2]]
            if get and set then
                local t = tonumber(get(bp)) or 0
                if t > 0 then set(bp, t * keep); n = n + 1 end
            else
                logOnce("nomethod:" .. g[1], "BodyPart:%s / %s missing -- that part of a rest buff is skipped", g[1], g[2])
            end
        end
    end
    return n
end

VR.tally = VR.tally or {}
local last = {}
function VitEffects.MaintainRestBuffs(character)
    if not HARMONIE_GTP.Config.effectsEnabled then return end
    local key = nameOf(character)
    local any = false
    for _, vit in ipairs(VR.ORDER) do
        if vit ~= "A" and VR.on(character, vit) then any = true; break end
    end
    local now = HARMONIE_GTP.VitData.nowHours()
    if not any then last[key] = nil; return end
    if not last[key] then last[key] = now; return end
    local dt = now - last[key]
    if dt < VR.STEP_H then return end
    last[key] = now
    dt = math.min(dt, VR.MAX_STEP_H)
    local stats = character:getStats()
    local t = VR.tally[key] or {}
    VR.tally[key] = t
    if VR.on(character, "B") then t.B = (t.B or 0) + lowerStat(stats, "STRESS", VR.STRESS * dt, 0.01) end
    if VR.on(character, "E") then t.E = (t.E or 0) + lowerStat(stats, "UNHAPPINESS", VR.UNHAPPY * dt, 1) end
    if VR.on(character, "D") then
        local bd = character:getBodyDamage()
        local parts = bd and bd:getBodyParts()
        for i = 0, (parts and parts:size() or 0) - 1 do
            local bp = parts:get(i)
            local s = bp and bp.getStiffness and tonumber(bp:getStiffness()) or 0
            if s > 0 then bp:setStiffness(math.max(0, s - VR.STIFF * dt)); t.D = (t.D or 0) + 1 end
        end
    end
    if VR.on(character, "C") then
        t.C = (t.C or 0) + shrinkTimes(character, { { "getBleedingTime", "setBleedingTime" } }, (1 - VR.BLEED) ^ dt)
    end
    if VR.on(character, "K") then
        t.K = (t.K or 0) + shrinkTimes(character, { { "getScratchTime", "setScratchTime" }, { "getCutTime", "setCutTime" },
            { "getDeepWoundTime", "setDeepWoundTime" } }, (1 - VR.HEAL) ^ dt)
    end
end

-- one line a game hour per player with what the rest buffs did
if Events and Events.EveryHours then
    Events.EveryHours.Add(function()
        for name, t in pairs(VR.tally) do
            local parts = {}
            if (t.B or 0) > 0 then parts[#parts + 1] = string.format("B stress -%.3f", t.B) end
            if (t.E or 0) > 0 then parts[#parts + 1] = string.format("E unhappiness -%.1f", t.E) end
            if (t.D or 0) > 0 then parts[#parts + 1] = string.format("D %d stiff part step(s)", t.D) end
            if (t.C or 0) > 0 then parts[#parts + 1] = string.format("C %d bleeding step(s)", t.C) end
            if (t.K or 0) > 0 then parts[#parts + 1] = string.format("K %d wound heal step(s)", t.K) end
            if #parts > 0 then log("%s, last game hour: %s", name, table.concat(parts, ", ")) end
        end
        VR.tally = {}
    end)
end
