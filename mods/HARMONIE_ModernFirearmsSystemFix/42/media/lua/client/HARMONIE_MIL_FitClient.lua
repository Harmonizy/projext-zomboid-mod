--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0, the player's side.

      * the muscles as the server last sent them (HMLFitClient.state, decayed
        locally between messages with the same rules, display only);
      * the chosen exercise, posture (per exercise, this session) and target;
      * Start: hand items / worn bags off like the game's Fitness window,
        the exercise action (HMLFitAction, the game's animation), "begin" to
        the server, the minigame panel (HMLFitGame); Finish / moving / Stop:
        "done", items back on;
      * presets: Zomboid/Lua/HARMONIE_MIL_Postures.txt (this computer), 3 per
        exercise (sandbox SaveCustomPostures);
      * messages from the server: state / began / repResult / ended.
]]--

require "HARMONIE_MIL_FitData"

local F = HMLFit
HMLFitClient = HMLFitClient or {}
local FC = HMLFitClient

local function log(fmt, ...)
    local ok, s = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_MFSFix][FitClient] " .. (ok and s or tostring(fmt)))
end
local function T(key, ...)
    local ok, s = pcall(getText, key, ...)
    if ok and s then return s end
    return key
end
FC.T = T
local function hours()
    local gt = getGameTime and getGameTime()
    return gt and gt:getWorldAgeHours() or 0
end
FC.hours = hours
local function me() return getPlayer and getPlayer() or nil end

FC.state = FC.state or F.newState()
FC.posture = FC.posture or {}        -- exId -> posture
FC.target = FC.target or {}          -- exId -> muscle id
FC.selected = FC.selected or "PushUp"
FC.session = nil                     -- { ex, startMs, reps, xp, lost, pq, last = repResult }

function FC.muscleName(id) return T("IGUI_MIL_M_" .. tostring(id)) end
function FC.exerciseName(id) return T("IGUI_MIL_Ex_" .. tostring(id)) end

function FC.postureOf(exId)
    local p = FC.posture[exId]
    if not p then p = F.cleanPosture(exId, F.startPosture(exId)); FC.posture[exId] = p end
    return p
end
function FC.setPosture(exId, controlId, v)
    local p = FC.postureOf(exId)
    p[controlId] = math.max(0, math.min(1, tonumber(v) or 0.5))
    if FC.session and FC.session.ex == exId then FC.sendPostureSoon = getTimestampMs and getTimestampMs() or 0 end
end

-- the muscles now (a copy decayed to this moment)
function FC.now()
    local s = F.copyState(FC.state)
    F.decay(s, hours())
    return s
end

-- ----------------------------------------------------------------- net
function FC.send(cmd, args)
    local p = me()
    if not p then return end
    args = args or {}
    if isClient and isClient() then
        sendClientCommand(p, F.NET, cmd, args)
    elseif HMLFitServer and HMLFitServer.handle then
        HMLFitServer.handle(p, cmd, args)
    else
        log("no server side: %s dropped", tostring(cmd))
    end
end

local function say(p, text)
    if not p or not text then return end
    if HaloTextHelper and HaloTextHelper.addText then
        pcall(HaloTextHelper.addText, p, text)
    else
        pcall(function() p:Say(text) end)
    end
end

function FC.handle(cmd, args)
    args = type(args) == "table" and args or {}
    if cmd == "state" then
        FC.state = F.unpack(args.s)
        FC.stateAt = getTimestampMs and getTimestampMs() or 0
        -- the same copy in this game's player modData (never transmitted from here):
        -- if the game ever sends the player's modData up, it carries the server's latest
        if isClient and isClient() then
            local p = me()
            if p then pcall(function() p:getModData().HARMONIE_Fit = args.s end) end
        end
    elseif cmd == "began" then
        if FC.session and FC.session.ex == args.ex then
            FC.session.pq = tonumber(args.pq) or FC.session.pq
            if args.debug ~= nil then FC.session.debug = args.debug == true end
        end
    elseif cmd == "repResult" then
        local ses = FC.session
        if ses then
            ses.last = args
            ses.xp = ses.xp + (tonumber(args.total) or 0)
            ses.lost = ses.lost + (tonumber(args.lost) or 0)
            ses.str = (ses.str or 0) + (tonumber(args.str) or 0)
            ses.fit = (ses.fit or 0) + (tonumber(args.fit) or 0)
            ses.van = (ses.van or 0) + (tonumber(args.van) or 0)
        end
        local p = me()
        for _, id in ipairs(type(args.saturated) == "table" and args.saturated or {}) do
            local msg = T("IGUI_MIL_Fit_Saturated", FC.muscleName(id), tostring(math.floor(F.capOf(id))))
            say(p, msg)
            if ses then ses.notes = ses.notes or {}; table.insert(ses.notes, 1, { text = msg, at = getTimestampMs and getTimestampMs() or 0 }) end
            log("%s saturated", tostring(id))
        end
    elseif cmd == "ended" then
        local why = tostring(args.why or "")
        if why == "tired" then say(me(), T("IGUI_MIL_Fit_TooTired")) end
        if FC.session then
            log("the server ended %s (%s)", tostring(FC.session.ex), why)
            FC.stop(me(), "server: " .. why, true)
        end
    end
