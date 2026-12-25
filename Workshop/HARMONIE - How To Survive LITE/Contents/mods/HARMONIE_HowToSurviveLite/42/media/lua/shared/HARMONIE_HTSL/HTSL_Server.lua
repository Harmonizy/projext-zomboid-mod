--============================================================================
-- How to Survive LITE: where it is decided (shared file; works only in
-- single player and on the MP server)
--
-- The state lives here per player object and is written into the player's
-- modData every game minute (that is what the save keeps). An MP client that
-- sends its own modData over ours is put right the next minute.
--============================================================================
require "HARMONIE_HTSL/HTSL_Engine"
local H = HARMONIE_HTSL
local E, call = H.Engine, H.call
H.Server = H.Server or {}
local S = H.Server
local function LOG(fmt, ...) H.log("Server", fmt, ...) end

S.live = S.live or {}      -- [player] = { st, at, tick }
S.MAX_STEP = 1             -- hours in one step (a longer gap = lag or a load)

local function hours()
    local ok, h = pcall(function() return getGameTime():getWorldAgeHours() end)
    return ok and tonumber(h) or 0
end
local function record(p)
    local r = S.live[p]
    if not r then
        local md = p:getModData()
        r = { st = E.fix(md[H.KEY]), at = hours(), tick = 0 }
        md[H.KEY] = r.st
        S.live[p] = r
    end
    return r
end
function S.stateOf(p) return record(p).st end

-- ------------------------------------------------------------------ net
local function toClient(p, command, args)
    if isServer and isServer() then sendServerCommand(p, H.NET, command, args)
    elseif H.Client then H.Client.handle(command, args, p) end
end
function S.send(p) toClient(p, "state", { st = S.stateOf(p) }) end
local function say(p, key, a, b) toClient(p, "say", { key = key, a = a, b = b }) end

-- ------------------------------------------------------------------ stats
local function stat(p, name)
    local stats, id = call(p, "getStats"), CharacterStat and CharacterStat[name]
    if not stats or not id then H.logOnce("stat:" .. name, "Server", "CharacterStat.%s is not there", name); return nil end
    return tonumber(call(stats, "get", id))
end
local function setStat(p, name, v)
    local stats, id = call(p, "getStats"), CharacterStat and CharacterStat[name]
    if stats and id then call(stats, "set", id, v) end
end
-- the game's own cold becomes ours, so there is one moodle, not two
function S.clearVanillaCold(p)
    local bd = call(p, "getBodyDamage")
    call(bd, "setCatchACold", 0)
    call(bd, "setColdStrength", 0)
    call(bd, "setHasACold", false)
end

-- a stat as 0..1 whatever scale the game keeps it on
local function part(p, name)
    local v = stat(p, name) or 0
    return v > 1 and v / 100 or v
end

-- ------------------------------------------------------------------ what the body and the place look like
local function each(list, f)
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local x = call(list, "get", i)
        if x then f(x) end
    end
end
-- open / deep = wounds nobody looks after, infected = the game's own word,
-- alcohol / garlic = strongest dressing on a wound
function S.wounds(p)
    local w = { open = 0, deep = 0, infected = false, alcohol = 0, garlic = 0 }
    each(call(call(p, "getBodyDamage"), "getBodyParts"), function(b)
        local deep = call(b, "deepWounded") or call(b, "haveGlass") or call(b, "haveBullet") or call(b, "bitten")
        local hurt = deep or call(b, "scratched") or call(b, "isCut") or call(b, "bleeding")
        if call(b, "isInfectedWound") or (tonumber(call(b, "getWoundInfectionLevel")) or 0) > 0 then w.infected = true; hurt = true end
        if not hurt then return end
        local alcohol = tonumber(call(b, "getAlcoholLevel")) or 0
        w.alcohol = math.max(w.alcohol, alcohol)
        w.garlic = math.max(w.garlic, tonumber(call(b, "getGarlicFactor")) or 0)
        if alcohol > 0 then return end
        if deep then w.deep = w.deep + 1 end
        if not call(b, "bandaged") or call(b, "isBandageDirty") then w.open = w.open + 1 end
    end)
    return w
