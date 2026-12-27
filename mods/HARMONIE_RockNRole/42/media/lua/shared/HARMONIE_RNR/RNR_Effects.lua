--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: what an opened ability DOES (shared)
--
-- One file per profession (RNR_Job_*.lua) says it with FX.def(abId, {...}):
--   cd      seconds until it can be used again (real time)
--   dur     seconds it stays on (real time)
--   use     function(p, e, args) -> true            done, the cooldown starts
--                                   false, key, a1  refused, nothing is used up
--                                   nil, key, a1    it goes on by itself later
--   tick    function(p, e, on) once a second while it is on (server side)
--   learn   { recipe names } taught when it is open
--   window  name of the client window it opens
-- An ability without a def has no effect yet and says so everywhere.
--
-- The world side (single player, MP the server) decides everything here:
-- opened? both skills high enough? cooldown? close enough? The client only
-- asks ("use" {slot}) and shows. Cooldowns are real time in the character's
-- record (they survive a restart); what is running is kept in memory.
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
require "HARMONIE_RNR/RNR_Server"
local K = HARMONIE_RNR
local S = K.Server
local call = K.call
K.FX = K.FX or {}
local FX = K.FX
FX.DEF = FX.DEF or {}
FX.on = FX.on or {}          -- [character key] = { [ability] = { till = ms, ... } }
FX.asks = FX.asks or {}      -- questions to another player that wait for an answer
FX.later = FX.later or {}    -- things that happen in a few seconds
FX.noLearn = FX.noLearn or {}
local function LOG(fmt, ...) K.log("Effects", fmt, ...) end

function FX.def(abId, t) FX.DEF[abId] = t end
function K.works(abId) return FX.DEF[abId] ~= nil end
function FX.rand(n) return ZombRand and ZombRand(n) or math.random(0, n - 1) end

