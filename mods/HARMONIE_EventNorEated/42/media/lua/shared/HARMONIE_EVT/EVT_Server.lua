--============================================================================
-- HARMONIE - Event Nor Eated 1.0.0: the deciding side (shared file; it acts
-- only where the world lives: single player here, MP the server)
--
-- Store: global ModData "HARMONIE_EVT" = { v = 1, next = n, inst = { [id] =
--   { id, ev, variant, x, y, z, given = { [goal] = n }, done = { [goal] =
--   true }, by = { [user] = { [goal] = n } }, total = { [user] = n },
--   recent = { { u, g, n, t } } (last 20), placedBy, placedAt, doneAt } } }
-- Commands (module "HARMONIE_EVT", client -> server):
--   list {}                             every instance (answer "insts")
--   give {id, goal, n}                  hand n of the goal's items in
--   place {ev, variant, x, y, z, full}  (admin) a new object on that square
--                                       (full: every goal already done)
--   admin {id, op, goal, n, variant}    (admin) reset / remove / finish /
--                                       finishAll / set / variant / here
--   bin / readLog / restore             (admin) removed objects: EVT_Restore.lua
-- Answers: "insts" {list}, "inst" {inst} (to everyone, after each change),
--   "gone" {id}, "msg" {key, a1, a2, bad}, "goalDone" {id, goal, user}
--   (everyone), "allDone" {id} (everyone).
-- Also here: zombie drops, protection of the placed objects (no pick up,
-- dismantle, rotate, sledgehammer, no items in / out of it), a watchdog that
-- puts a missing object back and fixes a wrong look.
--============================================================================

require "HARMONIE_EVT/EVT_Core"
require "HARMONIE_EVT/EVT_Restore"
local E = HARMONIE_EVT
local call = E.call
local userOf = E.userOf
E.Server = E.Server or {}
local S = E.Server
local function LOG(fmt, ...) E.log("Server", fmt, ...) end

-- ------------------------------------------------------------------ store
function E.store()
    if not ModData then S.mem = S.mem or { v = 1, next = 1, inst = {} }; return S.mem end
    local d = ModData.getOrCreate("HARMONIE_EVT")
    d.v = d.v or 1
    d.next = tonumber(d.next) or 1
    d.inst = d.inst or {}
    return d
end
function E.instances() return E.store().inst end
function E.instance(id) return id ~= nil and E.instances()[tostring(id)] or nil end

-- ------------------------------------------------------------------ net
function E.toServer(p, command, args)
    args = args or {}
    if isClient and isClient() then
        sendClientCommand(p, E.NET, command, args)
    else
        S.handle(p, command, args)
    end
end
function E.toClient(p, command, args)
    args = args or {}
    if isServer and isServer() then
        if p then sendServerCommand(p, E.NET, command, args) end
    elseif E.Client and E.Client.handle then
        E.Client.handle(command, args)
    end
end
function E.toAll(command, args)
    args = args or {}
    if isServer and isServer() then
        -- while the event is hidden only admins hear about it
        if not E.public() then
            local list = getOnlinePlayers and getOnlinePlayers()
            if list then
                for i = 0, list:size() - 1 do
                    local p = list:get(i)
                    if E.isAdmin(p) then sendServerCommand(p, E.NET, command, args) end
                end
            end
            return
        end
        sendServerCommand(E.NET, command, args)
    elseif E.Client and E.Client.handle then
        E.Client.handle(command, args)
    end
end
local function say(p, key, a1, a2, bad)
    E.toClient(p, "msg", { key = key, a1 = a1 ~= nil and tostring(a1) or nil, a2 = a2 ~= nil and tostring(a2) or nil, bad = bad == true })
end
local function sendInst(inst) E.toAll("inst", { inst = E.copy(inst) }) end

-- ------------------------------------------------------------------ the object
local function transmitSprite(obj)
    if isServer and isServer() then pcall(function() obj:transmitUpdatedSpriteToClients() end) end
end
local function mark(obj, inst)
    local md = call(obj, "getModData")
    if not md then return end
    local m = md.HEVT
    if not m or tostring(m.id) ~= tostring(inst.id) then
        md.HEVT = { id = tostring(inst.id), ev = inst.ev }
        if isServer and isServer() then pcall(function() obj:transmitModData() end) end
    end
