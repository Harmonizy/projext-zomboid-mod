--[[
    HARMONIE - Life With Style : the wardrobe (server; single player too)

    Global ModData "HARMONIE_LWS":
      owners[key] = {
        name   = last known player name (for the admin list),
        nextId = next piece number,
        items  = { [uid] = { p = pieceId, at = world hour, by = who gave it } },
        worn   = { [slot] = uid },
        show   = { [slot] = true }   -- draw the real clothes too (_Over twin)
      }
    The pieces are entries, not items: nothing to drop, steal or lose.

    Worn pieces are made real only to be drawn (LWS.ensure): for every worn
    slot one weightless item "<module>.<piece>[_Over]" in the player's
    inventory, worn by the client. Anything of our module in a player's
    inventory that the wardrobe does not say should be there is deleted --
    a piece someone took off a corpse, a stale twin, a duplicate. On death
    the worn items are deleted before the body is made; the new character
    is dressed again when its client says hello.

    Commands (client -> server, module LWS.NET):
      Hello                      state + dress the character
      Wear { slot, uid }         TakeOff { slot }        Show { slot, on }
      Admin: AdminList, AdminView { owner }, AdminGrant { owner, piece },
             AdminRevoke { owner, uid }, AdminClear { owner } (1.5.2: every piece),
             AdminGrantAll { owner } (1.5.2: every catalog piece they lack)
    Replies: State, Dress { types }, Msg { key }, AdminData.
]]--

require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Vending"

LWS.Server = LWS.Server or {}
local S = LWS.Server
local log = function(...) LWS.log("Server", ...) end
S.TRY_MS = 10 * 60 * 1000   -- 1.5.0: an admin's try-on lasts 10 real minutes
S.GRANT_MAX = 200           -- pieces in one AdminGrant / AdminTry

-- ------------------------------------------------------------- data
function S.db()
    local d = ModData.getOrCreate("HARMONIE_LWS")
    d.owners = d.owners or {}
    d.version = d.version or LWS.VERSION
    return d
end

function S.owner(key, create)
    if not key then return nil end
    local db = S.db()
    local o = db.owners[key]
    if not o and create then
        o = { nextId = 1, items = {}, worn = {}, show = {} }
        db.owners[key] = o
        log("new wardrobe for %s", tostring(key))
    end
    if o then
        o.items = o.items or {}; o.worn = o.worn or {}; o.show = o.show or {}; o.nextId = o.nextId or 1
    end
    return o
end

local function hour()
    local gt = getGameTime and getGameTime()
    return gt and math.floor(gt:getWorldAgeHours()) or 0
end

-- the worn slots must point at pieces the owner still has, for that slot
local function clean(o)
    for slot, uid in pairs(o.worn) do
        local e = o.items[uid]
        if not e or not LWS.PIECE[e.p] or LWS.PIECE[e.p].slot ~= slot then o.worn[slot] = nil end
    end
end

-- what the client shows
function S.stateOf(o)
    local items = {}
    for uid, e in pairs(o and o.items or {}) do
        if LWS.PIECE[e.p] then items[#items + 1] = { uid = uid, p = e.p, at = e.at, tex = e.tex } end
    end
    table.sort(items, function(a, b) return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0) end)
    local worn, show = {}, {}
    for k, v in pairs(o and o.worn or {}) do worn[k] = v end
    for k, v in pairs(o and o.show or {}) do show[k] = v and true or nil end
    -- 1.5.0: an admin's try-on (Index tab), with real seconds left
    local try, now = {}, getTimestampMs and getTimestampMs() or 0
    for slot, tr in pairs(o and o.try or {}) do
        try[slot] = { p = tr.p, tex = tr.tex, left = math.max(0, math.floor(((tr.untilMs or 0) - now) / 1000)) }
    end
    return { items = items, worn = worn, show = show, try = try }
end

function S.sendState(player, o)
    LWS.toClient(player, "State", S.stateOf(o))
end

-- ------------------------------------------------------------- the worn items
local function removeItem(player, inv, item)
    pcall(function() player:removeWornItem(item) end)
    pcall(function() inv:Remove(item) end)
    if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, inv, item) end
end

