--[[
    HARMONIE - Car for Crash 2.1: minigame sessions (shared).

    The minigames run on the player's machine, so the server cannot see them
    being played. What it can do (and does here) is basic integrity, not a
    full anti-cheat:
      * a craft must name a minigame SESSION the server was told about when
        the minigame started (GameStart) and that was reported passed
        (GameEnd), for the same recipe and coating choice;
      * a session is used once: a second craft with the same id is refused
        (double clicks, a repeated packet);
      * only one open session per player (a new start replaces the old);
      * the time from start to craft must be at least a few seconds per job.
    Two messages per minigame (start, end); nothing per mouse move.

    Skips (no session needed), decided on the server from its own sandbox:
      * MinigameEnabled off: every craft goes straight to the timed action;
      * MinigameQuickCraft on and the player is an admin (SP counts as admin).

    Sandbox reader H.mgOpt(name, default) is here so both sides read the
    same values.
]]--

require "HARMONIECFC/HCFC_Data"

local H = HCFC
local function log(fmt, ...) H.log(fmt, ...) end
local function now() return getTimestampMs and getTimestampMs() or 0 end
local function nameOf(p)
    local ok, n = pcall(function() return p:getUsername() end)
    return ok and n and tostring(n) or "player"
end

-- ------------------------------------------------------------ sandbox
function H.mgOpt(name, default)
    local t = SandboxVars and SandboxVars.HARMONIE_SVU3PartWear
    local v = t and t[name]
    if v == nil then return default end
    if type(default) == "boolean" then return v == true or v == "true" end
    return tonumber(v) or default
end
function H.mgOn() return H.mgOpt("MinigameEnabled", true) end

function H.isAdmin(player)
    local mp = (isClient and isClient()) or (isServer and isServer())
    if not mp then return true end
    local yes = false
    pcall(function()
        local lvl = player:getAccessLevel()
        if lvl and tostring(lvl):lower() == "admin" then yes = true end
    end)
    if not yes then
        pcall(function()
            local r = player:getRole()
            local n = r and (r.getName and r:getName() or tostring(r))
            if n and tostring(n):lower():find("admin", 1, true) then yes = true end
        end)
    end
    return yes
end
function H.quickCraftFor(player) return H.mgOpt("MinigameQuickCraft", false) and H.isAdmin(player) end

-- ------------------------------------------------------------ sessions (server / SP)
H.SESSIONS = H.SESSIONS or {}
H.USED = H.USED or {}
H.MIN_MS_PER_JOB = 4000

function H.sessionOpen(player, sid, recipeId, coat)
    if type(sid) ~= "string" or #sid > 80 or not H.RECIPE[recipeId] then
        log("%s: minigame start refused (bad session %s / recipe %s)", nameOf(player), tostring(sid), tostring(recipeId))
        return false
    end
    H.SESSIONS[nameOf(player)] = { sid = sid, recipe = recipeId, coat = coat == true, at = now(), passed = false }
    log("%s: minigame session %s started for %s%s", nameOf(player), sid, recipeId, coat and " (coated)" or "")
    return true
end

function H.sessionMark(player, sid, ok, quality)
    local s = H.SESSIONS[nameOf(player)]
    if not s or s.sid ~= sid then
        log("%s: minigame result for unknown session %s ignored", nameOf(player), tostring(sid))
        return false
    end
    s.passed = ok == true
    s.quality = math.max(0, math.min(100, math.floor(tonumber(quality) or 0)))
    s.doneAt = now()
    log("%s: minigame session %s %s (quality %d)", nameOf(player), sid, s.passed and "PASSED" or "failed", s.quality)
    if not s.passed then H.SESSIONS[nameOf(player)] = nil end
    return true
end

-- may this craft go ahead? -> ok, why
function H.sessionCheck(player, sid, recipeId, coat)
    if not H.mgOn() then return true, "off" end
    if sid == "quick" and H.quickCraftFor(player) then return true, "quick" end
    if type(sid) ~= "string" then return false, "NoSession" end
    if H.USED[sid] then return false, "Used" end
    local s = H.SESSIONS[nameOf(player)]
    if not s or s.sid ~= sid then return false, "NoSession" end
    if not s.passed then return false, "NotPassed" end
    if s.recipe ~= recipeId or s.coat ~= (coat == true) then return false, "Mismatch" end
    local r = H.RECIPE[recipeId]
    local jobs = r and #H.jobsFor(r, coat) or 1
    if (s.doneAt or 0) - s.at < H.MIN_MS_PER_JOB * jobs then return false, "TooFast" end
    return true, "ok"
end

function H.sessionUse(player, sid)
    if type(sid) ~= "string" or sid == "quick" or sid == "off" then return end
    H.USED[sid] = true
    local key = nameOf(player)
    if H.SESSIONS[key] and H.SESSIONS[key].sid == sid then H.SESSIONS[key] = nil end
end

-- ------------------------------------------------------------ client side
H.sessionSeq = H.sessionSeq or 0
function H.sessionBegin(player, recipeId, coat)
    H.sessionSeq = H.sessionSeq + 1
    local sid = string.format("%s-%d-%d-%d", nameOf(player), now() % 100000000, H.sessionSeq, ZombRand and ZombRand(100000) or 0)
    if isClient and isClient() then
        if sendClientCommand then pcall(sendClientCommand, player, H.NET or "HCFC", "GameStart", { sid = sid, recipe = recipeId, coat = coat == true }) end
    else
        H.sessionOpen(player, sid, recipeId, coat)
    end
    return sid
end
function H.sessionEnd(player, sid, ok, quality)
    if not sid then return end
    if isClient and isClient() then
        if sendClientCommand then pcall(sendClientCommand, player, H.NET or "HCFC", "GameEnd", { sid = sid, ok = ok == true, q = quality }) end
    else
        H.sessionMark(player, sid, ok, quality)
    end
end

if Events and Events.OnClientCommand and not H.sessionNetAdded then
    H.sessionNetAdded = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        if module ~= (H.NET or "HCFC") or type(args) ~= "table" or not player then return end
        if command == "GameStart" then H.sessionOpen(player, args.sid, args.recipe, args.coat == true)
        elseif command == "GameEnd" then H.sessionMark(player, args.sid, args.ok == true, args.q) end
    end)
end

return H
