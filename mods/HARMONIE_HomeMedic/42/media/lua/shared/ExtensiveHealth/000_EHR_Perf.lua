--[[
    HARMONIE - How to Survive: EHR per-tick memo (server load, 2026-12-11)
    Loads before every EHR file (000_), so EHR.Perf exists for all of them
    and its OnTick counter runs before any EHR module's own OnTick.
]]--

EHR = EHR or {}

-- ============================================
-- HARMONIE (server load, 2026-12-11, owner: "optimise as much as possible"):
-- per-TICK memo of the values every EHR module asks the game for again and
-- again in the same frame. A mock-server profile (10 players, 10 ticks a
-- second like a dedicated server) counted ~2900 Java calls a tick from EHR,
-- most of them the SAME answer: player:getModData() 12x per player per tick
-- in EHR_Disease alone, getGameTime():getWorldAgeHours(), the online id /
-- user name, getStats / getBodyDamage. The game changes none of these
-- inside one frame (game time moves once per frame, the mod data table and
-- the stats / body objects belong to the player object), so each is asked
-- once per player per tick. EHR.Perf.tick goes up first thing in every
-- OnTick (this handler is added before any EHR module's own); a value asked
-- for between ticks (UI, a command) gets the last tick's, which is the
-- same game frame. A new player object (respawn, relog) is a new key.
-- ============================================
if not EHR.Perf then
    local P = { tick = 0, PRUNE_TICKS = 3000 }
    EHR.Perf = P
    -- the game's Lua may not honour weak tables, so every memo keeps a tick
    -- stamp per player and old players are dropped every PRUNE_TICKS
    -- (5 min on a server) -- a player object is never kept after it left.
    local memos = {}
    local function memo()
        local m = { v = {}, t = {} }
        memos[#memos + 1] = m
        return m
    end
    local md, st, bd, un = memo(), memo(), memo(), memo()
    local hourT, hourV = -1, 0
    local function cached(m, player, ask)
        -- before the first tick (loading, OnGameBoot / OnGameStart) the game
        -- is still setting things up: always ask
        if P.tick == 0 then return ask(player) end
        if m.t[player] == P.tick then return m.v[player] end
        local v = ask(player)
        m.v[player] = v
        m.t[player] = P.tick
        return v
    end
    local function askModData(p) return p:getModData() end
    local function askStats(p) return p:getStats() end
    local function askBody(p) return p:getBodyDamage() end
    function P.modData(player) return cached(md, player, askModData) end
    function P.stats(player) return cached(st, player, askStats) end
    function P.bodyDamage(player) return cached(bd, player, askBody) end
    -- a player object's user name never changes: kept while it is seen
    function P.username(player)
        if P.tick == 0 then return player:getUsername() end
        local v = un.v[player]
        if v == nil then v = player:getUsername(); un.v[player] = v end
        un.t[player] = P.tick
        return v
    end
    -- online id (MP; -1 in SP): fixed for a player object, asked once a tick
    local oid = memo()
    local function askOnlineId(p)
        local ok, v = pcall(p.getOnlineID, p)
        if ok then return v end
        return nil
    end
    function P.onlineId(player)
        if player == nil or not player.getOnlineID then return nil end
        return cached(oid, player, askOnlineId)
    end
    -- alive / dead: kept for the tick; a death (OnPlayerDeath) drops it at
    -- once. EHR only lowers health inside a tick -- the game kills the
    -- character in its own update, so the answer cannot change in between.
    local alv, ded = memo(), memo()
    local function askAlive(p) return p:isAlive() end
    local function askDead(p) return p:isDead() end
    function P.alive(player) return cached(alv, player, askAlive) end
    function P.dead(player) return cached(ded, player, askDead) end
    if Events and Events.OnPlayerDeath then
        Events.OnPlayerDeath.Add(function(player)
            if player == nil then return end
            alv.t[player] = nil; alv.v[player] = nil
            ded.t[player] = nil; ded.v[player] = nil
        end)
    end
    -- side of the game: fixed for the whole session, asked once
    local side
    local function sideOf()
        if side == nil and P.tick > 0 then
            side = {
                server = isServer and isServer() == true or false,
                mpClient = isClient and isClient() == true or false,
            }
        end
        return side
    end
    function P.isServer()
        local s = sideOf()
        if s then return s.server end
        return isServer and isServer() == true or false
    end
    function P.mpClient()
        local s = sideOf()
        if s then return s.mpClient end
        return isClient and isClient() == true or false
    end
    -- the players of THIS game (split screen 0-3; none on a dedicated
    -- server). OnPlayerUpdate also fires for every other player near you on
    -- an MP client -- this answers "mine?" without asking the game.
    local localT, localSet = -1, {}
    function P.isLocal(player)
        if player == nil then return false end
        if P.tick == 0 then return player.isLocalPlayer ~= nil and player:isLocalPlayer() == true end
        if localT ~= P.tick then
            localSet = {}
            if getSpecificPlayer then
                for i = 0, 3 do
                    local p = getSpecificPlayer(i)
                    if p then localSet[p] = true end
                end
            end
            localT = P.tick
        end
        return localSet[player] == true
    end
    function P.worldHours()
        if P.tick == 0 or hourT ~= P.tick then
            local gt = getGameTime and getGameTime()
            hourV = gt and gt:getWorldAgeHours() or hourV
            hourT = P.tick
        end
        return hourV
    end
    -- wraps a one-argument f(player) so its answer is kept for the tick
    function P.perTick(f)
        local m = memo()
        return function(player)
            if player == nil then return f(player) end
            return cached(m, player, f)
        end
    end
    function P.prune()
        local old, n = P.tick - 100, 0
        for _, m in ipairs(memos) do
            local drop = {}
            for k, t in pairs(m.t) do if t < old then drop[#drop + 1] = k end end
            for _, k in ipairs(drop) do m.t[k] = nil; m.v[k] = nil; n = n + 1 end
        end
        return n
    end
    if Events and Events.OnTick then
        Events.OnTick.Add(function()
            P.tick = P.tick + 1
            if P.tick % P.PRUNE_TICKS == 0 then P.prune() end
        end)
    end
    print("[HARMONIE_HM][Perf] EHR per-tick memo on (mod data, game hours, stats, body, ids)")
end
