--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.0: the book of missions (shared)
--
-- Ready made missions, each once: what to do, under which conditions, for
-- what. Names and stories are texts "IGUI_TWID_Book_<id>" and "..._t"
-- (tools/texts_twid.py). Admins switch single ones off, copy them and make
-- their own (TWID_MissionPage); M.clean makes every mission safe, whoever
-- sent it.
--
-- The level (skulls, 1 to 5) is never set by hand: M.parts gives every part of
-- a mission 1 (harmless) to 5 (deadly), the level is the mean. A condition that is
-- milder than the rest is not counted: more conditions never make it easier. The
-- level says nothing about the reward.
--
-- A mission: { kind, n, lv, zone, place = "bunker", night, team, limit, melee, bare, max, item,
--   pts = points it pays, tpl = id of the book | title, story }
--   zone   only in that kind of area      night  only 21:00 - 5:00
--   team   at most so many of your party there, you too (1 = alone)
--   limit  only in the first minutes after arriving
--   melee  kills with a gun do not count  bare   without a working mask
--   max    (clean) radiation at the end
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
K.Missions = K.Missions or {}
local M = K.Missions

M.KINDS = { "hunt", "spree", "scout", "time", "quiet", "clean", "trips", "core", "deep", "bring" }
-- n = from, to, one press, at first; the conditions that make sense
M.FORM = {
    hunt = { 1, 500, 5, 20, zone = true, place = true, night = true, team = true, limit = true, melee = true, bare = true },
    spree = { 1, 300, 5, 15, zone = true, place = true, night = true, team = true, limit = true, melee = true, bare = true },
    scout = { 1, 12, 1, 3, zone = true, night = true, team = true, limit = true, bare = true },
    time = { 1, 180, 5, 20, zone = true, place = true, night = true, team = true, bare = true },
    quiet = { 1, 120, 1, 10, zone = true, place = true, night = true, team = true, bare = true },
    clean = { 1, 120, 5, 15, zone = true, place = true, night = true, team = true, max = true, bare = true },
    trips = { 1, 10, 1, 3, zone = true, place = true, night = true, team = true, limit = true, bare = true },
    core = { 1, 5, 1, 1, zone = true, team = true, limit = true },
    deep = { 1, 5, 1, 2, zone = true, team = true, limit = true },
    bring = { 1, 50, 1, 2, item = true },
}
M.ZONES = { "any", "normal", "contaminated", "danger" }
M.MAX_OWN, M.MAX_PTS, M.MAX_TEAM, M.MAX_LIMIT = 100, 5000, 4, 60

