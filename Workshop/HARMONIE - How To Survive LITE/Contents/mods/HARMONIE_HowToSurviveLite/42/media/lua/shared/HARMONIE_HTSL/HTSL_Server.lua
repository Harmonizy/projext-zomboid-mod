--============================================================================
-- How to Survive LITE: where it is decided (shared file; works only in
-- single player and on the MP server)
--
-- The state lives here per player object and is written into the player's
-- modData every game minute (that is what the save keeps). An MP client that
-- sends its own modData over ours is put right the next minute.
--============================================================================
require "HARMONIE_HTSL/HTSL_Engine"
local H = HARMONIE_HTSL
local E, call = H.Engine, H.call
H.Server = H.Server or {}
local S = H.Server
local function LOG(fmt, ...) H.log("Server", fmt, ...) end

S.live = S.live or {}      -- [player] = { st, at, tick }
S.MAX_STEP = 1             -- hours in one step (a longer gap = lag or a load)

local function hours()
    local ok, h = pcall(function() return getGameTime():getWorldAgeHours() end)
    return ok and tonumber(h) or 0
end
local function record(p)
    local r = S.live[p]
    if not r then
        local md = p:getModData()
        r = { st = E.fix(md[H.KEY]), at = hours(), tick = 0, was = {} }
        md[H.KEY] = r.st
        S.live[p] = r
    end
    return r
end
function S.stateOf(p) return record(p).st end

-- ------------------------------------------------------------------ net
local function toClient(p, command, args)
    if isServer and isServer() then sendServerCommand(p, H.NET, command, args)
    elseif H.Client then H.Client.handle(command, args, p) end
end
function S.send(p) toClient(p, "state", { st = S.stateOf(p) }) end
local function say(p, key, a, b) toClient(p, "say", { key = key, a = a, b = b }) end

-- ------------------------------------------------------------------ stats
local function stat(p, name)
    local stats, id = call(p, "getStats"), CharacterStat and CharacterStat[name]
    if not stats or not id then H.logOnce("stat:" .. name, "Server", "CharacterStat.%s is not there", name); return nil end
    return tonumber(call(stats, "get", id))
end
local function setStat(p, name, v)
    local stats, id = call(p, "getStats"), CharacterStat and CharacterStat[name]
    if stats and id then call(stats, "set", id, v) end
end
-- the game's own cold becomes ours, so there is one moodle, not two
function S.clearVanillaCold(p)
    local bd = call(p, "getBodyDamage")
    call(bd, "setCatchACold", 0)
    call(bd, "setColdStrength", 0)
    call(bd, "setHasACold", false)
end

-- a stat as 0..1 whatever scale the game keeps it on
local function part(p, name)
    local v = stat(p, name) or 0
    return v > 1 and v / 100 or v
end

-- ------------------------------------------------------------------ what the body and the place look like
local function each(list, f)
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local x = call(list, "get", i)
        if x then f(x) end
    end
end
-- open / deep = wounds nobody looks after, infected = the game's own word,
-- alcohol / garlic = strongest dressing on a wound
function S.wounds(p)
    local w = { open = 0, deep = 0, stuck = 0, stitched = 0, infected = false, alcohol = 0, garlic = 0, plantain = 0 }
    each(call(call(p, "getBodyDamage"), "getBodyParts"), function(b)
        local deep = call(b, "deepWounded") or call(b, "haveGlass") or call(b, "haveBullet") or call(b, "bitten")
        local hurt = deep or call(b, "scratched") or call(b, "isCut") or call(b, "bleeding") or call(b, "stitched") == true
        if call(b, "isInfectedWound") or (tonumber(call(b, "getWoundInfectionLevel")) or 0) > 0 then w.infected = true; hurt = true end
        if not hurt then return end
        local alcohol = tonumber(call(b, "getAlcoholLevel")) or 0
        w.alcohol = math.max(w.alcohol, alcohol)
        w.garlic = math.max(w.garlic, tonumber(call(b, "getGarlicFactor")) or 0)
        w.plantain = math.max(w.plantain, tonumber(call(b, "getPlantainFactor")) or 0)
        if alcohol > 0 then return end
        if deep then w.deep = w.deep + 1 end
        if call(b, "haveGlass") or call(b, "haveBullet") then w.stuck = w.stuck + 1 end
        if not call(b, "bandaged") or call(b, "isBandageDirty") then
            w.open = w.open + 1
            if call(b, "stitched") == true then w.stitched = w.stitched + 1 end
        end
    end)
    return w
end
-- what a face cover lets through (item types from the vanilla list)
S.MASK = {
    ["Base.Hat_GasMask"] = 0, ["Base.Hat_ImprovisedGasMask"] = 0, ["Base.Hat_BuildersRespirator"] = 0,
    ["Base.Hat_DustMask"] = 0.2, ["Base.Hat_SurgicalMask"] = 0.35, ["Base.Hat_GasMask_nofilter"] = 0.7,
    ["Base.Hat_ImprovisedGasMask_nofilter"] = 0.7, ["Base.Hat_BuildersRespirator_nofilter"] = 0.7,
    ["Base.Hat_BandanaMask"] = 0.5, ["Base.Hat_BandanaMask_Green"] = 0.5, ["Base.Hat_BandanaMaskTINT"] = 0.5, ["Base.Hat_RagBandanaMask"] = 0.5,
}
local function airThrough(p)
    local f, worn = 1, call(p, "getWornItems")
    for i = 0, (tonumber(call(worn, "size")) or 0) - 1 do
        f = math.min(f, S.MASK[H.typeOf(call(worn, "getItemByIndex", i)) or ""] or 1)
    end
    return f
