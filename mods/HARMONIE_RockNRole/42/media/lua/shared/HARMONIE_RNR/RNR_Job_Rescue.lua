--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 33 Firefighter (Long Blunt + Axe)
--
--   Fire Assessment    fire near you: how hot, how far, which way
--                      (client/RNR_Hud.lua)
--   Demolition         striking doors, windows and barricades uses 20 percent
--                      less endurance
--   Firefighter Gear   in a firefighter's jacket and trousers: 20 percent less
--                      harm from fire, and less effort when you are too hot
--   Escape Route       75 percent more damage to doors and barricades; fires
--                      are put out in 40 percent less time
--   Last Stand         ULTIMATE, 25 seconds: 80 percent less harm from fire,
--                      60 percent less endurance used, three times the damage
--                      to doors and barricades
--
-- Damage to a door is worked out inside the game. So the player's own game
-- says which door or barricade the swing was for, and the world side lets
-- the same weapon hit it again (after its own checks).
--============================================================================

require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Rescue = K.Rescue or {}
local J = K.Rescue
local function LOG(fmt, ...) K.log("Rescue", fmt, ...) end
local ID = "rescue_specialist."
local FIRE, DEMO, GEAR, WAY, STAND = ID .. "fire_assessment", ID .. "demolition", ID .. "firefighter_gear", ID .. "escape_route", ID .. "last_stand"
J.SAVE, J.HOT, J.GEAR, J.MORE, J.QUENCH = 0.20, 0.20, 0.20, 0.75, 0.40
J.STAND = { fire = 0.80, save = 0.60, hits = 2 }
J.SMASH_MS, J.GAP_MS, J.REACH, J.RANGE = 2500, 500, 2, 10
J.JACKET, J.TROUSERS = "Base.Jacket_Fireman", "Base.Trousers_Fireman"

FX.def(FIRE, {})
FX.def(DEMO, {})
FX.saver(DEMO, function(p, e, mem) return K.nowMs() - (mem.smashAt or 0) < J.SMASH_MS and J.SAVE or 0 end)

-- ------------------------------------------------------------------ doors, windows, barricades, walls people built
function J.breakable(o)
    if not o then return false end
    if instanceof(o, "IsoWindow") then return call(o, "isSmashed") ~= true or J.barred(o) end
    if instanceof(o, "IsoDoor") then return call(o, "IsOpen") ~= true end
    return instanceof(o, "IsoThumpable") and call(o, "IsOpen") ~= true
end
function J.barred(o) return call(o, "getBarricadeOnSameSquare") ~= nil or call(o, "getBarricadeOnOppositeSquare") ~= nil end
-- what stands in front of a character: the edge of the square (doors), then the next square (built things)
function J.inFront(p)
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    local fx, fy = tonumber(call(p, "getForwardDirectionX")) or 0, tonumber(call(p, "getForwardDirectionY")) or 0
    local along = math.abs(fy) >= math.abs(fx)        -- north or south
    local cell = getCell and getCell()
    local function look(sx, sy, edge)
        local list = call(call(cell, "getGridSquare", sx, sy, z), "getObjects")
        for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
            local o = list:get(i)
            if J.breakable(o) and (not edge or call(o, "getNorth") == along) then return o, sx, sy, z end
        end
    end
    local o, ox, oy, oz
    if along then o, ox, oy, oz = look(x, fy < 0 and y or y + 1, true)
    else o, ox, oy, oz = look(fx < 0 and x or x + 1, y, true) end
    if o then return o, ox, oy, oz end
    return look(along and x or (fx < 0 and x - 1 or x + 1), along and (fy < 0 and y - 1 or y + 1) or y, false)
end
FX.def(WAY, {})
FX.work({ "ISPutOutFire" }, WAY, function() return J.QUENCH end)
S.H.smash = function(p, e)
    local mem = FX.memOf(p)
    if K.nowMs() - (mem.smashAt or 0) < J.GAP_MS then return end
    local way, stand = K.has(p, WAY), FX.running(p, STAND) and K.has(p, STAND)
    if not way and not stand and not K.has(p, DEMO) then return end
    local w = call(p, "getPrimaryHandItem")
    if not w or not instanceof(w, "HandWeapon") or call(w, "isRanged") == true then return end
    local o = J.inFront(p)
    if not o then return end
    mem.smashAt = K.nowMs()
    local n = (way and FX.rand(100) < J.MORE * 100 and 1 or 0) + (stand and J.STAND.hits or 0)
    for _ = 1, n do
        if J.breakable(o) and (tonumber(call(o, "getObjectIndex")) or 0) >= 0 then call(o, "WeaponHit", p, w) end
    end
    if n > 0 then K.logOnce("smash:" .. K.nameOf(p), "Rescue", "%s strikes a door or barricade %d more time(s) (logged once)", K.nameOf(p), n) end
end

-- ------------------------------------------------------------------ fire: the game's own number for the harm it does
function J.suit(p)
    local jacket, trousers = false, false
    local list = call(p, "getWornItems")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local t = tostring(call(call(list:get(i), "getItem"), "getFullType") or "")
        if t == J.JACKET then jacket = true elseif t == J.TROUSERS then trousers = true end
    end
    return jacket and trousers
end
-- both sides: this character's number, or the game's own again
J.rate = J.rate or {}
function J.fire(p)
    if not p or not p.setFireKillRate or not p.getFireKillRate then return end
    local key = K.nameOf(p)
    local less = 0
    if K.runs(p, STAND) then less = J.STAND.fire elseif K.has(p, GEAR) and J.suit(p) then less = J.GEAR end
    local q = J.rate[key]
    if q and q.p ~= p then q = nil; J.rate[key] = nil end
    if less == 0 and not q then return end
    q = q or { p = p, first = tonumber(call(p, "getFireKillRate")) or 0.0038 }
    J.rate[key] = q
    if q.less ~= less then
        call(p, "setFireKillRate", q.first * (1 - less))
        q.less = less
        K.logOnce("fire:" .. key .. less, "Rescue", "%s: %.0f percent less harm from fire (logged once)", key, less * 100)
    end
    if less == 0 then J.rate[key] = nil end
end
FX.def(GEAR, {})
FX.saver(GEAR, function(p)
    local hot = MoodleType and MoodleType.HYPERTHERMIA and tonumber(call(call(p, "getMoodles"), "getMoodleLevel", MoodleType.HYPERTHERMIA)) or 0
    return hot > 0 and J.suit(p) and J.HOT or 0
end)

FX.def(STAND, {
    cd = 300, dur = 25,
    use = function(p)
        FX.start(p, STAND)
        J.fire(p)
        return true, "IGUI_RNR_Msg_stand"
    end,
})
FX.saver(STAND, function(p) return FX.running(p, STAND) and J.STAND.save or 0 end)

if Events and Events.OnTick then
    Events.OnTick.Add(function()
        local now = K.nowMs()
        if now < (J.at or 0) then return end
        J.at = now + 1000
        if K.authority() then for _, p in ipairs(S.players()) do J.fire(p) end
        elseif K.Client and K.Client.me() then J.fire(K.Client.me()) end
    end)
end
LOG("doors and fire: ready")

return J
