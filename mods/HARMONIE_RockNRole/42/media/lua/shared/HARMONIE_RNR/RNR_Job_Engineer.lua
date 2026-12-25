--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 28 Electrical Engineer (Mechanics + Electrical)
--
--   Power Check        right-click a generator: fuel, state, what uses it and
--                      how long it lasts (client/RNR_Things.lua)
--   Power Saving       tune a generator: 10 percent of the fuel it burns is
--                      saved
--   Backup Power       a pack made of a car battery; it keeps the charge
--   Power Distribution link a pack to a generator: nearly out of fuel, it runs
--                      on from the pack
--   Emergency Grid     ULTIMATE: power from a pack or the battery of the car
--                      beside you, up to 15 minutes, until it is empty
--
-- The grid is a real generator of the game that we put down, keep fed and take
-- away again, so its range is the game's own (server setting
-- GeneratorTileRange). Out of doors only: the game's generators poison the
-- air of a room.
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
K.Engineer = K.Engineer or {}
local J = K.Engineer
local function LOG(fmt, ...) K.log("Engineer", fmt, ...) end
local ID = "auto_electrician."
local SAVE, PACK, LINK, GRID = ID .. "power_efficiency", ID .. "auxiliary_battery", ID .. "power_distribution", ID .. "emergency_grid"
J.PACK, J.SAVED, J.LOW, J.PER = "Base.RNR_BatteryPack", 0.10, 1, 10       -- a full pack = 10 units of fuel
J.GRID = { sec = 900, fuel = 5, item = "Base.Generator" }
local function num(o, m) return tonumber(call(o, m)) end
local function srv() return isServer ~= nil and isServer() == true end
function J.isGen(o) return o ~= nil and instanceof(o, "IsoGenerator") end
local function place(o) local x, y, z = FX.pos(call(o, "getSquare")); return x, y, z, string.format("%.0f,%.0f,%.0f", x, y, z) end

FX.def(ID .. "electrical_diagnosis", {})

-- ------------------------------------------------------------------ generators we look after: by their place, saved with the world
function J.known() local d = S.store(); d.gens = d.gens or {}; return d.gens end
function J.genAt(x, y, z)
    local list = call(M.square(x, y, z), "getObjects")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do if J.isGen(list:get(i)) then return list:get(i) end end
    return nil
end
local function keep(o)
    local x, y, z, key = place(o)
    J.known()[key] = { x, y, z }
end
FX.def(SAVE, {})
local WIRE = M.need("wire", "energy", "ElectricWire", 1)
local ELEC = function(n) return M.need("elec", "gear", "ElectronicsScrap", n) end
M.placeWork(SAVE, {
    sec = 6, fits = J.isGen, icon = function() return "ic_energy" end, tool = M.tool("screwdriver"), needs = { ELEC(2), WIRE }, none = "IGUI_RNR_Bn_none_gen",
    test = function(p, o)
        if (M.has(o) or {}).grid then return false, "IGUI_RNR_Why_isGrid" end
        if (M.has(o) or {}).save then return false, "IGUI_RNR_Why_tuned" end
        return true
    end,
    run = function(p, e, o)
        M.mark(o, function(n) n.save, n.fuel, n.by = J.SAVED, num(o, "getFuel") or 0, K.nameOf(p) end)
        keep(o)
        FX.xp(p, "Electricity", 15)
        LOG("%s tuned a generator", K.nameOf(p))
        return true, "IGUI_RNR_Msg_tuned"
    end,
})

-- ------------------------------------------------------------------ the pack: made from one battery, the charge stays
FX.def(PACK, {})
M.itemWork(PACK, {
    sec = 7, tool = M.tool("screwdriver"), needs = { ELEC(3), WIRE },
    test = function(p, it)
        local t = tostring(call(it, "getFullType"))
        if not N.fits(M.CELLS, it, t) or t == J.PACK then return false, "IGUI_RNR_Why_noBattery" end
        return true
    end,
    run = function(p, e, it)
        local c = M.charge(it)
        N.remove(p, it)
        local new = N.give(p, J.PACK, function(q) call(q, "setUsedDelta", c) end)
        if not new then return false, "IGUI_RNR_Why_noBattery" end
        FX.xp(p, "Electricity", 15)
        LOG("%s made a battery pack (%.0f percent)", K.nameOf(p), c * 100)
        return true, "IGUI_RNR_Msg_pack", string.format("%.0f", c * 100)
    end,
})

