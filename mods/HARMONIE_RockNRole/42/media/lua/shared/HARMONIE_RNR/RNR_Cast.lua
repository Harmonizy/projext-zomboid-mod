--============================================================================
-- HARMONIE - ROCK N ROLE 1.17.0: how an Active is used (shared)
--
-- FX.CAST[ability] = {
--   sec      seconds of work before it happens (a real action of the character
--            with its bar; none = at once). Walking, being hit or cancelling
--            stops it: nothing is used up, no cooldown.
--   anim     the game's own action animation; "@Read" = CharacterActionAnims.Read
--   loop     sound while working        go     sound when it happens
--   emote    a gesture when it happens (not while aiming)
--   things   { { icon, need, test(p) } } what must be so right now: in the hand,
--            near, being done ... Missing = the slot is grey, only that is said
--   q        { needs, tool, tools } as everywhere: material and tools
--   pay      true: q.needs is used up when it happens
--   pre      fn(p, e, args) -> false, key, a1: the server looks before the work
--   after    { sec, anim }: only for the eye, once it happened
--   game     name of a small client game in place of the work
-- }
-- The server keeps when the work began and refuses one that was too short.
-- Sandbox: ExtraNeeds, CastPercent, AbilitySounds, SkillsHeard. No zombie hears any of it (1.18.0).
-- Sounds RNR_* are our own (tools/sounds_rnr.py), all others are the game's.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Job_Trapmaker"
require "HARMONIE_RNR/RNR_Job_Spearfisher"
require "HARMONIE_RNR/RNR_Job_Rescue"
require "HARMONIE_RNR/RNR_Job_Bricklayer"
require "HARMONIE_RNR/RNR_Job_Lifestyle"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
local function LOG(fmt, ...) K.log("Cast", fmt, ...) end
local function srv() return isServer ~= nil and isServer() == true end
FX.CAST = FX.CAST or {}

-- ------------------------------------------------------------------ what a character does right now
-- Aiming, sneaking, sitting: a server can be a moment behind, so the player's
-- own game says it with the press (args.say); it opens nothing but the press.
FX.POSE = {
    aim = function(p) return call(p, "isAiming") == true end,
    sneak = function(p) return call(p, "isSneaking") == true end,
    sit = function(p) return call(p, "isSitOnGround") == true or call(p, "isSittingOnFurniture") == true end,
}
function FX.pose(p, name)
    if FX.POSE[name](p) then return true end
    local say = srv() and FX.memOf(p).say or nil
    return say ~= nil and say.till > K.nowMs() and say[name] == true
end
function FX.poses(p)
    local out = {}
    for name, fn in pairs(FX.POSE) do if fn(p) then out[name] = true end end
    return out
end
function FX.heard(p, args)
    if type(args.say) ~= "table" then return end
    local say = { till = K.nowMs() + 2000 }
    for name in pairs(FX.POSE) do say[name] = args.say[name] == true end
    FX.memOf(p).say = say
end
-- music, dance, clean, zen, art (Lifestyle): own queue here, the notes of the world side there
local function does(p, a, b)
    if K.authority() and K.Life.does(p, a, b) then return true end
    if srv() then return false end
    local k = K.Life.look(p)
    return k ~= nil and (k == a or k == b)
