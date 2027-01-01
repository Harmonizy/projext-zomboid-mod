--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.9: radiation, masks and filters (shared;
-- it counts only where the world lives, like TWID_Server)
--
-- Owner 2026-12-25: 0 - 100, TWO points take one percent off the top of the
-- endurance (100 = half of it); it never takes health. It moves once every
-- 30 s, by how dense the air was in that time: 0 safe -1, 1 light +1,
-- 2 dense +5, 3 severe +20 (sandbox). Who walks between two levels gets the
-- middle of both. The place decides, and whether a mask with a filter (or a
-- suit with a tank) is worn. No place on earth is free of it: only a roof
-- makes light air safe.
--
--   place          with mask   without
--   colony, a safehouse, anywhere with the option "outside" off or without
--   a colony, below when the gas machine is off:
--                     0           1
--   normal area       0           1
--   contaminated      1           2
--   high danger       2           3
--   outside           2           3      away from the colony and every area
--   time is up        3           3
--   hot spot          one level more, 3 at most
--   in a building     one level less, for lungs, filter and skin. A room of the
--                     map or one built by players; not our own bunkers: there
--                     the gas comes from inside.
--
-- At the same check, every 30 s, where the air is not safe (without a mask:
-- the skin does not wear one):
--   no protective suit           RadNoSuit more (1)
--   and over BurnRadiation (50)  BurnChance percent for a burn, each deeper
--                                than the last
-- The suit is looked at only then, burns only over 50. A wound is the game's
-- own burn: bandage and time. The suit protects the skin only, the mask the
-- lungs only.
--
-- Store: d.rad[user] = { v, n, t, sum }: t = seconds of this half minute, n =
-- wounds since it went over the limit. Client gets "rad" when something it
-- shows changed. Nobody is harmed on the loading screen, while protected, or
-- as an admin in god mode.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Rad = K.Rad or {}
local R = K.Rad
local function LOG(fmt, ...) K.log("Radiation", fmt, ...) end

R.PERIOD = 30                       -- seconds between two steps
R.STEPS = { "RadLight", "RadDense", "RadSevere" }
R.TABLE = {                         -- { with mask, without }
    colony = { 0, 1 }, safehouse = { 0, 1 }, none = { 0, 1 }, travel = { 0, 0 },
    normal = { 0, 1 }, contaminated = { 1, 2 }, danger = { 2, 3 }, outside = { 2, 3 }, expired = { 3, 3 },
}
R.WEAR = { 0.5, 1, 2 }              -- how fast a filter is used up, by the level without a mask
-- how long a filter lasts against the one of a gas mask
R.QUALITY = { gasmask = 1, respirator = 0.75, rag = 0.25, tank = 1.5 }
R.live = R.live or {}
R.broken = R.broken or {}          -- kinds of masks the game does not use up when asked to

function R.on() return K.on("Enabled") and K.on("Radiation") end
function R.cap(v) return 1 - math.floor(K.clamp(v, 0, 100) / 2) / 100 end

-- ------------------------------------------------------------------ where: -> place, on a hot spot, the area
-- a safehouse that players have claimed (not inside an open area: there the area counts)
function R.safehouse(x, y)
    if not SafeHouse or not SafeHouse.getSafeHouse then return false end
    local sq = K.Zombies.square(math.floor(x), math.floor(y), 0)
    if not sq then return false end
    local ok, h = pcall(SafeHouse.getSafeHouse, sq)
    if not ok then K.logOnce("safehouse", "Radiation", "safehouses cannot be asked: %s", tostring(h)) end
    return ok and h ~= nil
end
function R.zoneAt(d, x, y, away)
    if K.colonyAt(d.colonies, x, y) then return "colony", false, nil end
    for _, a in pairs(d.areas) do
        if K.inArea(a, x, y) then
            if a.over then return "expired", false, a end
            -- the gas machine of this bunker is off
            if a.bk and a.bk.done then return "none", false, a end
            local hot = false
            for _, h in ipairs(a.hots or {}) do if K.dist(x, y, h.x, h.y) <= h.r then hot = true end end
            return a.cfg.kind or "normal", hot, a
        end
    end
    if away then return "outside", false, nil end
    if R.safehouse(x, y) then return "safehouse", false, nil end
    if K.countOf(d.colonies or {}) > 0 and K.on("RadiationOutside") then return "outside", false, nil end
    return "none", false, nil
