--[[
    HARMONIE - LWS: Tomb's Wardrobe -- is Tomb's body really on? (1.1.1 - 1.1.3)

    Owner 2026-11-30: "the fashion looks broken -- maybe TombBody is not
    working, but the server owner says it is on (SPNCC; SPNCCDetails;
    SPNCCDetailsHD; TombBody; TombBodyCustom; TombBodyTex). Is there a
    clearer way to check?"

      * At game start, on the server AND on every player's game, one console
        line per mod in T.WATCH: on / OFF, its place in the load order
        (getActivatedMods), and whether its files were found
        (getModInfoByID). Tag [HARMONIE_LWST][Check].
      * The player's game asks the server for ITS list ("mods") -- the two
        are logged side by side, so a mod that is on the server but not on
        the player's game (or the other way round) shows at once.
      * Tomb's body or wardrobe OFF on the player's game -> one line over the
        character's head at start (IGUI_LWST_CheckMissing).
      * Admin test (LWS window flask, every tab): "Check Tomb's mods" opens a
        window with both lists (IGUI_LWST_Check*).
    A mod cannot switch another mod on: the server's Mods= line (and its
    WorkshopItems= line, so players download it) decides.
]]--

LWST_Check = LWST_Check or {}
local T = LWST_Check

T.MODULE = "HARMONIE_LWST"
T.WATCH = { "TombBody", "TombBodyCustom", "TombBodyTex", "TombWardrobeALT", "SPNCC", "SPNCCDetails", "SPNCCDetailsHD",
    "HARMONIE_LifeWithStyle", "HARMONIE_LWS_Tomb", "HARMONIE_LWS_TombFit", "TombBodyCompat" }
T.MUST = { TombBody = true, TombWardrobeALT = true }

