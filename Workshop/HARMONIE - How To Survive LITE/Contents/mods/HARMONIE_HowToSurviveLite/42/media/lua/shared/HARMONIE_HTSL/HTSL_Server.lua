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

-- ------------------------------------------------------------------ causes
S.CAUSE = {
    -- wet in the cold, or a cold body; worse when tired -> per hour, at once?
    respiratory = function(p)
        local wet, body = stat(p, "WETNESS") or 0, stat(p, "TEMPERATURE") or 37
        local climate = getClimateManager and getClimateManager()
        local air = tonumber(call(climate, "getAirTemperatureForCharacter", p, false)) or 20
        local rate = 0
        if wet >= 25 and air < 18 then rate = 8 + wet * 0.12 + math.min(20, (18 - air) * 0.8) end
        if body < 36 then rate = rate + 15 end
        if rate > 0 and (stat(p, "FATIGUE") or 0) > 0.6 then rate = rate * 1.5 end
        local cold = (tonumber(call(call(p, "getBodyDamage"), "getColdStrength")) or 0) > 0
        return rate, cold
    end,
}
local function restOf(p)
    if (stat(p, "WETNESS") or 0) >= 25 then return 0 end
    if call(p, "isAsleep") then return 1 end
    if call(p, "isSitOnGround") or call(p, "isSittingOnFurniture") then return 0.5 end
    return 0
end

-- ------------------------------------------------------------------ effects
local function applyEffects(p, st, dt)
    local fx = E.effects(st)
    if fx.stamina < 1 then
        local en = stat(p, "ENDURANCE")
        if en and en > fx.stamina then setStat(p, "ENDURANCE", fx.stamina) end
    end
    if fx.tired > 0 and not call(p, "isAsleep") then
        local f = stat(p, "FATIGUE")
        if f then setStat(p, "FATIGUE", math.min(1, f + fx.tired * dt)) end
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
                if addSound then pcall(addSound, p, p:getX(), p:getY(), p:getZ(), e.x, e.x) end
                say(p, "IGUI_HTSL_Say_noise_" .. e.id)
            end
        else
            LOG("%s: %s %s (%s)", H.nameOf(p), e.what, tostring(e.id), tostring(e.x))
            if e.what == "missed" then say(p, "IGUI_HTSL_Say_missed", "IGUI_HTSL_Med_" .. e.id)
            else say(p, "IGUI_HTSL_Say_" .. e.what .. "_" .. e.id) end
        end
    end
end

-- ------------------------------------------------------------------ every game minute
local function minute(p)
    local r = record(p)
    local now = hours()
    local dt = math.max(0, math.min(S.MAX_STEP, now - r.at))
    r.at = now
    local env = { cause = {}, now = {}, rest = restOf(p) }
    for _, id in ipairs(H.ILL_ORDER) do env.cause[id], env.now[id] = S.CAUSE[id](p) end
    if env.now.respiratory and H.sv("Respiratory") == true then
        S.clearVanillaCold(p)
        -- the client's copy too: its moodle is drawn from there
        toClient(p, "noCold", {})
    end
    local ev = E.step(r.st, dt, env)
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
function S.take(p, fullType, how)
    local g = fullType and H.medOf[fullType]
    if not g or not H.on() or not H.authority() then return nil end
    local st, ev = S.stateOf(p), {}
    -- food is medicine only for the ill: no word about every orange or garlic.
    -- Real pills count either way.
    if (H.MEDS[g].menu or not H.MEDS[g].course) and not E.useful(st, g) then return "useless" end
    local word = E.take(st, g, ev)
    local c = st.course[g]
    LOG("%s took %s as %s (%s): %s, doses %s", H.nameOf(p), fullType, g, how, word, c and c.n .. "/" .. E.need(g) or "-")
    say(p, "IGUI_HTSL_Say_" .. word, "IGUI_HTSL_Med_" .. g, c and c.n .. "/" .. E.need(g) or nil)
    tell(p, ev)
    S.send(p)
    return word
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
        local ft = H.typeOf(self.item)          -- before the item is used up
        local result = orig(self, ...)
        if ft and H.medOf[ft] and H.authority() and not self.htslTaken then
            self.htslTaken = true
            local ok, err = pcall(S.take, self.character, ft, name)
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
            for _, e in ipairs(E.step(st, 1, { rest = 0 })) do if e.what ~= "noise" then ev[#ev + 1] = e end end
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
end
LOG("%s ready: %d illness(es), %d medicine(s)", H.VERSION, #H.ILL_ORDER, #H.MED_ORDER)
return S
