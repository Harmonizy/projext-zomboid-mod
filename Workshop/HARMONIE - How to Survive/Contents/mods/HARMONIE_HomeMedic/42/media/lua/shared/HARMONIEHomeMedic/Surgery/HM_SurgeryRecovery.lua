--[[
    HARMONIE - How to Survive : Surgery 2.0 phase 7 -- post-operative recovery

    Owner's doc (2026-12-09): the operation ends the CAUSE; the patient still
    needs time. This is separate from the illness's TREATING state.
      POST-OP (stage 1) -> RECOVERING (2) -> HEALING (3) -> REHABILITATION (4)
      -> recovered (record removed)
    md.HARMONIE_PostOp = { sid, part, startH, untilH, tension, gap, retained,
    neuro, drain, dehisced, infected, state } -- written on the authority
    (dedicated server / single player), synced to the patient's game by EHR's
    medical-state sync (field HARMONIE_PostOp) for the moodle.

    Effects, every game minute, authority only:
      * surgical fatigue: fatigue rises a little faster in stages 1-2;
      * post-operative pain: the operated body part keeps some pain in 1-2
        (pain only goes UP to that floor -- health is never touched);
      * wound dehiscence: with tight or gaping stitches, running / sprinting
        in stages 1-2 can tear the wound open again (once);
      * retained item (instrument count closed with a gauze missing): a
        post-operative infection may follow (cellulitis, once).
    Sandbox: SurgeryPostOpRecovery (on), SurgeryRecoveryMultiplier (1.0).
]]--

require "HARMONIEHomeMedic/Surgery/HM_Surgery"

HM_SurgeryRecovery = HM_SurgeryRecovery or {}
local R = HM_SurgeryRecovery
local S = HM_Surgery

R.BASE_HOURS = { field = 12, clinical = 24, advanced = 48, master = 72 }
R.STAGE_AT = { 0.15, 0.40, 0.75, 1.0 }       -- fraction of the time where each stage ends
R.FATIGUE = { 0.0006, 0.0003 }               -- added each game minute in stages 1 / 2
R.PAIN_FLOOR = { 30, 15 }                    -- operated part's pain floor in stages 1 / 2
R.DEHISCE_CHANCE = 0.03                      -- x (tension + gap) per minute of running
R.RETAINED_INFECT = 0.04                     -- per game hour while stages 1-3

local function now() return getGameTime and getGameTime():getWorldAgeHours() or 0 end
local function authoritative() return (isServer and isServer()) or not (isClient and isClient()) end
local function clamp(v, a, b) v = tonumber(v) or 0; if v < a then return a elseif v > b then return b end return v end
local function call(o, m, ...) if not o or not o[m] then return nil end local ok, v = pcall(o[m], o, ...); if ok then return v end return nil end
local function log(fmt, ...) if HMLog then HMLog("PostOp", fmt, ...) end end
local function name(p) return HMLogName and HMLogName(p) or "?" end
local function sync(p) if EHR and EHR.SafeTransmitModData then pcall(EHR.SafeTransmitModData, p) end end

function R.enabled() return not (S.Live and S.Live.opt) or S.Live.opt("SurgeryPostOpRecovery", true) ~= false end
function R.mult() return clamp(S.Live and S.Live.opt and S.Live.opt("SurgeryRecoveryMultiplier", 1.0) or 1, 0.1, 5) end

-- stage 1..4 of a record at game hour h (nil = over)
function R.stageOf(rec, h)
    if type(rec) ~= "table" then return nil end
    local a, b = tonumber(rec.startH) or 0, tonumber(rec.untilH) or 0
    if b <= a then return nil end
    local f = ((h or now()) - a) / (b - a)
    if f >= 1 then return nil end
    for i, e in ipairs(R.STAGE_AT) do if f < e then return i end end
    return nil
end

-- o = { sid, part, tier, state, recoveryQ, tissue, tension, gap, retained, neuro, drain, progress }
function R.start(patient, o)
    if not patient or not authoritative() or not R.enabled() then return nil end
    o = o or {}
    local md = patient:getModData()
    local h = now()
    local hours = (R.BASE_HOURS[o.tier] or 24)
        * (1.4 - 0.6 * clamp(o.recoveryQ == nil and 0.5 or o.recoveryQ, 0, 1))
        * (1 + 0.5 * clamp(o.tissue, 0, 1))
        * ((o.state == "Successful") and 1 or 1.25)
        * math.max(0.3, clamp(o.progress == nil and 1 or o.progress, 0, 1))
        * R.mult()
    hours = math.floor(hours * 10 + 0.5) / 10
    local old = md.HARMONIE_PostOp
    local rec = {
        sid = o.sid, part = o.part, startH = h, untilH = h + hours, state = o.state,
        tension = clamp(o.tension, 0, 1), gap = clamp(o.gap, 0, 1), retained = o.retained == true,
        neuro = clamp(o.neuro, 0, 1), drain = o.drain == true,
    }
    if type(old) == "table" and R.stageOf(old, h) then
        -- a second operation while still recovering: the later end wins, risks add up
        rec.untilH = math.max(rec.untilH, tonumber(old.untilH) or 0)
        rec.retained = rec.retained or old.retained == true
        rec.drain = rec.drain or old.drain == true
        rec.tension = math.max(rec.tension, tonumber(old.tension) or 0)
        rec.neuro = math.max(rec.neuro, tonumber(old.neuro) or 0)
    end
    md.HARMONIE_PostOp = rec
    log("%s: recovery after %s on %s -- %.1f game h (state %s, recovery care %.2f, tension %.2f, retained %s, drain %s)",
        name(patient), tostring(o.sid), tostring(o.part), rec.untilH - h, tostring(o.state),
        tonumber(o.recoveryQ) or -1, rec.tension, tostring(rec.retained), tostring(rec.drain))
    sync(patient)
    return { hours = math.floor((rec.untilH - h) * 10 + 0.5) / 10 }