end
S.CORPSE_RADIUS, S.FILTH_RADIUS, S.CORPSE_EVERY = 10, 5, 5      -- tiles; game minutes between two looks
-- rubbish of the map (the bins themselves are not), or rotten food on the floor
local function isFilth(o)
    if call(call(o, "getItem"), "isRotten") == true then return true end
    local n = tostring(call(call(o, "getSprite"), "getName") or ""):lower()
    return n:find("trash", 1, true) ~= nil and not n:find("trashcontainer", 1, true)
end
-- how much one body gives off, by its hours of being dead (as in the full mod)
local function rot(body)
    local at = tonumber(call(body, "getDeathTime"))
    local age = at and at > 0 and hours() - at or 0
    if age < 24 then return 1, 0 end
    if age < 48 then return 2, 1 end
    return 5, 2
end
-- -> { n = corpses, smell = what they give off, spores = mould on the old ones,
--      blood = tiles with blood, filth = tiles with rubbish }
function S.scan(p)
    local cell = getCell and getCell()
    local s, R = { n = 0, smell = 0, spores = 0, blood = 0, filth = 0 }, S.CORPSE_RADIUS
    local x, y, z = math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ())
    for dx = -R, R do
        for dy = -R, R do
            local sq = call(cell, "getGridSquare", x + dx, y + dy, z)
            if sq then
                each(call(sq, "getDeadBodys"), function(b)
                    local smell, spores = rot(b)
                    s.n, s.smell, s.spores = s.n + 1, s.smell + smell, s.spores + spores
                end)
                if math.abs(dx) <= S.FILTH_RADIUS and math.abs(dy) <= S.FILTH_RADIUS then
                    if call(sq, "haveBlood") == true then s.blood = s.blood + 1 end
                    local dirty = false
                    each(call(sq, "getObjects"), function(o) dirty = dirty or isFilth(o) end)
                    if dirty then s.filth = s.filth + 1 end
                end
            end
        end
    end
    return s
end
-- dirt + blood on the skin, 0..1; only = "hand": just the hands
local function dirt(p, only)
    local v, B = call(p, "getHumanVisual"), BloodBodyPartType
    if not v or not B or not B.MAX or not B.FromIndex then return 0 end
    local n, sum = 0, 0
    for i = 0, (tonumber(call(B.MAX, "index")) or 0) - 1 do
        local ok, b = pcall(B.FromIndex, i)
        if ok and b and (not only or tostring(b):lower():find(only, 1, true)) then
            n = n + 1
            sum = sum + math.min(1, (tonumber(call(v, "getDirt", b)) or 0) + (tonumber(call(v, "getBlood", b)) or 0))
        end
    end
    return n > 0 and sum / n or 0
end

-- ------------------------------------------------------------------ radiation (the mod THIS WORLD IS DIE)
-- -> points in the body 0..100, how bad the air is here 0..3 for bare skin
-- (0 inside a protective suit). Only its public functions, nothing is changed.
function S.radiation(p)
    local K = HARMONIE_TWID
    local R = K and K.Rad
    if not R or not K.Server or not K.Server.store or not R.zoneAt then return 0, 0 end
    local body, air = 0, 0
    local ok, err = pcall(function()
        if not R.on() then return end
        local d, name = K.Server.store(), K.nameOf(p)
        body = d.rad[name] and tonumber(d.rad[name].v) or 0
        local t = d.people[name]
        if t and (t.shield or t.stage ~= "in" and t.stage ~= "guard") or call(p, "isGodMod") == true then return end
        local zone, hot, a = R.zoneAt(d, p:getX(), p:getY(), t ~= nil and t.dir == "out")
        if not R.suit(p) then air = R.level(zone, hot, false, R.inside(p, a)) end
    end)
    if not ok then H.logOnce("twid", "Server", "THIS WORLD IS DIE cannot be asked: %s", tostring(err)) end
    return body, air
end
function S.washDust(p, r, how)
    LOG("%s: radioactive dust washed off (%s), was %.0f", H.nameOf(p), how, r.st.dust)
    r.st.dust, r.dusty = 0, nil
    say(p, "IGUI_HTSL_Say_dustoff")
end
-- without a suit the dust settles on the skin and stays until it is washed
-- off. It shows as a little dirt, so the game offers "wash yourself".
S.DUST_PER_HOUR = 8         -- x level of the air
function S.dust(p, r, air, dt)
    local st = r.st
    local was = st.dust
    if air > 0 then st.dust = math.min(100, was + S.DUST_PER_HOUR * air * dt)
    elseif was > 0 and (stat(p, "WETNESS") or 0) >= 60 then st.dust = math.max(0, was - 20 * dt) end      -- rain
    if st.dust < E.DUST then return end
    if was < E.DUST then
        LOG("%s: radioactive dust on the skin", H.nameOf(p))
        say(p, "IGUI_HTSL_Say_dust")
    end
    if r.dusty and dirt(p) < 0.05 then S.washDust(p, r, "washed") return end
    if r.dusty == nil then
        local v = call(p, "getHumanVisual")
        for i = 0, (BloodBodyPartType and tonumber(call(BloodBodyPartType.MAX, "index")) or 0) - 1 do
            local ok, b = pcall(BloodBodyPartType.FromIndex, i)
            if ok and b and (tonumber(call(v, "getDirt", b)) or 0) < 0.15 then call(v, "setDirt", b, 0.15) end
        end
        if sendHumanVisual then pcall(sendHumanVisual, p) end
        r.dusty = dirt(p) >= 0.1
        if not r.dusty then H.logOnce("dusty", "Server", "dirt could not be set: dust comes off with soap (right-click) or rain only") end
    end
