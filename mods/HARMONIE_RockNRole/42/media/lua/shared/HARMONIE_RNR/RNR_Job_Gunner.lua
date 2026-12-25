--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 05 Gunner (Reloading + Aiming)
--
--   Weapon Familiarity  the gun in hand on the screen: ready or not, rounds,
--                       condition (client/RNR_Hud.lua)
--   Steady Hands        full aim in 15 percent less time    (client/RNR_Gun.lua)
--   Recoil Control      the gun is back on target 20 percent sooner (same)
--   Trigger Discipline  standing still and aiming: one shot in ten does
--                       double damage
--   Deadeye             10 seconds: 60 percent less recoil, aim in half the
--                       time; costs endurance every second, ends when it is out
--============================================================================

require "HARMONIE_RNR/RNR_Job_Assault"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Gunner = K.Gunner or {}
local J = K.Gunner
local ID = "gunner."
local STEADY, RECOIL, TRIGGER, EYE = ID .. "steady_hands", ID .. "recoil_control", ID .. "trigger_discipline", ID .. "deadeye"
J.CHANCE, J.DRAIN, J.LOW = 10, 0.02, 0.10
FX.GUN[STEADY] = { aim = 0.15 }
FX.GUN[RECOIL] = { recoil = 0.20 }
FX.GUN[EYE] = { aim = 0.50, recoil = 0.60, run = true }

FX.def(ID .. "weapon_familiarity", {})
FX.def(STEADY, {})
FX.def(RECOIL, {})
FX.def(TRIGGER, {})
-- a double hit now and then: its average (the chance) is what the limit counts
FX.onHit(TRIGGER, function(p, e, z, w, c)
    if call(w, "isRanged") and call(p, "isAiming") and not call(p, "isPlayerMoving") and FX.rand(100) < math.min(J.CHANCE, K.cap("Damage") * 100) then c.luck = (c.luck or 0) + 1 end
end)
FX.def(EYE, {
    cd = 240, dur = 10,
    use = function(p)
        if not FX.gun(p) then return false, "IGUI_RNR_Why_noGun" end
        if (FX.stat(p, "ENDURANCE") or 1) < J.LOW + 0.10 then return false, "IGUI_RNR_Why_tired" end
        FX.start(p, EYE)
        return true, "IGUI_RNR_Msg_deadeye"
    end,
    tick = function(p, e)
        FX.stats(p, { ENDURANCE = -J.DRAIN })
        if (FX.stat(p, "ENDURANCE") or 1) < J.LOW then
            FX.stop(p, EYE)
            FX.tell(p, "IGUI_RNR_Msg_deadeyeOut", nil, nil, true)
            FX.pushTimes(p, e)
        end
    end,
})

return J
