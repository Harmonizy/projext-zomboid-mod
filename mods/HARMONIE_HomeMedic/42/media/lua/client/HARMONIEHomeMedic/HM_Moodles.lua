--[[
    HARMONIE - How to Survive : our moodles (client only)

    Owner 2026-11-27: "when blood volume is low show a moodle, and say what
    each stage does -- like GTP's moodles", then "any other moodle we should
    have? do them all".

    Built on MoodleFramework like GTP's vitamin moodles, but SOFT: HTS does
    not require MoodleFramework, so without it this file does nothing.
    Read only: shows state, never changes it. Every 2 s per local player.

    HM_BloodLoss  EHR blood volume (sandbox thresholds):
        1 healthy > b >= mild, 2 >= moderate, 3 >= 20 %, 4 below
    HM_Saline     saline share of the blood (EHR hemodilution):
        1 >= 20 %, 2 >= 30 %, 3 >= 40 % (EHR warning effects),
        4 >= 60 % (EHR "death" effects)
    HM_Decline    "body declining": an illness lowering HP now (M.DECLINE),
        each row = name (only when diagnosed) + stage + "lowers HP until n"
        + the ceiling it holds now; level by the lowest n (1 >= 75,
        2 >= 50, 3 above the sandbox floor, 4 down to the floor)
    HM_Stump      an amputation stump not healed yet (TOC, own data):
        1 healing, 2 dirt >= 30 %, 3 dirt >= 60 %,
        4 a prosthesis worn on it (it can bleed)
    HM_FungalImmune (HTS 1.3.4, GOOD side, one level): no new cadaveric
        aspergillosis bout for 72 game h after one ended
        (EHR_CorpseSickness.hmFungalImmuneUntil, synced with EHR's medical
        state every ~10 s) -- hours left in game and in real time
    Title + description per level (UI_HomeMedic_Moodle_*): the reading now,
    what this level does, what the next one adds, how to fix it.
    The texts follow the real code (EHR_Blood, HARMONIE_BloodImpact,
    HARMONIE_BloodVision, TOC) and the sandbox; change them with it.
    Icons media/ui/<name>.png + Moodles/128 (tools/gen_moodle_icons.py).
    EHR's own disease / exposure moodles stay off (owner 2026-10-02).
]]--

pcall(function() require "MF_ISMoodle" end)
require "HARMONIEHomeMedic/HARMONIE_BloodImpact"

HM_Moodles = HM_Moodles or {}
local M = HM_Moodles

M.INTERVAL_MS = 2000
M.LETHAL_BLOOD = 0.20

local BAD = 2
local NEUTRAL = 0.5
local NO_GOOD = 2.0
-- one value inside each bad band (thresholds 0.05 / 0.15 / 0.25 / 0.35)
local LEVEL_VALUE = { [1] = 0.30, [2] = 0.20, [3] = 0.10, [4] = 0.02 }

local function log(fmt, ...) print(string.format("[HARMONIE_HM][Moodles] " .. fmt, ...)) end

local function mfReady()
    return type(MF) == "table" and type(MF.createMoodle) == "function" and type(MF.getMoodle) == "function"
end

local function pct(f) return math.floor((tonumber(f) or 0) * 100 + 0.5) end

local function T(key, ...)
    local full = "UI_HomeMedic_Moodle_" .. key
    local ok, s = pcall(getText, full, ...)
    if ok and s and s ~= full then return s end
    return full
end

local function lethalOn()
    return EHR and EHR.Lethal and EHR.Lethal.allowed and EHR.Lethal.allowed() == true
end

local function bloodData(player)
    local data = EHR and EHR.GetPlayerData and EHR.GetPlayerData(player)
    return data and data.EHR_Blood
end

-- ------------------------------------------------------------ blood loss
local function thresholds()
    local t = EHR and EHR.Blood and EHR.Blood.GetThresholds and EHR.Blood.GetThresholds() or {}
    return tonumber(t.healthy) or 0.85, tonumber(t.mild) or 0.80, tonumber(t.moderate) or 0.70
end

local function bloodLevel(f)
    if not f then return 0 end
    local healthy, mild, moderate = thresholds()
    if f >= healthy then return 0 end
    if f >= mild then return 1 end
    if f >= moderate then return 2 end
    if f >= M.LETHAL_BLOOD then return 3 end
    return 4
