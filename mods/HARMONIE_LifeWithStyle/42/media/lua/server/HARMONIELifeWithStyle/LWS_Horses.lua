--[[
    HARMONIE - Life With Style : horse pets (server; single player too)

    LWS 1.3.0 (owner 2026-12-04): rideable horses as pets -- 16 coats, and the
    foals as their own kind (not rideable) -- made as an ADD-ON of "Horse Mod"
    (Workshop 3661336777, by the Horse Team). Its licence allows add-ons that
    need the unmodified mod and ship none of its files, so a horse pet is a REAL
    Horse Mod animal (stallion = rideable adult, filly = foal) and Horse Mod does
    the riding, the gear and the animations. Nothing of Horse Mod is copied;
    its modules are read at run time, only when it is there.

    Here (LWS_Pets.lua calls these):
      * H.available()      Horse Mod's animal types are defined
      * H.ridden(animal)   someone is riding it (Horse Mod's Mounts)
      * H.packGear(...)    before a horse pet goes away: its gear (saddle,
                           reins...) is remembered on the pet (o.pets[uid].gear)
                           and comes back on it next time (H.applyGear); a
                           saddlebag (a container) goes back to the owner WITH
                           what is in it -- when the owner is not online it
                           stays where the horse stood (Horse Mod keeps the
                           bag's contents in a world item there; logged)
      * "real horses must not spawn on the server" (owner): Horse Mod's ranch
        zones are emptied before they are made, and every horse that is not an
        out pet is deleted by LWS's sweep (LWS.isPetAnimal counts every horse).
]]--

require "HARMONIELifeWithStyle/LWS_Core"

LWS.Horses = LWS.Horses or {}
local H = LWS.Horses
local log = function(...) LWS.log("Horses", ...) end

H.MOD_ID = "Horse"   -- Horse Mod's mod.info id

-- is Horse Mod switched on (its id, with or without the B42 "\" in front)?
function H.modOn()
    local ok, list = pcall(getActivatedMods)
    if not ok or not list then return false end
    for i = 0, list:size() - 1 do
        local id = tostring(list:get(i)):gsub("^\\", "")
        if id == H.MOD_ID then return true end
    end
    return false
end

-- its animal types are defined (OnGameBoot)
function H.available()
    return AnimalDefinitions ~= nil and AnimalDefinitions.animals ~= nil
        and AnimalDefinitions.animals["stallion"] ~= nil and AnimalDefinitions.animals["filly"] ~= nil
end

local mods = {}
local function hm(name)
    if mods[name] == nil then
        mods[name] = false
        if H.modOn() then
            local ok, m = pcall(require, name)
            if ok and type(m) == "table" then mods[name] = m
            else LWS.logOnce("hm:" .. name, "Horses", "Horse Mod module %s could not be read (%s)", name, tostring(m)) end
        end
    end
    return mods[name] or nil
end
H.module = hm

-- ------------------------------------------------------------- riding
function H.ridden(animal)
    local M = hm("HorseMod/Mounts")
    if not M or not M.hasRider then return false end
    local ok, r = pcall(M.hasRider, animal)
    return ok and r == true
end

function H.rider(animal)
    local M = hm("HorseMod/Mounts")
    if not M or not M.getRider then return nil end
    local ok, r = pcall(M.getRider, animal)
    return ok and r or nil
end

-- ------------------------------------------------------------- gear
local function slotsOf(animal)
    local A, HMD = hm("HorseMod/attachments/Attachments"), hm("HorseMod/HorseModData")
    if not (A and HMD and A.ATTACHMENTS_MOD_DATA) then return nil end
    local ok, md = pcall(HMD.get, animal, A.ATTACHMENTS_MOD_DATA)
    return ok and md and md.bySlot or nil
end

local function isMane(slot)
    local AD = hm("HorseMod/attachments/AttachmentData")
    return AD and AD.maneSlots and AD.maneSlots[slot] ~= nil
end

local function defOf(fullType, slot)
    local A = hm("HorseMod/attachments/Attachments")
    if not (A and A.getAttachmentDefinition) then return nil end
    local ok, d = pcall(A.getAttachmentDefinition, fullType, slot)
    return ok and d or nil
end

-- 1.5.11: what the horse wears now, read only: gear { [slot] = fullType }
-- (no container, no mane), number of pieces, saddlebags { {slot, type} };
-- nil when Horse Mod has not made its gear table yet
function H.readGear(animal)
    local bySlot = slotsOf(animal)
    if not bySlot then return nil end
    local gear, n, bags = {}, 0, {}
    for slot, fullType in pairs(bySlot) do
        if fullType and not isMane(slot) then
            local def = defOf(fullType, slot)
            if def and def.containerBehavior then
                bags[#bags + 1] = { slot = slot, type = fullType }
            elseif def and not def.hidden then
                gear[slot] = fullType
                n = n + 1
            end
        end
    end
    return gear, n, bags
end

-- the same gear? (both { [slot] = fullType })
function H.sameGear(a, b)
    a, b = a or {}, b or {}
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end

-- Before the animal goes: remember its gear, give the saddlebags back.
-- -> { [slot] = fullType } (never a container, never a mane)
function H.packGear(animal, owner, piece)
    local bySlot = slotsOf(animal)
    if not bySlot then return nil end
    local gear, n = {}, 0
    local AM = hm("HorseMod/attachments/AttachmentManager")
    local bags = {}
    for slot, fullType in pairs(bySlot) do
        if fullType and not isMane(slot) then
            local def = defOf(fullType, slot)
            if def and def.containerBehavior then
                bags[#bags + 1] = { slot = slot, type = fullType }
            elseif def and not def.hidden then
                gear[slot] = fullType
                n = n + 1
            end
        end
    end
    for _, b in ipairs(bags) do
        if owner and AM and AM.unequipAttachment then
            local ok, err = pcall(AM.unequipAttachment, animal, b.slot, owner)
            log("%s: saddlebag %s (%s) %s", tostring(piece), tostring(b.type), tostring(b.slot),
                ok and ("given back to " .. LWS.name(owner) .. " with what was in it") or ("could NOT be given back: " .. tostring(err)))
        else
            log("%s: saddlebag %s left where the horse stood (%d,%d,%d) -- its owner is not online",
                tostring(piece), tostring(b.type), math.floor(animal:getX()), math.floor(animal:getY()), math.floor(animal:getZ()))
        end
    end
    if n > 0 then log("%s: gear remembered (%d piece(s))", tostring(piece), n) end
    return gear
end

-- 1.5.10 (owner 2026-12-14: "the saddle is gone when the horse comes out /
-- when it is put away / when I saddle it indoors"). Horse Mod makes a horse's
-- gear table (modData horsemod.attachments.bySlot) only when ITS scan has
-- found the horse (HorseManager.retrieveNewHorses looks at one animal in 8 a
-- tick, then HorseModData.initialize). 1.3.0 - 1.5.9 put the remembered gear
-- back at the pet's first step -- often before that: setAttachedItem threw
-- on the missing table (pcall'd: "could NOT go back on"), the gear was not on
-- the horse, and the next put-away remembered an EMPTY gear list over the
-- saved one. Horses indoors are brought to the owner again and again (stuck,
-- another floor), so it happened there most.
-- Now: H.ready(animal) = Horse Mod has made that table; the gear waits until
-- then (P.horseTick keeps it pending), what does not go on stays pending, and
-- a put-away before it went on keeps the remembered list (P.despawn).
function H.ready(animal)
    return slotsOf(animal) ~= nil
end

-- A new animal of the pet: its remembered gear back on.
-- -> pieces put on, the pieces still to do ({ [slot] = fullType } or nil)
function H.applyGear(animal, gear, piece)
    local AM = hm("HorseMod/attachments/AttachmentManager")
    if not (AM and AM.setAttachedItem and gear) then return 0, gear end
    if not H.ready(animal) then return 0, gear end
    local n, left = 0, nil
    local bySlot = slotsOf(animal) or {}
    for slot, fullType in pairs(gear) do
        if bySlot[slot] == fullType then
            n = n + 1   -- already on (a retry after a partial run)
        else
            local item = instanceItem and instanceItem(fullType)
            if item then
                local ok, err = pcall(AM.setAttachedItem, animal, slot, item)
                if ok then n = n + 1
                else
                    left = left or {}
                    left[slot] = fullType
                    LWS.logOnce("gearfail:" .. tostring(piece) .. ":" .. tostring(slot), "Horses", "%s: gear %s could NOT go back on yet: %s", tostring(piece), tostring(fullType), tostring(err))
                end
            else
                log("%s: gear %s no longer exists -- dropped from the pet", tostring(piece), tostring(fullType))
            end
        end
    end
    if n > 0 then log("%s: gear back on (%d piece(s))", tostring(piece), n) end
    return n, left
end

-- gear that would not go on after many tries: given to the owner instead of lost
function H.giveBackGear(gear, owner, animal, piece)
    local AM = hm("HorseMod/attachments/AttachmentManager")
    for slot, fullType in pairs(gear or {}) do
        local item = instanceItem and instanceItem(fullType)
        if item then
            local ok = AM and AM.giveBackToPlayerOrDrop and pcall(AM.giveBackToPlayerOrDrop, owner, animal, item)
            if not ok and owner then pcall(function() owner:getInventory():AddItem(item); if sendAddItemToContainer then sendAddItemToContainer(owner:getInventory(), item) end end) end
            log("%s: gear %s (%s) did not go back on -- given to %s", tostring(piece), tostring(fullType), tostring(slot), owner and LWS.name(owner) or "the ground")
        end
    end
end

-- ------------------------------------------------------------- no wild horses
H.RANCH = { "horsesmall", "horsemedium", "horselarge" }
function H.noWildSpawns(why)
    if not H.modOn() then return end
    local zones = 0
    local HZ = hm("HorseMod/HorseZones")
    if HZ and type(HZ.zones) == "table" then
        zones = #HZ.zones
        for i = #HZ.zones, 1, -1 do HZ.zones[i] = nil end
    end
    local types = 0
    if RanchZoneDefinitions and RanchZoneDefinitions.type then
        for _, t in ipairs(H.RANCH) do
            local d = RanchZoneDefinitions.type[t]
            if d then d.chance = 0; types = types + 1 end
        end
    end
    LWS.logOnce("nowild:" .. tostring(why), "Horses", "real horses do not spawn (%s): %d Horse Mod zone(s) removed, %d ranch type(s) at chance 0",
        tostring(why), zones, types)
end

-- ------------------------------------------------------------- calm horses
-- 1.5.6 (owner 2026-12-10: "the horse will not let me ride it when a zombie is
-- near"): Horse Mod gives its horses the game's own flee-from-zombies (the
-- animal definition's fleeZombies), so a horse ran off on its own whenever a
-- zombie came near -- Horse Mod then refuses to mount a running horse and the
-- walk to it never ends. Every horse here is a pet (wild ones are deleted), and
-- the pets' own fear (LWS_Pets P.fearTick) already decides when one runs; so
-- the game's flee is switched off for Horse Mod's horse types. Done at load and
-- again at boot (the game reads the definitions when the world starts).
H.HORSE_TYPES = { "stallion", "mare", "filly" }
function H.noFlee(why)
    if not (AnimalDefinitions and AnimalDefinitions.animals) then return 0 end
    local n, was = 0, {}
    for _, t in ipairs(H.HORSE_TYPES) do
        local d = AnimalDefinitions.animals[t]
        if type(d) == "table" and d.fleeZombies ~= false then
            was[#was + 1] = t .. "=" .. tostring(d.fleeZombies)
            d.fleeZombies = false
            n = n + 1
        end
    end
    if n > 0 then
        log("horses do not flee from zombies by themselves (%s): %s -> false (the pets' own fear decides)", tostring(why), table.concat(was, ", "))
    end
    return n
end

-- ------------------------------------------------------------- no gear in the loot
-- 1.5.12 (owner 2026-12-15: "no saddle or items needed; their drop rate 0"):
-- Horse Mod puts its saddles, saddlebags, reins and the Saddle Up magazine
-- into ProceduralDistributions when its server file loads
-- (HorseItemsDistributions.lua). Every entry of those types (item + weight
-- pair) is taken out again -- at load, after the game merged the loot tables
-- (OnPostDistributionMerge), at boot and at world start. Sandbox
-- LifeWithStyle.HorseGearInLoot = true leaves them in.
H.GEAR_LOOT = {
    ["HorseMod.HorseSaddle_Crude"] = true, ["HorseMod.HorseSaddle_Black"] = true, ["HorseMod.HorseSaddle_White"] = true,
    ["HorseMod.HorseSaddle_Western"] = true,
    ["HorseMod.HorseSaddlebags_Crude"] = true, ["HorseMod.HorseSaddlebags_Black"] = true, ["HorseMod.HorseSaddlebags_White"] = true,
    ["HorseMod.HorseReins_Crude"] = true, ["HorseMod.HorseReins_Brown"] = true, ["HorseMod.HorseReins_Black"] = true,
    ["HorseMod.HorseReins_White"] = true,
    ["HorseMod.Magazine_SaddleUp"] = true,
}
function H.gearLootOn()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    return sv ~= nil and sv.HorseGearInLoot == true
end
-- take the gear out of one { item, weight, item, weight, ... } list -> how many
local function stripList(items)
    if type(items) ~= "table" then return 0 end
    local out, n, i = {}, 0, 1
    while i <= #items do
        local it, w = items[i], items[i + 1]
        if type(it) == "string" and H.GEAR_LOOT[it] then
            n = n + 1
        else
            out[#out + 1] = it
            if w ~= nil then out[#out + 1] = w end
        end
        i = i + 2
    end
    if n > 0 then
        for k = #items, 1, -1 do items[k] = nil end
        for k = 1, #out do items[k] = out[k] end
    end
    return n
end
H.stripLootList = stripList
function H.noGearLoot(why)
    if H.gearLootOn() then
        LWS.logOnce("gearloot:on", "Horses", "Horse Mod's gear stays in the loot (sandbox HorseGearInLoot)")
        return 0
    end
    local list = ProceduralDistributions and ProceduralDistributions.list
    if type(list) ~= "table" then return 0 end
    local n, lists = 0, 0
    for _, d in pairs(list) do
        if type(d) == "table" then
            local a = stripList(d.items)
            local b = d.junk and stripList(d.junk.items) or 0
            if a + b > 0 then lists = lists + 1 end
            n = n + a + b
        end
    end
    if n > 0 or why == "boot" then
        LWS.log("Horses", "horse gear taken out of the loot (%s): %d entr%s in %d list(s) -- saddles, saddlebags, reins and the Saddle Up magazine drop at 0",
            tostring(why), n, n == 1 and "y" or "ies", lists)
    end
    return n
end

if not H.registered then
    H.registered = true
    pcall(H.noGearLoot, "load")
    if Events and Events.OnPostDistributionMerge then Events.OnPostDistributionMerge.Add(function() pcall(H.noGearLoot, "loot merge") end) end
    if Events and Events.OnGameBoot then Events.OnGameBoot.Add(function() pcall(H.noGearLoot, "boot") end) end
    if Events and Events.OnInitGlobalModData then Events.OnInitGlobalModData.Add(function() pcall(H.noGearLoot, "world") end) end
    -- now (before Horse Mod makes its zones at OnLoadMapZones) and again later
    pcall(H.noWildSpawns, "load")
    pcall(H.noFlee, "load")
    if Events and Events.OnGameBoot then Events.OnGameBoot.Add(function() pcall(H.noWildSpawns, "boot"); pcall(H.noFlee, "boot") end) end
    if Events and Events.OnInitGlobalModData then Events.OnInitGlobalModData.Add(function() pcall(H.noWildSpawns, "world"); pcall(H.noFlee, "world") end) end
end

return H
