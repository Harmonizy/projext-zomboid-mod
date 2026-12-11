--[[
    HARMONIE - LWS: Frockin -- a real Frockin Splendor CLOTHING item a player
    carries becomes the Life With Style piece made from it, in that player's
    wardrobe (owner 2026-12-05, the same rule as Tomb's Wardrobe). Server /
    SP only, every 10 s for each player: body, worn and bags (any depth). The
    colour it had (its texture choice) is kept.

    A LEFT + RIGHT pair (tube socks, arm warmers, arm guards) is ONE piece
    (LWS 1.4.0 pair pieces): a left and a right item carried together make
    one piece (the colour of the left one); a lone side -- an old save, the
    other one lost -- still makes the whole pair piece, so nothing is lost.
    Frockin's clothes boxes / suit bags are not fashion: they are left alone
    (no longer in the world, LWSF_NoDrop). A Frockin item with no piece is
    left alone too (logged once per type).

    Life With Style's world guard gives a player the "vanilla twin" of a
    fashion item that came from the world (module Base, same ClothingItem).
    For a Frockin piece that twin IS the real Frockin item, which this file
    would turn back into a piece -- a free piece out of nothing -- so the
    world guard gets no twin for our Frk_ items (twinOf -> false): such an
    item is only removed, as for a piece with no twin.
]]--

require "HARMONIELWSFrockin/LWSF_Data"
require "HARMONIELWSFrockin/LWSF_NoDrop"
-- LWS's server files load after ours (folder names sort that way)
require "HARMONIELifeWithStyle/LWS_WorldGuard"

LWSF = LWSF or {}
local log = function(fmt, ...) if LWSF.log then LWSF.log(fmt, ...) else print("[HARMONIE_LWS][Frockin] " .. tostring(fmt)) end end
local POLL_MS = 10000
local PIECE_PREFIX = "HARMONIE_LWS.Frk_"
local noPiece = {}

local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end

-- ------------------------------------------------------------ world guard: no twin
function LWSF.guardTwins()
    local G = LWS and LWS.WorldGuard
    if not (G and G.twinOf) then return false end
    if G.lwsfNoTwin then return true end
    local function ours(fullType)
        local t = tostring(fullType or "")
        return t:sub(1, #PIECE_PREFIX) == PIECE_PREFIX
    end
    -- the table too: a dying zombie's clothes are read from G.twin directly
    -- (and LWSF_NoDrop's strip runs before the world guard's handler)
    local function clear()
        if type(G.twin) ~= "table" then return 0 end
        local n, keys = 0, {}
        for k, v in pairs(G.twin) do
            if v and ours(k) then keys[#keys + 1] = k end
        end
        for _, k in ipairs(keys) do G.twin[k] = false; n = n + 1 end
        return n
    end
    local origTwinOf, origBuild = G.twinOf, G.build
    G.twinOf = function(fullType)
        if ours(fullType) then return false end
        return origTwinOf(fullType)
    end
    if origBuild then
        G.build = function(...)
            local r = origBuild(...)
            log("world guard: %d Frockin fashion items get no twin", clear())
            return r
        end
    end
    local n = clear()
    G.lwsfNoTwin = true
    log("world guard: a Frockin fashion item found in the world is only removed -- its twin would be the real Frockin item (%d cleared now)", n)
    return true
end

-- every Frockin item this player carries (container, item)
local function collect(inv, out, depth)
    if not inv or depth > 4 then return end
    local items = call(inv, "getItems")
    for i = 0, (items and items:size() or 0) - 1 do
        local it = items:get(i)
        local t = tostring(call(it, "getFullType") or "")
        if LWSF.isFrockin and LWSF.isFrockin(t) then
            out[#out + 1] = { inv = inv, item = it, type = t }
        end
        local sub = call(it, "getInventory")
        if sub then collect(sub, out, depth + 1) end
    end
end

local function texOf(item, pid)
    local tex = 0
    pcall(function()
        local v = item:getVisual()
        if v and v.getTextureChoice then tex = math.max(0, tonumber(v:getTextureChoice()) or 0) end
    end)
    if tex >= LWS.texCount(pid) then tex = 0 end
    return tex
end

local function take(player, f)
    pcall(function() if player:isEquippedClothing(f.item) then player:removeWornItem(f.item) end end)
    pcall(function() f.inv:Remove(f.item) end)
    if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, f.inv, f.item) end
end

function LWSF.convertPlayer(player)
    if not (player and LWS and LWS.Server and LWS.ownerKey) then return 0 end
    if call(player, "isDead") then return 0 end
    local found = {}
    collect(call(player, "getInventory"), found, 0)
    if #found == 0 then return 0 end
    local key = LWS.ownerKey(player)
    if not key then return 0 end

    -- group by piece: { pid = { left = {...}, right = {...} } }
    local byPiece, order = {}, {}
    for _, f in ipairs(found) do
        local pid = LWS.PIECE_BY_SRC and LWS.PIECE_BY_SRC[f.type]
        local c = pid and LWS.PIECE[pid]
        if not c then
            if not noPiece[f.type] then noPiece[f.type] = true; log("%s has %s, which has no fashion piece -- left alone", LWS.name(player), f.type) end
        else
            local g = byPiece[pid]
            if not g then g = { left = {}, right = {} }; byPiece[pid] = g; order[#order + 1] = pid end
            if c.src2 and f.type == c.src2 then g.right[#g.right + 1] = f else g.left[#g.left + 1] = f end
        end
    end
    if #order == 0 then return 0 end

    local o = LWS.Server.owner(key, true)
    local n = 0
    local gt = getGameTime and getGameTime()
    local now = gt and math.floor(gt:getWorldAgeHours()) or 0
    for _, pid in ipairs(order) do
        local g = byPiece[pid]
        local c = LWS.PIECE[pid]
        -- one piece per item; for a pair, one piece per left + right (a lone side counts as one)
        local units = {}
        if c.pair then
            local count = math.max(#g.left, #g.right)
            for i = 1, count do units[#units + 1] = { g.left[i], g.right[i] } end
        else
            for _, f in ipairs(g.left) do units[#units + 1] = { f } end
            for _, f in ipairs(g.right) do units[#units + 1] = { f } end
        end
        for _, u in ipairs(units) do
            local first = u[1] or u[2]
            local tex = texOf(first.item, pid)
            local types = {}
            for k = 1, 2 do
                if u[k] then take(player, u[k]); types[#types + 1] = u[k].type end
            end
            local uid = tostring(o.nextId)
            o.nextId = o.nextId + 1
            o.items[uid] = { p = pid, at = now, by = "Frockin Splendor item", tex = tex > 0 and tex or nil }
            n = n + 1
            log("%s: real %s (colour %d) -> wardrobe piece %s #%s%s", LWS.name(player), table.concat(types, " + "), tex + 1, pid, uid,
                (c.pair and #types == 1) and " (one side of the pair -- the whole pair piece)" or "")
            LWS.toClient(player, "Msg", { key = "IGUI_LWSF_Converted", arg = LWS.pieceName(pid), text = true })
        end
    end
    if n > 0 then
        LWS.Server.sendState(player, o)
        LWS.Server.ensure(player, "frockin convert")
    end
    return n
end

local nextAt = 0
local hmQueue, hmQi, hmQueueLogged = nil, 0, false
local function onTick()
    local t = getTimestampMs and getTimestampMs() or 0
    if hmQueue then
        hmQi = hmQi + 1
        local p = hmQueue[hmQi]
        if hmQi >= #hmQueue then hmQueue = nil end
        if p and not (p.isDead and p:isDead()) then
            local ok, err = pcall(LWSF.convertPlayer, p)
            if not ok then LWS.logOnce("lwsfconv", "Frockin", "converting Frockin items FAILED: %s", tostring(err)) end
        end
        return
    end
    if t < nextAt then return end
    nextAt = t + POLL_MS
    if not LWSF.twinsGuarded then LWSF.twinsGuarded = LWSF.guardTwins() end
    if isServer and isServer() then
        -- HARMONIE (server load, 2026-12-11, owner: "tick only when used"): the
        -- server no longer walks EVERY player's inventory in one frame (a hitch
        -- that grows with the player count) -- the players are queued and done
        -- ONE PER TICK until the queue is empty; then the timer starts again.
        local list = getOnlinePlayers and getOnlinePlayers()
        local q = {}
        for i = 0, (list and list:size() or 0) - 1 do q[#q + 1] = list:get(i) end
        if #q > 0 then hmQueue, hmQi = q, 0 end
        if not hmQueueLogged then
            hmQueueLogged = true
            LWS.log("Perf", "LWSF.convertPlayer: one player per tick (%d online now), every %d s", #q, POLL_MS / 1000)
        end
    elseif not (isClient and isClient()) then
        for i = 0, (getNumActivePlayers and getNumActivePlayers() or 1) - 1 do
            local ok, err = pcall(LWSF.convertPlayer, getSpecificPlayer(i))
            if not ok then LWS.logOnce("lwsfconv", "Frockin", "converting Frockin items FAILED: %s", tostring(err)) end
        end
    end
end

LWSF.twinsGuarded = LWSF.guardTwins()
if Events and Events.OnTick and not (isClient and isClient()) then
    Events.OnTick.Add(onTick)
    log("real Frockin Splendor clothes carried by a player become wardrobe pieces (every %d s)", POLL_MS / 1000)
end
