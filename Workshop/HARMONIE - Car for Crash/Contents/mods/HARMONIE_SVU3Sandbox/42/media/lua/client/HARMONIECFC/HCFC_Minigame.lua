--[[
    HARMONIE - Car for Crash 2.1: the crafting minigames (client controller).

    Owner 2026-12-05, "Complete Minigame Overhaul": an interactive mechanic
    simulator instead of reflex games. One window, five parts:
      Header      craft name, job, tier, tutorial / settings buttons
      Stepper     the job's stages, done / current / next
      Workspace   the bench (about 70 percent of the width)
      Instruments the stage's gauges, quality, major errors, skill assist
      Bottom      what to do now, the tool, Cancel
    Workshops (HCFC_MG_Weld / Mech / Form / Elec / Coat) give each job its
    stages; this file runs them: enter -> update / draw / input -> done or
    fail -> dispose, with delta time.

    Errors: a MINOR error costs quality and can be put right; a MAJOR error
    counts (cooldown 1.2 s so one slip is not counted twice); the sandbox's
    Max Major Errors (default 3) in one stage fails the minigame. Nothing is
    used on a failure or cancel: the materials are taken only by the timed
    action that follows a pass (server, HCFC.doCraft).

    Quality 0-100 per stage, the minigame's quality is their mean; it is shown
    (sandbox Quality Display) and logged, it does not change the kit.
    Passing the minigame is not the craft: the completion screen says the
    kit is made by the timed action that follows.

    HCFCGame.play(player, jobs, tier, title, onDone(ok, sid, quality), opts)
      opts = { recipeId, coat, practice }
]]--

require "ISUI/ISPanel"
require "HARMONIECFC/HCFC_MG_Core"
require "HARMONIECFC/HCFC_MG_Weld"
require "HARMONIECFC/HCFC_MG_Mech"
require "HARMONIECFC/HCFC_MG_Form"
require "HARMONIECFC/HCFC_MG_Elec"
require "HARMONIECFC/HCFC_MG_Coat"

local H = HCFC
local M = HCFCMG
local T, clamp, now = M.T, M.clamp, M.now

HCFCGame = ISPanel:derive("HCFCGame")
local G = HCFCGame

G.MAJOR_COOLDOWN = 1200
G.MAJOR_COST = 12
function G.maxMajor() return clamp(math.floor(H.mgOpt("MinigameMaxMajorErrors", 3)), 1, 10) end
G.MAX_FAILS = 3 -- kept for older callers; the live value is G.maxMajor()

local function itemTex(fullType)
    if not fullType then return nil end
    local ok, tex = pcall(function()
        local it = getScriptManager():FindItem(fullType)
        local icon = it and it:getIcon()
        return icon and (getTexture("Item_" .. icon) or getTexture("media/textures/Item_" .. icon .. ".png"))
    end)
    return ok and tex or nil
end
local texCache = {}
local function toolTex(fullType)
    local t = texCache[fullType]
    if t == nil then t = itemTex(fullType) or false; texCache[fullType] = t end
    return t or nil
end
local function textW(font, s)
    local ok, w = pcall(function() return getTextManager():MeasureStringX(font, s) end)
    return ok and tonumber(w) or #tostring(s) * 7
end

-- ------------------------------------------------------------ build stages
local function buildStages(g, job)
    local f = M.JOBS[job]
    if not f then H.log("no workshop for job %s", tostring(job)); return {} end
    local ok, list = pcall(f, g)
    if not ok then H.log("workshop %s failed to build: %s", tostring(job), tostring(list)); return {} end
    return list
end
-- tests / tools: the stages a job has at a tier (no player)
function G.stagesFor(job, tier)
    local stub = { tier = tier, cx = M.complexity(job, tier), assist = 0, jobData = {}, C = M.C }
    return buildStages(stub, job)
end

-- ------------------------------------------------------------ panel
function G:new(player, jobs, tier, title, onDone, opts)
    M.loadPrefs()
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local w, h = math.min(980, sw - 40), math.min(680, sh - 40)
    local o = ISPanel:new((sw - w) / 2, (sh - h) / 2, w, h)
    setmetatable(o, self)
    self.__index = self
    o.player, o.jobs, o.tier, o.title, o.onDone = player, jobs, clamp(tonumber(tier) or 1, 1, 5), title, onDone
    o.opts = opts or {}
    o.moveWithMouse = true
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.hits, o.hitN = {}, 0
    o.snd = {}
    o.parts = {}
    for i = 1, 48 do o.parts[i] = { life = 0 } end
    o.ox, o.oy = 0, 0
    o.C = M.C
    o:layout()
    o:restart()
    return o
end

