--[[
    HARMONIE - Car for Crash 2.1: metal forming (bending) workshop (client).

    C1 form_clamp    slide the bar until its bend mark sits on the die line,
                     turn the vise screw (circular drag, clockwise) to the
                     right clamping pressure, lock (loose = the bar slips
                     later, too tight = jaw marks)
    C2 form_bend     pull the lever round to bend the bar; on letting go it
                     springs back a few degrees, so pull past the target;
                     pulling far past it cracks the bar
    C3 form_correct  read the angle, bend a little more (or push back) until
                     it is inside the tolerance, accept each bend
    C4 form_hammer   hammer the dents out: drag back from a dent to wind up,
                     let go to strike; each dent needs its own force (too soft
                     does nothing, too hard stretches or cracks the metal)
    Tier: more bends, sharper targets, more springback, tighter tolerance,
    more and deeper dents.
]]--

require "HARMONIECFC/HCFC_MG_Core"

local M = HCFCMG
local T, clamp = M.T, M.clamp

local TARGETS = { 45, 90, 30, 60, 75 }

-- the bar: anchor on the left, the die (pivot) at px, bent part going up-right
local function drawBar(g, st, px, py, angle, len1, len2, col)
    local C = M.C
    local a = math.rad(angle)
    g:Line(px - len1, py, px, py, 12, col or C.steel, 1)
    local ex, ey = px + math.cos(a) * len2, py - math.sin(a) * len2
    g:Line(px, py, ex, ey, 12, col or C.steel, 1)
    return ex, ey
end
local function drawDie(g, px, py)
    local C = M.C
    g:R(px - 40, py + 8, 40, 40, C.surface, 1)
    g:Bd(px - 40, py + 8, 40, 40, C.steel, 1)
    g:Disc(px, py, 10, C.dim, 1)
end
local function protractor(g, px, py, r, target, tol)
    local C = M.C
    for d = 0, 150, 10 do
        local a = math.rad(d)
        g:Disc(px + math.cos(a) * r, py - math.sin(a) * r, d % 30 == 0 and 2.5 or 1.5, C.dim, 0.8)
    end
    if target then
        for d = target - tol, target + tol, math.max(0.5, tol / 3) do
            local a = math.rad(d)
            g:Disc(px + math.cos(a) * (r + 8), py - math.sin(a) * (r + 8), 3, C.good, 1)
        end
    end
end

-- ============================================================ C1 clamp
local Clamp = {}
function Clamp:enter(g)
    self.dieX = self.W * 0.46
    self.barY = self.H * 0.55
    self.barLen = self.W * 0.62
    self.mark = self.barLen * M.rnd(0.45, 0.6)
    self.barX = 20 -- left end of the bar
    self.tol = 6 + 6 * g.assist
    self.p, self.ang = 0, 0
    self.lo, self.hi = 55 - 4 * g.assist, 75 + 4 * g.assist
    self.screw = { x = self.dieX + 70, y = self.barY + 70 }
    self.hint = "form_clamp_1"
end
function Clamp:aligned() return math.abs(self.barX + self.mark - self.dieX) <= self.tol end
function Clamp:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local s = self.screw
    if M.dist(mx, my, s.x, s.y) <= 46 then
        self.turn = M.atan2(my - s.y, mx - s.x)
        return
    end
    if self.p < 20 and my >= self.barY - 14 and my <= self.barY + 14 and mx >= self.barX and mx <= self.barX + self.barLen then
        self.slide = mx - self.barX
    elseif self.p >= 20 and my >= self.barY - 14 and my <= self.barY + 14 then
        g:minor("SlideClamped", 1)
    end
