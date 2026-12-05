--[[
    HARMONIE - Car for Crash 2.0: timed actions (shared, so B42 runs their
    complete() on the server in MP).

    HCFC_CraftAction(character, recipeId, coat, sid): after the minigames
      passed; complete() checks again (2.1: also the minigame session sid,
      HCFC_Session.lua), takes the materials / ores / torch uses and gives
      the kit (HCFC.doCraft).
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
    local ok = H.doCraft(self.character, self.recipeId, self.coat == true, self.sid)
    return ok == true
end
function HCFC_CraftAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end
function HCFC_CraftAction:new(character, recipeId, coat, sid)
    local o = ISBaseTimedAction.new(self, character)
    o.recipeId = recipeId
    o.coat = coat == true
    o.sid = sid and tostring(sid) or nil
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
    local ok, why, arg
    if self.mode == "install" then
        ok, why, arg = H.checkInstall(self.character, v, self.partId, self.model, self.kitType)
    else
        ok, why, arg = H.checkUninstall(self.character, v, self.partId)
    end
    self.validOk = ok == true
    -- 2.0.2: a refusal is logged and, on the player's own screen, said over
    -- their head (once) -- before, the action just vanished and the kit
    -- stayed in the bag. Not near the end: in MP the server may already have
    -- done it (the part is on, the kit gone), which is no refusal.
    if not self.validOk and not self.toldWhy then
        local delta = 0
        pcall(function() delta = self.action and self.action:getJobDelta() or 0 end)
        if (tonumber(delta) or 0) < 0.9 then
            self.toldWhy = true
            H.log("%s of %s / %s refused%s: %s %s (%.1f tiles from the car's body)", tostring(self.mode), tostring(self.partId), tostring(self.model),
                (isServer and isServer()) and " on the server" or "", tostring(why), tostring(arg or ""), H.dist(self.character, v))
            if not (isServer and isServer()) then H.showTune(self.character, false, self.mode, why, arg, self.partId) end
        end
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
    local ok, why, arg
    if self.mode == "install" then
        ok, why, arg = H.doInstall(self.character, v, self.partId, self.model, self.kitType)
    else
        ok, why, arg = H.doUninstall(self.character, v, self.partId)
    end
    -- 2.0.2: the player sees what happened (server -> that player; SP here)
    H.tellTune(self.character, ok == true, self.mode, why, arg, self.partId)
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

-- 2.0.2: the server's word on an install / remove, said over the player's head
if Events and Events.OnServerCommand and not HCFC_TuneNetAdded then
    HCFC_TuneNetAdded = true
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= H.NET or type(args) ~= "table" then return end
        if command == "Craft" then
            H.log("server: craft refused (minigame session: %s)", tostring(args.why))
            H.showCraft(getPlayer and getPlayer(), args.why)
            return
        end
        if command ~= "Tune" then return end
        local me = getPlayer and getPlayer()
        H.log("server: %s of %s %s (%s %s)", tostring(args.mode), tostring(args.part), args.ok and "done" or "NOT done",
            tostring(args.why or ""), tostring(args.arg or ""))
        H.showTune(me, args.ok == true, args.mode, args.why, args.arg, args.part)
        if HARMONIE_Refresh and HARMONIE_Refresh.bump then pcall(HARMONIE_Refresh.bump, "SVU", "part " .. tostring(args.mode)) end
    end)
end
