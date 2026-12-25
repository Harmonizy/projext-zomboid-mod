--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.6.0: missions of the colony
-- (shared file; decides only where the world lives)
--
-- One board for everybody, new every MissionHours real hours. A player takes
-- up to MissionsActive of them in the colony, does them on trips and gets
-- the reward in the colony. A taken one has no time limit and survives death.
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
-- A mission without a reward of its own pays the sandbox text of its level.
--
-- Store: d.board = { v, at, endsAt, list = { mission + id, src } }
--   d.mis[user] = { active = { mission + p, done }, took = { [id] = true }, n }
--   d.stat[user] = { trips, home, dead, ms, kills }
--   d.own[id] = a mission of an admin, d.moff[id] = true: not drawn any more
--   a.marks = { { x, y, ok, by = { [user] = true } } }
--   a trip: kills, nms = ms of it at night, comp = was with the party
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_MissionBook"
local K = HARMONIE_TWID
local call = K.call
K.Missions = K.Missions or {}
local M = K.Missions
local function LOG(fmt, ...) K.log("Missions", fmt, ...) end
M.BOARD_V, M.TRIP_MIN, M.NIGHT = 2, 3, { 21, 5 }
M.LEVELS = { 1, 1, 2, 2, 3, 3, 1, 2, 3, 2 }     -- of the offers of one board
M.MARKS, M.REACH = 3, 6
M.touched = M.touched or {}

function M.on() return K.on("Enabled") and K.on("Missions") end
function M.reward(lv)
    local t = SandboxVars and SandboxVars[K.SV]
    local name = "MissionReward" .. string.format("%.0f", lv)
    return M.parse(t and t[name] or K.svDefaults[name])
