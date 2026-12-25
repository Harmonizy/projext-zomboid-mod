--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 23 Swordsman (Short Blade + Long Blade)
--
--   Blade Knowledge  right-click a blade: damage, speed, reach, wear
--                    (client/RNR_Look.lua)
--   Wrist Control    fighting with a blade uses 10 percent less endurance
--   Flowing Cuts     every blade hit in a row: 3 percent faster, up to 12
--   Blade Rhythm     after four hits in a row the next one does 30 percent
--                    more damage
--   Blade Dance      ULTIMATE, 12 seconds: 30 percent faster, half the
--                    endurance; each hit adds a second, up to 25 together
--
-- In a row = less than four seconds between two hits on zombies.
-- The speed is set by this player's own game (client/RNR_Move.lua).
--============================================================================

require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Blade = K.Blade or {}
local J = K.Blade
local ID = "blade_instructor."
local WRIST, FLOW, RHYTHM, DANCE = ID .. "wrist_control", ID .. "flowing_cuts", ID .. "blade_rhythm", ID .. "blade_dance"
J.SAVE, J.GAP, J.STEP, J.MOST = 0.10, 4000, 0.03, 4
J.RHYTHM = { need = 4, add = 0.30 }
J.DANCE = { speed = 0.30, save = 0.50, more = 1000, top = 25000 }
function J.blade(w) return FX.weaponIs(w, "SMALL_BLADE") or FX.weaponIs(w, "LONG_BLADE") end
local function held(p) return J.blade(call(p, "getPrimaryHandItem")) end

FX.def(ID .. "blade_knowledge", {})
FX.def(WRIST, {})
FX.saver(WRIST, function(p) return not FX.fast(p) and held(p) and J.SAVE or 0 end)

-- ------------------------------------------------------------------ hits in a row: each ability keeps its own count
local function row(mem, key, c, w)
    if c.shove or not J.blade(w) then return nil end
    local q = mem[key]
    if not q or K.nowMs() - q.at > J.GAP then q = { n = 0 }; mem[key] = q end
    q.at = K.nowMs()
    return q
end
FX.def(FLOW, {})
FX.onHit(FLOW, function(p, e, z, w, c, mem)
    local q = row(mem, "flow", c, w)
    if not q then return end
    q.n = math.min(J.MOST, q.n + 1)
    FX.num(p, FLOW, q.n * J.STEP * 100)
end)
FX.eachSecond(FLOW, function(p, e, mem)
    if mem.flow and K.nowMs() - mem.flow.at > J.GAP then mem.flow = nil; FX.num(p, FLOW, 0) end
end)
FX.SWING[FLOW] = function(p, w) return K.Hud and J.blade(w) and (K.Hud.num[FLOW] or 0) / 100 or 0 end

FX.def(RHYTHM, {})
FX.onHit(RHYTHM, function(p, e, z, w, c, mem)
    local q = row(mem, "beat", c, w)
    if not q then return end
    if q.n >= J.RHYTHM.need then
        c.add = c.add + J.RHYTHM.add
        q.n = 0
    else q.n = q.n + 1 end
    FX.num(p, RHYTHM, q.n >= J.RHYTHM.need and 1 or 0)
end)
FX.eachSecond(RHYTHM, function(p, e, mem)
    if mem.beat and K.nowMs() - mem.beat.at > J.GAP then mem.beat = nil; FX.num(p, RHYTHM, 0) end
end)

-- ------------------------------------------------------------------ dance
FX.def(DANCE, {
    cd = 300, dur = 12, lack = function(p) return held(p) and {} or { { ic = "ic_sword", key = "IGUI_RNR_Need_blade" } } end,
    use = function(p)
        if not held(p) then return false, "IGUI_RNR_Why_noBlade" end
        FX.start(p, DANCE, { from = K.nowMs() })
        return true, "IGUI_RNR_Msg_dance"
    end,
})
FX.onHit(DANCE, function(p, e, z, w, c)
    local on = FX.running(p, DANCE)
    if not on or c.shove or not J.blade(w) then return end
    local till = math.min(on.from + J.DANCE.top, on.till + J.DANCE.more)
    if till > on.till then on.till = till; FX.pushTimes(p, e) end
end)
FX.saver(DANCE, function(p) return FX.running(p, DANCE) and held(p) and J.DANCE.save or 0 end)
FX.SWING[DANCE] = function(p, w) return K.runs(p, DANCE) and J.blade(w) and J.DANCE.speed or 0 end

return J