end
-- everything the causes ask, read once a minute
local function look(p, r)
    local sq = call(p, "getCurrentSquare")
    local o = { wounds = S.wounds(p), poison = part(p, "POISON"), sick = part(p, "FOOD_SICKNESS"), stress = part(p, "STRESS"),
        unhappy = part(p, "UNHAPPINESS"), tired = part(p, "FATIGUE"), asleep = call(p, "isAsleep") == true,
        gas = call(call(sq, "getBuilding"), "isToxic") == true, outside = call(sq, "isOutside") == true and call(p, "getVehicle") == nil,
        wet = stat(p, "WETNESS") or 0, body = stat(p, "TEMPERATURE") or 37, thirst = part(p, "THIRST"), st = r.st }
    -- degrees; some builds and mods keep 0..1 with 0.5 = normal
    if o.body < 2 then o.body = 37 + (o.body - 0.5) * 8 end
    local climate = getClimateManager and getClimateManager()
    -- includes a fire or a heater close by
    o.airT = tonumber(call(climate, "getAirTemperatureForCharacter", p, false)) or tonumber(call(climate, "getTemperature")) or 20
    o.rain = o.outside and call(climate, "isRaining") == true
    if r.tick % S.CORPSE_EVERY == 0 then
        local s = S.scan(p)
        local n, blood, filth = s.n, s.blood, s.filth
        -- outdoors the air moves and the street is never clean
        local f = o.outside and 0.3 or 1
        local bloody, filthy = blood * f >= 5, filth * f >= 3
        if bloody ~= (r.blood ~= nil and r.blood > 0) or filthy ~= (r.filth ~= nil and r.filth > 0) then
            LOG("%s: the place has %d corpses, %d tiles of blood, %d of rubbish%s", H.nameOf(p), n, blood, filth, o.outside and " (outdoors)" or "")
            if bloody and not (r.blood and r.blood > 0) then say(p, "IGUI_HTSL_Say_bloody") elseif filthy and not (r.filth and r.filth > 0) then say(p, "IGUI_HTSL_Say_filthy") end
        end
        r.corpses, r.smell, r.spores = n, s.smell, s.spores
        r.blood, r.filth = bloody and blood * f or 0, filthy and filth * f or 0
        r.dirt = dirt(p)
    end
    o.blood, o.filth = r.blood or 0, r.filth or 0
    o.rad, o.radAir = S.radiation(p)
    o.corpses, o.dirt = r.corpses or 0, r.dirt or 0
    o.smell, o.spores = r.smell or 0, r.spores or 0
    if o.corpses > 0 or o.blood > 0 or o.gas then o.air = airThrough(p) else o.air = 1 end
    -- the game's food sickness and poison do not say what they come from
    o.badWater = r.badWater ~= nil and hours() - r.badWater < 12
    o.ateBad = r.badFood ~= nil and hours() - r.badFood < 12
    return o
end

-- ------------------------------------------------------------------ causes: gauge per hour, ill at once?
-- The conditions are those of the full mod How to Survive. It rolls dice, this
-- does not: a chance there is a speed here.
local function hat(p)
    local yes, worn = false, call(p, "getWornItems")
    for i = 0, (tonumber(call(worn, "size")) or 0) - 1 do
        yes = yes or tostring(call(call(worn, "getItemByIndex", i), "getBodyLocation") or ""):lower():find("hat", 1, true) ~= nil
    end
    return yes
end
-- sitting on grass or earth, not in winter
local function onGround(p, o)
    if not o.outside or call(p, "isSitOnGround") ~= true then return false end
    local month = tonumber(call(getGameTime(), "getMonth")) or 6
    if month == 11 or month <= 1 then return false end
    local n = tostring(call(call(call(call(p, "getCurrentSquare"), "getFloor"), "getSprite"), "getName") or ""):lower()
    return n:find("natural", 1, true) ~= nil or n:find("grass", 1, true) ~= nil or n:find("dirt", 1, true) ~= nil
