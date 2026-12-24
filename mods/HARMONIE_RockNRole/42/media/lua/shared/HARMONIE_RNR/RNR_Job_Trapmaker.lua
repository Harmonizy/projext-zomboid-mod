--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: 08 Trapmaker (Trapping + Tailoring)
--
--   Trap Inspection  right-click a placed trap: type, strength, bait, which
--                    animals it suits (client/RNR_Look.lua)
--   Knot Mastery     half the risk that the bait is stolen or the trap is
--                    broken, also while its owner is away
--   Net Weaving      teaches the game's trap and fishing net recipes
--   Trap Network     a list of the traps this character baited, in range
--   Live Capture     an animal taken alive from a trap has not suffered from
--                    the hours in it
--
-- The trap system of the game (STrapSystem) lives with the world.
--============================================================================

require "HARMONIE_RNR/RNR_Effects"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Trapper = K.Trapper or {}
local J = K.Trapper
local function LOG(fmt, ...) K.log("Trapmaker", fmt, ...) end
J.RANGE, J.LIST = 150, 30

FX.def("trapmaker.trap_inspection", {})
FX.def("trapmaker.knot_mastery", {})
FX.def("trapmaker.net_weaving", { learn = { "MakeSnareTrap", "MakeStickTrap", "MakeCageTrap", "MakeTrapBox", "MakeWoodenBoxTrap", "MakeFishingNet" } })
FX.def("trapmaker.live_capture", {})

-- one of eight directions as a key, seen from the character
local WAY = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }
function J.way(dx, dy)
    local ang = math.atan2(dy, dx) / math.pi * 4
    return WAY[math.floor(ang + 0.5) % 8 + 1]
end
function J.list(p)
    local out = {}
    local sys = STrapSystem and STrapSystem.instance
    if not sys then return out end
    local me = call(p, "getUsername")
    local px, py = FX.pos(p)
    for i = 1, tonumber(sys:getLuaObjectCount()) or 0 do
        local t = sys:getLuaObjectByIndex(i)
        if t and t.player == me and not t.destroyed then
            local dx, dy = t.x - px, t.y - py
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= J.RANGE then out[#out + 1] = { t = t, d = d, way = J.way(dx, dy) } end
        end
    end
    table.sort(out, function(a, b)
        local x, y = a.t.animal and a.t.animal.type and 0 or 1, b.t.animal and b.t.animal.type and 0 or 1
        if x ~= y then return x < y end
        return a.d < b.d
    end)
    return out
end
FX.def("trapmaker.trap_network", {
    cd = 60,
    use = function(p)
        local list = J.list(p)
        if #list == 0 then return false, "IGUI_RNR_Why_noTraps", J.RANGE end
        local rows = {}
        for i, q in ipairs(list) do
            if i <= J.LIST then
                local t = q.t
                local animal = t.animal and t.animal.type
                local a = { "item:" .. tostring(t.trapType), tostring(math.floor(q.d + 0.5)), "IGUI_RNR_Way_" .. q.way }
                if animal then rows[#rows + 1] = { key = "IGUI_RNR_Tn_animal", a = { a[1], a[2], a[3], "IGUI_RNR_An_" .. tostring(animal) }, b = { "IGUI_RNR_Tn_hours", tostring(math.floor(tonumber(t.animalAliveHour) or 0)) }, tone = "good" }
                elseif t.bait and t.bait ~= "" then rows[#rows + 1] = { key = "IGUI_RNR_Tn_wait", a = { a[1], a[2], a[3], "item:" .. tostring(t.bait) }, tone = "text" }
                else rows[#rows + 1] = { key = "IGUI_RNR_Tn_empty", a = a, tone = "bad" } end
            end
        end
        K.toClient(p, "report", { title = "IGUI_RNR_A_trapmaker_trap_network", sub = "IGUI_RNR_Tn_sub", subA = { tostring(#list), tostring(J.RANGE) }, rows = rows })
        return true
    end,
})

function J.wrap(why)
    local T = STrapGlobalObject
    if J.wrapped or type(T) ~= "table" or type(T.checkDestroy) ~= "function" or type(T.addAliveAnimal) ~= "function" then return end
    J.wrapped = true
    local destroy, alive = T.checkDestroy, T.addAliveAnimal
    -- called once a game hour: every second one passes a master's trap by
    T.checkDestroy = function(self, ...)
        if K.ownerHas(self.player, "trapmaker.knot_mastery") and FX.rand(2) == 0 then
            K.logOnce("knot:" .. tostring(self.player), "Trapmaker", "traps of %s: half the hourly risk (logged once)", tostring(self.player))
            return
        end
        return destroy(self, ...)
    end
    -- the game ages the animal by its hours in the trap + up to 15 more;
    -- from -15 that range ends at 0
    T.addAliveAnimal = function(self, character, ...)
        if K.has(character, "trapmaker.live_capture") then
            LOG("%s takes an animal unharmed (it was in the trap for %s h)", K.nameOf(character), tostring(self.animalAliveHour))
            self.animalAliveHour = -15
        end
        return alive(self, character, ...)
    end
    LOG("the trap system is watched (%s)", why)
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end

return J
