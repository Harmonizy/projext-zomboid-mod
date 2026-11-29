--[[
    HARMONIE - The Way To Attack: re-grade a crafted weapon (TWA 1.7.0).

    Owner 2026-11-29: "a re-grade costs 5 of the bar the item is made with;
    an item without one uses the Epic bar".

      * Weapon: a finished TWA weapon with a grade (TWAGemSocket.canUse).
      * Cost: RG.COST (5) of its recipe's bar (TWARecipeData base2, a
        TWA_MaterialBar_*); a weapon no recipe makes with a bar -> RG.FALLBACK
        (the Epic bar). Bookmarked (in-craft) bars are never taken.
      * Roll: TWACraftState.rollGrade(md.TWA_Quality) -- the same quality pool
        and sandbox odds as Finish, so the new grade can be higher, the same
        or lower.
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

RG.COST = 5
RG.FALLBACK = "HARMONIE_TheWayToAttack.TWA_MaterialBar_Epic"
local MODULE = "HARMONIE_TWA"

local function log(fmt, ...) if TWALog then TWALog("Regrade", fmt, ...) end end

-- weapon full type -> the bar its recipe uses (first recipe that makes it)
local barIndex
local function buildIndex()
    barIndex = {}
    for _, r in ipairs(TWARecipeData and TWARecipeData.List or {}) do
        if r.result and r.base2 and not barIndex[r.result] and tostring(r.base2):find("TWA_MaterialBar_", 1, true) then
            barIndex[r.result] = r.base2
        end
    end
end
function RG.barFor(weapon)
    if not weapon then return RG.FALLBACK end
    if not barIndex then buildIndex() end
    local ok, ft = pcall(function() return weapon:getFullType() end)
    return (ok and barIndex[ft]) or RG.FALLBACK
end
function RG.recipeFor(weapon)
    local ok, ft = pcall(function() return weapon:getFullType() end)
    if not ok then return nil end
    for _, r in ipairs(TWARecipeData and TWARecipeData.List or {}) do
        if r.result == ft then return r end
    end
    return nil
end

local function freeBar(it)
    return not (TWACraftState and TWACraftState.isBookmarked and TWACraftState.isBookmarked(it))
end
function RG.barCount(player, bar)
    if not player or not bar then return 0 end
    return TWASources.get(player):countEval(bar, freeBar) or 0
end

-- can this player re-grade this weapon now? -> ok, why, bar, have
function RG.check(player, weapon)
    if not weapon or not G.canUse(weapon) then return false, "notCrafted" end
    local bar = RG.barFor(weapon)
    local have = RG.barCount(player, bar)
    if have < RG.COST then return false, "noBars", bar, have end
    return true, nil, bar, have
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
    local ok, why, bar, have = RG.check(player, weapon)
    if not ok then
        log("%s: re-grade of %s REFUSED (%s, %s %d / %d)", TWALogName(player), TWALogType(weapon), tostring(why), tostring(bar), have or 0, RG.COST)
        return nil, why
    end
    local src = TWASources.get(player)
    local taken = {}
    for _ = 1, RG.COST do
        local it = src:getFirstTypeEvalRecurse(bar, function(x) return freeBar(x) and not taken[x] end)
        if not it then break end
        taken[it] = true
        if not TWASources.remove(it, player:getInventory()) then break end
        taken[#taken + 1] = it
    end
    if #taken < RG.COST then
        -- should not happen (counted first): give back what was taken
        for _ = 1, #taken do
            local back = player:getInventory():AddItem(bar)
            if back and isServer() and sendAddItemToContainer then sendAddItemToContainer(player:getInventory(), back) end
        end
        log("%s: re-grade of %s FAILED -- could take only %d of %d %s (given back)", TWALogName(player), TWALogType(weapon), #taken, RG.COST, tostring(bar))
        return nil, "noBars"
    end
    local md = weapon:getModData()
    local old = md.TWA_Grade
    local word = md.TWA_Quality or (TWACraftState and TWACraftState.LEGACY_WORD) or "Good"
    md.TWA_Grade = TWACraftState.rollGrade(word)
    md.TWA_Regrades = (tonumber(md.TWA_Regrades) or 0) + 1
    if token and token ~= "" then md.TWA_CraftToken = token end
    local back = ejectGems(player, weapon)
    if G.applyDamage then pcall(G.applyDamage, weapon) end
    log("%s re-graded %s: %s -> %s (quality %s, %d x %s, %d gem(s) given back, re-grade #%d)", TWALogName(player), TWALogType(weapon),
        tostring(old), tostring(md.TWA_Grade), tostring(word), RG.COST, tostring(bar), back, md.TWA_Regrades)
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
