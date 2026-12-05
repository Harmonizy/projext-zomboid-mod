--[[
    HARMONIE - Car for Crash 2.1: welding workshop (client).

    A1 weld_prep     clean the joint (rust / paint along the seam) with the
                     wire wheel, then set the gap and tack the plates
    A2 weld_torch    gas and oxygen valves, tip, ignite, lock a neutral flame
    A3 weld_seam     run the torch along the seam: travel speed sets the heat
                     (too fast = cold bead, dwelling = hot, burn-through)
    A4 weld_inspect  sweep the inspection lens over the bead: the defects are
                     the ones the seam really has (from A3); repair them
    Tier adds complexity: seam corners, paint under the rust, thicker plate
    (a different gas setting), the tip choice, tighter gap. Speeds do not
    change with the tier.
]]--

require "HARMONIECFC/HCFC_MG_Core"

local M = HCFCMG
local T, clamp = M.T, M.clamp

-- the seam (normalised), more corners with complexity
local function seamFor(cx)
    if cx >= 4.5 then return { { 0.07, 0.24 }, { 0.34, 0.24 }, { 0.34, 0.54 }, { 0.64, 0.54 }, { 0.64, 0.80 }, { 0.93, 0.80 } } end
    if cx >= 3 then return { { 0.07, 0.30 }, { 0.46, 0.30 }, { 0.46, 0.70 }, { 0.93, 0.70 } } end
    if cx >= 1.5 then return { { 0.07, 0.38 }, { 0.62, 0.38 }, { 0.62, 0.74 } } end
    return { { 0.07, 0.50 }, { 0.93, 0.50 } }
end

-- shared drawing: the plates and the seam gap
local function drawPlates(st, g, gapPx)
    local C = M.C
    g:Img("plate", 0, 0, st.W, st.H)
    local pts = st.pts
    for i = 1, #pts - 1 do
        g:Line(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], gapPx or 3, C.bg, 0.9)
    end
end

local function samplesAlong(pts, n)
    local L = M.pathLen(pts)
    local out = {}
    for i = 1, n do
        local s = (i - 0.5) / n * L
        local x, y = M.pathAt(pts, s)
        out[i] = { x = x, y = y, s = s }
    end
    return out, L
end

-- ============================================================ A1 prep
local Prep = {}
function Prep:enter(g)
    local jd = g.jobData
    jd.seamNorm = jd.seamNorm or seamFor(g.cx)
    self.pts = M.pathScale(jd.seamNorm, self.W, self.H)
    self.spots = samplesAlong(self.pts, 36)
    local layers = g.cx >= 2 and 2 or 1
    for i, p in ipairs(self.spots) do
        p.d = (M.rnd(0, 1) < 0.35 + 0.1 * g.cx) and layers or 1
        p.d0 = p.d
        p.over, p.gouged = 0, false
    end
    self.phase = "clean"
    self.radius = 24 + 8 * g.assist
    self.gap = M.rnd(4.5, 6)
    self.gapLo, self.gapHi = 1.5 - 0.3 * g.assist, 2.5 + 0.3 * g.assist - 0.1 * math.min(g.cx, 3)
    self.hint = "weld_prep_1"
end
function Prep:cleanFrac()
    local n = 0
    for _, p in ipairs(self.spots) do if p.d <= 0 then n = n + 1 end end
    return n / #self.spots
end
function Prep:update(g, dt, mx, my)
    if self.phase == "clean" then
        if not g.held then return end
        local near = false
        local r2 = self.radius * self.radius
        for _, p in ipairs(self.spots) do
            local dx, dy = p.x - mx, p.y - my
            if dx * dx + dy * dy <= r2 then
                near = true
                if p.d > 0 then
                    p.d = p.d - dt * 1.5 * (1 + 0.5 * g.assist)
                else
                    p.d = 0
                    p.over = p.over + dt
                    if p.over > 0.9 and not p.gouged then p.gouged = true; g:minor("Gouge", 2) end
                end
            end
        end
        if near then
            g:loop("Grind")
            if M.rnd(0, 1) < dt * 20 then g:spark(mx, my, 2, M.C.heat, 70) end
        end
        if self:cleanFrac() >= 0.95 then
            self.phase = "gap"
            self.hint = "weld_prep_2"
            g:sound("Stage")
        end
    elseif self.phase == "gap" and self.drag then
        self.gap = clamp(self.drag.g0 + (my - self.drag.y0) / 18, -1, 8)
    end
