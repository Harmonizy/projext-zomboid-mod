--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.7: the deciding side (shared file; it
-- acts only where the world lives: single player here, MP the server)
--
-- Store: global ModData "HARMONIE_TWID" = {
--   areas   = { [id] = { id, name, x, y, cfg, openedAt, endsAt (ms), by, outfits, done, left } },
--   cleanup = { [id] = a closed area, until its last zombies are gone },
--   presets = { [id] = { id, name, x, y, cfg, locks, ranges, by } },
--   colony  = { x, y, w, h, px, py }      px, py = where people arrive
--   rad     = { [user] = { v } }, sky     (TWID_Radiation, TWID_Sky)
--   board, mis, stat                      (TWID_Missions)
--   pts, shop                             (TWID_Shop)
--   bunkers = { every block built under the ground and not yet taken away }
--   log, bal                              (TWID_Balance)
--   own, moff                             (missions made by admins, TWID_Missions)
--   people  = { [user] = trip }, hist = { [user] = { ... } } }
--
-- A trip: { dir = "out" | "back", stage, area, to = {x,y,z}, from = {x,y,z}, n }
--   go     the client was told to move there (told again every 4 s)
--   prep   it stands there: find a free square, make the zombies around
--   ready  "press anywhere"
--   guard  (out) pressed: moves freely, protected for a few seconds
--   in     (out) in the area
-- Not there after 5 min -> back to where the trip began. Ready but nobody
-- presses for 10 min -> back to the colony, the seat is free (sandbox).
--
-- Time is up: an area with people in it stays for OvertimeMinutes more
-- (a.over, severe radiation), then the rest is brought back.
-- a.opensAt: before it nobody can travel there (cfg.delay); cfg.entry = how
-- long the gate stays open; a.set = "open" | "shut" by an admin (K.gate).
-- a.desc / a.tpl = the story of the place (own words / of a ready made one).
-- a.exits = { { x, y, ok } }: one can only leave there (cfg.exits 0 = anywhere).
--   Standing there for ReturnSeconds brings home (S.homing), nothing to press.
--   Who arrives on one has to walk away first, or asks for it ("home").
-- a.hots  = { { x, y, r } }: hot spots, shown to admins only
--
-- Client -> server: hello, state, travel {area}, cancel, hatch {dir}, core, home, loaded {n}, enter,
--   attacked, invite {who}, accept {id}, decline {id}, leave, kick {who},
--   ready {on}, mTake / mDrop / mGive / mClaim {id}, mMode {mode},
--   shop, sBuy {id}, admin {op, ...}
-- Server -> client: state, presets, missions, balance, homing {ms}, go, ready, entered, freed, shield, msg, note, rad, jump
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_Zombies"
require "HARMONIE_TWID/TWID_Balance"
require "HARMONIE_TWID/TWID_Radiation"
require "HARMONIE_TWID/TWID_Sky"
require "HARMONIE_TWID/TWID_Loot"
require "HARMONIE_TWID/TWID_Cars"
require "HARMONIE_TWID/TWID_Missions"
require "HARMONIE_TWID/TWID_Bunker"
require "HARMONIE_TWID/TWID_Templates"
require "HARMONIE_TWID/TWID_Protect"
local K = HARMONIE_TWID
local call = K.call
local Z = K.Zombies
K.Server = K.Server or {}
local S = K.Server
local function LOG(fmt, ...) K.log("Server", fmt, ...) end

S.RESEND_MS = 4000
S.PREP_MIN_MS, S.PREP_MAX_MS = 2500, 20000
S.OFFLINE_SEAT_MS = 10 * 60000
S.parties = S.parties or {}      -- { [id] = { id, leader, members = { names }, ready = { [name] = true } } }
S.invites = S.invites or {}      -- { [name] = { [party id] = { by, at } } }
S.partySeq = S.partySeq or 0

-- ------------------------------------------------------------------ store and net
function S.store()
    local d
    if ModData then d = ModData.getOrCreate("HARMONIE_TWID") else S.mem = S.mem or {}; d = S.mem end
    if not d.v then d.v = 2 end
    for _, k in ipairs({ "areas", "cleanup", "presets", "people", "hist", "rad", "mis", "stat", "bunkers", "log", "own", "moff", "pts", "colonies", "homes", "born" }) do if type(d[k]) ~= "table" then d[k] = {} end end
    if d.v < 2 then
        -- areas from 0.1.0 had no ways out and no hot spots
        for _, a in pairs(d.areas) do a.cfg = K.cleanCfg(a.cfg); a.cfg.exits, a.cfg.hot, a.exits, a.hots = 0, 0, {}, {} end
        d.v = 2
    end
    if d.v < 3 then
        -- 0.9.5, the owner: every mission of the book may be drawn, whatever was switched off before
        for _, q in ipairs(K.Missions.BOOK) do d.moff[q.id] = nil end
        d.v = 3
    end
    d.seq = d.seq or 0
    -- up to 0.8.1 there was only one colony
    if d.colony then
        local c = d.colony
        c.id, c.name, c.n = "c0", "Colony", 0
        d.colonies.c0, d.main, d.colony = c, "c0", nil
        LOG("the colony of an older version is the first of the list now")
    end
    return d
end
local function newId(prefix)
    local d = S.store()
    d.seq = d.seq + 1
    return prefix .. string.format("%.0f", d.seq)
end
function K.toServer(p, command, args)
    if isClient and isClient() then sendClientCommand(p, K.NET, command, args or {})
    else S.handle(p, command, args or {}) end
end
function K.toClient(p, command, args)
    if isServer and isServer() then
        if p then sendServerCommand(p, K.NET, command, args or {}) end
    elseif K.Client and K.Client.handle then K.Client.handle(command, args or {}) end
