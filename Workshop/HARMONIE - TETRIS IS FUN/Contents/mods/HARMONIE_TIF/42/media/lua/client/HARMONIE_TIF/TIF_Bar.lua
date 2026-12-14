--[[
    HARMONIE - TETRIS IS FUN: TIF's functions in the game's own button bar
    under the inventory and loot windows (1.3.0).

    Owner 2026-12-14: "buttons like vanilla's 'Transfer all' from our mod in
    the bar at the bottom too, not only in the tab -- the functions, not a
    button that opens the window; search too would be good" + "whatever is
    possible, do it".

    B42 builds that bar from handler lists (vanilla client/ISUI/
    InventoryWindow/ISInventoryWindowContainerControls.lua and
    LootWindow/ISLootWindowContainerControls.lua): every update the bar asks
    each handler shouldBeVisible() / getControl() and calls perform() on a
    click. We add our own handlers with AddHandler / AddFloorHandler -- the
    same way the game adds Transfer all, Take all, Stove toggle...

      inventory window (the container shown there -> the loot window's one)
        all, matching, found (search), quick stack nearby, route, refill, pack
      loot window (the container shown there -> my main inventory)
        take all, take matching, take found (from every reachable box), route
        from here, pack this box
      both: search (the game's text box: TIF's search words), clear, stop

    Every move is the same planner + queue as the TIF window (protection,
    reserve, Tetris room, one ISInventoryTransferAction at a time). Before a
    move we read the containers within reach once (BR.scan), never every
    frame: shouldBeVisible only looks at cheap things. A move of more items
    than the setting previewOver asks first (the game's yes / no box). The
    result is a halo line. Off: setting "barButtons" or sandbox EnableTIF.
]]--

require "HARMONIE_TIF/TIF_Window"
require "HARMONIE_TIF/TIF_Transfer"
require "HARMONIE_TIF/TIF_Search"
require "HARMONIE_TIF/TIF_Warehouse"
require "HARMONIE_TIF/TIF_Pack"
require "HARMONIE_TIF/TIF_Refill"

local TIF = HARMONIE_TIF
local T = TIF.T
local call = TIF.call

local BR = {}
TIF.Bar = BR
BR.query = BR.query or {}        -- playerNum -> current search text
BR.found = BR.found or {}        -- playerNum -> { n, gen }
BR.ICON = "media/textures/TIF/"

local function log(fmt, ...) TIF.log("Bar", fmt, ...) end

-- ------------------------------------------------------------------ helpers
function BR.on()
    return TIF.sv("EnableTIF") ~= false and TIF.get("barButtons") ~= false
end

function BR.say(player, text)
    log("%s", tostring(text))
    local shown = HaloTextHelper and HaloTextHelper.addText and pcall(HaloTextHelper.addText, player, tostring(text))
    if not shown and player and player.Say then pcall(function() player:Say(tostring(text)) end) end
end

local function lootContainer(playerNum)
    local page = getPlayerLoot and getPlayerLoot(playerNum)
    return page and page.inventoryPane and page.inventoryPane.inventory or nil
end

local function isEmpty(c)
    if not c then return true end
    local v = call(c, "isEmpty")
    if v ~= nil then return v == true end
    local items = call(c, "getItems")
    return (tonumber(call(items, "size")) or 0) == 0
end

local function kindOf(c, player)
    if c == call(player, "getInventory") then return "inv" end
    if call(c, "getType") == "floor" then return "floor" end
    if call(c, "getVehiclePart") then return "vehicle" end
    return "box"
end

local function carriedC(player, c)
    if c == call(player, "getInventory") then return true end
    local holder = call(c, "getContainingItem")
    return holder ~= nil and call(holder, "isInPlayerInventory") == true
end

local function order(a, b)
    if (a.carried and 1 or 0) ~= (b.carried and 1 or 0) then return a.carried == true end
    return (a.dist or 0) < (b.dist or 0)
end

-- read every container within reach (carried + what the loot window lists)
-- ONCE, for one click. Far containers are not read here; an open TIF window
-- is asked to look again afterwards.
function BR.scan(player, why)
    local SC = TIF.Scan
    local t0 = TIF.now()
    local list = {}
    local ok, err = pcall(function()
        for _, e in ipairs(SC.collect(player)) do
            if e.reach or e.carried then
                local okR = pcall(SC.read, player, e)
                if okR then list[#list + 1] = e end
            end
        end
    end)
    if not ok then TIF.logOnce("barscan", "Bar", "reading the containers FAILED: %s", tostring(err)) end
    table.sort(list, order)
    SC.list = list
    SC.gen = (SC.gen or 0) + 1
    if SC.want and SC.dirty then SC.dirty("bar", 0) end
    TIF.debug("Bar", "scan for %s: %d container(s), %d ms", tostring(why), #list, TIF.now() - t0)
    return list
end

-- the scan entry of a container (made and read here when the player's
-- "look in" settings left it out of the scan)
function BR.entryFor(player, c)
    if not c then return nil end
    for _, e in ipairs(TIF.Scan.list or {}) do if e.c == c then return e end end
    local carried = carriedC(player, c)
    local e = { c = c, kind = kindOf(c, player), reach = true, carried = carried, dist = 0, depth = carried and 1 or nil }
    e.name = TIF.Scan.containerName(e.c, e.kind)
    e.key = tostring(c)
    if TIF.Labels and TIF.Labels.apply then pcall(TIF.Labels.apply, e) end
    pcall(TIF.Scan.read, player, e)
    return e
end

-- ask first when the move is big (setting previewOver), then queue it
function BR.run(player, plan, label)
    if plan.err then BR.say(player, T("IGUI_TIF_Why_" .. tostring(plan.err))); return end
    if #plan.moves == 0 then BR.say(player, T("IGUI_TIF_NothingToMove")); return end
    local go = function()
        if TIF.Queue.start(player, plan) then
            BR.watch = { player = player }
            BR.say(player, T("IGUI_TIF_Started", tostring(#plan.moves)))
            log("%s: %d move(s), %d protected, %d no room", tostring(label), #plan.moves, #(plan.prot or {}), #(plan.nospace or {}))
        end
    end
    local over = tonumber(TIF.get("previewOver")) or 10
    if over >= 0 and #plan.moves > over and ISModalDialog then
        local core = getCore()
        local w, h = 380, 130
        local text = T("IGUI_TIF_Bar_Ask", tostring(#plan.moves), tostring(#(plan.prot or {})), tostring(#(plan.nospace or {})))
        local dlg = ISModalDialog:new(math.floor(core:getScreenWidth() / 2 - w / 2), math.floor(core:getScreenHeight() / 2 - h / 2), w, h,
            text, true, nil, function(_, button)
                if button and button.internal == "YES" then go() else log("%s: not confirmed", tostring(label)) end
            end, call(player, "getPlayerNum") or 0)
        dlg:initialise()
        dlg:addToUIManager()
        return
    end
    go()
end

-- several "selected" plans (one per source container) as one
local function mergePlans(plans)
    local merged = { op = "selected", moves = {}, prot = {}, nospace = {}, skipped = {}, why = {} }
    for _, p in ipairs(plans) do
        for _, k in ipairs({ "moves", "prot", "nospace", "skipped" }) do
            for _, v in ipairs(p[k] or {}) do merged[k][#merged[k] + 1] = v end
        end
        merged.err = merged.err or p.err
    end
    if #merged.moves > 0 then merged.err = nil end
    return merged
end

-- ------------------------------------------------------------------ search
function BR.foundItems(player, playerNum, where)
    local q = BR.query[playerNum]
    if not q or q == "" then return {} end
    local out = {}
    for _, m in ipairs(TIF.Search.filter(TIF.Scan.allItems(), q)) do
        local e = m.entry
        if e and (where == "all" or (where == "world" and not e.carried) or (where == m.cont)) then out[#out + 1] = m end
    end
    return out
end

-- select a container in the game's inventory / loot window
local function selectIn(page, c)
    if not page or not page.backpacks or not page.selectContainer then return false end
    for _, b in ipairs(page.backpacks) do
        if b.inventory == c then pcall(page.selectContainer, page, b); return true end
    end
    return false
end

function BR.search(player, playerNum, q)
    q = tostring(q or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if q == "" then
        BR.query[playerNum] = nil
        BR.say(player, T("IGUI_TIF_Bar_Cleared"))
        return
    end
    BR.query[playerNum] = q
    BR.scan(player, "search")
    local found = BR.foundItems(player, playerNum, "all")
    BR.found[playerNum] = #found
    if #found == 0 then BR.say(player, T("IGUI_TIF_Bar_FoundNone", q)); return end
    -- count per container, most first
    local per, order2 = {}, {}
    for _, m in ipairs(found) do
        local e = m.entry
        if not per[e] then per[e] = 0; order2[#order2 + 1] = e end
        per[e] = per[e] + 1
    end
    table.sort(order2, function(a, b) return per[a] > per[b] end)
    local parts = {}
    for i = 1, math.min(3, #order2) do parts[#parts + 1] = tostring(order2[i].name) .. " x" .. per[order2[i]] end
    if #order2 > 3 then parts[#parts + 1] = "..." end
    BR.say(player, T("IGUI_TIF_Bar_Found", tostring(#found), table.concat(parts, ", ")))
    -- show the best place in the game's windows
    for _, e in ipairs(order2) do
        if not e.carried and selectIn(getPlayerLoot(playerNum), e.c) then break end
    end
    for _, e in ipairs(order2) do
        if e.carried and selectIn(getPlayerInventory(playerNum), e.c) then break end
    end
    log("search \"%s\": %d item(s) in %d container(s)", q, #found, #order2)
end

function BR.askSearch(player, playerNum)
    if not ISTextBox then return end
    local core = getCore()
    local w, h = 340, 120
    local box = ISTextBox:new(math.floor(core:getScreenWidth() / 2 - w / 2), math.floor(core:getScreenHeight() / 2 - h / 2), w, h,
        T("IGUI_TIF_Bar_SearchTitle"), BR.query[playerNum] or "", nil, function(_, button)
            if button and button.internal == "OK" then
                local ok, txt = pcall(function() return button.parent.entry:getText() end)
                if ok then BR.search(player, playerNum, txt) end
            end
        end, playerNum)
    box:initialise()
    box:addToUIManager()
end

-- ------------------------------------------------------------------ the ops
-- side "inv": src = the inventory window's container, dst = the loot window's
-- side "loot": src = the loot window's container, dst = my main inventory
BR.OPS = {}
local OPS = BR.OPS

local function ends(h, side)
    local player = h.playerObj
    local src, dst
    if side == "inv" then
        src, dst = h.container, lootContainer(h.playerNum)
    else
        src, dst = h.container, call(player, "getInventory")
    end
    return src, dst
end

local function moveOp(op, side)
    return {
        icon = (op == "all") and "tif_moveall" or "tif_matching",
        tip = "IGUI_TIF_BarTip_" .. (side == "inv" and "Inv" or "Loot") .. (op == "all" and "All" or "Matching"),
        visible = function(h)
            local src, dst = ends(h, side)
            return src ~= nil and dst ~= nil and src ~= dst and not isEmpty(src)
        end,
        perform = function(h)
            local player = h.playerObj
            local src, dst = ends(h, side)
            BR.scan(player, op)
            local s, d = BR.entryFor(player, src), BR.entryFor(player, dst)
            if d and d.unsearched then BR.say(player, T("IGUI_TIF_Why_Unsearched")); return end
            if s and s.unsearched then BR.say(player, T("IGUI_TIF_Why_Unsearched")); return end
            local plan = TIF.Plan.make(op, { src = s, dst = d, fillOnly = TIF.get("fillStackOnly"), player = player })
            BR.run(player, plan, side .. " " .. op)
        end,
    }
end
OPS.invAll = moveOp("all", "inv")
OPS.invMatching = moveOp("matching", "inv")
OPS.lootAll = moveOp("all", "loot")
OPS.lootMatching = moveOp("matching", "loot")

OPS.quick = {
    icon = "tif_quick", tip = "IGUI_TIF_BarTip_Quick",
    visible = function(h) return TIF.sv("AllowQuickStackNearby") ~= false and not isEmpty(h.container) end,
    perform = function(h)
        local player = h.playerObj
        BR.scan(player, "quick")
        local plan = TIF.Plan.make("quick", { sources = { BR.entryFor(player, h.container) }, fillOnly = TIF.get("fillStackOnly"), player = player })
        if #plan.moves == 0 and (plan.targets or 0) == 0 then BR.say(player, T("IGUI_TIF_Bar_NoBoxNear")); return end
        BR.run(player, plan, "quick stack")
    end,
}

OPS.route = {
    icon = "tif_route", tip = "IGUI_TIF_BarTip_Route",
    visible = function(h)
        if not TIF.sv("AllowSmartRouting") or isEmpty(h.container) then return false end
        local RT = TIF.Routing
        return RT ~= nil and (TIF.get("routeFallback") or (RT.activeCount and RT.activeCount() > 0))
    end,
    perform = function(h)
        local player = h.playerObj
        BR.scan(player, "route")
        local plan = TIF.Routing.plan(BR.entryFor(player, h.container), player)
        BR.run(player, plan, "route")
    end,
}

OPS.refill = {
    icon = "tif_refill", tip = "IGUI_TIF_BarTip_Refill",
    visible = function(h) return TIF.sv("AllowDrainableRefill") ~= false and not isEmpty(h.container) end,
    perform = function(h)
        local player = h.playerObj
        BR.scan(player, "refill")
        local plan = TIF.Refill.plan(BR.entryFor(player, h.container), player)
        if plan.err then BR.say(player, T("IGUI_TIF_RefillWhy_" .. tostring(plan.err))); return end
        if #plan.moves == 0 then BR.say(player, T("IGUI_TIF_RefillWhy_NothingToRefill")); return end
        if TIF.Queue.start(player, plan) then
            BR.watch = { player = player }
            BR.say(player, T("IGUI_TIF_Started", tostring(#plan.moves)))
            log("refill: %d step(s)", #plan.moves)
        end
    end,
}

OPS.pack = {
    icon = "tif_pack", tip = "IGUI_TIF_BarTip_Pack",
    tipArgs = function() return T("IGUI_TIF_PackMode_" .. tostring(TIF.get("packMode") or "compact")) end,
    visible = function(h)
        if BR.tetris == nil then BR.tetris = TIF.tetrisOn() end   -- mods do not change in a session
        return BR.tetris and TIF.sv("AllowAutoPacking") ~= false and call(h.container, "getType") ~= "floor" and not isEmpty(h.container)
    end,
    perform = function(h)
        local player = h.playerObj
        BR.scan(player, "pack")
        local e = BR.entryFor(player, h.container)
        local plan = TIF.Pack.plan(e, h.playerNum, TIF.get("packMode") or "compact")
        if plan.err then BR.say(player, T("IGUI_TIF_PackWhy_" .. tostring(plan.err))); return end
        local ok, why, res = TIF.Pack.apply(plan)
        if ok then
            if plan.mode == "merge" then BR.say(player, T("IGUI_TIF_MergeDone", tostring(res and res.merged or 0)))
            else BR.say(player, T("IGUI_TIF_PackDone", tostring(res and res.moved or 0))) end
        else
            BR.say(player, T("IGUI_TIF_PackWhy_" .. tostring(why or plan.err)))
        end
    end,
}

OPS.search = {
    icon = "tif_search", tip = "IGUI_TIF_BarTip_Search",
    visible = function(h) return true end,
    perform = function(h) BR.askSearch(h.playerObj, h.playerNum) end,
}

OPS.clear = {
    text = function(h) return "\"" .. tostring(BR.query[h.playerNum]) .. "\"  x" end,
    tip = "IGUI_TIF_BarTip_Clear",
    visible = function(h) return BR.query[h.playerNum] ~= nil end,
    perform = function(h) BR.search(h.playerObj, h.playerNum, "") end,
}

-- what the search found: here -> the open container (inventory window) /
-- every reachable box -> my inventory (loot window)
local function foundOp(side)
    return {
        icon = "tif_selected", tip = side == "inv" and "IGUI_TIF_BarTip_InvFound" or "IGUI_TIF_BarTip_LootFound",
        visible = function(h)
            if not BR.query[h.playerNum] then return false end
            if side == "inv" then
                local src, dst = ends(h, side)
                return dst ~= nil and src ~= dst
            end
            return true
        end,
        perform = function(h)
            local player = h.playerObj
            BR.scan(player, "found")
            local plans = {}
            if side == "inv" then
                local src, dst = ends(h, side)
                local items = BR.foundItems(player, h.playerNum, src)
                if #items == 0 then BR.say(player, T("IGUI_TIF_Bar_FoundNone", BR.query[h.playerNum])); return end
                plans[1] = TIF.Plan.make("selected", { src = BR.entryFor(player, src), dst = BR.entryFor(player, dst), items = items, player = player })
            else
                local inv = BR.entryFor(player, call(player, "getInventory"))
                local by, order3 = {}, {}
                for _, m in ipairs(BR.foundItems(player, h.playerNum, "world")) do
                    if m.entry.reach and not m.entry.unsearched then
                        if not by[m.entry] then by[m.entry] = {}; order3[#order3 + 1] = m.entry end
                        local l = by[m.entry]
                        l[#l + 1] = m
                    end
                end
                if #order3 == 0 then BR.say(player, T("IGUI_TIF_Bar_FoundNone", BR.query[h.playerNum])); return end
                for _, e in ipairs(order3) do
                    plans[#plans + 1] = TIF.Plan.make("selected", { src = e, dst = inv, items = by[e], player = player })
                end
            end
            BR.run(player, mergePlans(plans), side .. " found")
        end,
    }
end
OPS.invFound = foundOp("inv")
OPS.lootFound = foundOp("loot")

OPS.stop = {
    icon = "tif_stop", tip = "IGUI_TIF_BarTip_Stop",
    tipArgs = function() return tostring(#(TIF.Queue.list or {})) end,
    visible = function(h) return TIF.Queue.running == true end,
    perform = function(h) TIF.Queue.stop("bar stop button") end,
}

-- which ops each bar shows, in order
BR.INV = { "stop", "invAll", "invMatching", "invFound", "quick", "route", "refill", "pack", "search", "clear" }
BR.LOOT = { "stop", "lootAll", "lootMatching", "lootFound", "route", "pack", "search", "clear" }

-- ------------------------------------------------------------------ controls
BR.TEAL = { r = 0.10, g = 0.30, b = 0.32 }
function BR.visible(h, id)
    if not BR.on() or not h.container or not h.playerObj then return false end
    local op = OPS[id]
    if not op then return false end
    if id ~= "stop" and id ~= "search" and id ~= "clear" and TIF.Queue.running then return false end
    return op.visible(h) == true
end

function BR.control(h, id)
    local op = OPS[id]
    local btn
    if op.text then
        btn = h:getButtonControl(op.text(h))
    elseif not h.control then
        local tex = getTexture(BR.ICON .. op.icon .. ".png")
        if tex then btn = h:getImageButtonControl(BR.ICON .. op.icon .. ".png")
        else btn = h:getButtonControl(T(op.tip .. "_Short")) end
    else
        btn = h.control
    end
    if not h.tifStyled then
        h.tifStyled = true
        btn:setBackgroundRGBA(BR.TEAL.r, BR.TEAL.g, BR.TEAL.b, 0.55)
        btn:setBackgroundColorMouseOverRGBA(BR.TEAL.r * 2, BR.TEAL.g * 2, BR.TEAL.b * 2, 0.75)
        btn:setBorderRGBA(0.30, 0.75, 0.70, 0.9)
    end
    local tip = op.tipArgs and T(op.tip, op.tipArgs(h)) or T(op.tip)
    if id == "search" and BR.query[h.playerNum] then tip = tip .. "\n" .. T("IGUI_TIF_Bar_SearchNow", BR.query[h.playerNum]) end
    if btn.tifTip ~= tip and btn.setTooltip then btn.tifTip = tip; btn:setTooltip(tip) end
    return btn
end

function BR.perform(h, id)
    if isGamePaused and isGamePaused() then return end
    local op = OPS[id]
    if not op then return end
    TIF.debug("Bar", "%s pressed (player %s)", id, tostring(h.playerNum))
    local ok, err = pcall(op.perform, h)
    if not ok then
        TIF.logOnce("barop:" .. id, "Bar", "%s FAILED: %s", id, tostring(err))
        BR.say(h.playerObj, T("IGUI_TIF_Bar_Failed"))
    end
end

-- one handler class per op and bar, derived from the game's base class
function BR.makeHandler(base, typeName, id)
    local H = base:derive(typeName)
    function H:shouldBeVisible()
        local ok, v = pcall(BR.visible, self, id)
        if not ok then TIF.logOnce("barvis:" .. id, "Bar", "%s visibility check FAILED: %s", id, tostring(v)); return false end
        return v == true
    end
    function H:getControl()
        self.control = BR.control(self, id)
        return self.control
    end
    function H:perform() BR.perform(self, id) end
    function H:handleJoypadContextMenu(context)
        local op = OPS[id]
        local label = op.text and op.text(self) or T(op.tip .. "_Short")
        context:addOption(label, self, self.perform)
    end
    function H:new() return base.new(self) end
    return H
end

-- ------------------------------------------------------------------ install
function BR.install()
    if BR.installed then return end
    local IWC, LWC = ISInventoryWindowContainerControls, ISLootWindowContainerControls
    local IB, LB, FB = ISInventoryWindowControlHandler, ISLootWindowObjectControlHandler, ISLootWindowFloorControlHandler
    if not (IWC and IWC.AddHandler and IB and LWC and LWC.AddHandler and LB) then
        TIF.log("Bar", "the game's inventory button bar is not there (older game?) -- no TIF buttons in it")
        return
    end
    BR.installed = true
    local n = 0
    for _, id in ipairs(BR.INV) do
        IWC.AddHandler(BR.makeHandler(IB, "TIF_BarInv_" .. id, id)); n = n + 1
    end
    for _, id in ipairs(BR.LOOT) do
        LWC.AddHandler(BR.makeHandler(LB, "TIF_BarLoot_" .. id, id)); n = n + 1
        -- the floor has its own list (no object): only what makes sense there
        if FB and LWC.AddFloorHandler and (id == "lootAll" or id == "lootMatching" or id == "lootFound" or id == "search" or id == "clear" or id == "stop") then
            LWC.AddFloorHandler(BR.makeHandler(FB, "TIF_BarFloor_" .. id, id)); n = n + 1
        end
    end
    log("%d button(s) added to the game's inventory / loot window bars", n)
end

for _, f in ipairs({ "ISUI/InventoryWindow/ISInventoryWindowContainerControls", "ISUI/LootWindow/ISLootWindowContainerControls",
    "ISUI/InventoryWindow/ISInventoryWindowControlHandler", "ISUI/LootWindow/ISLootWindowObjectControlHandler",
    "ISUI/LootWindow/ISLootWindowFloorControlHandler" }) do
    pcall(require, f)
end
local okI, errI = pcall(BR.install)
if not okI then TIF.log("Bar", "adding the bar buttons FAILED: %s", tostring(errI)) end
-- the game's bar files not loaded yet at this point: once more when the game has booted
if not BR.installed and Events and Events.OnGameBoot then
    Events.OnGameBoot.Add(function()
        local ok2, err2 = pcall(BR.install)
        if not ok2 then TIF.log("Bar", "adding the bar buttons at game boot FAILED: %s", tostring(err2)) end
    end)
end

-- the result of a move started from the bar: one halo line when it ends
local function watchTick()
    local w = BR.watch
    if not w or TIF.Queue.running then return end
    BR.watch = nil
    local r = TIF.Queue.result or {}
    if r.op == "refill" then
        BR.say(w.player, T("IGUI_TIF_RefillDone", tostring(r.poured or 0), tostring((r.used or 0) + (r.emptied or 0))))
    else
        BR.say(w.player, T("IGUI_TIF_Done", tostring(r.moved or 0), tostring(r.total or 0), tostring((r.nospace or 0) + (r.failed or 0)),
            tostring(r.prot or 0), tostring(r.far or 0)))
    end
end
if Events and Events.OnTick then
    Events.OnTick.Add(function()
        if not BR.watch then return end
        local ok, err = pcall(watchTick)
        if not ok then BR.watch = nil; TIF.logOnce("barwatch", "Bar", "move result FAILED: %s", tostring(err)) end
    end)
end

return BR
