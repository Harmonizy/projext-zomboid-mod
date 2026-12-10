--[[
    HARMONIE - Home Medic : treatment rules around surgery (shared; acts
    only where EHR's medicine is authoritative -- the server in MP, the
    game in single player)

    * treat(patient, disease, hours, operation)
        A successful operation gives the disease EHR's "treating" state: an
        entry in EHR_Medication.activeTreatments without a dose course, so
        EHR's own medication loop stops it getting worse and cures it when
        the hours are up (EHR.Medication.Update -> EHR.Disease.Cure /
        CureModuleDisease). Shows as TREATING in the medical window.
    * Awaiting surgery (hold)
        For a disease in HM_Surgery.SURGICAL, taking its MEDICINE no longer
        cures it (owner, 2026-10-09): as soon as a medicine course for it
        starts, the course is taken off and the disease is put on hold --
        its clock is frozen every game minute so the stage cannot rise --
        and the patient is told it needs surgery. The operation's treatment
        then releases the hold (TREATING).
]]--

require "HARMONIEHomeMedic/Surgery/HM_Surgery"

local S = HM_Surgery
S.Rules = S.Rules or {}
local R = S.Rules

local function hours() return getGameTime and getGameTime():getWorldAgeHours() or 0 end
local function authoritative() return (isServer and isServer()) or not (isClient and isClient()) end
local function sync(player)
    if EHR and EHR.SafeTransmitModData then pcall(EHR.SafeTransmitModData, player) end
end

function R.hold(player, id)
    local e = S.diseaseEntry(player, id)
    if not e then return false end
    local now = hours()
    e.harmonieHold = e.harmonieHold or now
    e.harmonieHoldAt = now
    return true
end

function R.release(player, id)
    local e = S.diseaseEntry(player, id)
    if not e then return end
    e.harmonieHold = nil
    e.harmonieHoldAt = nil
end

function R.treat(player, id, treatHours, sid)
    local M = EHR and EHR.Medication
    if not M or not M.GetMedicationData then return false end
    local md = M.GetMedicationData(player)
    if not md then return false end
    md.activeTreatments = md.activeTreatments or {}
    local now = hours()
    local cur = md.activeTreatments[id]
    -- keep a running treatment that already ends sooner
    if type(cur) == "table" and cur.source == S.TREATMENT_SOURCE and tonumber(cur.startTime) and tonumber(cur.cureTimeHours)
            and (cur.startTime + cur.cureTimeHours - now) <= treatHours then
        R.release(player, id)
        return true
    end
    md.activeTreatments[id] = {
        tier = 3, startTime = now, cureTimeHours = treatHours,
        medicationName = sid, source = S.TREATMENT_SOURCE, surgery = sid, diseaseId = id,
    }
    R.keep(player, id, md.activeTreatments[id])
    R.release(player, id)
    return true
end

