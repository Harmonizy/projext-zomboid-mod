--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: the Balance page of admins (client)
--
-- What was used and how it ended: sums at the top, tables on the left, the
-- log on the right. The server keeps all of it (TWID_Balance); this page asks
-- again every few seconds while it is open.
--============================================================================

require "HARMONIE_TWID/TWID_Window"
require "HARMONIE_TWID/TWID_Pages"
local K = HARMONIE_TWID
local C = K.Client
local T = K.T
local WIN = K.Window
local W, COL, S, M = WIN.Class, WIN.COL, WIN.S, WIN.M
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
K.BalancePage = K.BalancePage or {}
local P = K.BalancePage
P.view, P.page, P.tab = P.view or "all", P.page or 0, P.tab or "zone"
P.EVERY = 8000
P.TABS = { "zone", "mis", "people", "given" }
local function num(n) return string.format("%.0f", n or 0) end
local function one(n) return (string.format("%.1f", n or 0):gsub("%.0$", "")) end
local function share(a, b) return b > 0 and T("IGUI_TWID_Bal_pc", num(a * 100 / b)) or "-" end
local function mean(a, b) return b > 0 and a / b or 0 end

function P.got(a) P.data, P.at = a, K.nowMs() end
function P.ask(now)
    if not now and P.askAt and K.nowMs() - P.askAt < P.EVERY then return end
    P.askAt = K.nowMs()
    C.send("admin", { op = "balance", view = P.view, page = P.page })
end
function P.ago(at)
    local min = math.max(0, math.floor((P.data.now - at + K.nowMs() - P.at) / 60000))
    if min < 120 then return T("IGUI_TWID_Log_minago", num(min)) end
    return T("IGUI_TWID_Log_hourago", num(math.floor(min / 60)))
end
function P.zone(z) return T(z == "bunker" and "IGUI_TWID_Bal_bunker" or "IGUI_TWID_Opt_kind_" .. tostring(z)) end
local function mission(q)
    if not q.kind then return "-" end
    return WIN.misName(q)
end

-- ------------------------------------------------------------------ one line of the log -> text, colour, second line
function P.text(q)
    local who, x = q.w or "-", q.x or "-"
    if q.e == "trip" then
        return who .. " - " .. x .. ": " .. T("IGUI_TWID_Back_" .. q.why), q.why == "home" and COL.good or COL.bad,
            T("IGUI_TWID_Bal_trip", P.zone(q.z), K.clock(q.ms), num(q.k)) .. "   " .. T("IGUI_TWID_Bal_trip2", num(q.r), num(q.m), one(q.kg))
    elseif q.e == "open" then return T("IGUI_TWID_Bal_open", who, x), COL.gold, T("IGUI_TWID_Bal_open2", P.zone(q.z), num(q.n))
    elseif q.e == "close" then return T("IGUI_TWID_Bal_close", x), COL.gold, T("IGUI_TWID_Bal_close2", num(q.n), num(q.d), num(q.k)) .. "   " .. T("IGUI_TWID_Bal_close3", num(q.zm), K.clock(q.ms))
    elseif q.e == "core" then return T("IGUI_TWID_Bal_core", who, x), COL.good
    elseif q.e == "take" then return T("IGUI_TWID_Bal_take", who, mission(q)), COL.text, WIN.misLevel(q.lv)
    elseif q.e == "drop" then return T("IGUI_TWID_Bal_drop", who, mission(q)), COL.dim, WIN.misLevel(q.lv)
    elseif q.e == "done" then return T("IGUI_TWID_Bal_done", who, mission(q)), COL.good, WIN.misLevel(q.lv)
    elseif q.e == "paid" then return T("IGUI_TWID_Bal_paid", who, mission(q)), COL.good, q.p and T("IGUI_TWID_Points", num(q.p)) or WIN.misLevel(q.lv)
    elseif q.e == "buy" then return T("IGUI_TWID_Bal_buy", who, num(q.n) .. " x " .. WIN.itemName(q.x)), COL.gold, T("IGUI_TWID_Points", num(q.p)) end
    return T("IGUI_TWID_Bal_admin", who, T("IGUI_TWID_Bal_op_" .. tostring(q.op))) .. (q.x and q.x ~= "" and ": " .. q.x or ""), COL.dim
end
function WIN.misLevel(lv) return num(lv or 1) .. " / 5" end

