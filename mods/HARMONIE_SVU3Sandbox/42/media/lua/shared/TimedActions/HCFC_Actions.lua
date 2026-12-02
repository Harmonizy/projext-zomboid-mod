--[[
    HARMONIE - Car for Crash 2.0: timed actions (shared, so B42 runs their
    complete() on the server in MP).

    HCFC_CraftAction(character, recipeId, coat): after the minigames passed;
      complete() checks again, takes the materials / ores / torch uses and
      gives the kit (HCFC.doCraft).
    HCFC_TuneAction(character, vehicleId, partId, model, kitType, mode):
      mode "install" | "uninstall"; walk-to is queued by the window before
      it. complete() -> HCFC.doInstall / doUninstall.
    Only plain values are passed (ids, strings, booleans).
]]--

require "TimedActions/ISBaseTimedAction"
require "HARMONIECFC/HCFC_Install"

local H = HCFC

local function vehicleById(id)
    local ok, v = pcall(getVehicleById, tonumber(id))
    return ok and v or nil
end

-- ------------------------------------------------------------ craft
HCFC_CraftAction = ISBaseTimedAction:derive("HCFC_CraftAction")

function HCFC_CraftAction:isValid()
    return self.character ~= nil and H.RECIPE[self.recipeId] ~= nil
end
function HCFC_CraftAction:update()
    self.character:setMetabolicTarget(Metabolics.UsingTools)
end
function HCFC_CraftAction:start()
    self:setActionAnim(CharacterActionAnims.Craft)
end
function HCFC_CraftAction:stop()
    H.log("craft %s stopped before the end (nothing taken)", tostring(self.recipeId))
    ISBaseTimedAction.stop(self)
end
function HCFC_CraftAction:perform()
    if HARMONIE_Refresh and HARMONIE_Refresh.bump then pcall(HARMONIE_Refresh.bump, "SVU", "kit crafted") end
    ISBaseTimedAction.perform(self)
end
function HCFC_CraftAction:complete()
    local ok = H.doCraft(self.character, self.recipeId, self.coat == true)
    return ok == true
end
function HCFC_CraftAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end
function HCFC_CraftAction:new(character, recipeId, coat)
    local o = ISBaseTimedAction.new(self, character)
    o.recipeId = recipeId
    o.coat = coat == true
    local r = H.RECIPE[recipeId]
    local jobs = r and #H.jobsFor(r, o.coat) or 1
    o.maxTime = 60 + 40 * jobs + 20 * ((r and r.tier) or 1)
    o.stopOnWalk = true
    o.stopOnRun = true
    return o
end

-- ------------------------------------------------------------ install / remove
HCFC_TuneAction = ISBaseTimedAction:derive("HCFC_TuneAction")

function HCFC_TuneAction:vehicle() return vehicleById(self.vehicleId) end

function HCFC_TuneAction:isValid()
    local v = self:vehicle()
    if not v or not self.character then return false end
    local now = getTimestampMs and getTimestampMs() or 0
    if self.validAt and now - self.validAt < 500 then return self.validOk end
    self.validAt = now
    if self.mode == "install" then
        self.validOk = H.checkInstall(self.character, v, self.partId, self.model, self.kitType) == true
    else
        self.validOk = H.checkUninstall(self.character, v, self.partId) == true
    end
    return self.validOk
end
function HCFC_TuneAction:update()
    self.character:setMetabolicTarget(Metabolics.MediumWork)
    local v = self:vehicle()
    if v then pcall(function() self.character:faceThisObject(v) end) end
end
function HCFC_TuneAction:start()
    self:setActionAnim("VehicleWorkOnMid")
end
function HCFC_TuneAction:stop()
    H.log("%s of %s stopped before the end", tostring(self.mode), tostring(self.partId))
    ISBaseTimedAction.stop(self)
end
function HCFC_TuneAction:perform()
    if HARMONIE_Refresh and HARMONIE_Refresh.bump then pcall(HARMONIE_Refresh.bump, "SVU", "part " .. tostring(self.mode)) end
    ISBaseTimedAction.perform(self)
end
function HCFC_TuneAction:complete()
    local v = self:vehicle()
    if not v then H.log("%s of %s: vehicle %s not found", tostring(self.mode), tostring(self.partId), tostring(self.vehicleId)); return false end
    local ok
    if self.mode == "install" then
        ok = H.doInstall(self.character, v, self.partId, self.model, self.kitType)
    else
        ok = H.doUninstall(self.character, v, self.partId)
    end
    return ok == true
end
function HCFC_TuneAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end
function HCFC_TuneAction:new(character, vehicleId, partId, model, kitType, mode)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicleId = vehicleId
    o.partId = partId
    o.model = model
    o.kitType = kitType
    o.mode = mode == "uninstall" and "uninstall" or "install"
    local k = H.parseKit(kitType)
    o.maxTime = 150 + 40 * ((k and k.tier) or 1)
    o.stopOnWalk = true
    o.stopOnRun = true
    return o
end
