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
        local before = H.wearBefore(part)
        local r = table.pack and table.pack(orig(vehicle, part, ...)) or { orig(vehicle, part, ...) }
        local okW, errW = pcall(H.wearByTier, vehicle, part, before)
        if not okW then H.logOnce("wearErr", "tier wear FAILED: %s", tostring(errW)) end
        return (table.unpack or unpack)(r, 1, r.n or #r)
    end
    log("break guard on: a Car for Crash part at 0 stays on the car, broken; armour / bullbars / chains wear by tier")
end

-- 2.3.0 (owner 2026-12-19, "explain the calculation in the guide"): SVU3's
-- Update.Protection (the version we have) checks each protected part
-- against a FIXED 80 and takes a FIXED 1 off the armour per part it saves;
-- the tuning2.protectionHealthDelta it reads is never used. So every tier
-- wore the same. Now after SVU3's update, each point it took off one of our
-- armour / bullbar / chain parts costs the tier's wear instead:
-- H.WEAR[tier] (7 6 5 4 3) x the sandbox ProtectionDamageMultiplier, read
-- live. If a later SVU3 already takes more than 1 per save, nothing is
-- added (we only add up to the tier's number). Server / single player.
function H.wearMult()
    local t = SandboxVars and SandboxVars.HARMONIE_SVU3PartWear
    local m = t and tonumber(t.ProtectionDamageMultiplier) or 1
    if not m or m < 1 then m = 1 end
    return m
end
function H.wearOf(part)
    local id = part and part:getId()
    local g = id and H.groupOfPart(id)
    if g ~= "armor" and g ~= "bullbar" and g ~= "chain" then return nil end
    local t2 = part:getModData() and part:getModData().tuning2
    if type(t2) ~= "table" or not t2.model then return nil end
    local tier = H.tierOf(id, t2.model) or tonumber(t2.hcfcTier)
    if not tier or not H.WEAR[tier] then return nil end
    return H.WEAR[tier] * H.wearMult(), tier
end
function H.wearBefore(part)
    if not part or not part:getInventoryItem() or not H.wearOf(part) then return nil end
    return tonumber(part:getCondition())
end
H.wearStats = H.wearStats or { saves = 0, extra = 0 }
function H.wearByTier(vehicle, part, before)
    if not before then return end
    local after = tonumber(part:getCondition()) or before
    local saves = before - after
    if saves <= 0 then return end
    local wear, tier = H.wearOf(part)
    if not wear then return end
    -- SVU3 took 1 per part it saved: the tier's wear for each, minus what it took
    local want = math.floor(saves * wear + 0.5)
    local extra = want - saves
    if extra <= 0 then return end
    local cond = math.max(0, after - extra)
    part:setCondition(cond)
    pcall(function() vehicle:transmitPartCondition(part) end)
    H.wearStats.saves = H.wearStats.saves + saves
    H.wearStats.extra = H.wearStats.extra + extra
    H.logOnce("wearFirst", "tier wear: %s (tier %s) saved a part -- %d off instead of SVU3's %d (wear %.1f x %d); later hits not logged one by one", tostring(part:getId()), tostring(tier), want, saves, wear, saves)
    if cond <= 0 then log("%s (tier %s) wore down to 0 from tier wear", tostring(part:getId()), tostring(tier)) end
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