end
function Clamp:up(g) self.turn, self.slide = nil, nil end
function Clamp:update(g, dt, mx, my)
    if not g.held then return end
    if self.slide then
        self.barX = clamp(mx - self.slide, -self.barLen * 0.5, self.W - self.barLen * 0.5)
        if self:aligned() then self.hint = "form_clamp_2" end
    elseif self.turn then
        local s = self.screw
        if M.dist(mx, my, s.x, s.y) < 10 then return end
        local cur = M.atan2(my - s.y, mx - s.x)
        local d = M.angDiff(cur, self.turn)
        self.turn = cur
        self.ang = self.ang + d
        self.p = clamp(self.p + d * 9, 0, 130) -- clockwise tightens (screen y points down, so the angle grows clockwise)
        if math.abs(d) > 0.05 then g:loop("Screw") end
        if self.p > 105 and g:major("CrushedBar") then self.p = 80 end
        if self.p > 90 and not self.marred then self.marred = true; g:minor("Marred", 3) end
        if self.p < 85 then self.marred = false end
    end
end
function Clamp:button(g, id)
    if id ~= "lock" then return end
    if not self:aligned() then g:minor("MarkOff", 2); return end
    if self.p < 45 then g:minor("Loose", 2); return end
    if self.p > 90 then g:minor("TooTight", 2); return end
    g.jobData.slip = self.p < self.lo
    g.jobData.jawMarks = self.p > self.hi
    if g.jobData.slip then g:note("LooseClamp") end
    g:sound("Snap")
    g:stageDone(g.jobData.jawMarks and 4 or 0)