-- make the inventory match the wardrobe: one item per worn slot, nothing else of ours
function S.ensure(player, why)
    if not player or (player.isDead and player:isDead()) then return end
    local key = LWS.ownerKey(player)
    local o = S.owner(key, false)
    local want, wantTex = {}, {}
    if o then
        clean(o)
        for slot, uid in pairs(o.worn) do
            local e = o.items[uid]
            -- the pet slot makes no item (LWS_Pets.lua makes the animal)
            if e and not (LWS.SLOT[slot] and LWS.SLOT[slot].body == false) then
                local t = LWS.carrierType(e.p, o.show[slot] == true)
                want[t] = slot
                -- 1.1.0: the colour picked (only pieces with several)
                if LWS.texCount(e.p) > 1 then wantTex[t] = math.max(0, math.min(LWS.texCount(e.p) - 1, tonumber(e.tex) or 0)) end
                -- 1.4.0: a pair piece wears its other item too, in the same colour
                local pt = LWS.pairType(e.p, o.show[slot] == true)
                if pt then
                    want[pt] = slot
                    wantTex[pt] = wantTex[t]
                end
            end
        end
    end
    -- 1.5.0: an admin trying a piece on (Index tab) -- worn in place of
    -- that slot's own piece until it is taken off, runs out (S.TRY_MS), the
    -- player dies or is no longer an admin. Not in o.items: nobody owns it.
    if o and o.try then
        local now = getTimestampMs and getTimestampMs() or 0
        local isAdm = LWS.isAdmin(player)
        local gone = {}
        for slot, tr in pairs(o.try) do
            local c = LWS.PIECE[tostring(tr.p)]
            if not isAdm or not c or c.slot ~= slot or (tr.untilMs or 0) < now or (LWS.SLOT[slot] and LWS.SLOT[slot].body == false) then
                gone[#gone + 1] = slot
            else
                for t, sl in pairs(want) do
                    if sl == slot then want[t] = nil; wantTex[t] = nil end
                end
                local t = LWS.carrierType(tr.p, o.show[slot] == true)
                want[t] = slot
                if LWS.texCount(tr.p) > 1 then wantTex[t] = math.max(0, math.min(LWS.texCount(tr.p) - 1, tonumber(tr.tex) or 0)) end
                local pt = LWS.pairType(tr.p, o.show[slot] == true)
                if pt then want[pt] = slot; wantTex[pt] = wantTex[t] end
            end
        end
        for _, slot in ipairs(gone) do
            log("%s: try-on of %s in %s ended (%s)", LWS.name(player), tostring(o.try[slot].p), slot,
                not isAdm and "not an admin" or ((o.try[slot].untilMs or 0) < now and "time up" or "not a piece of that slot"))
            o.try[slot] = nil
        end
        if #gone > 0 then S.sendState(player, o) end
    end
    local inv = player:getInventory()
    if not inv then return end
    local have, removed = {}, 0
    local items = inv:getItems()
    local list = {}
    for i = 0, items:size() - 1 do list[#list + 1] = items:get(i) end
    for _, item in ipairs(list) do
        if LWS.isFashion(item) then
            local t = LWS.typeOf(item)
            local mine = item:getModData().LWS_owner
            local texOk = wantTex[t] == nil or tonumber(item:getModData().LWS_tex) == wantTex[t]
            if want[t] and not have[t] and (mine == nil or mine == key) and texOk then
                have[t] = item
            else
                removeItem(player, inv, item)
                removed = removed + 1
                log("%s: removed %s (%s)", LWS.name(player), t, (want[t] and not texOk) and "colour changed" or (mine ~= key and "not theirs" or "not worn in the wardrobe"))
                -- no owner mark = it came from the world (a zombie's clothes,
                -- LWS_WorldGuard.lua): the player gets the real vanilla item
                local tw = mine == nil and not want[t] and LWS.WorldGuard and LWS.WorldGuard.twinOf(t)
                if tw then
                    local real = inv:AddItem(tw)
                    if real and isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, real) end
                    log("%s: %s came from the world -- given the vanilla %s instead", LWS.name(player), t, tostring(real and tw or "(could not make)"))
                end
            end
        elseif LWS.isGachaItem(item) then
            -- a gacha item lives in the wardrobe record only (debug spawn, old save)
            removeItem(player, inv, item)
            removed = removed + 1
            log("%s: removed %s (gacha items are not inventory items)", LWS.name(player), LWS.typeOf(item))
        end
    end
    -- an item of another mod worn in one of OUR slots (its script says
    -- BodyLocation = lws:...) comes off -- it stays in the inventory, it is theirs
    pcall(function()
        local worn = player:getWornItems()
        local off = {}
        for i = 0, worn:size() - 1 do
            local it = worn:get(i):getItem()
            local loc = it and tostring(it:getBodyLocation() or "")
            if it and loc:sub(1, 4) == "lws:" and not LWS.isFashion(it) then off[#off + 1] = it end
        end
        for _, it in ipairs(off) do
            player:removeWornItem(it)
            log("%s: %s (another mod's item) taken off a fashion slot -- only Life With Style pieces go there", LWS.name(player), LWS.typeOf(it))
        end
    end)
    local wearList, added = {}, 0
    for t, _ in pairs(want) do
        local item = have[t]
        if not item then
            if LWS.LookCheck and LWS.LookCheck.ready then pcall(LWS.LookCheck.ready, t) end
            item = inv:AddItem(t)
            if item then
                item:getModData().LWS_owner = key
                if wantTex[t] then item:getModData().LWS_tex = wantTex[t]; LWS.applyTex(item, "made") end
                if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, item) end
                added = added + 1
            else
                log("%s: could not make %s (no such item?)", LWS.name(player), t)
            end
        end
        if item then wearList[#wearList + 1] = t; LWS.plainClothes(item, why) end
    end
    if added > 0 or removed > 0 or why ~= "sweep" then
        log("%s: dressed (%s): %d worn, %d made, %d removed", LWS.name(player), tostring(why), #wearList, added, removed)
    end
    -- the sweep only speaks when it changed something (no packet every 10 s)
    if (#wearList > 0 or removed > 0) and (why ~= "sweep" or added > 0 or removed > 0) then
        if (isServer and isServer()) then
            LWS.toClient(player, "Dress", { types = wearList })
        else
            S.wearHere(player, wearList)
        end
    end
    -- the pet out = the pet slot
    if LWS.Pets and LWS.Pets.sync then
        local ok, err = pcall(LWS.Pets.sync, player, why)
        if not ok then LWS.logOnce("petsync", "Server", "pet sync FAILED: %s", tostring(err)) end
    end
end

-- single player: wear them now (multiplayer: the client does it, LWS_Client)
function S.wearHere(player, types)
    local inv = player:getInventory()
    for _, t in ipairs(types or {}) do
        local item = inv:FindAndReturn(t)
        if item then LWS.plainClothes(item, "wear SP") end
        if item and not player:isEquippedClothing(item) then
            pcall(function() player:setWornItem(item:getBodyLocation(), item) end)
        end
    end
    pcall(function() player:resetModelNextFrame() end)
end

-- ------------------------------------------------------------- commands
local onlineByKey

local function admin(player, command)
    if LWS.isAdmin(player) then return true end
    log("REJECTED %s from %s: not an admin", tostring(command), LWS.name(player))
    LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_NotAdmin" })
    return false
end

local function adminData(viewKey)
    local db = S.db()
    local owners, seen = {}, {}
    local online = getOnlinePlayers and getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do
        local p = online:get(i)
        local k = LWS.ownerKey(p)
        if k and not seen[k] then
            seen[k] = true
            local o = db.owners[k]
            owners[#owners + 1] = { key = k, name = LWS.name(p), online = true, count = o and S.count(o) or 0 }
        end
    end
    if not (isServer and isServer()) then
        local p = getPlayer and getPlayer()
        local k = p and LWS.ownerKey(p)
        if k and not seen[k] then
            seen[k] = true
            local o = db.owners[k]
            owners[#owners + 1] = { key = k, name = LWS.name(p), online = true, count = o and S.count(o) or 0 }
        end
    end
    for k, o in pairs(db.owners) do
        if not seen[k] then owners[#owners + 1] = { key = k, name = o.name or k, online = false, count = S.count(o) } end
    end
    table.sort(owners, function(a, b)
        if a.online ~= b.online then return a.online end
        return tostring(a.name) < tostring(b.name)
    end)
    local view = viewKey and S.owner(viewKey, false)
    return { owners = owners, view = viewKey, state = view and S.stateOf(view) or nil }
end

function S.count(o)
    local n = 0
    for _, e in pairs(o.items or {}) do if LWS.PIECE[e.p] then n = n + 1 end end
    return n
end

function S.onlineByKey(key)
    local online = getOnlinePlayers and getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do
        local p = online:get(i)
        if LWS.ownerKey(p) == key then return p end
    end
    if not (isServer and isServer()) then
        local p = getPlayer and getPlayer()
        if p and LWS.ownerKey(p) == key then return p end
    end
    return nil
end
onlineByKey = S.onlineByKey

function S.handle(player, command, args)
    if not player then return end
    args = type(args) == "table" and args or {}
    -- 1.6.0: player vending machines (shared/HARMONIELifeWithStyle/LWS_Vending.lua)
    if LWSV and LWSV.handle and tostring(command):sub(1, 1) == "v" and LWSV.HANDLERS[command] then
        LWSV.handle(player, command, args)
        return
    end
    local key = LWS.ownerKey(player)
    if not key then log("REJECTED %s: no owner key for %s", tostring(command), LWS.name(player)); return end

    if command == "Hello" then
        local o = S.owner(key, true)
        o.name = LWS.name(player)
        S.sendState(player, o)
        S.ensure(player, "hello")
        if LWS.Gacha and LWS.Gacha.handle then LWS.Gacha.handle(player, "GachaHello", {}) end
    elseif command == "Wear" then
        local o = S.owner(key, true)
        local slot, uid = tostring(args.slot or ""), tostring(args.uid or "")
        local e = o.items[uid]
        if not LWS.SLOT[slot] or not e or not LWS.PIECE[e.p] or LWS.PIECE[e.p].slot ~= slot then
            log("REJECTED Wear from %s: slot %s, piece %s", LWS.name(player), slot, uid)
            S.sendState(player, o)
            return
        end
        o.worn[slot] = uid
        log("%s wears %s in %s", LWS.name(player), tostring(e.p), slot)
        S.sendState(player, o)
        S.ensure(player, "wear")
    elseif command == "SetTex" then
        -- 1.1.0: the colour of a piece with several (0-based texture choice)
        local o = S.owner(key, true)
        local uid = tostring(args.uid or "")
        local e = o.items[uid]
        local n = e and LWS.texCount(e.p) or 1
        local tex = math.floor(tonumber(args.tex) or -1)
        if not e or n < 2 or tex < 0 or tex >= n then
            log("REJECTED SetTex from %s: piece #%s colour %s", LWS.name(player), uid, tostring(args.tex))
            S.sendState(player, o)
            return
        end
        e.tex = tex
        log("%s: %s (#%s) colour %d of %d", LWS.name(player), tostring(e.p), uid, tex + 1, n)
        S.sendState(player, o)
        S.ensure(player, "colour")
    elseif command == "TakeOff" then
        local o = S.owner(key, true)
        local slot = tostring(args.slot or "")
        if o.worn[slot] then log("%s takes off %s", LWS.name(player), slot) end
        o.worn[slot] = nil
        S.sendState(player, o)
        S.ensure(player, "take off")
    elseif command == "Show" then
        local o = S.owner(key, true)
        local slot = tostring(args.slot or "")
        if not LWS.SLOT[slot] or LWS.SLOT[slot].body == false then return end
        o.show[slot] = args.on == true or nil
        log("%s: %s -> %s real clothes", LWS.name(player), slot, o.show[slot] and "show" or "hide")
        S.sendState(player, o)
        S.ensure(player, "show")
    elseif command == "AdminList" then
        if not admin(player, command) then return end
        LWS.toClient(player, "AdminData", adminData(args.owner and tostring(args.owner) or nil))
    elseif command == "AdminGrant" then
        if not admin(player, command) then return end
        local ownerKey = tostring(args.owner or "")
        -- 1.5.0 (Index tab): several pieces at once, each with a colour
        -- (0-based tex); the old single { piece } still works
        local list = type(args.pieces) == "table" and args.pieces or { { p = args.piece, tex = args.tex } }
        if ownerKey == "" then log("REJECTED AdminGrant from %s: no owner", LWS.name(player)); return end
        local o = S.owner(ownerKey, true)
        local given, last, n = 0, nil, 0
        for _, g in ipairs(list) do
            n = n + 1
            if n > S.GRANT_MAX then log("AdminGrant from %s: more than %d pieces -- the rest skipped", LWS.name(player), S.GRANT_MAX); break end
            local piece = tostring(type(g) == "table" and g.p or g or "")
            -- owner, 2026-10-20: "ไม่สามารถใส่ไอเท็มจากม็อดอื่นเข้ามาในตู้เสื้อผ้าเราได้" --
            -- only a piece of this mod's own catalog can go in (LWS.isOurPiece)
            if not LWS.isOurPiece(piece) then
                log("REJECTED AdminGrant: owner %s, piece %s (not a Life With Style piece)", ownerKey, piece)
            else
                local tex = math.floor(tonumber(type(g) == "table" and g.tex or 0) or 0)
                if tex < 0 or tex >= LWS.texCount(piece) then tex = 0 end
                local uid = tostring(o.nextId)
                o.nextId = o.nextId + 1
                o.items[uid] = { p = piece, at = hour(), by = LWS.name(player), tex = tex > 0 and tex or nil }
                given, last = given + 1, piece
                log("%s GAVE %s (colour %d) to %s (piece #%s)", LWS.name(player), piece, tex + 1, ownerKey, uid)
            end
        end
        -- 1.5.2 (owner 2026-12-05: "no words over the head when giving -- far
        -- too many"): the wardrobe updates, no "You got ..." line any more
        local target = onlineByKey(ownerKey)
        if target and given > 0 then S.sendState(target, o) end
        if given > 1 then log("%s GAVE %d pieces to %s (last %s)", LWS.name(player), given, ownerKey, tostring(last)) end
        LWS.toClient(player, "AdminData", adminData(ownerKey))
    elseif command == "AdminTry" then
        -- 1.5.0 (Index tab): an admin tries pieces on themselves (one per slot,
        -- the later one wins), S.TRY_MS long; nothing goes in the wardrobe
        if not admin(player, command) then return end
        local o = S.owner(key, true)
        o.try = o.try or {}
        local now = getTimestampMs and getTimestampMs() or 0
        local n, put = 0, 0
        for _, g in ipairs(type(args.pieces) == "table" and args.pieces or {}) do
            n = n + 1
            if n > S.GRANT_MAX then break end
            local piece = tostring(type(g) == "table" and g.p or "")
            local c = LWS.PIECE[piece]
            if not c or c.pet or not LWS.isOurPiece(piece) or not LWS.SLOT[c.slot] or LWS.SLOT[c.slot].body == false then
                log("REJECTED AdminTry from %s: %s (not a fashion piece for the body)", LWS.name(player), piece)
            else
                local tex = math.floor(tonumber(g.tex) or 0)
                if tex < 0 or tex >= LWS.texCount(piece) then tex = 0 end
                o.try[c.slot] = { p = piece, tex = tex, untilMs = now + S.TRY_MS }
                put = put + 1
                log("%s TRIES ON %s (colour %d) in %s for %d s", LWS.name(player), piece, tex + 1, c.slot, S.TRY_MS / 1000)
            end
        end
        S.sendState(player, o)
        S.ensure(player, "try on")
        if put > 0 then LWS.toClient(player, "Msg", { key = "IGUI_LWS_Msg_TryOn", arg = tostring(put), text = true }) end
    elseif command == "AdminTryClear" then
        local o = S.owner(key, false)
        local n = 0
        if o and o.try then
            for _ in pairs(o.try) do n = n + 1 end
            o.try = nil
        end
        log("%s took off %d tried-on piece(s)", LWS.name(player), n)
        if o then S.sendState(player, o) end
        S.ensure(player, "try off")
    elseif command == "AdminRevoke" then
        if not admin(player, command) then return end
        local ownerKey, uid = tostring(args.owner or ""), tostring(args.uid or "")
        local o = S.owner(ownerKey, false)
        if not o or not o.items[uid] then log("REJECTED AdminRevoke: owner %s, piece #%s", ownerKey, uid); return end
        log("%s TOOK %s (piece #%s) from %s", LWS.name(player), tostring(o.items[uid].p), uid, ownerKey)
        o.items[uid] = nil
        clean(o)
        local target = onlineByKey(ownerKey)
        if target then S.sendState(target, o); S.ensure(target, "revoked") end
        LWS.toClient(player, "AdminData", adminData(ownerKey))
    elseif command == "AdminGrantAll" then
        -- 1.5.2 (owner 2026-12-05: "the debug give should give what I do not
        -- have, ALL of it, also pieces added later -- now it seems to miss
        -- some"): the client used to send one AdminGrant per catalog piece
        -- (~700 commands, each answered with the whole wardrobe + the admin
        -- list). Now ONE command; the SERVER walks its own LWS.CATALOG (add-ons
        -- included, whatever is added later) and gives one of each piece the
        -- owner has in no colour. Skipped (counted in the log): not ours (no
        -- item script) and horse pets while Horse Mod is off.
        if not admin(player, command) then return end
        local ownerKey = tostring(args.owner or "")
        if ownerKey == "" then log("REJECTED AdminGrantAll from %s: no owner", LWS.name(player)); return end
        local o = S.owner(ownerKey, true)
        local have = {}
        for _, e in pairs(o.items) do if type(e) == "table" and e.p then have[tostring(e.p)] = true end end
        local given, had, notOurs, unavailable = 0, 0, 0, 0
        for _, c in ipairs(LWS.CATALOG) do
            local id = tostring(c.id)
            if have[id] then had = had + 1
            elseif not LWS.isOurPiece(id) then notOurs = notOurs + 1; log("AdminGrantAll: %s skipped (no item script)", id)
            elseif LWS.pieceAvailable and not LWS.pieceAvailable(id) then unavailable = unavailable + 1
            else
                local uid = tostring(o.nextId)
                o.nextId = o.nextId + 1
                o.items[uid] = { p = id, at = hour(), by = LWS.name(player) }
                have[id] = true
                given = given + 1
            end
        end
        log("%s GAVE every missing piece to %s: %d given, %d already had, %d not ours, %d not available (Horse Mod off) -- catalog %d",
            LWS.name(player), ownerKey, given, had, notOurs, unavailable, #LWS.CATALOG)
        local target = onlineByKey(ownerKey)
        if target and given > 0 then S.sendState(target, o) end
        LWS.toClient(player, "AdminData", adminData(ownerKey))
    elseif command == "AdminClear" then
        -- 1.5.2 (owner 2026-12-05: "a debug to remove every fashion piece I
        -- have -- 1000+ from giving to test"): the whole wardrobe of one
        -- owner (pets are pieces too); gacha counts are not touched
        if not admin(player, command) then return end
        local ownerKey = tostring(args.owner or "")
        local o = S.owner(ownerKey, false)
        if not o then log("REJECTED AdminClear from %s: owner %s has no wardrobe", LWS.name(player), ownerKey); return end
        local n = 0
        for _ in pairs(o.items) do n = n + 1 end
        o.items, o.worn, o.try = {}, {}, nil
        log("%s REMOVED every fashion piece of %s (%d pieces)", LWS.name(player), ownerKey, n)
        local target = onlineByKey(ownerKey)
        if target then S.sendState(target, o); S.ensure(target, "cleared") end
        LWS.toClient(player, "AdminData", adminData(ownerKey))
    elseif (tostring(command):sub(1, 5) == "Gacha" or tostring(command):sub(1, 10) == "AdminGacha") and LWS.Gacha and LWS.Gacha.handle then
        LWS.Gacha.handle(player, command, args)
    elseif (tostring(command):sub(1, 4) == "Gift" or tostring(command):sub(1, 9) == "AdminGift") and LWS.Gift and LWS.Gift.handle then
        LWS.Gift.handle(player, command, args)
    elseif tostring(command):sub(1, 3) == "Pet" and LWS.Pets and LWS.Pets.handle then
        LWS.Pets.handle(player, command, args)
    elseif tostring(command):sub(1, 5) == "Trade" and LWS.Trade and LWS.Trade.handle then
        LWS.Trade.handle(player, command, args)
    else
        log("REJECTED unknown command %s from %s", tostring(command), LWS.name(player))
    end
end

-- ------------------------------------------------------------- events
local function onClientCommand(module, command, player, args)
    if module ~= LWS.NET then return end
    local ok, err = pcall(S.handle, player, command, args)
    if not ok then log("command %s from %s FAILED: %s", tostring(command), LWS.name(player), tostring(err)) end
end

-- on death: no piece goes into the body (the wardrobe keeps them all)
local function onDeath(player)
    if not player or (isClient and isClient()) then return end
    local ok, err = pcall(function()
        local inv = player:getInventory()
        local items = inv:getItems()
        local list, n = {}, 0
        for i = 0, items:size() - 1 do list[#list + 1] = items:get(i) end
        for _, item in ipairs(list) do
            if LWS.isFashion(item) or LWS.isGachaItem(item) then removeItem(player, inv, item); n = n + 1 end
        end
        if n > 0 then log("%s died: %d worn fashion items removed (the wardrobe keeps them)", LWS.name(player), n) end
        local key = LWS.ownerKey(player)
        local o = key and S.owner(key, false)
        if o and o.try then o.try = nil; log("%s died: try-on ended", LWS.name(player)) end
    end)
    if not ok then log("death clean-up FAILED: %s", tostring(err)) end
end

-- every 10 s: the sweep (a piece taken off a corpse, a stale twin)
S.SWEEP_MS = 10000
local nextSweep = 0
local hmQueue, hmQi, hmQueueLogged = nil, 0, false
local function onTick()
    local now = getTimestampMs and getTimestampMs() or 0
    if hmQueue then
        hmQi = hmQi + 1
        local p = hmQueue[hmQi]
        if hmQi >= #hmQueue then hmQueue = nil end
        if p and not (p.isDead and p:isDead()) then
            local ok, err = pcall(S.ensure, p, "sweep")
            if not ok then LWS.logOnce("sweeperr", "Server", "sweep FAILED: %s", tostring(err)) end
        end
        return
    end
    if now < nextSweep then return end
    nextSweep = now + S.SWEEP_MS
    if isServer and isServer() then
        -- HARMONIE (server load, 2026-12-11, owner: "tick only when used"): the
        -- server no longer walks EVERY player's inventory in one frame (a hitch
        -- that grows with the player count) -- the players are queued and done
        -- ONE PER TICK until the queue is empty; then the timer starts again.
        local online = getOnlinePlayers and getOnlinePlayers()
        local q = {}
        for i = 0, (online and online:size() or 0) - 1 do q[#q + 1] = online:get(i) end
        if #q > 0 then hmQueue, hmQi = q, 0 end
        if not hmQueueLogged then
            hmQueueLogged = true
            LWS.log("Perf", "S.ensure: one player per tick (%d online now), every %d s", #q, S.SWEEP_MS / 1000)
        end
    elseif not (isClient and isClient()) then
        local p = getPlayer and getPlayer()
        if p then
            local ok, err = pcall(S.ensure, p, "sweep")
            if not ok then LWS.logOnce("sweeperr", "Server", "sweep FAILED: %s", tostring(err)) end
        end
    end
end

if Events and not S.registered then
    S.registered = true
    if Events.OnClientCommand then Events.OnClientCommand.Add(onClientCommand) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(onDeath) end
    if Events.OnTick then Events.OnTick.Add(onTick) end
    if Events.OnInitGlobalModData then
        Events.OnInitGlobalModData.Add(function()
            local db = S.db()
            local n, pruned = 0, 0
            for _, o in pairs(db.owners) do
                n = n + 1
                -- anything that is not a piece of our catalog leaves the wardrobe (the
                -- catalog only: an item script lookup that fails at load must never
                -- empty a wardrobe)
                for uid, e in pairs(o.items or {}) do
                    if type(e) ~= "table" or not LWS.PIECE[tostring(e.p)] then o.items[uid] = nil; pruned = pruned + 1 end
                end
                clean(o)
            end
            log("wardrobes loaded: %d owners, %d pieces in the catalog, %d foreign entries removed", n, #LWS.CATALOG, pruned)
        end)
    end
end

return S
