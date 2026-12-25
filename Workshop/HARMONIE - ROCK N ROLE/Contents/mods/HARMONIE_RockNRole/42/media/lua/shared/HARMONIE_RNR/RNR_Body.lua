--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: what abilities do to a body (shared, world side)
--
-- One look at every player once a second; the professions only add to it:
--   FX.eachSecond(ability, fn(p, e, mem))     something of their own
--   FX.saver(ability, fn(p, e, mem) -> share) a share of the endurance used in
--                                             this second comes back (0.15 = 15
--                                             percent; below 0 = costs more)
--   FX.trait(ability, name, fn(p, e, mem))    the game's own trait while fn says
--                                             so: the game has no other place to
--                                             make steps quieter or a person
--                                             harder to see
-- An ability works only when it is open and both skills are high enough.
--
-- A trait we gave is written into the character (RNR_tr in its data, saved
-- with it) and in our record: after a crash the first look takes it away
-- again. A trait the player chose at the start is never touched.
--============================================================================

require "HARMONIE_RNR/RNR_Effects"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
local function LOG(fmt, ...) K.log("Body", fmt, ...) end
FX.PULSE, FX.SAVERS, FX.TRAITS = FX.PULSE or {}, FX.SAVERS or {}, FX.TRAITS or {}
FX.mem = FX.mem or {}            -- [character key] = things to remember between two looks (memory only)
FX.SAVE_MIN, FX.SAVE_MAX = -0.5, 0.9      -- the ends for everything together; the limit is the sandbox (K.capped)
FX.TRAIT_HOLD = 4500             -- ms a trait stays after its reason ended (no packet at every stop)

