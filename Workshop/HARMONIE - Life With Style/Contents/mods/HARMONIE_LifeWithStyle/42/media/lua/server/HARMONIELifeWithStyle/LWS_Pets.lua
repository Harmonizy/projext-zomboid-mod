--[[
    HARMONIE - Life With Style : pets (server; single player too)

    Owner, 2026-10-23: "เราจะต้องให้สัตว์เลี้ยงมาเดินตามผู้เล่นเจ้าของ อาจจะมีการให้
    อาหาร หรือสั่งทำสิ่งต่างๆได้ แต่ไม่อยากให้โจมตีได้ อาจจะเปิดปิดได้ใน sandbox".

    A pet is a wardrobe piece of the "pet" slot (LWS.PIECE[id].pet, made by
    tools/gen_lws.py; the dogs are Companion Dogs' art, used with its author's
    permission). Wearing it = the pet is out: the server makes one animal of
    our own type (lwspet_<breed>, shared/Definitions/animal/LWS_PetDefinitions.lua)
    next to the owner. The animal is only a picture of the wardrobe entry:
      * it never attacks (attackBack = false, no combat code at all) and can
        not be hurt (invincible, health kept full), picked up or butchered;
      * it goes away when the owner takes it off, dies, leaves, or the
        sandbox switches pets off -- and comes back when the owner does;
      * a copy left in a saved chunk (a crash, a server stop) is deleted when
        it loads: every lwspet_ animal that is not the out pet of an online
        owner goes (P.sweep).

    Pet data in the owner's wardrobe record: o.pets[uid] = { hunger = 0..1,
    hourAt = last world hour counted, mode = "follow" | "stay", warnedAt }.

    Commands (LWS.Server.handle forwards "Pet*"):
      PetMode { mode }   PetCome   PetSpeak   PetFeed { type? }   PetAway   PetOut (1.5.11)
    Replies: PetState (owner), PetSound { id, s } and PetGone { id } (everyone).

    Sandbox (page HARMONIE_LifeWithStyle): LifeWithStyle.PetsEnabled,
    PetCommands, PetFeeding, PetHunger, PetHungerHours, PetSounds,
    PetTeleportDistance.
]]--

require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Horses"

LWS.Pets = LWS.Pets or {}
local P = LWS.Pets
local log = function(...) LWS.log("Pets", ...) end

