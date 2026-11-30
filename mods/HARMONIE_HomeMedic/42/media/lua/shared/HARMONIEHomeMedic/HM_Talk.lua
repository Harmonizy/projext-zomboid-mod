--[[
    HARMONIE - How to Survive: what the character says about how they feel
    and about risky things they do (HTS 1.3.8).

    Owner 2026-11-29: "the illness lines hardly show -- while sick, getting
    sick, or doing something risky; the symptom lines are not complete; lines
    must sound natural, with swearing, grumbling and real Thai sayings".

      * SYMPTOMS: every sign in HM_Diagnosis.STAGE_SIGNS has its own lines
        (UI_HomeMedic_Talk_Sign_<tag>_<n>, T.SIGN_N[tag] of them). Every
        T.SIGN_EVERY_MS (45 real s) each player with an active illness has a
        T.SIGN_CHANCE chance to say one line about one of their current signs
        (HM_SignEffects.currentSigns) -- it describes the FEELING, never the
        illness's name, so it is a clue for the Diagnosis tab. Server / SP.
      * RISKS: eating something risky (EHR.Disease.CheckFoodRisk -> T.food)
        or drinking unsafe water (EHR.Environmental.OnDrinkWater -> T.water)
        -> one line about it (UI_HomeMedic_Talk_Risk_<kind>_<n>), whether or
        not the illness was caught.
    Every line goes through EHR.Locale.Say (1 line a minute, 10 minutes per
    line) and is skipped with dialogue Off. The line is a translation KEY:
    in MP the server sends the key and the player's game translates it.
]]--

HM_Talk = HM_Talk or {}
local T = HM_Talk

T.SIGN_EVERY_MS = 45 * 1000
T.SIGN_CHANCE = 0.35
T.SIGN_N = {
    abdominal = 4, back_pain = 4, bloody_stool = 4, chest_pain = 4, chills = 4, collapse = 4,
    confusion = 4, cough = 4, craving = 4, dizziness = 4, eye_burn = 4, fatigue = 4, fever = 4,
    hallucination = 4, headache = 4, health_loss = 4, hunger = 4, itch = 4, muscle_pain = 4,
    nausea = 4, overheat = 4, runny_nose = 4, short_breath = 4, skin_pain = 4, sleepless = 4,
    slow = 4, sneeze = 4, spasm = 4, stiffness = 4, stress = 4, thirst = 4, vomit = 4,
    weakness = 4, wound_inflamed = 4,
}
T.RISK_N = { raw_meat = 4, rotten = 4, stale = 4, burned = 3, uncooked = 4, toxin = 4, dirty_hands = 4, dirty_water = 4 }

local function log(fmt, ...) if HMLog then HMLog("Talk", fmt, ...) end end
local function logOnce(key, fmt, ...) if HMLogOnce then HMLogOnce("Talk:" .. key, "Talk", fmt, ...) end end
local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local function nameOf(p) return HMLogName and HMLogName(p) or tostring(call(p, "getUsername") or "?") end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function authoritative() return not (isClient and isClient()) end
local function talkOff()
    return EHR and EHR.Dialogue and EHR.Dialogue.GetFrequencyMultiplier and EHR.Dialogue.GetFrequencyMultiplier() == 0
end

T.tally = T.tally or { sign = 0, risk = 0 }

-- say one line of a pool (key prefix + count); true when it was said
local function sayPool(player, prefix, n)
    if not player or not n or n < 1 or talkOff() then return false end
    if not (EHR and EHR.Locale and EHR.Locale.Say) then return false end
    local key = prefix .. tostring(ZombRand(n) + 1)
    return EHR.Locale.Say(player, key) == true
end

