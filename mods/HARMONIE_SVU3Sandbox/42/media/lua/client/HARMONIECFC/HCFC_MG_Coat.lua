--[[
    HARMONIE - Car for Crash 2.1: coating (surface finish) workshop (client).

    The panel is a surface mask (24 x 12 cells) that all three stages share:
    E1 coat_rust     scrub the rust off with the wire brush (hold and rub);
                     rubbing bare metal too long scratches it
    E2 coat_paint    spray the coat: hold to build thickness, keep it inside
                     the band; too thick runs, too thin is not covered
    E3 coat_inspect  the inspection light shows the real defects of this
                     panel (thin spots, runs, rust painted over, dust): touch
                     them up, then compare before / after
    Flat difficulty (does not change with the tier unless the sandbox option
    "electrical and coating scale with tier" is on: more rust, a narrower band).

    Easier since 2.1.4 (owner 2026-12-11: "painting is too hard, I can't find
    the spots left, it is so slow I fall asleep"): bigger brush / spray /
    light and faster work; what is LEFT blinks (rust rings in E1, uncovered
    squares in E2 once half is done, faint glows of the faults in E3); done
    at 90 percent clean / 85 percent covered / 60 percent looked over.
]]--

require "HARMONIECFC/HCFC_MG_Core"

local M = HCFCMG
local T, clamp = M.T, M.clamp

local COLS, ROWS = 24, 12
local RUN = 1.7          -- paint thicker than this runs (was 1.3; the spray is faster now)
local PAINT = { 0.40, 0.53, 0.60 }
local SHADES = {}
for k = 1, 9 do
    local sh = 0.7 + (k - 1) * 0.05
    SHADES[k] = { PAINT[1] * sh, PAINT[2] * sh, PAINT[3] * sh }
end

local function grid(st)
    st.gx, st.gy = st.W * 0.05, st.H * 0.08
    st.gw, st.gh = st.W * 0.9, st.H * 0.78
    st.cw, st.ch = st.gw / COLS, st.gh / ROWS
end
local function cellCentre(st, i)
    local c = (i - 1) % COLS
    local r = math.floor((i - 1) / COLS)
    return st.gx + (c + 0.5) * st.cw, st.gy + (r + 0.5) * st.ch
end
-- calls fn(st, i, falloff 0..1, arg) for each cell within r of (x, y); -> how many
-- (fn is a file-level function, not a new closure each frame)
local function eachNear(st, x, y, r, fn, arg)
    local n = 0
    local c0 = clamp(math.floor((x - r - st.gx) / st.cw), 0, COLS - 1)
    local c1 = clamp(math.floor((x + r - st.gx) / st.cw), 0, COLS - 1)
    local r0 = clamp(math.floor((y - r - st.gy) / st.ch), 0, ROWS - 1)
    local r1 = clamp(math.floor((y + r - st.gy) / st.ch), 0, ROWS - 1)
    for row = r0, r1 do
        for col = c0, c1 do
            local i = row * COLS + col + 1
            local cx, cy = st.gx + (col + 0.5) * st.cw, st.gy + (row + 0.5) * st.ch
            local d = M.dist(x, y, cx, cy)
            if d <= r then n = n + 1; fn(st, i, 1 - d / r, arg) end
        end
    end
    return n
end
local function surface(g)
    local jd = g.jobData
    if not jd.rust then
        jd.rust, jd.rust0, jd.thick = {}, {}, {}
        local blobs = {}
        for b = 1, 4 + math.floor(g.cx) do blobs[b] = { M.rnd(0, COLS), M.rnd(0, ROWS), M.rnd(3, 6) } end
        for i = 1, COLS * ROWS do
            local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local v = 0
            for _, b in ipairs(blobs) do v = v + math.max(0, 1 - M.dist(c, r, b[1], b[2]) / b[3]) end
            v = clamp(v * 1.3 + M.rnd(-0.1, 0.1), 0, 1.2)
            if v < 0.12 then v = 0 end
            jd.rust[i], jd.rust0[i], jd.thick[i] = v, v, 0
        end
    end
    return jd
end
local function drawSurface(g, st, jd, mode, x0, x1)
    local C = M.C
    g:Img("plate", st.gx, st.gy, st.gw, st.gh)
    for i = 1, COLS * ROWS do
        local cx, cy = cellCentre(st, i)
        if not x0 or (cx >= x0 and cx < x1) then
            local x, y = cx - st.cw / 2, cy - st.ch / 2
            local rust = mode == "before" and jd.rust0[i] or jd.rust[i]
            local th = mode == "before" and 0 or jd.thick[i]
            if th > 0.05 then
                local shade = clamp(1.15 - th * 0.25, 0.7, 1.1)
                g:R(x, y, st.cw + 0.5, st.ch + 0.5, SHADES[clamp(math.floor((shade - 0.7) / 0.05) + 1, 1, 9)], clamp(th / 0.6, 0.2, 1))
                if th > RUN then g:R(x + st.cw * 0.3, y, st.cw * 0.4, st.ch, C.primary, 0.6) end
            end
            if rust > 0.02 and th < 0.6 then g:R(x, y, st.cw + 0.5, st.ch + 0.5, C.rust, clamp(rust, 0.15, 0.95) * (1 - th)) end
        end
    end
    g:Bd(st.gx, st.gy, st.gw, st.gh, C.steel, 1)
end

-- what is still left: a blinking ring on each cell for which want(i) is true
-- (time = the stage's own clock, so it blinks without any per-frame closure)
local function blinkLeft(g, st, want, col, minA)
    local a = (minA or 0.35) + 0.5 * (0.5 + 0.5 * math.sin((st.time or 0) * 6))
    local r = math.max(st.cw, st.ch) * 0.55
    local n = 0
    for i = 1, COLS * ROWS do
        if want(st, i) then
            local cx, cy = cellCentre(st, i)
            g:Ring(cx, cy, r, col, a)
            n = n + 1
        end
    end
    return n
end

-- ============================================================ E1 rust
local Rust = {}
function Rust:enter(g)
    grid(self)
    self.jd = surface(g)
    self.scratch = {}
    self.flagged = 0
    self.radius = 44 + 8 * g.assist
    self.goal = 0.10 + 0.03 * g.assist          -- 90 percent clean is enough
    self.lastScratch = -10
    self.rate = 2.6 * (1 + 0.4 * g.assist)
    self.hint = "coat_rust_1"
end
function Rust:rustyFrac()
    local n, base = 0, 0
    for i = 1, COLS * ROWS do
        if self.jd.rust0[i] > 0 then base = base + 1 end
        if self.jd.rust[i] > 0.05 then n = n + 1 end
    end
    return base > 0 and n / base or 0
end
function Rust.scrubCell(self, i, f)
    local jd = self.jd
    if jd.rust[i] > 0 then
        jd.rust[i] = math.max(0, jd.rust[i] - self.dt * self.rate * (0.5 + 0.5 * f))
    else
        self.scratch[i] = (self.scratch[i] or 0) + self.dt * f
        if self.scratch[i] > 1.6 and self.scratch[i] < 50 then
            self.scratch[i] = 99
            self.flagged = self.flagged + 1
            if self.flagged <= 4 and self.time - self.lastScratch > 1.5 then
                self.lastScratch = self.time
                self.g:minor("Scratched", 2)
            end
        end
    end
end
function Rust:update(g, dt, mx, my)
    if not g.held then return end
    self.dt, self.g = dt, g
    local any = eachNear(self, mx, my, self.radius, Rust.scrubCell) > 0
    self.g = nil
    if any then g:loop("Brush") end
    if self:rustyFrac() <= self.goal then
        g:stageDone(math.max(0, self.flagged - 4) * 0.5)
    end
end
function Rust.isLeft(self, i) return self.jd.rust[i] > 0.05 end
function Rust:draw(g)
    local C = M.C
    drawSurface(g, self, self.jd, "now")
    blinkLeft(g, self, Rust.isLeft, C.warn)
    for i, v in pairs(self.scratch) do
        if v >= 99 then
            local cx, cy = cellCentre(self, i)
            g:Line(cx - 5, cy - 2, cx + 5, cy + 2, 1, C.white, 0.8)
        end
    end
    local mx, my = g:wsMouse()
    g:Ring(mx, my, self.radius, g.held and C.heat or C.hi, 0.7)
end
function Rust:panel(g, x, y, w)
    local C = M.C
    local left = math.floor(self:rustyFrac() * 100 + 0.5)
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_RustLeft"), left, 100, 0, self.goal * 100, T("IGUI_HCFC_UI_Percent", tostring(left)), left <= self.goal * 100 and C.good or C.rust)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Scratches"), tostring(self.flagged), self.flagged > 0 and C.warn or C.text)
    return h
