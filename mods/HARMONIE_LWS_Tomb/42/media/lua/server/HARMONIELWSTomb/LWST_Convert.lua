--[[
    HARMONIE - LWS: Tomb's Wardrobe -- a real Tomb's Wardrobe CLOTHING item a
    player carries becomes the Life With Style piece made from it, in that
    player's wardrobe (owner 2026-11-20, choice "c"). Server / SP only, every
    10 s for each player: body, worn and bags (any depth). The colour it had
    (its texture choice) is kept. Tomb's bags are fashion too (owner, second
    plan) but a bag converts only when it is EMPTY -- otherwise the player is
    told to empty it first (once a minute), nothing inside is ever lost. A
    Tomb item with no piece is left alone (logged once per type).
]]--

require "HARMONIELWSTomb/LWST_Data"

LWST = LWST or {}
local log = function(fmt, ...) if LWST.log then LWST.log(fmt, ...) else print("[HARMONIE_LWS][Tomb] " .. tostring(fmt)) end end
local POLL_MS = 10000
local noPiece = {}

local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end

-- every Tomb clothing item this player carries (container, item)
local function collect(inv, out, depth)
    if not inv or depth > 4 then return end
    local items = call(inv, "getItems")
    for i = 0, (items and items:size() or 0) - 1 do
        local it = items:get(i)
        local t = tostring(call(it, "getFullType") or "")
        if LWST.isTomb and LWST.isTomb(t) then
            out[#out + 1] = { inv = inv, item = it, type = t, bag = LWST.BAG and LWST.BAG[t] or false }
        end
        local sub = call(it, "getInventory")
        if sub then collect(sub, out, depth + 1) end
    end
end

function LWST.convertPlayer(player)
    if not (player and LWS and LWS.Server and LWS.ownerKey) then return 0 end
    if call(player, "isDead") then return 0 end
    local found = {}
    collect(call(player, "getInventory"), found, 0)
    if #found == 0 then return 0 end
    local key = LWS.ownerKey(player)
    if not key then return 0 end
    local o = LWS.Server.owner(key, true)
    local n = 0
    for _, f in ipairs(found) do
        -- a bag with something in it waits until it is empty
        if f.bag then
            local sub = call(f.item, "getInventory")
            local items = sub and call(sub, "getItems")
            if items and items:size() > 0 then
                local nowMs = getTimestampMs and getTimestampMs() or 0
                LWST.toldFull = LWST.toldFull or {}
                local k = LWS.name(player) .. "|" .. f.type
                if nowMs - (LWST.toldFull[k] or 0) > 60000 then
                    LWST.toldFull[k] = nowMs
                    log("%s carries %s with %d item(s) inside -- waits until it is empty", LWS.name(player), f.type, items:size())
                    LWS.toClient(player, "Msg", { key = "IGUI_LWST_EmptyBag", arg = LWS.pieceName(LWS.PIECE_BY_SRC[f.type] or ""), text = true })
                end
                f.skip = true
            end
        end
        if f.skip then
            -- nothing
        else
        local pid = LWS.PIECE_BY_SRC and LWS.PIECE_BY_SRC[f.type]
        if not pid or not LWS.PIECE[pid] then
            if not noPiece[f.type] then noPiece[f.type] = true; log("%s has %s, which has no fashion piece -- left alone", LWS.name(player), f.type) end
        else
            local tex = 0
            pcall(function()
                local v = f.item:getVisual()
                if v and v.getTextureChoice then tex = math.max(0, tonumber(v:getTextureChoice()) or 0) end
            end)
            if tex >= LWS.texCount(pid) then tex = 0 end
            pcall(function() if player:isEquippedClothing(f.item) then player:removeWornItem(f.item) end end)
            pcall(function() f.inv:Remove(f.item) end)
            if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, f.inv, f.item) end
            local uid = tostring(o.nextId)
            o.nextId = o.nextId + 1
            local gt = getGameTime and getGameTime()
            o.items[uid] = { p = pid, at = gt and math.floor(gt:getWorldAgeHours()) or 0, by = "Tomb's Wardrobe item", tex = tex > 0 and tex or nil }
            n = n + 1
            log("%s: real %s (colour %d) -> wardrobe piece %s #%s", LWS.name(player), f.type, tex + 1, pid, uid)
            LWS.toClient(player, "Msg", { key = "IGUI_LWST_Converted", arg = LWS.pieceName(pid), text = true })
        end
        end
    end
    if n > 0 then
        LWS.Server.sendState(player, o)
        LWS.Server.ensure(player, "tomb convert")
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
            local ok, err = pcall(LWST.convertPlayer, p)
            if not ok then LWS.logOnce("lwstconv", "Tomb", "converting Tomb items FAILED: %s", tostring(err)) end
        end
        return
    end
    if t < nextAt then return end
    nextAt = t + POLL_MS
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
            LWS.log("Perf", "LWST.convertPlayer: one player per tick (%d online now), every %d s", #q, POLL_MS / 1000)
        end
    elseif not (isClient and isClient()) then
        for i = 0, (getNumActivePlayers and getNumActivePlayers() or 1) - 1 do
            local ok, err = pcall(LWST.convertPlayer, getSpecificPlayer(i))
            if not ok then LWS.logOnce("lwstconv", "Tomb", "converting Tomb items FAILED: %s", tostring(err)) end
        end
    end
end

if Events and Events.OnTick and not (isClient and isClient()) then
    Events.OnTick.Add(onTick)
    log("real Tomb's Wardrobe clothes carried by a player become wardrobe pieces (every %d s)", POLL_MS / 1000)
end
