--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: small windows (client)
--   BX.Class   a movable box with a title and a close button (ESC closes it)
--   report     what an ability found out (diagnosis, trap network)
--   ask        another player wants to do something to you: yes / no
--============================================================================

require "HARMONIE_RNR/RNR_Tabs"
local K = HARMONIE_RNR
local C = K.Client
local WIN = K.Window
local W, COL, T, call = WIN.Class, WIN.COL, K.T, K.call
local fh, tw, fit, wrap = WIN.fh, WIN.tw, WIN.fit, WIN.wrap
local S, M = WIN.S, WIN.M
K.Box = K.Box or {}
local BX = K.Box
local function LOG(fmt, ...) K.log("Box", fmt, ...) end

-- ------------------------------------------------------------------ the box
local B = W:derive("HARMONIE_RNR_Box")
BX.Class = B
function B:new(w, h, title)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    w, h = math.min(w, sw - 20), math.min(h, sh - 20)
    local o = ISPanel.new(self, math.floor((sw - w) / 2), math.floor((sh - h) / 2.4), w, h)
    o.background = false
    o.moveWithMouse = false
    o.title, o.scroll, o.hits, o.tab = title, {}, {}, "box"
    return o
end
function B:show()
    self:initialise()
    self:addToUIManager()
    self:setWantKeyEvents(true)
    self:setVisible(true)
    self:bringToTop()
    return self
end
function B:close()
    if self.closed then return end
    self.closed = true
    self:setVisible(false)
    self:removeFromUIManager()
    if self.onClose then self:onClose() end
