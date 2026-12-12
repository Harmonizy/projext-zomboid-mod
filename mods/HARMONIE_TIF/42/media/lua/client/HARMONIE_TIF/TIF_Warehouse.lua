--[[
    HARMONIE - TETRIS IS FUN: Warehouse Management (client only, 1.2.0).

      * Container ids (WH.idOf): which container this is, the same after a
        restart -- "inv" (my inventory), "i:<item id>" (a bag), "v:<vehicle
        sql id>:<part id>" (a car's seat / trunk), "w:x,y,z:<sprite>:<type>:<n>"
        (a world container: its square, the object's sprite, the container
        type, its number in the object). The floor and corpses have none.
      * Container Labels (TIF.Labels): a name, an icon and a colour for a
        container -- shown instead of the game's name everywhere in TIF.
        Saved for this player on this computer: Zomboid/Lua/HARMONIE_TIF_Labels.txt
        (sandbox EnableSharedContainerLabels stays a later version).
      * Minimum Reserve (TIF.Reserve): "keep N of this type on me" --
        Move All / Matching / Quick stack / Smart Routing never take a
        carried copy below N (a move the player picks by hand still can).
        Zomboid/Lua/HARMONIE_TIF_Reserve.txt.
      * Smart Routing (TIF.Routing): ordered rules "items matching <a TIF
        search> go to <container>". The first rule whose container is found
        and has room wins; a full one passes the item on to the next rule.
        No rule -> (setting routeFallback) the nearest box that already holds
        the type, else it stays. Protected items and the reserve stay.
        Zomboid/Lua/HARMONIE_TIF_Rules.txt.
      * Auto Learn (TIF.Routing.learn): rule suggestions from what a
        container holds (its mod, category, tier, fresh food, its most common
        types) -- the player ticks the ones to keep before they are saved.
      * Stock Overview (TIF.Stock): every type found around the player, how
        many in all and where.
    Nothing here asks the server: moves are TIF's queue (vanilla transfers).
]]--

require "HARMONIE_TIF/TIF_Transfer"
require "HARMONIE_TIF/TIF_Search"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.Warehouse = TIF.Warehouse or {}
local WH = TIF.Warehouse

local function clean(s, maxLen)
    s = tostring(s or ""):gsub("[|\r\n\t]", " ")
    s = TIF.trim(s)
    if maxLen then
        local ch = TIF.clusters(s)
        if #ch > maxLen then s = table.concat(ch, "", 1, maxLen) end
    end
    return s
end
WH.clean = clean

