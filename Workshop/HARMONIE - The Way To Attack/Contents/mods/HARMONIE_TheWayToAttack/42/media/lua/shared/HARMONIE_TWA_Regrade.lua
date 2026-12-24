--[[
    HARMONIE - The Way To Attack: re-grade a crafted weapon (TWA 1.7.0 - 1.7.4).

    Owner 2026-11-30 (1.7.4, replaces 1.7.2's one-ore table): the cost goes
    by the weapon's TIER and may take two ores --
        Junk / Common  Elunium 1
        Uncommon       Elunium 5
        Rare           Elunium 7
        Epic           Elunium 10 + Oridecon 5
        Elite          Oridecon 10
        Legendary      Oridecon 10 + Bradium 5   (Prototype the same)
      TWA 1.7.7: these are the DEFAULTS; each tier / ore is a sandbox option
      Regrade<Tier><Ore> (page "TWA 4. Re-grade cost"), read by RG.costFor.
      * Tier: TWARecipeData.Stats[result].tier (the baked recipe tier, 1..8);
        a weapon without one -> the tier of its recipe's bar, else Rare
        (logged once per type).
      * Weapon: a finished TWA weapon with a grade (TWAGemSocket.canUse).
        Ores counted in the inventory, bags and the room's boxes
        (TWASources); bookmarked (in-craft) ones are never taken. Nothing is
        taken unless EVERY ore of the cost is there.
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
-- tier number (TierTooltip TIER_NAMES) -> list of { item, qty } (empty = free)
RG.COST_BY_TIER = {
    [1] = { { ELU, 1 } }, [2] = { { ELU, 1 } }, [3] = { { ELU, 5 } }, [4] = { { ELU, 7 } },
    [5] = { { ELU, 10 }, { ORI, 5 } }, [6] = { { ORI, 10 } },
    [7] = { { ORI, 10 }, { BRA, 5 } }, [8] = { { ORI, 10 }, { BRA, 5 } },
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

-- TWA 1.7.7 (owner 2026-12-03: "sandbox settings for what the re-grade
-- uses"): per tier and ore, sandbox Regrade<Tier><Ore> (0..100, 0 = not
-- needed, all 0 = free; page "TWA 4. Re-grade cost", tools/gen_sandbox.py).
-- COST_BY_TIER above is the built-in table = the defaults, used when an
-- option has no value.
RG.TIER_KEY = { "Junk", "Common", "Uncommon", "Rare", "Epic", "Elite", "Legendary", "Prototype" }
RG.ORE_KEY = { { ELU, "Elunium" }, { ORI, "Oridecon" }, { BRA, "Bradium" } }
local function builtinQty(t, item)
    for _, c in ipairs(RG.COST_BY_TIER[t] or {}) do
        if c[1] == item then return c[2] or 0 end
    end
    return 0
end
function RG.sandboxKey(t, oreName)
    local tn = RG.TIER_KEY[t]
    return tn and ("Regrade" .. tn .. oreName) or nil
end
-- -> list of { item, qty } (empty = free), tier
function RG.costFor(weapon)
    local t = RG.tierFor(weapon)
    if not RG.COST_BY_TIER[t] then t = RG.FALLBACK_TIER end
    local sv = SandboxVars and SandboxVars.HARMONIE_TheWayToAttack
    local list, changed = {}, false
    for _, o in ipairs(RG.ORE_KEY) do
        local key = RG.sandboxKey(t, o[2])
        local def = builtinQty(t, o[1])
        local q = key and sv and tonumber(sv[key])
        if q == nil then q = def end
        q = math.max(0, math.floor(q))
        if q ~= def then changed = true end
        if q > 0 then list[#list + 1] = { o[1], q } end
    end
    if changed then
        local parts = {}
        for _, c in ipairs(list) do parts[#parts + 1] = tostring(c[2]) .. " " .. tostring(c[1]):match("[^_]+$") end
        logOnce("sandbox:" .. t .. ":" .. table.concat(parts, ","), "tier %d (%s) cost from the sandbox: %s",
            t, tostring(RG.TIER_KEY[t]), #parts > 0 and table.concat(parts, " + ") or "free")
    end
    return list, t
end

local function freeItem(it)
    return not (TWACraftState and TWACraftState.isBookmarked and TWACraftState.isBookmarked(it))
end
function RG.itemCount(player, item)
    if not player or not item then return 0 end
    return TWASources.get(player):countEval(item, freeItem) or 0
end

-- can this player re-grade this weapon now?
-- -> ok, why, rows ({ item, qty, have } per ore), tier
function RG.check(player, weapon)
    if not weapon or not G.canUse(weapon) then return false, "notCrafted", {} end
    local cost, tier = RG.costFor(weapon)
    local rows, ok = {}, true
    for _, c in ipairs(cost) do
        local have = RG.itemCount(player, c[1])
        rows[#rows + 1] = { item = c[1], qty = c[2], have = have }
        if have < c[2] then ok = false end
    end
    return ok, (not ok) and "noItems" or nil, rows, tier
end
local function rowsText(rows)
    local t = {}
    for _, r in ipairs(rows or {}) do t[#t + 1] = string.format("%s %d/%d", tostring(r.item), r.have or 0, r.qty or 0) end
    return #t > 0 and table.concat(t, ", ") or "free"
end
RG.rowsText = rowsText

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
    local ok, why, rows, tier = RG.check(player, weapon)
    if not ok then
        log("%s: re-grade of %s REFUSED (%s, %s)", TWALogName(player), TWALogType(weapon), tostring(why), rowsText(rows))
        return nil, why
    end
    local src = TWASources.get(player)
    local taken = {}   -- { item, n } per row
    local short = nil
    for _, r in ipairs(rows) do
        local got = {}
        local n = 0
        for _ = 1, r.qty do
            local it = src:getFirstTypeEvalRecurse(r.item, function(x) return freeItem(x) and not got[x] end)
            if not it then break end
            got[it] = true
            if not TWASources.remove(it, player:getInventory()) then break end
            n = n + 1
        end
        taken[#taken + 1] = { r.item, n }
        if n < r.qty then short = r.item; break end
    end
    if short then
        -- should not happen (counted first): give back everything taken
        for _, t in ipairs(taken) do
            for _ = 1, t[2] do
                local back = player:getInventory():AddItem(t[1])
                if back and isServer() and sendAddItemToContainer then sendAddItemToContainer(player:getInventory(), back) end
            end
        end
        log("%s: re-grade of %s FAILED -- could not take all of %s (everything given back)", TWALogName(player), TWALogType(weapon), tostring(short))
        return nil, "noItems"
    end
    if TWAWeaponState then pcall(TWAWeaponState.ensure, weapon) end -- 1.8.23
    local md = weapon:getModData()
    local old = md.TWA_Grade
    local word = md.TWA_Quality or (TWACraftState and TWACraftState.LEGACY_WORD) or "Good"
    -- 1.8.18 mastery (Blacksmith above 5): maybe a second roll, the better kept
    local lvl = TWACraftState.masteryLevel and TWACraftState.masteryLevel(player, { Blacksmith = true }) or 0
    md.TWA_Grade = TWACraftState.rollGradeMastery and TWACraftState.rollGradeMastery(word, lvl, TWALogName(player)) or TWACraftState.rollGrade(word)
    md.TWA_Regrades = (tonumber(md.TWA_Regrades) or 0) + 1
    if token and token ~= "" then md.TWA_CraftToken = token end
    local back = ejectGems(player, weapon)
    if G.applyDamage then pcall(G.applyDamage, weapon) end
    log("%s re-graded %s (tier %s): %s -> %s (quality %s, cost %s, %d gem(s) given back, re-grade #%d)", TWALogName(player), TWALogType(weapon),
        tostring(tier), tostring(old), tostring(md.TWA_Grade), tostring(word), rowsText(rows), back, md.TWA_Regrades)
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
            if grade and TWAWeaponState then TWAWeaponState.push(player, { weapon }) end -- 1.8.23: a Diamond may have left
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
