--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: things people make better (shared)
--
-- What the twelve building and workshop professions (02 15 16 24-32) share:
--   M.objects / M.at        things standing in the world around a character
--   M.placeWork, M.itemWork N.work on such a thing, or on a carried thing
--                           with a choice
--   M.note(item)            notes on a weapon: sharper, balanced, alloy ...
--                           They work for whoever swings it.
--   M.mark(object)          notes on a standing thing: room, bed, wall, oven
--   M.built(ability, fn)    after something was built from the build menu
--   M.vehicle, M.charge     cars and batteries
--
-- Notes live in the thing's own modData, so they are saved with it. The game
-- keeps a cupboard's room itself; the note says it was done and brings it
-- back when the cupboard was picked up and put down again.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Work"
require "HARMONIE_RNR/RNR_Job_Leather"
require "HARMONIE_RNR/RNR_Recipes"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Make = K.Make or {}
local M = K.Make
local function LOG(fmt, ...) K.log("Make", fmt, ...) end
local function mp() return isServer ~= nil and isServer() == true end
M.REACH = 2

-- by name (the lists of the tool card, our own things) and by the game's tag (tags_index.txt): tools of other mods
M.TOOLS = {
    hammer = N.set({ "BallPeenHammer", "BallPeenHammerForged", "Hammer", "HammerForged", "HammerStone", "SmithingHammer", "RNR_MultiTool" }),
    saw = N.set({ "CrudeSaw", "GardenSaw", "Saw", "RNR_MultiTool" }),
    screwdriver = N.set({ "Handiknife", "Multitool", "Screwdriver", "Screwdriver_Improvised", "Screwdriver_Old", "RNR_MultiTool" }),
    wrench = N.set({ "Ratchet", "Wrench" }),
    pliers = N.set({ "MetalworkingPliers", "Multitool", "Pliers", "RNR_MultiTool" }),
    sledge = N.set({ "Sledgehammer", "Sledgehammer2", "SledgehammerForged" }),
    whetstone = N.set({ "CrudeWhetstone", "Whetstone" }),
    tongs = N.set({ "Tongs", "CrudeWoodenTongs", "KitchenTongs" }),
    torch = N.set({ "BlowTorch" }),
}
-- the first tag is the one the game's recipes ask for; the blowtorch has none
M.TOOLTAGS = {
    hammer = { "base:hammer", "base:smithinghammer", "base:clubhammer" }, saw = { "base:saw", "base:crudesaw", "base:smallsaw" }, screwdriver = { "base:screwdriver" },
    wrench = { "base:wrench" }, pliers = { "base:pliers", "base:metalworkingpliers" }, sledge = { "base:sledgehammer" }, whetstone = { "base:whetstone" }, tongs = { "base:tongs", "base:crudetongs" },
}
for k, tags in pairs(M.TOOLTAGS) do N.tag(M.TOOLS[k], tags) end
M.KINDS = { "hammer", "saw", "screwdriver", "wrench", "pliers" }
M.KIT = "Base.RNR_ToolKit"
for _, k in ipairs(M.KINDS) do M.TOOLS[k][M.KIT] = true end
function M.tool(k) return { types = M.TOOLS[k], ic = k == "whetstone" and "ic_whet" or k == "torch" and "ic_fire" or "ic_tool", key = "IGUI_RNR_Need_t_" .. k } end
-- one thing that is used up; uses = so many uses of it; tags = what else counts, by the game's tag
function M.need(key, ic, types, n, uses, tags)
    local set = N.set(type(types) == "string" and { types } or types)
    if tags then N.tag(set, tags) end
    return { types = set, n = n, uses = uses, ic = "ic_" .. ic, key = "IGUI_RNR_Need_" .. key }
end
M.COAL = N.tag(N.set({ "Charcoal", "CharcoalCrafted", "Coke" }), { "base:charcoal" })

-- ------------------------------------------------------------------ standing things
function M.prop(o, name)
    local pr = call(o, "getProperties")
    if not pr or call(pr, "has", name) ~= true then return nil end
    local v = call(pr, "get", name)
    return v ~= nil and tostring(v) or nil
end
function M.sprite(o) return tostring(call(call(o, "getSprite"), "getName") or "") end
function M.nameOf(o)
    local s = call(o, "getEntityDisplayName")
    if type(s) == "string" and s ~= "" then return s end
    local g, c = M.prop(o, "GroupName"), M.prop(o, "CustomName")
    s = g and c and g .. " " .. c or c or call(o, "getName")
    if not s or s == "" then return K.T("IGUI_RNR_Mk_thing") end
    if Translator and Translator.getMoveableDisplayName then
        local ok, t = pcall(Translator.getMoveableDisplayName, s)
        if ok and t then return tostring(t) end
    end
    return tostring(s)
