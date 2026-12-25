--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 04 Assault Trooper (Nimble + Reloading)
--
--   Magazine Awareness  the magazines for the gun in hand and their rounds on
--                       the screen (client/RNR_Hud.lua)
--   Combat Reload       everything about reloading takes 15 percent less time
--   Tactical Movement   you walk 10 percent faster while you reload
--   Danger Zone         walking while aiming 15 percent faster, a jammed gun is
--                       cleared 20 percent faster
--   Breach & Clear      ULTIMATE, 15 seconds: walking while aiming 40 percent
--                       faster, reloading in half the time, a jam cleared 75
--                       percent faster
--============================================================================

require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Assault = K.Assault or {}
local J = K.Assault
local ID = "assault."
local RELOAD, MOVE, DANGER, BREACH = ID .. "combat_reload", ID .. "tactical_movement", ID .. "danger_zone", ID .. "breach_and_clear"
J.WALK, J.AIM, J.RUSH = 0.10, 0.15, 0.40
J.RELOAD, J.JAM, J.RUSH_RELOAD, J.RUSH_JAM = 0.15, 0.20, 0.50, 0.75
-- what a gun ability takes off, as a share: read by this player's own game
-- run = only while the ability is on, when = fn(p)
FX.GUN = FX.GUN or {}

FX.def(ID .. "magazine_awareness", {})
FX.def(RELOAD, {})
FX.hand("reload", RELOAD, function() return 1 / (1 - J.RELOAD) end)
-- the game's own words for hands busy with a gun
function J.busy(p)
    for _, v in ipairs({ "isLoading", "isUnloading", "isRacking" }) do
        if call(p, "getVariableBoolean", v) == true then return true end
    end
    return false
end
local function aiming(p) return call(p, "isAiming") == true end
FX.def(MOVE, {})
FX.MOVE[MOVE] = function(p) return J.busy(p) and J.WALK or 0 end
FX.def(DANGER, {})
FX.MOVE[DANGER] = function(p) return aiming(p) and J.AIM or 0 end
FX.hand("rack", DANGER, function() return 1 + J.JAM end)
FX.def(BREACH, {
    cd = 300, dur = 15,
    use = function(p) FX.start(p, BREACH); return true, "IGUI_RNR_Msg_breach" end,
})
FX.MOVE[BREACH] = function(p) return K.runs(p, BREACH) and aiming(p) and J.RUSH or 0 end
FX.hand("reload", BREACH, function(p) return K.runs(p, BREACH) and 1 / (1 - J.RUSH_RELOAD) or 1 end)
FX.hand("rack", BREACH, function(p) return K.runs(p, BREACH) and 1 + J.RUSH_JAM or 1 end)

return J
