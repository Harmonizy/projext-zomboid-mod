--[[
    HARMONIE - Life With Style : what dogs and cats do for their owner
    (server / single player, 1.5.10).

    Owner 2026-12-14: "dogs and cats must have abilities of their own" -- the
    choices are ours (told to the owner):
      DOG, a watchdog
        * Warning bark: a living zombie comes within LifeWithStyle.DogAlertRange
          tiles of the OWNER (12; 0 = off) while there was none before (or
          DOG_ALERT_COOLDOWN_MS 45 s later): the dog barks and the owner reads
          "your dog growls: zombies to the north-east, 9 tiles" (8 directions).
        * Brave company: while the dog is within DOG_NEAR 6 tiles, the owner's
          PANIC goes down DOG_PANIC 5 points every ABILITY_MS 5 s.
      CAT, a comfort and a mouser
        * Purring: within CAT_NEAR 4 tiles and no zombie within CAT_CALM_RANGE
          10 tiles of the owner: STRESS -CAT_STRESS 0.01 (0..1), UNHAPPINESS
          and BOREDOM -CAT_MOOD 1 point every ABILITY_MS.
        * Mouser: every LifeWithStyle.CatHuntHours game hours out (3; 0 = off)
          the cat brings a Dead Mouse (CAT_RAT_CHANCE 30 percent: a Dead Rat)
          to an owner within 10 tiles -- into the inventory, said once.
    Only out pets, owner on the same floor; never while the pet is scared or
    the owner rides. Switch: LifeWithStyle.PetAbilities (on). The stat
    changes happen here (the game's authority for player stats); the owner's
    machine only shows the words ("PetAbility" command, LWS_Client).
]]--

require "HARMONIELifeWithStyle/LWS_Core"

LWS.PetAbilities = LWS.PetAbilities or {}
local A = LWS.PetAbilities
local log = function(...) LWS.log("PetAbility", ...) end

A.ABILITY_MS = 5000
A.DOG_ALERT_COOLDOWN_MS = 45000
A.DOG_NEAR = 6
A.DOG_PANIC = 5
A.CAT_NEAR = 4
A.CAT_CALM_RANGE = 10
A.CAT_STRESS = 0.01
A.CAT_MOOD = 1
A.CAT_RAT_CHANCE = 30
A.HUNT_NEAR = 10
A.state = A.state or {}          -- owner key -> { alertAt, zombies, huntH, panic, stress, mood, gifts }

local function sv(name, default)
    local t = SandboxVars and SandboxVars.LifeWithStyle
    local v = t and t[name]
    if v == nil then return default end
    return v
end
function A.on() return sv("PetAbilities", true) ~= false end
function A.alertRange() return math.max(0, tonumber(sv("DogAlertRange", 12)) or 12) end
function A.huntHours() return math.max(0, tonumber(sv("CatHuntHours", 3)) or 3) end

local function now() return getTimestampMs and getTimestampMs() or 0 end
local function hour()
    local gt = getGameTime and getGameTime()
    return gt and gt:getWorldAgeHours() or 0
end

local function stat(player, name)
    local st = CharacterStat and CharacterStat[name]
    local stats = player and player.getStats and player:getStats()
    if not st or not stats then return nil end
    local ok, v = pcall(function() return stats:get(st) end)
    return ok and tonumber(v) or nil
end
-- lower a stat by `by` (never below 0); -> how much it went down
local function lower(player, name, by)
    local st = CharacterStat and CharacterStat[name]
    local stats = player and player.getStats and player:getStats()
    local v = stat(player, name)
    if not st or not stats or not v or v <= 0 then return 0 end
    local nv = math.max(0, v - by)
    local ok = pcall(function() stats:set(st, nv) end)
    return ok and (v - nv) or 0
end

-- 8 compass directions (the game's y grows to the south). No trigonometry:
-- a side counts when the other one is under tan(22.5 deg) of it.
A.TAN225 = 0.4142
function A.dirOf(dx, dy)
    local ax, ay = math.abs(dx), math.abs(dy)
    local ns = dy < 0 and "N" or "S"
    local ew = dx > 0 and "E" or "W"
    if ay <= ax * A.TAN225 then return ew end
    if ax <= ay * A.TAN225 then return ns end
    return ns .. ew
end

-- living zombies on the owner's floor within `range`: count, nearest dx, dy, distance
function A.zombiesAround(player, range)
    local cell = getCell and getCell()
    local list = cell and cell.getZombieList and cell:getZombieList()
    if not list or range <= 0 then return 0 end
    local px, py, pz = player:getX(), player:getY(), math.floor(player:getZ())
    local n, best, bx, by = 0, nil, 0, 0
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z and not z:isDead() and math.floor(z:getZ()) == pz then
            local dx, dy = z:getX() - px, z:getY() - py
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= range then
                n = n + 1
                if not best or d < best then best, bx, by = d, dx, dy end
            end
        end
    end
    return n, bx, by, best
end

local function petDist(rec, owner)
    local a = rec.animal
    local ok, d, dz = pcall(function()
        local dx, dy = a:getX() - owner:getX(), a:getY() - owner:getY()
        return math.sqrt(dx * dx + dy * dy), math.abs(math.floor(a:getZ()) - math.floor(owner:getZ()))
    end)
    if not ok then return 999, 9 end
    return d, dz
end

local function riding(owner)
    local H = LWS.Horses
    if not (H and H.module) then return false end
    local M = H.module("HorseMod/Mounts")
    if not M or not M.getMount then return false end
    local ok, m = pcall(M.getMount, owner)
    return ok and m ~= nil
end

function A.dog(key, rec, owner, S, dist)
    -- brave company
    if dist <= A.DOG_NEAR then
        local got = lower(owner, "PANIC", A.DOG_PANIC)
        S.panic = (S.panic or 0) + got
    end
end

-- 1.5.15 (owner 2026-12-17: "the detection goes to the cat instead of the
-- dog"): the warning (direction + distance) is the CAT's now; it hisses
function A.alert(key, rec, owner, S)
    local range = A.alertRange()
    if range <= 0 then return end
    local n, dx, dy, d = A.zombiesAround(owner, range)
    local t = now()
    if n > 0 and ((S.zombies or 0) == 0 or t - (S.alertAt or 0) >= A.DOG_ALERT_COOLDOWN_MS) and t - (S.alertAt or 0) >= 8000 then
        S.alertAt = t
        if LWS.Pets and LWS.Pets.voice then pcall(LWS.Pets.voice, rec, "scared") end
        local dir = A.dirOf(dx, dy)
        LWS.toClient(owner, "PetAbility", { a = "alert", n = n, dir = dir, dist = math.floor(d + 0.5), piece = rec.piece })
        log("%s: %s warns -- %d zombie(s), nearest %.1f tiles %s of its owner", LWS.name(owner), tostring(rec.piece), n, d, dir)
    end
    S.zombies = n
end

function A.cat(key, rec, owner, S, dist)
    A.alert(key, rec, owner, S)
    -- purring
    if dist <= A.CAT_NEAR and A.zombiesAround(owner, A.CAT_CALM_RANGE) == 0 then
        S.stress = (S.stress or 0) + lower(owner, "STRESS", A.CAT_STRESS)
        S.mood = (S.mood or 0) + lower(owner, "UNHAPPINESS", A.CAT_MOOD) + lower(owner, "BOREDOM", A.CAT_MOOD)
    end
    -- mouser
    local every = A.huntHours()
    if every > 0 then
        local h = hour()
        S.huntH = S.huntH or h
        if h - S.huntH >= every and dist <= A.HUNT_NEAR then
            S.huntH = h
            local ft = (ZombRand and ZombRand(100) < A.CAT_RAT_CHANCE) and "Base.DeadRat" or "Base.DeadMouse"
            local item
            local ok = pcall(function()
                item = owner:getInventory():AddItem(ft)
                if item and sendAddItemToContainer and isServer and isServer() then sendAddItemToContainer(owner:getInventory(), item) end
            end)
            if ok and item then
                S.gifts = (S.gifts or 0) + 1
                if LWS.Pets and LWS.Pets.voice then pcall(LWS.Pets.voice, rec, "happy") end
                LWS.toClient(owner, "PetAbility", { a = "gift", item = ft, piece = rec.piece })
                log("%s: %s brought %s", LWS.name(owner), tostring(rec.piece), ft)
            else
                LWS.logOnce("catgift", "PetAbility", "giving the cat's catch FAILED (%s)", tostring(ft))
            end
        end
    end
end

-- ------------------------------------------------------------- 1.5.13 dogs fight
-- Owner 2026-12-15: "I saw the original mod's dog (Companion Dogs) help fight
-- zombies -- can it do that again?" Our choices (told to the owner):
--   * a DOG (not a cat, not a horse) runs at a living zombie within
--     LifeWithStyle.DogFightRange tiles (6) of its owner -- of itself while it
--     was told to Stay -- on the same floor, and bites it every A.BITE_MS 1.5 s
--     when within A.BITE_REACH tiles: LifeWithStyle.DogBiteDamage (0.25) of
--     the zombie's health, A.STAGGER_CHANCE percent of bites make it stagger
--     back. A bite that empties the health kills it (the kill is the owner's).
--   * while it fights it does not run away from zombies (the fear is for
--     cats, foals and a dog with fighting off); nothing hurts it, as always.
--   * it stops when no zombie is left in range, when the target gets more
--     than A.LEASH tiles past the range from its owner, after A.GIVE_UP_MS
--     12 s without reaching it, when the owner rides, or when it is starving
--     (food 0 with hunger on); then it follows / walks back to its stay spot.
--   * the decision and the damage happen here (server / SP); in MP the
--     players near the zombie get "PetBite" and do the same to their copy
--     (LWS_Client), the same way TWA's gem hits are shared.
--   Switch: LifeWithStyle.DogFight (on). No attack animation: Companion Dogs'
--   attack nodes were not brought in (CREDITS_PETS.txt) -- the dog runs up,
--   barks and bites standing.
A.FIGHT_SCAN_MS = 500
A.CHASE_PATH_MS = 1000
A.BITE_MS = 1500
A.BITE_REACH = 1.4
A.LEASH = 4
A.GIVE_UP_MS = 12000
A.STAGGER_CHANCE = 25
A.BARK_EVERY = 3
A.SEND_RADIUS = 60

function A.fightOn() return A.on() and sv("DogFight", true) ~= false end

-- the pet's food 0..1 (1 when hunger is off in the sandbox)
function A.foodOf(key, rec)
    if sv("PetHunger", true) == false then return 1 end
    local o = LWS.Server and LWS.Server.owner and LWS.Server.owner(key, false)
    local d = o and o.pets and o.pets[rec.uid]
    return math.max(0, math.min(1, tonumber(d and d.hunger) or 1))
end
-- 1.5.15 (owner 2026-12-17: "dog damage and speed by food: 1, 50, 80
-- percent"): bite strength share and seconds between bites by food
A.FOOD_TIERS = { { 0.8, 1.0, 1500 }, { 0.5, 0.75, 2000 }, { 0.0, 0.5, 3000 } }
function A.biteTier(food)
    for _, t in ipairs(A.FOOD_TIERS) do
        if food >= t[1] then return t[2], t[3] end
    end
    return 0.5, 3000
end
function A.fightRange() return math.max(1, tonumber(sv("DogFightRange", 6)) or 6) end
function A.biteDamage()
    local v = tonumber(sv("DogBiteDamage", 0.25)) or 0.25
    if v ~= v or v < 0 then v = 0 end
    return math.min(v, 5)
end

-- the nearest living zombie within `range` of (x, y) on floor z
local function nearestZombie(x, y, z, range)
    local cell = getCell and getCell()
    local list = cell and cell.getZombieList and cell:getZombieList()
    if not list then return nil end
    local best, bd = nil, range * range
    for i = 0, list:size() - 1 do
        local zed = list:get(i)
        if zed and not zed:isDead() and math.floor(zed:getZ()) == z then
            local dx, dy = zed:getX() - x, zed:getY() - y
            local d2 = dx * dx + dy * dy
            if d2 <= bd then best, bd = zed, d2 end
        end
    end
    return best
end

local function sendNear(zed, args)
    if not (isServer and isServer()) or not sendServerCommand then return 0 end
    local list = getOnlinePlayers and getOnlinePlayers()
    if not list then return 0 end
    local zx, zy = zed:getX(), zed:getY()
    local n = 0
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        local ok, near = pcall(function()
            local dx, dy = p:getX() - zx, p:getY() - zy
            return dx * dx + dy * dy <= A.SEND_RADIUS * A.SEND_RADIUS
        end)
        if ok and near then
            pcall(sendServerCommand, p, LWS.NET, "PetBite", args)
            n = n + 1
        end
    end
    return n
end

-- one bite on this machine's copy of the zombie -> killed?
function A.biteApply(zed, dmg, kill, stagger, by)
    if not zed or zed:isDead() then return false end
    if by then pcall(function() zed:setAttackedBy(by) end) end
    if kill then
        local ok = pcall(function() if by then zed:Kill(by) else zed:Kill(nil) end end)
        if not ok then pcall(function() zed:setHealth(0) end) end
        return true
    end
    if dmg > 0 then pcall(function() zed:applyDamage(dmg) end) end
    if stagger then pcall(function() zed:setStaggerBack(true) end) end
    return false
end

-- end the fight: the dog goes back to what it was doing
function A.fightEnd(rec, owner, d, why)
    local F = rec.fight
    if not F then return end
    rec.fight = nil
    local P = LWS.Pets
    log("%s: %s stops fighting (%s) -- %d s, %d bite(s), %d kill(s)", LWS.name(owner), tostring(rec.piece), why,
        math.floor((now() - F.since) / 1000), F.bites, F.kills)
    if P then
        if d and d.mode == "stay" and rec.stayX then
            rec.returning = now()
            pcall(P.pathToXY, rec, math.floor(rec.stayX), math.floor(rec.stayY), math.floor(rec.animal:getZ()))
        else
            pcall(P.startFollow, rec)
        end
    end
end

-- called from LWS_Pets P.step before the fear: true = this tick is the fight's
function A.fightTick(key, rec, owner, d, dd)
    if (rec.kind or "dog") ~= "dog" then return false end
    local P = LWS.Pets
    if not P or not A.fightOn() then
        if rec.fight then A.fightEnd(rec, owner, d, "fighting is off") end
        return false
    end
    local t = now()
    local animal = rec.animal
    local starving = P.sv and P.sv("PetHunger") and (tonumber(d.hunger) or 1) <= 0
    if starving or riding(owner) then
        if rec.fight then A.fightEnd(rec, owner, d, starving and "starving" or "its owner rides") end
        if starving then LWS.logOnce("dogstarvefight:" .. tostring(rec.uid), "PetAbility", "%s: %s is starving -- it does not fight until fed", LWS.name(owner), tostring(rec.piece)) end
        return false
    end
    local F = rec.fight
    local range = A.fightRange()
    -- look for a zombie (twice a second)
    if not F or not F.zed or F.zed:isDead() then
        if F and F.zed and F.zed:isDead() then F.zed = nil end
        if rec.fightScanAt and t - rec.fightScanAt < A.FIGHT_SCAN_MS then return F ~= nil end
        rec.fightScanAt = t
        local cx, cy = owner:getX(), owner:getY()
        if d.mode == "stay" then cx, cy = animal:getX(), animal:getY() end
        local zed = nearestZombie(cx, cy, math.floor(animal:getZ()), range)
        if not zed or math.floor(owner:getZ()) ~= math.floor(animal:getZ()) then
            if F then A.fightEnd(rec, owner, d, "no zombie left near") end
            return false
        end
        if not F then
            F = { since = t, bites = 0, kills = 0 }
            rec.fight = F
            rec.afraid = nil
            rec.following = false
            log("%s: %s goes for a zombie %.1f tiles away (range %d from %s)", LWS.name(owner), tostring(rec.piece),
                math.sqrt((zed:getX() - animal:getX()) ^ 2 + (zed:getY() - animal:getY()) ^ 2), range, d.mode == "stay" and "itself" or "its owner")
            pcall(P.voice, rec, "speak")
        end
        F.zed, F.zedAt, F.pathAt, F.biteAt = zed, t, 0, F.biteAt or 0
    end
    local zed = F.zed
    -- the target got away from the owner, or it can not be reached
    local ox, oy = owner:getX(), owner:getY()
    if d.mode == "stay" and rec.stayX then ox, oy = rec.stayX, rec.stayY end
    local fx, fy = zed:getX() - ox, zed:getY() - oy
    if fx * fx + fy * fy > (range + A.LEASH) ^ 2 then
        log("%s: %s lets the zombie go -- it is more than %d tiles away", LWS.name(owner), tostring(rec.piece), range + A.LEASH)
        F.zed = nil
        return true
    end
    local dx, dy = zed:getX() - animal:getX(), zed:getY() - animal:getY()
    local dz = math.sqrt(dx * dx + dy * dy)
    if dz > A.BITE_REACH then
        if t - F.zedAt > A.GIVE_UP_MS then
            log("%s: %s could not reach the zombie in %d s -- gives up on it", LWS.name(owner), tostring(rec.piece), math.floor(A.GIVE_UP_MS / 1000))
            F.zed = nil
            A.fightEnd(rec, owner, d, "could not reach")
            rec.fightScanAt = t + 3000   -- a short rest before it looks again
            return false
        end
        if t - F.pathAt >= A.CHASE_PATH_MS then
            F.pathAt = t
            pcall(function()
                animal:setVariable("animalRunning", true)
                animal:setVariable("animalSpeed", LWS.PET_RUN_SPEED)
            end)
            rec.run = true
            pcall(P.animTick, rec, true)
            pcall(P.pathToXY, rec, math.floor(zed:getX()), math.floor(zed:getY()), math.floor(zed:getZ()))
        end
        return true
    end
    -- in reach: bite
    F.zedAt = t
    local food = (P.sv and P.sv("PetHunger")) and math.max(0, math.min(1, tonumber(d.hunger) or 1)) or 1
    local share, gap = A.biteTier(food)
    if F.tierLogged ~= share then
        F.tierLogged = share
        log("%s: %s fights at food %.0f%% -- bite x%.2f every %.1f s", LWS.name(owner), tostring(rec.piece), food * 100, share, gap / 1000)
    end
    if t - F.biteAt < gap then return true end
    F.biteAt = t
    pcall(P.stop, rec)
    pcall(function() animal:faceThisObject(zed) end)
    local dmg = A.biteDamage() * share
    local h = tonumber(zed:getHealth()) or 1
    local kill = h - dmg <= 0
    local stagger = not kill and ZombRand and ZombRand(100) < A.STAGGER_CHANCE
    A.biteApply(zed, dmg, kill, stagger, owner)
    F.bites = F.bites + 1
    local S = A.state[key] or {}
    A.state[key] = S
    S.bites = (S.bites or 0) + 1
    if F.bites % A.BARK_EVERY == 1 or kill then pcall(P.voice, rec, "speak") end
    local idOk, zid = pcall(function() return zed:getOnlineID() end)
    local oid = owner.getOnlineID and owner:getOnlineID() or nil
    local sent = sendNear(zed, { id = idOk and zid or -1, x = zed:getX(), y = zed:getY(), d = dmg, kill = kill, st = stagger == true, by = oid })
    if kill then
        F.kills = F.kills + 1
        S.kills = (S.kills or 0) + 1
        F.zed = nil
        log("%s: %s killed a zombie (bite %d of this fight, health %.2f)%s", LWS.name(owner), tostring(rec.piece), F.bites, h,
            (isServer and isServer()) and string.format(", sent to %d player(s)", sent) or "")
    else
        LWS.logOnce("dogbite:" .. key, "PetAbility", "%s: %s bites a zombie: %.2f of %.2f health%s%s (later bites only in the summary)", LWS.name(owner),
            tostring(rec.piece), dmg, h, stagger and ", it staggers" or "", (isServer and isServer()) and string.format(", sent to %d player(s)", sent) or "")
    end
    return true
end

local nextAt, nextSummary = 0, 0
function A.tick()
    if isClient and isClient() then return end
    local t = now()
    if t < nextAt then return end
    nextAt = t + A.ABILITY_MS
    if not A.on() or not LWS.Pets or not LWS.Pets.active then return end
    for key, rec in pairs(LWS.Pets.active) do
        local kind = rec.kind or "dog"
        if (kind == "dog" or kind == "cat") and not rec.afraid then
            local owner = LWS.Server and LWS.Server.onlineByKey and LWS.Server.onlineByKey(key) or nil
            -- 1.5.15 (owner 2026-12-17: "dogs and cats do nothing at food 0")
            local food = A.foodOf(key, rec)
            if owner and food <= 0 then
                LWS.logOnce("abilstarve:" .. tostring(key) .. ":" .. tostring(rec.uid), "PetAbility", "%s: %s has no food -- its abilities are off until it is fed (logged once)", tostring(key), tostring(rec.piece))
            elseif owner and not (owner.isDead and owner:isDead()) and not riding(owner) then
                local dist, dz = petDist(rec, owner)
                if dz == 0 and dist <= A.HUNT_NEAR then
                    local S = A.state[key] or {}
                    A.state[key] = S
                    local ok, err = pcall(kind == "dog" and A.dog or A.cat, key, rec, owner, S, dist)
                    if not ok then LWS.logOnce("abil:" .. kind, "PetAbility", "%s ability FAILED: %s", kind, tostring(err)) end
                end
            end
        end
    end
    -- what the abilities did, every 10 real minutes (only when something happened)
    if t >= nextSummary then
        nextSummary = t + 600000
        for key, S in pairs(A.state) do
            if (S.panic or 0) + (S.stress or 0) + (S.mood or 0) + (S.gifts or 0) + (S.bites or 0) > 0 then
                log("%s: last 10 min -- panic -%.0f, stress -%.2f, mood / boredom -%.0f, catches %d, bites %d, kills %d", tostring(key),
                    S.panic or 0, S.stress or 0, S.mood or 0, S.gifts or 0, S.bites or 0, S.kills or 0)
                S.panic, S.stress, S.mood, S.gifts, S.bites, S.kills = 0, 0, 0, 0, 0, 0
            end
        end
    end
end

if not A.registered and Events and Events.OnTick then
    A.registered = true
    Events.OnTick.Add(function()
        local ok, err = pcall(A.tick)
        if not ok then LWS.logOnce("abiltick", "PetAbility", "pet abilities FAILED: %s", tostring(err)) end
    end)
    log("dog and cat abilities ready (warning bark %d tiles, cat catch every %d game h, dogs fight: %s, %d tiles, bite %.2f)", A.alertRange(), A.huntHours(),
        tostring(A.fightOn()), A.fightRange(), A.biteDamage())
end

return A
