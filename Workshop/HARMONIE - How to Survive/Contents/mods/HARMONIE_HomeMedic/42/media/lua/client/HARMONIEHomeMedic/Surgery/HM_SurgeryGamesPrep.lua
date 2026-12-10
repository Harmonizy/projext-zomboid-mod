--[[
    HARMONIE - How to Survive : Surgery 2.0 phase 6 games (client)

    Owner's "Surgery Overhaul 2.0" (2026-12-09): preparation, checks and
    after-care steps around the operation, each a small 2D game on the same
    board as P01-P15 (same interface: G.new(kind, p), :update(ms),
    :render(ui, x, y, w, h), input, .done, :score(), :effects()).

      assess     P16 Patient assessment : open every file card, acknowledge
                                          each warning (red) before going on
      sterile    P17 Sterile field      : put each instrument card on the
                                          tray or in the re-clean bin by its
                                          state (contaminated -> bin)
      anesthesia P18 Anaesthesia        : keep relief / awareness / stability
                                          in their bands with three controls
      exposure   P19 Exposure           : retract the flaps, suction pools,
                                          until the target is in view
      inspect    P20 Inspection         : sweep the light over the field and
                                          flag what was left behind
      dressing   P21 Dressing           : pick the dressing that fits the
                                          wound, then cover every corner
      recovery   P22 Recovery           : answer each post-op alarm with the
                                          right action
      stabilize  P23 Stabilisation      : the alarm sequence (switched to when
                                          the patient turns unstable)
      count      P24 Instrument count   : check every row; a missing gauze
                                          has to be found on the field

    p.scene is the operating window's live scene copy (HM_Surgery.Live),
    p.facts the server's assessment facts, p.prev the worst effects so far.
    Simulated controls only -- no real drug names, doses or settings.
]]--

require "HARMONIEHomeMedic/Surgery/HM_SurgeryGames"

local G = HM_SurgeryGames
local Base, kind, clamp, rnd, rndf = G.Base, G.kind, G.clamp, G.rnd, G.rndf
local T = G.T
-- a text WITH arguments: always given to getText (a "%1" text asked for
-- without them logs "Missing arguments" -- Known traps)
local function TA(key, fallback, ...)
    if HM_Surgery and HM_Surgery.T then return HM_Surgery.T(key, fallback, ...) end
    return fallback
end
local FONT = UIFont and UIFont.Small or 1

local function inside(mx, my, r) return r and mx >= r[1] and my >= r[2] and mx <= r[1] + r[3] and my <= r[2] + r[4] end
local function box(ui, r, a, c, border)
    ui:drawRect(r[1], r[2], r[3], r[4], a, c[1], c[2], c[3])
    if border then ui:drawRectBorder(r[1], r[2], r[3], r[4], 1, border[1], border[2], border[3]) end
end
local OK, WARN, BAD, DIM, CARD = { 0.35, 0.85, 0.45 }, { 0.95, 0.75, 0.25 }, { 0.95, 0.30, 0.28 }, { 0.6, 0.67, 0.74 }, { 0.10, 0.16, 0.20 }

