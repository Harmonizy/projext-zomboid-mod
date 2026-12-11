--[[
    HARMONIE - Life With Style : the fashion body locations (shared, at load)

    registries.lua registers lws:<slot> and lws:<slot>_over. Here they join
    the "Human" group, at the END of it -- drawn last, over everything -- and
    each lws:<slot> HIDES the vanilla locations of its slot (LWS.SLOTS[].hides):
    while a fashion piece is worn there, the game does not draw the real
    clothes of that slot, so nothing pokes through. The real clothes are still
    worn: protection, warmth and pockets work as before. lws:<slot>_over hides
    nothing (the window's "show my real clothes").

    Appending needs no BodyLocations.reset() (The Only Cure's
    TOC/BodyLocations.lua resets and copies every location and its hide
    rules, ours included, so the order the two files run in does not matter).
]]--

require "HARMONIELifeWithStyle/LWS_Core"

local function loc(name)
    local ok, l = pcall(function() return ItemBodyLocation.get(ResourceLocation.of(name)) end)
    if ok and l then return l end
    return nil
end

local function setup()
    if not BodyLocations or not ItemBodyLocation or not ResourceLocation then
        LWS.log("BodyLocations", "B42 body location API missing -- fashion slots NOT made")
        return
    end
    local group = BodyLocations.getGroup("Human")
    if not group then LWS.log("BodyLocations", "no Human body location group -- fashion slots NOT made"); return end
    local made, hides, missing = 0, 0, {}
    for _, s in ipairs(LWS.SLOTS) do
      -- the pet slot is not on the body (LWS_Pets.lua)
      if s.body ~= false then
        -- 1.4.0: a slot with pair = true has a second location for a pair piece's other item
        local suffixes = s.pair and { "", "_over", "_pair", "_pair_over" } or { "", "_over" }
        for _, suffix in ipairs(suffixes) do
            local id = loc("lws:" .. s.id .. suffix)
            if id then
                local ok = pcall(function()
                    group:getOrCreateLocation(id)
                    group:setMultiItem(id, false)
                end)
                if ok then made = made + 1 else missing[#missing + 1] = "lws:" .. s.id .. suffix end
            else
                missing[#missing + 1] = "lws:" .. s.id .. suffix
            end
        end
        local mine = loc("lws:" .. s.id)
        if mine then
            for _, v in ipairs(s.hides) do
                local other = loc("base:" .. v)
                if other and pcall(function() group:setHideModel(mine, other) end) then
                    hides = hides + 1
                else
                    missing[#missing + 1] = "base:" .. v
                end
            end
        end
      end
    end
    -- the gacha Guardian Capsule's invisible armour layer (LWS_Gacha.lua), hides nothing
    local g = loc("lws:gacha_guardian")
    if g and pcall(function() group:getOrCreateLocation(g) end) then made = made + 1 else missing[#missing + 1] = "lws:gacha_guardian" end
    LWS.log("BodyLocations", "%d fashion body locations, %d hide rules%s", made, hides,
        #missing > 0 and (" -- not found: " .. table.concat(missing, ", ")) or "")
end

local ok, err = pcall(setup)
if not ok then LWS.log("BodyLocations", "setup FAILED: %s", tostring(err)) end
LWS.setupBodyLocations = setup

--[[
    LWS 1.4.0: an ADD-ON adds hide rules of its own for body locations of the
    mod its pieces come from (HARMONIE_LWS_Frockin: FcknSpldr:JacketShort ...
    hidden by lws:outer). LWS.addHides(slot, { "namespace:name", ... }, source)
    remembers them and applies them now AND again at OnGameBoot /
    OnGameStart / OnServerStarted: a mod that rebuilds the Human group with
    BodyLocations.reset() (Frockin Backstage!) copies only the rules between
    locations already in the group when it runs, so a rule made earlier for
    one of its own locations would be lost. setHideModel twice is harmless.
]]--
LWS.EXTRA_HIDES = LWS.EXTRA_HIDES or {}   -- { { slot, name, source } }

local function applyExtraHides(when)
    if not BodyLocations or not ItemBodyLocation or not ResourceLocation then return 0 end
    local group = BodyLocations.getGroup("Human")
    if not group then return 0 end
    local made, missing = 0, {}
    for _, h in ipairs(LWS.EXTRA_HIDES) do
        local mine, other = loc("lws:" .. h[1]), loc(h[2])
        if mine and other and pcall(function() group:setHideModel(mine, other) end) then
            made = made + 1
        else
            missing[#missing + 1] = h[2] .. " (" .. tostring(h[3]) .. ")"
        end
    end
    if #LWS.EXTRA_HIDES > 0 then
        LWS.log("BodyLocations", "%s: %d add-on hide rule(s)%s", tostring(when), made,
            #missing > 0 and (" -- not found: " .. table.concat(missing, ", ")) or "")
    end
    return made
end

function LWS.addHides(slot, names, source)
    if not (LWS.SLOT[slot] and LWS.SLOT[slot].body ~= false) then
        LWS.log("BodyLocations", "add-on %s: no fashion slot %s -- hide rules skipped", tostring(source), tostring(slot))
        return 0
    end
    local n = 0
    for _, name in ipairs(type(names) == "table" and names or {}) do
        name = tostring(name)
        if name:match("^[%w_%.%-]+:[%w_%.%-]+$") then
            LWS.EXTRA_HIDES[#LWS.EXTRA_HIDES + 1] = { slot, name, source }
            n = n + 1
        else
            LWS.log("BodyLocations", "add-on %s: %q is not a namespace:name id -- skipped", tostring(source), name)
        end
    end
    local okA, errA = pcall(applyExtraHides, "add-on " .. tostring(source) .. " (" .. slot .. ")")
    if not okA then LWS.log("BodyLocations", "add-on hide rules FAILED: %s", tostring(errA)) end
    return n
end

LWS.applyExtraHides = applyExtraHides

--[[
    LWS 1.2.2 (owner 2026-11-30: "the bag fashion pieces should hide the bag
    that is worn"). The back slot hid only base:back and base:satchel, so a
    bag worn anywhere else still showed through a fashion bag: a real Tomb's
    bag that is not empty yet (twa:twduffel, twa:twduffellow, twa:twxlcoffin
    -- it converts only when empty) or another mod's bag on its own body
    location. Now any worn CONTAINER (a bag) on a location no slot hides yet
    gets a hide rule from lws:back (lws:waist when the location is a fanny
    pack / belt / waist one), as soon as it is seen worn:
      * the known Tomb's bag locations at load;
      * every item script that is a container, at game start / server start
        (its CanBeEquipped, when the script API gives it);
      * a worn bag seen on a character -- OnClothingUpdated, and every 10 s
        on a player's game for the players it can see (a rule is made once;
        the character's model is rebuilt then).
    Holsters / sheaths / straps are never hidden this way. The bag is still
    worn and still works -- only its model is not drawn while a fashion piece
    is worn in that slot.
]]--
LWS.BAG_HIDDEN = LWS.BAG_HIDDEN or {}   -- location name -> slot that hides it
LWS.BAG_LOCATIONS = { "twa:twduffel", "twa:twduffellow", "twa:twxlcoffin" }

local function slotHides()
    local all = {}
    for _, s in ipairs(LWS.SLOTS or {}) do
        for _, v in ipairs(s.hides or {}) do all["base:" .. v] = s.id end
    end
    return all
end
local ALREADY = nil

local function bagSlotFor(name)
    name = string.lower(tostring(name or ""))
    if name == "" or name:sub(1, 4) == "lws:" then return nil end
    if name:find("holster", 1, true) or name:find("sheath", 1, true) or name:find("strap", 1, true) then return nil end
    if name:find("fanny", 1, true) or name:find("belt", 1, true) or name:find("waist", 1, true) then return "waist" end
    return "back"
end

-- make the hide rule for one bag location (object or name). -> true when new
function LWS.hideBagLocation(where, why)
    local name = tostring(where or "")
    if name == "" or LWS.BAG_HIDDEN[name] then return false end
    if not name:match("^[%w_%.%-]+:[%w_%.%-]+$") then
        -- not a "namespace:name" id (an unexpected object): never guess
        LWS.logOnce("bagName:" .. name, "BodyLocations", "bag location %q is not a namespace:name id -- not hidden (%s)", name, tostring(why or "?"))
        return false
    end
    ALREADY = ALREADY or slotHides()
    if ALREADY[name] then LWS.BAG_HIDDEN[name] = ALREADY[name]; return false end
    local slot = bagSlotFor(name)
    if not slot then LWS.BAG_HIDDEN[name] = "-"; return false end
    if not BodyLocations or not ItemBodyLocation or not ResourceLocation then return false end
    local group = BodyLocations.getGroup("Human")
    local mine = group and loc("lws:" .. slot)
    local other = (type(where) ~= "string") and where or loc(name)
    if not mine or not other then return false end
    local ok = pcall(function() group:setHideModel(mine, other) end)
    LWS.BAG_HIDDEN[name] = ok and slot or "-"
    if ok then
        LWS.log("BodyLocations", "bag location %s is hidden by the fashion %s slot (%s)", name, slot, tostring(why or "?"))
    else
        LWS.logOnce("bagHide:" .. name, "BodyLocations", "bag location %s could NOT be hidden (%s)", name, tostring(why or "?"))
    end
    return ok
end

local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end

-- every item script that is a container: its CanBeEquipped location
function LWS.hideScriptBags()
    local sm = getScriptManager and getScriptManager()
    local items
    if not sm or not pcall(function() items = sm:getAllItems() end) or not items then return 0 end
    local n = 0
    for i = 0, items:size() - 1 do
        local si = items:get(i)
        local ty = tostring(call(si, "getTypeString") or call(si, "getType") or call(si, "getItemType") or "")
        if ty:lower():find("container", 1, true) then
            local where = call(si, "getCanBeEquipped") or call(si, "canBeEquipped")
            if where and tostring(where) ~= "" and LWS.hideBagLocation(where, "item script " .. tostring(call(si, "getFullName") or "?")) then n = n + 1 end
        end
    end
    return n
end

-- the bags worn by one character. -> number of new rules
function LWS.hideWornBags(chr)
    local worn = chr and call(chr, "getWornItems")
    if not worn then return 0 end
    local n = 0
    for i = 0, worn:size() - 1 do
        local w = worn:get(i)
        local it = w and call(w, "getItem")
        if it and instanceof and instanceof(it, "InventoryContainer") then
            local where = call(w, "getLocation") or call(it, "canBeEquipped") or call(it, "getBodyLocation")
            if where and LWS.hideBagLocation(where, "worn by " .. tostring(call(chr, "getUsername") or "?")) then n = n + 1 end
        end
    end
    if n > 0 then
        if chr.resetModelNextFrame then pcall(chr.resetModelNextFrame, chr) end
    end
    return n
end

for _, name in ipairs(LWS.BAG_LOCATIONS) do LWS.hideBagLocation(name, "known bag location") end

if Events then
    local function atStart() pcall(LWS.hideScriptBags) end
    if Events.OnGameStart then Events.OnGameStart.Add(atStart) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(atStart) end
    if Events.OnClothingUpdated then
        Events.OnClothingUpdated.Add(function(chr) pcall(LWS.hideWornBags, chr) end)
    end
    if Events.OnTick then
        local last = 0
        Events.OnTick.Add(function()
            if isServer and isServer() then return end
            local now = getTimestampMs and getTimestampMs() or 0
            if now - last < 10000 then return end
            last = now
            local list = getOnlinePlayers and getOnlinePlayers()
            if list and list:size() > 0 then
                for i = 0, list:size() - 1 do pcall(LWS.hideWornBags, list:get(i)) end
            else
                for i = 0, 3 do
                    local p = getSpecificPlayer and getSpecificPlayer(i)
                    if p then pcall(LWS.hideWornBags, p) end
                end
            end
        end)
    end
end

--[[
    LWS 1.5.6 (owner 2026-12-10: "the bag does not replace the old bag -- the
    bag I wear is not hidden even in fashion"). Every hide rule above was made
    ONCE, when this file loaded (the add-on rules three times). A mod that
    loads later and rebuilds the "Human" group (BodyLocations.reset(), then
    its own copy) drops rules it does not copy -- and nothing made ours again,
    so the real bag was drawn over / under the fashion bag for the whole game.
    Now LWS.remakeHides(why) makes EVERY rule again -- the slots' own hides
    (setup), the add-ons', and every bag location found so far
    (LWS.BAG_HIDDEN) -- at OnGameBoot, OnGameStart, OnServerStarted and
    OnInitWorld (setHideModel twice is harmless). On a player's game it also
    CHECKS, every 15 s, that lws:back still hides base:back (the group's
    isHideModel, when it exists and takes the two locations); a lost rule is
    logged ("hide rules were LOST") and everything is made again, then the
    player's model is rebuilt. A worn bag under a fashion back piece is logged
    once per bag location with what the check says, so the console tells
    which bag still shows and why.
]]--
local function bagRules(why)
    if not BodyLocations or not ItemBodyLocation or not ResourceLocation then return 0 end
    local group = BodyLocations.getGroup("Human")
    if not group then return 0 end
    local n = 0
    for name, slot in pairs(LWS.BAG_HIDDEN) do
        if slot ~= "-" and LWS.SLOT[slot] then
            local mine, other = loc("lws:" .. slot), loc(name)
            if mine and other and pcall(function() group:setHideModel(mine, other) end) then n = n + 1 end
        end
    end
    return n
end

function LWS.remakeHides(why)
    local okS, errS = pcall(setup)
    if not okS then LWS.log("BodyLocations", "remake (%s): setup FAILED: %s", tostring(why), tostring(errS)) end
    local okA, errA = pcall(applyExtraHides, why)
    if not okA then LWS.log("BodyLocations", "remake (%s): add-on hide rules FAILED: %s", tostring(why), tostring(errA)) end
    local okB, nb = pcall(bagRules, why)
    LWS.log("BodyLocations", "hide rules made again (%s): bag locations %s", tostring(why), okB and tostring(nb) or ("FAILED: " .. tostring(nb)))
end

-- does lws:<slot> hide that location now? true / false, or nil = the game cannot say
LWS.HIDE_CHECK = LWS.HIDE_CHECK or { broken = false }
function LWS.hidesNow(slot, name)
    if LWS.HIDE_CHECK.broken then return nil end
    if not BodyLocations or not ItemBodyLocation or not ResourceLocation then return nil end
    local group = BodyLocations.getGroup("Human")
    if not group or not group.isHideModel then
        LWS.HIDE_CHECK.broken = true
        LWS.logOnce("hidecheck:none", "BodyLocations", "the body location group has no isHideModel -- lost hide rules can not be seen, only made again at load")
        return nil
    end
    local mine, other = loc("lws:" .. slot), loc(name)
    if not mine or not other then return nil end
    local ok, v = pcall(function() return group:isHideModel(mine, other) end)
    if not ok then
        LWS.HIDE_CHECK.broken = true
        LWS.logOnce("hidecheck:err", "BodyLocations", "isHideModel could not be asked (%s) -- check turned off", tostring(v))
        return nil
    end
    return v == true
end

-- the fashion piece worn in a slot's own (hiding) location, or nil
local function fashionIn(chr, slot)
    local worn = chr and call(chr, "getWornItems")
    if not worn then return nil end
    local want = "lws:" .. slot
    for i = 0, worn:size() - 1 do
        local w = worn:get(i)
        local where = w and call(w, "getLocation")
        if where and tostring(where) == want then return call(w, "getItem") end
    end
    return nil
end

-- a player's game: rules still there? (15 s) + one line per bag worn under a fashion bag
LWS.BAG_TOLD = LWS.BAG_TOLD or {}
function LWS.checkHides(chr)
    local lost = LWS.hidesNow("back", "base:back") == false
    if lost then
        LWS.log("BodyLocations", "hide rules were LOST (lws:back no longer hides base:back -- another mod rebuilt the body locations) -- made again")
        LWS.remakeHides("lost")
        if chr and chr.resetModelNextFrame then pcall(chr.resetModelNextFrame, chr) end
    end
    if not chr then return lost end
    for _, slot in ipairs({ "back", "waist" }) do
        if fashionIn(chr, slot) then
            local worn = call(chr, "getWornItems")
            for i = 0, (worn and worn:size() or 0) - 1 do
                local w = worn:get(i)
                local it = w and call(w, "getItem")
                if it and instanceof and instanceof(it, "InventoryContainer") then
                    local name = tostring(call(w, "getLocation") or "?")
                    local key = slot .. ">" .. name
                    if not LWS.BAG_TOLD[key] and name:sub(1, 4) ~= "lws:" then
                        LWS.BAG_TOLD[key] = true
                        local h = LWS.hidesNow(slot, name)
                        LWS.log("BodyLocations", "a real bag (%s) is worn at %s under a fashion %s piece -- hidden by rule: %s",
                            tostring(call(it, "getFullType") or "?"), name, slot,
                            h == true and "yes" or (h == false and "NO" or "the game can not say"))
                        if h == false then
                            -- the rule is not there: make it (a bag location of its own) and every other one again
                            LWS.BAG_HIDDEN[name] = nil
                            LWS.hideBagLocation(name, "worn under a fashion piece")
                            LWS.remakeHides("bag under a fashion piece")
                            if chr.resetModelNextFrame then pcall(chr.resetModelNextFrame, chr) end
                        end
                    end
                end
            end
        end
    end
    return lost
end

--[[
    LWS 1.5.6, second pass (owner 2026-12-10: "hiding clothes works -- only the
    bags do not"): the hide rules reach clothes but a worn BAG is still drawn
    (bags are attached models; the rules evidently do not reach them). So on
    every game (never a dedicated server) the real bag's LOOK is swapped while a
    fashion piece is worn in the slot that would hide it: its ItemVisual type
    becomes LWS.BAG_PROXY (the Guardian layer's script item -- its clothing item
    has no model, nothing is drawn), and back to the bag's own type as soon as
    the fashion piece comes off or the bag is taken off. Only the look changes:
    the bag, its contents, capacity and weight are the same item. A bag that
    still carries the invisible look with no fashion piece over it (a save, an
    old sync) is put back. Each game does it for the characters it sees; no
    packet is sent. Logged once per bag type and slot.
]]--
LWS.BAG_PROXY = "HARMONIE_LWSG.GuardianProtectionProxy"

-- the fashion slot that hides a body location (bag), or nil
function LWS.bagSlotOf(name)
    name = tostring(name or "")
    ALREADY = ALREADY or slotHides()
    if ALREADY[name] then return ALREADY[name] end
    local s = LWS.BAG_HIDDEN[name]
    if s and s ~= "-" then return s end
    return bagSlotFor(name)
end

local function visualType(v)
    if not v or not v.getItemType then return nil end
    local ok, t = pcall(v.getItemType, v)
    return ok and t ~= nil and tostring(t) or nil
end

local function setLook(item, v, t)
    if not v.setItemType then
        LWS.logOnce("baglook:noset", "BodyLocations", "ItemVisual has no setItemType -- worn bags can not be hidden")
        return false
    end
    return pcall(v.setItemType, v, t)
end

-- one character: hide / show its worn bags' look. -> number changed
function LWS.swapBagLooks(chr)
    if isServer and isServer() then return 0 end
    local worn = chr and call(chr, "getWornItems")
    if not worn then return 0 end
    local over, bags, isWorn = {}, {}, {}
    for i = 0, worn:size() - 1 do
        local w = worn:get(i)
        local name = w and tostring(call(w, "getLocation") or "")
        local it = w and call(w, "getItem")
        if it then isWorn[it] = true end
        if name and name:sub(1, 4) == "lws:" then
            over[name:sub(5)] = true
        elseif it and instanceof and instanceof(it, "InventoryContainer") then
            bags[#bags + 1] = { it = it, loc = name }
        end
    end
    local n = 0
    for _, b in ipairs(bags) do
        local slot = LWS.bagSlotOf(b.loc)
        local v = call(b.it, "getVisual")
        local cur = visualType(v)
        local own = tostring(call(b.it, "getFullType") or "")
        if v and cur then
            if slot and over[slot] then
                if cur ~= LWS.BAG_PROXY and setLook(b.it, v, LWS.BAG_PROXY) then
                    n = n + 1
                    LWS.logOnce("baglook:" .. own .. ">" .. slot, "BodyLocations", "real bag %s (%s) is not drawn under the fashion %s piece (its look swapped)", own, b.loc, slot)
                end
            elseif cur == LWS.BAG_PROXY and own ~= "" and setLook(b.it, v, own) then
                n = n + 1
                LWS.logOnce("bagshow:" .. own, "BodyLocations", "real bag %s (%s) is drawn again (no fashion piece over it)", own, b.loc)
            end
        end
    end
    -- bags taken off while hidden: their own look back (my own inventory only)
    if chr == (getPlayer and getPlayer()) then
        local inv = call(chr, "getInventory")
        local items = inv and call(inv, "getItems")
        for i = 0, (items and items:size() or 0) - 1 do
            local it = items:get(i)
            if it and instanceof and instanceof(it, "InventoryContainer") then
                local v = call(it, "getVisual")
                local own = tostring(call(it, "getFullType") or "")
                if visualType(v) == LWS.BAG_PROXY and own ~= "" and not isWorn[it] and setLook(it, v, own) then
                    n = n + 1
                    LWS.logOnce("bagback:" .. own, "BodyLocations", "real bag %s taken off -- its own look is back", own)
                end
            end
        end
    end
    if n > 0 and chr.resetModelNextFrame then pcall(chr.resetModelNextFrame, chr) end
    return n
end

local function swapAll()
    local list = getOnlinePlayers and getOnlinePlayers()
    if list and list:size() > 0 then
        for i = 0, list:size() - 1 do pcall(LWS.swapBagLooks, list:get(i)) end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p then pcall(LWS.swapBagLooks, p) end
        end
    end
end
LWS.swapAllBagLooks = swapAll

if Events then
    if Events.OnClothingUpdated then
        Events.OnClothingUpdated.Add(function(chr)
            if not LWS.bagSwapReady then return end
            pcall(LWS.swapBagLooks, chr)
        end)
    end
    -- NOT at OnGameStart itself (LWS 1.5.7, owner's console 2026-12-11): the
    -- body locations are being made again then, and reading a worn bag's
    -- location (tostring) threw "Registry.getLocation is null" in
    -- ItemBodyLocation.toString -- 16 exceptions at every login. The first
    -- swap waits LWS.BAG_SWAP_DELAY_MS after the game started.
    LWS.BAG_SWAP_DELAY_MS = 5000
    local startedAt = nil
    if Events.OnGameStart then
        Events.OnGameStart.Add(function() startedAt = getTimestampMs and getTimestampMs() or 0 end)
    end
    if Events.OnTick then
        local lastSwap = 0
        Events.OnTick.Add(function()
            if isServer and isServer() then return end
            local now = getTimestampMs and getTimestampMs() or 0
            if not startedAt or now - startedAt < LWS.BAG_SWAP_DELAY_MS then return end
            if now - lastSwap < 2000 then return end
            lastSwap = now
            LWS.bagSwapReady = true
            pcall(swapAll)
        end)
    end
end

if Events then
    for _, ev in ipairs({ "OnGameBoot", "OnGameStart", "OnServerStarted", "OnInitWorld" }) do
        local name = ev
        if Events[name] then
            Events[name].Add(function()
                local okR, errR = pcall(LWS.remakeHides, name)
                if not okR then LWS.log("BodyLocations", "hide rules FAILED at %s: %s", name, tostring(errR)) end
            end)
        end
    end
    if Events.OnTick then
        local last = 0
        Events.OnTick.Add(function()
            if isServer and isServer() then return end
            local now = getTimestampMs and getTimestampMs() or 0
            if now - last < 15000 then return end
            last = now
            local p = getPlayer and getPlayer()
            if p then
                local okC, errC = pcall(LWS.checkHides, p)
                if not okC then LWS.logOnce("hidecheck:fail", "BodyLocations", "hide check FAILED: %s", tostring(errC)) end
            end
        end)
    end
end
