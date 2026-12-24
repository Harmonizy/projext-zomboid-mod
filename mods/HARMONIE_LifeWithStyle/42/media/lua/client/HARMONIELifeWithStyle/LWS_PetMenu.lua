--[[
    HARMONIE - Life With Style : the pet's right-click menu (client)

    Owner, 2026-10-23 (in-game test of 0.6.0): "Animal info" threw in
    ISAnimalUI (no avatar definition for our animals), "Pet" made the
    character stroke the air, "Pick up" put the pet in the inventory, and
    "Kill" must not exist. "ปิดการคลิกขวานี้ของ vanilla ไปเลย หรือแทนที่ ...
    ลูบ / ให้อาหาร / คำสั่ง: ตามมา อยู่ตรงนี้ มานี่ ส่งเสียงร้อง / เก็บ".

      * vanilla's animal menu (AnimalContextMenu.doMenu), the interact key
        on an animal (ContextualActionHandlers.AnimalsInteraction), picking
        up and the animal info window are switched off for OUR pets only --
        every other animal keeps them (the way Companion Dogs does it);
      * our menu instead, on the pet (OnClickedAnimalForContext) and
        anywhere for the owner's own pet out (LWS_Window.lua):
          Pet          -- anyone may; our own timed action with the raccoon
                          petting pose the dog / cat skeleton is rigged to
          Feed         -- the food you carry, and what a pet eats
          Orders       -- Follow / Stay, Come here, Speak
          Put away     -- back into the wardrobe
]]--

require "TimedActions/ISBaseTimedAction"
require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Client"

LWS.PetMenu = LWS.PetMenu or {}
local PM = LWS.PetMenu
local C = LWS.Client
local T = LWS.T
local log = function(...) LWS.log("PetMenu", ...) end

local function mp() return (isClient and isClient()) or (isServer and isServer()) end

-- my own pet out (the one the wardrobe says), or nil
function PM.isMine(animal)
    local pet = C.pet or {}
    if not pet.out or not animal or not LWS.isPetAnimal(animal) then return false end
    if not mp() then return true end   -- single player: the only pet there is
    -- the same object the ground menu finds by the id (getAnimal) = mine
    local found = PM.myAnimal()
    if found ~= nil and found == animal then return true end
    local ok, id = pcall(function() return animal:getOnlineID() end)
    if ok and LWS.sameId(id, pet.id) then return true end
    LWS.logOnce("notmine:" .. tostring(id) .. ":" .. tostring(pet.id), "PetMenu", "clicked pet animal id %s (%s) is not mine (my pet id %s, %s)",
        tostring(id), type(id), tostring(pet.id), type(pet.id))
    return false
end

-- the animal of my pet out, near me (for the petting action from the menu anywhere)
function PM.myAnimal()
    local pet = C.pet or {}
    if not pet.out then return nil end
    if mp() and pet.id and getAnimal then return getAnimal(pet.id) end
    local cell = getCell and getCell()
    local list = cell and cell:getAnimals()
    for i = 0, (list and list:size() or 0) - 1 do
        local a = list:get(i)
        if a and LWS.isPetAnimal(a) then return a end
    end
    return nil
end

-- ------------------------------------------------------------- petting
ISLWSPetAnimal = ISBaseTimedAction:derive("ISLWSPetAnimal")

function ISLWSPetAnimal:isValid()
    local ok, v = pcall(function() return self.animal:isExistInTheWorld() end)
    return ok and v == true
end

function ISLWSPetAnimal:waitToStart()
    pcall(function() self.character:faceThisObject(self.animal) end)
    return self.character:shouldBeTurning()
end

function ISLWSPetAnimal:update()
    pcall(function() self.character:faceThisObject(self.animal) end)
end

