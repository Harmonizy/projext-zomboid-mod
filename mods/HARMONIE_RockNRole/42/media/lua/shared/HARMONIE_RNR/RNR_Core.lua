--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the rules (shared)
--
-- Owner 2026-12-24: "a skill stops at the vanilla XP threshold and only goes
-- up when the player presses the button in the skill tree window; full XP is
-- condition 1, more conditions may come; profession abilities are pressed
-- open too, with conditions; extra XP is kept; Strength and Fitness are held
-- as well (start at 5) and stand left and right of the tree; levels from
-- traits and the profession count; old characters start again."
--
-- How a level is held (B42.20 IsoGameCharacter.XP.AddXP, decompiled): the
-- game levels a skill only on the AddXP call that CROSSES the threshold.
-- With the XP already at or above it, nothing happens any more -- XP simply
-- goes on growing (up to the total of level 10). So:
--   * a level we have not approved is put back AFTER that call (AddXP event
--     or next tick) with setPerkLevelDebug, which fires no event;
--   * NEVER put it back inside the LevelPerk event: the game's loop reads the
--     level again and would never end (the game hangs).
--
-- This file only has pure rules: who may level, what is ready, what an
-- ability asks for. RNR_Server.lua decides, the client files draw.
--============================================================================

HARMONIE_RNR = HARMONIE_RNR or {}
local K = HARMONIE_RNR
K.VERSION = "1.18.1"
K.NET = "HARMONIE_RNR"
K.SV = "HARMONIE_RNR"
K.MAX = 10
K.SLOTS = 4          -- slots for abilities that are pressed

-- ------------------------------------------------------------------ log
local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function K.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    if not ok then msg = tostring(fmt) end
    print("[HARMONIE_RNR][" .. tostring(tag) .. "][" .. side() .. "] " .. tostring(msg))
end
K.onceSeen = K.onceSeen or {}
function K.logOnce(key, tag, fmt, ...)
    if K.onceSeen[key] then return end
    K.onceSeen[key] = true
    K.log(tag, fmt, ...)
end

-- ------------------------------------------------------------------ helpers
function K.call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local call = K.call
-- texts: "{pc}" stands for the percent sign (the game formats translations,
-- a bare percent in the file breaks them)
function K.T(key, a, b, c, d)
    local ok, s
    if d ~= nil then ok, s = pcall(getText, key, a, b, c, d)
    elseif c ~= nil then ok, s = pcall(getText, key, a, b, c)
    elseif b ~= nil then ok, s = pcall(getText, key, a, b)
    elseif a ~= nil then ok, s = pcall(getText, key, a)
    else ok, s = pcall(getText, key) end
    if not ok or not s then return tostring(key) end
    s = tostring(s)
    if s:find("{pc}", 1, true) then s = s:gsub("{pc}", "%%") end
    return s
end
function K.nowMs() return getTimestampMs and getTimestampMs() or 0 end
function K.worldHours()
    local gt = getGameTime and getGameTime()
    return tonumber(call(gt, "getWorldAgeHours")) or 0
end
-- where the world lives: single player here, MP the server
function K.authority() return not (isClient and isClient()) end
function K.mp() return (isClient and isClient()) or (isServer and isServer()) end
-- (an animal is a kind of IsoPlayer inside the game)
function K.isPlayer(p) return p ~= nil and instanceof ~= nil and instanceof(p, "IsoPlayer") and not instanceof(p, "IsoAnimal") end
function K.nameOf(p)
    local n = call(p, "getUsername")
    return n and tostring(n) ~= "" and tostring(n) or "player"
end
function K.isAdmin(p)
    if not p then return false end
    -- the beta test: the test tools are for everyone (called later, K.on stands below)
    if K.on("BetaTest") then return true end
    if isDebugEnabled then
        local ok, d = pcall(isDebugEnabled)
        if ok and d then return true end
    end
    local ok, a = pcall(function() return p:isAccessLevel("admin") end)
    if ok and a then return true end
    local ok2, lvl = pcall(function() return p:getAccessLevel() end)
    lvl = ok2 and lvl and tostring(lvl):lower() or "none"
    if lvl == "admin" or lvl == "moderator" or lvl == "overseer" then return true end
    local role = call(p, "getRole")
    local rname = role and (call(role, "getName") or tostring(role)) or nil
    if rname and tostring(rname):lower() == "admin" then return true end
    if not (isServer and isServer()) and isAdmin then
        local ok3, me = pcall(isAdmin)
        if ok3 and me == true then return true end
    end
    return false
