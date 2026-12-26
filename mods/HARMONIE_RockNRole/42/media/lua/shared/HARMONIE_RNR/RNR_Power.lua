--============================================================================
-- HARMONIE - ROCK N ROLE 1.17.0: abilities you notice (shared)
--
-- Many abilities gave 10 to 20 percent of something small: nobody felt them.
--   K.POWER    the numbers in use (as shown: 35 = 35 percent), by the names of
--              K.DIALS in RNR_Tune.lua. What is not listed keeps the number of
--              its profession's file. Sandbox StrongAbilities off = those files.
--   K.INSIGHT  abilities that only show something: they also teach. Whoever has
--              one gets more XP in the two skills of its profession
--              (sandbox InsightXP, percent; 0 = off).
--   K.NUMTEXT  short texts that name such a number: they say the one in use.
-- An admin's own number (Balance tab) still goes above all of this.
--============================================================================

require "HARMONIE_RNR/RNR_Tune"
local K = HARMONIE_RNR
local S, FX = K.Server, K.FX
local function LOG(fmt, ...) K.log("Power", fmt, ...) end

K.POWER = {
    -- wood, furniture, building
    ["Lumber:SAVE"] = 35, ["Lumber:EXTRA"] = 40, ["Lumber:TREES"] = 8, ["Lumber:WEAR"] = 40, ["Lumber:RUSH_SAVE"] = 80,
    ["Furniture:CARE"] = 50, ["Furniture:ROOM"] = 25, ["Furniture:MORE"] = 50,
    ["Bricklayer:FASTER"] = 40, ["Bricklayer:STRONG"] = 60, ["Bricklayer:FUEL"] = 40, ["Bricklayer:QUICK"] = 35,
    ["Contractor:SAVE"] = 40, ["Contractor:MORE"] = 35, ["Contractor:FASTER"] = 30, ["Contractor:LEFT"] = 20, ["Contractor:MOST"] = 95,
    -- guns and guards
    ["Guard:SAVE"] = 40, ["Guard:FALL"] = 35, ["Guard:CALM:share"] = 50, ["Guard:LINE:fall"] = 90, ["Guard:LINE:more"] = 4,
    ["Assault:RELOAD"] = 30, ["Assault:WALK"] = 25, ["Assault:AIM"] = 30, ["Assault:JAM"] = 50,
    ["GUN:gunner.steady_hands:aim"] = 25, ["GUN:gunner.recoil_control:recoil"] = 30, ["Gunner:CALM"] = 50,
    -- animals and traps
    ["GUN:hunter.held_breath:aim"] = 35, ["Hunter:VITAL"] = 50, ["Hunter:CLEAN_MEAT"] = 40, ["Hunter:TROPHY_MEAT"] = 60,
    ["Tracker:WIDER"] = 35, ["Tracker:EXTRA"] = 50, ["Trapper:LESS"] = 40, ["Trapper:HEAR"] = 6,
    ["Leather:SECOND"] = 35, ["Leather:BITE"] = 15, ["Leather:SCRATCH"] = 25, ["Leather:ROOM"] = 30, ["Leather:LIGHT"] = 10,
    ["Livestock:FASTER"] = 40, ["Livestock:ALL_CHANCE"] = 65, ["Livestock:CUT"] = 40, ["Livestock:PRIME"] = 60, ["Nature:BUFF:fed:save"] = 30,
    ["Rancher:FEED"] = 50, ["Rancher:GROW"] = 10, ["Rancher:STEP"] = 40,
    -- food and water
    ["GardenChef:WASTE"] = 25, ["GardenChef:LIGHT"] = 40, ["GardenChef:RICH"] = 40, ["Nature:BUFF:balance:regen"] = 50,
    ["SeafoodChef:FASTER"] = 40, ["SeafoodChef:MORE"] = 25, ["Nature:BUFF:feast:regen"] = 50,
    ["Spearfisher:SAVE"] = 35, ["Spearfisher:BIGGER"] = 40,
    -- healing and running
    ["Healer:FIND"] = 40, ["Healer:SLOW"] = 50, ["Healer:MASSAGE"] = 60,
    ["Paramedic:FASTER"] = 35, ["Paramedic:PRESS"] = 75, ["Paramedic:CALM"] = 50, ["Paramedic:AGAIN"] = 30,
    ["Courier:SAVE"] = 25, ["Courier:LIGHTER"] = 20, ["Courier:LESS"] = 50, ["Courier:WIND:back"] = 50,
    -- close fighting
    ["Spearman:SAVE"] = 30, ["Spearman:BACK"] = 70, ["Spearman:DOWN"] = 35, ["Spearman:ADD"] = 35,
    ["Assassin:AMBUSH"] = 75, ["Assassin:QUICK:share"] = 35, ["Assassin:CHAIN"] = 5,
    ["Blade:SAVE"] = 30, ["Blade:STEP"] = 5, ["Blade:RHYTHM:add"] = 60, ["Blade:DANCE:speed"] = 40,
    ["Rescue:SAVE"] = 45, ["Rescue:GEAR"] = 50, ["Rescue:HOT"] = 40, ["Rescue:QUENCH"] = 60, ["Rescue:MORE"] = 100,
    -- weapons, metal, stone
    ["Make:KEEN"] = 40, ["Make:W:fine"] = 12, ["Make:W:cut"] = 15, ["Make:W:last"] = 35, ["Make:W:edge"] = 30, ["Make:W:edgeWear"] = 50,
    ["Make:W:balLight"] = 25, ["Make:W:balSturdy"] = 35, ["Make:W:alloyLight"] = 25, ["Make:W:alloyStrong"] = 20, ["Make:W:alloyTough"] = 45, ["Make:W:hard"] = 35,
    ["Ordnance:MORE"] = 40, ["Smith:FUEL"] = 40, ["StoneKnapper:FIND"] = 40, ["StoneKnapper:EXTRA"] = 40, ["Inventor:FASTER"] = 40, ["Inventor:USES"] = 60,
    -- cars, power, clay
    ["Mechanic:FASTER"] = 35, ["Mechanic:BACK"] = 50, ["Mechanic:HEAL"] = 90, ["Engineer:SAVED"] = 25, ["Electronics:MORE"] = 40, ["Electronics:MOST"] = 5, ["Electronics:NETMOST"] = 8, ["Electronics:LIGHT_R"] = 8,
    ["Potter:FASTER"] = 40, ["Potter:MORE"] = 40, ["Potter:SLOW"] = 50, ["Potter:SLOWEST"] = 90,
    -- Lifestyle
    ["Life:STAGE"] = 8, ["Life:FEET"] = 50, ["Life:SHOW:calm"] = 8, ["Life:RALLY:give"] = 35, ["Life:BIG:save"] = 60,
    ["Life:QUICK"] = 35, ["Life:BACK"] = 50, ["Life:SPOTLESS"] = 8, ["Life:HURRY"] = 35,
    ["Life:SWEEP"] = 8, ["Life:BREATH"] = 6, ["Life:EVEN"] = 40, ["Life:COMPOSED:panic"] = 100, ["Life:COMPOSED:stress"] = 60,
    ["Life:COLORS"] = 8, ["Life:WORDS:stress"] = 60, ["Life:WORDS:sad"] = 40, ["Life:CIRCLE:calm"] = 8,
    ["Life:JOY"] = 8, ["Life:IDEA"] = 30, ["Life:LULLABY:panic"] = 80, ["Life:LULLABY:stress"] = 40, ["Life:MASTER:xp"] = 50,
}

