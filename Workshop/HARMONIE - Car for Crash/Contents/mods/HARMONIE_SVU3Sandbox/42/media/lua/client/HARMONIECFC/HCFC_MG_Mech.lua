--[[
    HARMONIE - Car for Crash 2.1: mechanical (engine) workshop (client).

    B1 mech_bolts     grab a bolt and turn it counter-clockwise (circular
                      drag) until it comes out; rusted bolts need breaking
                      loose gently; tightening by mistake, rounding a head
    B2 mech_assemble  exploded view: drag the parts onto their ghost outlines
                      in order; R / right-click / wheel turns a part; forcing
                      a part the wrong way round is a major error
    B3 mech_torque    set the torque wrench to the spec, pull each bolt in
                      the crisscross sequence until the wrench clicks, let go
    B4 mech_test      crank the engine on the test rig: what went wrong
                      before shows (out-of-sequence bolts leak, a forced part
                      vibrates); fix and test again
    Tier: more bolts, rusted bolts, sequence rules, more parts, turned parts,
    a two-pass torque.
]]--

require "HARMONIECFC/HCFC_MG_Core"

local M = HCFCMG
local T, clamp = M.T, M.clamp

-- ============================================================ B1 bolts
local Bolts = {}
function Bolts:enter(g)
    local n = clamp(4 + math.floor(g.cx), 4, 10)
    self.cover = { x = self.W * 0.18, y = self.H * 0.16, w = self.W * 0.64, h = self.H * 0.62 }
    local c = self.cover
    self.bolts = {}
    local rusted = math.floor(g.cx / 1.5)
    for i = 1, n do
        local a = (i - 1) / n * math.pi * 2 - math.pi / 2
        local bx = c.x + c.w / 2 + math.cos(a) * (c.w / 2 - 34)
        local by = c.y + c.h / 2 + math.sin(a) * (c.h / 2 - 34)
        self.bolts[i] = { x = bx, y = by, ang = M.rnd(0, 1), turned = 0, back = 0, rusted = i <= rusted and (i % 2 == 1 or rusted >= n / 2), broke = 0, out = false, tick = 0 }
    end
    self.need = math.pi * 3
    self.useOrder = g.cx >= 2.5
    if self.useOrder then
        -- star order: 1, opposite, then the next pair
        local order, k = {}, 1
        local half = math.floor(n / 2)
        for i = 1, half do
            order[#order + 1] = i
            order[#order + 1] = i + half
        end
        if n % 2 == 1 then order[#order + 1] = n end
        for rank, idx in ipairs(order) do self.bolts[idx].rank = rank end
        self.nextRank = 1
    end
    self.roundAt = 9 + 6 * g.assist
    self.hint = "mech_bolts_1"
end
function Bolts:outCount()
    local n = 0
    for _, b in ipairs(self.bolts) do if b.out then n = n + 1 end end
    return n
end
function Bolts:down(g, mx, my, btn)
    if btn ~= 0 then return end
    for _, b in ipairs(self.bolts) do
        if not b.out and M.dist(mx, my, b.x, b.y) <= 24 then
            if self.useOrder and b.rank ~= self.nextRank and not b.orderNoted then
                b.orderNoted = true
                g:minor("Order", 2)
            end
            self.grab = b
            self.prev = M.atan2(my - b.y, mx - b.x)
            return
        end
    end
end
function Bolts:up(g) self.grab = nil end
function Bolts:update(g, dt, mx, my)
    local b = self.grab
    if not b or not g.held then return end
    if M.dist(mx, my, b.x, b.y) < 10 then return end
    local cur = M.atan2(my - b.y, mx - b.x)
    local d = M.angDiff(cur, self.prev)
    self.prev = cur
    local loosen = -d -- screen y points down: counter-clockwise = angle going down
    local rate = math.abs(d) / math.max(dt, 0.001)
    if loosen > 0 then
        local gain = loosen
        if b.rusted and b.broke < 0.8 then
            gain = loosen * (0.5 + 0.3 * g.assist)
            b.broke = b.broke + gain
            if rate > self.roundAt and not b.rounded then b.rounded = true; g:minor("Rounded", 3) end
        end
        b.turned = b.turned + gain
        b.back = math.max(0, b.back - loosen)
    else
        b.back = b.back + (-loosen)
        b.turned = math.max(0, b.turned - (-loosen) * 0.5)
        if b.back > math.pi then b.back = 0; g:major("Overtight") end
    end
    b.ang = b.ang - d
    b.tick = b.tick + math.abs(d)
    if b.tick > 0.6 then b.tick = 0; g:sound("Ratchet") end
    if b.turned >= self.need then
        b.out = true
        self.grab = nil
        if self.useOrder and b.rank == self.nextRank then self.nextRank = self.nextRank + 1
        elseif self.useOrder then
            -- skip ahead: the order goes on from the lowest bolt still in
            local low = 999
            for _, o in ipairs(self.bolts) do if not o.out and o.rank < low then low = o.rank end end
            self.nextRank = low
        end
        g:sound("BoltFree")
        g:spark(b.x, b.y, 3, M.C.steel, 60)
        if self:outCount() >= #self.bolts then
            local rounded = 0
            for _, o in ipairs(self.bolts) do if o.rounded then rounded = rounded + 1 end end
            g.jobData.rounded = rounded
            g:stageDone()
        end
    end
end
function Bolts:draw(g)
    local C = M.C
    local c = self.cover
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    g:Img("plate", c.x, c.y, c.w, c.h)
    g:Bd(c.x, c.y, c.w, c.h, C.bg, 1)
    -- tray
    g:R(self.W - 70, 20, 56, self.H - 40, C.bg, 0.8)
    g:TxC(T("IGUI_HCFC_I_Tray"), self.W - 42, 24, C.dim)
    local k = 0
    for _, b in ipairs(self.bolts) do
        if b.out then
            g:Img(M.boltFrame(b.ang), self.W - 58, 44 + k * 34, 32, 32)
            k = k + 1
        else
            local sz = 44
            local lift = clamp(b.turned / self.need, 0, 1) * 6
            g:Img(M.boltFrame(b.ang), b.x - sz / 2, b.y - sz / 2 - lift, sz, sz)
            if b.rusted and b.broke < 0.8 then g:Img("rust", b.x - 18, b.y - 18, 36, 36, C.white, 0.7) end
            if b.rank then g:TxC(tostring(b.rank), b.x, b.y + 22, (b.rank == self.nextRank) and C.hi or C.dim) end
            if b.turned > 0 then g:R(b.x - 20, b.y - 30, 40 * clamp(b.turned / self.need, 0, 1), 3, C.good, 1) end
            if b.rounded then g:Ring(b.x, b.y, 24, C.warn, 0.8) end
        end
    end
    -- direction guide around the grabbed (or hovered) bolt
    local b = self.grab
    if not b then
        local mx, my = g:wsMouse()
        for _, o in ipairs(self.bolts) do if not o.out and M.dist(mx, my, o.x, o.y) <= 24 then b = o end end
    end
    if b then
        local t = (M.now() % 1200) / 1200
        for i = 0, 5 do
            local a = -(t + i / 6) * math.pi * 2
            g:Disc(b.x + math.cos(a) * 34, b.y + math.sin(a) * 34, 3 - i * 0.3, C.hi, 1 - i * 0.12)
        end
    end
end
function Bolts:panel(g, x, y, w)
    local C = M.C
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_BoltsOut"), self:outCount() .. " / " .. #self.bolts)
    local b = self.grab
    if b then
        h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Turns"), b.turned, self.need, nil, nil, string.format("%.1f / %.1f", b.turned / (2 * math.pi), self.need / (2 * math.pi)))
        if b.back > 0.2 then h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Tighten"), T("IGUI_HCFC_UI_Wrong"), C.bad) end
        if b.rusted and b.broke < 0.8 then h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Rusted"), T("IGUI_HCFC_UI_Gently"), C.warn) end
    end
    if self.useOrder then h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_NextBolt"), tostring(self.nextRank), C.hi) end
    return h
end

-- ============================================================ B2 assemble
local Asm = {}
local PARTS = {
    { name = "gasket", w = 140, h = 24 },
    { name = "head", w = 140, h = 44 },
    { name = "manifold", w = 140, h = 36 },
    { name = "bracket", w = 100, h = 30 },
    { name = "scoop", w = 140, h = 40 },
}
local BLOCK = { w = 140, h = 70 }
function Asm:enter(g)
    local n = clamp(2 + math.floor(g.cx / 1.3), 2, 5)
    self.scale = 1.25
    local s = self.scale
    self.baseX = self.W * 0.64
    self.baseY = self.H * 0.88 - BLOCK.h * s
    self.parts = {}
    local top = self.baseY
    for i = 1, n do
        local p = PARTS[i]
        local w, h = p.w * s, p.h * s
        top = top - h + 2
        local flip = (g.cx >= 1 and M.rnd(0, 1) < 0.5) and 1 or 0
        self.parts[i] = { name = p.name, w = w, h = h, tx = self.baseX - w / 2, ty = top, flip = flip, placed = false,
            x = 20 + ((i - 1) % 2) * 10, y = 20 + (i - 1) * (self.H - 40) / n }
    end
    self.snapR = 26 + 14 * g.assist
    self.forced = 0
    self.hint = "mech_asm_1"
end
function Asm:nextPart()
    for i, p in ipairs(self.parts) do if not p.placed then return i, p end end
    return nil
end
function Asm:partAt(mx, my)
    for i = #self.parts, 1, -1 do
        local p = self.parts[i]
        if not p.placed and mx >= p.x and mx <= p.x + p.w and my >= p.y and my <= p.y + p.h then return p end
    end
    return nil
end
function Asm:down(g, mx, my, btn)
    local p = self.drag or self:partAt(mx, my)
    if not p then return end
    if btn == 1 then p.flip = 1 - p.flip; g:sound("Click"); return end
    self.drag = p
    self.off = { mx - p.x, my - p.y }
end
function Asm:key(g, k) if k == "rotate" and self.drag then self.drag.flip = 1 - self.drag.flip; g:sound("Click") end end
function Asm:wheel(g, del) if self.drag then self.drag.flip = 1 - self.drag.flip end end
function Asm:update(g, dt, mx, my)
    local p = self.drag
    if p and g.held then
        p.x, p.y = mx - self.off[1], my - self.off[2]
    end
end
function Asm:up(g, mx, my)
    local p = self.drag
    self.drag = nil
    if not p then return end
    local near = M.dist(p.x, p.y, p.tx, p.ty) <= self.snapR
    if not near then return end
    local idx = self:nextPart()
    if self.parts[idx] ~= p then
        g:minor("OrderPart", 2)
        p.x, p.y = 20, p.y
        return
    end
    if p.flip ~= 0 then
        self.forced = self.forced + 1
        if g:major("Forced") then p.forcedOnce = true end
        p.x = 20
        return
    end
    p.placed = true
    p.x, p.y = p.tx, p.ty
    g:sound("Snap")
    if not self:nextPart() then
        g.jobData.forced = self.forced
        g.jobData.parts = self.parts
        g.jobData.asm = { baseX = self.baseX, baseY = self.baseY, scale = self.scale }
        g:stageDone()
    end
end
function Asm:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    g:R(0, 0, self.W * 0.3, self.H, C.bg, 0.5)
    g:TxC(T("IGUI_HCFC_I_Parts"), self.W * 0.15, 4, C.dim)
    local s = self.scale
    g:R(self.baseX - 110, self.baseY + BLOCK.h * s, 220, 10, C.steel, 1)
    g:Img("part_block_0", self.baseX - BLOCK.w * s / 2, self.baseY, BLOCK.w * s, BLOCK.h * s)
    local idx = self:nextPart()
    for i, p in ipairs(self.parts) do
        if not p.placed then
            local col = C.dim
            if self.drag == p then
                local near = M.dist(p.x, p.y, p.tx, p.ty) <= self.snapR
                col = near and ((i == idx and p.flip == 0) and C.good or C.bad) or C.hi
            elseif i == idx and g.assist > 0.2 then
                col = C.hi
            end
            g:Img("part_" .. p.name .. "_0", p.tx, p.ty, p.w, p.h, col, (self.drag == p or i == idx) and 0.35 or 0.12)
            g:Bd(p.tx, p.ty, p.w, p.h, col, 0.5)
        end
    end
    for _, p in ipairs(self.parts) do
        if p.placed then g:Img("part_" .. p.name .. "_0", p.x, p.y, p.w, p.h) end
    end
    for i, p in ipairs(self.parts) do
        if not p.placed then
            g:Img("part_" .. p.name .. "_" .. p.flip, p.x, p.y, p.w, p.h)
            if i == idx and g.assist > 0.2 and self.drag ~= p then g:Bd(p.x - 2, p.y - 2, p.w + 4, p.h + 4, C.hi, 0.8) end
        end
    end
end
function Asm:panel(g, x, y, w)
    local C = M.C
    local placed = 0
    for _, p in ipairs(self.parts) do if p.placed then placed = placed + 1 end end
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Placed"), placed .. " / " .. #self.parts)
    local _, nxt = self:nextPart()
    if nxt then h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_NextPart"), T("IGUI_HCFC_P_" .. nxt.name), C.hi) end
    if self.drag then
        h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Orient"), T(self.drag.flip == 0 and "IGUI_HCFC_UI_Right" or "IGUI_HCFC_UI_Turned"), self.drag.flip == 0 and C.good or C.warn)
    end
    h = h + 6 + g:wrap(T("IGUI_HCFC_UI_NotchTip"), x, y + h + 6, w, C.dim)
    return h
end

-- ============================================================ B3 torque
local Tq = {}
function Tq:enter(g)
    local jd = g.jobData
    local asm = jd.asm or { baseX = self.W * 0.64, baseY = self.H * 0.88 - 70 * 1.25, scale = 1.25 }
    self.asm = asm
    self.parts = jd.parts
    local n = clamp(4 + math.floor(g.cx / 1.5) * 2, 4, 8)
    self.spec = 40 + 5 * math.floor(g.cx)
    self.twoPass = g.cx >= 2.5
    self.pass = self.twoPass and 1 or 2
    self.preset = 20
    self.k = 0.45
    local cols = n / 2
    local x0, w = asm.baseX - 120, 240
    local yTop = asm.baseY - 50
    self.bolts = {}
    for i = 1, n do
        local row = (i <= cols) and 0 or 1
        local col = (i - 1) % cols
        self.bolts[i] = { x = x0 + w * (col + 0.5) / cols, y = yTop + row * 60, t = 0, ok = false }
    end
    -- crisscross: middle out, alternating rows
    local order = {}
    local mid = (cols + 1) / 2
    local idx = {}
    for c = 1, cols do idx[c] = c end
    table.sort(idx, function(a, b) return math.abs(a - mid) < math.abs(b - mid) or (math.abs(a - mid) == math.abs(b - mid) and a < b) end)
    for k, c in ipairs(idx) do
        if k % 2 == 1 then order[#order + 1] = c; order[#order + 1] = c + cols
        else order[#order + 1] = c + cols; order[#order + 1] = c end
    end
    for rank, i in ipairs(order) do self.bolts[i].rank = rank end
    self.nextRank = 1
    self.hint = "mech_torque_1"
end
-- the next bolt of the sequence: the lowest rank not yet in its band
function Tq:advance()
    local low = 999
    for _, o in ipairs(self.bolts) do if not self:band(o) and o.rank < low then low = o.rank end end
    self.nextRank = low == 999 and #self.bolts or low
end
function Tq:target() return self.pass == 1 and math.floor(self.spec / 2) or self.spec end
function Tq:band(b) local t = self:target(); return b.t >= t * 0.95 and b.t <= t * 1.10 end
function Tq:down(g, mx, my, btn)
    for _, b in ipairs(self.bolts) do
        if M.dist(mx, my, b.x, b.y) <= 20 then
            if btn == 1 then b.t = 0; b.ok = false; g:sound("Ratchet"); return end
            if b.rank ~= self.nextRank then
                if not b.seqNoted then b.seqNoted = true; b.seqErr = true; g:minor("Sequence", 2) end
            end
            self.grab = { b = b, y0 = my, clicked = false, applied = 0 }
            return
        end
    end
end
function Tq:update(g, dt, mx, my)
    local gr = self.grab
    if not gr or not g.held then return end
    gr.applied = math.max(0, (my - gr.y0) * self.k)
    if gr.applied > gr.b.t then gr.b.t = gr.applied end
    if not gr.clicked and gr.applied >= self.preset then
        gr.clicked = true
        g:sound("TorqueClick")
        g:flash(T("IGUI_HCFC_UI_Click"), M.C.good)
    end
end
function Tq:up(g)
    local gr = self.grab
    self.grab = nil
    if not gr then return end
    local b = gr.b
    if gr.clicked and gr.applied > self.preset * 1.25 then
        b.t = 0; b.ok = false
        g:major("Stripped")
        return
    elseif gr.clicked and gr.applied > self.preset * 1.1 then
        g:minor("OverTorque", 3)
    end
    b.ok = self:band(b)
    self:advance()
    local all = true
    for _, o in ipairs(self.bolts) do if not self:band(o) then all = false end end
    if all then
        if self.pass == 1 then
            self.pass = 2
            self.nextRank = 1
            for _, o in ipairs(self.bolts) do o.ok = false end
            self.hint = "mech_torque_2"
            g:sound("Stage")
        else
            g.jobData.torque = self.bolts
            g:stageDone()
        end
    end
end
function Tq:button(g, id)
    if id == "minus" then self.preset = clamp(self.preset - 5, 10, 120); g:sound("Ratchet")
    elseif id == "plus" then self.preset = clamp(self.preset + 5, 10, 120); g:sound("Ratchet") end
end
function Tq:wheel(g, del) self.preset = clamp(self.preset + (del < 0 and 5 or -5), 10, 120) end
local function drawStack(g, asm, parts)
    local s = asm.scale
    g:R(asm.baseX - 110, asm.baseY + 70 * s, 220, 10, M.C.steel, 1)
    g:Img("part_block_0", asm.baseX - 70 * s, asm.baseY, 140 * s, 70 * s)
    if parts then for _, p in ipairs(parts) do g:Img("part_" .. p.name .. "_0", p.tx, p.ty, p.w, p.h) end end
end
function Tq:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    drawStack(g, self.asm, self.parts)
    g:R(self.asm.baseX - 130, self.asm.baseY - 70, 260, 130, C.bg, 0.45)
    for _, b in ipairs(self.bolts) do
        local col = self:band(b) and C.good or (b.t > self:target() * 1.1 and C.bad or (b.t > 0 and C.warn or C.dim))
        g:Img(M.boltFrame(b.t / 20), b.x - 16, b.y - 16, 32, 32)
        g:Ring(b.x, b.y, 19, col, 1)
        g:TxC(tostring(b.rank), b.x, b.y + 18, b.rank == self.nextRank and C.hi or C.dim)
    end
    local gr = self.grab
    if gr then
        local b = gr.b
        local my = gr.y0 + gr.applied / self.k
        g:Line(b.x, b.y, b.x, my, 6, C.steel, 1)
        g:R(b.x - 14, my - 6, 28, 12, gr.clicked and C.good or C.text, 1)
    end
    -- spec card
    g:R(16, 16, 200, 64, C.surface, 0.95)
    g:Bd(16, 16, 200, 64, C.warn, 1)
    g:Tx(T("IGUI_HCFC_I_Spec"), 24, 22, C.warn)
    local specText = self.twoPass and T("IGUI_HCFC_UI_TwoPass", tostring(math.floor(self.spec / 2)), tostring(self.spec)) or (self.spec .. " Nm")
    g:Tx(specText, 24, 42, C.text, UIFont.Medium)
    g:Tx(T("IGUI_HCFC_I_Preset"), 16, 96, C.dim)
    g:button("s:minus", 16, 114, 34, 28, "-", true)
    g:TxC(self.preset .. " Nm", 96, 118, C.text, UIFont.Medium)
    g:button("s:plus", 142, 114, 34, 28, "+", true)
end
function Tq:panel(g, x, y, w)
    local C = M.C
    local gr = self.grab
    local v = gr and gr.applied or 0
    local h = g:dial(x + w / 2, y + 62, 60, v, 120, self.preset * 0.95, self.preset * 1.1, T("IGUI_HCFC_I_Torque"), tostring(math.floor(v)) .. " Nm")
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Pass"), self.pass == 1 and "1 / 2" or (self.twoPass and "2 / 2" or "1 / 1"))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Target"), self:target() .. " Nm", self.preset == self:target() and C.good or C.warn)
    local okN = 0
    for _, b in ipairs(self.bolts) do if self:band(b) then okN = okN + 1 end end
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_BoltsOk"), okN .. " / " .. #self.bolts)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_NextBolt"), tostring(self.nextRank), C.hi)
    return h
end

-- ============================================================ B4 test
local Test = {}
function Test:enter(g)
    local jd = g.jobData
    self.asm = jd.asm or { baseX = self.W * 0.64, baseY = self.H * 0.88 - 70 * 1.25, scale = 1.25 }
    self.parts = jd.parts
    self.faults = {}
    for _, b in ipairs(jd.torque or {}) do
        if b.seqErr then self.faults[#self.faults + 1] = { kind = "Leak", x = b.x, y = b.y, need = 0.8, prog = 0 } end
    end
    if (jd.forced or 0) > 0 and self.parts and self.parts[1] then
        local p = self.parts[#self.parts]
        self.faults[#self.faults + 1] = { kind = "Vibration", x = p.tx + p.w / 2, y = p.ty + p.h / 2, need = 1.2, prog = 0 }
    end
    self.rpm, self.inZone, self.crank, self.tested, self.cranked = 0, 0, false, false, 0
    self.btn = { x = 30, y = self.H - 90, w = 150, h = 60 }
    self.hint = "mech_test_1"
end
function Test:open()
    local n = 0
    for _, f in ipairs(self.faults) do if not f.fixed then n = n + 1 end end
    return n
end
function Test:down(g, mx, my, btn)
    local b = self.btn
    if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then self.crank = true; return end
    if self.tested then
        for _, f in ipairs(self.faults) do
            if not f.fixed and M.dist(mx, my, f.x, f.y) <= 24 then self.work = f; return end
        end
    end
end
function Test:up(g)
    self.crank = false
    self.work = nil
end
function Test:update(g, dt, mx, my)
    if self.crank and g.held then
        self.rpm = math.min(1400, self.rpm + dt * 700)
        self.cranked = self.cranked + dt
        g:loop("Ratchet")
        if self.rpm >= 800 then self.inZone = self.inZone + dt end
        if self.inZone >= 1 and not self.tested then
            self.tested = true
            if self:open() == 0 then g:stageDone(#self.faults * 3); return end
            self.hint = "mech_test_2"
            g:sound("Beep")
        end
        if self.tested and self:open() > 0 and self.cranked > 4 then g:major("EngineDamage"); self.cranked = 0 end
    else
        self.rpm = math.max(0, self.rpm - dt * 900)
        if self.rpm == 0 then self.inZone, self.cranked = 0, 0 end
    end
    local f = self.work
    if f and g.held then
        f.prog = f.prog + dt
        g:loop("Ratchet")
        if f.prog >= f.need then
            f.fixed = true
            self.work = nil
            g:sound("Snap")
            if self:open() == 0 then self.tested = false; self.inZone = 0; self.hint = "mech_test_3" end
        end
    end
end
function Test:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    drawStack(g, self.asm, self.parts)
    local shake = (self.rpm > 0 and not M.prefs.calm) and math.sin(M.now() / 30) * self.rpm / 700 or 0
    for _, f in ipairs(self.faults) do
        if self.tested and not f.fixed then
            if f.kind == "Leak" then
                local drip = (M.now() % 900) / 900 * 30
                g:Disc(f.x, f.y + drip, 4, C.warn, 1 - drip / 30)
            end
            g:Ring(f.x + (f.kind == "Vibration" and shake or 0), f.y, 22, C.bad, 1)
            g:TxC(T("IGUI_HCFC_D_" .. f.kind), f.x, f.y - 40, C.bad)
            if f.prog > 0 then g:R(f.x - 16, f.y + 24, 32 * clamp(f.prog / f.need, 0, 1), 4, C.good, 1) end
        elseif f.fixed then
            g:Ring(f.x, f.y, 18, C.good, 0.8)
        end
    end
    local b = self.btn
    g:R(b.x, b.y, b.w, b.h, self.crank and C.good or C.surface, 0.9)
    g:Bd(b.x, b.y, b.w, b.h, C.hi, 1)
    g:TxC(T("IGUI_HCFC_B_Crank"), b.x + b.w / 2, b.y + b.h / 2 - 8, C.text, UIFont.Medium)
end
function Test:panel(g, x, y, w)
    local C = M.C
    local h = g:dial(x + w / 2, y + 62, 60, self.rpm, 1400, 800, 1400, T("IGUI_HCFC_I_Rpm"), tostring(math.floor(self.rpm)))
    local leaks, vib = 0, 0
    for _, f in ipairs(self.faults) do
        if not f.fixed and f.kind == "Leak" then leaks = leaks + 1 end
        if not f.fixed and f.kind == "Vibration" then vib = 1 end
    end
    local oil = self.rpm > 0 and (100 - (self.tested and leaks * 18 or 0)) * self.rpm / 1400 or 0
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Oil"), oil, 100, 50, 100, tostring(math.floor(oil)))
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Vibration"), self.tested and vib * 70 + self.rpm / 100 or self.rpm / 100, 100, 0, 30, nil)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Faults"), self.tested and tostring(self:open()) or "-", self:open() > 0 and self.tested and C.bad or C.text)
    return h
end

-- ============================================================ job
M.JOBS.engine = function(g)
    return {
        M.new(Bolts, { id = "mech_bolts", tool = "Base.Ratchet", toolKey = "Ratchet",
            demo = { { 0, 0.5, 0.2, false }, { 0.3, 0.55, 0.2, true }, { 0.8, 0.5, 0.12, true }, { 1.3, 0.45, 0.2, true }, { 1.8, 0.5, 0.28, true }, { 2.3, 0.55, 0.2, true }, { 2.5, 0.55, 0.2, false } } }),
        M.new(Asm, { id = "mech_assemble", tool = "Base.Wrench", toolKey = "Hands",
            demo = { { 0, 0.08, 0.1, false }, { 0.3, 0.08, 0.1, true }, { 1.6, 0.55, 0.62, true }, { 1.9, 0.55, 0.62, false } } }),
        M.new(Tq, { id = "mech_torque", tool = "Base.Wrench", toolKey = "TorqueWrench",
            demo = { { 0, 0.22, 0.28, false }, { 0.3, 0.22, 0.28, true }, { 0.5, 0.22, 0.28, false }, { 1, 0.6, 0.6, false }, { 1.3, 0.6, 0.6, true }, { 2.4, 0.6, 0.85, true }, { 2.6, 0.6, 0.85, false } } }),
        M.new(Test, { id = "mech_test", tool = "Base.Wrench", toolKey = "TestRig",
            demo = { { 0, 0.15, 0.85, false }, { 0.3, 0.15, 0.85, true }, { 2.5, 0.15, 0.85, true }, { 2.7, 0.15, 0.85, false } } }),
    }
end
