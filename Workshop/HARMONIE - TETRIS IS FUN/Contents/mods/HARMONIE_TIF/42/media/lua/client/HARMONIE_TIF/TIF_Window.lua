--[[
    HARMONIE - TETRIS IS FUN: the window (client only).

    Three modes (header button / setting "mode"):
      mini      the header + one row: source -> target and the move buttons
      compact   (default) source and target side by side, their items,
                every move tool
      expanded  + a list of every container found (left click = source,
                right click = target) with its distance, reach and Tetris
                search state
    Typing in the search box turns the source side into results from EVERY
    container found (each row says where it lies and how far); the locate
    button marks that container in the list and shows where it is.

    Everything is drawn by this panel (pictures, colours, hover text; few
    words). Each button explains itself and, when it cannot be used, why.
    The window scans only while it is open and not hidden / mini.
]]--

require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "ISUI/ISContextMenu"
require "ISUI/ISToolTip"
require "HARMONIE_TIF/TIF_Search"
require "HARMONIE_TIF/TIF_Transfer"
require "HARMONIE_TIF/TIF_Pack"
require "HARMONIE_TIF/TIF_Refill"
require "HARMONIE_TIF/TIF_Warehouse"

local TIF = HARMONIE_TIF
local call = TIF.call
local T = TIF.T
local SC, SE, PL, Q = TIF.Scan, TIF.Search, TIF.Plan, TIF.Queue

TIFWindow = ISPanel:derive("TIFWindow")
local W = TIFWindow
TIF.Window = W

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

local C = {
    bg = { 0.07, 0.08, 0.10, 0.95 }, head = { 0.10, 0.20, 0.24 }, border = { 0.30, 0.75, 0.70 },
    pane = { 0.11, 0.12, 0.15 }, row = { 0.14, 0.15, 0.18 }, hover = { 0.20, 0.30, 0.32 }, sel = { 0.18, 0.42, 0.40 },
    text = { 0.92, 0.94, 0.95 }, dim = { 0.62, 0.66, 0.70 }, accent = { 0.36, 0.86, 0.74 },
    good = { 0.45, 0.85, 0.45 }, bad = { 0.95, 0.40, 0.35 }, warn = { 1.0, 0.75, 0.30 }, btn = { 0.16, 0.22, 0.25 },
}
local HEAD_H, TOOL_H, ACT_H, PAD = 24, 26, 30, 6

local function fontH() return getTextManager():getFontHeight(UIFont.Small) end
local function textW(s) return getTextManager():MeasureStringX(UIFont.Small, tostring(s or "")) end
local function fit(s, w)
    s = tostring(s or "")
    if textW(s) <= w then return s end
    -- cut whole letters (a Thai letter keeps its vowel / tone marks)
    local ch = TIF.clusters(s)
    local n = #ch
    local cut = s
    while n > 0 do
        cut = table.concat(ch, "", 1, n)
        if textW(cut .. "..") <= w then break end
        n = n - 1
    end
    if n == 0 then cut = "" end
    return cut .. ".."
end
local function inside(r, x, y) return r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

-- ------------------------------------------------------------------ create
function W:new(player)
    local s = TIF.settings
    local w, h = math.max(420, tonumber(s.w) or 560), math.max(300, tonumber(s.h) or 430)
    local x, y = tonumber(s.x) or -1, tonumber(s.y) or -1
    local core = getCore()
    if not TIF.get("rememberPos") or x < 0 or y < 0 or x > core:getScreenWidth() - 60 or y > core:getScreenHeight() - 40 then
        x = math.floor((core:getScreenWidth() - w) / 2)
        y = math.floor((core:getScreenHeight() - h) / 2)
    end
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.playerNum = tonumber(call(player, "getPlayerNum")) or 0
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.moveWithMouse = false
    o.mode = TIF.get("mode")
    if o.mode ~= "mini" and o.mode ~= "expanded" then o.mode = "compact" end
    o.view = "main"              -- main | settings
    o.sel = {}                   -- selected row keys
    o.scroll = { src = 0, dst = 0, list = 0, set = 0 }
    o.hits = {}
    o.tip = nil
    o.preview = nil
    o.located = nil
    o.gridView = { src = false, dst = false }   -- a pane shows its Tetris grid (TIF_WindowGrid)
    return o
end

function W:createChildren()
    ISPanel.createChildren(self)
    local box = ISTextEntryBox:new("", PAD + 22, HEAD_H + 3, 200, TOOL_H - 6)
    box:initialise()
    box:instantiate()
    box.font = UIFont.Small
    pcall(function() box:setClearButton(true) end)
    pcall(function() box.javaObject:setTextColor(ColorInfo.new(0.95, 0.95, 0.95, 1)) end)
    self:addChild(box)
    self.lastTyped = ""
    self.searchBox = box
end

function W:searchText()
    local b = self.searchBox
    local ok, t = pcall(function() return b and b:getText() end)
    return ok and TIF.trim(t or "") or ""
end
function W:onSearchChanged()
    self.searchAt = TIF.now() + 200     -- debounce
end

-- ------------------------------------------------------------------ data
function W:entries() return SC.list or {} end

function W:pickDefaults()
    local list = self:entries()
    if not self.src or not SC.entryOf(self.src) then
        self.src = list[1] and list[1].c or nil
    end
    if not self.dst or not SC.entryOf(self.dst) or self.dst == self.src then
        self.dst = nil
        for _, e in ipairs(list) do
            if e.reach and not e.carried and e.kind ~= "floor" and not e.unsearched then self.dst = e.c; break end
        end
        if not self.dst then
            for _, e in ipairs(list) do if e.c ~= self.src and e.reach then self.dst = e.c; break end end
        end
    end
end

function W:srcEntry() return self.src and SC.entryOf(self.src) end
function W:dstEntry() return self.dst and SC.entryOf(self.dst) end

