--============================================================================
-- HARMONIE - ROCK N ROLE 1.10.0: the play log and the counters (world side)
--
-- Made for one question: which ability is too strong, too weak, or not used?
--
-- 1. The file Zomboid/Lua/HARMONIE_RNR_log_<year>-<month>.csv of the machine
--    that runs the world: one line for each thing a player DID (raised, opened,
--    filled, took back, used, made, died, got AP) and each admin tool. Nothing
--    that happens by itself every second is written, so it stays small.
-- 2. Counters for each ability in the save (.stats): see FIELDS. When an admin
--    changes an ability the counters move to .statsOld and start again, so
--    before and after can be compared.
--
-- The files call K.ev / K.tally / K.used; RNR_Core has empty ones.
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
require "HARMONIE_RNR/RNR_Server"
require "HARMONIE_RNR/RNR_Effects"
require "HARMONIE_RNR/RNR_Tune"
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
local function LOG(fmt, ...) K.log("Log", fmt, ...) end
local G = { FLUSH_MS = 10000, MOST = 200, HELD_MS = 10000, RECENT = 60 }
K.Log = G
-- open  opened             back  AP taken out      use   pressed or made
-- no    press refused      hit   times it helped   dmg   damage added to zombies
-- save  endurance saved (percent points)           kill  zombies killed while it ran
-- on    seconds it ran     held  seconds somebody had it, awake in the game
-- die   deaths of people who had it
G.FIELDS = { "open", "back", "use", "no", "hit", "dmg", "save", "kill", "on", "held", "die" }
G.HEAD = "real_time,world_hours,player,character,event,what,level,amount,ap_left,note"
G.lines, G.recent = {}, {}

-- ------------------------------------------------------------------ the file
local function stamp(fmt)
    local ok, s = pcall(function() return os.date(fmt) end)
    return ok and type(s) == "string" and s or nil
end
function G.file() return "HARMONIE_RNR_log_" .. (stamp("%Y-%m") or "all") .. ".csv" end
-- names are written by players: no line breaks, and nothing a spreadsheet would run
function G.cell(v)
    if v == nil then return "" end
    if type(v) == "number" then return v == math.floor(v) and string.format("%.0f", v) or string.format("%.2f", v) end
    local s = tostring(v):gsub("[\r\n]", " ")
    if s:find("^[=+@%-]") then s = "'" .. s end
    if s:find("[,\"]") then s = "\"" .. s:gsub("\"", "\"\"") .. "\"" end
    return s
end
function G.write(name, head, lines, append)
    if not getFileWriter then return false end
    local fresh = not append
    if append then
        local ok, r = pcall(getFileReader, name, false)
        if ok and r then pcall(function() r:close() end) else fresh = true end
    end
    local ok, w = pcall(getFileWriter, name, true, append == true)
    if not ok or not w then
        K.logOnce("nofile:" .. name, "Log", "the file %s cannot be written", name)
        return false
    end
    pcall(function()
        if fresh then w:write(head .. "\r\n") end
        for _, l in ipairs(lines) do w:write(l .. "\r\n") end
    end)
    pcall(function() w:close() end)
    return true
end
function G.flush()
    if #G.lines == 0 then return end
    local l = G.lines
    G.lines = {}
    if G.write(G.file(), G.HEAD, l, true) then K.logOnce("logfile:" .. G.file(), "Log", "what players do is written to Zomboid/Lua/%s", G.file()) end
end

