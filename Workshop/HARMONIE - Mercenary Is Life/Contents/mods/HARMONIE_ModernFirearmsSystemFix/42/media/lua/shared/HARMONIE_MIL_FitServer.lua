--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0, the authority side (the server
    in multiplayer, the game itself in single player). Never runs the rules on
    an MP client: XP and endurance are decided HERE from the exercise data and
    the posture sent at the start -- the client only tells how well each rep
    or hold went (movement / resistance / form, clamped 0..1), and the server
    checks the timing itself (owner's design, section 15).

    Messages (module HMLFit.NET = "HARMONIE_MIL"):
      client -> server: ask / begin {ex, posture, target} / posture {posture} /
                        rep {mq, rq, form} / hold {sec, q, form} / done
      server -> client: state {s} / began {ex, pq} / repResult {...} / ended {why}

    XP and endurance are PER SECOND (2026-12-11): a rep counts for the real
    time since the last one on the server's clock (at least MIN_REP_MS, at
    most HMLFit.REP_MAX_SEC), a hold for the seconds held. Endurance goes as
    fast as the game's push-ups and the exercise ends where the game's does
    (endurance 0.25), so a set lasts as long as a vanilla set; Strength /
    Fitness XP = the push-ups' XP for that time x VanillaXPEfficiency (1.7)
    x quality x the share the muscles could take (HMLFit.applyRep).

    The player's muscles: player modData HARMONIE_Fit (HMLFit.pack), kept on
    the server; the client gets a copy with "state" (at most every
    STATE_GAP_MS while training, at once on ask / begin / end).

    Permanent bonuses (section 12.1), every game minute: a share of the
    endurance spent in that minute comes back while walking (calves, tibialis),
    running / climbing (quads + glutes + hamstrings), carrying a heavy load
    (back); chest / shoulders / arms / abs lower the endurance cost of the
    exercises they lead (HMLFit.enduranceCost). Capped at 25 percent.

    console.txt: [HARMONIE_MFSFix][Fit] begin / end / every refusal /
    saturated muscles / hourly bonus summary.
]]--

require "HARMONIE_MIL_FitData"

local F = HMLFit
HMLFitServer = HMLFitServer or {}
local SV = HMLFitServer

local function log(fmt, ...)
    local ok, s = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_MFSFix][Fit] " .. (ok and s or tostring(fmt)))
end
local once = {}
local function logOnce(key, fmt, ...) if once[key] then return end; once[key] = true; log(fmt, ...) end
local function isMPClient() return isClient and isClient() end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function hours()
    local gt = getGameTime and getGameTime()
    return gt and gt:getWorldAgeHours() or 0
end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end

SV.MIN_REP_MS = { reps = 1100, selfres = 1300 }
SV.MAX_HOLD_SEC = 5
SV.STATE_GAP_MS = 1000
SV.MIN_ENDURANCE = F.VANILLA_STOP_ENDURANCE   -- 0.25 = the game's own exercise stops there (endurance moodle 3)
SV.MAX_SESSION_H = 1          -- UnlimitedWorkoutDuration off
SV.sessions = SV.sessions or {}   -- key -> session
SV.sentAt = SV.sentAt or {}

local function keyOf(p)
    local ok, id = pcall(function() return p:getOnlineID() end)
    if ok and id ~= nil and id >= 0 and isServer and isServer() then return "o" .. tostring(id) end
    return "p" .. tostring(p:getPlayerNum())
end

-- ----------------------------------------------------------------- the player's muscles
function SV.state(p)
    local md = p:getModData()
    local s = F.unpack(md.HARMONIE_Fit)
    if not s.hr then s.hr = hours() end
    return s
end
function SV.save(p, s)
    p:getModData().HARMONIE_Fit = F.pack(s)
end

function SV.toClient(p, cmd, args)
    args = args or {}
    if isServer and isServer() then
        sendServerCommand(p, F.NET, cmd, args)
    elseif HMLFitClient and HMLFitClient.handle then
        HMLFitClient.handle(cmd, args)
    end