end

-- ============================================================ E2 paint
local Paint = {}
function Paint:enter(g)
    grid(self)
    self.jd = surface(g)
    self.radius = 48 + 6 * g.assist
    local narrow = g.cx * 0.02
    self.lo, self.hi = 0.6 - 0.05 * g.assist + narrow, 1.0 + 0.05 * g.assist - narrow
    self.runs, self.lastRun = 0, -10
    self.hint = "coat_paint_1"
end
function Paint:coverage()
    local n = 0
    local th = self.jd.thick
    for i = 1, COLS * ROWS do if th[i] >= self.lo and th[i] <= RUN then n = n + 1 end end
    return n / (COLS * ROWS)
end
function Paint:avg()
    local s = 0
    for i = 1, COLS * ROWS do s = s + self.jd.thick[i] end
    return s / (COLS * ROWS)
end
function Paint.sprayCell(self, i, f)
    local jd = self.jd
    local before = jd.thick[i]
    jd.thick[i] = before + self.dt * 2.4 * f
    if before <= RUN and jd.thick[i] > RUN then
        self.runs = self.runs + 1
        if self.time - self.lastRun > 1.2 then self.lastRun = self.time; self.g:minor("Run", 2) end
    end
    if jd.rust[i] > 0.05 then jd.overRust = true end
