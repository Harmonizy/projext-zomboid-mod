--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: small windows (client)
--   BX.Class   a movable box with a title and a close button (ESC closes it)
--   card       zones of picture tiles, the words on the mouse
--   report     what an ability found out (diagnosis, trap network), as a card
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

-- ------------------------------------------------------------------ a card: zones of picture tiles
-- d = { title, col, sub, foot (key), w, zones = { { ic, title, tip, right, half, tw, th, tiles = { { ic | pic | tex, v, sub, c, bar, bc, tip, badge, fn, sel, dim } } } },
--       buttons = { { label, icon, fn, gold, off, tip } }, keep = fn (still true -> stays open) }
local R = B:derive("HARMONIE_RNR_Report")
BX.Card = R
local GAP = 6
-- the height of a zone that is w wide
local function zoneH(z, w)
    z.n, z.cw = WIN.grid(w - 18, z.tw or 84, GAP, z.most)
    return math.max(1, math.ceil(#z.tiles / z.n)) * ((z.th or 76) + GAP) - GAP + WIN.ZONE()
end
-- zones one under the other, two halves beside each other -> height
local function layout(d, w)
    local y, i = 0, 1
    while i <= #d.zones do
        local z, q = d.zones[i], d.zones[i + 1]
        if z.half and q and q.half then
            local hw = math.floor((w - 8) / 2)
            local h = math.max(zoneH(z, hw), zoneH(q, hw))
            z.x, z.y, z.w, z.h = 0, y, hw, h
            q.x, q.y, q.w, q.h = w - hw, y, hw, h
            y, i = y + h + 8, i + 2
        else
            z.x, z.y, z.w, z.h = 0, y, w, zoneH(z, w)
            y, i = y + z.h + 8, i + 1
        end
    end
    return y
end
function BX.card(d)
    if BX.reportBox then BX.reportBox:close() end
    local w = d.w or 520
    local zh = layout(d, w - 32)
    local o = R:new(w, fh(M) + 40 + zh + (d.sub and fh(S) + 8 or 0) + (d.buttons and fh(S) + 24 or 0), d.title)
    o.d, o.accent = d, d.col
    BX.reportBox = o:show()
    local n = 0
    for _, z in ipairs(d.zones) do n = n + #z.tiles end
    LOG("card %s: %d zone(s), %d picture(s)", tostring(d.title), #d.zones, n)
    return o
end
function R:onClose() if BX.reportBox == self then BX.reportBox = nil end end
function R:drawTiles(z, x, y, w)
    for i, t in ipairs(z.tiles) do
        local tx, ty = x + ((i - 1) % z.n) * (z.cw + GAP), y + math.floor((i - 1) / z.n) * ((z.th or 76) + GAP)
        self:tile(tx, ty, z.cw, z.th or 76, t.ic, t.v, t)
    end
end
function R:body(x, y, w, h)
    local d = self.d
    local bottom = y + h
    if d.sub then self:txt(fit(d.sub, w), x, y, COL.dim); y = y + fh(S) + 8 end
    if d.foot then self:icon("eye", x + w - fh(S) - 4, self.topH + 7, fh(S) + 2, 0.8); self:hit(x + w - fh(S) - 8, self.topH + 4, fh(S) + 10, fh(S) + 6, nil, T(d.foot)) end
    if d.buttons then
        local bh = fh(S) + 14
        local n = #d.buttons
        local bw = math.floor((w - (n - 1) * 8) / n)
        bottom = bottom - bh - 8
        for i, q in ipairs(d.buttons) do self:button(x + (i - 1) * (bw + 8), bottom + 8, q.label or "", not q.off and q.fn or nil, { w = bw, h = bh, icon = q.icon, gold = q.gold, col = d.col, tip = q.tip, off = q.off }) end
    end
    if self.layW ~= w then self.layW = w; layout(d, w - 8) end
    self:scrolled("box", x, y, w, bottom - y, function(cy)
        local last = cy
        for _, z in ipairs(d.zones) do
            if cy + z.y + z.h > y and cy + z.y < bottom then
                local ix, iy, iw = self:zone(x + z.x, cy + z.y, z.w, z.h, z.ic, z.title, { col = z.col or d.col, tip = z.tip, right = z.right, rcol = z.rcol })
                self:drawTiles(z, ix, iy, iw)
            end
            last = math.max(last, cy + z.y + z.h)
        end
        return last
    end)
end

-- ------------------------------------------------------------------ report: rows of facts as pictures
-- { title, sub, subA, foot, elements = { earth = 0..3, ... }, rows = { { key, a, b = { key, args }, tone, tip, el, ic, ic2, bar } } }
local TONE = { good = COL.good, bad = COL.bad, gold = COL.gold, text = COL.text, dim = COL.dim }
local EL = { "earth", "water", "wind", "fire" }
local ELC = { earth = { 0.80, 0.62, 0.38 }, water = { 0.38, 0.70, 0.98 }, wind = { 0.62, 0.86, 0.72 }, fire = { 0.98, 0.48, 0.32 } }
local ELI = { earth = "rock", water = "water", wind = "feather", fire = "fire" }
-- the symbol of a fact (the key without IGUI_RNR_)
BX.ICON = {
    Dg_pain = "pain", Dg_stiff = "fist", Dg_part = "person", Dg_thirst = "water", Dg_hunger = "hunger", Dg_stomach = "bugs", Dg_breath = "energy", Dg_stress = "stress", Dg_mood = "mood", Dg_tired = "tired", Dg_cold = "cold", Dg_heat = "fire",
    Es_health = "health", Es_wound = "stress", Es_none = "yes", Tn_animal = "paw", Tn_wait = "trap", Tn_empty = "trap",
    Lk_size = "tree", Lk_health = "health", Lk_hits = "axe", Lk_noAxe = "axe", Lk_logs = "wall", Lk_logsNone = "warn", Lk_strength = "trap", Lk_caught = "cage", Lk_bait = "carrot", Lk_owner = "person", Lk_away = "run",
    Lk_smashed = "ban", Lk_open = "unlock", Lk_locked = "lock", Lk_unlocked = "unlock", Lk_barHere = "wall", Lk_barThere = "wall", Lk_needHammer = "tool", Lk_needTorch = "fire", Lk_crowbar = "tool",
    Lk_herbFor = "health", Lk_state = "leaf", Lk_herbNeed = "list", Lk_quality = "xp", Lk_power = "gauge", Lk_for = "person", Lk_by = "crown",
    Lk_kind = "sword", Lk_damage = "fist", Lk_speed = "run", Lk_dps = "chart", Lk_crit = "aim", Lk_reach = "steps", Lk_cond = "shield", Lk_wear = "wait", Lk_sharp = "whet",
}
function BX.iconOf(key) return BX.ICON[tostring(key):gsub("^IGUI_RNR_", "")] end
-- a row { l, r, c, tip, el, dim, ic, ic2, bar, tex } -> a tile
function BX.tileOf(r)
    local tip = r.l .. (r.r and "|" .. r.r or "") .. (r.tip and "|" .. r.tip or "")
    local ic = r.ic and tostring(r.ic):gsub("^ic_", "") or "look"
    local ic2 = r.ic2 and tostring(r.ic2):gsub("^ic_", "") or nil
    return { ic = ic, badge = ic2, v = r.v or r.r or "", c = r.c, dim = r.dim and not r.r, tip = tip, bar = r.bar, bc = r.bar and r.c or nil, tex = r.tex }
end
function BX.open(d, rows)
    local zones, tiles = {}, {}
    if d.elements then
        -- the four elements of the old healers: a zone each, the fuller the bar, the more out of balance
        for _, el in ipairs(EL) do
            local g = tonumber(d.elements[el]) or 0
            local z = { ic = ELI[el], title = T("IGUI_RNR_El_" .. el), tip = T("IGUI_RNR_El_" .. el .. "_t"), half = true, col = ELC[el], tw = 66, th = 70, tiles = {}, right = g > 0 and string.rep("!", g) or nil, rcol = g == 3 and COL.bad or COL.gold }
            for _, r in ipairs(rows) do if r.el == el then z.tiles[#z.tiles + 1] = BX.tileOf(r) end end
            zones[#zones + 1] = z
        end
    else
        for _, r in ipairs(rows) do tiles[#tiles + 1] = BX.tileOf(r) end
        zones[1] = { ic = d.ic or "look", title = d.zone or T("IGUI_RNR_Z_facts"), tw = d.tw or 104, th = 78, tiles = tiles }
    end
    return BX.card({ title = d.title, sub = d.sub, foot = d.foot, col = d.col, zones = zones, w = d.elements and 620 or 520 })
end
local GRADE = { 0.34, 0.67, 1 }
function BX.report(d)
    local rows = {}
    for _, r in ipairs(d.rows or {}) do
        local q = { l = BX.line(r.key, r.a), r = r.b and BX.line(r.b[1], { r.b[2], r.b[3] }) or nil, c = TONE[r.tone] or COL.text, tip = r.tip and T(r.tip) or nil, el = r.el, dim = r.tone == "dim" }
        q.ic, q.ic2, q.bar, q.v = r.ic or BX.iconOf(r.key), r.ic2, r.bar, r.v
        for _, v in ipairs(r.a or {}) do
            v = tostring(v)
            local an, way = v:match("^IGUI_RNR_An_(%w+)$"), v:match("^IGUI_RNR_Way_(%u+)$")
            if an then q.ic = K.Nature.icon(an); q.r = q.r or "" end
            if way then q.ic2, q.v = "to_" .. way, tostring(r.a[2]) end
        end
        -- a grade 0 .. 3 is a bar, not a word
        local g = tonumber(r.b and tostring(r.b[1]):match("^IGUI_RNR_%u%l_g(%d)$"))
        if g then q.bar, q.v = GRADE[g] or 0, "" end
        if g == 0 then q.c = COL.good end
        rows[#rows + 1] = q
    end
    local a = d.ab and K.ABILITY[d.ab]
    BX.open({ title = T(d.title), sub = d.sub and BX.line(d.sub, d.subA) or nil, foot = d.foot, elements = d.elements, col = a and K.PROFS[a.prof].rgb or nil }, rows)
end

-- ------------------------------------------------------------------ yes or no
local A = B:derive("HARMONIE_RNR_Ask")
BX.ASK_MS = 30000
function BX.ask(id, from, abId)
    if BX.askBox then BX.askBox:close() end
    local o = A:new(430, fh(M) + fh(S) + 186, C.abilityName(abId))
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
    local a = K.ABILITY[self.ab]
    self:artTile(x, y, 96, a, "on", { quiet = true })
    self:icon("person", x + 110, y, 32)
    self:txt(fit(self.from, w - 152, M), x + 148, y + (32 - fh(M)) / 2, COL.gold, M)
    self:para(T("IGUI_RNR_Ask", self.from, C.abilityName(self.ab)), x + 110, y + 38, w - 112, COL.text, S, 3)
    local by = y + 104
    self:icon("wait", x, by - 2, 18)
    self:meter(x + 24, by + 3, w - 24, 8, left * 1000 / BX.ASK_MS, left < 8 and COL.bad or COL.gold)
    local bh = fh(S) + 16
    by = y + h - bh
    local bw = math.floor((w - 10) / 2)
    self:button(x, by, T("IGUI_RNR_Ask_Yes"), function() self:answer(true) end, { w = bw, h = bh, gold = true, icon = "check" })
    self:button(x + bw + 10, by, T("IGUI_RNR_Ask_No", tostring(left)), function() self:answer(false) end, { w = bw, h = bh, icon = "close" })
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
