--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the skill tree tab (client)
--
-- 33 lines go out from the middle, one for each skill, with ten round points
-- on each (level I to X). A raised line is white; from the last raised point
-- it lights up to the next one as the XP fills. Clicking that next point
-- raises the level (the server decides). Where two neighbouring lines meet
-- half way there is an ability of the profession that uses both skills: a
-- shape with 4, 5, 6, 8 or 12 corners at level 2, 4, 6, 8 or 10. Outside: the
-- owner's 33 characters, each in the colour of its profession.
-- Strength and Fitness are lines of the same kind outside the wheel, bent
-- around its left and right side.
--
-- The wheel at rest (grey lines, nothing raised) is ONE picture in two sizes;
-- only what is raised, open or ready is drawn over it, from places worked out
-- when the view changes. The places are in tools/rnr_wheel.json (K.WHEEL).
--============================================================================

require "HARMONIE_RNR/RNR_Kit"
local K = HARMONIE_RNR
local C = K.Client
local WIN = K.Window
local W, COL, T = WIN.Class, WIN.COL, K.T
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M, L = WIN.S, WIN.M, WIN.L

local Q = K.WHEEL
local N = #K.ORDER          -- the wheel; professions of a circle come after these
local STEP = 2 * math.pi / N
local GREY, GREYTEXT = { 0.42, 0.48, 0.58 }, { 0.36, 0.41, 0.50 }
local ZMAX = 3.6
-- the two outer lines: radius, size of a point, half the angle they span
local WING, WINGSIZE, WINGSPAN = 1.070, 0.076, 33
local WINGS = { { id = "Strength", side = -1 }, { id = "Fitness", side = 1, down = true } }
local function levelR(k) return Q.first + (k - 1) * Q.step end

-- names made once, not per frame
local ON, OF, SKPIC, FACEPIC = {}, {}, {}, {}
for k = 1, 10 do ON[k], OF[k] = "on_" .. k, "of_" .. k end
for i = 1, N do
    local pr = K.PROFS[i]
    FACEPIC[i], SKPIC[i] = "p_" .. pr.id, "sk_" .. K.ORDER[i]
end

-- ------------------------------------------------------------------ places
local function geometry(self, x, y, w, h)
    local g = self.geo
    if g and g.w == w and g.h == h and g.x == x and g.y == y then return g end
    g = { x = x, y = y, w = w, h = h }
    g.pw = math.floor(math.max(340, math.min(520, w * 0.255)))          -- right panel
    local room = w - g.pw - 12
    g.R0 = math.floor(math.min(room / (WING + WINGSIZE / 2) - 6, h) / 2)
    g.cx0 = x + math.floor(room / 2)
    g.cy0 = y + math.floor(h / 2)
    g.px = x + w - g.pw
    -- the part of the screen the wheel may use when it is bigger than its place
    g.ax, g.ay, g.aw, g.ah = 0, y - 11, g.px - 12, h + 24
    g.dir, g.mid = {}, {}
    g.lv, g.node, g.icon, g.num, g.face, g.arc, g.root = {}, {}, {}, {}, {}, {}, {}
    for i = 1, N do
        local a = -math.pi / 2 + (i - 1) * STEP
        g.dir[i] = { math.cos(a), math.sin(a) }
        g.mid[i] = { math.cos(a + STEP / 2), math.sin(a + STEP / 2) }
        g.lv[i], g.node[i], g.arc[i] = {}, {}, {}
        for k = 1, 10 do g.lv[i][k] = {} end
        for s = 1, 5 do g.node[i][s] = {} end
        g.icon[i], g.num[i], g.face[i], g.root[i] = {}, {}, {}, {}
        for q = 0, 3 do
            local b = a + STEP * (0.02 + 0.96 * q / 3)
            g.arc[i][q + 1] = { math.cos(b), math.sin(b) }
        end
    end
    -- from the bottom up: the start, level 1-10, the skill's symbol
    g.wing = {}
    for n, q in ipairs(WINGS) do
        local p = { pts = {}, dir = {} }
        for k = 0, 11 do
            local a = math.rad(k == 0 and WINGSPAN + 6 or (k == 11 and -WINGSPAN - 10.5 or WINGSPAN - (k - 1) * 2 * WINGSPAN / 9))
            p.pts[k], p.dir[k] = {}, { q.side * math.cos(a), math.sin(a) }
        end
        -- Fitness runs from the top down: level I on top, its symbol at the bottom
        if q.down then for k = 0, 11 do p.dir[k][2] = -p.dir[k][2] end end
        g.wing[n] = p
    end
    self.geo = g
    self.view, self.goal = { z = 1, x = 0, y = 0 }, { z = 1, x = 0, y = 0 }
    return g
end
-- the view glides to where it should be; the places follow
local function place(self, g)
    local v, t = self.view, self.goal
    if v.z ~= t.z or v.x ~= t.x or v.y ~= t.y then
        if self.drag or (math.abs(v.z - t.z) < 0.004 and math.abs(v.x - t.x) < 0.6 and math.abs(v.y - t.y) < 0.6) then
            v.z, v.x, v.y = t.z, t.x, t.y
        else
            local f = 0.30
            v.z, v.x, v.y = v.z + (t.z - v.z) * f, v.x + (t.x - v.x) * f, v.y + (t.y - v.y) * f
        end
    end
    local R, cx, cy = g.R0 * v.z, g.cx0 + v.x, g.cy0 + v.y
    if g.R == R and g.cx == cx and g.cy == cy then return end
    g.R, g.cx, g.cy = R, cx, cy
    local function put(p, d, r) p[1], p[2] = cx + d[1] * r * R, cy + d[2] * r * R end
    for i = 1, N do
        local d, m = g.dir[i], g.mid[i]
        for k = 1, 10 do put(g.lv[i][k], d, levelR(k)) end
        for s = 1, 5 do put(g.node[i][s], m, levelR(2 * s + 0.5)) end
        put(g.root[i], d, Q.hub + 0.006)
        put(g.icon[i], d, Q.icon)
        put(g.num[i], d, Q.num)
        put(g.face[i], m, Q.face)
    end
    for _, w in ipairs(g.wing) do for k = 0, 11 do put(w.pts[k], w.dir[k], WING) end end
end
-- keep the wheel over its place
local function keep(self)
    local g, t = self.geo, self.goal
    t.z = math.max(1, math.min(ZMAX, t.z))
    if t.z < 1.02 then t.z = 1 end
    local lim = g.R0 * (t.z - 1)
    local side = t.z > 1 and lim + g.R0 * 0.3 * t.z or 0          -- the outer lines can be reached too
    t.x, t.y = math.max(-side, math.min(side, t.x)), math.max(-lim, math.min(lim, t.y))
end
-- closer or further, around a point of the screen (else around the middle)
function W:zoom(z, mx, my)
    local g, t = self.geo, self.goal
    if not g then return end
    z = math.max(1, math.min(ZMAX, z))
    local dx, dy = (mx or g.cx0) - g.cx0, (my or g.cy0) - g.cy0
    t.x, t.y = dx - (dx - t.x) * z / t.z, dy - (dy - t.y) * z / t.z
    t.z = z
    keep(self)
end
-- bring a profession to the middle when the view is close
function W:look(i, z)
    local g, t = self.geo, self.goal
    if not g or not g.mid[i] then return end
    if z then t.z = z end
    if t.z < 1.05 then return end
    local r = g.R0 * t.z * 0.56
    t.x, t.y = -g.mid[i][1] * r, -g.mid[i][2] * r
    keep(self)
end
function W:goJob(i, abId)
    -- round and round in its own ring
    local a, b = K.ringOf(self.job)
    self:selectJob(i < a and b or i > b and a or i, abId)
    self:look(self.job)
end
function W:dragWheel(dx, dy)
    local t = self.goal
    if not t then return end
    t.x, t.y = t.x + dx, t.y + dy
    keep(self)
end

local function wedge(self, g, i, r0, r1, a, c)
    local v = g.arc[i]
    for q = 1, 3 do
        local p, s = v[q], v[q + 1]
        self:quad(g.cx + p[1] * r0, g.cy + p[2] * r0, g.cx + p[1] * r1, g.cy + p[2] * r1, g.cx + s[1] * r1, g.cy + s[2] * r1, g.cx + s[1] * r0, g.cy + s[2] * r0, a, c)
    end
