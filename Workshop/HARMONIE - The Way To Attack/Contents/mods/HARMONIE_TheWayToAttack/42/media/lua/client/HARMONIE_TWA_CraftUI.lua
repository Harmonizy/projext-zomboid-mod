--============================================================================
-- HARMONIE_TheWayToAttack -- procedural weapon-crafting UI (client)
--
-- Replaces the old vanilla-craftRecipe-based "Weapon+" tab entirely. Three
-- panels: left = recipe list (search + category filter, greyed out unless
-- the recipe's base item is owned), center = selected recipe's preview,
-- stats, required-procedure checklist, Cancel/Finish, right = the full
-- procedure library (every procedure, clickable when its own tool/material/
-- skill requirements are met). Data comes from HARMONIE_TWA_RecipeData.lua
-- (generated) and HARMONIE_TWA_Procedures.lua (the procedure library).
--============================================================================

require "HARMONIE_TWA_Font"
require "HARMONIE_TWA_Favorites"
require "HARMONIE_TWA_Picker"
require "ISUI/ISPanel"
require "HARMONIE_TWA_Display"
require "ISUI/ISButton"
require "ISUI/ISCollapsableWindow"
require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISScrollingListBox"
require "ISUI/ISContextMenu"
require "TimedActions/TWA_PracticeAction"
require "TimedActions/ISTimedActionQueue"
require "HARMONIE_TWA_AdminGrant"

-- NeatUI Framework (Workshop 3508537032, require=NeatUI_Framework in
-- mod.info forces load order) -- no `require "neatui_framework/..."` needed,
-- its NeatTool.* tables declare themselves as globals at load time (see
-- mods/workflow.txt 8.3, researched from its own real source). Used here for
-- ThreePatch-stretched panel/button chrome, so this UI doesn't look like flat
-- vanilla-default rectangles.
-- innerBG/contentBG (NeatUI's DefaultPanel textures) were dropped 2026-09-26
-- -- their base pixels are too light to sit safely under white/red text, see
-- drawNeatCard's note below. Only the button chrome and the check icon are
-- still real NeatUI assets.
local TWA_NEAT = {
    btnL = getTexture("media/ui/NeatUI/Button/Button_FULL_L.png"),
    btnM = getTexture("media/ui/NeatUI/Button/Button_FULL_M.png"),
    btnR = getTexture("media/ui/NeatUI/Button/Button_FULL_R.png"),
    check = getTexture("media/ui/NeatUI/ICON/ICON_Check.png"),
}

-- A round-trip through this UI's second real bug report: the first pass used
-- NeatUI's own CategoryText_L/M/R texture for filter tabs, but that texture
-- set is a light/pale color -- plain white drawText on top of it was
-- unreadable on every non-active tab (only the orange-tinted active one had
-- enough contrast). Fixed everywhere in this file by never drawing bare
-- drawText for anything that sits on a textured or variable background:
-- always a 1px dark drop-shadow first, so the label stays legible regardless
-- of what's under it.
local function drawTextShadowed(panel, text, x, y, r, g, b, a, font)
    panel:drawText(text, x + 1, y + 1, 0, 0, 0, a * 0.8, font)
    panel:drawText(text, x, y, r, g, b, a, font)
end

-- Bug report 2026-09-27: "วัตถุดิบที่ใช้ในกรรมวิธีบางอันมันยาวเกินไปจนล้นออก
-- ui" -- a long flexible-material alt-list (e.g. "Charcoal / CharcoalCrafted
-- / Coke x2 (0/2)") drawn as one line can run past the panel's own right
-- edge. Greedy word-wrap on spaces (every alt-list is already joined with
-- " / ", so it wraps at a sensible point) into as many lines as needed.
local function wrapTextLines(text, maxWidth, font)
    local lines = {}
    local current = ""
    for word in text:gmatch("%S+") do
        local candidate = (current == "") and word or (current .. " " .. word)
        if getTextManager():MeasureStringX(font, candidate) > maxWidth and current ~= "" then
            lines[#lines + 1] = current
            current = word
        else
            current = candidate
        end
    end
    if current ~= "" then lines[#lines + 1] = current end
    if #lines == 0 then lines[1] = text end
    return lines
end

-- Draws a card behind a list row / checklist icon, tinted by state, with a
-- small green checkmark badge in the corner once true/owned/done.
-- *** REAL BUG FIXED (2026-09-26): this used to draw NeatUI's own
-- InnerPanel_BG texture under everything, tinted by multiplying the state
-- color by 3. That texture's own base pixels are light/pale (the same root
-- cause already found once for the filter-tab texture, 8.11 round 3), so the
-- result was a much brighter grey background than the state color alone
-- would suggest -- white and red text drawn on top lost contrast exactly as
-- reported. Fixed by dropping the texture for card backgrounds entirely and
-- always using a flat drawRect, so the background color is exactly what the
-- state colors above say it is, never lightened by an unpredictable source
-- texture. ***
-- `ok` here only darkens/brightens the card background+border (met/owned
-- vs not) -- it no longer draws the checkmark badge itself. See
-- drawCheckBadge below, called separately by callers AFTER their icon
-- texture, fixing 2 real bugs reported 2026-09-26: (1) the checkmark used to
-- render behind the icon because it was drawn here, before the caller's own
-- icon draw call in the same frame; (2) it used to appear whenever a
-- procedure's requirements were simply MET, not only once actually
-- performed -- conflating "ready to do" with "already done".
local function drawNeatCard(panel, x, y, w, h, ok, selected, hovered)
    local r, g, b, a = 0.1, 0.1, 0.1, 0.92
    if selected then
        r, g, b, a = 0.3, 0.2, 0.03, 0.95
    elseif hovered then
        r, g, b, a = 0.16, 0.16, 0.16, 0.92
    elseif not ok then
        r, g, b, a = 0.06, 0.06, 0.06, 0.85
    end
    panel:drawRect(x, y, w, h, a, r, g, b)
    local edgeR, edgeG, edgeB, edgeA = 0.35, 0.35, 0.35, 0.6
    if selected then edgeR, edgeG, edgeB, edgeA = 1, 0.7, 0.2, 1 end
    panel:drawRectBorder(x, y, w, h, edgeA, edgeR, edgeG, edgeB)
end

-- Small green checkmark badge -- call this AFTER drawing the cell's own icon
-- texture so it always renders on top, never underneath it.
local function drawCheckBadge(panel, x, y, w)
    if TWA_NEAT.check then
        panel:drawTextureScaled(TWA_NEAT.check, x + w - 20, y + 4, 16, 16, 1, 1, 1, 1)
    end
end

-- A ThreePatch-skinned ISButton (the exact pattern confirmed working from
-- Modern Status's own real MS_LongButton.lua, see mods/workflow.txt 8.3).
TWANeatButton = ISButton:derive("TWANeatButton")

function TWANeatButton:new(x, y, w, h, title, target, onclick)
    local o = ISButton:new(x, y, w, h, title, target, onclick)
    setmetatable(o, self)
    self.__index = self
    o:setDisplayBackground(false)
    o.neatTint = { r = 1, g = 1, b = 1 }
    o.neatTextures = { TWA_NEAT.btnL, TWA_NEAT.btnM, TWA_NEAT.btnR }
    return o
end

-- 2026-10-02: the main-step buttons (Start, Confirm procedure, Finish) set
-- `pulse` to stand out while they can be pressed.
-- R67: a blinking yellow tick instead of the glow; R68 ("เปลี่ยนติ๊กเหลือง
-- เป็นจุดเหลือง และทำให้ขึ้นในกรรมวิธีที่ต้องทำที่ยังไม่ได้ทำด้วย"): a
-- blinking yellow DOT, on these buttons (left edge) and on every required
-- procedure of a started craft that is not done yet. It fades in and out
-- once every BLINK_MS -- "this is next".
TWABlink = TWABlink or {}
TWABlink.MS = 900
TWABlink.TEX = getTexture("media/textures/TWA_UI_DotYellow.png")
function TWABlink.level()
    local ms = getTimestampMs and getTimestampMs() or 0
    return 0.5 + 0.5 * math.sin((ms % TWABlink.MS) / TWABlink.MS * 2 * math.pi)
end
function TWABlink.draw(panel, x, y, size, p)
    local a = 0.2 + 0.8 * (p or TWABlink.level())
    if TWABlink.TEX then
        panel:drawTextureScaled(TWABlink.TEX, x, y, size, size, a, 1, 1, 1)
    else
        panel:drawRect(x, y, size, size, a, 1, 0.84, 0.1)
    end
end

function TWANeatButton:pulseLevel()
    if not self.pulse or self.enable == false or self:isMouseOver() then return nil end
    return TWABlink.level()
end

function TWANeatButton:drawTick(p)
    local size = math.min(14, self.height - 8)
    TWABlink.draw(self, 6, (self.height - size) / 2, size, p)
end

function TWANeatButton:render()
    local disabled = self.enable == false
    local alpha = disabled and 0.35 or (self:isMouseOver() and 1 or 0.85)
    local t = self.neatTint
    local drew = NeatTool.ThreePatch.drawHorizontal(self, 0, 0, self.width, self.height,
        self.neatTextures[1], self.neatTextures[2], self.neatTextures[3], alpha, t.r, t.g, t.b)
    if not drew then
        self:drawRectBorder(0, 0, self.width, self.height, alpha, t.r, t.g, t.b)
    end
    -- R70: a picture instead of text (the window's pin)
    if self.icon then
        local sz = math.min(self.width, self.height) - 6
        self:drawTextureScaled(self.icon, (self.width - sz) / 2, (self.height - sz) / 2, sz, sz, disabled and 0.4 or 1, 1, 1, 1)
    elseif self.title and self.title ~= "" then
        local font = self.font or TWAFont.small()
        local textW = getTextManager():MeasureStringX(font, self.title)
        local textH = getTextManager():getFontHeight(font)
        drawTextShadowed(self, self.title, (self.width - textW) / 2, (self.height - textH) / 2, 1, 1, 1, 1, font)
    end
    local p = self:pulseLevel()
    if p then self:drawTick(p) end
    -- Hub 5.4: a Refresh button glows while its list is out of date
    if self.refreshScope and HARMONIE_Refresh and HARMONIE_Refresh.glow then
        local stale = HARMONIE_Refresh.glow(self, 0, 0, self.width, self.height, self.refreshScope)
        if stale ~= self.wasStale then
            self.wasStale = stale
            self:setTooltip(HARMONIE_Refresh.tip(self.refreshScope))
        end
    end
end

-- Flat, guaranteed-readable filter tab: NOT texture-based (that's what broke
-- last time -- pale ThreePatch chrome with plain white text on top made
-- every non-active tab's label invisible). A solid fill + shadowed text reads
-- correctly no matter the theme.
TWATabButton = ISButton:derive("TWATabButton")

function TWATabButton:new(x, y, w, h, title, target, onclick)
    local o = ISButton:new(x, y, w, h, title, target, onclick)
    setmetatable(o, self)
    self.__index = self
    o:setDisplayBackground(false)
    return o
end

function TWATabButton:isActiveTab()
    return self.target and self.target.recipeList and self.target.recipeList.filterCategory == self.internal
end

-- Same flat-fill button, checked against the tier filter instead of the
-- category filter (request 2026-09-26: "filter by tier too").
TWATierTabButton = TWATabButton:derive("TWATierTabButton")

function TWATierTabButton:isActiveTab()
    return self.target and self.target.recipeList and self.target.recipeList.filterTier == self.internal
end

-- Same layout as TWATabButton:render(), but the active/border color comes
-- from the tier's own real color (`self.neatTint`, set at creation) instead
-- of the fixed orange -- so each tier tab reads at a glance (request
-- 2026-09-26: "color-code by tier").
function TWATierTabButton:render()
    local active = self:isActiveTab()
    local hovered = self:isMouseOver()
    -- Round 23: "All" has no tier colour -- it lit nothing when chosen.
    local t = self.neatTint or { r = 1, g = 0.6, b = 0.15 }
    local r, g, b, a = 0.18, 0.18, 0.18, 0.9
    if active and t then
        r, g, b, a = t.r, t.g, t.b, 1
    elseif hovered then
        r, g, b, a = 0.28, 0.28, 0.28, 0.95
    end
    self:drawRect(0, 0, self.width, self.height, a, r, g, b)
    local borderColor = t or { r = 0.4, g = 0.4, b = 0.4 }
    self:drawRectBorder(0, 0, self.width, self.height, active and 1 or 0.5, borderColor.r, borderColor.g, borderColor.b)
    -- Always-visible bottom strip in the tier's own color, even when inactive
    -- (request 2026-09-26: "arrange the filter section to look nicer") --
    -- so the rarity color reads at a glance instead of only appearing once a
    -- tab is clicked, same idea as the recipe list's own tier-color strip.
    if self.neatTint then
        self:drawRect(0, self.height - 3, self.width, 3, 1, t.r, t.g, t.b)
    end
    if self.title and self.title ~= "" then
        local font = self.font or TWAFont.small()
        local textW = getTextManager():MeasureStringX(font, self.title)
        local textH = getTextManager():getFontHeight(font)
        drawTextShadowed(self, self.title, (self.width - textW) / 2, (self.height - textH) / 2 - 1, 1, 1, 1, 1, font)
    end
end

function TWATabButton:render()
    local active = self:isActiveTab()
    local hovered = self:isMouseOver()
    local r, g, b, a = 0.18, 0.18, 0.18, 0.9
    if active then
        r, g, b, a = 0.85, 0.5, 0.1, 1
    elseif hovered then
        r, g, b, a = 0.28, 0.28, 0.28, 0.95
    end
    self:drawRect(0, 0, self.width, self.height, a, r, g, b)
    self:drawRectBorder(0, 0, self.width, self.height, active and 1 or 0.5,
        active and 1 or 0.4, active and 0.7 or 0.4, active and 0.2 or 0.4)
    if self.title and self.title ~= "" then
        local font = self.font or TWAFont.small()
        local textW = getTextManager():MeasureStringX(font, self.title)
        local textH = getTextManager():getFontHeight(font)
        drawTextShadowed(self, self.title, (self.width - textW) / 2, (self.height - textH) / 2, 1, 1, 1, 1, font)
    end
end

TWACraftUI = TWACraftUI or {}

-- R70 ("ข้อความล้นในแต่ละสูตร ของหน้ารายการสูตร"): shorten `text` to `maxW`
-- pixels by whole characters (Thai is 3 bytes a letter in UTF-8 -- cutting
-- bytes would leave a broken letter), ".." at the end.
function TWACraftUI.fitText(text, maxW, font)
    text = tostring(text or "")
    local tm = getTextManager()
    font = font or TWAFont.small()
    if maxW <= 0 then return "" end
    if tm:MeasureStringX(font, text) <= maxW then return text end
    local s = text
    while #s > 0 and tm:MeasureStringX(font, s .. "..") > maxW do
        local i = #s
        while i > 1 and s:byte(i) >= 0x80 and s:byte(i) < 0xC0 do i = i - 1 end
        s = s:sub(1, i - 1)
    end
    return s .. ".."
end

-- R68 ("ขนาดหน้าต่างเล็กไป สำหรับคนจอใหญ่"): every size below is laid out
-- for scale 1 and multiplied by the window scale (Options > Mods > "Window
-- size": Auto / Normal / Large / Extra large; Auto picks by screen height).
-- The text size follows (TWAFont.bump). S(px) scales one number.
local UI_S = 1
local function S(px) return math.floor(px * UI_S + 0.5) end
local WINDOW_W, WINDOW_H, LEFT_W, CENTER_W, RIGHT_W, COL_GAP, PANEL_H
local function applyLayout(scale)
    UI_S = scale or 1
    -- R69: Home Medic's layout -- a header (title, volume, close) and a row
    -- of icon tabs above the content (TWAWorkbench draws them)
    WINDOW_W, WINDOW_H = S(1000), S(700)
    -- R70: PANEL_H 520 -> 494, the card title strips take the rest
    LEFT_W, COL_GAP, PANEL_H = S(280), S(10), S(494)
    -- craft page: the recipe card on the left, the procedure details on the right
    CENTER_W = S(440)
    RIGHT_W = WINDOW_W - 10 - CENTER_W - COL_GAP - 10
    if TWAFont then TWAFont.bump = (UI_S >= 1.45 and 2) or (UI_S >= 1.2 and 1) or 0 end
end
applyLayout(1)

TWACraftUI.SCALES = { 1, 1.25, 1.5 }
function TWACraftUI.layoutScale()
    local choice = 1
    local o = TWAOptions and TWAOptions.uiWindowSize
    if o and o.getValue then
        local ok, v = pcall(o.getValue, o)
        if ok then choice = math.floor(tonumber(v) or 1) end
    end
    local core = getCore()
    local sw = core and core:getScreenWidth() or 1920
    local sh = core and core:getScreenHeight() or 1080
    if TWAWorkbench and TWAWorkbench.ensurePrefs then TWAWorkbench.ensurePrefs() end
    local scale
    if TWACraftUI.userScale then
        -- R70: the size the player dragged the window to
        scale = TWACraftUI.userScale
    elseif choice >= 2 and choice <= 4 then
        scale = TWACraftUI.SCALES[choice - 1]
    else
        scale = (sh >= 2000 and 1.5) or (sh >= 1400 and 1.25) or 1
    end
    -- never bigger than the screen
    scale = math.min(scale, TWACraftUI.maxScale())
    -- R69: the tab bar made the window 700 tall; a 720p screen shrinks it a bit
    return math.max(TWACraftUI.MIN_SCALE, scale)
end

TWACraftUI.MIN_SCALE = 0.85
-- never bigger than the screen
function TWACraftUI.maxScale()
    local core = getCore()
    local sw = core and core:getScreenWidth() or 1920
    local sh = core and core:getScreenHeight() or 1080
    return math.max(TWACraftUI.MIN_SCALE, math.min((sw - 20) / 1000, (sh - 40) / 700))
end

-- Weapon-modification parts (Grip/Head/Tactical/Weight) are intentionally not
-- listed here any more -- request 2026-09-26: they're out of scope for this
-- crafting UI entirely (still real items, attached via the separate weapon-
-- modification UI, just no longer craftable through this one).
-- Bug report 2026-09-27: "ไอเท็มใหม่ที่ฉันให้สร้างอยู่ไหน ทำไมไม่มีใน ui
-- สร้าง" -- the 6 new Metallurgy material items (category = "Material")
-- were real and present in the data all along, but had no dedicated filter
-- tab -- they only ever showed under All/Available, which is exactly the
-- kind of thing easy to miss while clicking through category tabs looking
-- for them (a real usability gap flagged, not fixed, when they were added).
-- Added a real "Material" tab here instead of just re-explaining the
-- limitation.
-- Labels are plain English, NOT translated (request 2026-09-28: "filter
-- หมวดหมู่ให้ใช้ภาษาอังกฤษ") -- same convention already established for
-- tier names (TIER_INFO above) and TIER_TABS's own tier labels.
local CATEGORY_TABS = {
    -- These two are translated (request 2026-09-28: "เปลี่ยนชื่อ filter all
    -- เป็น ทั้งหมด, avalaible เป็น คราฟได้"); the weapon categories stay
    -- plain English as before.
    { key = "All", labelKey = "IGUI_TWA_FilterAll" },
    { key = "Favorites", labelKey = "IGUI_TWA_FilterFavorites" }, -- R68
    { key = "Available", labelKey = "IGUI_TWA_FilterAvailable" },
    { key = "Axe", label = "Axe" },
    { key = "SmallBlade", label = "Small Blade" },
    { key = "Blunt", label = "Blunt" },
    { key = "SmallBlunt", label = "Small Blunt" },
    { key = "LongBlade", label = "Long Blade" },
    { key = "Spear", label = "Spear" },
    { key = "Material", label = "Material" },
    { key = "Gem", label = "Gem" }, -- round 16: the Gemstone recipe
    { key = "BagUp", labelKey = "IGUI_TWA_FilterBagUp" },     -- 1.2.0: bag upgrade items
    { key = "BagTier", labelKey = "IGUI_TWA_FilterBagTier" }, -- 1.2.0: bag tiers
    -- 1.3.0 (owner): one filter per add-on kind (recipe.bagKind)
    { key = "BagK_cap", labelKey = "IGUI_TWA_FilterBagK_cap" },
    { key = "BagK_wr", labelKey = "IGUI_TWA_FilterBagK_wr" },
    { key = "BagK_run", labelKey = "IGUI_TWA_FilterBagK_run" },
    { key = "BagK_combat", labelKey = "IGUI_TWA_FilterBagK_combat" },
    { key = "BagK_weight", labelKey = "IGUI_TWA_FilterBagK_weight" },
    { key = "BagK_attachS", labelKey = "IGUI_TWA_FilterBagK_attachS" },
    { key = "BagK_attachL", labelKey = "IGUI_TWA_FilterBagK_attachL" },
}

-- Rarity tiers (request 2026-09-26): computed at generation time from DPS
-- (avgDamage * BaseSpeed) against FIXED thresholds, baked into
-- TWARecipeData.Stats[x].tier. Full 8-tier scale. Legendary and Prototype
-- swapped positions (request 2026-09-26, given as a full explicit table):
-- (1.2.4: Epic < 3.5, Elite < 5, Legendary <= 6, Prototype > 6 -- TierTooltip.lua),
-- earlier: Legendary < 10, Prototype >= 10 -- gen_
-- craftdata.js's DPS_TIER_THRESHOLDS is the source of truth for the actual
-- boundary; only the NAMES/colors here need to track which number each one
-- is attached to. TIER_INFO below keeps all 8 (still used for the recipe-
-- list color strip and the center-panel tier label); TIER_TABS (the filter
-- row) omits Junk and Prototype on purpose -- that exclusion is about the
-- NAMES, not fixed tier numbers, so it moved with "Prototype" to slot 8.
-- Names are plain English, NOT translated (request 2026-09-26: "ไม่ต้องแปล
-- ชื่อ tier").
local TIER_INFO = {
    [1] = { name = "Junk", r = 1.0, g = 1.0, b = 1.0 },
    [2] = { name = "Common", r = 0.3, g = 0.7, b = 1.0 },
    [3] = { name = "Uncommon", r = 0.25, g = 0.85, b = 0.3 },
    [4] = { name = "Rare", r = 1.0, g = 0.45, b = 0.75 },
    [5] = { name = "Epic", r = 0.65, g = 0.3, b = 0.95 },
    [6] = { name = "Elite", r = 1.0, g = 0.55, b = 0.15 },
    [7] = { name = "Legendary", r = 1.0, g = 0.85, b = 0.15 },
    [8] = { name = "Prototype", r = 0.85, g = 0.2, b = 0.15 },
}
-- Junk (1) and Prototype (now 8) are intentionally left OUT of this list --
-- both tiers still exist (TIER_INFO above, the generated Stats table, and
-- the real-item tooltip all still know about them), they just aren't
-- offered as filter choices in this specific window.
local TIER_TABS = {
    { key = "All", labelKey = "IGUI_TWA_FilterAll" },
    { key = 2, label = "Common" },
    { key = 3, label = "Uncommon" },
    { key = 4, label = "Rare" },
    { key = 5, label = "Epic" },
    { key = 6, label = "Elite" },
    { key = 7, label = "Legendary" },
}

local function getItemScript(fullType)
    local ok, item = pcall(function() return ScriptManager.instance:getItem(fullType) end)
    if ok then return item end
    return nil
end

local function getItemTexture(icon)
    if not icon then return nil end
    return getTexture("media/textures/Item_" .. icon .. ".png")
end

-- Lazily-built id -> recipe lookup (request 2026-09-27: resuming an
-- Incomplete item only has the recipe's id, stamped into its own ModData --
-- see TWACraftWindow:resumeFromItem). Not baked into the GENERATED
-- HARMONIE_TWA_RecipeData.lua itself -- that file gets regenerated from
-- scratch by gen_craftdata.js often enough this session that adding to it
-- would mean also touching the generator; a small runtime cache here needs
-- no generator change and costs nothing (built once, on first use).
-- Moved to shared/HARMONIE_TWA_CraftState.lua (request 2026-09-28,
-- multiplayer fix): the server-side complete() of the crafting actions needs
-- the same lookup from the plain recipe id it is handed. Kept exported here
-- under its old name for anything still calling it through TWACraftUI.
local function getRecipeById(id)
    return TWACraftState.getRecipeById(id)
end
TWACraftUI.getRecipeById = getRecipeById

-- Request 2026-09-27: "คลิกขวาเปิด ui ผ่านอาวุธจะค้นหาชื่ออาวุธนั้นโดย
-- อัตโนมัติ...คลิกขวาเปิด ui ผ่านชิ้นส่วนตั้งต้นจะค้นหาด้วยชื่อของชิ้นส่วน"
-- -- classifies a fullType as either something this UI can PRODUCE (any
-- recipe.result) or something it CONSUMES (any recipe's base/base2/baseAlt),
-- returning that item's own display name to prefill the search box with --
-- or nil for anything neither (falls through to a plain blank-search open,
-- covering "right-click any other item/floor/table" from the same request).
-- Checked in this order deliberately: some items (the 5 tiered MaterialBars)
-- are BOTH a Metallurgy recipe's own result AND a weapon recipe's base2 --
-- treating "producible" as the answer people actually want when right-
-- clicking that exact item (how do I make more of this) rather than "what
-- can I build WITH this", though either reading would be defensible.
function TWACraftUI.autoSearchNameFor(fullType)
    if not fullType then return nil end
    local isResult, isBase = false, false
    for _, recipe in ipairs(TWARecipeData.List) do
        if recipe.result == fullType then isResult = true break end
    end
    if not isResult then
        for _, recipe in ipairs(TWARecipeData.List) do
            local isBase = recipe.base2 == fullType
            for _, t in ipairs(TWACraftState.baseTypes(recipe)) do if t == fullType then isBase = true end end
            if isBase then
                isBase = true
                break
            end
        end
    end
    if not isResult and not isBase then return nil end
    local it = getItemScript(fullType)
    return it and it:getDisplayName() or fullType
end

-- `recipe.base` is either nil (no starting item needed at all) or a SINGLE
-- real fullType string -- every recipe has exactly one starting item now
-- (request 2026-09-27: "ปรับให้ทุกอันมีชิ้นงานตั้งต้นเพียงชิ้นเดียว"). The
-- earlier base+base2 two-slot system and interchangeable-alternatives lists
-- (e.g. "any of 4 Metal Ingot types") are gone -- gen_craftdata.js now
-- resolves each recipe down to one specific real item at generation time.
-- `recipe.baseAlt`, when present, is a single OPTIONAL substitute for that
-- same slot -- NOT a return to multi-item lists (request 2026-09-27: "อะไรที่
-- ใช้แท่งแร่เป็นขิ้นงานตั้งต้น ให้สามารถใช้ท่อเหล็กแทนได้" -- anything based
-- on a Metal Ingot can also use a Metal Pipe).
-- request 2026-09-27: "ทำให้สูตรไอเท็ม uncommon ทุกชิ้นใช้ชิ้นส่วนตั้งต้น
-- ชิ้นที่ 2 (ไม่ใช่ optional) เป็น แท่งวัตถุดิบ Uncommon...โดยใช้แท่งวัตถุดิบ
-- ของ tier ตัวเอง" -- reintroduces a real, REQUIRED `base2` slot (both base
-- AND base2 must be owned) -- NOT an OR-alternative like the removed
-- MetalPipe `baseAlt`, which stays supported here too (still dead data-side
-- since nothing emits it any more, but harmless to leave).
-- Round 25: the recipe list asks for every visible row every frame, and
-- each answer walks the bags and the containers nearby -- remember it for
-- half a second per recipe.
-- 1.4.0 (owner 2026-11-21, "lists keep refreshing as if searching -- a
-- refresh button, nothing automatic"): every list answer here is kept until
-- the TWA refresh generation changes (Refresh button in the header, the
-- window opening, or one of our actions finishing) -- HARMONIE_Refresh.
local function twaGen() return HARMONIE_Refresh and HARMONIE_Refresh.gen("TWA") or 0 end
TWACraftUI = TWACraftUI or {}
TWACraftUI.gen = twaGen
function TWACraftUI.lookAgain(why) if HARMONIE_Refresh then HARMONIE_Refresh.bump("TWA", why) end end
function TWACraftUI.lookAgainAfter(player, why)
    if HARMONIE_Refresh and HARMONIE_Refresh.afterActions then HARMONIE_Refresh.afterActions("TWA", player, why)
    else TWACraftUI.lookAgain(why) end
end
local ownsCache = {}
local ownsBaseNow
local function ownsBase(recipe, player)
    local g = twaGen()
    local c = ownsCache[recipe]
    if c and c.player == player and c.gen == g then return c.ok end
    local ok = ownsBaseNow(recipe, player)
    ownsCache[recipe] = { gen = g, ok = ok, player = player }
    return ok
end

ownsBaseNow = function(recipe, player)
    if not recipe.base then return true end
    local inv = TWASources.get(player) -- round 13: nearby containers/floor too
    local hasBase = false
    for _, t in ipairs(TWACraftState.baseTypes(recipe)) do
        -- round 19: a copy that really fits (gem state, not someone's bookmark)
        if TWACraftState.countBase(player, recipe, t) >= 1 then hasBase = true break end
    end
    if not hasBase then return false end
    if recipe.base2 and inv:getItemCountRecurse(recipe.base2) < TWACraftState.base2Qty(recipe) then return false end
    return true
end

-- Prefer the baked icon (resolved at generation time from the item's real
-- Icon-or-first-IconsForTexture field -- see gen_craftdata.js) over a live
-- item:getIcon() lookup, which returns nothing for IconsForTexture-only
-- items (bug report 2026-09-26: several recipe rows showed no image at
-- all). Falls back to the runtime script lookup for anything not baked.
local function resultIcon(fullType)
    local stats = TWARecipeData.Stats[fullType]
    if stats and stats.icon then return getItemTexture(stats.icon) end
    local item = getItemScript(fullType)
    return item and getItemTexture(item:getIcon())
end

-- Round 19: a recipe can carry its own name, picture and tier (the gem-
-- refining recipes, whose `result` is only a stand-in -- the gem you get is
-- the gem you put in). Everything that shows a recipe goes through these.
local function recipeStats(recipe)
    return recipe.stats or TWARecipeData.Stats[recipe.result]
end
local function recipeName(recipe)
    if recipe.nameKey then return getText(recipe.nameKey) end
    local item = getItemScript(recipe.result)
    return item and item:getDisplayName() or recipe.result
end
local function recipeIcon(recipe)
    local st = recipeStats(recipe)
    if st and st.icon then return getItemTexture(st.icon) end
    return resultIcon(recipe.result)
end

-- Readable name for the recipe's base requirement -- shows "X / Y" when a
-- baseAlt substitute exists.
local function baseDisplayName(base, baseAlt)
    if not base then return "" end
    local it = getItemScript(base)
    local name = it and it:getDisplayName() or base
    if type(baseAlt) == "table" then
        -- A list ("any stone"): the first name and how many more.
        local n = 0
        local sm = ScriptManager.instance
        for _, t in ipairs(baseAlt) do if sm:getItem(t) then n = n + 1 end end
        if n > 0 then name = name .. " (+" .. n .. ")" end
    elseif baseAlt then
        local altIt = getItemScript(baseAlt)
        name = name .. " / " .. (altIt and altIt:getDisplayName() or baseAlt)
    end
    return name
end

-- Recipe list (left panel) -- a real ISScrollingListBox, the same proven
-- component every scrollable list in vanilla uses (confirmed by reading its
-- own source: it manages its own scrollbar/stencil-clipping/scroll-height
-- entirely internally via prerender(), which a hand-rolled ISPanel does not
-- get for free -- that was the real cause of the missing scrollbars before).

TWARecipeScrollList = ISScrollingListBox:derive("TWARecipeScrollList")

function TWARecipeScrollList:new(x, y, w, h, ui)
    local o = ISScrollingListBox:new(x, y, w, h)
    setmetatable(o, self)
    self.__index = self
    o.ui = ui
    -- R67/R68: taller rows for bigger text / a bigger window; R70: always
    -- room for the three lines of text (Thai lines are taller)
    o.itemheight = math.max(S(58) + 2 * TWAFont.grow(0), 3 * TWAFont.lineH() + S(12))
    o.font = TWAFont.small()
    o.drawBorder = true
    o.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 0.95 }
    o.borderColor = { r = 0.4, g = 0.4, b = 0.4, a = 0.6 }
    o.filterCategory = "All"
    o.filterTier = "All"
    o.scope = "weapons" -- R69: "weapons" (tab 2) or "materials" (tab 3)
    o.searchText = ""
    o:setOnMouseDownFunction(o, TWARecipeScrollList.onRowClick)
    return o
end

function TWARecipeScrollList:onRowClick(recipe)
    -- Always selectable, even without the base item owned yet -- the craft
    -- page is how the player finds out what's needed in the first place;
    -- Finish itself stays gated on actually owning it (see allProceduresDone).
    -- R68: picking a recipe opens its craft page.
    self.ui:openRecipe(recipe)
end

-- R68: the star at the right end of a row (left of the scroll bar) marks
-- a favourite instead of opening the recipe.
TWARecipeScrollList.STAR_PX = 22
function TWARecipeScrollList:starRect()
    local size = S(self.STAR_PX)
    return self:getWidth() - 16 - size - 6, size
end
function TWARecipeScrollList:onMouseDown(x, y)
    if #self.items > 0 then
        local row = self:rowAt(x, y)
        local sx, size = self:starRect()
        if row >= 1 and row <= #self.items and x >= sx - 4 and x <= sx + size + 4 then
            local recipe = self.items[row].item
            TWAFavorites.toggle(recipe.id)
            getSoundManager():playUISound("UISelectListItem")
            self:refresh()
            return true
        end
    end
    return ISScrollingListBox.onMouseDown(self, x, y)
end

function TWARecipeScrollList:setFilter(cat)
    self.filterCategory = cat
    self:refresh()
end

-- Tier filter (request 2026-09-26: "filter by tier too"), independent of and
-- combined (AND) with the category filter above.
function TWARecipeScrollList:setTierFilter(tier)
    self.filterTier = tier
    self:refresh()
end

function TWARecipeScrollList:setSearch(text)
    self.searchText = text or ""
    self:refresh()
end

function TWARecipeScrollList:matches(recipe)
    -- R69: tab 2 lists weapons, tab 3 materials (Material + Gem)
    if self.scope ~= TWACraftUI.scopeOf(recipe.category) then
        return false
    end
    local fc = self.filterCategory
    if fc:sub(1, 5) == "BagK_" then
        if recipe.bagKind ~= fc:sub(6) then return false end
    elseif fc ~= "All" and fc ~= "Available" and fc ~= "Favorites" and recipe.category ~= fc then
        return false
    end
    if self.filterCategory == "Favorites" and not TWAFavorites.isFav(recipe.id) then
        return false
    end
    if self.filterCategory == "Available" and not ownsBase(recipe, getPlayer()) then
        return false
    end
    if self.filterTier ~= "All" then
        local stats = recipeStats(recipe)
        if not stats or stats.tier ~= self.filterTier then
            return false
        end
    end
    -- Request 2026-09-27 (multiplayer collaborative crafting): "การ search
    -- ใน ui เพิ่มให้สามารถค้นหาด้วย ชื่อชิ้นส่วนตั้งต้น กรรมวิธีที่ต้องทำ" --
    -- search now also matches the recipe's base/base2 item name(s) and every
    -- required procedure's own translated name, not just the result's name.
    -- This is also the exact mechanism the new procedure-details magnifying-
    -- glass button reuses (TWACraftWindow:onSearchByProcedure) -- searching
    -- for a procedure's own name naturally filters down to every recipe that
    -- lists it, with no separate filter code path needed.
    if self.searchText ~= "" then
        local q = string.lower(self.searchText)
        local function nameMatches(fullType)
            if not fullType then return false end
            local it = getItemScript(fullType)
            local n = it and it:getDisplayName() or fullType
            return string.find(string.lower(n), q, 1, true) ~= nil
        end
        local matched = string.find(string.lower(recipeName(recipe)), q, 1, true) ~= nil or nameMatches(recipe.base)
            or nameMatches(recipe.base2) or (type(recipe.baseAlt) == "string" and nameMatches(recipe.baseAlt))
        if not matched then
            for _, procId in ipairs(recipe.procedures) do
                local proc = TWAProcedures.List[procId]
                if proc and string.find(string.lower(getText(proc.nameKey)), q, 1, true) then
                    matched = true
                    break
                end
            end
        end
        if not matched then return false end
    end
    return true
end

function TWARecipeScrollList:refresh()
    self:clear()
    -- Sorted alphabetically by display name (request 2026-09-26) -- resolved
    -- at runtime since the display name only exists via getDisplayName(),
    -- not something the generator can pre-sort by.
    local matched = {}
    for _, recipe in ipairs(TWARecipeData.List) do
        if self:matches(recipe) then
            local name = recipeName(recipe)
            local st = recipeStats(recipe)
            matched[#matched + 1] = { name = name, recipe = recipe, tier = (st and st.tier) or 99,
                can = ownsBase(recipe, getPlayer()) and true or false, fav = TWAFavorites.isFav(recipe.id) }
        end
    end
    -- Round 9 ("สูตรอยากให้เรียงจาก tier ต่ำไปสูง ก่อนแล้วค่อยเรียงตามตัวอักษร"):
    -- lowest tier first, then by name within a tier.
    -- R67 ("ฟิลเตอร์สูตรที่คราฟได้มาอันแรก แล้วค่อยตามความแรร์ และตัวอักษร"):
    -- the recipes whose base items are at hand come first.
    -- R68: favourites before everything else.
    table.sort(matched, function(a, b)
        if a.fav ~= b.fav then return a.fav end
        if a.can ~= b.can then return a.can end
        if a.tier ~= b.tier then return a.tier < b.tier end
        return a.name < b.name
    end)
    for _, m in ipairs(matched) do
        self:addItem(m.name, m.recipe)
    end
end

TWARecipeScrollList.STAR_ON = getTexture("media/textures/TWA_UI_StarOn.png")
TWARecipeScrollList.STAR_OFF = getTexture("media/textures/TWA_UI_StarOff.png")

-- R68: the list is the whole recipe page now, so a row has room for more:
-- picture | name, rarity - category, base item status | the procedures it
-- needs (small icons) | favourite star.
function TWARecipeScrollList:doDrawItem(y, entry, alt)
    local recipe = entry.item
    local h = entry.height or self.itemheight
    local w = self:getWidth()
    local owned = ownsBase(recipe, getPlayer())
    local selected = self.ui.selectedRecipe == recipe
    local hovered = self.mouseoverselected == entry.index
    local pad = S(6)
    drawNeatCard(self, 2, y + 2, w - 4, h - 4, owned, selected, hovered)
    -- Rarity-tier color strip on the left edge of the card (request
    -- 2026-09-26: "color the recipe list by tier").
    local stats = recipeStats(recipe)
    local tierInfo = stats and stats.tier and TIER_INFO[stats.tier]
    if tierInfo then
        self:drawRect(2, y + 2, 4, h - 4, 1, tierInfo.r, tierInfo.g, tierInfo.b)
    end
    local tex = recipeIcon(recipe)
    local iconSize = h - 2 * pad
    local tint = owned and 1 or 0.4
    if tex then
        self:drawRect(pad + 4, y + pad, iconSize, iconSize, 0.5, 0, 0, 0)
        self:drawTextureScaled(tex, pad + 4, y + pad, iconSize, iconSize, 1, tint, tint, tint)
    end
    -- No green tick on the recipe row (round 7).
    local textX = pad + 4 + iconSize + S(10)
    local lh = TWAFont.lineH()
    local ty = y + math.max(2, math.floor((h - 3 * lh) / 2))
    -- R70: every line stops before the star; the procedure icons go right
    -- of the WIDEST line, and only as many as fit
    local sx, size = self:starRect()
    local textMax = sx - S(10) - textX
    local tm = getTextManager()
    local small = TWAFont.small()
    local name = TWACraftUI.fitText(entry.text, textMax, self.font)
    local widest = tm:MeasureStringX(self.font, name)
    drawTextShadowed(self, name, textX, ty, 0.95, 0.95, 0.95, 1, self.font)
    if tierInfo then
        local label = tierInfo.name
        if stats and stats.categories then label = label .. "  -  " .. stats.categories end
        label = TWACraftUI.fitText(label, textMax, small)
        widest = math.max(widest, tm:MeasureStringX(small, label))
        drawTextShadowed(self, label, textX, ty + lh, tierInfo.r, tierInfo.g, tierInfo.b, 1, small)
    end
    local statusKey = owned and "IGUI_TWA_BaseItemOwned"
        or (recipe.base and "IGUI_TWA_BaseItemMissing" or "IGUI_TWA_NoBaseItemNeeded")
    local sr, sg, sb = owned and 0.45 or 0.9, owned and 0.95 or 0.45, 0.45
    local status = TWACraftUI.fitText(getText(statusKey), textMax, small)
    widest = math.max(widest, tm:MeasureStringX(small, status))
    drawTextShadowed(self, status, textX, ty + 2 * lh, sr, sg, sb, 1, small)

    -- the procedures, right-aligned before the star (as many as fit)
    local ps, gap = S(26), S(4)
    local nameRight = textX + math.max(widest, S(160)) + S(16)
    local room = sx - S(10) - nameRight
    local fit = math.floor((room + gap) / (ps + gap))
    local procs = recipe.procedures or {}
    if fit > 0 and #procs > 0 then
        local n = math.min(fit, #procs)
        local px = sx - S(10) - n * (ps + gap) + gap
        local py = y + math.floor((h - ps) / 2)
        for i = 1, n do
            local proc = TWAProcedures.List[procs[i]]
            local ptex = proc and TWAProcScrollList.getProcTexture(nil, proc)
            self:drawRect(px, py, ps, ps, 0.6, 0.02, 0.02, 0.03)
            if ptex then self:drawTextureScaled(ptex, px + 2, py + 2, ps - 4, ps - 4, 0.9, 1, 1, 1) end
            if i == n and n < #procs then
                drawTextShadowed(self, "+" .. tostring(#procs - n + 1), px + 2, py + 2, 1, 1, 1, 1, TWAFont.small())
            end
            px = px + ps + gap
        end
    end
    -- the favourite star
    local fav = TWAFavorites.isFav(recipe.id)
    local star = fav and self.STAR_ON or self.STAR_OFF
    local starY = y + math.floor((h - size) / 2)
    if star then
        self:drawTextureScaled(star, sx, starY, size, size, fav and 1 or 0.6, 1, 1, 1)
    end
    return y + h
end

-- Procedure library (right panel) -- an icon-frame GRID, not a text-row list
-- (request 2026-09-26). Each ISScrollingListBox "item" is one grid ROW (an
-- array of up to perRow procedure ids); doDrawItem draws every cell in that
-- row itself. Hover shows only the procedure's name (a 1-line tooltip);
-- clicking a cell hands off to the window, which shows full requirement
-- details in the fixed panel below the grid AND performs the procedure if
-- it's eligible and belongs to the selected recipe (see
-- TWACraftWindow:onProcedureCellClicked).

TWAProcScrollList = ISScrollingListBox:derive("TWAProcScrollList")

function TWAProcScrollList:new(x, y, w, h, ui)
    local o = ISScrollingListBox:new(x, y, w, h)
    setmetatable(o, self)
    self.__index = self
    o.ui = ui
    o.font = TWAFont.small()
    o.drawBorder = true
    o.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 0.95 }
    o.borderColor = { r = 0.4, g = 0.4, b = 0.4, a = 0.6 }
    o.cellSize = 52
    o.cellGap = 6
    o.cellPad = 6
    o.perRow = math.max(1, math.floor((w - 2 * o.cellPad + o.cellGap) / (o.cellSize + o.cellGap)))
    o.itemheight = o.cellSize + o.cellGap
    o.hoverCol = -1
    return o
end

-- Grouped by category (request 2026-09-26: "จัดหมวดหมู่กรรมวิธีในหน้า ui
-- ทางขวาด้วย" -- organize the procedures in the right-side UI panel into
-- categories too). Each `TWAProcedures.Categories` entry becomes one header
-- row (its own translated name) followed by that category's procedures
-- packed into grid rows, same cell layout as before. Header rows and grid
-- rows are told apart by shape (`entry.item.header` vs `entry.item.row`) --
-- see doDrawItem/onMouseDown below. `self.itemheight` is toggled around each
-- addItem() call so ISScrollingListBox's own real addItem() (which reads
-- `self.itemheight` to both stamp the new entry's height AND grow the
-- scrollbar) picks up the right height for whichever kind of row it's
-- adding -- confirmed real from ISScrollingListBox.lua's own source.
function TWAProcScrollList:populate()
    self:clear()
    local gridItemHeight = self.cellSize + self.cellGap
    self.headerHeight = 22
    for _, cat in ipairs(TWAProcedures.Categories) do
        local ids = {}
        for _, id in ipairs(cat.ids) do
            if TWAProcedures.List[id] then ids[#ids + 1] = id end
        end
        if #ids > 0 then
            self.itemheight = self.headerHeight
            self:addItem("", { header = cat.nameKey })
            self.itemheight = gridItemHeight
            local row = nil
            for _, id in ipairs(ids) do
                if not row or #row >= self.perRow then
                    row = {}
                    self:addItem("", { row = row })
                end
                row[#row + 1] = id
            end
        end
    end
    self.itemheight = gridItemHeight
end

function TWAProcScrollList:cellAt(mx)
    return math.floor((mx - self.cellPad) / (self.cellSize + self.cellGap)) + 1
end

function TWAProcScrollList:onMouseMove(dx, dy)
    if self:isMouseOverScrollBar() then
        self.mouseoverselected = -1
        self.hoverCol = -1
        return
    end
    self.mouseoverselected = self:rowAt(self:getMouseX(), self:getMouseY())
    self.hoverCol = self:cellAt(self:getMouseX())
end

function TWAProcScrollList:onMouseMoveOutside(x, y)
    self.mouseoverselected = -1
    self.hoverCol = -1
end

function TWAProcScrollList:onMouseDown(x, y)
    if #self.items == 0 then return end
    local row = self:rowAt(x, y)
    if row < 1 or row > #self.items then return end
    local entry = self.items[row]
    if not entry.item.row then return end -- header row, not clickable
    local ids = entry.item.row
    local col = self:cellAt(x)
    local id = ids[col]
    if not id then return end
    local proc = TWAProcedures.List[id]
    if not proc then return end
    getSoundManager():playUISound("UISelectListItem")
    self.ui:onProcedureCellClicked(id, proc)
end

-- Tag-based tools have no single real item to name (any hammer-tagged item
-- works) -- this is every ItemTag member this mod's procedures actually use
-- (see HARMONIE_TWA_Procedures.lua's own real-API verification note), so a
-- small fixed label table covers every case without guessing further.
local TOOL_TAG_LABELS = {
    HAMMER = "IGUI_TWA_Tool_Hammer",
    SAW = "IGUI_TWA_Tool_Saw",
    WRENCH = "IGUI_TWA_Tool_Wrench",
    WELDING_MASK = "IGUI_TWA_Tool_WeldingMask",
    SCREWDRIVER = "IGUI_TWA_Tool_Screwdriver",
    CLUB_HAMMER = "IGUI_TWA_Tool_ClubHammer",
    SLEDGEHAMMER = "IGUI_TWA_Tool_Sledgehammer",
    STONE_MAUL = "IGUI_TWA_Tool_StoneMaul",
    PIPE_WRENCH = "IGUI_TWA_Tool_PipeWrench",
    SHARP_KNIFE = "IGUI_TWA_Tool_SharpKnife",
    PICK_AXE = "IGUI_TWA_Tool_PickAxe",
}

-- `spec` is either a single tool spec `{kind=.., value=..}` or a LIST of
-- alternative specs (request 2026-09-26: "some procedures can use several
-- different tools") -- names every alternative, joined with " / ".
--
-- Request 2026-09-28 ("...ให้สามารถใช้ได้ทุกอันในสูตร แต่ไม่ต้องเขียนแสดงทุก
-- อัน มี tooltip ขึ้นบอกก็พอว่าใช้อะไรแทนได้"): with item families
-- (TWAProcedures.Family) a slot can accept many items, so the line shows only
-- the first name plus "(+N)", and hovering the line lists every accepted item
-- (see drawProcedureDetails). Duplicate display names (e.g. NormalBrake1/2/3
-- all being "Brakes") collapse to one.
local function addUnique(names, seen, n)
    if n and not seen[n] then seen[n] = true; names[#names + 1] = n end
end

local function compactNames(names)
    if #names == 0 then return "?" end
    if #names == 1 then return names[1] end
    return names[1] .. " (+" .. (#names - 1) .. ")"
end

local function toolNames(spec)
    local names, seen = {}, {}
    for _, s in ipairs(TWAProcedures.ToolAlts(spec)) do
        if s.kind == "type" then
            for _, t in ipairs(TWAProcedures.Family(s.value)) do
                local it = getItemScript(t)
                addUnique(names, seen, it and it:getDisplayName() or t)
            end
        elseif s.kind == "tag" then
            -- A tag this game version doesn't have can never match: don't list it.
            if ItemTag and ItemTag[s.value] then
                local key = TOOL_TAG_LABELS[s.value]
                addUnique(names, seen, key and getText(key) or s.value)
            end
        end
    end
    return names
end

local function toolSpecName(spec)
    return compactNames(toolNames(spec))
end

-- *** REAL BUG FIXED (2026-09-26, console warning
-- "Translator.reportMissingArgumentsFromPastAbuse ... Missing arguments for
-- IGUI_TWA_OrOtherVariants"): the translation string had a bare Java-style
-- "%d" in it, but PZ's own getText() placeholder syntax is "%1"/"%2" (its
-- own positional-arg convention, confirmed from real vanilla translation
-- strings, e.g. "Suspicion points: %1") -- AND getText() was being called
-- with no extra args at all, then `string.format` applied to the RESULT
-- afterward, so getText() itself already tried (and failed) to format the
-- lone unconsumed "%d" internally before this code ever ran string.format.
-- Fixed properly, not by patching the placeholder: request 2026-09-26 also
-- asked for the "other materials work too" case to be clearer than a bare
-- count, so every alternative is just named directly instead, with no
-- format-string indirection needed at all. ***
-- `itemTypes` is a list of alternative real fullTypes for one consume slot
-- -- names every alternative, joined with " / ", exactly like toolSpecName.
local function consumeNames(itemTypes)
    local names, seen = {}, {}
    for _, t in ipairs(TWAProcedures.ExpandTypes(itemTypes)) do
        local it = getItemScript(t)
        addUnique(names, seen, it and it:getDisplayName() or t)
    end
    return names
end

local function consumeSpecName(itemTypes)
    return compactNames(consumeNames(itemTypes))
end

-- Request 2026-09-27: skill requirements were showing the raw internal Perk
-- identifier (e.g. "Blacksmith") untranslated, always in English regardless
-- of the player's language. Every one of this mod's skill names IS a real
-- vanilla Perk, and vanilla already ships its own real translated name for
-- every one of them under "IGUI_perks_<PerkName>" (confirmed real, e.g.
-- IGUI_perks_Blacksmith/Carving/Maintenance/Mechanics -- same key the
-- user's own in-game skill panel uses), so this just reuses that directly
-- instead of inventing new duplicate keys.
local function skillDisplayName(skillName)
    return getText("IGUI_perks_" .. skillName)
end

-- Request 2026-09-27: "หลอมโลหะ...แต่ละประเภทก็มีจำนวนที่ใช้ต่างกัน" -- a
-- consume slot needing ONE of several real materials, each with its OWN
-- quantity (see the `options` shape in HARMONIE_TWA_Procedures.lua). An
-- option entry can itself list several alternative item types under one
-- shared qty (request 2026-09-28: ~50 real jewelry fullTypes for MeltMetal's
-- "gold or silver jewelry" option) -- shown via a short translated nameKey
-- instead of joining every one of those item names into an unreadable list.
local function optionsSpecName(options)
    local names = {}
    for _, opt in ipairs(options) do
        local name
        if opt.nameKey then
            name = getText(opt.nameKey)
        elseif opt.itemTypes then
            name = consumeSpecName(opt.itemTypes)
        else
            local it = getItemScript(opt.itemType)
            name = it and it:getDisplayName() or opt.itemType
        end
        names[#names + 1] = name .. " x" .. opt.qty
    end
    return table.concat(names, " / ")
end

-- request 2026-09-27: "เตาตีเหล็กดั้งเดิมหรือดีกว่า / ธรรมดาหรือดีกว่า /
-- ขั้นสูง" -- real vanilla forge-tier wording, see
-- HARMONIE_TWA_Procedures.lua's nearbyForgeTier() for the real Tags this
-- maps to (PrimitiveForge/Forge/AdvancedForge).
local FORGE_TIER_KEYS = {
    [1] = "IGUI_TWA_ReqForgePrimitive",
    [2] = "IGUI_TWA_ReqForgeNormal",
    [3] = "IGUI_TWA_ReqForgeAdvanced",
}

-- " x2 (1/2)", or for a by-uses slot (thread, TWA 1.7.6) " 4 uses (3/4)"
function TWAProcScrollList.qtyText(r)
    if r.uses then
        return " " .. getText("IGUI_TWA_UsesN", tostring(r.qty)) .. " (" .. tostring(r.have) .. "/" .. tostring(r.qty) .. ")"
    end
    return " x" .. tostring(r.qty) .. " (" .. tostring(r.have) .. "/" .. tostring(r.qty) .. ")"
end

function TWAProcScrollList:describeMissing(missing)
    local lines = {}
    for _, m in ipairs(missing) do
        if m.kind == "light" then
            lines[#lines + 1] = getText("IGUI_TWA_MissingLight")
        elseif m.kind == "tool" then
            lines[#lines + 1] = getText("IGUI_TWA_MissingTool") .. ": " .. toolSpecName(m.spec)
        elseif m.kind == "consume" then
            local name = consumeSpecName(m.itemTypes)
            lines[#lines + 1] = getText("IGUI_TWA_MissingItem") .. " " .. name .. TWAProcScrollList.qtyText(m)
        elseif m.kind == "consume_options" then
            lines[#lines + 1] = getText("IGUI_TWA_MissingItem") .. " " .. optionsSpecName(m.options)
        elseif m.kind == "skill" then
            lines[#lines + 1] = getText("IGUI_TWA_MissingSkill") .. " " .. skillDisplayName(m.skill) .. " " .. m.level
        elseif m.kind == "forge" then
            lines[#lines + 1] = getText(FORGE_TIER_KEYS[m.tier])
        end
    end
    return lines
end

-- Same text as describeMissing's per-kind formatting, but for ANY single
-- requirement regardless of met/unmet (no "Missing"/"Requires" framing,
-- since the caller colors met vs unmet lines itself -- see
-- TWACraftWindow:drawProcedureDetails).
-- Every item a requirement line accepts, for its hover tooltip.
function TWAProcScrollList:altsOf(req)
    if req.kind == "tool" then
        return toolNames(req.spec)
    elseif req.kind == "consume" then
        return consumeNames(req.itemTypes)
    elseif req.kind == "consume_options" then
        local out = {}
        for _, opt in ipairs(req.options) do
            local names = consumeNames(TWAProcedures.AltTypes(opt))
            for _, n in ipairs(names) do out[#out + 1] = n .. " x" .. opt.qty end
        end
        return out
    end
    return {}
end

function TWAProcScrollList:describeOne(req)
    if req.kind == "light" then
        return getText("IGUI_TWA_ReqLight")
    elseif req.kind == "tool" then
        return getText("IGUI_TWA_ReqTool") .. ": " .. toolSpecName(req.spec)
    elseif req.kind == "consume" then
        local name = consumeSpecName(req.itemTypes)
        return name .. TWAProcScrollList.qtyText(req)
    elseif req.kind == "consume_options" then
        return optionsSpecName(req.options)
    elseif req.kind == "skill" then
        return getText("IGUI_TWA_ReqSkill") .. ": " .. skillDisplayName(req.skill) .. " " .. req.level
    elseif req.kind == "forge" then
        return getText(FORGE_TIER_KEYS[req.tier])
    end
    return "?"
end

-- The procedure's own icon, or (request 2026-09-28) the real script icon of
-- one of its `iconItems`, or its first material's icon.
function TWAProcScrollList:getProcTexture(proc)
    for _, name in ipairs(TWAProcedures.IconNames(proc)) do
        local tex = getItemTexture(name)
        if tex then return tex end
    end
    local first = proc.consumes and proc.consumes[1]
    local t = first and (first.itemType or (first.itemTypes and first.itemTypes[1]))
    local it = t and getItemScript(t)
    return it and getItemTexture(it:getIcon())
end

function TWAProcScrollList:doDrawItem(y, entry, alt)
    if entry.item.header then
        local h = entry.height or self.headerHeight
        self:drawRect(0, y, self:getWidth(), h, 0.9, 0.16, 0.13, 0.1)
        self:drawRectBorder(0, y, self:getWidth(), h, 0.5, 0.5, 0.4, 0.3)
        drawTextShadowed(self, getText(entry.item.header), self.cellPad, y + 3, 0.9, 0.75, 0.4, 1, TWAFont.small())
        return y + h
    end
    local ids = entry.item.row
    local h = entry.height or self.itemheight
    local hoveredRow = self.mouseoverselected == entry.index
    local cs, gap, pad = self.cellSize, self.cellGap, self.cellPad
    local px = pad
    for col, id in ipairs(ids) do
        local proc = TWAProcedures.List[id]
        if proc then
            -- 1.0.8: each cell's check is kept (it was every cell, every frame);
            -- 1.4.0: until the refresh generation changes, not 750 ms
            local mc = self.metCache or {}
            self.metCache = mc
            local e = mc[id]
            local g = twaGen()
            if not e or e.gen ~= g then
                e = { gen = g, met = TWAProcedures.CheckEligibility(proc, getPlayer()) and true or false }
                mc[id] = e
            end
            local met = e.met
            -- "Done" (the checkmark) only means this exact procedure was
            -- actually performed as part of the CURRENTLY selected recipe --
            -- not merely that its requirements are currently met (bug report
            -- 2026-09-26: the checkmark used to show for every eligible
            -- procedure, done or not, which is misleading since an eligible-
            -- but-undone procedure can still be re-attempted while an
            -- already-done one for this recipe cannot).
            local done = self.ui and self.ui.selectedRecipe and self.ui:currentDone()[id] or false
            local selected = self.ui and self.ui.selectedProcId == id
            local hovered = hoveredRow and self.hoverCol == col
            drawNeatCard(self, px, y, cs, cs, met, selected, hovered)
            local tex = self:getProcTexture(proc)
            local tint = met and 1 or 0.4
            if tex then
                self:drawTextureScaled(tex, px + 6, y + 6, cs - 12, cs - 12, 1, tint, tint, tint)
            end
            if done then drawCheckBadge(self, px, y, cs) end
            -- Hover shows ONLY the procedure's name (request 2026-09-26) --
            -- the full requirement breakdown moved to the fixed details box
            -- below this grid, populated on click instead of on hover.
            if hovered and self.ui then
                -- Bug report 2026-09-27: "tooltip...ไม่อยู่ตรงเมาส์ชี้ เวลา
                -- เลื่อน scroll bar แล้วบัค" -- `y` here is this row's
                -- CONTENT-space position inside the scroll list (see
                -- ISScrollingListBox.lua's own prerender loop: `local y = 0`
                -- incremented per row, never itself scroll-adjusted --
                -- individual item draws made from inside this widget get an
                -- automatic +yScroll shift applied by the engine, which is
                -- exactly why the background fill has to draw at
                -- `-self:getYScroll()` to CANCEL that and stay pinned). This
                -- tooltip is drawn by a DIFFERENT widget (self.ui, the
                -- window, which has no scroll of its own), so that automatic
                -- shift never applies to it -- it has to be added by hand,
                -- or the tooltip drifts away from the actually-hovered cell
                -- by exactly the current scroll offset.
                local why = TWAProcedures.whyText and TWAProcedures.whyText(proc.id or id)
                self.ui.hoverTooltip = {
                    lines = why and { getText(proc.nameKey), why } or { getText(proc.nameKey) },
                    x = self:getAbsoluteX() - self.ui:getAbsoluteX() + px,
                    y = self:getAbsoluteY() - self.ui:getAbsoluteY() + y + self:getYScroll(),
                }
            end
        end
        px = px + cs + gap
    end
    return y + h
end

-- Main window -----------------------------------------------------------------

-- R69: an ISPanel with its own header and tab bar (HARMONIE_TWA_Workbench.lua)
-- instead of a vanilla collapsable window.
TWACraftWindow = ISPanel:derive("TWACraftWindow")

function TWACraftWindow:new(x, y, player)
    local o = ISPanel:new(x, y, WINDOW_W, WINDOW_H)
    setmetatable(o, self)
    self.__index = self
    o.player = player or getPlayer()
    o.selectedRecipe = nil
    -- Request 2026-09-28 (one craft at a time): the craft that was STARTED
    -- -- base item and supplementary item already taken -- mirrored here
    -- as { recipeId, done = {procId=true}, quality = {procId=word} }. The
    -- authoritative copy is TWACraftState's active-craft record (server in
    -- MP); this mirror is what the window draws. nil = nothing started, the
    -- selected recipe is only being looked at.
    o.active = nil
    o.lockMsgUntil = 0
    -- Request 2026-09-27 (multiplayer collaborative crafting): set only by
    -- resumeFromItem(), when this window was opened by right-clicking a
    -- base item that was previously bookmarked via the Incomplete button
    -- (its progress written straight into ITS OWN ModData, not this window's
    -- session state -- see onIncomplete). While set (and nothing started
    -- yet) the window shows that item's saved progress; Start takes THAT
    -- item and carries its progress into the active craft.
    o.resumeItem = nil
    o.selectedProcId = nil
    o.activeProcId = nil
    o.activeAction = nil
    -- Request 2026-09-28: Cancel/Incomplete/Finish (the center panel's 3
    -- buttons) are now all real queued timed actions too, not instant
    -- clicks -- see startCenterAction below. Only one of the 3 can run at
    -- once, mirroring activeProcId/activeAction's own "one at a time" rule
    -- for procedures.
    o.activeCenterKind = nil
    o.activeCenterAction = nil
    o.resizable = false
    o.moveWithMouse = true
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.activeTab = "gWeapons" -- 1.3.0: opens on the weapons tab's chooser
    o.title = getText("IGUI_TWA_CraftWindowTitle")
    return o
end

function TWACraftWindow:createChildren()
    ISPanel.createChildren(self)

    -- R68 ("แยกหน้าต่างคราฟอาวุธ ... เริ่มที่หน้าต่างรวมสูตรก่อน แล้วเมื่อ
    -- กดสูตร ก็ค่อยไปในส่วนการสร้าง และกรรมวิธี และเอาส่วนรวมกรรมวิธี
    -- ทั้งหมดไปไว้ในหมวดหมู่ฝึกกรรมวิธี"): the window has three pages
    -- (setPage): "browse" = filters + search on the left, the recipe list
    -- filling the rest; "craft" = the recipe card on the left (centerX)
    -- and the procedure details on the right (rightX); "practice" = every
    -- procedure (the library grid) on the left and the same details box,
    -- with the Practice button, on the right.
    local leftX = 10
    local centerX = leftX + 8
    local rightX = leftX + CENTER_W + COL_GAP
    local titleH = TWAWorkbench.topHeight(S)
    -- R70: every page's parts sit in cards with a title strip on top
    local contentTop = titleH + 8 + TWAWorkbench.cardTitleH(S)
    local panelBottom = contentTop + PANEL_H

    -- Filter tabs (wrap over rows as needed), directly under the title bar.
    -- Each row gets a small caption above it (drawn in render(), using the Y
    -- stored here) so it's clear at a glance which row filters by category
    -- and which by rarity (request 2026-09-26: "arrange the filter section
    -- to look nicer").
    -- Bug report 2026-09-27: "คำว่าหมวดหมู่ และระดับความหายาก อยู่ต่ำไปนิดนึง
    -- มันเลยไปบัง filter" -- UIFont.Small's real rendered height leaves only
    -- ~2px of clearance at 14, so the caption's own text bottom edge
    -- overlapped the button row starting right under it. Bumped to 18.
    local captionH = S(18)
    local tabH, tabStep = S(24), S(26)
    -- R69: two sets of category tabs -- weapon recipes (tab 2) and
    -- material recipes, Material + Gem (tab 3); setPage shows the set of
    -- the open tab.
    self.filterButtons = {}
    self.filterButtonsByScope = { weapons = {}, materials = {}, bags = {} }
    self.categoryRowY = contentTop
    local rowEnd = contentTop + captionH
    for _, scope in ipairs({ "weapons", "materials", "bags" }) do
        local fx, fy = leftX, contentTop + captionH
        for _, tab in ipairs(CATEGORY_TABS) do
            if TWACraftUI.tabInScope(tab.key, scope) then
                local label = tab.label or getText(tab.labelKey)
                local w = getTextManager():MeasureStringX(TWAFont.small(), label) + 20
                if fx + w > leftX + LEFT_W then
                    fx = leftX
                    fy = fy + tabStep
                end
                local btn = TWATabButton:new(fx, fy, w, tabH, label, self, TWACraftWindow.onFilterClick)
                btn.internal = tab.key
                -- Note 2026-09-27: "Available" gets a tooltip explaining it.
                if tab.key == "Available" then
                    btn:setTooltip(getText("IGUI_TWA_Tooltip_FilterAvailable"))
                end
                btn:initialise()
                self:addChild(btn)
                self.filterButtons[#self.filterButtons + 1] = btn
                table.insert(self.filterButtonsByScope[scope], btn)
                fx = fx + w + 5
            end
        end
        rowEnd = math.max(rowEnd, fy)
    end
    local fy = rowEnd + tabStep

    -- Tier filter row (request 2026-09-26: "filter by tier too"), a second
    -- independent row of tabs under the category ones -- both apply
    -- together (AND), matching how "Available" already combines with a
    -- category pick. Extra gap + its own caption separates it visually from
    -- the category row above instead of the two blocks running together.
    fy = fy + 8
    self.tierRowY = fy
    fy = fy + captionH
    self.tierFilterButtons = {}
    local tfx = leftX
    for _, tab in ipairs(TIER_TABS) do
        local label = tab.label or getText(tab.labelKey)
        local w = getTextManager():MeasureStringX(TWAFont.small(), label) + 20
        if tfx + w > leftX + LEFT_W then
            tfx = leftX
            fy = fy + tabStep
        end
        local btn = TWATierTabButton:new(tfx, fy, w, tabH, label, self, TWACraftWindow.onTierFilterClick)
        btn.internal = tab.key
        if type(tab.key) == "number" and TIER_INFO[tab.key] then
            local c = TIER_INFO[tab.key]
            btn.neatTint = { r = c.r, g = c.g, b = c.b }
        end
        btn:initialise()
        self:addChild(btn)
        self.tierFilterButtons[#self.tierFilterButtons + 1] = btn
        tfx = tfx + w + 5
    end
    local searchY = fy + tabStep + S(4)

    -- Search box + an explicit Search button beside it (request 2026-09-28:
    -- "มีปุ่มกดค้นหาในช่องค้นหาทางซ้าย") -- the box already searches live as
    -- you type (onTextChange below, unchanged), so this button is a
    -- redundant-but-explicit way to trigger the exact same search -- plain
    -- text, no icon, matching the "no icon" preference from the other
    -- search button just above.
    -- Request 2026-09-28: "มีกากบาทในช่องค้นหา เพื่อล้างคำที่อยู่ในช่องค้นหา"
    -- -- a small X between the box and the Search button empties the box.
    -- R71: the clear and search buttons are symbols (square)
    local searchBtnW, clearW = tabH, tabH
    self.searchBox = ISTextEntryBox:new("", leftX, searchY, LEFT_W - searchBtnW - clearW - 8, tabH)
    self.searchBox:initialise()
    self.searchBox:setPlaceholderText(getText("IGUI_TWA_SearchPlaceholder"))
    local window = self
    self.searchBox.onTextChange = function(box) window.recipeList:setSearch(box:getText()) end
    self:addChild(self.searchBox)

    self.searchClearButton = TWANeatButton:new(leftX + LEFT_W - searchBtnW - clearW - 4, searchY, clearW, tabH, "X", self, TWACraftWindow.onSearchClearClicked)
    self.searchClearButton.icon = getTexture("media/textures/TWA_UI/icon_close.png")
    if self.searchClearButton.icon then self.searchClearButton:setTitle("") end
    self.searchClearButton:setTooltip(getText("IGUI_TWA_Tooltip_ClearSearch"))
    self.searchClearButton:initialise()
    self:addChild(self.searchClearButton)

    self.searchButton = TWANeatButton:new(leftX + LEFT_W - searchBtnW, searchY, searchBtnW, tabH, getText("IGUI_TWA_FindRecipes"), self, TWACraftWindow.onSearchButtonClicked)
    self.searchButton.icon = getTexture("media/textures/TWA_UI/icon_search.png")
    if self.searchButton.icon then self.searchButton:setTitle("") end
    self.searchButton:setTooltip(getText("IGUI_TWA_FindRecipes"))
    self.searchButton:initialise()
    self:addChild(self.searchButton)

    -- Recipe list (fills the rest of the left column down to the same bottom
    -- edge the center/right panels use).
    -- R68: the recipe list fills the browse page right of the filters.
    local listX = leftX + LEFT_W + COL_GAP
    self.recipeList = TWARecipeScrollList:new(listX, contentTop, WINDOW_W - listX - 10, PANEL_H, self)
    self.recipeList:initialise()
    self:addChild(self.recipeList)
    self.recipeList:refresh()

    -- Procedure library: icon grid on top, fixed (non-scrolling) requirement
    -- details box for the clicked procedure underneath it (request
    -- 2026-09-26 -- replaces the old floating full-requirements tooltip).
    -- Bug report 2026-09-27: "มันไม่ขึ้นว่าต้องการสกิลอะไรเหมือนกรรมวิธี
    -- อื่นๆ" -- real cause found: at the old detailsH=150, only ~4 req lines
    -- fit before the requirement loop's own `if ty > textBottom then break`
    -- cutoff. DescribeAll always orders light, tool, tool2, consume, skill,
    -- forge -- so any procedure needing BOTH tool AND tool2 AND a consumed
    -- material (WeldMetal/WeldWork/WeldWorkComplex: WELDING_MASK + BlowTorch
    -- + ScrapMetal) already used all 4 slots on light+tool+tool2+consume,
    -- silently pushing skill (5th) past the cutoff -- not a welding-specific
    -- bug, just the first procedures to actually hit this space shortage.
    -- Bumped 150 -> 190 so 7 lines fit, covering even the heaviest real case
    -- (light+tool+tool2+consume+skill+forge = 6) with a line of headroom for
    -- word-wrap. Costs the scrollable procedure grid above ~1 visible row
    -- (gridH shrinks by the same 40px) -- a minor, purely cosmetic tradeoff
    -- since that grid already scrolls.
    -- Round 6 (request 2026-09-28: "ui ทางขวาให้แบ่งครึ่งขนาด ส่วนบน ส่วน
    -- ล่าง"): grid and details box now split the column in half.
    -- R68: every procedure lives on the practice page (left); the details
    -- box takes the whole right column on the craft and practice pages.
    local detailsH = PANEL_H
    self.procLibrary = TWAProcScrollList:new(leftX, contentTop, CENTER_W, PANEL_H, self)
    self.procLibrary:initialise()
    self:addChild(self.procLibrary)
    self.procLibrary:populate()
    self.procDetailsY = contentTop
    self.procDetailsH = detailsH

    -- Cancel / Incomplete / Finish buttons (center panel bottom). Incomplete
    -- (request 2026-09-27, multiplayer collaborative crafting) is the new
    -- middle button -- bookmarks whatever progress has been made so far
    -- straight onto the recipe's own base item's ModData, so someone else
    -- (or the same player later) can pick up that exact item and keep
    -- going. 3-way split of the same row Cancel/Finish already used.
    -- R68 ("ปุ่มเสร็จสิ้นให้ใหญ่ที่สุด ให้ปุ่มไม่สมบูรณ์และยกเลิกขนาดลดลง"):
    -- Cancel and Incomplete a quarter of the row each, Finish half.
    local btnH, rowW, btnGap = S(30), CENTER_W - 20, 8
    local smallW = math.floor((rowW - 2 * btnGap) / 4)
    local btnW = smallW
    local finishW = rowW - 2 * smallW - 2 * btnGap
    self.cancelButton = TWANeatButton:new(centerX, panelBottom - btnH, btnW, btnH, getText("IGUI_TWA_Cancel"), self, TWACraftWindow.onCancelButtonClicked)
    self.cancelButton:setTooltip(getText("IGUI_TWA_Tooltip_CancelStarted"))
    self.cancelButton:initialise()
    self:addChild(self.cancelButton)

    self.incompleteButton = TWANeatButton:new(centerX + smallW + btnGap, panelBottom - btnH, smallW, btnH, getText("IGUI_TWA_Incomplete"), self, TWACraftWindow.onIncompleteButtonClicked)
    self.incompleteButton.neatTint = { r = 0.55, g = 0.6, b = 0.95 }
    self.incompleteButton:setTooltip(getText("IGUI_TWA_Tooltip_IncompleteStarted"))
    self.incompleteButton:initialise()
    self:addChild(self.incompleteButton)

    self.finishButton = TWANeatButton:new(centerX + 2 * (smallW + btnGap), panelBottom - btnH, finishW, btnH, getText("IGUI_TWA_Finish"), self, TWACraftWindow.onFinishButtonClicked)
    self.finishButton.pulse = true
    self.finishButton.neatTint = { r = 1, g = 0.55, b = 0.15 }
    self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_Finish"))
    self.finishButton:initialise()
    self:addChild(self.finishButton)

    -- Request 2026-09-28 (one craft at a time): before a craft is started
    -- the row holds only this Start button -- it takes the base item and
    -- the supplementary item right away (TWA_StartCraftAction) and locks
    -- the window to this recipe; the 3 buttons above replace it after.
    self.startButton = TWANeatButton:new(centerX, panelBottom - btnH, CENTER_W - 20, btnH, getText("IGUI_TWA_StartCraft"), self, TWACraftWindow.onStartButtonClicked)
    self.startButton.pulse = true
    self.startButton.neatTint = { r = 1, g = 0.55, b = 0.15 }
    self.startButton:setTooltip(getText("IGUI_TWA_Tooltip_StartCraft"))
    self.startButton:initialise()
    self:addChild(self.startButton)

    -- Request 2026-09-28: while ANY of the 3 buttons above is running as a
    -- real timed action, they're all hidden and replaced by a progress bar
    -- + this one Abort button in the exact same row -- mirrors
    -- procConfirmButton/procCancelButton's own toggle pattern in the right
    -- panel, just for the center panel's 3 actions instead of 1.
    local abortBtnW = S(70)
    self.centerAbortButton = TWANeatButton:new(centerX + (CENTER_W - 20) - abortBtnW, panelBottom - btnH, abortBtnW, btnH, getText("IGUI_TWA_AbortAction"), self, TWACraftWindow.onAbortCenterAction)
    self.centerAbortButton.neatTint = { r = 0.9, g = 0.3, b = 0.25 }
    self.centerAbortButton:setTooltip(getText("IGUI_TWA_Tooltip_AbortAction"))
    self.centerAbortButton:initialise()
    self.centerAbortButton:setVisible(false)
    self:addChild(self.centerAbortButton)
    self.centerProgressBarX = centerX
    self.centerProgressBarY = panelBottom - btnH
    self.centerProgressBarW = (CENTER_W - 20) - abortBtnW - 10
    self.centerProgressBarH = btnH

    -- Confirm / Cancel buttons for the selected procedure (request
    -- 2026-09-26: "performing a procedure needs a confirm button first, and
    -- a cancel button while it's in progress" -- clicking a grid icon only
    -- SELECTS it now, see onProcedureCellClicked; these two buttons, drawn
    -- in the same spot and toggled mutually exclusive every frame in
    -- drawProcedureDetails, are the only way to actually start/stop one).
    local procBtnH = S(28)
    local procBtnY = self.procDetailsY + detailsH - procBtnH - 8
    -- Round 13 ("เพิ่มปุ่มฝึกในรายละเอียดกรรมวิธีแต่ละอัน"): a Practice button
    -- at the left of the row -- plays the procedure's minigame for nothing
    -- (no materials, no XP, no craft), any time.
    -- Round 20 ("ย้ายปุ่มฝึกอยู่ข้างหน้าปุ่มค้นหา"): Practice sits on the top
    -- row, just left of the Find button; the main button takes the whole
    -- bottom row.
    local practiceW = 0
    -- R68: on the practice page Practice is the big button at the bottom
    self.procPracticeButton = TWANeatButton:new(rightX + 10, procBtnY, RIGHT_W - 20, procBtnH, getText("IGUI_TWA_Practice"), self, TWACraftWindow.onPracticeProcedure)
    self.procPracticeButton.pulse = true
    self.procPracticeButton.neatTint = { r = 0.55, g = 0.8, b = 0.55 }
    self.procPracticeButton:setTooltip(getText("IGUI_TWA_Tooltip_Practice"))
    self.procPracticeButton:initialise()
    self:addChild(self.procPracticeButton)
    self.procConfirmButton = TWANeatButton:new(rightX + 10, procBtnY, RIGHT_W - 20, procBtnH, getText("IGUI_TWA_ConfirmProcedure"), self, TWACraftWindow.onConfirmProcedure)
    self.procConfirmButton.pulse = true
    self.procConfirmButton.neatTint = { r = 1, g = 0.55, b = 0.15 }
    self.procConfirmButton:setTooltip(getText("IGUI_TWA_Tooltip_ConfirmProcedure"))
    self.procConfirmButton:initialise()
    self:addChild(self.procConfirmButton)

    self.procCancelButton = TWANeatButton:new(rightX + 10, procBtnY, RIGHT_W - 20, procBtnH, getText("IGUI_TWA_CancelProcedure"), self, TWACraftWindow.onCancelProcedure)
    self.procCancelButton.neatTint = { r = 0.9, g = 0.3, b = 0.25 }
    self.procCancelButton:setTooltip(getText("IGUI_TWA_Tooltip_CancelProcedure"))
    self.procCancelButton:initialise()
    self:addChild(self.procCancelButton)
    self.procBtnY = procBtnY

    -- "Find recipes" button (request 2026-09-27; request 2026-09-28: "รูปปุ่ม
    -- ค้นหา...ไม่สวย ไม่ต้องมีรูปก็ได้" -- dropped the magnifying-glass icon
    -- entirely in favor of a plain text button, the same TWANeatButton style
    -- every other button in this UI already uses) -- top-right corner of the
    -- procedure details box, beside its name line. Only meaningful once a
    -- procedure is actually selected there -- visibility toggled in
    -- drawProcedureDetails() the same way procConfirmButton/procCancelButton
    -- already are.
    self.procSearchButton = TWANeatButton:new(rightX + RIGHT_W - S(70), self.procDetailsY + 6, S(60), S(22), getText("IGUI_TWA_FindRecipes"), self, TWACraftWindow.onSearchByProcedure)
    self.procSearchButton:setTooltip(getText("IGUI_TWA_Tooltip_FindRecipesForProcedure"))
    self.procSearchButton:initialise()
    self:addChild(self.procSearchButton)

    -- Round 14 ("ให้มีปุ่มปิดเสียงใน ui คราฟ กดซ้ำจะกลายเป็นเปิดเสียง ปุ่มให้
    -- เป็นรูปโทรโข่ง ซ่อนไว้ซักมุมใน ui"): a small megaphone in the bottom-
    -- right corner; the same switch as Options > Mods > mute.
    -- R69: the megaphone (mute) is now a volume slider in the header
    -- (TWAWorkbench).

    -- Request 2026-10-02: admin-only buttons under the center column --
    -- spawn what the selected recipe still lacks / raise the skills it asks
    -- for (TWAAdminGrant; the server checks the access level again).
    -- R68: back to the recipe list (craft and practice pages), then the
    -- admin buttons beside it.
    local backW = S(150)
    self.backButton = TWANeatButton:new(leftX, panelBottom + 10, backW, S(26), getText("IGUI_TWA_BackToRecipes"), self, TWACraftWindow.onBackClicked)
    self.backButton:initialise()
    self.backButton:setVisible(false)
    self:addChild(self.backButton)
    local adminX = leftX + backW + 10
    local adminW = math.floor((CENTER_W - backW - 30) / 2)
    self.adminItemsButton = TWANeatButton:new(adminX, panelBottom + 10, adminW, S(26), getText("IGUI_TWA_AdminItems"), self, TWACraftWindow.onAdminItems)
    self.adminItemsButton.neatTint = { r = 0.85, g = 0.3, b = 0.85 }
    self.adminItemsButton:setTooltip(getText("IGUI_TWA_Tooltip_AdminItems"))
    self.adminItemsButton:initialise()
    self.adminItemsButton:setVisible(false)
    self:addChild(self.adminItemsButton)
    self.adminSkillsButton = TWANeatButton:new(adminX + adminW + 10, panelBottom + 10, adminW, S(26), getText("IGUI_TWA_AdminSkills"), self, TWACraftWindow.onAdminSkills)
    self.adminSkillsButton.neatTint = { r = 0.85, g = 0.3, b = 0.85 }
    self.adminSkillsButton:setTooltip(getText("IGUI_TWA_Tooltip_AdminSkills"))
    self.adminSkillsButton:initialise()
    self.adminSkillsButton:setVisible(false)
    self:addChild(self.adminSkillsButton)

    -- R67 ("เพิ่มปุ่มทำต่อในหน้าการคราฟอาวุธ กรณีเจออาวุธที่ไม่สมบูรณ์ในตัว
    -- บนพื้น หรือในกล่อง"): under the recipe list, shown while an unfinished
    -- weapon is carried, on the floor or in a container nearby (TWASources).
    -- Several found: the click opens a list to choose from.
    -- R68: under the search box on the browse page: Continue (or back to
    -- the craft already started), then the practice page.
    local sideY = searchY + tabH + S(12)
    self.continueButton = TWANeatButton:new(leftX, sideY, LEFT_W, S(28), "", self, TWACraftWindow.onContinueClicked)
    self.continueButton.neatTint = { r = 0.55, g = 0.6, b = 0.95 }
    self.continueButton:initialise()
    self.continueButton:setVisible(false)
    self:addChild(self.continueButton)
    self.practicePageButton = TWANeatButton:new(leftX, sideY + S(36), LEFT_W, S(28), getText("IGUI_TWA_PracticePage"), self, TWACraftWindow.onPracticePageClicked)
    self.practicePageButton.neatTint = { r = 0.55, g = 0.8, b = 0.55 }
    self.practicePageButton:setTooltip(getText("IGUI_TWA_Tooltip_PracticePage"))
    self.practicePageButton:initialise()
    self:addChild(self.practicePageButton)

    self.centerX = centerX
    self.contentTop = contentTop
    self.rightX = rightX
    self.panelBottom = panelBottom
    self.btnH = btnH

    -- which widgets belong to which page (setPage shows / hides them)
    self.pageWidgets = {
        browse = { self.searchBox, self.searchClearButton, self.searchButton, self.recipeList,
            self.continueButton, self.practicePageButton },
        craft = { self.backButton, self.startButton, self.cancelButton, self.incompleteButton, self.finishButton,
            self.centerAbortButton, self.procConfirmButton, self.adminItemsButton, self.adminSkillsButton },
        practice = { self.backButton, self.procLibrary, self.procPracticeButton, self.procSearchButton },
    }
    for _, b in ipairs(self.filterButtons) do table.insert(self.pageWidgets.browse, b) end
    for _, b in ipairs(self.tierFilterButtons) do table.insert(self.pageWidgets.browse, b) end
    self.procCancelButton:setVisible(false)
    -- R69: the craft tab with no recipe, the modify and guide tabs
    self:createWorkbenchChildren(contentTop, panelBottom)
    self:setTab(self.activeTab or "weapons")
end

-- R68: the three pages ------------------------------------------------------
TWACraftWindow.PAGE_TITLE = { browse = "IGUI_TWA_PageRecipes", craft = "IGUI_TWA_PageCraft", practice = "IGUI_TWA_PagePractice" }

function TWACraftWindow:setPage(page)
    self.page = page
    if not self.pageWidgets then return end
    local shown = {}
    for _, w in ipairs(self.pageWidgets[page] or {}) do shown[w] = true end
    for _, list in pairs(self.pageWidgets) do
        for _, w in ipairs(list) do
            if not shown[w] then w:setVisible(false) end
        end
    end
    -- buttons the page logic switches every frame start hidden; the rest show
    local perFrame = { [self.craftGoWeapons] = true, [self.craftGoMaterials] = true, [self.startButton] = true, [self.cancelButton] = true, [self.incompleteButton] = true,
        [self.finishButton] = true, [self.centerAbortButton] = true, [self.procConfirmButton] = true,
        [self.adminItemsButton] = true, [self.adminSkillsButton] = true, [self.continueButton] = true,
        [self.procPracticeButton] = true, [self.procSearchButton] = true }
    for w in pairs(shown) do w:setVisible(not perFrame[w]) end
    -- R69: only the open tab's set of category tabs
    if page == "browse" and self.filterButtonsByScope then
        for scope, list in pairs(self.filterButtonsByScope) do
            for _, b in ipairs(list) do b:setVisible(scope == self.recipeList.scope) end
        end
    end
    self.title = getText("IGUI_TWA_CraftWindowTitle")
    if page == "browse" then
        self.recipeList:refresh()
    elseif page == "craft" then
        -- show the first procedure still to do of this recipe
        local recipe = self.selectedRecipe
        local inRecipe = false
        for _, pid in ipairs(recipe and recipe.procedures or {}) do
            if pid == self.selectedProcId then inRecipe = true end
        end
        if recipe and not inRecipe then
            self.selectedProcId = recipe.procedures[1]
            local done = self:currentDone()
            for _, pid in ipairs(recipe.procedures) do
                if not done[pid] then self.selectedProcId = pid break end
            end
        end
    end
end

-- a recipe picked on the browse page: its craft page (or, with another
-- craft already started, a notice -- one craft at a time)
function TWACraftWindow:openRecipe(recipe)
    if not recipe then return end
    if self.active and recipe.id ~= self.active.recipeId then
        self:flashLocked()
        return
    end
    if not self.active then self:selectRecipe(recipe) end
    self:setTab("craft")
end

-- R69: back to the recipe tab this recipe belongs to
function TWACraftWindow:onBackClicked()
    if self.page == "practice" then
        self:setPage("browse")
        return
    end
    local r = self.selectedRecipe
    local scope = r and TWACraftUI.scopeOf(r.category) or "weapons"
    -- 1.3.0: a bag recipe goes back to its own list (add-ons / bag tiers)
    if scope == "bags" then scope = r.bagTier and "bagtiers" or "bagitems" end
    self:setTab(scope)
end

function TWACraftWindow:onPracticePageClicked()
    self:setPage("practice")
end

function TWACraftWindow:onFilterClick(button)
    TWALog("CraftUI", "category filter: %s", tostring(button.internal))
    self.recipeList:setFilter(button.internal)
end

function TWACraftWindow:onTierFilterClick(button)
    TWALog("CraftUI", "tier filter: %s", tostring(button.internal))
    self.recipeList:setTierFilter(button.internal)
end

-- Progress tables for what the window shows (request 2026-09-28, one craft
-- at a time): the started craft's mirror; before Start, a bookmarked item's
-- saved progress (read-only preview) or nothing at all.
local EMPTY = {}

function TWACraftWindow:isActiveRecipe()
    return self.active ~= nil and self.selectedRecipe ~= nil and self.selectedRecipe.id == self.active.recipeId
end

function TWACraftWindow:currentDone()
    if not self.selectedRecipe then return {} end
    if self:isActiveRecipe() then return self.active.done end
    if self.resumeItem then
        local md = self.resumeItem:getModData()
        if md.TWA_RecipeId == self.selectedRecipe.id then return md.TWA_DoneProcedures or EMPTY end
    end
    return EMPTY
end

function TWACraftWindow:currentQuality()
    if not self.selectedRecipe then return {} end
    if self:isActiveRecipe() then return self.active.quality end
    if self.resumeItem then
        local md = self.resumeItem:getModData()
        if md.TWA_RecipeId == self.selectedRecipe.id then return md.TWA_ProcQuality or EMPTY end
    end
    return EMPTY
end

-- Every procedure's current word for the selected recipe (done-without-a-
-- word from an older bookmark reads as Good -- TWACraftState.wordFor).
function TWACraftWindow:currentMap()
    if not self.selectedRecipe then return {} end
    return TWACraftState.collectMap(self.selectedRecipe, self:currentDone(), self:currentQuality())
end

-- Window mirror of an active craft, built from a {procId = word} map.
local function mirrorFrom(recipeId, map)
    local m = { recipeId = recipeId, done = {}, quality = {} }
    for procId, word in pairs(map or {}) do
        m.quality[procId] = word
        if word ~= "Miss" then m.done[procId] = true end
    end
    return m
end

-- The exact items Start would take right now (request 2026-09-28, exact-
-- item fix): the bookmarked item itself while resuming, otherwise copies
-- WITHOUT a bookmark on them. `ok` is false when a required slot has no
-- usable copy.
function TWACraftWindow:pickItems()
    local recipe = self.selectedRecipe
    if not recipe then return false end
    local S = TWACraftState
    local base, base2
    if self.resumeItem then
        -- The unfinished item (round 6: the result item itself) or an older
        -- bookmarked base item -- for a recipe with or without a base.
        base = S.findItem(self.player, self.resumeItem)
        if not base then return false end
    elseif recipe.base then
        -- 1.3.0: a bag tier recipe -- the very bag the player picked
        if recipe.bagTier then base = self:pickedBag(recipe) end
        -- Round 19: the base the player chose (any base type the recipe
        -- takes), else the first that fits.
        local chosen = self:baseChoiceType(recipe)
        if chosen and not base then base = S.pickBase(self.player, recipe, chosen) end
        if not base then
            for _, t in ipairs(S.baseTypes(recipe)) do
                base = S.pickBase(self.player, recipe, t)
                if base then break end
            end
        end
        if not base then return false end
    end
    -- R69: an unfinished item that already carries its supplementary item
    -- (taken at the first Start) needs no second one.
    if recipe.base2 and not S.carriedBase2(base, recipe) then
        base2 = S.pickFreshItem(self.player, recipe.base2)
        if not base2 then return false end
        -- 1.2.1: the whole ore cost (OreCost)
        if not S.base2Ok(self.player, recipe) then return false end
    end
    return true, base, base2
end

-- Round 19 ("ทำให้สามารถเลือกอัญมณีที่ใช้เป็นวัตถุดิบตั้งต้นได้ ทำในสูตรอื่นๆ
-- ได้ก็ดีนะ แสดงให้เลือกเฉพาะที่ใช้ในสูตรได้ก็พอ"): every base type of the
-- recipe the player has a usable copy of, and the one chosen (clicking the
-- base card lists them -- onMouseDown / openBaseChooser).
function TWACraftWindow:baseChoices(recipe)
    local out = {}
    for _, t in ipairs(TWACraftState.baseTypes(recipe)) do
        local n = TWACraftState.countBase(self.player, recipe, t)
        if n > 0 then out[#out + 1] = { type = t, count = n } end
    end
    return out
end

function TWACraftWindow:baseChoiceType(recipe)
    self.baseChoice = self.baseChoice or {}
    local want = self.baseChoice[recipe.id]
    local choices = self:baseChoices(recipe)
    for _, c in ipairs(choices) do if c.type == want then return want end end
    return choices[1] and choices[1].type or nil
end

-- 1.3.0 (owner: "picking the bag to upgrade is not clear; nobody knows it
-- must be empty"): a bag tier recipe lists EVERY wearable vanilla bag at hand,
-- the ones that cannot be used dim with the reason (has items inside / wrong
-- tier / worn or on the hotbar / unfinished); the picked one is kept by id.
function TWACraftWindow:bagCandidates(recipe)
    local g = twaGen()
    local c = self.bagCandCache
    if c and c.id == recipe.id and c.gen == g then return c.list end
    local out = {}
    local B = TWABagUp
    if not B then return out end
    self.bagCandCache = { id = recipe.id, gen = g, list = out }
    TWASources.get(self.player):forEachItem(function(it)
        if B.isBag(it) then
            local ok = TWACraftState.baseOk(recipe, it)
            local why = nil
            if not ok then
                why = B.tierBaseWhy(recipe, it)
                if not why and it:getModData().TWA_Incomplete then why = "IGUI_TWA_BagUp_Unfinished" end
                if not why and TWACraftState.isBookmarked(it) then why = "IGUI_TWA_BagUp_Unfinished" end
            end
            out[#out + 1] = { item = it, ok = ok, why = why }
        end
    end)
    table.sort(out, function(a, b)
        if a.ok ~= b.ok then return a.ok end
        return a.item:getID() < b.item:getID()
    end)
    return out
end
function TWACraftWindow:pickedBag(recipe)
    self.bagPick = self.bagPick or {}
    local id = self.bagPick[recipe.id]
    local it = id and TWASources.get(self.player):findById(id)
    if it and TWACraftState.baseOk(recipe, it) then return it end
    for _, c in ipairs(self:bagCandidates(recipe)) do
        if c.ok then return c.item end
    end
    return nil
end
function TWACraftWindow:openBagChooser(recipe)
    -- 1.5.5 (owner 2026-11-27: "the bag could not be picked because I had not
    -- pressed Refresh -- people will think it is a bug"): opening the chooser
    -- is the player asking to look, so it looks again (a click, not a timer)
    if TWASources and TWASources.forget then TWASources.forget(self.player) end
    self.bagCandCache = nil
    TWACraftUI.lookAgain("bag chooser opened")
    local list = self:bagCandidates(recipe)
    local picked = self:pickedBag(recipe)
    local rows = { { text = getText("IGUI_TWA_BagTier_PickRule", tostring(recipe.bagTier - 1)), info = true } }
    for _, c in ipairs(list) do
        local it = c.item
        local tier = TWABagUp.tierOf(it)
        rows[#rows + 1] = {
            text = it:getDisplayName() .. "  (T" .. tostring(tier) .. ")",
            sub = c.ok and getText("IGUI_TWA_BagTier_CanUse") or getText(c.why or "IGUI_TWA_BagUp_Refused"),
            icon = it:getTex(),
            marked = it == picked,
            disabled = not c.ok,
            value = it:getID(),
        }
    end
    if #list == 0 then rows[#rows + 1] = { text = getText("IGUI_TWA_BagUp_NoBags"), info = true } end
    local window = self
    TWAPicker.open(getText("IGUI_TWA_BagTier_PickTitle", tostring(recipe.bagTier)), rows, function(id)
        window.bagPick = window.bagPick or {}
        window.bagPick[recipe.id] = id
        TWALog("CraftUI", "bag picked for %s: id %s", tostring(recipe.id), tostring(id))
    end, self)
end

-- R67c: a draggable, scrolling window (TWAPicker) instead of a pop-up menu.
function TWACraftWindow:openBaseChooser(recipe)
    if recipe.bagTier then return self:openBagChooser(recipe) end
    local choices = self:baseChoices(recipe)
    if #choices == 0 then return end
    local current = self:baseChoiceType(recipe)
    local rows = {}
    for _, c in ipairs(choices) do
        local it = getItemScript(c.type)
        rows[#rows + 1] = {
            text = it and it:getDisplayName() or c.type,
            sub = getText("IGUI_TWA_HaveCount", tostring(c.count)),
            icon = it and getItemTexture(it:getIcon()) or nil,
            marked = c.type == current,
            value = c.type,
        }
    end
    local window = self
    TWAPicker.open(getText("IGUI_TWA_ChooseBaseTitle"), rows, function(t)
        window.baseChoice = window.baseChoice or {}
        window.baseChoice[recipe.id] = t
    end, self)
end

-- Request 2026-09-28: "ไม่สามารถเปลี่ยนไปทำสูตรอื่นได้จนกว่าจะกดยกเลิก" --
-- any attempt to switch while a craft is started just flashes a notice.
function TWACraftWindow:flashLocked(key)
    self.lockMsgKey = key or "IGUI_TWA_LockedToRecipe"
    self.lockMsgUntil = getTimestampMs() + 2500
end

-- Request 2026-09-27: reconnects this window to a physical BASE item that
-- was previously bookmarked via the Incomplete button -- called from
-- TWACraftUI.open() when the context menu that opened it was a right-click
-- on that exact item. Shows its saved progress; Start then takes that item.
function TWACraftWindow:resumeFromItem(item)
    if self.activeProcId or self.activeCenterAction then return end
    if self.active then self:flashLocked() return end
    local recipeId = item:getModData().TWA_RecipeId
    local recipe = recipeId and getRecipeById(recipeId)
    if not recipe then return end
    self.selectedRecipe = recipe
    self.resumeItem = item
    self.selectedProcId = nil
    self.searchBox:setText("")
    self.recipeList:setSearch("")
    self:setTab("craft")
end

-- R67: every unfinished (bookmarked) item at hand -- carried, on the floor
-- or in a container nearby -- rescanned at most once a second.
function TWACraftWindow:findIncomplete()
    local list = {}
    TWASources.get(self.player):forEachItem(function(it)
        -- 1.0.8: getModData() makes a table for every item that has none
        local id = it and (not it.hasModData or it:hasModData()) and it:getModData().TWA_RecipeId
        if id and getRecipeById(id) then list[#list + 1] = it end
    end)
    return list
end

function TWACraftWindow:updateContinueButton()
    local btn = self.continueButton
    if not btn then return end
    local now = getTimestampMs and getTimestampMs() or 0
    -- 1.0.8: scanned only on the pages that show it (the recipe lists, the
    -- craft tab with no recipe), every 2 s -- not on every page every second
    local wanted = self.page == "browse" or (self.page == "craft" and not self.selectedRecipe)
    if wanted and (not self.incompleteList or self.incompleteGen ~= twaGen()) then
        self.incompleteScanAt = now
        self.incompleteGen = twaGen()
        self.incompleteList = self:findIncomplete()
    end
    self.incompleteList = self.incompleteList or {}
    if self.page ~= "browse" then btn:setVisible(false) return end
    -- R68: a craft already started -> this button goes back to it
    if self.active then
        local r = getRecipeById(self.active.recipeId)
        btn:setVisible(true)
        btn.title = getText("IGUI_TWA_BackToCraft", r and recipeName(r) or "?")
        btn.pulse = true
        btn:setTooltip(getText("IGUI_TWA_Tooltip_BackToCraft"))
        return
    end
    local list = self.incompleteList
    local show = #list > 0 and not self.activeProcId and not self.activeCenterAction
    btn:setVisible(show)
    if not show then return end
    btn.title = getText("IGUI_TWA_ContinueCraft", tostring(#list))
    -- the tick says "press me" only until one of them is picked up
    btn.pulse = self.resumeItem == nil
    local lines = { getText("IGUI_TWA_Tooltip_ContinueCraft") }
    for i, it in ipairs(list) do
        if i > 10 then lines[#lines + 1] = "... (+" .. (#list - 10) .. ")" break end
        lines[#lines + 1] = (it == self.resumeItem and "> " or "- ") .. it:getDisplayName()
    end
    btn:setTooltip(table.concat(lines, " <LINE> "))
end

-- R67b ("การกดปุ่มทำต่อ ... หากมีหลายอัน ก็ให้ขึ้นหน้าต่างให้เลือกได้ว่าจะ
-- ทำต่ออะไร"): one unfinished weapon -> straight to it; several -> a list
-- to pick from (picture, name, procedures done / needed, where it lies).
function TWACraftWindow:incompleteWhere(it)
    if it.getWorldItem and it:getWorldItem() then return "IGUI_TWA_Where_Floor" end
    local c = it.getContainer and it:getContainer()
    if c and c.isInCharacterInventory and c:isInCharacterInventory(self.player) then return "IGUI_TWA_Where_Carried" end
    return "IGUI_TWA_Where_Container"
end

function TWACraftWindow:incompleteProgress(it)
    local md = it:getModData()
    local recipe = getRecipeById(md.TWA_RecipeId)
    local need, done = recipe and #recipe.procedures or 0, 0
    for _, pid in ipairs(recipe and recipe.procedures or {}) do
        if type(md.TWA_DoneProcedures) == "table" and md.TWA_DoneProcedures[pid] then done = done + 1 end
    end
    return done, need
end

-- R67c: the list is a draggable, scrolling window (TWAPicker).
function TWACraftWindow:onContinueClicked()
    if self.active then
        self.selectedRecipe = getRecipeById(self.active.recipeId) or self.selectedRecipe
        self:setTab("craft")
        return
    end
    local list = self:findIncomplete()
    self.incompleteList, self.incompleteScanAt = list, getTimestampMs and getTimestampMs() or 0
    if #list == 0 then return end
    if #list == 1 then self:resumeFromItem(list[1]) return end
    local rows = {}
    for _, it in ipairs(list) do
        local done, need = self:incompleteProgress(it)
        rows[#rows + 1] = {
            text = it:getDisplayName(),
            sub = getText("IGUI_TWA_ContinuePickSub", tostring(done), tostring(need), getText(self:incompleteWhere(it))),
            icon = it.getTex and it:getTex() or nil,
            marked = it == self.resumeItem,
            value = it,
        }
    end
    local window = self
    TWAPicker.open(getText("IGUI_TWA_ContinuePickTitle"), rows, function(it) window:resumeFromItem(it) end, self)
end

-- Looking at other recipes is free until one is started; after that the
-- window stays on it until Cancel/Incomplete/Finish (request 2026-09-28).
function TWACraftWindow:selectRecipe(recipe)
    if self.activeProcId or self.activeCenterAction then return end
    if self.active then
        if recipe and recipe.id ~= self.active.recipeId then self:flashLocked() end
        return
    end
    self.selectedRecipe = recipe
    self.resumeItem = nil
end

function TWACraftWindow:allProceduresDone()
    if not self:isActiveRecipe() then return false end
    return (TWACraftState.canFinish(self.selectedRecipe, self:currentMap(), self.player))
end

-- Incomplete hands out the unfinished result item (round 6), so every
-- started recipe can be left incomplete, with or without a base item.
function TWACraftWindow:canGoIncomplete()
    return self:isActiveRecipe() and not self.activeProcId and not self.activeCenterAction
end

function TWACraftWindow:canStart()
    if self.active or not self.selectedRecipe or self.activeProcId or self.activeCenterAction then return false end
    return (self:pickItems())
end

-- Request 2026-09-28: Start/Cancel/Incomplete/Finish are all real queued
-- timed actions (progress bar + real cancelability), not instant clicks.
-- Only one runs at a time, and none while a procedure is running.
function TWACraftWindow:canStartCenterAction()
    return self.selectedRecipe ~= nil and not self.activeProcId and not self.activeCenterAction
end

function TWACraftWindow:startCenterAction(kind)
    if not self:canStartCenterAction() then TWALog("CraftUI", "%s button: another action is running -- ignored", tostring(kind)); return end
    local window = self
    local onEnd = function()
        if window.activeCenterKind == kind then
            window.activeCenterKind = nil
            window.activeCenterAction = nil
        end
    end
    -- Request 2026-09-28 (multiplayer fix): the actions are rebuilt on the
    -- server from their constructor arguments, so those are only ids,
    -- strings and real item objects -- the window's own tables and
    -- callbacks are attached afterwards and stay client-side.
    local S = TWACraftState
    local recipe = self.selectedRecipe
    local action
    if kind == "start" then
        local ok, baseItem, base2Item = self:pickItems()
        if not ok or self.active then
            TWALog("CraftUI", "start %s refused: %s", tostring(recipe and recipe.id), self.active and "a craft is already active" or "base item(s) not found")
            return
        end
        -- A bookmarked base item brings its saved words along (the server
        -- reads the same bookmark off its own copy in complete()).
        local map = S.bookmarkMap(baseItem, recipe.id)
        -- Ids, not items (round 13): an item in a crate or on the floor nearby
        -- has to be found again by the server.
        action = TWA_StartCraftAction:new(self.player, recipe.id, baseItem and baseItem:getID(), base2Item and base2Item:getID())
        action.onComplete = function()
            window.active = mirrorFrom(recipe.id, map)
            window.resumeItem = nil
        end
    elseif kind == "cancel" then
        if not self:isActiveRecipe() then TWALog("CraftUI", "cancel refused: this recipe is not the active craft"); return end
        action = TWA_CancelCraftAction:new(self.player, recipe.id)
        action.onComplete = function() window:endActive() end
    elseif kind == "incomplete" then
        if not self:canGoIncomplete() then TWALog("CraftUI", "incomplete refused: nothing to keep yet"); return end
        action = TWA_IncompleteCraftAction:new(self.player, recipe.id)
        action.onComplete = function() window:endActive() end
    elseif kind == "finish" then
        if not self:allProceduresDone() then TWALog("CraftUI", "finish refused: not every step is done"); return end
        -- Round 12: a token to find the new item by, and the grade-reveal
        -- window (hammer on the anvil until the grade shows) once it's done.
        local token = tostring(getTimestampMs()) .. "_" .. tostring(ZombRand(1000000))
        action = TWA_FinishCraftAction:new(self.player, recipe.id, S.serializeMap(self:currentMap()), token)
        action.onComplete = function()
            window:endActive()
            -- Round 19: gem refining -- watch for the result (a break opens
            -- the short shatter window).
            -- 1.2.0: bag recipes have no grade to reveal
            if recipe.bagTier or recipe.bagUp then return end
            if recipe.keepType and TWAGemBreak then TWAGemBreak.watch(window.player, token) return end
            if TWAConfig.on("GradeReveal") then
                -- Round 16: the Gemstone recipe has its own show (the roll).
                if recipe.roll and TWAGemReveal then TWAGemReveal.open(window.player, recipe, token)
                elseif TWAGradeReveal then TWAGradeReveal.open(window.player, recipe, token) end
            end
        end
    else
        return
    end
    action.onEnd = onEnd
    TWALog("CraftUI", "%s queued for %s", tostring(kind), tostring(recipe and recipe.id))
    self.activeCenterKind = kind
    self.activeCenterAction = action
    ISTimedActionQueue.add(action)
    TWACraftUI.lookAgainAfter(self.player, "craft " .. tostring(kind))
end

-- Only ever called from inside an action's own perform() -- never on a
-- force-stopped/interrupted one, so an aborted action leaves everything
-- exactly as it was.
function TWACraftWindow:endActive()
    self.active = nil
    self.selectedRecipe = nil
    self.resumeItem = nil
end

function TWACraftWindow:onAbortCenterAction()
    if self.activeCenterAction then
        self.activeCenterAction:forceStop()
    end
end

function TWACraftWindow:onStartButtonClicked() self:startCenterAction("start") end
function TWACraftWindow:onCancelButtonClicked() self:startCenterAction("cancel") end
function TWACraftWindow:onIncompleteButtonClicked() self:startCenterAction("incomplete") end
function TWACraftWindow:onFinishButtonClicked() self:startCenterAction("finish") end

function TWACraftWindow:onSearchClearClicked()
    self:applySearch("")
end

-- Shared by the search box's own typing handler and anything else that wants
-- to programmatically set the search (context-menu auto-search on open, and
-- the procedure-details magnifying-glass button below).
function TWACraftWindow:applySearch(text)
    self.searchBox:setText(text or "")
    local list = self.recipeList
    list:setSearch(text or "")
    -- R69: weapons and materials are separate tabs; when nothing matches in
    -- this one but something does in the other (right-click a stone, "find
    -- recipes" for a smelting procedure), show the other
    local scope = list.scope
    if text and text ~= "" and #list.items == 0 then
        -- (as that tab would show it: its category filter starts at All)
        local cat = list.filterCategory
        local found = false
        for _, other in ipairs({ "weapons", "materials", "bags" }) do
            if other ~= scope and not found then
                list.scope, list.filterCategory = other, "All"
                for _, recipe in ipairs(TWARecipeData.List) do
                    if list:matches(recipe) then found = other break end
                end
            end
        end
        list.scope, list.filterCategory = scope, cat
        if found then scope = found end
    end
    if self.page ~= "browse" or scope ~= list.scope then
        self:setTab(scope)
    end
end

-- Request 2026-09-27: "เพิ่มปุ่มแว่นขยายในรายละเอียดกรรมวิธี...ไป search
-- สูตรอาวุธที่ต้องทำกรรมวิธีนั้นๆ" -- reuses the exact same search mechanism
-- as typing in the box, just pre-filled with the selected procedure's own
-- translated name (which the extended TWARecipeScrollList:matches now also
-- checks against every recipe's procedure list) -- no separate filter code
-- path needed. Also resets both filter-tab rows to "All" first, so an
-- active category/tier/Available filter never silently hides a real match.
function TWACraftWindow:onSearchByProcedure()
    if not self.selectedProcId then return end
    local proc = TWAProcedures.List[self.selectedProcId]
    if not proc then return end
    self.recipeList:setFilter("All")
    self.recipeList:setTierFilter("All")
    self:applySearch(getText(proc.nameKey))
end

-- Explicit Search button beside the left search box (request 2026-09-28) --
-- the box already searches live as you type via its own onTextChange, so
-- this just re-applies whatever text is currently in it; harmless to press
-- any time, including with an empty/unchanged box.
function TWACraftWindow:onSearchButtonClicked()
    self.recipeList:setSearch(self.searchBox:getText())
end

-- Performing a procedure is now a real queued timed action (request
-- 2026-09-26: "give it a button + real time + sound + XP like vanilla
-- crafting"), not an instant click -- see TWA_PerformProcedureAction.lua.
-- Only one procedure can be in progress at once per window; `onEnd` clears
-- `activeProcId`/`activeAction` whether the action finished OR was
-- cancelled/interrupted (walking away, etc.), so a cancelled attempt never
-- permanently blocks starting another one.
function TWACraftWindow:tryPerformProcedure(procId, proc)
    -- 2026-11-22: a forge step asks for the forge of THIS recipe's rarity
    proc = TWAProcedures.ForRecipe(proc, self.selectedRecipe)
    -- Only on the started craft (request 2026-09-28, one craft at a time).
    if not self:isActiveRecipe() then TWALog("CraftUI", "step %s refused: no active craft for this recipe", tostring(procId)); return end
    if self.activeProcId or self.activeCenterAction then TWALog("CraftUI", "step %s refused: something is already running", tostring(procId)); return end
    local needed = false
    for _, pid in ipairs(self.selectedRecipe.procedures) do
        if pid == procId then needed = true break end
    end
    -- Captured directly (not looked up again inside the callback) so
    -- completion always credits THIS craft's tables.
    -- A procedure already done can be done AGAIN (request 2026-09-28:
    -- "สามารถกดทำซ้ำรายกรรมวิธีในส่วนกรรมวิธีที่ทำเสร็จไปแล้ว") -- the new
    -- result replaces the old one, a Miss included.
    local doneTable = self:currentDone()
    local qualityTable = self:currentQuality()
    if not needed then TWALog("CraftUI", "step %s refused: not part of %s", tostring(procId), tostring(self.selectedRecipe.id)); return end
    if not TWAProcedures.CheckEligibility(proc, self.player) then TWALog("CraftUI", "step %s refused: tools/materials/skills/light missing", tostring(procId)); return end

    -- Request 2026-09-28 (procedure minigame): the procedure is played as a
    -- minigame FIRST (HARMONIE_TWA_Minigame.lua), and its result word then
    -- rides into the timed action as a plain constructor argument -- so the
    -- server copy of the action (multiplayer) never has to wait on a
    -- minigame it can't see. The 6 Material recipes have no quality at all
    -- (same request), so they skip the minigame.
    local window = self
    local function queue(word)
        -- Anything could have changed while the minigame was up (a material
        -- dropped, the light gone): re-check, or the action would never
        -- start and the one-at-a-time lock would never clear.
        if not TWAProcedures.CheckEligibility(proc, window.player) then
            TWALog("CraftUI", "step %s dropped after the minigame: requirements no longer met", tostring(procId))
            window.activeProcId = nil
            return
        end
        local action = TWA_PerformProcedureAction:new(window.player, procId, word, window.selectedRecipe and window.selectedRecipe.id)
        local completed = false
        action.onComplete = function(w)
            qualityTable[procId] = w
            doneTable[procId] = (w ~= "Miss") or nil
            -- 1.0.6: what the guided view says after a step (UI only)
            completed = true
            window.lastProcResult = { procId = procId, word = w, recipeId = window.selectedRecipe and window.selectedRecipe.id, at = getTimestampMs() }
        end
        action.onEnd = function()
            if not completed then
                window.lastProcStopped = { procId = procId, recipeId = window.selectedRecipe and window.selectedRecipe.id, at = getTimestampMs() }
            end
            if window.activeProcId == procId then
                window.activeProcId = nil
                window.activeAction = nil
            end
        end
        window.activeAction = action
        ISTimedActionQueue.add(action)
        TWACraftUI.lookAgainAfter(window.player, "step " .. tostring(procId))
    end

    -- Material recipes play the minigame too (request 2026-09-28: "ทุกอันใน
    -- หมวดหมู่การตีเหล็กยังไม่ขึ้นมินิเกม" -- the Blacksmithing procedures are
    -- almost all used by the 6 Material recipes, which skipped it). Their
    -- words still matter (a Miss must be redone); only Finish gives them no
    -- quality/grade.
    self.activeProcId = procId
    if not TWAMinigame.play(self.player, procId, queue, self.selectedRecipe) then
        self.activeProcId = nil
    end
end

-- Clicking an icon in the procedure-library grid only SELECTS it now
-- (request 2026-09-26: "performing a procedure needs a confirm button
-- first") -- its full requirement breakdown shows in the fixed details box
-- below the grid, with a Confirm button to actually start it (see
-- onConfirmProcedure) and a Cancel button once it's in progress (see
-- onCancelProcedure).
function TWACraftWindow:onProcedureCellClicked(procId)
    self.selectedProcId = procId
end

function TWACraftWindow:onConfirmProcedure()
    if not self.selectedProcId then return end
    -- round 20: the running action's own button stops it
    if self.activeAction and self.activeProcId == self.selectedProcId then
        self.activeAction:forceStop()
        return
    end
    local proc = TWAProcedures.List[self.selectedProcId]
    if not proc then return end
    self:tryPerformProcedure(self.selectedProcId, proc)
end

function TWACraftWindow:onPracticeProcedure()
    -- R68: the same button stops a practice that is running
    if self.practicing then
        if self.activeAction then self.activeAction:forceStop() end
        return
    end
    local procId = self.selectedProcId
    if not procId or self.activeProcId or self.activeCenterAction or self.practicing then return end
    if not TWACraftState.hasTried(self.player, procId) then return end
    if not TWAMinigame.enabled() then
        self:flashLocked("IGUI_TWA_PracticeOff")
        return
    end
    local window = self
    self.practicing = true
    -- Round 20: after the minigame, a real (stoppable) action time like the
    -- procedure's own -- nothing is used up and nothing is recorded.
    local ok = TWAMinigame.play(self.player, procId, function(word)
        local action = TWA_PracticeAction:new(window.player, procId)
        action.onComplete = function()
            window.practiceWord, window.practiceProc = word, procId
            window.practiceUntil = getTimestampMs() + 5000
        end
        action.onEnd = function()
            window.practicing = false
            if window.activeProcId == procId then
                window.activeProcId = nil
                window.activeAction = nil
            end
        end
        window.activeProcId = procId
        window.activeAction = action
        ISTimedActionQueue.add(action)
        TWACraftUI.lookAgainAfter(window.player, "step " .. tostring(procId))
    end, self.selectedRecipe)
    if not ok then
        self.practicing = false
    elseif TWAMinigame.instance then
        TWAMinigame.instance.title = TWAMinigame.instance.title .. " - " .. getText("IGUI_TWA_Practice")
    end
end

function TWACraftWindow:onCancelProcedure()
    if self.activeAction then
        self.activeAction:forceStop()
    end
end

function TWACraftWindow:drawHoverTooltip()
    -- Drawn from one-frame-delayed data handed up by TWAProcScrollList:
    -- doDrawItem() (procedure library hover) or this window's own render()
    -- (required-procedure checklist hover) -- reset right after so it only
    -- stays alive by being set again on the next frame.
    local tip = self.hoverTooltip
    self.hoverTooltip = nil
    if not tip then return end

    local tw, th = 0, #tip.lines * TWAFont.grow(16) + 8
    for _, l in ipairs(tip.lines) do
        tw = math.max(tw, getTextManager():MeasureStringX(TWAFont.small(), l))
    end
    tw = tw + 12
    -- Prefer drawing to the LEFT of the procedure button (toward the center
    -- panel) so the tooltip stays inside the window instead of running off
    -- its right edge; fall back to the right if that would run off the left.
    local tx = tip.x - tw - 8
    if tx < 0 then tx = tip.x + 40 end
    local ty = math.max(0, math.min(tip.y, self.height - th))

    self:drawRect(tx, ty, tw, th, 0.95, 0, 0, 0)
    self:drawRectBorder(tx, ty, tw, th, 1, 0.6, 0.6, 0.6)
    for i, l in ipairs(tip.lines) do
        self:drawText(l, tx + 6, ty + 4 + (i - 1) * TWAFont.grow(16), 1, 0.6, 0.6, 1, TWAFont.small())
    end
end

-- 2-column stat grid shown in the center panel (request 2026-09-26: "show
-- every stat, organized, easy to read", then reorganized + extended same
-- day: "track เพิ่มแสดงในหน้า ui คราฟตรงกลาง...จัดเรียงให้มีระเบียบ").
-- Each cell is {key, labelKey, fmt, always, default, derive}; `derive(stats)`
-- (when set) computes the display value instead of a plain `stats[key]`
-- lookup -- used for the two boolean/enum-derived cells below. Grouped by
-- subject: damage, combat effects, mobility, durability, physical, style --
-- `Categories` is intentionally NOT here (request: "หมวดหมู่ให้เอาไปไว้
-- ข้างๆ tier" -- put it next to the tier label instead, see the center-
-- panel render() call site below).
local HANDEDNESS_LABELS = { [true] = "IGUI_TWA_Stat_TwoHanded", [false] = "IGUI_TWA_Stat_OneHanded" }
-- Reordered 2026-09-27 to the exact sequence requested ("stats layout เดิม
-- แต่เรียงตามลำดับดังนี้ ดาเมจต่ำสุด ดาเมจสูงสุด ความเร็วโจมตี น้ำหนัก
-- ระยะโจมตี โอกาสคริติคอล ทนทาน สึกหรอ ล้มคว่ำ แรงผลัก การถือ รูปแบบ") --
-- same 2-column-per-row layout/cell definitions as before (fmt/always/
-- default/derive all unchanged), just filled into that order 2-at-a-time.
-- DPS kept as its own standalone row at the top, same as before -- it
-- wasn't named in the list, but nothing said to remove it either, and it's
-- the one stat everything else here explains (drives the whole tier
-- system) -- flag if you actually wanted it dropped.
local STAT_GRID = {
    -- `scale`: damage shown multiplied (TWADisplay: sandbox DamageDisplayScale)
    -- 1.3.0 (owner): "Base DPS" -> "Average damage" = (min + max) / 2, no
    -- speed (the tier still uses that x attack speed, TierTooltip)
    { { key = "dps", labelKey = "IGUI_TWA_Stat_DPS", fmt = "%s", always = true, scale = true,
        derive = function(s)
            if s.minDamage and s.maxDamage then return (s.minDamage + s.maxDamage) / 2 end
            return s.dps
        end } },
    { { key = "minDamage", labelKey = "IGUI_TWA_Stat_MinDamage", fmt = "%s", scale = true },
      { key = "maxDamage", labelKey = "IGUI_TWA_Stat_MaxDamage", fmt = "%s", scale = true } },
    -- `always = true` (request 2026-09-26: "always show attack speed") --
    -- shown even when the baked value is missing. `default = 1.0` (request
    -- 2026-09-26: "ความเร็วโจมตีหากไม่มีให้ขึ้น 1.0 แทน" -- if missing, show
    -- 1.0 instead) -- a display/design decision, not a claim this is the
    -- real Java default (still unconfirmed, no decompiler available).
    { { key = "baseSpeed", labelKey = "IGUI_TWA_Stat_Speed", fmt = "%.2f", always = true, default = 1.0 },
      { key = "weight", labelKey = "IGUI_TWA_StatWeight", fmt = "%.1f" } },
    -- `always = true, default = 0` (request 2026-09-26: "ทำไมโอกาสคริติคอล
    -- ไม่ขึ้น" -- why doesn't crit% show) -- real cause found: some real
    -- items (e.g. roughneckgorillasledgehammer) genuinely leave
    -- CriticalChance blank in their own script, so it baked to nil and the
    -- row silently disappeared with no `always` flag -- same fix pattern
    -- as BaseSpeed's own missing-value default.
    { { key = "maxRange", labelKey = "IGUI_TWA_Stat_Range", fmt = "%.2f" },
      { key = "critChance", labelKey = "IGUI_TWA_Stat_CritChance", fmt = "%.0f%%", always = true, default = 0 } },
    { { key = "conditionMax", labelKey = "IGUI_TWA_Stat_Condition", fmt = "%.0f" },
      -- Real "wear rate" mechanic (request 2026-09-26, relabeled same day:
      -- "ความทนทาน เปลี่ยนเป็น สึกหรอ ค่าก็เป็น 1:40") -- a 1-in-X chance PER
      -- HIT to lose Condition, higher = wears out slower; a different real
      -- field from `conditionMax` (max condition capacity) just above.
      { key = "conditionLowerChanceOneIn", labelKey = "IGUI_TWA_Stat_Durability", fmt = "1:%.0f" } },
    { { key = "knockdownMod", labelKey = "IGUI_TWA_Stat_Knockdown", fmt = "%.1f" },
      -- Real "push power" stagger-distance stat (request 2026-09-26) --
      -- separate from `knockdownMod` (knockdown chance/strength) just left.
      { key = "pushBackMod", labelKey = "IGUI_TWA_Stat_PushPower", fmt = "%.2f" } },
    { { key = "twoHanded", labelKey = "IGUI_TWA_Stat_Handedness", fmt = "%s", always = true,
        derive = function(s) return HANDEDNESS_LABELS[s.twoHanded] and getText(HANDEDNESS_LABELS[s.twoHanded]) or nil end },
      -- Real field, but NOT "One-Handed/Two-Handed" as first assumed --
      -- its real values are Swinging/Stab/Spear/Firearm (attack style),
      -- grep-confirmed and corrected for the user when this was asked.
      { key = "subCategory", labelKey = "IGUI_TWA_Stat_AttackStyle", fmt = "%s",
        derive = function(s) return s.subCategory and s.subCategory ~= "" and s.subCategory or nil end } },
}

function TWACraftWindow:drawStatGrid(x, y, w)
    local recipe = self.selectedRecipe
    local stats = TWARecipeData.Stats[recipe.result]
    if not stats then return y end
    drawTextShadowed(self, getText("IGUI_TWA_StatsHeader"), x, y, 0.9, 0.75, 0.4, 1, TWAFont.small())
    y = y + TWAFont.grow(20)
    local colW = w / 2
    for _, row in ipairs(STAT_GRID) do
        for col, cellDef in ipairs(row) do
            local v = cellDef.derive and cellDef.derive(stats) or stats[cellDef.key]
            if v ~= nil and cellDef.scale then v = TWADisplay.fmt(v) end
            if v ~= nil or cellDef.always then
                local cx = x + (col - 1) * colW
                local valueText = (v ~= nil) and string.format(cellDef.fmt, v)
                    or (cellDef.default and string.format(cellDef.fmt, cellDef.default))
                    or "-"
                drawTextShadowed(self, getText(cellDef.labelKey) .. ": " .. valueText, cx, y, 0.85, 0.85, 0.85, 1, TWAFont.small())
            end
        end
        y = y + TWAFont.grow(18)
    end
    -- `DamageCategory` ("Slash") is NOT shown as its own stat -- verified
    -- against media/lua/shared/Definitions/DamageModelDefinitions.lua
    -- (question raised 2026-09-26: "what does this actually do, don't
    -- guess"). It is real, but purely cosmetic: it only picks which visual
    -- gore/wound texture gets stamped onto a zombie's torso/head on hit
    -- (ZedDmg_*_Slash textures vs the default), nothing else -- it does NOT
    -- affect damage, bleeding, or infection chance (the "Causes Bleeding"
    -- label this UI showed briefly was a wrong guess and has been removed).
    -- Not meaningful to a crafting decision, so it stays out of the grid.
    return y
end

-- 2026-11-12 (owner: "twa วัตถุดิบที่สร้างได้ ให้มีปุ่มกดสร้างเพื่อไปที่หน้าสร้างของ
-- นั้นๆ"): a base / extra item that some recipe MAKES (material lump, bars,
-- ...) gets a "Craft" button on its card; it opens that recipe (craft page).
-- Gem-grade recipes keep their item's type (keepType) -- they make no new
-- item, so they are not a maker.
local makerOf
local function recipeMaking(fullType)
    if not fullType then return nil end
    if not makerOf then
        makerOf = {}
        for _, r in ipairs(TWARecipeData and TWARecipeData.List or {}) do
            -- 1.8.8: a rolling recipe (Smash Gemstone) does not really make
            -- its result -- its base card points at the recipe that does
            if r.result and not r.keepType and not r.roll and not makerOf[r.result] then makerOf[r.result] = r end
        end
    end
    return makerOf[fullType]
end

-- Guided craft mode (client/HARMONIE_TWA_GuidedCraft.lua, 1.0.6) draws with
-- the same helpers as this window.
TWACraftUI.H = {
    drawTextShadowed = drawTextShadowed, wrapTextLines = wrapTextLines, drawCheckBadge = drawCheckBadge,
    recipeName = recipeName, recipeIcon = recipeIcon, recipeStats = recipeStats, recipeMaking = recipeMaking,
    baseDisplayName = baseDisplayName, TIER_INFO = TIER_INFO, S = S,
    getItemScript = getItemScript, getItemTexture = getItemTexture,
}

function TWACraftWindow:jumpToRecipe(recipe)
    if not recipe then return end
    if self.activeProcId or self.activeCenterAction then return end
    if self.active then self:flashLocked() return end
    TWALog("CraftUI", "Craft button: %s -> recipe %s", tostring(self.selectedRecipe and self.selectedRecipe.id), tostring(recipe.id))
    self.selectedRecipe = recipe
    self.resumeItem = nil
    self.selectedProcId = nil
    if self.searchBox then self.searchBox:setText("") end
    if self.recipeList and self.recipeList.setSearch then self.recipeList:setSearch("") end
    self:setTab("craft")
end

-- request 2026-09-27: reintroduced a real 2nd required base-item card
-- (recipe.base2, tier-matched MaterialBar) -- factored the single-card draw
-- (previously inline) into its own method so it can be called once per
-- slot instead of duplicating the 8 draw calls.
-- `noteKey` (optional) replaces the owned/missing status line.
function TWACraftWindow:drawBaseCard(x, y, w, fullType, altType, owned, noteKey, count, need)
    local grow = TWAFont.grow(0) -- R67: room for bigger text
    local CARD_H = 40 + 2 * grow
    self:drawRect(x, y, w, CARD_H, 0.85, 0.08, 0.08, 0.09)
    self:drawRectBorder(x, y, w, CARD_H, 0.4, 0.4, 0.4, 0.4)
    if owned and TWA_NEAT.check then
        self:drawTextureScaled(TWA_NEAT.check, x + w - 24, y + 12, 16, 16, 1, 1, 1, 1)
    end
    -- The item's own picture at the left of the card (round 8: "มีรูปไอเท็ม
    -- นั้นๆแสดงในวัตถุดิบตั้งต้นและวัตถุดิบเสริม").
    local tx = x + 8
    local script = fullType and getItemScript(fullType)
    local icon = script and getItemTexture(script:getIcon())
    if icon then
        self:drawRect(x + 4, y + 4, 32, 32, 0.6, 0, 0, 0)
        self:drawTextureScaled(icon, x + 4, y + 4, 32, 32, owned and 1 or 0.55, 1, 1, 1)
        tx = x + 42
    end
    drawTextShadowed(self, baseDisplayName(fullType, altType), tx, y + 5, 0.9, 0.9, 0.9, 1, TWAFont.small())
    if count then
        -- 1.2.1: "Have 5 / need 20" when a recipe takes more than one
        local enough = count >= (need or 1)
        local ct = (need and need > 1) and getText("IGUI_TWA_HaveNeed", tostring(count), tostring(need)) or getText("IGUI_TWA_HaveCount", tostring(count))
        local cw = getTextManager():MeasureStringX(TWAFont.small(), ct)
        drawTextShadowed(self, ct, x + w - 30 - cw, y + 21 + grow, enough and 0.75 or 0.95, enough and 0.85 or 0.5, enough and 1 or 0.45, 1, TWAFont.small())
    end
    -- A list of accepted types ("any stone"): hovering the card lists them.
    if type(altType) == "table" then
        local mx, my = self:getMouseX(), self:getMouseY()
        if mx >= x and mx < x + w and my >= y and my < y + CARD_H then
            local lines = { getText("IGUI_TWA_AcceptsAny") }
            if self.baseCardRect and self.baseCardRect.y == y then lines[1] = getText("IGUI_TWA_ChooseBase") end
            for _, t in ipairs(TWACraftState.baseTypes({ base = fullType, baseAlt = altType })) do
                local it = getItemScript(t)
                lines[#lines + 1] = "- " .. (it and it:getDisplayName() or t)
            end
            self.hoverTooltip = { lines = lines, x = x, y = y + CARD_H }
        end
    end
    -- the Craft button (an item a recipe makes; not while a recipe is under way)
    local maker = recipeMaking(fullType)
    if maker and maker ~= self.selectedRecipe and not self.active and not self.resumeItem then
        local label = getText("IGUI_TWA_CraftThis")
        local bw = getTextManager():MeasureStringX(TWAFont.small(), label) + 16
        local bh = 16 + grow
        local bx, by = x + w - bw - 30, y + 4
        local mx, my = self:getMouseX(), self:getMouseY()
        local over = mx >= bx and mx < bx + bw and my >= by and my < by + bh
        self:drawRect(bx, by, bw, bh, over and 0.95 or 0.8, 0.30, 0.20, 0.03)
        self:drawRectBorder(bx, by, bw, bh, 1, 1.0, 0.78, 0.2)
        drawTextShadowed(self, label, bx + 8, by + 1, 1, 0.92, 0.7, 1, TWAFont.small())
        self.craftLinks = self.craftLinks or {}
        self.craftLinks[#self.craftLinks + 1] = { x = bx, y = by, w = bw, h = bh, recipe = maker, from = self.selectedRecipe }
        if over then self.hoverTooltip = { lines = { getText("IGUI_TWA_CraftThis_Tip", baseDisplayName(fullType)) }, x = bx, y = by + bh + 2 } end
    end
    local statusKey = noteKey or (owned and "IGUI_TWA_BaseItemOwned" or "IGUI_TWA_BaseItemMissing")
    local statusText = getText(statusKey, self.baseStateText)
    if statusKey == "IGUI_TWA_BaseNeedsState" then self.baseStateText = nil end
    drawTextShadowed(self, statusText, tx, y + 21 + grow, owned and 0.45 or 0.95, owned and 0.95 or 0.45, 0.45, 1, TWAFont.small())
    return y + CARD_H + 6 + 4
end

-- Fixed (non-scrolling) box under the procedure-library grid showing exactly
-- what the currently-selected (clicked) procedure needs -- replaces the old
-- floating full-requirements tooltip, which rendered underneath the grid's
-- own icons every other frame (the z-order bug from testing) since it drew
-- before those icons in the same render pass instead of after.
-- Bug report 2026-09-27: "ปุ่มกดทำกรรมวิธีมันอยู่หลัง background" -- the
-- procConfirmButton/procCancelButton are real child widgets, drawn by
-- ISCollapsableWindow.render(self) at the TOP of render(). drawProcedureDetails()
-- used to run AFTER that and started by painting a full-panel background
-- rect over the same area the buttons sit in, visually covering them (they
-- stayed clickable since hit-testing doesn't care about draw order, just
-- looked wrong). Fix: draw this backdrop BEFORE the buttons render, in its
-- own function called first in render(); everything else (status text,
-- requirement list, button visibility toggles) still runs after, same as
-- before, since none of it overlaps the buttons.
function TWACraftWindow:drawProcedureDetailsBackground()
    local x, y, w, h = self.rightX, self.procDetailsY, RIGHT_W, self.procDetailsH
    -- Flat fill only (see drawNeatCard's 2026-09-26 note above) -- NeatUI's
    -- InnerPanel_BG texture is too light-colored to sit safely under white/
    -- red text, so it's never used as a background here any more.
    self:drawRect(x, y, w, h, 0.9, 0.06, 0.06, 0.07)
    self:drawRectBorder(x, y, w, h, 0.6, 0.4, 0.4, 0.4)
end

function TWACraftWindow:drawProcedureDetails()
    local x, y, w = self.rightX, self.procDetailsY, RIGHT_W

    local proc = self.selectedProcId and TWAProcedures.List[self.selectedProcId]
    local practicePage = self.page == "practice"
    -- 2026-11-22: on a recipe the forge follows the recipe's rarity
    if proc and not practicePage then proc = TWAProcedures.ForRecipe(proc, self.selectedRecipe) end
    if not proc then
        drawTextShadowed(self, getText("IGUI_TWA_SelectProcedureFirst"), x + 10, y + 10, 0.7, 0.7, 0.7, 1, TWAFont.small())
        self.procConfirmButton:setVisible(false)
        self.procCancelButton:setVisible(false)
        self.procSearchButton:setVisible(false)
        self.procPracticeButton:setVisible(false)
        return
    end
    -- R68: Practice and Find recipes only on the practice page; Confirm only
    -- on the craft page.
    self.procSearchButton:setVisible(practicePage)
    self.procPracticeButton:setVisible(practicePage)
    if practicePage then
        local tried = TWACraftState.hasTried(self.player, self.selectedProcId)
        self.procPracticeButton.enable = tried and not self.activeProcId and not self.activeCenterAction and not self.practicing
        self.procPracticeButton.pulse = self.procPracticeButton.enable
        if self.practicing then
            self.procPracticeButton:setTitle(getText("IGUI_TWA_StopProcedure"))
            self.procPracticeButton.enable = true
            self.procPracticeButton.pulse = false
        else
            self.procPracticeButton:setTitle(getText("IGUI_TWA_Practice"))
        end
    end

    local ty = y + 8
    drawTextShadowed(self, getText(proc.nameKey), x + 10, ty, 1, 0.9, 0.6, 1, TWAFont.medium())
    -- 1.8.22: point at the step's name = why this step / what doing it well gives
    local why = TWAProcedures.whyText and TWAProcedures.whyText(self.selectedProcId)
    if why then
        local mx, my = self:getMouseX(), self:getMouseY()
        if mx >= x and mx < x + w and my >= ty and my < ty + TWAFont.grow(22, TWAFont.medium()) then
            self.hoverTooltip = { lines = { why }, x = x + 10, y = ty + TWAFont.grow(22, TWAFont.medium()) }
        end
    end
    ty = ty + TWAFont.grow(22, TWAFont.medium())

    local done = self.selectedRecipe and self:currentDone()[self.selectedProcId]
    local inProgress = self.activeProcId == self.selectedProcId and self.activeAction
    -- 1.0.8: not every frame; 1.4.0: kept until the refresh generation changes
    local dc = self.procDescCache
    local g = twaGen()
    if not (dc and dc.procId == self.selectedProcId and dc.proc == proc and dc.gen == g) then
        dc = { procId = self.selectedProcId, proc = proc, gen = g, reqs = TWAProcedures.DescribeAll(proc, self.player) }
        self.procDescCache = dc
    end
    local reqs = dc.reqs
    local met = true
    for _, r in ipairs(reqs) do if not r.met then met = false break end end
    -- "busy" also covers the minigame being up (activeProcId set, no timed
    -- action queued yet), not just the action itself running.
    local busy = self.activeProcId == self.selectedProcId
    local statusKey = busy and "IGUI_TWA_ProcedureInProgress" or (done and "IGUI_TWA_ProcedureDone" or (met and "IGUI_TWA_ProcedureReady" or "IGUI_TWA_ProcedureNotReady"))
    local statusColor = (done or met) and { r = 0.5, g = 0.9, b = 0.5 } or { r = 0.95, g = 0.45, b = 0.45 }
    if busy then statusColor = { r = 1, g = 0.8, b = 0.3 } end
    local statusText = getText(statusKey)
    drawTextShadowed(self, statusText, x + 10, ty, statusColor.r, statusColor.g, statusColor.b, 1, TWAFont.small())
    -- Request 2026-09-28: the quality word this procedure scored for the
    -- selected recipe, on the same line as its status (keeps every
    -- requirement line below it in view -- see detailsH's own note).
    local word = self.selectedRecipe
        and TWACraftState.wordFor(self.selectedProcId, self:currentDone(), self:currentQuality())
    if word then
        local wc = TWACraftState.WORD_COLOR[word]
        local wx = x + 10 + getTextManager():MeasureStringX(TWAFont.small(), statusText) + 8
        drawTextShadowed(self, getText("IGUI_TWA_TooltipQuality", TWACraftState.wordText(word)), wx, ty, wc.r, wc.g, wc.b, 1, TWAFont.small())
    end
    ty = ty + TWAFont.grow(20)

    -- Confirm/Cancel buttons (request 2026-09-26: "performing a procedure
    -- needs a confirm button first, and a cancel button while it's in
    -- progress") -- mutually exclusive, toggled here every frame since this
    -- is the one place that already knows the full current state.
    local belongsToRecipe = false
    if self.selectedRecipe then
        for _, pid in ipairs(self.selectedRecipe.procedures) do
            if pid == self.selectedProcId then belongsToRecipe = true break end
        end
    end
    -- Round 20 ("ไม่อยากให้มีปุ่มยกเลิกกรรมวิธีในส่วนรายละเอียดกรรมวิธี" /
    -- "การกดทำซ้ำให้มี action time และสามารถกดหยุดได้"): no separate cancel
    -- button -- while the procedure (or its practice) runs, the main button
    -- turns into Stop.
    self.procCancelButton:setVisible(false)
    -- Round 18: Practice only for a procedure this character has done before.
    -- Round 23 ("ให้ปุ่มฝึกอยู่ตลอดแต่กดไม่ได้ถ้ายังไม่เคยทำ พร้อมมี hover
    -- คำอธิบาย"): always there; greyed out until done once for real.
    -- R68: only on the practice page (set above); there it is the Stop
    -- button while a practice runs.
    local tried = TWACraftState.hasTried(self.player, self.selectedProcId)
    self.procPracticeButton:setVisible(practicePage)
    if not self.practicing then
        self.procPracticeButton.enable = tried and not self.activeProcId and not self.activeCenterAction
    end
    self.procPracticeButton:setTooltip(getText(tried and "IGUI_TWA_Tooltip_Practice" or "IGUI_TWA_Tooltip_PracticeLocked"))
    -- The last practice result for this procedure, for a few seconds.
    if self.practiceWord and self.practiceProc == self.selectedProcId and getTimestampMs() < (self.practiceUntil or 0) then
        local pc = TWACraftState.WORD_COLOR[self.practiceWord] or { r = 1, g = 1, b = 1 }
        drawTextShadowed(self, getText("IGUI_TWA_PracticeResult", TWACraftState.wordText(self.practiceWord)), x + 10, self.procBtnY - 18, pc.r, pc.g, pc.b, 1, TWAFont.small())
    end
    local canConfirm = not practicePage and belongsToRecipe and self:isActiveRecipe() and not inProgress
        and not self.activeProcId and not self.activeCenterAction
    self.procConfirmButton:setVisible((not practicePage) and (canConfirm or inProgress) and true or false)
    self.procConfirmButton.enable = (canConfirm and met) or (inProgress and true or false)
    -- blink only as "do this next": not as Stop, not as Redo
    self.procConfirmButton.pulse = (canConfirm and met and not done) and true or false
    -- Done already -> the same button redoes it (request 2026-09-28); while
    -- running it stops it (round 20).
    if inProgress then
        self.procConfirmButton:setTitle(getText("IGUI_TWA_StopProcedure"))
        self.procConfirmButton.neatTint = { r = 0.9, g = 0.3, b = 0.25 }
    else
        self.procConfirmButton:setTitle(getText(done and "IGUI_TWA_RedoProcedure" or "IGUI_TWA_ConfirmProcedure"))
        self.procConfirmButton.neatTint = { r = 1, g = 0.55, b = 0.15 }
    end
    -- Picked from the checklist before the craft is started: say why the
    -- button isn't there.
    if not practicePage and belongsToRecipe and not self:isActiveRecipe() and not inProgress then
        drawTextShadowed(self, getText("IGUI_TWA_StartFirst"), x + 10, self.procBtnY + 4, 1, 0.8, 0.3, 1, TWAFont.small())
    end
    if practicePage and not TWACraftState.hasTried(self.player, self.selectedProcId) then
        drawTextShadowed(self, getText("IGUI_TWA_PracticeNeedsTry"), x + 10, self.procBtnY - TWAFont.grow(18), 1, 0.8, 0.3, 1, TWAFont.small())
    end

    -- Progress bar while the timed action is actually running (request
    -- 2026-09-26: "show the time as a bar/circle in the UI") -- real
    -- progress fraction from `getJobDelta()`, the same value vanilla's own
    -- built-in action-progress bar reads (ISBaseTimedAction:getJobDelta()).
    if inProgress then
        local barW, barH = w - 20, 14
        local frac = TWACraftWindow.jobDelta(self.activeAction)
        self:drawRect(x + 10, ty, barW, barH, 0.9, 0.05, 0.05, 0.05)
        self:drawRect(x + 10, ty, barW * math.max(0, math.min(1, frac)), barH, 1, 1, 0.7, 0.2)
        self:drawRectBorder(x + 10, ty, barW, barH, 0.8, 0.5, 0.5, 0.5)
        ty = ty + barH + 10
    end

    -- Every requirement stays listed regardless of overall status (bug
    -- report 2026-09-26: "once a procedure becomes ready, the requirement
    -- details disappear -- keep them, just in a normal color per condition
    -- that's actually satisfied, red only for the ones that aren't"). Capped
    -- above the Confirm/Cancel button row (self.procBtnY), not the panel's
    -- own bottom edge, so text never overlaps the button.
    local textBottom = self.procBtnY - 4
    local reqMaxWidth = w - 20
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, r in ipairs(reqs) do
        if ty > textBottom then break end
        local line = self.procLibrary:describeOne(r)
        -- Hovering a line that accepts several items lists them all.
        local alts = self.procLibrary:altsOf(r)
        if #alts > 1 and mx >= x and mx < x + w and my >= ty and my < ty + TWAFont.grow(16) then
            local tipLines = { getText("IGUI_TWA_AcceptsAny") }
            for i, n in ipairs(alts) do
                if i > 20 then tipLines[#tipLines + 1] = "... (+" .. (#alts - 20) .. ")" break end
                tipLines[#tipLines + 1] = "- " .. n
            end
            self.hoverTooltip = { lines = tipLines, x = x, y = ty }
        end
        local wrapped = wrapTextLines(line, reqMaxWidth, TWAFont.small())
        for _, wline in ipairs(wrapped) do
            if ty > textBottom then break end
            if r.met then
                drawTextShadowed(self, wline, x + 10, ty, 0.85, 0.85, 0.85, 1, TWAFont.small())
            else
                drawTextShadowed(self, wline, x + 10, ty, 0.95, 0.6, 0.6, 1, TWAFont.small())
            end
            ty = ty + TWAFont.grow(16)
        end
    end
    if #reqs == 0 then
        drawTextShadowed(self, getText("IGUI_TWA_ProcedureRequirementsMet"), x + 10, ty, 0.75, 0.75, 0.75, 1, TWAFont.small())
    end
end

-- Real fix 2026-09-27 for "ปุ่มยืนยันกรรมวิธีโดนบังอยู่หลัง card" (still
-- happening after last round's attempted fix): confirmed from the engine's
-- own real base classes (ISPanel:prerender() draws its background,
-- ISCollapsableWindow:render() draws its resize-widget AFTER children) that
-- prerender() ALWAYS runs before a widget's children render, and render()
-- ALWAYS runs after -- regardless of where inside render() a draw call sits.
-- Calling drawProcedureDetailsBackground() from inside TWACraftWindow:render()
-- (even first, before ISCollapsableWindow.render(self)) was therefore a
-- no-op fix -- the whole render() pass, wherever the call sits in it, still
-- happens after every child (including procConfirmButton/procCancelButton)
-- has already drawn. The ONLY way to draw genuinely BEFORE children is a
-- real prerender() override.
function TWACraftWindow:prerender()
    self:drawWorkbenchFrame()
    -- R70: the cards replace the details box / recipe card backgrounds
    if not self.wbCollapsed then self:drawPageCards() end
end

-- Request 2026-09-28: Cancel/Incomplete/Finish all show a real progress bar
-- while running, same real `getJobDelta()` value the procedure-details box
-- already uses for its own bar, and a single Abort button (not 3 separate
-- ones -- only one of the 3 can ever be active at once) replaces them in
-- the exact same row while active. Called unconditionally near the top of
-- render(), before the "no recipe selected" early-return, so the row
-- always reflects the real current state even in that branch.
function TWACraftWindow:onAdminItems()
    if self.selectedRecipe then TWAAdminGrant.request(self.player, self.selectedRecipe.id, "items") end
end
function TWACraftWindow:onAdminSkills()
    if self.selectedRecipe then TWAAdminGrant.request(self.player, self.selectedRecipe.id, "skills") end
end

-- 2026-10-02 (error in ISBaseTimedAction:getJobDelta): a queued action
-- has no Java action behind it (self.action) until it really starts --
-- waiting behind a walk or another action -- and getJobDelta() reads that.
-- 0 until it starts.
function TWACraftWindow.jobDelta(action)
    if not action or not action.action then return 0 end
    local ok, v = pcall(action.getJobDelta, action)
    return ok and tonumber(v) or 0
end

function TWACraftWindow:drawCenterActionRow()
    local running = self.activeCenterAction ~= nil
    local started = self.active ~= nil
    if self.adminItemsButton then
        local admin = self.selectedRecipe ~= nil and TWAAdminGrant.isAllowed(self.player)
        self.adminItemsButton:setVisible(admin and true or false)
        self.adminSkillsButton:setVisible(admin and true or false)
    end
    self.startButton:setVisible(not running and not started)
    self.startButton.enable = self:canStart() and true or false
    self.cancelButton:setVisible(not running and started)
    self.incompleteButton:setVisible(not running and started)
    self.finishButton:setVisible(not running and started)
    self.cancelButton.enable = self:isActiveRecipe() and not self.activeProcId
    self.centerAbortButton:setVisible(running)
    if not running then return end

    local x, y, w, h = self.centerProgressBarX, self.centerProgressBarY, self.centerProgressBarW, self.centerProgressBarH
    local frac = TWACraftWindow.jobDelta(self.activeCenterAction)
    self:drawRect(x, y, w, h, 0.9, 0.05, 0.05, 0.05)
    self:drawRect(x, y, w * math.max(0, math.min(1, frac)), h, 1, 1, 0.7, 0.2)
    self:drawRectBorder(x, y, w, h, 0.8, 0.5, 0.5, 0.5)
    local KIND_KEY = { start = "IGUI_TWA_StartCraft", cancel = "IGUI_TWA_Cancel", incomplete = "IGUI_TWA_Incomplete", finish = "IGUI_TWA_Finish" }
    local label = getText(KIND_KEY[self.activeCenterKind] or "IGUI_TWA_Finish")
    local textH = getTextManager():getFontHeight(TWAFont.small())
    drawTextShadowed(self, label, x + 6, y + (h - textH) / 2, 1, 1, 1, 1, TWAFont.small())
end

-- "Locked to this recipe" / "busy" notice, drawn over the bottom of the
-- center card for a moment.
-- Round 19 ("คำอธิบาย ... อยู่บนปุ่ม action เอาขึ้นอีกประมาณนึง มันทะลุออกมา
-- จากการ์ด"): a note ends a clear gap above the button row, however many
-- lines it wraps to.
function TWACraftWindow:drawNoteAboveButtons(note, x)
    local lines = wrapTextLines(note, CENTER_W - 24, TWAFont.small())
    local bottom = self.panelBottom - self.btnH - 30 -- the card ends at -18
    local y0 = bottom - #lines * TWAFont.grow(14)
    for i, l in ipairs(lines) do
        drawTextShadowed(self, l, x, y0 + (i - 1) * TWAFont.grow(14), 0.75, 0.85, 1, 1, TWAFont.small())
    end
end

function TWACraftWindow:drawLockNotice()
    if getTimestampMs() >= (self.lockMsgUntil or 0) then return end
    local text = getText(self.lockMsgKey or "IGUI_TWA_LockedToRecipe")
    local w = getTextManager():MeasureStringX(TWAFont.small(), text) + 16
    local x = (self.width - w) / 2
    local y = self.panelBottom - self.btnH - 40
    self:drawRect(x, y, w, 22, 0.95, 0.25, 0.05, 0.05)
    self:drawRectBorder(x, y, w, 22, 1, 0.9, 0.4, 0.3)
    drawTextShadowed(self, text, x + 8, y + 4, 1, 0.9, 0.8, 1, TWAFont.small())
end

-- R70: folded up (unpinned, mouse away) only the header draws; the size
-- grip and its preview go over everything else
function TWACraftWindow:render()
    if self.wbCollapsed then
        ISPanel.render(self)
        self:drawWorkbenchHeader()
        return
    end
    self:renderBody()
    self:drawWorkbenchOverlay()
end

function TWACraftWindow:renderBody()
    ISPanel.render(self)
    -- 1.0.6: the guided view's drawn buttons are registered again every frame
    self.guidedHits = nil
    self:updateContinueButton()
    self:drawWorkbenchHeader()
    -- R69: the modify and guide tabs draw themselves (TWAWorkbench)
    -- 1.3.0: a main tab's page chooser (TWAWorkbench)
    if self.page == "chooser" then
        self:renderChooser()
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end
    if self.page == "modify" or self.page == "guide" or self.page == "bagmod" then
        self:renderWorkbenchPage()
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end

    -- R68: the browse and practice pages draw little themselves.
    if self.page == "practice" then
        self:drawProcedureDetails()
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end
    -- Filter-section captions (request 2026-09-26: "arrange the filter
    -- section to look nicer") -- small labels above each tab row so it
    -- reads as "filter by category" / "filter by rarity" at a glance
    -- instead of two unlabeled rows running together.
    if self.page == "browse" and self.categoryRowY then
        drawTextShadowed(self, getText("IGUI_TWA_FilterSectionCategory"), 10, self.categoryRowY, 0.6, 0.6, 0.6, 1, TWAFont.small())
    end
    if self.page == "browse" and self.tierRowY then
        drawTextShadowed(self, getText("IGUI_TWA_FilterSectionRarity"), 10, self.tierRowY, 0.6, 0.6, 0.6, 1, TWAFont.small())
    end

    -- Center panel gets its own explicit dark card background so it reads as
    -- a distinct panel instead of bare text floating on the window's own
    -- translucent backdrop (the "empty/see-through-looking" complaint from
    -- testing). Flat fill only, not NeatUI's ContentPanel_BG texture -- that
    -- texture's own base color is light/pale, so tinting it at 0.5 still
    -- produced a noticeably light grey panel that washed out white and red
    -- text on top (bug report 2026-09-26; same root cause as drawNeatCard's
    -- note above).
    if self.page == "browse" then
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end

    local centerX, centerY = self.centerX, self.contentTop

    -- R69 ("แท็บ 1 หากยังไม่เลือกสูตรจะมีปุ่มกดให้กลับไปแท็บ 2 หรือ 3 เพื่อ
    -- เลือกสูตรก่อน"): no recipe yet -> say so, with a button to each list.
    if not self.selectedRecipe then
        for _, w in ipairs({ self.startButton, self.cancelButton, self.incompleteButton, self.finishButton,
                self.centerAbortButton, self.procConfirmButton, self.adminItemsButton, self.adminSkillsButton, self.backButton }) do
            w:setVisible(false)
        end
        self.craftGoWeapons:setVisible(true)
        self.craftGoMaterials:setVisible(true)
        self:renderCraftEmpty()
        if self.renderGuidedChoose and self:guidedOn() then self:renderGuidedChoose() end
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end
    -- 1.0.6: Guided craft mode (default) -- one goal, one next action; the
    -- same handlers underneath (HARMONIE_TWA_GuidedCraft.lua)
    if self.renderGuided and self:guidedOn() and self:renderGuided() then
        self:drawLockNotice()
        self:drawHoverTooltip()
        return
    end
    self.craftGoWeapons:setVisible(false)
    self.craftGoMaterials:setVisible(false)
    self.backButton:setVisible(true)

    self:drawProcedureDetails()
    self:drawCenterActionRow()

    local recipe = self.selectedRecipe
    local name = recipeName(recipe)
    local tex = recipeIcon(recipe)

    -- Big, prominent icon (request 2026-09-26: "make the icon bigger, make
    -- it stand out") with the item name beside it. The icon's own border is
    -- tinted by the recipe's rarity tier (request 2026-09-26: "show/filter
    -- by tier"), and the tier name itself is shown under the item name in
    -- that same color.
    local ICON = S(100)
    local stats = recipeStats(recipe)
    local tierInfo = stats and stats.tier and TIER_INFO[stats.tier]
    self:drawRect(centerX, centerY, ICON, ICON, 0.6, 0, 0, 0)
    if tex then
        self:drawTextureScaled(tex, centerX, centerY, ICON, ICON, 1, 1, 1, 1)
    end
    if tierInfo then
        self:drawRectBorder(centerX, centerY, ICON, ICON, 1, tierInfo.r, tierInfo.g, tierInfo.b)
    else
        self:drawRectBorder(centerX, centerY, ICON, ICON, 0.6, 0.5, 0.5, 0.5)
    end
    drawTextShadowed(self, name, centerX + ICON + 12, centerY + S(6), 1, 1, 1, 1, TWAFont.medium())
    if tierInfo then
        -- Weapon category shown right next to the tier name (request
        -- 2026-09-26: "หมวดหมู่ให้เอาไปไว้ข้างๆ tier" -- put the category
        -- beside the tier), not in the generic stat grid below.
        local tierLabel = tierInfo.name
        if stats and stats.categories then
            tierLabel = tierLabel .. "  -  " .. stats.categories -- round 23: no middle dot (can show as "?")
        end
        drawTextShadowed(self, tierLabel, centerX + ICON + 12, centerY + TWAFont.grow(S(26), TWAFont.medium()), tierInfo.r, tierInfo.g, tierInfo.b, 1, TWAFont.small())
    end

    -- Request 2026-09-28: "หมวดหมู่วัตถุดิบ ไม่ต้องแสดง stats สถานะ" --
    -- Material-category recipes (the 6 Metallurgy items) have no combat
    -- stats at all, so the grid below would only ever show placeholder "-"/
    -- default values for them -- skipped entirely for this one category,
    -- the base-item card/procedure grid just start higher up instead.
    local statTop = centerY + TWAFont.grow(S(26), TWAFont.medium()) + TWAFont.lineH() + S(4)
    local statY = statTop
    if recipe.category ~= "Material" and not recipe.roll and not recipe.keepType and not recipe.bagUp then
        statY = self:drawStatGrid(centerX + ICON + 12, statTop, CENTER_W - ICON - 20)
    end

    -- Base-item requirement box(es) -- request 2026-09-26: the old bare-
    -- border-with-floating-text version ("looks disconnected/floaty") is
    -- replaced with a solid card (same dark fill drawNeatCard uses
    -- elsewhere, so it visually belongs to this panel). Every recipe has at
    -- most ONE base item now (request 2026-09-27: "ปรับให้ทุกอันมีชิ้นงาน
    -- ตั้งต้นเพียงชิ้นเดียว"), so there's only ever one card or none.
    local baseY = math.max(centerY + ICON + 12, statY + 8)
    local resumeIt = not self:isActiveRecipe() and self.resumeItem
    if resumeIt and not recipe.base then
        -- An unfinished item of a recipe that has no base item.
        local owned = TWACraftState.findItem(self.player, resumeIt) ~= nil
        baseY = self:drawBaseCard(centerX, baseY, CENTER_W - 16, resumeIt:getFullType(), nil, owned, "IGUI_TWA_ResumeItemNote")
    elseif not recipe.base then
        self:drawRect(centerX, baseY, CENTER_W - 16, 30, 0.85, 0.08, 0.08, 0.09)
        self:drawRectBorder(centerX, baseY, CENTER_W - 16, 30, 0.4, 0.4, 0.4, 0.4)
        drawTextShadowed(self, getText("IGUI_TWA_NoBaseItemNeeded"), centerX + 8, baseY + 8, 0.75, 0.75, 0.75, 1, TWAFont.small())
        baseY = baseY + 30 + 10
    else
        -- request 2026-09-27: "ทำให้สูตรไอเท็ม uncommon ทุกชิ้นใช้ชิ้นส่วน
        -- ตั้งต้นชิ้นที่ 2 (ไม่ใช่ optional) เป็น แท่งวัตถุดิบ...ของ tier
        -- ตัวเอง" -- a 2nd required card (recipe.base2, tier-matched
        -- MaterialBar) is drawn right below the 1st when present -- both
        -- must be owned to craft, no longer "at most one card" like the
        -- single-base-item round assumed.
        -- Request 2026-09-28 (exact-item fix): "owned" means a copy this
        -- craft can actually USE -- the resumed item itself, or for a fresh
        -- craft a copy WITHOUT someone's bookmark on it. Holding only
        -- bookmarked copies says so, pointing at right-click-to-resume.
        local S = TWACraftState
        local inv = TWASources.get(self.player) -- round 13: nearby too
        local owned1, note1, owned2, note2, anyCopy
        -- Round 13 ("บอกจำนวน วัตถุดิบตั้งต้น และ วัตถุดิบเสริม ที่มีอยู่"):
        -- how many usable copies (no one's bookmark on them) are at hand.
        local function freeCount(types)
            local n = 0
            for _, t in ipairs(types) do
                n = n + inv:countEval(t, function(it) return not S.isBookmarked(it) end)
            end
            return n
        end
        -- Round 19: the base counts only copies that fit (a gem's state too),
        -- and shows the one chosen.
        local chosen = self:baseChoiceType(recipe)
        local count1 = chosen and S.countBase(self.player, recipe, chosen) or 0
        local count2 = recipe.base2 and freeCount({ recipe.base2 }) or 0
        if self:isActiveRecipe() then
            -- Already taken at Start. R68 ("เวลากดเริ่มทำแล้ว ให้เอาคำว่า มีอยู่
            -- ในวัตถุดิบตั้งต้นและเสริมออก"): no "Have: N" once started.
            count1, count2 = nil, nil
            owned1, note1 = true, "IGUI_TWA_BaseTaken"
            owned2, note2 = true, "IGUI_TWA_ExtraTaken"
        else
            if self.resumeItem then
                owned1 = S.findItem(self.player, self.resumeItem) ~= nil
                note1 = "IGUI_TWA_ResumeItemNote"
                -- R69 ("เวลากดทำต่อ แล้วไม่อยากให้มีคำว่ามีอยู่ในวัตถุดิบ"): no
                -- "Have: N" while continuing an unfinished item either
                count1, count2 = nil, nil
            else
                owned1, anyCopy = chosen ~= nil, false
                for _, t in ipairs(S.baseTypes(recipe)) do
                    if inv:getItemCountRecurse(t) >= 1 then anyCopy = true end
                end
                if not owned1 and anyCopy and not recipe.gemFrom then
                    note1 = "IGUI_TWA_BaseOnlyBookmarked"
                end
            end
            owned2 = recipe.base2 ~= nil and S.pickFreshItem(self.player, recipe.base2) ~= nil and S.base2Ok(self.player, recipe)
            -- Request 2026-09-28: "เปลี่ยนคำว่าชิ้นงานตั้งต้นอันที่สองเป็น
            -- ชิ้นงานเสริม".
            note2 = owned2 and "IGUI_TWA_ExtraItemOwned" or "IGUI_TWA_ExtraItemMissing"
            -- R69: the unfinished item still holds the one taken at Start
            if self.resumeItem and S.carriedBase2(self.resumeItem, recipe) then
                owned2, note2 = true, "IGUI_TWA_ExtraInUnfinished"
            end
        end
        local card1Type, card1Alt = recipe.base, recipe.baseAlt
        if chosen then card1Type = chosen end
        -- 1.3.0: a bag tier recipe -- the picked bag, and why none fits
        local bagChoosable = false
        if recipe.bagTier and not self:isActiveRecipe() and not self.resumeItem then
            local pb = self:pickedBag(recipe)
            bagChoosable = true
            if pb then
                card1Type, card1Alt, owned1, count1 = pb:getFullType(), nil, true, nil
                note1 = "IGUI_TWA_BagTier_ClickToChange"
            else
                owned1, count1 = false, nil
                note1 = #self:bagCandidates(recipe) > 0 and "IGUI_TWA_BagTier_NoneFits" or "IGUI_TWA_BagTier_NoBag"
            end
        end
        if self.resumeItem and not self:isActiveRecipe() then card1Type, card1Alt = self.resumeItem:getFullType(), nil end
        -- the base card can be clicked to choose (not once started / resuming)
        local choosable = bagChoosable or (not self:isActiveRecipe() and not self.resumeItem and #self:baseChoices(recipe) > 0 and #S.baseTypes(recipe) > 1)
        self.baseCardRect = choosable and { x = centerX, y = baseY, w = CENTER_W - 16, h = 40, recipe = recipe } or nil
        if recipe.gemFrom and not owned1 and not self:isActiveRecipe() then
            note1 = "IGUI_TWA_BaseNeedsState"
        end
        self.baseStateText = recipe.gemFrom and getText("IGUI_TWA_GemState_" .. recipe.gemFrom) or nil
        self.craftLinks = {}
        baseY = self:drawBaseCard(centerX, baseY, CENTER_W - 16, card1Type, card1Alt, owned1, note1, count1)
        -- 1.8.17 (owner 2026-12-14): a batch smash -- how many stones it takes
        if recipe.batch then
            local line
            if self:isActiveRecipe() then
                local act = S.getActive(self.player)
                local n = act and act.base and tonumber(act.base.n) or 1
                if n > 1 then line = getText("IGUI_TWA_SmashBatchHeld", tostring(n)) end
            elseif self.resumeItem then
                local ob = self.resumeItem:getModData().TWA_OrigBase
                local n = type(ob) == "table" and tonumber(ob.n) or 1
                if n > 1 then line = getText("IGUI_TWA_SmashBatchHeld", tostring(n)) end
            else
                line = getText("IGUI_TWA_SmashBatch", tostring(S.batchCount(self.player, recipe)), tostring(S.batchMax(recipe)))
            end
            if line then
                drawTextShadowed(self, line, centerX + 4, baseY + 2, 0.75, 0.9, 1, 1, TWAFont.small())
                baseY = baseY + getTextManager():getFontHeight(TWAFont.small()) + 6
            end
        end
        if recipe.base2 then
            baseY = self:drawBaseCard(centerX, baseY, CENTER_W - 16, recipe.base2, nil, owned2, note2, count2, S.base2Qty(recipe))
        end
    end

    -- Required-procedure checklist grid
    drawTextShadowed(self, getText("IGUI_TWA_RequiredProcedures"), centerX, baseY, 0.85, 0.85, 0.85, 1, TWAFont.small())
    -- Request 2026-09-28: every procedure's quality word under its icon, and
    -- the running overall quality (average of what's scored so far) on the
    -- header's right. Material recipes have no quality (same request).
    local showWords = true
    local doneNow, qualityNow = self:currentDone(), self:currentQuality()
    -- Material recipes show it too since round 7: their Finish needs it at
    -- Good or better (TWACraftState.canFinish), even though the material
    -- itself carries no quality.
    do
        local oWord, oAvg = TWACraftState.overall(recipe, self:currentMap(), self.player)
        if oWord then
            local oc = TWACraftState.WORD_COLOR[oWord]
            -- 1.0.11 (owner: "in Advanced mode the quality should show its
            -- number and how much each word needs"): the average beside the
            -- word, the cut points on the line under the step grid.
            local label = getText("IGUI_TWA_OverallQuality", TWACraftState.wordText(oWord)) .. string.format(" (%.2f)", oAvg or 0)
            local lw = getTextManager():MeasureStringX(TWAFont.small(), label)
            -- Round 23 ("หัวข้อคุณภาพรวมโดดเด่นกว่านี้ แต่ไม่ต้องเด่นมากเกิน"): a
            -- small badge in the word's colour behind it.
            local bx, bw = centerX + CENTER_W - 16 - lw - 8, lw + 12
            self:drawRect(bx, baseY - 2, bw, 18, 0.9, oc.r * 0.18, oc.g * 0.18, oc.b * 0.18)
            self:drawRectBorder(bx, baseY - 2, bw, 18, 0.9, oc.r, oc.g, oc.b)
            drawTextShadowed(self, label, bx + 6, baseY, oc.r, oc.g, oc.b, 1, TWAFont.small())
        end
    end
    local gridLeft, gridTop = centerX, baseY + 20
    local cell, gap = S(44), S(8)
    local wordH = showWords and 16 or 0
    local perRow = math.max(1, math.floor((CENTER_W - 16 + gap) / (cell + gap)))
    local px, py = gridLeft, gridTop
    local mx, my = self:getMouseX(), self:getMouseY()
    -- Request 2026-09-28: clicking a checklist cell selects that procedure
    -- in the right panel (see onMouseDown below).
    self.checklistCells = {}
    for i, procId in ipairs(recipe.procedures) do
        local proc = TWAProcedures.List[procId]
        if proc then
            if i > 1 and (i - 1) % perRow == 0 then
                px = gridLeft
                py = py + cell + gap + wordH
            end
            local done = self:currentDone()[procId]
            local tex2
            tex2 = self.procLibrary:getProcTexture(proc)
            local tint = done and 1 or 0.4
            local hovered = mx >= px and mx < px + cell and my >= py and my < py + cell
            drawNeatCard(self, px, py, cell, cell, done, false, hovered)
            if tex2 then
                self:drawTextureScaled(tex2, px + 6, py + 6, cell - 12, cell - 12, 1, tint, tint, tint)
            end
            if done then drawCheckBadge(self, px, py, cell) end
            -- R68: a started craft's procedures still to do blink a yellow dot
            if not done and self:isActiveRecipe() then TWABlink.draw(self, px + 3, py + 3, 12) end
            local w = showWords and TWACraftState.wordFor(procId, doneNow, qualityNow)
            if w then
                local wc = TWACraftState.WORD_COLOR[w]
                drawTextShadowed(self, TWACraftState.wordText(w), px, py + cell + 1, wc.r, wc.g, wc.b, 1, TWAFont.small())
            end
            -- These are plain drawn rects, not widgets, so hover has no free
            -- isMouseOver() -- check bounds directly and hand the name up
            -- the same way the procedure library does, so it isn't clipped
            -- either. Just the name, nothing else (request 2026-09-26: "in
            -- the center UI, hovering only needs to show the procedure's
            -- name") -- full requirement detail already lives in the right
            -- panel's own details box once a procedure is clicked there.
            if hovered then
                self.hoverTooltip = { lines = { getText(proc.nameKey) }, x = px, y = py }
            end
            if self.selectedProcId == procId then
                self:drawRectBorder(px - 1, py - 1, cell + 2, cell + 2, 1, 1, 0.8, 0.3)
            end
            self.checklistCells[#self.checklistCells + 1] = { x = px, y = py, w = cell, h = cell, procId = procId }
            px = px + cell + gap
        end
    end

    -- 1.0.11: the cut points of the overall quality (average of the step
    -- scores: Bad 1, Good 2, Excellent 3; Miss / not done not counted), with
    -- this crafter's skill bonus on Excellent
    do
        local S = TWACraftState
        local bonus = S.excellentBonus(recipe, self.player)
        local bad, exc = TWAConfig.num("BadBelow"), S.excellentCut(bonus)
        local line = getText("IGUI_TWA_QualityCuts", string.format("%.2f", bad), string.format("%.2f", bad), string.format("%.2f", exc), string.format("%.2f", exc))
        local ly = py + cell + 4 + wordH + 6
        local lines = wrapTextLines(line, CENTER_W - 24, TWAFont.small())
        for i, l in ipairs(lines) do
            drawTextShadowed(self, l, centerX, ly + (i - 1) * TWAFont.grow(14), 0.7, 0.75, 0.85, 1, TWAFont.small())
        end
        local my = ly + #lines * TWAFont.grow(14)
        if bonus > 0 then
            drawTextShadowed(self, getText("IGUI_TWA_QualityBonus", string.format("%.2f", bonus)), centerX, my, 0.55, 0.85, 0.55, 1, TWAFont.small())
            my = my + TWAFont.grow(14)
        end
        -- 1.8.18 mastery: what levels above 5 give, said plainly
        if S.recipeMastery then
            local lvl, skill, have = S.recipeMastery(recipe, self.player)
            if skill then
                local sname = (PerkFactory and Perks and Perks[skill] and PerkFactory.getPerk and PerkFactory.getPerk(Perks[skill])) and PerkFactory.getPerk(Perks[skill]):getName() or skill
                local mline
                if lvl > 0 then
                    -- 1.8.22: plain numbers (never a "%" inside a getText argument); the text says "percent"
                    mline = getText("IGUI_TWA_MasteryOn", tostring(sname), tostring(have), tostring(lvl),
                        tostring(math.floor(S.masterySaveChance(lvl) * 100 + 0.5)), tostring(math.floor(S.masteryGradeChance(lvl) * 100 + 0.5)))
                else
                    mline = getText("IGUI_TWA_MasteryOff", tostring(sname), tostring(have))
                end
                for i, l in ipairs(wrapTextLines(mline, CENTER_W - 24, TWAFont.small())) do
                    drawTextShadowed(self, l, centerX, my + (i - 1) * TWAFont.grow(14), lvl > 0 and 1 or 0.6, lvl > 0 and 0.82 or 0.65, lvl > 0 and 0.4 or 0.7, 1, TWAFont.small())
                end
            end
        end
    end
    self.finishButton.enable = self:allProceduresDone()
    self.incompleteButton.enable = self:canGoIncomplete()
    -- The material rule, spelled out where the Finish button is (round 7).
    if TWACraftState.isMaterialRecipe(recipe) then
        local note = getText("IGUI_TWA_MaterialFinishRule")
        local _, why = TWACraftState.canFinish(recipe, self:currentMap(), self.player)
        local bad = why == "materialQuality"
        local lines = wrapTextLines(note, CENTER_W - 24, TWAFont.small())
        local ny = self.panelBottom - self.btnH - 30 - #lines * TWAFont.grow(14) -- round 19: inside the card (it ends at -18)
        for i, l in ipairs(lines) do
            drawTextShadowed(self, l, centerX, ny + (i - 1) * TWAFont.grow(14), bad and 1 or 0.8, bad and 0.5 or 0.8, bad and 0.4 or 0.8, 1, TWAFont.small())
        end
        self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_FinishMaterial"))
    elseif recipe.roll then
        -- Round 16: what Finish can give, spelled out (the chances are sandbox).
        -- Round 17: the gem chance follows the overall quality.
        local S = TWACraftState
        local note = getText("IGUI_TWA_GemFinishRule", tostring(S.gemChance("Excellent")), tostring(S.gemChance("Good")), tostring(S.gemChance("Bad")))
        self:drawNoteAboveButtons(note, centerX)
        self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_FinishGem"))
    elseif (recipe.bagTier or recipe.bagUp) and TWABagUp then
        -- 1.2.0: what the bag recipe needs / gives
        self:drawNoteAboveButtons(TWABagUp.recipeNote(recipe), centerX)
        self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_Finish"))
    elseif recipe.keepType then
        -- Round 19: gem refining -- the state needed and the break chances.
        local S = TWACraftState
        local note = getText("IGUI_TWA_GemRefineRule", getText("IGUI_TWA_GemState_" .. (recipe.gemFrom or "Raw")),
            tostring(S.gemBreakChance("Bad")), tostring(S.gemBreakChance("Good")), tostring(S.gemBreakChance("Excellent")))
        self:drawNoteAboveButtons(note, centerX)
        self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_Finish"))
    else
        self.finishButton:setTooltip(getText("IGUI_TWA_Tooltip_Finish"))
    end
    self:drawLockNotice()

    -- Drawn LAST, after every icon/card this frame, so the tooltip always
    -- renders on top instead of being covered by whatever draws after it
    -- (the exact z-order bug reported from testing 2026-09-26).
    self:drawHoverTooltip()
end

function TWACraftWindow:update()
    ISPanel.update(self)
    self:updatePin()
end

function TWACraftWindow:onMouseDown(x, y)
    -- R69: the header (drag, volume) and the tab bar first
    if self:workbenchMouseDown(x, y) then return true end
    if self.page ~= "craft" then return true end
    -- 1.0.6: the guided view's buttons (and, in it, nothing of the old page)
    if self.guidedMouseDown and self:guidedMouseDown(x, y) then return true end
    for _, l in ipairs(self.craftLinks or {}) do
        if l.from == self.selectedRecipe and x >= l.x and x < l.x + l.w and y >= l.y and y < l.y + l.h then
            self.craftLinks = {}
            self:jumpToRecipe(l.recipe)
            return true
        end
    end
    local r = self.baseCardRect
    if r and self.selectedRecipe == r.recipe and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
        self:openBaseChooser(r.recipe)
        return true
    end
    if self.selectedRecipe and self.checklistCells then
        for _, c in ipairs(self.checklistCells) do
            if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then
                self.selectedProcId = c.procId
                return true
            end
        end
    end
    return true
end

function TWACraftWindow:close()
    TWACraftUI.close()
end

-- Open / close / toggle -------------------------------------------------------

-- `searchText`/`resumeItem` (request 2026-09-27/28, multiplayer
-- collaborative crafting): optional context from however the UI was opened
-- -- a right-click on a recognized weapon/base item prefills the search
-- (TWACraftUI.autoSearchNameFor, see HARMONIE_TWA_CraftTrigger.lua), and a
-- right-click on a base item previously bookmarked via the Incomplete
-- button resumes it directly (TWACraftWindow:resumeFromItem) instead. Both
-- are nil for the plain hotkey/generic-menu-option open, which behaves
-- exactly as before. If the window is already open, apply the new context
-- to it in place rather than silently no-op'ing like the old version did.
function TWACraftUI.open(player, searchText, resumeItem)
    player = player or getPlayer()
    if not player then TWALog("CraftUI", "open: no player"); return end
    TWALog("CraftUI", "open (search %s, resume %s)", tostring(searchText), TWALogType(resumeItem))
    if TWACraftUI.window and TWACraftUI.window:getIsVisible() then
        local win = TWACraftUI.window
        if win.wbExpand then win:wbExpand() end
        win:bringToTop()
        if resumeItem then
            win:resumeFromItem(resumeItem)
        elseif searchText then
            win:applySearch(searchText)
        end
        return
    end

    -- 1.4.0: each opening looks at what is at hand once
    TWACraftUI.lookAgain("window opened")
    -- R68: the window's size for this screen / the player's choice
    applyLayout(TWACraftUI.layoutScale())
    local core = getCore()
    local x = core and math.max(0, (core:getScreenWidth() - WINDOW_W) / 2) or 100
    local y = core and math.max(0, (core:getScreenHeight() - WINDOW_H) / 2) or 100

    local win = TWACraftWindow:new(x, y, player)
    TWACraftUI.window = win
    win:initialise()
    -- *** REAL BUG FIXED (2026-09-28, crash report: "attempted index:
    -- setText of non-table: null" at applySearch): child widgets only exist
    -- after addToUIManager() (ISUIElement:initialise() never calls
    -- createChildren(); instantiate() does), so everything that touches
    -- self.searchBox/self.recipeList runs after it. ***
    win:addToUIManager()

    -- A craft still started from before (quitting with the window open):
    -- single player picks the record back up; in multiplayer the server
    -- holds it and hands it back as incomplete.
    local S = TWACraftState
    local act = (not isClient()) and S.getActive(player) or nil
    if act and S.getRecipeById(act.recipeId) then
        local m = { recipeId = act.recipeId, done = {}, quality = {} }
        for procId, word in pairs(act.map or {}) do
            m.quality[procId] = word
            if word ~= "Miss" then m.done[procId] = true end
        end
        win.active = m
        TWALog("CraftUI", "picked up the craft still started from before: %s", tostring(act.recipeId))
    elseif act then
        TWALog("CraftUI", "a saved craft names unknown recipe %s -- dropped", tostring(act.recipeId))
    elseif isClient() then
        S.requestReturnStale(player)
    end
    if win.active then
        win.selectedRecipe = S.getRecipeById(win.active.recipeId)
        win:setTab("craft")
    elseif resumeItem then
        win:resumeFromItem(resumeItem)
    elseif searchText then
        win:applySearch(searchText)
    end
    if win.active and (resumeItem or searchText) then win:flashLocked() end
    win:bringToTop()
end

-- Request 2026-09-28: "การปิดหน้าต่างก่อนจะเสร็จจะถือว่าเป็นการทำไม่สมบูรณ์
-- ได้ชิ้นงานไม่สมบูรณ์มาในกระเป๋าและคืนชิ้นงานเสริมกลับมา" -- closing with
-- a started craft hands the base item back bookmarked (right-click it to
-- carry on) plus the supplementary item, through the authority's own
-- record (TWACraftState.requestGiveBack). Not while a procedure/minigame or
-- one of the center actions is running: its result would land after the
-- craft was already handed back.
function TWACraftUI.close()
    local win = TWACraftUI.window
    if not win then return end
    if win.activeProcId or win.activeCenterAction then
        TWALog("CraftUI", "close refused: a step or action is running")
        win:flashLocked("IGUI_TWA_BusyCantClose")
        return
    end
    TWALog("CraftUI", "close%s", win.active and (" -- active craft " .. tostring(win.active.recipeId) .. " handed back as incomplete") or "")
    if win.active then
        TWACraftState.requestGiveBack(win.player, "incomplete", win.active.recipeId)
    end
    if TWAPicker then TWAPicker.close() end
    win:setVisible(false)
    win:removeFromUIManager()
    TWACraftUI.window = nil
end

-- R70: build the window again at the current layout scale / text size
-- (dragged size, A- / A+), keeping where it is and what it shows. Nothing is
-- handed back: the started craft simply carries over to the new window.
-- Not while busy (TWACraftWindow:isBusy) -- the callers check.
local CARRY = { "active", "selectedRecipe", "selectedProcId", "resumeItem", "baseChoice", "activeTab",
    "guidePage", "modifyWeapon", "lockMsgUntil", "lockMsgKey" }
function TWACraftUI.rebuild()
    local old = TWACraftUI.window
    if not old then return end
    TWALog("CraftUI", "rebuild at layout scale %.2f", tonumber(TWACraftUI.layoutScale()) or -1)
    applyLayout(TWACraftUI.layoutScale())
    local win = TWACraftWindow:new(old.x, old.y, old.player)
    for _, f in ipairs(CARRY) do win[f] = old[f] end
    local list = old.recipeList
    local page, search = old.page, old.searchBox and old.searchBox:getText() or ""
    if TWAPicker then TWAPicker.close() end
    old:setVisible(false)
    old:removeFromUIManager()
    TWACraftUI.window = win
    win:initialise()
    win:addToUIManager()
    if list then
        win.recipeList.scope = list.scope
        win.recipeList.filterCategory = list.filterCategory
        win.recipeList.filterTier = list.filterTier
    end
    win.searchBox:setText(search)
    win.recipeList:setSearch(search)
    win:setTab(win.activeTab or "weapons")
    if page == "practice" then win:setPage("practice") end
    -- still on the screen
    local core = getCore()
    if core then
        win:setX(math.max(0, math.min(win.x, core:getScreenWidth() - win.width)))
        win:setY(math.max(0, math.min(win.y, core:getScreenHeight() - win.height)))
    end
    win:bringToTop()
    return win
end

-- R70: right-click a weapon > "Modify weapon (gems)" -> tab 4 for that weapon
function TWACraftUI.openModify(player, weapon)
    TWALog("CraftUI", "open the modify tab for %s", TWALogType(weapon))
    TWACraftUI.open(player)
    local win = TWACraftUI.window
    if not win then return end
    win.modifyWeapon = weapon
    if win.wbExpand then win:wbExpand() end
    win:setTab("modify")
end

function TWACraftUI.toggle()
    if TWACraftUI.window and TWACraftUI.window:getIsVisible() then
        TWACraftUI.close()
    else
        TWACraftUI.open()
    end
end

-- console.txt: each button / page / filter the player uses ("[HARMONIE_TWA][CraftUI]")
if TWALogMethods then
    TWALogMethods(TWACraftWindow, "CraftUI", { "setPage", "openRecipe", "onBackClicked", "onPracticePageClicked",
        "selectRecipe", "onContinueClicked", "startCenterAction", "onAbortCenterAction", "onSearchClearClicked",
        "onSearchByProcedure", "onSearchButtonClicked", "onProcedureCellClicked", "onConfirmProcedure",
        "onPracticeProcedure", "onCancelProcedure", "onAdminItems", "onAdminSkills", "resumeFromItem",
        "openBaseChooser" })
end
