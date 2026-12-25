--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 01 Lumberjack (Axe + Carpentry)
--
--   Wood Sense      right-click a tree: size, strikes, logs (client/RNR_Look.lua)
--   Efficient Chop  chopping uses 15 percent less endurance
--   Clean Cut       a felled tree gives one more log, 1 time in 5
--   Timber Line     five trees one after another; while you own it the axe
--                   wears 20 percent less when chopping
--   Timber Rush     ULTIMATE, 60 seconds: every strike counts twice, and
--                   chopping uses 60 percent less endurance
--
-- All through the game's ISChopTreeAction (the right-click "Chop tree"):
-- its animEvent and useEndurance run where the world lives.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
pcall(require, "TimedActions/ISChopTreeAction")
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Lumber = K.Lumber or {}
local J = K.Lumber
local function LOG(fmt, ...) K.log("Lumberjack", fmt, ...) end
J.SAVE, J.RUSH_SAVE, J.EXTRA, J.WEAR = 0.15, 0.60, 20, 0.20
local RUSH, LINE = "lumberjack.timber_rush", "lumberjack.timber_line"
J.TREES, J.RANGE = 5, 10       -- Timber Line

FX.def("lumberjack.wood_sense", {})
FX.def("lumberjack.efficient_chop", {})
FX.def("lumberjack.clean_cut", {})
FX.def(RUSH, {
    cd = 600, dur = 60,
    use = function(p)
        FX.start(p, RUSH)
        return true, "IGUI_RNR_Msg_rush"
    end,
})
FX.def("lumberjack.timber_line", {
    cd = 120, dur = 180,
    use = function(p)
        FX.start(p, "lumberjack.timber_line")
        K.toClient(p, "timber", { n = J.TREES, range = J.RANGE })
        return true
    end,
})
-- the client says it is over (all cut, stopped, or no tree near): nothing cut = no cooldown
S.H.timberEnd = function(p, e, args)
    if not FX.running(p, "lumberjack.timber_line") then return end
    FX.stop(p, "lumberjack.timber_line")
    if (tonumber(args.cut) or 0) < 1 and e.cd then e.cd["lumberjack.timber_line"] = nil end
    FX.pushTimes(p, e)
end

-- how many logs lie on a square
function J.logsOn(sq)
    local n = 0
    local list = call(sq, "getWorldObjects")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local it = call(list:get(i), "getItem")
        if it and call(it, "getFullType") == "Base.Log" then n = n + 1 end
    end
    return n
end
-- what trees of a size gave in this world: { [size] = { min, max, n } }
function J.learn(size, n)
    if not size or n < 0 then return end
    local d = S.store()
    d.logs = d.logs or {}
    local k = "s" .. tostring(math.floor(size))
    local q = d.logs[k]
    if not q then d.logs[k] = { min = n, max = n, n = 1 }
    else q.min, q.max, q.n = math.min(q.min, n), math.max(q.max, n), q.n + 1 end
end
function J.fell(p, sq, size, before)
    local got = J.logsOn(sq) - before
    J.learn(size, got)
    local more = K.has(p, "lumberjack.clean_cut") and FX.rand(100) < J.EXTRA and 1 or 0
    if more > 0 and sq and sq.AddWorldInventoryItem then
        for _ = 1, more do call(sq, "AddWorldInventoryItem", "Base.Log", 0.5, 0.5, 0) end
        FX.tell(p, "IGUI_RNR_Msg_extraLog", tostring(more))
        LOG("%s: %d more log(s) (the tree gave %d)", K.nameOf(p), more, got)
    end
end

-- the axe lost condition in this strike: now and then it did not
function J.wear(p, axe, before)
    local now = before and tonumber(call(axe, "getCondition"))
    if not now or now >= before or now <= 0 or not K.has(p, LINE) then return end
    if FX.rand(100) >= K.capped("Wear", J.WEAR) * 100 then return end
    call(axe, "setCondition", before)
    N.sync(p, axe)
    K.logOnce("wear:" .. K.nameOf(p), "Lumberjack", "%s: the axe of a master wears less (logged once)", K.nameOf(p))
end

function J.wrap(why)
    local A = ISChopTreeAction
    if J.wrapped or type(A) ~= "table" or type(A.useEndurance) ~= "function" or type(A.animEvent) ~= "function" then return end
    J.wrapped = true
    local use, anim = A.useEndurance, A.animEvent
    A.useEndurance = function(self, ...)
        local p = self.character
        local save = K.has(p, "lumberjack.efficient_chop") and J.SAVE or 0
        save = K.capped("Endurance", save)
        local ult = 0
        if K.authority() and FX.running(p, RUSH) then ult = math.max(0, K.capped("Endurance", 0, J.RUSH_SAVE) - save) end
        local day = save
        save = save + ult
        if save == 0 then return use(self, ...) end
        local before = FX.stat(p, "ENDURANCE")
        use(self, ...)
        local after = FX.stat(p, "ENDURANCE")
        if before and after and after < before then
            call(call(p, "getStats"), "add", CharacterStat.ENDURANCE, (before - after) * save)
            if K.authority() then
                local mem = FX.memOf(p)
                mem.got = (mem.got or 0) + (before - after) * day
                mem.gotUlt = (mem.gotUlt or 0) + (before - after) * ult
            end
            K.logOnce("chopsave:" .. K.nameOf(p), "Lumberjack", "%s: %.0f percent of the chopping endurance given back (used %.4f)", K.nameOf(p), save * 100, before - after)
        end
    end
    A.animEvent = function(self, event, ...)
        local tree = event == "ChopTree" and K.authority() and self.tree or nil
        local sq, size, before
        if tree and (tonumber(call(tree, "getObjectIndex")) or -1) >= 0 then
            sq, size = call(tree, "getSquare"), tonumber(call(tree, "getSize"))
            before = sq and J.logsOn(sq)
        end
        local axe, cond = self.axe, sq and tonumber(call(self.axe, "getCondition")) or nil
        local r = anim(self, event, ...)
        -- Timber Rush: the same strike once more, if the tree still stands
        if sq and FX.running(self.character, RUSH) and (tonumber(call(tree, "getObjectIndex")) or -1) >= 0 then r = anim(self, event, ...) end
        J.wear(self.character, axe, cond)
        if sq and tonumber(call(tree, "getObjectIndex")) == -1 then
            local ok, err = pcall(J.fell, self.character, sq, size, before)
            if not ok then K.logOnce("fell", "Lumberjack", "after a tree fell: %s", tostring(err)) end
        end
        return r
    end
    LOG("tree chopping is watched (%s)", why)
end

J.wrap("loading")
if Events then
    local function all(why) J.wrap(why) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() all("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() all("server started") end) end
end

return J
