--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: two boards (client)
--   farm   Farm Management: animals, troughs and plants around you, those in
--          need of something first
--   meal   Meal Planning: food carried, what to eat first, what it adds up
--          to, and how the body stands
-- Pictures only, the words come with the mouse. Read on opening and with the
-- Refresh button. Only looks things up.
--============================================================================

require "HARMONIE_RNR/RNR_Bench"
local K = HARMONIE_RNR
local C, FX, N, BX, CD, BN = K.Client, K.FX, K.Nature, K.Box, K.Cards, K.Bench
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
local tile, zone = CD.tile, CD.zone
K.Farm = K.Farm or {}
local FM = K.Farm
FM.RANGE = 40
FM.MOST = 24           -- pictures in one zone
local function LOG(fmt, ...) K.log("Farm", fmt, ...) end
local function num(o, m, ...) return tonumber(call(o, m, ...)) end
local function r0(n) return string.format("%.0f", tonumber(n) or 0) end
local function r1(n) return string.format("%.1f", tonumber(n) or 0) end
local function share(n) return math.max(0, math.min(1, tonumber(n) or 0)) end
local function rgb(abId) return K.PROFS[K.ABILITY[abId].prof].rgb end
local BOARD, PLAN = "rancher.farm_management", "garden_chef.meal_planning"

