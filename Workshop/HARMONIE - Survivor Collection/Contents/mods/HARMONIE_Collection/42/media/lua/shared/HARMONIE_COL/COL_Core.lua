--============================================================================
-- HARMONIE - Survivor Collection: core (shared)
--
-- Owner 2026-12-17 ("a Collection tab: insects, fish, animal products, the
-- skulls of every hunted animal, foraged herbs, ground resources, everything
-- found by foraging, kids' toys, plushies, key rings, things of no use for
-- survival, every watch, any jewellery, underwear -- what vanilla has; like
-- slots holding items, anything you have can be handed in; filters,
-- categories, kinds; a full category gives a buff for good, or for a while
-- with a cooldown; every hand-in is 1 survival point, saved up, to trade for
-- things -- or for other mods to use"), and the player-run vending machine
-- ("a food vending machine"; the owner sets what each item trades for -- any
-- item, how many, alternatives, bundles; leave room for the server currency
-- another developer will plug in).
--
-- Data: COL_Data.lua (tools/gen_collection.py) = categories of slots; a slot
-- is one kind of item (alt = other types that fill it too).
-- Records live with the AUTHORITY (single player: here; MP: the server) in
-- the world's global ModData "HARMONIE_COL", players[username] =
--   { got = { [slotKey] = 1 }, pts = points now, earned = all points ever,
--     act = { [cat] = untilMs }, cd = { [cat] = untilMs } }
-- Clients get a copy ("state") after every change.
--============================================================================

HARMONIE_COL = HARMONIE_COL or {}
local COL = HARMONIE_COL
COL.NET = "HARMONIE_COL"
COL.SV_NS = "HARMONIE_Collection"

-- ------------------------------------------------------------------ log
local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function COL.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_COL][" .. tostring(tag) .. "][" .. side() .. "] " .. (ok and msg or tostring(fmt)))
end
local seen = {}
function COL.logOnce(key, tag, fmt, ...)
    if seen[key] then return end
    seen[key] = true
    COL.log(tag, fmt, ...)
end
local log = COL.log

function COL.nowMs() return getTimestampMs and getTimestampMs() or 0 end
function COL.isAuthority() return not (isClient and isClient()) end
function COL.userOf(p)
    if type(p) == "string" then return p end
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and n and tostring(n) or "?"
end

-- ------------------------------------------------------------------ sandbox
COL.SV_DEFAULTS = {
    Enabled = true, PointsPerItem = 1, BuffMode = 1, BuffStrength = 1.0, BuffMinutes = 30, BuffCooldownMinutes = 120,
    ExchangeList = "Base.Bandage 3/Base.Pills 5/Base.Disinfectant 6/Base.Antibiotics 15/Base.Battery 4/Base.Matches 2/Base.Lighter 6/Base.WaterBottle 2/Base.TinnedBeans 3/Base.CannedCorn 3/Base.Needle 4/Base.Thread 3/Base.SewingKit 10/Base.DuctTape 5/Base.Nails 2/Base.Screws 2/Base.Torch 8/Base.Hammer 12/Base.Saw 12/Base.Axe 25",
    VendingEnabled = true, VendingPoints = true, VendingMaxOffers = 20, VendingMaxPerMachine = 1,
}
function COL.sv(name)
    local t = SandboxVars and SandboxVars[COL.SV_NS]
    local v = t and t[name]
    if v == nil then return COL.SV_DEFAULTS[name] end
    return v
end
function COL.svNum(name, lo, hi)
    local v = tonumber(COL.sv(name)) or tonumber(COL.SV_DEFAULTS[name]) or 0
    if v ~= v then v = tonumber(COL.SV_DEFAULTS[name]) or 0 end
    if lo and v < lo then v = lo end
    if hi and v > hi then v = hi end
    return v
end
function COL.on(name) return COL.sv(name) == true end