-- HTS 1.3.12 (owner 2026-12-09: "I gave the medicine but the patient did not
-- take it" + "the surgery succeeded but no TREATING"): a medicine course
-- started before the operation goes on (EHR's dose reminders ask for the
-- next dose). The next dose made EHR write its own treatment over the
-- operation's (ApplyTreatment replaces an entry with another medKey), and
-- checkCourses then took that one off and put the illness back on hold --
-- the operation's TREATING was gone and the illness frozen for good.
-- A copy of the operation's treatment is kept in the patient's surgery
-- record (HARMONIE_Surgery.treat, synced) until its time is up.
local function plainCopy(t)
    local o = {}
    for k, v in pairs(t) do if type(v) ~= "table" then o[k] = v end end
    return o
end

function R.keep(player, id, entry)
    local md = player and player.getModData and player:getModData()
    if not md or type(entry) ~= "table" then return end
    md.HARMONIE_Surgery = md.HARMONIE_Surgery or { cool = {} }
    md.HARMONIE_Surgery.treat = md.HARMONIE_Surgery.treat or {}
    md.HARMONIE_Surgery.treat[id] = plainCopy(entry)
end

-- the operation's treatment of this illness, if it is still running
function R.kept(player, id, now)
    local md = player and player.getModData and player:getModData()
    local rec = md and md.HARMONIE_Surgery
    local t = type(rec) == "table" and type(rec.treat) == "table" and rec.treat[id] or nil
    if type(t) ~= "table" then return nil end
    local st, cure = tonumber(t.startTime), tonumber(t.cureTimeHours)
    if not st or not cure or (now or hours()) - st >= cure then
        rec.treat[id] = nil
        return nil
    end
    return t
end

-- HTS 1.3.12 (owner: "the surgery succeeded but no TREATING"): watch the
-- operation's treatments through EHR's medication loop and log when one
-- goes away -- cured at its time, or taken off early (and why we think so).
function R.surgeryTreatments(player)
    local md = player and player.getModData and player:getModData()
    local med = md and md.EHR_Medication
    local list
    if med and type(med.activeTreatments) == "table" then
        for id, t in pairs(med.activeTreatments) do
            if type(t) == "table" and t.source == S.TREATMENT_SOURCE then
                list = list or {}
                list[id] = { startTime = tonumber(t.startTime), cure = tonumber(t.cureTimeHours) }
            end
        end
    end
    return list
end

function R.reportGone(player, before)
    local now = hours()
    local after = R.surgeryTreatments(player) or {}
    for id, b in pairs(before) do
        if not after[id] then
            local due = b.startTime and b.cure and (now - b.startTime) >= b.cure - 0.01
            local still = S.stageOf and (tonumber(S.stageOf(player, id)) or 0) > 0
            if HMLog then
                HMLog("Surgery", "%s: operation treatment of %s ended -- %s (%.1f of %.1f game h, illness %s)",
                    HMLogName and HMLogName(player) or "?", tostring(id), due and "time up" or "TAKEN OFF EARLY",
                    b.startTime and (now - b.startTime) or -1, b.cure or -1, still and "still there" or "gone")
            end
        end
    end
end

-- Before EHR checks its courses: a medicine course on a disease that needs
-- surgery becomes a hold at once instead of a cure.
function R.checkCourses(player)
    if not player or not authoritative() then return end
    local M = EHR and EHR.Medication
    local md = player.getModData and player:getModData()
    local med = md and md.EHR_Medication
    if not M or not med or type(med.activeTreatments) ~= "table" then return end
    local now = hours()
    local changed = false
    for id, t in pairs(med.activeTreatments) do
        local kept = type(t) == "table" and t.source ~= S.TREATMENT_SOURCE and R.kept(player, id, now) or nil
        if kept then
            -- HTS 1.3.12: already operated on -- the operation's treatment
            -- stays; the dose still counts for EHR's course (activeDoses)
            med.activeTreatments[id] = plainCopy(kept)
            R.release(player, id)
            changed = true
            if HMLog then HMLog("Surgery", "%s: a dose of %s after the operation on %s -- the operation's treatment kept (TREATING, %.1f game h left)",
                HMLogName and HMLogName(player) or "?", tostring(t.medicationName or t.medKey), tostring(id),
                (tonumber(kept.startTime) or now) + (tonumber(kept.cureTimeHours) or 0) - now) end
        elseif type(t) == "table" and t.source ~= S.TREATMENT_SOURCE and S.needsSurgery(player, id) then
            do
                med.activeTreatments[id] = nil
                if R.hold(player, id) then
                    changed = true
                    if HMLog then HMLog("Surgery", "%s: medicine for %s -> awaiting surgery", HMLogName and HMLogName(player) or "?", tostring(id)) end
                    -- HTS 1.3.12: an answer to the dose just taken -- never
                    -- dropped by the one-line-a-minute limit (SayAction)
                    local say = EHR.Locale and (EHR.Locale.SayAction or EHR.Locale.Say)
                    if say then
                        -- a dedicated server sends the KEY: the player's game
                        -- puts it in its own language (EHR sayOut, HTS 1.3.8)
                        local dedicated = isServer and isServer() and not (isClient and isClient())
                        pcall(say, player, dedicated and "UI_HomeMedic_Surg_Say_Held"
                            or S.T("Say_Held", "The medicine held it back... but this needs surgery now."))
                    end
                end
            end
        end
    end
    if changed then sync(player) end
end

-- Keep held diseases where they are (called every game minute).
local SHIFT = { "startTime", "endTime", "peakTime", "incubationEnd", "stageStartTime", "lastStageTime" }
function R.freeze(player)
    local md = player and player.getModData and player:getModData()
    if not md then return end
    local now = hours()
    local function shift(e, fields)
        local last = tonumber(e.harmonieHoldAt) or now
        local d = now - last
        e.harmonieHoldAt = now
        if d <= 0 or d > 48 then return end
        for _, f in ipairs(fields) do
            if tonumber(e[f]) then e[f] = e[f] + d end
        end
    end
    local active = md.EHR_Disease and md.EHR_Disease.active
    if type(active) == "table" then
        for _, e in pairs(active) do
            if type(e) == "table" and e.harmonieHold then shift(e, SHIFT) end
        end
    end
    local sep = md.EHR_Sepsis
    if type(sep) == "table" and sep.harmonieHold then
        if (tonumber(sep.stage) or 0) <= 0 then sep.harmonieHold, sep.harmonieHoldAt = nil, nil
        else shift(sep, { "stageStartTime", "lastHealthDamageHour" }) end
    end
end

local function eachPlayer(fn)
    if isServer and isServer() then
        local online = getOnlinePlayers and getOnlinePlayers()
        if online then for i = 0, online:size() - 1 do fn(online:get(i)) end end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p then fn(p) end
        end
    end
end

function R.everyMinute()
    if not authoritative() then return end
    eachPlayer(function(p) if p and not p:isDead() then R.freeze(p) end end)
end

function R.install()
    if R.installed or not (EHR and EHR.Medication and EHR.Medication.Update) then return end
    R.installed = true
    local orig = EHR.Medication.Update
    EHR.Medication.Update = function(player, ...)
        pcall(R.checkCourses, player)
        local before = authoritative() and R.surgeryTreatments(player) or nil
        orig(player, ...)
        if before then pcall(R.reportGone, player, before) end
    end
end

R.install()
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(R.install) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(R.install) end
    if Events.EveryOneMinute and not R.minuteHooked then
        R.minuteHooked = true
        Events.EveryOneMinute.Add(R.everyMinute)
    end
end

return R
