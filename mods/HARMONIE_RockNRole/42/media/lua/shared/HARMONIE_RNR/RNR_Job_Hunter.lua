--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 06 Hunter (Aiming + Tracking)
--
--   Sign Reading  a sign found while searching tells which animal left it and
--                 how old it is (client/RNR_Cards.lua)
--   Held Breath   standing still, aiming at an animal: full aim in 15 percent
--                 less time (client/RNR_Gun.lua)
--   Vital Spot    25 percent more damage to wild animals
--   Clean Kill    down with one or two hits: 20 percent more meat
--   Trophy Hunt   ULTIMATE: the animal in front of you, followed for 10
--                 minutes; if you bring it down, 30 percent more meat, a second
--                 hide, fine leather and XP
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Job_Assault"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Hunter = K.Hunter or {}
local J = K.Hunter
local function LOG(fmt, ...) K.log("Hunter", fmt, ...) end
local ID = "hunter."
local BREATH, VITAL, CLEAN, TROPHY = ID .. "held_breath", ID .. "vital_spot", ID .. "clean_kill", ID .. "trophy_hunt"
J.AIM_RANGE, J.TROPHY_RANGE, J.VITAL, J.WAIT = 30, 60, 0.25, 5
J.CLEAN_HITS, J.CLEAN_MEAT, J.TROPHY_MEAT = 2, 0.20, 0.30

FX.def(ID .. "sign_reading", {})

-- the wild animal the character looks at (nearest in front, else the nearest)
function J.aim(p, range)
    local x, y = FX.pos(p)
    local fx, fy = tonumber(call(p, "getForwardDirectionX")) or 0, tonumber(call(p, "getForwardDirectionY")) or 0
    local list = N.animals(x, y, range, N.wild)
    for _, q in ipairs(list) do
        if q.d < 0.1 or ((q.x - x) * fx + (q.y - y) * fy) / q.d > 0.7 then return q.a, q end
    end
    return list[1] and list[1].a or nil, list[1]
end
local function typeOf(a) return tostring(call(a, "getAnimalType") or "") end
-- an animal really in front, or nil
function J.front(p, range)
    local x, y = FX.pos(p)
    local a, q = J.aim(p, range)
    if not a then return nil end
    local fx, fy = tonumber(call(p, "getForwardDirectionX")) or 0, tonumber(call(p, "getForwardDirectionY")) or 0
    return (q.d < 0.1 or ((q.x - x) * fx + (q.y - y) * fy) / q.d > 0.7) and a or nil
end
FX.def(BREATH, {})
FX.GUN[BREATH] = { aim = 0.15, when = function(p)
    return call(p, "isAiming") == true and call(p, "isPlayerMoving") ~= true and J.front(p, J.AIM_RANGE) ~= nil
end }

-- ------------------------------------------------------------------ vital spot: a share of the harm the hit did, once more
FX.def(VITAL, {})
J.pending = J.pending or {}
function J.hit(p, a)
    if not K.authority() or not K.isPlayer(p) or not a or not instanceof(a, "IsoAnimal") then return end
    if not K.has(p, VITAL) or not N.wild(a) or call(a, "isDead") == true then return end
    J.pending[#J.pending + 1] = { p = p, a = a, before = tonumber(call(a, "getHealth")) or 0, ticks = 0 }
end
function J.tick()
    if #J.pending == 0 then return end
    local list = J.pending
    J.pending = {}
    for _, q in ipairs(list) do
        local now = tonumber(call(q.a, "getHealth")) or 0
        if call(q.a, "isDead") ~= true then
            local d = q.before - now
            if d <= 0 and q.ticks < J.WAIT then
                q.ticks = q.ticks + 1
                J.pending[#J.pending + 1] = q
            elseif d > 0 then
                local left = now - d * K.capped("Damage", J.VITAL)
                call(q.a, "setHealth", math.max(0, left))
                if left <= 0 then call(q.a, "killed", q.p) end
                K.logOnce("vital:" .. K.nameOf(q.p), "Hunter", "%s hits a vital spot: %.2f and %.2f more (logged once)", K.nameOf(q.p), d, d * K.capped("Damage", J.VITAL))
            end
        end
    end
end
FX.def(TROPHY, {
    cd = 1200, dur = 600,
    use = function(p)
        local a, best = J.aim(p, J.TROPHY_RANGE)
        if not a then return false, "IGUI_RNR_Why_noWild", J.TROPHY_RANGE end
        local o = FX.start(p, TROPHY, { a = a, t = typeOf(a), id = N.animalId(a) })
        N.follow(p, TROPHY, o)
        LOG("%s hunts a trophy: %s, %.0f tiles away", K.nameOf(p), o.t, best.d)
        return true, "IGUI_RNR_Msg_trophy", "IGUI_RNR_An_" .. (N.kind(o.t) or "other"), tostring(math.floor(best.d + 0.5))
    end,
    tick = function(p, e, o)
        if not N.follow(p, TROPHY, o) then FX.stop(p, TROPHY); FX.pushTimes(p, e) end
    end,
    done = function(p) K.toClient(p, "prey", { ab = TROPHY }) end,
})
N.on("dead", CLEAN, function(p, died, md, hits)
    if hits > J.CLEAN_HITS or not tonumber(md.meatRatio) then return end
    local more = K.capped("Yield", J.CLEAN_MEAT)
    md.meatRatio = md.meatRatio * (1 + more)
    md.RNR_more = more        -- counted again when it is cut up (the limit for both together)
    LOG("%s: a clean kill (%s, %d hit(s))", K.nameOf(p), typeOf(died), hits)
    FX.tell(p, "IGUI_RNR_Msg_clean")
end)
FX.def(CLEAN, {})
N.on("dead", TROPHY, function(p, died, md)
    local o = FX.running(p, TROPHY)
    if not o or o.id ~= N.animalId(died) then return end
    if tonumber(md.meatRatio) then md.meatRatio = md.meatRatio * (1 + N.ultYield(md, J.TROPHY_MEAT)) end
    md.RNR_trophy = K.nameOf(p)
    FX.stop(p, TROPHY)
    FX.xp(p, "Aiming", 40)
    FX.xp(p, "Tracking", 40)
    K.toClient(p, "prey", { ab = TROPHY })
    LOG("%s brought the trophy down (%s)", K.nameOf(p), typeOf(died))
    FX.tell(p, "IGUI_RNR_Msg_trophyDown")
end)
-- the second hide of a trophy, for the hunter who skins it (small animals: cuts it up)
N.on("hide", TROPHY, function(p, body, how)
    local md = call(body, "getModData")
    if not md or not md.RNR_trophy or (how == "cut" and not md.babyLeather) then return end
    md.RNR_trophy = nil
    local t = N.hideOf(body, how)
    N.give(p, "Base.RNR_FineLeather")
    if t and N.give(p, t) then FX.tell(p, "IGUI_RNR_Msg_secondHide") end
end)
if Events then
    if Events.OnWeaponHitCharacter then Events.OnWeaponHitCharacter.Add(function(p, a) J.hit(p, a) end) end
    if Events.OnTick then Events.OnTick.Add(function() J.tick() end) end
end

return J
