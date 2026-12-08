--============================================================================
-- HARMONIE - Life With Style -- a button in the vanilla character window's
-- clothing tab that opens our Dress up tab (1.5.1).
--
-- Owner, 2026-12-05: "มีปุ่มให้เปิดมาหน้าแต่งตัวได้ในแท็บการแต่งตัวของ vanilla".
-- Call-through wrap of ISCharacterInfoWindow:createChildren (like the hub's
-- HARMONIE tab): after vanilla built its tabs, the clothing tab's view
-- (ISClothingInsPanel) gets one ISButton, kept at its bottom-right corner
-- each frame (the view grows after it is made). The tabs found are logged
-- once, so the console says which view got the button -- or why none did.
--============================================================================

require "ISUI/ISButton"
require "XpSystem/ISUI/ISCharacterInfoWindow"
require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Window"

local CW = {}
LWS.CharWindowButton = CW
local function log(...) LWS.log("CharWindow", ...) end
local T = LWS.T

CW.BTN_H = 24
CW.PAD = 8

-- the clothing tab's view: by its class, else by its Type field
local function isClothingView(view)
    if type(view) ~= "table" then return false end
    if ISClothingInsPanel and getmetatable(view) == ISClothingInsPanel then return true end
    return view.Type == "ISClothingInsPanel"
end

-- ISButton calls onclick(target, button): no target here
function CW.onClick(_, btn)
    local playerNum = btn and btn.lwsPlayerNum or 0
    local p = getSpecificPlayer and getSpecificPlayer(playerNum) or nil
    log("vanilla clothing tab: open Dress up (player %d)", playerNum)
    if LWSWindow and LWSWindow.open then
        LWSWindow.open(p, "dress")
    else
        log("LWSWindow.open missing -- cannot open the window")
    end
end

function CW.addButton(view, playerNum)
    if view.lwsDressButton then return view.lwsDressButton end
    local font = UIFont.Small
    local label = T("IGUI_LWS_OpenDress")
    local w = getTextManager():MeasureStringX(font, label) + 46
    local btn = ISButton:new(0, 0, w, CW.BTN_H, label, nil, CW.onClick)
    btn:initialise()
    btn:instantiate()
    btn.lwsPlayerNum = playerNum or 0
    btn.font = font
    btn.borderColor = { r = 0.78, g = 0.6, b = 0.35, a = 1 }
    if btn.setTooltip then btn:setTooltip(T("IGUI_LWS_OpenDress_Tip")) end
    local icon = getTexture("media/textures/HARMONIE_LWS/tab_dress.png")
    if icon and btn.setImage then
        btn:setImage(icon)
        if btn.forceImageSize then btn:forceImageSize(18, 18) end
    end
    view:addChild(btn)
    view.lwsDressButton = btn
    local function place(v)
        local b = v.lwsDressButton
        if not b then return end
        local x, y = v.width - b.width - CW.PAD, v.height - b.height - CW.PAD
        if b.x ~= x then b:setX(x) end
        if b.y ~= y then b:setY(y) end
    end
    place(view)
    -- the view grows after it is made: keep the button in its corner
    local origPrerender = view.prerender
    view.prerender = function(v, ...)
        if origPrerender then origPrerender(v, ...) end
        local ok, err = pcall(place, v)
        if not ok then LWS.logOnce("cwplace", "CharWindow", "placing the button FAILED: %s", tostring(err)) end
    end
    return btn
end

