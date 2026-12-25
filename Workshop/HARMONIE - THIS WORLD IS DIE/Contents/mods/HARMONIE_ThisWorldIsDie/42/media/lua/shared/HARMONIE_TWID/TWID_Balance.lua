--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: what is used, and how it ends (shared;
-- it writes only where the world lives)
--
-- For the Balance page of admins: the last MAX things that happened, and
-- sums since the last reset. Nothing here changes the game.
--
-- Store: d.log = { { at, e, w, x, ... } }, oldest first
--     e: trip | open | close | take | drop | done | paid | core | admin
--     w = who, x = area or mission; trip: why, ms, k kills, r radiation,
--     m missions, kg brought home, z kind of area
--   d.bal = { since, trips, home, dead, ms, kills, rad, kg, filters, burns,
--     zone = { [kind] = the same sums }, mis = { [source] = { t, d, o, p } }
--     (taken, dropped, done, paid), given = { [type] = n } }
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Balance = K.Balance or {}
local B = K.Balance
B.MAX, B.PAGE = 500, 60
B.VIEWS = { "all", "trips", "areas", "missions", "admin" }
B.VIEW_OF = { trip = "trips", open = "areas", close = "areas", core = "areas", take = "missions", drop = "missions", done = "missions", paid = "missions", buy = "missions", admin = "admin" }

local function sums() return { trips = 0, home = 0, dead = 0, ms = 0, kills = 0, rad = 0, kg = 0 } end
function B.reset(d)
    d.bal = sums()
    d.bal.since, d.bal.filters, d.bal.burns, d.bal.pts = K.nowMs(), 0, 0, 0
    d.bal.zone, d.bal.mis, d.bal.given = {}, {}, {}
    d.log = {}
end
function B.of(d)
    if type(d.bal) ~= "table" or not d.bal.zone then local l = d.log; B.reset(d); d.log = l or {} end
    return d.bal
end
function B.add(e, who, q)
    local l = K.Server.store().log
    q = q or {}
    q.at, q.e, q.w = K.nowMs(), e, who and tostring(who) or nil
    l[#l + 1] = q
    while #l > B.MAX do table.remove(l, 1) end
end
function B.count(key, n)
    local b = B.of(K.Server.store())
    b[key] = (b[key] or 0) + n
end

-- ------------------------------------------------------------------ trips
local function weight(p) return tonumber(call(p, "getInventoryWeight")) or tonumber(call(call(p, "getInventory"), "getCapacityWeight")) or 0 end
function B.entered(d, name, t, p)
    local a = d.areas[t.area]
    t.kg = weight(p)
    if not a then return end
    a.nt = (a.nt or 0) + 1
    t.zone = a.bk and "bunker" or a.cfg.kind
end
-- the trip is over; only those that got inside count
function B.trip(d, name, t, why)
    if not t.inAt then return end
    local p = K.Server.online()[name]
    local rad = d.rad[name] and math.floor(d.rad[name].v) or 0
    local kg = why == "home" and p and math.max(0, weight(p) - (t.kg or 0)) or 0
    kg = math.floor(kg * 10 + 0.5) / 10
    local ms, k, zone = K.nowMs() - t.inAt, t.kills or 0, t.zone or "normal"
    local b = B.of(d)
    b.zone[zone] = b.zone[zone] or sums()
    for _, s in ipairs({ b, b.zone[zone] }) do
        s.trips, s.ms, s.kills, s.rad, s.kg = s.trips + 1, s.ms + ms, s.kills + k, s.rad + rad, s.kg + kg
        if why == "home" then s.home = s.home + 1 elseif why == "dead" then s.dead = s.dead + 1 end
    end
    local a = d.areas[t.area]
    if a then
        a.nk = (a.nk or 0) + k
        if why == "dead" then a.nd = (a.nd or 0) + 1 end
    end
    B.add("trip", name, { x = t.areaName, why = why, ms = ms, k = k, r = rad, m = t.mis or 0, kg = kg, z = zone })
end

-- ------------------------------------------------------------------ missions: what = take | drop | done | paid
B.MIS = { take = "t", drop = "d", done = "o", paid = "p" }
function B.mission(what, name, m, pts)
    local b = B.of(K.Server.store())
    local id = m.src or m.tpl or m.kind
    local s = b.mis[id] or { t = 0, d = 0, o = 0, p = 0 }
    b.mis[id] = s
    s.kind, s.lv, s.tpl, s.title = m.kind, m.lv, m.tpl, m.title
    s[B.MIS[what]] = s[B.MIS[what]] + 1
    B.add(what, name, { x = m.title, tpl = m.tpl, kind = m.kind, lv = m.lv, p = pts })
end
function B.given(ft, n)
    local g = B.of(K.Server.store()).given
    g[ft] = (g[ft] or 0) + n
end

-- ------------------------------------------------------------------ to one admin: sums, and one page of the log (newest first)
local function top(t, by, n)
    local l = {}
    for k, v in pairs(t) do l[#l + 1] = { k, v } end
    table.sort(l, function(a, b)
        local x, y = by(a[2]), by(b[2])
        if x ~= y then return x > y end
        return a[1] < b[1]
    end)
    while #l > n do table.remove(l) end
    return l
end
function B.send(d, p, args)
    local b = B.of(d)
    local view = B.VIEWS[1]
    for _, v in ipairs(B.VIEWS) do if v == args.view then view = v end end
    local page = math.max(0, math.floor(tonumber(args.page) or 0))
    if page ~= page then page = 0 end
    local l, n = {}, 0
    for i = #d.log, 1, -1 do
        local q = d.log[i]
        if view == "all" or B.VIEW_OF[q.e] == view then
            n = n + 1
            if n > page * B.PAGE and #l < B.PAGE then l[#l + 1] = q end
        end
    end
    local sum = {}
    for k, v in pairs(b) do if type(v) == "number" then sum[k] = v end end
    K.toClient(p, "balance", {
        sum = sum, zone = b.zone, view = view, page = page, all = n, log = l, now = K.nowMs(),
        mis = top(b.mis, function(s) return s.t end, 80),
        given = top(b.given, function(v) return v end, 40),
        people = top(d.stat, function(s) return s.trips end, 60),
    })
end

return B
