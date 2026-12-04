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
        return orig(player, horse, ...)
    end
    log("horse pets: only their owner may ride them (Horse Mod's mount check wrapped)")
end

if Events and not HC.registered then
    HC.registered = true
    if Events.OnGameStart then Events.OnGameStart.Add(HC.install) end
end

return HC
