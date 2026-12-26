--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.1: ready made settings (shared)
--
-- Shown to admins next to their own saved ones. Read only: load one, change
-- what you like, open it or save it as your own. Name and story are texts of
-- the game (IGUI_TWID_Tpl_<id>, ..._t), so every player reads the story in
-- their own language as long as the admin does not write another one.
--
-- Only what differs from the normal values stands here (K.cleanCfg fills in
-- the rest). x, y = centre on the game's own map; any of them can be moved.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
K.Templates = K.Templates or {}
local M = K.Templates
local N, C, D = "normal", "contaminated", "danger"

M.LIST = {
    -- quiet places to begin with
    { id = "echo", x = 3636, y = 10924, cfg = { w = 260, minutes = 90, people = 12, zdens = 10, zsprint = 0, exits = 4, loot = 80, cars = 8 } },
    { id = "pholas", x = 7277, y = 8273, cfg = { w = 300, minutes = 90, people = 10, zdens = 5, zsprint = 0, exits = 3, loot = 70, lfood = 200, cars = 4 } },
    { id = "camp", x = 13818, y = 6712, cfg = { w = 240, minutes = 60, people = 8, zdens = 10, exits = 3, loot = 80, ltool = 180, lwear = 150, cars = 5 } },
    { id = "coalfield", x = 3466, y = 8239, cfg = { w = 260, minutes = 75, people = 12, zdens = 10, loot = 80, ltool = 200, cars = 8, ccond = 30 } },
    { id = "estate", x = 10079, y = 8237, cfg = { w = 220, minutes = 45, people = 8, zdens = 15, exits = 2, loot = 130, lfood = 150, cars = 4, ccond = 70 } },
    -- small towns
    { id = "riverside", x = 6104, y = 5214, cfg = { w = 340, minutes = 75, people = 20, zdens = 20, loot = 100, cars = 15 } },
    { id = "ekron", x = 811, y = 9677, cfg = { w = 300, minutes = 75, people = 16, zdens = 20, loot = 100, lfood = 130, cars = 12 } },
    { id = "irvington", x = 2204, y = 14097, cfg = { w = 320, minutes = 75, people = 16, zdens = 20, loot = 100, lmed = 130, cars = 12 } },
    { id = "brandenburg", x = 2194, y = 6029, cfg = { w = 340, minutes = 75, people = 20, zdens = 25, hot = 1, loot = 110, cars = 15 } },
    { id = "rosewood", x = 8105, y = 11579, cfg = { w = 320, minutes = 60, people = 20, zdens = 30, hot = 1, loot = 110, lweapon = 130, cars = 14 } },
    { id = "marchridge", x = 10089, y = 12698, cfg = { w = 320, minutes = 60, people = 16, zdens = 30, hot = 1, loot = 100, lammo = 170, cars = 12 } },
    { id = "muldraugh", x = 10737, y = 10225, cfg = { shape = "box", w = 280, h = 420, minutes = 60, people = 24, zdens = 35, zmax = 400, hot = 2, loot = 120, cars = 18 } },
    { id = "westpoint", x = 11920, y = 6899, cfg = { w = 360, minutes = 60, people = 24, zdens = 45, zmax = 450, hot = 2, loot = 130, cars = 20 } },
    -- one thing to look for
    { id = "logging", x = 10255, y = 9314, cfg = { w = 220, minutes = 45, people = 10, zdens = 25, exits = 2, loot = 80, ltool = 350, lfood = 40, cars = 6 } },
    { id = "dixie", x = 11611, y = 8882, cfg = { w = 220, minutes = 45, people = 10, zdens = 25, exits = 2, loot = 100, lfood = 170, cars = 8 } },
    { id = "station", x = 11646, y = 9950, cfg = { w = 220, minutes = 40, people = 12, kind = C, zdens = 25, exits = 2, hot = 1, loot = 110, ltool = 200, cars = 8, cfuel = 60 } },
    { id = "gunstore", x = 12254, y = 1298, cfg = { w = 180, minutes = 30, people = 8, party = 4, kind = C, zdens = 70, zsprint = 10, exits = 2, loot = 100, lweapon = 300, lammo = 300, cars = 6 } },
    { id = "police", x = 12505, y = 1655, cfg = { w = 200, minutes = 30, people = 10, kind = C, zdens = 65, zhealth = 125, zsprint = 10, exits = 2, loot = 100, lweapon = 250, lammo = 250, cars = 10 } },
    -- the bad air
    { id = "crossroads", x = 13774, y = 5834, cfg = { w = 260, minutes = 45, people = 20, kind = C, zdens = 60, zmax = 400, hot = 2, loot = 140, lwear = 200, cars = 20 } },
    { id = "peregrin", x = 12446, y = 3627, cfg = { w = 260, minutes = 45, people = 16, kind = C, zdens = 40, hot = 2, loot = 120, lmed = 180, cars = 12 } },
    { id = "race", x = 12231, y = 2756, cfg = { shape = "box", w = 420, h = 280, minutes = 45, people = 20, kind = C, zdens = 40, zmax = 400, zsprint = 15, hot = 2, loot = 100, ltool = 180, cars = 40, ccond = 60, cfuel = 60 } },
    { id = "university", x = 12409, y = 2191, cfg = { w = 300, minutes = 45, people = 16, kind = C, zdens = 60, zmax = 450, zsprint = 10, hot = 3, loot = 120, lother = 250, lmed = 150, cars = 10 } },
    { id = "baseball", x = 13025, y = 1579, cfg = { w = 260, minutes = 40, people = 16, kind = C, zdens = 90, zmax = 500, hot = 2, loot = 120, lfood = 180, cars = 12 } },
    { id = "expo", x = 12899, y = 1352, cfg = { w = 240, minutes = 40, people = 16, kind = C, zdens = 70, zmax = 400, hot = 3, loot = 140, lwear = 150, lammo = 150, cars = 10 } },
    { id = "ohiomall", x = 13575, y = 1458, cfg = { w = 260, minutes = 40, people = 16, kind = C, zdens = 80, zmax = 450, zsprint = 10, hot = 3, loot = 160, lwear = 200, cars = 16 } },
    -- where nobody should go
    { id = "prison", x = 7486, y = 11784, cfg = { w = 260, minutes = 40, people = 12, kind = D, zdens = 90, zmax = 500, zhealth = 150, zsprint = 15, exits = 2, hot = 3, loot = 120, lweapon = 250, lammo = 250, cars = 6 } },
    { id = "hospital", x = 13025, y = 2050, cfg = { w = 220, minutes = 35, people = 12, kind = D, zdens = 110, zmax = 450, zsprint = 10, exits = 2, hot = 4, loot = 130, lmed = 400, cars = 8 } },
    { id = "bigmall", x = 13351, y = 3102, cfg = { w = 300, minutes = 40, people = 20, kind = D, zdens = 100, zmax = 600, zsprint = 10, exits = 3, hot = 4, loot = 200, cars = 24 } },
    { id = "airport", x = 15404, y = 2952, cfg = { shape = "box", w = 500, h = 340, minutes = 50, people = 24, kind = D, zdens = 40, zmax = 600, zsprint = 20, exits = 3, hot = 4, loot = 160, ltool = 200, cars = 30, cfuel = 70 } },
    { id = "ruins", x = 13564, y = 4083, cfg = { w = 280, minutes = 35, people = 12, kind = D, zdens = 70, zmax = 400, zhealth = 150, zsprint = 25, exits = 2, hot = 6, loot = 220, cars = 10, ccond = 10 } },
    { id = "tower", x = 12778, y = 1566, cfg = { w = 160, minutes = 30, people = 8, party = 4, kind = D, zdens = 180, zmax = 450, zsprint = 15, exits = 1, hot = 3, loot = 250, cars = 6 } },
    { id = "checkpoint", x = 12499, y = 4400, cfg = { w = 240, minutes = 30, people = 12, kind = D, zdens = 80, zmax = 400, zhealth = 200, zsprint = 15, exits = 2, hot = 3, loot = 150, lweapon = 300, lammo = 350, cars = 12 } },
    -- under the ground
    { id = "b_shelter", x = 10600, y = 10560, cfg = { mode = "bunker", floors = 1, minutes = 30, people = 6, party = 4, kind = N, zdens = 20, zmax = 75, zsprint = 0, loot = 100, lfood = 170 } },
    { id = "b_clinic", x = 8300, y = 11300, cfg = { mode = "bunker", floors = 2, minutes = 40, people = 8, party = 4, kind = C, zdens = 30, zmax = 100, zsprint = 5, loot = 110, lmed = 200 } },
    { id = "b_works", x = 3700, y = 8450, cfg = { mode = "bunker", floors = 2, minutes = 40, people = 8, party = 4, kind = C, zdens = 40, zmax = 125, zsprint = 5, loot = 120, ltool = 200 } },
    { id = "b_metro", x = 12650, y = 2350, cfg = { mode = "bunker", floors = 3, minutes = 45, people = 8, party = 4, kind = C, zdens = 50, zmax = 200, zsprint = 15, loot = 130 } },
    { id = "b_army", x = 12750, y = 4500, cfg = { mode = "bunker", floors = 4, minutes = 60, people = 8, party = 4, kind = D, zdens = 50, zmax = 250, zhealth = 150, zsprint = 15, loot = 150, lweapon = 200, lammo = 250 } },
    { id = "b_zero", x = 9900, y = 10950, cfg = { mode = "bunker", floors = 5, minutes = 75, people = 6, party = 6, kind = D, zdens = 65, zmax = 400, zhealth = 200, zsprint = 25, loot = 200 } },
}
M.BY = {}
for _, q in ipairs(M.LIST) do M.BY[q.id] = q end
-- what came over the net: a known id or nothing
function M.id(s) return type(s) == "string" and M.BY[s] and s or nil end
function M.name(id) return K.T("IGUI_TWID_Tpl_" .. id) end
function M.story(id) return K.T("IGUI_TWID_Tpl_" .. id .. "_t") end
-- the story of an area or of a saved setting, for whoever reads it here
function M.storyOf(a)
    if a.desc and a.desc ~= "" then return a.desc end
    if a.tpl and M.BY[a.tpl] then return M.story(a.tpl) end
    return ""
end

return M
