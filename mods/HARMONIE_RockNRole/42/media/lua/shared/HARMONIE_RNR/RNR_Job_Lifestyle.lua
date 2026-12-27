--============================================================================
-- HARMONIE - ROCK N ROLE 1.15.0: the five professions of the Lifestyle circle (shared)
--
-- Performer, Housekeeper, Temple Kid, Therapist, Artist. They are only there
-- while the mod Lifestyle: Hobbies is (K.findCircles in RNR_Core.lua).
--
-- What somebody does right now (music, dance, clean, zen, art) is known from
-- the running action. Only the player's own game sees its queue, so it says
-- so (command "doing", at a change and every few seconds); the world side
-- keeps it for a short time and gives the effect. Nothing but comfort hangs on it.
-- Yoga is a hidden skill inside Lifestyle, no skill of the game: it counts as "zen".
-- All amounts "every 10 seconds" are given in tenths, once a second.
--============================================================================

require "HARMONIE_RNR/RNR_Work"
require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Job_Paramedic"
local K = HARMONIE_RNR
local FX, S, call = K.FX, K.Server, K.call
K.Life = K.Life or {}
local J = K.Life
local function LOG(fmt, ...) K.log("Lifestyle", fmt, ...) end

-- the actions of Lifestyle (its lua/shared/TimedActions), by what they are
J.KIND = {
    PlayInstrumentActionNew = "music", PlayInstrumentVocal = "music", PlayInstrumentTraining = "music", PlayDJBoothAction = "music",
    PlayerIsDancingToMusic = "dance", LSDanceGroup = "dance", LSDanceCouple = "dance",
    CleanRoomAction = "clean", LSCleanObject = "clean", LSUnclogToilet = "clean",
    LSMeditateAction = "zen", LSYogaAction = "zen",
    LSCanvasPaintingAction = "art", LSCanvasAction = "art", LSSculptingAction = "art", LSSculptingNewAction = "art",
}
J.KINDS = { music = true, dance = true, clean = true, zen = true, art = true }
J.CLEAN = { "CleanRoomAction", "LSUnclogToilet" }
J.HOLD_MS, J.TELL_MS = 12000, 5000

-- the numbers (RNR_Tune.lua makes them adjustable). Amounts of a mood: 0 to 100
J.STAGE, J.FEET = 4, 0.25
J.SHOW = { range = 12, calm = 3 }
J.RALLY = { range = 12, give = 0.20 }
J.BIG = { range = 12, save = 0.40 }
J.QUICK, J.BACK, J.SPOTLESS, J.HURRY, J.STORM = 0.15, 0.25, 4, 0.20, 8
J.SWEEP, J.BREATH, J.EVEN = 3, 0.03, 0.20
J.COMPOSED = { panic = 50, stress = 30 }
J.COLORS = 3
J.WORDS = { range = 3, stress = 30, sad = 20 }
J.CIRCLE = { range = 12, calm = 3 }
J.GROUP = 12
J.ENCORE = 30        -- seconds more for a show played to its end
J.JOY, J.IDEA = 3, 0.10
J.LULLABY = { range = 12, panic = 40, stress = 20 }
J.MASTER = { range = 12, xp = 0.20 }
J.STILL = { range = 15, near = 3, save = 0.60 }
J.STEADY = { range = 8, slow = 0.50 }

-- ------------------------------------------------------------------ what somebody does now
-- this player's own game: the first action of the queue
function J.look(p)
    if not ISTimedActionQueue or not ISTimedActionQueue.getTimedActionQueue then return nil end
    local ok, q = pcall(ISTimedActionQueue.getTimedActionQueue, p)
    local a = ok and type(q) == "table" and type(q.queue) == "table" and q.queue[1] or nil
    return a and J.KIND[tostring(a.Type)] or nil
end
S.H.doing = function(p, e, args)
    local mem, k = FX.memOf(p), args.k
    if k ~= nil and not J.KINDS[k] then return end
    if k ~= (mem.doing and mem.doing.k) then K.logOnce("doing:" .. S.key(p) .. tostring(k), "Lifestyle", "%s: %s (logged once)", S.key(p), k and "does " .. k or "stopped") end
    mem.doing = k and { k = k, till = K.nowMs() + J.HOLD_MS } or nil
end
-- (world side) a, b: one of these kinds
function J.does(p, a, b)
    local d = FX.memOf(p).doing
    return d ~= nil and d.till > K.nowMs() and (d.k == a or d.k == b) and not call(p, "isAsleep")
