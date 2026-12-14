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
    -- warning bark
    local range = A.alertRange()
    if range > 0 then
        local n, dx, dy, d = A.zombiesAround(owner, range)
        local t = now()
        if n > 0 and ((S.zombies or 0) == 0 or t - (S.alertAt or 0) >= A.DOG_ALERT_COOLDOWN_MS) and t - (S.alertAt or 0) >= 8000 then
            S.alertAt = t
            if LWS.Pets and LWS.Pets.voice then pcall(LWS.Pets.voice, rec, "speak") end
            local dir = A.dirOf(dx, dy)
            LWS.toClient(owner, "PetAbility", { a = "alert", n = n, dir = dir, dist = math.floor(d + 0.5), piece = rec.piece })
            log("%s: %s barks -- %d zombie(s), nearest %.1f tiles %s of its owner", LWS.name(owner), tostring(rec.piece), n, d, dir)
        end
        S.zombies = n
    end
    -- brave company
    if dist <= A.DOG_NEAR then
        local got = lower(owner, "PANIC", A.DOG_PANIC)
        S.panic = (S.panic or 0) + got
    end
end

function A.cat(key, rec, owner, S, dist)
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
            if owner and not (owner.isDead and owner:isDead()) and not riding(owner) then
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
            if (S.panic or 0) + (S.stress or 0) + (S.mood or 0) + (S.gifts or 0) > 0 then
                log("%s: last 10 min -- panic -%.0f, stress -%.2f, mood / boredom -%.0f, catches %d", tostring(key),
                    S.panic or 0, S.stress or 0, S.mood or 0, S.gifts or 0)
                S.panic, S.stress, S.mood, S.gifts = 0, 0, 0, 0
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
    log("dog and cat abilities ready (warning bark %d tiles, cat catch every %d game h)", A.alertRange(), A.huntHours())
end

return A