end
function Clamp:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    local jaw = clamp(30 - self.p * 0.22, 6, 30)
    g:R(self.dieX - 60, self.barY - 12 - jaw - 30, 120, 30, C.steel, 1)
    g:R(self.dieX - 60, self.barY + 12 + jaw, 120, 30, C.steel, 1)
    g:Line(self.dieX, self.barY - 70, self.dieX, self.barY + 70, 2, C.warn, 0.9)
    g:Line(self.barX, self.barY, self.barX + self.barLen, self.barY, 12, C.dim, 1)
    local mx = self.barX + self.mark
    g:R(mx - 1, self.barY - 10, 3, 20, self:aligned() and C.good or C.heat, 1)
    local s = self.screw
    g:Img(M.screwFrame(self.ang), s.x - 26, s.y - 26, 52, 52)
    g:Ring(s.x, s.y, 40, self.turn and C.hi or C.steel, 0.7)
    g:TxC(T("IGUI_HCFC_I_Screw"), s.x, s.y + 44, C.dim)
    g:button("s:lock", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Lock"), true, "primary")
end
function Clamp:panel(g, x, y, w)
    local C = M.C
    local off = math.floor(math.abs(self.barX + self.mark - self.dieX) / 4 * 10) / 10
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_MarkOff"), string.format("%.1f mm", off), self:aligned() and C.good or C.warn)
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Pressure"), self.p, 120, self.lo, self.hi, tostring(math.floor(self.p)))
    return h
end

-- ============================================================ shared: bends
local function bendsFor(g)
    local jd = g.jobData
    if not jd.bends then
        local n = g.cx >= 4 and 3 or (g.cx >= 2 and 2 or 1)
        jd.bends = {}
        for i = 1, n do
            jd.bends[i] = { target = TARGETS[((i - 1 + math.floor(g.cx)) % #TARGETS) + 1], angle = 0, done = false, works = 0 }
        end
        jd.springback = 4 + 1.6 * g.cx
        jd.tol = math.max(1.5, 3 - 0.3 * g.cx + 1.5 * g.assist)
    end
    return jd.bends
end

-- ============================================================ C2 bend
local Bend = {}
function Bend:enter(g)
    self.bends = bendsFor(g)
    self.jd = g.jobData
    self.i = 1
    self.px, self.py = self.W * 0.42, self.H * 0.68
    self.len1, self.len2 = self.W * 0.3, self.W * 0.34
    self.cur, self.max = 0, 0
    self.slipDone = false
    self.hint = "form_bend_1"
end
function Bend:bend() return self.bends[self.i] end
function Bend:handlePos()
    local a = math.rad(self.cur)
    return self.px + math.cos(a) * self.len2, self.py - math.sin(a) * self.len2
end
function Bend:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local hx, hy = self:handlePos()
    if M.dist(mx, my, hx, hy) <= 34 then self.pull = true; self.hint = "form_bend_2" end
end
function Bend:update(g, dt, mx, my)
    if not self.pull or not g.held then return end
    local a = math.deg(M.atan2(self.py - my, mx - self.px))
    if a < -20 then a = a + 360 end
    a = clamp(a, 0, 160)
    local before = self.max
    self.cur = math.max(self.cur, a)
    if self.cur > self.max then self.max = self.cur end
    if self.max > before + 0.3 then g:loop("Creak") end
    local b = self:bend()
    if self.jd.slip and not self.slipDone and self.max > 20 then
        self.slipDone = true
        self.max, self.cur = self.max - 10, self.cur - 10
        g:minor("Slip", 3)
    end
    if self.max > b.target + self.jd.springback + 25 then
        if g:major("Cracked") then self.max = b.target + self.jd.springback; self.cur = self.max end
    end
end
function Bend:up(g)
    if not self.pull then return end
    self.pull = false
    local b = self:bend()
    if self.max < 3 then return end
    b.angle = math.max(0, self.max - self.jd.springback)
    b.works = 1
    g:sound("Clank")
    self.i = self.i + 1
    self.cur, self.max = 0, 0
    self.slipDone = true
    if self.i > #self.bends then g:stageDone() else self.hint = "form_bend_1" end
end
function Bend:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    local b = self:bend()
    if not b then return end
    protractor(g, self.px, self.py, self.len2 * 0.45, b.target, self.jd.tol)
    drawDie(g, self.px, self.py)
    local hx, hy = drawBar(g, self, self.px, self.py, self.pull and self.cur or 0, self.len1, self.len2)
    g:Disc(hx, hy, 16, self.pull and C.hi or C.text, 1)
    -- finished bends shown small on the left
    for k = 1, self.i - 1 do
        local d = self.bends[k]
        g:Tx(T("IGUI_HCFC_UI_BendResult", tostring(k), string.format("%.1f", d.angle), tostring(d.target)), 16, 16 + (k - 1) * 18, C.dim)
    end
end
function Bend:panel(g, x, y, w)
    local C = M.C
    local b = self:bend()
    if not b then return 0 end
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Bend"), self.i .. " / " .. #self.bends)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Target"), b.target .. " deg", C.hi)
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Angle"), self.cur, 160, b.target - self.jd.tol, b.target + self.jd.tol, string.format("%.1f deg", self.cur))
    if g.assist > 0.2 then
        h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Springback"), string.format("~%.0f deg", self.jd.springback), C.warn)
    else
        h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Springback"), T("IGUI_HCFC_UI_Unknown"), C.dim)
    end
    return h
end

-- ============================================================ C3 correct
local Fix = {}
function Fix:enter(g)
    self.bends = bendsFor(g)
    self.jd = g.jobData
    self.i = 1
    for k, b in ipairs(self.bends) do if b.angle <= 0 then b.angle = math.max(0, b.target - 12 + k) end end
    self.px, self.py = self.W * 0.42, self.H * 0.68
    self.len1, self.len2 = self.W * 0.3, self.W * 0.34
    self.hint = "form_fix_1"
end
function Fix:bend() return self.bends[self.i] end
function Fix:handlePos()
    local a = math.rad(self:bend().angle)
    return self.px + math.cos(a) * self.len2, self.py - math.sin(a) * self.len2
end
function Fix:down(g, mx, my, btn)
    if btn ~= 0 or not self:bend() then return end
    local hx, hy = self:handlePos()
    if M.dist(mx, my, hx, hy) <= 34 then self.pull = { start = self:bend().angle, cur = self:bend().angle } end
end
function Fix:update(g, dt, mx, my)
    local p = self.pull
    if not p or not g.held then return end
    local a = math.deg(M.atan2(self.py - my, mx - self.px))
    if a < -20 then a = a + 360 end
    p.cur = clamp(a, 0, 160)
    if math.abs(p.cur - p.start) > 0.5 then g:loop("Creak") end
    local b = self:bend()
    if p.cur > b.target + self.jd.springback * 0.5 + 25 then
        if g:major("Cracked") then p.cur = b.target; p.start = b.target end
    end
end
function Fix:up(g)
    local p = self.pull
    self.pull = nil
    if not p then return end
    local b = self:bend()
    local sb = self.jd.springback * 0.5
    if p.cur > p.start + 1 then
        b.angle = math.max(b.angle, p.cur - sb)
    elseif p.cur < p.start - 1 then
        b.angle = math.min(b.angle, p.cur + sb)
    else
        return
    end
    b.works = b.works + 1
    if b.works == 4 then g:minor("Overworked", 3) end
    g:sound("Clank")
end
function Fix:button(g, id)
    if id ~= "accept" then return end
    local b = self:bend()
    local off = math.abs(b.angle - b.target)
    if off > self.jd.tol then g:minor("OutOfTol", 2); return end
    b.done = true
    b.quality = off / self.jd.tol * 6
    self.i = self.i + 1
    g:sound("Stage")
    if self.i > #self.bends then
        local extra = 0
        for _, x in ipairs(self.bends) do extra = extra + (x.quality or 0) end
        g:stageDone(extra)
    end
end
function Fix:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.5)
    local b = self:bend()
    if not b then return end
    protractor(g, self.px, self.py, self.len2 * 0.45, b.target, self.jd.tol)
    drawDie(g, self.px, self.py)
    local shown = self.pull and self.pull.cur or b.angle
    local hx, hy = drawBar(g, self, self.px, self.py, shown, self.len1, self.len2)
    g:Disc(hx, hy, 16, self.pull and C.hi or C.text, 1)
    local ok = math.abs(b.angle - b.target) <= self.jd.tol
    g:TxC(string.format("%.1f deg", b.angle), self.px + 70, self.py + 16, ok and C.good or C.warn, UIFont.Medium)
    g:button("s:accept", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Accept"), true, "primary")
end
function Fix:panel(g, x, y, w)
    local C = M.C
    local b = self:bend()
    if not b then return 0 end
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Bend"), self.i .. " / " .. #self.bends)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Target"), b.target .. " deg", C.hi)
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Angle"), b.angle, 160, b.target - self.jd.tol, b.target + self.jd.tol, string.format("%.1f deg", b.angle))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Tolerance"), string.format("+/- %.1f deg", self.jd.tol))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Works"), tostring(b.works), b.works >= 4 and C.warn or C.text)
    return h
