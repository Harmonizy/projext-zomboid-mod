--[[
    HARMONIE - TETRIS IS FUN: Proximity Scanner (client only).

    Runs ONLY while the TIF window is open (TIF.Scan.want), a few
    containers per frame within SCAN_BUDGET_MS, then the result is kept until
    something says "look again": the window opens, Refresh, the player steps
    onto another tile (debounced), the range changes, one of TIF's moves
    ends, or a container TIF shows changes (OnContainerUpdate, debounced).

    What it reads (each source can be switched off in the settings; the
    admin's sandbox is the ceiling):
      inv     the character's main inventory
      worn    bags worn       held   bags in a hand
      bag     other bags in the main inventory / bags in bags ("nested")
      reach   every container the game's own loot window lists right now
              (getPlayerLoot(n).backpacks): boxes, fridges, the floor,
              car seats / trunks, corpses -- these are the ones a transfer
              may use, the vanilla rule decides (walls, distance)
      far     containers on squares within the radius (same floor, square
              area) that the loot window does NOT list: shown and searched,
              but a move needs the player to walk there first ("too far")
    Tetris "unsearched" containers show no items (TIF.Tetris.unsearched).

    Result: TIF.Scan.list = { entry... } carried first, then nearest first,
    reachable before blocked at the same distance. An entry:
      { key, c, kind, name, dist, reach, why, unsearched, depth, holder,
        items = { meta... }, n, weight, cap, cells, used, stacks, sq }
]]--

require "HARMONIE_TIF/TIF_Tetris"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.Scan = TIF.Scan or {}
local SC = TIF.Scan
SC.SCAN_BUDGET_MS = 2
SC.MOVE_DEBOUNCE_MS = 500
SC.CONTAINER_DEBOUNCE_MS = 250
SC.ITEMS_PER_CONTAINER = 2000
SC.list = SC.list or {}
SC.gen = SC.gen or 0           -- goes up each time a scan finishes
SC.busy = false

local FRIDGE = { fridge = true, freezer = true }

local function kindOfWorld(c)
    local t = tostring(call(c, "getType") or "")
    if t == "floor" then return "floor" end
    local parent = call(c, "getParent")
    if instanceof(parent, "IsoDeadBody") then
        local zombie = call(parent, "isZombie")
        if zombie == false then return "pcorpse" end
        return "corpse"
    end
    if instanceof(parent, "VehiclePart") or instanceof(parent, "BaseVehicle") or call(c, "getVehiclePart") then return "vehicle" end
    if FRIDGE[t] then return "fridge" end
    return "box"
end

local KIND_SOURCE = {
    inv = "scanInv", worn = "scanWorn", held = "scanHeld", bag = "scanNested",
    box = "scanBoxes", fridge = "scanFridges", floor = "scanFloor", vehicle = "scanVehicles",
    corpse = "scanZombieCorpses", pcorpse = "scanPlayerCorpses",
}
SC.KIND_SOURCE = KIND_SOURCE

function SC.containerName(c, kind)
    local holder = call(c, "getContainingItem")
    if holder then return tostring(call(holder, "getDisplayName") or call(holder, "getName") or "?") end
    if kind == "inv" then return TIF.T("IGUI_TIF_Where_Me") end
    if kind == "floor" then return TIF.T("IGUI_TIF_Where_Floor") end
    local ty = tostring(call(c, "getType") or "?")
    local s = TIF.T("IGUI_ContainerTitle_" .. ty)
    if s == "IGUI_ContainerTitle_" .. ty then s = ty end
    if kind == "vehicle" then
        local part = call(c, "getVehiclePart") or call(c, "getParent")
        local pn = part and call(part, "getId")
        if pn then s = s .. " (" .. tostring(pn) .. ")" end
    end
    return s
end

local function squareOf(c)
    local sq = call(c, "getSourceGrid")
    if sq then return sq end
    local parent = call(c, "getParent")
    if parent then
        if instanceof(parent, "VehiclePart") then parent = call(parent, "getVehicle") end
        sq = call(parent, "getSquare") or call(parent, "getCurrentSquare")
    end
    return sq
end

local function dist(player, sq)
    if not sq then return 0 end
    local px, py = tonumber(call(player, "getX")) or 0, tonumber(call(player, "getY")) or 0
    local sx, sy = (tonumber(call(sq, "getX")) or 0) + 0.5, (tonumber(call(sq, "getY")) or 0) + 0.5
    local dx, dy = sx - px, sy - py
    return math.sqrt(dx * dx + dy * dy)
end

-- the containers the game's loot window lists for this player
local function lootContainers(playerNum)
    local out = {}
    local page = getPlayerLoot and getPlayerLoot(playerNum)
    if not page or not page.backpacks then return out end
    for _, b in ipairs(page.backpacks) do
        local c = b and b.inventory
        if c then out[#out + 1] = c end
    end
    return out
end
SC.lootContainers = lootContainers

-- step 1: the list of containers to read (cheap; no items yet)
function SC.collect(player)
    local playerNum = tonumber(call(player, "getPlayerNum")) or 0
    local todo, seen = {}, {}
    local function add(c, kind, extra)
        if not c or seen[c] then return end
        local src = KIND_SOURCE[kind]
        if src and not TIF.sourceOn(src) then seen[c] = true; return end
        seen[c] = true
        local e = extra or {}
        e.c, e.kind = c, kind
        todo[#todo + 1] = e
    end
    -- carried
    local inv = call(player, "getInventory")
    add(inv, "inv", { dist = 0, reach = true, depth = 0, carried = true })
    local maxDepth = TIF.sourceOn("scanNested") and TIF.svNum("MaxNestedDepth", 0, 4) or 1
    local function bagsIn(container, depth)
        local items = call(container, "getItems")
        for i = 0, (tonumber(call(items, "size")) or 0) - 1 do
            local it = items:get(i)
            if instanceof(it, "InventoryContainer") then
                local bc = call(it, "getInventory")
                local kind = "bag"
                if depth == 1 then
                    if call(player, "isEquipped", it) or call(it, "isEquipped") then kind = "held" end
                    if call(it, "isWorn") or (tonumber(call(it, "getAttachedSlot")) or -1) > -1 then kind = "worn" end
                end
                if kind ~= "bag" or depth <= maxDepth then
                    add(bc, kind, { dist = 0, reach = true, depth = depth, carried = true, holder = it })
                end
                if depth < maxDepth then bagsIn(bc, depth + 1) end
            end
        end
    end
    if inv then bagsIn(inv, 1) end
    -- what the loot window lists: reachable
    for _, c in ipairs(lootContainers(playerNum)) do
        if c ~= inv then
            add(c, kindOfWorld(c), { reach = true, sq = squareOf(c) })
        end
    end
    -- the rest of the area: seen, not reachable
    local cx, cy, cz = math.floor(tonumber(call(player, "getX")) or 0), math.floor(tonumber(call(player, "getY")) or 0), math.floor(tonumber(call(player, "getZ")) or 0)
    local r = TIF.radius()
    local cell = getCell and getCell()
    local maxC = TIF.svNum("MaxScannedContainers", 5, 1000)
    if cell then
        for dx = -r, r do
            for dy = -r, r do
                if #todo >= maxC then break end
                local sq = call(cell, "getGridSquare", cx + dx, cy + dy, cz)
                if sq then
                    local objs = call(sq, "getObjects")
                    for i = 0, (tonumber(call(objs, "size")) or 0) - 1 do
                        local o = objs:get(i)
                        local n = tonumber(call(o, "getContainerCount")) or 0
                        for k = 0, n - 1 do
                            local c = call(o, "getContainerByIndex", k)
                            if c then add(c, kindOfWorld(c), { reach = false, why = "far", sq = sq }) end
                        end
                    end
                    local bodies = call(sq, "getDeadBodys")
                    for i = 0, (tonumber(call(bodies, "size")) or 0) - 1 do
                        local b = bodies:get(i)
                        local c = call(b, "getContainer")
                        if c then add(c, kindOfWorld(c), { reach = false, why = "far", sq = sq }) end
                    end
                    local veh = call(sq, "getVehicleContainer")
                    if veh and not seen[veh] then
                        seen[veh] = true
                        local parts = tonumber(call(veh, "getPartCount")) or 0
                        for i = 0, parts - 1 do
                            local part = call(veh, "getPartByIndex", i)
                            local c = part and call(part, "getItemContainer")
                            if c then add(c, "vehicle", { reach = false, why = "far", sq = sq }) end
                        end
                    end
                end
            end
        end
    end
    for _, e in ipairs(todo) do
        if e.dist == nil then e.dist = dist(player, e.sq) end
        e.name = SC.containerName(e.c, e.kind)
        e.key = tostring(e.c)
        -- the player's own label and the container's lasting id (TIF_Warehouse)
        if TIF.Labels and TIF.Labels.apply then
            local ok, err = pcall(TIF.Labels.apply, e)
            if not ok then TIF.logOnce("labelapply", "Scan", "reading a container label FAILED: %s", tostring(err)) end
        end
    end
    return todo
end

-- step 2: one container's items (+ Tetris cells / stacks)
function SC.read(player, e)
    local playerNum = tonumber(call(player, "getPlayerNum")) or 0
    e.items, e.n, e.weight = {}, 0, 0
    e.cap = tonumber(call(e.c, "getEffectiveCapacity", player)) or tonumber(call(e.c, "getCapacity")) or 0
    e.weight = tonumber(call(e.c, "getCapacityWeight")) or 0
    if not e.carried and e.kind ~= "floor" then
        e.unsearched = TIF.Tetris.unsearched(e.c, playerNum)
    end
    if e.reach or e.carried then
        local info = TIF.Tetris.info(e.c, playerNum)
        e.cells, e.used, e.stacks, e.tetris = info.cells, info.used, info.stacks, info.ok
    end
    if e.unsearched then return e end
    local items = call(e.c, "getItems")
    local n = math.min(tonumber(call(items, "size")) or 0, SC.ITEMS_PER_CONTAINER)
    for i = 0, n - 1 do
        local it = items:get(i)
        local m = it and TIF.meta(it, player)
        if m then
            m.cont, m.entry, m.dist = e.c, e, e.dist
            e.items[#e.items + 1] = m
        end
    end
    e.n = #e.items
    return e
end

local function order(a, b)
    if (a.carried and 1 or 0) ~= (b.carried and 1 or 0) then return a.carried == true end
    if a.carried and b.carried then return (a.depth or 0) < (b.depth or 0) end
    local da, db = math.floor((a.dist or 0) * 10), math.floor((b.dist or 0) * 10)
    if da ~= db then return da < db end
    if (a.reach and 1 or 0) ~= (b.reach and 1 or 0) then return a.reach == true end
    return tostring(a.name) < tostring(b.name)
end

-- start a scan (kept incremental: SC.step does the reading)
function SC.start(player, why)
    if not player then return end
    SC.player = player
    SC.pending = SC.collect(player)
    SC.done = {}
    SC.busy = true
    SC.t0 = TIF.now()
    SC.why = why or "?"
    local p = getPlayer and getPlayer()
    SC.lastTile = p and (math.floor(call(p, "getX") or 0) .. "," .. math.floor(call(p, "getY") or 0) .. "," .. math.floor(call(p, "getZ") or 0)) or nil
    TIF.debug("Scan", "scan started (%s): %d container(s) to read", tostring(why), #SC.pending)
end

-- read containers until the frame's budget is used
function SC.step()
    if not SC.busy or not SC.player then return end
    local t0 = TIF.now()
    while #SC.pending > 0 do
        local e = table.remove(SC.pending, 1)
        local ok, err = pcall(SC.read, SC.player, e)
        if ok then SC.done[#SC.done + 1] = e
        else TIF.logOnce("scanread", "Scan", "reading a container FAILED (skipped): %s", tostring(err)) end
        if TIF.now() - t0 >= SC.SCAN_BUDGET_MS then return end
    end
    table.sort(SC.done, order)
    SC.list = SC.done
    SC.busy = false
    SC.gen = SC.gen + 1
    local items, reach = 0, 0
    for _, e in ipairs(SC.list) do
        items = items + (e.n or 0)
        if e.reach then reach = reach + 1 end
    end
    SC.lastMs = TIF.now() - (SC.t0 or 0)
    TIF.logOnce("scanfirst", "Scan", "first scan: %d container(s) (%d reachable), %d item(s), radius %d, %d ms (%s)",
        #SC.list, reach, items, TIF.radius(), SC.lastMs, tostring(SC.why))
    TIF.debug("Scan", "scan done (%s): %d containers, %d items, %d ms", tostring(SC.why), #SC.list, items, SC.lastMs)
    if SC.onDone then pcall(SC.onDone) end
end

-- the entry of a container in the last scan
function SC.entryOf(c)
    for _, e in ipairs(SC.list) do if e.c == c then return e end end
    return nil
end

-- every item of the scan, flattened (for search / stock)
function SC.allItems()
    local out = {}
    for _, e in ipairs(SC.list) do
        for _, m in ipairs(e.items or {}) do out[#out + 1] = m end
    end
    return out
end

-- ------------------------------------------------------------------ triggers
SC.want = false                -- the window is open and not hidden / mini
local dirtyAt = nil
function SC.dirty(why, delay)
    if not SC.want then return end
    local t = TIF.now() + (delay or 0)
    if not dirtyAt or t < dirtyAt then dirtyAt = t end
    SC.dirtyWhy = why
end

local function onTick()
    if not SC.want then return end
    local p = getPlayer and getPlayer()
    if not p then return end
    if SC.busy then SC.step(); return end
    -- stepped onto another tile
    local tile = math.floor(call(p, "getX") or 0) .. "," .. math.floor(call(p, "getY") or 0) .. "," .. math.floor(call(p, "getZ") or 0)
    if SC.lastTile and tile ~= SC.lastTile then
        SC.lastTile = tile
        SC.dirty("moved", SC.MOVE_DEBOUNCE_MS)
    end
    if dirtyAt and TIF.now() >= dirtyAt then
        dirtyAt = nil
        SC.start(p, SC.dirtyWhy)
    end
end

local function onContainerUpdate(c)
    if not SC.want or SC.busy then return end
    -- only containers TIF shows (OnContainerUpdate fires for every container)
    if c == nil then return end
    if SC.entryOf(c) then SC.dirty("container", SC.CONTAINER_DEBOUNCE_MS) end
end

if Events then
    if Events.OnTick then Events.OnTick.Add(onTick) end
    if Events.OnContainerUpdate then Events.OnContainerUpdate.Add(onContainerUpdate) end
end

return SC
