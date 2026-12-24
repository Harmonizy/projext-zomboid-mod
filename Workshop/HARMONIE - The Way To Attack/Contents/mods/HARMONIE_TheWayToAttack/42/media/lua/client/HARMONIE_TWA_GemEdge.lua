-- TWA 1.8.1 (owner 2026-12-04): the Ragnarok Damascus edge is a GEM ability
-- now -- a weapon in hand with a Jade gets back that share of each sharpness
-- loss (TWAGemSocket "Edge": Refined 10 ... Pure 50 percent).
-- 1.8.23: SINGLE PLAYER only. In MP the server wears the weapon down, so the
-- share comes back there (TWAWeaponState.edge, once a second) and the client
-- gets the real sharpness; this used to change the client's copy only.
require "HARMONIE_TWA_GemSocket"

local last, cache = {}, {}

local function edgeOf(w)
    local id = w:getID()
    local now = getTimestampMs and getTimestampMs() or 0
    local c = cache[id]
    if c and now - c.t < 1000 then return c.e end
    local e = 0
    if w:hasModData() and w:getModData().TWA_Gems and TWAGemSocket.canUse(w) then
        e = TWAGemSocket.totalBonus(w).Edge or 0
    end
    cache[id] = { t = now, e = e }
    return e
end

-- TWA 1.8.14 (server / client load, 2026-12-11): OnPlayerUpdate fires for
-- EVERY player near you on an MP client; this asked each of them for their
-- weapon every frame (and could have changed a copy of SOMEONE ELSE's
-- weapon here). Only this game's own players now: the list is read once a
-- tick (split screen 0-3), the rest return before any game call.
local mine, mineAt = {}, -1
local ticks = 0
Events.OnTick.Add(function() ticks = ticks + 1 end)
local function isMine(player)
    if mineAt ~= ticks then
        mine = {}
        for i = 0, 3 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p then mine[p] = true end
        end
        mineAt = ticks
    end
    return mine[player] == true
end
local function check(player)
    if isClient() or not player or not isMine(player) or player:isDead() then return end
    local w = player:getPrimaryHandItem()
    if not w or not instanceof(w, "HandWeapon") or not w.getSharpness then return end
    local edge = edgeOf(w)
    if edge <= 0 then return end
    local id = w:getID()
    local sh = w:getSharpness()
    local prev = last[id]
    if prev and sh < prev - 0.00001 and sh > 0 then
        sh = math.min(prev, sh + (prev - sh) * edge)
        w:setSharpness(sh)
    end
    last[id] = sh
end
Events.OnPlayerUpdate.Add(check)
if TWALog then TWALog("GemEdge", "Jade edge: only this game's own players are looked at (perf)") end
