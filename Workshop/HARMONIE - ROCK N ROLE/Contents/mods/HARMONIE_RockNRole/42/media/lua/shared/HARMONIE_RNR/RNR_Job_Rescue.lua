--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: 33 Rescue Specialist (Long Blunt + Axe)
--
--   Rescue Assessment  right-click a door, window or barricade: locked,
--                      strength, tool, chance (client/RNR_Look.lua)
--   Emergency Breach   the crowbar fails half as often and opens 30 percent
--                      more often per try; barricades come off 30 percent faster
--   Rescue Swing       the next swing throws back the zombies in front
--   Emergency Escort   one minute: a hurt player near you and you yourself
--                      get endurance back and lose panic
--   Last Stand         three zombies close: 20 seconds with 40 percent less
--                      endurance used and every second shove a knock-down
--
-- Damage to doors is worked out inside the game with no place for a mod to
-- step in, so Emergency Breach works on the crowbar and on barricades.
--============================================================================

require "HARMONIE_RNR/RNR_Effects"
pcall(require, "TimedActions/ISForceOpen")
pcall(require, "TimedActions/ISUnbarricadeAction")
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Rescue = K.Rescue or {}
local J = K.Rescue
local function LOG(fmt, ...) K.log("Rescue", fmt, ...) end
local SWING, ESCORT, STAND = "rescue_specialist.rescue_swing", "rescue_specialist.emergency_escort", "rescue_specialist.last_stand"
J.EXTRA, J.FASTER = 30, 0.70
J.SWING = { range = 2.6, front = 0.35, down = 2, most = 5, cost = 0.06 }
J.ESCORT_RANGE = 10
J.STAND = { need = 3, range = 3, save = 0.40, down = 50 }

FX.def("rescue_specialist.rescue_assessment", {})
FX.def("rescue_specialist.emergency_breach", {})

-- ------------------------------------------------------------------ the swing: armed by the press, done by the next swing
FX.def(SWING, {
    cd = 45, dur = 10,
    use = function(p, e)
        if (FX.stat(p, "ENDURANCE") or 1) < 0.15 then return false, "IGUI_RNR_Why_tired" end
        FX.start(p, SWING)
        -- the cooldown starts with the swing itself (S.H.strike), not here
        FX.pushTimes(p, e)
        return nil, "IGUI_RNR_Msg_swingReady"
    end,
})
function J.strike(p, e)
    if not FX.running(p, SWING) or not K.has(p, SWING) then return false end
    FX.stop(p, SWING)
    FX.startCd(e, SWING)
    local hit = {}
    for _, q in ipairs(FX.zombies(p, J.SWING.range)) do
        if q.front >= J.SWING.front and #hit < J.SWING.most then hit[#hit + 1] = { z = q.z, down = #hit < J.SWING.down } end
    end
    FX.shoveAll(p, hit)
    FX.stats(p, { ENDURANCE = -J.SWING.cost })
    LOG("%s: rescue swing threw back %d zombie(s)", K.nameOf(p), #hit)
    FX.tell(p, "IGUI_RNR_Msg_swing", tostring(#hit))
    FX.pushTimes(p, e)
    return true
end
S.H.strike = function(p, e) J.strike(p, e) end

-- ------------------------------------------------------------------ escort
function J.hurt(p) return (tonumber(call(call(p, "getBodyDamage"), "getOverallBodyHealth")) or 100) < 90 end
function J.nearestHurt(p)
    local best, far
    for _, o in ipairs(S.players()) do
        if o ~= p and not call(o, "isDead") and J.hurt(o) then
            local d = FX.dist(p, o)
            if d <= J.ESCORT_RANGE and (not far or d < far) then best, far = o, d end
        end
    end
    return best
end
FX.def(ESCORT, {
    cd = 300, dur = 60,
    use = function(p)
        local o = J.nearestHurt(p)
        FX.start(p, ESCORT)
        if o then
            FX.tell(o, "IGUI_RNR_Msg_escorted", K.nameOf(p))
            return true, "IGUI_RNR_Msg_escort", K.nameOf(o)
        end
        return true, "IGUI_RNR_Msg_escortAlone"
    end,
    tick = function(p)
        local o = J.nearestHurt(p)
        FX.stats(p, { ENDURANCE = 0.0025, PANIC = -1 })
        if o then FX.stats(o, { ENDURANCE = 0.005, PANIC = -2 }) end
    end,
})

-- ------------------------------------------------------------------ last stand
FX.def(STAND, {
    cd = 300, dur = 20,
    use = function(p)
        local n = #FX.zombies(p, J.STAND.range)
        if n < J.STAND.need then return false, "IGUI_RNR_Why_notSurrounded", tostring(J.STAND.need) end
        FX.start(p, STAND, { last = FX.stat(p, "ENDURANCE") })
        FX.stats(p, { PANIC = -30 })
        return true, "IGUI_RNR_Msg_stand"
    end,
    tick = function(p, e, on)
        local v = FX.stat(p, "ENDURANCE")
        if v and on.last and v < on.last then
            FX.stats(p, { ENDURANCE = (on.last - v) * J.STAND.save })
            v = FX.stat(p, "ENDURANCE")
        end
        on.last = v
    end,
})
-- fires for every hit of everyone (attacker's game, others near, server):
-- the running check comes first, it is a table look-up
function J.onHit(attacker, target)
    if not K.authority() or not K.isPlayer(attacker) or not FX.running(attacker, STAND) then return end
    if not instanceof(target, "IsoZombie") then return end
    if not (call(attacker, "isDoShove") or call(attacker, "isShoving")) then return end
    if FX.rand(100) < J.STAND.down then FX.shoveAll(attacker, { { z = target, down = true } }) end
end

-- ------------------------------------------------------------------ crowbar and barricades
function J.wrap(why)
    local A = ISForceOpen
    if not J.opens and type(A) == "table" and type(A.attempt) == "function" then
        J.opens = true
        local orig = A.attempt
        A.attempt = function(self, ...)
            local p = self.character
            if not K.has(p, "rescue_specialist.emergency_breach") then return orig(self, ...) end
            local a, b = A.FAIL_CHANCE, A.FAIL_CHANCE_BURGLAR
            if tonumber(a) then A.FAIL_CHANCE = a / 2 end
            if tonumber(b) then A.FAIL_CHANCE_BURGLAR = b / 2 end
            local ok, r = pcall(orig, self, ...)
            A.FAIL_CHANCE, A.FAIL_CHANCE_BURGLAR = a, b
            if not ok then error(r) end
            if r == "struggle" and FX.rand(100) < J.EXTRA then
                LOG("%s forces it open (extra chance)", K.nameOf(p))
                return "success"
            end
            return r
        end
        LOG("forcing doors is watched (%s)", why)
    end
    local B = ISUnbarricadeAction
    if not J.planks and type(B) == "table" and type(B.getDuration) == "function" then
        J.planks = true
        local orig = B.getDuration
        B.getDuration = function(self, ...)
            local t = orig(self, ...)
            if tonumber(t) and t > 1 and K.has(self.character, "rescue_specialist.emergency_breach") then return math.max(1, math.floor(t * J.FASTER)) end
            return t
        end
        LOG("taking barricades off is watched (%s)", why)
    end
end
J.wrap("loading")
if Events then
    if Events.OnWeaponHitCharacter then Events.OnWeaponHitCharacter.Add(function(attacker, target) J.onHit(attacker, target) end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end

return J