end
-- what a face cover lets through (item types from the vanilla list)
S.MASK = {
    ["Base.Hat_GasMask"] = 0, ["Base.Hat_ImprovisedGasMask"] = 0, ["Base.Hat_BuildersRespirator"] = 0,
    ["Base.Hat_DustMask"] = 0.4, ["Base.Hat_SurgicalMask"] = 0.4, ["Base.Hat_GasMask_nofilter"] = 0.7,
    ["Base.Hat_ImprovisedGasMask_nofilter"] = 0.7, ["Base.Hat_BuildersRespirator_nofilter"] = 0.7,
    ["Base.Hat_BandanaMask"] = 0.7, ["Base.Hat_BandanaMask_Green"] = 0.7, ["Base.Hat_BandanaMaskTINT"] = 0.7, ["Base.Hat_RagBandanaMask"] = 0.7,
}
local function airThrough(p)
    local f, worn = 1, call(p, "getWornItems")
    for i = 0, (tonumber(call(worn, "size")) or 0) - 1 do
        f = math.min(f, S.MASK[H.typeOf(call(worn, "getItemByIndex", i)) or ""] or 1)
    end
    return f
end
S.CORPSE_RADIUS, S.CORPSE_EVERY = 5, 5      -- tiles; game minutes between two looks
local function corpses(p)
    local cell = getCell and getCell()
    local n, R = 0, S.CORPSE_RADIUS
    local x, y, z = math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
    for dx = -R, R do
        for dy = -R, R do
            local sq = call(cell, "getGridSquare", x + dx, y + dy, z)
            if sq then n = n + (tonumber(call(call(sq, "getDeadBodys"), "size")) or 0) end
        end
    end
    return n
end
-- dirt + blood on the skin, 0..1
local function dirt(p)
    local v, B = call(p, "getHumanVisual"), BloodBodyPartType
    if not v or not B or not B.MAX or not B.FromIndex then return 0 end
    local n, sum = tonumber(call(B.MAX, "index")) or 0, 0
    for i = 0, n - 1 do
        local ok, b = pcall(B.FromIndex, i)
        if ok and b then sum = sum + math.min(1, (tonumber(call(v, "getDirt", b)) or 0) + (tonumber(call(v, "getBlood", b)) or 0)) end
    end
    return n > 0 and sum / n or 0
end
-- everything the causes ask, read once a minute
local function look(p, r)
    local sq = call(p, "getCurrentSquare")
    local o = { wounds = S.wounds(p), poison = part(p, "POISON"), sick = part(p, "FOOD_SICKNESS"), stress = part(p, "STRESS"),
        unhappy = part(p, "UNHAPPINESS"), tired = part(p, "FATIGUE"), asleep = call(p, "isAsleep") == true,
        gas = call(call(sq, "getBuilding"), "isToxic") == true, outside = call(sq, "isOutside") == true }
    if r.tick % S.CORPSE_EVERY == 0 then
        r.corpses = H.sv("Corpse") == true and corpses(p) or 0
        r.dirt = dirt(p)
    end
    o.corpses, o.dirt = r.corpses or 0, r.dirt or 0
    if o.corpses > 0 or o.gas then o.air = airThrough(p) else o.air = 1 end
    -- the game's food sickness and poison do not say what they come from
    o.ateBad = r.badFood ~= nil and hours() - r.badFood < 12
    return o
end

