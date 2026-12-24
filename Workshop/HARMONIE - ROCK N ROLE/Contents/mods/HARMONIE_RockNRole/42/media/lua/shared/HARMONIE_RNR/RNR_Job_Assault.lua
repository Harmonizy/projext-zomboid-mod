--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 04 Assault (Nimble + Reloading)
--
--   Magazine Awareness  the magazines for the gun in hand and their rounds on
--                       the screen (client/RNR_Hud.lua)
--   Combat Reload       everything about reloading takes 15 percent less time
--   Tactical Reload     the fullest magazine goes in, the old one stays with
--                       its rounds, 50 percent faster this once
--   Mobile Assault      moving spoils the aim half as much (client/RNR_Gun.lua)
--   Breach & Clear      12 seconds: weapon in hand in 40 percent less time,
--                       reload in 35 percent less, moving does not spoil the aim
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Assault = K.Assault or {}
local J = K.Assault
local ID = "assault."
local RELOAD, TACT, MOBILE, BREACH = ID .. "combat_reload", ID .. "tactical_reload", ID .. "mobile_assault", ID .. "breach_and_clear"
-- what a gun ability takes off, as a share: read by this player's own game
-- run = only while the ability is on
FX.GUN = FX.GUN or {}
FX.GUN[MOBILE] = { move = 0.5 }
FX.GUN[BREACH] = { move = 1, run = true }

FX.def(ID .. "magazine_awareness", {})
FX.def(RELOAD, {})
FX.hand("reload", RELOAD, function() return 1 / 0.85 end)
FX.def(MOBILE, {})
FX.def(TACT, {
    cd = 30, dur = 10, hideDur = true,
    use = function(p)
        local gun = FX.gun(p)
        if not gun then return false, "IGUI_RNR_Why_noGun" end
        if not call(gun, "getMagazineType") then return false, "IGUI_RNR_Why_noMagGun" end
        local mag = call(gun, "getBestMagazine", p)
        local n = mag and tonumber(call(mag, "getCurrentAmmoCount")) or 0
        if n <= 0 then return false, "IGUI_RNR_Why_noMag" end
        if call(gun, "isContainsClip") and n <= (tonumber(call(gun, "getCurrentAmmoCount")) or 0) then return false, "IGUI_RNR_Why_magFull" end
        FX.start(p, TACT)
        K.toClient(p, "tactical", {})
        return true, "IGUI_RNR_Msg_tactical", tostring(n)
    end,
})
FX.hand("reload", TACT, function(p) return K.runs(p, TACT) and 1.5 or 1 end)
FX.def(BREACH, {
    cd = 240, dur = 12,
    use = function(p) FX.start(p, BREACH); return true, "IGUI_RNR_Msg_breach" end,
})
FX.hand("reload", BREACH, function(p) return K.runs(p, BREACH) and 1 / 0.65 or 1 end)
FX.hand("equip", BREACH, function(p) return K.runs(p, BREACH) and 1 / 0.60 or 1 end)

return J
