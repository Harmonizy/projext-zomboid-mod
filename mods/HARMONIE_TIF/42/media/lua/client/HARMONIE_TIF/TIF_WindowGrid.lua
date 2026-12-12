--[[
    HARMONIE - TETRIS IS FUN: the window's Tetris tools (client only, 1.1.0).

      * Grid view: each pane can show its container as the Tetris grid
        (button on the pane head) -- every stack in its cells with its
        picture, count and a pin when its position is locked. Read from the
        grid Tetris already has; nothing is built. Left click a stack =
        select it (source side), right click = lock / unlock its position,
        find space for it, lock the item.
      * Auto Packing: pane head button -> a preview with the grid NOW and
        AFTER, the mode chips (click = plan again in that mode), the largest
        free space and the separate free areas before -> after, the stacks
        that move; Confirm applies it (TIF_Pack). Right click the button =
        choose the mode.
      * Smart Refill: pane head button -> a preview of every group that
        would be poured together (TIF_Refill), Confirm queues it.
      * Space Finder: right click an item -> every container found, best
        first: tops up a stack / a free place (Show = that container as the
        target, in grid view, the place outlined) / only after Auto Packing /
        no grid open (open it in the inventory window first) / too heavy.
        "Move here" moves that one item (packing first when needed).
]]--

require "HARMONIE_TIF/TIF_Window"
require "HARMONIE_TIF/TIF_Pack"
require "HARMONIE_TIF/TIF_Refill"

local TIF = HARMONIE_TIF
local call = TIF.call
local T = TIF.T
local W = TIFWindow
local SC, PK, RF, Q = TIF.Scan, TIF.Pack, TIF.Refill, TIF.Queue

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

local C = {
    pane = { 0.11, 0.12, 0.15 }, row = { 0.14, 0.15, 0.18 }, cell = { 0.18, 0.19, 0.23 }, line = { 0.26, 0.28, 0.32 },
    text = { 0.92, 0.94, 0.95 }, dim = { 0.62, 0.66, 0.70 }, accent = { 0.36, 0.86, 0.74 }, head = { 0.10, 0.20, 0.24 },
    good = { 0.45, 0.85, 0.45 }, bad = { 0.95, 0.40, 0.35 }, warn = { 1.0, 0.75, 0.30 }, sel = { 0.18, 0.42, 0.40 },
    hover = { 0.20, 0.30, 0.32 }, btn = { 0.16, 0.22, 0.25 }, border = { 0.30, 0.75, 0.70 }, moved = { 0.55, 0.85, 1.0 },
}
W.GC = C