-- ------------------------------------------------------------------ causes: gauge per hour, ill at once?
S.CAUSE = {
    -- wet in the cold, or a cold body; worse when tired
    respiratory = function(p, o)
        local wet, body = stat(p, "WETNESS") or 0, stat(p, "TEMPERATURE") or 37
        local climate = getClimateManager and getClimateManager()
        local air = tonumber(call(climate, "getAirTemperatureForCharacter", p, false)) or 20
        local rate = 0
        if wet >= 25 and air < 18 then rate = 8 + wet * 0.12 + math.min(20, (18 - air) * 0.8) end
        if body < 36 then rate = rate + 15 end
        if rate > 0 and o.tired > 0.6 then rate = rate * 1.5 end
        local cold = (tonumber(call(call(p, "getBodyDamage"), "getColdStrength")) or 0) > 0
        return rate, cold
    end,
    -- a wound without a clean bandage; the game says infected = at once
    wound = function(p, o) return math.min(12, o.wounds.open * 4), o.wounds.infected end,
    tetanus = function(p, o) return math.min(5, o.wounds.deep * 2), false end,
    gut = function(p, o) return 0, o.sick >= 0.25 and (o.ateBad or (o.poison < 0.1 and o.corpses == 0 and not o.gas)) end,
    toxin = function(p, o) return o.gas and 60 * o.air or 0, o.poison >= 0.2 and not o.ateBad end,
    corpse = function(p, o) return math.min(o.outside and 12 or 30, o.corpses * (o.outside and 1 or 3)) * o.air, false end,
    parasite = function() return 0, false end,      -- only from food (S.INTAKE)
    scabies = function(p, o) return o.dirt >= 0.35 and 1 + o.dirt * 2 or 0, false end,
    concussion = function() return 0, false end,    -- only from falls and crashes (S.watchFalls)
    delirium = function(p, o) return (o.stress > 0.7 and 3 or 0) + (o.unhappy > 0.7 and 3 or 0), false end,
    insomnia = function(p, o) return not o.asleep and o.tired > 0.8 and 5 or 0, false end,
    painkiller = function() return 0, false end,    -- only from the pills (S.INTAKE)
}
-- what counts as rest, 0..1 (never while the cause goes on)
S.REST = {
    sleep = function(p, o)
        if o.asleep then return 1 end
        if call(p, "isSitOnGround") or call(p, "isSittingOnFurniture") then return 0.5 end
        return 0
    end,
    air = function(p, o) return o.corpses == 0 and not o.gas and 1 or 0 end,
    clean = function(p, o) return o.dirt < 0.1 and 1 or 0 end,
    nocaf = function(p, o, r) return r.coffee and hours() - r.coffee < 12 and 0 or 1 end,
    nopills = function(p, o, r) return r.pill and hours() - r.pill < 24 and 0 or 1 end,
    aid = function() return 0 end,
}
local function restOf(p, o, r, st, id)
    local stage = E.stage(st, id)
    if not stage then return 0 end
    if id == "respiratory" and (stat(p, "WETNESS") or 0) >= 25 then return 0 end
    return S.REST[stage.how or "sleep"](p, o, r)
end

-- ------------------------------------------------------------------ one-off causes: what goes into the mouth
-- read BEFORE the game uses the item up
function S.lookAt(item)
    local cooked = call(item, "isCooked") == true or call(item, "isBurnt") == true
    return { ft = H.typeOf(item), rotten = call(item, "isRotten") == true, poison = tonumber(call(item, "getPoisonPower")) or 0,
        raw = not cooked and (call(item, "isbDangerousUncooked") == true or call(item, "isDangerousUncooked") == true) }
end
function S.intake(p, it, ev)
    local r = record(p)
    local st = r.st
    if it.ft == "Base.Pills" then
        r.pill = hours()
        E.bump(st, "painkiller", 20, ev)
    elseif it.ft == "Base.Coffee2" or it.ft == "Base.PillsVitamins" or it.ft == "Base.ChocolateCoveredCoffeeBeans" then
        r.coffee = hours()
        E.bump(st, "insomnia", part(p, "FATIGUE") > 0.5 and 20 or 8, ev)
    end
    if it.rotten then r.badFood = hours(); E.bump(st, "gut", 70, ev) end
    if it.raw then
        r.badFood = hours()
        E.bump(st, "gut", 40, ev)
        E.bump(st, "parasite", 45, ev)
    end
    if it.poison > 0 and not it.rotten and not it.raw then E.bump(st, "toxin", 100, ev) end
