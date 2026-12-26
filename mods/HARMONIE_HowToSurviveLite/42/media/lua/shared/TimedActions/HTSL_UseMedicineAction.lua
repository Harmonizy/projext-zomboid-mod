-- How to Survive LITE: use a herb, a bottle, a soap... as medicine. complete() runs in single
-- player and on the MP server: the item goes there, the dose is counted there.
require "TimedActions/ISBaseTimedAction"
require "HARMONIE_HTSL/HTSL_Server"
local H = HARMONIE_HTSL

HTSL_UseMedicineAction = ISBaseTimedAction:derive("HTSL_UseMedicineAction")

function HTSL_UseMedicineAction:isValid()
    local inv = self.character and self.character:getInventory()
    if not inv or not self.item then return false end
    -- an MP client's copy of the item may be replaced meanwhile: ask by id
    if isClient and isClient() and inv.containsID then return inv:containsID(self.item:getID()) end
    return inv:contains(self.item)
end
function HTSL_UseMedicineAction:start()
    self:setActionAnim(CharacterActionAnims and CharacterActionAnims.Eat or "Eat")
    self:setOverrideHandModels(nil, nil)
end
function HTSL_UseMedicineAction:stop() ISBaseTimedAction.stop(self) end
function HTSL_UseMedicineAction:perform() ISBaseTimedAction.perform(self) end
-- one use: a sip of a bottle, one use of a drainable, else the whole item
local function useUp(inv, item, med)
    if med.keep then return end
    local fc = H.call(item, "getFluidContainer")
    if fc then
        H.call(fc, "adjustAmount", math.max(0, (tonumber(H.call(fc, "getAmount")) or 0) - H.SIP))
        if isServer and isServer() and sendItemStats then pcall(sendItemStats, item) end
    elseif H.call(item, "IsDrainable") then
        if item.UseAndSync then H.call(item, "UseAndSync") else H.call(item, "Use") end
    else
        inv:Remove(item)
        if isServer and isServer() then sendRemoveItemFromContainer(inv, item) end
    end
end
function HTSL_UseMedicineAction:complete()
    local inv, ft = self.character:getInventory(), H.typeOf(self.item)
    local g = ft and H.medOf[ft]
    if not g or not H.MEDS[g].menu or not inv:contains(self.item) then
        H.log("Action", "%s: %s is not usable -- nothing taken", H.nameOf(self.character), tostring(ft))
        return false
    end
    -- too early or nothing to treat: keep it
    local why = not H.on() and "off" or H.unfit(self.item) or H.Engine.refuse(H.Server.stateOf(self.character), g)
    if why then
        H.log("Action", "%s: %s kept (%s)", H.nameOf(self.character), ft, why)
    else
        useUp(inv, self.item, H.MEDS[g])
        H.Server.dose(self.character, g, ft, "medicine menu")
    end
    return true
end
function HTSL_UseMedicineAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 120
end
function HTSL_UseMedicineAction:new(character, item)
    local o = ISBaseTimedAction.new(self, character)
    o.item = item
    o.maxTime = o:getDuration()
    o.stopOnWalk = false
    o.stopOnRun = true
    return o
end
return HTSL_UseMedicineAction
