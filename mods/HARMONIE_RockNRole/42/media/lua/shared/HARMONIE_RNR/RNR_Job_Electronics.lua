--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 29 Electronics Technician (Electrical + Glass)
--
--   Circuit Check       right-click a device: what can be taken out of it
--                       (client/RNR_Things.lua)
--   Careful Dismantling 15 percent more often a part, when you take electronics
--                       apart
--   Sensors             builds sensors, up to three on the ground: they tell
--                       you when a zombie comes near, and from where
--   Automation          a sensor that rings switches the lights and radios
--                       around it on for half a minute
--   Surveillance        ULTIMATE, 10 minutes: up to five sensors count the
--                       zombies around them and tell way and number to the
--                       radio you carry
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
K.Electronics = K.Electronics or {}
local J = K.Electronics
local function LOG(fmt, ...) K.log("Electronics", fmt, ...) end
local ID = "lighting_artisan."
local PARTS, SENSOR, AUTO, NET = ID .. "part_extraction", ID .. "sensor_assembly", ID .. "automation", ID .. "surveillance_network"
J.MORE, J.ITEM, J.MOST, J.NETMOST = 0.15, "Base.RNR_Sensor", 3, 5
J.HEAR, J.QUIET, J.LIGHT_R, J.LIGHT_SEC, J.NET_R = 5, 30000, 5, 30, 12
J.RADIO = N.set({ "WalkieTalkie1", "WalkieTalkie2", "WalkieTalkie3", "WalkieTalkie4", "WalkieTalkie5", "WalkieTalkieMakeShift", "ManPackRadio" })

FX.def(ID .. "circuit_check", {})

