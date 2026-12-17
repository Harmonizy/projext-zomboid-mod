--============================================================================
-- HARMONIE_TheWayToAttack -- gem sockets on crafted weapons (shared)
--
-- Round 18 (request 2026-09-29): "เพิ่มหน้าต่าง ui สำหรับดัดแปลงอาวุธ ... เฉพาะ
-- ที่มีเกรดที่ได้จากการคราฟของม็อดเราเท่านั้น ... ช่องให้สามารถใส่ มณี (อนุญาต
-- ให้ใส่เฉพาะมณีของม็อดเรา) F 0 ช่อง, E 1, D 2, C 3, B 4, A 5, S 5 + 1 ช่อง
-- พิเศษ โดยการใส่ในช่อง ใส่แล้วใส่เลยถอดไม่ได้ แต่ใส่แทนได้ แต่ช่องพิเศษถอด
-- ได้" and "อัญมณีทุกอันตอนนี้ให้ 0.1 ดาเมจต่ำสุดและดาเมจสูงสุด ... เพชรให้ 1".
--
-- A weapon's sockets live in its ModData: TWA_Gems = { ["1"] = fullType,
-- ..., sp = fullType, spState = "Raw" } (string keys -- ModData tables
-- with holes do not survive a save reliably). Only a weapon carrying this
-- mod's TWA_Grade (crafted and finished here) has sockets.
--   * a normal socket, once filled, can't be emptied -- a new gem can be
--     set over the old one, which is destroyed;
--   * the special socket (S only) can be emptied: the gem comes back.
-- The damage bonus goes on the weapon's RAW Min/MaxDamage on top of its base
-- (the debug editor's override if there is one, else the item script's own
-- value), and is put back whenever TWAWeaponDebug.reapply runs (equip, game
-- start, every swing) -- so it holds in combat and after a reload.
--
-- MULTIPLAYER: the client asks (sendClientCommand "gemSocket"), the server
-- checks everything again, takes/gives the gem items, changes the weapon and
-- sends the new socket table back to the owner ("gemSocketSync").
--============================================================================

require "HARMONIE_TWA_CraftState"
require "HARMONIE_TWA_Display"
require "HARMONIE_TWA_RecipeData"

TWAGemSocket = TWAGemSocket or {}
local G = TWAGemSocket
local MODULE = "HARMONIE_TWA"

G.SLOTS_BY_GRADE = { F = 0, E = 1, D = 2, C = 3, B = 4, A = 5, S = 5 }
G.SPECIAL_GRADE = "S"

