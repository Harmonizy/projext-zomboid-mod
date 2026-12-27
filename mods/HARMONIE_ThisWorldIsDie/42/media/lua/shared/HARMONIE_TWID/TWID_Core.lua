--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.8: the rules (shared)
--
-- Owner 2026-12-25: survival extraction in a world full of toxic gas. The
-- colony is the hub; an admin opens areas of the map for a limited time,
-- players travel there by warp, search, and come back. Not a gate defence.
--
-- PHASE 1: window, admin page with presets and random, areas that open and
-- close, people limit, party, random landing, loading screen both ways, 10 s
-- protection, our zombies appear and are taken away again.
-- PHASE 2: dark sky, radiation, masks and filters, ways out,
-- the last minutes after the time is up.
-- PHASE 3: containers filled again, vehicles.
-- PHASE 4: missions, rewards, a fuller log.
-- 0.5.0: bunkers under the ground (TWID_Bunker), ready made settings with a
-- story (TWID_Templates), travelling opens and closes by the clock, burns
-- without a suit, cancel, teleport for admins.
-- 0.6.0: standing at a way out counts down, buildings make the air one level
-- better, radiation by steps every 30 s, a book of missions and a page to
-- make own ones, logs for admins, sounds and effects for the player alone.
-- 0.7.0: no place is free of radiation (a roof makes light air safe), a suit
-- counts every 30 s, burns by chance over 50; a tab to open areas, another
-- one for everything else of the admins.
-- 0.8.0: five places for missions, filled every day; a board whose cards go to one
-- player each, everything new at 6:00; levels are counted (skulls), not set. Rewards are
-- points, to be spent on the exchange tab.
--
-- This file has only pure rules: fields, random, geometry, checks.
-- TWID_Server.lua decides, TWID_Zombies.lua fills, the client files draw.
--============================================================================

HARMONIE_TWID = HARMONIE_TWID or {}
local K = HARMONIE_TWID
K.VERSION = "0.9.8"
K.BACK_CANCEL_MS = 15000      -- the way back can be stopped when it takes longer than this
K.NET = "HARMONIE_TWID"
K.SV = "HARMONIE_TWID"
K.MAX_AREAS = 12          -- opened by admins; those the server opens by itself come on top
K.MAX_COLONIES = 12
K.MAX_PRESETS = 60

-- ------------------------------------------------------------------ log
local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function K.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    if not ok then msg = tostring(fmt) end
    print("[HARMONIE_TWID][" .. tostring(tag) .. "][" .. side() .. "] " .. tostring(msg))
end
K.onceSeen = K.onceSeen or {}
function K.logOnce(key, tag, fmt, ...)
    if K.onceSeen[key] then return end
    K.onceSeen[key] = true
    K.log(tag, fmt, ...)
end

-- ------------------------------------------------------------------ helpers
-- a method that the object does not have is never called (the game prints
-- that error even inside pcall)
function K.call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    K.logOnce("call:" .. tostring(m), "Core", "%s failed: %s", tostring(m), tostring(v))
    return nil
end
local call = K.call
function K.T(key, a, b, c)
    local ok, s
    if c ~= nil then ok, s = pcall(getText, key, a, b, c)
    elseif b ~= nil then ok, s = pcall(getText, key, a, b)
    elseif a ~= nil then ok, s = pcall(getText, key, a)
    else ok, s = pcall(getText, key) end
    if not ok or not s then return tostring(key) end
    s = tostring(s)
    if s:find("{pc}", 1, true) then s = s:gsub("{pc}", "%%") end
    return s
end
function K.nowMs() return getTimestampMs and getTimestampMs() or 0 end
function K.authority() return not (isClient and isClient()) end
function K.isPlayer(p) return p ~= nil and instanceof ~= nil and instanceof(p, "IsoPlayer") and not instanceof(p, "IsoAnimal") end
function K.nameOf(p)
    local n = call(p, "getUsername")
    return n and tostring(n) ~= "" and tostring(n) or "player"