local function log(fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    print("[HARMONIE_LWST][Check][" .. ((isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")) .. "] " .. (ok and s or fmt))
end

-- { [id] = { on = bool, at = load index or nil, files = bool } }
function T.scan()
    local out = {}
    local mods = getActivatedMods and getActivatedMods()
    local index = {}
    for i = 0, (mods and mods:size() or 0) - 1 do
        local id = tostring(mods:get(i))
        index[id] = i + 1
        local short = id:match("([^\\/]+)$")   -- "\TombBody" or a path form
        if short then index[short] = index[short] or (i + 1) end
    end
    for _, id in ipairs(T.WATCH) do
        local files = false
        if getModInfoByID then
            local ok, info = pcall(getModInfoByID, id)
            files = ok and info ~= nil
        end
        out[id] = { on = index[id] ~= nil, at = index[id], files = files }
    end
    out._count = mods and mods:size() or 0
    return out
end

function T.line(s)
    local parts = {}
    for _, id in ipairs(T.WATCH) do
        local e = s[id]
        if e then
            parts[#parts + 1] = string.format("%s %s%s", id, e.on and ("on #" .. tostring(e.at)) or "OFF",
                (e.on and not e.files) and " (files NOT found)" or ((not e.on and e.files) and " (installed, not on)" or ""))
        end
    end
    return table.concat(parts, ", ")
end

local function report(where, s)
    log("%s: %d mods on -- %s", where, s._count or 0, T.line(s))
    if s.SPNCC and s.SPNCC.on and s.TombBody and s.TombBody.on then
        log("%s: SPNCC and TombBody both change the player's body -- the one loaded LATER wins (SPNCC #%s, TombBody #%s)",
            where, tostring(s.SPNCC.at), tostring(s.TombBody.at))
    end
    -- 1.1.3: the older Tomb body shape (the one the wardrobe clothes fit)
    -- lives in the OPTIONAL HARMONIE_LWS_TombFit; a body mod loaded AFTER it
    -- puts its own shape back
    local fit = s.HARMONIE_LWS_TombFit
    if fit and fit.on then
        log("%s: HARMONIE_LWS_TombFit is on (#%s) -- the OLDER Tomb body shape is used (Tomb's clothes fit it)", where, tostring(fit.at))
        for _, id in ipairs({ "TombBody", "TombBodyCustom", "SPNCC" }) do
            local e = s[id]
            if e and e.on and (e.at or 0) > (fit.at or 0) then
                log("%s: %s loads AFTER HARMONIE_LWS_TombFit (#%s > #%s) -- its body shape wins and Tomb's clothes may clip; move HARMONIE_LWS_TombFit below it",
                    where, id, tostring(e.at), tostring(fit.at))
            end
        end
    elseif s.TombBody and s.TombBody.on then
        log("%s: HARMONIE_LWS_TombFit is off -- the NEWER Tomb's Player Body shape is used (arms may poke through some Tomb jackets)", where)
    end
end

T.mine, T.server = nil, nil

local function plain(s)
    local o = { _count = s._count }
    for _, id in ipairs(T.WATCH) do
        local e = s[id]
        o[id] = { on = e.on, at = e.at, files = e.files }
    end
    return o
end

function T.ask()
    if isClient and isClient() and sendClientCommand then
        local p = getPlayer and getPlayer()
        if p then sendClientCommand(p, T.MODULE, "mods", {}) end
    end
end

local function missingOnMe(s)
    local miss = {}
    for _, id in ipairs(T.WATCH) do
        if T.MUST[id] and not (s[id] and s[id].on) then miss[#miss + 1] = id end
    end
    return miss
end

local function onStart()
    T.mine = T.scan()
    report((isClient and isClient()) and "this player's game" or "this game", T.mine)
    local miss = missingOnMe(T.mine)
    if #miss > 0 then
        local p = getPlayer and getPlayer()
        local text = getText("IGUI_LWST_CheckMissing", table.concat(miss, ", "))
        local shown = p and HaloTextHelper and HaloTextHelper.addText and pcall(HaloTextHelper.addText, p, text)
        if not shown and p and p.Say then pcall(function() p:Say(text) end) end
        log("Tomb's %s is OFF on this player's game -- the fashion pieces will not look right", table.concat(miss, ", "))
    end
    T.ask()
end

if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(onStart) end
    if Events.OnServerStarted then
        Events.OnServerStarted.Add(function()
            T.mine = T.scan()
            report("server", T.mine)
        end)
    end
    if Events.OnClientCommand then
        Events.OnClientCommand.Add(function(module, command, player, args)
            if module ~= T.MODULE or command ~= "mods" or not player then return end
            T.mine = T.mine or T.scan()
            if sendServerCommand then sendServerCommand(player, T.MODULE, "mods", plain(T.mine)) end
        end)
    end
    if Events.OnServerCommand then
        Events.OnServerCommand.Add(function(module, command, args)
            if module ~= T.MODULE or command ~= "mods" or type(args) ~= "table" then return end
            T.server = args
            report("the server", args)
            local me = T.mine or T.scan()
            for _, id in ipairs(T.WATCH) do
                local a, b = me[id] and me[id].on, args[id] and args[id].on
                if a ~= b then
                    log("DIFFERENT: %s is %s on the server but %s on this player's game", id, b and "on" or "OFF", a and "on" or "OFF")
                end
            end
            if T.onServerList then pcall(T.onServerList) end
        end)
    end
end

-- the admin test window: both lists
function T.showWindow()
    local me = T.mine or T.scan()
    local function block(title, s)
        local lines = { title }
        if not s then lines[#lines + 1] = "  " .. getText("IGUI_LWST_CheckNoAnswer"); return table.concat(lines, " <LINE> ") end
        for _, id in ipairs(T.WATCH) do
            local e = s[id] or {}
            local state = e.on and getText("IGUI_LWST_CheckOn", tostring(e.at)) or (e.files and getText("IGUI_LWST_CheckInstalled") or getText("IGUI_LWST_CheckOff"))
            lines[#lines + 1] = string.format("  %s: %s", id, state)
        end
        return table.concat(lines, " <LINE> ")
    end
    local text = block(getText("IGUI_LWST_CheckMine"), me) .. " <LINE> <LINE> " ..
        ((isClient and isClient()) and block(getText("IGUI_LWST_CheckServer"), T.server) or "")
    if not ISModalRichText then log("no ISModalRichText -- the list is in the console only"); return end
    local core = getCore()
    local w, h = 520, 460
    local m = ISModalRichText:new((core:getScreenWidth() - w) / 2, (core:getScreenHeight() - h) / 2, w, h, text, false)
    m:initialise()
    m:addToUIManager()
end

local AT = HARMONIE_AdminTest
if AT and AT.register then
    AT.register("lws", "*", {
        { key = "IGUI_LWST_Test_Check", fallback = "Check Tomb's mods (this game and the server)", run = function()
            T.mine = T.scan()
            report("this player's game", T.mine)
            if isClient and isClient() then
                T.onServerList = function() T.onServerList = nil; T.showWindow() end
                T.ask()
            else
                T.showWindow()
            end
        end },
    })
end

return T