end
-- what is under the mouse: "level" (skill id, k) / "node" (ability id) /
-- "skill" (id) / "face" (number) / "job" (number)
local function under(self, g, mx, my)
    mx, my = mx or self.mx or -1, my or self.my or -1
    if mx < g.ax or mx >= g.ax + g.aw or my < g.ay or my >= g.ay + g.ah then return nil end
    local R = g.R
    local dx, dy = mx - g.cx, my - g.cy
    local r = math.sqrt(dx * dx + dy * dy) / R
    if r < Q.hub then return nil end
    local a = math.atan2(dy, dx) + math.pi / 2
    if a < 0 then a = a + 2 * math.pi end
    local i, j = math.floor(a / STEP) % N + 1, math.floor(a / STEP + 0.5) % N + 1
    local function off(p) return math.sqrt((p[1] - mx) * (p[1] - mx) + (p[2] - my) * (p[2] - my)) end
    if r > 1.0 then
        for n, w in ipairs(g.wing) do
            for k = 1, 11 do
                if off(w.pts[k]) <= math.max(9, WINGSIZE * R * (k == 11 and 0.8 or 0.62)) then return k == 11 and "wing" or "level", WINGS[n].id, k end
            end
        end
    end
    if r > 1.02 then return nil end
    if r > 0.862 then return "face", i end
    if off(g.icon[j]) <= Q.iconSize * R * 0.55 then return "skill", K.ORDER[j] end
    local k = math.max(1, math.min(10, math.floor((r - Q.first) / Q.step + 0.5) + 1))
    local s = math.max(1, math.min(5, math.floor((r - levelR(2.5)) / (2 * Q.step) + 0.5) + 1))
    local pd = off(g.lv[j][k]) / math.max(7, Q.node[k] * R * 0.60)
    local ad = off(g.node[i][s]) / math.max(8, Q.abil[s] * R * 0.60)
    if pd <= 1 and pd <= ad then return "level", K.ORDER[j], k end
    if ad <= 1 then return "node", K.PROFS[i].abilities[s].id end
    if r <= Q.rim then return "job", i end
end

-- ------------------------------------------------------------------ words
local function xpWords(st, id)
    local lv = K.lv(st, id)
    if lv >= K.MAX then return T("IGUI_RNR_MaxLevel") end
    local have, need, extra = K.progress(st, id)
    local s = T("IGUI_RNR_XpOf", string.format("%.0f", math.floor(have + 0.001)), string.format("%.0f", need))
    if extra >= 1 then s = s .. "  " .. T("IGUI_RNR_Extra", string.format("%.0f", math.floor(extra))) end
    return s
end
function W:abilityState(st, abId)
    if st == C.st then return C.calc().state[abId] or "locked" end
    return C.abilityState(st, abId)
end
function W:condWords(conds, st)
    local s = ""
    for _, c in ipairs(conds) do
        s = s .. "|" .. (c.ok and "[/] " or "[x] ")
        if c.id == "xp" then s = s .. T(c.text, string.format("%.0f", math.floor(c.have or 0)), string.format("%.0f", c.need or 0))
        elseif c.id == "left" or c.id == "right" then s = s .. T(c.text, K.skillName(c.extra), tostring(c.need), tostring(c.have))
        elseif c.id == "before" then s = s .. T(c.text, C.abilityName(c.extra))
        elseif c.id == "ap" then s = s .. (c.extra == "paid" and T("IGUI_RNR_Cond_apPaid") or T(c.text, tostring(c.need), tostring(c.have)))
        elseif c.id == "items" then
            local l = {}
            for i, q in ipairs(c.extra or {}) do l[i] = K.Box.itemName(q.type) .. " " .. q.have .. "/" .. q.n end
            s = s .. T(c.text, table.concat(l, ", "))
        else s = s .. T(c.text, c.have, c.need) end
    end
    return s
end
-- a round point: what it is, whether it can be raised, where it leads
function W:levelTip(st, id, k)
    local lv = K.lv(st, id)
    local s = K.skillName(id) .. "  " .. T("IGUI_RNR_LvN", tostring(k)) .. "|"
    if k <= lv then s = s .. T("IGUI_RNR_LvDone")
    elseif not K.locked(id) then s = s .. T("IGUI_RNR_NotHeld")
    elseif k > lv + 1 then
        s = s .. T("IGUI_RNR_LvFirst", tostring(lv + 1))
        if K.apFor(id) then
            if K.apFree(st, id, k) then
            elseif K.apPaid(st, id, k) then s = s .. "|" .. T("IGUI_RNR_Cond_apPaid")
            elseif k == K.apFill(st, id) then s = s .. "|" .. T("IGUI_RNR_Ap_canFill", tostring(K.apNext(st))) end
        end
    else
        local ok, conds = K.levelCheck(st, id)
        s = s .. (ok and T("IGUI_RNR_LvPress") or T("IGUI_RNR_LevelTipNo") .. self:condWords(conds, st))
    end
    local at, before = K.profsOf(id)
    if at and k % 2 == 0 then
        s = s .. "|" .. T("IGUI_RNR_LvOpens", C.abilityName(K.PROFS[before].abilities[k / 2].id) .. ", " .. C.abilityName(K.PROFS[at].abilities[k / 2].id))
    end
    return s
end

