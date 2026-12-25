--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 17 Geologist (Flint Knapping + Foraging)
--
--   Stone Identification  right-click a stone, ore or gem: what it is and what
--                         it is good for (client/RNR_Cards.lua)
--   Stone Seeker          stones show up 15 percent more often while foraging
--   Precise Knapping      one more piece out of a stone, 1 time in 5
--   Stone Refinement      stones become flakes, blades, flat stones, a whetstone
--   Geological Survey     ULTIMATE: one special spot near you, marked; go there
--                         and take what the ground hides, within a day
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.StoneKnapper = K.StoneKnapper or {}
local J = K.StoneKnapper
local function LOG(fmt, ...) K.log("StoneKnapper", fmt, ...) end
local ID = "stone_knapper."
local KNOW, SEEKER, PRECISE, REFINE, SURVEY = ID .. "stone_identification", ID .. "stone_seeker", ID .. "precise_knapping", ID .. "stone_refinement", ID .. "geological_survey"
J.NEAR, J.FAR, J.HOURS, J.REACH, J.EXTRA, J.FIND = 15, 45, 24, 2, 20, 1.15

-- kind and use of a stone: ic = picture, use = text
J.STONES = {
    Stone2 = "tool", FlatStone = "grind", LargeStone = "grind", Limestone = "lime", FlintNodule = "knap", SharpedStone = "knap", Clay = "clay", Charcoal = "fuel", Coal = "fuel",
    IronOre = "smelt", CopperOre = "smelt", IronScrap = "smelt", CopperScrap = "smelt", SteelScrap = "smelt", SilverScrap = "smelt", GoldScrap = "smelt",
    Amethyst = "gem", Diamond = "gem", Emerald = "gem", Ruby = "gem", Sapphire = "gem", Whetstone = "whet", CrudeWhetstone = "whet",
}
J.USE_IC = { tool = "stone", grind = "rock", lime = "wall", knap = "flint", clay = "pot", fuel = "fire", smelt = "iron", gem = "gem", whet = "whet" }
FX.def(KNOW, {})
FX.def(SEEKER, {})
N.forage(SEEKER, { Stones = true }, function() return J.FIND end)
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

-- ------------------------------------------------------------------ one more piece: the game's own knapping and our table
J.KNAP = {}
for _, x in ipairs({ "MakeLargeStoneAxeHead", "MakeLongStoneBlade", "MakeSharpFlintFlake", "MakeStoneAwl", "MakeStoneBlade", "MakeStoneBladeSaw", "MakeStoneBladeScythe", "MakeStoneChisel", "MakeStoneDrill", "MakeStoneMaulHead", "RemakeLongStoneBlade", "RNR:flake", "RNR:blade", "RNR:long", "RNR:flat" }) do J.KNAP[x] = true end
FX.def(PRECISE, {})
N.on("crafted", PRECISE, function(p, recipe, new)
    if not J.KNAP[recipe] or not new[1] or FX.rand(100) >= K.capped("Yield", J.EXTRA / 100) * 100 then return end
    local t = tostring(call(new[1], "getFullType"))
    if N.give(p, t) then
        LOG("%s: one more piece (%s)", K.nameOf(p), t)
        FX.tell(p, "IGUI_RNR_Msg_morePiece", "item:" .. t)
    end
end)

-- ------------------------------------------------------------------ the survey: one spot
-- { type, how many, chance }
J.LOOT = {
    { "FlintNodule", 4, 18 }, { "Limestone", 4, 14 }, { "Clay", 6, 14 }, { "Charcoal", 5, 10 }, { "IronScrap", 5, 12 }, { "CopperScrap", 5, 10 }, { "SilverScrap", 3, 7 }, { "GoldScrap", 2, 4 },
    { "Amethyst", 1, 4 }, { "Emerald", 1, 2 }, { "Sapphire", 1, 2 }, { "Ruby", 1, 2 }, { "Diamond", 1, 1 },
}
-- open ground you can stand on, in a place where the game has stones
function J.good(x, y)
    local sq = call(getCell and getCell(), "getGridSquare", x, y, 0)
    if not sq or call(sq, "isOutside") ~= true or call(sq, "isFree", false) ~= true then return false end
    local props = call(sq, "getProperties")
    if props and props.has and IsoFlagType and call(props, "has", IsoFlagType.water) == true then return false end
    return J.rich(x, y) > 0
end
function J.spot(p)
    local px, py = FX.pos(p)
    for _ = 1, 120 do
        local a, d = FX.rand(360) * math.pi / 180, J.NEAR + FX.rand(math.max(0, J.FAR - J.NEAR) + 1)
        local x, y = math.floor(px + math.cos(a) * d), math.floor(py + math.sin(a) * d)
        if J.good(x, y) then return x, y, d end
    end
    return nil
end
function J.pick()
    local roll = FX.rand(100)
    for _, q in ipairs(J.LOOT) do
        if roll < q[3] then return "Base." .. q[1], q[2] end
        roll = roll - q[3]
    end
    return "Base.FlintNodule", 4
end
local function show(p, s)
    if not s then return K.toClient(p, "prey", { ab = SURVEY }) end
    K.toClient(p, "prey", { ab = SURVEY, x = s[1], y = s[2], left = 4000 })
end
FX.def(SURVEY, {
    cd = 1800,
    use = function(p, e)
        local x, y, d = J.spot(p)
        if not x then return false, "IGUI_RNR_Why_noStones" end
        e.spot = { x, y, K.worldHours() }
        LOG("%s surveyed: a spot at %d, %d (%d tiles)", K.nameOf(p), x, y, d)
        show(p, e.spot)
        K.toClient(p, "marks", FX.marksOf(p, e))
        local px, py = FX.pos(p)
        return true, "IGUI_RNR_Msg_survey", tostring(math.floor(d + 0.5)), "IGUI_RNR_Way_" .. N.way(x - px, y - py)
    end,
})
FX.eachSecond(SURVEY, function(p, e)
    local s = e.spot
    if not s then return end
    if K.worldHours() - s[3] >= J.HOURS then
        e.spot = nil
        show(p, nil)
        return FX.tell(p, "IGUI_RNR_Msg_surveyOver", nil, nil, true)
    end
    local x, y, z = FX.pos(p)
    if z ~= 0 or (x - s[1] - 0.5) ^ 2 + (y - s[2] - 0.5) ^ 2 > J.REACH * J.REACH or not FX.onFoot(p) then return show(p, s) end
    e.spot = nil
    show(p, nil)
    local t, n = J.pick()
    local got = 0
    for _ = 1, n do if N.give(p, t) then got = got + 1 end end
    FX.xp(p, "PlantScavenging", 25)
    LOG("%s took %d x %s from the spot", K.nameOf(p), got, t)
    FX.tell(p, "IGUI_RNR_Msg_surveyDone", "item:" .. t, tostring(got))
    K.toClient(p, "marks", FX.marksOf(p, e))
end)
FX.mark(SURVEY, function(p, e)
    local s = e.spot
    if not s then return {} end
    return { { x = s[1], y = s[2], ic = "ic_gem" } }
end)

return J
