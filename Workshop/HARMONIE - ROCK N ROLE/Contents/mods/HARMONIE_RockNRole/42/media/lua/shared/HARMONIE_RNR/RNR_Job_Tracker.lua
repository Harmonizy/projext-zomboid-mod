--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 07 Tracker (Tracking + Trapping)
--
--   Footprint Reading  a sign found while searching tells the animal, the way
--                      it went and how fresh it is (client/RNR_Cards.lua)
--   Trail Memory       signs found stay on your own map for 3 days
--   Trail Analysis     what a trap would catch right here, animal by animal
--   Predict Movement   where the wild animals within 120 tiles are, as areas
--                      on your own map, for 10 minutes
--   Hunting Ground     50 tiles around you become your ground: your traps in
--                      it get a quarter more tries, until you pick a new one
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Tracker = K.Tracker or {}
local J = K.Tracker
local function LOG(fmt, ...) K.log("Tracker", fmt, ...) end
local ID = "tracker."
local MEMORY, ANALYSIS, PREDICT, GROUND = ID .. "trail_memory", ID .. "trail_analysis", ID .. "predict_movement", ID .. "hunting_ground"
J.MOST, J.HOURS = 60, 72
J.HERD_RANGE, J.HERD_GAP, J.HERD_SEC = 120, 15, 600
J.GROUND, J.EXTRA = 50, 25

FX.def(ID .. "footprint_reading", {})
FX.def(MEMORY, {})

-- a sign this player's game found: { x, y, k = animal, w = way }
S.H.sign = function(p, e, args)
    local mem = FX.memOf(p)
    if K.nowMs() - (mem.signAt or 0) < 400 or not K.has(p, MEMORY) then return end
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
FX.mark(MEMORY, function(p, e)
    local out, now = {}, K.worldHours()
    for _, q in ipairs(e.marks and e.marks.t or {}) do
        local ago = now - (tonumber(q[5]) or 0)
        if ago < J.HOURS then out[#out + 1] = { x = q[1], y = q[2], ic = "ic_trail", k = q[3], way = q[4] ~= "" and q[4] or nil, ago = ago } end
    end
    return out
end)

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

-- wild animals close together = one area
function J.herds(p)
    local x, y = FX.pos(p)
    local out = {}
    for _, q in ipairs(N.animals(x, y, J.HERD_RANGE, N.wild)) do
        local k, at = N.kind(call(q.a, "getAnimalType")) or "other", nil
        for _, h in ipairs(out) do if h.k == k and math.abs(h.x - q.x) <= J.HERD_GAP and math.abs(h.y - q.y) <= J.HERD_GAP then at = at or h end end
        if at then at.n = at.n + 1
        else out[#out + 1] = { k = k, x = math.floor(q.x), y = math.floor(q.y), n = 1, d = q.d } end
    end
    return out
end
FX.def(PREDICT, {
    cd = 300,
    use = function(p, e)
        local list = J.herds(p)
        if #list == 0 then return false, "IGUI_RNR_Why_noWild", J.HERD_RANGE end
        FX.memOf(p).herds = { list = list, at = K.nowMs() }
        local x, y = FX.pos(p)
        local rows = {}
        for i, h in ipairs(list) do
            if i <= 12 then rows[#rows + 1] = { key = "IGUI_RNR_An_" .. h.k, ic = N.icon(h.k), ic2 = "ic_to_" .. N.way(h.x - x, h.y - y), v = tostring(math.floor(h.d + 0.5)), b = { "IGUI_RNR_Pm_row", tostring(math.floor(h.d + 0.5)), tostring(h.n) }, tone = "text" } end
        end
        K.toClient(p, "report", { title = "IGUI_RNR_A_tracker_predict_movement", ab = PREDICT, tiles = true, sub = "IGUI_RNR_Pm_sub", subA = { tostring(#list) }, rows = rows })
        K.toClient(p, "marks", FX.marksOf(p, e))
        return true
    end,
})
FX.mark(PREDICT, function(p)
    local h = FX.memOf(p).herds
    local out = {}
    if not h or K.nowMs() - h.at > J.HERD_SEC * 1000 then return out end
    for _, q in ipairs(h.list) do out[#out + 1] = { x = q.x, y = q.y, ic = N.icon(q.k), r = J.HERD_GAP, k = q.k, n = q.n } end
    return out
end)

-- ------------------------------------------------------------------ the own ground
FX.def(GROUND, {
    cd = 1800,
    use = function(p, e)
        local x, y = FX.pos(p)
        e.ground = { math.floor(x), math.floor(y) }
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
    return g ~= nil and (x - g[1]) ^ 2 + (y - g[2]) ^ 2 <= J.GROUND * J.GROUND
end
FX.mark(GROUND, function(p, e)
    return e.ground and { { x = e.ground[1], y = e.ground[2], ic = "ic_trap", r = J.GROUND } } or {}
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