end
-- the look follows the goals: set the sprite when it differs
function S.applyLook(inst, why)
    local def = E.def(inst.ev)
    if not def then return false end
    local want = E.look(def, inst)
    local obj = E.findObject(inst)
    if not obj or not want then return false end
    mark(obj, inst)
    if E.spriteName(obj) ~= want then
        local ok = pcall(function() obj:setSpriteFromName(want) end)
        if ok then
            transmitSprite(obj)
            LOG("instance %s (%s %s) now looks like %s (%s)", tostring(inst.id), inst.ev, tostring(inst.variant), want, tostring(why))
        else
            LOG("instance %s: could NOT set the sprite %s", tostring(inst.id), want)
        end
        return ok
    end
    return true
end
function S.makeObject(inst, sq)
    local def = E.def(inst.ev)
    local sprite = def and E.look(def, inst)
    local cell = getCell and getCell()
    if not sprite or not cell or not sq then return nil end
    local obj
    local ok = pcall(function() obj = IsoObject.new(cell, sq, sprite) end)
    if not ok or not obj then return nil end
    obj:getModData().HEVT = { id = tostring(inst.id), ev = inst.ev }
    sq:AddTileObject(obj)
    if isServer and isServer() then pcall(function() obj:transmitCompleteItemToClients() end) end
    return obj
end
local function near(p, x, y, z, d)
    local px, py, pz = call(p, "getX") or 0, call(p, "getY") or 0, call(p, "getZ") or 0
    return math.abs(px - x) <= d + 0.5 and math.abs(py - y) <= d + 0.5 and math.floor(pz) == math.floor(tonumber(z) or 0)
end
E.near = near