end
function Paint.peekCell(self, i)
    if self.jd.thick[i] > self.peek then self.peek = self.jd.thick[i] end
end
function Paint:update(g, dt, mx, my)
    if not g.held then return end
    self.dt, self.g = dt, g
    local any = eachNear(self, mx, my, self.radius, Paint.sprayCell) > 0
    self.g = nil
    if any then
        g:loop("Spray")
        if M.rnd(0, 1) < dt * 10 then g:spark(mx, my, 1, PAINT, 30) end
    end
end
function Paint:button(g, id)
    if id ~= "done" then return end
    local cov = self:coverage()
    if cov < 0.6 then g:major("Incomplete"); return end
    if cov < 0.85 then g:minor("Thin", 2); return end
    if self.jd.overRust then g:note("OverRust") end
    g:stageDone(math.min(10, self.runs * 0.3))
end
function Paint.isThin(self, i) return self.jd.thick[i] < self.lo end
function Paint:draw(g)
    local C = M.C
    drawSurface(g, self, self.jd, "now")
    -- once half is covered, the squares still thin blink (they are hard to see)
    if self:coverage() >= 0.5 then blinkLeft(g, self, Paint.isThin, C.hi) end
    local mx, my = g:wsMouse()
    g:Ring(mx, my, self.radius, g.held and C.hi or C.dim, 0.7)
    g:button("s:done", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Done"), true, "primary")
end
function Paint:panel(g, x, y, w)
    local C = M.C
    local cov = math.floor(self:coverage() * 100)
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_Coverage"), cov, 100, 85, 100, T("IGUI_HCFC_UI_Percent", tostring(cov)))
    local mx, my = g:wsMouse()
    self.peek = 0
    eachNear(self, mx, my, 1 + math.max(self.cw, self.ch), Paint.peekCell)
    local here = self.peek
    h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Thickness"), here, RUN + 0.3, self.lo, self.hi, string.format("%d um", math.floor(here * 100)))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Average"), string.format("%d um", math.floor(self:avg() * 100)))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Runs"), tostring(self.runs), self.runs > 0 and C.warn or C.text)
    return h
end

