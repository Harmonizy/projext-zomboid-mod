--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the deciding side (shared file; it acts
-- only where the world lives: single player here, MP the server)
--
-- Store: global ModData "HARMONIE_RNR" = { v = 1, chars = { [user] = {
--   name, hours, born, fresh,        who this is (a new character = a new entry)
--   lv = { [skill] = level },        the levels WE approved
--   ab = { [ability] = hours }, eq = { [slot] = ability },
--   note = { [skill] = level },      "XP is full" told once per level
--   start = { [skill] = level },     what the character began with
--   old = { lv, xp },                before "old characters start again"
--   cd = { [ability] = ms },         real time when it can be used again
--   dead } } }, ap = { [user] = ... }  (RNR_AP.lua: stays when a character dies)
-- Never the player's own modData: a client can send that table over ours.
--
-- Commands (module "HARMONIE_RNR", client -> server):
--   hello {}, state {}         my state, please (answer "state")
--   level {id, to}             press the level button; "to" stops double clicks
--   levelAll {}                one level for every skill that is ready
--   open {ab}                  open an ability
--   equip {slot, ab}           ab = nil empties the slot
--   use {slot, to}, answer {id, yes}, and those of the professions: S.H in
--                              RNR_Effects.lua and RNR_Job_*.lua
--   admin {op, who, id, n}     (admin) see S.ADMIN
-- Answers: "state" {st}, "ready" {id, lv, xp}, "levelled" {list}, "opened"
--   {ab}, "msg" {key, a1, a2, bad}, "players" {list}
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
local K = HARMONIE_RNR
local call = K.call
K.Server = K.Server or {}
local S = K.Server
local function LOG(fmt, ...) K.log("Server", fmt, ...) end

S.FRESH_HOURS = 0.5      -- a character younger than this is a new one
S.GRACE_HOURS = 0.05     -- the game is still handing out the starting levels

-- ------------------------------------------------------------------ store
function S.store()
    if not ModData then S.mem = S.mem or { v = 1, chars = {} }; return S.mem end
    local d = ModData.getOrCreate("HARMONIE_RNR")
    d.v = d.v or 1
    d.chars = d.chars or {}
    return d
end
function S.key(p)
    if isServer and isServer() then return K.nameOf(p) end
    return "sp" .. tostring(math.floor(tonumber(call(p, "getPlayerNum")) or 0))
end
function S.entry(p) return S.store().chars[S.key(p)] end

-- ------------------------------------------------------------------ net
function K.toServer(p, command, args)
    args = args or {}
    if isClient and isClient() then
        sendClientCommand(p, K.NET, command, args)
    else
        S.handle(p, command, args)
    end
end
function K.toClient(p, command, args)
    args = args or {}
    if isServer and isServer() then
        if p then sendServerCommand(p, K.NET, command, args) end
    elseif K.Client and K.Client.handle then
        K.Client.handle(command, args)
    end
end
local function say(p, key, a1, a2, bad)
    K.toClient(p, "msg", { key = key, a1 = a1 ~= nil and tostring(a1) or nil, a2 = a2 ~= nil and tostring(a2) or nil, bad = bad == true })
end

-- ------------------------------------------------------------------ the character's real numbers
local function xpObj(p) return call(p, "getXp") end
function S.realLevel(p, id) return math.floor(tonumber(call(p, "getPerkLevel", K.perk(id))) or 0) end
function S.realXp(p, id) return tonumber(call(xpObj(p), "getXP", K.perk(id))) or 0 end
-- sets a level without the game's level-up event (see RNR_Core: an event
-- inside the game's own loop would hang it)
function S.setLevel(p, id, level)
    if not p.setPerkLevelDebug then
        K.logOnce("nosetlevel", "Server", "setPerkLevelDebug does not exist in this game version -- levels CANNOT be held")
        return false
    end
    call(p, "setPerkLevelDebug", K.perk(id), level)
    if id == "Fitness" and CharacterStat and CharacterStat.FITNESS then
        -- the game writes this from the level right after a Fitness gain
        call(call(p, "getStats"), "set", CharacterStat.FITNESS, level / 5 - 1)
    end
    return S.realLevel(p, id) == level
end
function S.setXpTo(p, id, level) call(xpObj(p), "setXPToLevel", K.perk(id), level) end
-- the game sends a player their XP and levels after its own addXp; zero XP
-- makes it do that without changing anything
function S.nudge(p, id)
    if not (isServer and isServer()) or not addXpNoMultiplier then return end
    S.nudging = true
    pcall(addXpNoMultiplier, p, K.perk(id), 0)
    S.nudging = false
end

-- ------------------------------------------------------------------ starting levels (Strength and Fitness 5, plus profession and traits)
local function addBoosts(levels, def)
    local map = call(def, "getXpBoosts")
    if not map or not transformIntoKahluaTable then return end
    local ok, t = pcall(transformIntoKahluaTable, map)
    if not ok or type(t) ~= "table" then return end
    for perk, n in pairs(t) do
        local id = K.idOf(perk)
        local v = tonumber(call(n, "intValue")) or tonumber(tostring(n)) or 0
        if id then levels[id] = (levels[id] or 0) + v end
    end