end

-- ------------------------------------------------------------------ getting well also clears the game's own illness
local function clearSick(p) setStat(p, "FOOD_SICKNESS", 0); setStat(p, "POISON", 0) end
S.CURED = {
    -- wound infection only; a zombie's infection is never touched
    wound = function(p)
        each(call(call(p, "getBodyDamage"), "getBodyParts"), function(b)
            if call(b, "isInfectedWound") or (tonumber(call(b, "getWoundInfectionLevel")) or 0) > 0 then
                call(b, "setWoundInfectionLevel", 0)
                call(b, "setInfectedWound", false)
            end
        end)
    end,
    gut = clearSick, toxin = clearSick, corpse = clearSick,
}

-- ------------------------------------------------------------------ effects
local function applyEffects(p, st, dt)
    local fx = E.effects(st)
    if fx.stamina < 1 then
        local en = stat(p, "ENDURANCE")
        if en and en > fx.stamina then setStat(p, "ENDURANCE", fx.stamina) end
    end
    if not call(p, "isAsleep") then
        for name, x in pairs(fx.more) do
            local v = stat(p, name)
            if v then setStat(p, name, math.min(1, v + x * dt)) end
        end
        for name, x in pairs(fx.least) do
            local v = stat(p, name)
            if v and v < x then setStat(p, name, x) end
        end
    end
    if fx.cap < 100 then
        local bd = call(p, "getBodyDamage")
        local hp = tonumber(call(bd, "getOverallBodyHealth"))
        if hp and hp > fx.cap then call(bd, "ReduceGeneralHealth", hp - fx.cap) end
    end
end

-- ------------------------------------------------------------------ what happened
local function tell(p, ev)
    for _, e in ipairs(ev) do
        if e.what == "noise" then
            if not call(p, "isAsleep") then
                if addSound and e.x > 0 then pcall(addSound, p, p:getX(), p:getY(), p:getZ(), e.x, e.x) end
                say(p, "IGUI_HTSL_Say_noise_" .. e.id)
            end
        else
            LOG("%s: %s %s (%s)", H.nameOf(p), e.what, tostring(e.id), tostring(e.x))
            if e.what == "well" and S.CURED[e.id] then S.CURED[e.id](p) end
            if e.what == "missed" then say(p, "IGUI_HTSL_Say_missed", "IGUI_HTSL_Med_" .. e.id)
            elseif e.what == "well" then say(p, "IGUI_HTSL_Say_well", "IGUI_HTSL_Ill_" .. e.id .. "_1")
            else say(p, "IGUI_HTSL_Say_" .. e.what .. "_" .. e.id) end
        end
    end
end

-- ------------------------------------------------------------------ a wound dressed in the game's own health window
-- alcohol / garlic that was not there a minute ago = a treatment
function S.dressing(p, r, w)
    local a, g = r.alcohol or w.alcohol, r.garlic or w.garlic
    r.alcohol, r.garlic = w.alcohol, w.garlic
    if w.alcohol > a then
        -- cleaned in time: half of the tetanus risk is gone
        if r.st.gauge.tetanus then r.st.gauge.tetanus = r.st.gauge.tetanus / 2 end
        S.dose(p, "wipes", "health window")
    end
    if w.garlic > g then S.dose(p, "poultice", "health window") end
end

