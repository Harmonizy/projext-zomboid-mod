--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 06 Hunter (Aiming + Tracking)
--
--   Animal Knowledge   right-click an animal: a card with what it is, how big,
--                      how much meat (client/RNR_Cards.lua)
--   Hunting Instinct   a quarter more animal signs while foraging; the way to
--                      the nearest wild animal within 30 tiles on the screen
--   Mark Prey          the wild animal in front of you, followed for 3 minutes
--   Clean Kill         down with one or two hits: 20 percent more meat
--   Trophy Hunt        one animal for 10 minutes; if you bring it down, half as
--                      much meat again, a second hide and XP
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Hunter = K.Hunter or {}
local J = K.Hunter
local function LOG(fmt, ...) K.log("Hunter", fmt, ...) end
local ID = "hunter."
local INSTINCT, MARK, CLEAN, TROPHY = ID .. "hunting_instinct", ID .. "mark_prey", ID .. "clean_kill", ID .. "trophy_hunt"
J.NEAR, J.MARK_RANGE, J.TROPHY_RANGE = 30, 40, 60
J.CLEAN_HITS, J.CLEAN_MEAT, J.TROPHY_MEAT = 2, 0.20, 0.30

FX.def(ID .. "animal_knowledge", {})
FX.def(INSTINCT, {})
N.forage(INSTINCT, { Tracks = true, Animals = true, DeadAnimals = true }, 1.25)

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
FX.def(MARK, {
    cd = 240, dur = 180,
    use = function(p)
        local a, q = J.aim(p, J.MARK_RANGE)
        if not a then return false, "IGUI_RNR_Why_noWild", J.MARK_RANGE end
        local o = FX.start(p, MARK, { a = a, t = typeOf(a) })
        N.follow(p, MARK, o)
        return true, "IGUI_RNR_Msg_prey", "IGUI_RNR_An_" .. (N.kind(o.t) or "other"), tostring(math.floor(q.d + 0.5))
    end,
    tick = function(p, e, o)
        if not N.follow(p, MARK, o) then FX.stop(p, MARK); FX.pushTimes(p, e) end
    end,
    done = function(p) K.toClient(p, "prey", { ab = MARK }) end,
})
FX.def(TROPHY, {
    cd = 1800, dur = 600,
    use = function(p)
        local x, y = FX.pos(p)
        local best, size
        for _, q in ipairs(N.animals(x, y, J.TROPHY_RANGE, function(a) return N.wild(a) and call(a, "isBaby") ~= true end)) do
            local s = tonumber(call(q.a, "getAnimalSize")) or 0
            if not best or s > size then best, size = q, s end
        end
        if not best then return false, "IGUI_RNR_Why_noWild", J.TROPHY_RANGE end
        local o = FX.start(p, TROPHY, { a = best.a, t = typeOf(best.a), id = N.animalId(best.a) })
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
    if t and N.give(p, t) then FX.tell(p, "IGUI_RNR_Msg_secondHide") end
end)
-- the nearest wild animal for the line on the screen (this player's own game sees it)
function J.nearest(p)
    local x, y = FX.pos(p)
    local q = N.animals(x, y, J.NEAR, N.wild)[1]
    if not q then return nil end
    return q, N.way(q.x - x, q.y - y)
end

return J