-- Round 19 gave every gem the same damage by its STATE and the diamond a
-- flat +100 condition. 1.8.1 (owner 2026-12-04: "each gem gives different
-- stats, rising a little at each step like damage"; the Damascus edge and the
-- weld repair of the Ragnarok weapons became gem abilities): every gem has its
-- own entry in G.GEMS, given as its PURE value; each state is a share of it
-- (G.STEP: Raw 0, then +20 percent of the Pure value per step). Since the
-- owner's second word every stat gem is "flat"; the share modes stay for
-- future use. Modes:
--   "maxdmg" -- a share of the weapon's own (base) MAX damage
--   "pct"    -- a share of the weapon's own (base) value of that field
--   "flat"   -- the same amount on every weapon
--   "special"-- not a weapon field: Edge (share of each sharpness loss given
--               back, client HARMONIE_TWA_GemEdge.lua), Weld (the weld repair's
--               strength, client HARMONIE_TWA_GemWeld.lua)
-- The base of a field is never the value WITH gems (G.baseOf), so gems do not
-- stack on themselves, and the tier still ignores them (tierDamage /
-- tierSpeed).
G.STEP = { Raw = 0, Refined = 0.2, Cut = 0.4, Fine = 0.6, Radiant = 0.8, Pure = 1.0 }
G.GEMS = {
    -- 1.8.1 (owner: "every gem a + value, not a percent"): flat amounts at
    -- Pure; Jade / Topaz stay shares (owner: "keep as they are").
    TWA_Ruby        = { { "MinDamage", 0.5, "flat" }, { "MaxDamage", 0.5, "flat" } },
    TWA_Spinel      = { { "MinDamage", 0.75, "flat" } },
    TWA_Zircon      = { { "MaxDamage", 0.75, "flat" } },
    TWA_Sapphire    = { { "CriticalChance", 10, "flat" } },
    TWA_Garnet      = { { "CritDmgMultiplier", 1.0, "flat" } },
    TWA_Emerald     = { { "MaxRange", 0.15, "flat" } },
    TWA_Aquamarine  = { { "PushBackMod", 0.3, "flat" } },
    TWA_Tourmaline  = { { "KnockdownMod", 1, "flat" } },
    TWA_Amethyst    = { { "ConditionLowerChance", 20, "flat" } },
    -- 1.8.4 (owner 2026-12-04): Opal, Alexandrite and Peridot became chances
    -- (HARMONIE_TWA_GemProcs.lua): Opal sets the hit zombie on fire (Pure
    -- 100%), Alexandrite deals the hit's damage a second time (Pure 5%),
    -- Peridot makes one swing hit 2 zombies (Pure 100%; the game's sandbox
    -- "Multi Hit Zombies" must be on). Their old stats go back to the base.
    TWA_Opal        = { { "Ignite", 1.00, "special" } },
    TWA_Peridot     = { { "MultiHit", 1.00, "special" } },
    TWA_Alexandrite = { { "DoubleHit", 0.05, "special" } },
    TWA_Tanzanite   = { { "BaseSpeed", 0.05, "flat" } },
    TWA_Jade        = { { "Edge", 0.50, "special" } },
    TWA_Topaz       = { { "Weld", 1.00, "special" } },
    -- 1.8.4 (owner 2026-12-04): +100 -> +50 at Pure; 1.8.9 (owner 2026-12-05:
    -- "the head too"): +50 head condition on weapons with a head (spears)
    TWA_Diamond     = { { "ConditionMax", 50, "flat" }, { "HeadConditionMax", 50, "flat" } },
}
-- The weapon fields a gem can change: getter / setter, the RecipeData.Stats
-- key (a fallback base), the label, how it is shown, whole numbers or not.
G.FIELDS = {
    { key = "MinDamage", get = "getMinDamage", set = "setMinDamage", stats = "minDamage", label = "IGUI_TWA_Stat_MinDamage", dmg = true },
    { key = "MaxDamage", get = "getMaxDamage", set = "setMaxDamage", stats = "maxDamage", label = "IGUI_TWA_Stat_MaxDamage", dmg = true },
    { key = "ConditionMax", get = "getConditionMax", set = "setConditionMax", stats = "conditionMax", label = "IGUI_TWA_Stat_Condition", fmt = "%.0f", int = true },
    { key = "CriticalChance", get = "getCriticalChance", set = "setCriticalChance", stats = "critChance", label = "IGUI_TWA_Stat_CritChance", fmt = "%.0f" },
    { key = "CritDmgMultiplier", get = "getCritDmgMultiplier", set = "setCritDmgMultiplier", label = "IGUI_TWA_Stat_CritDamage", fmt = "%.2f" },
    { key = "MaxRange", get = "getMaxRange", set = "setMaxRange", stats = "maxRange", label = "IGUI_TWA_Stat_Range", fmt = "%.2f" },
    { key = "PushBackMod", get = "getPushBackMod", set = "setPushBackMod", stats = "pushBackMod", label = "IGUI_TWA_Stat_PushPower", fmt = "%.2f" },
    { key = "KnockdownMod", get = "getKnockdownMod", set = "setKnockdownMod", stats = "knockdownMod", label = "IGUI_TWA_Stat_Knockdown", fmt = "%.2f" },
    { key = "ConditionLowerChance", get = "getConditionLowerChance", set = "setConditionLowerChance", stats = "conditionLowerChanceOneIn", label = "IGUI_TWA_Stat_Durability", fmt = "%.0f", int = true },
    { key = "EnduranceMod", get = "getEnduranceMod", set = "setEnduranceMod", label = "IGUI_TWA_Stat_Endurance", fmt = "%.2f" },
    { key = "Weight", get = "getActualWeight", set = "setActualWeight", stats = "weight", label = "IGUI_TWA_StatWeight", fmt = "%.2f" },
    { key = "TreeDamage", get = "getTreeDamage", set = "setTreeDamage", label = "IGUI_TWA_Stat_TreeDamage", fmt = "%.0f", int = true },
    { key = "DoorDamage", get = "getDoorDamage", set = "setDoorDamage", label = "IGUI_TWA_Stat_DoorDamage", fmt = "%.0f", int = true },
    { key = "BaseSpeed", get = "getBaseSpeed", set = "setBaseSpeed", stats = "baseSpeed", label = "IGUI_TWA_Stat_Speed", fmt = "%.2f" },
    -- 1.8.4: targets per swing -- no gem adds to it; listed so G.baseOf can
    -- read its base for Peridot's chance (HARMONIE_TWA_GemProcs.lua)
    { key = "MaxHitCount", get = "getMaxHitCount", set = "setMaxHitCount", label = "IGUI_TWA_Debug_MaxHitCount", fmt = "%.0f", int = true },
    -- 1.8.9: a spear's head (B42 InventoryItem head condition); `head` = only
    -- on a weapon that has one (G.hasHead), never given to any other weapon
    { key = "HeadConditionMax", get = "getHeadConditionMax", set = "setHeadConditionMax", label = "IGUI_TWA_Stat_HeadCondition", fmt = "%.0f", int = true, head = true },
}
G.FIELD_BY_KEY = {}
for _, f in ipairs(G.FIELDS) do G.FIELD_BY_KEY[f.key] = f end
-- TWAPartSystem patches these getters (+ its parts' bonus); a base read from
-- the item takes that bonus off again.
local PART_FIELD = { MinDamage = "minDamage", MaxDamage = "maxDamage", CriticalChance = "criticalChance",
    BaseSpeed = "baseSpeed", EnduranceMod = "enduranceMod", PushBackMod = "pushBackMod",
    KnockdownMod = "knockdownMod", ConditionMax = "conditionMax" }

-- 1.8.9: does this weapon have a head of its own (B42 hasHeadCondition, a
-- head max above 0)? Methods tested before use.
function G.hasHead(weapon)
    if not weapon or not weapon.hasHeadCondition or not weapon.getHeadConditionMax then return false end
    local ok, has = pcall(function() return weapon:hasHeadCondition() end)
    if not ok or not has then return false end
    local ok2, mx = pcall(function() return weapon:getHeadConditionMax() end)
    return ok2 and type(mx) == "number" and mx > 0
end

local function round(x)
    if x >= 0 then return math.floor(x + 0.5) end
    return -math.floor(-x + 0.5)
end

-- A field's value WITHOUT gems: the admin override, else the item script's,
-- else RecipeData.Stats, else the value taken from the item the first time a
-- gem needed it (md.TWA_GemBase, kept in the weapon's ModData). `capture`
-- lets this take that first value now (applyDamage only -- before any gem
-- bonus is put on that field).
function G.baseOf(weapon, key, capture)
    local f = G.FIELD_BY_KEY[key]
    if not f or not weapon then return nil end
    local md = weapon:getModData()
    local ov = md.TWA_StatOverride
    if ov and ov[key] ~= nil then return ov[key] end
    local script = weapon.getScriptItem and weapon:getScriptItem()
    local m = script and script[f.get]
    if m then
        local ok, v = pcall(m, script)
        if ok and type(v) == "number" then return v end
    end
    local st = f.stats and TWARecipeData.Stats and TWARecipeData.Stats[weapon:getFullType()]
    if st and st[f.stats] ~= nil then return st[f.stats] end
    local gb = md.TWA_GemBase
    if gb and gb[key] ~= nil then return gb[key] end
    if not capture or not weapon[f.get] then return nil end
    local ok, v = pcall(weapon[f.get], weapon)
    if not ok or type(v) ~= "number" then return nil end
    local pf = PART_FIELD[key]
    if pf and TWAPartSystem and TWAPartSystem.GetBonus then
        local ok2, b = pcall(TWAPartSystem.GetBonus, weapon, pf)
        if ok2 and type(b) == "number" then v = v - b end
    end
    md.TWA_GemBase = md.TWA_GemBase or {}
    md.TWA_GemBase[key] = v
    TWALog("Socket", "%s: base %s taken from the weapon = %s", TWALogType(weapon), key, tostring(v))
    return v
end

function G.gemDef(fullType)
    local short = fullType and fullType:match("%.([^%.]+)$") or ""
    return G.GEMS[short] or {}
end

-- What one gem gives on `weapon`: { Field = amount, Edge = share, Weld =
-- share }. Without a weapon only the flat / special parts can be worked out
-- (G.describeGem says the rest in words).
function G.ability(fullType, state, weapon, capture)
    local step = G.STEP[state or "Raw"] or 0
    local out = {}
    if step <= 0 then return out end
    for _, e in ipairs(G.gemDef(fullType)) do
        local key, v, mode = e[1], e[2] * step, e[3]
        local amount
        if mode == "flat" or mode == "special" then
            amount = v
        elseif weapon then
            local base = G.baseOf(weapon, mode == "maxdmg" and "MaxDamage" or key, capture)
            if base then amount = base * v end
        end
        local fh = G.FIELD_BY_KEY[key]
        if amount and fh and fh.head and weapon and not G.hasHead(weapon) then amount = nil end
        if amount then
            local f = G.FIELD_BY_KEY[key]
            if f and f.int then amount = round(amount) end
            if amount ~= 0 then out[key] = (out[key] or 0) + amount end
        end
    end
    return out
end

local function sign(v) return v >= 0 and "+" or "-" end

-- 1.8.4: the chance abilities (HARMONIE_TWA_GemProcs.lua), shown as
-- "<label> 20%" -- the percent is added here, never inside getText
G.CHANCES = { "MultiHit", "Ignite", "DoubleHit" }
G.CHANCE_KEY = { MultiHit = true, Ignite = true, DoubleHit = true }
function G.chanceText(key, v)
    local pct = v * 100
    local shown = (pct >= 10 or math.abs(pct - math.floor(pct + 0.5)) < 0.001) and string.format("%.0f", pct) or string.format("%.1f", pct)
    return getText("IGUI_TWA_Gem_" .. key) .. " " .. shown .. "%"
end
local function pctText(v) return sign(v) .. string.format("%.0f", math.abs(v) * 100) .. "%" end

-- What a set of amounts gives, in words ("Damage +0.5, Range +0.12").
function G.describe(ab)
    local parts = {}
    ab = ab or {}
    local both = ab.MinDamage and ab.MinDamage ~= 0 and ab.MinDamage == ab.MaxDamage
    -- damage shown multiplied (TWADisplay)
    if both then parts[1] = getText("IGUI_TWA_Socket_Damage") .. " +" .. TWADisplay.fmt(ab.MinDamage) end
    for _, f in ipairs(G.FIELDS) do
        local v = ab[f.key]
        local skip = both and (f.key == "MinDamage" or f.key == "MaxDamage")
        if v and v ~= 0 and not skip then
            local shown = f.dmg and TWADisplay.fmt(math.abs(v)) or string.format(f.fmt, math.abs(v))
            parts[#parts + 1] = getText(f.label) .. " " .. sign(v) .. shown
        end
    end
    if ab.Edge and ab.Edge > 0 then parts[#parts + 1] = getText("IGUI_TWA_Gem_Edge") .. " " .. pctText(-ab.Edge) end
    if ab.Weld and ab.Weld > 0 then parts[#parts + 1] = getText("IGUI_TWA_Gem_Weld") .. " " .. string.format("%.0f", ab.Weld * 100) .. "%" end
    for _, k in ipairs(G.CHANCES) do
        if ab[k] and ab[k] > 0 then parts[#parts + 1] = G.chanceText(k, ab[k]) end
    end
    if #parts == 0 then return getText("IGUI_TWA_Socket_NoAbility") end
    return table.concat(parts, ", ")
end

-- What a gem gives in ANY weapon, in words ("Max damage +15% of max damage").
function G.describeGem(fullType, state)
    local step = G.STEP[state or "Raw"] or 0
    if step <= 0 then return getText("IGUI_TWA_Socket_NoAbility") end
    local parts = {}
    for _, e in ipairs(G.gemDef(fullType)) do
        local key, v, mode = e[1], e[2] * step, e[3]
        local f = G.FIELD_BY_KEY[key]
        if mode == "maxdmg" then
            parts[#parts + 1] = getText(f.label) .. " " .. pctText(v) .. " " .. getText("IGUI_TWA_Gem_OfMaxDamage")
        elseif mode == "pct" then
            parts[#parts + 1] = getText(f.label) .. " " .. pctText(v)
        elseif mode == "flat" then
            if f.int then v = round(v) end
            if v ~= 0 then
                local shown = f.dmg and TWADisplay.fmt(math.abs(v)) or string.format(f.fmt, math.abs(v))
                parts[#parts + 1] = getText(f.label) .. " " .. sign(v) .. shown
            end
        elseif key == "Edge" then
            parts[#parts + 1] = getText("IGUI_TWA_Gem_Edge") .. " " .. pctText(-v)
        elseif key == "Weld" then
            -- 1.8.3: the percent is added here, never passed through getText (the
            -- game may Java-format a translation, and a bare "%" there throws)
            parts[#parts + 1] = getText("IGUI_TWA_Gem_WeldGem") .. " " .. string.format("%.0f", v * 100) .. "%"
        elseif G.CHANCE_KEY[key] then
            parts[#parts + 1] = G.chanceText(key, v)
        end
    end
    if #parts == 0 then return getText("IGUI_TWA_Socket_NoAbility") end
    return table.concat(parts, ", ")
end

-- The gems that fit: every cut gem of this mod (the rough TWA_Gemstone is a
-- stone, not a gem).
function G.gemTypes()
    local pool = TWARecipeData.GemRoll
    local out = {}
    for _, g in ipairs(pool.gems) do out[#out + 1] = g end
    out[#out + 1] = pool.diamond
    return out
end

function G.isGem(fullType)
    return fullType ~= nil and TWACraftState.isRolledGem(fullType)
end

-- A socket holds "fullType|State" (round 19; a plain fullType from round 18
-- reads as Raw, or the special socket's old separate spState).
function G.pack(fullType, state) return fullType .. "|" .. (state or "Raw") end
function G.unpack(v, oldState)
    if not v then return nil end
    local t, st = v:match("^([^|]+)|(.+)$")
    if t then return t, st end
    return v, oldState or "Raw"
end

function G.grade(weapon)
    return weapon and weapon:getModData().TWA_Grade
end

-- Only a finished weapon of this mod's crafting (it carries a grade).
function G.canUse(weapon)
    if not weapon or not weapon.getModData then return false end
    if TWAPartSystem and TWAPartSystem.IsMeleeWeapon and not TWAPartSystem.IsMeleeWeapon(weapon) then return false end
    local md = weapon:getModData()
    return md.TWA_Grade ~= nil and G.SLOTS_BY_GRADE[md.TWA_Grade] ~= nil and not md.TWA_Incomplete
end

function G.slotCount(weapon)
    return G.SLOTS_BY_GRADE[G.grade(weapon) or ""] or 0
end

function G.hasSpecial(weapon)
    return G.grade(weapon) == G.SPECIAL_GRADE
end

function G.sockets(weapon)
    return (weapon and weapon:getModData().TWA_Gems) or {}
end

-- The gem in socket `key` ("1".."5" or "sp"): fullType, state (or nil).
function G.gemIn(weapon, key)
    local s = G.sockets(weapon)
    key = tostring(key)
    return G.unpack(s[key], key == "sp" and s.spState or nil)
end

function G.filledCount(weapon)
    local s, n = G.sockets(weapon), 0
    for i = 1, G.slotCount(weapon) do if s[tostring(i)] then n = n + 1 end end
    if G.hasSpecial(weapon) and s.sp then n = n + 1 end
    return n
end

function G.totalSlots(weapon)
    return G.slotCount(weapon) + (G.hasSpecial(weapon) and 1 or 0)
end

function G.validKey(weapon, key)
    key = tostring(key)
    if key == "sp" then return G.hasSpecial(weapon) end
    local i = tonumber(key)
    return i ~= nil and i >= 1 and i <= G.slotCount(weapon) and math.floor(i) == i
end

-- Every socketed gem: list of { key, type, state }.
function G.list(weapon)
    local out = {}
    for i = 1, G.slotCount(weapon) do
        local t, st = G.gemIn(weapon, i)
        if t then out[#out + 1] = { key = tostring(i), type = t, state = st } end
    end
    if G.hasSpecial(weapon) then
        local t, st = G.gemIn(weapon, "sp")
        if t then out[#out + 1] = { key = "sp", type = t, state = st } end
    end
    return out
end

-- 2026-11-22 (owner: "อัญมณีห้ามใส่อันเดียวกันซ้ำ"): one weapon holds
-- each gem TYPE once, whatever its state. Returns the OTHER socket key that
-- already holds `gemType` (the socket being filled itself does not count, so
-- a better gem of the same type may still replace it there), else nil.
function G.dupeKey(weapon, key, gemType)
    key = tostring(key)
    for _, g in ipairs(G.list(weapon)) do
        if g.key ~= key and g.type == gemType then return g.key end
    end
    return nil
end

-- Sum of the socketed gems' abilities: { Field = amount }. `swap` (optional)
-- = { key, type, state } pretends that gem sits in that socket (the preview).
function G.totalBonus(weapon, swap, capture)
    local sum = {}
    local list = G.list(weapon)
    if swap then
        local kept = {}
        for _, g in ipairs(list) do if g.key ~= swap.key then kept[#kept + 1] = g end end
        kept[#kept + 1] = swap
        list = kept
    end
    for _, g in ipairs(list) do
        for f, v in pairs(G.ability(g.type, g.state, weapon, capture)) do sum[f] = (sum[f] or 0) + v end
    end
    return sum
end

-- Put the base damage + the gems' bonus on the weapon. No socket table at all:
-- the weapon is left alone (never touched by this system).
-- 1.0.10 (owner 2026-11-18: "durability back as it was, the step tiers
-- too"): 1.0.9 gave crafted weapons x2 max condition (md.TWA_Durability).
-- That is taken back once per weapon: the max goes back to the script's (+
-- gems) and the current condition is divided by the same factor, so a weapon
-- keeps the same share of its durability. The Toughness tiers never changed.
function G.undoDurability(item, md)
    local mul = tonumber(md.TWA_Durability) or 1
    md.TWA_Durability = nil
    if mul <= 1 or not (item.getCondition and item.setCondition) then return end
    local script = item.getScriptItem and item:getScriptItem()
    local base = (md.TWA_StatOverride or {}).ConditionMax
    if base == nil and script and script.getConditionMax then base = script:getConditionMax() end
    local max = base and (base + (md.TWA_Gems and (G.totalBonus(item).ConditionMax or 0) or 0)) or nil
    if max and item.setConditionMax then item:setConditionMax(max) end
    local before = item:getCondition()
    local c = math.ceil(before / mul)
    if max then c = math.min(c, max) end
    item:setCondition(c)
    TWALog("Socket", "%s: x%d durability taken back (condition %s -> %s, max %s)", TWALogType(item), mul, tostring(before), tostring(c), tostring(max))
end

-- 1.2.2 (owner 2026-11-20: "the gems' damage must not change the tier"):
-- the damage a weapon's TIER is judged on -- the live damage minus what its
-- gems add (TierTooltip and the socket page use it; the DPS shown with gems
-- stays the real one).
function G.tierDamage(item)
    local minD, maxD = item:getMinDamage(), item:getMaxDamage()
    local md = item.hasModData and item:hasModData() and item:getModData() or nil
    if md and md.TWA_Gems and not md.TWA_Incomplete then
        -- 1.8.1: the base itself when known (Spinel's bonus may be cut at the
        -- max, so live minus bonus could read too low)
        local bMin, bMax = G.baseOf(item, "MinDamage"), G.baseOf(item, "MaxDamage")
        if bMin and bMax then return bMin, bMax end
        local b = G.totalBonus(item)
        minD = minD - (b.MinDamage or 0)
        maxD = maxD - (b.MaxDamage or 0)
    end
    return minD, maxD
end

-- 1.8.1: the attack speed the tier is judged on (Tanzanite's bonus taken off).
function G.tierSpeed(item, speed)
    local md = item.hasModData and item:hasModData() and item:getModData() or nil
    if md and md.TWA_Gems and not md.TWA_Incomplete then
        speed = speed - (G.totalBonus(item).BaseSpeed or 0)
    end
    return speed
end

-- 1.2.3 (damage x5/8 rebalance): a weapon of OURS made before keeps the old
-- damage on the item if the game saved it -> back to the script's (or the
-- admin override's) value. Only our item types; only when it differs; one
-- log line per type.
local synced = {}
local OUR_PREFIX = "HARMONIE_TheWayToAttack."
function G.syncScriptDamage(item, md)
    local ok, ft = pcall(function() return item:getFullType() end)
    if not ok or type(ft) ~= "string" or ft:sub(1, #OUR_PREFIX) ~= OUR_PREFIX then return end
    if not (item.setMinDamage and item.setMaxDamage) then return end
    local ov = md.TWA_StatOverride or {}
    local script = item.getScriptItem and item:getScriptItem()
    if not script then return end
    local changed = false
    for _, f in ipairs(G.FIELDS) do
        if f.dmg then
            local base = ov[f.key]
            if base == nil and script[f.get] then base = script[f.get](script) end
            local now = item[f.get] and item[f.get](item)
            if base ~= nil and now ~= nil and math.abs(now - base) > 0.0001 then
                item[f.set](item, base)
                changed = true
            end
        end
    end
    if changed and not synced[ft] then
        synced[ft] = true
        TWALog("Socket", "%s carried old damage -- set to the current %s-%s", ft, tostring(item:getMinDamage()), tostring(item:getMaxDamage()))
    end
end

function G.applyDamage(item)
    if not item then return end
    local md = item:getModData()
    if md.TWA_Durability then G.undoDurability(item, md) end
    if md.TWA_Incomplete then return end
    if not md.TWA_Gems then G.syncScriptDamage(item, md) return end
    if not (item.setMinDamage and item.setMaxDamage) then return end
    -- 1.8.1: a field is set only when a gem touches it or touched it
    -- (md.TWA_GemTouched), so weapons keep every value no gem ever changed;
    -- a field whose gem was replaced goes back to its base.
    -- 1.8.9: what the item had before (a game just loaded = the script's max)
    local hasHead = G.hasHead(item)
    local preMax = item.getConditionMax and item:getConditionMax() or nil
    local preCond = item.getCondition and item:getCondition() or nil
    local preHMax = hasHead and item:getHeadConditionMax() or nil
    local preHCond = hasHead and item.getHeadCondition and item:getHeadCondition() or nil
    local bonus = G.totalBonus(item, nil, true)
    local touched = md.TWA_GemTouched or {}
    for _, f in ipairs(G.FIELDS) do
        local legacy = f.key == "MinDamage" or f.key == "MaxDamage" or f.key == "ConditionMax"
        if (bonus[f.key] or touched[f.key] or legacy) and item[f.set] and not (f.head and not G.hasHead(item)) then
            local base = G.baseOf(item, f.key, true)
            if base ~= nil then
                local v = base + (bonus[f.key] or 0)
                if f.int then v = round(v) end
                if f.key == "Weight" then v = math.max(0.1, v) elseif f.key == "EnduranceMod" then v = math.max(0, v) end
                item[f.set](item, v)
                if bonus[f.key] and not legacy then touched[f.key] = true end
            end
        end
    end
    for _ in pairs(touched) do md.TWA_GemTouched = touched break end -- (Kahlua has no next())
    -- Spinel can lift the min damage over the max: never more than the max
    if item.getMinDamage and item.getMaxDamage and item:getMinDamage() > item:getMaxDamage() then
        item:setMinDamage(item:getMaxDamage())
    end
    -- never more condition than the (possibly lowered) maximum
    if item.getCondition and item.getConditionMax and item.setCondition and item:getCondition() > item:getConditionMax() then
        item:setCondition(item:getConditionMax())
    end
    -- 1.8.9: the same for the head (a Diamond taken out lowers its max)
    if hasHead and item.getHeadCondition and item.setHeadCondition and item:getHeadCondition() > item:getHeadConditionMax() then
        item:setHeadCondition(item:getHeadConditionMax())
    end
    G.restoreCondition(item, md, preMax, preCond, preHMax, preHCond)
    G.snapshot(item)
    -- 1.8.7: the server's copy of a Peridot weapon allows its extra target
    -- (the anti-cheat's attack-rate check, HARMONIE_TWA_GemProcs.lua)
    if TWAGemProcs and TWAGemProcs.serverMaxHit then pcall(TWAGemProcs.serverMaxHit, item) end
end

-- 1.8.9 (owner 2026-12-08: "ออกเกมเข้าใหม่ ความคงทนของไดมอนหายไป"): the game
-- does not save an item's ConditionMax / HeadConditionMax (HandWeapon.save
-- writes damage, range... but no max), so a loaded weapon is back at the
-- script's max and its condition at most that (a condition equal to the max
-- is not even written: it loads as the script's max). md.TWA_GemCond keeps
-- the condition and head condition as last seen (every applyDamage, every
-- hit on the server); when applyDamage lifts a max that the condition sat
-- exactly on, the condition goes back to the kept one (never above the max).
function G.snapshot(item)
    if not item or not item.getModData then return end
    local md = item:getModData()
    if not md.TWA_Gems or md.TWA_Incomplete then return end
    local snap = md.TWA_GemCond or {}
    if item.getCondition then snap.c = item:getCondition() end
    if G.hasHead(item) and item.getHeadCondition then snap.h = item:getHeadCondition() else snap.h = nil end
    md.TWA_GemCond = snap
end

function G.restoreCondition(item, md, preMax, preCond, preHMax, preHCond)
    local snap = md.TWA_GemCond
    if type(snap) ~= "table" then return end
    local c, h = tonumber(snap.c), tonumber(snap.h)
    if c and preMax and preCond and preCond == preMax and item.setCondition then
        local mx = item:getConditionMax()
        if mx > preMax and c > preCond then
            local v = math.min(mx, c)
            item:setCondition(v)
            TWALog("Socket", "%s: condition %s -> %s (max %s -> %s, kept from before the game was saved)", TWALogType(item), tostring(preCond), tostring(v), tostring(preMax), tostring(mx))
        end
    end
    if h and preHMax and preHCond and preHCond == preHMax and item.setHeadCondition and G.hasHead(item) then
        local mx = item:getHeadConditionMax()
        if mx > preHMax and h > preHCond then
            local v = math.min(mx, h)
            item:setHeadCondition(v)
            TWALog("Socket", "%s: head condition %s -> %s (max %s -> %s, kept from before the game was saved)", TWALogType(item), tostring(preHCond), tostring(v), tostring(preHMax), tostring(mx))
        end
    end
end

-- A change of ConditionMax from a gem also moves the current condition by
-- the same amount (a diamond set in makes the weapon that much tougher now).
local function applyKeepingCondition(weapon)
    local before = weapon.getConditionMax and weapon:getConditionMax()
    local head = G.hasHead(weapon)
    local hBefore = head and weapon:getHeadConditionMax() or nil
    G.applyDamage(weapon)
    local after = weapon.getConditionMax and weapon:getConditionMax()
    if before and after and after > before and weapon.setCondition then
        weapon:setCondition(math.min(after, weapon:getCondition() + (after - before)))
    end
    -- 1.8.9: a Diamond set in makes the head that much tougher now too
    if head and weapon.getHeadCondition and weapon.setHeadCondition then
        local hAfter = weapon:getHeadConditionMax()
        if hBefore and hAfter and hAfter > hBefore then
            weapon:setHeadCondition(math.min(hAfter, weapon:getHeadCondition() + (hAfter - hBefore)))
            TWALog("Socket", "%s: head condition max %s -> %s (gem)", TWALogType(weapon), tostring(hBefore), tostring(hAfter))
        end
    end
    G.snapshot(weapon) -- 1.8.9: what a relog puts back
end
G.applyKeepingCondition = applyKeepingCondition -- 1.8.19: the admin debug menu uses it

-- Server-side (or single player) work -------------------------------------

-- Round 22 ("สามารถเห็นไอเท็มบนพื้นแล้วกล่องรอบตัวได้"): the weapon and the
-- gems may be in the player's bags, a container nearby or on the floor
-- (TWASources, sandbox NearbyRadius).
local function findWeapon(player, id)
    local w = TWAWeaponDebug and TWAWeaponDebug.findById and TWAWeaponDebug.findById(player, id)
    if w then return w end
    return TWASources and TWASources.get(player):findById(id) or nil
end
G.findWeapon = findWeapon

-- A gem item of the player's (inventory, bags included) by id.
local function findGem(player, id)
    local it = id and TWASources.get(player):findById(id)
    if not it or not G.isGem(it:getFullType()) or TWACraftState.isBookmarked(it) then return nil end
    return it
end

-- Set gem `gemId` into socket `key`; returns true when done.
function G.doInsert(player, weapon, key, gemId)
    key = tostring(key)
    if not G.canUse(weapon) or not G.validKey(weapon, key) then
        TWALog("Socket", "insert REFUSED: weapon %s cannot take a gem in socket %s", TWALogType(weapon), key)
        return false
    end
    local gem = findGem(player, gemId)
    if not gem then TWALog("Socket", "insert REFUSED: gem id %s not found on %s", tostring(gemId), TWALogName(player)); return false end
    local gemType = gem:getFullType()
    local dk = G.dupeKey(weapon, key, gemType)
    if dk then
        TWALog("Socket", "insert REFUSED: %s already holds %s in socket %s (one of each gem type)", TWALogType(weapon), tostring(gemType), tostring(dk))
        return false
    end
    local md = weapon:getModData()
    md.TWA_Gems = md.TWA_Gems or {}
    local oldType, oldState = G.gemIn(weapon, key)
    local gemState = TWACraftState.gemState(gem) or "Raw"
    TWASources.remove(gem, player:getInventory())
    md.TWA_Gems[key] = G.pack(gemType, gemState)
    if key == "sp" then
        md.TWA_Gems.spState = nil
        -- the special socket's old gem comes back; a normal socket's is lost
        if oldType then G.giveGem(player, oldType, oldState) end
    end
    applyKeepingCondition(weapon)
    TWALog("Socket", "%s put %s (%s) into socket %s of %s%s", TWALogName(player), tostring(gemType), tostring(gemState), key,
        TWALogType(weapon), oldType and (" (replaced " .. tostring(oldType) .. ")") or "")
    return true
end

-- Empty the special socket; the gem goes back into the inventory.
function G.doRemove(player, weapon)
    if not G.canUse(weapon) or not G.hasSpecial(weapon) then TWALog("Socket", "remove REFUSED: no special socket on %s", TWALogType(weapon)); return false end
    local md = weapon:getModData()
    local old, st = G.gemIn(weapon, "sp")
    if not old then TWALog("Socket", "remove REFUSED: special socket already empty"); return false end
    TWALog("Socket", "%s took %s (%s) out of %s", TWALogName(player), tostring(old), tostring(st), TWALogType(weapon))
    md.TWA_Gems.sp, md.TWA_Gems.spState = nil, nil
    G.giveGem(player, old, st)
    applyKeepingCondition(weapon)
    return true
end

function G.giveGem(player, fullType, state)
    local inv = player:getInventory()
    local it = inv:AddItem(fullType)
    if not it then TWALog("Socket", "could NOT give gem %s back (unknown item?)", tostring(fullType)) end
    if it then
        if state then it:getModData().TWA_GemState = state end
        if isServer() and sendAddItemToContainer then sendAddItemToContainer(inv, it) end
    end
    return it
end

-- Client entry points --------------------------------------------------------

function G.requestInsert(player, weapon, key, gemItem)
    if not weapon or not gemItem then return end
    if isClient() then
        TWALog("Socket", "asking the server: insert %s into socket %s", TWALogType(gemItem), tostring(key))
        sendClientCommand(player, MODULE, "gemSocket", { op = "insert", id = weapon:getID(), key = tostring(key), gem = gemItem:getID() })
    else
        G.doInsert(player, weapon, key, gemItem:getID())
    end
end

function G.requestRemove(player, weapon)
    if not weapon then return end
    if isClient() then
        TWALog("Socket", "asking the server: remove the special gem")
        sendClientCommand(player, MODULE, "gemSocket", { op = "remove", id = weapon:getID() })
    else
        G.doRemove(player, weapon)
    end
end

-- Copy of a socket table for the network (plain strings only).
local function copy(t)
    local o = {}
    for k, v in pairs(t or {}) do o[k] = v end
    return o
end

if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= MODULE or command ~= "gemSocket" or not player or not args then return end
        local weapon = findWeapon(player, args.id)
        if not weapon then TWALog("Socket", "%s: weapon id %s not found -- %s ignored", TWALogName(player), tostring(args.id), tostring(args.op)); return end
        local ok
        if args.op == "insert" then ok = G.doInsert(player, weapon, args.key, args.gem)
        elseif args.op == "remove" then ok = G.doRemove(player, weapon) end
        if not ok then TWALog("Socket", "%s: %s on weapon id %s did nothing", TWALogName(player), tostring(args.op), tostring(args.id)) end
        if ok and sendServerCommand then
            local wmd = weapon:getModData()
            sendServerCommand(player, MODULE, "gemSocketSync", { id = args.id, gems = copy(wmd.TWA_Gems), base = copy(wmd.TWA_GemBase), touched = copy(wmd.TWA_GemTouched) })
        end
    end)
end

if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= MODULE or command ~= "gemSocketSync" or not args then return end
        local player = getPlayer and getPlayer()
        local weapon = findWeapon(player, args.id)
        if not weapon then TWALog("Socket", "socket sync for weapon id %s: not in this inventory", tostring(args.id)); return end
        TWALog("Socket", "socket sync from the server for weapon id %s", tostring(args.id))
        local wmd = weapon:getModData()
        wmd.TWA_Gems = copy(args.gems)
        if args.base then wmd.TWA_GemBase = copy(args.base) end
        if args.touched then wmd.TWA_GemTouched = copy(args.touched) end
        G.applyDamage(weapon)
        if G.onSync then G.onSync(weapon) end
    end)
end

-- 1.8.9: after a game is loaded every carried socketed weapon gets its gems'
-- maxima back -- on the server's copy too (it never got them back before: a
-- relog lost the Diamond on the server). The player's game sends the ids at
-- game start and again ~10 s later (the inventory may still be arriving);
-- the server re-applies its own copies and sends their condition back.
G.RELOAD_DELAY = 600 -- ticks
local function socketedIds(player)
    local ids = {}
    local inv = player and player:getInventory()
    local function walk(c, depth)
        local items = c and c:getItems()
        if not items then return end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it and instanceof(it, "HandWeapon") and (not it.hasModData or it:hasModData()) and it:getModData().TWA_Gems then
                ids[#ids + 1] = it:getID()
            end
            if it and depth < 3 and instanceof(it, "InventoryContainer") then walk(it:getInventory(), depth + 1) end
        end
    end
    pcall(walk, inv, 0)
    return ids
end
G.socketedIds = socketedIds

function G.reapplyCarried(player, why)
    local ids = socketedIds(player)
    if #ids == 0 then return 0 end
    for _, id in ipairs(ids) do
        local w = findWeapon(player, id)
        if w then G.applyDamage(w) end
    end
    if isClient and isClient() and sendClientCommand then
        pcall(sendClientCommand, player, MODULE, "gemReapply", { ids = ids })
    end
    TWALog("Socket", "%s: gems put back on %d carried weapon(s) (%s)", TWALogName(player), #ids, tostring(why))
    return #ids
end

G.reapplyAsked = {}
if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= MODULE or command ~= "gemReapply" or not player or type(args) ~= "table" or type(args.ids) ~= "table" then return end
        local key = TWALogName(player)
        local now = getTimestampMs and getTimestampMs() or 0
        if G.reapplyAsked[key] and now - G.reapplyAsked[key] < 2000 then return end
        G.reapplyAsked[key] = now
        local n = 0
        for i, id in ipairs(args.ids) do
            if i > 200 then break end
            local w = findWeapon(player, tonumber(id))
            if w and w:getModData().TWA_Gems then
                G.applyDamage(w)
                if sendItemStats then pcall(sendItemStats, w) end
                n = n + 1
            end
        end
        TWALog("Socket", "%s: server copies of %d socketed weapon(s) re-applied after login", key, n)
    end)
end

if Events and Events.OnGameStart and getPlayer then
    local wait = nil
    local function tick()
        if not wait then return end
        wait = wait - 1
        if wait > 0 then return end
        wait = nil
        Events.OnTick.Remove(tick)
        local p = getPlayer()
        if p then G.reapplyCarried(p, "10 s after game start") end
    end
    Events.OnGameStart.Add(function()
        local p = getPlayer()
        if p then G.reapplyCarried(p, "game start") end
        if Events.OnTick then wait = G.RELOAD_DELAY; Events.OnTick.Add(tick) end
    end)
end

