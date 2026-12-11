--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0 -- the window's three new tabs
    (owner's design, sections 5, 6.2, 9 and 14).

      library  every exercise by body area (or the recommended ones: the XP a
               good rep would really give now per endurance, section 14),
               what it trains, what a rep gives now and what is lost to full /
               resting muscles; Posture opens the editor, Start starts.
      posture  F01 Posture Alignment: front and side views with GREEN handles
               (one per control of the exercise, on its own track, so a joint
               only moves the way it can); Posture Quality, an optional target
               muscle with its Target Accuracy, the live activation simulator
               (6.2: each muscle's share and +XP per rep, or its cooldown),
               3 presets, Start / Finish. Changing it during a workout reaches
               the server (HMLFitClient.setPosture).
      muscles  the Muscle Recovery Dashboard: a body map (front / back) coloured
               by status, a status filter, every muscle with its cycle XP / cap,
               cooldown, fatigue and level, the chosen muscle's best exercises,
               and the permanent bonuses (12.1).
]]--

require "HARMONIE_MIL_Fitness"
require "HARMONIE_MIL_FitData"
require "HARMONIE_MIL_FitClient"

local W = HMLWorkbench
local F = HMLFit
local FC = HMLFitClient
local H = W.H
local T, fh, lineH, tw, shadowText, fit, wrap, inside = H.T, H.fh, H.lineH, H.tw, H.shadowText, H.fit, H.wrap, H.inside

local function hm(hours)
    local m = math.max(0, math.floor(hours * 60 + 0.5))
    return string.format("%dh %02dm", math.floor(m / 60), m % 60)
end
W.STATUS_COL = function(st)
    local C = W.C
    if st == "READY" then return C.good end
    if st == "TRAINING" then return { 0.45, 0.70, 1.0 } end
    if st == "NEAR" then return C.warn end
    if st == "SATURATED" then return { 1.0, 0.55, 0.20 } end
    return C.bad
end

