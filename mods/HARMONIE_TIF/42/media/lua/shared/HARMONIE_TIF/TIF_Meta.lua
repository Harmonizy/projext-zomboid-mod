--[[
    HARMONIE - TETRIS IS FUN: what TIF knows about one item.

    TIF.meta(item) -> a plain record read once per scan (never kept across
    scans, never written back):
      id, ft (FullType), name, lname (lower case), cat (display category),
      mod (short source: Vanilla / TWA / HTS / GTP / CFC / LWS / a module),
      tier (1 Junk .. 8 Prototype, TWA's own scale, nil when unknown),
      w, h (Tetris cells, rotation-free), weight, cond (percent or nil),
      fresh (food: true / false, nil = not food), fav, equipped, drain
      (percent of a drainable, nil otherwise), unique (true when the item
      carries data of its own: never grouped with another copy), key (what
      makes two copies "the same" for grouping and Move Matching)

    Adapters (TIF.ADAPTERS) add knowledge of other mods only when they are
    loaded: TWA gives the tier, the HARMONIE item data marks an item unique.
]]--

require "HARMONIE_TIF/TIF_Core"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.TIER_NAMES = { "Junk", "Common", "Uncommon", "Rare", "Epic", "Elite", "Legendary", "Prototype" }
TIF.TIER_COLOR = {
    { 0.85, 0.85, 0.85 }, { 0.3, 0.7, 1.0 }, { 0.25, 0.85, 0.3 }, { 1.0, 0.45, 0.75 },
    { 0.65, 0.3, 0.95 }, { 1.0, 0.55, 0.15 }, { 1.0, 0.85, 0.15 }, { 0.85, 0.2, 0.15 },
}
TIF.TIER_BY_NAME = {}
for i, n in ipairs(TIF.TIER_NAMES) do TIF.TIER_BY_NAME[n:lower()] = i end

-- module / mod id -> the short name players type after "mod:"
TIF.MODULE_MOD = {
    Base = "Vanilla", base = "Vanilla",
    HARMONIE_TheWayToAttack = "TWA",
    ExtensiveHealth = "HTS", HARMONIEHomeMedic = "HTS", TOC = "HTS",
    HARMONIEGardenToPlate = "GTP", FruitFarming = "GTP",
    HARMONIE_CFC = "CFC",
    HARMONIE_LWS = "LWS", HARMONIE_LWSG = "LWS",
}
TIF.MODID_MOD = {
    HARMONIE_TheWayToAttack = "TWA", HARMONIE_HomeMedic = "HTS", HARMONIE_GardenToPlate = "GTP",
    HARMONIE_SVU3Sandbox = "CFC", HARMONIE_LifeWithStyle = "LWS", HARMONIE_ModernFirearmsSystemFix = "MIL",
}
TIF.HARMONIE_MODS = { TWA = true, HTS = true, GTP = true, CFC = true, LWS = true, MIL = true }

-- modData keys of other mods that make an item one of a kind (a crafted
-- weapon's grade and gems, a bag's upgrades, a dish's score / note...)
TIF.UNIQUE_KEYS = {
    "TWA_Quality", "TWA_Gems", "TWA_BagTier", "TWA_BagUps", "TWA_Incomplete", "TWA_CraftToken",
    "HARMONIE_Dish", "HARMONIE_Prep", "HARMONIE_Fit",
}

TIF.ADAPTERS = TIF.ADAPTERS or {}

-- TWA: its own tier scale (weapons from their damage without gems, the rest
-- from TWARecipeData.Stats / the gem state)
TIF.ADAPTERS.TWA = {
    on = function() return TWATier ~= nil or TWARecipeData ~= nil end,
    tier = function(item, ft)
        if instanceof(item, "HandWeapon") and TWATier and TWATier.fromDps and not call(item, "isRanged") then
            local minD = tonumber(call(item, "getMinDamage")) or 0
            local maxD = tonumber(call(item, "getMaxDamage")) or 0
            if TWAGemSocket and TWAGemSocket.tierDamage then
                local ok, a, b = pcall(TWAGemSocket.tierDamage, item)
                if ok and a then minD, maxD = a, b or a end
            end
            local speed = tonumber(call(item, "getBaseSpeed")) or 1
            if TWAGemSocket and TWAGemSocket.tierSpeed then
                local ok, s = pcall(TWAGemSocket.tierSpeed, item, speed)
                if ok and tonumber(s) then speed = s end
            end
            local ok, t = pcall(TWATier.fromDps, ((minD + maxD) / 2) * speed)
            if ok then return t end
        end
        if TWACraftState and TWACraftState.gemState then
            local ok, st = pcall(TWACraftState.gemState, item)
            if ok and st and TWACraftState.GEM_STATE_TIER then return TWACraftState.GEM_STATE_TIER[st] or 2 end
        end
        local stats = TWARecipeData and TWARecipeData.Stats and TWARecipeData.Stats[ft]
        return stats and tonumber(stats.tier) or nil
    end,
}

local function modOf(item, ft)
    local id = call(item, "getModID")
    if id and TIF.MODID_MOD[tostring(id)] then return TIF.MODID_MOD[tostring(id)] end
    local module = tostring(ft):match("^([^%.]+)%.") or "?"
    local short = TIF.MODULE_MOD[module]
    if short == "Vanilla" and tostring(ft):find("%.TWA_") then short = "TWA" end
    if short then return short end
    if id and tostring(id) ~= "" and tostring(id) ~= "pz-vanilla" then return tostring(id) end
    return module
end

-- Tetris cells of an item (rotation-free); 1 x 1 without Tetris
local tetrisData
local function tetrisItemData()
    if tetrisData == nil then
        local ok, d = pcall(require, "InventoryTetris/Data/TetrisItemData")
        tetrisData = (ok and type(d) == "table") and d or false
    end
    return tetrisData or nil
end
TIF.tetrisItemData = tetrisItemData

function TIF.itemSize(item)
    local D = tetrisItemData()
    if D and D.getItemSize then
        local ok, w, h = pcall(D.getItemSize, item, false)
        if ok and tonumber(w) and tonumber(h) then return w, h end
    end
    return 1, 1
end
function TIF.maxStack(item)
    local D = tetrisItemData()
    if D and D.getMaxStackSize then
        local ok, n = pcall(D.getMaxStackSize, item)
        if ok and tonumber(n) and n >= 1 then return n end
    end
    return 1
end

-- does the item carry a mod's own per-item data?
function TIF.isUnique(item)
    if not call(item, "hasModData") then return false end
    local md = call(item, "getModData")
    if type(md) ~= "table" then return false end
    for _, k in ipairs(TIF.UNIQUE_KEYS) do
        if md[k] ~= nil then return true end
    end
    return false
end

local function condPercent(item)
    local mx = tonumber(call(item, "getConditionMax")) or 0
    if mx <= 0 then return nil end
    local c = tonumber(call(item, "getCondition")) or mx
    return math.floor(100 * c / mx + 0.5)
end

local function drainPercent(item)
    if not instanceof(item, "DrainableComboItem") then return nil end
    local v = tonumber(call(item, "getCurrentUsesFloat"))
    if v then return math.floor(100 * v + 0.5) end
    local uses = tonumber(call(item, "getCurrentUses"))
    local mx = tonumber(call(item, "getMaxUses"))
    if uses and mx and mx > 0 then return math.floor(100 * uses / mx + 0.5) end
    return nil
end

local function freshOf(item)
    if not instanceof(item, "Food") then return nil end
    if call(item, "isRotten") then return false end
    local age = tonumber(call(item, "getAge")) or 0
    local fresh = tonumber(call(item, "getOffAge")) or 0
    if fresh > 0 and fresh < 1000000000 then return age < fresh end
    return true
end

-- worn / in a hand / on the hotbar
function TIF.isEquipped(player, item)
    if call(item, "isEquipped") or call(item, "isWorn") then return true end
    if player and call(player, "isEquipped", item) then return true end
    if (tonumber(call(item, "getAttachedSlot")) or -1) > -1 then return true end
    return false
end

-- the record (cheap enough for a scan: one pass of getters, no Tetris grid)
function TIF.meta(item, player)
    local ft = call(item, "getFullType")
    if not ft then return nil end
    local name = call(item, "getDisplayName") or call(item, "getName") or ft
    local w, h = TIF.itemSize(item)
    local m = {
        item = item, id = call(item, "getID"), ft = ft, name = tostring(name),
        cat = tostring(call(item, "getDisplayCategory") or call(item, "getCategory") or ""),
        mod = modOf(item, ft), w = w, h = h,
        weight = tonumber(call(item, "getUnequippedWeight") or call(item, "getActualWeight")) or 0,
        cond = condPercent(item), fresh = freshOf(item), drain = drainPercent(item),
        fav = call(item, "isFavorite") == true,
        equipped = TIF.isEquipped(player, item),
        bag = instanceof(item, "InventoryContainer"),
        key = (call(item, "isKey") or instanceof(item, "Key")) and true or false,
    }
    m.lname = TIF.lower(m.name)
    m.unique = TIF.isUnique(item)
    for _, a in pairs(TIF.ADAPTERS) do
        if a.tier and m.tier == nil and a.on() then
            local ok, t = pcall(a.tier, item, ft)
            if ok and tonumber(t) then m.tier = t end
        end
    end
    -- copies group by type, except items with data of their own (by id)
    m.groupKey = m.unique and (ft .. "#" .. tostring(m.id)) or ft
    return m
end

-- why an automatic move must leave this item alone (nil = free to move);
-- settings: the player's protection ticks
function TIF.protectedWhy(player, m)
    if not m then return "gone" end
    if m.equipped then return "equipped" end
    if TIF.get("protectFavorite") and m.fav then return "favorite" end
    if TIF.locked and TIF.locked(m) then return "locked" end
    if m.bag then
        local inv = call(m.item, "getInventory")
        local items = inv and call(inv, "getItems")
        if items and (tonumber(call(items, "size")) or 0) > 0 then return "bagFull" end
    end
    if TIF.get("protectLegendary") and m.tier and m.tier >= 7 then return "legendary" end
    if TIF.get("protectFreshFood") and m.fresh == true then return "fresh" end
    if TIF.get("protectKeys") and m.key then return "key" end
    return nil
end

return TIF
