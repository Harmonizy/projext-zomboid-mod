--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 27 Mechanic (Welding + Mechanics)
--
--   Car Diagnosis     right-click a car: what is worn, broken or missing
--                     (client/RNR_Things.lua)
--   Quick Assembly    taking parts off and putting them on: 15 percent less time
--   Part Recovery     a car part that is worn out becomes material
--   Body Plates       hood, doors or trunk lid with plates: a quarter of what
--                     a crash costs them comes back
--   Overhaul          ULTIMATE: up to five worn parts of one car, each with
--                     half as much again as a normal repair, for real parts
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
K.Mechanic = K.Mechanic or {}
local J = K.Mechanic
local function LOG(fmt, ...) K.log("Mechanic", fmt, ...) end
local ID = "bodywork_mechanic."
local FAST, PARTS, PLATE, ALL = ID .. "quick_assembly", ID .. "part_recovery", ID .. "body_plates", ID .. "overhaul"
J.FASTER, J.BACK, J.MOST, J.WORN, J.HEAL = 0.15, 25, 5, 0.5, 1.5
local function num(o, m) return tonumber(call(o, m)) end

FX.def(ID .. "vehicle_diagnosis", {})
FX.def(FAST, {})
FX.work({ "ISInstallVehiclePart", "ISUninstallVehiclePart" }, FAST, function() return J.FASTER end)

-- ------------------------------------------------------------------ worn out parts you carry
FX.def(PARTS, {})
local NOT = N.set({ "CarBattery1", "CarBattery2", "CarBattery3", "CarBatteryCharger", "EngineParts", "LugWrench", "Jack", "TirePump", "TireIron" })
function J.isPart(it, t)
    t = t or tostring(call(it, "getFullType"))
    return not NOT[t] and not t:find("Tire", 1, true) and call(it, "getDisplayCategory") == "VehicleMaintenance" and (num(it, "getConditionMax") or 0) > 0 and (num(it, "getActualWeight") or 0) >= 1
end
function J.recover(it)
    local t = tostring(call(it, "getFullType"))
    local kg = num(it, "getActualWeight") or 1
    if t:find("Seat", 1, true) then return { { "Base.ScrapMetal", 1 }, { "Base.RippedSheets", 4 } } end
    if t:find("Window", 1, true) or t:find("Windshield", 1, true) then return { { "Base.BrokenGlass", 3 } } end
    return { { "Base.ScrapMetal", math.max(1, math.min(5, math.floor(kg / 4 + 0.5))) }, { "Base.Screws", 2 } }
end
M.itemWork(PARTS, {
    sec = 6, tool = M.tool("wrench"),
    test = function(p, it)
        if not J.isPart(it) then return false, "IGUI_RNR_Why_noPart" end
        if (num(it, "getCondition") or 0) >= num(it, "getConditionMax") * J.WORN then return false, "IGUI_RNR_Why_partGood" end
        return true
    end,
    run = function(p, e, it)
        local list, all, name = J.recover(it), 0, N.name(it)
        if it == call(p, "getPrimaryHandItem") or it == call(p, "getSecondaryHandItem") then call(p, "removeFromHands", it) end
        N.remove(p, it)
        for _, q in ipairs(list) do for _ = 1, q[2] do if N.give(p, q[1]) then all = all + 1 end end end
        FX.xp(p, "Mechanics", 10)
        LOG("%s took %s apart: %d piece(s)", K.nameOf(p), name, all)
        return true, "IGUI_RNR_Msg_salvage", tostring(all)
    end,
})

-- ------------------------------------------------------------------ the car next to you: its parts as "car id:part"
local function carId(v) return string.format("%.0f", num(v, "getId") or -1) end
local function find(p, id, test)
    local car, name = tostring(id):match("^(%-?%d+):(.+)$")
    local v = M.vehicle(p)
    if not v or carId(v) ~= car then return nil end
    local part = call(v, "getPartById", name)
    return part and test(part) and part or nil
end
function J.partName(id)
    local k = "IGUI_VehiclePart" .. id
    local s = getText and getText(k) or k
    return s ~= k and s or id
end
function J.body(part)
    local id = tostring(call(part, "getId"))
    return (id == "EngineDoor" or id == "TrunkDoor" or id == "DoorRear" or id:sub(1, 4) == "Door") and call(part, "getInventoryItem") ~= nil
end
local function noteOf(part) local md = call(part, "getModData"); return md and type(md.RNR_plate) == "table" and md.RNR_plate or nil end
local function partItem(part) return string.format("%.0f", num(call(part, "getInventoryItem"), "getID") or 0) end
function J.plated(part)
    local n = noteOf(part)
    return n ~= nil and n.id == partItem(part)
