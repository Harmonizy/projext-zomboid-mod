--============================================================================
-- GTP Survivor Collection tab (client): a panel INSIDE the GTP guide window
-- (GTP 1.14.0, owner 2026-12-17: "put Survivor Collection into GTP's window
-- as a new tab"). Main tab "gCollect" > pages:
--   collection  categories (group chips), slots as item pictures, filters
--               all / missing / have / can hand in; click a carried new item
--               = hand it in; "Hand in all new"; the category's buff
--   exchange    survival points -> items (sandbox ExchangeList)
-- The GTP window's render shows this panel (a child, its own mouse and
-- drawing) only while one of these pages is open: COL.Window.attach(win, ...).
-- What is carried is looked at on opening, on Refresh and after our own
-- actions (owner's rule: lists refresh by a button, never by a timer).
--============================================================================

require "ISUI/ISPanel"
require "HARMONIEGardenToPlate/Collection/COL_Core"
local COL = HARMONIE_COL
local call, log = COL.call, COL.log

local W = ISPanel:derive("HARMONIE_COLWindow")
COL.Window = COL.Window or {}
local WIN = COL.Window
WIN.class = W
WIN.PAGES = { collection = true, exchange = true }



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

-- ------------------------------------------------------------------ open / attach
-- open the GTP window on a collection page
function WIN.open(player, tab)
    if not COL.SLOTS then COL.buildIndex() end
    tab = WIN.PAGES[tab or ""] and tab or "collection"
    if GTPGuide and GTPGuide.open then
        GTPGuide.open(player, nil, tab)
        log("Window", "GTP window opened on %s", tab)
    else
        log("Window", "GTP window not found -- cannot open the collection")
    end
end
-- called every frame by the GTP window's render: show the panel on a
-- collection page (x, y, w, h = the page area), hide it on any other page
function WIN.attach(win, page, x, y, w, h)
    local p = win.colPanel
    if not WIN.PAGES[page or ""] then
        if p and p:getIsVisible() then p:setVisible(false) end
        return
    end
    if not COL.SLOTS then COL.buildIndex() end
    if not p then
        p = W:new(x, y, w, h, win.player or (getPlayer and getPlayer()))
        p:initialise()
        win:addChild(p)
        win.colPanel = p
        WIN.instance = p
        p:lookAgain("open")
        COL.send("ask")
        log("Window", "collection panel made")
    end
    if p.x ~= x or p.y ~= y then p:setX(x); p:setY(y) end
    if p.width ~= w or p.height ~= h then p:setWidth(w); p:setHeight(h) end
    if p.tab ~= page then p.tab = page; p:lookAgain("page " .. tostring(page)) end
    if not p:getIsVisible() then p:setVisible(true); p:lookAgain("shown"); COL.send("ask") end
end
function WIN.close() end

function W:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.tab = "collection"
    o.cat = nil
    o.group = "all"
    o.filter = "all"
    o.scroll = {}
    o.hits = {}
    o.moveWithMouse = false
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
local TOP = 30
function W:prerender()
    self.hits = {}
    self.tip = nil
    local pts = COL.mine and COL.mine.pts or 0
    local ptxt = T("IGUI_COL_Points", tostring(pts))
    self:txt(ptxt, 4, 6, C.gold, UIFont.Medium)
    -- Refresh (owner's rule: a button, no timer) and a "?" with the guide
    self:button(self.width - 130, 2, T("IGUI_COL_Refresh"), function(win) win:lookAgain("Refresh"); COL.send("ask") end, true, T("IGUI_COL_RefreshTip"), 96)
    local guide = {}
    for i = 1, 4 do guide[#guide + 1] = T("IGUI_COL_Guide_" .. i) end
    if COL.svNum("BuffMode", 1, 2) == 2 then guide[#guide + 1] = T("IGUI_COL_GuideMode2", tostring(COL.svNum("BuffMinutes", 1, 600)), tostring(COL.svNum("BuffCooldownMinutes", 0, 6000))) end
    self:button(self.width - 28, 2, "?", nil, false, table.concat(guide, " "), 26)
end

function W:render()
    if COL.gen ~= self.lookGen then self:lookAgain("state changed") end
    local x, y, w, h = 0, TOP + 4, self.width, self.height - TOP - 4
    local ok, err = pcall(function()
        if self.tab == "exchange" then self:renderExchange(x, y, w, h)
        else self:renderCollection(x, y, w, h) end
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
        local tWide = math.min(420, tw(self.tip) + 16)
        local lines = 1 + math.floor(tw(self.tip) / 360)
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

return WIN
