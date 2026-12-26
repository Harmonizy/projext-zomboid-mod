--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: bunkers under the ground (shared; it
-- builds only where the world lives)
--
-- Owner 2026-12-25: "the dungeon mode of the original mod interests me, make
-- it our bunker raid". Own plans and rules, not a copy: no levels, no gate
-- to defend. Down the hatches floor by floor, search the store rooms, switch
-- off the gas machine on the deepest floor, open the strong box, get out.
--
-- An area with cfg.mode = "bunker" has a.bk = {
--   x, y      north-west corner, SIZE x SIZE tiles
--   n         floors, z = z of floor 1 (floor 2 = z - 1 ...), set when built
--   f         one plan for each floor (see B.plan)
--   built, bad, done (machine off), core = { left, by }, waves }
--
-- The ground is loaded only when somebody is there: the trip leads to the
-- surface first, the server builds below it (a few hundred squares in one
-- step), then the player is sent down. All behind the loading screen.
--
-- Clean up: store.bunkers remembers every block we have built. When its area
-- is closed and its people are gone, everything in the block is taken away
-- as soon as it is loaded; at the latest when the same place is built again.
-- Nothing is ever built where something stands that is not ours.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_Zombies"
require "HARMONIE_TWID/TWID_Loot"
local K = HARMONIE_TWID
local call = K.call
local Z = K.Zombies
K.Bunker = K.Bunker or {}
local B = K.Bunker
local function LOG(fmt, ...) K.log("Bunker", fmt, ...) end
B.SIZE = 40
B.TOP = { -3, -9, -15 }         -- where floor 1 may lie; the next one is tried when something is there
B.STEP = 700                    -- squares in one step (half a second)
B.REACH = 3                     -- tiles to a hatch or the machine
B.HOLD_MS, B.HOLD_REACH = 60000, 9
B.ROOM = "TWIDbunker"
-- floor, north wall, west wall, both in one corner; the first set that this version of the game has is used
B.LOOKS = {
    { "floors_exterior_street_01_0", "walls_commercial_01_49", "walls_commercial_01_48", "walls_commercial_01_50" },
    { "floors_interior_tilesandwood_01_17", "walls_interior_house_03_21", "walls_interior_house_03_20", "walls_interior_house_03_22" },
    { "floors_interior_tilesandwood_01_40", "walls_exterior_wooden_01_25", "walls_exterior_wooden_01_24", "walls_exterior_wooden_01_26" },
}
B.CRATE = "carpentry_01_16"
B.MACHINE = { "location_business_machinery_01_32", "appliances_com_01_72", "carpentry_01_60" }
-- kinds of rooms: what stands there, what is in it { item, kind of loot, weight }
B.KINDS = {
    store = { box = { "carpentry_01_16", "furniture_shelving_01_40", "furniture_shelving_01_41" }, boxes = 5, items = {
        { "Base.TinnedBeans", "lfood", 5 }, { "Base.CannedChili", "lfood", 4 }, { "Base.CannedCornedBeef", "lfood", 4 }, { "Base.TunaTin", "lfood", 4 }, { "Base.WaterRationCan", "lfood", 5 },
        { "Base.Battery", "lother", 3 }, { "Base.DuctTape", "ltool", 2 }, { "Base.Rope", "ltool", 2 }, { "Base.PropaneTank", "ltool", 1 } } },
    arms = { box = { "location_military_generic_01_23", "location_military_generic_01_22" }, boxes = 4, items = {
        { "Base.Bullets9mmBox", "lammo", 5 }, { "Base.Bullets45Box", "lammo", 3 }, { "Base.ShotgunShellsBox", "lammo", 4 }, { "Base.556Box", "lammo", 3 }, { "Base.308Box", "lammo", 2 },
        { "Base.Pistol", "lweapon", 2 }, { "Base.Shotgun", "lweapon", 1 }, { "Base.AssaultRifle", "lweapon", 1 }, { "Base.HuntingKnife", "lweapon", 3 }, { "Base.556Clip", "lammo", 2 } } },
    clinic = { box = { "location_community_medical_01_51", "location_community_medical_01_52" }, boxes = 4, items = {
        { "Base.AlcoholBandage", "lmed", 6 }, { "Base.Antibiotics", "lmed", 2 }, { "Base.FirstAidKit", "lmed", 1 }, { "Base.SutureNeedle", "lmed", 3 }, { "Base.Disinfectant", "lmed", 3 },
        { "Base.Pills", "lmed", 4 }, { "Base.PillsBeta", "lmed", 2 }, { "Base.Splint", "lmed", 2 } } },
    bunks = { box = { "furniture_storage_01_48", "furniture_storage_01_9" }, boxes = 3, items = {
        { "Base.Hat_Army", "lwear", 3 }, { "Base.Shoes_ArmyBoots", "lwear", 3 }, { "Base.Jacket_ArmyCamoGreen", "lwear", 3 }, { "Base.Trousers_ArmyService", "lwear", 3 }, { "Base.Vest_BulletArmy", "lwear", 1 },
        { "Base.Bag_ALICEpack_Army", "lwear", 1 }, { "Base.HandTorch", "ltool", 3 }, { "Base.Chocolate", "lfood", 3 } } },
    lab = { box = { "furniture_storage_02_12", "furniture_storage_02_0" }, boxes = 3, items = {
        { "Base.GasmaskFilter", "lmed", 4 }, { "Base.RespiratorFilters", "lmed", 4 }, { "Base.Hat_GasMask", "lwear", 1 }, { "Base.HazmatSuit", "lwear", 1 }, { "Base.Oxygen_Tank", "lmed", 1 },
        { "Base.ElectronicsScrap", "ltool", 4 }, { "Base.Notebook", "lother", 2 } } },
    works = { box = { "furniture_shelving_01_28", "furniture_storage_02_4" }, boxes = 4, items = {
        { "Base.Hammer", "ltool", 3 }, { "Base.Saw", "ltool", 3 }, { "Base.Screwdriver", "ltool", 3 }, { "Base.NailsBox", "ltool", 3 }, { "Base.BlowTorch", "ltool", 1 }, { "Base.WeldingRods", "ltool", 2 },
        { "Base.Crowbar", "lweapon", 2 }, { "Base.Axe", "lweapon", 1 } } },
}
B.KIND_IDS = { "store", "arms", "clinic", "bunks", "lab", "works" }
B.VAULT = { { "Base.GasmaskFilter", 2 }, { "Base.Antibiotics", 1 }, { "Base.Bullets9mmBox", 2 }, { "Base.CannedChili", 3 } }

