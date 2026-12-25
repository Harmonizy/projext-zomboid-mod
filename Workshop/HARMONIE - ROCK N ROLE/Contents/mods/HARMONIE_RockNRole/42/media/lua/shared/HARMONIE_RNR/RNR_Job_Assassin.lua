--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 22 Assassin (Sneak + Short Blade)
--
--   Blind Spot        the nearest zombie in front: has it noticed you?
--                     (client/RNR_Hud.lua)
--   Silent Blade      a kill with a short blade: the others near that do not
--                     see you lose interest
--   Ambush            30 percent more damage by hand, from behind, to a zombie
--                     that is not after you
--   Quick Recovery    3 seconds after killing one that had not noticed you
--                     with a short blade, you strike 20 percent faster
--   Chain Execution   ULTIMATE, 15 seconds: short blade hits on zombies that
--                     are not after you kill at once, three at most
--============================================================================

require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Assassin = K.Assassin or {}
local J = K.Assassin
local ID = "assassin."
local SILENT, AMBUSH, QUICK, CHAIN = ID .. "silent_blade", ID .. "ambush", ID .. "quick_recovery", ID .. "chain_execution"
J.AMBUSH, J.QUIET = 0.30, 12
J.BEHIND, J.CHAIN = -0.25, 3
J.QUICK = { ms = 3000, share = 0.20 }

FX.def(ID .. "blind_spot", {})
FX.def(SILENT, {})
FX.onKill(SILENT, function(p, e, z, w)
    if FX.weaponIs(w, "SMALL_BLADE") then FX.forget(p, J.QUIET) end
end)
FX.def(AMBUSH, {})
FX.onHit(AMBUSH, function(p, e, z, w, c) if not c.seen and not call(w, "isRanged") and FX.faces(z, p) <= 0 then c.add = c.add + J.AMBUSH end end)

-- ------------------------------------------------------------------ after a kill nobody saw coming
FX.def(QUICK, {})
FX.onHit(QUICK, function(p, e, z, w, c, mem) mem.stealth = not c.seen and FX.weaponIs(w, "SMALL_BLADE") and z or nil end)
FX.onKill(QUICK, function(p, e, z, w, mem)
    if mem.stealth ~= z then return end
    mem.stealth, mem.quick = nil, K.nowMs() + J.QUICK.ms
    FX.num(p, QUICK, 1)
end)
FX.eachSecond(QUICK, function(p, e, mem) if mem.quick and K.nowMs() > mem.quick then mem.quick = nil; FX.num(p, QUICK, 0) end end)
FX.SWING[QUICK] = function() return K.Hud and (K.Hud.num[QUICK] or 0) > 0 and J.QUICK.share or 0 end

-- ------------------------------------------------------------------ chain
FX.def(CHAIN, {
    cd = 300, dur = 15, lack = function(p) return FX.holds(p, "SMALL_BLADE") and {} or { { ic = "ic_knife", key = "IGUI_RNR_Need_shortblade" } } end,
    use = function(p, e)
        if not FX.holds(p, "SMALL_BLADE") then return false, "IGUI_RNR_Why_noShortBlade" end
        FX.start(p, CHAIN, { left = J.CHAIN })
        FX.num(p, CHAIN, J.CHAIN)
        return true, "IGUI_RNR_Msg_chain", tostring(J.CHAIN)
    end,
    done = function(p) FX.num(p, CHAIN, 0) end,
})
FX.onHit(CHAIN, function(p, e, z, w, c)
    local on = FX.running(p, CHAIN)
    if not on or c.seen or c.shove or not FX.weaponIs(w, "SMALL_BLADE") then return end
    c.kill = true
    on.left = on.left - 1
    FX.num(p, CHAIN, on.left)
    if on.left <= 0 then FX.stop(p, CHAIN); FX.pushTimes(p, e) end
end)

return J
