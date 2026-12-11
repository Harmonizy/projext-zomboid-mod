--[[
    HARMONIE - Mercenary Is Life: the Fitness window (client).

    Owner, 2026-12-10: "take everything about guns out of Mercenary Is Life --
    it becomes a Fitness tab for exercising" (chose: delete every gun item,
    a Start button per exercise, keep the name and the mod id).

    The same red window as before (header with the title and the buttons
    close / pin / settings / A+ / A-, a tab row, cards), so the hub keeps
    opening it the same way: the global is still HMLWorkbench (Hub.CARDS
    "mfs", Hub.TABS / OPEN_TAB, the action bar) with W.open(player, nil,
    true), W.TABS, W.instance:setTab(id).

      1 fitness  every exercise of the game (FitnessExercises.exercisesType:
                 squats, push-ups, sit-ups, burpees, barbell curl, dumbbell
                 press, biceps curl) -- what it trains, the item it needs,
                 its regularity -- and a Start button. Start does what the
                 game's own Fitness window does (ISFitnessUI:equipItems +
                 onClick): the barbell / dumbbell into the hands, the other
                 hand items and worn bags off, then the game's ISFitnessAction
                 for the minutes picked (10..60, steps of 10), and when the
                 exercise ends the hand items and bags go back on (ISFitnessUI
                 :update). Greyed with the game's own reasons (too tired, too
                 heavy, sitting, in a car, too much pain, the item missing).
                 Stop = the game's Cancel. Your body: Strength / Fitness
                 levels, endurance, stiffness of legs / arms / chest / belly.
      2 guide    how exercising works in the game.

    console.txt: [HARMONIE_MFSFix] fitness: open / close / tab / start /
    stop / re-equip and every failure (nothing per frame).
]]--

require "ISUI/ISPanel"
require "HARMONIE_UIKit"

HMLWorkbench = ISPanel:derive("HMLWorkbench")
local W = HMLWorkbench
W.VERSION = 2
W.HEADER_H = 40
W.TAB_H = 58
W.CARD_T = 26
W.WIDTH, W.HEIGHT = 900, 640
-- Fitness 2.0 (owner 2026-12-10, same night): library / posture / muscles /
-- guide (HARMONIE_MIL_FitTabs.lua draws the first three). With the sandbox
-- DetailedMuscleSystem off, "library" shows the game's own exercises with a
-- Start button (W:renderFitness, the first version of this window).
W.TABS = {
    { id = "library", icon = "tab_library", key = "IGUI_MIL_Tab_library", tip = "IGUI_MIL_Tab_library_Tip" },
    { id = "posture", icon = "tab_posture", key = "IGUI_MIL_Tab_posture", tip = "IGUI_MIL_Tab_posture_Tip" },
    { id = "muscles", icon = "tab_muscles", key = "IGUI_MIL_Tab_muscles", tip = "IGUI_MIL_Tab_muscles_Tip" },
    { id = "guide", icon = "tab_guide", key = "IGUI_MIL_Tab_guide", tip = "IGUI_MIL_Tab_guide_Tip" },
}
-- the exercises, in the order the game's window lists them
W.EXERCISES = { "squats", "pushups", "situp", "burpees", "barbellcurl", "dumbbellpress", "bicepscurl" }
W.MIN_MINUTES, W.MAX_MINUTES, W.STEP_MINUTES = 10, 60, 10
-- the game's own limits (ISFitnessUI)
W.ENDURANCE_LEVEL_MAX = 2
W.HEAVY_LOAD_MAX = 2
W.PAIN_MAX = 3
W.GUIDE = {}
for i = 1, 8 do W.GUIDE[i] = { title = "IGUI_MIL_Guide_" .. i .. "_Title", body = "IGUI_MIL_Guide_" .. i .. "_Body" } end
-- red theme (the same palette as before)
W.C = {
    accent = { 0.92, 0.24, 0.20 }, accentDark = { 0.26, 0.04, 0.04 },
    background = { 0.035, 0.012, 0.014, 0.97 }, panel = { 0.075, 0.025, 0.028, 0.94 },
    header = { 0.07, 0.018, 0.02, 0.98 }, border = { 0.82, 0.22, 0.20 }, borderDim = { 0.40, 0.10, 0.10 },
    text = { 0.97, 0.92, 0.91 }, textDim = { 0.74, 0.62, 0.61 }, good = { 0.45, 0.92, 0.45 }, bad = { 1.0, 0.42, 0.38 }, warn = { 1.0, 0.80, 0.32 },
    row = { 0.11, 0.035, 0.04 }, rowAlt = { 0.085, 0.028, 0.032 },
    card = { 0.10, 0.03, 0.035, 0.93 }, tabRow = { 0.05, 0.012, 0.016 },
}

-- ----------------------------------------------------------------- log
local function fmt(f, ...)
    local ok, s = pcall(string.format, tostring(f), ...)
    return ok and s or tostring(f)
end
local function log(f, ...) print("[HARMONIE_MFSFix] fitness: " .. fmt(f, ...)) end
local logged = {}
local function logOnce(key, f, ...)
    if logged[key] then return end
    logged[key] = true
    log(f, ...)
end
local function T(key, ...)
    local ok, s = pcall(getText, key, ...)
    if ok and s then return s end
    return key
end
local function call(o, m, ...)
    if not o or type(o[m]) ~= "function" then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local texCache = {}
local function texture(name)
    if texCache[name] == nil then
        texCache[name] = getTexture("media/textures/MIL_UI/" .. name .. ".png") or false
    end
    return texCache[name] or nil
