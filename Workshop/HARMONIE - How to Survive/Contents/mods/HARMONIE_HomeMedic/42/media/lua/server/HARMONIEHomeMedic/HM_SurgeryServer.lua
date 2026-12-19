--[[
    HARMONIE - Home Medic : surgery system, authoritative side
    (dedicated server in MP; the same Lua state in single player)

    Begin  -- checks everything again with the server's own view (supplies
              are searched on the doctor, the floor and nearby containers),
              asks the PATIENT for consent with the list of risks (owner,
              2026-10-10), and only after a yes uses up the consumables and
              hands out a permit.
    Finish -- the client only reports how each minigame went (0..1 per
              step). The server clamps that, computes the quality and
              decides everything else: stages removed, blood lost, pain,
              the new incision, surgical-site infection, XP. Then syncs.
    Nothing here runs on a tick; it all happens on those two commands.
]]--

require "HARMONIEHomeMedic/Surgery/HM_Surgery"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryRules"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryRecovery"

local S = HM_Surgery
S.Server = S.Server or {}
local SV = S.Server
SV.permits = SV.permits or {}
SV.consents = SV.consents or {}   -- patient key -> { id, doctor, args, at }
SV.MODULE = "HARMONIE_HM_Surgery"

local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function hours() return getGameTime and getGameTime():getWorldAgeHours() or 0 end
local function call(obj, method, ...)
    if not obj or not obj[method] then return nil end
    local ok, v = pcall(obj[method], obj, ...)
    if ok then return v end
    return nil
end
local function rand100() return ZombRand and ZombRand(10000) / 100 or math.random() * 100 end
local function clamp01(v) v = tonumber(v) or 0; if v < 0 then return 0 elseif v > 1 then return 1 end return v end

local function keyOf(player)
    local u = call(player, "getUsername")
    if u and u ~= "" then return u end
    return tostring(call(player, "getPlayerNum") or 0)
end

function SV.reply(doctor, command, args)
    if isServer and isServer() then
        if sendServerCommand then sendServerCommand(doctor, SV.MODULE, command, args or {}) end
    elseif S.Client and S.Client.onServerCommand then
        S.Client.onServerCommand(SV.MODULE, command, args or {})
    end
end

local function findPatient(doctor, args)
    if isServer and isServer() then
        local id = tonumber(args.patientOnline)
        if not id then return doctor end
        local online = getOnlinePlayers and getOnlinePlayers()
        if online then
            for i = 0, online:size() - 1 do
                local p = online:get(i)
                if p and call(p, "getOnlineID") == id then return p end
            end
        end
        return nil
    end
    local n = tonumber(args.patientNum)
    return n and getSpecificPlayer and getSpecificPlayer(n) or doctor
end

local function consentOk(doctor, patient)
    if doctor == patient or not (isServer and isServer()) then return true end
    local f = EHR and EHR.ServerCommands and EHR.ServerCommands.HasActiveExamSession
    if not f then return true end
    local ok, r = pcall(f, doctor, patient, true)
    return ok and r == true
end

-- ------------------------------------------------------------ consumption
local function takeFromWorld(it)
    local wi = call(it, "getWorldItem")
    if not wi then return false end
    local sq = call(wi, "getSquare")
    if sq and isServer and isServer() and sq.transmitRemoveItemFromSquare then pcall(sq.transmitRemoveItemFromSquare, sq, wi) end
    call(wi, "removeFromWorld")
    call(wi, "removeFromSquare")
    call(it, "setWorldItem", nil)
    return true
end

local function removeItem(it)
    if takeFromWorld(it) then return true end
    local c = call(it, "getContainer")
    if not c then return false end
    call(c, "DoRemoveItem", it)
    if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, c, it) end
    return true
end

-- 1.3.21 mastery: maybe keep a supply (First Aid above 5); tells the surgeon
function SV.consumeMastery(permit, it, label)
    local lvl = permit and tonumber(permit.mastery) or 0
    local c = S.masterySave and S.masterySave(lvl) or 0
    if it and c > 0 and ZombRand and ZombRand(10000) < math.floor(c * 10000 + 0.5) then
        HMLog("Surgery", "%s: mastery %d -- %s NOT used up (chance %.0f in 100)", HMLogName(permit.doctor), lvl, tostring(label), c * 100)
        SV.reply(permit.doctor, "MasterySaved", { slot = label })
        return false
    end
    SV.consume(it)
    return true
end

function SV.consume(it)
    if not it then return end
    local fc = call(it, "getFluidContainer")
    if fc then
        local amount = tonumber(call(fc, "getAmount")) or 0
        call(fc, "adjustAmount", math.max(0, amount - 0.1))
        if isServer and isServer() and sendItemStats then pcall(sendItemStats, it) end
        return
    end
    if call(it, "IsDrainable") then
        if it.UseAndSync then call(it, "UseAndSync") else call(it, "Use") end
        if isServer and isServer() and sendItemStats then pcall(sendItemStats, it) end
        return
    end
    removeItem(it)
end