end
FX.def(PLATE, {})
do
    local q = {
        sec = 8, tool = M.tool("torch"), ic = "ic_shield", none = "IGUI_RNR_Bn_none_car",
        needs = { M.need("sheetmetal", "iron", { "SmallSheetMetal", "SheetMetal" }, 2), M.need("rods", "fire", "WeldingRods", 1, true), M.need("torch", "fire", "BlowTorch", 2, true) },
        test = function(p, part)
            if not part or not J.body(part) then return false, "IGUI_RNR_Why_noPart" end
            if J.plated(part) then return false, "IGUI_RNR_Why_plated" end
            return true
        end,
        run = function(p, e, part)
            local v = call(part, "getVehicle") or M.vehicle(p)
            call(part, "getModData").RNR_plate = { id = partItem(part), c = num(part, "getCondition") or 0, by = K.nameOf(p) }
            call(v, "transmitPartModData", part)
            FX.xp(p, "MetalWelding", 15)
            LOG("%s put plates on %s", K.nameOf(p), tostring(call(part, "getId")))
            return true, "IGUI_RNR_Msg_plate"
        end,
    }
    q.list = function(p)
        local out, v = {}, M.vehicle(p)
        for _, part in ipairs(v and M.parts(v) or {}) do
            if q.test(p, part) then
                local id = tostring(call(part, "getId"))
                out[#out + 1] = { id = carId(v) .. ":" .. id, name = J.partName(id), t = tostring(call(call(part, "getInventoryItem"), "getFullType")), ic = "ic_door", bar = (num(part, "getCondition") or 0) / 100 }
            end
        end
        return out
    end
    q.find = function(p, id) return find(p, id, J.body) end
    N.work(PLATE, q)
end
-- a plated part lost something: a quarter comes back. The cars people sit in or stand by.
function J.look(v)
    for _, part in ipairs(M.parts(v)) do
        local n = noteOf(part)
        if n then
            local c = num(part, "getCondition") or 0
            if n.id ~= partItem(part) then
                call(part, "getModData").RNR_plate = nil
                call(v, "transmitPartModData", part)
            elseif c < n.c then
                local back = c > 0 and math.floor((n.c - c) * J.BACK / 100 + 0.5) or 0
                if back > 0 then
                    call(part, "setCondition", c + back)
                    call(v, "transmitPartCondition", part)
                    K.logOnce("plate", "Mechanic", "plates took part of a crash (%d of %.0f) (logged once)", back, n.c - c)
                end
                n.c = c + back
            else n.c = c end
        end
    end
end
M.SWEEPS[#M.SWEEPS + 1] = function(p)
    local v = call(p, "getVehicle") or M.vehicle(p)
    if v then J.look(v) end
end

-- ------------------------------------------------------------------ overhaul
-- what one part takes: { types }, and how much a normal repair of it gives
J.TAKES = { engine = N.set({ "EngineParts" }), body = N.set({ "SheetMetal", "SmallSheetMetal", "ScrapMetal" }), other = N.set({ "ScrapMetal", "EngineParts" }) }
function J.takes(q)
    if q.id == "Engine" then return J.TAKES.engine end
    if J.body(q.part) then return J.TAKES.body end
    return J.TAKES.other
end
function J.worst(v)
    local list = {}
    for _, part in ipairs(M.parts(v)) do
        local q = M.partState(part)
        if q and not q.gone and q.c < 100 and not q.id:find("Window", 1, true) and not q.id:find("Windshield", 1, true) and not q.id:find("Battery", 1, true) and not q.id:find("Tire", 1, true) then list[#list + 1] = q end
    end
    table.sort(list, function(a, b) if a.c ~= b.c then return a.c < b.c end return a.id < b.id end)
    return list
end
-- a spare for one of the parts that need it (no worn part: the car is good, and that is said when pressed)
function J.spare(p)
    local v = M.vehicle(p)
    local list = v and J.worst(v) or {}
    for _, q in ipairs(list) do if #N.find(p, J.takes(q)) > 0 then return true end end
    if v then return #list == 0 end
    for _, set in pairs(J.TAKES) do if #N.find(p, set) > 0 then return true end end
    return false
end
function J.heal(p) return (15 + 2.5 * (tonumber(call(p, "getPerkLevel", K.perk("Mechanics"))) or 0)) end
FX.def(ALL, {
    cd = 1800, lack = N.lacks({ tool = M.tool("wrench") }, { { "ic_car", "car", function(p) return M.vehicle(p) ~= nil end }, { "ic_gear", "spare", J.spare } }),
    use = function(p)
        local v = M.vehicle(p)
        if not v then return false, "IGUI_RNR_Why_noCar" end
        if not N.has(p, M.TOOLS.wrench) then return false, "IGUI_RNR_Why_noWrench" end
        local list = J.worst(v)
        if #list == 0 then return false, "IGUI_RNR_Why_carGood" end
        local done, gain = 0, 0
        for _, q in ipairs(list) do
            local have = done < J.MOST and N.find(p, J.takes(q))[1] or nil
            if have then
                N.remove(p, have)
                local to = math.min(100, math.floor(q.c + J.heal(p) * J.HEAL + 0.5))
                call(q.part, "setCondition", to)
                call(v, "transmitPartCondition", q.part)
                if q.item then call(v, "transmitPartItem", q.part) end
                local n = noteOf(q.part)
                if n then n.c = to end
                done, gain = done + 1, gain + to - q.c
            end
        end
        if done == 0 then return false, "IGUI_RNR_Why_noSpare" end
        call(v, "updatePartStats")
        FX.xp(p, "Mechanics", 10 * done)
        LOG("%s overhauled a car: %d part(s), %.0f points together", K.nameOf(p), done, gain)
        return true, "IGUI_RNR_Msg_overhaul", tostring(done), string.format("%.0f", gain)
    end,
})

return J
