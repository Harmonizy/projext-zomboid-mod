--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.6: the map inside our window (client)
--
-- A part of the window that shows the game's own world map (UIWorldMap, the
-- same Java part as the map of the M key) with our areas drawn over it.
-- Which helper functions exist differs between versions of the game, so
-- each one is looked for first. Without them a plain grid with the towns is
-- drawn instead: picking a place works on both.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C = K.Client
local call = K.call
local M = ISPanel:derive("HARMONIE_TWID_Map")
K.Map = M
local function LOG(fmt, ...) K.log("Map", fmt, ...) end
local KIND = { normal = { 0.45, 0.80, 0.52 }, contaminated = { 0.95, 0.74, 0.28 }, danger = { 0.95, 0.36, 0.30 } }
M.KIND = KIND
M.GATE = { soon = { 0.62, 0.84, 1 }, open = { 0.52, 0.86, 0.46 }, shut = { 1, 0.47, 0.38 } }

function M:new(x, y, w, h)
    local o = ISPanel.new(self, x, y, w, h)
    o.background, o.moveWithMouse = false, false
    o.cx, o.cy, o.scale = 10650, 9900, 0.12      -- the plain grid: pixels for one tile
    return o
end
-- ISPanel makes a plain UIElement; a map needs its own Java part
function M:instantiate()
    local ok, err = pcall(function()
        if not UIWorldMap then error("no UIWorldMap") end
        local j = UIWorldMap.new(self)
        local api = j.getAPIv3 and j:getAPIv3() or (j.getAPIv2 and j:getAPIv2()) or j:getAPIv1()
        if api.setMapItem and MapItem and MapItem.getSingleton then api:setMapItem(MapItem.getSingleton()) end
        j:setX(self.x); j:setY(self.y); j:setWidth(self.width); j:setHeight(self.height)
        j:setAnchorLeft(true); j:setAnchorRight(false); j:setAnchorTop(true); j:setAnchorBottom(false)
        self.javaObject, self.mapAPI = j, api
        self:createChildren()
    end)
    if not ok then
        LOG("the game's map part cannot be used here (%s): plain grid", tostring(err))
        self.mapAPI = nil
        ISPanel.instantiate(self)
    end