end

local function moving(p)
    return call(p, "isRunning") == true or call(p, "isSprinting") == true
end

function R.tick(p)
    local md = p and p.getModData and p:getModData()
    -- the experimental Knox cure's delayed result (HM_SurgeryServer)
    local kp = md and md.HARMONIE_KnoxPending
    if type(kp) == "table" and now() >= (tonumber(kp.at) or 0) and S.Server and S.Server.resolveKnox then
        pcall(S.Server.resolveKnox, p)
    end
    local rec = md and md.HARMONIE_PostOp
    if type(rec) ~= "table" then return end
    local h = now()
    local st = R.stageOf(rec, h)
    if not st then
        md.HARMONIE_PostOp = nil
        log("%s: recovered from %s (%s)", name(p), tostring(rec.sid), tostring(rec.part))
        sync(p)
        return
    end
    if rec.lastStage ~= st then
        rec.lastStage = st
        log("%s: recovery stage %d after %s", name(p), st, tostring(rec.sid))
        sync(p)
    end
    -- surgical fatigue
    local stats = call(p, "getStats")
    if st <= 2 and stats and CharacterStat and CharacterStat.FATIGUE and stats.get and stats.set then
        pcall(function() stats:set(CharacterStat.FATIGUE, math.min(1, (stats:get(CharacterStat.FATIGUE) or 0) + R.FATIGUE[st])) end)
    end
    local part = S.partByName and S.partByName(p, rec.part) or nil
    -- post-operative pain: only raised to the floor, never lowered
    if st <= 2 and part then
        local cur = tonumber(call(part, "getAdditionalPain")) or 0
        if cur < R.PAIN_FLOOR[st] then call(part, "setAdditionalPain", R.PAIN_FLOOR[st]) end
    end
    -- wound dehiscence
    if st <= 2 and part and not rec.dehisced and (rec.tension + rec.gap) >= 0.4 and moving(p) then
        local roll = ZombRand and ZombRand(10000) / 10000 or math.random()
        if roll < R.DEHISCE_CHANCE * (rec.tension + rec.gap) then
            rec.dehisced = true
            call(part, "setStitched", false)
            call(part, "setBleeding", true)
            call(part, "setBleedingTime", 2)
            if syncBodyPart then pcall(syncBodyPart, part, 0xFFFFFFFFFFF) end
            local say = EHR and EHR.Locale and (EHR.Locale.SayAction or EHR.Locale.Say)
            if say then
                local dedicated = isServer and isServer() and not (isClient and isClient())
                pcall(say, p, dedicated and "UI_HomeMedic_Surg_Say_Dehisced" or S.T("Say_Dehisced", "*the stitches tear* Damn it, it's bleeding again..."))
            end
            log("%s: WOUND DEHISCENCE on %s while running (tension %.2f gap %.2f)", name(p), tostring(rec.part), rec.tension, rec.gap)
            sync(p)
        end
    end
    -- retained item -> post-operative infection (rolled once a game hour)
    if st <= 3 and rec.retained and not rec.infected then
        local hr = math.floor(h)
        if rec.lastHour ~= hr then
            rec.lastHour = hr
            local roll = ZombRand and ZombRand(10000) / 10000 or math.random()
            local D = EHR and EHR.Disease
            if roll < R.RETAINED_INFECT and D and D.Contract then
                rec.infected = true
                pcall(D.Contract, p, "cellulitis")
                log("%s: POST-OPERATIVE INFECTION from the item left in the wound", name(p))
                sync(p)
            end
        end
    end
end

function R.everyMinute()
    if not authoritative() then return end
    if isServer and isServer() then
        local online = getOnlinePlayers and getOnlinePlayers()
        if online then for i = 0, online:size() - 1 do local p = online:get(i); if p and not p:isDead() then pcall(R.tick, p) end end end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p and not p:isDead() then pcall(R.tick, p) end
        end
    end
end

if Events and Events.EveryOneMinute and not R.hooked then
    R.hooked = true
    Events.EveryOneMinute.Add(R.everyMinute)
end

return R
