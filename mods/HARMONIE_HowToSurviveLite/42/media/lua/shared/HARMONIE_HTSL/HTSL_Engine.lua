--============================================================================
-- How to Survive LITE: the rules (shared). Plain tables in, plain tables
-- out: no player, no items, so a mock test can run days of it.
--
-- state = {
--   gauge  = { [ill] = 0..100 }          cause gauge, full = ill
--   sick   = { [ill] = { s, w, r, a, cap, n } }   stage, hours towards worse,
--            hours rested, hours until a home remedy counts again, health
--            ceiling, hours since the last cough
--   course = { [med] = { n, t } }         doses, hours since the last one
--   done   = { [med] = hours left }       finished course still working
--   guard  = { [ill] = hours left }       cannot come back yet
--   dust   = 0..100                       radioactive dust on the skin
-- }
-- Every time is a count of hours PLAYED (never a world clock), so nothing
-- moves while an MP player is offline.
--============================================================================
require "HARMONIE_HTSL/HTSL_Data"
local H = HARMONIE_HTSL
H.Engine = H.Engine or {}
local E = H.Engine

function E.fix(st)
    st = type(st) == "table" and st or {}
    for _, k in ipairs({ "gauge", "sick", "course", "done", "guard" }) do
        if type(st[k]) ~= "table" then st[k] = {} end
    end
    st.dust = tonumber(st.dust) or 0
    -- rows removed from the data since the save was made
    for id, ill in pairs(st.sick) do
        local def = H.ILLS[id]
        if not def or type(ill) ~= "table" or not def.stages[ill.s] then st.sick[id] = nil end
    end
    for g, c in pairs(st.course) do
        if not H.MEDS[g] or not H.MEDS[g].course or type(c) ~= "table" then st.course[g] = nil end
    end
    return st
end
function E.stage(st, id)
    local ill = st.sick[id]
    return ill and H.ILLS[id].stages[ill.s], ill
end
function E.need(g)
    return math.max(1, math.floor(H.MEDS[g].course.need * (tonumber(H.sv("DoseCount")) or 100) / 100 + 0.5))
end

-- the medicine being taken that fits this stage: the illness stands still
function E.heldBy(st, id)
    local stage = E.stage(st, id)
    if not stage then return nil end
    for _, g in ipairs(H.MED_ORDER) do
        if stage.cure[g] and st.course[g] then return g end
    end
    return nil
end

