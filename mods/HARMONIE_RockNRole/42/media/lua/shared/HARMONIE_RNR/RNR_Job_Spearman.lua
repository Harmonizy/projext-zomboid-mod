--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 15 Spearman (Spear + Carving)
--
--   Spear Reach      with a spear in hand: how far the nearest zombie is, and
--                    how far the spear reaches (client/RNR_Things.lua)
--   Firm Grip        fighting with a spear uses 10 percent less endurance
--   Counter Thrust   a zombie that comes at you is thrown back (50 of 100) or
--                    down (20 of 100)
--   Keep Distance    a thrust near the spear's full reach: 20 percent more
--                    damage
--   Phalanx          ULTIMATE, 15 seconds: a thrust goes through up to three
--                    in a line, half the endurance
--
-- The number of zombies a swing may hit is the game's own (its hit check in
-- multiplayer watches it): the ones behind get the same damage from us.
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Spearman = K.Spearman or {}
local J = K.Spearman
local ID = "spear_maker."
local GRIP, COUNTER, KEEP, PHALANX = ID .. "firm_grip", ID .. "counter_thrust", ID .. "keep_distance", ID .. "phalanx"
J.SAVE, J.BACK, J.DOWN, J.FAR, J.ADD = 0.10, 50, 20, 0.45, 0.20
J.LEAD = 0.7     -- a zombie walks so many tiles while the spear is on its way: the sign to thrust comes that much earlier
J.LINE = { more = 2, long = 1.6, wide = 0.6, save = 0.50, top = 30000 }
local function spear(w) return FX.weaponIs(w, "SPEAR") end
function J.reach(w) return tonumber(call(w, "getMaxRange")) or 1.2 end

FX.def(ID .. "spear_reach", {})
FX.def(GRIP, {})
FX.saver(GRIP, function(p) return not FX.fast(p) and FX.holds(p, "SPEAR") and J.SAVE or 0 end)

FX.def(COUNTER, {})
FX.onHit(COUNTER, function(p, e, z, w, c)
    if c.shove or not spear(w) or not c.seen or call(z, "isOnFloor") == true then return end
    if FX.faces(z, p) < 0.5 then return end
    c.stagger, c.down = c.stagger + J.BACK, c.down + J.DOWN
end)
FX.def(KEEP, {})
FX.onHit(KEEP, function(p, e, z, w, c)
    if c.shove or not spear(w) or call(z, "isOnFloor") == true then return end
    if FX.dist(p, z) >= J.reach(w) * J.FAR then c.add = c.add + J.ADD end
end)

-- the ones right behind the one that was hit, on the same line
function J.behind(p, z, w)
    local px, py = FX.pos(p)
    local zx, zy = FX.pos(z)
    local dx, dy = zx - px, zy - py
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 0.05 then return {} end
    dx, dy = dx / d, dy / d
    local out = {}
    for _, q in ipairs(FX.zombies(p, J.reach(w) + J.LINE.long)) do
        if q.z ~= z and #out < J.LINE.more then
            local x, y = FX.pos(q.z)
            local along, side = (x - px) * dx + (y - py) * dy, math.abs((x - px) * dy - (y - py) * dx)
            if along >= d - 0.2 and side <= J.LINE.wide then out[#out + 1] = q.z end
        end
    end
    return out
end
FX.def(PHALANX, {
    cd = 300, dur = 15, lack = function(p) return FX.holds(p, "SPEAR") and {} or { { ic = "ic_lance", key = "IGUI_RNR_Need_spear" } } end,
    use = function(p)
        if not FX.holds(p, "SPEAR") then return false, "IGUI_RNR_Why_noSpear" end
        FX.start(p, PHALANX, { from = K.nowMs() })
        return true, "IGUI_RNR_Msg_phalanx"
    end,
})
FX.onHit(PHALANX, function(p, e, z, w, c)
    if c.shove or not spear(w) or not FX.running(p, PHALANX) then return end
    local list = J.behind(p, z, w)
    if #list > 0 then c.line = list end
    -- three at once: the wall holds 2 seconds longer, 30 together at most
    local on = FX.running(p, PHALANX)
    if #list >= 2 and on.from and on.till - on.from < J.LINE.top then
        on.till = math.min(on.from + J.LINE.top, on.till + 2000)
        FX.pushTimes(p, e)
    end
end)
FX.saver(PHALANX, function(p) return FX.running(p, PHALANX) and FX.holds(p, "SPEAR") and J.LINE.save or 0 end)

return J
