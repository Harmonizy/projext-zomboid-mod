--============================================================================
-- How to Survive LITE: the illnesses and what treats them. A new one is a row
-- here plus its texts (tools/texts_htsl.py) and a picture (tools/gen_htsl_art.py).
--
-- ILLS[chain]: one cause gauge (0 - 100, a Modern Status bar) and the
-- illnesses that follow from it. Every stage is an illness of its OWN, called
-- "<chain>_<n>": it starts when the one before ran out of time untreated, and
-- the one before stays.
--   option  sandbox switch      down   gauge lost per hour without the cause
--   how     what counts as rest (HTSL_Server S.REST)
--   noise   which relief makes the noise quieter: cough / talk
--   stages[n]:
--     level  moodle level 1 - 4      hours  how long it lasts
--     rest   hours taken off per hour of rest (counts as treatment; 1
--            = just enough to be "treated" if it never stops; 2 = can start late)
--     fx     stamina = ceiling 0..1; health = ceiling falls per hour;
--            more = { STAT = added per hour }; least = { STAT = never below };
--            noise = { every = hours, radius = tiles, 0 = words only }
--            (FATIGUE HUNGER THIRST STRESS are 0..1, the others 0..100)
--
-- MEDS[id]: one moodle each while cooling down, one while it eases something
--   items   full types (the first = the picture)
--   kind    modern  pills: strongest, shortest wait, cannot be made. Swallowed
--                   while cooling down: no effect and a step towards addiction
--           skin    modern, for the skin       fresh  fresh herb: strong, longest wait
--           trad    dried herb, charcoal       poultice
--           food    weak, easy to get          care   not eaten: soap, cold pack...
--   cd      hours until it works again
--   heal    { chain = { hours off for stage 1, 2, 3 } } (0 = too weak there)
--   gauge   points off the gauge of those chains; guard = { chain } also there
--   ease    { symptom = part taken away 0..1 } for easeH hours
--   menu    gets the right-click "Use as medicine" (food is EATEN then, so the
--           game's own effects count too; part = how much of it, else all)
--   noEat   eating it is not using it          keep   not used up
--============================================================================
require "HARMONIE_HTSL/HTSL_Core"
local H = HARMONIE_HTSL

H.GAUGE_DOWN = 10
H.ABUSE = 35            -- addiction gauge for a pill swallowed while it cools down
H.CLEAN_HOURS = 12      -- no abstaining so long after such a pill / after caffeine

-- which symptom a stat is (for the relief)
H.SYMPTOM = { PAIN = "pain", FATIGUE = "tired", THIRST = "thirst", HUNGER = "hunger", STRESS = "stress", UNHAPPINESS = "sad", PANIC = "panic" }
H.SYMPTOMS = { "pain", "stamina", "tired", "thirst", "hunger", "stress", "sad", "panic", "cough", "talk", "bleed" }

H.MED_ORDER = {
    "antibiotic", "painkiller", "antidep", "sleeping", "beta", "caffeine", "disinfect", "wipes",
    "garlicF", "mallowF", "sageF", "lemongrass", "oreganoF", "chamomileF", "lavenderF", "ginseng", "nettle", "rosehip", "mintF",
    "garlicD", "mallowD", "sageD", "oreganoD", "chamomileD", "lavenderD", "mintD", "charcoal", "garlicP", "plantainP", "comfreyP",
    "honey", "hotdrink", "soup", "citrus", "rice", "crackers", "banana", "yoghurt", "ginger", "juice", "milk", "pumpkinseed", "onion",
    "seaweed", "chocolate", "coffee", "liquor", "tobacco", "soap", "vinegar", "bakingsoda", "coldpack", "maggots", "plush",
}
H.MEDS = {
    -- pills
    antibiotic = { items = { "Base.Antibiotics" }, kind = "modern", cd = 6, gauge = 40, heal = { respiratory = { 12, 12 }, wound = { 12, 12, 12 },
        gut = { 10, 10, 10 }, corpse = { 8, 10 }, tetanus = { 10, 10, 10 }, radiation = { 0, 12 } } },
    painkiller = { items = { "Base.Pills" }, kind = "modern", cd = 6, ease = { pain = 0.8 }, easeH = 6 },
    antidep = { items = { "Base.PillsAntiDep" }, kind = "modern", cd = 8, gauge = 40, heal = { delirium = { 16, 14 } }, ease = { sad = 0.7, talk = 0.7 }, easeH = 8 },
    sleeping = { items = { "Base.PillsSleepingTablets" }, kind = "modern", cd = 12, gauge = 50, heal = { insomnia = { 24, 20 } } },
    beta = { items = { "Base.PillsBeta" }, kind = "modern", cd = 6, gauge = 40, heal = { painkiller = { 14, 12 } }, ease = { stress = 0.7, panic = 0.8 }, easeH = 6 },
    caffeine = { items = { "Base.PillsVitamins" }, kind = "modern", cd = 4, ease = { tired = 0.7 }, easeH = 4 },
    disinfect = { items = { "Base.Disinfectant" }, kind = "skin", cd = 6, gauge = 50, guard = { "tetanus" }, menu = true, heal = { wound = { 10, 0, 0 }, scabies = { 18, 14 } } },
    wipes = { items = { "Base.AlcoholWipes", "Base.AlcoholedCottonBalls" }, kind = "skin", cd = 6, gauge = 30, guard = { "tetanus" }, menu = true, heal = { wound = { 9, 0, 0 } } },
    -- fresh herbs
    garlicF = { items = { "Base.WildGarlic2", "Base.Garlic" }, kind = "fresh", cd = 12, gauge = 25, menu = true, heal = { respiratory = { 10, 8 }, wound = { 9, 8, 6 },
        gut = { 9, 9, 7 }, corpse = { 9, 8 }, parasite = { 18, 15 }, tetanus = { 9, 8, 6 } } },
    mallowF = { items = { "Base.CommonMallow" }, kind = "fresh", cd = 12, gauge = 30, menu = true, heal = { respiratory = { 14, 0 } } },
    sageF = { items = { "Base.BlackSage", "Base.Sage" }, kind = "fresh", cd = 12, gauge = 20, menu = true, heal = { respiratory = { 10, 6 } } },
    lemongrass = { items = { "Base.LemonGrass" }, kind = "fresh", cd = 12, gauge = 30, menu = true, heal = { gut = { 10, 0, 0 }, toxin = { 5, 6 } } },
    oreganoF = { items = { "Base.Oregano" }, kind = "fresh", cd = 12, gauge = 15, menu = true, heal = { parasite = { 12, 8 } } },
    chamomileF = { items = { "Base.Chamomile" }, kind = "fresh", cd = 12, gauge = 20, menu = true, heal = { insomnia = { 14, 10 }, delirium = { 6, 5 } }, ease = { stress = 0.5 }, easeH = 8 },
    lavenderF = { items = { "Base.Lavender" }, kind = "fresh", cd = 12, gauge = 15, menu = true, heal = { insomnia = { 12, 8 }, delirium = { 6, 5 } }, ease = { stress = 0.6 }, easeH = 8 },
    ginseng = { items = { "Base.Ginseng" }, kind = "fresh", cd = 12, gauge = 20, menu = true, heal = { painkiller = { 12, 8 }, radiation = { 8, 0 } }, ease = { stamina = 0.5 }, easeH = 8 },
    nettle = { items = { "Base.Nettles" }, kind = "fresh", cd = 12, gauge = 15, menu = true, heal = { radiation = { 8, 6 } } },
    rosehip = { items = { "Base.Rosehips" }, kind = "fresh", cd = 12, gauge = 10, menu = true, heal = { respiratory = { 6, 4 } }, ease = { bleed = 0.5 }, easeH = 8 },
    mintF = { items = { "Base.MintHerb" }, kind = "fresh", cd = 12, gauge = 10, menu = true, heal = { gut = { 6, 0, 0 } } },
    -- dried herbs, charcoal, poultices
    garlicD = { items = { "Base.WildGarlicDried", "Base.PowderedGarlic" }, kind = "trad", cd = 8, gauge = 15, menu = true, heal = { respiratory = { 6, 5 }, wound = { 5, 4, 3 },
        gut = { 6, 5, 4 }, corpse = { 6, 5 }, parasite = { 11, 9 }, tetanus = { 4, 4, 3 } } },
    mallowD = { items = { "Base.CommonMallowDried" }, kind = "trad", cd = 8, gauge = 20, menu = true, heal = { respiratory = { 9, 0 } } },
    sageD = { items = { "Base.BlackSageDried", "Base.SageDried" }, kind = "trad", cd = 8, gauge = 15, menu = true, heal = { respiratory = { 6, 4 } } },
    oreganoD = { items = { "Base.OreganoDried" }, kind = "trad", cd = 8, gauge = 10, menu = true, heal = { parasite = { 8, 5 } } },
    chamomileD = { items = { "Base.ChamomileDried" }, kind = "trad", cd = 8, gauge = 15, menu = true, heal = { insomnia = { 9, 6 }, delirium = { 4, 3 } }, ease = { stress = 0.4 }, easeH = 6 },
    lavenderD = { items = { "Base.LavenderPetalsDried" }, kind = "trad", cd = 8, gauge = 10, menu = true, heal = { insomnia = { 8, 5 }, delirium = { 4, 3 } }, ease = { stress = 0.4 }, easeH = 6 },
    mintD = { items = { "Base.MintHerbDried" }, kind = "trad", cd = 8, gauge = 5, menu = true, heal = { gut = { 4, 0, 0 } } },
    charcoal = { items = { "Base.Charcoal", "Base.CharcoalCrafted" }, kind = "trad", cd = 8, gauge = 50, menu = true, heal = { toxin = { 10, 10 }, radiation = { 10, 0 } } },
    garlicP = { items = { "Base.WildGarlicCataplasm" }, kind = "poultice", cd = 10, gauge = 30, menu = true, heal = { wound = { 12, 8, 0 } } },
    plantainP = { items = { "Base.PlantainCataplasm" }, kind = "poultice", cd = 10, gauge = 25, menu = true, heal = { wound = { 10, 8, 0 } } },
    comfreyP = { items = { "Base.ComfreyCataplasm" }, kind = "poultice", cd = 10, gauge = 20, menu = true, heal = { concussion = { 8, 6 } }, ease = { pain = 0.4 }, easeH = 8 },
    -- food and drink
    honey = { items = { "Base.Honey" }, kind = "food", cd = 6, gauge = 10, menu = true, part = 0.25, heal = { respiratory = { 4, 3 }, wound = { 5, 0, 0 } }, ease = { cough = 0.7 }, easeH = 4 },
    hotdrink = { items = { "Base.HotDrinkTea", "Base.HotDrink", "Base.HotDrinkWhite", "Base.HotDrinkTumbler", "Base.HotDrinkRed", "Base.HotDrinkSpiffo", "Base.HotDrinkClay",
        "Base.HotDrinkMetal", "Base.HotDrinkTeaCeramic", "Base.HotDrinkCopper", "Base.HotDrinkGold", "Base.HotDrinkSilver" },
        kind = "food", cd = 6, gauge = 5, heal = { respiratory = { 4, 2 }, delirium = { 4, 0 } }, ease = { cough = 0.5 }, easeH = 4 },
    soup = { items = { "Base.SoupBowl", "Base.SoupBowlClay" }, kind = "food", cd = 6, gauge = 5, heal = { respiratory = { 4, 3 } }, ease = { bleed = 0.4 }, easeH = 6 },
    citrus = { items = { "Base.Lemon", "Base.Orange" }, kind = "food", cd = 6, gauge = 5, heal = { respiratory = { 3, 0 } } },
    rice = { items = { "Base.RiceBowl", "Base.RiceBowlClay" }, kind = "food", cd = 6, gauge = 5, heal = { gut = { 4, 0, 0 } }, ease = { hunger = 0.6 }, easeH = 6 },
    crackers = { items = { "Base.Crackers" }, kind = "food", cd = 6, gauge = 5, heal = { gut = { 3, 0, 0 } }, ease = { hunger = 0.4 }, easeH = 6 },
    banana = { items = { "Base.Banana" }, kind = "food", cd = 6, gauge = 5, heal = { gut = { 3, 0, 0 } } },
    yoghurt = { items = { "Base.Yoghurt" }, kind = "food", cd = 6, gauge = 10, heal = { gut = { 4, 0, 0 } } },
    ginger = { items = { "Base.GingerRoot", "Base.GingerPickled" }, kind = "food", cd = 8, gauge = 10, heal = { gut = { 5, 0, 0 } } },
    juice = { items = { "Base.JuiceOrange", "Base.JuiceLemon", "Base.JuiceBoxOrange", "Base.WatermelonSliced" }, kind = "food", cd = 6, menu = true, ease = { thirst = 0.6 }, easeH = 6 },
    milk = { items = { "Base.Milk", "Base.Milk_Personalsized", "Base.CannedMilkOpen" }, kind = "food", cd = 6, gauge = 10, menu = true,
        heal = { toxin = { 4, 4 }, insomnia = { 6, 4 }, radiation = { 4, 0 } } },
    pumpkinseed = { items = { "Base.PumpkinSeed" }, kind = "food", cd = 8, gauge = 15, heal = { parasite = { 10, 7 } } },
    onion = { items = { "Base.Onion" }, kind = "food", cd = 8, gauge = 10, heal = { parasite = { 6, 4 } } },
    seaweed = { items = { "Base.Seaweed" }, kind = "food", cd = 8, gauge = 15, heal = { radiation = { 9, 6 } } },
    chocolate = { items = { "Base.Chocolate" }, kind = "food", cd = 6, gauge = 5, heal = { delirium = { 4, 0 } }, ease = { sad = 0.5 }, easeH = 6 },
    coffee = { items = { "Base.Coffee2" }, kind = "food", cd = 4, ease = { tired = 0.6 }, easeH = 4 },
    liquor = { items = { "Base.Whiskey", "Base.Vodka", "Base.Gin", "Base.Rum", "Base.Brandy", "Base.Tequila", "Base.Scotch" }, kind = "food", cd = 8, gauge = 15, menu = true,
        heal = { wound = { 5, 0, 0 }, radiation = { 4, 0 } } },
    -- care: nothing to swallow
    tobacco = { items = { "Base.CigaretteSingle", "Base.CigaretteRolled", "Base.TobaccoChewing" }, kind = "care", cd = 6, gauge = 5, menu = true, heal = { painkiller = { 5, 4 } }, ease = { stress = 0.6 }, easeH = 4 },
    soap = { items = { "Base.Soap2" }, kind = "care", cd = 8, gauge = 40, menu = true, noEat = true, heal = { scabies = { 12, 8 } } },
    vinegar = { items = { "Base.Vinegar2", "Base.Vinegar_Jug" }, kind = "care", cd = 8, gauge = 20, menu = true, noEat = true, heal = { scabies = { 8, 6 } } },
    bakingsoda = { items = { "Base.BakingSoda" }, kind = "care", cd = 8, gauge = 15, menu = true, noEat = true, heal = { scabies = { 7, 5 } } },
    coldpack = { items = { "Base.Coldpack" }, kind = "care", cd = 8, gauge = 20, menu = true, heal = { concussion = { 8, 8 } }, ease = { pain = 0.4 }, easeH = 6 },
    maggots = { items = { "Base.Maggots" }, kind = "care", cd = 12, gauge = 15, menu = true, noEat = true, heal = { wound = { 11, 9, 0 } } },
    plush = { items = { "Base.Spiffo", "Base.SpiffoBig", "Base.ToyBear", "Base.Pillow_Happyface" }, kind = "care", cd = 8, gauge = 10, menu = true, keep = true, heal = { delirium = { 5, 0 } }, ease = { sad = 0.4, talk = 0.5 }, easeH = 6 },
}

H.ILL_ORDER = { "respiratory", "wound", "gut", "toxin", "corpse", "parasite", "scabies", "tetanus", "concussion", "delirium",
    "insomnia", "painkiller", "radiation" }
H.ILLS = {
    respiratory = { option = "Respiratory", how = "sleep", noise = "cough", stages = {
        { level = 1, hours = 48, rest = 1.5, fx = { stamina = 0.85, more = { FATIGUE = 0.01 }, noise = { every = 1.5, radius = 12 } } },
        { level = 3, hours = 72, rest = 1, fx = { stamina = 0.55, health = 3, more = { FATIGUE = 0.025 }, noise = { every = 1, radius = 18 } } },
    } },
    wound = { option = "Wound", how = "dressed", stages = {
        { level = 1, hours = 36, rest = 0.5, fx = { least = { PAIN = 15 } } },
        { level = 2, hours = 48, rest = 0.5, fx = { stamina = 0.75, health = 1, more = { FATIGUE = 0.01 }, least = { PAIN = 30 } } },
        { level = 4, hours = 72, rest = 0.25, fx = { stamina = 0.5, health = 4, more = { FATIGUE = 0.02 }, least = { PAIN = 45 } } },
    } },
    gut = { option = "Gut", down = 2, how = "sleep", stages = {
        { level = 1, hours = 30, rest = 1.5, fx = { stamina = 0.85, more = { THIRST = 0.03, HUNGER = 0.02 } } },
        { level = 2, hours = 36, rest = 1, fx = { stamina = 0.75, health = 1, more = { THIRST = 0.045, HUNGER = 0.025, FATIGUE = 0.01 }, least = { PAIN = 15 } } },
        { level = 4, hours = 60, rest = 0.5, fx = { stamina = 0.55, health = 3, more = { THIRST = 0.06, HUNGER = 0.03, FATIGUE = 0.015 }, least = { PAIN = 30 } } },
    } },
    toxin = { option = "Toxin", how = "air", stages = {
        { level = 2, hours = 18, rest = 0.5, fx = { stamina = 0.7, more = { THIRST = 0.02 } } },
        { level = 4, hours = 48, rest = 0.25, fx = { stamina = 0.45, health = 5, more = { FATIGUE = 0.03, THIRST = 0.03 } } },
    } },
    corpse = { option = "Corpse", how = "air", stages = {
        { level = 1, hours = 24, rest = 2, fx = { stamina = 0.85, least = { UNHAPPINESS = 20 } } },
        { level = 3, hours = 48, rest = 0.5, fx = { stamina = 0.6, health = 2, more = { FATIGUE = 0.02 }, least = { UNHAPPINESS = 40 } } },
    } },
    parasite = { option = "Parasite", down = 1, stages = {
        { level = 1, hours = 96, fx = { more = { HUNGER = 0.03 } } },
        { level = 3, hours = 96, fx = { stamina = 0.7, health = 1, more = { HUNGER = 0.06, FATIGUE = 0.015 } } },
    } },
    scabies = { option = "Scabies", down = 2, how = "clean", stages = {
        { level = 1, hours = 72, rest = 0.5, fx = { least = { STRESS = 0.2 } } },
        { level = 2, hours = 96, rest = 0.5, fx = { more = { FATIGUE = 0.015 }, least = { STRESS = 0.4, UNHAPPINESS = 30, PAIN = 10 } } },
    } },
    tetanus = { option = "Tetanus", down = 1, how = "sleep", stages = {
        { level = 2, hours = 36, rest = 0.5, fx = { stamina = 0.85, least = { PAIN = 15 } } },
        { level = 3, hours = 48, rest = 0.5, fx = { stamina = 0.6, health = 1, least = { PAIN = 35 } } },
        { level = 4, hours = 72, rest = 0.5, fx = { stamina = 0.35, health = 5, least = { PAIN = 60 } } },
    } },
    concussion = { option = "Concussion", how = "sleep", stages = {
        { level = 2, hours = 48, rest = 2, fx = { stamina = 0.8, more = { FATIGUE = 0.02 }, least = { PAIN = 20 } } },
        { level = 3, hours = 72, rest = 2, fx = { stamina = 0.6, more = { FATIGUE = 0.035 }, least = { PAIN = 35 } } },
    } },
    delirium = { option = "Delirium", down = 4, how = "sleep", noise = "talk", stages = {
        { level = 2, hours = 60, rest = 1.5, fx = { least = { STRESS = 0.3 }, noise = { every = 4, radius = 0 } } },
        { level = 4, hours = 72, rest = 1, fx = { stamina = 0.75, least = { STRESS = 0.55, UNHAPPINESS = 30, PANIC = 30 }, noise = { every = 2, radius = 10 } } },
    } },
    insomnia = { option = "Insomnia", down = 4, how = "nocaf", stages = {
        { level = 1, hours = 72, rest = 0.5, fx = { more = { FATIGUE = 0.015 }, least = { STRESS = 0.15 } } },
        { level = 3, hours = 96, rest = 0.5, fx = { stamina = 0.7, more = { FATIGUE = 0.035 }, least = { STRESS = 0.3 } } },
    } },
    -- the id is old; it is addiction to any pill
    painkiller = { option = "Painkiller", down = 1.5, how = "nopills", stages = {
        { level = 2, hours = 72, rest = 2, fx = { stamina = 0.85, least = { PAIN = 15, STRESS = 0.25 } } },
        { level = 3, hours = 96, rest = 0.5, fx = { stamina = 0.65, least = { PAIN = 35, STRESS = 0.5, UNHAPPINESS = 40 } } },
    } },
    -- only with the mod THIS WORLD IS DIE: nothing else is radioactive
    radiation = { option = "Radiation", down = 3, how = "rad", stages = {
        { level = 2, hours = 48, rest = 0.5, fx = { stamina = 0.75, more = { FATIGUE = 0.015, THIRST = 0.02 }, least = { UNHAPPINESS = 20 } } },
        { level = 4, hours = 72, rest = 0.5, fx = { stamina = 0.45, health = 4, more = { FATIGUE = 0.03, THIRST = 0.03 }, least = { PAIN = 25, UNHAPPINESS = 40 } } },
    } },
}

H.medOf = {}
for _, g in ipairs(H.MED_ORDER) do
    for _, ft in ipairs(H.MEDS[g].items) do H.medOf[ft] = g end
end
-- every illness of its own: key, chain, stage number, its row, the one after it
H.LIST, H.KEYS = {}, {}
for _, id in ipairs(H.ILL_ORDER) do
    local n = #H.ILLS[id].stages
    for s = 1, n do
        local d = { key = id .. "_" .. s, id = id, s = s, stage = H.ILLS[id].stages[s], def = H.ILLS[id], nextKey = s < n and id .. "_" .. (s + 1) or nil }
        H.LIST[#H.LIST + 1] = d
        H.KEYS[d.key] = d
    end
end
return H
