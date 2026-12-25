--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 07 Tracker (Tracking + Trapping)
--
--   Footprint Reading  a sign found while searching tells which way the
--                      animal went (client/RNR_Cards.lua)
--   Sharp Tracker      signs show up 15 percent more, and the circle you
--                      search in is 15 percent wider (client/RNR_Cards.lua)
--   Trail Analysis     what a trap would catch right here, animal by animal
--   Wildlife Map       signs found stay on your own map for 3 days, and you
--                      can draw them on paper: whoever reads it has them too
--   Hunting Ground     ULTIMATE: 40 tiles around you are your ground for 10
--                      minutes; your traps in it get a quarter more tries
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Tracker = K.Tracker or {}
local J = K.Tracker
local function LOG(fmt, ...) K.log("Tracker", fmt, ...) end
local ID = "tracker."
local SHARP, ANALYSIS, MAP, GROUND = ID .. "sharp_tracker", ID .. "trail_analysis", ID .. "wildlife_map", ID .. "hunting_ground"
J.MOST, J.HOURS = 60, 72
J.WIDER = 1.15
J.GROUND, J.EXTRA, J.GROUND_SEC = 40, 25, 600

FX.def(ID .. "footprint_reading", {})
FX.def(SHARP, {})
N.forage(SHARP, { Tracks = true }, function() return J.WIDER end)

-- ------------------------------------------------------------------ the map of signs
FX.def(MAP, {})

