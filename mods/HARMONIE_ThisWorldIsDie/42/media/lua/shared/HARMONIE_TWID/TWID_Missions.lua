--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: missions of the colony
-- (shared file; decides only where the world lives)
--
-- Every player has MissionSlots places for missions. At MissionHour (6:00) they
-- are filled with missions of the day (MissionDaily), drawn for this player
-- alone. Whatever is done leaves its place free, and a free place may be filled
-- from the board: MissionBoard cards for the whole server. A card that is
-- taken is gone for everybody, and its taker waits MissionCooldown minutes
-- for the next. At MissionHour all is drawn again. Kept are: what is
-- done and not paid yet, and what was taken from the board. Who is on a trip
-- at that time gets the new ones when home.
-- Skulls (levels) are drawn by chance, M.CHANCE: the board and the normal mode
-- of a player by MissionChance, the modes "low" and "high" by their own. A
-- change of the mode counts from the next draw, or it would be a free new draw.
-- All is done on trips and paid in the colony; missions survive death.
--   hunt   kill n zombies while in an area      (the party there helps)
--   spree  the same, all on one trip            (the party there helps)
--   scout  reach n marked points of open areas  (the party there helps)
--   time   n minutes inside on one trip, and home by a way out
--   quiet  the same without a kill of your own
--   clean  the same with at most m.max radiation at the end
--   trips  home by a way out n times, TRIP_MIN minutes inside or more
--   core   be below when the machine of a bunker goes off, n times
--   deep   reach floor n of a bunker
--   bring  hand over n things of one type in the colony
-- The missions come from the book (TWID_MissionBook) and from admins; a board
-- never shows one twice, and takes new ones before it repeats the last board.
-- They pay points (TWID_Shop); one without its own number pays MissionPoints.
--
-- Store: d.board = { v, day, at, endsAt | due, key, list = { mission + id, src } }
--   d.mis[user] = { active = { mission + p, done, daily }, day, mode, drawn = mode it was drawn in, last = { [src] = true },
--     cool = when the next card may be taken, n }
--   d.stat[user] = { trips, home, dead, ms, kills }
--   d.own[id] = a mission of an admin, d.moff[id] = true: not drawn any more
--   a.marks = { { x, y, ok, by = { [user] = true } } }
--   a trip: kills, nms = ms of it at night, most = how many of the
--     party were there at once, mask = wears a working one, mms = ms with it
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_MissionBook"
require "HARMONIE_TWID/TWID_Shop"
local K = HARMONIE_TWID
local call = K.call
K.Missions = K.Missions or {}
local M = K.Missions
local SH = K.Shop
local function LOG(fmt, ...) K.log("Missions", fmt, ...) end
M.BOARD_V, M.TRIP_MIN, M.NIGHT = 3, 3, { 21, 5 }
M.CHANCE = { normal = "MissionChance", low = "MissionChanceLow", high = "MissionChanceHigh" }
M.MODES = { "low", "normal", "high" }
M.MARKS, M.REACH = 3, 6
M.touched = M.touched or {}

function M.on() return K.on("Enabled") and K.on("Missions") end
-- a list of things from the sandbox
function M.reward(name)
    local t = SandboxVars and SandboxVars[K.SV]
    return M.parse(t and t[name] or K.svDefaults[name])
end
function M.points(m) return m.pts or K.num("MissionPoints") end
function M.inTrip(t) return t ~= nil and t.dir == "out" and (t.stage == "in" or t.stage == "guard") end

