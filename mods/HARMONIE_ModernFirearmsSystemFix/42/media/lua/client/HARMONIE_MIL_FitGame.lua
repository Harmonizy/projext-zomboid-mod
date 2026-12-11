--[[
    HARMONIE - Mercenary Is Life: Fitness -- the workout panel and its
    minigames (rebuilt 2026-12-11, owner: "the minigame is not interesting,
    not fun, not pretty; at first I did not know what to do; too much text --
    pictures, and text when pointing").

    The stage shows OUR pixel character doing the exercise (HMLFitDraw.figure)
    and it moves with YOUR input. No time limit, no rep limit.

      ZONE  (reps and self-resistance): a green zone slides down and up the
            bar in the exercise's rhythm. Hold the mouse on the stage (or
            Space) to go down, let go to come up; keep the arrow in the green.
            Each cycle = one rep: depth reached + time in the zone ->
            movement / resistance quality; PERFECT / GREAT / GOOD / MISS pops,
            a combo, sparks. Self-resistance = a slower, narrower zone.
            Doing nothing for a cycle sends nothing (no rep).
      BALANCE (holds): a bubble level drifts (more with tired muscles); move
            the mouse left / right to keep the bubble in the middle. XP per
            second held, sent every 2 s, graded the same way.
      Form (the server's posture quality share): how steadily you play --
            the recent zone share (sandbox PostureDriftEnabled off: always 1;
            on: the zone also wobbles with fatigue).

    First time for each kind (and the "?" button): a how-to overlay with an
    animated mouse; kept in Zomboid/Lua/HARMONIE_MIL_FitTips.txt.
    Rest (pause) stops the character's exercise action (HMLFitClient.pause);
    Continue queues it again. Messages to the server are unchanged:
    rep {mq, rq, form} and hold {sec, q, form}.
]]--

require "ISUI/ISPanel"
require "HARMONIE_MIL_FitData"
require "HARMONIE_MIL_FitDraw"

local F = HMLFit
local D = HMLFitDraw
HMLFitGame = ISPanel:derive("HMLFitGame")
local G = HMLFitGame
G.W, G.H = 640, 540

local function log(fmt, ...)
    local ok, s = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_MFSFix][FitGame] " .. (ok and s or tostring(fmt)))
end
local function T(key, ...) return HMLFitClient and HMLFitClient.T(key, ...) or key end
local function C() return HMLWorkbench and HMLWorkbench.C or {} end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function fh(font) return getTextManager():getFontHeight(font) end
local function tw(font, s) return getTextManager():MeasureStringX(font, s) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function inside(r, x, y) return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end

-- zone rhythm: down seconds, up seconds, pause at the top, pause at the bottom, zone height
G.TEMPO = { slow = { 3.0, 2.0 }, normal = { 1.6, 1.0 }, explosive = { 1.6, 0.5 } }
G.ZONE_REPS = { top = 0.35, bottom = 0.2, height = 0.30 }
G.ZONE_SELFRES = { down = 2.0, up = 2.6, top = 0.45, bottom = 0.35, height = 0.24 }
G.GRADES = { { 0.85, "Perfect", { 1.0, 0.84, 0.30 } }, { 0.65, "Great", { 0.45, 0.92, 0.45 } }, { 0.40, "Good", { 0.45, 0.72, 1.0 } } }
G.MISS_COL = { 1.0, 0.42, 0.38 }
G.TIPS_FILE = "HARMONIE_MIL_FitTips.txt"

function G:new(player)
    local core = getCore()
    local x = math.max(0, core:getScreenWidth() - G.W - 40)
    local y = math.max(0, math.floor((core:getScreenHeight() - G.H) / 2))
    local o = ISPanel:new(x, y, G.W, G.H)
    setmetatable(o, self)
    self.__index = self
    o.player = player
    o.moveWithMouse = true
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.tempo = "normal"
    o.buttons = {}
    o.pops, o.sparks = {}, {}
    o:resetGame()
    return o
end

function G:resetGame()
    self.lastMs = nowMs()
    self.elapsed, self.clock = 0, 0
    -- zone
    self.m, self.zc, self.zh, self.cycleT, self.inT, self.totT, self.maxDepth = 0, 0.15, 0.30, 0, 0, 0, 0
    self.combo, self.formEMA, self.pressing = 0, 1, false
    -- balance
    self.bubble, self.holdAcc, self.holdQ, self.holdN, self.held, self.nowQ = 0, 0, 0, 0, 0, 1
    self.form = 1
end

