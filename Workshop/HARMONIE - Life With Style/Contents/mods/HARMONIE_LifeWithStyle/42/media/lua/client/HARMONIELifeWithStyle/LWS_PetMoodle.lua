--[[
    HARMONIE - Life With Style : the stroking moodle (client only)

    LWS 1.5.6 (owner 2026-12-10: "the stroking buff as a moodle -- so I can
    see when I can stroke again and what stroking gave"). The server strokes
    with the game's own reward (LWS_Pets P.petBuff -> IsoPlayer.petAnimal:
    once per game hour, stress / unhappiness / pain / boredom down) and sends
    "PetBuff" { got, gains, left }. This moodle (GOOD side, one level, value
    0.65) shows, until the hour is up: what the last stroke took off and how
    long until a stroke counts again (game minutes + real minutes). When the
    hour is up it goes away = stroke again. Stroking gives no XP.

    Built on MoodleFramework like How to Survive's moodles, but SOFT: Life With
    Style does not require it -- without it, nothing here runs (logged once).
    Every 2 s; texts IGUI_LWS_PetBuff*.
]]--

require "HARMONIELifeWithStyle/LWS_Core"

LWS.PetMoodle = LWS.PetMoodle or {}
local PMo = LWS.PetMoodle
local log = function(...) LWS.log("PetMoodle", ...) end
PMo.NAME = "LWSPetJoy"

local function mfOn()
    return type(MF) == "table" and type(MF.createMoodle) == "function" and type(MF.getMoodle) == "function"
end

local function realMinutes(gameMinutes)
    local ok, mpd = pcall(function() return getGameTime():getMinutesPerDay() end)
    mpd = ok and tonumber(mpd) or 60
    return math.max(0, math.floor(gameMinutes * mpd / 1440 + 0.5))
end

-- the moodle text now: nil when it should be hidden
function PMo.text()
    local b = LWS.Client and LWS.Client.petBuff
    if not b then return nil end
    local gt = getGameTime and getGameTime()
    local h = gt and gt:getWorldAgeHours() or 0
    local leftMin = math.floor(((tonumber(b.untilH) or 0) - h) * 60 + 0.5)
    if leftMin <= 0 then return nil end
    local g = b.gains or {}
    local lines = {}
    if b.got then
        lines[#lines + 1] = LWS.T("IGUI_LWS_PetBuffGot", tostring(g.stress or 0), tostring(g.unhappy or 0), tostring(g.pain or 0), tostring(g.boredom or 0))
    else
        lines[#lines + 1] = LWS.T("IGUI_LWS_PetBuffNone")
    end
    lines[#lines + 1] = LWS.T("IGUI_LWS_PetBuffNext", tostring(leftMin), tostring(realMinutes(leftMin)))
    lines[#lines + 1] = LWS.T("IGUI_LWS_PetBuffHow")
    return table.concat(lines, "\n"), LWS.T("IGUI_LWS_PetBuffTitle")
end

local thresholds = setmetatable({}, { __mode = "k" })
local shown = false
function PMo.update()
    if not mfOn() then return end
    local p = getPlayer and getPlayer()
    if not p then return end
    local ok, m = pcall(MF.getMoodle, PMo.NAME, p:getPlayerNum())
    if not ok or not m then return end
    if not thresholds[m] then
        pcall(m.setThresholds, m, -1, -1, -1, -1, 0.6, 2.0, 2.0, 2.0)
        thresholds[m] = true
    end
    local text, title = PMo.text()
    if not text then
        if shown then shown = false; log("stroking moodle hidden -- a stroke counts again") end
        pcall(m.setValue, m, 0.5)
        return
    end
    pcall(m.setValue, m, 0.65)
    if m.setTitle then pcall(m.setTitle, m, 1, 1, title) end
    if m.setDescription then pcall(m.setDescription, m, 1, 1, text) end
    if not shown then shown = true; log("stroking moodle shown") end
end

if not PMo.installed then
    PMo.installed = true
    if mfOn() then
        local okC, errC = pcall(MF.createMoodle, PMo.NAME)
        log("stroking moodle %s", okC and "made (MoodleFramework)" or ("FAILED: " .. tostring(errC)))
        local last = 0
        if Events and Events.OnTick then
            Events.OnTick.Add(function()
                local now = getTimestampMs and getTimestampMs() or 0
                if now - last < 2000 then return end
                last = now
                local okU, errU = pcall(PMo.update)
                if not okU then LWS.logOnce("petmoodle:err", "PetMoodle", "update FAILED: %s", tostring(errU)) end
            end)
        end
    else
        log("MoodleFramework not active -- no stroking moodle")
    end
end

return PMo
