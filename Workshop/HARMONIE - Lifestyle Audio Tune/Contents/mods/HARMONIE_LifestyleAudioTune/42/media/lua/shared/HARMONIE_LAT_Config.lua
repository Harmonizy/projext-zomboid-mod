--[[
    LAT 1.1.0: server-wide settings an admin changes in the LAT window.
    Global ModData "HARMONIE_LAT" = {
        off = { [sound] = true },  -- added songs taken out of every instrument
        capSongs = 0..2,           -- highest "added songs" volume a player may set
        capInst = 0..2,            -- highest "instruments" volume a player may set
    }
    Written only by the authority (SP, or the server for an admin's "set"),
    sent to every client with ModData.transmit; each client applies it
    (song switches into Lifestyle's lists, caps on its own sliders).
]]--

HARMONIE_LAT = HARMONIE_LAT or {}
local LAT = HARMONIE_LAT
LAT.KEY = "HARMONIE_LAT"
LAT.MODULE = "HARMONIE_LAT"

-- console.txt: "[HARMONIE_LAT][Config][SP|client|server]" lines
local function log(fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    local side = (isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")
    print("[HARMONIE_LAT][Config][" .. side .. "] " .. (ok and msg or tostring(fmt)))
end
LAT.log = log

local function clampCap(v)
    v = tonumber(v)
    if not v then return 2 end
    if v < 0 then v = 0 elseif v > 2 then v = 2 end
    return math.floor(v * 100 + 0.5) / 100
end

function LAT.isAdmin(p)
    if isDebugEnabled then
        local ok, d = pcall(isDebugEnabled)
        if ok and d then return true end
    end
    if not (isClient and isClient()) and not (isServer and isServer()) then return true end -- SP
    if not p then return false end
    local ok, a = pcall(function() return p:isAccessLevel("admin") end)
    if ok and a then return true end
    local ok2, lvl = pcall(function() return p:getAccessLevel() end)
    lvl = ok2 and lvl and tostring(lvl):lower() or "none"
    return lvl == "admin" or lvl == "moderator" or lvl == "overseer"
end

-- the settings as this machine knows them (never nil)
LAT.cfgCopy = LAT.cfgCopy or nil
function LAT.cfg()
    local c = LAT.cfgCopy
    if not c and ModData and ModData.exists and ModData.exists(LAT.KEY) then c = ModData.get(LAT.KEY) end
    c = c or {}
    if type(c.off) ~= "table" then c.off = {} end
    if c.capSongs == nil then c.capSongs = 2 end
    if c.capInst == nil then c.capInst = 2 end
    return c
end

function LAT.capFor(which)
    local c = LAT.cfg()
    if which == "songs" then return clampCap(c.capSongs) end
    if which == "instruments" then return clampCap(c.capInst) end
    return 2
end

-- a clean copy of what a client asked for (only known songs, caps 0..2)
local function clean(args)
    local out = { off = {}, capSongs = clampCap(args and args.capSongs), capInst = clampCap(args and args.capInst) }
    local known = {}
    for _, n in ipairs(HARMONIE_LifestyleAudioTune_AddonSongs or {}) do known[n] = true end
    if args and type(args.off) == "table" then
        for k, v in pairs(args.off) do
            if v and known[tostring(k)] then out.off[tostring(k)] = true end
        end
    end
    return out
end

local function countOff(off)
    local n = 0
    for _ in pairs(off or {}) do n = n + 1 end
    return n
end

-- this machine got new settings: apply them
function LAT.onConfig(why)
    local c = LAT.cfg()
    if LAT.applyTrackSwitches then LAT.applyTrackSwitches(c.off) end
    if LAT.reapplyVolumes then LAT.reapplyVolumes("settings " .. tostring(why)) end
    if LAT.Window and LAT.Window.onConfig then LAT.Window.onConfig() end
    log("settings in use (%s): %d songs off, caps songs %.2f instruments %.2f", tostring(why), countOff(c.off), LAT.capFor("songs"), LAT.capFor("instruments"))
end

-- authority: store + send
local function store(data, by)
    local md = ModData.getOrCreate(LAT.KEY)
    md.off = data.off
    md.capSongs = data.capSongs
    md.capInst = data.capInst
    LAT.cfgCopy = md
    if isServer and isServer() then ModData.transmit(LAT.KEY) end
    log("settings changed by %s: %d songs off, caps songs %.2f instruments %.2f", tostring(by), countOff(md.off), md.capSongs, md.capInst)
end

-- client side: ask for a change (SP: done here)
function LAT.sendSet(player, data)
    if not LAT.isAdmin(player) then log("not sent: not an admin"); return false end
    if isClient and isClient() then
        sendClientCommand(player, LAT.MODULE, "set", data)
        log("asked the server to change the settings")
    else
        store(clean(data), "this game (SP)")
        LAT.onConfig("SP change")
    end
    return true
end

if isServer and isServer() then
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= LAT.MODULE then return end
        if command ~= "set" then log("unknown command %s dropped", tostring(command)); return end
        local name = "?"
        pcall(function() name = player:getUsername() end)
        if not LAT.isAdmin(player) then
            log("REFUSED settings change from %s (not an admin)", tostring(name))
            return
        end
        store(clean(args), name)
    end)
end

if not (isServer and isServer()) then
    Events.OnReceiveGlobalModData.Add(function(key, data)
        if key ~= LAT.KEY then return end
        if type(data) == "table" then
            LAT.cfgCopy = data
            pcall(function() ModData.add(LAT.KEY, data) end)
        end
        LAT.onConfig("from the server")
    end)
    Events.OnGameStart.Add(function()
        if isClient and isClient() then
            pcall(function() ModData.request(LAT.KEY) end)
            log("asked the server for the settings")
        else
            LAT.onConfig("game start")
        end
    end)
end
