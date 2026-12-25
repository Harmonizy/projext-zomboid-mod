--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 17 Stone Knapper (Flint Knapping + Foraging)
--
--   Mineral Sense     while searching: how good this place is for stones, on
--                     the screen (client/RNR_Hud2.lua)
--   Stone Seeker      stones show up a quarter more often while foraging
--   Stone Refinement  stones become flakes, blades, flat stones, a whetstone
--   Gem Prospecting   a stone you find may hide flint, ore or a gem
--   Geological Survey 40 tiles around you for a day: twice the stones and
--                     twice the luck; the place then rests a week
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.StoneKnapper = K.StoneKnapper or {}
local J = K.StoneKnapper
local function LOG(fmt, ...) K.log("StoneKnapper", fmt, ...) end
local ID = "stone_knapper."
local SENSE, SEEKER, REFINE, GEM, SURVEY = ID .. "mineral_sense", ID .. "stone_seeker", ID .. "stone_refinement", ID .. "gem_prospecting", ID .. "geological_survey"
J.R, J.HOURS, J.REST, J.LUCK = 40, 24, 168, 10

FX.def(SENSE, {})
FX.def(SEEKER, {})
N.forage(SEEKER, { Stones = true }, 1.25)
-- the game's weight of the group "Stones" in the zone at x, y -> 0 .. 120, zone name
function J.rich(x, y)
    if not forageSystem or not forageSystem.getDefinedZoneAt then return 0, nil end
    local ok, def = pcall(forageSystem.getDefinedZoneAt, x, y)
    local name = ok and type(def) == "table" and def.name or nil
    local cat = forageSystem.catDefs and forageSystem.catDefs.Stones
    local n = name and type(cat) == "table" and type(cat.zones) == "table" and cat.zones[name] or nil
    return tonumber(n) or 0, name
end

FX.def(REFINE, {})
local HAM = { types = N.HAMMER, ic = "ic_flint", key = "IGUI_RNR_Need_hammer" }
local function one(t, n, ic, key) return { { types = N.set({ t }), n = n, ic = ic, key = key } } end
N.craft(REFINE, {
    { id = "flake", out = "Base.SharpedStone", n = 2, ic = "ic_flake", sec = 4, needs = one("FlintNodule", 1, "ic_flint", "IGUI_RNR_Need_flint"), tool = HAM, xp = { "FlintKnapping", 10 } },
    { id = "blade", out = "Base.StoneBlade", ic = "ic_knife", sec = 4, needs = one("SharpedStone", 1, "ic_flake", "IGUI_RNR_Need_flake"), tool = HAM, xp = { "FlintKnapping", 20 } },
    { id = "long", out = "Base.StoneBladeLong", ic = "ic_sword", sec = 5, needs = one("FlintNodule", 1, "ic_flint", "IGUI_RNR_Need_flint"), tool = HAM, xp = { "FlintKnapping", 40 } },
    { id = "flat", out = "Base.FlatStone", n = 2, ic = "ic_stone", sec = 6, needs = one("LargeStone", 1, "ic_rock", "IGUI_RNR_Need_large"), tool = HAM, xp = { "FlintKnapping", 15 } },
    { id = "whet", out = "Base.CrudeWhetstone", ic = "ic_whet", sec = 4, needs = one("Stone2", 2, "ic_stone", "IGUI_RNR_Need_stone"), xp = { "FlintKnapping", 10 } },
})

-- ------------------------------------------------------------------ the survey
function J.inside(e, x, y)
    local s = e and e.survey
    return s ~= nil and K.worldHours() - s[3] < J.HOURS and (x - s[1]) ^ 2 + (y - s[2]) ^ 2 <= J.R * J.R
end
local function at(p, e)
    local x, y = FX.pos(p)
    return J.inside(e, x, y)
end
FX.eachSecond(SURVEY, function(p, e) FX.num(p, SURVEY, at(p, e) and 1 or 0) end)
N.forage(SURVEY, { Stones = true }, function(p)
    if K.authority() then return at(p, S.entry(p)) and 2 or 1 end
    return K.Hud and K.Hud.num[SURVEY] == 1 and 2 or 1
end)

FX.def(GEM, {})
local STONES = N.set({ "SharpedStone", "FlintNodule", "Stone2", "FlatStone", "LargeStone", "Limestone" })
J.LOOT = { { "FlintNodule", 45 }, { "SharpedStone", 25 }, { "Amethyst", 9 }, { "Emerald", 6 }, { "Sapphire", 6 }, { "Ruby", 5 }, { "Diamond", 4 } }
N.on("found", GEM, function(p, list)
    local stone = false
    for _, t in ipairs(list) do stone = stone or STONES[t] == true end
    if not stone then return end
    local luck = J.LUCK * (at(p, S.entry(p)) and 2 or 1)
    if FX.rand(100) >= luck then return end
    local roll, pick = FX.rand(100), nil
    for _, q in ipairs(J.LOOT) do
        if not pick and roll < q[2] then pick = q[1] end
        roll = roll - q[2]
    end
    pick = "Base." .. (pick or "FlintNodule")
    if N.give(p, pick) then
        LOG("%s: a stone hid %s", K.nameOf(p), pick)
        FX.tell(p, "IGUI_RNR_Msg_gem", "item:" .. pick)
    end
end)

FX.def(SURVEY, {
    cd = 1800,
    use = function(p, e)
        local x, y = FX.pos(p)
        local now, keep = K.worldHours(), {}
        for _, s in ipairs(e.surveys or {}) do
            if now - s[3] < J.REST then
                if (x - s[1]) ^ 2 + (y - s[2]) ^ 2 <= J.R * J.R then return false, "IGUI_RNR_Why_surveyed", math.ceil(J.REST - (now - s[3])) end
                keep[#keep + 1] = s
            end
        end
        local n = J.rich(x, y)
        if n <= 0 then return false, "IGUI_RNR_Why_noStones" end
        e.survey = { math.floor(x), math.floor(y), now }
        keep[#keep + 1] = { e.survey[1], e.survey[2], now }
        while #keep > 20 do table.remove(keep, 1) end
        e.surveys = keep
        LOG("%s surveyed %d, %d (stones %d)", K.nameOf(p), e.survey[1], e.survey[2], n)
        FX.num(p, SURVEY, 1)
        K.toClient(p, "marks", FX.marksOf(p, e))
        return true, "IGUI_RNR_Msg_survey", tostring(J.HOURS)
    end,
})
FX.mark(SURVEY, function(p, e)
    local s = e.survey
    if not s or K.worldHours() - s[3] >= J.HOURS then return {} end
    return { { x = s[1], y = s[2], ic = "ic_rock", r = J.R, ago = K.worldHours() - s[3] } }
end)

return J