end
function Prep:handle()
    local p = self.pts[#self.pts]
    return p[1] - 10, p[2] + 30
end
function Prep:down(g, mx, my, btn)
    if self.phase ~= "gap" or btn ~= 0 then return end
    local hx, hy = self:handle()
    if math.abs(mx - hx) <= 26 and math.abs(my - hy) <= 26 then self.drag = { y0 = my, g0 = self.gap } end
end
function Prep:up(g) self.drag = nil end
function Prep:button(g, id)
    if id ~= "tack" then return end
    if self.gap < 0.3 or self.gap > 4.5 then g:major(self.gap < 0.3 and "Overlap" or "GapWide"); return end
    if self.gap < self.gapLo or self.gap > self.gapHi then g:minor("GapOff", 3); return end
    g.jobData.gap = self.gap
    g:sound("Snap")
    g:stageDone()
end
function Prep:draw(g)
    local C = M.C
    local gapPx = self.phase == "gap" and clamp(2 + self.gap * 2.5, 1, 22) or 4
    drawPlates(self, g, gapPx)
    for _, p in ipairs(self.spots) do
        if p.d > 0 then
            local a = clamp(p.d / 2, 0.25, 1)
            g:Img("rust", p.x - 16, p.y - 16, 32, 32, p.d0 > 1 and p.d > 1 and C.primary or C.white, a)
        elseif p.gouged then
            g:Disc(p.x, p.y, 5, C.bg, 0.7)
        end
    end
    if self.phase == "clean" then
        local mx, my = g:wsMouse()
        g:Ring(mx, my, self.radius, g.held and C.heat or C.hi, 0.7)
    else
        local hx, hy = self:handle()
        g:R(hx - 14, hy - 22, 28, 44, C.steel, 1)
        g:Bd(hx - 14, hy - 22, 28, 44, self.drag and C.hi or C.text, 1)
        g:TxC("^v", hx, hy - 7, C.text)
        g:button("s:tack", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Tack"), true, "primary")
    end
end
function Prep:panel(g, x, y, w)
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_Clean"), math.floor(self:cleanFrac() * 100), 100, 95, 100, T("IGUI_HCFC_UI_Percent", tostring(math.floor(self:cleanFrac() * 100))))
    if self.phase == "gap" then
        h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Gap"), clamp(self.gap, 0, 6), 6, self.gapLo, self.gapHi, string.format("%.1f mm", self.gap))
    end
    return h
end

-- ============================================================ A2 torch
local Torch = {}
function Torch:enter(g)
    self.gas, self.oxy = 0, 0
    self.thick = 2 + math.floor(g.cx)
    self.target = 34 + 7 * g.cx
    self.tol = 8 + 6 * g.assist
    self.useTip = g.cx >= 2
    self.needTip = clamp(1 + math.floor(g.cx / 2), 1, 3)
    self.tip = 1
    self.lit = false
    self.hint = "weld_torch_1"
end
function Torch:ratio() return self.gas > 0 and self.oxy / self.gas or 0 end
function Torch:flame()
    if not self.lit then return "Off" end
    local r = self:ratio()
    if r < 0.95 then return "Carb" elseif r > 1.25 then return "Oxid" end
    return "Neutral"
end
function Torch:sliders()
    local W, Hh = self.W, self.H
    return 40, 70, 40, Hh - 150, 110 -- x of gas, top, width, height, spacing
end
function Torch:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local x0, top, sw, sh, sp = self:sliders()
    for i = 0, 1 do
        local x = x0 + i * sp
        if mx >= x - 6 and mx <= x + sw + 6 and my >= top - 10 and my <= top + sh + 10 then self.drag = i end
    end
end
function Torch:up(g) self.drag = nil end
function Torch:update(g, dt, mx, my)
    if self.drag ~= nil then
        local _, top, _, sh = self:sliders()
        local v = clamp((top + sh - my) / sh * 100, 0, 100)
        if self.drag == 0 then self.gas = v else self.oxy = v end
        if self.lit and self.gas < 3 then self.lit = false; self.hint = "weld_torch_1" end
    end
    if self.lit and M.rnd(0, 1) < dt * 6 then g:spark(self.W * 0.66, self.H * 0.5, 1, M.C.heat, 30) end
end
function Torch:button(g, id)
    if id == "ignite" then
        if self.lit then return end
        if self.gas < 5 then g:minor("NoGas", 1); return end
        if self.gas > self.target + 25 then g:major("Flare"); return end
        if self.oxy > self.gas * 1.6 then g:minor("Pop", 2); return end
        self.lit = true
        self.hint = "weld_torch_2"
        g:sound("TorchOn")
    elseif id == "lock" then
        if not self.lit then g:minor("NotLit", 1); return end
        if self:flame() ~= "Neutral" then g:minor("FlameOff", 3); return end
        if math.abs(self.gas - self.target) > self.tol then g:minor("GasOff", 3); return end
        if self.useTip and self.tip ~= self.needTip then g:minor("WrongTip", 3); return end
        g.jobData.heatShift = (self.gas - self.target) / 120
        g:stageDone()
    elseif id:sub(1, 3) == "tip" then
        self.tip = tonumber(id:sub(4)) or 1
        g:sound("Click")
    end
end
function Torch:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.6)
    local x0, top, sw, sh, sp = self:sliders()
    local labels = { T("IGUI_HCFC_I_Gas"), T("IGUI_HCFC_I_Oxygen") }
    local vals = { self.gas, self.oxy }
    local cols = { C.warn, C.primary }
    for i = 0, 1 do
        local x = x0 + i * sp
        g:R(x, top, sw, sh, C.bg, 1)
        g:Bd(x, top, sw, sh, C.steel, 1)
        local v = vals[i + 1]
        g:R(x + 4, top + sh * (1 - v / 100), sw - 8, sh * v / 100, cols[i + 1], 0.8)
        g:Disc(x + sw / 2, top + sh * (1 - v / 100), 14, self.drag == i and C.hi or C.text, 1)
        g:TxC(labels[i + 1], x + sw / 2, top - 22, C.text)
        g:TxC(tostring(math.floor(v)), x + sw / 2, top + sh + 6, C.dim)
    end
    -- flame preview
    local fx, fy = self.W * 0.66, self.H * 0.5
    g:R(fx - 90, fy - 8, 90, 16, C.steel, 1)
    g:TxC(T("IGUI_HCFC_I_Torch"), fx - 45, fy + 14, C.dim)
    local fl = self:flame()
    if fl ~= "Off" then
        local pw = clamp(self.gas / 100, 0.1, 1)
        if fl == "Carb" then
            g:Img("glow", fx - 10, fy - 30 * pw, 180 * pw, 60 * pw, C.warn, 0.9)
            g:Img("glow", fx, fy - 12, 70 * pw, 24, C.heat, 0.9)
        elseif fl == "Neutral" then
            g:Img("glow", fx - 6, fy - 24 * pw, 130 * pw, 48 * pw, C.primary, 0.8)
            g:Img("glow", fx - 4, fy - 8, 40, 16, C.white, 1)
        else
            g:Img("glow", fx - 6, fy - 16 * pw, 80 * pw, 32 * pw, C.hi, 0.9)
            g:Img("glow", fx - 4, fy - 6, 20, 12, C.white, 1)
        end
    end
    local by = self.H - 46
    g:button("s:ignite", self.W * 0.45, by, 130, 30, T("IGUI_HCFC_B_Ignite"), not self.lit, "primary")
    g:button("s:lock", self.W * 0.45 + 140, by, 130, 30, T("IGUI_HCFC_B_Lock"), self.lit, "primary")
    if self.useTip then
        g:Tx(T("IGUI_HCFC_I_Tip"), self.W * 0.45, 30, C.dim)
        for i = 1, 3 do
            g:button("s:tip" .. i, self.W * 0.45 + 60 + (i - 1) * 56, 24, 50, 26, tostring(i), true, self.tip == i and "primary" or nil)
        end
    end
end
function Torch:panel(g, x, y, w)
    local C = M.C
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Thick"), self.thick .. " mm")
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Chart"), tostring(math.floor(self.target)) .. " / " .. tostring(math.floor(self.target * 1.1)))
    h = h + 4 + g:gauge(x, y + h + 4, w, T("IGUI_HCFC_I_Gas"), self.gas, 100, self.target - self.tol, self.target + self.tol, tostring(math.floor(self.gas)))
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Oxygen"), self.oxy, 100, self.gas * 0.95, self.gas * 1.25, tostring(math.floor(self.oxy)))
    local fl = self:flame()
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Flame"), T("IGUI_HCFC_Flame_" .. fl), fl == "Neutral" and C.good or C.warn)
    if self.useTip then h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_TipNeed"), T("IGUI_HCFC_UI_TipFor", tostring(self.thick))) end
    return h
end

-- ============================================================ A3 seam
local Seam = {}
Seam.N = 60
function Seam:enter(g)
    local jd = g.jobData
    jd.seamNorm = jd.seamNorm or seamFor(g.cx)
    self.pts = M.pathScale(jd.seamNorm, self.W, self.H)
    self.L = M.pathLen(self.pts)
    self.samples = samplesAlong(self.pts, Seam.N)
    for _, p in ipairs(self.samples) do p.state = 0 end
    self.s, self.next, self.heat, self.speed = 0, 1, 0, 0
    self.on, self.stops, self.off = false, 0, 0
    self.R = 18 + 10 * g.assist
    self.lo, self.hi = 0.45 - 0.05 * g.assist, 0.78 + 0.05 * g.assist
    self.burn = 1.05 + 0.05 * g.assist
    self.shift = jd.heatShift or 0
    self.lastS = 0
    self.hint = "weld_seam_1"
end
function Seam:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local x, y = M.pathAt(self.pts, self.s)
    if M.dist(mx, my, x, y) > self.R * 1.6 then self.hint = "weld_seam_where"; return end
    self.on = true
    self.hint = "weld_seam_2"
end
function Seam:up(g)
    if self.on and self.s > 4 and self.s < self.L - 4 then
        self.stops = self.stops + 1
        local k = clamp(self.next - 1, 1, Seam.N)
        self.samples[k].stop = true
    end
    self.on = false
    if self.s < self.L - 4 then self.hint = "weld_seam_1" end
end
function Seam:update(g, dt, mx, my)
    if self.on then
        local d, sm = M.pathProject(self.pts, mx, my)
        local ds = 0
        if sm > self.s and sm - self.s < 40 then ds = sm - self.s; self.s = sm end
        self.speed = self.speed + (ds / math.max(dt, 0.001) - self.speed) * clamp(dt / 0.25, 0, 1)
        local eq = clamp(1.25 - self.speed / 150 + self.shift, 0, 1.6)
        self.heat = self.heat + (eq - self.heat) * clamp(dt / 0.45, 0, 1)
        local offPath = d > self.R
        if offPath then self.off = self.off + dt else self.off = 0 end
        g:loop("Weld")
        if M.rnd(0, 1) < dt * 30 then
            local x, y = M.pathAt(self.pts, self.s)
            g:spark(x, y, 2, M.C.heat, 110)
        end
        -- lay the bead on every sample passed
        while self.next <= Seam.N and self.samples[self.next].s <= self.s do
            local p = self.samples[self.next]
            if self.heat > self.burn then p.state = 4; g:major("BurnThrough")
            elseif self.off > 0.15 then p.state = 5
            elseif self.heat < self.lo then p.state = 2
            elseif self.heat > self.hi then p.state = 3
            else p.state = 1 end
            self.next = self.next + 1
        end
        if self.heat > self.burn and ds == 0 and M.rnd(0, 1) < dt * 2 then g:major("BurnThrough") end
        if self.s >= self.L - 3 then self:finish(g) end
    else
        self.heat = math.max(0, self.heat - dt * 0.8)
        self.speed = 0
    end
end
function Seam:counts()
    local c = { 0, 0, 0, 0, 0 }
    for _, p in ipairs(self.samples) do if p.state > 0 then c[p.state] = c[p.state] + 1 end end
    return c
end
function Seam:pending()
    local c = self:counts()
    return (c[2] + c[3] + c[4] + c[5]) / Seam.N * 35 + self.stops
end
function Seam:finish(g)
    self.on = false
    for k = self.next, Seam.N do self.samples[k].state = 2 end
    local c = self:counts()
    local bad = c[2] + c[3] + c[4] + c[5]
    g.jobData.samples = self.samples
    g.jobData.pts = self.pts
    if c[2] > 0 then g:note("Cold") end
    if c[3] > 0 then g:note("Hot") end
    if c[5] > 0 then g:note("OffSeam") end
    g:stageDone(bad / Seam.N * 35 + self.stops)
end
local STATE_COL = { "white", "dim", "primary", "black", "warn" }
function Seam:draw(g)
    local C = M.C
    drawPlates(self, g, 3)
    -- guide dots ahead
    for k = self.next, Seam.N, 2 do
        local p = self.samples[k]
        g:R(p.x - 1, p.y - 1, 3, 3, C.hi, 0.35)
    end
    for k = 1, self.next - 1 do
        local p = self.samples[k]
        local ox = p.state == 5 and 6 or 0
        if p.state == 4 then
            g:Disc(p.x, p.y, 6, C.black, 1)
        else
            local sz = p.state == 2 and 9 or 13
            g:Img("bead", p.x - sz / 2 + ox, p.y - sz / 2 + ox, sz, sz, C[STATE_COL[p.state]] or C.white, 1)
        end
    end
    local x, y = M.pathAt(self.pts, self.s)
    if self.heat > 0.05 then
        local r = 10 + 30 * clamp(self.heat, 0, 1.4)
        g:Img("glow", x - r, y - r, r * 2, r * 2, self.heat > self.hi and C.bad or C.heat, clamp(self.heat, 0.2, 1))
    end
    g:Ring(x, y, self.R, self.on and C.heat or C.hi, 0.8)
    -- assist: a marker travelling at a good speed ahead of the torch
    if g.assist > 0.25 and self.on then
        local t = (M.now() % 1000) / 1000
        local gx, gy = M.pathAt(self.pts, self.s + 20 + 25 * t)
        g:Disc(gx, gy, 4, C.good, 0.6)
    end
end
function Seam:panel(g, x, y, w)
    local C = M.C
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_Heat"), self.heat, 1.4, self.lo, self.hi, tostring(math.floor(self.heat * 100)), self.heat > self.burn and C.bad or nil)
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Speed"), self.speed, 200, 75, 120, string.format("%.1f mm/s", self.speed / 10))
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Progress"), self.s, self.L, nil, nil, T("IGUI_HCFC_UI_Percent", tostring(math.floor(self.s / self.L * 100))))
    local c = self:counts()
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Good"), tostring(c[1]), C.good)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_ColdHot"), c[2] .. " / " .. c[3], (c[2] + c[3]) > 0 and C.warn or C.text)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Holes"), tostring(c[4]), c[4] > 0 and C.bad or C.text)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Stops"), tostring(self.stops))
    return h