-- rows of a side (grouped, sorted; search results on the source side)
function W:rowsOf(side)
    local gen = SC.gen .. "|" .. tostring(self.src) .. "|" .. tostring(self.dst) .. "|" .. tostring(self.qText) .. "|" .. tostring(TIF.get("sortBy")) .. tostring(TIF.get("sortDesc"))
    self.rowCache = self.rowCache or {}
    local c = self.rowCache[side]
    if c and c.gen == gen then return c.rows, c.searching end
    local rows, searching = {}, false
    if side == "src" and self.qText and self.qText ~= "" then
        searching = true
        local found = SE.filter(SC.allItems(), self.qText)
        SE.sort(found, TIF.get("sortBy"), TIF.get("sortDesc"))
        -- group by type + container
        local byKey = {}
        for _, m in ipairs(found) do
            local k = m.groupKey .. "@" .. tostring(m.cont)
            local r = byKey[k]
            if not r then r = { m = m, items = {}, count = 0, key = k, entry = m.entry }; byKey[k] = r; rows[#rows + 1] = r end
            r.items[#r.items + 1] = m
            r.count = r.count + 1
        end
    else
        local e = side == "src" and self:srcEntry() or self:dstEntry()
        if e then
            local items = {}
            for _, m in ipairs(e.items or {}) do items[#items + 1] = m end
            SE.sort(items, TIF.get("sortBy"), TIF.get("sortDesc"))
            rows = SE.group(items)
            for _, r in ipairs(rows) do r.key = r.key .. "@" .. tostring(e.c); r.entry = e end
        end
    end
    self.rowCache[side] = { gen = gen, rows = rows, searching = searching }
    return rows, searching
end

-- the selected items (source side), grouped by their container entry
function W:selectedBySource()
    local rows = self:rowsOf("src")
    local out, n = {}, 0
    for _, r in ipairs(rows) do
        if self.sel[r.key] then
            local e = r.entry
            local g = out[e]
            if not g then g = {}; out[e] = g end
            for _, m in ipairs(r.items) do g[#g + 1] = m; n = n + 1 end
        end
    end
    return out, n
end

-- ------------------------------------------------------------------ actions
function W:reasonCant(op)
    if not TIF.sv("EnableTIF") then return "IGUI_TIF_Why_Off" end
    if Q.running then return "IGUI_TIF_Why_Busy" end
    if SC.busy then return "IGUI_TIF_Why_Scanning" end
    if op == "quick" then
        if not TIF.sv("AllowQuickStackNearby") then return "IGUI_TIF_Why_AdminOff" end
        return nil
    end
    if op == "route" then
        if not TIF.Routing then return "IGUI_TIF_Why_Off" end
        local w = TIF.Routing.whyNot(self:srcEntry())
        return w and ("IGUI_TIF_Why_" .. w) or nil
    end
    if op == "selected" then
        local _, n = self:selectedBySource()
        if n == 0 then return "IGUI_TIF_Why_NoSelection" end
    end
    local s, d = self:srcEntry(), self:dstEntry()
    if op ~= "selected" and not s then return "IGUI_TIF_Why_NoSource" end
    if not d then return "IGUI_TIF_Why_NoTarget" end
    if s and s.c == d.c and op ~= "selected" then return "IGUI_TIF_Why_Same" end
    if d.unsearched then return "IGUI_TIF_Why_Unsearched" end
    if op ~= "selected" and s.unsearched then return "IGUI_TIF_Why_Unsearched" end
    if op == "matching" and TIF.get("fillStackOnly") and not d.tetris then return "IGUI_TIF_Why_NoTetris" end
    return nil
end

function W:makePlan(op)
    local fillOnly = TIF.get("fillStackOnly")
    if op == "route" then return TIF.Routing.plan(self:srcEntry(), self.player) end
    if op == "quick" then
        local sources = {}
        for _, e in ipairs(self:entries()) do
            if e.kind == "inv" or (e.carried and TIF.get("scanNested") and e.kind == "bag") then sources[#sources + 1] = e end
        end
        return PL.make("quick", { sources = sources, fillOnly = fillOnly, player = self.player })
    end
    if op == "selected" then
        local merged = { op = "selected", moves = {}, prot = {}, nospace = {}, skipped = {}, why = {} }
        local by = self:selectedBySource()
        for e, items in pairs(by) do
            local p = PL.make("selected", { src = e, dst = self:dstEntry(), items = items, player = self.player })
            for _, k in ipairs({ "moves", "prot", "nospace", "skipped" }) do
                for _, v in ipairs(p[k] or {}) do merged[k][#merged[k] + 1] = v end
            end
            for k, v in pairs(p.why or {}) do merged.why[k] = (merged.why[k] or 0) + v end
            merged.err = merged.err or p.err
        end
        return merged
    end
    return PL.make(op, { src = self:srcEntry(), dst = self:dstEntry(), fillOnly = fillOnly, player = self.player })
end

function W:doAction(op)
    local why = self:reasonCant(op)
    if why then self:say(T(why), C.warn); return end
    local plan = self:makePlan(op)
    if plan.err then self:say(T("IGUI_TIF_Why_" .. plan.err), C.warn); return end
    TIF.log("Window", "%s: plan %d move(s), %d protected, %d no room", op, #plan.moves, #plan.prot, #plan.nospace)
    if #plan.moves == 0 then
        self:say(T("IGUI_TIF_NothingToMove"), C.warn)
        self.preview = { plan = plan, op = op, nothing = true }
        return
    end
    local over = tonumber(TIF.get("previewOver")) or 10
    if over >= 0 and #plan.moves > over then
        self.preview = { plan = plan, op = op }
        return
    end
    self:run(plan)
end

function W:run(plan)
    if Q.start(self.player, plan) then
        self.sel = {}
        self:say(T("IGUI_TIF_Started", tostring(#plan.moves)), C.accent)
    end
end

function W:say(text, col)
    self.msg = { text = text, col = col or C.text, at = TIF.now() }
end

Q.onDone = function(r, why)
    local w = TIF.instance
    if not w then return end
    local col = (r.moved == r.total) and C.good or C.warn
    w:say(T("IGUI_TIF_Done", tostring(r.moved), tostring(r.total), tostring(r.nospace + r.failed), tostring(r.prot), tostring(r.far)), col)
end

-- ------------------------------------------------------------------ drawing helpers
function W:rect(x, y, w, h, c, a) self:drawRect(x, y, w, h, a or c[4] or 1, c[1], c[2], c[3]) end
function W:border(x, y, w, h, c, a) self:drawRectBorder(x, y, w, h, a or 1, c[1], c[2], c[3]) end
function W:text(s, x, y, c, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, UIFont.Small) end
function W:textR(s, x, y, c) self:drawTextRight(tostring(s), x, y, c[1], c[2], c[3], 1, UIFont.Small) end

-- a hit area; tip = hover text (key or text), why = reason it is off
function W:hit(id, x, y, w, h, tip, data)
    local r = { id = id, x = x, y = y, w = w, h = h, tip = tip, data = data, clip = self.clip }
    -- a row scrolled out of its list is drawn under the stencil: it must not
    -- catch clicks meant for what is really there (header, buttons)
    local c = self.clip
    if c and (y + h <= c.y or y >= c.y + c.h or x + w <= c.x or x >= c.x + c.w) then return false end
    self.hits[#self.hits + 1] = r
    if inside(r, self:getMouseX(), self:getMouseY()) and inside(self.clip or r, self:getMouseX(), self:getMouseY()) then
        self.hover = r
        if tip then self.tip = tip end
        return true
    end
    return false
end

-- an icon button; off = reason key (greyed, still explains)
function W:iconBtn(id, icon, x, y, tipKey, off, size, active, label)
    size = size or 20
    local w = size
    if label then w = size + textW(label) + 8 end
    local tip = T(tipKey)
    if off then tip = tip .. "\n" .. T("IGUI_TIF_CantNow") .. " " .. T(off) end
    local over = self:hit(id, x, y, w, size, tip, { off = off })
    local bg = active and C.sel or (over and not off and C.hover or C.btn)
    self:rect(x, y, w, size, bg)
    self:border(x, y, w, size, off and C.dim or C.border, off and 0.4 or 0.8)
    local t = tex(icon)
    local a = off and 0.35 or 1
    if t then self:drawTextureScaled(t, x + 2, y + 2, size - 4, size - 4, a, 1, 1, 1) end
    if label then self:text(label, x + size + 2, y + math.floor((size - fontH()) / 2), off and C.dim or C.text) end
    return w
end

-- ------------------------------------------------------------------ render
function W:prerender()
    -- window frame
    self:rect(0, 0, self.width, self.height, C.bg, 0.95)
    self:border(0, 0, self.width, self.height, C.border, 0.9)
end

function W:render()
    self.hits, self.tip, self.hover, self.clip = {}, nil, nil, nil
    -- the search box is read every frame; a change waits 200 ms (debounce)
    local typed = self:searchText()
    if typed ~= self.lastTyped then
        self.lastTyped = typed
        self:onSearchChanged()
    end
    if self.searchAt and TIF.now() >= self.searchAt then
        self.searchAt = nil
        self.qText = self:searchText()
        self.scroll.src = 0
        if self.qText ~= "" then TIF.debug("Search", "query: %s", self.qText) end
    end
    self:pickDefaults()
    self:drawHeader()
    if self.mode == "mini" then
        self.searchBox:setVisible(false)
        self:drawMini()
    elseif self.view == "settings" then
        self.searchBox:setVisible(false)
        self:drawSettings(PAD, HEAD_H + 4, self.width - PAD * 2, self.height - HEAD_H - 10)
    elseif (self.view == "stock" and self.drawStock) or (self.view == "rules" and self.drawRules) then
        -- warehouse views (TIF_WindowStock): the search box filters the stock /
        -- makes a rule
        self.searchBox:setVisible(true)
        self:drawToolbar()
        local top = HEAD_H + TOOL_H + 4
        local bodyH = self.height - top - 24
        if self.view == "stock" then self:drawStock(PAD, top, self.width - PAD * 2, bodyH)
        else self:drawRules(PAD, top, self.width - PAD * 2, bodyH) end
        self:drawStatus(PAD, self.height - 20, self.width - PAD * 2)
    else
        self.searchBox:setVisible(true)
        self:drawToolbar()
        local top = HEAD_H + TOOL_H + 4
        local bodyH = self.height - top - ACT_H - 22
        local x = PAD
        local w = self.width - PAD * 2
        if self.mode == "expanded" then
            local lw = math.min(190, math.floor(w * 0.32))
            self:drawContainerList(x, top, lw, bodyH)
            x = x + lw + PAD
            w = w - lw - PAD
        end
        local half = math.floor((w - PAD) / 2)
        self:drawPane("src", x, top, half, bodyH)
        self:drawPane("dst", x + half + PAD, top, w - half - PAD, bodyH)
        self:drawActions(PAD, top + bodyH + 4, self.width - PAD * 2)
        self:drawStatus(PAD, self.height - 20, self.width - PAD * 2)
    end
    if self.preview then
        -- the search box is a child (drawn after this panel): keep it from covering the preview
        self.searchBox:setVisible(false)
        self:drawPreview()
    end
    -- resize grip
    if not TIF.get("pinned") and self.mode ~= "mini" then
        local g = { x = self.width - 12, y = self.height - 12, w = 12, h = 12 }
        self:rect(g.x + 4, g.y + 4, 6, 6, C.border, 0.6)
        self:hit("resize", g.x, g.y, g.w, g.h, T("IGUI_TIF_Tip_Resize"))
    end
    if self.tip and not self.dragging then self:drawTip(self.tip) end
end

function W:drawHeader()
    self:rect(1, 1, self.width - 2, HEAD_H - 1, C.head)
    local logo = tex("tif_logo")
    if logo then self:drawTextureScaled(logo, 4, 3, 18, 18, 1, 1, 1, 1) end
    self:text(T("IGUI_TIF_Title"), 26, math.floor((HEAD_H - fontH()) / 2), C.accent)
    self:hit("drag", 0, 0, self.width - 130, HEAD_H, nil)
    local x = self.width - 4 - 20
    self:iconBtn("close", "tif_close", x, 2, "IGUI_TIF_Tip_Close"); x = x - 22
    self:iconBtn("hide", "tif_hide", x, 2, "IGUI_TIF_Tip_Hide"); x = x - 22
    self:iconBtn("mini", self.mode == "mini" and "tif_expand" or "tif_mini", x, 2, self.mode == "mini" and "IGUI_TIF_Tip_Restore" or "IGUI_TIF_Tip_Mini"); x = x - 22
    self:iconBtn("pin", "tif_pin", x, 2, "IGUI_TIF_Tip_Pin", nil, 20, TIF.get("pinned")); x = x - 22
    self:iconBtn("settings", "tif_settings", x, 2, "IGUI_TIF_Tip_Settings", nil, 20, self.view == "settings")
end

function W:drawToolbar()
    local y = HEAD_H + 3
    local sicon = tex("tif_search")
    if sicon then self:drawTextureScaled(sicon, PAD, y + 2, 16, 16, 0.8, 1, 1, 1) end
    local right = self.width - PAD
    local bx = right
    local function btn(id, icon, tip, off, active, label)
        local w = 20 + (label and textW(label) + 8 or 0)
        bx = bx - w
        self:iconBtn(id, icon, bx, y, tip, off, 20, active, label)
        bx = bx - 3
    end
    btn("mode", self.mode == "expanded" and "tif_compact" or "tif_expanded", self.mode == "expanded" and "IGUI_TIF_Tip_Compact" or "IGUI_TIF_Tip_Expanded")
    if self.drawStock then
        btn("view:rules", "tif_rules", "IGUI_TIF_Tip_Rules", nil, self.view == "rules")
        btn("view:stock", "tif_stock", "IGUI_TIF_Tip_Stock", nil, self.view == "stock")
    end
    btn("stop", "tif_stop", "IGUI_TIF_Tip_Stop", not Q.running and "IGUI_TIF_Why_NothingRunning" or nil)
    btn("swap", "tif_swap", "IGUI_TIF_Tip_Swap", (not self:srcEntry() or not self:dstEntry()) and "IGUI_TIF_Why_NoEnds" or nil)
    btn("refresh", "tif_refresh", "IGUI_TIF_Tip_Refresh", SC.busy and "IGUI_TIF_Why_Scanning" or nil)
    btn("sort", "tif_sort", "IGUI_TIF_Tip_Sort", nil, false, T("IGUI_TIF_Sort_" .. tostring(TIF.get("sortBy"))) .. (TIF.get("sortDesc") and " v" or " ^"))
    btn("range", "tif_range", "IGUI_TIF_Tip_Range", nil, false, tostring(TIF.radius()))
    local boxW = math.max(80, bx - PAD - 22 - 4)
    if self.searchBox.width ~= boxW then self.searchBox:setWidth(boxW) end
    if self.searchBox.x ~= PAD + 22 then self.searchBox:setX(PAD + 22) end
    if self.searchBox.y ~= y then self.searchBox:setY(y) end
    self:hit("searchtip", PAD, y, 20, 20, T("IGUI_TIF_Tip_Search"))
end

local KIND_ICON = { inv = "tif_k_inv", worn = "tif_k_bag", held = "tif_k_bag", bag = "tif_k_bag", box = "tif_k_box",
    fridge = "tif_k_fridge", floor = "tif_k_floor", vehicle = "tif_k_car", corpse = "tif_k_corpse", pcorpse = "tif_k_corpse" }
W.KIND_ICON = KIND_ICON

function W:entryLine(e)
    local s = string.format("%.1f / %.0f kg", e.weight or 0, e.cap or 0)
    if e.cells and e.cells > 0 then s = s .. " · " .. tostring(e.used or 0) .. " / " .. tostring(e.cells) .. " " .. T("IGUI_TIF_Cells") end
    return s
end

function W:entryTip(e)
    local lines = { e.name, T("IGUI_TIF_Kind_" .. e.kind) }
    if e.label and e.baseName and e.baseName ~= e.name then lines[2] = lines[2] .. "  (" .. e.baseName .. ")" end
    if not e.carried then lines[#lines + 1] = T("IGUI_TIF_Distance", string.format("%.1f", e.dist or 0)) end
    lines[#lines + 1] = self:entryLine(e)
    if e.unsearched then lines[#lines + 1] = T("IGUI_TIF_UnsearchedTip")
    elseif not e.reach then lines[#lines + 1] = T("IGUI_TIF_FarTip") end
    lines[#lines + 1] = T("IGUI_TIF_ItemsN", tostring(e.n or 0))
    return table.concat(lines, "\n")
end

function W:drawEntryHead(e, x, y, w, side)
    local h = fontH() * 2 + 6
    self:rect(x, y, w, h, C.head, 0.8)
    local sideWord = T(side == "src" and "IGUI_TIF_Source" or "IGUI_TIF_Target")
    local over = self:hit("pick:" .. side, x, y, w, h, sideWord .. (e and (": " .. self:entryTip(e)) or "") .. "\n" .. T("IGUI_TIF_ClickChoose"))
    if over then self:border(x, y, w, h, C.accent) end
    if self.entryIcon then self:entryIcon(e, x + 3, y + 3, h - 6)
    else
        local icon = tex(e and KIND_ICON[e.kind] or "tif_k_box")
        if icon then self:drawTextureScaled(icon, x + 3, y + 3, h - 6, h - 6, 1, 1, 1, 1) end
    end
    local label = T(side == "src" and "IGUI_TIF_Source" or "IGUI_TIF_Target")
    local tx = x + h + 2
    if e then
        -- the Tetris tools of this container (grid view, Auto Pack, Refill)
        local toolsW = self.drawPaneTools and self:drawPaneTools(side, e, x, y + 2, w) or 0
        -- the words From / To only when the pane is wide (the hover says it)
        local title = (w >= 260 + toolsW) and (label .. ": " .. e.name) or ((side == "src" and "A  " or "B  ") .. e.name)
        self:text(fit(title, w - h - 8 - toolsW), tx, y + 2, C.text)
        local col = e.unsearched and C.warn or (e.reach and C.dim or C.bad)
        self:text(fit(e.unsearched and T("IGUI_TIF_Unsearched") or self:entryLine(e), w - h - 6), tx, y + 3 + fontH(), col)
        if not e.reach and not e.carried then
            local far = tex("tif_far")
            if far then self:drawTextureScaled(far, x + w - 18, y + 4 + fontH(), 14, 14, 1, 1, 0.5, 0.4) end
        end
    else
        self:text(label .. ": " .. T("IGUI_TIF_None"), tx, y + 2, C.dim)
    end
    return h
end

function W:drawPane(side, x, y, w, h)
    self:rect(x, y, w, h, C.pane)
    local rows, searching = self:rowsOf(side)
    local headH
    if searching and side == "src" then
        headH = fontH() + 6
        self:rect(x, y, w, headH, C.head, 0.8)
        self:text(fit(T("IGUI_TIF_Results", tostring(#rows)), w - 8), x + 4, y + 3, C.accent)
    else
        headH = self:drawEntryHead(side == "src" and self:srcEntry() or self:dstEntry(), x, y, w, side)
    end
    local ly, lh = y + headH + 2, h - headH - 2
    local isz = math.max(16, math.min(40, tonumber(TIF.get("iconSize")) or 24))
    local rowH = math.max(isz + 4, fontH() * (searching and side == "src" and 2 or 1) + 6)
    local e = side == "src" and self:srcEntry() or self:dstEntry()
    if not searching and e and self.gridView and self.gridView[side] and self.drawGridView and not e.unsearched then
        self:drawGridView(side, e, x, ly, w, lh)
        return
    end
    if not searching and e and e.unsearched then
        self:text(fit(T("IGUI_TIF_UnsearchedTip"), w - 10), x + 5, ly + 4, C.warn)
        return
    end
    if #rows == 0 then
        self:text(fit(T(searching and "IGUI_TIF_NoMatch" or "IGUI_TIF_Empty"), w - 10), x + 5, ly + 4, C.dim)
        return
    end
    local total = #rows * rowH
    local maxScroll = math.max(0, total - lh)
    if (self.scroll[side] or 0) > maxScroll then self.scroll[side] = maxScroll end
    local off = self.scroll[side] or 0
    self.scrollBox = self.scrollBox or {}
    self.scrollBox[side] = { x = x, y = ly, w = w, h = lh, max = maxScroll }
    self:setStencilRect(x, ly, w, lh)
    self.clip = { x = x, y = ly, w = w, h = lh }
    local first = math.floor(off / rowH) + 1
    local last = math.min(#rows, first + math.ceil(lh / rowH) + 1)
    for i = first, last do
        local r = rows[i]
        local ry = ly + (i - 1) * rowH - off
        self:drawRow(side, r, x + 2, ry, w - 10, rowH - 2, isz, searching and side == "src")
    end
    self:clearStencilRect()
    self.clip = nil
    if maxScroll > 0 then
        local bh = math.max(16, math.floor(lh * lh / total))
        local by = ly + math.floor((lh - bh) * off / maxScroll)
        self:rect(x + w - 6, by, 4, bh, C.border, 0.6)
    end
end

function W:rowTip(r, searching)
    local m = r.m
    local lines = { m.name .. (r.count > 1 and ("  x" .. r.count) or "") }
    lines[#lines + 1] = m.ft .. "  ·  " .. tostring(m.mod)
    local parts = {}
    if m.tier then parts[#parts + 1] = TIF.TIER_NAMES[m.tier] or tostring(m.tier) end
    parts[#parts + 1] = tostring(m.w) .. "x" .. tostring(m.h)
    parts[#parts + 1] = string.format("%.2f kg", m.weight or 0)
    if m.cond then parts[#parts + 1] = T("IGUI_TIF_Cond", tostring(m.cond)) end
    if m.drain then parts[#parts + 1] = T("IGUI_TIF_Uses", tostring(m.drain)) end
    if m.fresh ~= nil then parts[#parts + 1] = T(m.fresh and "IGUI_TIF_Fresh" or "IGUI_TIF_Stale") end
    lines[#lines + 1] = table.concat(parts, "  ·  ")
    if searching and r.entry then lines[#lines + 1] = T("IGUI_TIF_In", r.entry.name, string.format("%.1f", r.entry.dist or 0)) end
    local why = TIF.protectedWhy(self.player, m)
    if why then lines[#lines + 1] = T("IGUI_TIF_Protected") .. " " .. T("IGUI_TIF_Prot_" .. why) end
    if m.unique then lines[#lines + 1] = T("IGUI_TIF_UniqueTip") end
    lines[#lines + 1] = T("IGUI_TIF_RowHelp")
    return table.concat(lines, "\n")
end

function W:drawRow(side, r, x, y, w, h, isz, searching)
    local m = r.m
    local selected = side == "src" and self.sel[r.key]
    local over = self:hit("row:" .. side, x, y, w, h, nil, { row = r })
    if over then self.tip = self:rowTip(r, searching) end
    self:rect(x, y, w, h, selected and C.sel or (over and C.hover or C.row))
    if TIF.get("tierColours") and m.tier then
        local tc = TIF.TIER_COLOR[m.tier]
        if tc then self:rect(x, y, 3, h, tc) end
    end
    local t = call(m.item, "getTex")
    if t then self:drawTextureScaledAspect(t, x + 5, y + math.floor((h - isz) / 2), isz, isz, 1, 1, 1, 1) end
    local tx = x + isz + 9
    local right = x + w - 4
    -- marks on the right: count, lock, favourite, protected
    if TIF.get("showCounts") and r.count > 1 then
        local s = "x" .. r.count
        right = right - textW(s)
        self:text(s, right, y + math.floor((h - fontH()) / 2), C.accent)
        right = right - 4
    end
    local function mark(name, col)
        local mt = tex(name)
        if mt then
            right = right - 14
            self:drawTextureScaled(mt, right, y + math.floor((h - 14) / 2), 14, 14, 1, col[1], col[2], col[3])
            right = right - 2
        end
    end
    if TIF.locked(m) then mark("tif_lock", C.warn) end
    if m.fav then mark("tif_star", { 1, 0.85, 0.2 }) end
    if m.equipped then mark("tif_worn", C.dim) end
    if TIF.get("showNames") then
        local nameW = right - tx - 2
        if searching and r.entry then
            self:text(fit(m.name, nameW), tx, y + 2, C.text)
            local where = r.entry.name .. " · " .. string.format("%.1f", r.entry.dist or 0)
            self:text(fit(where, nameW - 18), tx, y + 3 + fontH(), r.entry.reach and C.dim or C.bad)
            local loc = tex("tif_locate")
            local lx = right - 18
            if loc then
                self:hit("locate", lx, y + 2, 16, 16, T("IGUI_TIF_Tip_Locate"), { entry = r.entry })
                self:drawTextureScaled(loc, lx, y + 2, 16, 16, 1, C.accent[1], C.accent[2], C.accent[3])
            end
        else
            self:text(fit(m.name, nameW), tx, y + math.floor((h - fontH()) / 2), C.text)
        end
    end
end

function W:drawContainerList(x, y, w, h)
    self:rect(x, y, w, h, C.pane)
    local rowH = fontH() + 8
    local list = self:entries()
    local off = self.scroll.list or 0
    local total = #list * rowH
    local maxScroll = math.max(0, total - h)
    if off > maxScroll then off = maxScroll; self.scroll.list = off end
    self.scrollBox = self.scrollBox or {}
    self.scrollBox.list = { x = x, y = y, w = w, h = h, max = maxScroll }
    self:setStencilRect(x, y, w, h)
    self.clip = { x = x, y = y, w = w, h = h }
    for i, e in ipairs(list) do
        local ry = y + (i - 1) * rowH - off
        if ry + rowH >= y and ry <= y + h then
            local isSrc, isDst = e.c == self.src, e.c == self.dst
            local over = self:hit("list", x + 2, ry, w - 8, rowH - 2, self:entryTip(e) .. "\n" .. T("IGUI_TIF_ListHelp"), { entry = e })
            local bg = (isSrc or isDst) and C.sel or (over and C.hover or C.row)
            if self.located == e.c then bg = { 0.55, 0.45, 0.15 } end
            self:rect(x + 2, ry, w - 8, rowH - 2, bg)
            if self.entryIcon then self:entryIcon(e, x + 4, ry + 2, rowH - 6, e.reach and 1 or 0.5)
            else
                local icon = tex(KIND_ICON[e.kind] or "tif_k_box")
                if icon then self:drawTextureScaled(icon, x + 4, ry + 2, rowH - 6, rowH - 6, e.reach and 1 or 0.5, 1, 1, 1) end
            end
            local tag = isSrc and "A " or (isDst and "B " or "")
            local col = e.unsearched and C.warn or (e.reach and C.text or C.dim)
            local dtxt = e.carried and "" or string.format("%.0f", e.dist or 0)
            local nameW = w - rowH - 14 - textW(dtxt)
            self:text(fit(tag .. e.name .. (e.unsearched and " ?" or ""), nameW), x + rowH, ry + 3, col)
            if dtxt ~= "" then self:textR(dtxt, x + w - 10, ry + 3, e.reach and C.dim or C.bad) end
        end
    end
    self:clearStencilRect()
    self.clip = nil
end

W.ACTIONS = {
    { "all", "tif_moveall", "IGUI_TIF_Tip_MoveAll", "IGUI_TIF_MoveAll" },
    { "matching", "tif_matching", "IGUI_TIF_Tip_Matching", "IGUI_TIF_Matching" },
    { "selected", "tif_selected", "IGUI_TIF_Tip_Selected", "IGUI_TIF_Selected" },
    { "quick", "tif_quick", "IGUI_TIF_Tip_Quick", "IGUI_TIF_Quick" },
    { "route", "tif_route", "IGUI_TIF_Tip_Route", "IGUI_TIF_Route" },
}
function W:drawActions(x, y, w)
    -- with words when they fit, pictures only when the window is narrow
    -- (the hover text always says what each one does)
    local fillLabel = T("IGUI_TIF_FillOnly")
    local need = 18 + textW(fillLabel)
    for _, a in ipairs(W.ACTIONS) do need = need + 22 + textW(T(a[4])) + 8 + 4 end
    local words = need <= w
    local bx = x
    for _, a in ipairs(W.ACTIONS) do
        local off = self:reasonCant(a[1])
        bx = bx + self:iconBtn("act:" .. a[1], a[2], bx, y + 3, a[3], off, 22, false, words and T(a[4]) or nil) + 4
    end
    -- fill stack only tick (its words only when they fit)
    local on = TIF.get("fillStackOnly")
    local tw2 = 18 + textW(fillLabel)
    local showWords = bx + tw2 <= x + w
    self:hit("fillonly", bx, y + 6, showWords and tw2 or 16, 18, T("IGUI_TIF_FillOnly") .. "\n" .. T("IGUI_TIF_Tip_FillOnly"))
    self:rect(bx, y + 7, 14, 14, on and C.accent or C.btn)
    self:border(bx, y + 7, 14, 14, C.border)
    if on then local ck = tex("tif_check"); if ck then self:drawTextureScaled(ck, bx + 1, y + 8, 12, 12, 1, 0, 0, 0) end end
    if showWords then self:text(fillLabel, bx + 18, y + 7, C.text) end
end

function W:drawStatus(x, y, w)
    local s, col
    if Q.running and Q.result then
        s = T("IGUI_TIF_Moving", tostring(Q.result.moved), tostring(Q.result.total), tostring(#Q.list))
        col = C.accent
    elseif SC.busy then
        s, col = T("IGUI_TIF_Scanning"), C.dim
    elseif self.msg and TIF.now() - self.msg.at < 12000 then
        s, col = self.msg.text, self.msg.col
    else
        local n, items = #self:entries(), 0
        for _, e in ipairs(self:entries()) do items = items + (e.n or 0) end
        s, col = T("IGUI_TIF_Summary", tostring(n), tostring(items), tostring(TIF.radius())), C.dim
    end
    self:text(fit(s, w), x, y, col)
end

function W:drawMini()
    local y = HEAD_H + 4
    local s, d = self:srcEntry(), self:dstEntry()
    local x = PAD
    local function chip(e, side)
        local icon = tex(e and KIND_ICON[e.kind] or "tif_k_box")
        local label = e and fit(e.name, 90) or T("IGUI_TIF_None")
        local w = 24 + textW(label)
        self:rect(x, y, w, 22, C.btn)
        self:hit("pick:" .. side, x, y, w, 22, (e and self:entryTip(e) or "") .. "\n" .. T("IGUI_TIF_ClickChoose"))
        if icon then self:drawTextureScaled(icon, x + 2, y + 2, 18, 18, 1, 1, 1, 1) end
        self:text(label, x + 22, y + 4, C.text)
        x = x + w + 4
    end
    chip(s, "src")
    local arrow = tex("tif_arrow")
    if arrow then self:drawTextureScaled(arrow, x, y + 3, 16, 16, 1, 1, 1, 1) end
    x = x + 20
    chip(d, "dst")
    for _, a in ipairs({ { "all", "tif_moveall", "IGUI_TIF_Tip_MoveAll" }, { "matching", "tif_matching", "IGUI_TIF_Tip_Matching" }, { "quick", "tif_quick", "IGUI_TIF_Tip_Quick" } }) do
        x = x + self:iconBtn("act:" .. a[1], a[2], x, y, a[3], self:reasonCant(a[1]), 22) + 3
    end
    local want = x + PAD
    if self.width ~= want and want > 200 then self:setWidth(want) end
    if self.height ~= HEAD_H + 32 then self:setHeight(HEAD_H + 32) end
end

-- ------------------------------------------------------------------ preview
function W:drawPreview()
    local p = self.preview
    if p.op == "pack" and self.drawPackPreview then return self:drawPackPreview() end
    if p.op == "refill" and self.drawRefillPreview then return self:drawRefillPreview() end
    if p.op == "space" and self.drawSpacePanel then return self:drawSpacePanel() end
    if p.op == "label" and self.drawLabelEditor then return self:drawLabelEditor() end
    if p.op == "learn" and self.drawLearn then return self:drawLearn() end
    local plan = p.plan
    local bw, bh = math.min(self.width - 40, 380), 170
    local x, y = math.floor((self.width - bw) / 2), math.floor((self.height - bh) / 2)
    self:rect(0, HEAD_H, self.width, self.height - HEAD_H, { 0, 0, 0 }, 0.45)
    self:rect(x, y, bw, bh, C.pane, 0.98)
    self:border(x, y, bw, bh, C.accent)
    self:text(T("IGUI_TIF_Preview_" .. p.op), x + 8, y + 6, C.accent)
    local cols = {
        { T("IGUI_TIF_CanMove"), #plan.moves, C.good },
        { T("IGUI_TIF_NoRoom"), #plan.nospace, C.warn },
        { T("IGUI_TIF_Guarded"), #plan.prot, C.bad },
    }
    local cw = math.floor((bw - 16) / 3)
    for i, c in ipairs(cols) do
        local cx = x + 8 + (i - 1) * cw
        self:text(c[1], cx, y + 30, C.dim)
        self:drawText(tostring(c[2]), cx, y + 30 + fontH(), c[3][1], c[3][2], c[3][3], 1, UIFont.Large)
    end
    local ly = y + 30 + fontH() + getTextManager():getFontHeight(UIFont.Large) + 6
    if plan.weightFrom then
        self:text(T("IGUI_TIF_WeightLine", string.format("%.1f", plan.weightFrom[1]), string.format("%.1f", plan.weightFrom[2]),
            string.format("%.1f", plan.weightTo[1]), string.format("%.1f", plan.weightTo[2])), x + 8, ly, C.text)
        ly = ly + fontH() + 2
    end
    if plan.cells then
        self:text(T("IGUI_TIF_CellsLine", tostring(plan.cells[1]), tostring(plan.cells[2]), tostring(plan.cells[3])), x + 8, ly, C.text)
        ly = ly + fontH() + 2
    end
    -- the main reasons, as words
    local reasons = {}
    for k, v in pairs(plan.why or {}) do reasons[#reasons + 1] = T("IGUI_TIF_Prot_" .. k) .. " " .. v end
    table.sort(reasons)
    if #reasons > 0 then self:text(fit(table.concat(reasons, " · "), bw - 16), x + 8, ly, C.dim) end
    local by = y + bh - 28
    if p.nothing then
        self:iconBtn("pv:cancel", "tif_close", x + bw - 90, by, "IGUI_TIF_Tip_Cancel", nil, 22, false, T("IGUI_TIF_Close"))
    else
        self:iconBtn("pv:ok", "tif_check", x + 8, by, "IGUI_TIF_Tip_Confirm", nil, 22, false, T("IGUI_TIF_Confirm"))
        self:iconBtn("pv:cancel", "tif_close", x + bw - 90, by, "IGUI_TIF_Tip_Cancel", nil, 22, false, T("IGUI_TIF_Cancel"))
    end
end

-- ------------------------------------------------------------------ settings view
W.SETTINGS = {
    { head = "IGUI_TIF_Set_Interface" },
    { key = "showNames" }, { key = "showCounts" }, { key = "tierColours" }, { key = "rememberPos" },
    { key = "hotkey" }, { key = "vanillaButton" }, { key = "barButtons" }, { key = "iconSize", step = { 16, 20, 24, 32 } },
    { head = "IGUI_TIF_Set_Sources" },
    { key = "scanInv" }, { key = "scanWorn" }, { key = "scanHeld" }, { key = "scanNested", sv = "AllowNestedContainerScanning" },
    { key = "scanBoxes" }, { key = "scanFridges" }, { key = "scanFloor" }, { key = "scanVehicles", sv = "AllowVehicleScanning" },
    { key = "scanZombieCorpses", sv = "AllowCorpseScanning" }, { key = "scanPlayerCorpses", sv = "AllowCorpseScanning" },
    { key = "range", step = TIF.RANGES },
    { head = "IGUI_TIF_Set_Behaviour" },
    { key = "fillStackOnly" }, { key = "protectFavorite" }, { key = "protectLegendary" }, { key = "protectFreshFood" },
    { key = "protectKeys" }, { key = "stopOnWalk" }, { key = "stopOnCombat" }, { key = "autoWalk", sv = "AllowAutoWalk" },
    { key = "previewOver", step = { -1, 0, 5, 10, 25, 50 } },
    { head = "IGUI_TIF_Set_Tetris" },
    { key = "packMode", step = { "compact", "large", "small", "category", "heavy", "merge", "preserve" }, sv = "AllowAutoPacking" },
    { key = "rotateToFit" }, { key = "refillFluids", sv = "AllowDrainableRefill" },
    { head = "IGUI_TIF_Set_Warehouse" },
    { key = "routeFallback", sv = "AllowSmartRouting" },
}

function W:drawSettings(x, y, w, h)
    self:rect(x, y, w, h, C.pane)
    local rowH = fontH() + 8
    local off = self.scroll.set or 0
    local total = #W.SETTINGS * rowH
    local maxScroll = math.max(0, total - h + 8)
    if off > maxScroll then off = maxScroll; self.scroll.set = off end
    self.scrollBox = self.scrollBox or {}
    self.scrollBox.set = { x = x, y = y, w = w, h = h, max = maxScroll }
    self:setStencilRect(x, y, w, h)
    self.clip = { x = x, y = y, w = w, h = h }
    for i, s in ipairs(W.SETTINGS) do
        local ry = y + 4 + (i - 1) * rowH - off
        if s.head then
            self:text(T(s.head), x + 6, ry + 4, C.accent)
        else
            local adminOff = s.sv and TIF.sv(s.sv) ~= true
            local tip = T("IGUI_TIF_SetTip_" .. s.key)
            if adminOff then tip = tip .. "\n" .. T("IGUI_TIF_Why_AdminOff") end
            local over = self:hit("set", x + 4, ry, w - 12, rowH - 2, tip, { s = s, off = adminOff })
            self:rect(x + 4, ry, w - 12, rowH - 2, over and C.hover or C.row)
            local v = TIF.get(s.key)
            local label = T("IGUI_TIF_Set_" .. s.key)
            if s.step then
                local shown = tostring(v)
                if s.key == "previewOver" then shown = v < 0 and T("IGUI_TIF_Never") or (v == 0 and T("IGUI_TIF_Always") or (">" .. v)) end
                if s.key == "range" then shown = tostring(v) .. " (" .. T("IGUI_TIF_Max") .. " " .. TIF.svNum("MaxScanRadius", 1, 8) .. ")" end
                if s.key == "packMode" then shown = T("IGUI_TIF_PackMode_" .. tostring(v)) end
                self:text(fit(label, w - 120), x + 10, ry + 4, adminOff and C.dim or C.text)
                self:textR("< " .. shown .. " >", x + w - 14, ry + 4, C.accent)
            else
                self:rect(x + 10, ry + 4, 14, 14, (v and not adminOff) and C.accent or C.btn)
                self:border(x + 10, ry + 4, 14, 14, C.border)
                if v and not adminOff then local ck = tex("tif_check"); if ck then self:drawTextureScaled(ck, x + 11, ry + 5, 12, 12, 1, 0, 0, 0) end end
                self:text(fit(label, w - 40), x + 30, ry + 4, adminOff and C.dim or C.text)
            end
        end
    end
    self:clearStencilRect()
    self.clip = nil
end

-- ------------------------------------------------------------------ hover text
-- one hover line cut into lines of at most maxW pixels: at a space when
-- there is one (English), else between whole letters (Thai has few spaces)
local function wrapLine(line, maxW)
    if textW(line) <= maxW then return { line } end
    local out, cur, lastSpace = {}, {}, nil
    for _, ch in ipairs(TIF.clusters(line)) do
        cur[#cur + 1] = ch
        if ch == " " then lastSpace = #cur end
        if textW(table.concat(cur)) > maxW and #cur > 1 then
            local cut = (lastSpace and lastSpace > 1) and lastSpace or (#cur - 1)
            out[#out + 1] = table.concat(cur, "", 1, cut)
            local rest = {}
            for i = cut + 1, #cur do rest[#rest + 1] = cur[i] end
            cur, lastSpace = rest, nil
        end
    end
    if #cur > 0 then out[#out + 1] = table.concat(cur) end
    return out
end
W.wrapLine = wrapLine

function W:drawTip(text)
    local lines = {}
    local maxW = math.min(380, math.max(200, self.width - 40))
    for l in tostring(text):gmatch("[^\n]+") do
        for _, part in ipairs(wrapLine(l, maxW)) do lines[#lines + 1] = part end
    end
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, textW(l)) end
    w = math.min(w + 12, maxW + 12)
    local h = #lines * fontH() + 8
    local x, y = self:getMouseX() + 16, self:getMouseY() + 18
    if x + w > self.width then x = math.max(0, self:getMouseX() - w - 6) end
    if y + h > self.height then y = math.max(0, self:getMouseY() - h - 6) end
    self:rect(x, y, w, h, { 0.04, 0.05, 0.06 }, 0.97)
    self:border(x, y, w, h, C.border, 0.8)
    for i, l in ipairs(lines) do self:text(fit(l, w - 10), x + 6, y + 4 + (i - 1) * fontH(), i == 1 and C.accent or C.text) end
end

-- ------------------------------------------------------------------ input
function W:hitAt(x, y)
    for i = #self.hits, 1, -1 do
        local r = self.hits[i]
        if inside(r, x, y) and (not r.clip or inside(r.clip, x, y)) then return r end
    end
    return nil
end

function W:chooseMenu(side)
    local ctx = ISContextMenu.get(self.playerNum, getMouseX(), getMouseY())
    for _, e in ipairs(self:entries()) do
        if not (side == "dst" and e.c == self.src) then
            local label = e.name .. (e.carried and "" or string.format("  (%.0f)", e.dist or 0)) .. (e.unsearched and " ?" or "")
            local opt = ctx:addOption(label, self, W.setEnd, side, e.c)
            if not e.reach then
                local tt = ISToolTip:new(); tt:initialise(); tt:setVisible(false)
                tt.description = T("IGUI_TIF_FarTip")
                opt.toolTip = tt
            end
        end
    end
end

function W:setEnd(side, c)
    if side == "src" then self.src = c; self.sel = {} else self.dst = c end
    if self.src == self.dst then
        if side == "src" then self.dst = nil else self.src = nil end
    end
    local e = SC.entryOf(c)
    TIF.log("Window", "%s = %s", side == "src" and "source" or "target", e and e.name or "?")
end

function W:rowMenu(r)
    local m = r.m
    local ctx = ISContextMenu.get(self.playerNum, getMouseX(), getMouseY())
    ctx:addOption(T(TIF.Locks.ids[tonumber(m.id)] and "IGUI_TIF_UnlockItem" or "IGUI_TIF_LockItem"), self, function() TIF.Locks.toggle(m, false) end)
    ctx:addOption(T(TIF.Locks.types[m.ft] and "IGUI_TIF_UnlockType" or "IGUI_TIF_LockType"), self, function() TIF.Locks.toggle(m, true) end)
    if r.entry then
        ctx:addOption(T("IGUI_TIF_Locate"), self, W.locate, r.entry)
        if r.entry.c ~= self.src then ctx:addOption(T("IGUI_TIF_UseAsSource"), self, W.setEnd, "src", r.entry.c) end
    end
    -- Tetris tools (TIF_WindowGrid): find space, lock the stack's grid position
    if self.openSpace then
        ctx:addOption(T("IGUI_TIF_FindSpace"), self, W.openSpace, m)
        local e = r.entry or SC.entryOf(m.cont)
        local s = e and self.stackOf and self:stackOf(e, m.item)
        if s and TIF.sv("AllowAutoPacking") then
            ctx:addOption(T(s.fixed and "IGUI_TIF_UnlockPos" or "IGUI_TIF_LockPos"), self, function() TIF.Pack.togglePos(s.ids, "row menu") end)
        end
    end
    -- warehouse (TIF_WindowStock): keep N on me, a rule for this type
    if self.warehouseRowMenu then self:warehouseRowMenu(ctx, r) end
end

function W:locate(e)
    self.located = e.c
    if self.mode ~= "expanded" then self.mode = "expanded" end
    for i, x in ipairs(self:entries()) do
        if x.c == e.c then self.scroll.list = math.max(0, (i - 3) * (fontH() + 8)) end
    end
    local dir = ""
    local p = self.player
    local sq = e.sq
    if sq and p then
        local dx = (call(sq, "getX") or 0) - (call(p, "getX") or 0)
        local dy = (call(sq, "getY") or 0) - (call(p, "getY") or 0)
        dir = T("IGUI_TIF_Dir", string.format("%.0f", math.abs(dx)), T(dx >= 0 and "IGUI_TIF_East" or "IGUI_TIF_West"),
            string.format("%.0f", math.abs(dy)), T(dy >= 0 and "IGUI_TIF_South" or "IGUI_TIF_North"))
    end
    self:say(T("IGUI_TIF_Located", e.name, string.format("%.1f", e.dist or 0)) .. " " .. dir, C.accent)
    TIF.log("Window", "locate: %s at %.1f tiles", e.name, e.dist or 0)
end

function W:onMouseDown(x, y)
    if not self:isVisible() then return false end
    local r = self:hitAt(x, y)
    if self.preview then
        if self.previewClick then return self:previewClick(r) end
        if r and r.id == "pv:ok" then local p = self.preview.plan; self.preview = nil; self:run(p)
        elseif r and r.id == "pv:cancel" then self.preview = nil; TIF.log("Window", "preview cancelled") end
        return true
    end
    if not r then return true end
    local id = r.id
    if self.warehouseClick and self:warehouseClick(r) then return true end
    if id == "drag" then
        if not TIF.get("pinned") then self.dragging = { dx = x, dy = y } end
    elseif id == "resize" then
        self.resizing = { w = self.width - x, h = self.height - y }
    elseif id == "close" then TIF.close("button")
    elseif id == "hide" then TIF.hide()
    elseif id == "mini" then self:setMode(self.mode == "mini" and (self.lastMode or "compact") or "mini")
    elseif id == "pin" then TIF.set("pinned", not TIF.get("pinned"))
    elseif id == "settings" then self.view = self.view == "settings" and "main" or "settings"
    elseif id == "mode" then self:setMode(self.mode == "expanded" and "compact" or "expanded")
    elseif id == "stop" then if Q.running then Q.stop("stop button") end
    elseif id == "swap" then self.src, self.dst = self.dst, self.src; self.sel = {}; TIF.log("Window", "source / target swapped")
    elseif id == "refresh" then SC.dirty("refresh button", 0)
    elseif id == "range" then
        local cur, nxt = TIF.get("range"), TIF.RANGES[1]
        for i, v in ipairs(TIF.RANGES) do if v == cur then nxt = TIF.RANGES[i + 1] or TIF.RANGES[1] end end
        if nxt > TIF.svNum("MaxScanRadius", 1, 8) then nxt = TIF.RANGES[1] end
        TIF.set("range", nxt)
        SC.dirty("range", 0)
    elseif id == "sort" then
        local cur, nxt = TIF.get("sortBy"), SE.SORTS[1]
        for i, v in ipairs(SE.SORTS) do if v == cur then nxt = SE.SORTS[i + 1] or SE.SORTS[1] end end
        TIF.set("sortBy", nxt)
    elseif id == "fillonly" then TIF.set("fillStackOnly", not TIF.get("fillStackOnly"))
    elseif id:sub(1, 4) == "act:" then
        if r.data and r.data.off then self:say(T(r.data.off), C.warn) else self:doAction(id:sub(5)) end
    elseif id == "pick:src" then self:chooseMenu("src")
    elseif id == "pick:dst" then self:chooseMenu("dst")
    elseif id == "list" then self:setEnd("src", r.data.entry.c)
    elseif id == "locate" then self:locate(r.data.entry)
    elseif id == "row:src" then self:clickRow(r.data.row)
    elseif id == "set" then self:clickSetting(r.data.s, r.data.off, 1)
    elseif id:sub(1, 5) == "tool:" then
        local tool, side = id:match("^tool:(%a+):(%a+)$")
        if r.data and r.data.off then self:say(T(r.data.off), C.warn)
        elseif tool == "grid" then
            self.gridView[side] = not self.gridView[side]
            self.scroll[side] = 0
            TIF.log("Window", "%s pane: %s view", side, self.gridView[side] and "grid" or "list")
        elseif tool == "pack" then self:openPack(side)
        elseif tool == "refill" then self:openRefill(side)
        elseif tool == "label" and self.openLabel then self:openLabel(side)
        end
    elseif id == "gstack" then
        if r.data.side == "src" then self:selectStack(r.data.e, r.data.s) end
    end
    return true
end

function W:onRightMouseDown(x, y)
    if not self:isVisible() then return false end
    local r = self:hitAt(x, y)
    if not r then return true end
    if r.id == "list" then self:setEnd("dst", r.data.entry.c)
    elseif r.id == "row:src" or r.id == "row:dst" then self:rowMenu(r.data.row)
    elseif r.id == "gstack" and self.stackMenu then self:stackMenu(r.data.e, r.data.s)
    elseif r.id:sub(1, 10) == "tool:pack:" and self.packMenu then self:packMenu(r.id:sub(11))
    elseif r.id == "sort" then TIF.set("sortDesc", not TIF.get("sortDesc"))
    elseif r.id == "set" then self:clickSetting(r.data.s, r.data.off, -1)
    end
    return true
end

function W:clickRow(r)
    local rows = self:rowsOf("src")
    if isShiftKeyDown and isShiftKeyDown() and self.lastClick then
        local a, b
        for i, x in ipairs(rows) do
            if x.key == self.lastClick then a = i end
            if x.key == r.key then b = i end
        end
        if a and b then
            if a > b then a, b = b, a end
            for i = a, b do self.sel[rows[i].key] = true end
            return
        end
    end
    if not (isCtrlKeyDown and isCtrlKeyDown()) then
        local was = self.sel[r.key]
        self.sel = {}
        if not was then self.sel[r.key] = true end
    else
        self.sel[r.key] = not self.sel[r.key] or nil
    end
    self.lastClick = r.key
end

function W:clickSetting(s, adminOff, dir)
    if adminOff then self:say(T("IGUI_TIF_Why_AdminOff"), C.warn); return end
    if s.step then
        local cur, idx = TIF.get(s.key), 1
        for i, v in ipairs(s.step) do if v == cur then idx = i end end
        idx = idx + dir
        if idx > #s.step then idx = 1 elseif idx < 1 then idx = #s.step end
        TIF.set(s.key, s.step[idx])
    else
        TIF.set(s.key, not TIF.get(s.key))
    end
    if s.key:sub(1, 4) == "scan" or s.key == "range" then SC.dirty("settings", 0) end
end

function W:setMode(mode)
    if mode ~= "mini" then self.lastMode = mode end
    if self.mode ~= "mini" and mode == "mini" then self.fullW, self.fullH = self.width, self.height end
    if self.mode == "mini" and mode ~= "mini" then
        self:setWidth(self.fullW or tonumber(TIF.get("w")) or 560)
        self:setHeight(self.fullH or tonumber(TIF.get("h")) or 430)
    end
    self.mode = mode
    TIF.set("mode", mode)
    SC.want = self:isVisible() and mode ~= "mini"
    if SC.want then SC.dirty("mode", 0) end
end

function W:onMouseMove(dx, dy)
    if self.dragging then
        self:setX(self.x + dx); self:setY(self.y + dy)
    elseif self.resizing then
        self:setWidth(math.max(420, self:getMouseX() + self.resizing.w))
        self:setHeight(math.max(300, self:getMouseY() + self.resizing.h))
    end
    return true
end
function W:onMouseMoveOutside(dx, dy) return self:onMouseMove(dx, dy) end
function W:onMouseUp()
    if self.dragging or self.resizing then
        self.dragging, self.resizing = nil, nil
        TIF.settings.x, TIF.settings.y = self.x, self.y
        if self.mode ~= "mini" then TIF.settings.w, TIF.settings.h = self.width, self.height end
        TIF.saveSettings()
    end
    return true
end
function W:onMouseUpOutside() return self:onMouseUp() end

function W:onMouseWheel(del)
    local mx, my = self:getMouseX(), self:getMouseY()
    if self.preview then
        local b = self.scrollBox and self.scrollBox.space
        if self.preview.op == "space" and b and inside(b, mx, my) then
            self.scroll.space = math.max(0, math.min(b.max or 0, (self.scroll.space or 0) + del * 40))
        end
        return true
    end
    for key, b in pairs(self.scrollBox or {}) do
        if inside(b, mx, my) then
            self.scroll[key] = math.max(0, math.min(b.max or 0, (self.scroll[key] or 0) + del * 40))
            return true
        end
    end
    return true
end

-- ------------------------------------------------------------------ open / close
function TIF.open(player, why)
    if not TIF.sv("EnableTIF") then
        TIF.logOnce("disabled", "Window", "TIF is off in the sandbox (EnableTIF) -- the window does not open")
        return nil
    end
    player = player or (getPlayer and getPlayer())
    if not player then return nil end
    if not TIF.settings or TIF.settings.mode == nil then TIF.loadSettings() end
    if not TIF.tetrisOn() then TIF.logOnce("notetris", "Window", "Inventory Tetris is not active: no grid cells / stack room (moves still use the game's own checks)") end
    local w = TIF.instance
    if not w then
        w = W:new(player)
        w:initialise()
        w:instantiate()
        TIF.instance = w
    end
    w:addToUIManager()
    w:setVisible(true)
    w:bringToTop()
    SC.want = w.mode ~= "mini"
    SC.dirty("opened", 0)
    TIF.log("Window", "opened (%s), mode %s, radius %d", tostring(why), tostring(w.mode), TIF.radius())
    return w
end

function TIF.hide()
    local w = TIF.instance
    if not w then return end
    w:setVisible(false)
    SC.want = false
    TIF.log("Window", "hidden (moves already queued go on)")
end

function TIF.close(why)
    local w = TIF.instance
    if not w then return end
    if Q.running then Q.stop("window closed") end
    w:setVisible(false)
    w:removeFromUIManager()
    SC.want = false
    SC.list, SC.pending, SC.busy = {}, {}, false
    TIF.instance = nil
    TIF.log("Window", "closed (%s): scanning stopped", tostring(why))
end

function TIF.toggle(player, why)
    local w = TIF.instance
    if w and w:isVisible() then TIF.close(why) else TIF.open(player, why) end
end

return W
