--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: the vehicles of an open area
-- (shared file; acts only where the world lives)
--
-- Places are chosen when the area opens, from the game's own map: parking
-- places (with the vehicles the game would put there) and roads. A vehicle
-- is made when its ground is loaded, out of sight like the zombies. A bad
-- place (blocked, water) is given up for a spare one.
--
-- Every vehicle made here is marked in its parts' modData (saved with the
-- vehicle). When the area is gone the marked ones are taken away as soon as
-- they are loaded and nobody sits in them. Others are never touched.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_Zombies"
local K = HARMONIE_TWID
local call = K.call
local Z = K.Zombies
K.Cars = K.Cars or {}
local V = K.Cars
local function LOG(fmt, ...) K.log("Cars", fmt, ...) end
V.EVERY, V.GAP, V.KEY = 1000, 8, 30      -- ms, tiles between two, percent with a key in the glove box
V.MARKED = { "Engine", "GasTank", "GloveBox", "TruckBed", "Battery" }
V.PLAIN = { "Base.CarNormal", "Base.SmallCar", "Base.SmallCar02", "Base.CarStationWagon", "Base.PickUpTruck", "Base.PickUpVan", "Base.Van", "Base.SUV", "Base.OffRoad", "Base.ModernCar" }

function V.on() return K.on("Enabled") and K.on("AreaCars") end

-- ------------------------------------------------------------------ places
local function road(x, y)
    if not getZones then return false end
    local ok, l = pcall(getZones, x, y, 0)
    for i = 0, (ok and l and l:size() or 0) - 1 do if tostring(call(l:get(i), "getType")) == "Nav" then return true end end
    return false
end
-- how far the road goes on both sides along one direction
local function reach(x, y, dx, dy)
    local n = 0
    for _, s in ipairs({ 1, -1 }) do
        for i = 2, 24, 2 do if road(x + dx * i * s, y + dy * i * s) then n = n + 1 else break end end
    end
    return n
end
function V.spot(x, y)
    if getVehicleZoneAt then
        local ok, z = pcall(getVehicleZoneAt, x, y, 0)
        if ok and z then
            -- cars stand across a long row of parking places
            local wide = (tonumber(call(z, "getWidth")) or 1) >= (tonumber(call(z, "getHeight")) or 1)
            return { x = x, y = y, ns = wide, zone = tostring(call(z, "getName") or "") }
        end
    end
    if road(x, y) then return { x = x, y = y, ns = reach(x, y, 0, 1) >= reach(x, y, 1, 0) } end
    return nil
