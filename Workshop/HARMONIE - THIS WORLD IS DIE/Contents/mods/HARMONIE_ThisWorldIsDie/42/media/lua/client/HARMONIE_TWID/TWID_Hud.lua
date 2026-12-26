--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: the small window with the news of the
-- trip (client): time left, way out, missions, radiation, mask (LO.lines).
--
-- The bar can be dragged, folded and made clearer; all of it is kept on this
-- computer. Only the bar is a real panel: the lines are drawn below it,
-- outside of the panel, so a click on them goes to the world behind.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_TWID/TWID_Client"
require "HARMONIE_TWID/TWID_Loading"
local K = HARMONIE_TWID
local C, T = K.Client, K.T
local H = ISPanel:derive("HARMONIE_TWID_Hud")
K.Hud = K.Hud or {}
local HU = K.Hud
HU.STEPS = { 0, 25, 50, 75, 100 }
HU.MIN, HU.MAX = 230, 420
local S = UIFont.Small
local function fh() return getTextManager():getFontHeight(S) end
local function tw(s) return getTextManager():MeasureStringX(S, s) end

-- 0 (nothing behind the words) .. 100
function HU.bg() return K.clamp(tonumber(C.loadPrefs().hbg) or 50, 0, 100) end
function HU.folded() return C.loadPrefs().hmin == "1" end
function HU.setBg(v) C.setPref("hbg", math.floor(K.clamp(v, 0, 100) + 0.5)) end
function HU.nextBg()
    for _, v in ipairs(HU.STEPS) do if v > HU.bg() then return HU.setBg(v) end end
    HU.setBg(HU.STEPS[1])
end
function HU.resetPlace() C.setPref("hx", nil); C.setPref("hy", nil) end
function HU.fold() C.setPref("hmin", HU.folded() and "0" or "1") end

local function red(q) return q[2] >= 1 and q[3] <= 0.56 end
-- what the bar says while it is folded: a count that runs, else the first line
function HU.short(ls)
    for _, q in ipairs(ls) do if q.top then return q end end
    return ls[1]
