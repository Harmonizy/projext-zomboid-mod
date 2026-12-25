--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.5.0: the admin page (client)
--
-- Three parts: saved settings and what is open now (left), the settings of a
-- new area (middle), the map to choose its place (right). The draft lives
-- here only; nothing happens before "Open". Two looks of the settings:
-- "values" and "random range" (what the dice may give). A lock keeps a
-- value when the dice are thrown.
--============================================================================

require "HARMONIE_TWID/TWID_Window"
local K = HARMONIE_TWID
local C = K.Client
local T = K.T
local WIN = K.Window
local W, COL, S, M = WIN.Class, WIN.COL, WIN.S, WIN.M
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
K.AdminPage = K.AdminPage or {}
local A = K.AdminPage

function A.fresh() return { name = T("IGUI_TWID_NewName"), cfg = K.cleanCfg({}), locks = {}, ranges = K.cleanRanges({}) } end
A.mode = A.mode or "area"       -- area | colony | tp: what a click on the map sets
A.look = A.look or "value"      -- value | range
function A.get() if not A.draft then A.draft = A.fresh() end; return A.draft end
function A.load(q)
    A.draft = { id = q.id, desc = q.desc, tpl = q.tpl, name = q.name, x = q.x, y = q.y, cfg = K.cleanCfg(q.cfg), locks = K.cleanLocks(q.locks), ranges = K.cleanRanges(q.ranges) }
    local w = WIN.instance
    if w then
        w.box:setText(q.name)
        w.box2:setText(A.storyText())
        if q.x then w.map:show(q.x, q.y, math.max(A.draft.cfg.w, A.draft.cfg.h) * 1.4) end
    end
end
-- a ready made one: a fresh draft, not one of the saved ones
function A.loadTpl(q) A.load({ name = K.Templates.name(q.id), tpl = q.id, x = q.x, y = q.y, cfg = q.cfg }) end
function A.storyText() return K.Templates.storyOf(A.get()) end
-- the server saved it under this id
function A.chosen(id) if A.draft then A.draft.id = id end end
function A.pack()
    local d = A.get()
    local w = WIN.instance
    if w then
        d.name = w.box:getInternalText()
        -- as long as nobody changes it, everybody reads the ready made story in their own language
        local s = K.cleanDesc(w.box2:getInternalText())
        if d.tpl and s == K.cleanDesc(K.Templates.story(d.tpl)) then d.desc = nil
        else d.desc = s; if s == "" then d.tpl = nil end end
    end
    return { desc = d.desc, tpl = d.tpl, id = d.id, name = d.name, x = d.x, y = d.y, cfg = d.cfg, locks = d.locks, ranges = d.ranges }
end
local function shift() return isShiftKeyDown and isShiftKeyDown() or false end
A.FIXED = { "shape", "w", "h", "cars", "hot" }
function A.fixed(f, cfg)
    if f.id == "floors" then return cfg.mode ~= "bunker" end
    if cfg.mode == "bunker" then for _, k in ipairs(A.FIXED) do if k == f.id then return true end end; return f.id == "exits" end
    return false
end
-- one press of - or +, with Shift ten steps
function A.step(f, dir, which)
    local d = A.get()
    if f.opts and not which then
        local at = 1
        for i, o in ipairs(f.opts) do if o == d.cfg[f.id] then at = i end end
        at = at + dir
        if at < 1 then at = #f.opts elseif at > #f.opts then at = 1 end
        d.cfg[f.id] = f.opts[at]
        -- a bunker has its own size: the one of the map area comes back afterwards
        if f.id == "mode" then
            if d.cfg.mode == "bunker" then
                A.keep = {}
                for _, k in ipairs(A.FIXED) do A.keep[k] = d.cfg[k] end
            else for _, k in ipairs(A.FIXED) do d.cfg[k] = A.keep and A.keep[k] or K.cleanCfg({})[k] end end
        end
    else
        local n = f.step * (shift() and 10 or 1) * dir
        if which then
            local r = d.ranges[f.id]
            r[which] = K.cleanValue(f, r[which] + n)
            if r[1] > r[2] then r[which] = r[3 - which] end
        else d.cfg[f.id] = K.cleanValue(f, d.cfg[f.id] + n) end
    end
    local people = d.cfg.people
    d.cfg = K.cleanCfg(d.cfg)
    if f.id == "party" and not which and people < d.cfg.party then d.cfg.party = people end
end
function A.text(f, v)
    if f.opts then return T("IGUI_TWID_Opt_" .. f.id .. "_" .. v) end
    v = string.format("%.0f", v)
    if f.unit == "pc" then return v .. "%" end
    return v