-- ------------------------------------------------------------------ a table: heads = { text ... }, first column wide
function W:balTable(id, x, y, w, h, heads, rows)
    local n = #heads - 1
    local first = math.floor(w * (n > 5 and 0.30 or 0.40))
    local cw = (w - first - 24) / n
    for i = 1, n do self:txtR(fit(heads[i + 1], cw - 6), x + first + cw * i, y, COL.dim) end
    self:txt(fit(heads[1], first - 10), x + 10, y, COL.dim)
    y = y + fh(S) + 6
    if #rows == 0 then self:txt(T("IGUI_TWID_Bal_none"), x + 10, y + 4, COL.dim); return end
    self:scrolled(id, x, y, w, h - fh(S) - 6, function(ly)
        for _, r in ipairs(rows) do
            local rh = fh(S) + 10
            self:rect(x, ly, w - 10, rh, 1, COL.gap)
            self:txt(fit(r[1], first - 14), x + 10, ly + 5, COL.text)
            self:hit(x, ly, first, rh, nil, r.tip or r[1], false)
            for i = 1, n do self:txtR(fit(r[i + 1], cw - 4), x + first + cw * i, ly + 5, r.c and r.c[i] or COL.gold) end
            ly = ly + rh + 3
        end
        return ly
    end)
end
local function survival(home, trips)
    if trips == 0 then return COL.dim end
    local v = home / trips
    return v >= 0.75 and COL.good or v >= 0.45 and COL.gold or COL.bad