end
local function freezing(o) return o.outside and o.airT <= 0 and o.wet > 30 end
S.CAUSE = {
    -- wet in the frost outdoors, or soaked to the skin; worse when tired
    common_cold = function(p, o)
        local rate = 0
        if freezing(o) then rate = o.wet > 70 and 30 or 20 end
        if o.wet >= 90 and o.airT < 25 then rate = math.max(rate, 20) end
        if o.tired > 0.6 then rate = rate * 1.5 end
        return rate, (tonumber(call(call(p, "getBodyDamage"), "getColdStrength")) or 0) > 0
    end,
    -- mostly an untreated cold; also wet and cold again while having one
    pneumonia = function(p, o) return o.st.sick.common_cold and (freezing(o) or o.wet >= 90 and o.airT < 25) and 8 or 0 end,
    -- many corpses for days
    tuberculosis = function(p, o) return o.corpses >= 5 and math.min(4, o.corpses * 0.3) * (o.outside and 1 or 1.5) * o.air or 0 end,
    -- mould of old corpses, only where it is damp or cold
    aspergillosis = function(p, o)
        local damp, cold = o.wet >= 30 or o.rain, o.airT <= 10
        if not damp and not cold then return 0 end
        return math.min(60, o.spores * 1.5) * (damp and 1.6 or 1) * (cold and 1.25 or 1) * (o.outside and 1 or 1.15) * o.air
    end,
    -- fresh 1, after a day 2, after two days 5 each hour; x 1.5 indoors. And blood all around.
    corpse_sickness = function(p, o) return (math.min(100, o.smell * (o.outside and 1 or 1.5)) + math.min(12, o.blood * 0.6)) * o.air end,
    food_poisoning = function(p, o) return 0, o.sick >= 0.25 and (o.ateBad or not o.badWater and (o.poison < 0.1 and o.corpses == 0 and not o.gas)) end,
    -- eating with dirty hands (S.intake); rubbish and rotten food around
    gastroenteritis = function(p, o) return math.min(6, o.filth * 0.6) end,
    dysentery = function() return 0 end,            -- dirty water (S.intake)
    toxin_poisoning = function(p, o) return o.gas and 60 * o.air or 0, o.poison >= 0.2 and not o.ateBad and not o.badWater end,
    trichinosis = function() return 0 end,          -- raw game, pork (S.intake)
    hypothermia = function(p, o) return o.body <= 35 and 50 + (35 - o.body) * 50 or 0 end,
    -- from 30 degrees outdoors, 9 - 20 h: about 4 hours
    heat_stroke = function(p, o)
        local h = tonumber(call(getGameTime(), "getHour")) or 12
        if not o.outside or o.airT < 30 or h < 9 or h >= 20 then return 0 end
        local rate = 25 * math.min(1.75, 1 + (o.airT - 30) * 0.06)
        if o.thirst > 0.4 then rate = rate * 1.15 end
        if o.thirst > 0.7 then rate = rate * 1.25 end
        if call(p, "isSprinting") == true or call(p, "isRunning") == true then rate = rate * 1.25 end
        return hat(p) and rate * 0.3 or rate
    end,
    -- a wound without a clean bandage; the game says infected = at once
    wound_infection = function(p, o) return math.min(12, o.wounds.open * 4), o.wounds.infected end,
    -- stitched and then not kept clean
    cellulitis = function(p, o) return math.min(8, o.wounds.stitched * 4) end,
    -- an infection already there, and still nobody cleans it
    sepsis = function(p, o) return (o.st.sick.wound_infection or o.st.sick.cellulitis) and o.wounds.open > 0 and 1.5 or 0 end,
    -- deep wounds nobody disinfected, glass or a bullet in it worst
    tetanus = function(p, o) return math.min(12, o.wounds.deep * 2 + o.wounds.stuck * 6) end,
    -- sitting on grass and earth; dirty for days; living in rubbish
    scabies = function(p, o) return (onGround(p, o) and 12 or 0) + (o.dirt >= 0.35 and 1 + o.dirt * 2 or 0) + math.min(3, o.filth * 0.3) end,
    concussion = function() return 0 end,           -- falls and crashes (S.watchFalls)
    delirium = function(p, o) return o.stress >= 0.95 and 8.5 or 0 end,                        -- 12 hours at the limit
    insomnia = function(p, o) return not o.asleep and o.tired >= 0.8 and 8.5 or 0 end,         -- 12 hours
    addiction = function() return 0 end,            -- pills taken too soon (E.take)
    radiation = function(p, o, r) return (o.rad >= 25 and (o.rad - 15) * 0.25 or 0) + (r.st.dust >= E.DUST and r.st.dust * 0.15 or 0) end,
}
-- what counts as rest, 0..1 (never while the cause goes on)
S.REST = {
    sleep = function(p, o)
        if o.asleep then return 1 end
        if call(p, "isSitOnGround") or call(p, "isSittingOnFurniture") then return 0.5 end
        return 0
    end,
    -- nothing cures these two but a normal body
    warm = function(p, o) return o.body >= 35.5 and o.wet < 30 and 1 or 0 end,
    cool = function(p, o) return (not o.outside or o.airT < 28) and 1 or 0 end,
    air = function(p, o) return o.corpses == 0 and o.blood == 0 and not o.gas and 1 or 0 end,
    clean = function(p, o) return o.dirt < 0.1 and 1 or 0 end,
    nocaf = function(p, o, r) return r.st.caf and 0 or 1 end,
    nopills = function(p, o, r) return r.st.abuse and 0 or 1 end,
    dressed = function(p, o) return o.wounds.open == 0 and 1 or 0 end,
    rad = function(p, o, r) return o.rad < 25 and r.st.dust < E.DUST and o.radAir == 0 and 1 or 0 end,
}
local function restOf(p, o, r, id)
    local how = H.ILLS[id].how
    if not how then return 0 end
    if (id == "common_cold" or id == "pneumonia") and o.wet >= 30 then return 0 end
    return S.REST[how](p, o, r)
end

