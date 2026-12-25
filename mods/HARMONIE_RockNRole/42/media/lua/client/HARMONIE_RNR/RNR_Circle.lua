--============================================================================
-- HARMONIE - ROCK N ROLE 1.14.0: circles of their own in the skill tree tab
--
-- Skills that another mod brings (K.CIRCLES in RNR_Core.lua, first Lifestyle:
-- Hobbies) never stand on the wheel of the 33 professions: they get a circle
-- of their own, with a round button on the left to change over. The button is
-- only there while the mod is. Same rules as every skill: XP, AP, a press.
-- Between two skills stands a profession with its five abilities (1.15.0):
-- K.PROFS 34 and up. self.job above 33 = that one on the right, else all skills.
-- self.circle = the id of the circle that is shown, nil = the large wheel.
--============================================================================

require "HARMONIE_RNR/RNR_Tree"
local K = HARMONIE_RNR
local C = K.Client
local WIN = K.Window
local W, COL, T = WIN.Class, WIN.COL, K.T
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M, L = WIN.S, WIN.M, WIN.L
local GREY = { 0.42, 0.48, 0.58 }
local ON, OF = WIN.LEVELPIC.on, WIN.LEVELPIC.off
-- parts of the circle's radius
local HUB, FIRST, STEP, NODE, ICON, SYMBOL = 0.17, 0.245, 0.0585, 0.060, 0.90, 0.17
-- the pictures of the five abilities grow outwards; the face of the profession
local AB, FACE = { 0.080, 0.088, 0.096, 0.104, 0.114 }, 0.145
local function levelR(k) return FIRST + (k - 1) * STEP end

function W:circleNow()
    if not self.circle then return nil end
    for _, q in ipairs(K.circles()) do if q.id == self.circle then return q end end
    self.circle, self.sel = nil, nil
    self:noJob()
    return nil
end
function W:showCircle(id)
    if self.circle == id and self.job <= #K.ORDER then return end
    self.circle, self.sel = id, nil
    self:noJob()
    self:zoom(1)
    K.log("Window", "circle %s", tostring(id or "professions"))
end
-- the way of each skill from the middle: { x, y }
local function ways(q)
    if q.ways then return q.ways end
    q.ways = {}
    for i in ipairs(q.list) do
        local a = -math.pi / 2 + (i - 1) * 2 * math.pi / #q.list
        q.ways[i] = { math.cos(a), math.sin(a) }
    end
    return q.ways
end
-- the way of each profession: half way between its two skills
local function jobWays(q)
    if q.jobWays then return q.jobWays end
    q.jobWays = {}
    for n in ipairs(q.profs) do
        local a = -math.pi / 2 + (n - 0.5) * 2 * math.pi / #q.list
        q.jobWays[n] = { math.cos(a), math.sin(a) }
    end
    return q.jobWays
end
function W:underCircle(g, mx, my)
    local q = self:circleNow()
    mx, my = mx or self.mx or -1, my or self.my or -1
    if not q or not g.R or mx < g.ax or mx >= g.ax + g.aw or my < g.ay or my >= g.ay + g.ah then return nil end
    for i, d in ipairs(ways(q)) do
        local function off(r)
            local x, y = g.cx + d[1] * r * g.R - mx, g.cy + d[2] * r * g.R - my
            return math.sqrt(x * x + y * y)
        end
        for k = 1, K.MAX do if off(levelR(k)) <= math.max(8, NODE * g.R * 0.55) then return "level", q.list[i], k end end
        if off(ICON) <= SYMBOL * g.R * 0.55 then return "skill", q.list[i] end
    end
    for n, d in ipairs(jobWays(q)) do
        local function off(r)
            local x, y = g.cx + d[1] * r * g.R - mx, g.cy + d[2] * r * g.R - my
            return math.sqrt(x * x + y * y)
        end
        for s = 1, 5 do if off(levelR(2 * s)) <= math.max(8, AB[s] * g.R * 0.55) then return "node", K.PROFS[q.profs[n]].abilities[s].id end end
        if off(ICON) <= FACE * g.R * 0.55 then return "job", q.profs[n] end
    end
    local x, y = g.cx - mx, g.cy - my
    if math.sqrt(x * x + y * y) <= HUB * g.R then return "hub" end
    return nil
