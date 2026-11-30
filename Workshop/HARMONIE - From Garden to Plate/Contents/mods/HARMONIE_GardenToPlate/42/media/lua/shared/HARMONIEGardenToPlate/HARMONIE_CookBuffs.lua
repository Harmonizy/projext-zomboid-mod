--[[
    HARMONIE - From Garden to Plate: dish buffs.

    GTP 1.11.0 (owner 2026-11-29, the cooking redesign). A vanilla dish
    carries a score (HARMONIE_Prep.lua: Excellent 2 / Good 1 / Poor 0 /
    Missed -1 per hunger point, averaged; + the recipe bonus when the dish
    follows one of our recipes, HARMONIE_CookRecipes.lua). Eating it:
      score < 0          a little unhappier (K.badDishUnhappy x share eaten)
      0 .. 0.99          nothing
      1 / 2 / 3 and up   dish level LOW / MID / HIGH (3 needs a recipe)
    Two buffs, each with its own clock (REAL minutes):
      MAIN   every dish of level low+: hunger and thirst do not go up
             (K.lockNeeds). Minutes = 2 x the cook's Cooking level (level 0:
             1) x the level's time (low 1 / mid 2 / high 3): Cooking 10 +
             high = 60 minutes. Sandbox CookMainMinutes / CookMainMinutesLevel0
             / CookTierTimeLow / Mid / High.
      EXTRA  only a dish that follows a recipe: the recipe's kind (13 kinds
             since 1.11.2, K.EXTRA) for the recipe's own minutes x the
             level's time. Effects counted per REAL minute (x sandbox
             CookExtraStrength), whatever the day length. Several kinds can
             run at once (one entry per kind). Kinds that work through How
             to Survive: HARMONIE_CookHTS.lua.
    Eating more: the same main level, or the same extra kind, adds time but
    never past one whole dish's worth; a different extra kind replaces the
    old one... (1.11.2: no -- each kind keeps its own clock); a different
    main level keeps whichever ends later.
    Where it runs: the eating (ISEatFoodAction:complete) and the effects
    (checked every game minute, applied per real minute passed) run where
    stats live -- this machine in SP, the server in MP. The record is kept
    in GLOBAL ModData by username (never the player's modData: the MP
    client's copy replaces it). The client only shows it.
    History: 1.1.0 one buff from the dish family, game hours; 1.10.2 real
    time + hunger / thirst held; 1.10.4 at most 1 real hour.
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookCore"
require "HARMONIEGardenToPlate/HARMONIE_CookRecipes"

HARMONIE_GTP = HARMONIE_GTP or {}
local K = HARMONIE_GTP.Cook
local Q = HARMONIE_GTP.Recipes

local log = function(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("CookBuff", fmt, ...) end end
local logOnce = function(key, fmt, ...) if HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("CookBuff:" .. key, "CookBuff", fmt, ...) end end

-- per REAL minute, in points out of 100 (GTP 1.11.1, owner 2026-11-29:
-- "the extra buffs are not interesting -- more, in value and in kinds; no
-- locked values; leave endurance and panic alone"). K.STAT_SCALE turns
-- points into the stat's own scale (B42: fatigue / stress / food sickness
-- 0-1; unhappiness / boredom / pain / discomfort / wetness / intoxication
-- 0-100). TEMPERATURE is degrees C: { "TEMPERATURE", step, target } moves a
-- body that is on the other side of `target` by `step` a minute (warm +,
-- cool -), never past it; with How to Survive's body temperature on, the
-- move goes through EHR's own warming step instead (HARMONIE_CookHTS.lua).
-- "HIT_*" entries work on a hit, not per minute (HARMONIE_VitaminANightBlind.lua NB.modFor,
-- applied where zombie health lives). "HTS_*" entries are
-- How to Survive effects (HARMONIE_CookHTS.lua); without HTS they do nothing.
-- GTP 1.11.2 (owner: "five more buffs; work together with our HTS, never
-- against it"): immune, blood, recovery, cool, sleep; several extra buffs
-- can run at once (one per kind).
-- GTP 1.11.3 (owner: "no deep sleep -- a buff for damage / crit / min max
-- instead"): sleep -> fury, MELEE hits on zombies only: damage +20%
-- (= min and max both up). No crit part (owner: "take the crit out").
-- Fixed values -- the dish level only multiplies the minutes.
-- GTP 1.12.1 (owner 2026-11-30: "+20 percent of the whole hit is too strong;
-- min OR max alone is fine, even 25"): fury = MAX damage +25 percent. The
-- weapon is never changed: each hit gets 0.25 x max / (min + max) more
-- (NightBlind furyBonus), the same on average as a max 25 percent higher --
-- about +12 to +15 percent of a hit for most weapons.
K.EXTRA = {
    hearty    = { { "PAIN", -3 }, { "FATIGUE", -1.5 }, { "STRESS", -2 } },
    energized = { { "FATIGUE", -4 }, { "BOREDOM", -3 } },
    comfort   = { { "UNHAPPINESS", -6 }, { "BOREDOM", -6 } },
    calm      = { { "STRESS", -6 }, { "UNHAPPINESS", -2 } },
    fresh     = { { "DISCOMFORT", -5 }, { "WETNESS", -5 }, { "UNHAPPINESS", -2 } },
    warm      = { { "TEMPERATURE", 0.1, 37.0 } },
    painless  = { { "PAIN", -8 } },
    settled   = { { "FOOD_SICKNESS", -4 }, { "INTOXICATION", -4 }, { "HTS_RELIEF", 0.4, "gut" } },
    immune    = { { "HTS_IMMUNE", 0.5 } },
    blood     = { { "HTS_BLOOD", 15 } },
    recovery  = { { "HTS_RELIEF", 0.3, "all" } },
    cool      = { { "TEMPERATURE", -0.1, 37.0 } },
    fury      = { { "HIT_MELEE_MAX", 0.25 } },   -- melee MAX damage +25 percent (GTP 1.12.1)
}
K.STAT_SCALE = { FATIGUE = 0.01, STRESS = 0.01, FOOD_SICKNESS = 0.01 }
K.STAT_MAX = { FATIGUE = 1, STRESS = 1, FOOD_SICKNESS = 1 }   -- else 100
K.BUFFS = K.EXTRA   -- old name
K.EXTRA_ORDER = { "hearty", "energized", "comfort", "calm", "fresh", "warm", "painless", "settled", "immune", "blood", "recovery", "cool", "fury" }
K.HTS_ONLY = { immune = true, blood = true, recovery = true }
K.BUFF_NET = "HARMONIE_GTP_CookBuff"
K.TIER_KEY = { "Low", "Mid", "High" }
K.MS_PER_MIN = 60000
K.MS_PER_HOUR = 3600000
K.BAD_DISH_UNHAPPY = 10

local function sv(key, def)
    local t = SandboxVars and SandboxVars.HARMONIE_GardenToPlate
    local v = t and tonumber(t[key])
    if v == nil then return def end
    return v
end
function K.buffsOn() return K.sv("CookBuffs", true) ~= false end
function K.badDishUnhappy() return sv("CookBadDishUnhappy", K.BAD_DISH_UNHAPPY) end
function K.extraStrength() return math.max(0, sv("CookExtraStrength", 1)) end

-- the level's name ("low" / "mid" / "high", translated)
function K.tierName(tier)
    local key = K.TIER_KEY[tonumber(tier) or 0]
    if not key then return tostring(tier) end
    if not getText then return key end
    return getText("IGUI_GTPP_Tier_" .. key)
end
-- low 1 / mid 2 / high 3 (sandbox)
function K.tierTime(tier)
    local key = K.TIER_KEY[tonumber(tier) or 0]
    if not key then return 0 end
    return math.max(0, sv("CookTierTime" .. key, tonumber(tier) or 1))
end
-- main buff minutes: 2 x Cooking level (level 0: 1) x the level's time
function K.mainMinutes(level, tier)
    level = math.max(0, math.floor(tonumber(level) or 0))
    local base = level == 0 and sv("CookMainMinutesLevel0", 1) or sv("CookMainMinutes", 2) * level
    return math.max(0, base) * K.tierTime(tier)
end
-- extra buff minutes: the recipe's own minutes x the level's time
function K.extraMinutes(rec, tier)
    local r = Q and Q.BY_ID[tostring(rec)]
    if not r then return 0 end
    return math.max(0, (tonumber(r.min) or 0) * sv("CookExtraMinutes", 1)) * K.tierTime(tier)
end

-- what an extra buff does, in words (IGUI_GTPC_BuffDesc_<kind>)
function K.buffDesc(kind)
    if not getText then return tostring(kind) end
    return getText("IGUI_GTPC_BuffDesc_" .. tostring(kind))
end
function K.buffEffectLine(kind)
    if not getText then return tostring(kind) end
    return getText("IGUI_GTPP_ExtraEffect", K.buffDesc(kind))
end
-- the "i" help: both buffs, the five kinds
function K.buffListText()
    if not getText then return "" end
    local out = { getText("IGUI_GTPP_BuffListTitle") }
    out[#out + 1] = getText("IGUI_GTPP_MainExplain")
    for _, kind in ipairs(K.EXTRA_ORDER) do
        out[#out + 1] = "- " .. getText("IGUI_GTPC_Buff_" .. kind) .. ": " .. K.buffDesc(kind)
    end
    out[#out + 1] = getText("IGUI_GTPP_ExtraExplain")
    return table.concat(out, "\n")
end

-- the level a dish really gives (a rotten dish gives nothing)
function K.dishTier(dish, item)
    local R = HARMONIE_GTP.Prep
    if not R then return 0, nil end
    if item and R.isRotten and R.isRotten(item) then return 0, "rotten" end
    return R.tierOf(tonumber(dish and dish.avg) or 0), nil
end

local function nowMs()
    local ok, t = pcall(getTimestampMs)
    return ok and tonumber(t) or 0
end
K.nowMs = nowMs
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end
local function authority() return not (isClient and isClient()) end

-- ------------------------------------------------------------ the record
-- t["u:" .. username] = { tier, level, untilMs, fullMs, hs,
--   xs = { [kind] = { rec, tier, untilMs, fullMs } } }   (GTP 1.11.2: one per kind)
K.BUFF_STORE = "HARMONIE_GTP_CookBuff"
local function store()
    if not ModData or not ModData.getOrCreate then return nil end
    local ok, t = pcall(ModData.getOrCreate, K.BUFF_STORE)
    return ok and t or nil
end
local function keyOf(player) return "u:" .. nameOf(player) end
local function lived(player)
    local ok, h = pcall(function() return player:getHoursSurvived() end)
    return ok and tonumber(h) or nil
end
K.livedHours = lived

-- older records: before 1.11.0 (one buff: kind / tier / untilMs) keeps its
-- time as the main buff (at most 60 minutes, kind dropped); 1.11.0 / 1.11.1
-- (one extra in b.x) moves into b.xs
local function upgrade(player, b)
    if type(b.x) == "table" and type(b.xs) ~= "table" then
        b.xs = {}
        if b.x.kind then b.xs[b.x.kind] = { rec = b.x.rec, tier = b.x.tier, untilMs = b.x.untilMs, fullMs = b.x.fullMs } end
        b.x = nil
        return b
    end
    if b.kind == nil then return b end
    local left = 0
    if tonumber(b.untilMs) then left = tonumber(b.untilMs) - nowMs() end
    left = math.max(0, math.min(left, 60 * K.MS_PER_MIN))
    local nb = { tier = tonumber(b.tier) or 1, level = b.level, untilMs = nowMs() + left, fullMs = left, hs = b.hs }
    log("%s: dish buff from before 1.11.0 kept as the main buff (%.1f real min left, its %s effect dropped)", nameOf(player), left / K.MS_PER_MIN, tostring(b.kind))
    return nb
end

local function getRec(player)
    local t = store()
    local b = t and t[keyOf(player)]
    -- once per character ever (the MP client may send its old copy again)
    if b == nil and t and not t["m:" .. keyOf(player)] then
        t["m:" .. keyOf(player)] = true
        local ok, md = pcall(function() return player:getModData() end)
        local old = ok and md and md.HARMONIE_CookBuff
        if type(old) == "table" then
            t[keyOf(player)] = old
            md.HARMONIE_CookBuff = nil
            log("%s: old dish buff moved from the player's data to the world's", nameOf(player))
            b = old
        end
    end
    if type(b) ~= "table" then return nil end
    local hs = lived(player)
    if b.hs and hs and hs + 0.1 < b.hs then
        if t then t[keyOf(player)] = nil end
        log("%s: a dish buff of an earlier character was found -- removed (new character)", nameOf(player))
        return nil
    end
    if b.kind ~= nil or (type(b.x) == "table" and type(b.xs) ~= "table") then
        b = upgrade(player, b)
        if t then t[keyOf(player)] = b end
    end
    return b
end
local function setRec(player, b)
    local t = store()
    if t then t[keyOf(player)] = b end
end

local function mainOn(b, now) return b and (tonumber(b.untilMs) or 0) > (now or nowMs()) end
local function xOn(x, kind, now) return type(x) == "table" and K.EXTRA[kind] ~= nil and (tonumber(x.untilMs) or 0) > (now or nowMs()) end
-- the extra kinds on now: list of kinds (K.EXTRA_ORDER order)
local function extrasOn(b, now)
    local out = {}
    local xs = b and type(b.xs) == "table" and b.xs or nil
    if not xs then return out end
    now = now or nowMs()
    for _, kind in ipairs(K.EXTRA_ORDER) do
        if xOn(xs[kind], kind, now) then out[#out + 1] = kind end
    end
    return out
end
local function anyExtra(b, now) return #extrasOn(b, now) > 0 end
K.mainOn, K.extrasOn = mainOn, extrasOn
function K.extraOn(b, now) return anyExtra(b, now) end

-- the buffs now on a character (authority side), or nil when none
function K.activeBuff(player)
    local b = getRec(player)
    if not b then return nil end
    local now = nowMs()
    if mainOn(b, now) or anyExtra(b, now) then return b end
    return nil
end
-- is this extra kind on for this character now? -> its entry (authority side;
-- HARMONIE_CookHTS.lua asks from inside How to Survive's own steps)
function K.extraActive(player, kind)
    local b = player and getRec(player)
    local x = b and type(b.xs) == "table" and b.xs[kind] or nil
    if xOn(x, kind) then return x end
    return nil
end
-- minutes left (real)
local function leftMin(untilMs) return math.max(0, ((tonumber(untilMs) or 0) - nowMs()) / K.MS_PER_MIN) end
function K.mainLeftMin(b) return leftMin(b and b.untilMs) end

-- tell the player (SP: straight to the client side; MP: a server command).
-- The whole state goes every time: { tier, mainLeft, xs = { [kind] = { tier,
-- rec, left } } }; gain = the extra kind this meal started or lengthened
local function notify(player, what, b, avg, gain)
    local now = nowMs()
    local args = { what = what, avg = avg, gain = gain }
    if b then
        args.tier, args.level = b.tier, b.level
        args.mainLeft = mainOn(b, now) and K.mainLeftMin(b) or 0
        local xs = {}
        for _, kind in ipairs(extrasOn(b, now)) do
            local x = b.xs[kind]
            xs[kind] = { tier = x.tier, rec = x.rec, left = leftMin(x.untilMs) }
        end
        args.xs = xs
    end
    if isServer and isServer() then
        if sendServerCommand then sendServerCommand(player, K.BUFF_NET, "buff", args) end
    elseif K.onBuffNotice then
        pcall(K.onBuffNotice, player, args)
    end
end
K.notifyBuff = notify

-- GTP 1.7.0 (#39): the cook of a good dish eaten by SOMEONE ELSE gets
-- Cooking XP (sandbox CookChefXP per dish level, x share eaten)
local function onlinePlayer(username)
    if not username then return nil end
    local list = getOnlinePlayers and getOnlinePlayers()
    for i = 0, (list and list:size() or 0) - 1 do
        local p = list:get(i)
        if p and nameOf(p) == username then return p end
    end
    return nil
end
function K.rewardChef(eater, dish, tier, frac)
    local chefName = dish and dish.chef
    if not chefName or chefName == nameOf(eater) or (tonumber(tier) or 0) < 1 or not K.buffsOn() then return nil end
    local chef = onlinePlayer(chefName)
    if not chef then log("%s ate %s's dish -- the cook is not online, no XP", nameOf(eater), tostring(chefName)); return nil end
    local xp = sv("CookChefXP", 5) * tier * (frac or 1)
    if K.giveXp then K.giveXp(chef, xp) end
    log("%s enjoyed %s's dish (level %d): +%.1f Cooking XP to the cook", nameOf(eater), chefName, tier, xp)
    return xp
end

-- add `add` ms to a clock, never past now + full (same buff), or start it
local function extend(untilMs, add, full, now)
    return math.min(math.max(tonumber(untilMs) or 0, now) + add, now + full)
end

-- a scored dish was eaten (authority side)
function K.grantDish(player, dish, item, fraction)
    if not player or type(dish) ~= "table" then return nil end
    local avg = tonumber(dish.avg) or 0
    local tier, why = K.dishTier(dish, item)
    local frac = math.max(0.25, math.min(1, tonumber(fraction) or 1))
    if tier < 0 then
        local okS, stats = pcall(function() return player:getStats() end)
        local stat = CharacterStat and CharacterStat.UNHAPPINESS
        if okS and stats and stat then
            pcall(function() stats:set(stat, math.min(100, stats:get(stat) + K.badDishUnhappy() * frac)) end)
        end
        log("%s ate a badly prepared dish (score %.2f): +%.1f unhappiness", nameOf(player), avg, K.badDishUnhappy() * frac)
        notify(player, "bad", nil, avg)
        return nil
    end
    if tier == 0 then log("%s ate a dish scored %.2f: no buff%s", nameOf(player), avg, why and (" (" .. why .. ")") or ""); return nil end
    if not K.buffsOn() then log("%s ate a dish scored %.2f: buffs are off in the sandbox", nameOf(player), avg); return nil end
    local now = nowMs()
    local b = K.activeBuff(player) or {}
    -- MAIN
    local mFull = K.mainMinutes(dish.lvl, tier) * K.MS_PER_MIN
    local mAdd = mFull * frac
    if mainOn(b, now) and (tonumber(b.tier) or 0) == tier then
        b.untilMs = extend(b.untilMs, mAdd, mFull, now)
    elseif mainOn(b, now) then
        -- another level: whichever ends later stays (and its level)
        if now + mAdd > (tonumber(b.untilMs) or 0) then b.untilMs, b.tier, b.fullMs = now + mAdd, tier, mFull end
    else
        b.untilMs, b.tier, b.fullMs = now + mAdd, tier, mFull
    end
    b.fullMs = b.fullMs or mFull
    b.level = dish.lvl
    -- EXTRA: only a dish that follows a recipe; one entry per kind, the
    -- others keep running (GTP 1.11.2)
    local r = dish.rec and Q and Q.BY_ID[tostring(dish.rec)]
    local xLine, gain = "no recipe -- no extra buff", nil
    if r and K.EXTRA[r.buff] then
        b.xs = type(b.xs) == "table" and b.xs or {}
        local xFull = K.extraMinutes(r.id, tier) * K.MS_PER_MIN
        local xAdd = xFull * frac
        local x = b.xs[r.buff]
        if xOn(x, r.buff, now) then
            x.untilMs = extend(x.untilMs, xAdd, math.max(xFull, tonumber(x.fullMs) or 0), now)
            x.rec, x.tier, x.fullMs = r.id, math.max(tier, tonumber(x.tier) or 0), math.max(xFull, tonumber(x.fullMs) or 0)
        else
            x = { rec = r.id, tier = tier, untilMs = now + xAdd, fullMs = xFull }
            b.xs[r.buff] = x
        end
        gain = r.buff
        xLine = string.format("extra %s from recipe %s for %.1f real min (%d extra buff(s) on)", r.buff, r.id, (x.untilMs - now) / K.MS_PER_MIN, #extrasOn(b, now))
        if K.HTS_ONLY[r.buff] and not (K.htsHere and K.htsHere()) then xLine = xLine .. " -- needs How to Survive, does nothing here" end
    elseif dish.rec then
        xLine = "recipe " .. tostring(dish.rec) .. " unknown -- no extra buff"
    end
    b.hs = lived(player)
    setRec(player, b)
    log("%s ate a dish scored %.2f (%.0f%% of it, cook level %s): %s level, no hunger / thirst for %.1f real min; %s",
        nameOf(player), avg, frac * 100, tostring(dish.lvl), K.TIER_KEY[tier] or "?", (b.untilMs - now) / K.MS_PER_MIN, xLine)
    notify(player, "on", b, avg, gain)
    return b
end

-- the extra buffs, `mins` real minutes of each kind on (authority side)
local statWarned = {}
local function applyOne(player, stats, kind, x, mins)
    local st = K.extraStrength()
    for _, e in ipairs(K.EXTRA[kind] or {}) do
        local name = e[1]
        if name:sub(1, 4) == "HTS_" then
            local fn = K.htsEffect and K.htsEffect[name]
            if fn then
                local ok, err = pcall(fn, player, e, mins, kind, x, st)
                if not ok and not statWarned[name] then statWarned[name] = true; log("extra buff %s: How to Survive effect %s FAILED (%s)", kind, name, tostring(err)) end
            elseif not statWarned[name] then
                statWarned[name] = true
                log("extra buff %s: %s needs How to Survive -- not active here, skipped", kind, name)
            end
        elseif name:sub(1, 4) == "HIT_" then
            -- works on each hit (HARMONIE_VitaminANightBlind.lua NB.modFor), nothing per minute
        elseif name == "TEMPERATURE" and K.htsOwnsTemperature and K.htsOwnsTemperature() then
            -- How to Survive's body temperature does it (HARMONIE_CookHTS.lua)
        else
            local stat = CharacterStat and CharacterStat[name]
            if stat then
                local ok, err = pcall(function()
                    local v = tonumber(stats:get(stat)) or 0
                    local nv
                    if name == "TEMPERATURE" then
                        local step, target = e[2] * st * mins, e[3]
                        if step > 0 then
                            if v >= target then return end
                            nv = math.min(target, v + step)
                        else
                            if v <= target then return end
                            nv = math.max(target, v + step)
                        end
                    else
                        local hi = K.STAT_MAX[name] or 100
                        nv = math.max(0, math.min(hi, v + e[2] * (K.STAT_SCALE[name] or 1) * st * mins))
                    end
                    if nv ~= v then stats:set(stat, nv) end
                end)
                if not ok and not statWarned[name] then statWarned[name] = true; log("extra buff %s: could not change %s (%s)", kind, name, tostring(err)) end
            elseif not statWarned[name] then
                statWarned[name] = true
                log("extra buff %s: CharacterStat.%s does not exist in this game version -- that part is skipped", kind, name)
            end
        end
    end
end
local function applyExtras(player, b, mins)
    local okS, stats = pcall(function() return player:getStats() end)
    if not okS or not stats then return end
    for _, kind in ipairs(extrasOn(b)) do applyOne(player, stats, kind, b.xs[kind], mins) end
end

-- GTP 1.10.2: while the main buff is on, HUNGER / THIRST may only go DOWN;
-- a rise is put back once it passed K.NEEDS_SLACK (1.10.3: few writes).
-- GTP 1.11.2 (HTS together): thirst is NOT held while How to Survive says
-- the body has lost blood (K.htsNeedsThirst) -- thirst is how the player
-- knows to drink while blood comes back.
K.NEEDS = { "HUNGER", "THIRST" }
K.NEEDS_SLACK = 0.002
local held = {}
function K.lockNeeds(player)
    local okS, stats = pcall(function() return player:getStats() end)
    if not okS or not stats or not CharacterStat then return end
    local k = keyOf(player)
    local h = held[k]
    if not h then h = {}; held[k] = h; log("%s: hunger / thirst held while the main dish buff lasts", nameOf(player)) end
    local freeThirst = K.htsNeedsThirst and K.htsNeedsThirst(player)
    if freeThirst ~= h.freeThirst then
        h.freeThirst = freeThirst
        h.THIRST = nil
        if freeThirst then log("%s: thirst not held (How to Survive: blood loss -- the body needs water)", nameOf(player)) end
    end
    for _, name in ipairs(K.NEEDS) do
        local stat = CharacterStat[name]
        if name == "THIRST" and freeThirst then
            -- left to the game
        elseif stat then
            pcall(function()
                local v = stats:get(stat)
                if h[name] and v > h[name] + K.NEEDS_SLACK then
                    stats:set(stat, h[name])
                    K.needSets = (K.needSets or 0) + 1
                elseif not h[name] or v < h[name] then
                    h[name] = v
                end
            end)
        elseif not statWarned["need" .. name] then
            statWarned["need" .. name] = true
            log("CharacterStat.%s does not exist in this game version -- not held", name)
        end
    end
end
function K.releaseNeeds(player) held[keyOf(player)] = nil end

-- real minutes counted per player (Lua memory, authority side)
local lastFx = {}
function K.forgetFx(player) lastFx[keyOf(player)] = nil; K.releaseNeeds(player) end
local function tickOne(player)
    local b = getRec(player)
    local k = keyOf(player)
    if not b then K.releaseNeeds(player); lastFx[k] = nil; return end
    local now = nowMs()
    local mOn = mainOn(b, now)
    local changed, told = false, false
    if mOn then K.lockNeeds(player)
    elseif held[k] then
        K.releaseNeeds(player)
        log("%s: main dish buff wore off (hunger / thirst free again)", nameOf(player))
        changed = true
    end
    -- extras that ended
    for kind, x in pairs(type(b.xs) == "table" and b.xs or {}) do
        if not xOn(x, kind, now) then
            log("%s: extra buff %s (recipe %s) wore off", nameOf(player), tostring(kind), tostring(x.rec))
            b.xs[kind] = nil
            changed = true
        end
    end
    local on = extrasOn(b, now)
    if #on > 0 then
        local last = lastFx[k]
        if not last then lastFx[k] = now
        elseif now - last >= K.MS_PER_MIN then
            local mins = math.min(5, math.floor((now - last) / K.MS_PER_MIN))
            applyExtras(player, b, mins)
            lastFx[k] = last + mins * K.MS_PER_MIN
            if now - lastFx[k] > K.MS_PER_MIN then lastFx[k] = now end
        end
    else
        lastFx[k] = nil
    end
    if not mOn and #on == 0 then
        setRec(player, nil)
        notify(player, "off", nil)
        told = true
    end
    if changed and not told then notify(player, "now", b) end
end

local lastSummary = 0
local function everyMinute()
    if not authority() then return end
    local t = nowMs()
    if t - lastSummary >= K.MS_PER_HOUR then
        if lastSummary > 0 and (K.needSets or 0) > 0 then log("hunger / thirst lock: %d stat write(s) in the last real hour", K.needSets) end
        K.needSets, lastSummary = 0, t
    end
    if isServer and isServer() then
        local online = getOnlinePlayers and getOnlinePlayers()
        for i = 0, (online and online:size() or 0) - 1 do
            local p = online:get(i)
            if p and not p:isDead() then tickOne(p) end
        end
    else
        for i = 0, (getNumActivePlayers and getNumActivePlayers() or 1) - 1 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p and not p:isDead() then tickOne(p) end
        end
    end
end
K.tickBuffs = everyMinute

-- GTP 1.2.0: a character's death ends its buffs (authority side)
function K.clearBuff(player, why)
    if not player or not authority() then return end
    local t = store()
    if t and t[keyOf(player)] then
        t[keyOf(player)] = nil
        K.forgetFx(player)
        log("%s: dish buffs removed (%s)", nameOf(player), tostring(why))
        notify(player, "off", nil)
    end
end
if Events and Events.OnPlayerDeath then
    Events.OnPlayerDeath.Add(function(player) pcall(K.clearBuff, player, "death") end)
end

-- records that ended more than a week ago (real time) go, once a game day
K.BUFF_KEEP_HOURS = 24 * 7
function K.pruneBuffs()
    if not authority() then return 0 end
    local t = store()
    if not t then return 0 end
    local now, gone = nowMs(), {}
    for k, b in pairs(t) do
        if type(b) == "table" and k:sub(1, 2) == "u:" then
            local ends = tonumber(b.untilMs) or 0
            for _, x in pairs(type(b.xs) == "table" and b.xs or {}) do ends = math.max(ends, tonumber(x.untilMs) or 0) end
            if ends < now - K.BUFF_KEEP_HOURS * K.MS_PER_HOUR then gone[#gone + 1] = k end
        end
    end
    for _, k in ipairs(gone) do t[k] = nil end
    if #gone > 0 then log("removed %d old dish-buff record(s) (ended over %d real hours ago)", #gone, K.BUFF_KEEP_HOURS) end
    return #gone
end
if Events and Events.EveryDays then Events.EveryDays.Add(function() pcall(K.pruneBuffs) end) end
if Events and Events.EveryOneMinute then Events.EveryOneMinute.Add(everyMinute) end

-- the eating, where it really happens (SP, or the MP server)
if ISEatFoodAction == nil then pcall(require, "TimedActions/ISEatFoodAction") end
if ISEatFoodAction and ISEatFoodAction.complete then
    local original_complete = ISEatFoodAction.complete
    function ISEatFoodAction:complete()
        local info
        if authority() then
            pcall(function()
                local R = HARMONIE_GTP.Prep
                local d = R and R.dishOf(self.item)
                if d then info = { dish = d, item = self.item, frac = self.percentage } end
            end)
        end
        local result = original_complete(self)
        if info then
            local ok, err = pcall(K.grantDish, self.character, info.dish, info.item, info.frac)
            if not ok then log("granting the dish buff FAILED: %s", tostring(err)) end
            local okX, xp = pcall(function()
                local tier = K.dishTier(info.dish, info.item)
                return K.rewardChef(self.character, info.dish, tier, math.max(0.25, math.min(1, tonumber(info.frac) or 1)))
            end)
            if not okX then log("chef XP FAILED: %s", tostring(xp)); xp = nil end
            local N = HARMONIE_GTP.CookNotes
            if N and N.onEaten then
                local okN, errN = pcall(N.onEaten, self.character, info.dish, info.item, xp)
                if not okN then log("eat notice FAILED: %s", tostring(errN)) end
            end
        end
        return result
    end
    log("eating wrapped for dish buffs (%s)", (isServer and isServer()) and "server" or "this machine")
else
    logOnce("noeat", "ISEatFoodAction not found -- dish buffs cannot be given here")
end

-- server: a client asks what buffs it has (login)
if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= K.BUFF_NET or not player then return end
        if command == "get" then
            local b = K.activeBuff(player)
            notify(player, b and "now" or "none", b)
        else
            log("%s sent unknown buff command %s -- dropped", nameOf(player), tostring(command))
        end
    end)
end
