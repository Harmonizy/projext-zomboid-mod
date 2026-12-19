--[[
    HARMONIE - Car for Crash 2.0: vehicle upgrades are CRAFTED kits (shared data)

    Owner 2026-12-02 (the design, in short):
      * Every SVU3 upgrade belongs to a group and a tier I-V; its stats come
        from the tier, not from SVU3:
          1 armor (windows, doors, hood, trunk, truck bed): wear per hit
            7 6 5 4 3 -- Light, Heavy, Reinforced, LightSpiked, HeavySpiked
          2 bullbar / plow: wear per hit 7 6 5 4 3 -- Small, Medium, Large,
            LargeSpiked, PlowSpiked
          3 engine: power +100 +150 +200 +350 +500 -- Small, Medium, Large,
            LargeRound, Piped; the snorkel is tier V and adds +100 (on top)
          4 wheel chains: wear per hit 7 6 5 4 3 (one look, tier from the kit)
          5 roof racks: capacity 10 15 20 35 50 (with / without lights are
            two kits; one look, tier from the kit)
          6 decorations: tier I, no stats, one kit per piece
        A model's Rusted look sits in the same tier. Models the owner did not
        name were placed by Claude (HCFC.ARMOR/BULLBAR/ENGINE below):
        Plow + PlowRusted = IV, Truck = III, SmallRound = I, LargeRound = IV.
      * A kit is crafted anywhere (the blue window's Craft tab) through jobs,
        each a minigame: welding I-V (MetalWelding 1-5, torch + mask) for
        groups 1-2, engine work I-V (Mechanics 1-5, wrench + ratchet) for 3,
        bending I-V (Mechanics 1-5, hammer + pipe wrench) for 4-5, coating
        (Glassmaking 2, paintbrush -- the kit comes out clean instead of
        Rusted) and wiring (Electricity 2, screwdriver -- anything with
        lights / electrics).
      * Tier III / IV / V kits also take Elunium / Oridecon / Bradium (The Way
        To Attack's ores; 20 each, sandbox) -- only when TWA is on.
      * Main materials: one of each listed item.
      * Installing needs no skill (the craft had them): the kit + a wrench,
        near the car.
]]--

HCFC = HCFC or {}
local H = HCFC

H.MODULE = "HARMONIE_CFC"       -- item module of the kits
H.CMD = "HARMONIE_CFC"          -- client / server commands
H.TIERS = 5
H.ROMAN = { "I", "II", "III", "IV", "V" }

local function log(fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    local side = (isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")
    print("[HARMONIE_SVU3][CFC][" .. side .. "] " .. (ok and msg or tostring(fmt)))
end
local seen = {}
local function logOnce(key, fmt, ...)
    if seen[key] then return end
    seen[key] = true
    log(fmt, ...)
end
H.log, H.logOnce = log, logOnce

-- ------------------------------------------------------------ stats by tier
H.WEAR = { 7, 6, 5, 4, 3 }            -- armor, bullbar, chains: condition lost per hit taken
H.POWER = { 100, 150, 200, 300, 500 } -- engine power added (2.0.5, owner: +10 / +15 / +20 / +30 / +50 hp)
H.SNORKEL_POWER = 100                 -- the snorkel (tier V), added on top of a scoop
-- 2.0.4 (owner 2026-12-04): roof racks V 130, IV 80, III 60, II 40, I 20
H.CAPACITY = { 20, 40, 60, 80, 130 }  -- roof racks
-- the game shows engine power / 10 as horsepower (SVU3's own sandbox "hp"
-- values are x 10 too): POWER 100 = +10 hp
H.HP_PER_POWER = 10
function H.hp(power) return math.floor((tonumber(power) or 0) / H.HP_PER_POWER + 0.5) end

-- ------------------------------------------------------------ model -> tier
H.ARMOR = {
    Light = 1, LightRusted = 1,
    Heavy = 2, HeavyRusted = 2,
    Reinforced = 3, ReinforcedRusted = 3,
    LightSpiked = 4, LightSpikedRusted = 4,
    HeavySpiked = 5, HeavySpikedRusted = 5,
    Paper = 1, PaperSpiked = 4,          -- not offered by SVU3 now; placed in case it comes back
}
H.BULLBAR = {
    Small = 1, Medium = 2, Large = 3, Truck = 3,
    LargeSpiked = 4, Plow = 4, PlowRusted = 4,
    PlowSpiked = 5, PlowSpikedRusted = 5,
}
H.ENGINE = {
    Small = 1, SmallRusted = 1, SmallRound = 1, SmallRoundRusted = 1,
    Medium = 2, MediumRusted = 2,
    Large = 3, LargeRusted = 3,
    LargeRound = 4, LargeRoundRusted = 4,
    Piped = 5, PipedRusted = 5, PipedPaper = 5,
    SnorkelLeft = 5, SnorkelRight = 5,
}

-- decoration parts -> their kit (one per piece)
H.DECOR_PART = {
    ATA2RoofLightbar = "Lightbar",
    ATA2RoofLightbarRoofRack = "LightbarRack",
    ATA2RoofLightFront = "RoofLightFront",
    ATA2Megaphone = "Megaphone",
    ATA2PoliceAntenna = "PoliceAntenna",
    ATA2RadioAntenna = "RadioAntenna",
    ATA2RoofTaxiSign = "TaxiSign",
    ATA2RoofTaxiAdvert = "TaxiAdvert",
    ATA2WheelType = "WheelType",
    ATA2Turret = "Turret",
}

-- the group of a part id (nil = not ours: left as SVU3 has it)
function H.groupOfPart(part)
    part = tostring(part or "")
    if part == "ATA2ProtectionWheels" then return "chain" end
    if part:sub(1, 14) == "ATA2Protection" then return "armor" end
    if part:sub(1, 11) == "ATA2Bullbar" then return "bullbar" end
    if part == "ATA2AirScoop" or part == "ATA2Snorkel" then return "engine" end
    if part == "ATA2InteractiveTrunkRoofRack" then return "rack" end
    if part == "ATA2InteractiveTrunkRoofRackLightbar" then return "rackLight" end
    if H.DECOR_PART[part] then return "decor" end
    return nil
end

local function stripScoop(model)
    model = tostring(model or "")
    local base = model:match("^(.-)Scoop$")
    return base and base ~= "" and base or model
end
function H.isRusted(model) return tostring(model or ""):find("Rusted", 1, true) ~= nil end

-- tier of a model on a part (nil = the tier comes from the kit: chains / racks; 1 = decor)
function H.tierOf(part, model)
    local g = H.groupOfPart(part)
    if g == "armor" then return H.ARMOR[stripScoop(model)] end
    if g == "bullbar" then return H.BULLBAR[model] end
    if g == "engine" then return H.ENGINE[model] end
    if g == "decor" then return 1 end
    return nil
end

-- ------------------------------------------------------------ kits
-- a kit's id: "<Base>_T<n>" (tiered) or "Decor_<Piece>", "_Rusted" appended
-- for the rusted look. Full type HARMONIE_CFC.<id>.
function H.kitId(base, tier, rusted)
    local id = base
    if tier then id = id .. "_T" .. tostring(tier) end
    if rusted then id = id .. "_Rusted" end
    return id
end
function H.fullType(id) return H.MODULE .. "." .. id end

local BASE_OF_GROUP = { armor = "Armor", bullbar = "Bullbar", engine = "Engine", chain = "Chain", rack = "Rack", rackLight = "RackLight" }

-- the kit that installs this model (full type)
function H.kitForModel(part, model, tier)
    local g = H.groupOfPart(part)
    if not g then return nil end
    if g == "decor" then return H.fullType(H.kitId("Decor_" .. H.DECOR_PART[part], nil, H.isRusted(model))) end
    local t = H.tierOf(part, model) or tier
    if not t then return nil end
    return H.fullType(H.kitId(BASE_OF_GROUP[g], t, H.isRusted(model)))
end

-- full type -> { id, base, group, tier, rusted, decor } (nil when not a kit)
local kitCache = {}
function H.parseKit(fullType)
    fullType = tostring(fullType or "")
    if kitCache[fullType] ~= nil then return kitCache[fullType] or nil end
    local id = fullType:match("^" .. H.MODULE .. "%.(.+)$")
    local info = false
    if id then
        local rusted = id:sub(-7) == "_Rusted"
        local core = rusted and id:sub(1, -8) or id
        local base, t = core:match("^(%a+)_T(%d)$")
        if base then
            for g, b in pairs(BASE_OF_GROUP) do
                if b == base then info = { id = id, base = base, group = g, tier = tonumber(t), rusted = rusted } end
            end
        else
            local piece = core:match("^Decor_(%a+)$")
            if piece then info = { id = id, base = "Decor_" .. piece, group = "decor", tier = 1, rusted = rusted, piece = piece } end
        end
    end
    kitCache[fullType] = info
    return info or nil
end

-- ------------------------------------------------------------ jobs
-- tools: list of slots, each a list of acceptable full types (any one)
local HAMMERS = { "Base.BallPeenHammer", "Base.BallPeenHammerForged", "Base.Hammer", "Base.HammerForged" }
local SCREWDRIVERS = { "Base.Screwdriver", "Base.Screwdriver_Old", "Base.Screwdriver_Improvised" }
H.JOBS = {
    weld = { skill = "MetalWelding", tiered = true, tools = { { "Base.BlowTorch" }, { "Base.WeldingMask" } }, torchUses = true },
    engine = { skill = "Mechanics", tiered = true, tools = { { "Base.Wrench" }, { "Base.Ratchet" } } },
    bend = { skill = "Mechanics", tiered = true, tools = { HAMMERS, { "Base.PipeWrench" } } },
    coat = { skill = "Glassmaking", level = 2, tools = { { "Base.Paintbrush" } } },
    circuit = { skill = "Electricity", level = 2, tools = { SCREWDRIVERS } },
}
H.JOB_ORDER = { "weld", "engine", "bend", "circuit", "coat" }
-- skill level a job needs at a tier
function H.jobLevel(job, tier)
    local j = H.JOBS[job]
    if not j then return 0 end
    if j.tiered then return math.max(1, math.min(5, tonumber(tier) or 1)) end
    return j.level or 1
end
-- installing / removing a kit on a car
H.INSTALL_TOOLS = { { "Base.Wrench" } }

-- ------------------------------------------------------------ recipes
-- one recipe per kit (the Rusted twin comes from the same recipe: crafted
-- without coating). rustable = SVU3 has a Rusted look for that tier.
local G1 = { "Base.SteelBar", "Base.SteelBarHalf", "Base.SteelPiece", "Base.SmallSheetMetal" }
local G2 = { "Base.SteelBar", "Base.SteelBarHalf", "Base.SteelBlock", "Base.NutsBolts", "Base.SteelPiece", "Base.SteelBarQuarter", "Base.SheetMetal" }
local G3 = { "Base.EngineParts", "Base.SmallSheetMetal", "Base.Screws", "Base.MetalPipe", "Base.SteelPiece", "Base.SteelBarHalf", "Base.NutsBolts" }
-- 2.1.1 (owner 2026-12-05: "use what the original mod used"): the wheel
-- chain item SVU3 installed (tsarslib "Chain" / โซ่ล้อ, ATAProtectionWheelsChain;
-- SVU3's own recipe cuts 2 from one Heavy Chain with bolt cutters) instead of
-- the vanilla Heavy Chain Link. A material entry may be a LIST of types: any
-- one of them (H.matType); tsarslib names it in module Base or ATA2.
H.WHEEL_CHAIN = { "Base.ATAProtectionWheelsChain", "ATA2.ATAProtectionWheelsChain" }
local G4 = { H.WHEEL_CHAIN, "Base.SteelPiece", "Base.NutsBolts" }
local G5 = { "Base.SteelBar", "Base.SteelBarHalf", "Base.SteelPiece", "Base.Screws" }
local G5L = { "Base.SteelBar", "Base.SteelBarHalf", "Base.SteelPiece", "Base.Screws", "Base.ElectricWire", "Base.LightBulb" }

H.GROUPS = { "armor", "bullbar", "engine", "chain", "rack", "rackLight", "decor" }
H.RECIPES = {}
H.RECIPE = {}
local function add(r)
    H.RECIPES[#H.RECIPES + 1] = r
    H.RECIPE[r.id] = r
end
for t = 1, 5 do
    add({ id = H.kitId("Armor", t), group = "armor", tier = t, jobs = { "weld" }, mats = G1, rustable = true, icon = "MetalSheetSmall" })
    add({ id = H.kitId("Bullbar", t), group = "bullbar", tier = t, jobs = { "weld" }, mats = G2, rustable = t >= 4, icon = "SteelBar_Whole" })
    add({ id = H.kitId("Engine", t), group = "engine", tier = t, jobs = { "engine" }, mats = G3, rustable = true, icon = "EngineParts" })
    add({ id = H.kitId("Chain", t), group = "chain", tier = t, jobs = { "bend" }, mats = G4, rustable = false, icon = "Metal_Band" })
    add({ id = H.kitId("Rack", t), group = "rack", tier = t, jobs = { "bend" }, mats = G5, rustable = false, icon = "SteelBar_Half" })
    add({ id = H.kitId("RackLight", t), group = "rackLight", tier = t, jobs = { "bend", "circuit" }, mats = G5L, rustable = false, icon = "SteelBar_Half" })
end
-- decorations: tier I, each its own materials and jobs
local DECOR = {
    { "Lightbar", { "bend", "circuit" }, { "Base.SmallSheetMetal", "Base.LightBulb", "Base.ElectricWire", "Base.Screws" }, false, "LightBulb" },
    { "LightbarRack", { "weld", "circuit" }, { "Base.SteelBarHalf", "Base.LightBulb", "Base.ElectricWire", "Base.Screws" }, false, "LightBulb" },
    { "RoofLightFront", { "engine", "circuit" }, { "Base.LightBulb", "Base.ElectricWire", "Base.SmallSheetMetal" }, false, "LightBulb" },
    { "Megaphone", { "engine", "circuit" }, { "Base.Amplifier", "Base.ElectricWire", "Base.SmallSheetMetal" }, true, "Amplifier" },
    { "PoliceAntenna", { "bend", "circuit" }, { "Base.MetalBar", "Base.ElectricWire", "Base.Screws" }, false, "SteelRod_Full" },
    { "RadioAntenna", { "bend", "circuit" }, { "Base.MetalBar", "Base.ElectronicsScrap", "Base.ElectricWire" }, false, "ElectronicsScrap" },
    { "TaxiSign", { "bend", "circuit" }, { "Base.SmallSheetMetal", "Base.LightBulb", "Base.ElectricWire" }, false, "MetalSheetSmall" },
    { "TaxiAdvert", { "bend" }, { "Base.SmallSheetMetal", "Base.DuctTape", "Base.Screws" }, false, "MetalSheetSmall" },
    { "WheelType", { "engine" }, { "Base.SmallSheetMetal", "Base.Screws" }, false, "Screws" },
    { "Turret", { "weld" }, { "Base.SteelBar", "Base.SteelBarHalf", "Base.SmallSheetMetal", "Base.Screws" }, false, "SteelBar_Whole" },
}
for _, d in ipairs(DECOR) do
    add({ id = "Decor_" .. d[1], group = "decor", tier = 1, piece = d[1], jobs = d[2], mats = d[3], rustable = d[4], icon = d[5] })
end

-- the jobs a craft runs (coating added when a rustable kit should come out clean)
function H.jobsFor(recipe, coat)
    local out = {}
    for _, j in ipairs(recipe.jobs) do out[#out + 1] = j end
    if coat and recipe.rustable then out[#out + 1] = "coat" end
    return out
end
-- the kit a craft makes
function H.resultOf(recipe, coat)
    local rusted = recipe.rustable and not coat
    return H.fullType(rusted and (recipe.id .. "_Rusted") or recipe.id)
end

-- ------------------------------------------------------------ The Way To Attack's ores
H.ORES = {
    [3] = { item = "HARMONIE_TheWayToAttack.TWA_Elunium", opt = "CraftElunium" },
    [4] = { item = "HARMONIE_TheWayToAttack.TWA_Oridecon", opt = "CraftOridecon" },
    [5] = { item = "HARMONIE_TheWayToAttack.TWA_Bradium", opt = "CraftBradium" },
}
function H.twaOn()
    if H._twa ~= nil then return H._twa end
    local on = false
    pcall(function()
        on = getScriptManager():FindItem("HARMONIE_TheWayToAttack.TWA_Elunium") ~= nil
    end)
    H._twa = on
    log("The Way To Attack ores %s", on and "found: tier III-V kits take them" or "not found: tier III-V kits take no ore")
    return on
end
local function sv(name, default)
    local t = SandboxVars and SandboxVars.HARMONIE_SVU3PartWear
    local v = t and tonumber(t[name])
    if not v then return default end
    return math.max(0, math.floor(v))
end
-- -> { item, qty } or nil
function H.oreFor(tier)
    local o = H.ORES[tonumber(tier) or 0]
    if not o or not H.twaOn() then return nil end
    local n = sv(o.opt, 20)
    if n <= 0 then return nil end
    return { item = o.item, qty = n }
end

-- ------------------------------------------------------------ mastery (2.3.0)
-- Owner 2026-12-19: "mastery in surgery, bags, cars and cooking" (like The Way
-- To Attack's): each level ABOVE 5 of the kit's main job skill (weld /
-- engine / bend -> Metalworking or Mechanics) is one mastery level (0..5).
-- Per level, sandbox: CraftMasterySavePerLevel (5) chance the craft uses no
-- materials and no ores (tools and torch uses still go);
-- CraftMasteryCleanPerLevel (6) chance a kit that would come out Rusted
-- comes out clean without the coating job.
function H.mainJob(recipe)
    for _, j in ipairs(recipe and recipe.jobs or {}) do
        if H.JOBS[j] and H.JOBS[j].tiered then return j end
    end
    return nil
end
function H.mastery(player, recipe)
    local job = H.mainJob(recipe)
    local skill = job and H.JOBS[job].skill
    if not (player and skill and Perks and Perks[skill]) then return 0, skill, 0 end
    local ok, have = pcall(function() return player:getPerkLevel(Perks[skill]) end)
    have = ok and tonumber(have) or 0
    return math.max(0, math.min(5, have - 5)), skill, have
end
local function per(name, default) return math.min(20, sv(name, default)) end
function H.masterySave(level) return math.min(1, (level or 0) * per("CraftMasterySavePerLevel", 5) / 100) end
function H.masteryClean(level) return math.min(1, (level or 0) * per("CraftMasteryCleanPerLevel", 6) / 100) end
function H.roll(chance) return chance > 0 and ZombRand and ZombRand(10000) < math.floor(chance * 10000 + 0.5) end

-- ------------------------------------------------------------ inventory helpers
function H.count(player, fullType)
    local inv = player and player:getInventory()
    if not inv then return 0 end
    local ok, n = pcall(function() return inv:getItemCountRecurse(fullType) end)
    return ok and tonumber(n) or 0
end
-- torch uses (drainable)
function H.torchUses(player)
    local inv = player and player:getInventory()
    local best = 0
    pcall(function()
        local list = inv:getAllTypeRecurse("Base.BlowTorch")
        for i = 0, list:size() - 1 do
            local it = list:get(i)
            local u = tonumber(it:getCurrentUses()) or 0
            if u > best then best = u end
        end
    end)
    return best
end
-- a material entry (a type, or a list of types = any one) -> the type to
-- count / take: the first the player has, else the first this game has,
-- else the first listed
H._typeOk = {}
function H.typeExists(fullType)
    local ok = H._typeOk[fullType]
    if ok == nil then
        ok = false
        pcall(function() ok = getScriptManager():FindItem(fullType) ~= nil end)
        H._typeOk[fullType] = ok
        if not ok then logOnce("type:" .. fullType, "item type %s is not in this game", fullType) end
    end
    return ok
end
function H.matType(player, m)
    if type(m) ~= "table" then return m end
    for _, t in ipairs(m) do if H.count(player, t) > 0 then return t end end
    for _, t in ipairs(m) do if H.typeExists(t) then return t end end
    return m[1]
end
function H.hasTool(player, slot)
    for _, t in ipairs(slot) do
        if H.count(player, t) > 0 then return t end
    end
    return nil
end
function H.perk(player, id)
    local ok, lvl = pcall(function() return player:getPerkLevel(Perks[id]) end)
    return ok and tonumber(lvl) or 0
end

-- what a craft needs, each line with have / need / ok
-- -> rows, allOk  (rows: { kind = "skill"|"tool"|"mat"|"ore"|"torch", ... })
function H.craftRows(player, recipe, coat)
    local rows, all = {}, true
    local function row(r) rows[#rows + 1] = r; if not r.ok then all = false end end
    for _, job in ipairs(H.jobsFor(recipe, coat)) do
        local j = H.JOBS[job]
        local need = H.jobLevel(job, recipe.tier)
        local have = H.perk(player, j.skill)
        row({ kind = "skill", job = job, skill = j.skill, need = need, have = have, ok = have >= need })
        for _, slot in ipairs(j.tools) do
            local got = H.hasTool(player, slot)
            row({ kind = "tool", job = job, slot = slot, item = got or slot[1], ok = got ~= nil })
        end
        if j.torchUses then
            local u = H.torchUses(player)
            row({ kind = "torch", job = job, need = recipe.tier, have = u, ok = u >= recipe.tier })
        end
    end
    for _, m in ipairs(recipe.mats) do
        local t = H.matType(player, m)
        local have = H.count(player, t)
        row({ kind = "mat", item = t, need = 1, have = have, ok = have >= 1 })
    end
    local ore = H.oreFor(recipe.tier)
    if ore then
        local have = H.count(player, ore.item)
        row({ kind = "ore", item = ore.item, need = ore.qty, have = have, ok = have >= ore.qty })
    end
    -- 2.0.4 (owner: "some kits seem to have no slot"): a kit no car of this
    -- server has a slot for is not made (SVU3 Vanilla gives the game's cars
    -- no decoration / light-bar-rack slots; another vehicle mod may)
    local cars = H.carsFor(recipe)
    if cars then table.insert(rows, 1, { kind = "cars", job = "cars", have = cars, need = 1, ok = cars > 0 }); if cars <= 0 then all = false end end
    return rows, all
end

-- the car types (ATA2TuningTable entries) with a slot this kit fits;
-- nil when the table is not there (then nothing is refused)
local RACK_PART = { rack = "ATA2InteractiveTrunkRoofRack", rackLight = "ATA2InteractiveTrunkRoofRackLightbar", chain = "ATA2ProtectionWheels" }
function H.partFitsRecipe(partId, recipe)
    local g = H.groupOfPart(partId)
    if not g or g ~= recipe.group then return false end
    if g == "decor" then return H.DECOR_PART[partId] == recipe.piece end
    if RACK_PART[g] then return partId == RACK_PART[g] end
    return true
end
H._cars = {}
function H.carsFor(recipe)
    local tt = ATA2TuningTable
    if type(tt) ~= "table" or not recipe then return nil end
    local key = recipe.id
    local c = H._cars[key]
    if c and c.t == tt and c.gen == (H.tuningGen or 0) then return c.n end
    local n, seen = 0, {}
    for name, car in pairs(tt) do
        if type(car) == "table" and type(car.parts) == "table" then
            for partId, models in pairs(car.parts) do
                if type(models) == "table" and H.partFitsRecipe(partId, recipe) then
                    n = n + 1
                    break
                end
            end
        end
    end
    H._cars[key] = { t = tt, gen = H.tuningGen or 0, n = n }
    if n == 0 then H.logOnce("nocar:" .. key, "kit %s: no car type of this server has a slot for it -- it cannot be crafted", key) end
    return n
end

return H
