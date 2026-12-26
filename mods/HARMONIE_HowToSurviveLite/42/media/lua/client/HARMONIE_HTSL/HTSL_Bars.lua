--============================================================================
-- How to Survive LITE: the cause gauges as bars of Modern Status (Workshop
-- 3451167732, required in mod.info). One per illness, 0 - 100; drawn only
-- while there is something in it. Moved and styled in Modern Status' own
-- settings. The way in is the one of HARMONIE_ModernStatusBridge.lua (GTP).
--============================================================================
require "HARMONIE_HTSL/HTSL_Client"
pcall(require, "MS/MS_StatusIndicator")
local H = HARMONIE_HTSL
local C, T = H.Client, H.T
H.Bars = H.Bars or {}
local B = H.Bars
local function LOG(fmt, ...) H.log("Bars", fmt, ...) end
B.COLOR = {
    common_cold = { 0.45, 0.70, 0.95 }, pneumonia = { 0.25, 0.45, 0.90 }, tuberculosis = { 0.75, 0.35, 0.45 },
    aspergillosis = { 0.45, 0.65, 0.30 }, corpse_sickness = { 0.50, 0.60, 0.45 }, food_poisoning = { 0.70, 0.50, 0.20 },
    gastroenteritis = { 0.85, 0.65, 0.25 }, dysentery = { 0.60, 0.35, 0.15 }, toxin_poisoning = { 0.45, 0.85, 0.25 },
    trichinosis = { 0.95, 0.65, 0.70 }, hypothermia = { 0.55, 0.90, 1.00 }, heat_stroke = { 1.00, 0.45, 0.10 },
    wound_infection = { 0.85, 0.20, 0.20 }, cellulitis = { 0.95, 0.40, 0.45 }, sepsis = { 0.60, 0.05, 0.15 },
    tetanus = { 0.70, 0.45, 0.25 }, scabies = { 0.85, 0.55, 0.35 }, concussion = { 0.95, 0.80, 0.30 },
    delirium = { 0.65, 0.45, 0.85 }, insomnia = { 0.35, 0.40, 0.80 }, addiction = { 0.95, 0.50, 0.15 },
    radiation = { 0.95, 0.85, 0.15 },
}
function B.class(id) return "HARMONIE_HTSL_" .. H.ILLS[id].option .. "StatusIndicator" end
function B.value(p, id)
    if not p or p:isDead() or not H.on() then return 0 end
    local st = C.state(p)
    return math.max(0, math.min(1, (st and st.gauge[id] or 0) / 100))
end
-- all bars start on the same default place: ours start in three rows. A bar the
-- player has moved is left alone.
local function place(c, class, i)
    local ok = pcall(function()
        local d = MSConfig.getDefaultIndicatorConfig(class).position
        if c.position.x == d.x and c.position.y == d.y then
            local size = (tonumber(c.circularSize) or 40) + 8
            c.position.x, c.position.y = 100 + ((i - 1) % 8) * size, 100 + math.floor((i - 1) / 8) * size
        end
    end)
    if not ok then H.logOnce("place", "Bars", "the bars could not be placed: they start where Modern Status puts them") end
end
function B.make(why)
    if B.ready then return true end
    if type(MS_StatusIndicator) ~= "table" or type(StatusWidget) ~= "table" or not StatusWidget.createUI
        or type(MSConfig) ~= "table" or not MSConfig.createDefaultConfig then return false end
    local classes = {}
    local ok, err = pcall(function()
        for _, id in ipairs(H.ILL_ORDER) do
            local name = B.class(id)
            local I = MS_StatusIndicator:derive(name)
            local c = B.COLOR[id]
            I.new = function(self, x, y, w, h, player)
                local o = MS_StatusIndicator.new(self, x, y, w, h, player)
                o.baseIconName, o.__type, o.indicatorColor = "HTSL_" .. H.ILLS[id].option, name, { r = c[1], g = c[2], b = c[3] }
                return o
            end
            I.getValue = function(self) return B.value(self.player, id) end
            -- empty = not drawn
            for _, f in ipairs({ "prerender", "render" }) do
                local draw = MS_StatusIndicator[f]
                if draw then I[f] = function(self) if B.value(self.player, id) > 0 then return draw(self) end end end
            end
            _G[name] = I
            classes[id] = I
            if MS_IndicatorSettingsPanel and MS_IndicatorSettingsPanel.IndicatorNames then MS_IndicatorSettingsPanel.IndicatorNames[name] = "IGUI_HTSL_Bar_" .. id end
        end
        local create = StatusWidget.createUI
        StatusWidget.createUI = function(n, player)
            create(n, player)
            local good, bad = pcall(function()
                StatusWidget.indicators[n] = StatusWidget.indicators[n] or {}
                for i, id in ipairs(H.ILL_ORDER) do
                    local name = B.class(id)
                    if H.sv(H.ILLS[id].option) == true and not StatusWidget.indicators[n][name] then
                        local c = MSConfig.getIndicatorConfig(n, name)
                        place(c, name, i)
                        local w, h = c.circularSize, c.circularSize
                        if c.style == "bar" then w, h = c.barSize.width, c.barSize.height end
                        local o = classes[id]:new(c.position.x, c.position.y, w, h, player)
                        o:initialise()
                        o:addToUIManager()
                        StatusWidget.indicators[n][name] = o
                    end
                end
            end)
            if not good then H.logOnce("bars", "Bars", "the bars were not shown: %s", tostring(bad)) end
        end
        local default = MSConfig.createDefaultConfig
        MSConfig.createDefaultConfig = function(n)
            local c = default(n)
            for _, id in ipairs(H.ILL_ORDER) do
                local name, rgb = B.class(id), B.COLOR[id]
                if not c.indicators[name] then
                    c.indicators[name] = MSConfig.getDefaultIndicatorConfig(name)
                    c.indicators[name].color = { r = rgb[1], g = rgb[2], b = rgb[3] }
                end
            end
            return c
        end
    end)
    B.ready = true          -- never twice, also when half of it failed
    if ok then LOG("%d bars added to Modern Status (%s)", #H.ILL_ORDER, why) else LOG("the bars were NOT made: %s", tostring(err)) end
    return true
end
if not B.make("at load") then
    Events.OnGameBoot.Add(function()
        pcall(require, "MS/MS_StatusIndicator")
        if not B.make("at start") then LOG("Modern Status is not there: NO bars") end
    end)
end
return B
