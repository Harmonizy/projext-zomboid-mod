--============================================================================
-- How to Survive LITE: the rules (shared). Plain tables in, plain tables
-- out: no player, no items, so a mock test can run days of it.
--
-- Owner 2026-12-26 (no courses, no stages: every illness stands for itself):
--  * a cause fills the gauge; at 100 you are ill and it is 0 again. Full
--    again while ill = the time of that illness starts over.
--  * an illness lasts a fixed time. Treatment takes hours off; once it has
--    taken off half of the whole time (not the clock: treatment) it counts as
--    TREATED. Time over: treated or nothing after it = well. Untreated = its
--    `next` illness starts too, and this one goes on from the beginning.
--  * every treatment has a cooldown. Relief stops a symptom completely for its
--    time (owner 2026-12-26); it does not cure.
--  * a pill swallowed while it cools down: no effect, gauge of addiction.
--
-- state = {
--   v = 3
--   gauge = { [illness] = 0..100 }
--   sick  = { [illness] = { t, c, n } }   hours left, hours taken off by
--           treatment, hours since the last cough
--   cd    = { [med] = hours left }    ease = { [med] = hours left }
--   used  = { [med] = full type }     what it was (picture)
--   on    = { [illness] = hours off per hour }   rest that works right now
--   cap   = health ceiling | nil      dust = 0..100 radioactive dust
--   caf, abuse = hours since caffeine / a wrong pill still count
-- }
-- Every time is a count of hours PLAYED (never a world clock), so nothing
-- moves while an MP player is offline.
--============================================================================
require "HARMONIE_HTSL/HTSL_Data"
local H = HARMONIE_HTSL
H.Engine = H.Engine or {}
local E = H.Engine
local TABLES = { "gauge", "sick", "cd", "ease", "used", "on" }
E.DUST = 10             -- less than this on the skin does nothing
E.LAST = 1              -- medicine never pushes an untreated illness over the end

function E.clear(st)
    for k in pairs(st) do st[k] = nil end
    st.v, st.dust = 3, 0
    for _, k in ipairs(TABLES) do st[k] = {} end
    return st
end
function E.fix(st)
    st = type(st) == "table" and st or {}
    if st.v ~= 3 then return E.clear(st) end
    for _, k in ipairs(TABLES) do if type(st[k]) ~= "table" then st[k] = {} end end
    st.dust = tonumber(st.dust) or 0
    -- rows removed from the data since the save was made
    for key, ill in pairs(st.sick) do
        if not H.ILLS[key] or type(ill) ~= "table" or not tonumber(ill.t) then st.sick[key] = nil end
    end
    for _, k in ipairs({ "cd", "ease", "used" }) do
        for g in pairs(st[k]) do if not H.MEDS[g] then st[k][g] = nil end end
    end
    return st
end
local function pct(name) return (tonumber(H.sv(name)) or 100) / 100 end
function E.hours(d) return math.max(1, d.hours * pct("IllnessTime")) end
-- hours of treatment that make it "treated"
function E.goal(d) return E.hours(d) * pct("TreatedAt") end
function E.treated(st, d) local ill = st.sick[d.id]; return ill ~= nil and (ill.c or 0) >= E.goal(d) - 0.001 end
-- what comes after it | nil
function E.nextOf(d)
    local n = d.next and H.ILLS[d.next]
    return n and H.sv(n.option) == true and n or nil
end
function E.healOf(g, d) return (H.MEDS[g].heal and H.MEDS[g].heal[d.id] or 0) * pct("TreatPower") end
function E.cooldown(g) return H.MEDS[g].cd * pct("CooldownTime") end
-- hours a treatment stops its symptoms (0 = it stops none)
function E.easeHours(g) return (H.MEDS[g].ease and H.MEDS[g].easeH or 0) * pct("ReliefTime") end
function E.easesSym(g, sym) return E.easeHours(g) > 0 and H.MEDS[g].ease[sym] == true end

