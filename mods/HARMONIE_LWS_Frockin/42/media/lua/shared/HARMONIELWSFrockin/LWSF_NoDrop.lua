--[[
    HARMONIE - LWS: Frockin -- nothing of Frockin Splendor turns up in the
    world (owner 2026-12-05: its clothes are gacha fashion, like Tomb's).

    A Frockin volume puts its items in the world four ways; all are taken
    out here (every item type of every volume is in LWSF.TYPE, LWSF_Data):
      * loot: FrockinSplendor6_GeneralBatchInjections.lua and
        _LootboxBatchInjections.lua add rows to ProceduralDistributions
        lists (Frockin Backstage!'s BatchRuleInjection) -- some named
        "Base.X", some only "X" -- and _LootboxDefinitions.lua puts the
        loot of its clothes boxes / suit bags into Distributions[1]. On
        OnPostDistributionMerge (server / SP: loot is rolled where the world
        lives) every distribution table is walked: a row of a Frockin item
        goes, and a Frockin box's own loot table goes too;
      * zombies: _ZombiesZoneDefinition.lua adds the outfits FrknSpldr* (the
        volume's clothing.xml, LWSF.OUTFITS) to the zones -> removed from
        ZombiesZoneDefinition at game boot / server start;
      * zombie underwear: FS6_UnderwearDefinition.lua adds UnderwearCombo_*
        made of Frockin underwear -> every combo naming a Frockin item is
        removed from UnderwearDefinition at game boot / server start;
      * belt and braces: a zombie that still dies wearing or carrying a
        Frockin item (an old save, another mod's outfit) loses it before its
        corpse is made (server / SP).
    Every pass logs what it removed.
]]--

require "HARMONIELWSFrockin/LWSF_Data"

LWSF = LWSF or {}

local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
local function log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    print("[HARMONIE_LWS][Frockin][" .. side() .. "] " .. (ok and msg or tostring(fmt)))
end
LWSF.log = log

-- "Base.X", "X" -> is it an item of a Frockin volume?
local function isFrockin(name)
    if type(name) ~= "string" or not LWSF.TYPE then return false end
    local short = name:match("^Base%.(.+)$") or name
    if short:find(".", 1, true) then return false end
    return LWSF.TYPE[short] == true
end
LWSF.isFrockin = isFrockin

local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-- ------------------------------------------------------------ loot
-- items = { name, weight, name, weight, ... }
local function cleanItems(items, counts)
    if type(items) ~= "table" then return 0 end
    local out, removed, i = {}, 0, 1
    while items[i] ~= nil do
        local name, weight = items[i], items[i + 1]
        if isFrockin(name) then
            removed = removed + 1
            counts[name] = (counts[name] or 0) + 1
        else
            out[#out + 1] = name
            out[#out + 1] = weight
        end
        i = i + 2
    end
    if removed > 0 then
        for k = #items, 1, -1 do items[k] = nil end
        for k = 1, #out do items[k] = out[k] end
    end
    return removed
end

local function walk(t, counts, boxes, seen)
    if type(t) ~= "table" or seen[t] then return 0 end
    seen[t] = true
    local n, drop = 0, {}
    for k, v in pairs(t) do
        if k == "items" then
            n = n + cleanItems(v, counts)
        elseif type(k) == "string" and type(v) == "table" and isFrockin(k) then
            -- the loot table of a Frockin box / bag itself (LootboxDefinitions)
            drop[#drop + 1] = k
        elseif type(v) == "table" then
            n = n + walk(v, counts, boxes, seen)
        end
    end
    for _, k in ipairs(drop) do t[k] = nil; boxes[#boxes + 1] = k end
    return n
end

function LWSF.removeLoot(when)
    local counts, boxes, total, seen, parts = {}, {}, 0, {}, {}
    local tables = {
        { "ProceduralDistributions", ProceduralDistributions and ProceduralDistributions.list },
        { "SuburbsDistributions", SuburbsDistributions },
        { "VehicleDistributions", VehicleDistributions },
        { "Distributions", Distributions },
    }
    for _, e in ipairs(tables) do
        local ok, n = pcall(walk, e[2], counts, boxes, seen)
        if not ok then
            log("%s: could not clean %s: %s", when, e[1], tostring(n))
        elseif e[2] then
            total = total + n
            parts[#parts + 1] = e[1] .. " " .. n
        end
    end
    log("%s: removed %d loot rows of %d Frockin items (%s) and %d Frockin box loot tables%s", when, total, count(counts),
        table.concat(parts, ", "), #boxes, #boxes > 0 and (" (" .. table.concat(boxes, ", ") .. ")") or "")
    return total
end

-- ------------------------------------------------------------ zombie outfits
local function isOutfit(name)
    return type(name) == "string" and LWSF.OUTFIT and LWSF.OUTFIT[name] == true
end

function LWSF.removeOutfits(when)
    local Z = ZombiesZoneDefinition
    if type(Z) ~= "table" then log("%s: no ZombiesZoneDefinition -- zombie outfits not checked", when); return 0 end
    local removed, zones = 0, 0
    for _, zone in pairs(Z) do
        if type(zone) == "table" then
            local keep, hit = {}, false
            for i = 1, #zone do
                local e = zone[i]
                if type(e) == "table" and isOutfit(e.name) then
                    removed, hit = removed + 1, true
                else
                    keep[#keep + 1] = e
                end
            end
            if hit then
                zones = zones + 1
                for k = #zone, 1, -1 do zone[k] = nil end
                for k = 1, #keep do zone[k] = keep[k] end
            end
            -- some zones keep outfits by name too
            local named = {}
            for k in pairs(zone) do
                if isOutfit(k) then named[#named + 1] = k end
            end
            for _, k in ipairs(named) do zone[k] = nil; removed = removed + 1 end
        end
    end
    log("%s: removed %d Frockin zombie outfits from %d zones", when, removed, zones)
    return removed
end

-- ------------------------------------------------------------ zombie underwear
-- a combo = { chanceToSpawn, gender, top = { { name = ..., chance = ... } }, bottom = "...", ... }
local function namesFrockin(v, depth)
    if depth > 3 then return false end
    if type(v) == "string" then return isFrockin(v) end
    if type(v) ~= "table" then return false end
    for _, x in pairs(v) do
        if namesFrockin(x, depth + 1) then return true end
    end
    return false
end

function LWSF.removeUnderwear(when)
    local U = UnderwearDefinition
    if type(U) ~= "table" then log("%s: no UnderwearDefinition -- zombie underwear not checked", when); return 0 end
    local gone = {}
    for k, v in pairs(U) do
        if type(v) == "table" and namesFrockin(v, 0) then gone[#gone + 1] = k end
    end
    for _, k in ipairs(gone) do U[k] = nil end
    log("%s: removed %d zombie underwear sets made of Frockin items", when, #gone)
    return #gone
end

-- ------------------------------------------------------------ a zombie dies
function LWSF.onZombieDead(zombie)
    if isClient and isClient() then return end
    if not zombie then return end
    local visuals, items = 0, 0
    pcall(function()
        local vis = zombie:getItemVisuals()
        local gone = {}
        for i = 0, vis:size() - 1 do
            local v = vis:get(i)
            local t = v and v.getItemType and v:getItemType()
            if t and isFrockin(tostring(t)) then gone[#gone + 1] = v end
        end
        for _, v in ipairs(gone) do vis:remove(v); visuals = visuals + 1 end
    end)
    pcall(function()
        local inv = zombie:getInventory()
        local its, gone = inv:getItems(), {}
        for i = 0, its:size() - 1 do
            local it = its:get(i)
            local ok, t = pcall(function() return it:getFullType() end)
            if ok and isFrockin(tostring(t)) then gone[#gone + 1] = it end
        end
        for _, it in ipairs(gone) do pcall(function() inv:Remove(it) end); items = items + 1 end
    end)
    if visuals > 0 or items > 0 then
        log("a zombie died with Frockin items: %d clothes and %d items removed (not world loot)", visuals, items)
    end
end

local function boot(when)
    local ok, err = pcall(LWSF.removeOutfits, when)
    if not ok then log("%s: removing zombie outfits FAILED: %s", when, tostring(err)) end
    ok, err = pcall(LWSF.removeUnderwear, when)
    if not ok then log("%s: removing zombie underwear FAILED: %s", when, tostring(err)) end
end

if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() boot("OnGameBoot") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() boot("OnServerStarted") end) end
    if Events.OnPostDistributionMerge then
        Events.OnPostDistributionMerge.Add(function() LWSF.removeLoot("OnPostDistributionMerge") end)
    else
        log("OnPostDistributionMerge not available -- loot cleaned at game boot")
        if Events.OnGameBoot then Events.OnGameBoot.Add(function() LWSF.removeLoot("OnGameBoot") end) end
    end
    if Events.OnZombieDead then Events.OnZombieDead.Add(LWSF.onZombieDead) end
end