-- the session's exercise, or nil
function G:exercise()
    local ses = HMLFitClient and HMLFitClient.session
    return ses and F.EXERCISE[ses.ex] or nil, ses
end
function G:mode(e) return e.kind == "hold" and "balance" or "zone" end

-- the fatigue of the muscles this exercise works (0..1)
function G:fatigue(e)
    local s = HMLFitClient.now()
    local act = F.activation(e.id, HMLFitClient.postureOf(e.id))
    local sum, w = 0, 0
    for id, a in pairs(act) do
        local m = s.m[id]
        local mm = F.MUSCLE[id]
        local f = math.max(m and m.f or 0, (mm and s.g[mm.group]) or 0)
        sum, w = sum + a * f, w + a
    end
    return w > 0 and (sum / w) / 100 or 0
end

-- ----------------------------------------------------------------- first-time how-to
G.seen = nil
function G.loadSeen()
    if G.seen then return G.seen end
    G.seen = {}
    if not getFileReader then return G.seen end
    local ok, r = pcall(getFileReader, G.TIPS_FILE, true)
    if not ok or not r then return G.seen end
    pcall(function()
        local line = r:readLine()
        while line do
            local k = line:match("^seen_(%w+)=1")
            if k then G.seen[k] = true end
            line = r:readLine()
        end
    end)
    pcall(function() r:close() end)
    return G.seen
end
function G.markSeen(kind)
    G.loadSeen()[kind] = true
    if not getFileWriter then return end
    local ok, w = pcall(getFileWriter, G.TIPS_FILE, true, false)
    if not ok or not w then return end
    pcall(function() for k in pairs(G.seen) do w:write("seen_" .. k .. "=1\n") end end)
    pcall(function() w:close() end)
end