local function add(ev, what, id, x) ev[#ev + 1] = { what = what, id = id, x = x } end
local function well(st, d, ev, how)
    st.sick[d.id], st.on[d.id] = nil, nil
    add(ev, "well", d.id, how)
end
function E.fallIll(st, id, ev)
    st.sick[id] = { t = E.hours(H.ILLS[id]), c = 0, n = 0 }
    add(ev, "ill", id)
end
-- the gauge is full: ill, or the time starts over
local function full(st, id, ev)
    st.gauge[id] = nil
    local ill = st.sick[id]
    if not ill then return E.fallIll(st, id, ev) end
    ill.t, ill.c = E.hours(H.ILLS[id]), 0
    add(ev, "again", id)
end
local function blocked(st, id)
    for _, x in ipairs(H.ILLS[id].unless or {}) do if st.sick[x] then return true end end
    return false
end
local function fill(st, id, x, ev)
    local before = st.gauge[id] or 0
    local v = before + x * pct("CauseSpeed")
    if v >= 100 then return full(st, id, ev) end
    st.gauge[id] = v
    if before < 60 and v >= 60 then add(ev, "warn", id) end
end
-- a one-off cause (bad food, a crash, a wrong pill): x points
function E.bump(st, id, x, ev)
    if H.sv(H.ILLS[id].option) == true and x > 0 then fill(st, id, x, ev) end
end

-- ------------------------------------------------------------------ symptoms
-- which symptoms does this illness make? (set, in the words of the relief)
function E.symptoms(d)
    local fx, out = d.fx, {}
    if fx.stamina and fx.stamina < 1 then out.stamina = true end
    if fx.health then out.bleed = true end
    for _, k in ipairs({ "more", "least" }) do for stat in pairs(fx[k] or {}) do out[H.SYMPTOM[stat]] = true end end
    if fx.noise then out[fx.noise.kind] = true end
    return out
end
-- how much of a symptom is taken away now (the strongest one counts)
function E.relief(st, sym)
    for g in pairs(st.ease) do if E.easesSym(g, sym) then return true end end
    return false
end
-- all illnesses together: the STRONGEST of each kind, never the sum
function E.effects(st)
    local fx = { stamina = 1, health = 0, cap = st.cap or 100, more = {}, least = {} }
    for id in pairs(st.sick) do
        local x = H.ILLS[id].fx
        fx.stamina = math.min(fx.stamina, x.stamina or 1)
        fx.health = math.max(fx.health, x.health or 0)
        for _, k in ipairs({ "more", "least" }) do
            for stat, v in pairs(x[k] or {}) do fx[k][stat] = math.max(fx[k][stat] or 0, v) end
        end
    end
    if E.relief(st, "stamina") then fx.stamina = 1 end
    if E.relief(st, "bleed") then fx.health = 0 end
    for _, k in ipairs({ "more", "least" }) do
        for stat, sym in pairs(H.SYMPTOM) do if E.relief(st, sym) then fx[k][stat] = nil end end
    end
    return fx
end

-- ------------------------------------------------------------------ treatment
-- what it would do now: heals (list of illnesses), gauges (ids), eases (symptoms)
function E.uses(st, g)
    local med, out = H.MEDS[g], { heals = {}, gauges = {}, eases = {} }
    local sym = {}
    for _, id in ipairs(H.ILL_ORDER) do
        local d = H.ILLS[id]
        if st.sick[id] then
            if E.healOf(g, d) > 0 then out.heals[#out.heals + 1] = d end
            for s in pairs(E.symptoms(d)) do sym[s] = true end
        end
    end
    if med.gauge then
        for _, id in ipairs(H.ILL_ORDER) do
            local mine = med.heal and med.heal[id] ~= nil
            for _, x in ipairs(med.guard or {}) do mine = mine or x == id end
            if mine and (st.gauge[id] or 0) > 0 then out.gauges[#out.gauges + 1] = id end
        end
    end
    for _, s in ipairs(H.SYMPTOMS) do if sym[s] and E.easesSym(g, s) then out.eases[#out.eases + 1] = s end end
    out.any = #out.heals > 0 or #out.gauges > 0 or #out.eases > 0
    return out
end
-- why using it now would be a waste: cool, well | nil = use it
function E.refuse(st, g)
    if g == "soap" and st.dust >= E.DUST then return nil end
    if st.cd[g] then return "cool" end
    if E.uses(st, g).any then return nil end
    return "well"
end
-- use it -> a word: heal, ease, gauge, abuse, cool, useless | hours off (the most)
function E.take(st, g, ft, ev)
    local med = H.MEDS[g]
    if st.cd[g] then
        if med.kind ~= "modern" then return "cool" end
        st.abuse = H.CLEAN_HOURS
        E.bump(st, "addiction", H.ABUSE, ev)
        return "abuse"
    end
    local u = E.uses(st, g)
    -- a pill always starts its cooldown; food and herbs only when they did something
    if not u.any and med.kind ~= "modern" then return "useless" end
    st.cd[g], st.used[g] = E.cooldown(g), ft
    local most = 0
    for _, d in ipairs(u.heals) do
        local ill, h = st.sick[d.id], E.healOf(g, d)
        most = math.max(most, h)
        ill.c = (ill.c or 0) + h
        local left = ill.t - h
        if left <= 0 and E.nextOf(d) and not E.treated(st, d) then left = math.min(ill.t, E.LAST) end
        ill.t = left
        if left <= 0 then well(st, d, ev, g) end
    end
    for _, id in ipairs(u.gauges) do
        local v = st.gauge[id] - med.gauge * pct("TreatPower")
        st.gauge[id] = v > 0 and v or nil
    end
    if #u.eases > 0 then st.ease[g] = E.easeHours(g) end
    return most > 0 and "heal" or #u.eases > 0 and "ease" or #u.gauges > 0 and "gauge" or "useless", most
end

-- ------------------------------------------------------------------ time passes
local function countDown(t, dt)
    for k, v in pairs(t) do t[k] = v > dt and v - dt or nil end
end
-- env = { cause = { [illness] = gauge per hour }, now = { [illness] = true:
-- full at once }, rest = { [illness] = 0..1 }, hp = health now } -> events
function E.step(st, dt, env)
    local ev, new = {}, {}
    countDown(st.cd, dt)
    countDown(st.ease, dt)
    for _, k in ipairs({ "caf", "abuse" }) do if st[k] then st[k] = st[k] > dt and st[k] - dt or nil end end
    for _, id in ipairs(H.ILL_ORDER) do
        local d = H.ILLS[id]
        if H.sv(d.option) ~= true then
            st.gauge[id], st.sick[id], st.on[id] = nil, nil, nil
        else
            local cause = not blocked(st, id) and env.cause and env.cause[id] or 0
            local ill = st.sick[id]
            if ill and not new[id] then
                -- no rest while the cause goes on
                local off = cause > 0 and 0 or (d.rest or 0) * (env.rest and env.rest[id] or 0) * pct("TreatPower")
                st.on[id] = off > 0 and off or nil
                ill.c = (ill.c or 0) + off * dt
                ill.t = ill.t - (1 + off) * dt
                if ill.t <= 0 then
                    local after = E.nextOf(d)
                    if not after or E.treated(st, d) then well(st, d, ev, "time")
                    else
                        if not st.sick[after.id] then E.fallIll(st, after.id, ev); new[after.id] = true end
                        ill.t, ill.c = E.hours(d), 0
                    end
                end
                local noise = st.sick[id] and d.fx.noise
                if noise and E.relief(st, noise.kind) then ill.n = 0
                elseif noise then
                    ill.n = (ill.n or 0) + dt
                    if ill.n >= noise.every then
                        ill.n = 0
                        add(ev, "noise", id, noise.radius)
                    end
                end
            end
            if env.now and env.now[id] then full(st, id, ev)
            elseif cause > 0 then fill(st, id, cause * dt, ev)
            elseif st.gauge[id] then
                local v = st.gauge[id] - d.down * dt
                st.gauge[id] = v > 0 and v or nil
            end
        end
    end
    -- starts at the health of that moment: after a relief it goes on from there
    local loss = E.effects(st).health
    if loss > 0 then st.cap = math.max(tonumber(H.sv("HealthFloor")) or 40, (st.cap or env.hp or 100) - loss * dt)
    else st.cap = nil end
    return ev
end
local function has(t) for _ in pairs(t) do return true end return false end
function E.active(st) return has(st.sick) or has(st.gauge) or has(st.cd) or has(st.ease) or st.dust > 0 end
return E
