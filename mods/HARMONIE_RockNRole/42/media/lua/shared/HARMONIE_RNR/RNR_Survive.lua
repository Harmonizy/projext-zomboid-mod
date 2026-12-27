--============================================================================
-- HARMONIE - ROCK N ROLE 1.18.0: the ultimates that get you out alive (shared)
--
-- An ultimate is for right now, out there: fight, get away, hold on, or help
-- the ones with you. 26 of the 38 are here; the other twelve were that already.
--
-- What they are made of (all of it decided by the world side):
--   FX.zeds       hurt, knock down, push back or lose a zombie
--   V.lose        zombies farther than n tiles lose somebody. The game lets
--                 them look for a new target by themselves, so while it runs
--                 it is said again every second
--   d.aura        tiles: who comes in is told, who goes out as well
--   V.cover(q, ability)  the one whose running ultimate reaches q
-- No health is ever given back. The numbers are in K.Survive (RNR_Tune.lua).
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Cast"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
K.Survive = K.Survive or {}
local V = K.Survive
local function LOG(fmt, ...) K.log("Survive", fmt, ...) end
local function srv() return isServer ~= nil and isServer() == true end

-- damage: a zombie of the game has about 1.5 to 2.2 health
V.AXE = { range = 2, save = 0.50 }
V.BOARD = { range = 5, each = 2, most = 6 }
V.HUNT = { dmg = 1.00 }
V.TRAIL = { range = 20, near = 3, save = 0.50, speed = 0.20 }
V.SNARE = { range = 5, gap = 3000 }
V.HIDE = { range = 2, many = 3 }
V.CLEAVER = { dmg = 0.80, give = 0.10 }
V.HERD = { range = 2, speed = 0.20 }
V.RATION = { range = 8, food = 40, give = 0.30 }
V.BROTH = { range = 8, sleep = 20, give = 0.01 }
V.HARPOON = { range = 8, hurt = 1.5, wide = 0.8 }
V.FIX = { give = 0.50 }
V.FLINT = { range = 6, many = 8, down = 50, hurt = 0.6 }
V.SALTS = { range = 8, pain = 50, give = 0.40 }
V.RAZOR = { many = 4 }
V.DRIVE = { range = 8, dmg = 0.40 }
V.IRON = { range = 2, save = 0.60 }
V.CAR = { power = 0.50, engine = 40 }
V.SHOCK = { range = 6, hurt = 0.7 }
V.FLASH = { range = 10, near = 3 }
V.SMOKE = { range = 5, near = 2 }
V.FIRE = { range = 8, near = 4 }
V.SLAM = { range = 4, hurt = 0.8 }
V.SWEEP = { range = 3, many = 6 }
V.CALM = { range = 10, save = 0.40 }
V.SONG = { range = 12, give = 0.02, dmg = 0.20 }

