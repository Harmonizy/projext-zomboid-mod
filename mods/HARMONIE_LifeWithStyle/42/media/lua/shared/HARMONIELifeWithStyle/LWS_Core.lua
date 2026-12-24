--[[
    HARMONIE - Life With Style : shared core

    Owner, 2026-10-20: a fashion mod for the server. Pieces never spawn in
    the world; an admin gives them. They belong to the PLAYER (the account,
    later a Discord account), never drop, never leave the player, and stay
    after death. A separate wardrobe window holds them and a separate set of
    fashion slots wears them; the picture replaces the vanilla clothes of
    that slot.

    How (see LWS_Server.lua):
      * the wardrobe is a list kept on the server (global ModData), by owner
        key -- the pieces in it are not items at all;
      * a piece being WORN is a weightless, protectionless clothing item in
        the mod's own body location lws:<slot> (registries.lua), made by the
        server and worn by the client (The Only Cure's pattern). lws:<slot>
        hides the vanilla body locations of that slot (setHideModel,
        LWS_BodyLocations.lua): the real clothes keep protecting and warming,
        they are just not drawn -- nothing pokes through;
      * the _Over twin (lws:<slot>_over) hides nothing: "show my real
        clothes" for that slot.

    Here: logging, the owner key, catalog / slot lookups, the network helpers
    (the same code runs in single player, where client and server are one).
]]--

require "HARMONIELifeWithStyle/LWS_Data"

LWS = LWS or {}
LWS.NET = "HARMONIE_LWS"
LWS.VERSION = 1

-- ------------------------------------------------------------- logging
local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function LWS.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_LWS][" .. tostring(tag) .. "][" .. side() .. "] " .. (ok and msg or tostring(fmt)))
end
LWS.logSeen = LWS.logSeen or {}
function LWS.logOnce(key, tag, fmt, ...)
    if LWS.logSeen[key] then return end
    LWS.logSeen[key] = true
    LWS.log(tag, fmt, ...)
end
function LWS.name(p)
    if not p then return "?" end
    local ok, n = pcall(function() return p:getUsername() end)
    if ok and n and n ~= "" then return tostring(n) end
    ok, n = pcall(function() return p:getDisplayName() end)
    return ok and tostring(n) or "?"
end
function LWS.typeOf(item)
    local ok, t = pcall(function() return item:getFullType() end)
    return ok and tostring(t) or "?"
end

-- ------------------------------------------------------------- lookups
LWS.SLOT = {}
for i, s in ipairs(LWS.SLOTS) do s.order = i; LWS.SLOT[s.id] = s end
LWS.PIECE = {}
for _, c in ipairs(LWS.CATALOG) do LWS.PIECE[c.id] = c end
-- another mod's full type -> our piece (an add-on's pieces made from it)
LWS.PIECE_BY_SRC = LWS.PIECE_BY_SRC or {}

