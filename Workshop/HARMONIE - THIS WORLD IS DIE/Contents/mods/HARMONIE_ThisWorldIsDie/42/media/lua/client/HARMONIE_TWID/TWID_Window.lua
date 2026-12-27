--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.8: the full screen window (client)
--
-- Tabs: map, party, missions, body, log, guide (TWID_Pages.lua), explore
-- (TWID_Admin.lua), admin (TWID_Tools.lua), one file for each of the others. Closed with the button or ESC. The map and the name box
-- are parts of their own: they are drawn UNDER what render() draws, so the
-- pages leave their place empty.
--============================================================================

require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "HARMONIE_TWID/TWID_Client"
require "HARMONIE_TWID/TWID_Map"
local K = HARMONIE_TWID
local C = K.Client
local T = K.T
local W = ISPanel:derive("HARMONIE_TWID_Window")
K.Window = K.Window or {}
local WIN = K.Window
WIN.Class = W
-- players on the left, admins on the right of the bar
WIN.TABS = { "map", "party", "missions", "shop", "body", "log", "guide", "sound", "explore", "make", "balance", "admin" }
WIN.ADMIN = { explore = true, admin = true, make = true, balance = true }
WIN.BOXES = { "box", "box2", "mbox", "mbox2", "ibox", "cbox" }
WIN.PARTS = { "map" }
for _, k in ipairs(WIN.BOXES) do WIN.PARTS[#WIN.PARTS + 1] = k end
local function LOG(fmt, ...) K.log("Window", fmt, ...) end

-- an old warning sign in green fog
local COL = {
    bg = { 0.040, 0.052, 0.047 }, panel = { 0.074, 0.094, 0.084 }, gap = { 0.128, 0.162, 0.145 }, line = { 0.235, 0.290, 0.258 },
    text = { 0.940, 0.950, 0.915 }, dim = { 0.640, 0.695, 0.645 }, gold = { 0.960, 0.780, 0.300 }, good = { 0.520, 0.860, 0.460 },
    bad = { 1.0, 0.47, 0.38 }, white = { 1, 1, 1 }, dark = { 0.022, 0.030, 0.027 }, blue = { 0.52, 0.80, 1.0 }, off = { 0.42, 0.46, 0.43 },
}
WIN.COL = COL
local S, M, L = UIFont.Small, UIFont.Medium, UIFont.Large
WIN.S, WIN.M, WIN.L = S, M, L
local function fh(f) return getTextManager():getFontHeight(f or S) end
local function tw(s, f) return getTextManager():MeasureStringX(f or S, tostring(s)) end
WIN.fh, WIN.tw = fh, tw

-- whole characters: in the game a Thai letter is one char with its code
-- point, plain Lua (tests) sees UTF-8 bytes; vowel and tone marks stay on
-- their letter, a leading vowel goes with the next one
local function nextChar(s, i)
    local b = s:byte(i) or 0
    if b > 255 then return s:sub(i, i), b, i + 1 end
    if b >= 194 and b <= 244 then
        local len = b >= 240 and 4 or (b >= 224 and 3 or 2)
        local cp = b % (len == 2 and 32 or (len == 3 and 16 or 8))
        for k = 1, len - 1 do
            local c = s:byte(i + k)
            if not c or c < 128 or c > 191 then return s:sub(i, i), b, i + 1 end
            cp = cp * 64 + (c - 128)
        end
        return s:sub(i, i + len - 1), cp, i + len
    end
    return s:sub(i, i), b, i + 1
end
local function clusters(word)
    local out, prevLead, i = {}, false, 1
    while i <= #word do
        local ch, cp, ni = nextChar(word, i)
        i = ni
        local mark = cp == 0x0E31 or cp == 0x0E33 or (cp >= 0x0E34 and cp <= 0x0E3A) or (cp >= 0x0E47 and cp <= 0x0E4E)
        local lead = cp >= 0x0E40 and cp <= 0x0E44
        if (mark or prevLead) and #out > 0 then out[#out] = out[#out] .. ch else out[#out + 1] = ch end
        prevLead = lead and not mark
    end
    return out
end
local textCache, textN = {}, 0
local function cached(key, make)
    local v = textCache[key]
    if v == nil then
        textN = textN + 1
        if textN > 1200 then textCache, textN = {}, 0 end
        v = make()
        textCache[key] = v
    end
    return v
end
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    return cached("f" .. math.floor(w) .. tostring(f) .. s, function()
        local ch = clusters(s)
        while #ch > 1 and tw(table.concat(ch) .. "..", f) > w do ch[#ch] = nil end
        return table.concat(ch) .. ".."
    end)
end
local function wrap(s, w, f)
    s = tostring(s or "")
    return cached("w" .. math.floor(w) .. tostring(f) .. s, function()
        local lines = {}
        for part in (s .. "|"):gmatch("([^|]*)|") do
            local cur = ""
            for word in part:gmatch("%S+%s*") do
                if tw(cur .. word, f) <= w then cur = cur .. word
                elseif cur ~= "" and tw(word, f) <= w then lines[#lines + 1] = cur; cur = word
                else
                    for _, ch in ipairs(clusters(word)) do
                        if cur ~= "" and tw(cur .. ch, f) > w then lines[#lines + 1] = cur; cur = ch else cur = cur .. ch end
                    end
                end
            end
            lines[#lines + 1] = cur
        end
        return lines
    end)
end
WIN.fit, WIN.wrap = fit, wrap
local texCache = {}
local function tex(name)
    local t = texCache[name]
    if t == nil then
        t = getTexture("media/textures/HARMONIE_TWID/" .. name .. ".png") or false
        texCache[name] = t
        if not t then K.logOnce("tex:" .. name, "Window", "picture %s is missing", name) end
    end
    return t or nil
end
WIN.tex = tex

-- ------------------------------------------------------------------ open / close
function K.openWindow(tab)
    if C.load then LOG("not opened: still travelling (%s, ready %s)", tostring(C.load.dir), tostring(C.load.ready)) return end
    local w = WIN.instance
    if not w then
        w = W:new(0, 0, getCore():getScreenWidth(), getCore():getScreenHeight())
        w:initialise()
        w:addToUIManager()
        w:setWantKeyEvents(true)
        WIN.instance = w
        LOG("opened (%s)", tostring(tab or w.tab))
        C.send("state")
        if C.admin() then C.send("admin", { op = "presets" }); C.send("admin", { op = "missions" }) end
    end
    if tab then w:setTab(tab) end
    w:setVisible(true)
    w:bringToTop()
    return w
end
function K.closeWindow()
    local w = WIN.instance
    if not w then return end
    if K.AdminPage and w.box then K.AdminPage.pack() end
    if K.MissionPage and w.mbox then K.MissionPage.pack() end
    WIN.instance = nil
    w:dropBox()
    w:setVisible(false)
    w:removeFromUIManager()
    LOG("closed")
end
function K.toggleWindow() if WIN.instance then K.closeWindow() else K.openWindow() end end

function W:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background, o.moveWithMouse = false, false
    o.tab, o.scroll, o.hits, o.wheels = WIN.lastTab or "map", {}, {}, {}
    if WIN.ADMIN[o.tab] and not C.admin() then o.tab = "map" end
    return o
end
function W:createChildren()
    ISPanel.createChildren(self)
    self.map = K.Map:new(0, 0, 400, 300)
    self.map:initialise()
    self.map:instantiate()
    self:addChild(self.map)
    self.map:load()
    self.map:setVisible(false)
    local p = C.me()
    if p then self.map:show(p:getX(), p:getY(), 900) end
    local A, Q = K.AdminPage, K.MissionPage
    local start = { box = A and A.get().name, box2 = A and A.storyText(), mbox = Q and Q.get().title, mbox2 = Q and Q.get().story, cbox = A and A.col and A.col.name }
    for _, k in ipairs(WIN.BOXES) do
        local b = ISTextEntryBox:new(start[k] or "", 0, 0, 200, 24)
        b:initialise()
        b:instantiate()
        self:addChild(b)
        b:setVisible(false)
        self[k] = b
    end
end
-- a text box that keeps the keyboard after it is gone swallows every key
function W:dropBox()
    for _, k in ipairs(WIN.BOXES) do
        local b = self[k]
        if b then
            if b.unfocus then b:unfocus() end
            b:setVisible(false)
        end
    end
end
function W:setTab(id)
    if WIN.ADMIN[id] and not C.admin() then id = "map" end
    for _, t in ipairs(WIN.TABS) do
        if t == id and self.tab ~= id then
            self.tab, WIN.lastTab = id, id
            self:dropBox()
            LOG("tab %s", id)
        end
    end
end
-- the page says every frame where a part of its own stands
function W:place(child, x, y, w, h)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    if child:getX() ~= x then child:setX(x) end
    if child:getY() ~= y then child:setY(y) end
    if child:getWidth() ~= w then child:setWidth(w) end
    if child:getHeight() ~= h then child:setHeight(h) end
    child.used = true
end

-- ------------------------------------------------------------------ keys and mouse
function W:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE end
function W:onKeyRelease(key) if key == Keyboard.KEY_ESCAPE then K.closeWindow(); return true end end
function W:onMouseDown(x, y)
    for _, k in ipairs(WIN.BOXES) do local b = self[k]; if b and b.unfocus and b:isVisible() then b:unfocus() end end
    return true
end
function W:onRightMouseDown(x, y) return true end
function W:onRightMouseUp(x, y) return true end
function W:onMouseUp(x, y)
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then
            if h.fn then
                if K.nowMs() - (self.clickAt or 0) < (h.quick and 60 or 180) then return true end
                self.clickAt = K.nowMs()
                h.fn(x, y)
                return true
            end
            if h.solid then return true end
        end
    end
    return true
end
function W:onMouseWheel(del)
    local x, y = self:getMouseX(), self:getMouseY()
    for i = #self.wheels, 1, -1 do
        local h = self.wheels[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then h.fn(del); return true end
    end
    return true
end

-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, f or S) end
function W:txtC(s, x, y, c, f) self:txt(s, x - tw(s, f) / 2, y, c, f) end
function W:txtR(s, x, y, c, f) self:txt(s, x - tw(s, f), y, c, f) end
function W:pic(name, x, y, w, h, a, c)
    local t = tex(name)
    c = c or COL.white
    if t then self:drawTextureScaled(t, x, y, w, h, a or 1, c[1], c[2], c[3]) end
end
-- what is scrolled out of sight must not take a press
function W:hit(x, y, w, h, fn, tip, solid, quick)
    local c = self.clip
    if c then
        local y2 = math.min(y + h, c.y + c.h)
        y = math.max(y, c.y)
        h = y2 - y
        if h <= 0 then return end
    end
    self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip, solid = solid, quick = quick }
end
function W:wheel(x, y, w, h, fn)
    local c = self.clip
    if c and (y < c.y or y + h > c.y + c.h) then return end
    self.wheels[#self.wheels + 1] = { x = x, y = y, w = w, h = h, fn = fn }
end
function W:over(x, y, w, h)
    local mx, my = self.mx or -1, self.my or -1
    if self.clip and (my < self.clip.y or my >= self.clip.y + self.clip.h) then return false end
    return mx >= x and mx < x + w and my >= y and my < y + h
end
-- holes = places of text boxes, from top to bottom: they lie under what we
-- draw, so the ground of the card leaves them out
function W:card(x, y, w, h, c, holes)
    local at = y
    for _, q in ipairs(holes or {}) do
        self:rect(x, at, w, q.y - at, 0.97, COL.panel)
        self:rect(x, q.y, q.x - x, q.h, 0.97, COL.panel)
        self:rect(q.x + q.w, q.y, x + w - q.x - q.w, q.h, 0.97, COL.panel)
        at = q.y + q.h
    end
    self:rect(x, at, w, y + h - at, 0.97, COL.panel)
    self:frame(x, y, w, h, 1, c or COL.line)
end
-- a part of a page with its heading -> y of what comes next
function W:zone(x, y, w, h, title, icon, holes)
    self:card(x, y, w, h, nil, holes)
    if icon then self:pic(icon, x + 10, y + 7, fh(M), fh(M), 1, COL.gold) end
    self:txt(fit(title, w - 24 - (icon and fh(M) + 8 or 0), M), x + 12 + (icon and fh(M) + 8 or 0), y + 7, COL.gold, M)
    return y + fh(M) + 18
end
-- opt = { w, h, gold, bad, icon, tip, off, quick } -> width, height
function W:button(x, y, label, fn, opt)
    opt = opt or {}
    local h = opt.h or fh(S) + 10
    local iw = opt.icon and fh(S) + 5 or 0
    local w = opt.w or tw(label) + iw + 24
    local on = not opt.off and fn ~= nil
    local over = on and self:over(x, y, w, h)
    if (opt.gold or opt.bad) and on then
        self:rect(x, y, w, h, over and 1 or 0.90, opt.bad and COL.bad or COL.gold)
    else
        self:rect(x, y, w, h, on and (over and 1 or 0.85) or 0.35, over and COL.line or COL.gap)
        self:frame(x, y, w, h, on and 1 or 0.5, over and COL.gold or COL.line)
    end
    local tc = on and ((opt.gold or opt.bad) and COL.dark or COL.text) or COL.off
    local s = label ~= "" and fit(label, w - iw - 8) or ""
    local tx = x + (w - tw(s) - iw + (s == "" and 5 or 0)) / 2
    if opt.icon then self:pic(opt.icon, tx, y + (h - fh(S)) / 2, fh(S), fh(S), 1, tc) end
    if s ~= "" then self:txt(s, tx + iw, y + (h - fh(S)) / 2, tc) end
    self:hit(x, y, w, h, on and fn or nil, opt.tip, true, opt.quick)
    return w, h
end
-- a row of small switches: list = { { id, label } }, one is on
function W:chips(x, y, w, list, on, fn)
    local cw = math.floor((w - (#list - 1) * 4) / #list)
    for i, q in ipairs(list) do
        local id = q[1]
        self:button(x + (i - 1) * (cw + 4), y, q[2], function() fn(id) end, { w = cw, gold = id == on, tip = q[3] })
    end
    return y + fh(S) + 18
end
function W:para(s, x, y, w, c, f, max)
    local ls = wrap(s, w, f)
    for i = 1, math.min(#ls, max or 99) do
        self:txt(ls[i], x, y, c, f)
        y = y + fh(f or S) + 2
    end
    return y
end
-- a list that scrolls: draw(y) gives back the y where it ends
function W:scrolled(id, x, y, w, h, draw)
    local top = self.scroll[id] or 0
    self:wheel(x, y, w, h, function(del) self.scroll[id] = math.max(0, (self.scroll[id] or 0) + del * 60) end)
    self:setStencilRect(x, y, w, h)
    self.clip = { y = y, h = h }
    local ok, last = pcall(draw, y - top)
    self.clip = nil
    self:clearStencilRect()
    if not ok then error(last) end
    local all = last - (y - top)
    local most = math.max(0, all - h)
    if top > most then self.scroll[id] = most end
    if most > 0 then
        local bh = math.max(24, h * h / all)
        self:rect(x + w - 4, y, 4, h, 0.6, COL.gap)
        self:rect(x + w - 4, y + (h - bh) * math.min(1, top / most), 4, bh, 1, COL.line)
    end
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if sw ~= self.width or sh ~= self.height then self:setWidth(sw); self:setHeight(sh) end
    self:drawRect(0, 0, self.width, self.height, 1, COL.bg[1], COL.bg[2], COL.bg[3])
    -- the parts of the last frame stay; a page that does not use one hides it
    for _, k in ipairs(WIN.PARTS) do
        local c = self[k]
        if c then
            local show = c.used == true
            if c:isVisible() ~= show then c:setVisible(show) end
            c.used = false
        end
    end
end
function W:drawTop()
    local h = math.max(54, fh(M) + 26)
    self.topH = h
    self:rect(0, 0, self.width, h, 1, COL.dark)
    self:rect(0, h - 2, self.width, 2, 1, COL.gold)
    self:pic("logo", 12, (h - 42) / 2, 42, 42)
    local bh, lc = fh(S) + 14, T("IGUI_TWID_Close")
    local cw = tw(lc) + 34
    self:button(self.width - cw - 14, (h - bh) / 2, lc, K.closeWindow, { w = cw, h = bh, tip = T("IGUI_TWID_CloseTip") })
    local mine, theirs, text = {}, {}, 0
    for _, id in ipairs(WIN.TABS) do
        if not WIN.ADMIN[id] or C.admin() then
            local l = WIN.ADMIN[id] and theirs or mine
            l[#l + 1] = id
            text = text + tw(T("IGUI_TWID_Tab_" .. id))
        end
    end
    -- first the name of the mod goes, then the air, then the pictures, last the letters
    local n, iw, pad = #mine + #theirs, fh(S) + 6, 26
    local x, right = 62, self.width - cw - 26
    local gap = #theirs > 0 and 26 or 0
    local name = tw("THIS WORLD IS DIE", M) + 26
    local room = right - x - gap
    if text + n * (iw + pad) + name <= room then
        self:txt("THIS WORLD IS DIE", x, (h - fh(M)) / 2, COL.text, M)
        x, room = x + name, room - name
    end
    if text + n * (iw + pad) > room then pad = 14 end
    if text + n * (iw + pad) > room then iw, pad = 0, 22 end
    if text + n * pad > room then pad = 12 end
    local most = text + n * (iw + pad) > room and room / n or 999
    local function width(id) return math.min(tw(T("IGUI_TWID_Tab_" .. id)) + iw + pad, most) end
    local function tab(id, tx)
        local w = width(id)
        local sel, over = self.tab == id, self:over(tx, 0, w, h)
        local c = sel and COL.gold or (over and COL.text or COL.dim)
        if sel then self:rect(tx, 0, w, h - 2, 1, COL.panel) elseif over then self:rect(tx, 0, w, h - 2, 0.5, COL.panel) end
        if iw > 0 then self:pic("tab_" .. id, tx + pad / 2, (h - fh(S)) / 2, fh(S), fh(S), 1, c) end
        self:txt(fit(T("IGUI_TWID_Tab_" .. id), w - iw - pad + 1), tx + pad / 2 + iw, (h - fh(S)) / 2, c)
        if sel then self:rect(tx, h - 5, w, 3, 1, COL.gold) end
        if id == "party" and C.st and #C.st.invites > 0 then self:rect(tx + w - 9, 9, 7, 7, 1, COL.bad) end
        if id == "missions" and C.st and C.st.mis then
            local done = false
            for _, m in ipairs(C.st.mis.active) do if m.done then done = true end end
            if done then self:rect(tx + w - 9, 9, 7, 7, 1, COL.good) end
        end
        self:hit(tx, 0, w, h, function() self:setTab(id) end)
        return tx + w
    end
    for _, id in ipairs(mine) do x = tab(id, x) end
    if #theirs > 0 then
        local all = 0
        for _, id in ipairs(theirs) do all = all + width(id) end
        x = right - all
        self:rect(x - 13, 14, 1, h - 30, 1, COL.line)
        for _, id in ipairs(theirs) do x = tab(id, x) end
    end
end
function W:drawTip()
    local tip
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if self:over(h.x, h.y, h.w, h.h) then
            tip = h.tip
            if tip or h.solid then break end
        end
    end
    if not tip or tip == "" then return end
    local ls = wrap(tip, 360, S)
    local w, lh = 0, fh(S) + 2
    for _, l in ipairs(ls) do w = math.max(w, tw(l)) end
    w = w + 18
    local h = #ls * lh + 12
    local x, y = self.mx + 18, self.my + 18
    if x + w > self.width - 6 then x = self.mx - w - 8 end
    if y + h > self.height - 6 then y = self.my - h - 8 end
    x, y = math.max(4, x), math.max(4, y)
    self:rect(x, y, w, h, 0.98, COL.dark)
    self:frame(x, y, w, h, 1, COL.gold)
    for i, l in ipairs(ls) do self:txt(l, x + 9, y + 6 + (i - 1) * lh, i == 1 and COL.gold or COL.text) end
end
function W:drawMessage()
    local m = C.message
    if not m or K.nowMs() - m.at > 5000 then return end
    local s = fit(m.text, self.width * 0.7)
    local w, h = tw(s) + 40, fh(S) + 16
    local x, y = (self.width - w) / 2, self.height - h - 14
    self:rect(x, y, w, h, 0.97, COL.dark)
    self:frame(x, y, w, h, 1, m.bad and COL.bad or COL.good)
    self:txtC(s, x + w / 2, y + 8, m.bad and COL.bad or COL.good)
end
function W:drawAll()
    self.hits, self.wheels, self.clip = {}, {}, nil
    self.mx, self.my = self:getMouseX(), self:getMouseY()
    self:part("top", self.drawTop)
    local x, y = 14, self.topH + 12
    local w, h = self.width - 28, self.height - y - 14
    local page = self["page_" .. self.tab]
    if not C.st then self:txtC(T("IGUI_TWID_Wait"), self.width / 2, self.height / 2, COL.dim, M)
    elseif page then self:part(self.tab, page, x, y, w, h) end
    self:drawMessage()
    self:drawTip()
end
-- one part of a page: when it fails the others still work and the screen
-- says so; tried again after a new state (the game prints every error, a
-- caught one too)
function W:part(name, fn, ...)
    local now = tostring(self.tab) .. ":" .. tostring(C.gen)
    self.broken = self.broken or {}
    if self.broken[name] == now then self.failed = name; return false end
    local ok, err = pcall(fn, self, ...)
    if ok then return true end
    self.broken[name], self.failed, self.clip = now, name, nil
    pcall(self.clearStencilRect, self)
    K.logOnce("draw:" .. name, "Window", "DRAW ERROR in %s: %s", name, tostring(err))
    return false
end
function W:render()
    self.failed = nil
    self:part("window", self.drawAll)
    if self.failed then pcall(self.txt, self, T("IGUI_TWID_DrawError", self.failed), 16, self.height - fh(S) - 8, COL.bad) end
end
if Events and Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then K.closeWindow() end end) end

return WIN