end
function M.rewardOf(m) return m.reward and M.parse(m.reward) or M.reward(m.lv) end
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
function M.roll(d, now)
    local pool, list, kinds, last = M.pool(d), {}, {}, {}
    for _, m in ipairs(d.board and d.board.list or {}) do if m.src then last[m.src] = true end end
    local open = false
    for _, a in pairs(d.areas) do if a.bk then open = true end end
    local below = 0
    for i = 1, K.num("MissionOffers") do
        local want = M.LEVELS[(i - 1) % #M.LEVELS + 1]
        -- the best ones of what is left: right level, not on the last board, a kind that is
        -- not there yet; without an open bunker only one that needs a bunker
        local best, l = nil, {}
        for k, q in ipairs(pool) do
            local m = q[2]
            local bad = (m.lv ~= want and 8 or 0) + (last[q[1]] and 4 or 0) + math.min(3, kinds[m.kind] or 0) + (M.below(m) and not open and below > 0 and 16 or 0)
            if not best or bad < best then best, l = bad, {} end
            if bad == best then l[#l + 1] = k end
        end
        if #l == 0 then break end
        local q = table.remove(pool, l[K.rand(1, #l)])
        kinds[q[2].kind] = (kinds[q[2].kind] or 0) + 1
        if M.below(q[2]) then below = below + 1 end
        list[#list + 1] = M.offer(d, q[1], q[2], q[3])
    end
    M.sort(list)
    d.board = { v = M.BOARD_V, at = now, endsAt = now + K.num("MissionHours") * 3600000, list = list }
    for _, u in pairs(d.mis) do u.took = {} end
    LOG("new board: %d missions for %d h, %d left to choose from", #list, K.num("MissionHours"), #pool)
    K.Server.dirty = true
end
function M.of(d, name)
    local u = d.mis[name]
    if not u then u = { active = {}, took = {}, n = 0 }; d.mis[name] = u end
    return u
end
local function find(list, id) for i, m in ipairs(list or {}) do if m.id == id then return m, i end end return nil end

-- ------------------------------------------------------------------ progress
function M.touch(name) M.touched[name] = true end
function M.finish(name, m)
    if m.done then return end
    m.done, m.p = true, m.n
    LOG("%s has done %s (%s %s, level %d)", name, m.id, tostring(m.src or ""), m.kind, m.lv)
    K.Balance.mission("done", name, m)
    K.Server.say(K.Server.online()[name], "IGUI_TWID_Msg_misdone")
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
-- are the conditions of this mission met? now = also the hour of the day
function M.fits(t, a, m, now)
    if m.zone and (not a or a.cfg.kind ~= m.zone) then return false end
    if M.below(m) and not (a and a.bk) then return false end
    if m.solo and t.comp then return false end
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
    for _, who in ipairs(group) do
        if #group > 1 then d.people[who].comp = true end
        for _, m in ipairs(d.mis[who] and d.mis[who].active or {}) do
            if (m.kind == "hunt" or m.kind == "spree") and not m.done and M.fits(d.people[who], d.areas[t.area], m, true) then add(d, who, m, 1) end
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
    if not t.comp and #M.group(d, name, t.area) > 1 then t.comp = true; M.touch(name) end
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
-- a mission of the phase before: "zone" was minutes in one kind of area
function M.renew(d)
    for _, u in pairs(d.mis) do for _, m in ipairs(u.active) do if m.kind == "zone" then m.kind = "time" end end end
end
function M.tick(d, now, map)
    local dt = math.min(5000, now - (M.tickAt or now))
    M.tickAt = now
    if M.on() then
        if not d.board or d.board.v ~= M.BOARD_V then M.renew(d); M.roll(d, now) elseif now >= d.board.endsAt then M.roll(d, now) end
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
    if d.colony and not K.isAdmin(p) and not K.inColony(d.colony, p:getX(), p:getY()) then return "notcolony" end
    return nil
end
-- carried things of one type: never favourite, worn, in hand, on the belt, rotten,
-- or more than half used up
function M.carried(p, ft)
    local out = {}
    local function walk(c, depth)
        local items = call(c, "getItems")
        for i = 0, (items and items:size() or 0) - 1 do
            local it = items:get(i)
            if call(it, "getFullType") == ft then
                local slot = tonumber(call(it, "getAttachedSlot")) or -1
                local uses = tonumber(call(it, "getCurrentUsesFloat")) or 1
                if uses >= 0.5 and not call(it, "isFavorite") and not call(it, "isEquipped") and slot < 0 and not (instanceof(it, "Food") and call(it, "isRotten")) then out[#out + 1] = { it, c } end
            end
            if depth < 4 and instanceof(it, "InventoryContainer") and not call(it, "isFavorite") then walk(call(it, "getInventory") or call(it, "getItemContainer"), depth + 1) end
        end
    end
    walk(call(p, "getInventory"), 0)
    return out
end
M.CMD = {}
function M.CMD.mTake(p, name, args, d)
    local u = M.of(d, name)
    local m = find(d.board and d.board.list, args.id)
    if not m or u.took[args.id] then return "IGUI_TWID_Why_misgone" end
    if #u.active >= K.num("MissionsActive") then return "IGUI_TWID_Why_mismany", K.num("MissionsActive") end
    local o = K.copy(m)
    o.p = 0
    u.took[args.id] = true
    u.active[#u.active + 1] = o
    LOG("%s takes %s (%s %s, level %d, %d %s)", name, m.id, tostring(m.src or ""), m.kind, m.lv, m.n, tostring(m.item or m.zone or ""))
    K.Balance.mission("take", name, m)
end
function M.CMD.mDrop(p, name, args, d)
    local u = M.of(d, name)
    local m, i = find(u.active, args.id)
    if not m then return "IGUI_TWID_Why_misgone" end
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
    local inv = call(p, "getInventory")
    if not inv then return "IGUI_TWID_Why_unknown" end
    -- first off the list, then the things: never paid twice
    table.remove(u.active, i)
    u.n = (u.n or 0) + 1
    local got = {}
    for _, q in ipairs(M.rewardOf(m)) do
        local n = 0
        for _ = 1, q[2] do
            local ok, it = pcall(inv.AddItem, inv, q[1])
            if not ok or not it then K.logOnce("reward:" .. q[1], "Missions", "reward %s of level %d does not exist: look at the mission or the sandbox text", q[1], m.lv); break end
            if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
            n = n + 1
        end
        if n > 0 then K.Balance.given(q[1], n) end
        got[#got + 1] = q[1] .. " " .. string.format("%.0f", n)
    end
    LOG("%s gets the reward of %s (%s, level %d): %s", name, m.id, m.kind, m.lv, table.concat(got, ", "))
    K.Balance.mission("paid", name, m)
    K.Server.say(p, "IGUI_TWID_Msg_mispaid")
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
    if st.me and t.inAt then st.me.ms, st.me.kills, st.me.nms, st.me.comp, st.me.night = now - t.inAt, t.kills or 0, t.nms or 0, t.comp, M.night() end
    st.stat = d.stat[name]
    if not M.on() then return end
    st.mis = { active = u and u.active or {}, n = u and u.n or 0, left = d.board and d.board.endsAt - now or 0, list = {} }
    for _, m in ipairs(d.board and d.board.list or {}) do
        local o = K.copy(m)
        o.took = u and u.took[m.id] or nil
        st.mis.list[#st.mis.list + 1] = o
    end
    if wants(d, name, "scout") then
        for _, q in ipairs(st.areas) do
            q.marks = {}
            for _, k in ipairs(d.areas[q.id].marks or {}) do if not (k.by and k.by[name]) then q.marks[#q.marks + 1] = { x = k.x, y = k.y } end end
        end
    end
end
if Events and Events.OnZombieDead then Events.OnZombieDead.Add(function(z) M.onKill(z) end) end

return M