-- ------------------------------------------------------------------ index
COL.CATS = {}          -- list, in order
COL.CAT = {}           -- id -> category
COL.SLOT_OF = {}       -- full type -> { cat = id, key = slot key }
function COL.buildIndex()
    COL.CATS, COL.CAT, COL.SLOT_OF = {}, {}, {}
    local sm = ScriptManager and ScriptManager.instance
    local kept, dropped = 0, 0
    for _, c in ipairs(COL.DATA or {}) do
        local cat = { id = c.id, icon = c.icon, group = c.group, slots = {} }
        for _, s in ipairs(c.slots or {}) do
            -- a type this game does not have (another version) is left out
            local ok = (not sm) or (sm.getItem and sm:getItem(s.key) ~= nil)
            if not ok and s.alt then
                for _, a in ipairs(s.alt) do if sm:getItem(a) ~= nil then ok = true end end
            end
            if ok then
                cat.slots[#cat.slots + 1] = s
                COL.SLOT_OF[s.key] = { cat = c.id, key = s.key }
                for _, a in ipairs(s.alt or {}) do COL.SLOT_OF[a] = { cat = c.id, key = s.key } end
                kept = kept + 1
            else
                dropped = dropped + 1
            end
        end
        if #cat.slots > 0 then
            COL.CATS[#COL.CATS + 1] = cat
            COL.CAT[c.id] = cat
        end
    end
    COL.SLOTS = kept
    log("Index", "%d categories, %d slots (%d left out: not in this game)", #COL.CATS, kept, dropped)
end
function COL.slotOf(fullType) return fullType and COL.SLOT_OF[fullType] or nil end

-- ------------------------------------------------------------------ buffs
-- What a full category gives, in POINTS out of 100 per REAL minute (0-1 stats
-- are scaled by STAT_SCALE). Small, never health, no endurance, no panic.
COL.BUFFS = {
    insects = { { "BOREDOM", -1.0 } },
    fish = { { "STRESS", -1.0 } },
    animal = { { "FATIGUE", -0.4 } },
    skulls = { { "UNHAPPINESS", -1.0 } },
    herbs = { { "PAIN", -1.0 } },
    wild = { { "BOREDOM", -0.6 }, { "UNHAPPINESS", -0.4 } },
    ground = { { "FATIGUE", -0.4 } },
    toys = { { "BOREDOM", -2.0 } },
    plush = { { "STRESS", -1.0 }, { "UNHAPPINESS", -1.0 } },
    keyrings = { { "UNHAPPINESS", -1.0 } },
    junk = { { "BOREDOM", -1.0 } },
    watches = { { "FATIGUE", -0.3 } },
    jewelry = { { "UNHAPPINESS", -2.0 } },
    underwear = { { "DISCOMFORT", -2.0 } },
}
COL.STAT_SCALE = { FATIGUE = 0.01, STRESS = 0.01, FOOD_SICKNESS = 0.01 }
COL.STAT_MAX = { FATIGUE = 1, STRESS = 1, FOOD_SICKNESS = 1 }

-- ------------------------------------------------------------------ exchange list
-- sandbox ExchangeList: "Base.Bandage 3/Base.Pills 5" (type, a space, points;
-- "/" between). No comma or "=": the sandbox file splits on them.
function COL.exchangeList()
    local raw = tostring(COL.sv("ExchangeList") or "")
    if COL._exRaw == raw and COL._ex then return COL._ex end
    local out = {}
    local sm = ScriptManager and ScriptManager.instance
    for part in raw:gmatch("[^/]+") do
        local t, n = part:match("^%s*(%S+)%s+(%d+)%s*$")
        n = tonumber(n)
        if t and n and n > 0 then
            if not t:find("%.") then t = "Base." .. t end
            if (not sm) or sm:getItem(t) ~= nil then out[#out + 1] = { type = t, cost = math.floor(n) }
            else COL.logOnce("ex:" .. t, "Exchange", "ExchangeList: %s is not an item in this game -- left out", t) end
        elseif part:match("%S") then
            COL.logOnce("exbad:" .. part, "Exchange", "ExchangeList: could not read '%s' (write: Base.Type 5)", part)
        end
    end
    COL._exRaw, COL._ex = raw, out
    return out
end

-- ------------------------------------------------------------------ records (authority)
function COL.store()
    if not ModData then return { players = {} } end
    local d = ModData.getOrCreate("HARMONIE_COL")
    d.players = d.players or {}
    return d
end
function COL.rec(who)
    local u = COL.userOf(who)
    local st = COL.store()
    local r = st.players[u]
    if not r then
        r = { got = {}, pts = 0, earned = 0, act = {}, cd = {} }
        st.players[u] = r
    end
    r.got = r.got or {}; r.act = r.act or {}; r.cd = r.cd or {}
    r.pts = tonumber(r.pts) or 0; r.earned = tonumber(r.earned) or 0
    return r, u
end
-- category progress on a record (or a client's copy): have, total
function COL.progress(r, catId)
    local cat = COL.CAT[catId]
    if not cat then return 0, 0 end
    local have = 0
    for _, s in ipairs(cat.slots) do if r and r.got and r.got[s.key] then have = have + 1 end end
    return have, #cat.slots
end
function COL.complete(r, catId)
    local have, total = COL.progress(r, catId)
    return total > 0 and have >= total
end
-- is the category's buff working now?
function COL.buffActive(r, catId, nowMs)
    if not COL.complete(r, catId) then return false end
    if tonumber(COL.svNum("BuffMode", 1, 2)) == 1 then return true end
    local untilMs = r.act and tonumber(r.act[catId]) or 0
    return untilMs > (nowMs or COL.nowMs())
end

-- ------------------------------------------------------------------ points API
-- For other mods (see README): works on the authority (single player or the
-- server). On an MP client use COL.API.myPoints() (the last copy) and send
-- your own server command to spend points from your server code.
COL.API = COL.API or {}
COL.listeners = COL.listeners or {}
local function changed(u, delta, why)
    for _, f in ipairs(COL.listeners) do pcall(f, u, delta, why) end
    if COL.Server and COL.Server.sendState then COL.Server.sendState(u) end
end
function COL.API.points(who)
    if not COL.isAuthority() then return COL.API.myPoints() end
    local r = COL.rec(who)
    return r.pts
end
function COL.API.add(who, n, why)
    if not COL.isAuthority() then log("API", "add called on an MP client -- ignored (%s)", tostring(why)); return false end
    n = math.floor(tonumber(n) or 0)
    if n <= 0 then return false end
    local r, u = COL.rec(who)
    r.pts = r.pts + n
    r.earned = r.earned + n
    log("Points", "%s +%d (%s) -> %d", u, n, tostring(why or "?"), r.pts)
    changed(u, n, why)
    return true
end
function COL.API.spend(who, n, why)
    if not COL.isAuthority() then log("API", "spend called on an MP client -- ignored (%s)", tostring(why)); return false end
    n = math.floor(tonumber(n) or 0)
    if n <= 0 then return false end
    local r, u = COL.rec(who)
    if r.pts < n then return false end
    r.pts = r.pts - n
    log("Points", "%s -%d (%s) -> %d", u, n, tostring(why or "?"), r.pts)
    changed(u, -n, why)
    return true
end
function COL.API.onChange(fn) if type(fn) == "function" then COL.listeners[#COL.listeners + 1] = fn end end
function COL.API.myPoints() return COL.mine and tonumber(COL.mine.pts) or 0 end

-- ------------------------------------------------------------------ server currency hook
-- Another developer plugs the server's own money in here:
--   HARMONIE_COL.setCurrency({
--       name = function() return "Dollars" end,           -- shown in prices
--       balance = function(player) return 0 end,          -- authority side
--       take = function(player, n) return true end,       -- true when taken
--       give = function(username, n) return true end,     -- the shop owner gets it
--   })
-- Until then no price can be in currency (the shop editor hides it).
COL.Currency = COL.Currency or nil
function COL.setCurrency(c)
    if type(c) ~= "table" or type(c.take) ~= "function" or type(c.give) ~= "function" or type(c.balance) ~= "function" then
        log("Currency", "setCurrency needs a table with balance / take / give functions -- not set")
        return false
    end
    COL.Currency = c
    log("Currency", "server currency plugged in: %s", tostring(type(c.name) == "function" and c.name() or "?"))
    return true
end
function COL.currencyName()
    local c = COL.Currency
    if c and type(c.name) == "function" then
        local ok, n = pcall(c.name)
        if ok and n then return tostring(n) end
    end
    return getText and getText("IGUI_COL_Currency") or "Currency"
end

-- ------------------------------------------------------------------ item helpers
function COL.call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
function COL.typeOf(it) return COL.call(it, "getFullType") end
function COL.itemName(it)
    return tostring(COL.call(it, "getDisplayName") or COL.call(it, "getName") or COL.typeOf(it) or "?")
end
function COL.typeName(ft)
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    return sc and tostring(COL.call(sc, "getDisplayName") or ft) or tostring(ft)
end
-- never handed in / paid with: equipped, worn, favourite, attached
function COL.keptWhy(player, it)
    if COL.call(it, "isFavorite") then return "fav" end
    if player then
        if COL.call(player, "isEquipped", it) then return "equipped" end
        if COL.call(player, "isEquippedClothing", it) then return "worn" end
        if COL.call(player, "getPrimaryHandItem") == it or COL.call(player, "getSecondaryHandItem") == it then return "equipped" end
        if COL.call(player, "isAttachedItem", it) then return "attached" end
    end
    if COL.call(it, "getAttachedSlot") and (tonumber(COL.call(it, "getAttachedSlot")) or -1) >= 0 then return "attached" end
    return nil
end
-- every item a player carries (inventory + bags, 3 deep), fn(item, container)
function COL.eachCarried(player, fn)
    local inv = COL.call(player, "getInventory")
    local function walk(cont, depth)
        local items = cont and COL.call(cont, "getItems")
        if not items then return end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it then
                if fn(it, cont) == false then return false end
                if depth < 3 and instanceof and instanceof(it, "InventoryContainer") and it.getInventory then
                    if walk(it:getInventory(), depth + 1) == false then return false end
                end
            end
        end
    end
    walk(inv, 0)
end
function COL.findCarried(player, id)
    local found, where
    id = tonumber(id)
    if not id then return nil end
    COL.eachCarried(player, function(it, cont)
        if COL.call(it, "getID") == id then found, where = it, cont; return false end
    end)
    return found, where
end

return COL