end

-- ============================================================ C4 hammer
local Ham = {}
function Ham:enter(g)
    local n = clamp(3 + math.floor(g.cx), 3, 7)
    self.dents = {}
    self.extra = 0
    for i = 1, n do
        local deep = M.rnd(0, 1) < 0.3 + 0.1 * g.cx
        local r = deep and M.rnd(16, 22) or M.rnd(26, 36)
        local lo = deep and 55 or 22
        self.dents[i] = { x = M.rnd(60, self.W - 60), y = M.rnd(60, self.H - 70), r = r,
            depth = deep and clamp(1 + math.floor(g.cx / 2), 1, 3) or clamp(1 + math.floor(g.cx / 3), 1, 2),
            lo = lo - 4 * g.assist, hi = lo + 22 + 6 * g.assist }
    end
    self.hint = "form_ham_1"
end
function Ham:left()
    local n = 0
    for _, d in ipairs(self.dents) do if d.depth > 0 then n = n + 1 end end
    return n
end
function Ham:dentAt(x, y)
    local best, bd = nil, 1e9
    for _, d in ipairs(self.dents) do
        if d.depth > 0 then
            local dd = M.dist(x, y, d.x, d.y)
            if dd <= d.r + 6 and dd < bd then best, bd = d, dd end
        end
    end
    return best
end
function Ham:down(g, mx, my, btn)
    if btn ~= 0 then return end
    self.wind = { x = mx, y = my, f = 0 }
end
function Ham:update(g, dt, mx, my)
    local w = self.wind
    if w and g.held then w.f = clamp(M.dist(mx, my, w.x, w.y) * 0.6, 0, 130) end
