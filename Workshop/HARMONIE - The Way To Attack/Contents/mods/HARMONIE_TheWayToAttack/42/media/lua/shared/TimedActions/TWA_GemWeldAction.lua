--============================================================================
-- TWA 1.8.1 -- weld repair through a Topaz (TWAGemWeld). Every world change
-- is in complete() (server in multiplayer); constructor parameters are game
-- objects only.
--============================================================================
require "TimedActions/ISBaseTimedAction"
require "HARMONIE_TWA_GemWeld"

TWA_GemWeldAction = ISBaseTimedAction:derive("TWA_GemWeldAction")

function TWA_GemWeldAction:isValid()
    if not self.character or not self.weapon then return false end
    if isClient() and not isServer() and self.twaStarted then return true end
    return (TWAGemWeld.check(self.character, self.weapon))
end

function TWA_GemWeldAction:start()
    self.twaStarted = true
    self:setActionAnim(CharacterActionAnims.Craft)
    if not isServer() and self.character.playSound then self.sound = self.character:playSound("BlowTorch") end
end

function TWA_GemWeldAction:update()
    self.character:setMetabolicTarget(Metabolics.UsingTools)
end

function TWA_GemWeldAction:stopSound()
    if self.sound and self.character.stopOrTriggerSound then self.character:stopOrTriggerSound(self.sound) end
    self.sound = nil
end

function TWA_GemWeldAction:stop()
    self:stopSound()
    ISBaseTimedAction.stop(self)
end

function TWA_GemWeldAction:perform()
    self:stopSound()
    ISBaseTimedAction.perform(self)
end

function TWA_GemWeldAction:complete()
    return TWAGemWeld.doRepair(self.character, self.weapon) ~= nil
end

function TWA_GemWeldAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 200 + 100 * TWAGemWeld.size(self.weapon)
end

function TWA_GemWeldAction:new(character, weapon)
    local o = ISBaseTimedAction.new(self, character)
    o.weapon = weapon
    o.maxTime = o:getDuration()
    o.stopOnWalk = true
    o.stopOnRun = true
    return o
end

if TWALogAction then TWALogAction(TWA_GemWeldAction, "GemWeld") end
