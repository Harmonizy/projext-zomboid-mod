--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.1: things to find in an open area
-- (shared file; acts only where the world lives)
--
-- The game's own loot tables decide WHAT is in a cupboard; the area decides
-- HOW MUCH. 100 = what the server's sandbox gives. "All things" x the kind
-- (food, medicine ...), at most 10 times: 250 % = filled twice, and half of
-- a third time. Under 100 % a part of what the game made is taken out.
--
-- Whose things may be taken away? Only ours. The object remembers the ids of
-- the items made in it (modData TWID_loot). When the place opens again, the
-- ones that still lie in the same container go, new ones come. So:
--   not opened yet              -> filled for the first time
--   filled by us before         -> our leftovers out, new things in
--   looted or empty             -> new things in, whatever lies there stays
--   opened, nobody took a thing -> left as it is
--   built by players, in a safehouse -> never touched
--
-- Only loaded ground can be filled: sectors of 30 tiles, near ones first, a
-- few hundred squares at a time. The loading screen waits for the nearest.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_Zombies"
local K = HARMONIE_TWID
local call = K.call
local Z = K.Zombies
K.Loot = K.Loot or {}
local L = K.Loot
local function LOG(fmt, ...) K.log("Loot", fmt, ...) end
L.SECTOR = Z.SECTOR
L.REACH, L.WAIT = 62, 34        -- tiles: how far is filled, how far the loading screen waits for
L.SQUARES = 2700                -- in one step (half a second)
L.MOST = 10
L.CATS = { "lfood", "lmed", "lweapon", "lammo", "ltool", "lwear", "lother" }

function L.on() return K.on("Enabled") and K.on("AreaLoot") end
-- how many times the normal amount
function L.times(cfg, cat) return math.min(L.MOST, (cfg.loot or 100) / 100 * (cfg[cat] or 100) / 100) end

-- ------------------------------------------------------------------ what kind of thing: one of L.CATS, "key" = always kept
local WORDS = {
    { "key", "key" }, { "media", "lother" }, { "ammo", "lammo" }, { "weapon", "lweapon" }, { "food", "lfood" }, { "cooking", "lother" }, { "medic", "lmed" }, { "firstaid", "lmed" },
    { "cloth", "lwear" }, { "accessory", "lwear" }, { "protectivegear", "lwear" }, { "bag", "lwear" }, { "tool", "ltool" }, { "mechanic", "ltool" }, { "vehiclemaint", "ltool" }, { "material", "ltool" },
    { "electronics", "ltool" }, { "survival", "ltool" }, { "generator", "ltool" }, { "farming", "ltool" },
}
local kinds = {}
local function word(s)
    s = tostring(s or ""):lower()
    if s == "" then return nil end
    for _, q in ipairs(WORDS) do if s:find(q[1], 1, true) then return q[2] end end
    return nil
end
function L.kind(it)
    local id = tostring(call(it, "getFullType") or call(it, "getType") or "?")
    if not kinds[id] then
        kinds[id] = word(call(call(it, "getScriptItem"), "getLootType")) or word(call(it, "getDisplayCategory")) or "lother"
    end
    return kinds[id]
end

