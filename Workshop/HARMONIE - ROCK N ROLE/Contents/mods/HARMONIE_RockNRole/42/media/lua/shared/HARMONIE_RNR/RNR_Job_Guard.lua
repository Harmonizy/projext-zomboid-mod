--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 03 Security Guard (Short Blunt + Nimble)
--
--   Alertness         a zombie comes closer behind you: a warning on the
--                     screen (client/RNR_Hud.lua); nothing between you and it
--   Baton Training    15 percent of the endurance comes back with a short
--                     blunt weapon in hand (not while running)
--   Defensive Stance  one minute: a shove makes a zombie fall 25 percent more
--                     often; everything costs 20 percent more endurance
--   Crowd Control     a short blunt hit staggers 25 percent more often
--   Hold the Line     15 seconds: 60 percent more falls, 40 percent of the
--                     endurance comes back, less panic
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local FX = K.FX
K.Guard = K.Guard or {}
local J = K.Guard
local ID = "security_guard."
local BATON, STANCE, CROWD, LINE = ID .. "baton_training", ID .. "defensive_stance", ID .. "crowd_control", ID .. "hold_the_line"
J.SAVE, J.STAGGER = 0.15, 25
J.STANCE = { fall = 25, cost = -0.20 }
J.LINE = { fall = 60, save = 0.40, calm = 40 }
J.WATCH = { range = 8, behind = -0.25 }     -- Alertness: tiles, and how far behind (front = 1, back = -1)

FX.def(ID .. "alertness", {})
FX.def(BATON, {})
FX.saver(BATON, function(p) return not FX.fast(p) and FX.holds(p, "SMALL_BLUNT") and J.SAVE or 0 end)
FX.def(CROWD, {})
FX.onHit(CROWD, function(p, e, z, w, c) if FX.weaponIs(w, "SMALL_BLUNT") then c.stagger = c.stagger + J.STAGGER end end)

FX.def(STANCE, {
    cd = 90, dur = 60,
    use = function(p) FX.start(p, STANCE); return true, "IGUI_RNR_Msg_stance" end,
})
FX.onShove(STANCE, function(p) return FX.running(p, STANCE) and J.STANCE.fall or 0 end)
FX.saver(STANCE, function(p) return FX.running(p, STANCE) and J.STANCE.cost or 0 end)

FX.def(LINE, {
    cd = 240, dur = 15,
    use = function(p)
        FX.start(p, LINE)
        FX.stats(p, { PANIC = -J.LINE.calm })
        return true, "IGUI_RNR_Msg_line"
    end,
})
FX.onShove(LINE, function(p) return FX.running(p, LINE) and J.LINE.fall or 0 end)
FX.saver(LINE, function(p) return FX.running(p, LINE) and J.LINE.save or 0 end)

return J
