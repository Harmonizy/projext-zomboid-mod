--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 11 Rancher (Husbandry + Farming)
--
--   Farm Management     the farm board: every animal and plant near you in
--                       pictures (client/RNR_Farm.lua)
--   Efficient Feeding   feed put into a trough counts 15 percent more
--   Organic Fertilizer  dung becomes fertilizer or compost
--   Selective Breeding  an animal's card shows its genes and the best mate near
--   Pedigree Breeding   one female near you: with young of the best male near,
--                       or her pregnancy a quarter further
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Rancher = K.Rancher or {}
local J = K.Rancher
local function LOG(fmt, ...) K.log("Rancher", fmt, ...) end
local ID = "rancher."
local FEED, FERT, BREED, PEDI = ID .. "efficient_feeding", ID .. "organic_fertilizer", ID .. "selective_breeding", ID .. "pedigree_breeding"
J.FEED, J.STEP, J.FEMALE, J.MALE = 1.15, 0.25, 5, 20

FX.def(ID .. "farm_management", {})
FX.def(FEED, {})
FX.def(FERT, {})
FX.def(BREED, {})

local DUNG = N.set({ "Dung_Chicken", "Dung_Cow", "Dung_Deer", "Dung_Mouse", "Dung_Pig", "Dung_Rabbit", "Dung_Raccoon", "Dung_Rat", "Dung_Sheep", "Dung_Turkey" })
local SACK = N.set({ "EmptySandbag" })
N.craft(FERT, {
    { id = "fert", out = "Base.Fertilizer", ic = "ic_plant", sec = 6, needs = { { types = DUNG, n = 6, ic = "ic_dung", key = "IGUI_RNR_Need_dung" }, { types = SACK, n = 1, ic = "ic_bag", key = "IGUI_RNR_Need_sack" } }, xp = { "Farming", 10 } },
    { id = "comp", out = "Base.CompostBag", ic = "ic_leaf", sec = 6, needs = { { types = DUNG, n = 4, ic = "ic_dung", key = "IGUI_RNR_Need_dung" }, { types = SACK, n = 1, ic = "ic_bag", key = "IGUI_RNR_Need_sack" } }, xp = { "Farming", 5 } },
})

-- ------------------------------------------------------------------ genes: 0 .. 1, best = 1
J.GENES = { "maxSize", "meatRatio", "strength", "resistance", "fertility", "lifeExpectancy", "hungerResistance", "thirstResistance", "ageToGrow", "maxMilk", "milkInc", "maxWool", "woolInc", "eggSize", "eggClutch", "stress", "aggressiveness" }
J.LOW = { stress = true, aggressiveness = true }      -- less is better
function J.gene(a, name)
    local g = call(a, "getUsedGene", name)
    local v = tonumber(call(g, "getCurrentValue"))
    if not v then return nil end
    v = math.max(0, math.min(1, v))
    return J.LOW[name] and 1 - v or v, v
end
function J.worth(a)
    local s, n = 0, 0
    for _, name in ipairs(J.GENES) do
        local v = J.gene(a, name)
        if v then s, n = s + v, n + 1 end
    end
    return n > 0 and s / n or 0, n
end
local function grown(a) return call(a, "isBaby") ~= true and call(a, "isDead") ~= true end
-- the best grown male (or female) of the same kind near an animal
function J.mate(a, range, female)
    local x, y = FX.pos(a)
    local kind = N.kind(call(a, "getAnimalType"))
    local best, worth
    for _, q in ipairs(N.animals(x, y, range, function(b) return b ~= a and grown(b) and (call(b, "isFemale") == true) == (female == true) and N.kind(call(b, "getAnimalType")) == kind end)) do
        local w = J.worth(q.a)
        if not best or w > worth then best, worth = q, w end
    end
    return best, worth
end

function J.wrap(why)
    if J.wrapped or type(SFeedingTroughSystemCommand) ~= "function" then return end
    J.wrapped = true
    local orig = SFeedingTroughSystemCommand
    SFeedingTroughSystemCommand = function(command, player, args, ...)
        if command == "addFeed" and type(args) == "table" and tonumber(args.amount) and K.has(player, FEED) then
            local more = {}
            for k, v in pairs(args) do more[k] = v end
            more.amount = args.amount * J.FEED
            K.logOnce("feed:" .. K.nameOf(player), "Rancher", "%s fills a trough: %s counts as %.2f (logged once)", K.nameOf(player), tostring(args.amount), more.amount)
            return orig(command, player, more, ...)
        end
        return orig(command, player, args, ...)
    end
    LOG("the troughs are watched (%s)", why)
end
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() J.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() J.wrap("server started") end) end
end

-- ------------------------------------------------------------------ pedigree: the same calls as the game's own animal commands
FX.def(PEDI, {
    cd = 3600,
    use = function(p)
        local x, y = FX.pos(p)
        local list = N.animals(x, y, J.FEMALE, function(a) return call(a, "isFemale") == true and grown(a) and not N.wild(a) end)
        if #list == 0 then return false, "IGUI_RNR_Why_noFemale", J.FEMALE end
        for _, q in ipairs(list) do
            local d = call(q.a, "getData")
            if d and call(d, "isPregnant") == true and d.setPregnancyTime then
                local t, all = tonumber(call(d, "getPregnancyTime")) or 0, tonumber(call(d, "getPregnantPeriod")) or 0
                if all > 0 and t < all then
                    call(d, "setPregnancyTime", math.min(all, math.floor(t + all * J.STEP + 0.5)))
                    LOG("%s: the pregnancy of a %s goes on: %s -> %s of %s", K.nameOf(p), tostring(call(q.a, "getAnimalType")), tostring(t), tostring(call(d, "getPregnancyTime")), tostring(all))
                    return true, "IGUI_RNR_Msg_pregnant"
                end
            end
        end
        for _, q in ipairs(list) do
            local d = call(q.a, "getData")
            if d and d.setFertilized and d.setMaleGenome and call(d, "isPregnant") ~= true and call(d, "isFertilized") ~= true then
                local male = J.mate(q.a, J.MALE, false)
                local genome = male and call(male.a, "getFullGenome")
                if genome then
                    call(d, "setMaleGenome", genome)
                    call(d, "setFertilized", true)
                    LOG("%s: a %s will have young of the best male near", K.nameOf(p), tostring(call(q.a, "getAnimalType")))
                    return true, "IGUI_RNR_Msg_fertile", "IGUI_RNR_An_" .. (N.kind(call(q.a, "getAnimalType")) or "other")
                end
            end
        end
        return false, "IGUI_RNR_Why_noMale", J.MALE
    end,
})

return J