-- ----------------------------------------------------------------- feedback
function G:pop(textKey, col, x, y)
    self.pops[#self.pops + 1] = { text = T("IGUI_MIL_G_" .. textKey), col = col, t = 0, x = x, y = y }
    while #self.pops > 4 do table.remove(self.pops, 1) end
end
function G:burst(x, y, col, n)
    for i = 1, n do
        local a = (i / n) * 6.283 + self.clock
        local sp = 60 + (i % 3) * 40
        self.sparks[#self.sparks + 1] = { x = x, y = y, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 40, life = 0.7, col = col }
    end
    while #self.sparks > 60 do table.remove(self.sparks, 1) end
end
function G:grade(share)
    for _, g in ipairs(G.GRADES) do
        if share >= g[1] then return g[2], g[3] end
    end
    return "Miss", G.MISS_COL
end
function G:judge(share)
    local key, col = self:grade(share)
    local fx = self.figRect and (self.figRect.x + self.figRect.w / 2) or 150
    local fy = self.figRect and (self.figRect.y + 20) or 150
    self:pop(key, col, fx, fy)
    if key == "Miss" then self.combo = 0 else self.combo = self.combo + 1 end
    if key == "Perfect" then
        self:burst(fx, fy + 20, col, 14)
        if HMLWorkbench and HMLWorkbench.sound then HMLWorkbench.sound("UISelectListItem") end
    elseif key == "Great" then self:burst(fx, fy + 20, col, 6) end
end

-- ----------------------------------------------------------------- update
function G:update()
    ISPanel.update(self)
    local e, ses = self:exercise()
    if not ses then self:close(); return end
    local t = nowMs()
    local dt = math.min(0.25, (t - self.lastMs) / 1000)
    self.lastMs = t
    self.clock = self.clock + dt
    for i = #self.pops, 1, -1 do
        local p = self.pops[i]
        p.t = p.t + dt
        if p.t > 1.0 then table.remove(self.pops, i) end
    end
    for i = #self.sparks, 1, -1 do
        local s = self.sparks[i]
        s.life = s.life - dt
        s.x, s.y, s.vy = s.x + s.vx * dt, s.y + s.vy * dt, s.vy + 260 * dt
        if s.life <= 0 then table.remove(self.sparks, i) end
    end
    local kind = self:mode(e)
    if self.howto == nil and not G.loadSeen()[kind] then self.howto = kind end
    if self.howto or ses.paused then return end
    self.elapsed = self.elapsed + dt
    if kind == "zone" then self:updateZone(e, dt) else self:updateBalance(e, dt) end
end

-- held = the mouse pressed on the stage, or Space
function G:isHeld()
    local space = isKeyDown and Keyboard and isKeyDown(Keyboard.KEY_SPACE)
    local mouse = self.pressing and isMouseButtonDown and isMouseButtonDown(0)
    if self.pressing and not mouse then self.pressing = false end
    return space or mouse
end

-- the zone's centre at time c of its cycle; -> centre, cycle length, moving?
function G:zoneAt(e, c)
    local z, down, up
    if e.kind == "selfres" then
        z = G.ZONE_SELFRES
        down, up = z.down, z.up
    else
        z = G.ZONE_REPS
        local tm = G.TEMPO[self.tempo] or G.TEMPO.normal
        down, up = tm[1], tm[2]
    end
    local h = z.height
    local lo, hi = h / 2, 1 - h / 2
    local len = z.top + down + z.bottom + up
    local v
    if c < z.top then v = lo
    elseif c < z.top + down then v = lo + (hi - lo) * ((c - z.top) / down)
    elseif c < z.top + down + z.bottom then v = hi
    else v = hi - (hi - lo) * ((c - z.top - down - z.bottom) / up) end
    return v, len, h, down, up
end

function G:updateZone(e, dt)
    local held = self:isHeld()
    local zc, len, h, down, up = self:zoneAt(e, self.cycleT)
    if F.on("PostureDriftEnabled") then zc = clamp(zc + math.sin(self.clock * 7) * 0.05 * self:fatigue(e), h / 2, 1 - h / 2) end
    self.zc, self.zh = zc, h
    -- the arrow: down while held, up when let go (a little faster than the zone)
    local spDown, spUp = 1.5 / down, 1.5 / up
    self.m = clamp(self.m + (held and spDown or -spUp) * dt, 0, 1)
    self.maxDepth = math.max(self.maxDepth, self.m)
    local inZone = math.abs(self.m - zc) <= h / 2
    self.inZone = inZone
    if inZone then self.inT = self.inT + dt end
    self.totT = self.totT + dt
    self.cycleT = self.cycleT + dt
    if self.cycleT >= len then
        local share = self.totT > 0 and clamp(self.inT / self.totT, 0, 1) or 0
        if self.maxDepth >= 0.35 then
            local rom = math.min(1, self.maxDepth / 0.85)
            self.formEMA = self.formEMA * 0.6 + share * 0.4
            self.form = F.on("PostureDriftEnabled") and clamp(0.4 + 0.6 * self.formEMA, 0.4, 1) or 1
            local q
            if e.kind == "selfres" then q = { mq = rom, rq = share, form = self.form }
            else q = { mq = 0.5 * rom + 0.5 * share, rq = 1, form = self.form } end
            self.lastRep = { share = share, rom = rom }
            HMLFitClient.rep(q)
            self:judge(share)
        end
        self.cycleT, self.inT, self.totT, self.maxDepth = 0, 0, 0, 0
    end
end

function G:updateBalance(e, dt)
    local r = self.levelRect
    if not r then return end
    local fat = self:fatigue(e)
    local amp = 0.35 + 0.9 * fat
    local t = self.elapsed
    local drift = (math.sin(t * 0.9) + 0.6 * math.sin(t * 2.3 + 1.1)) * amp
    local mx = self:getMouseX()
    local push = clamp((mx - (r.x + r.w / 2)) / (r.w / 2), -1.5, 1.5)
    self.bubble = clamp(drift - push, -1.3, 1.3)
    local q = 1 - clamp((math.abs(self.bubble) - 0.2) / 0.7, 0, 1)
    self.nowQ = q
    self.holdAcc, self.holdQ, self.holdN = self.holdAcc + dt, self.holdQ + q, self.holdN + 1
    self.held = self.held + dt * q
    if self.holdAcc >= 2 then
        local avg = self.holdQ / math.max(1, self.holdN)
        self.form = F.on("PostureDriftEnabled") and clamp(0.4 + 0.6 * avg, 0.4, 1) or 1
        HMLFitClient.hold(self.holdAcc, avg, self.form)
        self:judge(avg)
        self.holdAcc, self.holdQ, self.holdN = 0, 0, 0
    end
end

-- ----------------------------------------------------------------- drawing helpers
function G:text(s, x, y, col, font, a)
    font = font or UIFont.Small
    self:drawText(s, x + 1, y + 1, 0, 0, 0, 0.8 * (a or 1), font)
    self:drawText(s, x, y, col[1], col[2], col[3], a or 1, font)
end
function G:tipAt(r, text)
    if inside(r, self:getMouseX(), self:getMouseY()) then self.hoverTip = { text = text, x = r.x, y = r.y + r.h + 6 } end
end
-- an icon button with a hover label
function G:iconButton(icon, x, y, w, h, enabled, tip, fn, active)
    local c = C()
    local r = { x = x, y = y, w = w, h = h }
    local over = inside(r, self:getMouseX(), self:getMouseY())
    local bg = active and c.accent or c.accentDark
    self:drawRect(x, y, w, h, enabled and (over and 0.98 or 0.85) or 0.35, bg[1], bg[2], bg[3])
    self:drawRectBorder(x, y, w, h, enabled and (over and 1 or 0.7) or 0.3, c.border[1], c.border[2], c.border[3])
    local s = math.min(w, h) - 8
    D.icon(self, icon, x + math.floor((w - s) / 2), y + math.floor((h - s) / 2), s, enabled and 1 or 0.35)
    if over then self.overButton = true; self.hoverTip = { text = tip, x = x, y = y - 30 } end
    if enabled then self.buttons[#self.buttons + 1] = { x = x, y = y, w = w, h = h, fn = fn } end
end

local function hm(hours)
    local m = math.max(0, math.floor(hours * 60 + 0.5))
    return string.format("%dh %02dm", math.floor(m / 60), m % 60)
end

function G:prerender()
    local c = C()
    self.buttons = {}
    self.overButton = false
    self.hoverTip = nil
    self:drawRect(0, 0, self.width, self.height, 0.96, c.background[1], c.background[2], c.background[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, c.border[1], c.border[2], c.border[3])
end

-- ----------------------------------------------------------------- render
function G:render()
    local c = C()
    local e, ses = self:exercise()
    if not e then return end
    local sf, mf, lf = UIFont.Small, UIFont.Medium, UIFont.Large
    local x, w = 12, self.width - 24
    -- header: the exercise picture + name, its kind, the state
    D.exIcon(self, e.id, x, 6, 44)
    self:text(HMLFitClient.exerciseName(e.id), x + 52, 10, c.text, mf)
    local kr = { x = x + 52, y = 12 + fh(mf), w = 20, h = 20 }
    D.icon(self, e.kind == "selfres" and "selfres" or (e.kind == "hold" and "hold" or "reps"), kr.x, kr.y, 20)
    self:tipAt(kr, T("IGUI_MIL_Fit_Kind_" .. e.kind))
    if ses.debug then self:text(T("IGUI_MIL_Fit_DebugTag"), kr.x + 26, kr.y + 2, c.warn, sf) end
    local sr = { x = x + w - 36, y = 10, w = 32, h = 32 }
    D.icon(self, ses.paused and "pause" or "play", sr.x, sr.y, 32)
    self:tipAt(sr, T(ses.paused and "IGUI_MIL_Fit_Resting" or "IGUI_MIL_Fit_Active"))

    -- the stats row: icon + number, the words on hover
    local y = 58
    local stats = {
        { e.kind == "hold" and "hold" or "reps", e.kind == "hold" and (tostring(math.floor(self.held)) .. " s") or tostring(ses.reps), T(e.kind == "hold" and "IGUI_MIL_G_Tip_held" or "IGUI_MIL_G_Tip_reps") },
        { "form", tostring(math.floor((ses.pq or 1) * self.form * 100 + 0.5)) .. "%", T("IGUI_MIL_G_Tip_form") },
        { "time", string.format("%02d:%02d", math.floor(self.elapsed / 60), math.floor(self.elapsed) % 60), T("IGUI_MIL_G_Tip_time") },
        { "strength", "+" .. tostring(math.floor((ses.str or 0) + 0.5)), T("IGUI_MIL_G_Tip_str") },
        { "fitness", "+" .. tostring(math.floor((ses.fit or 0) + 0.5)), T("IGUI_MIL_G_Tip_fit") },
    }
    local cw = 92
    for i, s in ipairs(stats) do
        local bx = x + (i - 1) * (cw + 6)
        local r = { x = bx, y = y, w = cw, h = 34 }
        self:drawRect(bx, y, cw, 34, 0.9, c.card[1], c.card[2], c.card[3])
        self:drawRectBorder(bx, y, cw, 34, 0.6, c.borderDim[1], c.borderDim[2], c.borderDim[3])
        D.icon(self, s[1], bx + 4, y + 3, 28)
        self:text(s[2], bx + 36, y + math.floor((34 - fh(mf)) / 2), c.text, mf)
        local tip = s[3]
        if i == 4 or i == 5 then tip = tip .. "  " .. T("IGUI_MIL_G_Tip_van", tostring(math.floor((ses.van or 0) + 0.5))) end
        self:tipAt(r, tip)
    end
    -- endurance: icon + bar
    local en = ses.last and tonumber(ses.last.en)
    if not en then
        local st2 = CharacterStat and CharacterStat.ENDURANCE
        local ok, v = pcall(function() return self.player:getStats():get(st2) end)
        en = ok and tonumber(v) or nil
    end
    local ex0 = x + 5 * (cw + 6)
    local er = { x = ex0, y = y, w = x + w - ex0, h = 34 }
    self:drawRect(er.x, er.y, er.w, er.h, 0.9, c.card[1], c.card[2], c.card[3])
    D.icon(self, "endurance", er.x + 4, y + 3, 28)
    local bw = er.w - 40
    self:drawRect(er.x + 34, y + 12, bw, 10, 0.9, c.background[1], c.background[2], c.background[3])
    if en then
        local col = en > 0.5 and c.good or (en > 0.25 and c.warn or c.bad)
        self:drawRect(er.x + 35, y + 13, (bw - 2) * clamp(en, 0, 1), 8, 0.95, col[1], col[2], col[3])
    end
    self:tipAt(er, T("IGUI_MIL_G_Tip_endurance", en and tostring(math.floor(en * 100 + 0.5)) or "?"))

    -- the stage
    y = 100
    local st = { x = x, y = y, w = 404, h = 330 }
    self.stageRect = st
    self:drawBackdrop(st)
    self:drawRectBorder(st.x, st.y, st.w, st.h, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    if self:mode(e) == "zone" then self:drawZoneStage(e, st) else self:drawBalanceStage(e, st) end
    -- combo
    if self.combo >= 2 then
        D.icon(self, "star", st.x + 8, st.y + 8, 24)
        self:text("x" .. tostring(self.combo), st.x + 36, st.y + 8, c.warn, mf)
    end
    -- pops and sparks
    for _, s in ipairs(self.sparks) do
        self:drawRect(s.x - 2, s.y - 2, 4, 4, clamp(s.life / 0.7, 0, 1), s.col[1], s.col[2], s.col[3])
    end
    for _, p in ipairs(self.pops) do
        local a = clamp(1.2 - p.t, 0, 1)
        local font = lf
        local tx = p.x - tw(font, p.text) / 2
        self:text(p.text, tx, p.y - p.t * 40, p.col, font, a)
    end
    -- the how-to overlay
    if self.howto then self:drawHowto(st, self.howto) end
    if ses.paused and not self.howto then
        self:drawRect(st.x, st.y, st.w, st.h, 0.55, 0, 0, 0)
        D.icon(self, "pause", st.x + st.w / 2 - 32, st.y + st.h / 2 - 32, 64)
    end

    -- right column: the muscles this exercise feeds (mini body map)
    self:drawMuscles(st.x + st.w + 10, y, x + w - (st.x + st.w + 10), st.h, e)

    -- bottom: icon buttons (labels on hover) + tempo
    local by = self.height - 50
    local bb = 46
    self:iconButton("play", x, by, bb, 40, ses.paused == true, T("IGUI_MIL_Fit_Continue"), function()
        local ok = HMLFitClient.resume(self.player)
        if ok then self.lastMs = nowMs() end
    end)
    self:iconButton("pause", x + bb + 8, by, bb, 40, not ses.paused, T("IGUI_MIL_G_Tip_rest"), function()
        HMLFitClient.pause(self.player)
        self.pressing = false
    end)
    self:iconButton("posture", x + (bb + 8) * 2, by, bb, 40, true, T("IGUI_MIL_Fit_Adjust"), function()
        if not ses.paused then HMLFitClient.pause(self.player) end
        if HMLWorkbench and HMLWorkbench.open then
            HMLWorkbench.open(self.player)
            local win = HMLWorkbench.instance
            if win and win.setTab then win:setTab("posture") end
        end
    end)
    self:iconButton("help", x + (bb + 8) * 3, by, bb, 40, true, T("IGUI_MIL_G_Tip_help"), function() self.howto = self:mode(e) end)
    if e.kind == "reps" then
        local tx = x + (bb + 8) * 4 + 16
        for i, id in ipairs({ "slow", "normal", "explosive" }) do
            local mine = id
            self:iconButton(id == "explosive" and "fast" or id, tx + (i - 1) * (bb + 4), by, bb, 40, true, T("IGUI_MIL_Fit_Tempo_" .. id), function()
                self.tempo = mine
                self.cycleT, self.inT, self.totT, self.maxDepth = 0, 0, 0, 0
            end, self.tempo == id)
        end
    end
    self:iconButton("finish", x + w - bb, by, bb, 40, true, T("IGUI_MIL_Fit_Finish"), function() HMLFitClient.stop(self.player, "finish") end)
    -- notes (a muscle just got full) as a small line above the buttons
    local n = ses.notes and ses.notes[1]
    if n and nowMs() - n.at < 8000 then self:text(n.text, x, by - fh(sf) - 6, c.warn, sf) end
    local wrap = HMLWorkbench and HMLWorkbench.H and HMLWorkbench.H.wrap
    D.tip(self, self.hoverTip, c, sf, wrap)
end

-- a small gym behind the figure: wall with a stripe and a mirror, a wooden floor
G.WALL, G.WALL_D, G.STRIPE = { 0.16, 0.12, 0.14 }, { 0.12, 0.09, 0.10 }, { 0.55, 0.14, 0.12 }
G.WOOD, G.WOOD_D = { 0.42, 0.27, 0.16 }, { 0.33, 0.20, 0.12 }
function G:drawBackdrop(st)
    local floorY = st.y + st.h - 26
    self:drawRect(st.x, st.y, st.w, floorY - st.y, 1, G.WALL[1], G.WALL[2], G.WALL[3])
    for i = 0, math.floor(st.w / 32) do
        self:drawRect(st.x + i * 32, st.y, 2, floorY - st.y, 0.5, G.WALL_D[1], G.WALL_D[2], G.WALL_D[3])
    end
    self:drawRect(st.x, st.y + 70, st.w, 6, 0.9, G.STRIPE[1], G.STRIPE[2], G.STRIPE[3])
    self:drawRect(st.x + 30, st.y + 18, 120, 44, 0.25, 0.75, 0.85, 0.95)
    self:drawRectBorder(st.x + 30, st.y + 18, 120, 44, 0.6, 0.75, 0.75, 0.80)
    self:drawRect(st.x, floorY, st.w, st.y + st.h - floorY, 1, G.WOOD[1], G.WOOD[2], G.WOOD[3])
    for i = 0, math.floor(st.w / 48) do
        self:drawRect(st.x + i * 48 + ((i % 2) * 20), floorY + 8, 2, 18, 0.7, G.WOOD_D[1], G.WOOD_D[2], G.WOOD_D[3])
    end
    self:drawRect(st.x, floorY, st.w, 2, 1, G.WOOD_D[1], G.WOOD_D[2], G.WOOD_D[3])
end

-- the zone game: the figure (left) follows the arrow, the bar (right)
function G:drawZoneStage(e, st)
    local c = C()
    local s = 8
    local fx, fy = st.x + 24, st.y + st.h - 26 - 31 * s
    self.figRect = { x = fx, y = fy, w = 32 * s, h = 32 * s }
    D.figure(self, e.id, self.m, fx, fy, s, { floor = false })
    -- the bar
    local r = { x = st.x + st.w - 66, y = st.y + 18, w = 34, h = st.h - 36 }
    self.barRect = r
    self:drawRect(r.x, r.y, r.w, r.h, 0.95, c.background[1], c.background[2], c.background[3])
    self:drawRectBorder(r.x, r.y, r.w, r.h, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    local zh = self.zh or 0.3
    local zc = self.zc or zh / 2
    local zcol = self.inZone and c.good or { 0.30, 0.65, 0.30 }
    self:drawRect(r.x + 2, r.y + r.h * (zc - zh / 2), r.w - 4, r.h * zh, self.inZone and 0.85 or 0.55, zcol[1], zcol[2], zcol[3])
    -- the arrow (where you are)
    local ay = r.y + r.h * self.m
    D.icon(self, "arrow", r.x - 30, ay - 12, 24, 1, self.inZone and { 1, 1, 1 } or { 1, 0.6, 0.5 })
    self:drawRect(r.x - 4, ay - 1, r.w + 8, 3, 1, 1, 1, 1)
    -- up / down marks
    self:tipAt(r, T("IGUI_MIL_G_HowZone"))
end

-- the balance game: the figure holds, the bubble level under it
function G:drawBalanceStage(e, st)
    local c = C()
    local s = 8
    local fx, fy = st.x + math.floor((st.w - 32 * s) / 2), st.y + st.h - 26 - 31 * s - 44
    self.figRect = { x = fx, y = fy, w = 32 * s, h = 32 * s }
    local shake = (1 - (self.nowQ or 1)) * math.sin(self.clock * 30) * 0.8
    D.figure(self, e.id, 0, fx, fy, s, { shake = math.floor(shake + 0.5), floor = false })
    self:drawRect(st.x + 20, fy + 31 * s, st.w - 40, 4, 0.8, G.WOOD_D[1], G.WOOD_D[2], G.WOOD_D[3])
    local r = { x = st.x + 40, y = st.y + st.h - 52, w = st.w - 70, h = 22 }
    self.levelRect = r
    self:drawRect(r.x, r.y, r.w, r.h, 0.95, c.background[1], c.background[2], c.background[3])
    self:drawRectBorder(r.x, r.y, r.w, r.h, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    local zw = r.w * 0.2 / 1.3
    self:drawRect(r.x + r.w / 2 - zw, r.y + 2, zw * 2, r.h - 4, 0.5, c.good[1], c.good[2], c.good[3])
    local bx = r.x + r.w / 2 + (self.bubble / 1.3) * (r.w / 2 - 12)
    local q = self.nowQ or 1
    local col = q > 0.8 and c.good or (q > 0.4 and c.warn or c.bad)
    self:drawRect(bx - 10, r.y + 4, 20, r.h - 8, 1, col[1], col[2], col[3])
    D.icon(self, "mousemove", r.x - 26, r.y, 24, 0.8)
    self:tipAt(r, T("IGUI_MIL_G_HowHold"))
end

-- how to play: a darkened stage, an animated mouse, one short line
function G:drawHowto(st, kind)
    local c = C()
    self:drawRect(st.x, st.y, st.w, st.h, 0.82, 0, 0, 0)
    local cx, cy = st.x + st.w / 2, st.y + st.h / 2 - 30
    local ph = (self.clock % 2.4)
    if kind == "zone" then
        local down = ph < 1.2
        D.icon(self, "mouse", cx - 90, cy - 32, 64, 1, down and { 0.6, 1, 0.6 } or { 1, 1, 1 })
        local r = { x = cx + 30, y = cy - 50, w = 26, h = 100 }
        self:drawRect(r.x, r.y, r.w, r.h, 0.9, c.background[1], c.background[2], c.background[3])
        local t = down and (ph / 1.2) or (1 - (ph - 1.2) / 1.2)
        self:drawRect(r.x + 2, r.y + r.h * clamp(t - 0.15, 0, 0.7), r.w - 4, r.h * 0.3, 0.7, c.good[1], c.good[2], c.good[3])
        D.icon(self, "arrow", r.x - 26, r.y + r.h * t - 10, 20)
    else
        local t = math.sin(self.clock * 2.5)
        D.icon(self, "mousemove", cx - 32 + t * 50, cy - 32, 64)
        self:drawRect(cx - 100, cy + 44, 200, 16, 0.9, c.background[1], c.background[2], c.background[3])
        self:drawRect(cx - 18, cy + 46, 36, 12, 0.6, c.good[1], c.good[2], c.good[3])
        self:drawRect(cx - 8 - t * 20, cy + 47, 16, 10, 1, c.warn[1], c.warn[2], c.warn[3])
    end
    local line = T(kind == "zone" and "IGUI_MIL_G_HowZone" or "IGUI_MIL_G_HowHold")
    local wrap = HMLWorkbench and HMLWorkbench.H and HMLWorkbench.H.wrap
    local lines = wrap and wrap(line, st.w - 40, UIFont.Medium) or { line }
    local ly = cy + 76
    for _, l in ipairs(lines) do
        self:text(l, cx - tw(UIFont.Medium, l) / 2, ly, c.text, UIFont.Medium)
        ly = ly + fh(UIFont.Medium) + 2
    end
    local click = T("IGUI_MIL_G_ClickStart")
    self:text(click, cx - tw(UIFont.Small, click) / 2, ly + 8, c.warn, UIFont.Small, 0.6 + 0.4 * math.sin(self.clock * 4))
end

-- the muscles this exercise feeds: a small body map, front and back (hover = details)
function G:drawMuscles(x, y, w, h, e)
    local c = C()
    local s = HMLFitClient.now()
    local now = HMLFitClient.hours()
    local post = HMLFitClient.postureOf(e.id)
    local act = F.activation(e.id, post)
    local prev = F.preview(s, e.id, post, { pq = F.postureQuality(e.id, post) * self.form, mq = 1, rq = 1 }, now)
    local maxA = 0
    for _, a in pairs(act) do if a > maxA then maxA = a end end
    self:drawRect(x, y, w, h, 0.9, c.card[1], c.card[2], c.card[3])
    self:drawRectBorder(x, y, w, h, 0.6, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    local k = 0.5
    local mw, mh = D.mapSize(k)
    local gap = math.max(4, math.floor((w - mw * 2) / 3))
    local function colorOf(mid)
        local a = act[mid]
        if not a then return nil end
        local en = s.m[mid]
        if en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled") then return c.bad, 0.85 end
        local f = maxA > 0 and a / maxA or 0
        return { 0.25 + 0.2 * f, 0.45 + 0.5 * f, 0.25 }, 0.45 + 0.5 * f
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    for i, view in ipairs({ "f", "b" }) do
        local bx = x + gap + (i - 1) * (mw + gap)
        local by = y + 8
        D.bodyMap(self, view, bx, by, k, colorOf, nil, self.clock)
        local mid = D.muscleAt(view, bx, by, k, mx, my)
        if mid and act[mid] then
            local en = s.m[mid]
            local text
            if en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled") then text = T("IGUI_MIL_G_Tip_mCool", HMLFitClient.muscleName(mid), hm(en.cd - now))
            else text = T("IGUI_MIL_G_Tip_mXP", HMLFitClient.muscleName(mid), string.format("%.1f", prev.xp[mid] or 0), tostring(math.floor(act[mid] * 100 + 0.5))) end
            self.hoverTip = { text = text, x = mx + 12, y = my + 12 }
        end
    end
    -- under the maps: lost XP and stiffness, as icons (words on hover)
    local ly = y + 8 + mh + 10
    if prev.lost > 0.01 then
        local r = { x = x + 8, y = ly, w = w - 16, h = 24 }
        D.icon(self, "lost", r.x, ly, 24)
        self:text("-" .. string.format("%.1f", prev.lost), r.x + 30, ly + 4, c.bad, UIFont.Small)
        self:tipAt(r, T("IGUI_MIL_G_Tip_lost"))
        ly = ly + 28
    end
    local last = HMLFitClient.session and HMLFitClient.session.last
    if last and tonumber(last.stiffH) and tonumber(last.stiffInc) and tonumber(last.stiffInc) > 0 then
        local r = { x = x + 8, y = ly, w = w - 16, h = 24 }
        D.icon(self, "stiff", r.x, ly, 24)
        local hh = tonumber(last.stiffH)
        self:text(hh > 0 and (string.format("%.0f", hh) .. "h") or "!", r.x + 30, ly + 4, c.warn, UIFont.Small)
        local names = {}
        for a in tostring(last.stiffAreas or ""):gmatch("[^,]+") do names[#names + 1] = T("IGUI_MIL_Fit_Area_" .. a) end
        local ache = string.format("%.1f", tonumber(last.stiffInc) / 6)
        self:tipAt(r, hh > 0 and T("IGUI_MIL_Fit_StiffIn", string.format("%.1f", hh), table.concat(names, ", "), ache)
            or T("IGUI_MIL_Fit_StiffNow", table.concat(names, ", "), ache))
    end
end

-- ----------------------------------------------------------------- input
function G:onMouseDown(x, y)
    for i = #self.buttons, 1, -1 do
        local b = self.buttons[i]
        if inside(b, x, y) then
            local ok, err = pcall(b.fn)
            if not ok then log("button FAILED: %s", tostring(err)) end
            return true
        end
    end
    if self.howto then
        G.markSeen(self.howto)
        log("how-to %s seen", tostring(self.howto))
        self.howto = false
        self.lastMs = nowMs()
        return true
    end
    if inside(self.stageRect, x, y) then
        self.pressing = true
        return true
    end
    return ISPanel.onMouseDown(self, x, y)
end
function G:onMouseUp(x, y)
    self.pressing = false
    return ISPanel.onMouseUp(self, x, y)
end
function G:onMouseUpOutside(x, y)
    self.pressing = false
    return ISPanel.onMouseUpOutside and ISPanel.onMouseUpOutside(self, x, y)
end
-- the stage needs the mouse: no dragging the panel from it
function G:onMouseMove(dx, dy)
    if self.pressing then return true end
    if inside(self.stageRect, self:getMouseX(), self:getMouseY()) then return true end
    return ISPanel.onMouseMove(self, dx, dy)
end

function G:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if G.instance == self then G.instance = nil end
end

function G.open(player)
    if G.instance then G.instance:close() end
    local ok, win = pcall(function() return G:new(player) end)
    if not ok or not win then log("open FAILED: %s", tostring(win)); return end
    win:initialise()
    win:addToUIManager()
    win:bringToTop()
    G.instance = win
end

return G
