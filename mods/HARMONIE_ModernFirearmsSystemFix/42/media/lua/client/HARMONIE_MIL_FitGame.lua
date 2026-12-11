--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0 -- the workout panel and its
    minigames (owner's design, sections 7, 8 and 10). No time limit and no
    rep limit: the player plays until Finish; Rest pauses (nothing is sent).

      reps    F03 Range of Motion + F04 Tempo: drag the marker down the track
              and back up following the ghost (tempo Slow / Normal /
              Explosive). A rep = down past half the track and back to the
              top; quality = depth reached (a partial rep counts by its
              depth) x how closely it followed the ghost.
      hold    F02 Engagement + F06 Static Hold: keep the dot inside the ring
              with the mouse while it drifts (more with tired muscles); XP per
              second actually held, sent every 2 s.
      selfres section 10: two force bars -- the working side (hold the left
              mouse button) and the resisting side (hold Space or the right
              mouse button); a rep fills while both sit in their zones (lift:
              work high / resist mid, then lower: work mid / resist high).
      F05 Form Maintenance (all three, sandbox PostureDriftEnabled): the form
              dot drifts off the centre line -- faster with the exercise's
              tired muscles, never at random -- drag it back; the form share
              lowers the posture quality the server uses.

    Panel: exercise, ACTIVE / RESTING, REPS (or held seconds), FORM, ELAPSED,
    the muscles this rep feeds (+XP per rep, or "cooldown 6h 21m" / "full"),
    endurance, Saturated notes, buttons Continue / Rest / Adjust posture /
    Finish.
]]--

require "ISUI/ISPanel"
require "HARMONIE_MIL_FitData"

local F = HMLFit
HMLFitGame = ISPanel:derive("HMLFitGame")
local G = HMLFitGame
G.W, G.H = 560, 520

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
local function inside(r, x, y) return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end

G.TEMPO = { slow = { 3.0, 2.0 }, normal = { 1.6, 1.0 }, explosive = { 1.6, 0.5 } }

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
    o.paused = false
    o.tempo = "normal"
    o.buttons = {}
    o:resetGame()
    return o
end

function G:resetGame()
    self.lastMs = nowMs()
    self.elapsed = 0
    -- reps
    self.pos, self.inRep, self.maxDepth, self.errSum, self.errN, self.repT = 0, false, 0, 0, 0, 0
    -- hold
    self.dotX, self.dotY, self.holdAcc, self.holdQ, self.holdN, self.held = 0, 0, 0, 0, 0, 0
    -- selfres
    self.effort, self.resist, self.phase, self.phaseFill, self.zoneT, self.repTime = 0, 0, 1, 0, 0, 0
    -- form
    self.form, self.formOff = 1, 0
    self.dragging = nil
end

-- the session's exercise, or nil
function G:exercise()
    local ses = HMLFitClient and HMLFitClient.session
    return ses and F.EXERCISE[ses.ex] or nil, ses
end

-- how fast the form drifts: the fatigue of the muscles this exercise works (0..1)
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

-- ----------------------------------------------------------------- update (game logic)
function G:update()
    ISPanel.update(self)
    local e, ses = self:exercise()
    if not ses then self:close(); return end
    local t = nowMs()
    local dt = math.min(0.25, (t - self.lastMs) / 1000)
    self.lastMs = t
    if self.paused then return end
    self.elapsed = self.elapsed + dt
    local mx, my = self:getMouseX(), self:getMouseY()
    local down = isMouseButtonDown and isMouseButtonDown(0)
    local fat = self:fatigue(e)
    -- F05: the form drifts with fatigue
    if F.on("PostureDriftEnabled") then
        if self.dragging == "form" and down then
            local r = self.formRect
            if r then self.formOff = clamp((mx - (r.x + r.w / 2)) / (r.w / 2), -1, 1) end
        else
            if self.dragging == "form" then self.dragging = nil end
            local dir = (e.index % 2 == 0) and 1 or -1
            self.formOff = clamp(self.formOff + dir * (0.03 + 0.20 * fat) * dt, -1, 1)
        end
        self.form = 1 - 0.8 * math.abs(self.formOff)
    else
        self.form = 1
    end
    if e.kind == "reps" then self:updateReps(dt, mx, my, down)
    elseif e.kind == "hold" then self:updateHold(dt, mx, my, fat)
    else self:updateSelfres(dt, down) end
