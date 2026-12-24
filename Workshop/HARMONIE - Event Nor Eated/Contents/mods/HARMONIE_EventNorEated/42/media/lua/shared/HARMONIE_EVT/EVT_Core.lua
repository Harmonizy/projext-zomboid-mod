--============================================================================
-- HARMONIE - Event Nor Eated 1.0.0: the event registry (shared)
--
-- Owner 2026-12-18: "a new mod that brings 'Christmas Time' in (items and
-- models, permission given), no crafting, no item spawn. Players hunt
-- zombies for the decorations; an admin puts ONE bare tall tree down with a
-- right-click; players bring the items to the tree, which opens a window tab
-- like our other mods, in Christmas colours; e.g. 20 Garlands -> the tree
-- gets its lights. More events will come later: a template in the mod, the
-- original mod is not required."
--
-- An EVENT is a definition (EVT.register, one file per event in
-- HARMONIE_EVT/Events/, see EVT_Template.lua): a world object an admin
-- places (a sprite chosen by its LAYERS), GOALS (bring N of these items ->
-- one layer gets that value), zombie DROPS while the event runs, a colour
-- THEME for its window. A placed object is an INSTANCE; the server keeps
-- every instance in global ModData "HARMONIE_EVT" (EVT.store) and sends
-- copies to the clients (EVT_Server.lua / client EVT_Client.lua).
--============================================================================

HARMONIE_EVT = HARMONIE_EVT or {}
local E = HARMONIE_EVT
E.VERSION = "1.5.0"
E.NET = "HARMONIE_EVT"
E.SV = "HARMONIE_EVT"          -- sandbox namespace (page HARMONIE_EVT)
E.DEFS = E.DEFS or {}
E.ORDER = E.ORDER or {}

-- ------------------------------------------------------------------ log
local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function E.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    if not ok then msg = tostring(fmt) end
    print("[HARMONIE_EVT][" .. tostring(tag) .. "][" .. side() .. "] " .. tostring(msg))
end
E.onceSeen = E.onceSeen or {}
function E.logOnce(key, tag, fmt, ...)
    if E.onceSeen[key] then return end
    E.onceSeen[key] = true
    E.log(tag, fmt, ...)
end

-- ------------------------------------------------------------------ helpers
function E.call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local call = E.call
function E.T(key, ...)
    local ok, s = pcall(getText, key, ...)
    if ok and s and s ~= key then return s end
    return tostring(key)
end
function E.userOf(p)
    if type(p) == "string" then return p end
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and n and tostring(n) or "?"
end
function E.nowMs() return getTimestampMs and getTimestampMs() or 0 end
function E.authority() return not (isClient and isClient()) end
function E.mp() return (isClient and isClient()) or (isServer and isServer()) end
-- admins (access level / role admin, moderator, overseer) and -debug
function E.isAdmin(p)
    if not p then return false end
    if isDebugEnabled then
        local ok, d = pcall(isDebugEnabled)
        if ok and d then return true end
    end
    local ok, a = pcall(function() return p:isAccessLevel("admin") end)
    if ok and a then return true end
    local ok2, lvl = pcall(function() return p:getAccessLevel() end)
    lvl = ok2 and lvl and tostring(lvl):lower() or "none"
    if lvl == "admin" or lvl == "moderator" or lvl == "overseer" then return true end
    local role = call(p, "getRole")
    local rname = role and (call(role, "getName") or tostring(role)) or nil
    if rname and tostring(rname):lower() == "admin" then return true end
    -- the game's own isAdmin() (as the hub does) -- never on the server,
    -- where it is not about this player
    if not (isServer and isServer()) and isAdmin then
        local ok3, me = pcall(isAdmin)
        if ok3 and me == true then return true end
    end
    return false
end
-- a deep copy of plain data (tables of strings / numbers / booleans)
function E.copy(t, depth)
    depth = depth or 0
    if type(t) ~= "table" or depth > 8 then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = E.copy(v, depth + 1) end
    return o
end
function E.isEmpty(t)
    if type(t) ~= "table" then return true end
    for _ in pairs(t) do return false end
    return true
end

-- ------------------------------------------------------------------ sandbox
-- every option of every event: E.svDefaults[name] = default (an event adds
-- its own with def.sandbox); keep them in step with sandbox-options.txt
E.svDefaults = E.svDefaults or {
    Enabled = true, PublicEvent = false, DropsOnlyWhileActive = true, GiveRange = 4, MaxPerEvent = 1, PlaceRange = 3,
    PlayersChangeSkin = true, SkinCooldown = 10, SkinRandomMinutes = 5,
    OnlyZombieDrops = true, NoEventItemsInLoot = true,
}
function E.sv(name)
    local t = SandboxVars and SandboxVars[E.SV]
    local v = t and t[name]
    if v == nil then return E.svDefaults[name] end
    return v
end
function E.svNum(name, lo, hi)
    local v = tonumber(E.sv(name))
    if v == nil or v ~= v then v = tonumber(E.svDefaults[name]) or 0 end
    if lo and v < lo then v = lo end
    if hi and v > hi then v = hi end
    return v
