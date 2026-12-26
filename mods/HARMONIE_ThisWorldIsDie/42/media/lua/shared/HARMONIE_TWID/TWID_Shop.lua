--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.1: points and the exchange
-- (shared file; decides only where the world lives)
--
-- Missions pay points. In the colony they are exchanged for things: a list
-- that is the same for everybody and that admins change in the game. Points
-- belong to the user name and survive death.
--
-- Store: d.pts[user] = points, d.shop = { { id, item, n, price }, ... }
-- Client gets "shop" { list } when it asks and when the list changes; its own
-- points are in every "state".
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Shop = K.Shop or {}
local SH = K.Shop
local function LOG(fmt, ...) K.log("Shop", fmt, ...) end
SH.MAX, SH.MAX_N, SH.MAX_PRICE, SH.MAX_PTS = 200, 100, 100000, 10000000

-- the list a new world begins with: thing, how many, points
SH.START = {
    { "Base.TinnedBeans", 2, 8 }, { "Base.TunaTin", 2, 8 }, { "Base.CannedChili", 2, 8 }, { "Base.CannedCornedBeef", 2, 10 },
    { "Base.Chocolate", 2, 6 }, { "Base.GranolaBar", 2, 6 }, { "Base.WaterBottle", 2, 6 }, { "Base.WaterRationCan", 2, 10 },
    { "Base.Bandage", 4, 12 }, { "Base.AlcoholBandage", 2, 12 }, { "Base.Disinfectant", 1, 8 }, { "Base.Pills", 1, 6 },
    { "Base.PillsBeta", 1, 10 }, { "Base.PillsAntiDep", 1, 10 }, { "Base.Antibiotics", 1, 25 }, { "Base.FirstAidKit", 1, 30 },
    { "Base.RespiratorFilters", 1, 12 }, { "Base.GasmaskFilter", 1, 20 }, { "Base.Oxygen_Tank", 1, 40 }, { "Base.SCBA", 1, 110 },
    { "Base.HazmatSuit", 1, 120 }, { "Base.Vest_BulletArmy", 1, 90 }, { "Base.Battery", 4, 12 }, { "Base.HandTorch", 1, 12 },
    { "Base.FlashLight_AngleHead", 1, 20 }, { "Base.WalkieTalkie4", 1, 15 }, { "Base.WalkieTalkie5", 1, 25 }, { "Base.Rope", 1, 6 },
    { "Base.Hammer", 1, 15 }, { "Base.Crowbar", 1, 30 }, { "Base.Axe", 1, 40 }, { "Base.HuntingKnife", 1, 25 },
    { "Base.Bag_ALICEpack", 1, 50 }, { "Base.Pistol", 1, 60 }, { "Base.Shotgun", 1, 90 }, { "Base.HuntingRifle", 1, 120 },
    { "Base.AssaultRifle", 1, 150 }, { "Base.Bullets9mmBox", 1, 20 }, { "Base.Bullets45Box", 1, 22 }, { "Base.ShotgunShellsBox", 1, 25 },
    { "Base.308Box", 1, 30 }, { "Base.556Box", 1, 30 },
}
function SH.list(d)
    if type(d.shop) ~= "table" then
        d.shop = {}
        for i, q in ipairs(SH.START) do d.shop[i] = { id = "g" .. i, item = q[1], n = q[2], price = q[3] } end
    end
    return d.shop
end
-- what things are worth, by the first list -> points
function SH.worth(l)
    local v = 0
    for _, q in ipairs(l) do
        local one = 10
        for _, s in ipairs(SH.START) do if s[1] == q[1] then one = s[3] / s[2] end end
        v = v + one * q[2]
    end
    return math.max(5, math.floor(v / 5 + 0.5) * 5)
end
function SH.of(d, name) return d.pts[name] or 0 end
function SH.add(d, name, n) d.pts[name] = K.clamp(SH.of(d, name) + n, 0, SH.MAX_PTS) end
local function find(d, id) for i, q in ipairs(SH.list(d)) do if q.id == id then return q, i end end return nil end
function SH.send(p) K.toClient(p, "shop", { list = SH.list(K.Server.store()) }) end
local function tell()
    local _, list = K.Server.online()
    for _, o in ipairs(list) do SH.send(o) end
end

function SH.buy(p, name, args)
    local d = K.Server.store()
    local function no(why, a) K.Server.say(p, why, a, nil, true); K.Server.push(p, name) end
    local cannot = K.Missions.cannot(p, name)
    if cannot then return no("IGUI_TWID_Why_" .. cannot, name) end
    local q = find(d, args.id)
    -- the price the player saw: an admin may just have changed it
    if not q or args.price ~= q.price then SH.send(p); return no("IGUI_TWID_Why_shopgone") end
    if SH.of(d, name) < q.price then return no("IGUI_TWID_Why_points", tostring(q.price - SH.of(d, name))) end
    local inv = call(p, "getInventory")
    if not inv then return no("IGUI_TWID_Why_unknown") end
    local n = 0
    for _ = 1, q.n do
        local ok, it = pcall(inv.AddItem, inv, q.item)
        if not ok or not it then break end
        -- not good for "bring" missions, see M.carried
        local md = call(it, "getModData")
        if md then md.TWID_shop = true end
        if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
        n = n + 1
    end
    if n == 0 then
        K.logOnce("shop:" .. q.item, "Shop", "%s does not exist (a mod that is gone?): nothing was paid", q.item)
        return no("IGUI_TWID_Why_misitem", q.item)
    end
    SH.add(d, name, -q.price)
    LOG("%s exchanges %d points for %d x %s, has %d", name, q.price, n, q.item, SH.of(d, name))
    K.Balance.given(q.item, n)
    K.Balance.add("buy", name, { x = q.item, n = n, p = q.price })
    K.Server.say(p, "IGUI_TWID_Msg_bought", tostring(q.price), tostring(SH.of(d, name)))
    K.Server.push(p, name)
end

-- ------------------------------------------------------------------ admins (called by TWID_Server after the check of the rights)
SH.ADMIN = {}
local function whole(v, a, b)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    return K.clamp(math.floor(v), a, b)
end
function SH.ADMIN.sSave(d, p, args)
    local item = type(args.item) == "string" and args.item:match("^[%w_]+%.[%w_]+$")
    local n, price = whole(args.n, 1, SH.MAX_N), whole(args.price, 1, SH.MAX_PRICE)
    if not item or not n or not price or not K.Missions.known(item) then return false, "IGUI_TWID_Why_misitem", tostring(args.item) end
    local q = find(d, args.id)
    if not q then
        if #SH.list(d) >= SH.MAX then return false, "IGUI_TWID_Why_misfull", SH.MAX end
        d.seq = d.seq + 1
        q = { id = "g_" .. string.format("%.0f", d.seq) }
        d.shop[#d.shop + 1] = q
    end
    q.item, q.n, q.price = item, n, price
    tell()
    return true
end
function SH.ADMIN.sDelete(d, p, args)
    local q, i = find(d, args.id)
    if not q then return false, "IGUI_TWID_Why_shopgone" end
    table.remove(d.shop, i)
    tell()
    return true
end
-- give points to somebody, or take some away
function SH.ADMIN.sPoints(d, p, args)
    local v = whole(args.v, -SH.MAX_PTS, SH.MAX_PTS)
    if type(args.who) ~= "string" or not K.Server.online()[args.who] or not v then return false end
    SH.add(d, args.who, v)
    LOG("%s: %d points by an admin, has %d", args.who, v, SH.of(d, args.who))
    return true
end

return SH
