--============================================================================
-- HARMONIE - Event Nor Eated: the Christmas tree event (1.0.0)
--
-- Items, models and tree pictures: "Christmas Time" (Workshop 2903870217),
-- used with its author's permission (module HARMONIE_EVT, no crafting, no
-- loot spawn). An admin places a bare tree; players bring what zombies drop:
--   Garland              -> the tree gets its lights      (layer garland)
--   handmade toy box     -> handmade toys on it            (layer orn)
--   ornament ball set    -> ornament balls (after the toys) (layer orn)
--   Santa hat            -> a Santa hat on top             (layer top)
--   tree topper star     -> a star on top (after the hat)  (layer top)
-- Each goal's count and each drop chance is a sandbox option (page
-- HARMONIE_EVT). The 72 looks are EVT_XmasLooks.lua (generated).
--============================================================================

require "HARMONIE_EVT/EVT_Core"
require "HARMONIE_EVT/Events/EVT_XmasLooks"
local E = HARMONIE_EVT
local M = "HARMONIE_EVT."

E.register({
    id = "xmas",
    name = "IGUI_EVT_Xmas_Name",
    desc = "IGUI_EVT_Xmas_Desc",
    objectName = "IGUI_EVT_Xmas_Object",
    -- Christmas colours: pine green, holly red, gold, snow
    theme = {
        bg = { 0.04, 0.11, 0.07 }, head = { 0.50, 0.07, 0.09 }, card = { 0.07, 0.17, 0.11 }, line = { 0.80, 0.63, 0.24 },
        accent = { 1.00, 0.84, 0.36 }, accent2 = { 0.93, 0.27, 0.26 }, text = { 0.97, 0.97, 0.94 }, dim = { 0.70, 0.79, 0.72 },
        good = { 0.52, 0.93, 0.56 }, bad = { 1.00, 0.46, 0.40 }, bar = { 0.86, 0.17, 0.18 }, barBg = { 0.03, 0.08, 0.05 },
        snow = true,
    },
    tabIcon = "media/textures/HARMONIE_EVT_UI/tab_xmas.png",
    banner = "media/textures/HARMONIE_EVT_UI/banner_xmas.png",   -- the owner's event picture
    variants = {
        { id = "AHB", name = "IGUI_EVT_Xmas_Var_AHB" },
        { id = "CHB", name = "IGUI_EVT_Xmas_Var_CHB" },
        { id = "AH", name = "IGUI_EVT_Xmas_Var_AH" },
        { id = "CH", name = "IGUI_EVT_Xmas_Var_CH" },
    },
    defaultVariant = "AHB",
    layers = { { id = "garland", base = "0" }, { id = "orn", base = "none" }, { id = "top", base = "none" } },
    looks = HARMONIE_EVT_XmasLooks,
    goals = {
        { id = "garland", layer = "garland", value = "1", items = { M .. "Garland" }, needKey = "XmasNeedGarland",
          name = "IGUI_EVT_Xmas_Goal_garland" },
        { id = "toys", layer = "orn", value = "toys", items = { M .. "JunkTreeDecorations" }, needKey = "XmasNeedToys",
          name = "IGUI_EVT_Xmas_Goal_toys" },
        { id = "balls", layer = "orn", value = "balls", items = { M .. "ChristmasToysSet" }, needKey = "XmasNeedBalls",
          after = "toys", name = "IGUI_EVT_Xmas_Goal_balls" },
        { id = "hat", layer = "top", value = "hat", items = { "Base.Hat_SantaHat", "Base.Hat_SantaHatGreen" }, needKey = "XmasNeedHat",
          name = "IGUI_EVT_Xmas_Goal_hat" },
        { id = "star", layer = "top", value = "star", items = { M .. "ChristmasTreeTopper" }, needKey = "XmasNeedStar",
          after = "hat", name = "IGUI_EVT_Xmas_Goal_star" },
    },
    drops = {
        { item = M .. "Garland", key = "XmasDropGarland" },
        { item = M .. "JunkTreeDecorations", key = "XmasDropToys" },
        { item = M .. "ChristmasToysSet", key = "XmasDropBalls" },
        { item = "Base.Hat_SantaHat", key = "XmasDropHat" },
        { item = M .. "ChristmasTreeTopper", key = "XmasDropStar" },
        { item = M .. "PresentBoxBeige", key = "XmasDropPresent" },
        { item = M .. "PresentBoxGreen", key = "XmasDropPresent" },
        { item = M .. "PresentBoxBlue", key = "XmasDropPresent" },
    },
    -- this event's sandbox options and their defaults (sandbox-options.txt
    -- has the same numbers: tools/texts_evt.py writes both)
    -- Owner 2026-12-18: 10 players, 7 days, server open 24 h -- the tree must
    -- take the whole week. Plan: ~100 player-hours a day (10 players x ~10 h,
    -- about 4 online at any time) x ~60 kills a player-hour x 7 days = about
    -- 42,000 kills. Each count = ~95 percent of what that many kills drop, so
    -- every goal finishes around day 6.5-7 (garland 1.0 -> ~420 drops, needs
    -- 400; toys 0.6 -> ~252, 240; balls 0.4 -> ~168, 160; hat 0.2 -> ~84, 80
    -- (vanilla Christmas loot has hats too); star 0.1 -> ~42, 40). 920 items
    -- in all. Counts are read live: an admin can change them mid-event.
    sandbox = {
        XmasNeedGarland = 400, XmasNeedToys = 240, XmasNeedBalls = 160, XmasNeedHat = 80, XmasNeedStar = 40,
        XmasDropGarland = 1.0, XmasDropToys = 0.6, XmasDropBalls = 0.4, XmasDropHat = 0.2, XmasDropStar = 0.1,
        XmasDropPresent = 0.1,
    },
})
