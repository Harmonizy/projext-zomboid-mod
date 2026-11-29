--[[
    HARMONIE - From Garden to Plate: our recipes (GTP 1.11.0, owner
    2026-11-29).

    A recipe sits on top of a vanilla evolved recipe (stew, soup, salad ...):
    it names SLOTS, and each slot takes one of several ingredients -- but an
    ingredient only counts when it was prepared with the minigame the recipe
    names for it (owner: "a recipe takes many kinds of ingredient, but that
    ingredient must go through its own method"). A dish that fills every slot
    of a recipe of its kind "follows the recipe":
      * its score gets + the recipe bonus (sandbox CookRecipeBonus, 1): the
        only way above 2, so the only way to the HIGH level (score 3);
      * it gives the recipe's EXTRA buff (one of the five kinds) for the
        recipe's own minutes x the dish level (low 1 / mid 2 / high 3).
    Other ingredients may go in as well; they do not break the recipe.
    A dish made without a recipe gives only the main buff (no hunger / thirst).

    Ingredient entries (kept on the dish, HARMONIE_Dish.ing):
      { k = food kind (Prep R.kindOf), n = short type in lower case,
        p = the minigame it was prepared with (nil = not prepared) }
    A slot option: { sel = selector id, proc = minigame id, or false = needs
    no preparation (minced meat has no minigame) }.
    Q.match(fam, ing) -> recipe, filled slots (each entry fills one slot).
]]--

HARMONIE_GTP = HARMONIE_GTP or {}
HARMONIE_GTP.Recipes = HARMONIE_GTP.Recipes or {}
local Q = HARMONIE_GTP.Recipes

local function log(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("Recipes", fmt, ...) end end

-- ------------------------------------------------------------ selectors
-- kind = Prep R.kindOf; words = any of these in the item's short type name
Q.SEL = {
    root      = { kind = "veg", words = { "potato", "carrot", "turnip", "radish", "daikon", "beet", "ginger", "parsnip" } },
    onion     = { kind = "veg", words = { "onion", "garlic", "leek", "shallot", "chive" } },
    fruitveg  = { kind = "veg", words = { "tomato", "pepper", "cucumber", "zucchini", "eggplant", "pumpkin", "squash" } },
    tomato    = { kind = "veg", words = { "tomato" } },
    leafy     = { kind = "veg", words = { "lettuce", "cabbage", "kale", "spinach", "greens", "dandelion", "nettle", "chard", "brussel", "broccoli", "cauliflower" } },
    mushroom  = { kind = "mushroom" },
    citrus    = { kind = "fruit", words = { "orange", "lemon", "lime", "grapefruit", "tangerine", "citrus" } },
    treefruit = { kind = "fruit", words = { "apple", "pear", "peach", "mango", "pineapple", "apricot", "plum" } },
    berry     = { kind = "fruit", words = { "berry", "berries", "grape", "cherry", "strewberrie", "strawberr" } },
    banana    = { kind = "fruit", words = { "banana" } },
    herb      = { kind = "herb", notWords = { "pepper", "chili", "jalap", "haban" } },
    hot       = { kind = "herb", words = { "pepper", "chili", "jalap", "haban" } },
    meat      = { kind = "meat", notWords = { "minced", "sausage", "bacon", "ham", "salami", "baloney", "pepperoni" } },
    minced    = { kind = "meat", words = { "minced" } },
    cured     = { kind = "meat", words = { "sausage", "bacon", "ham", "salami", "baloney", "pepperoni" } },
    poultry   = { kind = "poultry" },
    fish      = { kind = "fish" },
    egg       = { kind = "egg" },
    bean      = { kind = "bean" },
    cheese    = { kind = "cheese" },
    bread     = { kind = "bread" },
    pasta     = { kind = "grain", words = { "pasta", "noodle", "macaroni", "spaghetti" } },
    rice      = { kind = "grain", words = { "rice" } },
}

local function o(sel, proc) return { sel = sel, proc = proc } end
local function slot(id, ...) return { id = id, opts = { ... } } end

-- ------------------------------------------------------------ recipes
-- fams = our evolved-recipe families (HARMONIE_CookData K.FAMILIES); buff =
-- extra buff kind (HARMONIE_CookBuffs K.EXTRA, 8 kinds since GTP 1.11.1);
-- min = its real minutes at the low level (x2 mid, x3 high)
Q.LIST = {
    { id = "beef_stew", fams = { "stew" }, buff = "hearty", min = 12, slots = {
        slot("meat", o("meat", "trim")), slot("root", o("root", "peel")), slot("onion", o("onion", "chop")) } },
    { id = "fish_stew", fams = { "stew" }, buff = "warm", min = 12, slots = {
        slot("fish", o("fish", "trim")), slot("root", o("root", "chop")), slot("herb", o("herb", "chop")) } },
    { id = "chicken_soup", fams = { "soup" }, buff = "settled", min = 12, slots = {
        slot("poultry", o("poultry", "trim")), slot("root", o("root", "chop")), slot("onion", o("onion", "chop")) } },
    { id = "veg_soup", fams = { "soup" }, buff = "calm", min = 12, slots = {
        slot("root", o("root", "peel")), slot("fruitveg", o("fruitveg", "core")), slot("leafy", o("leafy", "wash")) } },
    { id = "mushroom_soup", fams = { "soup" }, buff = "warm", min = 12, slots = {
        slot("mushroom", o("mushroom", "slice")), slot("onion", o("onion", "chop")), slot("herb", o("herb", "chop")) } },
    { id = "meat_stirfry", fams = { "stirfry" }, buff = "energized", min = 12, slots = {
        slot("protein", o("meat", "slice"), o("poultry", "slice")), slot("fruitveg", o("fruitveg", "slice")), slot("onion", o("onion", "slice")) } },
    { id = "veg_stirfry", fams = { "stirfry" }, buff = "energized", min = 12, slots = {
        slot("leafy", o("leafy", "chop")), slot("mushroom", o("mushroom", "slice")), slot("hot", o("hot", "chop")) } },
    { id = "roast", fams = { "roast" }, buff = "hearty", min = 12, slots = {
        slot("protein", o("meat", "trim"), o("poultry", "trim")), slot("root", o("root", "peel")), slot("herb", o("herb", "chop")) } },
    { id = "garden_salad", fams = { "salad" }, buff = "fresh", min = 12, slots = {
        slot("leafy", o("leafy", "wash")), slot("fruitveg", o("fruitveg", "slice")), slot("onion", o("onion", "slice")) } },
    { id = "fruit_salad", fams = { "fruitsalad" }, buff = "fresh", min = 12, slots = {
        slot("treefruit", o("treefruit", "core")), slot("berry", o("berry", "wash")), slot("citrus", o("citrus", "peel")) } },
    { id = "club_sandwich", fams = { "sandwich" }, buff = "energized", min = 12, slots = {
        slot("bread", o("bread", "slice")), slot("protein", o("poultry", "slice"), o("cured", "slice")), slot("leafy", o("leafy", "wash")) } },
    { id = "burger", fams = { "burger" }, buff = "hearty", min = 15, slots = {
        slot("patty", o("minced", false), o("meat", "pound")), slot("leafy", o("leafy", "wash")), slot("tomato", o("tomato", "slice")),
        slot("cheese", o("cheese", "slice")) } },
    { id = "tomato_pasta", fams = { "pasta" }, buff = "comfort", min = 12, slots = {
        slot("tomato", o("tomato", "core")), slot("onion", o("onion", "chop")), slot("herb", o("herb", "chop")) } },
    { id = "fried_rice", fams = { "rice" }, buff = "energized", min = 12, slots = {
        slot("egg", o("egg", "crack")), slot("onion", o("onion", "chop")), slot("fruitveg", o("fruitveg", "slice")) } },
    { id = "cheese_omelette", fams = { "omelette" }, buff = "hearty", min = 12, slots = {
        slot("cheese", o("cheese", "grate")), slot("filling", o("mushroom", "slice"), o("fruitveg", "slice")), slot("herb", o("herb", "chop")) } },
    { id = "pizza", fams = { "pizza" }, buff = "comfort", min = 12, slots = {
        slot("cheese", o("cheese", "grate")), slot("tomato", o("tomato", "slice")), slot("cured", o("cured", "slice")) } },
    { id = "meat_pie", fams = { "pie" }, buff = "hearty", min = 12, slots = {
        slot("protein", o("meat", "trim"), o("poultry", "trim")), slot("root", o("root", "chop")), slot("onion", o("onion", "chop")) } },
    { id = "fruit_pie", fams = { "sweetpie" }, buff = "comfort", min = 8, slots = {
        slot("treefruit", o("treefruit", "core")), slot("berry", o("berry", "wash")) } },
    { id = "fruit_cake", fams = { "cake" }, buff = "comfort", min = 8, slots = {
        slot("treefruit", o("treefruit", "slice")), slot("berry", o("berry", "wash")) } },
    { id = "banana_pancakes", fams = { "pancakes" }, buff = "comfort", min = 8, slots = {
        slot("banana", o("banana", "mash")), slot("berry", o("berry", "wash")) } },
    { id = "fruit_oatmeal", fams = { "oatmeal" }, buff = "settled", min = 8, slots = {
        slot("fruit", o("treefruit", "slice"), o("banana", "slice")), slot("berry", o("berry", "wash")) } },
    { id = "herbal_tea", fams = { "drink" }, buff = "painless", min = 8, slots = {
        slot("herb", o("herb", "grind")), slot("citrus", o("citrus", "zest")) } },
    { id = "taco", fams = { "taco", "burrito" }, buff = "warm", min = 12, slots = {
        slot("meat", o("meat", "mince"), o("minced", false)), slot("bean", o("bean", "mash")), slot("hot", o("hot", "chop")) } },
}
Q.BY_ID = {}
Q.BY_FAM = {}
for _, r in ipairs(Q.LIST) do
    Q.BY_ID[r.id] = r
    for _, f in ipairs(r.fams) do
        Q.BY_FAM[f] = Q.BY_FAM[f] or {}
        table.insert(Q.BY_FAM[f], r)
    end
end

-- ------------------------------------------------------------ matching
local function hasWord(n, words)
    for _, w in ipairs(words) do if n:find(w, 1, true) then return true end end
    return false
end
function Q.selFits(selId, e)
    local s = Q.SEL[selId]
    if not s or type(e) ~= "table" or e.k ~= s.kind then return false end
    local n = tostring(e.n or "")
    if s.words and not hasWord(n, s.words) then return false end
    if s.notWords and hasWord(n, s.notWords) then return false end
    return true
end
-- does this ingredient entry fill this option (right food, right method)?
function Q.optFits(opt, e)
    if not Q.selFits(opt.sel, e) then return false end
    if opt.proc == false then return true end
    return e.p == opt.proc
end
function Q.slotFits(sl, e)
    for _, op in ipairs(sl.opts) do if Q.optFits(op, e) then return true end end
    return false
end

-- one entry per slot (backtracking: a few slots, a few dozen entries)
local function assign(slots, ing, i, used, out)
    if i > #slots then return true end
    for j, e in ipairs(ing) do
        if not used[j] and Q.slotFits(slots[i], e) then
            used[j] = true
            out[i] = j
            if assign(slots, ing, i + 1, used, out) then return true end
            used[j] = nil
            out[i] = nil
        end
    end
    return false
end
-- how many slots of a recipe this ingredient list fills (best assignment);
-- returns count, { [slot index] = entry index }
function Q.filled(r, ing)
    ing = type(ing) == "table" and ing or {}
    local best, bestMap = 0, {}
    -- try every subset size from all slots down (small lists: cheap)
    local slots = r.slots
    local out = {}
    if assign(slots, ing, 1, {}, out) then return #slots, out end
    -- partial: greedy, slot by slot
    local used, map, n = {}, {}, 0
    for i, sl in ipairs(slots) do
        for j, e in ipairs(ing) do
            if not used[j] and Q.slotFits(sl, e) then used[j] = true; map[i] = j; n = n + 1; break end
        end
    end
    if n > best then best, bestMap = n, map end
    return best, bestMap
end
-- the first recipe of this family the dish follows, or nil
function Q.match(fam, ing)
    local list = fam and Q.BY_FAM[fam]
    if not list or type(ing) ~= "table" or #ing == 0 then return nil end
    for _, r in ipairs(list) do
        local out = {}
        if assign(r.slots, ing, 1, {}, out) then return r, out end
    end
    return nil
end

-- the entry of a real item (needs Prep for the kind)
Q.MAX_ING = 40
function Q.entryOf(item)
    local R = HARMONIE_GTP.Prep
    if not R or not item then return nil end
    local k = R.kindOf and R.kindOf(item)
    if not k then return nil end
    local okT, t = pcall(function() return item:getFullType() end)
    t = okT and tostring(t) or "?"
    local p = R.prepOf and R.prepOf(item)
    return { k = k, n = (t:match("%.(.+)$") or t):lower(), p = p and p.p or nil }
end
-- add entries (a dish going into a dish brings its own list)
function Q.addEntries(list, item)
    local R = HARMONIE_GTP.Prep
    local d = R and R.dishOf and R.dishOf(item)
    if d and type(d.ing) == "table" then
        for _, e in ipairs(d.ing) do
            if #list >= Q.MAX_ING then return list end
            list[#list + 1] = { k = e.k, n = e.n, p = e.p }
        end
        return list
    end
    local e = Q.entryOf(item)
    if e and #list < Q.MAX_ING then list[#list + 1] = e end
    return list
end
function Q.copy(ing)
    local out = {}
    for _, e in ipairs(type(ing) == "table" and ing or {}) do out[#out + 1] = { k = e.k, n = e.n, p = e.p } end
    return out
end

-- the recipe bonus (sandbox CookRecipeBonus)
function Q.bonus()
    local t = SandboxVars and SandboxVars.HARMONIE_GardenToPlate
    local v = t and tonumber(t.CookRecipeBonus)
    if v == nil then return 1 end
    return v
end

do
    local n, s = 0, 0
    for _, r in ipairs(Q.LIST) do n = n + 1; s = s + #r.slots end
    log("loaded: %d recipes, %d slots", n, s)
end
