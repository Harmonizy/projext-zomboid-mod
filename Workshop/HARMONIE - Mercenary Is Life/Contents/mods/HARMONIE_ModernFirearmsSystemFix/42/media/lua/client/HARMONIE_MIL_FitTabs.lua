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
require "HARMONIE_MIL_FitDraw"

local W = HMLWorkbench
local F = HMLFit
local FC = HMLFitClient
local H = W.H
local T, fh, lineH, tw, shadowText, fit, wrap, inside = H.T, H.fh, H.lineH, H.tw, H.shadowText, H.fit, H.wrap, H.inside
local D = HMLFitDraw
local function clock() return (getTimestampMs and getTimestampMs() or 0) / 1000 end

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

-- ----------------------------------------------------------------- shared pieces
-- an icon button (the words on hover); -> width
function W:iconBtn(icon, x, y, size, tip, fn, active, enabled)
    local C = W.C
    enabled = enabled ~= false
    local r = { x = x, y = y, w = size, h = size }
    local over = inside(r, self:getMouseX(), self:getMouseY())
    local bg = active and C.accentDark or C.background
    self:drawRect(x, y, size, size, enabled and (over and 1 or 0.85) or 0.4, bg[1], bg[2], bg[3])
    self:drawRectBorder(x, y, size, size, active and 1 or (over and 0.9 or 0.5), (active and C.accent or C.border)[1], (active and C.accent or C.border)[2], (active and C.accent or C.border)[3])
    D.icon(self, icon, x + 4, y + 4, size - 8, enabled and 1 or 0.35)
    if over and tip then self.hoverTip = { text = tip, x = x, y = y + size + 4 } end
    if enabled then self.buttons[#self.buttons + 1] = { x = x, y = y, w = size, h = size, fn = fn } end
    return size
end
-- a muscle colour by its share of an exercise (green, red while resting)
function W:shareColour(s, now, act, maxA)
    return function(mid)
        local a = act[mid]
        if not a then return nil end
        local en = s.m[mid]
        if en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled") then return W.C.bad, 0.85 end
        local f = maxA > 0 and a / maxA or 0
        return { 0.25 + 0.2 * f, 0.45 + 0.5 * f, 0.25 }, 0.45 + 0.5 * f
    end
end
-- the two small body maps of an exercise with hover details; -> height
function W:exerciseMaps(exId, x, y, w, k, onClick)
    local s, now = FC.now(), FC.hours()
    local post = FC.postureOf(exId)
    local act = F.activation(exId, post)
    local prev = F.preview(s, exId, post, { pq = F.postureQuality(exId, post), mq = 1, rq = 1 }, now)
    local maxA = 0
    for _, a in pairs(act) do if a > maxA then maxA = a end end
    local mw, mh = D.mapSize(k)
    local gap = math.max(4, math.floor((w - mw * 2) / 3))
    local mx, my = self:getMouseX(), self:getMouseY()
    local colorOf = self:shareColour(s, now, act, maxA)
    for i, view in ipairs({ "f", "b" }) do
        local bx = x + gap + (i - 1) * (mw + gap)
        D.bodyMap(self, view, bx, y, k, colorOf, FC.target[exId], clock())
        local mid = D.muscleAt(view, bx, y, k, mx, my)
        if mid and act[mid] then
            local en = s.m[mid]
            local text
            if en and en.cd and now < en.cd and F.on("MuscleCooldownEnabled") then text = T("IGUI_MIL_G_Tip_mCool", FC.muscleName(mid), hm(en.cd - now))
            else text = T("IGUI_MIL_G_Tip_mXP", FC.muscleName(mid), string.format("%.1f", prev.xp[mid] or 0), tostring(math.floor(act[mid] * 100 + 0.5))) end
            if FC.target[exId] == mid then text = text .. "  " .. T("IGUI_MIL_Fit_TargetOn") end
            self.hoverTip = { text = text, x = mx + 12, y = my + 12 }
            if onClick then
                local m = mid
                self.buttons[#self.buttons + 1] = { x = mx - 2, y = my - 2, w = 4, h = 4, fn = function() onClick(m) end }
            end
        end
    end
    return mh, prev
end

-- ----------------------------------------------------------------- library: picture cards
W.CARD_W, W.CARD_H = 108, 116
function W:renderLibrary(x, y, w, h)
    local C = W.C
    local sf = W.small()
    local s = FC.now()
    local now = FC.hours()
    self.libFilter = self.libFilter or (F.on("MuscleRecommendationEnabled") and "recommended" or "all")
    -- filters: icons, the words on hover
    local cx = x
    local chips = { { "all", "all" } }
    if F.on("MuscleRecommendationEnabled") then table.insert(chips, 1, { "recommended", "star" }) end
    for _, a in ipairs(F.AREAS) do chips[#chips + 1] = { a.id, "a_" .. a.id } end
    for _, c in ipairs(chips) do
        local mine = c[1]
        cx = cx + self:iconBtn(c[2], cx, y, 34, T("IGUI_MIL_Fit_Area_" .. c[1]), function() self.libFilter = mine; self.scroll = 0 end, self.libFilter == c[1]) + 6
    end
    local list = {}
    local rec = {}
    if F.on("MuscleRecommendationEnabled") then
        for _, r in ipairs(F.recommend(s, now, 10)) do rec[r.id] = true; if self.libFilter == "recommended" then list[#list + 1] = F.EXERCISE[r.id] end end
    end
    if self.libFilter ~= "recommended" then
        for _, e in ipairs(F.EXERCISES) do
            if self.libFilter == "all" or e.area == self.libFilter then list[#list + 1] = e end
        end
    end
    FC.selected = FC.selected or (list[1] and list[1].id) or "PushUp"
    -- the grid (scrolls) and the chosen exercise (right)
    local detailW = 280
    local gw = w - detailW - 16
    local cols = math.max(1, math.floor((gw + 8) / (W.CARD_W + 8)))
    local top = y + 44 - self.scroll
    local mx, my = self:getMouseX(), self:getMouseY()
    local busy = FC.session ~= nil
    local why = FC.blocked(self.player)
    for i, e in ipairs(list) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local bx, by = x + col * (W.CARD_W + 8), top + row * (W.CARD_H + 8)
        local r = { x = bx, y = by, w = W.CARD_W, h = W.CARD_H }
        local over = inside(r, mx, my) and my >= y + 40
        local sel = FC.selected == e.id
        local active = FC.session and FC.session.ex == e.id
        local bg = sel and C.accentDark or C.row
        self:drawRect(bx, by, r.w, r.h, over and 1 or 0.9, bg[1], bg[2], bg[3])
        self:drawRectBorder(bx, by, r.w, r.h, (sel or over) and 1 or 0.5, (sel and C.accent or C.borderDim)[1], (sel and C.accent or C.borderDim)[2], (sel and C.accent or C.borderDim)[3])
        D.exIcon(self, e.id, bx + math.floor((r.w - 64) / 2), by + 6, 64)
        D.icon(self, e.kind == "selfres" and "selfres" or (e.kind == "hold" and "hold" or "reps"), bx + 4, by + 4, 18)
        if rec[e.id] then D.icon(self, "star", bx + r.w - 22, by + 4, 18) end
        if active then D.icon(self, "play", bx + r.w - 22, by + 26, 18) end
        local name = fit(FC.exerciseName(e.id), r.w - 8, sf)
        shadowText(self, name, bx + math.floor((r.w - tw(sf, name)) / 2), by + 76, active and C.good or C.text, 1, sf)
        if over then
            local prev = F.preview(s, e.id, FC.postureOf(e.id), { mq = 1, rq = 1 }, now)
            self.hoverTip = { text = T("IGUI_MIL_G_Tip_card", FC.exerciseName(e.id), T("IGUI_MIL_Fit_Kind_" .. e.kind), topMuscles(e.id, 3), string.format("%.1f", prev.total)), x = bx + 10, y = by + r.h + 4 }
        end
        local mine = e.id
        self.buttons[#self.buttons + 1] = { x = bx, y = math.max(by, y + 40), w = r.w, h = math.max(0, math.min(by + r.h, y + h) - math.max(by, y + 40)), fn = function()
            FC.selected = mine
            W.sound("UISelectListItem")
        end }
    end
    self.contentH = 44 + math.ceil(#list / cols) * (W.CARD_H + 8)
    -- the chosen exercise: the moving figure, the muscles, Start
    local ex = FC.selected
    local e = F.EXERCISE[ex]
    if not e then return end
    local dx = x + w - detailW
    self:drawRect(dx - 6, y, detailW + 6, h, 1, W.C.panel[1], W.C.panel[2], W.C.panel[3])
    local ccx, ccy, ccw = self:drawCard(dx, y, detailW - 8, h - 4, FC.exerciseName(ex))
    local t = (math.sin(clock() * 2.2) + 1) / 2
    local sc = 6
    local fx = ccx + math.floor((ccw - 32 * sc) / 2)
    self:drawRect(fx, ccy, 32 * sc, 32 * sc, 0.9, 0.16, 0.12, 0.14)
    D.figure(self, ex, e.kind == "hold" and 0 or t, fx, ccy, sc)
    ccy = ccy + 32 * sc + 6
    local mh, prev = self:exerciseMaps(ex, ccx, ccy, ccw, 0.5, nil)
    ccy = ccy + mh + 6
    -- what a good rep gives now (star) and what is lost (cross): icons + numbers
    local r1 = { x = ccx, y = ccy, w = 90, h = 24 }
    D.icon(self, "xp", ccx, ccy, 24)
    shadowText(self, "+" .. string.format("%.1f", prev.total), ccx + 28, ccy + 4, C.good, 1, sf)
    if inside(r1, mx, my) then self.hoverTip = { text = T("IGUI_MIL_G_Tip_repXP"), x = ccx, y = ccy + 28 } end
    if prev.lost > 0.01 then
        local r2 = { x = ccx + 100, y = ccy, w = 90, h = 24 }
        D.icon(self, "lost", r2.x, ccy, 24)
        shadowText(self, "-" .. string.format("%.1f", prev.lost), r2.x + 28, ccy + 4, C.bad, 1, sf)
        if inside(r2, mx, my) then self.hoverTip = { text = T("IGUI_MIL_G_Tip_lost"), x = r2.x, y = ccy + 28 } end
    end
    ccy = ccy + 32
    -- Start (big) and Posture
    local startW = ccw - 50
    if busy and FC.session.ex == ex then
        self:button(ccx, ccy, startW, 40, T("IGUI_MIL_Fit_Finish"), function() FC.stop(self.player, "finish") end, true)
    else
        self:button(ccx, ccy, startW, 40, T("IGUI_MIL_Fit_Start"), function()
            local ok, err = FC.start(self.player, ex)
            if not ok and err then pcall(function() self.player:Say(err) end) end
        end, not busy and why == nil, why or (busy and T("IGUI_MIL_Fit_Busy")) or nil)
        D.icon(self, "play", ccx + 8, ccy + 8, 24, (not busy and why == nil) and 1 or 0.35)
    end
    self:iconBtn("posture", ccx + startW + 8, ccy, 40, T("IGUI_MIL_Fit_PostureBtn"), function() self:setTab("posture") end)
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
            self:drawRect(math.floor(x1 + (x2 - x1) * t) - 3, math.floor(y1 + (y2 - y1) * t) - 3, 6, 6, a or 1, col[1], col[2], col[3])
        end
    end
    local body = { 0.89, 0.67, 0.52 }
    if view == "front" then
        local hw = 0.08 + 0.34 * (p.HandWidth or 0.5)
        local fw = 0.06 + 0.24 * (p.FootWidth or 0.5)
        local hx, hy = pt(0.5, 0.10)
        self:drawRect(hx - 11, hy - 11, 22, 22, 1, 0.09, 0.05, 0.05)
        self:drawRect(hx - 9, hy - 9, 18, 18, 1, body[1], body[2], body[3])
        self:drawRect(hx - 9, hy - 9, 18, 6, 1, 0.24, 0.14, 0.10)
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
        self:drawRect(headX - 11, headY - 11, 22, 22, 1, 0.09, 0.05, 0.05)
        self:drawRect(headX - 9, headY - 9, 18, 18, 1, body[1], body[2], body[3])
        self:drawRect(headX - 9, headY - 9, 18, 6, 1, 0.24, 0.14, 0.10)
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
    else
        local hr = { x = cx, y = cy + vh + 4, w = 24, h = 24 }
        D.icon(self, "mouse", hr.x, hr.y, 24, 0.8)
        if inside(hr, self:getMouseX(), self:getMouseY()) then self.hoverTip = { text = T("IGUI_MIL_Fit_DragHelp"), x = hr.x, y = hr.y + 28 } end
    end
    -- presets (save / load 1-3), reset, start: icons, the words on hover
    local py = top + vh + W.CARD_T + 50
    local pcx, pcy, pcw = self:drawCard(x, py, vw, W.CARD_T + 18 + 44 * 2, T("IGUI_MIL_Fit_Presets"))
    for slot = 1, 3 do
        local sl = slot
        local has = FC.loadPresets()[exId] and FC.loadPresets()[exId][slot]
        local bx = pcx + (slot - 1) * 84
        self:iconBtn("save", bx, pcy, 36, T("IGUI_MIL_Fit_SavePreset", tostring(slot)), function() FC.savePreset(exId, sl) end, false, F.on("SaveCustomPostures"))
        self:iconBtn("load", bx + 38, pcy, 36, T("IGUI_MIL_Fit_LoadPreset", tostring(slot)), function() FC.loadPreset(exId, sl) end, false, has ~= nil)
        shadowText(self, tostring(slot), bx + 30, pcy + 24, C.warn, 1, sf)
    end
    self:iconBtn("reset", pcx, pcy + 44, 36, T("IGUI_MIL_Fit_ResetPosture"), function()
        for k, v in pairs(F.startPosture(exId)) do FC.setPosture(exId, k, v) end
    end)
    local busy = FC.session ~= nil
    local why = FC.blocked(self.player)
    if busy and FC.session.ex == exId then
        self:button(pcx + 44, pcy + 44, pcw - 44, 36, T("IGUI_MIL_Fit_Finish"), function() FC.stop(self.player, "finish") end, true)
    else
        self:button(pcx + 44, pcy + 44, pcw - 44, 36, T("IGUI_MIL_Fit_Start"), function()
            local ok, err = FC.start(self.player, exId)
            if not ok and err then pcall(function() self.player:Say(err) end) end
        end, not busy and why == nil, why or (busy and T("IGUI_MIL_Fit_Busy")) or nil)
    end
    local leftH = py - top + W.CARD_T + 18 + 44 * 2

    -- right: posture quality (big), each control as a small bar (name on hover), the muscle map (click = target)
    local rx, rw = x + vw + 10, w - vw - 20
    local pq = F.postureQuality(exId, post)
    local tgt = FC.target[exId]
    local acc = F.targetAccuracy(exId, post, tgt)
    local ctrls = F.controlsOf(exId)
    local qH = W.CARD_T + 18 + 40 + #ctrls * 22
    local qx, qy, qw = self:drawCard(rx, top, rw, qH, T("IGUI_MIL_Fit_Quality"))
    local mx, my = self:getMouseX(), self:getMouseY()
    local qcol = pq >= 0.9 and C.good or (pq >= 0.6 and C.warn or C.bad)
    D.icon(self, "form", qx, qy, 32, 1, qcol)
    shadowText(self, tostring(math.floor(pq * 100 + 0.5)) .. "%", qx + 40, qy + 6, qcol, 1, W.medium())
    local qr = { x = qx, y = qy, w = 120, h = 32 }
    if inside(qr, mx, my) then self.hoverTip = { text = T("IGUI_MIL_Fit_PostureQuality", tostring(math.floor(pq * 100 + 0.5))), x = qx, y = qy + 36 } end
    if F.on("MuscleTargetingEnabled") then
        local tr = { x = qx + 150, y = qy, w = qw - 150, h = 32 }
        D.icon(self, "target", tr.x, qy, 32, tgt and 1 or 0.4)
        shadowText(self, tgt and (tostring(math.floor((acc or 0) * 100 + 0.5)) .. "%") or "-", tr.x + 40, qy + 6, C.text, 1, W.medium())
        if inside(tr, mx, my) then self.hoverTip = { text = tgt and T("IGUI_MIL_Fit_TargetAccuracy", FC.muscleName(tgt), tostring(math.floor((acc or 0) * 100 + 0.5))) or T("IGUI_MIL_Fit_NoTarget"), x = tr.x, y = qy + 36 } end
    end
    qy = qy + 40
    for _, c in ipairs(ctrls) do
        local v = post[c.id] or 0.5
        local okRange = v >= c.ideal[1] and v <= c.ideal[2]
        local br = { x = qx, y = qy, w = qw, h = 16 }
        self:drawRect(br.x, br.y + 4, br.w, 8, 0.9, C.background[1], C.background[2], C.background[3])
        self:drawRect(br.x + br.w * c.ideal[1], br.y + 4, br.w * (c.ideal[2] - c.ideal[1]), 8, 0.6, C.good[1], C.good[2], C.good[3])
        local col = okRange and C.good or C.warn
        self:drawRect(br.x + br.w * v - 3, br.y, 6, 16, 1, col[1], col[2], col[3])
        if inside(br, mx, my) then self.hoverTip = { text = T("IGUI_MIL_Ctl_" .. c.id) .. ": " .. T("IGUI_MIL_CtlTip_" .. c.id), x = br.x, y = br.y + 20 } end
        qy = qy + 22
    end
    -- the muscles this posture feeds (click a muscle = make it the target)
    local sy = top + qH + 10
    local mapK = 0.5
    local _, mh = D.mapSize(mapK)
    local sH = W.CARD_T + 18 + mh + 36
    local sx, syy, sw = self:drawCard(rx, sy, rw, sH, T("IGUI_MIL_Fit_Simulator"))
    local hgt, prev = self:exerciseMaps(exId, sx, syy, sw, mapK, F.on("MuscleTargetingEnabled") and function(mid)
        FC.target[exId] = (FC.target[exId] ~= mid) and mid or nil
        if FC.session and FC.session.ex == exId then FC.sendPostureSoon = getTimestampMs and getTimestampMs() or 0 end
    end or nil)
    local ly = syy + hgt + 6
    D.icon(self, "xp", sx, ly, 24)
    shadowText(self, "+" .. string.format("%.1f", prev.total), sx + 28, ly + 4, C.good, 1, sf)
    if prev.lost > 0.01 then
        D.icon(self, "lost", sx + 110, ly, 24)
        shadowText(self, "-" .. string.format("%.1f", prev.lost), sx + 138, ly + 4, C.bad, 1, sf)
    end
    local rr = { x = sx, y = ly, w = sw, h = 24 }
    if inside(rr, mx, my) then self.hoverTip = { text = T("IGUI_MIL_Fit_RepTotal", string.format("%.2f", prev.total), string.format("%.2f", prev.lost)), x = sx, y = ly + 28 } end
    local rightH = qH + 10 + sH
    self.contentH = math.max(leftH, rightH) + 6
end

-- ----------------------------------------------------------------- dashboard (pixel body map)
W.STATUS_LIST = { "all", "READY", "TRAINING", "NEAR", "SATURATED", "RECOVERING" }
function W:renderMuscles(x, y, w, h)
    local C = W.C
    local sf, mf = W.small(), W.medium()
    local s = FC.now()
    local now = FC.hours()
    self.mapFilter = self.mapFilter or "all"
    self.mapSel = self.mapSel or "M02"
    local mx, my = self:getMouseX(), self:getMouseY()
    -- status filter: coloured dots, the words on hover
    local cx = x
    for _, st in ipairs(W.STATUS_LIST) do
        local mine = st
        local r = { x = cx, y = y, w = 34, h = 34 }
        local active = self.mapFilter == st
        local bg = active and C.accentDark or C.background
        self:drawRect(r.x, r.y, r.w, r.h, 0.9, bg[1], bg[2], bg[3])
        self:drawRectBorder(r.x, r.y, r.w, r.h, active and 1 or 0.5, C.border[1], C.border[2], C.border[3])
        if st == "all" then D.icon(self, "all", r.x + 5, r.y + 5, 24)
        else local col = W.STATUS_COL(st); self:drawRect(r.x + 9, r.y + 9, 16, 16, 1, col[1], col[2], col[3]) end
        if inside(r, mx, my) then self.hoverTip = { text = T("IGUI_MIL_Fit_Status_" .. st), x = r.x, y = r.y + 38 } end
        self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function() self.mapFilter = mine end }
        cx = cx + 40
    end
    -- the body, front and back, coloured by status (click = choose, hover = details)
    local top = y + 44
    local k = math.min(1, (h - 50) / 360)
    local mw, mh = D.mapSize(k)
    local function colorOf(mid)
        local st = F.status(s, mid, now)
        local col = W.STATUS_COL(st)
        if self.mapFilter ~= "all" and self.mapFilter ~= st then return col, 0.15 end
        return col, 0.8
    end
    for i, view in ipairs({ "f", "b" }) do
        local bx = x + (i - 1) * (mw + 16)
        D.icon(self, view == "f" and "front" or "back", bx, top, 20, 0.8)
        D.bodyMap(self, view, bx, top, k, colorOf, D.onView(self.mapSel, view) and self.mapSel or nil, clock())
        local mid = D.muscleAt(view, bx, top, k, mx, my)
        if mid then
            local en = s.m[mid] or {}
            local st = F.status(s, mid, now)
            self.hoverTip = { text = T("IGUI_MIL_G_Tip_muscle", FC.muscleName(mid), T("IGUI_MIL_Fit_Status_" .. st), tostring(F.levelOf(en.p or 0)),
                tostring(math.floor((en.c or 0) + 0.5)), tostring(math.floor(F.capOf(mid) + 0.5))), x = mx + 12, y = my + 12 }
            local m = mid
            self.buttons[#self.buttons + 1] = { x = mx - 2, y = my - 2, w = 4, h = 4, fn = function() self.mapSel = m; W.sound("UISelectListItem") end }
        end
    end
    self.contentH = 0
    -- the chosen muscle: status, bars with icons, its best exercises (pictures), the bonuses
    local dx = x + 2 * mw + 40
    local dw = x + w - dx
    local id = self.mapSel
    local m = F.MUSCLE[id]
    if not m then return end
    local en = s.m[id] or {}
    local st = F.status(s, id, now)
    local lv, into, need = F.levelProgress(en.p or 0)
    local ccx, ccy, ccw = self:drawCard(dx, y, dw, 300, FC.muscleName(id))
    local function row(icon, frac, col, text, tip)
        local r = { x = ccx, y = ccy, w = ccw, h = 26 }
        D.icon(self, icon, ccx, ccy, 24)
        if frac then
            self:bar(ccx + 30, ccy + 7, ccw - 120, 10, frac, col)
            shadowText(self, text, ccx + ccw - 84, ccy + 4, C.text, 1, sf)
        else
            shadowText(self, text, ccx + 30, ccy + 4, col or C.text, 1, sf)
        end
        if inside(r, mx, my) then self.hoverTip = { text = tip, x = ccx, y = ccy + 28 } end
        ccy = ccy + 30
    end
    local scol = W.STATUS_COL(st)
    self:drawRect(ccx, ccy + 4, 16, 16, 1, scol[1], scol[2], scol[3])
    shadowText(self, T("IGUI_MIL_Fit_Status_" .. st), ccx + 24, ccy + 4, scol, 1, sf)
    ccy = ccy + 28
    local cap = F.capOf(id)
    row("xp", cap > 0 and (en.c or 0) / cap or 0, scol, string.format("%d/%d", math.floor((en.c or 0) + 0.5), math.floor(cap + 0.5)),
        T("IGUI_MIL_Fit_CycleXP", tostring(math.floor((en.c or 0) + 0.5)), tostring(math.floor(cap + 0.5)), tostring(math.floor(math.max(0, cap - (en.c or 0)) + 0.5))))
    row("cooldown", nil, (en.cd and now < en.cd) and C.bad or C.good, (en.cd and now < en.cd) and hm(en.cd - now) or "-",
        (en.cd and now < en.cd) and T("IGUI_MIL_Fit_CooldownLeft", hm(en.cd - now)) or T("IGUI_MIL_Fit_CooldownNone"))
    row("stiff", (en.f or 0) / 100, C.warn, tostring(math.floor((en.f or 0) + 0.5)) .. "%",
        T("IGUI_MIL_Fit_Fatigue", tostring(math.floor((en.f or 0) + 0.5)), tostring(math.floor(((s.g and s.g[m.group]) or 0) + 0.5))))
    row("level", need and (into / need) or 1, { 1.0, 0.84, 0.30 }, T("IGUI_MIL_Fit_Lv", tostring(lv)),
        need and T("IGUI_MIL_Fit_LevelLine", tostring(lv), tostring(math.floor(into)), tostring(need)) or T("IGUI_MIL_Fit_LevelMax"))
    -- best exercises: pictures with their share (click = posture)
    D.icon(self, "star", ccx, ccy, 20)
    if inside({ x = ccx, y = ccy, w = 20, h = 20 }, mx, my) then self.hoverTip = { text = T("IGUI_MIL_Fit_BestFor"), x = ccx, y = ccy + 24 } end
    ccy = ccy + 24
    local best = F.bestFor(id, 4)
    for i, b in ipairs(best) do
        local bx = ccx + (i - 1) * 62
        local r = { x = bx, y = ccy, w = 58, h = 72 }
        self:drawRect(r.x, r.y, r.w, r.h, 0.9, C.row[1], C.row[2], C.row[3])
        D.exIcon(self, b.id, bx + 1, ccy + 2, 56)
        shadowText(self, tostring(math.floor(b.share * 100 + 0.5)) .. "%", bx + 16, ccy + 56, C.good, 1, sf)
        if inside(r, mx, my) then self.hoverTip = { text = FC.exerciseName(b.id), x = bx, y = ccy + 76 } end
        local ex = b.id
        self.buttons[#self.buttons + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, fn = function() FC.selected = ex; self:setTab("posture") end }
    end
    -- bonuses (short lines)
    local by2 = y + 310
    local bH = math.max(80, h - 310)
    local bxx, byy, bww = self:drawCard(dx, by2, dw, bH, T("IGUI_MIL_Fit_Bonuses"))
    if not F.on("MusclePermanentBonusEnabled") then
        shadowText(self, T("IGUI_MIL_Fit_BonusOff"), bxx, byy, C.textDim, 1, sf)
        return
    end
    for _, b in ipairs(F.BONUS) do
        local v = F.bonus(s, b.id)
        if byy > by2 + bH - lineH(sf) - 4 then break end
        shadowText(self, fit(T("IGUI_MIL_Fit_Bonus_" .. b.id, string.format("%.1f", v * 100)), bww, sf), bxx, byy, v > 0 and C.good or C.textDim, 1, sf)
        byy = byy + lineH(sf)
    end
end

return W
