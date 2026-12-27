--============================================================================
-- How to Survive LITE: the client's copy of the state and what the server says
--============================================================================
require "HARMONIE_HTSL/HTSL_Server"
local H = HARMONIE_HTSL
H.Client = H.Client or {}
local C = H.Client

function C.state(p)
    if H.authority() then return H.Server.stateOf(p) end
    return C.copy
end
function C.send(p, command, args)
    if H.authority() then H.Server.handle(p, command, args or {})
    else sendClientCommand(p, H.NET, command, args or {}) end
end
function C.handle(command, args, p)
    p = p or getSpecificPlayer(0)
    if not p then return end
    if command == "state" then
        if not H.authority() then
            C.copy = H.Engine.fix(args.st)
            -- another mod may send our modData to the server: keep it fresh
            p:getModData()[H.KEY] = C.copy
        end
        C.changed = true
    elseif command == "near" then
        local list = {}
        for _, o in ipairs(type(args.list) == "table" and args.list or {}) do list[#list + 1] = { id = tostring(o.id), name = tostring(o.name), god = o.god == true, st = H.Engine.fix(o.st) } end
        C.others, C.othersAt, C.othersAll = list, getTimestampMs(), args.all == true
    elseif command == "noCold" then
        H.Server.clearVanillaCold(p)
    elseif command == "say" then
        -- only as many arguments as were given (names are keys)
        local a = args.a and H.T(args.a)
        local text = a and H.T(args.key, a, args.b or "") or H.T(args.key)
        p:Say(text)
    else
        H.log("Client", "unknown command %s -- dropped", tostring(command))
    end
end
-- players near you, while the status page is open -> { { id, name, st } }
-- asked every 2 s; an answer older than 6 s is not shown any more
-- all = everybody online (the debug page; the server gives it to admins only)
function C.near(p, all)
    all = all == true
    if not all and (tonumber(H.sv("StatusRange")) or 0) <= 0 then return {} end
    local now = getTimestampMs()
    if now >= (C.lookAt or 0) or C.lookAll ~= all then
        C.lookAt, C.lookAll = now + 2000, all
        C.send(p, "look", { all = all })
    end
    return C.others and C.othersAll == all and now - (C.othersAt or 0) < 6000 and C.others or {}
end

Events.OnServerCommand.Add(function(module, command, args)
    if module == H.NET then C.handle(command, args or {}) end
end)
Events.OnCreatePlayer.Add(function(_, p)
    if not H.authority() then C.copy = nil; C.asked = nil end
    C.others = nil
end)
-- ask once the player is really in the world
Events.EveryOneMinute.Add(function()
    if H.authority() or C.copy or not H.on() then return end
    C.asked = (C.asked or 0) + 1
    if C.asked > 5 then H.logOnce("nohello", "Client", "the server has not answered 5 times -- is the mod on there?"); return end
    local p = getSpecificPlayer(0)
    if p then C.send(p, "hello") end
end)
return C
