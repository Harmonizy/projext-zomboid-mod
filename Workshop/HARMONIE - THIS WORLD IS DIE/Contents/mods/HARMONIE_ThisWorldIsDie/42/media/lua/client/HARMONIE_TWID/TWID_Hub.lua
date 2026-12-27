--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.8: joins the HARMONIE hub from here
-- (client). Same way as ROCK N ROLE: the hub files live in our other mods,
-- this file adds to them at run time. Without the hub the mod works alone.
--============================================================================

require "HARMONIE_TWID/TWID_Client"
require "HARMONIE_TWID/TWID_Loading"
require "HARMONIE_TWID/TWID_Hud"
require "HARMONIE_TWID/TWID_Pages"
require "HARMONIE_TWID/TWID_Admin"
require "HARMONIE_TWID/TWID_Tools"
require "HARMONIE_TWID/TWID_MissionPage"
require "HARMONIE_TWID/TWID_ShopPage"
require "HARMONIE_TWID/TWID_BalancePage"
require "HARMONIE_TWID/TWID_SoundPage"
require "HARMONIE_TWID/TWID_Float"
require "HARMONIE_TWID/TWID_Status"
require "HARMONIE_TWID/TWID_Exit"
require "HARMONIE_TWID/TWID_Party"
require "HARMONIE_TWID/TWID_Raid"
require "HARMONIE_TWID/TWID_WorldMap"
local K = HARMONIE_TWID
local C = K.Client
K.HubLink = K.HubLink or {}
local HL = K.HubLink

HL.CARD = {
    id = "twid", want = "IGUI_TWID_Hub_Want", guideTab = "guide", accent = { 0.96, 0.78, 0.30 },
    name = "IGUI_TWID_Hub_Name", desc = "IGUI_TWID_Hub_Desc",
    present = function() return K.openWindow ~= nil end,
    open = function(p) K.openWindow("map") end,
}
function HL.tabs()
    local out = {}
    for _, id in ipairs({ "map", "party", "missions", "body", "log", "guide", "sound" }) do
        out[#out + 1] = { id = id, key = "IGUI_TWID_Tab_" .. id, icon = "media/textures/HARMONIE_TWID/tab_" .. id .. ".png" }
    end
    return out
end
function HL.debug(add, player, target)
    if target or not K.isAdmin(player) then return end
    add(K.T("IGUI_TWID_Dbg_Explore"), function() K.openWindow("explore") end)
    add(K.T("IGUI_TWID_Dbg_Open"), function() K.openWindow("admin") end)
    add(K.T("IGUI_TWID_Dbg_Dump"), function() C.send("admin", { op = "dump" }) end)
    for _, n in ipairs({ 0, 50, 95 }) do add(K.T("IGUI_TWID_Dbg_Rad", tostring(n)), function() C.send("admin", { op = "rad", v = n }) end) end
    -- the first places one wants; all others are on the admin tab
    for i, q in ipairs(K.AdminPage.places()) do
        if i <= 8 then add(K.T("IGUI_TWID_Dbg_Tp", q.name), function() C.send("admin", { op = "tp", x = q.x, y = q.y, z = q.z or 0 }) end) end
    end
    add(K.T("IGUI_TWID_Dbg_TpMore"), function() K.AdminPage.mode = "tp"; K.openWindow("admin") end)
    add(K.T("IGUI_TWID_Dbg_Icon"), function() K.Float.resetPlace() end)
end
function HL.link(why)
    local parts = {}
    local Hub = HARMONIE_Hub
    if Hub and type(Hub.CARDS) == "table" then
        local have = false
        for _, c in ipairs(Hub.CARDS) do if c.id == "twid" then have = true end end
        if not have then Hub.CARDS[#Hub.CARDS + 1] = HL.CARD end
        if type(Hub.TABS) == "table" then Hub.TABS.twid = HL.tabs end
        if type(Hub.OPEN_TAB) == "table" then Hub.OPEN_TAB.twid = function(p, id) K.openWindow(id) end end
        parts[#parts + 1] = "card"
    end
    local B = HARMONIE_HubBoot
    if B and type(B.TAG_CARD) == "table" then B.TAG_CARD.TWID = "twid"; parts[#parts + 1] = "icon" end
    -- our window counts as one of ours (the hub's action bar steps aside)
    local AB = HARMONIE_ActionBar
    if AB and type(AB.anyOpen) == "function" and AB.anyOpen ~= HL.abWrap then
        local orig = AB.anyOpen
        HL.abWrap = function(...)
            if (K.Window and K.Window.instance) or (K.Loading and K.Loading.instance) then return true end
            return orig(...)
        end
        AB.anyOpen = HL.abWrap
        parts[#parts + 1] = "action bar"
    end
    if HARMONIE_RegisterDebug then HARMONIE_RegisterDebug("TWID", HL.debug); parts[#parts + 1] = "debug menu" end
    K.logOnce("hublink:" .. tostring(why) .. ":" .. #parts, "Hub", "linked to the HARMONIE hub (%s): %s", tostring(why),
        #parts > 0 and table.concat(parts, ", ") or "no hub loaded -- the mod works alone")
end
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() HL.link("game boot") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() HL.link("game start") end) end
end

return HL