end
function H:refresh(now)
    if self.lines and now - (self.readAt or 0) < 100 then return end
    self.readAt = now
    local out, w = {}, HU.MIN
    local ls = K.Loading.lines()
    local room = HU.MAX - 20
    for _, q in ipairs(ls) do
        local parts = K.Window and K.Window.wrap and K.Window.wrap(q[1], room, S) or { q[1] }
        for i, s in ipairs(parts) do
            out[#out + 1] = { s, q[2], q[3], q[4], i == #parts and q[5] or nil }
            w = math.max(w, tw(s) + 20)
        end
    end
    -- in steps, so it does not tremble with every second
    self.lines, self.all, self.want = out, ls, math.min(HU.MAX, math.ceil(w / 30) * 30)
end
function H:layout()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local bar = fh() + 8
    local folded = HU.folded()
    local w = self.want or HU.MIN
    self.body = folded and 0 or #(self.lines or {}) * (fh() + 5) + 6
    if self.width ~= w then self:setWidth(w) end
    if self.height ~= bar then self:setHeight(bar) end
    self.sw, self.sh = sw, sh
    if self.drag then return end
    local pr = C.loadPrefs()
    local x = K.clamp(tonumber(pr.hx) or 0.93, 0, 1) * (sw - w)
    local y = math.max(0, math.min(K.clamp(tonumber(pr.hy) or 0.14, 0, 1) * sh, sh - bar - self.body))
    x, y = math.floor(x), math.floor(y)
    if self:getX() ~= x then self:setX(x) end
    if self:getY() ~= y then self:setY(y) end
end
-- words with a dark edge: readable with nothing behind them
function H:say(s, x, y, r, g, b, bg)
    if bg < 60 then
        for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do self:drawText(s, x + o[1], y + o[2], 0, 0, 0, 0.8, S) end
    end
    self:drawText(s, x, y, r, g, b, 1, S)
end
function H:draw()
    self:refresh(K.nowMs())
    self:layout()
    local ls = self.all
    if #ls == 0 then return end
    local bg, w, bar = HU.bg(), self.width, self.height
    local over = self:isMouseOver() or self.drag
    local folded = HU.folded()
    self:drawRect(0, 0, w, bar, over and math.max(0.7, bg / 100) or bg / 100 * 0.9, 0.022, 0.030, 0.027)
    if bg > 0 and not folded then self:drawRect(0, bar, w, self.body, bg / 100 * 0.8, 0.035, 0.045, 0.040) end
    if bg > 0 or over then self:drawRect(0, bar - 1, w, 1, over and 0.9 or bg / 100, 0.96, 0.78, 0.30) end
    -- the two buttons: how clear, fold
    local b = bar - 6
    self.foldX, self.clearX = w - b - 4, w - b * 2 - 10
    local a = over and 1 or 0.55
    local c = self.clearX
    self:drawRectBorder(c, 3, b, b, a, 0.96, 0.78, 0.30)
    self:drawRect(c + 2, 3 + b - 2 - (b - 4) * bg / 100, b - 4, (b - 4) * bg / 100, a, 0.96, 0.78, 0.30)
    self:drawRectBorder(self.foldX, 3, b, b, a, 0.96, 0.78, 0.30)
    self:drawRect(self.foldX + 4, 3 + b / 2 - 1, b - 8, 2, a, 0.96, 0.78, 0.30)
    if folded then self:drawRect(self.foldX + b / 2 - 1, 7, 2, b - 8, a, 0.96, 0.78, 0.30) end
    -- the bar: its name, or the most important line
    local room = self.clearX - 12
    if folded then
        local q = HU.short(ls)
        local bad = false
        for _, l in ipairs(ls) do if l ~= q and red(l) then bad = true end end
        -- something in the hidden lines is urgent
        if bad then self:drawRect(8, bar / 2 - 4, 8, 8, 0.55 + 0.45 * math.sin(K.nowMs() / 250), 1, 0.36, 0.30) end
        local x = bad and 22 or 8
        self:say(K.Window and K.Window.fit and K.Window.fit(q[1], room - x, S) or q[1], x, 4, q[2], q[3], q[4], bg)
        if q[5] then self:drawRect(0, bar - 2, w * K.clamp(q[5], 0, 1), 2, 1, q[2], q[3], q[4]) end
    else self:say("THIS WORLD IS DIE", 8, 4, 0.96, 0.78, 0.30, bg) end
    if not folded then
        local y = bar + 4
        for _, q in ipairs(self.lines) do
            self:say(q[1], 10, y, q[2], q[3], q[4], bg)
            if q[5] then self:drawRect(10, y + fh() + 1, (w - 20) * K.clamp(q[5], 0, 1), 2, 1, q[2], q[3], q[4]) end
            y = y + fh() + 5
        end
    end
    if over and not self.drag then
        local mx = self:getMouseX()
        local s = mx >= self.foldX and T(folded and "IGUI_TWID_Hud_unfold" or "IGUI_TWID_Hud_fold") or mx >= self.clearX and T("IGUI_TWID_Hud_clear", string.format("%.0f", bg)) or T("IGUI_TWID_Hud_drag")
        local tipW = tw(s) + 16
        local ty = self:getY() >= bar + 6 and -bar - 4 or bar + self.body + 4
        local tx = math.min(0, self.sw - self:getX() - tipW)
        self:drawRect(tx, ty, tipW, bar, 0.95, 0.022, 0.030, 0.027)
        self:drawText(s, tx + 8, ty + 4, 0.94, 0.95, 0.92, 1, S)
    end
end
function H:render()
    if self.broken then return end
    local ok, err = pcall(self.draw, self)
    if not ok then self.broken = true; K.log("Hud", "DRAW ERROR: %s", tostring(err)) end
end

function H:onMouseDown(x, y)
    self.down, self.moved = true, 0
    self:setCapture(true)
    return true
end
function H:onMouseMove(dx, dy)
    if not self.down then return end
    self.moved = self.moved + math.abs(dx) + math.abs(dy)
    if self.moved > 4 or self.drag then
        self.drag = true
        self:setX(K.clamp(self:getX() + dx, 0, math.max(0, self.sw - self.width)))
        self:setY(K.clamp(self:getY() + dy, 0, math.max(0, self.sh - self.height)))
    end
end
function H:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function H:onMouseUp(x, y)
    if not self.down then return false end
    self:setCapture(false)
    local dragged = self.drag
    self.down, self.drag = false, nil
    if dragged then
        C.setPref("hx", string.format("%.4f", self:getX() / math.max(1, self.sw - self.width)))
        C.setPref("hy", string.format("%.4f", self:getY() / math.max(1, self.sh)))
    elseif x >= (self.foldX or 9999) then HU.fold()
    elseif x >= (self.clearX or 9999) then HU.nextBg() end
    return true
end
function H:onMouseUpOutside(x, y) return self:onMouseUp(x, y) end
function H:onMouseWheel(del) HU.setBg(HU.bg() - del * 10); return true end

-- hidden (and out of the way of the mouse) when there is nothing to say
function HU.tick()
    local p, now = HU.panel, K.nowMs()
    if not p or now - (HU.at or 0) < 200 then return end
    HU.at = now
    local show = not K.Loading.instance and not (K.Window and K.Window.instance) and #K.Loading.lines() > 0
    if show ~= p:isVisible() then
        if not show and p.down then p:setCapture(false); p.down, p.drag = false, nil end
        p:setVisible(show)
    end
end
function HU.show()
    if HU.panel then HU.panel:removeFromUIManager() end
    local h = H:new(0, 0, HU.MIN, 24)
    h.background, h.moveWithMouse = false, false
    h:initialise()
    h:addToUIManager()
    h:setVisible(false)
    HU.panel = h
end
if Events then
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then HU.show() end end) end
    if Events.OnTick then Events.OnTick.Add(function() HU.tick() end) end
end

return HU
