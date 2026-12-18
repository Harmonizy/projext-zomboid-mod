--============================================================================
-- HARMONIE - Life With Style 1.6.0: player vending machines (shared;
-- the deciding side = single player here, MP the server)
--
-- Owner 2026-12-17: "the vending machine goes into LWS: right-click to
-- conjure a vending machine, 1 per player, it puts the game's vending
-- machine in the area; its owner or an admin can take it away" (first made
-- in the mod HARMONIE_Collection 1.0.0, same day: free barter prices --
-- any items, how many, several ways to pay, bundles, survival points; a
-- hook for the server's own money).
--
-- The machine is the GAME's vending machine object (a sprite whose
-- container type is "vending...", found by LWSV.findSprite; an admin can set
-- the look from any machine in the world). Its modData LWSV_Shop =
-- { owner, offers } is the shop; global ModData "LWS_Vending" remembers
-- whose machine is where (players[username] = "x,y,z").
-- Commands (module LWS.NET, through LWS.toServer):
--   vPlace {x,y,z}            put my machine on that square (next to me)
--   vRemove {x,y,z,i}         the owner / an admin takes it away (empty only)
--   vOffers {x,y,z,i,offers}  the owner's price list
--   vBuy {x,y,z,i,o,a}        pay option a of offer o
--   vLook {x,y,z,i}           (admin) placed machines look like this one
-- Answers: "vMsg" {key, a1, a2} (a halo line), "vShop" (look again).
-- A price option = list of { k = "i", t = item type, n } / { k = "p", n }
-- (survival points: GTP's Survivor Collection, HARMONIE_COL.API) /
-- { k = "c", n } (server money: LWSV.setCurrency).
-- Only the owner (or an admin) may move items into or out of the machine by
-- hand: ISInventoryTransferAction:isValid is wrapped (client and server).
--============================================================================

require "HARMONIELifeWithStyle/LWS_Core"
LWSV = LWSV or {}
local V = LWSV
local LOG = function(fmt, ...) LWS.log("Vending", fmt, ...) end
local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
V.call = call
local function userOf(p)
    if type(p) == "string" then return p end
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and n and tostring(n) or "?"
end
V.userOf = userOf
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end

-- ------------------------------------------------------------------ sandbox
V.DEFAULTS = { VendingEnabled = true, VendingPoints = true, VendingMaxOffers = 20, VendingPerPlayer = 1 }
function V.sv(name)
    local t = SandboxVars and SandboxVars.LifeWithStyle
    local v = t and t[name]
    if v == nil then return V.DEFAULTS[name] end
    return v
end
function V.svNum(name, lo, hi)
    local v = tonumber(V.sv(name)) or tonumber(V.DEFAULTS[name]) or 0
    if v ~= v then v = tonumber(V.DEFAULTS[name]) or 0 end
    if lo and v < lo then v = lo end
    if hi and v > hi then v = hi end
    return v
end
function V.on(name) return V.sv(name) == true end
function V.pointsOn() return V.on("VendingPoints") and HARMONIE_COL ~= nil and HARMONIE_COL.API ~= nil end

-- ------------------------------------------------------------------ server money hook
-- Another developer plugs the server's money in (server AND clients, after load):
--   LWSV.setCurrency({ name = function() return "Dollars" end,
--       balance = function(player) return 0 end, take = function(player, n) return true end,
--       give = function(username, n) return true end })
V.Currency = V.Currency or nil
function V.setCurrency(c)
    if type(c) ~= "table" or type(c.take) ~= "function" or type(c.give) ~= "function" or type(c.balance) ~= "function" then
        LOG("setCurrency needs a table with balance / take / give functions -- not set")
        return false
    end
    V.Currency = c
    LOG("server money plugged in: %s", tostring(type(c.name) == "function" and c.name() or "?"))
    return true
end
function V.currencyName()
    local c = V.Currency
    if c and type(c.name) == "function" then
        local ok, n = pcall(c.name)
        if ok and n then return tostring(n) end
    end
    return LWS.T("IGUI_LWSV_Currency")
end

-- ------------------------------------------------------------------ machines
function V.machineContainer(obj)
    local c = call(obj, "getContainer")
    if not c then return nil end
    local t = tostring(call(c, "getType") or ""):lower()
    if t:find("vending", 1, true) then return c end
    return nil
end
function V.shopOf(obj)
    local md = obj and call(obj, "getModData")
    return md and md.LWSV_Shop or nil
end
function V.findMachine(x, y, z, i)
    local cell = getCell and getCell()
    local sq = cell and call(cell, "getGridSquare", tonumber(x), tonumber(y), tonumber(z))
    local objs = sq and call(sq, "getObjects")
    if not objs then return nil end
    i = tonumber(i)
    if i and i >= 0 and i < objs:size() then
        local o = objs:get(i)
        if V.machineContainer(o) then return o, sq end
    end
    return nil
end
function V.machineKey(obj)
    local sq = call(obj, "getSquare")
    local objs = sq and call(sq, "getObjects")
    if not objs then return nil end
    local idx
    for k = 0, objs:size() - 1 do if objs:get(k) == obj then idx = k end end
    return { x = call(sq, "getX"), y = call(sq, "getY"), z = call(sq, "getZ"), i = idx }
end

-- the look of a placed machine: an admin's choice, else the first game
-- sprite found whose container is a vending machine
V.SHEETS = { "location_shop_generic_01", "location_shop_zippee_01", "location_shop_accessories_01", "location_shop_fossoil_01",
    "location_shop_gas2go_01", "location_restaurant_generic_01", "location_business_office_generic_01", "location_community_school_01",
    "location_community_medical_01", "location_entertainment_gallery_01", "location_shop_bargNclothes_01", "location_shop_mall_01" }
-- B42's PropertyContainer reads with get / has; Val is the B41 name (gone in
-- B42 -- with only Val every sprite read as "not a vending machine" and
-- placing said "no machine look found", owner 2026-12-18)
function V.propVal(props, key)
    if not props then return nil end
    if props.has and props.get then
        local ok, has = pcall(function() return props:has(key) end)
        if ok and has then
            local ok2, v = pcall(function() return props:get(key) end)
            if ok2 and v ~= nil then return v end
        end
        return nil
    end
    return call(props, "Val", key)
