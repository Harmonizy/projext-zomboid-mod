--[[
    HARMONIE - Car for Crash 2.2.0: a part at 0 condition is BROKEN, it does
    not fall off.

    Owner 2026-12-18: "if the bumper takes so many hits it goes to 0, does it
    blow up and vanish? I made this car rank 4 the other day and now it is
    gone. There should be a durability bar, or it should say it is broken
    and has to be removed before a new one goes on -- not vanish like this."

    Why it vanished: SVU3's ATATuning2.Update.Protection (StandardizedVehicle
    Upgrades3Core, server/Tuning2/Fixes/SVUC_ATATuning2.lua) takes a part off
    the car the moment its condition is 0 when its model says removeIfBroken
    (every SVU3 bullbar / armor model does): part:setInventoryItem(nil), the
    broken item dropped on the ground by the car (areaCenter of the part),
    UninstallComplete.Tuning -- and the part's modData (our tier, hcfcTier)
    goes with it.

    Now, for every part of a Car for Crash group (HCFC.groupOfPart):
      * HCFC.applyTuning sets model.removeIfBroken = false, so new installs
        never carry the flag (SVU3 copies it only when true);
      * Update.Protection is wrapped (server / single player, where vehicle
        parts update): an installed part of ours at 0 condition does NOT go
        to SVU3's code -- it stays on the car, marked tuning2.hcfcBroken, and
        protects nothing (an old install that still carries removeIfBroken
        has it cleared). Above 0 SVU3 runs as before.
      * the driver is told once when it falls to HCFC.WORN_AT (25) percent
        and once when it breaks (module "HCFC", command "Wear");
      * the Install tab shows a durability bar per slot and "Broken -- remove
        it first" (a broken part gives no kit back: HCFC.RETURN_AT 75).
    Parts of other mods' groups are left to SVU3.
]]--

require "HARMONIECFC/HCFC_Data"
local H = HCFC
local log = H.log

H.WORN_AT = 25

local function notify(vehicle, key, partId, cond)
    local driver = vehicle and vehicle.getDriver and vehicle:getDriver()
    if not driver or not (instanceof and instanceof(driver, "IsoPlayer")) then return end
    if isServer and isServer() then
        if sendServerCommand then pcall(sendServerCommand, driver, H.NET or "HCFC", "Wear", { key = key, part = partId, cond = cond }) end
    elseif H.showWear then
        H.showWear(driver, key, partId, cond)
    end
end

-- -> true when SVU3's protection update must NOT run for this part
function H.breakCheck(vehicle, part)
    if not vehicle or not part then return false end
    local id = part:getId()
    if not H.groupOfPart(id) or not part:getInventoryItem() then return false end
    local md = part:getModData()
    local t2 = md and md.tuning2
    if type(t2) ~= "table" or not t2.model then return false end
    local cond = tonumber(part:getCondition()) or 0
    if t2.removeIfBroken then
        t2.removeIfBroken = nil
        pcall(function() vehicle:transmitPartModData(part) end)
        log("%s: the old 'fall off when broken' flag cleared (it stays on the car, broken)", tostring(id))
    end
    local last = tonumber(t2.hcfcLastCond)
    if cond > 0 and cond <= H.WORN_AT and (last == nil or last > H.WORN_AT) then
        log("%s of a car is almost broken (%d)", tostring(id), cond)
        notify(vehicle, "IGUI_HCFC_Worn", id, cond)
    end
    t2.hcfcLastCond = cond
    if cond <= 0 then
        if not t2.hcfcBroken then
            t2.hcfcBroken = true
            pcall(function() vehicle:transmitPartModData(part) end)
            log("%s (%s, tier %s) BROKE: stays on the car, protects nothing until it is removed", tostring(id), tostring(t2.model), tostring(t2.hcfcTier))
            notify(vehicle, "IGUI_HCFC_Broken", id, 0)
        end
        return true
    end
    if t2.hcfcBroken then
        t2.hcfcBroken = nil
        pcall(function() vehicle:transmitPartModData(part) end)
        log("%s is above 0 again (repaired): protects again", tostring(id))
    end
    return false
end

function H.installBreakGuard()
    if H.breakGuardOn then return end
    if not (ATATuning2 and ATATuning2.Update and ATATuning2.Update.Protection) then
        H.logOnce("noProtUpdate", "ATATuning2.Update.Protection not here (client, or SVU3 missing) -- break guard not needed on this side")
        return
    end
    H.breakGuardOn = true
    local orig = ATATuning2.Update.Protection
    ATATuning2.Update.Protection = function(vehicle, part, ...)
        local ok, skip = pcall(H.breakCheck, vehicle, part)
        if not ok then H.logOnce("breakErr", "break check FAILED: %s", tostring(skip)) end
        if ok and skip then return end
        return orig(vehicle, part, ...)
    end
    log("break guard on: a Car for Crash part at 0 stays on the car, broken")
end

-- client: the driver's warning
function H.showWear(player, key, partId, cond)
    if not getText then return end
    local name = (HSVU and HSVU.modelName) and HSVU.modelName(nil, partId)
        or (tostring(partId or ""):gsub("^ATA2", ""):gsub("(%l)(%u)", "%1 %2"))
    local ok, text = pcall(getText, key, tostring(name), tostring(cond or 0))
    if not ok or not text then return end
    H.lastTune = { text = text, ok = false, at = getTimestampMs and getTimestampMs() or 0 }
    local shown = false
    if HaloTextHelper then
        local f = HaloTextHelper.addBadText or HaloTextHelper.addText
        if f then shown = pcall(f, player, text) end
    end
    if not shown and player and player.Say then pcall(function() player:Say(text) end) end
end

if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(H.installBreakGuard) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(H.installBreakGuard) end
    if Events.OnServerCommand then
        Events.OnServerCommand.Add(function(module, command, args)
            if module ~= (H.NET or "HCFC") or command ~= "Wear" or type(args) ~= "table" then return end
            local p = getPlayer and getPlayer()
            if p then H.showWear(p, tostring(args.key or ""), args.part, args.cond) end
        end)
    end
end

return H