function G:layout()
    local w, h = self.width, self.height
    self.hdrH, self.stepY, self.stepH = 36, 36, 36
    self.wsX, self.wsY = 12, 80
    self.wsW = math.floor((w - 24) * 0.70)
    self.wsH = h - 80 - 64
    self.pnX = self.wsX + self.wsW + 8
    self.pnY = self.wsY
    self.pnW = w - self.pnX - 12
    self.pnH = self.wsH
    self.btY = h - 56
end

function G:restart()
    self.jobIdx, self.results, self.screen, self.failKey = 1, {}, nil, nil
    self.closed = false
    if self.opts.practice then self.sid = nil
    elseif self.opts.recipeId then self.sid = H.sessionBegin(self.player, self.opts.recipeId, self.opts.coat) end
    self:beginJob()
end

function G:job() return self.jobs[math.min(self.jobIdx, #self.jobs)] end

function G:beginJob()
    local job = self:job()
    self.cx = M.complexity(job, self.tier)
    self.assist = M.assist(self.player, job, self.tier)
    self.jobData = {}
    self.stages = buildStages(self, job)
    self.stageIdx = 1
    H.log("minigame job %s: %d stages, complexity %.2f, skill assist %d", tostring(job), #self.stages, self.cx, math.floor(self.assist * 100))
    if #self.stages == 0 then return self:nextJob() end
    self:enterStage()
end

function G:enterStage()
    local st = self.stages[self.stageIdx]
    self.st = st
    st.q, st.majors, st.minors, st.notes, st.time = 100, 0, 0, {}, 0
    st.W, st.H = self.wsW, self.wsH
    self.lastMajor = -100000
    self.msg = nil
    self.held = false
    if st.enter then st:enter(self) end
    self.tut = nil
    if H.mgOpt("MinigameTutorial", true) and st.demo and not M.prefs.tut[st.id] then self.tut = { t = 0 } end
    H.log("minigame stage %s (%d/%d)", tostring(st.id), self.stageIdx, #self.stages)
end

-- a stage calls this when its work is done (extra = more quality lost, from what was measured)
function G:stageDone(extra)
    local st = self.st
    if not st or self.screen then return end
    st.q = clamp(math.floor(st.q - (extra or 0) + 0.5), 0, 100)
    self.results[#self.results + 1] = { job = self:job(), id = st.id, q = st.q, majors = st.majors, minors = st.minors, notes = st.notes }
    H.log("minigame stage %s done: quality %d (%d minor, %d major)", tostring(st.id), st.q, st.minors, st.majors)
    if st.dispose then pcall(st.dispose, st, self) end
    M.play("Stage")
    self.stageIdx = self.stageIdx + 1
    if self.stageIdx > #self.stages then return self:nextJob() end
    self:enterStage()
end

function G:nextJob()
    self.jobIdx = self.jobIdx + 1
    if self.jobIdx > #self.jobs then return self:passedAll() end
    self:beginJob()
end

function G:quality()
    if #self.results == 0 then return 100 end
    local s = 0
    for _, r in ipairs(self.results) do s = s + r.q end
    return math.floor(s / #self.results + 0.5)
end

function G:passedAll()
    self.screen = "passed"
    self.st = nil
    local q = self:quality()
    H.log("minigames PASSED (%s, tier %d): quality %d %s%s", table.concat(self.jobs, "+"), self.tier, q, M.grade(q), self.opts.practice and " (practice)" or "")
    if self.sid then H.sessionEnd(self.player, self.sid, true, q) end
    M.play("Pass")
end

function G:failGame(key)
    if self.screen then return end
    local st = self.st
    if st and st.dispose then pcall(st.dispose, st, self) end
    self.screen, self.failKey, self.st = "failed", key, nil
    H.log("minigames FAILED (%s, tier %d) at stage %s: %s", table.concat(self.jobs, "+"), self.tier, st and tostring(st.id) or "?", tostring(key))
    if self.sid then H.sessionEnd(self.player, self.sid, false, 0) end
    M.play("Fail")
end

function G:flash(text, col) self.msg = { text = text, col = col or M.C.text, at = now() } end

function G:minor(key, penalty)
    local st = self.st
    if not st or self.screen then return end
    penalty = penalty or 3
    st.q = st.q - penalty
    st.minors = st.minors + 1
    self:note(key)
    self:flash(T("IGUI_HCFC_UI_Minor", T("IGUI_HCFC_E_" .. key)), M.C.warn)
    M.play("Minor")
end

function G:major(key)
    local st = self.st
    if not st or self.screen then return false end
    local t = now()
    if t - self.lastMajor < G.MAJOR_COOLDOWN then return false end
    self.lastMajor = t
    st.majors = st.majors + 1
    st.q = st.q - G.MAJOR_COST
    self:note(key)
    self:flash(T("IGUI_HCFC_UI_Major", T("IGUI_HCFC_E_" .. key), tostring(st.majors), tostring(G.maxMajor())), M.C.bad)
    M.play("Major")
    if not M.prefs.calm then self.shake = 0.3 end
    H.log("minigame major error %s (%d/%d) in %s", key, st.majors, G.maxMajor(), tostring(st.id))
    if st.majors >= G.maxMajor() then self:failGame(key) end
    return true
end

function G:note(key)
    local st = self.st
    if not st then return end
    st.notes[key] = (st.notes[key] or 0) + 1
end

function G:hint(key) if self.st then self.st.hint = key end end
function G:loop(name) M.keep(self.snd, name) end
function G:sound(name) M.play(name) end

-- ------------------------------------------------------------ particles (pooled)
function G:spark(x, y, n, col, speed)
    if M.prefs.calm then return end
    col = col or M.C.heat
    speed = speed or 90
    for _ = 1, n or 4 do
        for i = 1, #self.parts do
            local p = self.parts[i]
            if p.life <= 0 then
                local a = M.rnd(0, math.pi * 2)
                local v = M.rnd(0.3, 1) * speed
                p.x, p.y, p.vx, p.vy, p.life, p.col = x, y, math.cos(a) * v, math.sin(a) * v - speed * 0.4, M.rnd(0.25, 0.6), col
                break
            end
        end
    end
end
function G:updateParts(dt)
    for i = 1, #self.parts do
        local p = self.parts[i]
        if p.life > 0 then
            p.life = p.life - dt
            p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
            p.vy = p.vy + 260 * dt
        end
    end
end
function G:drawParts()
    for i = 1, #self.parts do
        local p = self.parts[i]
        if p.life > 0 then self:R(p.x - 1, p.y - 1, 3, 3, p.col, clamp(p.life * 3, 0, 1)) end
    end
end

-- ------------------------------------------------------------ drawing helpers (offset by self.ox / self.oy)
function G:R(x, y, w, h, c, a) self:drawRect(self.ox + x, self.oy + y, w, h, a or 1, c[1], c[2], c[3]) end
function G:Bd(x, y, w, h, c, a) self:drawRectBorder(self.ox + x, self.oy + y, w, h, a or 1, c[1], c[2], c[3]) end
function G:Tx(s, x, y, c, font, a) self:drawText(tostring(s), self.ox + x, self.oy + y, c[1], c[2], c[3], a or 1, font or UIFont.Small) end
function G:TxC(s, x, y, c, font, a) self:drawTextCentre(tostring(s), self.ox + x, self.oy + y, c[1], c[2], c[3], a or 1, font or UIFont.Small) end
function G:TxR(s, x, y, c, font, a) self:drawTextRight(tostring(s), self.ox + x, self.oy + y, c[1], c[2], c[3], a or 1, font or UIFont.Small) end
function G:Img(name, x, y, w, h, c, a)
    local tex = M.tex(name)
    if tex then
        c = c or M.C.white
        self:drawTextureScaled(tex, self.ox + x, self.oy + y, w, h, a or 1, c[1], c[2], c[3])
    else
        self:R(x, y, w, h, c or M.C.steel, (a or 1) * 0.8)
    end
end
function G:Disc(cx, cy, r, c, a) self:Img("disc", cx - r, cy - r, r * 2, r * 2, c, a) end
function G:Ring(cx, cy, r, c, a) self:Img("ring", cx - r, cy - r, r * 2, r * 2, c, a) end
function G:Line(x1, y1, x2, y2, th, c, a)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    local n = clamp(math.ceil(len / math.max(1, th * 0.7)), 1, 140)
    local h = th / 2
    for i = 0, n do
        local f = i / n
        self:drawRect(self.ox + x1 + dx * f - h, self.oy + y1 + dy * f - h, th, th, a or 1, c[1], c[2], c[3])
    end
end
function G:addHit(id, x, y, w, h)
    local n = self.hitN + 1
    self.hitN = n
    local e = self.hits[n]
    if not e then e = {}; self.hits[n] = e end
    e.id, e.x, e.y, e.w, e.h = id, self.ox + x, self.oy + y, w, h
end
-- a button; stage buttons are given ids "s:<name>" and come back to stage:button(g, name)
function G:button(id, x, y, w, h, label, enabled, style)
    local C = M.C
    local mx, my = self:getMouseX() - self.ox, self:getMouseY() - self.oy
    local hover = enabled ~= false and mx >= x and mx <= x + w and my >= y and my <= y + h
    local base = style == "danger" and C.bad or (style == "primary" and C.primary or C.steel)
    if enabled == false then
        self:R(x, y, w, h, C.surface, 0.6)
        self:Bd(x, y, w, h, C.steel, 0.5)
        self:TxC(label, x + w / 2, y + h / 2 - 7, C.dim, UIFont.Small, 0.6)
        return
    end
    self:R(x, y, w, h, base, hover and 0.55 or 0.32)
    self:Bd(x, y, w, h, hover and C.hi or base, 1)
    self:TxC(label, x + w / 2, y + h / 2 - 7, C.text, UIFont.Small)
    self:addHit(id, x, y, w, h)
end
-- horizontal gauge with a target band; -> height used
function G:gauge(x, y, w, label, v, max, lo, hi, valueText, col)
    local C = M.C
    self:Tx(label, x, y, C.dim)
    if valueText then self:TxR(valueText, x + w, y, C.text) end
    local by = y + 16
    self:R(x, by, w, 10, C.bg, 1)
    if lo and hi then self:R(x + w * clamp(lo / max, 0, 1), by, w * clamp((hi - lo) / max, 0, 1), 10, C.good, 0.35) end
    local f = clamp(v / max, 0, 1)
    local c = col
    if not c then
        if lo and hi then c = (v < lo) and C.primary or ((v > hi) and C.bad or C.good) else c = C.primary end
    end
    self:R(x, by + 2, w * f, 6, c, 1)
    self:Bd(x, by, w, 10, C.steel, 1)
    return 32
end
-- round dial (0..max over 270 degrees) with band and needle; -> height used
function G:dial(cx, cy, r, v, max, lo, hi, label, valueText)
    local C = M.C
    self:Img("dial", cx - r, cy - r, r * 2, r * 2)
    if lo and hi then
        local steps = 10
        for i = 0, steps do
            local f = (lo + (hi - lo) * i / steps) / max
            local a = math.rad(135 + 270 * clamp(f, 0, 1))
            self:Disc(cx + math.cos(a) * (r - 6), cy + math.sin(a) * (r - 6), 3, C.good, 0.9)
        end
    end
    local a = math.rad(135 + 270 * clamp(v / max, 0, 1.05))
    self:Line(cx, cy, cx + math.cos(a) * (r - 12), cy + math.sin(a) * (r - 12), 3, C.heat, 1)
    self:Disc(cx, cy, 5, C.steel, 1)
    if label then self:TxC(label, cx, cy + r * 0.35, C.dim) end
    if valueText then self:TxC(valueText, cx, cy + r * 0.35 + 14, C.text, UIFont.Medium) end
    return r * 2 + 8
end
function G:readout(x, y, w, label, valueText, col)
    self:Tx(label, x, y, M.C.dim)
    self:TxR(valueText, x + w, y, col or M.C.text)
    return 18
end
-- wrapped text; -> height used
function G:wrap(s, x, y, w, c, font)
    font = font or UIFont.Small
    local lh = 16
    local line, yy = "", y
    for word in tostring(s):gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if textW(font, try) > w and line ~= "" then
            self:Tx(line, x, yy, c, font)
            yy = yy + lh
            line = word
        else
            line = try
        end
    end
    if line ~= "" then self:Tx(line, x, yy, c, font); yy = yy + lh end
    return yy - y
end

-- ------------------------------------------------------------ frame
function G:prerender()
    local C = M.C
    self:drawRect(0, 0, self.width, self.height, 0.97, C.bg[1], C.bg[2], C.bg[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, C.steel[1], C.steel[2], C.steel[3])
    self:drawRect(1, 1, self.width - 2, self.hdrH - 1, 1, C.panel[1], C.panel[2], C.panel[3])
end

function G:wsMouse() return self:getMouseX() - self.wsX, self:getMouseY() - self.wsY end

function G:render()
    if self.closed then return end
    local t = now()
    local dt = clamp((t - (self.last or t)) / 1000, 0, 0.1)
    self.last = t
    self.hitN = 0
    self.ox, self.oy = 0, 0
    local st = self.st
    local paused = self.screen ~= nil or self.tut ~= nil or self.showSettings
    if st and not paused then
        st.time = st.time + dt
        local mx, my = self:wsMouse()
        if st.update then st:update(self, dt, mx, my) end
    end
    if self.tut then self.tut.t = self.tut.t + dt end
    self:updateParts(dt)
    if self.shake then self.shake = self.shake - dt; if self.shake <= 0 then self.shake = nil end end
    st = self.st
    self:drawHeader()
    self:drawStepper()
    -- workspace
    local C = M.C
    self:drawRect(self.wsX, self.wsY, self.wsW, self.wsH, 1, C.panel[1], C.panel[2], C.panel[3])
    if st and st.draw then
        local sx = self.shake and math.sin(t / 18) * 4 * (self.shake / 0.3) or 0
        self.ox, self.oy = self.wsX + sx, self.wsY
        self:setStencilRect(self.wsX, self.wsY, self.wsW, self.wsH)
        local ok, err = pcall(st.draw, st, self)
        if not ok then H.logOnce("mgdraw:" .. tostring(st.id), "minigame draw error in %s: %s", tostring(st.id), tostring(err)) end
        self:drawParts()
        if self.tut then self:drawTutorial(st) end
        self:clearStencilRect()
        self.ox, self.oy = 0, 0
    end
    self:drawRectBorder(self.wsX, self.wsY, self.wsW, self.wsH, 1, C.steel[1], C.steel[2], C.steel[3])
    self:drawPanel(st)
    self:drawBottom(st)
    if self.msg and t - self.msg.at < 1600 and not self.screen then
        local c = self.msg.col
        self:drawRect(self.wsX + 8, self.wsY + 8, self.wsW - 16, 22, 0.75, C.bg[1], C.bg[2], C.bg[3])
        self:drawTextCentre(self.msg.text, self.wsX + self.wsW / 2, self.wsY + 11, c[1], c[2], c[3], 1, UIFont.Small)
    end
    if self.showSettings then self:drawSettings() end
    if self.screen then self:drawScreen() end
end

function G:drawHeader()
    local C = M.C
    self:Tx(tostring(self.title or ""), 12, 9, C.hi, UIFont.Medium)
    local job = self:job()
    local info = T("IGUI_HCFC_UI_Header", T("IGUI_HCFC_Job_" .. tostring(job)), H.ROMAN[self.tier] or tostring(self.tier), tostring(self.jobIdx), tostring(#self.jobs))
    if self.opts.practice then info = info .. "  " .. T("IGUI_HCFC_UI_Practice") end
    self:TxR(info, self.width - 250, 11, C.dim)
    local bx = self.width - 240
    self:button("replay", bx, 6, 110, 24, T("IGUI_HCFC_UI_Replay"), self.st ~= nil and self.st.demo ~= nil and not self.screen)
    self:button("settings", bx + 116, 6, 110, 24, T("IGUI_HCFC_UI_Settings"), true)
end

function G:drawStepper()
    local C = M.C
    local y, x = self.stepY + 6, 12
    local n = #self.stages
    if n == 0 then return end
    local w = math.floor((self.width - 24 - (n - 1) * 6) / n)
    for i, s in ipairs(self.stages) do
        local state = (self.screen == "passed" or i < self.stageIdx) and "done" or (i == self.stageIdx and "now" or "next")
        local col = state == "done" and C.good or (state == "now" and C.hi or C.steel)
        self:drawRect(x, y, w, 24, state == "now" and 0.35 or 0.18, col[1], col[2], col[3])
        self:drawRectBorder(x, y, w, 24, 1, col[1], col[2], col[3])
        local mark = state == "done" and "OK" or tostring(i)
        local label = mark .. "  " .. T("IGUI_HCFC_S_" .. tostring(s.id))
        self:drawText(label, x + 8, y + 5, C.text[1], C.text[2], C.text[3], state == "next" and 0.6 or 1, UIFont.Small)
        x = x + w + 6
    end
end

function G:drawPanel(st)
    local C = M.C
    local x, y, w = self.pnX, self.pnY, self.pnW
    self:drawRect(x, y, w, self.pnH, 1, C.panel[1], C.panel[2], C.panel[3])
    self:drawRectBorder(x, y, w, self.pnH, 1, C.steel[1], C.steel[2], C.steel[3])
    local ix, iw = x + 10, w - 20
    local yy = y + 8
    self:Tx(T("IGUI_HCFC_UI_Instruments"), ix, yy, C.hi, UIFont.Small)
    yy = yy + 22
    if st and st.panel then
        local ok, used = pcall(st.panel, st, self, ix, yy, iw)
        if ok then yy = yy + (tonumber(used) or 0) else H.logOnce("mgpanel:" .. tostring(st.id), "panel error %s: %s", tostring(st.id), tostring(used)) end
    end
    -- common block at the bottom
    local by = y + self.pnH - 112
    self:R(ix, by - 6, iw, 1, C.steel, 1)
    if st then
        if H.mgOpt("MinigameQualityDisplay", true) then
            -- a stage can show what it will cost so far (st:pending()) before it ends
            local pend = 0
            if st.pending then local okP, v = pcall(st.pending, st); pend = okP and tonumber(v) or 0 end
            local q = clamp(math.floor(st.q - pend + 0.5), 0, 100)
            self:gauge(ix, by, iw, T("IGUI_HCFC_I_Quality"), q, 100, nil, nil, T("IGUI_HCFC_UI_QualityValue", tostring(q), T("IGUI_HCFC_Grade_" .. M.grade(q))), q >= 75 and C.good or (q >= 60 and C.warn or C.bad))
        else
            self:readout(ix, by, iw, T("IGUI_HCFC_I_Quality"), T("IGUI_HCFC_UI_Hidden"))
        end
        local py = by + 36
        self:Tx(T("IGUI_HCFC_I_Major"), ix, py, C.dim)
        local px = ix + iw
        for i = G.maxMajor(), 1, -1 do
            px = px - 16
            local on = i <= st.majors
            self:drawRect(px, py + 1, 12, 12, on and 1 or 0.3, (on and C.bad or C.steel)[1], (on and C.bad or C.steel)[2], (on and C.bad or C.steel)[3])
            if on then self:drawText("X", px + 2, py, C.bg[1], C.bg[2], C.bg[3], 1, UIFont.Small) end
        end
        self:readout(ix, py + 20, iw, T("IGUI_HCFC_I_Minor"), tostring(st.minors), st.minors > 0 and C.warn or C.text)
        self:readout(ix, py + 38, iw, T("IGUI_HCFC_I_Assist"), T("IGUI_HCFC_UI_Percent", tostring(math.floor(self.assist * 100 + 0.5))))
        self:readout(ix, py + 56, iw, T("IGUI_HCFC_I_Time"), string.format("%d:%02d", math.floor(st.time / 60), math.floor(st.time % 60)))
    end
end

function G:drawBottom(st)
    local C = M.C
    local y = self.btY
    self:drawRect(12, y, self.width - 24, 44, 1, C.surface[1], C.surface[2], C.surface[3])
    self:drawRectBorder(12, y, self.width - 24, 44, 1, C.steel[1], C.steel[2], C.steel[3])
    local tx = 20
    if st then
        local tex = toolTex(st.tool)
        if tex then self:drawTextureScaled(tex, tx, y + 6, 32, 32, 1, 1, 1, 1); tx = tx + 38 end
        if st.toolKey then
            self:drawText(T("IGUI_HCFC_Tool_" .. st.toolKey), tx, y + 4, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
        end
        local hint = T("IGUI_HCFC_H_" .. tostring(st.hint or st.id))
        self:drawText(hint, tx, y + 22, C.text[1], C.text[2], C.text[3], 1, UIFont.Small)
    end
    if not self.screen then self:button("cancel", self.width - 24 - 120, y + 8, 112, 28, T("IGUI_HCFC_Cancel"), true, "danger") end
end

-- ------------------------------------------------------------ tutorial (ghost cursor)
function G:drawTutorial(st)
    local C = M.C
    local W, Hh = self.wsW, self.wsH
    self:R(0, 0, W, Hh, C.bg, 0.55)
    local demo = st.demo
    local period = demo[#demo][1] + 0.8
    local tt = self.tut.t % period
    local x, y, down = demo[1][2], demo[1][3], demo[1][4]
    for i = 1, #demo - 1 do
        local a, b = demo[i], demo[i + 1]
        if tt >= a[1] and tt <= b[1] then
            local f = (tt - a[1]) / math.max(0.001, b[1] - a[1])
            x, y, down = M.lerp(a[2], b[2], f), M.lerp(a[3], b[3], f), a[4]
            break
        elseif tt > b[1] then
            x, y, down = b[2], b[3], b[4]
        end
    end
    local px, py = x * W, y * Hh
    if down then self:Ring(px, py, 14 + math.sin(self.tut.t * 8) * 3, C.hi, 0.9) end
    self:Img("cursor", px - 3, py - 2, 28, 28, C.white, 1)
    local bw = math.min(W - 40, 460)
    local bx = (W - bw) / 2
    self:R(bx, 16, bw, 96, C.panel, 0.95)
    self:Bd(bx, 16, bw, 96, C.hi, 1)
    self:TxC(T("IGUI_HCFC_UI_TutTitle", T("IGUI_HCFC_S_" .. tostring(st.id))), W / 2, 22, C.hi, UIFont.Medium)
    self:wrap(T("IGUI_HCFC_T_" .. tostring(st.id)), bx + 12, 46, bw - 24, C.text)
    self:TxC(T("IGUI_HCFC_UI_TutStart"), W / 2, 92, C.warn)
end
function G:endTutorial()
    local st = self.st
    if st then M.prefs.tut[st.id] = true; M.savePrefs() end
    self.tut = nil
    self.last = now()
end

-- ------------------------------------------------------------ settings (accessibility)
function G:drawSettings()
    local C = M.C
    local x, y, w, h = self.pnX, self.pnY, self.pnW, 232
    self:drawRect(x, y, w, h, 0.98, C.surface[1], C.surface[2], C.surface[3])
    self:drawRectBorder(x, y, w, h, 1, C.hi[1], C.hi[2], C.hi[3])
    local ix, iw = x + 10, w - 20
    self:Tx(T("IGUI_HCFC_UI_Settings"), ix, y + 8, C.hi, UIFont.Medium)
    local yy = y + 36
    self:button("set_cb", ix, yy, iw, 26, T("IGUI_HCFC_UI_Colorblind", T(M.prefs.cb and "IGUI_HCFC_UI_On" or "IGUI_HCFC_UI_Off")), true)
    yy = yy + 32
    self:button("set_calm", ix, yy, iw, 26, T("IGUI_HCFC_UI_Calm", T(M.prefs.calm and "IGUI_HCFC_UI_On" or "IGUI_HCFC_UI_Off")), true)
    yy = yy + 32
    local soundOn = H.mgOpt("MinigameSound", true)
    self:Tx(soundOn and T("IGUI_HCFC_UI_Volume", tostring(M.prefs.vol)) or T("IGUI_HCFC_UI_SoundOff"), ix, yy + 5, C.text)
    self:button("vol_dn", ix + iw - 62, yy, 28, 26, "-", soundOn)
    self:button("vol_up", ix + iw - 28, yy, 28, 26, "+", soundOn)
    yy = yy + 32
    self:button("set_tut", ix, yy, iw, 26, T("IGUI_HCFC_UI_ResetTut"), true)
    yy = yy + 40
    self:button("set_close", ix, yy, iw, 26, T("IGUI_HCFC_UI_Close"), true, "primary")
end

-- ------------------------------------------------------------ completion screen
function G:drawScreen()
    local C = M.C
    local x, y = self.wsX + 40, self.wsY + 20
    local w, h = self.width - 104, self.wsH - 40
    self:drawRect(x, y, w, h, 0.97, C.panel[1], C.panel[2], C.panel[3])
    local passed = self.screen == "passed"
    local col = passed and C.good or C.bad
    self:drawRectBorder(x, y, w, h, 1, col[1], col[2], col[3])
    self.ox, self.oy = x, y
    self:TxC(T(passed and (self.opts.practice and "IGUI_HCFC_UI_PracticeDone" or "IGUI_HCFC_UI_Passed") or "IGUI_HCFC_UI_Failed"), w / 2, 14, col, UIFont.Large)
    local yy = 52
    if passed then
        local q = self:quality()
        if H.mgOpt("MinigameQualityDisplay", true) then
            self:TxC(T("IGUI_HCFC_UI_QualityLine", tostring(q), T("IGUI_HCFC_Grade_" .. M.grade(q))), w / 2, yy, C.text, UIFont.Medium)
            yy = yy + 30
        end
        for _, r in ipairs(self.results) do
            if yy > h - 110 then break end
            local name = T("IGUI_HCFC_Job_" .. r.job) .. " - " .. T("IGUI_HCFC_S_" .. r.id)
            self:Tx(name, 24, yy, C.text)
            if H.mgOpt("MinigameQualityDisplay", true) then
                self:TxR(T("IGUI_HCFC_UI_QualityValue", tostring(r.q), T("IGUI_HCFC_Grade_" .. M.grade(r.q))), w - 24, yy, r.q >= 75 and C.good or (r.q >= 60 and C.warn or C.bad))
            end
            yy = yy + 17
            local shown = 0
            for key, n in pairs(r.notes) do
                if shown >= 2 then break end
                self:Tx("- " .. T("IGUI_HCFC_E_" .. key) .. (n > 1 and (" x" .. n) or ""), 40, yy, C.dim)
                yy = yy + 15
                shown = shown + 1
            end
        end
        self:wrap(T(self.opts.practice and "IGUI_HCFC_UI_PracticeNote" or "IGUI_HCFC_UI_CraftNext"), 24, h - 92, w - 48, C.warn)
        self:button("continue", w / 2 - 90, h - 44, 180, 30, T(self.opts.practice and "IGUI_HCFC_UI_Close" or "IGUI_HCFC_UI_Continue"), true, "primary")
    else
        self:wrap(T("IGUI_HCFC_UI_FailReason", T("IGUI_HCFC_E_" .. tostring(self.failKey))), 24, yy, w - 48, C.text)
        self:wrap(T("IGUI_HCFC_UI_NothingUsed"), 24, yy + 40, w - 48, C.dim)
        self:button("retry", w / 2 - 190, h - 44, 180, 30, T("IGUI_HCFC_UI_Retry"), true, "primary")
        self:button("close", w / 2 + 10, h - 44, 180, 30, T("IGUI_HCFC_UI_Close"), true)
    end
    self.ox, self.oy = 0, 0
end

-- ------------------------------------------------------------ input
local function hitAt(self, x, y)
    for i = self.hitN, 1, -1 do
        local e = self.hits[i]
        if x >= e.x and x <= e.x + e.w and y >= e.y and y <= e.y + e.h then return e.id end
    end
    return nil
end

function G:onButton(id)
    M.play("Click")
    if id == "cancel" then H.log("minigame cancelled by the player"); return self:finish(false) end
    if id == "settings" then self.showSettings = not self.showSettings; return end
    if id == "set_close" then self.showSettings = false; self.last = now(); return end
    if id == "set_cb" then M.prefs.cb = not M.prefs.cb; M.savePrefs(); return end
    if id == "set_calm" then M.prefs.calm = not M.prefs.calm; M.savePrefs(); return end
    if id == "vol_dn" then M.prefs.vol = clamp(M.prefs.vol - 25, 0, 100); M.savePrefs(); return end
    if id == "vol_up" then M.prefs.vol = clamp(M.prefs.vol + 25, 0, 100); M.savePrefs(); return end
    if id == "set_tut" then M.prefs.tut = {}; M.savePrefs(); self:flash(T("IGUI_HCFC_UI_TutReset"), M.C.hi); return end
    if id == "replay" then if self.st and self.st.demo then self.tut = { t = 0 } end; return end
    if id == "continue" then return self:finish(true) end
    if id == "retry" then return self:restart() end
    if id == "close" then return self:finish(false) end
    if id:sub(1, 2) == "s:" and self.st and self.st.button and not self.screen then
        self.st:button(self, id:sub(3))
    end
end

function G:onMouseDown(x, y)
    if self.closed then return true end
    local id = hitAt(self, x, y)
    if id then self:onButton(id); return true end
    if self.showSettings or self.screen then return true end
    if self.tut then
        if x >= self.wsX and x <= self.wsX + self.wsW and y >= self.wsY and y <= self.wsY + self.wsH then self:endTutorial() end
        return true
    end
    if y < self.hdrH then return ISPanel.onMouseDown(self, x, y) end
    local st = self.st
    if st and x >= self.wsX and x <= self.wsX + self.wsW and y >= self.wsY and y <= self.wsY + self.wsH then
        self.held = true
        if st.down then st:down(self, x - self.wsX, y - self.wsY, 0) end
    end
    return true
end
function G:onRightMouseDown(x, y)
    local st = self.st
    if st and st.down and not self.screen and not self.tut and not self.showSettings
        and x >= self.wsX and x <= self.wsX + self.wsW and y >= self.wsY and y <= self.wsY + self.wsH then
        st:down(self, x - self.wsX, y - self.wsY, 1)
    end
    return true
end
local function release(self, x, y)
    local was = self.held
    self.held = false
    local st = self.st
    if was and st and st.up and not self.screen then st:up(self, x - self.wsX, y - self.wsY) end
end
function G:onMouseUp(x, y)
    release(self, x, y)
    return ISPanel.onMouseUp(self, x, y)
end
-- the mouse let go outside the window: the stage still gets its release
function G:onMouseUpOutside(x, y)
    release(self, x, y)
    if ISPanel.onMouseUpOutside then return ISPanel.onMouseUpOutside(self, x, y) end
end
function G:onMouseWheel(del)
    local st = self.st
    if st and st.wheel and not self.screen and not self.tut then st:wheel(self, del) end
    return true
end
function G:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_R end
function G:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then
        if self.screen == "passed" then return self:finish(true) end
        if self.showSettings then self.showSettings = false; return end
        if self.tut then return self:endTutorial() end
        return self:finish(false)
    end
    if key == Keyboard.KEY_R and self.st and self.st.key and not self.screen then self.st:key(self, "rotate") end
end

-- ------------------------------------------------------------ open / close
function G:finish(ok)
    if self.closed then return end
    self.closed = true
    local passed = ok == true and self.screen == "passed"
    if self.st and self.st.dispose then pcall(self.st.dispose, self.st, self) end
    if not passed and self.sid and self.screen == nil then H.sessionEnd(self.player, self.sid, false, 0) end
    H.log("minigame window closed (%s)", passed and "passed" or "not passed")
    self:setVisible(false)
    self:removeFromUIManager()
    G.instance = nil
    if self.onDone then
        local okCall, err = pcall(self.onDone, passed, self.sid, self:quality())
        if not okCall then H.log("minigame onDone error: %s", tostring(err)) end
    end
end

function G.play(player, jobs, tier, title, onDone, opts)
    if G.instance then G.instance:finish(false) end
    local g = G:new(player, jobs, tier, title, onDone, opts)
    g:initialise()
    g:addToUIManager()
    g:setWantKeyEvents(true)
    g:bringToTop()
    G.instance = g
    H.log("minigames start: %s (tier %d)%s", table.concat(jobs, "+"), g.tier, (opts and opts.practice) and " practice" or "")
    return g
end

return G
