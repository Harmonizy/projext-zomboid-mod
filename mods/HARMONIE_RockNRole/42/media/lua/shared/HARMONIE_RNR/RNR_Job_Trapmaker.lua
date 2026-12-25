--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 08 Trapper (Trapping + Tailoring)
--
--   Trap Inspection  right-click a placed trap: strength, bait, which animals
--                    it suits and the bait they like best (client/RNR_Look.lua)
--   Knot Mastery     15 percent less risk that the bait is stolen or the trap
--                    is broken, also while its owner is away
--   Double Trigger   a bait you put into a trap works twice: after the first
--                    animal is taken out the trap is set again
--   Alarm System     tins on a string: put it down, and you hear about a
--                    zombie that walks into it, wherever you are
--   Live Capture     ULTIMATE: one of your own traps next to you; the next
--                    small animal in it comes out alive and unharmed
--
-- The trap system of the game (STrapSystem) lives with the world and saves
-- only its own fields, so what we add is kept in our store by the place.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Trapper = K.Trapper or {}
local J = K.Trapper
local function LOG(fmt, ...) K.log("Trapmaker", fmt, ...) end
J.REACH, J.LESS = 4, 15
local ID = "trapmaker."
local KNOT, TWICE, ALARM, LIVE = ID .. "knot_mastery", ID .. "double_trigger", ID .. "alarm_system", ID .. "live_capture"

FX.def("trapmaker.trap_inspection", {})
FX.def("trapmaker.knot_mastery", {})
FX.def(TWICE, {})
-- what we remember about a trap: { [x,y,z] = ... }, saved with the world
function J.notes(what) local d = S.store(); d[what] = d[what] or {}; return d[what] end
local function placeOf(t) return tostring(t.x) .. "," .. tostring(t.y) .. "," .. tostring(t.z) end

