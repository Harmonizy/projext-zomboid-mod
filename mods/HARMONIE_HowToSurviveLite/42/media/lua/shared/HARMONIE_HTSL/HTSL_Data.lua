--============================================================================
-- How to Survive LITE: illnesses and medicines (shared, data only)
--
-- MEDS[group] = one medicine as the player thinks of it, whatever the item:
--   items   vanilla item types that count as it (checked against
--           mods/_VanillaReference_B42/items_index.txt)
--   course  { need = doses, every = hours between them }; none = works at once
--   menu    true: gets the right-click "Use as medicine" (herbs, things you
--           put on the skin). Without it: eat / take it the normal way.
--   noEat   eating it is not using it (maggots)
--   keep    not used up (a plush toy)
--   everyday  the right-click shows only while it would help
--
-- ILLS[id]: option = sandbox switch, moodle, down = gauge lost per hour once
-- the cause is gone (default GAUGE_DOWN); stages[n]:
--   level   moodle level 1 - 4
--   worsen  hours until the next stage (none = the last one)
--   rest    hours of rest that heal it (none = never by itself)
--   how     what counts as rest (HTSL_Server S.REST): sleep (default), air,
--           clean, nocaf, nopills, rad, aid = only the home remedies
--   cure    { group = true }: any ONE of them heals
--   aid     { group = hours }: home remedies -- each counts as that much
--           rest, once per AID_GAP hours
--   fx      stamina = ceiling 0..1; health = the health ceiling falls this
--           much per hour; more = { STAT = added per hour }; least = { STAT =
--           never below }; noise = { every = hours, radius = tiles, 0 = words }
--           (FATIGUE HUNGER THIRST STRESS are 0..1, the others 0..100)
--============================================================================
require "HARMONIE_HTSL/HTSL_Core"
local H = HARMONIE_HTSL

H.DONE_HOURS = 24      -- a finished course keeps working this long
H.GUARD_HOURS = 24     -- no relapse this long after getting well
H.AID_GAP = 6
H.GAUGE_DOWN = 10      -- cause gauge per hour once the cause is gone

local function course(need, every) return { need = need, every = every } end
-- the order is the order in the words of a moodle
H.MED_ORDER = { "antibiotic", "garlic", "antidep", "sleeping", "beta", "mallow", "lemongrass", "charcoal", "disinfect", "wipes",
    "poultice", "warmcup", "honey", "liquor", "maggots", "bland", "milk", "pumpkinseed", "onion", "soap", "coldpack", "chocolate",
    "plush", "calmherb", "coffee", "tobacco", "seaweed" }
H.MEDS = {
    -- courses
    antibiotic = { items = { "Base.Antibiotics" }, course = course(4, 8) },
    garlic = { items = { "Base.WildGarlic2", "Base.WildGarlicDried", "Base.Garlic" }, course = course(6, 8), menu = true },
    antidep = { items = { "Base.PillsAntiDep" }, course = course(6, 12) },
    sleeping = { items = { "Base.PillsSleepingTablets" }, course = course(3, 24) },
    beta = { items = { "Base.PillsBeta" }, course = course(6, 12) },
    -- work at once
    mallow = { items = { "Base.CommonMallow", "Base.CommonMallowDried" }, menu = true },
    lemongrass = { items = { "Base.LemonGrass" }, menu = true },
    charcoal = { items = { "Base.Charcoal", "Base.CharcoalCrafted" }, menu = true, everyday = true },
    disinfect = { items = { "Base.Disinfectant" }, menu = true },
    wipes = { items = { "Base.AlcoholWipes", "Base.AlcoholedCottonBalls" }, menu = true },
    poultice = { items = { "Base.WildGarlicCataplasm" }, menu = true },
    -- home remedies
    warmcup = { items = { "Base.Lemon", "Base.Orange", "Base.SoupBowl", "Base.SoupBowlClay",
        "Base.HotDrink", "Base.HotDrinkWhite", "Base.HotDrinkTumbler", "Base.HotDrinkTea",
        "Base.HotDrinkRed", "Base.HotDrinkSpiffo", "Base.HotDrinkClay", "Base.HotDrinkMetal", "Base.HotDrinkTeaCeramic",
        "Base.HotDrinkCopper", "Base.HotDrinkGold", "Base.HotDrinkSilver" } },
    honey = { items = { "Base.Honey" }, menu = true, everyday = true },
    liquor = { items = { "Base.Vodka", "Base.Whiskey", "Base.Gin", "Base.Rum", "Base.Brandy", "Base.Tequila", "Base.Scotch" }, menu = true, everyday = true },
    maggots = { items = { "Base.Maggots" }, menu = true, noEat = true },
    bland = { items = { "Base.RiceBowl", "Base.RiceBowlClay", "Base.Banana", "Base.Crackers", "Base.Yoghurt", "Base.GingerRoot",
        "Base.GingerPickled", "Base.MintHerb", "Base.MintHerbDried" }, menu = true, everyday = true },
    milk = { items = { "Base.Milk", "Base.Milk_Personalsized", "Base.CannedMilkOpen" }, menu = true, everyday = true },
    pumpkinseed = { items = { "Base.PumpkinSeed" } },
    onion = { items = { "Base.Onion" } },
    soap = { items = { "Base.Soap2", "Base.Vinegar2", "Base.Vinegar_Jug" }, menu = true, everyday = true, noEat = true },
    coldpack = { items = { "Base.Coldpack" }, menu = true },
    chocolate = { items = { "Base.Chocolate" } },
    plush = { items = { "Base.Spiffo", "Base.SpiffoBig" }, menu = true, everyday = true, keep = true },
    calmherb = { items = { "Base.Chamomile", "Base.ChamomileDried", "Base.Lavender", "Base.LavenderPetalsDried" }, menu = true },
    coffee = { items = { "Base.Coffee2" } },
    tobacco = { items = { "Base.CigaretteSingle", "Base.CigaretteRolled", "Base.TobaccoChewing" }, menu = true, everyday = true },
    seaweed = { items = { "Base.Seaweed" } },
}

