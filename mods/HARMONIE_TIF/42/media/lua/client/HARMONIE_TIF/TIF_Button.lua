--[[
    HARMONIE - TETRIS IS FUN: ways to open the window (client only).

      * a button in Inventory Tetris' equipment panel top bar, left of Life
        With Style's "Dress up" button when that is there (design: "next to
        the dress-up button"). Read from Tetris' source: the panel title is
        drawn at x 24, the pop-out button at width - 20, pin / collapse at
        width - 42 while popped out. Placed every frame (titles and widths
        change).
      * without Tetris' panel: a small button on the vanilla inventory
        window's title bar (left of its buttons)
      * the hotkey Ctrl + I (setting "hotkey")
      * the HARMONIE Hub card "inv" when a HARMONIE mod with the hub is on
    Every step is logged once.
]]--

require "ISUI/ISButton"
require "HARMONIE_TIF/TIF_Window"
local TIF = HARMONIE_TIF
local T = TIF.T

local B = {}
TIF.Button = B
B.PAD = 4

-- ISButton calls onclick(target, button, ...): the button is the SECOND
-- argument (no target here). 1.0.0 - 1.2.0 took the first one (nil), so a
-- click raised an error and did nothing (owner 2026-12-14: "can't press it").
local function onClick(target, btn)
    btn = btn or target
    local pn = (type(btn) == "table" and btn.tifPlayerNum) or 0
    local p = getSpecificPlayer and getSpecificPlayer(pn)
    TIF.log("Button", "open button pressed (player %d)", pn)
    TIF.toggle(p, "button")
end
B.onClick = onClick

local function makeButton(parent, playerNum)
    local btn = ISButton:new(0, 1, 18, 16, "", nil, onClick)
    btn:initialise()
    btn:instantiate()
    btn.tifPlayerNum = playerNum or 0
    btn.borderColor = { r = 0.30, g = 0.75, b = 0.70, a = 0.9 }
    btn.backgroundColor = { r = 0.08, g = 0.18, b = 0.20, a = 0.85 }
    btn:setImage(getTexture("media/textures/TIF/tif_logo.png"))
    if btn.setTooltip then btn:setTooltip(T("IGUI_TIF_Tip_Open")) end
    parent:addChild(btn)
    return btn
end

-- Inventory Tetris' equipment panel
function B.placeTetris(panel)
    local b = panel.tifButton
    if not b then return end
    b:setVisible(TIF.get("vanillaButton") and TIF.sv("EnableTIF") ~= false)
    local h = math.max(14, getTextManager():getFontHeight(UIFont.Small) - 1)
    local right = panel.width - 20
    local pin = panel.pinButton
    if pin and pin.getIsVisible and pin:getIsVisible() then right = pin.x end
    local col = panel.collapseButton
    if col and col.getIsVisible and col:getIsVisible() and col.x < right then right = col.x end
    local dress = panel.lwsDressButton
    if dress and dress.getIsVisible and dress:getIsVisible() and dress.x < right then right = dress.x end
    local w = h + 4
    if b.width ~= w then b:setWidth(w) end
    if b.height ~= h then b:setHeight(h) end
    local x = right - B.PAD - w
    if b.x ~= x then b:setX(x) end
    if b.y ~= 1 then b:setY(1) end
end

function B.addTetris(panel)
    if type(panel) ~= "table" or panel.tifButton then return end
    panel.tifButton = makeButton(panel, panel.playerNum or 0)
    B.placeTetris(panel)
    local orig = panel.prerender
    panel.prerender = function(p, ...)
        if orig then orig(p, ...) end
        local ok, err = pcall(B.placeTetris, p)
        if not ok then TIF.logOnce("tetrisplace", "Button", "placing the button FAILED: %s", tostring(err)) end
    end
    TIF.log("Button", "button added to Inventory Tetris' equipment panel (player %d)", panel.tifButton.tifPlayerNum)
end

