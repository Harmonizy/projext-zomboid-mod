--[[
    HARMONIE - Car for Crash 2.1: electrical workshop (client).

    D1 elec_strip    pick the stripper notch for the wire's gauge, set the
                     jaws on the strip mark and pull to the end (wrong notch
                     cuts strands or does not bite; strip length 8-12 mm)
    D2 elec_circuit  wire the board: drag from terminal to terminal. Every
                     terminal has a colour, a symbol AND a letter. "Test"
                     checks the circuit as a graph: a short (battery + to -
                     without a load) blows the fuse (major); the lamp must
                     light only with the switch on; the fuse must come first
                     after battery +; battery - to the ground bus
    D3 elec_screw    tighten each used terminal screw (circular drag,
                     clockwise) into the green; too far crushes the strands
    D4 elec_meter    multimeter: measure the battery, then find the bad
                     connection (a terminal left loose in D3 or a corroded
                     one) by resistance across its wire, and mark it
    Flat difficulty: electrical does not get harder with the tier unless the
    sandbox option "electrical and coating scale with tier" is on (then more
    wires to strip and a second lamp).
]]--

require "HARMONIECFC/HCFC_MG_Core"

local M = HCFCMG
local T, clamp = M.T, M.clamp

-- ------------------------------------------------------------ the board
-- terminals: id, x, y (normalised), colour key, symbol, letter
local TERMS = {
    { id = "Bp", x = 0.20, y = 0.40, col = "bad", sym = "circle", letter = "A" },
    { id = "Bn", x = 0.20, y = 0.60, col = "primary", sym = "square", letter = "B" },
    { id = "F1", x = 0.31, y = 0.18, col = "warn", sym = "triangle", letter = "C" },
    { id = "F2", x = 0.45, y = 0.18, col = "warn", sym = "diamond", letter = "D" },
    { id = "S1", x = 0.56, y = 0.18, col = "good", sym = "star", letter = "E" },
    { id = "S2", x = 0.70, y = 0.18, col = "good", sym = "hex", letter = "F" },
    { id = "L1", x = 0.80, y = 0.40, col = "heat", sym = "circle", letter = "G" },
    { id = "L2", x = 0.80, y = 0.58, col = "heat", sym = "square", letter = "H" },
    { id = "G1", x = 0.44, y = 0.86, col = "dim", sym = "triangle", letter = "J" },
    { id = "G2", x = 0.58, y = 0.86, col = "dim", sym = "diamond", letter = "K" },
    { id = "L3", x = 0.80, y = 0.72, col = "hi", sym = "star", letter = "L" },
    { id = "L4", x = 0.80, y = 0.90, col = "hi", sym = "hex", letter = "M" },
}
local function board(st, lamps)
    local n = lamps >= 2 and 12 or 10
    st.terms, st.idx = {}, {}
    for i = 1, n do
        local t = TERMS[i]
        st.terms[i] = { id = t.id, x = t.x * st.W, y = t.y * st.H, col = t.col, sym = t.sym, letter = t.letter }
        st.idx[t.id] = i
    end
    st.lamps = lamps
end
local function termAt(st, mx, my)
    for i, t in ipairs(st.terms) do if M.dist(mx, my, t.x, t.y) <= 16 then return i end end
    return nil