-- worst first, only so many
local function worst(list)
    table.sort(list, function(a, b) return a.bad > b.bad end)
    local out = {}
    for i = 1, math.min(FM.MOST, #list) do out[i] = list[i].t end
    return out
end
-- a tip of lines { key, value }
local function lines(title, rows)
    local s = title
    for _, q in ipairs(rows) do s = s .. "|" .. T("IGUI_RNR_Ca_" .. q[1]) .. ": " .. q[2] end
    return s
end
local function pc(v) return T("IGUI_RNR_Pc", r0(share(v) * 100)) end

-- ------------------------------------------------------------------ the farm
function FM.animals(px, py)
    local list, need = {}, 0
    for _, q in ipairs(N.animals(px, py, FM.RANGE, function(a) return not N.wild(a) end)) do
        local a = q.a
        local d = call(a, "getData")
        local t = call(a, "getAnimalType")
        local health = share(num(a, "getHealth") or 1)
        local hunger, thirst = share(FX.stat(a, "HUNGER")), share(FX.stat(a, "THIRST"))
        local worry = math.max(hunger, thirst, 1 - health)
        local milk = call(a, "isFemale") == true and call(d, "canHaveMilk") == true and (num(d, "getMaxMilk") or 0) > 0 and share((num(d, "getMilkQuantity") or 0) / num(d, "getMaxMilk")) or nil
        local wool = (num(d, "getMaxWool") or 0) > 0 and share((num(d, "getWoolQuantity") or 0) / num(d, "getMaxWool")) or nil
        local badge = worry >= 0.5 and (worry == thirst and "water" or worry == hunger and "hunger" or "health") or call(d, "isPregnant") == true and "baby" or (milk or 0) >= 0.5 and "milk" or (wool or 0) >= 0.7 and "wool" or nil
        if worry >= 0.5 then need = need + 1 end
        local rows = { { "health", pc(health) }, { "hunger", pc(hunger) }, { "thirstNow", pc(thirst) }, { "stress", pc((num(a, "getStress") or 0) / 100) } }
        if milk then rows[#rows + 1] = { "milk", pc(milk) } end
        if wool then rows[#rows + 1] = { "wool", pc(wool) } end
        if call(d, "isPregnant") == true then rows[#rows + 1] = { "pregnant", T("IGUI_RNR_Ca_yes") } end
        rows[#rows + 1] = { "mateWay", T("IGUI_RNR_Ca_tiles", r0(q.d)) }
        list[#list + 1] = { bad = worry, t = { ic = N.icon(t), v = "", bar = 1 - worry, badge = badge, tip = lines(tostring(call(a, "getFullName") or CD.kindName(t)), rows), fn = function() local card = CD.animal(C.me(), a); if card then BX.card(card) end end } }
    end
    return worst(list), #list, need
end
-- the places animals eat and drink at, of the marked areas near
function FM.troughs(px, py, pz)
    local list, need, seen = {}, 0, {}
    if not DesignationZoneAnimal or not DesignationZoneAnimal.getZone then return {}, 0, 0 end
    for dx = -FM.RANGE, FM.RANGE, 4 do
        for dy = -FM.RANGE, FM.RANGE, 4 do
            local ok, z = pcall(DesignationZoneAnimal.getZone, math.floor(px) + dx, math.floor(py) + dy, pz)
            if ok and z and not seen[z] then
                seen[z] = true
                local all = call(z, "getTroughsConnected")
                for i = 0, (num(all, "size") or 0) - 1 do
                    local o = all:get(i)
                    if o and not seen[o] then
                        seen[o] = true
                        local water, max = num(o, "getWater") or 0, num(o, "getMaxWater") or 0
                        local feed, fmax = num(o, "getCurrentFeedAmount") or 0, num(o, "getMaxFeed") or 0
                        local fw, ff = max > 0 and share(water / max) or 0, fmax > 0 and share(feed / fmax) or 0
                        -- one trough holds water or feed, never both
                        local wet = water > 0
                        local fill = wet and fw or ff
                        if fill < 0.2 then need = need + 1 end
                        list[#list + 1] = { bad = 1 - fill, t = { ic = "trough", badge = wet and "water" or feed > 0 and "wheat" or "warn", v = "", bar = fill,
                            tip = lines(T("IGUI_RNR_Ca_trough"), { { "water", pc(fw) }, { "feed", pc(ff) }, { "guests", tostring(num(call(o, "getLinkedAnimals"), "size") or 0) } }) } }
                    end
                end
            end
        end
    end
    return worst(list), #list, need
end
function FM.plants(px, py)
    local sys = CFarmingSystem and CFarmingSystem.instance
    local list, need = {}, 0
    for i = 1, tonumber(sys and call(sys, "getLuaObjectCount")) or 0 do
        local q = call(sys, "getLuaObjectByIndex", i)
        if q and q.typeOfSeed and q.x and math.abs(q.x - px) <= FM.RANGE and math.abs(q.y - py) <= FM.RANGE and (q.state == "seeded" or call(q, "isAlive") == true) and q.state ~= "plow" then
            local conf = farming_vegetableconf and farming_vegetableconf.props and farming_vegetableconf.props[q.typeOfSeed] or {}
            local water, want, health = tonumber(q.waterLvl) or 0, tonumber(q.waterNeeded) or 0, tonumber(q.health) or 0
            local dry = want > 0 and water < want
            local sick = math.max(tonumber(q.mildewLvl) or 0, tonumber(q.aphidLvl) or 0, tonumber(q.fliesLvl) or 0, tonumber(q.slugsLvl) or 0)
            local ripe = q.hasVegetable == true
            local badge = ripe and "yes" or dry and "water" or sick > 0 and "bugs" or q.hasWeeds == true and "plant" or nil
            if dry or sick > 0 or ripe or q.hasWeeds == true then need = need + 1 end
            local ok, name = pcall(getText, "Farming_" .. tostring(q.typeOfSeed))
            local rows = { { "health", r0(health) .. " / 100" }, { "water", r0(water) .. " / " .. r0(want) }, { "stage", tostring(q.nbOfGrow or "?") } }
            if ripe then rows[#rows + 1] = { "ripe", T("IGUI_RNR_Ca_yes") } end
            if sick > 0 then rows[#rows + 1] = { "sick", r0(sick) } end
            if q.hasWeeds == true then rows[#rows + 1] = { "weeds", T("IGUI_RNR_Ca_yes") } end
            local item = conf.vegetableName and tostring(conf.vegetableName) or nil
            list[#list + 1] = { bad = (ripe and 3 or 0) + (dry and 2 or 0) + share(sick / 100) + (1 - share(health / 100)), t = { ic = "leaf", tex = item and WIN.itemTex(item) or nil, v = "", bar = share(health / 100), badge = badge, tip = lines(ok and name ~= "Farming_" .. tostring(q.typeOfSeed) and tostring(name) or tostring(q.typeOfSeed), rows) } }
        end
    end
    return worst(list), #list, need
end
function FM.farm()
    local p = C.me()
    local x, y, z = FX.pos(p)
    local zones = {}
    for _, q in ipairs({ { "paw", "animals", FM.animals }, { "trough", "troughs", FM.troughs }, { "wheat", "plants", FM.plants } }) do
        local ok, list, n, need = pcall(q[3], x, y, z)
        if not ok then K.logOnce("farm:" .. q[2], "Farm", "the zone %s could not be read: %s", q[2], tostring(list)); list, n, need = {}, 0, 0 end
        if n == 0 then list = { tile("ban", "nothing", "", { dim = true, say = T("IGUI_RNR_Ca_tiles", tostring(FM.RANGE)) }) } end
        zones[#zones + 1] = zone(q[1], q[2], list, { tw = 58, th = 62, right = need > 0 and need .. " ! / " .. n or tostring(n), rcol = need > 0 and COL.gold or COL.good, tip = T("IGUI_RNR_Z_" .. q[2] .. "_t") })
    end
    return { title = C.abilityName(BOARD), zones = zones, w = 640, col = rgb(BOARD),
        buttons = { { label = T("IGUI_RNR_Refresh"), icon = "refresh", tip = T("IGUI_RNR_RefreshTip2"), fn = function() FM.open("farm") end } } }
end

-- ------------------------------------------------------------------ the meals
function FM.meal()
    local p = C.me()
    local list, sum, n = {}, { kcal = 0, prot = 0, carb = 0, fat = 0, hunger = 0 }, 0
    N.walk(p, function(it, t)
        if not N.isFood(it) or call(it, "isRotten") == true then return end
        local hung = -(num(it, "getHungChange") or 0) * 100
        if hung <= 0 then return end
        n = n + 1
        local fresh, rot = CD.keeps(it)
        local kcal = num(it, "getCalories") or 0
        sum.kcal, sum.prot, sum.carb, sum.fat, sum.hunger = sum.kcal + kcal, sum.prot + (num(it, "getProteins") or 0), sum.carb + (num(it, "getCarbohydrates") or 0), sum.fat + (num(it, "getLipids") or 0), sum.hunger + hung
        list[#list + 1] = { bad = rot and -rot or -100000, t = { ic = "dish", tex = WIN.itemTex(t), v = rot and r1(rot) or "", badge = not rot and "jar" or fresh > 0 and "leaf" or "warn", c = rot and (rot < 1 and COL.bad or rot < 3 and COL.gold or COL.text) or COL.good,
            tip = lines(N.name(it), { { "rottenIn", rot and T("IGUI_RNR_Ca_days", r1(rot)) or T("IGUI_RNR_Ca_forever") }, { "filling", r0(hung) }, { "energy", r0(kcal) .. " kcal" } }) } }
    end)
    local food = worst(list)
    if #food == 0 then food[1] = tile("ban", "noFood", "", { dim = true }) end
    local nut = call(p, "getNutrition")
    local weight, kcal = num(nut, "getWeight"), num(nut, "getCalories")
    local up, down = call(nut, "isIncWeight") == true or call(nut, "isIncWeightLot") == true, call(nut, "isDecWeight") == true
    local hungry, dry = FX.stat(p, "HUNGER"), FX.stat(p, "THIRST")
    local body = {
        tile("hunger", "hunger", "", { bar = share(hungry), bc = WIN.toneOf(share(hungry), true) }),
        tile("water", "thirstNow", "", { bar = share(dry), bc = WIN.toneOf(share(dry), true) }),
    }
    if weight then body[#body + 1] = tile("weight", "bodyWeight", r0(weight), { say = r0(weight) .. " kg", badge = up and "to_N" or down and "to_S" or nil, help = "bodyWeight_t", c = weight >= 75 and weight <= 85 and COL.good or COL.gold }) end
    if kcal then body[#body + 1] = tile("energy", "store", r0(kcal), { say = r0(kcal) .. " kcal", help = "store_t", c = kcal >= 0 and COL.good or COL.bad }) end
    -- what the food carried does to that store, and which way the weight goes then
    if kcal then
        local after = kcal + sum.kcal
        body[#body + 1] = tile(after >= 0 and "to_N" or "to_S", "after", r0(after), { say = r0(after) .. " kcal", help = after >= 0 and "after_up" or "after_down", c = weight and ((weight > 85 and after < 0) or (weight < 75 and after > 0) or (weight >= 75 and weight <= 85)) and COL.good or COL.gold })
    end
    return { title = C.abilityName(PLAN), w = 560, col = rgb(PLAN), zones = {
        zone("clock", "eatFirst", food, { tw = 62, th = 74, right = tostring(n), tip = T("IGUI_RNR_Z_eatFirst_t") }),
        zone("bag", "total", {
            tile("hunger", "filling", r0(sum.hunger), { help = "filling_t" }),
            tile("energy", "energy", r0(sum.kcal), { say = r0(sum.kcal) .. " kcal", help = "energyDay_t" }),
            tile("meat", "protein", r0(sum.prot), { say = r0(sum.prot) .. " g" }),
            tile("wheat", "carbs", r0(sum.carb), { say = r0(sum.carb) .. " g" }),
            tile("fat", "fat", r0(sum.fat), { say = r0(sum.fat) .. " g" }),
        }, { half = true, tw = 74 }),
        zone("person", "body", body, { half = true, tw = 74 }),
    }, buttons = { { label = T("IGUI_RNR_Refresh"), icon = "refresh", tip = T("IGUI_RNR_RefreshTip2"), fn = function() FM.open("meal") end } } }
end

function FM.open(id)
    local p = C.me()
    if not p or not C.st then return end
    local ab = id == "farm" and BOARD or PLAN
    if not K.has(p, ab) then return C.tell(T("IGUI_RNR_Why_notOpen"), true) end
    local ok, d = pcall(id == "farm" and FM.farm or FM.meal)
    if not ok then return K.logOnce("board:" .. id, "Farm", "the board %s FAILED: %s", id, tostring(d)) end
    LOG("board %s opened", id)
    return BX.card(d)
end
BN.OPEN[BOARD] = function() return FM.open("farm") end
C.H.board = function(args) FM.open(args.id == "farm" and "farm" or "meal") end

-- right-click on a trough, a plant or one of the animals
function FM.option(context)
    return BN.option(context, BOARD, nil, true, function() FM.open("farm") end)
end
function FM.world(context, p, objects)
    if not K.has(p, BOARD) then return end
    local sq
    for _, o in ipairs(objects or {}) do
        sq = sq or call(o, "getSquare")
        if instanceof(o, "IsoFeedingTrough") then return FM.option(context) end
    end
    local sys = CFarmingSystem and CFarmingSystem.instance
    if sq and sys and call(sys, "getLuaObjectOnSquare", sq) then return FM.option(context) end
end

return FM