P.active = P.active or {}       -- [owner key] = { animal, id, uid, piece, pathAt, ox, oy, respawnAt }
P.GEAR_TRIES = 20               -- 1.5.10: tries (one per step once Horse Mod knows the horse) before stuck gear goes to the owner
-- 1.5.11 (owner 2026-12-14: "fell off on a tree, ran off, called the horse:
-- the saddle is gone"): the remembered gear is kept up to date WHILE the
-- horse is out, every GEAR_SNAP_MS. Before, it was written only when LWS
-- itself sent the horse away; a horse left behind and unloaded with the
-- area ("lost") came back with the gear of its LAST outing.
P.GEAR_SNAP_MS = 2000
P.TICK_MS = 500
P.SWEEP_MS = 10000
P.FOLLOW_NEAR = 2.5             -- (old; see P.REST_NEAR / P.FOLLOW_FROM)
P.REPATH_MS = 2500              -- a new path at most this often (A* is not free)
P.RESPAWN_MS = 3000             -- a lost pet is made again at most this often
P.STAY_LEASH = 2                -- a staying pet farther than teleport x this comes back
P.RUN_FROM = 6                  -- runs when farther than this (or when the owner runs) ...
P.WALK_UNDER = 3.5              -- ... and walks again under this
P.REST_AFTER_MS = 20000         -- a staying pet lies down after this
P.IDLE_MIN_MS, P.IDLE_MAX_MS = 12000, 25000   -- a standing pet does something now and then

-- ------------------------------------------------------------- sandbox
local DEFAULTS = {
    PetsEnabled = true, PetCommands = true, PetFeeding = true, PetHunger = true,
    PetHungerHours = 360, PetSounds = true, PetTeleportDistance = 25,
    PetZombieFear = true, PetFearRange = 7,
    RightClickPet = true, FoalHungerHours = 24, HorseGearInLoot = false,
    HorseFruitFood = 5, FoalFruitFood = 10, FoalGrowDays = 10,
    HorseNoRideZombies = 8, HorseHungerHours = 72, HorseZombieRideFood = 50, HorseNoFleeFood = 80,
    DogFight = true, DogFightRange = 6, DogBiteDamage = 0.25,
}
function P.sv(name)
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local v = sv and sv[name]
    if v == nil then return DEFAULTS[name] end
    return v
end

local function isMP() return (isServer and isServer()) or (isClient and isClient()) end
local function now() return getTimestampMs and getTimestampMs() or 0 end
local function hour()
    local gt = getGameTime and getGameTime()
    return gt and gt:getWorldAgeHours() or 0
end

-- ------------------------------------------------------------- data
function P.data(o, uid)
    o.pets = o.pets or {}
    local d = o.pets[uid]
    if not d then
        d = { hunger = 1, hourAt = hour(), mode = "follow" }
        o.pets[uid] = d
    end
    d.hunger = tonumber(d.hunger) or 1
    d.mode = d.mode == "stay" and "stay" or "follow"
    return d
end

-- the pet the owner has out (wardrobe), or nil
function P.wanted(player)
    if not P.sv("PetsEnabled") then return nil end
    local key = LWS.ownerKey(player)
    local o = key and LWS.Server and LWS.Server.owner(key, false)
    local uid = o and o.worn and o.worn.pet
    local e = uid and o.items[uid]
    local c = e and LWS.PIECE[e.p]
    if not c or not c.pet then return nil end
    -- 1.5.11: "put away" (owner 2026-12-14: "putting a pet away and taking it
    -- off are different"): the pet stays in the Pet slot but is not out
    return { key = key, o = o, uid = uid, piece = e.p, pet = c.pet, away = (o.petAway ~= nil and o.petAway == uid) }
end

local function valid(animal)
    if not animal then return false end
    local ok, v = pcall(function() return animal:isExistInTheWorld() and not animal:isDead() end)
    return ok and v == true
end

local function idOf(animal)
    local ok, id = pcall(function() return animal:getOnlineID() end)
    return ok and id or nil
end

-- ------------------------------------------------------------- sounds
-- the pet's own emitter, on every client (no world sound: zombies never hear a pet)
function P.sound(animal, name)
    if not P.sv("PetSounds") or not animal then return end
    if isServer and isServer() then
        local id = idOf(animal)
        if id then sendServerCommand(LWS.NET, "PetSound", { id = id, s = name }) end
    else
        pcall(function() animal:getEmitter():playSoundImpl(name, nil) end)
    end
end

-- the pet's own voice for this moment (a dog barks, a cat meows -- LWS.PET_VOICE)
function P.voice(rec, what)
    local v = LWS.PET_VOICE[rec.kind or "dog"] or LWS.PET_VOICE.dog
    P.sound(rec.animal, v[what])
end

-- ------------------------------------------------------------- spawn / despawn
local function makeAt(x, y, z, want)
    local def = AnimalDefinitions and AnimalDefinitions.getDef and AnimalDefinitions.getDef(want.pet.type)
    if not def then LWS.logOnce("nodef:" .. want.pet.type, "Pets", "no animal definition %s -- the pet can NOT come out", want.pet.type); return nil end
    local breed = def:getBreedByName(want.pet.breed) or def:getRandomBreed()
    local cell = getCell()
    local sq = cell and cell:getGridSquare(x, y, z)
    if not sq or sq:isWaterSquare() then return nil end
    local a = addAnimal(cell, x, y, z, want.pet.type, breed, false)
    if not a then return nil end
    -- the engine can hand back a half-made animal (Companion Dogs' note): check before use
    if not (a:getSquare() and a:getAnimalType() and a:getData()) then
        pcall(function() a:removeFromWorld(); a:delete() end)
        return nil
    end
    return a
end

P.toldNoMod = P.toldNoMod or {}
function P.spawn(player, want, why)
    local sq = player:getCurrentSquare()
    if not sq then return nil end
    -- 1.3.0: a horse needs Horse Mod (its animal types); the owner is told once per piece
    local horse = LWS.isHorseKind(want.pet.kind)
    if horse and not LWS.Horses.available() then
        if P.toldNoMod[want.key] ~= want.piece then
            P.toldNoMod[want.key] = want.piece
            log("%s: %s can NOT come out -- Horse Mod is not running on this server", LWS.name(player), want.piece)
            LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetNeedsHorseMod", arg = LWS.pieceName(want.piece), text = true })
        end
        return nil
    end
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local a
    for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 }, { 0, 0 } }) do
        local ok, made = pcall(makeAt, x + d[1], y + d[2], z, want)
        if not ok then LWS.logOnce("spawnerr", "Pets", "making the pet FAILED: %s", tostring(made)) end
        a = ok and made or nil
        if a then break end
    end
    if not a then
        log("%s: %s could not come out at %d,%d,%d (no dry square)", LWS.name(player), want.piece, x, y, z)
        return nil
    end
    pcall(function() a:setWild(false) end)
    pcall(function() a:addToWorld() end)
    pcall(function() a:setCustomName(LWS.pieceName(want.piece)) end)
    LWS.petBaseVars(a)
    pcall(function()
        local md = a:getModData()
        md.LWS_pet = { owner = want.key, uid = want.uid }
        if horse then a:transmitModData() end
    end)
    local rec = { animal = a, id = idOf(a), uid = want.uid, piece = want.piece, pathAt = 0, kind = want.pet.kind or "dog" }
    rec.big = LWS.isBigKind(rec.kind)
    if horse then
        rec.horse = true
        -- its remembered gear goes back on at the first step (Horse Mod has seen it by then)
        local d = want.o and P.data(want.o, want.uid)
        rec.gearPending = d and d.gear or nil
    end
    -- 1.5.14 (owner 2026-12-15: "the horse's food is gone after it was put
    -- away -- taken off or put away, not sure which"): the food clock kept
    -- running while the pet was not out (put away, taken off, owner offline)
    -- and the whole gap came off at once when it came out. Food (and a foal's
    -- growing) now count only while the pet is out: the clock starts again here.
    if want.o then
        local d0 = P.data(want.o, want.uid)
        local h0 = hour()
        local gap = h0 - (tonumber(d0.hourAt) or h0)
        if gap > 0.25 then
            log("%s: %s was not out for %.1f game hours -- its food stays at %.0f%% (food and growing count only while it is out)",
                LWS.name(player), want.piece, gap, (tonumber(d0.hunger) or 1) * 100)
        end
        d0.hourAt = h0
    end
    P.active[want.key] = rec
    log("%s: %s came out (%s, animal id %s)", LWS.name(player), want.piece, tostring(why), tostring(rec.id))
    return rec
end

local function deleteAnimal(animal)
    local id = idOf(animal)
    pcall(function() animal:delete() end)
    -- the engine tells the clients once, unreliably: say it again (reliable)
    if id and isServer and isServer() then sendServerCommand(LWS.NET, "PetGone", { id = id }) end
end

-- -> true when it went (false: a horse someone is riding stays until they get off)
function P.despawn(key, why)
    local rec = P.active[key]
    if not rec then return true end
    if rec.horse and valid(rec.animal) then
        if LWS.Horses.ridden(rec.animal) then
            LWS.logOnce("ridden:" .. tostring(key) .. ":" .. tostring(why), "Pets", "%s: %s is being ridden -- it goes (%s) once its rider gets off",
                tostring(key), tostring(rec.piece), tostring(why))
            rec.awayPending = why
            return false
        end
        local owner = LWS.Server and LWS.Server.onlineByKey and LWS.Server.onlineByKey(key) or nil
        -- 1.5.10: gear that never went back on (Horse Mod had not found this
        -- horse yet) is still the remembered list -- an empty pack must not
        -- replace it
        if rec.gearPending then
            log("%s: %s goes before its gear went back on -- the remembered gear is kept", tostring(key), tostring(rec.piece))
        else
            local gear = LWS.Horses.packGear(rec.animal, owner, rec.piece)
            local o = LWS.Server and LWS.Server.owner(key, false)
            if o and gear then P.data(o, rec.uid).gear = gear end
        end
    end
    P.active[key] = nil
    if valid(rec.animal) then deleteAnimal(rec.animal) end
    log("%s: %s went back to the wardrobe (%s)", tostring(key), tostring(rec.piece), tostring(why))
    return true
end

-- ------------------------------------------------------------- animation
-- a short animation (ms) or one that stays until turned off (ms = nil): set
-- here and on every client (an animation variable does not travel by itself)
function P.anim(rec, var, on, ms)
    if not rec or not valid(rec.animal) then return end
    rec.anims = rec.anims or {}
    if rec.anims[var] and rec.anims[var].on == on then return end
    pcall(function() rec.animal:setVariable(var, on) end)
    rec.anims[var] = on and { on = true, untilMs = ms and (now() + ms) or nil } or nil
    if isServer and isServer() and rec.id then
        sendServerCommand(LWS.NET, "PetAnim", { id = rec.id, v = var, on = on, ms = ms })
    end
end

-- turn off the short ones that are over; everything off when it moves
function P.animTick(rec, moving)
    local t = now()
    for var, a in pairs(rec.anims or {}) do
        if moving or (a.untilMs and t >= a.untilMs) then P.anim(rec, var, false) end
    end
end

-- a cat sits down (the sit-down clip, then the sitting loop) and grooms now and then
P.SIT_AFTER_MS = 5000
function P.catSit(rec)
    if rec.anims and (rec.anims.lwsSit or rec.anims.lwsRest) then return end
    P.anim(rec, "lwsSitIn", true, 1200)
    P.anim(rec, "lwsSit", true)
    log("%s sits down", tostring(rec.piece))
end

function P.catIdleTick(rec, d)
    local t = now()
    local sitting = rec.anims and rec.anims.lwsSit
    if d.mode == "stay" then
        rec.stillSince = rec.stillSince or t
        local still = t - rec.stillSince
        if still >= P.REST_AFTER_MS * 2 and not (rec.anims and rec.anims.lwsRest) then
            P.anim(rec, "lwsSit", false)
            P.anim(rec, "lwsRest", true)
            log("%s curls up", tostring(rec.piece))
            return
        elseif still >= P.SIT_AFTER_MS and not sitting and not (rec.anims and rec.anims.lwsRest) then
            P.catSit(rec)
            return
        end
        if rec.anims and rec.anims.lwsRest then return end
    end
    if not rec.idleAt then rec.idleAt = t + ZombRand(P.IDLE_MIN_MS, P.IDLE_MAX_MS) end
    if t < rec.idleAt then return end
    rec.idleAt = t + ZombRand(P.IDLE_MIN_MS, P.IDLE_MAX_MS)
    if sitting then
        local g = LWS.CAT_GROOM_VARS[ZombRand(1, #LWS.CAT_GROOM_VARS + 1)]
        if not (rec.anims.lwsSitGroom or rec.anims.lwsSitGroom2) then P.anim(rec, g, true, 3500) end
        return
    end
    for _ in pairs(rec.anims or {}) do return end
    -- standing by the owner: sit down, or one of the idle variations
    if ZombRand(0, 3) == 0 then P.catSit(rec) return end
    local var = LWS.PET_IDLE_VARS[ZombRand(1, #LWS.PET_IDLE_VARS + 1)]
    P.anim(rec, var, true, var == "lwsSniff" and 4000 or 3000)
end

function P.idleTick(rec, d)
    if rec.big then return end   -- 1.3.0: Horse Mod plays a horse's idles itself; 1.8.0: the game the buck's
    if rec.kind == "cat" then return P.catIdleTick(rec, d) end
    local t = now()
    if d.mode == "stay" then
        rec.stillSince = rec.stillSince or t
        if t - rec.stillSince >= P.REST_AFTER_MS and not (rec.anims and rec.anims.lwsRest) then
            P.anim(rec, "lwsRest", true)
            log("%s lies down", tostring(rec.piece))
        end
        if rec.anims and rec.anims.lwsRest then return end
    end
    if not rec.idleAt then rec.idleAt = t + ZombRand(P.IDLE_MIN_MS, P.IDLE_MAX_MS) end
    if t >= rec.idleAt then
        rec.idleAt = t + ZombRand(P.IDLE_MIN_MS, P.IDLE_MAX_MS)
        local busy = false
        for _ in pairs(rec.anims or {}) do busy = true end
        if not busy then
            local var = LWS.PET_IDLE_VARS[ZombRand(1, #LWS.PET_IDLE_VARS + 1)]
            P.anim(rec, var, true, var == "lwsSniff" and 4000 or 3000)
        end
    end
end

-- walk or run (with a gap so it does not flip at one distance)
local function setGait(rec, owner, dd)
    local ownerRuns = false
    pcall(function() ownerRuns = owner:isRunning() or owner:isSprinting() end)
    local run = rec.run == true
    if dd > P.RUN_FROM or ownerRuns then run = true elseif dd < P.WALK_UNDER then run = false end
    if run ~= rec.run then rec.run = run end
    pcall(function()
        rec.animal:setVariable("animalRunning", run)
        -- our walk / run speeds are for the raccoon-rigged dogs and cats; a horse keeps Horse Mod's
        if not rec.big then rec.animal:setVariable("animalSpeed", run and LWS.PET_RUN_SPEED or LWS.PET_WALK_SPEED) end
    end)
end

-- ------------------------------------------------------------- state
function P.stateFor(player)
    local want = P.wanted(player)
    local rec = want and P.active[want.key]
    local st = {
        enabled = P.sv("PetsEnabled") == true, commands = P.sv("PetCommands") == true,
        feeding = P.sv("PetFeeding") == true, hungerOn = P.sv("PetHunger") == true,
    }
    if want then
        local d = P.data(want.o, want.uid)
        st.piece, st.uid, st.mode, st.hunger = want.piece, want.uid, d.mode, d.hunger
        st.kind = want.pet.kind
        if want.pet.kind == "foal" then st.growH, st.growNeed = tonumber(d.outH) or 0, P.growHours() end
        st.out = rec ~= nil and valid(rec.animal)
        st.away = want.away == true
        st.id = rec and rec.id or nil
    end
    return st
end

function P.sendState(player)
    local st = P.stateFor(player)
    LWS.toClient(player, "PetState", st)
    -- 0.7.14: what the owner was told (P.step sends it again when it is wrong)
    local rec = st.uid and P.active[LWS.ownerKey(player)]
    if rec then rec.sentOut, rec.sentId = st.out == true, st.id end
end

-- the pet out = the wardrobe (called from LWS.Server.ensure and the commands)
function P.sync(player, why)
    if not player or (player.isDead and player:isDead()) then return end
    local key = LWS.ownerKey(player)
    if not key then return end
    local want = P.wanted(player)
    -- the "put away" mark belongs to the pet in the slot: taken off or
    -- another pet worn -> it goes (that pet comes out the next time)
    local oo = LWS.Server and LWS.Server.owner(key, false)
    if oo and oo.petAway ~= nil and (not want or want.uid ~= oo.petAway) and P.sv("PetsEnabled") then
        log("%s: the put-away mark of pet %s cleared (%s)", tostring(key), tostring(oo.petAway), want and "another pet worn" or "taken off")
        oo.petAway = nil
    end
    local rec = P.active[key]
    local changed = false
    if rec and (not want or want.uid ~= rec.uid or want.away) then
        local why2 = want and (want.away and "put away" or "another pet") or (P.sv("PetsEnabled") and "taken off" or "pets are off in sandbox")
        if not P.despawn(key, why2) then
            -- 1.3.0: a horse someone is riding: it goes when they get off (P.step)
            LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_HorseDismountFirst", arg = LWS.pieceName(rec.piece), text = true })
            P.sendState(player)
            return
        end
        rec, changed = nil, true
        -- the owner chose: the new pet comes now (the wait is only for a lost one)
        if P.respawnAt then P.respawnAt[key] = nil end
    end
    if want and not rec and not want.away then
        local t = now()
        P.respawnAt = P.respawnAt or {}
        if not P.respawnAt[key] or t >= P.respawnAt[key] then
            P.respawnAt[key] = t + P.RESPAWN_MS
            if P.spawn(player, want, why) then changed = true end
        end
    end
    if changed or why ~= "sweep" then P.sendState(player) end
end

-- ------------------------------------------------------------- hunger
P.OLD_HUNGER_HOURS = 72
-- 1.5.4: a foal grows up after FoalGrowDays game days OUT (counted while it
-- walks with its owner); the owner is told once when it is ready
function P.growHours() return math.max(1, tonumber(P.sv("FoalGrowDays")) or 10) * 24 end
function P.growTick(player, rec, d, dt)
    if rec.kind ~= "foal" or dt <= 0 then return end
    d.outH = (tonumber(d.outH) or 0) + dt
    if d.outH >= P.growHours() and not d.growTold then
        d.growTold = true
        log("%s: %s has been out %.0f game hours -- ready to grow up", LWS.name(player), tostring(rec.piece), d.outH)
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_FoalReady", arg = LWS.pieceName(rec.piece), text = true })
        P.voice(rec, "happy")
        P.sendState(player)
    end
end

-- 1.5.13 (owner 2026-12-15: "a horse's food only decides riding: 1 percent
-- is enough to ride, over 50 it lets you on with zombies near, over 80 it does
-- not run from zombies; the food goes down with TIME, not with riding"):
-- a grown horse empties in HorseHungerHours game hours (72) whatever it does;
-- below 1 percent counts as empty (no riding). The owner's client is told
-- again whenever the food crosses one of the lines (it decides the mount).
P.HORSE_EMPTY = 0.01
function P.horseHungerHours() return math.max(1, tonumber(P.sv("HorseHungerHours")) or 72) end
-- percent lines (sandbox), as 0..1
function P.zombieRideFood() return math.max(0, math.min(100, tonumber(P.sv("HorseZombieRideFood")) or 50)) / 100 end
function P.noFleeFood() return math.max(0, math.min(100, tonumber(P.sv("HorseNoFleeFood")) or 80)) / 100 end

-- the food went under / over a line of the horse's rules: log + the owner's
-- client gets the new value (it checks the mount with it) + a word to the owner
function P.horseLines(player, rec, before, after)
    local lines = { { P.noFleeFood(), "IGUI_LWS_Msg_HorseNoFleeOff", "stands its ground", "runs from zombies again" },
        { P.zombieRideFood(), "IGUI_LWS_Msg_HorseZombieRideOff", "lets its owner on with zombies near", "no longer lets its owner on with zombies near" } }
    local changed = false
    for _, L in ipairs(lines) do
        local cut = L[1]
        if before > cut and after <= cut then
            changed = true
            log("%s: %s food %.0f%% -> %.0f%%: under %.0f%% -- it %s", LWS.name(player), tostring(rec.piece), before * 100, after * 100, cut * 100, L[4])
            LWS.toClient(player, "Msg", { key = L[2], arg = LWS.pieceName(rec.piece), text = true })
        elseif before <= cut and after > cut then
            changed = true
            log("%s: %s food %.0f%% -> %.0f%%: over %.0f%% -- it %s", LWS.name(player), tostring(rec.piece), before * 100, after * 100, cut * 100, L[3])
        end
    end
    if changed then P.sendState(player) end
end

function P.hungerTick(player, rec, o)
    local d = P.data(o, rec.uid)
    local h = hour()
    local dt = h - (tonumber(d.hourAt) or h)
    d.hourAt = h
    P.growTick(player, rec, d, dt)
    if not P.sv("PetHunger") or dt <= 0 then return d end
    -- 0.7.11 (owner: "ความหิวสัตว์เลี้ยงให้ลดช้าลง 5เท่า"): the default went 72 -> 360;
    -- a server still on the old default (saved in its sandbox) gets the new one
    local hours = math.max(1, tonumber(P.sv("PetHungerHours")) or 360)
    if hours == P.OLD_HUNGER_HOURS then
        hours = P.OLD_HUNGER_HOURS * 5
        LWS.logOnce("hunger72", "Pets", "PetHungerHours is the old default %d -- pets get hungry 5 times slower (%d h)", P.OLD_HUNGER_HOURS, hours)
    end
    -- 1.5.4 (owner 2026-12-09: "ridden, full to empty in 24 game hours; a foal
    -- goes down with time, it can not be ridden"): a horse with a rider empties
    -- in HorseRiddenHours, a foal always in FoalHungerHours; a horse standing
    -- with no rider like a dog or cat (PetHungerHours)
    if rec.kind == "foal" then
        hours = math.max(1, tonumber(P.sv("FoalHungerHours")) or 24)
    elseif rec.horse then
        hours = P.horseHungerHours()
        LWS.logOnce("horsehunger:" .. tostring(rec.uid), "Pets", "%s: %s -- a grown horse empties in %.0f game hours, ridden or not (logged once per pet)",
            LWS.name(player), tostring(rec.piece), hours)
    end
    local before = d.hunger
    d.hunger = math.max(0, d.hunger - dt / hours)
    if rec.horse and rec.kind ~= "foal" then
        if d.hunger > 0 and d.hunger < P.HORSE_EMPTY then d.hunger = 0 end
        P.horseLines(player, rec, before, d.hunger)
    end
    -- the owner hears about it at 25 % and when it reaches 0 (once each, until fed)
    if before >= 0.25 and d.hunger < 0.25 then
        log("%s: %s is hungry (%.0f%%)", LWS.name(player), rec.piece, d.hunger * 100)
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetHungry", arg = LWS.pieceName(rec.piece), text = true })
        P.voice(rec, "hungry")
        P.sendState(player)
    elseif before > 0 and d.hunger <= 0 then
        log("%s: %s is starving -- it will not take orders%s until fed", LWS.name(player), rec.piece, rec.horse and " or carry a rider" or "")
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetStarving", arg = LWS.pieceName(rec.piece), text = true })
        P.voice(rec, "hungry")
        P.sendState(player)
    end
    return d
end

-- ------------------------------------------------------------- following
local function dist(a, b)
    local dx, dy = a:getX() - b:getX(), a:getY() - b:getY()
    return math.sqrt(dx * dx + dy * dy)
end

local function pathTo(animal, owner)
    pcall(function()
        local b = animal:getBehavior()
        if b then b:setBlockMovement(false) end
    end)
    animal:pathToCharacter(owner)
    pcall(function() animal:setVariable("bPathfind", true) end)
end

-- 0.7.7: waiting by the owner / following (see P.step)
P.REST_NEAR = 2.5          -- a follower this close stops and waits
P.FOLLOW_FROM = 5          -- a waiting pet follows when the owner is farther than this
P.STUCK_MS = 2000          -- a follower is checked for progress this often ...
P.STUCK_MOVE = 0.35        -- ... and is stuck when it moved less than this (tiles)
P.STUCK_TRIES = 3          -- stuck this many checks in a row (and not close): brought over
P.WAITING = { mode = "stay" }   -- a waiting pet idles like a staying one (sits, lies down)
-- 1.3.0: a horse is big -- it waits farther off and follows later
P.HORSE_REST_NEAR, P.HORSE_FOLLOW_FROM = 4, 7
local function restNear(rec) return rec.big and P.HORSE_REST_NEAR or P.REST_NEAR end
local function followFrom(rec) return rec.big and P.HORSE_FOLLOW_FROM or P.FOLLOW_FROM end

function P.stop(rec)
    local a = rec.animal
    pcall(function() a:stopAllMovementNow() end)
    pcall(function() a:setVariable("bPathfind", false) end)
    pcall(function() a:setVariable("animalRunning", false) end)
    pcall(function() local b = a:getBehavior(); if b then b:setBlockMovement(true) end end)
    rec.run = false
end
function P.unblock(rec)
    pcall(function() local b = rec.animal:getBehavior(); if b then b:setBlockMovement(false) end end)
end
function P.startFollow(rec)
    local a = rec.animal
    rec.following = true
    rec.waitFrom = nil
    rec.stillSince, rec.idleAt = nil, nil
    rec.progX, rec.progY, rec.progAt, rec.stuck = a:getX(), a:getY(), now(), 0
    P.unblock(rec)
end
function P.arrive(rec, owner, dd, why)
    rec.following = false
    rec.stuck = 0
    -- it stopped farther out than usual (stuck): it follows again only when
    -- the owner gets 2 tiles farther than that, never at once
    rec.waitFrom = math.max(followFrom(rec), dd + 2)
    rec.waitX, rec.waitY = rec.animal:getX(), rec.animal:getY()
    rec.stillSince, rec.idleAt = now(), nil
    P.stop(rec)
    log("%s: %s waits by its owner (%.1f tiles, %s)", LWS.name(owner), rec.piece, dd, why)
end

-- 0.7.8 (owner, 2026-10-29: "เวลามีซอมบี้อยู่ใกล้ให้มีพฤติกรรมเหมือนตอนโดนปืนยิง ที่มี
-- การร้องและวิ่งหนีไป แล้วให้ไปนั่งรอที่ห่างๆจนกว่าซอมบี้จะหายไปค่อยกลับมามีพฤติกรรม
-- ปกติ"): a zombie within PetFearRange of the pet -> it cries (its pain
-- voice), runs FLEE_DIST tiles away from the zombies, sits there, runs
-- again if one comes close, and when no zombie has been within the range
-- + CALM_EXTRA for CALM_MS it comes back (a staying pet to its spot).
-- Shots alone still do not scare it (0.7.5). Called "Come" = brave a moment.
P.FEAR_SCAN_MS = 1000
P.FLEE_DIST = 12
P.CALM_EXTRA = 5
P.CALM_MS = 10000
P.REFLEE_MS = 3000
P.FEAR_VOICE_MS = 6000
P.BRAVE_MS = 8000

function P.fearRange() return math.max(2, tonumber(P.sv("PetFearRange")) or 7) end

-- zombies (alive, same floor) within `range` of the animal: count, centre, nearest
function P.zombiesNear(animal, range)
    local cell = getCell and getCell()
    local list = cell and cell.getZombieList and cell:getZombieList()
    if not list then return 0 end
    local ax, ay, az = animal:getX(), animal:getY(), math.floor(animal:getZ())
    local r2 = range * range
    local n, sx, sy, best = 0, 0, 0, nil
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z and not z:isDead() and math.floor(z:getZ()) == az then
            local dx, dy = z:getX() - ax, z:getY() - ay
            local dsq = dx * dx + dy * dy
            if dsq <= r2 then
                n, sx, sy = n + 1, sx + z:getX(), sy + z:getY()
                if not best or dsq < best then best = dsq end
            end
        end
    end
    if n == 0 then return 0 end
    return n, sx / n, sy / n, math.sqrt(best)
end

-- a path to a spot: the animal's own pathToLocation, else its PathFindBehavior2
function P.pathToXY(rec, x, y, z)
    local a = rec.animal
    P.unblock(rec)
    local how
    local ok, err = pcall(function()
        if a.pathToLocation then
            a:pathToLocation(x, y, z); how = "pathToLocation"
        else
            local pf = a.getPathFindBehavior2 and a:getPathFindBehavior2()
            if pf and pf.pathToLocation then pf:pathToLocation(x, y, z); how = "PathFindBehavior2" end
        end
        if how then a:setVariable("bPathfind", true) end
    end)
    if not ok then LWS.logOnce("pathxyerr", "Pets", "path to a spot FAILED: %s", tostring(err)) end
    LWS.logOnce("pathxy:" .. tostring(how), "Pets", "pets walk to a spot with %s", how or "NOTHING (no path-to-location method on the animal)")
    return how ~= nil
end

local function dryAt(x, y, z)
    local cell = getCell and getCell()
    local sq = cell and cell:getGridSquare(math.floor(x), math.floor(y), z)
    if not sq then return false end
    local ok, water = pcall(function() return sq:isWaterSquare() end)
    return not (ok and water)
end

-- run away from the zombies' centre (a few angles tried for a dry square)
function P.flee(rec, A, owner)
    local a = rec.animal
    local ax, ay, z = a:getX(), a:getY(), math.floor(a:getZ())
    local vx, vy = ax - (rec.zcx or ax), ay - (rec.zcy or ay)
    if vx * vx + vy * vy < 0.01 then vx, vy = ax - owner:getX() + 0.5, ay - owner:getY() + 0.3 end
    local len = math.sqrt(vx * vx + vy * vy)
    vx, vy = vx / len, vy / len
    for _, deg in ipairs({ 0, 30, -30, 60, -60, 90, -90, 135, -135 }) do
        local r = math.rad(deg)
        local dx, dy = vx * math.cos(r) - vy * math.sin(r), vx * math.sin(r) + vy * math.cos(r)
        local tx, ty = ax + dx * P.FLEE_DIST, ay + dy * P.FLEE_DIST
        if dryAt(tx, ty, z) then
            A.target, A.fleeAt, A.sitting = { x = tx, y = ty }, now(), false
            P.animTick(rec, true)
            pcall(function()
                a:setVariable("animalRunning", true)
                if not rec.big then a:setVariable("animalSpeed", LWS.PET_RUN_SPEED) end
            end)
            rec.run = true
            P.pathToXY(rec, math.floor(tx), math.floor(ty), z)
            return true
        end
    end
    LWS.logOnce("fleenowhere:" .. tostring(rec.piece), "Pets", "%s found nowhere dry to run to -- it waits where it is", tostring(rec.piece))
    A.target, A.fleeAt = { x = ax, y = ay }, now()
    return false
end

-- 1.5.6 (owner 2026-12-10: "the horse will not let me ride it when a zombie
-- is near"): a grown horse pet ran off like a dog (it is a pet), so its owner
-- could never get on it to ride away. Now it stands its ground while its owner
-- is within LifeWithStyle.HorseCalmNearOwner tiles (10; 0 = scared like the
-- other pets); a horse that was running stops where it is. Foals are still scared.
-- 1.5.10 (owner 2026-12-14: "a horse must run away, and no riding while
-- zombies are near"): taken back -- a horse runs from zombies like every
-- other pet (P.fearTick), and the CLIENT refuses to mount while a zombie is
-- within LifeWithStyle.HorseNoRideZombies tiles of it (LWS_HorseClient).
-- HorseCalmNearOwner is gone from the sandbox.
-- 1.5.13 (owner 2026-12-15): a grown horse whose food is over HorseNoFleeFood
-- percent (80) does not run from zombies, even close ones; a foal always runs.
function P.horseCalm(rec, dd, d)
    if not rec.horse or rec.kind == "foal" then return false end
    return (tonumber(d and d.hunger) or 1) > P.noFleeFood()
end

-- true = scared this tick (the normal follow / stay logic waits)
function P.fearTick(key, rec, owner, d, dd, far)
    local t = now()
    -- 1.5.13: a dog that fights is not scared (a starving one is: it does not fight)
    local AB = LWS.PetAbilities
    local fighter = (rec.kind or "dog") == "dog" and AB and AB.fightOn and AB.fightOn()
        and not (P.sv("PetHunger") and (tonumber(d.hunger) or 1) <= 0)
    if not P.sv("PetZombieFear") or (rec.braveUntil and t < rec.braveUntil) or fighter then
        if rec.afraid then rec.afraid = nil; P.unblock(rec) end
        return false
    end
    if P.horseCalm(rec, dd, d) then
        if rec.afraid then
            rec.afraid = nil
            rec.run = false
            P.stop(rec)
            P.animTick(rec, true)
            log("%s: %s stops running from the zombies -- well fed (food %.0f%% > %.0f%%), it stands its ground", LWS.name(owner), rec.piece,
                (tonumber(d.hunger) or 1) * 100, P.noFleeFood() * 100)
        end
        return false
    end
    local animal = rec.animal
    local range = P.fearRange()
    local A = rec.afraid
    if not rec.scanAt or t - rec.scanAt >= P.FEAR_SCAN_MS then
        rec.scanAt = t
        local n, cx, cy, nearest = P.zombiesNear(animal, A and (range + P.CALM_EXTRA) or range)
        rec.zn, rec.zcx, rec.zcy, rec.znear = n, cx, cy, nearest
        if n > 0 then rec.zSeenAt = t end
    end
    if not A then
        if (rec.zn or 0) == 0 then return false end
        A = { since = t, stay = d.mode == "stay", stayX = rec.stayX, stayY = rec.stayY }
        rec.afraid = A
        rec.following = false
        rec.returning = nil
        P.voice(rec, "scared")
        A.voiceAt = t
        log("%s: %s is scared of %d zombie(s) (nearest %.1f tiles) -- it runs off", LWS.name(owner), rec.piece, rec.zn, rec.znear or 0)
        P.flee(rec, A, owner)
        return true
    end
    -- the owner went far away meanwhile: forget the fear, the bring-back takes over
    if dd > far * 1.5 then
        rec.afraid = nil
        log("%s: %s was scared but its owner is %.0f tiles away -- brought back", LWS.name(owner), rec.piece, dd)
        return false
    end
    -- calm again
    if t - (rec.zSeenAt or 0) >= P.CALM_MS then
        rec.afraid = nil
        log("%s: %s calms down (no zombie near for %d s, scared %d s)", LWS.name(owner), rec.piece,
            math.floor(P.CALM_MS / 1000), math.floor((t - A.since) / 1000))
        P.animTick(rec, true)
        if A.stay and d.mode == "stay" and A.stayX then
            rec.stayX, rec.stayY = A.stayX, A.stayY
            rec.returning = t
            P.pathToXY(rec, math.floor(A.stayX), math.floor(A.stayY), math.floor(animal:getZ()))
        else
            P.startFollow(rec)
        end
        return false
    end
    if (rec.zn or 0) > 0 and t - (A.voiceAt or 0) >= P.FEAR_VOICE_MS then
        A.voiceAt = t
        P.voice(rec, "scared")
    end
    -- at the safe spot: sit and wait
    if A.target and not A.sitting then
        local tx, ty = A.target.x - animal:getX(), A.target.y - animal:getY()
        if tx * tx + ty * ty < 2.25 or t - (A.fleeAt or t) > 15000 then
            A.sitting = true
            P.stop(rec)
            rec.stillSince, rec.idleAt = t, nil
            log("%s: %s waits at a safe spot (%.0f tiles from its owner)", LWS.name(owner), rec.piece, dd)
        end
    end
    -- a zombie came close again: run again
    if rec.znear and rec.znear < range and (A.sitting or t - (A.fleeAt or 0) >= P.REFLEE_MS) then
        log("%s: a zombie came close again (%.1f tiles) -- %s runs again", LWS.name(owner), rec.znear, rec.piece)
        P.voice(rec, "scared")
        A.voiceAt = t
        P.flee(rec, A, owner)
    end
    if A.sitting then
        P.animTick(rec, false)
        P.idleTick(rec, P.WAITING)
    end
    return true
end

-- 1.3.0: horse pets. true = this tick is done (ridden, or it was swapped).
--   * its remembered gear goes back on once it is out;
--   * a foal that grew up (Horse Mod turns a filly into a mare / stallion) is
--     made again as a foal -- the piece is a foal;
--   * ridden: nothing of ours moves it or touches its movement block (Horse
--     Mod drives it). Off again: it waits by its rider, and a put-away asked
--     meanwhile happens now.
function P.horseTick(key, rec, owner, dd)
    local animal = rec.animal
    if rec.gearPending then
        -- 1.5.10: only once Horse Mod has found the horse; what does not go on waits
        if LWS.Horses.ready(animal) then
            local _, left = LWS.Horses.applyGear(animal, rec.gearPending, rec.piece)
            rec.gearTries = (rec.gearTries or 0) + 1
            if left and rec.gearTries >= P.GEAR_TRIES then
                LWS.Horses.giveBackGear(left, owner, animal, rec.piece)
                left = nil
            end
            rec.gearPending = left
        else
            rec.gearWaitAt = rec.gearWaitAt or now()
            if now() - rec.gearWaitAt > 30000 then
                LWS.logOnce("gearwait:" .. tostring(key) .. ":" .. tostring(rec.id), "Horses", "%s: %s -- Horse Mod has not found this horse after 30 s; its gear still waits",
                    LWS.name(owner), rec.piece)
            end
        end
    end
    -- 1.5.11: the remembered gear follows what the horse wears now
    if not rec.gearPending and now() - (rec.gearSnapAt or 0) >= P.GEAR_SNAP_MS then
        rec.gearSnapAt = now()
        local gear, n = LWS.Horses.readGear(animal)
        local o = gear and LWS.Server and LWS.Server.owner(key, false)
        if o then
            local d = P.data(o, rec.uid)
            if not LWS.Horses.sameGear(d.gear, gear) then
                d.gear = gear
                log("%s: %s gear remembered as it is now (%d piece(s))", LWS.name(owner), tostring(rec.piece), n or 0)
            end
        end
    end
    if rec.kind == "foal" then
        local ok, t = pcall(function() return animal:getAnimalType() end)
        if ok and t ~= nil and tostring(t) ~= "filly" then
            log("%s: %s grew up into a %s -- made again as a foal", LWS.name(owner), rec.piece, tostring(t))
            if P.despawn(key, "grew up") then
                P.respawnAt = P.respawnAt or {}
                P.respawnAt[key] = nil
                P.sync(owner, "foal again")
            end
            return true
        end
    end
    if LWS.Horses.ridden(animal) then
        if not rec.ridden then
            rec.ridden = true
            rec.following, rec.afraid, rec.stayX, rec.stayY, rec.returning = false, nil, nil, nil, nil
            P.animTick(rec, true)
            -- 1.3.1: NOT unblocked -- Horse Mod blocks a ridden horse's own movement
            -- on purpose (Mounts.refreshMountedAnimalBlock: else vanilla wander paths
            -- it mid-ride) and drives it itself; 1.3.0's unblock undid that
            local r = LWS.Horses.rider(animal)
            log("%s: %s is ridden by %s", LWS.name(owner), rec.piece, r and LWS.name(r) or "?")
        end
        return true
    end
    if rec.ridden then
        rec.ridden = false
        log("%s: %s -- its rider got off", LWS.name(owner), rec.piece)
        if rec.awayPending then
            local why = rec.awayPending
            rec.awayPending = nil
            P.sync(owner, "after the ride (" .. tostring(why) .. ")")
            return true
        end
        P.arrive(rec, owner, dd, "the ride ended")
        return true
    end
    return false
end

function P.step(key, rec, owner)
    local animal = rec.animal
    -- 0.7.13: the online id can change after it came out (none yet at spawn):
    -- the owner's client must know the current one (its menu compares it)
    local id = idOf(animal)
    if id ~= nil and not LWS.sameId(id, rec.id) then
        log("%s: %s animal id %s -> %s", LWS.name(owner), rec.piece, tostring(rec.id), tostring(id))
        rec.id = id
        P.sendState(owner)
    -- 0.7.14 (owner's console: "no pet menu: no pet out ... out = false" with the
    -- dog right there): the state sent at spawn said out = false, because the
    -- new animal is not "in the world" until a tick later; nothing sent it
    -- again, so the owner's menu called it someone else's pet
    elseif rec.sentOut ~= true or not LWS.sameId(rec.sentId, rec.id) then
        log("%s: %s is out -- telling the owner again (they were told out = %s)", LWS.name(owner), rec.piece, tostring(rec.sentOut))
        P.sendState(owner)
    end
    -- nothing hurts it (zombies, players, falls, shots): health stays full,
    -- and a gunshot or a zombie does not scare it off (owner, 2026-10-24)
    pcall(function() if animal:getHealth() < 1 then animal:setHealth(1) end end)
    LWS.petCalm(animal)
    rec.protectAt = rec.protectAt or 0
    if now() - rec.protectAt > 2000 then rec.protectAt = now(); LWS.petProtect(animal) end
    local o = LWS.Server.owner(key, false)
    if not o then return end
    local d = P.hungerTick(owner, rec, o)
    local far = math.max(6, tonumber(P.sv("PetTeleportDistance")) or 25)
    local dd = dist(animal, owner)
    local dz = math.abs(math.floor(animal:getZ()) - math.floor(owner:getZ()))
    if rec.horse and P.horseTick(key, rec, owner, dd) then return end
    -- 1.5.13: a dog goes for zombies near its owner (LWS_PetAbilities A.fightTick)
    local AB = LWS.PetAbilities
    if not rec.horse and AB and AB.fightTick then
        local okF, busy = pcall(AB.fightTick, key, rec, owner, d, dd)
        if not okF then LWS.logOnce("fighterr:" .. key, "Pets", "%s: dog fight FAILED: %s", tostring(key), tostring(busy))
        elseif busy then return end
    end
    if P.fearTick(key, rec, owner, d, dd, far) then return end
    if d.mode == "stay" then
        -- back from a scare: walking to its spot (the drift stop waits)
        if rec.returning and rec.stayX then
            local rx, ry = animal:getX() - rec.stayX, animal:getY() - rec.stayY
            if rx * rx + ry * ry > 2.25 and now() - rec.returning < 20000 then return end
            rec.returning = nil
            P.stop(rec)
        end
        P.animTick(rec, false)
        P.idleTick(rec, d)
        -- it ran from where it was told to stay (a shot, a zombie): stop it there
        if not rec.stayX then rec.stayX, rec.stayY = animal:getX(), animal:getY() end
        local sx, sy = animal:getX() - rec.stayX, animal:getY() - rec.stayY
        if sx * sx + sy * sy > 4 then
            LWS.logOnce("petfled:" .. key .. ":" .. tostring(rec.stayX), "Pets", "%s: %s moved off its stay spot -- stopped there", LWS.name(owner), rec.piece)
            pcall(function() animal:stopAllMovementNow() end)
            pcall(function() local b = animal:getBehavior(); if b then b:setBlockMovement(true) end end)
            rec.stayX, rec.stayY = animal:getX(), animal:getY()
        end
        if dd > far * P.STAY_LEASH then
            d.mode = "follow"
            log("%s: %s was left too far away (%.0f tiles) -- it comes back and follows", LWS.name(owner), rec.piece, dd)
            P.despawn(key, "left too far")
            P.sync(owner, "came back")
            LWS.toClient(owner, "Msg", { key = "IGUI_LWS_Msg_PetCameBack", arg = LWS.pieceName(rec.piece), text = true })
        end
        return
    end
    -- too far, or another floor: it comes to the owner (a new animal beside them)
    if dd > far or (dz > 0 and dd > 4) then
        log("%s: %s is %.0f tiles away%s -- brought to the owner", LWS.name(owner), rec.piece, dd, dz > 0 and " on another floor" or "")
        P.despawn(key, "teleport")
        P.respawnAt = P.respawnAt or {}
        P.respawnAt[key] = nil
        P.sync(owner, "teleport")
        return
    end
    rec.stayX, rec.stayY = nil, nil
    -- being petted: it stays where it is a moment
    if rec.holdUntil and now() < rec.holdUntil then return end
    local t = now()
    -- 0.7.7 (owner, 2026-10-25: "ไม่ต้องพยายามให้สัตว์เลี้ยงเดินตลอดเวลา ตอนนี้มันติดที่
    -- อนิเมชั่นเดินหรือวิ่งอยู่กับที่บ่อยมาก ... นั่ง หรือทำอนิเมชั่นอื่นรอ จนกว่าผู้เล่นจะ
    -- ออกจากระยะแล้วค่อยเดินตาม"): two states with a gap between them --
    -- WAITING by the owner (stopped, no path, sits / lies down / idles like a
    -- staying pet) until the owner is farther than FOLLOW_FROM, then
    -- FOLLOWING (paths) until it is within REST_NEAR again. A follower that
    -- does not get anywhere (walking on the spot) waits instead when it is
    -- close, and is brought to the owner when it is not.
    if not rec.following then
        if dd > (rec.waitFrom or followFrom(rec)) then
            P.startFollow(rec)
            log("%s: %s follows (owner %.1f tiles away)", LWS.name(owner), rec.piece, dd)
        else
            -- it moved off its waiting spot by itself (scared, pushed): stop it there
            if not rec.waitX then rec.waitX, rec.waitY = animal:getX(), animal:getY() end
            local wx, wy = animal:getX() - rec.waitX, animal:getY() - rec.waitY
            if wx * wx + wy * wy > 2.25 then
                LWS.logOnce("petdrift:" .. key .. ":" .. tostring(math.floor(t / 60000)), "Pets", "%s: %s wandered off while waiting -- stopped", LWS.name(owner), rec.piece)
                P.stop(rec)
                rec.waitX, rec.waitY = animal:getX(), animal:getY()
            end
            P.animTick(rec, false)
            P.idleTick(rec, P.WAITING)
            return
        end
    end
    -- following
    if dd <= restNear(rec) then
        P.arrive(rec, owner, dd, "reached the owner")
        return
    end
    -- getting anywhere? (checked every STUCK_MS)
    if t - (rec.progAt or t) >= P.STUCK_MS then
        local mx, my = animal:getX() - (rec.progX or animal:getX()), animal:getY() - (rec.progY or animal:getY())
        if mx * mx + my * my < P.STUCK_MOVE * P.STUCK_MOVE then
            rec.stuck = (rec.stuck or 0) + 1
            if dd <= followFrom(rec) + 1 then
                P.arrive(rec, owner, dd, "stuck close by")
                return
            end
            if rec.stuck >= P.STUCK_TRIES then
                log("%s: %s is stuck %.0f tiles away (%d checks) -- brought to the owner", LWS.name(owner), rec.piece, dd, rec.stuck)
                P.despawn(key, "stuck")
                P.respawnAt = P.respawnAt or {}
                P.respawnAt[key] = nil
                P.sync(owner, "stuck")
                return
            end
            rec.pathAt = 0
        else
            rec.stuck = 0
        end
        rec.progX, rec.progY, rec.progAt = animal:getX(), animal:getY(), t
    end
    LWS.petCalm(animal)
    P.animTick(rec, true)
    rec.idleAt = nil
    setGait(rec, owner, dd)
    local moved = not rec.ox or math.abs(owner:getX() - rec.ox) + math.abs(owner:getY() - rec.oy) > 1.5
    if t - (rec.pathAt or 0) >= P.REPATH_MS or (moved and t - (rec.pathAt or 0) >= 800) then
        rec.pathAt, rec.ox, rec.oy = t, owner:getX(), owner:getY()
        local ok, err = pcall(pathTo, animal, owner)
        if not ok then LWS.logOnce("patherr", "Pets", "path to the owner FAILED: %s", tostring(err)) end
    end
end

-- ------------------------------------------------------------- commands
local function petOf(player)
    local key = LWS.ownerKey(player)
    local rec = key and P.active[key]
    if not rec or not valid(rec.animal) then
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetNotOut" })
        return nil
    end
    local o = LWS.Server.owner(key, false)
    return rec, o and P.data(o, rec.uid), key
end

-- the best food the player carries: dog food first, then the most filling (LWS.petFoodValue)
local foodValue = function(item, kind) return LWS.petFoodFor and LWS.petFoodFor(item, kind) or LWS.petFoodValue(item) end

function P.findFood(player, wantType, kind)
    local inv = player:getInventory()
    local items = inv:getItems()
    local best, bestV
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if not wantType or LWS.typeOf(it) == wantType then
            local v = foodValue(it, kind)
            if v > 0 and (not bestV or v > bestV) then best, bestV = it, v end
        end
    end
    return best, bestV
end

-- a pet by its animal id (anyone may pet anyone's pet)
local function recById(id)
    for key, rec in pairs(P.active) do
        if rec.id ~= nil and LWS.sameId(rec.id, id) and valid(rec.animal) then return rec, key end
    end
    -- single player: the ids may all be the same -- the one pet there is
    if not isMP() then for key, rec in pairs(P.active) do if valid(rec.animal) then return rec, key end end end
    return nil
end

-- 1.5.6 (owner 2026-12-10: "the stroking buff as a moodle -- when can I
-- stroke again and what did it give"): the game's own stroking reward is
-- IsoPlayer.petAnimal (javap): once per game hour, on SP / the server only,
-- stress -0.15..0.35 and unhappiness / pain / boredom -15..35 each. Our own
-- stroking of dogs and cats (ISLWSPetAnimal) never called it, so they gave
-- nothing; horses go through the vanilla action. Now every stroke of a pet
-- (PetPet) calls player:petAnimal() HERE (its own hour limit stays the rule),
-- measures what it took off, and tells the owner "PetBuff" { got, gains,
-- left = game hours until the next one counts } for the moodle (LWS_PetMoodle).
P.PET_BUFF_HOURS = 1
P.petBuffAt = P.petBuffAt or {}   -- owner key -> world hour of the last stroke that counted
P.PET_STATS = { { "stress", "STRESS", 100 }, { "unhappy", "UNHAPPINESS", 1 }, { "pain", "PAIN", 1 }, { "boredom", "BOREDOM", 1 } }
local function statNow(stats, name)
    local st = CharacterStat and CharacterStat[name]
    if not st or not stats or not stats.get then return nil end
    local ok, v = pcall(function() return stats:get(st) end)
    return ok and tonumber(v) or nil
end
function P.petBuff(player, rec)
    if not player then return end
    local key = LWS.ownerKey(player)
    local stats = player.getStats and player:getStats()
    local before = {}
    for _, e in ipairs(P.PET_STATS) do before[e[1]] = statNow(stats, e[2]) end
    local called = false
    if player.petAnimal then called = pcall(player.petAnimal, player) end
    if not called then LWS.logOnce("petbuff:nocall", "Pets", "IsoPlayer.petAnimal could not be called -- stroking gives the game's reward only through the vanilla action") end
    local gains, got = {}, false
    for _, e in ipairs(P.PET_STATS) do
        local a = statNow(stats, e[2])
        local g = (before[e[1]] and a) and (before[e[1]] - a) * e[3] or 0
        if g > 0.05 then got = true end
        gains[e[1]] = math.floor(math.max(0, g) + 0.5)
    end
    local h = hour()
    if got and key then P.petBuffAt[key] = h end
    local at = key and P.petBuffAt[key]
    local left = at and math.max(0, at + P.PET_BUFF_HOURS - h) or 0
    log("%s strokes %s: %s (stress -%d, unhappy -%d, pain -%d, bored -%d), next in %.2f game h",
        LWS.name(player), tostring(rec and rec.piece), got and "the game's stroking reward" or "no reward (the game's 1-hour limit)",
        gains.stress, gains.unhappy, gains.pain, gains.boredom, left)
    LWS.toClient(player, "PetBuff", { got = got, gains = gains, left = left })
end

P.PET_HOLD_MS = 6000
P.PET_WAIT_MS = 10000
P.PET_HOLD_MAX_MS = 30000
function P.handle(player, command, args)
    -- 0.7.12: someone walks over to pet it -- it stands still meanwhile (it
    -- kept walking off and the stroke went into the air)
    if command == "PetStateAsk" then
        log("%s asked for the pet state", LWS.name(player))
        P.sendState(player)
        return
    elseif command == "PetHold" then
        local rec = recById(tonumber(args.id))
        if not rec then log("REJECTED PetHold from %s: no such pet out (%s)", LWS.name(player), tostring(args.id)); return end
        -- 1.5.6: the horse gear lines ask for longer (args.ms, at most P.PET_HOLD_MAX_MS)
        local ms = math.max(P.PET_WAIT_MS, math.min(P.PET_HOLD_MAX_MS, tonumber(args.ms) or 0))
        rec.holdUntil = now() + ms
        pcall(function() rec.animal:stopAllMovementNow() end)
        pcall(function() rec.animal:faceThisObject(player) end)
        log("%s walks over to %s -- it waits %d s", LWS.name(player), tostring(rec.piece), math.floor(ms / 1000))
        return
    elseif command == "PetPet" then
        local rec = recById(tonumber(args.id))
        if not rec then log("REJECTED PetPet from %s: no such pet out (%s)", LWS.name(player), tostring(args.id)); return end
        -- it stays still to be stroked, and is happy about it
        rec.holdUntil = now() + P.PET_HOLD_MS
        pcall(function() rec.animal:stopAllMovementNow() end)
        pcall(function() rec.animal:faceThisObject(player) end)
        P.voice(rec, "happy")
        log("%s pets %s", LWS.name(player), tostring(rec.piece))
        local okB, errB = pcall(P.petBuff, player, rec)
        if not okB then log("stroking reward FAILED: %s", tostring(errB)) end
        return
    elseif command == "PetFeed" then
        if not P.sv("PetFeeding") then log("REJECTED PetFeed from %s: feeding is off in sandbox", LWS.name(player)); return end
        local rec, d = petOf(player)
        if not rec or not d then return end
        local item, v = P.findFood(player, args.type and tostring(args.type) or nil, rec.kind)
        if not item then
            log("%s: no food the pet can eat%s", LWS.name(player), args.type and (" (" .. tostring(args.type) .. ")") or "")
            LWS.toClient(player, "Msg", { key = LWS.isHorseKind(rec.kind) and "IGUI_LWS_Msg_HorseNoFruit"
                or (rec.kind == "deer" and "IGUI_LWS_Msg_DeerNoPlant" or "IGUI_LWS_Msg_PetNoFood") })
            return
        end
        local t = LWS.typeOf(item)
        local inv = player:getInventory()
        pcall(function() inv:Remove(item) end)
        if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, inv, item) end
        local before = d.hunger
        d.hunger = math.min(1, d.hunger + v)
        d.hourAt = hour()
        log("%s fed %s with %s: %.0f%% -> %.0f%%", LWS.name(player), rec.piece, t, before * 100, d.hunger * 100)
        if rec.horse and rec.kind ~= "foal" then P.horseLines(player, rec, before, d.hunger) end
        P.voice(rec, "eat")
        P.anim(rec, "lwsEat", true, 4000)
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetFed", arg = LWS.pieceName(rec.piece), text = true })
        P.sendState(player)
    elseif command == "PetGrow" then
        -- 1.5.4: the foal grows into the grown horse of ITS breed (same coat)
        local rec, d, key = petOf(player)
        if not rec or not d then return end
        if rec.kind ~= "foal" then log("REJECTED PetGrow from %s: %s is not a foal", LWS.name(player), tostring(rec.piece)); return end
        if (tonumber(d.outH) or 0) < P.growHours() then
            log("REJECTED PetGrow from %s: %s out %.0f of %d game hours", LWS.name(player), tostring(rec.piece), tonumber(d.outH) or 0, P.growHours())
            LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_FoalNotYet" })
            return
        end
        local want = P.wanted(player)
        local adult = want and LWS.adultOf(want.piece)
        if not want or not adult then log("PetGrow from %s: no grown horse of the breed of %s in the catalog", LWS.name(player), tostring(want and want.piece)); return end
        local from = want.piece
        want.o.items[want.uid].p = adult.id
        d.outH, d.growTold = nil, nil
        log("%s: %s grew up into %s (same breed %s)", LWS.name(player), tostring(from), tostring(adult.id), tostring(adult.pet.breed))
        if P.despawn(want.key, "grew up") then
            P.respawnAt = P.respawnAt or {}
            P.respawnAt[want.key] = nil
        end
        P.sync(player, "grew up")
        if LWS.Server and LWS.Server.sendState then LWS.Server.sendState(player, want.o) end
        LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_FoalGrew", arg = LWS.pieceName(adult.id), text = true })
        return
    elseif command == "PetAway" or command == "PetOut" then
        -- 1.5.11: put away = in the Pet slot, not out (gear, food and orders
        -- kept); out = it comes out again. Taking it OFF the slot is TakeOff.
        local want = P.wanted(player)
        if not want then
            log("REJECTED %s from %s: no pet in the Pet slot", command, LWS.name(player))
            P.sendState(player)
            return
        end
        if command == "PetAway" then
            want.o.petAway = want.uid
            log("%s puts %s away (it stays in the Pet slot)", LWS.name(player), tostring(want.piece))
            P.sync(player, "put away")
        else
            want.o.petAway = nil
            P.respawnAt = P.respawnAt or {}
            P.respawnAt[want.key] = nil
            log("%s calls %s out", LWS.name(player), tostring(want.piece))
            P.sync(player, "called out")
        end
        return
    elseif command == "PetMode" or command == "PetCome" or command == "PetSpeak" then
        if not P.sv("PetCommands") then log("REJECTED %s from %s: commands are off in sandbox", command, LWS.name(player)); return end
        local rec, d = petOf(player)
        if not rec or not d then return end
        -- a starving pet only follows (feeding it brings the tricks back)
        if P.sv("PetHunger") and d.hunger <= 0 and command ~= "PetCome" then
            log("%s: %s is starving and ignores %s", LWS.name(player), rec.piece, command)
            P.voice(rec, "hungry")
            LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_PetStarving", arg = LWS.pieceName(rec.piece), text = true })
            return
        end
        if command == "PetMode" then
            d.mode = args.mode == "stay" and "stay" or "follow"
            if d.mode == "stay" then
                rec.stillSince = now()
                pcall(function() rec.animal:stopAllMovementNow() end)
                pcall(function() local b = rec.animal:getBehavior(); if b then b:setBlockMovement(true) end end)
            else
                rec.pathAt = 0
                P.startFollow(rec)
                pcall(pathTo, rec.animal, player)
            end
            log("%s: %s -> %s", LWS.name(player), rec.piece, d.mode)
        elseif command == "PetCome" then
            d.mode = "follow"
            rec.pathAt = now()
            -- called: it comes even when scared, and is brave a moment
            if rec.afraid then log("%s: %s is called while scared -- it comes", LWS.name(player), rec.piece) end
            rec.afraid = nil
            rec.braveUntil = now() + P.BRAVE_MS
            P.startFollow(rec)   -- comes over even when the owner is close
            local ok, err = pcall(pathTo, rec.animal, player)
            log("%s calls %s%s", LWS.name(player), rec.piece, ok and "" or (" -- path FAILED: " .. tostring(err)))
        else
            P.voice(rec, "speak")
            log("%s: %s barks", LWS.name(player), rec.piece)
        end
        P.sendState(player)
    else
        log("REJECTED unknown pet command %s from %s", tostring(command), LWS.name(player))
    end
end

-- ------------------------------------------------------------- the loops
local function isPetType(animal)
    return LWS.isPetAnimal(animal)
end

-- every lwspet_ animal that is not an out pet goes (a saved copy, a lost one)
function P.sweep()
    local cell = getCell and getCell()
    local list = cell and cell:getAnimals()
    if not list then return end
    -- compared object by object: in single player the online ids may all be the same
    local mine = {}
    for _, rec in pairs(P.active) do mine[#mine + 1] = rec.animal end
    local stray = {}
    for i = 0, list:size() - 1 do
        local a = list:get(i)
        if a and isPetType(a) then
            local out = false
            for _, m in ipairs(mine) do if m == a then out = true end end
            if not out then stray[#stray + 1] = a end
        end
    end
    for _, a in ipairs(stray) do
        local md
        pcall(function() md = a:getModData().LWS_pet end)
        -- 1.5.11: a horse left behind (lost) that shows up again: its
        -- saddlebags go back to its owner first (its gear is on the new one);
        -- with the owner away it waits, so nothing in the bags is lost
        local keep = false
        if LWS.isHorseAnimal and LWS.isHorseAnimal(a) and LWS.Horses and LWS.Horses.readGear then
            local _, _, bags = LWS.Horses.readGear(a)
            if bags and #bags > 0 then
                local owner = md and md.owner and LWS.Server and LWS.Server.onlineByKey and LWS.Server.onlineByKey(md.owner) or nil
                if owner then
                    LWS.Horses.packGear(a, owner, "stray copy of " .. tostring(md.uid))
                else
                    keep = true
                    LWS.logOnce("straybags:" .. tostring(idOf(a)), "Pets", "a stray horse copy with %d saddlebag(s) waits for its owner %s (not online)",
                        #bags, md and tostring(md.owner) or "?")
                end
            end
        end
        if not keep then
            log("removed a stray pet copy (%s, animal id %s, owner %s)", tostring(a:getAnimalType()), tostring(idOf(a)), md and tostring(md.owner) or "?")
            deleteAnimal(a)
        end
    end
end

-- a pet must never sit in an inventory (vanilla's pick-up, or any other way in):
-- the item goes, the pet comes back out beside its owner
function P.cleanInventory(player)
    local inv = player and player:getInventory()
    if not inv then return 0 end
    local items, gone = inv:getItems(), {}
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        local okA, isAnimal = pcall(function() return instanceof(it, "AnimalInventoryItem") end)
        if okA and isAnimal then
            local a
            pcall(function() a = it:getAnimal() end)
            if a and LWS.isPetAnimal(a) then gone[#gone + 1] = it end
        end
    end
    for _, it in ipairs(gone) do
        pcall(function() inv:Remove(it) end)
        if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, inv, it) end
        log("%s: a pet was in the inventory -- removed (it walks beside its owner instead)", LWS.name(player))
    end
    return #gone
end

local function ownerOnline(key)
    return LWS.Server and LWS.Server.onlineByKey and LWS.Server.onlineByKey(key) or nil
end

local nextTick, nextSweep = 0, 0
function P.onTick()
    if isClient and isClient() then return end
    local t = now()
    if t < nextTick then return end
    nextTick = t + P.TICK_MS
    local keys = {}
    for key in pairs(P.active) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        local rec = P.active[key]
        local owner = ownerOnline(key)
        if not owner or (owner.isDead and owner:isDead()) then
            P.despawn(key, owner and "owner died" or "owner left")
        elseif not P.sv("PetsEnabled") then
            P.despawn(key, "pets are off in sandbox")
            P.sendState(owner)
        elseif not valid(rec.animal) then
            P.active[key] = nil
            local o = rec.horse and LWS.Server and LWS.Server.owner(key, false)
            local gd = o and P.data(o, rec.uid).gear
            local gn = 0
            if gd then for _ in pairs(gd) do gn = gn + 1 end end
            log("%s: %s was lost (unloaded or removed) -- it comes back%s", LWS.name(owner), tostring(rec.piece),
                rec.horse and string.format(" with its gear as last seen (%d piece(s))", gn) or "")
            P.sync(owner, "lost")
        else
            local ok, err = pcall(P.step, key, rec, owner)
            if not ok then LWS.logOnce("steperr:" .. key, "Pets", "%s: pet step FAILED: %s", tostring(key), tostring(err)) end
        end
    end
    if t >= nextSweep then
        nextSweep = t + P.SWEEP_MS
        local online = (isServer and isServer()) and getOnlinePlayers and getOnlinePlayers()
        if online then
            for i = 0, online:size() - 1 do pcall(P.cleanInventory, online:get(i)) end
        elseif getPlayer and getPlayer() then
            pcall(P.cleanInventory, getPlayer())
        end
        local ok, err = pcall(P.sweep)
        if not ok then LWS.logOnce("sweeperr", "Pets", "stray pet sweep FAILED: %s", tostring(err)) end
    end
end

local function onDeath(player)
    if not player or (isClient and isClient()) then return end
    local key = LWS.ownerKey(player)
    if key and P.active[key] then P.despawn(key, "owner died") end
end

if Events and not P.registered then
    P.registered = true
    if Events.OnTick then Events.OnTick.Add(P.onTick) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(onDeath) end
    -- a hit on a pet (a shot, a swing): health back at once, logged
    if Events.OnWeaponHitCharacter then
        Events.OnWeaponHitCharacter.Add(function(attacker, target, weapon, damage)
            -- fires for every hit (zombies, players): animals only (0.7.6)
            if not LWS.isPetAnimal(target) then return end
            pcall(function() target:setHealth(1) end)
            LWS.petProtect(target)
            LWS.petCalm(target)
            LWS.logOnce("pethit:" .. LWS.name(attacker) .. ":" .. tostring(math.floor((getTimestampMs and getTimestampMs() or 0) / 60000)),
                "Pets", "a pet was hit by %s (%s) -- no harm done", LWS.name(attacker), tostring(damage))
        end)
    end
    if Events.OnGameStart then
        Events.OnGameStart.Add(function()
            log("pets: %s, commands %s, feeding %s, hunger %s (%s h), sounds %s, bring-back distance %s",
                tostring(P.sv("PetsEnabled")), tostring(P.sv("PetCommands")), tostring(P.sv("PetFeeding")),
                tostring(P.sv("PetHunger")), tostring(P.sv("PetHungerHours")), tostring(P.sv("PetSounds")), tostring(P.sv("PetTeleportDistance")))
        end)
    end
    if Events.OnServerStarted then
        Events.OnServerStarted.Add(function() log("server started: pets come out when their owners join") end)
    end
end

return P
