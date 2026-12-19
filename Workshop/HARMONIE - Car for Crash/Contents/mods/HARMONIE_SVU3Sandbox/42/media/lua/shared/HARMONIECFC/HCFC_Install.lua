--[[
    HARMONIE - Car for Crash 2.0: crafting a kit, putting it on a car, taking
    it off (shared rules; the real change happens in the timed actions'
    complete(), i.e. on the server in MP, the game in SP).

    Install (owner 2026-12-02):
      * the kit in the inventory (bags too) + a wrench, within reach of the
        car (H.REACH tiles), no skill;
      * the part is empty; SVU3's requireInstalled parts are on the car and
        its requireUninstalled parts are not;
      * the model must belong to the kit: same group, same tier, same look
        (Rusted kit -> Rusted model). Chains / racks: one model, the tier
        comes from the kit (stored as part modData tuning2.hcfcTier and its
        stat set right after tsarslib's install);
      * then tsarslib's own server install (ATA2Commands.installTuning:
        makes the part item, sets tuning2.model and runs SVU3's install
        complete, which reads the tier stats HCFC_Tuning put in the table).
    Remove: the part is ours and installed, a container on it is empty; the
    kit comes back when the part is at H.RETURN_AT condition or better,
    else it is scrap (owner left this to Claude). tsarslib's
    ATA2Commands.uninstallTuning undoes SVU3's effects (protection, power).
]]--

require "HARMONIECFC/HCFC_Data"
require "HARMONIECFC/HCFC_Session"

local H = HCFC
local log, logOnce = H.log, H.logOnce

H.REACH = 4          -- tiles from the car for the Install tab and the actions
H.LIST_RADIUS = 8    -- cars listed in the Install tab
H.RETURN_AT = 75     -- condition at which a removed part gives its kit back

local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end
local function scriptName(vehicle)
    local ok, n = pcall(function() return vehicle:getScript():getName() end)
    return ok and n or nil
end
H.scriptName = scriptName

function H.carTable(vehicle)
    local n = vehicle and scriptName(vehicle)
    local car = n and ATA2TuningTable and ATA2TuningTable[n]
    if type(car) == "table" and type(car.parts) == "table" then return car end
    return nil
end

-- 2.0.2 (owner 2026-12-04: kits made after 2.0 "would not go on the car"):
-- the reach is measured from the car's BODY, no longer from its centre. From
-- the centre, a long van / truck / trailer had its rear doors, trunk and
-- truck bed further than H.REACH: Install stayed grey there, and the walk to
-- the part's area could end out of reach, so the action stopped at once and
-- the kit stayed in the bag. Body = the script's extents around the car,
-- turned with it (getLocalPos); without them: centre minus half its length.
local function centreDist(player, vehicle)
    local ok, d = pcall(function()
        local dx, dy = vehicle:getX() - player:getX(), vehicle:getY() - player:getY()
        return math.sqrt(dx * dx + dy * dy)
    end)
    return ok and d or 999
end
local function halfSize(vehicle)
    local ok, hx, hz = pcall(function()
        local e = vehicle:getScript():getExtents()
        return e:x() / 2, e:z() / 2
    end)
    if ok and type(hx) == "number" and type(hz) == "number" and hx > 0 and hz > 0 then return hx, hz end
    return nil
end
local tmpVec
local function dist(player, vehicle)
    local c = centreDist(player, vehicle)
    if c >= 999 then return c end
    local hx, hz = halfSize(vehicle)
    if not hx then return c end
    local ok, d = pcall(function()
        tmpVec = tmpVec or Vector3f.new()
        local lp = vehicle:getLocalPos(player:getX(), player:getY(), vehicle:getZ(), tmpVec) or tmpVec
        local ox = math.max(0, math.abs(lp:x()) - hx)
        local oz = math.max(0, math.abs(lp:z()) - hz)
        return math.sqrt(ox * ox + oz * oz)
    end)
    -- a local position further than the centre distance is a wrong reading
    if ok and type(d) == "number" and d == d and d <= c + 0.01 then return d end
    logOnce("bodyDistFallback", "car body distance not readable (%s) -- using the centre minus half the car's length", tostring(d))
    return math.max(0, c - math.max(hx, hz))
end
H.dist = dist
H.centreDist = centreDist