end

function G:updateReps(dt, mx, my, down)
    local r = self.trackRect
    if r and self.dragging == "track" and down then
        self.pos = clamp((my - r.y) / r.h, 0, 1)
    elseif not down and self.dragging == "track" then
        self.dragging = nil
    end
    local tm = G.TEMPO[self.tempo] or G.TEMPO.normal
    if not self.inRep and self.pos > 0.1 then
        self.inRep, self.maxDepth, self.errSum, self.errN, self.repT = true, 0, 0, 0, 0
    end
    if self.inRep then
        self.repT = self.repT + dt
        self.maxDepth = math.max(self.maxDepth, self.pos)
        local ghost
        if self.repT <= tm[1] then ghost = self.repT / tm[1] else ghost = math.max(0, 1 - (self.repT - tm[1]) / tm[2]) end
        self.ghost = ghost
        self.errSum, self.errN = self.errSum + math.abs(self.pos - ghost), self.errN + 1
        if self.pos < 0.08 and self.maxDepth >= 0.5 then
            local rom = math.min(1, self.maxDepth / 0.9)
            local tempo = 1 - clamp((self.errSum / math.max(1, self.errN)) / 0.35, 0, 1)
            local mq = 0.5 * rom + 0.5 * tempo
            self.lastRep = { rom = rom, tempo = tempo, mq = mq }
            HMLFitClient.rep({ mq = mq, rq = 1, form = self.form })
            self.inRep, self.ghost = false, nil
        elseif self.pos < 0.08 and self.repT > 1 then
            self.inRep, self.ghost = false, nil   -- too shallow: not a rep
        end
    end
end

function G:updateHold(dt, mx, my, fat)
    local r = self.holdRect
    if not r then return end
    local t = self.elapsed
    local amp = 0.25 + 0.9 * fat
    local driftX = (math.sin(t * 0.9) + 0.6 * math.sin(t * 2.3 + 1.1)) * amp
    local driftY = (math.cos(t * 0.7) + 0.6 * math.sin(t * 1.9 + 0.4)) * amp
    local cx, cy = r.x + r.w / 2, r.y + r.h / 2
    local px, py = clamp((mx - cx) / (r.w / 2), -1.5, 1.5), clamp((my - cy) / (r.h / 2), -1.5, 1.5)
    -- the mouse pushes against the drift: dot = drift - mouse offset
    self.dotX, self.dotY = clamp(driftX - px, -1.5, 1.5), clamp(driftY - py, -1.5, 1.5)
    local d = math.sqrt(self.dotX * self.dotX + self.dotY * self.dotY)
    local q = 1 - clamp((d - 0.25) / 0.75, 0, 1)
    self.holdAcc, self.holdQ, self.holdN = self.holdAcc + dt, self.holdQ + q, self.holdN + 1
    self.held = self.held + dt * q
    self.nowQ = q
    if self.holdAcc >= 2 then
        HMLFitClient.hold(self.holdAcc, self.holdQ / math.max(1, self.holdN), self.form)
        self.holdAcc, self.holdQ, self.holdN = 0, 0, 0
    end
end

G.ZONES = { { work = { 0.65, 0.85 }, resist = { 0.35, 0.55 } }, { work = { 0.35, 0.55 }, resist = { 0.60, 0.80 } } }
G.PHASE_SEC = 1.2
function G:updateSelfres(dt, down)
    local resistDown = (isKeyDown and Keyboard and isKeyDown(Keyboard.KEY_SPACE)) or (isMouseButtonDown and isMouseButtonDown(1))
    local overButtons = self.overButton
    local work = down and not overButtons and not self.dragging
    self.effort = clamp(self.effort + (work and 0.8 or -0.6) * dt, 0, 1)
    self.resist = clamp(self.resist + (resistDown and 0.8 or -0.6) * dt, 0, 1)
    local z = G.ZONES[self.phase]
    local inW = self.effort >= z.work[1] and self.effort <= z.work[2]
    local inR = self.resist >= z.resist[1] and self.resist <= z.resist[2]
    self.repTime = self.repTime + dt
    if inW and inR then
        self.phaseFill = self.phaseFill + dt / G.PHASE_SEC
        self.zoneT = self.zoneT + dt
    end
    if self.phaseFill >= 1 then
        self.phaseFill = 0
        if self.phase == 1 then
            self.phase = 2
        else
            self.phase = 1
            local rq = clamp(self.zoneT / math.max(0.01, self.repTime), 0, 1)
            local mq = self.repTime <= 4 and 1 or clamp(1 - (self.repTime - 4) / 12, 0.5, 1)
            self.lastRep = { rq = rq, mq = mq }
            HMLFitClient.rep({ mq = mq, rq = rq, form = self.form })
            self.zoneT, self.repTime = 0, 0
        end
    end