-- ------------------------------------------------------------------ list
function S.list(p)
    local out = {}
    if not E.visibleTo(p) then E.toClient(p, "insts", { list = out }); return end
    for _, inst in pairs(E.instances()) do out[#out + 1] = E.copy(inst) end
    E.toClient(p, "insts", { list = out })
    if E.isAdmin(p) then E.Restore.send(p) end
end

-- ------------------------------------------------------------------ place (admin)
local function countOf(evId)
    local n = 0
    for _, inst in pairs(E.instances()) do if inst.ev == evId then n = n + 1 end end
    return n
end
-- 1.5.0 (owner 2026-12-24: "let me spawn the tree already complete"): every
-- goal done, every skin open, all the decorations shown together
function S.finishAll(def, inst)
    for _, g in ipairs(def.goals) do
        inst.given[g.id] = math.max(E.given(inst, g), E.need(def, g))
        inst.done[g.id] = true
    end
    if def.skins ~= false then
        local key = E.lookKey(def, inst)
        local byKey = def.looks and def.looks[inst.variant]
        if byKey and byKey[key] then inst.skin = key end
    end
    inst.doneAt = inst.doneAt or E.nowMs()
end
function S.place(p, args)
    if not E.isAdmin(p) then LOG("%s is not an admin -- place refused", userOf(p)); say(p, "IGUI_EVT_Why_notAdmin", nil, nil, true); return end
    if not E.on("Enabled") then say(p, "IGUI_EVT_Why_off", nil, nil, true); return end
    local def = E.def(args.ev)
    if not def then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
    local variant = E.variantOk(def, args.variant) and args.variant or def.defaultVariant or (def.variants[1] and def.variants[1].id)
    local x, y, z = tonumber(args.x), tonumber(args.y), tonumber(args.z)
    if not (x and y and z) then say(p, "IGUI_EVT_Why_square", nil, nil, true); return end
    if not near(p, x, y, z, math.floor(E.svNum("PlaceRange", 1, 50))) then say(p, "IGUI_EVT_Why_far", nil, nil, true); return end
    local max = math.floor(E.svNum("MaxPerEvent", 0, 50))
    if max > 0 and countOf(def.id) >= max then say(p, "IGUI_EVT_Why_max", tostring(max), nil, true); return end
    local cell = getCell and getCell()
    local sq = cell and call(cell, "getGridSquare", x, y, z)
    if not sq then say(p, "IGUI_EVT_Why_square", nil, nil, true); return end
    if call(sq, "isFree", false) == false or call(sq, "getVehicleContainer") then say(p, "IGUI_EVT_Why_square", nil, nil, true); return end
    local st = E.store()
    local id = tostring(st.next)
    st.next = st.next + 1
    local inst = { id = id, ev = def.id, variant = variant, x = x, y = y, z = z, given = {}, done = {}, by = {}, total = {}, recent = {},
        placedBy = userOf(p), placedAt = E.nowMs() }
    if args.full == true then S.finishAll(def, inst) end
    if not S.makeObject(inst, sq) then
        LOG("could not make the object of %s at %d,%d,%d", def.id, x, y, z)
        say(p, "IGUI_EVT_Why_square", nil, nil, true)
        return
    end
    st.inst[id] = inst
    LOG("%s placed event %s (%s) as instance %s at %d,%d,%d", userOf(p), def.id, variant, id, x, y, z)
    if args.full == true then LOG("%s: admin finishAll on instance %s (goal nil, n nil, variant %s)", userOf(p), id, variant) end
    say(p, "IGUI_EVT_Placed", E.T(def.objectName or def.name))
    sendInst(inst)
end

-- ------------------------------------------------------------------ give
local function keptWhy(p, it)
    if call(it, "isFavorite") then return "fav" end
    if call(p, "isEquipped", it) or call(p, "isEquippedClothing", it) then return "worn" end
    if call(p, "getPrimaryHandItem") == it or call(p, "getSecondaryHandItem") == it then return "worn" end
    if call(p, "isAttachedItem", it) then return "worn" end
    if instanceof and instanceof(it, "InventoryContainer") then
        local inv = call(it, "getInventory")
        local items = inv and call(inv, "getItems")
        if items and items:size() > 0 then return "full" end
    end
    return nil
end
E.keptWhy = keptWhy
-- Owner 2026-12-18: event items come ONLY from event zombies. Every item the
-- drop (or the admin test) makes is marked modData.HEVT_src; with sandbox
-- OnlyZombieDrops (true) a goal takes marked items only -- a Santa hat from
-- a house, a Santa zombie's own hat or one another mod made does not count.
function E.fromEvent(it)
    if not it or (it.hasModData and call(it, "hasModData") == false) then return false end
    local md = call(it, "getModData")
    return md ~= nil and md.HEVT_src ~= nil
end
function E.markEvent(it, src)
    local md = call(it, "getModData")
    if md then md.HEVT_src = src end
end
-- every carried item of these types: { it, cont, kept } (3 bags deep)
function E.carried(p, types)
    local want = {}
    for _, t in ipairs(types or {}) do want[t] = true end
    local out = {}
    local function walk(cont, depth)
        local items = cont and call(cont, "getItems")
        if not items then return end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it then
                local ft = call(it, "getFullType")
                if ft and want[ft] then
                    local kept = keptWhy(p, it)
                    if not kept and E.sv("OnlyZombieDrops") ~= false and not E.fromEvent(it) then kept = "notEvent" end
                    out[#out + 1] = { it = it, cont = cont, kept = kept }
                end
                if depth < 3 and instanceof and instanceof(it, "InventoryContainer") then walk(call(it, "getInventory"), depth + 1) end
            end
        end
    end
    walk(call(p, "getInventory"), 0)
    return out
end
function E.countFree(p, types)
    local n, kept, other = 0, 0, 0
    for _, e in ipairs(E.carried(p, types)) do
        if e.kept == "notEvent" then other = other + 1
        elseif e.kept then kept = kept + 1 else n = n + 1 end
    end
    return n, kept, other
end
local function removeItem(cont, it)
    local ok = pcall(function() cont:DoRemoveItem(it) end)
    if not ok then ok = pcall(function() cont:Remove(it) end) end
    if ok and isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, cont, it) end
    return ok
end
-- for the trades (EVT_Swap.lua)
S.removeItem, S.say = removeItem, say
function S.putBack(cont, it)
    pcall(function() cont:AddItem(it) end)
    if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, cont, it) end