-- ------------------------------------------------------------------ one-off causes: what goes into the mouth
-- read BEFORE the game uses the item up
-- raw meat with worms in it (the full mod's list); other raw things only upset the stomach
S.WORMS = { "rat", "mouse", "mice", "boar", "bear", "fox", "raccoon", "wolf", "rodent", "smallanimal", "pork", "bacon" }
local function wormy(ft)
    local n = tostring(ft):lower():gsub("^.*%.", "")
    for _, w in ipairs(S.WORMS) do if n:find(w, 1, true) then return true end end
    return false
end
function S.lookAt(item)
    local burnt, ft = call(item, "isBurnt") == true, H.typeOf(item)
    local raw = not burnt and call(item, "isCooked") ~= true and (call(item, "isbDangerousUncooked") == true or call(item, "isDangerousUncooked") == true)
    return { ft = ft, rotten = call(item, "isRotten") == true, burnt = burnt, stale = call(item, "isFresh") == false,
        poison = tonumber(call(item, "getPoisonPower")) or 0, raw = raw, worms = raw and wormy(ft) }
end
function S.intake(p, it, ev)
    local r = record(p)
    local st = r.st
    if it.ft == "Base.Coffee2" or it.ft == "Base.PillsVitamins" or it.ft == "Base.ChocolateCoveredCoffeeBeans" then
        st.caf = H.CLEAN_HOURS
        E.bump(st, "insomnia", part(p, "FATIGUE") > 0.5 and 20 or 8, ev)
    end
    if it.rotten or it.raw then r.badFood = hours() end
    if it.worms then E.bump(st, "trichinosis", 70, ev) end
    local bad = it.rotten and 70 or it.raw and not it.worms and 35 or it.food and (it.stale and 10 or it.burnt and 5) or 0
    if bad > 0 then E.bump(st, "food_poisoning", bad, ev) end
    if it.tainted then
        r.badWater = hours()
        LOG("%s drank dirty water", H.nameOf(p))
        E.bump(st, "dysentery", 40, ev)
    end
    -- food with dirty or bloody hands (a cigarette is not food)
    if it.food and H.medOf[it.ft] ~= "tobacco" and H.medOf[it.ft] ~= "antibiotic" then
        local hand = dirt(p, "hand")
        if hand >= 0.2 then
            LOG("%s ate with dirty hands (%.2f)", H.nameOf(p), hand)
            say(p, "IGUI_HTSL_Say_hands")
            E.bump(st, "gastroenteritis", 10 + 20 * hand, ev)
        end
    end
    if it.poison > 0 and not it.rotten and not it.raw then E.bump(st, "toxin_poisoning", 100, ev) end
end

-- ------------------------------------------------------------------ getting well also clears the game's own illness
local function clearSick(p) setStat(p, "FOOD_SICKNESS", 0); setStat(p, "POISON", 0) end
-- wound infection only; a zombie's infection is never touched
local function clearWounds(p, st)
    if st.sick.wound_infection or st.sick.cellulitis or st.sick.sepsis then return end
    each(call(call(p, "getBodyDamage"), "getBodyParts"), function(b)
        if call(b, "isInfectedWound") or (tonumber(call(b, "getWoundInfectionLevel")) or 0) > 0 then
            call(b, "setWoundInfectionLevel", 0)
            call(b, "setInfectedWound", false)
        end
    end)
end
S.CURED = { gastroenteritis = clearSick, dysentery = clearSick, wound_infection = clearWounds, cellulitis = clearWounds, sepsis = clearWounds,
    food_poisoning = clearSick, toxin_poisoning = clearSick, corpse_sickness = clearSick }

-- ------------------------------------------------------------------ effects
local function applyEffects(p, st, dt)
    local fx = E.effects(st)
    if fx.stamina < 1 then
        local en = stat(p, "ENDURANCE")
        if en and en > fx.stamina then setStat(p, "ENDURANCE", fx.stamina) end
    end
    if not call(p, "isAsleep") then
        for name, x in pairs(fx.more) do
            local v = stat(p, name)
            if v then setStat(p, name, math.min(1, v + x * dt)) end
        end
        for name, x in pairs(fx.least) do
            local v = stat(p, name)
            if v and v < x then setStat(p, name, x) end
        end
    end
    if fx.cap < 100 then
        local bd = call(p, "getBodyDamage")
        local hp = tonumber(call(bd, "getOverallBodyHealth"))
        if hp and hp > fx.cap then call(bd, "ReduceGeneralHealth", hp - fx.cap) end
    end
end

-- ------------------------------------------------------------------ what happened
local function tell(p, ev)
    for _, e in ipairs(ev) do
        if e.what == "noise" then
            if not call(p, "isAsleep") then
                if addSound and e.x > 0 then pcall(addSound, p, p:getX(), p:getY(), p:getZ(), e.x, e.x) end
                say(p, "IGUI_HTSL_Say_noise_" .. e.id)
            end
        else
            LOG("%s: %s %s (%s)", H.nameOf(p), e.what, tostring(e.id), tostring(e.x))
            if e.what == "well" and S.CURED[e.id] then S.CURED[e.id](p, S.stateOf(p)) end
            if e.what == "well" or e.what == "again" then say(p, "IGUI_HTSL_Say_" .. e.what, "IGUI_HTSL_Ill_" .. e.id)
            else say(p, "IGUI_HTSL_Say_" .. e.what .. "_" .. e.id) end
        end
    end
end

-- ------------------------------------------------------------------ a wound dressed in the game's own health window
-- alcohol / garlic that was not there a minute ago = a treatment
function S.dressing(p, r, w)
    local a, g, pl = r.alcohol or w.alcohol, r.garlic or w.garlic, r.plantain or w.plantain
    r.alcohol, r.garlic, r.plantain = w.alcohol, w.garlic, w.plantain
    if w.alcohol > a then
        S.dose(p, "wipes", "Base.AlcoholWipes", "health window")
    end
    if w.garlic > g then S.dose(p, "garlicP", "Base.WildGarlicCataplasm", "health window") end
    if w.plantain > pl then S.dose(p, "plantainP", "Base.PlantainCataplasm", "health window") end
end

-- ------------------------------------------------------------------ every game minute
-- god mode (owner 2026-12-26): no illness at all. The game sets the stats back
-- all the time and we set them again each minute: its moodles blinked. Nothing
-- works from the first moment; after 2 s (not a flag that is only there while
-- somebody joins) everything is cleared
S.GOD_LOOKS = 4
function S.god(p) return call(p, "isGodMod") == true end
function S.watchGod(p)
    local r = record(p)
    if not S.god(p) then
        if r.god and r.god >= S.GOD_LOOKS then LOG("%s: god mode off, illnesses count again", H.nameOf(p)) end
        r.god = nil
        return
    end
    r.god = (r.god or 0) + 1
    if r.god < S.GOD_LOOKS then return end
    if r.god == S.GOD_LOOKS then LOG("%s: god mode, no illnesses", H.nameOf(p)) end
    if E.active(r.st) or r.st.cap or r.st.caf or r.st.abuse then
        E.clear(r.st)
        r.was, r.dusty, r.active = {}, nil, false
        p:getModData()[H.KEY] = r.st
        LOG("%s: everything cleared (god mode)", H.nameOf(p))
        S.send(p)
    end
end
local function minute(p)
    local r = record(p)
    local now = hours()
    local dt = math.max(0, math.min(S.MAX_STEP, now - r.at))
    r.at = now
    if S.god(p) then return end
    local o = look(p, r)
    S.dust(p, r, o.radAir, dt)
    local env = { cause = {}, now = {}, rest = {}, hp = tonumber(call(call(p, "getBodyDamage"), "getOverallBodyHealth")) }
    for _, id in ipairs(H.ILL_ORDER) do
        local now
        env.cause[id], now = S.CAUSE[id](p, o, r)
        now = now == true
        -- the game's own illness counts once, when it starts. Seen for the
        -- first time after a login while already ill: not a new one.
        if r.was[id] == nil then r.was[id] = now and r.st.sick[id] ~= nil end
        env.now[id] = now and not r.was[id]
        r.was[id] = now
        env.rest[id] = restOf(p, o, r, id)
    end
    if env.now.common_cold and H.sv("CommonCold") == true then
        S.clearVanillaCold(p)
        -- the client's copy too: its moodle is drawn from there
        toClient(p, "noCold", {})
    end
    local ev = E.step(r.st, dt, env)
    S.dressing(p, r, o.wounds)
    applyEffects(p, r.st, dt)
    p:getModData()[H.KEY] = r.st
    tell(p, ev)
    r.tick = r.tick + 1
    local active = E.active(r.st)
    if #ev > 0 or active ~= r.active or (active and r.tick % 10 == 0) then S.send(p) end
    r.active = active
end
local function players()
    local out = {}
    if isServer and isServer() then
        local list = getOnlinePlayers()
        for i = 0, (list and list:size() or 0) - 1 do out[#out + 1] = list:get(i) end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer(i)
            if p then out[#out + 1] = p end
        end
    end
    return out
end
function S.everyMinute()
    if not H.authority() then return end
    if not H.on() then
        H.logOnce("off", "Server", "OFF: %s", EHR and "How to Survive (the full mod) is running" or "sandbox option Enabled")
        return
    end
    local here = {}
    for _, p in ipairs(players()) do
        if not call(p, "isDead") then
            here[p] = true
            local ok, err = pcall(minute, p)
            if not ok then H.logOnce("minute:" .. tostring(err), "Server", "minute FAILED for %s: %s", H.nameOf(p), tostring(err)) end
        end
    end
    local gone = {}
    for p in pairs(S.live) do if not here[p] then gone[#gone + 1] = p end end
    for _, p in ipairs(gone) do S.live[p] = nil end
end

-- ------------------------------------------------------------------ a dose
function S.dose(p, g, ft, how)
    if not H.on() or not H.authority() or S.god(p) then return nil end
    local st, ev = S.stateOf(p), {}
    if g == "soap" and st.dust >= E.DUST then
        S.washDust(p, record(p), "soap")
        if st.cd.soap or not E.uses(st, g).any then S.send(p) return "washed" end
    end
    local word, h = E.take(st, g, ft, ev)
    -- everyday food that did nothing: no word, no log
    if word == "useless" or word == "cool" then
        if H.MEDS[g].kind == "modern" then S.send(p) end
        return word
    end
    LOG("%s used %s (%s): %s, %.1f h off, cooldown %.1f h", H.nameOf(p), g, how, word, h or 0, st.cd[g] or 0)
    if word == "heal" then say(p, "IGUI_HTSL_Say_heal", "IGUI_HTSL_Med_" .. g, string.format("%.0f", h))
    elseif word ~= "gauge" then say(p, "IGUI_HTSL_Say_" .. word, "IGUI_HTSL_Med_" .. g) end
    tell(p, ev)
    S.send(p)
    return word
end
-- something eaten or swallowed the normal way: a cause, a medicine or both
function S.swallow(p, it, how)
    if not H.on() or not it.ft or S.god(p) then return end
    local ev = {}
    S.intake(p, it, ev)
    if #ev > 0 then tell(p, ev); S.send(p) end
    local g = H.medOf[it.ft]
    if g and not H.MEDS[g].noEat and not it.rotten and not it.raw then S.dose(p, g, it.ft, how) end
end

-- the game's own take pill / eat actions: complete() runs on the authority
local function wrap(class, name)
    if not class or type(class.complete) ~= "function" then
        LOG("%s.complete is not there: those doses are NOT counted", name)
        return
    end
    if class.htslWrapped then return end
    class.htslWrapped = true
    local orig = class.complete
    function class:complete(...)
        local it = H.authority() and not self.htslTaken and S.lookAt(self.item)     -- before the item is used up
        local result = orig(self, ...)
        if it then
            self.htslTaken = true
            it.food = name == "ISEatFoodAction"
            local ok, err = pcall(S.swallow, self.character, it, name)
            if not ok then LOG("dose FAILED: %s", tostring(err)) end
        end
        return result
    end
    LOG("%s: doses are counted", name)
end
-- dirty water: looked at when the action begins (the bottle may be empty when
-- it is done), counted when it is done.
-- NEVER wrap `new` of an action: in multiplayer the game reads the NAMES of the
-- parameters of `new` and sends only those to the server. With "..." nothing
-- arrived: nobody but the host could drink from a sink (0.3.0 - 0.8.3).
function S.tainted(o)
    if call(o, "isTaintedWater") == true then return true end
    local fc = call(o, "getFluidContainer") or o
    if Fluid and Fluid.TaintedWater and call(fc, "contains", Fluid.TaintedWater) == true then return true end
    return tostring(call(call(fc, "getPrimaryFluid"), "getFluidTypeString") or ""):find("Tainted", 1, true) ~= nil
end
local function wrapDrink(class, name)
    if not class or type(class.complete) ~= "function" then
        LOG("%s is not there: dirty water drunk that way is not counted", name)
        return
    end
    if class.htslWrapped then return end
    class.htslWrapped = true
    local function look(a)
        if a.htslTainted ~= nil or not H.authority() then return end
        local from = a.item or a.fluidContainer
        -- a tap or a river: an item means a bottle is being filled
        if name == "ISTakeWaterAction" then from = a.item == nil and a.waterObject or nil end
        local ok, dirty = pcall(S.tainted, from)
        a.htslTainted = ok and from ~= nil and dirty == true
    end
    -- whichever the game calls first on the world side
    for _, m in ipairs({ "isValid", "start", "serverStart" }) do
        local was = class[m]
        if type(was) == "function" then
            class[m] = function(self, ...) look(self); return was(self, ...) end
        end
    end
    local orig = class.complete
    function class:complete(...)
        look(self)
        local result = orig(self, ...)
        if self.htslTainted and result ~= false then
            self.htslTainted = false
            local ok, err = pcall(S.swallow, self.character, { ft = "water", poison = 0, tainted = true }, name)
            if not ok then LOG("drink FAILED: %s", tostring(err)) end
        end
        return result
    end
    LOG("%s: dirty water is counted", name)
end
function S.install()
    if S.installed then return end
    S.installed = true
    pcall(require, "TimedActions/ISTakePillAction")
    pcall(require, "TimedActions/ISEatFoodAction")
    wrap(ISTakePillAction, "ISTakePillAction")
    wrap(ISEatFoodAction, "ISEatFoodAction")
    for _, n in ipairs({ "ISDrinkFluidAction", "ISDrinkFromBottle", "ISTakeWaterAction" }) do
        pcall(require, "TimedActions/" .. n)
        wrapDrink(_G[n], n)
    end
end

-- ------------------------------------------------------------------ falls and crashes
-- twice a second: a floor lost, or speed lost at once, AND health lost with it
S.FALL_MS = 500
local falls, fallAt = {}, 0
function S.watchFalls()
    if not H.authority() then return end
    local now = getTimestampMs()
    if now < fallAt then return end
    fallAt = now + S.FALL_MS
    if not H.on() then return end
    for _, p in ipairs(players()) do if not call(p, "isDead") then S.watchGod(p) end end
    if H.sv("Concussion") ~= true then return end
    local seen = {}
    for _, p in ipairs(players()) do
        local car = call(p, "getVehicle")
        local o = { z = tonumber(call(p, "getZ")) or 0, hp = tonumber(call(call(p, "getBodyDamage"), "getOverallBodyHealth")) or 100,
            v = car and math.abs(tonumber(call(car, "getCurrentSpeedKmHour")) or 0) or 0 }
        local a = falls[p]
        o.z1, o.hp1, o.v1 = a and a.z or o.z, a and a.hp or o.hp, a and a.v or o.v      -- the look before
        local fell = math.max(o.z1, a and a.z1 or o.z) - o.z
        local lost = math.max(o.hp1, a and a.hp1 or o.hp) - o.hp
        local slowed = math.max(o.v1, a and a.v1 or 0) - o.v
        if not S.god(p) and ((fell >= 0.9 and lost >= 3) or (slowed >= 35 and lost >= 2)) then
            local x = (lost >= 12 or fell >= 1.9 or slowed >= 60) and 100 or 60
            LOG("%s: %s, health -%.0f -> concussion +%d", H.nameOf(p), fell >= 0.9 and "fell" or "crashed", lost, x)
            local ev = {}
            E.bump(S.stateOf(p), "concussion", x, ev)
            tell(p, ev)
            S.send(p)
            o.z1, o.hp1, o.v1 = o.z, o.hp, o.v      -- count it once
        end
        seen[p] = o
    end
    falls = seen
end

-- ------------------------------------------------------------------ debug (admins)
S.DEBUG = {
    ill = function(p, st, ev, a) if H.ILLS[a.id] then E.fallIll(st, a.id, ev) end end,
    -- every gauge half full: to place the bars of Modern Status
    gauge = function(p, st) for _, id in ipairs(H.ILL_ORDER) do st.gauge[id] = 50 end end,
    -- hours pass for the illness and the medicines only
    skip = function(p, st, ev, a)
        for _ = 1, math.max(1, math.min(48, tonumber(a.hours) or 1)) do
            for _, e in ipairs(E.step(st, 1, {})) do if e.what ~= "noise" then ev[#ev + 1] = e end end
        end
    end,
    dust = function(p, st) st.dust = 60; record(p).dusty = nil end,
    clear = function(p, st) E.clear(st) end,
}
function S.debug(p, args)
    local f = type(args) == "table" and S.DEBUG[args.op]
    if not f or not H.isAdmin(p) then LOG("debug %s from %s REFUSED", tostring(args and args.op), H.nameOf(p)); return end
    -- on whom: nobody named = the admin
    local o = p
    if args.who then
        o = nil
        for _, x in ipairs(players()) do if H.idOf(x) == args.who and not call(x, "isDead") then o = x end end
        if not o then
            LOG("debug %s from %s: %s is not here", args.op, H.nameOf(p), tostring(args.who))
            say(p, "IGUI_HTSL_Say_gone")
            return
        end
    end
    if S.god(o) and args.op ~= "clear" then
        LOG("debug %s: %s is in god mode, not done", args.op, H.nameOf(o))
        say(p, o == p and "IGUI_HTSL_Say_god" or "IGUI_HTSL_Say_godOther")
        return
    end
    local st, ev = S.stateOf(o), {}
    f(o, st, ev, args)
    LOG("%s debug %s %s on %s", H.nameOf(p), args.op, tostring(args.id or args.hours or ""), H.nameOf(o))
    tell(o, ev)
    S.send(o)
    if o ~= p then S.look(p, true, true) end
end
-- the guide window asks who is near and how they are. The distance is measured
-- HERE, never by the client; an invisible admin is not given away
S.LOOK_MS = 1000
-- `all` (the debug page): everybody online, admins only
function S.near(p, o, range)
    if o == p or call(o, "isDead") or call(o, "isInvisible") == true then return false end
    local dx, dy = (tonumber(call(p, "getX")) or 0) - (tonumber(call(o, "getX")) or 0), (tonumber(call(p, "getY")) or 0) - (tonumber(call(o, "getY")) or 0)
    return dx * dx + dy * dy <= range * range and math.abs((tonumber(call(p, "getZ")) or 0) - (tonumber(call(o, "getZ")) or 0)) < 0.5
end
function S.look(p, all, atOnce)
    all = all == true and H.isAdmin(p)
    local r, now, key = record(p), getTimestampMs(), all and "lookAll" or "look"
    if not H.on() or (now < (r[key] or 0) and not atOnce) then return end
    r[key] = now + S.LOOK_MS
    local range, list = tonumber(H.sv("StatusRange")) or 0, {}
    if range > 0 or all then
        for _, o in ipairs(players()) do
            if all and o ~= p and not call(o, "isDead") or not all and S.near(p, o, range) then
                local st = S.stateOf(o)
                list[#list + 1] = { id = H.idOf(o), name = H.nameOf(o), god = all and S.god(o) or nil,
                    st = { v = st.v, sick = st.sick, gauge = st.gauge, cd = st.cd, ease = st.ease, on = st.on } }
                H.logOnce("look:" .. H.nameOf(p) .. ":" .. H.nameOf(o), "Server", "%s sees the state of %s (%s)", H.nameOf(p), H.nameOf(o), all and "admin" or "within " .. range .. " tiles")
            end
        end
    end
    toClient(p, "near", { list = list, all = all })
end
function S.handle(p, command, args)
    if command == "hello" then S.send(p)
    elseif command == "look" then S.look(p, type(args) == "table" and args.all)
    elseif command == "debug" then S.debug(p, args)
    else LOG("%s sent %s -- dropped", H.nameOf(p), tostring(command)) end
end

if Events then
    S.install()
    Events.OnClientCommand.Add(function(module, command, p, args)
        if module == H.NET and p then S.handle(p, command, args) end
    end)
    Events.EveryOneMinute.Add(S.everyMinute)
    Events.OnTick.Add(S.watchFalls)
end
LOG("%s ready: %d illness(es), %d medicine(s)", H.VERSION, #H.ILL_ORDER, #H.MED_ORDER)
return S