end
function K.copy(t, depth)
    depth = depth or 0
    if type(t) ~= "table" or depth > 6 then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = K.copy(v, depth + 1) end
    return o
end
function K.countOf(t)
    local n = 0
    for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
    return n
end

-- ------------------------------------------------------------------ sandbox (keep in step with sandbox-options.txt)
K.svDefaults = {
    Enabled = true, LockPassive = true, KeepExtraXP = true, ResetOldCharacters = true,
    AbilityInOrder = false, ReadyNotice = true, AbilityEffects = true, CooldownPercent = 100,
    UseCaps = false, CapEndurance = 40, CapWorkTime = 40, CapDamage = 40, CapYield = 30,
    CapAttackSpeed = 20, CapMoveSpeed = 15, CapWear = 40, UltimateAboveCaps = true,
    APSystem = true, APFirst = 100, APStep = 10, APStepLate = 30, APMost = 500, APRefund = 50,
    APAbility1 = 100, APAbility2 = 200, APAbility3 = 400, APAbility4 = 800, APAbility5 = 2000,
    PassiveAP = true, LifestyleWheel = true,
    ExchangeOn = true, ExchangeMoney = 10, ExchangeAP = 1, ExchangeDay = 0, BetaTest = false, BetaAP = 100,
    PlayLog = true, PlayStats = true,
    StrongAbilities = true, InsightXP = 20, ExtraNeeds = true, CastPercent = 100, AbilitySounds = true, SkillsHeard = true,
}
-- the play log and the counters (RNR_Log.lua puts the real ones here)
function K.ev() end
function K.tally() end
function K.used() end
-- what an admin changed on the abilities (RNR_Tune.lua)
K.tune = { v = 0, off = {}, cd = {}, dur = {}, ap = {}, num = {} }
function K.abOff(abId) return K.tune.off[abId] == true end
function K.on(name)
    local t = SandboxVars and SandboxVars[K.SV]
    local v = t and t[name]
    if v == nil then v = K.svDefaults[name] end
    return v == true
end
function K.num(name)
    local t = SandboxVars and SandboxVars[K.SV]
    return tonumber(t and t[name]) or K.svDefaults[name]
end

-- ------------------------------------------------------------------ the most our own bonuses give together
-- what = Endurance | WorkTime | Damage | Yield | AttackSpeed | MoveSpeed | Wear. everyday = the sum of what is always
-- on or pressed often, ult = the sum of ultimates that run now (both as shares, 0.4 =
-- 40 percent). Only bonuses of this mod are counted; the game's traits stay as they are.
-- The limits are off unless the sandbox option UseCaps is on. Without them what is
-- saved (endurance, time, wear) still stops at 90 percent: nothing may cost 0 or less.
local SAVES = { Endurance = true, WorkTime = true, Wear = true }
function K.cap(what)
    if not K.on("UseCaps") then return SAVES[what] and 0.9 or 100 end
    return math.max(0, K.num("Cap" .. what)) / 100
end
function K.capped(what, everyday, ult)
    local cap = K.cap(what)
    if not K.on("UseCaps") then return math.min(cap, everyday + (ult or 0)) end
    if K.on("UltimateAboveCaps") then return math.min(cap, everyday) + (ult or 0) end
    return math.min(cap, everyday + (ult or 0))
end

