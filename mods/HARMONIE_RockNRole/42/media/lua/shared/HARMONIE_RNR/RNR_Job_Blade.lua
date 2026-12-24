--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 23 Blade Instructor (Short Blade + Long Blade)
--
--   Blade Knowledge  right-click a blade: damage, speed, reach, wear
--                    (client/RNR_Look.lua)
--   Quick Draw       a blade is in hand in 35 percent less time
--   Combat Stance    two minutes, one of three: Edge (20 percent more damage,
--                    30 percent more effort), Flow (25 percent less effort,
--                    thirstier), Guard (20 percent more staggers, 10 percent
--                    more effort)
--   Blade Training   ten minutes: players near you learn blades 25 percent
--                    faster; alone you learn 10 percent faster
--   Blade Dance      45 seconds: each blade hit in a row adds 5 percent damage
--                    and saves 5 percent effort, up to 25; four seconds without
--                    a hit or a wound and it is gone
--
-- How fast a weapon swings is worked out inside the game from the weapon
-- itself, so the "speed" of the first list became damage and effort.
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local S, FX = K.Server, K.FX
K.Blade = K.Blade or {}
local J = K.Blade
local function LOG(fmt, ...) K.log("Blade", fmt, ...) end
local ID = "blade_instructor."
local DRAW, STANCE, TRAIN, DANCE = ID .. "quick_draw", ID .. "combat_stance", ID .. "blade_training", ID .. "blade_dance"
J.PICKS = { "edge", "flow", "guard" }
J.STANCE = { edge = { add = 0.20, save = -0.30 }, flow = { save = 0.25 }, guard = { stagger = 20, save = -0.10 } }
J.TRAIN = { range = 15, share = 0.25, alone = 0.10 }
J.DANCE = { step = 0.05, most = 5, gap = 4000 }
function J.blade(w) return FX.weaponIs(w, "SMALL_BLADE") or FX.weaponIs(w, "LONG_BLADE") end

FX.def(ID .. "blade_knowledge", {})
FX.def(DRAW, {})
FX.hand("equip", DRAW, function(p, item) return J.blade(item) and 1 / 0.65 or 1 end)

-- ------------------------------------------------------------------ stance: picked in a small menu at the slot
FX.def(STANCE, {
    cd = 30, dur = 120, picks = J.PICKS,
    use = function(p, e, args)
        local q = J.STANCE[tostring(args.pick)]
        if not q then return false, "IGUI_RNR_Why_pick" end
        FX.start(p, STANCE, { pick = args.pick })
        for i, id in ipairs(J.PICKS) do if id == args.pick then FX.num(p, STANCE, i) end end
        return true, "IGUI_RNR_Msg_stance_" .. args.pick
    end,
    tick = function(p, e, on) if on.pick == "flow" then FX.stats(p, { THIRST = 0.0005 }) end end,
    done = function(p) FX.num(p, STANCE, 0) end,
})
function J.stance(p) local on = FX.running(p, STANCE); return on and J.STANCE[on.pick] or nil end
FX.saver(STANCE, function(p) local q = J.stance(p); return q and q.save or 0 end)
FX.onHit(STANCE, function(p, e, z, w, c)
    local q = J.stance(p)
    if not q or not J.blade(w) then return end
    c.add, c.stagger = c.add + (q.add or 0), c.stagger + (q.stagger or 0)
end)

-- ------------------------------------------------------------------ training
FX.def(TRAIN, {
    cd = 1200, dur = 600,
    use = function(p)
        FX.start(p, TRAIN)
        local n = 0
        for _, o in ipairs(S.players()) do
            if o ~= p and FX.dist(p, o) <= J.TRAIN.range then
                n = n + 1
                FX.tell(o, "IGUI_RNR_Msg_trained", K.nameOf(p))
            end
        end
        return true, n > 0 and "IGUI_RNR_Msg_train" or "IGUI_RNR_Msg_trainAlone", tostring(n)
    end,
})
function J.trainShare(p)
    local alone = FX.running(p, TRAIN) and K.has(p, TRAIN)
    for _, o in ipairs(S.players()) do
        if o ~= p and FX.running(o, TRAIN) and K.has(o, TRAIN) and FX.dist(p, o) <= J.TRAIN.range then return J.TRAIN.share end
    end
    return alone and J.TRAIN.alone or 0
end
function J.onXP(p, perk, amount)
    if J.busy or not K.authority() or not K.isPlayer(p) or (tonumber(amount) or 0) <= 0 then return end
    local id = K.idOf(perk)
    if id ~= "SmallBlade" and id ~= "LongBlade" then return end
    local share = J.trainShare(p)
    if share <= 0 then return end
    J.busy = true
    FX.xp(p, id, amount * share)
    J.busy = nil
    K.logOnce("train:" .. S.key(p), "Blade", "%s learns blades %.0f percent faster (logged once)", S.key(p), share * 100)
end

-- ------------------------------------------------------------------ dance
FX.def(DANCE, {
    cd = 300, dur = 45,
    use = function(p)
        if not J.blade(p:getPrimaryHandItem()) then return false, "IGUI_RNR_Why_noBlade" end
        FX.start(p, DANCE, { n = 0, hp = FX.health(p) })
        return true, "IGUI_RNR_Msg_dance"
    end,
    tick = function(p, e, on)
        local hp = FX.health(p)
        if on.n > 0 and (hp < on.hp - 0.8 or K.nowMs() - (on.at or 0) > J.DANCE.gap) then on.n = 0; FX.num(p, DANCE, 0) end
        on.hp = hp
    end,
    done = function(p) FX.num(p, DANCE, 0) end,
})
FX.onHit(DANCE, function(p, e, z, w, c)
    local on = FX.running(p, DANCE)
    if not on or c.shove or not J.blade(w) then return end
    c.add = c.add + on.n * J.DANCE.step
    on.n, on.at = math.min(J.DANCE.most, on.n + 1), K.nowMs()
    FX.num(p, DANCE, on.n * J.DANCE.step * 100)
end)
FX.saver(DANCE, function(p) local on = FX.running(p, DANCE); return on and on.n * J.DANCE.step or 0 end)

if Events and Events.AddXP then Events.AddXP.Add(function(p, perk, amount) J.onXP(p, perk, amount) end) end
LOG("blades: ready")

return J
