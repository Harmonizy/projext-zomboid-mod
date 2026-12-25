--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: 01 Lumberjack (Axe + Woodwork)
--
--   Wood Sense      right-click a tree: kind, health, hits left, logs seen
--                   (client/RNR_Look.lua; the log numbers are COUNTED here
--                   whenever a tree falls -- the game has no list to read)
--   Efficient Chop  20 percent of the endurance of every chop comes back
--   Clean Cut       25 percent for one more log when the tree falls
--   Timber Line     one press, the nearest trees one after another
--                   (client/RNR_Slots.lua queues the game's own chop action)
--   Prime Timber    ULTIMATE, three minutes: Woodwork buildings are 50 percent
--                   stronger, every tree gives one more log, chopping
--                   gives half its endurance back
--
-- All through the game's ISChopTreeAction (the right-click "Chop tree"):
-- its animEvent and useEndurance run where the world lives.
--============================================================================

require "HARMONIE_RNR/RNR_Effects"
pcall(require, "TimedActions/ISChopTreeAction")
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Lumber = K.Lumber or {}
local J = K.Lumber
local function LOG(fmt, ...) K.log("Lumberjack", fmt, ...) end
J.SAVE, J.LINE_SAVE, J.PRIME_SAVE, J.EXTRA, J.HEALTH = 0.20, 0.35, 0.50, 25, 1.50
local PRIME = "lumberjack.prime_timber"
J.TREES, J.RANGE = 5, 10       -- Timber Line

FX.def("lumberjack.wood_sense", {})
FX.def("lumberjack.efficient_chop", {})
FX.def("lumberjack.clean_cut", {})
FX.def(PRIME, {
    cd = 900, dur = 180,
    use = function(p)
        FX.start(p, PRIME)
        return true, "IGUI_RNR_Msg_prime"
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
    local more = (K.has(p, "lumberjack.clean_cut") and FX.rand(100) < J.EXTRA and 1 or 0) + (FX.running(p, PRIME) and 1 or 0)
    if more > 0 and sq and sq.AddWorldInventoryItem then
        for _ = 1, more do call(sq, "AddWorldInventoryItem", "Base.Log", 0.5, 0.5, 0) end
        FX.tell(p, "IGUI_RNR_Msg_extraLog", tostring(more))
        LOG("%s: %d more log(s) (the tree gave %d)", K.nameOf(p), more, got)
    end
end

function J.wrap(why)
    local A = ISChopTreeAction
    if J.wrapped or type(A) ~= "table" or type(A.useEndurance) ~= "function" or type(A.animEvent) ~= "function" then return end
    J.wrapped = true
    local use, anim = A.useEndurance, A.animEvent
    A.useEndurance = function(self, ...)
        local p = self.character
        local save = K.has(p, "lumberjack.efficient_chop") and J.SAVE or 0
        if FX.running(p, "lumberjack.timber_line") and K.authority() then save = math.max(save, J.LINE_SAVE) end
        save = K.capped("Endurance", save)
        local ult = 0
        if K.authority() and FX.running(p, PRIME) then ult = math.max(0, K.capped("Endurance", 0, J.PRIME_SAVE) - save) end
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
        local r = anim(self, event, ...)
        if sq and tonumber(call(tree, "getObjectIndex")) == -1 then
            local ok, err = pcall(J.fell, self.character, sq, size, before)
            if not ok then K.logOnce("fell", "Lumberjack", "after a tree fell: %s", tostring(err)) end
        end
        return r
    end
    LOG("tree chopping is watched (%s)", why)
end

-- a building made with Woodwork: buildUtil.checkCorner is called with the new
-- object after its health is set and before it goes to the players
function J.isWoodwork(item)
    local r = call(call(item.objectInfo, "getRecipe"), "getCraftRecipe")
    for i = 0, (tonumber(call(r, "getRequiredSkillCount")) or 0) - 1 do
        local q = call(r, "getRequiredSkill", i)
        if q and K.idOf(call(q, "getPerk")) == "Woodwork" then return true end
    end
    return false
end
function J.stronger(thumpable, item)
    if not K.authority() or type(item) ~= "table" or not item.objectInfo or not thumpable then return end
    local p = item.character or (getSpecificPlayer and item.player and getSpecificPlayer(item.player))
    if not p or not FX.running(p, PRIME) or not J.isWoodwork(item) then return end
    local max = tonumber(call(thumpable, "getMaxHealth")) or 0
    if max <= 0 then return end
    call(thumpable, "setMaxHealth", math.floor(max * J.HEALTH))
    call(thumpable, "setHealth", math.floor(max * J.HEALTH))
    LOG("%s built something stronger: health %d -> %d", K.nameOf(p), max, math.floor(max * J.HEALTH))
end
function J.wrapBuild(why)
    if J.built or type(buildUtil) ~= "table" or type(buildUtil.checkCorner) ~= "function" then return end
    J.built = true
    local orig = buildUtil.checkCorner
    buildUtil.checkCorner = function(x, y, z, north, thumpable, item, ...)
        pcall(J.stronger, thumpable, item)
        return orig(x, y, z, north, thumpable, item, ...)
    end
    LOG("buildings are watched (%s)", why)
end
J.wrap("loading")
if Events then
    local function all(why) J.wrap(why); J.wrapBuild(why) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() all("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() all("server started") end) end
end

return J