end
local function say(p, key, a1, a2, bad) K.toClient(p, "msg", { key = key, a1 = a1 and tostring(a1), a2 = a2 and tostring(a2), bad = bad == true }) end
S.say = say
-- everybody online by name (SP: the one player)
function S.online()
    local out, list = {}, {}
    if isServer and isServer() then
        local ps = getOnlinePlayers and getOnlinePlayers()
        for i = 0, (ps and ps:size() or 0) - 1 do
            local p = ps:get(i)
            if p then out[K.nameOf(p)] = p; list[#list + 1] = p end
        end
    else
        local p = getSpecificPlayer and getSpecificPlayer(0)
        if p then out[K.nameOf(p)] = p; list[1] = p end
    end
    return out, list
end
function S.note(key, a1, a2, bad)
    local _, list = S.online()
    for _, p in ipairs(list) do K.toClient(p, "note", { key = key, a1 = a1 and tostring(a1), a2 = a2 and tostring(a2), bad = bad == true }) end
end

-- ------------------------------------------------------------------ protection: zombies do not see
-- Only unseen, never invulnerable (owner 2026-12-26: that can heal wounds and
-- brings other bugs).
-- The same call is made on the server's copy and by every client on its own
-- copy ("shield"), because zombies near a player are moved by the clients.
-- In multiplayer the game may refuse ghost mode for who has no right to it
-- (Capability ToggleInvisibleHimself: everybody but admins), without an error.
-- others = p is somebody else's copy on this client: there it is forced. Never
-- forced on the own player or on the server: the game's anti-cheat looks at it.
-- The own client then makes the zombies forget (C.forget).
K.shielded = K.shielded or {}      -- [name] = { ghost } as it was before
function K.setShield(p, on, others)
    if not p then return end
    local name = K.nameOf(p)
    local was = K.shielded[name]
    if on then
        if not was then
            was = { ghost = call(p, "isGhostMode") == true }
            K.shielded[name] = was
        end
        if not call(p, "isGhostMode") then call(p, "setGhostMode", true) end
        if others and not call(p, "isGhostMode") then was.forced = true; call(p, "setGhostMode", true, true) end
    elseif was then
        if was.forced then call(p, "setGhostMode", was.ghost, true) else call(p, "setGhostMode", was.ghost) end
        K.shielded[name] = nil
    end
end
-- after a new login the game may have saved the flags: off, whatever was before
function K.dropShield(p)
    if not p then return end
    K.shielded[K.nameOf(p)] = nil
    -- left over from a version before 0.9.3
    if call(p, "isInvulnerable") == true and not K.isAdmin(p) then call(p, "setInvulnerable", false) end
    call(p, "setGhostMode", false)
end
function S.shield(name, t, on)
    if (t.shield == true) == (on == true) then return end
    t.shield = on
    local map, list = S.online()
    K.setShield(map[name], on)
    for _, p in ipairs(list) do K.toClient(p, "shield", { who = name, on = on }) end
end

-- ------------------------------------------------------------------ people in an area
function S.seats(areaId)
    local n = 0
    for _, t in pairs(S.store().people) do if t.area == areaId and t.dir == "out" and t.seat then n = n + 1 end end
    return n
end
function S.partyOf(name)
    for _, q in pairs(S.parties) do
        for i, m in ipairs(q.members) do if m == name then return q, i end end
    end
    return nil
end
local function history(name, t, why)
    local h, r = S.store().hist, S.store().rad[name]
    K.Missions.stat(S.store(), name, t, why)
    K.Balance.trip(S.store(), name, t, why)
    K.Missions.endTrip(S.store(), name)
    h[name] = h[name] or {}
    local l = h[name]
    table.insert(l, 1, { name = t.areaName, at = K.nowMs(), ms = t.inAt and K.nowMs() - t.inAt or 0, why = why, k = t.kills or 0, m = t.mis or 0, r = r and math.floor(r.v) or 0 })
    while #l > 30 do table.remove(l) end
end

-- ------------------------------------------------------------------ trips
local function sendGo(name, t, p)
    t.sentAt = K.nowMs()
    if p then K.toClient(p, "go", { dir = t.dir, x = t.to.x, y = t.to.y, z = t.to.z or 0, n = t.n, name = t.areaName, why = t.why, stage = t.stage }) end
end
local function moveTo(name, t, x, y, z, p)
    t.to = { x = math.floor(x), y = math.floor(y), z = math.floor(z or 0) }
    t.n = (t.n or 0) + 1
    t.stage, t.loaded, t.prepAt = "go", false, nil
    sendGo(name, t, p)
end
-- the colonies in the order they were made
function S.colonies()
    local l = {}
    for _, c in pairs(S.store().colonies) do l[#l + 1] = c end
    table.sort(l, function(a, b) return a.n < b.n end)
    return l
end
-- where this person belongs: the colony they were in last, else the main one
function S.colonyOf(name)
    local d = S.store()
    return d.colonies[d.homes[name] or ""] or d.colonies[d.main or ""] or S.colonies()[1]
end
function S.home(name)
    local c = S.colonyOf(name)
    if c then return c.px or c.x, c.py or c.y, c.pz or 0 end
    return nil
end
-- why: home, closed, idle, loadfail, relog, admin, cancel. origin = back to where the trip began
function S.sendBack(name, t, why, origin)
    local map = S.online()
    local p = map[name]
    local x, y, z = S.home(name)
    if origin or not x then x, y, z = t.from.x, t.from.y, t.from.z end
    LOG("%s goes back (%s) from %s, stage %s, to %d,%d", name, tostring(why), tostring(t.areaName), tostring(t.stage), x, y)
    if why == "home" then K.Missions.onHome(S.store(), name, t) end
    if why ~= "cancel" then history(name, t, why) end
    t.homeAt = nil
    t.dir, t.why, t.seat, t.inAt, t.guardUntil, t.fix, t.landOk = "back", why, false, nil, nil, 0, nil
    t.at, t.readyAt = K.nowMs(), nil
    S.shield(name, t, true)
    moveTo(name, t, x, y, z, p)
    S.dirty = true
end
-- the trip is over: free to go
function S.finish(name, t, key, bad)
    local p = S.online()[name]
    S.shield(name, t, false)
    S.store().people[name] = nil
    -- a new character is done only when it really stands in the colony
    if t.why == "born" and not bad then S.store().born[name] = t.h or 0 end
    K.toClient(p, "freed", {})
    if key and p then say(p, key, nil, nil, bad) end
    LOG("%s: trip over (%s)", name, tostring(t.why))
    S.dirty = true
end
-- ------------------------------------------------------------------ to a colony: a new life, or from one to another
-- d.born[name] = "new" (died, or on the way for the first time), or the hours
-- this character had lived when it last came in
S.NEW_HOURS = 1
function S.toColony(p, name, c, why, hours)
    local t = {
        dir = "back", why = why, areaName = c.name, at = K.nowMs(), seat = false, n = 0, fix = 0, h = hours,
        from = { x = math.floor(p:getX()), y = math.floor(p:getY()), z = math.floor(p:getZ()) },
    }
    S.store().people[name] = t
    S.shield(name, t, true)
    moveTo(name, t, c.px, c.py, c.pz or 0, p)
    LOG("%s goes to the colony \"%s\" (%s)", name, c.name, why)
    S.dirty = true
end
-- is this a character that has not been in the world before?
function S.isNew(name, hours)
    local was = S.store().born[name]
    if was == "new" then return true end
    return hours ~= nil and hours < S.NEW_HOURS and (was == nil or hours < was)
end
function S.checkBorn(p, name, hours)
    local d = S.store()
    if call(p, "isDead") then return end
    if not K.on("Enabled") or not K.on("SpawnInColony") or not S.colonyOf(name) then d.born[name] = hours or 0; return end
    if not S.isNew(name, hours) then d.born[name] = hours or d.born[name]; return end
    local t = d.people[name]
    if t and t.why == "born" then return end
    if t then S.onDeath(p) end      -- the one before died unseen
    d.born[name] = "new"
    S.toColony(p, name, S.colonyOf(name), "born", hours)
end
function S.colonyGo(p, name, id)
    local c = S.store().colonies[id or ""]
    if not K.on("Enabled") or not K.on("ColonyTravel") then return say(p, "IGUI_TWID_Why_off", nil, nil, true) end
    if not c then return say(p, "IGUI_TWID_Why_nocolony", nil, nil, true) end
    local why = S.cannotGo(p, name)
    if why then return say(p, "IGUI_TWID_Why_" .. why, name, nil, true) end
    if K.inColony(c, p:getX(), p:getY()) then return say(p, "IGUI_TWID_Why_there", nil, nil, true) end
    S.toColony(p, name, c, "colony")
end
-- The emergency way home, for who is outside of every colony without a trip:
-- a way back that did not load, or a server that crashed and forgot the trip
-- (the game keeps the place of the player, but the trip was not saved yet).
-- Stand still for a while; nobody can be stuck out there.
S.RESCUE_MS = 30000
S.rescue = S.rescue or {}
function S.rescueStop(name, p)
    if not S.rescue[name] then return end
    S.rescue[name] = nil
    if p then K.toClient(p, "homing", {}) end
end
function S.rescueStart(p, name)
    if S.rescue[name] then return S.rescueStop(name, p) end
    if not K.on("Enabled") then return say(p, "IGUI_TWID_Why_off", nil, nil, true) end
    if not S.colonyOf(name) then return say(p, "IGUI_TWID_Why_nocolony", nil, nil, true) end
    if call(p, "isDead") then return end
    if call(p, "getVehicle") then return say(p, "IGUI_TWID_Why_vehicle", name, nil, true) end
    if K.colonyAt(S.store().colonies, p:getX(), p:getY()) then return say(p, "IGUI_TWID_Why_there", nil, nil, true) end
    S.rescue[name] = { x = p:getX(), y = p:getY(), at = K.nowMs() + S.RESCUE_MS }
    K.toClient(p, "homing", { ms = S.RESCUE_MS })
    LOG("%s waits for the emergency way home at %.0f,%.0f", name, p:getX(), p:getY())
end
function S.rescueTick(map, now)
    for _, name in ipairs(K.keys(S.rescue)) do
        local q, p = S.rescue[name], map[name]
        if not p then S.rescue[name] = nil
        elseif S.store().people[name] or call(p, "isDead") or call(p, "getVehicle") or not S.colonyOf(name) then S.rescueStop(name, p)
        elseif K.dist(p:getX(), p:getY(), q.x, q.y) > 1.5 then
            S.rescueStop(name, p)
            say(p, "IGUI_TWID_Msg_rescuemoved", nil, nil, true)
        elseif now >= q.at then
            S.rescueStop(name, p)
            S.toColony(p, name, S.colonyOf(name), "rescue")
        end
    end
end
-- the colony somebody was in last is where they come back to
function S.homesTick(map)
    local d = S.store()
    for name, p in pairs(map) do
        local dead = call(p, "isDead") == true
        if dead then d.born[name] = "new" end      -- however the death was noticed
        local c = not dead and not d.people[name] and K.colonyAt(d.colonies, p:getX(), p:getY())
        if c and d.homes[name] ~= c.id then d.homes[name] = c.id; S.dirty = true end
    end
end
-- may this person leave now? -> nil or the reason
function S.cannotGo(p, name)
    if not p then return "offline" end
    if call(p, "isDead") then return "dead" end
    if S.store().people[name] then return "away" end
    if call(p, "getVehicle") then return "vehicle" end
    local l = S.store().colonies
    if K.countOf(l) > 0 and K.on("TravelFromColonyOnly") and not K.isAdmin(p) and not K.colonyAt(l, p:getX(), p:getY()) then return "notcolony" end
    return nil
end
-- a landing point far from the people who are there already
function S.pickPoint(a)
    if a.bk then return a.x, a.y end      -- first to the ground above it
    local others = {}
    for _, t in pairs(S.store().people) do if t.area == a.id and t.dir == "out" and t.to then others[#others + 1] = t.to end end
    for name, p in pairs(S.online()) do
        local t = S.store().people[name]
        if t and t.area == a.id and t.stage == "in" then others[#others + 1] = { x = p:getX(), y = p:getY() } end
    end
    local bx, by, best = nil, nil, -1
    for _ = 1, 24 do
        local x, y = K.randomTile(a)
        local d = 99999
        for _, o in ipairs(others) do d = math.min(d, K.dist(x, y, o.x, o.y)) end
        if d > best then bx, by, best = x, y, d end
        if best >= 80 then break end
    end
    return bx, by
end
function S.travel(p, areaId)
    local d, name = S.store(), K.nameOf(p)
    if not K.on("Enabled") then return say(p, "IGUI_TWID_Why_off", nil, nil, true) end
    local a = d.areas[areaId]
    if not a then return say(p, "IGUI_TWID_Why_closed", nil, nil, true) end
    local gate = K.gate(a, K.nowMs())
    if gate ~= "open" then return say(p, gate == "soon" and "IGUI_TWID_Why_soon" or "IGUI_TWID_Why_shut", nil, nil, true) end
    if a.bk and a.bk.bad then return say(p, "IGUI_TWID_Why_nobunker", nil, nil, true) end
    if a.endsAt - K.nowMs() < 60000 then return say(p, "IGUI_TWID_Why_late", nil, nil, true) end
    local q = S.partyOf(name)
    local group = q and q.members or { name }
    if q and #group > 1 and q.leader ~= name then return say(p, "IGUI_TWID_Why_leader", q.leader, nil, true) end
    local map = S.online()
    for _, m in ipairs(group) do
        local why = S.cannotGo(map[m], m)
        if why then return say(p, "IGUI_TWID_Why_" .. why, m, nil, true) end
        if #group > 1 and m ~= q.leader and not q.ready[m] then return say(p, "IGUI_TWID_Why_notready", m, nil, true) end
    end
    if S.seats(a.id) + #group > a.cfg.people then return say(p, "IGUI_TWID_Why_full", a.cfg.people - S.seats(a.id), nil, true) end
    local x, y = S.pickPoint(a)
    local around = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 }, { -1, 0 }, { 0, -1 }, { -1, -1 }, { 1, -1 }, { -1, 1 } }
    for i, m in ipairs(group) do
        local mp = map[m]
        local o = around[i] or { i - 9, 2 }
        local t = {
            dir = "out", area = a.id, areaName = a.name, at = K.nowMs(), seat = true, n = 0, fix = 0, with = #group,
            from = { x = math.floor(mp:getX()), y = math.floor(mp:getY()), z = math.floor(mp:getZ()) },
        }
        d.people[m] = t
        S.shield(m, t, true)
        moveTo(m, t, x + o[1], y + o[2], 0, mp)
    end
    if q then q.ready = {} end
    LOG("%s travels to %s (%s) with %d in the group, landing at %d,%d", name, a.name, a.id, #group, x, y)
    S.dirty = true
end
-- a free square near the wanted one; nobody else of the group lands on it
function S.freeSquare(name, t, a)
    local taken = {}
    for m, o in pairs(S.store().people) do
        if m ~= name and o.to and o.stage ~= "in" then taken[o.to.x .. ":" .. o.to.y] = true end
    end
    local x0, y0, z0 = t.to.x, t.to.y, t.to.z or 0
    for r = 0, 30 do
        for dx = -r, r do
            for dy = -r, r do
                if math.max(math.abs(dx), math.abs(dy)) == r then
                    local x, y = x0 + dx, y0 + dy
                    if not taken[x .. ":" .. y] and (not a or K.inArea(a, x, y)) and Z.usable(Z.square(x, y, z0)) then return x, y, z0 end
                end
            end
        end
    end
    return nil
end
function S.arrived(p, t)
    return K.dist(p:getX(), p:getY(), t.to.x + 0.5, t.to.y + 0.5) < 1 and math.abs(p:getZ() - (t.to.z or 0)) < 0.9
        and Z.square(t.to.x, t.to.y, t.to.z or 0) ~= nil
end
-- back online: the time away does not count as time inside
function S.cameBack(t)
    if t.off then t.homeAt = nil end
    if t.off and t.inAt then t.inAt = t.inAt + K.nowMs() - t.off end
    t.off = nil
end
function S.step(name, t, p, now)
    local d = S.store()
    if not p then
        if not t.off then t.off = now; S.dirty = true; LOG("%s left the server, stage %s", name, tostring(t.stage)) end
        if t.seat and now - t.off > S.OFFLINE_SEAT_MS then t.seat = false; S.dirty = true end
        return
    end
    S.cameBack(t)
    if call(p, "isDead") then return S.onDeath(p) end
    local a = t.dir == "out" and d.areas[t.area] or nil
    if t.dir == "out" and not a then return S.sendBack(name, t, "closed") end
    if t.shield then K.setShield(p, true) end
    if t.stage == "go" or t.stage == "prep" then
        if now - t.at > K.num("LoadTimeoutMinutes") * 60000 then
            LOG("%s: loading not finished in time (stage %s, %s)", name, t.stage, t.dir)
            if t.dir == "out" then return S.sendBack(name, t, "loadfail", true) end
            return S.finish(name, t, "IGUI_TWID_Msg_backfail", true)
        end
    end
    if t.stage == "go" then
        if S.arrived(p, t) then t.stage, t.prepAt = "prep", now
        elseif now - (t.sentAt or 0) >= S.RESEND_MS then sendGo(name, t, p) end
    elseif t.stage == "prep" and a and a.bk and t.to.z >= 0 then
        -- above the bunker: wait until it is built, then down
        if a.bk.bad then return S.sendBack(name, t, "loadfail", true) end
        if not a.bk.built then
            if not S.arrived(p, t) then t.stage = "go" end
            return
        end
        local x, y, z = K.Bunker.spot(a.bk, 1, "up")
        return moveTo(name, t, x, y, z, p)
    elseif t.stage == "prep" then
        if not t.landOk then
            local x, y, z = S.freeSquare(name, t, a)
            if not x then
                t.fix = (t.fix or 0) + 1
                LOG("%s: no free square near %d,%d (try %d)", name, t.to.x, t.to.y, t.fix)
                if t.dir == "out" and t.fix <= 12 then
                    x, y = S.pickPoint(a)
                    return moveTo(name, t, x, y, 0, p)
                end
                t.landOk = true      -- the way back: an admin chose the place, take it as it is
            else
                t.landOk = true
                if x ~= t.to.x or y ~= t.to.y then return moveTo(name, t, x, y, z, p) end
            end
        end
        if not S.arrived(p, t) then t.stage = "go"; return end
        local spent = now - t.prepAt
        local zombies = not a or a.bk or (Z.ready(a, t.to.x, t.to.y) and K.Loot.ready(a, t.to.x, t.to.y)) or spent > S.PREP_MAX_MS
        if t.loaded and spent >= S.PREP_MIN_MS and zombies then
            t.stage, t.readyAt = "ready", now
            K.toClient(p, "ready", { n = t.n })
            LOG("%s is ready (%s) after %.1f s", name, t.dir, (now - t.at) / 1000)
            S.dirty = true
        elseif now - (t.sentAt or 0) >= S.RESEND_MS and not t.loaded then sendGo(name, t, p) end
    elseif t.stage == "ready" then
        if now - t.readyAt > K.num("IdleTimeoutMinutes") * 60000 then
            LOG("%s did not press for too long (%s)", name, t.dir)
            if t.dir == "out" then return S.sendBack(name, t, "idle") end
            return S.finish(name, t)
        end
    else
        if t.stage == "guard" and now >= (t.guardUntil or 0) then S.endGuard(name, t, "time") end
        S.homing(name, t, p, now, a)
    end
end
-- standing at a way out: the clock runs, and at its end the way home begins
function S.homing(name, t, p, now, a)
    if not a or #(a.exits or {}) == 0 then return end
    local _, far = K.nearExit(a, p:getX(), p:getY(), p:getZ())
    if far > K.EXIT_REACH + 1.5 and not t.homeArm then t.homeArm = true; S.dirty = true end
    if far > K.EXIT_REACH or not t.homeArm or t.stage ~= "in" then
        if t.homeAt then t.homeAt = nil; K.toClient(p, "homing", {}) end
        return
    end
    local ms = K.num("ReturnSeconds") * 1000
    if not t.homeAt then
        t.homeAt = now + ms
        K.toClient(p, "homing", { ms = ms })
    end
    if now >= t.homeAt then return S.sendBack(name, t, "home") end
end
function S.endGuard(name, t, why)
    if t.stage ~= "guard" then return end
    t.stage, t.guardUntil = "in", nil
    S.shield(name, t, false)
    LOG("%s: protection ended (%s)", name, why)
    S.dirty = true
end
function S.enter(p, name)
    local t = S.store().people[name]
    if not t or t.stage ~= "ready" then return end
    if t.dir == "back" then return S.finish(name, t, (t.why == "born" or t.why == "colony" or t.why == "rescue") and "IGUI_TWID_Msg_colony" or "IGUI_TWID_Msg_home") end
    local ms = K.num("ProtectSeconds") * 1000
    t.stage, t.inAt, t.guardUntil = "guard", K.nowMs(), K.nowMs() + ms
    K.Balance.entered(S.store(), name, t, p)
    K.toClient(p, "entered", { ms = ms })
    if ms <= 0 then S.endGuard(name, t, "none set") end
    S.dirty = true
end
function S.onDeath(p)
    if not K.authority() or not K.isPlayer(p) then return end
    local name = K.nameOf(p)
    local t = S.store().people[name]
    if t and t.why ~= "born" and t.why ~= "colony" and t.why ~= "rescue" then history(name, t, "dead") end
    S.store().born[name] = "new"
    K.Rad.clear(S.store(), name)
    if not t then return end
    S.shield(name, t, false)
    S.store().people[name] = nil
    K.toClient(p, "freed", { dead = true })
    LOG("%s died on a trip (%s, stage %s)", name, tostring(t.areaName), tostring(t.stage))
    S.dirty = true
end
-- a client came in (login, or a new character)
function S.hello(p, name, args)
    K.Rad.forget(name)
    S.checkBorn(p, name, args and tonumber(args.h) or nil)
    local t = S.store().people[name]
    if t then
        S.cameBack(t)
        if t.shield then t.shield = false; K.dropShield(p); K.toClient(p, "drop", {}) end
        if t.dir == "out" and (t.stage == "guard" or t.stage == "in") then
            t.stage, t.guardUntil, t.seat = "in", nil, true
            if not S.store().areas[t.area] then S.sendBack(name, t, "closed") end
        elseif t.dir == "out" then S.sendBack(name, t, "relog")
        else
            t.at = K.nowMs()
            S.shield(name, t, true)
            moveTo(name, t, t.to.x, t.to.y, t.to.z, p)
        end
        LOG("%s is back on the server, stage %s", name, tostring(t.stage))
    end
    -- who is protected right now
    for m, o in pairs(S.store().people) do if o.shield and m ~= name then K.toClient(p, "shield", { who = m, on = true }) end end
    S.push(p, name)
end

-- ------------------------------------------------------------------ areas
function S.openArea(by, args)
    local d = S.store()
    local a = { x = math.floor(tonumber(args.x) or -1), y = math.floor(tonumber(args.y) or -1), cfg = K.cleanCfg(args.cfg), name = K.cleanName(args.name), desc = K.cleanDesc(args.desc), tpl = K.Templates.id(args.tpl) }
    if a.x < 0 or a.y < 0 or a.x > 100000 or a.y > 100000 then return nil, "IGUI_TWID_Why_place" end
    if a.name == "" then return nil, "IGUI_TWID_Why_name" end
    a.auto = args.auto == true or nil
    local mine = 0
    for _, o in pairs(d.areas) do if not o.auto then mine = mine + 1 end end
    if not a.auto and mine >= K.MAX_AREAS then return nil, "IGUI_TWID_Why_many", K.MAX_AREAS end
    for _, o in pairs(d.areas) do if K.touch(a, o) then return nil, "IGUI_TWID_Why_touch", o.name end end
    for _, c in pairs(d.colonies) do if K.touch(a, c) then return nil, "IGUI_TWID_Why_touchcolony" end end
    a.id, a.by, a.openedAt = newId("a"), by, K.nowMs()
    a.opensAt = a.openedAt + a.cfg.delay * 60000
    a.endsAt = a.opensAt + a.cfg.minutes * 60000
    a.outfits, a.done, a.left, a.spawned = {}, {}, {}, 0
    a.exits, a.hots = K.spread(a, a.cfg.exits), K.spread(a, a.cfg.hot)
    a.marks = K.spread(a, K.Missions.MARKS)
    for _, h in ipairs(a.hots) do h.r = K.rand(8, 16) end
    d.areas[a.id] = a
    K.Bunker.start(a)
    if not a.bk then K.Cars.plan(a) end
    LOG("area %s \"%s\" opened by %s at %d,%d (%s %dx%d, %d min, %d people, up to %d zombies, %s, %d ways out, %d hot spots)", a.id, a.name, tostring(by), a.x, a.y, a.cfg.shape, a.cfg.w, a.cfg.h, a.cfg.minutes, a.cfg.people, K.zombieBudget(a.cfg), a.cfg.kind, #a.exits, #a.hots)
    K.Balance.add("open", by, { x = a.name, n = a.cfg.minutes, z = a.cfg.kind })
    if a.cfg.delay > 0 then S.note("IGUI_TWID_Note_soon", a.name, a.cfg.delay) else S.note("IGUI_TWID_Note_open", a.name, a.cfg.minutes) end
    S.dirty = true
    return a
end
function S.closeArea(id, why)
    local d = S.store()
    local a = d.areas[id]
    if not a then return false end
    d.areas[id] = nil
    d.cleanup[id] = { id = id, x = a.x, y = a.y, cfg = { shape = a.cfg.shape, w = a.cfg.w, h = a.cfg.h }, outfits = a.outfits or {}, at = K.nowMs() }
    LOG("area %s \"%s\" closed (%s), %d zombie(s) made in all", id, a.name, tostring(why), a.spawned or 0)
    K.Balance.add("close", nil, { x = a.name, n = a.nt or 0, k = a.nk or 0, d = a.nd or 0, zm = a.spawned or 0, ms = K.nowMs() - (a.opensAt or a.openedAt) })
    S.note("IGUI_TWID_Note_closed", a.name, nil, true)
    local inside = {}
    for name, t in pairs(d.people) do if t.dir == "out" and t.area == id then inside[#inside + 1] = name end end
    for _, name in ipairs(inside) do S.sendBack(name, d.people[name], "closed") end
    S.dirty = true
    return true
end

-- the time is up -> true when it stays a little for the people inside
function S.overtime(id, a, map, now)
    local d = S.store()
    local inside, late = 0, {}
    for name, t in pairs(d.people) do
        if t.dir == "out" and t.area == id then
            if (t.stage == "in" or t.stage == "guard") and map[name] then inside = inside + 1 else late[#late + 1] = name end
        end
    end
    local ms = K.num("OvertimeMinutes") * 60000
    if inside == 0 or now >= a.endsAt + ms then return false end
    if not a.over then
        a.over = true
        LOG("area %s \"%s\": time is up, %d still inside, %d min more", id, a.name, inside, K.num("OvertimeMinutes"))
        S.note("IGUI_TWID_Note_over", a.name, string.format("%.0f", K.num("OvertimeMinutes")), true)
        -- who is still on the loading screen (or offline) does not go in any more
        for _, name in ipairs(late) do S.sendBack(name, d.people[name], "closed") end
        S.dirty = true
    end
    return true
end
-- a way out is chosen before its ground is loaded: put it on a free square as soon as it is
function S.checkExits(a)
    S.settle(a, a.exits, "way out")
    S.settle(a, a.marks, "point to scout")
end
function S.settle(a, list, what)
    for _, e in ipairs(list or {}) do
        if not e.ok and Z.square(e.x, e.y, 0) then
            local bx, by
            for r = 0, 20 do
                for dx = -r, r do
                    for dy = -r, r do
                        if not bx and math.max(math.abs(dx), math.abs(dy)) == r and K.inArea(a, e.x + dx, e.y + dy) and Z.usable(Z.square(e.x + dx, e.y + dy, 0)) then bx, by = e.x + dx, e.y + dy end
                    end
                end
                if bx then break end
            end
            if bx then e.x, e.y, e.ok = bx, by, true
            else
                e.x, e.y = K.randomTile(a)
                LOG("area %s: a %s had no free ground, moved to %d,%d", a.id, what, e.x, e.y)
            end
            S.dirty = true
        end
    end
end
-- the clock of the gate: tell everybody when it moves
function S.gateTick(a, now)
    local g = K.gate(a, now)
    if a.gateWas and a.gateWas ~= g then
        LOG("area %s \"%s\": the gate is %s now", a.id, a.name, g)
        if g == "open" then S.note("IGUI_TWID_Note_open", a.name, string.format("%.0f", math.max(1, math.ceil((a.endsAt - now) / 60000))))
        elseif g == "shut" and not a.over then S.note("IGUI_TWID_Note_gateshut", a.name, nil, true) end
        S.dirty = true
    end
    a.gateWas = g
end
-- the game was paused (single player): that time does not count anywhere
S.PAUSE_MS = 3000
function S.skip(gap)
    local d = S.store()
    LOG("%.0f s of pause do not count", gap / 1000)
    local function shift(o, keys) for _, k in ipairs(keys) do if type(o[k]) == "number" then o[k] = o[k] + gap end end end
    for _, a in pairs(d.areas) do
        shift(a, { "openedAt", "opensAt", "endsAt" })
        for _, k in ipairs(K.keys(a.done)) do a.done[k] = a.done[k] + gap end
    end
    for _, t in pairs(d.people) do shift(t, { "at", "readyAt", "sentAt", "prepAt", "inAt", "guardUntil", "off", "homeAt" }) end
    S.dirty = true
end
-- may this person leave the area here? -> true, or false and the tiles to go
function S.atExit(p, t)
    local a = S.store().areas[t.area]
    if not a or #(a.exits or {}) == 0 or K.isAdmin(p) then return true end
    local _, far = K.nearExit(a, p:getX(), p:getY(), p:getZ())
    return far <= K.EXIT_REACH, far
end

-- ------------------------------------------------------------------ party
local function disband(q) S.parties[q.id] = nil; for _, l in pairs(S.invites) do l[q.id] = nil end end
function S.dropMember(name, why)
    local q, i = S.partyOf(name)
    if not q then return end
    table.remove(q.members, i)
    q.ready[name] = nil
    if q.leader == name then q.leader = q.members[1] end
    LOG("%s left party %s (%s), %d stay", name, q.id, why, #q.members)
    if #q.members <= 1 then disband(q) end
    S.dirty = true
end
S.PARTY = {}
function S.PARTY.invite(p, name, args)
    local who = tostring(args.who or "")
    if who == name or not S.online()[who] then return say(p, "IGUI_TWID_Why_offline", who, nil, true) end
    if S.partyOf(who) then return say(p, "IGUI_TWID_Why_hasparty", who, nil, true) end
    local q = S.partyOf(name)
    if q and q.leader ~= name then return say(p, "IGUI_TWID_Why_leader", q.leader, nil, true) end
    if not q then
        S.partySeq = S.partySeq + 1
        q = { id = "p" .. string.format("%.0f", S.partySeq), leader = name, members = { name }, ready = {} }
        S.parties[q.id] = q
    end
    S.invites[who] = S.invites[who] or {}
    S.invites[who][q.id] = { by = name, at = K.nowMs() }
    say(p, "IGUI_TWID_Msg_invited", who)
    say(S.online()[who], "IGUI_TWID_Msg_invite", name)
end
function S.PARTY.accept(p, name, args)
    local inv = S.invites[name] and S.invites[name][args.id]
    local q = S.parties[args.id]
    if not inv or not q then return say(p, "IGUI_TWID_Why_invite", nil, nil, true) end
    if S.partyOf(name) then return say(p, "IGUI_TWID_Why_hasparty", name, nil, true) end
    q.members[#q.members + 1] = name
    S.invites[name] = nil
    say(S.online()[q.leader], "IGUI_TWID_Msg_joined", name)
end
function S.PARTY.decline(p, name, args) if S.invites[name] and args.id then S.invites[name][args.id] = nil end end
function S.PARTY.leave(p, name) S.dropMember(name, "left") end
function S.PARTY.kick(p, name, args)
    local q = S.partyOf(name)
    if q and q.leader == name and args.who ~= name and S.partyOf(args.who) == q then
        S.dropMember(args.who, "taken out")
        say(S.online()[args.who], "IGUI_TWID_Msg_kicked", nil, nil, true)
    end
end
function S.PARTY.ready(p, name, args) local q = S.partyOf(name); if q then q.ready[name] = args.on == true or nil end end
-- where the others are, for everybody in a party (TWID_Party.lua)
function S.matesTick(d, map)
    for _, q in pairs(S.parties) do
        local l = {}
        for _, m in ipairs(q.members) do
            local p, t = map[m], d.people[m]
            if p and #q.members > 1 then
                local e = { n = m, x = math.floor(p:getX()), y = math.floor(p:getY()), z = math.floor(p:getZ()), w = "out" }
                if t and t.stage ~= "in" and t.stage ~= "guard" then e.w = "travel"
                elseif t and t.dir == "out" then e.w, e.a = "area", t.areaName
                else
                    local c = K.colonyAt(d.colonies, e.x, e.y)
                    if c then e.w, e.a = "colony", c.name end
                end
                l[#l + 1] = e
            end
        end
        for _, m in ipairs(l) do
            local others = {}
            for _, o in ipairs(l) do if o ~= m then others[#others + 1] = o end end
            K.toClient(map[m.n], "mates", { l = others })
        end
    end
end
function S.partyTick(map, now)
    for _, qid in ipairs(K.keys(S.parties)) do
        local q = S.parties[qid]
        q.gone = q.gone or {}
        for i = #q.members, 1, -1 do
            local m = q.members[i]
            if m and not map[m] then
                q.gone[m] = q.gone[m] or now
                q.ready[m] = nil
                if now - q.gone[m] > 180000 then S.dropMember(m, "offline") end
            elseif m then q.gone[m] = nil end
        end
        -- a party of one waits only as long as an invitation is open
        if #q.members == 1 then
            local open = false
            for _, l in pairs(S.invites) do if l[q.id] then open = true end end
            if not open then disband(q); S.dirty = true end
        end
    end
    for _, who in ipairs(K.keys(S.invites)) do
        local l = S.invites[who]
        for _, id in ipairs(K.keys(l)) do if now - l[id].at > 90000 or not S.parties[id] then l[id] = nil; S.dirty = true end end
        if K.countOf(l) == 0 then S.invites[who] = nil end
    end
end

-- ------------------------------------------------------------------ admin
-- return true, or false + reason key + argument
S.ADMIN = {}
function S.ADMIN.open(p, args)
    args.auto = nil
    local a, why, a1 = S.openArea(K.nameOf(p), args)
    if not a then return false, why, a1 end
    return true
end
function S.ADMIN.close(p, args) return S.closeArea(args.id, "admin " .. K.nameOf(p)) end
function S.ADMIN.extend(p, args)
    local a = S.store().areas[args.id]
    local n = tonumber(args.min)
    if not a or not n then return false end
    n = K.clamp(math.floor(n), -720, 720)
    a.endsAt = math.max(K.nowMs() + 30000, a.endsAt + n * 60000)
    if a.endsAt - K.nowMs() > a.cfg.warn * 60000 then a.warned = nil end
    a.over = nil
    return true
end
-- the gate by hand: open now, shut, or by the clock again
function S.ADMIN.gate(p, args)
    local a = S.store().areas[args.id]
    if not a then return false end
    local now = K.nowMs()
    if args.set == "open" then
        a.set = "open"
        if a.opensAt and a.opensAt > now then a.opensAt, a.endsAt = now, now + a.cfg.minutes * 60000 end
    elseif args.set == "shut" then a.set = "shut" else a.set = nil end
    return true
end
-- straight to a place, without a trip. The client moves itself, as always.
function S.ADMIN.tp(p, args)
    local x, y, z = tonumber(args.x), tonumber(args.y), tonumber(args.z) or 0
    if not x or not y or x ~= x or y ~= y or x < 0 or y < 0 or x > 100000 or y > 100000 or z < -32 or z > 31 then return false end
    if S.store().people[K.nameOf(p)] and S.store().people[K.nameOf(p)].stage ~= "in" then return false, "IGUI_TWID_Why_away", K.nameOf(p) end
    K.toClient(p, "jump", { x = math.floor(x), y = math.floor(y), z = math.floor(z), far = true })
    return true
end
local function presetFrom(args)
    return {
        name = K.cleanName(args.name), desc = K.cleanDesc(args.desc), tpl = K.Templates.id(args.tpl), x = tonumber(args.x) and math.floor(args.x) or nil, y = tonumber(args.y) and math.floor(args.y) or nil,
        cfg = K.cleanCfg(args.cfg), locks = K.cleanLocks(args.locks), ranges = K.cleanRanges(args.ranges),
    }
end
function S.ADMIN.presetSave(p, args)
    local d = S.store()
    local q = presetFrom(args)
    if q.name == "" then return false, "IGUI_TWID_Why_name" end
    local id = args.id and d.presets[args.id] and args.id
    if not id then
        if K.countOf(d.presets) >= K.MAX_PRESETS then return false, "IGUI_TWID_Why_manypresets", K.MAX_PRESETS end
        id = newId("s")
    end
    q.id, q.by, q.at = id, K.nameOf(p), K.nowMs()
    d.presets[id] = q
    S.pushPresets(id, p)
    return true
end
function S.ADMIN.presetCopy(p, args)
    local d = S.store()
    local o = d.presets[args.id]
    if not o then return false end
    local q = K.copy(o)
    q.name = o.name .. " (2)"
    return S.ADMIN.presetSave(p, q.id and { name = q.name, desc = q.desc, tpl = q.tpl, x = q.x, y = q.y, cfg = q.cfg, locks = q.locks, ranges = q.ranges })
end
function S.ADMIN.presetDelete(p, args)
    local d = S.store()
    if not d.presets[args.id] then return false end
    d.presets[args.id] = nil
    S.pushPresets()
    return true
end
function S.ADMIN.colony(p, args)
    local x, y, w, h = tonumber(args.x), tonumber(args.y), tonumber(args.w), tonumber(args.h)
    if not x or not y or not w or not h then return false end
    local d = S.store()
    local old = args.id and d.colonies[args.id]
    if args.id and not old then return false, "IGUI_TWID_Why_nocolony" end
    if not old and K.countOf(d.colonies) >= K.MAX_COLONIES then return false, "IGUI_TWID_Why_manycolonies", K.MAX_COLONIES end
    local c = { x = math.floor(x), y = math.floor(y), w = K.clamp(math.floor(w), 10, 1000), h = K.clamp(math.floor(h), 10, 1000) }
    for _, o in pairs(d.colonies) do if o ~= old and K.touch(c, o) then return false, "IGUI_TWID_Why_touch", o.name end end
    for _, o in pairs(S.store().areas) do if K.touch(c, o) then return false, "IGUI_TWID_Why_touch", o.name end end
    local px, py = tonumber(args.px) or c.x, tonumber(args.py) or c.y
    if not K.inColony(c, px, py) then px, py = c.x, c.y end
    c.px, c.py, c.pz = math.floor(px), math.floor(py), math.floor(tonumber(args.pz) or 0)
    c.id = old and old.id or newId("c")
    c.n = old and old.n or d.seq
    c.name = K.cleanName(args.name)
    if c.name == "" then c.name = old and old.name or K.countOf(d.colonies) == 0 and "Colony" or "Colony " .. string.format("%.0f", K.countOf(d.colonies) + 1) end
    d.colonies[c.id] = c
    if not d.colonies[d.main or ""] then d.main = c.id end
    return true
end
-- who belonged there belongs to the main one now
function S.ADMIN.colonyClear(p, args)
    local d = S.store()
    if not d.colonies[args.id or ""] then return false, "IGUI_TWID_Why_nocolony" end
    d.colonies[args.id] = nil
    if d.main == args.id then d.main = S.colonies()[1] and S.colonies()[1].id or nil end
    return true
end
-- where new players begin
function S.ADMIN.colonyMain(p, args)
    if not S.store().colonies[args.id or ""] then return false, "IGUI_TWID_Why_nocolony" end
    S.store().main = args.id
    return true
end
function S.ADMIN.bring(p, args)
    local t = S.store().people[args.who]
    if not t or t.dir ~= "out" then return false end
    S.sendBack(args.who, t, "admin")
    return true
end
-- the radiation of somebody, or my own
function S.ADMIN.rad(p, args)
    if type(args.v) ~= "number" or args.v ~= args.v then return false end
    local who = args.who or K.nameOf(p)
    if type(who) ~= "string" or not S.online()[who] then return false end
    S.store().rad[who] = { v = K.clamp(args.v, 0, 100) }
    return true
end
-- for trying things out: a new board; my missions done
function S.ADMIN.missionRoll(p)
    if not S.store().board then return false, "IGUI_TWID_Why_off" end
    K.Missions.roll(S.store())
    return true
end
-- as at 6:00
function S.ADMIN.missionDay(p) K.Missions.newDay(S.store(), K.nowMs()); return true end
for _, op in ipairs({ "mSave", "mDelete", "mToggle", "mPut", "mPull" }) do S.ADMIN[op] = function(p, args) return K.Missions.ADMIN[op](S.store(), p, args) end end
for _, op in ipairs({ "sSave", "sDelete", "sPoints" }) do S.ADMIN[op] = function(p, args) return K.Shop.ADMIN[op](S.store(), p, args) end end
function S.ADMIN.balReset(p) K.Balance.reset(S.store()); return true end
function S.ADMIN.missionDone(p)
    local name = K.nameOf(p)
    for _, m in ipairs(K.Missions.of(S.store(), name).active) do K.Missions.finish(name, m) end
    return true
end
function S.ADMIN.dump(p)
    local d = S.store()
    for id, a in pairs(d.areas) do LOG("dump area %s \"%s\" %d,%d left %s seats %d zombies made %d loaded %d, containers %d things %d, vehicles %d", id, a.name, a.x, a.y, K.clock(a.endsAt - K.nowMs()), S.seats(id), a.spawned or 0, a.alive or 0, a.lootBoxes or 0, a.lootItems or 0, a.carsMade or 0) end
    for id, c in pairs(d.cleanup) do LOG("dump clean-up %s: %d kinds left", id, K.countOf(c.outfits)) end
    for n, t in pairs(d.people) do LOG("dump trip %s: %s %s area %s to %d,%d shield %s", n, t.dir, t.stage, tostring(t.area), t.to.x, t.to.y, tostring(t.shield)) end
    for n, r in pairs(d.rad) do LOG("dump radiation %s: %.1f", n, r.v) end
    for n, u in pairs(d.mis) do for _, m in ipairs(u.active) do LOG("dump mission %s: %s %s level %d, %d of %d%s", n, m.id, m.kind, m.lv, m.p or 0, m.n, m.done and ", done" or "") end end
    for id, q in pairs(S.parties) do LOG("dump party %s: %s", id, table.concat(q.members, ", ")) end
    return true
end

-- ------------------------------------------------------------------ what a client sees
function S.stateFor(p, name)
    local d, now = S.store(), K.nowMs()
    local st = { v = K.VERSION, areas = {}, colonies = S.colonies(), main = d.main, home = S.colonyOf(name) and S.colonyOf(name).id or nil, online = {}, invites = {}, hist = d.hist[name] or {} }
    for id, a in pairs(d.areas) do
        local gate, gateLeft = K.gate(a, now)
        local bk = K.Bunker.state(a)
        -- the plan of the rooms only for who is there
        if bk and not (d.people[name] and d.people[name].area == id) and not K.isAdmin(p) then bk.f = nil end
        st.areas[#st.areas + 1] = { gate = gate, gateLeft = gateLeft, set = a.set, desc = a.desc, tpl = a.tpl, bk = bk, id = id, name = a.name, x = a.x, y = a.y, cfg = a.cfg, left = a.endsAt - now, opened = now - a.openedAt, seats = S.seats(id),
            exits = a.exits, hots = K.isAdmin(p) and a.hots or nil, over = a.over, overLeft = a.over and a.endsAt + K.num("OvertimeMinutes") * 60000 - now or nil }
    end
    local t = d.people[name]
    if t then st.me = { dir = t.dir, stage = t.stage, area = t.area, name = t.areaName, guard = t.guardUntil and t.guardUntil - now or nil, arm = t.homeArm } end
    local map = S.online()
    for m in pairs(map) do st.online[#st.online + 1] = { m, S.partyOf(m) ~= nil, d.people[m] ~= nil } end
    local q = S.partyOf(name)
    if q then
        st.party = { id = q.id, leader = q.leader, list = {} }
        for _, m in ipairs(q.members) do
            local o = d.people[m]
            st.party.list[#st.party.list + 1] = { name = m, ready = q.ready[m] == true, online = map[m] ~= nil, stage = o and o.stage or nil, dir = o and o.dir or nil }
        end
    end
    for id, inv in pairs(S.invites[name] or {}) do st.invites[#st.invites + 1] = { id = id, by = inv.by } end
    K.Missions.state(st, d, name, now)
    st.pts = K.Shop.of(d, name)
    if K.isAdmin(p) then
        st.trips = {}
        for n, o in pairs(d.people) do st.trips[#st.trips + 1] = { n, o.dir, o.stage, o.areaName, o.off ~= nil } end
        st.people = {}
        for m in pairs(map) do st.people[#st.people + 1] = { m, d.rad[m] and math.floor(d.rad[m].v) or 0, K.Rad.live[m] and K.Rad.live[m].lv or 0, K.Shop.of(d, m) } end
        st.alive = {}
        for id, a in pairs(d.areas) do st.alive[id] = { a.spawned or 0, a.alive or 0, a.lootBoxes or 0, a.lootItems or 0, a.carsMade or 0 } end
    end
    return st
end
function S.push(p, name) K.toClient(p, "state", { st = S.stateFor(p, name or K.nameOf(p)) }) end
function S.pushAll()
    S.dirty, S.pushedAt = false, K.nowMs()
    local _, list = S.online()
    for _, p in ipairs(list) do S.push(p) end
end
-- the presets go to admins only; chosen = the one just saved, for the person who saved it
function S.pushPresets(chosen, by)
    local _, list = S.online()
    for _, p in ipairs(list) do if K.isAdmin(p) then S.sendPresets(p, p == by and chosen or nil) end end
end
function S.sendPresets(p, chosen)
    local l = {}
    for _, q in pairs(S.store().presets) do l[#l + 1] = q end
    table.sort(l, function(a, b) return a.name < b.name end)
    K.toClient(p, "presets", { list = l, chosen = chosen })
end

-- ------------------------------------------------------------------ commands
function S.admin(p, args)
    if not K.isAdmin(p) then
        LOG("%s asked for admin %s without the right", K.nameOf(p), tostring(args.op))
        return say(p, "IGUI_TWID_Why_admin", nil, nil, true)
    end
    if args.op == "presets" then return S.sendPresets(p) end
    if args.op == "missions" then return K.Missions.sendOwn(p) end
    if args.op == "balance" then return K.Balance.send(S.store(), p, args) end
    local fn = S.ADMIN[args.op]
    if not fn then return say(p, "IGUI_TWID_Why_unknown", nil, nil, true) end
    -- the name of an area, before it is gone
    local what = type(args.id) == "string" and (S.store().areas[args.id] or S.store().colonies[args.id])
    what = what and what.name
    local ok, good, why, a1 = pcall(fn, p, args)
    LOG("admin %s: %s %s -> %s", K.nameOf(p), tostring(args.op), tostring(args.id or args.name or args.who or ""), ok and tostring(good) .. " " .. tostring(why or "") or "ERROR " .. tostring(good))
    if ok and good and args.op ~= "open" then K.Balance.add("admin", K.nameOf(p), { op = args.op, x = K.cleanName(args.name or args.who or args.title or what or "") }) end
    if ok and good then say(p, "IGUI_TWID_Msg_adminOk") else say(p, ok and why or "IGUI_TWID_Why_unknown", a1, nil, true) end
    S.dirty = true
end
function S.handle(p, command, args)
    if not p or not K.authority() then return end
    args = type(args) == "table" and args or {}
    local name = K.nameOf(p)
    if command == "admin" then return S.admin(p, args)
    elseif command == "hello" then return S.hello(p, name, args)
    elseif command == "died" then S.store().born[name] = "new"; return
    elseif command == "state" then return S.push(p, name)
    elseif command == "travel" then return S.travel(p, args.area)
    elseif command == "colony" then return S.colonyGo(p, name, args.id)
    elseif command == "enter" then return S.enter(p, name) end
    local t = S.store().people[name]
    if command == "home" and not t then return S.rescueStart(p, name) end
    if command == "home" then
        if not t or t.dir ~= "out" or (t.stage ~= "in" and t.stage ~= "guard") then return say(p, "IGUI_TWID_Why_notin", nil, nil, true) end
        local ok, far = S.atExit(p, t)
        if not ok and far >= 99999 then return say(p, "IGUI_TWID_Why_bkexit", nil, nil, true) end
        if not ok then return say(p, "IGUI_TWID_Why_noexit", math.ceil(far), nil, true) end
        local a = S.store().areas[t.area]
        if not K.isAdmin(p) and a and #(a.exits or {}) > 0 then t.homeArm = true; return end      -- the clock begins (S.homing)
        return S.sendBack(name, t, "home")
    elseif command == "cancel" then
        -- on the way back: only when it does not work. Ends where the person stands;
        -- outside of a colony the Map tab has the emergency way home
        if t and t.dir == "back" and (t.stage == "go" or t.stage == "prep") and K.nowMs() - t.at >= K.BACK_CANCEL_MS then
            LOG("%s stops the way back (stage %s)", name, t.stage)
            return S.finish(name, t, "IGUI_TWID_Msg_backstop", true)
        end
        -- on the way there, before the last press
        if not t or t.dir ~= "out" or (t.stage ~= "go" and t.stage ~= "prep" and t.stage ~= "ready") then return end
        return S.sendBack(name, t, "cancel", true)
    elseif K.Bunker.CMD[command] then
        local a = K.Missions.inTrip(t) and S.store().areas[t.area] or nil
        if a and a.bk and a.bk.built then return K.Bunker.CMD[command](p, name, args, a) end
        return
    elseif command == "loaded" then
        if t and args.n == t.n then t.loaded = true end
        return
    elseif command == "attacked" then
        if t then S.endGuard(name, t, "attacked") end
        return
    end
    if K.Missions.CMD[command] then return K.Missions.handle(p, name, command, args) end
    if command == "shop" then return K.Shop.send(p) elseif command == "sBuy" then return K.Shop.buy(p, name, args) end
    if S.PARTY[command] then
        S.PARTY[command](p, name, args)
        S.dirty = true
    end
end

-- ------------------------------------------------------------------ the clock (runs without any client asking)
-- one part that fails must not stop the others; after three errors in a row
-- it rests for a minute (the game prints every error, a caught one too)
S.bad = S.bad or {}
function S.part(name, fn, ...)
    local b = S.bad[name]
    if b and K.nowMs() < b.rest then return end
    local ok, err = pcall(fn, ...)
    if ok then S.bad[name] = nil; return end
    b = b or { n = 0, rest = 0 }
    S.bad[name] = b
    b.n = b.n + 1
    if b.n >= 3 then b.n, b.rest = 0, K.nowMs() + 60000 end
    K.logOnce("part:" .. name .. tostring(err), "Server", "ERROR in %s: %s", name, tostring(err))
end
-- ------------------------------------------------------------------ areas the server opens by itself
-- Always "AutoAreas" of them, drawn from the ready made places. One that closes
-- (time, admin, bunker that cannot be built) is replaced by another place.
-- Admins open what they like besides them.
S.ROTATE_MS = 5000
S.ROTATE_REST = 8      -- the places drawn last are not drawn again so soon
local function claimed(a)
    if not SafeHouse or not SafeHouse.getSafehouseList then return false end
    local ok, l = pcall(SafeHouse.getSafehouseList)
    if not ok or not l then K.logOnce("houses", "Server", "safehouses cannot be listed: %s", tostring(l)); return false end
    for i = 0, l:size() - 1 do
        local h = l:get(i)
        local w, t = tonumber(K.call(h, "getW")) or 0, tonumber(K.call(h, "getH")) or 0
        local x, y = tonumber(K.call(h, "getX")), tonumber(K.call(h, "getY"))
        if x and y and K.touch(a, { x = x + w / 2, y = y + t / 2, w = w, h = t }) then return true end
    end
    return false
end
local function placeFree(d, q, map)
    local a = { x = q.x, y = q.y, cfg = K.cleanCfg(q.cfg) }
    for _, o in pairs(d.areas) do if o.tpl == q.id or K.touch(a, o) then return false end end
    for _, c in pairs(d.colonies) do if K.touch(a, c) then return false end end
    -- not on top of somebody, nor of a safehouse
    for _, p in pairs(map) do if K.inArea(a, p:getX(), p:getY(), 50) then return false end end
    return not claimed(a)
end
function S.rotateTick(d, now, map)
    if now - (S.rotateAt or 0) < S.ROTATE_MS then return end
    S.rotateAt = now
    local want = K.num("AutoAreas")
    -- without a colony there is no place to come from
    if want < 1 or K.countOf(d.colonies) == 0 then return end
    local n = 0
    for _, id in ipairs(K.keys(d.areas)) do
        local a = d.areas[id]
        if a.auto and a.bk and a.bk.bad then S.closeArea(id, "no bunker")
        elseif a.auto then n = n + 1 end
    end
    if n >= want then return end
    d.drawn = d.drawn or {}
    local rest, fresh, free = {}, {}, {}
    for _, id in ipairs(d.drawn) do rest[id] = true end
    for _, q in ipairs(K.Templates.LIST) do
        if placeFree(d, q, map) then
            free[#free + 1] = q
            if not rest[q.id] then fresh[#fresh + 1] = q end
        end
    end
    local from = #fresh > 0 and fresh or free
    if #from == 0 then K.logOnce("rotate", "Server", "no ready made place is free for an area"); return end
    local q = from[K.rand(1, #from)]
    -- one at a time: the next one follows in a few seconds
    local key = "IGUI_TWID_Tpl_" .. q.id
    -- a server does not know the languages of the players: they get the key (C.handle)
    local a, why = S.openArea(nil, { x = q.x, y = q.y, cfg = q.cfg, tpl = q.id, auto = true, name = isServer and isServer() and key or K.T(key) })
    d.drawn[#d.drawn + 1] = q.id
    while #d.drawn > S.ROTATE_REST do table.remove(d.drawn, 1) end
    if not a then LOG("place %s could not be opened: %s", q.id, tostring(why)) end
end

function S.onTick()
    if not K.authority() then return end
    local now = K.nowMs()
    if now - (S.tickAt or 0) < 500 then return end
    if S.tickAt and now - S.tickAt > S.PAUSE_MS and not (isServer and isServer()) then S.skip(now - S.tickAt) end
    S.tickAt = now
    local d = S.store()
    local map = S.online()
    local ending = {}
    for id, a in pairs(d.areas) do
        local left = a.endsAt - now
        S.gateTick(a, now)
        if left <= 0 then if not S.overtime(id, a, map, now) then ending[#ending + 1] = id end
        elseif not a.warned and left <= a.cfg.warn * 60000 then
            a.warned = true
            S.note("IGUI_TWID_Note_warn", a.name, math.max(1, math.ceil(left / 60000)), true)
        end
    end
    for _, id in ipairs(ending) do S.closeArea(id, "time") end
    for _, name in ipairs(K.keys(d.people)) do
        local t = d.people[name]
        if t then S.step(name, t, map[name], now) end
    end
    S.partyTick(map, now)
    local players = {}
    for name, p in pairs(map) do
        local t = d.people[name]
        players[#players + 1] = { x = p:getX(), y = p:getY(), z = p:getZ(), hidden = t ~= nil and t.stage ~= "in" and t.stage ~= "guard" }
    end
    S.part("Loot", K.Loot.tick, d, players)
    S.part("Bunker", K.Bunker.tick, d, now, map, players)
    if now - (S.zombieAt or 0) >= 1000 then
        S.zombieAt = now
        S.part("Cars", K.Cars.tick, d, now, players)
        S.part("Zombies", Z.tick, d, now, players)
        S.part("Exits", function() for _, a in pairs(d.areas) do S.checkExits(a) end end)
        S.part("Radiation", K.Rad.tick, d, now, map)
        S.part("Homes", S.homesTick, map)
        S.part("Mates", S.matesTick, d, map)
        S.part("Rotate", S.rotateTick, d, now, map)
        S.part("Rescue", S.rescueTick, map, now)
        S.part("Sky", K.Sky.tick, d, now)
        S.part("Missions", K.Missions.tick, d, now, map)
    end
    if S.dirty and now - (S.pushedAt or 0) >= 700 then S.pushAll() end
end

if Events then
    if Events.OnTick then Events.OnTick.Add(function() S.onTick() end) end
    if Events.OnCharacterDeath then Events.OnCharacterDeath.Add(function(p) S.onDeath(p) end) end
    if Events.OnClientCommand then
        Events.OnClientCommand.Add(function(module, command, p, args) if module == K.NET then S.handle(p, command, args) end end)
    end
end
LOG("THIS WORLD IS DIE %s loaded", K.VERSION)

return S