-- "Base.TinnedBeans 2/Base.GasmaskFilter 1" -> { { type, count } }
function M.parse(s)
    local out = {}
    for part in tostring(s or ""):gmatch("[^/;,]+") do
        local ft, n = part:match("([%w_]+%.[%w_]+)%s*(%d*)")
        if ft then out[#out + 1] = { ft, K.clamp(tonumber(n) or 1, 1, 100) } end
    end
    return out
end
-- does the game know this thing? (yes when it cannot be asked)
function M.known(ft)
    local sm = getScriptManager and getScriptManager()
    if not sm then return true end
    return K.call(sm, "FindItem", ft) ~= nil
end
local function oneOf(v, list) for _, o in ipairs(list) do if o == v then return v end end return nil end
-- -> a mission that can be played, or nil and the reason
function M.clean(q)
    if type(q) ~= "table" then return nil, "IGUI_TWID_Why_unknown" end
    local kind = oneOf(q.kind, M.KINDS)
    if not kind then return nil, "IGUI_TWID_Why_unknown" end
    local f = M.FORM[kind]
    local n = tonumber(q.n)
    if not n or n ~= n then n = f[4] end
    local o = { kind = kind, n = K.clamp(math.floor(n), f[1], f[2]) }
    if f.zone and q.zone ~= "any" then o.zone = oneOf(q.zone, M.ZONES) end
    if f.place and q.place == "bunker" then o.place = "bunker" end
    if f.night and q.night == true then o.night = true end
    local function whole(v, a, b)
        v = tonumber(v)
        return v and v >= a and v <= b and math.floor(v) or nil
    end
    -- solo: how "alone" was written before
    if f.team then o.team = q.solo == true and 1 or whole(q.team, 1, M.MAX_TEAM) end
    if f.limit then o.limit = whole(q.limit, 1, M.MAX_LIMIT) end
    if f.melee and q.melee == true then o.melee = true end
    if f.bare and q.bare == true then o.bare = true end
    if f.max then
        local v = tonumber(q.max)
        if not v or v ~= v then v = 30 end
        o.max = K.clamp(math.floor(v), 0, 100)
    end
    if f.item then
        o.item = tostring(q.item or ""):match("^[%w_]+%.[%w_]+$")
        if not o.item or not M.known(o.item) then return nil, "IGUI_TWID_Why_misitem", tostring(q.item or "-") end
    end
    -- none: the usual points of the sandbox
    local pts = tonumber(q.pts)
    if pts and pts == pts then o.pts = K.clamp(math.floor(pts), 0, M.MAX_PTS) end
    if type(q.tpl) == "string" and M.BY[q.tpl] then o.tpl = q.tpl
    else
        o.title, o.story = K.cleanName(q.title), K.cleanDesc(q.story)
        if o.title == "" then return nil, "IGUI_TWID_Why_name" end
    end
    o.lv = M.level(o)
    return o
end
-- only below the ground?
function M.below(m) return m.place == "bunker" or m.kind == "core" or m.kind == "deep" end

-- how dangerous is each part of it: 1 to 5. n: one more for every number it is over
M.DANGER = {
    kind = { bring = 1, trips = 2, scout = 2, time = 2, clean = 3, hunt = 3, quiet = 3, spree = 4, deep = 4, core = 5 },
    n = { hunt = { 10, 20, 35, 60 }, spree = { 10, 18, 30, 50 }, scout = { 2, 3, 5, 8 }, time = { 10, 20, 30, 60 }, quiet = { 5, 10, 15, 30 }, clean = { 5, 10, 20, 40 },
        trips = { 1, 2, 4, 7 }, core = { 0, 1, 2, 3 }, deep = { 1, 2, 3, 4 }, bring = { 2, 4, 8, 20 } },
    zone = { any = 1, normal = 2, contaminated = 4, danger = 5 },
    place = 5, night = 5, melee = 4, bare = 5,
    team = { 5, 4, 3, 2 }, limit = { { 6, 5 }, { 10, 4 }, { 15, 3 }, { 25, 2 }, { 999, 1 } },
}
-- -> { { part, points } }; only parts that this mission has and that count
function M.parts(m)
    local f, g = M.FORM[m.kind], M.DANGER
    local v = 1
    for _, lim in ipairs(g.n[m.kind]) do if m.n > lim then v = v + 1 end end
    local l = { { "kind", g.kind[m.kind] }, { "n", v } }
    if f.zone then l[#l + 1] = { "zone", g.zone[m.zone or "any"] or 1 } end
    if m.kind == "core" or m.kind == "deep" or f.place and m.place == "bunker" then l[#l + 1] = { "place", g.place } end
    local c, sum = {}, 0
    for _, q in ipairs(l) do sum = sum + q[2] end
    if f.night and m.night then c[#c + 1] = { "night", g.night } end
    if f.bare and m.bare then c[#c + 1] = { "bare", g.bare } end
    if f.melee and m.melee then c[#c + 1] = { "melee", g.melee } end
    if f.team and m.team then c[#c + 1] = { "team", g.team[m.team] or 1 } end
    if f.limit and m.limit then
        for _, q in ipairs(g.limit) do if m.limit <= q[1] then c[#c + 1] = { "limit", q[2] } break end end
    end
    -- the hardest first, as long as they are not under the mean
    for want = 5, 1, -1 do
        for _, q in ipairs(c) do if q[2] == want and want >= sum / #l then l[#l + 1] = q; sum = sum + want end end
    end
    return l
end
-- -> 1 to 5, and the exact mean
function M.level(m)
    local l, sum = M.parts(m), 0
    for _, q in ipairs(l) do sum = sum + q[2] end
    return math.floor(sum / #l + 0.5), sum / #l
end
-- easy, medium, hard: only for the colours
function M.tier(lv) return lv <= 2 and 1 or lv == 3 and 2 or 3 end

M.BOOK = {
    { id = "h1", kind = "hunt", n = 12, pts = 20 },
    { id = "h2", kind = "hunt", n = 20, zone = "normal", pts = 30 },
    { id = "h3", kind = "hunt", n = 35, zone = "contaminated", pts = 60 },
    { id = "h4", kind = "hunt", n = 50, zone = "danger", pts = 145 },
    { id = "h5", kind = "hunt", n = 25, place = "bunker", pts = 50 },
    { id = "h6", kind = "hunt", n = 20, night = true, pts = 45 },
    { id = "h7", kind = "hunt", n = 25, team = 1, pts = 35 },
    { id = "m1", kind = "spree", n = 15, pts = 15 },
    { id = "m2", kind = "spree", n = 40, zone = "danger", pts = 115 },
    { id = "m3", kind = "spree", n = 20, night = true, pts = 55 },
    { id = "m4", kind = "spree", n = 30, team = 1, pts = 120 },
    { id = "m5", kind = "spree", n = 30, place = "bunker", pts = 210 },
    { id = "s1", kind = "scout", n = 3, pts = 20 },
    { id = "s2", kind = "scout", n = 5, zone = "contaminated", pts = 50 },
    { id = "s3", kind = "scout", n = 6, zone = "danger", pts = 110 },
    { id = "s4", kind = "scout", n = 4, night = true, pts = 30 },
    { id = "s5", kind = "scout", n = 6, team = 1, pts = 60 },
    { id = "t1", kind = "time", n = 15, pts = 20 },
    { id = "t2", kind = "time", n = 25, zone = "contaminated", pts = 50 },
    { id = "t3", kind = "time", n = 20, zone = "danger", pts = 100 },
    { id = "t4", kind = "time", n = 10, night = true, pts = 30 },
    { id = "t5", kind = "time", n = 20, place = "bunker", pts = 50 },
    { id = "t6", kind = "time", n = 30, team = 1, pts = 60 },
    { id = "q1", kind = "quiet", n = 8, pts = 15 },
    { id = "q2", kind = "quiet", n = 15, zone = "contaminated", pts = 50 },
    { id = "q3", kind = "quiet", n = 12, zone = "danger", pts = 120 },
    { id = "q4", kind = "quiet", n = 10, night = true, pts = 35 },
    { id = "q5", kind = "quiet", n = 12, place = "bunker", pts = 115 },
    { id = "r1", kind = "trips", n = 3, pts = 55 },
    { id = "r2", kind = "trips", n = 3, zone = "contaminated", pts = 70 },
    { id = "r3", kind = "trips", n = 3, zone = "danger", pts = 180 },
    { id = "r4", kind = "trips", n = 2, place = "bunker", pts = 55 },
    { id = "r5", kind = "trips", n = 3, team = 1, pts = 100 },
    { id = "c1", kind = "clean", n = 10, max = 10, pts = 30 },
    { id = "c2", kind = "clean", n = 15, zone = "contaminated", max = 30, pts = 50 },
    { id = "c3", kind = "clean", n = 15, zone = "danger", max = 50, pts = 160 },
    { id = "k1", kind = "core", n = 1, pts = 90 },
    { id = "k2", kind = "core", n = 1, zone = "danger", pts = 270 },
    { id = "k3", kind = "core", n = 1, team = 1, pts = 210 },
    { id = "k4", kind = "core", n = 3, pts = 270 },
    { id = "d1", kind = "deep", n = 2, pts = 25 },
    { id = "d2", kind = "deep", n = 3, pts = 55 },
    { id = "d3", kind = "deep", n = 4, pts = 125 },
    { id = "b1", kind = "bring", n = 4, item = "Base.TinnedSoup", pts = 25 },
    { id = "b2", kind = "bring", n = 2, item = "Base.Soap2", pts = 15 },
    { id = "b3", kind = "bring", n = 4, item = "Base.Battery", pts = 20 },
    { id = "b4", kind = "bring", n = 3, item = "Base.Matches", pts = 15 },
    { id = "b5", kind = "bring", n = 3, item = "Base.Thread", pts = 20 },
    { id = "b6", kind = "bring", n = 2, item = "Base.Notebook", pts = 20 },
    { id = "b7", kind = "bring", n = 3, item = "Base.Rope", pts = 15 },
    { id = "b8", kind = "bring", n = 1, item = "Base.BookFirstAid1", pts = 35 },
    { id = "b9", kind = "bring", n = 3, item = "Base.Disinfectant", pts = 45 },
    { id = "b10", kind = "bring", n = 4, item = "Base.ElectricWire", pts = 35 },
    { id = "b11", kind = "bring", n = 2, item = "Base.DuctTape", pts = 45 },
    { id = "b12", kind = "bring", n = 1, item = "Base.NailsBox", pts = 25 },
    { id = "b13", kind = "bring", n = 8, item = "Base.ScrapMetal", pts = 50 },
    { id = "b14", kind = "bring", n = 1, item = "Base.WaterPurificationTablets", pts = 40 },
    { id = "b15", kind = "bring", n = 3, item = "Base.SutureNeedle", pts = 90 },
    { id = "b16", kind = "bring", n = 2, item = "Base.Splint", pts = 50 },
    { id = "b17", kind = "bring", n = 6, item = "Base.ElectronicsScrap", pts = 35 },
    { id = "b18", kind = "bring", n = 1, item = "Base.WalkieTalkie4", pts = 55 },
    { id = "b19", kind = "bring", n = 3, item = "Base.Antibiotics", pts = 180 },
    { id = "b20", kind = "bring", n = 1, item = "Base.CarBattery1", pts = 150 },
    { id = "b21", kind = "bring", n = 1, item = "Base.PropaneTank", pts = 115 },
    { id = "b22", kind = "bring", n = 2, item = "Base.BlowTorch", pts = 120 },
    { id = "b23", kind = "bring", n = 3, item = "Base.GasmaskFilter", pts = 135 },
    { id = "b24", kind = "bring", n = 1, item = "Base.FirstAidKit", pts = 140 },
    { id = "h8", kind = "hunt", n = 60, zone = "danger", night = true, pts = 240 },
    { id = "h9", kind = "hunt", n = 80, zone = "contaminated", night = true, team = 1, pts = 270 },
    { id = "m6", kind = "spree", n = 55, zone = "danger", team = 1, pts = 330 },
    { id = "m7", kind = "spree", n = 60, zone = "danger", place = "bunker", night = true, pts = 320 },
    { id = "s6", kind = "scout", n = 6, zone = "danger", night = true, pts = 145 },
    { id = "t7", kind = "time", n = 40, zone = "danger", team = 1, pts = 170 },
    { id = "q6", kind = "quiet", n = 20, zone = "danger", night = true, pts = 180 },
    { id = "r6", kind = "trips", n = 5, zone = "danger", team = 1, pts = 285 },
    { id = "c4", kind = "clean", n = 25, zone = "danger", night = true, max = 60, pts = 190 },
    { id = "k5", kind = "core", n = 2, zone = "danger", team = 1, pts = 360 },
    -- enough of the harmless and of the deadly ones that need no bunker
    { id = "t8", kind = "time", n = 5, pts = 10 },
    { id = "t9", kind = "time", n = 10, pts = 15 },
    { id = "s7", kind = "scout", n = 1, pts = 10 },
    { id = "s8", kind = "scout", n = 2, pts = 15 },
    { id = "r7", kind = "trips", n = 1, pts = 20 },
    { id = "h10", kind = "hunt", n = 70, zone = "danger", night = true, pts = 340 },
    { id = "h11", kind = "hunt", n = 65, zone = "danger", night = true, team = 1, pts = 420 },
    { id = "m8", kind = "spree", n = 55, zone = "danger", night = true, pts = 380 },
    { id = "m9", kind = "spree", n = 35, zone = "danger", night = true, team = 1, pts = 400 },
    { id = "q7", kind = "quiet", n = 32, zone = "danger", night = true, team = 1, pts = 390 },
    { id = "c5", kind = "clean", n = 42, zone = "danger", night = true, team = 1, max = 80, pts = 400 },
    -- every kind of work at every level it can have
    { id = "h12", kind = "hunt", n = 8, melee = true, pts = 15 },
    { id = "h13", kind = "hunt", n = 20, zone = "normal", melee = true, pts = 60 },
    { id = "h14", kind = "hunt", n = 30, zone = "contaminated", melee = true, team = 2, pts = 190 },
    { id = "m10", kind = "spree", n = 10, limit = 20, pts = 25 },
    { id = "m11", kind = "spree", n = 15, limit = 10, pts = 65 },
    { id = "m12", kind = "spree", n = 25, zone = "contaminated", melee = true, limit = 10, pts = 220 },
    { id = "s9", kind = "scout", n = 2, limit = 30, pts = 15 },
    { id = "s10", kind = "scout", n = 3, limit = 15, pts = 30 },
    { id = "s11", kind = "scout", n = 3, zone = "contaminated", limit = 10, pts = 75 },
    { id = "s12", kind = "scout", n = 6, zone = "danger", team = 2, limit = 10, pts = 210 },
    { id = "s13", kind = "scout", n = 9, zone = "danger", night = true, team = 1, limit = 6, pts = 430 },
    { id = "t10", kind = "time", n = 15, team = 2, pts = 30 },
    { id = "t11", kind = "time", n = 10, zone = "normal", bare = true, pts = 70 },
    { id = "t12", kind = "time", n = 65, zone = "danger", place = "bunker", night = true, team = 1, pts = 450 },
    { id = "t13", kind = "time", n = 12, zone = "contaminated", bare = true, night = true, pts = 200 },
    { id = "q8", kind = "quiet", n = 5, pts = 15 },
    { id = "q9", kind = "quiet", n = 10, team = 3, pts = 30 },
    { id = "q10", kind = "quiet", n = 12, zone = "contaminated", team = 2, pts = 180 },
    { id = "r8", kind = "trips", n = 1, limit = 30, pts = 20 },
    { id = "r9", kind = "trips", n = 2, limit = 15, pts = 35 },
    { id = "r10", kind = "trips", n = 3, zone = "contaminated", limit = 10, pts = 90 },
    { id = "r11", kind = "trips", n = 3, zone = "danger", team = 2, limit = 10, pts = 230 },
    { id = "r12", kind = "trips", n = 8, zone = "danger", night = true, team = 1, limit = 6, pts = 450 },
    { id = "c6", kind = "clean", n = 5, max = 20, pts = 20 },
    { id = "c7", kind = "clean", n = 8, zone = "normal", max = 40, bare = true, pts = 75 },
    { id = "k6", kind = "core", n = 1, team = 2, pts = 140 },
    { id = "k7", kind = "core", n = 1, zone = "danger", limit = 15, pts = 300 },
    { id = "k8", kind = "core", n = 3, zone = "danger", team = 1, limit = 15, pts = 500 },
    { id = "d4", kind = "deep", n = 1, pts = 20 },
    { id = "d5", kind = "deep", n = 3, zone = "contaminated", limit = 15, pts = 200 },
    { id = "d6", kind = "deep", n = 5, zone = "danger", team = 1, pts = 480 },
    { id = "b25", kind = "bring", n = 10, item = "Base.TinnedBeans", pts = 60 },
    { id = "b26", kind = "bring", n = 25, item = "Base.Nails", pts = 60 },
    { id = "b27", kind = "bring", n = 12, item = "Base.RippedSheets", pts = 60 },
}
M.BY = {}
for _, q in ipairs(M.BOOK) do q.lv = M.level(q); M.BY[q.id] = q end

return M
