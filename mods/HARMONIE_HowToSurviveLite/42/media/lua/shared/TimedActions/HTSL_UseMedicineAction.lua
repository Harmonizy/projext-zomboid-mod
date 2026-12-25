-- How to Survive LITE: use a herb as medicine. complete() runs in single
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
function HTSL_UseMedicineAction:complete()
    local inv, ft = self.character:getInventory(), H.typeOf(self.item)
    local g = ft and H.medOf[ft]
    if not g or not H.MEDS[g].menu or not inv:contains(self.item) then
        H.log("Action", "%s: %s is not usable -- nothing taken", H.nameOf(self.character), tostring(ft))
        return false
    end
    -- too early or nothing to treat: keep the herb
    local st = H.Server.stateOf(self.character)
    local c, course = st.course[g], H.MEDS[g].course
    if H.on() and not st.done[g] and not (c and c.t < course.every) and H.Engine.useful(st, g) then
        inv:Remove(self.item)
        if isServer and isServer() then sendRemoveItemFromContainer(inv, self.item) end
        H.Server.take(self.character, ft, "medicine menu")
    else
        H.log("Action", "%s: %s not needed now -- kept", H.nameOf(self.character), ft)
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