-- ============================================================ E3 inspect + before / after
local Insp = {}
Insp.LOOK = 0.60          -- the share of the panel to look over before Done (was 0.85)
function Insp:enter(g)
    grid(self)
    self.jd = surface(g)
    local jd = self.jd
    local lo = 0.6 - 0.05 * g.assist
    -- played on its own (tests): a painted panel with a few faults
    local painted = false
    for i = 1, COLS * ROWS do if jd.thick[i] > 0 then painted = true; break end end
    if not painted then
        for i = 1, COLS * ROWS do jd.rust[i] = 0; jd.thick[i] = (i % 37 == 0) and 0.3 or ((i % 53 == 0) and RUN + 0.2 or 0.8) end
    end
    local kind = {}
    for i = 1, COLS * ROWS do
        if jd.rust[i] > 0.05 then kind[i] = "Rust"
        elseif jd.thick[i] > RUN then kind[i] = "Run"
        elseif jd.thick[i] < lo then kind[i] = "ThinSpot" end
    end
    for _ = 1, 2 do
        local i = M.irnd(COLS * ROWS) + 1
        if not kind[i] then kind[i] = "Dust" end
    end
    self.groups = {}
    local taken = {}
    for i = 1, COLS * ROWS do
        if kind[i] and not taken[i] then
            local gr = { kind = kind[i], cells = {}, found = false, fixed = false, prog = 0 }
            local c0, r0 = (i - 1) % COLS, math.floor((i - 1) / COLS)
            for j = i, COLS * ROWS do
                local c, r = (j - 1) % COLS, math.floor((j - 1) / COLS)
                if kind[j] == kind[i] and not taken[j] and math.abs(c - c0) <= 2 and math.abs(r - r0) <= 2 then
                    taken[j] = true
                    gr.cells[#gr.cells + 1] = j
                end
            end
            local sx, sy = 0, 0
            for _, j in ipairs(gr.cells) do local x, y = cellCentre(self, j); sx, sy = sx + x, sy + y end
            gr.x, gr.y = sx / #gr.cells, sy / #gr.cells
            gr.need = 0.35 * (1 - 0.3 * g.assist)
            self.groups[#self.groups + 1] = gr
        end
    end
    self.seen = {}
    self.light = 110 + 15 * g.assist
    self.phase = "inspect"
    self.divider = self.W / 2
    self.hint = "coat_inspect_1"
end
function Insp:coverage()
    local n = 0
    for _ in pairs(self.seen) do n = n + 1 end
    return n / (COLS * ROWS)
end
function Insp:down(g, mx, my, btn)
    if btn ~= 0 then return end
    if self.phase == "compare" then
        if math.abs(mx - self.divider) <= 20 then self.dragDiv = true end
        return
    end
    for _, gr in ipairs(self.groups) do
        if gr.found and not gr.fixed and M.dist(mx, my, gr.x, gr.y) <= 30 then self.work = gr; return end
    end
end
function Insp:up(g) self.work, self.dragDiv = nil, nil end
function Insp.seeCell(self, i) self.seen[i] = true end
function Insp:update(g, dt, mx, my)
    if self.phase == "compare" then
        if self.dragDiv and g.held then self.divider = clamp(mx, self.gx, self.gx + self.gw) end
        return
    end
    eachNear(self, mx, my, self.light, Insp.seeCell)
    for _, gr in ipairs(self.groups) do
        if not gr.found then
            for _, j in ipairs(gr.cells) do
                if self.seen[j] then gr.found = true; g:sound("Beep"); break end
            end
        end
    end
    local gr = self.work
    if gr and g.held then
        if M.dist(mx, my, gr.x, gr.y) > 40 then self.work = nil; return end
        gr.prog = gr.prog + dt
        g:loop(gr.kind == "ThinSpot" and "Spray" or "Brush")
        if gr.prog >= gr.need then
            gr.fixed = true
            self.work = nil
            for _, j in ipairs(gr.cells) do self.jd.rust[j] = 0; self.jd.thick[j] = 0.8 end
            g:sound("Snap")
        end
    end
end
function Insp:button(g, id)
    if id == "done" and self.phase == "inspect" then
        for _, gr in ipairs(self.groups) do if gr.found and not gr.fixed then g:minor("LeftDefect", 3); return end end
        local hidden = 0
        for _, gr in ipairs(self.groups) do if not gr.found then hidden = hidden + 1 end end
        if hidden > 0 then g:note("HiddenDefect") end
        self.extra = hidden * 5
        self.phase = "compare"
        self.hint = "coat_inspect_2"
        g:sound("Stage")
    elseif id == "finish" and self.phase == "compare" then
        g:stageDone(self.extra or 0)
    end
end
function Insp:draw(g)
    local C = M.C
    if self.phase == "compare" then
        drawSurface(g, self, self.jd, "before", self.gx, self.divider)
        drawSurface(g, self, self.jd, "now", self.divider, self.gx + self.gw + 1)
        g:R(self.divider - 2, self.gy - 6, 4, self.gh + 12, C.hi, 1)
        g:Disc(self.divider, self.gy + self.gh / 2, 12, C.hi, 1)
        g:TxC(T("IGUI_HCFC_UI_Before"), self.gx + 60, self.gy - 20, C.dim)
        g:TxC(T("IGUI_HCFC_UI_After"), self.gx + self.gw - 60, self.gy - 20, C.dim)
        g:button("s:finish", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Finish"), true, "primary")
        return
    end
    drawSurface(g, self, self.jd, "now")
    local mx, my = g:wsMouse()
    g:R(0, 0, self.W, self.H, C.bg, 0.45)
    g:Img("glow", mx - self.light * 1.3, my - self.light * 1.3, self.light * 2.6, self.light * 2.6, C.white, 0.45)
    local pulse = 0.5 + 0.5 * math.sin((self.time or 0) * 4)
    for _, gr in ipairs(self.groups) do
        if not gr.found then
            -- not found yet: a faint glow through the dark, so you know where to shine
            g:Disc(gr.x, gr.y, 10, C.warn, 0.15 + 0.25 * pulse)
        elseif gr.found then
            local col = gr.fixed and C.good or C.warn
            g:Ring(gr.x, gr.y, 18, col, 1)
            if not gr.fixed then
                g:TxC(T("IGUI_HCFC_D_" .. gr.kind), gr.x, gr.y - 34, col)
                if gr.prog > 0 then g:R(gr.x - 16, gr.y + 22, 32 * clamp(gr.prog / gr.need, 0, 1), 4, C.good, 1) end
            end
        end
    end
    g:button("s:done", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Done"), self:coverage() >= Insp.LOOK - 0.05 * g.assist, "primary")
end
function Insp:panel(g, x, y, w)
    local C = M.C
    if self.phase == "compare" then return g:wrap(T("IGUI_HCFC_UI_CompareTip"), x, y, w, C.dim) end
    local cov = math.floor(self:coverage() * 100)
    local h = g:gauge(x, y, w, T("IGUI_HCFC_I_Coverage"), cov, 100, Insp.LOOK * 100, 100, T("IGUI_HCFC_UI_Percent", tostring(cov)))
    local found, fixed = 0, 0
    for _, gr in ipairs(self.groups) do
        if gr.found then found = found + 1 end
        if gr.fixed then fixed = fixed + 1 end
    end
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Found"), tostring(found), found > fixed and C.warn or C.text)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Fixed"), tostring(fixed), C.good)
    return h
end

-- ============================================================ job
M.JOBS.coat = function(g)
    return {
        M.new(Rust, { id = "coat_rust", tool = "Base.Paintbrush", toolKey = "WireBrush",
            demo = { { 0, 0.2, 0.3, false }, { 0.3, 0.2, 0.3, true }, { 0.8, 0.4, 0.35, true }, { 1.3, 0.2, 0.4, true }, { 1.8, 0.4, 0.45, true }, { 2, 0.4, 0.45, false } } }),
        M.new(Paint, { id = "coat_paint", tool = "Base.Paintbrush", toolKey = "Spray",
            demo = { { 0, 0.1, 0.2, false }, { 0.3, 0.1, 0.2, true }, { 1.5, 0.9, 0.2, true }, { 1.7, 0.9, 0.35, true }, { 2.9, 0.1, 0.35, true }, { 3.1, 0.1, 0.35, false } } }),
        M.new(Insp, { id = "coat_inspect", tool = "Base.Paintbrush", toolKey = "Light",
            demo = { { 0, 0.1, 0.3, false }, { 1.5, 0.9, 0.3, false }, { 3, 0.1, 0.7, false }, { 3.3, 0.5, 0.5, true }, { 4, 0.5, 0.5, true } } }),
    }
end
M.COAT = { COLS = COLS, ROWS = ROWS }
