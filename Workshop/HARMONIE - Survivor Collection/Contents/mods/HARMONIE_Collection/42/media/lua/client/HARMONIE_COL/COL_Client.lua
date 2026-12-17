--============================================================================
-- HARMONIE - Survivor Collection: client side -- the state copy, asking the
-- authority (server, or this game in single player), halo lines, and the
-- right-clicks: a carried item that fills an empty slot ("Hand in to the
-- collection"), a vending machine ("Shop" / "Make it my shop").
--============================================================================

require "HARMONIE_COL/COL_Core"
require "HARMONIE_COL/COL_Server"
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
function COL.onShop(args)
    if COL.Window and COL.Window.instance then COL.Window.instance.dirty = true end
end

if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= COL.NET or type(args) ~= "table" then return end
        if command == "state" then COL.onState(args)
        elseif command == "msg" then COL.onMsg(args)
        elseif command == "shop" then COL.onShop(args) end
    end)
end
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function()
        if not COL.SLOTS then COL.buildIndex() end
        COL.send("ask")
        log("Client", "asked for my collection")
    end)
end

-- ------------------------------------------------------------------ right-click: items
local function ours(handler, tag)
    return (HARMONIE_Ours or function(f) return f end)(handler, tag)
end
local function invMenu(playerNum, context, items)
    if not COL.on("Enabled") then return end
    local p = getSpecificPlayer(playerNum)
    if not p or not COL.SLOTS then return end
    local mine = COL.mine or { got = {} }
    local list = {}
    for _, v in ipairs(items or {}) do
        local it = (type(v) == "table" and v.items and v.items[1]) or v
        if it and it.getFullType then
            local slot = COL.slotOf(it:getFullType())
            if slot and not (mine.got and mine.got[slot.key]) and not COL.keptWhy(p, it) then list[#list + 1] = it end
        end
    end
    if #list == 0 then return end
    local it = list[1]
    local opt = context:addOption(getText("ContextMenu_COL_HandIn", COL.catName(COL.slotOf(it:getFullType()).cat)), nil, function()
        log("Client", "right-click hand in %s", COL.itemName(it))
        COL.send("submit", { id = it:getID() })
    end)
    opt.colOurs = true
end
-- ------------------------------------------------------------------ right-click: vending machines
local function machineIn(worldObjects)
    for _, o in ipairs(worldObjects or {}) do
        if COL.machineContainer(o) then return o end
        local sq = call(o, "getSquare")
        local objs = sq and call(sq, "getObjects")
        if objs then
            for i = 0, objs:size() - 1 do
                local x = objs:get(i)
                if COL.machineContainer(x) then return x end
            end
        end
    end
    return nil
end
local function worldMenu(playerNum, context, worldObjects, test)
    if test or not COL.on("Enabled") or not COL.on("VendingEnabled") then return end
    local m = machineIn(worldObjects)
    if not m then return end
    local key = COL.machineKey(m)
    if not key or key.i == nil then return end
    local sh = COL.shopOf(m)
    local p = getSpecificPlayer(playerNum)
    if sh and sh.owner then
        local label = sh.owner == COL.userOf(p) and getText("ContextMenu_COL_MyShop") or getText("ContextMenu_COL_Shop", tostring(sh.owner))
        context:addOption(label, nil, function() COL.Window.open(p, "shop", key) end)
    else
        context:addOption(getText("ContextMenu_COL_Claim"), nil, function()
            log("Client", "claim the vending machine at %s,%s,%s", tostring(key.x), tostring(key.y), tostring(key.z))
            COL.send("claim", key)
            COL.Window.open(p, "shop", key)
        end)
    end
end
if Events then
    if Events.OnFillInventoryObjectContextMenu then Events.OnFillInventoryObjectContextMenu.Add(ours(invMenu, "COL")) end
    if Events.OnFillWorldObjectContextMenu then Events.OnFillWorldObjectContextMenu.Add(ours(worldMenu, "COL")) end
end
