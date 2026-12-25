--============================================================================
-- HARMONIE - ROCK N ROLE 1.14.0: circles of their own in the skill tree tab
--
-- Skills that another mod brings (K.CIRCLES in RNR_Core.lua, first Lifestyle:
-- Hobbies) never stand on the wheel of the 33 professions: they get a circle
-- of their own, with a round button on the left to change over. The button is
-- only there while the mod is. Same rules as every skill: XP, AP, a press.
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
local function levelR(k) return FIRST + (k - 1) * STEP end

function W:circleNow()
    if not self.circle then return nil end
    for _, q in ipairs(K.circles()) do if q.id == self.circle then return q end end
    self.circle, self.sel = nil, nil
    return nil
end
function W:showCircle(id)
    if self.circle == id then return end
    self.circle, self.sel = id, nil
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
    return nil
end
function W:clickCircle(kind, what, at)
    if kind == "level" then self:clickLevel(what, at) elseif kind == "skill" then self:focusSkill(what) end
end

function W:drawCircle(g, st, q)
    WIN.placeWheel(self, g)
    local R, cx, cy = g.R, g.cx, g.cy
    self:setStencilRect(g.ax, g.ay, g.aw, g.ah)
    self:pic("wheel_own", cx - R, cy - R, R * 2, R * 2)
    local kind, what, at = self:underCircle(g)
    local thick = math.max(5, R * 0.016)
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
    self:txtC(fit(n > 0 and T("IGUI_RNR_ReadyN", tostring(n)) or T("IGUI_RNR_ReadyNone"), room), cx, cy + fh(S) + 2, n > 0 and COL.gold or COL.dim)
    self:clearStencilRect()
    local tip
    if kind == "level" then tip = self:levelTip(st, what, at)
    elseif kind == "skill" then tip = K.skillName(what) .. "  " .. T("IGUI_RNR_LvOf", tostring(K.lv(st, what))) .. "|" .. WIN.xpWords(st, what) .. (C.isReady(st, what) and "|" .. T("IGUI_RNR_CanLevel") or "") end
    self:hit(g.ax, g.ay, g.aw, g.ah, function(px, py) self:clickWheel(px, py) end, tip)
    self.hits[#self.hits].wheel = true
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
    self:txt(fit(T("IGUI_RNR_Ci_count", tostring(#q.list)), w - hh - 20), x + hh + 8, y + 9 + fh(L), q.rgb)
    local top = y + hh + 10
    self:scrolled("circle", x + 8, top, w - 12, y + h - top - 6, function(cy)
        for _, id in ipairs(q.list) do cy = self:drawSkill(x + 14, cy + 2, w - 30, st, id, C.rgbOf(id)) + 2 end
        return cy
    end)
end

return W
