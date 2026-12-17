--============================================================================
-- HARMONIE - Survivor Collection: a claimed vending machine is its owner's.
-- Nobody else may take items out of it or put items in by hand (they buy
-- through the shop window, where the server moves the items). Wraps the
-- game's ISInventoryTransferAction:isValid, which runs on the client and,
-- in multiplayer, on the server too. Admins may always.
--============================================================================

require "HARMONIE_COL/COL_Core"
local COL = HARMONIE_COL
local call = COL.call

local function ownerOf(cont)
    if not cont then return nil end
    local parent = call(cont, "getParent")
    if not parent or not COL.machineContainer or not COL.machineContainer(parent) then return nil end
    local md = call(parent, "getModData")
    local sh = md and md.HCOL_Shop
    return sh and sh.owner or nil
end
COL.ownerOfContainer = ownerOf

local function admin(p)
    if HARMONIE_AdminTest and HARMONIE_AdminTest.isAdmin then
        local ok, v = pcall(HARMONIE_AdminTest.isAdmin, p)
        if ok and v then return true end
    end
    local lvl = call(p, "getAccessLevel")
    lvl = lvl and tostring(lvl):lower() or ""
    return lvl == "admin" or lvl == "moderator"
end

function COL.mayTouch(p, cont)
    local owner = ownerOf(cont)
    if not owner or owner == "" then return true end
    if COL.userOf(p) == owner then return true end
    return admin(p)
end

local function install()
    if COL.guardOn or not ISInventoryTransferAction or not ISInventoryTransferAction.isValid then return end
    COL.guardOn = true
    local orig = ISInventoryTransferAction.isValid
    ISInventoryTransferAction.isValid = function(self, ...)
        local p = self and self.character
        if p and (not COL.mayTouch(p, self.srcContainer) or not COL.mayTouch(p, self.destContainer)) then
            COL.logOnce("guard:" .. COL.userOf(p), "Shop", "%s may not move items in or out of someone's vending machine (buy through the shop) -- later ones not logged", COL.userOf(p))
            return false
        end
        return orig(self, ...)
    end
    COL.log("Shop", "vending machine guard on (ISInventoryTransferAction.isValid wrapped)")
end
COL.installGuard = install
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(install) end
    if Events.OnGameStart then Events.OnGameStart.Add(install) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(install) end
end