local function add(ev, what, id, x) ev[#ev + 1] = { what = what, id = id, x = x } end
local function heal(st, id, ev, how)
    st.sick[id] = nil
    st.gauge[id] = nil
    st.guard[id] = H.GUARD_HOURS
    add(ev, "well", id, how)
end
function E.fallIll(st, id, ev)
    st.gauge[id] = nil
    st.sick[id] = { s = 1, w = 0, r = 0, a = 0, n = 0 }
    add(ev, "ill", id)
end
-- a one-off cause (bad food, a crash, a pill): x points on the gauge; when ill
-- already it undoes the rest so far and brings the next stage nearer
function E.bump(st, id, x, ev)
    if H.sv(H.ILLS[id].option) ~= true or x <= 0 then return end
    local ill = st.sick[id]
    if ill then ill.r, ill.w = 0, ill.w + x / 20; return end
    if st.guard[id] then return end
    local v = (st.gauge[id] or 0) + x * (tonumber(H.sv("CauseSpeed")) or 100) / 100
    if v >= 100 then E.fallIll(st, id, ev) return end
    if v >= 60 and (st.gauge[id] or 0) < 60 then add(ev, "warn", id) end
    st.gauge[id] = v
end
local function useDone(st, ev)
    for _, id in ipairs(H.ILL_ORDER) do
        local stage = E.stage(st, id)
        if stage then
            for _, g in ipairs(H.MED_ORDER) do
                if stage.cure[g] and st.done[g] then heal(st, id, ev, g); break end
            end
        end
    end
end

-- one dose -> word for the player: dose, course, cured, early, already,
-- aid, aidWait, weak, useless
function E.take(st, g, ev)
    local med = H.MEDS[g]
    if med.course then
        if st.done[g] then return "already" end
        local c = st.course[g]
        if c and c.t < med.course.every then return "early" end
        if not c then c = { n = 0, t = 0 }; st.course[g] = c end
        c.n, c.t = c.n + 1, 0
        if c.n < E.need(g) then
            -- it counts, but tell them when this illness needs something else
            for _, id in ipairs(H.ILL_ORDER) do
                local stage = E.stage(st, id)
                if stage and not stage.cure[g] and E.usefulFor(id, g) then return "weak" end
            end
            return "dose"
        end
        st.course[g] = nil
        st.done[g] = H.DONE_HOURS
        useDone(st, ev)
        return "course"
    end
    local word = "useless"
    for _, id in ipairs(H.ILL_ORDER) do
        local stage, ill = E.stage(st, id)
        if stage and stage.cure[g] then
            heal(st, id, ev, g)
            word = "cured"
        elseif stage and stage.aid and stage.aid[g] and word ~= "cured" then
            if (ill.a or 0) > 0 then
                if word == "useless" then word = "aidWait" end
            else
                ill.a = H.AID_GAP
                ill.r = ill.r + stage.aid[g]
                word = "aid"
                if stage.rest and ill.r >= stage.rest then heal(st, id, ev, g); word = "cured" end
            end
        elseif stage and word == "useless" and E.usefulFor(id, g) then
            word = "weak"
        end
    end
    return word
end
-- does any stage of the illness use this medicine?
function E.usefulFor(id, g)
    for _, s in ipairs(H.ILLS[id].stages) do
        if s.cure[g] or (s.aid and s.aid[g]) then return true end
    end
    return false
end
function E.useful(st, g)
    for id in pairs(st.sick) do if E.usefulFor(id, g) then return true end end
    return false
end

-- why using it now would be a waste: done, early, well, weak, wait | nil = use
-- it. The right-click asks this, so nothing is used up for no effect.
E.DUST = 10        -- less than this on the skin does nothing
function E.refuse(st, g)
    if g == "soap" and st.dust >= E.DUST then return nil end
    local med = H.MEDS[g]
    if st.done[g] then return "done" end
    local c = st.course[g]
    if c and c.t < med.course.every then return "early" end
    if not E.useful(st, g) then return "well" end
    local waiting = false
    for id in pairs(st.sick) do
        local stage, ill = E.stage(st, id)
        if stage.cure[g] then return nil end
        if stage.aid and stage.aid[g] then
            if (ill.a or 0) <= 0 then return nil end
            waiting = true
        end
    end
    return waiting and "wait" or "weak"
end

local function countDown(t, dt)
    local gone = {}
    for k, v in pairs(t) do
        v = (tonumber(v) or 0) - dt
        t[k] = v
        if v <= 0 then gone[#gone + 1] = k end
    end
    for _, k in ipairs(gone) do t[k] = nil end
end

-- dt hours pass. env = { cause = { [ill] = gauge per hour }, now = { [ill] =
-- true: ill at once }, rest = { [ill] = 0..1 } }. Returns the list of what happened.
function E.step(st, dt, env)
    local ev = {}
    useDone(st, ev)
    countDown(st.done, dt)
    countDown(st.guard, dt)
    for _, g in ipairs(H.MED_ORDER) do
        local c = st.course[g]
        if c then
            local every = H.MEDS[g].course.every
            c.t = c.t + dt
            -- a dose missed (twice the time passed): one step back, the next is due now
            while c.n > 0 and c.t > every * 2 do
                c.n, c.t = c.n - 1, c.t - every
                -- well again meanwhile: the rest of the course just ends
                if E.useful(st, g) then add(ev, "missed", g, c.n) else c.n = 0 end
            end
            if c.n <= 0 then st.course[g] = nil end
        end
    end
    local speed = (tonumber(H.sv("WorsenSpeed")) or 100) / 100
    local floor = tonumber(H.sv("HealthFloor")) or 40
    for _, id in ipairs(H.ILL_ORDER) do
        local def = H.ILLS[id]
        local stage, ill = E.stage(st, id)
        local cause = env.cause and env.cause[id] or 0
        if H.sv(def.option) ~= true then
            st.sick[id], st.gauge[id] = nil, nil
        elseif stage then
            local rest = (cause > 0 or stage.how == "aid") and 0 or (env.rest and env.rest[id] or 0)
            ill.a = math.max(0, (ill.a or 0) - dt)
            ill.r = ill.r + rest * dt
            if stage.rest and ill.r >= stage.rest then
                heal(st, id, ev, "rest")
            elseif not E.heldBy(st, id) then
                if stage.fx.health then ill.cap = math.max(floor, (ill.cap or 100) - stage.fx.health * speed * dt) end
                -- resting holds it back, staying in the cause doubles it
                if stage.worsen then
                    ill.w = ill.w + (1 - rest) * dt * speed * (cause > 0 and 2 or 1)
                    if ill.w >= stage.worsen then
                        ill.s, ill.w, ill.r = ill.s + 1, 0, 0
                        add(ev, "worse", id, ill.s)
                    end
                end
            end
            local cur = st.sick[id]
            local noise = cur and def.stages[cur.s].fx.noise
            if noise then
                cur.n = (cur.n or 0) + dt
                if cur.n >= noise.every then cur.n = 0; add(ev, "noise", id, noise.radius) end
            end
        elseif st.guard[id] then
            st.gauge[id] = nil
        else
            local v = st.gauge[id] or 0
            local before = v
            if env.now and env.now[id] then v = 100
            elseif cause > 0 then v = v + cause * dt * (tonumber(H.sv("CauseSpeed")) or 100) / 100
            else v = v - (def.down or H.GAUGE_DOWN) * dt end
            if v >= 100 then
                E.fallIll(st, id, ev)
            else
                st.gauge[id] = v > 0 and v or nil
                if before < 60 and v >= 60 then add(ev, "warn", id) end
            end
        end
    end
    useDone(st, ev)
    return ev
end

-- all illnesses together: the STRONGEST of each kind, never the sum
function E.effects(st)
    local fx = { stamina = 1, cap = 100, more = {}, least = {} }
    for id in pairs(st.sick) do
        local stage, ill = E.stage(st, id)
        fx.stamina = math.min(fx.stamina, stage.fx.stamina or 1)
        for _, k in ipairs({ "more", "least" }) do
            for stat, v in pairs(stage.fx[k] or {}) do fx[k][stat] = math.max(fx[k][stat] or 0, v) end
        end
        fx.cap = math.min(fx.cap, ill.cap or 100)
    end
    return fx
end
function E.active(st)
    for _, k in ipairs({ "sick", "course", "done" }) do
        for _ in pairs(st[k]) do return true end
    end
    return false
end
return E