K.INSIGHT = {}
for _, id in ipairs({
    "lumberjack.wood_sense", "furniture_maker.appraisal", "security_guard.alertness", "assault.magazine_awareness", "gunner.ballistics_check", "hunter.sign_reading",
    "tracker.footprint_reading", "tracker.trail_analysis", "trapmaker.trap_inspection", "leatherworker.leather_grading", "livestock_producer.meat_estimation",
    "rancher.farm_management", "rancher.selective_breeding", "garden_chef.nutrition_insight", "garden_chef.meal_planning", "seafood_chef.freshness_check",
    "spearfisher.water_reading", "spear_maker.spear_reach", "toolmaker.tool_inspection", "stone_knapper.stone_identification", "paramedic.emergency_sense",
    "courier.route_memory", "scout.noise_awareness", "assassin.blind_spot", "blade_instructor.blade_knowledge", "bladesmith.edge_inspection",
    "weaponsmith.damage_analysis", "metalsmith.metal_identification", "bodywork_mechanic.vehicle_diagnosis", "auto_electrician.electrical_diagnosis",
    "lighting_artisan.circuit_check", "vessel_artisan.clay_check", "kiln_builder.material_estimate", "demolition_worker.structural_inspection",
    "rescue_specialist.fire_assessment", "therapist.read_mood",
}) do K.INSIGHT[id] = true end

