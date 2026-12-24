--[[
    HARMONIE - Life With Style 1.8.0 : the Battered Gift Box (server; single player too)

    Owner, 2026-12-24: "using it opens a window with 3 gift boxes: 3 things are
    rolled behind the scenes, then the player picks one", "peeking glasses, to
    look into a box before opening", and the event debug page gives boxes to
    everyone / one player.

    The box and the glasses are gacha items (counts in the wardrobe record,
    LWS_Gacha.lua). Opening rolls the three boxes ONCE and keeps them in the
    record:  o.gift = { boxes = { { t = tier, p = piece, tex, s = set, seen } x 3 } }
    -- closing the window, a lost connection or a restart shows the SAME three
    again (no re-roll by leaving). The gift box is used up only when one is
    picked. What is inside is never sent before that, except a box looked
    into with the glasses.

    Commands: GiftOpen {}, GiftPeek { i }, GiftPick { i };
    admins: AdminGiftList {}, AdminGift { what, n, owner | all, offline }.
    Replies: GiftOpen { seen, peeksLeft }, GiftPeeked { i, box },
    GiftResult { i, box, cookie } (the two boxes left behind are never told --
    owner: "do not reveal the boxes that were not opened"), GiftNo { why }, GiftGot { id, n }, AdminGiftData.
]]
require "HARMONIELifeWithStyle/LWS_GiftRules"
require "HARMONIELifeWithStyle/LWS_Gacha"

LWS.Gift = LWS.Gift or {}
local GF = LWS.Gift
local R = LWS.GiftRules
local log = function(...) LWS.log("Gift", ...) end

GF.GIVE_MAX = 99

local function rnd(n) return ZombRand(n) end
local function count(o, id) return tonumber(o.gacha and o.gacha[id]) or 0 end
local function take(o, id)
    local n = count(o, id) - 1
    o.gacha[id] = n > 0 and n or nil
end
local function plain(b)
    return b and { t = b.t, p = b.p, tex = b.tex, s = b.s } or nil
end
local function no(player, why, detail)
    log("%s: refused (%s)%s", LWS.name(player), why, detail and (" " .. tostring(detail)) or "")
    LWS.toClient(player, "GiftNo", { why = why })
end

-- a saved session is only good while every box in it still means something
local function session(o)
    local g = o.gift
    if type(g) ~= "table" or type(g.boxes) ~= "table" then return nil end
    for i = 1, R.COUNT do
        local b = g.boxes[i]
        if type(b) ~= "table" or not R.TIER[tostring(b.t)] or (b.t ~= "coal" and not LWS.PIECE[tostring(b.p)]) then return nil end
    end
    return g
end
local function seenCount(g)
    local n = 0
    for i = 1, R.COUNT do if g.boxes[i].seen then n = n + 1 end end
    return n