local function readLines(file)
    local out = {}
    pcall(function()
        local r = getFileReader and getFileReader(file, false)
        if not r then return end
        local line = r:readLine()
        while line do
            out[#out + 1] = tostring(line)
            line = r:readLine()
        end
        r:close()
    end)
    return out
end
local function writeLines(file, lines)
    local ok, err = pcall(function()
        local w = getFileWriter and getFileWriter(file, true, false)
        if not w then return end
        for _, l in ipairs(lines) do w:write(l .. "\n") end
        w:close()
    end)
    if not ok then TIF.logOnce("write:" .. file, "Warehouse", "writing %s FAILED: %s", file, tostring(err)) end
end
local function split(line)
    local parts = {}
    for p in (line .. "|"):gmatch("(.-)|") do parts[#parts + 1] = p end
    return parts
end

-- ------------------------------------------------------------------ container ids
function WH.idOf(e)
    if not e or not e.c then return nil end
    local kind = e.kind
    if kind == "inv" then return "inv" end
    if kind == "floor" or kind == "corpse" or kind == "pcorpse" then return nil end
    local holder = e.holder or call(e.c, "getContainingItem")
    if holder then
        local id = call(holder, "getID")
        return id and ("i:" .. tostring(id)) or nil
    end
    if kind == "vehicle" then
        local part = call(e.c, "getVehiclePart") or call(e.c, "getParent")
        local veh = part and call(part, "getVehicle")
        local vid = veh and tonumber(call(veh, "getSqlId"))
        if not vid or vid < 0 then vid = veh and (call(veh, "getKeyId") or call(veh, "getId")) end
        local pid = part and call(part, "getId")
        if vid and pid then return "v:" .. tostring(vid) .. ":" .. tostring(pid) end
        return nil
    end
    local obj = call(e.c, "getParent")
    local sq = e.sq or (obj and (call(obj, "getSquare") or call(obj, "getCurrentSquare")))
    if not obj or not sq then return nil end
    local spr = call(obj, "getSprite")
    local sname = (spr and call(spr, "getName")) or call(obj, "getSpriteName") or call(obj, "getObjectName") or "?"
    local idx = 0
    for k = 0, (tonumber(call(obj, "getContainerCount")) or 1) - 1 do
        if call(obj, "getContainerByIndex", k) == e.c then idx = k end
    end
    return string.format("w:%d,%d,%d:%s:%s:%d", tonumber(call(sq, "getX")) or 0, tonumber(call(sq, "getY")) or 0,
        tonumber(call(sq, "getZ")) or 0, clean(sname), clean(call(e.c, "getType") or "?"), idx)
end

-- the scanned entry with this id (nil = not around now)
function WH.entryById(id)
    if not id then return nil end
    for _, e in ipairs(TIF.Scan.list or {}) do if e.lid == id then return e end end
    return nil
end

-- ------------------------------------------------------------------ labels
TIF.Labels = TIF.Labels or { map = {}, loaded = false }
local LB = TIF.Labels
LB.FILE = "HARMONIE_TIF_Labels.txt"
LB.MAX_NAME = 24
LB.ICONS = { "box", "med", "food", "cold", "weapon", "tool", "ore", "gem", "car", "cloth", "book", "star" }
LB.COLORS = {
    { 0.36, 0.86, 0.74 }, { 0.95, 0.40, 0.35 }, { 1.00, 0.75, 0.30 }, { 0.45, 0.85, 0.45 },
    { 0.40, 0.65, 1.00 }, { 0.70, 0.45, 0.95 }, { 0.95, 0.55, 0.80 }, { 0.75, 0.75, 0.78 },
}

function LB.load()
    LB.map = {}
    local n = 0
    for _, line in ipairs(readLines(LB.FILE)) do
        local p = split(line)
        if p[1] == "L" and p[2] and p[2] ~= "" then
            LB.map[p[2]] = { icon = p[3] ~= "" and p[3] or "box", color = math.max(1, math.min(#LB.COLORS, tonumber(p[4]) or 1)), name = clean(p[5], LB.MAX_NAME) }
            n = n + 1
        end
    end
    LB.loaded = true
    TIF.log("Labels", "%d container label(s) loaded from Zomboid/Lua/%s", n, LB.FILE)
end
function LB.save()
    local lines = {}
    for id, l in pairs(LB.map) do
        lines[#lines + 1] = table.concat({ "L", id, l.icon or "box", tostring(l.color or 1), clean(l.name, LB.MAX_NAME) }, "|")
    end
    table.sort(lines)
    writeLines(LB.FILE, lines)
end
function LB.get(id)
    if not LB.loaded then LB.load() end
    return id and LB.map[id] or nil
end
-- fields: name / icon / color (nil = keep); returns the label
function LB.set(id, fields, why)
    if not id then return nil end
    if not LB.loaded then LB.load() end
    local l = LB.map[id] or { icon = "box", color = 1, name = "" }
    if fields.name ~= nil then l.name = clean(fields.name, LB.MAX_NAME) end
    if fields.icon ~= nil then l.icon = fields.icon end
    if fields.color ~= nil then l.color = fields.color end
    LB.map[id] = l
    LB.save()
    LB.gen = (LB.gen or 0) + 1
    TIF.log("Labels", "label of %s: \"%s\" icon %s colour %s (%s)", id, l.name, tostring(l.icon), tostring(l.color), tostring(why))
    for _, e in ipairs(TIF.Scan.list or {}) do if e.lid == id then LB.apply(e) end end
    return l
end
function LB.remove(id)
    if not LB.loaded then LB.load() end
    if not id or not LB.map[id] then return end
    LB.map[id] = nil
    LB.save()
    LB.gen = (LB.gen or 0) + 1
    TIF.log("Labels", "label of %s removed", id)
    for _, e in ipairs(TIF.Scan.list or {}) do if e.lid == id then LB.apply(e) end end
end
-- called by the scanner for every entry: id, label, shown name
function LB.apply(e)
    if e.baseName == nil then e.baseName = e.name end
    e.lid = e.lid or WH.idOf(e)
    e.label = LB.get(e.lid)
    if e.label and e.label.name ~= "" then e.name = e.label.name else e.name = e.baseName end
end
function LB.colorOf(l) return LB.COLORS[(l and l.color) or 1] or LB.COLORS[1] end

-- ------------------------------------------------------------------ reserve
TIF.Reserve = TIF.Reserve or { map = {}, loaded = false }
local RS = TIF.Reserve
RS.FILE = "HARMONIE_TIF_Reserve.txt"
RS.STEPS = { 0, 1, 2, 3, 5, 10, 20 }

function RS.load()
    RS.map = {}
    for _, line in ipairs(readLines(RS.FILE)) do
        local p = split(line)
        if p[1] == "K" and p[2] and tonumber(p[3]) and tonumber(p[3]) > 0 then
            RS.map[p[2]] = { n = math.floor(tonumber(p[3])), name = clean(p[4], 40) }
        end
    end
    RS.loaded = true
end
function RS.save()
    local lines = {}
    for ft, r in pairs(RS.map) do lines[#lines + 1] = table.concat({ "K", ft, tostring(r.n), clean(r.name, 40) }, "|") end
    table.sort(lines)
    writeLines(RS.FILE, lines)
end
function RS.get(ft)
    if not RS.loaded then RS.load() end
    local r = ft and RS.map[ft]
    return r and r.n or 0
end
function RS.set(ft, n, name)
    if not ft then return end
    if not RS.loaded then RS.load() end
    n = math.max(0, math.floor(tonumber(n) or 0))
    if n == 0 then RS.map[ft] = nil else RS.map[ft] = { n = n, name = clean(name or (RS.map[ft] and RS.map[ft].name) or ft, 40) } end
    RS.save()
    TIF.log("Reserve", "keep %d of %s on me", n, tostring(ft))
end
function RS.list()
    if not RS.loaded then RS.load() end
    local out = {}
    for ft, r in pairs(RS.map) do out[#out + 1] = { ft = ft, n = r.n, name = r.name } end
    table.sort(out, function(a, b) return TIF.lower(a.name) < TIF.lower(b.name) end)
    return out
end
-- how many of each type the player carries (last scan)
function RS.carried()
    local count = {}
    for _, e in ipairs(TIF.Scan.list or {}) do
        if e.carried then
            for _, m in ipairs(e.items or {}) do count[m.ft] = (count[m.ft] or 0) + 1 end
        end
    end
    return count
end
-- a counter for one plan: can(m) = may this carried copy leave? take(m) books it
function RS.counter()
    if not RS.loaded then RS.load() end
    local any = false
    for _ in pairs(RS.map) do any = true end
    if not any then return nil end
    local count, left = RS.carried(), {}
    local c = {}
    function c.can(m)
        local n = RS.get(m.ft)
        if n <= 0 then return true end
        if left[m.ft] == nil then left[m.ft] = math.max(0, (count[m.ft] or 0) - n) end
        return left[m.ft] > 0
    end
    function c.take(m)
        if left[m.ft] ~= nil then left[m.ft] = left[m.ft] - 1 end
    end
    return c
end

-- ------------------------------------------------------------------ routing rules
TIF.Routing = TIF.Routing or { list = {}, loaded = false }
local RT = TIF.Routing
RT.FILE = "HARMONIE_TIF_Rules.txt"
RT.MAX = 40

function RT.load()
    RT.list = {}
    for _, line in ipairs(readLines(RT.FILE)) do
        local p = split(line)
        if p[1] == "R" and p[3] and p[3] ~= "" then
            -- R|on|target id|target name|query (the query is last: it may hold anything but "|")
            local q = table.concat(p, " ", 5)
            RT.list[#RT.list + 1] = { on = p[2] ~= "0", target = p[3], tname = clean(p[4], 40), q = clean(q, 120) }
        end
    end
    RT.loaded = true
    TIF.log("Routing", "%d rule(s) loaded from Zomboid/Lua/%s", #RT.list, RT.FILE)
end
function RT.save()
    local lines = {}
    for _, r in ipairs(RT.list) do
        lines[#lines + 1] = table.concat({ "R", r.on and "1" or "0", r.target, clean(r.tname, 40), clean(r.q, 120) }, "|")
    end
    writeLines(RT.FILE, lines)
    RT.gen = (RT.gen or 0) + 1
end
function RT.rules()
    if not RT.loaded then RT.load() end
    return RT.list
end
function RT.add(q, target, tname, why)
    RT.rules()
    q = clean(q, 120)
    if q == "" or not target then return nil, "empty" end
    if #RT.list >= RT.MAX then return nil, "full" end
    for _, r in ipairs(RT.list) do
        if r.q == q and r.target == target then return r, "same" end
    end
    local r = { on = true, target = target, tname = clean(tname, 40), q = q }
    RT.list[#RT.list + 1] = r
    RT.save()
    TIF.log("Routing", "rule %d added: \"%s\" -> %s (%s)", #RT.list, q, tostring(tname), tostring(why))
    return r
end
function RT.remove(i)
    local r = RT.rules()[i]
    if not r then return end
    table.remove(RT.list, i)
    RT.save()
    TIF.log("Routing", "rule removed: \"%s\" -> %s", r.q, tostring(r.tname))
end
function RT.moveRule(i, dir)
    local list = RT.rules()
    local j = i + dir
    if not list[i] or not list[j] then return end
    list[i], list[j] = list[j], list[i]
    RT.save()
    TIF.log("Routing", "rule \"%s\" moved to place %d", list[j].q, j)
end
function RT.toggle(i)
    local r = RT.rules()[i]
    if not r then return end
    r.on = not r.on
    RT.save()
    TIF.log("Routing", "rule \"%s\" %s", r.q, r.on and "on" or "off")
end
function RT.setQuery(i, q)
    local r = RT.rules()[i]
    q = clean(q, 120)
    if not r or q == "" then return end
    r.q = q
    RT.save()
    TIF.log("Routing", "rule %d now \"%s\"", i, q)
end
function RT.setTarget(i, id, name)
    local r = RT.rules()[i]
    if not r or not id then return end
    r.target, r.tname = id, clean(name, 40)
    RT.save()
    TIF.log("Routing", "rule %d now goes to %s", i, tostring(name))
end
function RT.activeCount()
    local n = 0
    for _, r in ipairs(RT.rules()) do if r.on then n = n + 1 end end
    return n
end

function RT.whyNot(src)
    if not TIF.sv("AllowSmartRouting") then return "AdminOff" end
    if TIF.Queue.running then return "Busy" end
    if not src then return "NoSource" end
    if src.unsearched then return "Unsearched" end
    if RT.activeCount() == 0 and not TIF.get("routeFallback") then return "NoRules" end
    return nil
end

local function targetOk(e)
    return e and e.kind ~= "floor" and e.kind ~= "corpse" and e.kind ~= "pcorpse" and not e.unsearched
end

-- RT.plan(src entry, player) -> plan like TIF.Plan.make's (op "route")
function RT.plan(src, player)
    local PL = TIF.Plan
    local plan = { op = "route", moves = {}, prot = {}, nospace = {}, skipped = {}, why = {}, byRule = {} }
    local function note(list, m, why)
        list[#list + 1] = { m = m, why = why }
        plan.why[why] = (plan.why[why] or 0) + 1
    end
    local why = RT.whyNot(src)
    if why then plan.err = why; return plan end
    local rules = {}
    for i, r in ipairs(RT.rules()) do
        if r.on then rules[#rules + 1] = { i = i, r = r, f = TIF.Search.parse(r.q) } end
    end
    local budgets = {}
    local function budgetOf(e)
        local b = budgets[e]
        if not b then b = PL.newBudget(e); budgets[e] = b end
        return b
    end
    -- the nearest reachable boxes for the fallback (like Quick stack)
    local boxes = {}
    for _, e in ipairs(TIF.Scan.list or {}) do
        if e.reach and not e.carried and targetOk(e) and e.c ~= src.c then boxes[#boxes + 1] = e end
    end
    table.sort(boxes, function(a, b) return (a.dist or 0) < (b.dist or 0) end)
    local reserve = src.carried and TIF.Reserve.counter() or nil
    local fallback = TIF.get("routeFallback") ~= false
    for _, m in ipairs(src.items or {}) do
        local pwhy = TIF.protectedWhy(player, m)
        if pwhy then note(plan.prot, m, pwhy)
        elseif reserve and not reserve.can(m) then note(plan.prot, m, "reserve")
        else
            local placed, matched, lastWhy = false, false, nil
            for _, rr in ipairs(rules) do
                if TIF.Search.match(rr.f, m) then
                    matched = true
                    local te = WH.entryById(rr.r.target)
                    if te and te.c == src.c then
                        placed = "here"
                        break
                    elseif not targetOk(te) then
                        lastWhy = te and "unsearched" or "targetAway"
                    else
                        local ok, w2 = PL.book(budgetOf(te), m, false)
                        if ok then
                            plan.moves[#plan.moves + 1] = { m = m, src = src, dst = te, rule = rr.i }
                            plan.byRule[rr.i] = (plan.byRule[rr.i] or 0) + 1
                            placed = true
                            break
                        end
                        lastWhy = w2
                    end
                end
            end
            if not placed and not matched and fallback and not m.unique then
                for _, e in ipairs(boxes) do
                    if PL.holds(e, m.ft) then
                        local ok, w2 = PL.book(budgetOf(e), m, false)
                        if ok then
                            plan.moves[#plan.moves + 1] = { m = m, src = src, dst = e, rule = 0 }
                            plan.byRule[0] = (plan.byRule[0] or 0) + 1
                            placed = true
                            break
                        end
                        lastWhy = w2
                    end
                end
                if not placed and not lastWhy then lastWhy = "noRule" end
            end
            if placed == true then
                if reserve then reserve.take(m) end
            elseif placed == "here" then
                plan.here = (plan.here or 0) + 1
            elseif not matched and (lastWhy == nil or lastWhy == "noRule") then
                note(plan.skipped, m, "noRule")
            else
                note(plan.nospace, m, lastWhy or "noRule")
            end
        end
    end
    local tgt = {}
    for _, mv in ipairs(plan.moves) do tgt[mv.dst] = true end
    plan.targets = 0
    for _ in pairs(tgt) do plan.targets = plan.targets + 1 end
    TIF.log("Routing", "plan from %s: %d to move into %d container(s), %d protected / reserve, %d no room or away, %d without a rule",
        tostring(src.name), #plan.moves, plan.targets, #plan.prot, #plan.nospace, #plan.skipped)
    return plan
end

-- ------------------------------------------------------------------ auto learn
-- suggestions { q, n (items here it matches), on } from a container's items
function RT.learn(e)
    local out, seen = {}, {}
    if not e or not e.lid then return out end
    local items = e.items or {}
    local total = #items
    if total == 0 then return out end
    for _, r in ipairs(RT.rules()) do if r.target == e.lid then seen[r.q] = true end end
    local function count(q)
        local f = TIF.Search.parse(q)
        local n = 0
        for _, m in ipairs(items) do if TIF.Search.match(f, m) then n = n + 1 end end
        return n
    end
    local function add(q, why)
        if seen[q] then return end
        seen[q] = true
        local n = count(q)
        if n > 0 then out[#out + 1] = { q = q, n = n, why = why } end
    end
    local function top(field)
        local c, best, bn = {}, nil, 0
        for _, m in ipairs(items) do
            local v = m[field]
            if v ~= nil and v ~= "" then
                c[v] = (c[v] or 0) + 1
                if c[v] > bn then best, bn = v, c[v] end
            end
        end
        return best, bn
    end
    -- a fridge: fresh food
    if e.kind == "fridge" then
        local food = 0
        for _, m in ipairs(items) do if m.fresh ~= nil then food = food + 1 end end
        if food > 0 then add("fresh:true", "fridge") end
    end
    -- one mod most of it (not vanilla)
    local mod, mn = top("mod")
    if mod and mod ~= "Vanilla" and mn / total >= 0.6 then add("mod:" .. tostring(mod), "mod") end
    -- one display category most of it (one word of it: the query has no spaces)
    local cat, cn = top("cat")
    if cat and cn / total >= 0.5 then
        local word = ""
        for w in tostring(cat):gmatch("%S+") do if #w > #word then word = w end end
        if word ~= "" then add("category:" .. word, "category") end
    end
    -- TWA tiers: most items have one -> that tier and better
    local tiered, low = 0, nil
    for _, m in ipairs(items) do
        if m.tier then tiered = tiered + 1; low = math.min(low or m.tier, m.tier) end
    end
    if low and tiered / total >= 0.6 and TIF.TIER_NAMES[low] then add("tier:" .. TIF.TIER_NAMES[low]:lower() .. "+", "tier") end
    -- the most common types
    local byType, order = {}, {}
    for _, m in ipairs(items) do
        if not byType[m.ft] then byType[m.ft] = 0; order[#order + 1] = m.ft end
        byType[m.ft] = byType[m.ft] + 1
    end
    table.sort(order, function(a, b)
        if byType[a] ~= byType[b] then return byType[a] > byType[b] end
        return a < b
    end)
    for i = 1, math.min(3, #order) do add("type:" .. order[i], "type") end
    for i, s in ipairs(out) do s.on = i <= 3 end
    TIF.log("Routing", "Auto Learn on %s: %d suggestion(s)", tostring(e.name), #out)
    return out
end

-- ------------------------------------------------------------------ stock overview
TIF.Stock = TIF.Stock or {}
local ST = TIF.Stock

-- rows { key, m, total, places = { { e, n } } } of every item found (search filter applied)
function ST.build(query, by)
    local list = TIF.Search.filter(TIF.Scan.allItems(), query or "")
    local rows, byKey = {}, {}
    for _, m in ipairs(list) do
        local key = m.unique and (m.ft .. "#" .. tostring(m.id)) or m.ft
        local r = byKey[key]
        if not r then
            r = { key = key, m = m, total = 0, places = {}, byE = {} }
            byKey[key] = r
            rows[#rows + 1] = r
        end
        r.total = r.total + 1
        local e = m.entry
        local p = e and r.byE[e]
        if e and not p then
            p = { e = e, n = 0 }
            r.byE[e] = p
            r.places[#r.places + 1] = p
        end
        if p then p.n = p.n + 1 end
    end
    for _, r in ipairs(rows) do
        table.sort(r.places, function(a, b)
            if (a.e.carried and 1 or 0) ~= (b.e.carried and 1 or 0) then return a.e.carried == true end
            return (a.e.dist or 0) < (b.e.dist or 0)
        end)
        r.byE = nil
        r.reserve = RS.get(r.m.ft)
    end
    if by == "count" then
        table.sort(rows, function(a, b)
            if a.total ~= b.total then return a.total > b.total end
            return a.m.lname < b.m.lname
        end)
    else
        table.sort(rows, function(a, b)
            if a.m.lname ~= b.m.lname then return a.m.lname < b.m.lname end
            return a.key < b.key
        end)
    end
    return rows
end

return WH