end
function V.spriteContainer(name)
    local spr = getSprite and getSprite(name)
    if not spr then return nil end
    local props = call(spr, "getProperties")
    local c = V.propVal(props, "container") or V.propVal(props, "ContainerType")
    return c and tostring(c) or nil
end
function V.spriteIsVending(name)
    local c = V.spriteContainer(name)
    return c ~= nil and c:lower():find("vending", 1, true) ~= nil
end
-- Owner 2026-12-18: placed machines look like this tile (_17: it faces
-- down the screen, toward the player; _16 was the first pick). An admin's own
-- choice ("Placed machines look like this one") still wins; the first game
-- vending sprite found is only the last fallback.
V.DEFAULT_SPRITE = "location_shop_accessories_01_17"
function V.findSprite()
    local st = V.store()
    -- the admin's pick came from a machine whose container IS a vending one
    -- (V.look checks it), so only ask the game that the sprite exists
    if st.sprite and getSprite and getSprite(st.sprite) then
        LWS.logOnce("vadmin" .. tostring(st.sprite), "Vending", "placed machines look like %s (admin's choice, container %s)", tostring(st.sprite), tostring(st.ctype))
        return st.sprite
    end
    if st.sprite then LWS.logOnce("vadminbad" .. tostring(st.sprite), "Vending", "the admin's look %s is not a sprite in this game -- using the default", tostring(st.sprite)) end
    if getSprite and getSprite(V.DEFAULT_SPRITE) then
        LWS.logOnce("vdefault", "Vending", "placed machines look like %s (the default look)", V.DEFAULT_SPRITE)
        return V.DEFAULT_SPRITE
    end
    LWS.logOnce("vnodefault", "Vending", "the default look %s is not a sprite in this game -- looking for another vending machine", V.DEFAULT_SPRITE)
    if V.foundSprite ~= nil then return V.foundSprite or nil end
    for _, sheet in ipairs(V.SHEETS) do
        for i = 0, 63 do
            local name = sheet .. "_" .. i
            if V.spriteIsVending(name) then
                V.foundSprite = name
                LOG("placed machines look like %s (first game vending machine found)", name)
                return name
            end
        end
    end
    V.foundSprite = false
    LOG("no vending machine sprite found in %d tile sheets -- an admin can right-click any vending machine > Use this look", #V.SHEETS)
    return nil
end

function V.store()
    if not ModData then return { players = {} } end
    local d = ModData.getOrCreate("LWS_Vending")
    d.players = d.players or {}
    return d
end

-- ------------------------------------------------------------------ answers
local function say(p, key, a1, a2) LWS.toClient(p, "vMsg", { key = key, a1 = a1, a2 = a2 }) end
local function tellShop(p, args) LWS.toClient(p, "vShop", { x = args.x, y = args.y, z = args.z, i = args.i }) end
local function transmit(obj)
    if isServer and isServer() then pcall(function() obj:transmitModData() end) end
end
local function removeFrom(cont, it)
    if not cont or not it then return false end
    local ok = pcall(function() cont:DoRemoveItem(it) end)
    if not ok then ok = pcall(function() cont:Remove(it) end) end
    if ok and isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, cont, it) end
    return ok