-- ------------------------------------------------------------------ one container
local function idOf(it) return string.format("%.0f", tonumber(call(it, "getID")) or 0) end
local function listOf(c)
    local out = {}
    local items = call(c, "getItems")
    for i = 0, (items and items:size() or 0) - 1 do out[#out + 1] = items:get(i) end
    return out
end
-- what is inside a bag
local function inside(it)
    if not instanceof(it, "InventoryContainer") then return {} end
    return listOf(call(it, "getInventory") or call(it, "getItemContainer"))
end
local function note(it, ids)
    ids[#ids + 1] = idOf(it)
    for _, i in ipairs(inside(it)) do note(i, ids) end
end
-- a bag of ours stays when a player keeps something of their own in it
local function allOurs(it, old)
    if not old[idOf(it)] then return false end
    for _, i in ipairs(inside(it)) do if not allOurs(i, old) then return false end end
    return true
end
local function picker()
    if ItemPickerJava and ItemPickerJava.fillContainer then return ItemPickerJava end
    if ItemPicker and ItemPicker.fillContainer then return ItemPicker end
    return nil
end
function L.isOurs(sq, obj)
    if instanceof(obj, "IsoThumpable") or instanceof(obj, "IsoWorldInventoryObject") or instanceof(obj, "IsoDeadBody") then return false end
    if SafeHouse and SafeHouse.getSafeHouse then
        local ok, h = pcall(SafeHouse.getSafeHouse, sq)
        if ok and h then return false end
    end
    return true
end
-- -> true when it was filled
function L.container(a, obj, c, n)
    local P = picker()
    if not P then K.logOnce("picker", "Loot", "the game's loot filler is not there: containers stay as they are"); return false end
    local md = obj:getModData()
    local all = md.TWID_loot
    local k = "c" .. string.format("%.0f", n)
    local rec = all and all[k]
    if rec and rec.a == a.id then return false end
    if not rec and call(c, "isExplored") and not call(c, "isHasBeenLooted") and not call(c, "isEmpty") then return false end
    local server = isServer and isServer()
    -- our leftovers of last time
    if rec then
        local old = {}
        for id in tostring(rec.ids):gmatch("%d+") do old[id] = true end
        for _, it in ipairs(listOf(c)) do
            if allOurs(it, old) then
                if server and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, c, it) end
                c:Remove(it)
            end
        end
    end
    local seen, ids, new = {}, {}, {}
    for _, it in ipairs(listOf(c)) do seen[idOf(it)] = true end
    local most = 0
    for _, cat in ipairs(L.CATS) do most = math.max(most, L.times(a.cfg, cat)) end
    for round = 0, math.ceil(most) - 1 do
        local ok, err = pcall(P.fillContainer, c, nil)
        if not ok then K.logOnce("fill", "Loot", "fillContainer failed: %s", tostring(err)); break end
        for _, it in ipairs(listOf(c)) do
            local id = idOf(it)
            if not seen[id] then
                seen[id] = true
                local cat = L.kind(it)
                local chance = cat == "key" and (round == 0 and 1 or 0) or K.clamp(L.times(a.cfg, cat) - round, 0, 1)
                if chance < 1 and K.rand(1, 1000) > chance * 1000 then c:Remove(it) else new[#new + 1] = it; note(it, ids) end
            end
        end
    end
    call(c, "setExplored", true)
    call(c, "setHasBeenLooted", false)
    call(c, "setDrawDirty", true)
    if not all then all = {}; md.TWID_loot = all end
    all[k] = { a = a.id, ids = table.concat(ids, ",") }
    if P.updateOverlaySprite then pcall(P.updateOverlaySprite, obj) end
    if server and sendAddItemToContainer then for _, it in ipairs(new) do pcall(sendAddItemToContainer, c, it) end end
    a.lootBoxes, a.lootItems = (a.lootBoxes or 0) + 1, (a.lootItems or 0) + #new
    return true
end
local function square(a, sq)
    local objs = call(sq, "getObjects")
    local n = 0
    for i = 0, (objs and objs:size() or 0) - 1 do
        local obj = objs:get(i)
        local many = obj and tonumber(call(obj, "getContainerCount")) or 0
        if many > 0 and L.isOurs(sq, obj) then
            for j = 0, many - 1 do
                local c = obj:getContainerByIndex(j)
                if c then
                    local ok, did = pcall(L.container, a, obj, c, j)
                    if not ok then K.logOnce("box", "Loot", "ERROR in a container: %s", tostring(did)) elseif did then n = n + 1 end
                end
            end
        end
    end
    return n
end

-- ------------------------------------------------------------------ sectors
local function loaded(sx, sy)
    local x, y, e = sx * L.SECTOR, sy * L.SECTOR, L.SECTOR - 1
    return Z.square(x, y, 0) and Z.square(x + e, y, 0) and Z.square(x, y + e, 0) and Z.square(x + e, y + e, 0) and true or false
end
local function around(a, x, y, reach, fn)
    local cx, cy, r = math.floor(x / L.SECTOR), math.floor(y / L.SECTOR), math.ceil(reach / L.SECTOR)
    for sx = cx - r, cx + r do
        for sy = cy - r, cy + r do
            local mx, my = (sx + 0.5) * L.SECTOR, (sy + 0.5) * L.SECTOR
            local d = K.dist(mx, my, x, y)
            if d <= reach and K.inArea(a, mx, my, 22) and not (a.lootDone and a.lootDone[sx .. ":" .. sy]) then fn(sx, sy, d) end
        end
    end
end
function L.ready(a, x, y)
    if not L.on() then return true end
    local open = 0
    around(a, x, y, L.WAIT, function(sx, sy) if loaded(sx, sy) then open = open + 1 end end)
    return open == 0
end
-- the next sector to do: the nearest one to anybody in the area
local function nextJob(store, players)
    local best, far
    for id, a in pairs(store.areas) do
        if not a.over and not a.bk then
            for _, p in ipairs(players) do
                if K.inArea(a, p.x, p.y, L.REACH) then
                    around(a, p.x, p.y, L.REACH, function(sx, sy, d)
                        if (not far or d < far) and loaded(sx, sy) then best, far = { id = id, sx = sx, sy = sy, i = 0, n = 0 }, d end
                    end)
                end
            end
        end
    end
    return best
end
function L.tick(store, players)
    if not L.on() then L.job = nil; return end
    local squares, boxes = L.SQUARES, math.max(1, math.floor(K.num("ContainersPerSecond") / 2))
    while squares > 0 and boxes > 0 do
        local j = L.job or nextJob(store, players)
        if not j then return end
        L.job = j
        local a = store.areas[j.id]
        -- closed, or the players went away: not done, it comes again later
        if not a or not loaded(j.sx, j.sy) then L.job = nil; return end
        local all = L.SECTOR * L.SECTOR
        while j.i < all and squares > 0 and boxes > 0 do
            local dx = math.floor(j.i / L.SECTOR)
            local x, y = j.sx * L.SECTOR + dx, j.sy * L.SECTOR + j.i - dx * L.SECTOR
            j.i = j.i + 1
            squares = squares - 1
            local sq = K.inArea(a, x, y) and Z.square(x, y, 0)
            if sq then
                local n = square(a, sq)
                -- other floors only where there is a house
                if call(sq, "getRoom") or call(sq, "getBuilding") then
                    for _, dir in ipairs({ 1, -1 }) do
                        local z = dir
                        while z <= 7 and z >= -4 do
                            local up = Z.square(x, y, z)
                            if not up then break end
                            squares = squares - 1
                            n = n + square(a, up)
                            z = z + dir
                        end
                    end
                end
                boxes, j.n = boxes - n, j.n + n
            end
        end
        if j.i >= all then
            a.lootDone = a.lootDone or {}
            a.lootDone[j.sx .. ":" .. j.sy] = true
            if j.n > 0 then LOG("area %s: sector %d:%d, %d container(s) filled; so far %d with %d things", tostring(j.id), j.sx, j.sy, j.n, a.lootBoxes or 0, a.lootItems or 0) end
            L.job = nil
        end
    end
end

return L