function B.hookTetris()
    if B.tetrisHooked or not TIF.tetrisOn() then return end
    local ok, EP = pcall(require, "EquipmentUI/UI/EquipmentPanel")
    if not ok or type(EP) ~= "table" or type(EP.createChildren) ~= "function" then
        TIF.log("Button", "Inventory Tetris is on but its equipment panel did not load (%s) -- title-bar button instead", tostring(not ok and EP or type(EP)))
        return
    end
    B.tetrisHooked = true
    local orig = EP.createChildren
    EP.createChildren = function(self, ...)
        orig(self, ...)
        local ok2, err = pcall(B.addTetris, self)
        if not ok2 then TIF.log("Button", "adding the button to the equipment panel FAILED: %s", tostring(err)) end
    end
    pcall(function()
        for i = 0, 3 do
            local page = getPlayerInventory and getPlayerInventory(i)
            if page and page.equipmentUiPanel then B.addTetris(page.equipmentUiPanel) end
        end
    end)
    TIF.log("Button", "Inventory Tetris equipment panel: TIF button ready")
end

-- the vanilla inventory window (no Tetris panel)
function B.placeVanilla(page)
    local b = page.tifButton
    if not b then return end
    b:setVisible(TIF.get("vanillaButton") and TIF.sv("EnableTIF") ~= false and not B.tetrisHooked)
    local h = math.max(14, (page.titleBarHeight and page:titleBarHeight() or 16) - 2)
    local right = page.width - 4
    for _, name in ipairs({ "closeButton", "pinButton", "collapseButton", "infoButton" }) do
        local o = page[name]
        if o and o.getIsVisible and o:getIsVisible() and o.x < right then right = o.x end
    end
    local x = right - B.PAD - h
    if b.x ~= x then b:setX(x) end
    if b.y ~= 1 then b:setY(1) end
    if b.width ~= h then b:setWidth(h) end
    if b.height ~= h then b:setHeight(h) end
end

function B.hookVanilla()
    if B.vanillaHooked or not ISInventoryPage then return end
    B.vanillaHooked = true
    local orig = ISInventoryPage.createChildren
    ISInventoryPage.createChildren = function(self, ...)
        orig(self, ...)
        if self.onCharacter then
            local ok, err = pcall(function()
                self.tifButton = makeButton(self, self.player or 0)
                B.placeVanilla(self)
            end)
            if not ok then TIF.log("Button", "adding the inventory-window button FAILED: %s", tostring(err)) end
        end
    end
    local origPre = ISInventoryPage.prerender
    ISInventoryPage.prerender = function(self, ...)
        origPre(self, ...)
        if self.tifButton then pcall(B.placeVanilla, self) end
    end
end

-- Ctrl + I
local function onKey(key)
    if not TIF.get("hotkey") or not Keyboard or key ~= Keyboard.KEY_I then return end
    if not (isCtrlKeyDown and isCtrlKeyDown()) then return end
    TIF.toggle(getPlayer and getPlayer(), "hotkey")
end

-- the HARMONIE Hub card (only when a HARMONIE mod with the hub is loaded)
function B.registerHub()
    local Hub = HARMONIE_Hub
    if not Hub or not Hub.CARDS then return end
    for _, c in ipairs(Hub.CARDS) do
        if c.id == "inv" then
            c.present = function() return true end
            c.open = function(p) TIF.open(p, "hub card") end
            TIF.log("Button", "HARMONIE Hub card 'inv' now opens TETRIS IS FUN")
            return
        end
    end
end

local function boot()
    if not TIF.settings or TIF.settings.mode == nil then TIF.loadSettings() end
    if TIF.Locks and not TIF.Locks.loaded then TIF.Locks.load() end
    B.hookTetris()
    B.hookVanilla()
    B.registerHub()
end

if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() pcall(B.hookTetris); pcall(B.hookVanilla) end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function()
        local ok, err = pcall(boot)
        if not ok then TIF.log("Button", "start FAILED: %s", tostring(err)) end
        TIF.log("Core", "TETRIS IS FUN %s ready (Inventory Tetris %s)", TIF.VERSION, TIF.tetrisOn() and "on" or "NOT on")
    end) end
    if Events.OnKeyPressed then Events.OnKeyPressed.Add(onKey) end
end

return B
