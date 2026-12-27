--[[
    HARMONIE Hub (the same file in every HARMONIE mod that has a window --
    the game loads one copy of a path; master copy: mods/_HarmonieHub,
    install.sh copies it into each mod). Owner, 2026-10-09:

    1. "ทำให้คลิกขวาของเรารวมอยู่ติดกันเสมอ ไม่โดนคำสั่งอื่นคั่น": after the
       world / inventory right-click menu is built, every option our mods
       added (marked by HARMONIE_Ours, shared/000_HARMONIE_HubBoot.lua) is
       moved next to the first one, in the order they were added; the debug
       entry goes last. Nothing else in the menu changes order.
    2. "เพิ่มแท็บในค่าสถานะตัวละคร vanilla แทนช่อง วิตามิน เพื่อไว้ให้เปิดหน้าต่าง
       ทั้ 5 อันของเราได้เลยโดยตรง": a HARMONIE tab in the character window
       (instead of Garden to Plate's Vitamins tab) with one card per window
       of the mods that are installed. A window that needs something first
       (a gun in the hand, a vehicle next to you) says so instead of opening.
    3. "ทำให้มีคลิกขวาดีบัคไว้ปรับค่าในม็อดต่างๆ ... ต้องเป็น admin หรือ -debug":
       right-click > HARMONIE debug (admins and -debug only): every sandbox
       value of our mods, live (single player: applied here; multiplayer:
       sent to the server like vanilla's admin sandbox screen), plus each
       mod's own debug window.

    Logs to console.txt as [HARMONIE_Hub] (setup, every action, every
    failure; nothing per frame).
]]--

require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISTextEntryBox"
require "ISUI/ISContextMenu"
require "XpSystem/ISUI/ISCharacterInfoWindow"

HARMONIE_Hub = HARMONIE_Hub or {}
local Hub = HARMONIE_Hub
if Hub.loaded then return end
Hub.loaded = true
Hub.VERSION = 5
local Boot = HARMONIE_HubBoot or {}

-- ------------------------------------------------------------------ log
local function fmt(f, ...)
    local ok, s = pcall(string.format, f, ...)
    return ok and s or tostring(f)
end
local function log(f, ...) print("[HARMONIE_Hub] " .. fmt(f, ...)) end
local once = {}
local function logOnce(key, f, ...)
    if once[key] then return end
    once[key] = true
    log(f, ...)
end
Hub.log, Hub.logOnce = log, logOnce

local function T(key, ...)
    local ok, s
    if select("#", ...) > 0 then ok, s = pcall(getText, key, ...) else ok, s = pcall(getText, key) end
    return (ok and s) or key
end
local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local function nameOf(p)
    local n = call(p, "getUsername")
    return n and tostring(n) or "?"
end

-- ------------------------------------------------------------------ 1. grouping
-- every option marked ours moves next to the first one; ids follow the new
-- order when the menu numbered them by position
function Hub.regroup(context)
    local opts = type(context) == "table" and context.options
    if type(opts) ~= "table" then return 0 end
    local ours, debug, rest, first = {}, {}, {}, nil
    local off, idsByPos = nil, true
    for i, o in ipairs(opts) do
        if type(o) == "table" then
            if type(o.id) == "number" then
                off = off or (o.id - i)
                if o.id - i ~= off then idsByPos = false end
            else
                idsByPos = false
            end
            if o.harmonie then
                if not first then first = #rest + 1 end
                if o.harmonie == "debug" then debug[#debug + 1] = o else ours[#ours + 1] = o end
            else
                rest[#rest + 1] = o
            end
        else
            rest[#rest + 1] = o
        end
    end
    if not first then return 0 end
    for _, o in ipairs(debug) do ours[#ours + 1] = o end
    local new = {}
    for i = 1, #rest + 1 do
        if i == first then for _, o in ipairs(ours) do new[#new + 1] = o end end
        if rest[i] ~= nil then new[#new + 1] = rest[i] end
    end
    for i = 1, #new do opts[i] = new[i] end
    if idsByPos and off then
        for i, o in ipairs(opts) do if type(o) == "table" then o.id = i + off end end
    end
    return #ours
end

local function hookMenu(owner, ownerName, fname)
    if type(owner) ~= "table" or type(owner[fname]) ~= "function" then
        logOnce("nohook:" .. ownerName, "%s.%s not found -- our options there are not grouped", ownerName, fname)
        return
    end
    Hub.hooked = Hub.hooked or {}
    if Hub.hooked[ownerName] == owner[fname] then return end
    local orig = owner[fname]
    owner[fname] = function(...)
        local ctx = orig(...)
        if type(ctx) == "table" then
            local ok, n = pcall(Hub.regroup, ctx)
            if not ok then
                logOnce("regroupfail:" .. ownerName, "grouping our options in %s FAILED: %s", ownerName, tostring(n))
            elseif n > 0 then
                logOnce("regroup:" .. ownerName, "%s: our %d option(s) kept together (later menus not logged)", ownerName, n)
            end
        end
        return ctx
    end
    Hub.hooked[ownerName] = owner[fname]
    log("grouping our options in %s.%s", ownerName, fname)
end
function Hub.hookMenus()
    hookMenu(ISWorldObjectContextMenu, "ISWorldObjectContextMenu", "createMenu")
    hookMenu(ISInventoryPaneContextMenu, "ISInventoryPaneContextMenu", "createMenu")
    Hub.hookPool()
end

-- vanilla reuses option tables (a pool): a reused one must not stay "ours"
function Hub.hookPool()
    if Hub.poolHooked or not (ISContextMenu and type(ISContextMenu.allocOption) == "function") then return end
    Hub.poolHooked = true
    local orig = ISContextMenu.allocOption
    ISContextMenu.allocOption = function(self, ...)
        local o = orig(self, ...)
        if type(o) == "table" and o.harmonie then
            o.harmonie = nil
            if Boot.isOurIcon then
                if Boot.isOurIcon(o.iconTexture) then o.iconTexture = nil end
            elseif Boot.icon and o.iconTexture == Boot.icon() then o.iconTexture = nil end
        end
        return o
    end
end

-- ------------------------------------------------------------------ admin
-- admins (multiplayer access level "admin"; single player isAdmin()) and
-- -debug only
-- 2026-10-11: in multiplayer the game's own isAdmin() first (it is what
-- The Only Cure used, and its admin menu did show), then the access level,
-- then a B42 role named admin. The check is written to console.txt once.
function Hub.isAdmin(player)
    if getDebug and getDebug() then return true, "debug" end
    if isDebugEnabled then
        local ok, d = pcall(isDebugEnabled)
        if ok and d then return true, "debug" end
    end
    local okA, a = pcall(function() return isAdmin() end)
    if okA and a == true then return true, isClient and isClient() and "isAdmin()" or "singleplayer admin" end
    if isClient and isClient() then
        local lvl = call(player, "getAccessLevel")
        local low = lvl and string.lower(tostring(lvl)) or ""
        if low == "admin" then return true, "access level " .. tostring(lvl) end
        local role = call(player, "getRole")
        local rname = role and (call(role, "getName") or tostring(role)) or nil
        if rname and string.lower(tostring(rname)) == "admin" then return true, "role " .. tostring(rname) end
        return false, "access level " .. tostring(lvl) .. ", role " .. tostring(rname)
    end
    return false, "singleplayer, not -debug"
end

-- ------------------------------------------------------------------ the windows
-- one card per window; shown only when its mod is loaded. need(player)
-- returns nil when it can open, else the text key of what is missing.
-- accent: each card in its mod's own window colour (owner, 2026-10-24)
Hub.CARDS = {
    { id = "gtp", want = "IGUI_HUB_GTP_Want", guideTab = "overview", accent = { 0.50, 0.90, 0.52 }, -- green
      name = "IGUI_HUB_GTP_Name", desc = "IGUI_HUB_GTP_Desc",
      present = function() return GTPGuide ~= nil and GTPGuide.open ~= nil end,
      open = function(p) GTPGuide.open(p, nil, "cook") end },
    { id = "twa", want = "IGUI_HUB_TWA_Want", guideTab = "guide", accent = { 1.0, 0.78, 0.2 }, -- gold
      name = "IGUI_HUB_TWA_Name", desc = "IGUI_HUB_TWA_Desc",
      present = function() return TWACraftUI ~= nil and TWACraftUI.open ~= nil end,
      open = function(p) TWACraftUI.open(p) end },
    { id = "hm", want = "IGUI_HUB_HM_Want", guideTab = "guide", accent = { 0.3, 0.84, 1.0 }, -- sky blue
      name = "IGUI_HUB_HM_Name", desc = "IGUI_HUB_HM_Desc",
      present = function() return EHR ~= nil and EHR.UI ~= nil and EHR.UI.ShowHealthPanel ~= nil end,
      open = function(p) EHR.UI.ShowHealthPanel(p) end },
    -- owner, 2026-10-09: every window opens from here; the tabs that need a
    -- target (a vehicle, a gun in hand) are locked inside the window, and
    -- the card says so (`note`, the button stays enabled)
    { id = "svu", want = "IGUI_HUB_SVU_Want", guideTab = "guide", accent = { 0.45, 0.68, 1.0 }, -- steel blue
      name = "IGUI_HUB_SVU_Name", desc = "IGUI_HUB_SVU_Desc",
      present = function() return HSVU ~= nil and HSVU.open ~= nil end,
      note = function(p) if not (HSVU.nearVehicle and HSVU.nearVehicle(p)) then return "IGUI_HUB_NeedVehicle" end end,
      open = function(p) HSVU.open(p, HSVU.nearVehicle and HSVU.nearVehicle(p) or nil) end },
    { id = "mfs", want = "IGUI_HUB_MFS_Want", guideTab = "guide", accent = { 0.92, 0.24, 0.20 }, -- red
      name = "IGUI_HUB_MFS_Name", desc = "IGUI_HUB_MFS_Desc",
      present = function() return HMLWorkbench ~= nil and HMLWorkbench.open ~= nil end,
      open = function(p)
          HMLWorkbench.open(p, nil, true)
      end },
    -- 2026-10-20: HARMONIE - Life With Style, the wardrobe
    { id = "lws", want = "IGUI_HUB_LWS_Want", guideTab = "guide", accent = { 0.70, 0.49, 0.28 }, -- fashion brown
      name = "IGUI_HUB_LWS_Name", desc = "IGUI_HUB_LWS_Desc",
      present = function() return LWSWindow ~= nil and LWSWindow.open ~= nil end,
      open = function(p) LWSWindow.open(p, "dress") end },
    -- 2026-11-28 the hub's own Inventory Helper; since 2026-12-12 (owner's
    -- design "HARMONIE - TETRIS IS FUN") that is a mod of its own,
    -- HARMONIE_TIF: the card shows only when it is loaded and opens it
    { id = "inv", want = "IGUI_HUB_Inv_Want", accent = { 0.36, 0.86, 0.74 }, -- teal
      name = "IGUI_HUB_Inv_Name", desc = "IGUI_HUB_Inv_Desc",
      present = function() return HARMONIE_TIF ~= nil and HARMONIE_TIF.open ~= nil end,
      open = function(p) HARMONIE_TIF.open(p, "hub card") end },
}

-- ------------------------------------------------------------------ 4. open a tab
-- Owner, 2026-11-12 (1.0.0): "มีคลิกขวา เปิดแท็บ พอไปชี้ก็มีย่อยออกมาเป็นแท็บ
-- ต่างๆของม็อด Harmonie ที่สามารถเปิดได้". Each card lists its window's tabs:
-- { id, key (label text key), icon (texture path) } and opens one with
-- openTab(player, id). Right-click anywhere > "HARMONIE: open a tab" > the
-- mod > the tab.
local function tabList(ids, keyPrefix, iconDir)
    local out = {}
    for _, id in ipairs(ids) do out[#out + 1] = { id = id, key = keyPrefix .. id, icon = iconDir .. "tab_" .. id .. ".png" } end
    return out
end
local function fromTabs(list, iconDir)
    local out = {}
    for _, t in ipairs(type(list) == "table" and list or {}) do
        -- a tab with `when` (TWA's Tomb bags) only when it says so
        local shown = type(t) == "table" and t.id and (type(t.when) ~= "function" or t.when() == true)
        if shown then out[#out + 1] = { id = t.id, key = t.key, icon = iconDir .. "tab_" .. t.id .. ".png" } end
    end
    return out
end
Hub.TABS = {
    gtp = function() return tabList(GTPGuide and GTPGuide.TABS or { "cook", "overview", "vitamins", "foods", "other" }, "IGUI_GTPG_Tab_", "media/textures/GTP_UI/") end,
    twa = function() return fromTabs(TWAWorkbench and TWAWorkbench.TABS, "media/textures/TWA_UI/") end,
    hm = function()
        local keys = { ehr = "EHR", immunity = "Immunity", stats = "Stats", diagnosis = "Diagnosis", surgery = "Surgery",
            amputation = "Amputation", handbook = "Handbook", meds = "Meds", guide = "Guide" }
        local out = {}
        for _, id in ipairs({ "ehr", "immunity", "stats", "diagnosis", "surgery", "amputation", "handbook", "meds", "guide" }) do
            out[#out + 1] = { id = id, key = "UI_EHR_Tab_" .. keys[id], icon = "media/textures/HARMONIE_HomeMedic/tab_" .. id .. ".png" }
        end
        return out
    end,
    svu = function() return tabList(HSVU and HSVU.TABS or { "vehicle", "upgrades", "tiers", "guide" }, "IGUI_HSVU_Tab_", "media/textures/HSVU_UI/") end,
    mfs = function() return fromTabs(HMLWorkbench and HMLWorkbench.TABS, "media/textures/MIL_UI/") end,
    lws = function() return tabList({ "dress", "collection", "gacha", "trade", "guide" }, "IGUI_LWS_Tab_", "media/textures/HARMONIE_LWS/") end,
    inv = function() return {} end,   -- TETRIS IS FUN has one window: "Open"
}
Hub.OPEN_TAB = {
    gtp = function(p, id) GTPGuide.open(p, nil, id) end,
    twa = function(p, id)
        TWACraftUI.open(p)
        local w = TWACraftUI.window
        if w and w.setTab then w:setTab(id) end
    end,
    hm = function(p, id)
        EHR.UI.ShowHealthPanel(p)
        local w = EHR.UI.HealthPanelInstance
        if w and w.setActiveTab and id ~= "ehr" then w:setActiveTab(id) end
    end,
    svu = function(p, id)
        HSVU.open(p, HSVU.nearVehicle and HSVU.nearVehicle(p) or nil)
        local w = HSVU.window
        if w then w.tab = id; if w.refreshData then w:refreshData() end end
    end,
    mfs = function(p, id)
        HMLWorkbench.open(p, nil, true)
        local w = HMLWorkbench.instance
        if w and w.setTab then w:setTab(id) end
    end,
    lws = function(p, id) LWSWindow.open(p, id) end,
    inv = function(p, id) if HARMONIE_TIF and HARMONIE_TIF.open then HARMONIE_TIF.open(p, "hub tab") end end,
}

local texCache = {}
local function tex(path)
    if texCache[path] == nil then
        local ok, t = pcall(getTexture, path)
        texCache[path] = (ok and t) or false
    end
    return texCache[path] or nil
end

function Hub.openTab(card, player, id)
    local fn = card.openTab or Hub.OPEN_TAB[card.id]
    if not fn then return Hub.openCard(card, player) end
    local ok, err = pcall(fn, player, id)
    if ok then log("%s opened %s > %s from the right-click", nameOf(player), card.id, tostring(id))
    else log("opening %s > %s FAILED: %s -- opening the window instead", card.id, tostring(id), tostring(err)); Hub.openCard(card, player) end
end

-- Hub 5.5 (owner 2026-12-09: "a sandbox setting for the right-click open
-- tab, off by default"): one option for every mod, kept on Garden to
-- Plate's sandbox page (HARMONIE_GardenToPlate.RightClickOpenTab -- a
-- second copy in another mod would be listed and saved twice). A server
-- without Garden to Plate has no switch: the menu stays off there.
-- the sandbox switch, but an admin or a -debug game always has it (owner
-- 2026-12-14: "the right-click open-a-tab that was switched off must still
-- show for an admin or with debug on") -> on, why
-- Hub 5.8 (owner 2026-12-17: "by default no right-click HARMONIE open a
-- tab"): NEW keys so a server's saved value of the old RightClickOpenTab is
-- not read: RightClickOpenTabMenu (off) for everyone and
-- RightClickOpenTabAdmin (off) for admins / -debug -- both off = nobody.
function Hub.openTabMenuOn(player)
    local t = SandboxVars and SandboxVars.HARMONIE_GardenToPlate
    if t and t.RightClickOpenTabMenu == true then return true, "sandbox" end
    if t and t.RightClickOpenTabAdmin == true then
        local ok, admin, why = pcall(Hub.isAdmin, player)
        if ok and admin then return true, why or "admin" end
    end
    return false
end

function Hub.onOpenMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer and getSpecificPlayer(playerNum)
    local on, why = Hub.openTabMenuOn(player)
    if not on then
        logOnce("opentaboff", "right-click \"open a tab\" is off (sandbox Garden to Plate > RightClickOpenTabMenu / RightClickOpenTabAdmin, both off by default)")
        return
    end
    if why ~= "sandbox" then logOnce("opentabadmin", "right-click \"open a tab\" is off in the sandbox but shown (%s)", tostring(why)) end
    if not player or not context then return end
    local parent = context:addOption(T("IGUI_HUB_OpenMenu"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    local icon = Boot.icon and Boot.icon()
    local shown = 0
    for _, card in ipairs(Hub.CARDS) do
        local okP, present = pcall(card.present)
        if okP and present then
            shown = shown + 1
            local modOpt = sub:addOption(T(card.name), nil, nil)
            -- the H in the mod's own theme colour (owner 2026-11-17;
            -- tools/gen_h_icons.py), the gold one if the file is missing
            local cardIcon = tex("media/ui/HARMONIE_H_" .. card.id .. ".png") or icon
            if cardIcon and modOpt then modOpt.iconTexture = cardIcon end
            local note = card.note and select(2, pcall(card.note, player)) or nil
            if note and modOpt then
                local tip = ISToolTip:new(); tip:initialise(); tip:setName(T(card.name)); tip.description = T(note)
                modOpt.toolTip = tip
            end
            local tabsFn = card.tabs or Hub.TABS[card.id]
            local okT, tabs = pcall(function() return tabsFn and tabsFn() or {} end)
            if not okT then tabs = {}; logOnce("tabsfail:" .. card.id, "tabs of %s FAILED: %s", card.id, tostring(tabs)) end
            local tsub = ISContextMenu:getNew(sub)
            sub:addSubMenu(modOpt, tsub)
            if #tabs == 0 then
                local o = tsub:addOption(T("IGUI_HUB_Open"), player, function(p) Hub.openCard(card, p) end)
                if cardIcon and o then o.iconTexture = cardIcon end
            end
            for _, t in ipairs(tabs) do
                local label = T(t.key)
                if label == t.key then label = tostring(t.id) end
                local o = tsub:addOption(label, player, function(p) Hub.openTab(card, p, t.id) end)
                local ti = t.icon and tex(t.icon)
                if o then o.iconTexture = ti or cardIcon end
            end
        end
    end
    if shown == 0 then sub:addOption(T("IGUI_HUB_None"), nil, nil) end
    logOnce("openmenu:" .. shown, "right-click 'open a tab': %d window(s) listed", shown)
end

function Hub.openCard(card, player)
    local need = card.need and card.need(player)
    if need then
        log("%s: %s cannot open yet (%s)", nameOf(player), card.id, need)
        return false, need
    end
    local ok, err = pcall(card.open, player)
    if ok then log("%s opened the %s window from the HARMONIE tab", nameOf(player), card.id)
    else log("opening the %s window FAILED: %s", card.id, tostring(err)) end
    return ok
end

HARMONIE_HubPanel = ISPanel:derive("HARMONIE_HubPanel")
local P = HARMONIE_HubPanel
P.DESIRED_W = 470
local COL = {
    bg = { 0.04, 0.035, 0.05 }, card = { 0.08, 0.07, 0.10 }, cardHi = { 0.13, 0.11, 0.16 },
    gold = { 0.94, 0.77, 0.33 }, text = { 0.93, 0.92, 0.95 }, dim = { 0.66, 0.64, 0.70 }, warn = { 1.0, 0.78, 0.30 },
    btn = { 0.34, 0.26, 0.08 },
}

function P:new(x, y, w, h, playerNum)
    local o = ISPanel:new(x, y, w, h)
    setmetatable(o, self)
    self.__index = self
    o.playerNum = playerNum or 0
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.buttons = {}
    return o
end

function P:player() return getSpecificPlayer and getSpecificPlayer(self.playerNum) or getPlayer() end

function P:prerender()
    pcall(function() self:setWidthAndParentWidth(math.max(self:getWidth(), P.DESIRED_W)) end)
    if self.wantH then pcall(function() self:setHeightAndParentHeight(math.max(160, math.min(self.wantH, 760))) end) end
    self:drawRect(0, 0, self.width, self.height, 0.92, COL.bg[1], COL.bg[2], COL.bg[3])
end

local function th(font) return getTextManager():getFontHeight(font) end
local function tw(font, s) return getTextManager():MeasureStringX(font, s) end
local function wrap(text, maxW, font)
    local lines, line = {}, ""
    for word in tostring(text):gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if tw(font, try) > maxW and line ~= "" then lines[#lines + 1] = line; line = word else line = try end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

function P:render()
    local p = self:player()
    local sf, mf = UIFont.Small, UIFont.Medium
    local y, pad = 10, 12
    local icon = Boot.icon and Boot.icon()
    if icon then self:drawTextureScaled(icon, pad, y, 28, 28, 1, 1, 1, 1) end
    self:drawText(T("IGUI_HUB_Title"), pad + 36, y + 4, COL.gold[1], COL.gold[2], COL.gold[3], 1, mf)
    y = y + 40
    for _, l in ipairs(wrap(T("IGUI_HUB_Intro"), self.width - pad * 2, sf)) do
        self:drawText(l, pad, y, COL.dim[1], COL.dim[2], COL.dim[3], 1, sf); y = y + th(sf) + 1
    end
    y = y + 8
    self.buttons = {}
    local mx, my = self:getMouseX(), self:getMouseY()
    local shown = 0
    for _, card in ipairs(Hub.CARDS) do
        local okP, present = pcall(card.present)
        if okP and present then
            shown = shown + 1
            local need = card.need and p and select(2, pcall(card.need, p)) or nil
            local note = (not need) and card.note and p and select(2, pcall(card.note, p)) or nil
            -- 2026-11-16 (UX plan UX-001): what you come here to do, first
            local want = card.want and wrap(T(card.want), self.width - pad * 2 - 130, sf) or {}
            local desc = wrap(T(card.desc), self.width - pad * 2 - 130, sf)
            -- the warning wraps too (it ran past the card's edge before)
            local warn = (need or note) and wrap(T(need or note), self.width - pad * 2 - 130, sf) or {}
            local h = math.max(70, 12 + th(mf) + 4 + (#want + #desc) * (th(sf) + 1) + (#warn > 0 and (#warn * (th(sf) + 1) + 3) or 0) + 8)
            local over = mx >= pad and mx <= self.width - pad and my >= y and my <= y + h
            -- the card in its mod's colour: a tinted background, stripe, border and title
            local ac = card.accent or COL.gold
            local base = over and COL.cardHi or COL.card
            local tint = over and 0.24 or 0.14
            local c = { base[1] + (ac[1] - base[1]) * tint, base[2] + (ac[2] - base[2]) * tint, base[3] + (ac[3] - base[3]) * tint }
            self:drawRect(pad, y, self.width - pad * 2, h, 0.95, c[1], c[2], c[3])
            self:drawRectBorder(pad, y, self.width - pad * 2, h, over and 0.9 or 0.45, ac[1], ac[2], ac[3])
            self:drawRect(pad, y, 4, h, 1, ac[1], ac[2], ac[3])
            self:drawText(T(card.name), pad + 12, y + 8, ac[1], ac[2], ac[3], 1, mf)
            local ty = y + 12 + th(mf)
            for _, l in ipairs(want) do self:drawText(l, pad + 12, ty, COL.text[1], COL.text[2], COL.text[3], 1, sf); ty = ty + th(sf) + 1 end
            for _, l in ipairs(desc) do self:drawText(l, pad + 12, ty, COL.dim[1], COL.dim[2], COL.dim[3], 1, sf); ty = ty + th(sf) + 1 end
            for _, l in ipairs(warn) do
                self:drawText(l, pad + 12, ty + 2, COL.warn[1], COL.warn[2], COL.warn[3], need and 1 or 0.8, sf)
                ty = ty + th(sf) + 1
            end
            -- the open button on the right
            local bw, bh = 104, 28
            local guide = card.guideTab and (card.openTab or Hub.OPEN_TAB[card.id]) and true or false
            local bx, by = self.width - pad - bw - 10, guide and (y + 6) or (y + math.floor((h - bh) / 2))
            local enabled = not need
            local b = { x = bx, y = by, w = bw, h = bh, card = card }
            local bover = mx >= bx and mx <= bx + bw and my >= by and my <= by + bh
            local bc = { ac[1] * 0.38, ac[2] * 0.38, ac[3] * 0.38 }
            self:drawRect(bx, by, bw, bh, enabled and (bover and 1 or 0.85) or 0.35, bc[1], bc[2], bc[3])
            self:drawRectBorder(bx, by, bw, bh, enabled and 1 or 0.4, ac[1], ac[2], ac[3])
            local label = T("IGUI_HUB_Open")
            self:drawText(label, bx + math.floor((bw - tw(sf, label)) / 2), by + math.floor((bh - th(sf)) / 2),
                enabled and COL.text[1] or COL.dim[1], enabled and COL.text[2] or COL.dim[2], enabled and COL.text[3] or COL.dim[3], 1, sf)
            if enabled then self.buttons[#self.buttons + 1] = b end
            -- a second, smaller button: the window's guide / help tab
            if guide then
                local gy, gh = by + bh + 4, 22
                local g = { x = bx, y = gy, w = bw, h = gh, card = card, tab = card.guideTab }
                local gover = mx >= bx and mx <= bx + bw and my >= gy and my <= gy + gh
                self:drawRect(bx, gy, bw, gh, enabled and (gover and 0.8 or 0.5) or 0.25, bc[1], bc[2], bc[3])
                self:drawRectBorder(bx, gy, bw, gh, enabled and 0.7 or 0.3, ac[1], ac[2], ac[3])
                local gl = T("IGUI_HUB_Guide")
                self:drawText(gl, bx + math.floor((bw - tw(sf, gl)) / 2), gy + math.floor((gh - th(sf)) / 2),
                    COL.dim[1], COL.dim[2], COL.dim[3], 1, sf)
                if enabled then self.buttons[#self.buttons + 1] = g end
            end
            y = y + h + 8
        end
    end
    if shown == 0 then
        self:drawText(T("IGUI_HUB_None"), pad, y, COL.dim[1], COL.dim[2], COL.dim[3], 1, sf); y = y + th(sf) + 8
    end
    logOnce("cards:" .. tostring(shown), "HARMONIE tab: %d window card(s) shown", shown)
    self.wantH = y + 6
end

function P:onMouseDown(x, y)
    for _, b in ipairs(self.buttons or {}) do
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            pcall(function() getSoundManager():playUISound("UISelectListItem") end)
            if b.tab then Hub.openTab(b.card, self:player(), b.tab) else Hub.openCard(b.card, self:player()) end
            return true
        end
    end
    return true
end

-- Hub 5.6 (owner 2026-12-09: "the tab that opens our tabs in the character
-- window, sandbox, off by default"): HARMONIE_GardenToPlate.CharacterTab
-- (one switch for every mod, kept on Garden to Plate's page like the
-- open-a-tab right-click)
function Hub.characterTabOn()
    local t = SandboxVars and SandboxVars.HARMONIE_GardenToPlate
    return t ~= nil and t.CharacterTab == true
end

function Hub.hookCharacterWindow()
    if Hub.charHooked then return end
    if not (ISCharacterInfoWindow and ISCharacterInfoWindow.createChildren) then
        logOnce("nochar", "ISCharacterInfoWindow not found -- no HARMONIE tab")
        return
    end
    Hub.charHooked = true
    local orig = ISCharacterInfoWindow.createChildren
    ISCharacterInfoWindow.createChildren = function(self, ...)
        orig(self, ...)
        if not self.panel then return end
        if not Hub.characterTabOn() then
            logOnce("chartaboff", "HARMONIE tab in the character window is off (sandbox Garden to Plate > Character window: HARMONIE tab)")
            return
        end
        local ok, err = pcall(function()
            local view = HARMONIE_HubPanel:new(0, 8, self.panel:getWidth(), self.height - 8, self.playerNum)
            view:initialise()
            self.panel:addView(T("IGUI_HUB_Tab"), view)
            self.harmonieHubView = view
        end)
        if ok then logOnce("tab", "HARMONIE tab added to the character window")
        else log("adding the HARMONIE tab FAILED: %s", tostring(err)) end
    end
    log("character window: HARMONIE tab ready")
end

-- ------------------------------------------------------------------ 3. debug
-- our sandbox pages (the "option NS.Name" prefix of each mod's sandbox-options.txt)
Hub.NAMESPACES = {
    { ns = "HARMONIE_GardenToPlate", label = "Garden to Plate" },
    { ns = "HARMONIE_TheWayToAttack", label = "The Way To Attack" },
    { ns = "ExtensiveHealthRework", label = "How to Survive: health" },
    { ns = "HomeMedic", label = "How to Survive" },
    { ns = "TOC", label = "How to Survive: amputation" },
    { ns = "MultiplierConfig", label = "How to Survive: multipliers" },
    { ns = "HARMONIE_SVU3PartWear", label = "Car for Crash" },
    -- Hub 5.7 (2026-12-10): Mercenary Is Life has no guns any more -- a Fitness window
    { ns = "HARMONIE_ModernFirearmsSystemFix", label = "Mercenary Is Life: Fitness" },
    { ns = "LifeWithStyle", label = "Life With Style" },
}

-- every sandbox option of ours -> { [ns] = { {name, label, type, opt} } }
function Hub.collectOptions()
    local so = getSandboxOptions and getSandboxOptions()
    local wanted = {}
    for _, n in ipairs(Hub.NAMESPACES) do wanted[n.ns] = true end
    local out, total = {}, 0
    local count = so and tonumber(call(so, "getNumOptions")) or 0
    for i = 0, count - 1 do
        local opt = call(so, "getOptionByIndex", i)
        local co = opt and (call(opt, "asConfigOption") or opt)
        local name = co and call(co, "getName")
        local ns = name and tostring(name):match("^([^%.]+)%.")
        if ns and wanted[ns] then
            local label = call(opt, "getTranslatedName")
            out[ns] = out[ns] or {}
            out[ns][#out[ns] + 1] = { name = tostring(name), short = tostring(name):sub(#ns + 2), label = label and tostring(label) or nil,
                type = tostring(call(co, "getType") or "?"), opt = opt, co = co }
            total = total + 1
        end
    end
    logOnce("collect", "debug: %d sandbox options of ours found (of %d)", total, count)
    return out, total
end

-- one value: parsed into the game's own option (so it is saved), mirrored
-- into SandboxVars (so our code sees it at once); MP: sent to the server
function Hub.setOption(entry, text, player)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local old = tostring(call(entry.co, "getValueAsString") or "?")
    if text == old then return false end
    local ok, err = pcall(function() entry.co:parse(text) end)
    if not ok then
        log("%s: %s = %q was not accepted (%s)", nameOf(player), entry.name, text, tostring(err))
        return false
    end
    local now = tostring(call(entry.co, "getValueAsString") or text)
    local ns = entry.name:match("^([^%.]+)%.")
    if SandboxVars then
        SandboxVars[ns] = SandboxVars[ns] or {}
        local v = now
        if now == "true" then v = true elseif now == "false" then v = false elseif tonumber(now) then v = tonumber(now) end
        SandboxVars[ns][entry.short] = v
    end
    log("%s set %s: %s -> %s", nameOf(player), entry.name, old, now)
    return true
end

function Hub.applyAll(changed, player)
    if changed == 0 then return end
    local so = getSandboxOptions and getSandboxOptions()
    if isClient and isClient() then
        local ok, err = pcall(function() so:sendToServer() end)
        log("%d sandbox change(s) sent to the server%s", changed, ok and "" or (" -- FAILED: " .. tostring(err)))
    else
        local ok, err = pcall(function() so:toLua() end)
        if not ok then logOnce("tolua", "SandboxOptions:toLua failed (%s) -- SandboxVars were set directly", tostring(err)) end
        log("%d sandbox change(s) applied", changed)
    end
    -- our mods that cache sandbox values read them again
    if HARMONIE_GTP and HARMONIE_GTP.RefreshFromSandbox then pcall(HARMONIE_GTP.RefreshFromSandbox) end
end

HARMONIE_HubSandbox = ISPanel:derive("HARMONIE_HubSandbox")
local S = HARMONIE_HubSandbox
S.ROWS = 13
S.ROW_H = 30

function S:new(player)
    local w, h = 820, 40 + 34 + S.ROWS * S.ROW_H + 60
    local core = getCore()
    local o = ISPanel:new(math.floor((core:getScreenWidth() - w) / 2), math.floor((core:getScreenHeight() - h) / 2), w, h)
    setmetatable(o, self)
    self.__index = self
    o.player = player
    o.moveWithMouse = true
    o.backgroundColor = { r = 0.04, g = 0.035, b = 0.05, a = 0.97 }
    o.borderColor = { r = 0.94, g = 0.77, b = 0.33, a = 1 }
    o.opts, o.total = Hub.collectOptions()
    o.nsList = {}
    for _, n in ipairs(Hub.NAMESPACES) do if o.opts[n.ns] then o.nsList[#o.nsList + 1] = n end end
    o.ns = o.nsList[1] and o.nsList[1].ns or nil
    o.page = 1
    o.entries = {}
    o.message = ""
    return o
end

function S:createChildren()
    ISPanel.createChildren(self)
    local by = self.height - 42
    local function btn(x, w, label, fn)
        local b = ISButton:new(x, by, w, 30, label, self, fn)
        b:initialise(); b:instantiate()
        b.borderColor = { r = 0.94, g = 0.77, b = 0.33, a = 1 }
        self:addChild(b)
        return b
    end
    btn(self.width - 120, 108, T("IGUI_HUB_Close"), S.onClose)
    btn(self.width - 240, 108, T("IGUI_HUB_Apply"), S.onApply)
    btn(210, 60, "<", S.onPrev)
    btn(276, 60, ">", S.onNext)
    self:buildRows()
end

function S:rows()
    return (self.ns and self.opts[self.ns]) or {}
end

function S:buildRows()
    for _, e in ipairs(self.entries) do self:removeChild(e.box) end
    self.entries = {}
    local list = self:rows()
    local start = (self.page - 1) * S.ROWS
    for i = 1, S.ROWS do
        local entry = list[start + i]
        if not entry then break end
        local y = 74 + (i - 1) * S.ROW_H
        local box = ISTextEntryBox:new(tostring(call(entry.co, "getValueAsString") or ""), self.width - 210, y, 190, 24)
        box.font = UIFont.Small
        box:initialise(); box:instantiate()
        self:addChild(box)
        self.entries[#self.entries + 1] = { box = box, entry = entry }
    end
end

function S:prerender()
    ISPanel.prerender(self)
    local sf, mf = UIFont.Small, UIFont.Medium
    local icon = Boot.icon and Boot.icon()
    if icon then self:drawTextureScaled(icon, 10, 8, 24, 24, 1, 1, 1, 1) end
    self:drawText(T("IGUI_HUB_DebugTitle", tostring(self.total)), 42, 10, COL.gold[1], COL.gold[2], COL.gold[3], 1, mf)
    -- the mods on the left
    self.nsRects = {}
    local y = 44
    for _, n in ipairs(self.nsList) do
        local active = n.ns == self.ns
        local r = { x = 10, y = y, w = 186, h = 24, ns = n.ns }
        self:drawRect(r.x, r.y, r.w, r.h, active and 0.95 or 0.5, active and 0.34 or 0.10, active and 0.26 or 0.09, active and 0.08 or 0.12)
        self:drawText(n.label, r.x + 6, r.y + 4, active and COL.text[1] or COL.dim[1], active and COL.text[2] or COL.dim[2], active and COL.text[3] or COL.dim[3], 1, sf)
        self.nsRects[#self.nsRects + 1] = r
        y = y + 26
    end
    -- the options of the chosen one
    local list = self:rows()
    local pages = math.max(1, math.ceil(#list / S.ROWS))
    self:drawText(T("IGUI_HUB_Page", tostring(self.page), tostring(pages), tostring(#list)), 210, 44, COL.dim[1], COL.dim[2], COL.dim[3], 1, sf)
    for i, e in ipairs(self.entries) do
        local ry = 74 + (i - 1) * S.ROW_H
        local label = e.entry.label and e.entry.label ~= "" and e.entry.label or e.entry.short
        local maxW = self.width - 210 - 222
        while #label > 4 and tw(sf, label) > maxW do label = label:sub(1, #label - 2) end
        self:drawText(label, 210, ry + 2, COL.text[1], COL.text[2], COL.text[3], 1, sf)
        self:drawText(e.entry.short .. "  (" .. e.entry.type .. ")", 210, ry + 15, 0.5, 0.48, 0.55, 1, UIFont.NewSmall or sf)
    end
    if self.message ~= "" then self:drawText(self.message, 350, self.height - 36, COL.warn[1], COL.warn[2], COL.warn[3], 1, sf) end
end

function S:onMouseDown(x, y)
    for _, r in ipairs(self.nsRects or {}) do
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            self.ns = r.ns; self.page = 1; self:buildRows()
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end
function S:onPrev() if self.page > 1 then self.page = self.page - 1; self:buildRows() end end
function S:onNext()
    if self.page * S.ROWS < #self:rows() then self.page = self.page + 1; self:buildRows() end
end
function S:onApply()
    if not Hub.isAdmin(self.player) then
        self.message = T("IGUI_HUB_NotAdmin"); log("%s pressed Apply without admin rights -- nothing sent", nameOf(self.player)); return
    end
    local changed = 0
    for _, e in ipairs(self.entries) do
        if Hub.setOption(e.entry, e.box:getText(), self.player) then changed = changed + 1 end
    end
    Hub.applyAll(changed, self.player)
    self.message = T("IGUI_HUB_Applied", tostring(changed))
    self:buildRows()
end
function S:onClose()
    self:setVisible(false)
    self:removeFromUIManager()
    if Hub.sandboxWindow == self then Hub.sandboxWindow = nil end
end

function Hub.openSandbox(player)
    if Hub.sandboxWindow then Hub.sandboxWindow:onClose() end
    local w = HARMONIE_HubSandbox:new(player)
    w:initialise()
    w:addToUIManager()
    Hub.sandboxWindow = w
    log("%s opened the HARMONIE sandbox values", nameOf(player))
end

-- other players next to the clicked squares
local function playersAt(worldobjects, me)
    local found, list = {}, {}
    for _, v in ipairs(worldobjects or {}) do
        local sq = v and v.getSquare and v:getSquare()
        local cell = getCell and getCell()
        if sq and cell then
            for x = sq:getX() - 1, sq:getX() + 1 do
                for y = sq:getY() - 1, sq:getY() + 1 do
                    local s2 = cell:getGridSquare(x, y, sq:getZ())
                    local mo = s2 and s2:getMovingObjects()
                    for i = 0, (mo and mo:size() or 0) - 1 do
                        local o = mo:get(i)
                        if instanceof(o, "IsoPlayer") and o ~= me and not found[o] then
                            found[o] = true
                            list[#list + 1] = o
                        end
                    end
                end
            end
        end
    end
    return list
end

-- Hub 5 (owner 2026-12-26: "ดีบัก HARMONIE ต้องเป็นแท็บย่อยตามม็อดอีกที มันเยอะไป"):
-- the debug menu has one sub-menu per mod. A registered id (HARMONIE_RegisterDebug)
-- belongs to the mod in ids; one nobody knows gets a sub-menu under its own id.
-- own = the options the hub itself has for that mod (only when the mod is loaded).
-- icon = the coloured H of the mod (HubBoot TAG_CARD); a mod with nothing to
-- offer (or nothing for the player under the click) has no row at all.
Hub.DEBUG = {
    { id = "GTP", ids = { "GTP" }, own = function(add)
        if HARMONIE_AdminPanel and HARMONIE_AdminPanel.Open then
            add(T("IGUI_HUB_DebugGTP"), function(p) HARMONIE_AdminPanel.Open(p) end)
        end
    end },
    { id = "TWA", ids = { "TWA" }, own = function(add, player)      -- the weapon in hand
        if TWAWeaponDebugWindow and TWAWeaponDebugWindow.open then
            local w = call(player, "getPrimaryHandItem")
            if w and instanceof(w, "HandWeapon") then add(T("IGUI_HUB_DebugTWA"), function(p) TWAWeaponDebugWindow.open(p, w) end) end
        end
    end },
    { id = "HM", ids = { "HTSDebug", "TOC", "HM" }, own = function(add)
        if EHR and EHR.DebugV2 and EHR.DebugV2.Toggle then
            add(T("IGUI_HUB_DebugHM"), function() EHR.DebugV2.Toggle() end)
        end
    end },
    { id = "HTSL", ids = { "HTSL" } },
    { id = "SVU", ids = { "SVU" }, own = function(add)              -- after a sandbox change
        if HARMONIE_SVU3SkillCap and HARMONIE_SVU3SkillCap.applyTiers then
            add(T("IGUI_HUB_DebugSVU"), function() HARMONIE_SVU3SkillCap.applyTiers() end)
        end
    end },
    { id = "MFS", ids = { "MFS", "MIL" }, own = function(add)       -- the workbench without a gun in hand
        if HMLWorkbench and HMLWorkbench.open then
            add(T("IGUI_HUB_DebugMIL"), function(p) HMLWorkbench.open(p, nil, true) end)
        end
    end },
    { id = "LWS", ids = { "LWS", "LWSV" } },
    { id = "LAT", ids = { "LAT" } },
    { id = "RNR", ids = { "RNR" } },
    { id = "EVT", ids = { "EVT" } },
    { id = "TWID", ids = { "TWID" } },
    { id = "TIF", ids = { "TIF" } },
}
-- the groups with what is registered now, unknown ids at the end
local function debugGroups()
    local out, home = {}, {}
    for _, g in ipairs(Hub.DEBUG) do
        local q = { id = g.id, own = g.own, name = T("IGUI_HUB_Dbg_" .. g.id), list = {} }
        out[#out + 1] = q
        for _, id in ipairs(g.ids) do home[id] = q end
    end
    for _, e in ipairs(HARMONIE_HubDebug or {}) do
        local q = home[e.id]
        if not q then
            q = { id = e.id, name = e.id, list = {} }
            out[#out + 1] = q
            home[e.id] = q
        end
        q.list[#q.list + 1] = e
    end
    return out
end

function Hub.onDebugMenu(playerNum, context, worldobjects, test)
    if test then return end
    local player = getSpecificPlayer and getSpecificPlayer(playerNum)
    if not player or not context then return end
    local admin, why = Hub.isAdmin(player)
    logOnce("admincheck:" .. tostring(admin), "debug menu for %s: %s (%s)", nameOf(player), admin and "SHOWN" or "hidden", tostring(why))
    if not admin then return end
    local parent = context:addOption(T("IGUI_HUB_Debug"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    local gold = Boot.icon and Boot.icon()
    local function put(menu, label, fn, icon, from)
        local o = menu:addOption(label, player, function(p)
            log("%s: debug > %s%s", nameOf(p), from and from .. " > " or "", label)
            local ok, err = pcall(fn, p)
            if not ok then log("debug > %s FAILED: %s", label, tostring(err)) end
        end)
        if icon and o then o.iconTexture = icon end
        return o
    end
    -- one row per mod; its sub-menu comes with its first option
    local function run(menu, target)
        local rows = 0
        for _, g in ipairs(debugGroups()) do
            local icon = Boot.iconFor and Boot.iconFor(g.id) or gold
            local inner
            local function add(label, fn)
                if not inner then
                    local row = menu:addOption(g.name, nil, nil)
                    if icon and row then row.iconTexture = icon end
                    inner = ISContextMenu:getNew(menu)
                    menu:addSubMenu(row, inner)
                    rows = rows + 1
                end
                return put(inner, label, fn, icon, g.id)
            end
            if g.own and not target then
                local ok, err = pcall(g.own, add, player)
                if not ok then logOnce("dbgown:" .. g.id, "debug: the hub's options for %s failed: %s", g.id, tostring(err)) end
            end
            for _, e in ipairs(g.list) do
                local ok, err = pcall(e.fn, add, player, target)
                if not ok then logOnce("dbg:" .. e.id, "debug: %s options failed: %s", e.id, tostring(err)) end
            end
        end
        return rows
    end
    put(sub, T("IGUI_HUB_DebugSandbox"), function(p) Hub.openSandbox(p) end, gold)
    local rows = run(sub, nil)
    logOnce("dbgrows:" .. rows, "debug menu: %d mod(s) with options of their own", rows)
    -- the other players under the click: their own part, by mod as well
    for _, target in ipairs(playersAt(worldobjects, player)) do
        local tOpt = sub:addOption(T("IGUI_HUB_DebugPlayer", nameOf(target)), nil, nil)
        if gold and tOpt then tOpt.iconTexture = gold end
        local tSub = ISContextMenu:getNew(sub)
        sub:addSubMenu(tOpt, tSub)
        if run(tSub, target) == 0 then tSub:addOption(T("IGUI_HUB_DebugNothing"), nil, nil) end
    end
end

-- ------------------------------------------------------------------ setup
Hub.hookMenus()
Hub.hookCharacterWindow()
if Events then
    if Events.OnFillWorldObjectContextMenu then
        -- "open a tab" first: it leads our block (Hub.regroup keeps the order added)
        Events.OnFillWorldObjectContextMenu.Add(HARMONIE_Ours and HARMONIE_Ours(Hub.onOpenMenu, "HUB") or Hub.onOpenMenu)
        Events.OnFillWorldObjectContextMenu.Add(HARMONIE_Ours and HARMONIE_Ours(Hub.onDebugMenu, "debug") or Hub.onDebugMenu)
    end
    -- another mod may replace the menu functions after us: hook again
    if Events.OnGameStart then Events.OnGameStart.Add(Hub.hookMenus) end
end
log("HARMONIE hub %d ready (shared by our mods)", Hub.VERSION)
