--============================================================================
-- HARMONIE - ROCK N ROLE 1.10.0: the numbers of the abilities can be changed
-- by an admin while the server runs (shared)
--
-- What can be changed for one ability (Balance tab):
--   off    switched off for everybody        ap    its price
--   cd     cooldown in seconds               dur   how long it lasts, seconds
--   num    its own numbers, listed in DIALS below
-- The files of the professions stay the place of the normal values. A change
-- is written into the same tables they read, so it works at once; it is kept
-- with the world (ModData HARMONIE_RNR .tune) and goes to every client with
-- the state. What an ability has done to a thing already (a lined jacket, a
-- balanced axe that keeps the number itself) stays as it was made.
--
-- A dial = { where, kind, word, option }
--   where   "Blade:DANCE:speed" = K.Blade.DANCE.speed ("GUN:<ability>:aim" = FX.GUN)
--   kind    pc  a share, 0.15 shown as 15 percent    pn  a percent number
--           x   1.15 shown as 15 percent             inv 0.80 shown as 20 percent
--           n   a plain number
--   option  nt = its number is not in the description, all = more than once,
--           plus = the description says one more
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
require "HARMONIE_RNR/RNR_Server"
require "HARMONIE_RNR/RNR_Effects"
local K = HARMONIE_RNR
local S, FX = K.Server, K.FX
local function LOG(fmt, ...) K.log("Tune", fmt, ...) end