end
function P.rows(d)
    local rows = {}
    if P.tab == "zone" then
        for _, z in ipairs({ "normal", "contaminated", "danger", "bunker" }) do
            local s = d.zone[z]
            if s then rows[#rows + 1] = { P.zone(z), num(s.trips), share(s.home, s.trips), share(s.dead, s.trips), K.clock(mean(s.ms, s.trips)), one(mean(s.kills, s.trips)), one(mean(s.rad, s.trips)), one(mean(s.kg, s.home)), c = { COL.text, survival(s.home, s.trips) } } end
        end
        return { T("IGUI_TWID_Bal_h_zone"), T("IGUI_TWID_Bal_h_trips"), T("IGUI_TWID_Bal_h_home"), T("IGUI_TWID_Bal_h_dead"), T("IGUI_TWID_Bal_h_time"), T("IGUI_TWID_Bal_h_kills"), T("IGUI_TWID_Bal_h_rad"), T("IGUI_TWID_Bal_h_kg") }, rows
    elseif P.tab == "mis" then
        for _, q in ipairs(d.mis) do
            local s = q[2]
            local name = mission(s)
            rows[#rows + 1] = { name, WIN.misLevel(s.lv), num(s.t), num(s.o), num(s.d), num(s.p) }
        end
        return { T("IGUI_TWID_Bal_h_mis"), T("IGUI_TWID_Make_level"), T("IGUI_TWID_Bal_h_taken"), T("IGUI_TWID_Bal_h_done"), T("IGUI_TWID_Bal_h_drop"), T("IGUI_TWID_Bal_h_paid") }, rows
    elseif P.tab == "people" then
        for _, q in ipairs(d.people) do
            local s = q[2]
            rows[#rows + 1] = { q[1], num(s.trips), share(s.home, s.trips), num(s.dead), K.clock(s.ms), num(s.kills), c = { COL.text, survival(s.home, s.trips) } }
        end
        return { T("IGUI_TWID_Bal_h_who"), T("IGUI_TWID_Bal_h_trips"), T("IGUI_TWID_Bal_h_home"), T("IGUI_TWID_Bal_h_deaths"), T("IGUI_TWID_Bal_h_alltime"), T("IGUI_TWID_Bal_h_allkills") }, rows
    end
    for _, q in ipairs(d.given) do rows[#rows + 1] = { WIN.itemName(q[1]), num(q[2]), tip = WIN.itemName(q[1]) .. "|" .. q[1] } end
    return { T("IGUI_TWID_Bal_h_item"), T("IGUI_TWID_Bal_h_count") }, rows
end

function W:balLeft(x, y, w, h)
    local d = P.data
    local s = d.sum
    -- the sums
    local list = { { "trips", num(s.trips) }, { "home", share(s.home, s.trips), survival(s.home, s.trips) }, { "dead", share(s.dead, s.trips) }, { "time", K.clock(mean(s.ms, s.trips)) },
        { "kills", one(mean(s.kills, s.trips)) }, { "rad", one(mean(s.rad, s.trips)) }, { "kg", one(mean(s.kg, s.home)) }, { "filters", num(s.filters) }, { "burns", num(s.burns) }, { "pts", num(s.pts) } }
    local top = fh(M) * 2 + fh(S) * 3 + 84
    local yy = self:zone(x, y, w, top, T("IGUI_TWID_Bal_sums"), "tab_balance")
    self:txtR(T("IGUI_TWID_Bal_since", P.ago(s.since)), x + w - 14, y + 10, COL.dim)
    local cols = 5
    local bw = (w - 20) / cols
    for i, e in ipairs(list) do
        local c = (i - 1) - math.floor((i - 1) / cols) * cols
        local cx, cy = x + 10 + bw * (c + 0.5), yy + math.floor((i - 1) / cols) * (fh(M) + fh(S) + 14)
        self:txtC(e[2], cx, cy, e[3] or COL.gold, M)
        self:txtC(fit(T("IGUI_TWID_Bal_s_" .. e[1]), bw - 6), cx, cy + fh(M) + 1, COL.dim)
    end
    -- the tables
    local ty = y + top + 12
    local th = h - top - 12
    self:card(x, ty, w, th)
    local chips = {}
    for _, id in ipairs(P.TABS) do chips[#chips + 1] = { id, T("IGUI_TWID_Bal_t_" .. id) } end
    yy = self:chips(x + 10, ty + 10, w - 20, chips, P.tab, function(id) P.tab = id end)
    local heads, rows = P.rows(d)
    self:balTable("bal_" .. P.tab, x + 10, yy, w - 20, ty + th - yy - 10, heads, rows)
end
function W:balRight(x, y, w, h)
    local d = P.data
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_Bal_log", num(d.all)), "tab_log")
    local chips = {}
    for _, id in ipairs(K.Balance.VIEWS) do chips[#chips + 1] = { id, T("IGUI_TWID_Bal_v_" .. id) } end
    yy = self:chips(x + 10, yy, w - 20, chips, P.view, function(id) P.view, P.page = id, 0; self.scroll.bal_log = 0; P.ask(true) end)
    local foot = fh(S) + 24
    if #d.log == 0 then self:txt(T("IGUI_TWID_Bal_none"), x + 14, yy, COL.dim)
    else
        self:scrolled("bal_log", x + 6, yy, w - 12, h - (yy - y) - foot, function(ly)
            for _, q in ipairs(d.log) do
                local s, c, more = P.text(q)
                local rh = fh(S) * (more and 2 or 1) + (more and 16 or 12)
                local ago = P.ago(q.at)
                self:rect(x + 10, ly, w - 28, rh, 1, COL.gap)
                self:rect(x + 10, ly, 4, rh, 1, c)
                self:txt(fit(s, w - 60 - tw(ago)), x + 22, ly + 6, c)
                self:hit(x + 10, ly, w - 28, rh, nil, s .. (more and "|" .. more or ""), false)
                self:txtR(ago, x + w - 26, ly + 6, COL.dim)
                if more then self:txt(fit(more, w - 60), x + 22, ly + 8 + fh(S), COL.dim) end
                ly = ly + rh + 4
            end
            return ly
        end)
    end
    -- the pages; empty everything
    local by = y + h - foot + 6
    local pages = math.max(1, math.ceil(d.all / K.Balance.PAGE))
    local function go(n) P.page = n; self.scroll.bal_log = 0; P.ask(true) end
    self:button(x + 12, by, "<", P.page > 0 and function() go(P.page - 1) end or nil, { w = 36, off = P.page <= 0 })
    self:txtC(num(P.page + 1) .. " / " .. num(pages), x + 86, by + 5, COL.dim)
    self:button(x + 124, by, ">", P.page + 1 < pages and function() go(P.page + 1) end or nil, { w = 36, off = P.page + 1 >= pages })
    local sure = P.sureAt and K.nowMs() - P.sureAt < 3000
    self:button(x + w - 172, by, T(sure and "IGUI_TWID_Mis_dropSure" or "IGUI_TWID_Bal_reset"), function()
        if sure then P.sureAt, P.page = nil, 0; C.send("admin", { op = "balReset" }); P.ask(true) else P.sureAt = K.nowMs() end
    end, { w = 160, bad = sure, tip = T("IGUI_TWID_Bal_resetTip") })
end
function W:page_balance(x, y, w, h)
    P.ask()
    if not P.data then return self:txtC(T("IGUI_TWID_Wait"), self.width / 2, self.height / 2, COL.dim, M) end
    local lw = math.floor((w - 14) * 0.52)
    self:part("balLeft", self.balLeft, x, y, lw, h)
    self:part("balRight", self.balRight, x + lw + 14, y, w - lw - 14, h)
end

return P