-- muted colours for categories (the same category always the same colour)
local PALETTE = {
    { 0.36, 0.55, 0.78 }, { 0.42, 0.70, 0.45 }, { 0.80, 0.55, 0.30 }, { 0.62, 0.45, 0.78 }, { 0.75, 0.40, 0.45 },
    { 0.35, 0.68, 0.68 }, { 0.72, 0.68, 0.35 }, { 0.55, 0.55, 0.60 }, { 0.80, 0.45, 0.65 }, { 0.45, 0.60, 0.40 },
}
local function catColour(cat)
    local s, h = tostring(cat or ""), 7
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 100003 end
    return PALETTE[(h % #PALETTE) + 1]
end
W.catColour = catColour

-- ------------------------------------------------------------------ layout cache
-- read again when a scan finished (SC.gen: Refresh, a container change,
-- a move) or after a pack / position lock (PK.gen) -- never by a timer
function W:gridLayout(e)
    if not e then return nil, "noGrid" end
    local key = tostring(SC.gen) .. "|" .. tostring(PK.gen)
    self.layCache = self.layCache or {}
    local c = self.layCache[e.c]
    if c and c.key == key then return c.lay, c.why end
    local lay, why = PK.layout(e.c, self.playerNum)
    self.layCache[e.c] = { key = key, lay = lay, why = why }
    return lay, why
end

-- the stack of a scanned item (its item ids) -> s or nil
function W:stackOf(e, item)
    local lay = self:gridLayout(e)
    if not lay then return nil end
    local id = call(item, "getID")
    for gi, L in ipairs(lay.grids) do
        for _, s in ipairs(L.stacks) do
            for _, x in ipairs(s.ids) do if x == id then return s, gi end end
        end
    end
    return nil
end

-- ------------------------------------------------------------------ drawing a grid
-- pos = planned places (nil = now); opt = { hits = true, side, e, gi, hl = { x, y, w, h }, movedOf = pos }
function W:drawGrid(L, pos, x, y, cs, opt)
    opt = opt or {}
    local gw, gh = L.W * cs, L.H * cs
    self:rect(x, y, gw, gh, C.cell)
    for i = 1, L.W - 1 do self:rect(x + i * cs, y, 1, gh, C.line, 0.6) end
    for j = 1, L.H - 1 do self:rect(x, y + j * cs, gw, 1, C.line, 0.6) end
    self:border(x, y, gw, gh, C.border, 0.7)
    for _, s in ipairs(L.stacks) do
        local px, py, rot = s.x, s.y, s.rot
        local p = pos and pos[s]
        if p then px, py, rot = p.x, p.y, p.rot end
        local w, h = PK.dims(s, rot)
        local rx, ry, rw, rh = x + px * cs + 1, y + py * cs + 1, w * cs - 2, h * cs - 2
        local col = catColour(s.cat)
        local moved = p and (p.x ~= s.x or p.y ~= s.y or p.rot ~= s.rot)
        self:rect(rx, ry, rw, rh, col, s.stale and 0.25 or 0.55)
        self:border(rx, ry, rw, rh, moved and C.moved or col, moved and 1 or 0.9)
        local t = s.front and call(s.front, "getTex")
        if t and rw >= 8 and rh >= 8 then
            local isz = math.min(rw, rh) - 2
            self:drawTextureScaledAspect(t, rx + math.floor((rw - isz) / 2), ry + math.floor((rh - isz) / 2), isz, isz, 1, 1, 1, 1)
        end
        if s.n > 1 and cs >= 14 then
            local label = tostring(s.n)
            self:rect(rx + rw - textW(label) - 3, ry + rh - fontH(), textW(label) + 3, fontH(), { 0, 0, 0 }, 0.6)
            self:text(label, rx + rw - textW(label) - 1, ry + rh - fontH(), C.text)
        end
        if s.fixed then
            local pin = tex("tif_pinpos")
            local ps = math.max(8, math.min(14, cs - 2))
            if pin then self:drawTextureScaled(pin, rx, ry, ps, ps, 1, 1, 0.85, 0.3) end
        end
        if opt.hits then
            local tipLines = { s.name .. (s.n > 1 and ("  x" .. s.n) or ""), tostring(w) .. "x" .. tostring(h) .. (rot and ("  " .. T("IGUI_TIF_Rotated")) or "") }
            if s.fixed then tipLines[#tipLines + 1] = T("IGUI_TIF_PosLocked") end
            if s.stale then tipLines[#tipLines + 1] = T("IGUI_TIF_Stale") end
            tipLines[#tipLines + 1] = T("IGUI_TIF_GridHelp")
            self:hit("gstack", rx, ry, rw, rh, table.concat(tipLines, "\n"), { s = s, e = opt.e, side = opt.side, gi = opt.gi })
        end
    end
    local hl = opt.hl
    if hl then
        local hx, hy = x + hl.x * cs, y + hl.y * cs
        self:border(hx, hy, hl.w * cs, hl.h * cs, C.good, 1)
        self:border(hx + 1, hy + 1, hl.w * cs - 2, hl.h * cs - 2, C.good, 1)
    end
end

local function cellSize(L, w, h, maxCs)
    local cs = math.floor(math.min((w - 4) / math.max(1, L.W), (h - 4) / math.max(1, L.H)))
    return math.max(6, math.min(maxCs or 28, cs))
end

local GRID_WHY = { noGrid = "IGUI_TIF_Grid_NoGrid", noTetris = "IGUI_TIF_Grid_NoTetris", readFail = "IGUI_TIF_Grid_ReadFail" }

-- a pane in grid view (under its head)
function W:drawGridView(side, e, x, y, w, h)
    local lay, why = self:gridLayout(e)
    if not lay then
        self:text(self:fitText(T(GRID_WHY[why] or "IGUI_TIF_Grid_NoGrid"), w - 10), x + 5, y + 4, C.warn)
        local hint = T("IGUI_TIF_Grid_OpenHint")
        for i, l in ipairs(W.wrapLine(hint, w - 10)) do self:text(l, x + 5, y + 6 + i * fontH(), C.dim) end
        return
    end
    local grids = {}
    for gi, L in ipairs(lay.grids) do if not L.floor and not L.prox then grids[#grids + 1] = { L = L, gi = gi } end end
    if #grids == 0 then
        self:text(self:fitText(T("IGUI_TIF_Grid_Floor"), w - 10), x + 5, y + 4, C.dim)
        return
    end
    local maxW = 1
    for _, g in ipairs(grids) do maxW = math.max(maxW, g.L.W) end
    local cs = math.max(8, math.min(28, math.floor((w - 14) / maxW)))
    local labelH = fontH() + 2
    local total = 0
    for _, g in ipairs(grids) do total = total + labelH + g.L.H * cs + 6 end
    local maxScroll = math.max(0, total - h)
    if (self.scroll[side] or 0) > maxScroll then self.scroll[side] = maxScroll end
    local off = self.scroll[side] or 0
    self.scrollBox = self.scrollBox or {}
    self.scrollBox[side] = { x = x, y = y, w = w, h = h, max = maxScroll }
    self:setStencilRect(x, y, w, h)
    self.clip = { x = x, y = y, w = w, h = h }
    local gy = y - off
    local hl = self.spaceHl
    if hl and hl.at and TIF.now() - hl.at > 60000 then hl = nil; self.spaceHl = nil end
    for _, g in ipairs(grids) do
        local L = g.L
        local sc = PK.score(L)
        local label = T("IGUI_TIF_GridLine", tostring(L.W) .. "x" .. tostring(L.H), tostring(sc.free), tostring(sc.rect))
        if #grids > 1 then label = "#" .. g.gi .. "  " .. label end
        if L.unsearched then label = label .. "  " .. T("IGUI_TIF_Unsearched") end
        self:text(self:fitText(label, w - 10), x + 4, gy, L.unsearched and C.warn or C.dim)
        gy = gy + labelH
        local gx = x + math.floor((w - L.W * cs) / 2)
        local thisHl = (hl and hl.c == e.c and hl.gi == g.gi) and hl or nil
        if L.unsearched then
            self:rect(gx, gy, L.W * cs, L.H * cs, C.cell)
            self:border(gx, gy, L.W * cs, L.H * cs, C.warn, 0.6)
        else
            self:drawGrid(L, nil, gx, gy, cs, { hits = true, side = side, e = e, gi = g.gi, hl = thisHl })
        end
        gy = gy + L.H * cs + 6
    end
    self:clearStencilRect()
    self.clip = nil
    if maxScroll > 0 then
        local bh = math.max(16, math.floor(h * h / total))
        local by = y + math.floor((h - bh) * off / maxScroll)
        self:rect(x + w - 6, by, 4, bh, C.border, 0.6)
    end
end

-- a cut that keeps whole letters (the window's own fit)
function W:fitText(s, w)
    s = tostring(s or "")
    if textW(s) <= w then return s end
    local ch = TIF.clusters(s)
    local n = #ch
    while n > 0 do
        local cut = table.concat(ch, "", 1, n)
        if textW(cut .. "..") <= w then return cut .. ".." end
        n = n - 1
    end
    return ".."
end

-- ------------------------------------------------------------------ pane head tools
-- the three small buttons on a pane head (right to left); returns the width used
function W:drawPaneTools(side, e, x, y, w)
    local right = x + w - 2
    local size = 16
    local used = 0
    local function btn(id, icon, t, off, active)
        right = right - size
        if off then t = t .. "\n" .. T("IGUI_TIF_CantNow") .. " " .. T(off) end
        local over = self:hit(id, right, y, size, size, t, { off = off, side = side })
        self:rect(right, y, size, size, active and C.sel or (over and not off and C.hover or C.btn))
        self:border(right, y, size, size, off and C.dim or C.border, off and 0.4 or 0.8)
        local ic = tex(icon)
        if ic then self:drawTextureScaled(ic, right + 1, y + 1, size - 2, size - 2, off and 0.35 or 1, 1, 1, 1) end
        right = right - 2
        used = used + size + 2
    end
    local packWhy = PK.whyNot(e)
    local refillWhy = RF.whyNot(e)
    btn("tool:refill:" .. side, "tif_refill", T("IGUI_TIF_Tip_Refill"), refillWhy and ("IGUI_TIF_Why_" .. refillWhy) or nil)
    btn("tool:pack:" .. side, "tif_pack", T("IGUI_TIF_Tip_Pack") .. "\n" .. T("IGUI_TIF_PackModeNow", T("IGUI_TIF_PackMode_" .. tostring(TIF.get("packMode")))),
        packWhy and ("IGUI_TIF_Why_" .. packWhy) or nil)
    local on = self.gridView and self.gridView[side]
    btn("tool:grid:" .. side, on and "tif_list" or "tif_grid", T(on and "IGUI_TIF_Tip_ListView" or "IGUI_TIF_Tip_GridView"), nil, on)
    -- 1.2.0: the container's label (TIF_WindowStock)
    if self.openLabel then
        btn("tool:label:" .. side, "tif_label", T("IGUI_TIF_Tip_Label"), (not e.lid) and "IGUI_TIF_Why_NoLabel" or nil, e.label ~= nil)
    end
    return used
end

-- an icon button that carries data for its click (off = reason key)
function W:dataBtn(id, icon, x, y, tipKey, off, size, data)
    data = data or {}
    data.off = off
    local tip = T(tipKey)
    if off then tip = tip .. "\n" .. T("IGUI_TIF_CantNow") .. " " .. T(off) end
    local over = self:hit(id, x, y, size, size, tip, data)
    self:rect(x, y, size, size, over and not off and C.hover or C.btn)
    self:border(x, y, size, size, off and C.dim or C.border, off and 0.4 or 0.8)
    local t = tex(icon)
    if t then self:drawTextureScaled(t, x + 2, y + 2, size - 4, size - 4, off and 0.35 or 1, 1, 1, 1) end
    return size
end

-- ------------------------------------------------------------------ opening the tools
function W:openPack(side, mode)
    local e = (side == "src") and self:srcEntry() or self:dstEntry()
    mode = mode or TIF.get("packMode") or "compact"
    local plan = PK.plan(e, self.playerNum, mode)
    local gi = 1
    for i, g in ipairs(plan.grids) do
        if #g.moves > 0 or #(g.merges or {}) > 0 then gi = i; break end
    end
    self.preview = { op = "pack", plan = plan, side = side, gi = gi }
    TIF.log("Window", "Auto Pack preview: %s, mode %s", tostring(e and e.name), mode)
end

function W:openRefill(side)
    local e = (side == "src") and self:srcEntry() or self:dstEntry()
    local plan = RF.plan(e, self.player)
    self.preview = { op = "refill", plan = plan, side = side, nothing = plan.err ~= nil }
end

function W:openSpace(m)
    if not m or not m.item then return end
    local list = PK.spaceFor(m.item, self.player)
    self.preview = { op = "space", m = m, list = list }
    self.scroll.space = 0
end

function W:packMenu(side)
    local ctx = ISContextMenu.get(self.playerNum, getMouseX(), getMouseY())
    for _, mode in ipairs(PK.MODES) do
        local label = T("IGUI_TIF_PackMode_" .. mode) .. ((TIF.get("packMode") == mode) and "  *" or "")
        local opt = ctx:addOption(label, self, function()
            TIF.set("packMode", mode)
            TIF.log("Window", "pack mode = %s", mode)
        end)
        local tt = ISToolTip:new(); tt:initialise(); tt:setVisible(false)
        tt.description = T("IGUI_TIF_PackModeTip_" .. mode)
        opt.toolTip = tt
    end
end

-- right click a stack in grid view / an item row
function W:stackMenu(e, s, m)
    local ctx = ISContextMenu.get(self.playerNum, getMouseX(), getMouseY())
    if s then
        ctx:addOption(T(s.fixed and "IGUI_TIF_UnlockPos" or "IGUI_TIF_LockPos"), self, function()
            PK.togglePos(s.ids, "menu")
        end)
    end
    local item = m and m.item or (s and s.front)
    if item then
        local meta = m or TIF.meta(item, self.player)
        if meta then
            meta.cont, meta.entry = meta.cont or (e and e.c), meta.entry or e
            ctx:addOption(T("IGUI_TIF_FindSpace"), self, W.openSpace, meta)
            ctx:addOption(T(TIF.Locks.ids[tonumber(meta.id)] and "IGUI_TIF_UnlockItem" or "IGUI_TIF_LockItem"), self, function() TIF.Locks.toggle(meta, false) end)
        end
    end
    return ctx
end

-- the items of a stack picked in grid view (source side): select its row
function W:selectStack(e, s)
    if not e or not s then return end
    for _, m in ipairs(e.items or {}) do
        for _, id in ipairs(s.ids) do
            if m.id == id then
                local key = m.groupKey .. "@" .. tostring(e.c)
                self.sel[key] = not self.sel[key] or nil
                return
            end
        end
    end
end

-- ------------------------------------------------------------------ previews
local function big(self, s, x, y, c)
    self:drawText(tostring(s), x, y, c[1], c[2], c[3], 1, UIFont.Large)
end

-- a labelled button whose RIGHT edge is at x (its width from the label)
function W:rightBtn(id, icon, xRight, y, tipKey, label)
    local w = 22 + textW(label) + 8
    return self:iconBtn(id, icon, xRight - w, y, tipKey, nil, 22, false, label)
end

function W:previewBox(bw, bh)
    bw = math.min(self.width - 20, bw)
    bh = math.min(self.height - 34, bh)
    local x, y = math.floor((self.width - bw) / 2), math.floor((self.height - bh) / 2) + 6
    self:rect(0, 24, self.width, self.height - 24, { 0, 0, 0 }, 0.45)
    self:rect(x, y, bw, bh, C.pane, 0.98)
    self:border(x, y, bw, bh, C.accent)
    return x, y, bw, bh
end

function W:drawPackPreview()
    local p = self.preview
    local plan = p.plan
    local x, y, bw, bh = self:previewBox(560, 400)
    local e = plan.entry
    self:text(self:fitText(T("IGUI_TIF_PackTitle", e and e.name or "?"), bw - 16), x + 8, y + 6, C.accent)
    -- mode chips (click = plan again in that mode)
    local cx, cy = x + 8, y + 8 + fontH()
    for _, mode in ipairs(PK.MODES) do
        local label = T("IGUI_TIF_PackMode_" .. mode)
        local cw = textW(label) + 10
        if cx + cw > x + bw - 8 then cx = x + 8; cy = cy + fontH() + 6 end
        local active = plan.mode == mode
        local over = self:hit("pk:mode", cx, cy, cw, fontH() + 4, T("IGUI_TIF_PackModeTip_" .. mode), { mode = mode })
        self:rect(cx, cy, cw, fontH() + 4, active and C.sel or (over and C.hover or C.btn))
        self:border(cx, cy, cw, fontH() + 4, active and C.accent or C.border, active and 1 or 0.5)
        self:text(label, cx + 5, cy + 2, active and C.text or C.dim)
        cx = cx + cw + 4
    end
    local top = cy + fontH() + 10
    local by = y + bh - 28
    if plan.err then
        local msg = T("IGUI_TIF_PackWhy_" .. plan.err)
        for i, l in ipairs(W.wrapLine(msg, bw - 20)) do self:text(l, x + 10, top + (i - 1) * fontH(), C.warn) end
        -- still show the grid as it is
        local g = plan.grids[p.gi or 1]
        if g and not g.L.floor and not g.L.prox then
            local gh = by - top - fontH() * 3 - 8
            local cs = cellSize(g.L, bw - 20, gh, 22)
            self:drawGrid(g.L, nil, x + math.floor((bw - g.L.W * cs) / 2), top + fontH() * 2 + 4, cs)
        end
        self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Close"))
        return
    end
    local g = plan.grids[p.gi or 1] or plan.grids[1]
    -- several grids that change: arrows to switch
    local changing = {}
    for i, gg in ipairs(plan.grids) do if #gg.moves > 0 or #(gg.merges or {}) > 0 then changing[#changing + 1] = i end end
    if #changing > 1 then
        local label = T("IGUI_TIF_GridN", tostring(p.gi or 1), tostring(#plan.grids))
        self:text(label, x + bw - 70 - textW(label), top - fontH() - 6, C.dim)
        self:iconBtn("pk:grid", "tif_arrow", x + bw - 30, top - fontH() - 8, "IGUI_TIF_Tip_NextGrid", nil, 18)
    end
    local lines = {}
    if plan.mode == "merge" then
        lines[#lines + 1] = { T("IGUI_TIF_MergeLine", tostring(plan.merges)), C.text }
        for _, m in ipairs(g.merges or {}) do
            local nm = m.stacks[1].name
            lines[#lines + 1] = { nm .. ": " .. #m.stacks .. " -> " .. m.need, C.dim }
            if #lines >= 4 then break end
        end
    else
        lines[#lines + 1] = { T("IGUI_TIF_FreeRectLine", tostring(g.before.rect), tostring(g.after.rect)), (g.after.rect >= g.before.rect) and C.good or C.warn }
        lines[#lines + 1] = { T("IGUI_TIF_FreeAreasLine", tostring(g.before.areas), tostring(g.after.areas)), (g.after.areas <= g.before.areas) and C.good or C.warn }
        lines[#lines + 1] = { T("IGUI_TIF_MovedLine", tostring(#g.moves), tostring(plan.moved)), C.text }
        if g.worse then lines[#lines + 1] = { T("IGUI_TIF_PackWorse"), C.warn } end
        if PK.gravityOn() then lines[#lines + 1] = { T("IGUI_TIF_PackGravity"), C.dim } end
    end
    local linesH = #lines * fontH() + 4
    local gh = by - top - linesH - fontH() - 8
    local half = math.floor((bw - 30) / 2)
    if plan.mode == "merge" then
        local cs = cellSize(g.L, bw - 20, gh, 32)
        self:text(T("IGUI_TIF_Now"), x + 10, top, C.dim)
        self:drawGrid(g.L, nil, x + math.floor((bw - g.L.W * cs) / 2), top + fontH() + 2, cs)
    else
        local cs = cellSize(g.L, half, gh, 32)
        local lx = x + 10 + math.floor((half - g.L.W * cs) / 2)
        local rx = x + 20 + half + math.floor((half - g.L.W * cs) / 2)
        self:text(T("IGUI_TIF_Now"), x + 10, top, C.dim)
        self:text(T("IGUI_TIF_After"), x + 20 + half, top, C.accent)
        self:drawGrid(g.L, nil, lx, top + fontH() + 2, cs)
        self:drawGrid(g.L, g.pos, rx, top + fontH() + 2, cs)
    end
    local ly = by - linesH
    for i, l in ipairs(lines) do self:text(self:fitText(l[1], bw - 20), x + 10, ly + (i - 1) * fontH(), l[2]) end
    self:iconBtn("pv:ok", "tif_check", x + 8, by, "IGUI_TIF_Tip_ConfirmPack", nil, 22, false, T("IGUI_TIF_ConfirmPack"))
    self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Cancel"))
end

function W:drawRefillPreview()
    local p = self.preview
    local plan = p.plan
    local x, y, bw, bh = self:previewBox(460, 260)
    local e = plan.entry
    self:text(self:fitText(T("IGUI_TIF_RefillTitle", e and e.name or "?"), bw - 16), x + 8, y + 6, C.accent)
    local by = y + bh - 28
    if plan.err then
        for i, l in ipairs(W.wrapLine(T("IGUI_TIF_RefillWhy_" .. plan.err), bw - 20)) do self:text(l, x + 10, y + 12 + i * fontH(), C.warn) end
        self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Close"))
        return
    end
    local cols = {
        { T("IGUI_TIF_Pours"), plan.pours, C.good },
        { T("IGUI_TIF_Freed"), plan.freed, C.accent },
        { T("IGUI_TIF_Guarded"), #plan.prot, C.bad },
    }
    local cw = math.floor((bw - 16) / 3)
    for i, c in ipairs(cols) do
        local cx = x + 8 + (i - 1) * cw
        self:text(self:fitText(c[1], cw - 4), cx, y + 28, C.dim)
        big(self, c[2], cx, y + 28 + fontH(), c[3])
    end
    local ly = y + 30 + fontH() + getTextManager():getFontHeight(UIFont.Large) + 6
    for _, g in ipairs(plan.groups) do
        if ly + fontH() > by - 4 then self:text("...", x + 10, ly, C.dim); break end
        self:text(self:fitText(RF.groupLine(g), bw - 20), x + 10, ly, C.text)
        ly = ly + fontH() + 1
    end
    self:iconBtn("pv:ok", "tif_check", x + 8, by, "IGUI_TIF_Tip_ConfirmRefill", nil, 22, false, T("IGUI_TIF_ConfirmRefill"))
    self:rightBtn("pv:cancel", "tif_close", x + bw - 8, by, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Cancel"))
end

local SPOT_WORD = { stack = "IGUI_TIF_Space_Stack", spot = "IGUI_TIF_Space_Spot", afterPack = "IGUI_TIF_Space_AfterPack" }
function W:drawSpacePanel()
    local p = self.preview
    local x, y, bw, bh = self:previewBox(480, 340)
    local m = p.m
    local t = m.item and call(m.item, "getTex")
    if t then self:drawTextureScaledAspect(t, x + 8, y + 6, 20, 20, 1, 1, 1, 1) end
    self:text(self:fitText(T("IGUI_TIF_SpaceTitle", m.name, tostring(m.w) .. "x" .. tostring(m.h)), bw - 40), x + 32, y + 8, C.accent)
    local ly, lh = y + 32, bh - 32 - 34
    local rowH = fontH() * 2 + 8
    local list = p.list or {}
    if #list == 0 then
        self:text(self:fitText(T("IGUI_TIF_Space_None"), bw - 20), x + 10, ly + 4, C.warn)
    end
    local total = #list * rowH
    local maxScroll = math.max(0, total - lh)
    if (self.scroll.space or 0) > maxScroll then self.scroll.space = maxScroll end
    local off = self.scroll.space or 0
    self.scrollBox = self.scrollBox or {}
    self.scrollBox.space = { x = x, y = ly, w = bw, h = lh, max = maxScroll }
    self:setStencilRect(x + 2, ly, bw - 4, lh)
    self.clip = { x = x + 2, y = ly, w = bw - 4, h = lh }
    for i, r in ipairs(list) do
        local ry = ly + (i - 1) * rowH - off
        if ry + rowH >= ly and ry <= ly + lh then
            local e = r.e
            self:rect(x + 6, ry, bw - 12, rowH - 3, C.row)
            local icon = tex(W.KIND_ICON and W.KIND_ICON[e.kind] or "tif_k_box")
            if icon then self:drawTextureScaled(icon, x + 9, ry + 3, rowH - 9, rowH - 9, e.reach and 1 or 0.5, 1, 1, 1) end
            local nameW = bw - rowH - 120
            local dist = e.carried and "" or ("  " .. string.format("%.1f", e.dist or 0))
            self:text(self:fitText(e.name .. dist, nameW), x + rowH + 6, ry + 2, (e.reach or e.carried) and C.text or C.dim)
            local word, col
            if r.spot then
                word = T(SPOT_WORD[r.spot.kind] or "IGUI_TIF_Space_Spot", tostring(r.spot.x + 1), tostring(r.spot.y + 1))
                if r.spot.rot then word = word .. "  " .. T("IGUI_TIF_Rotated") end
                col = (r.spot.kind == "afterPack") and C.warn or C.good
            else
                word = T("IGUI_TIF_Space_" .. tostring(r.why or "NoRoom"))
                if r.why == "NoGridOpen" and r.est ~= nil then word = word .. "  " .. T(r.est and "IGUI_TIF_Space_EstYes" or "IGUI_TIF_Space_EstNo") end
                col = (r.why == "NoGridOpen") and C.dim or C.bad
            end
            self:text(self:fitText(word, nameW), x + rowH + 6, ry + 3 + fontH(), col)
            local bx = x + bw - 12
            if r.spot and (e.reach or e.carried) then
                bx = bx - 22
                self:dataBtn("sp:move", "tif_moveall", bx, ry + 5, r.spot.kind == "afterPack" and "IGUI_TIF_Tip_PackMoveHere" or "IGUI_TIF_Tip_MoveHere",
                    Q.running and "IGUI_TIF_Why_Busy" or nil, 22, { r = r })
            end
            bx = bx - 24
            self:dataBtn("sp:show", "tif_locate", bx, ry + 5, "IGUI_TIF_Tip_ShowSpace", nil, 22, { r = r })
        end
    end
    self:clearStencilRect()
    self.clip = nil
    self:rightBtn("pv:cancel", "tif_close", x + bw - 8, y + bh - 28, "IGUI_TIF_Tip_Cancel", T("IGUI_TIF_Close"))
end

-- ------------------------------------------------------------------ preview clicks
function W:previewClick(r)
    local p = self.preview
    if not r then return true end
    if r.id == "pv:cancel" then
        self.preview = nil
        TIF.log("Window", "%s preview closed", tostring(p.op))
    elseif r.id == "pv:ok" then
        self.preview = nil
        if p.op == "pack" then
            local ok, why, res = PK.apply(p.plan)
            if ok then
                if p.plan.mode == "merge" then self:say(T("IGUI_TIF_MergeDone", tostring(res.merged)), C.good)
                else self:say(T("IGUI_TIF_PackDone", tostring(res.moved)), C.good) end
            else
                self:say(T("IGUI_TIF_PackWhy_" .. tostring(why)), C.warn)
            end
        elseif p.op == "refill" then
            self:run(p.plan)
        else
            self:run(p.plan)
        end
    elseif r.id == "pk:mode" then
        TIF.set("packMode", r.data.mode)
        self:openPack(p.side, r.data.mode)
    elseif r.id == "pk:grid" then
        local n = #p.plan.grids
        local gi = p.gi or 1
        for _ = 1, n do
            gi = gi % n + 1
            local g = p.plan.grids[gi]
            if #g.moves > 0 or #(g.merges or {}) > 0 then break end
        end
        p.gi = gi
    elseif r.id == "sp:show" then
        local s = r.data.r
        self.preview = nil
        self:showSpace(s)
    elseif r.id == "sp:move" then
        if r.data.off then self:say(T(r.data.off), C.warn); return true end
        local s = r.data.r
        self.preview = nil
        self:moveToSpace(p.m, s)
    end
    return true
end

-- Space Finder "Show": that container becomes the target, in grid view, the place outlined
function W:showSpace(r)
    local e = r.e
    if e.c == self.src then self.src, self.dst = self.dst, self.src else self.dst = e.c end
    self.gridView = self.gridView or {}
    self.gridView.dst = true
    if r.spot then
        self.spaceHl = { c = e.c, gi = r.spot.gi, x = r.spot.x, y = r.spot.y, w = r.spot.w, h = r.spot.h, at = TIF.now() }
    end
    self:say(T("IGUI_TIF_SpaceShown", e.name), C.accent)
    TIF.log("Space", "shown: %s", tostring(e.name))
end

-- Space Finder "Move here": that one item (Auto Pack Compact first when the
-- place exists only after packing)
function W:moveToSpace(m, r)
    local e = r.e
    if r.spot and r.spot.kind == "afterPack" then
        local plan = PK.plan(e, self.playerNum, "compact")
        local ok, why = PK.apply(plan)
        if not ok then self:say(T("IGUI_TIF_PackWhy_" .. tostring(why or plan.err)), C.warn); return end
    end
    local srcEntry = m.entry or SC.entryOf(m.cont) or { c = call(m.item, "getContainer"), name = "?" }
    local plan = { op = "selected", moves = { { m = m, src = srcEntry, dst = e } }, prot = {}, nospace = {}, why = {} }
    self:showSpace(r)
    self:run(plan)
end

-- ------------------------------------------------------------------ queue messages
local oldDone = Q.onDone
Q.onDone = function(r, why)
    local w = TIF.instance
    if w and r and r.op == "refill" then
        local col = (r.failed == 0 and r.gone == 0) and C.good or C.warn
        w:say(T("IGUI_TIF_RefillDone", tostring(r.poured), tostring(r.used + r.emptied)), col)
        return
    end
    if oldDone then return oldDone(r, why) end
end

return W