end
function W:clickCircle(kind, what, at)
    if kind == "level" then self:clickLevel(what, at) elseif kind == "skill" then self:focusSkill(what)
    elseif kind == "node" then self:clickAbility(what)
    elseif kind == "job" then self:selectJob(what)
    elseif kind == "hub" then self.sel = nil; self:noJob() end
end

function W:drawCircle(g, st, q)
    WIN.placeWheel(self, g)
    local R, cx, cy = g.R, g.cx, g.cy
    self:setStencilRect(g.ax, g.ay, g.aw, g.ah)
    self:pic("wheel_own", cx - R, cy - R, R * 2, R * 2)
    local kind, what, at = self:underCircle(g)
    local thick = math.max(5, R * 0.016)
    self:part("circleJobs", self.drawCircleJobs, g, st, q, kind, what)
    for i, d in ipairs(ways(q)) do
        local id = q.list[i]
        local lv, c, ready = K.lv(st, id), C.rgbOf(id), C.isReady(st, id)
        local paid = K.apFor(id) and st.ap and st.ap.paid and st.ap.paid[id] or nil
        local function pt(r) return cx + d[1] * r * R, cy + d[2] * r * R end
        local function line(r0, r1, w, a, col)
            local x0, y0 = pt(r0)
            local x1, y1 = pt(r1)
            self:beam(x0, y0, x1, y1, w, a, col)
        end
        line(HUB, ICON, thick * 0.8, 0.55, GREY)
        local from = lv > 0 and levelR(lv) or HUB
        if lv > 0 then line(HUB, from, thick, 1, COL.white) end
        if lv < K.MAX and K.locked(id) then
            local have, need = K.progress(st, id)
            local f = math.max(0, math.min(1, have / math.max(1, need)))
            local to = levelR(lv + 1)
            line(from, to, thick, 0.16 + 0.10 * self.pulse, COL.white)
            if f > 0.02 then line(from, from + (to - from) * f, thick, ready and 0.75 + 0.25 * self.pulse or 0.9, COL.white) end
        end
        for k = 1, K.MAX do
            local x, y = pt(levelR(k))
            local e = NODE * R * (kind == "level" and what == id and at == k and 1.18 or 1)
            local go = ready and k == lv + 1
            if go or self.sel and self.sel.id == id and self.sel.k == k then
                local o = e * (go and 1.8 + 0.5 * self.pulse or 2)
                self:pic("glow", x - o / 2, y - o / 2, o, o, 0.95, go and c or COL.white)
            end
            if k <= lv then self:pic(ON[k], x - e / 2, y - e / 2, e, e, 1, c)
            else self:pic(OF[k], x - e / 2, y - e / 2, e, e, 1, go and COL.white or paid and paid[k] and COL.gold or k == lv + 1 and COL.sub or GREY) end
        end
        local x, y = pt(ICON)
        local e = SYMBOL * R * (kind == "skill" and what == id and 1.10 or 1)
        self:pic("cap", x - e / 2, y - e / 2, e, e, 1, ready and COL.white or c)
        self:pic("sk_" .. id, x - e * 0.42, y - e * 0.42, e * 0.84, e * 0.84, 1, c)
        if ready then
            local b = math.max(10, e * 0.28)
            self:pic("badge", x + e * 0.22, y - e * 0.5, b, b, 1, COL.badge)
        end
        -- its name on the outer side of the symbol
        local left = d[1] < -0.01
        local tx, ty = left and x - e / 2 - 8 or x + e / 2 + 8, y - (fh(M) + fh(S)) / 2
        local put = left and self.txtR or self.txt
        put(self, K.skillName(id), tx, ty, c, M)
        put(self, T("IGUI_RNR_LvOf", tostring(lv)), tx, ty + fh(M), ready and COL.white or COL.dim)
    end
    -- the middle
    local n, sum = 0, 0
    for _, id in ipairs(q.list) do sum = sum + K.lv(st, id); if C.isReady(st, id) then n = n + 1 end end
    local room = R * HUB * 1.8
    self:txtC(fit(T("IGUI_RNR_Ci_" .. q.id), room, M), cx, cy - fh(M) - 2, q.rgb, M)
    self:txtC(fit(T("IGUI_RNR_LvN", tostring(sum)), room), cx, cy, COL.text)
    -- "nothing ready" only where it fits: on a small screen the ring says it too
    local word = n > 0 and T("IGUI_RNR_ReadyN", tostring(n)) or T("IGUI_RNR_ReadyNone")
    if n > 0 or fit(word, room) == word then self:txtC(fit(word, room), cx, cy + fh(S) + 2, n > 0 and COL.gold or COL.dim) end
    self:clearStencilRect()
    local tip
    if kind == "level" then tip = self:levelTip(st, what, at)
    elseif kind == "skill" then tip = K.skillName(what) .. "  " .. T("IGUI_RNR_LvOf", tostring(K.lv(st, what))) .. "|" .. WIN.xpWords(st, what) .. (C.isReady(st, what) and "|" .. T("IGUI_RNR_CanLevel") or "")
    elseif kind == "node" then tip = function() return C.abilityTip(what) end
    elseif kind == "job" then
        local pr = K.PROFS[what]
        tip = C.profName(what) .. "  " .. T("IGUI_RNR_ProfLevel", tostring(K.profLevel(st, what))) .. "|" .. K.skillName(pr.left) .. " + " .. K.skillName(pr.right) .. "|" .. C.whoTip(what)
    elseif kind == "hub" then tip = T("IGUI_RNR_Ci_over") end
    self:hit(g.ax, g.ay, g.aw, g.ah, function(px, py) self:clickWheel(px, py) end, tip)
    self.hits[#self.hits].wheel = true
end

-- the professions between the lines: arms from both skills, the five pictures, the face
function W:drawCircleJobs(g, st, q, kind, what)
    local R, cx, cy, w = g.R, g.cx, g.cy, ways(q)
    local thick = math.max(2.6, R * 0.0075)
    local can = C.calc().job
    for n, d in ipairs(jobWays(q)) do
        local i = q.profs[n]
        local pr = K.PROFS[i]
        local mine = self.job == i
        local from = { w[n], w[n == #w and 1 or n + 1] }
        local lv = { K.lv(st, pr.left), K.lv(st, pr.right) }
        for s, a in ipairs(pr.abilities) do
            local r = levelR(2 * s) * R
            local x, y = cx + d[1] * r, cy + d[2] * r
            local state = C.calc().state[a.id] or "locked"
            local open = state == "on" or state == "paused"
            for side = 1, 2 do
                local full = lv[side] >= a.lv
                self:beam(cx + from[side][1] * r, cy + from[side][2] * r, x, y, thick, full and 0.95 or 0.28, open and pr.rgb or full and COL.white or pr.rgb)
            end
            local over, chosen = kind == "node" and what == a.id, self.sel and self.sel.ab == a.id
            local e = AB[s] * R * ((over or chosen) and 1.22 or 1)
            if chosen or over then self:pic("glow", x - e * 0.75, y - e * 0.75, e * 1.5, e * 1.5, 0.85, COL.white)
            elseif state == "ready" then local o = e * (1.7 + 0.4 * self.pulse); self:pic("glow", x - o / 2, y - o / 2, o, o, 0.95, pr.rgb)
            elseif state == "on" then self:pic("glow", x - e * 0.75, y - e * 0.75, e * 1.5, e * 1.5, 0.6, pr.rgb) end
            self:pic(WIN.artOf(a), x - e / 2, y - e / 2, e, e, 1, WIN.tintOf((over or chosen or state == "ready") and "on" or state))
            if not open and K.abPaid(st, a.id) then self:icon("ap", x + e * 0.12, y + e * 0.12, e * 0.45) end
        end
        local x, y = cx + d[1] * ICON * R, cy + d[2] * ICON * R
        local over = kind == "job" and what == i
        local e = FACE * R * ((over or mine) and 1.12 or 1)
        if mine then self:pic("glow", x - e * 0.72, y - e * 0.72, e * 1.44, e * 1.44, 0.85, pr.rgb) end
        self:pic("p_" .. pr.id, x - e / 2, y - e / 2, e, e)
        if can[i] then
            local b = math.max(10, e * 0.28)
            self:pic("badge", x + e * 0.22, y - e * 0.5, b, b, 1, COL.gold)
        end
        local left = d[1] < -0.01
        local put = left and self.txtR or self.txt
        local tx, ty = left and x - e / 2 - 8 or x + e / 2 + 8, y - (fh(M) + fh(S)) / 2
        put(self, C.profName(i), tx, ty, (mine or over) and COL.white or pr.rgb, M)
        put(self, T("IGUI_RNR_ProfLevel", tostring(K.profLevel(st, i))), tx, ty + fh(M), COL.dim)
    end
end

-- the round buttons on the left: the large wheel, then a circle for each mod
function W:circleButtons(g)
    local list = K.circles()
    if #list == 0 then return end
    local d = math.floor(math.max(44, math.min(64, g.h * 0.075)))
    local x, y = g.x + 4, g.y + fh(M) + fh(S) * 3 + 38
    local function one(id, pic, rgb, count, tip)
        local on, over = self.circle == id, self:over(x, y, d, d)
        if on then self:pic("glow", x - d * 0.3, y - d * 0.3, d * 1.6, d * 1.6, 0.7, rgb) end
        self:pic("cap", x, y, d, d, 1, on and COL.white or over and COL.gold or rgb)
        local e = pic == "logo" and d * 0.86 or d * 0.80
        self:pic(pic, x + (d - e) / 2, y + (d - e) / 2, e, e, on and 1 or 0.75, pic ~= "logo" and rgb or nil)
        if count > 0 then
            local b = math.max(18, tw(count) + 10)
            self:pic("badge", x + d - b * 0.7, y - b * 0.2, b, b, 1, COL.badge)
            self:txtC(tostring(count), x + d - b * 0.2, y - b * 0.2 + (b - fh(S)) / 2, COL.white)
        end
        self:hit(x, y, d, d, function() self:showCircle(id) end, tip, true)
        y = y + d + 12
    end
    local o = C.calc()
    local rest = o.readyN
    for _, q in ipairs(list) do rest = rest - (o.circle[q.id] or 0) end
    one(nil, "logo", COL.gold, rest, T("IGUI_RNR_Ci_wheel") .. "|" .. T("IGUI_RNR_Ci_wheel_t"))
    for _, q in ipairs(list) do one(q.id, q.face, q.rgb, o.circle[q.id] or 0, T("IGUI_RNR_Ci_" .. q.id) .. "|" .. T("IGUI_RNR_Ci_" .. q.id .. "_t")) end
end

-- all of its skills on the right
function W:drawCirclePanel(g, st, q)
    local x, y, w, h = g.px, g.y, g.pw, g.h
    self:card(x, y, w, h)
    self:hit(x, y, w, h, nil, nil, true)
    local hh = fh(L) + fh(S) + 18
    self:rect(x + 1, y + 1, w - 2, hh, 0.20, q.rgb)
    self:rect(x + 1, y + 1, 4, hh, 1, q.rgb)
    self:pic(q.face, x + 14, y + 8, hh - 16, hh - 16, 1, q.rgb)
    self:txt(fit(T("IGUI_RNR_Ci_" .. q.id), w - hh - 20, L), x + hh + 8, y + 7, COL.text, L)
    self:txt(fit(T("IGUI_RNR_Ci_count", tostring(#q.list), tostring(#q.profs)), w - hh - 20), x + hh + 8, y + 9 + fh(L), q.rgb)
    local top = y + hh + 10
    -- its professions, as faces
    if #q.profs > 0 then
        local gap = 8
        local d = math.floor(math.min(72, (w - 28 - gap * (#q.profs - 1)) / #q.profs))
        for n, i in ipairs(q.profs) do
            local fx = x + 14 + (n - 1) * (d + gap)
            local over = self:over(fx, top, d, d)
            self:rect(fx, top, d, d, over and 0.5 or 0.25, K.PROFS[i].rgb)
            self:pic("p_" .. K.PROFS[i].id, fx + 2, top + 2, d - 4, d - 4)
            self:frame(fx, top, d, d, 1, over and COL.white or K.PROFS[i].rgb)
            self:hit(fx, top, d, d, function() self:selectJob(i) end, C.profName(i) .. "|" .. C.whoTip(i), true)
        end
        top = top + d + 10
    end
    self:scrolled("circle", x + 8, top, w - 12, y + h - top - 6, function(cy)
        for _, id in ipairs(q.list) do cy = self:drawSkill(x + 14, cy + 2, w - 30, st, id, C.rgbOf(id)) + 2 end
        return cy
    end)
end

return W