-- 1.1.0: an ADD-ON adds pieces of its own (HARMONIE_LWS_Tomb). Each entry is
-- { id, slot, icon, icons = { per colour }, tex = colours, src = "Module.Type" };
-- its item scripts are in OUR module (HARMONIE_LWS), so LWS.isOurPiece passes
-- and nothing else changes: wardrobe, trade, admin Give, gacha all read the
-- catalog. A piece whose slot does not exist, or a second entry with the same
-- id, is skipped and logged.
function LWS.addPieces(list, source)
    local added, skipped = 0, 0
    for _, c in ipairs(type(list) == "table" and list or {}) do
        if type(c) == "table" and c.id and LWS.SLOT[c.slot] and not LWS.PIECE[c.id] and LWS.SLOT[c.slot].body ~= false then
            LWS.CATALOG[#LWS.CATALOG + 1] = c
            LWS.PIECE[c.id] = c
            c.from = c.from or source   -- 1.5.0: the Index tab's source column
            if c.src then LWS.PIECE_BY_SRC[c.src] = c.id end
            added = added + 1
        else
            skipped = skipped + 1
        end
    end
    LWS.log("Core", "add-on %s: %d piece(s) added, %d skipped (catalog now %d)", tostring(source), added, skipped, #LWS.CATALOG)
    return added
end

-- 1.1.0: colours. A piece made from a clothing item with several textures
-- keeps the colour the owner picked (o.items[uid].tex, 0-based); the worn
-- item carries it in modData.LWS_tex and its visual uses that texture.
function LWS.texCount(pieceId)
    local c = LWS.PIECE[tostring(pieceId)]
    return math.max(1, math.floor(tonumber(c and c.tex) or 1))
end
function LWS.iconOf(pieceId, tex)
    local c = LWS.PIECE[tostring(pieceId)]
    if not c then return nil end
    local i = (tonumber(tex) or 0) + 1
    return (type(c.icons) == "table" and c.icons[i]) or c.icon
end
function LWS.applyTex(item, where)
    if not item then return false end
    local md = item.getModData and item:getModData()
    local tex = md and tonumber(md.LWS_tex)
    if not tex then return false end
    local ok, err = pcall(function()
        local v = item.getVisual and item:getVisual()
        if not v or not v.setTextureChoice then return end
        if v.getTextureChoice and v:getTextureChoice() == tex then return end
        v:setTextureChoice(tex)
        if item.synchWithVisual then item:synchWithVisual() end
    end)
    if not ok then LWS.logOnce("applytex", "Core", "colour of %s could not be set (%s): %s", LWS.typeOf(item), tostring(where), tostring(err)) end
    return ok
end

-- the worn item of a piece: <module>.<id> hides the vanilla clothes, <id>_Over shows them
function LWS.carrierType(pieceId, showReal)
    return LWS.MODULE .. "." .. tostring(pieceId) .. (showReal and "_Over" or "")
end

-- 1.4.0: a PAIR piece (c.pair = true: Frockin's tube socks, arm warmers --
-- a left and a right item) wears a second item "<id>_Pair[_Over]" in
-- lws:<slot>_pair[_over] (only slots with pair = true have it). nil when the
-- piece is not a pair or its slot has no pair location.
function LWS.pairType(pieceId, showReal)
    local c = LWS.PIECE[tostring(pieceId)]
    if not (c and c.pair and LWS.SLOT[c.slot] and LWS.SLOT[c.slot].pair) then return nil end
    return LWS.MODULE .. "." .. tostring(pieceId) .. "_Pair" .. (showReal and "_Over" or "")
end

-- full type "HARMONIE_LWS.<id>[_Pair][_Over]" -> id, over?, pair?
function LWS.parseType(fullType)
    local id = tostring(fullType or ""):match("^" .. LWS.MODULE .. "%.(.+)$")
    if not id then return nil end
    local over = false
    local base = id:match("^(.-)_Over$")
    if base and not LWS.PIECE[id] then id, over = base, true end
    local single = id:match("^(.-)_Pair$")
    if single and LWS.PIECE[single] and LWS.PIECE[single].pair and not LWS.PIECE[id] then return single, over, true end
    if LWS.PIECE[id] then return id, over, false end
    return nil
end

-- a piece of OUR catalog whose item script is in OUR module -- nothing of
-- another mod ever goes into the wardrobe (owner, 2026-10-20)
function LWS.isOurPiece(pieceId)
    pieceId = tostring(pieceId or "")
    if not LWS.PIECE[pieceId] then return false end
    -- a pet has no item script: our catalog is the whole check
    if LWS.PIECE[pieceId].pet then return true end
    if not getScriptManager then return true end
    local ok, it = pcall(function() return getScriptManager():FindItem(LWS.MODULE .. "." .. pieceId) end)
    if not ok then return true end
    if not it then return false end
    local okM, m = pcall(function() return it:getModuleName() end)
    if okM and m then return tostring(m) == LWS.MODULE end
    return true
end

function LWS.isFashion(item)
    if not item then return false end
    local ok, m = pcall(function() return item:getModule() end)
    if ok and m then return tostring(m) == LWS.MODULE end
    return LWS.typeOf(item):sub(1, #LWS.MODULE + 1) == LWS.MODULE .. "."
end

-- A gacha item as an item (module HARMONIE_LWSG, 0.7.3): it lives in the
-- wardrobe record, never in an inventory -- the server sweep deletes one. The
-- Guardian armour layer of the same module is the one exception.
LWS.GACHA_MODULE = "HARMONIE_LWSG"
LWS.GACHA_PROXY = "HARMONIE_LWSG.GuardianProtectionProxy"
function LWS.isGachaItem(item)
    if not item then return false end
    local t = LWS.typeOf(item)
    return t:sub(1, #LWS.GACHA_MODULE + 1) == LWS.GACHA_MODULE .. "." and t ~= LWS.GACHA_PROXY
end

-- ------------------------------------------------------------- pet food
-- how much of a pet's hunger (0..1) one item fills: dog food all of it, other
-- food by how filling it is; rotten, poisoned or not food = 0 (cannot be fed)
LWS.DOG_FOOD = { ["Base.Dogfood"] = true, ["Base.DogfoodOpen"] = true, ["Base.DogFoodBag"] = true, ["Base.CatFoodBag"] = true }
function LWS.petFoodValue(item)
    if not item then return 0 end
    local okF, isFood = pcall(function() return instanceof(item, "Food") end)
    if not okF or not isFood then return 0 end
    local okR, rotten = pcall(function() return item:isRotten() end)
    if okR and rotten then return 0 end
    local okP, poison = pcall(function() return item:getPoisonPower() end)
    if okP and tonumber(poison) and poison > 0 then return 0 end
    if LWS.DOG_FOOD[LWS.typeOf(item)] then return 1 end
    local ok, hc = pcall(function() return item:getHungChange() end)
    hc = ok and tonumber(hc) or 0
    if hc >= 0 then return 0 end
    return math.min(1, 0.15 + (-hc) * 2)
end

-- ------------------------------------------------------------- pet animation
-- Companion Dogs' animation nodes, renamed (AnimSets/raccoon/*/lws*.xml, made by
-- tools/import_pets.py). Each needs a variable only our pets have. Their
-- measured gait scales: the walk clip at 0.939 matches the body's speed (the
-- vanilla 1.20 slid the feet), the run clip at 1.0.
LWS.PET_WALK_SCALE, LWS.PET_RUN_SCALE = 0.939, 1.0
LWS.PET_WALK_SPEED, LWS.PET_RUN_SPEED = 6.03, 3.82   -- animalSpeed while walking / running
LWS.PET_IDLE_VARS = { "lwsIdle2", "lwsIdle3", "lwsSniff" }
-- cats only (the clips are only in the cat model): sit down, sit, groom while sitting
LWS.CAT_GROOM_VARS = { "lwsSitGroom", "lwsSitGroom2" }
-- what a pet says, by kind (sounds: tools/import_pets.py)
LWS.PET_VOICE = {
    dog = { speak = "LWSPetBark", hungry = "LWSPetWhine", eat = "LWSPetEat", happy = "LWSPetHappy", scared = "LWSPetWhine" },
    cat = { speak = "LWSPetMeow", hungry = "LWSPetMeow", eat = "LWSPetPurr", happy = "LWSPetPurr", scared = "LWSPetHiss" },
    -- 1.3.0: Horse Mod's own sounds (they exist only with Horse Mod)
    horse = { speak = "HorseIdleSnort", hungry = "HorseStressed", eat = "HorseEatingGrass", happy = "HorseMountSnort", scared = "HorseStressed" },
    -- 1.8.0: the red-glowing buck -- the game's own buck voices
    deer = { speak = "AnimalVoiceBuckIdle", hungry = "AnimalVoiceBuckStressed", eat = "AnimalVoiceBuckIdle", happy = "AnimalVoiceBuckIdle", scared = "AnimalVoiceBuckStressed" },
    foal = { speak = "HorseIdleSnort", hungry = "HorseStressed", eat = "HorseEatingGrass", happy = "HorseIdleSnort", scared = "HorseStressed" },
}
-- 1.3.0 (owner 2026-12-04): horse pets are REAL Horse Mod animals (its types,
-- so it does the riding); "and real horses must not spawn on the server" -- so
-- every horse in the world counts as a pet here: the sweep deletes any that is
-- not an out pet, the menus / protection treat them as pets.
LWS.HORSE_TYPES = { stallion = true, mare = true, filly = true }
function LWS.isHorseKind(kind) return kind == "horse" or kind == "foal" end
-- 1.8.0: a big animal (horse, buck) stands and follows farther off, and keeps
-- its own walk / idle animations (ours are for the raccoon-rigged dogs / cats)
function LWS.isBigKind(kind) return kind == "deer" or LWS.isHorseKind(kind) end
LWS.BUCK_TYPE = "lwspet_buck"

-- 1.5.4 (owner 2026-12-09: "a grown horse +5 percent per fruit, a foal +10"):
-- a horse pet eats FRUIT only (vanilla FoodType Fruits / Berry), each one the
-- same amount (sandbox HorseFruitFood / FoalFruitFood, in percent)
LWS.FRUIT_TYPES = { Fruits = true, Berry = true }
function LWS.isFruit(item)
    local ok, ft = pcall(function() return item:getFoodType() end)
    return ok and ft ~= nil and LWS.FRUIT_TYPES[tostring(ft)] == true
end
local function lwsSv(name, def)
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local v = sv and tonumber(sv[name])
    if v == nil then return def end
    return v
end
LWS.sv = lwsSv
function LWS.horseFoodValue(item, kind)
    if not item then return 0 end
    local okF, isFood = pcall(function() return instanceof(item, "Food") end)
    if not okF or not isFood then return 0 end
    local okR, rotten = pcall(function() return item:isRotten() end)
    if okR and rotten then return 0 end
    local okP, poison = pcall(function() return item:getPoisonPower() end)
    if okP and tonumber(poison) and poison > 0 then return 0 end
    if not LWS.isFruit(item) then return 0 end
    local pct = kind == "foal" and lwsSv("FoalFruitFood", 10) or lwsSv("HorseFruitFood", 5)
    return math.max(0, math.min(1, pct / 100))
end
-- 1.8.0: the buck eats plants -- fruit, berries, vegetables, greens
LWS.DEER_FOOD = { Fruits = true, Berry = true, Vegetables = true, Greens = true }
function LWS.deerFoodValue(item)
    local v = LWS.petFoodValue(item)
    if v <= 0 then return 0 end
    local ok, ft = pcall(function() return item:getFoodType() end)
    return ok and ft ~= nil and LWS.DEER_FOOD[tostring(ft)] == true and v or 0
end
-- what this pet (kind) gets from this item: horses fruit only, dogs / cats as before
function LWS.petFoodFor(item, kind)
    if kind == "deer" then return LWS.deerFoodValue(item) end
    if LWS.isHorseKind(kind) then return LWS.horseFoodValue(item, kind) end
    return LWS.petFoodValue(item)
end
-- the grown horse of a foal piece's breed (catalog), or nil
function LWS.adultOf(foalPiece)
    local f = LWS.PIECE and LWS.PIECE[tostring(foalPiece)]
    if not f or not f.pet or f.pet.kind ~= "foal" then return nil end
    for _, c in ipairs(LWS.CATALOG or {}) do
        if c.pet and c.pet.kind == "horse" and c.pet.breed == f.pet.breed then return c end
    end
    return nil
end
-- 1.3.1: can this piece be used in this game? (a horse needs Horse Mod's animal types)
function LWS.pieceAvailable(pieceId)
    local c = LWS.PIECE and LWS.PIECE[tostring(pieceId)]
    if not (c and c.pet and c.pet.mod == "HorseMod") then return true end
    return AnimalDefinitions ~= nil and AnimalDefinitions.animals ~= nil and AnimalDefinitions.animals["stallion"] ~= nil
end
function LWS.petKind(pieceId)
    local c = LWS.PIECE[tostring(pieceId)]
    return c and c.pet and c.pet.kind or "dog"
end
-- 0.7.6: callers pass any character (OnWeaponHitCharacter gives zombies and
-- players too). Calling getAnimalType on one of those logs an exception even
-- inside pcall (on every client near the hit and the server), so: IsoAnimal
-- only, and only when the method is there.
function LWS.isAnimal(obj)
    if obj == nil then return false end
    if instanceof then
        local ok, yes = pcall(instanceof, obj, "IsoAnimal")
        if ok and not yes then return false end
    end
    return obj.getAnimalType ~= nil
end
-- 0.7.13 (owner: "มันขึ้นว่าสัตว์เลี้ยงของคนอื่น ... ทั้งๆที่หมาคือของเรา"): an animal's
-- online id from Java (getOnlineID) and the same id sent over the network
-- may not be the same Lua number type, so `==` said "not the same" for one
-- id; both are compared as whole-number text
local function idKey(v)
    if v == nil then return nil end
    local n = tonumber(v)
    if n then return string.format("%d", math.floor(n + 0.5)) end
    return tostring(v)
end
LWS.idKey = idKey
function LWS.sameId(a, b)
    local ka, kb = idKey(a), idKey(b)
    return ka ~= nil and ka == kb
end

function LWS.isPetAnimal(animal)
    if not LWS.isAnimal(animal) then return false end
    local ok, t = pcall(function() return animal:getAnimalType() end)
    if not ok or t == nil then return false end
    t = tostring(t)
    return t:sub(1, 7) == "lwspet_" or LWS.HORSE_TYPES[t] == true
end
function LWS.isHorseAnimal(animal)
    if not LWS.isAnimal(animal) then return false end
    local ok, t = pcall(function() return animal:getAnimalType() end)
    return ok and t ~= nil and LWS.HORSE_TYPES[tostring(t)] == true
end
function LWS.isBuckAnimal(animal)
    if not LWS.isAnimal(animal) then return false end
    local ok, t = pcall(function() return animal:getAnimalType() end)
    return ok and tostring(t) == LWS.BUCK_TYPE
end
-- the variables every copy of a pet needs (server, single player and each client)
function LWS.petBaseVars(animal)
    pcall(function()
        animal:setVariable("lwsPet", true)
        animal:setVariable("lwsWalkScale", LWS.PET_WALK_SCALE)
        animal:setVariable("lwsRunScale", LWS.PET_RUN_SCALE)
    end)
    LWS.petProtect(animal)
end

-- Owner, 2026-10-24: pets ran off when someone fired a gun, and could be shot.
-- Every copy of a pet (the server's AND each client's -- in multiplayer the
-- shooter's own game decides a hit) is made unhurtable, and its fear is reset
-- (LWS_Pets.lua calls LWS.petCalm every tick). The B42 animal API is not
-- documented: only methods the animal really has are called (a missing one
-- logs "Object tried to call nil" even inside pcall), and which ones exist is
-- written to console.txt once.
LWS.PET_PROTECT = { "setIsInvincible", "setInvulnerable", "setGodMod", "setAvoidDamage", "setNoDamage" }
LWS.PET_CALM = { { "setStress", 0 }, { "setStressLevel", 0 }, { "setFear", 0 },
                 { "setAlerted", false }, { "setIsAlerted", false }, { "setPanic", false } }
LWS.PET_CALM_BEHAVIOR = { { "setFleeing", false }, { "setIsFleeing", false }, { "setPanic", false } }
local apiLogged = false
local function logApi(animal)
    if apiLogged then return end
    apiLogged = true
    local have = {}
    for _, m in ipairs(LWS.PET_PROTECT) do if animal[m] then have[#have + 1] = m end end
    for _, c in ipairs(LWS.PET_CALM) do if animal[c[1]] then have[#have + 1] = c[1] end end
    local b
    if animal.getBehavior then pcall(function() b = animal:getBehavior() end) end
    for _, c in ipairs(LWS.PET_CALM_BEHAVIOR) do if b and b[c[1]] then have[#have + 1] = "behavior:" .. c[1] end end
    LWS.log("Pets", "pet protection / calm methods found on the animal: %s", #have > 0 and table.concat(have, ", ") or "NONE")
end
function LWS.petProtect(animal)
    if not animal then return end
    logApi(animal)
    for _, m in ipairs(LWS.PET_PROTECT) do
        local f = animal[m]
        if f then pcall(f, animal, true) end
    end
end
function LWS.petCalm(animal)
    if not animal then return end
    for _, c in ipairs(LWS.PET_CALM) do
        local f = animal[c[1]]
        if f then pcall(f, animal, c[2]) end
    end
    local b
    if animal.getBehavior then pcall(function() b = animal:getBehavior() end) end
    if b then
        for _, c in ipairs(LWS.PET_CALM_BEHAVIOR) do
            local f = b[c[1]]
            if f then pcall(f, b, c[2]) end
        end
    end
end

-- ------------------------------------------------------------- owner
-- One key per owner. Now: the account name in multiplayer, the save itself
-- in single player (a new character in the same save gets the wardrobe
-- back). Later: a Discord account -- LWS.ownerKey is the only place that
-- will change (owner, 2026-10-20: "ในอนาคตจะเป็นบัญชีดิสคอร์ด").
function LWS.ownerKey(player)
    if not player then return nil end
    if (isServer and isServer()) or (isClient and isClient()) then
        local ok, u = pcall(function() return player:getUsername() end)
        if ok and u and u ~= "" then return "u:" .. tostring(u) end
        return nil
    end
    return "sp:local"
end

-- The game's access level only (never -debug): what a multiplayer server trusts.
function LWS.hasAdminAccess(player)
    if not player then return false end
    local ok, a = pcall(function() return player:isAccessLevel("admin") end)
    if ok and a then return true end
    local ok2, lvl = pcall(function() return player:getAccessLevel() end)
    lvl = ok2 and lvl and tostring(lvl):lower() or "none"
    if lvl == "admin" or lvl == "moderator" or lvl == "overseer" then return true end
    if isClient and isClient() and isAdmin then
        local ok3, me = pcall(isAdmin)
        if ok3 and me then return true end
    end
    return false
end

-- Admin tools (the Give tab, the debug menu, Admin* commands): admins, and a game
-- started with -debug (owner, 2026-10-24: "เห็นเฉพาะแอดมินหรือคนเปิด -debug").
-- Single player without -debug is no longer an admin. On a multiplayer server
-- isDebugEnabled() is the SERVER's -debug: a client's own -debug shows the tab on
-- that client, but the server still asks for the access level.
function LWS.isAdmin(player)
    if not player then return false end
    if isDebugEnabled and isDebugEnabled() then return true end
    return LWS.hasAdminAccess(player)
end

-- ------------------------------------------------------------- texts
function LWS.T(key, ...)
    local ok, s = pcall(getText, key, ...)
    if ok and s and s ~= key then return s end
    return key
end
function LWS.slotName(slot) return LWS.T("IGUI_LWS_Slot_" .. tostring(slot)) end
function LWS.pieceName(pieceId)
    local c = LWS.PIECE[tostring(pieceId)]
    if c and c.pet then return LWS.T("IGUI_LWS_PetName_" .. tostring(pieceId)) end
    local key = LWS.MODULE .. "." .. tostring(pieceId)
    local ok, it = pcall(function() return getScriptManager():FindItem(key) end)
    if ok and it then
        local ok2, n = pcall(function() return it:getDisplayName() end)
        if ok2 and n and n ~= "" then return tostring(n) end
    end
    return tostring(pieceId)
end

-- ------------------------------------------------------------- network
-- In single player the client and the server are the same Lua state: the
-- calls go straight to the other side (no network).
local function mp() return (isServer and isServer()) or (isClient and isClient()) end
function LWS.toServer(player, command, args)
    args = args or {}
    if isClient and isClient() then
        sendClientCommand(player, LWS.NET, command, args)
    elseif LWS.Server and LWS.Server.handle then
        LWS.Server.handle(player, command, args)
    else
        LWS.logOnce("noserver", "Net", "no server side loaded: %s dropped", tostring(command))
    end
end
function LWS.toClient(player, command, args)
    args = args or {}
    if isServer and isServer() then
        sendServerCommand(player, LWS.NET, command, args)
    elseif not mp() and LWS.Client and LWS.Client.handle then
        LWS.Client.handle(command, args)
    end
end

-- ------------------------------------------------------------- picture only
-- A fashion piece must do nothing to the body (owner, 2026-11-08): no warmth,
-- no wind / water cover, no bite / scratch / bullet defence, no speed or
-- comfort change. The item script already says so; this sets it again on the
-- real item in case the game fills in a value from the clothing model, and
-- the console shows what the item reported before and after (once a session).
LWS.PLAIN_STATS = {
    { "setInsulation", 0, "getInsulation" },
    { "setWindresistance", 0, "getWindresistance" },
    { "setWaterResistance", 0, "getWaterResistance" },
    { "setBiteDefense", 0, "getBiteDefense" },
    { "setScratchDefense", 0, "getScratchDefense" },
    { "setBulletDefense", 0, "getBulletDefense" },
    { "setNeckProtectionModifier", 0, "getNeckProtectionModifier" },
    { "setCorpseSicknessDefense", 0, "getCorpseSicknessDefense" },
    { "setDiscomfortModifier", 0, "getDiscomfortModifier" },
    { "setRunSpeedModifier", 1, "getRunSpeedModifier" },
    { "setCombatSpeedModifier", 1, "getCombatSpeedModifier" },
    { "setActualWeight", 0, "getActualWeight" },
    { "setWeight", 0, "getWeight" },
}
local function readStats(item)
    local parts = {}
    for _, s in ipairs(LWS.PLAIN_STATS) do
        local get = item[s[3]]
        if get then
            local ok, v = pcall(get, item)
            if ok and v ~= nil then parts[#parts + 1] = s[3]:sub(4) .. "=" .. tostring(v) end
        end
    end
    return table.concat(parts, " ")
end
function LWS.plainClothes(item, where)
    if not item then return end
    local first = not LWS.logSeen["plainclothes"]
    local before = first and readStats(item) or nil
    local missing = {}
    for _, s in ipairs(LWS.PLAIN_STATS) do
        local set = item[s[1]]
        if set then
            local ok = pcall(set, item, s[2])
            if not ok then missing[#missing + 1] = s[1] .. "(failed)" end
        else
            missing[#missing + 1] = s[1]
        end
    end
    if first then
        local t = item.getFullType and item:getFullType() or "?"
        LWS.logOnce("plainclothes", "Core", "fashion %s made picture-only (%s). before: %s | after: %s | no setter: %s",
            tostring(t), tostring(where), before, readStats(item),
            #missing > 0 and table.concat(missing, ", ") or "none")
    end
end

return LWS