local NT = { nt = true }
K.DIALS = {
    ["lumberjack.wood_sense"] = { { "Lumber:SAVE", "pc", "save" } },
    ["lumberjack.clean_cut"] = { { "Lumber:EXTRA", "pn", "chance" } },
    ["lumberjack.timber_line"] = { { "Lumber:TREES", "n", "many" }, { "Lumber:RANGE", "n", "range" }, { "Lumber:WEAR", "pc", "wear" } },
    ["lumberjack.timber_rush"] = { { "Lumber:RUSH_SAVE", "pc", "save" } },
    ["furniture_maker.appraisal"] = { { "Furniture:CARE", "inv", "care" } },
    ["furniture_maker.interior_design"] = { { "Furniture:ROOM", "pc", "room" } },
    ["furniture_maker.masterpiece"] = { { "Furniture:MORE", "pc", "room" } },
    ["security_guard.brace"] = { { "Guard:SAVE", "pc", "save" } },
    ["security_guard.intercept"] = { { "Guard:FALL", "pn", "down" } },
    ["security_guard.composure"] = { { "Guard:CALM:need", "n", "need" }, { "Guard:CALM:range", "n", "range" }, { "Guard:CALM:share", "pc", "panic" } },
    ["security_guard.hold_the_line"] = { { "Guard:LINE:fall", "pn", "down" }, { "Guard:LINE:more", "n", "many", { plus = 1 } } },
    ["assault.combat_reload"] = { { "Assault:RELOAD", "pc", "reload" } },
    ["assault.tactical_movement"] = { { "Assault:WALK", "pc", "speed" } },
    ["assault.danger_zone"] = { { "Assault:AIM", "pc", "speed" }, { "Assault:JAM", "pc", "jam" } },
    ["assault.breach_and_clear"] = { { "Assault:RUSH", "pc", "speed" }, { "Assault:RUSH_RELOAD", "pc", "reload", NT }, { "Assault:RUSH_JAM", "pc", "jam" } },
    ["gunner.steady_hands"] = { { "GUN:gunner.steady_hands:aim", "pc", "aim" } },
    ["gunner.recoil_control"] = { { "GUN:gunner.recoil_control:recoil", "pc", "recoil" } },
    ["gunner.battle_hardened"] = { { "Gunner:CALM", "pc", "panic" } },
    ["gunner.deadeye"] = { { "GUN:gunner.deadeye:recoil", "pc", "recoil" }, { "GUN:gunner.deadeye:aim", "pc", "aim", NT } },
    ["hunter.held_breath"] = { { "Hunter:AIM_RANGE", "n", "range" }, { "GUN:hunter.held_breath:aim", "pc", "aim" } },
    ["hunter.vital_spot"] = { { "Hunter:VITAL", "pc", "dmg" }, { "Hunter:CLEAN_HITS", "n", "need" }, { "Hunter:CLEAN_MEAT", "pc", "meat" } },
    ["hunter.trophy_hunt"] = { { "Hunter:TROPHY_RANGE", "n", "range" }, { "Hunter:TROPHY_MEAT", "pc", "meat" } },
    ["tracker.footprint_reading"] = { { "Tracker:WIDER", "x", "find", { all = true } } },
    ["tracker.wildlife_map"] = { { "Tracker:HOURS", "n", "hours" } },
    ["tracker.hunting_ground"] = { { "Tracker:GROUND", "n", "range" }, { "Tracker:EXTRA", "pn", "chance" } },
    ["trapmaker.trap_inspection"] = { { "Trapper:LESS", "pn", "risk" } },
    ["trapmaker.alarm_system"] = { { "Trapper:HEAR", "n", "range" }, { "Trapper:ALARMS", "n", "many" } },
    ["trapmaker.live_capture"] = { { "Trapper:REACH", "n", "range" } },
    ["leatherworker.leather_grading"] = { { "Leather:SECOND", "pn", "chance" } },
    ["leatherworker.leather_lining"] = { { "Leather:BITE", "n", "bite" }, { "Leather:SCRATCH", "n", "scratch" } },
    ["leatherworker.masterwork_backpack"] = { { "Leather:ROOM", "pc", "room" }, { "Leather:LIGHT", "n", "light" } },
    ["livestock_producer.meat_estimation"] = { { "Livestock:FASTER", "pc", "time" } },
    ["livestock_producer.complete_harvest"] = { { "Livestock:ALL_CHANCE", "pn", "chance" } },
    ["livestock_producer.special_cuts"] = { { "Livestock:CUT", "x", "meat" } },
    ["livestock_producer.premium_meat"] = { { "Livestock:REACH", "n", "range" }, { "Livestock:PRIME", "pc", "meat" }, { "Nature:BUFF:fed:save", "pc", "save" } },
    ["rancher.farm_management"] = { { "Rancher:FEED", "x", "meat" } },
    ["rancher.farm_feed"] = { { "Rancher:NEAR", "n", "range" }, { "Rancher:GROW", "pc", "grow" } },
    ["rancher.pedigree_breeding"] = { { "Rancher:FEMALE", "n", "range" }, { "Rancher:MALE", "n", "range" }, { "Rancher:STEP", "pc", "time" } },
    ["garden_chef.nutrition_insight"] = { { "GardenChef:WASTE", "pn", "chance" } },
    ["garden_chef.diet_cooking"] = { { "GardenChef:LIGHT", "pc", "less" }, { "GardenChef:RICH", "pc", "meat" } },
    ["garden_chef.perfect_diet"] = { { "Nature:BUFF:balance:regen", "pc", "rest" } },
    ["seafood_chef.freshness_check"] = { { "SeafoodChef:FASTER", "pc", "time" } },
    ["seafood_chef.pro_kitchen"] = { { "SeafoodChef:BIG", "n", "need" }, { "SeafoodChef:MORE", "pc", "meat" } },
    ["seafood_chef.ocean_feast"] = { { "SeafoodChef:PLATES", "n", "many" }, { "Nature:BUFF:feast:regen", "pc", "rest" } },
    ["spearfisher.water_reading"] = { { "Spearfisher:SAVE", "pc", "save", { all = true } } },
    ["spearfisher.spearfishing"] = { { "Spearfisher:REACH", "n", "range" }, { "Spearfisher:COST", "pc", "cost", NT } },
    ["spearfisher.selective_catch"] = { { "Spearfisher:BIGGER", "pn", "chance" } },
    ["spearfisher.river_monster"] = { { "Spearfisher:MONSTER_SIZE", "x", "size" }, { "Spearfisher:MONSTER_NEED", "n", "need" }, { "Spearfisher:MONSTER_TRIES", "n", "tries" }, { "Spearfisher:SPOT_HOURS", "n", "hours" } },
    ["spear_maker.firm_grip"] = { { "Spearman:SAVE", "pc", "save" } },
    ["spear_maker.counter_thrust"] = { { "Spearman:BACK", "pn", "back" }, { "Spearman:DOWN", "pn", "down" } },
    ["spear_maker.keep_distance"] = { { "Spearman:ADD", "pc", "dmg" } },
    ["spear_maker.phalanx"] = { { "Spearman:LINE:more", "n", "many", { plus = 1 } }, { "Spearman:LINE:save", "pc", "save" } },
    ["toolmaker.tool_inspection"] = { { "Inventor:FASTER", "pc", "time" } },
    ["toolmaker.master_toolkit"] = { { "Inventor:USES", "n", "uses" } },
    ["stone_knapper.stone_identification"] = { { "StoneKnapper:FIND", "x", "find" } },
    ["stone_knapper.precise_knapping"] = { { "StoneKnapper:EXTRA", "pn", "chance" } },
    ["stone_knapper.geological_survey"] = { { "StoneKnapper:NEAR", "n", "near" }, { "StoneKnapper:FAR", "n", "range" } },
    ["traditional_healer.herbal_knowledge"] = { { "Healer:FIND", "x", "find" }, { "Healer:SLOW", "pc", "slow" } },
    ["traditional_healer.therapeutic_treatment"] = { { "Healer:MASSAGE", "pc", "stiff" }, { "Healer:MASSAGE_HOURS", "n", "hours" } },
    ["paramedic.swift_aid"] = { { "Paramedic:FASTER", "pc", "time" } },
    ["paramedic.pressure_bandage"] = { { "Paramedic:PRESS", "pc", "blood" } },
    ["paramedic.calm_medic"] = { { "Paramedic:CALM", "pc", "panic" }, { "Paramedic:AGAIN", "pc", "time" } },
    ["paramedic.golden_minute"] = { { "Paramedic:STOPS", "pc", "blood" } },
    ["courier.long_distance"] = { { "Courier:SAVE", "pc", "save" } },
    ["courier.parcel_packing"] = { { "Courier:LIGHTER", "n", "light" } },
    ["courier.loaded_run"] = { { "Courier:LESS", "pc", "load" } },
    ["courier.second_wind"] = { { "Courier:WIND:need", "pc", "below" }, { "Courier:WIND:back", "pc", "give" }, { "Courier:WIND:save", "pc", "save" } },
    ["scout.recon_report"] = { { "Scout:RANGE", "n", "range", NT } },
    ["scout.ghost_route"] = { { "Scout:GHOST_RANGE", "n", "range", NT } },
    ["assassin.silent_blade"] = { { "Assassin:QUIET", "n", "range", NT } },
    ["assassin.ambush"] = { { "Assassin:AMBUSH", "pc", "dmg" } },
    ["assassin.quick_recovery"] = { { "Assassin:QUICK:share", "pc", "speed" } },
    ["assassin.chain_execution"] = { { "Assassin:CHAIN", "n", "many" } },
    ["blade_instructor.wrist_control"] = { { "Blade:SAVE", "pc", "save" } },
    ["blade_instructor.flowing_cuts"] = { { "Blade:STEP", "pc", "speed" }, { "Blade:MOST", "n", "stack", NT } },
    ["blade_instructor.blade_rhythm"] = { { "Blade:RHYTHM:need", "n", "need" }, { "Blade:RHYTHM:add", "pc", "dmg" } },
    ["blade_instructor.blade_dance"] = { { "Blade:DANCE:speed", "pc", "speed" }, { "Blade:DANCE:save", "pc", "save", NT } },
    ["bladesmith.edge_inspection"] = { { "Make:KEEN", "pc", "wear" } },
    ["bladesmith.precision_sharpening"] = { { "Make:W:fine", "pc", "dmg" }, { "Sharpener:FINE", "n", "uses" } },
    ["bladesmith.edge_angle"] = { { "Make:W:cut", "pc", "dmg" }, { "Make:W:last", "pc", "wear" } },
    ["bladesmith.master_edge"] = { { "Make:W:edge", "pc", "dmg" }, { "Make:W:edgeWear", "pc", "wear" }, { "Sharpener:EDGE", "n", "uses" } },
    ["weaponsmith.damage_analysis"] = { { "Ordnance:MORE", "pc", "cond" } },
    ["weaponsmith.weapon_balance"] = { { "Make:W:balLight", "pc", "save" }, { "Make:W:balSturdy", "pc", "wear" } },
    ["weaponsmith.reforge"] = { { "Ordnance:TO", "pc", "cond" } },
    ["metalsmith.metal_identification"] = { { "Smith:FUEL", "pc", "fuel" } },
    ["metalsmith.reinforced_components"] = { { "Make:W:hard", "pc", "wear" } },
    ["metalsmith.master_alloy"] = { { "Make:W:alloyLight", "pc", "save", NT }, { "Make:W:alloyStrong", "pc", "dmg", NT }, { "Make:W:alloyTough", "pc", "wear", NT } },
    ["bodywork_mechanic.vehicle_diagnosis"] = { { "Mechanic:FASTER", "pc", "time" } },
    ["bodywork_mechanic.body_plates"] = { { "Mechanic:BACK", "pn", "cond" } },
    ["bodywork_mechanic.overhaul"] = { { "Mechanic:MOST", "n", "many" }, { "Mechanic:HEAL", "x", "cond" } },
    ["auto_electrician.power_efficiency"] = { { "Engineer:SAVED", "pc", "fuel" } },
    ["lighting_artisan.circuit_check"] = { { "Electronics:MORE", "pc", "chance" } },
    ["lighting_artisan.sensor_assembly"] = { { "Electronics:MOST", "n", "many" }, { "Electronics:HEAR", "n", "range", NT } },
    ["lighting_artisan.automation"] = { { "Electronics:LIGHT_R", "n", "range" } },
    ["lighting_artisan.surveillance_network"] = { { "Electronics:NETMOST", "n", "many" } },
    ["vessel_artisan.clay_check"] = { { "Potter:FASTER", "pc", "time" } },
    ["vessel_artisan.glazing"] = { { "Potter:MORE", "pc", "room" } },
    ["vessel_artisan.sealed_container"] = { { "Potter:SLOW", "pc", "slow" } },
    ["vessel_artisan.eternal_seal"] = { { "Potter:SLOWEST", "pc", "slow" } },
    ["kiln_builder.material_estimate"] = { { "Bricklayer:FASTER", "pc", "time" } },
    ["kiln_builder.reinforced_wall"] = { { "Bricklayer:STRONG", "pc", "strong" } },
    ["kiln_builder.industrial_furnace"] = { { "Bricklayer:FUEL", "pc", "fuel" }, { "Bricklayer:QUICK", "pc", "time" } },
    ["demolition_worker.structural_inspection"] = { { "Contractor:SAVE", "pc", "save" } },
    ["demolition_worker.selective_demolition"] = { { "Contractor:MORE", "pc", "chance" } },
    ["demolition_worker.site_management"] = { { "Contractor:FASTER", "pc", "time" }, { "Contractor:LEFT", "pn", "chance" } },
    ["demolition_worker.controlled_demolition"] = { { "Contractor:MOST", "pn", "part" }, { "Contractor:BLAST", "pc", "time", NT } },
    ["rescue_specialist.demolition"] = { { "Rescue:SAVE", "pc", "save" } },
    ["rescue_specialist.firefighter_gear"] = { { "Rescue:GEAR", "pc", "harm" }, { "Rescue:HOT", "pc", "save" } },
    ["rescue_specialist.escape_route"] = { { "Rescue:MORE", "pc", "doors" }, { "Rescue:QUENCH", "pc", "time" } },
    ["rescue_specialist.last_stand"] = { { "Rescue:STAND:fire", "pc", "harm" }, { "Rescue:STAND:save", "pc", "save" } },
    ["performer.joy_of_stage"] = { { "Life:STAGE", "n", "calm" } },
    ["performer.light_feet"] = { { "Life:FEET", "pc", "save" } },
    ["performer.street_show"] = { { "Life:SHOW:range", "n", "range" }, { "Life:SHOW:calm", "n", "calm" } },
    ["performer.rally"] = { { "Life:RALLY:range", "n", "range" }, { "Life:RALLY:give", "pc", "give" } },
    ["performer.big_show"] = { { "Life:BIG:range", "n", "range" }, { "Life:BIG:save", "pc", "save" } },
    ["housekeeper.quick_broom"] = { { "Life:QUICK", "pc", "time" }, { "Life:BACK", "pc", "save" } },
    ["housekeeper.spotless_mood"] = { { "Life:SPOTLESS", "n", "calm" } },
    ["housekeeper.hurry_up"] = { { "Life:HURRY", "pc", "time" } },
    ["housekeeper.cleaning_storm"] = { { "Life:STORM", "n", "range" } },
    ["temple_kid.calm_sweeping"] = { { "Life:SWEEP", "n", "calm" } },
    ["temple_kid.deep_breath"] = { { "Life:BREATH", "pc", "give" } },
    ["temple_kid.even_temper"] = { { "Life:EVEN", "pc", "stress" } },
    ["temple_kid.composed_mind"] = { { "Life:COMPOSED:panic", "n", "calmPanic" }, { "Life:COMPOSED:stress", "n", "calmStress" } },
    ["therapist.soothing_colors"] = { { "Life:COLORS", "n", "calm" }, { "Life:CIRCLE:range", "n", "range" }, { "Life:CIRCLE:calm", "n", "calm" } },
    ["therapist.kind_words"] = { { "Life:WORDS:range", "n", "range" }, { "Life:WORDS:stress", "n", "calmStress" }, { "Life:WORDS:sad", "n", "calmSad" } },
    ["therapist.group_session"] = { { "Life:GROUP", "n", "range" } },
    ["artist.joyful_work"] = { { "Life:JOY", "n", "calm" } },
    ["artist.inspiration"] = { { "Life:IDEA", "pc", "xp" } },
    ["artist.lullaby"] = { { "Life:LULLABY:range", "n", "range" }, { "Life:LULLABY:panic", "n", "calmPanic" }, { "Life:LULLABY:stress", "n", "calmStress" } },
    ["artist.masterwork"] = { { "Life:MASTER:range", "n", "range" }, { "Life:MASTER:xp", "pc", "xp" } },
    -- 1.18.0: the ultimates to survive with
    ["lumberjack.felling_swing"] = { { "Survive:AXE:range", "n", "range" }, { "Survive:AXE:save", "pc", "save" } },
    ["furniture_maker.barricade_rush"] = { { "Survive:BOARD:range", "n", "range" }, { "Survive:BOARD:each", "n", "many" }, { "Survive:BOARD:most", "n", "uses" } },
    ["hunter.predator_instinct"] = { { "Survive:HUNT:dmg", "pc", "dmg" } },
    ["tracker.lost_trail"] = { { "Survive:TRAIL:range", "n", "range" }, { "Survive:TRAIL:near", "n", "near" }, { "Survive:TRAIL:save", "pc", "save" }, { "Survive:TRAIL:speed", "pc", "speed" } },
    ["trapmaker.snare_field"] = { { "Survive:SNARE:range", "n", "range" } },
    ["leatherworker.thick_hide"] = { { "Survive:HIDE:range", "n", "range" }, { "Survive:HIDE:many", "n", "many" } },
    ["livestock_producer.cleaver_frenzy"] = { { "Survive:CLEAVER:dmg", "pc", "dmg" }, { "Survive:CLEAVER:give", "pc", "give" } },
    ["rancher.stampede"] = { { "Survive:HERD:range", "n", "range" }, { "Survive:HERD:speed", "pc", "speed" } },
    ["garden_chef.field_ration"] = { { "Survive:RATION:range", "n", "range" }, { "Survive:RATION:food", "n", "less" }, { "Survive:RATION:give", "pc", "give" } },
    ["seafood_chef.hot_broth"] = { { "Survive:BROTH:range", "n", "range" }, { "Survive:BROTH:sleep", "n", "rest" }, { "Survive:BROTH:give", "pc", "give" } },
    ["spearfisher.harpoon"] = { { "Survive:HARPOON:range", "n", "range" } },
    ["toolmaker.quick_fix"] = { { "Survive:FIX:give", "pc", "cond" } },
    ["stone_knapper.flint_shower"] = { { "Survive:FLINT:many", "n", "many" }, { "Survive:FLINT:range", "n", "range" }, { "Survive:FLINT:down", "pn", "down" } },
    ["traditional_healer.smelling_salts"] = { { "Survive:SALTS:range", "n", "range" }, { "Survive:SALTS:pain", "n", "less" }, { "Survive:SALTS:give", "pc", "give" } },
    ["bladesmith.razor_edge"] = { { "Survive:RAZOR:many", "n", "many" } },
    ["weaponsmith.overdrive"] = { { "Survive:DRIVE:range", "n", "range" }, { "Survive:DRIVE:dmg", "pc", "dmg" } },
    ["metalsmith.iron_body"] = { { "Survive:IRON:range", "n", "range" }, { "Survive:IRON:save", "pc", "save" } },
    ["bodywork_mechanic.getaway"] = { { "Survive:CAR:power", "pc", "load" }, { "Survive:CAR:engine", "pn", "cond" } },
    ["auto_electrician.shock_wave"] = { { "Survive:SHOCK:range", "n", "range" } },
    ["lighting_artisan.blinding_flash"] = { { "Survive:FLASH:range", "n", "range" }, { "Survive:FLASH:near", "n", "near" } },
    ["vessel_artisan.smoke_pot"] = { { "Survive:SMOKE:range", "n", "range" }, { "Survive:SMOKE:near", "n", "near" } },
    ["kiln_builder.firebreak"] = { { "Survive:FIRE:range", "n", "range", { all = true } }, { "Survive:FIRE:near", "n", "near" } },
    ["demolition_worker.ground_slam"] = { { "Survive:SLAM:range", "n", "range" } },
    ["housekeeper.clean_sweep"] = { { "Survive:SWEEP:many", "n", "many" }, { "Survive:SWEEP:range", "n", "range" } },
    ["temple_kid.still_mind"] = { { "Life:STILL:save", "pc", "save" }, { "Life:STILL:range", "n", "range" }, { "Life:STILL:near", "n", "near" } },
    ["therapist.steady_heart"] = { { "Life:STEADY:slow", "pc", "slow" }, { "Life:STEADY:range", "n", "range" } },
    ["therapist.calm_storm"] = { { "Survive:CALM:range", "n", "range" }, { "Survive:CALM:save", "pc", "save" } },
    ["artist.anthem"] = { { "Survive:SONG:range", "n", "range" }, { "Survive:SONG:give", "pc", "give" }, { "Survive:SONG:dmg", "pc", "dmg" } },
}
-- a length that other code reads too; a massage has a fixed one
local LINK = { ["auto_electrician.emergency_grid"] = "Engineer:GRID:sec", ["paramedic.golden_minute"] = "Paramedic:HOLD", ["tracker.hunting_ground"] = "Tracker:GROUND_SEC" }
local NO_DUR = { ["traditional_healer.therapeutic_treatment"] = true }
-- parts of something: 95 percent at most, or the thing would cost nothing at all
local PART = { save = true, wear = true, care = true, panic = true, reload = true, aim = true, recoil = true, time = true, slow = true, blood = true, harm = true, fuel = true, less = true, stiff = true, stress = true, load = true, below = true, give = true, cost = true, part = true, cond = true }