end
-- the correct wiring (used when D2 was not played, e.g. tests)
local function defaultWires(st)
    local I = st.idx
    local w = { { I.Bp, I.F1 }, { I.F2, I.S1 }, { I.S2, I.L1 }, { I.L2, I.G1 }, { I.Bn, I.G2 } }
    if st.lamps >= 2 then w[#w + 1] = { I.L1, I.L3 }; w[#w + 1] = { I.L4, I.G2 } end
    return w
end

-- union-find over conductors -> find(i)
local function conductors(st, wires, fuseOn, switchOn)
    local parent = {}
    for i = 1, #st.terms do parent[i] = i end
    local function find(i)
        while parent[i] ~= i do parent[i] = parent[parent[i]]; i = parent[i] end
        return i
    end
    local function join(a, b) if a and b then parent[find(a)] = find(b) end end
    for _, w in ipairs(wires) do join(w[1], w[2]) end
    local I = st.idx
    join(I.G1, I.G2)
    if fuseOn then join(I.F1, I.F2) end
    if switchOn then join(I.S1, I.S2) end
    return find
end
local function lampsLit(st, find)
    local I = st.idx
    local p, n = find(I.Bp), find(I.Bn)
    local pairs_ = { { I.L1, I.L2 } }
    if st.lamps >= 2 then pairs_[2] = { I.L3, I.L4 } end
    local lit = 0
    for _, l in ipairs(pairs_) do
        local a, b = find(l[1]), find(l[2])
        if (a == p and b == n) or (a == n and b == p) then lit = lit + 1 end
    end
    return lit, #pairs_
end
-- -> nil (works) or the error key
local function evaluate(st, wires, fuseOn)
    local I = st.idx
    local on = conductors(st, wires, fuseOn, true)
    if on(I.Bp) == on(I.Bn) then return "Short" end
    local off = conductors(st, wires, fuseOn, false)
    if off(I.Bp) == off(I.Bn) then return "Short" end
    local nofuse = conductors(st, wires, false, true)
    for i = 1, #st.terms do
        if i ~= I.Bp and i ~= I.F1 and i ~= I.F2 and nofuse(i) == nofuse(I.Bp) then return "NoFuse" end
    end
    if on(I.Bn) ~= on(I.G1) then return "NoGround" end
    local lit, all = lampsLit(st, on)
    if lit < all then return "NoLight" end
    if lampsLit(st, off) > 0 then return "NotSwitched" end
    return nil
end

local function drawTerm(g, t, hot)
    local C = M.C
    g:Disc(t.x, t.y, 13, C.bg, 1)
    g:Img("sym_" .. t.sym, t.x - 9, t.y - 9, 18, 18, C[t.col], 1)
    g:Ring(t.x, t.y, 13, hot and C.hi or C.steel, 1)
    g:Tx(t.letter, t.x + 14, t.y - 20, C.text)
end
local function drawBoard(g, st, switchOn, fuseOk)
    local C = M.C
    local W, Hh = st.W, st.H
    g:Img("plate_dark", 0, 0, W, Hh, C.white, 0.6)
    local function box(x1, y1, x2, y2, label)
        g:R(x1 * W, y1 * Hh, (x2 - x1) * W, (y2 - y1) * Hh, C.surface, 1)
        g:Bd(x1 * W, y1 * Hh, (x2 - x1) * W, (y2 - y1) * Hh, C.steel, 1)
        g:TxC(label, (x1 + x2) / 2 * W, y2 * Hh + 4, C.dim)
    end
    box(0.05, 0.33, 0.2, 0.67, T("IGUI_HCFC_C_Battery"))
    g:TxC("+", 0.16 * W, 0.37 * Hh, C.bad, UIFont.Medium)
    g:TxC("-", 0.16 * W, 0.56 * Hh, C.primary, UIFont.Medium)
    box(0.31, 0.12, 0.45, 0.24, T("IGUI_HCFC_C_Fuse"))
    if fuseOk then g:Line(0.33 * W, 0.18 * Hh, 0.43 * W, 0.18 * Hh, 2, C.warn, 1)
    else g:TxC("X", 0.38 * W, 0.15 * Hh, C.bad, UIFont.Medium) end
    box(0.56, 0.12, 0.70, 0.24, T("IGUI_HCFC_C_Switch"))
    if switchOn then g:Line(0.58 * W, 0.18 * Hh, 0.68 * W, 0.18 * Hh, 3, C.good, 1)
    else g:Line(0.58 * W, 0.18 * Hh, 0.66 * W, 0.13 * Hh, 3, C.dim, 1) end
    box(0.80, 0.38, 0.93, 0.60, T("IGUI_HCFC_C_Lamp"))
    if st.lamps >= 2 then box(0.80, 0.70, 0.93, 0.92, T("IGUI_HCFC_C_Lamp")) end
    box(0.40, 0.82, 0.62, 0.90, T("IGUI_HCFC_C_Ground"))
end
local function drawWires(g, st, wires, bad)
    local C = M.C
    for _, w in ipairs(wires) do
        local a, b = st.terms[w[1]], st.terms[w[2]]
        if a and b then
            local mid = (a.y + b.y) / 2 - 20
            local col = (bad and (bad[w[1]] or bad[w[2]])) and C.warn or C.copper
            g:Line(a.x, a.y, (a.x + b.x) / 2, mid, 4, col, 1)
            g:Line((a.x + b.x) / 2, mid, b.x, b.y, 4, col, 1)
        end
    end
end

-- ============================================================ D1 strip
local Strip = {}
local GAUGES = { 10, 12, 14, 16, 18 }
local WIRE_COLS = { "bad", "primary", "warn", "good", "white" }
function Strip:enter(g)
    local n = clamp(3 + math.floor(g.cx / 2), 3, 5)
    self.wires = {}
    for i = 1, n do
        self.wires[i] = { gauge = GAUGES[(M.irnd(#GAUGES)) + 1], col = WIRE_COLS[i], y = 60 + (i - 1) * ((self.H - 150) / math.max(1, n - 1)), done = false, cut = 0 }
    end
    self.endX = self.W * 0.72
    self.markMM = 10
    self.ppm = 4 -- px per mm
    self.notch = nil
    self.lo, self.hi = 8 - g.assist, 12 + g.assist
    self.hint = "elec_strip_1"
end
function Strip:current()
    for i, w in ipairs(self.wires) do if not w.done then return i, w end end
    return nil
end
function Strip:button(g, id)
    if id:sub(1, 5) == "notch" then self.notch = tonumber(id:sub(6)); g:sound("Click"); self.hint = "elec_strip_2" end
end
function Strip:down(g, mx, my, btn)
    if btn ~= 0 then return end
    local _, w = self:current()
    if not w then return end
    if math.abs(my - w.y) > 12 or mx > self.endX - w.cut or mx < 40 then return end
    if not self.notch then self.hint = "elec_strip_1"; g:minor("NoNotch", 1); return end
    self.pull = { x0 = mx, w = w, x = mx }
end
function Strip:update(g, dt, mx, my)
    local p = self.pull
    if p and g.held then p.x = math.max(p.x, mx) end
end
function Strip:up(g, mx)
    local p = self.pull
    self.pull = nil
    if not p then return end
    local w = p.w
    local endX = self.endX - w.cut
    if p.x < endX then return end -- did not pull off the end
    g:sound("Strip")
    if self.notch > w.gauge then
        w.cut = w.cut + 24
        g:major("CutStrands")
        return
    elseif self.notch < w.gauge then
        g:minor("NoBite", 2)
        return
    end
    local mm = (endX - p.x0) / self.ppm
    if mm < self.lo or mm > self.hi then
        if mm > self.hi then w.cut = w.cut + (mm - self.markMM) * self.ppm end
        g:minor("StripLen", 2)
        return
    end
    w.done = true
    w.mm = mm
    self.notch = nil
    self.hint = "elec_strip_1"
    if not self:current() then
        g.jobData.stripped = #self.wires
        g:stageDone()
    end
end
function Strip:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.6)
    local cur = self:current()
    for i, w in ipairs(self.wires) do
        local endX = self.endX - w.cut
        local th = 14 - (w.gauge - 10) * 0.8
        if w.done then
            g:Line(40, w.y, endX - w.mm * self.ppm, w.y, th, C[w.col], 1)
            g:Line(endX - w.mm * self.ppm, w.y, endX, w.y, th * 0.45, C.copper, 1)
        else
            g:Line(40, w.y, endX, w.y, th, C[w.col], i == cur and 1 or 0.5)
            if i == cur then
                local mk = endX - self.markMM * self.ppm
                g:R(mk - 1, w.y - th, 2, th * 2, C.text, 1)
                local p = self.pull
                if p then
                    g:R(p.x0 - 3, w.y - th - 6, 6, th * 2 + 12, C.hi, 1)
                    g:R(p.x0, w.y - 2, math.max(0, math.min(p.x, endX) - p.x0), 4, C.hi, 0.5)
                end
            end
        end
        g:Tx(T("IGUI_HCFC_UI_Awg", tostring(w.gauge)), endX + 14, w.y - 7, i == cur and C.text or C.dim)
    end
    g:Tx(T("IGUI_HCFC_I_Notch"), 16, self.H - 64, C.dim)
    for k, n in ipairs(GAUGES) do
        g:button("s:notch" .. n, 16 + (k - 1) * 66, self.H - 44, 60, 30, tostring(n), true, self.notch == n and "primary" or nil)
    end
end
function Strip:panel(g, x, y, w)
    local C = M.C
    local _, cw = self:current()
    local done = 0
    for _, o in ipairs(self.wires) do if o.done then done = done + 1 end end
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Stripped"), done .. " / " .. #self.wires)
    if cw then
        h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Gauge"), T("IGUI_HCFC_UI_Awg", tostring(cw.gauge)), C.hi)
        h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Notch"), self.notch and T("IGUI_HCFC_UI_Awg", tostring(self.notch)) or "-", (self.notch == cw.gauge) and C.good or C.warn)
        local p = self.pull
        local mm = p and math.max(0, (self.endX - cw.cut - p.x0) / self.ppm) or 0
        h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_StripLen"), mm, 20, self.lo, self.hi, string.format("%.0f mm", mm))
    end
    return h
end

-- ============================================================ D2 circuit
local Circ = {}
function Circ:enter(g)
    board(self, g.cx >= 2 and 2 or 1)
    self.wires = {}
    self.switchOn = false
    self.fuseOk = true
    self.tests = 0
    self.hint = "elec_circuit_1"
end
function Circ:hasWire(a, b)
    for _, w in ipairs(self.wires) do
        if (w[1] == a and w[2] == b) or (w[1] == b and w[2] == a) then return true end
    end
    return false
end
function Circ:down(g, mx, my, btn)
    local i = termAt(self, mx, my)
    if btn == 1 then
        if i then
            for k = #self.wires, 1, -1 do
                local w = self.wires[k]
                if w[1] == i or w[2] == i then table.remove(self.wires, k) end
            end
            self.edits = (self.edits or 0) + 1
            g:sound("Click")
        end
        return
    end
    if i then self.from = i end
end
function Circ:up(g, mx, my)
    local a = self.from
    self.from = nil
    if not a then return end
    local b = termAt(self, mx, my)
    if b and b ~= a and not self:hasWire(a, b) then
        self.wires[#self.wires + 1] = { a, b }
        self.edits = (self.edits or 0) + 1
        g:sound("Screw")
    end
end
function Circ:button(g, id)
    if id == "switch" then self.switchOn = not self.switchOn; g:sound("Click")
    elseif id == "fuse" then self.fuseOk = true; g:sound("Snap")
    elseif id == "test" then
        if not self.fuseOk then g:minor("FuseBlown", 1); return end
        self.tests = self.tests + 1
        local err = evaluate(self, self.wires, true)
        if err == "Short" then
            self.fuseOk = false
            g:major("Short")
            g:spark(0.38 * self.W, 0.18 * self.H, 6, M.C.heat, 90)
            self.hint = "elec_circuit_short"
        elseif err then
            g:minor(err, 3)
            self.hint = "elec_circuit_" .. err
        else
            self.switchOn = true
            g:sound("Pass")
            local minimal = self.lamps >= 2 and 7 or 5
            g.jobData.wires = self.wires
            g.jobData.lamps = self.lamps
            g:stageDone(math.max(0, #self.wires - minimal))
        end
    end
end
-- the lamp glow, worked out only when the wiring / switch / fuse changed
function Circ:stateKey() return #self.wires * 4 + (self.switchOn and 2 or 0) + (self.fuseOk and 1 or 0) + (self.edits or 0) * 64 end
function Circ:recalc()
    self.glowKey = self:stateKey()
    self.glow = false
    if self.fuseOk and self.switchOn then
        local lit = lampsLit(self, conductors(self, self.wires, true, true))
        self.glow = lit > 0 and evaluate(self, self.wires, true) ~= "Short"
    end
end
function Circ:draw(g)
    local C = M.C
    drawBoard(g, self, self.switchOn, self.fuseOk)
    drawWires(g, self, self.wires)
    if self.from then
        local t = self.terms[self.from]
        local mx, my = g:wsMouse()
        g:Line(t.x, t.y, mx, my, 4, C.copper, 0.7)
    end
    local mx, my = g:wsMouse()
    local hot = termAt(self, mx, my)
    for i, t in ipairs(self.terms) do drawTerm(g, t, i == hot or i == self.from) end
    -- the lamp glows when the circuit as built would light it
    if self.glowKey ~= self:stateKey() then self:recalc() end
    if self.glow then g:Img("glow", 0.80 * self.W, 0.36 * self.H, 0.13 * self.W, 0.26 * self.H, C.warn, 0.8) end
    g:button("s:switch", 0.56 * self.W, 0.27 * self.H, 0.14 * self.W, 24, T(self.switchOn and "IGUI_HCFC_B_SwitchOff" or "IGUI_HCFC_B_SwitchOn"), true)
    if not self.fuseOk then g:button("s:fuse", 0.31 * self.W, 0.27 * self.H, 0.14 * self.W, 24, T("IGUI_HCFC_B_NewFuse"), true, "danger") end
    g:button("s:test", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Test"), self.fuseOk and #self.wires > 0, "primary")
end
function Circ:panel(g, x, y, w)
    local C = M.C
    local h = g:wrap(T("IGUI_HCFC_UI_CircuitGoal"), x, y, w, C.text)
    h = h + 6
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Wires"), tostring(#self.wires))
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Fuse"), T(self.fuseOk and "IGUI_HCFC_UI_FuseOk" or "IGUI_HCFC_UI_FuseBlown"), self.fuseOk and C.good or C.bad)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Tests"), tostring(self.tests))
    h = h + 4 + g:wrap(T("IGUI_HCFC_UI_RemoveTip"), x, y + h + 4, w, C.dim)
    return h
end

-- ============================================================ D3 screw terminals
local Screw = {}
function Screw:enter(g)
    local jd = g.jobData
    local lamps = jd.lamps or 1
    local tmp = { W = self.W, H = self.H }
    board(tmp, lamps)
    local wires = jd.wires or defaultWires(tmp)
    local used, seen = {}, {}
    for _, w in ipairs(wires) do
        for k = 1, 2 do
            local i = w[k]
            if not seen[i] and #used < 6 then seen[i] = true; used[#used + 1] = i end
        end
    end
    self.board = tmp
    self.items = {}
    local cols = 3
    for n, i in ipairs(used) do
        local c, r = (n - 1) % cols, math.floor((n - 1) / cols)
        self.items[n] = { term = i, x = self.W * (0.2 + 0.3 * c), y = self.H * (0.3 + 0.38 * r), t = 0, ang = M.rnd(0, 3), crushed = false }
    end
    self.lo, self.hi = 0.7 - 0.05 * g.assist, 0.95 + 0.05 * g.assist
    self.hint = "elec_screw_1"
end
function Screw:down(g, mx, my, btn)
    if btn ~= 0 then return end
    for _, it in ipairs(self.items) do
        if M.dist(mx, my, it.x, it.y) <= 50 then self.grab = it; self.prev = M.atan2(my - it.y, mx - it.x); return end
    end
end
function Screw:up(g) self.grab = nil end
function Screw:update(g, dt, mx, my)
    local it = self.grab
    if not it or not g.held or M.dist(mx, my, it.x, it.y) < 10 then return end
    local cur = M.atan2(my - it.y, mx - it.x)
    local d = M.angDiff(cur, self.prev)
    self.prev = cur
    it.ang = it.ang + d
    it.t = clamp(it.t + d * 0.12, 0, 1.3)
    if math.abs(d) > 0.03 then g:loop("Screw") end
    if it.t > 1.15 then it.t = 0.3; g:major("StrippedScrew")
    elseif it.t > 1.0 and not it.crushed then it.crushed = true; g:minor("Crushed", 3) end
end
function Screw:button(g, id)
    if id ~= "next" then return end
    local loose = {}
    local terms = {}
    for _, it in ipairs(self.items) do
        terms[#terms + 1] = it.term
        if it.t < self.lo then loose[#loose + 1] = it.term end
    end
    if #loose == 0 and #terms > 0 then
        g.jobData.corroded = terms[M.irnd(#terms) + 1]
    end
    g.jobData.loose = loose
    if #loose > 0 then g:note("LooseTerminal") end
    g:stageDone()
end
function Screw:allTouched()
    for _, it in ipairs(self.items) do if it.t < 0.3 then return false end end
    return true
end
function Screw:draw(g)
    local C = M.C
    g:Img("plate_dark", 0, 0, self.W, self.H, C.white, 0.6)
    for _, it in ipairs(self.items) do
        local t = self.board.terms[it.term]
        g:R(it.x - 60, it.y - 46, 120, 92, C.surface, 1)
        g:Bd(it.x - 60, it.y - 46, 120, 92, self.grab == it and C.hi or C.steel, 1)
        g:Line(it.x - 58, it.y, it.x - 20, it.y, 6, C.copper, 1)
        g:Img(M.screwFrame(it.ang), it.x - 24, it.y - 24, 48, 48)
        g:Img("sym_" .. t.sym, it.x + 30, it.y - 38, 16, 16, C[t.col], 1)
        g:Tx(t.letter, it.x + 48, it.y - 40, C.text)
        local col = (it.t >= self.lo and it.t <= self.hi) and C.good or (it.t > self.hi and C.bad or C.warn)
        g:R(it.x - 50, it.y + 32, 100, 6, C.bg, 1)
        g:R(it.x - 50 + 100 * self.lo / 1.3, it.y + 32, 100 * (self.hi - self.lo) / 1.3, 6, C.good, 0.35)
        g:R(it.x - 50, it.y + 33, 100 * clamp(it.t / 1.3, 0, 1), 4, col, 1)
    end
    g:button("s:next", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Next"), self:allTouched(), "primary")
end
function Screw:panel(g, x, y, w)
    local C = M.C
    local tight = 0
    for _, it in ipairs(self.items) do if it.t >= self.lo and it.t <= self.hi then tight = tight + 1 end end
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_Tight"), tight .. " / " .. #self.items)
    local it = self.grab
    if it then h = h + g:gauge(x, y + h, w, T("IGUI_HCFC_I_Tension"), it.t, 1.3, self.lo, self.hi, tostring(math.floor(it.t * 100))) end
    return h
end

-- ============================================================ D4 multimeter
local Meter = {}
function Meter:enter(g)
    local jd = g.jobData
    board(self, jd.lamps or 1)
    self.wires = jd.wires or defaultWires(self)
    self.bad = {}
    for _, i in ipairs(jd.loose or {}) do self.bad[i] = true end
    if jd.corroded then self.bad[jd.corroded] = true end
    local any = false
    for _ in pairs(self.bad) do any = true end
    if not any then
        local w = self.wires[M.irnd(#self.wires) + 1]
        if w then self.bad[w[2]] = true end
    end
    self.mode = "V"
    self.jack = { x = 70, y = self.H - 40 }
    self.probes = { { x = 60, y = self.H - 40, t = nil, col = "bad" }, { x = 84, y = self.H - 40, t = nil, col = "dim" } }
    self.batteryDone = false
    self.find = conductors(self, self.wires, true, true)
    self.hint = "elec_meter_1"
end
function Meter:openFaults()
    local n = 0
    for _ in pairs(self.bad) do n = n + 1 end
    return n
end
function Meter:wireBetween(a, b)
    for _, w in ipairs(self.wires) do
        if (w[1] == a and w[2] == b) or (w[1] == b and w[2] == a) then return w end
    end
    return nil
end
function Meter:potential(i)
    local I = self.idx
    local f = self.find
    if f(i) == f(I.Bp) then return 12.6 end
    return 0
end
-- -> number or nil (open line), the unit
function Meter:reading()
    local a, b = self.probes[1].t, self.probes[2].t
    if not a or not b then return nil end
    local w = self:wireBetween(a, b)
    local badWire = w and (self.bad[w[1]] or self.bad[w[2]])
    if self.mode == "V" then
        if badWire and (self:potential(a) > 0 or self:potential(b) > 0) then return 1.8 end
        return self:potential(a) - self:potential(b)
    end
    local I = self.idx
    local function pair(x, y) return (a == x and b == y) or (a == y and b == x) end
    if w then return badWire and 26.0 or 0.1 end
    if pair(I.F1, I.F2) or pair(I.S1, I.S2) or pair(I.G1, I.G2) then return 0.1 end
    if pair(I.L1, I.L2) or pair(I.L3, I.L4) then return 3.2 end
    if self.find(a) == self.find(b) then return 0.4 end
    return nil
end
function Meter:down(g, mx, my, btn)
    if btn ~= 0 then return end
    for k, p in ipairs(self.probes) do
        if M.dist(mx, my, p.x, p.y) <= 14 then self.drag = k; p.t = nil; return end
    end
end
function Meter:update(g, dt, mx, my)
    local p = self.drag and self.probes[self.drag]
    if p and g.held then p.x, p.y = mx, my end
end
function Meter:up(g, mx, my)
    local k = self.drag
    self.drag = nil
    if not k then return end
    local p = self.probes[k]
    local i = termAt(self, p.x, p.y)
    if i then
        p.t = i
        p.x, p.y = self.terms[i].x + (k == 1 and -6 or 6), self.terms[i].y + 8
        self:measured(g)
    else
        p.t = nil
        p.x, p.y = self.jack.x + (k == 1 and -10 or 14), self.jack.y
    end
end
function Meter:measured(g)
    local a, b = self.probes[1].t, self.probes[2].t
    if not a or not b then return end
    local I = self.idx
    if self.mode ~= "V" and math.abs(self:potential(a) - self:potential(b)) > 1 then
        g:major("MeterFuse")
        return
    end
    local r = self:reading()
    if self.mode == "V" and ((a == I.Bp and b == I.Bn) or (a == I.Bn and b == I.Bp)) then
        if not self.batteryDone then self.batteryDone = true; g:sound("Beep"); self.hint = "elec_meter_2" end
    end
    if self.mode == "Beep" and r and r < 1 then g:sound("Beep") end
end
function Meter:button(g, id)
    if id == "V" or id == "Ohm" or id == "Beep" then self.mode = id; g:sound("Click"); self:measured(g); return end
    if id == "mark" then
        local a, b = self.probes[1].t, self.probes[2].t
        local w = a and b and self:wireBetween(a, b)
        if w and (self.bad[w[1]] or self.bad[w[2]]) then
            self.bad[w[1]], self.bad[w[2]] = nil, nil
            g:sound("Snap")
            g:flash(T("IGUI_HCFC_UI_FaultFixed"), M.C.good)
        else
            g:minor("WrongFault", 3)
        end
        return
    end
    if id == "done" then
        if not self.batteryDone then g:minor("NoBattery", 1); self.hint = "elec_meter_1"; return end
        if self:openFaults() > 0 then g:minor("FaultLeft", 2); return end
        g:stageDone()
    end
end
function Meter:draw(g)
    local C = M.C
    drawBoard(g, self, true, true)
    drawWires(g, self, self.wires)
    for _, t in ipairs(self.terms) do drawTerm(g, t, false) end
    -- meter
    local mx0, my0 = 16, self.H - 120
    g:R(mx0, my0, 150, 104, C.warn, 0.9)
    g:R(mx0 + 10, my0 + 8, 130, 34, C.bg, 1)
    local r = self:reading()
    local unit = self.mode == "V" and "V" or (self.mode == "Ohm" and "Ohm" or "")
    local txt = r and string.format("%.1f %s", r, unit) or "OL"
    if self.mode == "Beep" then txt = (r and r < 1) and T("IGUI_HCFC_UI_Continuity") or "OL" end
    g:TxR(txt, mx0 + 134, my0 + 14, C.good, UIFont.Medium)
    g:button("s:V", mx0 + 10, my0 + 50, 40, 22, "V", true, self.mode == "V" and "primary" or nil)
    g:button("s:Ohm", mx0 + 55, my0 + 50, 40, 22, "Ohm", true, self.mode == "Ohm" and "primary" or nil)
    g:button("s:Beep", mx0 + 100, my0 + 50, 40, 22, ")))", true, self.mode == "Beep" and "primary" or nil)
    for k, p in ipairs(self.probes) do
        g:Line(self.jack.x, self.jack.y - 10, p.x, p.y, 2, C[p.col], 0.8)
        g:Disc(p.x, p.y, 7, C[p.col], 1)
        g:Ring(p.x, p.y, 9, C.text, 1)
    end
    g:button("s:mark", self.W - 300, self.H - 44, 140, 30, T("IGUI_HCFC_B_Mark"), self.probes[1].t ~= nil and self.probes[2].t ~= nil)
    g:button("s:done", self.W - 150, self.H - 44, 136, 30, T("IGUI_HCFC_B_Done"), true, "primary")
end
function Meter:panel(g, x, y, w)
    local C = M.C
    local h = g:readout(x, y, w, T("IGUI_HCFC_I_TaskBattery"), self.batteryDone and "OK" or "-", self.batteryDone and C.good or C.warn)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_TaskFault"), self:openFaults() == 0 and "OK" or tostring(self:openFaults()), self:openFaults() == 0 and C.good or C.warn)
    h = h + g:readout(x, y + h, w, T("IGUI_HCFC_I_Mode"), self.mode)
    h = h + 6 + g:wrap(T("IGUI_HCFC_UI_MeterTip"), x, y + h + 6, w, C.dim)
    return h
end

-- ============================================================ job
M.JOBS.circuit = function(g)
    return {
        M.new(Strip, { id = "elec_strip", tool = "Base.Screwdriver", toolKey = "Stripper",
            demo = { { 0, 0.06, 0.93, false }, { 0.3, 0.06, 0.93, true }, { 0.5, 0.06, 0.93, false }, { 1, 0.6, 0.11, false }, { 1.3, 0.6, 0.11, true }, { 2.2, 0.8, 0.11, true }, { 2.4, 0.8, 0.11, false } } }),
        M.new(Circ, { id = "elec_circuit", tool = "Base.Screwdriver", toolKey = "Wire",
            demo = { { 0, 0.2, 0.4, false }, { 0.3, 0.2, 0.4, true }, { 1.4, 0.31, 0.18, true }, { 1.6, 0.31, 0.18, false } } }),
        M.new(Screw, { id = "elec_screw", tool = "Base.Screwdriver", toolKey = "Screwdriver",
            demo = { { 0, 0.26, 0.3, false }, { 0.3, 0.26, 0.3, true }, { 0.8, 0.2, 0.38, true }, { 1.3, 0.14, 0.3, true }, { 1.8, 0.2, 0.22, true }, { 2.3, 0.26, 0.3, true }, { 2.5, 0.26, 0.3, false } } }),
        M.new(Meter, { id = "elec_meter", tool = "Base.Screwdriver", toolKey = "Multimeter",
            demo = { { 0, 0.1, 0.92, false }, { 0.3, 0.1, 0.92, true }, { 1.3, 0.2, 0.4, true }, { 1.5, 0.2, 0.4, false } } }),
    }
end
M.ELEC = { evaluate = evaluate, board = board, defaultWires = defaultWires, conductors = conductors }