-- ------------------------------------------------------------------ the plan of one floor: 3 x 3 rooms of different size
-- { xs = { 2 cuts }, ys = { 2 cuts }, v, h = the inner walls, room = { 9 kinds }, up, down = { x, y } }
-- v[i + (j - 1) * 2]  between room i and i + 1 of row j; h[i + (j - 1) * 3] between row j and j + 1
-- 0 = wall, -1 = open, else the first tile of a gap of two (counted from the start of that wall)
function B.edges(f, j, i, side)
    local xs, ys = { 0, f.xs[1], f.xs[2], B.SIZE }, { 0, f.ys[1], f.ys[2], B.SIZE }
    if side == "v" then return ys[j + 1] - ys[j] end
    return xs[i + 1] - xs[i]
end
function B.rect(f, n)
    local j = math.floor((n - 1) / 3)
    local i = n - 1 - j * 3
    local xs, ys = { 0, f.xs[1], f.xs[2], B.SIZE }, { 0, f.ys[1], f.ys[2], B.SIZE }
    return xs[i + 1], ys[j + 1], xs[i + 2], ys[j + 2]       -- first tile, first tile after it
end
function B.middle(f, n)
    local x1, y1, x2, y2 = B.rect(f, n)
    return math.floor((x1 + x2) / 2), math.floor((y1 + y2) / 2)
