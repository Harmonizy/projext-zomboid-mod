--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: animals, food, bags and finds (shared)
--
-- What the nine nature and food professions (06 07 09 10 11 12 13 14 17)
-- have in common:
--   N.walk / find / take / give     things a character carries (bags too)
--   N.animals                       living animals around a place
--   N.forage / onFound              more signs, and extra things found
--   N.onMeat / onHide / onDead      butchering
--   N.onCooked / onCrafted / onEaten   food
--   N.buff                          a good meal that lasts a while
--   N.craft                         things an ability makes from a list
--   FX.mark                         signs on a player's own map
-- Everything is decided by the world side (single player, MP the server);
-- the game's own functions do the work, ours only add to their result.
-- One wrap per function of the game, put on once, logged.
--============================================================================

require "HARMONIE_RNR/RNR_Body"
pcall(require, "Foraging/forageSystem")
pcall(require, "TimedActions/ISEatFoodAction")
pcall(require, "TimedActions/ISAddItemInRecipe")
pcall(require, "Entity/TimedActions/ISHandcraftAction")
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Nature = K.Nature or {}
local N = K.Nature
local function LOG(fmt, ...) K.log("Nature", fmt, ...) end
local function mp() return isServer ~= nil and isServer() == true end

function N.set(list)
    local t = {}
    for _, x in ipairs(list) do t["Base." .. x] = true end
    return t
end
-- ------------------------------------------------------------------ tags
-- A set takes a thing by its type, or by one of the game's tags: a hammer of
-- another mod that says "I am a base:hammer" is a hammer here too.
-- N.tag(set, { "base:hammer" }, { types that never count }) -> the set
N.TAGS = N.TAGS or {}
function N.tag(types, tags, no) N.TAGS[types] = { tags = tags, no = no, seen = {} }; return types end
local tagObj = {}
local function tagOf(name)
    if tagObj[name] == nil then
        local ok, v = pcall(function() return ItemTag.get(ResourceLocation.of(name)) end)
        tagObj[name] = ok and v or false
        if not tagObj[name] then K.logOnce("tag:" .. name, "Nature", "the game does not know the tag %s: names only", name) end
    end
    return tagObj[name]
end
function N.hasTag(it, name)
    if not it or not it.hasTag or not ItemTag or not ItemTag.get or not ResourceLocation or not ResourceLocation.of then return false end
    local tag = tagOf(name)
    if not tag then return false end
    local ok, v = pcall(it.hasTag, it, tag)
    return ok and v == true
end
-- does this thing belong to the set? The tags are asked once per type of thing
function N.fits(types, it, t)
    t = t or tostring(call(it, "getFullType"))
    if types[t] then return true end
    local q = N.TAGS[types]
    if not q or q.no and q.no[t] then return false end
    if q.seen[t] == nil and it and ItemTag then
        local hit = false
        for _, name in ipairs(q.tags) do hit = hit or N.hasTag(it, name) end
        q.seen[t] = hit
        if hit then K.logOnce("fits:" .. t .. q.tags[1], "Nature", "%s counts as %s (by its tag)", t, q.tags[1]) end
    end
    return q.seen[t] == true
end
-- the game's own groups of things (tags_index.txt)
N.KNIFE = N.set({ "CrudeKnife", "FightingKnife", "FlintKnife", "Handiknife", "HuntingKnife", "HuntingKnifeForged", "KitchenKnife", "KitchenKnifeForged", "KnifeButterfly", "KnifeFillet", "KnifeParing", "KnifePocket", "KnifeSushi", "LargeKnife", "LargeKnife_Scrap", "LongCrudeKnife", "Machete", "Machete_Crude", "MacheteForged", "Multitool", "SharpedStone", "SmallKnife", "SteakKnife", "StoneKnifeLong", "StraightRazor", "SwitchKnife", "MeatCleaver", "MeatCleaver_Scrap", "MeatCleaverForged" })
N.tag(N.KNIFE, { "base:sharpknife" })
N.HAMMER = N.set({ "HammerStone", "BallPeenHammer", "Hammer", "ClubHammer", "SmithingHammer" })
N.tag(N.HAMMER, { "base:hammer", "base:hammerstone", "base:clubhammer" })
N.NEEDLE = N.set({ "Needle", "Needle_Bone", "Needle_Brass", "Needle_Forged" })
N.tag(N.NEEDLE, { "base:sewingneedle" })
N.THREAD = N.tag(N.set({ "Thread" }), { "base:thread" })
N.FISH = N.set({ "AligatorGar", "BlackCrappie", "BlueCatfish", "Bluegill", "ChannelCatfish", "FlatheadCatfish", "FreshwaterDrum", "GreenSunfish", "LargemouthBass", "Muskellunge", "Paddlefish", "RedearSunfish", "Salmon", "Sauger", "SmallmouthBass", "SpottedBass", "StripedBass", "Walleye", "WhiteBass", "WhiteCrappie", "YellowPerch" })
N.SEA = N.set({ "FishFillet", "BaitFish", "FishFried", "FishFingers", "SushiFish", "FishRoe", "Crayfish", "Shrimp", "ShrimpFried", "ShrimpFriedCraft", "ShrimpDumpling", "Mussels", "Squid", "SquidCalamari", "Lobster", "Oysters", "OystersFried", "TunaTinOpen", "RNR_DriedFish", "RNR_SmokedFish", "RNR_PickledFish" })
for t in pairs(N.FISH) do N.SEA[t] = true end

