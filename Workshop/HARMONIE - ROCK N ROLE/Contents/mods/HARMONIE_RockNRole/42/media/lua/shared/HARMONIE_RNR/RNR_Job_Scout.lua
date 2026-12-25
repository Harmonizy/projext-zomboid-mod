--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 21 Scout (Lightfoot + Sneak)
--
--   Noise Awareness  how far your steps are heard, in tiles, on the screen
--                    (client/RNR_Hud.lua, the game's own calculation)
--   Soft Step        the game's trait Graceful while you walk or sneak
--   Low Profile      the game's trait Inconspicuous while you sneak
--   Recon Report     the zombies you see right now, on your own map
--   Ghost Route      30 seconds: both traits, and every second zombies that
--                    lost sight of you lose interest; running or a hit ends it
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Scout = K.Scout or {}
local J = K.Scout
local function LOG(fmt, ...) K.log("Scout", fmt, ...) end
local ID = "scout."
local SOFT, RECON, LOW, GHOST = ID .. "soft_step", ID .. "recon_report", ID .. "low_profile", ID .. "ghost_route"
J.RANGE, J.MOST = 45, 60
J.GHOST_RANGE = 30

FX.def(ID .. "noise_awareness", {})
FX.def(SOFT, {})
FX.trait(SOFT, "GRACEFUL", function(p) return call(p, "isPlayerMoving") == true and not FX.fast(p) and FX.onFoot(p) end)
FX.def(LOW, {})
FX.trait(LOW, "INCONSPICUOUS", function(p) return call(p, "isSneaking") == true end)

-- ------------------------------------------------------------------ report: only this player's game knows what it sees
FX.def(RECON, {
    cd = 60,
    use = function(p)
        FX.memOf(p).recon = K.nowMs() + 5000
        K.toClient(p, "recon", { range = J.RANGE, most = J.MOST })
        return nil
    end,
})
S.H.recon = function(p, e, args)
    local mem = FX.memOf(p)
    if not mem.recon or K.nowMs() > mem.recon or not K.has(p, RECON) then return end
    mem.recon = nil
    local px, py = FX.pos(p)
    local z = {}
    for _, q in ipairs(type(args.list) == "table" and args.list or {}) do
        local x, y = tonumber(q[1]), tonumber(q[2])
        if x and y and #z < J.MOST and math.abs(x - px) <= J.RANGE + 5 and math.abs(y - py) <= J.RANGE + 5 then z[#z + 1] = { math.floor(x), math.floor(y) } end
    end
    if #z == 0 then return FX.tell(p, "IGUI_RNR_Why_seeNone", nil, nil, true) end
    e.marks = e.marks or {}
    e.marks.z, e.marks.zh = z, K.worldHours()
    FX.startCd(e, RECON)
    FX.did(p, RECON)
    LOG("%s: recon report, %d zombie(s)", K.nameOf(p), #z)
    FX.tell(p, "IGUI_RNR_Msg_recon", tostring(#z))
    K.toClient(p, "marks", FX.marksOf(p, e))
    FX.pushTimes(p, e)
end

-- ------------------------------------------------------------------ ghost
function J.over(p, e, key)
    FX.stop(p, GHOST)
    FX.tell(p, key, nil, nil, true)
    FX.pushTimes(p, e)
end
FX.def(GHOST, {
    cd = 600, dur = 30,
    use = function(p)
        if FX.fast(p) or not FX.onFoot(p) then return false, "IGUI_RNR_Why_running2" end
        FX.start(p, GHOST)
        return true, "IGUI_RNR_Msg_ghost", tostring(FX.forget(p, J.GHOST_RANGE))
    end,
    tick = function(p, e)
        if FX.fast(p) or not FX.onFoot(p) then return J.over(p, e, "IGUI_RNR_Msg_ghostRun") end
        FX.forget(p, J.GHOST_RANGE)
    end,
})
local function ghost(p) return FX.running(p, GHOST) ~= nil end
FX.trait(GHOST, "GRACEFUL", ghost)
FX.trait(GHOST, "INCONSPICUOUS", ghost)
FX.onHit(GHOST, function(p, e) if ghost(p) then J.over(p, e, "IGUI_RNR_Msg_ghostHit") end end)

return J