-- { text key = { dials in the order their old numbers stand in the text } }
K.NUMTEXT = {
    Ca_sealed_t = { "Potter:SLOWEST" }, Ca_nFine_t = { "Make:W:fine" },
    Ca_cuts_t = { "Livestock:CUT" }, Ca_mark_prem_t = { "Nature:BUFF:fed:save" }, Hud_rhythm = { "Blade:RHYTHM:add" }, Hud_quick = { "Assassin:QUICK:share" },
    Hud_buff_balance = { "Nature:BUFF:balance:regen" }, Hud_buff_feast = { "Nature:BUFF:feast:regen" }, Ca_mark_feast_t = { "Nature:BUFF:feast:regen" }, Ca_mark_balance_t = { "Nature:BUFF:balance:regen" },
    Ca_mark_light_meal_t = { "GardenChef:LIGHT" }, Pick_light_meal_t = { "GardenChef:LIGHT" }, Ca_mark_rich_meal_t = { "GardenChef:RICH" }, Pick_rich_meal_t = { "GardenChef:RICH" },
    Pick_room_t = { "Leather:ROOM" }, Pick_light_t = { "Leather:LIGHT" }, Ca_tuned_t = { "Engineer:SAVED" }, Msg_tuned = { "Engineer:SAVED" }, Ca_nEdge_t = { "Make:W:edge", "Make:W:edgeWear" },
    Ca_nAngle_cut_t = { "Make:W:cut" }, Msg_angle_cut = { "Make:W:cut" }, Ca_nAngle_last_t = { "Make:W:last" }, Msg_angle_last = { "Make:W:last" },
    Ca_nBal_light_t = { "Make:W:balLight" }, Msg_bal_swift = { "Make:W:balLight" }, Ca_nBal_sturdy_t = { "Make:W:balSturdy" }, Msg_bal_sturdy = { "Make:W:balSturdy" },
    Ca_nAlloy_light_t = { "Make:W:alloyLight" }, Pick_alloyLight_t = { "Make:W:alloyLight" }, Ca_nAlloy_strong_t = { "Make:W:alloyStrong" }, Pick_alloyStrong_t = { "Make:W:alloyStrong" },
    Ca_nAlloy_tough_t = { "Make:W:alloyTough" }, Pick_alloyTough_t = { "Make:W:alloyTough" }, Ca_nHard_t = { "Make:W:hard" }, Msg_glaze = { "Potter:MORE" }, Msg_wall = { "Bricklayer:STRONG" }, Pick_big_t = { "Furniture:MORE" },
}
-- every text goes through K.T: files read later take this one
if not K.plainT then
    K.plainT = K.T
    K.T = function(key, ...)
        local s = K.plainT(key, ...)
        local list = type(key) == "string" and key:sub(1, 9) == "IGUI_RNR_" and K.NUMTEXT[key:sub(10)] or nil
        if list then return K.numText(s, list) end
        return s
    end
end

-- ------------------------------------------------------------------ what you understand, you learn faster
function K.insight(p, id)
    local n = math.max(0, K.num("InsightXP") or 0) / 100
    if n <= 0 then return 0 end
    local share, by = 0, {}
    for abId in pairs(K.INSIGHT) do
        local a = K.ABILITY[abId]
        local pr = a and K.PROFS[a.prof]
        if pr and (pr.left == id or pr.right == id) and K.has(p, abId) then share = share + n; by[#by + 1] = abId end
    end
    return share, by
end
-- K.addingXP: what an ability adds on top is not counted again (RNR_Job_Lifestyle too)
function K.insightXP(p, perk, amount)
    amount = tonumber(amount) or 0
    if K.addingXP or S.nudging or amount <= 0 or not K.authority() or not K.isPlayer(p) then return end
    local id = K.idOf(perk)
    if not id then return end
    local share, by = K.insight(p, id)
    if share <= 0 then return end
    for _, abId in ipairs(by) do K.tally(abId, "hit") end
    K.addingXP = true
    pcall(FX.xp, p, id, amount * share)
    K.addingXP = false
    K.logOnce("insight:" .. S.key(p) .. id, "Power", "%s learns %s %.0f percent faster (logged once)", S.key(p), id, share * 100)
end
if Events and Events.AddXP then Events.AddXP.Add(function(p, perk, amount) K.insightXP(p, perk, amount) end) end
LOG("%d stronger numbers, sandbox StrongAbilities %s", K.countOf(K.POWER), tostring(K.on("StrongAbilities")))

return K.POWER