end
-- everybody alive within range, the player first
function J.near(p, range)
    local out = { p }
    for _, q in ipairs(S.players()) do
        if q ~= p and not call(q, "isDead") and FX.dist(p, q) <= range then out[#out + 1] = q end
    end
    return out
end
-- takes n points (0-100) off a mood
local PART = { STRESS = 100, ENDURANCE = 100 }
local function ease(p, list)
    local c = {}
    for name, n in pairs(list) do
        local v = FX.stat(p, name)
        if v and v > 0 and n > 0 then c[name] = -n / (PART[name] or 1) end
    end
    FX.stats(p, c)
end
-- while p does it: a tenth of n, each second
local function whileDoing(abId, stat, n, a, b)
    FX.def(abId, {})
    FX.eachSecond(abId, function(p)
        if not J.does(p, a, b) or (FX.stat(p, stat) or 0) <= 0 then return end
        ease(p, { [stat] = n() / 10 })
        K.tally(abId, "hit")
    end)
end

-- ------------------------------------------------------------------ performer
whileDoing("performer.joy_of_stage", "BOREDOM", function() return J.STAGE end, "music", "dance")
FX.def("performer.light_feet", {})
FX.saver("performer.light_feet", function(p) return J.does(p, "dance") and J.FEET or 0 end)
FX.def("performer.street_show", {})
FX.eachSecond("performer.street_show", function(p)
    if not J.does(p, "music") then return end
    for _, q in ipairs(J.near(p, J.SHOW.range)) do
        if q ~= p and (FX.stat(q, "BOREDOM") or 0) > 0 then ease(q, { BOREDOM = J.SHOW.calm / 10 }); K.tally("performer.street_show", "hit") end
    end
end)
-- fn for everybody near; the others are told whose ability it was
local function forAll(p, abId, range, key, fn)
    local list = J.near(p, range)
    for _, q in ipairs(list) do
        fn(q)
        FX.receive(q, abId, p, nil, key, K.nameOf(p))
    end
    return #list
end
FX.def("performer.rally", {
    cd = 300,
    use = function(p)
        local n = forAll(p, "performer.rally", J.RALLY.range, "IGUI_RNR_Msg_lfRally", function(q) FX.stats(q, { ENDURANCE = J.RALLY.give }) end)
        return true, "IGUI_RNR_Msg_lfNear", n
    end,
})
local BIG = "performer.big_show"
-- a show lasts as long as somebody plays: stop and it is over, play it through and it goes on once more
-- (with the sandbox ExtraNeeds off it just runs)
local function show(more)
    return function(p, e, on)
        if not K.on("ExtraNeeds") then return end
        if J.does(p, "music", more and "dance" or nil) then on.quiet = 0 else on.quiet = (on.quiet or 0) + 1 end
        if on.quiet >= 3 then
            on.till = 0
            return FX.tell(p, "IGUI_RNR_Msg_lfOver", nil, nil, true)
        end
        if more and not on.more and on.till - K.nowMs() < 1500 then
            on.more, on.till = true, on.till + J.ENCORE * 1000
            FX.tell(p, "IGUI_RNR_Msg_lfEncore", J.ENCORE)
            FX.pushTimes(p, e)
        end
    end
end
FX.def(BIG, {
    cd = 1800, dur = 60, tick = show(true), aura = function() return J.BIG.range end, told = "IGUI_RNR_Msg_lfShow",
    use = function(p)
        FX.start(p, BIG)
        return true, "IGUI_RNR_Msg_lfNear", #J.near(p, J.BIG.range)
    end,
})
-- is somebody near who runs this? (world side; himself included)
function J.under(p, abId, range)
    for _, q in ipairs(S.players()) do
        if FX.running(q, abId) and not call(q, "isDead") and (q == p or FX.dist(p, q) <= range) then return true end
    end
    return false
end
local before = FX.guestSaver
FX.guestSaver = function(p, mem)
    local s = before and before(p, mem) or 0
    if J.under(p, BIG, J.BIG.range) then s = s + J.BIG.save; K.tally(BIG, "hit") end
    return s
end

-- ------------------------------------------------------------------ housekeeper
FX.def("housekeeper.quick_broom", {})
FX.work(J.CLEAN, "housekeeper.quick_broom", function() return J.QUICK end)
FX.def("housekeeper.easy_back", {})
FX.saver("housekeeper.easy_back", function(p) return J.does(p, "clean") and J.BACK or 0 end)
whileDoing("housekeeper.spotless_mood", "BOREDOM", function() return J.SPOTLESS end, "clean")
local HURRY = "housekeeper.hurry_up"
FX.def(HURRY, { cd = 300, dur = 60, use = function(p) FX.start(p, HURRY); return true, "IGUI_RNR_Msg_lfHurry" end })
J.HANDS = { "ISHandcraftAction", "ISAddItemInRecipe", "ISMoveablesAction", "ISDismantleAction", "CleanRoomAction", "LSUnclogToilet" }
for _, name in ipairs(K.Paramedic and K.Paramedic.AID or {}) do J.HANDS[#J.HANDS + 1] = name end
FX.work(J.HANDS, HURRY, function(p) return K.runs(p, HURRY) and J.HURRY or 0 end)
-- scrubbing a bath or a sink has no length of its own (-1): it goes in steps,
-- and the seconds of a step are the two numbers calcCRate leaves behind
function J.wrap(why)
    local A = LSCleanObject
    if J.wrapped or type(A) ~= "table" or type(A.calcCRate) ~= "function" then return end
    J.wrapped = true
    local orig = A.calcCRate
    A.calcCRate = function(self, ...)
        local v = orig(self, ...)
        local p = self.character
        local share = (K.has(p, "housekeeper.quick_broom") and J.QUICK or 0) + (K.has(p, HURRY) and K.runs(p, HURRY) and J.HURRY or 0)
        if share <= 0 or not tonumber(v) then return v end
        share = math.max(0, math.min(0.9, K.capped("WorkTime", share, 0)))
        if tonumber(self.cleanRate) then self.cleanRate = math.max(1, math.floor(self.cleanRate * (1 - share) + 0.5)) end
        return v * (1 - share)
    end
    LOG("scrubbing is watched (%s)", why)
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end
FX.def("housekeeper.cleaning_storm", {
    cd = 1800,
    use = function(p)
        local cell = getCell and getCell()
        local x, y, z = FX.pos(p)
        x, y = math.floor(x), math.floor(y)
        local n, r = 0, J.STORM
        for sx = x - r, x + r do
            for sy = y - r, y + r do
                local sq = (sx - x) ^ 2 + (sy - y) ^ 2 <= r * r and call(cell, "getGridSquare", sx, sy, z) or nil
                -- the same call the game and Lifestyle use when a floor is mopped
                if sq and call(sq, "haveBlood") == true then call(sq, "removeBlood", false, false); n = n + 1 end
            end
        end
        if n == 0 then return false, "IGUI_RNR_Why_lfNoBlood" end
        return true, "IGUI_RNR_Msg_lfStorm", n
    end,
})

-- ------------------------------------------------------------------ temple kid
whileDoing("temple_kid.calm_sweeping", "STRESS", function() return J.SWEEP end, "clean")
FX.def("temple_kid.deep_breath", {})
FX.eachSecond("temple_kid.deep_breath", function(p)
    if not J.does(p, "zen") or (FX.stat(p, "ENDURANCE") or 1) >= 1 then return end
    FX.stats(p, { ENDURANCE = J.BREATH / 10 })
    K.tally("temple_kid.deep_breath", "hit")
end)
FX.def("temple_kid.even_temper", {})
FX.eachSecond("temple_kid.even_temper", function(p, e, mem)
    local v = FX.stat(p, "STRESS")
    if not v then return end
    -- looked at some time ago (the ability was off): not a rise of now
    local was = mem.temper and K.nowMs() - mem.temperAt < 5000 and mem.temper or nil
    if was and v > was then
        FX.stats(p, { STRESS = -(v - was) * J.EVEN })
        K.tally("temple_kid.even_temper", "hit")
        v = FX.stat(p, "STRESS") or v
    end
    mem.temper, mem.temperAt = v, K.nowMs()
end)
FX.def("temple_kid.composed_mind", {
    cd = 300,
    use = function(p)
        if (FX.stat(p, "PANIC") or 0) < 1 and (FX.stat(p, "STRESS") or 0) < 0.01 then return false, "IGUI_RNR_Why_lfFine" end
        ease(p, { PANIC = J.COMPOSED.panic, STRESS = J.COMPOSED.stress })
        return true, "IGUI_RNR_Msg_lfCalm"
    end,
})
local STILL = "temple_kid.still_mind"
local function still(p) ease(p, { PANIC = 100, STRESS = 100 }) end
FX.def(STILL, {
    cd = 1800, dur = 60, tick = still,
    use = function(p)
        still(p)
        FX.start(p, STILL)
        -- the far ones lose the one who stands still (RNR_Survive.lua is read later)
        local n = K.Survive and K.Survive.lose(p, J.STILL.range, J.STILL.near) or 0
        LOG("%s stands still: %d zombie(s) lost sight", K.nameOf(p), n)
        return true, "IGUI_RNR_Msg_lfStill"
    end,
})
FX.saver(STILL, function(p) return FX.running(p, STILL) and J.STILL.save or 0 end)

-- ------------------------------------------------------------------ therapist
-- what makes people sad or bored takes longer: a part of every rise is taken back
local STEADY = "therapist.steady_heart"
FX.def(STEADY, {})
FX.eachSecond(STEADY, function(p)
    local now = K.nowMs()
    for _, q in ipairs(J.near(p, J.STEADY.range)) do
        local m = FX.memOf(q)
        local was = m.steady
        -- two therapists: once is enough
        if not was or now - was.at > 700 then
            local c, hit = { at = now }, false
            for _, name in ipairs({ "UNHAPPINESS", "BOREDOM" }) do
                local v = FX.stat(q, name) or 0
                if was and now - was.at < 5000 and v > was[name] then
                    FX.stats(q, { [name] = -(v - was[name]) * J.STEADY.slow })
                    v, hit = FX.stat(q, name) or v, true
                end
                c[name] = v
            end
            m.steady = c
            if hit then K.tally(STEADY, "hit") end
        end
    end
end)
whileDoing("therapist.soothing_colors", "STRESS", function() return J.COLORS end, "art")
FX.def("therapist.kind_words", {
    cd = 300, person = J.WORDS.range,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.WORDS.range, function(_, _, target)
            if (FX.stat(target, "STRESS") or 0) < 0.01 and (FX.stat(target, "UNHAPPINESS") or 0) < 1 then return false, "IGUI_RNR_Why_lfFine" end
            ease(target, { STRESS = J.WORDS.stress, UNHAPPINESS = J.WORDS.sad })
            FX.receive(target, abId, p, nil, "IGUI_RNR_Msg_lfKind", K.nameOf(p))
            return true, "IGUI_RNR_Msg_lfKindDone", K.nameOf(target)
        end)
    end,
})
FX.def("therapist.quiet_circle", {})
FX.eachSecond("therapist.quiet_circle", function(p)
    for _, q in ipairs(J.near(p, J.CIRCLE.range)) do
        if q ~= p and J.does(q, "zen") and (FX.stat(q, "STRESS") or 0) > 0 then ease(q, { STRESS = J.CIRCLE.calm / 10 }); K.tally("therapist.quiet_circle", "hit") end
    end
end)
FX.def("therapist.group_session", {
    cd = 2400,
    use = function(p)
        return true, "IGUI_RNR_Msg_lfNear", forAll(p, "therapist.group_session", J.GROUP, "IGUI_RNR_Msg_lfGroup", function(q) ease(q, { STRESS = 100, BOREDOM = 100, UNHAPPINESS = 100 }) end)
    end,
})

-- ------------------------------------------------------------------ artist
whileDoing("artist.joyful_work", "UNHAPPINESS", function() return J.JOY end, "art", "music")
FX.def("artist.inspiration", {})
FX.def("artist.lullaby", {
    cd = 300,
    use = function(p)
        -- only sung: half of it
        local part = (not K.on("ExtraNeeds") or FX.instrument(p)) and 1 or 0.5
        return true, "IGUI_RNR_Msg_lfNear", forAll(p, "artist.lullaby", J.LULLABY.range, "IGUI_RNR_Msg_lfLullaby", function(q) ease(q, { PANIC = J.LULLABY.panic * part, STRESS = J.LULLABY.stress * part }) end)
    end,
})
local MASTER = "artist.masterwork"
FX.def(MASTER, {
    cd = 2400, dur = 60, tick = show(false), aura = function() return J.MASTER.range end, told = "IGUI_RNR_Msg_lfWork",
    use = function(p)
        FX.start(p, MASTER)
        return true, "IGUI_RNR_Msg_lfNear", #J.near(p, J.MASTER.range)
    end,
})
-- a part on top of XP that somebody gets; what we add ourselves is not counted again
function J.onXP(p, perk, amount)
    amount = tonumber(amount) or 0
    if K.addingXP or S.nudging or amount <= 0 or not K.authority() or not K.isPlayer(p) then return end
    local id = K.idOf(perk)
    if not id then return end
    local share = 0
    if (id == "Music" or id == "Art") and K.has(p, "artist.inspiration") then share = share + J.IDEA; K.tally("artist.inspiration", "hit") end
    if J.under(p, MASTER, J.MASTER.range) then share = share + J.MASTER.xp; K.tally(MASTER, "hit") end
    if share <= 0 then return end
    K.addingXP = true
    pcall(FX.xp, p, id, amount * share)
    K.addingXP = false
end
if Events and Events.AddXP then Events.AddXP.Add(function(p, perk, amount) J.onXP(p, perk, amount) end) end

local PIECE = "artist.finished_piece"
FX.def(PIECE, {})
for _, name in ipairs({ "LSCanvasPaintingAction", "LSSculptingAction" }) do
    FX.finished(name, PIECE, function(action)
        local p = action.character
        if (FX.stat(p, "BOREDOM") or 0) <= 0 then return end
        ease(p, { BOREDOM = 100 })
        K.tally(PIECE, "hit")
        FX.tell(p, "IGUI_RNR_Msg_lfPiece")
    end)
end

return J