-- cars near the player that SVU3 can upgrade, nearest first
function H.nearbyVehicles(player, radius)
    local out = {}
    if not player then return out end
    radius = radius or H.LIST_RADIUS
    -- 2.0.1 (owner's console 2026-12-03: "Object tried to call nil" at
    -- list:get(i) -- the cell's vehicle list has size() but no get() in the
    -- game, logged on every window refresh): read the squares around the
    -- player (sq:getVehicleContainer, every method tested first); one car
    -- covers several squares, so each is taken once.
    local seen = {}
    local function consider(v)
        if not v or seen[v] then return end
        seen[v] = true
        if H.carTable(v) then
            local d = dist(player, v)
            if d <= radius then out[#out + 1] = { vehicle = v, dist = d } end
        end
    end
    local cell = getCell and getCell()
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local r = math.ceil(radius)
    if cell and cell.getGridSquare then
        for x = px - r, px + r do
            for y = py - r, py + r do
                local sq = cell:getGridSquare(x, y, pz)
                local v = sq and sq.getVehicleContainer and sq:getVehicleContainer()
                if v then consider(v) end
            end
        end
    end
    local own = player.getVehicle and player:getVehicle()
    if own and H.carTable(own) then
        local found = false
        for _, e in ipairs(out) do if e.vehicle == own then found = true end end
        if not found then table.insert(out, 1, { vehicle = own, dist = 0 }) end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

-- the models of a part sorted by tier then name
function H.partModels(car, partId)
    local models = car and car.parts and car.parts[partId]
    local out = {}
    for name, info in pairs(models or {}) do
        if type(info) == "table" and type(info.install) == "table" then out[#out + 1] = name end
    end
    table.sort(out, function(a, b)
        local ta, tb = H.tierOf(partId, a) or 0, H.tierOf(partId, b) or 0
        if ta ~= tb then return ta < tb end
        return a < b
    end)
    return out
end

-- does this kit install that model?
function H.kitFits(partId, model, kitType)
    local k = H.parseKit(kitType)
    local g = H.groupOfPart(partId)
    if not k or not g or k.group ~= g then return false end
    if g == "decor" then
        return H.DECOR_PART[partId] == k.piece and H.isRusted(model) == k.rusted
    end
    if g == "chain" or g == "rack" or g == "rackLight" then return true end
    return H.tierOf(partId, model) == k.tier and H.isRusted(model) == k.rusted
end

-- the kit types this player carries that fit some model of the part
-- -> list of { kit, model, tier, rusted, count }
function H.installChoices(player, vehicle, partId)
    local car = H.carTable(vehicle)
    local out = {}
    if not car then return out end
    local g = H.groupOfPart(partId)
    if not g then return out end
    for _, model in ipairs(H.partModels(car, partId)) do
        if g == "chain" or g == "rack" or g == "rackLight" then
            local base = ({ chain = "Chain", rack = "Rack", rackLight = "RackLight" })[g]
            for t = 1, H.TIERS do
                local kit = H.fullType(H.kitId(base, t))
                local c = H.count(player, kit)
                if c > 0 then out[#out + 1] = { kit = kit, model = model, tier = t, rusted = false, count = c } end
            end
        else
            local kit = H.kitForModel(partId, model)
            local c = kit and H.count(player, kit) or 0
            if c > 0 then
                local k = H.parseKit(kit)
                out[#out + 1] = { kit = kit, model = model, tier = k.tier, rusted = k.rusted, count = c }
            end
        end
    end
    return out
end

local function partEmpty(vehicle, id)
    local p = vehicle:getPartById(id)
    return p == nil or p:getInventoryItem() == nil
end

-- -> ok, why (why = text key suffix IGUI_HSVU_No_<why>), arg
function H.checkInstall(player, vehicle, partId, model, kitType)
    if not player or not vehicle then return false, "NoCar" end
    local car = H.carTable(vehicle)
    local part = vehicle:getPartById(partId)
    local info = car and car.parts[partId] and car.parts[partId][model]
    if not part or type(info) ~= "table" then return false, "NoPart" end
    if dist(player, vehicle) > H.REACH + 0.5 then return false, "TooFar" end
    if part:getInventoryItem() then return false, "Occupied" end
    if not H.kitFits(partId, model, kitType) then return false, "WrongKit" end
    if H.count(player, kitType) < 1 then return false, "NoKit" end
    for _, slot in ipairs(H.INSTALL_TOOLS) do
        if not H.hasTool(player, slot) then return false, "NoTool", slot[1] end
    end
    local inst = info.install or {}
    for _, id in ipairs(inst.requireInstalled or {}) do
        if partEmpty(vehicle, id) then return false, "NeedPart", id end
    end
    for _, id in ipairs(inst.requireUninstalled or {}) do
        if not partEmpty(vehicle, id) then return false, "RemoveFirst", id end
    end
    return true
end

function H.checkUninstall(player, vehicle, partId)
    if not player or not vehicle then return false, "NoCar" end
    local part = vehicle:getPartById(partId)
    if not part or not H.groupOfPart(partId) then return false, "NoPart" end
    if dist(player, vehicle) > H.REACH + 0.5 then return false, "TooFar" end
    if not part:getInventoryItem() then return false, "Empty" end
    for _, slot in ipairs(H.INSTALL_TOOLS) do
        if not H.hasTool(player, slot) then return false, "NoTool", slot[1] end
    end
    local ok, amount = pcall(function() return part:getContainerContentAmount() end)
    if ok and tonumber(amount) and tonumber(amount) > 0.001 and part:getItemContainer() then return false, "NotEmpty" end
    -- another installed part that needs this one (e.g. an air scoop needs the hood)
    local car = H.carTable(vehicle)
    for otherId, models in pairs(car and car.parts or {}) do
        local other = vehicle:getPartById(otherId)
        local md = other and other:getInventoryItem() and other:getModData() and other:getModData().tuning2
        local info = md and md.model and models[md.model]
        for _, need in ipairs(info and info.install and info.install.requireInstalled or {}) do
            if need == partId then return false, "NeededBy", otherId end
        end
    end
    return true
end

-- what tier / model is on a part now -> model, tier, condition (nil when empty)
function H.installedOn(vehicle, partId)
    local part = vehicle and vehicle:getPartById(partId)
    if not part or not part:getInventoryItem() then return nil end
    local md = part:getModData() and part:getModData().tuning2 or {}
    local model = md.model
    local tier = H.tierOf(partId, model) or tonumber(md.hcfcTier)
    local okC, cond = pcall(function() return part:getCondition() end)
    return model, tier, okC and cond or nil
end

-- ------------------------------------------------------------ telling the player
-- 2.0.2: an install / remove that does not happen says why over the
-- player's head (before, it only went to the console and the kit just stayed
-- in the bag). The server sends it to that player; single player shows it.
H.NET = "HCFC"
local function readablePart(id) return (tostring(id or ""):gsub("^ATA2", ""):gsub("(%l)(%u)", "%1 %2")) end
function H.tuneText(ok, mode, why, arg, partId)
    if not getText then return nil end
    if ok then
        if mode == "uninstall" and why == "Scrapped" then return getText("IGUI_HCFC_TuneDone_scrapped", readablePart(partId)) end
        return getText(mode == "uninstall" and "IGUI_HCFC_TuneDone_uninstall" or "IGUI_HCFC_TuneDone_install", readablePart(partId))
    end
    local reason = getText("IGUI_HCFC_No_" .. tostring(why), readablePart(arg))
    return getText(mode == "uninstall" and "IGUI_HCFC_TuneStopped_uninstall" or "IGUI_HCFC_TuneStopped_install", reason)
end
function H.showTune(player, ok, mode, why, arg, partId)
    local text = H.tuneText(ok, mode, why, arg, partId)
    if not text or not player then return end
    -- 2.0.3 (owner 2026-12-04: "show it in the tab too -- with the tab open
    -- the text over the head is not seen"): the last one is kept for the
    -- Install tab's message bar (HARMONIE_SVU3_WindowCFC)
    H.lastTune = { text = text, ok = ok == true, at = getTimestampMs and getTimestampMs() or 0 }
    local shown = false
    if HaloTextHelper then
        local f = ok and HaloTextHelper.addGoodText or HaloTextHelper.addBadText
        if f then shown = pcall(f, player, text) end
        if not shown and HaloTextHelper.addText then shown = pcall(HaloTextHelper.addText, player, text) end
    end
    if not shown and player.Say then pcall(function() player:Say(text) end) end
end
function H.tellTune(player, ok, mode, why, arg, partId)
    if isServer and isServer() then
        if sendServerCommand and player then
            pcall(sendServerCommand, player, H.NET, "Tune", { ok = ok == true, mode = mode, why = why, arg = arg, part = partId })
        end
    else
        H.showTune(player, ok, mode, why, arg, partId)
    end
end

-- 2.1: a craft refused for its minigame session, said to the player
function H.showCraft(player, why)
    local ok, text = pcall(getText, "IGUI_HCFC_Session_" .. tostring(why))
    if not ok or not text then return end
    if H.tell then pcall(H.tell, player, text) end
end
function H.tellCraft(player, why)
    if isServer and isServer() then
        if sendServerCommand and player then pcall(sendServerCommand, player, H.NET, "Craft", { why = why }) end
    else
        H.showCraft(player, why)
    end
end

-- ------------------------------------------------------------ authority side
local function removeOne(player, fullType)
    local inv = player:getInventory()
    local it = inv:getFirstTypeRecurse(fullType)
    if not it then return false end
    local cont = it:getContainer()
    if cont then
        cont:DoRemoveItem(it)
        if isServer() and sendRemoveItemFromContainer then sendRemoveItemFromContainer(cont, it) end
    end
    return true
end
H.removeOne = removeOne

local function giveItem(player, fullType)
    local inv = player:getInventory()
    local it = inv:AddItem(fullType)
    if it and isServer() and sendAddItemToContainer then sendAddItemToContainer(inv, it) end
    return it
end

-- chains / racks: the tier's stat after tsarslib made the part item
local function applyKitTier(vehicle, part, tier)
    local g = H.groupOfPart(part:getId())
    local md = part:getModData()
    md.tuning2 = md.tuning2 or {}
    md.tuning2.hcfcTier = tier
    if g == "chain" then
        local mult = 1
        local t = SandboxVars and SandboxVars.HARMONIE_SVU3PartWear
        if t and tonumber(t.ProtectionDamageMultiplier) then mult = tonumber(t.ProtectionDamageMultiplier) end
        md.tuning2.protectionHealthDelta = H.WEAR[tier] * mult
    elseif g == "rack" or g == "rackLight" then
        local cap = H.CAPACITY[tier]
        local item = part:getInventoryItem()
        pcall(function() item:setMaxCapacity(cap) end)
        pcall(function() part:getItemContainer():setCapacity(cap) end)
        pcall(function() vehicle:transmitPartItem(part) end)
        log("rack %s set to capacity %d (tier %d) -- Inventory Tetris sizes its grid from it", part:getId(), cap, tier)
    end
    pcall(function() vehicle:transmitPartModData(part) end)
end

-- 2.0.4 (owner: "racks hold too little -- V 130 IV 80 III 60 II 40 I 20"):
-- a rack fitted before keeps its old capacity until the server sets the new
-- one. The Install tab asks (once a session per car part) for a rack whose
-- container is smaller than its tier's; the server checks and applies.
local function rackCap(part)
    local ok, c = pcall(function() return part:getItemContainer():getCapacity() end)
    return ok and tonumber(c) or nil
end
function H.rackNeedsFix(vehicle, partId)
    local part = vehicle and vehicle:getPartById(partId)
    local g = H.groupOfPart(partId)
    if not part or not (g == "rack" or g == "rackLight") or not part:getInventoryItem() then return false end
    local md = part:getModData() and part:getModData().tuning2
    local tier = md and tonumber(md.hcfcTier)
    local want = tier and H.CAPACITY[tier]
    local cap = rackCap(part)
    return want ~= nil and cap ~= nil and cap < want, tier, cap, want
end
function H.fixRack(player, vehicle, partId)
    local need, tier, cap, want = H.rackNeedsFix(vehicle, partId)
    if not need then return false end
    applyKitTier(vehicle, vehicle:getPartById(partId), tier)
    log("%s: rack %s on %s raised to the tier %d capacity %d (was %s)", nameOf(player), tostring(partId), tostring(scriptName(vehicle)), tier, want, tostring(cap))
    return true
end
H.rackAsked = {}
function H.requestRackFix(player, vehicle, partId)
    if not H.rackNeedsFix(vehicle, partId) then return end
    local id
    pcall(function() id = vehicle:getId() end)
    local key = tostring(id) .. ":" .. tostring(partId)
    if H.rackAsked[key] then return end
    H.rackAsked[key] = true
    if isClient and isClient() then
        if sendClientCommand then pcall(sendClientCommand, player, H.NET, "RackFix", { v = id, part = partId }) end
        log("asked the server to raise rack %s on car %s to its tier's capacity", tostring(partId), tostring(id))
    else
        H.fixRack(player, vehicle, partId)
    end
end
if Events and Events.OnClientCommand and not H.rackNetAdded then
    H.rackNetAdded = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= H.NET or command ~= "RackFix" or type(args) ~= "table" or not player then return end
        local ok, v = pcall(getVehicleById, tonumber(args.v))
        v = ok and v or nil
        if not v or not H.carTable(v) then log("%s: rack fix for car %s refused -- no such car", nameOf(player), tostring(args.v)); return end
        if dist(player, v) > H.LIST_RADIUS + 1 then log("%s: rack fix refused -- too far from the car", nameOf(player)); return end
        if not H.fixRack(player, v, tostring(args.part)) then log("%s: rack fix for %s: nothing to raise", nameOf(player), tostring(args.part)) end
    end)
end

-- 2.0.4 (owner: "engine power does not go up after an air scoop"): SVU3's
-- InstallComplete adds model.powerIncrease when the model is an engine
-- upgrade (tuning2.powerIncrease). If that did not happen, the same is done
-- here; the power before / after is logged either way.
local function enginePower(vehicle)
    local ok, p = pcall(function() return vehicle:getEnginePower() end)
    return ok and tonumber(p) or nil
end
local function checkEngine(player, vehicle, part, model, before)
    local car = H.carTable(vehicle)
    local info = car and car.parts[part:getId()] and car.parts[part:getId()][model]
    local add = info and tonumber(info.powerIncrease) or 0
    if add <= 0 then return end
    local md = part:getModData()
    md.tuning2 = md.tuning2 or {}
    local after = enginePower(vehicle)
    if not md.tuning2.powerIncrease and before and after and after <= before then
        pcall(function()
            md.tuning2.oldLoudness = vehicle:getEngineLoudness()
            md.tuning2.oldPower = before
            md.tuning2.powerIncrease = add
            md.tuning2.enginePower = before + add
            md.tuning2.hasAirScoop = true
            vehicle:setEngineFeature(vehicle:getEngineQuality(), vehicle:getEngineLoudness() * 2.75, before + add)
            vehicle:transmitPartModData(part)
            vehicle:transmitEngine()
        end)
        after = enginePower(vehicle)
        log("%s: SVU3 did not add the engine power of %s / %s -- added here: %s -> %s (+%d hp)", nameOf(player), part:getId(), model, tostring(before), tostring(after), H.hp(add))
    else
        log("%s: engine power of %s %s -> %s (+%d hp shown in the game)", nameOf(player), tostring(scriptName(vehicle)), tostring(before), tostring(after), H.hp((after or 0) - (before or 0)))
    end
end

-- -> ok, why
function H.doInstall(player, vehicle, partId, model, kitType)
    local ok, why, arg = H.checkInstall(player, vehicle, partId, model, kitType)
    if not ok then
        log("%s: install %s / %s with %s REFUSED: %s %s", nameOf(player), tostring(partId), tostring(model), tostring(kitType), tostring(why), tostring(arg or ""))
        return false, why, arg
    end
    if not ATA2Commands or not ATA2Commands.installTuning then
        log("ATA2Commands.installTuning missing (tsarslib server file not loaded?) -- install not done")
        return false, "NoTsars"
    end
    local part = vehicle:getPartById(partId)
    if not removeOne(player, kitType) then return false, "NoKit" end
    local powerBefore = enginePower(vehicle)
    local okI, err = pcall(ATA2Commands.installTuning, vehicle, part, model, nil)
    if not okI or not part:getInventoryItem() then
        giveItem(player, kitType)
        log("%s: install %s / %s FAILED in tsarslib (%s) -- kit given back", nameOf(player), partId, model, tostring(err))
        return false, "Failed"
    end
    local k = H.parseKit(kitType)
    applyKitTier(vehicle, part, k and k.tier or 1)
    if H.groupOfPart(partId) == "engine" then pcall(checkEngine, player, vehicle, part, model, powerBefore) end
    log("%s installed %s / %s (tier %s) on %s with %s", nameOf(player), partId, model, tostring(k and k.tier), tostring(scriptName(vehicle)), kitType)
    return true
end

function H.doUninstall(player, vehicle, partId)
    local ok, why, arg = H.checkUninstall(player, vehicle, partId)
    if not ok then
        log("%s: remove %s REFUSED: %s %s", nameOf(player), tostring(partId), tostring(why), tostring(arg or ""))
        return false, why, arg
    end
    if not ATA2Commands or not ATA2Commands.uninstallTuning then
        log("ATA2Commands.uninstallTuning missing -- remove not done")
        return false, "NoTsars"
    end
    local part = vehicle:getPartById(partId)
    local model, tier, cond = H.installedOn(vehicle, partId)
    local okU, err = pcall(ATA2Commands.uninstallTuning, vehicle, part, model, player)
    if not okU then
        log("%s: remove %s FAILED in tsarslib: %s", nameOf(player), partId, tostring(err))
        return false, "Failed"
    end
    local kit = model and H.kitForModel(partId, model, tier)
    local back = kit and (tonumber(cond) or 0) >= H.RETURN_AT
    if back then giveItem(player, kit) end
    log("%s removed %s / %s (tier %s, condition %s) from %s -- kit %s", nameOf(player), partId, tostring(model), tostring(tier),
        tostring(cond), tostring(scriptName(vehicle)), back and ("given back: " .. kit) or "scrapped")
    return true, back and "Returned" or "Scrapped"
end

-- crafting: everything checked again, then taken and the kit given
function H.doCraft(player, recipeId, coat, sid)
    local r = H.RECIPE[recipeId]
    if not r then log("%s: craft of unknown recipe %s", nameOf(player), tostring(recipeId)); return false, "NoRecipe" end
    -- 2.1: the minigame session (one use, same recipe, passed)
    local okS, why = H.sessionCheck(player, sid, recipeId, coat)
    if not okS then
        log("%s: craft %s REFUSED -- minigame session %s: %s", nameOf(player), recipeId, tostring(sid), tostring(why))
        H.tellCraft(player, why)
        return false, "Session"
    end
    local rows, ok = H.craftRows(player, r, coat)
    if not ok then
        local miss = {}
        for _, row in ipairs(rows) do if not row.ok then miss[#miss + 1] = row.kind .. ":" .. tostring(row.item or row.skill or row.job) end end
        log("%s: craft %s REFUSED -- missing %s", nameOf(player), recipeId, table.concat(miss, ", "))
        return false, "Missing"
    end
    -- 2.3.0 mastery: maybe no materials / ores used, maybe a free clean finish
    local mLvl = H.mastery and H.mastery(player, r) or 0
    local saved = mLvl > 0 and H.roll(H.masterySave(mLvl))
    local ore = H.oreFor(r.tier)
    if saved then
        log("%s: mastery %d -- the craft of %s used no materials or ores (chance %.0f in 100)", nameOf(player), mLvl, recipeId, H.masterySave(mLvl) * 100)
    else
        for _, m in ipairs(r.mats) do removeOne(player, H.matType(player, m)) end
        if ore then for _ = 1, ore.qty do removeOne(player, ore.item) end end
    end
    local freeClean = r.rustable and not coat and mLvl > 0 and H.roll(H.masteryClean(mLvl))
    if freeClean then log("%s: mastery %d -- %s comes out clean without coating (chance %.0f in 100)", nameOf(player), mLvl, recipeId, H.masteryClean(mLvl) * 100) end
    -- torch uses (welding): from the fullest torch
    for _, job in ipairs(H.jobsFor(r, coat)) do
        if H.JOBS[job].torchUses then
            local left = r.tier
            pcall(function()
                local list = player:getInventory():getAllTypeRecurse("Base.BlowTorch")
                local best
                for i = 0, list:size() - 1 do
                    local it = list:get(i)
                    if not best or it:getCurrentUses() > best:getCurrentUses() then best = it end
                end
                while best and left > 0 and best:getCurrentUses() > 0 do
                    if best.UseAndSync then best:UseAndSync() else best:Use() end
                    left = left - 1
                end
            end)
        end
    end
    local result = H.resultOf(r, coat or freeClean)
    giveItem(player, result)
    if saved or freeClean then H.tellCraft(player, saved and freeClean and "MasteryBoth" or (saved and "MasterySaved" or "MasteryClean")) end
    -- XP: 10 per level the job needs
    for _, job in ipairs(H.jobsFor(r, coat)) do
        local j = H.JOBS[job]
        local xp = 10 * H.jobLevel(job, r.tier)
        pcall(function()
            if addXp then addXp(player, Perks[j.skill], xp) else player:getXp():AddXP(Perks[j.skill], xp) end
        end)
    end
    H.sessionUse(player, sid)
    log("%s crafted %s (%s%s, session %s)", nameOf(player), result, table.concat(H.jobsFor(r, coat), "+"), ore and (", " .. ore.qty .. " " .. ore.item) or "", tostring(sid))
    return true
end

return H
