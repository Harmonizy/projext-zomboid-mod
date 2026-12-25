--============================================================================
-- How to Survive LITE: illnesses and medicines (shared, data only)
--
-- MEDS[group] = one medicine as the player thinks of it, whatever the item:
--   items   vanilla item types that count as it (checked against
--           mods/_VanillaReference_B42/items_index.txt)
--   course  { need = doses, every = hours between them }; none = works at once
--   menu    true: gets the right-click "Use as medicine" (herbs the game may
--           not let you eat as they are). Without it: eat / take it normally.
--
-- ILLS[id].stages[n]:
--   level   moodle level 1 - 4
--   worsen  hours until the next stage (none = the last one)
--   rest    hours of rest that heal it (none = never by itself)
--   cure    { group = true }: any ONE of them heals
--   aid     { group = hours }: home remedies -- each counts as that much
--           rest, once per AID_GAP hours
--   fx      stamina = ceiling 0..1, tired = fatigue per hour,
--           health = the health ceiling falls this much per hour,
--           noise = { every = hours, radius = tiles }
--============================================================================
require "HARMONIE_HTSL/HTSL_Core"
local H = HARMONIE_HTSL

H.DONE_HOURS = 24      -- a finished course keeps working this long
H.GUARD_HOURS = 24     -- no relapse this long after getting well
H.AID_GAP = 6
H.GAUGE_DOWN = 10      -- cause gauge per hour once the cause is gone

H.MED_ORDER = { "antibiotic", "garlic", "mallow", "warmcup" }
H.MEDS = {
    antibiotic = { items = { "Base.Antibiotics" }, course = { need = 4, every = 8 } },
    garlic = { items = { "Base.WildGarlic2", "Base.WildGarlicDried", "Base.Garlic" }, course = { need = 6, every = 8 }, menu = true },
    mallow = { items = { "Base.CommonMallow", "Base.CommonMallowDried" }, menu = true },
    -- the kitchen shelf: eaten or drunk the normal way, no herbs needed
    warmcup = { items = { "Base.Honey", "Base.Lemon", "Base.Orange", "Base.SoupBowl", "Base.SoupBowlClay",
        "Base.HotDrink", "Base.HotDrinkWhite", "Base.HotDrinkTumbler", "Base.HotDrinkTea",
        "Base.HotDrinkRed", "Base.HotDrinkSpiffo", "Base.HotDrinkClay", "Base.HotDrinkMetal", "Base.HotDrinkTeaCeramic",
        "Base.HotDrinkCopper", "Base.HotDrinkGold", "Base.HotDrinkSilver" } },
}

H.ILL_ORDER = { "respiratory" }
H.ILLS = {
    respiratory = {
        option = "Respiratory", moodle = "HTSL_Respiratory",
        stages = {
            { level = 1, worsen = 36, rest = 12, cure = { mallow = true, antibiotic = true, garlic = true }, aid = { warmcup = 3 },
              fx = { stamina = 0.85, tired = 0.01, noise = { every = 1.5, radius = 12 } } },
            { level = 3, cure = { antibiotic = true, garlic = true },
              fx = { stamina = 0.55, tired = 0.025, health = 3, noise = { every = 1, radius = 18 } } },
        },
    },
}

H.medOf = {}
for _, g in ipairs(H.MED_ORDER) do
    for _, ft in ipairs(H.MEDS[g].items) do H.medOf[ft] = g end
end
return H
