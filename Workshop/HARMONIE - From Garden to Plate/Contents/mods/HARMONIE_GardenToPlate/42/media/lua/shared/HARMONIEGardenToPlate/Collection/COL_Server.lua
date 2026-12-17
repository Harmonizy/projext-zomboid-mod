--============================================================================
-- GTP Survivor Collection tab: the authority side (single player: this
-- game; multiplayer: the server). Clients only ask; everything is checked
-- again here. Module "HARMONIE_COL":
--   ask                       -> "state"
--   submit {id}               hand one carried item in (a slot not filled yet)
--   submitAll                 every carried item that fills an empty slot
--   exchange {i}              buy exchange row i with survival points
--   useBuff {cat}             (BuffMode 2) start a full category's buff
-- Answers: "state", "msg" {key, a1, a2} (a halo line).
-- (GTP 1.14.0: the player vending machines moved to Life With Style.)
--============================================================================

require "HARMONIEGardenToPlate/Collection/COL_Core"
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

-- ------------------------------------------------------------------ dispatch
SV.HANDLERS = {
    ask = function(p) SV.sendState(p) end,
    submit = SV.submit, submitAll = SV.submitAll, exchange = SV.exchange, useBuff = SV.useBuff,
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