-- ------------------------------------------------------------------ clicks
function W:clickLevel(id, k)
    local st = C.st
    local at, pr = K.INDEX[id], K.PROFS[self.job]
    if at and id ~= pr.left and id ~= pr.right then self:selectJob(at)
    elseif K.circleOf[id] and pr.circle and id ~= pr.left and id ~= pr.right then self:noJob() end
    -- the panel shows this point only. A press that would spend AP needs the
    -- point to be shown already: the first one never costs anything
    local again = self.sel ~= nil and self.sel.id == id and self.sel.k == k
    self.sel = { id = id, k = k }
    self.flash = { id = id, at = K.nowMs() }
    local lv = K.lv(st, id)
    if k <= lv then C.tell(K.skillName(id) .. "  " .. T("IGUI_RNR_LvN", tostring(k)) .. ": " .. T("IGUI_RNR_LvDone")); return end
    if not K.locked(id) then C.tell(T("IGUI_RNR_NotHeld")); return end
    if k > lv + 1 then C.tell(T("IGUI_RNR_LvFirst", tostring(lv + 1)), true); return end
    local ok = K.levelCheck(st, id)
    if ok and not again and not K.apSettled(st, id) then C.tell(T("IGUI_RNR_Nd_again", tostring(K.apNext(st))))
    elseif ok then C.tell(T("IGUI_RNR_Sent", K.skillName(id) .. "  " .. T("IGUI_RNR_LvN", tostring(lv + 1)))); C.send("level", { id = id, to = lv + 1 })
    else
        -- everything that is missing: XP, AP
        local _, conds = K.levelCheck(st, id)
        local miss = {}
        for _, c in ipairs(conds) do if not c.ok then miss[#miss + 1] = self:condWords({ c }, st):sub(6) end end
        C.tell(K.skillName(id) .. "  " .. table.concat(miss, "  +  "), true)
    end
end
function W:clickAbility(abId)
    local state = self:abilityState(C.st, abId)
    local a = K.ABILITY[abId]
    local again = self.sel ~= nil and self.sel.ab == abId
    self:selectJob(a.prof, abId)
    self.sel = { ab = abId }
    if state == "ready" and not again and K.abPrice(a) > 0 and not K.abPaid(C.st, abId) then C.tell(T("IGUI_RNR_Nd_again", tostring(K.abPrice(a))))
    elseif state == "ready" then C.tell(T("IGUI_RNR_Sent", C.abilityName(abId))); C.send("open", { ab = abId })
    elseif state == "locked" then
        -- the first thing that is missing
        local _, conds = K.abilityCheck(C.st, abId)
        for _, c in ipairs(conds) do
            if not c.ok then C.tell(C.abilityName(abId) .. ": " .. self:condWords({ c }, C.st):sub(6), true); break end
        end
    else C.tell(C.abilityName(abId) .. ": " .. T("IGUI_RNR_State_" .. state), state == "paused") end
end
-- a press on the wheel: looked up at the place of the press itself, never at
-- where the mouse was when the picture was last drawn (the game draws its
-- windows fewer times a second than it reads the mouse)
function W:clickWheel(x, y)
    local g = self.geo
    if not g or not C.st then return end
    local kind, what, at
    if self.circle then kind, what, at = self:underCircle(g, x, y) else kind, what, at = under(self, g, x, y) end
    K.log("Window", "click %.0f, %.0f: %s %s %s (zoom %.2f)", x, y, tostring(kind or "nothing"), tostring(what or ""), tostring(at or ""), self.view.z)
    if self.circle then return self:clickCircle(kind, what, at) end
    if kind == "level" then self:clickLevel(what, at)
    elseif kind == "node" then self:clickAbility(what)
    elseif kind == "skill" or kind == "wing" then self:focusSkill(what)
    elseif kind == "job" or kind == "face" then self:selectJob(what) end
end

-- ------------------------------------------------------------------ the wheel
-- one round face of the outer ring
function W:face(g, i, d, over, canOpen, sel)
    local p = g.face[i]
    d = sel and d * 1.22 or (over and d * 1.10 or d)
    local x, y = p[1] - d / 2, p[2] - d / 2
    if sel then
        local o = d * 1.42
        self:pic("glow", p[1] - o / 2, p[2] - o / 2, o, o, 0.9, K.PROFS[i].rgb)
        o = d * 1.07
        self:pic("disc", p[1] - o / 2, p[2] - o / 2, o, o, 1, COL.white)
    end
    self:pic(FACEPIC[i], x, y, d, d)
    if canOpen then
        local b = math.max(9, d * 0.24)
        self:pic("badge", p[1] + d * 0.24, y, b, b, 0.75 + 0.25 * self.pulse, COL.gold)
    end
end
function W:drawWheel(g, st)
    place(self, g)
    local R, cx, cy = g.R, g.cx, g.cy
    local close = self.view.z > 1
    local crisp = R > 1100                       -- closer than the big picture is sharp: draw the grey points too
    self:setStencilRect(g.ax, g.ay, g.aw, g.ah)
    self:pic(R <= 575 and "wheel_base" or "wheel_big", cx - R, cy - R, R * 2, R * 2)
    local kind, what, at = under(self, g)
    local x0, y0, x1, y1 = g.ax - R * 0.06, g.ay - R * 0.06, g.ax + g.aw + R * 0.06, g.ay + g.ah + R * 0.06
    local function seen(p) return not close or (p[1] > x0 and p[1] < x1 and p[2] > y0 and p[2] < y1) end
    local pr = K.PROFS[self.job]
    wedge(self, g, self.job, R * Q.hub, R * Q.rim, 0.20, pr.rgb)
    if (kind == "job" or kind == "face") and what ~= self.job then wedge(self, g, what, R * Q.hub, R * Q.rim, 0.10, K.PROFS[what].rgb) end

    -- the arms of the abilities: white when their side is high enough, in the
    -- profession's colour when the ability is open
    local lvOf = {}
    for i = 1, N do lvOf[i] = K.lv(st, K.ORDER[i]) end
    local arm = math.max(2.6, R * 0.0062)
    for i = 1, N do
        local p = K.PROFS[i]
        local j = i % N + 1
        for s = 1, 5 do
            local n, k = g.node[i][s], 2 * s
            if (lvOf[i] >= k or lvOf[j] >= k) and seen(n) then
                local on = self:abilityState(st, p.abilities[s].id) == "on"
                local c, al = on and p.rgb or COL.white, on and 1 or 0.80
                if lvOf[i] >= k then local q = g.lv[i][k]; self:beam(q[1], q[2], n[1], n[2], arm, al, c) end
                if lvOf[j] >= k then local q = g.lv[j][k]; self:beam(q[1], q[2], n[1], n[2], arm, al, c) end
            end
        end
    end
    -- the lines: white as far as they are raised, then as far as the XP goes
    local thick = math.max(3.4, R * 0.0105)
    for i, id in ipairs(K.ORDER) do
        local lv, a = lvOf[i], g.root[i]
        if lv > 0 then
            local b = g.lv[i][lv]
            self:beam(a[1], a[2], b[1], b[2], thick, 1, COL.white)
            a = b
        end
        if lv < K.MAX and K.locked(id) then
            local have, need = K.progress(st, id)
            local f = math.max(0, math.min(1, have / math.max(1, need)))
            local b = g.lv[i][lv + 1]
            self:beam(a[1], a[2], b[1], b[2], thick, 0.16 + 0.10 * self.pulse, COL.white)
            if f > 0.02 then self:beam(a[1], a[2], a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, thick, C.isReady(st, id) and 0.75 + 0.25 * self.pulse or 0.9, COL.white) end
        end
    end
    -- the round points
    for i, id in ipairs(K.ORDER) do
        local lv, c, ready = lvOf[i], C.rgbOf(id), C.isReady(st, id)
        local paid = K.apFor(id) and st.ap and st.ap.paid and st.ap.paid[id]
        for k = 1, (crisp or paid or kind == "level" and what == id) and 10 or math.min(10, lv + 1) do
            local p = g.lv[i][k]
            if seen(p) then
                local over = kind == "level" and what == id and at == k
                local d = Q.node[k] * R * (over and 1.30 or 1)
                if self.sel and self.sel.id == id and self.sel.k == k then
                    local o = d * 2.1
                    self:pic("glow", p[1] - o / 2, p[2] - o / 2, o, o, 1, COL.white)
                    d = d * 1.25
                end
                if k <= lv then self:pic(ON[k], p[1] - d / 2, p[2] - d / 2, d, d, 1, c)
                elseif k == lv + 1 then
                    if ready then
                        local o = d * (1.9 + 0.5 * self.pulse)
                        self:pic("glow", p[1] - o / 2, p[2] - o / 2, o, o, 0.95, c)
                        d = d * 1.18
                    end
                    self:pic(OF[k], p[1] - d / 2, p[2] - d / 2, d, d, 1, ready and COL.white or paid and paid[k] and COL.gold or COL.sub)
                elseif paid and paid[k] then self:pic(OF[k], p[1] - d / 2, p[2] - d / 2, d, d, 1, over and COL.white or COL.gold)
                elseif crisp or over then self:pic(OF[k], p[1] - d / 2, p[2] - d / 2, d, d, 1, over and COL.dim or GREY) end
            end
        end
    end
    -- the abilities
    for i = 1, N do
        local p = K.PROFS[i]
        for s, a in ipairs(p.abilities) do
            local q = g.node[i][s]
            if seen(q) then
                local state = self:abilityState(st, a.id)
                local chosen = self.abil == a.id
                local over = kind == "node" and what == a.id
                local d = Q.abil[s] * R * ((over or chosen) and 1.45 or 1.16)
                if state == "on" or state == "paused" then
                    local o = d * 1.5
                    if chosen or over then self:pic("glow", q[1] - o / 2, q[2] - o / 2, o, o, 0.8, COL.white)
                    elseif state == "on" then self:pic("glow", q[1] - o / 2, q[2] - o / 2, o, o, 0.6, p.rgb) end
                    self:pic(WIN.artOf(a), q[1] - d / 2, q[2] - d / 2, d, d, 1, WIN.tintOf(state))
                elseif state == "ready" then
                    local o = d * (1.8 + 0.5 * self.pulse)
                    self:pic("glow", q[1] - o / 2, q[2] - o / 2, o, o, 0.95, p.rgb)
                    d = d * 1.12
                    self:pic(WIN.artOf(a), q[1] - d / 2, q[2] - d / 2, d, d, 1, COL.white)
                elseif crisp or chosen or over or K.abPaid(st, a.id) then
                    self:pic(WIN.artOf(a), q[1] - d / 2, q[2] - d / 2, d, d, 1, WIN.tintOf((chosen or over) and "on" or state))
                end
                -- filled with AP, not open yet
                if state ~= "on" and state ~= "paused" and K.abPaid(st, a.id) then self:icon("ap", q[1] + d * 0.12, q[2] + d * 0.12, d * 0.45) end
            end
        end
    end
    -- the skill at the end of its line, with its level
    local ds = Q.iconSize * R
    for i, id in ipairs(K.ORDER) do
        local p = g.icon[i]
        if seen(p) then
            local ready, mine = C.isReady(st, id), id == pr.left or id == pr.right
            local c = C.rgbOf(id)
            local d = (mine or (kind == "skill" and what == id)) and ds * 1.12 or ds
            self:pic("cap", p[1] - d / 2, p[2] - d / 2, d, d, 1, (ready or mine) and COL.white or c)
            local q = d * 0.84       -- the symbol fills its frame and always keeps the colour of its place
            self:pic(SKPIC[i], p[1] - q / 2, p[2] - q / 2, q, q, 1, c)
            local n = g.num[i]
            self:txtC(lvOf[i], n[1], n[2] - fh(S) / 2, (ready or mine) and COL.white or COL.dim)
            if ready then
                local b = math.max(9, d * 0.30)
                self:pic("badge", p[1] + d * 0.22, p[2] - d * 0.5, b, b, 1, COL.badge)
            end
        end
    end
    -- the 33 characters; the chosen one last, over its neighbours
    local fs = Q.faceSize * R
    local canOpen = C.calc().job
    for i = 1, N do
        if i ~= self.job and seen(g.face[i]) then self:face(g, i, fs, kind == "face" and what == i, canOpen[i]) end
    end
    if seen(g.face[self.job]) then self:face(g, self.job, fs, false, canOpen[self.job], true) end
    for n, w in ipairs(g.wing) do self:drawWing(g, w, st, WINGS[n].id, kind == "level" and what == WINGS[n].id and at or nil) end
    -- the middle
    local room = R * Q.hub * 1.75
    local y = cy - (fh(L) + fh(S) * 2 + 6) / 2
    self:txtC(T("IGUI_RNR_OpenOf", tostring(C.calc().openN), tostring(K.countOf(K.ABILITY))), cx, y, COL.text, L)
    self:txtC(fit(T("IGUI_RNR_OpenLabel"), room), cx, y + fh(L) + 1, COL.dim)
    local ready = C.calc().readyN
    self:txtC(fit(ready > 0 and T("IGUI_RNR_ReadyN", tostring(ready)) or T("IGUI_RNR_ReadyNone"), room), cx, y + fh(L) + fh(S) + 5, ready > 0 and COL.gold or COL.dim)
    self:clearStencilRect()

    local tip
    if kind == "level" then
        tip = self:levelTip(st, what, at)
    elseif kind == "wing" then
        tip = K.skillName(what) .. "  " .. T("IGUI_RNR_LvOf", tostring(K.lv(st, what))) .. "|" .. xpWords(st, what) .. "|" .. T("IGUI_RNR_About_" .. what)
    elseif kind == "skill" then
        tip = K.skillName(what) .. "  " .. T("IGUI_RNR_LvOf", tostring(K.lv(st, what))) .. "|" .. xpWords(st, what) .. (C.isReady(st, what) and "|" .. T("IGUI_RNR_CanLevel") or "")
    elseif kind == "node" then
        local a = K.ABILITY[what]
        local state = self:abilityState(st, what)
        tip = C.abilityName(what) .. "|" .. C.profName(a.prof) .. "  " .. T("IGUI_RNR_LvN", tostring(a.lv)) .. "  -  " .. T("IGUI_RNR_State_" .. state) .. "|" .. C.abilityFacts(a) .. "|" .. K.desc(what) .. "|" .. C.quote(what)
        if not K.works(what) then tip = tip .. "|" .. T("IGUI_RNR_NoEffectYet") end
        if state == "ready" then tip = tip .. "|" .. T("IGUI_RNR_NodeOpen")
        elseif state == "locked" then
            local _, conds = K.abilityCheck(st, what)
            tip = tip .. self:condWords(conds, st)
        end
    elseif kind == "job" or kind == "face" then
        local q = K.PROFS[what]
        tip = C.profName(what) .. "  " .. T("IGUI_RNR_LvOf", tostring(K.profLevel(st, what))) .. "|" .. K.skillName(q.left) .. " " .. K.lv(st, q.left) .. " + " .. K.skillName(q.right) .. " " .. K.lv(st, q.right)
        if canOpen[what] then tip = tip .. "|" .. T("IGUI_RNR_FaceReady") end
        if kind == "face" then tip = tip .. "|" .. C.whoTip(what) end
    end
    self:hit(g.ax, g.ay, g.aw, g.ah, function(px, py) self:clickWheel(px, py) end, tip)
    self.hits[#self.hits].wheel = true
    if kind == "node" then self.hits[#self.hits].art = WIN.artOf(K.ABILITY[what]) end
end

-- ------------------------------------------------------------------ the level button (one place for all of them)
function W:levelButton(x, y, w, st, id, c)
    local lv = K.lv(st, id)
    if not K.locked(id) then
        self:txt(fit(T("IGUI_RNR_NotHeld"), w), x, y + 5, COL.dim)
        return fh(S) + 10
    end
    if lv >= K.MAX then return 0 end
    local ok, conds = K.levelCheck(st, id)
    local label = T("IGUI_RNR_LevelTo", tostring(lv + 1))
    -- what this press costs
    local cost = not K.apSettled(st, id) and "  " .. T("IGUI_RNR_Ap_n", tostring(K.apNext(st))) or ""
    if tw(label .. cost) > w - fh(S) - 14 then label = T("IGUI_RNR_LvN", tostring(lv + 1)) end
    label = label .. cost
    local _, h = self:button(x, y, label, ok and function() C.send("level", { id = id, to = lv + 1 }) end or nil,
        { w = w, gold = true, col = c, icon = "up", tip = ok and T("IGUI_RNR_LevelTip", K.skillName(id), tostring(lv + 1)) .. (cost ~= "" and "|" .. T("IGUI_RNR_Ap_tipPay", tostring(K.apNext(st)), tostring(K.apHave(st) - K.apNext(st))) or "") or T("IGUI_RNR_LevelTipNo") .. self:condWords(conds, st) })
    return h
end

-- ------------------------------------------------------------------ Strength / Fitness: the two outer lines
function W:drawWing(g, w, st, id, overK)
    local lv, ready, c = K.lv(st, id), C.isReady(st, id), C.rgbOf(id)
    local R, p = g.R, w.pts
    local d0, thick = WINGSIZE * R, math.max(4.5, R * 0.0135)
    for k = 0, 10 do self:beam(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2], thick * 0.8, 0.55, GREY) end
    for k = 0, lv - 1 do self:beam(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2], thick, 1, COL.white) end
    if lv < K.MAX and K.locked(id) then
        local have, need = K.progress(st, id)
        local f = math.max(0, math.min(1, have / math.max(1, need)))
        local a, b = p[lv], p[lv + 1]
        self:beam(a[1], a[2], b[1], b[2], thick, 0.16 + 0.10 * self.pulse, COL.white)
        if f > 0.02 then self:beam(a[1], a[2], a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, thick, ready and 0.75 + 0.25 * self.pulse or 0.9, COL.white) end
    end
    local paid = K.apFor(id) and st.ap and st.ap.paid and st.ap.paid[id] or nil
    for k = 1, 10 do
        local x, y, d = p[k][1], p[k][2], d0 * (overK == k and 1.18 or 1)
        if self.sel and self.sel.id == id and self.sel.k == k then
            local o = d * 2.0
            self:pic("glow", x - o / 2, y - o / 2, o, o, 1, COL.white)
            d = d * 1.15
        end
        if k <= lv then self:pic(ON[k], x - d / 2, y - d / 2, d, d, 1, c)
        else
            local go = ready and k == lv + 1
            if go then
                local o = d * (1.8 + 0.5 * self.pulse)
                self:pic("glow", x - o / 2, y - o / 2, o, o, 0.95, c)
            end
            self:pic(OF[k], x - d / 2, y - d / 2, d, d, 1, go and COL.white or paid and paid[k] and COL.gold or (k == lv + 1 and COL.sub or GREYTEXT))
        end
    end
    local x, y, d = p[11][1], p[11][2], Q.iconSize * R * 1.35
    self:pic("cap", x - d / 2, y - d / 2, d, d, 1, ready and COL.white or c)
    self:pic("sk_" .. id, x - d * 0.42, y - d * 0.42, d * 0.84, d * 0.84, 1, c)
    if ready then
        local b = math.max(10, d * 0.28)
        self:pic("badge", x + d * 0.22, y - d * 0.5, b, b, 1, COL.badge)
    end
end
-- name, level, XP and the button: in the free corner beside the line's symbol,
-- always in the same place, also when the view is close
function W:wingWords(g, st, q)
    local id, lv, ready = q.id, K.lv(st, q.id), C.isReady(st, q.id)
    local c = C.rgbOf(id)
    local have, need, extra = K.progress(st, id)
    local h = fh(M) + fh(S) * 2 + (lv < K.MAX and fh(S) + 18 or 4) + (extra >= 1 and lv < K.MAX and fh(S) or 0)
    -- as wide as the corner is: up to the round edge, or up to the symbol
    local R, foot = g.R0, g.y + h
    local dy = (g.cy0 - foot) / R
    local reach = dy < 1 and math.sqrt(1 - math.min(1, dy * dy)) or 0
    local mark = g.wing[1].dir[11]
    if foot > g.cy0 + mark[2] * WING * R - Q.iconSize * R * 0.7 then reach = math.max(reach, -mark[1] * WING + Q.iconSize * 0.7) end
    local ww = math.floor(math.max(96, math.min(220, g.cx0 - reach * R - g.x - 8)))
    local left = q.side < 0
    local x = left and g.x or g.px - 16 - ww
    local y = g.y
    if self.view.z > 1 then self:rect(x - 6, y - 4, ww + 12, h + 8, 0.82, COL.bg) end
    local function put(s, col, f)
        s = fit(s, ww, f)
        if left then self:txt(s, x, y, col, f) else self:txtR(s, x + ww, y, col, f) end
        y = y + fh(f or S)
    end
    self:hit(x, y, ww, fh(M) + fh(S) * 2, nil, K.skillName(id) .. "|" .. T("IGUI_RNR_About_" .. id), true)
    put(K.skillName(id), c, tw(K.skillName(id), M) <= ww and M or S)
    put(T("IGUI_RNR_LvOf", tostring(lv)), ready and COL.white or COL.dim)
    if lv >= K.MAX then put(T("IGUI_RNR_MaxLevel"), COL.good); return end
    local s = T("IGUI_RNR_XpOf", string.format("%.0f", math.floor(have + 0.001)), string.format("%.0f", need))
    if tw(s) > ww then s = string.format("%.0f / %.0f", math.floor(have + 0.001), need) end
    put(s, ready and COL.white or COL.dim)
    if extra >= 1 then put(T("IGUI_RNR_Extra", string.format("%.0f", math.floor(extra))), COL.extra) end
    self:levelButton(x, y + 4, ww, st, id, c)
end

-- taking AP back: from the highest filled point of a skill, or from an ability.
-- -> what the press does (nil: nothing to take), its tip, pressed once already?
function W:backOf(st, id, abId)
    local key, fn, tip, ask
    if abId then
        local a = K.ABILITY[abId]
        if not K.abPaid(st, abId) then return nil, T("IGUI_RNR_Why_apNone"), false end
        local back = tostring(K.abBack(a, st))
        key = abId
        fn = function() C.send("apBack", { ab = abId }) end
        tip = T("IGUI_RNR_Ap_backAb", C.abilityName(abId), back) .. (K.opened(st, abId) and "|" .. T("IGUI_RNR_Ap_backClose") or "")
        ask = T("IGUI_RNR_Ap_sureAb", C.abilityName(abId), back)
    else
        local top, back = K.apTop(st, id), tostring(K.apBack(st))
        if not top then return nil, T("IGUI_RNR_Why_apNone"), false end
        key = id .. top
        fn = function() C.send("apBack", { id = id, to = top }) end
        tip = T("IGUI_RNR_Ap_back", K.skillName(id), tostring(top), back)
        if top == K.lv(st, id) and top > K.lv({ lv = st.start }, id) then tip = tip .. "|" .. T("IGUI_RNR_Ap_backDown", tostring(top - 1)) end
        ask = T("IGUI_RNR_Ap_sure", K.skillName(id), tostring(top), back)
    end
    local sure = self.apSure ~= nil and self.apSure.key == key and K.nowMs() - self.apSure.at <= 4000
    return function()
        if sure then self.apSure = nil; return fn() end
        self.apSure = { key = key, at = K.nowMs() }
        C.tell(ask, true)
    end, tip .. "|" .. T("IGUI_RNR_Ap_twice"), sure
end

-- ------------------------------------------------------------------ AP: fill the next point early, take the last one back (two presses)
function W:apButtons(x, y, d, st, id)
    local k = K.apFill(st, id)
    local price, have = K.apNext(st), K.apHave(st)
    local can = k ~= nil and have >= price
    self:iconButton(x, y, d, "ap", can and function() C.send("apFill", { id = id, to = k }) end or nil,
        k and T("IGUI_RNR_Ap_fill", K.skillName(id), tostring(k), tostring(price)) .. "|" .. T(can and "IGUI_RNR_Ap_fillTip" or "IGUI_RNR_Ap_short", tostring(have)) or T("IGUI_RNR_Why_apFull"))
    local fn, tip, sure = self:backOf(st, id)
    self:iconButton(x + d + 5, y, d, "apback", fn, tip)
    if sure then self:frame(x + d + 3, y - 2, d + 4, d + 4, 0.4 + 0.6 * self.pulse, COL.bad) end
end

-- ------------------------------------------------------------------ one skill in the right panel
function W:drawSkill(x, y, w, st, id, c)
    local lv, ready = K.lv(st, id), C.isReady(st, id)
    local top = y
    local fl = self.flash and self.flash.id == id and K.nowMs() - self.flash.at < 1600
    local h = fh(M) + 14 + 8 + 4 + fh(S) + 4 + fh(S) + 10 + 10
    if fl then self:rect(x - 6, y - 4, w + 12, h, 0.12 + 0.12 * self.pulse, c) end
    self:pic("sk_" .. id, x, y, fh(M), fh(M), 1, c)
    self:txt(fit(K.skillName(id), w - fh(M) - 90, M), x + fh(M) + 8, y, COL.text, M)
    self:txtR(T("IGUI_RNR_LvOf", tostring(lv)), x + w, y + (fh(M) - fh(S)) / 2, ready and COL.white or COL.dim)
    y = y + fh(M) + 4
    self:pips(x, y, w, 8, lv, c, ready, K.apFor(id) and st.ap and st.ap.paid and st.ap.paid[id] or nil)
    y = self:xpBar(x, y + 13, w, st, id, c) + 2
    if lv < K.MAX then
        local bw = math.floor(w * 0.46)
        self:levelButton(x, y, bw, st, id, c)
        -- what the next level opens, before pressing
        local gain = K.nextGain(st, id)
        local gx, gd = x + bw + 12, fh(S) + 10
        local edge = x + w
        if K.apFor(id) then edge = x + w - 2 * gd - 11; self:apButtons(edge + 6, y, gd, st, id) end
        self:icon("more", gx, y + 3, gd - 6, #gain > 0 and 1 or 0.35)
        self:hit(gx, y, gd, gd, nil, T(#gain > 0 and "IGUI_RNR_GainTip" or "IGUI_RNR_GainNone"), true)
        gx = gx + gd
        for _, q in ipairs(gain) do
            if gx + gd <= edge then
                local a, need = K.ABILITY[q.ab], q
                self:artTile(gx, y, gd, a, q.otherOk and "ready" or "locked", { fn = function() self:selectJob(a.prof, a.id) end,
                    tip = function() return C.abilityTip(a.id) .. (need.otherOk and "" or "|" .. T("IGUI_RNR_GainNeeds", C.abilityName(a.id), K.skillName(need.other), tostring(a.lv))) end })
                gx = gx + gd + 6
            end
        end
    elseif K.apFor(id) then self:apButtons(x + w - 2 * (fh(S) + 10) - 5, y, fh(S) + 10, st, id) end
    return top + h
end

-- ------------------------------------------------------------------ the right panel
function W:drawPanel(g, st)
    local x, y, w, h = g.px, g.y, g.pw, g.h
    local i = self.job
    local pr = K.PROFS[i]
    local c = pr.rgb
    local sel = self.sel
    if sel then return self:drawNode(x, y, w, h, st, sel) end
    self:card(x, y, w, h)
    self:hit(x, y, w, h, nil, nil, true)
    -- head: a tall one with the big picture when the panel has room for it,
    -- else a low one with the round face
    local base = fh(L) + fh(S) + 18
    local need = 2 * (fh(M) + fh(S) * 2 + 50) + 20 + fh(S) * 5 + 200
    local spare = h - base - need
    local tall = spare >= 60
    local hh = tall and math.floor(math.min(base + spare, 210, w * 0.46)) or base
    if hh < base + 40 then tall, hh = false, base end
    self:rect(x + 1, y + 1, w - 2, hh, 0.20, c)
    local bs = fh(S) + 10
    local pinned = C.pin() == i
    local function pinIt()
        C.setPref("pin", not pinned and i or nil)
        C.gen = C.gen + 1
        C.tell(T(pinned and "IGUI_RNR_Unpinned" or "IGUI_RNR_Pinned", C.profName(i)))
    end
    local lvl = T("IGUI_RNR_ProfLevel", tostring(K.profLevel(st, i)))
    local num = string.format("%02d", i) .. (pr.en ~= C.profName(i) and "  " .. pr.en or "")
    -- a long name gets smaller letters before it is cut
    local function nameFont(room)
        for _, f in ipairs({ L, M }) do if tw(C.profName(i), f) <= room then return f end end
        return S
    end
    local function buttons(bx, by, low)
        self:button(bx, by, "", function() self:goJob(i - 1) end, { w = bs, h = bs, icon = "left", tip = T("IGUI_RNR_PrevTip") })
        self:button(bx + bs + 4, by, "", function() self:goJob(i + 1) end, { w = bs, h = bs, icon = "right", tip = T("IGUI_RNR_NextTip") })
        local px, py = bx + 2 * bs + 8, by
        if low then px, py = bx + bs + 4, by + bs + 3 end
        self:button(px, py, "", pinIt, { w = bs, h = bs, icon = "pin", gold = pinned, col = c, tip = T("IGUI_RNR_PinTip") })
    end
    if tall then
        local p = hh - 1
        self:pic("pic_" .. pr.id, x + w - 1 - p, y + 1, p, p)
        self:hit(x + w - 1 - p * 0.8, y + 1, p * 0.8, p, nil, C.whoTip(i))
        local room = w - 16 - p * 0.80
        local ty = y + 10
        self:txt(fit(num, room), x + 16, ty, c)
        ty = ty + fh(S) + 1
        local f, name = nameFont(room), C.profName(i)
        self:txt(fit(name, room, f), x + 16, ty + (fh(L) - fh(f)) / 2, COL.text, f)
        ty = ty + fh(L) + 2
        self:txt(fit(lvl, room), x + 16, ty, c)
        if ty + fh(S) * 2 + 3 <= y + hh - bs - 12 then self:txt(fit(C.whoName(i), room), x + 16, ty + fh(S) + 2, COL.dim) end
        buttons(x + 16, y + hh - bs - 8)
    else
        local p = hh - 12
        self:pic("p_" .. pr.id, x + 10, y + 7, p, p)
        self:hit(x + 10, y + 7, p, p, nil, C.whoTip(i))
        local tx = x + 18 + p
        local bx = x + w - 2 * bs - 12
        local f, name = nameFont(bx - tx - 6), C.profName(i)
        self:txt(fit(name, bx - tx - 6, f), tx, y + 7 + (fh(L) - fh(f)) / 2, COL.text, f)
        self:txt(fit(lvl .. "  " .. num, bx - tx - 6), tx, y + 9 + fh(L), c)
        buttons(bx, y + math.max(3, math.floor((hh - 2 * bs - 3) / 2) + 1), true)
    end
    self:rect(x + 1, y + 1, 4, hh, 1, c)
    local cy = y + hh + 10
    local ix, iw = x + 14, w - 28
    cy = self:drawSkill(ix, cy, iw, st, pr.left, c)
    cy = self:drawSkill(ix, cy, iw, st, pr.right, c)
    self:rect(ix, cy - 2, iw, 1, 1, COL.line)
    cy = cy + 4
    -- the five abilities: their pictures, everything else on the mouse
    if not self.abil or K.ABILITY[self.abil].prof ~= i then
        -- first the one that can be opened, else the first not opened
        self.abil = pr.abilities[1].id
        for k = 5, 1, -1 do if not K.opened(st, pr.abilities[k].id) then self.abil = pr.abilities[k].id end end
    end
    local left = y + h - cy
    local d = math.floor(math.max(34, math.min(76, (iw - 32) / 5, left * 0.28)))
    local gap = math.floor((iw - d * 5) / 4)
    for k, a in ipairs(pr.abilities) do
        local aid = a.id
        self:artTile(ix + (k - 1) * (d + gap), cy + 3, d, a, self:abilityState(st, aid), { sel = self.abil == aid, type = d >= 48, fn = function() self.abil = aid end })
        self:txtC(tostring(a.lv), ix + (k - 1) * (d + gap) + d / 2, cy + d + 5, self.abil == aid and COL.gold or COL.sub)
    end
    cy = cy + d + fh(S) + 12
    self:drawAbility(ix, cy, iw, y + h - cy - 8, st, K.ABILITY[self.abil], c)
end
-- the chosen ability in a zone of its own
-- a condition in a few letters
function W:condShort(q)
    if q.id == "before" then return C.abilityName(q.extra) end
    if q.id == "ap" then return q.extra == "paid" and T("IGUI_RNR_Cond_apPaid") or T("IGUI_RNR_Ap_n", tostring(q.need)) end
    if q.id == "items" then return T("IGUI_RNR_Nd_items") end
    return K.skillName(q.extra) .. " " .. tostring(q.have) .. "/" .. tostring(q.need)
end
-- the one thing that can be done with an ability now: { label, function, icon, tip }
function W:abilityAct(st, a, state)
    local open = state == "on" and C.windowOf(a.id) or nil
    if state == "ready" then
        local cost = K.apOn() and not K.abPaid(st, a.id) and K.abPrice(a) or 0
        return { T("IGUI_RNR_Open") .. (cost > 0 and "  " .. T("IGUI_RNR_Ap_n", tostring(cost)) or ""), function() C.send("open", { ab = a.id }) end, "ic_unlock",
            T("IGUI_RNR_OpenTip") .. (cost > 0 and "|" .. T("IGUI_RNR_Ap_tipPay", tostring(cost), tostring(K.apHave(st) - cost)) or "") }
    elseif open and #C.lackOf(a.id, state) > 0 then return { T("IGUI_RNR_Hb_Open"), nil, "ic_tool", C.lackTip(C.lackOf(a.id, state)) }
    elseif open then return { T(K.FX.DEF[a.id].window == "herbs" and "IGUI_RNR_Hb_Open" or "IGUI_RNR_OpenWindow"), open, "ic_tool", T("IGUI_RNR_OpenWindowTip") }
    elseif state == "on" and K.isHotbar(a) and K.works(a.id) then
        for s = 1, K.SLOTS do if st.eq[s] == a.id then return nil end end
        return { T("IGUI_RNR_ToSlot"), function() self.pick = a.id; self:setTab("active") end, "ic_press", T("IGUI_RNR_ToSlotTip") }
    end
    return nil
end

-- ------------------------------------------------------------------ one point alone: the right side after a press on the wheel
-- what it needs: a row for each condition
function W:needRows(x, y, w, rows)
    local rh = fh(S) + 24
    for _, q in ipairs(rows) do
        self:tile(x, y, w, rh, q[1], q[2], { badge = q.ok and "yes" or nil, c = q.ok and COL.good or COL.text, bar = q.bar, bc = q.ok and COL.good or COL.gold, tip = q.tip })
        y = y + rh + 5
    end
    return y
end
function W:condRow(q, st)
    local tip = self:condWords({ q }, st):sub(6)
    if q.id == "ap" then return { "ap", tip, ok = q.ok, tip = T("IGUI_RNR_Ap_stays"), bar = q.extra ~= "paid" and math.min(1, q.have / math.max(1, q.need)) or nil } end
    if q.id == "xp" then return { "xp", tip, ok = q.ok, tip = tip, bar = math.min(1, math.max(0, q.have) / math.max(1, q.need)) } end
    if q.id == "items" then return { "bag", tip, ok = q.ok, tip = tip } end
    if q.id == "before" then return { "gem", tip, ok = q.ok, tip = tip } end
    return { "level", tip, ok = q.ok, tip = tip, bar = q.need and math.min(1, q.have / math.max(1, q.need)) or nil }
end
function W:drawNode(x, y, w, h, st, sel)
    local a = sel.ab and K.ABILITY[sel.ab]
    local id, k = sel.id, sel.k
    local c = a and K.PROFS[a.prof].rgb or C.rgbOf(id)
    local lv = id and K.lv(st, id) or 0
    self:card(x, y, w, h)
    self:hit(x, y, w, h, nil, nil, true)
    -- head: the point large, its name, where it stands; back to the profession
    local d = math.floor(math.max(72, math.min(128, h * 0.15, w * 0.3)))
    local hh = d + 20
    self:rect(x + 1, y + 1, w - 2, hh, 0.20, c)
    self:rect(x + 1, y + 1, 4, hh, 1, c)
    local state = a and self:abilityState(st, a.id) or k <= lv and "on" or k == lv + 1 and C.isReady(st, id) and "ready" or "locked"
    if a then self:pic(WIN.artOf(a), x + 14, y + 10, d, d, 1, state == "paused" and WIN.tintOf(state) or COL.white)
    else self:pic((k <= lv and ON or OF)[k], x + 14, y + 10, d, d, 1, k <= lv and c or state == "ready" and COL.white or K.apPaid(st, id, k) and COL.gold or COL.sub) end
    -- back to the profession, or to all skills of a circle
    local job, own = self.job, self.job <= N and id and K.circleOf[id]
    local face = fh(S) * 2 + 8
    local bx, by = x + w - face - 10, y + 10
    self:pic(own and own.face or "p_" .. K.PROFS[job].id, bx, by, face, face, 1, own and own.rgb or nil)
    self:frame(bx, by, face, face, 1, self:over(bx, by, face, face) and COL.white or own and own.rgb or K.PROFS[job].rgb)
    self:hit(bx, by, face, face, function() self.sel = nil end, (own and T("IGUI_RNR_Ci_" .. own.id) or C.profName(job)) .. "|" .. T("IGUI_RNR_Nd_over"), true)
    local tx = x + d + 26
    local room = bx - tx - 8
    local name = a and C.abilityName(a.id) or K.skillName(id)
    local f = tw(name, L) <= room and L or tw(name, M) <= room and M or S
    local ty = y + 12
    self:txt(fit(name, room, f), tx, ty, COL.text, f)
    ty = ty + fh(f) + 2
    self:txt(fit(a and C.profName(a.prof) .. "  " .. T("IGUI_RNR_LvN", tostring(a.lv)) or T("IGUI_RNR_LvN", tostring(k)), room), tx, ty, c)
    ty = ty + fh(S) + 4
    local word = a and T("IGUI_RNR_State_" .. state) or state == "on" and T("IGUI_RNR_LvDone") or state == "ready" and T("IGUI_RNR_Legend_ready") or K.apPaid(st, id, k) and T("IGUI_RNR_Legend_paid") or T("IGUI_RNR_Legend_locked")
    self:icon(state == "on" and "yes" or state == "ready" and "unlock" or state == "paused" and "wait" or "lock", tx, ty, fh(S))
    self:txt(fit(word, x + w - tx - fh(S) - 14), tx + fh(S) + 5, ty, state == "on" and COL.good or state == "ready" and COL.white or state == "paused" and COL.bad or COL.dim)
    -- the buttons, from the bottom up
    local bh = fh(S) + 14
    local foot = y + h - 10
    local zx, zw = x + 8, w - 16
    local function press(label, fn, icon, tip, gold, red)
        foot = foot - bh
        self:button(zx, foot, label, fn, { w = zw, h = bh, gold = gold, col = c, icon = icon, tip = tip })
        if red then self:frame(zx - 1, foot - 1, zw + 2, bh + 2, 0.4 + 0.6 * self.pulse, COL.bad) end
        foot = foot - 6
    end
    if K.apOn() and (a and K.abPaid(st, a.id) or id and k == K.apTop(st, id)) then
        local fn, tip, sure = self:backOf(st, id, a and a.id)
        press(T("IGUI_RNR_Nd_back", tostring(a and K.abBack(a, st) or K.apBack(st))), fn, "ic_apback", tip, false, sure)
    end
    if a then
        local bt = self:abilityAct(st, a, state)
        if bt then press(bt[1], bt[2], bt[3], bt[4], true)
        elseif state == "locked" and K.apOn() and not K.abPaid(st, a.id) then
            local can = K.apHave(st) >= K.abPrice(a)
            press(T("IGUI_RNR_Nd_fill", tostring(K.abPrice(a))), can and function() C.send("apFill", { ab = a.id }) end or nil, "ic_ap", T(can and "IGUI_RNR_Nd_fillAbTip" or "IGUI_RNR_Ap_short", tostring(K.apHave(st))))
        end
    elseif k > lv then
        if k == lv + 1 then foot = foot - bh; self:levelButton(zx, foot, zw, st, id, c); foot = foot - 6 end
        if k == K.apFill(st, id) and K.apFor(id) and state ~= "ready" then
            local can = K.apHave(st) >= K.apNext(st)
            press(T("IGUI_RNR_Nd_fill", tostring(K.apNext(st))), can and function() C.send("apFill", { id = id, to = k }) end or nil, "ic_ap", T(can and "IGUI_RNR_Ap_fillTip" or "IGUI_RNR_Ap_short", tostring(K.apHave(st))))
        end
    end
    -- what it does / what it leads to
    local cy = y + hh + 10
    if a then
        local ls = WIN.wrap(K.desc(a.id), zw - 18, S)
        local chipsH = self:chipsH(zw - 18, C.factChips(a))
        local qh = self:quoteH(zw - 18, a) + 8
        local ix, iy, iw = self:zone(zx, cy, zw, WIN.ZONE() + chipsH + #ls * (fh(S) + 1) + 6 + qh, WIN.typeIcon(a), T("IGUI_RNR_Nd_does"), { col = K.isUlt(a) and COL.gold or c })
        iy = self:chips(ix, iy, iw, C.factChips(a)) + 3
        for i, l in ipairs(ls) do self:txt(l, ix, iy + (i - 1) * (fh(S) + 1), COL.text) end
        self:quote(ix, iy + #ls * (fh(S) + 1) + 8, iw, a)
        cy = cy + WIN.ZONE() + chipsH + #ls * (fh(S) + 1) + 16 + qh
    end
    -- what it needs (nothing any more once it is there)
    local rows = {}
    if a then
        if state == "locked" or state == "ready" then
            local _, conds = K.abilityCheck(st, a.id)
            for i, q in ipairs(conds) do rows[i] = self:condRow(q, st) end
        elseif state == "paused" then rows[1] = { "wait", WIN.pausedWhy(a), tip = WIN.pausedWhy(a) } end
    elseif k > lv and K.locked(id) then
        if k > lv + 1 then rows[1] = { "level", T("IGUI_RNR_LvFirst", tostring(k - 1)), tip = T("IGUI_RNR_LvFirst", tostring(k - 1)) } end
        local base = K.total(id, k - 1)
        local have, need = math.max(0, K.xp(st, id) - base), K.total(id, k) - base
        rows[#rows + 1] = self:condRow({ id = "xp", text = "IGUI_RNR_Cond_xp", ok = have >= need - 0.001, have = math.min(have, need), need = need }, st)
        if K.apFor(id) and not K.apFree(st, id, k) then
            local paid, next1 = K.apPaid(st, id, k), k == K.apFill(st, id)
            if paid or next1 then rows[#rows + 1] = self:condRow({ id = "ap", text = "IGUI_RNR_Cond_ap", ok = paid or K.apHave(st) >= K.apNext(st), have = K.apHave(st), need = K.apNext(st), extra = paid and "paid" or nil }, st)
            else rows[#rows + 1] = { "ap", T("IGUI_RNR_Nd_order"), tip = T("IGUI_RNR_Nd_order") } end
        end
        local _, conds = K.levelCheck({ lv = { [id] = k - 1 }, xp = st.xp, ap = st.ap, start = st.start }, id)
        for _, q in ipairs(conds) do if q.id ~= "xp" and q.id ~= "ap" then rows[#rows + 1] = self:condRow(q, st) end end
    end
    if #rows > 0 then
        local zh = WIN.ZONE() + #rows * (fh(S) + 29) + 2
        local ix, iy, iw = self:zone(zx, cy, zw, zh, "list", T("IGUI_RNR_Nd_needs"), { col = c })
        self:needRows(ix, iy, iw, rows)
        cy = cy + zh + 10
    end
    if id and K.profsOf(id) and k % 2 == 0 and cy + WIN.ZONE() + 2 * 62 <= foot then
        -- the two abilities this level belongs to
        local ix, iy, iw = self:zone(zx, cy, zw, WIN.ZONE() + 2 * 62, "gem", T("IGUI_RNR_Nd_leads"), { col = c })
        local i1, i2 = K.profsOf(id)
        for n, i in ipairs({ i1, i2 }) do
            local q = K.PROFS[i].abilities[k / 2]
            local ry = iy + (n - 1) * 62
            local other = K.PROFS[i].left == id and K.PROFS[i].right or K.PROFS[i].left
            self:artTile(ix, ry, 56, q, self:abilityState(st, q.id), { fn = function() self:selectJob(q.prof, q.id); self.sel = { ab = q.id } end })
            self:txt(fit(C.abilityName(q.id), iw - 68, M), ix + 66, ry + 4, COL.text, M)
            self:txt(fit(C.profName(i) .. "  +  " .. K.skillName(other) .. " " .. K.lv(st, other) .. "/" .. q.lv, iw - 68), ix + 66, ry + 6 + fh(M), K.lv(st, other) >= q.lv and COL.good or COL.dim)
        end
    end
end
local STATE_IC = { on = "yes", ready = "unlock", paused = "wait", locked = "lock" }
function W:drawAbility(x, y, w, h, st, a, c)
    local state = self:abilityState(st, a.id)
    local zx, zy, zw, zh = self:zone(x - 6, y, w + 12, h, WIN.typeIcon(a), C.abilityName(a.id), { col = K.isUlt(a) and COL.gold or c, tip = K.desc(a.id),
        right = T("IGUI_RNR_State_" .. state), ricon = STATE_IC[state], rcol = state == "on" and COL.good or state == "ready" and COL.white or state == "paused" and COL.bad or COL.dim })
    local bh = fh(S) + 12
    local bottom = zy + zh
    -- one thing to press, at the bottom
    local bt = self:abilityAct(st, a, state)
    if bt and zh > bh + 20 then
        self:button(zx, bottom - bh, bt[1], bt[2], { w = zw, h = bh, gold = true, col = c, icon = bt[3], tip = bt[4] })
        bottom = bottom - bh - 6
    end
    local pd = zw >= 300 and (bottom - zy >= 132 and zw >= 400 and 128 or bottom - zy >= 66 and 64) or 0
    if pd > 0 then
        self:pic(WIN.artOf(a), zx, zy, pd, pd, 1, state == "paused" and WIN.tintOf(state) or COL.white)
        self:hit(zx, zy, pd, pd, nil, function() return C.abilityTip(a.id, state) end, true)
        zx, zw = zx + pd + 10, zw - pd - 10
    end
    -- facts, then what is still missing, as chips
    local list = {}
    if state == "locked" or state == "ready" then
        local _, conds = K.abilityCheck(st, a.id)
        for _, q in ipairs(conds) do list[#list + 1] = { q.ok and "yes" or "lock", self:condShort(q), { c = q.ok and COL.good or COL.text, tip = self:condWords({ q }, st):sub(6) } } end
    else
        for _, q in ipairs(C.factChips(a)) do list[#list + 1] = q end
        for _, m in ipairs(C.lackOf(a.id, state)) do list[#list + 1] = { m.ic:sub(4), T(m.key) .. (m.n and " x " .. m.n or ""), { c = COL.bad, tip = C.lackTip({ m }) } } end
        if state == "paused" then list[#list + 1] = { "wait", T("IGUI_RNR_State_paused"), { c = COL.bad, tip = WIN.pausedWhy(a) } } end
    end
    if not K.works(a.id) then list[#list + 1] = { "warn", T("IGUI_RNR_Act_NoEffect"), { c = COL.extra, tip = T("IGUI_RNR_NoEffectYet") } } end
    zy = self:chips(zx, zy, zw, list) + 3
    local lines = math.floor((bottom - zy) / (fh(S) + 1))
    if lines > 0 then zy = self:para(K.desc(a.id), zx, zy, zw, COL.dim, S, math.min(4, lines)) + 6 end
    if zy + self:quoteH(zw, a) <= bottom then self:quote(zx, zy, zw, a) end
end

function W:drawTree(x, y, w, h)
    local st = C.st
    local g = geometry(self, x, y, w, h)
    local own = self:circleNow()
    if own then self:part("circle", self.drawCircle, g, st, own) else self:part("wheel", self.drawWheel, g, st) end
    local close = self.view.z > 1
    if not own then for _, q in ipairs(WINGS) do self:part("wing", self.wingWords, g, st, q) end end
    self:part("circles", self.circleButtons, g)
    -- what the points mean, bottom left; how to use it and the zoom, bottom right
    local list = { { "locked", OF[2], GREY }, { "ready", OF[2], COL.white }, { "on", ON[2] } }
    if K.apOn() then table.insert(list, 3, { "paid", OF[2], COL.gold }) end
    local c = own and own.rgb or K.PROFS[self.job].rgb
    local lh, sz = fh(S) + 5, fh(S) + 2
    local ly = y + h - lh * #list
    if close then self:rect(x - 6, ly - 4, sz + 22 + math.max(tw(T("IGUI_RNR_Legend_on")), tw(T("IGUI_RNR_Legend_paid"))), lh * #list + 8, 0.80, COL.bg) end
    for _, q in ipairs(list) do
        if q[1] == "ready" then self:pic("glow", x - sz * 0.35, ly - sz * 0.35, sz * 1.7, sz * 1.7, 0.6 + 0.35 * self.pulse, c) end
        self:pic(q[2], x, ly, sz, sz, 1, q[3] or c)
        self:txt(T("IGUI_RNR_Legend_" .. q[1]), x + sz + 6, ly + 1, COL.dim)
        ly = ly + lh
    end
    -- closer / further, bottom right of the wheel
    local bs = fh(S) + 12
    local bx, by = g.px - 12 - 4 * (bs + 4), y + h - bs
    local hint = WIN.wrap(T(own and "IGUI_RNR_CircleHint" or "IGUI_RNR_WheelHint"), 4 * (bs + 4) + 40, S)
    local hy = by - 6 - #hint * (fh(S) + 1)
    if close then
        local wide = 4 * (bs + 4)
        for _, s in ipairs(hint) do wide = math.max(wide, tw(s)) end
        self:rect(g.px - 16 - wide - 6, hy - 4, wide + 12, y + h - hy + 8, 0.82, COL.bg)
    end
    for i, s in ipairs(hint) do self:txtR(s, g.px - 16, hy + (i - 1) * (fh(S) + 1), COL.dim) end
    local z = self.goal.z
    self:button(bx, by, "", z > 1 and function() self:zoom(z / 1.45) end or nil, { w = bs, h = bs, icon = "minus", tip = T("IGUI_RNR_ZoomOut") })
    self:button(bx + bs + 4, by, "", z < ZMAX and function() self:zoom(z * 1.45) end or nil, { w = bs, h = bs, icon = "plus", tip = T("IGUI_RNR_ZoomIn") })
    self:button(bx + 2 * (bs + 4), by, "", not own and function() self:look(self.job, math.max(2.4, z)) end or nil, { w = bs, h = bs, icon = "aim", tip = T("IGUI_RNR_ZoomAim") })
    self:button(bx + 3 * (bs + 4), by, "", z > 1 and function() self:zoom(1) end or nil, { w = bs, h = bs, icon = "fit", tip = T("IGUI_RNR_ZoomFit") })
    if own and not self.sel and self.job <= N then self:part("panel", self.drawCirclePanel, g, st, own) else self:part("panel", self.drawPanel, g, st) end
end

WIN.placeWheel, WIN.xpWords = place, xpWords
WIN.LEVELPIC = { on = ON, off = OF }
return W