-- ------------------------------------------------------------------ a pack behind a generator
FX.def(LINK, {})
local PACKS = { [J.PACK] = true }
-- the fullest pack you carry
function J.best(p)
    local best
    for _, it in ipairs(N.find(p, PACKS, true)) do if not best or M.charge(it) > M.charge(best) then best = it end end
    return best
end
M.placeWork(LINK, {
    sec = 6, fits = J.isGen, icon = function() return "ic_energy" end, tool = M.tool("screwdriver"), none = "IGUI_RNR_Bn_none_gen",
    needs = { WIRE, { types = PACKS, n = 1, ic = "ic_energy", key = "IGUI_RNR_Need_pack" } },
    test = function(p, o)
        if (M.has(o) or {}).grid then return false, "IGUI_RNR_Why_isGrid" end
        if ((M.has(o) or {}).back or 0) > 0 then return false, "IGUI_RNR_Why_linked" end
        return true
    end,
    run = function(p, e, o)
        local pack = J.best(p)
        local c = pack and M.charge(pack) or 0
        if c < 0.1 then return false, "IGUI_RNR_Why_packEmpty" end
        M.mark(o, function(n) n.back, n.by = c * J.PER, K.nameOf(p) end)
        keep(o)
        FX.xp(p, "Electricity", 20)
        LOG("%s linked a pack to a generator (%.1f units)", K.nameOf(p), c * J.PER)
        -- N.pay takes the first pack it finds: when that is another one, that other one keeps its charge
        local first = N.find(p, PACKS)[1]
        if first ~= pack then M.setCharge(p, pack, M.charge(first)) end
        return true, "IGUI_RNR_Msg_linked", string.format("%.0f", c * 100)
    end,
})
-- once every few seconds: part of the burnt fuel back, the pack when it runs dry
function J.look(o, n)
    local fuel = num(o, "getFuel") or 0
    if n.save and n.fuel and fuel < n.fuel then
        fuel = fuel + (n.fuel - fuel) * n.save
        call(o, "setFuel", fuel)
    end
    if (tonumber(n.back) or 0) > 0 and fuel <= J.LOW then
        local add = math.min(1, n.back)
        n.back = n.back - add
        fuel = fuel + add
        call(o, "setFuel", fuel)
        if call(o, "isActivated") ~= true and call(o, "isConnected") == true and (num(o, "getCondition") or 0) > 0 then call(o, "setActivated", true) end
        call(o, "sync")
        LOG("a generator runs on its pack (%.1f units left)", n.back)
        if n.back <= 0.01 then n.back = nil end
        if srv() then call(o, "transmitModData") end
    end
    n.fuel = fuel
end
function J.lookAll()
    local now = K.nowMs()
    if now < (J.at or 0) then return end
    J.at = now + M.SWEEP_MS - 500
    local list = J.known()
    for _, key in ipairs(FX.keys(list)) do
        local q = list[key]
        if M.square(q[1], q[2], q[3]) then
            local o = J.genAt(q[1], q[2], q[3])
            local n = o and M.has(o)
            if n and (n.save or n.back) then J.look(o, n) else list[key] = nil end
        end
    end
    -- a grid that nobody runs any more (the game was closed): away with it
    local d = S.store()
    for _, key in ipairs(FX.keys(d.grids or {})) do
        local q = d.grids[key]
        if not J.live[key] and M.square(q[1], q[2], q[3]) then
            J.drop(q)
            d.grids[key] = nil
            LOG("an old emergency grid at %s was taken away", key)
        end
    end
end
M.SWEEPS[#M.SWEEPS + 1] = function() J.lookAll() end

-- ------------------------------------------------------------------ the grid
J.live = J.live or {}
function J.drop(q)
    local o = J.genAt(q[1], q[2], q[3])
    if not o or not (M.has(o) or {}).grid then return false end
    call(o, "setActivated", false)
    call(o, "remove")
    return true
end
-- where the power comes from: a pack you carry, else the battery of the car beside you
function J.source(p)
    local pack = J.best(p)
    if pack and M.charge(pack) >= 0.05 then return { item = pack, c = M.charge(pack) } end
    local v = M.vehicle(p)
    local part = v and call(v, "getPartById", "Battery")
    local it = part and call(part, "getInventoryItem")
    if it and M.charge(it) >= 0.05 then return { item = it, c = M.charge(it), v = v, part = part } end
    return nil
end
function J.drain(p, src, c)
    src.c = math.max(0, c)
    if src.v then
        call(src.item, "setUsedDelta", src.c)
        call(src.v, "transmitPartUsedDelta", src.part)
    else M.setCharge(p, src.item, src.c) end
end
function J.spot(p)
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }) do
        local sq = M.square(x + d[1], y + d[2], z)
        if sq and call(sq, "isOutside") == true and call(sq, "isFree", false) == true and not J.genAt(x + d[1], y + d[2], z) then return sq end
    end
    return nil
