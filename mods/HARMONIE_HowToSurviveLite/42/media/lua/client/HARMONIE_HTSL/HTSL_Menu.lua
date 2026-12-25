--============================================================================
-- How to Survive LITE: right-click "Use as medicine" on a herb, and the debug
-- options (HARMONIE debug menu when the hub is there, else our own; admins)
--============================================================================
require "HARMONIE_HTSL/HTSL_Client"
require "TimedActions/HTSL_UseMedicineAction"
local H = HARMONIE_HTSL
local E, C, T, call = H.Engine, H.Client, H.T, H.call
H.Menu = H.Menu or {}
local N = H.Menu

-- why this medicine is no use now (text) | nil = go ahead
function N.whyNot(st, g, item)
    if not st then return T("IGUI_HTSL_No_wait") end
    if call(item, "isRotten") then return T("IGUI_HTSL_No_rotten") end
    if st.done[g] then return T("IGUI_HTSL_No_done") end
    local c, course = st.course[g], H.MEDS[g].course
    if c and c.t < course.every then return T("IGUI_HTSL_NextIn", string.format("%.0f", math.ceil(course.every - c.t))) end
    if not E.useful(st, g) then return T("IGUI_HTSL_No_well") end
    return nil
end
function N.use(p, item)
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
            local why = N.whyNot(C.state(p), g, item)
            local opt = context:addOption(T("ContextMenu_HTSL_Use"), p, N.use, item)
            local tip = ISInventoryPaneContextMenu.addToolTip()
            tip.description = why or T("IGUI_HTSL_Menu_" .. g)
            opt.toolTip = tip
            if why then opt.notAvailable = true end
        end
    end
end

function N.debug(add, player, target)
    if target or not H.isAdmin(player) then return end
    local function op(args) return function(p) C.send(p, "debug", args) end end
    for _, id in ipairs(H.ILL_ORDER) do
        for s = 1, #H.ILLS[id].stages do
            add("HTS LITE: " .. T("IGUI_HTSL_Ill_" .. id .. "_" .. s), op({ op = "ill", id = id, stage = s }))
        end
        add("HTS LITE: gauge 95 (" .. id .. ")", op({ op = "gauge", id = id }))
    end
    add("HTS LITE: +8 h", op({ op = "skip", hours = 8 }))
    add("HTS LITE: +24 h", op({ op = "skip", hours = 24 }))
    add("HTS LITE: clear all", op({ op = "clear" }))
end
function N.ownDebug(playerNum, context, _, test)
    if test or HARMONIE_Hub then return end
    local p = getSpecificPlayer(playerNum)
    if not p or not H.isAdmin(p) then return end
    local parent = context:addOption("HARMONIE HTS LITE debug", nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    N.debug(function(label, fn) sub:addOption(label, p, fn) end, p, nil)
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
    if HARMONIE_RegisterDebug then HARMONIE_RegisterDebug("HTSL", N.debug) end
    H.log("Menu", "ready (%s)", HARMONIE_Hub and "HARMONIE debug menu" or "own debug menu")
end)
return N