end
FX.doesNow = does
-- somebody else within range (alive)
local function others(p, range)
    local list = srv() and S.players() or nil
    if not list then
        list = {}
        local on = getOnlinePlayers and getOnlinePlayers()
        for i = 0, (tonumber(call(on, "size")) or 0) - 1 do list[#list + 1] = on:get(i) end
    end
    for _, q in ipairs(list) do if q ~= p and not call(q, "isDead") and FX.dist(p, q) <= range then return true end end
    return false
end
local function square(p) return call(p, "getSquare") or call(p, "getCurrentSquare") end
local function near(range, test) return function(p) return M.nearest(p, range, test) ~= nil end end
local function treeNear(p)
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    local r = K.Lumber.RANGE
    for i = x - r, x + r do for j = y - r, y + r do if call(M.square(i, j, z), "HasTree") == true then return true end end end
    return false
end
local function bloodNear(p)
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    local r = K.Life.STORM
    for i = x - r, x + r do for j = y - r, y + r do if (i - x) ^ 2 + (j - y) ^ 2 <= r * r and call(M.square(i, j, z), "haveBlood") == true then return true end end end
    return false
end
local function fireNear(p)
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for i = x - 8, x + 8 do for j = y - 8, y + 8 do if call(M.square(i, j, z), "haveFire") == true then return true end end end
    return false
end
-- an instrument of the game (or of a mod): its category says so
local NOT_ONE = { ["Base.GuitarPick"] = true, ["Base.TuningFork"] = true, ["Base.Drumstick"] = true }
function FX.instrument(p)
    local hit = false
    N.walk(p, function(it, t)
        local c = tostring(call(it, "getDisplayCategory") or "")
        if (c == "Instrument" or c == "InstrumentWeapon") and not NOT_ONE[t] then hit = true; return false end
    end)
    return hit
end
local function map(p)
    local hit = false
    N.walk(p, function(it, t) if call(it, "getDisplayCategory") == "Cartography" or t == "Base.Map" then hit = true; return false end end)
    return hit
end

local ARMED = { "ic_sword", "armed", function(p) local w = call(p, "getPrimaryHandItem"); return w ~= nil and instanceof(w, "HandWeapon") end }
local GUN = { "ic_aim", "gun", function(p) return FX.gun(p) ~= nil end }
local SNEAK = { "ic_shoe", "sneak", function(p) return FX.pose(p, "sneak") end }
local AXE = { "ic_axe", "axe", function(p) return FX.holds(p, "AXE") end }
local TREE = { "ic_tree", "tree", treeNear }
local OUT = { "ic_leaf", "outside", function(p) return call(square(p), "isOutside") == true end }
local FORGE = { "ic_fire", "forge", near(3, function(o) return K.Bricklayer.isOven(o) end) }
local WATER = { "ic_water", "water", function(p) return K.Spearfisher.water(p, K.Spearfisher.REACH) ~= nil end }
local MAP = { "ic_map", "map", map }
local STILL = { "ic_steps", "slow", function(p) return not FX.fast(p) end }
local PEN = { types = N.tag(N.set({ "Pencil", "Pen", "BluePen", "RedPen", "GreenPen" }), { "base:write" }), ic = "ic_list", key = "IGUI_RNR_Need_pen" }
local CUTLERY = N.set({ "Spoon", "WoodenSpoon", "SpoonForged", "Spoon_Gold", "Spoon_Silver", "Fork", "ButterKnife" })
for t in pairs(N.KNIFE) do CUTLERY[t] = true end
N.tag(CUTLERY, { "base:sharpknife" })
local FLAME = { types = N.tag(N.set({ "Lighter", "LighterDisposable", "LighterBBQ", "Lighter_Battery", "Matches", "Matchbox" }), { "base:startfire" }), ic = "ic_fire", key = "IGUI_RNR_Need_flame" }
local TWINE = M.need("twine", "needle", "Twine", 1, true, { "base:twine" })

local function bleeds(p, e, args)
    local t = args.to and FX.byName(args.to) or p
    if #FX.bleeding(t) == 0 then return false, "IGUI_RNR_Why_noBlood" end
end

local function set(list) for id, q in pairs(list) do FX.CAST[id] = q end end
-- fighting: at once, the character is never held
set({
    ["security_guard.hold_the_line"] = { go = "RNR_Whistle", emote = "shout", things = { ARMED } },
    ["assault.breach_and_clear"] = { go = "RNR_Radio", emote = "moveout", things = { GUN } },
    ["gunner.deadeye"] = { go = "RNR_Heart", things = { { "ic_aim", "aiming", function(p) return FX.pose(p, "aim") end } } },
    ["spear_maker.phalanx"] = { go = "RNR_Horn", emote = "shout" },
    ["assassin.chain_execution"] = { go = "RNR_Quiet", things = { SNEAK } },
    ["scout.ghost_route"] = { go = "RNR_Quiet", things = { SNEAK } },
    ["blade_instructor.blade_dance"] = { go = "RNR_Draw" },
    ["courier.second_wind"] = { go = "RNR_Breath" },
    ["rescue_specialist.last_stand"] = { go = "RNR_Horn", emote = "shout", things = { { "ic_fire", "danger", function(p)
        return fireNear(p) or #FX.zombies(p, 8) > 0 or M.nearest(p, 3, function(o) return K.Rescue.breakable(o) end) ~= nil
    end } } },
    ["lumberjack.timber_rush"] = { go = "ChopTree", things = { AXE, TREE } },
    ["lumberjack.timber_line"] = { go = "RNR_Go", things = { AXE, TREE } },
})
-- the workshop
set({
    ["furniture_maker.masterpiece"] = { sec = 12, anim = "@Build", loop = "Hammering", go = "RNR_Good" },
    ["toolmaker.master_toolkit"] = { sec = 10, anim = "Craft", loop = "RepairWithWrench", go = "RNR_Good" },
    ["bladesmith.master_edge"] = { sec = 3, game = "hone", anim = "Craft", go = "RNR_Draw" },
    ["weaponsmith.reforge"] = { sec = 15, anim = "@Build", loop = "Hammering", go = "RNR_Good", things = { FORGE } },
    ["metalsmith.master_alloy"] = { sec = 15, anim = "Craft", loop = "BlowTorch", go = "RNR_Good", things = { FORGE } },
    ["bodywork_mechanic.overhaul"] = { sec = 20, anim = "VehicleWorkOnMid", loop = "RepairWithWrench", go = "RNR_Good" },
    ["auto_electrician.emergency_grid"] = { sec = 5, anim = "Loot", go = "GeneratorConnect", things = { OUT } },
    ["lighting_artisan.surveillance_network"] = { sec = 3, anim = "Craft", go = "RadioButton" },
    ["vessel_artisan.eternal_seal"] = { sec = 6, anim = "@Pour", go = "RNR_Lid", q = { needs = {}, tool = FLAME } },
    ["kiln_builder.industrial_furnace"] = { sec = 20, anim = "@Paint", loop = "Plastering", go = "RNR_Good" },
    ["demolition_worker.controlled_demolition"] = { sec = 3, anim = "Forage", go = "HitObjectWithSledgehammer" },
    ["leatherworker.masterwork_backpack"] = { sec = 12, anim = "SewingCloth", loop = "Sewing", go = "RNR_Good" },
    ["stone_knapper.geological_survey"] = { sec = 6, anim = "Forage", loop = "CraftMineralDepositHit", go = "MapAddSymbol", things = { OUT }, q = { needs = {}, tool = { types = N.HAMMER, ic = "ic_flint", key = "IGUI_RNR_Need_hammer" } } },
})
-- outdoors and kitchen
set({
    ["hunter.trophy_hunt"] = { sec = 2, anim = "Forage", go = "MapAddSymbol" },
    ["tracker.trail_analysis"] = { sec = 3, anim = "Forage", go = "ForagingPickup", things = { OUT } },
    ["tracker.hunting_ground"] = { sec = 4, anim = "@Read", loop = "MapOpen", go = "MapAddNote", things = { MAP }, q = { needs = {}, tool = PEN } },
    ["trapmaker.live_capture"] = { sec = 6, anim = "Craft", go = "BreakWoodItem", q = { needs = { TWINE } }, pay = true, pre = function(p) if not K.Trapper.own(p) then return false, "IGUI_RNR_Why_noOwnTrap", K.Trapper.REACH end end },
    ["livestock_producer.premium_meat"] = { sec = 10, anim = "Loot", loop = "ButcheringSkinCorpse", go = "RNR_Good" },
    ["rancher.pedigree_breeding"] = { sec = 4, anim = "AnimalLure", loop = "LureAnimal", go = "RNR_Good", q = { needs = { M.need("grain", "wheat", { "Corn", "OatsRaw", "Soybeans", "SugarBeet" }, 1) } }, pay = true },
    ["garden_chef.diet_cooking"] = { sec = 4, anim = "Craft", go = "ScrapeCannedFood", q = { needs = {}, tool = { types = CUTLERY, ic = "ic_knife", key = "IGUI_RNR_Need_cutlery" } } },
    ["garden_chef.meal_planning"] = { go = "PageFlipBook" },
    ["garden_chef.perfect_diet"] = { sec = 6, anim = "Craft", go = "ScrapeCannedFood" },
    ["seafood_chef.ocean_feast"] = { sec = 8, anim = "@Pour", go = "RNR_Bell", emote = "comehere", q = { needs = {}, tool = { types = N.set({ "Plate", "ClayPlate", "Bowl", "ClayBowl" }), ic = "ic_dish", key = "IGUI_RNR_Need_plate" } } },
    ["spearfisher.spearfishing"] = { go = "PickUpFish", things = { WATER } },
    ["spearfisher.river_monster"] = { go = "PickUpFish", things = { WATER }, q = { needs = { M.need("bait", "bugs", { "Worm", "Maggots", "Cricket", "Grasshopper", "BaitFish" }, 1) } }, pay = "begin" },
})
-- people and maps
set({
    ["traditional_healer.therapeutic_treatment"] = { go = "RNR_Breath", after = { 6, "@Bandage" } },
    ["traditional_healer.grandmaster_of_herbs"] = { go = "RNR_Good" },
    ["paramedic.golden_minute"] = { sec = 3, anim = "@Bandage", go = "FirstAidApplyBandage", pre = bleeds, pay = true,
        q = { needs = { M.need("bandage", "health", { "Bandage", "AlcoholBandage", "RippedSheets", "AlcoholRippedSheets", "DenimStrips" }, 1) } } },
    ["scout.recon_report"] = { sec = 3, anim = "@Read", go = "MapAddSymbol", things = { MAP }, q = { needs = {}, tool = PEN } },
})
-- Lifestyle
local PLAY = { "ic_note", "music", function(p) return does(p, "music") end }
set({
    ["performer.rally"] = { go = "RNR_Drum", emote = "clap", things = { { "ic_note", "stage", function(p) return does(p, "music", "dance") or FX.instrument(p) end } } },
    ["performer.big_show"] = { go = "RNR_Drum", things = { { "ic_note", "perform", function(p) return does(p, "music", "dance") end } } },
    ["housekeeper.hurry_up"] = { go = "RNR_Go", emote = "clap" },
    ["housekeeper.cleaning_storm"] = { sec = 8, anim = "ScrubFloor_Mop", loop = "CleanBloodScrub", go = "RNR_Good", things = { { "ic_water", "blood", bloodNear } }, q = { needs = {}, tool = { types = N.set({ "Mop", "Broom", "Broom_Twig" }), ic = "ic_tool", key = "IGUI_RNR_Need_mop" } } },
    ["temple_kid.composed_mind"] = { sec = 2, go = "RNR_Breath", things = { STILL } },
    ["temple_kid.still_mind"] = { go = "RNR_Bell" },
    ["therapist.kind_words"] = { sec = 4, go = "RNR_Good" },
    ["therapist.group_session"] = { sec = 10, go = "RNR_Bell", things = { { "ic_chair", "sit", function(p) return FX.pose(p, "sit") or does(p, "zen") end }, { "ic_people", "people", function(p) return not (srv() or (isClient and isClient())) or others(p, K.Life.GROUP) end } } },
    ["artist.lullaby"] = { sec = 6, go = "RNR_Lull" },
    ["artist.masterwork"] = { go = "RNR_Lull", things = { PLAY } },
})

-- done quickly in the field (RNR_Quick.lua)
set({
    ["livestock_producer.special_cuts"] = { sec = 5, anim = "Loot", loop = "ButcheringSkinCorpse", go = "RNR_Craft" },
    ["rancher.farm_feed"] = { sec = 5, anim = "AnimalLure", loop = "LureAnimal", go = "RNR_Craft" },
    ["toolmaker.makeshift_tools"] = { sec = 5, anim = "Craft", go = "RNR_Craft" },
    ["bodywork_mechanic.body_plates"] = { sec = 8, anim = "VehicleWorkOnMid", loop = "BlowTorch", go = "RNR_Craft" },
    ["auto_electrician.power_efficiency"] = { sec = 6, anim = "Craft", go = "RNR_Craft" },
})

-- ------------------------------------------------------------------ asked by FX.lack, the slots and the texts
function FX.castLacks() for _, q in pairs(FX.CAST) do if q.things or q.q then q.lack = N.lacks(q.q, q.things) end end end
FX.castLacks()
function FX.extra(p, abId, pick)
    local q = FX.CAST[abId]
    if not q or not q.lack or not K.on("ExtraNeeds") then return {} end
    local ok, list = pcall(q.lack, p, pick)
    if ok then return list end
    K.logOnce("extra:" .. abId, "Cast", "%s could not look for its conditions: %s", abId, tostring(list))
    return {}
end
-- for people to read: { icon, key, n }
function FX.needsOf(abId)
    local q, out = FX.CAST[abId], {}
    if not q or not K.on("ExtraNeeds") then return out end
    for _, t in ipairs(q.things or {}) do out[#out + 1] = { ic = t[1], key = "IGUI_RNR_Need_" .. t[2] } end
    for _, w in ipairs(q.q and q.q.needs or {}) do out[#out + 1] = { ic = w.ic, key = w.key, n = w.n } end
    if q.q and q.q.tool then out[#out + 1] = { ic = q.q.tool.ic, key = q.q.tool.key } end
    return out
end
function FX.castSec(abId)
    local q = FX.CAST[abId]
    return q and q.sec and math.floor(q.sec * math.max(0, K.num("CastPercent")) / 10 + 0.5) / 10 or 0
end

-- ------------------------------------------------------------------ world side: the work and its end
-- the work begins: could it work at all? Said now, not after ten seconds of hammering
S.H.cast = function(p, e, args)
    FX.heard(p, args)
    local abId = FX.abOf(e, args)
    local mem = FX.memOf(p)
    mem.cast = nil
    if not abId or FX.castSec(abId) <= 0 then return end
    local ok, why, a1 = FX.ready(p, e, abId, args.pick)
    local q = FX.CAST[abId]
    if ok and q.pre then
        ok, why, a1 = q.pre(p, e, args)
        ok = ok ~= false
    end
    if ok then mem.cast = { ab = abId, at = K.nowMs() }; return end
    LOG("%s cannot begin %s: %s %s", S.key(p), abId, tostring(why), tostring(a1 or ""))
    K.tally(abId, "no")
    K.toClient(p, "castNo", { ab = abId })
    if why then FX.tell(p, why, a1, nil, true) end
end
S.H.castStop = function(p, e, args)
    local mem = FX.memOf(p)
    if mem.cast then LOG("%s stopped %s before it was done: nothing used", S.key(p), mem.cast.ab) end
    mem.cast = nil
end
-- was the work done? (a little less counts: the way through the net)
function FX.worked(p, abId)
    local sec, mem = FX.castSec(abId), FX.memOf(p)
    local c = mem.cast
    mem.cast = nil
    if sec <= 0 or call(p, "isTimedActionInstant") == true then return true end
    local ms = c and c.ab == abId and K.nowMs() - c.at or 0
    -- alone, the game may run faster than the clock
    if not srv() then return c ~= nil and c.ab == abId end
    return ms > 0 and ms >= sec * 650 - 300
end
function FX.payFor(p, abId, when)
    local q = FX.CAST[abId]
    if q and q.pay == when and K.on("ExtraNeeds") then N.pay(p, q.q) end
end
-- it happened. The player's own game: sound and gesture. Everybody within
-- hearing: the same sound from where it was done, and its border on the ground.
-- Nothing of it is a noise of the world, so no zombie hears it.
FX.HEAR = 25
function FX.did(p, abId)
    local q = FX.CAST[abId]
    FX.payFor(p, abId, true)
    local x, y, z = FX.pos(p)
    local o = FX.running(p, abId)
    local r = FX.ringOf(abId)
    local ring = r and { r = r.r(p, o), hold = r.hold or nil, ms = math.floor(1000 * (o and (o.till - K.nowMs()) / 1000 or r.sec or 3)) } or nil
    K.toClient(p, "fx", { ab = abId, ring = ring, x = x, y = y, z = z })
    if not K.on("SkillsHeard") then return end
    for _, w in ipairs(S.players()) do
        if w ~= p then
            local a, b, c = FX.pos(w)
            if math.abs(c - z) <= 1 and (a - x) ^ 2 + (b - y) ^ 2 <= FX.HEAR * FX.HEAR then
                K.toClient(w, "fx", { ab = abId, ring = ring, x = x, y = y, z = z, by = K.nameOf(p), who = tonumber(call(p, "getOnlineID")) })
            end
        end
    end
end

-- ------------------------------------------------------------------ how far it reaches: shown as a border on the ground
-- r(p) = tiles; hold = stays where it was laid; sec = shown that long when nothing runs on
FX.RING = FX.RING or {}
function FX.ringOf(abId) return FX.RING[abId] end
local function ring(list) for id, fn in pairs(list) do FX.RING[id] = { r = fn } end end
ring({
    ["security_guard.composure"] = function() return K.Guard.CALM.range end,
    ["lumberjack.timber_line"] = function() return K.Lumber.RANGE end,
    ["tracker.hunting_ground"] = function() return K.Tracker.GROUND end,
    ["trapmaker.live_capture"] = function() return K.Trapper.REACH end,
    ["scout.ghost_route"] = function() return K.Scout.GHOST_RANGE end,
    ["scout.recon_report"] = function() return K.Scout.RANGE end,
    ["performer.rally"] = function() return K.Life.RALLY.range end,
    ["performer.big_show"] = function() return K.Life.BIG.range end,
    ["housekeeper.cleaning_storm"] = function() return K.Life.STORM end,
    ["therapist.kind_words"] = function() return K.Life.WORDS.range end,
    ["therapist.group_session"] = function() return K.Life.GROUP end,
    ["artist.lullaby"] = function() return K.Life.LULLABY.range end,
    ["artist.masterwork"] = function() return K.Life.MASTER.range end,
    ["demolition_worker.controlled_demolition"] = function() return 1.5 end,
    ["temple_kid.still_mind"] = function() return K.Life.STILL.range end,
})
FX.RING["tracker.hunting_ground"].hold = true
FX.RING["demolition_worker.controlled_demolition"].hold = true
FX.ring = function(abId, fn, hold, sec) FX.RING[abId] = { r = fn, hold = hold, sec = sec } end
LOG("%d Actives with a way of using them", K.countOf(FX.CAST))

return FX.CAST
