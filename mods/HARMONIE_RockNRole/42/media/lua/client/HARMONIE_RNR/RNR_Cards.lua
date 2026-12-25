--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: cards of living and dead things (client)
--
-- A right-click on the thing itself opens a card: zones of pictures, the
-- words come with the mouse.
--   an animal     Farm Management, Meat Estimation, Selective Breeding
--   a dead one    Meat Estimation, Special Cuts
--   food          Nutrition Insight, Freshness Check, what a cook put on it
--   leather, bag  Leather Grading, Leather Lining
--   a stone       Stone Identification
--   water         Water Reading
-- and the tracks found while searching (Sign Reading, Footprint
-- Reading, Wildlife Map).
-- Only looks things up; nothing in the world changes here.
--============================================================================

require "HARMONIE_RNR/RNR_Look"
local K = HARMONIE_RNR
local C, FX, N, BX, LK = K.Client, K.FX, K.Nature, K.Box, K.Look
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
K.Cards = K.Cards or {}
local CD = K.Cards
local function LOG(fmt, ...) K.log("Cards", fmt, ...) end
local function num(o, m, ...) return tonumber(call(o, m, ...)) end
local function r0(n) return string.format("%.0f", tonumber(n) or 0) end
local function r1(n) return string.format("%.1f", tonumber(n) or 0) end
local function share(n) return math.max(0, math.min(1, tonumber(n) or 0)) end

-- a picture with a value; the words: IGUI_RNR_Ca_<key>, more of them in o.say / o.help
local function tile(ic, key, v, o)
    o = o or {}
    o.ic, o.v = ic, v
    local s = T("IGUI_RNR_Ca_" .. key)
    local more = o.say or (v ~= nil and v ~= "" and tostring(v)) or (o.bar and T("IGUI_RNR_Pc", r0(o.bar * 100)))
    if more then s = s .. ": " .. more end
    if o.help then s = s .. "|" .. T("IGUI_RNR_Ca_" .. o.help) end
    o.tip = s
    return o
end
local function zone(ic, key, tiles, o)
    o = o or {}
    o.ic, o.title, o.tiles = ic, T("IGUI_RNR_Z_" .. key), tiles
    return o
end
CD.tile, CD.zone = tile, zone
local function rgb(abId) return K.PROFS[K.ABILITY[abId].prof].rgb end

-- ------------------------------------------------------------------ an animal
local KNOW, EST, BREED = "rancher.farm_management", "livestock_producer.meat_estimation", "rancher.selective_breeding"
local CUTS = "livestock_producer.special_cuts"
local MIX = "rancher.farm_feed"
local GENE_IC = { maxSize = "gauge", meatRatio = "meat", strength = "fist", resistance = "shield", fertility = "baby", lifeExpectancy = "days", hungerResistance = "hunger", thirstResistance = "water", ageToGrow = "clock",
    maxMilk = "milk", milkInc = "milk", maxWool = "wool", woolInc = "wool", eggSize = "egg", eggsPerDay = "egg", eggClutch = "egg", stress = "stress", aggressiveness = "fist", maxWeight = "weight" }
function CD.kindName(t)
    local k = N.kind(t)
    return T("IGUI_RNR_An_" .. (k or "other"))
end
local function meatTiles(e)
    return {
        tile("knife", "ground", e.g1 .. "-" .. e.g2, { help = "ground_t" }),
        tile("steak", "hook", e.h1 .. "-" .. e.h2, { help = "hook_t", c = COL.good }),
        tile("hide", "hide", "", { badge = e.hide and "yes" or "no", say = T(e.hide and "IGUI_RNR_Ca_yes" or "IGUI_RNR_Ca_no"), dim = not e.hide }),
        tile("bone", "bones", tostring(e.bones), { dim = e.bones == 0 }),
        e.feather and tile("feather", "feather", "", { badge = "yes", say = T("IGUI_RNR_Ca_yes") }) or nil,
    }
