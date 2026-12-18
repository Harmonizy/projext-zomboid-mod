--============================================================================
-- GTP Survivor Collection tab: client side -- the state copy, asking the
-- authority (server, or this game in single player), halo lines, and the
-- right-click on a carried item that fills an empty slot ("Hand in to the
-- collection").
--============================================================================

require "HARMONIEGardenToPlate/Collection/COL_Core"
require "HARMONIEGardenToPlate/Collection/COL_Server"
local COL = HARMONIE_COL
local call, log = COL.call, COL.log

COL.mine = COL.mine or nil

function COL.send(command, args)
    local p = getPlayer and getPlayer()
    if not p then return end
    args = args or {}
    if isClient and isClient() then
        sendClientCommand(p, COL.NET, command, args)
    else
        COL.Server.handle(p, command, args)
    end
end

function COL.onState(data)
    COL.mine = data
    COL.gen = (COL.gen or 0) + 1
    -- the server's clock may differ: keep the offset for buff timers
    COL.clockOffset = (tonumber(data.now) or COL.nowMs()) - COL.nowMs()
    if COL.Window and COL.Window.instance then COL.Window.instance.dirty = true end
end
function COL.serverNow() return COL.nowMs() + (COL.clockOffset or 0) end

local function halo(text, good)
    local p = getPlayer and getPlayer()
    if not (p and HaloTextHelper) then return end
    local fn = good and (HaloTextHelper.addGoodText or HaloTextHelper.addText) or (HaloTextHelper.addBadText or HaloTextHelper.addText)
    if fn then pcall(fn, p, text) end
end
function COL.catName(id) return getText("IGUI_COL_Cat_" .. tostring(id)) end
function COL.onMsg(m)
    local key = tostring(m.key or "")
    local a1, a2 = m.a1, m.a2
    if key == "IGUI_COL_CatDone" or key == "IGUI_COL_BuffOn" then a1 = COL.catName(a1) end
    local text = getText(key, tostring(a1 or ""), tostring(a2 or ""))
    halo(text, not key:find("_Why_", 1, true))
    if COL.Window and COL.Window.instance then COL.Window.instance.note = { text = text, at = COL.nowMs(), bad = key:find("_Why_", 1, true) ~= nil } end
end

if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= COL.NET or type(args) ~= "table" then return end
        if command == "state" then COL.onState(args)
        elseif command == "msg" then COL.onMsg(args) end
    end)
end
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function()
        if not COL.SLOTS then COL.buildIndex() end
        COL.send("ask")
        log("Client", "asked for my collection")
    end)
end

-- ------------------------------------------------------------------ no right-click
-- Owner 2026-12-18: items go into the collection ONLY from the GTP tab
-- (Collection page: an item's card or "Hand in all new"). The item
-- right-click "Hand in to the collection" (GTP 1.14.0-1.14.1) is gone.
log("Client", "collection hand-in: GTP tab only (no item right-click)")