function CW.hook()
    if CW.hooked then return end
    if not (ISCharacterInfoWindow and ISCharacterInfoWindow.createChildren) then
        log("ISCharacterInfoWindow not found -- no Dress up button in the clothing tab")
        return
    end
    CW.hooked = true
    local orig = ISCharacterInfoWindow.createChildren
    ISCharacterInfoWindow.createChildren = function(self, ...)
        orig(self, ...)
        local ok, err = pcall(function()
            local list = self.panel and self.panel.viewList or {}
            local names, found = {}, nil
            for _, v in ipairs(list) do
                names[#names + 1] = tostring(v.name) .. "=" .. tostring(v.view and v.view.Type)
                if not found and isClothingView(v.view) then found = v end
            end
            LWS.logOnce("cwtabs", "CharWindow", "character window tabs: %s", table.concat(names, ", "))
            if found then
                CW.addButton(found.view, self.playerNum)
                LWS.logOnce("cwadded", "CharWindow", "Dress up button added to the vanilla tab \"%s\"", tostring(found.name))
            else
                LWS.logOnce("cwnone", "CharWindow", "no clothing tab (ISClothingInsPanel) found -- no Dress up button")
            end
        end)
        if not ok then log("adding the Dress up button FAILED: %s", tostring(err)) end
    end
    log("vanilla character window: Dress up button ready")
end

CW.hook()

--============================================================================
-- 1.5.3 (owner 2026-12-05, screenshot: "I still do not see the Dress up
-- button"): the owner's server runs Inventory Tetris (Workshop 3775513231,
-- id INVENTORY_TETRIS), whose EquipmentUI side panel ("Equipment" /
-- "อุปกรณ์สวมใส่", class EquipmentPanel from the module
-- EquipmentUI/UI/EquipmentPanel, a Notloc SidePanel) beside the inventory is
-- where players dress. Read from its source (owner's zip, NOT in the repo):
-- the title is drawn at x 24 of the top bar (font height + 1 tall), the
-- pop-out button sits at width - 20, the pin / collapse buttons at width - 42
-- only while the panel is popped out. One ISButton goes in that top bar,
-- right-aligned before those buttons: "Dress up" when the title leaves room,
-- else the dress icon alone. Only when Inventory Tetris is on; the require
-- is pcall'd and every step is logged.
--============================================================================
local TETRIS_PAD = 4

function CW.placeTetris(panel)
    local b = panel.lwsDressButton
    if not b then return end
    local font = UIFont.Small
    local h = math.max(14, getTextManager():getFontHeight(font) - 1)
    local right = panel.width - 20
    local pin = panel.pinButton
    if pin and pin.getIsVisible and pin:getIsVisible() then right = pin.x end
    local col = panel.collapseButton
    if col and col.getIsVisible and col:getIsVisible() and col.x < right then right = col.x end
    local titleEnd = 24 + getTextManager():MeasureStringX(font, tostring(panel.title or "")) + 8
    local label = T("IGUI_LWS_DressShort")
    local full = getTextManager():MeasureStringX(font, label) + 14
    local withText = right - TETRIS_PAD - full >= titleEnd
    local w = withText and full or (h + 6)
    if b.lwsWithText ~= withText then
        b.lwsWithText = withText
        b:setTitle(withText and label or "")
        if withText then b.image = nil else b:setImage(b.lwsIcon) end
    end
    if b.width ~= w then b:setWidth(w) end
    if b.height ~= h then b:setHeight(h) end
    local x = right - TETRIS_PAD - w
    if b.x ~= x then b:setX(x) end
    if b.y ~= 1 then b:setY(1) end
end

function CW.addTetrisButton(panel)
    if type(panel) ~= "table" or panel.lwsDressButton then return end
    local btn = ISButton:new(0, 1, 40, 16, "", nil, CW.onClick)
    btn:initialise()
    btn:instantiate()
    btn.lwsPlayerNum = panel.playerNum or 0
    btn.font = UIFont.Small
    btn.borderColor = { r = 0.78, g = 0.6, b = 0.35, a = 0.9 }
    btn.backgroundColor = { r = 0.22, g = 0.15, b = 0.08, a = 0.85 }
    btn.lwsIcon = getTexture("media/textures/HARMONIE_LWS/tab_dress.png")
    if btn.setTooltip then btn:setTooltip(T("IGUI_LWS_OpenDress_Tip")) end
    panel:addChild(btn)
    panel.lwsDressButton = btn
    CW.placeTetris(panel)
    local origPrerender = panel.prerender
    panel.prerender = function(p, ...)
        if origPrerender then origPrerender(p, ...) end
        local ok, err = pcall(CW.placeTetris, p)
        if not ok then LWS.logOnce("tetrisplace", "CharWindow", "placing the Tetris equipment button FAILED: %s", tostring(err)) end
    end
    log("Dress up button added to Inventory Tetris' equipment panel (player %d)", btn.lwsPlayerNum)
end

function CW.hookTetris()
    if CW.tetrisHooked then return end
    local mods = getActivatedMods and getActivatedMods()
    if not (mods and mods:contains("INVENTORY_TETRIS")) then return end
    local ok, EP = pcall(require, "EquipmentUI/UI/EquipmentPanel")
    if not ok or type(EP) ~= "table" or type(EP.createChildren) ~= "function" then
        log("Inventory Tetris is on but EquipmentUI/UI/EquipmentPanel did not load (%s) -- no button in its equipment panel", tostring(not ok and EP or type(EP)))
        return
    end
    CW.tetrisHooked = true
    local orig = EP.createChildren
    EP.createChildren = function(self, ...)
        orig(self, ...)
        local ok2, err = pcall(CW.addTetrisButton, self)
        if not ok2 then log("adding the Dress up button to the equipment panel FAILED: %s", tostring(err)) end
    end
    -- panels made before this hook (a Lua reload): add the button to them too
    pcall(function()
        for i = 0, 3 do
            local page = getPlayerInventory and getPlayerInventory(i)
            local panel = page and page.equipmentUiPanel
            if panel then CW.addTetrisButton(panel) end
        end
    end)
    log("Inventory Tetris equipment panel: Dress up button ready")
end

if Events and Events.OnGameBoot then Events.OnGameBoot.Add(CW.hookTetris) end
if Events and Events.OnGameStart then Events.OnGameStart.Add(CW.hookTetris) end