end
function CD.animal(p, a)
    local t = tostring(call(a, "getAnimalType") or "")
    local d = call(a, "getData")
    local female, baby = call(a, "isFemale") == true, call(a, "isBaby") == true
    local zones = {}
    if K.has(p, KNOW) then
        local health = num(a, "getHealth") or 1
        local kg = num(d, "getWeight") or 0
        local stress = share((num(a, "getStress") or 0) / 100)
        local size, max = num(d, "getSize"), num(d, "getMaxSize")
        local list = {
            tile(N.icon(t), "kind", CD.kindName(t)),
            tile(female and "female" or "male", "sex", "", { say = T(female and "IGUI_RNR_Ca_female" or "IGUI_RNR_Ca_male") }),
            tile(baby and "baby" or "days", "age", "", { say = tostring(call(a, "getAgeText", false, 10) or T(baby and "IGUI_RNR_Ca_young" or "IGUI_RNR_Ca_grown")) }),
            tile("health", "health", "", { bar = share(health) }),
            tile("weight", "weight", kg >= 1 and r0(kg) .. " kg" or r0(kg * 1000) .. " g"),
            tile("stress", "stress", "", { bar = stress, bc = WIN.toneOf(stress, true), help = "stress_t" }),
            tile(N.wild(a) and "tree" or "home", "wild", "", { say = T(N.wild(a) and "IGUI_RNR_Ca_isWild" or "IGUI_RNR_Ca_isTame") }),
        }
        if size and max and max > 0 then list[#list + 1] = tile("gauge", "size", "", { bar = share(size / max), help = "size_t" }) end
        if call(d, "isPregnant") == true then
            local all = num(d, "getPregnantPeriod") or 0
            list[#list + 1] = tile("baby", "pregnant", "", { bar = all > 0 and share((num(d, "getPregnancyTime") or 0) / all) or 0, badge = "female" })
        end
        local milk, wool = num(d, "getMaxMilk") or 0, num(d, "getMaxWool") or 0
        if female and milk > 0 and call(d, "canHaveMilk") == true then list[#list + 1] = tile("milk", "milk", "", { bar = share((num(d, "getMilkQuantity") or 0) / milk) }) end
        if wool > 0 then list[#list + 1] = tile("wool", "wool", "", { bar = share((num(d, "getWoolQuantity") or 0) / wool) }) end
        zones[#zones + 1] = zone("paw", "animal", list, { col = rgb(KNOW) })
    end
    if K.has(p, EST) then
        local _, ratio = K.Rancher.gene(a, "meatRatio")
        local e = K.Livestock.estimate(call(a, "getTypeAndBreed"), num(a, "getAnimalSize") or num(d, "getSize"), ratio, call(p, "getPerkLevel", K.perk("Butchering")))
        if e then zones[#zones + 1] = zone("meat", "meat", meatTiles(e), { col = rgb(EST), tip = T("IGUI_RNR_Z_meat_t") }) end
    end
    if K.has(p, BREED) then
        local list, seen = {}, {}
        for _, name in ipairs(K.Rancher.GENES) do
            local v = K.Rancher.gene(a, name)
            if v then
                list[#list + 1] = tile(GENE_IC[name] or "dna", "gene_" .. name, "", { bar = v, badge = (name == "milkInc" or name == "woolInc" or name == "stress") and "more" or nil, bc = v >= 0.7 and COL.good or v >= 0.4 and COL.gold or COL.bad })
                seen[#seen + 1] = name
            end
        end
        local worth = K.Rancher.worth(a)
        zones[#zones + 1] = zone("dna", "genes", list, { col = rgb(BREED), tip = T("IGUI_RNR_Z_genes_t"), right = T("IGUI_RNR_Pc", r0(worth * 100)), rcol = WIN.toneOf(worth), tw = 58, th = 58 })
        local x, y = FX.pos(a)
        local best, w = K.Rancher.mate(a, K.Rancher.MALE, not female)
        local mate = {}
        if best then
            mate[1] = tile(N.icon(call(best.a, "getAnimalType")), "mate", T("IGUI_RNR_Pc", r0(w * 100)), { badge = female and "male" or "female", say = tostring(call(best.a, "getFullName") or CD.kindName(t)), help = "mate_t", c = WIN.toneOf(w) })
            mate[2] = tile("to_" .. N.way(best.x - x, best.y - y), "mateWay", r0(best.d), { say = T("IGUI_RNR_Ca_tiles", r0(best.d)) })
        else mate[1] = tile("ban", "noMate", "", { say = T("IGUI_RNR_Ca_tiles", tostring(K.Rancher.MALE)), dim = true }) end
        zones[#zones + 1] = zone("people", "mate", mate, { col = rgb(BREED) })
    end
    if #zones == 0 then return nil end
    return { title = tostring(call(a, "getFullName") or CD.kindName(t)), zones = zones, w = 560, col = zones[1].col }
end

-- ------------------------------------------------------------------ a dead one
function CD.carcass(p, b)
    local md = call(b, "getModData") or {}
    local t = tostring(md.AnimalType or call(b, "getAnimalType") or "")
    local e = K.has(p, EST) and K.Livestock.estimate(call(b, "getCarcassName"), num(b, "getAnimalSize"), md.meatRatio, call(p, "getPerkLevel", K.perk("Butchering"))) or nil
    local zones, buttons = {}, nil
    if e then
        zones[1] = zone("meat", "meat", meatTiles(e), { col = rgb(EST), tip = T("IGUI_RNR_Z_meat_t") })
        if md.RNR_trophy then zones[1].tiles[#zones[1].tiles + 1] = tile("crown", "trophy", "", { say = tostring(md.RNR_trophy), c = COL.gold }) end
        if md.RNR_prime then zones[1].tiles[#zones[1].tiles + 1] = tile("steak", "prime", "", { badge = "crown", say = tostring(md.RNR_prime), help = "prime_t" }) end
        if md.RNR_cuts then zones[1].tiles[#zones[1].tiles + 1] = tile("knife", "cuts", "", { badge = "yes", say = tostring(md.RNR_cuts), help = "cuts_t" }) end
    end
    if #zones == 0 then return nil end
    if K.has(p, CUTS) and not md.RNR_cuts and not md.RNR_cut and K.Bench then
        buttons = { { label = C.abilityName(CUTS), icon = "ic_knife", gold = true, tip = C.abilityTip(CUTS), fn = function() if BX.reportBox then BX.reportBox:close() end K.Bench.open(CUTS) end } }
    end
    return { title = T("IGUI_RNR_Ca_dead", CD.kindName(t)), zones = zones, buttons = buttons, w = 480, col = zones[1].col }
end

-- ------------------------------------------------------------------ food
local INSIGHT, FRESH = "garden_chef.nutrition_insight", "seafood_chef.freshness_check"
-- days until it is no longer fresh, days until it is rotten (nil = keeps)
function CD.keeps(it)
    local off, max, age = num(it, "getOffAge"), num(it, "getOffAgeMax"), num(it, "getAge") or 0
    if not off or not max or max > 100000 then return nil end
    return math.max(0, off - age), math.max(0, max - age), max
end
local MARK_IC = { joy = "mood", feast = "dish", prem = "steak", balance = "level", light_meal = "light", rich_meal = "energy" }
function CD.marks(it)
    local md = call(it, "getModData")
    local list = {}
    if not md then return list end
    local by = md.RNR_by and tostring(md.RNR_by) or nil
    for id in tostring(md.RNR_dish or ""):gmatch("%a+") do if MARK_IC[id] then list[#list + 1] = id end end
    if md.RNR_prem then list[#list + 1] = "prem" end
    if MARK_IC[md.RNR_diet or ""] then list[#list + 1] = md.RNR_diet end
    if MARK_IC[md.RNR_cal or ""] then list[#list + 1] = md.RNR_cal end
    for i, id in ipairs(list) do list[i] = tile(MARK_IC[id], "mark_" .. id, "", { help = "mark_" .. id .. "_t", say = by, badge = "crown" }) end
    return list
end
local function keepTiles(it)
    local fresh, rot, max = CD.keeps(it)
    local list = {}
    if call(it, "isRotten") == true then list[1] = tile("skull", "rotten", "", { c = COL.bad, say = T("IGUI_RNR_Ca_yes"), badge = "ban" })
    elseif not fresh then list[1] = tile("jar", "forever", "", { badge = "yes", say = T("IGUI_RNR_Ca_yes") })
    else
        list[1] = tile("leaf", "freshFor", r1(fresh), { say = T("IGUI_RNR_Ca_days", r1(fresh)), c = fresh > 1 and COL.good or fresh > 0 and COL.gold or COL.bad })
        list[2] = tile("skull", "rottenIn", r1(rot), { say = T("IGUI_RNR_Ca_days", r1(rot)), bar = share(rot / math.max(0.1, max)) })
    end
    if call(it, "isFrozen") == true then list[#list + 1] = tile("cold", "frozen", "", { badge = "yes", help = "frozen_t" }) end
    local burnt, raw = call(it, "isBurnt") == true, call(it, "isbDangerousUncooked") == true and call(it, "isCooked") ~= true
    list[#list + 1] = tile("fire", burnt and "burnt" or raw and "raw" or "safe", "", { badge = (burnt or raw) and "warn" or "yes", help = raw and "raw_t" or nil })
    return list
end
function CD.food(p, it)
    local zones = {}
    local insight, sea = K.has(p, INSIGHT), K.has(p, FRESH)
    if insight then
        local hung, thirst = -(num(it, "getHungChange") or 0) * 100, -(num(it, "getThirstChange") or 0) * 100
        zones[1] = zone("dish", "nutrition", {
            tile("hunger", "filling", r0(hung), { c = hung > 0 and COL.good or COL.dim, help = "filling_t" }),
            tile("energy", "energy", r0(num(it, "getCalories")), { say = r0(num(it, "getCalories")) .. " kcal" }),
            tile("meat", "protein", r0(num(it, "getProteins")), { say = r0(num(it, "getProteins")) .. " g" }),
            tile("wheat", "carbs", r0(num(it, "getCarbohydrates")), { say = r0(num(it, "getCarbohydrates")) .. " g" }),
            tile("fat", "fat", r0(num(it, "getLipids")), { say = r0(num(it, "getLipids")) .. " g" }),
            thirst ~= 0 and tile("water", "thirst", r0(thirst), { c = thirst > 0 and COL.good or COL.bad }) or nil,
        }, { col = rgb(INSIGHT) })
        local mood, bored = num(it, "getUnhappyChange") or 0, num(it, "getBoredomChange") or 0
        local list = zones[1].tiles
        if mood ~= 0 then list[#list + 1] = tile("mood", "mood", r0(-mood), { c = mood < 0 and COL.good or COL.bad, help = "mood_t" }) end
        local _, kinds, parts = N.parts(it)
        if kinds > 0 then
            local seen, l = {}, {}
            for _, t in ipairs(parts) do seen[t] = (seen[t] or 0) + 1 end
            for _, t in ipairs(parts) do if seen[t] then l[#l + 1] = { tex = WIN.itemTex(t), ic = "dish", v = "x" .. seen[t], tip = BX.itemName(t) }; seen[t] = nil end end
            zones[#zones + 1] = zone("list", "inside", l, { tw = 58, th = 58, right = tostring(kinds), tip = T("IGUI_RNR_Z_inside_t") })
        end
    end
    if insight or sea then
        local z = zone("clock", "keeps", keepTiles(it), { col = rgb(sea and FRESH or INSIGHT) })
        if #zones > 1 then table.insert(zones, 2, z) else zones[#zones + 1] = z end
    end
    local marks = CD.marks(it)
    if #marks > 0 then zones[#zones + 1] = zone("crown", "marks", marks, {}) end
    if #zones == 0 then return nil end
    return { title = N.name(it), zones = zones, w = 520, col = zones[1].col }
end

-- ------------------------------------------------------------------ leather and bags
local GRADE, LINE = "leatherworker.leather_grading", "leatherworker.leather_lining"
function CD.leather(p, it, t)
    local L = K.Leather
    local zones, buttons = {}, nil
    local bag = instanceof(it, "InventoryContainer")
    local crude = t:match("Leather_Crude_(%a+)")
    if K.has(p, GRADE) then
        local c, max = L.worn(it)
        local list = {}
        if crude then
            local n = L.PIECES[crude]
            local tan = t:find("_Tan", 1, true) ~= nil
            list[1] = tile("gauge", "hideSize", T("IGUI_RNR_Ca_hide_" .. crude))
            if n then list[#list + 1] = tile("strong", "strips", tostring(n), { help = "strips_t", c = COL.good }) end
            list[#list + 1] = tile("hide", "tanned", "", { badge = tan and "yes" or "no", say = T(tan and "IGUI_RNR_Ca_yes" or "IGUI_RNR_Ca_no"), help = not tan and "tanned_t" or nil })
        elseif instanceof(it, "Clothing") or bag then
            if c and max and max > 0 then list[1] = tile("shield", "condition", c .. "/" .. max, { bar = share(c / max) }) end
            if instanceof(it, "Clothing") then
                for _, q in ipairs({ { "wound", "getBiteDefense", "bite" }, { "knife", "getScratchDefense", "scratch" }, { "aim", "getBulletDefense", "bullet" } }) do
                    local v = num(it, q[2])
                    if v then list[#list + 1] = tile(q[1] == "wound" and "skull" or q[1], q[3], r0(v), { say = T("IGUI_RNR_Pc", r0(v)), bar = share(v / 100) }) end
                end
                local warm, wind = num(it, "getInsulation"), num(it, "getWindresistance")
                if warm then list[#list + 1] = tile("fire", "warm", "", { bar = share(warm), bc = COL.gold }) end
                if wind then list[#list + 1] = tile("feather", "wind", "", { bar = share(wind), bc = COL.extra }) end
            end
        else list[1] = tile("hide", "material", "", { say = N.name(it) }) end
        local kg = num(it, "getActualWeight")
        if kg then list[#list + 1] = tile("weight", "weight", r1(kg)) end
        zones[1] = zone("hide", "leather", list, { col = rgb(GRADE) })
        local line = not bag and call(it, "getModData") or nil
        if line and type(line.RNR_line) == "table" then list[#list + 1] = tile("shield", "lined", "", { badge = "yes", say = tostring(line.RNR_line.by), help = "lined_t" }) end
        if K.has(p, LINE) and K.Bench and N.WORK[LINE].test(p, it) then
            local id = num(it, "getID")
            buttons = { { label = C.abilityName(LINE), icon = "ic_needle", gold = true, tip = C.abilityTip(LINE), fn = function() if BX.reportBox then BX.reportBox:close() end K.Bench.open(LINE, id) end } }
        end
    end
    local note = bag and (call(it, "getModData") or {}).RNR_bag or nil
    if bag and (note or K.has(p, GRADE)) then
        local list = {
            tile("bag", "room", r0(num(it, "getCapacity")), { c = note and (tonumber(note.cap) or 0) > 0 and COL.good or nil }),
            tile("light", "reduction", T("IGUI_RNR_Pc", r0(num(it, "getWeightReduction"))), { help = "reduction_t", c = note and (tonumber(note.wr) or 0) > 0 and COL.good or nil }),
        }
        if note and note.tied then list[#list + 1] = tile("gift", "tied", "", { badge = "yes", say = tostring(note.by), help = "tied_t" }) end
        if note and note.perk then list[#list + 1] = tile("crown", "master", "", { say = tostring(note.by), help = "master_" .. (note.perk == "light" and "light" or "room"), badge = note.perk == "light" and "light" or "bag" }) end
        zones[#zones + 1] = zone("bag", "bag", list, {})
    end
    if #zones == 0 then return nil end
    return { title = N.name(it), zones = zones, buttons = buttons, w = 500, col = zones[1].col }
end

-- ------------------------------------------------------------------ a stone
local STONE = "stone_knapper.stone_identification"
function CD.stone(p, it, use)
    local J = K.StoneKnapper
    local list = {
        { tex = WIN.itemTex(tostring(call(it, "getFullType"))), ic = J.USE_IC[use], tip = N.name(it) },
        tile(J.USE_IC[use], "stoneUse", "", { say = T("IGUI_RNR_St_" .. use), badge = "yes" }),
        tile("weight", "weight", r1(num(it, "getActualWeight"))),
    }
    return { title = N.name(it), zones = { zone("rock", "stone", list, { col = rgb(STONE) }) }, w = 360, col = rgb(STONE) }
end

-- ------------------------------------------------------------------ water
local READ = "spearfisher.water_reading"
function CD.water(p, sq)
    local x, y = num(sq, "getX"), num(sq, "getY")
    local J = K.Spearfisher
    local U = Fishing and Fishing.Utils
    if not x or not U then return nil end
    local function get(f, ...) if not U[f] then return {} end local ok, q = pcall(U[f], ...) return ok and q or {} end
    local closed = Fishing.isNoFishZone and Fishing.isNoFishZone(x, y) == true
    local n = closed and 0 or J.amount(x, y)
    local time, temp, sky = get("getTimeParams"), get("getTemperatureParams", p), get("getWeatherParams")
    local shore = get("isNearShore", x, y) == true
    local river = Fishing.isRiver and Fishing.isRiver(x, y) == true
    local function odds(ic, key, coeff, say, help)
        coeff = tonumber(coeff) or 1
        return tile(ic, key, "x" .. string.format("%.2f", coeff):gsub("0$", ""), { c = coeff > 1 and COL.good or coeff < 1 and COL.bad or COL.text, say = say, help = help, bar = share(coeff / 1.5) })
    end
    local weather = sky.isFog and "fog" or sky.isWind and "wind" or sky.isRain and "rain" or "clear"
    local zones = {
        zone("river", "water", {
            tile(n == 0 and "ban" or "fish3", "fishN", n and tostring(n) or "?", { bar = share((n or 0) / 30), help = "fishN_t" }),
            tile(river and "river" or "water", "waterKind", "", { say = T(river and "IGUI_RNR_Ca_river" or "IGUI_RNR_Ca_lake") }),
            tile(shore and "fish" or "bigfish", "shore", "", { say = T(shore and "IGUI_RNR_Ca_near" or "IGUI_RNR_Ca_deep"), help = shore and "near_t" or "deep_t" }),
        }, { col = rgb(READ) }),
        zone("chart", "odds", {
            odds("clock", "hour", time.coeff, tostring(time.time or "?") .. ":00", "hour_t"),
            odds("fire", "temp", temp.coeff, r0(temp.temperature) .. " C", "temp_t"),
            odds("cold", "sky", sky.coeff, T("IGUI_RNR_Ca_" .. weather), "sky_t"),
        }, { col = rgb(READ), tip = T("IGUI_RNR_Z_odds_t") }),
    }
    local list = {}
    for _, q in ipairs(closed and {} or J.kinds(x, y)) do
        local t = tostring(q.itemType)
        if not t:find(".", 1, true) then t = "Base." .. t end
        list[#list + 1] = { tex = WIN.itemTex(t), ic = "fish", tip = BX.itemName(t) .. "|" .. T("IGUI_RNR_Ca_fishMax", r0(q.maxLength), r1(q.maxWeight)) .. (q.isPredator and "|" .. T("IGUI_RNR_Ca_predator") or ""), badge = q.isPredator and "warn" or nil }
    end
    if #list > 0 then zones[3] = zone("fish", "fishKinds", list, { col = rgb(READ), right = tostring(#list), tw = 54, th = 54 }) end
    return { title = C.abilityName(READ), zones = zones, w = 480, col = rgb(READ) }
end

-- ------------------------------------------------------------------ the right-click entries
local function try(what, context, world, make)
    local ok, d = pcall(make)
    if not ok then return K.logOnce("card:" .. what, "Cards", "the card %s FAILED: %s", what, tostring(d)) end
    if d then LK.option(context, T("IGUI_RNR_Co_" .. what), d.title, d, world) end
end
function CD.world(context, p, objects)
    local sq = objects and objects[1] and call(objects[1], "getSquare")
    if not sq then return end
    if K.Farm then K.Farm.world(context, p, objects) end
    if K.Things then K.Things.world(context, p, objects) end
    if K.has(p, READ) and K.Spearfisher.isWater(sq) then try("water", context, true, function() return CD.water(p, sq) end) end
    if K.has(p, EST) or K.has(p, CUTS) then
        local list = call(sq, "getDeadBodys")
        for i = 0, math.min(3, (num(list, "size") or 0)) - 1 do
            local b = list:get(i)
            if b and call(b, "isAnimal") == true and call(b, "isAnimalSkeleton") ~= true then
                try("dead", context, true, function() return CD.carcass(p, b) end)
                if K.Bench and K.has(p, CUTS) then K.Bench.option(context, CUTS, nil, true) end
                return
            end
        end
    end
end
function CD.item(context, p, item, t)
    if N.isFood(item) then try("food", context, false, function() return CD.food(p, item) end)
    elseif instanceof(item, "InventoryContainer") or K.Leather.isLeather(item) or t:find("Leather", 1, true) then try("leather", context, false, function() return CD.leather(p, item, t) end) end
    local use = K.has(p, STONE) and K.StoneKnapper.STONES[t:gsub("^Base%.", "")]
    if use then try("stone", context, false, function() return CD.stone(p, item, use) end) end
    CD.thing(context, item, t, K.Tracker.ITEM, "IGUI_RNR_Msg_mapUse", "IGUI_RNR_Msg_mapUse_t", "mapRead")
    if K.has(p, "trapmaker.alarm_system") then CD.thing(context, item, t, K.Trapper.ITEM, "IGUI_RNR_Msg_alarmUse", "IGUI_RNR_Msg_alarmUse_t", "alarmSet") end
    if K.Things then K.Things.item(context, p, item, t) end
    if K.Bench then K.Bench.items(context, p, item, t) end
end
-- one of our own things: one entry, the server does it
function CD.thing(context, item, t, want, key, tip, cmd)
    if t ~= want then return end
    local id = num(item, "getID")
    local opt = context:addOption(T(key), nil, function() C.send(cmd, { id = id }) end)
    local tt = ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.addToolTip and ISInventoryPaneContextMenu.addToolTip()
    if tt and opt then tt.description = T(tip); opt.toolTip = tt end
end
function CD.animals(playerNum, context, animals, test)
    if test or (tonumber(playerNum) or 0) ~= 0 or not C.st then return end
    local p = C.me()
    if not p or not (K.has(p, KNOW) or K.has(p, EST) or K.has(p, BREED) or K.has(p, MIX)) then return end
    if K.Farm and K.has(p, KNOW) and #(animals or {}) > 0 then K.Farm.option(context) end
    if K.Bench and K.has(p, MIX) and #(animals or {}) > 0 then K.Bench.option(context, MIX, nil, true) end
    for i, a in ipairs(animals or {}) do
        if i <= 4 and instanceof(a, "IsoAnimal") and not call(a, "isDead") then try("animal", context, true, function() return CD.animal(p, a) end) end
    end
end

-- ------------------------------------------------------------------ tracks and signs found while searching
local READS, FOOT, MAP = "hunter.sign_reading", "tracker.footprint_reading", "tracker.wildlife_map"
local WAYS = { N = true, NE = true, E = true, SE = true, S = true, SW = true, W = true, NW = true }
CD.SHOW_MS = 20000
function CD.sign(chr, track)
    if chr ~= C.me() or not track or not C.st then return end
    local read, foot, mem = K.has(chr, READS), K.has(chr, FOOT), K.has(chr, MAP)
    if not read and not foot and not mem then return end
    local thing
    if call(track, "isItem") == true then thing = call(track, "getItem")
    else
        local l = call(track, "getAllIsoTracks")
        if (num(l, "size") or 0) > 0 then thing = l:get(0) end
    end
    local info = track.getTrackType and track or call(thing, "getAnimalTracks") or track
    local sq = call(thing, "getSquare") or call(call(thing, "getWorldItem"), "getSquare") or call(chr, "getCurrentSquare")
    local x, y = num(sq, "getX"), num(sq, "getY")
    if not x then return end
    CD.seen = CD.seen or {}
    local key = x .. "," .. y
    local now = K.nowMs()
    if CD.seen[key] and now - CD.seen[key] < 600000 then return end
    CD.seen[key] = now
    local t = tostring(call(info, "getAnimalType") or "")
    local dir = call(info, "getDir")
    local way = dir ~= nil and tostring(dir) or ""
    if not WAYS[way] then way = "" end
    local kind = N.kind(t)
    if read or foot then
        local lv = num(chr, "getPerkLevel", K.perk("Tracking")) or 0
        CD.last = { ic = kind and "an_" .. kind or "paw", kind = kind, way = foot and way or "", age = read and tostring(call(info, "getFreshnessString", lv) or "") or "", at = now }
        if K.Hud then K.Hud.at = 0 end
    end
    if mem then C.send("sign", { x = x, y = y, k = kind or t, w = way }) end
    K.logOnce("sign", "Cards", "first sign read: %s, way %s (logged once)", t, way ~= "" and way or "none")
end
function CD.wrapTracks()
    if CD.tracked or type(ISAnimalTracksFinder) ~= "table" or type(ISAnimalTracksFinder.getAnimalTracks) ~= "function" then return end
    CD.tracked = true
    local orig = ISAnimalTracksFinder.getAnimalTracks
    ISAnimalTracksFinder.getAnimalTracks = function(chr, track, ...)
        local ok, err = pcall(CD.sign, chr, track)
        if not ok then K.logOnce("signs", "Cards", "a sign could not be read: %s", tostring(err)) end
        return orig(chr, track, ...)
    end
    LOG("tracks found while searching are read")
end

-- Sharp Tracker: the circle you search in is wider
function CD.wrapCircle()
    local M = ISSearchManager
    if CD.wider or type(M) ~= "table" or type(M.getOverlayRadius) ~= "function" then return end
    CD.wider = true
    local orig = M.getOverlayRadius
    M.getOverlayRadius = function(self, ...)
        local r = orig(self, ...)
        if tonumber(r) and self.character == C.me() and K.has(self.character, "tracker.sharp_tracker") then return r * K.Tracker.WIDER end
        return r
    end
    LOG("the search circle is watched")
end

-- ------------------------------------------------------------------ what the server changed on a thing you carry
C.H.bag = function(args)
    local it = N.byId(C.me(), args.id)
    local md = it and call(it, "getModData")
    if md and type(args.n) == "table" then md.RNR_bag = args.n; K.Leather.apply(it) end
end
C.H.foodmark = function(args)
    local it = N.byId(C.me(), args.id)
    local md = it and call(it, "getModData")
    if md then md.RNR_diet, md.RNR_by, md.RNR_dish, md.RNR_cal = args.diet, args.by, args.dish, args.cal end
    for k, f in pairs({ kcal = "setCalories", lip = "setLipids", carb = "setCarbohydrates" }) do
        if it and tonumber(args[k]) then call(it, f, tonumber(args[k])) end
    end
end
C.H.lined = function(args)
    local it = N.byId(C.me(), args.id)
    local md = it and call(it, "getModData")
    if md and type(args.n) == "table" then md.RNR_line = args.n; K.Leather.lined(it) end
end

if Events then
    local ours = HARMONIE_Ours or function(f) return f end
    if Events.OnClickedAnimalForContext then Events.OnClickedAnimalForContext.Add(ours(function(...) return CD.animals(...) end, "RNR")) end
    if Events.OnAnimalTracks then
        Events.OnAnimalTracks.Add(function(chr, track)
            local ok, err = pcall(CD.sign, chr, track)
            if not ok then K.logOnce("signs", "Cards", "a sign could not be read: %s", tostring(err)) end
        end)
    end
    if Events.OnGameStart then Events.OnGameStart.Add(function() CD.wrapTracks(); CD.wrapCircle() end) end
end
CD.wrapTracks()
CD.wrapCircle()

return CD
