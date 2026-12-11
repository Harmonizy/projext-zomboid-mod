--[[
    HARMONIE - Mercenary Is Life: admin tests for the Fitness window (the
    hub's flask button, 000_HARMONIE_AdminTest; owner 2026-11-12: every
    window and tab has one). 2026-12-10: the guns are gone -- the tests are
    the exercise items, the two skills, and a rest (server op mil_rest:
    endurance full, no stiffness).
]]--

local AT = HARMONIE_AdminTest
if not AT then print("[HARMONIE_MFSFix][AdminTests] no HARMONIE_AdminTest -- no admin tests"); return end

local function log(fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    print("[HARMONIE_MFSFix][AdminTests] " .. (ok and s or tostring(fmt)))
end
local function T(k, fb, run) return { key = "IGUI_MIL_Test_" .. k, fallback = fb, run = run } end

-- server (or SP): endurance full, stiffness gone
AT.serverOp("mil_rest", function(p)
    local stats = p:getStats()
    local st = CharacterStat and CharacterStat.ENDURANCE
    if st and stats and stats.set then pcall(function() stats:set(st, 1) end) end
    local bd = p:getBodyDamage()
    local n = 0
    pcall(function()
        local parts = bd:getBodyParts()
        for i = 0, parts:size() - 1 do
            local part = parts:get(i)
            if part.setStiffness then part:setStiffness(0); n = n + 1 end
        end
    end)
    -- and the aches still to come (the game's future stiffness of each area)
    local fit = p.getFitness and p:getFitness()
    if fit and fit.removeStiffnessValue then
        for _, a in ipairs({ "arms", "legs", "chest", "abs" }) do pcall(function() fit:removeStiffnessValue(a) end) end
    end
    log("mil_rest: %s rested (endurance full, stiffness 0 on %d parts, future stiffness cleared)", tostring(p:getUsername()), n)
end)

AT.register("mfs", "*", {
    T("Gear", "Give a barbell and a dumbbell", function(p) AT.give(p, { { "Base.BarBell", 1 }, { "Base.DumbBell", 1 } }) end),
    T("Skills", "Strength and Fitness to 10", function(p) AT.skill(p, "Strength", 10); AT.skill(p, "Fitness", 10) end),
    T("Rest", "Endurance full, no stiffness", function(p) AT.send(p, "mil_rest") end),
    -- switch: every exercise without equipment or limits (HMLFitClient.debugOn)
    T("Free", "Debug: exercise without equipment or limits (on / off)", function(p)
        if HMLFitClient and HMLFitClient.setDebugFree then HMLFitClient.setDebugFree(p, not HMLFitClient.debugFree) end
    end),
})
AT.register("mfs", "fitness", {})
AT.register("mfs", "guide", {})

local function install()
    if not (HMLWorkbench and AT.decorate) then return end
    AT.decorate(HMLWorkbench, {
        mod = "mfs",
        tab = function(win) return win.tab or "fitness" end,
        rect = function(win)
            local list = win:headerButtons()
            local last = list[#list]
            return last.x - last.w - 6, last.y, last.w
        end,
    })
end
if Events and Events.OnGameStart then Events.OnGameStart.Add(install) end
