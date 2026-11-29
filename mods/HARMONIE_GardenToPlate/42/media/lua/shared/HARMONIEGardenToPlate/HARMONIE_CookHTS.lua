--[[
    HARMONIE - From Garden to Plate: dish buffs together with How to Survive
    (HTS = HARMONIE_HomeMedic, its EHR health system). GTP 1.11.2, owner
    2026-11-29: "integrate with our HTS -- use them together, never against
    each other".

    Soft: every hook checks that EHR is there; without HTS nothing here runs
    and the HTS-only buffs (immune, blood, recovery) do nothing (logged).
    Everything runs where EHR is the authority (SP, or the MP server).

      warm / cool   with EHR's body temperature on, the dish moves the body
                    temperature INSIDE EHR's own step -- the same place a
                    warming pack works (EHR.BodyTemp.ApplyWarmingPackEffect,
                    wrapped). It never takes the warming-pack slot, so a real
                    pack can still be used, and while a real pack is on the
                    dish stands aside. Without EHR's temperature: the vanilla
                    stat (HARMONIE_CookBuffs).
      immune        EHR.Disease.TryContract (every rolled infection) is
                    wrapped: the chance x (1 - 0.5 x strength) while on.
                    Infections EHR gives for sure (a full exposure bar) are
                    left as they are.
      blood         + mL a real minute through EHR.Blood.ModifyBloodVolume,
                    only below full; labelled for HTS's blood log.
      recovery /    EHR's own symptom relief on each active illness (all, or
      settled         the stomach ones): severity = the LOWER of a medicine's
                    and ours, the end time the LATER one -- a medicine taken
                    meanwhile still sets its own stronger relief (EHR takes
                    the lower severity) and its own key.
      thirst        the main buff does not hold thirst while EHR says blood is
                    below its "moderate" line (K.htsNeedsThirst): thirst is how
                    the player knows to drink while blood comes back.
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookBuffs"

HARMONIE_GTP = HARMONIE_GTP or {}
local K = HARMONIE_GTP.Cook

local function log(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("CookHTS", fmt, ...) end end
local function logOnce(key, fmt, ...) if HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("CookHTS:" .. key, "CookHTS", fmt, ...) end end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end
local function nowMs()
    local ok, t = pcall(getTimestampMs)
    return ok and tonumber(t) or 0
end
local function gameHours()
    local ok, h = pcall(function() return getGameTime():getWorldAgeHours() end)
    return ok and tonumber(h) or 0
end
local function authority() return not (isClient and isClient()) end

function K.htsHere() return EHR ~= nil and EHR.Disease ~= nil end

-- ------------------------------------------------------------ thirst
function K.htsNeedsThirst(player)
    if not (EHR and EHR.GetPlayerData and EHR.Blood) then return false end
    local ok, data = pcall(EHR.GetPlayerData, player)
    local blood = ok and type(data) == "table" and data.EHR_Blood or nil
    local cur, max = blood and tonumber(blood.currentVolume), blood and tonumber(blood.maxVolume)
    if not cur or not max or max <= 0 then return false end
    local line = 0.70
    if EHR.Blood.GetThresholds then
        local okT, t = pcall(EHR.Blood.GetThresholds)
        if okT and type(t) == "table" and tonumber(t.moderate) then line = tonumber(t.moderate) end
    end
    return cur / max < line
end

-- ------------------------------------------------------------ effects (called by CookBuffs once a real minute)
K.htsEffect = K.htsEffect or {}
local GUT = { food_poisoning = true, gastroenteritis = true, dysentery = true, toxin_poisoning = true, trichinosis = true, corpse_sickness = true }

K.htsEffect.HTS_BLOOD = function(player, e, mins, kind, x, st)
    if not (EHR and EHR.Blood and EHR.Blood.ModifyBloodVolume and EHR.GetPlayerData) then return end
    local data = EHR.GetPlayerData(player)
    local blood = type(data) == "table" and data.EHR_Blood or nil
    local cur, max = blood and tonumber(blood.currentVolume), blood and tonumber(blood.maxVolume)
    if not cur or not max or cur >= max then return end
    local add = math.min(max - cur, (tonumber(e[2]) or 0) * mins * (st or 1))
    if add <= 0 then return end
    if HMHealthLog and HMHealthLog.bloodWhy then pcall(HMHealthLog.bloodWhy, player, "GTP dish buff") end
    EHR.Blood.ModifyBloodVolume(player, add)
    K.htsTally.blood = (K.htsTally.blood or 0) + add
end

K.htsEffect.HTS_RELIEF = function(player, e, mins, kind, x, st)
    if not (EHR and EHR.Disease and EHR.Disease.GetDiseaseData) then return end
    local data = EHR.Disease.GetDiseaseData(player)
    local active = type(data) == "table" and data.active or nil
    if type(active) ~= "table" then return end
    local relief = math.max(0, math.min(0.9, (tonumber(e[2]) or 0) * (st or 1)))
    if relief <= 0 then return end
    local now = gameHours()
    local hold = now + 0.25   -- kept fresh every real minute while the buff is on
    local n = 0
    for id, d in pairs(active) do
        if type(d) == "table" and (e[3] == "all" or (e[3] == "gut" and GUT[id])) then
            local cur = tonumber(d.symptomSeverity) or 1.0
            if not tonumber(d.symptomReliefUntil) or tonumber(d.symptomReliefUntil) <= now then cur = 1.0 end
            d.symptomSeverity = math.min(cur, 1 - relief)
            d.symptomReliefUntil = math.max(tonumber(d.symptomReliefUntil) or 0, hold)
            if not d.symptomReliefMedKey then d.symptomReliefMedKey = "GTP:" .. tostring(kind) end
            n = n + 1
        end
    end
    if n > 0 then K.htsTally.relief = (K.htsTally.relief or 0) + n end
end

K.htsEffect.HTS_IMMUNE = function() end   -- works inside the TryContract wrapper below

-- ------------------------------------------------------------ hooks into EHR
K.htsTally = K.htsTally or {}
local tempLast = {}

function K.htsOwnsTemperature()
    if not (K.htsTempHooked and EHR and EHR.BodyTemp and EHR.BodyTemp.IsEnabled) then return false end
    local ok, on = pcall(EHR.BodyTemp.IsEnabled)
    return ok and on == true
end

local function tempStep(player, temp)
    local w = K.extraActive and K.extraActive(player, "warm")
    local c = K.extraActive and K.extraActive(player, "cool")
    local key = nameOf(player)
    if not w and not c then tempLast[key] = nil; return nil end
    local now = nowMs()
    local last = tempLast[key]
    tempLast[key] = now
    if not last then return nil end
    local mins = math.min(5, math.max(0, (now - last) / 60000))
    if mins <= 0 then return nil end
    local st = K.extraStrength and K.extraStrength() or 1
    local e = w and K.EXTRA.warm[1] or K.EXTRA.cool[1]
    local step, target = (tonumber(e[2]) or 0) * st * mins, tonumber(e[3]) or 37.0
    if step > 0 and temp < target then return math.min(target, temp + step) end
    if step < 0 and temp > target then return math.max(target, temp + step) end
    return nil
end

local function install()
    if not authority() or not EHR then return end
    -- body temperature: inside EHR's own warming step
    if not K.htsTempHooked and EHR.BodyTemp and EHR.BodyTemp.ApplyWarmingPackEffect then
        K.htsTempHooked = true
        local orig = EHR.BodyTemp.ApplyWarmingPackEffect
        EHR.BodyTemp.ApplyWarmingPackEffect = function(player, currentTemp, ...)
            local t, applied, delta, active, target = orig(player, currentTemp, ...)
            if active or applied then return t, applied, delta, active, target end   -- a real warming pack is on: it wins
            local temp = tonumber(currentTemp)
            if not player or not temp then return t, applied, delta, active, target end
            local ok, nt = pcall(tempStep, player, temp)
            if ok and nt then
                K.htsTally.temp = (K.htsTally.temp or 0) + 1
                return nt, true, nt - temp, false, nil
            end
            if not ok then logOnce("tempfail", "dish warm / cool inside EHR's temperature FAILED: %s", tostring(nt)) end
            return t, applied, delta, active, target
        end
        log("warm / cool dish buffs go through How to Survive's body temperature (EHR warming step)")
    end
    -- rolled infections: less likely with the immune buff
    if not K.htsContractHooked and EHR.Disease and EHR.Disease.TryContract then
        K.htsContractHooked = true
        local orig = EHR.Disease.TryContract
        EHR.Disease.TryContract = function(player, diseaseId, baseChance, ...)
            local ok, x = pcall(function() return K.extraActive and K.extraActive(player, "immune") end)
            if ok and x and tonumber(baseChance) then
                local st = K.extraStrength and K.extraStrength() or 1
                local cut = math.max(0, math.min(0.9, (tonumber(K.EXTRA.immune[1][2]) or 0.5) * st))
                K.htsTally.immune = (K.htsTally.immune or 0) + 1
                return orig(player, diseaseId, baseChance * (1 - cut), ...)
            end
            return orig(player, diseaseId, baseChance, ...)
        end
        log("immune dish buff lowers How to Survive's infection rolls")
    end
end
K.htsInstall = install
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(install) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(install) end
    if Events.OnGameStart then Events.OnGameStart.Add(install) end
    -- one line a game hour of what the HTS side did (never per tick)
    if Events.EveryHours then
        Events.EveryHours.Add(function()
            if not authority() then return end
            local t = K.htsTally
            if (t.blood or 0) > 0 or (t.relief or 0) > 0 or (t.temp or 0) > 0 or (t.immune or 0) > 0 then
                log("last game hour: +%.0f mL blood, %d symptom relief refresh(es), %d temperature step(s), %d infection roll(s) lowered",
                    t.blood or 0, t.relief or 0, t.temp or 0, t.immune or 0)
            end
            K.htsTally = {}
        end)
    end
end
