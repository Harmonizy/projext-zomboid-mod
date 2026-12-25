--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: the zombies of an open area
-- (shared file; acts only where the world lives)
--
-- Owner: "zombies come only from opening an area and are deleted when its
-- time is up", and "zombies that come from elsewhere stay as they are --
-- forcing another mod may cause bugs". So:
--   * every zombie made here is tagged (modData TWID = area id);
--   * ONLY tagged ones are ever taken away. A zombie that left the loaded
--     world loses its modData; it is known again by its persistent outfit
--     id, in the place of its area only, and only as often as we made one;
--   * the game can make zombies on loaded squares only. The area is cut into
--     sectors of 30 tiles, each filled once when somebody comes near, out of
--     sight (40 tiles; 22 while the players there still look at the loading
--     screen).
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Zombies = K.Zombies or {}
local Z = K.Zombies
Z.SECTOR = 30
Z.REACH = 75            -- how far from a player sectors are looked at
Z.FAR, Z.NEAR = 40, 22
Z.KEEP_MS = 7 * 24 * 3600 * 1000      -- a closed area is watched this long for leftovers
local function LOG(fmt, ...) K.log("Zombies", fmt, ...) end

local function key(x, y) return math.floor(x / Z.SECTOR) .. ":" .. math.floor(y / Z.SECTOR) end
Z.key = key
function Z.usable(sq)
    if not sq then return false end
    if not call(sq, "TreatAsSolidFloor") then return false end
    return call(sq, "isFree", false) == true
end
function Z.square(x, y, z)
    local cell = getCell and getCell()
    return cell and cell:getGridSquare(math.floor(x), math.floor(y), z or 0) or nil
end
local function outfitOf(z)
    local id = call(z, "getPersistentOutfitID")
    return id and tonumber(id) and tonumber(id) ~= 0 and string.format("%.0f", id) or nil
end
-- one of ours is gone
local function forget(a, id)
    if a and a.outfits and id and a.outfits[id] then
        a.outfits[id] = a.outfits[id] > 1 and a.outfits[id] - 1 or nil
    end
end
local function remove(z)
    call(z, "removeFromWorld")
    call(z, "removeFromSquare")
end

-- ------------------------------------------------------------------ look at every loaded zombie
-- returns how many of ours stand in every sector: { [area id] = { [sector] = n, n = all } }
function Z.scan(store, now)
    local cell = getCell and getCell()
    local list = cell and call(cell, "getZombieList")
    local present, gone, again = {}, 0, 0
    if not list then return present end
    for i = list:size() - 1, 0, -1 do
        local z = list:get(i)
        if z and not call(z, "isDead") then
            local md = z:getModData()
            local tag = md and md.TWID
            local x, y = z:getX(), z:getY()
            if not tag then
                local id
                for _, group in ipairs({ store.areas, store.cleanup }) do
                    for aid, a in pairs(group) do
                        if not tag and a.outfits and K.inArea(a, x, y, 60) then
                            id = id or outfitOf(z) or "?"
                            if a.outfits[id] then tag = aid; md.TWID = aid; again = again + 1 end
                        end
                    end
                end
            end
            if tag then
                local a = store.areas[tag]
                if a then
                    local p = present[tag] or { n = 0 }
                    present[tag] = p
                    local k = key(x, y)
                    p[k] = (p[k] or 0) + 1
                    p.n = p.n + 1
                else
                    forget(store.cleanup[tag], outfitOf(z))
                    remove(z)
                    gone = gone + 1
                end
            end
        end
    end
    if gone > 0 then LOG("%d zombie(s) of closed areas taken away", gone) end
    if again > 0 then LOG("%d of our zombies came back without their tag and got it again", again) end
    for _, aid in ipairs(K.keys(store.cleanup)) do
        local c = store.cleanup[aid]
        if K.countOf(c.outfits) == 0 or now - (c.at or 0) > Z.KEEP_MS then
            LOG("area %s: clean-up finished (%d kinds left unseen)", tostring(aid), K.countOf(c.outfits))
            store.cleanup[aid] = nil
        end
    end
    return present
end

-- ------------------------------------------------------------------ make
function Z.make(a, x, y, level)
    level = level or 0
    local ok, list
    if a.cfg.zhealth == 100 then ok, list = pcall(addZombiesInOutfit, x, y, level, 1, nil, 50)
    else ok, list = pcall(addZombiesInOutfit, x, y, level, 1, nil, 50, false, false, false, false, false, false, a.cfg.zhealth / 100) end
    if not ok or not list then
        K.logOnce("make:" .. tostring(a.id), "Zombies", "area %s: the game made no zombie: %s", tostring(a.id), tostring(list))
        return 0
    end
    local n = 0
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z then
            z:getModData().TWID = a.id
            local id = outfitOf(z)
            if id then a.outfits[id] = (a.outfits[id] or 0) + 1 end
            if K.rand(1, 100) <= a.cfg.zsprint then call(z, "doZombieSpeed", 1) end
            n = n + 1
        end
    end
    a.spawned = (a.spawned or 0) + n
    return n