end
function B:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:close(); return true end
end
function B:prerender()
    self:drawRect(0, 0, self.width, self.height, 0.97, COL.bg[1], COL.bg[2], COL.bg[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, COL.line[1], COL.line[2], COL.line[3])
end
function B:drawAll()
    self.hits = {}
    self.mx, self.my = self:getMouseX(), self:getMouseY()
    self.pulse = 0.5 + 0.5 * math.sin(K.nowMs() / 260)
    local h = fh(M) + 14
    self.topH = h
    self:rect(1, 1, self.width - 2, h, 1, COL.dark)
    self:rect(1, h, self.width - 2, 1, 1, self.accent or COL.gold)
    self:txt(fit(self.title, self.width - h - 24, M), 12, 7, self.accent or COL.gold, M)
    local d = h - 10
    self:button(self.width - d - 6, 6, "", function() self:close() end, { w = d, h = d, icon = "close", tip = T("IGUI_RNR_CloseTip") })
    self:body(12, h + 8, self.width - 24, self.height - h - 18)
    self:drawTip()
end
function B:onMouseDown(x, y)
    self:bringToTop()
    self.moving = y < (self.topH or 0) and x < self.width - (self.topH or 0)
    if self.moving then self:setCapture(true) end
    return true
end
function B:onMouseMove(dx, dy)
    if not self.moving then return end
    self:setX(math.max(0, math.min(getCore():getScreenWidth() - self.width, self:getX() + dx)))
    self:setY(math.max(0, math.min(getCore():getScreenHeight() - self.height, self:getY() + dy)))
end
function B:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function B:onMouseUpOutside(x, y) self.moving = nil; self:setCapture(false) end
function B:onMouseUp(x, y)
    self:setCapture(false)
    if self.moving then self.moving = nil; return true end
    return W.onMouseUp(self, x, y)
end
function B:onMouseWheel(del)
    self.scroll.box = math.max(0, (self.scroll.box or 0) + del * 40)
    return true
end

-- ------------------------------------------------------------------ words the server sends as keys
function BX.itemName(t)
    local ok, name = pcall(getItemNameFromFullType, t)
    return ok and name and tostring(name) or tostring(t)
end
function BX.word(v)
    v = tostring(v)
    if v:sub(1, 5) == "item:" then return BX.itemName(v:sub(6)) end
    if v:sub(1, 5) == "part:" then
        local ok, name = pcall(function() return BodyPartType.getDisplayName(BodyPartType.FromIndex(tonumber(v:sub(6)))) end)
        return ok and name and tostring(name) or v
    end
    if v:sub(1, 5) == "IGUI_" then return T(v) end
    return v
end
function BX.line(key, a)
    local q = {}
    for i, v in ipairs(a or {}) do q[i] = BX.word(v) end
    return T(key, q[1], q[2], q[3], q[4])
end

-- ------------------------------------------------------------------ report
-- { title, sub, subA, foot, elements = { earth = 0..3, ... }, rows = { { key, a, b = { key, args }, tone, tip, el } } }
local R = B:derive("HARMONIE_RNR_Report")
local TONE = { good = COL.good, bad = COL.bad, gold = COL.gold, text = COL.text, dim = COL.dim }
local EL = { "earth", "water", "wind", "fire" }
local ELC = { earth = { 0.80, 0.62, 0.38 }, water = { 0.38, 0.70, 0.98 }, wind = { 0.62, 0.86, 0.72 }, fire = { 0.98, 0.48, 0.32 } }
-- rows = { { l = left, r = right, c = colour, tip, el, dim } }, d = { title (text), sub (text), foot (key), elements }
function BX.open(d, rows)
    if BX.reportBox then BX.reportBox:close() end
    local h = fh(M) + 70 + #rows * (fh(S) + 7) + (d.elements and 56 or 0) + (d.foot and fh(S) * 2 + 8 or 0) + fh(S)
    local o = R:new(500, math.max(180, h), d.title)
    o.rows, o.d, o.sub = rows, d, d.sub
    BX.reportBox = o:show()
    LOG("report %s: %d line(s)", tostring(d.title), #rows)
end
function BX.report(d)
    local rows = {}
    for _, r in ipairs(d.rows or {}) do
        rows[#rows + 1] = { l = BX.line(r.key, r.a), r = r.b and BX.line(r.b[1], { r.b[2] }) or nil, c = TONE[r.tone] or COL.text, tip = r.tip and T(r.tip) or nil, el = r.el, dim = r.tone == "dim" }
    end
    BX.open({ title = T(d.title), sub = d.sub and BX.line(d.sub, d.subA) or nil, foot = d.foot, elements = d.elements }, rows)
end
function R:onClose() if BX.reportBox == self then BX.reportBox = nil end end
function R:body(x, y, w, h)
    local bottom = y + h
    if self.sub then self:txt(fit(self.sub, w), x, y, COL.text); y = y + fh(S) + 8 end
    if self.d.elements then
        -- the four elements of the old healers: the taller, the more out of balance
        local cw = math.floor(w / 4)
        for i, el in ipairs(EL) do
            local g = tonumber(self.d.elements[el]) or 0
            local cx = x + (i - 1) * cw
            self:rect(cx, y, cw - 6, 40, 0.8, COL.panel)
            self:rect(cx, y, 3, 40, 1, ELC[el])
            self:txt(fit(T("IGUI_RNR_El_" .. el), cw - 18), cx + 9, y + 3, ELC[el])
            for k = 1, 3 do self:rect(cx + 9 + (k - 1) * 18, y + 27, 15, 6, 1, k <= g and (g == 3 and COL.bad or ELC[el]) or COL.gap) end
            self:hit(cx, y, cw - 6, 40, nil, T("IGUI_RNR_El_" .. el .. "_t"))
        end
        y = y + 50
    end
    local foot = self.d.foot and wrap(T(self.d.foot), w, S) or {}
    local fy = bottom - #foot * (fh(S) + 1)
    local rh = fh(S) + 7
    self:scrolled("box", x, y, w, fy - y - 4, function(cy)
        for _, r in ipairs(self.rows) do
            if cy + rh > y and cy < fy then
                self:rect(x, cy, w - 8, rh - 2, 0.55, COL.panel)
                if r.el then self:rect(x, cy, 3, rh - 2, 1, ELC[r.el]) end
                local rw = r.r and tw(r.r) + 12 or 0
                self:txt(fit(r.l, w - 30 - rw), x + (r.dim and 26 or 11), cy + 2, r.dim and COL.dim or COL.text)
                if r.r then self:txtR(r.r, x + w - 14, cy + 2, r.c) end
                if r.tip then self:hit(x, cy, w - 8, rh - 2, nil, r.l .. "|" .. r.tip) end
            end
            cy = cy + rh
        end
        return cy
    end)
    for i, l in ipairs(foot) do self:txt(l, x, fy + (i - 1) * (fh(S) + 1), COL.sub) end
end

-- ------------------------------------------------------------------ yes or no
local A = B:derive("HARMONIE_RNR_Ask")
BX.ASK_MS = 30000
function BX.ask(id, from, abId)
    if BX.askBox then BX.askBox:close() end
    local o = A:new(430, fh(M) + fh(S) * 6 + 74, C.abilityName(abId))
    o.id, o.from, o.ab, o.till = id, from, abId, K.nowMs() + BX.ASK_MS
    BX.askBox = o:show()
    LOG("%s asks for %s", tostring(from), tostring(abId))
end
function A:answer(yes)
    if self.done then return end
    self.done = true
    C.send("answer", { id = self.id, yes = yes == true })
    self:close()
end
function A:onClose()
    if BX.askBox == self then BX.askBox = nil end
    if not self.done then self.done = true; C.send("answer", { id = self.id, yes = false }) end
end
function A:body(x, y, w, h)
    local left = math.ceil((self.till - K.nowMs()) / 1000)
    if left <= 0 then return self:close() end
    local cy = self:para(T("IGUI_RNR_Ask", self.from, C.abilityName(self.ab)), x, y, w, COL.text, S, 2) + 4
    self:para(T("IGUI_RNR_D_" .. self.ab:gsub("%.", "_")), x, cy, w, COL.dim, S, 3)
    local bh = fh(S) + 14
    local by = y + h - bh
    local bw = math.floor((w - 10) / 2)
    self:button(x, by, T("IGUI_RNR_Ask_Yes"), function() self:answer(true) end, { w = bw, h = bh, gold = true })
    self:button(x + bw + 10, by, T("IGUI_RNR_Ask_No", tostring(left)), function() self:answer(false) end, { w = bw, h = bh })
end

C.H.report = function(args) BX.report(args) end
C.H.ask = function(args) if args.id and K.ABILITY[args.ab] then BX.ask(args.id, tostring(args.from), args.ab) end end
if Events and Events.OnPlayerDeath then
    Events.OnPlayerDeath.Add(function(p)
        if p ~= C.me() then return end
        if BX.askBox then BX.askBox:close() end
        if BX.reportBox then BX.reportBox:close() end
    end)
end

return BX