end

-- ============================================================ A4 inspect & repair
local Insp = {}
local REPAIR = { [2] = { "Porosity", 0.8 }, [3] = { "Undercut", 0.6 }, [4] = { "Hole", 1.4 }, [5] = { "Misaligned", 1.0 }, stop = { "Crater", 0.5 } }
function Insp:enter(g)
    local jd = g.jobData
    local samples = jd.samples
    if not samples then
        -- played on its own (tests): a seam with a few random defects
        jd.seamNorm = jd.seamNorm or seamFor(g.cx)
        local pts = M.pathScale(jd.seamNorm, self.W, self.H)
        samples = samplesAlong(pts, Seam.N)
        for i, p in ipairs(samples) do p.state = (i % 13 == 0) and (2 + i % 4) or 1 end
        jd.pts = pts
    end
    self.samples, self.pts = samples, jd.pts
    self.lens = 42 + 10 * g.assist
    self.defects = {}
    local i = 1
    while i <= #samples do
        local p = samples[i]
        local kind = p.state ~= 1 and p.state or (p.stop and "stop" or nil)
        if kind then
            local j = i
            while j + 1 <= #samples and samples[j + 1].state == p.state and p.state ~= 1 do j = j + 1 end
            local a, b = samples[i], samples[j]
            local r = REPAIR[kind]
            self.defects[#self.defects + 1] = { x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, i1 = i, i2 = j, kind = kind,
                name = r[1], need = r[2] * (1 - 0.3 * g.assist), prog = 0, found = false, fixed = false, held = 0 }
            i = j + 1
        else
            i = i + 1
        end
    end
    for _, p in ipairs(samples) do p.seen = false end
    self.hint = "weld_inspect_1"
