--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 03 Security Guard (Short Blunt + Nimble)
--
--   Alertness      a zombie coming up behind you (client/RNR_Hud.lua)
--   Brace          shoving uses 15 percent less endurance
--   Intercept      with a short blunt weapon in hand a shove throws a zombie
--                  down 20 percent more often
--   Composure      three or more zombies near: panic rises 30 percent slower
--   Hold the Line  ULTIMATE, 20 seconds: a shove throws down 75 percent more
--                  often and pushes up to three zombies at once
--
-- The force of a shove is a fixed thing inside the game; how often the
-- zombie falls is what a mod can change.
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Guard = K.Guard or {}
local J = K.Guard
local ID = "security_guard."
local BRACE, STOP, CALM, LINE = ID .. "brace", ID .. "intercept", ID .. "composure", ID .. "hold_the_line"
J.SAVE, J.FALL, J.SHOVE_MS = 0.15, 20, 1500
J.CALM = { range = 8, need = 3, share = 0.30 }
J.LINE = { fall = 75, range = 2.2, front = 0.3, more = 2 }
J.WATCH = { range = 8, behind = -0.25 }     -- Alertness: tiles, and how far behind (front = 1, back = -1)

FX.def(ID .. "alertness", {})
FX.def(BRACE, {})
FX.saver(BRACE, function(p, e, mem)
    return (call(p, "isDoShove") == true or K.nowMs() - (mem.shoveAt or 0) < J.SHOVE_MS) and J.SAVE or 0
end)
FX.def(STOP, {})
FX.onShove(STOP, function(p) return FX.holds(p, "SMALL_BLUNT") and J.FALL or 0 end)

-- a part of the panic that came since the last look goes away again (also: Gunner, Field Medic)
function FX.calmer(p, mem, key, share, when)
    local v = FX.stat(p, "PANIC")
    if not v then return end
    local was = mem[key]
    if was and v > was and when() then
        FX.stats(p, { PANIC = -(v - was) * share })
        v = FX.stat(p, "PANIC") or v
    end
    mem[key] = v
end
FX.def(CALM, {})
FX.eachSecond(CALM, function(p, e, mem)
    FX.calmer(p, mem, "guardPanic", J.CALM.share, function() return #FX.zombies(p, J.CALM.range) >= J.CALM.need end)
end)

FX.def(LINE, {
    cd = 300, dur = 20,
    use = function(p) FX.start(p, LINE); return true, "IGUI_RNR_Msg_line" end,
})
FX.onShove(LINE, function(p, e, mem, z)
    if not FX.running(p, LINE) then return 0 end
    -- one shove, up to two more zombies in front of you
    if K.nowMs() - (mem.lineAt or 0) > 400 then
        mem.lineAt = K.nowMs()
        local more = {}
        for _, q in ipairs(FX.zombies(p, J.LINE.range)) do
            if q.z ~= z and q.front >= J.LINE.front and #more < J.LINE.more then
                more[#more + 1] = { z = q.z, down = FX.rand(100) < J.LINE.fall or nil, back = true }
            end
        end
        if #more > 0 then FX.zeds(p, more) end
    end
    return J.LINE.fall
end)

return J