end

if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= F.NET then return end
        local ok, err = pcall(FC.handle, command, args)
        if not ok then log("server message %s FAILED: %s", tostring(command), tostring(err)) end
    end)
end
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function() FC.send("ask", {}) end)
end

-- ----------------------------------------------------------------- start / stop
local function moodle(p, name)
    local mt = MoodleType and MoodleType[name]
    if not mt then return 0 end
    local ok, v = pcall(function() return p:getMoodles():getMoodleLevel(mt) end)
    return ok and tonumber(v) or 0
end

-- ADMIN DEBUG (owner 2026-12-11: "a debug so an admin can play every
-- exercise's minigame without equipment"): switched in the window's admin
-- test flask. While on (and only for an admin): no equipment, no "too tired /
-- too heavy / too much pain" limits, and the server (which checks the admin
-- again) uses no endurance and adds no stiffness; XP and muscles as usual.
-- Kept in memory only (off after a restart).
FC.debugFree = FC.debugFree or false
function FC.debugOn(p)
    if not FC.debugFree then return false end
    local AT = HARMONIE_AdminTest
    local ok, admin = pcall(function() return AT and AT.isAdmin and AT.isAdmin(p or me()) end)
    return ok and admin == true
end
function FC.setDebugFree(p, on)
    FC.debugFree = on and true or false
    local msg = T(FC.debugFree and "IGUI_MIL_Fit_DebugOn" or "IGUI_MIL_Fit_DebugOff")
    say(p or me(), msg)
    log("admin debug (no equipment / limits / endurance): %s", FC.debugFree and "ON" or "off")
    return FC.debugFree
end

