--[[
    HARMONIE - TETRIS IS FUN: the window's warehouse views (client only, 1.2.0).

      * Stock view (toolbar button): every type found around you, how many in
        all and in how many containers; click a type to see where (locate /
        use as From). The search box filters it.
      * Rules view (toolbar button): the Smart Routing rules in order --
        on / off, the condition (a TIF search, click to edit), where they go
        (click to choose), up / down / delete; "+ from search" makes a rule
        of the search box and the To container; "Auto Learn" suggests rules
        from the To container. Under them the Minimum Reserve list.
      * Label editor (pane head tag button): a name, an icon and a colour.
      * Auto Learn review: tick the suggestions to keep, Save.
      * Item right click: keep N on me; send this type to the To container.
      * Action "Route": the From container's items go where the rules say.
]]--

require "HARMONIE_TIF/TIF_WindowGrid"
require "HARMONIE_TIF/TIF_Warehouse"

local TIF = HARMONIE_TIF
local call = TIF.call
local T = TIF.T
local W = TIFWindow
local SC, LB, RS, RT, ST, WH = TIF.Scan, TIF.Labels, TIF.Reserve, TIF.Routing, TIF.Stock, TIF.Warehouse
local C = W.GC

local TEX = "media/textures/TIF/"
local texCache = {}
local function tex(name)
    local t = texCache[name]
    if t == nil then
        t = getTexture and getTexture(TEX .. name .. ".png") or false
        texCache[name] = t or false
    end
    return t or nil
end
local function fontH() return getTextManager():getFontHeight(UIFont.Small) end
local function textW(s) return getTextManager():MeasureStringX(UIFont.Small, tostring(s or "")) end

-- ------------------------------------------------------------------ label chip
-- a container's picture: its label icon in the label colour, else its kind
function W:entryIcon(e, x, y, size, alpha)
    alpha = alpha or 1
    if e and e.label then
        local col = LB.colorOf(e.label)
        self:rect(x, y, size, size, col, 0.25 * alpha)
        self:border(x, y, size, size, col, 0.9 * alpha)
        local t = tex("tif_lbl_" .. tostring(e.label.icon or "box"))
        if t then self:drawTextureScaled(t, x + 2, y + 2, size - 4, size - 4, alpha, col[1], col[2], col[3]) end
        return
    end
    local t = tex(e and W.KIND_ICON[e.kind] or "tif_k_box")
    if t then self:drawTextureScaled(t, x, y, size, size, alpha, 1, 1, 1) end
end

-- a one-line text box of the game (ISTextBox); onOk(text)
function W:editText(title, default, onOk)
    if not ISTextBox then return end
    local bw, bh = 320, 120
    local core = getCore()
    local box = ISTextBox:new(math.floor(core:getScreenWidth() / 2 - bw / 2), math.floor(core:getScreenHeight() / 2 - bh / 2), bw, bh,
        title, default or "", self, function(target, button)
            if button and button.internal == "OK" then
                local ok, txt = pcall(function() return button.parent.entry:getText() end)
                if ok then onOk(tostring(txt or "")) end
            end
        end, self.playerNum)
    box:initialise()
    box:addToUIManager()
    pcall(function() box.entry:focus() end)
    self.textBox = box
    return box
end

local function smallBtn(self, id, icon, x, y, tipKey, off, data, size)
    return self:dataBtn(id, icon, x, y, tipKey, off, size or 18, data)
end

