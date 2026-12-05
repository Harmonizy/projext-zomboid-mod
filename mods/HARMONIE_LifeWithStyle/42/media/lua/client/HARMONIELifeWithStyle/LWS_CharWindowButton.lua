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