local function put(list, abId, q)
    for i, x in ipairs(list) do if x.ab == abId then list[i] = q; return end end
    list[#list + 1] = q
end
function FX.eachSecond(abId, fn) put(FX.PULSE, abId, { ab = abId, fn = fn }) end
function FX.saver(abId, fn) put(FX.SAVERS, abId, { ab = abId, fn = fn }) end
function FX.trait(abId, name, fn) FX.TRAITS[#FX.TRAITS + 1] = { ab = abId, name = name, fn = fn } end
function FX.memOf(p)
    local k = S.key(p)
    local m = FX.mem[k]
    if not m or m.p ~= p then m = { p = p }; FX.mem[k] = m end      -- a new character starts empty
    return m
end
-- does it run right now? both sides: the world knows, a client knows its own slots
function K.runs(p, abId)
    if K.authority() then return FX.running(p, abId) ~= nil end
    local SL, C = K.Slots, K.Client
    return SL ~= nil and C ~= nil and p == C.me() and SL.left(SL.on, abId) > 0
end

-- ------------------------------------------------------------------ small questions about a person
function FX.fast(p) return call(p, "isRunning") == true or call(p, "isSprinting") == true end
function FX.onFoot(p) return call(p, "getVehicle") == nil end
function FX.health(p) return tonumber(call(call(p, "getBodyDamage"), "getOverallBodyHealth")) or 100 end
-- the wounds that bleed: { part, i, t = the game's bleeding time }, the worst first
function FX.bleeding(p)
    local out = {}
    for i, part in ipairs(FX.parts(p)) do
        local t = tonumber(call(part, "getBleedingTime")) or 0
        if t > 0 then out[#out + 1] = { part = part, i = i - 1, t = t } end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end
-- the game's kinds: AXE BLUNT SMALL_BLUNT SPEAR LONG_BLADE SMALL_BLADE
function FX.weaponIs(w, kind)
    if not w or not instanceof(w, "HandWeapon") or not WeaponCategory or not WeaponCategory[kind] then return false end
    return call(call(w, "getScriptItem"), "containsWeaponCategory", WeaponCategory[kind]) == true
end
function FX.holds(p, kind) return FX.weaponIs(call(p, "getPrimaryHandItem"), kind) end
function FX.gun(p)
    local w = call(p, "getPrimaryHandItem")
    return w and instanceof(w, "HandWeapon") and call(w, "isRanged") == true and w or nil
end

-- a number for the lines on this player's screen (rhythm, dance, chain ...): sent when it changes
function FX.num(p, abId, n)
    local mem = FX.memOf(p)
    mem.num = mem.num or {}
    if (mem.num[abId] or 0) == n then return end
    mem.num[abId] = n
    K.toClient(p, "num", { ab = abId, n = n })
end
-- XP from an ability: no multiplier of books and boosts on top
function FX.xp(p, id, n)
    if n > 0 and addXpNoMultiplier and K.perk(id) then pcall(addXpNoMultiplier, p, K.perk(id), n) end
end

-- ------------------------------------------------------------------ traits
local PF_TRAITS = 2          -- the game's bit for "traits" in sendSyncPlayerFields
local function marked(p, name)
    local md = call(p, "getModData")
    return md ~= nil and type(md.RNR_tr) == "string" and md.RNR_tr:find(name .. ";", 1, true) ~= nil
end
local function mark(p, e, name, on)
    local md = call(p, "getModData")
    if md then
        local s = (type(md.RNR_tr) == "string" and md.RNR_tr or ""):gsub(name .. ";", "")
        if on then s = s .. name .. ";" end
        md.RNR_tr = s ~= "" and s or nil
    end
    e.tr = e.tr or {}
    e.tr[name] = on and true or nil
end
function FX.holdTrait(p, e, name, on)
    local id = CharacterTrait and CharacterTrait[name]
    local bag = id and call(p, "getCharacterTraits")
    if not bag or not bag.add or not bag.remove then return false end
    local ours = (e.tr and e.tr[name]) or marked(p, name)
    if not on and not ours then return false end
    local has = call(p, "hasTrait", id) == true
    if on and not has then
        call(bag, "add", id)
        mark(p, e, name, true)
    elseif not on and ours then
        if has then call(bag, "remove", id) end
        mark(p, e, name, false)
    else return false end
    if isServer and isServer() and sendSyncPlayerFields then pcall(sendSyncPlayerFields, p, PF_TRAITS) end
    K.logOnce("trait:" .. S.key(p) .. name .. tostring(on), "Body", "%s: the game's trait %s %s (logged once)", S.key(p), name, on and "given while an ability needs it" or "taken back")
    return true
end
function FX.traitLook(p, e, mem, now)
    mem.tr = mem.tr or {}
    local seen = {}
    for _, q in ipairs(FX.TRAITS) do
        seen[q.name] = seen[q.name] or false
        if K.has(p, q.ab) then
            local ok, want = pcall(q.fn, p, e, mem)
            if ok and want then mem.tr[q.name] = now end
        end
    end
    for name in pairs(seen) do
        FX.holdTrait(p, e, name, mem.tr[name] ~= nil and now - mem.tr[name] < FX.TRAIT_HOLD)
    end
end

-- ------------------------------------------------------------------ endurance
function FX.saveLook(p, e, mem)
    local v = FX.stat(p, "ENDURANCE")
    if not v then return end
    -- given back on the spot since the last look (a chopped tree): counts for the same limit
    local got, gotUlt = mem.got or 0, mem.gotUlt or 0
    mem.got, mem.gotUlt = nil, nil
    local drop = mem.en and mem.en - v or 0
    if drop > 0 then
        local used = drop + got + gotUlt
        local share, ult = got / used, gotUlt / used
        for _, q in ipairs(FX.SAVERS) do
            if K.has(p, q.ab) then
                local ok, n = pcall(q.fn, p, e, mem)
                if ok and tonumber(n) and n > 0 then K.tally(q.ab, "hit"); K.tally(q.ab, "save", used * n * 100) end
                if ok and K.isUlt(K.ABILITY[q.ab]) then ult = ult + (tonumber(n) or 0)
                elseif ok then share = share + (tonumber(n) or 0)
                else K.logOnce("saver:" .. q.ab, "Body", "%s FAILED: %s", q.ab, tostring(n)) end
            end
        end
        if FX.guestSaver then share = share + FX.guestSaver(p, mem) end      -- a good meal (RNR_Nature)
        share = math.max(FX.SAVE_MIN, math.min(FX.SAVE_MAX, K.capped("Endurance", share, ult)))
        local back = used * share - got - gotUlt
        if math.abs(back) > 0.000001 then
            FX.stats(p, { ENDURANCE = back })
            v = FX.stat(p, "ENDURANCE")
            mem.saved = (mem.saved or 0) + back
        end
    end
    mem.en = v
end

-- ------------------------------------------------------------------ the look, once a second
function FX.bodyTick()
    local now = K.nowMs()
    if now < (FX.bodyAt or 0) then return end
    FX.bodyAt = now + 1000
    for _, p in ipairs(S.players()) do
        local e = S.entry(p)
        if e and not e.dead and not call(p, "isDead") then
            local mem = FX.memOf(p)
            for _, q in ipairs(FX.PULSE) do
                if K.has(p, q.ab) then
                    local ok, err = pcall(q.fn, p, e, mem)
                    if not ok then K.logOnce("pulse:" .. q.ab, "Body", "%s FAILED: %s", q.ab, tostring(err)) end
                end
            end
            if FX.guestLook then FX.guestLook(p, mem) end      -- a good meal (RNR_Nature)
            FX.saveLook(p, e, mem)
            FX.traitLook(p, e, mem, now)
        end
    end
end
if Events and Events.OnTick then Events.OnTick.Add(function() if K.authority() then FX.bodyTick() end end) end

-- ------------------------------------------------------------------ marks on a player's own map (asked for when the map opens)
-- e.marks = { r = { {x,y}, ... } the way run, z = { {x,y}, ... } zombies seen, zh = the world hour of that }
S.H.marks = function(p, e)
    local mem = FX.memOf(p)
    if K.nowMs() - (mem.marksAt or 0) < 1500 then return end
    mem.marksAt = K.nowMs()
    K.toClient(p, "marks", FX.marksOf(p, e))
end
function FX.marksOf(p, e)
    local m, out = e.marks or {}, {}
    if K.has(p, "courier.route_memory") then out.r = K.copy(m.r) end
    if m.z and K.has(p, "scout.recon_report") then out.z, out.ago = K.copy(m.z), math.max(0, K.worldHours() - (tonumber(m.zh) or 0)) end
    return out
end
LOG("the look at bodies is ready")

return FX
