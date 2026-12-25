--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.3.0: the pages of a player (client)
-- map, party, missions, body, log, guide
--============================================================================

require "HARMONIE_TWID/TWID_Window"
local K = HARMONIE_TWID
local C = K.Client
local T = K.T
local WIN = K.Window
local W, COL, S, M, L = WIN.Class, WIN.COL, WIN.S, WIN.M, WIN.L
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit

-- "few", "many" ... instead of numbers a player would not understand
function WIN.level(cfg)
    local d = cfg.zdens
    if K.zombieBudget(cfg) == 0 then return 0 elseif d <= 10 then return 1 elseif d <= 30 then return 2 elseif d <= 70 then return 3 end
    return 4
end
local LEVEL = { COL.good, COL.good, COL.gold, COL.bad, COL.bad }

-- ------------------------------------------------------------------ map
function W:areaCard(a, x, y, w)
    local h = fh(M) + fh(S) * 5 + 72
    local st, me = C.st, C.st.me
    local here = me and me.dir == "out" and me.area == a.id
    local sel = self.map.picked == a.id
    self:card(x, y, w, h, (here or sel) and COL.gold or COL.line)
    self:hit(x, y, w, h, function() self.map.picked = a.id; self.map:show(a.x, a.y, a.cfg.w * 1.5) end, nil, true)
    local left = C.left(a.left)
    local late = left < a.cfg.warn * 60000
    local clock = a.over and T("IGUI_TWID_TimeUp") or K.clock(left)
    self:txtR(clock, x + w - 12, y + 10, late and COL.bad or COL.text, M)
    self:txt(fit(a.name, w - tw(clock, M) - 36, M), x + 12, y + 10, COL.text, M)
    local yy = y + fh(M) + 18
    local lv = WIN.level(a.cfg)
    self:pic("ic_zombie", x + 12, yy, fh(S), fh(S), 1, LEVEL[lv + 1])
    self:txt(T("IGUI_TWID_Zlevel_" .. lv), x + 18 + fh(S), yy, LEVEL[lv + 1])
    self:pic("ic_people", x + w / 2, yy, fh(S), fh(S), 1, COL.dim)
    local full = a.seats >= a.cfg.people
    self:txt(T("IGUI_TWID_Seats", tostring(a.seats), tostring(a.cfg.people)), x + w / 2 + 6 + fh(S), yy, full and COL.bad or COL.text)
    yy = yy + fh(S) + 5
    local kc = K.Map.KIND[a.cfg.kind] or K.Map.KIND.normal
    self:pic("ic_rad", x + 12, yy, fh(S), fh(S), 1, kc)
    self:txt(fit(T("IGUI_TWID_Opt_kind_" .. a.cfg.kind), w / 2 - 30), x + 18 + fh(S), yy, kc)
    self:hit(x, yy, w / 2, fh(S), nil, T("IGUI_TWID_Opt_kind_" .. a.cfg.kind) .. "|" .. WIN.kindTip(a.cfg.kind), false)
    local ne = #(a.exits or {})
    self:pic("ic_exit", x + w / 2, yy, fh(S), fh(S), 1, COL.dim)
    self:txt(fit(ne > 0 and T("IGUI_TWID_CardExits", tostring(ne)) or T("IGUI_TWID_CardAnywhere"), w / 2 - fh(S) - 18), x + w / 2 + 6 + fh(S), yy, COL.text)
    yy = yy + fh(S) + 5
    local lv2 = WIN.lootLevel(a.cfg)
    self:pic("g_loot", x + 12, yy, fh(S), fh(S), 1, COL.dim)
    self:txt(fit(T("IGUI_TWID_Loot_" .. lv2), w / 2 - 30), x + 18 + fh(S), yy, lv2 == 3 and COL.good or COL.text)
    self:pic("g_cars", x + w / 2, yy, fh(S), fh(S), 1, COL.dim)
    self:txt(fit(T("IGUI_TWID_CardCars", string.format("%.0f", K.on("AreaCars") and a.cfg.cars or 0)), w / 2 - fh(S) - 18), x + w / 2 + 6 + fh(S), yy, COL.text)
    yy = yy + fh(S) + 5
    self:txt(fit(T("IGUI_TWID_CardParty", tostring(a.cfg.party)), w - 24), x + 12, yy, COL.dim)
    yy = yy + fh(S) + 8
    if here then
        local p = C.me()
        local e, far = nil, 0
        if p then e, far = K.nearExit(a, p:getX(), p:getY()) end
        local no = e ~= nil and far > K.EXIT_REACH and not C.admin()
        self:button(x + 12, yy, no and T("IGUI_TWID_ToExit", string.format("%.0f", far)) or T("IGUI_TWID_GoHome"), not no and function() C.send("home") end or nil, { w = w - 24, gold = true, off = no, tip = T(e and "IGUI_TWID_GoExitTip" or "IGUI_TWID_GoHomeTip") })
    else
        local why = WIN.whyNot(a)
        self:button(x + 12, yy, why or T(st.party and #st.party.list > 1 and "IGUI_TWID_TravelParty" or "IGUI_TWID_Travel"), not why and function() C.send("travel", { area = a.id }) end or nil,
            { w = w - 24, gold = true, off = why ~= nil, tip = why and nil or T("IGUI_TWID_TravelTip") })
    end
    return y + h + 10
end
-- 0 nothing, 1 little, 2 as usual, 3 plenty: the middle of all kinds
function WIN.lootLevel(cfg)
    if not K.on("AreaLoot") then return 2 end
    local n = 0
    for _, cat in ipairs(K.Loot.CATS) do n = n + K.Loot.times(cfg, cat) / #K.Loot.CATS end
    return n == 0 and 0 or n < 0.65 and 1 or n <= 1.4 and 2 or 3
end
-- "with a mask: light, without: dense"
function WIN.kindTip(zone)
    return T("IGUI_TWID_KindTip", T("IGUI_TWID_Level_" .. K.Rad.level(zone, false, true)), T("IGUI_TWID_Level_" .. K.Rad.level(zone, false, false)))
end
-- why the button is grey (the server checks everything again)
function WIN.whyNot(a)
    local st = C.st
    if st.me then return T("IGUI_TWID_Why_away", K.nameOf(C.me())) end
    local n = st.party and #st.party.list or 1
    if C.left(a.left) < 60000 then return T("IGUI_TWID_Why_late") end
    if n > a.cfg.party then return T("IGUI_TWID_Why_partybig", tostring(a.cfg.party)) end
    if a.seats + n > a.cfg.people then return T("IGUI_TWID_Why_full", tostring(math.max(0, a.cfg.people - a.seats))) end
    if n > 1 and st.party.leader ~= K.nameOf(C.me()) then return T("IGUI_TWID_Why_leader", st.party.leader) end
    if n > 1 then
        for _, m in ipairs(st.party.list) do if m.name ~= st.party.leader and not m.ready then return T("IGUI_TWID_Why_notready", m.name) end end
    end
    local p = C.me()
    if st.colony and K.on("TravelFromColonyOnly") and not C.admin() and p and not K.inColony(st.colony, p:getX(), p:getY()) then return T("IGUI_TWID_Why_notcolony", K.nameOf(p)) end
    return nil
end
function W:page_map(x, y, w, h)
    local st = C.st
    local rw = math.max(330, math.min(430, w * 0.29))
    local mw = w - rw - 14
    self:place(self.map, x, y, mw, h)
    self.map.draft, self.map.onPick, self.map.hint, self.map.coords = nil, nil, nil, nil
    self:frame(x - 1, y - 1, mw + 2, h + 2, 1, COL.line)
    -- quick jumps on the map
    local by = y + 10
    local function jump(label, fn)
        local bw = self:button(x + 10, by, label, fn, { w = math.min(170, tw(label) + 24) })
        by = by + fh(S) + 14
        return bw
    end
    jump(T("IGUI_TWID_Jump_me"), function() local p = C.me(); if p then self.map:show(p:getX(), p:getY(), 400) end end)
    if st.colony then jump(T("IGUI_TWID_Colony"), function() self.map:show(st.colony.x, st.colony.y, math.max(st.colony.w, st.colony.h) * 2) end) end
    local rx = x + mw + 14
    self:txt(T("IGUI_TWID_OpenAreas", tostring(#st.areas)), rx, y, COL.gold, M)
    local ly = y + fh(M) + 10
    local lh = h - fh(M) - 10
    if st.me and not C.area(st.me.area) and st.me.dir == "back" then self:txt(T("IGUI_TWID_OnWayBack"), rx, ly, COL.dim); ly = ly + fh(S) + 8; lh = lh - fh(S) - 8 end
    if #st.areas == 0 then
        self:card(rx, ly, rw, 150)
        self:pic("ic_fog", rx + rw / 2 - 28, ly + 16, 56, 56, 1, COL.dim)
        local yy = ly + 82
        for _, l in ipairs(WIN.wrap(T("IGUI_TWID_NoAreas"), rw - 30)) do self:txtC(l, rx + rw / 2, yy, COL.dim); yy = yy + fh(S) + 2 end
        return
    end
    self:scrolled("areas", rx, ly, rw, lh, function(yy)
        for _, a in ipairs(st.areas) do yy = self:areaCard(a, rx, yy, rw - 8) end
        return yy
    end)
end

-- ------------------------------------------------------------------ party
function W:page_party(x, y, w, h)
    local st = C.st
    local me = K.nameOf(C.me())
    local lw = math.floor((w - 14) / 2)
    local q = st.party
    local lead = q and q.leader == me
    local yy = self:zone(x, y, lw, h, T("IGUI_TWID_Party_mine"), "tab_party")
    if #st.invites > 0 then
        for _, inv in ipairs(st.invites) do
            self:rect(x + 12, yy, lw - 24, fh(S) + 24, 1, COL.gap)
            self:txt(fit(T("IGUI_TWID_Msg_invite", inv.by), lw - 250), x + 22, yy + 12, COL.text)
            self:button(x + lw - 212, yy + 7, T("IGUI_TWID_Accept"), function() C.send("accept", { id = inv.id }) end, { w = 94, gold = true })
            self:button(x + lw - 112, yy + 7, T("IGUI_TWID_Decline"), function() C.send("decline", { id = inv.id }) end, { w = 94 })
            yy = yy + fh(S) + 32
        end
    end
    if not q then
        yy = self:para(T("IGUI_TWID_Party_none"), x + 14, yy, lw - 28, COL.dim)
    else
        local mine
        for _, m in ipairs(q.list) do
            if m.name == me then mine = m end
            local rh = fh(S) + 18
            self:rect(x + 12, yy, lw - 24, rh, 1, COL.gap)
            local ok = m.ready or m.name == q.leader
            self:rect(x + 22, yy + rh / 2 - 5, 10, 10, 1, not m.online and COL.off or ok and COL.good or COL.gold)
            self:txt(fit(m.name, lw - 330), x + 42, yy + 9, COL.text)
            local s = not m.online and "offline" or m.stage and (m.stage == "in" or m.stage == "guard") and "inarea" or m.stage and "travel" or m.name == q.leader and "leader" or m.ready and "isready" or "waiting"
            self:txtR(T("IGUI_TWID_Party_" .. s), x + lw - (lead and 110 or 24), yy + 9, COL.dim)
            if lead and m.name ~= me then self:button(x + lw - 98, yy + 4, T("IGUI_TWID_Kick"), function() C.send("kick", { who = m.name }) end, { w = 80, h = rh - 8 }) end
            yy = yy + rh + 6
        end
        yy = yy + 8
        if not lead and mine then
            self:button(x + 12, yy, T(mine.ready and "IGUI_TWID_NotReady" or "IGUI_TWID_Ready"), function() C.send("ready", { on = not mine.ready }) end, { w = lw / 2 - 16, h = fh(S) + 16, gold = not mine.ready })
        end
        self:button(x + lw / 2 + 4, yy, T("IGUI_TWID_Leave"), function() C.send("leave") end, { w = lw / 2 - 16, h = fh(S) + 16 })
        yy = yy + fh(S) + 30
        self:para(T(lead and "IGUI_TWID_Party_helplead" or "IGUI_TWID_Party_help"), x + 14, yy, lw - 28, COL.dim)
    end
    -- who is online
    local rx = x + lw + 14
    local ry = self:zone(rx, y, lw, h, T("IGUI_TWID_Party_online"), "ic_people")
    local others = {}
    for _, o in ipairs(st.online) do if o[1] ~= me then others[#others + 1] = o end end
    if #others == 0 then self:para(T("IGUI_TWID_Party_alone"), rx + 14, ry, lw - 28, COL.dim); return end
    self:scrolled("online", rx + 8, ry, lw - 16, h - (ry - y) - 10, function(oy)
        for _, o in ipairs(others) do
            local rh = fh(S) + 18
            self:rect(rx + 12, oy, lw - 32, rh, 1, COL.gap)
            self:txt(fit(o[1], lw - 200), rx + 24, oy + 9, COL.text)
            local free = not o[2] and (not q or lead)
            self:button(rx + lw - 146, oy + 4, T(o[2] and "IGUI_TWID_InParty" or "IGUI_TWID_Invite"), free and function() C.send("invite", { who = o[1] }) end or nil, { w = 118, h = rh - 8, off = not free })
            oy = oy + rh + 6
        end
        return oy
    end)
end

-- ------------------------------------------------------------------ pages that come later say so
function W:soon(x, y, w, h, id, icon, n)
    local cw = math.min(w, 760)
    local cx = x + (w - cw) / 2
    self:card(cx, y + 30, cw, 230 + fh(S) * 4)
    self:pic(icon, cx + cw / 2 - 36, y + 56, 72, 72, 1, COL.gold)
    self:txtC(T("IGUI_TWID_Tab_" .. id), cx + cw / 2, y + 144, COL.text, M)
    self:txtC(T("IGUI_TWID_Soon", tostring(n)), cx + cw / 2, y + 150 + fh(M), COL.gold)
    self:para(T("IGUI_TWID_Soon_" .. id), cx + 30, y + 166 + fh(M) + fh(S), cw - 60, COL.dim)
end
function W:page_missions(x, y, w, h) self:soon(x, y, w, h, "missions", "tab_missions", 4) end

-- ------------------------------------------------------------------ body: radiation, mask, what is where
local ZONES = { "colony", "normal", "contaminated", "danger", "outside", "expired" }
function WIN.levelText(lv) return T("IGUI_TWID_Level_" .. lv) end
-- "+1 in 2 min"
function WIN.rate(lv)
    if lv == 0 then return T("IGUI_TWID_Rate_0") end
    local s = K.Rad.SECONDS[lv] * 100 / math.max(1, K.num("RadiationPercent"))
    if s >= 60 then return T("IGUI_TWID_Rate_min", (string.format("%.1f", s / 60):gsub("%.0$", ""))) end
    return T("IGUI_TWID_Rate_s", (string.format("%.1f", s):gsub("%.0$", "")))
end
function W:page_body(x, y, w, h)
    local r = C.rad
    local LV = K.Loading.LEVEL
    if not r then
        local yy = self:zone(x, y, math.min(w, 760), 140, T("IGUI_TWID_Body_rad"), "ic_rad")
        self:para(T(K.on("Radiation") and "IGUI_TWID_Wait" or "IGUI_TWID_Body_off"), x + 14, yy, math.min(w, 760) - 28, COL.dim)
        return
    end
    local lw = math.floor((w - 14) / 2)
    local top = math.min(math.floor(h * 0.46), 330)
    -- in the body
    local yy = self:zone(x, y, lw, top, T("IGUI_TWID_Body_rad"), "ic_rad")
    local v = math.floor(r.v)
    local vc = v >= 75 and LV[4] or v >= 50 and LV[3] or v >= 25 and LV[2] or LV[1]
    self:txt(string.format("%d", v), x + 16, yy, vc, L)
    self:txt("/ 100", x + 22 + tw(string.format("%d", v), L), yy + fh(L) - fh(S) - 3, COL.dim)
    yy = yy + fh(L) + 8
    self:rect(x + 16, yy, lw - 32, 14, 1, COL.gap)
    self:rect(x + 16, yy, (lw - 32) * r.v / 100, 14, 1, vc)
    yy = yy + 24
    self:txt(fit(T("IGUI_TWID_Body_cap", string.format("%.0f", 100 - v)), lw - 32), x + 16, yy, COL.text)
    yy = yy + fh(S) + 6
    self:para(T(v >= 100 and "IGUI_TWID_Body_full" or "IGUI_TWID_Body_help"), x + 16, yy, lw - 32, v >= 100 and COL.bad or COL.dim, nil, math.max(1, math.floor((y + top - yy - 6) / (fh(S) + 2))))
    -- now, and the mask
    local rx = x + lw + 14
    yy = self:zone(rx, y, lw, top, T("IGUI_TWID_Body_now"), "ic_mask")
    local lc = LV[r.lv + 1]
    self:rect(rx + 16, yy + 6, 12, 12, 1, lc)
    self:txt(fit(WIN.levelText(r.lv), lw * 0.5, M), rx + 38, yy, lc, M)
    self:txtR(WIN.rate(r.lv), rx + lw - 16, yy + 4, COL.dim)
    yy = yy + fh(M) + 6
    self:txt(fit(T("IGUI_TWID_Body_place", T("IGUI_TWID_Zone_" .. r.zone)) .. (r.hot and "  " .. T("IGUI_TWID_Body_hot") or ""), lw - 32), rx + 16, yy, r.hot and COL.bad or COL.text)
    yy = yy + fh(S) + 14
    local mask = r.mask and T("IGUI_TWID_Mask_" .. r.mask) or T("IGUI_TWID_Mask_none")
    self:txt(fit(mask, lw - 100), rx + 16, yy, r.mask and COL.text or COL.bad)
    if r.mask then
        local low = r.left <= 0.25
        self:txtR(string.format("%.0f", math.ceil(r.left * 100 - 0.001)) .. "%", rx + lw - 16, yy, low and COL.bad or COL.good)
        yy = yy + fh(S) + 6
        self:rect(rx + 16, yy, lw - 32, 10, 1, COL.gap)
        self:rect(rx + 16, yy, (lw - 32) * r.left, 10, 1, low and COL.bad or COL.good)
        yy = yy + 18
    else yy = yy + fh(S) + 6 end
    self:para(T(r.mask and r.left > 0 and "IGUI_TWID_Mask_help" or "IGUI_TWID_Mask_need"), rx + 16, yy, lw - 32, COL.dim, nil, math.max(1, math.floor((y + top - yy - 6) / (fh(S) + 2))))
    -- the table
    local ty = y + top + 14
    local th = h - top - 14
    yy = self:zone(x, ty, w, th, T("IGUI_TWID_Table"), "g_type")
    local c1, c2 = x + w * 0.42, x + w * 0.71
    self:txt(T("IGUI_TWID_Table_mask"), c1, yy, COL.dim)
    self:txt(T("IGUI_TWID_Table_nomask"), c2, yy, COL.dim)
    yy = yy + fh(S) + 6
    self:scrolled("radtable", x + 6, yy, w - 12, ty + th - yy - 8, function(ly)
        for _, z in ipairs(ZONES) do
            local rh = fh(S) + 10
            local here = r.zone == z
            self:rect(x + 12, ly, w - 32, rh, 1, COL.gap)
            if here then self:rect(x + 12, ly, 4, rh, 1, COL.gold) end
            self:txt(fit(T("IGUI_TWID_Zone_" .. z), w * 0.42 - 40), x + 26, ly + 5, here and COL.gold or COL.text)
            for i, cx in ipairs({ c1, c2 }) do
                local lv = K.Rad.level(z, false, i == 1)
                self:rect(cx, ly + rh / 2 - 5, 10, 10, 1, LV[lv + 1])
                self:txt(fit(WIN.levelText(lv) .. "  " .. (lv > 0 and WIN.rate(lv) or ""), w * 0.27), cx + 18, ly + 5, LV[lv + 1])
            end
            ly = ly + rh + 4
        end
        return ly + 2
    end)
end

-- ------------------------------------------------------------------ log
function W:page_log(x, y, w, h)
    local list = C.st.hist or {}
    local cw = math.min(w, 980)
    local yy = self:zone(x, y, cw, h, T("IGUI_TWID_Log_title"), "tab_log")
    if #list == 0 then self:para(T("IGUI_TWID_Log_none"), x + 14, yy, cw - 28, COL.dim); return end
    self:scrolled("log", x + 8, yy, cw - 16, h - (yy - y) - 10, function(ly)
        for _, e in ipairs(list) do
            local rh = fh(S) * 2 + 20
            self:rect(x + 12, ly, cw - 32, rh, 1, COL.gap)
            local good = e.why == "home"
            self:rect(x + 12, ly, 4, rh, 1, good and COL.good or COL.bad)
            self:txt(fit(e.name, cw - 330), x + 28, ly + 8, COL.text)
            self:txt(fit(T("IGUI_TWID_Back_" .. e.why), cw - 330), x + 28, ly + 10 + fh(S), good and COL.good or COL.bad)
            self:txtR(e.ms > 0 and T("IGUI_TWID_Log_inside", K.clock(e.ms)) or T("IGUI_TWID_Log_never"), x + cw - 34, ly + 8, COL.dim)
            local min = math.max(0, math.floor((K.nowMs() - e.at) / 60000))
            self:txtR(min < 120 and T("IGUI_TWID_Log_minago", tostring(min)) or T("IGUI_TWID_Log_hourago", tostring(math.floor(min / 60))), x + cw - 34, ly + 10 + fh(S), COL.dim)
            ly = ly + rh + 6
        end
        return ly
    end)
end

-- ------------------------------------------------------------------ guide: one card a step
WIN.GUIDE = { { "open", "tab_map" }, { "travel", "tab_party" }, { "load", "ic_clock" }, { "guard", "ic_shield" }, { "search", "ic_zombie" }, { "mask", "ic_mask" }, { "home", "ic_exit" }, { "body", "ic_house" } }
function W:page_guide(x, y, w, h)
    self:scrolled("guide", x, y, w, h, function(top)
        local cols = w > 1150 and 3 or 2
        local gap = 14
        local cw = math.floor((w - 8 - gap * (cols - 1)) / cols)
        local ch = 0
        for _, g in ipairs(WIN.GUIDE) do ch = math.max(ch, #WIN.wrap(T("IGUI_TWID_Guide_" .. g[1] .. "_t"), cw - 32) * (fh(S) + 2) + fh(M) + 100) end
        for i, g in ipairs(WIN.GUIDE) do
            local c = (i - 1) - math.floor((i - 1) / cols) * cols
            local cx, cy = x + c * (cw + gap), top + math.floor((i - 1) / cols) * (ch + gap)
            self:card(cx, cy, cw, ch)
            self:pic(g[2], cx + 16, cy + 16, 44, 44, 1, COL.gold)
            self:txt(fit(T("IGUI_TWID_Guide_" .. g[1]), cw - 90, M), cx + 74, cy + 16 + (44 - fh(M)) / 2, COL.text, M)
            self:para(T("IGUI_TWID_Guide_" .. g[1] .. "_t"), cx + 16, cy + 76, cw - 32, COL.dim)
        end
        return top + math.ceil(#WIN.GUIDE / cols) * (ch + gap)
    end)
end

return W