end
function S.startLevels(p)
    local levels = {}
    for _, id in ipairs(K.PASSIVE) do levels[id] = 5 end
    local desc = call(p, "getDescriptor")
    local prof = call(desc, "getCharacterProfession")
    if prof and CharacterProfessionDefinition then
        local ok, def = pcall(CharacterProfessionDefinition.getCharacterProfessionDefinition, prof)
        if ok then addBoosts(levels, def) end
    end
    local known = call(call(p, "getCharacterTraits"), "getKnownTraits")
    local n = tonumber(call(known, "size")) or 0
    if CharacterTraitDefinition then
        for i = 0, n - 1 do
            local ok, def = pcall(CharacterTraitDefinition.getCharacterTraitDefinition, known:get(i))
            if ok then addBoosts(levels, def) end
        end
    end
    for _, id in ipairs(K.ALL) do levels[id] = math.max(0, math.min(K.MAX, levels[id] or 0)) end
    return levels
end

-- ------------------------------------------------------------------ who is this?
local function hoursOf(p) return tonumber(call(p, "getHoursSurvived")) or 0 end
local function fullName(p) return tostring(call(p, "getFullName") or "?") end
local function isOther(p, e)
    local h, name = hoursOf(p), fullName(p)
    if e.dead then return not (h > S.FRESH_HOURS and h >= (e.hours or 0) - 0.25 and name == e.name) end
    return h < (e.hours or 0) - 0.25 and (name ~= e.name or h < S.FRESH_HOURS)