-- ------------------------------------------------------------------ carried things
function N.walk(p, fn)
    local function go(inv, depth)
        local list = call(inv, "getItems")
        for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
            local it = list:get(i)
            if it then
                if fn(it, tostring(call(it, "getFullType")), inv) == false then return false end
                if depth < 3 and instanceof(it, "InventoryContainer") and go(call(it, "getInventory"), depth + 1) == false then return false end
            end
        end
    end
    go(call(p, "getInventory"), 0)
end
function N.byId(p, id)
    local out
    id = tonumber(id)
    if not id then return nil end
    N.walk(p, function(it) if tonumber(call(it, "getID")) == id then out = it; return false end end)
    return out
end
local function busy(p, it) return it == call(p, "getPrimaryHandItem") or it == call(p, "getSecondaryHandItem") or call(it, "isEquipped") == true or call(it, "isFavorite") == true end
-- carried things of these types; ones in hand, worn or marked with a star are left alone
function N.find(p, types, any)
    local out = {}
    N.walk(p, function(it, t) if N.fits(types, it, t) and (any or not busy(p, it)) then out[#out + 1] = it end end)
    return out
end
function N.has(p, types) return #N.find(p, types, true) > 0 end
function N.remove(p, it)
    local box = call(it, "getContainer") or call(p, "getInventory")
    call(box, "Remove", it)
    if mp() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, box, it) end
end
function N.put(p, it)
    local inv = call(p, "getInventory")
    call(inv, "AddItem", it)
    if mp() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
    return it
end
-- a new thing into the main inventory; change(item) before the others see it
function N.give(p, t, change)
    local it = instanceItem and instanceItem(t)
    if not it then K.logOnce("item:" .. tostring(t), "Nature", "the game has no item %s", tostring(t)); return nil end
    if change then change(it) end
    return N.put(p, it)
end
-- the server changed a thing: its owner's game gets the new values
function N.sync(p, it)
    if not mp() then return end
    if syncItemFields then pcall(syncItemFields, p, it) end
    if sendItemStats then pcall(sendItemStats, it) end
end
function N.name(it) return tostring(call(it, "getDisplayName") or call(it, "getName") or call(it, "getFullType") or "?") end

-- ------------------------------------------------------------------ food values
local FOOD = { "Calories", "Lipids", "Carbohydrates", "Proteins" }
-- f = 1.15: the same piece feeds 15 percent more
function N.scale(it, f)
    for _, x in ipairs(FOOD) do
        local v = tonumber(call(it, "get" .. x))
        if v and it["set" .. x] then call(it, "set" .. x, v * f) end
    end
    local b, h = tonumber(call(it, "getBaseHunger")), tonumber(call(it, "getHungChange"))
    if b and it.setBaseHunger then call(it, "setBaseHunger", b * f) end
    if h and it.setHungChange then call(it, "setHungChange", h * f) end
end
function N.isFood(it) return it ~= nil and instanceof(it, "Food") end
-- the ingredients of a cooked dish -> number, number of kinds, { types }
function N.parts(it)
    local list = call(it, "getExtraItems")
    local n, kinds, seen, out = tonumber(call(list, "size")) or 0, 0, {}, {}
    for i = 0, n - 1 do
        local t = tostring(list:get(i))
        out[#out + 1] = t
        if not seen[t] then seen[t] = true; kinds = kinds + 1 end
    end
    return n, kinds, out
end
function N.isSea(it)
    if N.SEA[tostring(call(it, "getFullType"))] then return true end
    local _, _, list = N.parts(it)
    for _, t in ipairs(list) do if N.SEA[t] then return true end end
    return false
end

-- ------------------------------------------------------------------ animals
local KIND = {
    { "deer", { "doe", "buck", "fawn", "deer" } }, { "rabbit", { "rab" } }, { "cow", { "cow", "bull", "calf" } }, { "sheep", { "ewe", "ram", "lamb", "sheep" } },
    { "turkey", { "turkey", "gobbler" } }, { "raccoon", { "raccoon" } }, { "pig", { "sow", "boar", "piglet", "pig" } }, { "chicken", { "hen", "cockerel", "chick" } },
    { "mouse", { "mouse", "mice" } }, { "rat", { "rat" } }, { "squirrel", { "squirrel" } }, { "bird", { "bird" } },
}
local kinds = {}
-- the game's animal type (doe, cowcalf, turkeyhen ...) -> deer, cow, turkey ...
function N.kind(t)
    t = tostring(t or ""):lower()
    if kinds[t] == nil then
        kinds[t] = false
        -- raccoonsow and turkeyhen before sow and hen
        for _, first in ipairs({ "raccoon", "turkey" }) do if t:find(first, 1, true) then kinds[t] = first end end
        if not kinds[t] then
            for _, q in ipairs(KIND) do
                for _, w in ipairs(q[2]) do if not kinds[t] and t:sub(1, #w) == w then kinds[t] = q[1] end end
            end
        end
    end
    return kinds[t] or nil
end
function N.icon(t) local k = N.kind(t); return k and "ic_an_" .. k or "ic_paw" end
-- living animals around a place, nearest first: { a, d, x, y }; test(a) -> keep
function N.animals(x, y, range, test)
    local out = {}
    local list = call(getCell and getCell(), "getObjectListForLua")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local a = list:get(i)
        if a and instanceof(a, "IsoAnimal") and not call(a, "isDead") then
            local ax, ay = FX.pos(a)
            local d = math.sqrt((ax - x) ^ 2 + (ay - y) ^ 2)
            if d <= range and (not test or test(a, ax, ay, d)) then out[#out + 1] = { a = a, d = d, x = ax, y = ay } end
        end
    end
    table.sort(out, function(q, r) return q.d < r.d end)
    return out
end
function N.wild(a) return call(a, "isWild") == true end
local WAY = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }
-- one of the eight directions, as on the screen's compass of the game (x = east, y = south)
function N.way(dx, dy) return WAY[math.floor(math.atan2(dy, dx) / math.pi * 4 + 8.5) % 8 + 1] end
-- 0 .. 100 for things that have a condition
function N.animalId(a) return tonumber(call(a, "getAnimalID")) or tonumber(call(a, "getOnlineID")) or 0 end

-- ------------------------------------------------------------------ lists of what the professions add
N.HOOK = N.HOOK or { forage = {}, found = {}, meat = {}, hide = {}, dead = {}, part = {}, cooked = {}, crafted = {}, eaten = {}, recipe = {} }
N.HOOK.recipe = N.HOOK.recipe or {}
N.GUEST_RECIPES, N.LOOK_RECIPES = N.GUEST_RECIPES or {}, N.LOOK_RECIPES or {}
local function put(list, key, q)
    for i, x in ipairs(list) do if x.key == key then q.key = key; list[i] = q; return end end
    q.key = key
    list[#list + 1] = q
end
-- foraging: these categories show up more often
function N.forage(abId, cats, mult) put(N.HOOK.forage, abId, { ab = abId, cats = cats, mult = mult }) end
function N.on(what, abId, fn) put(N.HOOK[what], abId, { ab = abId, fn = fn }) end
-- run every fn of the abilities this character has
local function run(what, p, ...)
    if not K.authority() or not K.isPlayer(p) then return end
    for _, q in ipairs(N.HOOK[what]) do
        if K.has(p, q.ab) then
            local ok, err = pcall(q.fn, p, ...)
            if not ok then K.logOnce("nature:" .. q.ab .. what, "Nature", "%s FAILED (%s): %s", q.ab, what, tostring(err)) end
        end
    end
end
N.run = run
-- a share: every fn returns a number, 0.15 = 15 percent more
local function share(what, p, ...)
    local s = 0
    if K.authority() and K.isPlayer(p) then
        for _, q in ipairs(N.HOOK[what]) do
            if K.has(p, q.ab) then
                local ok, v = pcall(q.fn, p, ...)
                if ok then s = s + (tonumber(v) or 0); if tonumber(v) and v ~= 0 then K.tally(q.ab, "hit") end else K.logOnce("share:" .. q.ab, "Nature", "%s FAILED (%s): %s", q.ab, what, tostring(v)) end
            end
        end
    end
    return s
end
-- more meat off this carcass: a clean kill counts too, together never above the limit
local function meatShare(p, carcass)
    local md = call(carcass, "getModData")
    local had = md and tonumber(md.RNR_more) or 0
    return math.max(0, math.min(share("meat", p, carcass), (1 + K.cap("Yield")) / (1 + had) - 1))
end
-- what an ultimate may add to a carcass that already has "RNR_more"
function N.ultYield(md, add)
    if K.on("UltimateAboveCaps") then return add end
    local had = tonumber(md.RNR_more) or 0
    local n = math.max(0, math.min(add, (1 + K.cap("Yield")) / (1 + had) - 1))
    md.RNR_more = (1 + had) * (1 + n) - 1
    return n
end
-- things in the main inventory now: { [id] = true }
local function ids(p)
    local t = {}
    local list = call(call(p, "getInventory"), "getItems")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do t[tostring(call(list:get(i), "getID"))] = true end
    return t
end
local function newOnes(p, before)
    local out = {}
    local list = call(call(p, "getInventory"), "getItems")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local it = list:get(i)
        if not before[tostring(call(it, "getID"))] then out[#out + 1] = it end
    end
    return out
end

-- ------------------------------------------------------------------ who hit which animal how often (memory only)
N.hits, N.hitN = N.hits or {}, N.hitN or 0
function N.onHitAnimal(p, a)
    if not K.authority() or not K.isPlayer(p) or not a or not instanceof(a, "IsoAnimal") then return end
    local id = N.animalId(a)
    if id == 0 then return end
    N.hitN = N.hitN + 1
    if N.hitN > 400 then N.hits, N.hitN = {}, 0 end      -- never grows without end
    local h = N.hits[id]
    if not h or h.p ~= p then h = { p = p, n = 0 }; N.hits[id] = h end
    h.n = h.n + 1
end
-- the hide of a carcass: how = "cut" (on the ground) | "skin" (on the hook)
function N.hideOf(body, how)
    if not ButcheringUtil or not ButcheringUtil.getLeather then return nil end
    local full = call(body, how == "skin" and "getTypeAndBreed" or "getCarcassName")
    if not full then return nil end
    local ok, t = pcall(ButcheringUtil.getLeather, full)
    return ok and t or nil
end
-- dead animals near a character, nearest first
function N.carcasses(p, range)
    local out = {}
    local x, y, z = FX.pos(p)
    local cell = getCell and getCell()
    for i = math.floor(x) - range, math.floor(x) + range do
        for j = math.floor(y) - range, math.floor(y) + range do
            local list = call(call(cell, "getGridSquare", i, j, z), "getDeadBodys")
            for n = 0, (tonumber(call(list, "size")) or 0) - 1 do
                local b = list:get(n)
                if b and call(b, "isAnimal") == true then out[#out + 1] = { b = b, d = (i + 0.5 - x) ^ 2 + (j + 0.5 - y) ^ 2 } end
            end
        end
    end
    table.sort(out, function(q, r) return q.d < r.d end)
    return out
end

-- ------------------------------------------------------------------ the game's functions
N.done = N.done or {}
local function wrap(name, t, f, make)
    if N.done[name] or type(t) ~= "table" or type(t[f]) ~= "function" then return end
    N.done[name] = true
    t[f] = make(t[f])
end
function N.wrap(why)
    local had = #FX.keys(N.done)
    wrap("forage", forageSystem, "getCategoryBonus", function(orig)
        return function(character, cat, ...)
            local v = orig(character, cat, ...)
            if type(cat) == "table" and tonumber(v) then
                local f, ult = 1, 1
                for _, q in ipairs(N.HOOK.forage) do
                    if q.cats[cat.name] and K.has(character, q.ab) then
                        local m = type(q.mult) == "function" and q.mult(character) or q.mult
                        if K.isBig(K.ABILITY[q.ab]) then ult = ult * m else f = f * m end
                    end
                end
                v = v * (1 + K.capped("Yield", f - 1, f * (ult - 1)))
            end
            return v
        end
    end)
    wrap("found", forageSystem, "addOrDropItems", function(orig)
        return function(character, inventory, items, ...)
            if K.authority() and items and #N.HOOK.found > 0 then
                local list = {}
                for i = 0, (tonumber(call(items, "size")) or 0) - 1 do list[#list + 1] = tostring(call(items:get(i), "getFullType")) end
                run("found", character, list)
            end
            return orig(character, inventory, items, ...)
        end
    end)
    local BU = ButcheringUtil
    -- how much meat comes off one part
    wrap("meat", BU, "giveMeatModified", function(orig)
        return function(def, nb, player, ratio, carcass, ...)
            local s = meatShare(player, carcass)
            local before = ids(player)
            local r = orig(def, s ~= 0 and tonumber(nb) and nb * (1 + s) or nb, player, ratio, carcass, ...)
            local new = newOnes(player, before)
            if #new > 0 then run("part", player, new, carcass) end
            return r
        end
    end)
    -- small animals (rabbit, hen, rat) do not go through the function above: their one piece gets bigger instead.
    -- The first part cut off a carcass also gives what else this one has.
    wrap("part", BU, "addAnimalPart", function(orig)
        return function(part, player, carcass, ...)
            local cuts = AnimalPartsDefinitions and AnimalPartsDefinitions.meat
            local small = K.authority() and type(part) == "table" and cuts ~= nil and cuts[part.item] == nil
            local before = small and ids(player) or nil
            local r = orig(part, player, carcass, ...)
            if small then
                local new = newOnes(player, before)
                local more = 1 + meatShare(player, carcass)
                if more ~= 1 then for _, it in ipairs(new) do if N.isFood(it) then N.scale(it, more); N.sync(player, it) end end end
                if #new > 0 then run("part", player, new, carcass) end
            end
            if K.authority() then
                local md = call(carcass, "getModData")
                if md and not md.RNR_cut then
                    md.RNR_cut = true
                    run("hide", player, carcass, "cut")
                end
            end
            return r
        end
    end)
    wrap("skin", ISRemoveLeatherFromAnimal, "complete", function(orig)
        return function(self, ...)
            local r = orig(self, ...)
            if r ~= false then run("hide", self.character, self.body, "skin") end
            return r
        end
    end)
    if not N.done.body and type(setAnimalBodyData) == "function" then
        N.done.body = true
        local orig = setAnimalBodyData
        setAnimalBodyData = function(died, md, ...)
            local r = orig(died, md, ...)
            if K.authority() and md then
                local h = N.hits[N.animalId(died)]
                local p = call(died, "getAttackedBy")
                if not K.isPlayer(p) then p = h and h.p or nil end
                if p then run("dead", p, died, md, h and h.n or 0) end
                N.hits[N.animalId(died)] = nil
            end
            return r
        end
    end
    wrap("eat", ISEatFoodAction, "complete", function(orig)
        return function(self, ...)
            local p, it = self.character, self.item
            local md = K.authority() and it and call(it, "getModData") or nil
            local dish = md and (md.RNR_dish or md.RNR_diet or md.RNR_prem) and { dish = md.RNR_dish, diet = md.RNR_diet, prem = md.RNR_prem, by = md.RNR_by } or nil
            local part = math.max(0, math.min(1, tonumber(self.percentage) or 1))
            local r = orig(self, ...)
            if dish and K.isPlayer(p) then
                local ok, err = pcall(N.ate, p, dish, part)
                if not ok then K.logOnce("ate", "Nature", "a good meal FAILED: %s", tostring(err)) end
            end
            return r
        end
    end)
    wrap("cook", ISAddItemInRecipe, "complete", function(orig)
        return function(self, ...)
            local used, before = self.usedItem, nil
            if K.authority() and used and N.isFood(used) then
                before = { t = tostring(call(used, "getFullType")), hung = tonumber(call(used, "getHungChange")) or 0, w = tonumber(call(used, "getActualWeight")) or 0, age = tonumber(call(used, "getAge")) or 0, fresh = call(used, "isFresh") ~= false, spice = call(used, "isSpice") == true }
            end
            local r = orig(self, ...)
            if before then
                before.left = call(used, "getContainer") and (tonumber(call(used, "getHungChange")) or 0) or 0
                -- what one of our professions did to an ingredient stays with the dish
                local from, to = call(used, "getModData"), call(self.baseItem, "getModData")
                if from and to and from.RNR_prem and not to.RNR_prem then to.RNR_prem, to.RNR_by = true, to.RNR_by or from.RNR_by end
                run("cooked", self.character, self.baseItem, used, before)
            end
            return r
        end
    end)
    wrap("craft", ISHandcraftAction, "performRecipe", function(orig)
        return function(self, ...)
            local p = self.character
            local before = K.authority() and K.isPlayer(p) and ids(p) or nil
            local name, look = tostring(call(self.craftRecipe, "getName") or ""), {}
            -- "Base.FireBrick" and "FireBrick" are the same recipe
            name = name:gsub("^.*%.", "")
            for _, fn in ipairs(before and N.LOOK_RECIPES or {}) do pcall(fn, p, name, look) end
            local r = orig(self, ...)
            if before then
                local new = newOnes(p, before)
                if #new > 0 then run("crafted", p, name, new) end
                -- also recipes that make nothing new (repairs): what was used up, the action itself
                local used, list = {}, call(call(self.logic, "getRecipeData"), "getAllConsumedItems")
                for i = 0, (tonumber(call(list, "size")) or 0) - 1 do used[#used + 1] = list:get(i) end
                run("recipe", p, name, new, used, self, look)
                for _, fn in ipairs(N.GUEST_RECIPES) do
                    local ok, err = pcall(fn, p, name, new, used, self, look)
                    if not ok then K.logOnce("guestrecipe", "Nature", "after the recipe %s: %s", name, tostring(err)) end
                end
            end
            return r
        end
    end)
    local now = FX.keys(N.done)
    if #now > had then
        table.sort(now)
        LOG("the game's functions are watched (%s): %s", why, table.concat(now, " "))
    end
end

-- ------------------------------------------------------------------ a good meal
-- the kinds: save = endurance saved, regen = endurance comes back faster, hunger = hunger comes slower; for some real minutes
N.BUFF = { fed = { save = 0.15 }, balance = { regen = 0.25, hunger = 0.50 }, feast = { regen = 0.25 } }
function N.buff(p, kind, sec)
    local mem = FX.memOf(p)
    mem.buff = mem.buff or {}
    mem.buff[kind] = math.max(mem.buff[kind] or 0, K.nowMs() + sec * 1000)
    K.toClient(p, "buff", { kind = kind, ms = mem.buff[kind] - K.nowMs() })
    LOG("%s: a good meal, %s for %d s", K.nameOf(p), kind, sec)
end
function N.buffed(p, kind)
    local b = FX.memOf(p).buff
    return b ~= nil and (b[kind] or 0) > K.nowMs()
end
FX.guestSaver = function(p, mem)
    local b, s = mem.buff, 0
    if not b then return 0 end
    for kind, q in pairs(N.BUFF) do if q.save and (b[kind] or 0) > K.nowMs() then s = math.max(s, q.save) end end
    return s
end
-- once a second, before the endurance is looked at (RNR_Body)
FX.guestLook = function(p, mem)
    local b = mem.buff
    local regen, less = 0, 0
    for kind, q in pairs(b and N.BUFF or {}) do
        if (b[kind] or 0) > K.nowMs() then regen, less = math.max(regen, q.regen or 0), math.max(less, q.hunger or 0) end
    end
    local en, hu = FX.stat(p, "ENDURANCE"), regen + less > 0 and FX.stat(p, "HUNGER") or nil
    -- a big jump is an ability or a drink, not rest
    local up = regen > 0 and en and mem.en and en - mem.en or 0
    local c = {}
    if up > 0 and up < 0.05 then c.ENDURANCE = up * regen end
    local more = less > 0 and hu and mem.hu and hu - mem.hu or 0
    if more > 0 and more < 0.05 then c.HUNGER = -more * less end
    if c.ENDURANCE or c.HUNGER then FX.stats(p, c) end
    mem.hu = hu and (c.HUNGER and hu + c.HUNGER or hu) or nil
end
-- a dish with a mark of one of our cooks was eaten (part = 0 .. 1 of what was left)
N.DISH = {
    joy = { stats = { UNHAPPINESS = -20, BOREDOM = -10 } },
    feast = { stats = { STRESS = -0.20 }, buff = "feast", sec = 600 },
    prem = { stats = { UNHAPPINESS = -10, ENDURANCE = 0.15 }, buff = "fed", sec = 600 },
}
function N.ate(p, d, part)
    local list = {}
    for id in tostring(d.dish or ""):gmatch("%a+") do if N.DISH[id] then list[#list + 1] = id end end
    if d.prem then list[#list + 1] = "prem" end
    for _, id in ipairs(list) do
        local q, c = N.DISH[id], {}
        for stat, v in pairs(q.stats) do c[stat] = v * part end
        FX.stats(p, c)
        if q.buff and part >= 0.2 then N.buff(p, q.buff, q.sec * part) end
        FX.tell(p, "IGUI_RNR_Msg_dish_" .. id, d.by)
    end
    if d.diet and part >= 0.5 and N.BUFF[d.diet] then
        N.buff(p, d.diet, 900)
        FX.tell(p, "IGUI_RNR_Msg_diet_" .. d.diet, d.by)
    end
    LOG("%s ate food of a cook (%s%s): %.0f percent", K.nameOf(p), table.concat(list, " "), d.diet and " diet " .. d.diet or "", part * 100)
end
-- ------------------------------------------------------------------ making things from a list
-- N.craft(ability, { { id, out = type, n = 1, ic, needs = { { types, n, ic, key, uses } }, tool = { types, ic, key }, sec, xp = { skill, n }, made = fn(p, item) } })
N.CRAFT = N.CRAFT or {}
function N.craft(abId, list)
    N.CRAFT[abId] = list
    for _, q in ipairs(list) do q.sec, q.n = q.sec or 4, q.n or 1 end
end
local function usesOf(it) return tonumber(call(it, "getCurrentUses")) or 1 end
-- done by a press of a slot, not in the crafting window (RNR_Quick.lua)
function N.isQuick(abId) local a = K.ABILITY[abId]; return a ~= nil and K.isHotbar(a) end
-- have we got it? -> ok, { have }, tools there, { what is missing: ic, key, n = how many more }
-- q = { needs = { ... }, tool = one, tools = { several } }; the bags are walked once
function N.stock(p, q)
    local needs, tools, have, there = q.needs or {}, {}, {}, {}
    for _, x in ipairs(q.tools or {}) do tools[#tools + 1] = x end
    if q.tool then tools[#tools + 1] = q.tool end
    for i = 1, #needs do have[i] = 0 end
    if #needs + #tools > 0 then
        N.walk(p, function(it, t)
            for i, w in ipairs(needs) do if N.fits(w.types, it, t) and not busy(p, it) then have[i] = have[i] + (w.uses and usesOf(it) or 1) end end
            for i, x in ipairs(tools) do if not there[i] and N.fits(x.types, it, t) then there[i] = true end end
        end)
    end
    local out, tool = {}, true
    for i, w in ipairs(needs) do if have[i] < w.n then out[#out + 1] = { ic = w.ic, key = w.key, n = w.n > 1 and w.n - have[i] or nil } end end
    for i, x in ipairs(tools) do if not there[i] then tool = false; out[#out + 1] = { ic = x.ic, key = x.key } end end
    return #out == 0, have, tool, out
end
-- for FX.def(ability, { lack = N.lacks(q, { { ic, key, fn(p, pick) -> there? } }) }): what keeps a slot grey.
-- q = as above, or a function (p, pick) -> q
function N.lacks(q, things)
    return function(p, pick)
        local out = {}
        for _, x in ipairs(things or {}) do if not x[3](p, pick) then out[#out + 1] = { ic = x[1], key = "IGUI_RNR_Need_" .. x[2] } end end
        local w = q
        if type(q) == "function" then w = q(p, pick) end
        if w then
            local _, _, _, more = N.stock(p, w)
            for _, m in ipairs(more) do out[#out + 1] = m end
        end
        return out
    end
end
local function takeOne(p, w)
    local left = w.n
    local list = N.find(p, w.types)
    if w.uses then table.sort(list, function(a, b) return usesOf(a) < usesOf(b) end) end
    for _, it in ipairs(list) do
        if left <= 0 then return end
        if not w.uses or not (it.UseAndSync or it.Use) then N.remove(p, it); left = left - 1
        else
            for _ = 1, usesOf(it) do
                if left > 0 then
                    call(it, it.UseAndSync and "UseAndSync" or "Use")
                    left = left - 1
                end
            end
        end
    end
end
function N.pay(p, q) for _, w in ipairs(q.needs) do takeOne(p, w) end end
N.began = N.began or {}
S.H.craftBegin = function(p, e, args) N.began[S.key(p)] = { at = K.nowMs(), ab = tostring(args.ab), id = tostring(args.id) } end
S.H.craft = function(p, e, args)
    local b = N.began[S.key(p)]
    N.began[S.key(p)] = nil
    local list = N.CRAFT[tostring(args.ab)]
    local q
    for _, x in ipairs(list or {}) do if x.id == args.id then q = x end end
    local function no(key, a1)
        LOG("%s: nothing made (%s %s)", S.key(p), key, tostring(a1 or ""))
        K.toClient(p, "crafted", { ok = false, ab = args.ab })
        return FX.tell(p, key, a1, nil, true)
    end
    if not q or N.isQuick(args.ab) or not K.has(p, args.ab) then return no("IGUI_RNR_Why_notOpen") end
    if not b or b.id ~= q.id or b.ab ~= args.ab or K.nowMs() - b.at < q.sec * 1000 - 400 or K.nowMs() - b.at > 120000 then return no("IGUI_RNR_Why_craftTime") end
    local ok, _, _, out = N.stock(p, q)
    if not ok then return no("IGUI_RNR_Why_lack", FX.lackWord(out)) end
    N.pay(p, q)
    local made, new = 0, {}
    for _ = 1, q.n do
        local it = N.give(p, q.out, q.made and function(it) q.made(p, it) end or nil)
        if it then made = made + 1; new[#new + 1] = it end
    end
    if made > 0 then N.run("crafted", p, "RNR:" .. q.id, new) end
    if q.xp then FX.xp(p, q.xp[1], q.xp[2]) end
    LOG("%s made %d x %s", S.key(p), made, q.out)
    if made > 0 then K.used(p, args.ab, q.id) end
    K.toClient(p, "crafted", { ok = made > 0, ab = args.ab, id = q.id, n = made })
end

-- ------------------------------------------------------------------ signs on a player's own map
-- FX.mark(ability, fn(p, e) -> list of { x, y, ic = picture, r = radius, ago = hours, way }): only while the ability is open
FX.MARKS = FX.MARKS or {}
function FX.mark(abId, fn) put(FX.MARKS, abId, { ab = abId, fn = fn }) end
local marksBefore = FX.marksOf
FX.marksOf = function(p, e)
    local out = marksBefore(p, e)
    local list = {}
    for _, q in ipairs(FX.MARKS) do
        if K.has(p, q.ab) then
            local ok, l = pcall(q.fn, p, e)
            if ok then for _, m in ipairs(l or {}) do m.ab = q.ab; list[#list + 1] = m end
            else K.logOnce("mark:" .. q.ab, "Nature", "%s has no marks: %s", q.ab, tostring(l)) end
        end
    end
    if #list > 0 then out.m = list end
    return out
end
-- one living thing followed for a while: its place goes to the player every second
-- e.g. the marked prey; o = FX.start record with o.a = the animal
function N.follow(p, abId, o)
    local a = o.a
    if not a or call(a, "isDead") or call(a, "isExistInTheWorld") == false then
        if not o.lost then o.lost = true; K.toClient(p, "prey", { ab = abId }) end
        return false
    end
    local x, y = FX.pos(a)
    K.toClient(p, "prey", { ab = abId, x = math.floor(x), y = math.floor(y), t = o.t, left = math.max(0, o.till - K.nowMs()) })
    return true
end

-- ------------------------------------------------------------------ work on one thing: reinforce, fit, special cut ...
-- N.work(ability, { sec, needs, tool, test = fn(p, item) -> ok, key, run = fn(p, e, item) -> ok, key, a1 })
N.WORK = N.WORK or {}
function N.work(abId, q) q.needs, q.sec = q.needs or {}, q.sec or 4; N.WORK[abId] = q end
S.H.work = function(p, e, args)
    local ab = tostring(args.ab)
    local q, b = N.WORK[ab], N.began[S.key(p)]
    N.began[S.key(p)] = nil
    local function done(ok, key, a1, a2)
        LOG("%s: %s %s (%s)", S.key(p), ab, ok and "done" or "not done", tostring(key))
        K.toClient(p, "crafted", { ok = ok == true, ab = ab })
        return FX.tell(p, key, a1, a2, not ok)
    end
    if not q or N.isQuick(ab) or not K.has(p, ab) then return done(false, "IGUI_RNR_Why_notOpen") end
    local gone = b and K.nowMs() - b.at or 0
    if not b or b.ab ~= ab or b.id ~= tostring(args.id) or gone < q.sec * 1000 - 400 or gone > 120000 then return done(false, "IGUI_RNR_Why_craftTime") end
    local it, pick
    if q.find then it, pick = q.find(p, args.id) else it = args.id and N.byId(p, args.id) or nil end
    local w = q.sub and q.sub[pick] or q           -- what this choice takes
    local enough, _, _, out = N.stock(p, w)
    if not enough then return done(false, "IGUI_RNR_Why_lack", FX.lackWord(out)) end
    if (q.item or q.find) and not it then return done(false, "IGUI_RNR_Why_craftNeeds") end
    if q.test then
        local ok, why = q.test(p, it, pick)
        if not ok then return done(false, why or "IGUI_RNR_Why_craftNeeds") end
    end
    local ok, key, a1, a2 = q.run(p, e, it, pick)
    if ok then N.pay(p, w); K.used(p, ab, pick and tostring(pick) or nil) end
    return done(ok, key, a1, a2)
end

-- the hits, and the wraps when the game's files are there
if Events then
    if Events.OnWeaponHitCharacter then Events.OnWeaponHitCharacter.Add(function(p, target) N.onHitAnimal(p, target) end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() N.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() N.wrap("server started") end) end
end

return N
