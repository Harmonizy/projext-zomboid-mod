--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 12 Nutritionist (Farming + Cooking)
--
--   Nutrition Insight  right-click food: a card with everything in it
--                      (client/RNR_Cards.lua)
--   Zero Waste         an ingredient is left over 10 times out of 100
--   Diet Cooking       one dish becomes light (a quarter less energy) or rich
--                      (a quarter more), protein stays; once per dish
--   Meal Planning      the food you carry on one board: what to eat first,
--                      energy, protein, your weight (client/RNR_Farm.lua)
--   Perfect Diet       ULTIMATE: one dish; whoever eats it gets hungry half as
--                      fast and rests 25 percent faster for 15 minutes
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.GardenChef = K.GardenChef or {}
local J = K.GardenChef
local function LOG(fmt, ...) K.log("GardenChef", fmt, ...) end
local ID = "garden_chef."
local WASTE, COOK, PLAN, DIET = ID .. "zero_waste", ID .. "diet_cooking", ID .. "meal_planning", ID .. "perfect_diet"
J.WASTE, J.LIGHT, J.RICH = 10, 0.25, 0.25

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

-- a word on the dish: "joy feast"; true when it is new
function N.dishWord(dish, word, by)
    local md = call(dish, "getModData")
    if not md or tostring(md.RNR_dish or ""):find(word, 1, true) then return false end
    md.RNR_dish = md.RNR_dish and md.RNR_dish .. " " .. word or word
    md.RNR_by = by
    return true
end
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
-- ------------------------------------------------------------------ light or rich
local function new(it) local md = call(it, "getModData"); return md ~= nil and not md.RNR_cal end
FX.def(COOK, {
    cd = 60, picks = { "light_meal", "rich_meal" }, lack = N.lacks(nil, { { "ic_dish", "dish", function(p) return J.dish(p, new) ~= nil end } }),
    use = function(p, e, args)
        local it = J.dish(p, new)
        if not it then return false, "IGUI_RNR_Why_noDish" end
        if call(it, "isRotten") == true then return false, "IGUI_RNR_Why_rottenDish" end
        local rich = args.pick == "rich_meal"
        local f = rich and 1 + K.capped("Yield", J.RICH) or 1 - J.LIGHT
        for _, x in ipairs({ "Calories", "Lipids", "Carbohydrates" }) do
            local v = tonumber(call(it, "get" .. x))
            if v and it["set" .. x] then call(it, "set" .. x, v * f) end
        end
        local md = call(it, "getModData")
        md.RNR_cal, md.RNR_by = rich and "rich_meal" or "light_meal", K.nameOf(p)
        N.sync(p, it)
        K.toClient(p, "foodmark", { id = tonumber(call(it, "getID")), diet = md.RNR_diet, by = md.RNR_by, dish = md.RNR_dish, cal = md.RNR_cal, kcal = tonumber(call(it, "getCalories")), lip = tonumber(call(it, "getLipids")), carb = tonumber(call(it, "getCarbohydrates")) })
        LOG("%s made a dish %s: %s", K.nameOf(p), rich and "rich" or "light", N.name(it))
        return true, rich and "IGUI_RNR_Msg_rich" or "IGUI_RNR_Msg_lightMeal", N.name(it)
    end,
})
FX.def(DIET, {
    cd = 1800, lack = N.lacks(nil, { { "ic_dish", "dish", function(p) return J.dish(p) ~= nil end } }),
    use = function(p)
        local it = J.dish(p)
        if not it then return false, "IGUI_RNR_Why_noDish" end
        if call(it, "isRotten") == true then return false, "IGUI_RNR_Why_rottenDish" end
        local md = call(it, "getModData")
        md.RNR_diet, md.RNR_by = "balance", K.nameOf(p)
        N.sync(p, it)
        K.toClient(p, "foodmark", { id = tonumber(call(it, "getID")), diet = md.RNR_diet, by = md.RNR_by, dish = md.RNR_dish, cal = md.RNR_cal })
        LOG("%s made a perfect dish: %s", K.nameOf(p), N.name(it))
        return true, "IGUI_RNR_Msg_diet", N.name(it)
    end,
})

return J