end

-- ----------------------------------------------------------------- drawing
function G:text(s, x, y, col, font, a)
    font = font or UIFont.Small
    self:drawText(s, x + 1, y + 1, 0, 0, 0, 0.8 * (a or 1), font)
    self:drawText(s, x, y, col[1], col[2], col[3], a or 1, font)
end
function G:button(id, label, x, y, w, h, enabled, fn)
    local c = C()
    local mx, my = self:getMouseX(), self:getMouseY()
    local r = { x = x, y = y, w = w, h = h }
    local over = inside(r, mx, my)
    if over then self.overButton = true end
    self:drawRect(x, y, w, h, enabled and (over and 0.98 or 0.85) or 0.4, c.accentDark[1], c.accentDark[2], c.accentDark[3])
    self:drawRectBorder(x, y, w, h, enabled and 1 or 0.4, c.border[1], c.border[2], c.border[3])
    local f = UIFont.Small
    self:text(label, x + math.floor((w - tw(f, label)) / 2), y + math.floor((h - fh(f)) / 2), enabled and c.text or c.textDim, f)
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
    self:drawRect(0, 0, self.width, self.height, 0.96, c.background[1], c.background[2], c.background[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, c.border[1], c.border[2], c.border[3])
end

function G:render()
    local c = C()
    local e, ses = self:exercise()
    if not e then return end
    local sf, mf = UIFont.Small, UIFont.Medium
    local x, y, w = 12, 10, self.width - 24
    self:text(T("IGUI_MIL_Fit_PanelTitle"), x, y, c.accent, mf)
    if ses.debug then
        local tag = T("IGUI_MIL_Fit_DebugTag")
        self:text(tag, x + w - tw(sf, tag), y + fh(mf) + 2, c.warn, sf)
    end
    self:text(HMLFitClient.exerciseName(e.id), x, y + fh(mf) + 2, c.text, sf)
    local st = self.paused and T("IGUI_MIL_Fit_Resting") or T("IGUI_MIL_Fit_Active")
    self:text(st, x + w - tw(sf, st), y, self.paused and c.warn or c.good, sf)
    y = y + fh(mf) + fh(sf) + 10
    -- REPS / FORM / ELAPSED
    local boxes = {
        { T(e.kind == "hold" and "IGUI_MIL_Fit_Held" or "IGUI_MIL_Fit_Reps"), e.kind == "hold" and tostring(math.floor(self.held)) .. " s" or tostring(ses.reps) },
        { T("IGUI_MIL_Fit_Form"), tostring(math.floor((ses.pq or 1) * self.form * 100 + 0.5)) .. "%" },
        { T("IGUI_MIL_Fit_Elapsed"), string.format("%02d:%02d", math.floor(self.elapsed / 60), math.floor(self.elapsed) % 60) },
    }
    local bw = math.floor((w - 16) / 3)
    for i, b in ipairs(boxes) do
        local bx = x + (i - 1) * (bw + 8)
        self:drawRect(bx, y, bw, 46, 0.9, c.card[1], c.card[2], c.card[3])
        self:drawRectBorder(bx, y, bw, 46, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
        self:text(b[1], bx + 8, y + 4, c.textDim, sf)
        self:text(b[2], bx + 8, y + 4 + fh(sf), c.text, mf)
    end
    y = y + 54
    -- the minigame area (left) and the muscles (right)
    local gw, gh = 250, 230
    self:drawRect(x, y, gw, gh, 0.9, c.panel[1], c.panel[2], c.panel[3])
    self:drawRectBorder(x, y, gw, gh, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    if e.kind == "reps" then self:drawReps(x, y, gw, gh)
    elseif e.kind == "hold" then self:drawHold(x, y, gw, gh)
    else self:drawSelfres(x, y, gw, gh) end
    self:drawMuscles(x + gw + 10, y, w - gw - 10, gh, e)
    y = y + gh + 8
    -- F05 form bar
    if F.on("PostureDriftEnabled") then
        local r = { x = x, y = y, w = gw, h = 18 }
        self.formRect = r
        self:drawRect(r.x, r.y, r.w, r.h, 0.9, c.card[1], c.card[2], c.card[3])
        self:drawRect(r.x + r.w / 2 - 20, r.y, 40, r.h, 0.35, c.good[1], c.good[2], c.good[3])
        local dx = r.x + r.w / 2 + self.formOff * (r.w / 2 - 6)
        self:drawRect(dx - 6, r.y + 2, 12, r.h - 4, 1, c.warn[1], c.warn[2], c.warn[3])
        self:text(T("IGUI_MIL_Fit_FormBar"), r.x + gw + 10, r.y + 1, c.textDim, sf)
        y = y + 26
    end
    -- endurance
    local en = ses.last and tonumber(ses.last.en)
    if not en then
        local st2 = CharacterStat and CharacterStat.ENDURANCE
        local ok, v = pcall(function() return self.player:getStats():get(st2) end)
        en = ok and tonumber(v) or nil
    end
    self:text(T("IGUI_MIL_Fit_Endurance") .. ": " .. (en and (tostring(math.floor(en * 100 + 0.5)) .. "%") or "?"), x, y, c.text, sf)
    self:drawRect(x + 130, y + 3, w - 130, 10, 0.9, c.card[1], c.card[2], c.card[3])
    if en then self:drawRect(x + 131, y + 4, (w - 132) * clamp(en, 0, 1), 8, 0.95, c.good[1], c.good[2], c.good[3]) end
    y = y + fh(sf) + 8
    -- Strength / Fitness XP of this workout against the game's push-ups in the same time
    if (ses.van or 0) > 0 then
        local line = T("IGUI_MIL_Fit_Gained", string.format("%.0f", ses.str or 0), string.format("%.0f", ses.fit or 0), string.format("%.0f", ses.van or 0))
        local better = (ses.str or 0) + (ses.fit or 0) >= (ses.van or 0)
        self:text(line, x, y, better and c.good or c.warn, sf)
        y = y + fh(sf) + 6
    end
    -- the game's stiffness: when the aches start and where
    local last = ses.last
    if last and tonumber(last.stiffH) and tonumber(last.stiffInc) and tonumber(last.stiffInc) > 0 then
        local names = {}
        for a in tostring(last.stiffAreas or ""):gmatch("[^,]+") do names[#names + 1] = T("IGUI_MIL_Fit_Area_" .. a) end
        local h, ache = tonumber(last.stiffH), string.format("%.1f", tonumber(last.stiffInc) / 6)
        local line = h > 0 and T("IGUI_MIL_Fit_StiffIn", string.format("%.1f", h), table.concat(names, ", "), ache)
            or T("IGUI_MIL_Fit_StiffNow", table.concat(names, ", "), ache)
        self:text(line, x, y, c.textDim, sf)
        y = y + fh(sf) + 6
    end
    -- notes (saturated)
    for i, n in ipairs(ses.notes or {}) do
        if i > 2 or nowMs() - n.at > 12000 then break end
        self:text(n.text, x, y, c.warn, sf)
        y = y + fh(sf) + 2
    end
    -- buttons
    local by = self.height - 38
    local bw2 = math.floor((w - 24) / 4)
    self:button("go", T("IGUI_MIL_Fit_Continue"), x, by, bw2, 28, self.paused, function() self.paused = false; self.lastMs = nowMs() end)
    self:button("rest", T("IGUI_MIL_Fit_Rest"), x + bw2 + 8, by, bw2, 28, not self.paused, function() self.paused = true end)
    self:button("adjust", T("IGUI_MIL_Fit_Adjust"), x + (bw2 + 8) * 2, by, bw2, 28, true, function()
        self.paused = true
        if HMLWorkbench and HMLWorkbench.open then
            HMLWorkbench.open(self.player)
            local win = HMLWorkbench.instance
            if win and win.setTab then win:setTab("posture") end
        end
    end)
    self:button("finish", T("IGUI_MIL_Fit_Finish"), x + (bw2 + 8) * 3, by, bw2, 28, true, function() HMLFitClient.stop(self.player, "finish") end)
end

function G:drawReps(x, y, w, h)
    local c = C()
    local r = { x = x + 30, y = y + 16, w = 40, h = h - 32 }
    self.trackRect = r
    self:drawRect(r.x, r.y, r.w, r.h, 0.9, c.card[1], c.card[2], c.card[3])
    self:drawRect(r.x, r.y, r.w, r.h * 0.08, 0.4, c.good[1], c.good[2], c.good[3])
    self:drawRect(r.x, r.y + r.h * 0.9, r.w, r.h * 0.1, 0.4, c.accent[1], c.accent[2], c.accent[3])
    if self.ghost then
        local gy = r.y + r.h * self.ghost
        self:drawRect(r.x - 6, gy - 2, r.w + 12, 4, 0.6, c.textDim[1], c.textDim[2], c.textDim[3])
    end
    local hy = r.y + r.h * self.pos
    self:drawRect(r.x - 4, hy - 7, r.w + 8, 14, 1, c.good[1], c.good[2], c.good[3])
    local tx = r.x + r.w + 16
    local sf = UIFont.Small
    self:text(T("IGUI_MIL_Fit_RepsHelp"), tx, y + 12, c.textDim, sf)
    local ty = y + 16 + fh(sf) * 2
    for _, id in ipairs({ "slow", "normal", "explosive" }) do
        local mine = id
        self:button("t" .. id, T("IGUI_MIL_Fit_Tempo_" .. id), tx, ty, w - (tx - x) - 10, 24, self.tempo ~= id, function() self.tempo = mine end)
        ty = ty + 30
    end
    if self.lastRep then
        self:text(T("IGUI_MIL_Fit_LastRep", tostring(math.floor((self.lastRep.rom or 1) * 100)), tostring(math.floor((self.lastRep.tempo or 1) * 100))), tx, ty + 4, c.text, sf)
    end
end

function G:drawHold(x, y, w, h)
    local c = C()
    local size = math.min(w, h) - 30
    local r = { x = x + math.floor((w - size) / 2), y = y + 10, w = size, h = size }
    self.holdRect = r
    local cx, cy = r.x + r.w / 2, r.y + r.h / 2
    -- the ring
    for i = 0, 35 do
        local a = i / 36 * math.pi * 2
        self:drawRect(cx + math.cos(a) * (r.w / 2) * 0.25 - 1, cy + math.sin(a) * (r.h / 2) * 0.25 - 1, 3, 3, 0.9, c.good[1], c.good[2], c.good[3])
        self:drawRect(cx + math.cos(a) * (r.w / 2) * 0.95 - 1, cy + math.sin(a) * (r.h / 2) * 0.95 - 1, 2, 2, 0.5, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    end
    local dx, dy = cx + self.dotX * (r.w / 2) / 1.5, cy + self.dotY * (r.h / 2) / 1.5
    local q = self.nowQ or 1
    local col = q > 0.8 and c.good or (q > 0.4 and c.warn or c.bad)
    self:drawRect(dx - 6, dy - 6, 12, 12, 1, col[1], col[2], col[3])
    self:text(T("IGUI_MIL_Fit_HoldHelp"), x + 8, y + h - fh(UIFont.Small) - 4, c.textDim, UIFont.Small)
end

function G:drawSelfres(x, y, w, h)
    local c = C()
    local sf = UIFont.Small
    local z = G.ZONES[self.phase]
    local function bar(bx, label, v, zone)
        local by, bh = y + 26, h - 70
        self:drawRect(bx, by, 40, bh, 0.9, c.card[1], c.card[2], c.card[3])
        self:drawRect(bx, by + bh * (1 - zone[2]), 40, bh * (zone[2] - zone[1]), 0.4, c.good[1], c.good[2], c.good[3])
        self:drawRect(bx + 4, by + bh * (1 - v), 32, bh * v, 0.9, c.accent[1], c.accent[2], c.accent[3])
        self:text(label, bx - 6, by + bh + 4, c.textDim, sf)
    end
    bar(x + 30, T("IGUI_MIL_Fit_Work"), self.effort, z.work)
    bar(x + 100, T("IGUI_MIL_Fit_Resist"), self.resist, z.resist)
    local tx = x + 160
    self:text(T(self.phase == 1 and "IGUI_MIL_Fit_PhaseLift" or "IGUI_MIL_Fit_PhaseLower"), tx, y + 26, c.text, sf)
    self:drawRect(tx, y + 30 + fh(sf), w - (tx - x) - 10, 10, 0.9, c.card[1], c.card[2], c.card[3])
    self:drawRect(tx, y + 30 + fh(sf), (w - (tx - x) - 10) * clamp(self.phaseFill, 0, 1), 10, 0.95, c.good[1], c.good[2], c.good[3])
    if self.lastRep then
        self:text(T("IGUI_MIL_Fit_LastRes", tostring(math.floor((self.lastRep.rq or 1) * 100))), tx, y + 50 + fh(sf), c.text, sf)
    end
    self:text(T("IGUI_MIL_Fit_ResHelp"), x + 8, y + 4, c.textDim, sf)
end

-- the muscles this exercise feeds now: +XP a good rep (with this posture) or why not
function G:drawMuscles(x, y, w, h, e)
    local c = C()
    local sf = UIFont.Small
    local s = HMLFitClient.now()
    local now = HMLFitClient.hours()
    local post = HMLFitClient.postureOf(e.id)
    local act = F.activation(e.id, post)
    local prev = F.preview(s, e.id, post, { pq = F.postureQuality(e.id, post) * self.form, mq = 1, rq = 1 }, now)
    local list = {}
    for id, a in pairs(act) do list[#list + 1] = { id = id, a = a } end
    table.sort(list, function(p, q) if p.a ~= q.a then return p.a > q.a end return p.id < q.id end)
    self:drawRect(x, y, w, h, 0.9, c.card[1], c.card[2], c.card[3])
    self:drawRectBorder(x, y, w, h, 0.8, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    self:text(T("IGUI_MIL_Fit_Primary", list[1] and HMLFitClient.muscleName(list[1].id) or "-"), x + 8, y + 4, c.accent, sf)
    local ly = y + 8 + fh(sf)
    for i, m in ipairs(list) do
        if ly > y + h - fh(sf) - 4 then break end
        local en = s.m[m.id]
        local cooling = en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled")
        local val
        if cooling then val = T("IGUI_MIL_Fit_CooldownLeft", hm(en.cd - now))
        else val = string.format("+%.2f XP", prev.xp[m.id] or 0) end
        local col = cooling and c.textDim or c.text
        self:text(HMLFitClient.muscleName(m.id), x + 8, ly, col, sf)
        self:text(val, x + w - 8 - tw(sf, val), ly, cooling and c.bad or c.good, sf)
        ly = ly + fh(sf) + 1
    end
    self:text(T("IGUI_MIL_Fit_RepTotal", string.format("%.2f", prev.total), string.format("%.2f", prev.lost)), x + 8, y + h - fh(sf) - 4, c.textDim, sf)
end

function G:onMouseDown(x, y)
    for i = #self.buttons, 1, -1 do
        local b = self.buttons[i]
        if inside(b, x, y) then
            local ok, err = pcall(b.fn)
            if not ok then log("button FAILED: %s", tostring(err)) end
            return true
        end
    end
    if self.trackRect and inside({ x = self.trackRect.x - 10, y = self.trackRect.y - 10, w = self.trackRect.w + 20, h = self.trackRect.h + 20 }, x, y) then
        self.dragging = "track"
        return true
    end
    if self.formRect and inside(self.formRect, x, y) then
        self.dragging = "form"
        return true
    end
    if self.holdRect and inside(self.holdRect, x, y) then return true end
    return ISPanel.onMouseDown(self, x, y)
end
function G:onMouseUp(x, y)
    self.dragging = nil
    return ISPanel.onMouseUp(self, x, y)
end
function G:onMouseUpOutside(x, y)
    self.dragging = nil
    return ISPanel.onMouseUpOutside and ISPanel.onMouseUpOutside(self, x, y)
end
-- the minigame needs the mouse: no dragging the panel from the game areas
function G:onMouseMove(dx, dy)
    if self.dragging then return true end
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
