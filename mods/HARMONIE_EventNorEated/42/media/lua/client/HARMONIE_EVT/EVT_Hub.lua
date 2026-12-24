--============================================================================
-- HARMONIE - Event Nor Eated: joins the HARMONIE hub from HERE (client)
--
-- Owner 2026-12-18: "put the hub part into Event Nor Eated so every mod does
-- not have to be updated". The hub files live in our other mods; this file
-- adds to them at run time, only when they are loaded:
--   Hub.CARDS        card "evt" (holly red), shown only to who may see events
--   Hub.TABS / OPEN_TAB.evt   "HARMONIE: open a tab" > Event > its tabs
--   HubBoot.TAG_CARD.EVT      our right-clicks wear media/ui/HARMONIE_H_evt.png
--   HARMONIE_ActionBar.anyOpen    our window counts as one of ours
--   HARMONIE_RegisterDebug("EVT") admin test options in the HARMONIE debug menu
-- Linked at OnGameBoot and again at OnGameStart: the hub's own files load
-- after this one ("HARMONIE_EVT/" sorts before "HARMONIE_Hub.lua") and
-- assign their tables then. Without the hub nothing here does anything.
--============================================================================

require "HARMONIE_EVT/EVT_Core"
local E = HARMONIE_EVT
E.HubLink = E.HubLink or {}
local HL = E.HubLink
local function LOG(fmt, ...) E.log("Hub", fmt, ...) end

HL.CARD = {
    id = "evt", want = "IGUI_EVT_Hub_Want", guideTab = "guide", accent = { 0.90, 0.22, 0.24 }, -- holly red
    name = "IGUI_EVT_Hub_Name", desc = "IGUI_EVT_Hub_Desc",
    present = function()
        local p = getSpecificPlayer and getSpecificPlayer(0)
        return E.openWindow ~= nil and p ~= nil and E.visibleTo(p)
    end,
    open = function(p) E.openWindow(p, nil, E.Window.firstTab()) end,
}
function HL.tabs()
    local out = {}
    for _, id in ipairs({ "mygift", "swap", "goals", "skins", "helpers", "guide" }) do
        if E.Window and E.Window.tabOn and E.Window.tabOn(id) then out[#out + 1] = { id = id, key = "IGUI_EVT_Tab_" .. id, icon = "media/textures/HARMONIE_EVT_UI/tab_" .. id .. ".png" } end
    end
    return out
end

-- admin / -debug test options (the hub shows the menu to admins only)
function HL.debug(add, player, target)
    if target then return end
    if not E.isAdmin(player) then return end
    add(E.T("IGUI_EVT_Dbg_Open"), function(p) if E.openWindow then E.openWindow(p, nil, E.Window.firstTab()) end end)
    add(E.T("IGUI_EVT_Dbg_Give"), function(p) E.toServer(p, "testGive", {}) end)
    for _, def in ipairs(E.list()) do
        add(E.T("IGUI_EVT_Dbg_Place", E.T(def.name)), function(p)
            local x, y, z = math.floor(p:getX()) + 1, math.floor(p:getY()), math.floor(p:getZ())
            E.toServer(p, "place", { ev = def.id, variant = def.defaultVariant, x = x, y = y, z = z })
        end)
    end
    -- 1.6.0: the gift box / peeking glasses (needs Life With Style)
    for _, it in ipairs({ "GiftBox", "PeekGlasses" }) do
        add(E.T("IGUI_EVT_Dbg_Gifts_" .. it), function(p)
            if not E.openWindow then return end
            E.openWindow(p, nil, "gifts")
            local w = E.Window and E.Window.instance
            if w and w.giftState then w:giftState().what = it end
        end)
    end
end

function HL.link(why)
    local parts = {}
    local Hub = HARMONIE_Hub
    if Hub and type(Hub.CARDS) == "table" then
        local have = false
        for _, c in ipairs(Hub.CARDS) do if c.id == "evt" then have = true end end
        if not have then Hub.CARDS[#Hub.CARDS + 1] = HL.CARD end
        if type(Hub.TABS) == "table" then Hub.TABS.evt = HL.tabs end
        if type(Hub.OPEN_TAB) == "table" then
            Hub.OPEN_TAB.evt = function(p, id) if E.openWindow then E.openWindow(p, nil, id) end end
        end
        parts[#parts + 1] = "card"
    end
    local B = HARMONIE_HubBoot
    if B and type(B.TAG_CARD) == "table" then
        B.TAG_CARD.EVT = "evt"
        parts[#parts + 1] = "icon"
    end
    local AB = HARMONIE_ActionBar
    if AB and type(AB.anyOpen) == "function" and AB.anyOpen ~= HL.abWrap then
        local orig = AB.anyOpen
        HL.abWrap = function(...)
            local w = E.Window and E.Window.instance
            if w and w.isVisible and w:isVisible() then return true end
            return orig(...)
        end
        AB.anyOpen = HL.abWrap
        parts[#parts + 1] = "action bar"
    end
    if HARMONIE_RegisterDebug then
        HARMONIE_RegisterDebug("EVT", HL.debug)
        parts[#parts + 1] = "debug menu"
    end
    E.logOnce("hublink:" .. tostring(why) .. ":" .. #parts, "Hub", "linked to the HARMONIE hub (%s): %s", tostring(why),
        #parts > 0 and table.concat(parts, ", ") or "no hub loaded -- nothing to link")
end

if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() HL.link("game boot") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() HL.link("game start") end) end
end
LOG("hub link ready")

return HL