-- the keys first: the game's Lua must not lose an entry while it walks a table
function FX.keys(t)
    local out = {}
    for k in pairs(t or {}) do out[#out + 1] = k end
    return out
end

-- ------------------------------------------------------------------ does this character have it, right now?
function K.has(p, abId)
    if not FX.DEF[abId] or not K.on("AbilityEffects") or not K.isPlayer(p) then return false end
    if K.authority() then
        local e = S.entry(p)
        return e ~= nil and not e.dead and K.active(e, abId)
    end
    -- a client knows only about itself
    local C = K.Client
    return C ~= nil and C.st ~= nil and p == C.me() and K.active(C.st, abId)
end
-- the owner of a trap may be away: ask by name (world side)
function K.ownerHas(user, abId)
    if not user or not FX.DEF[abId] or not K.on("AbilityEffects") then return false end
    for _, p in ipairs(S.players()) do if call(p, "getUsername") == user then return K.has(p, abId) end end
    local e = isServer and isServer() and S.store().chars[user] or nil
    return e ~= nil and not e.dead and K.active(e, abId)
end

-- ------------------------------------------------------------------ stats (the world side changes them, then tells the player's game)
local BIT = { BOREDOM = 1, ENDURANCE = 3, FATIGUE = 4, FOOD_SICKNESS = 6, HUNGER = 7, PAIN = 12, PANIC = 13, STRESS = 17, THIRST = 19, UNHAPPINESS = 20 }
function FX.stat(p, name)
    local id = CharacterStat and CharacterStat[name]
    return id and tonumber(call(call(p, "getStats"), "get", id)) or nil
end
local function bitOf(name)
    if SyncPlayerStatsPacket and SyncPlayerStatsPacket.getBitMaskForStat then
        local ok, v = pcall(SyncPlayerStatsPacket.getBitMaskForStat, CharacterStat[name])
        if ok and tonumber(v) and tonumber(v) > 0 then return tonumber(v) end
    end
    return 2 ^ (BIT[name] or 0)
end
-- changes = { STAT = amount }: added, kept inside the stat's own range by the game
function FX.stats(p, changes)
    local stats, mask = call(p, "getStats"), 0
    if not stats or not CharacterStat then return end
    for name, n in pairs(changes) do
        local id = CharacterStat[name]
        local v = id and FX.stat(p, name)
        if v and n ~= 0 then
            local top = (name == "ENDURANCE" or name == "FATIGUE" or name == "HUNGER" or name == "THIRST" or name == "STRESS") and 1 or 100
            call(stats, "set", id, math.max(0, math.min(top, v + n)))
            mask = mask + bitOf(name)
        end
    end
    if mask > 0 and isServer and isServer() and syncPlayerStats then pcall(syncPlayerStats, p, math.floor(mask)) end
end
-- every body part, 0 .. n-1
function FX.parts(p)
    local out = {}
    local list = call(call(p, "getBodyDamage"), "getBodyParts")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do out[#out + 1] = list:get(i) end
    return out
end
local STIFF_BIT = 1099511627776      -- the game's bit for stiffness in syncBodyPart
-- share = 0.3 takes 30 percent of the stiffness off every part -> parts eased
function FX.ease(p, share)
    local n = 0
    for _, part in ipairs(FX.parts(p)) do
        local v = tonumber(call(part, "getStiffness")) or 0
        if v > 0 and part.setStiffness then
            call(part, "setStiffness", v * (1 - share))
            if isServer and isServer() and syncBodyPart then pcall(syncBodyPart, part, STIFF_BIT) end
            n = n + 1
        end
    end
    return n
end

-- ------------------------------------------------------------------ where people are
function FX.pos(o) return tonumber(call(o, "getX")) or 0, tonumber(call(o, "getY")) or 0, math.floor(tonumber(call(o, "getZ")) or 0) end
function FX.dist(a, b)
    local x1, y1, z1 = FX.pos(a)
    local x2, y2, z2 = FX.pos(b)
    if z1 ~= z2 then return 9999 end
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end
function FX.byName(user)
    if not user then return nil end
    for _, p in ipairs(S.players()) do if K.nameOf(p) == user then return p end end
    return nil
end
-- living zombies around a character: { z = zombie, d = distance, front = -1 .. 1 }, nearest first
function FX.zombies(p, range)
    local out = {}
    local list = call(getCell and getCell(), "getZombieList")
    local px, py, pz = FX.pos(p)
    local fx, fy = tonumber(call(p, "getForwardDirectionX")) or 0, tonumber(call(p, "getForwardDirectionY")) or 0
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local z = list:get(i)
        if z then
            local x, y, zz = FX.pos(z)
            local dx, dy = x - px, y - py
            if zz == pz and math.abs(dx) <= range and math.abs(dy) <= range then
                local d = math.sqrt(dx * dx + dy * dy)
                if d <= range and not call(z, "isDead") then
                    out[#out + 1] = { z = z, d = d, front = d < 0.05 and 1 or (dx * fx + dy * fy) / d }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end
-- how a zombie falls or stumbles; run on the deciding side AND on every
-- player's game near it (in MP a zombie is moved by one of them)
function FX.shove(z, down)
    if call(z, "isDead") then return end
    if down and z.knockDown then call(z, "knockDown", false) else call(z, "setStaggerBack", true) end
end
FX.NEAR = 80
function FX.shoveAll(p, list)
    local send = {}
    for _, q in ipairs(list) do
        local x, y = FX.pos(q.z)
        FX.shove(q.z, q.down)
        send[#send + 1] = { id = tonumber(call(q.z, "getOnlineID")), x = x, y = y, down = q.down == true }
    end
    if not (isServer and isServer()) or #send == 0 then return end
    for _, o in ipairs(S.players()) do
        local x, y = FX.pos(o)
        local px, py = FX.pos(p)
        if math.abs(x - px) <= FX.NEAR and math.abs(y - py) <= FX.NEAR then K.toClient(o, "shove", { list = send }) end
    end
end

-- ------------------------------------------------------------------ cooldown and what is running
function FX.cooldown(abId) return (FX.DEF[abId] and FX.DEF[abId].cd or 0) * math.max(0, K.num("CooldownPercent")) / 100 end
function FX.left(e, abId) return math.max(0, (tonumber(e.cd and e.cd[abId]) or 0) - K.nowMs()) end
function FX.startCd(e, abId)
    e.cd = e.cd or {}
    local sec = FX.cooldown(abId)
    e.cd[abId] = sec > 0 and K.nowMs() + sec * 1000 or nil
end
function FX.running(p, abId)
    local t = FX.on[S.key(p)]
    local o = t and t[abId]
    if o and o.till > K.nowMs() and K.on("AbilityEffects") then return o end
    return nil
end
function FX.start(p, abId, more)
    local k = S.key(p)
    FX.on[k] = FX.on[k] or {}
    local o = more or {}
    o.p, o.till = p, K.nowMs() + (FX.DEF[abId].dur or 0) * 1000
    FX.on[k][abId] = o
    return o
end
function FX.stop(p, abId)
    local t = FX.on[S.key(p)]
    if t and t[abId] and t[abId].felt then FX.auraEnd(t[abId], abId) end
    if t then t[abId] = nil end
end
-- ms left of both, for the client's four slots
function FX.times(p, e)
    local cd, on = {}, {}
    for abId in pairs(e.cd or {}) do
        local n = FX.left(e, abId)
        if n > 0 then cd[abId] = n end
    end
    for abId, o in pairs(FX.on[S.key(p)] or {}) do
        local n = o.till - K.nowMs()
        if n > 0 then on[abId] = n end
    end
    return cd, on
end
function FX.pushTimes(p, e)
    local cd, on = FX.times(p, e)
    K.toClient(p, "times", { cd = cd, on = on })
end
-- joins the big state answer (S.stateOf)
function FX.state(p, e, st)
    st.cd, st.on = FX.times(p, e)
    st.logs = K.copy(S.store().logs)
end

-- ------------------------------------------------------------------ what is missing to use it
-- d.lack(p, pick) -> { { ic, key, n } }: things in hand, in the bags or beside you. The same
-- function makes the box grey on the screen and is asked again by the server.
-- Without a choice made yet: nothing is missing as long as one choice works.
function FX.lack(p, abId, pick)
    local d = FX.DEF[abId]
    if not p or not d then return {} end
    -- more to be so or to have (RNR_Cast.lua)
    local more = FX.extra and FX.extra(p, abId, pick) or {}
    if not d.lack then return more end
    local best
    for _, x in ipairs(pick and { pick } or d.picks or { false }) do
        local ok, list = pcall(d.lack, p, x or nil)
        if not ok then K.logOnce("lack:" .. abId, "Effects", "%s could not look for its things: %s", abId, tostring(list)); return {} end
        if not best or #list < #best then best = list end
    end
    best = best or {}
    for _, m in ipairs(more) do
        local have = false
        for _, b in ipairs(best) do have = have or b.key == m.key end
        if not have then best[#best + 1] = m end
    end
    return best
end
-- for a message: the player's own game puts the words in (RNR_Box: BX.word)
function FX.lackWord(list)
    local out = {}
    for i, m in ipairs(list) do out[i] = m.key .. (m.n and "*" .. m.n or "") end
    return "lack:" .. table.concat(out, ";")
end

-- ------------------------------------------------------------------ somebody else's ability reaches you: you are told (1.18.0)
-- sec = how long it lasts (nil: at once and over). key, a1 = what it did, in words
function FX.receive(q, abId, from, sec, key, a1)
    if q == from or call(q, "isDead") then return end
    K.toClient(q, "got", { ab = abId, from = K.nameOf(from), ms = sec and math.floor(sec * 1000) or nil, key = key, a1 = a1 ~= nil and tostring(a1) or nil })
    K.tally(abId, "other")
end
-- d.aura = fn(p, o) -> tiles (d.told = the words of it, or only whose it is): who comes in is told and who goes out as well
-- (o.at = { x, y, z }: the place it was laid down, else it goes along with p)
function FX.inside(p, o, q, range)
    if not o.at then return q == p or FX.dist(p, q) <= range end
    local x, y, z = FX.pos(q)
    return z == o.at[3] and (x - o.at[1]) ^ 2 + (y - o.at[2]) ^ 2 <= range * range
end
function FX.auraTick(p, o, abId, range)
    o.felt = o.felt or {}
    local now = {}
    for _, q in ipairs(S.players()) do
        if q ~= p and not call(q, "isDead") and FX.inside(p, o, q, range) then
            local k = S.key(q)
            now[k] = q
            if not o.felt[k] then FX.receive(q, abId, p, (o.till - K.nowMs()) / 1000, FX.DEF[abId].told, K.nameOf(p)) end
        end
    end
    for k, q in pairs(o.felt) do if not now[k] then K.toClient(q, "gotOff", { ab = abId }) end end
    o.felt = now
end
function FX.auraEnd(o, abId)
    for _, q in pairs(o.felt) do K.toClient(q, "gotOff", { ab = abId }) end
    o.felt = nil
end
-- everybody it reaches right now, the owner first
function FX.around(p, o, range)
    local out = {}
    for _, q in ipairs(S.players()) do if not call(q, "isDead") and FX.inside(p, o or {}, q, range) then
        if q == p then table.insert(out, 1, q) else out[#out + 1] = q end
    end end
    return out
end

-- ------------------------------------------------------------------ pressing a slot
-- everything that is asked before it is done -> true, or false, key, a1
function FX.ready(p, e, abId, pick)
    local d = FX.DEF[abId]
    if not d or not d.use then return false, "IGUI_RNR_NoEffectYet" end
    if not K.on("AbilityEffects") then return false, "IGUI_RNR_Why_effectsOff" end
    if not K.active(e, abId) then return false, K.abOff(abId) and "IGUI_RNR_Cond_off" or "IGUI_RNR_Why_paused" end
    if call(p, "isDead") or call(p, "isAsleep") then return false, "IGUI_RNR_Why_notNow" end
    if FX.running(p, abId) then return false, "IGUI_RNR_Why_running" end
    local left = FX.left(e, abId)
    if left > 0 then return false, "IGUI_RNR_Why_cooldown", math.ceil(left / 1000) end
    local lack = FX.lack(p, abId, pick)
    if #lack > 0 then return false, "IGUI_RNR_Why_lack", FX.lackWord(lack), true end
    return true
end
-- what a press means: a slot, or (from the crafting window) a craft ability by its name
function FX.abOf(e, args)
    if args.ab ~= nil then
        local a, d = K.ABILITY[args.ab], FX.DEF[args.ab]
        return a and a.id == args.ab and a.type == "C" and d and d.use and args.ab or nil
    end
    return e.eq and e.eq[math.floor(tonumber(args.slot) or 0)] or nil
end
function FX.use(p, e, args)
    local abId = FX.abOf(e, args)
    if not abId then return false, "IGUI_RNR_Why_emptySlot" end
    local ok, why, a1, a2 = FX.ready(p, e, abId, args.pick)
    -- refused before anything was looked for: said, not counted
    if not ok and not a2 then return false, why, a1 end
    a2 = nil
    if ok then
        if not FX.worked(p, abId) then ok, why = false, "IGUI_RNR_Why_castFirst"
        else ok, why, a1, a2 = FX.DEF[abId].use(p, e, args, abId) end
    end
    if ok ~= false then FX.payFor(p, abId, "begin") end
    if ok then
        FX.did(p, abId)
        FX.startCd(e, abId)
        LOG("%s used %s (cooldown %.0f s)", S.key(p), abId, FX.cooldown(abId))
        K.used(p, abId)
    elseif ok == false then
        LOG("%s could not use %s: %s %s", S.key(p), abId, tostring(why), tostring(a1 or ""))
        K.tally(abId, "no")
    end
    return ok, why, a1, a2
end

-- ------------------------------------------------------------------ something done to a person: self at once, another player is asked first
FX.ASK_MS = 30000
-- run(p, e, target) -> ok, key, a1 (as use). Checked again after the answer.
function FX.person(p, e, args, abId, range, run)
    local target = args.to and FX.byName(args.to) or p
    if not target or call(target, "isDead") then return false, "IGUI_RNR_Why_noPerson" end
    if target ~= p and FX.dist(p, target) > range then return false, "IGUI_RNR_Why_far", K.nameOf(target) end
    if target == p or not (isServer and isServer()) then return run(p, e, target) end
    for _, id in ipairs(FX.keys(FX.asks)) do if FX.asks[id].from == S.key(p) then FX.asks[id] = nil end end
    FX.askN = (FX.askN or 0) + 1
    FX.asks[FX.askN] = { from = S.key(p), to = S.key(target), ab = abId, till = K.nowMs() + FX.ASK_MS, range = range, run = run }
    K.toClient(target, "ask", { id = FX.askN, from = K.nameOf(p), ab = abId })
    LOG("%s asks %s for %s", S.key(p), S.key(target), abId)
    return nil, "IGUI_RNR_Msg_asked", K.nameOf(target)
end
local function tell(p, key, a1, a2, bad)
    K.toClient(p, "msg", { key = key, a1 = a1 ~= nil and tostring(a1) or nil, a2 = a2 ~= nil and tostring(a2) or nil, bad = bad == true })
end
FX.tell = tell
function FX.answer(target, args)
    local q = FX.asks[tonumber(args.id) or 0]
    if not q or q.to ~= S.key(target) then return end
    FX.asks[tonumber(args.id)] = nil
    local p = FX.byName(q.from)
    if not p then return end
    if not args.yes or K.nowMs() > q.till then
        LOG("%s said no to %s (%s)", q.to, q.from, q.ab)
        return tell(p, "IGUI_RNR_Msg_saidNo", K.nameOf(target), nil, true)
    end
    local e = S.ensure(p, "answer")
    if not K.has(p, q.ab) or FX.left(e, q.ab) > 0 then return end
    if FX.dist(p, target) > q.range then return tell(p, "IGUI_RNR_Why_far", K.nameOf(target), nil, true) end
    local lack = FX.extra(p, q.ab)
    if #lack > 0 then return tell(p, "IGUI_RNR_Why_lack", FX.lackWord(lack), nil, true) end
    local ok, why, a1 = q.run(p, e, target)
    if ok then
        FX.did(p, q.ab)
        FX.startCd(e, q.ab)
        LOG("%s used %s on %s", q.from, q.ab, q.to)
        K.used(p, q.ab, "on " .. q.to)
    end
    if why then tell(p, why, a1, nil, ok == false) end
    FX.pushTimes(p, e)
end
-- fn in sec seconds (world side)
function FX.after(sec, fn) FX.later[#FX.later + 1] = { at = K.nowMs() + sec * 1000, fn = fn } end

-- ------------------------------------------------------------------ recipes an ability teaches
function FX.teach(p, e)
    if not K.on("AbilityEffects") or not p.learnRecipe then return end
    local new = {}
    for abId, d in pairs(FX.DEF) do
        if d.learn and K.active(e, abId) then
            for _, r in ipairs(d.learn) do
                if not FX.noLearn[r] and not call(p, "isRecipeActuallyKnown", r) then
                    call(p, "learnRecipe", r)
                    if call(p, "isRecipeActuallyKnown", r) then new[#new + 1] = r
                    else
                        FX.noLearn[r] = true
                        LOG("the game did not take the recipe %s -- not tried again", r)
                    end
                end
            end
        end
    end
    if #new == 0 then return end
    if isServer and isServer() and sendSyncPlayerFields then pcall(sendSyncPlayerFields, p, 1) end
    LOG("%s learned from abilities: %s", S.key(p), table.concat(new, ", "))
    tell(p, "IGUI_RNR_Msg_learned", tostring(#new))
end

-- ------------------------------------------------------------------ once a second while something runs, else nothing
function FX.onTick()
    local now = K.nowMs()
    if now < (FX.nextAt or 0) then return end
    FX.nextAt = now + 1000
    if #FX.later > 0 then
        local due, keep = {}, {}
        for _, x in ipairs(FX.later) do if now >= x.at then due[#due + 1] = x else keep[#keep + 1] = x end end
        FX.later = keep
        for _, x in ipairs(due) do
            local ok, err = pcall(x.fn)
            if not ok then K.logOnce("later:" .. tostring(err), "Effects", "a delayed effect FAILED: %s", tostring(err)) end
        end
    end
    for _, key in ipairs(FX.keys(FX.on)) do
        local list, n = FX.on[key], 0
        for _, abId in ipairs(FX.keys(list)) do
            local d, o = FX.DEF[abId], list[abId]
            local e = S.store().chars[key]
            local gone = call(o.p, "isDead") or not e
            if now >= o.till or gone then
                list[abId] = nil
                if d.done and not gone then pcall(d.done, o.p, e, o) end
                if o.felt then FX.auraEnd(o, abId) end
                LOG("%s: %s ended", key, abId)
            else
                n = n + 1
                K.tally(abId, "on")
                if d.aura then FX.auraTick(o.p, o, abId, d.aura(o.p, o)) end
                if d.tick then
                    local ok, err = pcall(d.tick, o.p, e, o)
                    if not ok then K.logOnce("tick:" .. abId, "Effects", "%s FAILED while running: %s", abId, tostring(err)) end
                end
            end
        end
        if n == 0 then FX.on[key] = nil end
    end
end

-- ------------------------------------------------------------------ messages from a client
S.H = S.H or {}
S.H.use = function(p, e, args)
    local now = K.nowMs()
    if now - (FX.usedAt and FX.usedAt[S.key(p)] or 0) < 300 then return end
    FX.usedAt = FX.usedAt or {}
    FX.usedAt[S.key(p)] = now
    FX.heard(p, args)
    local ok, why, a1, a2 = FX.use(p, e, args)
    if why then tell(p, why, a1, a2, ok == false) end
    FX.pushTimes(p, e)
end
S.H.answer = function(p, e, args) FX.answer(p, args) end

-- ------------------------------------------------------------------ admin tools
S.ADMIN.cooldowns = function(p, e)
    e.cd, e.treated, e.drunk = {}, nil, nil
    FX.on[S.key(p)] = nil
    return true
end
-- everything one profession needs to be tried: both skills 10, its five open
S.ADMIN.job = function(p, e, id, n)
    local pr = K.PROFS[math.floor(tonumber(n) or 0)]
    if not pr then return false end
    S.ADMIN.setLevel(p, e, pr.left, 10)
    S.ADMIN.setLevel(p, e, pr.right, 10)
    for _, a in ipairs(pr.abilities) do if e.ab[a.id] == nil then e.ab[a.id] = K.worldHours() end end
    -- its pressed ones into the slots
    local s = 0
    e.eq = {}
    for _, a in ipairs(pr.abilities) do
        if K.isHotbar(a) and s < K.SLOTS then s = s + 1; e.eq[s] = a.id end
    end
    FX.teach(p, e)
    return true
end

if Events and Events.OnTick then Events.OnTick.Add(function() if K.authority() then FX.onTick() end end) end

return FX
