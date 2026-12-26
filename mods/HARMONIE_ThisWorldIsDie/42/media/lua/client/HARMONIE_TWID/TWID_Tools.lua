--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.0: the admin tab (client)
--
-- Everything of the admins that is not opening areas (TWID_Admin), missions
-- (TWID_MissionPage) or numbers (TWID_BalancePage): the colony and teleport
-- on the map (left), the players, and small tools for trying things out.
--============================================================================

require "HARMONIE_TWID/TWID_Admin"
local K = HARMONIE_TWID
local C, T = K.Client, K.T
local WIN = K.Window
local W, COL, S = WIN.Class, WIN.COL, WIN.S
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local A = K.AdminPage
A.mode = A.mode or "colony"     -- colony | tp: what a click on the map does
local function shift() return isShiftKeyDown and isShiftKeyDown() or false end

-- ------------------------------------------------------------------ straight to a place
-- everything one can go to: { name, x, y, z }
function A.places()
    local st, l = C.st or {}, {}
    local function add(name, x, y, z) l[#l + 1] = { name = name, x = math.floor(x), y = math.floor(y), z = z or 0 } end
    for _, c in ipairs(st.colonies or {}) do add(c.name, c.px, c.py, c.pz) end
    for _, a in ipairs(st.areas or {}) do
        add(a.name, a.x, a.y)
        for i, e in ipairs(a.exits or {}) do add(T("IGUI_TWID_Tp_exit", a.name, tostring(i)), e.x, e.y, e.z) end
        local b = a.bk
        if b and b.f then for i = 1, b.n do
            local x, y, z = K.Bunker.spot(b, i, "up")
            add(T("IGUI_TWID_Tp_floor", a.name, tostring(i)), x + 1, y + 1, z)
        end end
    end
    for _, q in ipairs(K.PLACES) do add(q[1], q[2], q[3]) end
    for _, q in ipairs(K.Templates.LIST) do add(K.Templates.name(q.id), q.x, q.y) end
    return l
end
function A.go(q) C.send("admin", { op = "tp", x = q.x, y = q.y, z = q.z or 0 }); K.closeWindow() end
function W:toolsTp(x, y, w, h)
    local mh = math.floor(h * 0.5)
    self:place(self.map, x, y, w, mh)
    self:frame(x - 1, y - 1, w + 2, mh + 2, 1, COL.line)
    self.map.coords, self.map.picked, self.map.draft = true, nil, nil
    self.map.hint = T("IGUI_TWID_PickTp")
    self.map.onPick = function(wx, wy) A.go({ x = wx, y = wy }) end
    local yy = y + mh + 8
    self:txt(fit(T("IGUI_TWID_Tp_help"), w), x, yy, COL.dim)
    yy = yy + fh(S) + 8
    self:scrolled("tp", x, yy, w, h - (yy - y), function(ly)
        for _, q in ipairs(A.places()) do
            local rh = fh(S) + 12
            if self:over(x, ly, w - 16, rh) then self:rect(x, ly, w - 16, rh, 1, COL.gap) end
            local at = T("IGUI_TWID_Tp_point", tostring(q.x), tostring(q.y))
            self:txt(fit(q.name, w - 110 - tw(at)), x + 8, ly + 6, COL.text)
            self:txtR(at, x + w - 82, ly + 6, COL.dim)
            self:hit(x, ly, w - 80, rh, function() self.map:show(q.x, q.y, 400) end, q.name, true)
            self:button(x + w - 74, ly + 2, T("IGUI_TWID_Tp_go"), function() A.go(q) end, { w = 56, h = rh - 4, gold = true })
            ly = ly + rh + 2
        end
        return ly
    end)
end


-- ------------------------------------------------------------------ left: the map
-- the colony in work: a copy of one of the list, or a new one (nil)
function W:pickColony(q)
    A.col = q and { id = q.id, name = q.name, x = q.x, y = q.y, w = q.w, h = q.h, px = q.px, py = q.py, pz = q.pz } or { w = 80, h = 80, name = "" }
    self.cbox:setText(A.col.name)
    if q then self:showColony(q) end
end
function W:toolsColony(x, y, w, h)
    local st = C.st
    local l = st.colonies
    local at = 0
    for i, q in ipairs(l) do if A.col and q.id == A.col.id then at = i end end
    if not A.col or A.col.id and at == 0 then self:pickColony(l[1]); at = #l > 0 and 1 or 0
    elseif A.colWait and #l > A.colWait then self:pickColony(l[#l]); at = #l end
    if A.col.id then A.colWait = nil end
    local bh = fh(S) + 10
    local bw = math.floor((w - 6) / 2)
    local mh = h - bh * 5 - 50 - fh(S)
    self:place(self.map, x, y, w, mh)
    self:frame(x - 1, y - 1, w + 2, mh + 2, 1, COL.line)
    self.map.coords, self.map.picked = true, nil
    self.map.hint = T("IGUI_TWID_PickColony")
    local by = self:mapJumps(x, y + mh + 8, w)
    local c = A.col
    c.name = self.cbox:getInternalText()
    -- which one
    local b4 = math.floor((w - 12) / 4)
    self:button(x, by, fit(at > 0 and T("IGUI_TWID_Col_pick", l[at].name, tostring(at), tostring(#l)) or T("IGUI_TWID_Col_new", tostring(#l)), b4 * 2 - 12), #l > 0 and function() self:pickColony(l[at < #l and at + 1 or 1]) end or nil, { w = b4 * 2, off = #l == 0, tip = T("IGUI_TWID_Col_pickTip") })
    self:button(x + b4 * 2 + 6, by, T("IGUI_TWID_Col_add"), at > 0 and #l < K.MAX_COLONIES and function() self:pickColony(nil) end or nil, { w = b4, off = at == 0 or #l >= K.MAX_COLONIES, tip = T("IGUI_TWID_Col_addTip") })
    local main = at > 0 and st.main == c.id
    self:button(x + b4 * 3 + 12, by, T(main and "IGUI_TWID_Col_ismain" or "IGUI_TWID_Col_main"), at > 0 and not main and function() C.send("admin", { op = "colonyMain", id = c.id }) end or nil, { w = b4, off = at == 0 or main, tip = T("IGUI_TWID_Col_mainTip") })
    by = by + bh + 6
    self:txt(T("IGUI_TWID_Name"), x, by + 5, COL.text)
    local nx = tw(T("IGUI_TWID_Name")) + 14
    self:place(self.cbox, x + nx, by, w - nx, bh)
    by = by + bh + 6
    self.map.draft = { x = c.x, y = c.y, shape = "box", w = c.w, h = c.h, colony = true }
    self.map.onPick = function(wx, wy) c.x, c.y = wx, wy; if not K.inColony(c, c.px or -1, c.py or -1) then c.px, c.py, c.pz = wx, wy, 0 end end
    local function size(k, sx, sw)
        self:txt(T("IGUI_TWID_F_" .. k), sx, by + 5, COL.text)
        local bx = sx + sw - 118
        local function add(n) c[k] = K.clamp(c[k] + n * (shift() and 10 or 1), 10, 1000) end
        self:button(bx, by, "-", function() add(-10) end, { w = 24, quick = true })
        self:txtC(tostring(c[k]), bx + 59, by + 5, COL.gold)
        self:button(bx + 94, by, "+", function() add(10) end, { w = 24, quick = true })
    end
    size("w", x, bw); size("h", x + bw + 6, bw)
    by = by + bh + 6
    self:txt(fit(c.px and T("IGUI_TWID_SpawnIs", tostring(c.px), tostring(c.py)) or T("IGUI_TWID_PlaceNone"), w), x, by, c.px and COL.text or COL.bad)
    by = by + fh(S) + 6
    local w3 = math.floor((w - 12) / 3)
    self:button(x, by, T("IGUI_TWID_SpawnHere"), function()
        local p = C.me()
        if not p then return end
        c.px, c.py, c.pz = math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
        if not c.x or not K.inColony(c, c.px, c.py) then c.x, c.y = c.px, c.py end
    end, { w = w3, tip = T("IGUI_TWID_SpawnHereTip") })
    self:button(x + w3 + 6, by, T("IGUI_TWID_ColonySave"), c.x and function() if not c.id then A.colWait = #l end; C.send("admin", { op = "colony", id = c.id, name = c.name, x = c.x, y = c.y, w = c.w, h = c.h, px = c.px, py = c.py, pz = c.pz }) end or nil, { w = w3, gold = true, off = not c.x })
    local key = "col" .. tostring(c.id)
    local sure = A.sure == key and K.nowMs() - A.sureAt < 3000
    self:button(x + w3 * 2 + 12, by, T(sure and "IGUI_TWID_CloseSure" or "IGUI_TWID_ColonyClear"), at > 0 and function()
        if sure then C.send("admin", { op = "colonyClear", id = c.id }); A.sure = nil else A.sure, A.sureAt = key, K.nowMs() end
    end or nil, { w = w3, bad = sure, off = at == 0, tip = T("IGUI_TWID_ColonyClearTip") })
end
function W:toolsMap(x, y, w, h)
    local bw = math.floor((w - 6) / 2)
    self:button(x, y, T("IGUI_TWID_ModeColony"), function() A.mode = "colony" end, { w = bw, gold = A.mode ~= "tp" })
    self:button(x + bw + 6, y, T("IGUI_TWID_ModeTp"), function() A.mode = "tp" end, { w = bw, gold = A.mode == "tp" })
    local top = fh(S) + 18
    if A.mode == "tp" then self:toolsTp(x, y + top, w, h - top) else self:toolsColony(x, y + top, w, h - top) end
end

-- ------------------------------------------------------------------ right: who is here, small tools
-- -> { name, rad, lv, trip = { name, dir, stage, area, off } }: online first, then who left on a trip
function A.people()
    local st = C.st
    local l, trips = {}, {}
    for _, q in ipairs(st.trips or {}) do trips[q[1]] = q end
    for _, q in ipairs(st.people or {}) do l[#l + 1] = { name = q[1], rad = q[2], lv = q[3], pts = q[4], trip = trips[q[1]] }; trips[q[1]] = nil end
    for name, q in pairs(trips) do l[#l + 1] = { name = name, trip = q, off = true } end
    table.sort(l, function(a, b) if (a.off == true) ~= (b.off == true) then return not a.off end return a.name < b.name end)
    return l
end
function W:toolsPeople(x, y, w, h)
    local l = A.people()
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_Tool_people", tostring(#l)), "ic_people")
    local bp = tw(T("IGUI_TWID_Tool_points")) + 20
    local bb, b0 = tw(T("IGUI_TWID_Tool_bring")) + 20, tw(T("IGUI_TWID_Tool_heal")) + 20
    self:scrolled("toolpeople", x + 8, yy, w - 16, y + h - yy - 8, function(ly)
        for _, q in ipairs(l) do
            local rh, rw = fh(S) * 2 + 14, w - 28
            local bx, bh = x + 10 + rw - 6, fh(S) + 10
            self:rect(x + 10, ly, rw, rh, 1, COL.gap)
            local t = q.trip
            if not q.off then
                bx = bx - b0
                self:button(bx, ly + (rh - bh) / 2, T("IGUI_TWID_Tool_heal"), function() C.send("admin", { op = "rad", who = q.name, v = 0 }) end, { w = b0, h = bh, off = q.rad == 0, tip = T("IGUI_TWID_Tool_healTip") })
            end
            if not q.off then
                bx = bx - bp - 6
                self:button(bx, ly + (rh - bh) / 2, T("IGUI_TWID_Tool_points"), function() C.send("admin", { op = "sPoints", who = q.name, v = shift() and -50 or 50 }) end, { w = bp, h = bh, tip = T("IGUI_TWID_Tool_pointsTip") })
            end
            if t and t[2] == "out" then
                bx = bx - bb - 6
                self:button(bx, ly + (rh - bh) / 2, T("IGUI_TWID_Tool_bring"), function() C.send("admin", { op = "bring", who = q.name }) end, { w = bb, h = bh, tip = T("IGUI_TWID_Tool_bringTip") })
            end
            local room = bx - x - 30
            self:txt(fit(q.name .. (q.pts and "   " .. T("IGUI_TWID_Points", string.format("%.0f", q.pts)) or ""), room), x + 20, ly + 5, q.off and COL.off or COL.text)
            local where = q.off and T("IGUI_TWID_Tool_off") or t and T(t[2] == "out" and "IGUI_TWID_Tool_out" or "IGUI_TWID_Tool_back", tostring(t[4] or "")) or T("IGUI_TWID_Tool_home")
            if q.off then self:txt(fit(where, room), x + 20, ly + 7 + fh(S), COL.off)
            else
                local s = T("IGUI_TWID_Tool_rad", tostring(q.rad), T("IGUI_TWID_Level_" .. q.lv))
                self:txt(s, x + 20, ly + 7 + fh(S), K.Loading.LEVEL[q.lv + 1])
                self:txt(fit(where, room - tw(s) - 16), x + 36 + tw(s), ly + 7 + fh(S), COL.dim)
            end
            ly = ly + rh + 4
        end
        return ly
    end)
end
function W:toolsSmall(x, y, w, h)
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_Tool_small"), "tab_admin")
    local function row(label, list)
        self:txt(fit(label, w * 0.3 - 20), x + 14, yy + 5, COL.dim)
        local lx = x + math.floor(w * 0.3)
        local bw = math.floor((x + w - 12 - lx - (#list - 1) * 6) / #list)
        for i, q in ipairs(list) do self:button(lx + (i - 1) * (bw + 6), yy, q[1], q[2], { w = bw, tip = q[3] }) end
        yy = yy + fh(S) + 18
    end
    local function op(name) return function() C.send("admin", { op = name }) end end
    local rads = {}
    for _, n in ipairs({ 0, 50, 95 }) do rads[#rads + 1] = { tostring(n), function() C.send("admin", { op = "rad", v = n }) end, T("IGUI_TWID_Dbg_Rad", tostring(n)) } end
    row(T("IGUI_TWID_Tool_myrad"), rads)
    row(T("IGUI_TWID_Tab_missions"), { { T("IGUI_TWID_Mis_roll"), op("missionRoll"), T("IGUI_TWID_Mis_rollTip") }, { T("IGUI_TWID_Mis_day"), op("missionDay"), T("IGUI_TWID_Mis_dayTip") }, { T("IGUI_TWID_Mis_test"), op("missionDone"), T("IGUI_TWID_Mis_testTip") } })
    row(T("IGUI_TWID_Tool_system"), { { T("IGUI_TWID_Tool_dump"), op("dump"), T("IGUI_TWID_Dbg_Dump") }, { T("IGUI_TWID_Tool_icon"), function() K.Float.resetPlace(); K.Hud.resetPlace() end, T("IGUI_TWID_Tool_iconTip") } })
end
function W:page_admin(x, y, w, h)
    local mw = math.floor(w * 0.48)
    local sh = fh(WIN.M) + 24 + (fh(S) + 18) * 3
    self:part("toolsMap", self.toolsMap, x, y, mw, h)
    self:part("toolsPeople", self.toolsPeople, x + mw + 14, y, w - mw - 14, h - sh - 14)
    self:part("toolsSmall", self.toolsSmall, x + mw + 14, y + h - sh, w - mw - 14, sh)
end

return A
