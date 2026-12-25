--============================================================================
-- How to Survive LITE: right-click "Use as medicine" on a herb, and the debug
-- options (HARMONIE debug menu when the hub is there, else our own; admins)
--============================================================================
require "HARMONIE_HTSL/HTSL_Client"
require "TimedActions/HTSL_UseMedicineAction"
local H = HARMONIE_HTSL
local E, C, T = H.Engine, H.Client, H.T
H.Menu = H.Menu or {}
local N = H.Menu

-- why this medicine is no use now (text) | nil = go ahead
function N.whyNot(st, g, item)
    if not st then return T("IGUI_HTSL_No_server") end
    local why = H.unfit(item) or E.refuse(st, g)
    if why == "early" then return T("IGUI_HTSL_NextIn", string.format("%.0f", math.ceil(H.MEDS[g].course.every - st.course[g].t))) end
    return why and T("IGUI_HTSL_No_" .. why)
end
-- "Heals: ..." / "Helps: ..." for the illnesses you have now
function N.treats(st, g)
    local L = {}
    for _, id in ipairs(H.ILL_ORDER) do
        local stage, ill = E.stage(st, id)
        local how = stage and (stage.cure[g] and (H.MEDS[g].course and "Course" or "Heals") or stage.aid and stage.aid[g] and "Helps")
        if how then L[#L + 1] = T("IGUI_HTSL_Tip_" .. how, T("IGUI_HTSL_Ill_" .. id .. "_" .. ill.s)) end
    end
    if g == "soap" and (tonumber(st.dust) or 0) >= E.DUST then L[#L + 1] = T("IGUI_HTSL_Tip_dust") end
    return table.concat(L, "\n")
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
            local st = C.state(p)
            local why = N.whyNot(st, g, item)
            -- everyday things (soap, milk, rice...) only when they would help
            if not why or not H.MEDS[g].everyday then
                local opt = context:addOption(T("ContextMenu_HTSL_Use"), p, N.use, item)
                local tip = ISInventoryPaneContextMenu.addToolTip()
                tip.description = why or N.treats(st, g)
                opt.toolTip = tip
                if why then opt.notAvailable = true end
            end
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
    end
    add("HTS LITE: +8 h", op({ op = "skip", hours = 8 }))
    add("HTS LITE: +24 h", op({ op = "skip", hours = 24 }))
    add("HTS LITE: radioactive dust", op({ op = "dust" }))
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