-- ------------------------------------------------------------------ stock view
function W:drawStock(x, y, w, h)
    self:rect(x, y, w, h, C.pane)
    local by = TIF.get("stockSort") or "name"
    local key = tostring(SC.gen) .. "|" .. tostring(self.qText) .. "|" .. by .. "|" .. tostring(LB.gen)
    if not self.stockCache or self.stockCache.key ~= key then
        self.stockCache = { key = key, rows = ST.build(self.qText or "", by) }
    end
    local rows = self.stockCache.rows
    -- head: summary + sort
    local items, places = 0, {}
    for _, r in ipairs(rows) do
        items = items + r.total
        for _, p in ipairs(r.places) do places[p.e] = true end
    end
    local np = 0
    for _ in pairs(places) do np = np + 1 end
    local headH = fontH() + 8
    self:rect(x, y, w, headH, C.head, 0.8)
    local sortLabel = T("IGUI_TIF_StockSort_" .. by)
    local sw = 22 + textW(sortLabel) + 8
    self:iconBtn("st:sort", "tif_sort", x + w - sw - 4, y + 1, "IGUI_TIF_Tip_StockSort", nil, 20, false, sortLabel)
    self:text(self:fitText(T("IGUI_TIF_StockSummary", tostring(#rows), tostring(items), tostring(np)), w - sw - 16), x + 6, y + 4, C.accent)
    local ly, lh = y + headH + 2, h - headH - 2
    if #rows == 0 then
        self:text(self:fitText(T((self.qText or "") ~= "" and "IGUI_TIF_NoMatch" or "IGUI_TIF_Empty"), w - 10), x + 6, ly + 4, C.dim)
        return
    end
    local isz = math.max(16, math.min(32, tonumber(TIF.get("iconSize")) or 24))
    local rowH, subH = isz + 6, fontH() + 8
    self.stockOpen = self.stockOpen or {}
    -- flatten: type rows + their places when open
    local flat = {}
    for _, r in ipairs(rows) do
        flat[#flat + 1] = { r = r, h = rowH }
        if self.stockOpen[r.key] then
            for _, p in ipairs(r.places) do flat[#flat + 1] = { r = r, p = p, h = subH } end
        end
    end
    local total = 0
    for _, f in ipairs(flat) do total = total + f.h end
    local maxScroll = math.max(0, total - lh)
    if (self.scroll.stock or 0) > maxScroll then self.scroll.stock = maxScroll end
    local off = self.scroll.stock or 0
    self.scrollBox = self.scrollBox or {}
    self.scrollBox.stock = { x = x, y = ly, w = w, h = lh, max = maxScroll }
    self:setStencilRect(x, ly, w, lh)
    self.clip = { x = x, y = ly, w = w, h = lh }
    local ry = ly - off
    for _, f in ipairs(flat) do
        if ry + f.h >= ly and ry <= ly + lh then
            local r = f.r
            if not f.p then
                local open = self.stockOpen[r.key]
                local tip = r.m.name .. "\n" .. r.m.ft .. "\n" .. T("IGUI_TIF_StockTip", tostring(r.total), tostring(#r.places))
                if r.reserve > 0 then tip = tip .. "\n" .. T("IGUI_TIF_ReserveTip", tostring(r.reserve)) end
                local over = self:hit("st:row", x + 2, ry, w - 10, f.h - 2, tip .. "\n" .. T("IGUI_TIF_StockHelp"), { r = r })
                self:rect(x + 2, ry, w - 10, f.h - 2, open and C.sel or (over and C.hover or C.row))
                if TIF.get("tierColours") and r.m.tier and TIF.TIER_COLOR[r.m.tier] then self:rect(x + 2, ry, 3, f.h - 2, TIF.TIER_COLOR[r.m.tier]) end
                local t = call(r.m.item, "getTex")
                if t then self:drawTextureScaledAspect(t, x + 7, ry + 2, isz, isz, 1, 1, 1, 1) end
                local right = x + w - 14
                local cnt = "x" .. r.total
                right = right - textW(cnt)
                self:text(cnt, right, ry + math.floor((f.h - fontH()) / 2), C.accent)
                local where = T("IGUI_TIF_InN", tostring(#r.places))
                right = right - 10 - textW(where)
                self:text(where, right, ry + math.floor((f.h - fontH()) / 2), C.dim)
                if r.reserve > 0 then
                    local kp = T("IGUI_TIF_KeepN", tostring(r.reserve))
                    right = right - 8 - textW(kp)
                    self:text(kp, right, ry + math.floor((f.h - fontH()) / 2), C.warn)
                end
                self:text(self:fitText((open and "- " or "+ ") .. r.m.name, right - (x + isz + 12) - 6), x + isz + 12, ry + math.floor((f.h - fontH()) / 2), C.text)
            else
                local p = f.p
                local e = p.e
                local over = self:hit("st:place", x + 24, ry, w - 32, f.h - 2, self:entryTip(e) .. "\n" .. T("IGUI_TIF_StockPlaceHelp"), { e = e })
                self:rect(x + 24, ry, w - 32, f.h - 2, over and C.hover or C.pane)
                self:entryIcon(e, x + 28, ry + 2, f.h - 6, e.reach and 1 or 0.5)
                local dist = e.carried and "" or string.format("  %.1f", e.dist or 0)
                local cnt = "x" .. p.n
                self:text(cnt, x + w - 70 - textW(cnt), ry + 3, C.accent)
                self:text(self:fitText(e.name .. dist, w - 150), x + 28 + f.h, ry + 3, (e.reach or e.carried) and C.text or C.dim)
                smallBtn(self, "st:locate", "tif_locate", x + w - 56, ry + 1, "IGUI_TIF_Tip_Locate", nil, { e = e })
                smallBtn(self, "st:source", "tif_arrow", x + w - 34, ry + 1, "IGUI_TIF_UseAsSource", nil, { e = e })
            end
        end
        ry = ry + f.h
    end
    self:clearStencilRect()
    self.clip = nil
end

-- ------------------------------------------------------------------ rules view
function W:drawRules(x, y, w, h)
    self:rect(x, y, w, h, C.pane)
    local rules = RT.rules()
    local d = self:dstEntry()
    local headH = fontH() * 2 + 14
    self:rect(x, y, w, headH, C.head, 0.8)
    -- buttons: + from search, Auto Learn (on the To container)
    local q = TIF.trim(self.qText or "")
    local addOff = (q == "" and "IGUI_TIF_Why_NoQuery") or ((not d or not d.lid) and "IGUI_TIF_Why_NoTargetId") or nil
    local learnOff = (not d or not d.lid) and "IGUI_TIF_Why_NoTargetId" or ((d.unsearched or (d.n or 0) == 0) and "IGUI_TIF_Why_NothingToLearn") or nil
    local lw = 22 + textW(T("IGUI_TIF_Learn")) + 8
    local aw = 22 + textW(T("IGUI_TIF_AddRule")) + 8
    self:iconBtn("rt:learn", "tif_learn", x + w - lw - 4, y + 3, "IGUI_TIF_Tip_Learn", learnOff, 20, false, T("IGUI_TIF_Learn"))
    self:iconBtn("rt:add", "tif_plus", x + w - lw - aw - 8, y + 3, "IGUI_TIF_Tip_AddRule", addOff, 20, false, T("IGUI_TIF_AddRule"))
    self:text(self:fitText(T("IGUI_TIF_RulesTitle"), w - lw - aw - 22), x + 6, y + 4, C.accent)
    -- fallback tick
    local fb = TIF.get("routeFallback") ~= false
    local fy = y + fontH() + 10
    self:hit("rt:fallback", x + 6, fy - 2, w - 12, fontH() + 2, T("IGUI_TIF_Set_routeFallback") .. "\n" .. T("IGUI_TIF_SetTip_routeFallback"))
    self:rect(x + 6, fy, 12, 12, fb and C.accent or C.btn)
    self:border(x + 6, fy, 12, 12, C.border)
    self:text(self:fitText(T("IGUI_TIF_Set_routeFallback"), w - 30), x + 22, fy - 1, C.text)
    if not TIF.sv("AllowSmartRouting") then
        self:text(self:fitText(T("IGUI_TIF_Why_AdminOff"), w / 2), x + w / 2, fy - 1, C.warn)
    end
    local ly, lh = y + headH + 2, h - headH - 2
    local rowH = fontH() + 10
    local reserves = RS.list()
    local lines = {}
    for i, r in ipairs(rules) do lines[#lines + 1] = { kind = "rule", i = i, r = r } end
    if #rules == 0 then lines[#lines + 1] = { kind = "hint", text = T("IGUI_TIF_NoRules") } end
    lines[#lines + 1] = { kind = "head", text = T("IGUI_TIF_ReserveTitle") }
    for _, rv in ipairs(reserves) do lines[#lines + 1] = { kind = "reserve", rv = rv } end
    if #reserves == 0 then lines[#lines + 1] = { kind = "hint", text = T("IGUI_TIF_NoReserve") } end
    local total = #lines * rowH
    local maxScroll = math.max(0, total - lh)
    if (self.scroll.rules or 0) > maxScroll then self.scroll.rules = maxScroll end
    local off = self.scroll.rules or 0
    self.scrollBox = self.scrollBox or {}
    self.scrollBox.rules = { x = x, y = ly, w = w, h = lh, max = maxScroll }
    self:setStencilRect(x, ly, w, lh)
    self.clip = { x = x, y = ly, w = w, h = lh }
    local carried = RS.carried()
    for li, ln in ipairs(lines) do
        local ry = ly + (li - 1) * rowH - off
        if ry + rowH >= ly and ry <= ly + lh then
            if ln.kind == "head" then
                self:text(ln.text, x + 6, ry + 5, C.accent)
            elseif ln.kind == "hint" then
                self:text(self:fitText(ln.text, w - 16), x + 10, ry + 5, C.dim)
            elseif ln.kind == "rule" then
                local r, i = ln.r, ln.i
                self:rect(x + 2, ry, w - 10, rowH - 2, C.row)
                -- on / off
                self:hit("rt:toggle", x + 6, ry + 4, 14, 14, T("IGUI_TIF_Tip_RuleOn"), { i = i })
                self:rect(x + 6, ry + 5, 12, 12, r.on and C.accent or C.btn)
                self:border(x + 6, ry + 5, 12, 12, C.border)
                self:text(tostring(i) .. ".", x + 24, ry + 5, C.dim)
                -- buttons on the right
                local bx = x + w - 12
                bx = bx - 18; smallBtn(self, "rt:del", "tif_trash", bx, ry + 2, "IGUI_TIF_Tip_RuleDelete", nil, { i = i })
                bx = bx - 20; smallBtn(self, "rt:down", "tif_down", bx, ry + 2, "IGUI_TIF_Tip_RuleDown", i == #rules and "IGUI_TIF_Why_Last" or nil, { i = i })
                bx = bx - 20; smallBtn(self, "rt:up", "tif_up", bx, ry + 2, "IGUI_TIF_Tip_RuleUp", i == 1 and "IGUI_TIF_Why_First" or nil, { i = i })
                -- condition | target
                local te = WH.entryById(r.target)
                local qx = x + 44
                local room = bx - qx - 8
                local qw = math.floor(room * 0.5)
                local qtip = T("IGUI_TIF_Tip_RuleQuery") .. "\n" .. r.q
                local over = self:hit("rt:query", qx, ry + 1, qw, rowH - 4, qtip, { i = i })
                if over then self:rect(qx, ry + 1, qw, rowH - 4, C.hover) end
                self:text(self:fitText(r.q, qw - 4), qx + 2, ry + 5, r.on and C.text or C.dim)
                local ax = qx + qw + 2
                local ar = tex("tif_arrow")
                if ar then self:drawTextureScaled(ar, ax, ry + 5, 12, 12, 0.8, 1, 1, 1) end
                local tx = ax + 16
                local tw = bx - tx - 6
                local where = te and (te.carried and "" or string.format("  %.0f", te.dist or 0)) or ("  " .. T("IGUI_TIF_Away"))
                local ttip = T("IGUI_TIF_Tip_RuleTarget") .. "\n" .. tostring(te and te.name or r.tname) .. (te and "" or ("\n" .. T("IGUI_TIF_AwayTip")))
                local over2 = self:hit("rt:target", tx, ry + 1, tw, rowH - 4, ttip, { i = i })
                if over2 then self:rect(tx, ry + 1, tw, rowH - 4, C.hover) end
                self:entryIcon(te or { kind = "box", label = LB.get(r.target) }, tx + 1, ry + 3, rowH - 8, te and 1 or 0.5)
                self:text(self:fitText((te and te.name or r.tname) .. where, tw - rowH), tx + rowH - 2, ry + 5, te and C.text or C.dim)
            elseif ln.kind == "reserve" then
                local rv = ln.rv
                self:rect(x + 2, ry, w - 10, rowH - 2, C.row)
                local have = carried[rv.ft] or 0
                local bx = x + w - 12
                bx = bx - 18; smallBtn(self, "rs:del", "tif_trash", bx, ry + 2, "IGUI_TIF_Tip_ReserveDelete", nil, { rv = rv })
                bx = bx - 20; smallBtn(self, "rs:plus", "tif_plus", bx, ry + 2, "IGUI_TIF_Tip_ReservePlus", nil, { rv = rv })
                local nTxt = tostring(rv.n)
                bx = bx - 6 - textW(nTxt); self:text(nTxt, bx, ry + 5, C.warn)
                bx = bx - 22; smallBtn(self, "rs:minus", "tif_mini", bx, ry + 2, "IGUI_TIF_Tip_ReserveMinus", nil, { rv = rv })
                local haveTxt = T("IGUI_TIF_ReserveHave", tostring(have))
                bx = bx - 8 - textW(haveTxt)
                self:text(haveTxt, bx, ry + 5, have >= rv.n and C.good or C.bad)
                self:hit("rs:row", x + 6, ry, bx - x - 10, rowH - 2, rv.name .. "\n" .. rv.ft .. "\n" .. T("IGUI_TIF_ReserveTip", tostring(rv.n)), { rv = rv })
                self:text(self:fitText(rv.name, bx - x - 16), x + 10, ry + 5, C.text)
            end
        end
    end
    self:clearStencilRect()
    self.clip = nil
end

-- ------------------------------------------------------------------ label editor (overlay)
function W:openLabel(side)
    local e = (side == "src") and self:srcEntry() or self:dstEntry()
    if not e or not e.lid then self:say(T("IGUI_TIF_Why_NoLabel"), C.warn); return end
    self.preview = { op = "label", e = e, lid = e.lid }
    TIF.log("Window", "label editor: %s (%s)", tostring(e.baseName or e.name), tostring(e.lid))
end

function W:drawLabelEditor()
    local p = self.preview
    local x, y, bw, bh = self:previewBox(440, 290)
    local e = p.e
    local l = LB.get(p.lid)
    self:text(self:fitText(T("IGUI_TIF_LabelTitle", e.baseName or e.name), bw - 16), x + 8, y + 6, C.accent)
    -- the label as it looks
    local py = y + 12 + fontH()
    self:entryIcon({ kind = e.kind, label = l }, x + 10, py, 28)
    local shown = (l and l.name ~= "") and l.name or (e.baseName or e.name)
    self:drawText(shown, x + 46, py + 4, C.text[1], C.text[2], C.text[3], 1, UIFont.Medium)
    local rw = 22 + textW(T("IGUI_TIF_Rename")) + 8
    self:iconBtn("lb:rename", "tif_edit", x + bw - rw - 10, py + 3, "IGUI_TIF_Tip_Rename", nil, 22, false, T("IGUI_TIF_Rename"))
    -- icons
    local iy = py + 40
    self:text(T("IGUI_TIF_LabelIcon"), x + 10, iy, C.dim)
    iy = iy + fontH() + 2
    local col = LB.colorOf(l)
    local ix = x + 10
    for _, name in ipairs(LB.ICONS) do
        if ix + 30 > x + bw - 8 then ix = x + 10; iy = iy + 32 end
        local active = l and l.icon == name
        local over = self:hit("lb:icon", ix, iy, 28, 28, T("IGUI_TIF_LabelIcon_" .. name), { icon = name })
        self:rect(ix, iy, 28, 28, active and C.sel or (over and C.hover or C.btn))
        self:border(ix, iy, 28, 28, active and col or C.border, active and 1 or 0.5)
        local t = tex("tif_lbl_" .. name)
        if t then self:drawTextureScaled(t, ix + 3, iy + 3, 22, 22, 1, col[1], col[2], col[3]) end
        ix = ix + 31
    end
    -- colours
    local cy = iy + 36
    self:text(T("IGUI_TIF_LabelColour"), x + 10, cy, C.dim)
    cy = cy + fontH() + 2
    for i, c in ipairs(LB.COLORS) do
        local cx = x + 10 + (i - 1) * 30
        local active = l and l.color == i
        self:hit("lb:color", cx, cy, 26, 22, T("IGUI_TIF_LabelColour"), { color = i })
        self:rect(cx, cy, 26, 22, c)
        self:border(cx, cy, 26, 22, active and { 1, 1, 1 } or { 0, 0, 0 }, 1)
        if active then self:border(cx + 1, cy + 1, 24, 20, { 1, 1, 1 }, 1) end
    end
    local by = y + bh - 28
    self:iconBtn("lb:remove", "tif_trash", x + 8, by, "IGUI_TIF_Tip_LabelRemove", (not l) and "IGUI_TIF_Why_NoLabelYet" or nil, 22, false, T("IGUI_TIF_LabelRemove"))
    self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Close"))
end

-- ------------------------------------------------------------------ auto learn review (overlay)
function W:openLearn()
    local d = self:dstEntry()
    if not d or not d.lid then self:say(T("IGUI_TIF_Why_NoTargetId"), C.warn); return end
    self.preview = { op = "learn", e = d, list = RT.learn(d) }
end

function W:drawLearn()
    local p = self.preview
    local x, y, bw, bh = self:previewBox(460, 300)
    local e = p.e
    self:text(self:fitText(T("IGUI_TIF_LearnTitle", e.name), bw - 16), x + 8, y + 6, C.accent)
    local hint = T("IGUI_TIF_LearnHint")
    local ly = y + 10 + fontH()
    for i, l in ipairs(W.wrapLine(hint, bw - 20)) do
        if i > 2 then break end
        self:text(l, x + 10, ly, C.dim)
        ly = ly + fontH()
    end
    ly = ly + 4
    local rowH = fontH() + 10
    if #p.list == 0 then
        self:text(self:fitText(T("IGUI_TIF_LearnNone"), bw - 20), x + 10, ly + 4, C.warn)
    end
    for i, s in ipairs(p.list) do
        local ry = ly + (i - 1) * rowH
        if ry + rowH > y + bh - 34 then break end
        local over = self:hit("ln:tick", x + 8, ry, bw - 16, rowH - 2, T("IGUI_TIF_LearnWhy_" .. tostring(s.why)) .. "\n" .. T("IGUI_TIF_Tip_LearnTick"), { i = i })
        self:rect(x + 8, ry, bw - 16, rowH - 2, over and C.hover or C.row)
        self:rect(x + 12, ry + 5, 12, 12, s.on and C.accent or C.btn)
        self:border(x + 12, ry + 5, 12, 12, C.border)
        local mt = T("IGUI_TIF_LearnMatches", tostring(s.n))
        self:text(mt, x + bw - 16 - textW(mt), ry + 5, C.dim)
        self:text(self:fitText(s.q, bw - 60 - textW(mt)), x + 30, ry + 5, C.text)
    end
    local by = y + bh - 28
    local any = false
    for _, s in ipairs(p.list) do if s.on then any = true end end
    self:iconBtn("ln:save", "tif_check", x + 8, by, "IGUI_TIF_Tip_LearnSave", (not any) and "IGUI_TIF_Why_NothingTicked" or nil, 22, false, T("IGUI_TIF_LearnSave"))
    self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Cancel"))
end

-- ------------------------------------------------------------------ choosing a rule's target
function W:targetMenu(i)
    local ctx = ISContextMenu.get(self.playerNum, getMouseX(), getMouseY())
    for _, e in ipairs(self:entries()) do
        if e.lid then
            local label = e.name .. (e.carried and "" or string.format("  (%.0f)", e.dist or 0))
            ctx:addOption(label, self, function() RT.setTarget(i, e.lid, e.name) end)
        end
    end
    return ctx
end

-- item right click: keep N on me / send this type to the To container
function W:warehouseRowMenu(ctx, r)
    local m = r.m
    local cur = RS.get(m.ft)
    local opt = ctx:addOption(T("IGUI_TIF_KeepMenu", tostring(cur)))
    local sub = ctx:getNew(ctx)
    ctx:addSubMenu(opt, sub)
    for _, n in ipairs(RS.STEPS) do
        sub:addOption((n == 0 and T("IGUI_TIF_KeepNone") or tostring(n)) .. ((n == cur) and "  *" or ""), self, function()
            RS.set(m.ft, n, m.name)
            self:say(n == 0 and T("IGUI_TIF_ReserveOff", m.name) or T("IGUI_TIF_ReserveSet", tostring(n), m.name), C.accent)
        end)
    end
    local d = self:dstEntry()
    if d and d.lid and TIF.sv("AllowSmartRouting") then
        ctx:addOption(T("IGUI_TIF_RuleForType", d.name), self, function()
            local rule, why = RT.add("type:" .. m.ft, d.lid, d.name, "row menu")
            self:say(rule and T(why == "same" and "IGUI_TIF_RuleSame" or "IGUI_TIF_RuleAdded", rule.q, d.name) or T("IGUI_TIF_RuleFull"), rule and C.accent or C.warn)
        end)
    end
end

-- ------------------------------------------------------------------ clicks
function W:warehouseClick(r)
    local id = r.id
    local d = r.data or {}
    if id == "view:stock" or id == "view:rules" then
        local v = id:sub(6)
        self.view = (self.view == v) and "main" or v
        TIF.log("Window", "view: %s", self.view)
        return true
    end
    if id:sub(1, 3) ~= "st:" and id:sub(1, 3) ~= "rt:" and id:sub(1, 3) ~= "rs:" then return false end
    if d.off then self:say(T(d.off), C.warn); return true end
    if id == "st:sort" then
        TIF.set("stockSort", (TIF.get("stockSort") == "count") and "name" or "count")
    elseif id == "st:row" then
        self.stockOpen = self.stockOpen or {}
        self.stockOpen[d.r.key] = not self.stockOpen[d.r.key] or nil
    elseif id == "st:locate" then
        self.view = "main"
        self:locate(d.e)
    elseif id == "st:source" or id == "st:place" then
        self:setEnd("src", d.e.c)
        self.view = "main"
    elseif id == "rt:add" then
        local dd = self:dstEntry()
        local rule, why = RT.add(self.qText or "", dd and dd.lid, dd and dd.name, "from search")
        if rule then self:say(T(why == "same" and "IGUI_TIF_RuleSame" or "IGUI_TIF_RuleAdded", rule.q, dd.name), C.accent)
        else self:say(T("IGUI_TIF_RuleFull"), C.warn) end
    elseif id == "rt:learn" then self:openLearn()
    elseif id == "rt:fallback" then TIF.set("routeFallback", not (TIF.get("routeFallback") ~= false))
    elseif id == "rt:toggle" then RT.toggle(d.i)
    elseif id == "rt:up" then RT.moveRule(d.i, -1)
    elseif id == "rt:down" then RT.moveRule(d.i, 1)
    elseif id == "rt:del" then RT.remove(d.i)
    elseif id == "rt:query" then
        local rule = RT.rules()[d.i]
        if rule then self:editText(T("IGUI_TIF_EditRule"), rule.q, function(txt) RT.setQuery(d.i, txt) end) end
    elseif id == "rt:target" then self:targetMenu(d.i)
    elseif id == "rs:plus" then RS.set(d.rv.ft, d.rv.n + 1, d.rv.name)
    elseif id == "rs:minus" then RS.set(d.rv.ft, d.rv.n - 1, d.rv.name)
    elseif id == "rs:del" then RS.set(d.rv.ft, 0, d.rv.name)
    end
    return true
end

local oldPreviewClick = W.previewClick
function W:previewClick(r)
    local p = self.preview
    if not p or (p.op ~= "label" and p.op ~= "learn") then return oldPreviewClick(self, r) end
    if not r then return true end
    local d = r.data or {}
    if r.id == "pv:cancel" then
        self.preview = nil
    elseif d.off then
        self:say(T(d.off), C.warn)
    elseif r.id == "lb:icon" then LB.set(p.lid, { icon = d.icon }, "icon")
    elseif r.id == "lb:color" then LB.set(p.lid, { color = d.color }, "colour")
    elseif r.id == "lb:remove" then LB.remove(p.lid)
    elseif r.id == "lb:rename" then
        local l = LB.get(p.lid)
        self:editText(T("IGUI_TIF_Rename"), l and l.name or (p.e.baseName or p.e.name), function(txt) LB.set(p.lid, { name = txt }, "rename") end)
    elseif r.id == "ln:tick" then
        local s = p.list[d.i]
        if s then s.on = not s.on end
    elseif r.id == "ln:save" then
        local n = 0
        for _, s in ipairs(p.list) do
            if s.on and RT.add(s.q, p.e.lid, p.e.name, "auto learn") then n = n + 1 end
        end
        self.preview = nil
        self:say(T("IGUI_TIF_LearnSaved", tostring(n), p.e.name), C.good)
    end
    return true
end

return W