-- ------------------------------------------------------------------ one thing somebody did (who = player or account name)
function K.ev(event, who, what, level, amount, note)
    if not K.authority() then return end
    local p = K.isPlayer(who) and who or nil
    local key = p and S.key(p) or tostring(who or "")
    local e = S.store().chars[key]
    local ap = S.store().ap and S.store().ap[key]
    G.recent[#G.recent + 1] = { w = math.floor(K.worldHours() * 10) / 10, p = key, e = event, a = what, l = level, n = amount }
    while #G.recent > G.RECENT do table.remove(G.recent, 1) end
    if not K.on("PlayLog") then return end
    local c = { stamp("%Y-%m-%d %H:%M:%S") or K.nowMs(), K.worldHours(), key, e and e.name or "", event, what, level, amount, ap and ap.have or "", note }
    local out = {}
    for i = 1, 10 do out[i] = G.cell(c[i]) end
    G.lines[#G.lines + 1] = table.concat(out, ",")
    if #G.lines >= G.MOST then G.flush() end
end
-- ------------------------------------------------------------------ counters
local function book(abId)
    local d = S.store()
    d.stats = d.stats or {}
    local b = d.stats[abId]
    if not b then b = { t0 = K.worldHours() }; d.stats[abId] = b end
    return b
end
function K.tally(abId, field, n)
    if not K.authority() or not K.ABILITY[abId] or not K.on("PlayStats") then return end
    local b = book(K.ABILITY[abId].id)
    b[field] = (b[field] or 0) + (n or 1)
end
-- pressed with success, or something made with it
function K.used(p, abId, note)
    K.tally(abId, "use")
    K.ev("use", p, abId, nil, nil, note)
end
-- the numbers of an ability changed: count again from here
function S.statsCut(abId)
    local d = S.store()
    d.statsOld = d.statsOld or {}
    local b = d.stats and d.stats[abId]
    -- several presses on + and - are one change: a count of a few minutes does not
    -- replace an older one
    if b and ((b.held or 0) >= 600 or (b.use or 0) >= 3 or not d.statsOld[abId] and ((b.held or 0) > 0 or (b.use or 0) > 0)) then
        b.t1 = K.worldHours()
        d.statsOld[abId] = b
    end
    if d.stats then d.stats[abId] = nil end
end
function G.tick()
    local now = K.nowMs()
    if now >= (G.heldAt or 0) then
        local first = G.heldAt == nil
        G.heldAt = now + G.HELD_MS
        if not first and K.on("PlayStats") then
            for _, p in ipairs(S.players()) do
                local e = S.entry(p)
                if e and not e.dead and not call(p, "isDead") and not call(p, "isAsleep") then
                    for abId in pairs(e.ab) do if K.active(e, abId) then K.tally(abId, "held", G.HELD_MS / 1000) end end
                end
            end
        end
    end
    if now >= (G.flushAt or 0) then G.flushAt = now + G.FLUSH_MS; G.flush() end
end
-- how many living characters have it open now
local function owners()
    local n, all = {}, 0
    for _, e in pairs(S.store().chars) do
        if not e.dead then
            all = all + 1
            for abId in pairs(e.ab or {}) do n[abId] = (n[abId] or 0) + 1 end
        end
    end
    return n, all
end

-- ------------------------------------------------------------------ for the admin
S.RAW.stats = function(p)
    local d = S.store()
    local own, all = owners()
    K.toClient(p, "stats", { list = K.copy(d.stats or {}), old = K.copy(d.statsOld or {}), own = own, chars = all, recent = K.copy(G.recent), at = K.worldHours(), file = G.file() })
    return nil
end
S.RAW.statsClear = function(p, args)
    local d = S.store()
    if args.ab ~= nil then
        if not K.ABILITY[args.ab] then return false end
        if d.stats then d.stats[args.ab] = nil end
        if d.statsOld then d.statsOld[args.ab] = nil end
    else d.stats, d.statsOld = {}, {} end
    K.ev("admin", p, "statsClear", nil, nil, args.ab)
    S.RAW.stats(p)
    return true
end
G.REPORT = "HARMONIE_RNR_report.csv"
-- one line for each ability: the counters, and the numbers it has now
S.RAW.report = function(p)
    local d, own, all = S.store(), owners()
    local lines = {}
    local function row(abId, b, when)
        local a = K.ABILITY[abId]
        local c = { abId, K.PROFS[a.prof].id, a.lv, when, own[abId] or 0, all, b.t0 or "", b.t1 or "" }
        for _, f in ipairs(G.FIELDS) do c[#c + 1] = b[f] or 0 end
        local held = (b.held or 0) / 3600
        c[#c + 1] = held > 0 and (b.use or 0) / held or 0
        c[#c + 1] = K.abPrice(a)
        c[#c + 1] = K.abOff(abId) and "off" or "on"
        local s = {}
        for _, q in ipairs(K.dials(abId)) do s[#s + 1] = q[1] .. "=" .. tostring(K.dialNow(q)) end
        c[#c + 1] = table.concat(s, " ")
        for i = 1, #c do c[i] = G.cell(c[i]) end
        lines[#lines + 1] = table.concat(c, ",")
    end
    for _, pr in ipairs(K.PROFS) do
        for _, a in ipairs(pr.abilities) do
            row(a.id, d.stats and d.stats[a.id] or {}, "now")
            if d.statsOld and d.statsOld[a.id] then row(a.id, d.statsOld[a.id], "before the last change") end
        end
    end
    G.flush()
    local ok = G.write(G.REPORT, "ability,profession,level,counted,owners_now,characters_now,from_world_hour,to_world_hour," .. table.concat(G.FIELDS, ",") .. ",uses_per_hour_held,ap_price,switch,numbers", lines)
    LOG("%s asked for the report: %d lines in Zomboid/Lua/%s%s", K.nameOf(p), #lines, G.REPORT, ok and "" or " NOT WRITTEN")
    FX.tell(p, ok and "IGUI_RNR_Msg_report" or "IGUI_RNR_Msg_adminNo", ok and G.REPORT or K.nameOf(p), nil, not ok)
    return nil
end

if Events and Events.OnTick then Events.OnTick.Add(function() if K.authority() then G.tick() end end) end

return G
