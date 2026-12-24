--[[
    HARMONIE - Life With Style 1.8.0: the Battered Gift Box -- what can be inside.

    Owner, 2026-12-24: costume pieces made from vanilla clothes, "coal 1 percent",
    "a pet buck ... 5 percent". The other 94 are split by how rare a costume is:
    common 50, rare 30, epic 14 (each a sandbox number; only their share of
    the sum counts). A box = a tier, then a costume set of that tier, then a
    piece of the set, then one of its colours -- every set of a tier is as likely. Every box also gives one cookie (R.COOKIE).
    Rules only (both sides read them); the server rolls (LWS_Gift.lua).
]]
require "HARMONIELifeWithStyle/LWS_Core"
LWS = LWS or {}
LWS.GiftRules = LWS.GiftRules or {}
local R = LWS.GiftRules

R.BUCK = "Pet_RedBuck"
R.COAL = "Base.Charcoal"
R.COOKIE = "Base.CookieChocolateChip"   -- owner: "every box: 1 cookie as a bonus"
R.BOX, R.GLASSES = "GiftBox", "PeekGlasses"
R.COUNT = 3
R.LOOKS = 12        -- box designs (tools/gen_gift_art.py BOXES); says nothing about what is inside
R.TIERS = {   -- window order; sv = sandbox option, w = its default; c = the light
    { id = "coal",   sv = "GiftCoal",   w = 1,  c = { 0.45, 0.42, 0.42 } },
    { id = "common", sv = "GiftCommon", w = 50, c = { 0.92, 0.95, 1.00 } },
    { id = "rare",   sv = "GiftRare",   w = 30, c = { 0.35, 0.68, 1.00 } },
    { id = "epic",   sv = "GiftEpic",   w = 14, c = { 0.78, 0.42, 1.00 } },
    { id = "legend", sv = "GiftBuck",   w = 5,  c = { 1.00, 0.30, 0.18 } },
}
R.TIER = {}
for i, t in ipairs(R.TIERS) do t.order = i; R.TIER[t.id] = t end

function R.weights()
    local out, total = {}, 0
    for _, t in ipairs(R.TIERS) do
        local w = math.max(0, LWS.sv(t.sv, t.w))
        out[t.id] = w
        total = total + w
    end
    if total <= 0 then
        total = 0
        for _, t in ipairs(R.TIERS) do out[t.id] = t.w; total = total + t.w end
        LWS.logOnce("gift:zero", "Gift", "every gift box weight in the sandbox is 0 -- the built-in ones are used")
    end
    return out, total
end
function R.percent(tier)
    local w, total = R.weights()
    return (w[tier] or 0) * 100 / total
end
function R.peekLimit()
    return math.max(1, math.min(R.COUNT, math.floor(LWS.sv("GiftPeekBoxes", 2))))
end
-- 1.8.3 (owner: "the glasses work 2 times each"): looks in one pair
function R.glassesUses()
    return math.max(1, math.min(10, math.floor(LWS.sv("GiftGlassesUses", 2))))
end

-- tier -> list of { id = set, pieces = { pieceId... } }
function R.pools()
    if R.poolCache then return R.poolCache end
    local bySet, pools = {}, {}
    for _, c in ipairs(LWS.CATALOG) do
        if c.costume and LWS.isOurPiece(c.id) then
            bySet[c.costume] = bySet[c.costume] or {}
            table.insert(bySet[c.costume], c.id)
        end
    end
    for _, s in ipairs(LWS.COSTUME_SETS or {}) do
        if bySet[s.id] then
            pools[s.tier] = pools[s.tier] or {}
            table.insert(pools[s.tier], { id = s.id, pieces = bySet[s.id] })
        end
    end
    R.poolCache = pools
    return pools
end

-- rnd(n) -> 0 .. n-1
function R.roll(rnd)
    local w, total = R.weights()
    local r = rnd(math.max(1, math.floor(total * 1000 + 0.5))) / 1000
    local tier = "common"
    for _, t in ipairs(R.TIERS) do
        if w[t.id] > 0 then
            tier = t.id
            if r < w[t.id] then break end
            r = r - w[t.id]
        end
    end
    if tier == "coal" then return { t = "coal" } end
    if tier == "legend" then return { t = "legend", p = R.BUCK } end
    local pool = R.pools()[tier]
    if not pool or #pool == 0 then return { t = "coal" } end
    local set = pool[rnd(#pool) + 1]
    local piece = set.pieces[rnd(#set.pieces) + 1]
    local n = LWS.texCount(piece)
    local tex = n > 1 and rnd(n) or 0
    return { t = tier, p = piece, tex = tex > 0 and tex or nil, s = set.id }
end

-- what a box holds, in words
function R.nameOf(b)
    if not b then return "?" end
    if b.t == "coal" then return LWS.T("IGUI_LWSGB_Coal") end
    -- everything in here is fashion: no need to say so behind each name
    return (LWS.pieceName(b.p):gsub(" %(fashion%)$", ""):gsub(" %(แฟชั่น%)$", ""))
end

return R
