--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0 -- the character's exercise
    (shared: in multiplayer the server runs the same timed action).

    The game's own exercise action (ISFitnessAction) with the game's own
    animation for the movement (push-ups, squats, sit-ups, burpees, curls),
    but WITHOUT the game's own XP: its exeLooped (the game's "one rep" ->
    Fitness:exerciseRepeat, vanilla XP / endurance / stiffness) is empty here,
    because the XP comes from our minigame through HMLFitServer (owner's
    design 12.2: no XP twice from the same rep). The game's stiffness is added
    there too (HMLFitServer.addStiffness, the game's own incFutureStiffness). It runs until the player finishes (or for 60
    game minutes when the sandbox UnlimitedWorkoutDuration is off); moving,
    exhaustion or Stop end it like the game's own.
]]--

require "TimedActions/ISFitnessAction"

if not ISFitnessAction then
    print("[HARMONIE_MFSFix][Fit] ISFitnessAction is missing -- the fitness exercises have no animation")
    return
end

HMLFitAction = ISFitnessAction:derive("HMLFitAction")

-- the game's rep: no vanilla XP here
function HMLFitAction:exeLooped()
    self.repnb = (self.repnb or 0) + 1
    pcall(function() self:setFitnessSpeed() end)
end

local function told(self, why)
    if self.hmlTold then return end
    self.hmlTold = true
    if HMLFitClient and HMLFitClient.onActionEnd and not (isServer and isServer()) then
        pcall(HMLFitClient.onActionEnd, self.character, self.hmlExercise, why)
    end
end
function HMLFitAction:stop()
    told(self, "stopped")
    ISFitnessAction.stop(self)
end
function HMLFitAction:perform()
    told(self, "ended")
    ISFitnessAction.perform(self)
end

-- admin debug (HMLFitClient.debugOn): the game's action stops at the
-- endurance moodle 3 (ISFitnessUI.enduranceLevelThreshold, read in its
-- isValidStart / update) -- lifted for this action only, put back at once
local function withoutTiredLimit(self, fn)
    if not (self.hmlDebug and ISFitnessUI and ISFitnessUI.enduranceLevelThreshold) then return fn(self) end
    local old = ISFitnessUI.enduranceLevelThreshold
    ISFitnessUI.enduranceLevelThreshold = 99
    local ok, r = pcall(fn, self)
    ISFitnessUI.enduranceLevelThreshold = old
    if not ok then error(r) end
    return r
end
function HMLFitAction:isValidStart() return withoutTiredLimit(self, ISFitnessAction.isValidStart) end
function HMLFitAction:update() return withoutTiredLimit(self, ISFitnessAction.update) end

-- character, our exercise id, game minutes, admin debug
-- (a server that rebuilds the action with the game's own arguments -- character,
-- exercise type, minutes, ... -- passes a vanilla type here: it is used as the animation)
function HMLFitAction:new(character, exId, minutes, debug)
    local e = HMLFit and HMLFit.EXERCISE and HMLFit.EXERCISE[exId]
    local anim = e and e.anim or (FitnessExercises and FitnessExercises.exercisesType and FitnessExercises.exercisesType[exId] and exId) or "squats"
    local data = FitnessExercises and FitnessExercises.exercisesType and FitnessExercises.exercisesType[anim]
    if not data then anim = "squats"; data = FitnessExercises.exercisesType.squats end
    local o = ISFitnessAction.new(self, character, anim, minutes or 600, data, data.type)
    o.hmlExercise = exId
    o.hmlDebug = debug == true
    return o
end

return HMLFitAction
