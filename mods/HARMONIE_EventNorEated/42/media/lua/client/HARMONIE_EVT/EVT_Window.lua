--============================================================================
-- HARMONIE - Event Nor Eated 1.0.0: the event window (client)
--
-- One window for every event, in the event's own colours (def.theme --
-- Christmas: pine green, holly red, gold, falling snow). Tabs:
--   goals    the object as it looks now, overall progress, one row per goal
--            (progress bar, what you carry, Give 1 / Give all -- the server
--            takes the items and checks everything again)
--   helpers  who brought how much, the last gifts
--   guide    how the event works, what each goal needs, zombie drop chances
--   admin    (admins) every placed object: reset, remove, finish a goal,
--            set a count, change the look variant
-- What you carry is counted on open, on Refresh and after each answer of
-- the server (lists refresh by a button -- owner's rule), not every frame.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_EVT/EVT_Core"
require "HARMONIE_EVT/EVT_Client"
local E = HARMONIE_EVT
local C = E.Client
local call = E.call
local W = ISPanel:derive("HARMONIE_EVT_Window")
E.Window = E.Window or {}
local WIN = E.Window
WIN.TABS = { "mygift", "swap", "goals", "skins", "helpers", "guide", "admin", "gifts" }
WIN.ADMIN_TABS = { admin = true, gifts = true }   -- 1.6.0: gifts = EVT_WindowGifts.lua
WIN.class = W
-- 1.7.0: a tab may need another mod (mygift = Life With Style)
function WIN.tabOn(id) return (id ~= "mygift" and id ~= "swap") or (E.giftsOn ~= nil and E.giftsOn()) end
-- 1.8.0 (owner): the window opens on "Open gifts"; the tree without that mod
function WIN.firstTab() return WIN.tabOn("mygift") and "mygift" or "goals" end
local WW, WH = 1120, 580
local HEAD, TABH = 34, 30
local DEFAULT_THEME = {
    bg = { 0.06, 0.07, 0.08 }, head = { 0.20, 0.22, 0.26 }, card = { 0.11, 0.12, 0.14 }, line = { 0.55, 0.55, 0.60 },
    accent = { 0.95, 0.85, 0.50 }, accent2 = { 0.85, 0.40, 0.35 }, text = { 0.95, 0.95, 0.95 }, dim = { 0.65, 0.65, 0.68 },
    good = { 0.50, 0.90, 0.50 }, bad = { 1.0, 0.45, 0.40 }, bar = { 0.80, 0.60, 0.20 }, barBg = { 0.03, 0.03, 0.04 },
}
local function T(k, ...) return E.T(k, ...) end
local function fh(f) return getTextManager():getFontHeight(f or UIFont.Small) end
local function tw(s, f) return getTextManager():MeasureStringX(f or UIFont.Small, tostring(s)) end
-- cut to a width; a Thai letter is one Java char in game (no byte cut)
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    while #s > 1 and tw(s .. "..", f) > w do s = s:sub(1, #s - 1) end
    return s .. ".."
end
local texCache = {}
local function tex(path)
    if not path then return nil end
    if texCache[path] == nil then
        local ok, t = pcall(getTexture, path)
        texCache[path] = (ok and t) or false
    end
    return texCache[path] or nil
end
local function itemTex(ft)
    local key = "item:" .. tostring(ft)
    if texCache[key] ~= nil then return texCache[key] or nil end
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    local t
    if sc then
        local icon = call(sc, "getIcon")
        if icon then t = tex("Item_" .. tostring(icon)) end
        if not t then t = call(sc, "getNormalTexture") end
    end
    texCache[key] = t or false
    return t
end
local function itemName(ft)
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    return sc and tostring(call(sc, "getDisplayName") or ft) or tostring(ft)
end
WIN.itemName = itemName
WIN.itemTex = itemTex

-- ------------------------------------------------------------------ open / close
function WIN.open(player, instId, tab)
    player = player or (getSpecificPlayer and getSpecificPlayer(0))
    if not E.visibleTo(player) then
        E.log("Window", "not opened: the events are hidden from players (sandbox PublicEvent off)")
        return nil
    end
    local w = WIN.instance
    if not w then
        local ww = math.max(860, math.min(WW, getCore():getScreenWidth() - 20))
        local x = math.max(0, math.floor((getCore():getScreenWidth() - ww) / 2))
        local y = math.floor((getCore():getScreenHeight() - WH) / 2)
        w = W:new(x, y, ww, WH, player)
        w:initialise()
        w:addToUIManager()
        WIN.instance = w
    end
    w.player = player or w.player
    if instId then w.instId = tostring(instId) end
    if tab then w:setTab(tab) end
    w:setVisible(true)
    w:bringToTop()
    C.ask(player, "window opened")
    w:lookAgain("open")
    E.log("Window", "opened (object %s, tab %s)", tostring(w.instId), tostring(w.tab))
    return w
end
E.openWindow = WIN.open
function WIN.close()
    local w = WIN.instance
    if not w then return end
    w:setVisible(false)
    w:removeFromUIManager()
    WIN.instance = nil
    E.log("Window", "closed")
end
function W:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.tab = WIN.firstTab()
    o.scroll = {}
    o.hits = {}
    o.counts = {}
    o.moveWithMouse = true
    o.background = false
    o.adminSel = nil
    o.snow = {}
    for i = 1, 46 do o.snow[i] = { x = ZombRand(1000) / 1000, s = 0.25 + ZombRand(100) / 140, r = 1 + ZombRand(3), p = ZombRand(1000) / 1000 } end
    return o
end
function W:setTab(id)
    for _, t in ipairs(WIN.TABS) do
        if t == id then
            if not WIN.tabOn(id) then return end
            if WIN.ADMIN_TABS[id] and not E.isAdmin(self.player) then return end
            self.tab = id
            E.log("Window", "tab %s", id)
            return
        end
    end
end

-- the instance shown: the chosen one, else the nearest one
function W:inst()
    local inst = self.instId and C.insts[self.instId]
    if not inst and self.player then
        inst = C.nearest(self.player)
        if inst then self.instId = tostring(inst.id) end
    end
    return inst
end
function W:theme()
    local inst = self:inst()
    local def = inst and E.def(inst.ev) or E.list()[1]
    return def and def.theme or DEFAULT_THEME, def
end
-- what the player carries for each goal (Refresh rule: open, Refresh, answers)
function W:lookAgain(why)
    self.counts = {}
    local inst = self:inst()
    local def = inst and E.def(inst.ev)
    if def and self.player then
        for _, g in ipairs(def.goals) do
            local n, kept, other = E.countFree(self.player, g.items)
            self.counts[g.id] = { n = n, kept = kept, other = other }
        end
    end
    if self.swapLook then self:swapLook() end
    self.lookGen = C.gen
end
function W:onData(why) self:lookAgain(why) end

-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, f or UIFont.Small) end
function W:txtC(s, x, y, c, f) self:drawTextCentre(tostring(s), x, y, c[1], c[2], c[3], 1, f or UIFont.Small) end
function W:txtR(s, x, y, c, f) self:drawTextRight(tostring(s), x, y, c[1], c[2], c[3], 1, f or UIFont.Small) end
function W:hit(x, y, w, h, fn, tip) self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip } end
function W:over(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end
function W:button(x, y, label, fn, enabled, tip, wide)
    local th = self.th
    local w = wide or (tw(label) + 22)
    local h = fh() + 10
    local on = enabled ~= false
    local over = on and self:over(x, y, w, h)
    self:rect(x, y, w, h, on and (over and 0.98 or 0.85) or 0.35, on and th.head or th.card)
    self:frame(x, y, w, h, on and 1 or 0.4, th.accent)
    self:txtC(label, x + w / 2, y + 5, on and th.text or th.dim)
    if on then self:hit(x, y, w, h, fn, tip) elseif tip then self:hit(x, y, w, h, nil, tip) end
    return w, h
end
function W:chip(x, y, label, sel, fn, tip, colour)
    local th = self.th
    local w, h = tw(label) + 16, fh() + 6
    self:rect(x, y, w, h, sel and 0.95 or 0.55, sel and th.head or th.card)
    self:frame(x, y, w, h, sel and 1 or 0.6, colour or (sel and th.accent or th.line))
    self:txtC(label, x + w / 2, y + 3, colour or (sel and th.text or th.dim))
    self:hit(x, y, w, h, fn, tip)
    return w
end
function W:card(x, y, w, h, title)
    local th = self.th
    self:rect(x, y, w, h, 0.92, th.card)
    self:frame(x, y, w, h, 0.8, th.line)
    if title then
        self:txt(fit(title, w - 14), x + 7, y + 5, th.accent)
        self:rect(x + 6, y + fh() + 8, w - 12, 1, 0.5, th.line)
        return y + fh() + 13
    end
    return y + 6
end
function W:bar(x, y, w, h, frac, label)
    local th = self.th
    frac = math.max(0, math.min(1, frac or 0))
    self:rect(x, y, w, h, 0.95, th.barBg)
    if frac > 0 then
        self:rect(x + 1, y + 1, math.max(1, (w - 2) * frac), h - 2, 0.95, frac >= 1 and th.good or th.bar)
        -- a candy-cane stripe on the filled part
        local step = 10
        local fx = x + 1 + (w - 2) * frac
        local sx = x + 1
        while sx < fx - 3 do
            self:rect(sx, y + 1, 3, h - 2, 0.18, th.text)
            sx = sx + step
        end
    end
    self:frame(x, y, w, h, 0.9, th.line)
    if label then self:txtC(label, x + w / 2, y + math.floor((h - fh()) / 2), th.text) end
end
function W:wrap(s, x, y, w, c, maxY)
    local lh = fh()
    for para in (tostring(s) .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in para:gmatch("%S+") do
            local test = line == "" and word or (line .. " " .. word)
            if tw(test) > w and line ~= "" then
                if not maxY or y < maxY then self:txt(line, x, y, c) end
                y = y + lh
                line = word
            else line = test end
        end
        if line ~= "" then
            if not maxY or y < maxY then self:txt(line, x, y, c) end
            y = y + lh
        end
    end
    return y
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    self.hits = {}
    self.tip = nil
    local th, def = self:theme()
    self.th = th
    self:rect(0, 0, self.width, self.height, 0.97, th.bg)
    -- falling snow (theme.snow)
    if th.snow then
        local t = (E.nowMs() % 600000) / 1000
        for _, f in ipairs(self.snow) do
            local yy = ((f.p + t * f.s * 0.06) % 1) * (self.height - HEAD) + HEAD
            local xx = (f.x * self.width + math.sin(t * f.s + f.p * 6) * 8) % self.width
            self:rect(xx, yy, f.r, f.r, 0.35, th.text)
        end
    end
    self:frame(0, 0, self.width, self.height, 1, th.line)
    self:rect(1, 1, self.width - 2, HEAD, 0.97, th.head)
    self:rect(1, HEAD, self.width - 2, 2, 0.9, th.accent)
    local title = def and T(def.name) or T("IGUI_EVT_Title")
    self:txt(title, 14, 7, th.text, UIFont.Medium)
    local sub = T("IGUI_EVT_ModName")
    self:txt(sub, 24 + tw(title, UIFont.Medium), 11, th.accent)
    self:button(self.width - 132, 5, T("IGUI_EVT_Refresh"), function(win)
        C.ask(win.player, "Refresh")
        win:lookAgain("Refresh")
        if win.tab == "gifts" and win.giftAsk then win:giftAsk("Refresh") end
    end, true, T("IGUI_EVT_RefreshTip"), 92)
    self:button(self.width - 32, 5, "X", function() WIN.close() end, true, nil, 24)
    -- tabs
    local x = 10
    local y = HEAD + 6
    for _, id in ipairs(WIN.TABS) do
        if WIN.tabOn(id) and (not WIN.ADMIN_TABS[id] or E.isAdmin(self.player)) then
            local label = T("IGUI_EVT_Tab_" .. id)
            local icon = tex("media/textures/HARMONIE_EVT_UI/tab_" .. id .. ".png")
            local w = tw(label) + 24 + (icon and 22 or 0)
            local sel = self.tab == id
            local over = self:over(x, y, w, TABH - 4)
            self:rect(x, y, w, TABH - 4, sel and 0.98 or (over and 0.8 or 0.6), sel and th.head or th.card)
            self:frame(x, y, w, TABH - 4, sel and 1 or 0.6, sel and th.accent or th.line)
            local tx = x + 12
            if icon then self:drawTextureScaled(icon, x + 7, y + 3, 18, 18, 1, 1, 1, 1); tx = tx + 20 end
            self:txt(label, tx, y + 5, sel and th.text or th.dim)
            self:hit(x, y, w, TABH - 4, function(win) win:setTab(id) end, T("IGUI_EVT_TabTip_" .. id))
            x = x + w + 6
        end
    end
    -- test mode (sandbox PublicEvent off): say so on every tab
    if not E.public() then
        local label = T("IGUI_EVT_TestMode")
        local lw = math.min(self.width - x - 16, tw(label) + 16)
        if lw > 60 then
            local lx = self.width - lw - 10
            self:rect(lx, y, lw, TABH - 4, 0.9, th.head)
            self:frame(lx, y, lw, TABH - 4, 1, th.bad)
            self:txt(fit(label, lw - 12), lx + 8, y + 5, th.bad)
            self:hit(lx, y, lw, TABH - 4, nil, T("IGUI_EVT_TestModeTip"))
        end
    end
end
-- the event's picture (def.banner), as wide as w, at most maxH high; returns the height used
function W:banner(def, x, y, w, maxH)
    local pic = def and def.banner and tex(def.banner)
    if not pic then return 0 end
    local tW, tH = pic:getWidth(), pic:getHeight()
    local h = math.min(maxH, w * tH / math.max(1, tW))
    local dw = h * tW / math.max(1, tH)
    self:drawTextureScaled(pic, x + (w - dw) / 2, y, dw, h, 1, 1, 1, 1)
    self:frame(x + (w - dw) / 2, y, dw, h, 0.9, self.th.line)
    return h
end

function W:render()
    if C.gen ~= self.lookGen then self:lookAgain("changed") end
    local x, y = 10, HEAD + TABH + 10
    local w, h = self.width - 20, self.height - y - 10
    local th = self.th
    local ok, err = pcall(function()
        if self.tab == "goals" then self:renderGoals(x, y, w, h)
        elseif self.tab == "helpers" then self:renderHelpers(x, y, w, h)
        elseif self.tab == "skins" then self:renderSkins(x, y, w, h)
        elseif self.tab == "guide" then self:renderGuide(x, y, w, h)
        elseif self.tab == "admin" then self:renderAdmin(x, y, w, h)
        elseif self.tab == "gifts" and self.renderGifts then self:renderGifts(x, y, w, h)
        elseif self.tab == "swap" and self.renderSwap then self:renderSwap(x, y, w, h)
        elseif self.tab == "mygift" and self.renderMyGift then self:renderMyGift(x, y, w, h) end
    end)
    if not ok then E.logOnce("draw:" .. tostring(self.tab), "Window", "draw error on %s: %s", tostring(self.tab), tostring(err)) end
    -- a note from the last answer, 5 s
    if self.note and E.nowMs() - (self.note.at or 0) < 5000 then
        local s = self.note.text
        local nw = math.min(self.width - 40, tw(s) + 24)
        local nx = (self.width - nw) / 2
        self:rect(nx, self.height - 40, nw, fh() + 12, 0.96, th.bg)
        self:frame(nx, self.height - 40, nw, fh() + 12, 1, self.note.bad and th.bad or th.good)
        self:txtC(fit(s, nw - 12), self.width / 2, self.height - 34, self.note.bad and th.bad or th.good)
    end
    -- hover text
    for _, hh in ipairs(self.hits) do
        if hh.tip and self:over(hh.x, hh.y, hh.w, hh.h) then self.tip = hh.tip end
    end
    if self.tip then
        local mx, my = self:getMouseX(), self:getMouseY()
        local tWide = math.min(340, tw(self.tip) + 18)
        local lines = 1 + math.floor(tw(self.tip) / 310)
        local bx = math.min(mx + 14, self.width - tWide - 4)
        local by = math.min(my + 18, self.height - lines * fh() - 16)
        self:rect(bx, by, tWide, lines * fh() + 12, 0.97, th.bg)
        self:frame(bx, by, tWide, lines * fh() + 12, 1, th.accent)
        self:wrap(self.tip, bx + 9, by + 6, tWide - 18, th.text)
    end
end

function W:onMouseDown(x, y)
    for i = #self.hits, 1, -1 do
        local hh = self.hits[i]
        if x >= hh.x and x < hh.x + hh.w and y >= hh.y and y < hh.y + hh.h then
            if hh.fn then
                local ok, err = pcall(hh.fn, self)
                if not ok then E.log("Window", "click failed: %s", tostring(err)) end
            end
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end
function W:onMouseWheel(del)
    local key = self.tab
    self.scroll[key] = math.max(0, (self.scroll[key] or 0) + del * 36)
    return true
end

-- ------------------------------------------------------------------ goals tab
local function stateText(st) return T("IGUI_EVT_State_" .. st) end
function W:noObject(x, y, w, h)
    local th = self.th
    local bh = self:banner(E.list()[1], x, y, w, math.floor(h * 0.62))
    if bh > 0 then y = y + bh + 8; h = h - bh - 8 end
    local yy = self:card(x, y, w, h, T("IGUI_EVT_NoObjectTitle"))
    yy = self:wrap(T("IGUI_EVT_NoObject"), x + 12, yy + 4, w - 24, th.text)
    if E.isAdmin(self.player) then self:wrap(T("IGUI_EVT_NoObjectAdmin"), x + 12, yy + 8, w - 24, th.accent) end
end
function W:renderGoals(x, y, w, h)
    local th = self.th
    local inst = self:inst()
    local def = inst and E.def(inst.ev)
    if not inst or not def then return self:noObject(x, y, w, h) end
    -- pixel strip over the tab (def.header)
    local hp = def.header and tex(def.header)
    if hp then
        local hh = math.min(56, math.floor(w * hp:getHeight() / math.max(1, hp:getWidth())))
        self:drawTextureScaled(hp, x, y, w, hh, 1, 1, 1, 1)
        y = y + hh + 6; h = h - hh - 6
    end
    -- left: the object as it looks now
    local lw = 270
    local yy = self:card(x, y, lw, h, T(def.objectName or def.name))
    local sprite = E.look(def, inst)
    local pic = sprite and tex(sprite)
    local ph = h - 150
    if pic then
        local tW, tH = pic:getWidth(), pic:getHeight()
        local s = math.min((lw - 20) / math.max(1, tW), ph / math.max(1, tH))
        local dw, dh = tW * s, tH * s
        self:drawTextureScaled(pic, x + (lw - dw) / 2, yy + (ph - dh) / 2, dw, dh, 1, 1, 1, 1)
    else
        self:txtC(T("IGUI_EVT_NoPicture"), x + lw / 2, yy + ph / 2, th.dim)
    end
    -- every goal done: the pixel "COMPLETE!" ribbon over the tree's feet
    local cp = def.complete and E.allDone(def, inst) and tex(def.complete)
    if cp then
        local cw = lw - 30
        local chh = cw * cp:getHeight() / math.max(1, cp:getWidth())
        self:drawTextureScaled(cp, x + 15, yy + ph - chh, cw, chh, 1, 1, 1, 1)
    end
    local by = yy + ph + 4
    local have, want = E.progress(def, inst)
    self:bar(x + 10, by, lw - 20, 20, want > 0 and have / want or 0, T("IGUI_EVT_Total", tostring(have), tostring(want)))
    by = by + 26
    local done = E.allDone(def, inst)
    self:txtC(done and T("IGUI_EVT_Complete") or T("IGUI_EVT_InProgress"), x + lw / 2, by, done and th.good or th.accent)
    by = by + fh() + 4
    local vname = tostring(inst.variant)
    for _, v in ipairs(def.variants) do if v.id == inst.variant then vname = T(v.name) end end
    self:txtC(fit(vname, lw - 16), x + lw / 2, by, th.dim)
    by = by + fh() + 2
    self:txtC(fit(T("IGUI_EVT_Where", tostring(inst.x), tostring(inst.y), tostring(inst.z)), lw - 16), x + lw / 2, by, th.dim)

    -- right: one row per goal
    local rx, rw = x + lw + 10, w - lw - 10
    local ry = self:card(rx, y, rw, h, T("IGUI_EVT_GoalsTitle"))
    local range = math.floor(E.svNum("GiveRange", 1, 30))
    local close = self.player and E.near(self.player, inst.x, inst.y, inst.z, range)
    if not close then
        ry = self:wrap(T("IGUI_EVT_WalkCloser", tostring(range)), rx + 12, ry, rw - 24, th.bad)
        ry = ry + 2
    end
    local rowH = 74
    local sc = self.scroll.goals or 0
    local maxSc = math.max(0, #def.goals * (rowH + 6) - (y + h - ry - 6))
    if sc > maxSc then sc = maxSc; self.scroll.goals = sc end
    self:setStencilRect(rx + 1, ry, rw - 2, y + h - ry - 2)
    local gy = ry - sc
    for _, g in ipairs(def.goals) do
        if gy + rowH > ry - 2 and gy < y + h then self:goalRow(def, inst, g, rx + 8, gy, rw - 16, rowH, close) end
        gy = gy + rowH + 6
    end
    self:clearStencilRect()
end
function W:goalRow(def, inst, g, x, y, w, h, close)
    local th = self.th
    local st = E.goalState(def, inst, g)
    local need, given = E.need(def, g), math.min(E.need(def, g), E.given(inst, g))
    self:rect(x, y, w, h, 0.6, th.bg)
    self:frame(x, y, w, h, 0.8, st == "done" and th.good or (st == "locked" and th.line or th.accent))
    local icon = itemTex(g.items[1])
    if icon then self:drawTextureScaled(icon, x + 8, y + 8, 40, 40, st == "locked" and 0.45 or 1, 1, 1, 1) end
    local tx = x + 58
    self:txt(fit(T(g.name), w - 260), tx, y + 6, st == "locked" and th.dim or th.text, UIFont.Medium)
    -- 1.4.2 (owner: "say what it is for while doing it, short"): why bring these
    self:hit(tx, y + 6, math.min(w - 260, tw(T(g.name), UIFont.Medium)), fh(UIFont.Medium), nil, T("IGUI_EVT_GoalWhy", tostring(need)))
    local names = {}
    for _, t in ipairs(g.items) do names[#names + 1] = itemName(t) end
    self:txt(fit(table.concat(names, " / "), w - 260), tx, y + 8 + fh(UIFont.Medium), th.dim)
    self:bar(tx, y + h - 22, w - 250, 16, given / need, tostring(given) .. " / " .. tostring(need))
    -- state chip + buttons on the right
    local bx = x + w - 182
    local col = st == "done" and th.good or (st == "locked" and th.dim or th.accent)
    local chipTip = st == "locked" and T("IGUI_EVT_LockedTip", T(def.goalById[g.after].name)) or T("IGUI_EVT_StateTip_" .. st)
    self:chip(bx, y + 6, stateText(st), st ~= "locked", nil, chipTip, col)
    if st == "done" then return end
    local c = self.counts[g.id] or { n = 0, kept = 0 }
    local haveTxt = T("IGUI_EVT_YouHave", tostring(c.n))
    self:txt(haveTxt, bx, y + 10 + fh(), c.n > 0 and th.text or th.dim)
    if c.kept > 0 or (c.other or 0) > 0 then
        local tips = {}
        if c.kept > 0 then tips[#tips + 1] = T("IGUI_EVT_KeptTip", tostring(c.kept)) end
        if (c.other or 0) > 0 then tips[#tips + 1] = T("IGUI_EVT_NotEventTip", tostring(c.other)) end
        self:hit(bx, y + 10 + fh(), tw(haveTxt), fh(), nil, table.concat(tips, " "))
    end
    local why
    if st == "locked" then why = T("IGUI_EVT_LockedTip", T(def.goalById[g.after].name))
    elseif not close then why = T("IGUI_EVT_WalkCloser", tostring(math.floor(E.svNum("GiveRange", 1, 30))))
    elseif c.n <= 0 then why = T("IGUI_EVT_NoneCarried") end
    local can = why == nil
    local left = E.left(def, inst, g)
    local function give(n)
        return function(win)
            E.log("Window", "give %d for goal %s of object %s", n, g.id, tostring(inst.id))
            E.toServer(win.player, "give", { id = inst.id, goal = g.id, n = n })
        end
    end
    local bw = self:button(bx, y + h - 28, T("IGUI_EVT_Give1"), give(1), can, why or T("IGUI_EVT_Give1Tip"), 64)
    self:button(bx + bw + 6, y + h - 28, T("IGUI_EVT_GiveAll"), give(math.min(c.n, left)), can, why or T("IGUI_EVT_GiveAllTip", tostring(math.min(c.n, left))), 100)
end

-- ------------------------------------------------------------------ skins tab
-- every look of the tree's kind: unlocked ones can be shown (click), locked
-- ones say what they still need; Random picks one every few minutes
function W:skinName(def, key)
    local parts = {}
    for _, g in ipairs(E.skinNeeds(def, key)) do
        if g then parts[#parts + 1] = T(g.name) end
    end
    if #parts == 0 then return T("IGUI_EVT_SkinBare") end
    return table.concat(parts, " + ")
end
function W:renderSkins(x, y, w, h)
    local th = self.th
    local inst = self:inst()
    local def = inst and E.def(inst.ev)
    if not inst or not def then return self:noObject(x, y, w, h) end
    local skins = E.skins(def, inst)
    local open = #E.unlockedSkins(def, inst)
    local cur = E.currentKey(def, inst)
    local yy = self:card(x, y, w, h, T("IGUI_EVT_SkinsTitle", tostring(open), tostring(#skins)))
    -- random switch + who may change it
    local dice = tex("media/textures/HARMONIE_EVT_UI/dice.png")
    local rx = x + 12
    if dice then self:drawTextureScaled(dice, rx, yy, 24, 24, 1, 1, 1, 1); rx = rx + 30 end
    local label = inst.random and T("IGUI_EVT_RandomOnBtn", tostring(math.floor(E.svNum("SkinRandomMinutes", 1, 1440))))
        or T("IGUI_EVT_RandomOffBtn")
    local canChange = E.isAdmin(self.player) or E.on("PlayersChangeSkin")
    local why = not canChange and T("IGUI_EVT_Why_skinAdmin") or nil
    self:button(rx, yy, label, function(win)
        E.log("Window", "random skins %s for object %s", inst.random and "off" or "on", tostring(inst.id))
        E.toServer(win.player, "random", { id = inst.id, on = not inst.random })
    end, canChange, why or T("IGUI_EVT_RandomTip"))
    self:txt(fit(T("IGUI_EVT_SkinsHelp"), w - 320), rx + 230, yy + 5, th.dim)
    yy = yy + fh() + 18
    -- the grid
    local cw, chh = 128, 170
    local cols = math.max(1, math.floor((w - 16) / (cw + 8)))
    local sc = self.scroll.skins or 0
    local rows = math.ceil(#skins / cols)
    local maxSc = math.max(0, rows * (chh + 8) - (y + h - yy - 6))
    if sc > maxSc then sc = maxSc; self.scroll.skins = sc end
    self:setStencilRect(x + 1, yy, w - 2, y + h - yy - 2)
    local lock = tex("media/textures/HARMONIE_EVT_UI/lock.png")
    for i, sk in ipairs(skins) do
        local cx = x + 10 + ((i - 1) % cols) * (cw + 8)
        local cy = yy - sc + math.floor((i - 1) / cols) * (chh + 8)
        if cy + chh > yy - 2 and cy < y + h then
            local unlocked = E.skinUnlocked(def, inst, sk.key)
            local isCur = sk.key == cur
            self:rect(cx, cy, cw, chh, isCur and 0.95 or 0.7, isCur and th.head or th.bg)
            self:frame(cx, cy, cw, chh, 1, isCur and th.accent or (unlocked and th.good or th.line))
            local pic = sk.sprite and tex(sk.sprite)
            if pic then
                local tW, tH = pic:getWidth(), pic:getHeight()
                local s2 = math.min((cw - 16) / math.max(1, tW), (chh - 44) / math.max(1, tH))
                local dw, dh = tW * s2, tH * s2
                self:drawTextureScaled(pic, cx + (cw - dw) / 2, cy + 6 + (chh - 44 - dh) / 2, dw, dh, unlocked and 1 or 0.35, 1, 1, 1)
            end
            if not unlocked and lock then self:drawTextureScaled(lock, cx + cw - 30, cy + 6, 24, 24, 1, 1, 1, 1) end
            local name = self:skinName(def, sk.key)
            self:txtC(fit(name, cw - 8), cx + cw / 2, cy + chh - 34, unlocked and th.text or th.dim)
            self:txtC(isCur and T("IGUI_EVT_SkinNow") or (unlocked and T("IGUI_EVT_SkinOpen") or T("IGUI_EVT_SkinLocked")), cx + cw / 2, cy + chh - 18,
                isCur and th.accent or (unlocked and th.good or th.dim))
            local tip
            if unlocked then
                tip = name .. " -- " .. (isCur and T("IGUI_EVT_SkinNowTip") or T("IGUI_EVT_SkinPickTip"))
            else
                local miss = {}
                for _, g in ipairs(E.skinNeeds(def, sk.key)) do
                    if g and not E.isDone(inst, g) then miss[#miss + 1] = T(g.name) end
                end
                tip = name .. " -- " .. T("IGUI_EVT_SkinNeeds", table.concat(miss, ", "))
            end
            local key = sk.key
            self:hit(cx, cy, cw, chh, (unlocked and not isCur and canChange) and function(win)
                E.log("Window", "skin %s for object %s", key, tostring(inst.id))
                E.toServer(win.player, "skin", { id = inst.id, key = key })
            end or nil, tip)
        end
    end
    self:clearStencilRect()
end

-- ------------------------------------------------------------------ helpers tab
function W:renderHelpers(x, y, w, h)
    local th = self.th
    local inst = self:inst()
    local def = inst and E.def(inst.ev)
    if not inst or not def then return self:noObject(x, y, w, h) end
    local lw = math.floor(w * 0.58)
    local yy = self:card(x, y, lw, h, T("IGUI_EVT_HelpersTitle"))
    local rows = {}
    for u, n in pairs(inst.total or {}) do rows[#rows + 1] = { u = u, n = tonumber(n) or 0 } end
    table.sort(rows, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.u < b.u end)
    if #rows == 0 then self:wrap(T("IGUI_EVT_NoHelpers"), x + 12, yy + 4, lw - 24, th.dim) end
    local me = E.userOf(self.player)
    local sc = self.scroll.helpers or 0
    self:setStencilRect(x + 1, yy, lw - 2, y + h - yy - 2)
    local ry = yy - sc
    for i, r in ipairs(rows) do
        local col = r.u == me and th.accent or th.text
        local medal = i == 1 and th.accent or (i == 2 and th.text or (i == 3 and th.accent2 or th.dim))
        local rank = i <= 3 and tex("media/textures/HARMONIE_EVT_UI/rank_" .. i .. ".png")
        if rank then self:drawTextureScaled(rank, x + 10, ry, 28, 28, 1, 1, 1, 1)
        else self:txt("#" .. tostring(i), x + 12, ry, medal) end
        self:txt(fit(r.u, lw - 200), x + 50, ry, col)
        self:txtR(T("IGUI_EVT_Items", tostring(r.n)), x + lw - 12, ry, col)
        -- per goal under the name
        local parts = {}
        for _, g in ipairs(def.goals) do
            local n = inst.by and inst.by[r.u] and tonumber(inst.by[r.u][g.id]) or 0
            if n > 0 then parts[#parts + 1] = T(g.name) .. " " .. tostring(n) end
        end
        self:txt(fit(table.concat(parts, ", "), lw - 70), x + 50, ry + fh(), th.dim)
        ry = ry + fh() * 2 + 8
    end
    self:clearStencilRect()
    -- right: the last gifts
    local rx, rw = x + lw + 10, w - lw - 10
    local ry2 = self:card(rx, y, rw, h, T("IGUI_EVT_RecentTitle"))
    local rec = inst.recent or {}
    if #rec == 0 then self:txt(T("IGUI_EVT_NoHelpers"), rx + 12, ry2 + 4, th.dim) end
    for i = #rec, 1, -1 do
        local r = rec[i]
        local g = def.goalById[tostring(r.g)]
        if ry2 > y + h - fh() - 8 then break end
        self:txt(fit(T("IGUI_EVT_RecentLine", tostring(r.u), tostring(r.n), g and T(g.name) or tostring(r.g)), rw - 24), rx + 12, ry2, th.text)
        ry2 = ry2 + fh() + 4
    end
end

-- ------------------------------------------------------------------ guide tab
function W:renderGuide(x, y, w, h)
    local th = self.th
    local inst = self:inst()
    local def = inst and E.def(inst.ev) or E.list()[1]
    local lw = math.floor(w * 0.55)
    local yy = self:card(x, y, lw, h, T("IGUI_EVT_GuideTitle"))
    -- the event's picture on top of the guide (the whole picture, card wide)
    local bh = self:banner(def, x + 8, yy, lw - 16, math.floor(h * 0.48))
    if bh > 0 then yy = yy + bh + 8 end
    yy = self:wrap(T("IGUI_EVT_GuideBody", tostring(math.floor(E.svNum("GiveRange", 1, 30)))), x + 12, yy + 2, lw - 24, th.text, y + h - fh())
    if def then
        yy = yy + 6
        self:wrap(T(def.desc), x + 12, yy, lw - 24, th.accent, y + h - fh())
    end
    local rx, rw = x + lw + 10, w - lw - 10
    local ry = self:card(rx, y, rw, h, T("IGUI_EVT_GoalsAndDrops"))
    if not def then return end
    for _, g in ipairs(def.goals) do
        local icon = itemTex(g.items[1])
        if icon then self:drawTextureScaled(icon, rx + 10, ry, 20, 20, 1, 1, 1, 1) end
        local line = T("IGUI_EVT_GuideGoal", T(g.name), tostring(E.need(def, g)))
        if g.after then line = line .. " " .. T("IGUI_EVT_GuideAfter", T(def.goalById[g.after].name)) end
        ry = self:wrap(line, rx + 36, ry + 2, rw - 46, th.text) + 4
    end
    ry = ry + 6
    self:txt(T("IGUI_EVT_DropsTitle"), rx + 10, ry, th.accent)
    ry = ry + fh() + 4
    local onlyActive = E.on("DropsOnlyWhileActive")
    for _, d in ipairs(def.drops) do
        local pct = E.svNum(d.key, 0, 100)
        local icon = itemTex(d.item)
        if icon then self:drawTextureScaled(icon, rx + 10, ry, 18, 18, 1, 1, 1, 1) end
        -- the percent sign is added here, never inside a translation argument
        local pctText = string.format("%.2f", pct) .. "%"
        self:txt(fit(itemName(d.item), rw - 120), rx + 34, ry + 1, th.text)
        self:txtR(pctText, rx + rw - 12, ry + 1, pct > 0 and th.good or th.dim)
        ry = ry + 22
        if ry > y + h - fh() * 3 then break end
    end
    self:wrap(onlyActive and T("IGUI_EVT_DropsWhenActive") or T("IGUI_EVT_DropsAlways"), rx + 10, ry + 4, rw - 20, th.dim, y + h - 4)
end

-- ------------------------------------------------------------------ admin tab
-- 1.5.0: removed / reset objects, and those rebuilt from the server's log
function W:renderBin(x, y, w, h)
    local th = self.th
    local yy = self:card(x, y, w, h, T("IGUI_EVT_BinTitle"))
    local bh = fh() + 10
    self:button(x + 6, y + h - bh - 6, T("IGUI_EVT_BinReadLog"), function(win)
        E.log("Window", "read the restore file")
        E.toServer(win.player, "readLog", {})
    end, true, T("IGUI_EVT_BinReadLogTip"), w - 12)
    local bottom = y + h - bh - 12
    local bin = C.bin or {}
    if #bin == 0 then self:wrap(T("IGUI_EVT_BinEmpty"), x + 10, yy + 2, w - 20, th.dim, bottom); return end
    local rowH = fh() * 2 + bh + 14
    local fits = math.max(1, math.floor((bottom - yy) / rowH))
    local first = math.min(math.floor((self.scroll.admin or 0) / 36), math.max(0, #bin - fits))
    self.scroll.admin = first * 36
    local cur = self:inst()
    for i = first + 1, math.min(#bin, first + fits) do
        local e = bin[i]
        local def = E.def(e.ev)
        self:rect(x + 6, yy, w - 12, rowH - 4, 0.5, th.bg)
        self:frame(x + 6, yy, w - 12, rowH - 4, 0.5, th.line)
        local name = "#" .. tostring(e.id) .. " " .. (def and T(def.objectName or def.name) or tostring(e.ev))
        self:txt(fit(name .. " - " .. T("IGUI_EVT_BinWhy_" .. tostring(e.why), tostring(e.by)), w - 24), x + 12, yy + 3, th.text)
        self:txt(fit(T("IGUI_EVT_BinRow", tostring(e.have), tostring(e.want), tostring(e.helpers)), w - 24), x + 12, yy + 3 + fh(), th.dim)
        local tip = e.x and T("IGUI_EVT_BinPlaceTip", tostring(e.x), tostring(e.y), tostring(e.z)) or T("IGUI_EVT_Why_binNoPlace")
        if (tonumber(e.lost) or 0) > 0 then tip = tip .. " " .. T("IGUI_EVT_BinLostTip", tostring(e.lost)) end
        self:hit(x + 6, yy, w - 12, fh() * 2 + 6, nil, tip)
        local by, half = yy + fh() * 2 + 6, math.floor((w - 30) / 2)
        self:button(x + 12, by, T("IGUI_EVT_BinBack"), function(win)
            E.log("Window", "bring bin entry %s back", tostring(e.b))
            E.toServer(win.player, "restore", { b = e.b, mode = "back" })
        end, e.x ~= nil, e.x and T("IGUI_EVT_BinBackTip") or T("IGUI_EVT_Why_binNoPlace"), half)
        -- adding can not be undone: a second click within 4 s
        local ask = self.confirm and self.confirm.op == "merge" and self.confirm.id == e.b and E.nowMs() - self.confirm.at < 4000
        self:button(x + 18 + half, by, T(ask and "IGUI_EVT_BinSure" or "IGUI_EVT_BinMerge"), function(win)
            if ask then
                win.confirm = nil
                E.log("Window", "add bin entry %s to object %s", tostring(e.b), tostring(cur.id))
                E.toServer(win.player, "restore", { b = e.b, mode = "merge", id = cur.id })
            else
                win.confirm = { op = "merge", id = e.b, at = E.nowMs() }
            end
        end, cur ~= nil and cur.ev == e.ev, T("IGUI_EVT_BinMergeTip"), half)
        yy = yy + rowH
    end
end
function W:renderAdmin(x, y, w, h)
    local th = self.th
    if not E.isAdmin(self.player) then self.tab = "goals"; return end
    local lw = 270
    local lh = math.floor(h * 0.34)
    self:renderBin(x, y + lh + 8, lw, h - lh - 8)
    local yy = self:card(x, y, lw, lh, T("IGUI_EVT_AdminList"))
    local list = C.list()
    if #list == 0 then yy = self:wrap(T("IGUI_EVT_NoObjectAdmin"), x + 10, yy + 2, lw - 20, th.dim) end
    for _, inst in ipairs(list) do
        local def = E.def(inst.ev)
        local sel = self.instId == tostring(inst.id)
        local label = "#" .. tostring(inst.id) .. " " .. (def and T(def.objectName or def.name) or tostring(inst.ev))
        local rowH = fh() * 2 + 8
        self:rect(x + 6, yy, lw - 12, rowH, sel and 0.95 or 0.5, sel and th.head or th.bg)
        self:frame(x + 6, yy, lw - 12, rowH, sel and 1 or 0.5, sel and th.accent or th.line)
        self:txt(fit(label, lw - 24), x + 12, yy + 3, th.text)
        local have, want = 0, 0
        if def then have, want = E.progress(def, inst) end
        self:txt(fit(T("IGUI_EVT_AdminRow", tostring(inst.x), tostring(inst.y), tostring(inst.z), tostring(have), tostring(want)), lw - 24), x + 12, yy + 3 + fh(), th.dim)
        self:hit(x + 6, yy, lw - 12, rowH, function(win) win.instId = tostring(inst.id); win:lookAgain("admin pick") end, T("IGUI_EVT_AdminPickTip"))
        yy = yy + rowH + 4
        if yy > y + lh - rowH then break end
    end
    local rx, rw = x + lw + 10, w - lw - 10
    local ry = self:card(rx, y, rw, h, T("IGUI_EVT_AdminTitle"))
    local inst = self:inst()
    local def = inst and E.def(inst.ev)
    if not inst or not def then self:wrap(T("IGUI_EVT_NoObjectAdmin"), rx + 12, ry + 2, rw - 24, th.dim); return end
    local function op(args)
        return function(win)
            args.id = inst.id
            E.log("Window", "admin %s on object %s", tostring(args.op), tostring(inst.id))
            E.toServer(win.player, "admin", args)
        end
    end
    local bx = rx + 12
    -- reset / remove ask for a second click within 4 s
    local function twice(name)
        return function(win)
            local c = win.confirm
            if c and c.op == name and c.id == inst.id and E.nowMs() - c.at < 4000 then
                win.confirm = nil
                op({ op = name })(win)
            else
                win.confirm = { op = name, id = inst.id, at = E.nowMs() }
            end
        end
    end
    local bw = self:button(bx, ry, T("IGUI_EVT_AdminReset"), twice("reset"), true, T("IGUI_EVT_AdminResetTip"))
    bx = bx + bw + 8
    bw = self:button(bx, ry, T("IGUI_EVT_AdminRemove"), twice("remove"), true, T("IGUI_EVT_AdminRemoveTip"))
    bx = bx + bw + 8
    bw = self:button(bx, ry, T("IGUI_EVT_AdminFinishAll"), twice("finishAll"), not E.allDone(def, inst), T("IGUI_EVT_AdminFinishAllTip"))
    bx = bx + bw + 8
    if self.confirm and self.confirm.op ~= "merge" and E.nowMs() - self.confirm.at < 4000 then
        self:txt(T("IGUI_EVT_AdminConfirm"), bx, ry + 5, th.bad)
    end
    ry = ry + fh() + 18
    -- the look variant
    self:txt(T("IGUI_EVT_AdminVariant"), rx + 12, ry, th.accent)
    ry = ry + fh() + 4
    local cx = rx + 12
    for _, v in ipairs(def.variants) do
        local label = T(v.name)
        if cx + tw(label) + 16 > rx + rw - 10 then cx = rx + 12; ry = ry + fh() + 10 end
        cx = cx + self:chip(cx, ry, label, inst.variant == v.id, op({ op = "variant", variant = v.id }), T("IGUI_EVT_AdminVariantTip")) + 6
    end
    ry = ry + fh() + 16
    -- each goal: count -5 -1 +1 +5, finish
    self:txt(T("IGUI_EVT_AdminGoals"), rx + 12, ry, th.accent)
    ry = ry + fh() + 6
    for _, g in ipairs(def.goals) do
        local n = E.given(inst, g)
        local need = E.need(def, g)
        self:txt(fit(T(g.name), 170), rx + 12, ry + 5, th.text)
        self:txt(tostring(n) .. " / " .. tostring(need), rx + 190, ry + 5, E.isDone(inst, g) and th.good or th.dim)
        local gx = rx + 270
        for _, d in ipairs({ -5, -1, 1, 5 }) do
            local label = (d > 0 and "+" or "") .. tostring(d)
            gx = gx + self:button(gx, ry, label, op({ op = "set", goal = g.id, n = math.max(0, n + d) }), true, T("IGUI_EVT_AdminSetTip"), 36) + 4
        end
        self:button(gx + 6, ry, T("IGUI_EVT_AdminFinish"), op({ op = "finish", goal = g.id }), not E.isDone(inst, g), T("IGUI_EVT_AdminFinishTip"))
        ry = ry + fh() + 16
        if ry > y + h - fh() * 2 then break end
    end
    self:wrap(T("IGUI_EVT_AdminPlaceHint"), rx + 12, ry + 4, rw - 24, th.dim, y + h - 4)
end

return WIN
