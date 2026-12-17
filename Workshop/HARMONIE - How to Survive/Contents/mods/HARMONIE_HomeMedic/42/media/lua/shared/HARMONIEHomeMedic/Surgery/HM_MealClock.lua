--[[
    HARMONIE - How to Survive : when did the patient last EAT a meal?
    (HTS 1.3.19, owner 2026-12-17: "taking medicine and alcohol must not
    count as eating -- the patient chokes during surgery").

    The surgery's fasting check (S.fasting) used the hunger stat alone, so a
    patient who simply was not hungry -- or had just swallowed pills or
    drunk for the pain -- counted as "ate recently" (aspiration risk).
    Now: ISEatFoodAction is wrapped (complete on the authority, perform in
    SP / as a fallback) and a REAL meal sets player modData HM_LastMealH
    (world hours): a Food that fills hunger (hunger change below -0.01) and
    is not a pill, a medicine or alcohol. S.fasting asks HM_MealClock.ateWithin.
]]--

HM_MealClock = HM_MealClock or {}
local MC = HM_MealClock
MC.FULL_HOURS = 3    -- a meal counts for this many game hours

local function hours()
    local gt = getGameTime and getGameTime()
    return gt and gt:getWorldAgeHours() or 0
end
local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end

-- a real meal (not a pill, a medicine or alcohol)?
function MC.isMeal(item)
    if not item then return false end
    local ok, food = pcall(function() return instanceof(item, "Food") end)
    if not ok or not food then return false end
    if call(item, "isAlcoholic") == true then return false end
    if (tonumber(call(item, "getAlcoholPower")) or 0) > 0 then return false end
    local ft = tostring(call(item, "getFullType") or "")
    local ftype = tostring(call(item, "getFoodType") or "")
    if ftype == "Pill" or ft:find("Pill") or ft:find("Tablet") or ft:find("Capsule") or ft:find("Syrup") then return false end
    if ft:find("^ExtensiveHealth%.") then return false end
    local hc = tonumber(call(item, "getHungerChange")) or tonumber(call(item, "getHungChange")) or 0
    return hc < -0.01
end

function MC.note(character, item, how)
    if not character or not MC.isMeal(item) then return end
    local md = character:getModData()
    md.HM_LastMealH = hours()
    if HMLogOnce then
        HMLogOnce("meal:" .. tostring(HMLogName and HMLogName(character) or "?") .. ":" .. tostring(math.floor(md.HM_LastMealH)), "Surgery",
            "%s ate a meal (%s, %s) -- counts as a full stomach for %d game h", HMLogName and HMLogName(character) or "?",
            tostring(call(item, "getFullType")), tostring(how), MC.FULL_HOURS)
    end
end

-- ate a real meal within `h` game hours (default FULL_HOURS)?
function MC.ateWithin(character, h)
    local md = character and character.getModData and character:getModData()
    local t = md and tonumber(md.HM_LastMealH)
    if not t then return false end
    return hours() - t <= (h or MC.FULL_HOURS)
end

function MC.install(why)
    if MC.installed then return end
    if not ISEatFoodAction then pcall(require, "TimedActions/ISEatFoodAction") end
    if not ISEatFoodAction then return end
    MC.installed = true
    local A = ISEatFoodAction
    if A.complete then
        local orig = A.complete
        A.complete = function(self, ...)
            pcall(MC.note, self.character, self.item, "complete")
            return orig(self, ...)
        end
    end
    if A.perform then
        local origP = A.perform
        A.perform = function(self, ...)
            -- SP (and an older game without complete): note here too
            if not (isClient and isClient()) then pcall(MC.note, self.character, self.item, "perform") end
            return origP(self, ...)
        end
    end
    print(string.format("[HARMONIE_HM][Surgery] meal clock on ISEatFoodAction (%s): pills, medicine and alcohol do not count as eating", tostring(why)))
end

MC.install("load")
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() MC.install("boot") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() MC.install("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() MC.install("server") end) end
end

return MC
