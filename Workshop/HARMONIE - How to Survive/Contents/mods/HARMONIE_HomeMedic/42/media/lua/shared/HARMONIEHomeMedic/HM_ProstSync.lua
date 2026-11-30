--[[
    HARMONIE - How to Survive: keep TOC's "prosthesis worn" flag true to the
    worn items (HTS 1.3.9).

    Owner 2026-11-30 (MP, screenshot): the amputation tab said "prosthesis:
    worn", the arm was gone from the character, and the prosthesis could be
    neither taken off nor put on. TOC keeps the flag in its own data
    (tocData.prostheses[Top_L / Top_R].isProstEquipped), set by the wear /
    take-off actions on the client and relayed to the server. When the item
    and the flag part ways (a wear the server did not take, an item lost or
    dropped while worn, a disconnect in the middle), nothing put the flag
    back: the stump menu then looked for a worn prosthesis to take off,
    found none, and also offered no "fit" because the flag said one was on.

      * Authority side (SP here, MP the server, whose worn items are the
        real ones): every PS.EVERY_MS each player's two arm groups are
        compared with the prosthesis items actually worn on that side. A
        mismatch seen on two checks in a row (so a wear / take-off in the
        middle of its tick is never caught) is fixed: the flag follows the
        worn items, dc:apply sends it to the player's game. Logged.
      * MP client: its own view differs from the flag -> "ask" the server
        (once per side a minute); both sides log what they see. When the worn
        lists differ the server's copy wins (HTS 1.3.10): sendClothing with
        its prosthesis, or nil to take one worn only on the client off.
      * The stump menu (HARMONIE_TOCBridge) no longer trusts the flag alone:
        flag on but nothing worn on that side -> it offers the fit options
        (PS.wornOn).
]]--

HM_ProstSync = HM_ProstSync or {}
local PS = HM_ProstSync

PS.EVERY_MS = 5000
local SIDES = { "L", "R" }

local function log(fmt, ...) if HMLog then HMLog("ProstSync", fmt, ...) end end
local function logOnce(key, fmt, ...) if HMLogOnce then HMLogOnce("ProstSync:" .. key, "ProstSync", fmt, ...) end end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and tostring(n) or "?"
end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end

local function mods()
    local okD, DC = pcall(require, "TOC/Controllers/DataController")
    local okP, Prost = pcall(require, "TOC/Handlers/ProsthesisHandler")
    if not okD or type(DC) ~= "table" or not okP or type(Prost) ~= "table" then return nil end
    return DC, Prost
end

local function sideOf(fullType)
    return tostring(fullType):match("_([LR])$") or (tostring(fullType):find("_L", 1, true) and "L" or "R")
end

-- the prosthesis item worn on that side (or nil)
function PS.wornOn(player, side)
    local _, Prost = mods()
    if not Prost or not player or not player.getWornItems then return nil end
    local worn = player:getWornItems()
    for i = 0, (worn and worn:size() or 0) - 1 do
        local w = worn:get(i)
        local it = w and w.getItem and w:getItem()
        if it and Prost.CheckIfProst(it) and sideOf(it:getFullType()) == side then return it end
    end
    return nil
end

local function anyCut(dc, side)
    for _, part in ipairs({ "Hand", "ForeArm", "UpperArm" }) do
        local ok, cut = pcall(function() return dc:getIsCut(part .. "_" .. side) end)
        if ok and cut then return true end
    end
    return false
end

local seen = {}   -- username|side -> the mismatch seen last check
PS.fixed = 0

-- compare and (on the second sighting) fix one player. -> number fixed
function PS.check(player)
    local DC = mods()
    if not DC or not player then return 0 end
    local who = nameOf(player)
    local dc = DC.GetInstance(who)
    local data = dc and dc.tocData
    if not data or not data.prostheses then return 0 end
    local changed = 0
    for _, side in ipairs(SIDES) do
        local group = "Top_" .. side
        local rec = data.prostheses[group]
        if rec then
            local flag = rec.isProstEquipped == true
            local item = PS.wornOn(player, side)
            local want = item ~= nil and anyCut(dc, side)
            local key = who .. "|" .. side
            if flag ~= want then
                if seen[key] == want then
                    rec.isProstEquipped = want
                    seen[key] = nil
                    changed = changed + 1
                    PS.fixed = PS.fixed + 1
                    if want then
                        log("%s: a prosthesis is worn on the %s arm (%s id %s) but TOC said none -- flag set to worn", who, side,
                            HMLogType and HMLogType(item) or "?", tostring(item:getID()))
                    else
                        log("%s: TOC said a prosthesis is worn on the %s arm but none is -- flag set to NOT worn (it can be fitted again)", who, side)
                    end
                else
                    seen[key] = want   -- fixed next check if it is still so
                end
            else
                seen[key] = nil
            end
        end
    end
    if changed > 0 then
        local ok, err = pcall(function() dc:apply(player) end)
        if not ok then log("%s: apply after the prosthesis fix FAILED: %s", who, tostring(err)) end
    end
    return changed