-- ------------------------------------------------------------------ alarms: a thing on the ground
FX.def(ALARM, {})
J.ITEM, J.ALARMS, J.HEAR, J.QUIET = "Base.RNR_TrapAlarm", 6, 3, 20000
N.craft(ALARM, {
    { id = "alarm", out = J.ITEM, ic = "ic_warn", sec = 5, needs = { { types = N.set({ "TinCanEmpty" }), n = 2, ic = "ic_jar", key = "IGUI_RNR_Need_can" }, { types = N.tag(N.set({ "Twine" }), { "base:twine" }), n = 1, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_twine" } }, xp = { "Trapping", 10 } },
})
local function lying(sq)
    local list = call(sq, "getWorldObjects")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        if tostring(call(call(list:get(i), "getItem"), "getFullType")) == J.ITEM then return true end
    end
    return false
end
S.H.alarmSet = function(p, e, args)
    if not K.has(p, ALARM) then return end
    local it = N.byId(p, args.id)
    local sq = call(p, "getCurrentSquare")
    if not it or not sq or tostring(call(it, "getFullType")) ~= J.ITEM then return end
    e.alarms = e.alarms or {}
    if #e.alarms >= J.ALARMS then return FX.tell(p, "IGUI_RNR_Why_alarms", tostring(J.ALARMS), nil, true) end
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for _, a in ipairs(e.alarms) do if a[1] == x and a[2] == y and a[3] == z then return FX.tell(p, "IGUI_RNR_Why_alarmHere", nil, nil, true) end end
    N.remove(p, it)
    call(sq, "AddWorldInventoryItem", J.ITEM, 0.5, 0.5, 0)
    e.alarms[#e.alarms + 1] = { x, y, z }
    LOG("%s put an alarm down at %d, %d, %d (%d)", K.nameOf(p), x, y, z, #e.alarms)
    FX.tell(p, "IGUI_RNR_Msg_alarmSet", tostring(#e.alarms), tostring(J.ALARMS))
    K.toClient(p, "marks", FX.marksOf(p, e))
end
-- a zombie at one of the alarms? A place that is not loaded is asleep: nobody walks there
function J.alarmAt(a)
    local list = call(getCell and getCell(), "getZombieList")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local z = list:get(i)
        if z and call(z, "isDead") ~= true then
            local x, y, h = FX.pos(z)
            if h == a[3] and (x - a[1] - 0.5) ^ 2 + (y - a[2] - 0.5) ^ 2 <= J.HEAR * J.HEAR then return true end
        end
    end
    return false
end
FX.eachSecond(ALARM, function(p, e, mem)
    if not e.alarms or #e.alarms == 0 then return end
    local rang = mem.rang or {}
    mem.rang = rang
    for i = #e.alarms, 1, -1 do
        local a = e.alarms[i]
        local sq = call(getCell and getCell(), "getGridSquare", a[1], a[2], a[3])
        if sq and not lying(sq) then
            table.remove(e.alarms, i)
            LOG("%s: the alarm at %d, %d is gone", K.nameOf(p), a[1], a[2])
        elseif sq then
            local key = a[1] .. "," .. a[2]
            if K.nowMs() - (rang[key] or -J.QUIET) >= J.QUIET and J.alarmAt(a) then
                rang[key] = K.nowMs()
                local x, y = FX.pos(p)
                FX.tell(p, "IGUI_RNR_Msg_alarm", "IGUI_RNR_Way_" .. N.way(a[1] - x, a[2] - y), tostring(math.floor(math.sqrt((a[1] - x) ^ 2 + (a[2] - y) ^ 2) + 0.5)), true)
                K.logOnce("alarm:" .. K.nameOf(p), "Trapmaker", "%s: an alarm rang (logged once)", K.nameOf(p))
            end
        end
    end
end)
FX.mark(ALARM, function(p, e)
    local out = {}
    for _, a in ipairs(e.alarms or {}) do out[#out + 1] = { x = a[1], y = a[2], ic = "ic_warn" } end
    return out
end)

-- ------------------------------------------------------------------ live capture: one trap
function J.own(p)
    local sys = STrapSystem and STrapSystem.instance
    local me = call(p, "getUsername")
    local px, py, pz = FX.pos(p)
    local best, far
    for i = 1, tonumber(sys and sys:getLuaObjectCount()) or 0 do
        local t = sys:getLuaObjectByIndex(i)
        if t and t.player == me and not t.destroyed and t.z == pz then
            local d = math.sqrt((t.x + 0.5 - px) ^ 2 + (t.y + 0.5 - py) ^ 2)
            if d <= J.REACH and (not far or d < far) then best, far = t, d end
        end
    end
    return best
end
FX.def(LIVE, {
    cd = 1800,
    use = function(p)
        local t = J.own(p)
        if not t then return false, "IGUI_RNR_Why_noOwnTrap", J.REACH end
        local live = J.notes("live")
        if live[placeOf(t)] then return false, "IGUI_RNR_Why_liveAlready" end
        live[placeOf(t)] = K.nameOf(p)
        LOG("%s: the trap at %s takes its next animal alive", K.nameOf(p), placeOf(t))
        return true, "IGUI_RNR_Msg_live", "item:" .. tostring(t.trapType)
    end,
})

function J.wrap(why)
    local T = STrapGlobalObject
    if J.wrapped or type(T) ~= "table" or type(T.checkDestroy) ~= "function" or type(T.addAliveAnimal) ~= "function" or type(T.addBait) ~= "function" or type(T.clearAnimalAndChangeSprite) ~= "function" or type(T.removeAnimal) ~= "function" then return end
    J.wrapped = true
    local destroy, alive, bait, clear, remove = T.checkDestroy, T.addAliveAnimal, T.addBait, T.clearAnimalAndChangeSprite, T.removeAnimal
    -- called once a game hour: some of them pass a master's trap by
    T.checkDestroy = function(self, ...)
        if K.ownerHas(self.player, KNOT) and FX.rand(100) < J.LESS then
            K.logOnce("knot:" .. tostring(self.player), "Trapmaker", "traps of %s: %d percent less risk (logged once)", tostring(self.player), J.LESS)
            return
        end
        return destroy(self, ...)
    end
    -- the game ages the animal by its hours in the trap + up to 15 more;
    -- from -15 that range ends at 0
    T.addAliveAnimal = function(self, character, ...)
        local live = J.notes("live")
        if K.authority() and live[placeOf(self)] then
            LOG("%s takes an animal unharmed (it was in the trap for %s h)", K.nameOf(character), tostring(self.animalAliveHour))
            live[placeOf(self)] = nil
            self.animalAliveHour = -15
        end
        return alive(self, character, ...)
    end
    -- an animal the game would hand over dead comes alive, if there is a living kind of it
    T.removeAnimal = function(self, character, ...)
        local a = self.animal
        if character and K.authority() and J.notes("live")[placeOf(self)] and a and a.type and a.aliveAnimals and #a.aliveAnimals > 0 and a.aliveBreed and #a.aliveBreed > 0 then
            return self:addAliveAnimal(character)
        end
        return remove(self, character, ...)
    end
    -- Double Trigger: the bait is good for a second time
    T.addBait = function(self, what, age, multi, player, ...)
        local r = bait(self, what, age, multi, player, ...)
        J.notes("twice")[placeOf(self)] = K.has(player, TWICE) and { what, age, multi } or nil
        return r
    end
    T.clearAnimalAndChangeSprite = function(self, ...)
        local r = clear(self, ...)
        local list = J.notes("twice")
        local q = list[placeOf(self)]
        if q and not self.bait and not self.destroyed then
            list[placeOf(self)] = nil
            self.bait, self.trapBait, self.trapBaitDay, self.baitAmountMulti = q[1], q[1], q[2], q[3]
            if getGameTime then self.lastUpdate = getGameTime():getWorldAgeHours() / 24 end
            self:toObject(self:getIsoObject(), true)
            LOG("the trap of %s at %s is set a second time", tostring(self.player), placeOf(self))
        end
        return r
    end
    LOG("the trap system is watched (%s)", why)
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end

return J