end

function SV.sendState(p, s, force)
    local k = keyOf(p)
    local t = nowMs()
    if not force and t - (SV.sentAt[k] or 0) < SV.STATE_GAP_MS then return false end
    SV.sentAt[k] = t
    SV.toClient(p, "state", { s = F.pack(s), now = hours() })
    return true
end

-- ----------------------------------------------------------------- stats
local function endurance(p)
    local st = CharacterStat and CharacterStat.ENDURANCE
    local stats = p:getStats()
    if not st or not stats then return nil end
    local ok, v = pcall(function() return stats:get(st) end)
    return ok and tonumber(v) or nil
end
local function setEndurance(p, v)
    local st = CharacterStat and CharacterStat.ENDURANCE
    local stats = p:getStats()
    if not st or not stats then return end
    pcall(function() stats:set(st, math.max(0, math.min(1, v))) end)
end
-- the game's own "future stiffness" (HMLFit stiffness notes): n vanilla reps'
-- worth on the game's Fitness object, then the current exercise back to the
-- animation's. -> hours until the aches start, piled-up amount (or nil)
function SV.addStiffness(p, ses, n)
    if n <= 0 then return nil end
    local fit = p.getFitness and p:getFitness()
    if not fit or not fit.incFutureStiffness or not fit.setCurrentExercise then
        logOnce("nostiff", "the game's Fitness has no incFutureStiffness / setCurrentExercise -- no stiffness from our exercises (logged once)")
        return nil
    end
    local ty = F.stiffTypeOf(ses.ex)
    local e = F.EXERCISE[ses.ex]
    local hours, inc
    local ok, err = pcall(function()
        if not ses.fitInit and fit.init then fit:init(); ses.fitInit = true end
        fit:setCurrentExercise(ty)
        if fit.getCurrentExe and fit:getCurrentExe() == nil then error("the game has no exercise type " .. tostring(ty)) end
        for _ = 1, math.min(n, 10) do
            if fit.incRegularity then fit:incRegularity() end
            fit:incFutureStiffness()
        end
        local areas = F.VANILLA_AREAS[ty] or ty
        if fit.getCurrentExeStiffnessTimer then hours = (tonumber(fit:getCurrentExeStiffnessTimer(areas)) or 0) / 6 end
        if fit.getCurrentExeStiffnessInc then inc = tonumber(fit:getCurrentExeStiffnessInc(areas)) end
        if e and e.anim and e.anim ~= ty then fit:setCurrentExercise(e.anim) end
    end)
    if not ok then logOnce("stifferr:" .. tostring(ty), "stiffness for %s (%s) FAILED: %s (logged once)", tostring(ses.ex), tostring(ty), tostring(err)); return nil end
    ses.stiffSteps = (ses.stiffSteps or 0) + math.min(n, 10)
    return hours, inc
end

local function giveXp(p, perkName, amount)
    if not amount or amount <= 0 then return end
    local perk = Perks and Perks[perkName]
    if not perk then return end
    if addXp then pcall(addXp, p, perk, amount) else pcall(function() p:getXp():AddXP(perk, amount) end) end
end

-- ----------------------------------------------------------------- sessions
function SV.endSession(p, why, quiet)
    local k = keyOf(p)
    local ses = SV.sessions[k]
    if not ses then return end
    SV.sessions[k] = nil
    log("%s: %s over (%s): %d rep(s), %.0f s held, %.0f s counted, %.1f muscle XP, %.1f lost to caps / cooldowns, Strength +%.1f, Fitness +%.1f (vanilla push-ups in the same time: +%.1f), %d stiffness step(s) as %s",
        nameOf(p), ses.ex, tostring(why), ses.reps, ses.holdSec, ses.sec or 0, ses.xp, ses.lost, ses.str or 0, ses.fit or 0, ses.van or 0,
        ses.stiffSteps or 0, tostring(F.stiffTypeOf(ses.ex)))
    local s = SV.state(p)
    SV.sendState(p, s, true)
    if not quiet then SV.toClient(p, "ended", { why = why, reps = ses.reps, xp = ses.xp, lost = ses.lost }) end