-- ------------------------------------------------------------------ parts
FX.def(PARTS, {})
J.PART = N.set({ "ElectronicsScrap", "Amplifier", "ElectricWire", "LightBulb", "RadioReceiver", "RadioTransmitter", "Receiver", "MotionSensor", "Battery" })
M.SCRAP[#M.SCRAP + 1] = { ab = PARTS, fn = function(p, props, item) return J.PART[item] and J.MORE or 0 end }
N.on("recipe", PARTS, function(p, name, new)
    if not K.RECIPES.electro[name] or FX.rand(100) >= K.capped("Yield", J.MORE) * 100 then return end
    if N.give(p, "Base.ElectronicsScrap") then FX.tell(p, "IGUI_RNR_Msg_extraPart") end
end)

-- ------------------------------------------------------------------ sensors
FX.def(SENSOR, {})
N.craft(SENSOR, {
    { id = "sensor", out = J.ITEM, ic = "ic_eye", sec = 6, tool = M.tool("screwdriver"), xp = { "Electricity", 15 },
        needs = { M.need("motion", "eye", "MotionSensor", 1), M.need("elec", "gear", "ElectronicsScrap", 2), M.need("wire", "energy", "ElectricWire", 1) } },
})
function J.lying(sq)
    local list = call(sq, "getWorldObjects")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        if tostring(call(call(list:get(i), "getItem"), "getFullType")) == J.ITEM then return true end
    end
    return false
end
function J.most(p) return FX.running(p, NET) and J.NETMOST or J.MOST end
S.H.sensorSet = function(p, e, args)
    if not K.has(p, SENSOR) then return end
    local it, sq = N.byId(p, args.id), call(p, "getCurrentSquare")
    if not it or not sq or tostring(call(it, "getFullType")) ~= J.ITEM then return end
    e.sensors = e.sensors or {}
    local most = K.has(p, NET) and J.NETMOST or J.MOST
    if #e.sensors >= most then return FX.tell(p, "IGUI_RNR_Why_sensors", tostring(most), nil, true) end
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for _, a in ipairs(e.sensors) do if a[1] == x and a[2] == y and a[3] == z then return FX.tell(p, "IGUI_RNR_Why_alarmHere", nil, nil, true) end end
    N.remove(p, it)
    call(sq, "AddWorldInventoryItem", J.ITEM, 0.5, 0.5, 0)
    e.sensors[#e.sensors + 1] = { x, y, z }
    LOG("%s put a sensor down at %d, %d, %d (%d)", K.nameOf(p), x, y, z, #e.sensors)
    FX.tell(p, "IGUI_RNR_Msg_sensorSet", tostring(#e.sensors), tostring(most))
    K.toClient(p, "marks", FX.marksOf(p, e))
end

-- ------------------------------------------------------------------ lights and radios around a sensor
FX.def(AUTO, {})
J.lit = J.lit or {}               -- what we switched on: { o, radio, at }
function J.on(o)
    if instanceof(o, "IsoLightSwitch") then return call(o, "isActivated") == true, false end
    if instanceof(o, "IsoWaveSignal") then return call(call(o, "getDeviceData"), "getIsTurnedOn") == true, true end
    return nil
end
function J.switch(o, radio, want)
    if J.on(o) == want then return false end
    if radio then call(call(o, "getDeviceData"), "setIsTurnedOn", want)
    elseif want and call(o, "canSwitchLight") ~= true then return false
    else call(o, "toggle") end
    return J.on(o) == want
end
function J.around(a, fn)
    for x = a[1] - J.LIGHT_R, a[1] + J.LIGHT_R do
        for y = a[2] - J.LIGHT_R, a[2] + J.LIGHT_R do
            local list = call(M.square(x, y, a[3]), "getObjects")
            for i = 0, (tonumber(call(list, "size")) or 0) - 1 do fn(list:get(i)) end
        end
    end
end
function J.lights(a)
    local n, till = 0, K.nowMs() + J.LIGHT_SEC * 1000
    for _, q in ipairs(J.lit) do if q.key == a[1] .. "," .. a[2] then q.at = till end end
    J.around(a, function(o)
        local on, radio = J.on(o)
        if on == false and J.switch(o, radio, true) then
            n = n + 1
            J.lit[#J.lit + 1] = { o = o, radio = radio, at = till, key = a[1] .. "," .. a[2] }
        end
    end)
    return n
end
function J.dark()
    local keep = {}
    for _, q in ipairs(J.lit) do
        if K.nowMs() < q.at then keep[#keep + 1] = q
        elseif (tonumber(call(q.o, "getObjectIndex")) or -1) >= 0 then J.switch(q.o, q.radio, false) end
    end
    J.lit = keep
end
if Events and Events.EveryOneMinute then Events.EveryOneMinute.Add(function() if K.authority() and #J.lit > 0 then J.dark() end end) end

FX.eachSecond(SENSOR, function(p, e, mem)
    if not e.sensors or #e.sensors == 0 then return end
    mem.sensed = mem.sensed or {}
    local net = FX.running(p, NET) ~= nil
    for i = #e.sensors, 1, -1 do
        local a = e.sensors[i]
        local sq = M.square(a[1], a[2], a[3])
        if sq and not J.lying(sq) then
            table.remove(e.sensors, i)
            LOG("%s: the sensor at %d, %d is gone", K.nameOf(p), a[1], a[2])
            K.toClient(p, "marks", FX.marksOf(p, e))
        elseif sq then
            local key = a[1] .. "," .. a[2]
            if K.nowMs() - (mem.sensed[key] or -J.QUIET) >= J.QUIET and M.count(a[1], a[2], a[3], J.HEAR) > 0 then
                mem.sensed[key] = K.nowMs()
                local x, y = FX.pos(p)
                -- the network tells it on the screen all the time: no message on top
                if not net then FX.tell(p, "IGUI_RNR_Msg_sensor", "IGUI_RNR_Way_" .. N.way(a[1] - x, a[2] - y), tostring(math.floor(math.sqrt((a[1] - x) ^ 2 + (a[2] - y) ^ 2) + 0.5)), true) end
                if K.has(p, AUTO) then
                    local n = J.lights(a)
                    if n > 0 then K.logOnce("auto:" .. K.nameOf(p), "Electronics", "%s: a sensor switched %d thing(s) on (logged once)", K.nameOf(p), n) end
                end
                K.logOnce("sensor:" .. K.nameOf(p), "Electronics", "%s: a sensor rang (logged once)", K.nameOf(p))
            end
        end
    end
end)
FX.mark(SENSOR, function(p, e)
    local out = {}
    for _, a in ipairs(e.sensors or {}) do out[#out + 1] = { x = a[1], y = a[2], ic = "ic_eye" } end
    return out
end)

-- ------------------------------------------------------------------ the network
function J.report(p, e)
    local x, y = FX.pos(p)
    local out = {}
    for _, a in ipairs(e.sensors or {}) do
        if #out < J.NETMOST then
            local here = M.square(a[1], a[2], a[3]) ~= nil
            out[#out + 1] = { way = N.way(a[1] - x, a[2] - y), n = here and M.count(a[1], a[2], a[3], J.NET_R) or -1, x = a[1], y = a[2] }
        end
    end
    return out
end
-- any radio that can send: the known ones, and those of other mods that say so themselves
function J.radio(p)
    local hit = false
    N.walk(p, function(it, t)
        if J.RADIO[t] or call(call(it, "getDeviceData"), "getIsTwoWay") == true then hit = true; return false end
    end)
    return hit
end
function J.send(p, e)
    if not J.radio(p) then K.toClient(p, "net", { none = true }); return end
    K.toClient(p, "net", { list = J.report(p, e) })
end
FX.def(NET, {
    cd = 1200, dur = 600, lack = N.lacks(nil, { { "ic_radio", "radio", J.radio } }),
    use = function(p, e)
        if not e.sensors or #e.sensors == 0 then return false, "IGUI_RNR_Why_noSensor" end
        if not J.radio(p) then return false, "IGUI_RNR_Why_noRadio" end
        FX.start(p, NET, { n = 0 })
        J.send(p, e)
        LOG("%s: surveillance network with %d sensor(s)", K.nameOf(p), #e.sensors)
        return true, "IGUI_RNR_Msg_net", tostring(#e.sensors)
    end,
    tick = function(p, e, o)
        o.n = o.n + 1
        if o.n % 3 == 0 then J.send(p, e) end
    end,
    done = function(p) K.toClient(p, "net", {}) end,
})

return J
