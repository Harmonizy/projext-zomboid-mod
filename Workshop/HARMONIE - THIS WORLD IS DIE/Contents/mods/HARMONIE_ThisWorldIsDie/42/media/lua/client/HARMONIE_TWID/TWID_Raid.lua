--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.5.0: the bunker as the player sees it (client)
--
-- Light in the rooms, rings at the hatches and the machine, the right-click
-- entries and the lines of the display. What really happens is decided by
-- the server (TWID_Bunker).
--============================================================================

require "HARMONIE_TWID/TWID_Client"
require "HARMONIE_TWID/TWID_Bunker"
local K = HARMONIE_TWID
local C, call, B = K.Client, K.call, K.Bunker
K.Raid = K.Raid or {}
local R = K.Raid
local T = K.T
local function LOG(fmt, ...) K.log("Raid", fmt, ...) end

-- -> the bunker around this player, the floor, the area
function R.now()
    local st, p = C.st, C.me()
    if not st or not p or C.load then return nil end
    for _, a in ipairs(st.areas or {}) do
        local b = a.bk
        if b and b.built and b.f and B.within(b, p:getX(), p:getY(), p:getZ()) then
            local i = B.floorOf(b, p:getZ())
            if b.f[i] then return b, i, a end
        end
    end
    return nil
end
-- what there is to go to on this floor
function R.points(b, i)
    local l = {}
    local x, y, z
    if i < b.n then x, y, z = B.spot(b, i, "down"); l[#l + 1] = { id = "down", x = x, y = y, z = z, c = { 0.45, 0.70, 1 } }
    elseif not b.done then x, y, z = B.spot(b, i, "down"); l[#l + 1] = { id = "core", x = x, y = y, z = z, c = { 1, 0.36, 0.28 } } end
    if i > 1 then x, y, z = B.spot(b, i, "up"); l[#l + 1] = { id = "up", x = x, y = y, z = z, c = { 0.90, 0.90, 0.80 } } end
    return l
end
function R.clear()
    for _, m in ipairs(R.rings or {}) do call(m, "remove") end
    local cell = getCell and getCell()
    for _, l in ipairs(R.lamps or {}) do if cell then call(cell, "removeLamppost", l) end end
    R.rings, R.lamps, R.key = nil, nil, nil
end
-- every fourth room stays dark, the same ones for everybody; never the way in and down
function R.dark(f, i, n)
    if n == f.from or n == f.to then return false end
    local s = f.xs[1] + f.ys[2] + n * 5 + i * 3
    return s - math.floor(s / 4) * 4 == 0
end
function R.tick()
    local now = K.nowMs()
    if now - (R.at or 0) < 700 then return end
    R.at = now
    local b, i = R.now()
    local key = b and b.x .. ":" .. b.y .. ":" .. b.z .. ":" .. i .. ":" .. tostring(b.done) or nil
    if key ~= R.key then R.clear(); R.key = key end
    if not b then return end
    local z = b.z - i + 1
    if not R.lamps and K.Zombies.square(b.x + 20, b.y + 20, z) then
        R.lamps, R.rings = {}, {}
        local f, cell = b.f[i], getCell()
        for n = 1, 9 do
            if not R.dark(f, i, n) then
                local x, y = B.middle(f, n)
                local r, g, bl = 0.85, 0.92, 1.0
                if i == b.n and not b.done then r, g, bl = 1.0, 0.62, 0.45 end
                local l = call(cell, "addLamppost", b.x + x, b.y + y, z, r, g, bl, 9)
                if l then R.lamps[#R.lamps + 1] = l end
            end
        end
        for _, q in ipairs(R.points(b, i)) do
            local sq = K.Zombies.square(q.x, q.y, q.z)
            local m = sq and getWorldMarkers and call(getWorldMarkers(), "addGridSquareMarker", sq, q.c[1], q.c[2], q.c[3], true, 1.5)
            if m then R.rings[#R.rings + 1] = m end
        end
        LOG("floor %d: %d light(s), %d ring(s)", i, #R.lamps, #R.rings)
    end
    -- the rooms of the game are known on each machine by itself; the squares forget theirs when the ground is loaded again
    if now - (R.roomAt or 0) > 5000 then
        R.roomAt = now
        local sq = K.Zombies.square(b.x + 20, b.y + 20, z)
        local def = sq and call(sq, "getRoomDef")
        if sq and (not def or call(def, "getName") ~= B.ROOM) then B.rooms(b, i) end
    end
end
R.TEXT = { down = "IGUI_TWID_Bk_huddown", core = "IGUI_TWID_Bk_hudcore", up = "IGUI_TWID_Bk_hudup" }
-- lines for the display: { text, r, g, b }
function R.lines(a, p)
    local b, i, on = R.now()
    if not b or on.id ~= a.id then return {} end
    local l = { { T("IGUI_TWID_Bk_hud", tostring(i), tostring(b.n)), 0.96, 0.78, 0.30 } }
    if i == b.n and b.done then l[#l + 1] = { T("IGUI_TWID_Bk_done"), 0.52, 0.86, 0.46 }
    elseif i == b.n and b.core then
        local left = b.core.here and C.left(b.core.left) or b.core.left
        l[#l + 1] = { T(b.core.here and "IGUI_TWID_Bk_hold" or "IGUI_TWID_Bk_holdaway", K.clock(left)), 1, 0.55, 0.42 }
    end
    for _, q in ipairs(R.points(b, i)) do
        if not (q.id == "core" and b.core) then
            local far = K.dist(p:getX(), p:getY(), q.x + 0.5, q.y + 0.5)
            local s = T(R.TEXT[q.id], string.format("%.0f", far), T("IGUI_TWID_Dir_" .. K.compass(q.x - p:getX(), q.y - p:getY())))
            if far <= B.REACH then s = s .. "   " .. T("IGUI_TWID_Bk_here") end
            l[#l + 1] = { s, q.c[1], q.c[2], q.c[3] }
        end
    end
    return l
end
function R.menu(player, context, objects, test)
    if test or (tonumber(player) or 0) ~= 0 then return end
    local b, i = R.now()
    local p = C.me()
    if not b then return end
    for _, q in ipairs(R.points(b, i)) do
        if B.near(p, q.x, q.y, q.z) then
            if q.id == "down" then context:addOption(T("IGUI_TWID_Bk_down", tostring(i + 1)), nil, function() C.send("hatch", { dir = "down" }) end)
            elseif q.id == "up" then context:addOption(T("IGUI_TWID_Bk_up", tostring(i - 1)), nil, function() C.send("hatch", { dir = "up" }) end)
            elseif not b.core then context:addOption(T("IGUI_TWID_Bk_core"), nil, function() C.send("core") end) end
        end
    end
end
if Events then
    if Events.OnTick then Events.OnTick.Add(function() R.tick() end) end
    if Events.OnFillWorldObjectContextMenu then
        local ours = HARMONIE_Ours or function(f) return f end
        Events.OnFillWorldObjectContextMenu.Add(ours(function(...) return R.menu(...) end, "TWID"))
    end
end

return R
