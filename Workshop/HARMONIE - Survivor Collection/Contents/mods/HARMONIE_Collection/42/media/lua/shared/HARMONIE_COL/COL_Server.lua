--============================================================================
-- HARMONIE - Survivor Collection: the authority side (single player: this
-- game; multiplayer: the server). Clients only ask; everything is checked
-- again here. Module "HARMONIE_COL":
--   ask                       -> "state"
--   submit {id}               hand one carried item in (a slot not filled yet)
--   submitAll                 every carried item that fills an empty slot
--   exchange {i}              buy exchange row i with survival points
--   useBuff {cat}             (BuffMode 2) start a full category's buff
--   claim / unclaim {x,y,z,i} a vending machine becomes / stops being your shop
--   offers {x,y,z,i,offers}   the owner's price list
--   buy {x,y,z,i,o,a}         pay option a of offer o
-- Answers: "state", "msg" {key, a1, a2} (a halo line), "shop" {x,y,z,i} (look again).
--============================================================================

require "HARMONIE_COL/COL_Core"
local COL = HARMONIE_COL
local SV = {}
COL.Server = SV
local log, call = COL.log, COL.call

-- ------------------------------------------------------------------ players
local function onlinePlayers()
    local out = {}
    if isServer and isServer() then
        local list = getOnlinePlayers and getOnlinePlayers()
        if list then for i = 0, list:size() - 1 do out[#out + 1] = list:get(i) end end
    else
        for i = 0, 3 do
            local p = getSpecificPlayer and getSpecificPlayer(i)
            if p then out[#out + 1] = p end
        end
    end
    return out
end
SV.onlinePlayers = onlinePlayers
local function playerByName(u)
    for _, p in ipairs(onlinePlayers()) do if COL.userOf(p) == u then return p end end
    return nil
end

local function stateOf(r)
    local got = {}
    for k, v in pairs(r.got or {}) do if v then got[k] = 1 end end
    local act, cd = {}, {}
    for k, v in pairs(r.act or {}) do act[k] = v end
    for k, v in pairs(r.cd or {}) do cd[k] = v end
    return { got = got, pts = r.pts, earned = r.earned, act = act, cd = cd, now = COL.nowMs() }
end
function SV.sendState(who)
    local u = COL.userOf(who)
    local r = COL.rec(u)
    local data = stateOf(r)
    if isServer and isServer() then
        local p = type(who) ~= "string" and who or playerByName(u)
        if p and sendServerCommand then sendServerCommand(p, COL.NET, "state", data) end
    elseif COL.onState then
        COL.onState(data)
    end
end
local function say(p, key, a1, a2)
    if isServer and isServer() then
        if p and sendServerCommand then sendServerCommand(p, COL.NET, "msg", { key = key, a1 = a1, a2 = a2 }) end
    elseif COL.onMsg then
        COL.onMsg({ key = key, a1 = a1, a2 = a2 })
    end
end
SV.say = say

local function isAdmin(p)
    if HARMONIE_AdminTest and HARMONIE_AdminTest.serverAllows then
        local ok, v = pcall(HARMONIE_AdminTest.serverAllows, p)
        if ok and v then return true end
    end
    local lvl = call(p, "getAccessLevel")
    lvl = lvl and tostring(lvl):lower() or ""
    return lvl == "admin" or lvl == "moderator"
end

-- ------------------------------------------------------------------ item moves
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
local function giveNew(p, fullType)
    local inv = call(p, "getInventory")
    local it = inv and call(inv, "AddItem", fullType)
    if it and isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
    return it
end

-- ------------------------------------------------------------------ collection
local function catDone(p, r, catId, u)
    if COL.complete(r, catId) then
        log("Collection", "%s completed the category %s", u, catId)
        say(p, "IGUI_COL_CatDone", catId)
    end
end
local function handIn(p, r, u, it, cont)
    local ft = COL.typeOf(it)
    local slot = COL.slotOf(ft)
    if not slot then return false, "notCollect" end
    if r.got[slot.key] then return false, "have" end
    local why = COL.keptWhy(p, it)
    if why then return false, why end
    if not removeFrom(cont, it) then return false, "remove" end
    r.got[slot.key] = 1
    local n = math.floor(COL.svNum("PointsPerItem", 0, 100))
    r.pts = r.pts + n
    r.earned = r.earned + n
    log("Collection", "%s handed in %s (slot %s, %s) +%d point(s) -> %d", u, tostring(ft), slot.key, slot.cat, n, r.pts)
    for _, f in ipairs(COL.listeners) do pcall(f, u, n, "collection") end
    return true, slot
end

function SV.submit(p, args)
    local r, u = COL.rec(p)
    local it, cont = COL.findCarried(p, args and args.id)
    if not it then log("Collection", "%s: item %s not carried -- refused", u, tostring(args and args.id)); say(p, "IGUI_COL_Why_gone"); return end
    local ok, res = handIn(p, r, u, it, cont)
    if not ok then say(p, "IGUI_COL_Why_" .. tostring(res)); log("Collection", "%s: %s not handed in (%s)", u, tostring(COL.typeOf(it)), tostring(res)); return end
    say(p, "IGUI_COL_HandedIn", COL.itemName(it), tostring(math.floor(COL.svNum("PointsPerItem", 0, 100))))
    catDone(p, r, res.cat, u)
    SV.sendState(p)
end

function SV.submitAll(p)
    local r, u = COL.rec(p)
    local list = {}
    local seenKey = {}
    COL.eachCarried(p, function(it, cont)
        local slot = COL.slotOf(COL.typeOf(it))
        if slot and not r.got[slot.key] and not seenKey[slot.key] and not COL.keptWhy(p, it) then
            seenKey[slot.key] = true
            list[#list + 1] = { it = it, cont = cont }
        end
    end)
    local n, cats = 0, {}
    for _, e in ipairs(list) do
        local ok, res = handIn(p, r, u, e.it, e.cont)
        if ok then n = n + 1; cats[res.cat] = true end
    end
    log("Collection", "%s handed in everything new: %d item(s)", u, n)
    say(p, n > 0 and "IGUI_COL_HandedInAll" or "IGUI_COL_NothingNew", tostring(n), tostring(n * math.floor(COL.svNum("PointsPerItem", 0, 100))))
    for c in pairs(cats) do catDone(p, r, c, u) end
    SV.sendState(p)
end

function SV.exchange(p, args)
    local r, u = COL.rec(p)
    local list = COL.exchangeList()
    local row = list[tonumber(args and args.i) or -1]
    if not row then log("Exchange", "%s: no row %s", u, tostring(args and args.i)); return end
    if r.pts < row.cost then say(p, "IGUI_COL_Why_points"); return end
    if not COL.API.spend(u, row.cost, "exchange " .. row.type) then say(p, "IGUI_COL_Why_points"); return end
    local it = giveNew(p, row.type)
    if not it then
        COL.API.add(u, row.cost, "exchange refund " .. row.type)
        log("Exchange", "%s: could not make %s -- points given back", u, row.type)
        return
    end
    say(p, "IGUI_COL_Got", COL.itemName(it), tostring(row.cost))
    SV.sendState(p)
end

function SV.useBuff(p, args)
    local r, u = COL.rec(p)
    local cat = args and tostring(args.cat or "")
    if COL.svNum("BuffMode", 1, 2) ~= 2 then return end
    if not COL.complete(r, cat) then say(p, "IGUI_COL_Why_notDone"); return end
    local now = COL.nowMs()
    if (tonumber(r.cd[cat]) or 0) > now then say(p, "IGUI_COL_Why_cooldown"); return end
    local mins = COL.svNum("BuffMinutes", 1, 600)
    r.act[cat] = now + mins * 60000
    r.cd[cat] = r.act[cat] + COL.svNum("BuffCooldownMinutes", 0, 6000) * 60000
    log("Buff", "%s started the %s buff for %d real minutes", u, cat, mins)
    say(p, "IGUI_COL_BuffOn", cat, tostring(mins))
    SV.sendState(p)
end

-- every game minute: full categories' buffs, by the REAL minutes passed
SV.lastFx = {}
local statWarned = {}
function SV.applyBuffs(p, mins)
    local r = COL.rec(p)
    local okS, stats = pcall(function() return p:getStats() end)
    if not okS or not stats or not CharacterStat then return 0 end
    local str = COL.svNum("BuffStrength", 0, 5)
    local now, n = COL.nowMs(), 0
    for _, cat in ipairs(COL.CATS) do
        local fx = COL.BUFFS[cat.id]
        if fx and COL.buffActive(r, cat.id, now) then
            n = n + 1
            for _, e in ipairs(fx) do
                local stat = CharacterStat[e[1]]
                if stat then
                    pcall(function()
                        local v = tonumber(stats:get(stat)) or 0
                        local hi = COL.STAT_MAX[e[1]] or 100
                        local nv = math.max(0, math.min(hi, v + e[2] * (COL.STAT_SCALE[e[1]] or 1) * str * mins))
                        if nv ~= v then stats:set(stat, nv) end
                    end)
                elseif not statWarned[e[1]] then
                    statWarned[e[1]] = true
                    log("Buff", "CharacterStat.%s does not exist in this game version -- that part is skipped", e[1])
                end
            end
        end
    end
    return n
end
function SV.everyMinute()
    if not COL.isAuthority() then return end
    local now = COL.nowMs()
    for _, p in ipairs(onlinePlayers()) do
        local u = COL.userOf(p)
        local last = SV.lastFx[u]
        if not last then SV.lastFx[u] = now
        else
            local mins = math.floor((now - last) / 60000)
            if mins >= 1 then
                SV.lastFx[u] = last + mins * 60000
                local n = SV.applyBuffs(p, math.min(5, mins))
                if n > 0 then COL.logOnce("buffrun:" .. u, "Buff", "%s: %d category buff(s) working (later minutes not logged)", u, n) end
            end
        end
    end
end

-- ------------------------------------------------------------------ vending machines
function COL.machineContainer(obj)
    local c = call(obj, "getContainer")
    if not c then return nil end
    local t = tostring(call(c, "getType") or ""):lower()
    if t:find("vending", 1, true) then return c end
    return nil
end
-- the machine on square x,y,z, i-th object of the square
function COL.findMachine(x, y, z, i)
    local cell = getCell and getCell()
    local sq = cell and call(cell, "getGridSquare", tonumber(x), tonumber(y), tonumber(z))
    local objs = sq and call(sq, "getObjects")
    if not objs then return nil end
    i = tonumber(i)
    if i and i >= 0 and i < objs:size() then
        local o = objs:get(i)
        if COL.machineContainer(o) then return o, sq end
    end
    return nil
end
function COL.machineKey(obj)
    local sq = call(obj, "getSquare")
    local objs = sq and call(sq, "getObjects")
    if not objs then return nil end
    local idx = call(objs, "indexOf", obj)
    if idx == nil then
        for k = 0, objs:size() - 1 do if objs:get(k) == obj then idx = k end end
    end
    return { x = call(sq, "getX"), y = call(sq, "getY"), z = call(sq, "getZ"), i = idx }
end
function COL.shopOf(obj)
    local md = obj and call(obj, "getModData")
    return md and md.HCOL_Shop or nil
end
local function transmit(obj)
    if isServer and isServer() then pcall(function() obj:transmitModData() end) end
end
local function machineFrom(p, args)
    local obj = args and COL.findMachine(args.x, args.y, args.z, args.i)
    if not obj then log("Shop", "%s: no vending machine at %s,%s,%s #%s", COL.userOf(p), tostring(args and args.x), tostring(args and args.y), tostring(args and args.z), tostring(args and args.i)); say(p, "IGUI_COL_Why_noMachine"); return nil end
    -- the server checks the player stands near it (6 tiles, same floor)
    local px, py, pz = call(p, "getX") or 0, call(p, "getY") or 0, call(p, "getZ") or 0
    if math.abs(px - args.x) > 6 or math.abs(py - args.y) > 6 or math.floor(pz) ~= math.floor(args.z) then
        log("Shop", "%s is too far from the machine -- refused", COL.userOf(p)); say(p, "IGUI_COL_Why_far"); return nil
    end
    return obj
end
local function tellShop(p, args)
    if isServer and isServer() then
        if p and sendServerCommand then sendServerCommand(p, COL.NET, "shop", { x = args.x, y = args.y, z = args.z, i = args.i }) end
    elseif COL.onShop then COL.onShop(args) end
end

function SV.claim(p, args)
    if not COL.on("VendingEnabled") then say(p, "IGUI_COL_Why_off"); return end
    local obj = machineFrom(p, args); if not obj then return end
    local u = COL.userOf(p)
    local sh = COL.shopOf(obj)
    if sh and sh.owner and sh.owner ~= "" then say(p, "IGUI_COL_Why_owned", tostring(sh.owner)); return end
    local st = COL.store()
    st.shops = st.shops or {}
    local mine = 0
    for _, owner in pairs(st.shops) do if owner == u then mine = mine + 1 end end
    local max = math.floor(COL.svNum("VendingMaxPerMachine", 0, 50))
    if max > 0 and mine >= max and not isAdmin(p) then say(p, "IGUI_COL_Why_maxShops", tostring(max)); return end
    local md = obj:getModData()
    md.HCOL_Shop = { owner = u, offers = {} }
    st.shops[args.x .. "," .. args.y .. "," .. args.z .. "," .. tostring(args.i)] = u
    transmit(obj)
    log("Shop", "%s claimed the vending machine at %s,%s,%s", u, tostring(args.x), tostring(args.y), tostring(args.z))
    say(p, "IGUI_COL_Claimed")
    tellShop(p, args)
end

function SV.unclaim(p, args)
    local obj = machineFrom(p, args); if not obj then return end
    local u = COL.userOf(p)
    local sh = COL.shopOf(obj)
    if not sh then return end
    if sh.owner ~= u and not isAdmin(p) then say(p, "IGUI_COL_Why_notOwner"); return end
    obj:getModData().HCOL_Shop = nil
    local st = COL.store()
    if st.shops then st.shops[args.x .. "," .. args.y .. "," .. args.z .. "," .. tostring(args.i)] = nil end
    transmit(obj)
    log("Shop", "%s gave up the vending machine at %s,%s,%s (owner was %s)", u, tostring(args.x), tostring(args.y), tostring(args.z), tostring(sh.owner))
    say(p, "IGUI_COL_Unclaimed")
    tellShop(p, args)
end

-- a price option: list of { k = "i", t = type, n } / { k = "p", n } / { k = "c", n }
local function cleanOffers(list)
    local out = {}
    local sm = ScriptManager and ScriptManager.instance
    local maxO = math.floor(COL.svNum("VendingMaxOffers", 1, 100))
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
                    elseif k == "p" and COL.on("VendingPoints") then opt[#opt + 1] = { k = "p", n = n }
                    elseif k == "c" and COL.Currency then opt[#opt + 1] = { k = "c", n = n } end
                end
                if #opt > 0 then alts[#alts + 1] = opt end
            end
            if #alts > 0 then out[#out + 1] = { t = t, q = q, alts = alts } end
        end
    end
    return out
end
SV.cleanOffers = cleanOffers

function SV.offers(p, args)
    local obj = machineFrom(p, args); if not obj then return end
    local u = COL.userOf(p)
    local sh = COL.shopOf(obj)
    if not sh or sh.owner ~= u then say(p, "IGUI_COL_Why_notOwner"); return end
    sh.offers = cleanOffers(args.offers)
    obj:getModData().HCOL_Shop = sh
    transmit(obj)
    log("Shop", "%s set %d offer(s) on the machine at %s,%s,%s", u, #sh.offers, tostring(args.x), tostring(args.y), tostring(args.z))
    say(p, "IGUI_COL_OffersSaved", tostring(#sh.offers))
    tellShop(p, args)
end

-- the machine's items of a type (not favourites)
local function stockOf(cont, t)
    local out = {}
    local items = cont and call(cont, "getItems")
    if items then
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it and COL.typeOf(it) == t and not call(it, "isFavorite") then out[#out + 1] = it end
        end
    end
    return out
end
COL.stockOf = stockOf
-- what a buyer can pay with: carried, not worn / equipped / favourite
local function payItems(p, t)
    local out = {}
    COL.eachCarried(p, function(it, cont)
        if COL.typeOf(it) == t and not COL.keptWhy(p, it) and not (instanceof and instanceof(it, "InventoryContainer") and it:getInventory() and it:getInventory():getItems():size() > 0) then
            out[#out + 1] = { it = it, cont = cont }
        end
    end)
    return out
end
COL.payItems = payItems
-- can p pay option a? -> ok, why
function COL.canPay(p, a)
    for _, e in ipairs(a or {}) do
        if e.k == "i" then
            if #payItems(p, e.t) < e.n then return false, "price" end
        elseif e.k == "p" then
            if not COL.on("VendingPoints") then return false, "price" end
            if COL.isAuthority() then
                if COL.API.points(p) < e.n then return false, "points" end
            elseif COL.API.myPoints() < e.n then return false, "points" end
        elseif e.k == "c" then
            local c = COL.Currency
            if not c then return false, "currency" end
            if COL.isAuthority() then
                local ok, bal = pcall(c.balance, p)
                if not ok or (tonumber(bal) or 0) < e.n then return false, "currency" end
            end
        end
    end
    return true
end

function SV.buy(p, args)
    if not COL.on("VendingEnabled") then say(p, "IGUI_COL_Why_off"); return end
    local obj = machineFrom(p, args); if not obj then return end
    local u = COL.userOf(p)
    local sh = COL.shopOf(obj)
    local offer = sh and sh.offers and sh.offers[tonumber(args.o) or -1]
    local alt = offer and offer.alts[tonumber(args.a) or -1]
    if not alt then say(p, "IGUI_COL_Why_noOffer"); return end
    if sh.owner == u then say(p, "IGUI_COL_Why_own"); return end
    local cont = COL.machineContainer(obj)
    local goods = stockOf(cont, offer.t)
    if #goods < offer.q then say(p, "IGUI_COL_Why_sold"); return end
    local ok, why = COL.canPay(p, alt)
    if not ok then say(p, "IGUI_COL_Why_" .. tostring(why)); return end
    -- take the payment: items go INTO the machine (the owner empties it)
    local paid = {}
    for _, e in ipairs(alt) do
        if e.k == "i" then
            local have = payItems(p, e.t)
            for k = 1, e.n do
                local h = have[k]
                if h and removeFrom(h.cont, h.it) then addTo(cont, h.it); paid[#paid + 1] = COL.typeOf(h.it) end
            end
        elseif e.k == "p" then
            if COL.API.spend(u, e.n, "shop of " .. tostring(sh.owner)) then COL.API.add(sh.owner, e.n, "shop sale to " .. u) end
        elseif e.k == "c" then
            local c = COL.Currency
            local okT, took = pcall(c.take, p, e.n)
            if okT and took then pcall(c.give, sh.owner, e.n) else log("Shop", "%s: currency take of %d failed", u, e.n) end
        end
    end
    -- hand the goods over
    local inv = call(p, "getInventory")
    for k = 1, offer.q do
        local it = goods[k]
        if it and removeFrom(cont, it) then addTo(inv, it) end
    end
    log("Shop", "%s bought %dx %s from %s's machine with option %d (%s)", u, offer.q, offer.t, tostring(sh.owner), tonumber(args.a) or 0, table.concat(paid, " "))
    say(p, "IGUI_COL_Bought", tostring(offer.q), COL.typeName(offer.t))
    local owner = playerByName(sh.owner)
    if owner and owner ~= p then say(owner, "IGUI_COL_Sold", u, COL.typeName(offer.t)) end
    SV.sendState(p)
    tellShop(p, args)
end

-- ------------------------------------------------------------------ dispatch
SV.HANDLERS = {
    ask = function(p) SV.sendState(p) end,
    submit = SV.submit, submitAll = SV.submitAll, exchange = SV.exchange, useBuff = SV.useBuff,
    claim = SV.claim, unclaim = SV.unclaim, offers = SV.offers, buy = SV.buy,
}
SV.lastAt = {}
function SV.handle(p, command, args)
    if not p then return end
    if not COL.on("Enabled") and command ~= "ask" then return end
    local f = SV.HANDLERS[command]
    if not f then log("Net", "unknown command %s -- dropped", tostring(command)); return end
    -- 250 ms per player per command (a flood is dropped and logged once)
    local key = COL.userOf(p) .. ":" .. tostring(command)
    local now = COL.nowMs()
    if SV.lastAt[key] and now - SV.lastAt[key] < 250 then COL.logOnce("flood:" .. key, "Net", "%s sends %s too fast -- extra ones dropped", COL.userOf(p), tostring(command)); return end
    SV.lastAt[key] = now
    local ok, err = pcall(f, p, type(args) == "table" and args or {})
    if not ok then log("Net", "%s from %s FAILED: %s", tostring(command), COL.userOf(p), tostring(err)) end
end

if Events then
    if Events.OnClientCommand then
        Events.OnClientCommand.Add(function(module, command, player, args)
            if module ~= COL.NET then return end
            SV.handle(player, command, args)
        end)
    end
    if Events.EveryOneMinute then Events.EveryOneMinute.Add(function() pcall(SV.everyMinute) end) end
    local function boot() if COL.buildIndex and not COL.SLOTS then COL.buildIndex() end end
    if Events.OnGameBoot then Events.OnGameBoot.Add(boot) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(boot) end
    if Events.OnGameStart then Events.OnGameStart.Add(boot) end
end

return SV
