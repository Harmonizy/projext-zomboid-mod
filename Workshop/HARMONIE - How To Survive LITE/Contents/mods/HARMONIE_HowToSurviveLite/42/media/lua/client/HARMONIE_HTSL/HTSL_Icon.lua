--============================================================================
-- How to Survive LITE: the small icon on the screen. Click = open / close the
-- guide window, drag = move it (the place is kept in Lua/<FILE>). A red number
-- = illnesses you have, yellow = a bar is over 60. Off: Options > Mods.
--============================================================================
require "ISUI/ISPanel"
require "HARMONIE_HTSL/HTSL_Guide"
local H = HARMONIE_HTSL
local C, T, G = H.Client, H.T, H.Guide
H.Icon = H.Icon or {}
local I = H.Icon
I.SIZE, I.FILE = 46, "HARMONIE_HTSL_icon.txt"
I.FX, I.FY = 0.985, 0.56        -- first place: under the icons of our other mods
local F = ISPanel:derive("HARMONIE_HTSL_Icon")
I.Class = F
local function LOG(fmt, ...) H.log("Icon", fmt, ...) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

-- kept as a part of the free screen, so another resolution still shows it
function I.load()
    if I.at then return I.at end
    I.at = { I.FX, I.FY }
    local ok, r = pcall(function() return getFileReader(I.FILE, false) end)
    if ok and r then
        local good, line = pcall(function() return r:readLine() end)
        pcall(function() r:close() end)
        local x, y = tostring(good and line or ""):match("^([%d%.]+) ([%d%.]+)")
        x, y = tonumber(x), tonumber(y)
        if x and y then I.at = { clamp(x, 0, 1), clamp(y, 0, 1) } end
    end
    return I.at
end
function I.save(fx, fy)
    I.at = { fx, fy }
    local ok, err = pcall(function()
        local w = getFileWriter(I.FILE, true, false)
        w:write(string.format("%.4f %.4f", fx, fy))
        w:close()
    end)
    if not ok then H.logOnce("iconfile", "Icon", "the place could NOT be saved: %s", tostring(err)) end
end
local function screen() return getCore():getScreenWidth(), getCore():getScreenHeight() end

function F:new(x, y)
    local o = ISPanel.new(self, x, y, I.SIZE, I.SIZE)
    o.background = false
    o.moveWithMouse = false
    o.pic = getTexture("media/ui/Moodles/128/HTSL_Guide.png")
    return o
end
function F:prerender()
    local sw, sh = screen()
    if not self.drag and (sw ~= self.sw or sh ~= self.sh) then
        self.sw, self.sh = sw, sh
        local at = I.load()
        self:setX(math.floor(at[1] * (sw - I.SIZE)))
        self:setY(math.floor(at[2] * (sh - I.SIZE)))
    end
end
-- illnesses, bars over 60
function I.count(st)
    local ill, warn = 0, 0
    for _ in pairs(st and st.sick or {}) do ill = ill + 1 end
    for _, v in pairs(st and st.gauge or {}) do if v >= 60 then warn = warn + 1 end end
    return ill, warn
end
function F:render()
    local s, p = I.SIZE, getSpecificPlayer(0)
    local ill, warn = I.count(p and C.state(p))
    local over = self:isMouseOver() or self.drag
    local a = (over or ill > 0) and 1 or 0.75
    if self.pic then self:drawTextureScaled(self.pic, 0, 0, s, s, a, 1, 1, 1) else self:drawRect(0, 0, s, s, a, 0.10, 0.45, 0.25) end
    local tm, f = getTextManager(), UIFont.Small
    local fh = tm:getFontHeight(f)
    if ill + warn > 0 then
        local n = tostring(ill > 0 and ill or warn)
        local w = math.max(fh, tm:MeasureStringX(f, n) + 8)
        if ill > 0 then self:drawRect(s - w + 4, -4, w, fh, 1, 0.80, 0.14, 0.14) else self:drawRect(s - w + 4, -4, w, fh, 1, 0.70, 0.50, 0.05) end
        self:drawText(n, s - w / 2 + 4 - tm:MeasureStringX(f, n) / 2, -4, 1, 1, 1, 1, f)
    end
    if over and not self.drag then
        local lines = { T("IGUI_HTSL_I_Title"), ill > 0 and T("IGUI_HTSL_I_Ill", tostring(ill)) or warn > 0 and T("IGUI_HTSL_I_Warn", tostring(warn)) or T("IGUI_HTSL_G_Healthy"), T("IGUI_HTSL_I_Help") }
        local w = 0
        for _, l in ipairs(lines) do w = math.max(w, tm:MeasureStringX(f, l)) end
        w = w + 16
        local h = #lines * (fh + 2) + 10
        local x = self:getX() + s + w + 8 > (self.sw or 1920) and -w - 8 or s + 8
        local y = math.min(0, (self.sh or 1080) - self:getY() - h - 4)
        self:drawRect(x, y, w, h, 0.95, 0.05, 0.06, 0.08)
        self:drawRectBorder(x, y, w, h, 1, 0.26, 0.30, 0.38)
        for i, l in ipairs(lines) do
            local c = i == 1 and { 1, 0.78, 0.36 } or i == 3 and { 0.62, 0.67, 0.75 } or { 0.92, 0.93, 0.95 }
            self:drawText(l, x + 8, y + 5 + (i - 1) * (fh + 2), c[1], c[2], c[3], 1, f)
        end
    end
end
function F:onMouseDown()
    self.down, self.moved = true, 0
    self:setCapture(true)
    self:bringToTop()
    return true
end
function F:onMouseMove(dx, dy)
    if not self.down then return end
    self.moved = self.moved + math.abs(dx) + math.abs(dy)
    if self.moved > 5 or self.drag then
        self.drag = true
        self:setX(clamp(self:getX() + dx, 0, (self.sw or 1920) - I.SIZE))
        self:setY(clamp(self:getY() + dy, 0, (self.sh or 1080) - I.SIZE))
    end
end
function F:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function F:onMouseUp()
    if not self.down then return end
    self:setCapture(false)
    local dragged = self.drag
    self.down, self.drag = false, nil
    if dragged then
        I.save(self:getX() / math.max(1, (self.sw or 1920) - I.SIZE), self:getY() / math.max(1, (self.sh or 1080) - I.SIZE))
        LOG("moved to %d, %d", self:getX(), self:getY())
    else
        local p = getSpecificPlayer(0)
        if p and not p:isDead() then G.toggle(p) end
    end
    return true
end
function F:onMouseUpOutside() return self:onMouseUp() end

function I.wanted()
    local p = getSpecificPlayer(0)
    return p ~= nil and not p:isDead() and H.on() and H.call(G.iconOn, "getValue") ~= false
end
-- twice a second: shown or not (the option, the sandbox, a death)
function I.tick()
    local now = getTimestampMs()
    if now < (I.next or 0) then return end
    I.next = now + 500
    local want = I.wanted()
    if want and not I.panel and not I.broken then
        local ok, err = pcall(function()
            local f = F:new(0, 0)
            f:initialise()
            f:addToUIManager()
            I.panel = f
        end)
        I.broken = not ok
        LOG(ok and "shown" or "NOT shown: %s", tostring(err))
    elseif not want and I.panel then
        I.panel:setVisible(false)
        I.panel:removeFromUIManager()
        I.panel = nil
        LOG("hidden")
    end
end
Events.OnTick.Add(I.tick)
return I