end
function Ham:up(g)
    local w = self.wind
    self.wind = nil
    if not w or w.f < 5 then return end
    local d = self:dentAt(w.x, w.y)
    g:sound("Hammer")
    g:spark(w.x, w.y, 3, M.C.steel, 60)
    if not d then
        g:minor("Marring", 2)
        if self.extra < 3 then
            self.extra = self.extra + 1
            self.dents[#self.dents + 1] = { x = w.x, y = w.y, r = 14, depth = 1, lo = 10, hi = 30 }
        end
        return
    end
    if w.f < d.lo then self.hint = "form_ham_soft"; return end
    if w.f > d.hi + 35 then g:major("Cracked"); return end
    if w.f > d.hi then
        g:minor("Stretched", 3)
        if self.extra < 3 then
            self.extra = self.extra + 1
            self.dents[#self.dents + 1] = { x = d.x + d.r, y = d.y, r = 12, depth = 1, lo = 8, hi = 25, bump = true }
        end
        return
    end
    d.depth = d.depth - 1
    self.hint = "form_ham_1"
    if self:left() == 0 then g:stageDone() end
end
function Ham:draw(g)
    local C = M.C
    g:Img("plate", 0, 0, self.W, self.H)
    for _, d in ipairs(self.dents) do
        if d.depth > 0 then
            local s = d.r * 2 * (0.7 + 0.15 * d.depth)
            g:Img("dent", d.x - s / 2, d.y - s / 2, s, s, d.bump and C.warn or C.white, clamp(0.5 + 0.2 * d.depth, 0, 1))
            if g.assist > 0.2 then g:TxC(tostring(d.depth), d.x, d.y - 7, C.dim) end
        end
    end
    local w = self.wind
    if w then
        local d = self:dentAt(w.x, w.y)
        local col = C.hi
        if d then col = (w.f < d.lo) and C.primary or ((w.f > d.hi) and C.bad or C.good) end
        g:Ring(w.x, w.y, 10 + w.f * 0.4, col, 0.9)
        local mx, my = g:wsMouse()
        g:Line(w.x, w.y, mx, my, 3, col, 0.6)
    end
end
function Ham:panel(g, x, y, w)
    local C = M.C
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Dents"), tostring(self:left()))
    local wd = self.wind
    local d = wd and self:dentAt(wd.x, wd.y)
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Force"), wd and wd.f or 0, 130, d and d.lo or nil, d and d.hi or nil, tostring(math.floor(wd and wd.f or 0)))
    h = h + 6 + g:wrap(T("IGUI_HCFC_UI_ForceTip"), x, y + h + 6, w, C.dim)
    return h
end

-- ============================================================ job
M.JOBS.bend = function(g)
    return {
        M.new(Clamp, { id = "form_clamp", tool = "Base.PipeWrench", toolKey = "Vise",
            demo = { { 0, 0.3, 0.55, false }, { 0.3, 0.3, 0.55, true }, { 1.3, 0.38, 0.55, true }, { 1.5, 0.38, 0.55, false }, { 1.8, 0.66, 0.72, false }, { 2.0, 0.66, 0.72, true }, { 2.4, 0.6, 0.8, true }, { 2.8, 0.54, 0.72, true }, { 3, 0.54, 0.72, false } } }),
        M.new(Bend, { id = "form_bend", tool = "Base.PipeWrench", toolKey = "Lever",
            demo = { { 0, 0.76, 0.68, false }, { 0.3, 0.76, 0.68, true }, { 2, 0.55, 0.25, true }, { 2.3, 0.55, 0.25, false } } }),
        M.new(Fix, { id = "form_correct", tool = "Base.PipeWrench", toolKey = "Protractor",
            demo = { { 0, 0.6, 0.35, false }, { 0.3, 0.6, 0.35, true }, { 1.2, 0.56, 0.3, true }, { 1.4, 0.56, 0.3, false }, { 2, 0.9, 0.93, false } } }),
        M.new(Ham, { id = "form_hammer", tool = "Base.BallPeenHammer", toolKey = "Hammer",
            demo = { { 0, 0.5, 0.5, false }, { 0.3, 0.5, 0.5, true }, { 1.2, 0.62, 0.62, true }, { 1.4, 0.62, 0.62, false } } }),
    }
end
