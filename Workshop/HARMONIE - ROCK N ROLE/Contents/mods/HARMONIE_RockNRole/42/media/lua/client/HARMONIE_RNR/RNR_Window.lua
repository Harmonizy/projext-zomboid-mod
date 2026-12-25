--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the full screen window (client)
--
-- Tabs: tree (RNR_Tree.lua), active, char, guide, debug (RNR_Tabs.lua).
-- Closed with the button or ESC. Everything shown comes from C.st, the last
-- state of the server: asked for on open, with Refresh, and after a press.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_RNR/RNR_Client"
local K = HARMONIE_RNR
local C = K.Client
local call = K.call
local W = ISPanel:derive("HARMONIE_RNR_Window")
K.Window = K.Window or {}
local WIN = K.Window
WIN.Class = W
WIN.TABS = { "tree", "active", "char", "trade", "guide", "balance", "debug" }
-- pages that are not there now
WIN.HIDDEN = { trade = function() return not K.exchangeOn() end }
function WIN.shows(id) return not (WIN.ADMIN[id] and not C.admin()) and not (WIN.HIDDEN[id] and WIN.HIDDEN[id]()) end
WIN.ADMIN = { balance = true, debug = true }       -- pages only an admin sees
local T = K.T
local function LOG(fmt, ...) K.log("Window", fmt, ...) end

-- the owner's palette
local COL = {
    bg = { 0.051, 0.071, 0.106 }, panel = { 0.082, 0.110, 0.157 }, gap = { 0.137, 0.176, 0.239 }, line = { 0.224, 0.275, 0.357 },
    text = { 0.949, 0.957, 0.973 }, dim = { 0.608, 0.667, 0.753 }, sub = { 0.48, 0.55, 0.66 }, gold = { 0.988, 0.749, 0.341 }, good = { 0.45, 0.85, 0.50 },
    bad = { 1.0, 0.47, 0.42 }, white = { 1, 1, 1 }, extra = { 0.45, 0.78, 1.0 }, dark = { 0.03, 0.04, 0.06 }, badge = { 0.93, 0.18, 0.18 },
}
WIN.COL = COL
local S, M, L = UIFont.Small, UIFont.Medium, UIFont.Large
WIN.S, WIN.M, WIN.L = S, M, L
local function fh(f) return getTextManager():getFontHeight(f or S) end
local function tw(s, f) return getTextManager():MeasureStringX(f or S, tostring(s)) end
WIN.fh, WIN.tw = fh, tw

-- whole characters; in the game a Thai letter is one char with its code
-- point, plain Lua (tests) sees UTF-8 bytes -- both are read. Thai vowel and
-- tone marks stay on their letter, a leading vowel goes with the next one.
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
        if textN > 1500 then textCache, textN = {}, 0 end
        v = make()
        textCache[key] = v
    end
    return v
end
-- cut to a width
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    return cached("f" .. math.floor(w) .. tostring(f) .. s, function()
        local ch = clusters(s)
        while #ch > 1 and tw(table.concat(ch) .. "..", f) > w do ch[#ch] = nil end
        return table.concat(ch) .. ".."
    end)