end
function M:load()
    if self.loaded then return end
    self.loaded = true
    local api = self.mapAPI
    if not api then return end
    local did = {}
    local ok, err = pcall(function()
        if MapUtils and MapUtils.initDefaultMapData then
            MapUtils.initDefaultMapData(self); did[#did + 1] = "initDefaultMapData"
        elseif MapUtils and MapUtils.initDirectoryMapData and getLotDirectories then
            local dirs = getLotDirectories()
            for i = 0, dirs:size() - 1 do MapUtils.initDirectoryMapData(self, "media/maps/" .. dirs:get(i)) end
            did[#did + 1] = "initDirectoryMapData x" .. dirs:size()
        end
        for _, n in ipairs({ "initDefaultStyleV3", "initDefaultStyleV2", "initDefaultStyleV1" }) do
            if MapUtils and MapUtils[n] then MapUtils[n](self); did[#did + 1] = n; break end
        end
        api:setBoundsFromWorld()
    end)
    if not ok or #did < 2 then
        LOG("the world map could not be loaded (%s; done: %s): plain grid", tostring(err), table.concat(did, ", "))
        self.mapAPI = nil
        return
    end
    -- seen from above, so that a circle is a circle; everything is shown
    for _, q in ipairs({ { "Isometric", false }, { "HideUnvisited", false }, { "Players", false } }) do call(api, "setBoolean", q[1], q[2]) end
    LOG("world map ready (%s)", table.concat(did, ", "))
end

-- ------------------------------------------------------------------ world <-> this panel
function M:ui(x, y)
    if self.mapAPI then return self.mapAPI:worldToUIX(x, y), self.mapAPI:worldToUIY(x, y) end
    return self.width / 2 + (x - self.cx) * self.scale, self.height / 2 + (y - self.cy) * self.scale
end
function M:world(px, py)
    if self.mapAPI then return self.mapAPI:uiToWorldX(px, py), self.mapAPI:uiToWorldY(px, py) end
    return self.cx + (px - self.width / 2) / self.scale, self.cy + (py - self.height / 2) / self.scale
end
function M:center(x, y)
    self.cx, self.cy = x, y
    if self.mapAPI then self.mapAPI:centerOn(x, y) end
end
-- so near that "tiles" tiles fill most of the panel
function M:show(x, y, tiles)
    self:center(x, y)
    local room = math.min(self.width, self.height) * 0.62
    if self.mapAPI then
        local z = 22
        while z > 10 do
            self.mapAPI:setZoom(z)
            self.mapAPI:centerOn(x, y)
            if math.abs(self:ui(x + tiles / 2, y) - self:ui(x - tiles / 2, y)) <= room then break end
            z = z - 0.5
        end
    else self.scale = K.clamp(room / tiles, 0.02, 4) end
end

-- ------------------------------------------------------------------ mouse
function M:onMouseDown(x, y)
    self.down = { x = x, y = y, far = false }
    return true
end
function M:onMouseMove(dx, dy)
    local d = self.down
    if not d then return end
    if isMouseButtonDown and not isMouseButtonDown(0) then self.down = nil; return end
    local x, y = self:getMouseX(), self:getMouseY()
    if not d.far and math.abs(x - d.x) + math.abs(y - d.y) < 8 then return end
    d.far = true
    local ax, ay = self:world(d.x, d.y)
    local bx, by = self:world(x, y)
    local ox, oy = self:world(self.width / 2, self.height / 2)
    self:center(ox + ax - bx, oy + ay - by)
    d.x, d.y = x, y
end
function M:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function M:onMouseUpOutside(x, y) self.down = nil end
function M:onMouseUp(x, y)
    local d = self.down
    self.down = nil
    if not d or d.far then return true end
    local wx, wy = self:world(x, y)
    if self.onPick then self.onPick(math.floor(wx), math.floor(wy)) end
    return true
end
function M:onMouseWheel(del)
    if self.mapAPI then self.mapAPI:zoomAt(self:getMouseX(), self:getMouseY(), del)
    else self.scale = K.clamp(self.scale * (del > 0 and 1 / 1.25 or 1.25), 0.01, 6) end
    return true
end

-- ------------------------------------------------------------------ drawing
function M:seg(x1, y1, x2, y2, hw, a, c)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.5 or not self.javaObject then return end
    local nx, ny = -dy / len * hw, dx / len * hw
    local ox, oy = self:getAbsoluteX(), self:getAbsoluteY()
    self.javaObject:DrawTexture(nil, ox + x1 + nx, oy + y1 + ny, ox + x2 + nx, oy + y2 + ny, ox + x2 - nx, oy + y2 - ny, ox + x1 - nx, oy + y1 - ny, c[1], c[2], c[3], a)
end
function M:shape(x, y, shape, w, h, c, fill, line)
    local pts = {}
    if shape == "circle" then
        for i = 0, 40 do
            local t = i / 40 * 2 * math.pi
            pts[#pts + 1] = { self:ui(x + math.cos(t) * w / 2, y + math.sin(t) * w / 2) }
        end
        local cx, cy = self:ui(x, y)
        local r = math.abs(self:ui(x + w / 2, y) - cx)
        local step = math.max(3, math.floor(r / 40))
        local yy = math.max(-r, -cy)
        while yy < math.min(r, self.height - cy) do
            local half = math.sqrt(math.max(0, r * r - (yy + step / 2) ^ 2))
            self:drawRect(cx - half, cy + yy, half * 2, step, fill, c[1], c[2], c[3])
            yy = yy + step
        end
    else
        pts = { { self:ui(x - w / 2, y - h / 2) }, { self:ui(x + w / 2, y - h / 2) }, { self:ui(x + w / 2, y + h / 2) }, { self:ui(x - w / 2, y + h / 2) } }
        pts[5] = pts[1]
        self:drawRect(pts[1][1], pts[1][2], pts[3][1] - pts[1][1], pts[3][2] - pts[1][2], fill, c[1], c[2], c[3])
    end
    for i = 1, #pts - 1 do self:seg(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], line or 1.5, 1, c) end
end
function M:label(x, y, s, c, f)
    f = f or UIFont.Small
    local tm = getTextManager()
    local w, h = tm:MeasureStringX(f, s), tm:getFontHeight(f)
    self:drawRect(x - w / 2 - 5, y, w + 10, h + 2, 0.78, 0.035, 0.045, 0.040)
    self:drawText(s, x - w / 2, y + 1, c[1], c[2], c[3], 1, f)
end
function M:grid()
    self:drawRect(0, 0, self.width, self.height, 1, 0.10, 0.13, 0.12)
    local step = 100
    while step * self.scale < 46 do step = step * 2 end
    local x0, y0 = self:world(0, 0)
    local x = math.floor(x0 / step) * step
    while true do
        local px = self:ui(x, 0)
        if px > self.width then break end
        if px >= 0 then self:drawRect(px, 0, 1, self.height, 0.5, 0.24, 0.30, 0.27) end
        x = x + step
    end
    local y = math.floor(y0 / step) * step
    while true do
        local _, py = self:ui(0, y)
        if py > self.height then break end
        if py >= 0 then self:drawRect(0, py, self.width, 1, 0.5, 0.24, 0.30, 0.27) end
        y = y + step
    end
end
function M:draw()
    self:setStencilRect(0, 0, self.width, self.height)
    if not self.mapAPI then
        self:grid()
        for _, q in ipairs(K.PLACES) do
            local x, y = self:ui(q[2], q[3])
            if x > -80 and y > -20 and x < self.width + 80 and y < self.height + 20 then
                self:drawRect(x - 3, y - 3, 6, 6, 1, 0.62, 0.68, 0.62)
                self:label(x, y + 6, q[1], { 0.72, 0.78, 0.72 })
            end
        end
    end
    local st = C.st
    if st then
        for _, c in ipairs(st.colonies) do
            self:shape(c.x, c.y, "box", c.w, c.h, { 0.42, 0.74, 0.98 }, 0.22)
            local x, y = self:ui(c.x, c.y)
            self:label(x, y - 9, c.name, { 0.62, 0.84, 1 })
        end
        for _, a in ipairs(st.areas) do
            local col = KIND[a.cfg.kind] or KIND.normal
            self:shape(a.x, a.y, a.cfg.shape, a.cfg.w, a.cfg.h, col, a.id == self.picked and 0.40 or 0.22, a.id == self.picked and 3 or 1.5)
            for _, q in ipairs(a.hots or {}) do self:shape(q.x, q.y, "circle", q.r * 2, q.r * 2, KIND.danger, 0.35, 1) end
            local x, y = self:ui(a.x, a.y)
            self:label(x, y - 9, a.name .. "  " .. (a.over and K.T("IGUI_TWID_TimeUp") or a.gate == "soon" and K.T("IGUI_TWID_Gate_soon", K.clock(C.left(a.gateLeft))) or K.clock(C.left(a.left))), a.gate == "soon" and M.GATE.soon or { 1, 1, 1 })
            if a.bk then self:label(x, y + 12 + getTextManager():getFontHeight(UIFont.Small) - 9, K.T("IGUI_TWID_Bk_label"), { 0.96, 0.78, 0.30 }) end
            for _, e in ipairs(a.exits or {}) do
                local ex, ey = self:ui(e.x, e.y)
                self:drawRect(ex - 6, ey - 6, 13, 13, 1, 0.03, 0.04, 0.04)
                self:drawRect(ex - 4, ey - 4, 9, 9, 1, 0.52, 0.86, 0.46)
            end
            for _, e in ipairs(a.marks or {}) do
                local ex, ey = self:ui(e.x, e.y)
                self:shape(e.x, e.y, "circle", K.Missions.REACH * 2, K.Missions.REACH * 2, { 0.62, 0.84, 1 }, 0.3, 1)
                self:drawRect(ex - 6, ey - 6, 13, 13, 1, 0.03, 0.04, 0.04)
                self:drawRect(ex - 4, ey - 4, 9, 9, 1, 0.62, 0.84, 1)
            end
        end
    end
    local d = self.draft
    if d and d.x then
        local col = d.colony and { 0.42, 0.74, 0.98 } or { 1, 0.86, 0.36 }
        self:shape(d.x, d.y, d.shape or "box", d.w, d.h, col, 0.18, 2.5)
        local x, y = self:ui(d.x, d.y)
        self:drawRect(x - 8, y - 1, 17, 3, 1, col[1], col[2], col[3])
        self:drawRect(x - 1, y - 8, 3, 17, 1, col[1], col[2], col[3])
    end
    for _, m in ipairs(K.Party and K.Party.spots() or {}) do
        local x, y = self:ui(m.x, m.y)
        if x > 0 and y > 0 and x < self.width and y < self.height then
            self:drawRect(x - 5, y - 5, 10, 10, 1, 0.03, 0.04, 0.04)
            self:drawRect(x - 3, y - 3, 6, 6, 1, K.Party.COL[1], K.Party.COL[2], K.Party.COL[3])
            self:label(x, y + 7, m.n, K.Party.COL)
        end
    end
    local p = C.me()
    if p then
        local x, y = self:ui(p:getX(), p:getY())
        self:drawRect(x - 5, y - 5, 10, 10, 1, 0.03, 0.04, 0.04)
        self:drawRect(x - 3, y - 3, 6, 6, 1, 0.95, 0.96, 0.92)
    end
    if self.hint then self:label(self.width / 2, 8, self.hint, { 1, 0.86, 0.36 }) end
    local mx, my = self:getMouseX(), self:getMouseY()
    if self.coords and mx >= 0 and my >= 0 and mx < self.width and my < self.height then
        local wx, wy = self:world(mx, my)
        self:label(self.width / 2, self.height - getTextManager():getFontHeight(UIFont.Small) - 8, string.format("%d, %d", wx, wy), { 0.86, 0.88, 0.84 })
    end
    self:clearStencilRect()
end
function M:prerender() end
function M:render()
    if self.broken then return end
    local ok, err = pcall(self.draw, self)
    if not ok then
        self.broken = true
        pcall(self.clearStencilRect, self)
        LOG("DRAW ERROR: %s", tostring(err))
    end
end

return M