end
function R.level(zone, hot, protected, inside)
    local q = R.TABLE[zone] or R.TABLE.none
    return math.max(0, math.min(3, q[protected and 1 or 2] + (hot and 1 or 0)) - (inside and 1 or 0))
end
-- points for one period at this level
function R.step(lv) return lv <= 0 and -K.num("RadRecover") or K.num(R.STEPS[lv]) end
-- under a roof with walls around: a room of the map, or one that players built
function R.inside(p, a)
    local z = math.floor(p:getZ() + 0.01)
    if a and a.bk and z < 0 then return false end
    local sq = K.Zombies.square(math.floor(p:getX()), math.floor(p:getY()), z)
    return sq ~= nil and (call(sq, "isInARoom") == true or call(sq, "getRoom") ~= nil)
end

-- ------------------------------------------------------------------ what is worn
local tags = {}
local function hasTag(it, name)
    if tags[name] == nil then
        tags[name] = false
        if ItemTag and ItemTag.get and ResourceLocation and ResourceLocation.of then
            local ok, t = pcall(function() return ItemTag.get(ResourceLocation.of("base:" .. name)) end)
            if ok and t then tags[name] = t else K.logOnce("tag:" .. name, "Radiation", "tag base:%s cannot be asked (%s): masks are known by their names", name, tostring(t)) end
        end
    end
    return tags[name] ~= false and call(it, "hasTag", tags[name]) == true
end
R.BY_NAME = {
    Hat_GasMask = "gasmask", Hat_NBCmask = "gasmask", Hat_BuildersRespirator = "respirator", Hat_ImprovisedGasMask = "rag",
    HazmatSuit = "tank", SCBA = "tank",
}
-- also masks of other mods, when they carry the game's tags -> kind or nil
function R.kindOf(it)
    if hasTag(it, "gasmask") then return "gasmask" elseif hasTag(it, "respirator") then return "respirator"
    elseif hasTag(it, "improvisedgasmask") then return "rag" elseif hasTag(it, "scba") or hasTag(it, "hazmatsuit") then return "tank" end
    local kind = R.BY_NAME[tostring(call(it, "getType") or "")]
    if kind then return kind end
    if hasTag(it, "gasmasknofilter") or hasTag(it, "respiratornofilter") then return "empty" end
    return nil
end
-- a suit over the whole body, with or without a tank
function R.suit(p)
    local worn = call(p, "getWornItems")
    for i = 0, (tonumber(call(worn, "size")) or 0) - 1 do
        local it = call(worn, "getItemByIndex", i)
        if it and (tostring(call(it, "getType") or ""):find("HazmatSuit", 1, true) or hasTag(it, "hazmatsuit")) then return true end
    end
    return false
end
-- the best one worn: { item, kind, left = 0 .. 1, ok } or nil
function R.mask(p)
    local worn = call(p, "getWornItems")
    local best
    for i = 0, (tonumber(call(worn, "size")) or 0) - 1 do
        local it = call(worn, "getItemByIndex", i)
        local kind = it and R.kindOf(it)
        if kind then
            local left = 0
            if kind ~= "empty" then
                local has
                if kind == "tank" then has = call(it, "hasTank") else has = call(it, "hasFilter") end
                if has == true then left = K.clamp(tonumber(call(it, "getUsedDelta")) or 0, 0, 1) end
                K.logOnce("mask:" .. tostring(call(it, "getType")), "Radiation", "%s is a mask of kind %s: has filter / tank %s, %.2f left", tostring(call(it, "getType")), kind, tostring(has), left)
            end
            if not best or left > best.left then best = { item = it, kind = kind, left = left, ok = left > 0 } end
        end
    end
    return best
end
function R.setLeft(p, it, v, sync)
    call(it, "setUsedDelta", K.clamp(v, 0, 1))
    if sync and isServer and isServer() and syncItemFields then pcall(syncItemFields, p, it) end
end

-- ------------------------------------------------------------------ what it does to the body
local function bit()
    if SyncPlayerStatsPacket and SyncPlayerStatsPacket.getBitMaskForStat then
        local ok, v = pcall(SyncPlayerStatsPacket.getBitMaskForStat, CharacterStat.ENDURANCE)
        if ok and tonumber(v) and tonumber(v) > 0 then return math.floor(tonumber(v)) end
    end
    return 8