-- ------------------------------------------------------------------ small tools
-- zombies around a place, not around somebody
local function placeOf(at) return { getX = function() return at[1] end, getY = function() return at[2] end, getZ = function() return at[3] end } end
function V.zombiesAt(at, range) return FX.zombies(placeOf(at), range) end
-- fn(row) -> what to do to it (or nil); many = at most so many -> how many
local function strike(p, list, many, fn)
    local out = {}
    for _, q in ipairs(list) do
        if #out >= (many or 60) then break end
        local x = fn(q)
        if x then x.z = q.z; out[#out + 1] = x end
    end
    if #out > 0 then FX.zeds(p, out) end
    return #out
end
V.strike = strike
-- those after q that are farther than near lose q (hard = whoever they are after)
function V.lose(q, range, near, back)
    return strike(q, FX.zombies(q, range), nil, function(x)
        if x.d > near and (back or FX.hunts(x.z, q)) then return { forget = true, back = back } end
    end)
end
function V.cover(q, abId)
    for _, p in ipairs(S.players()) do
        local o = FX.running(p, abId)
        local d = FX.DEF[abId]
        if o and d.aura and not call(p, "isDead") and FX.inside(p, o, q, d.aura(p, o)) then return p end
    end
    return nil
end
local function def(name, cast, d)
    FX.CAST[name] = cast
    FX.def(name, d)
end
local function on(abId, more)
    return function(p)
        FX.start(p, abId, more and more(p) or nil)
        return true, "IGUI_RNR_Msg_svOn", tostring(FX.DEF[abId].dur)
    end
end
local function here(p) local x, y, z = FX.pos(p); return { at = { x, y, z } } end
local function need(ic, key, test) return { ic, key, test } end
local HAND = function(p) return call(p, "getPrimaryHandItem") end
local AXE = need("ic_axe", "axe", function(p) return FX.holds(p, "AXE") end)
local ARMED = need("ic_sword", "armed", function(p) local w = HAND(p); return w ~= nil and instanceof(w, "HandWeapon") end)
local MELEE = need("ic_sword", "melee", function(p) return M.held(p) ~= nil end)
local SPEAR = need("ic_lance", "spear", function(p) return FX.holds(p, "SPEAR") end)
local function blade(w) return FX.weaponIs(w, "LONG_BLADE") or FX.weaponIs(w, "SMALL_BLADE") end
local BLADE = need("ic_sword", "blade", function(p) return blade(HAND(p)) end)
local function melee(w) return w ~= nil and instanceof(w, "HandWeapon") and call(w, "isRanged") ~= true end
local function hitting(c, p, abId) return not c.shove and FX.running(p, abId) or nil end

-- ------------------------------------------------------------------ to fight your way out
local FELL = "lumberjack.felling_swing"
def(FELL, { go = "RNR_Power", things = { AXE } }, { cd = 600, dur = 15, use = on(FELL) })
FX.onHit(FELL, function(p, e, z, w, c)
    if not hitting(c, p, FELL) or not FX.weaponIs(w, "AXE") then return end
    c.down = 100
    local line = {}
    for _, q in ipairs(FX.zombies(p, V.AXE.range)) do if q.z ~= z and q.front > 0 then line[#line + 1] = q.z end end
    if #line > 0 then c.line = line end
end)
FX.saver(FELL, function(p) return FX.running(p, FELL) and FX.holds(p, "AXE") and V.AXE.save or 0 end)

local HUNT = "hunter.predator_instinct"
def(HUNT, { go = "RNR_Power", things = { ARMED } }, { cd = 600, dur = 20, use = on(HUNT) })
FX.onHit(HUNT, function(p, e, z, w, c) if hitting(c, p, HUNT) then c.add, c.down = c.add + V.HUNT.dmg, 100 end end)

local CLEAVER = "livestock_producer.cleaver_frenzy"
def(CLEAVER, { go = "RNR_Power", things = { MELEE } }, { cd = 600, dur = 15, use = on(CLEAVER) })
FX.onHit(CLEAVER, function(p, e, z, w, c) if hitting(c, p, CLEAVER) and melee(w) then c.add = c.add + V.CLEAVER.dmg end end)
FX.onKill(CLEAVER, function(p, e, z, w) if FX.running(p, CLEAVER) and melee(w) then FX.stats(p, { ENDURANCE = V.CLEAVER.give }) end end)

local RAZOR = "bladesmith.razor_edge"
def(RAZOR, { go = "RNR_Draw", things = { BLADE } }, { cd = 600, dur = 60, use = on(RAZOR, function(p) FX.num(p, RAZOR, V.RAZOR.many); return { n = V.RAZOR.many } end), done = function(p) FX.num(p, RAZOR, 0) end })
FX.onHit(RAZOR, function(p, e, z, w, c)
    local o = hitting(c, p, RAZOR)
    if not o or (o.n or 0) <= 0 or not blade(w) then return end
    c.kill = true
    o.n = o.n - 1
    FX.num(p, RAZOR, o.n)
    if o.n <= 0 then FX.stop(p, RAZOR); FX.pushTimes(p, e) end
end)

local HARPOON = "spearfisher.harpoon"
def(HARPOON, { go = "RNR_Whoosh", things = { SPEAR } }, { cd = 300, use = function(p)
    local n = strike(p, FX.zombies(p, V.HARPOON.range), nil, function(q)
        if q.front > 0 and q.d * math.sqrt(math.max(0, 1 - q.front * q.front)) <= V.HARPOON.wide then return { d = V.HARPOON.hurt, down = true } end
    end)
    if n == 0 then return false, "IGUI_RNR_Why_svNoneAhead" end
    return true, "IGUI_RNR_Msg_svHit", tostring(n)
end })

local FLINT = "stone_knapper.flint_shower"
def(FLINT, { go = "RNR_Whoosh" }, { cd = 300, use = function(p)
    local n = strike(p, FX.zombies(p, V.FLINT.range), V.FLINT.many, function(q)
        if q.front > 0.3 then return { d = V.FLINT.hurt, down = FX.rand(100) < V.FLINT.down or nil, back = true } end
    end)
    if n == 0 then return false, "IGUI_RNR_Why_svNoneAhead" end
    return true, "IGUI_RNR_Msg_svHit", tostring(n)
end })

-- everything around at once
local function burst(name, cd, go, q)
    def(name, { go = go }, { cd = cd, use = function(p)
        local n = strike(p, FX.zombies(p, q.range), nil, function() return { d = q.hurt, down = true } end)
        if n == 0 then return false, "IGUI_RNR_Why_svNone" end
        return true, "IGUI_RNR_Msg_svHit", tostring(n)
    end })
    FX.ring(name, function() return q.range end)
end
burst("auto_electrician.shock_wave", 600, "RNR_Shock", V.SHOCK)
burst("demolition_worker.ground_slam", 450, "RNR_Slam", V.SLAM)

local IRON = "metalsmith.iron_body"
def(IRON, { go = "RNR_Power" }, { cd = 600, dur = 20, use = on(IRON) })
FX.onShove(IRON, function(p, e, mem, z)
    if not FX.running(p, IRON) then return 0 end
    if K.nowMs() - (mem.ironAt or 0) > 400 then
        mem.ironAt = K.nowMs()
        strike(p, FX.zombies(p, V.IRON.range), nil, function(q) if q.z ~= z and q.front > 0 then return { down = true } end end)
    end
    return 100
end)
FX.saver(IRON, function(p) return FX.running(p, IRON) and V.IRON.save or 0 end)

local DRIVE = "weaponsmith.overdrive"
def(DRIVE, { go = "RNR_Power", emote = "shout" }, { cd = 900, dur = 20, use = on(DRIVE), aura = function() return V.DRIVE.range end })
FX.ring(DRIVE, function() return V.DRIVE.range end)
local SONG = "artist.anthem"
def(SONG, { go = "RNR_Anthem", emote = "clap" }, { cd = 1200, dur = 45, use = on(SONG), aura = function() return V.SONG.range end,
    tick = function(p, e, o) for _, q in ipairs(FX.around(p, o, V.SONG.range)) do FX.stats(q, { ENDURANCE = V.SONG.give }) end end })
FX.ring(SONG, function() return V.SONG.range end)
-- whoever swings the weapon, as long as the one who called it is near
FX.GUEST_HITS[#FX.GUEST_HITS + 1] = function(p, z, w, c)
    if c.shove then return end
    if V.cover(p, DRIVE) then c.ult, c.stagger = (c.ult or 0) + V.DRIVE.dmg, 100; K.tally(DRIVE, "hit") end
    if V.cover(p, SONG) then c.ult = (c.ult or 0) + V.SONG.dmg; K.tally(SONG, "hit") end
end

-- ------------------------------------------------------------------ to hold them off
local HIDE = "leatherworker.thick_hide"
def(HIDE, { go = "RNR_Guard" }, { cd = 450, dur = 20, use = on(HIDE), tick = function(p)
    strike(p, FX.zombies(p, V.HIDE.range), V.HIDE.many, function() return { back = true } end)
end })
FX.ring(HIDE, function() return V.HIDE.range end)

local BROOM = "housekeeper.clean_sweep"
def(BROOM, { go = "RNR_Whoosh" }, { cd = 450, dur = 10, use = on(BROOM), tick = function(p)
    strike(p, FX.zombies(p, V.SWEEP.range), V.SWEEP.many, function(q) if q.front > 0 then return { back = true } end end)
end })
FX.ring(BROOM, function() return V.SWEEP.range end)

local SNARE = "trapmaker.snare_field"
def(SNARE, { sec = 1.5, anim = "Forage", go = "RNR_Guard" }, { cd = 600, dur = 45, tick = function(p, e, o)
    local now = K.nowMs()
    strike(p, V.zombiesAt(o.at, V.SNARE.range), nil, function(q)
        if now - (o.hit[q.z] or 0) < V.SNARE.gap or call(q.z, "isOnFloor") == true then return nil end
        o.hit[q.z] = now
        K.tally(SNARE, "hit")
        return { down = true }
    end)
end, use = on(SNARE, function(p) local o = here(p); o.hit = {}; return o end) })
FX.ring(SNARE, function() return V.SNARE.range end, true)

local BOARD = "furniture_maker.barricade_rush"
local PLANK = N.set({ "Plank" })
-- a closed door or a window that takes one more plank -> its barricade or true
function V.boardable(o)
    if not instanceof(o, "BarricadeAble") then return nil end
    local thump = instanceof(o, "IsoThumpable")
    if thump and call(o, "getCanBarricade") ~= true and call(o, "isDoor") ~= true then return nil end
    if not thump and call(o, "isBarricadeAllowed") ~= true then return nil end
    if (instanceof(o, "IsoDoor") or (thump and call(o, "isDoor") == true)) and call(o, "IsOpen") == true then return nil end
    return true
end
function V.openings(p, range)
    local out = {}
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for i = x - range, x + range do
        for j = y - range, y + range do
            local d = (i - x) ^ 2 + (j - y) ^ 2
            local sq = d <= range * range and M.square(i, j, z) or nil
            local list = sq and M.allowed(p, sq) and call(sq, "getObjects") or nil
            for k = 0, (tonumber(call(list, "size")) or 0) - 1 do
                local o = list:get(k)
                if V.boardable(o) then out[#out + 1] = { o = o, d = d } end
            end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end
def(BOARD, { sec = 1.5, anim = "@Build", go = "RNR_Hammer" }, { cd = 900,
    lack = N.lacks({ needs = { { types = PLANK, n = 1, ic = "ic_log", key = "IGUI_RNR_Need_plank" } } }),
    use = function(p)
        if not IsoBarricade or not IsoBarricade.AddBarricadeToObject then return false, "IGUI_RNR_Why_svNoDoor" end
        local wood = N.find(p, PLANK)
        local list = V.openings(p, V.BOARD.range)
        local used, places = 0, 0
        for _, q in ipairs(list) do
            local mine = 0
            while mine < V.BOARD.each and used < V.BOARD.most and wood[used + 1] do
                local ok, b = pcall(IsoBarricade.AddBarricadeToObject, q.o, p)
                if not ok or not b or call(b, "canAddPlank") ~= true then break end
                local plank = wood[used + 1]
                call(b, "addPlank", p, plank)
                N.remove(p, plank)
                used, mine = used + 1, mine + 1
                if call(b, "getNumPlanks") == 1 then call(b, "transmitCompleteItemToClients")
                elseif srv() and IsoObjectChange then call(b, "sendObjectChange", IsoObjectChange.STATE) end
            end
            if mine > 0 then places = places + 1 end
        end
        if used == 0 then return false, "IGUI_RNR_Why_svNoDoor" end
        LOG("%s boarded up %d place(s) with %d plank(s)", K.nameOf(p), places, used)
        return true, "IGUI_RNR_Msg_svBoard", tostring(places), tostring(used)
    end })
FX.ring(BOARD, function() return V.BOARD.range end)

local FIRE = "kiln_builder.firebreak"
function V.unburn(q)
    if call(q, "isOnFire") ~= true then return end
    call(q, "StopBurning")
    if srv() and stopFire then pcall(stopFire, q) end
end
def(FIRE, { go = "RNR_Slam" }, { cd = 600, dur = 30, aura = function() return V.FIRE.range end,
    tick = function(p, e, o) for _, q in ipairs(FX.around(p, o, V.FIRE.range)) do V.unburn(q) end end,
    use = function(p)
        local o = FX.start(p, FIRE)
        local x, y, z = FX.pos(p)
        x, y = math.floor(x), math.floor(y)
        local r, n = V.FIRE.range, 0
        for i = x - r, x + r do for j = y - r, y + r do
            local sq = (i - x) ^ 2 + (j - y) ^ 2 <= r * r and M.square(i, j, z) or nil
            if sq and call(sq, "haveFire") == true then
                call(sq, "stopFire")
                if srv() and stopFire then pcall(stopFire, sq) end
                n = n + 1
            end
        end end
        for _, q in ipairs(FX.around(p, o, r)) do V.unburn(q) end
        strike(p, FX.zombies(p, V.FIRE.near), nil, function() return { down = true } end)
        return true, "IGUI_RNR_Msg_svFire", tostring(n)
    end })
FX.ring(FIRE, function() return V.FIRE.range end)

-- ------------------------------------------------------------------ to get away
local TRAIL = "tracker.lost_trail"
def(TRAIL, { go = "RNR_Quiet" }, { cd = 600, dur = 15, tick = function(p) V.lose(p, V.TRAIL.range, V.TRAIL.near) end,
    use = function(p) FX.start(p, TRAIL); return true, "IGUI_RNR_Msg_svLost", tostring(V.lose(p, V.TRAIL.range, V.TRAIL.near)) end })
FX.saver(TRAIL, function(p) return FX.running(p, TRAIL) and FX.fast(p) and V.TRAIL.save or 0 end)
FX.MOVE[TRAIL] = function(p) return K.runs(p, TRAIL) and V.TRAIL.speed or 0 end
FX.ring(TRAIL, function() return V.TRAIL.range end)

local HERD = "rancher.stampede"
local function trample(p) return strike(p, FX.zombies(p, V.HERD.range), nil, function(q) if q.front > 0 then return { down = true } end end) end
def(HERD, { go = "RNR_Herd" }, { cd = 450, dur = 8, tick = trample, use = function(p) FX.start(p, HERD); trample(p); return true, "IGUI_RNR_Msg_svOn", "8" end })
FX.saver(HERD, function(p) return FX.running(p, HERD) and FX.fast(p) and 1 or 0 end)
FX.MOVE[HERD] = function(p) return K.runs(p, HERD) and V.HERD.speed or 0 end
FX.ring(HERD, function() return V.HERD.range end)

local FLASH = "lighting_artisan.blinding_flash"
def(FLASH, { go = "RNR_Flash" }, { cd = 450, dur = 8, tick = function(p) V.lose(p, V.FLASH.range, V.FLASH.near) end,
    use = function(p)
        FX.start(p, FLASH)
        return true, "IGUI_RNR_Msg_svLost", tostring(V.lose(p, V.FLASH.range, 0, true))
    end })
FX.ring(FLASH, function() return V.FLASH.range end)

local SMOKE = "vessel_artisan.smoke_pot"
local function fog(p, e, o) for _, q in ipairs(FX.around(p, o, V.SMOKE.range)) do V.lose(q, 20, V.SMOKE.near) end end
def(SMOKE, { go = "RNR_Smoke" }, { cd = 600, dur = 20, tick = fog, aura = function() return V.SMOKE.range end,
    use = function(p, e) fog(p, e, FX.start(p, SMOKE, here(p))); return true, "IGUI_RNR_Msg_svOn", "20" end })
FX.ring(SMOKE, function() return V.SMOKE.range end, true)

local CAR = "bodywork_mechanic.getaway"
def(CAR, { go = "RNR_Go" }, { cd = 1200,
    lack = N.lacks(nil, { need("ic_car", "car", function(p) return call(p, "getVehicle") ~= nil or M.vehicle(p) ~= nil end) }),
    use = function(p)
        local v = call(p, "getVehicle") or M.vehicle(p)
        if not v then return false, "IGUI_RNR_Why_noCar" end
        if not v.cheatHotwire then return false, "IGUI_RNR_Why_noCar" end
        call(v, "cheatHotwire", true, false)
        local cell = call(call(v, "getBattery"), "getInventoryItem")
        local power = cell and M.charge(cell) or 0
        if cell and power < V.CAR.power then
            call(cell, "setUsedDelta", V.CAR.power)
            call(v, "transmitPartUsedDelta", call(v, "getBattery"))
        end
        local tyres = 0
        for _, part in ipairs(M.parts(v)) do
            local id = tostring(call(part, "getId"))
            if id == "Engine" and (tonumber(call(part, "getCondition")) or 0) < V.CAR.engine then
                call(part, "setCondition", V.CAR.engine)
                call(v, "transmitPartCondition", part)
            elseif id:sub(1, 4) == "Tire" and call(part, "getInventoryItem") then
                local max, have = tonumber(call(part, "getContainerCapacity")) or 0, tonumber(call(part, "getContainerContentAmount")) or 0
                if max > 0 and have < max then
                    call(part, "setContainerContentAmount", max, true, true)
                    if call(part, "getWheelIndex") then call(v, "setTireInflation", call(part, "getWheelIndex"), 1) end
                    call(v, "transmitPartModData", part)
                    tyres = tyres + 1
                end
            end
        end
        call(v, "updatePartStats")
        LOG("%s readied a car: battery %.0f percent before (%s), %d tyre(s) pumped", K.nameOf(p), power * 100, cell and "there" or "none", tyres)
        if not cell then return true, "IGUI_RNR_Msg_svCarNoCell" end
        return true, "IGUI_RNR_Msg_svCar"
    end })

-- ------------------------------------------------------------------ to hold on, together
-- at once for everybody near; the others are told
local function giveAll(name, cd, go, range, give)
    def(name, { sec = 1, go = go, emote = "comehere" }, { cd = cd, use = function(p)
        local list = FX.around(p, nil, range())
        for _, q in ipairs(list) do
            FX.stats(q, give())
            FX.receive(q, name, p)
        end
        return true, "IGUI_RNR_Msg_svNear", tostring(#list)
    end })
    FX.ring(name, range)
end
giveAll("garden_chef.field_ration", 1200, "RNR_Feast", function() return V.RATION.range end, function() return { HUNGER = -V.RATION.food / 100, THIRST = -V.RATION.food / 100, ENDURANCE = V.RATION.give } end)
giveAll("traditional_healer.smelling_salts", 900, "RNR_Breath", function() return V.SALTS.range end, function() return { PANIC = -100, PAIN = -V.SALTS.pain, ENDURANCE = V.SALTS.give } end)

local BROTH = "seafood_chef.hot_broth"
def(BROTH, { sec = 1, go = "RNR_Feast", emote = "comehere" }, { cd = 1200, dur = 60, aura = function() return V.BROTH.range end,
    tick = function(p, e, o) for _, q in ipairs(FX.around(p, o, V.BROTH.range)) do FX.stats(q, { ENDURANCE = V.BROTH.give }) end end,
    use = function(p)
        local list = FX.around(p, FX.start(p, BROTH), V.BROTH.range)
        for _, q in ipairs(list) do FX.stats(q, { FATIGUE = -V.BROTH.sleep / 100 }) end
        return true, "IGUI_RNR_Msg_svNear", tostring(#list)
    end })
FX.ring(BROTH, function() return V.BROTH.range end)

local CALM = "therapist.calm_storm"
local function hush(p, e, o) for _, q in ipairs(FX.around(p, o, V.CALM.range)) do FX.stats(q, { PANIC = -100, STRESS = -1 }) end end
def(CALM, { go = "RNR_Calm" }, { cd = 1200, dur = 45, tick = hush, aura = function() return V.CALM.range end,
    use = function(p, e) local o = FX.start(p, CALM); hush(p, e, o); return true, "IGUI_RNR_Msg_svNear", tostring(#FX.around(p, o, V.CALM.range)) end })
FX.ring(CALM, function() return V.CALM.range end)
FX.saver(CALM, function(p) return FX.running(p, CALM) and V.CALM.save or 0 end)
local before = FX.guestSaver
FX.guestSaver = function(p, mem)
    local s = before and before(p, mem) or 0
    -- the one who called it has it from his own ability
    if not FX.running(p, CALM) and V.cover(p, CALM) then s = s + V.CALM.save; K.tally(CALM, "hit") end
    return s
end

local FIX = "toolmaker.quick_fix"
function V.broken(p)
    local w = HAND(p)
    local c, max = tonumber(call(w, "getCondition")), tonumber(call(w, "getConditionMax"))
    if not c or not max or max <= 0 then return nil end
    return w, c, max, call(w, "isJammed") == true
end
def(FIX, { sec = 1.5, anim = "Craft", go = "RNR_Good" }, { cd = 600,
    lack = N.lacks(nil, { need("ic_tool", "handItem", function(p) return V.broken(p) ~= nil end) }),
    use = function(p)
        local w, c, max, jam = V.broken(p)
        if not w then return false, "IGUI_RNR_Why_svNoItem" end
        if c >= max and not jam then return false, "IGUI_RNR_Why_whole" end
        local to = math.min(max, c + math.max(1, math.floor(max * V.FIX.give + 0.5)))
        call(w, "setCondition", to)
        if call(w, "hasHeadCondition") == true then
            local hm = tonumber(call(w, "getHeadConditionMax")) or 0
            local h = tonumber(call(w, "getHeadCondition")) or hm
            if hm > 0 then call(w, "setHeadCondition", math.min(hm, h + math.floor(hm * V.FIX.give + 0.5))) end
        end
        if jam then call(w, "setJammed", false) end
        N.sync(p, w)
        LOG("%s fixed %s: %.0f -> %.0f of %.0f%s", K.nameOf(p), N.name(w), c, to, max, jam and ", unjammed" or "")
        return true, "IGUI_RNR_Msg_svFix", string.format("%.0f", c), string.format("%.0f", to)
    end })

FX.castLacks()
V.IDS = { FELL, BOARD, HUNT, TRAIL, SNARE, HIDE, CLEAVER, HERD, "garden_chef.field_ration", BROTH, HARPOON, FIX, FLINT, "traditional_healer.smelling_salts", RAZOR, DRIVE, IRON, CAR,
    "auto_electrician.shock_wave", FLASH, SMOKE, FIRE, "demolition_worker.ground_slam", BROOM, CALM, SONG }
LOG("%d ultimates to survive with", #V.IDS)

return V