end
local function newborn(e) return e.fresh == true and K.worldHours() - (e.born or 0) < S.GRACE_HOURS end
local function shortLevels(lv)
    local out = {}
    for _, id in ipairs(K.ALL) do if (lv[id] or 0) > 0 then out[#out + 1] = id .. " " .. tostring(lv[id]) end end
    return #out > 0 and table.concat(out, ", ") or "all 0"
end
function S.newEntry(p, why)
    local h = hoursOf(p)
    local fresh = h < S.FRESH_HOURS
    local e = { name = fullName(p), hours = h, born = K.worldHours(), fresh = fresh, lv = {}, ab = {}, eq = {}, note = {}, start = {}, passAp = true }
    for _, id in ipairs(K.ALL) do e.lv[id] = S.realLevel(p, id) end
    if not fresh and K.on("Enabled") and K.on("ResetOldCharacters") then
        e.old = { lv = K.copy(e.lv), xp = {} }
        for _, id in ipairs(K.ALL) do e.old.xp[id] = S.realXp(p, id) end
        local start = S.startLevels(p)
        for _, id in ipairs(K.ALL) do
            S.setLevel(p, id, start[id])
            S.setXpTo(p, id, start[id])
            e.lv[id] = start[id]
        end
        e.wasReset = true
        S.nudge(p, "Axe")
        LOG("%s (%s, %.1f hours old) is an old character: starts again at %s. Before: %s (kept for the admin's Restore)", S.key(p), e.name, h, shortLevels(e.lv), shortLevels(e.old.lv))
    else
        LOG("%s (%s, %.2f hours old, %s): levels taken as they are: %s", S.key(p), e.name, h, tostring(why), shortLevels(e.lv))
    end
    e.start = K.copy(e.lv)
    S.store().chars[S.key(p)] = e
    return e
end
-- 1.6.0 gave 40 steps another ability. Whoever had opened step N of a profession has
-- the new step N; an ability is the same step as before, so nothing is lost.
-- 1.7.0: the same for the twelve that were still missing.
S.JOBS = 18          -- 1.18.0
S.STEPS15 = {
    lumberjack = { "wood_sense", "efficient_chop", "clean_cut", "timber_line", "prime_timber" },
    security_guard = { "alertness", "baton_training", "defensive_stance", "crowd_control", "hold_the_line" },
    assault = { "magazine_awareness", "combat_reload", "tactical_reload", "mobile_assault", "breach_and_clear" },
    gunner = { "weapon_familiarity", "steady_hands", "recoil_control", "trigger_discipline", "deadeye" },
    hunter = { "animal_knowledge", "hunting_instinct", "mark_prey", "clean_kill", "trophy_hunt" },
    tracker = { "footprint_reading", "trail_memory", "trail_analysis", "predict_movement", "hunting_ground" },
    trapmaker = { "trap_inspection", "knot_mastery", "net_weaving", "trap_network", "live_capture" },
    leatherworker = { "leather_grading", "careful_skinning", "reinforced_leather", "custom_fitting", "masterwork_backpack" },
    livestock_producer = { "meat_estimation", "efficient_butchering", "special_cuts", "complete_harvest", "premium_meat" },
    rancher = { "farm_management", "efficient_feeding", "organic_fertilizer", "selective_breeding", "pedigree_breeding" },
    garden_chef = { "nutrition_insight", "zero_waste", "fresh_recipe", "meal_planning", "perfect_diet" },
    seafood_chef = { "freshness_check", "clean_fillet", "seafood_preservation", "seafood_cuisine", "ocean_feast" },
    stone_knapper = { "mineral_sense", "stone_seeker", "stone_refinement", "gem_prospecting", "geological_survey" },
    traditional_healer = { "herbal_knowledge", "traditional_diagnosis", "herbal_formulation", "therapeutic_treatment", "grandmaster_of_herbs" },
    paramedic = { "emergency_sense", "emergency_response", "stabilize", "rescue_carry", "golden_minute" },
    courier = { "route_memory", "silent_running", "travel_rhythm", "delivery_contract", "second_wind" },
    scout = { "noise_awareness", "soft_step", "recon_report", "low_profile", "ghost_route" },
    assassin = { "blind_spot", "silent_blade", "ambush", "silent_takedown", "chain_execution" },
    blade_instructor = { "blade_knowledge", "quick_draw", "combat_stance", "blade_training", "blade_dance" },
    rescue_specialist = { "rescue_assessment", "emergency_breach", "rescue_swing", "emergency_escort", "last_stand" },
}
S.STEPS16 = {
    furniture_maker = { "appraisal", "careful_removal", "space_optimization", "restoration", "masterwork_furniture" },
    spear_maker = { "shaft_selection", "balanced_spear", "replaceable_head", "spear_balancing", "legendary_spear" },
    toolmaker = { "tool_inspection", "precise_crafting", "modular_handle", "ergonomic_design", "master_toolkit" },
    bladesmith = { "edge_inspection", "edge_retention", "precision_sharpening", "blade_refinement", "master_edge" },
    weaponsmith = { "damage_analysis", "efficient_repair", "component_repair", "reconditioning", "reforge" },
    metalsmith = { "metal_identification", "material_recovery", "advanced_alloy", "reinforced_components", "master_alloy" },
    bodywork_mechanic = { "body_inspection", "efficient_welding", "panel_restoration", "custom_armor", "chassis_reinforcement" },
    auto_electrician = { "electrical_diagnosis", "power_efficiency", "auxiliary_battery", "smart_control", "mobile_power_station" },
    lighting_artisan = { "light_inspection", "energy_saving", "colored_lighting", "automatic_lighting", "smart_lighting" },
    vessel_artisan = { "container_inspection", "material_saving", "sealed_container", "specialized_vessel", "master_preservation" },
    kiln_builder = { "heat_reading", "heat_efficiency", "specialized_kiln", "thermal_upgrade", "industrial_furnace" },
    demolition_worker = { "structural_inspection", "efficient_demolition", "selective_demolition", "salvage_expert", "clean_demolition" },
}
-- 1.7.0 - 1.17.1. In 1.18.0 26 professions got an ultimate to survive with: the old one moved
-- down a step and one of the small abilities became a part of another (K.MERGED).
S.STEPS17 = {
    lumberjack = { "wood_sense", "efficient_chop", "clean_cut", "timber_line", "timber_rush" },
    furniture_maker = { "appraisal", "careful_removal", "interior_design", "restoration", "masterpiece" },
    security_guard = { "alertness", "brace", "intercept", "composure", "hold_the_line" },
    assault = { "magazine_awareness", "combat_reload", "tactical_movement", "danger_zone", "breach_and_clear" },
    gunner = { "ballistics_check", "steady_hands", "recoil_control", "battle_hardened", "deadeye" },
    hunter = { "sign_reading", "held_breath", "vital_spot", "clean_kill", "trophy_hunt" },
    tracker = { "footprint_reading", "sharp_tracker", "trail_analysis", "wildlife_map", "hunting_ground" },
    trapmaker = { "trap_inspection", "knot_mastery", "double_trigger", "alarm_system", "live_capture" },
    leatherworker = { "leather_grading", "careful_skinning", "fine_tanning", "leather_lining", "masterwork_backpack" },
    livestock_producer = { "meat_estimation", "swift_butchering", "complete_harvest", "special_cuts", "premium_meat" },
    rancher = { "farm_management", "efficient_feeding", "farm_feed", "selective_breeding", "pedigree_breeding" },
    garden_chef = { "nutrition_insight", "zero_waste", "diet_cooking", "meal_planning", "perfect_diet" },
    seafood_chef = { "freshness_check", "swift_prep", "signature_dish", "pro_kitchen", "ocean_feast" },
    spearfisher = { "water_reading", "patient_fisher", "spearfishing", "selective_catch", "river_monster" },
    spear_maker = { "spear_reach", "firm_grip", "counter_thrust", "keep_distance", "phalanx" },
    toolmaker = { "tool_inspection", "modification", "makeshift_tools", "multi_tool", "master_toolkit" },
    stone_knapper = { "stone_identification", "stone_seeker", "precise_knapping", "stone_refinement", "geological_survey" },
    traditional_healer = { "herbal_knowledge", "herb_keeping", "herbal_formulation", "therapeutic_treatment", "grandmaster_of_herbs" },
    paramedic = { "emergency_sense", "swift_aid", "pressure_bandage", "calm_medic", "golden_minute" },
    courier = { "route_memory", "long_distance", "parcel_packing", "loaded_run", "second_wind" },
    scout = { "noise_awareness", "soft_step", "low_profile", "recon_report", "ghost_route" },
    assassin = { "blind_spot", "silent_blade", "ambush", "quick_recovery", "chain_execution" },
    blade_instructor = { "blade_knowledge", "wrist_control", "flowing_cuts", "blade_rhythm", "blade_dance" },
    bladesmith = { "edge_inspection", "edge_retention", "precision_sharpening", "edge_angle", "master_edge" },
    weaponsmith = { "damage_analysis", "efficient_repair", "part_salvage", "weapon_balance", "reforge" },
    metalsmith = { "metal_identification", "heat_control", "advanced_alloy", "reinforced_components", "master_alloy" },
    bodywork_mechanic = { "vehicle_diagnosis", "quick_assembly", "part_recovery", "body_plates", "overhaul" },
    auto_electrician = { "electrical_diagnosis", "power_efficiency", "auxiliary_battery", "power_distribution", "emergency_grid" },
    lighting_artisan = { "circuit_check", "part_extraction", "sensor_assembly", "automation", "surveillance_network" },
    vessel_artisan = { "clay_check", "shaping", "glazing", "sealed_container", "eternal_seal" },
    kiln_builder = { "material_estimate", "mortar_mixing", "fire_bricks", "reinforced_wall", "industrial_furnace" },
    demolition_worker = { "structural_inspection", "efficient_demolition", "selective_demolition", "site_management", "controlled_demolition" },
    rescue_specialist = { "fire_assessment", "demolition", "firefighter_gear", "escape_route", "last_stand" },
    performer = { "joy_of_stage", "light_feet", "street_show", "rally", "big_show" },
    housekeeper = { "quick_broom", "easy_back", "spotless_mood", "hurry_up", "cleaning_storm" },
    temple_kid = { "calm_sweeping", "deep_breath", "even_temper", "composed_mind", "still_mind" },
    therapist = { "read_mood", "soothing_colors", "kind_words", "quiet_circle", "group_session" },
    artist = { "joyful_work", "inspiration", "finished_piece", "lullaby", "masterwork" },
}
-- [old ultimate] = the new one of the same profession
function S.newUlts()
    if S.ULTS then return S.ULTS end
    S.ULTS = {}
    local function add(pr)
        local was, now = pr.id .. "." .. S.STEPS17[pr.id][5], pr.abilities[5].id
        if was ~= now then S.ULTS[was] = now end
    end
    for _, pr in ipairs(K.PROFS) do if S.STEPS17[pr.id] then add(pr) end end
    for _, list in pairs(K.CIRCLE_PROFS or {}) do for _, pr in ipairs(list) do if S.STEPS17[pr.id] then add(pr) end end end
    return S.ULTS
end
function S.newJobs(e)
    local from = tonumber(e.jobs) or 0
    e.jobs = S.JOBS
    local to, n = {}, 0
    for id, now in pairs(S.STEPS17) do
        for step, name in ipairs(from < 16 and S.STEPS15[id] or from < 17 and S.STEPS16[id] or {}) do to[id .. "." .. name] = id .. "." .. now[step] end
    end
    local function newOf(id) id = to[id] or id; return K.MERGED[id] or id end
    local ab, cd, ults = {}, {}, S.newUlts()
    for id, at in pairs(e.ab or {}) do
        local new = newOf(id)
        ab[new] = ab[new] or at
        if new ~= id then n = n + 1 end
        -- the old ultimate stays, the new one comes with it
        local ult = ults[to[id] or id]
        if ult then ab[ult] = at; n = n + 1 end
    end
    for id, at in pairs(e.cd or {}) do if K.ABILITY[newOf(id)] then cd[newOf(id)] = at end end
    e.ab, e.cd = ab, cd
    for s = 1, S.OLDSLOTS do if e.eq and e.eq[s] then e.eq[s] = newOf(e.eq[s]) end end
    S.tidySlots(e)
    if n > 0 then LOG("%s: %d opened abilities became the new ones of 1.18.0", tostring(e.name), n) end
end
-- what an account paid for abilities, once: nothing of it is lost
function S.newPaid(b, key)
    b.jobs = S.JOBS
    local ab, back = {}, 0
    for id, price in pairs(b.ab or {}) do if not K.MERGED[id] then ab[id] = price end end
    for id, price in pairs(b.ab or {}) do
        local host = K.MERGED[id]
        if host then
            if ab[host] == nil or ab[host] == false then ab[host] = price else back = back + (tonumber(price) or 0) end
        end
    end
    -- the new ultimate takes over the price, the old one is paid with it
    for was, now in pairs(S.newUlts()) do if ab[was] and ab[now] == nil then ab[now], ab[was] = ab[was], 0 end end
    b.ab, b.have = ab, (b.have or 0) + back
    if back > 0 then LOG("%s: %d AP back for abilities that became a part of another", tostring(key), back) end
end
-- a skill this record does not know yet (another mod came later): taken as it is
local function newSkills(p, e)
    e.start = e.start or {}
    for _, id in ipairs(K.ALL) do
        if e.lv[id] == nil then
            e.lv[id] = S.realLevel(p, id)
            e.start[id] = e.lv[id]
            LOG("%s: %s is new in this record: level %d taken as it is", S.key(p), id, e.lv[id])
        end
    end
    -- 1.14.0: Strength and Fitness cost AP. What was raised before that stays paid
    if not e.passAp then
        e.passAp = true
        for _, id in ipairs(K.PASSIVE) do e.start[id] = math.max(tonumber(e.start[id]) or 0, tonumber(e.lv[id]) or 0) end
        LOG("%s: Strength %d and Fitness %d were raised before they cost AP: these levels stay free", S.key(p), e.start.Strength, e.start.Fitness)
    end
end
function S.ensure(p, why)
    K.findCircles()
    local e = S.entry(p)
    if e and isOther(p, e) then
        LOG("%s: %s is another character than %s -- a new record", S.key(p), fullName(p), tostring(e.name))
        e = nil
    end
    if not e then return S.newEntry(p, why) end
    if e.dead then e.dead = nil end
    if not e.slots4 then e.slots4 = true; S.tidySlots(e) end
    if e.jobs ~= S.JOBS then S.newJobs(e) end
    newSkills(p, e)
    e.hours = math.max(e.hours or 0, hoursOf(p))
    return e
end

-- ------------------------------------------------------------------ holding a level
-- true when a level was put back
function S.guard(p, e, id)
    local real, mine = S.realLevel(p, id), math.floor(tonumber(e.lv[id]) or 0)
    if real == mine then return false end
    if real < mine then
        e.lv[id] = real
        e.note[id] = nil
        LOG("%s lost a level of %s: %d -> %d", S.key(p), id, mine, real)
        return false
    end
    if not K.locked(id) or newborn(e) then
        e.lv[id] = real
        if newborn(e) then e.start[id] = real end
        return false
    end
    local ok = S.setLevel(p, id, mine)
    K.logOnce("held:" .. S.key(p) .. ":" .. id .. ":" .. mine, "Server", "%s: %s held at %d (the game wanted %d)%s", S.key(p), id, mine, real, ok and "" or " -- NOT put back")
    return true
end
function S.stateOf(p, e)
    local st = { lv = K.copy(e.lv), xp = {}, ab = K.copy(e.ab), eq = K.copy(e.eq), start = K.copy(e.start), wasReset = e.wasReset == true, hasOld = e.old ~= nil }
    for _, id in ipairs(K.ALL) do st.xp[id] = S.realXp(p, id) end
    -- an ability of a mod that is not there now stays in the record, but nobody can show it
    for s = 1, K.SLOTS do if st.eq and st.eq[s] and not K.ABILITY[st.eq[s]] then st.eq[s] = nil end end
    for abId in pairs(e.ab or {}) do if not K.ABILITY[abId] then st.ab[abId] = nil end end
    st.tune = K.copy(K.tune)
    if S.apState then st.ap = S.apState(p) end
    if K.FX and K.FX.state then K.FX.state(p, e, st) end
    return st
end
-- what the conditions of a level look at (one skill)
function S.condState(p, e, id) return { p = p, lv = e.lv, xp = id and { [id] = S.realXp(p, id) } or {}, ab = e.ab, start = e.start, ap = S.apOf and S.apOf(p) or nil } end
function S.push(p, e) K.toClient(p, "state", { st = S.stateOf(p, e) }) end
-- told once per level
function S.checkReady(p, e, id)
    if not K.locked(id) then return end
    local lv = e.lv[id] or 0
    if lv >= K.MAX or e.note[id] == lv + 1 then return end
    local st = S.condState(p, e, id)
    if not K.ready(st, id) then
        -- the XP is there, AP (or something else) is not: said once as well
        e.full = e.full or {}
        if e.full[id] == lv + 1 or not K.xpFull(st, id) then return end
        e.full[id] = lv + 1
        local _, conds = K.levelCheck(st, id)
        local need, have
        for _, c in ipairs(conds) do if c.id == "ap" and not c.ok then need, have = c.need, c.have end end
        LOG("%s: XP of %s is full for %d, still missing: %s", S.key(p), id, lv + 1, need and "AP (" .. have .. " of " .. need .. ")" or "a condition")
        K.toClient(p, "ready", { id = id, lv = lv, xp = st.xp[id], quiet = not K.on("ReadyNotice"), short = need or 0, have = have or 0 })
        return
    end
    e.note[id] = lv + 1
    LOG("%s: %s can go to %d (XP %.0f)", S.key(p), id, lv + 1, st.xp[id])
    K.toClient(p, "ready", { id = id, lv = lv, xp = st.xp[id], quiet = not K.on("ReadyNotice") })
end
function S.onAddXP(p, perk, amount)
    if S.nudging or not K.authority() or not K.isPlayer(p) then return end
    local id = K.idOf(perk)
    if not id then return end
    local e = S.ensure(p, "xp")
    S.guard(p, e, id)
    local lv = e.lv[id] or 0
    if not K.locked(id) or lv >= K.MAX then return end
    local top, xp = K.total(id, lv + 1), S.realXp(p, id)
    amount = tonumber(amount) or 0
    if amount > 0 and xp < top and top - xp <= math.min(amount, math.max(5, (top - K.total(id, lv)) * 0.05)) then
        -- the next gain would cross the line: put XP on the line now, so the
        -- game never shows a false "+1". Gives away less than one small gain
        -- (at most 5 XP or a twentieth of the level); a big one (TV, books)
        -- is left alone and may show the game's "+1" once
        S.setXpTo(p, id, lv + 1)
    elseif xp > top and not K.on("KeepExtraXP") then
        S.setXpTo(p, id, lv + 1)
    end
    S.checkReady(p, e, id)
end
-- a level that came without AddXP (another mod, the game's own window)
function S.onLevelPerk(p, perk, level, gain)
    if not gain or not K.authority() or not K.isPlayer(p) then return end
    local id = K.idOf(perk)
    if not id or K.mayHave(p, id, level) then return end
    S.dirty = S.dirty or {}
    S.dirty[#S.dirty + 1] = { p = p, id = id }
end
function S.onTick()
    local d = S.dirty
    if not d then return end
    S.dirty = nil
    for _, x in ipairs(d) do
        if not call(x.p, "isDead") then S.guard(x.p, S.ensure(x.p, "level"), x.id); S.checkReady(x.p, S.ensure(x.p, "level"), x.id) end
    end
end
-- may this character have this level? (true for anyone we do not know yet)
function K.mayHave(p, id, level)
    if not K.locked(id) then return true end
    if K.authority() then
        local e = S.entry(p)
        if not e or e.dead or newborn(e) then return true end
        return level <= (e.lv[id] or 0)
    end
    local st = K.Client and K.Client.st
    if not st then return true end
    return level <= K.lv(st, id)
end

-- ------------------------------------------------------------------ everyone, once a game minute
function S.players()
    local out = {}
    if isServer and isServer() then
        local list = getOnlinePlayers and getOnlinePlayers()
        for i = 0, (list and list:size() or 0) - 1 do out[#out + 1] = list:get(i) end
    elseif getSpecificPlayer then
        for i = 0, 3 do
            local p = getSpecificPlayer(i)
            if p then out[#out + 1] = p end
        end
    end
    return out
end
function S.sweep()
    if not K.authority() then return end
    for _, p in ipairs(S.players()) do
        if not call(p, "isDead") then
            local e = S.ensure(p, "sweep")
            for _, id in ipairs(K.ALL) do
                S.guard(p, e, id)
                S.checkReady(p, e, id)
            end
            if K.FX and K.FX.teach then K.FX.teach(p, e) end
        end
    end
end
function S.onDeath(p)
    if not K.authority() or not K.isPlayer(p) then return end
    local e = S.entry(p)
    if e and not e.dead then
        local n = 0
        for abId in pairs(e.ab or {}) do if K.active(e, abId) then n = n + 1; K.tally(abId, "die") end end
        local kills = tonumber(call(p, "getZombieKills"))
        K.ev("death", p, "", nil, hoursOf(p), n .. " abilities" .. (kills and " " .. string.format("%.0f", kills) .. " zombies killed" or ""))
        e.dead = true
        LOG("%s (%s) died after %.1f hours -- the next character starts new (AP stay with the account)", S.key(p), tostring(e.name), hoursOf(p))
    end
end

-- ------------------------------------------------------------------ the buttons
-- one level; "to" must be the level right above the approved one
function S.levelUp(p, e, id, to)
    if not K.KNOWN[id] or call(p, "isDead") then return false, "IGUI_RNR_Why_unknown" end
    S.guard(p, e, id)
    local lv = e.lv[id] or 0
    if lv >= K.MAX then return false, "IGUI_RNR_Why_max" end
    if to ~= nil and math.floor(tonumber(to) or -1) ~= lv + 1 then return false, "IGUI_RNR_Why_stale" end
    local ok, conds = K.levelCheck(S.condState(p, e, id), id)
    if not ok then
        for _, c in ipairs(conds) do if c.id == "ap" and not c.ok then return false, "IGUI_RNR_Why_ap", c.need end end
        for _, c in ipairs(conds) do if c.id == "items" and not c.ok then return false, "IGUI_RNR_Why_items" end end
        return false, "IGUI_RNR_Why_xp"
    end
    if S.apForLevel then
        local paid, why, need = S.apForLevel(p, e, id, lv + 1)
        if not paid then return false, why, need end
    end
    if S.payItems then S.payItems(p, K.itemNeeds("level", id, lv + 1)) end
    e.lv[id] = lv + 1      -- approved first: the event below passes our gate
    e.note[id] = nil
    call(p, "LevelPerk", K.perk(id))
    if S.realLevel(p, id) ~= lv + 1 then S.setLevel(p, id, lv + 1) end
    if S.realLevel(p, id) ~= lv + 1 then
        e.lv[id] = S.realLevel(p, id)
        LOG("%s: %s did NOT go to %d (the game says %d)", S.key(p), id, lv + 1, e.lv[id])
        return false, "IGUI_RNR_Why_failed"
    end
    -- extra XP can make the next level ready at once: no second message for it
    if K.ready(S.condState(p, e, id), id) then e.note[id] = lv + 2 end
    S.nudge(p, id)
    LOG("%s: %s %d -> %d (pressed)", S.key(p), id, lv, lv + 1)
    K.ev("level", p, id, lv + 1, math.floor(S.realXp(p, id)))
    return true
end
function S.openAbility(p, e, abId)
    local a = K.ABILITY[abId]
    if not a then return false, "IGUI_RNR_Why_unknown" end
    if e.ab[abId] ~= nil then return false, "IGUI_RNR_Why_already" end
    local ok, conds = K.abilityCheck(S.condState(p, e), abId)
    if not ok then
        for _, c in ipairs(conds) do if not c.ok and c.id ~= "ap" then return false, c.id == "items" and "IGUI_RNR_Why_items" or "IGUI_RNR_Why_conds" end end
        return false, "IGUI_RNR_Why_ap", K.abPrice(a)
    end
    if S.apForAbility then
        local paid, why, need = S.apForAbility(p, abId)
        if not paid then return false, why, need end
    end
    if S.payItems then S.payItems(p, K.itemNeeds("ability", abId, a.step)) end
    e.ab[abId] = K.worldHours()
    LOG("%s opened %s (%d of %d)", S.key(p), abId, K.countOf(e.ab), K.countOf(K.ABILITY))
    K.tally(abId, "open")
    K.ev("open", p, abId, a.lv, K.countOf(e.ab))
    return true
end
function S.equip(p, e, slot, abId)
    slot = math.floor(tonumber(slot) or 0)
    if slot < 1 or slot > K.SLOTS then return false, "IGUI_RNR_Why_slot" end
    if abId == nil then e.eq[slot] = nil; return true end
    local ok, why = K.equipCheck({ lv = e.lv, ab = e.ab, eq = e.eq }, slot, abId)
    if not ok then return false, why end
    for s = 1, K.SLOTS do if e.eq[s] == abId then e.eq[s] = nil end end
    e.eq[slot] = abId
    LOG("%s: slot %d = %s", S.key(p), slot, abId)
    K.ev("slot", p, abId, nil, slot)
    return true
end
-- until 1.11.0 the ultimate had a fifth slot: it moves to a free one of the
-- four, or leaves (it stays opened). What can not be pressed leaves as well
S.OLDSLOTS = 5
function S.tidySlots(e)
    if not e.eq then e.eq = {} end
    for s = 1, S.OLDSLOTS do
        local ab = e.eq[s]
        local ok = ab and K.isHotbar(K.ABILITY[ab])
        if ab and (not ok or s > K.SLOTS) then
            e.eq[s] = nil
            local to = nil
            if ok then for i = K.SLOTS, 1, -1 do if not e.eq[i] then to = i end end end
            if to then e.eq[to] = ab end
            LOG("%s: %s left slot %d%s", tostring(e.name), tostring(ab), s, to and " for slot " .. to or "")
        end
    end
end

-- ------------------------------------------------------------------ admin tools
local function findPlayer(name, fallback)
    if not name or name == "" then return fallback end
    for _, p in ipairs(S.players()) do if K.nameOf(p) == name then return p end end
    return nil
end
S.ADMIN = {
    -- XP to the next threshold: runs the real crossing, so it tests the hold too
    fill = function(p, e, id)
        local lv = e.lv[id] or 0
        if lv >= K.MAX then return false end
        local need = K.total(id, lv + 1) - S.realXp(p, id)
        if need > 0 then addXpNoMultiplier(p, K.perk(id), need + 0.5) end
        return true
    end,
    addXp = function(p, e, id, n) addXpNoMultiplier(p, K.perk(id), math.max(-100000, math.min(100000, tonumber(n) or 0))); return true end,
    addXpAll = function(p, e, _, n) for _, id in ipairs(K.ALL) do S.ADMIN.addXp(p, e, id, n) end; return true end,
    setLevel = function(p, e, id, n)
        n = math.max(0, math.min(K.MAX, math.floor(tonumber(n) or 0)))
        e.lv[id], e.note[id] = n, nil
        S.setLevel(p, id, n); S.setXpTo(p, id, n); S.nudge(p, id)
        return S.realLevel(p, id) == n
    end,
    fillAll = function(p, e)
        for _, id in ipairs(K.ALL) do S.ADMIN.fill(p, e, id) end
        return true
    end,
    openAll = function(p, e)
        for abId in pairs(K.ABILITY) do if e.ab[abId] == nil then e.ab[abId] = K.worldHours() end end
        return true
    end,
    clearAbilities = function(p, e) e.ab, e.eq = {}, {}; return true end,
    restart = function(p, e)
        local start = S.startLevels(p)
        for _, id in ipairs(K.ALL) do
            S.setLevel(p, id, start[id]); S.setXpTo(p, id, start[id])
            e.lv[id] = start[id]
        end
        e.ab, e.eq, e.note, e.cd, e.full, e.start = {}, {}, {}, {}, {}, start
        S.nudge(p, "Axe")
        return true
    end,
    restore = function(p, e)
        if not e.old then return false end
        for _, id in ipairs(K.ALL) do
            local lv = e.old.lv[id] or 0
            S.setLevel(p, id, lv); S.setXpTo(p, id, lv)
            e.lv[id] = lv
            local more = (e.old.xp[id] or 0) - K.total(id, lv)
            if more > 0 then addXpNoMultiplier(p, K.perk(id), more) end
        end
        e.note = {}
        S.nudge(p, "Axe")
        return true
    end,
    dump = function(p, e)
        LOG("dump %s: %s, %.1f hours, fresh %s, dead %s, %d abilities open", S.key(p), tostring(e.name), e.hours or 0, tostring(e.fresh), tostring(e.dead), K.countOf(e.ab))
        for _, id in ipairs(K.ALL) do
            local lv, xp = e.lv[id] or 0, S.realXp(p, id)
            LOG("  %-15s approved %d, game %d, XP %.1f, next at %.0f%s", id, lv, S.realLevel(p, id), xp, K.total(id, math.min(10, lv + 1)), K.ready(S.condState(p, e, id), id) and "  READY" or "")
        end
        return true
    end,
}
S.FOR_ALL = { addAp = true, addXp = true, addXpAll = true, fill = true, fillAll = true }
local NEED_SKILL = { fill = true, addXp = true, setLevel = true }
function S.admin(p, args)
    if not K.isAdmin(p) then
        LOG("%s asked for the admin tool %s and is NOT an admin -- refused", K.nameOf(p), tostring(args.op))
        return say(p, "IGUI_RNR_Why_admin", nil, nil, true)
    end
    if args.op == "players" then
        local list = {}
        for _, x in ipairs(S.players()) do list[#list + 1] = K.nameOf(x) end
        return K.toClient(p, "players", { list = list })
    end
    -- tools about the abilities, not about a player (RNR_Tune, RNR_Log): true / false say so, nil answered itself
    if S.RAW and S.RAW[args.op] then
        local ok, good = pcall(S.RAW[args.op], p, args)
        if not ok then LOG("admin %s: %s ERROR %s", K.nameOf(p), tostring(args.op), tostring(good)) end
        if not ok or good ~= nil then say(p, ok and good and "IGUI_RNR_Msg_adminOk" or "IGUI_RNR_Msg_adminNo", K.nameOf(p), nil, not (ok and good)) end
        return
    end
    local fn = S.ADMIN[args.op]
    if args.all == true then
        -- gifts only: nothing that takes something away may hit everybody
        if not fn or not S.FOR_ALL[args.op] or (NEED_SKILL[args.op] and not K.KNOWN[args.id]) then return say(p, "IGUI_RNR_Why_notAll", nil, nil, true) end
        local n, bad = 0, 0
        for _, x in ipairs(S.players()) do
            if not call(x, "isDead") then
                local ex = S.ensure(x, "admin")
                local ok, good = pcall(fn, x, ex, args.id, args.n)
                if ok and good then n = n + 1 else bad = bad + 1; LOG("admin %s for %s failed: %s", tostring(args.op), S.key(x), tostring(good)) end
                S.push(x, ex)
            end
        end
        LOG("admin %s: %s (%s %s) for everyone online: %d done, %d not", K.nameOf(p), tostring(args.op), tostring(args.id), tostring(args.n), n, bad)
        K.ev("admin", p, tostring(args.op), nil, tonumber(args.n), "for everyone, " .. n .. " player(s)")
        return say(p, "IGUI_RNR_Msg_adminAll", n, bad, bad > 0)
    end
    local who = findPlayer(args.who, p)
    if not fn or not who or (NEED_SKILL[args.op] and not K.KNOWN[args.id]) then return say(p, "IGUI_RNR_Why_unknown", nil, nil, true) end
    local e = S.ensure(who, "admin")
    local ok, good = pcall(fn, who, e, args.id, args.n)
    LOG("admin %s: %s on %s (%s %s) -> %s", K.nameOf(p), tostring(args.op), S.key(who), tostring(args.id), tostring(args.n), ok and tostring(good) or ("ERROR " .. tostring(good)))
    if args.op ~= "dump" then K.ev("admin", p, tostring(args.op), nil, tonumber(args.n), "for " .. S.key(who) .. (args.id and " " .. tostring(args.id) or "")) end
    say(p, (ok and good) and "IGUI_RNR_Msg_adminOk" or "IGUI_RNR_Msg_adminNo", K.nameOf(who), nil, not (ok and good))
    S.push(who, e)
    if who ~= p then K.toClient(p, "view", { who = K.nameOf(who), st = S.stateOf(who, e) }) end
end

-- ------------------------------------------------------------------ commands
function S.handle(p, command, args)
    if not p or not K.authority() then return end
    args = type(args) == "table" and args or {}
    if command == "admin" then return S.admin(p, args) end
    local e = S.ensure(p, "command " .. tostring(command))
    if command == "hello" or command == "state" then
        for _, id in ipairs(K.ALL) do S.guard(p, e, id) end
        S.push(p, e)
        if e.wasReset and not e.toldReset then
            e.toldReset = true
            say(p, "IGUI_RNR_Msg_reset")
        end
    elseif command == "level" then
        local ok, why, a1 = S.levelUp(p, e, args.id, args.to)
        S.push(p, e)
        if ok then K.toClient(p, "levelled", { list = { args.id } })
        else say(p, why, a1, nil, true) end
    elseif command == "levelAll" then
        local done = {}
        for _, id in ipairs(K.ALL) do
            -- never spends AP by itself: only points that are filled
            local st = S.condState(p, e, id)
            if K.locked(id) and K.ready(st, id) and (not K.apSettled or K.apSettled(st, id)) and S.levelUp(p, e, id) then done[#done + 1] = id end
        end
        S.push(p, e)
        if #done > 0 then K.toClient(p, "levelled", { list = done }) else say(p, "IGUI_RNR_Why_xp", nil, nil, true) end
    elseif command == "open" then
        local ok, why, a1 = S.openAbility(p, e, args.ab)
        if ok and K.FX and K.FX.teach then K.FX.teach(p, e) end
        S.push(p, e)
        if ok then K.toClient(p, "opened", { ab = args.ab }) else say(p, why, a1, nil, true) end
    elseif command == "equip" then
        local ok, why, a1 = S.equip(p, e, args.slot, args.ab)
        S.push(p, e)
        if not ok then say(p, why, a1, nil, true) end
    elseif S.H and S.H[command] then
        S.H[command](p, e, args)
    end
end

-- ------------------------------------------------------------------ the game's own level-up handler
-- xpUpdate.levelPerk teaches recipes and changes the Strength / Fitness
-- traits. A level that is put back must not leave those behind.
function S.wrapLevelPerk(why)
    if S.wrapped or type(xpUpdate) ~= "table" or type(xpUpdate.levelPerk) ~= "function" then return end
    if not (Events and Events.LevelPerk and Events.LevelPerk.Remove) then return end
    local orig = xpUpdate.levelPerk
    local function gate(owner, perk, level, gain)
        if gain then
            local id = K.idOf(perk)
            if id and K.isPlayer(owner) and not K.mayHave(owner, id, level) then return end
        end
        return orig(owner, perk, level, gain)
    end
    Events.LevelPerk.Remove(orig)
    xpUpdate.levelPerk = gate
    Events.LevelPerk.Add(gate)
    S.wrapped = true
    LOG("the game's level-up handler is gated (%s): no recipes or traits from a level that is held", tostring(why))
end

K.setup()
if Events then
    if Events.AddXP then Events.AddXP.Add(function(p, perk, amount) S.onAddXP(p, perk, amount) end) end
    if Events.LevelPerk then Events.LevelPerk.Add(function(p, perk, level, gain) S.onLevelPerk(p, perk, level, gain) end) end
    if Events.OnTick then Events.OnTick.Add(function() S.onTick() end) end
    if Events.EveryOneMinute then Events.EveryOneMinute.Add(function() S.sweep() end) end
    if Events.OnCharacterDeath then Events.OnCharacterDeath.Add(function(p) S.onDeath(p) end) end
    if Events.OnClientCommand then
        Events.OnClientCommand.Add(function(module, command, p, args) if module == K.NET then S.handle(p, command, args) end end)
    end
    if Events.OnGameStart then Events.OnGameStart.Add(function() S.wrapLevelPerk("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function()
        S.wrapLevelPerk("server started")
        if K.on("BetaTest") then LOG("BETA TEST is on: everyone may use the test tools") end
    end) end
end
LOG("ROCK N ROLE %s ready: %d skills, %d professions, %d abilities", K.VERSION, #K.ALL, #K.PROFS, K.countOf(K.ABILITY))

return S
