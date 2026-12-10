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
        -- 1.5.4 (owner 2026-12-09: "a horse with no food can not be ridden"):
        -- my starving horse (pet hunger on) refuses -- every mount path goes
        -- through this check (menus, radial, interact key)
        if horse and LWS.isHorseAnimal(horse) and HC.starving() then
            LWS.logOnce("hc:hungry", "Horses", "my horse is starving -- mounting refused until it is fed (logged once)")
            return false, "IGUI_LWS_HorseHungry"
        end
        -- 1.5.6 (owner 2026-12-10: "a horse needs a saddle first"): Horse Mod
        -- lets you ride bareback; our horse pets need a saddle on
        -- (sandbox LifeWithStyle.HorseNeedSaddle, on by default)
        if horse and LWS.isHorseAnimal(horse) and HC.needSaddle() and not HC.hasSaddle(horse) then
            LWS.logOnce("hc:nosaddle", "Horses", "my horse has no saddle -- mounting refused until one is put on (logged once)")
            return false, "IGUI_LWS_HorseNoSaddle"
        end
        return orig(player, horse, ...)
    end
    log("horse pets: only their owner may ride them, never while starving (Horse Mod's mount check wrapped)")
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

-- the sandbox wants a saddle before riding (nil = on)
function HC.needSaddle()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    return not (sv and sv.HorseNeedSaddle == false)
end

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
        local ok, err = pcall(Mounting.mountHorse, p, animal, pos)
        if not ok then log("ride FAILED: %s", tostring(err)) end
    end)
    if not pos then
        o.notAvailable = true; o.toolTip = tip(LWS.T("IGUI_LWS_HorseNoSpot"))
    elseif not can then
        o.notAvailable = true; o.toolTip = tip(whyText(reason) or "")
    end
end

-- 1.5.4 (owner 2026-12-09: "Horse Mod's right-click as a sub-menu of the pet
-- menu"): its gear menu (saddle, reins, bags...) hangs under the game's own
-- animal sub-menu, which pets do not get -- so our horses had none. The pet
-- menu builds it with Horse Mod's own function, in our sub-menu.
function HC.addGearOptions(sub, player, animal)
    if not sub or not player or not animal or not LWS.isHorseAnimal(animal) then return false end
    local AC, A = hm("HorseMod/attachments/AttachmentsClient"), hm("HorseMod/attachments/Attachments")
    if not AC or not AC.populateHorseContextMenu or not A or not A.getAvailableGear then
        LWS.logOnce("hc:nogear", "Horses", "Horse Mod's gear menu could not be read -- no gear options in the pet menu")
        return false
    end
    local okG, gear = pcall(A.getAvailableGear, player)
    if not okG or not gear then return false end
    local ok, err = pcall(AC.populateHorseContextMenu, player, animal, sub, gear)
    if not ok then LWS.logOnce("hc:gearerr", "Horses", "gear menu FAILED: %s", tostring(err)); return false end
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