-- ------------------------------------------------------------------ every game minute
local function minute(p)
    local r = record(p)
    local now = hours()
    local dt = math.max(0, math.min(S.MAX_STEP, now - r.at))
    r.at = now
    local o = look(p, r)
    local env = { cause = {}, now = {}, rest = {} }
    for _, id in ipairs(H.ILL_ORDER) do
        env.cause[id], env.now[id] = S.CAUSE[id](p, o)
        env.rest[id] = restOf(p, o, r, r.st, id)
    end
    if env.now.respiratory and H.sv("Respiratory") == true then
        S.clearVanillaCold(p)
        -- the client's copy too: its moodle is drawn from there
        toClient(p, "noCold", {})
    end
    local ev = E.step(r.st, dt, env)
    S.dressing(p, r, o.wounds)
    applyEffects(p, r.st, dt)
    p:getModData()[H.KEY] = r.st
    tell(p, ev)
    r.tick = r.tick + 1
    local active = E.active(r.st)
    if #ev > 0 or active ~= r.active or (active and r.tick % 10 == 0) then S.send(p) end
    r.active = active
end
local function players()
    local out = {}
    if isServer and isServer() then
        local list = getOnlinePlayers()
        for i = 0, (list and list:size() or 0) - 1 do out[#out + 1] = list:get(i) end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer(i)
            if p then out[#out + 1] = p end
        end
    end
    return out
end
function S.everyMinute()
    if not H.authority() then return end
    if not H.on() then
        H.logOnce("off", "Server", "OFF: %s", EHR and "How to Survive (the full mod) is running" or "sandbox option Enabled")
        return
    end
    local here = {}
    for _, p in ipairs(players()) do
        if not call(p, "isDead") then
            here[p] = true
            local ok, err = pcall(minute, p)
            if not ok then H.logOnce("minute:" .. tostring(err), "Server", "minute FAILED for %s: %s", H.nameOf(p), tostring(err)) end
        end
    end
    local gone = {}
    for p in pairs(S.live) do if not here[p] then gone[#gone + 1] = p end end
    for _, p in ipairs(gone) do S.live[p] = nil end
end

-- ------------------------------------------------------------------ a dose
function S.dose(p, g, how)
    if not H.on() or not H.authority() then return nil end
    local st, ev = S.stateOf(p), {}
    -- food and herbs are medicine only for the ill: no word about every orange
    -- or garlic. Real pills count either way.
    if (H.MEDS[g].menu or not H.MEDS[g].course) and not E.useful(st, g) then return "useless" end
    local word = E.take(st, g, ev)
    local c = st.course[g]
    LOG("%s used %s (%s): %s, doses %s", H.nameOf(p), g, how, word, c and c.n .. "/" .. E.need(g) or "-")
    say(p, "IGUI_HTSL_Say_" .. word, "IGUI_HTSL_Med_" .. g, c and c.n .. "/" .. E.need(g) or nil)
    tell(p, ev)
    S.send(p)
    return word
end
-- something eaten or swallowed the normal way: a cause, a medicine or both
function S.swallow(p, it, how)
    if not H.on() or not it.ft then return end
    local ev = {}
    S.intake(p, it, ev)
    if #ev > 0 then tell(p, ev); S.send(p) end
    local g = H.medOf[it.ft]
    if g and not H.MEDS[g].noEat and not it.rotten then S.dose(p, g, how) end
end

-- the game's own take pill / eat actions: complete() runs on the authority
local function wrap(class, name)
    if not class or type(class.complete) ~= "function" then
        LOG("%s.complete is not there: those doses are NOT counted", name)
        return
    end
    if class.htslWrapped then return end
    class.htslWrapped = true
    local orig = class.complete
    function class:complete(...)
        local it = H.authority() and not self.htslTaken and S.lookAt(self.item)     -- before the item is used up
        local result = orig(self, ...)
        if it then
            self.htslTaken = true
            local ok, err = pcall(S.swallow, self.character, it, name)
            if not ok then LOG("dose FAILED: %s", tostring(err)) end
        end
        return result
    end
    LOG("%s: doses are counted", name)
end
function S.install()
    if S.installed then return end
    S.installed = true
    pcall(require, "TimedActions/ISTakePillAction")
    pcall(require, "TimedActions/ISEatFoodAction")
    wrap(ISTakePillAction, "ISTakePillAction")
    wrap(ISEatFoodAction, "ISEatFoodAction")
end

-- ------------------------------------------------------------------ falls and crashes
-- twice a second: a floor lost, or speed lost at once, AND health lost with it
S.FALL_MS = 500
local falls, fallAt = {}, 0
function S.watchFalls()
    if not H.authority() then return end
    local now = getTimestampMs()
    if now < fallAt then return end
    fallAt = now + S.FALL_MS
    if not H.on() or H.sv("Concussion") ~= true then return end
    local seen = {}
    for _, p in ipairs(players()) do
        local car = call(p, "getVehicle")
        local o = { z = tonumber(call(p, "getZ")) or 0, hp = tonumber(call(call(p, "getBodyDamage"), "getOverallBodyHealth")) or 100,
            v = car and math.abs(tonumber(call(car, "getCurrentSpeedKmHour")) or 0) or 0 }
        local a = falls[p]
        o.z1, o.hp1, o.v1 = a and a.z or o.z, a and a.hp or o.hp, a and a.v or o.v      -- the look before
        local fell = math.max(o.z1, a and a.z1 or o.z) - o.z
        local lost = math.max(o.hp1, a and a.hp1 or o.hp) - o.hp
        local slowed = math.max(o.v1, a and a.v1 or 0) - o.v
        if (fell >= 0.9 and lost >= 3) or (slowed >= 35 and lost >= 2) then
            local x = (lost >= 12 or fell >= 1.9 or slowed >= 60) and 100 or 60
            LOG("%s: %s, health -%.0f -> concussion +%d", H.nameOf(p), fell >= 0.9 and "fell" or "crashed", lost, x)
            local ev = {}
            E.bump(S.stateOf(p), "concussion", x, ev)
            tell(p, ev)
            S.send(p)
            o.z1, o.hp1, o.v1 = o.z, o.hp, o.v      -- count it once
        end
        seen[p] = o
    end
    falls = seen
end

-- ------------------------------------------------------------------ debug (admins)
S.DEBUG = {
    ill = function(p, st, ev, a)
        if not H.ILLS[a.id] then return end
        st.guard[a.id] = nil
        E.fallIll(st, a.id, ev)
        st.sick[a.id].s = math.max(1, math.min(#H.ILLS[a.id].stages, tonumber(a.stage) or 1))
    end,
    gauge = function(p, st, ev, a)
        if H.ILLS[a.id] and not st.sick[a.id] then st.guard[a.id] = nil; st.gauge[a.id] = 95 end
    end,
    -- hours pass for the illness and the medicines only
    skip = function(p, st, ev, a)
        for _ = 1, math.max(1, math.min(48, tonumber(a.hours) or 1)) do
            for _, e in ipairs(E.step(st, 1, {})) do if e.what ~= "noise" then ev[#ev + 1] = e end end
        end
    end,
    clear = function(p, st) for _, k in ipairs({ "gauge", "sick", "course", "done", "guard" }) do st[k] = {} end end,
}
function S.debug(p, args)
    local f = type(args) == "table" and S.DEBUG[args.op]
    if not f or not H.isAdmin(p) then LOG("debug %s from %s REFUSED", tostring(args and args.op), H.nameOf(p)); return end
    local st, ev = S.stateOf(p), {}
    f(p, st, ev, args)
    LOG("%s debug %s %s", H.nameOf(p), args.op, tostring(args.id or args.hours or ""))
    tell(p, ev)
    S.send(p)
end
function S.handle(p, command, args)
    if command == "hello" then S.send(p)
    elseif command == "debug" then S.debug(p, args)
    else LOG("%s sent %s -- dropped", H.nameOf(p), tostring(command)) end
end

if Events then
    S.install()
    Events.OnClientCommand.Add(function(module, command, p, args)
        if module == H.NET and p then S.handle(p, command, args) end
    end)
    Events.EveryOneMinute.Add(S.everyMinute)
    Events.OnTick.Add(S.watchFalls)
end
LOG("%s ready: %d illness(es), %d medicine(s)", H.VERSION, #H.ILL_ORDER, #H.MED_ORDER)
return S
