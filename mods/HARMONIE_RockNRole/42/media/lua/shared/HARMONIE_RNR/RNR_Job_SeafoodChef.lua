--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 13 Chef (Cooking + Fishing)
--
--   Freshness Check  right-click food: how long it still keeps, raw or safe
--                    (client/RNR_Cards.lua)
--   Swift Prep       putting ingredients together and the game's cooking
--                    recipes take 20 percent less time
--   Signature Dish   a dish of two or more kinds makes whoever eats it happier
--   Pro Kitchen      a big dish (four or more ingredients) loses nothing: it
--                    counts as made fresh and feeds 10 percent more
--   Ocean Feast      ULTIMATE: a big cooked dish becomes up to six plates; who
--                    eats one is calmer and rests 25 percent faster for 10
--                    minutes
--============================================================================

require "HARMONIE_RNR/RNR_Job_GardenChef"
require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local FX, N, call = K.FX, K.Nature, K.call
K.SeafoodChef = K.SeafoodChef or {}
local J = K.SeafoodChef
local function LOG(fmt, ...) K.log("SeafoodChef", fmt, ...) end
local ID = "seafood_chef."
local PREP, SIGN, PRO, FEAST = ID .. "swift_prep", ID .. "signature_dish", ID .. "pro_kitchen", ID .. "ocean_feast"
J.FASTER, J.BIG, J.MORE = 0.20, 4, 0.10
J.PLATE, J.PLATES, J.SHARE = "Base.RNR_FeastPlate", 6, 0.08

FX.def(ID .. "freshness_check", {})

-- the game's recipes of the group "Cooking" (craftrecipes_index.txt)
J.RECIPES = {}
for _, x in ipairs({
    "MakeCoffeeMug", "MakeCoffeeTeacup", "MakeToast", "Get6Biscuits", "Get6Cookies", "Get6Muffins", "MakeBaguetteDough", "MakeBiscuits", "MakeBreadDough",
    "MakeCakeBatter", "MakeChocolateChipCookieDough", "MakeChocolateCookieDough", "MakeOatmealCookieDough", "MakePieDough", "MakeShortbreadCookieDough",
    "MakeSugarCookieDough", "PlaceCakeInBakingPan", "PlacePieInBakingPan", "PrepareMuffins", "SliceBread", "SliceCakeOrPie", "SliceHead", "OpenCannedFood",
    "OpenCannedFood2", "OpenCannedFoodWithKnifeOrSharpStoneFlake", "OpenDentedUnlabeledCan", "OpenDentedUnlabeledCanWithKnifeOrSharpStoneFlake", "OpenUnlabeledCan",
    "OpenUnlabeledCanWithKnifeOrSharpStoneFlake", "OpenWaterRationCan", "OpenWaterRationCanWithKnifeOrSharpStoneFlake", "ButcherSmallAnimal", "CutChicken", "CutTurkey",
    "EmptyPan", "EmptyTray", "GetBaconBits", "GetBaconRashers", "HalveFillet", "Make2Bowls", "Make4Bowls", "MakeBowlOfBeans", "MakeBowlOfCereal", "MakeBowlOfOatmeal",
    "MakeCabbageRolls", "MakeFriedOnionRings", "MakeFriedShrimp", "MakeGravy", "MakeGuacamole", "MakeHalloweenPumpkin", "MakeHotDog", "MakeMaki", "MakeMeatPatty",
    "MakeMilkFromPowderBottle", "MakeMilkFromPowderBucket", "MakeOnigiri", "MakePancake", "MakePizza", "MakeSquidCalamari", "MakeSushi", "MakeTortillaChips",
    "open_mac_and_cheese", "OpenBagOfFrozenFood", "OpenCandyPackage", "OpenEggCarton", "OpenHotdogPack", "OpenPackOfBuns", "PlacePastaInCookingPot2",
    "PlacePastaInSaucepan2", "PlaceRiceInCookingPot2", "PlaceRiceInSaucepan2", "PrepareOmelette", "PutEggsInCarton", "ScoopIceCream", "SliceBaloney", "SliceFillet",
    "SliceHam", "SlicePizza", "SlicePumpkin", "SliceSalami", "SliceWatermelon", "SmashPumpkin", "SmashWatermelon", "MakeJar", "OpenJarOfFood",
}) do J.RECIPES[x] = true end
FX.def(PREP, {})
FX.work({ "ISAddItemInRecipe" }, PREP, function() return J.FASTER end)
FX.work({ "ISHandcraftAction" }, PREP, function(p, action)
    return J.RECIPES[tostring(call(action.craftRecipe, "getName") or "")] and J.FASTER or 0
end)

