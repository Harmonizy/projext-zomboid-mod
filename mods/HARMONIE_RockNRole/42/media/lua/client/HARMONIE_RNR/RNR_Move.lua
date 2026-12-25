--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: this player's own attack and walking speed
--
-- Attack: the game works out one number at the start of every attack
-- (combat speed). We raise it once per attack.
-- Walking: the game moves the body by its animation; there is no number for
-- it. So a share of the way of the last frame is added to the next place.
-- The game looks at walls after that, as it does with its own step.
-- Only this player's own body, in this player's own game.
--============================================================================

require "HARMONIE_RNR/RNR_Slots"
require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local C, FX, call = K.Client, K.FX, K.call
K.Move = K.Move or {}
local MV = K.Move
MV.JUMP = 0.30           -- tiles in one frame: more than that is no step (a door, a teleport)
MV.TOP = 0.60            -- never more than this share

function MV.swing(p)
    local on = call(p, "isAttackStarted") == true
    if on and not MV.was then
        local share = math.min(MV.TOP, FX.sum(FX.SWING, "AttackSpeed", p, call(p, "getPrimaryHandItem")))
        local v = share > 0 and tonumber(call(p, "getCombatSpeed")) or nil
        if v and v > 0 and p.setCombatSpeed then
            call(p, "setCombatSpeed", v * (1 + share))
            K.logOnce("swing", "Move", "an attack %.0f percent faster: %.2f -> %.2f (logged once)", share * 100, v, v * (1 + share))
        end
    end
    MV.was = on
end
function MV.step(p, now)
    if now >= (MV.at or 0) then
        MV.at = now + 200
        MV.share = 0
        if call(p, "getVehicle") == nil and call(p, "isPlayerMoving") == true then MV.share = math.min(MV.TOP, FX.sum(FX.MOVE, "MoveSpeed", p)) end
    end
    local x, y = tonumber(call(p, "getX")), tonumber(call(p, "getY"))
    if not x or not y then return end
    local dx, dy = MV.x and x - MV.x or 0, MV.y and y - MV.y or 0
    MV.x, MV.y = x, y
    local s = MV.share or 0
    if s <= 0 or not p.setNextX or not p.getNextX then return end
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 0.0005 or d > MV.JUMP then return end
    -- the last way already holds what was added then
    local f = s / (1 + s)
    call(p, "setNextX", (tonumber(call(p, "getNextX")) or x) + dx * f)
    call(p, "setNextY", (tonumber(call(p, "getNextY")) or y) + dy * f)
    K.logOnce("step", "Move", "walking %.0f percent faster (logged once)", s * 100)
end
function MV.tick(p)
    if p ~= C.me() or not C.st or call(p, "isDead") == true then return end
    MV.swing(p)
    MV.step(p, K.nowMs())
end
if Events and Events.OnPlayerUpdate then Events.OnPlayerUpdate.Add(function(p) MV.tick(p) end) end

return MV
