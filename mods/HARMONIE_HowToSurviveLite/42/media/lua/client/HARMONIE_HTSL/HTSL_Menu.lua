--============================================================================
-- How to Survive LITE: right-click "Use as medicine" on a herb, and the debug
-- options (HARMONIE debug menu when the hub is there, else our own; admins)
--============================================================================
require "HARMONIE_HTSL/HTSL_Moodles"
require "TimedActions/HTSL_UseMedicineAction"
local H = HARMONIE_HTSL
local E, C, T = H.Engine, H.Client, H.T
H.Menu = H.Menu or {}
local N = H.Menu

-- why this medicine is no use now (text, word) | nil = go ahead
function N.whyNot(st, g, item)
    if not st then return T("IGUI_HTSL_No_server"), "server" end
    local why = H.unfit(item) or E.refuse(st, g)
    if why == "cool" then return T("IGUI_HTSL_No_cool", string.format("%.0f", math.max(1, math.ceil(st.cd[g])))), why end
    return why and T("IGUI_HTSL_No_" .. why), why
end
-- what it does for the illnesses you have now
function N.treats(st, g)
    local L = H.Moodles.does(st, g)
    if g == "soap" and st.dust >= E.DUST then L[#L + 1] = T("IGUI_HTSL_Tip_dust") end
    L[#L + 1] = T("IGUI_HTSL_Tip_cd", string.format("%.0f", E.cooldown(g)))
    return table.concat(L, "\n")
end
function N.use(p, item)
    local med = H.MEDS[H.medOf[H.typeOf(item)] or ""]
    -- food: the game's own way of eating, so nothing it does is lost. The dose
    -- is counted where every eaten thing is (HTSL_Server wrap).
    if med and not med.noEat and not med.keep and H.call(item, "IsFood") == true and ISInventoryPaneContextMenu.eatItem then
        ISInventoryPaneContextMenu.eatItem(item, med.part or 1, p:getPlayerNum())
        return
    end
    ISInventoryPaneContextMenu.transferIfNeeded(p, item)
    ISTimedActionQueue.add(HTSL_UseMedicineAction:new(p, item))
end
function N.onItems(playerNum, context, items)
    if not H.on() then return end
    local p = getSpecificPlayer(playerNum)
    if not p then return end
    local done = {}
    for _, v in ipairs(items) do
        local item = v
        if not instanceof(v, "InventoryItem") then item = type(v) == "table" and v.items and v.items[1] or nil end
        local g = item and H.medOf[H.typeOf(item) or ""]
        if g and H.MEDS[g].menu and not done[g] then
            done[g] = true
            local st = C.state(p)
            local why, word = N.whyNot(st, g, item)
            -- not in the way while there is nothing it could do
            if not why or word == "server" or E.uses(st, g).any then
                local opt = context:addOption(T("ContextMenu_HTSL_Use"), p, N.use, item)
                local tip = ISInventoryPaneContextMenu.addToolTip()
                tip.description = why or N.treats(st, g)
                opt.toolTip = tip
                if why then opt.notAvailable = true end
            end
        end
    end
end

-- who = H.idOf(another player) | nil = the admin
function N.options(add, player, who)
    if not H.isAdmin(player) then return end
    local function op(args)
        args.who = who
        return function(p) C.send(p, "debug", args) end
    end
    -- the hub before version 5 has one flat list for all mods: say whose it is
    local hub = HARMONIE_Hub and (tonumber(HARMONIE_Hub.VERSION) or 0)
    local pre = hub and hub < 5 and "HTS LITE: " or ""
    for _, id in ipairs(H.ILL_ORDER) do add(pre .. T("IGUI_HTSL_Ill_" .. id), op({ op = "ill", id = id }), T("IGUI_HTSL_Dbg_Ills"), id) end
    add(pre .. "all gauges 50", op({ op = "gauge" }))
    add(pre .. "+8 h", op({ op = "skip", hours = 8 }))
    add(pre .. "+24 h", op({ op = "skip", hours = 24 }))
    add(pre .. "radioactive dust", op({ op = "dust" }))
    add(pre .. "clear all", op({ op = "clear" }))
end
-- the hub calls it for you and for every player under the click
function N.debug(add, player, target) N.options(add, player, target and H.idOf(target) or nil) end
function N.ownDebug(playerNum, context, _, test)
    if test or HARMONIE_Hub then return end
    local p = getSpecificPlayer(playerNum)
    if not p or not H.isAdmin(p) then return end
    local parent = context:addOption("HARMONIE HTS LITE debug", nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    local folders = {}
    N.debug(function(label, fn, folder)
        local menu = sub
        if folder then
            if not folders[folder] then
                folders[folder] = ISContextMenu:getNew(sub)
                sub:addSubMenu(sub:addOption(folder, nil, nil), folders[folder])
            end
            menu = folders[folder]
        end
        menu:addOption(label, p, fn)
    end, p, nil)
end

local ours = HARMONIE_Ours or function(f) return f end
Events.OnFillInventoryObjectContextMenu.Add(ours(N.onItems, "HTSL"))
Events.OnFillWorldObjectContextMenu.Add(ours(N.ownDebug, "debug"))
Events.OnGameStart.Add(function()
    -- our sandbox page in the hub's settings editor
    local ns = HARMONIE_Hub and HARMONIE_Hub.NAMESPACES
    if type(ns) == "table" and not N.nsAdded then
        N.nsAdded = true
        ns[#ns + 1] = { ns = "HARMONIE_HTSL", label = "How to Survive LITE" }
    end
    if HARMONIE_RegisterDebug then HARMONIE_RegisterDebug("HTSL", N.debug, "How to Survive LITE") end
    H.log("Menu", "ready (%s)", HARMONIE_Hub and "HARMONIE debug menu" or "own debug menu")
end)
return N
