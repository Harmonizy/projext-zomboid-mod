--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 14 Fisherman (Fishing + Spear)
--
--   Water Reading    right-click water: a card with fish, shore, time, weather
--                    (client/RNR_Cards.lua)
--   Patient Fisher   everything with a rod or spear by the water uses 15
--                    percent less endurance
--   Spearfishing     with a spear by the water: a small game, strike when the
--                    fish swims through the ring (client/RNR_Spear.lua)
--   Selective Catch  kind and size are shown before you strike, and you may
--                    let a fish go and wait for the next (2 times); 1 time in
--                    5 the heavier of two fish comes
--   River Monster    the biggest fish of this water, bigger than any other;
--                    the place needs 3 days before the next one
--
-- The world side makes the fish with the game's own fishing (Fishing.Fish),
-- keeps it, and gives it only after the game's result.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
pcall(require, "Fishing/Fish")
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Spearfisher = K.Spearfisher or {}
local J = K.Spearfisher
local function LOG(fmt, ...) K.log("Spearfisher", fmt, ...) end
local ID = "spearfisher."
local PATIENT, SPEAR, SELECT, MONSTER = ID .. "patient_fisher", ID .. "spearfishing", ID .. "selective_catch", ID .. "river_monster"
J.REACH, J.COST, J.GOES, J.MIN_SEC, J.MAX_SEC = 4, 0.06, 2, 1.5, 90
J.NEED, J.TRIES = { 1, 2, 3 }, 6
J.MONSTER_NEED, J.MONSTER_TRIES, J.MONSTER_SIZE = 5, 8, 1.6
J.SPOT, J.SPOT_HOURS = 40, 72
J.SAVE, J.BIGGER = 0.15, 20
J.POUND = 2.2          -- the game gives a fish of 1 kg the weight 2.2

FX.def(ID .. "water_reading", {})
FX.def(PATIENT, {})
FX.def(SELECT, {})

function J.isWater(sq)
    local props = call(sq, "getProperties")
    return props ~= nil and IsoFlagType ~= nil and props.has ~= nil and call(props, "has", IsoFlagType.water) == true
end
-- the nearest water square within reach -> x, y
function J.water(p, range)
    local cell = getCell and getCell()
    local x, y, z = FX.pos(p)
    if z ~= 0 then return nil end
    local bx, by, bd
    for i = math.floor(x) - range, math.floor(x) + range do
        for j = math.floor(y) - range, math.floor(y) + range do
            local d = (i + 0.5 - x) ^ 2 + (j + 0.5 - y) ^ 2
            if (not bd or d < bd) and J.isWater(call(cell, "getGridSquare", i, j, 0)) then bx, by, bd = i, j, d end
        end
    end
    return bx, by
end
local function rod(p)
    local t = tostring(call(call(p, "getPrimaryHandItem"), "getFullType") or "")
    return t == "Base.FishingRod" or t == "Base.CraftedFishingRod"
end
FX.eachSecond(PATIENT, function(p, e, mem)
    if call(p, "isPlayerMoving") == true or not FX.onFoot(p) or not (FX.holds(p, "SPEAR") or rod(p)) then mem.shore = nil; return FX.num(p, ID .. "water_reading", 0) end
    if mem.shore == nil then mem.shore = J.water(p, J.REACH) ~= nil end
    FX.num(p, ID .. "water_reading", mem.shore and 1 or 0)
end)
FX.saver(PATIENT, function(p, e, mem) return mem.shore and J.SAVE or 0 end)