end
-- the wall between rooms a and b (b is right of or below a): list, index
local function between(f, a, b)
    local j = math.floor((a - 1) / 3)
    local i = a - 1 - j * 3
    if b == a + 1 then return f.v, i + 1 + j * 2, B.edges(f, j + 1, i + 1, "v") end
    return f.h, i + 1 + j * 3, B.edges(f, j + 1, i + 1, "h")
end
local function pairsOf()
    local l = {}
    for n = 1, 9 do
        local col = (n - 1) - math.floor((n - 1) / 3) * 3
        if col < 2 then l[#l + 1] = { n, n + 1 } end
        if n <= 6 then l[#l + 1] = { n, n + 3 } end
    end
    return l
end
function B.open(f, a, b)
    if a > b then a, b = b, a end
    local l, i = between(f, a, b)
    return l[i] ~= 0
end
-- how many doors from one room to every other
function B.far(f, from)
    local d, todo, at = { [from] = 0 }, { from }, 1
    while todo[at] do
        local n = todo[at]
        at = at + 1
        for _, q in ipairs(pairsOf()) do
            local o = q[1] == n and q[2] or q[2] == n and q[1] or nil
            if o and d[o] == nil and B.open(f, n, o) then d[o] = d[n] + 1; todo[#todo + 1] = o end
        end
    end
    return d
end
function B.plan(last)
    local f = { xs = { K.rand(11, 15), K.rand(25, 29) }, ys = { K.rand(11, 15), K.rand(25, 29) }, v = { 0, 0, 0, 0, 0, 0 }, h = { 0, 0, 0, 0, 0, 0 }, room = {} }
    local function open(q)
        local l, i, len = between(f, q[1], q[2])
        l[i] = K.rand(1, 100) <= 15 and -1 or K.rand(2, len - 4)
    end
    -- walls fall until every room can be reached, then a few more
    local group = {}
    for n = 1, 9 do group[n] = n end
    local list = pairsOf()
    for i = #list, 2, -1 do local j = K.rand(1, i); list[i], list[j] = list[j], list[i] end
    for _, q in ipairs(list) do
        local a, b = group[q[1]], group[q[2]]
        if a ~= b then
            open(q)
            for n = 1, 9 do if group[n] == b then group[n] = a end end
        elseif K.rand(1, 100) <= 30 then open(q) end
    end
    local from = K.rand(1, 9)
    local d, to = B.far(f, from), from
    for n = 1, 9 do if d[n] > d[to] then to = n end end
    for n = 1, 9 do f.room[n] = n == from and "way" or n == to and (last and "core" or "way") or B.KIND_IDS[K.rand(1, #B.KIND_IDS)] end
    f.from, f.to = from, to
    local ux, uy = B.middle(f, from)
    local wx, wy = B.middle(f, to)
    f.up, f.down = { x = ux, y = uy }, { x = wx, y = wy }
    return f
end
-- is there a wall on the north / on the west edge of this tile (0 .. SIZE)
function B.walls(f, dx, dy)
    local n, w = false, false
    if dx < B.SIZE then
        if dy == 0 or dy == B.SIZE then n = true
        else
            for j = 1, 2 do
                if dy == f.ys[j] then
                    local i = dx < f.xs[1] and 1 or dx < f.xs[2] and 2 or 3
                    local s, at = f.h[i + (j - 1) * 3], dx - ({ 0, f.xs[1], f.xs[2] })[i]
                    n = s == 0 or (s > 0 and at ~= s and at ~= s + 1)
                end
            end
        end
    end
    if dy < B.SIZE then
        if dx == 0 or dx == B.SIZE then w = true
        else
            for i = 1, 2 do
                if dx == f.xs[i] then
                    local j = dy < f.ys[1] and 1 or dy < f.ys[2] and 2 or 3
                    local s, at = f.v[i + (j - 1) * 2], dy - ({ 0, f.ys[1], f.ys[2] })[j]
                    w = s == 0 or (s > 0 and at ~= s and at ~= s + 1)
                end
            end
        end
    end
    return n, w
end
-- tiles of a room next to its north or west wall, with a wall behind them; not in a corner of the way
function B.places(f, n)
    local x1, y1, x2, y2 = B.rect(f, n)
    local l = {}
    local function solid(x, y, north)
        local a, b = B.walls(f, x, y)
        if north then return a end
        return b
    end
    for x = x1 + 1, x2 - 2 do if solid(x - 1, y1, true) and solid(x, y1, true) and solid(x + 1, y1, true) then l[#l + 1] = { x, y1 } end end
    for y = y1 + 1, y2 - 2 do if solid(x1, y - 1) and solid(x1, y) and solid(x1, y + 1) then l[#l + 1] = { x1, y } end end
    for i = #l, 2, -1 do local j = K.rand(1, i); l[i], l[j] = l[j], l[i] end
    return l
end

-- ------------------------------------------------------------------ an area opens
function B.start(a)
    if a.cfg.mode ~= "bunker" then return end
    local half = B.SIZE / 2
    a.bk = { x = a.x - half, y = a.y - half, n = a.cfg.floors, f = {} }
    for i = 1, a.bk.n do a.bk.f[i] = B.plan(i == a.bk.n) end
    a.exits, a.hots, a.marks = {}, {}, {}
end
function B.floorOf(b, z) return b.z and b.z - math.floor(z + 0.5) + 1 or 0 end
function B.within(b, x, y, z) return x >= b.x and y >= b.y and x < b.x + B.SIZE and y < b.y + B.SIZE and (not z or (b.z and z < 0)) end
-- where people arrive on a floor: next to the hatch they came through
function B.spot(b, i, which)
    local q = b.f[i][which]
    return b.x + q.x, b.y + q.y, b.z - i + 1
end
function B.near(p, x, y, z, reach) return math.abs(p:getZ() - z) < 0.6 and K.dist(p:getX(), p:getY(), x + 0.5, y + 0.5) <= (reach or B.REACH) end

-- ------------------------------------------------------------------ ground
function B.loaded(b)
    for _, q in ipairs({ { -2, -2 }, { B.SIZE + 2, -2 }, { -2, B.SIZE + 2 }, { B.SIZE + 2, B.SIZE + 2 }, { B.SIZE / 2, B.SIZE / 2 } }) do
        if not Z.square(b.x + q[1], b.y + q[2], 0) then return false end
    end
    return true
end
local function things(sq, m)
    local l, o = call(sq, m), {}
    for i = 0, (l and l:size() or 0) - 1 do o[#o + 1] = l:get(i) end
    return o
end
function B.findZ(store, b)
    local world = getWorld and getWorld()
    for _, top in ipairs(B.TOP) do
        local bad
        for z = top, top - b.n + 1, -1 do
            for dx = 0, B.SIZE do
                for dy = 0, B.SIZE do
                    if not bad then
                        local x, y = b.x + dx, b.y + dy
                        local sq = Z.square(x, y, z)
                        if world and world.isValidSquare and not call(world, "isValidSquare", x, y, z) then bad = "not a part of the world"
                        elseif sq and #things(sq, "getObjects") > 0 then bad = "something stands there" end
                        if bad then bad = bad .. string.format(" (%d,%d,%d)", x, y, z) end
                    end
                end
            end
        end
        if not bad then return top end
        LOG("floor 1 at %d is not possible: %s", top, bad)
    end
    return nil
end
-- everything on a square of our own block goes
function B.wipe(sq)
    if not sq then return end
    for _, o in ipairs(things(sq, "getWorldObjects")) do call(sq, "transmitRemoveItemFromSquare", o) end
    for _, o in ipairs(things(sq, "getStaticMovingObjects")) do if instanceof(o, "IsoDeadBody") then call(sq, "removeCorpse", o, false) end end
    local l = things(sq, "getObjects")
    for i = #l, 1, -1 do call(sq, "transmitRemoveItemFromSquare", l[i]) end
    call(sq, "RecalcAllWithNeighbours", true)
end
-- the game makes up an empty picture for a name it does not know: a real one has properties
function B.known(name)
    local spr = getSprite(name)
    local pr = spr and call(spr, "getProperties")
    if not pr then return spr ~= nil end
    local flags, names = call(pr, "getFlagsList"), call(pr, "getPropertyNames")
    if not flags and not names then return true end
    return (tonumber(call(flags, "size")) or 0) + (tonumber(call(names, "size")) or 0) > 0
end
function B.look()
    if B.useLook then return B.useLook end
    for _, q in ipairs(B.LOOKS) do
        local ok = true
        for _, n in ipairs(q) do if not B.known(n) then ok = false end end
        if ok then B.useLook = q; return q end
    end
    K.logOnce("look", "Bunker", "none of the wall pictures is known to the game")
    return nil
end
local function put(sq, sprite, tag)
    local o = IsoObject.new(getCell(), sq, sprite)
    if tag then o:getModData().TWID_bk = tag end
    call(o, "createContainersFromSpriteProperties")
    return o
end
local function place(sq, o)
    sq:AddTileObject(o)
    if isServer and isServer() then call(o, "transmitCompleteItemToClients") end
end
local function firstSprite(l)
    for _, n in ipairs(l) do if B.known(n) then return n end end
    return B.CRATE
end
-- a cupboard: a picture without a container in it gives way to a crate
function B.box(sq, sprites, tag)
    local o = put(sq, firstSprite(sprites), tag)
    if (tonumber(call(o, "getContainerCount")) or 0) == 0 then o = put(sq, B.CRATE, tag) end
    return o
end
function B.addTo(o, types)
    local c = call(o, "getContainerByIndex", 0)
    if not c then return 0 end
    local n = 0
    for _, t in ipairs(types) do
        local it = call(c, "AddItem", t)
        if it then n = n + 1 else K.logOnce("item:" .. t, "Bunker", "the game has no item %s", t) end
    end
    call(c, "setExplored", true)
    return n
end
function B.pickItems(cfg, kind, depth)
    local out, all = {}, 0
    for _, q in ipairs(kind.items) do all = all + q[3] end
    for _ = 1, 3 + math.floor(depth / 2) do
        local at, pick = K.rand(1, all), nil
        for _, q in ipairs(kind.items) do
            if not pick and at <= q[3] then pick = q end
            at = at - q[3]
        end
        local times = 0.6 * K.Loot.times(cfg, pick[2])
        local n = math.floor(times)
        if K.rand(1, 1000) <= (times - n) * 1000 then n = n + 1 end
        for _ = 1, n do out[#out + 1] = pick[1] end
    end
    return out
end

-- ------------------------------------------------------------------ building, a piece at a time -> true when all is there
function B.finish(a, i)
    local b = a.bk
    local f, z = b.f[i], b.z - i + 1
    local boxes, items = 0, 0
    for n = 1, 9 do
        local kind = B.KINDS[f.room[n]]
        if kind then
            local l = B.places(f, n)
            for j = 1, math.min(kind.boxes, #l) do
                local sq = Z.square(b.x + l[j][1], b.y + l[j][2], z)
                if sq and #things(sq, "getObjects") <= 2 then
                    local o = B.box(sq, kind.box, "box")
                    items = items + B.addTo(o, B.pickItems(a.cfg, kind, i))
                    boxes = boxes + 1
                    place(sq, o)
                    call(sq, "RecalcAllWithNeighbours", true)
                end
            end
        end
    end
    -- the machine and the strong box behind it
    if i == b.n then
        local x, y = B.spot(b, i, "down")
        local sq, sq2 = Z.square(x, y, z), Z.square(x + 2, y, z)
        if sq then place(sq, put(sq, firstSprite(B.MACHINE), "core")); call(sq, "RecalcAllWithNeighbours", true) end
        if sq2 then place(sq2, B.box(sq2, { B.CRATE }, "vault")); call(sq2, "RecalcAllWithNeighbours", true) end
    end
    local made = B.wave(a, i, K.floorZombies(a.cfg, i))
    a.lootBoxes, a.lootItems = (a.lootBoxes or 0) + boxes, (a.lootItems or 0) + items
    LOG("area %s: floor %d of %d is ready at %d,%d,%d: %d container(s), %d thing(s), %d zombie(s)", a.id, i, b.n, b.x, b.y, z, boxes, items, made)
end
-- n zombies in the rooms of a floor; never where people come in
function B.wave(a, i, n)
    local b = a.bk
    local f, z, made = b.f[i], b.z - i + 1, 0
    for _ = 1, n * 6 do
        if made >= n then break end
        local r = K.rand(1, 9)
        if r ~= f.from then
            local x1, y1, x2, y2 = B.rect(f, r)
            local x, y = b.x + K.rand(x1 + 1, x2 - 2), b.y + K.rand(y1 + 1, y2 - 2)
            local near = false
            for _, p in ipairs(select(2, K.Server.online())) do if B.near(p, x, y, z, 8) then near = true end end
            if not near and Z.usable(Z.square(x, y, z)) then made = made + Z.make(a, x, y, z) end
        end
    end
    return made
end
function B.build(store, a)
    local b = a.bk
    if b.built then return true end
    if b.bad or not B.loaded(b) then return false end
    local look = B.look()
    -- an older bunker of ours is still in the ground here: away with it first
    if not b.z then
        for i, r in ipairs(store.bunkers) do
            if not store.areas[r.a] and math.abs(r.x - b.x) <= B.SIZE and math.abs(r.y - b.y) <= B.SIZE then B.clear(store, i, r); return false end
        end
    end
    if look and not b.z then
        b.z = B.findZ(store, b)
        if b.z then
            store.bunkers[#store.bunkers + 1] = { x = b.x, y = b.y, z = b.z, n = b.n, a = a.id }
            local x, y, z = B.spot(b, 1, "up")
            a.exits = { { x = x, y = y, z = z, ok = true } }
            b.at = 0
            LOG("area %s: building %d floor(s) at %d,%d, floor 1 at %d", a.id, b.n, b.x, b.y, b.z)
        end
    end
    if not b.z then
        b.bad = true
        LOG("area %s: no bunker can be built here, choose another place", a.id)
        K.Server.note("IGUI_TWID_Note_nobunker", a.name, nil, true)
        return false
    end
    local cell, side = getCell(), B.SIZE + 1
    for _ = 1, B.STEP do
        local i = math.floor(b.at / (side * side)) + 1
        local at = b.at - (i - 1) * side * side
        local dx = math.floor(at / side)
        local dy = at - dx * side
        local x, y, z = b.x + dx, b.y + dy, b.z - i + 1
        local inside = dx < B.SIZE and dy < B.SIZE
        local n, w = B.walls(b.f[i], dx, dy)
        local sq = Z.square(x, y, z)
        if sq then B.wipe(sq) end
        if inside or n or w then
            sq = sq or cell:createNewGridSquare(x, y, z, true)
            if not sq then b.bad = true; LOG("area %s: the game gave no square at %d,%d,%d", a.id, x, y, z); return false end
            if inside then sq:addFloor(look[1]) end
            if n or w then place(sq, IsoObject.new(cell, sq, n and w and look[4] or n and look[2] or look[3])) end
            call(sq, "RecalcAllWithNeighbours", true)
        end
        b.at = b.at + 1
        if at == side * side - 1 then
            B.rooms(b, i)
            B.finish(a, i)
            if i == b.n then
                b.built, b.at = true, nil
                K.Server.dirty = true
                return true
            end
            break
        end
    end
    return false
end
-- tell the game that this is indoors (no rain, no daylight). Without the
-- game's room editor it still works, it only looks less like a cellar.
function B.rooms(b, i)
    if not BuildingRoomsEditor or not getWorld then return false end
    local z = b.z - i + 1
    local key = b.x .. ":" .. b.y .. ":" .. z
    B.roomBad = B.roomBad or {}
    if B.roomBad[key] then return false end
    local ok, err = pcall(function()
        local meta = getWorld():getMetaGrid()
        local def = meta:getRoomAt(b.x, b.y, z)
        if not def then
            BuildingRoomsEditor.Reset()
            local ed = BuildingRoomsEditor.getInstance()
            if not ed:canAddRoomRectangle(nil, b.x, b.y, B.SIZE, B.SIZE, z) then error("the place is taken") end
            local r = ed:createBuilding():createRoom(z)
            r:setName(B.ROOM)
            r:addRectangle(b.x, b.y, B.SIZE, B.SIZE)
            if not ed:isValid() then error("not valid: " .. tostring(ed:getInvalidString())) end
            ed:applyChanges(false)
            BuildingRoomsEditor.Reset()
            def = meta:getRoomAt(b.x, b.y, z)
        end
        if not def or def:getName() ~= B.ROOM then error("another room is there") end
        local room = def:getIsoRoom()
        for x = b.x, b.x + B.SIZE - 1 do
            for y = b.y, b.y + B.SIZE - 1 do
                local sq = Z.square(x, y, z)
                if sq and sq:getRoomDef() ~= def then
                    sq:setRoomID(def:getID())
                    sq:setRoom(room)
                    sq:RecalcProperties()
                end
            end
        end
    end)
    if not ok then
        B.roomBad[key] = true
        pcall(BuildingRoomsEditor.Reset)
        LOG("floor at %d,%d,%d stays without a room: %s", b.x, b.y, z, tostring(err))
    end
    return ok
end

-- ------------------------------------------------------------------ what players do there
B.CMD = {}
-- up or down a hatch
function B.CMD.hatch(p, name, args, a)
    local b = a.bk
    local i = B.floorOf(b, p:getZ())
    local down = args.dir == "down"
    local to = down and i + 1 or i - 1
    if not b.f[i] or not b.f[to] then return end
    local x, y, z = B.spot(b, i, down and "down" or "up")
    if not B.near(p, x, y, z) then return K.Server.say(p, "IGUI_TWID_Why_hatch", nil, nil, true) end
    local tx, ty, tz = B.spot(b, to, down and "up" or "down")
    for _, o in ipairs({ { 1, 1 }, { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { -1, -1 }, { 0, 0 } }) do
        if Z.usable(Z.square(tx + o[1], ty + o[2], tz)) then
            K.toClient(p, "jump", { x = tx + o[1], y = ty + o[2], z = tz })
            LOG("%s goes from floor %d to %d of %s", name, i, to, a.id)
            return
        end
    end
    K.Server.say(p, "IGUI_TWID_Why_unknown", nil, nil, true)
end
function B.CMD.core(p, name, args, a)
    local b = a.bk
    if b.done or b.core or B.floorOf(b, p:getZ()) ~= b.n then return end
    local x, y, z = B.spot(b, b.n, "down")
    if not B.near(p, x, y, z) then return K.Server.say(p, "IGUI_TWID_Why_hatch", nil, nil, true) end
    b.core = { left = B.HOLD_MS, by = name, wave = 0 }
    LOG("%s switches the machine of %s off", name, a.id)
    B.tell(a, "IGUI_TWID_Msg_core", name)
    K.Server.dirty = true
end
-- everybody of this trip who is below
function B.people(store, a, map)
    local l = {}
    for name, t in pairs(store.people) do
        local p = map[name]
        if p and t.area == a.id and K.Missions.inTrip(t) and p:getZ() < -0.5 and not call(p, "isDead") then l[#l + 1] = { name = name, p = p } end
    end
    return l
end
function B.tell(a, key, a1, bad)
    for _, q in ipairs(B.people(K.Server.store(), a, (K.Server.online()))) do K.Server.say(q.p, key, a1, nil, bad) end
end
function B.hold(store, a, map, dt)
    local b = a.bk
    local c = b.core
    if not c or b.done then return end
    local x, y, z = B.spot(b, b.n, "down")
    local here = nil
    for _, q in ipairs(B.people(store, a, map)) do if B.near(q.p, x, y, z, B.HOLD_REACH) then here = q.p end end
    if c.here ~= (here ~= nil) then c.here = here ~= nil; K.Server.dirty = true end
    if not here then return end
    c.left = c.left - dt
    -- it is loud: a few come at once, and more every 20 seconds
    if c.wave <= 0 then
        c.wave = 20000
        local n = B.wave(a, b.n, math.max(1, math.floor(K.floorZombies(a.cfg, b.n) / 4)))
        if addSound then pcall(addSound, here, x, y, z, 45, 45) end
        LOG("area %s: %d more zombie(s) because of the noise, %d s to go", a.id, n, c.left / 1000)
    end
    c.wave = c.wave - dt
    if c.left > 0 then return end
    b.done, b.core = true, nil
    a.exits[#a.exits + 1] = { x = x, y = y, z = z, ok = true }
    B.fillVault(a, #B.people(store, a, map))
    LOG("area %s: the machine is off", a.id)
    K.Missions.onCore(store, a, B.people(store, a, map))
    K.Server.note("IGUI_TWID_Note_core", a.name)
    K.Server.dirty = true
end
-- the strong box: once BunkerReward for everybody below, and a little for all
function B.fillVault(a, heads)
    local b = a.bk
    local x, y, z = B.spot(b, b.n, "down")
    local sq = Z.square(x + 2, y, z)
    for _, o in ipairs(sq and things(sq, "getObjects") or {}) do
        local md = call(o, "getModData")
        if md and md.TWID_bk == "vault" then
            local l = {}
            local function add(list, n) for _, q in ipairs(list) do for _ = 1, q[2] * n do l[#l + 1] = q[1] end end end
            add(B.VAULT, 1)
            add(K.Missions.reward("BunkerReward"), math.max(1, heads))
            local c = call(o, "getContainerByIndex", 0)
            local seen = {}
            for _, it in ipairs(c and things(c, "getItems") or {}) do seen[it] = true end
            local n = B.addTo(o, l)
            if isServer and isServer() and sendAddItemToContainer then
                for _, it in ipairs(c and things(c, "getItems") or {}) do if not seen[it] then pcall(sendAddItemToContainer, c, it) end end
            end
            LOG("area %s: %d thing(s) in the strong box", a.id, n)
            return n
        end
    end
    LOG("area %s: the strong box is not there", a.id)
    return 0
end

-- ------------------------------------------------------------------ the clock, every half second
function B.tick(store, now, map, players)
    local dt = B.at and math.min(2000, now - B.at) or 0
    B.at = now
    for _, a in pairs(store.areas) do
        local b = a.bk
        if b and not a.over and not b.built and not b.bad then
            for _, p in ipairs(players) do
                if not b.built and not b.bad and K.dist(p.x, p.y, a.x, a.y) < 40 then B.build(store, a); break end
            end
        end
        if b then B.hold(store, a, map, dt) end
    end
    for i = #store.bunkers, 1, -1 do
        local r = store.bunkers[i]
        if not store.areas[r.a] and B.loaded(r) then
            local inside = false
            for _, p in ipairs(players) do if p.z < -0.5 and B.within(r, p.x, p.y) then inside = true end end
            if not inside then B.clear(store, i, r) end
        end
    end
end
function B.clear(store, i, r)
    local side = B.SIZE + 1
    r.at = r.at or 0
    for _ = 1, B.STEP do
        local f = math.floor(r.at / (side * side))
        local at = r.at - f * side * side
        local dx = math.floor(at / side)
        B.wipe(Z.square(r.x + dx, r.y + at - dx * side, r.z - f))
        r.at = r.at + 1
        if r.at >= side * side * r.n then
            table.remove(store.bunkers, i)
            LOG("the bunker of %s at %d,%d is taken away", tostring(r.a), r.x, r.y)
            return
        end
    end
end
-- what a client needs to know
function B.state(a)
    local b = a.bk
    if not b then return nil end
    return { x = b.x, y = b.y, z = b.z, n = b.n, f = b.built and b.f or nil, built = b.built, bad = b.bad, done = b.done, core = b.core and { left = b.core.left, here = b.core.here } or nil }
end

return B
