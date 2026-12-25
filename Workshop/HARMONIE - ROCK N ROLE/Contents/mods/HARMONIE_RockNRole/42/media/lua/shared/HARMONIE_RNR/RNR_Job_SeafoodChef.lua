--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 13 Seafood Chef (Cooking + Fishing)
--
--   Freshness Check       right-click fish or seafood: how long it still keeps
--                         (client/RNR_Cards.lua)
--   Clean Fillet          fillets 15 percent bigger
--   Seafood Preservation  dried, smoked or pickled fish that keeps for weeks
--   Seafood Cuisine       a dish with seafood and one more kind calms and
--                         gives endurance back when eaten
--   Ocean Feast           one seafood dish for everyone within 6 tiles
--============================================================================

require "HARMONIE_RNR/RNR_Job_GardenChef"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.SeafoodChef = K.SeafoodChef or {}
local J = K.SeafoodChef
local function LOG(fmt, ...) K.log("SeafoodChef", fmt, ...) end
local ID = "seafood_chef."
local FILLET, KEEP, CUISINE, FEAST = ID .. "clean_fillet", ID .. "seafood_preservation", ID .. "seafood_cuisine", ID .. "ocean_feast"
J.FILLET, J.RANGE, J.GUESTS, J.HUNGER = 1.15, 6, 8, 0.15

FX.def(ID .. "freshness_check", {})
FX.def(FILLET, {})
N.on("crafted", FILLET, function(p, recipe, new)
    if recipe ~= "SliceFillet" then return end
    local n = 0
    for _, it in ipairs(new) do
        if call(it, "getFullType") == "Base.FishFillet" then N.scale(it, 1 + K.capped("Yield", J.FILLET - 1)); N.sync(p, it); n = n + 1 end
    end
    if n > 0 then K.logOnce("fillet:" .. K.nameOf(p), "SeafoodChef", "%s cuts bigger fillets: %d x %.2f (logged once)", K.nameOf(p), n, J.FILLET) end
end)

local FISH = N.set({ "FishFillet" })
local SALT = N.set({ "Salt", "SeasoningSalt" })
FX.def(KEEP, {})
N.craft(KEEP, {
    { id = "dry", out = "Base.RNR_DriedFish", n = 2, ic = "ic_dry", sec = 5, needs = { { types = FISH, n = 2, ic = "ic_fillet", key = "IGUI_RNR_Need_fillet" }, { types = SALT, n = 1, ic = "ic_salt", key = "IGUI_RNR_Need_salt" } }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Cooking", 15 } },
    { id = "smoke", out = "Base.RNR_SmokedFish", n = 2, ic = "ic_smoke", sec = 6, needs = { { types = FISH, n = 2, ic = "ic_fillet", key = "IGUI_RNR_Need_fillet" }, { types = N.set({ "Charcoal" }), n = 2, ic = "ic_fire", key = "IGUI_RNR_Need_charcoal" } }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Cooking", 20 } },
    { id = "pickle", out = "Base.RNR_PickledFish", n = 1, ic = "ic_jar", sec = 6, needs = { { types = FISH, n = 2, ic = "ic_fillet", key = "IGUI_RNR_Need_fillet" }, { types = N.set({ "Vinegar2", "Vinegar_Jug" }), n = 2, uses = true, ic = "ic_water", key = "IGUI_RNR_Need_vinegar" }, { types = N.set({ "EmptyJar" }), n = 1, ic = "ic_jar", key = "IGUI_RNR_Need_jar" }, { types = N.set({ "JarLid" }), n = 1, ic = "ic_disc", key = "IGUI_RNR_Need_lid" } }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Cooking", 25 } },
})

FX.def(CUISINE, {})
N.on("cooked", CUISINE, function(p, dish)
    local _, kinds = N.parts(dish)
    if kinds < 2 or not N.isSea(dish) then return end
    if N.dishWord(dish, "sea", K.nameOf(p)) then
        N.sync(p, dish)
        LOG("%s made a seafood dish: %s (%d kinds)", K.nameOf(p), N.name(dish), kinds)
        FX.tell(p, "IGUI_RNR_Msg_sea")
    end
end)

-- a dish of seafood big enough for a round: cooked, not rotten
function J.sea(it)
    if not N.isSea(it) or call(it, "isRotten") == true or call(it, "isBurnt") == true then return false end
    if (tonumber(call(it, "getHungChange")) or 0) > -J.HUNGER then return false end
    return call(it, "isCooked") == true or call(it, "isbDangerousUncooked") ~= true
end
FX.def(FEAST, {
    cd = 1800,
    use = function(p)
        local it
        local hand = call(p, "getPrimaryHandItem")
        if N.isFood(hand) and J.sea(hand) then it = hand end
        if not it then N.walk(p, function(x) if N.isFood(x) and J.sea(x) then it = x; return false end end) end
        if not it then return false, "IGUI_RNR_Why_noSea" end
        local name = N.name(it)
        if it == hand then call(p, "removeFromHands", it) end
        N.remove(p, it)
        local n = 0
        for _, o in ipairs(S.players()) do
            if n < J.GUESTS and not call(o, "isDead") and (o == p or FX.dist(p, o) <= J.RANGE) then
                n = n + 1
                FX.stats(o, { HUNGER = -0.35, ENDURANCE = 0.40, FATIGUE = -0.15, UNHAPPINESS = -25, BOREDOM = -25, STRESS = -0.20 })
                N.buff(o, "vigor", 900)
                if o ~= p then FX.tell(o, "IGUI_RNR_Msg_feastGuest", K.nameOf(p)) end
            end
        end
        LOG("%s: an ocean feast (%s) for %d", K.nameOf(p), name, n)
        return true, "IGUI_RNR_Msg_feast", tostring(n)
    end,
})

return J
