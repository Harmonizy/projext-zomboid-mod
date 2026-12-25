--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 22 Assassin (Sneak + Short Blade)
--
--   Blind Spot        the nearest zombie in front: has it noticed you?
--                     (client/RNR_Hud.lua)
--   Silent Blade      a kill with a short blade: the others near that do not
--                     see you lose interest
--   Ambush            50 percent more damage by hand to a zombie that is not
--                     after you
--   Silent Takedown   behind a zombie, short blade in hand: a small timing
--                     game; a hit kills, a miss wakes it
--   Chain Execution   15 seconds: short blade hits on zombies that are not
--                     after you kill, five at most; takedowns have no cooldown
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Assassin = K.Assassin or {}
local J = K.Assassin
local function LOG(fmt, ...) K.log("Assassin", fmt, ...) end
local ID = "assassin."
local SILENT, AMBUSH, DOWN, CHAIN = ID .. "silent_blade", ID .. "ambush", ID .. "silent_takedown", ID .. "chain_execution"
J.AMBUSH, J.QUIET = 0.30, 12
J.REACH, J.BEHIND = 1.9, -0.25
J.GAME_MS, J.WAIT_MS = 3500, 6000
J.CHAIN = 5

FX.def(ID .. "blind_spot", {})
FX.def(SILENT, {})
FX.onKill(SILENT, function(p, e, z, w)
    if FX.weaponIs(w, "SMALL_BLADE") then FX.forget(p, J.QUIET) end
end)
FX.def(AMBUSH, {})
FX.onHit(AMBUSH, function(p, e, z, w, c) if not c.seen and not call(w, "isRanged") then c.add = c.add + J.AMBUSH end end)

-- ------------------------------------------------------------------ takedown
-- the nearest zombie whose back is turned -> zombie | nil, reason
function J.target(p)
    if not FX.holds(p, "SMALL_BLADE") then return nil, "IGUI_RNR_Why_noShortBlade" end
    local why = "IGUI_RNR_Why_noBack"
    for _, q in ipairs(FX.zombies(p, J.REACH)) do
        if q.front > 0.2 and not call(q.z, "isCrawling") then
            if FX.hunts(q.z, p) then why = "IGUI_RNR_Why_sawYou"
            elseif FX.faces(q.z, p) < J.BEHIND then return q.z end
        end
    end
    return nil, why
end
FX.def(DOWN, {
    cd = 45,
    use = function(p)
        local mem = FX.memOf(p)
        local z, why = J.target(p)
        if not z then return false, why end
        mem.take = { z = z, at = K.nowMs(), till = K.nowMs() + J.WAIT_MS }
        K.toClient(p, "takedown", { ms = J.GAME_MS, wide = FX.running(p, CHAIN) and 0.34 or 0.24 })
        return nil
    end,
})
S.H.takedown = function(p, e, args)
    local mem = FX.memOf(p)
    local t = mem.take
    mem.take = nil
    if not t or not K.has(p, DOWN) then return end
    local chain = FX.running(p, CHAIN)
    if not chain then FX.startCd(e, DOWN) end
    local near = not call(t.z, "isDead") and FX.dist(p, t.z) <= J.REACH + 0.8 and K.nowMs() <= t.till
    if args.ok == true and K.nowMs() - t.at >= 250 and near then
        mem.lastW = call(p, "getPrimaryHandItem")
        FX.zeds(p, { { z = t.z, kill = true } })
        FX.xp(p, "SmallBlade", 8)
        FX.xp(p, "Sneak", 8)
        LOG("%s: silent takedown", K.nameOf(p))
        FX.tell(p, "IGUI_RNR_Msg_takedown")
    else
        if near and t.z.setTarget then call(t.z, "setTarget", p) end
        if addSound then
            local x, y, z = FX.pos(p)
            pcall(addSound, p, math.floor(x), math.floor(y), z, 8, 1)
        end
        LOG("%s: silent takedown missed", K.nameOf(p))
        FX.tell(p, "IGUI_RNR_Msg_takedownMiss", nil, nil, true)
    end
    FX.pushTimes(p, e)
end

-- ------------------------------------------------------------------ chain
FX.def(CHAIN, {
    cd = 300, dur = 15,
    use = function(p, e)
        if not FX.holds(p, "SMALL_BLADE") then return false, "IGUI_RNR_Why_noShortBlade" end
        FX.start(p, CHAIN, { left = J.CHAIN })
        if e.cd then e.cd[DOWN] = nil end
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