end
function M.idOf(o)
    local x, y, z = FX.pos(call(o, "getSquare"))
    return string.format("%.0f,%.0f,%.0f,%.0f", x, y, z, tonumber(call(o, "getObjectIndex")) or -1)
end
function M.square(x, y, z) return call(getCell and getCell(), "getGridSquare", x, y, z) end
-- every thing on the squares around a character that passes the test
function M.objects(p, range, test)
    local out = {}
    local x, y, z = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    for i = x - range, x + range do
        for j = y - range, y + range do
            local list = call(M.square(i, j, z), "getObjects")
            for n = 0, (tonumber(call(list, "size")) or 0) - 1 do
                local o = list:get(n)
                if o and test(o) then out[#out + 1] = o end
            end
        end
    end
    return out
end
function M.nearest(p, range, test)
    local best, far
    for _, o in ipairs(M.objects(p, range, test)) do
        local x, y = FX.pos(call(o, "getSquare"))
        local px, py = FX.pos(p)
        local d = (x + 0.5 - px) ^ 2 + (y + 0.5 - py) ^ 2
        if not far or d < far then best, far = o, d end
    end
    return best
end
-- "x,y,z,index:choice" from a client: the thing itself, if it is close enough and fits
function M.byId(p, id, test)
    local x, y, z, n, pick = tostring(id):match("^(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+):?(.*)$")
    if not x then return nil end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    local px, py, pz = FX.pos(p)
    if pz ~= z or math.abs(x + 0.5 - px) > M.REACH + 1 or math.abs(y + 0.5 - py) > M.REACH + 1 then return nil end
    local list = call(M.square(x, y, z), "getObjects")
    local size = tonumber(call(list, "size")) or 0
    n = tonumber(n)
    local o = n >= 0 and n < size and list:get(n) or nil
    if not o or not test(o) then
        o = nil
        for i = 0, size - 1 do if not o and test(list:get(i)) then o = list:get(i) end end
    end
    return o, pick ~= "" and pick or nil
end
local function fill(q)
    q.sec, q.needs = q.sec or 5, q.needs or {}
    for _, w in pairs(q.sub or {}) do w.sec, w.needs = w.sec or q.sec, w.needs or {} end
end
-- work on a standing thing. q.fits(o) = this kind of thing; q.picks = choices; q.test(p, o, pick)
function M.placeWork(abId, q)
    fill(q)
    q.list = function(p)
        local out = {}
        for _, o in ipairs(M.objects(p, M.REACH, q.fits)) do
            for _, pick in ipairs(q.picks or { "" }) do
                if q.test(p, o, pick ~= "" and pick or nil) then
                    out[#out + 1] = { id = M.idOf(o) .. (pick ~= "" and ":" .. pick or ""), pick = pick, name = M.nameOf(o), ic = q.icon and q.icon(o, pick), say = pick ~= "" and K.T("IGUI_RNR_Pick_" .. pick) or nil }
                end
            end
        end
        return out
    end
    q.find = function(p, id) return M.byId(p, id, q.fits) end
    q.at = function(p, objects)
        for _, o in ipairs(objects or {}) do
            if q.fits(o) and FX.dist(p, call(o, "getSquare") or o) <= M.REACH + 2 then
                for _, pick in ipairs(q.picks or { "" }) do if q.test(p, o, pick ~= "" and pick or nil) then return M.idOf(o) end end
            end
        end
        return nil
    end
    N.work(abId, q)
end
local function wid(it) return string.format("%.0f", tonumber(call(it, "getID")) or 0) end
-- work on a carried thing with choices: q.picks, q.test(p, item, pick)
function M.itemWork(abId, q)
    fill(q)
    q.item = true
    q.list = function(p)
        local out = {}
        N.walk(p, function(it, t)
            for _, pick in ipairs(q.picks or { "" }) do
                if q.test(p, it, pick ~= "" and pick or nil) then
                    local c, m = tonumber(call(it, "getCondition")), tonumber(call(it, "getConditionMax"))
                    out[#out + 1] = { id = wid(it) .. (pick ~= "" and ":" .. pick or ""), pick = pick, t = t, name = N.name(it), bar = c and m and m > 0 and c / m or nil, say = pick ~= "" and K.T("IGUI_RNR_Pick_" .. pick) or nil }
                end
            end
        end)
        return out
    end
    q.find = function(p, id)
        local a, pick = tostring(id):match("^(%-?%d+):?(.*)$")
        return a and N.byId(p, a) or nil, pick ~= "" and pick or nil
    end
    N.work(abId, q)
end

-- ------------------------------------------------------------------ notes on a standing thing (modData RNR_o)
function M.has(o)
    if not o or call(o, "hasModData") == false then return nil end
    local md = call(o, "getModData")
    return md and type(md.RNR_o) == "table" and md.RNR_o or nil
end
function M.mark(o, change)
    local md = call(o, "getModData")
    if not md then return nil end
    md.RNR_o = type(md.RNR_o) == "table" and md.RNR_o or {}
    change(md.RNR_o)
    if mp() then call(o, "transmitModData") end
    return md.RNR_o
end
-- the room of a cupboard: base * (1 + share), 100 at most (the game's own end)
M.ROOM_TOP = 100
function M.roomOf(o)
    local n, box = M.has(o), call(o, "getContainer")
    if not n or not box or (tonumber(n.room) or 0) <= 0 then return false end
    local want = math.min(M.ROOM_TOP, math.floor((tonumber(n.base) or 0) * (1 + n.room) + 0.5))
    if (tonumber(call(box, "getCapacity")) or want) < want then call(box, "setCapacity", want); return true end
    return false
end
-- more room; a better share takes the place of a smaller one, they never add up -> was, now
function M.giveRoom(o, share, by)
    local box = call(o, "getContainer")
    local cap = tonumber(call(box, "getCapacity"))
    if not cap or cap <= 0 then return nil end
    local n = M.has(o)
    if n and (tonumber(n.room) or 0) >= share then return nil end
    M.mark(o, function(q)
        q.base = tonumber(q.base) or cap
        q.room, q.by = share, by
    end)
    M.roomOf(o)
    return cap, tonumber(call(box, "getCapacity"))
end
M.SWEEP_MS, M.SWEEP_R = 5000, 4
M.SWEEPS = M.SWEEPS or {}          -- fn(p): what a profession looks after, on the world side
function M.sweep(p)
    M.objects(p, M.SWEEP_R, function(o)
        if M.has(o) and M.roomOf(o) then K.logOnce("room", "Make", "a worked-on cupboard got its room back (logged once)") end
        return false
    end)
end

-- ------------------------------------------------------------------ notes on a weapon (modData RNR_w)
-- fine = hits left, angle = cut | last, bal = light | sturdy, alloy = light | strong | tough, hard = true, edge = hits left
M.W = { fine = 0.05, cut = 0.08, last = 0.15, balLight = 0.10, balSturdy = 0.15, alloyLight = 0.10, alloyStrong = 0.10, alloyTough = 0.20, hard = 0.15, edge = 0.15, edgeWear = 0.25 }
M.KEEN = 0.15                     -- edge_retention: the sharpness of its owner's blades lasts longer
M.KEEP = "bladesmith.edge_retention"
function M.note(w)
    local md = w and call(w, "getModData")
    return md and type(md.RNR_w) == "table" and md.RNR_w or nil
end
function M.setNote(p, w, change)
    local md = call(w, "getModData")
    md.RNR_w = type(md.RNR_w) == "table" and md.RNR_w or {}
    change(md.RNR_w)
    N.sync(p, w)
    K.toClient(p, "wnote", { id = tonumber(call(w, "getID")), n = K.copy(md.RNR_w) })
    return md.RNR_w
end
-- what the notes are worth -> damage, damage of an ultimate, less wear, the same of an ultimate, endurance saved
function M.power(w)
    local n = M.note(w)
    if not n then return 0, 0, 0, 0, 0 end
    local W, add, ult, wear, wult, save = M.W, 0, 0, 0, 0, 0
    if (tonumber(n.fine) or 0) > 0 then add = add + W.fine end
    if n.angle == "cut" then add = add + W.cut elseif n.angle == "last" then wear = wear + W.last end
    if n.bal == "light" then save = save + W.balLight elseif n.bal == "sturdy" then wear = wear + W.balSturdy end
    if n.alloy == "strong" then add = add + W.alloyStrong elseif n.alloy == "tough" then wear = wear + W.alloyTough elseif n.alloy == "light" then save = save + W.alloyLight end
    if n.hard then wear = wear + W.hard end
    if (tonumber(n.edge) or 0) > 0 then ult, wult = ult + W.edge, wult + W.edgeWear end
    return add, ult, wear, wult, save
end
M.wearing = M.wearing or {}
M.WEAR_MS = 500
local function num(o, m) return tonumber(call(o, m)) end
function M.sharp(w) return call(w, "hasSharpness") == true end
-- what the weapon is now; half a second later part of what the blow cost it comes back
function M.watch(p, w)
    for _, q in ipairs(M.wearing) do if q.w == w then return end end
    local _, _, wear, wult = M.power(w)
    local keen = K.has(p, M.KEEP) and M.sharp(w)
    if wear + wult <= 0 and not keen then return end
    M.wearing[#M.wearing + 1] = { p = p, w = w, at = K.nowMs() + M.WEAR_MS, wear = wear, wult = wult, keen = keen and M.KEEN or 0,
        c = num(w, "getCondition"), h = call(w, "hasHeadCondition") == true and num(w, "getHeadCondition") or nil, s = M.sharp(w) and num(w, "getSharpness") or nil }
end
function M.worn(q)
    local w = q.w
    local day, ult = q.wear, q.wult
    local share = math.min(0.9, K.capped("Wear", day, ult))
    local c, h, s = num(w, "getCondition"), q.h and num(w, "getHeadCondition"), q.s and num(w, "getSharpness")
    local did = false
    if not c or c <= 0 then return end             -- broken stays broken
    if q.c and c < q.c and share > 0 and FX.rand(100) < share * 100 then call(w, "setCondition", math.min(q.c, c + 1)); did = true end
    if h and h < q.h and share > 0 and FX.rand(100) < share * 100 then call(w, "setHeadCondition", math.min(q.h, h + 1)); did = true end
    if s and s < q.s then
        local keen = math.min(0.9, K.capped("Wear", day + q.keen, ult))
        call(w, "setSharpness", s + (q.s - s) * keen)
        did = true
    end
    if did then
        N.sync(q.p, w)
        K.logOnce("worn:" .. K.nameOf(q.p), "Make", "%s: a worked-on weapon wears less (logged once)", K.nameOf(q.p))
    end
end
function M.tick()
    if #M.wearing == 0 then return end
    local now, keep, due = K.nowMs(), {}, {}
    for _, q in ipairs(M.wearing) do if now >= q.at then due[#due + 1] = q else keep[#keep + 1] = q end end
    if #due == 0 then return end
    M.wearing = keep
    for _, q in ipairs(due) do
        local ok, err = pcall(M.worn, q)
        if not ok then K.logOnce("worn", "Make", "wear FAILED: %s", tostring(err)) end
    end
end
if not M.hitWatched then
    M.hitWatched = true
    FX.GUEST_HITS[#FX.GUEST_HITS + 1] = function(p, z, w, c)
        if c.shove or not w then return end
        M.watch(p, w)
        local n = M.note(w)
        if not n then return end
        local add, ult = M.power(w)
        c.add, c.ult = c.add + add, (c.ult or 0) + ult
        for _, k in ipairs({ "fine", "edge" }) do
            local left = tonumber(n[k]) or 0
            if left > 0 then
                n[k] = left - 1
                if left == 1 then
                    n[k] = nil
                    FX.tell(p, "IGUI_RNR_Msg_worn_" .. k, N.name(w))
                end
                if left == 1 or left % 10 == 0 then K.toClient(p, "wnote", { id = tonumber(call(w, "getID")), n = K.copy(n) }) end
            end
        end
    end
    -- a light weapon tires its bearer less
    local before = FX.guestSaver
    FX.guestSaver = function(p, mem)
        local s = before and before(p, mem) or 0
        local w = not FX.fast(p) and call(p, "getPrimaryHandItem") or nil
        if w and instanceof(w, "HandWeapon") then
            local _, _, _, _, save = M.power(w)
            s = s + save
        end
        return s
    end
end
function M.melee(it) return it ~= nil and instanceof(it, "HandWeapon") and call(it, "isRanged") ~= true end
function M.held(p)
    local w = call(p, "getPrimaryHandItem")
    return M.melee(w) and w or nil
end
M.WOODEN = { "Bat", "Plank", "Stick", "Branch", "Handle", "Pool", "Broom", "Pencil", "Wood", "TableLeg", "ChairLeg", "Cudgel", "Bone", "Stone", "Flint" }
-- a weapon with metal in it (by its name: the game has no question for that)
function M.metal(it)
    local t = tostring(call(it, "getType") or call(it, "getFullType"))
    for _, w in ipairs(M.WOODEN) do if t:find(w, 1, true) then return false end end
    return true
end
-- things carried in these notes from a part into the weapon made of it
N.GUEST_RECIPES[#N.GUEST_RECIPES + 1] = function(p, name, new, used)
    local from
    for _, u in ipairs(used) do from = from or M.note(u) end
    if not from then return end
    for _, it in ipairs(new) do
        if instanceof(it, "HandWeapon") and not M.note(it) then
            M.setNote(p, it, function(n) n.hard, n.alloy = from.hard, from.alloy end)
        end
    end
end

-- ------------------------------------------------------------------ building from the game's build menu
M.BUILT, M.BUILD_TIME, M.WRAPS = M.BUILT or {}, M.BUILD_TIME or {}, M.WRAPS or {}
function M.built(abId, fn) M.BUILT[#M.BUILT + 1] = { ab = abId, fn = fn } end
local function around(x, y, z)
    local out = {}
    for i = x - 1, x + 3 do
        for j = y - 1, y + 3 do
            local list = call(M.square(i, j, z), "getObjects")
            for n = 0, (tonumber(call(list, "size")) or 0) - 1 do out[#out + 1] = list:get(n) end
        end
    end
    return out
end
function M.wants(recipe, skill)
    for i = 0, (tonumber(call(recipe, "getRequiredSkillCount")) or 0) - 1 do
        if call(call(recipe, "getRequiredSkill", i), "getPerk") == K.perk(skill) then return true end
    end
    return false
end
function M.wrap(why)
    local B = ISBuildIsoEntity
    if not M.wrapped and type(B) == "table" and type(B.new) == "function" and type(B.create) == "function" then
        M.wrapped = true
        local new, create = B.new, B.create
        -- the names are those of the game: in multiplayer it sends the parameters of
        -- `new` to the server by their NAMES (see FX.wrapHands)
        B.new = function(self, character, objectInfo, nSprite, containers, logic, ...)
            local o = new(self, character, objectInfo, nSprite, containers, logic, ...)
            if o and tonumber(o.maxTime) and o.maxTime > 1 then
                local share = 0
                for abId, fn in pairs(M.BUILD_TIME) do if K.has(character, abId) then share = share + fn(character, o) end end
                if share > 0 then o.maxTime = math.max(2, math.floor(o.maxTime * (1 - math.min(0.9, K.capped("WorkTime", share))) + 0.5)) end
            end
            return o
        end
        B.create = function(self, x, y, z, ...)
            local p = self.character
            local todo = {}
            if K.authority() and K.isPlayer(p) then for _, q in ipairs(M.BUILT) do if K.has(p, q.ab) then todo[#todo + 1] = q end end end
            if #todo == 0 then return create(self, x, y, z, ...) end
            local had = {}
            for _, o in ipairs(around(x, y, z)) do had[o] = true end
            local r = create(self, x, y, z, ...)
            local made, used = {}, {}
            for _, o in ipairs(around(x, y, z)) do if not had[o] then made[#made + 1] = o end end
            if #made > 0 then
                local list = call(self.buildPanelLogic, "getAllConsumedItems")
                for i = 0, (tonumber(call(list, "size")) or 0) - 1 do used[#used + 1] = list:get(i) end
                for _, q in ipairs(todo) do
                    local ok, err = pcall(q.fn, p, made, self.craftRecipe, used)
                    if not ok then K.logOnce("built:" .. q.ab, "Make", "%s FAILED: %s", q.ab, tostring(err)) end
                end
            end
            return r
        end
        LOG("the build menu is watched (%s)", why)
    end
    for _, fn in ipairs(M.WRAPS) do pcall(fn, why) end
end
-- ------------------------------------------------------------------ taking apart gives more
-- { ab, fn(p, props, item type) -> share, least }: least = this many of 100 at the least
M.SCRAP = M.SCRAP or {}
M.WRAPS[#M.WRAPS + 1] = function(why)
    local P = ISMoveableSpriteProps
    if M.scrapped or type(P) ~= "table" or type(P.getScrapItemsList) ~= "function" or type(P.addScrapItemToList) ~= "function" then return end
    M.scrapped = true
    local list, add = P.getScrapItemsList, P.addScrapItemToList
    P.getScrapItemsList = function(self, p, ...)
        M.scrapper = p
        local ok, r = pcall(list, self, p, ...)
        M.scrapper = nil
        if not ok then error(r) end
        return r
    end
    P.addScrapItemToList = function(self, items, item, max, chance, skill, size, ...)
        local p = M.scrapper
        if p and K.isPlayer(p) and tonumber(chance) then
            local share, least = 0, 0
            for _, q in ipairs(M.SCRAP) do
                if K.has(p, q.ab) then
                    local ok, a, b = pcall(q.fn, p, self, tostring(item))
                    if ok then share, least = share + (tonumber(a) or 0), math.max(least, tonumber(b) or 0) end
                end
            end
            if share > 0 or least > 0 then
                local c = tonumber(skill) and skill > 0 and skill <= 100 and chance * skill / 100 or chance
                c = math.max(c * (1 + K.capped("Yield", share)), math.min(least, chance))
                return add(self, items, item, max, math.min(100, c), nil, size, ...)
            end
        end
        return add(self, items, item, max, chance, skill, size, ...)
    end
    LOG("taking things apart is watched (%s)", why)
end

-- ------------------------------------------------------------------ fire: part of the fuel is left over
function M.fuelBack(p, used, share, key, types)
    local n = 0
    for _, u in ipairs(used) do
        local t = tostring(call(u, "getFullType"))
        if N.fits(types or M.COAL, u, t) and FX.rand(100) < share * 100 and N.give(p, t) then n = n + 1 end
    end
    if n > 0 then
        LOG("%s: %d fuel left over (%s)", K.nameOf(p), n, key)
        FX.tell(p, "IGUI_RNR_Msg_fuelBack", tostring(n))
    end
end

-- ------------------------------------------------------------------ cars and batteries
function M.vehicle(p)
    return call(p, "getUseableVehicle") or call(p, "getNearVehicle")
end
function M.parts(v)
    local out = {}
    for i = 0, (tonumber(call(v, "getPartCount")) or 0) - 1 do
        local part = call(v, "getPartByIndex", i)
        if part then out[#out + 1] = part end
    end
    return out
end
-- a part you can take off or that has a state of its own
function M.partState(part)
    local id = tostring(call(part, "getId"))
    local list = call(part, "getItemType")
    local takes = list ~= nil and call(list, "isEmpty") ~= true
    local item = call(part, "getInventoryItem")
    if not takes and id ~= "Engine" then return nil end
    return { part = part, id = id, item = item, gone = takes and item == nil, c = num(part, "getCondition") or 0 }
end
M.CELLS = N.set({ "CarBattery1", "CarBattery2", "CarBattery3", "RNR_BatteryPack" })
N.tag(M.CELLS, { "base:carbattery" })
function M.charge(it) return math.max(0, math.min(1, num(it, "getCurrentUsesFloat") or 0)) end
function M.setCharge(p, it, v)
    call(it, "setUsedDelta", math.max(0, math.min(1, v)))
    N.sync(p, it)
end
-- living zombies around a place -> how many
function M.count(x, y, z, r)
    local n = 0
    local list = call(getCell and getCell(), "getZombieList")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local q = list:get(i)
        if q and call(q, "isDead") ~= true then
            local a, b, c = FX.pos(q)
            if c == z and (a - x - 0.5) ^ 2 + (b - y - 0.5) ^ 2 <= r * r then n = n + 1 end
        end
    end
    return n
end
-- may this character change things here? (safehouses, multiplayer)
function M.allowed(p, sq)
    if not mp() or not SafeHouse or not SafeHouse.isSafehouseAllowInteract then return true end
    local ok, v = pcall(SafeHouse.isSafehouseAllowInteract, sq, p)
    return ok and v ~= false
end

if Events then
    if Events.OnTick then
        Events.OnTick.Add(function()
            if K.authority() then M.tick() end
            local now = K.nowMs()
            if now < (M.at_ or 0) then return end
            M.at_ = now + M.SWEEP_MS
            if K.authority() then
                for _, p in ipairs(S.players()) do
                    M.sweep(p)
                    for _, fn in ipairs(M.SWEEPS) do
                        local ok, err = pcall(fn, p)
                        if not ok then K.logOnce("sweep", "Make", "looking after things FAILED: %s", tostring(err)) end
                    end
                end
            elseif K.Client and K.Client.me() then M.sweep(K.Client.me()) end
        end)
    end
    if Events.OnGameStart then Events.OnGameStart.Add(function() M.wrap("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() M.wrap("server started") end) end
end

return M