end
function E.on(name) return E.sv(name) == true end
-- Owner 2026-12-18: "switched off for now -- players must not see it, only
-- the admins' debug to test it". Until sandbox PublicEvent is ticked, events
-- exist for admins / -debug only: no right-click, window, hub card,
-- messages or zombie drops for anyone else.
function E.public() return E.on("Enabled") and E.on("PublicEvent") end
function E.visibleTo(p)
    if E.public() then return true end
    return p ~= nil and E.isAdmin(p)
end

-- ------------------------------------------------------------------ register
-- def = {
--   id, name (text key), desc (text key), theme = { bg, head, card, line,
--   accent, accent2, text, dim, good, bad } (0..1 colours), icon (texture),
--   variants = { { id, name } }, layers = { { id, base } } (key order),
--   looks = { [variant] = { ["v1|v2|..."] = { sprite, item } } } or
--   look = function(def, inst) return spriteName end,
--   goals = { { id, layer, value, items = { types }, need = n | needKey,
--               after = goal id, name, icon } },
--   drops = { { item, key, default } },   -- percent per zombie (sandbox key)
--   sandbox = { Key = default, ... },     -- this event's own options
-- }
function E.register(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then
        E.log("Register", "an event without an id was not registered")
        return nil
    end
    if def.enabled == false then
        E.log("Register", "event %s is switched off in its file (enabled = false) -- not registered", def.id)
        return nil
    end
    def.goals = type(def.goals) == "table" and def.goals or {}
    def.layers = type(def.layers) == "table" and def.layers or {}
    def.variants = type(def.variants) == "table" and def.variants or {}
    def.drops = type(def.drops) == "table" and def.drops or {}
    def.goalById = {}
    for _, g in ipairs(def.goals) do
        g.items = type(g.items) == "table" and g.items or {}
        def.goalById[g.id] = g
    end
    for k, v in pairs(type(def.sandbox) == "table" and def.sandbox or {}) do E.svDefaults[k] = v end
    if not E.DEFS[def.id] then E.ORDER[#E.ORDER + 1] = def.id end
    E.DEFS[def.id] = def
    -- every sprite the event can show (finding / adopting its objects)
    def.spriteSet = {}
    for _, byKey in pairs(type(def.looks) == "table" and def.looks or {}) do
        for _, l in pairs(byKey) do if l.sprite then def.spriteSet[l.sprite] = true end end
    end
    E.log("Register", "event %s: %d goal(s), %d layer(s), %d variant(s), %d drop(s)", def.id, #def.goals, #def.layers, #def.variants, #def.drops)
    return def
end
function E.def(id) return id and E.DEFS[id] or nil end
function E.list()
    local out = {}
    for _, id in ipairs(E.ORDER) do if E.DEFS[id] then out[#out + 1] = E.DEFS[id] end end
    return out
end
function E.variantOk(def, v)
    for _, x in ipairs(def and def.variants or {}) do if x.id == v then return true end end
    return false
end

-- ------------------------------------------------------------------ goals (pure: work on a plain instance copy)
function E.need(def, g)
    if not g then return 1 end
    if g.needKey then return math.floor(E.svNum(g.needKey, 1, 100000)) end
    return math.max(1, math.floor(tonumber(g.need) or 1))
end
function E.given(inst, g) return math.floor(tonumber(inst and inst.given and inst.given[g.id]) or 0) end
function E.isDone(inst, g) return inst ~= nil and inst.done ~= nil and inst.done[g.id] == true end
-- "open" = can take items now: not done, and the goal it follows is done
function E.goalState(def, inst, g)
    if E.isDone(inst, g) then return "done" end
    if g.after then
        local a = def.goalById[g.after]
        if a and not E.isDone(inst, a) then return "locked" end
    end
    return "open"
end
function E.left(def, inst, g) return math.max(0, E.need(def, g) - E.given(inst, g)) end
function E.allDone(def, inst)
    if #def.goals == 0 then return false end
    for _, g in ipairs(def.goals) do if not E.isDone(inst, g) then return false end end
    return true
end
function E.progress(def, inst)
    local have, want = 0, 0
    for _, g in ipairs(def.goals) do
        local n = E.need(def, g)
        want = want + n
        have = have + math.min(n, E.isDone(inst, g) and n or E.given(inst, g))
    end
    return have, want
end
-- the value of each layer: the LAST done goal of that layer (def order) wins
function E.layerValues(def, inst)
    local vals = {}
    for _, l in ipairs(def.layers) do vals[l.id] = l.base end
    for _, g in ipairs(def.goals) do
        if g.layer and E.isDone(inst, g) then vals[g.layer] = g.value end
    end
    return vals
end
function E.lookKey(def, inst)
    local vals = E.layerValues(def, inst)
    local parts = {}
    for _, l in ipairs(def.layers) do parts[#parts + 1] = tostring(vals[l.id]) end
    return table.concat(parts, "|")
end
-- ------------------------------------------------------------------ skins
-- Owner 2026-12-18: "a finished item type OPENS the tree skins that use it
-- -- do not pile everything together, or players never see every look; it
-- can be set to random". A skin = one key of the variant's looks table
-- ("garland|orn|top" values). It is unlocked when every non-base value in
-- it has a DONE goal that gives that value; the bare look is always open.
-- inst.skin = the key shown (set when a goal finishes, then chosen in the
-- Skins tab); inst.random = pick a random unlocked skin every
-- SkinRandomMinutes (server watchdog). def.skins == false keeps the old
-- "every finished goal together" look.
function E.bareKey(def)
    local bare = {}
    for _, ly in ipairs(def.layers) do bare[#bare + 1] = tostring(ly.base) end
    return table.concat(bare, "|")
end
local function splitKey(key)
    local out = {}
    for part in (tostring(key) .. "|"):gmatch("(.-)|") do out[#out + 1] = part end
    return out
end
E.splitKey = splitKey
-- the goals a skin needs: { goal, ... } (one per non-base layer value)
function E.skinNeeds(def, key)
    local parts = splitKey(key)
    local out = {}
    for i, ly in ipairs(def.layers) do
        local v = parts[i]
        if v ~= nil and v ~= tostring(ly.base) then
            local found
            for _, g in ipairs(def.goals) do
                if g.layer == ly.id and tostring(g.value) == v then found = g end
            end
            out[#out + 1] = found or false
        end
    end
    return out
end
function E.skinUnlocked(def, inst, key)
    for _, g in ipairs(E.skinNeeds(def, key)) do
        if not g or not E.isDone(inst, g) then return false end
    end
    return true
end
-- every skin of the instance's variant, the bare look first, then by how
-- many decorations, then by the key
function E.skins(def, inst)
    local byKey = def.looks and def.looks[inst and inst.variant or ""]
    local out = {}
    for key, l in pairs(byKey or {}) do
        out[#out + 1] = { key = key, sprite = l.sprite, n = #E.skinNeeds(def, key) }
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n < b.n end return a.key < b.key end)
    return out
end
function E.unlockedSkins(def, inst)
    local out = {}
    for _, sk in ipairs(E.skins(def, inst)) do
        if E.skinUnlocked(def, inst, sk.key) then out[#out + 1] = sk end
    end
    return out
end
-- the skin a finished goal shows off: only that goal's value on its layer
function E.goalSkin(def, g)
    local parts = {}
    for _, ly in ipairs(def.layers) do
        parts[#parts + 1] = (ly.id == g.layer) and tostring(g.value) or tostring(ly.base)
    end
    return table.concat(parts, "|")
end
-- the key the object shows now
function E.currentKey(def, inst)
    if def.skins == false then return E.lookKey(def, inst) end
    local key = inst and inst.skin
    if key and E.skinUnlocked(def, inst, key) then return key end
    return E.bareKey(def)
end
function E.look(def, inst)
    if type(def.look) == "function" then
        local ok, s = pcall(def.look, def, inst)
        if ok and s then return s end
    end
    local byKey = def.looks and def.looks[inst and inst.variant or ""]
    local l = byKey and byKey[E.currentKey(def, inst)]
    if l and l.sprite then return l.sprite end
    -- nothing for this key: the variant's bare look
    l = byKey and byKey[E.bareKey(def)]
    return l and l.sprite or nil
end
function E.goalByItem(def, inst, ft)
    for _, g in ipairs(def.goals) do
        for _, t in ipairs(g.items) do
            if t == ft and E.goalState(def, inst, g) == "open" then return g end
        end
    end
    return nil
end
-- an event "runs" while one of its instances is not finished
function E.running(def, insts)
    for _, inst in pairs(insts or {}) do
        if inst.ev == def.id and not E.allDone(def, inst) then return true end
    end
    return false
end

-- ------------------------------------------------------------------ the world object
function E.markOf(obj)
    if not obj or not obj.getModData then return nil end
    -- hasModData first (getModData makes an empty table on every object)
    if obj.hasModData and call(obj, "hasModData") == false then return nil end
    local md = call(obj, "getModData")
    return md and md.HEVT or nil
end
function E.spriteName(obj)
    local spr = call(obj, "getSprite")
    return spr and call(spr, "getName") or nil
end
-- the instance's object on its square: marked with its id, else one of the
-- event's sprites (adopted and marked again by the server)
function E.findObject(inst)
    if not inst then return nil end
    local cell = getCell and getCell()
    local sq = cell and call(cell, "getGridSquare", tonumber(inst.x), tonumber(inst.y), tonumber(inst.z))
    if not sq then return nil, nil end
    local objs = call(sq, "getObjects")
    if not objs then return nil, sq end
    local def = E.def(inst.ev)
    local byName
    for i = 0, objs:size() - 1 do
        local o = objs:get(i)
        local m = E.markOf(o)
        if m and tostring(m.id) == tostring(inst.id) then return o, sq end
        if not byName and not m and def and def.spriteSet then
            local n = E.spriteName(o)
            if n and def.spriteSet[n] then byName = o end
        end
    end
    return byName, sq
end
function E.isEventObject(obj) return E.markOf(obj) ~= nil end

return E
