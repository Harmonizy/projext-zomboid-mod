--============================================================================
-- HARMONIE - Event Nor Eated: TEMPLATE for a new event (switched off)
--
-- How to add an event (e.g. Halloween, Songkran, Lunar New Year):
--  1. Copy this file to Events/EVT_<Name>.lua, set a new `id` and
--     `enabled = true`.
--  2. Items: put the item scripts in media/scripts/HARMONIE_EVT_<name>.txt
--     (module HARMONIE_EVT), their models in media/models_x/HARMONIE_EVT/,
--     icons as media/textures/Item_HEVT_<Name>.png. Vanilla items work too
--     ("Base.Pumpkin").
--  3. The object an admin places: any sprite of the game or of a tile pack
--     of ours (mod.info pack= / tiledef=). `looks` picks the sprite from the
--     layer values; or write `look = function(def, inst) ... end`.
--  4. Texts: add the keys below to tools/texts_evt.py (EN + TH), the
--     sandbox options there too (they become sandbox-options.txt), then run
--     python3 mods/HARMONIE_EventNorEated/tools/texts_evt.py
--  5. Window colours: `theme` (0..1 RGB). Tab picture: `tabIcon`.
-- Everything else -- the admin right-click to place it, the window, giving
-- items, progress, helpers list, zombie drops, protection of the object, MP
-- sync -- comes from the core (EVT_Core / EVT_Server / client files).
--
-- Rules each goal follows: { id, layer, value, items = { types }, needKey
-- (sandbox option) or need = n, after = another goal's id (opens when that
-- one is done), name = text key }. A layer's value = the LAST finished goal
-- of that layer in this list (so a later goal "upgrades" the look).
--============================================================================

require "HARMONIE_EVT/EVT_Core"
local E = HARMONIE_EVT

E.register({
    enabled = false,                 -- <- true to switch the event on
    id = "template",
    name = "IGUI_EVT_Template_Name",
    desc = "IGUI_EVT_Template_Desc",
    objectName = "IGUI_EVT_Template_Object",
    theme = {
        bg = { 0.08, 0.06, 0.10 }, head = { 0.45, 0.22, 0.05 }, card = { 0.13, 0.10, 0.16 }, line = { 0.85, 0.55, 0.20 },
        accent = { 1.00, 0.65, 0.20 }, accent2 = { 0.60, 0.35, 0.85 }, text = { 0.96, 0.94, 0.90 }, dim = { 0.70, 0.66, 0.72 },
        good = { 0.55, 0.90, 0.50 }, bad = { 1.00, 0.45, 0.40 }, bar = { 0.95, 0.55, 0.15 }, barBg = { 0.05, 0.04, 0.06 },
        snow = false,
    },
    tabIcon = "media/textures/HARMONIE_EVT_UI/tab_template.png",
    variants = { { id = "A", name = "IGUI_EVT_Template_Var_A" } },
    defaultVariant = "A",
    layers = { { id = "lantern", base = "0" } },
    looks = {
        A = {
            ["0"] = { sprite = "location_community_cemetary_01_0" },   -- an example sprite
            ["1"] = { sprite = "location_community_cemetary_01_1" },
        },
    },
    goals = {
        { id = "pumpkins", layer = "lantern", value = "1", items = { "Base.Pumpkin" }, needKey = "TemplateNeedPumpkins",
          name = "IGUI_EVT_Template_Goal_pumpkins" },
    },
    drops = {
        { item = "Base.Pumpkin", key = "TemplateDropPumpkin" },
    },
    sandbox = { TemplateNeedPumpkins = 10, TemplateDropPumpkin = 1.0 },
})
