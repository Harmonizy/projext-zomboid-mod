--============================================================================
-- HARMONIE_TheWayToAttack 1.8.19 -- admin weapon debug operations (shared)
--
-- Owner 2026-12-17: "a TWA debug on the right-click of the mod's weapons,
-- for admins: adjust things and try gems in to test". The right-click is in
-- client/HARMONIE_TWA_DebugMenu.lua; the operations run where the item is
-- real (single player here; MP on the server, which checks the sender with
-- TWAWeaponDebug.isAllowed -- staff role / -debug, sandbox AllowWeaponDebug)
-- and then tells the owner's client to do the same to its copy.
--   grade {g}           TWA_Grade (sockets follow the grade; gems in sockets
--                       the new grade lacks are dropped -- test gems)
--   quality {w}         TWA_Quality
--   craft               make a found / spawned weapon "crafted": grade S,
--                       quality Excellent, crafted by the admin
--   gem {key, t, st}    a test gem straight into a socket (no item needed,
--                       the one-of-each-type rule is not checked)
--   clearGems           every socket emptied (test gems vanish)
--   fillPure            every socket a different gem at Pure
--   repair              condition, head condition and sharpness full
--============================================================================

require "HARMONIE_TWA_WeaponDebug"
TWADebugOps = TWADebugOps or {}
local D = TWADebugOps
local MODULE = "HARMONIE_TWA"

