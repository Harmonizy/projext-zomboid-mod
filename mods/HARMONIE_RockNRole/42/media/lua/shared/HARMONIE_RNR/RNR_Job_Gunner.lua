--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 05 Gunner (Reloading + Aiming)
--
--   Ballistics Check  how far this gun shoots best, and whether the nearest
--                     zombie in front is inside that (client/RNR_Hud.lua)
--   Steady Hands      full aim in 10 percent less time    (client/RNR_Gun.lua)
--   Recoil Control    the gun is back on target 15 percent sooner (same)
--   Battle Hardened   panic spoils the aim 30 percent less: with a gun aimed,
--                     30 percent of new panic goes away again
--   Deadeye           ULTIMATE, 12 seconds: 70 percent less recoil, aim in
--                     half the time
--============================================================================

require "HARMONIE_RNR/RNR_Job_Assault"
require "HARMONIE_RNR/RNR_Job_Guard"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Gunner = K.Gunner or {}
local J = K.Gunner
local ID = "gunner."
local STEADY, RECOIL, HARD, EYE = ID .. "steady_hands", ID .. "recoil_control", ID .. "battle_hardened", ID .. "deadeye"
J.CALM = 0.30
FX.GUN[STEADY] = { aim = 0.10 }
FX.GUN[RECOIL] = { recoil = 0.15 }
FX.GUN[EYE] = { aim = 0.50, recoil = 0.70, run = true }

FX.def(ID .. "ballistics_check", {})
FX.def(STEADY, {})
FX.def(RECOIL, {})
FX.def(HARD, {})
FX.eachSecond(HARD, function(p, e, mem)
    FX.calmer(p, mem, "gunPanic", J.CALM, function() return FX.gun(p) ~= nil and call(p, "isAiming") == true end)
end)
-- the reach of a gun in tiles, for this shooter: best from, best to
function J.reach(p, gun)
    local far = tonumber(call(gun, "getMaxRange", p)) or tonumber(call(gun, "getMaxRange")) or 0
    local near = tonumber(call(gun, "getMinRangeRanged")) or 0
    return near, far
end
FX.def(EYE, {
    cd = 180, dur = 12, lack = function(p) return FX.gun(p) and {} or { { ic = "ic_aim", key = "IGUI_RNR_Need_gun" } } end,
    use = function(p)
        if not FX.gun(p) then return false, "IGUI_RNR_Why_noGun" end
        FX.start(p, EYE)
        return true, "IGUI_RNR_Msg_deadeye"
    end,
})

return J