end
function Insp:coverage()
    local n = 0
    for _, p in ipairs(self.samples) do if p.seen then n = n + 1 end end
    return n / #self.samples
end
function Insp:defectAt(mx, my)
    for _, d in ipairs(self.defects) do
        if d.found and not d.fixed and M.dist(mx, my, d.x, d.y) <= 18 then return d end
    end
    return nil
end
function Insp:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local d = self:defectAt(mx, my)
    if d then self.work = d; return end
    -- a weld where nothing was wrong
    local dist = M.pathProject(self.pts, mx, my)
    if dist < 14 then g:minor("NeedlessWeld", 2) end
end
function Insp:up(g) self.work = nil end
function Insp:update(g, dt, mx, my)
    local r2 = self.lens * self.lens
    for _, p in ipairs(self.samples) do
        if not p.seen then
            local dx, dy = p.x - mx, p.y - my
            if dx * dx + dy * dy <= r2 then p.seen = true end
        end
    end
    for _, d in ipairs(self.defects) do
        if not d.found then
            for k = d.i1, d.i2 do if self.samples[k].seen then d.found = true; g:sound("Beep"); break end end
        end
    end
    local d = self.work
    if d and g.held then
        if M.dist(mx, my, d.x, d.y) > 24 then self.work = nil; return end
        d.held = d.held + dt
        d.prog = d.prog + dt
        g:loop((d.kind == 5 or d.kind == "stop") and "Grind" or "Weld")
        if M.rnd(0, 1) < dt * 20 then g:spark(d.x, d.y, 1, M.C.heat, 80) end
        if d.prog >= d.need then
            d.fixed = true
            for k = d.i1, d.i2 do self.samples[k].state = 1; self.samples[k].stop = false end
            self.work = nil
            g:sound("Snap")
        elseif d.kind == 4 and d.held > d.need * 2.2 and not d.over then
            d.over = true
            g:minor("Overheat", 3)
        end
    end
    local all = true
    for _, x in ipairs(self.defects) do if x.found and not x.fixed then all = false end end
    self.hint = (self:coverage() < 0.9) and "weld_inspect_1" or (all and "weld_inspect_3" or "weld_inspect_2")
