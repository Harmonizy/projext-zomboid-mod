--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.5.0: the ways out in the world (client)
--
-- A green ring on the ground and the game's arrow towards the nearest way
-- out while in an area. Right-click there -> return to the colony (the same
-- as the button of the Map page; the server checks the place again).
--============================================================================

require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C, call = K.Client, K.call
K.Exit = K.Exit or {}
local X = K.Exit

-- -> the area we are in, its nearest way out, tiles to go
function X.now()
    local me, p = C.st and C.st.me, C.me()
    if not me or me.dir ~= "out" or (me.stage ~= "in" and me.stage ~= "guard") or C.load or not p or call(p, "isDead") then return nil end
    local a = C.area(me.area)
    if not a then return nil end
    local e, far = K.nearExit(a, p:getX(), p:getY(), p:getZ())
    -- on another floor of a bunker: there are ways out, but none here
    if far >= 99999 and #(a.exits or {}) > 0 then return a, false, far end
    return a, e, far
end
function X.clear()
    if X.ring then call(X.ring, "remove"); X.ring = nil end
    if X.arrow then call(X.arrow, "remove"); X.arrow = nil end
    X.key = nil
end
function X.tick()
    local now = K.nowMs()
    if now - (X.at or 0) < 1000 then return end
    X.at = now
    local _, e = X.now()
    local key = e and e.x .. ":" .. e.y or nil
    if key ~= X.key then X.clear(); X.key = key end
    if not e or not getWorldMarkers then return end
    local wm = getWorldMarkers()
    if not X.arrow then X.arrow = call(wm, "addPlayerHomingPoint", C.me(), e.x, e.y, 0.52, 0.86, 0.46, 0.8) end
    local sq = K.Zombies.square(e.x, e.y, e.z or 0)
    -- the ring goes with its square when that is unloaded: made again when we come back
    if not sq then
        if X.ring then call(X.ring, "remove"); X.ring = nil end
    elseif not X.ring then X.ring = call(wm, "addGridSquareMarker", sq, 0.52, 0.86, 0.46, true, K.EXIT_REACH) end
end
function X.menu(player, context, objects, test)
    if test or (tonumber(player) or 0) ~= 0 then return end
    local a, e, far = X.now()
    if not a or e == false or (e and far > K.EXIT_REACH) then return end
    context:addOption(K.T("IGUI_TWID_GoHome"), nil, function() C.send("home") end)
end
if Events then
    if Events.OnTick then Events.OnTick.Add(function() X.tick() end) end
    if Events.OnFillWorldObjectContextMenu then
        local ours = HARMONIE_Ours or function(f) return f end
        Events.OnFillWorldObjectContextMenu.Add(ours(function(...) return X.menu(...) end, "TWID"))
    end
end

return X