end
-- players = { { x, y, hidden = still behind the loading screen } }
local function minDist(players, x, y)
    for _, p in ipairs(players) do
        if not p.hidden and K.dist(p.x, p.y, x, y) < Z.SECTOR * 3 then return Z.FAR end
    end
    return Z.NEAR
end
-- one step for one sector: how many were made
function Z.fill(a, k, sx, sy, players, room, present, now)
    a.left, a.done = a.left or {}, a.done or {}
    if a.done[k] then
        if a.cfg.zback ~= "on" or now - a.done[k] < a.cfg.zbackmin * 60000 then return 0 end
        a.done[k] = nil
    end
    if not a.left[k] then
        local per = K.zombieBudget(a.cfg) / math.max(1, K.tiles(a.cfg) / (Z.SECTOR * Z.SECTOR))
        local n = math.floor(per)
        if K.rand(1, 1000) <= (per - n) * 1000 then n = n + 1 end
        local have = present and present[k] or 0
        a.left[k] = math.max(0, n - have)
    end
    local made, bad, other = 0, 0, 0
    while a.left[k] > 0 and made < room and bad + other < 10 do
        local x, y = sx * Z.SECTOR + K.rand(0, Z.SECTOR - 1), sy * Z.SECTOR + K.rand(0, Z.SECTOR - 1)
        local sq = Z.square(x, y, 0)
        local near = false
        local need = minDist(players, x, y)
        for _, p in ipairs(players) do if K.dist(p.x, p.y, x, y) < need then near = true end end
        if not sq or near then other = other + 1
        elseif not K.inArea(a, x, y) or not Z.usable(sq) then bad = bad + 1
        else
            local n = Z.make(a, x, y)
            if n == 0 then bad = bad + 1 end
            made = made + n
            a.left[k] = math.max(0, a.left[k] - math.max(1, n))
        end
    end
    -- water, walls: give up after a few rounds instead of trying for ever
    if made == 0 and bad >= 8 then
        a.miss = a.miss or {}
        a.miss[k] = (a.miss[k] or 0) + 1
        if a.miss[k] >= 4 then a.left[k] = 0; a.miss[k] = nil end
    end
    if a.left[k] == 0 then a.left[k] = nil; a.done[k] = now end
    return made
end
-- every sector within reach of a spot that belongs to the area
local function sectors(a, x, y, reach, fn)
    local cx, cy = math.floor(x / Z.SECTOR), math.floor(y / Z.SECTOR)
    local r = math.ceil(reach / Z.SECTOR)
    for sx = cx - r, cx + r do
        for sy = cy - r, cy + r do
            local mx, my = (sx + 0.5) * Z.SECTOR, (sy + 0.5) * Z.SECTOR
            if K.inArea(a, mx, my, 6) and K.dist(mx, my, x, y) <= reach then fn(sx, sy, mx, my) end
        end
    end
end
-- the loading screen waits for this: what is near the landing point is ready
function Z.ready(a, x, y)
    if K.zombieBudget(a.cfg) <= 0 then return true end
    local open = 0
    sectors(a, x, y, 55, function(sx, sy, mx, my)
        if K.dist(mx, my, x, y) >= Z.NEAR + 10 and not (a.done and a.done[sx .. ":" .. sy]) then open = open + 1 end
    end)
    return open == 0
end
function Z.tick(store, now, players)
    local any = false
    for _ in pairs(store.areas) do any = true; break end
    for _ in pairs(store.cleanup) do any = true; break end
    if not any then return end
    local present = Z.scan(store, now)
    local room = K.num("ZombiesPerSecond")
    for aid, a in pairs(store.areas) do
        a.alive = present[aid] and present[aid].n or 0
        -- a bunker fills its own floors (TWID_Bunker)
        if not a.bk and K.zombieBudget(a.cfg) > 0 then
            local seen, made = {}, 0
            for _, p in ipairs(players) do
                if K.inArea(a, p.x, p.y, Z.REACH) then
                    sectors(a, p.x, p.y, Z.REACH, function(sx, sy)
                        local k = sx .. ":" .. sy
                        if room > 0 and not seen[k] then
                            seen[k] = true
                            local n = Z.fill(a, k, sx, sy, players, room, present[aid], now)
                            room, made = room - n, made + n
                        end
                    end)
                end
            end
            if made > 0 then LOG("area %s: %d zombie(s) made, %d so far, %d loaded now", tostring(aid), made, a.spawned, a.alive + made) end
        end
    end
end
function Z.onDead(z)
    if not K.authority() or not z then return end
    local md = call(z, "getModData")
    local tag = md and md.TWID
    if not tag or not K.Server then return end
    local store = K.Server.store()
    forget(store.areas[tag] or store.cleanup[tag], outfitOf(z))
end
if Events and Events.OnZombieDead then Events.OnZombieDead.Add(function(z) Z.onDead(z) end) end

return Z