FX.def(SIGN, {})
N.on("cooked", SIGN, function(p, dish)
    local _, kinds = N.parts(dish)
    if kinds < 2 then return end
    if N.dishWord(dish, "joy", K.nameOf(p)) then
        N.sync(p, dish)
        LOG("%s made a signature dish: %s (%d kinds)", K.nameOf(p), N.name(dish), kinds)
        FX.tell(p, "IGUI_RNR_Msg_joy")
    end
end)
FX.def(PRO, {})
N.on("cooked", PRO, function(p, dish)
    local md = call(dish, "getModData")
    if not md or md.RNR_pro or N.parts(dish) < J.BIG then return end
    md.RNR_pro = true
    N.scale(dish, 1 + K.capped("Yield", J.MORE))
    call(dish, "setAge", 0)
    N.sync(p, dish)
    LOG("%s: a big dish done well (%s)", K.nameOf(p), N.name(dish))
    FX.tell(p, "IGUI_RNR_Msg_pro")
end)

-- ------------------------------------------------------------------ plates: real things, to eat or to hand over
function J.plates(it)
    return math.min(J.PLATES, math.floor(-(tonumber(call(it, "getHungChange")) or 0) / J.SHARE + 0.01))
end
function J.big(it)
    if tostring(call(it, "getFullType")) == J.PLATE then return false end
    if N.parts(it) < 2 or call(it, "isRotten") == true or call(it, "isBurnt") == true then return false end
    if call(it, "isCookable") == true and call(it, "isCooked") ~= true then return false end
    return J.plates(it) >= 2
end
FX.def(FEAST, {
    cd = 1800, lack = K.Nature.lacks(nil, { { "ic_dish", "feast", function(p) return K.GardenChef.dish(p, J.big) ~= nil end } }),
    use = function(p)
        local it = K.GardenChef.dish(p, J.big)
        if not it then return false, "IGUI_RNR_Why_noFeast" end
        local n, name = J.plates(it), N.name(it)
        local v = {}
        for _, x in ipairs({ "Calories", "Lipids", "Carbohydrates", "Proteins", "BaseHunger", "HungChange", "ThirstChange" }) do v[x] = tonumber(call(it, "get" .. x)) end
        local age, back = tonumber(call(it, "getAge")) or 0, call(it, "getReplaceOnUse")
        if it == call(p, "getPrimaryHandItem") or it == call(p, "getSecondaryHandItem") then call(p, "removeFromHands", it) end
        local made = 0
        for _ = 1, n do
            local plate = N.give(p, J.PLATE, function(q)
                for x, a in pairs(v) do if q["set" .. x] then call(q, "set" .. x, a / n) end end
                call(q, "setAge", age)
                call(q, "setName", K.T("IGUI_RNR_PlateName", name))
                call(q, "setCustomName", true)
                local md = call(q, "getModData")
                md.RNR_dish, md.RNR_by = "feast", K.nameOf(p)
            end)
            if plate then made = made + 1 end
        end
        if made == 0 then return false, "IGUI_RNR_Why_herbItem" end
        N.remove(p, it)
        -- the pot or bowl it was in
        if back and tostring(back) ~= "" then
            back = tostring(back)
            N.give(p, back:find(".", 1, true) and back or "Base." .. back)
        end
        LOG("%s: a feast of %d plates (%s)", K.nameOf(p), made, name)
        return true, "IGUI_RNR_Msg_feast", tostring(made)
    end,
})

return J