end

-- ----------------------------------------------------------------- the game's fitness
function W.exercise(id)
    local list = FitnessExercises and FitnessExercises.exercisesType
    return type(list) == "table" and list[id] or nil
end

function W.itemName(fullType)
    local ok, n = pcall(getItemDisplayName, fullType)
    if ok and n then return n end
    return tostring(fullType)
end

-- the ISFitnessAction running now (first in the queue), or nil
function W.currentAction(player)
    local ok, q = pcall(ISTimedActionQueue.getTimedActionQueue, player)
    local a = ok and q and q.queue and q.queue[1] or nil
    if a and a.Type == "ISFitnessAction" then return a end
    return nil
end

local function moodle(player, name)
    local mt = MoodleType and MoodleType[name]
    local m = call(player, "getMoodles")
    if not mt or not m then return 0 end
    local ok, v = pcall(function() return m:getMoodleLevel(mt) end)
    return ok and tonumber(v) or 0
end

-- why the player can not start any exercise now (the game's own words), or nil
function W.blocked(player)
    if not player then return "?" end
    if call(player, "getVehicle") then return T("Tooltip_CantDriveAndFitness") end
    -- admin debug (HMLFitClient.debugOn): no tired / heavy / pain limits
    if HMLFitClient and HMLFitClient.debugOn and HMLFitClient.debugOn(player) then
        if call(player, "isClimbing") then return T("IGUI_MIL_Fit_Climbing") end
        return nil
    end
    if moodle(player, "ENDURANCE") > W.ENDURANCE_LEVEL_MAX then return T("Tooltip_TooExhaustedFitness") end
    if moodle(player, "HEAVY_LOAD") > W.HEAVY_LOAD_MAX then return T("Tooltip_TooHeavyFitness") end
    if moodle(player, "PAIN") > W.PAIN_MAX then return T("Tooltip_TooMuchPainFitness") end
    if call(player, "isClimbing") then return T("IGUI_MIL_Fit_Climbing") end
    return nil
end

-- why this exercise can not start, or nil
function W.whyNot(player, id)
    local data = W.exercise(id)
    if not data then return T("IGUI_MIL_Fit_NoExercise") end
    local b = W.blocked(player)
    if b then return b end
    if data.item and not (HMLFitClient and HMLFitClient.debugOn and HMLFitClient.debugOn(player)) then
        local inv = call(player, "getInventory")
        local ok, has = pcall(function() return inv:contains(data.item, true) end)
        if not (ok and has) then return T("IGUI_MIL_Fit_NeedItem", W.itemName(data.item)) end
    end
    return nil
end

-- what an exercise trains, in our words ("legs, arms")
function W.trains(id)
    local data = W.exercise(id)
    local out = {}
    for part in tostring(data and data.stiffness or ""):gmatch("[^,%s]+") do out[#out + 1] = T("IGUI_MIL_Fit_Part_" .. part) end
    return table.concat(out, ", ")
end

-- 0..1 regularity of an exercise (the game's bar: 0..100)
function W.regularity(player, id)
    local f = call(player, "getFitness")
    local ok, v = pcall(function() return f:getRegularity(id) end)
    v = ok and tonumber(v) or 0
    return math.max(0, math.min(1, v / 100))
end

-- items to put back when the exercise ends (the game's ISFitnessUI does the same)
W.reequip = W.reequip or {}   -- playerNum -> { exe, items = { {kind, item} } }

-- Start: the game's ISFitnessUI:equipItems + onClick, without its window
function W.start(player, id, minutes)
    local why = W.whyNot(player, id)
    if why then log("start %s refused: %s", tostring(id), tostring(why)); return false, why end
    local data = W.exercise(id)
    minutes = math.max(W.MIN_MINUTES, math.min(W.MAX_MINUTES, math.floor(tonumber(minutes) or W.MIN_MINUTES)))
    local pn = player:getPlayerNum()
    local back = { exe = data.type, items = {} }
    local prim, sec = player:getPrimaryHandItem(), player:getSecondaryHandItem()
    local both = prim ~= nil and call(player, "isItemInBothHands", prim) == true
    if both then
        back.items[#back.items + 1] = { "twohands", prim }
    else
        if prim then back.items[#back.items + 1] = { "primary", prim } end
        if sec then back.items[#back.items + 1] = { "secondary", sec } end
    end
    -- admin debug without the barbell / dumbbell: empty hands (the game's
    -- action does not need the item, only the window asks for it)
    local hasItem = true
    if data.item then
        local inv = call(player, "getInventory")
        local okc, has = pcall(function() return inv:contains(data.item, true) end)
        hasItem = okc and has == true
        if not hasItem then log("admin debug: %s without %s (empty hands)", tostring(id), tostring(data.item)) end
    end
    local ok, err = pcall(function()
        if not data.prop or not hasItem then
            if prim then ISInventoryPaneContextMenu.unequipItem(prim, pn) end
            if sec and not both then ISInventoryPaneContextMenu.unequipItem(sec, pn) end
        elseif data.prop == "twohands" then
            ISWorldObjectContextMenu.equip(player, player:getPrimaryHandItem(), data.item, true, true)
        else -- "primary" / "switch": the item in the main hand, the other hand empty
            ISWorldObjectContextMenu.equip(player, player:getPrimaryHandItem(), data.item, true, false)
            player:setSecondaryHandItem(nil)
        end
        local worn = player:getWornItems()
        for i = 0, worn:size() - 1 do
            local it = worn:get(i):getItem()
            if it and instanceof(it, "InventoryContainer") then
                back.items[#back.items + 1] = { "clothing", it }
                ISTimedActionQueue.add(ISUnequipAction:new(player, it, 50))
            end
        end
        local action = ISFitnessAction:new(player, id, minutes, data, data.type)
        ISTimedActionQueue.addGetUpAndThen(player, action)
    end)
    if not ok then log("start %s FAILED: %s", tostring(id), tostring(err)); return false, tostring(err) end
    W.reequip[pn] = back
    log("start %s for %d game minutes (%d item(s) to put back after)", tostring(id), minutes, #back.items)
    return true
end

-- Stop: the game's Cancel
function W.stop(player)
    local a = W.currentAction(player)
    if not a then return false end
    pcall(function() player:setVariable("ExerciseStarted", false) end)
    local ok, err = pcall(function() a.action:forceStop() end)
    log("stop %s%s", tostring(a.exercise), ok and "" or (" FAILED: " .. tostring(err)))
    return ok
end

-- the exercise is over: hand items and bags back (ISFitnessUI:update)
function W.reequipTick()
    for pn, back in pairs(W.reequip) do
        local p = getSpecificPlayer and getSpecificPlayer(pn)
        local f = p and call(p, "getFitness")
        if not p or call(p, "isDead") then
            W.reequip[pn] = nil
        elseif f and not call(f, "getCurrentExe") then
            for _, e in ipairs(back.items) do
                local kind, item = e[1], e[2]
                pcall(function()
                    if kind == "primary" then ISWorldObjectContextMenu.equip(p, p:getPrimaryHandItem(), item, true, false)
                    elseif kind == "secondary" then ISWorldObjectContextMenu.equip(p, p:getSecondaryHandItem(), item, false, false)
                    elseif kind == "twohands" then ISWorldObjectContextMenu.equip(p, p:getPrimaryHandItem(), item, true, true)
                    else ISInventoryPaneContextMenu.wearItem(item, pn) end
                end)
            end
            log("%s over: %d item(s) put back", tostring(back.exe), #back.items)
            W.reequip[pn] = nil
        end
    end
end

-- ----------------------------------------------------------------- your body
local function perkLevel(player, name)
    local pk = Perks and Perks[name]
    if not pk then return nil end
    local ok, v = pcall(function() return player:getPerkLevel(pk) end)
    return ok and tonumber(v) or nil
end
function W.endurance(player)
    local st = CharacterStat and CharacterStat.ENDURANCE
    local stats = call(player, "getStats")
    if not st or not stats then return nil end
    local ok, v = pcall(function() return stats:get(st) end)
    return ok and tonumber(v) or nil
end
W.STIFF_PARTS = {
    legs = { "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R" },
    arms = { "UpperArm_L", "UpperArm_R", "ForeArm_L", "ForeArm_R" },
    chest = { "Torso_Upper" },
    abs = { "Torso_Lower" },
}
-- the highest stiffness (0..100) of an area, or nil when the game can not say
function W.stiffness(player, area)
    local bd = call(player, "getBodyDamage")
    if not bd or not BodyPartType then return nil end
    local best
    for _, n in ipairs(W.STIFF_PARTS[area] or {}) do
        local t = BodyPartType[n]
        local part = t and call(bd, "getBodyPart", t)
        local v = part and tonumber(call(part, "getStiffness"))
        if v then best = math.max(best or 0, v) end
    end
    return best
end

-- ----------------------------------------------------------------- prefs
W.PREFS_FILE = "HARMONIE_MIL_Window.txt"
W.pinned = true
W.textStep = 0
W.minutes = 10
function W.ensurePrefs()
    if W.prefsLoaded then return end
    W.prefsLoaded = true
    if not getFileReader then return end
    local ok, reader = pcall(getFileReader, W.PREFS_FILE, true)
    if not ok or not reader then return end
    pcall(function()
        local line = reader:readLine()
        while line do
            local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)")
            if k == "text" then W.textStep = math.max(0, math.min(2, math.floor(tonumber(v) or 0)))
            elseif k == "pinned" then W.pinned = v ~= "0"
            elseif k == "muted" then W.muted = v == "1"
            elseif k == "minutes" then W.minutes = math.max(W.MIN_MINUTES, math.min(W.MAX_MINUTES, math.floor(tonumber(v) or 10))) end
            line = reader:readLine()
        end
    end)
    pcall(function() reader:close() end)
end
function W.savePrefs()
    if not getFileWriter then return end
    local ok, writer = pcall(getFileWriter, W.PREFS_FILE, true, false)
    if not ok or not writer then return end
    pcall(function()
        writer:write("text=" .. tostring(W.textStep) .. "\n")
        writer:write("pinned=" .. (W.pinned and "1" or "0") .. "\n")
        writer:write("muted=" .. (W.muted and "1" or "0") .. "\n")
        writer:write("minutes=" .. tostring(W.minutes) .. "\n")
    end)
    pcall(function() writer:close() end)
end
local FONTS = { "Small", "Medium", "Large" }
local function fontAt(level)
    level = math.max(1, math.min(#FONTS, level))
    return UIFont[FONTS[level]] or UIFont.Small
end
function W.small() return fontAt(1 + W.textStep) end
function W.medium() return fontAt(2 + W.textStep) end
function W.sound(name)
    if W.muted then return end
    pcall(function() getSoundManager():playUISound(name) end)
end
function W.stepText(d)
    W.textStep = math.max(0, math.min(2, W.textStep + d))
    W.savePrefs()
end

W.SETTINGS_THEME = {
    bg = { 0.05, 0.015, 0.015, 0.97 }, header = { 0.08, 0.02, 0.02, 0.98 },
    row = { 0.08, 0.025, 0.025 }, rowHover = { 0.18, 0.05, 0.05 },
    border = { 0.85, 0.25, 0.22 }, borderDim = { 0.42, 0.12, 0.10 },
    accent = { 1.0, 0.42, 0.36 }, accentDark = { 0.30, 0.06, 0.05 },
    text = { 0.96, 0.92, 0.90 }, textDim = { 0.74, 0.62, 0.60 },
}
function W.openSettings()
    log("settings opened")
    HARMONIE_SettingsUI.open(T("IGUI_MIL_Set_Title"), function()
        return HARMONIE_SettingsUI.commonRows({
            getText = function() return W.textStep end,
            setText = function(v) W.stepText(v - W.textStep) end,
            resetSize = function()
                local win = W.instance
                if win then
                    local core = getCore()
                    win:setX(math.max(0, math.floor((core:getScreenWidth() - win.width) / 2)))
                    win:setY(math.max(0, math.floor((core:getScreenHeight() - win.height) / 2)))
                end
            end,
            getPin = function() return W.pinned end,
            setPin = function(v) if v ~= W.pinned then if W.instance then W.instance:togglePin() else W.pinned = v; W.savePrefs() end end end,
            getMuted = function() return W.muted == true end,
            setMuted = function(v) W.muted = v == true; W.savePrefs() end,
        })
    end, W.SETTINGS_THEME, { textStep = W.textStep })
end

-- ----------------------------------------------------------------- window
function W.contentTop() return W.HEADER_H + W.TAB_H + 6 end

function W:new(player)
    W.ensurePrefs()
    local core = getCore()
    local w, h = W.WIDTH, W.HEIGHT
    local x = math.max(0, math.floor((core:getScreenWidth() - w) / 2))
    local y = math.max(0, math.floor((core:getScreenHeight() - h) / 2))
    local o = ISPanel:new(x, y, w, h)
    setmetatable(o, self)
    self.__index = self
    o.player = player
    o.moveWithMouse = true
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.tab = "library"
    o.scroll = 0
    o.guidePage = 1
    o.buttons = {}
    o.fullH = h
    return o
end

function W:setTab(id)
    local known = false
    for _, t in ipairs(W.TABS) do if t.id == id then known = true end end
    if not known then id = "library" end
    if self.tab == id then return end
    log("tab %s -> %s", tostring(self.tab), tostring(id))
    self.tab = id
    self.scroll = 0
    W.sound("UISelectListItem")
end

function W:close()
    if self.closing then return end
    self.closing = true
    self:setVisible(false)
    self:removeFromUIManager()
    if W.instance == self then W.instance = nil end
    log("closed")
end

-- ----------------------------------------------------------------- pin
W.FOLD_DELAY_MS = 350
function W:togglePin()
    W.pinned = not W.pinned
    self.leaveAt = nil
    if W.pinned then self:expand() end
    W.savePrefs()
end
function W:collapse()
    if self.collapsed then return end
    self.collapsed = true
    self:setHeight(W.HEADER_H)
end
function W:expand()
    if not self.collapsed then return end
    self.collapsed = false
    self:setHeight(self.fullH)
    self.leaveAt = nil
end
function W:updatePin()
    if W.pinned or self.moving then
        if W.pinned then self:expand() end
        self.leaveAt = nil
        return
    end
    local mx, my = getMouseX(), getMouseY()
    local x, y = self:getAbsoluteX(), self:getAbsoluteY()
    local over = mx >= x and mx <= x + self.width and my >= y and my <= y + self.height
    local now = getTimestampMs and getTimestampMs() or 0
    if over then
        self.leaveAt = nil
        self:expand()
    elseif not self.collapsed then
        self.leaveAt = self.leaveAt or now
        if now - self.leaveAt >= W.FOLD_DELAY_MS then self:collapse() end
    end
end

-- ----------------------------------------------------------------- drawing helpers
local function fh(font) return getTextManager():getFontHeight(font) end
local function lineH(font) return fh(font) + 2 end
local function tw(font, s) return getTextManager():MeasureStringX(font, s) end
local function inside(r, x, y) return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end
local function shadowText(panel, s, x, y, c, a, font)
    a = a or 1
    panel:drawText(s, x + 1, y + 1, 0, 0, 0, a * 0.8, font)
    panel:drawText(s, x, y, c[1], c[2], c[3], a, font)
end
local function fit(s, maxW, font)
    s = tostring(s or "")
    if tw(font, s) <= maxW then return s end
    while #s > 1 and tw(font, s .. "...") > maxW do s = s:sub(1, -2) end
    return s .. "..."
end
local function wrap(text, maxW, font)
    local out = {}
    for para in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in para:gmatch("%S+") do
            local try = line == "" and word or (line .. " " .. word)
            if tw(font, try) > maxW and line ~= "" then out[#out + 1] = line; line = word else line = try end
        end
        out[#out + 1] = line
    end
    return out
end

function W:headerButtons()
    local s = 26
    local y = math.floor((W.HEADER_H - s) / 2)
    local x = self.width - s - 8
    local b = {}
    for _, id in ipairs({ "close", "pin", "settings", "plus", "minus" }) do
        b[#b + 1] = { id = id, x = x, y = y, w = s, h = s }
        x = x - s - 6
    end
    return b
end

function W:drawCard(x, y, w, h, title)
    local C = W.C
    self:drawRect(x, y, w, h, C.card[4], C.card[1], C.card[2], C.card[3])
    self:drawRectBorder(x, y, w, h, 0.75, C.borderDim[1], C.borderDim[2], C.borderDim[3])
    local th = W.CARD_T
    self:drawRect(x + 1, y + 1, w - 2, th - 1, 0.6, C.accentDark[1], C.accentDark[2], C.accentDark[3])
    self:drawRect(x + 6, y + th - 1, w - 12, 1, 0.8, C.border[1], C.border[2], C.border[3])
    local k = 9
    for _, c in ipairs({ { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x, y + h, 1, -1 }, { x + w, y + h, -1, -1 } }) do
        local cx, cy, dx, dy = c[1], c[2], c[3], c[4]
        self:drawRect(dx > 0 and cx or cx - k, dy > 0 and cy or cy - 2, k, 2, 0.95, C.accent[1], C.accent[2], C.accent[3])
        self:drawRect(dx > 0 and cx or cx - 2, dy > 0 and cy or cy - k, 2, k, 0.95, C.accent[1], C.accent[2], C.accent[3])
    end
    if title and title ~= "" then
        local font = W.small()
        self:drawRect(x + 8, y + math.floor((th - 8) / 2), 3, 8, 1, C.accent[1], C.accent[2], C.accent[3])
        shadowText(self, fit(title, w - 24, font), x + 16, y + math.floor((th - fh(font)) / 2), C.accent, 1, font)
    end
    return x + 10, y + th + 6, w - 20, h - th - 12
end

-- a button; disabled ones show `why` when hovered
function W:button(x, y, w, h, label, fn, enabled, why)
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = mx >= x and mx <= x + w and my >= y and my <= y + h
    enabled = enabled ~= false
    local C = W.C
    local font = W.small()
    self:drawRect(x, y, w, h, enabled and (over and 0.98 or 0.85) or 0.4, C.accentDark[1], C.accentDark[2], C.accentDark[3])
    if enabled and over then self:drawRect(x + 2, y + 2, w - 4, h - 4, 0.18, C.accent[1], C.accent[2], C.accent[3]) end
    self:drawRectBorder(x, y, w, h, enabled and (over and 1 or 0.8) or 0.4, C.border[1], C.border[2], C.border[3])
    label = fit(label, w - 8, font)
    shadowText(self, label, x + math.floor((w - tw(font, label)) / 2), y + math.floor((h - fh(font)) / 2), enabled and C.text or C.textDim, 1, font)
    if enabled then self.buttons[#self.buttons + 1] = { x = x, y = y, w = w, h = h, fn = fn } end
    if over and why then self.hoverTip = { text = why, x = x, y = y + h + 4 } end
end

function W:bar(x, y, w, h, frac, col)
    local C = W.C
    self:drawRect(x, y, w, h, 0.9, C.background[1], C.background[2], C.background[3])
    frac = math.max(0, math.min(1, tonumber(frac) or 0))
    if frac > 0 then self:drawRect(x + 1, y + 1, math.floor((w - 2) * frac), h - 2, 0.95, col[1], col[2], col[3]) end
    self:drawRectBorder(x, y, w, h, 0.8, C.borderDim[1], C.borderDim[2], C.borderDim[3])
end

function W:prerender()
    local C = W.C
    local hh, th = W.HEADER_H, W.TAB_H
    self.buttons = {}
    self.hoverTip = nil
    self:drawRect(0, 0, self.width, self.height, C.background[4], C.background[1], C.background[2], C.background[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, C.border[1], C.border[2], C.border[3])
    self:drawRect(1, 1, self.width - 2, hh - 1, C.header[4], C.header[1], C.header[2], C.header[3])
    self:drawRect(0, hh - 1, self.width, 1, 0.8, C.border[1], C.border[2], C.border[3])
    local font = W.medium()
    local ix = 10
    local logo = texture("emblem")
    if logo then
        self:drawTextureScaled(logo, ix, math.floor((hh - 28) / 2), 28, 28, 1, 1, 1, 1)
        ix = ix + 34
    end
    shadowText(self, fit(T("IGUI_MIL_Title"), self.width - ix - 186, font), ix, math.floor((hh - fh(font)) / 2), C.accent, 1, font)
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, b in ipairs(self:headerButtons()) do
        local over = inside(b, mx, my)
        local tint = b.id == "close" and { 0.95, 0.55, 0.45 } or C.accent
        self:drawRect(b.x, b.y, b.w, b.h, over and 0.95 or 0.75, C.accentDark[1], C.accentDark[2], C.accentDark[3])
        self:drawRectBorder(b.x, b.y, b.w, b.h, over and 1 or 0.7, tint[1], tint[2], tint[3])
        local name = b.id == "pin" and (W.pinned and "pin_on" or "pin_off") or ("icon_" .. b.id)
        local icon = b.id == "settings" and HARMONIE_SettingsUI and HARMONIE_SettingsUI.gearIcon and HARMONIE_SettingsUI.gearIcon() or texture(name)
        local disabled = (b.id == "plus" and W.textStep >= 2) or (b.id == "minus" and W.textStep <= 0)
        if icon then self:drawTextureScaled(icon, b.x + 3, b.y + 3, b.w - 6, b.h - 6, disabled and 0.35 or 1, 1, 1, 1) end
        if over then
            local key = ({ close = "IGUI_MIL_Close", pin = W.pinned and "IGUI_MIL_Unpin" or "IGUI_MIL_Pin",
                plus = "IGUI_MIL_TextBigger", minus = "IGUI_MIL_TextSmaller", settings = "IGUI_MIL_Settings" })[b.id]
            self.hoverTip = { text = T(key), x = b.x - 60, y = b.y + b.h + 4 }
        end
        local id = b.id
        self.buttons[#self.buttons + 1] = { x = b.x, y = b.y, w = b.w, h = b.h, fn = function()
            if id == "close" then self:close()
            elseif id == "pin" then self:togglePin()
            elseif id == "plus" then W.stepText(1)
            elseif id == "settings" then W.openSettings()
            else W.stepText(-1) end
        end }
    end
    if self.collapsed then return end
    self:drawRect(1, hh, self.width - 2, th, 0.92, C.tabRow[1], C.tabRow[2], C.tabRow[3])
    self:drawRect(0, hh + th - 1, self.width, 1, 0.8, C.border[1], C.border[2], C.border[3])
    local gap = 5
    local tabW = math.floor((self.width - 16 - gap * (#W.TABS - 1)) / #W.TABS)
    local x = 8
    local sf = W.small()
    for _, t in ipairs(W.TABS) do
        local active = self.tab == t.id
        local ty, tH = hh + 6, th - 12
        local bg = active and C.accentDark or C.background
        local bd = active and C.accent or C.borderDim
        self:drawRect(x, ty, tabW, tH, active and 0.98 or 0.82, bg[1], bg[2], bg[3])
        self:drawRectBorder(x, ty, tabW, tH, active and 0.95 or 0.62, bd[1], bd[2], bd[3])
        if active then
            self:drawRect(x + 2, ty + 2, tabW - 4, tH - 4, 0.16, C.accent[1], C.accent[2], C.accent[3])
            self:drawRect(x + 3, ty + tH - 5, tabW - 6, 2, 0.75, C.accent[1], C.accent[2], C.accent[3])
        end
        local size = math.min(tH - 8, 40)
        local label = fit(T(t.key), tabW - size - 24, sf)
        local icon = texture(t.icon)
        local total = size + 8 + tw(sf, label)
        local tx = x + math.floor((tabW - total) / 2)
        if icon then self:drawTextureScaled(icon, tx, ty + math.floor((tH - size) / 2), size, size, active and 1 or 0.65, 1, 1, 1) end
        shadowText(self, label, tx + size + 8, ty + math.floor((tH - fh(sf)) / 2), active and C.text or C.textDim, 1, sf)
        local bounds = { x = x, y = ty, w = tabW, h = tH }
        if inside(bounds, mx, my) then self.hoverTip = { text = T(t.tip), x = x + 30, y = ty + tH + 4 } end
        local id = t.id
        self.buttons[#self.buttons + 1] = { x = x, y = ty, w = tabW, h = tH, fn = function() self:setTab(id) end }
        x = x + tabW + gap
    end
    local top = hh + th + 2
    self:drawRect(4, top, self.width - 8, self.height - top - 4, C.panel[4], C.panel[1], C.panel[2], C.panel[3])
end

function W:render()
    if not self.collapsed then
        local x, y = 8, W.contentTop()
        local w, h = self.width - 16, self.height - y - 8
        local B = HARMONIE_Banner
        if B and B.draw then
            local state, text = "INFO_ONLY", T("IGUI_MIL_Next_" .. tostring(self.tab))
            if self.tab == "library" or self.tab == "posture" then
                local a = W.currentAction(self.player) or (HMLFitClient and HMLFitClient.currentAction(self.player))
                local b = (HMLFitClient and HMLFit and HMLFit.on("DetailedMuscleSystem")) and HMLFitClient.blocked(self.player) or W.blocked(self.player)
                if a then state, text = "IN_PROGRESS", T("IGUI_MIL_Next_fitness_busy")
                elseif b then state, text = "LOCKED", b
                else state = "READY" end
            end
            local ok, used = pcall(B.draw, self, x, y, w, state, text, W.small())
            if ok and used then y, h = y + used, h - used
            elseif not ok then logOnce("banner", "next-step banner FAILED: %s", tostring(used)) end
        end
        self:setStencilRect(x, y, w, h)
        local ok, err = pcall(function()
            local detailed = HMLFit and HMLFit.on("DetailedMuscleSystem") and self.renderLibrary
            if self.tab == "library" then
                if detailed then self:renderLibrary(x, y, w, h) else self:renderFitness(x, y, w, h) end
            elseif self.tab == "posture" and detailed then self:renderPosture(x, y, w, h)
            elseif self.tab == "muscles" and detailed then self:renderMuscles(x, y, w, h)
            elseif self.tab ~= "guide" then self:renderOff(x, y, w, h)
            else self:renderGuide(x, y, w, h) end
        end)
        self:clearStencilRect()
        if not ok then logOnce("render:" .. tostring(self.tab), "tab %s draw FAILED: %s", tostring(self.tab), tostring(err)) end
        local maxS = math.max(0, (self.contentH or 0) - h)
        if self.scroll > maxS then self.scroll = maxS end
        if HARMONIE_Scroll and HARMONIE_Scroll.bar then
            HARMONIE_Scroll.bar(self, "page", x + w - 7, y, 6, h, self.scroll, maxS, function(v) self.scroll = v end, W.C.accent, W.C.borderDim)
        end
    end
    self:drawHoverTip()
    self:updatePin()
end

function W:drawHoverTip()
    local t = self.hoverTip
    if not t or not t.text or t.text == "" or t.text:find("IGUI_", 1, true) then return end
    local C = W.C
    local font = W.small()
    local lines = wrap(t.text, 340, font)
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, tw(font, l)) end
    w = w + 16
    local h = #lines * lineH(font) + 10
    local x = math.max(4, math.min(self.width - w - 4, t.x))
    self:drawRect(x, t.y, w, h, 0.97, C.header[1], C.header[2], C.header[3])
    self:drawRectBorder(x, t.y, w, h, 1, C.border[1], C.border[2], C.border[3])
    for i, l in ipairs(lines) do shadowText(self, l, x + 8, t.y + 5 + (i - 1) * lineH(font), C.text, 1, font) end
end

-- ----------------------------------------------------------------- tab 1: fitness
function W:renderFitness(x, y, w, h)
    local C = W.C
    local sf, mf = W.small(), W.medium()
    local p = self.player
    local top = y - self.scroll
    local leftW = math.floor(w * 0.30)

    -- your body
    local bodyH = W.CARD_T + 18 + (lineH(sf) + 16) * 3 + lineH(sf) * 5 + 12
    local bx, by, bw = self:drawCard(x, top, leftW, bodyH, T("IGUI_MIL_Fit_Body"))
    for _, perk in ipairs({ { "Strength", "IGUI_MIL_Fit_Strength" }, { "Fitness", "IGUI_MIL_Fit_Fitness" } }) do
        local lv = perkLevel(p, perk[1])
        shadowText(self, T(perk[2]) .. ": " .. (lv and tostring(lv) or "?") .. " / 10", bx, by, C.text, 1, sf)
        by = by + lineH(sf) + 2
        self:bar(bx, by, bw, 8, (lv or 0) / 10, C.accent)
        by = by + 14
    end
    local en = W.endurance(p)
    shadowText(self, T("IGUI_MIL_Fit_Endurance") .. ": " .. (en and (tostring(math.floor(en * 100 + 0.5)) .. "/100") or "?"), bx, by, C.text, 1, sf)
    by = by + lineH(sf) + 2
    self:bar(bx, by, bw, 8, en or 0, C.good)
    by = by + 16
    shadowText(self, T("IGUI_MIL_Fit_Stiffness"), bx, by, C.accent, 1, sf)
    by = by + lineH(sf)
    for _, area in ipairs({ "legs", "arms", "chest", "abs" }) do
        local v = W.stiffness(p, area)
        local col = (v or 0) >= 50 and C.bad or ((v or 0) >= 20 and C.warn or C.textDim)
        shadowText(self, fit(T("IGUI_MIL_Fit_Part_" .. area) .. ": " .. (v and tostring(math.floor(v + 0.5)) or "-"), bw, sf), bx + 6, by, col, 1, sf)
        by = by + lineH(sf)
    end

    -- the time and Stop
    local rx = x + leftW + 10
    local rw = w - leftW - 10
    local ctrlH = W.CARD_T + 18 + 30
    local cx, cy, cw = self:drawCard(rx, top, rw, ctrlH, T("IGUI_MIL_Fit_Time"))
    local cur = W.currentAction(p)
    self:button(cx, cy, 30, 26, "-", function()
        W.minutes = math.max(W.MIN_MINUTES, W.minutes - W.STEP_MINUTES); W.savePrefs(); W.sound("UISelectListItem")
    end, W.minutes > W.MIN_MINUTES)
    local label = T("IGUI_MIL_Fit_Minutes", tostring(W.minutes))
    shadowText(self, label, cx + 40, cy + math.floor((26 - fh(sf)) / 2), C.text, 1, sf)
    local lx = cx + 50 + tw(sf, label)
    self:button(lx, cy, 30, 26, "+", function()
        W.minutes = math.min(W.MAX_MINUTES, W.minutes + W.STEP_MINUTES); W.savePrefs(); W.sound("UISelectListItem")
    end, W.minutes < W.MAX_MINUTES)
    local stopW = 150
    if cur then
        local name = W.exercise(cur.exercise) and W.exercise(cur.exercise).name or tostring(cur.exercise)
        shadowText(self, fit(T("IGUI_MIL_Fit_Now", tostring(name)), cw - stopW - (lx - cx) - 50, sf), lx + 44, cy + math.floor((26 - fh(sf)) / 2), C.good, 1, sf)
    end
    self:button(cx + cw - stopW, cy, stopW, 26, T("IGUI_MIL_Fit_Stop"), function() W.stop(p) end, cur ~= nil, (not cur) and T("IGUI_MIL_Fit_StopTip") or nil)

    -- the exercises
    local ey = top + ctrlH + 10
    local rowH = lineH(sf) * 2 + 22
    local listH = W.CARD_T + 12 + #W.EXERCISES * (rowH + 6)
    local ex, ey2, ew = self:drawCard(rx, ey, rw, listH, T("IGUI_MIL_Fit_Exercises"))
    local btnW = 120
    for i, id in ipairs(W.EXERCISES) do
        local ry = ey2 + (i - 1) * (rowH + 6)
        local bg = (i % 2 == 0) and C.rowAlt or C.row
        self:drawRect(ex, ry, ew, rowH, 0.9, bg[1], bg[2], bg[3])
        local data = W.exercise(id)
        local why = W.whyNot(p, id)
        local nm = data and data.name or id
        if data and data.item then nm = nm .. " (" .. W.itemName(data.item) .. ")" end
        local active = cur and cur.exercise == id
        shadowText(self, fit(nm, ew - btnW - 20, sf), ex + 8, ry + 4, active and C.good or C.text, 1, sf)
        shadowText(self, fit(T("IGUI_MIL_Fit_Trains", W.trains(id)), ew - btnW - 20, sf), ex + 8, ry + 4 + lineH(sf), C.textDim, 1, sf)
        local barW = math.max(60, ew - btnW - 160)
        local reg = W.regularity(p, id)
        local bary = ry + 6 + lineH(sf) * 2
        self:bar(ex + 8, bary, barW, 8, reg, C.warn)
        shadowText(self, T("IGUI_MIL_Fit_Regularity", tostring(math.floor(reg * 100 + 0.5))), ex + 16 + barW, bary - math.floor(fh(sf) / 2) + 4, C.textDim, 1, sf)
        local local_id = id
        self:button(ex + ew - btnW - 6, ry + math.floor((rowH - 28) / 2), btnW, 28, T("IGUI_MIL_Fit_Start"), function()
            local ok, err = W.start(p, local_id, W.minutes)
            if not ok and err then pcall(function() p:Say(err) end) end
            W.sound("UISelectListItem")
        end, why == nil and cur == nil, why or (cur and T("IGUI_MIL_Fit_Busy")) or (data and data.tooltip) or nil)
    end
    self.contentH = math.max(bodyH, ctrlH + 10 + listH) + 4
end

-- the muscle system is off in the sandbox: posture / muscles say so
function W:renderOff(x, y, w, h)
    local cx, cy = self:drawCard(x, y, w, 90, T("IGUI_MIL_Tab_" .. tostring(self.tab)))
    shadowText(self, T("IGUI_MIL_Fit_SystemOff"), cx, cy, W.C.warn, 1, W.small())
    self.contentH = 0
end

-- ----------------------------------------------------------------- tab 2: guide
function W:renderGuide(x, y, w, h)
    local C = W.C
    local sf = W.small()
    local listW = math.floor(w * 0.28)
    local lx, ly, lw = self:drawCard(x, y, listW, h, T("IGUI_MIL_GuideTitle"))
    local bh = lineH(sf) + 12
    for i, g in ipairs(W.GUIDE) do
        local by = ly + (i - 1) * (bh + 4)
        local active = self.guidePage == i
        local bg = active and C.accentDark or C.background
        local bd = active and C.accent or C.borderDim
        self:drawRect(lx, by, lw, bh, active and 0.98 or 0.8, bg[1], bg[2], bg[3])
        self:drawRectBorder(lx, by, lw, bh, active and 0.95 or 0.55, bd[1], bd[2], bd[3])
        shadowText(self, fit(tostring(i) .. ". " .. T(g.title), lw - 12, sf), lx + 8, by + 6, active and C.text or C.textDim, 1, sf)
        local idx = i
        self.buttons[#self.buttons + 1] = { x = lx, y = by, w = lw, h = bh, fn = function()
            self.guidePage = idx
            W.sound("UISelectListItem")
        end }
    end
    local g = W.GUIDE[self.guidePage] or W.GUIDE[1]
    local px, py, pw = self:drawCard(x + listW + 10, y, w - listW - 10, h, tostring(self.guidePage) .. ". " .. T(g.title))
    for _, l in ipairs(wrap(T(g.body), pw - 12, sf)) do shadowText(self, l, px, py, C.text, 1, sf); py = py + lineH(sf) end
    self.contentH = 0
end

function W:onMouseDown(x, y)
    for i = #self.buttons, 1, -1 do
        local b = self.buttons[i]
        if inside(b, x, y) then
            local ok, err = pcall(b.fn)
            if not ok then log("button FAILED: %s", tostring(err)) end
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end

function W:onMouseWheel(del)
    if self.collapsed then return false end
    local maxS = math.max(0, (self.contentH or 0) - (self.height - W.contentTop() - 8))
    self.scroll = math.max(0, math.min(maxS, self.scroll + del * 40))
    return true
end

-- helpers for HARMONIE_MIL_FitTabs.lua
W.H = { fh = fh, lineH = lineH, tw = tw, inside = inside, shadowText = shadowText, fit = fit, wrap = wrap, T = T, log = log, logOnce = logOnce }

-- ----------------------------------------------------------------- open
-- W.open(player, _, _) -- the hub calls it as (p, nil, true), the old signature
function W.open(player)
    if HMLFitClient and HMLFitClient.send then HMLFitClient.send("ask", {}) end
    player = player or (getPlayer and getPlayer() or nil)
    if not player then return false end
    if W.instance then W.instance:close() end
    local ok, win = pcall(function() return W:new(player) end)
    if not ok or not win then log("open FAILED: %s", tostring(win)); return false end
    local ok2, err = pcall(function()
        win:initialise()
        win:addToUIManager()
        win:bringToTop()
    end)
    if not ok2 then
        log("open FAILED while building: %s", tostring(err))
        pcall(function() win:removeFromUIManager() end)
        return false
    end
    W.instance = win
    log("opened (version %d)", W.VERSION)
    return true
end

function W.isOpen() return W.instance ~= nil and W.instance:getIsVisible() end

if Events and Events.OnTick and not W.tickAdded then
    W.tickAdded = true
    local last = 0
    Events.OnTick.Add(function()
        local now = getTimestampMs and getTimestampMs() or 0
        if now - last < 500 then return end
        last = now
        local ok, err = pcall(W.reequipTick)
        if not ok then logOnce("reequip", "putting items back FAILED: %s", tostring(err)) end
    end)
end

return W
