--============================================================================
-- HARMONIE - Event Nor Eated: the Christmas tree event (1.0.0)
--
-- Items, models and tree pictures: "Christmas Time" (Workshop 2903870217),
-- used with its author's permission (module HARMONIE_EVT, no crafting, no
-- loot spawn). An admin places a bare tree; players bring what zombies drop:
--   Garland              -> the tree gets its lights      (layer garland)
--   handmade toy box     -> handmade toys on it            (layer orn)
--   ornament ball set    -> ornament balls (shown over the toys) (layer orn)
--   Santa hat            -> a Santa hat on top             (layer top)
--   tree topper star     -> a star on top (shown over the hat) (layer top)
-- Owner 2026-12-18: any item, any time, any order, by anyone -- no goal
-- waits for another (no `after`).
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
    header = "media/textures/HARMONIE_EVT_UI/header_xmas.png",   -- pixel strip over the Decorate tab
    complete = "media/textures/HARMONIE_EVT_UI/complete.png",    -- pixel ribbon when every goal is done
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
          name = "IGUI_EVT_Xmas_Goal_balls" },
        { id = "hat", layer = "top", value = "hat", items = { "Base.Hat_SantaHat", "Base.Hat_SantaHatGreen" }, needKey = "XmasNeedHat",
          name = "IGUI_EVT_Xmas_Goal_hat" },
        { id = "star", layer = "top", value = "star", items = { M .. "ChristmasTreeTopper" }, needKey = "XmasNeedStar",
          name = "IGUI_EVT_Xmas_Goal_star" },
    },
    drops = {
        { item = M .. "Garland", key = "XmasDropGarland" },
        { item = M .. "JunkTreeDecorations", key = "XmasDropToys" },
        { item = M .. "ChristmasToysSet", key = "XmasDropBalls" },
        { item = "Base.Hat_SantaHat", key = "XmasDropHat" },
        { item = M .. "ChristmasTreeTopper", key = "XmasDropStar" },
    },
    -- this event's sandbox options and their defaults (sandbox-options.txt
    -- has the same numbers: tools/texts_evt.py writes both). Counts and
    -- chances are both sandbox options, read live.
    -- Owner 2026-12-18: 10 players online on average, 7 days, 24 h; counts
    -- garland 1000, toys 500, balls 300, hat 150, star 5 -- "work out the
    -- drop rates instead". ~60 kills a player-hour x 10 x 24 h x 7 days =
    -- ~100,800 kills. Each chance = count / (0.95 x kills) so the expected
    -- drops are ~5 percent above the count and every big goal ends around
    -- day 6.6-7 (garland 1.05 -> ~1058, toys 0.52 -> ~524, balls 0.31 ->
    -- ~312, hat 0.16 -> ~161 -- vanilla holiday loot has hats too). The
    -- star is luck with so few (owner: chance 0.01): ~10 drop in the week;
    -- 7 needed = 87.5 percent chance by day 7, the 7th on average day 4.9
    -- (10 would be a coin toss by the end). It ends before the rest; the
    -- tree is complete only when all five are done.
    -- Present boxes do not drop (owner: kept for something else).
    -- 1.8.0: what a pair of Peeking Glasses costs (EVT_Swap.lua, tab "swap")
    swaps = {
        { id = "garland", goal = "garland", needKey = "SwapNeedGarland" },
        { id = "toys", goal = "toys", needKey = "SwapNeedToys" },
        { id = "balls", goal = "balls", needKey = "SwapNeedBalls" },
        { id = "hat", goal = "hat", needKey = "SwapNeedHat" },
        { id = "star", goal = "star", giveKey = "SwapStarGives" },
    },
    sandbox = {
        SwapNeedGarland = 20, SwapNeedToys = 10, SwapNeedBalls = 5, SwapNeedHat = 2, SwapStarGives = 10,
        XmasNeedGarland = 1000, XmasNeedToys = 500, XmasNeedBalls = 300, XmasNeedHat = 150, XmasNeedStar = 7,
        XmasDropGarland = 1.05, XmasDropToys = 0.52, XmasDropBalls = 0.31, XmasDropHat = 0.16, XmasDropStar = 0.01,
    },
})
