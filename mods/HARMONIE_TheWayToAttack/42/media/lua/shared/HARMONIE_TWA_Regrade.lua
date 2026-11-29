--[[
    HARMONIE - The Way To Attack: re-grade a crafted weapon (TWA 1.7.0 / 1.7.2).

    Owner 2026-11-29 (1.7.2, replaces 1.7.0's "5 of its bar"): the cost
    goes by the weapon's TIER --
        Junk / Common  free
        Uncommon       Elunium 1
        Rare           Elunium 5
        Epic           Elunium 10
        Elite          Oridecon 10
        Legendary      Bradium 10   (Prototype the same)
      * Tier: TWARecipeData.Stats[result].tier (the baked recipe tier, 1..8);
        a weapon without one -> the tier of its recipe's bar, else Rare
        (logged once per type).
      * Weapon: a finished TWA weapon with a grade (TWAGemSocket.canUse).
        Ores counted in the inventory, bags and the room's boxes
        (TWASources); bookmarked (in-craft) ones are never taken.
      * Roll: TWACraftState.rollGrade(md.TWA_Quality) -- the same table as
        Finish, so the new grade can be higher, the same or lower.
      * Gems: a socket the new grade no longer has gives its gem back to the
        inventory (the special socket too when the weapon is no longer S);
        damage is re-applied (TWAGemSocket.applyDamage).
      * Authority side only (SP here, MP the server: "regrade" command); the
        server checks everything again and sends "regradeSync" {id, grade,
        gems, token}; the client copies it and the grade reveal window shows
        the new grade (it finds the weapon by the token).
]]--

require "HARMONIE_TWA_GemSocket"

TWARegrade = TWARegrade or {}
local RG = TWARegrade
local G = TWAGemSocket

local ELU = "HARMONIE_TheWayToAttack.TWA_Elunium"
local ORI = "HARMONIE_TheWayToAttack.TWA_Oridecon"
local BRA = "HARMONIE_TheWayToAttack.TWA_Bradium"
-- tier number (TierTooltip TIER_NAMES) -> { item, qty } (nil item = free)
RG.COST_BY_TIER = {
    [1] = { nil, 0 }, [2] = { nil, 0 }, [3] = { ELU, 1 }, [4] = { ELU, 5 },
    [5] = { ELU, 10 }, [6] = { ORI, 10 }, [7] = { BRA, 10 }, [8] = { BRA, 10 },
}
RG.TIER_OF_BAR = {
    ["HARMONIE_TheWayToAttack.TWA_MaterialBar_Uncommon"] = 3, ["HARMONIE_TheWayToAttack.TWA_MaterialBar_Rare"] = 4,
    ["HARMONIE_TheWayToAttack.TWA_MaterialBar_Epic"] = 5, ["HARMONIE_TheWayToAttack.TWA_MaterialBar_Elite"] = 6,
    ["HARMONIE_TheWayToAttack.TWA_MaterialBar_Legendary"] = 7,
}
RG.FALLBACK_TIER = 4
local MODULE = "HARMONIE_TWA"

local function log(fmt, ...) if TWALog then TWALog("Regrade", fmt, ...) end end
local function logOnce(key, fmt, ...) if TWALogOnce then TWALogOnce("Regrade:" .. key, "Regrade", fmt, ...) end end

local function fullTypeOf(weapon)
    local ok, ft = pcall(function() return weapon:getFullType() end)
    return ok and ft or nil
end
function RG.recipeFor(weapon)
    local ft = weapon and fullTypeOf(weapon)
    if not ft then return nil end
    for _, r in ipairs(TWARecipeData and TWARecipeData.List or {}) do
        if r.result == ft then return r end
    end
    return nil
end

-- the weapon's tier 1..8
function RG.tierFor(weapon)
    local ft = weapon and fullTypeOf(weapon)
    local st = ft and TWARecipeData and TWARecipeData.Stats and TWARecipeData.Stats[ft]
    local t = st and tonumber(st.tier)
    if t and RG.COST_BY_TIER[t] then return t end
    local r = RG.recipeFor(weapon)
    t = r and r.base2 and RG.TIER_OF_BAR[r.base2]
    if t then
        logOnce("barTier:" .. tostring(ft), "%s has no recipe tier -- tier %d from its bar", tostring(ft), t)
        return t
    end
    logOnce("noTier:" .. tostring(ft), "%s has no tier and no bar -- re-graded at the Rare cost", tostring(ft))
    return RG.FALLBACK_TIER
end

-- -> item full type (nil = free), qty, tier
function RG.costFor(weapon)
    local t = RG.tierFor(weapon)
    local c = RG.COST_BY_TIER[t] or RG.COST_BY_TIER[RG.FALLBACK_TIER]
    if not c[1] or (c[2] or 0) <= 0 then return nil, 0, t end
    return c[1], c[2], t
end

local function freeItem(it)
    return not (TWACraftState and TWACraftState.isBookmarked and TWACraftState.isBookmarked(it))
end
function RG.itemCount(player, item)
    if not player or not item then return 0 end
    return TWASources.get(player):countEval(item, freeItem) or 0
end

-- can this player re-grade this weapon now? -> ok, why, item, have, qty, tier
function RG.check(player, weapon)
    if not weapon or not G.canUse(weapon) then return false, "notCrafted" end
    local item, qty, tier = RG.costFor(weapon)
    if not item then return true, nil, nil, 0, 0, tier end
    local have = RG.itemCount(player, item)
    if have < qty then return false, "noItems", item, have, qty, tier end
    return true, nil, item, have, qty, tier
end

-- the gems the new grade has no socket for go back to the inventory
local function ejectGems(player, weapon)
    local md = weapon:getModData()
    local gems = md.TWA_Gems
    if type(gems) ~= "table" then return 0 end
    local slots = G.slotCount(weapon)
    local n = 0
    for k, v in pairs(gems) do
        local i = tonumber(k)
        if i and i > slots then
            local t, st = G.unpack(v)
            if t then G.giveGem(player, t, st); n = n + 1 end
            gems[k] = nil
        end
    end
    if gems.sp and not G.hasSpecial(weapon) then
        local t, st = G.unpack(gems.sp, gems.spState)
        if t then G.giveGem(player, t, st); n = n + 1 end
        gems.sp, gems.spState = nil, nil
    end
    return n
end

-- authority: take the bars, roll, fix the sockets. -> new grade or nil
function RG.doRegrade(player, weapon, token)
    local ok, why, item, have, qty, tier = RG.check(player, weapon)
    if not ok then
        log("%s: re-grade of %s REFUSED (%s, %s %d / %d)", TWALogName(player), TWALogType(weapon), tostring(why), tostring(item), have or 0, qty or 0)
        return nil, why
    end
    local taken = {}
    if item then
        local src = TWASources.get(player)
        for _ = 1, qty do
            local it = src:getFirstTypeEvalRecurse(item, function(x) return freeItem(x) and not taken[x] end)
            if not it then break end
            taken[it] = true
            if not TWASources.remove(it, player:getInventory()) then break end
            taken[#taken + 1] = it
        end
        if #taken < qty then
            -- should not happen (counted first): give back what was taken
            for _ = 1, #taken do
                local back = player:getInventory():AddItem(item)
                if back and isServer() and sendAddItemToContainer then sendAddItemToContainer(player:getInventory(), back) end
            end
            log("%s: re-grade of %s FAILED -- could take only %d of %d %s (given back)", TWALogName(player), TWALogType(weapon), #taken, qty, tostring(item))
            return nil, "noItems"
        end
    end
    local md = weapon:getModData()
    local old = md.TWA_Grade
    local word = md.TWA_Quality or (TWACraftState and TWACraftState.LEGACY_WORD) or "Good"
    md.TWA_Grade = TWACraftState.rollGrade(word)
    md.TWA_Regrades = (tonumber(md.TWA_Regrades) or 0) + 1
    if token and token ~= "" then md.TWA_CraftToken = token end
    local back = ejectGems(player, weapon)
    if G.applyDamage then pcall(G.applyDamage, weapon) end
    log("%s re-graded %s (tier %s): %s -> %s (quality %s, cost %s, %d gem(s) given back, re-grade #%d)", TWALogName(player), TWALogType(weapon),
        tostring(tier), tostring(old), tostring(md.TWA_Grade), tostring(word), item and (qty .. " x " .. item) or "free", back, md.TWA_Regrades)
    return md.TWA_Grade
end

local function copy(t)
    local o = {}
    for k, v in pairs(t or {}) do o[k] = v end
    return o
end

-- client entry point
function RG.request(player, weapon, token)
    if not weapon then return end
    if isClient() then
        log("asking the server: re-grade %s", TWALogType(weapon))
        sendClientCommand(player, MODULE, "regrade", { id = weapon:getID(), token = token })
        return true
    end
    return RG.doRegrade(player, weapon, token) ~= nil
end

if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= MODULE or command ~= "regrade" or not player or type(args) ~= "table" then return end
        local weapon = G.findWeapon and G.findWeapon(player, args.id)
        if not weapon then log("%s: weapon id %s not found -- re-grade ignored", TWALogName(player), tostring(args.id)); return end
        local grade, why = RG.doRegrade(player, weapon, args.token and tostring(args.token):sub(1, 40) or nil)
        if sendServerCommand then
            local md = weapon:getModData()
            sendServerCommand(player, MODULE, "regradeSync", { id = args.id, ok = grade ~= nil, why = why,
                grade = md.TWA_Grade, gems = copy(md.TWA_Gems), token = md.TWA_CraftToken, n = md.TWA_Regrades })
        end
    end)
end

if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= MODULE or command ~= "regradeSync" or type(args) ~= "table" then return end
        local player = getPlayer and getPlayer()
        local weapon = G.findWeapon and G.findWeapon(player, args.id)
        if not weapon then log("re-grade sync for weapon id %s: not here", tostring(args.id)); return end
        local md = weapon:getModData()
        if args.ok then
            md.TWA_Grade = args.grade
            md.TWA_Gems = copy(args.gems)
            md.TWA_CraftToken = args.token
            md.TWA_Regrades = args.n
            if G.applyDamage then pcall(G.applyDamage, weapon) end
            log("re-grade from the server: weapon id %s is now %s", tostring(args.id), tostring(args.grade))
        else
            log("re-grade refused by the server: %s", tostring(args.why))
        end
        if HARMONIE_Refresh and HARMONIE_Refresh.bump then pcall(HARMONIE_Refresh.bump, "TWA", "re-grade sync") end
        if RG.onSync then pcall(RG.onSync, weapon, args) end
    end)
end