end

local function players()
    local list = {}
    if isServer and isServer() then
        local online = getOnlinePlayers and getOnlinePlayers()
        for i = 0, (online and online:size() or 0) - 1 do list[#list + 1] = online:get(i) end
    elseif getSpecificPlayer then
        for i = 0, 3 do
            local p = getSpecificPlayer(i)
            if p then list[#list + 1] = p end
        end
    end
    return list
end

local last = 0
function PS.tick()
    if isClient and isClient() then return end   -- the server's worn items are the real ones
    local now = nowMs()
    if now - last < PS.EVERY_MS then return end
    last = now
    for _, p in ipairs(players()) do
        local ok, err = pcall(PS.check, p)
        if not ok then logOnce("fail", "prosthesis check FAILED: %s", tostring(err)) end
    end
end

-- MP client: the player's own game sees something else than its flag ->
-- ask the server what IT sees (both sides log it; the server's check above
-- fixes the flag). Once per side per minute at most.
PS.MODULE = "HARMONIE_HM_Prost"
local asked = {}
local clientLast = 0
function PS.clientTick()
    if not (isClient and isClient()) then return end
    local now = nowMs()
    if now - clientLast < PS.EVERY_MS then return end
    clientLast = now
    local p = getPlayer and getPlayer()
    local DC = mods()
    local dc = DC and p and DC.GetInstance(nameOf(p))
    local data = dc and dc.tocData
    if not data or not data.prostheses then return end
    for _, side in ipairs(SIDES) do
        local rec = data.prostheses["Top_" .. side]
        local flag = rec and rec.isProstEquipped == true
        local item = PS.wornOn(p, side)
        if rec and flag ~= (item ~= nil) and anyCut(dc, side) then
            if now - (asked[side] or -1e12) > 60000 then
                asked[side] = now
                log("%s (this game): the %s arm %s, but TOC says %s -- asking the server", nameOf(p), side,
                    item and ("wears " .. (HMLogType and HMLogType(item) or "?")) or "wears no prosthesis", flag and "worn" or "not worn")
                sendClientCommand(p, PS.MODULE, "ask", { side = side, flag = flag, item = item and item:getFullType() or nil })
            end
        else
            asked[side] = nil
        end
    end
end

if Events and Events.OnClientCommand then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= PS.MODULE or command ~= "ask" or not player or type(args) ~= "table" then return end
        local side = args.side == "L" and "L" or "R"
        local item = PS.wornOn(player, side)
        local DC = mods()
        local dc = DC and DC.GetInstance(nameOf(player))
        local rec = dc and dc.tocData and dc.tocData.prostheses and dc.tocData.prostheses["Top_" .. side]
        log("%s asked about the %s arm: their game sees %s (flag %s); the server sees %s (flag %s)%s", nameOf(player), side,
            tostring(args.item or "none"), tostring(args.flag), item and (HMLogType and HMLogType(item) or "?") or "none",
            tostring(rec and rec.isProstEquipped),
            ((args.item ~= nil) ~= (item ~= nil)) and " -- WORN ITEMS DIFFER between the server and their game" or "")
        -- HTS 1.3.10: the worn lists differ -> the server's copy wins and is
        -- sent to the clients (the same sendClothing LWS uses for its armour
        -- layer): a prosthesis worn here is shown there; one worn only there
        -- is taken off there.
        if (args.item ~= nil) ~= (item ~= nil) and sendClothing then
            local loc, what
            if item then
                loc, what = item:getBodyLocation(), item
            elseif type(args.item) == "string" and instanceItem then
                local okI, tmp = pcall(instanceItem, args.item)
                loc = okI and tmp and tmp.getBodyLocation and tmp:getBodyLocation() or nil
            end
            if loc then
                local okC = pcall(sendClothing, player, loc, what)
                if syncVisuals then pcall(syncVisuals, player) end
                log("%s: sent the server's %s arm to the clients (%s)%s", nameOf(player), side,
                    item and ("prosthesis worn: " .. (HMLogType and HMLogType(item) or "?")) or "no prosthesis", okC and "" or " -- sendClothing FAILED")
            end
        end
        if sendServerCommand then
            sendServerCommand(player, PS.MODULE, "seen", { side = side, item = item and item:getFullType() or nil,
                flag = rec and rec.isProstEquipped == true })
        end
    end)
end
if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= PS.MODULE or command ~= "seen" or type(args) ~= "table" then return end
        log("the server sees on the %s arm: %s (flag %s)", tostring(args.side), tostring(args.item or "no prosthesis"), tostring(args.flag))
    end)
end

if Events and Events.OnTick then Events.OnTick.Add(PS.tick); Events.OnTick.Add(PS.clientTick) end
log("prosthesis flag check ready (%s)", (isClient and isClient()) and "MP client: the server checks" or "checked here every 5 s")

return PS
