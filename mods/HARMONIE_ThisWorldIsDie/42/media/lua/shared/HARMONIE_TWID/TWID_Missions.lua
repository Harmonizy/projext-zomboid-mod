--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.5.0: missions of the colony
-- (shared file; decides only where the world lives)
--
-- One board for everybody, new every MissionHours real hours. A player takes
-- up to MissionsActive of them in the colony, does them on trips and gets
-- the reward in the colony. A taken one has no time limit and survives death.
--   hunt   kill n zombies while in an area      (the party there helps)
--   scout  reach n marked points of open areas  (the party there helps)
--   time   n minutes inside on one trip, and home by a way out
--   quiet  the same without a kill of your own
--   zone   home by a way out from an area of that kind after n minutes
--   bring  hand over n things of one type in the colony
-- What is wanted and the rewards of the three levels are sandbox texts:
-- "Base.TinnedBeans 2/Base.GasmaskFilter 1".
--
-- Store: d.board = { at, endsAt, list = { mission } }
--   d.mis[user] = { active = { mission + p, done }, took = { [id] = true }, n }
--   d.stat[user] = { trips, home, dead, ms, kills }
--   a.marks = { { x, y, ok, by = { [user] = true } } }
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Missions = K.Missions or {}
local M = K.Missions
local function LOG(fmt, ...) K.log("Missions", fmt, ...) end
M.KINDS = { "hunt", "scout", "bring", "time", "quiet", "zone" }
M.N = { hunt = { { 8, 15 }, { 20, 35 }, { 45, 70 } }, scout = { { 2, 3 }, { 4, 6 }, { 7, 9 } }, time = { { 15, 15 }, { 30, 30 }, { 45, 45 } },
    quiet = { { 8, 8 }, { 15, 15 }, { 25, 25 } }, zone = { { 10, 10 }, { 10, 10 }, { 10, 10 } } }
M.LEVELS = { 1, 1, 2, 2, 3, 3, 1, 2, 3, 2 }     -- of the offers of one board
M.MARKS, M.REACH = 3, 6
M.touched = M.touched or {}