-- ============================================================= assess (P16)
local Assess = kind("assess")
Assess.CATS = { "blood", "skill", "know", "asepsis", "anesthesia", "stomach", "tools", "drunk" }
function Assess:init()
    self.limit = 40000 * self:timeK()
    self.cards = {}
    local byKey = {}
    for _, f in ipairs(self.p.facts or {}) do byKey[f.k] = f end
    for _, k in ipairs(Assess.CATS) do
        local f = byKey[k]
        if f then self.cards[#self.cards + 1] = { k = k, v = f.v, bad = f.bad == true, open = false, ack = false } end
    end
    if #self.cards == 0 then self.cards[1] = { k = "blood", v = 100, bad = false, open = false, ack = false } end
end
function Assess:pending()
    local n = 0
    for _, c in ipairs(self.cards) do if not c.open or (c.bad and not c.ack) then n = n + 1 end end
    return n
end
function Assess:update(ms) self:tick(ms) end
function Assess:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.05, 0.08, 0.10)
    local cols = 4
    local cw, ch = (w - 50) / cols, 74
    self.rects = {}
    for i, c in ipairs(self.cards) do
        local cx = x + 10 + ((i - 1) % cols) * (cw + 10)
        local cy = y + 40 + math.floor((i - 1) / cols) * (ch + 12)
        local r = { cx, cy, cw, ch }
        self.rects[i] = r
        local col = not c.open and DIM or (c.bad and (c.ack and WARN or BAD) or OK)
        box(ui, r, 0.9, CARD, col)
        ui:drawText(T("G2_Fact_" .. c.k, c.k), cx + 8, cy + 6, 0.9, 0.93, 0.97, 1, FONT)
        if c.open then
            ui:drawText(TA("G2_FactV_" .. c.k, "%1", c.v), cx + 8, cy + 26, col[1], col[2], col[3], 1, FONT)
            if c.bad then
                ui:drawText(c.ack and T("G2_Acked", "noted") or T("G2_ClickAck", "click again: noted"), cx + 8, cy + 48, col[1], col[2], col[3], 1, FONT)
            end
        else
            ui:drawText(T("G2_ClickOpen", "click to check"), cx + 8, cy + 30, DIM[1], DIM[2], DIM[3], 1, FONT)
        end
    end
    local left = self:pending()
    ui:drawText(T("G2_AssessLeft", "Still to check:") .. " " .. left, x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    if left == 0 then self:button(ui, "go", x + w - 150, y + h - 44, 130, 32, T("G2_Ready", "Ready"), true, OK) end
end
function Assess:mouseDown(mx, my)
    if self.done then return end
    if self:hitButton(mx, my) == "go" and self:pending() == 0 then self.done = true; return end
    for i, r in ipairs(self.rects or {}) do
        if inside(mx, my, r) then
            local c = self.cards[i]
            if not c.open then c.open = true elseif c.bad then c.ack = true end
            return
        end
    end
end
function Assess:score()
    local total = #self.cards
    local done = total - self:pending()
    local slow = math.max(0, (self.t or 0) - 20000) / 40000
    return clamp(done / total - slow * 0.3, 0, 1)
end

-- ============================================================= sterile (P17)
local Sterile = kind("sterile")
Sterile.STATES = { "sterile", "clean", "contaminated", "damaged" }
function Sterile:init()
    self.limit = 35000 * self:timeK()
    local asep = clamp(self.p.scene and self.p.scene.asepsis or 0.6, 0, 1)
    self.cards = {}
    local n = 6 + rnd(2)
    for i = 1, n do
        local r = rndf()
        local st = "sterile"
        if r < (1 - asep) * 0.45 then st = "contaminated"
        elseif r < (1 - asep) * 0.45 + 0.12 then st = "clean"
        elseif r < (1 - asep) * 0.45 + 0.20 then st = "damaged" end
        self.cards[i] = { id = i, state = st, placed = nil }
    end
    self.breach, self.right = 0, 0
end
function Sterile:update(ms) self:tick(ms) end
function Sterile:left()
    local n = 0
    for _, c in ipairs(self.cards) do if not c.placed then n = n + 1 end end
    return n
end
function Sterile:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.06, 0.09, 0.10)
    self.tray = { x + w * 0.55, y + 40, w * 0.42, h * 0.55 }
    self.bin = { x + w * 0.55, y + 50 + h * 0.55, w * 0.42, h * 0.30 }
    box(ui, self.tray, 0.8, { 0.08, 0.25, 0.30 }, OK)
    box(ui, self.bin, 0.8, { 0.25, 0.10, 0.08 }, WARN)
    ui:drawText(T("G2_Tray", "Sterile tray"), self.tray[1] + 6, self.tray[2] + 4, OK[1], OK[2], OK[3], 1, FONT)
    ui:drawText(T("G2_Bin", "Re-clean / set aside"), self.bin[1] + 6, self.bin[2] + 4, WARN[1], WARN[2], WARN[3], 1, FONT)
    ui:drawText(T("G2_SterileHelp", "Pick a card, then click the tray or the bin."), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    self.rects = {}
    local cw, ch = w * 0.24, 34
    local row = 0
    for i, c in ipairs(self.cards) do
        if not c.placed then
            local r = { x + 10 + (row % 2) * (cw + 8), y + 40 + math.floor(row / 2) * (ch + 8), cw, ch }
            row = row + 1
            self.rects[i] = r
            local col = c.state == "sterile" and OK or (c.state == "clean" and DIM or (c.state == "damaged" and WARN or BAD))
            box(ui, r, self.pick == i and 1 or 0.85, self.pick == i and { 0.2, 0.3, 0.4 } or CARD, col)
            ui:drawText(T("G2_Inst", "Instrument") .. " " .. i .. ": " .. T("G2_St_" .. c.state, c.state), r[1] + 6, r[2] + 9, col[1], col[2], col[3], 1, FONT)
        end
    end
    if self:left() == 0 then self.done = true end
end
function Sterile:mouseDown(mx, my)
    if self.done then return end
    for i, r in pairs(self.rects or {}) do
        if inside(mx, my, r) then self.pick = i; return end
    end
    local c = self.pick and self.cards[self.pick]
    if not c then return end
    if inside(mx, my, self.tray) then
        c.placed = "tray"
        if c.state == "contaminated" then self.breach = self.breach + 1; self:say(T("G2_Breach", "Field contaminated!"), mx, my, BAD)
        elseif c.state == "damaged" then self:say(T("G2_Damaged", "Damaged instrument"), mx, my, WARN)
        else self.right = self.right + 1 end
        self.pick = nil
    elseif inside(mx, my, self.bin) then
        c.placed = "bin"
        if c.state ~= "sterile" then self.right = self.right + 1 end
        self.pick = nil
    end
end
function Sterile:score() return clamp(self.right / math.max(1, #self.cards) - 0.15 * self.breach, 0, 1) end
function Sterile:effects() return { dirt = clamp(self.breach / math.max(1, #self.cards) * 2, 0, 1) } end

-- ============================================================= anesthesia (P18)
local Anes = kind("anesthesia")
function Anes:init()
    self.limit = 30000 * self:timeK()
    local sc = self.p.scene or {}
    self.v = { relief = clamp(sc.analgesia or 0.3, 0, 1), aware = clamp(sc.consciousness or 1, 0, 1), stable = 0.75 }
    local K = self:K()
    self.band = { relief = { 0.65 - 0.05 * K, 1 }, aware = { 0, 0.45 + 0.1 * K }, stable = { 0.55 - 0.05 * K, 1 } }
    self.good, self.need = 0, 12000
end
function Anes:inBand(k) local b = self.band[k]; return self.v[k] >= b[1] and self.v[k] <= b[2] end
function Anes:update(ms)
    self:tick(ms)
    if self.done then return end
    local dt = ms / 1000
    -- the patient drifts: relief wears off, awareness creeps back, stability wanders
    self.v.relief = clamp(self.v.relief - 0.025 * dt * (1 + (self.p.shake or 0)), 0, 1)
    self.v.aware = clamp(self.v.aware + 0.03 * dt, 0, 1)
    self.v.stable = clamp(self.v.stable + (math.sin((self.t or 0) / 1700) * 0.04 - 0.012) * dt, 0, 1)
    if self:inBand("relief") and self:inBand("aware") and self:inBand("stable") then self.good = self.good + ms end
    if self.good >= self.need then self.done = true end
end
function Anes:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.04, 0.07, 0.09)
    local keys = { "relief", "aware", "stable" }
    for i, k in ipairs(keys) do
        local mx = x + 40 + (i - 1) * 110
        self:meter(ui, mx, y + 40, 26, h - 140, self.v[k], self.band[k][1], self.band[k][2], T("G2_Anes_" .. k, k))
    end
    local bx = x + w - 220
    self:button(ui, "relief", bx, y + 50, 200, 32, T("G2_AnesBtn_relief", "Deepen pain relief"), true)
    self:button(ui, "aware", bx, y + 92, 200, 32, T("G2_AnesBtn_aware", "Settle the patient"), true)
    self:button(ui, "stable", bx, y + 134, 200, 32, T("G2_AnesBtn_stable", "Support circulation"), true)
    ui:drawText(T("G2_AnesHelp", "Keep all three bars in the green."), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    local f = self.good / self.need
    ui:drawRect(x + 10, y + h - 30, (w - 20) * f, 10, 1, OK[1], OK[2], OK[3])
    ui:drawRectBorder(x + 10, y + h - 30, w - 20, 10, 1, 0.6, 0.6, 0.6)
end
function Anes:mouseDown(mx, my)
    local id = self:hitButton(mx, my)
    if id == "relief" then self.v.relief = clamp(self.v.relief + 0.12, 0, 1); self.v.stable = clamp(self.v.stable - 0.05, 0, 1)
    elseif id == "aware" then self.v.aware = clamp(self.v.aware - 0.15, 0, 1); self.v.stable = clamp(self.v.stable - 0.03, 0, 1)
    elseif id == "stable" then self.v.stable = clamp(self.v.stable + 0.10, 0, 1) end
end
function Anes:score() return clamp(self.good / self.need, 0, 1) end
function Anes:effects() return { } end

-- ============================================================= exposure (P19)
local Expo = kind("exposure")
function Expo:init()
    self.limit = 30000 * self:timeK()
    local vis = clamp(self.p.scene and self.p.scene.visibility or 1, 0, 1)
    self.flaps = {}
    for i = 1, 3 do self.flaps[i] = { u = 0.2 + 0.3 * (i - 1), open = false, pin = false } end
    self.pools = {}
    for i = 1, 2 + math.floor((1 - vis) * 4) do self.pools[i] = { u = 0.15 + rndf() * 0.7, v = 0.3 + rndf() * 0.5, hp = 1 } end
    self.pins, self.slips = 3, 0
end
function Expo:view()
    local open = 0
    for _, f in ipairs(self.flaps) do if f.open then open = open + 1 end end
    local wet = 0
    for _, p in ipairs(self.pools) do wet = wet + p.hp end
    return clamp(open / #self.flaps * 0.7 + 0.3 * (1 - wet / math.max(1, #self.pools)), 0, 1)
end
function Expo:update(ms)
    self:tick(ms)
    if not self.done and self:view() >= 0.85 then self.done = true end
end
function Expo:render(ui, x, y, w, h)
    self.box = { x, y, w, h }
    local fx, fy, fw, fh = self:field(ui, x, y, w, h)
    self:bed(ui, fx + fw * 0.1, fy + fh * 0.15, fw * 0.8, fh * 0.7)
    self.rects = {}
    for i, f in ipairs(self.flaps) do
        local r = { fx + fw * (f.u - 0.08), fy + fh * 0.15, fw * 0.16, fh * (f.open and 0.12 or 0.7) }
        self.rects[i] = r
        box(ui, r, f.open and 0.5 or 0.9, { 0.55, 0.30, 0.28 }, f.open and OK or nil)
    end
    self.poolRects = {}
    for i, p in ipairs(self.pools) do
        if p.hp > 0 then
            local s = 34 * p.hp + 10
            self.poolRects[i] = { fx + fw * p.u - s / 2, fy + fh * p.v - s / 2, s, s }
            G.img(ui, "drop", fx + fw * p.u - s / 2, fy + fh * p.v - s / 2, s, s, 0.85, 0.5, 0.02, 0.02)
        end
    end
    ui:drawText(TA("G2_ExpoHelp", "Click a flap to retract it (pins left: %1), click blood pools to suction.", self.pins), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    local v = self:view()
    ui:drawRect(x + 10, y + h - 24, (w - 20) * v, 8, 1, OK[1], OK[2], OK[3])
    self:drawSays(ui)
end
function Expo:mouseMove(mx, my) self:track(mx, my) end
function Expo:mouseDown(mx, my)
    self:track(mx, my)
    if self.done then return end
    for i, p in pairs(self.poolRects or {}) do
        if inside(mx, my, p) then self.pools[i].hp = math.max(0, self.pools[i].hp - 0.5); return end
    end
    for i, r in ipairs(self.rects or {}) do
        local f = self.flaps[i]
        if inside(mx, my, r) and not f.open then
            if self.pins > 0 then f.open = true; self.pins = self.pins - 1
            else self.slips = self.slips + 1; self:hurtAt(mx, my, 0.3); self:say(T("G2_NoPins", "No retractor left!"), mx, my, BAD) end
            return
        end
    end
end
function Expo:score() return clamp(self:view() - 0.1 * self.slips, 0, 1) end
function Expo:effects() return { tissue = clamp(0.15 * self.slips, 0, 1) } end

-- ============================================================= inspect (P20)
local Inspect = kind("inspect")
function Inspect:init()
    self.limit = 28000 * self:timeK()
    local res = math.max(self:prev("residual"), self:prev("dirt") * 0.6)
    local n = math.floor(res * 6 + 0.5)
    self.finds = {}
    for i = 1, n do self.finds[i] = { u = 0.12 + rndf() * 0.76, v = 0.15 + rndf() * 0.7, seen = false, flag = false } end
    self.cells, self.swept = {}, 0
    self.radius = 60 * self:K()
end
function Inspect:found()
    local n = 0
    for _, f in ipairs(self.finds) do if f.flag then n = n + 1 end end
    return n
end
function Inspect:update(ms)
    self:tick(ms)
    if not (self.box and self.cx) or self.done then return end
    local x, y, w, h = unpack(self.box)
    local cu, cv = math.floor((self.cx - x) / w * 6), math.floor((self.cy - y) / h * 4)
    if cu >= 0 and cu < 6 and cv >= 0 and cv < 4 then
        local key = cu .. ":" .. cv
        if not self.cells[key] then self.cells[key] = true; self.swept = self.swept + 1 end
    end
    for _, f in ipairs(self.finds) do
        local dx, dy = x + f.u * w - self.cx, y + f.v * h - self.cy
        if dx * dx + dy * dy <= self.radius * self.radius then f.seen = true end
    end
end
function Inspect:render(ui, x, y, w, h)
    self.box = { x, y, w, h }
    local fx, fy, fw, fh = self:field(ui, x, y, w, h)
    self:bed(ui, fx + fw * 0.08, fy + fh * 0.1, fw * 0.84, fh * 0.8)
    ui:drawRect(x, y, w, h, 0.6, 0, 0, 0)
    if self.cx then G.disc(ui, self.cx, self.cy, self.radius, 0.25, 1, 1, 0.85) end
    for _, f in ipairs(self.finds) do
        if f.seen or f.flag then
            local sx, sy = x + f.u * w, y + f.v * h
            G.ring(ui, sx, sy, 10, 2, 1, f.flag and OK[1] or BAD[1], f.flag and OK[2] or BAD[2], f.flag and OK[3] or BAD[3])
        end
    end
    ui:drawText(T("G2_InspectHelp", "Sweep the light over the field; click what was left behind. Done when you have looked everywhere."), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    local cover = self.swept / 24
    ui:drawRect(x + 10, y + h - 24, (w - 20) * cover, 8, 1, 0.45, 0.70, 1.0)
    if cover >= 0.7 then self:button(ui, "go", x + w - 150, y + h - 60, 130, 30, T("G2_Done", "Done"), true, OK) end
    self:drawSays(ui)
end
function Inspect:mouseMove(mx, my) self:track(mx, my) end
function Inspect:mouseDown(mx, my)
    self:track(mx, my)
    if self.done then return end
    if self:hitButton(mx, my) == "go" and self.swept / 24 >= 0.7 then self.done = true; return end
    local x, y, w, h = unpack(self.box or { 0, 0, 1, 1 })
    for _, f in ipairs(self.finds) do
        local dx, dy = x + f.u * w - mx, y + f.v * h - my
        if f.seen and not f.flag and dx * dx + dy * dy <= 18 * 18 then f.flag = true; self:say(T("G2_Found", "Found"), mx, my, OK); return end
    end
end
function Inspect:timeout() self.done = true end
function Inspect:score()
    local n = #self.finds
    local cover = clamp(self.swept / 24, 0, 1)
    if n == 0 then return clamp(cover / 0.7, 0, 1) end
    return clamp(0.8 * self:found() / n + 0.2 * cover, 0, 1)
end
function Inspect:effects()
    local n = #self.finds
    return { residual = n > 0 and clamp((n - self:found()) / n * self:prev("residual"), 0, 1) or 0 }
end

-- ============================================================= dressing (P21)
local Dress = kind("dressing")
Dress.KINDS = { "sterile", "gauze", "absorbent", "rag" }
function Dress:init()
    self.limit = 30000 * self:timeK()
    local sc = self.p.scene or {}
    local dirty = (sc.contamination or 0) >= 0.35 or self:prev("dirt") >= 0.4
    local drain = self:prev("residual") >= 0.4
    self.want = drain and "absorbent" or (dirty and "gauze" or "sterile")
    self.state = drain and "draining" or (dirty and "dirty" or "clean")
    self.choice, self.corners, self.wrong = nil, { false, false, false, false }, 0
end
function Dress:update(ms) self:tick(ms) end
function Dress:covered()
    local n = 0
    for _, c in ipairs(self.corners) do if c then n = n + 1 end end
    return n
end
function Dress:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.06, 0.08, 0.10)
    ui:drawText(T("G2_DressState_" .. self.state, self.state), x + 10, y + 10, WARN[1], WARN[2], WARN[3], 1, FONT)
    self.cards = {}
    for i, k in ipairs(Dress.KINDS) do
        local r = { x + 10, y + 40 + (i - 1) * 40, w * 0.3, 32 }
        self.cards[i] = r
        box(ui, r, 0.9, self.choice == k and { 0.2, 0.35, 0.45 } or CARD, self.choice == k and OK or DIM)
        ui:drawText(T("G2_Dress_" .. k, k), r[1] + 8, r[2] + 8, 0.9, 0.93, 0.97, 1, FONT)
    end
    local wx, wy, ww, wh = x + w * 0.45, y + 50, w * 0.48, h * 0.6
    self:bed(ui, wx + ww * 0.2, wy + wh * 0.2, ww * 0.6, wh * 0.6)
    self.cornerRects = {
        { wx, wy, ww / 2, wh / 2 }, { wx + ww / 2, wy, ww / 2, wh / 2 },
        { wx, wy + wh / 2, ww / 2, wh / 2 }, { wx + ww / 2, wy + wh / 2, ww / 2, wh / 2 },
    }
    for i, r in ipairs(self.cornerRects) do
        if self.corners[i] then box(ui, r, 0.55, { 0.92, 0.92, 0.88 }) end
        ui:drawRectBorder(r[1], r[2], r[3], r[4], 1, 0.5, 0.5, 0.5)
    end
    ui:drawText(T("G2_DressHelp", "Pick a dressing, then click each quarter of the wound to cover it."), x + 10, y + h - 30, 0.9, 0.9, 0.9, 1, FONT)
    if self:covered() == 4 then self.done = true end
end
function Dress:mouseDown(mx, my)
    if self.done then return end
    for i, r in ipairs(self.cards or {}) do
        if inside(mx, my, r) then
            if self.choice and self.choice ~= Dress.KINDS[i] and self:covered() > 0 then self.wrong = self.wrong + 1 end
            self.choice = Dress.KINDS[i]
            return
        end
    end
    if not self.choice then return end
    for i, r in ipairs(self.cornerRects or {}) do
        if inside(mx, my, r) then self.corners[i] = true; return end
    end
end
function Dress:score()
    local right = self.choice == self.want and 1 or (self.choice == "rag" and 0.2 or 0.55)
    return clamp(right * self:covered() / 4 - 0.1 * self.wrong, 0, 1)
end
function Dress:effects() return { dirt = (self.choice == "rag" and 0.4) or (self.choice ~= self.want and 0.2) or 0 } end

-- ============================================================= recovery (P22) / stabilize (P23)
local Alarm = kind("recovery")
Alarm.ACTIONS = { "pain", "dressing", "position", "fluids" }
function Alarm:init()
    self.limit = 32000 * self:timeK()
    self.total = 5 + math.floor((1 - self:K()) * 3)
    self.left, self.ok, self.miss = self.total, 0, 0
    self.cur, self.next = nil, 1500
end
function Alarm:newAlarm()
    self.cur = { act = Alarm.ACTIONS[1 + rnd(#Alarm.ACTIONS)], until_ = (self.t or 0) + 5000 * self:timeK() }
    G.sfx("Alarm", 800)
end
function Alarm:update(ms)
    self:tick(ms)
    if self.done then return end
    if self.cur and (self.t or 0) > self.cur.until_ then self.miss = self.miss + 1; self.cur = nil; self.left = self.left - 1 end
    if not self.cur then
        if self.left <= 0 then self.done = true; return end
        self.next = self.next - ms
        if self.next <= 0 then self.next = 1200 + rnd(1500); self:newAlarm() end
    end
end
function Alarm:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.03, 0.06, 0.08)
    ui:drawText(T("G2_" .. self.kind .. "Help", "Answer each alarm with the right action before it runs out."), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    if self.cur then
        local f = clamp((self.cur.until_ - (self.t or 0)) / (5000 * self:timeK()), 0, 1)
        box(ui, { x + 20, y + 50, w - 40, 50 }, 0.9, { 0.30, 0.05, 0.05 }, BAD)
        ui:drawText(T("G2_Alarm_" .. self.cur.act, self.cur.act), x + 32, y + 60, 1, 0.85, 0.85, 1, FONT)
        ui:drawRect(x + 20, y + 104, (w - 40) * f, 6, 1, BAD[1], BAD[2], BAD[3])
    else
        ui:drawText(T("G2_AlarmQuiet", "Monitoring..."), x + 32, y + 60, DIM[1], DIM[2], DIM[3], 1, FONT)
    end
    for i, a in ipairs(Alarm.ACTIONS) do
        self:button(ui, a, x + 20 + (i - 1) * ((w - 40) / 4), y + h - 60, (w - 40) / 4 - 8, 34, T("G2_Act_" .. a, a), true)
    end
    ui:drawText(T("G2_AlarmLeft", "Alarms left:") .. " " .. self.left, x + 10, y + h - 90, DIM[1], DIM[2], DIM[3], 1, FONT)
end
function Alarm:mouseDown(mx, my)
    local id = self:hitButton(mx, my)
    if not id or not self.cur or self.done then return end
    if id == self.cur.act then self.ok = self.ok + 1; G.sfx("Good", 200) else self.miss = self.miss + 1; G.sfx("Bad", 200) end
    self.cur = nil
    self.left = self.left - 1
end
function Alarm:score() return clamp(self.ok / math.max(1, self.total) - 0.05 * math.max(0, self.miss - 1), 0, 1) end
function Alarm:timeout() self.done = true end

local Stab = kind("stabilize")
setmetatable(Stab, { __index = Alarm })
Stab.__index = Stab
function Stab:init()
    Alarm.init(self)
    self.total = 3
    self.left = 3
    self.limit = 20000 * self:timeK()
end

-- ============================================================= count (P24)
local Count = kind("count")
function Count:init()
    self.limit = 40000 * self:timeK()
    local sc = self.p.scene or {}
    local vis = clamp(sc.visibility or 1, 0, 1)
    self.rows = {
        { k = "blade", before = 1 }, { k = "forceps", before = 2 }, { k = "gauze", before = 5 + rnd(3) },
        { k = "needle", before = 2 }, { k = "retractor", before = 1 },
    }
    for _, r in ipairs(self.rows) do r.found = r.before; r.checked = false end
    -- a gauze lost in the field: likelier when the field was bloody or dirty
    self.missing = rndf() < (0.25 + 0.4 * (1 - vis) + 0.3 * (sc.contamination or 0)) * (1.2 - 0.4 * self:K())
    if self.missing then self.rows[3].found = self.rows[3].before - 1 end
    self.hidden = self.missing and { u = 0.2 + rndf() * 0.6, v = 0.25 + rndf() * 0.5 } or nil
    self.searching, self.closedAnyway = false, false
end
function Count:allChecked()
    for _, r in ipairs(self.rows) do if not r.checked then return false end end
    return true
end
function Count:update(ms) self:tick(ms) end
function Count:render(ui, x, y, w, h)
    ui:drawRect(x, y, w, h, 1, 0.05, 0.07, 0.09)
    if self.searching then
        local fx, fy, fw, fh = self:field(ui, x, y, w, h)
        self:bed(ui, fx + fw * 0.08, fy + fh * 0.1, fw * 0.84, fh * 0.8)
        self.fieldBox2 = { fx, fy, fw, fh }
        if self.hidden then
            G.img(ui, "drop", fx + fw * self.hidden.u - 8, fy + fh * self.hidden.v - 8, 16, 16, 0.6, 0.85, 0.85, 0.8)
        end
        ui:drawText(T("G2_CountSearch", "Find the missing gauze on the field."), x + 10, y + 10, WARN[1], WARN[2], WARN[3], 1, FONT)
        return
    end
    ui:drawText(T("G2_CountHelp", "Click each row to check it. Before / now must match."), x + 10, y + 10, 0.9, 0.9, 0.9, 1, FONT)
    self.rects = {}
    for i, r in ipairs(self.rows) do
        local rr = { x + 20, y + 40 + (i - 1) * 36, w - 40, 30 }
        self.rects[i] = rr
        local bad = r.found ~= r.before
        box(ui, rr, 0.85, CARD, r.checked and (bad and BAD or OK) or DIM)
        ui:drawText(T("G2_Item_" .. r.k, r.k), rr[1] + 8, rr[2] + 7, 0.9, 0.93, 0.97, 1, FONT)
        ui:drawText(r.before .. " / " .. r.found .. (r.checked and (bad and "  !" or "  ok") or ""), rr[1] + rr[3] - 110, rr[2] + 7, 0.9, 0.9, 0.9, 1, FONT)
    end
    local by = y + 40 + #self.rows * 36 + 10
    if self:allChecked() then
        if self.rows[3].found ~= self.rows[3].before then
            self:button(ui, "search", x + 20, by, 180, 30, T("G2_Search", "Search the field"), true, WARN)
            self:button(ui, "anyway", x + 210, by, 180, 30, T("G2_CloseAnyway", "Close anyway"), true, BAD)
        else
            self.done = true
        end
    end
end
function Count:mouseDown(mx, my)
    if self.done then return end
    if self.searching then
        local b = self.fieldBox2
        if b and self.hidden then
            local dx, dy = b[1] + b[3] * self.hidden.u - mx, b[2] + b[4] * self.hidden.v - my
            if dx * dx + dy * dy <= 22 * 22 then
                self.rows[3].found = self.rows[3].before
                self.hidden, self.searching = nil, false
                self:say(T("G2_Found", "Found"), mx, my, OK)
            end
        end
        return
    end
    local id = self:hitButton(mx, my)
    if id == "search" then self.searching = true; self.buttons = {}; return end
    if id == "anyway" then self.closedAnyway = true; self.done = true; return end
    for i, r in ipairs(self.rects or {}) do if inside(mx, my, r) then self.rows[i].checked = true; return end end
end
function Count:retained() return self.rows[3].found ~= self.rows[3].before end
function Count:score()
    local checked = 0
    for _, r in ipairs(self.rows) do if r.checked then checked = checked + 1 end end
    return clamp(checked / #self.rows - (self:retained() and 0.6 or 0), 0, 1)
end
function Count:effects() return { residual = self:retained() and 1 or 0 } end

return G