local function G() return TWAGemSocket end
local function gemTypes()
    local out = {}
    local pool = TWARecipeData and TWARecipeData.GemRoll
    if pool then
        if pool.diamond then out[#out + 1] = pool.diamond end
        for _, t in ipairs(pool.gems or {}) do out[#out + 1] = t end
    end
    return out
end
D.gemTypes = gemTypes
D.GRADES = { "S", "A", "B", "C", "D", "E", "F" }
D.WORDS = { "Excellent", "Good", "Bad" }

-- is this one of the mod's weapons? (its module, a grade, or recipe stats)
function D.isOurWeapon(item)
    if not item or not item.getFullType then return false end
    local okI, isW = pcall(function() return instanceof(item, "HandWeapon") end)
    if not okI or not isW then return false end
    local ft = item:getFullType()
    if ft:find("^HARMONIE_TheWayToAttack%.") then return true end
    if item:getModData().TWA_Grade then return true end
    return TWARecipeData and TWARecipeData.Stats and TWARecipeData.Stats[ft] ~= nil or false
end

local function after(item)
    local g = G()
    if g and g.applyKeepingCondition then pcall(g.applyKeepingCondition, item)
    elseif g and g.applyDamage then pcall(g.applyDamage, item) end
    if TWAGemProcs and TWAGemProcs.serverMaxHit then pcall(TWAGemProcs.serverMaxHit, item) end
end

-- run one operation on `item`; returns true when it changed something
function D.apply(player, item, args)
    local op = tostring(args.op or "")
    local md = item:getModData()
    local g = G()
    if TWAWeaponState then pcall(TWAWeaponState.ensure, item) end -- 1.8.23
    if op == "grade" then
        local gr = tostring(args.g or "")
        if not (g and g.SLOTS_BY_GRADE[gr]) then return false end
        md.TWA_Grade = gr
        md.TWA_Quality = md.TWA_Quality or "Good"
        if md.TWA_Gems then
            local n = g.SLOTS_BY_GRADE[gr] or 0
            for k in pairs(md.TWA_Gems) do
                local i = tonumber(k)
                if (i and i > n) or (k == "sp" and gr ~= g.SPECIAL_GRADE) or (k == "spState" and gr ~= g.SPECIAL_GRADE) then md.TWA_Gems[k] = nil end
            end
        end
    elseif op == "quality" then
        local w = tostring(args.w or "")
        if w ~= "Excellent" and w ~= "Good" and w ~= "Bad" then return false end
        md.TWA_Quality = w
    elseif op == "craft" then
        md.TWA_Grade = md.TWA_Grade or "S"
        md.TWA_Quality = md.TWA_Quality or "Excellent"
        md.TWA_CraftedBy = md.TWA_CraftedBy or (TWALogName and TWALogName(player) or "admin")
        md.TWA_Incomplete = nil
    elseif op == "gem" then
        if not g then return false end
        local key, t, st = tostring(args.key or ""), tostring(args.t or ""), tostring(args.st or "Raw")
        if not g.canUse(item) or not g.validKey(item, key) or not g.isGem(t) or not g.STEP[st] then return false end
        md.TWA_Gems = md.TWA_Gems or {}
        md.TWA_Gems[key] = g.pack(t, st)
        if key == "sp" then md.TWA_Gems.spState = nil end
    elseif op == "clearGems" then
        md.TWA_Gems = nil
    elseif op == "fillPure" then
        if not (g and g.canUse(item)) then return false end
        local types = gemTypes()
        md.TWA_Gems = {}
        local k = 1
        for i = 1, g.slotCount(item) do
            if types[k] then md.TWA_Gems[tostring(i)] = g.pack(types[k], "Pure"); k = k + 1 end
        end
        if g.hasSpecial(item) and types[k] then md.TWA_Gems.sp = g.pack(types[k], "Pure") end
    elseif op == "repair" then
        if item.getConditionMax and item.setCondition then item:setCondition(item:getConditionMax()) end
        if g and g.hasHead and g.hasHead(item) and item.setHeadCondition then item:setHeadCondition(item:getHeadConditionMax()) end
        if item.getMaxSharpness and item.setSharpness then pcall(function() item:setSharpness(item:getMaxSharpness()) end)
        elseif item.setSharpness then pcall(function() item:setSharpness(1) end) end
    else
        return false
    end
    after(item)
    return true
end

-- client entry point
function D.request(player, item, args)
    if not TWAWeaponDebug.isAllowed(player) then TWALog("Debug", "TWA debug %s by %s REFUSED: not allowed", tostring(args.op), TWALogName(player)); return end
    args.id = item:getID()
    TWALog("Debug", "TWA debug %s on %s by %s", tostring(args.op), TWALogType(item), TWALogName(player))
    if isClient() then
        sendClientCommand(player, MODULE, "debugTWA", args)
    else
        D.apply(player, item, args)
        if TWACraftUI and TWACraftUI.lookAgain then pcall(TWACraftUI.lookAgain, "debug") end
    end
end

if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= MODULE or command ~= "debugTWA" or not player or type(args) ~= "table" then return end
        if not TWAWeaponDebug.isAllowed(player) then TWALog("Debug", "TWA debug from %s REJECTED: not staff / option off", TWALogName(player)); return end
        local item = TWAWeaponDebug.findById(player, args.id)
        if not item then TWALog("Debug", "TWA debug from %s: item %s not found", TWALogName(player), tostring(args.id)); return end
        local ok = D.apply(player, item, args)
        TWALog("Debug", "TWA debug %s from %s on %s: %s", tostring(args.op), TWALogName(player), TWALogType(item), ok and "done" or "nothing to do")
        if ok and sendServerCommand then sendServerCommand(player, MODULE, "debugTWA", args) end
        if ok and TWAWeaponState then TWAWeaponState.push(player, { item }) end -- 1.8.23: the real condition / head / sharpness
    end)
end
if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= MODULE or command ~= "debugTWA" or type(args) ~= "table" then return end
        local p = getPlayer and getPlayer()
        local item = p and TWAWeaponDebug.findById(p, args.id)
        if item then D.apply(p, item, args) end
        TWALog("Debug", "TWA debug %s confirmed by the server%s", tostring(args.op), item and "" or " (item not here)")
        if TWACraftUI and TWACraftUI.lookAgain then pcall(TWACraftUI.lookAgain, "debug") end
    end)
end
return D