-- why the player can not start now, or nil (the game's own limits)
function FC.blocked(p)
    if not p then return "?" end
    if not F.on("DetailedMuscleSystem") then return T("IGUI_MIL_Fit_SystemOff") end
    if p:getVehicle() then return T("Tooltip_CantDriveAndFitness") end
    if FC.debugOn(p) then
        if p.isClimbing and p:isClimbing() then return T("IGUI_MIL_Fit_Climbing") end
        if not HMLFitAction then return T("IGUI_MIL_Fit_NoAction") end
        return nil
    end
    if moodle(p, "ENDURANCE") > 2 then return T("Tooltip_TooExhaustedFitness") end
    if moodle(p, "HEAVY_LOAD") > 2 then return T("Tooltip_TooHeavyFitness") end
    if moodle(p, "PAIN") > 3 then return T("Tooltip_TooMuchPainFitness") end
    if p.isClimbing and p:isClimbing() then return T("IGUI_MIL_Fit_Climbing") end
    if not HMLFitAction then return T("IGUI_MIL_Fit_NoAction") end
    return nil
end

FC.reequip = nil
function FC.start(p, exId)
    p = p or me()
    local why = FC.blocked(p)
    if why then log("start %s refused: %s", tostring(exId), why); return false, why end
    local e = F.EXERCISE[exId]
    if not e then return false, T("IGUI_MIL_Fit_NoExercise") end
    if FC.session then FC.stop(p, "another exercise") end
    local pn = p:getPlayerNum()
    local back = {}
    local ok, err = pcall(function()
        local prim, sec = p:getPrimaryHandItem(), p:getSecondaryHandItem()
        local both = prim ~= nil and p:isItemInBothHands(prim)
        if both then back[#back + 1] = { "twohands", prim }
        else
            if prim then back[#back + 1] = { "primary", prim } end
            if sec then back[#back + 1] = { "secondary", sec } end
        end
        if prim then ISInventoryPaneContextMenu.unequipItem(prim, pn) end
        if sec and not both then ISInventoryPaneContextMenu.unequipItem(sec, pn) end
        local worn = p:getWornItems()
        for i = 0, worn:size() - 1 do
            local it = worn:get(i):getItem()
            if it and instanceof(it, "InventoryContainer") then
                back[#back + 1] = { "clothing", it }
                ISTimedActionQueue.add(ISUnequipAction:new(p, it, 50))
            end
        end
        local minutes = F.on("UnlimitedWorkoutDuration") and 600 or 60
        local action = HMLFitAction:new(p, exId, minutes, FC.debugOn(p))
        ISTimedActionQueue.addGetUpAndThen(p, action)
    end)
    if not ok then log("start %s FAILED: %s", tostring(exId), tostring(err)); return false, tostring(err) end
    FC.reequip = back
    local dbg = FC.debugOn(p)
    FC.session = { ex = exId, startMs = getTimestampMs and getTimestampMs() or 0, reps = 0, xp = 0, lost = 0,
        pq = F.postureQuality(exId, FC.postureOf(exId)), debug = dbg }
    FC.send("begin", { ex = exId, posture = FC.postureOf(exId), target = FC.target[exId], debug = dbg or nil })
    log("start %s (%d item(s) to put back)", exId, #back)
    if HMLFitGame and HMLFitGame.open then HMLFitGame.open(p) end
    return true
end

local function putBack(p)
    local back = FC.reequip
    FC.reequip = nil
    if not back or not p then return end
    local pn = p:getPlayerNum()
    for _, e in ipairs(back) do
        local kind, item = e[1], e[2]
        pcall(function()
            if kind == "primary" then ISWorldObjectContextMenu.equip(p, p:getPrimaryHandItem(), item, true, false)
            elseif kind == "secondary" then ISWorldObjectContextMenu.equip(p, p:getSecondaryHandItem(), item, false, false)
            elseif kind == "twohands" then ISWorldObjectContextMenu.equip(p, p:getPrimaryHandItem(), item, true, true)
            else ISInventoryPaneContextMenu.wearItem(item, pn) end
        end)
    end
    log("%d item(s) put back", #back)
end

-- the current exercise action, or nil
function FC.currentAction(p)
    local ok, q = pcall(ISTimedActionQueue.getTimedActionQueue, p)
    local a = ok and q and q.queue and q.queue[1] or nil
    if a and (a.Type == "HMLFitAction" or a.Type == "ISFitnessAction") then return a end
    return nil
end

-- Finish / Stop (fromServer: the server already closed it)
function FC.stop(p, why, fromServer)
    p = p or me()
    local ses = FC.session
    FC.session = nil
    if ses and not fromServer then FC.send("done", {}) end
    local a = p and FC.currentAction(p)
    if a then
        pcall(function() p:setVariable("ExerciseStarted", false) end)
        pcall(function() a.action:forceStop() end)
    end
    putBack(p)
    if HMLFitGame and HMLFitGame.instance then pcall(function() HMLFitGame.instance:close() end) end
    if ses then log("%s finished (%s): %d rep(s), %.1f XP, %.1f lost", ses.ex, tostring(why), ses.reps, ses.xp, ses.lost) end
end

-- the action ended by itself (moving, exhausted, time) -- not while resting
function FC.onActionEnd(p, exId, why)
    if FC.session and FC.session.ex == exId and not FC.session.paused then FC.stop(p, "action " .. tostring(why)) end
end

-- REST (owner 2026-12-11: "resting should stop the animation"): the exercise
-- action stops (the character stands still), the session and the panel stay;
-- Continue queues the action again. The server session is not touched: a rep
-- after the pause counts at most HMLFit.REP_MAX_SEC.
function FC.pause(p)
    p = p or me()
    local ses = FC.session
    if not ses or ses.paused then return false end
    ses.paused = true
    local a = p and FC.currentAction(p)
    if a then
        pcall(function() p:setVariable("ExerciseStarted", false) end)
        pcall(function() a.action:forceStop() end)
    end
    log("rest: %s paused, the exercise animation stopped", tostring(ses.ex))
    return true
end
function FC.resume(p)
    p = p or me()
    local ses = FC.session
    if not ses or not ses.paused then return false end
    local why = FC.blocked(p)
    if why then say(p, why); log("continue %s refused: %s", tostring(ses.ex), why); return false, why end
    local ok, err = pcall(function()
        local minutes = F.on("UnlimitedWorkoutDuration") and 600 or 60
        ISTimedActionQueue.addGetUpAndThen(p, HMLFitAction:new(p, ses.ex, minutes, ses.debug))
    end)
    if not ok then log("continue %s FAILED: %s", tostring(ses.ex), tostring(err)); return false, tostring(err) end
    ses.paused = false
    log("continue: %s again", tostring(ses.ex))
    return true
end

-- the minigame's results
function FC.rep(q)
    local ses = FC.session
    if not ses then return end
    ses.reps = ses.reps + 1
    FC.send("rep", { mq = q.mq, rq = q.rq, form = q.form })
end
function FC.hold(sec, q, form)
    if not FC.session then return end
    FC.send("hold", { sec = sec, q = q, form = form })
end

-- a posture change during the exercise reaches the server once it settles (0.6 s)
function FC.tick()
    local t = FC.sendPostureSoon
    local now = getTimestampMs and getTimestampMs() or 0
    if t and now - t > 600 and FC.session then
        FC.sendPostureSoon = nil
        FC.send("posture", { posture = FC.postureOf(FC.session.ex), target = FC.target[FC.session.ex] })
        FC.session.pq = F.postureQuality(FC.session.ex, FC.postureOf(FC.session.ex))
    end
end
if Events and Events.OnTick then Events.OnTick.Add(function() pcall(FC.tick) end) end

-- ----------------------------------------------------------------- presets
FC.PRESET_FILE = "HARMONIE_MIL_Postures.txt"
FC.PRESET_SLOTS = 3
FC.presets = nil   -- exId -> { [slot] = posture }
function FC.loadPresets()
    if FC.presets then return FC.presets end
    FC.presets = {}
    if not getFileReader then return FC.presets end
    local ok, reader = pcall(getFileReader, FC.PRESET_FILE, true)
    if not ok or not reader then return FC.presets end
    pcall(function()
        local line = reader:readLine()
        while line do
            local ex, slot, rest = line:match("^([%w_]+)|(%d+)|(.*)$")
            if ex and F.EXERCISE[ex] then
                local p = {}
                for k, v in rest:gmatch("([%w_]+)=([%d%.]+)") do p[k] = tonumber(v) end
                FC.presets[ex] = FC.presets[ex] or {}
                FC.presets[ex][tonumber(slot)] = F.cleanPosture(ex, p)
            end
            line = reader:readLine()
        end
    end)
    pcall(function() reader:close() end)
    return FC.presets
end
function FC.savePresets()
    if not getFileWriter or not FC.presets then return end
    local ok, w = pcall(getFileWriter, FC.PRESET_FILE, true, false)
    if not ok or not w then return end
    pcall(function()
        for ex, slots in pairs(FC.presets) do
            for slot, p in pairs(slots) do
                local parts = {}
                for k, v in pairs(p) do parts[#parts + 1] = k .. "=" .. string.format("%.3f", v) end
                table.sort(parts)
                w:write(ex .. "|" .. tostring(slot) .. "|" .. table.concat(parts, ";") .. "\n")
            end
        end
    end)
    pcall(function() w:close() end)
end
function FC.savePreset(exId, slot)
    if not F.on("SaveCustomPostures") then return false end
    FC.loadPresets()
    FC.presets[exId] = FC.presets[exId] or {}
    local p = {}
    for k, v in pairs(FC.postureOf(exId)) do p[k] = v end
    FC.presets[exId][slot] = p
    FC.savePresets()
    log("posture preset %d saved for %s", slot, exId)
    return true
end
function FC.loadPreset(exId, slot)
    local s = FC.loadPresets()[exId]
    local p = s and s[slot]
    if not p then return false end
    for k, v in pairs(p) do FC.setPosture(exId, k, v) end
    log("posture preset %d loaded for %s", slot, exId)
    return true
end

return FC