-- a small chip; -> width used
function W:chip(x, y, label, active, fn)
    local C = W.C
    local sf = W.small()
    local w = tw(sf, label) + 18
    local h = lineH(sf) + 8
    local mx, my = self:getMouseX(), self:getMouseY()
    local over = inside({ x = x, y = y, w = w, h = h }, mx, my)
    local bg = active and C.accentDark or C.background
    self:drawRect(x, y, w, h, active and 0.98 or (over and 0.9 or 0.75), bg[1], bg[2], bg[3])
    self:drawRectBorder(x, y, w, h, active and 1 or 0.6, (active and C.accent or C.borderDim)[1], (active and C.accent or C.borderDim)[2], (active and C.accent or C.borderDim)[3])
    shadowText(self, label, x + 9, y + 4, active and C.text or C.textDim, 1, sf)
    self.buttons[#self.buttons + 1] = { x = x, y = y, w = w, h = h, fn = fn }
    return w
end

-- the top muscles of an exercise (names), for a row
local function topMuscles(exId, n)
    local a = F.activation(exId, FC.postureOf(exId))
    local list = {}
    for id, v in pairs(a) do list[#list + 1] = { id = id, v = v } end
    table.sort(list, function(p, q) if p.v ~= q.v then return p.v > q.v end return p.id < q.id end)
    local out = {}
    for i = 1, math.min(n, #list) do out[#out + 1] = FC.muscleName(list[i].id) end
    return table.concat(out, ", ")
end

-- ----------------------------------------------------------------- library
function W:renderLibrary(x, y, w, h)
    local C = W.C
    local sf = W.small()
    local s = FC.now()
    local now = FC.hours()
    self.libFilter = self.libFilter or (F.on("MuscleRecommendationEnabled") and "recommended" or "all")
    local cx = x
    local chips = { "all" }
    if F.on("MuscleRecommendationEnabled") then table.insert(chips, 1, "recommended") end
    for _, a in ipairs(F.AREAS) do chips[#chips + 1] = a.id end
    for _, id in ipairs(chips) do
        local mine = id
        cx = cx + self:chip(cx, y, T("IGUI_MIL_Fit_Area_" .. id), self.libFilter == id, function() self.libFilter = mine; self.scroll = 0 end) + 6
    end
    local top = y + lineH(sf) + 16 - self.scroll
    local list = {}
    if self.libFilter == "recommended" then
        for _, r in ipairs(F.recommend(s, now, 10)) do list[#list + 1] = F.EXERCISE[r.id] end
    else
        for _, e in ipairs(F.EXERCISES) do
            if self.libFilter == "all" or e.area == self.libFilter then list[#list + 1] = e end
        end
    end
    local rowH = lineH(sf) * 3 + 10
    local busy = FC.session ~= nil
    local why = FC.blocked(self.player)
    for i, e in ipairs(list) do
        local ry = top + (i - 1) * (rowH + 4)
        local bg = (i % 2 == 0) and C.rowAlt or C.row
        self:drawRect(x, ry, w - 10, rowH, 0.9, bg[1], bg[2], bg[3])
        local active = FC.session and FC.session.ex == e.id
        shadowText(self, fit(FC.exerciseName(e.id) .. "  [" .. T("IGUI_MIL_Fit_Kind_" .. e.kind) .. "]", w - 300, sf), x + 8, ry + 4, active and C.good or C.text, 1, sf)
        shadowText(self, fit(T("IGUI_MIL_Fit_Trains", topMuscles(e.id, 3)), w - 300, sf), x + 8, ry + 4 + lineH(sf), C.textDim, 1, sf)
        local prev = F.preview(s, e.id, FC.postureOf(e.id), { mq = 1, rq = 1 }, now)
        local col = prev.total > 0.01 and C.good or C.bad
        shadowText(self, fit(T("IGUI_MIL_Fit_NowGives", string.format("%.2f", prev.total), string.format("%.2f", prev.lost)), w - 300, sf), x + 8, ry + 4 + lineH(sf) * 2, col, 1, sf)
        local mine = e.id
        self:button(x + w - 280, ry + math.floor((rowH - 28) / 2), 130, 28, T("IGUI_MIL_Fit_PostureBtn"), function()
            FC.selected = mine
            self:setTab("posture")
        end, true)
        self:button(x + w - 142, ry + math.floor((rowH - 28) / 2), 130, 28, T("IGUI_MIL_Fit_Start"), function()
            FC.selected = mine
            local ok, err = FC.start(self.player, mine)
            if not ok and err then pcall(function() self.player:Say(err) end) end
        end, not busy and why == nil, why or (busy and T("IGUI_MIL_Fit_Busy")) or nil)
    end
    self.contentH = lineH(sf) + 16 + #list * (rowH + 4) + 4
end

-- ----------------------------------------------------------------- posture editor
-- where each control's handle runs: view, start (x, y), end (x, y) in 0..1 of the view;
-- `mirror` draws the same handle on the other side too (both hands / feet)
W.HANDLES = {
    HandWidth = { "front", 0.50, 0.50, 0.08, 0.50, true },
    ElbowAlignment = { "front", 0.42, 0.36, 0.18, 0.36, true },
    ArmAngle = { "front", 0.20, 0.55, 0.20, 0.08, false },
    WristTurn = { "front", 0.62, 0.60, 0.90, 0.60, false },
    FootWidth = { "front", 0.50, 0.94, 0.20, 0.94, true },
    TorsoAngle = { "side", 0.30, 0.60, 0.30, 0.15, false },
    HandPosition = { "side", 0.15, 0.55, 0.55, 0.55, false },
    ShoulderAlignment = { "side", 0.30, 0.25, 0.58, 0.25, false },
    HipPosition = { "side", 0.52, 0.72, 0.52, 0.40, false },
    KneeAngle = { "side", 0.70, 0.88, 0.70, 0.58, false },
    FootPosition = { "side", 0.45, 0.96, 0.85, 0.96, false },
    CoreBrace = { "side", 0.94, 0.85, 0.94, 0.15, false },
}

function W:drawFigure(view, bx, by, bw, bh, exId)
    local C = W.C
    local p = FC.postureOf(exId)
    local function pt(rx, ry) return bx + rx * bw, by + ry * bh end
    local function line(x1, y1, x2, y2, col, a)
        local n = math.max(1, math.floor(math.max(math.abs(x2 - x1), math.abs(y2 - y1)) / 3))
        for i = 0, n do
            local t = i / n
            self:drawRect(x1 + (x2 - x1) * t - 2, y1 + (y2 - y1) * t - 2, 4, 4, a or 0.85, col[1], col[2], col[3])
        end
    end
    local body = C.textDim
    if view == "front" then
        local hw = 0.08 + 0.34 * (p.HandWidth or 0.5)
        local fw = 0.06 + 0.24 * (p.FootWidth or 0.5)
        local hx, hy = pt(0.5, 0.10)
        self:drawRect(hx - 9, hy - 9, 18, 18, 0.8, body[1], body[2], body[3])
        local sxL, sy = pt(0.36, 0.22); local sxR = select(1, pt(0.64, 0.22))
        local hipL, hipY = pt(0.43, 0.62); local hipR = select(1, pt(0.57, 0.62))
        line(sxL, sy, sxR, sy, body); line(sxL, sy, hipL, hipY, body); line(sxR, sy, hipR, hipY, body); line(hipL, hipY, hipR, hipY, body)
        local handLx, handY = pt(0.5 - hw, 0.50); local handRx = select(1, pt(0.5 + hw, 0.50))
        local elbL, elbY = pt(0.5 - (0.16 + 0.12 * (p.ElbowAlignment or 0.5)), 0.36); local elbR = select(1, pt(0.5 + (0.16 + 0.12 * (p.ElbowAlignment or 0.5)), 0.36))
        line(sxL, sy, elbL, elbY, body); line(elbL, elbY, handLx, handY, body)
        line(sxR, sy, elbR, elbY, body); line(elbR, elbY, handRx, handY, body)
        local ftL, ftY = pt(0.5 - fw, 0.94); local ftR = select(1, pt(0.5 + fw, 0.94))
        line(hipL, hipY, ftL, ftY, body); line(hipR, hipY, ftR, ftY, body)
    else
        local lean = (p.TorsoAngle or 0.5)
        local hipX, hipY = pt(0.50, 0.40 + 0.30 * (1 - (p.HipPosition or 0.5)))
        local shX, shY = pt(0.50 - 0.25 * lean, 0.22 + 0.10 * (1 - lean))
        local headX, headY = shX - 10 * lean, shY - 22
        self:drawRect(headX - 9, headY - 9, 18, 18, 0.8, body[1], body[2], body[3])
        line(shX, shY, hipX, hipY, body)
        local knee = p.KneeAngle or 0.5
        local kX, kY = pt(0.62 + 0.10 * knee, 0.62 + 0.10 * (1 - knee))
        local fX, fY = pt(0.50 + 0.30 * (p.FootPosition or 0.5), 0.94)
        line(hipX, hipY, kX, kY, body); line(kX, kY, fX, fY, body)
        local hX, hY = pt(0.15 + 0.40 * (p.HandPosition or 0.5), 0.55)
        line(shX, shY, hX, hY, body)
        -- core brace gauge
        local gx, gy1 = pt(0.94, 0.15); local _, gy2 = pt(0.94, 0.85)
        self:drawRect(gx - 3, gy1, 6, gy2 - gy1, 0.5, C.borderDim[1], C.borderDim[2], C.borderDim[3])
    end
end

function W:drawHandles(view, bx, by, bw, bh, exId)
    local C = W.C
    local p = FC.postureOf(exId)
    local mx, my = self:getMouseX(), self:getMouseY()
    local down = isMouseButtonDown and isMouseButtonDown(0)
    for _, c in ipairs(F.controlsOf(exId)) do
        local hdef = W.HANDLES[c.id]
        if hdef and hdef[1] == view then
            local x1, y1, x2, y2 = bx + hdef[2] * bw, by + hdef[3] * bh, bx + hdef[4] * bw, by + hdef[5] * bh
            -- the track and its safe (ideal) part
            local n = 12
            for i = 0, n do
                local t = i / n
                local ok = t >= c.ideal[1] and t <= c.ideal[2]
                local col = ok and C.good or C.borderDim
                self:drawRect(x1 + (x2 - x1) * t - 1, y1 + (y2 - y1) * t - 1, 3, 3, ok and 0.45 or 0.6, col[1], col[2], col[3])
            end
            local v = p[c.id] or 0.5
            local hx, hy = x1 + (x2 - x1) * v, y1 + (y2 - y1) * v
            local r = { x = hx - 9, y = hy - 9, w = 18, h = 18 }
            local over = inside(r, mx, my)
            -- dragging this handle: project the mouse on the track
            if self.dragHandle == c.id and down then
                local dx, dy = x2 - x1, y2 - y1
                local len2 = dx * dx + dy * dy
                if len2 > 0 then
                    local t = ((mx - x1) * dx + (my - y1) * dy) / len2
                    FC.setPosture(exId, c.id, t)
                    v = math.max(0, math.min(1, t))
                    hx, hy = x1 + dx * v, y1 + dy * v
                end
            elseif self.dragHandle == c.id and not down then
                self.dragHandle = nil
            end
            local g = { 0.25, 0.95, 0.40 }
            self:drawRect(hx - 7, hy - 7, 14, 14, 1, g[1], g[2], g[3])
            self:drawRectBorder(hx - 8, hy - 8, 16, 16, over and 1 or 0.6, 1, 1, 1)
            if hdef[6] then
                local mxr = bx + bw - (hx - bx)
                self:drawRect(mxr - 7, hy - 7, 14, 14, 0.85, g[1], g[2], g[3])
            end
            if over then self.hoverTip = { text = T("IGUI_MIL_Ctl_" .. c.id) .. ": " .. T("IGUI_MIL_CtlTip_" .. c.id), x = hx + 12, y = hy + 12 } end
            local id = c.id
            self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function() self.dragHandle = id end }
        end
    end
end

function W:renderPosture(x, y, w, h)
    local C = W.C
    local sf, mf = W.small(), W.medium()
    local exId = FC.selected or "PushUp"
    local e = F.EXERCISE[exId]
    if not e then exId = "PushUp"; e = F.EXERCISE[exId]; FC.selected = exId end
    local s = FC.now()
    local now = FC.hours()
    local post = FC.postureOf(exId)
    local top = y - self.scroll
    -- left: the two views
    local vw = math.floor(w * 0.44)
    local vh = math.floor((vw - 10) / 2 * 1.35)
    local cx, cy, cw = self:drawCard(x, top, vw, vh + W.CARD_T + 40, FC.exerciseName(exId) .. "  [" .. T("IGUI_MIL_Fit_Kind_" .. e.kind) .. "]")
    local half = math.floor((cw - 10) / 2)
    for i, view in ipairs({ "front", "side" }) do
        local bx = cx + (i - 1) * (half + 10)
        self:drawRect(bx, cy, half, vh, 0.9, C.background[1], C.background[2], C.background[3])
        self:drawRectBorder(bx, cy, half, vh, 0.6, C.borderDim[1], C.borderDim[2], C.borderDim[3])
        shadowText(self, T("IGUI_MIL_Fit_View_" .. view), bx + 6, cy + 4, C.textDim, 1, sf)
        self:drawFigure(view, bx, cy + 14, half, vh - 18, exId)
        if F.on("PostureEditorEnabled") then self:drawHandles(view, bx, cy + 14, half, vh - 18, exId) end
    end
    if not F.on("PostureEditorEnabled") then shadowText(self, T("IGUI_MIL_Fit_EditorOff"), cx, cy + vh + 6, C.warn, 1, sf)
    else shadowText(self, fit(T("IGUI_MIL_Fit_DragHelp"), cw, sf), cx, cy + vh + 6, C.textDim, 1, sf) end
    -- presets + start under the views
    local py = top + vh + W.CARD_T + 50
    local pcx, pcy, pcw = self:drawCard(x, py, vw, W.CARD_T + 18 + 32 * 3, T("IGUI_MIL_Fit_Presets"))
    local bw = math.floor((pcw - 16) / 3)
    for slot = 1, 3 do
        local sl = slot
        local has = FC.loadPresets()[exId] and FC.loadPresets()[exId][slot]
        self:button(pcx + (slot - 1) * (bw + 8), pcy, bw, 26, T("IGUI_MIL_Fit_SavePreset", tostring(slot)), function() FC.savePreset(exId, sl) end, F.on("SaveCustomPostures"))
        self:button(pcx + (slot - 1) * (bw + 8), pcy + 32, bw, 26, T("IGUI_MIL_Fit_LoadPreset", tostring(slot)), function() FC.loadPreset(exId, sl) end, has ~= nil)
    end
    self:button(pcx, pcy + 64, bw, 26, T("IGUI_MIL_Fit_ResetPosture"), function()
        for _, c in ipairs(F.controlsOf(exId)) do FC.setPosture(exId, c.id, 0.5) end
    end, true)
    local busy = FC.session ~= nil
    local why = FC.blocked(self.player)
    if busy and FC.session.ex == exId then
        self:button(pcx + bw + 8, pcy + 64, bw * 2 + 8, 26, T("IGUI_MIL_Fit_Finish"), function() FC.stop(self.player, "finish") end, true)
    else
        self:button(pcx + bw + 8, pcy + 64, bw * 2 + 8, 26, T("IGUI_MIL_Fit_Start"), function()
            local ok, err = FC.start(self.player, exId)
            if not ok and err then pcall(function() self.player:Say(err) end) end
        end, not busy and why == nil, why or (busy and T("IGUI_MIL_Fit_Busy")) or nil)
    end
    local leftH = py - top + W.CARD_T + 18 + 32 * 3

    -- right: quality, target, simulator
    local rx, rw = x + vw + 10, w - vw - 20
    local pq = F.postureQuality(exId, post)
    local tgt = FC.target[exId]
    local acc = F.targetAccuracy(exId, post, tgt)
    local qH = W.CARD_T + 18 + lineH(sf) * (3 + #F.controlsOf(exId))
    local qx, qy, qw = self:drawCard(rx, top, rw, qH, T("IGUI_MIL_Fit_Quality"))
    shadowText(self, T("IGUI_MIL_Fit_PostureQuality", tostring(math.floor(pq * 100 + 0.5))), qx, qy, pq >= 0.9 and C.good or (pq >= 0.6 and C.warn or C.bad), 1, sf)
    qy = qy + lineH(sf)
    if F.on("MuscleTargetingEnabled") then
        local tline = tgt and T("IGUI_MIL_Fit_TargetAccuracy", FC.muscleName(tgt), tostring(math.floor((acc or 0) * 100 + 0.5))) or T("IGUI_MIL_Fit_NoTarget")
        shadowText(self, fit(tline, qw, sf), qx, qy, C.text, 1, sf)
    end
    qy = qy + lineH(sf) + 4
    for _, c in ipairs(F.controlsOf(exId)) do
        local v = post[c.id] or 0.5
        local okRange = v >= c.ideal[1] and v <= c.ideal[2]
        shadowText(self, fit(T("IGUI_MIL_Ctl_" .. c.id) .. ": " .. tostring(math.floor(v * 100 + 0.5)) .. " -- " .. T(okRange and "IGUI_MIL_Fit_InRange" or "IGUI_MIL_Fit_OutRange"), qw, sf), qx, qy, okRange and C.textDim or C.warn, 1, sf)
        qy = qy + lineH(sf)
    end
    -- simulator
    local act = F.activation(exId, post)
    local list = {}
    for id, a in pairs(act) do list[#list + 1] = { id = id, a = a } end
    table.sort(list, function(p, q) if p.a ~= q.a then return p.a > q.a end return p.id < q.id end)
    local prev = F.preview(s, exId, post, { pq = pq, mq = 1, rq = 1 }, now)
    local sy = top + qH + 10
    local sH = W.CARD_T + 18 + (lineH(sf) + 4) * (#list + 2)
    local sx, syy, sw = self:drawCard(rx, sy, rw, sH, T("IGUI_MIL_Fit_Simulator"))
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, m in ipairs(list) do
        local en = s.m[m.id]
        local cooling = en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled")
        local isT = tgt == m.id
        local r = { x = sx, y = syy - 2, w = sw, h = lineH(sf) + 2 }
        if inside(r, mx, my) then self:drawRect(r.x, r.y, r.w, r.h, 0.25, C.accent[1], C.accent[2], C.accent[3]) end
        if isT then self:drawRectBorder(r.x, r.y, r.w, r.h, 1, C.accent[1], C.accent[2], C.accent[3]) end
        local name = FC.muscleName(m.id) .. "  " .. tostring(math.floor(m.a * 100 + 0.5)) .. "%"
        local val = cooling and T("IGUI_MIL_Fit_CooldownLeft", hm(en.cd - now)) or string.format("+%.2f XP", prev.xp[m.id] or 0)
        shadowText(self, fit(name, sw - 130, sf), sx + 4, syy, cooling and C.textDim or C.text, 1, sf)
        shadowText(self, val, sx + sw - 6 - tw(sf, val), syy, cooling and C.bad or C.good, 1, sf)
        if F.on("MuscleTargetingEnabled") then
            local id = m.id
            self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function()
                FC.target[exId] = (FC.target[exId] ~= id) and id or nil
                if FC.session and FC.session.ex == exId then FC.sendPostureSoon = getTimestampMs and getTimestampMs() or 0 end
            end }
        end
        syy = syy + lineH(sf) + 4
    end
    syy = syy + 4
    shadowText(self, T("IGUI_MIL_Fit_RepTotal", string.format("%.2f", prev.total), string.format("%.2f", prev.lost)), sx, syy, C.accent, 1, sf)
    local rightH = qH + 10 + sH
    self.contentH = math.max(leftH, rightH) + 6
end

-- ----------------------------------------------------------------- dashboard
-- body map boxes: view, x, y, w, h (0..1, LEFT side; `true` = mirrored on the right too)
W.MAP = {
    M01 = { "f", 0.37, 0.215, 0.12, 0.035, true }, M02 = { "f", 0.37, 0.25, 0.12, 0.045, true }, M03 = { "f", 0.37, 0.295, 0.12, 0.035, true },
    M04 = { "f", 0.31, 0.32, 0.05, 0.06, true }, M05 = { "f", 0.28, 0.19, 0.07, 0.04, true }, M06 = { "f", 0.23, 0.20, 0.05, 0.06, true },
    M15 = { "f", 0.18, 0.27, 0.035, 0.07, true }, M16 = { "f", 0.215, 0.28, 0.035, 0.06, true }, M17 = { "f", 0.19, 0.345, 0.05, 0.03, true },
    M21 = { "f", 0.14, 0.39, 0.05, 0.09, true }, M23 = { "f", 0.44, 0.35, 0.12, 0.05, false }, M24 = { "f", 0.44, 0.41, 0.12, 0.06, false },
    M25 = { "f", 0.37, 0.37, 0.06, 0.08, true }, M26 = { "f", 0.385, 0.455, 0.05, 0.035, true }, M27 = { "f", 0.44, 0.475, 0.12, 0.025, false },
    M30 = { "f", 0.33, 0.50, 0.05, 0.04, true }, M31 = { "f", 0.395, 0.56, 0.045, 0.12, true }, M32 = { "f", 0.34, 0.56, 0.05, 0.13, true },
    M33 = { "f", 0.42, 0.665, 0.045, 0.05, true }, M34 = { "f", 0.39, 0.69, 0.04, 0.03, true }, M37 = { "f", 0.455, 0.55, 0.04, 0.09, true },
    M40 = { "f", 0.36, 0.79, 0.04, 0.12, true },
    M07 = { "b", 0.25, 0.20, 0.06, 0.05, true }, M08 = { "b", 0.38, 0.14, 0.10, 0.04, true }, M09 = { "b", 0.37, 0.20, 0.09, 0.05, true },
    M10 = { "b", 0.40, 0.27, 0.08, 0.05, true }, M11 = { "b", 0.32, 0.30, 0.08, 0.10, true }, M12 = { "b", 0.46, 0.19, 0.035, 0.07, true },
    M13 = { "b", 0.455, 0.34, 0.04, 0.12, true }, M14 = { "b", 0.31, 0.195, 0.05, 0.035, true }, M18 = { "b", 0.18, 0.26, 0.035, 0.08, true },
    M19 = { "b", 0.215, 0.27, 0.035, 0.07, true }, M20 = { "b", 0.20, 0.345, 0.05, 0.03, true }, M22 = { "b", 0.14, 0.39, 0.05, 0.09, true },
    M28 = { "b", 0.37, 0.49, 0.12, 0.08, true }, M29 = { "b", 0.32, 0.465, 0.05, 0.05, true }, M35 = { "b", 0.34, 0.59, 0.055, 0.12, true },
    M36 = { "b", 0.40, 0.59, 0.055, 0.12, true }, M38 = { "b", 0.35, 0.75, 0.07, 0.08, true }, M39 = { "b", 0.36, 0.83, 0.05, 0.06, true },
}

function W:drawBodyMap(bx, by, bw, bh, view, s, now)
    local C = W.C
    local sil = C.borderDim
    -- the silhouette
    local function R(x, y, w, h) self:drawRect(bx + x * bw, by + y * bh, w * bw, h * bh, 0.35, sil[1], sil[2], sil[3]) end
    R(0.44, 0.02, 0.12, 0.09); R(0.33, 0.13, 0.34, 0.40); R(0.12, 0.17, 0.12, 0.33); R(0.76, 0.17, 0.12, 0.33)
    R(0.34, 0.53, 0.14, 0.42); R(0.52, 0.53, 0.14, 0.42)
    local mx, my = self:getMouseX(), self:getMouseY()
    for id, d in pairs(W.MAP) do
        if (d[1] == "f") == (view == "front") then
            local st = F.status(s, id, now)
            if self.mapFilter == nil or self.mapFilter == "all" or self.mapFilter == st then
                local col = W.STATUS_COL(st)
                local boxes = { { d[2], d[3] } }
                if d[6] then boxes[2] = { 1 - d[2] - d[4], d[3] } end
                for _, b in ipairs(boxes) do
                    local r = { x = bx + b[1] * bw, y = by + b[2] * bh, w = math.max(4, d[4] * bw), h = math.max(4, d[5] * bh) }
                    local sel = self.mapSel == id
                    self:drawRect(r.x, r.y, r.w, r.h, sel and 1 or 0.8, col[1], col[2], col[3])
                    if sel then self:drawRectBorder(r.x - 1, r.y - 1, r.w + 2, r.h + 2, 1, 1, 1, 1) end
                    if inside(r, mx, my) then self.hoverTip = { text = FC.muscleName(id) .. " -- " .. T("IGUI_MIL_Fit_Status_" .. st), x = r.x + 10, y = r.y + r.h + 4 } end
                    local mine = id
                    self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function() self.mapSel = mine end }
                end
            end
        end
    end
end

function W:renderMuscles(x, y, w, h)
    local C = W.C
    local sf, mf = W.small(), W.medium()
    local s = FC.now()
    local now = FC.hours()
    self.mapFilter = self.mapFilter or "all"
    self.mapSel = self.mapSel or "M02"
    -- status filter
    local cx = x
    for _, st in ipairs({ "all", "READY", "TRAINING", "NEAR", "SATURATED", "RECOVERING" }) do
        local mine = st
        cx = cx + self:chip(cx, y, T("IGUI_MIL_Fit_Status_" .. st), self.mapFilter == st, function() self.mapFilter = mine; self.scroll = 0 end) + 6
    end
    local top = y + lineH(sf) + 16
    -- the body map
    local mapW = math.floor(w * 0.36)
    local mapH = math.min(h - (top - y) - 10, math.floor(mapW * 1.05))
    local half = math.floor((mapW - 10) / 2)
    for i, view in ipairs({ "front", "back" }) do
        local bx = x + (i - 1) * (half + 10)
        self:drawRect(bx, top, half, mapH, 0.85, C.background[1], C.background[2], C.background[3])
        shadowText(self, T("IGUI_MIL_Fit_View_" .. view), bx + 4, top + 2, C.textDim, 1, sf)
        self:drawBodyMap(bx, top + 14, half, mapH - 16, view, s, now)
    end
    -- the list
    local lx = x + mapW + 10
    local lw = math.floor((w - mapW - 20) * 0.55)
    local ly = top - self.scroll
    local rows = 0
    for _, area in ipairs(F.AREAS) do
        local any = false
        for _, m in ipairs(F.MUSCLES) do
            local inArea = false
            for _, g in ipairs(area.groups) do if g == m.group then inArea = true end end
            local st = F.status(s, m.id, now)
            if inArea and (self.mapFilter == "all" or self.mapFilter == st) then
                if not any then
                    any = true
                    shadowText(self, T("IGUI_MIL_Fit_Area_" .. area.id), lx, ly, C.accent, 1, sf)
                    ly = ly + lineH(sf) + 2
                    rows = rows + 1
                end
                local en = s.m[m.id] or {}
                local cap = F.capOf(m.id)
                local line = string.format("%s  %d/%d", FC.muscleName(m.id), math.floor((en.c or 0) + 0.5), math.floor(cap + 0.5))
                local col = W.STATUS_COL(st)
                local r = { x = lx, y = ly - 1, w = lw, h = lineH(sf) + 2 }
                if self.mapSel == m.id then self:drawRect(r.x, r.y, r.w, r.h, 0.3, C.accent[1], C.accent[2], C.accent[3]) end
                self:drawRect(lx, ly + 3, 6, lineH(sf) - 6, 1, col[1], col[2], col[3])
                shadowText(self, fit(line, lw - 110, sf), lx + 10, ly, C.text, 1, sf)
                local right
                if en.cd and now < en.cd then right = T("IGUI_MIL_Fit_CooldownLeft", hm(en.cd - now))
                else right = T("IGUI_MIL_Fit_Lv", tostring(F.levelOf(en.p or 0))) end
                shadowText(self, right, lx + lw - tw(sf, right) - 4, ly, col, 1, sf)
                local mine = m.id
                self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function() self.mapSel = mine end }
                ly = ly + lineH(sf) + 2
                rows = rows + 1
            end
        end
    end
    self.contentH = rows * (lineH(sf) + 2) + 4
    -- the chosen muscle + bonuses (not scrolled)
    local dx = lx + lw + 10
    local dw = x + w - dx - 10
    local id = self.mapSel
    local m = F.MUSCLE[id]
    if not m then return end
    local en = s.m[id] or {}
    local st = F.status(s, id, now)
    local lv, into, need = F.levelProgress(en.p or 0)
    local best = F.bestFor(id, 4)
    local dH = W.CARD_T + 18 + lineH(sf) * 7 + #best * 32
    local ccx, ccy, ccw = self:drawCard(dx, top, dw, dH, FC.muscleName(id))
    local function L(text, col) shadowText(self, fit(text, ccw, sf), ccx, ccy, col or C.text, 1, sf); ccy = ccy + lineH(sf) end
    L(T("IGUI_MIL_Fit_Status_" .. st), W.STATUS_COL(st))
    L(T("IGUI_MIL_Fit_CycleXP", tostring(math.floor((en.c or 0) + 0.5)), tostring(math.floor(F.capOf(id) + 0.5)), tostring(math.floor(math.max(0, F.capOf(id) - (en.c or 0)) + 0.5))))
    L(en.cd and now < en.cd and T("IGUI_MIL_Fit_CooldownLeft", hm(en.cd - now)) or T("IGUI_MIL_Fit_CooldownNone"))
    L(T("IGUI_MIL_Fit_Fatigue", tostring(math.floor((en.f or 0) + 0.5)), tostring(math.floor(((s.g and s.g[m.group]) or 0) + 0.5))))
    L(need and T("IGUI_MIL_Fit_LevelLine", tostring(lv), tostring(math.floor(into)), tostring(need)) or T("IGUI_MIL_Fit_LevelMax"))
    L(T("IGUI_MIL_Fit_BestFor"), C.accent)
    for _, b in ipairs(best) do
        local ex = b.id
        self:button(ccx, ccy, ccw, 26, fit(FC.exerciseName(ex) .. "  " .. tostring(math.floor(b.share * 100 + 0.5)) .. "%", ccw - 10, sf), function()
            FC.selected = ex
            self:setTab("posture")
        end, true)
        ccy = ccy + 32
    end
    -- bonuses
    local by2 = top + dH + 10
    local bH = W.CARD_T + 18 + lineH(sf) * (#F.BONUS + 1)
    local bxx, byy, bww = self:drawCard(dx, by2, dw, bH, T("IGUI_MIL_Fit_Bonuses"))
    if not F.on("MusclePermanentBonusEnabled") then
        shadowText(self, T("IGUI_MIL_Fit_BonusOff"), bxx, byy, C.textDim, 1, sf)
        return
    end
    for _, b in ipairs(F.BONUS) do
        local v = F.bonus(s, b.id)
        shadowText(self, fit(T("IGUI_MIL_Fit_Bonus_" .. b.id, string.format("%.1f", v * 100)), bww, sf), bxx, byy, v > 0 and C.good or C.textDim, 1, sf)
        byy = byy + lineH(sf)
    end
end

return W