PM.PET_REACH = 1.8
function ISLWSPetAnimal:start()
    -- 0.7.12: the pet moved off while we walked over: walk to it again (once)
    local ok, d = pcall(function()
        local dx, dy = self.animal:getX() - self.character:getX(), self.animal:getY() - self.character:getY()
        return math.sqrt(dx * dx + dy * dy)
    end)
    if ok and d > PM.PET_REACH then
        log("petting: the pet is %.1f tiles away%s", d, self.retried and " again -- given up" or " -- walking to it again")
        if not self.retried then PM.retryPet = { player = self.character, animal = self.animal } end
        pcall(function() self:forceStop() end)
        return
    end
    -- the vanilla petting animation needs the pose of the animal's skeleton:
    -- ours are rigged to the raccoon one (Companion Dogs' finding)
    pcall(function()
        self:setOverrideHandModels(nil, nil)
        self.character:setVariable("AnimalSizeX", 0.01)
        self.character:setVariable("AnimalSizeY", 0.5)
        self.character:setVariable("animal", LWS.isBuckAnimal(self.animal) and "ram" or "raccoonboar")
        self.character:setVariable("petanimal", true)
        self.character:faceThisObject(self.animal)
    end)
    local id
    pcall(function() id = self.animal:getOnlineID() end)
    C.send("PetPet", { id = id })
    log("petting %s", tostring(id))
end

local function stopPose(self)
    pcall(function() self.character:setVariable("petanimal", false) end)
end
function ISLWSPetAnimal:stop() stopPose(self); ISBaseTimedAction.stop(self) end
function ISLWSPetAnimal:perform() stopPose(self); ISBaseTimedAction.perform(self) end
-- no complete(): a timed action with one is synced to the server as a net
-- action, which a dedicated server (no client Lua) rejects -- Companion Dogs' note

function ISLWSPetAnimal:new(character, animal)
    local o = ISBaseTimedAction.new(self, character)
    o.animal = animal
    o.maxTime = character:isTimedActionInstant() and 1 or 220
    o.stopOnWalk = true
    o.stopOnRun = true
    return o
end

-- my pet is out with an empty belly (and hunger is on in the sandbox)
function PM.starving()
    local pet = C.pet or {}
    return pet.hungerOn == true and pet.out == true and (tonumber(pet.hunger) or 1) <= 0
end

function PM.pet(player, animal, retried)
    if not player or not animal then return end
    -- 1.5.6 (owner 2026-12-10: "if the food is 0, no stroking"): my starving
    -- pet can not be stroked (menus grey it; this catches every other way in)
    if PM.starving() and PM.isMine and PM.isMine(animal) then
        LWS.logOnce("pm:hungrystroke", "PetMenu", "stroking refused: my pet is starving (logged once)")
        C.say(T("IGUI_LWS_PetHungryNoStroke"))
        return
    end
    local sq = animal:getSquare()
    if not sq then return end
    -- 0.7.12: the pet stands still while we walk over (server PetHold)
    local id
    pcall(function() id = animal:getOnlineID() end)
    C.send("PetHold", { id = id })
    -- 1.3.0: a horse is stroked the vanilla way, which Horse Mod gives the
    -- horse poses (also from the saddle); the server is told it was petted
    if LWS.isHorseAnimal(animal) and AnimalContextMenu and AnimalContextMenu.onPetAnimal then
        local ok, err = pcall(AnimalContextMenu.onPetAnimal, animal, player)
        if ok then C.send("PetPet", { id = id }) end
        log("petting a horse %s%s", tostring(id), ok and "" or (" FAILED: " .. tostring(err)))
        return
    end
    if luautils.walkAdj(player, sq) then
        local a = ISLWSPetAnimal:new(player, animal)
        a.retried = retried == true
        ISTimedActionQueue.add(a)
    end
end

-- ------------------------------------------------------------- come first, then act
-- 0.7.11 (owner, 2026-11-06: "คลิกขวาที่สัตว์เลี้ยงแล้วไม่มี action สัตว์เลี้ยงขึ้นมา ...
-- คลิกขวาที่พื้นให้สัตว์เลี้ยงวิ่งมาหาในจุดที่ทำ action ได้ แล้วค่อยทำ action"): the
-- small animal is easy to miss with the mouse, so every action works from
-- the ground menu: the pet is called over (PetCome), and the action starts
-- once it is within COME_NEAR tiles (or at once when it already is).
PM.COME_NEAR = 3
PM.COME_WAIT_MS = 15000
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function distTo(a, p)
    local ok, d = pcall(function()
        local dx, dy = a:getX() - p:getX(), a:getY() - p:getY()
        return math.sqrt(dx * dx + dy * dy)
    end)
    return ok and d or 999
end

function PM.comeThen(player, what, fn)
    local a = PM.myAnimal()
    if a and distTo(a, player) <= PM.COME_NEAR then
        log("menu: %s (the pet is already here)", what)
        fn(player, a)
        return
    end
    local pet = C.pet or {}
    if pet.commands == false then
        -- orders are off in sandbox: walk to it instead (if it is loaded)
        log("menu: %s -- orders are off, walking to the pet", what)
        if a then fn(player, a) else C.say(T("IGUI_LWS_PetTooFar")) end
        return
    end
    C.petCome()
    PM.pending = { player = player, what = what, fn = fn, untilMs = nowMs() + PM.COME_WAIT_MS }
    log("menu: %s -- the pet is called over first", what)
    C.say(T("IGUI_LWS_PetComing"))
end

function PM.pendingTick()
    local rp = PM.retryPet
    if rp then
        PM.retryPet = nil
        PM.pet(rp.player, rp.animal, true)
    end
    local pd = PM.pending
    if not pd then return end
    local a = PM.myAnimal()
    if a and distTo(a, pd.player) <= PM.COME_NEAR then
        PM.pending = nil
        log("menu: the pet came -- %s now", pd.what)
        local ok, err = pcall(pd.fn, pd.player, a)
        if not ok then log("menu: %s FAILED: %s", pd.what, tostring(err)) end
    elseif nowMs() > pd.untilMs then
        PM.pending = nil
        log("menu: the pet did not come within %d s -- %s cancelled", math.floor(PM.COME_WAIT_MS / 1000), pd.what)
        C.say(T("IGUI_LWS_PetDidNotCome"))
    end
end

-- ------------------------------------------------------------- the menu
local function tip(text)
    local t = ISWorldObjectContextMenu and ISWorldObjectContextMenu.addToolTip and ISWorldObjectContextMenu.addToolTip()
    if not t then t = ISToolTip:new(); t:initialise() end
    t.description = text
    return t
end

-- context: the menu; player; animal: the pet clicked (nil = from anywhere, my pet)
-- once per menu: the pet and the ground right-click both fire. 0.7.12: the
-- game REUSES one context menu object for every right-click, so a flag on
-- it stayed set after the first menu and the pet menu never showed again
-- (owner: "พอลูบเสร็จ การคลิกขวาจะหายไปเลย"); look for our option instead --
-- the option list is cleared each time
local function hasPetMenu(context)
    for _, o in pairs(context.options or {}) do
        if type(o) == "table" and o.lwsPetMenu then return true end
    end
    return false
end
PM.hasPetMenu = hasPetMenu

function PM.build(context, player, animal)
    if hasPetMenu(context) then return end
    local fromGround = animal == nil
    local mine = fromGround or PM.isMine(animal)
    local pet = C.pet or {}
    -- 1.5.11: a pet put away: right-click anywhere calls it out
    if fromGround and pet.away and pet.piece then
        local o = context:addOption(T("IGUI_LWS_PetCallOutMenu", LWS.pieceName(pet.piece)), player, function()
            log("menu: call the pet out")
            C.petOut()
        end)
        if o then o.lwsPetMenu = true; o.toolTip = tip(T("IGUI_LWS_PetCallOutTip")) end
        return
    end
    if mine and not pet.out then
        LWS.logOnce("petmenu:none:" .. tostring(pet.piece), "PetMenu", "no pet menu: no pet out (piece %s, state %s)",
            tostring(pet.piece), pet.out == nil and "not received yet" or "out = false")
        -- 0.7.14: a pet piece is worn -- the state may be old: ask again (5 s apart)
        if pet.piece and nowMs() - (PM.askedAt or 0) > 5000 then
            PM.askedAt = nowMs()
            log("asking the server for the pet state again")
            C.send("PetStateAsk", {})
        end
        return
    end
    animal = animal or PM.myAnimal()
    local name = mine and pet.piece and LWS.pieceName(pet.piece) or T("IGUI_LWS_PetSomeone")
    local opt = context:addOption(T("IGUI_LWS_Menu_Pet", name), player, nil)
    if opt then opt.lwsPetMenu = true end
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(opt, sub)
    -- pet (anyone)
    if fromGround or mine then
        -- my pet: it comes over first, wherever it is (0.7.11)
        local so = sub:addOption(T("IGUI_LWS_PetStroke"), player, function(p) PM.comeThen(p, "pet it", PM.pet) end)
        -- 1.5.6 (owner: "food at 0 -- no stroking")
        if mine and PM.starving() then so.notAvailable = true; so.toolTip = tip(T("IGUI_LWS_PetHungryNoStroke")) end
    else
        local po = sub:addOption(T("IGUI_LWS_PetStroke"), player, function(p) PM.pet(p, animal) end)
        if not animal then po.notAvailable = true; po.toolTip = tip(T("IGUI_LWS_PetTooFar")) end
    end
    if not mine then return end
    -- 1.5.4: a horse: Ride / Get off (Horse Mod's riding, our words)
    if animal and LWS.isHorseAnimal(animal) and LWS.HorseClient and LWS.HorseClient.addRideOptions then
        local ok, err = pcall(LWS.HorseClient.addRideOptions, sub, player, animal, tip)
        if not ok then LWS.logOnce("petmenu:ride", "PetMenu", "ride options FAILED: %s", tostring(err)) end
        -- 1.5.6: Horse Mod's gear (saddle, reins, saddlebags): one Put on / Take off line each, here
        if pet.kind ~= "foal" and LWS.HorseClient.addGearOptions then
            local okG, errG = pcall(LWS.HorseClient.addGearOptions, sub, player, animal, tip)
            if not okG then LWS.logOnce("petmenu:gear", "PetMenu", "gear lines FAILED: %s", tostring(errG)) end
        end
    end
    -- feed
    if pet.feeding ~= false then
        local fo = sub:addOption(T("IGUI_LWS_PetFeed"), player, nil)
        local fsub = ISContextMenu:getNew(sub)
        sub:addSubMenu(fo, fsub)
        local info = fsub:addOption(T("IGUI_LWS_PetFoodWhat"), nil, nil)
        info.notAvailable = true
        local horseKind = LWS.isHorseKind and LWS.isHorseKind(pet.kind)
        -- 1.5.4: a horse eats fruit only, the same amount each (sandbox)
        if horseKind then
            local pct = pet.kind == "foal" and (LWS.sv and LWS.sv("FoalFruitFood", 10) or 10) or (LWS.sv and LWS.sv("HorseFruitFood", 5) or 5)
            info.toolTip = tip(T("IGUI_LWS_HorseFoodInfo", tostring(math.floor(pct + 0.5))))
        else
            info.toolTip = tip(T(pet.kind == "deer" and "IGUI_LWS_DeerFoodInfo" or "IGUI_LWS_PetFoodInfo"))
        end
        local foods = C.petFoods(pet.kind)
        if #foods == 0 then
            local o = fsub:addOption(T(horseKind and "IGUI_LWS_Msg_HorseNoFruit" or (pet.kind == "deer" and "IGUI_LWS_Msg_DeerNoPlant" or "IGUI_LWS_Msg_PetNoFood")), nil, nil)
            o.notAvailable = true
        end
        for i = 1, math.min(10, #foods) do
            local f = foods[i]
            fsub:addOption(f.name .. " (" .. f.n .. ")  +" .. math.floor(f.value * 100 + 0.5) .. "%", player,
                function(p) PM.comeThen(p, "feed " .. tostring(f.type), function() C.petFeed(f.type) end) end)
        end
    end
    -- 1.5.4: a foal grows up after its days out -- progress, then "Grow up"
    if pet.kind == "foal" and tonumber(pet.growNeed) then
        local have, need = tonumber(pet.growH) or 0, tonumber(pet.growNeed)
        if have >= need then
            sub:addOption(T("IGUI_LWS_FoalGrow"), player, function()
                log("menu: grow the foal up")
                C.petGrow()
            end)
        else
            local o = sub:addOption(T("IGUI_LWS_FoalGrowing", string.format("%.1f", have / 24), string.format("%.0f", need / 24)), nil, nil)
            o.notAvailable = true
            o.toolTip = tip(T("IGUI_LWS_FoalGrowTip", string.format("%.0f", need / 24)))
        end
    end
    -- orders
    if pet.commands ~= false then
        local co = sub:addOption(T("IGUI_LWS_PetOrders"), player, nil)
        local csub = ISContextMenu:getNew(sub)
        sub:addSubMenu(co, csub)
        local f = csub:addOption(T("IGUI_LWS_PetFollow"), player, function() C.petMode("follow") end)
        local s = csub:addOption(T("IGUI_LWS_PetStay"), player, function() C.petMode("stay") end)
        if pet.mode == "stay" then s.notAvailable = true else f.notAvailable = true end
        csub:addOption(T("IGUI_LWS_PetCome"), player, function() C.petCome() end)
        csub:addOption(T("IGUI_LWS_PetSpeak"), player, function() C.petSpeak() end)
    end
    -- put away
    -- 1.5.11: put away keeps it in the Pet slot; taking it off is in the window
    local away = sub:addOption(T("IGUI_LWS_PetPutAway"), player, function()
        log("menu: put the pet away (it stays in the Pet slot)")
        C.petAway()
    end)
    if away then away.toolTip = tip(T("IGUI_LWS_PetPutAwayTip")) end
    sub:addOption(T("IGUI_LWS_OpenPet"), player, function(p)
        if LWSWindow and LWSWindow.open then
            -- 1.5.5: the Pets tab
            LWSWindow.open(p, "pets")
        end
    end)
end

-- 1.5.4 (owner 2026-12-09): the pet right-click has a sandbox switch, ON by
-- default (LifeWithStyle.RightClickPet); off = no pet menu (the window's Pet
-- box still has every button) and Horse Mod's own mount options stay
function PM.menuOn()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local v = sv and sv.RightClickPet
    if v == nil then return true end
    return v == true
end
-- our pet menu is there: Horse Mod's English Mount / Dismount on our horses go
function PM.tidy(context)
    if LWS.HorseClient and LWS.HorseClient.dropModOptions then pcall(LWS.HorseClient.dropModOptions, context) end
end

-- right-click on animals: ours get our menu
local function onClickedAnimals(playerNum, context, animals)
    local player = getSpecificPlayer(playerNum)
    if not player or type(animals) ~= "table" then return end
    if not PM.menuOn() then LWS.logOnce("petmenu:off", "PetMenu", "pet right-click is off (sandbox RightClickPet)"); return end
    for _, a in ipairs(animals) do
        if LWS.isPetAnimal(a) then
            local ok, err = pcall(PM.build, context, player, a)
            if not ok then LWS.logOnce("petmenuerr", "PetMenu", "pet menu FAILED: %s", tostring(err)) end
            PM.tidy(context)
            return
        end
    end
end

-- ------------------------------------------------------------- vanilla, off for our pets
function PM.installHooks()
    local n = 0
    if AnimalContextMenu and AnimalContextMenu.doMenu and not AnimalContextMenu.lwsWrapped then
        AnimalContextMenu.lwsWrapped = true
        local orig = AnimalContextMenu.doMenu
        AnimalContextMenu.doMenu = function(player, context, animal, test)
            if LWS.isPetAnimal(animal) then return end
            return orig(player, context, animal, test)
        end
        n = n + 1
    end
    if AnimalContextMenu and AnimalContextMenu.onPickupAnimal and not AnimalContextMenu.lwsPickupWrapped then
        AnimalContextMenu.lwsPickupWrapped = true
        local orig = AnimalContextMenu.onPickupAnimal
        AnimalContextMenu.onPickupAnimal = function(animal, chr, ...)
            if LWS.isPetAnimal(animal) then log("blocked picking up a pet"); return end
            return orig(animal, chr, ...)
        end
        n = n + 1
    end
    if AnimalContextMenu and AnimalContextMenu.onAnimalInfo and not AnimalContextMenu.lwsInfoWrapped then
        AnimalContextMenu.lwsInfoWrapped = true
        local orig = AnimalContextMenu.onAnimalInfo
        AnimalContextMenu.onAnimalInfo = function(animal, ...)
            if LWS.isPetAnimal(animal) then log("blocked the vanilla animal info of a pet"); return end
            return orig(animal, ...)
        end
        n = n + 1
    end
    if ContextualActionHandlers and ContextualActionHandlers.AnimalsInteraction and not ContextualActionHandlers.lwsWrapped then
        ContextualActionHandlers.lwsWrapped = true
        local orig = ContextualActionHandlers.AnimalsInteraction
        ContextualActionHandlers.AnimalsInteraction = function(action, playerObj, animal, ...)
            -- 1.3.1: a horse pet keeps the interact key -- Horse Mod mounts, dismounts
            -- and puts the gear in hand on with it (its own wrapper of this handler;
            -- someone else's horse is refused by LWS_HorseClient's mount check)
            if LWS.isPetAnimal(animal) and not LWS.isHorseAnimal(animal) then return end
            return orig(action, playerObj, animal, ...)
        end
        n = n + 1
    end
    log("vanilla animal actions switched off for pets: %d hooks%s", n, n < 4 and " (some vanilla functions not found)" or "")
end

if Events and not PM.registered then
    PM.registered = true
    if Events.OnClickedAnimalForContext then
        Events.OnClickedAnimalForContext.Add((HARMONIE_Ours or function(f) return f end)(onClickedAnimals, "LWS"))
    else
        log("no OnClickedAnimalForContext event -- the pet menu is only on the ground right-click")
    end
    if Events.OnGameStart then Events.OnGameStart.Add(PM.installHooks) end
    if Events.OnTick then
        Events.OnTick.Add(function()
            local ok, err = pcall(PM.pendingTick)
            if not ok then PM.pending = nil; LWS.logOnce("petpending", "PetMenu", "waiting for the pet FAILED: %s", tostring(err)) end
        end)
    end
end

return PM