end
-- lines of a text ("|" = a new line)
local function wrap(s, w, f)
    s = tostring(s or "")
    return cached("w" .. math.floor(w) .. tostring(f) .. s, function()
        local lines = {}
        for part in (s .. "|"):gmatch("([^|]*)|") do
            local cur = ""
            for word in part:gmatch("%S+%s*") do
                if tw(cur .. word, f) <= w then
                    cur = cur .. word
                else
                    if cur ~= "" and tw(word, f) <= w then
                        lines[#lines + 1] = cur
                        cur = word
                    else
                        for _, ch in ipairs(clusters(word)) do
                            if cur ~= "" and tw(cur .. ch, f) > w then lines[#lines + 1] = cur; cur = ch else cur = cur .. ch end
                        end
                    end
                end
            end
            lines[#lines + 1] = cur
        end
        return lines
    end)
end
WIN.fit, WIN.wrap = fit, wrap
-- pictures drawn small have a small twin ("_s", tools/art_rnr.cjs): the game
-- does not smooth a picture that it shrinks a lot
local texCache, smallOf, sizeOf = {}, {}, {}
local SMALL = { cap = true, ring = true, disc = true, badge = true, glow = true, check = true, lock = true }
local function tex(name)
    local t = texCache[name]
    if t == nil then
        local ok, v = pcall(getTexture, "media/textures/HARMONIE_RNR/" .. name .. ".png")
        t = ok and v or false
        texCache[name] = t
        if not t then K.logOnce("tex:" .. name, "Window", "picture %s is missing", name) end
    end
    return t or nil
end
WIN.tex = tex

-- ------------------------------------------------------------------ open / close
function K.openWindow(tab, focus)
    local w = WIN.instance
    if not w then
        w = W:new(getCore():getScreenWidth(), getCore():getScreenHeight())
        w:initialise()
        w:addToUIManager()
        w:setWantKeyEvents(true)
        WIN.instance = w
        LOG("opened (%s)", tostring(tab or w.tab))
        C.ask("window opened")
    end
    if tab then w:setTab(tab) end
    if focus then w:focusSkill(focus) end
    w:setVisible(true)
    w:bringToTop()
    return w
end
function K.closeWindow()
    local w = WIN.instance
    if not w then return end
    WIN.instance = nil
    w:setVisible(false)
    w:removeFromUIManager()
    LOG("closed")
end
function K.toggleWindow() if WIN.instance then K.closeWindow() else K.openWindow() end end

function W:new(w, h)
    local o = ISPanel.new(self, 0, 0, w, h)
    o.background = false
    o.moveWithMouse = false
    if WIN.lastTab and not WIN.shows(WIN.lastTab) then WIN.lastTab = nil end
    o.tab, o.job, o.scroll, o.hits = WIN.lastTab or "tree", WIN.lastJob or C.pin() or 1, {}, {}
    local q = K.PROFS[o.job] and K.PROFS[o.job].circle
    if q then o.circle = q.id end
    return o
end
function W:setTab(id)
    if not WIN.shows(id) then id = "tree" end
    for _, t in ipairs(WIN.TABS) do
        if t == id and self.tab ~= id then
            self.keyFor = nil
            self.tab, WIN.lastTab = id, not WIN.ADMIN[id] and id or "tree"
            LOG("tab %s", id)
            if id == "debug" then C.send("admin", { op = "players" }) end
            if id == "trade" then self.exAsked = nil end
        end
    end
end
function W:selectJob(i, abId)
    local n = #K.ORDER
    i = math.floor(i)
    local own = i > n and K.PROFS[i] and K.PROFS[i].circle or nil      -- a profession of a circle
    self.job = own and i or (i - 1 + n) % n + 1       -- 0 = the last one; % must not see a negative number
    if not own then self.wheelJob = self.job end
    WIN.lastJob = self.job
    self.abil = abId
    self.sel = nil      -- the whole profession on the right
    self.circle = own and own.id or nil
end
-- a circle without one of its professions: the wheel's own stays chosen behind it
function W:noJob()
    if self.job > #K.ORDER then
        self.job, self.abil = self.wheelJob or 1, nil
        WIN.lastJob = self.job
    end
end
function W:focusSkill(id)
    self.circle = K.circleOf[id] and K.circleOf[id].on and K.circleOf[id].id or nil
    local mine = K.PROFS[self.job]
    if mine.left ~= id and mine.right ~= id then self:noJob() end
    if K.INDEX[id] then
        self:selectJob(K.INDEX[id])
        if self.look then self:look(self.job) end
    end
    if K.KNOWN[id] and C.st then self.sel = { id = id, k = math.min(K.MAX, K.lv(C.st, id) + 1) } end
    self.flash = { id = id, at = K.nowMs() }
end

-- ------------------------------------------------------------------ keys and mouse
-- while a slot waits for its new key every key belongs to this window
function W:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE or self.keyFor ~= nil or K.nowMs() < (self.keyQuiet or 0) end
function W:onKeyRelease(key)
    if self:takeKey(key) then return true end
    if key == Keyboard.KEY_ESCAPE then K.closeWindow(); return true end
end
function W:takeKey(key)
    if K.nowMs() < (self.keyQuiet or 0) then return true end
    if not self.keyFor or not key or key == 0 then return false end
    local slot = self.keyFor
    self.keyFor, self.keyQuiet = nil, K.nowMs() + 400
    if key == Keyboard.KEY_ESCAPE then C.tell(T("IGUI_RNR_Key_same")) else K.Slots.setKey(slot, key) end
    return true
end
-- the skill tree can be dragged when it is closer than its place
function W:onMouseDown(x, y)
    self.drag = nil
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h and (h.fn or h.solid or h.wheel) then
            if h.wheel then self.drag = { x = x, y = y, x0 = x, y0 = y, far = false } end
            break
        end
    end
    return true
end
function W:onMouseMove(dx, dy)
    local d = self.drag
    if not d then return end
    if isMouseButtonDown and not isMouseButtonDown(0) then self.drag = nil; return end
    -- the whole wheel is on the screen: nothing to drag, so a press stays a press
    if not self.goal or self.goal.z <= 1 then return end
    local x, y = self:getMouseX(), self:getMouseY()
    if not d.far and math.abs(x - d.x) + math.abs(y - d.y) < 14 then return end
    d.far = true
    self:dragWheel(x - d.x, y - d.y)
    d.x, d.y = x, y
end
function W:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function W:onMouseUpOutside(x, y) self.drag = nil end
function W:onRightMouseDown(x, y) return true end
function W:onRightMouseUp(x, y) return true end
function W:onMouseUp(x, y)
    local d = self.drag
    self.drag = nil
    if d and d.far then return true end
    -- what was pressed counts, not where the hand slipped to
    if d then x, y = d.x0, d.y0 end
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then
            if h.fn then
                if K.nowMs() - (self.clickAt or 0) < 180 then return true end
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
    if self.tab == "tree" then
        local g = self.geo
        local x, y = self:getMouseX(), self:getMouseY()
        if g and x < g.px - 8 then self:zoom(self.goal.z * (del > 0 and 1 / 1.22 or 1.22), x, y)
        elseif self.circle and self.job <= #K.ORDER then self.scroll.circle = math.max(0, (self.scroll.circle or 0) + del * 60)
        else self:goJob(self.job + (del > 0 and 1 or -1)) end
    else
        -- the Balance page has two parts that scroll
        local id = self.tab == "balance" and self.balX and self:getMouseX() >= self.balX and "balRight" or self.tab
        self.scroll[id] = math.max(0, (self.scroll[id] or 0) + del * 60)
    end
    return true
end

-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, f or S) end
function W:txtC(s, x, y, c, f) self:drawText(tostring(s), x - tw(s, f) / 2, y, c[1], c[2], c[3], 1, f or S) end
function W:txtR(s, x, y, c, f) self:drawText(tostring(s), x - tw(s, f), y, c[1], c[2], c[3], 1, f or S) end
function W:pic(name, x, y, w, h, a, c)
    if name:sub(1, 2) == "a_" then
        -- a pixel picture: 36, 64 or 128 px big
        if w <= 72 then
            local q = sizeOf[name]
            if not q then q = { name .. "_s", name .. "_m" }; sizeOf[name] = q end
            name = w <= 40 and q[1] or q[2]
        end
    elseif w <= 40 then
        local s = smallOf[name]
        if s == nil then
            local p = name:match("^(%a%a%a?%a?)_")
            s = (SMALL[name] or p == "sk" or p == "type" or p == "on" or p == "of" or p == "ic") and name .. "_s" or false
            smallOf[name] = s
        end
        name = s or name
    end
    local t = tex(name)
    c = c or COL.white
    if t then self:drawTextureScaled(t, x, y, w, h, a or 1, c[1], c[2], c[3]) end
end
-- the picture of an ability (made by tools/abilities_rnr.py) and how bright it
-- is: open = as it is, paused = reddish, not open yet = in the dark
local artName = {}
function WIN.artOf(a)
    local s = artName[a.id]
    if not s then s = "a_" .. K.PROFS[a.prof].id .. "_" .. string.format("%d", math.floor(a.lv / 2)); artName[a.id] = s end
    return s
end
local TINT = { on = COL.white, ready = COL.white, paused = { 0.66, 0.40, 0.38 }, locked = { 0.44, 0.47, 0.54 } }
function WIN.tintOf(state) return TINT[state] or COL.white end
-- a filled quad (the window sits at 0, 0: screen and window places are the same)
function W:quad(x1, y1, x2, y2, x3, y3, x4, y4, a, c)
    if self.javaObject then self.javaObject:DrawTexture(nil, x1, y1, x2, y2, x3, y3, x4, y4, c[1], c[2], c[3], a) end
end
-- a line of light: a bright core and a soft halo, hw = half its height
function W:beam(x1, y1, x2, y2, hw, a, c)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    local t = tex("line")
    if len < 0.5 or not t or not self.javaObject then return end
    local nx, ny = -dy / len * hw, dx / len * hw
    self.javaObject:DrawTexture(t, x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, c[1], c[2], c[3], a)
end
function W:hit(x, y, w, h, fn, tip, solid) self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip, solid = solid } end
function W:over(x, y, w, h)
    local mx, my = self.mx or -1, self.my or -1
    return mx >= x and mx < x + w and my >= y and my < y + h
end
function W:card(x, y, w, h, c)
    self:rect(x, y, w, h, 0.96, COL.panel)
    self:frame(x, y, w, h, 1, c or COL.line)
end
-- opt = { w, gold, col (instead of gold), icon, tip, off }  -> width, height
function W:button(x, y, label, fn, opt)
    opt = opt or {}
    local h = opt.h or fh(S) + 10
    local iw = opt.icon and fh(S) + 5 or 0
    local w = opt.w or tw(label) + iw + 24
    local on = not opt.off and fn ~= nil
    local over = on and self:over(x, y, w, h)
    local c = opt.gold and (opt.col or COL.gold) or COL.gap
    if opt.gold and on then
        self:rect(x, y, w, h, over and 1 or 0.92, c)
    else
        self:rect(x, y, w, h, on and (over and 1 or 0.85) or 0.35, over and COL.line or COL.gap)
        self:frame(x, y, w, h, on and 1 or 0.5, over and COL.gold or COL.line)
    end
    local tc = on and (opt.gold and COL.dark or COL.text) or COL.line
    local s = label ~= "" and fit(label, w - iw - 8) or ""
    local tx = x + (w - tw(s) - iw + (s == "" and 5 or 0)) / 2
    if opt.icon then self:pic(opt.icon, tx, y + (h - fh(S)) / 2, fh(S), fh(S), 1, tc) end
    if s ~= "" then self:txt(s, tx + iw, y + (h - fh(S)) / 2, tc) end
    self:hit(x, y, w, h, on and fn or nil, opt.tip, true)
    return w, h
end
function W:para(s, x, y, w, c, f, max)
    local ls = wrap(s, w, f)
    for i = 1, math.min(#ls, max or 99) do
        local line = ls[i]
        if max and i == max and #ls > max then line = fit(line .. " ....", w, f) end
        self:txt(line, x, y, c, f)
        y = y + fh(f or S) + 1
    end
    return y
end
-- ten level boxes; paid = { [level] = true }: filled with AP, waits for its XP
function W:pips(x, y, w, h, lv, c, ready, paid)
    local g = 3
    local bw = math.floor((w - g * 9) / 10)
    for i = 1, 10 do
        local bx = x + (i - 1) * (bw + g)
        if i <= lv then self:rect(bx, y, bw, h, 1, c)
        elseif i == lv + 1 and ready then self:rect(bx, y, bw, h, 0.45 + 0.45 * self.pulse, COL.white)
        else self:rect(bx, y, bw, h, 1, COL.gap) end
        if i > lv and paid and paid[i] then self:frame(bx, y, bw, h, 1, COL.gold); self:rect(bx + 2, y + h - 3, bw - 4, 2, 1, COL.gold) end
    end
end
-- the XP bar of the running level + its words
function W:xpBar(x, y, w, st, id, c)
    local lv = K.lv(st, id)
    local h = 8
    self:rect(x, y, w, h, 1, COL.dark)
    if lv >= K.MAX then
        self:rect(x, y, w, h, 1, c)
        self:txt(T("IGUI_RNR_MaxLevel"), x, y + h + 3, COL.good)
        return y + h + 4 + fh(S)
    end
    local have, need, extra = K.progress(st, id)
    local full = have >= need - 0.001
    self:rect(x, y, math.floor(w * math.min(1, have / math.max(1, need))), h, 1, full and COL.white or c)
    local s = T("IGUI_RNR_XpOf", string.format("%.0f", math.floor(have + 0.001)), string.format("%.0f", need))
    self:txt(s, x, y + h + 3, full and COL.white or COL.dim)
    if extra >= 1 then self:txtR(fit(T("IGUI_RNR_Extra", string.format("%.0f", math.floor(extra))), w - tw(s) - 8), x + w, y + h + 3, COL.extra) end
    return y + h + 4 + fh(S)
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if sw ~= self.width or sh ~= self.height then
        self:setWidth(sw); self:setHeight(sh)
        self.geo = nil
    end
    self:drawRect(0, 0, self.width, self.height, 0.985, COL.bg[1], COL.bg[2], COL.bg[3])
end
function W:drawTop()
    local h = math.max(54, fh(M) + 26)
    self.topH = h
    self:rect(0, 0, self.width, h, 1, COL.dark)
    self:rect(0, h - 1, self.width, 1, 1, COL.line)
    self:pic("logo", 14, (h - 40) / 2, 40, 40)
    local beta = K.on("BetaTest")
    self:txt("ROCK N ROLE", 62, (h - fh(M)) / 2 - (beta and 7 or 0), COL.text, M)
    if beta then
        self:txt("BETA TEST", 62, h / 2 + 6, COL.gold)
        self:hit(62, 4, tw("ROCK N ROLE", M), h - 8, nil, T("IGUI_RNR_Beta_t", tostring(K.num("BetaAP"))))
    end
    local x = 62 + tw("ROCK N ROLE", M) + 26
    -- right side first: close, refresh
    local bh = fh(S) + 14
    local by = (h - bh) / 2
    local lc = T("IGUI_RNR_Close")
    local cw = tw(lc) + fh(S) + 34
    self:button(self.width - cw - 14, by, lc, K.closeWindow, { w = cw, h = bh, icon = "close", tip = T("IGUI_RNR_CloseTip") })
    local lr = T("IGUI_RNR_Refresh")
    local rw = tw(lr) + fh(S) + 34
    self:button(self.width - cw - rw - 22, by, lr, function() C.ask("refresh"); if self.tab == "trade" then C.send("exAsk") end; C.tell(T("IGUI_RNR_Refreshed")) end, { w = rw, h = bh, icon = "refresh", tip = T("IGUI_RNR_RefreshTip") })
    local right = self.width - cw - rw - 30
    if K.apOn() and C.st then
        -- the AP of the account: in sight on every page
        local s = T("IGUI_RNR_Ap_n", tostring(K.apHave(C.st)))
        local aw = tw(s, M) + 46
        right = right - aw
        self:rect(right, by, aw, bh, 1, COL.gap)
        self:frame(right, by, aw, bh, 1, COL.gold)
        self:icon("ap", right + 6, (h - 26) / 2, 26)
        self:txt(s, right + 38, (h - fh(M)) / 2, COL.gold, M)
        self:hit(right, by, aw, bh, nil, T("IGUI_RNR_Ap_have", tostring(K.apHave(C.st))) .. "|" .. T("IGUI_RNR_Ap_next", tostring(K.apCount(C.st) + 1), tostring(K.apNext(C.st))) .. "|" .. T("IGUI_RNR_Ap_stays"), true)
    end
    local room = right - 10 - x
    local list = {}
    for _, id in ipairs(WIN.TABS) do if WIN.shows(id) then list[#list + 1] = id end end
    local need = 0
    for _, id in ipairs(list) do need = need + tw(T("IGUI_RNR_Tab_" .. id)) + fh(S) + 32 end
    local icons = need <= room
    for _, id in ipairs(list) do
        local label = T("IGUI_RNR_Tab_" .. id)
        local iw = icons and fh(S) + 6 or 0
        local w = math.min(tw(label) + iw + 26, icons and 999 or room / #list)
        local sel, over = self.tab == id, self:over(x, 0, w, h)
        local c = sel and COL.gold or (over and COL.text or COL.dim)
        if icons then self:pic("tab_" .. id, x + 12, (h - fh(S)) / 2, fh(S), fh(S), 1, c) end
        self:txt(fit(label, w - iw - 14), x + 12 + iw, (h - fh(S)) / 2, c)
        if sel then self:rect(x + 4, h - 4, w - 8, 3, 1, COL.gold) end
        local tid = id
        self:hit(x, 0, w, h, function() self:setTab(tid) end, T("IGUI_RNR_TabTip_" .. id))
        x = x + w
    end
end
function W:drawTip()
    local tip, art
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if self:over(h.x, h.y, h.w, h.h) then
            tip, art = type(h.tip) == "function" and h.tip() or h.tip, h.art
            if tip or h.solid then break end
        end
    end
    if not tip or tip == "" then return end
    -- what somebody says ("..." - name) has its own colour
    local ls, said = {}, {}
    for part in tostring(tip):gmatch("[^|]+") do
        for _, l in ipairs(wrap(part, 380, S)) do ls[#ls + 1] = l; said[#ls] = part:sub(1, 1) == '"' end
    end
    local w, lh = 0, fh(S) + 1
    for _, l in ipairs(ls) do w = math.max(w, tw(l)) end
    -- an ability shows its picture beside the words
    local side = art and 134 or 0
    w = w + 18 + side
    local h = math.max(#ls * lh + 12, art and 140 or 0)
    local x, y = self.mx + 18, self.my + 18
    if x + w > self.width - 6 then x = self.mx - w - 8 end
    if y + h > self.height - 6 then y = self.my - h - 8 end
    x, y = math.max(4, x), math.max(4, y)
    self:rect(x, y, w, h, 0.98, COL.dark)
    self:frame(x, y, w, h, 1, COL.gold)
    if art then self:pic(art, x + 6, y + (h - 128) / 2, 128, 128) end
    for i, l in ipairs(ls) do
        self:txt(l, x + 9 + side, y + 6 + (i - 1) * lh, i == 1 and COL.gold or said[i] and COL.extra or COL.text)
    end
end
function W:drawMessage()
    local m = C.message
    if not m or K.nowMs() - m.at > 4500 then return end
    local s = fit(m.text, self.width * 0.6)
    local w, h = tw(s) + 40, fh(S) + 16
    local x, y = (self.width - w) / 2, self.height - h - 14
    self:rect(x, y, w, h, 0.97, COL.dark)
    self:frame(x, y, w, h, 1, m.bad and COL.bad or COL.good)
    self:txtC(s, x + w / 2, y + 8, m.bad and COL.bad or COL.good)
end
function W:drawAll()
    self.hits = {}
    self.mx, self.my = self:getMouseX(), self:getMouseY()
    self.pulse = 0.5 + 0.5 * math.sin(K.nowMs() / 260)
    self:part("top", self.drawTop)
    local x, y = 14, self.topH + 12
    local w, h = self.width - 28, self.height - y - 14
    if not C.st then
        self:txtC(T("IGUI_RNR_Wait"), self.width / 2, self.height / 2, COL.dim, M)
    elseif self.tab == "tree" then self:part("tree", self.drawTree, x, y, w, h)
    elseif self.tab == "active" then self:part("active", self.drawActive, x, y, w, h)
    elseif self.tab == "char" then self:part("char", self.drawChar, x, y, w, h)
    elseif self.tab == "trade" then self:part("trade", self.drawTrade, x, y, w, h)
    elseif self.tab == "guide" then self:part("guide", self.drawGuide, x, y, w, h)
    elseif self.tab == "balance" then self:part("balance", self.drawBalance, x, y, w, h)
    elseif self.tab == "debug" then self:part("debug", self.drawDebug, x, y, w, h) end
    self:drawMessage()
    self:drawTip()
end
-- one part of a page: when it fails the others are still drawn and can be
-- pressed, and the screen says so (the reason is in console.txt)
function W:part(name, fn, ...)
    -- the game prints every error, a caught one too: a broken part would fill
    -- console.txt at every frame. It is tried again after a new state or tab.
    local now = tostring(self.tab) .. ":" .. tostring(C.gen)
    self.broken = self.broken or {}
    if self.broken[name] == now then self.failed = name; return false end
    local ok, err = pcall(fn, self, ...)
    if ok then return true end
    self.broken[name] = now
    pcall(self.clearStencilRect, self)
    self.failed = name
    K.logOnce("draw:" .. name, "Window", "DRAW ERROR in %s: %s", name, tostring(err))
    return false
end
function W:render()
    self.failed = nil
    self:part("window", self.drawAll)
    if self.failed then pcall(self.txt, self, T("IGUI_RNR_DrawError", self.failed), 16, self.height - fh(S) - 8, COL.bad) end
end

return WIN
