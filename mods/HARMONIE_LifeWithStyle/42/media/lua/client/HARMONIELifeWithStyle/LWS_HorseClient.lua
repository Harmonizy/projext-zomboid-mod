--[[
    HARMONIE - Life With Style : horse pets (client)

    LWS 1.3.0: a horse pet is a real Horse Mod animal (server/.../LWS_Horses.lua).
    Only its OWNER may ride it: Horse Mod's MountingUtility.canMountHorse is
    wrapped (it is read from the module table at each call, so every mount menu,
    the radial menu and the joypad button go through it) and says
    IGUI_LWS_HorseNotYours for someone else's horse. Mine = LWS.PetMenu.isMine
    (the pet id the server sent; single player: always mine). Without Horse
    Mod nothing here runs.
]]--

require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_PetMenu"

LWS.HorseClient = LWS.HorseClient or {}
local HC = LWS.HorseClient
local log = function(...) LWS.log("Horses", ...) end

local function horseModOn()
    return AnimalDefinitions ~= nil and AnimalDefinitions.animals ~= nil and AnimalDefinitions.animals["stallion"] ~= nil
end

function HC.install()
    if HC.installed or not horseModOn() then return end
    local ok, MU = pcall(require, "HorseMod/mounting/MountingUtility")
    if not ok or type(MU) ~= "table" or type(MU.canMountHorse) ~= "function" then
        LWS.logOnce("hc:nomu", "Horses", "Horse Mod is on but its MountingUtility could not be read (%s) -- anyone may ride a horse pet", tostring(MU))
        return
    end
    HC.installed = true
    local orig = MU.canMountHorse
    MU.canMountHorse = function(player, horse, ...)
        if horse and LWS.isHorseAnimal(horse) and not (LWS.PetMenu and LWS.PetMenu.isMine(horse)) then
            return false, "IGUI_LWS_HorseNotYours"
        end
        -- 1.5.12 (owner 2026-12-15: "back to the original mod's tiredness, no
        -- saddle or items needed"): no saddle check -- Horse Mod's own stamina
        -- tires it. 1.5.13 (same day): the horse's FOOD decides the riding --
        -- under 1 percent (empty) it will not carry anyone; over
        -- HorseZombieRideFood percent (50) it lets you on with zombies near.
        if horse and LWS.isHorseAnimal(horse) and HC.starving() then
            LWS.logOnce("hc:hungry", "Horses", "my horse's food is empty -- mounting refused until it is fed (logged once)")
            return false, "IGUI_LWS_HorseHungry"
        end
        -- 1.5.10 (owner 2026-12-14: "no riding while zombies are near")
        if horse and LWS.isHorseAnimal(horse) then
            local n, nearest = HC.zombiesNear(horse)
            local food = HC.food()
            if n > 0 and food > HC.zombieRideFood() then
                LWS.logOnce("hc:zfed:" .. tostring(math.floor(getTimestampMs() / 30000)), "Horses",
                    "%d zombie(s) within %d tiles, but the horse is well fed (%.0f%% > %.0f%%) -- it lets its owner on", n, HC.noRideRange(), food, HC.zombieRideFood())
            elseif n > 0 then
                LWS.logOnce("hc:zombies:" .. tostring(math.floor(getTimestampMs() / 30000)), "Horses",
                    "mounting refused: %d zombie(s) within %d tiles of the horse (nearest %.1f)", n, HC.noRideRange(), nearest or 0)
                return false, "IGUI_LWS_HorseZombiesNear"
            end
        end
        return orig(player, horse, ...)
    end
    log("horse pets: only their owner may ride them; not with empty food; with zombies within %d tiles only when the food is over %.0f%%; no saddle needed (Horse Mod's mount check wrapped)",
        HC.noRideRange(), HC.zombieRideFood())
end

-- ------------------------------------------------------------- 1.5.4 riding from our menu
-- (owner 2026-12-09: "put the mod's riding in our right-click, in Thai"):
-- "Ride" / "Get off" in the pet menu call Horse Mod's own Mounting, and its
-- English Mount / Dismount options are taken off our pet horses' menus.
local function hm(name)
    if not horseModOn() then return nil end
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then return m end
    LWS.logOnce("hc:mod:" .. name, "Horses", "Horse Mod module %s could not be read (%s)", name, tostring(m))
    return nil
end
HC.module = hm

-- a saddle is on this horse (Horse Mod's own lookup). Unknown -> true (never block on a missing API)
function HC.hasSaddle(horse)
    local A = hm("HorseMod/attachments/Attachments")
    if not A or type(A.getSaddle) ~= "function" then
        LWS.logOnce("hc:nosaddleapi", "Horses", "Horse Mod's Attachments.getSaddle could not be read -- riding without a saddle is allowed")
        return true
    end
    local ok, s = pcall(A.getSaddle, horse)
    if not ok then
        LWS.logOnce("hc:saddleerr", "Horses", "saddle check FAILED (%s) -- riding allowed", tostring(s))
        return true
    end
    return s ~= nil
end

-- no riding with a zombie this close to the horse (tiles; 0 = no limit)
function HC.noRideRange()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local r = sv and tonumber(sv.HorseNoRideZombies)
    if r == nil then r = 8 end
    return math.max(0, r)
end

-- living zombies on the horse's floor within that range -> count, nearest
function HC.zombiesNear(horse)
    local range = HC.noRideRange()
    if range <= 0 then return 0 end
    local cell = getCell and getCell()
    local list = cell and cell.getZombieList and cell:getZombieList()
    if not list then return 0 end
    local ok, hx, hy, hz = pcall(function() return horse:getX(), horse:getY(), math.floor(horse:getZ()) end)
    if not ok then return 0 end
    local n, best = 0, nil
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z and not z:isDead() and math.floor(z:getZ()) == hz then
            local dx, dy = z:getX() - hx, z:getY() - hy
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= range then
                n = n + 1
                if not best or d < best then best = d end
            end
        end
    end
    return n, best
end

-- my pet's food in percent (0..100; the server's value, sent when it crosses a line)
function HC.food()
    local pet = LWS.Client and LWS.Client.pet or {}
    return math.max(0, math.min(1, tonumber(pet.hunger) or 1)) * 100
end
-- 1.5.13: over this food percent the horse lets its owner on with zombies near
function HC.zombieRideFood()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local v = sv and tonumber(sv.HorseZombieRideFood)
    if v == nil then v = 50 end
    return math.max(0, math.min(100, v))
end

-- my horse pet is starving (and hunger is on in the sandbox)
function HC.starving()
    local pet = LWS.Client and LWS.Client.pet or {}
    return pet.hungerOn == true and pet.out == true and (tonumber(pet.hunger) or 1) <= 0
end

-- the horse this player rides now, or nil
function HC.mountOf(player)
    local M = hm("HorseMod/Mounts")
    if not M or not M.getMount then return nil end
    local ok, m = pcall(M.getMount, player)
    return ok and m or nil
end

-- Horse Mod's reason keys, said in our words (Thai too)
HC.WHY = {
    ContextMenu_Horse_IsAlreadyRiding = "IGUI_LWS_HorseWhy_Ridden", ContextMenu_Horse_IsDead = "IGUI_LWS_HorseWhy_Dead",
    ContextMenu_Horse_IsRunning = "IGUI_LWS_HorseWhy_Running", ContextMenu_Horse_NotAdult = "IGUI_LWS_HorseWhy_Foal",
    ContextMenu_Horse_NoMountPosition = "IGUI_LWS_HorseNoSpot",
}
local function whyText(reason)
    if not reason then return nil end
    local k = HC.WHY[reason] or reason
    if k:sub(1, 9) == "IGUI_LWS_" then return LWS.T(k) end
    return getText(k)
end

-- adds Ride / Get off to the pet menu `sub`; tip(text) makes a tooltip
function HC.addRideOptions(sub, player, animal, tip)
    if not sub or not player or not animal or not LWS.isHorseAnimal(animal) then return end
    local Mounting, MU = hm("HorseMod/Mounting"), hm("HorseMod/mounting/MountingUtility")
    if not Mounting or not MU then return end
    local mount = HC.mountOf(player)
    local okP, pos = pcall(MU.getNearestMountPosition, player, animal)
    pos = okP and pos or nil
    if mount == animal then
        local o = sub:addOption(LWS.T("IGUI_LWS_HorseDismount"), player, function(p)
            log("menu: get off the horse")
            local ok, err = pcall(Mounting.dismountHorse, p, animal, pos)
            if not ok then log("get off FAILED: %s", tostring(err)) end
        end)
        if not pos then o.notAvailable = true; o.toolTip = tip(LWS.T("IGUI_LWS_HorseNoSpot")) end
        return
    end
    local okC, can, reason = pcall(MU.canMountHorse, player, animal)
    if not okC then can, reason = false, nil end
    if not can and not reason then return end   -- Horse Mod's own "nothing to say" (butcher hook...)
    local o = sub:addOption(LWS.T("IGUI_LWS_HorseRide"), player, function(p)
        log("menu: ride the horse")
        if HC.hold then HC.hold(animal, "ride") end
        local ok, err = pcall(Mounting.mountHorse, p, animal, pos)
        if not ok then log("ride FAILED: %s", tostring(err)) end
    end)
    if not pos then
        o.notAvailable = true; o.toolTip = tip(LWS.T("IGUI_LWS_HorseNoSpot"))
    elseif not can then
        o.notAvailable = true; o.toolTip = tip(whyText(reason) or "")
    end
end

-- 1.5.6 (owner 2026-12-10: "horse items go on the horse from OUR pet
-- right-click, instead of the mod's menu, and they must really work"): 1.5.4
-- hung Horse Mod's whole "Horse Gear" sub-menu in ours. Now every carried
-- piece of horse gear is its own line in the pet menu -- "Put on: <item>
-- (<slot>)" -- and every piece on the horse a "Take off: <item>" line, in our
-- words. They run Horse Mod's OWN actions (AttachmentsClient.equipAccessory /
-- unequipAccessory: item to hand, walk to the horse, its timed action, the
-- server's attachment + saddlebag container), so the gear is real: the saddle
-- (1.5.12: not needed to ride any more), the reins steer, the saddlebags hold things.
-- Before that the horse is asked to stand still (server PetHold, HC.GEAR_HOLD_MS):
-- Horse Mod's equip refuses (silently) when the horse is more than ~1.2 tiles
-- away when it ends, and a following pet walked off. Greyed with the reason
-- Horse Mod gives (running, foal, rider, no room, a slot it needs first).
HC.GEAR_HOLD_MS = 30000

local function slotName(slot)
    local k = "ContextMenu_Horse_Slot_" .. tostring(slot)
    local t = getText(k)
    if t == k then return tostring(slot) end
    return t
end

local function itemName(fullType)
    local ok, n = pcall(getItemNameFromFullType, fullType)
    return ok and n or tostring(fullType)
end

local function holdHorse(animal, why)
    local id
    pcall(function() id = animal:getOnlineID() end)
    if LWS.Client and LWS.Client.send then LWS.Client.send("PetHold", { id = id, ms = HC.GEAR_HOLD_MS }) end
    log("gear: the horse is asked to stand still (%s)", tostring(why))
end

HC.hold = holdHorse

-- run one gear action of Horse Mod's (pcall'd, logged)
function HC.gearDo(player, animal, what, fn, ...)
    holdHorse(animal, what)
    local ok, err = pcall(fn, player, animal, ...)
    log("gear: %s%s", tostring(what), ok and "" or (" FAILED: " .. tostring(err)))
    return ok
end

-- adds Put on / Take off lines to the pet menu `sub`; tip(text) makes a tooltip
function HC.addGearOptions(sub, player, animal, tip)
    if not sub or not player or not animal or not LWS.isHorseAnimal(animal) then return false end
    tip = tip or function(t) return { description = t } end
    local AC, A, MU = hm("HorseMod/attachments/AttachmentsClient"), hm("HorseMod/attachments/Attachments"), hm("HorseMod/mounting/MountingUtility")
    if not AC or not A or not MU or not AC.equipAccessory or not AC.unequipAccessory or not A.getAvailableGear or not A.getAll then
        LWS.logOnce("hc:nogear", "Horses", "Horse Mod's gear functions could not be read -- no gear lines in the pet menu")
        return false
    end
    local okG, gear = pcall(A.getAvailableGear, player)
    if not okG then gear = nil end
    local okA, attached = pcall(A.getAll, animal)
    if not okA or type(attached) ~= "table" then attached = {} end
    local okC, canChange, reason = pcall(AC.canChangeAttachments, player, animal)
    if not okC then canChange, reason = true, nil end
    local okP, pos = pcall(MU.getNearestMountPosition, player, animal)
    pos = okP and pos or nil
    local blockWhy = (not canChange) and (reason and getText(reason) or "") or ((not pos) and LWS.T("IGUI_LWS_HorseNoSpot")) or nil
    local n = 0

    -- take off (what is on the horse)
    table.sort(attached, function(a, b) return itemName(a.item) < itemName(b.item) end)
    for _, at in ipairs(attached) do
        local o = sub:addOption(LWS.T("IGUI_LWS_HorseGearOff", itemName(at.item)), player, function(p)
            HC.gearDo(p, animal, "take off " .. tostring(at.item), AC.unequipAccessory, at.slot, pos)
        end)
        pcall(function() o.iconTexture = getTexture(getItemTextureName(at.item)) end)
        n = n + 1
        local why = blockWhy
        if not why and A.findDependentAttachments then
            local okD, has = pcall(A.findDependentAttachments, animal, at.item, at.slot)
            if okD and has then why = LWS.T("IGUI_LWS_HorseGearNeeded") end
        end
        if why then o.notAvailable = true; o.toolTip = tip(why) end
    end

    -- put on (what I carry; one line per kind and slot, every container its own)
    local list, seen = {}, {}
    for i = 0, (gear and gear:size() or 0) - 1 do
        local it = gear:get(i)
        local nm = it and it:getDisplayName() or "?"
        local isBag = instanceof(it, "InventoryContainer")
        if it and (isBag or not seen[nm]) then
            seen[nm] = true
            list[#list + 1] = { it = it, name = nm }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    local rider = false
    local M = hm("HorseMod/Mounts")
    if M and M.hasRider then local okR, r = pcall(M.hasRider, animal); rider = okR and r == true end
    for _, e in ipairs(list) do
        local ft = e.it:getFullType()
        local okS, slots = pcall(A.getSlots, ft)
        for _, slot in ipairs(okS and type(slots) == "table" and slots or {}) do
            local o = sub:addOption(LWS.T("IGUI_LWS_HorseGearOn", e.name, slotName(slot)), player, function(p)
                HC.gearDo(p, animal, "put on " .. tostring(ft) .. " (" .. tostring(slot) .. ")", AC.equipAccessory, e.it, slot, pos)
            end)
            pcall(function() o.iconTexture = e.it:getTexture() end)
            n = n + 1
            local why = blockWhy
            if not why and rider and A.canEquipWithRider then
                local okW, can = pcall(A.canEquipWithRider, ft, slot)
                if okW and not can then why = getText("ContextMenu_Horse_CannotEquipWithRider") end
            end
            if not why and A.verifyRequirements then
                local okV, good, missing = pcall(A.verifyRequirements, animal, ft, slot)
                if okV and not good then
                    local names = {}
                    for _, k in ipairs((missing and missing.allOf) or {}) do names[#names + 1] = slotName(k) end
                    for _, k in ipairs((missing and missing.oneOf) or {}) do names[#names + 1] = slotName(k) end
                    why = LWS.T("IGUI_LWS_HorseGearNeedsFirst", table.concat(names, ", "))
                end
            end
            local old = nil
            if A.get then
                local okO, v = pcall(A.get, animal, slot)
                if okO then old = v end
            end
            if why then
                o.notAvailable = true; o.toolTip = tip(why)
            elseif type(old) == "string" then
                o.toolTip = tip(LWS.T("IGUI_LWS_HorseGearReplace", itemName(old)))
            end
        end
    end
    if n == 0 then
        local o = sub:addOption(LWS.T("IGUI_LWS_HorseGearNone"), nil, nil)
        o.notAvailable = true
        o.toolTip = tip(LWS.T("IGUI_LWS_HorseGearNoneTip"))
    end
    return true
end

-- Horse Mod's own Mount / Dismount on one of OUR horses: taken off the menu
-- (ours says it in Thai); someone else's horse is no pet, so no horse here is touched
function HC.dropModOptions(context)
    local Mounting = hm("HorseMod/Mounting")
    if not Mounting or not context or not context.options then return 0 end
    local names = {}
    for _, o in pairs(context.options) do
        if type(o) == "table" and (o.onSelect == Mounting.mountHorse or o.onSelect == Mounting.dismountHorse)
            and o.param1 and LWS.isPetAnimal(o.param1) then
            names[#names + 1] = o.name
        end
    end
    for _, n in ipairs(names) do pcall(function() context:removeOptionByName(n) end) end
    if #names > 0 then LWS.logOnce("hc:dropped", "Horses", "Horse Mod's own mount option taken off a pet horse's menu (ours: Ride / Get off) -- logged once") end
    return #names
end

-- riding my horse when it starves: get off (checked every 2 s)
HC.CHECK_MS = 2000
local nextCheck, toldOff = 0, false
function HC.tick()
    local now = getTimestampMs and getTimestampMs() or 0
    if now < nextCheck then return end
    nextCheck = now + HC.CHECK_MS
    local p = getPlayer and getPlayer()
    if not p then return end
    local mount = HC.mountOf(p)
    if not mount or not LWS.isHorseAnimal(mount) or not HC.starving() then toldOff = false; return end
    local Mounting, MU = hm("HorseMod/Mounting"), hm("HorseMod/mounting/MountingUtility")
    if not Mounting or not MU then return end
    local okP, pos = pcall(MU.getNearestMountPosition, p, mount)
    if not okP or not pos then
        LWS.logOnce("hc:starvenopos", "Horses", "my horse is starving but there is no room to get off yet -- trying again")
        return
    end
    local ok, err = pcall(Mounting.dismountHorse, p, mount, pos)
    log("my horse is starving -- getting off%s", ok and "" or (" FAILED: " .. tostring(err)))
    if ok and not toldOff and LWS.Client and LWS.Client.say then
        toldOff = true
        local piece = LWS.Client.pet and LWS.Client.pet.piece
        LWS.Client.say(LWS.T("IGUI_LWS_Msg_HorseStarvedOff", piece and LWS.pieceName(piece) or "?"))
    end
end

if Events and not HC.registered then
    HC.registered = true
    if Events.OnGameStart then Events.OnGameStart.Add(HC.install) end
    if Events.OnTick then Events.OnTick.Add(function() if HC.installed then pcall(HC.tick) end end) end
end

return HC