end
function Insp:button(g, id)
    if id ~= "done" then return end
    for _, d in ipairs(self.defects) do
        if d.found and not d.fixed then g:minor("LeftDefect", 3); return end
    end
    local hidden = 0
    for _, d in ipairs(self.defects) do if not d.found then hidden = hidden + 1 end end
    if hidden > 0 then g:note("HiddenDefect") end
    g:stageDone(hidden * 6)
end
function Insp:draw(g)
    local C = M.C
    drawPlates(self, g, 3)
    for _, p in ipairs(self.samples) do
        if p.state == 4 then g:Disc(p.x, p.y, 6, C.black, 1)
        else g:Img("bead", p.x - 6, p.y - 6, 13, 13, C.white, 0.95) end
    end
    local mx, my = g:wsMouse()
    g:R(0, 0, self.W, self.H, C.bg, 0.35)
    g:Img("glow", mx - self.lens * 1.4, my - self.lens * 1.4, self.lens * 2.8, self.lens * 2.8, C.white, 0.35)
    g:Ring(mx, my, self.lens, C.hi, 0.9)
    for _, d in ipairs(self.defects) do
        if d.found then
            local col = d.fixed and C.good or (d.kind == 4 and C.bad or C.warn)
            g:Ring(d.x, d.y, 16, col, 1)
            if not d.fixed then
                g:TxC(T("IGUI_HCFC_D_" .. d.name), d.x, d.y - 32, col)
                if d.prog > 0 then g:R(d.x - 16, d.y + 20, 32 * clamp(d.prog / d.need, 0, 1), 4, C.good, 1) end
            end
        end
    end
    g:button("s:done", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Done"), self:coverage() >= 0.9 - 0.05 * g.assist, "primary")
end
function Insp:panel(g, x, y, w)
    local C = M.C
    local cov = math.floor(self:coverage() * 100)
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_Coverage"), cov, 100, 90, 100, T("IGUI_HCFC_UI_Percent", tostring(cov)))
    local found, fixed = 0, 0
    for _, d in ipairs(self.defects) do
        if d.found then found = found + 1 end
        if d.fixed then fixed = fixed + 1 end
    end
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Found"), tostring(found), found > fixed and C.warn or C.text)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Fixed"), tostring(fixed), C.good)
    return h