end

local function begin(p, args)
    if not F.on("DetailedMuscleSystem") then log("REJECTED begin from %s: the muscle system is off in the sandbox", nameOf(p)); return end
    local ex = F.EXERCISE[tostring(args.ex or "")]
    if not ex then log("REJECTED begin from %s: no exercise %s", nameOf(p), tostring(args.ex)); return end
    -- admin debug: only for a real admin (the hub's server check)
    local debug = false
    if args.debug then
        local AT = HARMONIE_AdminTest
        local ok, allowed, why = pcall(function() return AT and AT.serverAllows and AT.serverAllows(p) end)
        debug = ok and allowed == true
        log("%s asks for the admin debug: %s (%s)", nameOf(p), debug and "allowed" or "REFUSED", tostring(why))
    end
    local en = endurance(p)
    if en and en < SV.MIN_ENDURANCE and not debug then
        log("REJECTED begin from %s: too tired (endurance %.2f)", nameOf(p), en)
        SV.toClient(p, "ended", { why = "tired" })
        return
    end
    SV.endSession(p, "a new exercise", true)
    local posture = F.cleanPosture(ex.id, args.posture)
    local target = args.target and F.MUSCLE[tostring(args.target)] and tostring(args.target) or nil
    SV.sessions[keyOf(p)] = { ex = ex.id, posture = posture, target = target, pq = F.postureQuality(ex.id, posture),
        startH = hours(), lastRep = nowMs(), lastHold = nowMs(), reps = 0, holdSec = 0, xp = 0, lost = 0,
        sec = 0, str = 0, fit = 0, van = 0, debug = debug }
    local s = SV.state(p)
    F.decay(s, hours())
    SV.save(p, s)
    SV.sendState(p, s, true)
    SV.toClient(p, "began", { ex = ex.id, pq = SV.sessions[keyOf(p)].pq, debug = debug })
    log("%s begins %s (posture quality %.2f%s)", nameOf(p), ex.id, SV.sessions[keyOf(p)].pq, target and (", target " .. target) or "")
end

-- one rep / one hold slice: XP, vanilla XP, endurance, messages
local function award(p, ses, q, scale)
    local s = SV.state(p)
    local now = hours()
    local r = F.applyRep(s, ses.ex, ses.posture, q, now, scale)
    SV.save(p, s)
    ses.xp = ses.xp + r.total
    ses.lost = ses.lost + r.lost
    ses.sec = (ses.sec or 0) + (r.sec or 0)
    ses.str = (ses.str or 0) + r.str
    ses.fit = (ses.fit or 0) + r.fit
    ses.van = (ses.van or 0) + (r.vanilla or 0)
    giveXp(p, "Strength", r.str)
    giveXp(p, "Fitness", r.fit)
    local cost = F.enduranceCost(s, ses.ex, ses.posture, scale)
    local en = endurance(p)
    if ses.debug then cost = 0 end   -- admin debug: no endurance, no stiffness
    if en and cost > 0 then setEndurance(p, en - cost) end
    -- stiffness: one vanilla step per vanilla rep's worth of endurance
    local stiffH, stiffInc
    local mult = ses.debug and 0 or math.max(0, F.num("StiffnessMultiplier"))
    if mult > 0 then
        local ty = F.stiffTypeOf(ses.ex)
        ses.stiffAcc = (ses.stiffAcc or 0) + cost * mult / F.stiffStepOf(ty)
        local n = math.floor(ses.stiffAcc)
        if n > 0 then
            ses.stiffAcc = ses.stiffAcc - n
            stiffH, stiffInc = SV.addStiffness(p, ses, n)
            ses.stiffH, ses.stiffInc = stiffH or ses.stiffH, stiffInc or ses.stiffInc
        end
    end
    local xp = {}
    for id, v in pairs(r.xp) do xp[id] = math.floor(v * 100 + 0.5) / 100 end
    for _, id in ipairs(r.saturated) do log("%s: %s saturated (%d XP) -- cooldown %.1f game h", nameOf(p), id, math.floor(F.capOf(id)), F.cooldownHoursOf(id)) end
    SV.toClient(p, "repResult", { xp = xp, total = math.floor(r.total * 100 + 0.5) / 100, lost = math.floor(r.lost * 100 + 0.5) / 100,
        saturated = r.saturated, str = r.str, fit = r.fit, van = r.vanilla, en = en and (en - cost) or nil,
        stiffH = ses.stiffH, stiffInc = ses.stiffInc, stiffAreas = F.VANILLA_AREAS[F.stiffTypeOf(ses.ex)] })
    SV.sendState(p, s, #r.saturated > 0)
    if en and en - cost < SV.MIN_ENDURANCE and not ses.debug then SV.endSession(p, "tired") end
end

local function clamp01(v, d) v = tonumber(v); if not v or v ~= v then return d end; return math.max(0, math.min(1, v)) end

local function rep(p, args)
    local ses = SV.sessions[keyOf(p)]
    if not ses then logOnce("norep:" .. nameOf(p), "REJECTED rep from %s: no exercise begun (logged once)", nameOf(p)); return end
    local ex = F.EXERCISE[ses.ex]
    if ex.kind == "hold" then return end
    local t = nowMs()
    local gap = SV.MIN_REP_MS[ex.kind] or 1100
    if t - ses.lastRep < gap then
        logOnce("fast:" .. nameOf(p) .. ses.ex, "%s: a rep came %d ms after the last (< %d) -- dropped (logged once per exercise)", nameOf(p), t - ses.lastRep, gap)
        return
    end
    if not F.on("UnlimitedWorkoutDuration") and hours() - ses.startH > SV.MAX_SESSION_H then SV.endSession(p, "time"); return end
    -- the rep counts for the real time it took (server clock), at most
    -- F.REP_MAX_SEC: XP and endurance are per second, so a fast tempo is not
    -- worth more than a slow one, and a pause is not worth anything
    local sec = math.max(gap, math.min(t - ses.lastRep, F.REP_MAX_SEC * 1000)) / 1000
    ses.lastRep = t
    ses.reps = ses.reps + 1
    local form = clamp01(args.form, 1)
    if not F.on("PostureDriftEnabled") then form = 1 end
    award(p, ses, { pq = ses.pq * math.max(0.2, form), mq = clamp01(args.mq, 0), rq = ex.kind == "selfres" and clamp01(args.rq, 0) or 1 },
        sec / F.REF_REP_SEC)
end

local function hold(p, args)
    local ses = SV.sessions[keyOf(p)]
    if not ses then return end
    local ex = F.EXERCISE[ses.ex]
    if ex.kind ~= "hold" then return end
    local t = nowMs()
    local real = (t - ses.lastHold) / 1000
    ses.lastHold = t
    local sec = math.max(0, math.min(tonumber(args.sec) or 0, real + 0.25, SV.MAX_HOLD_SEC))
    if sec <= 0 then return end
    if not F.on("UnlimitedWorkoutDuration") and hours() - ses.startH > SV.MAX_SESSION_H then SV.endSession(p, "time"); return end
    ses.holdSec = ses.holdSec + sec
    local form = clamp01(args.form, 1)
    if not F.on("PostureDriftEnabled") then form = 1 end
    award(p, ses, { pq = ses.pq * math.max(0.2, form), mq = clamp01(args.q, 0), rq = 1 }, sec / 10)
end

function SV.handle(p, command, args)
    if not p then return end
    args = type(args) == "table" and args or {}
    if command == "ask" then
        local s = SV.state(p)
        F.decay(s, hours())
        SV.save(p, s)
        SV.sendState(p, s, true)
    elseif command == "begin" then begin(p, args)
    elseif command == "posture" then
        local ses = SV.sessions[keyOf(p)]
        if ses then
            ses.posture = F.cleanPosture(ses.ex, args.posture)
            ses.pq = F.postureQuality(ses.ex, ses.posture)
            if args.target ~= nil then ses.target = F.MUSCLE[tostring(args.target)] and tostring(args.target) or nil end
            SV.toClient(p, "began", { ex = ses.ex, pq = ses.pq })
            log("%s changes the posture of %s (quality %.2f)", nameOf(p), ses.ex, ses.pq)
        end
    elseif command == "rep" then rep(p, args)
    elseif command == "hold" then hold(p, args)
    elseif command == "done" then SV.endSession(p, "finished")
    end
end

if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= F.NET then return end
        local ok, err = pcall(SV.handle, player, command, args)
        if not ok then log("command %s FAILED: %s", tostring(command), tostring(err)) end
    end)
end

-- ----------------------------------------------------------------- permanent bonuses
SV.last = SV.last or {}
SV.refundSum = 0
local function moodle(p, name)
    local mt = MoodleType and MoodleType[name]
    if not mt then return 0 end
    local ok, v = pcall(function() return p:getMoodles():getMoodleLevel(mt) end)
    return ok and tonumber(v) or 0
end
function SV.bonusShare(p, s)
    local moving = p.isPlayerMoving and p:isPlayerMoving() or false
    local running = (p.isRunning and p:isRunning()) or (p.isSprinting and p:isSprinting()) or false
    local climbing = p.isClimbing and p:isClimbing() or false
    local share = 0
    if moving and not running then share = share + F.bonus(s, "calves") + F.bonus(s, "tibialis") end
    if moving then share = share + F.bonus(s, "glutes") + F.bonus(s, "hamstrings") end
    if running or climbing then share = share + F.bonus(s, "quads") end
    if moving and moodle(p, "HEAVY_LOAD") > 0 then share = share + F.bonus(s, "back") end
    return math.min(0.25, share)
end
function SV.bonusTick()
    if isMPClient() or not F.on("MusclePermanentBonusEnabled") then return end
    local list = {}
    local online = getOnlinePlayers and getOnlinePlayers()
    if online and online:size() > 0 then
        for i = 0, online:size() - 1 do list[#list + 1] = online:get(i) end
    else
        for i = 0, 3 do local p = getSpecificPlayer and getSpecificPlayer(i); if p then list[#list + 1] = p end end
    end
    for _, p in ipairs(list) do
        if p and not p:isDead() and p:getModData().HARMONIE_Fit then
            local k = keyOf(p)
            local en = endurance(p)
            local before = SV.last[k]
            SV.last[k] = en
            if en and before and en < before and not SV.sessions[k] then
                local share = SV.bonusShare(p, SV.state(p))
                if share > 0 then
                    local back = (before - en) * share
                    setEndurance(p, en + back)
                    SV.last[k] = en + back
                    SV.refundSum = SV.refundSum + back
                end
            end
        end
    end
end
if Events and Events.EveryOneMinute then
    Events.EveryOneMinute.Add(function() local ok, err = pcall(SV.bonusTick); if not ok then logOnce("bonus", "bonus tick FAILED: %s", tostring(err)) end end)
end
if Events and Events.EveryHours then
    Events.EveryHours.Add(function()
        if SV.refundSum > 0 then log("muscle bonuses gave back %.3f endurance in the last game hour", SV.refundSum) end
        SV.refundSum = 0
    end)
end
if Events and Events.OnPlayerDeath then
    Events.OnPlayerDeath.Add(function(p) pcall(SV.endSession, p, "death", true) end)
end

return SV