-- ------------------------------------------------------------------ skills
-- K.ORDER (33 wheel skills, clockwise from the top), K.PROFS and K.ABILITY
-- come from RNR_Data.lua (generated by tools/build_rnr.py). K.PROFS 1 - 33 are
-- the wheel; the professions of a circle (K.CIRCLE_PROFS) come after them.
K.PASSIVE = { "Strength", "Fitness" }
K.isPassive = { Strength = true, Fitness = true }
-- 1.18.0: an ability that became a part of another one: whoever has the second has the first.
-- K.ABILITY["the first"] answers with the second; its own FX.DEF, hits and numbers stay as they are.
K.MERGED = {
    ["lumberjack.efficient_chop"] = "lumberjack.wood_sense",
    ["furniture_maker.careful_removal"] = "furniture_maker.appraisal",
    ["hunter.clean_kill"] = "hunter.vital_spot",
    ["tracker.sharp_tracker"] = "tracker.footprint_reading",
    ["trapmaker.knot_mastery"] = "trapmaker.trap_inspection",
    ["leatherworker.careful_skinning"] = "leatherworker.leather_grading",
    ["livestock_producer.swift_butchering"] = "livestock_producer.meat_estimation",
    ["rancher.efficient_feeding"] = "rancher.farm_management",
    ["garden_chef.zero_waste"] = "garden_chef.nutrition_insight",
    ["seafood_chef.swift_prep"] = "seafood_chef.freshness_check",
    ["spearfisher.patient_fisher"] = "spearfisher.water_reading",
    ["toolmaker.modification"] = "toolmaker.tool_inspection",
    ["stone_knapper.stone_seeker"] = "stone_knapper.stone_identification",
    ["traditional_healer.herb_keeping"] = "traditional_healer.herbal_knowledge",
    ["bladesmith.edge_retention"] = "bladesmith.edge_inspection",
    ["weaponsmith.efficient_repair"] = "weaponsmith.damage_analysis",
    ["metalsmith.heat_control"] = "metalsmith.metal_identification",
    ["bodywork_mechanic.quick_assembly"] = "bodywork_mechanic.vehicle_diagnosis",
    ["auto_electrician.power_distribution"] = "auto_electrician.power_efficiency",
    ["lighting_artisan.part_extraction"] = "lighting_artisan.circuit_check",
    ["vessel_artisan.shaping"] = "vessel_artisan.clay_check",
    ["kiln_builder.mortar_mixing"] = "kiln_builder.material_estimate",
    ["demolition_worker.efficient_demolition"] = "demolition_worker.structural_inspection",
    ["housekeeper.easy_back"] = "housekeeper.quick_broom",
    ["therapist.quiet_circle"] = "therapist.soothing_colors",
    ["artist.finished_piece"] = "artist.joyful_work",
    ["therapist.read_mood"] = "therapist.steady_heart",
}
local ALIAS = {}
function K.setup()
    K.ALL, K.INDEX, K.KNOWN = {}, {}, {}
    for _, id in ipairs(K.PASSIVE) do K.ALL[#K.ALL + 1] = id; K.KNOWN[id] = true end
    for i, id in ipairs(K.ORDER or {}) do K.ALL[#K.ALL + 1] = id; K.INDEX[id] = i; K.KNOWN[id] = true end
    ALIAS = {}
    K.ABILITY = setmetatable({}, { __index = ALIAS })
    for i in ipairs(K.PROFS or {}) do K.setupProf(i) end
end
function K.setupProf(i)
    for j, a in ipairs(K.PROFS[i].abilities) do
        a.prof, a.step = i, j
        K.ABILITY[a.id] = a
        for old, new in pairs(K.MERGED) do if new == a.id then ALIAS[old] = a end end
    end
end
function K.perk(id) return Perks and Perks[id] or nil end
-- ------------------------------------------------------------------ circles of their own: skills that another mod brings (1.14.0)
-- One entry = one more circle in the skill tree tab. "root" is the group the
-- mod puts its skills under in its perks.txt: when the game knows it, the mod is there.
-- Lifestyle: Hobbies (Workshop 3403870858, media/perks.txt): perk Lifestyle > these five.
K.CIRCLES = {
    { id = "lifestyle", root = "Lifestyle", option = "LifestyleWheel", rgb = { 0.98, 0.56, 0.74 }, face = "sk_Music", skills = {
        { "Music", { 0.98, 0.50, 0.70 } }, { "Dancing", { 0.72, 0.58, 1.0 } }, { "Cleaning", { 0.45, 0.78, 1.0 } }, { "Meditation", { 0.36, 0.86, 0.74 } }, { "Art", { 0.99, 0.70, 0.34 } },
    } },
}
K.circleOf = {}          -- [skill] = its circle; filled once the world runs (sandbox and Perks are there)
function K.findCircles()
    for _, q in ipairs(K.CIRCLES) do
        if not q.on and K.on("Enabled") and K.on(q.option) and K.perk(q.root) then
            q.list = {}
            for _, s in ipairs(q.skills) do
                if K.perk(s[1]) and not K.KNOWN[s[1]] then
                    q.list[#q.list + 1] = s[1]
                    K.ALL[#K.ALL + 1], K.KNOWN[s[1]], K.circleOf[s[1]] = s[1], true, q
                    q.rgbOf = q.rgbOf or {}
                    q.rgbOf[s[1]] = s[2]
                end
            end
            q.on = #q.list > 0
            -- its professions stand between two skills next to each other: only on a whole circle
            q.profs = {}
            for _, pr in ipairs(#q.list == #q.skills and K.CIRCLE_PROFS and K.CIRCLE_PROFS[q.id] or {}) do
                local i = #K.PROFS + 1
                K.PROFS[i], q.profs[#q.profs + 1] = pr, i
                pr.circle = q
                K.setupProf(i)
            end
            if #q.profs > 0 and K.newDials then K.newDials() end
            K.logOnce("circle:" .. q.id, "Core", "circle %s: %d skill(s) of another mod (%s), %d professions", q.id, #q.list, table.concat(q.list, ", "), #q.profs)
        end
    end
end
-- the circles there are now
function K.circles()
    local out = {}
    for _, q in ipairs(K.CIRCLES) do if q.on and K.on(q.option) then out[#out + 1] = q end end
    return out
end
-- a Perk object of the game -> our id (nil: not one of ours, left alone)
function K.idOf(perk)
    if perk == nil then return nil end
    local id = call(perk, "getId")
    id = id and tostring(id) or tostring(perk)
    if K.KNOWN and K.KNOWN[id] then return id end
    return nil
end
local names = {}
function K.skillName(id)
    if names[id] then return names[id] end
    local perk = K.perk(id)
    local n
    if perk and PerkFactory and PerkFactory.getPerkName then
        local ok, s = pcall(PerkFactory.getPerkName, perk)
        if ok then n = s end
    end
    if n and tostring(n) ~= "" then names[id] = tostring(n) end
    return names[id] or tostring(id)
end
-- is this skill held at its threshold?
function K.locked(id)
    if not K.KNOWN[id] or not K.on("Enabled") then return false end
    if K.isPassive[id] then return K.on("LockPassive") end
    if K.circleOf[id] then return K.on(K.circleOf[id].option) end
    return true
end
-- XP needed in total for a level (0 = 0). The game's own numbers.
local FALLBACK = { 50, 150, 350, 850, 1850, 3850, 6850, 10850, 15850, 21850 }
local totals = {}
function K.total(id, level)
    level = math.max(0, math.min(K.MAX, math.floor(tonumber(level) or 0)))
    if level == 0 then return 0 end
    local t = totals[id]
    if t and t[level] then return t[level] end
    local perk = K.perk(id)
    local info = perk and PerkFactory and PerkFactory.getPerk and PerkFactory.getPerk(perk)
    local v = tonumber(call(info, "getTotalXpForLevel", level))
    if not v or v <= 0 then return FALLBACK[level] end
    if not t then t = {}; totals[id] = t end
    t[level] = v
    return v
end

-- ------------------------------------------------------------------ state
-- st = { lv = { [skill] = approved level }, xp = { [skill] = total XP },
--        ab = { [ability] = hours when opened }, eq = { [1..4] = ability } }
function K.lv(st, id) return math.floor(tonumber(st and st.lv and st.lv[id]) or 0) end
function K.xp(st, id) return tonumber(st and st.xp and st.xp[id]) or 0 end
-- XP inside the running level: have, need, extra (above the threshold)
function K.progress(st, id)
    local lv = K.lv(st, id)
    if lv >= K.MAX then return 0, 0, 0 end
    local base, top = K.total(id, lv), K.total(id, lv + 1)
    local need = top - base
    local have = math.max(0, K.xp(st, id) - base)
    return math.min(have, need), need, math.max(0, have - need)
end

-- ------------------------------------------------------------------ conditions for a level
-- Every condition: { id, text (key), check = function(st, skill, level) ->
-- ok, have, need }. A new condition later = one K.addLevelCondition call;
-- the button, its list in the window and the server check all read this list.
K.LEVEL_CONDS = K.LEVEL_CONDS or {}
local function addTo(list, c)
    for i, x in ipairs(list) do if x.id == c.id then list[i] = c; return end end
    list[#list + 1] = c
end
function K.addLevelCondition(c) addTo(K.LEVEL_CONDS, c) end
K.addLevelCondition({ id = "xp", text = "IGUI_RNR_Cond_xp", check = function(st, id, lv)
    local need = K.total(id, lv + 1)
    -- a tiny tolerance: XP is a float in the game
    return K.xp(st, id) >= need - 0.001, K.xp(st, id) - K.total(id, lv), need - K.total(id, lv)
end })
local function run(list, ...)
    local out, all = {}, true
    for _, c in ipairs(list) do
        local ok, good, have, need, extra = pcall(c.check, ...)
        if not ok then
            K.logOnce("cond:" .. tostring(c.id), "Core", "condition %s failed: %s", tostring(c.id), tostring(good))
            good = false
        end
        if good ~= nil then
            out[#out + 1] = { id = c.id, text = c.text, ok = good == true, have = have, need = need, extra = extra }
            if good ~= true then all = false end
        end
    end
    return all, out
end
-- -> may it go up now?, the list of conditions
function K.levelCheck(st, id)
    local lv = K.lv(st, id)
    if not K.KNOWN[id] or lv >= K.MAX then return false, {} end
    return run(K.LEVEL_CONDS, st, id, lv)
end
function K.ready(st, id)
    if not K.locked(id) then return false end
    local ok = K.levelCheck(st, id)
    return ok
end
-- the XP is there, whatever else is missing
function K.xpFull(st, id)
    local lv = K.lv(st, id)
    return K.locked(id) and lv < K.MAX and K.xp(st, id) >= K.total(id, lv + 1) - 0.001
end
function K.readyList(st)
    local out = {}
    if not st then return out end
    for _, id in ipairs(K.ALL) do if K.ready(st, id) then out[#out + 1] = id end end
    return out
end

-- ------------------------------------------------------------------ professions
function K.profLevel(st, i)
    local pr = K.PROFS[i]
    if not pr then return 0 end
    return math.min(K.lv(st, pr.left), K.lv(st, pr.right))
end
-- the two professions a skill belongs to (nil for Strength / Fitness)
function K.profsOf(id)
    local i, q = K.INDEX[id], K.circleOf[id]
    if q then
        local a, b
        for _, n in ipairs(q.profs) do
            if K.PROFS[n].left == id then a = n elseif K.PROFS[n].right == id then b = n end
        end
        if a and b then return a, b end
        return nil, nil
    end
    if not i then return nil, nil end
    return i, i == 1 and #K.ORDER or i - 1
end
-- the ring a profession stands in: its first and last number (the wheel, or a circle)
function K.ringOf(i)
    local q = K.PROFS[i] and K.PROFS[i].circle
    if q then return q.profs[1], q.profs[#q.profs] end
    return 1, #K.ORDER
end
function K.opened(st, abId) return st ~= nil and st.ab ~= nil and st.ab[abId] ~= nil end
-- opened AND both skills still high enough (a lost level only pauses it)
function K.active(st, abId)
    local a = K.ABILITY[abId]
    return a ~= nil and not K.abOff(a.id) and K.opened(st, a.id) and K.profLevel(st, a.prof) >= a.lv
end
K.ABILITY_CONDS = K.ABILITY_CONDS or {}
function K.addAbilityCondition(c) addTo(K.ABILITY_CONDS, c) end
K.addAbilityCondition({ id = "left", text = "IGUI_RNR_Cond_skill", check = function(st, a)
    local s = K.PROFS[a.prof].left
    return K.lv(st, s) >= a.lv, K.lv(st, s), a.lv, s
end })
K.addAbilityCondition({ id = "right", text = "IGUI_RNR_Cond_skill", check = function(st, a)
    local s = K.PROFS[a.prof].right
    return K.lv(st, s) >= a.lv, K.lv(st, s), a.lv, s
end })
-- the step before it, when the sandbox asks for the order (nil = not shown)
K.addAbilityCondition({ id = "before", text = "IGUI_RNR_Cond_before", check = function(st, a)
    if not K.on("AbilityInOrder") or a.step == 1 then return nil end
    local b = K.PROFS[a.prof].abilities[a.step - 1]
    return K.opened(st, b.id), nil, nil, b.id
end })
function K.abilityCheck(st, abId)
    local a = K.ABILITY[abId]
    if not a then return false, {} end
    return run(K.ABILITY_CONDS, st, a)
end
function K.abilityReady(st, abId)
    if K.opened(st, abId) then return false end
    local ok = K.abilityCheck(st, abId)
    return ok
end
function K.abilityReadyList(st)
    local out = {}
    if not st then return out end
    for i, pr in ipairs(K.PROFS) do
        if K.profLevel(st, i) >= 2 then
            for _, a in ipairs(pr.abilities) do if K.abilityReady(st, a.id) then out[#out + 1] = a.id end end
        end
    end
    return out
end
function K.openedCount(st) return K.countOf(st and st.ab) end
-- which abilities come within reach when this skill goes up one level
function K.nextGain(st, id)
    local out = {}
    local a, b = K.profsOf(id)
    if not a then return out end
    local lv = K.lv(st, id)
    for _, i in ipairs({ a, b }) do
        local pr = K.PROFS[i]
        local other = K.lv(st, pr.left == id and pr.right or pr.left)
        for _, x in ipairs(pr.abilities) do
            if x.lv == lv + 1 then out[#out + 1] = { ab = x.id, prof = i, other = pr.left == id and pr.right or pr.left, otherOk = other >= x.lv } end
        end
    end
    return out
end

-- ------------------------------------------------------------------ slots
-- pressed ones: active, support (done to somebody), and the ultimates. The
-- fifth ability of every profession is its ultimate: something that helps out there
-- right now (1.18.0), always pressed, always
-- with a long cooldown. It goes into the slots like every other one (1.12.0).
function K.isUlt(a) return a ~= nil and a.lv >= K.MAX end
-- the ultimates of 1.17 and before: one step lower since 1.18, as strong as they were. What an
-- ultimate gives is added on top of the common limits; that stays so for these too
K.BIG = {
    ["therapist.group_session"] = true, ["housekeeper.cleaning_storm"] = true, ["artist.masterwork"] = true,
    ["lumberjack.timber_rush"] = true, ["furniture_maker.masterpiece"] = true, ["hunter.trophy_hunt"] = true, ["tracker.hunting_ground"] = true,
    ["trapmaker.live_capture"] = true, ["leatherworker.masterwork_backpack"] = true, ["livestock_producer.premium_meat"] = true,
    ["rancher.pedigree_breeding"] = true, ["garden_chef.perfect_diet"] = true, ["seafood_chef.ocean_feast"] = true,
    ["spearfisher.river_monster"] = true, ["toolmaker.master_toolkit"] = true, ["stone_knapper.geological_survey"] = true,
    ["traditional_healer.grandmaster_of_herbs"] = true, ["bladesmith.master_edge"] = true, ["weaponsmith.reforge"] = true,
    ["metalsmith.master_alloy"] = true, ["bodywork_mechanic.overhaul"] = true, ["auto_electrician.emergency_grid"] = true,
    ["lighting_artisan.surveillance_network"] = true, ["vessel_artisan.eternal_seal"] = true, ["kiln_builder.industrial_furnace"] = true,
    ["demolition_worker.controlled_demolition"] = true,
}
function K.isBig(a) return K.isUlt(a) or a ~= nil and K.BIG[a.id] == true end
function K.isHotbar(a) return a ~= nil and (a.type == "A" or a.type == "A+C" or a.type == "S" or K.isUlt(a)) end
-- -> ok, reason key. Moving an ability that is in another slot is allowed.
-- The cooldown belongs to the ability, not to the slot: changing slots saves no time.
function K.equipCheck(st, slot, abId)
    slot = math.floor(tonumber(slot) or 0)
    if slot < 1 or slot > K.SLOTS then return false, "IGUI_RNR_Why_slot" end
    local a = K.ABILITY[abId]
    if not a then return false, "IGUI_RNR_Why_unknown" end
    if not K.isHotbar(a) then return false, "IGUI_RNR_Why_notActive" end
    if not K.opened(st, abId) then return false, "IGUI_RNR_Why_notOpen" end
    if not K.active(st, abId) then return false, "IGUI_RNR_Why_paused" end
    return true
end

return K