-- ------------------------------------------------------------------ where a number lives
local function place(where)
    local list = {}
    for w in where:gmatch("[^:]+") do list[#list + 1] = w end
    local t = list[1] == "GUN" and FX.GUN or K[list[1]]
    for i = 2, #list - 1 do t = type(t) == "table" and t[list[i]] or nil end
    if type(t) ~= "table" or type(t[list[#list]]) ~= "number" then return nil end
    return t, list[#list]
end
local function round(v) return math.floor(v + 0.5) end
local function shown(kind, v)
    if kind == "pc" then return round(v * 100) elseif kind == "x" then return round((v - 1) * 100) elseif kind == "inv" then return round((1 - v) * 100) end
    return v
end
local function raw(kind, n)
    if kind == "pc" then return n / 100 elseif kind == "x" then return 1 + n / 100 elseif kind == "inv" then return 1 - n / 100 end
    return n
end
-- an ability of a circle, whether its mod is there or not
function K.ofCircle(abId)
    for _, list in pairs(K.CIRCLE_PROFS or {}) do
        for _, pr in ipairs(list) do for _, a in ipairs(pr.abilities) do if a.id == abId then return true end end end
    end
    return false
end
-- the normal value of a dial: the strong one (RNR_Power.lua), or the one of its file
local function level(d)
    local n = K.on("StrongAbilities") and K.POWER and K.POWER[d[1]] or nil
    d.def, d.base = n or d.text, n and raw(d[2], n) or d.file
    n = d.def
    d.min = d.pct and 0 or 1
    d.max = d.pct and ((d[2] == "pn" and 100) or (PART[d[3]] and 95) or 300) or math.max(10, n * 4)
    d.step = d.pct and (n >= 20 and 5 or 1) or (n >= 30 and 5 or 1)
end
-- the normal values, read once before anything is changed
local function setup()
    if K.dialSet then return end
    K.dialSet = {}
    for abId, list in pairs(K.DIALS) do
        for _, d in ipairs(list) do
            local t, key = place(d[1])
            local life = not K.ABILITY[abId] and K.ofCircle(abId)
            if life then         -- the mod of its circle is not there (yet): K.newDials looks again
            elseif d.t then K.dialSet[d[1]] = d      -- seen before anything was changed: keeps its normal value
            elseif not K.ABILITY[abId] or not t then K.logOnce("dial:" .. d[1], "Tune", "the number %s of %s is not there -- it cannot be changed", d[1], abId)
            else
                local n = shown(d[2], t[key])
                local pct = d[2] ~= "n"
                -- text = the number the description was written with
                d.ab, d.t, d.key, d.file, d.text = abId, t, key, t[key], n
                d.pct = pct
                level(d)
                K.dialSet[d[1]] = d
            end
        end
    end
    for abId, d in pairs(FX.DEF) do d.cd0, d.dur0 = d.cd0 or d.cd, d.dur0 or d.dur end
end
-- a circle came with abilities of its own: their numbers too
function K.newDials()
    K.dialSet = nil
    K.applyTune(K.tune)
end
function K.dials(abId)
    setup()
    local out = {}
    for _, d in ipairs(K.DIALS[abId] or {}) do if d.t then out[#out + 1] = d end end
    return out
end
-- the number as people see it: now
function K.dialNow(d) return K.tune.num[d[1]] or d.def end

-- ------------------------------------------------------------------ the changes
local function empty() return { v = 0, off = {}, cd = {}, dur = {}, ap = {}, num = {} } end
K.tune = K.tune or empty()
function K.abOff(abId) return K.tune.off[abId] == true end
function K.tuned(abId)
    local t = K.tune
    if t.off[abId] or t.cd[abId] or t.dur[abId] or t.ap[abId] then return true end
    for _, d in ipairs(K.DIALS[abId] or {}) do if t.num[d[1]] then return true end end
    return false
end
local function put(d, n) d.t[d.key] = n and raw(d[2], n) or d.base end
-- everything back to normal, then the changes on top
function K.applyTune(t)
    setup()
    local new = empty()
    for k in pairs(new) do if type(t) == "table" and t[k] ~= nil then new[k] = t[k] end end
    K.tune = new
    K.descOf = {}
    for where, d in pairs(K.dialSet) do level(d); put(d, new.num[where]) end
    for abId, d in pairs(FX.DEF) do
        d.cd, d.dur = new.cd[abId] or d.cd0, new.dur[abId] or d.dur0
        if LINK[abId] then
            local at, key = place(LINK[abId])
            if at then at[key] = d.dur end
        end
    end
end
-- the world's own changes (after loading)
function S.loadTune(why)
    if not K.authority() then return end
    local d = S.store()
    d.tune = d.tune or empty()
    K.applyTune(d.tune)
    S.tuneFrom = d
    local n = 0
    for _, k in ipairs({ "off", "cd", "dur", "ap", "num" }) do n = n + K.countOf(d.tune[k]) end
    LOG("%d changed number(s) of abilities in use (%s)", n, tostring(why))
end
-- limits of one change: min, max, step, normal (nil: it cannot be changed)
function K.tuneSpan(what, abId, where)
    setup()
    local a, d = K.ABILITY[abId], FX.DEF[abId]
    if not a or not d then return nil end
    if what == "ap" then return 0, 100000, 50, math.floor(K.num("APAbility" .. a.step)) end
    if what == "cd" and (d.cd0 or 0) > 0 then return 0, 14400, d.cd0 >= 600 and 60 or 10, d.cd0 end
    if what == "dur" and (d.dur0 or 0) > 0 and not d.hideDur and not NO_DUR[abId] then return 1, math.max(60, d.dur0 * 4), d.dur0 >= 120 and 30 or 1, d.dur0 end
    if what == "num" then
        local q = K.dialSet[where or ""]
        if q and q.ab == abId then return q.min, q.max, q.step, q.def end
    end
    return nil
end
function K.tuneNow(what, abId, where)
    local _, _, _, def = K.tuneSpan(what, abId, where)
    return K.tune[what][what == "num" and where or abId] or def
end
-- everyone who is online gets the new numbers with the next state
local function spread()
    for _, x in ipairs(S.players()) do
        local e = S.entry(x)
        if e then S.push(x, e) end
    end
end
S.RAW = S.RAW or {}
S.RAW.tune = function(p, args)
    local abId, what, where = args.ab, tostring(args.what), args.where
    if not K.ABILITY[abId] then return false end
    if S.tuneFrom ~= S.store() then S.loadTune("first change") end
    local t = S.store().tune
    local was, now
    if what == "reset" then
        t.off[abId], t.cd[abId], t.dur[abId], t.ap[abId] = nil, nil, nil, nil
        for _, d in ipairs(K.dials(abId)) do t.num[d[1]] = nil end
        now = "normal"
    elseif what == "off" then
        was, now = K.abOff(abId) and "off" or "on", args.n and "off" or "on"
        t.off[abId] = args.n and true or nil
        -- one that runs ends the normal way at the next second
        for _, list in pairs(FX.on) do if args.n and list[abId] then list[abId].till = 0 end end
    elseif what == "ap" or what == "cd" or what == "dur" or what == "num" then
        local min, max, _, def = K.tuneSpan(what, abId, where)
        if not min then return false end
        local key = what == "num" and where or abId
        local n = args.n ~= nil and tonumber(args.n) or nil
        if args.n ~= nil and (not n or n ~= n) then return false end
        was = K.tuneNow(what, abId, where)
        if n then n = math.max(min, math.min(max, math.floor(n + 0.5))) end
        t[what][key] = n ~= nil and n ~= def and n or nil
        now = t[what][key] or def
    else return false end
    if was ~= nil and was == now then return true end
    t.v = (t.v or 0) + 1
    K.applyTune(t)
    -- what was counted so far belongs to the old numbers
    if S.statsCut then S.statsCut(abId) end
    LOG("%s changed %s: %s%s %s -> %s", K.nameOf(p), abId, what, where and " " .. tostring(where) or "", tostring(was), tostring(now))
    K.ev("balance", p, abId, nil, now, what .. (where and " " .. tostring(where) or "") .. " was " .. tostring(was))
    spread()
    return true
end
K.addAbilityCondition({ id = "off", text = "IGUI_RNR_Cond_off", check = function(st, a)
    if K.abOff(a.id) then return false end
    return nil
end })

-- ------------------------------------------------------------------ descriptions say the numbers of now
K.descOf = {}
function K.desc(abId)
    local key = "IGUI_RNR_D_" .. tostring(K.MERGED[abId] or abId):gsub("%.", "_")
    if not K.descOf[abId] then
        local s = K.descWith(abId, K.T(key))
        -- one that only shows something teaches as well (RNR_Power.lua)
        local a = K.ABILITY[abId]
        local pr = a and K.INSIGHT and K.INSIGHT[abId] and K.PROFS[a.prof]
        local n = pr and math.floor((K.num("InsightXP") or 0) + 0.5) or 0
        if n > 0 then s = s .. " " .. K.T("IGUI_RNR_Insight", tostring(n), K.skillName(pr.left), K.skillName(pr.right)) end
        K.descOf[abId] = s
    end
    return K.descOf[abId]
end
-- a short text that names numbers of some dials (K.NUMTEXT)
function K.numText(s, list)
    for _, where in ipairs(list) do
        local d = K.dialSet and K.dialSet[where]
        local now = d and d.t and K.dialNow(d)
        if now and now ~= d.text then
            local from, to = string.format("%.0f", d.text) .. (d.pct and "%" or ""), string.format("%.0f", now) .. (d.pct and "%" or "")
            local a, b = s:find(from, 1, true)
            if a then s = s:sub(1, a - 1) .. to .. s:sub(b + 1) end
        end
    end
    return s
end
-- each dial takes the first number of its value (and kind) that no other took
-- -> the text, the list of dials whose number was not found
function K.descWith(abId, s)
    local parts, at = {}, 1
    while true do
        local a, b = s:find("%d+", at)
        if not a then break end
        parts[#parts + 1] = { s:sub(at, a - 1) }
        parts[#parts + 1] = { s:sub(a, b), n = tonumber(s:sub(a, b)), pct = s:sub(b + 1, b + 1) == "%" }
        at = b + 1
    end
    parts[#parts + 1] = { s:sub(at) }
    local miss = {}
    local function swap(from, to, pct, all)
        local hit = false
        for _, q in ipairs(parts) do
            if q.n == from and q.pct == pct and not q.used and (all or not hit) then q.used, hit = true, true; q[1] = string.format(to == math.floor(to) and "%.0f" or "%.1f", to) end
        end
        return hit
    end
    for _, d in ipairs(K.dials(abId)) do
        local o = d[4] or {}
        local plus = o.plus or 0
        if not o.nt and not swap(d.text + plus, K.dialNow(d) + plus, d.pct, o.all) then miss[#miss + 1] = d[1] end
    end
    if abId == "blade_instructor.flowing_cuts" and K.Blade then
        local a, b = K.dialSet["Blade:STEP"], K.dialSet["Blade:MOST"]
        swap(a.text * b.text, K.dialNow(a) * K.dialNow(b), true)
    end
    local _, _, _, sec = K.tuneSpan("dur", abId)
    if sec then
        local now = K.tuneNow("dur", abId)
        if not swap(sec, now, false) and sec % 60 == 0 then swap(sec / 60, now / 60, false) end
    end
    local out = {}
    for i, q in ipairs(parts) do out[i] = q[1] end
    return table.concat(out), miss
end

if Events then
    if Events.OnInitGlobalModData then Events.OnInitGlobalModData.Add(function() S.loadTune("world loaded") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() S.loadTune("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() S.loadTune("server started") end) end
end

return K.tune
