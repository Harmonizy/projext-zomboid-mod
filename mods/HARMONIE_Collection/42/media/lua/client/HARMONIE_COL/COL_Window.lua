--============================================================================
-- HARMONIE - Survivor Collection: the window (client). Tabs:
--   collection  categories (group chips), slots as item pictures, filters
--               all / missing / have / can hand in; click a carried new
--               item = hand it in; "Hand in all new"; points; the category's
--               buff (BuffMode 2: Use + cooldown)
--   exchange    survival points -> items (sandbox ExchangeList)
--   shop        a vending machine: claim it / the owner's price editor /
--               the buyer's offers with every way to pay
--   guide       how it works
-- What is carried is looked at on opening, on Refresh and after our own
-- actions (owner's rule: lists refresh by a button, never by a timer).
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_COL/COL_Core"
local COL = HARMONIE_COL
local call, log = COL.call, COL.log

local W = ISPanel:derive("HARMONIE_COLWindow")
COL.Window = COL.Window or {}
local WIN = COL.Window
WIN.class = W
WIN.TABS = { "collection", "exchange", "shop", "guide" }

local WW, WH = 780, 540
local HEAD, TABH = 30, 28
local C = {
    bg = { 0.07, 0.06, 0.05 }, card = { 0.12, 0.10, 0.08 }, line = { 0.55, 0.45, 0.28 }, accent = { 0.95, 0.75, 0.35 },
    text = { 0.95, 0.92, 0.86 }, dim = { 0.66, 0.62, 0.55 }, good = { 0.45, 0.88, 0.48 }, bad = { 1.0, 0.45, 0.40 }, gold = { 1.0, 0.82, 0.30 },
}
local function T(k, ...) return getText(k, ...) end
local function SF() return UIFont.Small end
local function fh(f) return getTextManager():getFontHeight(f or UIFont.Small) end
local function tw(s, f) return getTextManager():MeasureStringX(f or UIFont.Small, tostring(s)) end
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    while #s > 1 and tw(s .. "..", f) > w do s = s:sub(1, #s - 1) end
    return s .. ".."
end
local texCache = {}
local function typeTex(ft)
    if texCache[ft] ~= nil then return texCache[ft] or nil end
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    local t = nil
    if sc then
        local icon = call(sc, "getIcon")
        if icon then t = getTexture("Item_" .. tostring(icon)) end
        if not t and sc.getNormalTexture then t = call(sc, "getNormalTexture") end
    end
    texCache[ft] = t or false
    return t
end

-- ------------------------------------------------------------------ open / close
function WIN.open(player, tab, machineKey)
    if not COL.SLOTS then COL.buildIndex() end
    local w = WIN.instance
    if not w then
        local x = math.floor((getCore():getScreenWidth() - WW) / 2)
        local y = math.floor((getCore():getScreenHeight() - WH) / 2)
        w = W:new(x, y, WW, WH, player)
        w:initialise()
        w:addToUIManager()
        WIN.instance = w
        log("Window", "opened")
    end
    w.player = player or w.player
    if machineKey then w.machine = machineKey; w.draft = nil end
    if tab then w.tab = tab end
    if w.tab == "shop" and not w.machine then w.tab = "collection" end
    w:setVisible(true)
    w:bringToTop()
    w:lookAgain("open")
    COL.send("ask")
    return w
end
function WIN.close()
    local w = WIN.instance
    if not w then return end
    w:setVisible(false)
    w:removeFromUIManager()
    WIN.instance = nil
    log("Window", "closed")
end

function W:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.tab = "collection"
    o.cat = nil
    o.group = "all"
    o.filter = "all"
    o.scroll = {}
    o.hits = {}
    o.moveWithMouse = true
    o.background = false
    return o
end

-- what is carried: type -> one item that may be handed in / paid with
function W:lookAgain(why)
    self.carried, self.carriedN, self.newCount = {}, {}, 0
    local p = self.player
    if not p then return end
    local got = COL.mine and COL.mine.got or {}
    local counted = {}
    COL.eachCarried(p, function(it)
        local ft = COL.typeOf(it)
        if ft and not COL.keptWhy(p, it) then
            self.carriedN[ft] = (self.carriedN[ft] or 0) + 1
            if not self.carried[ft] then self.carried[ft] = it end
            local slot = COL.slotOf(ft)
            if slot and not got[slot.key] and not counted[slot.key] then counted[slot.key] = true; self.newCount = self.newCount + 1 end
        end
    end)
    self.lookGen = COL.gen
    log("Window", "looked at what is carried (%s): %d new for the collection", tostring(why), self.newCount)
end

-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, f or SF()) end
function W:txtC(s, x, y, c, f) self:drawTextCentre(tostring(s), x, y, c[1], c[2], c[3], 1, f or SF()) end
function W:hit(x, y, w, h, fn, tip) self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip } end
function W:over(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end
function W:button(x, y, label, fn, enabled, tip, wide)
    local w = wide or (tw(label) + 22)
    local h = fh() + 10
    local on = enabled ~= false
    local over = on and self:over(x, y, w, h)
    self:rect(x, y, w, h, on and (over and 0.95 or 0.8) or 0.35, { 0.30, 0.22, 0.10 })
    self:frame(x, y, w, h, on and 1 or 0.4, C.accent)
    self:txtC(label, x + w / 2, y + 5, on and C.text or C.dim)
    if on then self:hit(x, y, w, h, fn, tip) elseif tip then self:hit(x, y, w, h, nil, tip) end
    return w, h
end
function W:chip(x, y, label, sel, fn, tip)
    local w, h = tw(label) + 16, fh() + 6
    self:rect(x, y, w, h, sel and 0.95 or 0.5, sel and { 0.42, 0.30, 0.12 } or C.card)
    self:frame(x, y, w, h, sel and 1 or 0.5, sel and C.gold or C.line)
    self:txtC(label, x + w / 2, y + 3, sel and C.text or C.dim)
    self:hit(x, y, w, h, fn, tip)
    return w
end
function W:card(x, y, w, h, title)
    self:rect(x, y, w, h, 0.9, C.card)
    self:frame(x, y, w, h, 0.7, C.line)
    if title then self:txt(fit(title, w - 12), x + 6, y + 4, C.accent); return y + fh() + 8 end
    return y + 6
end
function W:wrapText(s, x, y, w, c)
    local line = ""
    local lh = fh()
    for word in tostring(s):gmatch("%S+") do
        local test = line == "" and word or (line .. " " .. word)
        if tw(test) > w and line ~= "" then
            self:txt(line, x, y, c); y = y + lh; line = word
        else line = test end
    end
    if line ~= "" then self:txt(line, x, y, c); y = y + lh end
    return y
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    self.hits = {}
    self.tip = nil
    self:rect(0, 0, self.width, self.height, 0.97, C.bg)
    self:frame(0, 0, self.width, self.height, 1, C.line)
    self:rect(1, 1, self.width - 2, HEAD, 0.95, { 0.16, 0.12, 0.06 })
    self:txt(T("IGUI_COL_Title"), 12, 6, C.accent, UIFont.Medium)
    local pts = COL.mine and COL.mine.pts or 0
    local ptxt = T("IGUI_COL_Points", tostring(pts))
    self:txt(ptxt, self.width - 40 - tw(ptxt), 8, C.gold)
    self:button(self.width - 30, 4, "X", function() WIN.close() end, true, nil, 24)
    -- tabs
    local x = 8
    for _, id in ipairs(WIN.TABS) do
        if id ~= "shop" or self.machine then
            local label = T("IGUI_COL_Tab_" .. id)
            local w = tw(label) + 24
            local sel = self.tab == id
            self:rect(x, HEAD + 4, w, TABH - 4, sel and 0.95 or 0.5, sel and { 0.36, 0.26, 0.10 } or C.card)
            self:frame(x, HEAD + 4, w, TABH - 4, sel and 1 or 0.5, sel and C.gold or C.line)
            self:txtC(label, x + w / 2, HEAD + 8, sel and C.text or C.dim)
            self:hit(x, HEAD + 4, w, TABH - 4, function(win) win.tab = id; log("Window", "tab %s", id) end)
            x = x + w + 4
        end
    end
    -- Refresh (owner's rule: a button, no timer)
    self:button(self.width - 100, HEAD + 3, T("IGUI_COL_Refresh"), function(win) win:lookAgain("Refresh"); COL.send("ask") end, true, T("IGUI_COL_RefreshTip"), 90)
end

function W:render()
    if COL.gen ~= self.lookGen then self:lookAgain("state changed") end
    local x, y, w, h = 10, HEAD + TABH + 8, self.width - 20, self.height - HEAD - TABH - 18
    local ok, err = pcall(function()
        if self.tab == "collection" then self:renderCollection(x, y, w, h)
        elseif self.tab == "exchange" then self:renderExchange(x, y, w, h)
        elseif self.tab == "shop" then self:renderShop(x, y, w, h)
        else self:renderGuide(x, y, w, h) end
    end)
    if not ok then COL.logOnce("draw:" .. tostring(self.tab), "Window", "%s tab draw error: %s", tostring(self.tab), tostring(err)) end
    -- a note from the last answer, 4 s
    if self.note and COL.nowMs() - self.note.at < 4000 then
        local s = self.note.text
        local nw = tw(s) + 20
        self:rect((self.width - nw) / 2, self.height - 34, nw, fh() + 10, 0.95, { 0.10, 0.08, 0.05 })
        self:frame((self.width - nw) / 2, self.height - 34, nw, fh() + 10, 1, self.note.bad and C.bad or C.good)
        self:txtC(s, self.width / 2, self.height - 29, self.note.bad and C.bad or C.good)
    end
    -- hover text
    for _, hh in ipairs(self.hits) do
        if hh.tip and self:over(hh.x, hh.y, hh.w, hh.h) then self.tip = hh.tip end
    end
    if self.tip then
        local mx, my = self:getMouseX(), self:getMouseY()
        local tWide = math.min(320, tw(self.tip) + 16)
        local lines = 1 + math.floor(tw(self.tip) / 300)
        local bx = math.min(mx + 14, self.width - tWide - 4)
        local by = math.min(my + 16, self.height - lines * fh() - 14)
        self:rect(bx, by, tWide, lines * fh() + 10, 0.96, { 0.04, 0.03, 0.02 })
        self:frame(bx, by, tWide, lines * fh() + 10, 1, C.line)
        self:wrapText(self.tip, bx + 8, by + 5, tWide - 16, C.text)
    end
end

function W:onMouseDown(x, y)
    for i = #self.hits, 1, -1 do
        local hh = self.hits[i]
        if x >= hh.x and x < hh.x + hh.w and y >= hh.y and y < hh.y + hh.h then
            if hh.fn then hh.fn(self) end
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end
function W:onMouseWheel(del)
    local key = self.tab .. ":" .. tostring(self.wheelKey or "")
    self.scroll[key] = math.max(0, (self.scroll[key] or 0) + del * 40)
    return true
end
function W:scrollOf(key) return self.scroll[self.tab .. ":" .. key] or 0 end

-- ------------------------------------------------------------------ collection tab
local GROUPS = { "all", "nature", "forage", "keepsake", "wear" }
local FILTERS = { "all", "missing", "have", "new" }
function W:renderCollection(x, y, w, h)
    local mine = COL.mine or { got = {}, act = {}, cd = {} }
    local got = mine.got or {}
    -- group chips
    local cx = x
    for _, g in ipairs(GROUPS) do
        cx = cx + self:chip(cx, y, T("IGUI_COL_Group_" .. g), self.group == g, function(win) win.group = g; win.cat = nil end) + 4
    end
    local listY = y + fh() + 12
    local leftW = 220
    local top = self:card(x, listY, leftW, h - (listY - y), T("IGUI_COL_Categories"))
    -- category rows
    local rowH = fh() * 2 + 10
    local cats = {}
    for _, c in ipairs(COL.CATS) do if self.group == "all" or c.group == self.group then cats[#cats + 1] = c end end
    if not self.cat or not COL.CAT[self.cat] then self.cat = cats[1] and cats[1].id end
    local sy = top - self:scrollOf("cats")
    local boxBottom = listY + h - (listY - y) - 4
    if self:over(x, top, leftW, boxBottom - top) then self.wheelKey = "cats" end
    self:setStencilRect(x + 2, top, leftW - 4, boxBottom - top)
    for _, c in ipairs(cats) do
        local have, total = COL.progress(mine, c.id)
        local sel = self.cat == c.id
        if sy + rowH > top and sy < boxBottom then
            self:rect(x + 4, sy, leftW - 8, rowH - 2, sel and 0.95 or 0.5, sel and { 0.30, 0.22, 0.10 } or C.bg)
            local first = c.slots[1] and typeTex(c.slots[1].key)
            if first then self:drawTextureScaled(first, x + 8, sy + 4, rowH - 10, rowH - 10, 1, 1, 1, 1) end
            local done = have >= total
            self:txt(fit(COL.catName(c.id), leftW - rowH - 20), x + rowH + 2, sy + 3, done and C.gold or C.text)
            self:txt(have .. " / " .. total, x + rowH + 2, sy + 3 + fh(), done and C.good or C.dim)
            local bw = leftW - rowH - 70
            self:rect(x + rowH + 52, sy + 8 + fh(), bw, 5, 0.8, { 0.2, 0.17, 0.12 })
            self:rect(x + rowH + 52, sy + 8 + fh(), bw * (total > 0 and have / total or 0), 5, 1, done and C.gold or C.good)
            if sy >= top and sy + rowH <= boxBottom then
                self:hit(x + 4, sy, leftW - 8, rowH - 2, function(win) win.cat = c.id; log("Window", "category %s", c.id) end, T("IGUI_COL_CatTip_" .. c.id))
            end
        end
        sy = sy + rowH
    end
    self:clearStencilRect()
    -- right: filters, hand in all, the slots
    local rx, rw = x + leftW + 8, w - leftW - 8
    local cat = COL.CAT[self.cat]
    if not cat then return end
    local allLabel = T("IGUI_COL_HandInAll", tostring(self.newCount or 0))
    self:button(rx + rw - tw(allLabel) - 22, y - 2, allLabel, function(win) log("Window", "hand in all new"); COL.send("submitAll") end,
        (self.newCount or 0) > 0, T("IGUI_COL_HandInAllTip"))
    local have, total = COL.progress(mine, cat.id)
    local gy = self:card(rx, listY, rw, h - (listY - y), T("IGUI_COL_CatHead", COL.catName(cat.id), tostring(have), tostring(total)))
    -- the filters: right end of the card's head line
    local fw = 0
    for _, f in ipairs(FILTERS) do fw = fw + tw(T("IGUI_COL_Filter_" .. f)) + 20 end
    local fx = rx + rw - fw - 4
    for _, f in ipairs(FILTERS) do
        fx = fx + self:chip(fx, listY + 3, T("IGUI_COL_Filter_" .. f), self.filter == f, function(win) win.filter = f end) + 4
    end
    gy = gy + 6
    -- buff line
    local buffY = listY + h - (listY - y) - fh() * 2 - 14
    local fxText = T("IGUI_COL_Buff_" .. cat.id)
    local done = have >= total and total > 0
    local now = COL.serverNow and COL.serverNow() or COL.nowMs()
    local state
    if not done then state = T("IGUI_COL_BuffLocked", tostring(total - have))
    elseif COL.svNum("BuffMode", 1, 2) == 1 then state = T("IGUI_COL_BuffForever")
    else
        local act = tonumber(mine.act and mine.act[cat.id]) or 0
        local cd = tonumber(mine.cd and mine.cd[cat.id]) or 0
        if act > now then state = T("IGUI_COL_BuffOnFor", tostring(math.ceil((act - now) / 60000)))
        elseif cd > now then state = T("IGUI_COL_BuffCooldown", tostring(math.ceil((cd - now) / 60000)))
        else
            state = T("IGUI_COL_BuffReady")
            local lab = T("IGUI_COL_UseBuff")
            self:button(rx + rw - tw(lab) - 30, buffY + 2, lab, function() log("Window", "use buff %s", cat.id); COL.send("useBuff", { cat = cat.id }) end, true, T("IGUI_COL_UseBuffTip"))
        end
    end
    self:txt(fit(T("IGUI_COL_BuffLine", fxText), rw - 140), rx + 8, buffY + 2, done and C.gold or C.dim)
    self:txt(fit(state, rw - 140), rx + 8, buffY + 4 + fh(), done and C.good or C.dim)
    -- slots
    local cell = 50
    local cols = math.max(1, math.floor((rw - 16) / (cell + 6)))
    local areaTop, areaBottom = gy, buffY - 6
    if self:over(rx, areaTop, rw, areaBottom - areaTop) then self.wheelKey = "slots:" .. cat.id end
    local sy2 = areaTop - self:scrollOf("slots:" .. cat.id)
    self:setStencilRect(rx + 2, areaTop, rw - 4, areaBottom - areaTop)
    local i = 0
    for _, s in ipairs(cat.slots) do
        local isGot = got[s.key] ~= nil
        local carriedIt = nil
        if self.carried then
            carriedIt = self.carried[s.key]
            for _, t in ipairs(s.alt or {}) do
                if not carriedIt and self.carried[t] then carriedIt = self.carried[t] end
            end
        end
        local can = carriedIt ~= nil and not isGot
        local show = self.filter == "all" or (self.filter == "missing" and not isGot) or (self.filter == "have" and isGot) or (self.filter == "new" and can)
        if show then
            local cxx = rx + 8 + (i % cols) * (cell + 6)
            local cyy = sy2 + math.floor(i / cols) * (cell + 6)
            if cyy + cell > areaTop and cyy < areaBottom then
                self:rect(cxx, cyy, cell, cell, 0.9, isGot and { 0.16, 0.20, 0.10 } or { 0.09, 0.08, 0.07 })
                local tex = typeTex(s.key)
                if tex then self:drawTextureScaled(tex, cxx + 5, cyy + 5, cell - 10, cell - 10, isGot and 1 or (can and 0.9 or 0.25), 1, 1, 1) end
                if isGot then self:txt("v", cxx + cell - 12, cyy + 1, C.good) end
                if can then
                    local pulse = 0.6 + 0.4 * math.sin(COL.nowMs() / 250)
                    self:frame(cxx, cyy, cell, cell, pulse, C.gold)
                    self:frame(cxx + 1, cyy + 1, cell - 2, cell - 2, pulse, C.gold)
                else
                    self:frame(cxx, cyy, cell, cell, 0.5, isGot and C.good or C.line)
                end
                if cyy >= areaTop and cyy + cell <= areaBottom then
                    local name = COL.typeName(s.key)
                    local tip = name .. " -- " .. (isGot and T("IGUI_COL_SlotHave") or (can and T("IGUI_COL_SlotCan") or T("IGUI_COL_SlotMissing")))
                    self:hit(cxx, cyy, cell, cell, can and function()
                        log("Window", "hand in %s", COL.itemName(carriedIt))
                        COL.send("submit", { id = carriedIt:getID() })
                    end or nil, tip)
                end
            end
            i = i + 1
        end
    end
    self:clearStencilRect()
    if i == 0 then self:txt(T("IGUI_COL_NoneShown"), rx + 12, areaTop + 6, C.dim) end
end

-- ------------------------------------------------------------------ exchange tab
function W:renderExchange(x, y, w, h)
    local pts = COL.mine and COL.mine.pts or 0
    local top = self:card(x, y, w, h, T("IGUI_COL_ExchangeHead", tostring(pts), tostring(COL.mine and COL.mine.earned or 0)))
    local list = COL.exchangeList()
    local rowH = 44
    local cols = 2
    local colW = math.floor((w - 24) / cols)
    if self:over(x, top, w, h - (top - y)) then self.wheelKey = "ex" end
    local sy = top - self:scrollOf("ex")
    local bottom = y + h - 6
    self:setStencilRect(x + 2, top, w - 4, bottom - top)
    for i, row in ipairs(list) do
        local cxx = x + 8 + ((i - 1) % cols) * (colW + 8)
        local cyy = sy + math.floor((i - 1) / cols) * (rowH + 6)
        if cyy + rowH > top and cyy < bottom then
            self:rect(cxx, cyy, colW, rowH, 0.6, C.bg)
            local tex = typeTex(row.type)
            if tex then self:drawTextureScaled(tex, cxx + 4, cyy + 4, rowH - 8, rowH - 8, 1, 1, 1, 1) end
            self:txt(fit(COL.typeName(row.type), colW - rowH - 120), cxx + rowH + 4, cyy + 6, C.text)
            self:txt(T("IGUI_COL_Cost", tostring(row.cost)), cxx + rowH + 4, cyy + 6 + fh(), pts >= row.cost and C.gold or C.dim)
            if cyy >= top and cyy + rowH <= bottom then
                self:button(cxx + colW - 90, cyy + 8, T("IGUI_COL_Get"), function() log("Window", "exchange %s", row.type); COL.send("exchange", { i = i }) end,
                    pts >= row.cost, pts >= row.cost and nil or T("IGUI_COL_Why_points"), 82)
            end
        end
    end
    self:clearStencilRect()
    if #list == 0 then self:txt(T("IGUI_COL_ExchangeEmpty"), x + 12, top + 4, C.dim) end
end

-- ------------------------------------------------------------------ shop tab
local function copyOffers(list)
    local out = {}
    for _, o in ipairs(list or {}) do
        local alts = {}
        for _, a in ipairs(o.alts or {}) do
            local opt = {}
            for _, e in ipairs(a) do opt[#opt + 1] = { k = e.k, t = e.t, n = e.n } end
            alts[#alts + 1] = opt
        end
        out[#out + 1] = { t = o.t, q = o.q, alts = alts }
    end
    return out
end
local function priceText(a)
    local parts = {}
    for _, e in ipairs(a or {}) do
        if e.k == "i" then parts[#parts + 1] = tostring(e.n) .. "x " .. COL.typeName(e.t)
        elseif e.k == "p" then parts[#parts + 1] = T("IGUI_COL_PricePoints", tostring(e.n))
        elseif e.k == "c" then parts[#parts + 1] = tostring(e.n) .. " " .. COL.currencyName() end
    end
    return table.concat(parts, " + ")
end
WIN.priceText = priceText

function W:renderShop(x, y, w, h)
    local k = self.machine
    local obj = k and COL.findMachine(k.x, k.y, k.z, k.i)
    if not obj then
        self:card(x, y, w, h, T("IGUI_COL_Tab_shop"))
        self:txt(T("IGUI_COL_Why_noMachine"), x + 12, y + 30, C.bad)
        return
    end
    local sh = COL.shopOf(obj)
    local me = COL.userOf(self.player)
    if not sh or not sh.owner then
        local top = self:card(x, y, w, h, T("IGUI_COL_ShopFree"))
        local yy = self:wrapText(T("IGUI_COL_ShopFreeText"), x + 12, top, w - 24, C.text)
        self:button(x + 12, yy + 10, T("ContextMenu_COL_Claim"), function() COL.send("claim", k) end, COL.on("VendingEnabled"))
        return
    end
    if sh.owner == me then return self:renderShopOwner(x, y, w, h, obj, sh, k) end
    return self:renderShopBuyer(x, y, w, h, obj, sh, k)
end

function W:renderShopBuyer(x, y, w, h, obj, sh, k)
    local top = self:card(x, y, w, h, T("IGUI_COL_ShopOf", tostring(sh.owner)))
    local cont = COL.machineContainer(obj)
    local bottom = y + h - 6
    if self:over(x, top, w, bottom - top) then self.wheelKey = "buy" end
    local sy = top - self:scrollOf("buy")
    self:setStencilRect(x + 2, top, w - 4, bottom - top)
    local shown = 0
    for oi, o in ipairs(sh.offers or {}) do
        local stock = #COL.stockOf(cont, o.t)
        local blockH = 46 + #o.alts * (fh() + 14)
        if sy + blockH > top and sy < bottom then
            self:rect(x + 6, sy, w - 12, blockH - 6, 0.6, C.bg)
            local tex = typeTex(o.t)
            if tex then self:drawTextureScaled(tex, x + 10, sy + 4, 36, 36, 1, 1, 1, 1) end
            self:txt(T("IGUI_COL_OfferHead", tostring(o.q), COL.typeName(o.t)), x + 52, sy + 4, C.text)
            self:txt(T("IGUI_COL_InStock", tostring(stock)), x + 52, sy + 4 + fh(), stock >= o.q and C.good or C.bad)
            local ay = sy + 44
            for ai, a in ipairs(o.alts) do
                local ok, why = COL.canPay(self.player, a)
                local enough = stock >= o.q
                self:txt(fit(T("IGUI_COL_PayWith", priceText(a)), w - 140), x + 20, ay + 4, ok and C.text or C.dim)
                if ay >= top and ay + fh() + 10 <= bottom then
                    self:button(x + w - 100, ay, T("IGUI_COL_Pay"), function()
                        log("Window", "buy offer %d option %d at %s's machine", oi, ai, tostring(sh.owner))
                        COL.send("buy", { x = k.x, y = k.y, z = k.z, i = k.i, o = oi, a = ai })
                    end, ok and enough, (not enough and T("IGUI_COL_Why_sold")) or (not ok and T("IGUI_COL_Why_" .. tostring(why))) or nil, 86)
                end
                ay = ay + fh() + 14
            end
        end
        sy = sy + blockH
        shown = shown + 1
    end
    self:clearStencilRect()
    if shown == 0 then self:txt(T("IGUI_COL_NoOffers"), x + 12, top + 4, C.dim) end
end

-- the owner: items in the machine (left), the offer being edited (right)
function W:renderShopOwner(x, y, w, h, obj, sh, k)
    if not self.draft or self.draftFor ~= (k.x .. "," .. k.y .. "," .. k.z .. "," .. tostring(k.i)) then
        self.draft = copyOffers(sh.offers)
        self.draftFor = k.x .. "," .. k.y .. "," .. k.z .. "," .. tostring(k.i)
        self.editType, self.pickFor = nil, nil
    end
    local cont = COL.machineContainer(obj)
    local leftW = 240
    local top = self:card(x, y, leftW, h, T("IGUI_COL_InMachine"))
    -- distinct types in the machine
    local types, counts = {}, {}
    local items = cont and call(cont, "getItems")
    if items then
        for i = 0, items:size() - 1 do
            local ft = COL.typeOf(items:get(i))
            if ft then
                if not counts[ft] then types[#types + 1] = ft; counts[ft] = 0 end
                counts[ft] = counts[ft] + 1
            end
        end
    end
    table.sort(types, function(a, b) return COL.typeName(a) < COL.typeName(b) end)
    local offerOf = {}
    for oi, o in ipairs(self.draft) do offerOf[o.t] = oi end
    local rowH = 34
    local bottom = y + h - 40
    if self:over(x, top, leftW, bottom - top) then self.wheelKey = "mach" end
    local sy = top - self:scrollOf("mach")
    self:setStencilRect(x + 2, top, leftW - 4, bottom - top)
    for _, ft in ipairs(types) do
        if sy + rowH > top and sy < bottom then
            local sel = self.editType == ft
            self:rect(x + 4, sy, leftW - 8, rowH - 2, sel and 0.95 or 0.5, sel and { 0.30, 0.22, 0.10 } or C.bg)
            local tex = typeTex(ft)
            if tex then self:drawTextureScaled(tex, x + 6, sy + 2, rowH - 6, rowH - 6, 1, 1, 1, 1) end
            self:txt(fit(COL.typeName(ft), leftW - rowH - 50), x + rowH + 4, sy + 2, C.text)
            self:txt(T("IGUI_COL_Count", tostring(counts[ft])) .. (offerOf[ft] and ("  " .. T("IGUI_COL_OnSale")) or ""), x + rowH + 4, sy + 2 + fh(), offerOf[ft] and C.good or C.dim)
            if sy >= top and sy + rowH <= bottom then
                self:hit(x + 4, sy, leftW - 8, rowH - 2, function(win) win.editType = ft; win.pickFor = nil end)
            end
        end
        sy = sy + rowH
    end
    self:clearStencilRect()
    if #types == 0 then self:wrapText(T("IGUI_COL_MachineEmpty"), x + 10, top + 2, leftW - 20, C.dim) end
    -- bottom buttons
    self:button(x + 4, y + h - 34, T("IGUI_COL_Save"), function(win)
        log("Window", "save %d offer(s)", #win.draft)
        COL.send("offers", { x = k.x, y = k.y, z = k.z, i = k.i, offers = win.draft })
    end, true, T("IGUI_COL_SaveTip"))
    self:button(x + leftW - 100, y + h - 34, T("IGUI_COL_GiveUp"), function() COL.send("unclaim", k) end, true, T("IGUI_COL_GiveUpTip"), 96)
    -- the editor
    local rx, rw = x + leftW + 8, w - leftW - 8
    local ft = self.editType
    if not ft then
        local t2 = self:card(rx, y, rw, h, T("IGUI_COL_Editor"))
        self:wrapText(T("IGUI_COL_EditorHelp"), rx + 10, t2, rw - 20, C.dim)
        return
    end
    local oi = offerOf[ft]
    local et = self:card(rx, y, rw, h, T("IGUI_COL_EditorFor", COL.typeName(ft)))
    if not oi then
        self:button(rx + 10, et, T("IGUI_COL_Sell"), function(win)
            win.draft[#win.draft + 1] = { t = ft, q = 1, alts = { {} } }
        end, true)
        return
    end
    local o = self.draft[oi]
    local yy = et
    self:txt(T("IGUI_COL_PerSale", tostring(o.q)), rx + 10, yy + 4, C.text)
    self:button(rx + 200, yy, "-", function() o.q = math.max(1, o.q - 1) end, true, nil, 26)
    self:button(rx + 230, yy, "+", function() o.q = math.min(100, o.q + 1) end, true, nil, 26)
    self:button(rx + rw - 120, yy, T("IGUI_COL_StopSelling"), function(win) table.remove(win.draft, oi); win.pickFor = nil end, true, nil, 110)
    yy = yy + fh() + 18
    self:txt(T("IGUI_COL_Options"), rx + 10, yy, C.accent)
    yy = yy + fh() + 4
    for ai, a in ipairs(o.alts) do
        self:rect(rx + 8, yy, rw - 16, 6 + (#a + 1) * (fh() + 12), 0.5, C.bg)
        self:txt(T("IGUI_COL_OptionN", tostring(ai)), rx + 14, yy + 4, C.dim)
        local ey = yy + fh() + 8
        for ei, e in ipairs(a) do
            local label = (e.k == "i" and COL.typeName(e.t)) or (e.k == "p" and T("IGUI_COL_SurvivalPoints")) or COL.currencyName()
            self:txt(fit(label, rw - 200), rx + 20, ey + 4, C.text)
            self:txt("x" .. tostring(e.n), rx + rw - 150, ey + 4, C.gold)
            local step = (e.k == "i") and 1 or 5
            self:button(rx + rw - 110, ey, "-", function() e.n = math.max(1, e.n - step) end, true, nil, 24)
            self:button(rx + rw - 84, ey, "+", function() e.n = math.min(1000, e.n + step) end, true, nil, 24)
            self:button(rx + rw - 54, ey, "x", function() table.remove(a, ei) end, true, nil, 24)
            ey = ey + fh() + 12
        end
        -- add to this option
        local bx = rx + 20
        if #a < 5 then
            bx = bx + self:button(bx, ey, T("IGUI_COL_AddItem"), function(win) win.pickFor = { oi = oi, ai = ai } end, true, T("IGUI_COL_AddItemTip")) + 6
            if COL.on("VendingPoints") then bx = bx + self:button(bx, ey, T("IGUI_COL_AddPoints"), function() a[#a + 1] = { k = "p", n = 5 } end, true) + 6 end
            if COL.Currency then bx = bx + self:button(bx, ey, T("IGUI_COL_AddCurrency", COL.currencyName()), function() a[#a + 1] = { k = "c", n = 10 } end, true) + 6 end
        end
        self:button(rx + rw - 120, ey, T("IGUI_COL_RemoveOption"), function() table.remove(o.alts, ai) end, #o.alts > 1, nil, 110)
        yy = ey + fh() + 18
    end
    if #o.alts < 5 then
        self:button(rx + 10, yy, T("IGUI_COL_AddOption"), function() o.alts[#o.alts + 1] = {} end, true, T("IGUI_COL_AddOptionTip"))
        yy = yy + fh() + 16
    end
    -- the picker: what the owner carries
    if self.pickFor and self.pickFor.oi == oi then
        self:txt(T("IGUI_COL_PickHead"), rx + 10, yy, C.accent)
        yy = yy + fh() + 4
        local types2 = {}
        for t in pairs(self.carriedN or {}) do types2[#types2 + 1] = t end
        table.sort(types2, function(a2, b2) return COL.typeName(a2) < COL.typeName(b2) end)
        local cell = 36
        local cols = math.max(1, math.floor((rw - 20) / (cell + 4)))
        local maxRows = math.max(1, math.floor((y + h - yy - 6) / (cell + 4)))
        for i, t in ipairs(types2) do
            if math.floor((i - 1) / cols) < maxRows then
                local cxx = rx + 10 + ((i - 1) % cols) * (cell + 4)
                local cyy = yy + math.floor((i - 1) / cols) * (cell + 4)
                self:rect(cxx, cyy, cell, cell, 0.8, C.bg)
                local tex = typeTex(t)
                if tex then self:drawTextureScaled(tex, cxx + 3, cyy + 3, cell - 6, cell - 6, 1, 1, 1, 1) end
                self:frame(cxx, cyy, cell, cell, 0.5, C.line)
                self:hit(cxx, cyy, cell, cell, function(win)
                    local a = o.alts[win.pickFor.ai]
                    if a and #a < 5 then a[#a + 1] = { k = "i", t = t, n = 1 } end
                    win.pickFor = nil
                end, COL.typeName(t))
            end
        end
        if #types2 == 0 then self:txt(T("IGUI_COL_PickNone"), rx + 10, yy, C.dim) end
    end
end

-- ------------------------------------------------------------------ guide tab
function W:renderGuide(x, y, w, h)
    local top = self:card(x, y, w, h, T("IGUI_COL_Tab_guide"))
    local yy = top
    for i = 1, 6 do
        yy = self:wrapText(T("IGUI_COL_Guide_" .. i), x + 12, yy, w - 24, i % 2 == 1 and C.text or C.dim) + 6
    end
    if COL.svNum("BuffMode", 1, 2) == 2 then
        self:wrapText(T("IGUI_COL_GuideMode2", tostring(COL.svNum("BuffMinutes", 1, 600)), tostring(COL.svNum("BuffCooldownMinutes", 0, 6000))), x + 12, yy, w - 24, C.gold)
    end
end

return WIN
