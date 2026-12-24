--============================================================================
-- HARMONIE - Event Nor Eated 1.0.0: client side -- the copies of the event
-- objects the server sends, its answers, and the right-clicks:
--   an event object  -> "<object>: open" (the window), admins: "remove"
--   anywhere (admin) -> "Event: place ..." > each event > its variants
--============================================================================

require "HARMONIE_EVT/EVT_Core"
require "HARMONIE_EVT/EVT_Server"
local E = HARMONIE_EVT
local call = E.call
E.Client = E.Client or {}
local C = E.Client
C.insts = C.insts or {}
C.gen = C.gen or 0
C.bin = C.bin or {}   -- admins: the removed objects (EVT_Restore.lua summaries)
local function LOG(fmt, ...) E.log("Client", fmt, ...) end

function C.bump(why)
    C.gen = C.gen + 1
    if E.Window and E.Window.instance and E.Window.instance.onData then E.Window.instance:onData(why) end
end
function C.ask(p, why)
    p = p or (getSpecificPlayer and getSpecificPlayer(0))
    if not p or not E.visibleTo(p) then return end
    C.askedAt = E.nowMs()
    E.toServer(p, "list", {})
    LOG("asked the server for the event objects (%s)", tostring(why))
end
function C.list()
    local out = {}
    for _, inst in pairs(C.insts) do out[#out + 1] = inst end
    table.sort(out, function(a, b) return (tonumber(a.id) or 0) < (tonumber(b.id) or 0) end)
    return out
end
function C.nearest(p)
    local best, bd
    local px, py, pz = call(p, "getX") or 0, call(p, "getY") or 0, call(p, "getZ") or 0
    for _, inst in pairs(C.insts) do
        local d = math.abs(px - inst.x) + math.abs(py - inst.y) + math.abs(pz - inst.z) * 50
        if not bd or d < bd then best, bd = inst, d end
    end
    return best
end

local function note(text, bad)
    local p = getSpecificPlayer and getSpecificPlayer(0)
    if p and HaloTextHelper then
        local fn = bad and (HaloTextHelper.addBadText or HaloTextHelper.addText) or (HaloTextHelper.addGoodText or HaloTextHelper.addText)
        if fn then pcall(fn, p, text) end
    end
    if E.Window and E.Window.instance then E.Window.instance.note = { text = text, bad = bad, at = E.nowMs() } end
end
C.note = note

function C.handle(command, args)
    args = type(args) == "table" and args or {}
    if command == "insts" then
        C.insts = {}
        for _, inst in ipairs(args.list or {}) do C.insts[tostring(inst.id)] = inst end
        LOG("%d event object(s) known", #(args.list or {}))
        C.bump("list")
    elseif command == "inst" and args.inst then
        C.insts[tostring(args.inst.id)] = args.inst
        C.bump("inst")
    elseif command == "gone" then
        C.insts[tostring(args.id)] = nil
        C.bump("gone")
    elseif command == "bin" then
        C.bin = type(args.list) == "table" and args.list or {}
        C.bump("bin")
    elseif command == "msg" then
        local text = E.T(tostring(args.key or ""), tostring(args.a1 or ""), tostring(args.a2 or ""))
        note(text, args.bad == true)
        C.bump("msg")
    elseif command == "goalDone" then
        local def = E.def(args.ev)
        local g = def and def.goalById[tostring(args.goal or "")]
        if g then note(E.T("IGUI_EVT_GoalDoneAll", E.T(g.name), tostring(args.user or "?")), false) end
        LOG("goal %s of %s done (last gift by %s)", tostring(args.goal), tostring(args.id), tostring(args.user))
    elseif command == "allDone" then
        local def = E.def(args.ev)
        if def then note(E.T("IGUI_EVT_AllDone", E.T(def.objectName or def.name)), false) end
        LOG("event object %s complete", tostring(args.id))
    end
end
if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module == E.NET then C.handle(command, args) end
    end)
end
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function() C.ask(nil, "game start") end)
end

-- ------------------------------------------------------------------ right-clicks
local function eventObjectIn(worldObjects)
    for _, o in ipairs(worldObjects or {}) do
        if E.isEventObject(o) then return o end
        local sq = call(o, "getSquare")
        local objs = sq and call(sq, "getObjects")
        if objs then
            for i = 0, objs:size() - 1 do
                local x = objs:get(i)
                if E.isEventObject(x) then return x end
            end
        end
    end
    return nil
end
local function squareOf(worldObjects)
    for _, o in ipairs(worldObjects or {}) do
        local sq = call(o, "getSquare")
        if sq then return sq end
    end
    return nil
end
function C.worldMenu(playerNum, context, worldObjects, test)
    if test or not context then return end
    local p = getSpecificPlayer and getSpecificPlayer(playerNum)
    if not p then return end
    local admin = E.isAdmin(p)
    if not E.visibleTo(p) then return end
    local obj = eventObjectIn(worldObjects)
    if obj then
        local m = E.markOf(obj)
        local id = m and tostring(m.id)
        local def = E.def(m and m.ev)
        if not def then return end
        context:addOption(E.T("ContextMenu_EVT_Open", E.T(def.objectName or def.name)), nil, function()
            LOG("right-click: open event object %s", tostring(id))
            if E.Window then E.Window.open(p, id, "goals") end
        end)
        if admin then
            -- one step more than a click: it was pressed by mistake (owner 2026-12-24)
            local top = context:addOption(E.T("ContextMenu_EVT_Remove", E.T(def.objectName or def.name)), nil, nil)
            local sub = ISContextMenu:getNew(context)
            context:addSubMenu(top, sub)
            sub:addOption(E.T("ContextMenu_EVT_RemoveSure"), nil, function()
                LOG("right-click (admin): remove event object %s", tostring(id))
                E.toServer(p, "admin", { id = id, op = "remove" })
            end)
        end
        return
    end
    if not admin or not E.on("Enabled") then return end
    local sq = squareOf(worldObjects)
    if not sq then return end
    local defs = E.list()
    if #defs == 0 then return end
    local top = context:addOption(E.T("ContextMenu_EVT_Place"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(top, sub)
    for _, def in ipairs(defs) do
        local o = sub:addOption(E.T(def.name), nil, nil)
        local vs = ISContextMenu:getNew(sub)
        sub:addSubMenu(o, vs)
        local function looks(menu, full)
            for _, v in ipairs(def.variants) do
                menu:addOption(E.T(v.name), nil, function()
                    LOG("right-click (admin): place %s (%s%s) at %d,%d,%d", def.id, v.id, full and ", complete" or "", sq:getX(), sq:getY(), sq:getZ())
                    E.toServer(p, "place", { ev = def.id, variant = v.id, x = sq:getX(), y = sq:getY(), z = sq:getZ(), full = full })
                end)
            end
        end
        looks(vs, nil)
        -- 1.5.0: the same looks with every goal already done
        local fo = vs:addOption(E.T("ContextMenu_EVT_PlaceFull"), nil, nil)
        local fs = ISContextMenu:getNew(vs)
        vs:addSubMenu(fo, fs)
        looks(fs, true)
    end
end
if Events and Events.OnFillWorldObjectContextMenu then
    Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(C.worldMenu, "EVT"))
end

return C
