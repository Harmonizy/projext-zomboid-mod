--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 19 Paramedic (First Aid + Sprinting)
--
--   Emergency Sense     right-click: which wounds bleed, how bad, what first --
--                       on you and on a player next to you
--   Emergency Response  running uses 30 percent less endurance while you bleed
--                       or are badly hurt
--   Stabilize           the worst bleeding stops for a minute: time to bandage
--   Rescue Carry        40 seconds next to a badly hurt player: they get
--                       endurance back, feel less pain and panic
--   Golden Minute       below 15 percent health: all bleeding stops and pain
--                       is numbed for a minute
--
-- No ability here gives health back. A wound that is still open when the
-- minute is over bleeds on as before; a bandaged one stays quiet.
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Paramedic = K.Paramedic or {}
local J = K.Paramedic
local function LOG(fmt, ...) K.log("Paramedic", fmt, ...) end
local ID = "paramedic."
local SENSE, RESPOND, STAB, CARRY, GOLD = ID .. "emergency_sense", ID .. "emergency_response", ID .. "stabilize", ID .. "rescue_carry", ID .. "golden_minute"
J.REACH, J.HOLD, J.HURT, J.GOLD = 3, 60, 60, 15
J.SAVE = 0.30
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

FX.def(RESPOND, {})
FX.saver(RESPOND, function(p) return FX.fast(p) and (FX.health(p) < J.HURT or #FX.bleeding(p) > 0) and J.SAVE or 0 end)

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
FX.def(STAB, {
    cd = 90, dur = J.HOLD, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            local worst
            for _, w in ipairs(FX.bleeding(target)) do if not worst and not call(w.part, "bandaged") then worst = w end end
            if not worst then return false, "IGUI_RNR_Why_noBlood" end
            J.hold(target, { worst }, J.HOLD)
            FX.start(p, STAB)
            if target ~= p then FX.tell(target, "IGUI_RNR_Msg_stabilized", K.nameOf(p)) end
            LOG("%s stabilized %s (part %d, %.1f)", K.nameOf(p), K.nameOf(target), worst.i, worst.t)
            return true, "IGUI_RNR_Msg_stabilize", tostring(J.HOLD)
        end)
    end,
})

-- ------------------------------------------------------------------ carry: a shoulder to lean on
FX.def(CARRY, {
    cd = 240, dur = 40, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            if FX.health(target) >= J.HURT and #FX.bleeding(target) == 0 then return false, "IGUI_RNR_Why_notHurt", K.nameOf(target) end
            FX.start(p, CARRY, { to = target })
            if target ~= p then FX.tell(target, "IGUI_RNR_Msg_carried", K.nameOf(p)) end
            return true, target ~= p and "IGUI_RNR_Msg_carry" or "IGUI_RNR_Msg_carrySelf", K.nameOf(target)
        end)
    end,
    tick = function(p, e, on)
        local t = on.to
        if t == p then return FX.stats(p, { ENDURANCE = 0.005, PAIN = -1.5, PANIC = -1.5 }) end
        if not t or call(t, "isDead") or FX.dist(p, t) > J.REACH + 2 then return end
        FX.stats(t, { ENDURANCE = 0.012, PAIN = -3, PANIC = -3 })
        FX.stats(p, { ENDURANCE = -0.002 })
    end,
})

-- ------------------------------------------------------------------ the golden minute
FX.def(GOLD, {
    cd = 1200, dur = J.HOLD, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            if FX.health(target) >= J.GOLD then return false, "IGUI_RNR_Why_notDying", tostring(J.GOLD) end
            local n = J.hold(target, FX.bleeding(target), J.HOLD)
            FX.start(p, GOLD, { to = target })
            if target ~= p then FX.tell(target, "IGUI_RNR_Msg_goldenFor", K.nameOf(p)) end
            LOG("%s: golden minute for %s, %d wound(s) held", K.nameOf(p), K.nameOf(target), n)
            return true, "IGUI_RNR_Msg_golden", tostring(n)
        end)
    end,
    tick = function(p, e, on)
        local t = on.to
        if not t or call(t, "isDead") then return end
        FX.stats(t, { PAIN = -100, PANIC = -10 })
        -- a new wound in that minute is held too
        local new = FX.bleeding(t)
        if #new > 0 then J.hold(t, new, math.max(1, (on.till - K.nowMs()) / 1000)) end
    end,
})

return J