end

local function regenLine()
    local B = EHR and EHR.Blood
    if not B or (B.IsRegenEnabled and not B.IsRegenEnabled()) then return T("Blood_RegenOff") end
    local delay = B.GetRegenDelayHours and tonumber(B.GetRegenDelayHours()) or 2
    local rate = B.GetRegenRatePerHour and tonumber(B.GetRegenRatePerHour()) or 50
    local minP = B.GetRegenMinimumPercent and tonumber(B.GetRegenMinimumPercent()) or 30
    return T("Blood_Regen", tostring(delay), tostring(math.floor(rate)), tostring(math.floor(minP)))
end

function M.blood(player)
    local f = HARMONIE_HomeMedic_BloodImpact and HARMONIE_HomeMedic_BloodImpact.bloodFraction(player)
    local level = bloodLevel(f)
    if level == 0 then return 0 end
    local healthy, mild, moderate = thresholds()
    local L = { T("Blood_Now", tostring(pct(f)), tostring(pct(healthy))), "", T("Effects") }
    if level == 1 then
        L[#L + 1] = T("Blood_L1")
        L[#L + 1] = T("Next", tostring(pct(mild))) .. " " .. T("Blood_N1")
    elseif level == 2 then
        L[#L + 1] = T("Blood_L2")
        L[#L + 1] = T("Next", tostring(pct(moderate))) .. " " .. T("Blood_N2")
    elseif level == 3 then
        local blackout = EHR and EHR.Blood and EHR.Blood.IsBlackoutEnabled and EHR.Blood.IsBlackoutEnabled() ~= false
        L[#L + 1] = T("Blood_L3")
        L[#L + 1] = blackout and T("Blood_L3Blackout") or T("Blood_L3NoBlackout")
        L[#L + 1] = T("Next", tostring(pct(M.LETHAL_BLOOD))) .. " " .. (lethalOn() and T("Blood_N3Lethal") or T("Blood_N3Safe"))
    else
        L[#L + 1] = lethalOn() and T("Blood_L4Lethal") or T("Blood_L4Safe")
    end
    L[#L + 1] = ""
    L[#L + 1] = T("Blood_Fix")
    L[#L + 1] = regenLine()
    return level, T("Blood_Title" .. level), table.concat(L, "\n"), pct(f)
end

-- ------------------------------------------------------------ saline
local function salineRatio(player)
    local b = bloodData(player)
    if not b then return 0 end
    local cur, sal = tonumber(b.currentVolume) or 0, tonumber(b.transfusedSaline) or 0
    if cur <= 0 or sal <= 0 then return 0 end
    return sal / cur
end

function M.saline(player)
    local r = salineRatio(player)
    local warn = EHR and EHR.Blood and tonumber(EHR.Blood.HEMODILUTION_WARNING) or 0.40
    local death = EHR and EHR.Blood and tonumber(EHR.Blood.HEMODILUTION_THRESHOLD) or 0.60
    local level = 0
    if r >= death then level = 4 elseif r >= warn then level = 3 elseif r >= 0.30 then level = 2 elseif r >= 0.20 then level = 1 end
    if level == 0 then return 0 end
    local L = { T("Saline_Now", tostring(pct(r)), tostring(pct(warn)), tostring(pct(death))), "", T("Effects") }
    if level <= 2 then
        L[#L + 1] = T("Saline_L12")
        L[#L + 1] = T("NextUp", tostring(pct(warn))) .. " " .. T("Saline_N2")
    elseif level == 3 then
        L[#L + 1] = T("Saline_L3")
        L[#L + 1] = T("NextUp", tostring(pct(death))) .. " " .. (lethalOn() and T("Saline_N3Lethal") or T("Saline_N3Safe"))
    else
        L[#L + 1] = lethalOn() and T("Saline_L4Lethal") or T("Saline_L4Safe")
    end
    L[#L + 1] = ""
    L[#L + 1] = T("Saline_Fix")
    return level, T("Saline_Title" .. level), table.concat(L, "\n"), pct(r)
end

-- ------------------------------------------------------------ stump
local function tocMods()
    local okS, SD = pcall(require, "TOC/StaticData")
    local okD, DC = pcall(require, "TOC/Controllers/DataController")
    if okS and okD and type(SD) == "table" and type(DC) == "table" then return SD, DC end
    return nil
end

local function limbName(limb)
    local k = "ContextMenu_Limb_" .. tostring(limb)
    local ok, s = pcall(getText, k)
    return (ok and s and s ~= k) and s or tostring(limb)
end

function M.stump(player)
    local SD, DC = tocMods()
    if not SD or not DC.GetInstance then return 0 end
    local dc = DC.GetInstance(player:getUsername())
    if not dc or not dc.tocData or not dc.tocData.limbs or (dc.getIsDataReady and not dc:getIsDataReady()) then return 0 end
    local level, rows, key = 0, {}, ""
    for _, limb in ipairs(SD.LIMBS_STR or {}) do
        local ld = dc.tocData.limbs[limb]
        if ld and ld.isCut and ld.isVisible and not ld.isCicatrized then
            local total = tonumber(SD.LIMBS_CICATRIZATION_TIME_IND_NUM and SD.LIMBS_CICATRIZATION_TIME_IND_NUM[limb]) or 120
            local healed = math.max(0, math.min(1, 1 - (tonumber(ld.cicatrizationTime) or total) / total))
            local dirt = math.max(0, math.min(1, tonumber(ld.woundDirtyness) or 0))
            local prost = false
            pcall(function() prost = dc:getIsProstEquipped(limb) == true end)
            local lv = 1
            if prost then lv = 4 elseif dirt >= 0.6 then lv = 3 elseif dirt >= 0.3 then lv = 2 end
            if lv > level then level = lv end
            rows[#rows + 1] = T(prost and "Stump_RowProst" or "Stump_Row", limbName(limb), tostring(pct(healed)), tostring(pct(dirt)))
            key = key .. limb .. pct(healed) .. ":" .. pct(dirt) .. (prost and "p" or "") .. ";"
        end
    end
    if level == 0 then return 0 end
    local L = { T("Stump_Head") }
    for i = 1, #rows do L[#L + 1] = rows[i] end
    L[#L + 1] = ""
    L[#L + 1] = T("Effects")
    L[#L + 1] = T("Stump_L" .. level)
    if level < 3 then L[#L + 1] = T("Stump_Next") end
    L[#L + 1] = ""
    L[#L + 1] = T("Stump_Fix")
    return level, T("Stump_Title" .. level), table.concat(L, "\n"), key
end

-- ------------------------------------------------------------ decline
-- Owner 2026-11-27: "an illness that lowers HP shows a moodle 'body
-- declining' and says it lowers HP until n". Per illness and stage: the
-- lowest HP it pushes to (its own floor, never under the sandbox floor of
-- EHR.Lethal) and the health ceiling it keeps now (HP cannot heal above it
-- until that stage ends). Values from EHR_Disease / Sepsis / Environmental.
-- An illness the Diagnosis tab has not diagnosed shows no name.
local function lethalFloor()
    local ok, f = pcall(function() return EHR.Lethal.floor() end)
    return (ok and tonumber(f)) or 0
end

-- id -> function(stage, disease) -> its own floor (nil = it does not lower HP now)
M.DECLINE = {
    trichinosis = function(st) return st == 3 and 0 or nil end,
    toxin_poisoning = function(st, d) return (st == 3 and d.toxinType == "mushroom") and 0 or nil end,
    cadaveric_aspergillosis = function(st) return st == 3 and 0 or nil end,
    tetanus = function(st) if st == 2 then return 30 elseif st == 3 then return 0 end return nil end,
    ahtr = function(st) if st == 2 then return 50 elseif st == 3 then return 0 end return nil end,
    concussion = function(st) if st == 1 then return 90 elseif st == 2 then return 75 elseif st == 3 then return 50 end return nil end,
    hyperkeratotic_scabies = function(st) if st == 2 then return 60 elseif st == 3 then return 30 end return nil end,
    pneumonia = function(st) return st == 3 and 30 or nil end,
}
M.DECLINE_CAP = {
    trichinosis = { "trichinosisHealthCap" }, toxin_poisoning = { "toxinHealthCap" },
    cadaveric_aspergillosis = { "aspergillosisHealthCap" }, tetanus = { "tetanusHealthCap", "tetanusSevereHealthCap" },
    ahtr = { "ahtrHealthCap", "ahtrSevereHealthCap" }, concussion = { "concussionHealthCap" },
    hyperkeratotic_scabies = { "scabiesHealthCap" }, pneumonia = { "pneumoniaHealthCap" },
}
M.SEPSIS_FLOOR = { [1] = 85, [2] = 65, [3] = 30, [4] = 0 }

local function diseaseName(player, id)
    local known = true
    if HM_Diagnosis and HM_Diagnosis.isDiagnosed then
        local ok, d = pcall(HM_Diagnosis.isDiagnosed, player, id)
        known = not ok or d == true
    end
    if not known then return T("Decline_Unknown") end
    local key = "UI_EHR_Disease_" .. tostring(id)
    local ok, n = pcall(getText, key)
    return (ok and n and n ~= key) and n or tostring(id)
end

function M.declineList(player)
    local out = {}
    local L = lethalFloor()
    local dd
    pcall(function() dd = EHR.Disease.GetDiseaseData(player) end)
    local act = type(dd) == "table" and dd.active or nil
    if type(act) == "table" then
        for id, d in pairs(act) do
            local rule = M.DECLINE[id]
            if rule and type(d) == "table" then
                local st = tonumber(d.stage) or 1
                local okR, f = pcall(rule, st, d)
                if okR and f then
                    local cap
                    for _, k in ipairs(M.DECLINE_CAP[id] or {}) do
                        local v = tonumber(d[k])
                        if v and (not cap or v < cap) then cap = v end
                    end
                    out[#out + 1] = { id = id, stage = st, floor = math.max(f, L), cap = cap and math.max(cap, L) or nil }
                end
            end
        end
    end
    pcall(function()
        local sd = EHR.Sepsis.GetData(player)
        if sd and sd.active and tonumber(sd.stage) and sd.stage > 0 then
            local st = math.floor(tonumber(sd.stage))
            local cap = tonumber(sd.healthCap)
            out[#out + 1] = { id = "sepsis", stage = st, floor = math.max(M.SEPSIS_FLOOR[st] or 0, L), cap = cap and math.max(cap, L) or nil }
        end
    end)
    -- HTS 1.2.14 (owner): too much saline and a medication overdose lower HP
    -- too, without being an illness
    pcall(function()
        local data = EHR.GetPlayerData(player)
        local b = data and data.EHR_Blood
        local cur, sal = tonumber(b and b.currentVolume) or 0, tonumber(b and b.transfusedSaline) or 0
        local death = tonumber(EHR.Blood.HEMODILUTION_THRESHOLD) or 0.60
        if cur > 0 and sal / cur >= death then
            out[#out + 1] = { kind = "saline", pct = math.floor(sal / cur * 100 + 0.5), floor = L }
        end
    end)
    pcall(function()
        local active = false
        for _, e in ipairs(EHR.Medication.GetActiveSideEffects(player) or {}) do
            if e.effectId == "medication_overdose" then active = true end
        end
        if not active then return end
        local mt = EHR.Medication.GetMedicationData(player)
        local od = mt and mt.activeSideEffects and mt.activeSideEffects.medication_overdose
        local cap = tonumber(od and od.healthCap)
        if not cap then
            local i = tonumber(od and od.intensity) or 1
            cap = math.max(45, 70 - 7 * i)
        end
        out[#out + 1] = { kind = "overdose", med = od and od.medicationName, floor = math.max(cap, L), cap = math.max(cap, L) }
    end)
    table.sort(out, function(a, b) return a.floor < b.floor end)
    return out, L
end

function M.decline(player)
    local list, L = M.declineList(player)
    if #list == 0 then return 0 end
    local low = list[1].floor
    local level = 1
    if low <= L then level = 4 elseif low < 50 then level = 3 elseif low < 75 then level = 2 end
    local hp = 0
    pcall(function() hp = player:getBodyDamage():getOverallBodyHealth() end)
    local lines = { T("Decline_Now", tostring(math.floor(hp + 0.5))), "" }
    local sig = ""
    for _, e in ipairs(list) do
        local n = tostring(math.floor(e.floor + 0.5))
        if e.kind == "saline" then
            lines[#lines + 1] = T("Decline_Saline", tostring(e.pct), n)
            sig = sig .. "sal" .. e.pct .. ";"
        elseif e.kind == "overdose" then
            lines[#lines + 1] = T("Decline_Overdose", tostring(e.med or "?"), n)
            sig = sig .. "od" .. n .. ";"
        else
            lines[#lines + 1] = T("Decline_Row", diseaseName(player, e.id), tostring(e.stage), n)
            if e.cap and e.cap < 99.5 then
                lines[#lines + 1] = T("Decline_Cap", tostring(math.floor(e.cap + 0.5)))
            end
            sig = sig .. e.id .. e.stage .. ":" .. math.floor(e.floor) .. ":" .. math.floor(e.cap or 100) .. ";"
        end
    end
    lines[#lines + 1] = ""
    if L > 0 then lines[#lines + 1] = T("Decline_Floor", tostring(math.floor(L + 0.5))) end
    local anyIllness = false
    for _, e in ipairs(list) do if not e.kind then anyIllness = true end end
    if anyIllness then lines[#lines + 1] = T("Decline_Fix") end
    for _, e in ipairs(list) do
        if e.kind == "saline" then lines[#lines + 1] = T("Decline_FixSaline") end
        if e.kind == "overdose" then lines[#lines + 1] = T("Decline_FixOverdose") end
    end
    return level, T("Decline_Title" .. level), table.concat(lines, "\n"), sig .. math.floor(hp)
end

-- ------------------------------------------------------------ aspergillosis immunity
-- real minutes per game hour (DayLength): getMinutesPerDay / 24
local function realMinutesPerGameHour()
    local ok, v = pcall(function() return getGameTime():getMinutesPerDay() end)
    v = ok and tonumber(v) or nil
    return (v and v > 0) and (v / 24) or 2.5
end
function M.fungalImmune(player)
    local md = player:getModData()
    local data = md and md.EHR_CorpseSickness
    local untilH = type(data) == "table" and tonumber(data.hmFungalImmuneUntil) or nil
    if not untilH then return 0 end
    local now = getGameTime():getWorldAgeHours()
    local left = untilH - now
    if left <= 0 then return 0 end
    local realMin = math.floor(left * realMinutesPerGameHour() + 0.5)
    local L = { T("Fungal_Now", tostring(math.floor(left + 0.5)), tostring(realMin)), "", T("Fungal_What"), T("Fungal_After") }
    return 1, T("Fungal_Title"), table.concat(L, "\n"), math.floor(left)
end

-- ------------------------------------------------------------ post-operative recovery (Surgery 2.0 phase 7)
-- md.HARMONIE_PostOp (HM_SurgeryRecovery, synced): stage 1 POST-OP is the
-- worst level (4), REHABILITATION the mildest (1)
function M.postOp(player)
    local rec = player:getModData().HARMONIE_PostOp
    local Rv = HM_SurgeryRecovery
    if type(rec) ~= "table" or not (Rv and Rv.stageOf) then return 0 end
    local h = getGameTime():getWorldAgeHours()
    local st = Rv.stageOf(rec, h)
    if not st then return 0 end
    local level = 5 - st
    local left = math.max(0, (tonumber(rec.untilH) or h) - h)
    local realMin = math.floor(left * realMinutesPerGameHour() + 0.5)
    local L = { T("PostOp_Now", tostring(math.floor(left + 0.5)), tostring(realMin)), "", T("PostOp_What" .. st) }
    if st <= 2 and ((tonumber(rec.tension) or 0) + (tonumber(rec.gap) or 0)) >= 0.4 and not rec.dehisced then L[#L + 1] = T("PostOp_Tension") end
    if rec.dehisced then L[#L + 1] = T("PostOp_Dehisced") end
    if rec.retained then L[#L + 1] = T("PostOp_Retained") end
    if rec.drain and st <= 2 then L[#L + 1] = T("PostOp_Drain") end
    if (tonumber(rec.neuro) or 0) >= 0.5 then L[#L + 1] = T("PostOp_Neuro") end
    L[#L + 1] = ""
    L[#L + 1] = T("PostOp_Fix")
    return level, T("PostOp_Title" .. st), table.concat(L, "\n"), st .. ":" .. math.floor(left) .. tostring(rec.dehisced) .. tostring(rec.infected)
end

-- ------------------------------------------------------------ tissue (HTS 1.3.19, GOOD side)
-- a carried tissue covers coughs and sneezes for a while (HM_Tissue)
function M.tissue(player)
    if not HM_Tissue or not HM_Tissue.leftMs then return 0 end
    local left = HM_Tissue.leftMs(player:getPlayerNum())
    if left <= 0 then return 0 end
    local mins = math.ceil(left / 60000)
    return 1, T("Tissue_Title"), table.concat({ T("Tissue_Now", tostring(mins)), "", T("Tissue_What") }, "\n"), mins
end

-- ------------------------------------------------------------ illness effects (HTS 1.3.19)
-- Owner 2026-12-17: "stat drops and bad effects from illnesses show no
-- moodle -- every HTS illness: whatever lowers, limits or causes anything".
-- One moodle: each active illness (its name once diagnosed, else
-- "unknown illness") + stage, the numbers of that stage's effects from EHR's
-- own definition (EHR.Disease.Diseases[id].effects[stage]) and every sign it
-- shows now (HM_SignEffects.currentSigns, the same list as tab 3).
-- Level by the worst stage (1..3; recovery stage 4 = 1).
M.FX_ORDER = { "healthDrainPerHour", "healthCap", "healthDamageCap", "enduranceCap", "staminaPenalty", "canSprint",
    "movementPenalty", "meleePenalty", "fatigueDrain", "fatigueCap", "hungerDrain", "hungerCap", "thirstDrain", "thirstCap",
    "painLevel", "chestPain", "abdominalPain", "jawStiffness", "feverLevel", "feverTemp", "bloodLoss", "bloodLossFloor",
    "breathingDifficulty", "coughIntervalHours", "coughingChance", "severeCough", "coughBlood", "sneezeIntervalHours",
    "coldStrength", "vomitChance", "dizzinessChance", "confusionChance", "collapseChance", "blackoutChance", "spasmChance" }
local function fxLine(key, v)
    if v == nil or v == false or v == 0 then
        if key == "canSprint" and v == false then return T("Fx_canSprint") end
        return nil
    end
    if key == "canSprint" then return nil end
    local n = tonumber(v)
    if key == "staminaPenalty" or key == "movementPenalty" or key == "meleePenalty" then return T("Fx_" .. key, tostring(math.floor((n or 0) * 100 + 0.5))) end
    if key == "enduranceCap" or key == "fatigueCap" or key == "hungerCap" or key == "thirstCap" then return T("Fx_" .. key, tostring(math.floor((n or 0) * 100 + 0.5))) end
    if key == "healthDrainPerHour" or key == "healthCap" or key == "healthDamageCap" or key == "painLevel" or key == "chestPain"
        or key == "abdominalPain" or key == "jawStiffness" or key == "bloodLoss" or key == "bloodLossFloor" then
        return T("Fx_" .. key, tostring(math.floor((n or 0) * 10 + 0.5) / 10))
    end
    if key == "coughIntervalHours" or key == "sneezeIntervalHours" then return T("Fx_" .. key, tostring(n or "?")) end
    if key == "feverTemp" then return T("Fx_feverTemp", tostring(n or "?")) end
    return T("Fx_" .. key)
end

function M.illnessFx(player)
    local md = player:getModData()
    local act = md and md.EHR_Disease and md.EHR_Disease.active
    local rows, worst, sig = {}, 0, ""
    local signs = {}
    if HM_SignEffects and HM_SignEffects.currentSigns then
        local okS, s = pcall(HM_SignEffects.currentSigns, player)
        if okS and type(s) == "table" then signs = s end
    end
    local function add(id, stage, effects)
        local lvl = (stage >= 4) and 1 or math.max(1, math.min(3, stage))
        if lvl > worst then worst = lvl end
        rows[#rows + 1] = T("Fx_Row", diseaseName(player, id), tostring(stage))
        local any = false
        if type(effects) == "table" then
            for _, k in ipairs(M.FX_ORDER) do
                local line = fxLine(k, effects[k])
                if line then rows[#rows + 1] = "  - " .. line; any = true end
            end
        end
        local list = {}
        for tag, from in pairs(signs) do
            if from == id then
                local key = "UI_HomeMedic_Diag_Tag_" .. tostring(tag)
                local okT, txt = pcall(getText, key)
                list[#list + 1] = (okT and txt and txt ~= key) and txt or tostring(tag)
            end
        end
        table.sort(list)
        if #list > 0 then rows[#rows + 1] = "  - " .. T("Fx_Signs", table.concat(list, ", ")); any = true end
        if not any then rows[#rows + 1] = "  - " .. T("Fx_None") end
        sig = sig .. tostring(id) .. stage .. ";"
    end
    if type(act) == "table" then
        local ids = {}
        for id in pairs(act) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local d = act[id]
            local stage = type(d) == "table" and tonumber(d.stage) or 1
            local def = EHR and EHR.Disease and EHR.Disease.Diseases and EHR.Disease.Diseases[id]
            local fx = def and type(def.effects) == "table" and def.effects[stage] or nil
            add(id, stage or 1, fx)
        end
    end
    local sep = md and md.EHR_Sepsis
    if type(sep) == "table" and (tonumber(sep.stage) or 0) > 0 then add("sepsis", tonumber(sep.stage), nil) end
    if #rows == 0 then return 0 end
    rows[#rows + 1] = ""
    rows[#rows + 1] = T("Fx_Fix")
    return worst, T("Fx_Title" .. worst), table.concat(rows, "\n"), sig
end

-- ------------------------------------------------------------ framework
M.DEFS = {
    { name = "HM_BloodLoss", fn = M.blood },
    { name = "HM_Saline", fn = M.saline },
    { name = "HM_Stump", fn = M.stump },
    { name = "HM_Decline", fn = M.decline },
    { name = "HM_FungalImmune", fn = M.fungalImmune, good = true },
    { name = "HM_PostOp", fn = M.postOp },
    { name = "HM_Tissue", fn = M.tissue, good = true },
    { name = "HM_IllnessFx", fn = M.illnessFx },
}
local GOOD = 1
local GOOD_VALUE = 0.65   -- good level 1 (threshold 0.6); 0.5 = hidden

local state = setmetatable({}, { __mode = "k" })

local function update(player, def)
    local ok, m = pcall(MF.getMoodle, def.name, player:getPlayerNum())
    if not ok or not m then return end
    local st = state[m]
    if not st then
        if def.good then
            -- bad side never reached, good level 1 only (0.6), 2-4 never
            pcall(function() m:setThresholds(-1, -1, -1, -1, 0.6, NO_GOOD, NO_GOOD, NO_GOOD) end)
        else
            pcall(function() m:setThresholds(0.05, 0.15, 0.25, 0.35, NO_GOOD, NO_GOOD, NO_GOOD, NO_GOOD) end)
        end
        st = { level = -1 }
        state[m] = st
    end
    local okF, level, title, desc, sig = pcall(def.fn, player)
    if not okF then
        if not st.err then st.err = true; log("%s failed: %s", def.name, tostring(level)) end
        return
    end
    level = tonumber(level) or 0
    if level == 0 then
        if st.level ~= 0 then
            pcall(function() m:setValue(NEUTRAL) end)
            if st.level > 0 then log("%s: %s gone", tostring(player:getUsername()), def.name) end
        end
        st.level = 0
        return
    end
    if st.level ~= level or st.sig ~= sig then
        local side = def.good and GOOD or BAD
        pcall(function()
            m:setTitle(side, level, title)
            m:setDescription(side, level, desc)
        end)
        if st.level ~= level then log("%s: %s level %d (%s)", tostring(player:getUsername()), def.name, level, tostring(sig)) end
        st.level, st.sig = level, sig
    end
    local value = def.good and GOOD_VALUE or LEVEL_VALUE[level]
    pcall(function() m:setValue(value) end)
end

function M.updatePlayer(player)
    if not player or player:isDead() then return end
    for _, def in ipairs(M.DEFS) do update(player, def) end
end

local last = 0
local function onTick()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - last < M.INTERVAL_MS then return end
    last = now
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then pcall(M.updatePlayer, p) end
    end
end

if not mfReady() then
    log("MoodleFramework not active -- no How to Survive moodles")
    return M
end

local made = 0
for _, def in ipairs(M.DEFS) do
    local okC, errC = pcall(MF.createMoodle, def.name)
    if okC then made = made + 1 else log("createMoodle %s failed: %s", def.name, tostring(errC)) end
end
if made == 0 then return M end
Events.OnTick.Add(onTick)
-- a new character gets new moodle objects: set them up at once
Events.OnCreatePlayer.Add(function(playerNum, player)
    last = 0
    if player then pcall(M.updatePlayer, player) end
end)
log("installed %d moodles (MoodleFramework)", made)

return M