H.ILL_ORDER = { "respiratory", "wound", "gut", "toxin", "corpse", "parasite", "scabies", "tetanus", "concussion", "delirium",
    "insomnia", "painkiller", "radiation" }
H.ILLS = {
    respiratory = { option = "Respiratory", moodle = "HTSL_Respiratory", stages = {
        { level = 1, worsen = 36, rest = 12, cure = { mallow = true, antibiotic = true, garlic = true }, aid = { warmcup = 3, honey = 3 },
          fx = { stamina = 0.85, more = { FATIGUE = 0.01 }, noise = { every = 1.5, radius = 12 } } },
        { level = 3, cure = { antibiotic = true, garlic = true },
          fx = { stamina = 0.55, health = 3, more = { FATIGUE = 0.025 }, noise = { every = 1, radius = 18 } } },
    } },
    wound = { option = "Wound", moodle = "HTSL_Wound", stages = {
        { level = 1, worsen = 24, rest = 24, how = "aid", cure = { disinfect = true, wipes = true, poultice = true, antibiotic = true, garlic = true },
          aid = { honey = 8, liquor = 8, maggots = 12 }, fx = { least = { PAIN = 15 } } },
        { level = 2, worsen = 36, cure = { antibiotic = true, garlic = true },
          fx = { stamina = 0.75, health = 1, more = { FATIGUE = 0.01 }, least = { PAIN = 30 } } },
        { level = 4, cure = { antibiotic = true }, fx = { stamina = 0.5, health = 4, more = { FATIGUE = 0.02 }, least = { PAIN = 45 } } },
    } },
    gut = { option = "Gut", moodle = "HTSL_Gut", down = 2, stages = {
        { level = 1, worsen = 24, rest = 14, cure = { lemongrass = true, antibiotic = true, garlic = true }, aid = { bland = 4 },
          fx = { stamina = 0.85, more = { THIRST = 0.03, HUNGER = 0.02 } } },
        { level = 2, worsen = 36, cure = { antibiotic = true, garlic = true }, aid = { bland = 4 },
          fx = { stamina = 0.75, health = 1, more = { THIRST = 0.045, HUNGER = 0.025, FATIGUE = 0.01 }, least = { PAIN = 15 } } },
        { level = 4, cure = { antibiotic = true, garlic = true },
          fx = { stamina = 0.55, health = 3, more = { THIRST = 0.06, HUNGER = 0.03, FATIGUE = 0.015 }, least = { PAIN = 30 } } },
    } },
    toxin = { option = "Toxin", moodle = "HTSL_Toxin", stages = {
        { level = 2, worsen = 12, rest = 12, how = "air", cure = { charcoal = true, lemongrass = true }, aid = { milk = 4 },
          fx = { stamina = 0.7, more = { THIRST = 0.02 } } },
        { level = 4, cure = { charcoal = true }, fx = { stamina = 0.45, health = 5, more = { FATIGUE = 0.03, THIRST = 0.03 } } },
    } },
    corpse = { option = "Corpse", moodle = "HTSL_Corpse", stages = {
        { level = 1, worsen = 18, rest = 8, how = "air", cure = { garlic = true }, fx = { stamina = 0.85, least = { UNHAPPINESS = 20 } } },
        { level = 3, cure = { garlic = true }, fx = { stamina = 0.6, health = 2, more = { FATIGUE = 0.02 }, least = { UNHAPPINESS = 40 } } },
    } },
    parasite = { option = "Parasite", moodle = "HTSL_Parasite", down = 1, stages = {
        { level = 1, worsen = 72, rest = 24, how = "aid", cure = { garlic = true }, aid = { pumpkinseed = 6, onion = 3 }, fx = { more = { HUNGER = 0.03 } } },
        { level = 3, cure = { garlic = true }, fx = { stamina = 0.7, health = 1, more = { HUNGER = 0.06, FATIGUE = 0.015 } } },
    } },
    scabies = { option = "Scabies", moodle = "HTSL_Scabies", down = 2, stages = {
        { level = 1, worsen = 72, rest = 36, how = "clean", cure = { disinfect = true }, aid = { soap = 6 }, fx = { least = { STRESS = 0.2 } } },
        { level = 2, rest = 72, how = "clean", cure = { disinfect = true }, aid = { soap = 6 },
          fx = { more = { FATIGUE = 0.015 }, least = { STRESS = 0.4, UNHAPPINESS = 30, PAIN = 10 } } },
    } },
    tetanus = { option = "Tetanus", moodle = "HTSL_Tetanus", down = 1, stages = {
        { level = 2, worsen = 24, cure = { antibiotic = true }, fx = { stamina = 0.85, least = { PAIN = 15 } } },
        { level = 3, worsen = 36, cure = { antibiotic = true }, fx = { stamina = 0.6, health = 1, least = { PAIN = 35 } } },
        { level = 4, cure = { antibiotic = true }, fx = { stamina = 0.35, health = 5, least = { PAIN = 60 } } },
    } },
    concussion = { option = "Concussion", moodle = "HTSL_Concussion", stages = {
        { level = 2, worsen = 48, rest = 12, cure = {}, aid = { coldpack = 4 }, fx = { stamina = 0.8, more = { FATIGUE = 0.02 }, least = { PAIN = 20 } } },
        { level = 3, rest = 24, cure = {}, aid = { coldpack = 4 }, fx = { stamina = 0.6, more = { FATIGUE = 0.035 }, least = { PAIN = 35 } } },
    } },
    delirium = { option = "Delirium", moodle = "HTSL_Delirium", down = 4, stages = {
        { level = 2, worsen = 60, rest = 24, cure = { antidep = true }, aid = { chocolate = 4, warmcup = 3, plush = 3 },
          fx = { least = { STRESS = 0.3 }, noise = { every = 4, radius = 0 } } },
        { level = 4, cure = { antidep = true }, fx = { stamina = 0.75, least = { STRESS = 0.55, PANIC = 30 }, noise = { every = 2, radius = 10 } } },
    } },
    insomnia = { option = "Insomnia", moodle = "HTSL_Insomnia", down = 4, stages = {
        { level = 1, worsen = 72, rest = 48, how = "nocaf", cure = { sleeping = true }, aid = { calmherb = 8, milk = 5 },
          fx = { more = { FATIGUE = 0.015 }, least = { STRESS = 0.15 } } },
        { level = 3, rest = 96, how = "nocaf", cure = { sleeping = true }, aid = { calmherb = 8, milk = 5 },
          fx = { stamina = 0.7, more = { FATIGUE = 0.035 }, least = { STRESS = 0.3 } } },
    } },
    painkiller = { option = "Painkiller", moodle = "HTSL_Painkiller", down = 1.5, stages = {
        { level = 2, worsen = 72, rest = 72, how = "nopills", cure = { beta = true }, aid = { coffee = 6, tobacco = 6 },
          fx = { stamina = 0.85, least = { PAIN = 15, STRESS = 0.25 } } },
        { level = 3, rest = 120, how = "nopills", cure = { beta = true }, aid = { coffee = 6, tobacco = 6 },
          fx = { stamina = 0.65, least = { PAIN = 35, STRESS = 0.5, UNHAPPINESS = 40 } } },
    } },
    -- only with the mod THIS WORLD IS DIE: nothing else is radioactive
    radiation = { option = "Radiation", moodle = "HTSL_Radiation", down = 3, stages = {
        { level = 2, worsen = 36, rest = 24, how = "rad", cure = { charcoal = true }, aid = { seaweed = 6, milk = 4, liquor = 3 },
          fx = { stamina = 0.75, more = { FATIGUE = 0.015, THIRST = 0.02 }, least = { UNHAPPINESS = 20 } } },
        { level = 4, cure = { antibiotic = true },
          fx = { stamina = 0.45, health = 4, more = { FATIGUE = 0.03, THIRST = 0.03 }, least = { PAIN = 25, UNHAPPINESS = 40 } } },
    } },
}

H.medOf = {}
for _, g in ipairs(H.MED_ORDER) do
    for _, ft in ipairs(H.MEDS[g].items) do H.medOf[ft] = g end
end
return H