end
function V.plan(a)
    a.cars, a.carsMade = {}, 0
    a.carsOpen = V.on() and a.cfg.cars or 0
    local want = a.carsOpen * 3
    for _ = 1, math.min(9000, a.carsOpen * 400) do
        if #a.cars >= want then break end
        local x, y = K.randomTile(a)
        local free = true
        for _, o in ipairs(a.cars) do if math.abs(o.x - x) < V.GAP and math.abs(o.y - y) < V.GAP then free = false end end
        local s = free and V.spot(x, y)
        if s then a.cars[#a.cars + 1] = s end
    end
    if a.carsOpen > 0 then LOG("area %s: %d places for %d vehicle(s)%s", tostring(a.id), #a.cars, a.carsOpen, #a.cars == 0 and " -- no road and no parking place here" or "") end
end

-- ------------------------------------------------------------------ which vehicle
local function wanted(script)
    local s = tostring(script):lower()
    return not (s:find("burnt", 1, true) or s:find("smashed", 1, true) or s:find("trailer", 1, true))
end
function V.pick(zone)
    local d = VehicleZoneDistribution
    local q = type(d) == "table" and (d[zone or ""] or d[tostring(zone or ""):lower()] or d.parkingstall) or nil
    local list, sum = {}, 0
    for script, e in pairs(q and type(q.vehicles) == "table" and q.vehicles or {}) do
        local n = type(e) == "table" and tonumber(e.spawnChance) or 0
        if n > 0 and wanted(script) then sum = sum + n; list[#list + 1] = { script, sum } end
    end
    if sum > 0 then
        local r = K.rand(1, math.max(1, math.floor(sum * 10))) / 10
        for _, e in ipairs(list) do if r <= e[2] then return e[1] end end
    end
    return V.PLAIN[K.rand(1, #V.PLAIN)]
end

-- ------------------------------------------------------------------ make
local function around(n, by) return K.clamp(n + K.rand(-by, by), 0, 100) end
function V.dress(v, cfg)
    for i = 0, (tonumber(call(v, "getPartCount")) or 0) - 1 do
        local part = call(v, "getPartByIndex", i)
        if part then
            local id = tostring(call(part, "getId"))
            local item = call(part, "getInventoryItem")
            local c = around(cfg.ccond, 20)
            if item or id == "Engine" then
                call(part, "setCondition", c)
                call(v, "transmitPartCondition", part)
            end
            if id == "GasTank" then
                local fuel = cfg.cfuel == 0 and 0 or around(cfg.cfuel, 15)
                call(part, "setContainerContentAmount", (tonumber(call(part, "getContainerCapacity")) or 0) * fuel / 100)
                call(v, "transmitPartModData", part)
            elseif id == "Battery" and item then
                call(item, "setUsedDelta", K.rand(30, 100) / 100)
                call(v, "transmitPartUsedDelta", part)
            end
        end
    end
    if K.rand(1, 100) <= V.KEY then call(v, "addKeyToGloveBox") end
end
local function mark(v, id)
    local n = 0
    for _, name in ipairs(V.MARKED) do
        local part = call(v, "getPartById", name)
        local md = part and call(part, "getModData")
        if md then md.TWID = id; n = n + 1 end
    end
    local md = call(v, "getModData")
    if md then md.TWID = id; n = n + 1 end
    return n > 0
end
function V.tagOf(v)
    local md = call(v, "getModData")
    if md and md.TWID then return md.TWID end
    for _, name in ipairs(V.MARKED) do
        local part = call(v, "getPartById", name)
        md = part and call(part, "getModData")
        if md and md.TWID then return md.TWID end
    end
    return nil
end
-- room for a whole vehicle, in the open
local function room(s)
    local w, h = s.ns and 1 or 3, s.ns and 3 or 1
    for dx = -w, w do
        for dy = -h, h do
            local sq = Z.square(s.x + dx, s.y + dy, 0)
            if not sq or not Z.usable(sq) or call(sq, "isOutside") == false or call(sq, "getVehicleContainer") or call(sq, "isVehicleIntersecting") then return false end
        end
    end
    return true
end
function V.make(a, s)
    if not addVehicleDebug or not IsoDirections or not room(s) then return false end
    local dirs = s.ns and { "N", "S" } or { "E", "W" }
    local script = V.pick(s.zone)
    local ok, v = pcall(addVehicleDebug, script, IsoDirections[dirs[K.rand(1, 2)]], nil, Z.square(s.x, s.y, 0))
    if not ok or not v then
        K.logOnce("make:" .. tostring(script), "Cars", "no vehicle %s was made: %s", tostring(script), tostring(v))
        return false
    end
    -- one that cannot be marked could never be taken away again
    if not mark(v, a.id) then call(v, "permanentlyRemove"); K.logOnce("mark", "Cars", "a vehicle could not be marked: taken away again"); return false end
    V.remember(v)
    V.dress(v, a.cfg)
    a.carsMade = (a.carsMade or 0) + 1
    LOG("area %s: %s at %d,%d (%d of %d)", tostring(a.id), tostring(script), s.x, s.y, a.carsMade, a.cfg.cars)
    return true
end

-- ------------------------------------------------------------------ the clock
local function occupied(v)
    for i = 0, (tonumber(call(v, "getMaxPassengers")) or 0) - 1 do if call(v, "getCharacter", i) then return true end end
    return false
end
-- The cell's own list of vehicles is a Set: it has size() but no get(i). So:
-- V.live remembers the marked ones we made or met, and a slow walk over the
-- ground around the players finds the others (after a restart, a new visit).
V.live = V.live or {}
V.LOOK, V.STEP, V.SQUARES = 50, 2, 400     -- tiles around a player, tiles between two looks, looks in a second
function V.remember(v)
    for _, o in ipairs(V.live) do if o == v then return end end
    V.live[#V.live + 1] = v
end
-- an unloaded vehicle is another object when it comes back
local function here(v)
    if getVehicleById then
        local id = tonumber(call(v, "getId"))
        return id ~= nil and getVehicleById(id) == v
    end
    return call(v, "getSquare") ~= nil
end
function V.look(players)
    local side = math.floor(V.LOOK * 2 / V.STEP) + 1
    for _ = 1, #players > 0 and V.SQUARES or 0 do
        V.at_n = (V.at_n or -1) + 1
        if V.at_n >= side * side then V.at_n, V.at_p = 0, (V.at_p or 1) + 1 end
        if not V.at_p or V.at_p > #players then V.at_p = 1 end
        local p, row = players[V.at_p], math.floor(V.at_n / side)
        local sq = Z.square(math.floor(p.x) - V.LOOK + (V.at_n - row * side) * V.STEP, math.floor(p.y) - V.LOOK + row * V.STEP, 0)
        local v = sq and call(sq, "getVehicleContainer")
        if v and V.tagOf(v) then V.remember(v) end
    end
end
function V.scan(store, players)
    V.look(players)
    local gone = 0
    for i = #V.live, 1, -1 do
        local v = V.live[i]
        if not here(v) then table.remove(V.live, i)
        elseif not store.areas[V.tagOf(v) or ""] and not occupied(v) then
            table.remove(V.live, i)
            call(v, "permanentlyRemove")
            gone = gone + 1
        end
    end
    if gone > 0 then LOG("%d vehicle(s) of closed areas taken away", gone) end
end
function V.tick(store, now, players)
    if now - (V.at or 0) < V.EVERY then return end
    V.at = now
    V.scan(store, players)
    if not V.on() then return end
    local left = 1
    for _, a in pairs(store.areas) do
        for i, s in ipairs(a.cars or {}) do
            if left > 0 and not a.over and i <= (a.carsOpen or 0) and not s.done then
                local near = 99999
                for _, p in ipairs(players) do
                    local d = K.dist(p.x, p.y, s.x, s.y) + (p.hidden and Z.FAR - Z.NEAR or 0)
                    near = math.min(near, d)
                end
                if near <= Z.REACH + 20 and near >= Z.FAR and Z.square(s.x, s.y, 0) and Z.square(s.x - 4, s.y - 4, 0) and Z.square(s.x + 4, s.y + 4, 0) then
                    s.done = true
                    left = left - 1
                    -- a spare place instead of a bad one
                    if not V.make(a, s) and a.carsOpen < #a.cars then a.carsOpen = a.carsOpen + 1 end
                end
            end
        end
    end
end

return V