end
function A.roll()
    local d = A.get()
    d.cfg = K.roll(d.cfg, d.locks, d.ranges)
    C.tell(T("IGUI_TWID_Rolled"))
end

-- ------------------------------------------------------------------ one row of the settings
function W:field(f, x, y, w)
    local d = A.get()
    local h = fh(S) + 10
    local tip = T("IGUI_TWID_F_" .. f.id) .. "|" .. T("IGUI_TWID_F_" .. f.id .. "_t")
    if self:over(x, y, w, h) then self:rect(x, y, w, h, 0.6, COL.gap) end
    self:hit(x, y, w, h, nil, tip, false)
    -- lock
    local lk = d.locks[f.id]
    if not f.nodice then self:pic(lk and "ic_lock" or "ic_dice", x + 4, y + (h - 16) / 2, 16, 16, lk and 1 or 0.55, lk and COL.gold or COL.dim)
    self:hit(x, y, 24, h, function() d.locks[f.id] = not lk or nil end, T(lk and "IGUI_TWID_Locked" or "IGUI_TWID_Unlocked"), true) end
    local range = A.look == "range"
    local vw = range and math.min(196, w * 0.56) or math.min(150, w * 0.46)
    self:txt(fit(T("IGUI_TWID_F_" .. f.id), w - vw - 32), x + 28, y + 5, COL.text)
    local vx = x + w - vw
    local function stepper(sx, sw, value, which)
        self:button(sx, y + 1, "-", function() A.step(f, -1, which) end, { w = 22, h = h - 2, quick = true })
        self:button(sx + sw - 22, y + 1, "+", function() A.step(f, 1, which) end, { w = 22, h = h - 2, quick = true })
        self:txtC(fit(value, sw - 46), sx + sw / 2, y + 5, COL.gold)
        self:wheel(sx, y, sw, h, function(del) A.step(f, del > 0 and -1 or 1, which) end)
    end
    if not range then
        if A.fixed(f, d.cfg) then self:txtC("-", vx + vw / 2, y + 5, COL.off)
        elseif f.id == "h" and d.cfg.shape == "circle" then self:txtC(T("IGUI_TWID_AsWidth"), vx + vw / 2, y + 5, COL.off)
        else stepper(vx, vw, A.text(f, d.cfg[f.id])) end
    elseif f.r then
        local half = math.floor(vw / 2) - 2
        stepper(vx, half, A.text(f, d.ranges[f.id][1]), 1)
        stepper(vx + half + 4, half, A.text(f, d.ranges[f.id][2]), 2)
    else self:txtC(T(f.nodice and "IGUI_TWID_NoDice" or "IGUI_TWID_AnyOf"), vx + vw / 2, y + 5, COL.dim) end
    return y + h + 2
