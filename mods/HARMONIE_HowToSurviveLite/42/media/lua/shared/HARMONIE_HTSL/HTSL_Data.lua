--============================================================================
-- How to Survive LITE: the illnesses and what treats them. A new one is a row
-- here plus its cause (HTSL_Server S.CAUSE), a switch (HTSL_Core), its texts (tools/texts_htsl.py) and a picture (tools/gen_htsl_art.py).
--
-- ILLS[id]: every illness stands for itself, no stages (owner 2026-12-26). The
-- list and what causes them follow the full mod How to Survive.
--   option  sandbox switch         level  moodle level 1 - 4 (colour)
--   hours   how long it lasts      down   gauge lost per hour without the cause
--   next    the illness that comes on top when this one runs out untreated
--   unless  its cause does nothing while you have one of these
--   how     what counts as rest (HTSL_Server S.REST)
--   rest    hours taken off per hour of rest (counts as treatment; 1 = just
--           enough to be "treated" if it never stops; 2 = can start late)
--   cure    { treatment = hours off each time }
--   fx      stamina = ceiling 0..1; health = ceiling falls per hour;
--           more = { STAT = added per hour }; least = { STAT = never below };
--           noise = { kind = cough / talk, every = hours, radius = tiles }
--           (FATIGUE HUNGER THIRST STRESS are 0..1, the others 0..100)
--
-- MEDS[id]: one moodle each while cooling down, one while it eases something
--   items   full types (the first = the picture)
--   kind    modern  pills: strongest, shortest wait, cannot be made. Swallowed
--                   while cooling down: no effect and a step towards addiction
--           skin    modern, for the skin       fresh  fresh herb: strong, longest wait
--           trad    dried herb, charcoal       poultice
--           food    weak, easy to get          care   not eaten: soap, cold pack...
--   cd      hours until it works again
--   gauge   points off the gauge of the illnesses it cures (their `cure`);
--           guard = { illness } also there
--   ease    { symptom = true }: stopped completely for easeH hours; always shorter than cd
--   menu    gets the right-click "Use as medicine" (food is EATEN then, so the
--           game's own effects count too; part = how much of it, else all)
--   noEat   eating it is not using it          keep   not used up
--============================================================================
require "HARMONIE_HTSL/HTSL_Core"
local H = HARMONIE_HTSL

H.ABUSE = 35            -- addiction gauge for a pill swallowed while it cools down
H.CLEAN_HOURS = 12      -- no abstaining so long after such a pill / after caffeine

-- which symptom a stat is (for the relief)
H.SYMPTOM = { PAIN = "pain", FATIGUE = "tired", THIRST = "thirst", HUNGER = "hunger", STRESS = "stress", UNHAPPINESS = "sad", PANIC = "panic" }
H.SYMPTOMS = { "pain", "stamina", "tired", "thirst", "hunger", "stress", "sad", "panic", "cough", "talk", "bleed" }

H.MED_ORDER = {
    "antibiotic", "painkiller", "antidep", "sleeping", "beta", "caffeine", "disinfect", "wipes",
    "garlicF", "mallowF", "sageF", "lemongrass", "oreganoF", "chamomileF", "lavenderF", "ginseng", "nettle", "rosehip", "mintF", "thymeF",
    "garlicD", "mallowD", "sageD", "oreganoD", "chamomileD", "lavenderD", "mintD", "thymeD", "charcoal", "garlicP", "plantainP", "comfreyP",
    "honey", "hotdrink", "soup", "citrus", "rice", "crackers", "banana", "yoghurt", "ginger", "juice", "milk", "pumpkinseed", "onion",
    "seaweed", "chocolate", "coffee", "liquor", "tobacco", "soap", "vinegar", "bakingsoda", "coldpack", "maggots", "plush",
}
H.MEDS = {
    -- pills
    antibiotic = { items = { "Base.Antibiotics" }, kind = "modern", cd = 6, gauge = 40 },
    painkiller = { items = { "Base.Pills" }, kind = "modern", cd = 6, ease = { pain = true }, easeH = 4 },
    antidep = { items = { "Base.PillsAntiDep" }, kind = "modern", cd = 8, gauge = 40, ease = { sad = true, talk = true }, easeH = 5 },
    sleeping = { items = { "Base.PillsSleepingTablets" }, kind = "modern", cd = 12, gauge = 50 },
    beta = { items = { "Base.PillsBeta" }, kind = "modern", cd = 6, gauge = 40, ease = { stress = true, panic = true }, easeH = 4 },
    caffeine = { items = { "Base.PillsVitamins" }, kind = "modern", cd = 4, ease = { tired = true }, easeH = 3 },
    disinfect = { items = { "Base.Disinfectant" }, kind = "skin", cd = 6, gauge = 50, guard = { "tetanus" }, menu = true },
    wipes = { items = { "Base.AlcoholWipes", "Base.AlcoholedCottonBalls" }, kind = "skin", cd = 6, gauge = 30, guard = { "tetanus" }, menu = true },
    -- fresh herbs
    garlicF = { items = { "Base.WildGarlic2", "Base.Garlic" }, kind = "fresh", cd = 12, gauge = 25, menu = true },
    mallowF = { items = { "Base.CommonMallow" }, kind = "fresh", cd = 12, gauge = 30, menu = true },
    sageF = { items = { "Base.BlackSage", "Base.Sage" }, kind = "fresh", cd = 12, gauge = 20, menu = true },
    lemongrass = { items = { "Base.LemonGrass" }, kind = "fresh", cd = 12, gauge = 30, menu = true },
    oreganoF = { items = { "Base.Oregano" }, kind = "fresh", cd = 12, gauge = 15, menu = true },
    chamomileF = { items = { "Base.Chamomile" }, kind = "fresh", cd = 12, gauge = 20, menu = true, ease = { stress = true }, easeH = 8 },
    lavenderF = { items = { "Base.Lavender" }, kind = "fresh", cd = 12, gauge = 15, menu = true, ease = { stress = true }, easeH = 8 },
    ginseng = { items = { "Base.Ginseng" }, kind = "fresh", cd = 12, gauge = 20, menu = true, ease = { stamina = true }, easeH = 8 },
    nettle = { items = { "Base.Nettles" }, kind = "fresh", cd = 12, gauge = 15, menu = true },
    rosehip = { items = { "Base.Rosehips" }, kind = "fresh", cd = 12, gauge = 10, menu = true, ease = { bleed = true }, easeH = 8 },
    mintF = { items = { "Base.MintHerb" }, kind = "fresh", cd = 12, gauge = 10, menu = true },
    thymeF = { items = { "Base.Thyme" }, kind = "fresh", cd = 12, gauge = 20, menu = true },
    -- dried herbs, charcoal, poultices
    garlicD = { items = { "Base.WildGarlicDried", "Base.PowderedGarlic" }, kind = "trad", cd = 8, gauge = 15, menu = true },
    mallowD = { items = { "Base.CommonMallowDried" }, kind = "trad", cd = 8, gauge = 20, menu = true },
    sageD = { items = { "Base.BlackSageDried", "Base.SageDried" }, kind = "trad", cd = 8, gauge = 15, menu = true },
    oreganoD = { items = { "Base.OreganoDried" }, kind = "trad", cd = 8, gauge = 10, menu = true },
    chamomileD = { items = { "Base.ChamomileDried" }, kind = "trad", cd = 8, gauge = 15, menu = true, ease = { stress = true }, easeH = 6 },
    lavenderD = { items = { "Base.LavenderPetalsDried" }, kind = "trad", cd = 8, gauge = 10, menu = true, ease = { stress = true }, easeH = 6 },
    mintD = { items = { "Base.MintHerbDried" }, kind = "trad", cd = 8, gauge = 5, menu = true },
    thymeD = { items = { "Base.ThymeDried" }, kind = "trad", cd = 8, gauge = 15, menu = true },
    charcoal = { items = { "Base.Charcoal", "Base.CharcoalCrafted" }, kind = "trad", cd = 8, gauge = 50, menu = true },
    garlicP = { items = { "Base.WildGarlicCataplasm" }, kind = "poultice", cd = 10, gauge = 30, menu = true },
    plantainP = { items = { "Base.PlantainCataplasm" }, kind = "poultice", cd = 10, gauge = 25, menu = true },
    comfreyP = { items = { "Base.ComfreyCataplasm" }, kind = "poultice", cd = 10, gauge = 20, menu = true, ease = { pain = true }, easeH = 8 },
    -- food and drink
    honey = { items = { "Base.Honey" }, kind = "food", cd = 6, gauge = 10, menu = true, part = 0.25, ease = { cough = true }, easeH = 4 },
    hotdrink = { items = { "Base.HotDrinkTea", "Base.HotDrink", "Base.HotDrinkWhite", "Base.HotDrinkTumbler", "Base.HotDrinkRed", "Base.HotDrinkSpiffo", "Base.HotDrinkClay",
        "Base.HotDrinkMetal", "Base.HotDrinkTeaCeramic", "Base.HotDrinkCopper", "Base.HotDrinkGold", "Base.HotDrinkSilver" },
        kind = "food", cd = 6, gauge = 5, ease = { cough = true }, easeH = 4 },
    soup = { items = { "Base.SoupBowl", "Base.SoupBowlClay" }, kind = "food", cd = 6, gauge = 5, ease = { bleed = true }, easeH = 4 },
    citrus = { items = { "Base.Lemon", "Base.Orange" }, kind = "food", cd = 6, gauge = 5 },
    rice = { items = { "Base.RiceBowl", "Base.RiceBowlClay" }, kind = "food", cd = 6, gauge = 5, ease = { hunger = true }, easeH = 4 },
    crackers = { items = { "Base.Crackers" }, kind = "food", cd = 6, gauge = 5, ease = { hunger = true }, easeH = 4 },
    banana = { items = { "Base.Banana" }, kind = "food", cd = 6, gauge = 5 },
    yoghurt = { items = { "Base.Yoghurt" }, kind = "food", cd = 6, gauge = 10 },
    ginger = { items = { "Base.GingerRoot", "Base.GingerPickled" }, kind = "food", cd = 8, gauge = 10 },
    juice = { items = { "Base.JuiceOrange", "Base.JuiceLemon", "Base.JuiceBoxOrange", "Base.WatermelonSliced" }, kind = "food", cd = 6, menu = true, ease = { thirst = true }, easeH = 4 },
    milk = { items = { "Base.Milk", "Base.Milk_Personalsized", "Base.CannedMilkOpen" }, kind = "food", cd = 6, gauge = 10, menu = true },
    pumpkinseed = { items = { "Base.PumpkinSeed" }, kind = "food", cd = 8, gauge = 15 },
    onion = { items = { "Base.Onion" }, kind = "food", cd = 8, gauge = 10 },
    seaweed = { items = { "Base.Seaweed" }, kind = "food", cd = 8, gauge = 15 },
    chocolate = { items = { "Base.Chocolate" }, kind = "food", cd = 6, gauge = 5, ease = { sad = true }, easeH = 4 },
    coffee = { items = { "Base.Coffee2" }, kind = "food", cd = 4, ease = { tired = true }, easeH = 3 },
    liquor = { items = { "Base.Whiskey", "Base.Vodka", "Base.Gin", "Base.Rum", "Base.Brandy", "Base.Tequila", "Base.Scotch" }, kind = "food", cd = 8, gauge = 15, menu = true },
    -- care: nothing to swallow
    tobacco = { items = { "Base.CigaretteSingle", "Base.CigaretteRolled", "Base.TobaccoChewing" }, kind = "care", cd = 6, gauge = 5, menu = true, ease = { stress = true }, easeH = 4 },
    soap = { items = { "Base.Soap2" }, kind = "care", cd = 8, gauge = 40, menu = true, noEat = true },
    vinegar = { items = { "Base.Vinegar2", "Base.Vinegar_Jug" }, kind = "care", cd = 8, gauge = 20, menu = true, noEat = true },
    bakingsoda = { items = { "Base.BakingSoda" }, kind = "care", cd = 8, gauge = 15, menu = true, noEat = true },
    coldpack = { items = { "Base.Coldpack" }, kind = "care", cd = 8, gauge = 20, menu = true, ease = { pain = true }, easeH = 6 },
    maggots = { items = { "Base.Maggots" }, kind = "care", cd = 12, gauge = 15, menu = true, noEat = true },
    plush = { items = { "Base.Spiffo", "Base.SpiffoBig", "Base.ToyBear", "Base.Pillow_Happyface" }, kind = "care", cd = 8, gauge = 10, menu = true, keep = true, ease = { sad = true, talk = true }, easeH = 6 },
}

H.ILL_ORDER = {
    "common_cold", "pneumonia", "tuberculosis", "aspergillosis", "corpse_sickness", "food_poisoning",
    "gastroenteritis", "dysentery", "toxin_poisoning", "trichinosis", "hypothermia", "heat_stroke",
    "wound_infection", "cellulitis", "sepsis", "tetanus", "scabies", "concussion",
    "delirium", "insomnia", "addiction", "radiation",
}
H.ILLS = {
    common_cold = { option = "CommonCold", level = 1, hours = 48, down = 10, how = "sleep", rest = 1.5, next = "pneumonia", unless = { "pneumonia", "hypothermia", "heat_stroke" },
        fx = { stamina = 0.85, more = { FATIGUE = 0.01 }, noise = { kind = "cough", every = 1.5, radius = 8 } },
        cure = { antibiotic = 12, garlicF = 10, mallowF = 14, sageF = 10, thymeF = 9, rosehip = 6, garlicD = 6, mallowD = 9, sageD = 6, thymeD = 6, honey = 4, hotdrink = 4, soup = 4, citrus = 3 } },
    pneumonia = { option = "Pneumonia", level = 3, hours = 96, down = 6, how = "sleep", rest = 1,
        fx = { stamina = 0.55, health = 3, more = { FATIGUE = 0.025 }, least = { PAIN = 20 }, noise = { kind = "cough", every = 1, radius = 18 } },
        cure = { antibiotic = 16, garlicF = 13, mallowF = 9, sageF = 12, thymeF = 13, garlicD = 9, mallowD = 6, sageD = 8, thymeD = 9, honey = 4, hotdrink = 3, soup = 4 } },
    tuberculosis = { option = "Tuberculosis", level = 3, hours = 168, down = 0.5, how = "sleep", rest = 0.5,
        fx = { stamina = 0.6, health = 1, more = { HUNGER = 0.03, FATIGUE = 0.02 }, noise = { kind = "cough", every = 1, radius = 12 } },
        cure = { antibiotic = 20, garlicF = 15, thymeF = 14, sageF = 9, garlicD = 10, thymeD = 9, honey = 4, soup = 4 } },
    aspergillosis = { option = "Aspergillosis", level = 3, hours = 96, down = 20, how = "air", rest = 0.5,
        fx = { stamina = 0.6, health = 2, more = { FATIGUE = 0.015 }, noise = { kind = "cough", every = 1.5, radius = 12 } },
        cure = { garlicF = 14, thymeF = 13, oreganoF = 13, garlicD = 9, thymeD = 9, oreganoD = 8 } },
    corpse_sickness = { option = "CorpseSickness", level = 1, hours = 24, down = 30, how = "air", rest = 2,
        fx = { stamina = 0.85, least = { UNHAPPINESS = 20 } },
        cure = { charcoal = 8, garlicF = 9, mintF = 6, garlicD = 6, mintD = 4, hotdrink = 3 } },
    food_poisoning = { option = "FoodPoisoning", level = 1, hours = 24, down = 2, how = "sleep", rest = 1.5,
        fx = { stamina = 0.8, more = { THIRST = 0.03, HUNGER = 0.02 } },
        cure = { charcoal = 10, lemongrass = 9, mintF = 6, mintD = 4, ginger = 5, yoghurt = 4, rice = 4, crackers = 3, banana = 3 } },
    gastroenteritis = { option = "Gastroenteritis", level = 2, hours = 36, down = 2, how = "sleep", rest = 1.5, next = "dysentery",
        fx = { stamina = 0.8, more = { THIRST = 0.04, HUNGER = 0.025 }, least = { PAIN = 10 } },
        cure = { antibiotic = 12, garlicF = 9, lemongrass = 9, mintF = 6, garlicD = 6, mintD = 4, ginger = 6, yoghurt = 4, rice = 4, crackers = 3, banana = 3 } },
    dysentery = { option = "Dysentery", level = 3, hours = 72, down = 2, how = "sleep", rest = 0.5,
        fx = { stamina = 0.55, health = 3, more = { THIRST = 0.06, HUNGER = 0.03 }, least = { PAIN = 30 } },
        cure = { antibiotic = 16, garlicF = 13, lemongrass = 9, garlicD = 9, charcoal = 6, rice = 4, banana = 3 } },
    toxin_poisoning = { option = "ToxinPoisoning", level = 3, hours = 24, down = 10, how = "air", rest = 0.5,
        fx = { stamina = 0.6, health = 3, more = { THIRST = 0.03, FATIGUE = 0.02 } },
        cure = { charcoal = 12, lemongrass = 6, milk = 5 } },
    trichinosis = { option = "Trichinosis", level = 2, hours = 120, down = 1,
        fx = { stamina = 0.65, health = 1, more = { HUNGER = 0.03, FATIGUE = 0.01 }, least = { PAIN = 35 } },
        cure = { garlicF = 15, oreganoF = 14, garlicD = 9, oreganoD = 9, pumpkinseed = 10, onion = 6 } },
    hypothermia = { option = "Hypothermia", level = 4, hours = 12, down = 50, how = "warm", rest = 3,
        fx = { stamina = 0.45, health = 5, more = { FATIGUE = 0.03 } },
        cure = { hotdrink = 4, soup = 4 } },
    heat_stroke = { option = "HeatStroke", level = 4, hours = 8, down = 40, how = "cool", rest = 2, unless = { "common_cold", "pneumonia", "hypothermia" },
        fx = { stamina = 0.35, health = 8, more = { THIRST = 0.08 } },
        cure = { coldpack = 4, juice = 2, citrus = 1.5 } },
    wound_infection = { option = "WoundInfection", level = 1, hours = 36, down = 10, how = "dressed", rest = 0.5, next = "cellulitis",
        fx = { least = { PAIN = 15 } },
        cure = { antibiotic = 12, disinfect = 10, wipes = 9, garlicF = 9, garlicD = 5, garlicP = 12, plantainP = 10, honey = 5, liquor = 5, maggots = 11 } },
    cellulitis = { option = "Cellulitis", level = 2, hours = 48, down = 6, how = "dressed", rest = 0.5, next = "sepsis",
        fx = { stamina = 0.75, health = 1, more = { FATIGUE = 0.01 }, least = { PAIN = 30 } },
        cure = { antibiotic = 12, disinfect = 6, garlicF = 8, garlicD = 5, garlicP = 9, plantainP = 8, maggots = 9 } },
    sepsis = { option = "Sepsis", level = 4, hours = 72, down = 3, how = "dressed", rest = 0.25,
        fx = { stamina = 0.5, health = 4, more = { FATIGUE = 0.02 }, least = { PAIN = 45 } },
        cure = { antibiotic = 14, garlicF = 12, garlicD = 8 } },
    tetanus = { option = "Tetanus", level = 4, hours = 96, down = 1, how = "sleep", rest = 0.5,
        fx = { stamina = 0.45, health = 3, least = { PAIN = 50 } },
        cure = { antibiotic = 14, garlicF = 13, garlicD = 9 } },
    scabies = { option = "Scabies", level = 2, hours = 96, down = 2, how = "clean", rest = 0.5,
        fx = { health = 0.5, more = { FATIGUE = 0.01 }, least = { STRESS = 0.3, PAIN = 10 } },
        cure = { disinfect = 16, soap = 10, vinegar = 8, bakingsoda = 7 } },
    concussion = { option = "Concussion", level = 2, hours = 48, down = 10, how = "sleep", rest = 2,
        fx = { stamina = 0.75, more = { FATIGUE = 0.025 }, least = { PAIN = 25 } },
        cure = { comfreyP = 8, coldpack = 8 } },
    delirium = { option = "Delirium", level = 3, hours = 72, down = 8, how = "sleep", rest = 1.5,
        fx = { stamina = 0.8, least = { STRESS = 0.5, UNHAPPINESS = 30, PANIC = 30 }, noise = { kind = "talk", every = 3, radius = 10 } },
        cure = { antidep = 16, chamomileF = 9, lavenderF = 9, chamomileD = 6, lavenderD = 6, hotdrink = 4, chocolate = 4, plush = 6 } },
    insomnia = { option = "Insomnia", level = 2, hours = 72, down = 4, how = "nocaf", rest = 0.5,
        fx = { stamina = 0.8, more = { FATIGUE = 0.025 }, least = { STRESS = 0.2 } },
        cure = { sleeping = 24, chamomileF = 14, lavenderF = 12, chamomileD = 9, lavenderD = 8, milk = 6 } },
    -- to any pill: swallowed again while it cools down (E.take)
    addiction = { option = "DrugAddiction", level = 2, hours = 96, down = 1.5, how = "nopills", rest = 2,
        fx = { stamina = 0.75, more = { THIRST = 0.01 }, least = { PAIN = 25, STRESS = 0.4, UNHAPPINESS = 30 } },
        cure = { beta = 14, ginseng = 13, tobacco = 5 } },
    -- only with the mod THIS WORLD IS DIE: nothing else is radioactive
    radiation = { option = "Radiation", level = 3, hours = 72, down = 3, how = "rad", rest = 0.5,
        fx = { stamina = 0.55, health = 3, more = { FATIGUE = 0.025, THIRST = 0.03 }, least = { PAIN = 15, UNHAPPINESS = 30 } },
        cure = { charcoal = 10, nettle = 12, ginseng = 10, seaweed = 9, milk = 4 } },
}

H.medOf = {}
for _, g in ipairs(H.MED_ORDER) do
    for _, ft in ipairs(H.MEDS[g].items) do H.medOf[ft] = g end
end
-- the other way round: H.MEDS[g].heal = { illness = hours }
for _, id in ipairs(H.ILL_ORDER) do
    H.ILLS[id].id = id
    for g, h in pairs(H.ILLS[id].cure) do
        H.MEDS[g].heal = H.MEDS[g].heal or {}
        H.MEDS[g].heal[id] = h
    end
end
return H