-- ------------------------------------------------------------ consent
-- yes when: on yourself and you accepted the form (args.consent), or the
-- patient just answered yes to THIS request (args.consentId, set by
-- SV.ConsentReply -- never trusted from the doctor's own message)
function SV.consentGiven(doctor, patient, args)
    if doctor == patient then return args.consent == true end
    if not (isServer and isServer()) then return args.consent == true end   -- single player, split screen: one screen, one form
    return args.consentOk == true
end

function SV.ConsentReply(patient, args)
    if type(args) ~= "table" then return end
    local key = keyOf(patient)
    local c = SV.consents[key]
    if not c or c.id ~= args.id then
        HMLog("Surgery", "%s: consent answer IGNORED -- no matching request", HMLogName(patient))
        return
    end
    SV.consents[key] = nil
    local doctor = c.doctor
    if nowMs() - c.at > (S.CONSENT_SECONDS + 5) * 1000 then
        HMLog("Surgery", "%s: consent answer too late", HMLogName(patient))
        SV.reply(doctor, "Denied", { reason = "ConsentTimeout" })
        return
    end
    if args.yes ~= true then
        HMLog("Surgery", "%s DECLINED %s by %s", HMLogName(patient), tostring(c.args and c.args.sid), HMLogName(doctor))
        SV.reply(doctor, "Denied", { reason = "ConsentDeclined" })
        return
    end
    HMLog("Surgery", "%s accepted %s by %s", HMLogName(patient), tostring(c.args and c.args.sid), HMLogName(doctor))
    local a = {}
    for k, v in pairs(c.args or {}) do a[k] = v end
    a.fromClient = nil
    a.consentOk = true
    SV.Begin(doctor, a)
end

-- Surgery 2.0 phase 6: what the patient assessment (P16) shows -- keys
-- and numbers only (each client words them in its own language)
function SV.facts(permit, ev)
    local f = {}
    local function add(k, v, bad) f[#f + 1] = { k = k, v = v, bad = bad == true } end
    local bf = ev.bloodNow
    if bf then add("blood", math.floor(bf * 100 + 0.5), bf < 0.75) end
    add("skill", tonumber(ev.gap) or 0, (tonumber(ev.gap) or 0) < 0)
    add("know", ev.knowsDisease == false and 0 or 1, ev.knowsDisease == false)
    add("asepsis", math.floor((tonumber(ev.asepsis) or 0) * 100 + 0.5), (tonumber(ev.asepsis) or 0) < 0.6)
    add("anesthesia", math.floor((tonumber(ev.anesthesia) or 0) * 100 + 0.5), (tonumber(ev.anesthesia) or 0) < 0.6)
    add("stomach", tonumber(ev.aspiration) or 0, (tonumber(ev.aspiration) or 0) > 0)
    add("tools", math.floor((tonumber(ev.toolQ) or 1) * 100 + 0.5), (tonumber(ev.toolQ) or 1) < 0.999)
    if ev.drunkRisk then add("drunk", 1, true) end
    return f
end

-- ------------------------------------------------------------ begin
function SV.Begin(doctor, args)
    if not doctor or type(args) ~= "table" then return end
    if args.fromClient then args.consentOk = nil end
    local deny = function(reason)
        HMLog("Surgery", "%s: surgery %s on %s DENIED (%s)", HMLogName(doctor), tostring(args and args.sid), tostring(args and args.part), tostring(reason))
        SV.reply(doctor, "Denied", { reason = reason })
    end
    if SandboxVars and SandboxVars.HomeMedic and SandboxVars.HomeMedic.SurgeryEnabled == false then return deny("Disabled") end
    local sid = tostring(args.sid or "")
    local s = S.Surgeries[sid]
    if not s or s.planned then return deny("Unknown") end
    local patient = findPatient(doctor, args)
    if not patient or call(patient, "isDead") then return deny("NoPatient") end
    if S.distance(doctor, patient) > S.MAX_DISTANCE + 0.5 then return deny("TooFar") end
    if not consentOk(doctor, patient) then return deny("Consent") end
    if not S.surgeryUnlocked(doctor, sid) then return deny("Locked") end
    local part = S.partByName(patient, args.part)
    if not part then return deny("NoPart") end

    S.Sources.forget(doctor)
    local ev = S.evaluate(doctor, patient, part, sid)
    if not ev.canStart then return deny("NotReady") end

    -- consent: the patient decides, knowing the risks. On yourself the
    -- client showed you the same form (args.consent); another player gets
    -- the form on their own screen and answers with "ConsentReply".
    if not SV.consentGiven(doctor, patient, args) then
        if doctor == patient or not (isServer and isServer()) then return deny("NoConsent") end
        local risks = S.risks(doctor, patient, sid, ev)
        local id = tostring(nowMs()) .. "-" .. tostring(ZombRand and ZombRand(100000) or 0)
        SV.consents[keyOf(patient)] = { id = id, doctor = doctor, args = args, at = nowMs() }
        HMLog("Surgery", "%s asks %s for consent to %s on %s (%d risks, worst level %d)", HMLogName(doctor), HMLogName(patient),
            tostring(sid), tostring(args.part), #risks, S.riskLevel(risks))
        if sendServerCommand then
            sendServerCommand(patient, SV.MODULE, "ConsentAsk", { id = id, sid = sid, part = args.part,
                doctor = call(doctor, "getDisplayName") or keyOf(doctor), risks = risks, seconds = S.CONSENT_SECONDS })
        end
        SV.reply(doctor, "AwaitConsent", { sid = sid })
        return
    end

    -- use up the consumables now (an aborted operation has still used them)
    local dressing = ev.slots.dressing and ev.slots.dressing.item
    local permit = {
        id = tostring(nowMs()) .. "-" .. tostring(ZombRand and ZombRand(100000) or 0),
        sid = sid, doctor = doctor, patient = patient, part = args.part,
        started = nowMs(), asepsis = ev.asepsis or 0, anesthesia = ev.anesthesia or 0, toolQ = ev.toolQ or 1,
        aspiration = ev.aspiration or 0,
        dressingPower = tonumber(call(dressing, "getBandagePower")) or 2,
        dressingAlcohol = call(dressing, "isAlcoholic") == true or (ev.slots.dressing and ev.slots.dressing.q or 0) >= 1,
        dressingType = call(dressing, "getFullType"),
        mastery = S.mastery and S.mastery(doctor) or 0,
    }
    -- Surgery 2.0 (sandbox SurgeryConsumePerStep, default on): a consumable
    -- is taken when the step that uses it STARTS (the dressing when the
    -- wound is dressed); an operation stopped early keeps what it never
    -- reached. Slots no step uses (antiseptic) go now, as before.
    local L = S.Live
    local perStep = L and L.consumePerStep and L.consumePerStep()
    -- Surgery 2.0 phase 6: this patient's workflow (S.flowFor via S.evaluate)
    permit.steps = (type(ev.steps) == "table" and #ev.steps > 0) and ev.steps or s.steps
    permit.slotStep = perStep and L.slotStep(sid, permit.steps) or {}
    permit.pending, permit.missing = {}, {}
    local taken, kept = {}, {}
    for _, slotId in ipairs(s.supplies) do
        local fill = ev.slots[slotId]
        if fill and S.Supplies[slotId].kind == "use" then
            if perStep and (permit.slotStep[slotId] or slotId == "dressing") then
                permit.pending[slotId] = fill
                kept[#kept + 1] = slotId
            else
                SV.consumeMastery(permit, fill.item, slotId)
                taken[#taken + 1] = slotId
            end
        end
    end
    -- instruments (kind tool) wear a little each time their step starts
    permit.tools = {}
    for _, slotId in ipairs(s.supplies) do
        local fill = ev.slots[slotId]
        if fill and S.Supplies[slotId].kind == "tool" then permit.tools[slotId] = fill.item end
    end
    HMLog("Surgery", "%s: supplies taken at the start: %s; kept for their step: %s", HMLogName(doctor),
        #taken > 0 and table.concat(taken, ", ") or "none", #kept > 0 and table.concat(kept, ", ") or "none")
    -- transfusion during the operation (the bag was used up above)
    if ev.slots.blood then
        local ptype = S.bloodType(patient)
        permit.transfusion = { kind = "blood", donor = ev.slots.blood.donor,
            compatible = S.compatible(ev.slots.blood.donor, ptype) }
    elseif ev.slots.saline then
        permit.transfusion = { kind = "saline" }
    end
    S.Sources.forget(doctor)
    SV.permits[keyOf(doctor)] = permit

    -- the instruments only set the starting quality (S.quality), the games
    -- play the same with any of them (request 2026-10-02)
    -- skill against the recommended level sets how hard the games are; each
    -- step also handles like its own instrument (Procedures[].tool)
    local d = S.difficulty(doctor, patient, permit.anesthesia, 1, sid, ev.slots)
    permit.gap = d.gap
    -- Surgery 2.0: the live scene of this operation (the server owns it)
    if L and L.newScene then
        local bd = call(patient, "getModData") and patient:getModData().EHR_Blood
        permit.scene = L.newScene({ sid = sid, part = args.part, seed = ZombRand and ZombRand(1000000) or 0,
            startMl = type(bd) == "table" and tonumber(bd.currentVolume) or nil,
            maxMl = type(bd) == "table" and tonumber(bd.maxVolume) or nil,
            asepsis = ev.asepsis, analgesia = ev.analgesia, consciousness = ev.consciousness,
            drunk = ev.drunkRisk == true, steps = L.coreSteps(permit.steps) })
        -- phase 6: a wound that is already open oozes from the start (and its
        -- operation skips the incision -- S.flowFor)
        if S.woundOpen and S.woundOpen(part) then permit.scene.open = true end
        -- phases 4-5: the objects really in the wound for the extraction game
        -- (a bullet = 1, glass = 2 shards; parasites 1, 2 from stage 2)
        local nf = 0
        if call(part, "haveBullet") == true then nf = nf + 1 end
        if call(part, "haveGlass") == true then nf = nf + 2 end
        if sid == "parasite_extraction" then nf = 1 + ((S.stageOf(patient, "trichinosis") or 0) >= 2 and 1 or 0) end
        permit.scene.foreign = nf
        -- phase 8: the place -- light and space to see; fewer complications
        permit.envScore = tonumber(ev.envScore) or 50
        permit.scene.visibility = math.min(1, 0.8 + 0.2 * permit.envScore / 100)
        HMLog("Surgery", "%s: operating in a %s place (%d/100)", HMLogName(doctor), tostring(ev.envTier), permit.envScore)
        permit.live = L.dynamicBleeding()
        permit.seq, permit.lastAt, permit.lastSync = 0, nowMs(), nowMs()
        permit.nextStep, permit.stepAt, permit.scores, permit.effects = 1, {}, {}, {}
        HMLog("Surgery", "%s: live scene for %s -- blood %s / %s mL, dynamic bleeding %s, emergency switch %s, drunk %s",
            HMLogName(patient), tostring(sid), tostring(permit.scene.startMl), tostring(permit.scene.maxMl),
            tostring(permit.live), tostring(L.emergencySwitch()), tostring(permit.scene.drunk))
    end
    HMLog("Surgery", "%s begins %s on %s's %s (First Aid gap %s, skill %.2f, k %.2f, start quality %s, anesthesia %s)", HMLogName(doctor), tostring(sid), HMLogName(patient),
        tostring(args.part), tostring(d.gap), tonumber(d.skill) or -1, tonumber(d.k) or -1, tostring(permit.toolQ), tostring(permit.anesthesia))
    SV.busy(permit, true)
    SV.reply(doctor, "Begin", { permit = permit.id, sid = sid, part = args.part,
        skill = d.skill, shake = d.shake, tool = d.tool, k = d.k, under = d.under, gap = d.gap, tools = d.tools,
        startQ = permit.toolQ,
        steps = permit.steps, facts = SV.facts(permit, ev),
        live = permit.scene ~= nil, liveBlood = permit.live == true, scene = permit.scene and L.snapshot(permit.scene) or nil,
        emergency = L and L.emergencySwitch and L.emergencySwitch() or false })
end

-- ------------------------------------------------------------ live session (Surgery 2.0)
SV.MAX_EVENTS = 8
SV.MIN_STEP_MS = 1500
SV.SYNC_MS = 5000

-- move the scene on to server time t
function SV.advance(permit, t)
    local sc = permit.scene
    if not sc then return 0 end
    local dt = ((t or nowMs()) - (permit.lastAt or t)) / 1000
    permit.lastAt = t
    if sc.supportUntil and t and t > sc.supportUntil then sc.support, sc.supportUntil = 0, nil end
    -- with dynamic bleeding off the scene still runs (alerts, monitor) but
    -- costs no blood: the old grade loss is taken at the end
    return S.Live.advance(sc, dt, permit.live and S.Live.bleedMult() or 0)
end

-- give EHR the blood the scene lost that it has not had yet (ledger:
-- never twice -- Finish, Abort and TOC all come through here)
function SV.applyBlood(permit, force)
    local sc = permit.scene
    if not sc or not permit.live then return 0 end
    local L = S.Live
    local ml = math.floor(L.unapplied(sc))
    local B = EHR and EHR.Blood
    local patient = permit.patient
    if ml >= 1 and B and B.ModifyBloodVolume then
        local bd = patient:getModData().EHR_Blood
        local cur = type(bd) == "table" and tonumber(bd.currentVolume) or nil
        local max = type(bd) == "table" and tonumber(bd.maxVolume) or nil
        local take = ml
        -- 0.33.4: an amputation never leaves less than 10% of full blood
        -- HTS 1.3.19 (owner: "the patient may end worse off but must never
        -- die"): EVERY operation stops taking blood at 10% of full
        if cur and max then
            local minLeft = (HM_AmputationBlood and tonumber(HM_AmputationBlood.MIN_LEFT)) or 0.10
            take = math.max(0, math.min(take, math.floor(cur - minLeft * max)))
        end
        if take > 0 then
            if HMHealthLog and HMHealthLog.bloodWhy then pcall(HMHealthLog.bloodWhy, patient, "surgery " .. tostring(permit.sid)) end
            pcall(B.ModifyBloodVolume, patient, -take)
        end
        L.markApplied(sc, ml)
        permit.appliedTotal = (permit.appliedTotal or 0) + take
    end
    local t = nowMs()
    if (force or t - (permit.lastSync or 0) >= SV.SYNC_MS) and EHR and EHR.SafeTransmitModData then
        permit.lastSync = t
        pcall(EHR.SafeTransmitModData, patient)
    end
    return ml
end

local function cleanFx(raw)
    local c = {}
    if type(raw) == "table" then
        for _, key in ipairs(S.EFFECT_KEYS) do
            if raw[key] ~= nil then c[key] = clamp01(raw[key]) end
        end
    end
    return c
end

-- one event from the operating window; checked against the session
function SV.event(permit, e, t)
    if type(e) ~= "table" then return end
    local L = S.Live
    local sc = permit.scene
    local s = S.Surgeries[permit.sid]
    local steps = permit.steps or s.steps
    local who = HMLogName(permit.doctor)
    local kind = tostring(e.k)
    local n = tonumber(e.n)
    if kind == "start" then
        if n ~= permit.nextStep or permit.running or not steps[n] then
            HMLog("Surgery", "%s: step start %s REFUSED (next is %s, running %s)", who, tostring(n), tostring(permit.nextStep), tostring(permit.running))
            return
        end
        permit.running, permit.stepAt[n] = n, t
        -- the consumables this step uses
        for slotId, fill in pairs(permit.pending) do
            if permit.slotStep[slotId] == n then
                permit.pending[slotId] = nil
                local still = fill.item and (call(fill.item, "getContainer") or call(fill.item, "getWorldItem"))
                if still then
                    SV.consumeMastery(permit, fill.item, slotId)
                    HMLog("Surgery", "%s: step %d took its %s", who, n, slotId)
                else
                    permit.missing[slotId] = true
                    HMLog("Surgery", "%s: step %d -- its %s is GONE (moved or used elsewhere): the step counts 60%%", who, n, slotId)
                end
            end
        end
        -- instrument wear (sandbox SurgeryInstrumentWear): -1 condition per use
        if S.Live.opt("SurgeryInstrumentWear", true) ~= false then
            for slotId, it in pairs(permit.tools or {}) do
                if permit.slotStep and L.slotStep(permit.sid, steps)[slotId] ~= nil then
                    local p = S.Procedures[steps[n]]
                    if p and p.tool == slotId then
                        local c = tonumber(call(it, "getCondition"))
                        if c and c > 0 then
                            call(it, "setCondition", c - 1)
                            if isServer and isServer() and sendItemStats then pcall(sendItemStats, it) end
                            HMLog("Surgery", "%s: %s wears (condition %d -> %d)", who, slotId, c, c - 1)
                        end
                    end
                end
            end
        end
        L.onStepStart(sc, n, steps[n])
        HMLog("Surgery", "%s: step %d/%d %s started", who, n, #steps, tostring(steps[n]))
    elseif kind == "end" then
        if n ~= permit.running then
            HMLog("Surgery", "%s: step end %s REFUSED (running %s)", who, tostring(n), tostring(permit.running))
            return
        end
        local pid = steps[n]
        local score = clamp01(e.score)
        local took = t - (permit.stepAt[n] or t)
        if took < SV.MIN_STEP_MS then
            HMLog("Surgery", "%s: step %d finished impossibly fast (%d ms) -- scored 0", who, n, took)
            score = 0
        end
        local proc = S.Procedures[pid]
        if proc and proc.tool and permit.missing[proc.tool] then score = score * 0.6 end
        local fx = cleanFx(e.fx)
        L.onStepEnd(sc, n, pid, score, fx)
        permit.scores[n], permit.effects[n] = score, fx
        permit.running, permit.nextStep = nil, n + 1
        permit.evented = true
        HMLog("Surgery", "%s: step %d %s ended -- score %.2f in %.1f s, bleeders open %.1f mL/s, blood lost %d mL so far",
            who, n, tostring(pid), score, took / 1000, L.uncontrolled(sc), math.floor(sc.lossMl + 0.5))
    elseif kind == "emStart" then
        if not L.emergencySwitch() or not permit.running or permit.em then
            HMLog("Surgery", "%s: emergency hemostasis REFUSED (switch %s, running %s, already %s)", who,
                tostring(L.emergencySwitch()), tostring(permit.running), tostring(permit.em ~= nil))
            return
        end
        permit.em = t
        -- 1.3.19: also the new complications (waking / iv / suction)
        local ek = e.kind
        permit.emKind = (ek == "stab" or ek == "waking" or ek == "iv" or ek == "suction") and ek or "bleed"
        sc.alerts = sc.alerts + 1
        HMLog("Surgery", "%s: switched to hemostasis during step %s (%.1f mL/s uncontrolled)", who, tostring(permit.running), L.uncontrolled(sc))
    elseif kind == "emEnd" then
        if not permit.em then HMLog("Surgery", "%s: emergency end with no emergency -- ignored", who); return end
        local q = clamp01(e.score)
        if t - permit.em < SV.MIN_STEP_MS then q = 0 end
        permit.em = nil
        if permit.emKind == "stab" then
            L.onStabilize(sc, q, t)
            HMLog("Surgery", "%s: emergency stabilisation %.2f -- support for 60 s, pain now %.0f", who, q, sc.pain)
        elseif permit.emKind == "waking" or permit.emKind == "iv" or permit.emKind == "suction" then
            local fluid = permit.emKind == "iv" and SV.takeFluid(permit) or nil
            local word = L.onComplication(sc, permit.emKind, q, fluid ~= nil)
            HMLog("Surgery", "%s: the surgeon handled %s alone (%.2f): %s%s", who, permit.emKind, q, word, fluid and (" -- hung " .. fluid) or "")
            permit.soloHandled = (permit.soloHandled or 0) + 1
        else
            local stopped = L.onEmergency(sc, q)
            HMLog("Surgery", "%s: emergency hemostasis %.2f -- %d bleeder(s) stopped, %.1f mL/s still open", who, q, stopped, L.uncontrolled(sc))
        end
    elseif kind ~= "tick" then
        HMLog("Surgery", "%s: unknown surgery event %s -- ignored", who, kind)
    end
end

-- 1.3.19: a fluid bag for the drip -- saline, or a blood bag of any type,
-- from the surgeon's inventory, bags and the room (HARMONIE_Reach) -> its
-- type when one was used, nil when none was there (an improvised flush)
SV.FLUIDS = { ["ExtensiveHealth.SalineBag"] = 1 }
function SV.takeFluid(permit)
    local R = HARMONIE_Reach or HM_Reach
    if not R or not R.each then return nil end
    local found
    pcall(R.each, permit.doctor, function(it)
        local ft = call(it, "getFullType")
        if ft and (SV.FLUIDS[ft] or (ft:find("^ExtensiveHealth%.BloodBag") and ft ~= "ExtensiveHealth.EmptyBloodBag")) then
            found = it
            return true
        end
    end)
    if not found then return nil end
    local ft = call(found, "getFullType")
    if R.remove and R.remove(found) then return ft end
    return nil
end

-- "Act" {permit, seq, events}: a batch from the operating window (step
-- start / end, emergency switch, or an empty heartbeat every 2 s)
function SV.Act(doctor, args)
    if not doctor or type(args) ~= "table" then return end
    local permit = SV.permits[keyOf(doctor)]
    if not permit or permit.id ~= args.permit or not permit.scene then
        HMLogOnce("SurgAct:" .. keyOf(doctor) .. tostring(args.permit), "Surgery", "%s: surgery events IGNORED -- no matching live session", HMLogName(doctor))
        return
    end
    local seq = tonumber(args.seq) or 0
    if seq <= (permit.seq or 0) then
        HMLog("Surgery", "%s: surgery batch %d IGNORED (already had %d)", HMLogName(doctor), seq, permit.seq or 0)
        return
    end
    permit.seq = seq
    local t = nowMs()
    if t - permit.started > S.PERMIT_MS then HMLog("Surgery", "%s: surgery events after the permit expired -- ignored", HMLogName(doctor)); return end
    if call(permit.patient, "isDead") then return end
    SV.advance(permit, t)
    local evs = type(args.events) == "table" and args.events or {}
    for i = 1, math.min(#evs, SV.MAX_EVENTS) do SV.event(permit, evs[i], t) end
    SV.applyBlood(permit, false)
    permit.scene.held = (permit.holdUntil or 0) > t
    local snap = S.Live.snapshot(permit.scene)
    SV.toAssistants(permit, "State", { permit = permit.id, scene = snap })
    if snap.alert and not permit.alertLogged then
        permit.alertLogged = true
        HMLog("Surgery", "%s: BLEEDING ALERT during %s (%.1f mL/s uncontrolled)", HMLogName(permit.patient), tostring(permit.sid), S.Live.uncontrolled(permit.scene))
    elseif not snap.alert then permit.alertLogged = nil end
    SV.reply(doctor, "State", { permit = permit.id, seq = seq, scene = snap })
end

-- ------------------------------------------------------------ outcome
local function clearWoundInfection(patient, part)
    local W = EHR and EHR.WoundInfection
    local name = S.partName(part)
    local data = W and W.GetData and W.GetData(patient)
    if data and data.parts then data.parts[name] = nil end
    if W and W.ClearPartSymptomPain then pcall(W.ClearPartSymptomPain, patient, name) end
    if W and W.ClearVanillaInfection then pcall(W.ClearVanillaInfection, part, "harmonie-surgery")
    else call(part, "setInfectedWound", false) end
end

local function removeForeignBodies(part)
    if call(part, "haveBullet") == true then call(part, "setHaveBullet", false, 0) end
    if call(part, "haveGlass") == true then call(part, "setHaveGlass", false) end
end

-- Gene therapy delivered surgically: EHR's own chance, better with a good operation.
local function experimentalKnox(patient, q)
    local K = EHR and EHR.KnoxCure
    if not K or not K.IsInfected or not K.IsInfected(patient) then return "none" end
    local base = K.GetGeneTherapyChance and K.GetGeneTherapyChance(patient) or 50
    local chance = math.max(5, math.min(95, base + (q - 0.5) * 40))
    if rand100() < chance then
        pcall(K.CureInfection, patient)
        local data = K.GetData and K.GetData(patient)
        if data then
            local immune = K.IsPatientZeroTraitEnabled and K.IsPatientZeroTraitEnabled()
            data.geneTherapySurvivor = true
            data.geneTherapyImmune = immune
            data.immunityTraitGranted = false
            if immune and K.GrantImmunityTrait then pcall(K.GrantImmunityTrait, patient, data) end
        end
        if K.ApplyGeneTherapySideEffects then pcall(K.ApplyGeneTherapySideEffects, patient) end
        return "cured"
    end
    if q < S.SUCCESS then
        -- 2026-10-12: a rejection knocks the patient down unless sandbox HomeMedic.LethalConditions
        if EHR.Lethal and EHR.Lethal.spare(patient, "Gene therapy rejection during experimental surgery") then
            HMLog("Surgery", "%s: gene therapy rejected - collapsed (illnesses cannot kill)", HMLogName(patient))
            return "rejected"
        end
        if EHR.RecordDeathCause then pcall(EHR.RecordDeathCause, patient, "Gene therapy rejection during experimental surgery") end
        call(patient, "setHealth", 0)
        return "rejected"
    end
    return "failed"
end

-- the delayed result (HM_SurgeryRecovery calls it when the time is up)
function SV.resolveKnox(patient)
    local md = patient and patient:getModData()
    local pend = md and md.HARMONIE_KnoxPending
    if type(pend) ~= "table" then return nil end
    md.HARMONIE_KnoxPending = nil
    local r = experimentalKnox(patient, tonumber(pend.q) or 0.5)
    HMLog("Surgery", "%s: experimental cure result after observation: %s", HMLogName(patient), tostring(r))
    local say = EHR and EHR.Locale and (EHR.Locale.SayAction or EHR.Locale.Say)
    if say and r ~= "none" then
        local dedicated = isServer and isServer() and not (isClient and isClient())
        local key = "UI_HomeMedic_Surg_Say_Knox_" .. tostring(r)
        pcall(say, patient, dedicated and key or S.T("Say_Knox_" .. tostring(r), ""))
    end
    if EHR and EHR.SafeTransmitModData then pcall(EHR.SafeTransmitModData, patient) end
    return r
end

local function amputate(doctor, patient, part, q, sawDamage)
    local limb = S.tocLimb(part)
    if not limb then return false end
    local ok, AH = pcall(require, "TOC/Handlers/AmputationHandler")
    if not ok or not AH then return false end
    -- the grade already costs blood: HM_AmputationBlood must not take its 50% too
    S.amputatingNow = true
    local done = pcall(function()
        local h = AH:new(doctor, patient, limb)
        -- a dirty (infected-risk) stump unless excellent with a clean bone cut
        h:execute(q < S.EXCELLENT or (tonumber(sawDamage) or 0) > 0.3)
        h:close()
    end)
    S.amputatingNow = false
    return done
end


-- the step's reported side effects, only known keys, clamped
local function cleanEffects(raw, n)
    local out = {}
    for i = 1, n do
        local e = type(raw) == "table" and raw[i] or nil
        local c = {}
        if type(e) == "table" then
            for _, key in ipairs(S.EFFECT_KEYS) do
                if e[key] ~= nil then c[key] = clamp01(e[key]) end
            end
        end
        out[i] = c
    end
    return out
end

function SV.Finish(doctor, args)
    if not doctor or type(args) ~= "table" then return end
    local key = keyOf(doctor)
    local permit = SV.permits[key]
    if not permit or permit.id ~= args.permit then
        HMLog("Surgery", "%s: finish IGNORED -- no matching permit (have %s, got %s)", HMLogName(doctor), tostring(permit and permit.id), tostring(args.permit))
        return
    end
    SV.permits[key] = nil
    if nowMs() - permit.started > S.PERMIT_MS then HMLog("Surgery", "%s: finish IGNORED -- permit expired", HMLogName(doctor)); return end
    local s = S.Surgeries[permit.sid]
    local patient = permit.patient
    local part = S.partByName(patient, permit.part)
    if s and call(patient, "isDead") then
        -- phase 7: the patient died during the operation -- the doctor's
        -- window says so (nothing else is applied to a dead character)
        HMLog("Surgery", "%s: %s on %s ended -- the patient DIED during the operation", HMLogName(doctor), tostring(permit.sid), HMLogName(patient))
        if SV.toAssistants then SV.toAssistants(permit, "AssistEnd", { state = "Fatal", xp = 0, grade = "Fatal" }) end
        if SV.busy then SV.busy(permit, false) end
        SV.reply(doctor, "Result", { permit = permit.id, sid = permit.sid, quality = 0, grade = "Fatal", changes = {},
            blood = permit.scene and math.floor(permit.scene.lossMl + 0.5) or 0, pain = 0, xp = 0, scores = {}, notes = {},
            live = permit.live == true, outcome = { state = "Fatal" } })
        return
    end
    if not s or not part then
        HMLog("Surgery", "%s: finish IGNORED -- %s", HMLogName(doctor), not s and "unknown surgery" or "body part gone")
        return
    end

    local steps = permit.steps or s.steps
    -- scores: clamp, and a step finished impossibly fast counts as failed
    local scores = {}
    local minMs = 1500 * #steps
    local tooFast = (nowMs() - permit.started) < minMs
    local played = 0
    local effects
    if permit.scene then SV.advance(permit, nowMs()) end
    if permit.evented then
        -- Surgery 2.0: the server already checked every step as it ended
        -- (order, time, supplies); the client's final list is not used
        tooFast = false
        effects = {}
        for n = 1, #steps do
            scores[n] = permit.scores[n] or 0
            effects[n] = permit.effects[n] or {}
            if permit.scores[n] ~= nil then played = played + 1 end
        end
    else
        for n = 1, #steps do
            scores[n] = tooFast and 0 or clamp01(args.scores and args.scores[n])
            if args.scores and args.scores[n] ~= nil then played = played + 1 end
        end
        effects = cleanEffects(args.effects, #steps)
    end
    local aborted = args.aborted == true
    if tooFast then HMLog("Surgery", "%s: steps finished impossibly fast -- all scored 0", HMLogName(doctor)); played = #steps end
    local q = S.quality(permit.sid, scores, permit.toolQ, steps)
    -- phase 7 (sandbox SurgeryOutcome2, default on): five axes from the
    -- live scene instead of the average of the step scores
    local outcome
    if permit.scene and S.Live.outcome and S.Live.opt("SurgeryOutcome2", true) ~= false then
        outcome = S.Live.outcome(permit.scene, permit.sid, steps, scores, effects)
        HMLog("Surgery", "%s: outcome axes effect %.2f stability %.2f tissue %.2f asepsis %.2f wound %.2f -> %.2f (old average %.2f), critical %s",
            HMLogName(doctor), outcome.axes.effect, outcome.axes.stability, outcome.axes.tissue, outcome.axes.asepsis, outcome.axes.wound,
            outcome.q, q, outcome.critOk and "all met" or "NOT all met")
        q = outcome.q * math.max(0, math.min(1, permit.toolQ or 1))
    end
    -- a serious complication can happen to anyone; far more often below
    -- the recommended level (S.complicationChance)
    local complication = false
    -- phase 6: a thorough patient assessment (P16) catches some of it early
    local assessed = permit.scene and tonumber(permit.scene.assessed) or 0
    -- phase 8: a theatre lowers it, a field raises it (x 1.3 .. 0.7)
    local envK = (1.3 - 0.6 * (tonumber(permit.envScore) or 50) / 100)
        * math.max(0, tonumber(S.Live.opt("SurgeryComplicationMultiplier", 1.0)) or 1)
        -- 1.3.21 mastery: First Aid above 5 makes it rarer
        * (1 - (S.masteryCalm and S.masteryCalm(tonumber(permit.mastery) or 0) or 0))
    if not aborted and played > 0 and rand100() < S.complicationChance(permit.gap or 0) * (1 - 0.3 * assessed) * envK then
        complication = true
        q = math.max(0, q - S.COMPLICATION_COST)
        HMLog("Surgery", "%s: COMPLICATION during %s (gap %s) -- quality -%.2f", HMLogName(doctor), tostring(permit.sid), tostring(permit.gap), S.COMPLICATION_COST)
    end
    if aborted then q = math.min(q, S.SUCCESS - 0.01) end
    local function stepScore(pid)
        for n, p in ipairs(steps) do if p == pid then return scores[n] end end
        return nil
    end
    local function stepEffect(pid, k)
        for n, p in ipairs(steps) do if p == pid then return effects[n][k] end end
        return nil
    end
    -- the worst / summed value of one effect over all steps
    local function worst(k)
        local m
        for n = 1, #steps do local v = effects[n][k]; if v and (not m or v > m) then m = v end end
        return m
    end
    local function total(k)
        local t = 0
        for n = 1, #steps do t = t + (effects[n][k] or 0) end
        return math.min(1, t)
    end
    local tissue = total("tissue")
    local bleed = stepEffect("P02", "bleed") or worst("bleed") or (1 - (stepScore("P02") or 0.5))
    -- slower treatment when the job was left half done (pus, fluid, organ
    -- damage, a poor dialysis): up to x1.8
    local slow = 1 + 0.6 * (worst("residual") or 0) + 0.5 * (worst("organ") or 0)
    if stepScore("P11") then slow = slow + 0.5 * (1 - stepScore("P11")) end
    slow = math.min(1.8, slow)
    local notes = {}

    -- 1. what it treats
    local changes = {}
    local amputated = false
    if q >= S.SUCCESS then
        local md = patient:getModData()
        md.HARMONIE_Surgery = md.HARMONIE_Surgery or { cool = {} }
        md.HARMONIE_Surgery.cool = md.HARMONIE_Surgery.cool or {}
        local factor = (q >= S.EXCELLENT and S.EXCELLENT_TREAT or 1) * slow
        local inds = S.indications(patient, part, permit.sid)
        -- HTS 1.3.12: say why an operation that went well changed nothing
        if #inds == 0 then
            HMLog("Surgery", "%s: %s went well but %s's %s has nothing it treats any more", HMLogName(doctor), tostring(permit.sid), HMLogName(patient), tostring(permit.part))
        end
        for _, ind in ipairs(inds) do
            if ind.cool or ind.undiagnosed then
                HMLog("Surgery", "%s: %s on %s NOT treated -- %s", HMLogName(patient), tostring(ind.id), tostring(permit.part),
                    ind.cool and string.format("operated on in the last %d game h (%.1f h left)", S.COOLDOWN_HOURS, tonumber(ind.cool) or 0) or "not diagnosed on the server")
            end
            if not ind.cool and not ind.undiagnosed then
                local t = s.targets[ind.id] or {}
                local change
                if ind.id == "wound_infection" then
                    -- dead tissue left behind keeps the infection going
                    if (stepEffect("P04", "residual") or 0) >= 0.5 then change = "failed"
                    else clearWoundInfection(patient, part); change = "cleared" end
                elseif ind.id == "foreign_body" then
                    -- only what really came out (P06) -- phases 4-5: EVERY
                    -- object (3 in the wound, 2 out = one still inside)
                    if (stepEffect("P06", "residual") or 0) >= 0.01 then change = "failed"
                    else removeForeignBodies(part); change = "removed" end
                elseif ind.id == "knox" then
                    -- owner's doc 6.10: the result of the experimental cure is not
                    -- known at once (sandbox SurgeryKnoxObservation, 6 game h)
                    if S.Live.opt("SurgeryKnoxObservation", true) ~= false then
                        patient:getModData().HARMONIE_KnoxPending = { q = q, at = hours() + 6 }
                        HMLog("Surgery", "%s: experimental cure given -- result in 6 game h (quality %.2f)", HMLogName(patient), q)
                        change = "observing"
                    else
                        change = experimentalKnox(patient, q)
                    end
                elseif ind.id == "knox_bite" or ind.id == "necrosis" then
                    if not amputated then amputated = amputate(doctor, patient, part, q, stepEffect("P07", "tissue")) end
                    change = amputated and "amputated" or "failed"
                elseif t.cure then
                    -- an illness that heals by itself (concussion): the operation
                    -- ends it now -- unless the clot stayed or the brain was hurt
                    local Dz = EHR and EHR.Disease
                    if (worst("residual") or 0) >= 0.5 or (worst("neuro") or 0) >= 0.5 then change = "failed"
                    elseif Dz and Dz.Cure and pcall(Dz.Cure, patient, ind.id) then change = "cured" else change = "failed" end
                elseif t.treat then
                    -- parasites left in the muscle (P06) are not treated
                    if permit.sid == "parasite_extraction" and (stepEffect("P06", "residual") or 0) >= 0.5 then
                        change = "failed"
                    else
                        local h = math.floor(t.treat * factor + 0.5)
                        if S.Rules.treat(patient, ind.id, h, permit.sid) then
                            changes[#changes + 1] = { id = ind.id, kind = "treat", hours = h }
                            md.HARMONIE_Surgery.cool[S.coolKey(ind.id, part)] = hours()
                            HMLog("Surgery", "%s: %s now TREATING for %d game h (EHR treatment written)", HMLogName(patient), tostring(ind.id), h)
                        else
                            HMLog("Surgery", "%s: %s could NOT be put on treatment (EHR medication data missing)", HMLogName(patient), tostring(ind.id))
                        end
                    end
                end
                if change then
                    changes[#changes + 1] = { id = ind.id, kind = change }
                    md.HARMONIE_Surgery.cool[S.coolKey(ind.id, part)] = hours()
                end
            end
        end
        if slow > 1.05 then notes[#notes + 1] = { k = "Slow", a = math.floor((slow - 1) * 100 + 0.5) } end
    end

    -- 2. what it costs: blood by grade (S.GRADES: -10% excellent ... -50%
    -- failed, of full volume), in proportion to how far it got
    local progress = #steps > 0 and played / #steps or 1
    local gradeId, lossShare = S.gradeOf(q)
    local blood = 0
    -- the transfusion given during the operation
    local transfusion
    local B = EHR and EHR.Blood
    if permit.transfusion and B and B.ModifyBloodVolume then
        local bd = patient:getModData().EHR_Blood
        if permit.transfusion.kind == "blood" then
            local amt = tonumber(B.TRANSFUSION_AMOUNT) or 450
            pcall(B.ModifyBloodVolume, patient, amt)
            if bd then bd.transfusedBlood = (bd.transfusedBlood or 0) + amt end
            transfusion = { kind = "blood", amount = amt, ok = permit.transfusion.compatible == true, donor = permit.transfusion.donor }
            if not permit.transfusion.compatible then
                -- wrong blood type: acute haemolytic transfusion reaction
                local Dz = EHR and EHR.Disease
                local dd = Dz and Dz.GetDiseaseData and Dz.GetDiseaseData(patient)
                if Dz and Dz.Contract and not (dd and dd.active and dd.active.ahtr) then pcall(Dz.Contract, patient, "ahtr") end
            end
        else
            local amt = tonumber(B.SALINE_AMOUNT) or 500
            pcall(B.ModifyBloodVolume, patient, amt)
            if bd then bd.transfusedSaline = (bd.transfusedSaline or 0) + amt end
            transfusion = { kind = "saline", amount = amt }
        end
    end
    local bdc = patient:getModData().EHR_Blood
    local maxV = type(bdc) == "table" and tonumber(bdc.maxVolume) or nil
    local curV = type(bdc) == "table" and tonumber(bdc.currentVolume) or nil
    local bloodAfter
    if permit.live and permit.scene then
        -- Surgery 2.0: the blood went while operating; give EHR the rest
        SV.applyBlood(permit, true)
        blood = math.floor(permit.scene.lossMl + 0.5)
        local nowV = type(bdc) == "table" and tonumber(bdc.currentVolume) or nil
        if nowV and maxV and maxV > 0 then bloodAfter = nowV / maxV end
        HMLog("Surgery", "%s: blood lost during the operation %d mL (taken %d), now %.0f%%, %d emergency hemostasis", HMLogName(patient),
            blood, math.floor(permit.appliedTotal or 0), (bloodAfter or 0) * 100, permit.scene.emergencies or 0)
    elseif B and B.ModifyBloodVolume and maxV and curV and maxV > 0 then
        local loss = math.floor(lossShare * maxV * progress + 0.5)
        -- 0.33.4 (owner, choice "ข"): an amputation never leaves less than
        -- 10% of full blood (HM_AmputationBlood.MIN_LEFT), same as a saw cut
        if amputated then
            local minLeft = (HM_AmputationBlood and tonumber(HM_AmputationBlood.MIN_LEFT)) or 0.10
            local keep = math.floor(minLeft * maxV + 0.5)
            if curV - loss < keep then
                local was = loss
                loss = math.max(0, math.floor(curV - keep))
                HMLog("Surgery", "%s: amputation at %.0f%% blood -- loss %d mL cut to %d mL so %d%% stays", HMLogName(patient),
                    curV / maxV * 100, was, loss, math.floor(minLeft * 100 + 0.5))
            end
        end
        if loss > 0 then pcall(B.ModifyBloodVolume, patient, -loss) end
        blood = loss
        local nowV = tonumber(bdc.currentVolume) or (curV - loss)
        bloodAfter = nowV / maxV
        HMLog("Surgery", "%s: blood %.0f%% -> %.0f%% (grade %s -%d%%, progress %.2f)", HMLogName(patient),
            curV / maxV * 100, bloodAfter * 100, tostring(gradeId), math.floor(lossShare * 100 + 0.5), progress)
    end
    -- pain: the operation, plus tissue hurt, a craniotomy that slipped, tight stitches
    local pain = s.pain * (1 - 0.8 * (permit.anesthesia or 0)) + 25 * tissue + 30 * (worst("neuro") or 0) + 10 * (worst("tension") or 0)
    pain = math.floor(math.min(100, pain) + 0.5)
    call(part, "setAdditionalPain", math.min(100, (tonumber(call(part, "getAdditionalPain")) or 0) + pain))
    if (worst("neuro") or 0) >= 0.3 then notes[#notes + 1] = { k = "Neuro", a = math.floor((worst("neuro") or 0) * 100 + 0.5) } end
    if (worst("misplace") or 0) >= 0.5 then notes[#notes + 1] = { k = "Misplaced", a = 0 } end

    -- 3. the incision (only operations that open the skin; TOC dresses an amputation stump itself)
    local suture = stepScore("P08") or 0
    local gapE = stepEffect("P08", "gap") or 0
    -- Surgery 2.0: a step counts as done only when it was really played
    -- (the session's list has every step of the workflow, played or not)
    local function didStep(pid)
        for n, p in ipairs(steps) do
            if p == pid then
                if permit.evented then return permit.scores[n] ~= nil end
                return true
            end
        end
        return false
    end
    local sc2 = permit.scene
    -- only when the wound is really open (an operation stopped before the
    -- incision leaves no wound and uses no dressing)
    local opened = (not sc2) or sc2.open == true
    if not opened and didStep("P01") then
        HMLog("Surgery", "%s: stopped before the incision -- no wound made, dressing kept", HMLogName(doctor))
    end
    local cut = not amputated and didStep("P01") and opened
    if cut then
        call(part, "setCut", true)
        -- damaged tissue and a gaping closure heal slower
        call(part, "setCutTime", math.max(tonumber(call(part, "getCutTime")) or 0, 8 + 14 * (1 - suture) + 10 * tissue + 6 * gapE))
        if suture >= 0.5 and not aborted then
            call(part, "setStitched", true)
            call(part, "setStitchTime", 0)
            call(part, "setBleeding", gapE >= 0.6)
            if gapE >= 0.6 then call(part, "setBleedingTime", 1 + 3 * gapE) end
        else
            call(part, "setBleeding", true)
            call(part, "setBleedingTime", math.max(tonumber(call(part, "getBleedingTime")) or 0, 2 + 6 * bleed))
        end
    elseif didStep("P10") and (worst("misplace") or 0) >= 0.5 then
        -- a misplaced line: a bruise that bleeds a little and hurts
        call(part, "setScratched", true, true)
    end
    -- the dressing: on the wound this operation made, or (phase 6) on the
    -- open wound it treated when the dressing step P21 was played
    local dressQ = didStep("P21") and (stepScore("P21") or 0) or nil
    if not amputated and opened and (cut or dressQ) then
        local dressOk = permit.dressingType ~= nil
        local pd = permit.pending and permit.pending.dressing
        if pd then
            -- Surgery 2.0: the dressing is used now, when the wound is dressed
            permit.pending.dressing = nil
            if pd.item and (call(pd.item, "getContainer") or call(pd.item, "getWorldItem")) then
                SV.consumeMastery(permit, pd.item, "dressing")
            else
                dressOk = false
                HMLog("Surgery", "%s: the dressing is GONE -- the wound is left undressed", HMLogName(doctor))
            end
        end
        if dressOk then
            local power = (permit.dressingPower or 2) * (dressQ and (0.5 + 0.5 * dressQ) or 1)
            pcall(part.setBandaged, part, true, power, permit.dressingAlcohol == true, permit.dressingType)
        end
    end

    -- 4. surgical-site infection: asepsis, dirt left (P03), dead tissue left
    -- (P04), tissue hurt; a needle is not an incision but is not risk-free
    local clean = stepScore("P03")
    local dirt = stepEffect("P03", "dirt") or (clean and (1 - clean)) or 0.5
    local contamination = math.min(1, dirt + 0.5 * (stepEffect("P04", "residual") or 0) + 0.3 * tissue)
    local ssi = (1 - (permit.asepsis or 0)) * contamination * 60 + (aborted and 15 or 0)
    if not didStep("P01") then ssi = ssi * 0.5 + 10 * (worst("misplace") or 0) end
    -- phase 6: a good dressing (P21) protects, a gauze left inside (P24) does not
    if dressQ then ssi = ssi * (1 - 0.4 * dressQ) end
    if sc2 and sc2.retained then
        ssi = ssi + 25
        notes[#notes + 1] = { k = "Retained", a = 0 }
        HMLog("Surgery", "%s: an item was left in the wound (instrument count closed anyway)", HMLogName(patient))
    end
    local infected = false
    local D = EHR and EHR.Disease
    local data = D and D.GetDiseaseData and D.GetDiseaseData(patient)
    if rand100() < ssi and D and D.Contract and not (data and data.active and data.active.cellulitis) then
        pcall(D.Contract, patient, "cellulitis")
        infected = true
    end

    -- 4b. aspiration: operated on a full stomach
    local aspirated = false
    if (permit.aspiration or 0) > 0 and rand100() < permit.aspiration then
        aspirated = true
        if D and D.Contract and not (data and data.active and data.active.pneumonia) then pcall(D.Contract, patient, "pneumonia") end
        local stats = call(patient, "getStats")
        if stats and CharacterStat and CharacterStat.SICKNESS then
            pcall(function() stats:set(CharacterStat.SICKNESS, math.min(1, (stats:get(CharacterStat.SICKNESS) or 0) + 0.25)) end)
        end
    end

    -- 5. experience
    local xp = math.floor(10 + 35 * q + 0.5)
    HMLog("Surgery", "%s: First Aid XP %d for the operation (quality %.2f, before the sandbox multiplier)", HMLogName(doctor), xp, q)
    if EHR and EHR.SkillXP and EHR.SkillXP.AwardXP then pcall(EHR.SkillXP.AwardXP, doctor, xp, "surgery", nil)
    elseif Perks and Perks.Doctor then
        local xpObj = call(doctor, "getXp")
        if xpObj then pcall(xpObj.AddXP, xpObj, Perks.Doctor, xp) end
    end

    -- 6. sync
    if syncBodyPart then HMLogErr("Surgery", "syncBodyPart", pcall(syncBodyPart, part, 0xFFFFFFFFFFF)) end
    local bd = call(patient, "getBodyDamage")
    if bd and bd.DamageUpdate then HMLogErr("Surgery", "DamageUpdate", pcall(bd.DamageUpdate, bd)) end
    if EHR and EHR.SafeTransmitModData then HMLogErr("Surgery", "SafeTransmitModData", pcall(EHR.SafeTransmitModData, patient)) end

    local grade = aborted and "Aborted" or gradeId
    -- phase 7: the result state (Successful / Partial / Incomplete /
    -- AbortedStable / AbortedUnstable / CriticalComplication)
    local state = S.Live.resultState(outcome, q, S.SUCCESS, aborted, complication, false)
    if outcome then outcome.state = state end
    -- phase 7: post-operative recovery for a wound that was opened
    local postop
    if HM_SurgeryRecovery and HM_SurgeryRecovery.start and permit.scene and permit.scene.open then
        postop = HM_SurgeryRecovery.start(patient, {
            sid = permit.sid, part = permit.part, tier = s.tier, state = state,
            recoveryQ = permit.scene.recoveryQ, tissue = permit.scene.tissue,
            tension = worst("tension") or 0, gap = gapE, retained = permit.scene.retained == true,
            neuro = worst("neuro") or 0, drain = didStep("P09"), progress = progress })
    end
    if EHR and EHR.Locale and EHR.Locale.Say then
        pcall(EHR.Locale.Say, patient, S.T("Say_" .. grade, ""))
    end
    HMLog("Surgery", "%s finished %s on %s: %s (quality %.2f, %d changes, amputated %s, complication %s, tissue %.2f, ssi %.0f%%)", HMLogName(doctor), tostring(permit.sid), HMLogName(patient),
        grade, tonumber(q) or -1, #changes, tostring(amputated), tostring(complication), tissue, ssi)
    -- phase 9: the assistants are told, and earn First Aid XP by the work
    -- they really did (nothing for only standing there)
    if permit.assistants then
        for _, a in pairs(permit.assistants) do
            local axp = math.min(25, math.floor((a.work or 0) * 2 * (0.5 + q) + 0.5))
            if axp > 0 and EHR and EHR.SkillXP and EHR.SkillXP.AwardXP then pcall(EHR.SkillXP.AwardXP, a.player, axp, "surgery_assist", nil) end
            HMLog("Surgery", "%s: assisted %s -- work %d, First Aid XP %d", HMLogName(a.player), tostring(permit.sid), a.work or 0, axp)
            if sendServerCommand then sendServerCommand(a.player, SV.MODULE, "AssistEnd", { state = state, xp = axp, grade = grade }) end
        end
    end
    SV.busy(permit, false)
    SV.reply(doctor, "Result", { permit = permit.id, sid = permit.sid, quality = q, grade = grade,
        changes = changes, blood = blood, bloodAfter = bloodAfter, pain = pain, infected = infected, aspirated = aspirated,
        transfusion = transfusion, xp = xp, scores = scores, complication = complication, notes = notes,
        live = permit.live == true, emergencies = permit.scene and permit.scene.emergencies or 0,
        outcome = outcome and { state = outcome.state, axes = outcome.axes, critical = outcome.critical } or { state = state },
        postop = postop })
end

function SV.Abort(doctor, args)
    -- the client closed the window before finishing: treat as an aborted finish
    args = type(args) == "table" and args or {}
    args.aborted = true
    SV.Finish(doctor, args)
end

-- ------------------------------------------------------------ assistants (Surgery 2.0 phase 9)
-- Another player beside the table can help: hold the patient (less
-- movement), suction (clearer field) or stop bleeding on their own screen
-- (the surgeon goes on with the step). Real division of work -- nothing is
-- added just for standing there. MP only; the server checks every request.
SV.MAX_ASSIST = 2
SV.ASSIST_RANGE = 3
SV.ASSIST_GAP_MS = 300
SV.HOLD_MS = 5000
SV.SUCTION_MS = 3000
SV.BUSY_RANGE = 15

local function onlineId(p) return call(p, "getOnlineID") end
local function nearbyPlayers(center, range)
    local out = {}
    local online = getOnlinePlayers and getOnlinePlayers()
    if not online then return out end
    for i = 0, online:size() - 1 do
        local p = online:get(i)
        if p and S.distance(center, p) <= range then out[#out + 1] = p end
    end
    return out
end

-- tell the players around that this surgeon is (no longer) operating
function SV.busy(permit, on)
    if not (isServer and isServer()) or not sendServerCommand then return end
    local id = onlineId(permit.doctor)
    for _, p in ipairs(nearbyPlayers(permit.doctor, SV.BUSY_RANGE)) do
        if p ~= permit.doctor then
            sendServerCommand(p, SV.MODULE, "OpBusy", { doctor = id, sid = permit.sid, on = on == true,
                name = call(permit.doctor, "getDisplayName") or keyOf(permit.doctor) })
        end
    end
end

-- the permit of the operation a surgeon (by online id) is running
local function permitOfDoctor(id)
    for _, p in pairs(SV.permits) do
        if p.scene and onlineId(p.doctor) == tonumber(id) then return p end
    end
    return nil
end

local function assistantsOf(permit)
    local n = 0
    for _ in pairs(permit.assistants or {}) do n = n + 1 end
    return n
end

function SV.toAssistants(permit, command, args)
    if not permit.assistants or not sendServerCommand then return end
    for _, a in pairs(permit.assistants) do
        if a.player then sendServerCommand(a.player, SV.MODULE, command, args) end
    end
end

-- "JoinAssist" {doctor = online id}
function SV.JoinAssist(player, args)
    if type(args) ~= "table" then return end
    local deny = function(why)
        HMLog("Surgery", "%s: assist REFUSED (%s)", HMLogName(player), why)
        if sendServerCommand then sendServerCommand(player, SV.MODULE, "AssistDenied", { reason = why }) end
    end
    if S.Live.opt("SurgeryAssistants", true) == false then return deny("Disabled") end
    local permit = permitOfDoctor(args.doctor)
    if not permit then return deny("NoOperation") end
    if player == permit.doctor or player == permit.patient then return deny("Self") end
    if S.distance(player, permit.patient) > SV.ASSIST_RANGE then return deny("TooFar") end
    permit.assistants = permit.assistants or {}
    local key = keyOf(player)
    if not permit.assistants[key] and assistantsOf(permit) >= SV.MAX_ASSIST then return deny("Full") end
    permit.assistants[key] = permit.assistants[key] or { player = player, at = 0, joined = nowMs(), work = 0 }
    HMLog("Surgery", "%s joins %s's %s as assistant (%d now)", HMLogName(player), HMLogName(permit.doctor), tostring(permit.sid), assistantsOf(permit))
    if sendServerCommand then
        sendServerCommand(player, SV.MODULE, "AssistBegin", { permit = permit.id, sid = permit.sid, doctor = args.doctor,
            scene = S.Live.snapshot(permit.scene), emergency = S.Live.emergencySwitch() })
    end
    SV.reply(permit.doctor, "AssistJoined", { name = call(player, "getDisplayName") or key, count = assistantsOf(permit) })
end

function SV.LeaveAssist(player, args)
    local permit = type(args) == "table" and permitOfDoctor(args.doctor) or nil
    if permit and permit.assistants and permit.assistants[keyOf(player)] then
        permit.assistants[keyOf(player)] = nil
        HMLog("Surgery", "%s left the surgery as assistant", HMLogName(player))
        SV.reply(permit.doctor, "AssistJoined", { name = call(player, "getDisplayName") or keyOf(player), count = assistantsOf(permit), left = true })
    end
end

-- "AssistAct" {doctor, kind = hold | suction | emStart | emEnd, score}
function SV.AssistAct(player, args)
    if type(args) ~= "table" then return end
    local permit = permitOfDoctor(args.doctor)
    local a = permit and permit.assistants and permit.assistants[keyOf(player)]
    if not a then return end
    local t = nowMs()
    if t - (a.at or 0) < SV.ASSIST_GAP_MS then return end
    a.at = t
    if S.distance(player, permit.patient) > SV.ASSIST_RANGE + 0.5 then
        HMLog("Surgery", "%s: assist action refused -- walked away", HMLogName(player))
        return
    end
    SV.advance(permit, t)
    local sc = permit.scene
    local kind = tostring(args.kind)
    if kind == "hold" then
        permit.holdUntil = t + SV.HOLD_MS
        a.work = a.work + 1
    elseif kind == "suction" then
        if t - (a.suctionAt or 0) >= SV.SUCTION_MS then
            a.suctionAt = t
            sc.visibility = math.min(1, sc.visibility + 0.15)
            a.work = a.work + 1
        end
    elseif kind == "emStart" then
        if not S.Live.emergencySwitch() or a.em then return end
        a.em = t
        -- 1.3.19: which complication (nil = bleeding)
        local ek = args.ek
        a.emKind = (ek == "stab" or ek == "waking" or ek == "iv" or ek == "suction") and ek or "bleed"
    elseif kind == "emEnd" then
        if not a.em then return end
        local q = clamp01(args.score)
        if t - a.em < SV.MIN_STEP_MS then q = 0 end
        a.em = nil
        local ek = a.emKind or "bleed"
        a.emKind = nil
        if ek == "stab" then
            S.Live.onStabilize(sc, q, t)
            a.work = a.work + 3
            HMLog("Surgery", "%s (assistant) stabilised the patient %.2f", HMLogName(player), q)
        elseif ek == "waking" or ek == "iv" or ek == "suction" then
            local fluid = ek == "iv" and SV.takeFluid({ doctor = player }) or nil
            if ek == "iv" and not fluid then fluid = SV.takeFluid(permit) end
            local word = S.Live.onComplication(sc, ek, q, fluid ~= nil)
            a.work = a.work + 3
            HMLog("Surgery", "%s (assistant) handled %s %.2f: %s%s", HMLogName(player), ek, q, word, fluid and (" -- hung " .. fluid) or "")
        else
            local stopped = S.Live.onEmergency(sc, q)
            a.work = a.work + 3
            HMLog("Surgery", "%s (assistant) stopped bleeding %.2f -- %d bleeder(s) stopped", HMLogName(player), q, stopped)
        end
    else
        return
    end
    sc.held = (permit.holdUntil or 0) > t
    local snap = S.Live.snapshot(sc)
    SV.toAssistants(permit, "State", { permit = permit.id, scene = snap })
    SV.reply(permit.doctor, "State", { permit = permit.id, seq = permit.seq, scene = snap })
end

local function onClientCommand(module, command, player, args)
    if module ~= SV.MODULE then return end
    if command == "Begin" then
        if type(args) == "table" then args.fromClient = true end
        SV.Begin(player, args)
    elseif command == "ConsentReply" then SV.ConsentReply(player, args)
    elseif command == "Act" then SV.Act(player, args)
    elseif command == "JoinAssist" then SV.JoinAssist(player, args)
    elseif command == "LeaveAssist" then SV.LeaveAssist(player, args)
    elseif command == "AssistAct" then SV.AssistAct(player, args)
    elseif command == "Finish" then SV.Finish(player, args)
    elseif command == "Abort" then HMLog("Surgery", "%s closed the surgery window -- aborted", HMLogName(player)); SV.Abort(player, args)
    else HMLog("Surgery", "%s sent unknown command %s", HMLogName(player), tostring(command)) end
end

if Events and Events.OnClientCommand and not SV.registered then
    SV.registered = true
    Events.OnClientCommand.Add(onClientCommand)
end