end
-- never adds endurance, only takes what is over the top. slack: small steps are left alone
function R.capEndurance(p, v, slack)
    if v < 1 or not CharacterStat then return false end
    local stats = call(p, "getStats")
    local now = tonumber(call(stats, "get", CharacterStat.ENDURANCE))
    local top = R.cap(math.floor(v))
    if not now or now <= top + (slack or 0) then return false end
    call(stats, "set", CharacterStat.ENDURANCE, top)
    return true
end
-- ------------------------------------------------------------------ burns
R.BURN_BITS = 2147483648 + 4294967296 + 8589934592      -- the game's bits "burn time", "needs washing", "last washed"
-- one more wound: a part without a burn first, later the old ones get worse
function R.burnOne(p, n)
    local parts = call(call(p, "getBodyDamage"), "getBodyParts")
    local free, burnt = {}, {}
    for i = 0, (parts and parts:size() or 0) - 1 do
        local q = parts:get(i)
        if (tonumber(call(q, "getBurnTime")) or 0) > 0 then burnt[#burnt + 1] = q else free[#free + 1] = q end
    end
    -- from the sixth wound on every second one makes an old one deeper
    local list = #free > 0 and (#burnt < 6 or K.rand(1, 2) == 1) and free or burnt
    if #list == 0 then list = free end
    if #list == 0 then return nil end
    local q = list[K.rand(1, #list)]
    local time = math.max(tonumber(call(q, "getBurnTime")) or 0, 0) + math.min(60, 12 + n * 6)
    call(q, "setBurnTime", math.min(100, time))
    call(q, "setNeedBurnWash", true)
    if isServer and isServer() and syncBodyPart then pcall(syncBodyPart, q, R.BURN_BITS) end
    return q, time
end
-- once every 30 s; bare = in bad air without a suit
function R.burn(r, name, p, bare)
    if r.v <= K.num("BurnRadiation") then r.n = nil; return end
    if not bare or not K.on("Burns") or K.rand(1, 100) > K.num("BurnChance") then return end
    r.n = (r.n or 0) + 1
    K.Balance.count("burns", 1)
    local q, time = R.burnOne(p, r.n)
    LOG("%s: burn %d (%s, %.0f), radiation %.0f without a suit", name, r.n, tostring(call(q, "getType")), time or 0, r.v)
    R.tell(p, r.n >= 4 and "IGUI_TWID_Msg_burnbad" or "IGUI_TWID_Msg_burn", nil, true)
end

-- ------------------------------------------------------------------ once a second, for everybody online
function R.tell(p, key, a1, bad) K.toClient(p, "msg", { key = key, a1 = a1, bad = bad }) end
function R.stepOne(d, name, p, dt, now)
    local r = d.rad[name] or { v = 0 }
    d.rad[name] = r
    local l = R.live[name] or {}
    R.live[name] = l
    local t = d.people[name]
    local zone, hot, inside, a = "travel", false, false, nil
    if not t or t.stage == "in" or t.stage == "guard" then
        zone, hot, a = R.zoneAt(d, p:getX(), p:getY(), t ~= nil and t.dir == "out")
        inside = R.inside(p, a)
    end
    local raw = R.level(zone, hot, false, inside)
    local m = R.mask(p)
    local safe = (t and t.shield) or call(p, "isGodMod") == true
    local lv = R.level(zone, hot, m ~= nil and m.ok, inside)
    -- protected in bad air, or on the loading screen: it stands still
    local step = (zone == "travel" or safe and lv > 0) and 0 or R.step(lv)
    if safe then lv = 0 end
    local before = r.v
    r.t, r.sum = (r.t or 0) + dt, (r.sum or 0) + dt * step
    if r.t >= R.PERIOD then
        local bare = raw >= 1 and not safe and not R.suit(p)
        r.v = K.clamp(r.v + math.floor(r.sum / r.t * 100 + 0.5) / 100 + (bare and K.num("RadNoSuit") or 0), 0, 100)
        r.t, r.sum, r.b = 0, 0, nil
        local limit = K.num("BurnRadiation")
        if bare and K.on("Burns") and before <= limit and r.v > limit then R.tell(p, "IGUI_TWID_Msg_burnsoon", tostring(limit), true) end
        R.burn(r, name, p, bare)
    end
    for _, n in ipairs({ 25, 50, 75, 100 }) do
        if before < n and r.v >= n then R.tell(p, "IGUI_TWID_Msg_rad_" .. n, nil, true); LOG("%s has %d radiation (%s, level %d)", name, n, zone, lv) end
    end
    -- the filter
    local own = m and K.on("FilterVanilla") and not R.broken[m.kind]
    local known = own and l.wear == m.item
    if m and raw > 0 and not safe and (m.ok or known and l.left > 0) then
        local was = known and l.left or m.left
        if own then
            -- the game itself uses it up (R.wearTick), here is only looked what is left
            if not known or m.left ~= was then l.same = 0 else l.same = l.same + dt end
            if l.same >= 120 then
                R.broken[m.kind] = true
                LOG("the game does not use up the filter of a %s: the minutes of the sandbox count instead", m.kind)
            end
            if not known then l.wore, l.first = 0, m.left end
            l.wore = l.wore + dt
            if l.wore >= 60 and m.left < l.first then K.logOnce("rate:" .. m.kind, "Radiation", "the game's own wear of a %s: %.2f percent a minute", m.kind, (l.first - m.left) / l.wore * 6000) end
            l.wear, l.how, l.wearAt, l.left = m.item, m.kind == "tank" and "drainSCBA" or "drainGasMask", now, m.left
        else
            l.wear = nil
            m.left = math.max(0, was - dt * R.WEAR[raw] / (K.num("FilterMinutes") * 60 * R.QUALITY[m.kind]))
            if m.left < 0.0005 then m.left = 0 end
        end
        R.setLeft(p, m.item, m.left, math.floor(was * 50) ~= math.floor(m.left * 50) or m.left == 0)
        for _, n in ipairs({ 25, 10 }) do
            if was > n / 100 and m.left <= n / 100 then R.tell(p, "IGUI_TWID_Msg_filter", tostring(n), true) end
        end
        if m.left == 0 then m.ok = false; K.Balance.count("filters", 1); R.tell(p, "IGUI_TWID_Msg_filterEmpty", nil, true); LOG("%s: filter used up (%s)", name, m.kind) end
    else l.wear = nil end
    -- the body
    if R.capEndurance(p, r.v, 0.01) and isServer and isServer() and syncPlayerStats then pcall(syncPlayerStats, p, bit()) end
    l.lv = lv
    -- the player's screen
    local pct = m and math.ceil(m.left * 100 - 0.001) or -1
    local sig = table.concat({ math.floor(r.v), lv, zone, tostring(hot), m and m.kind or "-", pct, tostring(safe), r.n or 0, tostring(inside), step }, "|")
    if sig ~= l.sig or now - (l.at or 0) >= 15000 then
        l.sig, l.at = sig, now
        K.toClient(p, "rad", {
            v = r.v, lv = lv, raw = raw, zone = zone, hot = hot, safe = safe == true, inside = inside, step = step, next = R.PERIOD - r.t, burns = r.n or 0,
            mask = m and m.kind or nil, left = m and m.left or nil, item = m and tonumber(call(m.item, "getID")) or nil,
        })
    end
end
-- every tick, as the game does it in bad air of its own: its own method, its own speed
function R.wearTick()
    if not K.authority() then return end
    local now = K.nowMs()
    for _, l in pairs(R.live) do if l.wear and now - l.wearAt < 2500 then call(l.wear, l.how) end end
end
if Events and Events.OnTick then Events.OnTick.Add(function() R.wearTick() end) end
function R.tick(d, now, map)
    local dt = R.at and math.min(5, (now - R.at) / 1000) or 0
    R.at = now
    if type(d.rad) ~= "table" then d.rad = {} end
    if not R.on() then
        if R.was then
            R.was, R.live = false, {}
            for _, p in pairs(map) do K.toClient(p, "rad", { off = true }) end
        end
        return
    end
    R.was = true
    for name, p in pairs(map) do
        if call(p, "isDead") then R.clear(d, name) else
            local ok, err = pcall(R.stepOne, d, name, p, dt, now)
            if not ok then K.logOnce("step", "Radiation", "ERROR for %s: %s", name, tostring(err)) end
        end
    end
end
-- a new life starts clean; login: tell everything again
function R.clear(d, name) if d.rad then d.rad[name] = nil end; R.live[name] = nil end
function R.forget(name) R.live[name] = nil end

return R
