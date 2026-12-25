--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 10 Butcher (Butchering + Husbandry)
--
--   Meat Estimation   a living or dead animal's card says how much meat it
--                     gives, on the ground and on a hook (client/RNR_Cards.lua)
--   Swift Butchering  all work on a carcass takes 20 percent less time
--   Complete Harvest  bones, sinew and lard that would be thrown away
--   Special Cuts      prepare a carcass (right-click it): its meat fills a
--                     quarter more
--   Premium Meat      ULTIMATE: the carcass next to you gives 30 percent more
--                     meat, and every piece of it is prime
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Work"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Livestock = K.Livestock or {}
local J = K.Livestock
local function LOG(fmt, ...) K.log("Livestock", fmt, ...) end
local ID = "livestock_producer."
local EST, SWIFT, CUTS, ALL, PREM = ID .. "meat_estimation", ID .. "swift_butchering", ID .. "special_cuts", ID .. "complete_harvest", ID .. "premium_meat"
J.FASTER, J.CUT, J.ALL_CHANCE, J.PRIME, J.REACH = 0.20, 1.25, 40, 0.30, 3

FX.def(EST, {})
FX.def(SWIFT, {})
FX.work({ "ISButcherAnimal", "ISCutAnimalOnHook", "ISRemoveMeatFromAnimal", "ISRemoveLeatherFromAnimal", "ISRemoveHeadFromAnimal", "ISGetAnimalBones", "ISGatherBloodFromAnimal" }, SWIFT, function() return J.FASTER end)

-- the game's own sum (ButcheringUtil.addAnimalPart): pieces of meat, least - most
-- full = type + breed, size = the animal's size, ratio = its meat gene, skill = Butchering
function J.estimate(full, size, ratio, skill)
    local d = AnimalPartsDefinitions and AnimalPartsDefinitions.animals and AnimalPartsDefinitions.animals[full]
    if type(d) ~= "table" or type(d.parts) ~= "table" then return nil end
    size, ratio = tonumber(size) or 1, tonumber(ratio) or 1
    if ratio <= 0 then ratio = 1 end
    local up = 1 + math.floor((tonumber(skill) or 0) / 2) / 10
    -- one = pieces whose number is fixed (a hen is one whole hen)
    local lo, hi, bones, one = 0, 0, 0, 0
    for _, q in pairs(d.parts) do
        if q.item ~= "Base.AnimalSinew" then
            local a, b, n = tonumber(q.minNb) or 0, tonumber(q.maxNb) or 0, tonumber(q.nb) or 0
            if n > 0 then one = one + n
            elseif b > 0 then lo, hi = lo + math.max(0, a) * size * ratio, hi + b * size * ratio * up end
        end
    end
    for _ in pairs(type(d.bones) == "table" and d.bones or {}) do bones = bones + 1 end
    return { g1 = one + math.floor(lo * 0.6), g2 = one + math.ceil(hi * 0.6), h1 = one + math.floor(lo * 2.8), h2 = one + math.ceil(hi * 2.8), hide = d.leather ~= nil, bones = bones, feather = d.feather ~= nil }
end

-- ------------------------------------------------------------------ special cuts: a mark on the carcass near you
FX.def(CUTS, {})
local TOOL = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }
local function near(p)
    for _, q in ipairs(N.carcasses(p, 2)) do
        local md = call(q.b, "getModData")
        if md and not md.RNR_cuts and not md.RNR_cut then return q.b, md end
    end
end
J.near = near
N.work(CUTS, {
    sec = 5, tool = TOOL, ic = "paw", title = "IGUI_RNR_Bn_carcass",
    test = function(p) if near(p) then return true end return false, "IGUI_RNR_Why_noCarcass" end,
    run = function(p)
        local b, md = near(p)
        md.RNR_cuts = K.nameOf(p)
        if isServer and isServer() then call(b, "transmitModData") end
        FX.xp(p, "Butchering", 15)
        LOG("%s prepared a carcass for special cuts (%s)", K.nameOf(p), tostring(call(b, "getCarcassName")))
        return true, "IGUI_RNR_Msg_cuts"
    end,
})
N.on("part", CUTS, function(p, new, carcass)
    local md = call(carcass, "getModData")
    if not md or not md.RNR_cuts then return end
    for _, it in ipairs(new) do if N.isFood(it) then N.scale(it, 1 + K.capped("Yield", J.CUT - 1)); N.sync(p, it) end end
    K.logOnce("cuts:" .. K.nameOf(p), "Livestock", "%s cuts special pieces: x%.2f (logged once)", K.nameOf(p), J.CUT)
end)

-- ------------------------------------------------------------------ nothing thrown away
FX.def(ALL, {})
local BIG = { cow = true, pig = true, deer = true, sheep = true }
N.on("hide", ALL, function(p, body, how)
    if how ~= "cut" then return end
    local md = call(body, "getModData")
    local kind = N.kind(md and md.AnimalType)
    local list = BIG[kind] and { "AnimalSinew", "AnimalBone", kind == "pig" and "Lard" or "LargeAnimalBone" } or { "SmallAnimalBone" }
    local got = 0
    for _, t in ipairs(list) do
        if FX.rand(100) < J.ALL_CHANCE and N.give(p, "Base." .. t) then got = got + 1 end
    end
    if got > 0 then
        LOG("%s: %d thing(s) more out of a carcass (%s)", K.nameOf(p), got, tostring(kind))
        FX.tell(p, "IGUI_RNR_Msg_harvest", tostring(got))
    end
end)

-- ------------------------------------------------------------------ one carcass, all prime
local function body(p)
    for _, q in ipairs(N.carcasses(p, J.REACH)) do
        local md = call(q.b, "getModData")
        if md and not md.RNR_prime and not md.RNR_cut then return q.b, md end
    end
    return nil
end
FX.def(PREM, {
    cd = 1200, lack = N.lacks({ tool = TOOL }, { { "ic_paw", "carcass", function(p) return body(p) ~= nil end } }),
    use = function(p)
        if not N.has(p, N.KNIFE) then return false, "IGUI_RNR_Why_noKnife" end
        local b, md = body(p)
        if not b then return false, "IGUI_RNR_Why_noCarcass" end
        md.RNR_prime = K.nameOf(p)
        -- the game's own number for how much meat it gives
        md.meatRatio = (tonumber(md.meatRatio) or 1) * (1 + N.ultYield(md, J.PRIME))
        if isServer and isServer() then call(b, "transmitModData") end
        LOG("%s: prime cut on a carcass (%s)", K.nameOf(p), tostring(call(b, "getCarcassName")))
        return true, "IGUI_RNR_Msg_premium"
    end,
})
N.on("part", PREM, function(p, new, carcass)
    local md = call(carcass, "getModData")
    if not md or not md.RNR_prime then return end
    for _, it in ipairs(new) do
        if N.isFood(it) then
            local m = call(it, "getModData")
            m.RNR_prem, m.RNR_by = true, md.RNR_prime
            N.sync(p, it)
        end
    end
    K.logOnce("prime:" .. K.nameOf(p), "Livestock", "%s cuts prime pieces (logged once)", K.nameOf(p))
end)

return J