-- ------------------------------------------------------------------ which fish
-- the game's own list, for a river or a lake
function J.kinds(x, y)
    local out = {}
    if not Fishing or type(Fishing.fishes) ~= "table" or not Fishing.isRiver then return out end
    local river = Fishing.isRiver(x, y) == true
    for _, c in ipairs(Fishing.fishes) do
        if c.itemType and c.itemType ~= "Base.BaitFish" and c.itemType ~= "BaitFish" and ((river and c.isRiver) or (not river and c.isLake)) then out[#out + 1] = c end
    end
    return out
end
function J.amount(x, y)
    local ok, q = pcall(function() return Fishing.Utils.getFishNumParams(x, y) end)
    return ok and type(q) == "table" and tonumber(q.value) or nil
end
local function make(p, x, y, cfg, level)
    local ok, it = pcall(function()
        local f = Fishing.Fish:new(p, nil, false, x, y)
        if level then f.fishingLvl = level end
        return f:createFish(cfg)
    end)
    if ok and it then return it end
    K.logOnce("fish", "Spearfisher", "the game made no fish: %s", tostring(it))
    return nil
end
-- 1 small, 2 medium, 3 big: by its weight
local function sizeOf(it)
    local w = tonumber(call(it, "getActualWeight")) or 1
    return w >= 12 and 3 or w >= 3 and 2 or 1, w
end
local function offer(p, e, q)
    local s, w = sizeOf(q.it)
    q.at, q.need = K.nowMs(), q.big and J.MONSTER_NEED or J.NEED[s]
    local sel = K.has(p, SELECT)
    K.toClient(p, "spear", {
        big = q.big == true, need = q.need, tries = q.big and J.MONSTER_TRIES or J.TRIES, size = s,
        kind = sel and tostring(call(q.it, "getFullType")) or nil, len = sel and tonumber(call(q.it, "getModData").fishing_FishSize) or nil, w = sel and w / J.POUND or nil,
        goes = sel and not q.big and q.goes or 0,
    })
end
local function begin(p, e, big)
    if not FX.holds(p, "SPEAR") then return false, "IGUI_RNR_Why_noSpear" end
    if not FX.onFoot(p) then return false, "IGUI_RNR_Why_notNow" end
    local x, y = J.water(p, J.REACH)
    if not x then return false, "IGUI_RNR_Why_noWater", J.REACH end
    if Fishing and Fishing.isNoFishZone and Fishing.isNoFishZone(x, y) then return false, "IGUI_RNR_Why_noFish" end
    local list = J.kinds(x, y)
    if #list == 0 or J.amount(x, y) == 0 then return false, "IGUI_RNR_Why_noFish" end
    return true, list, x, y
end
function J.start(p, e, x, y, cfg, big, goes)
    local it = make(p, x, y, cfg, big and 10 or nil)
    if not it then return false end
    -- Selective Catch: now and then the heavier of two
    if not big and K.has(p, SELECT) and FX.rand(100) < J.BIGGER then
        local o = make(p, x, y, cfg)
        if o and (tonumber(call(o, "getActualWeight")) or 0) > (tonumber(call(it, "getActualWeight")) or 0) then it = o end
    end
    -- a monster is never a small one: the heaviest of six
    for _ = 1, big and 5 or 0 do
        local o = make(p, x, y, cfg, 10)
        if o and (tonumber(call(o, "getActualWeight")) or 0) > (tonumber(call(it, "getActualWeight")) or 0) then it = o end
    end
    if big then
        N.scale(it, J.MONSTER_SIZE)
        local w = tonumber(call(it, "getActualWeight")) or 1
        call(it, "setActualWeight", w * J.MONSTER_SIZE)
        call(it, "setCustomWeight", true)
        local md = call(it, "getModData")
        if md and tonumber(md.fishing_FishSize) then md.fishing_FishSize = math.floor(md.fishing_FishSize * 1.2) end
        call(it, "setName", K.T("IGUI_RNR_MonsterName", N.name(it)))
    end
    local q = { it = it, x = x, y = y, big = big, goes = goes }
    FX.memOf(p).spear = q
    offer(p, e, q)
    return true
end
local pole = N.lacks(nil, { { "ic_lance", "spear", function(p) return FX.holds(p, "SPEAR") end } })
FX.def(SPEAR, {
    cd = 45, lack = pole,
    use = function(p, e)
        local ok, list, x, y = begin(p, e)
        if not ok then return false, list, x end
        if not J.start(p, e, x, y, list[FX.rand(#list) + 1], false, J.GOES) then return false, "IGUI_RNR_Why_noFish" end
        return nil
    end,
})
FX.def(MONSTER, {
    cd = 1200, lack = pole,
    use = function(p, e)
        local ok, list, x, y = begin(p, e, true)
        if not ok then return false, list, x end
        local now = K.worldHours()
        local left = {}
        for _, s in ipairs(e.spots or {}) do
            if now - (tonumber(s[3]) or 0) < J.SPOT_HOURS then
                if math.abs(s[1] - x) <= J.SPOT and math.abs(s[2] - y) <= J.SPOT then return false, "IGUI_RNR_Why_spot", math.ceil(J.SPOT_HOURS - (now - s[3])) end
                left[#left + 1] = s
            end
        end
        e.spots = left
        local cfg
        for _, c in ipairs(list) do if not cfg or (tonumber(c.maxWeight) or 0) > (tonumber(cfg.maxWeight) or 0) then cfg = c end end
        if not J.start(p, e, x, y, cfg, true, 0) then return false, "IGUI_RNR_Why_noFish" end
        return nil
    end,
})
-- let it go, wait for the next one
S.H.spearNext = function(p, e)
    local q = FX.memOf(p).spear
    if not q or q.big or (q.goes or 0) <= 0 or not K.has(p, SELECT) then return end
    local list = J.kinds(q.x, q.y)
    if #list > 0 then J.start(p, e, q.x, q.y, list[FX.rand(#list) + 1], false, q.goes - 1) end
end
S.H.spearDone = function(p, e, args)
    local mem = FX.memOf(p)
    local q = mem.spear
    mem.spear = nil
    if not q then return end
    local ab = q.big and MONSTER or SPEAR
    local sec, hits = (K.nowMs() - q.at) / 1000, math.floor(tonumber(args.hits) or 0)
    if not K.has(p, ab) or sec > J.MAX_SEC or (hits > 0 and sec < J.MIN_SEC) then
        LOG("%s: a spear game not taken (%.1f s, %d hits)", K.nameOf(p), sec, hits)
        return K.toClient(p, "spearEnd", {})
    end
    FX.startCd(e, ab)
    local cost = J.COST * (q.big and 2 or 1) * (K.has(p, PATIENT) and 1 - K.capped("Endurance", J.SAVE) or 1)
    FX.stats(p, { ENDURANCE = -cost })
    -- already less: not counted again by the look at the body
    local mem2 = FX.memOf(p)
    if mem2.en then mem2.en = mem2.en - cost end
    local x, y = FX.pos(p)
    local got = hits >= q.need and math.abs(x - q.x) < 12 and math.abs(y - q.y) < 12 and FX.holds(p, "SPEAR")
    if got then
        N.put(p, q.it)
        if FishSchoolManager and FishSchoolManager.getInstance then pcall(function() FishSchoolManager.getInstance():catchFish(q.x, q.y) end) end
        FX.xp(p, "Fishing", q.big and 120 or 10 + 10 * q.need)
        if q.big then
            e.spots = e.spots or {}
            e.spots[#e.spots + 1] = { q.x, q.y, K.worldHours() }
        end
    end
    if got then FX.did(p, ab) end
    LOG("%s: %s %s (%d of %d hits, %.1f s)", K.nameOf(p), got and "speared" or "lost", tostring(call(q.it, "getFullType")), hits, q.need, sec)
    K.toClient(p, "spearEnd", { ok = got, t = tostring(call(q.it, "getFullType")), len = tonumber(call(q.it, "getModData").fishing_FishSize), w = (tonumber(call(q.it, "getActualWeight")) or 0) / J.POUND })
    FX.tell(p, got and "IGUI_RNR_Msg_speared" or "IGUI_RNR_Msg_fishGone", got and N.name(q.it) or nil, nil, not got)
    FX.pushTimes(p, e)
end

return J
