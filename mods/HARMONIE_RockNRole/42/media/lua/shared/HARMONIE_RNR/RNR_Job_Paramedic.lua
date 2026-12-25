--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 19 Field Medic (First Aid + Sprinting)
--
--   Emergency Sense   right-click: which wounds bleed, how bad, what first --
--                     on you and on a player next to you
--   Swift Aid         bandages, stitches, splints and the rest take 20 percent
--                     less time
--   Pressure Bandage  a bandage you put on halves the bleeding under it
--   Calm Medic        panic rises 30 percent slower; aid for someone badly
--                     hurt (below half health) takes 20 percent less time again
--   Golden Minute     ULTIMATE: you or one living player: for a minute 95
--                     percent of the bleeding stops
--
-- No ability here gives health back. A wound that is still open when the
-- minute is over bleeds on as before; a bandaged one stays quiet.
--============================================================================

require "HARMONIE_RNR/RNR_Work"
require "HARMONIE_RNR/RNR_Job_Guard"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Paramedic = K.Paramedic or {}
local J = K.Paramedic
local function LOG(fmt, ...) K.log("Paramedic", fmt, ...) end
local ID = "paramedic."
local SENSE, SWIFT, PRESS, CALM, GOLD = ID .. "emergency_sense", ID .. "swift_aid", ID .. "pressure_bandage", ID .. "calm_medic", ID .. "golden_minute"
J.REACH, J.HOLD, J.HURT = 3, 60, 50
J.STOPS = 0.95           -- the share of the minute without any blood
J.FASTER, J.AGAIN, J.CALM, J.PRESS = 0.20, 0.20, 0.30, 0.50
local BITS = 8 + 131072          -- the game's bits "bleeding" and "bleeding time" in syncBodyPart

-- ------------------------------------------------------------------ what bleeds
local function grade(t) return t >= 20 and 3 or (t >= 8 and 2 or 1) end
local TONE = { [0] = "good", "text", "gold", "bad" }
function J.report(p, target)
    local rows = {}
    local hp = FX.health(target)
    rows[1] = { key = "IGUI_RNR_Es_health", b = { "IGUI_RNR_Pc", string.format("%.0f", hp) }, tone = hp < 40 and "bad" or (hp < 75 and "gold" or "good") }
    for _, w in ipairs(FX.bleeding(target)) do
        local bound = call(w.part, "bandaged") == true
        local g = bound and 1 or grade(w.t)
        rows[#rows + 1] = { key = "IGUI_RNR_Es_wound", a = { "part:" .. w.i }, b = { bound and "IGUI_RNR_Es_bound" or "IGUI_RNR_Es_g" .. g }, tone = TONE[g], tip = not bound and "IGUI_RNR_Es_tip" or nil }
    end
    if #rows == 1 then rows[2] = { key = "IGUI_RNR_Es_none", tone = "good" } end
    K.toClient(p, "report", { title = "IGUI_RNR_A_paramedic_emergency_sense", sub = "IGUI_RNR_Es_sub", subA = { K.nameOf(target) }, rows = rows, foot = "IGUI_RNR_Es_foot" })
end
FX.def(SENSE, {})
S.H.sense = function(p, e, args)
    if not K.has(p, SENSE) then return end
    local mem = FX.memOf(p)
    if K.nowMs() - (mem.senseAt or 0) < 1000 then return end
    mem.senseAt = K.nowMs()
    local target = args.to and FX.byName(args.to) or p
    if not target or FX.dist(p, target) > J.REACH then return FX.tell(p, "IGUI_RNR_Why_far", K.nameOf(target or p), nil, true) end
    J.report(p, target)
end

-- ------------------------------------------------------------------ quick hands
J.AID = { "ISApplyBandage", "ISStitch", "ISDisinfect", "ISSplint", "ISRemoveBullet", "ISRemoveGlass", "ISCleanBurn", "ISPlantainCataplasm", "ISGarlicCataplasm", "ISComfreyCataplasm" }
FX.def(SWIFT, {})
FX.work(J.AID, SWIFT, function() return J.FASTER end)
FX.def(CALM, {})
FX.work(J.AID, CALM, function(p, action) return FX.health(action.otherPlayer or p) < J.HURT and J.AGAIN or 0 end)
FX.eachSecond(CALM, function(p, e, mem) FX.calmer(p, mem, "medicPanic", J.CALM, function() return true end) end)

-- ------------------------------------------------------------------ holding the blood back
local function setBleed(part, t)
    call(part, "setBleedingTime", t)
    call(part, "setBleeding", t > 0)
    if isServer and isServer() and syncBodyPart then pcall(syncBodyPart, part, BITS) end
end
local function open(part) return call(part, "bitten") or call(part, "deepWounded") or call(part, "scratched") or call(part, "isCut") end
-- list = what FX.bleeding gave; after sec seconds an unbandaged open wound bleeds on
function J.hold(target, list, sec)
    local n = 0
    for _, w in ipairs(list) do
        if not call(w.part, "bandaged") then
            setBleed(w.part, 0)
            n = n + 1
            FX.after(sec, function()
                if call(target, "isDead") or call(w.part, "bandaged") or not open(w.part) then return end
                if (tonumber(call(w.part, "getBleedingTime")) or 0) < w.t then setBleed(w.part, w.t) end
            end)
        end
    end
    return n
end
-- ------------------------------------------------------------------ a bandage that presses
FX.def(PRESS, {})
FX.finished("ISApplyBandage", PRESS, function(action)
    local part = action.bodyPart
    local t = action.doIt and tonumber(call(part, "getBleedingTime")) or 0
    if t <= 0 or call(part, "bandaged") ~= true then return end
    setBleed(part, t * (1 - J.PRESS))
    LOG("%s: a bandage that presses, bleeding %.1f -> %.1f", K.nameOf(action.character), t, t * (1 - J.PRESS))
end)

-- ------------------------------------------------------------------ the golden minute
FX.def(GOLD, {
    cd = 900, dur = J.HOLD, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            if #FX.bleeding(target) == 0 then return false, "IGUI_RNR_Why_noBlood" end
            local n = J.hold(target, FX.bleeding(target), J.HOLD * J.STOPS)
            FX.start(p, GOLD, { to = target })
            if target ~= p then FX.tell(target, "IGUI_RNR_Msg_goldenFor", K.nameOf(p)) end
            LOG("%s: golden minute for %s, %d wound(s) held", K.nameOf(p), K.nameOf(target), n)
            return true, "IGUI_RNR_Msg_golden", tostring(n)
        end)
    end,
    tick = function(p, e, on)
        local t = on.to
        if not t or call(t, "isDead") then return end
        -- a new wound in that minute is held too
        local left = (on.till - K.nowMs()) / 1000 - J.HOLD * (1 - J.STOPS)
        local new = FX.bleeding(t)
        if #new > 0 and left >= 1 then J.hold(t, new, left) end
    end,
})

return J
