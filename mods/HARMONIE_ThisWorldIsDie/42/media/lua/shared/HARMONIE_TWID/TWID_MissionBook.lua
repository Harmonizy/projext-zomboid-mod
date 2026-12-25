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
-- a mission 1 (harmless) to 5 (deadly), the level is the mean. It says nothing
-- about the reward.
--
-- A mission: { kind, n, lv, zone, place = "bunker", night, solo, max, item,
--   pts = points it pays, tpl = id of the book | title, story }
--   zone   only in that kind of area      night  only 21:00 - 5:00
--   solo   nobody of the party with you   max    (clean) radiation at the end
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
K.Missions = K.Missions or {}
local M = K.Missions

M.KINDS = { "hunt", "spree", "scout", "time", "quiet", "clean", "trips", "core", "deep", "bring" }
-- n = from, to, one press, at first; the conditions that make sense
M.FORM = {
    hunt = { 1, 500, 5, 20, zone = true, place = true, night = true, solo = true },
    spree = { 1, 300, 5, 15, zone = true, place = true, night = true, solo = true },
    scout = { 1, 12, 1, 3, zone = true, night = true, solo = true },
    time = { 1, 180, 5, 20, zone = true, place = true, night = true, solo = true },
    quiet = { 1, 120, 1, 10, zone = true, place = true, night = true, solo = true },
    clean = { 1, 120, 5, 15, zone = true, place = true, night = true, solo = true, max = true },
    trips = { 1, 10, 1, 3, zone = true, place = true, night = true, solo = true },
    core = { 1, 5, 1, 1, zone = true, solo = true },
    deep = { 1, 5, 1, 2, zone = true, solo = true },
    bring = { 1, 50, 1, 2, item = true },
}
M.ZONES = { "any", "normal", "contaminated", "danger" }
M.MAX_OWN, M.MAX_PTS = 100, 5000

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
    if f.solo and q.solo == true then o.solo = true end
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
    place = 5, night = 4, solo = 4,
}
-- -> { { part, points } }; only parts that this mission has
function M.parts(m)
    local f, g = M.FORM[m.kind], M.DANGER
    local v = 1
    for _, lim in ipairs(g.n[m.kind]) do if m.n > lim then v = v + 1 end end
    local l = { { "kind", g.kind[m.kind] }, { "n", v } }
    if f.zone then l[#l + 1] = { "zone", g.zone[m.zone or "any"] or 1 } end
    if m.kind == "core" or m.kind == "deep" or f.place and m.place == "bunker" then l[#l + 1] = { "place", g.place } end
    if f.night and m.night then l[#l + 1] = { "night", g.night } end
    if f.solo and m.solo then l[#l + 1] = { "solo", g.solo } end
    return l
end
-- -> 1 to 5, and the exact mean
function M.level(m)
    local l, sum = M.parts(m), 0
    for _, q in ipairs(l) do sum = sum + q[2] end
    return math.floor(sum / #l + 0.5), sum / #l
end
-- easy, medium, hard
function M.tier(lv) return lv <= 2 and 1 or lv == 3 and 2 or 3 end

M.BOOK = {
    { id = "h1", kind = "hunt", n = 12, pts = 20 },
    { id = "h2", kind = "hunt", n = 20, zone = "normal", pts = 30 },
    { id = "h3", kind = "hunt", n = 35, zone = "contaminated", pts = 60 },
    { id = "h4", kind = "hunt", n = 50, zone = "danger", pts = 145 },
    { id = "h5", kind = "hunt", n = 25, place = "bunker", pts = 50 },
    { id = "h6", kind = "hunt", n = 20, night = true, pts = 45 },
    { id = "h7", kind = "hunt", n = 25, solo = true, pts = 35 },
    { id = "m1", kind = "spree", n = 15, pts = 15 },
    { id = "m2", kind = "spree", n = 40, zone = "danger", pts = 115 },
    { id = "m3", kind = "spree", n = 20, night = true, pts = 55 },
    { id = "m4", kind = "spree", n = 30, solo = true, pts = 120 },
    { id = "m5", kind = "spree", n = 30, place = "bunker", pts = 210 },
    { id = "s1", kind = "scout", n = 3, pts = 20 },
    { id = "s2", kind = "scout", n = 5, zone = "contaminated", pts = 50 },
    { id = "s3", kind = "scout", n = 6, zone = "danger", pts = 110 },
    { id = "s4", kind = "scout", n = 4, night = true, pts = 30 },
    { id = "s5", kind = "scout", n = 6, solo = true, pts = 60 },
    { id = "t1", kind = "time", n = 15, pts = 20 },
    { id = "t2", kind = "time", n = 25, zone = "contaminated", pts = 50 },
    { id = "t3", kind = "time", n = 20, zone = "danger", pts = 100 },
    { id = "t4", kind = "time", n = 10, night = true, pts = 30 },
    { id = "t5", kind = "time", n = 20, place = "bunker", pts = 50 },
    { id = "t6", kind = "time", n = 30, solo = true, pts = 60 },
    { id = "q1", kind = "quiet", n = 8, pts = 15 },
    { id = "q2", kind = "quiet", n = 15, zone = "contaminated", pts = 50 },
    { id = "q3", kind = "quiet", n = 12, zone = "danger", pts = 120 },
    { id = "q4", kind = "quiet", n = 10, night = true, pts = 35 },
    { id = "q5", kind = "quiet", n = 12, place = "bunker", pts = 115 },
    { id = "r1", kind = "trips", n = 3, pts = 55 },
    { id = "r2", kind = "trips", n = 3, zone = "contaminated", pts = 70 },
    { id = "r3", kind = "trips", n = 3, zone = "danger", pts = 180 },
    { id = "r4", kind = "trips", n = 2, place = "bunker", pts = 55 },
    { id = "r5", kind = "trips", n = 3, solo = true, pts = 100 },
    { id = "c1", kind = "clean", n = 10, max = 10, pts = 30 },
    { id = "c2", kind = "clean", n = 15, zone = "contaminated", max = 30, pts = 50 },
    { id = "c3", kind = "clean", n = 15, zone = "danger", max = 50, pts = 160 },
    { id = "k1", kind = "core", n = 1, pts = 90 },
    { id = "k2", kind = "core", n = 1, zone = "danger", pts = 270 },
    { id = "k3", kind = "core", n = 1, solo = true, pts = 210 },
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
    { id = "h9", kind = "hunt", n = 80, zone = "contaminated", night = true, solo = true, pts = 270 },
    { id = "m6", kind = "spree", n = 55, zone = "danger", solo = true, pts = 330 },
    { id = "m7", kind = "spree", n = 60, zone = "danger", place = "bunker", night = true, pts = 320 },
    { id = "s6", kind = "scout", n = 6, zone = "danger", night = true, pts = 145 },
    { id = "t7", kind = "time", n = 40, zone = "danger", solo = true, pts = 170 },
    { id = "q6", kind = "quiet", n = 20, zone = "danger", night = true, pts = 180 },
    { id = "r6", kind = "trips", n = 5, zone = "danger", solo = true, pts = 285 },
    { id = "c4", kind = "clean", n = 25, zone = "danger", night = true, max = 60, pts = 190 },
    { id = "k5", kind = "core", n = 2, zone = "danger", solo = true, pts = 360 },
}
M.BY = {}
for _, q in ipairs(M.BOOK) do q.lv = M.level(q); M.BY[q.id] = q end

return M
