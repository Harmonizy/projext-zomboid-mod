--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 12 Garden Chef (Farming + Cooking)
--
--   Nutrition Insight  right-click food: a card with everything in it
--                      (client/RNR_Cards.lua)
--   Zero Waste         an ingredient is left over 15 times out of 100
--   Fresh Recipe       a dish of 3 or more different, fresh ingredients lifts
--                      the mood and gives endurance back when eaten
--   Meal Planning      the food you carry on one board: what to eat first,
--                      energy, protein (client/RNR_Farm.lua)
--   Perfect Diet       one dish made for a body: less endurance used, or more
--                      Strength and Fitness XP, for half an hour
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.GardenChef = K.GardenChef or {}
local J = K.GardenChef
local function LOG(fmt, ...) K.log("GardenChef", fmt, ...) end
local ID = "garden_chef."
local WASTE, FRESH, PLAN, DIET = ID .. "zero_waste", ID .. "fresh_recipe", ID .. "meal_planning", ID .. "perfect_diet"
J.WASTE, J.KINDS = 15, 3

FX.def(ID .. "nutrition_insight", {})
FX.def(WASTE, {})
-- the part that went into the dish comes back as a piece of the same kind
N.on("cooked", WASTE, function(p, dish, used, b)
    if b.spice or b.hung >= 0 or FX.rand(100) >= J.WASTE then return end
    local part = b.hung - math.min(0, b.left)      -- both below zero
    if part >= -0.001 then return end
    local it = N.give(p, b.t, function(it)
        local full = tonumber(call(it, "getHungChange")) or 0
        if full < 0 then N.scale(it, part / full) end
        if it.setAge then call(it, "setAge", b.age) end
        if b.w > 0 and it.setActualWeight and b.hung < 0 then
            call(it, "setActualWeight", b.w * part / b.hung)
            call(it, "setCustomWeight", true)
        end
    end)
    if it then
        LOG("%s: an ingredient is left over (%s)", K.nameOf(p), b.t)
        FX.tell(p, "IGUI_RNR_Msg_waste", "item:" .. b.t)
    end
end)

-- a word on the dish: "fresh sea"; true when it is new
function N.dishWord(dish, word, by)
    local md = call(dish, "getModData")
    if not md or tostring(md.RNR_dish or ""):find(word, 1, true) then return false end
    md.RNR_dish = md.RNR_dish and md.RNR_dish .. " " .. word or word
    md.RNR_by = by
    return true
end
FX.def(FRESH, {})
N.on("cooked", FRESH, function(p, dish, used, b)
    local md = call(dish, "getModData")
    if not md then return end
    if not b.fresh and not b.spice then md.RNR_old = true end
    local _, kinds = N.parts(dish)
    if md.RNR_old or kinds < J.KINDS then return end
    if N.dishWord(dish, "fresh", K.nameOf(p)) then
        N.sync(p, dish)
        LOG("%s made a fresh dish: %s (%d kinds)", K.nameOf(p), N.name(dish), kinds)
        FX.tell(p, "IGUI_RNR_Msg_fresh")
    end
end)
FX.def(PLAN, {
    cd = 5,
    use = function(p)
        K.toClient(p, "board", { id = "meal" })
        return true
    end,
})

-- ------------------------------------------------------------------ the dish in hand, else the most filling cooked dish carried
function J.dish(p, test)
    local hand = call(p, "getPrimaryHandItem")
    if N.isFood(hand) and (not test or test(hand)) then return hand end
    local best, h
    N.walk(p, function(it)
        if N.isFood(it) and N.parts(it) >= 2 and (not test or test(it)) then
            local v = tonumber(call(it, "getHungChange")) or 0
            if not best or v < h then best, h = it, v end
        end
    end)
    return best
end
FX.def(DIET, {
    cd = 1800,
    picks = { { "vigor", "IGUI_RNR_Pick_vigor" }, { "power", "IGUI_RNR_Pick_power" } },
    use = function(p, e, args)
        local it = J.dish(p)
        if not it then return false, "IGUI_RNR_Why_noDish" end
        if call(it, "isRotten") == true then return false, "IGUI_RNR_Why_rottenDish" end
        local pick = args.pick == "power" and "power" or "vigor"
        local md = call(it, "getModData")
        md.RNR_diet, md.RNR_by = pick, K.nameOf(p)
        N.sync(p, it)
        K.toClient(p, "foodmark", { id = tonumber(call(it, "getID")), diet = pick, by = md.RNR_by, dish = md.RNR_dish })
        LOG("%s made a perfect dish (%s): %s", K.nameOf(p), pick, N.name(it))
        return true, "IGUI_RNR_Msg_diet", N.name(it)
    end,
})

return J