end
function K.isAdmin(p)
    if not p then return false end
    if not (isClient and isClient()) and not (isServer and isServer()) then return true end      -- single player: your own world
    local lvl = call(p, "getAccessLevel")
    lvl = lvl and tostring(lvl):lower() or "none"
    if lvl == "admin" or lvl == "moderator" or lvl == "overseer" then return true end
    local role = call(p, "getRole")
    local rname = role and call(role, "getName") or nil
    if rname and tostring(rname):lower() == "admin" then return true end
    if not (isServer and isServer()) and isAdmin then
        local ok, me = pcall(isAdmin)
        if ok and me == true then return true end
    end
    return false
end
function K.copy(t, depth)
    depth = depth or 0
    if type(t) ~= "table" or depth > 8 then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = K.copy(v, depth + 1) end
    return o
end
function K.countOf(t)
    local n = 0
    for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
    return n
end
-- the keys as a list: safe to walk while entries are taken out
function K.keys(t)
    local o = {}
    for k in pairs(type(t) == "table" and t or {}) do o[#o + 1] = k end
    return o
end
-- a whole random number, both ends included
function K.rand(a, b)
    a, b = math.floor(a), math.floor(b)
    if b <= a then return a end
    if K.testRand then return K.testRand(a, b) end
    return a + ZombRand(b - a + 1)
end
function K.clamp(v, a, b) return math.max(a, math.min(b, v)) end

-- ------------------------------------------------------------------ sandbox (keep in step with sandbox-options.txt)
K.svDefaults = { Enabled = true, LoadTimeoutMinutes = 5, IdleTimeoutMinutes = 10, ProtectSeconds = 10, ReturnSeconds = 10, TravelFromColonyOnly = true, SpawnInColony = true, ColonyTravel = true, ProtectColony = true, NoFireInColony = true, ZombiesPerSecond = 20,
    AutoAreas = 6, OvertimeMinutes = 5, Radiation = true, RadiationOutside = true, RadRecover = 1, RadLight = 1, RadDense = 5, RadSevere = 20, RadNoSuit = 1, SoundTravel = 100, SoundRadiation = 100, SoundEffects = 100, ScreenEffects = 100, BurnRadiation = 50, BurnChance = 20, Burns = true, FilterVanilla = true, FilterMinutes = 30, DarkSky = true, LightByDay = 5, NightLight = 0,
    AreaLoot = true, ContainersPerSecond = 60, AreaCars = true,
    Missions = true, MissionSlots = 5, MissionDaily = 5, MissionBoard = 8, MissionCooldown = 60,
    MissionChance = "35/30/20/10/5", MissionChanceLow = "50/30/13/5/2", MissionChanceHigh = "5/10/20/30/35",
    MissionHour = 6, MissionZone = 7, MissionGameDay = false,
    MissionPoints = 40,
    BunkerReward = "Base.GasmaskFilter 2/Base.Antibiotics 1/Base.FirstAidKit 1/Base.Bullets9mmBox 2/Base.ShotgunShellsBox 2" }
function K.on(name)
    local t = SandboxVars and SandboxVars[K.SV]
    local v = t and t[name]
    if v == nil then v = K.svDefaults[name] end
    return v == true
end
function K.num(name)
    local t = SandboxVars and SandboxVars[K.SV]
    return tonumber(t and t[name]) or K.svDefaults[name]
end

-- ------------------------------------------------------------------ the settings of one area
-- min / max = what may be set at all, r = the range the dice use at first
K.GROUPS = { "size", "time", "people", "zombies", "type", "loot", "cars" }
K.FIELDS = {
    { id = "shape", g = "size", opts = { "circle", "box" }, def = "circle" },
    { id = "w", g = "size", min = 40, max = 1200, step = 20, def = 300, r = { 160, 500 } },
    { id = "h", g = "size", min = 40, max = 1200, step = 20, def = 300, r = { 160, 500 } },
    { id = "minutes", g = "time", min = 5, max = 720, step = 5, def = 60, r = { 30, 120 } },
    -- the gate: opens after "delay" minutes, stays open for "entry" minutes (0 = the whole time)
    { id = "delay", g = "time", min = 0, max = 1440, step = 5, def = 0, nodice = true },
    { id = "entry", g = "time", min = 0, max = 720, step = 5, def = 0, nodice = true },
    { id = "warn", g = "time", min = 1, max = 30, step = 1, def = 5, r = { 3, 10 } },
    -- ways out; 0 = return from anywhere
    { id = "exits", g = "time", min = 0, max = 8, step = 1, def = 3, r = { 2, 4 } },
    { id = "people", g = "people", min = 1, max = 200, step = 1, def = 20, r = { 8, 30 } },
    -- zombies on 100 x 100 tiles
    { id = "zdens", g = "zombies", min = 0, max = 200, step = 5, def = 20, r = { 10, 60 } },
    { id = "zmax", g = "zombies", min = 0, max = 1500, step = 25, def = 300, r = { 150, 500 } },
    { id = "zhealth", g = "zombies", min = 25, max = 500, step = 25, def = 100, r = { 75, 200 }, unit = "pc" },
    { id = "zsprint", g = "zombies", min = 0, max = 100, step = 5, def = 5, r = { 0, 25 }, unit = "pc" },
    { id = "zback", g = "zombies", opts = { "off", "on" }, def = "off" },
    { id = "zbackmin", g = "zombies", min = 5, max = 120, step = 5, def = 20, r = { 10, 40 } },
    { id = "mode", g = "type", opts = { "field", "bunker" }, def = "field", nodice = true },
    { id = "floors", g = "type", min = 1, max = 5, step = 1, def = 2, nodice = true },
    { id = "kind", g = "type", opts = { "normal", "contaminated", "danger" }, def = "normal" },
    { id = "hot", g = "type", min = 0, max = 10, step = 1, def = 0, r = { 0, 4 } },
    { id = "loot", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lfood", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lmed", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lweapon", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lammo", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "ltool", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lwear", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "lother", g = "loot", min = 0, max = 500, step = 10, def = 100, r = { 50, 200 }, unit = "pc" },
    { id = "cars", g = "cars", min = 0, max = 60, step = 1, def = 10, r = { 0, 20 } },
    { id = "ccond", g = "cars", min = 0, max = 100, step = 5, def = 40, r = { 10, 70 }, unit = "pc" },
    { id = "cfuel", g = "cars", min = 0, max = 100, step = 5, def = 20, r = { 0, 50 }, unit = "pc" },
}
K.FIELD = {}
for _, f in ipairs(K.FIELDS) do K.FIELD[f.id] = f end

local function toStep(f, v) return K.clamp(math.floor((v - f.min) / f.step + 0.5) * f.step + f.min, f.min, f.max) end
function K.cleanValue(f, v)
    if f.opts then
        for _, o in ipairs(f.opts) do if o == v then return v end end
        return f.def
    end
    v = tonumber(v)
    if not v or v ~= v then return f.def end
    return toStep(f, v)
end
-- whatever came in (net, old save) becomes a full, legal set of values
function K.cleanCfg(c)
    c = type(c) == "table" and c or {}
    local o = {}
    for _, f in ipairs(K.FIELDS) do o[f.id] = K.cleanValue(f, c[f.id]) end
    -- a bunker is always one square block of rooms, without a street for cars
    if o.mode == "bunker" then o.shape, o.w, o.h, o.cars, o.hot = "box", 40, 40, 0, 0 end
    if o.shape == "circle" then o.h = o.w end
    o.warn = math.min(o.warn, math.max(1, math.floor(o.minutes / 2)))
    return o
end
function K.cleanRanges(t)
    t = type(t) == "table" and t or {}
    local o = {}
    for _, f in ipairs(K.FIELDS) do
        if f.r then
            local q = type(t[f.id]) == "table" and t[f.id] or f.r
            local a, b = K.cleanValue(f, q[1] or f.r[1]), K.cleanValue(f, q[2] or f.r[2])
            o[f.id] = { math.min(a, b), math.max(a, b) }
        end
    end
    return o
end
function K.cleanLocks(t)
    local o = {}
    for _, f in ipairs(K.FIELDS) do if type(t) == "table" and t[f.id] == true then o[f.id] = true end end
    return o
end
-- the dice: locked fields keep their value
function K.roll(cfg, locks, ranges)
    local o = K.cleanCfg(cfg)
    ranges = K.cleanRanges(ranges)
    locks = type(locks) == "table" and locks or {}
    for _, f in ipairs(K.FIELDS) do
        if not locks[f.id] and not f.nodice then
            if f.opts then o[f.id] = f.opts[K.rand(1, #f.opts)]
            else
                local q = ranges[f.id]
                o[f.id] = toStep(f, K.rand(q[1], q[2]))
                -- the step may leave the range at its ends
                o[f.id] = K.clamp(o[f.id], q[1], q[2])
            end
        end
    end
    return K.cleanCfg(o)
end
-- a name: no control letters, at most 40
function K.cleanName(s)
    s = tostring(s or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return K.cutText(s, 120)
end
-- not longer than n. The game counts letters, plain Lua (tests) counts
-- UTF-8 bytes: there a letter must not be cut in half
function K.cutText(s, n)
    if #s <= n then return s end
    s = s:sub(1, n)
    while #s > 0 and s:byte(#s) >= 128 and s:byte(#s) < 192 do s = s:sub(1, #s - 1) end
    if #s > 0 and s:byte(#s) >= 192 and s:byte(#s) < 256 then s = s:sub(1, #s - 1) end
    return s
end
-- the story of a place: one line of text
function K.cleanDesc(s)
    s = tostring(s or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return K.cutText(s, 900)
end

-- ------------------------------------------------------------------ the gate: may people travel there now?
-- a.set = "open" | "shut" by hand, otherwise by the clock
-- -> "soon" | "open" | "shut", ms until that changes (nil = it does not)
function K.gate(a, now)
    if a.set == "shut" then return "shut", nil end
    local opens = a.opensAt or a.openedAt
    if now < opens then return "soon", opens - now end
    if a.set == "open" or (a.cfg.entry or 0) == 0 then return "open", nil end
    local left = opens + a.cfg.entry * 60000 - now
    if left > 0 then return "open", left end
    return "shut", nil
end

-- ------------------------------------------------------------------ geometry (x, y = centre in tiles)
function K.inArea(a, x, y, margin)
    margin = margin or 0
    local dx, dy = x - a.x, y - a.y
    if a.cfg.shape == "circle" then
        local r = a.cfg.w / 2 + margin
        return dx * dx + dy * dy <= r * r
    end
    return math.abs(dx) <= a.cfg.w / 2 + margin and math.abs(dy) <= a.cfg.h / 2 + margin
end
function K.inColony(c, x, y)
    return type(c) == "table" and math.abs(x - c.x) <= c.w / 2 and math.abs(y - c.y) <= c.h / 2
end
-- the colony of this list (or map) that somebody stands in
function K.colonyAt(list, x, y)
    for _, c in pairs(list or {}) do if K.inColony(c, x, y) then return c end end
    return nil
end
-- do the outer boxes of two places touch
function K.touch(a, b)
    local aw, ah = a.cfg and a.cfg.w or a.w, a.cfg and a.cfg.h or a.h
    local bw, bh = b.cfg and b.cfg.w or b.w, b.cfg and b.cfg.h or b.h
    return math.abs(a.x - b.x) < (aw + bw) / 2 and math.abs(a.y - b.y) < (ah + bh) / 2
end
function K.tiles(cfg)
    if cfg.shape == "circle" then return math.pi * (cfg.w / 2) ^ 2 end
    return cfg.w * cfg.h
end
-- how many zombies the whole area gets
function K.zombieBudget(cfg)
    if cfg.mode == "bunker" then
        local n = 0
        for i = 1, cfg.floors do n = n + K.floorZombies(cfg, i) end
        return n
    end
    return math.min(cfg.zmax, math.floor(K.tiles(cfg) / 10000 * cfg.zdens + 0.5))
end
-- a floor of a bunker: 20 = 8 zombies on the first one, a quarter more on every deeper one
function K.floorZombies(cfg, i) return math.min(math.floor(cfg.zmax / cfg.floors), math.floor(cfg.zdens * 0.4 * (0.75 + 0.25 * i) + 0.5)) end
-- a random tile inside, not on the very edge
function K.randomTile(a)
    local hw, hh = math.max(4, a.cfg.w / 2 - 8), math.max(4, a.cfg.h / 2 - 8)
    for _ = 1, 40 do
        local x, y = a.x + K.rand(-hw, hw), a.y + K.rand(-hh, hh)
        if K.inArea(a, x, y, -6) then return math.floor(x), math.floor(y) end
    end
    return math.floor(a.x), math.floor(a.y)
end
-- n random places far from each other
function K.spread(a, n)
    local out = {}
    for _ = 1, n do
        local bx, by, best = nil, nil, -1
        for _ = 1, 12 do
            local x, y = K.randomTile(a)
            local d = 99999
            for _, o in ipairs(out) do d = math.min(d, K.dist(x, y, o.x, o.y)) end
            if d > best then bx, by, best = x, y, d end
        end
        out[#out + 1] = { x = bx, y = by }
    end
    return out
end
-- the way out next to x, y -> it, tiles to go
K.EXIT_REACH = 5
function K.nearExit(a, x, y, z)
    local e, best = nil, 99999
    for _, q in ipairs(a.exits or {}) do
        -- another floor of a bunker is not near, however close it looks from above
        local d = q.z and z and math.abs(q.z - z) > 0.6 and 99999 or K.dist(x, y, q.x + 0.5, q.y + 0.5)
        if d < best then e, best = q, d end
    end
    return e, best
end
-- on the map north is up: 1 N, 2 NE, 3 E ... 8 NW
function K.compass(dx, dy)
    local ax, ay = math.abs(dx), math.abs(dy)
    if ax > ay * 2.4 then return dx > 0 and 3 or 7 end
    if ay > ax * 2.4 then return dy > 0 and 5 or 1 end
    if dx > 0 then return dy > 0 and 4 or 2 end
    return dy > 0 and 6 or 8
end
function K.dist(x1, y1, x2, y2) return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end
-- 75 min -> "1:15:00", 62 s -> "01:02"
function K.clock(ms)
    local s = math.max(0, math.floor((ms or 0) / 1000))
    local h, m = math.floor(s / 3600), math.floor(s / 60)
    if h > 0 then return string.format("%d:%02d:%02d", h, m - h * 60, s - m * 60) end
    return string.format("%02d:%02d", m, s - m * 60)
end

-- known places of the game's map: where the "jump to" buttons go
K.PLACES = {
    { "Muldraugh", 10650, 9900 }, { "West Point", 11920, 6899 }, { "Rosewood", 8105, 11579 }, { "Riverside", 6305, 5283 },
    { "March Ridge", 10089, 12698 }, { "Louisville", 12900, 2000 }, { "Brandenburg", 2194, 6029 }, { "Ekron", 811, 9677 },
    { "Irvington", 2500, 14300 }, { "Echo Creek", 3636, 10924 },
}

return K