end
-- the three designs of this session (all different), kept with it
local function designs(g)
    if type(g.looks) == "table" and tonumber(g.looks[R.COUNT]) then return g.looks end
    local bag, out = {}, {}
    for i = 1, R.LOOKS do bag[i] = i end
    for i = 1, R.COUNT do out[i] = table.remove(bag, ZombRand(#bag) + 1) end
    g.looks = out
    return out
end
-- looks left in the pair already in use (o.giftLooks)
local function spare(o) return math.max(0, math.floor(tonumber(o.giftLooks) or 0)) end
local function sendOpen(player, o, g)
    local seen = {}
    for i = 1, R.COUNT do if g.boxes[i].seen then seen[#seen + 1] = { i = i, box = plain(g.boxes[i]) } end end
    LWS.toClient(player, "GiftOpen", { looks = { designs(g)[1], designs(g)[2], designs(g)[3] }, spare = spare(o), seen = seen, peeksLeft = R.peekLimit() - seenCount(g) })
end

function GF.open(player, o)
    if count(o, R.BOX) <= 0 then no(player, "NoBox"); return end
    local g = session(o)
    if not g then
        g = { boxes = {} }
        for i = 1, R.COUNT do g.boxes[i] = R.roll(rnd) end
        o.gift = g
        log("%s opens a gift box: rolled %s / %s / %s", LWS.name(player),
            GF.say(g.boxes[1]), GF.say(g.boxes[2]), GF.say(g.boxes[3]))
    else
        log("%s comes back to the same three boxes", LWS.name(player))
    end
    sendOpen(player, o, g)
end
function GF.say(b) return tostring(b.t) .. (b.p and (":" .. tostring(b.p) .. (b.tex and ("#" .. b.tex) or "")) or "") end

function GF.peek(player, o, i)
    local g = session(o)
    if not g or not g.boxes[i] or count(o, R.BOX) <= 0 then no(player, "NoSession"); return end
    if g.boxes[i].seen then LWS.toClient(player, "GiftPeeked", { spare = spare(o), i = i, box = plain(g.boxes[i]), peeksLeft = R.peekLimit() - seenCount(g) }); return end
    if spare(o) <= 0 and count(o, R.GLASSES) <= 0 then no(player, "NoGlasses"); return end
    if seenCount(g) >= R.peekLimit() then no(player, "PeekLimit"); return end
    -- a pair works R.glassesUses() times: the count goes down when a new pair
    -- is put on, its other looks wait in the record
    if spare(o) > 0 then
        o.giftLooks = spare(o) - 1
    else
        take(o, R.GLASSES)
        o.giftLooks = R.glassesUses() - 1
    end
    if o.giftLooks <= 0 then o.giftLooks = nil end
    g.boxes[i].seen = true
    log("%s looks into box %d: %s (%d glasses left, %d look(s) in the pair in use)", LWS.name(player), i, GF.say(g.boxes[i]), count(o, R.GLASSES), spare(o))
    LWS.toClient(player, "GiftPeeked", { spare = spare(o), i = i, box = plain(g.boxes[i]), peeksLeft = R.peekLimit() - seenCount(g) })
    LWS.Gacha.sendState(player)
end

local function giveItem(player, fullType)
    local inv = player:getInventory()
    local item = inv and inv:AddItem(fullType)
    if not item then return false end
    if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, item) end
    return true
end

function GF.pick(player, o, i)
    local g = session(o)
    if not g or not g.boxes[i] then no(player, "NoSession"); return end
    if count(o, R.BOX) <= 0 then no(player, "NoBox"); return end
    local b = g.boxes[i]
    if b.t == "coal" then
        if not giveItem(player, R.COAL) then no(player, "Failed", R.COAL); return end
    else
        local uid = tostring(o.nextId)
        o.nextId = o.nextId + 1
        local gt = getGameTime and getGameTime()
        o.items[uid] = { p = b.p, at = gt and math.floor(gt:getWorldAgeHours()) or 0, by = "gift box", tex = b.tex }
    end
    take(o, R.BOX)
    o.gift = nil
    local cookie = giveItem(player, R.COOKIE)
    log("%s picked box %d and got %s + %s (%d boxes left)", LWS.name(player), i, GF.say(b), cookie and "a cookie" or "NO cookie (could not make " .. R.COOKIE .. ")", count(o, R.BOX))
    LWS.toClient(player, "GiftResult", { i = i, box = plain(b), cookie = cookie })
    LWS.Gacha.sendState(player)
    if b.t ~= "coal" then LWS.Server.sendState(player, o) end
end

-- ------------------------------------------------------------- admins
local function adminData(note)
    local db = LWS.Server.db()
    local list, seen = {}, {}
    local function add(key, name, online)
        if not key or seen[key] then return end
        seen[key] = true
        local o = db.owners[key]
        list[#list + 1] = { key = key, name = name or key, online = online, box = o and count(o, R.BOX) or 0, glasses = o and count(o, R.GLASSES) or 0 }
    end
    local online = isServer and isServer() and getOnlinePlayers and getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do
        local p = online:get(i)
        add(LWS.ownerKey(p), LWS.name(p), true)
    end
    if not (isServer and isServer()) then
        local p = getPlayer and getPlayer()
        if p then add(LWS.ownerKey(p), LWS.name(p), true) end
    end
    for k, o in pairs(db.owners) do add(k, o.name or k, false) end
    table.sort(list, function(a, b)
        if a.online ~= b.online then return a.online end
        return tostring(a.name) < tostring(b.name)
    end)
    return { players = list, note = note }
end

function GF.give(key, id, n)
    local o = LWS.Server.owner(key, true)
    o.gacha = o.gacha or {}
    o.gacha[id] = count(o, id) + n
    local target = LWS.Server.onlineByKey(key)
    if target then
        LWS.Gacha.sendState(target)
        LWS.toClient(target, "GiftGot", { id = id, n = n })
    end
end

local function adminGive(player, args)
    local id = tostring(args.what or "")
    if id ~= R.BOX and id ~= R.GLASSES then log("REJECTED AdminGift from %s: %s is not a gift item", LWS.name(player), id); return end
    local n = math.floor(tonumber(args.n) or 0)
    if n < 1 or n > GF.GIVE_MAX then log("REJECTED AdminGift from %s: %s pieces", LWS.name(player), tostring(args.n)); return end
    local given = 0
    if args.all == true then
        for _, r in ipairs(adminData().players) do
            if r.online or args.offline == true then GF.give(r.key, id, n); given = given + 1 end
        end
        log("%s GAVE %d x %s to EVERYONE%s: %d players", LWS.name(player), n, id, args.offline == true and " (offline too)" or " online", given)
    else
        local key = tostring(args.owner or "")
        local known = false
        for _, r in ipairs(adminData().players) do if r.key == key then known = true end end
        if not known then log("REJECTED AdminGift from %s: no player %s", LWS.name(player), key); return end
        GF.give(key, id, n)
        given = 1
        log("%s GAVE %d x %s to %s", LWS.name(player), n, id, key)
    end
    LWS.toClient(player, "AdminGiftData", adminData({ id = id, n = n, players = given }))
end

function GF.handle(player, command, args)
    args = type(args) == "table" and args or {}
    if command == "AdminGift" or command == "AdminGiftList" then
        if not LWS.isAdmin(player) then
            log("REJECTED %s from %s: not an admin", command, LWS.name(player))
            LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_NotAdmin" })
            return
        end
        if command == "AdminGift" then adminGive(player, args) else LWS.toClient(player, "AdminGiftData", adminData()) end
        return
    end
    if player:isDead() then return end
    local o = LWS.Gacha.ownerOf(player)
    if not o then log("REJECTED %s: no wardrobe for %s", tostring(command), LWS.name(player)); return end
    local i = math.floor(tonumber(args.i) or 0)
    if command == "GiftOpen" then GF.open(player, o)
    elseif command == "GiftPeek" then GF.peek(player, o, i)
    elseif command == "GiftPick" then GF.pick(player, o, i)
    else log("REJECTED unknown gift command %s from %s", tostring(command), LWS.name(player)) end
end

if Events and Events.OnInitGlobalModData and not GF.registered then
    GF.registered = true
    Events.OnInitGlobalModData.Add(function()
        local parts = {}
        for _, t in ipairs(R.TIERS) do parts[#parts + 1] = t.id .. " " .. string.format("%.2f", R.percent(t.id)) end
        local pools, kinds = R.pools(), 0
        for _, list in pairs(pools) do for _, s in ipairs(list) do kinds = kinds + #s.pieces end end
        log("gift box odds in percent: %s; %d costume pieces in it", table.concat(parts, ", "), kinds)
    end)
end

return GF
