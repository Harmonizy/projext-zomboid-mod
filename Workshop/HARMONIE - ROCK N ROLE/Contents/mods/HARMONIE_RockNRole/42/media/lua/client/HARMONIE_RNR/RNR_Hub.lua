--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: joins the HARMONIE hub from here (client)
--
-- Same way as Event Nor Eated: the hub files live in our other mods, this
-- file adds to them at run time when they are loaded. Without the hub the
-- mod works alone: the floating icon opens the window and admins have the
-- Debug tab inside it.
--============================================================================

require "HARMONIE_RNR/RNR_Client"
local K = HARMONIE_RNR
local C = K.Client
K.HubLink = K.HubLink or {}
local HL = K.HubLink

HL.CARD = {
    id = "rnr", want = "IGUI_RNR_Hub_Want", guideTab = "guide", accent = { 0.99, 0.75, 0.34 },
    name = "IGUI_RNR_Hub_Name", desc = "IGUI_RNR_Hub_Desc",
    present = function() return K.openWindow ~= nil end,
    open = function(p) K.openWindow("tree") end,
}
function HL.tabs()
    local out = {}
    for _, id in ipairs({ "tree", "active", "char", "guide" }) do
        out[#out + 1] = { id = id, key = "IGUI_RNR_Tab_" .. id, icon = "media/textures/HARMONIE_RNR/tab_" .. id .. ".png" }
    end
    return out
end
-- admin / -debug: the HARMONIE debug menu
function HL.debug(add, player, target)
    if target or not K.isAdmin(player) then return end
    add(K.T("IGUI_RNR_Dbg_Open"), function() K.openWindow("debug") end)
    add(K.T("IGUI_RNR_Dbg_FillAll"), function() C.send("admin", { op = "fillAll" }) end)
    add(K.T("IGUI_RNR_Dbg_Ap500"), function() C.send("admin", { op = "addAp", n = 500 }) end)
    add(K.T("IGUI_RNR_Dbg_Dump"), function() C.send("admin", { op = "dump" }) end)
    add(K.T("IGUI_RNR_Dbg_Cooldowns"), function() C.send("admin", { op = "cooldowns" }) end)
    add(K.T("IGUI_RNR_Dbg_Herbs"), function() C.send("admin", { op = "herbs" }) end)
    add(K.T("IGUI_RNR_Dbg_IconPlace"), function() K.Float.resetPlace(); K.Slots.resetPlace() end)
end
function HL.link(why)
    local parts = {}
    local Hub = HARMONIE_Hub
    if Hub and type(Hub.CARDS) == "table" then
        local have = false
        for _, c in ipairs(Hub.CARDS) do if c.id == "rnr" then have = true end end
        if not have then Hub.CARDS[#Hub.CARDS + 1] = HL.CARD end
        if type(Hub.TABS) == "table" then Hub.TABS.rnr = HL.tabs end
        if type(Hub.OPEN_TAB) == "table" then Hub.OPEN_TAB.rnr = function(p, id) K.openWindow(id) end end
        parts[#parts + 1] = "card"
    end
    local B = HARMONIE_HubBoot
    if B and type(B.TAG_CARD) == "table" then
        B.TAG_CARD.RNR = "rnr"
        parts[#parts + 1] = "icon"
    end
    -- our window counts as one of ours (the hub's action bar steps aside)
    local AB = HARMONIE_ActionBar
    if AB and type(AB.anyOpen) == "function" and AB.anyOpen ~= HL.abWrap then
        local orig = AB.anyOpen
        HL.abWrap = function(...)
            if K.Window and K.Window.instance then return true end
            return orig(...)
        end
        AB.anyOpen = HL.abWrap
        parts[#parts + 1] = "action bar"
    end
    if HARMONIE_RegisterDebug then
        HARMONIE_RegisterDebug("RNR", HL.debug)
        parts[#parts + 1] = "debug menu"
    end
    K.logOnce("hublink:" .. tostring(why) .. ":" .. #parts, "Hub", "linked to the HARMONIE hub (%s): %s", tostring(why),
        #parts > 0 and table.concat(parts, ", ") or "no hub loaded -- the mod works alone")
end
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() HL.link("game boot") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() HL.link("game start") end) end
end

return HL
