--[[
    HARMONIE - How to Survive : Surgery 2.0 live state (shared, pure Lua)

    Owner 2026-12-09 ("Surgery Overhaul 2.0", phases 1-3): the operation is
    ONE session on ONE patient, not five separate minigames. Every step reads
    and writes the same scene:
      * blood is lost WHILE operating (an open wound oozes, every bleeder a
        step leaves open bleeds until somebody controls it);
      * a bleeder that is not controlled raises an alert -- the surgeon may
        switch to hemostasis at any moment and come back to the step;
      * pain without pain relief makes the patient move (the board sways);
      * bleeding hides the field (visibility), contamination lowers the
        sterile field.
    The SERVER owns the scene (HM_SurgeryServer: SV.Act); the client keeps a
    copy for drawing, refreshed by every "State" answer. Nothing here talks to
    the network or the game: it is plain tables + numbers, so the mock tests
    load it as it is.

    Numbers are game balance only, not medical values.
]]--

HM_Surgery = HM_Surgery or {}
local S = HM_Surgery
S.Live = S.Live or {}
local L = S.Live

L.CFG = {
    STEP_SEC = 20,          -- expected seconds of play per step (sets the ooze rate)
    BLEED_PER_EFFECT = 14,  -- mL/s of a bleeder left by a step that reported bleed = 1
    BLEED_MIN_EFFECT = 0.15,-- a step's bleed effect below this leaves no bleeder
    ALERT_RATE = 5,         -- mL/s of uncontrolled bleeders that raises the alert
    MAX_BLEEDERS = 8,
    MAX_DT = 10,            -- seconds advanced at most in one go (a lost packet)
    DRUNK_BLEED = 1.25,     -- alcohol thins the blood (owner's doc: drunk is a RISK)
    CLOSED_OOZE = 0.15,     -- ooze left after a good closure
    CONTROL_FULL = 0.7,     -- a hemostasis score that stops a bleeder outright
    -- HTS 1.3.19 complications (owner 2026-12-17: "interruptions the assistant
    -- should handle, layered over the surgeon's work; values that keep
    -- falling; change the saline / blood bag; anaesthetic time -- too little
    -- and the patient wakes up and makes more minigames; all doable alone,
    -- the patient may end worse off but never dies")
    IV_SECONDS = 150,       -- the drip bag empties this long after the body is opened
    IV_BLEED = 1.25,        -- blood goes this much faster with the bag empty
    IV_STAB = 0.12,         -- and the patient is this much less stable
    IV_IMPROVISED = 0.4,    -- a change with no fluid bag to hand (the last of it, a flush)
    ANES_BASE = 80,         -- seconds an anaesthetic holds at analgesia 0 ...
    ANES_PER = 140,         -- ... plus this much at analgesia 1 (P18 adds more)
    WAKE_RATE = 0.06,       -- consciousness rising per second once it wears off
    WAKE_SHOWN = 0.35,      -- "waking" complication from this consciousness on
    SUCTION_VIS = 0.45,     -- "suction" complication when visibility falls under this
}
-- complication -> the minigame that handles it (HM_SurgeryGames kinds) and
-- what is said in the event / the assistant's command
L.COMPLICATIONS = {
    bleeding = { game = "pulse" }, unstable = { game = "stabilize" },
    waking = { game = "anesthesia" }, iv = { game = "valve" }, suction = { game = "exposure" },
}
L.COMPLICATION_ORDER = { "bleeding", "unstable", "waking", "iv", "suction" }
-- steps that open the body (the wound oozes from here on)
L.OPENS = { P01 = true, P10 = true, P13 = true }
-- steps that control bleeding (every uncontrolled bleeder)
L.CONTROLS = { P02 = true }
-- the closure step
L.CLOSES = { P08 = true }
-- steps that do not touch the tissue (no pain, no tissue / dirt from them)
L.CALM = { P16 = true, P17 = true, P18 = true, P20 = true, P22 = true, P23 = true, P24 = true }

local function clamp(v, a, b) v = tonumber(v) or 0; if v < a then return a elseif v > b then return b end return v end

-- ------------------------------------------------------------ sandbox
-- SandboxVars.HomeMedic.<name>; nil (option missing) = the default
function L.opt(name, default)
    local sv = SandboxVars and SandboxVars.HomeMedic
    local v = sv and sv[name]
    if v == nil then return default end
    return v
end
function L.dynamicBleeding() return L.opt("SurgeryDynamicBleeding", true) ~= false end
function L.consumePerStep() return L.opt("SurgeryConsumePerStep", true) ~= false end
function L.emergencySwitch() return L.opt("SurgeryEmergencySwitch", true) ~= false end
function L.drunkIsRisk() return L.opt("SurgeryDrunkIsRisk", true) ~= false end
function L.bleedMult() return clamp(tonumber(L.opt("SurgeryBleedingMultiplier", 1.0)) or 1, 0.1, 5) end

-- ------------------------------------------------------------ scene
-- a = { sid, part, seed, startMl, maxMl, asepsis, analgesia, consciousness, drunk }
function L.newScene(a)
    a = a or {}
    local s = S.Surgeries and S.Surgeries[a.sid] or nil
    return {
        sid = a.sid, part = a.part, seed = tonumber(a.seed) or 0,
        steps = tonumber(a.steps) or (s and #s.steps) or 1,
        expectMl = s and tonumber(s.bloodLoss) or 200,   -- what a clean operation costs
        startMl = tonumber(a.startMl) or 5000, maxMl = math.max(1, tonumber(a.maxMl) or 5000),
        lossMl = 0, appliedMl = 0,
        open = false, closed = false,
        bleeders = {}, nextId = 1,
        tissue = 0, contamination = 0, visibility = 1, pain = 0,
        asepsis = clamp(a.asepsis, 0, 1),
        analgesia = clamp(a.analgesia, 0, 1),
        consciousness = clamp(a.consciousness == nil and 1 or a.consciousness, 0, 1),
        drunk = a.drunk == true,
        started = {}, ended = {}, scores = {}, effects = {}, history = {},
        emergencies = 0, alerts = 0,
        -- 1.3.19: the drip bag (0..1, drains once the body is open) and the
        -- anaesthetic's time left (seconds; nil = the patient was never put under)
        iv = 1, t = 0, handled = {},
        anaLeft = L.anaesthesiaFor(a.analgesia, a.consciousness),
    }
end

-- seconds an anaesthetic holds for this analgesia / consciousness (nil = none given)
function L.anaesthesiaFor(analgesia, consciousness)
    analgesia = clamp(analgesia, 0, 1)
    consciousness = clamp(consciousness == nil and 1 or consciousness, 0, 1)
    if analgesia < 0.3 and consciousness > 0.6 then return nil end
    return L.CFG.ANES_BASE + L.CFG.ANES_PER * analgesia
end

-- base ooze of an open wound, mL/s
function L.oozeRate(sc)
    if not sc.open then return 0 end
    local r = sc.expectMl / (math.max(1, sc.steps) * L.CFG.STEP_SEC)
    if sc.closed then r = r * L.CFG.CLOSED_OOZE end
    return r
end

function L.uncontrolled(sc)
    local t = 0
    for _, b in ipairs(sc.bleeders) do if not b.controlled then t = t + b.rate end end
    return t
end

function L.ivEmpty(sc) return sc.open and not sc.closed and (tonumber(sc.iv) or 1) <= 0 end

function L.totalRate(sc, mult)
    local r = (L.oozeRate(sc) + L.uncontrolled(sc)) * (mult or L.bleedMult())
    if sc.drunk then r = r * L.CFG.DRUNK_BLEED end
    if L.ivEmpty(sc) then r = r * L.CFG.IV_BLEED end
    return r
end

-- blood the patient has now (as far as the scene knows), fraction of full
function L.bloodFrac(sc)
    return clamp((sc.startMl - sc.lossMl) / sc.maxMl, 0, 1.2)
end

-- move the scene on by dt seconds -> mL lost in that time
function L.advance(sc, dt, mult)
    dt = clamp(dt, 0, L.CFG.MAX_DT)
    if dt <= 0 then return 0 end
    local ml = L.totalRate(sc, mult) * dt
    -- never more than the patient has
    ml = math.min(ml, math.max(0, sc.startMl - sc.lossMl))
    sc.lossMl = sc.lossMl + ml
    -- blood in the field hides it; it clears slowly once controlled
    local want = 1 - math.min(0.7, L.uncontrolled(sc) / 20 + (sc.open and not sc.closed and 0.05 or 0))
    local k = math.min(1, dt / 4)
    sc.visibility = clamp(sc.visibility + (want - sc.visibility) * k, 0, 1)
    -- 1.3.19: the drip bag and the anaesthetic run down with time
    sc.t = (tonumber(sc.t) or 0) + dt
    if sc.open and not sc.closed then sc.iv = clamp((tonumber(sc.iv) or 1) - dt / L.CFG.IV_SECONDS, 0, 1) end
    if sc.anaLeft then
        sc.anaLeft = sc.anaLeft - dt
        if sc.anaLeft <= 0 then
            sc.anaLeft = 0
            if not sc.waking then sc.waking = true end
        end
    end
    if sc.waking then
        sc.consciousness = clamp(sc.consciousness + L.CFG.WAKE_RATE * dt, 0, 1)
        sc.analgesia = clamp(sc.analgesia - 0.02 * dt, 0.1, 1)
    end
    -- phase 7: the worst moment counts for "patient stability"
    sc.minStab = math.min(tonumber(sc.minStab) or 1, L.vitals(sc).stability)
    return ml
end

-- blood lost but not given to EHR yet (the server's ledger: never twice)
function L.unapplied(sc) return math.max(0, sc.lossMl - sc.appliedMl) end
function L.markApplied(sc, ml) sc.appliedMl = math.min(sc.lossMl, sc.appliedMl + math.max(0, tonumber(ml) or 0)) end

function L.addBleeder(sc, rate, step, why)
    rate = tonumber(rate) or 0
    if rate <= 0 then return nil end
    if #sc.bleeders >= L.CFG.MAX_BLEEDERS then
        -- no new entry: the biggest open one gets worse instead
        local big
        for _, b in ipairs(sc.bleeders) do if not b.controlled and (not big or b.rate > big.rate) then big = b end end
        if big then big.rate = big.rate + rate; return big end
        return nil
    end
    local b = { id = sc.nextId, rate = rate, controlled = false, step = step, why = why }
    sc.nextId = sc.nextId + 1
    sc.bleeders[#sc.bleeders + 1] = b
    return b
end

-- hemostasis with quality q (0..1): every uncontrolled bleeder slows by q;
-- a good job (>= CONTROL_FULL) or a trickle under 1 mL/s stops it
function L.control(sc, q)
    q = clamp(q, 0, 1)
    local stopped = 0
    for _, b in ipairs(sc.bleeders) do
        if not b.controlled then
            b.rate = b.rate * (1 - q)
            if q >= L.CFG.CONTROL_FULL or b.rate < 1 then b.controlled = true; b.rate = 0; stopped = stopped + 1 end
        end
    end
    return stopped
end

function L.onStepStart(sc, n, pid)
    sc.started[n] = true
    if L.OPENS[pid] and not sc.open then
        sc.open = true
        local s = S.Surgeries and S.Surgeries[sc.sid]
        sc.pain = clamp(sc.pain + (s and s.pain or 40) * 0.3 * (1 - 0.8 * sc.analgesia), 0, 100)
    end
end

-- a finished step: its score and side effects change the scene
function L.onStepEnd(sc, n, pid, score, fx)
    score = clamp(score, 0, 1)
    fx = type(fx) == "table" and fx or {}
    sc.ended[n] = true
    sc.scores[n] = score
    sc.effects[n] = fx
    local bleed = clamp(fx.bleed, 0, 1)
    if L.CONTROLS[pid] then
        -- the planned hemostasis step works on every bleeder; its score
        -- already says how much it left, so it adds no bleeder of its own
        L.control(sc, score)
    elseif bleed >= L.CFG.BLEED_MIN_EFFECT then
        L.addBleeder(sc, bleed * L.CFG.BLEED_PER_EFFECT, n, "step")
    end
    sc.tissue = clamp(sc.tissue + clamp(fx.tissue, 0, 1) * 0.5, 0, 1)
    sc.contamination = clamp(sc.contamination + clamp(fx.dirt, 0, 1) * 0.5 + ((L.CALM[pid] or not sc.open) and 0 or (1 - sc.asepsis) * 0.05), 0, 1)
    if not L.CALM[pid] then
        sc.pain = clamp(sc.pain + (5 + 20 * clamp(fx.tissue, 0, 1) + 30 * clamp(fx.neuro, 0, 1)) * (1 - 0.8 * sc.analgesia), 0, 100)
    end
    if L.CLOSES[pid] and score >= 0.5 then sc.closed = true end
    -- phase 6 steps change the scene itself
    if pid == "P16" then sc.assessed = score
    elseif pid == "P17" then sc.asepsis = clamp(sc.asepsis + (score - 0.5) * 0.2, 0, 1)
    elseif pid == "P18" then
        sc.analgesia = clamp(sc.analgesia + 0.3 * score, 0, 1)
        sc.consciousness = clamp(math.min(sc.consciousness, 1 - 0.5 * score), 0, 1)
        -- 1.3.19: the dose sets how long it holds (a poor dose wears off early)
        local base = L.anaesthesiaFor(sc.analgesia, sc.consciousness)
        sc.anaLeft = base and base * (0.5 + 0.8 * score) or nil
        sc.waking = false
    elseif pid == "P19" then sc.visibility = clamp(sc.visibility + 0.4 * score, 0, 1)
    elseif pid == "P20" then
        -- what the inspection found is dealt with: earlier leftovers shrink
        for m, e in pairs(sc.effects) do
            if m ~= n and type(e) == "table" and e.residual then e.residual = clamp(e.residual * (1 - 0.7 * score), 0, 1) end
        end
        sc.inspected = score
    elseif pid == "P21" then sc.dressingQ = score
    elseif pid == "P22" then sc.recoveryQ = score
    elseif pid == "P24" then sc.retained = clamp(fx.residual, 0, 1) >= 0.5 end
    sc.history[#sc.history + 1] = { n = n, pid = pid, score = score }
end

-- an emergency hemostasis (switched to in the middle of a step)
function L.onEmergency(sc, q)
    sc.emergencies = sc.emergencies + 1
    return L.control(sc, q)
end

-- every complication running now, most urgent first:
-- "bleeding" (uncontrolled bleeders past the alert rate), "unstable"
-- (stability under 0.4), and 1.3.19's "waking", "iv" (bag empty), "suction"
function L.complications(sc)
    local out = {}
    if L.uncontrolled(sc) >= L.CFG.ALERT_RATE then out[#out + 1] = "bleeding" end
    if L.vitals(sc).stability < 0.4 then out[#out + 1] = "unstable" end
    if sc.waking and sc.consciousness >= L.CFG.WAKE_SHOWN then out[#out + 1] = "waking" end
    if L.ivEmpty(sc) then out[#out + 1] = "iv" end
    if sc.open and not sc.closed and sc.visibility < L.CFG.SUCTION_VIS then out[#out + 1] = "suction" end
    return out
end

-- the most urgent complication, or nil
function L.alert(sc)
    return L.complications(sc)[1]
end

-- a complication handled with quality q (0..1). iv: hasFluid = a real bag
-- was hung (else an improvised flush). -> a short word for the log
function L.onComplication(sc, kind, q, hasFluid)
    q = clamp(q, 0, 1)
    sc.handled = sc.handled or {}
    sc.handled[kind] = (sc.handled[kind] or 0) + 1
    if kind == "iv" then
        sc.iv = hasFluid and 1 or L.CFG.IV_IMPROVISED * (0.5 + 0.5 * q)
        return hasFluid and "new bag" or "improvised"
    elseif kind == "waking" then
        sc.waking = false
        sc.consciousness = clamp(math.min(sc.consciousness, 0.6 - 0.45 * q), 0.1, 1)
        sc.analgesia = clamp(math.max(sc.analgesia, 0.45 + 0.45 * q), 0, 1)
        sc.anaLeft = 50 + 110 * q
        return "under again"
    elseif kind == "suction" then
        sc.visibility = clamp(sc.visibility + 0.25 + 0.5 * q, 0, 1)
        return "field clear"
    end
    return "?"
end

-- phase 6: emergency stabilisation (P23) -- calms the patient and holds the
-- circulation up for a minute (sc.supportUntil, server clock in ms)
function L.onStabilize(sc, q, t)
    q = clamp(q, 0, 1)
    sc.emergencies = sc.emergencies + 1
    sc.pain = clamp(sc.pain - 30 * q, 0, 100)
    sc.support = 0.25 * q
    sc.supportUntil = (tonumber(t) or 0) + 60000
end

-- patient movement 0..1: pain that is not relieved, in someone awake
function L.motion(sc)
    -- phase 9: an assistant holding the patient halves it
    return clamp((sc.pain / 100) * (1 - sc.analgesia) * sc.consciousness * 1.4 * (sc.held and 0.5 or 1), 0, 1)
end

-- the monitor: derived from the scene (display + the stability the
-- server judges with). hr bpm, sys / dia mmHg, spo2 %, the rest 0..1
function L.vitals(sc)
    local f = L.bloodFrac(sc)
    local deficit = math.max(0, 0.9 - f)
    local pain = sc.pain * (1 - sc.analgesia)
    local unc = L.uncontrolled(sc)
    local hr = 72 + 140 * deficit + 0.35 * pain + 25 * math.min(1, unc / 15)
    local sys = 118 - 120 * deficit - 6 * math.min(1, unc / 15)
    local dia = 76 - 70 * deficit
    local spo2 = 98 - 30 * math.max(0, 0.7 - f) - (sc.drunk and 1 or 0)
    local stability = clamp(1 - deficit * 2.2 - pain / 250 - math.min(0.3, unc / 40) + (tonumber(sc.support) or 0)
        - (L.ivEmpty(sc) and L.CFG.IV_STAB or 0) - (sc.waking and 0.1 * sc.consciousness or 0), 0, 1)
    return {
        hr = math.floor(clamp(hr, 30, 190) + 0.5),
        sys = math.floor(clamp(sys, 40, 160) + 0.5),
        dia = math.floor(clamp(dia, 20, 110) + 0.5),
        spo2 = math.floor(clamp(spo2, 50, 100) + 0.5),
        blood = f,
        sterile = clamp(sc.asepsis * (1 - sc.contamination), 0, 1),
        visibility = sc.visibility,
        stability = stability,
        rate = L.totalRate(sc),
        uncontrolled = unc,
    }
end

-- what the server sends after every batch (small: numbers + the bleeders)
function L.snapshot(sc)
    local bl = {}
    for _, b in ipairs(sc.bleeders) do
        bl[#bl + 1] = { id = b.id, rate = math.floor(b.rate * 10 + 0.5) / 10, controlled = b.controlled == true }
    end
    return {
        lossMl = math.floor(sc.lossMl + 0.5), startMl = math.floor(sc.startMl + 0.5), maxMl = math.floor(sc.maxMl + 0.5),
        open = sc.open, closed = sc.closed, bleeders = bl,
        tissue = sc.tissue, contamination = sc.contamination, visibility = sc.visibility, pain = sc.pain,
        asepsis = sc.asepsis, analgesia = sc.analgesia, consciousness = sc.consciousness, drunk = sc.drunk,
        alert = L.alert(sc), expectMl = sc.expectMl, steps = sc.steps, support = sc.support, held = sc.held == true, foreign = sc.foreign,
        iv = sc.iv, anaLeft = sc.anaLeft, waking = sc.waking == true, t = sc.t, comp = L.complications(sc),
    }
end

-- the client's copy, rebuilt from a snapshot
function L.fromSnapshot(sid, snap)
    snap = type(snap) == "table" and snap or {}
    local sc = L.newScene({ sid = sid, startMl = snap.startMl, maxMl = snap.maxMl, asepsis = snap.asepsis,
        analgesia = snap.analgesia, consciousness = snap.consciousness, drunk = snap.drunk == true })
    sc.lossMl = tonumber(snap.lossMl) or 0
    sc.open, sc.closed = snap.open == true, snap.closed == true
    sc.tissue, sc.contamination = tonumber(snap.tissue) or 0, tonumber(snap.contamination) or 0
    sc.visibility, sc.pain = tonumber(snap.visibility) or 1, tonumber(snap.pain) or 0
    sc.expectMl = tonumber(snap.expectMl) or sc.expectMl
    sc.steps = tonumber(snap.steps) or sc.steps
    sc.support = tonumber(snap.support) or 0
    sc.held = snap.held == true
    sc.foreign = tonumber(snap.foreign)
    sc.iv = tonumber(snap.iv) or 1
    sc.anaLeft = tonumber(snap.anaLeft)
    sc.waking = snap.waking == true
    sc.t = tonumber(snap.t) or 0
    for _, b in ipairs(type(snap.bleeders) == "table" and snap.bleeders or {}) do
        sc.bleeders[#sc.bleeders + 1] = { id = b.id, rate = tonumber(b.rate) or 0, controlled = b.controlled == true }
    end
    return sc
end

-- which steps of an operation use a consumable slot (its first step), so the
-- server takes it when that step starts; slots no step uses go at the start
function L.slotStep(sid, steps)
    local s = S.Surgeries and S.Surgeries[sid]
    local out = {}
    if not s then return out end
    for n, pid in ipairs(steps or s.steps) do
        local p = S.Procedures and S.Procedures[pid]
        if p and p.tool and out[p.tool] == nil then out[p.tool] = n end
    end
    return out
end

-- ------------------------------------------------------------ phase 7: the outcome
-- Owner's doc: one good step must not make up for the step that IS the
-- treatment. Five axes (weights) + critical objectives per operation.
L.AXES = { { "effect", 0.35 }, { "stability", 0.25 }, { "tissue", 0.20 }, { "asepsis", 0.10 }, { "wound", 0.10 } }
-- what must be true for the treatment to count as complete: { pid, effect, max }
-- (the step's effect must stay under max) or { pid, min = score }
L.CRITICAL = {
    debridement = { { "P04", "residual", 0.5 } },
    abscess_drainage = { { "P05", "residual", 0.5 } },
    foreign_body = { { "P06", "residual", 0.01 } },   -- every object out
    parasite_extraction = { { "P06", "residual", 0.5 } },
    thoracic = { { "P15", "organ", 0.5 }, { "P09", "residual", 0.5 } },
    organ_salvage = { { "P15", "organ", 0.5 } },
    neurosurgery = { { "P14", "residual", 0.5 }, { "P13", "neuro", 0.5 } },
    blood_purification = { { "P11", min = 0.45 } },
    amputation = { { "P07", min = 0.25 } },
    experimental = { { "P12", min = 0.45 } },
}
-- steps that ARE the treatment (the "effect" axis); the rest is around it
L.SUPPORT = { P01 = true, P02 = true, P08 = true, P16 = true, P17 = true, P18 = true, P19 = true,
    P20 = true, P21 = true, P22 = true, P23 = true, P24 = true }

-- steps, scores[n], effects[n] -> { axes = {name = 0..1}, q, critical = { {key, ok} }, critOk }
function L.outcome(sc, sid, steps, scores, effects)
    local function idx(pid) for n, p in ipairs(steps) do if p == pid then return n end end return nil end
    local sum, cnt, worstRes = 0, 0, 0
    for n, pid in ipairs(steps) do
        local v = scores[n]
        if v ~= nil and not L.SUPPORT[pid] then sum = sum + v; cnt = cnt + 1 end
        local e = effects[n]
        if type(e) == "table" and not L.SUPPORT[pid] then worstRes = math.max(worstRes, tonumber(e.residual) or 0, tonumber(e.organ) or 0) end
    end
    local effect = cnt > 0 and (sum / cnt) * (1 - 0.5 * worstRes) or 0
    local endStab = L.vitals(sc).stability
    local stability = clamp(0.5 * (tonumber(sc.minStab) or endStab) + 0.5 * endStab, 0, 1)
    local tissue = clamp(1 - sc.tissue, 0, 1)
    local asepsis = clamp(sc.asepsis * (1 - sc.contamination), 0, 1)
    local w, wn = 0, 0
    for _, pid in ipairs({ "P08", "P21" }) do
        local n = idx(pid)
        if n and scores[n] ~= nil then w = w + scores[n]; wn = wn + 1 end
    end
    local wound = wn > 0 and w / wn or 0.7
    if sc.retained then wound = wound * 0.4 end
    local axes = { effect = effect, stability = stability, tissue = tissue, asepsis = asepsis, wound = wound }
    local q = 0
    for _, a in ipairs(L.AXES) do q = q + axes[a[1]] * a[2] end
    local crit, ok = {}, true
    for _, c in ipairs(L.CRITICAL[sid] or {}) do
        local n = idx(c[1])
        local pass
        if not n or scores[n] == nil then pass = false
        elseif c.min then pass = scores[n] >= c.min
        else pass = (tonumber(type(effects[n]) == "table" and effects[n][c[2]]) or 0) < c[3] end
        crit[#crit + 1] = { key = c[1] .. (c[2] and ("_" .. c[2]) or ""), ok = pass }
        if not pass then ok = false end
    end
    -- every operation: no bleeding left running, nothing left inside
    local bleedOk = L.uncontrolled(sc) < L.CFG.ALERT_RATE
    crit[#crit + 1] = { key = "bleeding", ok = bleedOk }
    crit[#crit + 1] = { key = "retained", ok = not sc.retained }
    if not bleedOk or sc.retained then ok = false end
    return { axes = axes, q = clamp(q, 0, 1), critical = crit, critOk = ok }
end

-- the state the result is shown as
function L.resultState(o, q, success, aborted, complication, dead)
    if dead then return "Fatal" end
    if aborted then return (o and o.axes.stability >= 0.5 and o.critical and o.critical[#o.critical - 1].ok) and "AbortedStable" or "AbortedUnstable" end
    if complication and q < success then return "CriticalComplication" end
    if q < success then return "Incomplete" end
    if o and not o.critOk then return "Partial" end
    return "Successful"
end

-- steps that do the work on the body (prep games do not set the ooze pace)
function L.coreSteps(steps)
    local n = 0
    for _, pid in ipairs(steps or {}) do
        local p = S.Procedures and S.Procedures[pid]
        if not (p and p.prep) then n = n + 1 end
    end
    return math.max(1, n)
end

return L
