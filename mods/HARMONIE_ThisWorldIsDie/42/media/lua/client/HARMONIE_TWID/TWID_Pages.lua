--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.6: the pages of a player (client)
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
    local sel = self.map.picked == a.id
    -- the story: a few lines, all of it on the chosen card
    local story = WIN.wrap(K.Templates.storyOf(a), w - 24)
    if story[1] == "" then story = {} end
    local lines = math.min(#story, sel and 12 or 3)
    local h = fh(M) + fh(S) * 5 + 72 + lines * (fh(S) + 2) + (lines > 0 and 6 or 0)
    local st, me = C.st, C.st.me
    local here = me and me.dir == "out" and me.area == a.id
    self:card(x, y, w, h, (here or sel) and COL.gold or COL.line)
    self:hit(x, y, w, h, function() self.map.picked = a.id; self.map:show(a.x, a.y, a.cfg.w * 1.5) end, nil, true)
    local left = C.left(a.left)
    local late = left < a.cfg.warn * 60000
    local gate, gl = a.gate, a.gateLeft and C.left(a.gateLeft) or nil
    local clock = a.over and T("IGUI_TWID_TimeUp") or K.clock(gate == "soon" and a.cfg.minutes * 60000 or left)
    self:txtR(clock, x + w - 12, y + 10, late and COL.bad or COL.text, M)
    self:txt(fit(a.name, w - tw(clock, M) - 36, M), x + 12, y + 10, COL.text, M)
    local yy = y + fh(M) + 16
    -- may one travel there, and for how long
    if not a.over then
        local s = gate == "soon" and T("IGUI_TWID_Gate_soon", K.clock(gl)) or gate == "open" and (gl and T("IGUI_TWID_Gate_openleft", K.clock(gl)) or T("IGUI_TWID_Gate_open")) or T("IGUI_TWID_Gate_shut")
        self:txt(fit(s, w - 24), x + 12, yy, K.Map.GATE[gate] or COL.dim)
    end
    yy = yy + fh(S) + 5
    for i = 1, lines do
        self:txt(i == lines and #story > lines and fit(story[i] .. " ...", w - 24) or story[i], x + 12, yy, COL.dim)
        yy = yy + fh(S) + 2
    end
    if lines > 0 then yy = yy + 6 end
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
    local ne = math.max(#(a.exits or {}), a.bk and 1 or 0)
    self:pic("ic_exit", x + w / 2, yy, fh(S), fh(S), 1, COL.dim)
    self:txt(fit(ne > 0 and T("IGUI_TWID_CardExits", tostring(ne)) or T("IGUI_TWID_CardAnywhere"), w / 2 - fh(S) - 18), x + w / 2 + 6 + fh(S), yy, COL.text)
    yy = yy + fh(S) + 5
    local lv2 = WIN.lootLevel(a.cfg)
    self:pic("g_loot", x + 12, yy, fh(S), fh(S), 1, COL.dim)
    self:txt(fit(T("IGUI_TWID_Loot_" .. lv2), w / 2 - 30), x + 18 + fh(S), yy, lv2 == 3 and COL.good or COL.text)
    -- how many vehicles there are is not told (owner)
    if a.bk then self:txt(fit(T("IGUI_TWID_Bk_card", tostring(a.bk.n)), w / 2 - fh(S) - 18), x + w / 2 + 6 + fh(S), yy, COL.text) end
    yy = yy + fh(S) + 8
    if here then
        local p = C.me()
        local e, far = nil, 0
        if p then e, far = K.nearExit(a, p:getX(), p:getY(), p:getZ()) end
        local floor = far >= 99999 and #(a.exits or {}) > 0
        local no = (floor or e ~= nil and far > K.EXIT_REACH) and not C.admin()
        self:button(x + 12, yy, no and floor and T("IGUI_TWID_Why_bkexit") or no and T("IGUI_TWID_ToExit", string.format("%.0f", far)) or T("IGUI_TWID_GoHome"), not no and function() C.send("home") end or nil, { w = w - 24, gold = true, off = no, tip = T(e and "IGUI_TWID_GoExitTip" or "IGUI_TWID_GoHomeTip") })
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
    if a.bk and a.bk.bad then return T("IGUI_TWID_Why_nobunker") end
    if a.gate == "soon" then return T("IGUI_TWID_Why_soon") elseif a.gate == "shut" then return T("IGUI_TWID_Why_shut") end
    if C.left(a.left) < 60000 then return T("IGUI_TWID_Why_late") end
    if a.seats + n > a.cfg.people then return T("IGUI_TWID_Why_full", tostring(math.max(0, a.cfg.people - a.seats))) end
    if n > 1 and st.party.leader ~= K.nameOf(C.me()) then return T("IGUI_TWID_Why_leader", st.party.leader) end
    if n > 1 then
        for _, m in ipairs(st.party.list) do if m.name ~= st.party.leader and not m.ready then return T("IGUI_TWID_Why_notready", m.name) end end
    end
    local p = C.me()
    if K.on("TravelFromColonyOnly") and C.outside() then return T("IGUI_TWID_Why_notcolony", K.nameOf(p)) end
    return nil
end
function W:showColony(c) self.map:show(c.x, c.y, math.max(c.w, c.h) * 2) end
-- the way from one colony to another
function W:colonyCard(x, y, w)
    local st, p = C.st, C.me()
    local rh = fh(S) + 14
    local h = fh(M) + 24 + #st.colonies * (rh + 4)
    self:card(x, y, w, h, COL.line)
    self:txt(T("IGUI_TWID_Col_title"), x + 12, y + 10, COL.gold, M)
    local why = st.me and T("IGUI_TWID_Why_away", K.nameOf(p)) or K.on("TravelFromColonyOnly") and C.outside() and T("IGUI_TWID_Why_notcolony", K.nameOf(p)) or nil
    local yy = y + fh(M) + 16
    local bw = math.max(tw(T("IGUI_TWID_Col_go")), tw(T("IGUI_TWID_Col_here"))) + 20
    for _, c in ipairs(st.colonies) do
        local here = p and K.inColony(c, p:getX(), p:getY())
        self:rect(x + 8, yy, w - 16, rh, 1, COL.gap)
        local room = w - bw - 44
        if c.id == st.home then
            self:pic("ic_house", x + 14, yy + 7, fh(S), fh(S), 1, COL.good)
            self:hit(x + 8, yy, fh(S) + 12, rh, nil, T("IGUI_TWID_Col_homeTip"), false)
        end
        self:txt(fit(c.name, room - fh(S)), x + 22 + fh(S), yy + 7, here and COL.good or COL.text)
        self:hit(x + 22 + fh(S), yy, room - fh(S), rh, function() self:showColony(c) end, nil, true)
        local no = here or why ~= nil
        self:button(x + w - bw - 12, yy + 3, T(here and "IGUI_TWID_Col_here" or "IGUI_TWID_Col_go"), not no and function() C.send("colony", { id = c.id }) end or nil, { w = bw, h = rh - 6, gold = not here, off = no, tip = not here and (why or T("IGUI_TWID_Col_goTip")) or nil })
        yy = yy + rh + 4
    end
    return y + h + 10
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
    if #st.colonies > 0 then jump(T("IGUI_TWID_Colony"), function()
        self.colAt = self.colAt and self.colAt < #st.colonies and self.colAt + 1 or 1
        self:showColony(st.colonies[self.colAt])
    end) end
    local rx = x + mw + 14
    self:txt(T("IGUI_TWID_OpenAreas", tostring(#st.areas)), rx, y, COL.gold, M)
    local ly = y + fh(M) + 10
    local lh = h - fh(M) - 10
    if st.me and not C.area(st.me.area) and st.me.dir == "back" then self:txt(T("IGUI_TWID_OnWayBack"), rx, ly, COL.dim); ly = ly + fh(S) + 8; lh = lh - fh(S) - 8 end
    local cols = K.on("ColonyTravel") and #st.colonies > 1
    -- outside of every colony without a trip: nobody is stuck there
    if not st.me and C.outside() then
        local s = WIN.wrap(T("IGUI_TWID_Rescue_text"), rw - 24)
        local ch = #s * (fh(S) + 2) + fh(S) + 36
        self:card(rx, ly, rw, ch, COL.gold)
        local cy = self:para(T("IGUI_TWID_Rescue_text"), rx + 12, ly + 10, rw - 24, COL.text)
        self:button(rx + 12, cy + 6, T(C.homeUntil and "IGUI_TWID_Rescue_stop" or "IGUI_TWID_Rescue_go"), function() if not C.homeUntil then K.closeWindow() end; C.send("home") end, { w = rw - 24, gold = not C.homeUntil })
        ly, lh = ly + ch + 10, lh - ch - 10
    end
    if #st.areas == 0 and not cols then
        self:card(rx, ly, rw, 150)
        self:pic("ic_fog", rx + rw / 2 - 28, ly + 16, 56, 56, 1, COL.dim)
        local yy = ly + 82
        for _, l in ipairs(WIN.wrap(T("IGUI_TWID_NoAreas"), rw - 30)) do self:txtC(l, rx + rw / 2, yy, COL.dim); yy = yy + fh(S) + 2 end
        return
    end
    self:scrolled("areas", rx, ly, rw, lh, function(yy)
        if cols then yy = self:colonyCard(rx, yy, rw - 8) end
        if #st.areas == 0 then return self:para(T("IGUI_TWID_NoAreas"), rx + 8, yy + 6, rw - 24, COL.dim) end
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
        for _, m in ipairs(q.list) do if m.name == me then mine = m end end
        -- any number of people: the list scrolls when it is longer than the page
        local rh = fh(S) + 18
        local listH = math.min(#q.list * (rh + 6) + 4, math.max(rh * 2, y + h - yy - fh(S) * 6 - 60))
        self:scrolled("party", x + 4, yy, lw - 8, listH, function(yy)
        for _, m in ipairs(q.list) do
            self:rect(x + 12, yy, lw - 24, rh, 1, COL.gap)
            local ok = m.ready or m.name == q.leader
            self:rect(x + 22, yy + rh / 2 - 5, 10, 10, 1, not m.online and COL.off or ok and COL.good or COL.gold)
            self:txt(fit(m.name, lw - 330), x + 42, yy + 9, COL.text)
            local s = not m.online and "offline" or m.stage and (m.stage == "in" or m.stage == "guard") and "inarea" or m.stage and "travel" or m.name == q.leader and "leader" or m.ready and "isready" or "waiting"
            -- where they are; whether they are ready says the square, and the words while they are in a colony
            local mate = m.online and K.Party and K.Party.of(m.name)
            local words = T("IGUI_TWID_Party_" .. s)
            if mate and mate.w == "area" then words = K.Party.where(mate) elseif mate and mate.w ~= "travel" then words = K.Party.where(mate) .. " / " .. words end
            self:txtR(fit(words, lw - (lead and 160 or 74) - math.min(tw(m.name), lw - 330)), x + lw - (lead and 110 or 24), yy + 9, COL.dim)
            if lead and m.name ~= me then self:button(x + lw - 98, yy + 4, T("IGUI_TWID_Kick"), function() C.send("kick", { who = m.name }) end, { w = 80, h = rh - 8 }) end
            yy = yy + rh + 6
        end
        return yy
        end)
        yy = yy + listH + 8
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

-- ------------------------------------------------------------------ missions
local MLV = { COL.good, COL.gold, COL.bad }
function WIN.lvColor(lv) return MLV[K.Missions.tier(lv or 1)] end
-- the level as skulls, the last one ends at x -> how wide it is; all: with the empty ones up to 5
function W:skulls(x, y, lv, all)
    local s = fh(S)
    local n = all and 5 or lv
    for i = 1, n do self:pic("ic_skull", x - (n - i + 1) * (s + 1), y, s, s, i <= lv and 1 or 0.16, i <= lv and WIN.lvColor(lv) or COL.text) end
    return n * (s + 1)
end
-- how the level came about
function WIN.misWhyLevel(m)
    local l = {}
    for _, q in ipairs(K.Missions.parts(m)) do l[#l + 1] = T("IGUI_TWID_Lvp_" .. q[1]) .. " " .. string.format("%.0f", q[2]) end
    local _, mean = K.Missions.level(m)
    return T("IGUI_TWID_Lvp_sum", table.concat(l, " + "), string.format("%.1f", mean))
end
local names = {}
function WIN.itemName(ft)
    if not names[ft] then
        local ok, n = false, nil
        if getItemNameFromFullType then ok, n = pcall(getItemNameFromFullType, ft) end
        names[ft] = ok and n and tostring(n) ~= "" and tostring(n) or ft
    end
    return names[ft]
end
local function num(n) return string.format("%.0f", n or 0) end
-- what to do, in one line
function WIN.misTitle(m)
    if m.kind == "bring" then return T("IGUI_TWID_Mis_bring", num(m.n), WIN.itemName(m.item)) end
    if m.kind == "clean" then return T("IGUI_TWID_Mis_clean", num(m.n), num(m.max)) end
    return T("IGUI_TWID_Mis_" .. m.kind, num(m.n))
end
-- the name and the story: of the book in everybody's own language, or an admin's own words
function WIN.misName(m)
    if m.tpl and K.Missions.BY[m.tpl] then return T("IGUI_TWID_Book_" .. m.tpl) end
    return m.title and m.title ~= "" and m.title or T("IGUI_TWID_Mshort_" .. m.kind)
end
function WIN.misStory(m)
    if m.tpl and K.Missions.BY[m.tpl] then return T("IGUI_TWID_Book_" .. m.tpl .. "_t") end
    return m.story or ""
end
-- under which conditions, or nil
function WIN.misCond(m)
    local l = {}
    if m.zone then l[#l + 1] = T("IGUI_TWID_Opt_kind_" .. m.zone) end
    if m.place then l[#l + 1] = T("IGUI_TWID_Cond_bunker") end
    if m.night then l[#l + 1] = T("IGUI_TWID_Cond_night") end
    if m.team then l[#l + 1] = m.team == 1 and T("IGUI_TWID_Cond_solo") or T("IGUI_TWID_Cond_team", num(m.team)) end
    if m.limit then l[#l + 1] = T("IGUI_TWID_Cond_limit", num(m.limit)) end
    if m.melee then l[#l + 1] = T("IGUI_TWID_Cond_melee") end
    if m.bare then l[#l + 1] = T("IGUI_TWID_Cond_bare") end
    return #l > 0 and T("IGUI_TWID_Cond", table.concat(l, ", ")) or nil
end
-- how far it is: a share, and in words
WIN.COUNTED = { hunt = true, spree = true, scout = true, bring = true, trips = true, core = true, deep = true }
function WIN.misProgress(m)
    if m.done then return 1, T("IGUI_TWID_Mis_done") end
    local me = C.st.me
    local on = me ~= nil and me.dir == "out" and me.ms ~= nil
    local a = on and C.area(me.area) or nil
    local add = K.nowMs() - (C.stAt or K.nowMs())
    -- this trip cannot count
    local bad
    if on then
        if m.zone and (not a or a.cfg.kind ~= m.zone) then bad = "zone"
        elseif K.Missions.below(m) and not (a and a.bk) then bad = "bunker"
        elseif m.team and (me.most or 1) > m.team then bad = "comp"
        elseif m.limit and me.ms + add > m.limit * 60000 then bad = "late"
        elseif m.bare and (WIN.COUNTED[m.kind] and m.kind ~= "trips" and me.mask or (me.mms or 0) > K.Missions.MASK_MS and (m.kind == "trips" or not WIN.COUNTED[m.kind])) then bad = "mask"
        elseif m.kind == "quiet" and (me.kills or 0) > 0 then bad = "loud"
        elseif m.kind == "clean" and C.rad and math.floor(C.rad.v) > m.max then bad = "rad" end
    end
    if bad then return WIN.COUNTED[m.kind] and (m.p or 0) / m.n or 0, T("IGUI_TWID_Mbad_" .. bad), true end
    if WIN.COUNTED[m.kind] then return (m.p or 0) / m.n, num(m.p) .. " / " .. num(m.n) .. (on and m.night and not me.night and "   " .. T("IGUI_TWID_Mis_waitnight") or "") .. (on and m.limit and "   " .. T("IGUI_TWID_Mis_lefttime", K.clock(m.limit * 60000 - me.ms - add)) or "") end
    if not on then return 0, T("IGUI_TWID_Mis_trip") end
    local ms = m.night and (me.nms or 0) + (me.night and add or 0) or me.ms + add
    if ms >= m.n * 60000 then return 1, T("IGUI_TWID_Mis_gohome") end
    return ms / (m.n * 60000), K.clock(ms) .. " / " .. K.clock(m.n * 60000) .. (m.night and not me.night and "   " .. T("IGUI_TWID_Mis_waitnight") or "")
end
function WIN.misReward(m) return T("IGUI_TWID_Points", num(K.Missions.points(m))) end
-- why nothing can be pressed (the server checks everything again)
function WIN.misWhy()
    local st, p = C.st, C.me()
    if st.me then return T("IGUI_TWID_Why_away", K.nameOf(p)) end
    if C.outside() then return T("IGUI_TWID_Mis_incolony") end
    return nil
end
-- why no card can be taken now
function WIN.misNoTake()
    local q = C.st.mis
    if K.Missions.used(q) >= K.num("MissionSlots") then return T("IGUI_TWID_Mis_full") end
    local cool = q.cool and C.left(q.cool) or 0
    return cool > 0 and T("IGUI_TWID_Mis_cool", K.clock(cool)) or nil
end
-- show: only to look at (the form of the admins)
function W:misCard(m, x, y, w, mine, why, show)
    local tl, rl = WIN.wrap(WIN.misTitle(m), w - 36), WIN.wrap(T("IGUI_TWID_Mis_reward", WIN.misReward(m)), w - 36)
    local story, cond = WIN.misStory(m), WIN.misCond(m)
    local sl, cl = story ~= "" and WIN.wrap(story, w - 36) or {}, cond and WIN.wrap(cond, w - 36) or {}
    local lh, bh = fh(S) + 2, fh(S) + 10
    local h = 14 + (#tl + #rl + #sl + #cl) * lh + fh(M) + 14 + (show and 4 or bh + 12) + (mine and lh + 14 or 0)
    self:rect(x, y, w, h, 1, COL.gap)
    self:rect(x, y, 4, h, 1, WIN.lvColor(m.lv))
    self:hit(x, y, w, h, nil, WIN.misTitle(m) .. "|" .. T("IGUI_TWID_Mis_" .. m.kind .. "_t") .. " " .. WIN.misWhyLevel(m), false)
    local yy = y + 10
    local lw = self:skulls(x + w - 14, yy + 3, m.lv, true)
    self:txt(fit(WIN.misName(m), w - 48 - lw, M), x + 18, yy, COL.text, M)
    yy = yy + fh(M) + 4
    for _, l in ipairs(sl) do self:txt(l, x + 18, yy, COL.dim); yy = yy + lh end
    yy = yy + 4
    for _, l in ipairs(tl) do self:txt(l, x + 18, yy, COL.gold); yy = yy + lh end
    for _, l in ipairs(cl) do self:txt(l, x + 18, yy, COL.text); yy = yy + lh end
    yy = yy + 4
    for _, l in ipairs(rl) do self:txt(l, x + 18, yy, COL.dim); yy = yy + lh end
    yy = yy + 6
    if show then return y + h + 10 end
    if mine then
        local part, s, bad = WIN.misProgress(m)
        self:txt(fit(s, w - 36), x + 18, yy, m.done and COL.good or bad and COL.bad or COL.gold)
        yy = yy + lh + 2
        self:rect(x + 18, yy, w - 36, 6, 1, COL.panel)
        self:rect(x + 18, yy, (w - 36) * K.clamp(part, 0, 1), 6, 1, m.done and COL.good or COL.gold)
        yy = yy + 12
        local half = math.floor((w - 42) / 2)
        if m.done then self:button(x + 18, yy, why or T("IGUI_TWID_Mis_claim"), not why and function() C.send("mClaim", { id = m.id }) end or nil, { w = w - 36, gold = true, off = why ~= nil })
        else
            local bring = m.kind == "bring"
            if bring then self:button(x + 18, yy, why or T("IGUI_TWID_Mis_give"), not why and function() C.send("mGive", { id = m.id }) end or nil, { w = half, gold = true, off = why ~= nil, tip = T("IGUI_TWID_Mis_giveTip") }) end
            local sure = WIN.misSure == m.id and K.nowMs() - (WIN.misSureAt or 0) < 3000
            if not m.daily then self:button(x + 24 + half, yy, T(sure and "IGUI_TWID_Mis_dropSure" or "IGUI_TWID_Mis_drop"), not why and function()
                if sure then C.send("mDrop", { id = m.id }); WIN.misSure = nil else WIN.misSure, WIN.misSureAt = m.id, K.nowMs() end
            end or nil, { w = half, bad = sure, off = why ~= nil, tip = why or T("IGUI_TWID_Mis_dropTip") })
            elseif not bring then self:txt(fit(T("IGUI_TWID_Mis_today"), w - 36), x + 18, yy + 5, COL.off) end
        end
    else
        local no = why or WIN.misNoTake()
        self:button(x + 18, yy, no or T("IGUI_TWID_Mis_take"), not no and function() C.send("mTake", { id = m.id }) end or nil, { w = w - 36, gold = true, off = no ~= nil })
    end
    return y + h + 10
end
-- how likely 1 to 5 skulls are; ends at x
function W:chances(x, y, mode)
    local l, sum = K.Missions.chances(mode)
    for i = 5, 1, -1 do
        local s = string.format("%.0f", l[i] * 100 / sum) .. "%"
        self:txtR(s, x, y, COL.dim)
        x = x - tw(s) - 4
        x = x - self:skulls(x, y + 2, i) - 14
    end
end
function W:page_missions(x, y, w, h)
    local q = C.st.mis
    if not q then
        local yy = self:zone(x, y, math.min(w, 760), 140, T("IGUI_TWID_Tab_missions"), "tab_missions")
        self:para(T("IGUI_TWID_Mis_off"), x + 14, yy, math.min(w, 760) - 28, COL.dim)
        return
    end
    local lw = math.floor((w - 14) * 0.5)
    local why = WIN.misWhy()
    local function cards(id, x0, y0, w0, h0, lists)
        self:scrolled(id, x0 + 8, y0, w0 - 16, h0, function(top)
            local cols = w0 > 640 and 2 or 1
            local cw = math.floor((w0 - 32 - (cols - 1) * 10) / cols)
            for _, l in ipairs(lists) do
                if #l > 0 then
                    if l.title then self:txt(l.title, x0 + 14, top + 2, COL.gold); top = top + fh(S) + 10 end
                    local ys = { top, top }
                    for _, m in ipairs(l) do
                        local c = cols == 2 and ys[2] < ys[1] and 2 or 1
                        ys[c] = self:misCard(m, x0 + 12 + (c - 1) * (cw + 10), ys[c], cw, l.mine, why)
                    end
                    top = math.max(ys[1], ys[2]) + 4
                end
            end
            return top
        end)
    end
    -- mine: those of the day, then those of the board
    local day, more = { mine = true }, { mine = true, title = T("IGUI_TWID_Mis_fromboard") }
    for _, m in ipairs(q.active) do
        local l = m.daily and day or more
        l[#l + 1] = m
    end
    local slots, used = K.num("MissionSlots"), K.Missions.used(q)
    local free = math.max(0, slots - used)
    local yy = self:zone(x, y, lw, h, T("IGUI_TWID_Mis_mine", num(used) .. " / " .. num(slots)), "tab_missions")
    local s = free > 0 and T("IGUI_TWID_Mis_free", num(free)) or T("IGUI_TWID_Mis_full")
    self:txt(fit(s .. "   " .. T("IGUI_TWID_Mis_count", num(q.n)), lw - 28), x + 14, yy, free > 0 and COL.good or COL.dim)
    yy = yy + fh(S) + 10
    local at = string.format("%02d:00", K.num("MissionHour"))
    if K.num("MissionDaily") > 0 then
        local l = {}
        for i, id in ipairs(K.Missions.MODES) do l[i] = { id, T("IGUI_TWID_Mode_" .. id), T("IGUI_TWID_Mode_tip", at) } end
        yy = self:chips(x + 12, yy, lw - 24, l, q.mode, function(id) if id ~= q.mode then C.send("mMode", { mode = id }) end end)
        self:chances(x + lw - 16, yy, q.mode)
        yy = yy + fh(S) + 4
        if q.mode ~= q.drawn then self:txt(fit(T("IGUI_TWID_Mode_next", at), lw - 28), x + 14, yy, COL.gold); yy = yy + fh(S) + 4 end
        yy = yy + 6
    end
    if #q.active == 0 then self:para(T("IGUI_TWID_Mis_none"), x + 14, yy, lw - 28, COL.dim)
    else cards("mine", x, yy, lw, h - (yy - y) - 10, { day, more }) end
    local rx, rw = x + lw + 14, w - lw - 14
    yy = self:zone(rx, y, rw, h, T("IGUI_TWID_Mis_board", num(#q.list)), "ic_house")
    self:txt(fit(T("IGUI_TWID_Mis_next", K.clock(C.left(q.left)), at), rw - (C.admin() and 170 or 28)), rx + 14, yy, COL.dim)
    if C.admin() then self:button(rx + rw - 152, y + 8, T("IGUI_TWID_Mis_make"), function() self:setTab("make") end, { w = 142, gold = true, tip = T("IGUI_TWID_Mis_makeTip") }) end
    yy = yy + fh(S) + 10
    self:chances(rx + rw - 16, yy, "normal")
    yy = yy + fh(S) + 10
    if #q.list == 0 then self:para(T("IGUI_TWID_Mis_empty"), rx + 14, yy, rw - 28, COL.dim)
    else cards("board", rx, yy, rw, h - (yy - y) - 10, { q.list }) end
end

-- ------------------------------------------------------------------ body: radiation, mask, what is where
local ZONES = { "colony", "safehouse", "normal", "contaminated", "danger", "outside", "expired" }
function WIN.levelText(lv) return T("IGUI_TWID_Level_" .. lv) end
-- "+5 every 30 s"
function WIN.signed(n) return (n > 0 and "+" or "") .. string.format("%.0f", n) end
function WIN.rate(n)
    if n == 0 then return T("IGUI_TWID_Rate_0") end
    return T("IGUI_TWID_Rate", WIN.signed(n), num(K.Rad.PERIOD))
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
    self:txt(fit(T("IGUI_TWID_Body_cap", string.format("%.0f", 100 - math.floor(v / 2))), lw - 32), x + 16, yy, COL.text)
    yy = yy + fh(S) + 6
    self:para(T(v >= 100 and "IGUI_TWID_Body_full" or "IGUI_TWID_Body_help"), x + 16, yy, lw - 32, v >= 100 and COL.bad or COL.dim, nil, math.max(1, math.floor((y + top - yy - 6) / (fh(S) + 2))))
    -- now, and the mask
    local rx = x + lw + 14
    yy = self:zone(rx, y, lw, top, T("IGUI_TWID_Body_now"), "ic_mask")
    local lc = LV[r.lv + 1]
    self:rect(rx + 16, yy + 6, 12, 12, 1, lc)
    self:txt(fit(WIN.levelText(r.lv), lw * 0.5, M), rx + 38, yy, lc, M)
    -- the step comes on the clock of the server
    local wait = (r.next or 0) - (K.nowMs() - (r.at or K.nowMs())) / 1000
    wait = wait - math.floor(wait / K.Rad.PERIOD) * K.Rad.PERIOD
    local bare = r.raw > 0 and not r.safe and C.bare()
    local step = (r.step or 0) + (bare and K.num("RadNoSuit") or 0)
    self:txtR(WIN.rate(step) .. (step ~= 0 and "   " .. T("IGUI_TWID_Rate_next", num(math.ceil(wait))) or ""), rx + lw - 16, yy + 4, COL.dim)
    yy = yy + fh(M) + 6
    self:txt(fit(T("IGUI_TWID_Body_place", T("IGUI_TWID_Zone_" .. r.zone)) .. (r.hot and "  " .. T("IGUI_TWID_Body_hot") or ""), lw - 32), rx + 16, yy, r.hot and COL.bad or COL.text)
    yy = yy + fh(S) + 4
    self:txt(fit(T(r.inside and "IGUI_TWID_Body_inside" or "IGUI_TWID_Body_outside"), lw - 32), rx + 16, yy, r.inside and COL.good or COL.dim)
    yy = yy + fh(S) + 10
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
    if bare or (r.burns or 0) > 0 then self:txt(fit(bare and T("IGUI_TWID_Body_skin", string.format("%.0f", K.num("RadNoSuit")), string.format("%.0f", r.burns or 0)) or T("IGUI_TWID_Body_burns", string.format("%.0f", r.burns)), lw - 32), rx + 16, y + top - fh(S) - 10, COL.bad) end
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
                self:txt(fit(WIN.levelText(lv) .. "  " .. WIN.rate(K.Rad.step(lv)), w * 0.27), cx + 18, ly + 5, LV[lv + 1])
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
    local q = C.st.stat
    if q then
        local all = { { "trips", num(q.trips) }, { "home", num(q.home) }, { "dead", num(q.dead) }, { "kills", num(q.kills) }, { "time", K.clock(q.ms) }, { "missions", num(C.st.mis and C.st.mis.n or 0) } }
        local bw = (cw - 24) / #all
        for i, e in ipairs(all) do
            self:txtC(e[2], x + 12 + bw * (i - 0.5), yy, COL.gold, M)
            self:txtC(fit(T("IGUI_TWID_Stat_" .. e[1]), bw - 6), x + 12 + bw * (i - 0.5), yy + fh(M) + 2, COL.dim)
        end
        yy = yy + fh(M) + fh(S) + 16
    end
    if #list == 0 then self:para(T("IGUI_TWID_Log_none"), x + 14, yy, cw - 28, COL.dim); return end
    self:scrolled("log", x + 8, yy, cw - 16, h - (yy - y) - 10, function(ly)
        for _, e in ipairs(list) do
            local more = e.ms > 0 and e.k ~= nil
            local rh = fh(S) * (more and 3 or 2) + 22
            self:rect(x + 12, ly, cw - 32, rh, 1, COL.gap)
            local good = e.why == "home"
            self:rect(x + 12, ly, 4, rh, 1, good and COL.good or COL.bad)
            self:txt(fit(e.name, cw - 330), x + 28, ly + 8, COL.text)
            self:txt(fit(T("IGUI_TWID_Back_" .. e.why), cw - 330), x + 28, ly + 10 + fh(S), good and COL.good or COL.bad)
            self:txtR(e.ms > 0 and T("IGUI_TWID_Log_inside", K.clock(e.ms)) or T("IGUI_TWID_Log_never"), x + cw - 34, ly + 8, COL.dim)
            local min = math.max(0, math.floor((K.nowMs() - e.at) / 60000))
            self:txtR(min < 120 and T("IGUI_TWID_Log_minago", tostring(min)) or T("IGUI_TWID_Log_hourago", tostring(math.floor(min / 60))), x + cw - 34, ly + 10 + fh(S), COL.dim)
            if more then self:txt(fit(T("IGUI_TWID_Log_more", num(e.k), num(e.r), num(e.m)), cw - 60), x + 28, ly + 12 + fh(S) * 2, COL.dim) end
            ly = ly + rh + 6
        end
        return ly
    end)
end

-- ------------------------------------------------------------------ guide: one card a step
WIN.GUIDE = { { "open", "tab_map" }, { "travel", "tab_party" }, { "load", "ic_clock" }, { "guard", "ic_shield" }, { "search", "ic_zombie" }, { "mask", "ic_mask" }, { "missions", "tab_missions" }, { "home", "ic_exit" }, { "body", "ic_house" }, { "suit", "ic_mask" }, { "bunker", "ic_exit" } }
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
