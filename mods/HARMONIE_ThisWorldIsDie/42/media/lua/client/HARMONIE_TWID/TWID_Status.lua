--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: radiation in the game's own displays
--
-- Two different things, on purpose (owner 2026-12-25):
--   Moodle Framework (Workshop 3396446795): how strong it is NOW, three
--     levels on the bad side -- light, dense, severe. Hidden at none.
--   Modern Status (Workshop 3451167732): how much is IN THE BODY, 0 - 100,
--     a bar like hunger or thirst, moved and styled in its own settings.
-- Both are only shown here. Without them the lines at the top and the Body
-- page still say everything. The Modern Status way is the one of
-- HARMONIE_ModernStatusBridge.lua (From Garden to Plate).
--============================================================================

require "HARMONIE_TWID/TWID_Client"
pcall(require, "MF_ISMoodle")
pcall(require, "MS/MS_StatusIndicator")
local K = HARMONIE_TWID
local C, T, call = K.Client, K.T, K.call
K.Status = K.Status or {}
local U = K.Status
local function LOG(fmt, ...) K.log("Status", fmt, ...) end
U.ID = "TWID_Radiation"
U.VALUE = { 0.35, 0.25, 0.15 }        -- 0.5 = hidden
local limits = setmetatable({}, { __mode = "k" })

-- ------------------------------------------------------------------ moodle
function U.make(why)
    if U.ready or type(MF) ~= "table" or not MF.createMoodle or not MF.getMoodle then return U.ready == true end
    local ok, err = pcall(MF.createMoodle, U.ID)
    if not ok then LOG("the moodle was not made (%s)", tostring(err)); return false end
    U.ready = true
    LOG("radiation moodle made (%s)", why)
    return true
end
function U.tick()
    local now = K.nowMs()
    if not U.ready or now < (U.at or 0) then return end
    U.at = now + 500
    local p = C.me()
    local m = p and MF.getMoodle(U.ID, tonumber(call(p, "getPlayerNum")) or 0)
    if not m then return end
    if not limits[m] then
        call(m, "setThresholds", 0.1, 0.2, 0.3, 0.4, 2, 2, 2, 2)      -- bad 4, 3, 2, 1; the good side is never reached
        limits[m] = true
    end
    local lv = C.rad and not C.load and C.rad.lv or 0
    if lv > 0 then
        local r = C.rad
        local s = T("IGUI_TWID_Moodle_text", string.format("%.0f", math.floor(r.v)))
        if r.lv == r.raw and r.zone ~= "expired" then s = s .. "\n" .. T(r.mask and "IGUI_TWID_Hud_nofilter" or "IGUI_TWID_Hud_nomask") end
        call(m, "setTitle", 2, lv, T("IGUI_TWID_Moodle_title", T("IGUI_TWID_Level_" .. lv)))
        call(m, "setDescription", 2, lv, s)
    end
    call(m, "setValue", U.VALUE[lv] or 0.5)
end

-- ------------------------------------------------------------------ bar
local CLASS = "HARMONIE_TWID_RadiationIndicator"
local COLOR = { r = 0.62, g = 0.90, b = 0.24 }
U.CLASS = CLASS
function U.bar()
    if U.barReady then return true end
    if type(MS_StatusIndicator) ~= "table" or type(StatusWidget) ~= "table" or not StatusWidget.createUI or type(MSConfig) ~= "table" or not MSConfig.createDefaultConfig then return false end
    local ok, err = pcall(function()
        local I = MS_StatusIndicator:derive(CLASS)
        I.new = function(self, x, y, w, h, player)
            local o = MS_StatusIndicator.new(self, x, y, w, h, player)
            o.baseIconName, o.__type, o.indicatorColor = U.ID, CLASS, COLOR
            return o
        end
        I.getValue = function(self)
            if not self.player or self.player:isDead() or not C.rad then return 0 end
            return K.clamp(C.rad.v / 100, 0, 1)
        end
        _G[CLASS] = I
        if MS_IndicatorSettingsPanel and MS_IndicatorSettingsPanel.IndicatorNames then MS_IndicatorSettingsPanel.IndicatorNames[CLASS] = "IGUI_TWID_Bar" end
        local create = StatusWidget.createUI
        StatusWidget.createUI = function(i, player)
            create(i, player)
            local good, why = pcall(function()
                StatusWidget.indicators[i] = StatusWidget.indicators[i] or {}
                if StatusWidget.indicators[i][CLASS] then return end
                local c = MSConfig.getIndicatorConfig(i, CLASS)
                local w, h = c.circularSize, c.circularSize
                if c.style == "bar" then w, h = c.barSize.width, c.barSize.height end
                local o = I:new(c.position.x, c.position.y, w, h, player)
                o:initialise()
                o:addToUIManager()
                StatusWidget.indicators[i][CLASS] = o
            end)
            if not good then K.logOnce("bar", "Status", "the Modern Status bar was not shown: %s", tostring(why)) end
        end
        local default = MSConfig.createDefaultConfig
        MSConfig.createDefaultConfig = function(i)
            local c = default(i)
            if not c.indicators[CLASS] then
                c.indicators[CLASS] = MSConfig.getDefaultIndicatorConfig(CLASS)
                c.indicators[CLASS].color = COLOR
            end
            return c
        end
    end)
    if not ok then LOG("the Modern Status bar was not made: %s", tostring(err)); return false end
    U.barReady = true
    LOG("radiation bar added to Modern Status")
    return true
end

local mf, ms = U.make("at load"), U.bar()
if Events and Events.OnGameBoot and not (mf and ms) then
    Events.OnGameBoot.Add(function()
        pcall(require, "MF_ISMoodle")
        pcall(require, "MS/MS_StatusIndicator")
        if not U.make("at start") then LOG("Moodle Framework is not there: no moodle") end
        if not U.bar() then LOG("Modern Status is not there: no bar") end
    end)
end
if Events and Events.OnTick then Events.OnTick.Add(function() U.tick() end) end

return U