end
local function addTo(cont, it)
    if not cont or not it then return false end
    local ok = pcall(function() cont:AddItem(it) end)
    if ok and isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, cont, it) end
    return ok
end
local function near(p, x, y, z, d)
    local px, py, pz = call(p, "getX") or 0, call(p, "getY") or 0, call(p, "getZ") or 0
    return math.abs(px - x) <= d and math.abs(py - y) <= d and math.floor(pz) == math.floor(z)
end
local function machineFrom(p, args)
    local obj = args and V.findMachine(args.x, args.y, args.z, args.i)
    if not obj or not V.shopOf(obj) then LOG("%s: no player vending machine at %s,%s,%s #%s", userOf(p), tostring(args and args.x), tostring(args and args.y), tostring(args and args.z), tostring(args and args.i)); say(p, "IGUI_LWSV_Why_noMachine"); return nil end
    if not near(p, args.x, args.y, args.z, 6) then LOG("%s is too far from the machine -- refused", userOf(p)); say(p, "IGUI_LWSV_Why_far"); return nil end
    return obj
end

-- ------------------------------------------------------------------ place / remove
function V.place(p, args)
    if not V.on("VendingEnabled") then say(p, "IGUI_LWSV_Why_off"); return end
    local u = userOf(p)
    local x, y, z = tonumber(args.x), tonumber(args.y), tonumber(args.z)
    if not (x and y and z) or not near(p, x, y, z, 2) then say(p, "IGUI_LWSV_Why_far"); return end
    local st = V.store()
    local max = math.floor(V.svNum("VendingPerPlayer", 0, 20))
    local mine = st.players[u]
    local count = type(mine) == "table" and #mine or (mine and 1 or 0)
    if max > 0 and count >= max and not LWS.isAdmin(p) then say(p, "IGUI_LWSV_Why_haveOne"); return end
    local cell = getCell and getCell()
    local sq = cell and call(cell, "getGridSquare", x, y, z)
    if not sq then say(p, "IGUI_LWSV_Why_square"); return end
    local free = call(sq, "isFree", false)
    if free == false or call(sq, "getVehicleContainer") then say(p, "IGUI_LWSV_Why_square"); return end
    local sprite = V.findSprite()
    if not sprite then say(p, "IGUI_LWSV_Why_noSprite"); return end
    local obj
    local ok = pcall(function() obj = IsoObject.new(cell, sq, sprite) end)
    if not ok or not obj then LOG("could not make the machine object (%s)", tostring(sprite)); say(p, "IGUI_LWSV_Why_square"); return end
    local okC, errC = pcall(function() obj:createContainersFromSpriteProperties() end)
    local got = V.machineContainer(obj)
    LOG("machine %s: container from the sprite %s (sprite says %s)%s", tostring(sprite), got and tostring(call(got, "getType")) or "none",
        tostring(V.spriteContainer(sprite)), okC and "" or (" -- error " .. tostring(errC)))
    if not got then
        -- the look has no vending container of its own: give it the admin's
        -- machine's container type (V.look keeps it), else a snack machine's
        local ctype = st.ctype and tostring(st.ctype):lower():find("vending", 1, true) and st.ctype or "vendingsnack"
        local okN, errN = pcall(function()
            local c = ItemContainer.new(ctype, sq, obj)
            obj:setContainer(c)
        end)
        got = V.machineContainer(obj)
        LOG("machine %s: made a %s container ourselves -> %s%s", tostring(sprite), ctype, got and "ok" or "FAILED", okN and "" or (" -- error " .. tostring(errN)))
    end
    if not got then LOG("the machine has no container (%s) -- not placed", tostring(sprite)); say(p, "IGUI_LWSV_Why_noContainer", tostring(sprite)); return end
    pcall(function() got:setExplored(true) end)
    obj:getModData().LWSV_Shop = { owner = u, offers = {}, placed = true }
    sq:AddTileObject(obj)
    if isServer and isServer() then pcall(function() obj:transmitCompleteItemToClients() end) end
    local key = x .. "," .. y .. "," .. z
    if max == 1 then st.players[u] = key
    else
        local list = type(mine) == "table" and mine or (mine and { mine } or {})
        list[#list + 1] = key
        st.players[u] = list
    end
    LOG("%s placed a vending machine (%s) at %s", u, sprite, key)
    say(p, "IGUI_LWSV_Placed")
end

local function forget(u, key)
    local st = V.store()
    local mine = st.players[u]
    if type(mine) == "table" then
        for i = #mine, 1, -1 do if mine[i] == key then table.remove(mine, i) end end
        if #mine == 0 then st.players[u] = nil end
    elseif mine == key then st.players[u] = nil end
end
function V.remove(p, args)
    local obj, sq = V.findMachine(args.x, args.y, args.z, args.i)
    local sh = obj and V.shopOf(obj)
    if not sh then say(p, "IGUI_LWSV_Why_noMachine"); return end
    local u = userOf(p)
    if sh.owner ~= u and not LWS.isAdmin(p) then say(p, "IGUI_LWSV_Why_notOwner"); return end
    if not near(p, args.x, args.y, args.z, 6) and not LWS.isAdmin(p) then say(p, "IGUI_LWSV_Why_far"); return end
    local cont = V.machineContainer(obj)
    local items = cont and call(cont, "getItems")
    if items and items:size() > 0 then say(p, "IGUI_LWSV_Why_notEmpty", tostring(items:size())); return end
    if isServer and isServer() then
        pcall(function() sq:transmitRemoveItemFromSquare(obj) end)
    end
    pcall(function() sq:RemoveTileObject(obj) end)
    forget(sh.owner, args.x .. "," .. args.y .. "," .. args.z)
    LOG("%s took away %s's vending machine at %s,%s,%s", u, tostring(sh.owner), tostring(args.x), tostring(args.y), tostring(args.z))
    say(p, "IGUI_LWSV_Removed")
end

function V.look(p, args)
    if not LWS.isAdmin(p) then say(p, "IGUI_LWSV_Why_notAdmin"); return end
    local obj = V.findMachine(args.x, args.y, args.z, args.i)
    local spr = obj and call(obj, "getSprite")
    local name = spr and call(spr, "getName")
    if not name then say(p, "IGUI_LWSV_Why_noMachine"); return end
    local cont = V.machineContainer(obj)
    local st = V.store()
    st.sprite = tostring(name)
    st.ctype = cont and tostring(call(cont, "getType") or "") or nil
    V.foundSprite = nil
    LOG("%s set the look of placed machines to %s (container %s)", userOf(p), tostring(name), tostring(st.ctype))
    say(p, "IGUI_LWSV_LookSet", tostring(name))
end

-- ------------------------------------------------------------------ prices
function V.cleanOffers(list)
    local out = {}
    local sm = ScriptManager and ScriptManager.instance
    local maxO = math.floor(V.svNum("VendingMaxOffers", 1, 100))
    if type(list) ~= "table" then return out end
    for _, o in ipairs(list) do
        if #out >= maxO then break end
        local t = type(o) == "table" and tostring(o.t or "") or ""
        if t ~= "" and ((not sm) or sm:getItem(t) ~= nil) then
            local q = math.max(1, math.min(100, math.floor(tonumber(o.q) or 1)))
            local alts = {}
            for _, a in ipairs(type(o.alts) == "table" and o.alts or {}) do
                if #alts >= 5 then break end
                local opt = {}
                for _, e in ipairs(type(a) == "table" and a or {}) do
                    if #opt >= 5 then break end
                    local n = math.max(1, math.min(1000, math.floor(tonumber(type(e) == "table" and e.n) or 0)))
                    local k = type(e) == "table" and tostring(e.k or "") or ""
                    if k == "i" and e.t and ((not sm) or sm:getItem(tostring(e.t)) ~= nil) then opt[#opt + 1] = { k = "i", t = tostring(e.t), n = n }
                    elseif k == "p" and V.pointsOn() then opt[#opt + 1] = { k = "p", n = n }
                    elseif k == "c" and V.Currency then opt[#opt + 1] = { k = "c", n = n } end
                end
                if #opt > 0 then alts[#alts + 1] = opt end
            end
            if #alts > 0 then out[#out + 1] = { t = t, q = q, alts = alts } end
        end
    end
    return out
end
function V.offers(p, args)
    local obj = machineFrom(p, args); if not obj then return end
    local u = userOf(p)
    local sh = V.shopOf(obj)
    if sh.owner ~= u then say(p, "IGUI_LWSV_Why_notOwner"); return end
    sh.offers = V.cleanOffers(args.offers)
    obj:getModData().LWSV_Shop = sh
    transmit(obj)
    LOG("%s set %d offer(s) on the machine at %s,%s,%s", u, #sh.offers, tostring(args.x), tostring(args.y), tostring(args.z))
    say(p, "IGUI_LWSV_OffersSaved", tostring(#sh.offers))
    tellShop(p, args)
end

-- ------------------------------------------------------------------ buying
local function typeOf(it) return call(it, "getFullType") end
local function keptWhy(p, it)
    if call(it, "isFavorite") then return "fav" end
    if call(p, "isEquipped", it) or call(p, "isEquippedClothing", it) then return "worn" end
    if call(p, "getPrimaryHandItem") == it or call(p, "getSecondaryHandItem") == it then return "worn" end
    if call(p, "isAttachedItem", it) then return "worn" end
    return nil
end
local function eachCarried(p, fn)
    local function walk(cont, depth)
        local items = cont and call(cont, "getItems")
        if not items then return end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it then
                fn(it, cont)
                if depth < 3 and instanceof and instanceof(it, "InventoryContainer") and it.getInventory then walk(it:getInventory(), depth + 1) end
            end
        end
    end
    walk(call(p, "getInventory"), 0)
end
V.eachCarried = eachCarried
function V.stockOf(cont, t)
    local out = {}
    local items = cont and call(cont, "getItems")
    if items then
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it and typeOf(it) == t and not call(it, "isFavorite") then out[#out + 1] = it end
        end
    end
    return out
end
function V.payItems(p, t)
    local out = {}
    eachCarried(p, function(it, cont)
        if typeOf(it) == t and not keptWhy(p, it) and not (instanceof and instanceof(it, "InventoryContainer") and it:getInventory() and it:getInventory():getItems():size() > 0) then
            out[#out + 1] = { it = it, cont = cont }
        end
    end)
    return out
end
local function authority() return not (isClient and isClient()) end
function V.myPoints() return HARMONIE_COL and HARMONIE_COL.API and HARMONIE_COL.API.myPoints and HARMONIE_COL.API.myPoints() or 0 end
function V.canPay(p, a)
    for _, e in ipairs(a or {}) do
        if e.k == "i" then
            if #V.payItems(p, e.t) < e.n then return false, "price" end
        elseif e.k == "p" then
            if not V.pointsOn() then return false, "price" end
            local have = authority() and HARMONIE_COL.API.points(p) or V.myPoints()
            if (tonumber(have) or 0) < e.n then return false, "points" end
        elseif e.k == "c" then
            local c = V.Currency
            if not c then return false, "currency" end
            if authority() then
                local ok, bal = pcall(c.balance, p)
                if not ok or (tonumber(bal) or 0) < e.n then return false, "currency" end
            end
        end
    end
    return true
end
local function playerByName(u)
    if isServer and isServer() then
        local list = getOnlinePlayers and getOnlinePlayers()
        if list then for i = 0, list:size() - 1 do if userOf(list:get(i)) == u then return list:get(i) end end end
    else
        local p = getSpecificPlayer and getSpecificPlayer(0)
        if p and userOf(p) == u then return p end
    end
    return nil
end
local function typeName(ft)
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    return sc and tostring(call(sc, "getDisplayName") or ft) or tostring(ft)
end
V.typeName = typeName
function V.buy(p, args)
    if not V.on("VendingEnabled") then say(p, "IGUI_LWSV_Why_off"); return end
    local obj = machineFrom(p, args); if not obj then return end
    local u = userOf(p)
    local sh = V.shopOf(obj)
    local offer = sh.offers and sh.offers[tonumber(args.o) or -1]
    local alt = offer and offer.alts[tonumber(args.a) or -1]
    if not alt then say(p, "IGUI_LWSV_Why_noOffer"); return end
    if sh.owner == u then say(p, "IGUI_LWSV_Why_own"); return end
    local cont = V.machineContainer(obj)
    local goods = V.stockOf(cont, offer.t)
    if #goods < offer.q then say(p, "IGUI_LWSV_Why_sold"); return end
    local ok, why = V.canPay(p, alt)
    if not ok then say(p, "IGUI_LWSV_Why_" .. tostring(why)); return end
    local paid = {}
    for _, e in ipairs(alt) do
        if e.k == "i" then
            local have = V.payItems(p, e.t)
            for k = 1, e.n do
                local h = have[k]
                if h and removeFrom(h.cont, h.it) then addTo(cont, h.it); paid[#paid + 1] = typeOf(h.it) end
            end
        elseif e.k == "p" then
            if HARMONIE_COL.API.spend(u, e.n, "vending of " .. tostring(sh.owner)) then HARMONIE_COL.API.add(sh.owner, e.n, "vending sale to " .. u) end
            paid[#paid + 1] = tostring(e.n) .. " pts"
        elseif e.k == "c" then
            local c = V.Currency
            local okT, took = pcall(c.take, p, e.n)
            if okT and took then pcall(c.give, sh.owner, e.n) else LOG("%s: money take of %d failed", u, e.n) end
            paid[#paid + 1] = tostring(e.n) .. " money"
        end
    end
    local inv = call(p, "getInventory")
    for k = 1, offer.q do
        local it = goods[k]
        if it and removeFrom(cont, it) then addTo(inv, it) end
    end
    LOG("%s bought %dx %s from %s's machine with option %d (%s)", u, offer.q, offer.t, tostring(sh.owner), tonumber(args.a) or 0, table.concat(paid, " "))
    say(p, "IGUI_LWSV_Bought", tostring(offer.q), typeName(offer.t))
    local owner = playerByName(sh.owner)
    if owner and owner ~= p then say(owner, "IGUI_LWSV_Sold", u, typeName(offer.t)) end
    tellShop(p, args)
end

-- ------------------------------------------------------------------ dispatch (LWS_Server calls V.handle)
V.HANDLERS = { vPlace = V.place, vRemove = V.remove, vOffers = V.offers, vBuy = V.buy, vLook = V.look }
V.lastAt = {}
function V.handle(p, command, args)
    local f = V.HANDLERS[command]
    if not f or not p then return false end
    local key = userOf(p) .. ":" .. command
    local t = nowMs()
    if V.lastAt[key] and t - V.lastAt[key] < 250 then LWS.logOnce("vflood:" .. key, "Vending", "%s sends %s too fast -- extra ones dropped", userOf(p), command); return true end
    V.lastAt[key] = t
    local ok, err = pcall(f, p, type(args) == "table" and args or {})
    if not ok then LOG("%s from %s FAILED: %s", command, userOf(p), tostring(err)) end
    return true
end

-- ------------------------------------------------------------------ the owner guard
function V.mayTouch(p, cont)
    if not cont then return true end
    local parent = call(cont, "getParent")
    local sh = parent and V.machineContainer(parent) and V.shopOf(parent)
    if not sh or not sh.owner then return true end
    if userOf(p) == sh.owner then return true end
    return LWS.isAdmin(p)
end
function V.installGuard()
    if V.guardOn or not ISInventoryTransferAction or not ISInventoryTransferAction.isValid then return end
    V.guardOn = true
    local orig = ISInventoryTransferAction.isValid
    ISInventoryTransferAction.isValid = function(self, ...)
        local p = self and self.character
        if p and (not V.mayTouch(p, self.srcContainer) or not V.mayTouch(p, self.destContainer)) then
            LWS.logOnce("vguard:" .. userOf(p), "Vending", "%s may not move items in or out of someone's vending machine (buy through the shop) -- later ones not logged", userOf(p))
            return false
        end
        return orig(self, ...)
    end
    LOG("vending machine guard on (ISInventoryTransferAction.isValid wrapped)")
end
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(V.installGuard) end
    if Events.OnGameStart then Events.OnGameStart.Add(V.installGuard) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(V.installGuard) end
end

return V