end
local function finish(p, o, key)
    J.drop(o.at)
    J.live[o.key] = nil
    local d = S.store()
    if d.grids then d.grids[o.key] = nil end
    FX.tell(p, key)
end
FX.def(GRID, {
    cd = 1800, dur = J.GRID.sec, lack = N.lacks(nil, { { "ic_energy", "power", function(p) return J.source(p) ~= nil end } }),
    use = function(p)
        local src = J.source(p)
        if not src then return false, "IGUI_RNR_Why_noPower" end
        local sq = J.spot(p)
        if not sq then return false, "IGUI_RNR_Why_gridPlace" end
        if not M.allowed(p, sq) then return false, "IGUI_RNR_Why_safehouse" end
        local it = instanceItem and instanceItem(J.GRID.item)
        if not it or not IsoGenerator or not IsoGenerator.new then return false, "IGUI_RNR_Why_gridPlace" end
        call(it, "setCondition", 100)
        call(it, "getModData").fuel = J.GRID.fuel
        local ok, gen = pcall(function() return IsoGenerator.new(it, getCell(), sq) end)
        if not ok or not gen then LOG("the game did not make a generator: %s", tostring(gen)); return false, "IGUI_RNR_Why_gridPlace" end
        call(gen, "getModData").RNR_o = { grid = true, by = K.nameOf(p) }
        call(gen, "setCondition", 100)
        call(gen, "setFuel", J.GRID.fuel)
        if srv() then call(gen, "transmitCompleteItemToClients") end
        call(gen, "setConnected", true)
        call(gen, "setActivated", true)
        call(gen, "sync")
        local x, y, z = FX.pos(sq)
        local key = string.format("%.0f,%.0f,%.0f", x, y, z)
        local d = S.store()
        d.grids = d.grids or {}
        d.grids[key] = { x, y, z }
        J.live[key] = true
        FX.start(p, GRID, { src = src, at = { x, y, z }, key = key, n = 0 })
        LOG("%s: emergency grid at %s, charge %.0f percent", K.nameOf(p), key, src.c * 100)
        return true, "IGUI_RNR_Msg_grid", tostring(math.max(1, math.floor(src.c * J.GRID.sec / 60 + 0.5)))
    end,
    tick = function(p, e, o)
        o.n = o.n + 1
        if o.n % 10 ~= 0 then return end
        local gen = J.genAt(o.at[1], o.at[2], o.at[3])
        local gone = M.square(o.at[1], o.at[2], o.at[3]) ~= nil and not gen
        J.drain(p, o.src, o.src.c - 10 / J.GRID.sec)
        if gone or o.src.c <= 0 then
            FX.stop(p, GRID)
            finish(p, o, "IGUI_RNR_Msg_gridEmpty")
            FX.pushTimes(p, e)
        elseif gen then call(gen, "setFuel", J.GRID.fuel) end
    end,
    done = function(p, e, o) finish(p, o, "IGUI_RNR_Msg_gridEnd") end,
})
-- nobody carries it away or fills a can from it
M.WRAPS[#M.WRAPS + 1] = function(why)
    if J.wrapped then return end
    for _, name in ipairs({ "ISTakeGenerator", "ISPlugGenerator", "ISActivateGenerator", "ISAddFuel" }) do
        local A = _G[name]
        if type(A) == "table" and type(A.isValid) == "function" then
            J.wrapped = true
            local orig = A.isValid
            A.isValid = function(self, ...)
                if self.generator and (M.has(self.generator) or {}).grid then return false end
                return orig(self, ...)
            end
        end
    end
    if J.wrapped then LOG("the generator actions are watched (%s)", why) end
end

return J