-- ------------------------------------------------------------ risks
T.RISK_ORDER = { "toxin", "raw_meat", "rotten", "dirty_hands", "uncooked", "burned", "stale" }
local function riskKind(foodRisk)
    local id = tostring(foodRisk.diseaseId or "")
    local why = string.lower(tostring(foodRisk.reason or ""))
    if id == "trichinosis" then return "raw_meat" end
    if id == "gastroenteritis" then return "dirty_hands" end
    if why:find("rotten", 1, true) then return "rotten" end
    if why:find("burn", 1, true) then return "burned" end
    if why:find("uncooked", 1, true) then return "uncooked" end
    if id == "food_poisoning" then return "stale" end
    return nil
end
function T.food(player, risks, poison)
    if not player then return end
    local found = {}
    if (tonumber(poison) or 0) > 0 then found.toxin = true end
    for _, r in ipairs(type(risks) == "table" and risks or {}) do
        local k = type(r) == "table" and riskKind(r)
        if k then found[k] = true end
    end
    for _, k in ipairs(T.RISK_ORDER) do
        if found[k] then
            if sayPool(player, "UI_HomeMedic_Talk_Risk_" .. k .. "_", T.RISK_N[k]) then
                T.tally.risk = T.tally.risk + 1
                logOnce("risk:" .. nameOf(player) .. ":" .. k, "%s ate something risky (%s) -- said a line (later ones not logged)", nameOf(player), k)
            end
            return
        end
    end
end
function T.water(player, reason)
    if not player then return end
    if sayPool(player, "UI_HomeMedic_Talk_Risk_dirty_water_", T.RISK_N.dirty_water) then
        T.tally.risk = T.tally.risk + 1
        logOnce("water:" .. nameOf(player), "%s drank unsafe water (%s) -- said a line (later ones not logged)", nameOf(player), tostring(reason))
    end
end

-- ------------------------------------------------------------ symptoms
local function signLine(p)
    if not p or call(p, "isDead") or call(p, "isAsleep") then return end
    local E = HM_SignEffects
    if not (E and E.currentSigns) then return end
    local signs = E.currentSigns(p)
    local list = {}
    for tag, id in pairs(signs or {}) do
        if T.SIGN_N[tag] then list[#list + 1] = tag
        else logOnce("nolines:" .. tostring(tag), "sign '%s' (%s) has no lines", tostring(tag), tostring(id)) end
    end
    if #list == 0 then return end
    table.sort(list)
    if ZombRandFloat and ZombRandFloat(0, 1) > T.SIGN_CHANCE then return end
    local tag = list[ZombRand(#list) + 1]
    if sayPool(p, "UI_HomeMedic_Talk_Sign_" .. tag .. "_", T.SIGN_N[tag]) then
        T.tally.sign = T.tally.sign + 1
    end
end
T.signLine = signLine

local lastRun = 0
function T.tick()
    if not authoritative() then return end
    local now = nowMs()
    if now - lastRun < T.SIGN_EVERY_MS then return end
    lastRun = now
    if talkOff() then return end
    local list = {}
    if isServer and isServer() and getOnlinePlayers then
        local online = getOnlinePlayers()
        for i = 0, (online and online:size() or 0) - 1 do list[#list + 1] = online:get(i) end
    elseif getSpecificPlayer then
        local p = getSpecificPlayer(0)
        if p then list[1] = p end
    end
    for _, p in ipairs(list) do
        local ok, err = pcall(signLine, p)
        if not ok then logOnce("signfail", "symptom line FAILED: %s", tostring(err)) end
    end
end

if Events then
    if Events.OnTick then Events.OnTick.Add(T.tick) end
    if Events.EveryHours then
        Events.EveryHours.Add(function()
            if (T.tally.sign or 0) + (T.tally.risk or 0) > 0 then
                log("last game hour: %d symptom line(s), %d risk line(s) said", T.tally.sign, T.tally.risk)
            end
            T.tally = { sign = 0, risk = 0 }
        end)
    end
end
log("symptom / risk lines ready (%s)", authoritative() and "decided here" or "MP client: the server decides symptoms")

return T