end
function W:fieldGroup(g, x, y, w)
    local list = {}
    for _, f in ipairs(K.FIELDS) do if f.g == g then list[#list + 1] = f; end end
    local h = fh(M) + 24 + #list * (fh(S) + 12)
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_G_" .. g), "g_" .. g)
    for _, f in ipairs(list) do yy = self:field(f, x + 8, yy, w - 16) end
    return y + h + 10
end

-- ------------------------------------------------------------------ left: presets, open areas
function W:adminLeft(x, y, w, h)
    local st, d = C.st, A.get()
    local ph = math.floor(h * 0.5)
    local yy = self:zone(x, y, w, ph, T("IGUI_TWID_Presets"), "ic_save")
    local bw = math.floor((w - 24 - 6) / 2)
    self:button(x + 12, yy, T("IGUI_TWID_SaveNew"), function() local q = A.pack(); q.id = nil; q.op = "presetSave"; C.send("admin", q) end, { w = bw, gold = true, tip = T("IGUI_TWID_SaveNewTip") })
    self:button(x + 18 + bw, yy, T("IGUI_TWID_SaveOver"), d.id and function() local q = A.pack(); q.op = "presetSave"; C.send("admin", q) end or nil, { w = bw, off = not d.id, tip = T("IGUI_TWID_SaveOverTip") })
    yy = yy + fh(S) + 18
    -- own ones | ready made ones
    self:button(x + 12, yy, T("IGUI_TWID_PresetsMine"), function() A.ready = false end, { w = bw, gold = not A.ready })
    self:button(x + 18 + bw, yy, T("IGUI_TWID_PresetsReady", tostring(#K.Templates.LIST)), function() A.ready = true end, { w = bw, gold = A.ready == true })
    yy = yy + fh(S) + 18
    if A.ready then
        self:scrolled("templates", x + 6, yy, w - 12, ph - (yy - y) - 8, function(ly)
            for _, q in ipairs(K.Templates.LIST) do
                local rh = fh(S) + 10
                local sel = d.tpl == q.id and not d.id
                if sel or self:over(x + 10, ly, w - 24, rh) then self:rect(x + 10, ly, w - 24, rh, 1, COL.gap) end
                local c = K.Map.KIND[q.cfg.kind or "normal"]
                self:rect(x + 14, ly + rh / 2 - 4, 8, 8, 1, c)
                self:txt(fit(K.Templates.name(q.id), w - 56), x + 28, ly + 5, sel and COL.gold or COL.text)
                self:hit(x + 10, ly, w - 24, rh, function() A.loadTpl(q) end, K.Templates.name(q.id) .. "|" .. K.Templates.story(q.id) .. "|" .. T("IGUI_TWID_TplTip"), true)
                ly = ly + rh + 2
            end
            return ly
        end)
    elseif #C.presets == 0 then self:para(T("IGUI_TWID_NoPresets"), x + 14, yy, w - 28, COL.dim)
    else
        self:scrolled("presets", x + 6, yy, w - 12, ph - (yy - y) - 8, function(ly)
            for _, q in ipairs(C.presets) do
                local rh = fh(S) + 12
                local sel = d.id == q.id
                if sel or self:over(x + 10, ly, w - 24, rh) then self:rect(x + 10, ly, w - 24, rh, 1, COL.gap) end
                if sel then self:rect(x + 10, ly, 3, rh, 1, COL.gold) end
                self:txt(fit(q.name, w - 96), x + 20, ly + 6, sel and COL.gold or COL.text)
                self:hit(x + 10, ly, w - 82, rh, function() A.load(q) end, q.name .. "|" .. T("IGUI_TWID_PresetTip", tostring(q.by or "?")), true)
                self:button(x + w - 72, ly + 2, "", function() C.send("admin", { op = "presetCopy", id = q.id }) end, { w = 26, h = rh - 4, icon = "ic_copy", tip = T("IGUI_TWID_Copy") })
                local sure = A.sure == q.id and K.nowMs() - A.sureAt < 3000
                self:button(x + w - 42, ly + 2, "", function()
                    if sure then C.send("admin", { op = "presetDelete", id = q.id }); A.sure = nil; if d.id == q.id then d.id = nil end
                    else A.sure, A.sureAt = q.id, K.nowMs() end
                end, { w = 26, h = rh - 4, icon = "ic_delete", bad = sure, tip = T(sure and "IGUI_TWID_DeleteSure" or "IGUI_TWID_Delete") })
                ly = ly + rh + 3
            end
            return ly
        end)
    end
    local oy = y + ph + 12
    local oh = h - ph - 12
    yy = self:zone(x, oy, w, oh, T("IGUI_TWID_OpenAreas", tostring(#st.areas)), "tab_map")
    if #st.areas == 0 then self:para(T("IGUI_TWID_NoneOpen"), x + 14, yy, w - 28, COL.dim); return end
    self:scrolled("opened", x + 6, yy, w - 12, oh - (yy - oy) - 8, function(ly)
        for _, a in ipairs(st.areas) do
            local n = st.alive and st.alive[a.id] or { 0, 0 }
            local bh = fh(S) + 10
            local rh = fh(S) * 3 + 32 + fh(S) + bh + 8
            self:rect(x + 10, ly, w - 24, rh, 1, COL.gap)
            self:hit(x + 10, ly, w - 24, rh, function() self.map:show(a.x, a.y, a.cfg.w * 1.5) end, a.name .. "|" .. T("IGUI_TWID_OpenLineTip") .. "|" .. T("IGUI_TWID_OpenLineMore", string.format("%.0f", n[3] or 0), string.format("%.0f", n[4] or 0), string.format("%.0f", n[5] or 0)), true)
            local cl = a.over and T("IGUI_TWID_TimeUp") or K.clock(C.left(a.left))
            self:txtR(cl, x + w - 22, ly + 6, COL.gold)
            self:txt(fit(a.name, w - 60 - tw(cl)), x + 18, ly + 6, COL.text)
            self:txt(fit(T("IGUI_TWID_OpenLine", a.seats .. "/" .. a.cfg.people, string.format("%.0f", n[1]), string.format("%.0f", n[2])), w - 48), x + 18, ly + 9 + fh(S), COL.dim)
            local left = a.gateLeft and K.clock(C.left(a.gateLeft))
            self:txt(fit(a.over and "" or a.gate == "soon" and T("IGUI_TWID_Gate_soon", left) or a.gate == "shut" and T("IGUI_TWID_Gate_shut") or left and T("IGUI_TWID_Gate_openleft", left) or T("IGUI_TWID_Gate_open"), w - 48), x + 18, ly + 11 + fh(S) * 2, K.Map.GATE[a.gate] or COL.dim)
            local by = ly + 16 + fh(S) * 3
            local w3 = math.floor((w - 24 - 28) / 3)
            self:button(x + 18, by, T("IGUI_TWID_Less10"), function() C.send("admin", { op = "extend", id = a.id, min = -10 }) end, { w = w3, tip = T("IGUI_TWID_MinTip") })
            self:button(x + 24 + w3, by, T("IGUI_TWID_More10"), function() C.send("admin", { op = "extend", id = a.id, min = 10 }) end, { w = w3, tip = T("IGUI_TWID_MinTip") })
            local sure = A.sure == a.id and K.nowMs() - A.sureAt < 3000
            self:button(x + 30 + w3 * 2, by, T(sure and "IGUI_TWID_CloseSure" or "IGUI_TWID_CloseArea"), function()
                if sure then C.send("admin", { op = "close", id = a.id }); A.sure = nil else A.sure, A.sureAt = a.id, K.nowMs() end
            end, { w = w3, bad = sure, tip = T("IGUI_TWID_CloseAreaTip") })
            by = by + bh + 6
            for i, q in ipairs({ { "open", "IGUI_TWID_GateOpen" }, { "shut", "IGUI_TWID_GateShut" }, { "auto", "IGUI_TWID_GateAuto" } }) do
                self:button(x + 18 + (i - 1) * (w3 + 6), by, T(q[2]), function() C.send("admin", { op = "gate", id = a.id, set = q[1] }) end, { w = w3, gold = (a.set or "auto") == q[1], tip = T("IGUI_TWID_GateTip") })
            end
            ly = ly + rh + 14
        end
        return ly
    end)
end

-- ------------------------------------------------------------------ straight to a place
-- everything one can go to: { name, x, y, z }
function A.places()
    local st, l = C.st or {}, {}
    local function add(name, x, y, z) l[#l + 1] = { name = name, x = math.floor(x), y = math.floor(y), z = z or 0 } end
    local c = st.colony
    if c then add(T("IGUI_TWID_Zone_colony"), c.px, c.py, c.pz) end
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
function W:adminTp(x, y, w, h)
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

-- ------------------------------------------------------------------ right: the map and the buttons that do something
function W:adminRight(x, y, w, h)
    local st, d = C.st, A.get()
    local colony = A.mode == "colony"
    local bh = fh(S) + 10
    local bw, b3 = math.floor((w - 6) / 2), math.floor((w - 12) / 3)
    self:button(x, y, T("IGUI_TWID_ModeArea"), function() A.mode = "area" end, { w = b3, gold = A.mode == "area" })
    self:button(x + (b3 + 6) * 2, y, T("IGUI_TWID_ModeTp"), function() A.mode = "tp" end, { w = b3, gold = A.mode == "tp" })
    self:button(x + b3 + 6, y, T("IGUI_TWID_ModeColony"), function()
        A.mode = "colony"
        if not A.col then
            local c = st.colony
            A.col = c and { x = c.x, y = c.y, w = c.w, h = c.h, px = c.px, py = c.py, pz = c.pz } or { w = 80, h = 80 }
        end
    end, { w = b3, gold = colony })
    if A.mode == "tp" then return self:adminTp(x, y + bh + 8, w, h - bh - 8) end
    local my = y + bh + 8
    local foot = colony and bh * 3 + 30 + fh(S) * 2 or bh * 3 + 32 + fh(S)
    local mh = h - bh - 8 - foot
    self:place(self.map, x, my, w, mh)
    self:frame(x - 1, my - 1, w + 2, mh + 2, 1, COL.line)
    self.map.coords, self.map.picked = true, nil
    self.map.hint = T(colony and "IGUI_TWID_PickColony" or "IGUI_TWID_PickArea")
    local by = my + mh + 8
    -- places to jump to, one after the other
    self:button(x, by, T("IGUI_TWID_Jump_me"), function() local p = C.me(); if p then self.map:show(p:getX(), p:getY(), 400) end end, { w = bw })
    local at = A.town or 0
    self:button(x + bw + 6, by, at > 0 and K.PLACES[at][1] or T("IGUI_TWID_Jump_town"), function()
        A.town = at >= #K.PLACES and 1 or at + 1
        local q = K.PLACES[A.town]
        self.map:show(q[2], q[3], 900)
    end, { w = bw, tip = T("IGUI_TWID_Jump_townTip") })
    by = by + bh + 8
    if not colony then
        self.map.draft = { x = d.x, y = d.y, shape = d.cfg.shape, w = d.cfg.w, h = d.cfg.h }
        self.map.onPick = function(wx, wy) d.x, d.y = wx, wy end
        self:txt(fit(d.x and T("IGUI_TWID_PlaceIs", tostring(d.x), tostring(d.y)) or T("IGUI_TWID_PlaceNone"), w), x, by, d.x and COL.text or COL.bad)
        by = by + fh(S) + 8
        self:button(x, by, T("IGUI_TWID_Open"), d.x and function() local q = A.pack(); q.op = "open"; C.send("admin", q) end or nil, { w = w, h = bh + 10, gold = true, off = not d.x, tip = T("IGUI_TWID_OpenTip") })
        return
    end
    local c = A.col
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
    self:button(x + w3 + 6, by, T("IGUI_TWID_ColonySave"), c.x and function() C.send("admin", { op = "colony", x = c.x, y = c.y, w = c.w, h = c.h, px = c.px, py = c.py, pz = c.pz }) end or nil, { w = w3, gold = true, off = not c.x })
    self:button(x + w3 * 2 + 12, by, T("IGUI_TWID_ColonyClear"), st.colony and function() C.send("admin", { op = "colonyClear" }) end or nil, { w = w3, off = not st.colony })
end

-- ------------------------------------------------------------------ the page
function W:page_admin(x, y, w, h)
    local d = A.get()
    local lw = math.max(230, math.min(320, w * 0.18))
    local rw = math.max(320, math.min(640, w * 0.32))
    local mw = w - lw - rw - 28
    local mx = x + lw + 14
    self:part("adminLeft", self.adminLeft, x, y, lw, h)
    self:part("adminRight", self.adminRight, x + w - rw, y, rw, h)
    -- the name, the dice
    local bh = fh(S) + 14
    self:txt(T("IGUI_TWID_Name"), mx, y + 7, COL.dim)
    local nx = mx + tw(T("IGUI_TWID_Name")) + 10
    self:place(self.box, nx, y, mx + mw - nx, bh)
    -- the story
    local by = y + bh + 6
    self:txt(T("IGUI_TWID_Desc"), mx, by + 7, COL.dim)
    self:hit(mx, by, nx - mx, bh, nil, T("IGUI_TWID_DescTip"), false)
    local dx = math.max(nx, mx + tw(T("IGUI_TWID_Desc")) + 10)
    self:place(self.box2, dx, by, mx + mw - dx, bh)
    by = by + bh + 8
    local w4 = math.floor((mw - 18) / 4)
    self:button(mx, by, T("IGUI_TWID_Roll"), A.roll, { w = w4, h = bh, gold = true, icon = "ic_dice", tip = T("IGUI_TWID_RollTip") })
    local range = A.look == "range"
    self:button(mx + w4 + 6, by, T(range and "IGUI_TWID_LookRange" or "IGUI_TWID_LookValue"), function() A.look = range and "value" or "range" end, { w = w4, h = bh, tip = T("IGUI_TWID_LookTip") })
    local any = false
    for _ in pairs(d.locks) do any = true; break end
    self:button(mx + (w4 + 6) * 2, by, T(any and "IGUI_TWID_UnlockAll" or "IGUI_TWID_LockAll"), function()
        d.locks = {}
        if not any then for _, f in ipairs(K.FIELDS) do d.locks[f.id] = true end end
    end, { w = w4, h = bh, icon = "ic_lock" })
    self:button(mx + (w4 + 6) * 3, by, T("IGUI_TWID_Reset"), function() A.draft = A.fresh(); self.box:setText(A.draft.name); self.box2:setText("") end, { w = w4, h = bh, tip = T("IGUI_TWID_ResetTip") })
    by = by + bh + 8
    self:txt(fit(T("IGUI_TWID_Budget", tostring(K.zombieBudget(d.cfg)), string.format("%.0f", K.tiles(d.cfg))), mw), mx, by, COL.dim)
    by = by + fh(S) + 8
    self:scrolled("fields", mx, by, mw, h - (by - y), function(top)
        local cols = mw > 620 and 2 or 1
        local cw = math.floor((mw - 8 - (cols - 1) * 10) / cols)
        local ys = { top, top }
        -- the groups go where there is more room
        for _, g in ipairs(K.GROUPS) do
            local c = cols == 2 and ys[2] < ys[1] and 2 or 1
            ys[c] = self:fieldGroup(g, mx + (c - 1) * (cw + 10), ys[c], cw)
        end
        return cols == 2 and math.max(ys[1], ys[2]) or ys[1]
    end)
end

return A