-- a sign this player's game found: { x, y, k = animal, w = way }
S.H.sign = function(p, e, args)
    local mem = FX.memOf(p)
    if K.nowMs() - (mem.signAt or 0) < 400 or not K.has(p, MAP) then return end
    mem.signAt = K.nowMs()
    local x, y = tonumber(args.x), tonumber(args.y)
    local px, py = FX.pos(p)
    if not x or not y or math.abs(x - px) > 50 or math.abs(y - py) > 50 then return end
    x, y = math.floor(x), math.floor(y)
    e.marks = e.marks or {}
    local t = e.marks.t or {}
    for _, q in ipairs(t) do if q[1] == x and q[2] == y then return end end
    t[#t + 1] = { x, y, tostring(args.k or ""):sub(1, 12), tostring(args.w or ""):sub(1, 2), K.worldHours() }
    while #t > J.MOST do table.remove(t, 1) end
    e.marks.t = t
end
-- list = { {x, y, animal, way, world hour}, ... } -> marks for the map, not older than three days
local function signs(list)
    local out, now = {}, K.worldHours()
    for _, q in ipairs(list or {}) do
        local ago = now - (tonumber(q[5]) or 0)
        if ago < J.HOURS then out[#out + 1] = { x = q[1], y = q[2], ic = "ic_trail", k = q[3], way = q[4] ~= "" and q[4] or nil, ago = ago } end
    end
    return out
end
FX.mark(MAP, function(p, e) return signs(e.marks and e.marks.t) end)
-- drawn on paper: the item keeps the signs, so it can be given away
J.ITEM = "Base.RNR_TrailMap"
N.work(MAP, {
    sec = 5, name = J.ITEM, ic = "ic_map", none = "IGUI_RNR_Why_noSigns",
    needs = { { types = N.set({ "SheetPaper2" }), n = 1, ic = "ic_book", key = "IGUI_RNR_Need_paper" } },
    tool = { types = N.tag(N.set({ "Pencil", "Pen", "BluePen", "RedPen" }), { "base:write" }), ic = "ic_list", key = "IGUI_RNR_Need_pen" },
    test = function(p, it)
        -- a client does not know the list: the server says no
        if not K.authority() then return true end
        local e = S.entry(p)
        if #signs(e and e.marks and e.marks.t) == 0 then return false, "IGUI_RNR_Why_noSigns" end
        return true
    end,
    run = function(p, e)
        local now, keep = K.worldHours(), {}
        for _, q in ipairs(e.marks and e.marks.t or {}) do if now - (tonumber(q[5]) or 0) < J.HOURS then keep[#keep + 1] = K.copy(q) end end
        local it = N.give(p, J.ITEM, function(it)
            local md = call(it, "getModData")
            md.RNR_signs, md.RNR_by = keep, K.nameOf(p)
        end)
        if not it then return false, "IGUI_RNR_Why_herbItem" end
        FX.xp(p, "Tracking", 10)
        LOG("%s drew a trail map with %d sign(s)", K.nameOf(p), #keep)
        return true, "IGUI_RNR_Msg_map", tostring(#keep)
    end,
})
-- anyone who holds such a map: its signs on their own map too
S.H.mapRead = function(p, e, args)
    local it = N.byId(p, args.id)
    if not it or tostring(call(it, "getFullType")) ~= J.ITEM then return end
    local md = call(it, "getModData")
    local from = md and type(md.RNR_signs) == "table" and md.RNR_signs or {}
    e.marks = e.marks or {}
    local t, seen, n = e.marks.g or {}, {}, 0
    for _, q in ipairs(t) do seen[q[1] .. "," .. q[2]] = true end
    for _, q in ipairs(from) do
        local x, y, at = tonumber(q[1]), tonumber(q[2]), tonumber(q[5])
        if x and y and at and not seen[x .. "," .. y] and K.worldHours() - at < J.HOURS then
            t[#t + 1] = { x, y, tostring(q[3] or ""), tostring(q[4] or ""), at }
            n = n + 1
        end
    end
    while #t > J.MOST do table.remove(t, 1) end
    e.marks.g = t
    LOG("%s read a trail map: %d new sign(s)", K.nameOf(p), n)
    FX.tell(p, n > 0 and "IGUI_RNR_Msg_mapRead" or "IGUI_RNR_Msg_mapOld", tostring(n), nil, n == 0)
    K.toClient(p, "marks", FX.marksOf(p, e))
end
local marksBefore = FX.marksOf
FX.marksOf = function(p, e)
    local out = marksBefore(p, e)
    local list = signs(e.marks and e.marks.g)
    if #list > 0 then
        out.m = out.m or {}
        for _, q in ipairs(list) do q.ab = MAP; out.m[#out.m + 1] = q end
    end
    return out
end

-- the game's own chance table of its traps (TrapAnimals): animal -> best chance here
function J.chances(p)
    local sq = call(p, "getCurrentSquare")
    local x, y = FX.pos(p)
    local zones = {}
    local list = getWorld and call(call(getWorld(), "getMetaGrid"), "getZonesAt", math.floor(x), math.floor(y), 0)
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do zones[tostring(call(list:get(i), "getType"))] = true end
    local best = {}
    for _, a in ipairs(type(TrapAnimals) == "table" and TrapAnimals or {}) do
        for zone, n in pairs(a.zone or {}) do
            if zones[zone] and (tonumber(n) or 0) > (best[a.type] or 0) then best[a.type] = tonumber(n) end
        end
    end
    local out = {}
    for t, n in pairs(best) do out[#out + 1] = { t = t, n = n } end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.t < b.t end)
    return out, sq
end
FX.def(ANALYSIS, {
    cd = 20,
    use = function(p)
        local list = J.chances(p)
        if #list == 0 then return false, "IGUI_RNR_Why_noTrapZone" end
        local rows = {}
        for _, q in ipairs(list) do
            rows[#rows + 1] = { key = "IGUI_RNR_An_" .. q.t, ic = N.icon(q.t), bar = math.min(1, q.n / 20), b = { "IGUI_RNR_Lv_" .. (q.n >= 12 and "high" or q.n >= 6 and "mid" or "low") }, tone = q.n >= 12 and "good" or q.n >= 6 and "gold" or "dim", tip = "IGUI_RNR_Ta_tip" }
        end
        K.toClient(p, "report", { title = "IGUI_RNR_A_tracker_trail_analysis", ab = ANALYSIS, tiles = true, sub = "IGUI_RNR_Ta_sub", rows = rows })
        return true
    end,
})

-- ------------------------------------------------------------------ the own ground
FX.def(GROUND, {
    cd = 1800, dur = J.GROUND_SEC,
    use = function(p, e)
        local x, y = FX.pos(p)
        e.ground = { math.floor(x), math.floor(y), K.nowMs() + J.GROUND_SEC * 1000 }
        FX.start(p, GROUND)
        local n = 0
        local sys = STrapSystem and STrapSystem.instance
        for i = 1, tonumber(sys and sys:getLuaObjectCount()) or 0 do
            local t = sys:getLuaObjectByIndex(i)
            if t and t.player == call(p, "getUsername") and J.inside(e, t.x, t.y) then n = n + 1 end
        end
        LOG("%s: hunting ground at %d, %d (%d trap(s) in it)", K.nameOf(p), e.ground[1], e.ground[2], n)
        K.toClient(p, "marks", FX.marksOf(p, e))
        return true, "IGUI_RNR_Msg_ground", tostring(n)
    end,
})
function J.inside(e, x, y)
    local g = e and e.ground
    return g ~= nil and (tonumber(g[3]) or 0) > K.nowMs() and (x - g[1]) ^ 2 + (y - g[2]) ^ 2 <= J.GROUND * J.GROUND
end
FX.mark(GROUND, function(p, e)
    return e.ground and (tonumber(e.ground[3]) or 0) > K.nowMs() and { { x = e.ground[1], y = e.ground[2], ic = "ic_trap", r = J.GROUND } } or {}
end)
-- the record of a trap's owner, here or not
local function entryOf(user)
    for _, p in ipairs(S.players()) do if call(p, "getUsername") == user then return S.entry(p) end end
    return isServer and isServer() and S.store().chars[user] or nil
end
function J.wrap(why)
    local T = STrapGlobalObject
    if J.wrapped or type(T) ~= "table" or type(T.checkForAnimal) ~= "function" then return end
    J.wrapped = true
    local orig = T.checkForAnimal
    T.checkForAnimal = function(self, square, ...)
        local r = orig(self, square, ...)
        if J.again or square or not self.player or (self.animal and self.animal.type) or not K.authority() then return r end
        if K.ownerHas(self.player, GROUND) and J.inside(entryOf(self.player), self.x, self.y) and FX.rand(100) < J.EXTRA then
            J.again = true
            local ok, err = pcall(orig, self, square, ...)
            J.again = nil
            if not ok then K.logOnce("again", "Tracker", "a second try of a trap FAILED: %s", tostring(err)) end
            K.logOnce("ground:" .. tostring(self.player), "Tracker", "a trap of %s on the own ground got one more try (logged once)", tostring(self.player))
        end
        return r
    end
    LOG("the traps' hourly try is watched (%s)", why)
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end

return J