end

-- ============================================================ job
M.JOBS.weld = function(g)
    return {
        M.new(Prep, { id = "weld_prep", tool = "Base.BlowTorch", toolKey = "WireWheel",
            demo = { { 0, 0.1, 0.5, false }, { 0.4, 0.1, 0.5, true }, { 2.2, 0.9, 0.5, true }, { 2.5, 0.9, 0.5, false } } }),
        M.new(Torch, { id = "weld_torch", tool = "Base.BlowTorch", toolKey = "Torch",
            demo = { { 0, 0.11, 0.8, false }, { 0.3, 0.11, 0.8, true }, { 1.2, 0.11, 0.45, true }, { 1.4, 0.29, 0.8, false }, { 1.7, 0.29, 0.8, true }, { 2.6, 0.29, 0.42, true }, { 3, 0.55, 0.9, false } } }),
        M.new(Seam, { id = "weld_seam", tool = "Base.BlowTorch", toolKey = "Torch",
            demo = { { 0, 0.07, 0.5, false }, { 0.3, 0.07, 0.5, true }, { 3.5, 0.93, 0.5, true }, { 3.8, 0.93, 0.5, false } } }),
        M.new(Insp, { id = "weld_inspect", tool = "Base.WeldingMask", toolKey = "Lens",
            demo = { { 0, 0.05, 0.5, false }, { 2.5, 0.95, 0.5, false }, { 3, 0.5, 0.5, true }, { 4, 0.5, 0.5, true } } }),
    }
end
