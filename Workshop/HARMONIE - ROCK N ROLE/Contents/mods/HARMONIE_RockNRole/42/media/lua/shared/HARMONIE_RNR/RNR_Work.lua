--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: work that takes less time (shared)
--
--   FX.work({ "ISCleanBurn", ... }, ability, fn(p, action) -> share)
--        share = 0.20: these actions of the game take 20 percent less time.
--        All shares together stop at the sandbox limit (CapWorkTime).
--   FX.finished(class, key, fn(action, before), look(action) -> before)
--        after the game finished such an action on the world side
--
-- The game asks every action how long it takes (getDuration), on the
-- player's game and again on the server; both get the same answer here.
-- 0, 1 and below stay: they mean "at once", "refused" and "no end".
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local FX = K.FX
local function LOG(fmt, ...) K.log("Work", fmt, ...) end
FX.WORKS, FX.ENDS = FX.WORKS or {}, FX.ENDS or {}
FX.GUEST_WORK, FX.SEEN = FX.GUEST_WORK or {}, FX.SEEN or {}      -- [class] = { fn(p, action, time) }: such work begins now
FX.workDone, FX.endDone = FX.workDone or {}, FX.endDone or {}

function FX.work(classes, abId, fn)
    for _, name in ipairs(classes) do
        local list = FX.WORKS[name] or {}
        FX.WORKS[name] = list
        list[#list + 1] = { ab = abId, fn = fn }
    end
end
function FX.finished(name, abId, fn, look)
    local list = FX.ENDS[name] or {}
    FX.ENDS[name] = list
    list[#list + 1] = { ab = abId, fn = fn, look = look }
end
-- how much less: 0 .. 0.9
function FX.workShare(name, action)
    local p = action and action.character
    if not p then return 0 end
    local day, ult, mine = 0, 0, false
    for _, q in ipairs(FX.WORKS[name] or {}) do
        if K.has(p, q.ab) then
            local ok, n = pcall(q.fn, p, action)
            if not ok then K.logOnce("work:" .. q.ab, "Work", "%s FAILED: %s", q.ab, tostring(n))
            elseif K.isUlt(K.ABILITY[q.ab]) then ult = ult + (tonumber(n) or 0)
            else day = day + (tonumber(n) or 0) end
            -- the game asks for the time of one action more than once
            if ok and tonumber(n) and n > 0 and not action.RNR_counted then K.tally(q.ab, "hit"); mine = true end
        end
    end
    if mine then action.RNR_counted = true end
    -- a place that somebody made better helps everyone who works there
    for _, fn in ipairs(FX.GUEST_WORK[name] or {}) do
        local ok, n = pcall(fn, p, action)
        if ok then ult = ult + (tonumber(n) or 0) end
    end
    if day == 0 and ult == 0 then return 0 end
    return math.max(0, math.min(0.9, K.capped("WorkTime", day, ult)))
end
function FX.seen(name, action, t)
    if not K.authority() then return end
    for _, fn in ipairs(FX.SEEN[name] or {}) do pcall(fn, action.character, action, t) end
end
function FX.wrapWork(why)
    local n = 0
    for name in pairs(FX.WORKS) do
        local A = _G[name]
        if not FX.workDone[name] and type(A) == "table" and type(A.getDuration) == "function" then
            FX.workDone[name] = true
            n = n + 1
            local orig = A.getDuration
            A.getDuration = function(self, ...)
                local t = orig(self, ...)
                if not tonumber(t) or t <= 1 then return t end
                local share = FX.workShare(name, self)
                if share > 0 then t = math.max(2, math.floor(t * (1 - share) + 0.5)) end
                FX.seen(name, self, t)
                return t
            end
            if type(A.start) == "function" and FX.SEEN[name] then
                local begin = A.start
                A.start = function(self, ...) FX.seen(name, self, tonumber(self.maxTime) or 0); return begin(self, ...) end
            end
        end
    end
    for name in pairs(FX.ENDS) do
        local A = _G[name]
        if not FX.endDone[name] and type(A) == "table" and type(A.complete) == "function" then
            FX.endDone[name] = true
            n = n + 1
            local orig = A.complete
            A.complete = function(self, ...)
                local p, todo = self.character, {}
                if K.authority() and K.isPlayer(p) then
                    for _, q in ipairs(FX.ENDS[name]) do
                        if K.has(p, q.ab) then
                            local ok, before = true, nil
                            if q.look then ok, before = pcall(q.look, self) end
                            if ok then todo[#todo + 1] = { q = q, before = before } end
                        end
                    end
                end
                local r = orig(self, ...)
                for _, x in ipairs(todo) do
                    local ok, err = pcall(x.q.fn, self, x.before)
                    if not ok then K.logOnce("end:" .. x.q.ab, "Work", "%s FAILED: %s", x.q.ab, tostring(err)) end
                end
                return r
            end
        end
    end
    if n > 0 then LOG("%d kinds of work are watched (%s)", n, why) end
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() FX.wrapWork("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() FX.wrapWork("server started") end) end
end

-- ------------------------------------------------------------------ read by this player's own game (client/RNR_Move.lua)
-- FX.SWING[ability] = fn(p, weapon) -> share      attacks this much faster
-- FX.MOVE[ability] = fn(p) -> share               walks or runs this much faster
FX.SWING, FX.MOVE = FX.SWING or {}, FX.MOVE or {}
-- all shares of one list together, inside the limit
function FX.sum(list, what, p, a)
    local day, ult = 0, 0
    for abId, fn in pairs(list) do
        if K.has(p, abId) then
            local ok, n = pcall(fn, p, a)
            if not ok then K.logOnce("sum:" .. abId, "Work", "%s FAILED: %s", abId, tostring(n))
            elseif K.isUlt(K.ABILITY[abId]) then ult = ult + (tonumber(n) or 0)
            else day = day + (tonumber(n) or 0) end
        end
    end
    if day == 0 and ult == 0 then return 0 end
    return math.max(0, K.capped(what, day, ult))
end

return FX