-- ------------------------------------------------------------------ the board
-- everything that may be drawn
function M.pool(d)
    local l = {}
    for _, q in ipairs(M.BOOK) do if not d.moff[q.id] then l[#l + 1] = { q.id, q, true } end end
    for _, id in ipairs(K.keys(d.own)) do if not d.moff[id] then l[#l + 1] = { id, d.own[id], false } end end
    return l
end
function M.offer(d, src, q, book)
    local m = K.copy(q)
    d.seq = d.seq + 1
    m.id, m.src = "m" .. string.format("%.0f", d.seq), src
    if book then m.tpl = src end
    return m
end
function M.sort(list) table.sort(list, function(a, b) if a.lv ~= b.lv then return a.lv < b.lv end return tonumber(a.id:sub(2)) < tonumber(b.id:sub(2)) end) end
-- chances of 1 to 5 skulls: "35/30/20/10/5" -> { 35, 30, 20, 10, 5 }, and the sum
function M.chances(mode)
    local name = M.CHANCE[mode] or M.CHANCE.normal
    local t = SandboxVars and SandboxVars[K.SV]
    for _, s in ipairs({ tostring(t and t[name] or ""), K.svDefaults[name] }) do
        local l, sum = {}, 0
        for v in s:gmatch("%d+") do if #l < 5 then l[#l + 1] = math.min(tonumber(v), 1000) end end
        for i = 1, 5 do l[i] = l[i] or 0; sum = sum + l[i] end
        if sum > 0 then return l, sum end
    end
end
-- n missions: for each first the level by chance (of those that are left), then the
-- best of that level: not in last, a kind that is not there yet. Without an open
-- bunker not more than spare that need one -> list, how many are left
function M.draw(d, n, mode, last, spare)
    local pool, list, kinds = M.pool(d), {}, {}
    local chance = M.chances(mode)
    local open, below = false, 0
    for _, a in pairs(d.areas) do if a.bk then open = true end end
    for _ = 1, n do
        local by, sum = {}, 0
        for k, q in ipairs(pool) do
            local lv = q[2].lv
            if open or below < spare or not M.below(q[2]) then
                if not by[lv] then by[lv] = {}; sum = sum + chance[lv] end
                by[lv][#by[lv] + 1] = k
            end
        end
        local lv
        local r = sum > 0 and K.rand(1, sum) or 0
        for i = 1, 5 do
            if by[i] and not lv then
                r = r - chance[i]
                -- nothing left of what has a chance: the most harmless of the rest
                if sum == 0 or chance[i] > 0 and r <= 0 then lv = i end
            end
        end
        if not lv then break end
        local best, l = nil, {}
        for _, k in ipairs(by[lv]) do
            local bad = (last[pool[k][1]] and 4 or 0) + math.min(3, kinds[pool[k][2].kind] or 0)
            if not best or bad < best then best, l = bad, {} end
            if bad == best then l[#l + 1] = k end
        end
        local q = table.remove(pool, l[K.rand(1, #l)])
        kinds[q[2].kind] = (kinds[q[2].kind] or 0) + 1
        if M.below(q[2]) then below = below + 1 end
        list[#list + 1] = M.offer(d, q[1], q[2], q[3])
    end
    M.sort(list)
    return list, #pool
end
-- ------------------------------------------------------------------ the day: when all is drawn again
local HOUR, DAY = 3600000, 86400000
function M.key() return K.on("MissionGameDay") and "g" .. K.num("MissionHour") or "r" .. K.num("MissionHour") .. "/" .. K.num("MissionZone") end
local function age() return tonumber(call(getGameTime and getGameTime(), "getWorldAgeHours")) end
-- b.endsAt = real time, or b.due = age of the world in hours (the day of the game)
function M.setEnd(b, now)
    b.key, b.endsAt, b.due = M.key(), nil, nil
    local a = K.on("MissionGameDay") and age()
    if a then
        local h = (K.num("MissionHour") - (tonumber(call(getGameTime(), "getTimeOfDay")) or 12)) % 24
        b.due = a + (h < 0.5 and h + 24 or h)
    else
        local shift = (K.num("MissionHour") - K.num("MissionZone")) * HOUR
        b.endsAt = (math.floor((now - shift) / DAY) + 1) * DAY + shift
    end
end
-- real time until then
function M.left(b, now)
    if b.endsAt then return b.endsAt - now end
    local a = age()
    return a and math.max(0, b.due - a) / 24 * (tonumber(call(getGameTime(), "getMinutesPerDay")) or 60) * 60000 or 0
end
function M.over(b, now) return M.left(b, now) <= 0 end
-- the board alone
function M.roll(d)
    local last = {}
    for _, m in ipairs(d.board.list) do if m.src then last[m.src] = true end end
    local left
    d.board.list, left = M.draw(d, K.num("MissionBoard"), "normal", last, 1)
    LOG("new board: %d missions, %d left to choose from", #d.board.list, left)
    K.Server.dirty = true
end
-- board and everybody's own ones; those are drawn in M.daily, for who is here
function M.newDay(d, now)
    local old = d.board
    d.board = { v = M.BOARD_V, day = (old and old.day or 0) + 1, at = now, list = old and old.list or {} }
    M.setEnd(d.board, now)
    M.roll(d)
    for _, u in pairs(d.mis) do u.cool = nil end
    LOG("day %d of the missions, next one in %s", d.board.day, K.clock(M.left(d.board, now)))
end
function M.of(d, name)
    local u = d.mis[name]
    if not u then u = { active = {}, n = 0 }; d.mis[name] = u end
    return u
end
-- places that are taken, by what is not done; and by those of the day alone
function M.used(u)
    local n, day = 0, 0
    for _, m in ipairs(u.active) do
        if not m.done then n = n + 1; if m.daily then day = day + 1 end end
    end
    return n, day
end
function M.daily(d, name)
    local u = M.of(d, name)
    if u.day == d.board.day then return end
    local keep, busy = {}, 0
    for _, m in ipairs(u.active) do if m.done or not m.daily then keep[#keep + 1] = m; if not m.done then busy = busy + 1 end end end
    local list = M.draw(d, math.min(K.num("MissionDaily"), K.num("MissionSlots") - busy), u.mode, u.last or {}, 0)
    u.active, u.last, u.day, u.drawn = {}, {}, d.board.day, u.mode
    for _, m in ipairs(list) do
        m.p, m.daily = 0, true
        u.last[m.src] = true
        u.active[#u.active + 1] = m
    end
    for _, m in ipairs(keep) do u.active[#u.active + 1] = m end
    LOG("%s has %d missions for day %d (%s), %d older ones kept", name, #list, d.board.day, u.mode or "normal", #keep)
    if #list > 0 then K.Server.say(K.Server.online()[name], "IGUI_TWID_Msg_misday", tostring(#list)) end
    M.touch(name)
end
local function find(list, id) for i, m in ipairs(list or {}) do if m.id == id then return m, i end end return nil end

-- ------------------------------------------------------------------ progress
function M.touch(name) M.touched[name] = true end
function M.finish(name, m)
    if m.done then return end
    m.done, m.p = true, m.n
    LOG("%s has done %s (%s %s, level %d)", name, m.id, tostring(m.src or ""), m.kind, m.lv)
    K.Balance.mission("done", name, m)
    local _, day = M.used(M.of(K.Server.store(), name))
    K.Server.say(K.Server.online()[name], m.daily and day == 0 and "IGUI_TWID_Msg_misall" or "IGUI_TWID_Msg_misdone")
    M.touch(name)
end
local function add(d, name, m, n)
    m.p = math.min(m.n, (m.p or 0) + n)
    if m.p >= m.n then M.finish(name, m) end
    M.touch(name)
end
-- this player and everybody of the party in the same area
function M.group(d, name, area)
    local out = { name }
    local q = K.Server.partyOf(name)
    for _, m in ipairs(q and q.members or {}) do
        local t = d.people[m]
        if m ~= name and M.inTrip(t) and t.area == area and not t.off then out[#out + 1] = m end
    end
    return out
end
function M.night()
    local h = tonumber(call(getGameTime and getGameTime(), "getTimeOfDay")) or 12
    return h >= M.NIGHT[1] or h < M.NIGHT[2]
end
-- are the conditions of this mission met? now = this moment counts (hour, mask),
-- otherwise the whole trip; gun = it was a kill with one
M.MASK_MS = 30000       -- time to take it off
function M.fits(t, a, m, now, gun)
    if m.zone and (not a or a.cfg.kind ~= m.zone) then return false end
    if M.below(m) and not (a and a.bk) then return false end
    if m.team and (t.most or 1) > m.team then return false end
    if m.limit and t.inAt and K.nowMs() - t.inAt > m.limit * 60000 then return false end
    if m.melee and gun then return false end
    if m.bare and (now and t.mask or not now and (t.mms or 0) > M.MASK_MS) then return false end
    return not (now and m.night) or M.night()
end
function M.onKill(z)
    if not K.authority() or not K.Server then return end
    local p = call(z, "getAttackedBy")
    if not K.isPlayer(p) then return end
    local d, name = K.Server.store(), K.nameOf(p)
    local t = d.people[name]
    if not M.inTrip(t) then return end
    t.kills = (t.kills or 0) + 1
    M.touch(name)
    if not M.on() then return end
    local group = M.group(d, name, t.area)
    -- a car is no better than a gun
    local gun = call(call(p, "getPrimaryHandItem"), "isRanged") == true or call(p, "getVehicle") ~= nil
    for _, who in ipairs(group) do
        d.people[who].most = math.max(d.people[who].most or 1, #group)
        for _, m in ipairs(d.mis[who] and d.mis[who].active or {}) do
            if (m.kind == "hunt" or m.kind == "spree") and not m.done and M.fits(d.people[who], d.areas[t.area], m, true, gun) then add(d, who, m, 1) end
        end
    end
end
-- t: only one whose conditions are met on this trip
local function wants(d, name, kind, t)
    for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do
        if m.kind == kind and not m.done and (not t or M.fits(t, d.areas[t.area], m, true)) then return m end
    end
    return nil
end
function M.scout(d, name, p, t)
    local a = d.areas[t.area]
    for _, q in ipairs(a and a.marks or {}) do
        if K.dist(p:getX(), p:getY(), q.x + 0.5, q.y + 0.5) <= M.REACH then
            for _, who in ipairs(M.group(d, name, t.area)) do
                q.by = q.by or {}
                local m = not q.by[who] and wants(d, who, "scout", d.people[who])
                if m then q.by[who] = true; add(d, who, m, 1) end
            end
        end
    end
end
-- home by a way out, before the trip is written into the log
function M.onHome(d, name, t)
    if not M.on() or not t.inAt then return end
    local ms = K.nowMs() - t.inAt
    local a, rad = d.areas[t.area], d.rad[name] and d.rad[name].v or 0
    for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do
        if not m.done and M.fits(t, a, m) then
            local min = (m.night and (t.nms or 0) or ms) / 60000
            if m.kind == "trips" then if min >= M.TRIP_MIN then add(d, name, m, 1) end
            elseif min >= m.n and (m.kind == "time" or m.kind == "quiet" and (t.kills or 0) == 0 or m.kind == "clean" and math.floor(rad) <= m.max) then M.finish(name, m) end
            if m.done then t.mis = (t.mis or 0) + 1 end
        end
    end
end
-- however a trip ended: what must be done on one trip starts again
function M.endTrip(d, name)
    for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do if m.kind == "spree" and not m.done then m.p = 0 end end
end
-- the machine of a bunker is off: l = who is below
function M.onCore(d, a, l)
    for _, q in ipairs(l) do
        K.Balance.add("core", q.name, { x = a.name })
        for _, m in ipairs(M.on() and d.mis[q.name] and d.mis[q.name].active or {}) do
            if m.kind == "core" and not m.done and M.fits(d.people[q.name], a, m, true) then add(d, q.name, m, 1) end
        end
    end
end
-- once a second for who is in an area
function M.inside(d, name, p, t, dt)
    if M.night() then t.nms = (t.nms or 0) + dt end
    local n, q = #M.group(d, name, t.area), K.Rad.mask(p)
    if n > (t.most or 1) then t.most = n; M.touch(name) end
    local mask = q ~= nil and q.ok or nil
    if mask then t.mms = (t.mms or 0) + dt end
    if mask ~= t.mask then t.mask = mask; M.touch(name) end
    local a = d.areas[t.area]
    if a and a.bk and a.bk.built then
        local floor = K.Bunker.floorOf(a.bk, p:getZ())
        for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do
            if m.kind == "deep" and not m.done and floor >= 1 and floor > (m.p or 0) and M.fits(t, a, m, true) then
                m.p = math.min(floor, m.n)
                if floor >= m.n then M.finish(name, m) end
                M.touch(name)
            end
        end
    end
    M.scout(d, name, p, t)
end
function M.stat(d, name, t, why)
    if not t.inAt then return end
    local s = d.stat[name] or { trips = 0, home = 0, dead = 0, ms = 0, kills = 0 }
    d.stat[name] = s
    s.trips, s.ms, s.kills = s.trips + 1, s.ms + K.nowMs() - t.inAt, s.kills + (t.kills or 0)
    if why == "home" then s.home = s.home + 1 elseif why == "dead" then s.dead = s.dead + 1 end
end
-- things as a reward became points: what the shop asks for them
local function fresh(m)
    if m.solo then m.team, m.solo = 1, nil end
    m.lv = M.level(m)
    if m.reward then m.pts, m.reward = SH.worth(M.parse(m.reward)), nil end
end
-- from an older version: "zone" was minutes in one kind of area, levels were 1 to 3 and
-- set by hand
function M.renew(d)
    for _, u in pairs(d.mis) do
        u.took = nil
        for _, m in ipairs(u.active) do
            if m.kind == "zone" then m.kind = "time" end
            fresh(m)
        end
    end
    for _, m in pairs(d.own) do fresh(m) end
end
function M.tick(d, now, map)
    local dt = math.min(5000, now - (M.tickAt or now))
    M.tickAt = now
    if M.on() then
        if not d.board or d.board.v ~= M.BOARD_V then M.renew(d); M.newDay(d, now)
        elseif d.board.key ~= M.key() then M.setEnd(d.board, now)
        elseif M.over(d.board, now) then M.newDay(d, now) end
        for name in pairs(map) do if not d.people[name] then M.daily(d, name) end end
        for name, t in pairs(d.people) do
            local p = map[name]
            if p and M.inTrip(t) then M.inside(d, name, p, t, dt) end
        end
    end
    -- only the player it is about hears of a small step, not everybody
    if now - (M.sentAt or 0) < 2000 then return end
    M.sentAt = now
    for _, name in ipairs(K.keys(M.touched)) do
        M.touched[name] = nil
        if map[name] then K.Server.push(map[name], name) end
    end
end

-- ------------------------------------------------------------------ in the colony -> nil or the reason
function M.cannot(p, name)
    local d = K.Server.store()
    if not M.on() then return "off" end
    if call(p, "isDead") then return "dead" end
    if d.people[name] then return "away" end
    if K.countOf(d.colonies) > 0 and not K.isAdmin(p) and not K.colonyAt(d.colonies, p:getX(), p:getY()) then return "notcolony" end
    return nil
end
-- carried things of one type: never favourite, worn, in hand, on the belt, rotten,
-- more than half used up, or from the exchange (points must not make points)
function M.carried(p, ft)
    local out = {}
    local function walk(c, depth)
        local items = call(c, "getItems")
        for i = 0, (items and items:size() or 0) - 1 do
            local it = items:get(i)
            if call(it, "getFullType") == ft then
                local slot = tonumber(call(it, "getAttachedSlot")) or -1
                local uses = tonumber(call(it, "getCurrentUsesFloat")) or 1
                local md = call(it, "getModData")
                if uses >= 0.5 and not (md and md.TWID_shop) and not call(it, "isFavorite") and not call(it, "isEquipped") and slot < 0 and not (instanceof(it, "Food") and call(it, "isRotten")) then out[#out + 1] = { it, c } end
            end
            if depth < 4 and instanceof(it, "InventoryContainer") and not call(it, "isFavorite") then walk(call(it, "getInventory") or call(it, "getItemContainer"), depth + 1) end
        end
    end
    walk(call(p, "getInventory"), 0)
    return out
end
M.CMD = {}
function M.CMD.mTake(p, name, args, d)
    if not d.board then return "IGUI_TWID_Why_misgone" end
    M.daily(d, name)
    local u, now = M.of(d, name), K.nowMs()
    local m, i = find(d.board.list, args.id)
    if not m then return "IGUI_TWID_Why_misgone" end
    if M.used(u) >= K.num("MissionSlots") then return "IGUI_TWID_Why_mismany", K.num("MissionSlots") end
    if (u.cool or 0) > now then return "IGUI_TWID_Why_miscool", K.clock(u.cool - now) end
    table.remove(d.board.list, i)
    m.p = 0
    u.active[#u.active + 1] = m
    u.cool = now + K.num("MissionCooldown") * 60000
    LOG("%s takes %s (%s %s, level %d, %d %s), %d left on the board", name, m.id, tostring(m.src or ""), m.kind, m.lv, m.n, tostring(m.item or m.zone or ""), #d.board.list)
    K.Balance.mission("take", name, m)
    K.Server.dirty = true
end
-- how the missions of the day are drawn, from the next time on
function M.CMD.mMode(p, name, args, d)
    if type(args.mode) ~= "string" or not M.CHANCE[args.mode] then return "IGUI_TWID_Why_unknown" end
    local u = M.of(d, name)
    u.mode = args.mode ~= "normal" and args.mode or nil
    LOG("%s: mode %s", name, args.mode)
    K.Server.dirty = true
end
function M.CMD.mDrop(p, name, args, d)
    local u = M.of(d, name)
    local m, i = find(u.active, args.id)
    if not m then return "IGUI_TWID_Why_misgone" end
    if m.daily then return "IGUI_TWID_Why_misdaily" end
    table.remove(u.active, i)
    if not m.done then K.Balance.mission("drop", name, m) end
    LOG("%s gives up %s", name, m.id)
end
function M.CMD.mGive(p, name, args, d)
    local m = find(M.of(d, name).active, args.id)
    if not m or m.kind ~= "bring" or m.done then return "IGUI_TWID_Why_misgone" end
    local need, n = m.n - (m.p or 0), 0
    for _, q in ipairs(M.carried(p, m.item)) do
        if n >= need then break end
        if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, q[2], q[1]) end
        local ok, err = pcall(q[2].Remove, q[2], q[1])
        if ok then n = n + 1 else K.logOnce("give", "Missions", "a thing could not be taken: %s", tostring(err)) end
    end
    if n == 0 then return "IGUI_TWID_Why_misnone" end
    LOG("%s hands over %d x %s for %s", name, n, m.item, m.id)
    add(d, name, m, n)
end
function M.CMD.mClaim(p, name, args, d)
    local u = M.of(d, name)
    local m, i = find(u.active, args.id)
    if not m or not m.done then return "IGUI_TWID_Why_misgone" end
    -- first off the list, then the points: never paid twice
    table.remove(u.active, i)
    u.n = (u.n or 0) + 1
    local n = M.points(m)
    SH.add(d, name, n)
    LOG("%s gets %d points for %s (%s, level %d), has %d", name, n, m.id, m.kind, m.lv, SH.of(d, name))
    K.Balance.count("pts", n)
    K.Balance.mission("paid", name, m, n)
    K.Server.say(p, "IGUI_TWID_Msg_mispaid", tostring(n), tostring(SH.of(d, name)))
end

-- ------------------------------------------------------------------ admins: own missions and the board by hand
-- (called by TWID_Server after the check of the rights) -> true, or false and the reason
M.ADMIN = {}
function M.sendOwn(p, chosen)
    local d = K.Server.store()
    local l, off = {}, {}
    for id, q in pairs(d.own) do local o = K.copy(q); o.id = id; l[#l + 1] = o end
    table.sort(l, function(a, b) if a.title ~= b.title then return a.title < b.title end return a.id < b.id end)
    for id in pairs(d.moff) do off[#off + 1] = id end
    K.toClient(p, "missions", { own = l, off = off, chosen = chosen })
end
local function tell(p, chosen)
    local _, list = K.Server.online()
    for _, o in ipairs(list) do if K.isAdmin(o) then M.sendOwn(o, o == p and chosen or nil) end end
end
function M.ADMIN.mSave(d, p, args)
    local q, why, a1 = M.clean(args)
    if not q then return false, why, a1 end
    if q.tpl then return false, "IGUI_TWID_Why_name" end
    local id = type(args.id) == "string" and d.own[args.id] and args.id
    if not id then
        if K.countOf(d.own) >= M.MAX_OWN then return false, "IGUI_TWID_Why_misfull", M.MAX_OWN end
        d.seq = d.seq + 1
        id = "o" .. string.format("%.0f", d.seq)
    end
    q.by = K.nameOf(p)
    d.own[id] = q
    tell(p, id)
    return true
end
function M.ADMIN.mDelete(d, p, args)
    if type(args.id) ~= "string" or not d.own[args.id] then return false end
    d.own[args.id], d.moff[args.id] = nil, nil
    tell(p)
    return true
end
-- drawn for new boards, or not
function M.ADMIN.mToggle(d, p, args)
    if type(args.id) ~= "string" or not (d.own[args.id] or M.BY[args.id]) then return false end
    if d.moff[args.id] then d.moff[args.id] = nil else d.moff[args.id] = true end
    tell(p)
    return true
end
-- on the board of everybody, now: one of the book, a saved one, or the one in the form
function M.ADMIN.mPut(d, p, args)
    if not M.on() or not d.board then return false, "IGUI_TWID_Why_off" end
    if #d.board.list >= 30 then return false, "IGUI_TWID_Why_misfull", 30 end
    local id = type(args.id) == "string" and args.id or nil
    local q, book = id and (M.BY[id] or d.own[id]), id ~= nil and M.BY[id] ~= nil
    if args.kind then
        local why, a1
        q, why, a1 = M.clean(args)
        if not q then return false, why, a1 end
        id = id and d.own[id] and id or q.title
        book = false
    end
    if not q then return false end
    for _, m in ipairs(d.board.list) do if m.src == id then return false, "IGUI_TWID_Why_mistwice" end end
    d.board.list[#d.board.list + 1] = M.offer(d, id, q, book)
    M.sort(d.board.list)
    return true
end
function M.ADMIN.mPull(d, p, args)
    local m, i = find(d.board and d.board.list, args.id)
    if not m then return false, "IGUI_TWID_Why_misgone" end
    table.remove(d.board.list, i)
    return true
end
function M.handle(p, name, command, args)
    local d = K.Server.store()
    local why, a1 = M.cannot(p, name), name
    if why then why = "IGUI_TWID_Why_" .. why else why, a1 = M.CMD[command](p, name, args, d) end
    if why then K.Server.say(p, why, a1, nil, true) end
    K.Server.push(p, name)
end
-- what one client sees
function M.state(st, d, name, now)
    local t, u = d.people[name], d.mis[name]
    if st.me and t.inAt then st.me.ms, st.me.kills, st.me.nms, st.me.night = now - t.inAt, t.kills or 0, t.nms or 0, M.night(); st.me.most, st.me.mask, st.me.mms = t.most, t.mask, t.mms end
    st.stat = d.stat[name]
    if not M.on() then return end
    local cool = u and u.cool and u.cool - now or 0
    st.mis = { active = u and u.active or {}, n = u and u.n or 0, mode = u and u.mode or "normal", drawn = u and u.drawn or "normal", cool = cool > 0 and cool or nil, left = d.board and M.left(d.board, now) or 0, list = d.board and d.board.list or {} }
    if wants(d, name, "scout") then
        for _, q in ipairs(st.areas) do
            q.marks = {}
            for _, k in ipairs(d.areas[q.id].marks or {}) do if not (k.by and k.by[name]) then q.marks[#q.marks + 1] = { x = k.x, y = k.y } end end
        end
    end
end
if Events and Events.OnZombieDead then Events.OnZombieDead.Add(function(z) M.onKill(z) end) end

return M
