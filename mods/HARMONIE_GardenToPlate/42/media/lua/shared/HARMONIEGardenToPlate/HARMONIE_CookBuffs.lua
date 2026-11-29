--[[
    HARMONIE - From Garden to Plate: dish buffs (GTP 1.1.0, owner
    2026-11-19). A vanilla dish carries a score (HARMONIE_Prep.lua: the
    average of its prepared ingredients). Eating it:
      score < 0       a little unhappier (K.BAD_DISH_UNHAPPY x share eaten)
      0 .. 0.49       nothing
      0.5 / 1.0 / 1.5 buff level 1 / 2 / 3: x1 / x1.5 / x2 as strong, and
                      x0.5 / x1 / x1.5 of K.buffHours(cook level) long
    Kind = the dish's evolved-recipe family (stew -> hearty, salad ->
    fresh ...), else its food type, else hearty:
      hearty    tire more slowly, a little endurance back
      energized endurance comes back faster
      comfort   unhappiness and boredom melt away
      calm      stress and panic ease off
      fresh     a bit of endurance and good mood
    Eating more of the same kind and level adds time, never past one whole
    dish's worth; another buff replaces it.
    GTP 1.10.2 (owner 2026-11-29): the length is REAL time -- the game-hour
    numbers above x K.REAL_SCALE (0.25) real hours (owner's choice): 15 min
    (cook level 0, buff level 1) to 4.5 h (level 10, buff level 3). The
    record keeps untilMs (getTimestampMs, real ms; survives a restart).
    GTP 1.10.4: never longer than K.MAX_REAL_HOURS (1 real hour).
    While a buff is on, hunger and thirst do not go up (K.lockNeeds).

    Where it runs: the eating (ISEatFoodAction:complete) and the effects
    (once per game minute) run where stats really live -- this machine in
    SP, the server in MP. The buff is kept in GLOBAL ModData by username
    (never the player's modData: the MP client's copy replaces it). The
    client only shows it (speech line, halo text, the Cooking tab).
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookCore"

HARMONIE_GTP = HARMONIE_GTP or {}
local K = HARMONIE_GTP.Cook
local log = function(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("CookBuff", fmt, ...) end end
local logOnce = function(key, fmt, ...) if HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("CookBuff:" .. key, "CookBuff", fmt, ...) end end

-- per game minute; stat scales: Endurance / Fatigue / Stress 0-1,
-- Unhappiness / Boredom / Panic 0-100
K.BUFFS = {
    hearty    = { { "FATIGUE", -0.00025 }, { "ENDURANCE", 0.0005 } },
    energized = { { "ENDURANCE", 0.002 } },
    comfort   = { { "UNHAPPINESS", -0.25 }, { "BOREDOM", -0.25 } },
    calm      = { { "STRESS", -0.002 }, { "PANIC", -0.5 } },
    fresh     = { { "ENDURANCE", 0.001 }, { "UNHAPPINESS", -0.1 }, { "BOREDOM", -0.1 } },
}
K.BUFF_OF_FAMILY = {
    stew = "hearty", roast = "hearty", pie = "hearty", burger = "hearty", pizza = "hearty", burrito = "hearty",
    taco = "hearty", hotdog = "hearty", bread = "hearty",
    stirfry = "energized", pasta = "energized", rice = "energized", omelette = "energized", sandwich = "energized", oatmeal = "energized",
    cake = "comfort", sweetpie = "comfort", muffin = "comfort", pancakes = "comfort", icecream = "comfort", toast = "comfort",
    soup = "calm", drink = "calm",
    salad = "fresh", fruitsalad = "fresh",
}
K.BUFF_NET = "HARMONIE_GTP_CookBuff"
-- GTP 1.9.1 (owner 2026-11-22: "ไม่รู้ว่าบัฟแต่ละบัฟทำอะไร"): what each buff
-- does, in words (IGUI_GTPC_BuffDesc_<kind>), and how strong a level is
-- (sandbox CookBuffStrength1-3) -- shown in the dish tooltip, the Cooking
-- tab, the moodle and the tab's help mark.
function K.buffDesc(kind)
    if not getText then return tostring(kind) end
    return getText("IGUI_GTPC_BuffDesc_" .. tostring(kind))
end
function K.buffEffectLine(kind, tier)
    if not getText then return tostring(kind) end
    local st = K.tierStrength and K.tierStrength(tonumber(tier) or 1) or 1
    -- GTP 1.10.2: every buff also holds hunger and thirst
    return getText("IGUI_GTPP_BuffEffect", K.buffDesc(kind), string.format("%.1f", st)) .. " " .. getText("IGUI_GTPP_BuffNoNeeds")
end
function K.buffListText()
    if not getText then return "" end
    local out = { getText("IGUI_GTPP_BuffListTitle") }
    for _, kind in ipairs({ "hearty", "energized", "comfort", "calm", "fresh" }) do
        out[#out + 1] = "- " .. getText("IGUI_GTPC_Buff_" .. kind) .. ": " .. K.buffDesc(kind)
    end
    out[#out + 1] = getText("IGUI_GTPP_BuffListLevels", string.format("%.1f", K.tierStrength and K.tierStrength(1) or 1),
        string.format("%.1f", K.tierStrength and K.tierStrength(2) or 1.5), string.format("%.1f", K.tierStrength and K.tierStrength(3) or 2))
    out[#out + 1] = getText("IGUI_GTPP_BuffNoNeeds")
    out[#out + 1] = getText("IGUI_GTPP_BuffRealTime")
    return table.concat(out, "\n")
end

function K.buffsOn() return K.sv("CookBuffs", true) ~= false end
function K.buffHours(level)
    return (2 + math.max(0, tonumber(level) or 0)) * math.max(0.1, tonumber(K.sv("CookBuffHours", 1)) or 1)
end
-- GTP 1.1.0: the buff kind of a vanilla dish -- the evolved-recipe family
-- kept on it (HARMONIE_Dish.fam), else what kind of food it is
K.BUFF_OF_FOODTYPE = { Bread = "hearty", Pasta = "energized", Rice = "energized", Egg = "energized", Candy = "comfort", Sugar = "comfort",
    Chocolate = "comfort", Fruits = "fresh", Berry = "fresh", Vegetables = "fresh", Greens = "fresh", Tea = "calm", Coffee = "calm", Cocoa = "calm",
    Stock = "calm" }
function K.buffKindOf(item, fam)
    if fam and K.BUFF_OF_FAMILY[fam] then return K.BUFF_OF_FAMILY[fam] end
    local ok, ft = pcall(function() return item:getFoodType() end)
    if ok and ft and K.BUFF_OF_FOODTYPE[tostring(ft)] then return K.BUFF_OF_FOODTYPE[tostring(ft)] end
    return "hearty"
end
-- buff level 1 / 2 / 3: how strong (x) and how long (x of K.buffHours)
K.TIER_STRENGTH = { 1.0, 1.5, 2.0 }
K.TIER_HOURS = { 0.5, 1.0, 1.5 }
K.REAL_SCALE = 0.25       -- game-hour formula x this = REAL hours (GTP 1.10.2)
K.MAX_REAL_HOURS = 1.0    -- GTP 1.10.4 (owner 2026-11-29): no buff longer than 1 real hour
K.MS_PER_HOUR = 3600000
K.BAD_DISH_UNHAPPY = 10   -- a dish scored below 0: this much unhappier (whole dish)
-- GTP 1.3.0 (#42): every number above can be changed in the sandbox
local function sv(key, def)
    local t = SandboxVars and SandboxVars.HARMONIE_GardenToPlate
    local v = t and tonumber(t[key])
    if v == nil then return def end
    return v
end
function K.tierStrength(t) return sv("CookBuffStrength" .. tostring(t), K.TIER_STRENGTH[t] or 1) end
function K.tierHours(t) return sv("CookBuffLength" .. tostring(t), K.TIER_HOURS[t] or 1) end
function K.badDishUnhappy() return sv("CookBadDishUnhappy", K.BAD_DISH_UNHAPPY) end
-- GTP 1.3.0 (#40): the level a dish really gives (level 3 needs a cook of
-- Cooking R.tier3Level(); a rotten dish gives nothing)
function K.dishTier(dish, item)
    local R = HARMONIE_GTP.Prep
    if not R then return 0, nil end
    if item and R.isRotten and R.isRotten(item) then return 0, "rotten" end
    local tier = R.tierOf(tonumber(dish and dish.avg) or 0)
    if tier == 3 and (tonumber(dish.lvl) or 0) < R.tier3Level() then return 2, "level" end
    return tier, nil
end

local function worldHours()
    local ok, h = pcall(function() return getGameTime():getWorldAgeHours() end)
    return ok and tonumber(h) or 0
end
local function nowMs()
    local ok, t = pcall(getTimestampMs)
    return ok and tonumber(t) or 0
end
K.nowMs = nowMs
-- real hours left on a record (an old game-hour record is moved over once)
local function untilMsOf(b)
    if not b then return 0 end
    if not tonumber(b.untilMs) and tonumber(b.untilH) then
        local left = math.max(0, tonumber(b.untilH) - worldHours())
        b.untilMs = nowMs() + math.min(left * K.REAL_SCALE, K.MAX_REAL_HOURS) * K.MS_PER_HOUR
        b.untilH = nil
    end
    return tonumber(b.untilMs) or 0
end
K.untilMsOf = untilMsOf
function K.realHoursLeft(b) return math.max(0, (untilMsOf(b) - nowMs()) / K.MS_PER_HOUR) end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end
local function authority() return not (isClient and isClient()) end

-- GTP 1.1.0: the buffs live in GLOBAL ModData by username, never in the
-- player's modData (in MP the client's copy of that replaces the server's --
-- the same trap as the cooking "pending" record, GTP 1.0.8)
K.BUFF_STORE = "HARMONIE_GTP_CookBuff"
local function store()
    if not ModData or not ModData.getOrCreate then return nil end
    local ok, t = pcall(ModData.getOrCreate, K.BUFF_STORE)
    return ok and t or nil
end
local function keyOf(player) return "u:" .. nameOf(player) end
-- GTP 1.2.0: hours this CHARACTER has lived -- a buff kept for the same
-- username but written before a newer character was born is not theirs
local function lived(player)
    local ok, h = pcall(function() return player:getHoursSurvived() end)
    return ok and tonumber(h) or nil
end
K.livedHours = lived
local function getRec(player)
    local t = store()
    local b = t and t[keyOf(player)]
    -- once per character ever (the MP client may send its old copy again)
    if b == nil and t and not t["m:" .. keyOf(player)] then
        t["m:" .. keyOf(player)] = true
        -- an old buff in the player's modData moves over once
        local ok, md = pcall(function() return player:getModData() end)
        local old = ok and md and md.HARMONIE_CookBuff
        if type(old) == "table" and t then
            t[keyOf(player)] = old
            md.HARMONIE_CookBuff = nil
            log("%s: old dish buff moved from the player's data to the world's", nameOf(player))
            b = old
        end
    end
    if type(b) ~= "table" then return nil end
    local hs = lived(player)
    if b.hs and hs and hs + 0.1 < b.hs then
        -- the record was written later in a life than this character has lived: a new character
        if t then t[keyOf(player)] = nil end
        log("%s: a dish buff of an earlier character was found -- removed (new character)", nameOf(player))
        return nil
    end
    return b
end
local function setRec(player, b)
    local t = store()
    if t then t[keyOf(player)] = b end
end

-- the buff now on a character (authority side), or nil
function K.activeBuff(player)
    local b = getRec(player)
    if not b or not K.BUFFS[b.kind] then return nil end
    if nowMs() >= untilMsOf(b) then return nil end
    return b
end

-- tell the player (SP: straight to the client side; MP: a server command)
local function notify(player, what, b, extra)
    local args = { what = what, kind = b and b.kind, tier = b and b.tier, hoursLeft = b and K.realHoursLeft(b),
        level = b and b.level, avg = extra }
    if isServer and isServer() then
        if sendServerCommand then sendServerCommand(player, K.BUFF_NET, "buff", args) end
    elseif K.onBuffNotice then
        pcall(K.onBuffNotice, player, args)
    end
end
K.notifyBuff = notify

-- GTP 1.7.0 (#39): the cook of a good dish eaten by SOMEONE ELSE gets
-- Cooking XP (sandbox CookChefXP per buff level, x share eaten) and a notice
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
    -- GTP 1.8.0: the notice goes with the "who ate whose food" one
    -- (HARMONIE_CookNotes.lua N.onEaten), not a separate "chef" command
    return xp
end

-- a scored dish was eaten (authority side)
function K.grantDish(player, dish, item, fraction)
    if not player or type(dish) ~= "table" then return nil end
    local avg = tonumber(dish.avg) or 0
    local tier, why = K.dishTier(dish, item)
    if why then log("%s ate a dish scored %.2f: level held at %d (%s)", nameOf(player), avg, tier, why) end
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
    if tier == 0 then log("%s ate a dish scored %.2f: no buff", nameOf(player), avg); return nil end
    if not K.buffsOn() then log("%s ate a dish scored %.2f: buffs are off in the sandbox", nameOf(player), avg); return nil end
    local kind = K.buffKindOf(item, dish.fam)
    -- real milliseconds (GTP 1.10.2)
    local full = math.min(K.buffHours(dish.lvl) * K.tierHours(tier) * K.REAL_SCALE, K.MAX_REAL_HOURS) * K.MS_PER_HOUR
    local add = full * frac
    local now = nowMs()
    local b = K.activeBuff(player)
    if b and b.kind == kind and (b.tier or 1) == tier then
        -- more of the same: longer, never past one whole dish's worth
        b.untilMs = math.min(math.max(untilMsOf(b), now) + add, now + full)
        b.level = dish.lvl
    else
        if b then log("%s: buff %s (level %s) replaced by %s (level %d)", nameOf(player), b.kind, tostring(b.tier), kind, tier) end
        b = { kind = kind, tier = tier, level = dish.lvl, untilMs = now + add }
    end
    b.hs = lived(player)
    setRec(player, b)
    log("%s ate a dish scored %.2f (%.0f%% of it, cook level %s): %s level %d for %.2f real h (hunger / thirst held)", nameOf(player), avg, frac * 100, tostring(dish.lvl), kind, tier, (b.untilMs - now) / K.MS_PER_HOUR)
    notify(player, "on", b, avg)
    return b
end

-- one game minute of the buff (authority side)
local statWarned = {}
local function applyBuff(player, b)
    local okS, stats = pcall(function() return player:getStats() end)
    if not okS or not stats then return end
    for _, e in ipairs(K.BUFFS[b.kind]) do
        local stat = CharacterStat and CharacterStat[e[1]]
        if stat then
            local ok, err = pcall(function()
                local v = stats:get(stat)
                local hi = (e[1] == "UNHAPPINESS" or e[1] == "BOREDOM" or e[1] == "PANIC") and 100 or 1
                local nv = math.max(0, math.min(hi, v + e[2] * K.tierStrength(b.tier or 1)))
                if nv ~= v then stats:set(stat, nv) end
            end)
            if not ok and not statWarned[e[1]] then statWarned[e[1]] = true; log("buff %s: could not change %s (%s)", b.kind, e[1], tostring(err)) end
        elseif not statWarned[e[1]] then
            statWarned[e[1]] = true
            log("buff %s: CharacterStat.%s does not exist in this game version -- that part is skipped", b.kind, e[1])
        end
    end
end

-- GTP 1.10.2 (owner 2026-11-29: "with a food buff, no hunger or thirst
-- going up for the buff's hours"): each game minute HUNGER / THIRST may only
-- go DOWN (eating, drinking); a rise since the last minute is put back.
-- held[key] = { HUNGER = v, THIRST = v } in Lua memory (authority side).
K.NEEDS = { "HUNGER", "THIRST" }
K.NEEDS_SLACK = 0.002     -- 0.2 % of the bar: a rise below this is left until it grows
local held = {}
function K.lockNeeds(player)
    local okS, stats = pcall(function() return player:getStats() end)
    if not okS or not stats or not CharacterStat then return end
    local k = keyOf(player)
    local h = held[k]
    if not h then h = {}; held[k] = h; log("%s: hunger / thirst held while the dish buff lasts", nameOf(player)) end
    for _, name in ipairs(K.NEEDS) do
        local stat = CharacterStat[name]
        if stat then
            pcall(function()
                local v = stats:get(stat)
                -- GTP 1.10.3 (owner: "does checking this often lag MP?"):
                -- write only when the rise passed K.NEEDS_SLACK, so the
                -- server sets a stat every ~10-30 game minutes, not every one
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

local function tickOne(player)
    local b = getRec(player)
    if not b then K.releaseNeeds(player); return end
    if not K.BUFFS[b.kind] or nowMs() >= untilMsOf(b) then
        K.releaseNeeds(player)
        setRec(player, nil)
        log("%s: buff %s wore off", nameOf(player), tostring(b.kind))
        notify(player, "off", b)
        return
    end
    applyBuff(player, b)
    K.lockNeeds(player)
end

local lastSummary = 0
local function everyMinute()
    if not authority() then return end
    -- one line a real hour: how many hunger / thirst writes the lock made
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

-- GTP 1.2.0: a character's death ends its buff (authority side)
function K.clearBuff(player, why)
    if not player or not authority() then return end
    local t = store()
    if t and t[keyOf(player)] then
        t[keyOf(player)] = nil
        log("%s: dish buff removed (%s)", nameOf(player), tostring(why))
    end
end
if Events and Events.OnPlayerDeath then
    Events.OnPlayerDeath.Add(function(player) pcall(K.clearBuff, player, "death") end)
end

-- GTP 1.2.0: records of buffs that ended more than a week ago are removed
-- once a game day (players who never came back); real time since 1.10.2
K.BUFF_KEEP_HOURS = 24 * 7
function K.pruneBuffs()
    if not authority() then return 0 end
    local t = store()
    if not t then return 0 end
    local now, gone = nowMs(), {}
    for k, b in pairs(t) do
        if type(b) == "table" and k:sub(1, 2) == "u:" and untilMsOf(b) < now - K.BUFF_KEEP_HOURS * K.MS_PER_HOUR then gone[#gone + 1] = k end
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
            -- #39 + GTP 1.8.0: the cook's XP, then "who ate whose food" to both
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

-- server: a client asks what buff it has (login, opening the tab)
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