end
S.lastGive = S.lastGive or {}
function S.give(p, args)
    if not E.on("Enabled") then say(p, "IGUI_EVT_Why_off", nil, nil, true); return end
    if not E.visibleTo(p) then E.logOnce("hiddengive:" .. userOf(p), "Server", "%s tried to give while the event is hidden -- refused", userOf(p)); return end
    local u = userOf(p)
    local now = E.nowMs()
    if now - (S.lastGive[u] or 0) < 300 then E.logOnce("fast:" .. u, "Server", "%s sends gifts faster than 3 a second -- extra ones dropped (logged once)", u); return end
    S.lastGive[u] = now
    local inst = E.instance(args.id)
    local def = inst and E.def(inst.ev)
    if not def then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
    local g = def.goalById[tostring(args.goal or "")]
    if not g then say(p, "IGUI_EVT_Why_noGoal", nil, nil, true); return end
    local st = E.goalState(def, inst, g)
    if st == "done" then say(p, "IGUI_EVT_Why_goalDone", nil, nil, true); return end
    if st == "locked" then say(p, "IGUI_EVT_Why_locked", E.T(def.goalById[g.after].name), nil, true); return end
    if not near(p, inst.x, inst.y, inst.z, math.floor(E.svNum("GiveRange", 1, 30))) then say(p, "IGUI_EVT_Why_far", nil, nil, true); return end
    if not E.findObject(inst) then say(p, "IGUI_EVT_Why_noObject", nil, nil, true); return end
    local want = math.max(1, math.min(500, math.floor(tonumber(args.n) or 1)))
    want = math.min(want, E.left(def, inst, g))
    local took = 0
    for _, e in ipairs(E.carried(p, g.items)) do
        if took >= want then break end
        if not e.kept and removeItem(e.cont, e.it) then took = took + 1 end
    end
    if took == 0 then say(p, "IGUI_EVT_Why_noItems", nil, nil, true); return end
    inst.given[g.id] = E.given(inst, g) + took
    inst.by[u] = inst.by[u] or {}
    inst.by[u][g.id] = (tonumber(inst.by[u][g.id]) or 0) + took
    inst.total[u] = (tonumber(inst.total[u]) or 0) + took
    inst.recent[#inst.recent + 1] = { u = u, g = g.id, n = took, t = now }
    while #inst.recent > 20 do table.remove(inst.recent, 1) end
    LOG("%s gave %d for goal %s of instance %s (%d / %d)", u, took, g.id, tostring(inst.id), inst.given[g.id], E.need(def, g))
    say(p, "IGUI_EVT_Gave", tostring(took), E.T(g.name))
    if inst.given[g.id] >= E.need(def, g) then
        inst.done[g.id] = true
        LOG("instance %s: goal %s DONE", tostring(inst.id), g.id)
        -- the new skin is shown off; the others stay to be chosen in the Skins tab
        if def.skins ~= false then inst.skin = E.goalSkin(def, g) end
        S.applyLook(inst, "goal " .. g.id)
        E.toAll("goalDone", { id = inst.id, goal = g.id, ev = inst.ev, user = u })
        if E.allDone(def, inst) and not inst.doneAt then
            inst.doneAt = now
            LOG("instance %s: EVERY goal done -- the event %s is complete", tostring(inst.id), def.id)
            E.toAll("allDone", { id = inst.id, ev = inst.ev })
        end
    end
    sendInst(inst)
end

-- ------------------------------------------------------------------ admin
function S.admin(p, args)
    if not E.isAdmin(p) then LOG("%s is not an admin -- admin op refused", userOf(p)); say(p, "IGUI_EVT_Why_notAdmin", nil, nil, true); return end
    local inst = E.instance(args.id)
    local def = inst and E.def(inst.ev)
    if not def then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
    local op = tostring(args.op or "")
    local u = userOf(p)
    if op == "remove" then
        local obj, sq = E.findObject(inst)
        if obj and sq then
            if isServer and isServer() then pcall(function() sq:transmitRemoveItemFromSquare(obj) end) end
            pcall(function() sq:RemoveTileObject(obj) end)
        end
        E.instances()[tostring(inst.id)] = nil
        E.Restore.put(inst, "removed", u)
        LOG("%s removed instance %s (%s) -- object %s", u, tostring(inst.id), def.id, obj and "taken away" or "not loaded / missing")
        say(p, "IGUI_EVT_Removed")
        E.toAll("gone", { id = inst.id })
        E.Restore.send(p)
        return
    elseif op == "reset" then
        if E.Restore.hasProgress(inst) then E.Restore.put(inst, "reset", u) end
        inst.given, inst.done, inst.by, inst.total, inst.recent, inst.doneAt = {}, {}, {}, {}, {}, nil
        inst.skin, inst.random, inst.nextRand = nil, nil, nil
    elseif op == "finish" then
        local g = def.goalById[tostring(args.goal or "")]
        if not g then say(p, "IGUI_EVT_Why_noGoal", nil, nil, true); return end
        inst.given[g.id] = math.max(E.given(inst, g), E.need(def, g))
        if not inst.done[g.id] and def.skins ~= false then inst.skin = E.goalSkin(def, g) end
        inst.done[g.id] = true
    elseif op == "finishAll" then
        S.finishAll(def, inst)
    elseif op == "set" then
        local g = def.goalById[tostring(args.goal or "")]
        if not g then say(p, "IGUI_EVT_Why_noGoal", nil, nil, true); return end
        local n = math.max(0, math.min(100000, math.floor(tonumber(args.n) or 0)))
        inst.given[g.id] = n
        inst.done[g.id] = n >= E.need(def, g) or nil
    elseif op == "variant" then
        if not E.variantOk(def, args.variant) then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
        inst.variant = args.variant
    else
        LOG("%s: unknown admin op %s", u, op)
        return
    end
    if not E.allDone(def, inst) then inst.doneAt = nil
    elseif not inst.doneAt then inst.doneAt = E.nowMs() end
    LOG("%s: admin %s on instance %s (goal %s, n %s, variant %s)", u, op, tostring(inst.id), tostring(args.goal), tostring(args.n), tostring(args.variant))
    S.applyLook(inst, "admin " .. op)
    say(p, "IGUI_EVT_AdminDone")
    sendInst(inst)
    if op == "reset" then E.Restore.send(p) end
end

-- admin test: 5 of every item the events use, in the admin's inventory
function S.testGive(p)
    if not E.isAdmin(p) then say(p, "IGUI_EVT_Why_notAdmin", nil, nil, true); return end
    local inv = call(p, "getInventory")
    if not inv then return end
    local n = 0
    local seen = {}
    for _, def in ipairs(E.list()) do
        local types = {}
        for _, g in ipairs(def.goals) do types[#types + 1] = g.items[1] end
        for _, d in ipairs(def.drops) do types[#types + 1] = d.item end
        for _, t in ipairs(types) do
            if t and not seen[t] then
                seen[t] = true
                for _ = 1, 5 do
                    local ok, it = pcall(function() return inv:AddItem(t) end)
                    if ok and it then
                        E.markEvent(it, "test")
                        n = n + 1
                        if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
                    end
                end
            end
        end
    end
    LOG("%s (admin test) got %d event item(s)", userOf(p), n)
    say(p, "IGUI_EVT_TestGiven", tostring(n))
end

-- ------------------------------------------------------------------ skins
S.lastSkin = S.lastSkin or {}
local function mayChangeSkin(p, inst)
    if not E.visibleTo(p) then return false end
    if E.isAdmin(p) then return true end
    if not E.on("PlayersChangeSkin") then say(p, "IGUI_EVT_Why_skinAdmin", nil, nil, true); return false end
    if not near(p, inst.x, inst.y, inst.z, 30) then say(p, "IGUI_EVT_Why_far", nil, nil, true); return false end
    local u = userOf(p)
    local wait = math.floor(E.svNum("SkinCooldown", 0, 3600) * 1000)
    local left = (S.lastSkin[u] or 0) + wait - E.nowMs()
    if left > 0 then say(p, "IGUI_EVT_Why_skinWait", tostring(math.ceil(left / 1000)), nil, true); return false end
    S.lastSkin[u] = E.nowMs()
    return true
end
function S.skin(p, args)
    local inst = E.instance(args.id)
    local def = inst and E.def(inst.ev)
    if not def then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
    local key = tostring(args.key or "")
    local byKey = def.looks and def.looks[inst.variant]
    if not (byKey and byKey[key]) then say(p, "IGUI_EVT_Why_noSkin", nil, nil, true); return end
    if not E.skinUnlocked(def, inst, key) then say(p, "IGUI_EVT_Why_skinLocked", nil, nil, true); return end
    if not mayChangeSkin(p, inst) then return end
    inst.skin = key
    LOG("%s chose skin %s for instance %s", userOf(p), key, tostring(inst.id))
    S.applyLook(inst, "skin by " .. userOf(p))
    say(p, "IGUI_EVT_SkinSet")
    sendInst(inst)
end
function S.random(p, args)
    local inst = E.instance(args.id)
    local def = inst and E.def(inst.ev)
    if not def then say(p, "IGUI_EVT_Why_noEvent", nil, nil, true); return end
    if not mayChangeSkin(p, inst) then return end
    inst.random = args.on == true or nil
    inst.nextRand = inst.random and (E.nowMs() + math.floor(E.svNum("SkinRandomMinutes", 1, 1440) * 60000)) or nil
    LOG("%s turned random skins %s for instance %s", userOf(p), inst.random and "ON" or "off", tostring(inst.id))
    say(p, inst.random and "IGUI_EVT_RandomOn" or "IGUI_EVT_RandomOff")
    sendInst(inst)
end
-- a random unlocked skin, never the one shown now (when there is a choice)
function S.randomTick(inst, now)
    if not inst.random or now < (tonumber(inst.nextRand) or 0) then return end
    local def = E.def(inst.ev)
    if not def then return end
    inst.nextRand = now + math.floor(E.svNum("SkinRandomMinutes", 1, 1440) * 60000)
    local pool = {}
    local cur = E.currentKey(def, inst)
    for _, sk in ipairs(E.unlockedSkins(def, inst)) do
        if sk.key ~= cur then pool[#pool + 1] = sk.key end
    end
    if #pool == 0 then return end
    inst.skin = pool[ZombRand(#pool) + 1]
    LOG("instance %s: random skin %s", tostring(inst.id), inst.skin)
    S.applyLook(inst, "random")
    sendInst(inst)
end

function S.handle(p, command, args)
    if type(args) ~= "table" then args = {} end
    local ok, err = pcall(function()
        if command == "list" then S.list(p)
        elseif command == "give" then S.give(p, args)
        elseif command == "place" then S.place(p, args)
        elseif command == "swap" and E.Swap then E.Swap.run(p, args)
        elseif command == "admin" then S.admin(p, args)
        elseif command == "testGive" then S.testGive(p)
        elseif command == "skin" then S.skin(p, args)
        elseif command == "random" then S.random(p, args)
        elseif command == "bin" or command == "readLog" or command == "restore" then E.Restore.handle(p, command, args)
        else LOG("unknown command %s from %s", tostring(command), userOf(p)) end
    end)
    if not ok then LOG("command %s from %s FAILED: %s", tostring(command), userOf(p), tostring(err)) end
end
if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module == E.NET and isServer and isServer() then S.handle(player, command, args) end
    end)
end

-- ------------------------------------------------------------------ zombie drops
-- percent with 1/10000 of a percent precision (the star is 0.008)
local function hit(pct)
    pct = tonumber(pct) or 0
    if pct <= 0 then return false end
    return ZombRand(1000000) < math.floor(pct * 10000 + 0.5)
end
S.dropped = S.dropped or {}
S.kills = S.kills or 0
function S.onZombieDead(zombie)
    if not E.authority() or not zombie or not zombie.getInventory then return end
    if not E.on("Enabled") then return end
    if not E.public() then E.logOnce("hiddendrops", "Server", "the events are hidden from players (sandbox PublicEvent off): no zombie drops"); return end
    S.kills = S.kills + 1
    local insts = E.instances()
    for _, def in ipairs(E.list()) do
        if not E.on("DropsOnlyWhileActive") or E.running(def, insts) then
            for _, d in ipairs(def.drops) do
                if hit(E.svNum(d.key, 0, 100)) then
                    local ok, it = pcall(function() return zombie:getInventory():AddItem(d.item) end)
                    if ok and it then
                        E.markEvent(it, "zombie")
                        S.dropped[d.item] = (S.dropped[d.item] or 0) + 1
                        LOG("a zombie dropped %s (%d so far in %d kills this session)", d.item, S.dropped[d.item], S.kills)
                    else
                        E.logOnce("dropfail:" .. d.item, "Server", "could NOT put %s on a dead zombie", d.item)
                    end
                end
            end
        end
    end
end
if Events and Events.OnZombieDead then Events.OnZombieDead.Add(S.onZombieDead) end

-- ------------------------------------------------------------------ protection
-- the placed object never leaves: no pick up / dismantle / rotate, no
-- sledgehammer, no items in or out of it (its sprite has a container)
local function eventContainer(cont)
    if not cont then return false end
    local parent = call(cont, "getParent")
    return parent ~= nil and E.isEventObject(parent)
end
function S.installGuards()
    if ISMoveablesAction and ISMoveablesAction.isValid and not S.guardMove then
        S.guardMove = true
        local orig = ISMoveablesAction.isValid
        ISMoveablesAction.isValid = function(self, ...)
            local obj = self and self.moveProps and self.moveProps.object
            if self and self.mode ~= "place" and obj and E.isEventObject(obj) then
                E.logOnce("guardmove:" .. tostring(self.mode) .. userOf(self.character), "Guard", "%s tried to %s an event object -- refused (logged once)", userOf(self.character), tostring(self.mode))
                return false
            end
            return orig(self, ...)
        end
    end
    if ISMoveableSpriteProps and not S.guardProps then
        S.guardProps = true
        local o1 = ISMoveableSpriteProps.canPickUpMoveable
        if o1 then
            ISMoveableSpriteProps.canPickUpMoveable = function(self, ch, sq, obj, ...)
                if (obj and E.isEventObject(obj)) or (self and self.object and E.isEventObject(self.object)) then return false end
                return o1(self, ch, sq, obj, ...)
            end
        end
        local o2 = ISMoveableSpriteProps.canScrapObject
        if o2 then
            ISMoveableSpriteProps.canScrapObject = function(self, ...)
                if self and self.object and E.isEventObject(self.object) then return false, 0, nil end
                return o2(self, ...)
            end
        end
        local o3 = ISMoveableSpriteProps.canRotateMoveable
        if o3 then
            ISMoveableSpriteProps.canRotateMoveable = function(self, sq, obj, ...)
                if (obj and E.isEventObject(obj)) or (self and self.object and E.isEventObject(self.object)) then return false end
                return o3(self, sq, obj, ...)
            end
        end
    end
    if ISDestroyStuffAction and ISDestroyStuffAction.isValid and not S.guardDestroy then
        S.guardDestroy = true
        local orig = ISDestroyStuffAction.isValid
        ISDestroyStuffAction.isValid = function(self, ...)
            if self and self.item and E.isEventObject(self.item) then
                E.logOnce("guarddestroy:" .. userOf(self.character), "Guard", "%s tried to sledgehammer an event object -- refused (logged once)", userOf(self.character))
                return false
            end
            return orig(self, ...)
        end
    end
    if ISInventoryTransferAction and ISInventoryTransferAction.isValid and not S.guardMoveItems then
        S.guardMoveItems = true
        local orig = ISInventoryTransferAction.isValid
        ISInventoryTransferAction.isValid = function(self, ...)
            if self and (eventContainer(self.srcContainer) or eventContainer(self.destContainer)) then
                E.logOnce("guarditems:" .. userOf(self.character), "Guard", "%s tried to move items in / out of an event object -- refused (logged once)", userOf(self.character))
                return false
            end
            return orig(self, ...)
        end
    end
    E.logOnce("guards", "Guard", "protection on: moveables %s, sprite props %s, sledgehammer %s, item transfer %s",
        tostring(S.guardMove == true), tostring(S.guardProps == true), tostring(S.guardDestroy == true), tostring(S.guardMoveItems == true))
end

-- ------------------------------------------------------------------ watchdog
-- every 10 s (real time), only where the square is loaded: the object is
-- there (else made again), marked, and shows the look its goals give
S.WATCH_MS = 10000
S.nextWatch = 0
function S.watch()
    if not E.authority() then return end
    local now = E.nowMs()
    if now < S.nextWatch then return end
    S.nextWatch = now + S.WATCH_MS
    for _, inst in pairs(E.instances()) do
        local okR, errR = pcall(S.randomTick, inst, now)
        if not okR then E.logOnce("randfail", "Server", "random skin failed: %s", tostring(errR)) end
        local obj, sq = E.findObject(inst)
        if sq and not obj then
            if S.makeObject(inst, sq) then
                LOG("instance %s (%s): its object was missing -- put back at %s,%s,%s", tostring(inst.id), inst.ev, tostring(inst.x), tostring(inst.y), tostring(inst.z))
            else
                E.logOnce("watchfail:" .. tostring(inst.id), "Server", "instance %s: object missing and could not be made again", tostring(inst.id))
            end
        elseif obj then
            S.applyLook(inst, "watchdog")
        end
    end
end
if Events then
    if Events.OnTick then Events.OnTick.Add(S.watch) end
    if Events.OnGameBoot then Events.OnGameBoot.Add(S.installGuards) end
    if Events.OnGameStart then Events.OnGameStart.Add(S.installGuards) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(S.installGuards) end
end
S.installGuards()

return S