function M.on() return K.on("Enabled") and K.on("Missions") end
-- a sandbox text -> { { type, count } }
function M.items(name)
    local t = SandboxVars and SandboxVars[K.SV]
    local s = tostring(t and t[name] or K.svDefaults[name])
    local out = {}
    for part in s:gmatch("[^/;,]+") do
        local ft, n = part:match("([%w_]+%.[%w_]+)%s*(%d*)")
        if ft then out[#out + 1] = { ft, K.clamp(tonumber(n) or 1, 1, 100) } end
    end
    return out
end
function M.reward(lv) return M.items("MissionReward" .. string.format("%.0f", lv)) end
function M.inTrip(t) return t ~= nil and t.dir == "out" and (t.stage == "in" or t.stage == "guard") end

-- ------------------------------------------------------------------ the board
function M.make(kind, lv)
    if kind == "zone" and lv < 2 then lv = 2 end
    local m = { kind = kind, lv = lv }
    if kind == "bring" then
        local l = M.items("MissionWanted" .. string.format("%.0f", lv))
        if #l == 0 then return M.make("hunt", lv) end
        local q = l[K.rand(1, #l)]
        m.item, m.n = q[1], q[2]
    else m.n = K.rand(M.N[kind][lv][1], M.N[kind][lv][2]) end
    if kind == "zone" then m.zone = lv == 3 and "danger" or "contaminated" end
    return m
end
function M.roll(d, now)
    local deck, list = {}, {}
    for i = 1, K.num("MissionOffers") do
        if #deck == 0 then for _, k in ipairs(M.KINDS) do deck[#deck + 1] = k end end
        local m = M.make(table.remove(deck, K.rand(1, #deck)), M.LEVELS[(i - 1) % #M.LEVELS + 1])
        d.seq = d.seq + 1
        m.id = "m" .. string.format("%.0f", d.seq)
        list[#list + 1] = m
    end
    table.sort(list, function(a, b) if a.lv ~= b.lv then return a.lv < b.lv end return tonumber(a.id:sub(2)) < tonumber(b.id:sub(2)) end)
    d.board = { at = now, endsAt = now + K.num("MissionHours") * 3600000, list = list }
    for _, u in pairs(d.mis) do u.took = {} end
    LOG("new board: %d missions for %d h", #list, K.num("MissionHours"))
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
    LOG("%s has done %s (%s, level %d)", name, m.id, m.kind, m.lv)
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
    for _, who in ipairs(M.group(d, name, t.area)) do
        for _, m in ipairs(d.mis[who] and d.mis[who].active or {}) do if m.kind == "hunt" and not m.done then add(d, who, m, 1) end end
    end
end
local function wants(d, name, kind)
    for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do if m.kind == kind and not m.done then return m end end
    return nil
end
function M.scout(d, name, p, t)
    local a = d.areas[t.area]
    for _, q in ipairs(a and a.marks or {}) do
        if K.dist(p:getX(), p:getY(), q.x + 0.5, q.y + 0.5) <= M.REACH then
            for _, who in ipairs(M.group(d, name, t.area)) do
                q.by = q.by or {}
                local m = not q.by[who] and wants(d, who, "scout")
                if m then q.by[who] = true; add(d, who, m, 1) end
            end
        end
    end
end
-- home by a way out, before the trip is written into the log
function M.onHome(d, name, t)
    if not M.on() or not t.inAt then return end
    local min = (K.nowMs() - t.inAt) / 60000
    local a = d.areas[t.area]
    for _, m in ipairs(d.mis[name] and d.mis[name].active or {}) do
        if not m.done and min >= m.n and (m.kind == "time" or m.kind == "quiet" and (t.kills or 0) == 0 or m.kind == "zone" and a and a.cfg.kind == m.zone) then
            M.finish(name, m)
            t.mis = (t.mis or 0) + 1
        end
    end
end
function M.stat(d, name, t, why)
    if not t.inAt then return end
    local s = d.stat[name] or { trips = 0, home = 0, dead = 0, ms = 0, kills = 0 }
    d.stat[name] = s
    s.trips, s.ms, s.kills = s.trips + 1, s.ms + K.nowMs() - t.inAt, s.kills + (t.kills or 0)
    if why == "home" then s.home = s.home + 1 elseif why == "dead" then s.dead = s.dead + 1 end
end
function M.tick(d, now, map)
    if M.on() then
        if not d.board or now >= d.board.endsAt then M.roll(d, now) end
        for name, t in pairs(d.people) do
            local p = map[name]
            if p and M.inTrip(t) then M.scout(d, name, p, t) end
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
    LOG("%s takes %s (%s, level %d, %d %s)", name, m.id, m.kind, m.lv, m.n, tostring(m.item or m.zone or ""))
end
function M.CMD.mDrop(p, name, args, d)
    local u = M.of(d, name)
    local m, i = find(u.active, args.id)
    if not m then return "IGUI_TWID_Why_misgone" end
    table.remove(u.active, i)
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
    for _, q in ipairs(M.reward(m.lv)) do
        local n = 0
        for _ = 1, q[2] do
            local ok, it = pcall(inv.AddItem, inv, q[1])
            if not ok or not it then K.logOnce("reward:" .. q[1], "Missions", "reward %s of level %d does not exist: look at the sandbox text", q[1], m.lv); break end
            if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
            n = n + 1
        end
        got[#got + 1] = q[1] .. " " .. string.format("%.0f", n)
    end
    LOG("%s gets the reward of %s (%s, level %d): %s", name, m.id, m.kind, m.lv, table.concat(got, ", "))
    K.Server.say(p, "IGUI_TWID_Msg_mispaid")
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
    if st.me and t.inAt then st.me.ms, st.me.kills = now - t.inAt, t.kills or 0 end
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
