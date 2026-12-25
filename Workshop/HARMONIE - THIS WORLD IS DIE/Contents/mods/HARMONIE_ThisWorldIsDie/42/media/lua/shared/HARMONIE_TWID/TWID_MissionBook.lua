--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.6.0: the book of missions (shared)
--
-- Ready made missions, each once: what to do, under which conditions, for
-- what. Names and stories are texts "IGUI_TWID_Book_<id>" and "..._t"
-- (tools/texts_twid.py). Admins switch single ones off, copy them and make
-- their own (TWID_MissionPage); M.clean makes every mission safe, whoever
-- sent it.
--
-- A mission: { kind, n, lv, zone, place = "bunker", night, solo, max, item,
--   reward = "Base.X 2/Base.Y 1", tpl = id of the book | title, story }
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
M.MAX_OWN, M.MAX_REWARD = 100, 8

-- "Base.TinnedBeans 2/Base.GasmaskFilter 1" -> { { type, count } }
function M.parse(s)
    local out = {}
    for part in tostring(s or ""):gmatch("[^/;,]+") do
        local ft, n = part:match("([%w_]+%.[%w_]+)%s*(%d*)")
        if ft then out[#out + 1] = { ft, K.clamp(tonumber(n) or 1, 1, 100) } end
    end
    return out
end
function M.pack(l)
    local o = {}
    for _, q in ipairs(l) do o[#o + 1] = q[1] .. " " .. string.format("%.0f", q[2]) end
    return table.concat(o, "/")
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
    local n, lv = tonumber(q.n), tonumber(q.lv)
    if not n or n ~= n then n = f[4] end
    if not lv or lv ~= lv then lv = 1 end
    local o = { kind = kind, n = K.clamp(math.floor(n), f[1], f[2]), lv = K.clamp(math.floor(lv), 1, 3) }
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
    local l = M.parse(q.reward)
    while #l > M.MAX_REWARD do table.remove(l) end
    for _, r in ipairs(l) do if not M.known(r[1]) then return nil, "IGUI_TWID_Why_misitem", r[1] end end
    o.reward = #l > 0 and M.pack(l) or nil
    if type(q.tpl) == "string" and M.BY[q.tpl] then o.tpl = q.tpl
    else
        o.title, o.story = K.cleanName(q.title), K.cleanDesc(q.story)
        if o.title == "" then return nil, "IGUI_TWID_Why_name" end
    end
    return o
end
-- only below the ground?
function M.below(m) return m.place == "bunker" or m.kind == "core" or m.kind == "deep" end

M.BOOK = {
    { id = "h1", kind = "hunt", n = 12, lv = 1, reward = "Base.TinnedBeans 2/Base.AlcoholBandage 2" },
    { id = "h2", kind = "hunt", n = 20, lv = 1, zone = "normal", reward = "Base.Bullets9mmBox 1/Base.TunaTin 2" },
    { id = "h3", kind = "hunt", n = 35, lv = 2, zone = "contaminated", reward = "Base.GasmaskFilter 1/Base.Bullets9mmBox 2" },
    { id = "h4", kind = "hunt", n = 50, lv = 3, zone = "danger", reward = "Base.ShotgunShellsBox 3/Base.FirstAidKit 1/Base.GasmaskFilter 2" },
    { id = "h5", kind = "hunt", n = 25, lv = 2, place = "bunker", reward = "Base.Bullets45Box 2/Base.CannedChili 2" },
    { id = "h6", kind = "hunt", n = 20, lv = 2, night = true, reward = "Base.HandTorch 1/Base.Battery 4/Base.Bullets9mmBox 1" },
    { id = "h7", kind = "hunt", n = 25, lv = 2, solo = true, reward = "Base.HuntingKnife 1/Base.CannedCornedBeef 2" },
    { id = "m1", kind = "spree", n = 15, lv = 1, reward = "Base.Bandage 4/Base.CannedChili 1" },
    { id = "m2", kind = "spree", n = 40, lv = 3, zone = "danger", reward = "Base.556Box 2/Base.Antibiotics 1/Base.FirstAidKit 1" },
    { id = "m3", kind = "spree", n = 20, lv = 2, night = true, reward = "Base.Bullets45Box 2/Base.Battery 4" },
    { id = "m4", kind = "spree", n = 30, lv = 3, solo = true, reward = "Base.Axe 1/Base.ShotgunShellsBox 2/Base.FirstAidKit 1" },
    { id = "m5", kind = "spree", n = 30, lv = 3, place = "bunker", reward = "Base.AssaultRifle 1/Base.556Box 2" },
    { id = "s1", kind = "scout", n = 3, lv = 1, reward = "Base.WalkieTalkie4 1/Base.Chocolate 2" },
    { id = "s2", kind = "scout", n = 5, lv = 2, zone = "contaminated", reward = "Base.GasmaskFilter 2/Base.WaterRationCan 2" },
    { id = "s3", kind = "scout", n = 6, lv = 3, zone = "danger", reward = "Base.GasmaskFilter 3/Base.Antibiotics 2" },
    { id = "s4", kind = "scout", n = 4, lv = 2, night = true, reward = "Base.FlashLight_AngleHead 1/Base.Battery 4" },
    { id = "s5", kind = "scout", n = 6, lv = 2, solo = true, reward = "Base.Bag_ALICEpack 1/Base.GranolaBar 3" },
    { id = "t1", kind = "time", n = 15, lv = 1, reward = "Base.TinnedBeans 3/Base.WaterBottle 2" },
    { id = "t2", kind = "time", n = 25, lv = 2, zone = "contaminated", reward = "Base.GasmaskFilter 2/Base.CannedChili 2" },
    { id = "t3", kind = "time", n = 20, lv = 3, zone = "danger", reward = "Base.GasmaskFilter 3/Base.FirstAidKit 1/Base.PillsBeta 1" },
    { id = "t4", kind = "time", n = 10, lv = 2, night = true, reward = "Base.HandTorch 1/Base.PillsAntiDep 1/Base.Chocolate 2" },
    { id = "t5", kind = "time", n = 20, lv = 2, place = "bunker", reward = "Base.Oxygen_Tank 1/Base.Battery 4" },
    { id = "t6", kind = "time", n = 30, lv = 2, solo = true, reward = "Base.Bag_ALICEpack 1/Base.CannedCornedBeef 2" },
    { id = "q1", kind = "quiet", n = 8, lv = 1, reward = "Base.Rope 1/Base.TunaTin 2" },
    { id = "q2", kind = "quiet", n = 15, lv = 2, zone = "contaminated", reward = "Base.GasmaskFilter 2/Base.Bandage 4" },
    { id = "q3", kind = "quiet", n = 12, lv = 3, zone = "danger", reward = "Base.Antibiotics 2/Base.GasmaskFilter 2/Base.FirstAidKit 1" },
    { id = "q4", kind = "quiet", n = 10, lv = 2, night = true, reward = "Base.HuntingKnife 1/Base.HandTorch 1" },
    { id = "q5", kind = "quiet", n = 12, lv = 3, place = "bunker", reward = "Base.Vest_BulletArmy 1/Base.Antibiotics 1" },
    { id = "r1", kind = "trips", n = 3, lv = 1, reward = "Base.Bag_ALICEpack 1/Base.CannedChili 1" },
    { id = "r2", kind = "trips", n = 3, lv = 2, zone = "contaminated", reward = "Base.GasmaskFilter 3/Base.CannedCornedBeef 2" },
    { id = "r3", kind = "trips", n = 3, lv = 3, zone = "danger", reward = "Base.Shotgun 1/Base.ShotgunShellsBox 2/Base.GasmaskFilter 2" },
    { id = "r4", kind = "trips", n = 2, lv = 2, place = "bunker", reward = "Base.WalkieTalkie5 1/Base.556Box 1" },
    { id = "r5", kind = "trips", n = 3, lv = 2, solo = true, reward = "Base.Pistol 1/Base.Bullets9mmBox 2" },
    { id = "c1", kind = "clean", n = 10, lv = 1, max = 10, reward = "Base.RespiratorFilters 2/Base.WaterBottle 2" },
    { id = "c2", kind = "clean", n = 15, lv = 2, zone = "contaminated", max = 30, reward = "Base.GasmaskFilter 2/Base.Pills 2" },
    { id = "c3", kind = "clean", n = 15, lv = 3, zone = "danger", max = 50, reward = "Base.HazmatSuit 1/Base.GasmaskFilter 2" },
    { id = "k1", kind = "core", n = 1, lv = 2, reward = "Base.Oxygen_Tank 1/Base.GasmaskFilter 2/Base.CannedChili 2" },
    { id = "k2", kind = "core", n = 1, lv = 3, zone = "danger", reward = "Base.AssaultRifle 1/Base.556Box 3/Base.FirstAidKit 1" },
    { id = "k3", kind = "core", n = 1, lv = 3, solo = true, reward = "Base.HuntingRifle 1/Base.308Box 2/Base.FirstAidKit 1" },
    { id = "k4", kind = "core", n = 3, lv = 3, reward = "Base.Vest_BulletArmy 1/Base.HazmatSuit 1/Base.556Box 2" },
    { id = "d1", kind = "deep", n = 2, lv = 1, reward = "Base.HandTorch 1/Base.Battery 4" },
    { id = "d2", kind = "deep", n = 3, lv = 2, reward = "Base.Rope 2/Base.Bullets45Box 2" },
    { id = "d3", kind = "deep", n = 4, lv = 3, reward = "Base.Oxygen_Tank 1/Base.556Box 2/Base.Antibiotics 1" },
    { id = "b1", kind = "bring", n = 4, lv = 1, item = "Base.TinnedSoup", reward = "Base.AlcoholBandage 3/Base.Battery 2" },
    { id = "b2", kind = "bring", n = 2, lv = 1, item = "Base.Soap2", reward = "Base.TinnedBeans 2/Base.Bandage 3" },
    { id = "b3", kind = "bring", n = 4, lv = 1, item = "Base.Battery", reward = "Base.CannedChili 2/Base.HandTorch 1" },
    { id = "b4", kind = "bring", n = 3, lv = 1, item = "Base.Matches", reward = "Base.TunaTin 2/Base.WaterBottle 2" },
    { id = "b5", kind = "bring", n = 3, lv = 1, item = "Base.Thread", reward = "Base.Bandage 4/Base.Chocolate 2" },
    { id = "b6", kind = "bring", n = 2, lv = 1, item = "Base.Notebook", reward = "Base.GranolaBar 3/Base.AlcoholBandage 2" },
    { id = "b7", kind = "bring", n = 3, lv = 1, item = "Base.Rope", reward = "Base.CannedCornedBeef 2/Base.Bandage 2" },
    { id = "b8", kind = "bring", n = 1, lv = 1, item = "Base.BookFirstAid1", reward = "Base.FirstAidKit 1/Base.TinnedBeans 1" },
    { id = "b9", kind = "bring", n = 3, lv = 2, item = "Base.Disinfectant", reward = "Base.Antibiotics 1/Base.GasmaskFilter 1" },
    { id = "b10", kind = "bring", n = 4, lv = 2, item = "Base.ElectricWire", reward = "Base.WalkieTalkie5 1/Base.CannedChili 2" },
    { id = "b11", kind = "bring", n = 2, lv = 2, item = "Base.DuctTape", reward = "Base.GasmaskFilter 2/Base.CannedCornedBeef 1" },
    { id = "b12", kind = "bring", n = 1, lv = 2, item = "Base.NailsBox", reward = "Base.Hammer 1/Base.CannedChili 2" },
    { id = "b13", kind = "bring", n = 8, lv = 2, item = "Base.ScrapMetal", reward = "Base.Crowbar 1/Base.Bullets9mmBox 1" },
    { id = "b14", kind = "bring", n = 1, lv = 2, item = "Base.WaterPurificationTablets", reward = "Base.WaterRationCan 4/Base.GasmaskFilter 1" },
    { id = "b15", kind = "bring", n = 3, lv = 2, item = "Base.SutureNeedle", reward = "Base.FirstAidKit 1/Base.Pistol 1" },
    { id = "b16", kind = "bring", n = 2, lv = 2, item = "Base.Splint", reward = "Base.Axe 1/Base.Bandage 4" },
    { id = "b17", kind = "bring", n = 6, lv = 2, item = "Base.ElectronicsScrap", reward = "Base.WalkieTalkie5 1/Base.HandTorch 1" },
    { id = "b18", kind = "bring", n = 1, lv = 2, item = "Base.WalkieTalkie4", reward = "Base.Bullets45Box 2/Base.TunaTin 3" },
    { id = "b19", kind = "bring", n = 3, lv = 3, item = "Base.Antibiotics", reward = "Base.HazmatSuit 1/Base.GasmaskFilter 3" },
    { id = "b20", kind = "bring", n = 1, lv = 3, item = "Base.CarBattery1", reward = "Base.HuntingRifle 1/Base.308Box 1" },
    { id = "b21", kind = "bring", n = 1, lv = 3, item = "Base.PropaneTank", reward = "Base.ShotgunShellsBox 3/Base.GasmaskFilter 2" },
    { id = "b22", kind = "bring", n = 2, lv = 3, item = "Base.BlowTorch", reward = "Base.Vest_BulletArmy 1/Base.556Box 1" },
    { id = "b23", kind = "bring", n = 3, lv = 3, item = "Base.GasmaskFilter", reward = "Base.SCBA 1/Base.Antibiotics 1" },
    { id = "b24", kind = "bring", n = 1, lv = 3, item = "Base.FirstAidKit", reward = "Base.Shotgun 1/Base.ShotgunShellsBox 2" },
}
M.BY = {}
for _, q in ipairs(M.BOOK) do M.BY[q.id] = q end

return M
