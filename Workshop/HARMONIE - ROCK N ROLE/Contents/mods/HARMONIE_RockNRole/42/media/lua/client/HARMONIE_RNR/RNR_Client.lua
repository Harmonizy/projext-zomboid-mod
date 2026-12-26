--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: this player's side (client)
--
-- C.st is the last state the server sent (levels, XP, abilities, hotbar).
-- The windows read only that; it is asked for when the window opens, with
-- the Refresh button, and comes back after every press. "ready" comes by
-- itself when a skill reaches its threshold (the red number on the icon).
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
require "HARMONIE_RNR/RNR_Server"
require "HARMONIE_RNR/RNR_AP"
require "HARMONIE_RNR/RNR_Effects"
require "HARMONIE_RNR/RNR_Job_Lumberjack"
require "HARMONIE_RNR/RNR_Power"
require "HARMONIE_RNR/RNR_Cast"
require "HARMONIE_RNR/RNR_Job_Trapmaker"
require "HARMONIE_RNR/RNR_Job_Healer"
require "HARMONIE_RNR/RNR_Job_Rescue"
require "HARMONIE_RNR/RNR_Job_Guard"
require "HARMONIE_RNR/RNR_Job_Assault"
require "HARMONIE_RNR/RNR_Job_Gunner"
require "HARMONIE_RNR/RNR_Job_Paramedic"
require "HARMONIE_RNR/RNR_Job_Courier"
require "HARMONIE_RNR/RNR_Job_Scout"
require "HARMONIE_RNR/RNR_Job_Assassin"
require "HARMONIE_RNR/RNR_Job_Blade"
require "HARMONIE_RNR/RNR_Job_Hunter"
require "HARMONIE_RNR/RNR_Job_Tracker"
require "HARMONIE_RNR/RNR_Job_Leather"
require "HARMONIE_RNR/RNR_Job_Livestock"
require "HARMONIE_RNR/RNR_Job_Rancher"
require "HARMONIE_RNR/RNR_Job_GardenChef"
require "HARMONIE_RNR/RNR_Job_SeafoodChef"
require "HARMONIE_RNR/RNR_Job_Spearfisher"
require "HARMONIE_RNR/RNR_Job_StoneKnapper"
require "HARMONIE_RNR/RNR_Job_Furniture"
require "HARMONIE_RNR/RNR_Job_Spearman"
require "HARMONIE_RNR/RNR_Job_Inventor"
require "HARMONIE_RNR/RNR_Job_Sharpener"
require "HARMONIE_RNR/RNR_Job_Ordnance"
require "HARMONIE_RNR/RNR_Job_Smith"
require "HARMONIE_RNR/RNR_Job_Mechanic"
require "HARMONIE_RNR/RNR_Job_Engineer"
require "HARMONIE_RNR/RNR_Job_Electronics"
require "HARMONIE_RNR/RNR_Job_Potter"
require "HARMONIE_RNR/RNR_Job_Bricklayer"
require "HARMONIE_RNR/RNR_Job_Contractor"
require "HARMONIE_RNR/RNR_Job_Lifestyle"
require "HARMONIE_RNR/RNR_Tune"
require "HARMONIE_RNR/RNR_Exchange"
local K = HARMONIE_RNR
local call = K.call
K.Client = K.Client or {}
local C = K.Client
local function LOG(fmt, ...) K.log("Client", fmt, ...) end
C.gen = C.gen or 0      -- grows with every new state (the window redraws its lists)
C.players = C.players or {}
C.H = C.H or {}         -- answers of the server that other files take: C.H[command](args)

function C.me() return getSpecificPlayer and getSpecificPlayer(0) or nil end

-- ------------------------------------------------------------------ small settings of this computer (icon place, pinned profession)
C.PREFS_FILE = "HARMONIE_RNR_ui.txt"
C.prefs = C.prefs or nil
function C.loadPrefs()
    if C.prefs then return C.prefs end
    C.prefs = {}
    if getFileReader then
        local ok, r = pcall(getFileReader, C.PREFS_FILE, false)
        if ok and r then
            for _ = 1, 60 do
                local line = r:readLine()
                if not line then break end
                local k, v = tostring(line):match("^(%w+)=(.*)$")
                if k then C.prefs[k] = v end
            end
            pcall(function() r:close() end)
        end
    end
    return C.prefs
end
function C.setPref(k, v)
    C.loadPrefs()[k] = v ~= nil and tostring(v) or nil
    if not getFileWriter then return end
    local ok, w = pcall(getFileWriter, C.PREFS_FILE, true, false)
    if not ok or not w then return end
    for _, key in ipairs({ "fx", "fy", "pin", "sx", "sy", "bar", "hx", "hy", "hud", "barh", "mine", "snd", "hsz", "hbg", "hno", "aar", "aed", "asn", "key1", "key2", "key3", "key4" }) do
        if C.prefs[key] then pcall(function() w:write(key .. "=" .. C.prefs[key] .. "\n") end) end
    end
    pcall(function() w:close() end)
end
function C.pin() return K.ABILITY and tonumber(C.loadPrefs().pin) and K.PROFS[tonumber(C.loadPrefs().pin)] and tonumber(C.loadPrefs().pin) or nil end

-- ------------------------------------------------------------------ worked out once per new state (the window draws every frame)
-- { ready = { [skill] = true }, readyN, state = { [ability] = on / paused / ready / locked }, openN, canN }
function C.abilityState(st, abId)
    if K.active(st, abId) then return "on" end
    if K.opened(st, abId) then return "paused" end
    if K.abilityReady(st, abId) then return "ready" end
    return "locked"
end
function C.calc()
    if C.calcOf and C.calcGen == C.gen then return C.calcOf end
    local o = { ready = {}, readyN = 0, allN = 0, fullN = 0, circle = {}, state = {}, job = {}, openN = K.openedCount(C.st), canN = 0 }
    if C.st then
        for _, id in ipairs(K.readyList(C.st)) do o.ready[id] = true; o.readyN = o.readyN + 1; if K.apSettled(C.st, id) then o.allN = o.allN + 1 end end
        -- XP full, only AP is missing
        for _, id in ipairs(K.ALL) do
            if o.ready[id] then
                local q = K.circleOf[id]
                if q then o.circle[q.id] = (o.circle[q.id] or 0) + 1 end
            elseif K.xpFull(C.st, id) then o.fullN = o.fullN + 1 end
        end
        for abId in pairs(K.ABILITY) do
            local s = C.abilityState(C.st, abId)
            o.state[abId] = s
            if s == "ready" then o.canN = o.canN + 1; o.job[K.ABILITY[abId].prof] = true end
        end
    end
    C.calcOf, C.calcGen = o, C.gen
    return o
end
function C.isReady(st, id)
    if st == C.st then return C.calc().ready[id] == true end
    return K.ready(st, id)
end
function C.admin()
    if not C.adminAt or K.nowMs() - C.adminAt > 3000 then C.adminAt, C.adminIs = K.nowMs(), K.isAdmin(C.me()) end
    return C.adminIs
end

-- ------------------------------------------------------------------ talking to the server
function C.ask(why)
    local p = C.me()
    if not p then return end
    C.askedAt = K.nowMs()
    K.toServer(p, "state", { why = why })
end
function C.send(command, args)
    local p = C.me()
    if p then K.toServer(p, command, args or {}) end
end
-- the message line of the window (and over the head when it is closed)
function C.tell(text, bad)
    C.message = { text = tostring(text), bad = bad == true, at = K.nowMs() }
    local w = K.Window and K.Window.instance
    if w then return end
    local p = C.me()
    if p and HaloTextHelper then
        if bad and HaloTextHelper.addBadText then pcall(HaloTextHelper.addBadText, p, tostring(text))
        elseif HaloTextHelper.addGoodText then pcall(HaloTextHelper.addGoodText, p, tostring(text)) end
    end
end
function C.abilityName(abId) return K.T("IGUI_RNR_A_" .. tostring(abId):gsub("%.", "_")) end
-- what the person of its profession says about it (tools/rnr_quotes.py)
-- "what they say" - who says it
function C.quote(abId)
    local a = K.ABILITY[abId]
    local key = tostring(abId):gsub("%.", "_")
    -- the Thai names carry the English one in brackets: not needed here
    local who = a and K.T("IGUI_RNR_W_" .. K.PROFS[a.prof].id):gsub(" %(.*%)$", "")
    return '"' .. K.T("IGUI_RNR_Q_" .. key) .. '"' .. (who and " - " .. who or "")
end
local function span(sec) return sec >= 120 and K.T("IGUI_RNR_Fact_min", string.format("%.0f", sec / 60)) or K.T("IGUI_RNR_Fact_sec", string.format("%.0f", sec)) end
-- "Active, lasts 15 s, cooldown 3 min"
function C.abilityFacts(a)
    local s = K.T("IGUI_RNR_Type_" .. a.type:sub(1, 1))
    local d = K.FX.DEF[a.id]
    if d and K.isHotbar(a) then
        if (d.dur or 0) > 0 and not d.hideDur then s = s .. ", " .. K.T("IGUI_RNR_Fact_dur", span(d.dur)) end
        local cd = K.FX.cooldown(a.id)
        if cd > 0 then s = s .. ", " .. K.T("IGUI_RNR_Fact_cd", span(cd)) end
        local sec = K.FX.castSec(a.id)
        if sec > 0 then s = s .. ", " .. K.T("IGUI_RNR_Fact_cast", (string.format("%.1f", sec):gsub("%.0$", ""))) end
        local needs = K.FX.needsOf(a.id)
        if #needs > 0 then
            local w = {}
            for i, m in ipairs(needs) do w[i] = K.T(m.key) .. (m.n and m.n > 1 and " x " .. tostring(m.n) or "") end
            s = s .. "|" .. K.T("IGUI_RNR_Fact_needs", table.concat(w, ", "))
        end
        local q = K.FX.CAST[a.id]
        if q and q.noise and K.on("AbilityNoise") then s = s .. "|" .. K.T("IGUI_RNR_Fact_noise", tostring(q.noise)) end
    end
    return s
end
-- the same facts, one symbol each: { icon, short text, { tip } }
function C.factChips(a)
    local out = { { K.isUlt(a) and "crown" or K.isHotbar(a) and "press" or a.type:sub(1, 1) == "C" and "tool" or "eye", K.T("IGUI_RNR_Type_" .. a.type:sub(1, 1)), { tip = K.T("IGUI_RNR_Type_" .. a.type:sub(1, 1) .. "_t") } } }
    local d = K.FX.DEF[a.id]
    if d and K.isHotbar(a) then
        if (d.dur or 0) > 0 and not d.hideDur then out[#out + 1] = { "clock", span(d.dur), { tip = K.T("IGUI_RNR_Fact_dur", span(d.dur)) } } end
        local cd = K.FX.cooldown(a.id)
        if cd > 0 then out[#out + 1] = { "wait", span(cd), { tip = K.T("IGUI_RNR_Fact_cd", span(cd)) } } end
        local sec = K.FX.castSec(a.id)
        if sec > 0 then
            local w = string.format("%.1f", sec):gsub("%.0$", "")
            out[#out + 1] = { "tool", K.T("IGUI_RNR_Fact_sec", w), { tip = K.T("IGUI_RNR_Fact_cast", w) .. "|" .. K.T("IGUI_RNR_Fact_castTip") } }
        end
        -- what must be so: a picture each, the words when you point at it
        for _, m in ipairs(K.FX.needsOf(a.id)) do out[#out + 1] = { m.ic:sub(4), m.n and m.n > 1 and "x" .. m.n or "", { tip = K.T("IGUI_RNR_Fact_needs", K.T(m.key)) } } end
        local q = K.FX.CAST[a.id]
        if q and q.noise and K.on("AbilityNoise") then out[#out + 1] = { "warn", tostring(q.noise), { tip = K.T("IGUI_RNR_Fact_noise", tostring(q.noise)) } } end
    end
    return out
end
-- the person of a profession: "Red, 46" and the line about them
function C.whoName(i) return K.PROFS[i] and K.T("IGUI_RNR_WhoAge", K.T("IGUI_RNR_W_" .. K.PROFS[i].id), tostring(K.PROFS[i].age)) or "?" end
function C.whoTip(i) return C.whoName(i) .. "|" .. K.T("IGUI_RNR_Y_" .. K.PROFS[i].id) end
-- a skill's colour: between its two professions; Strength and Fitness have their own
local rgb = { Strength = { 0.96, 0.55, 0.38 }, Fitness = { 0.42, 0.80, 0.98 } }
function C.rgbOf(id)
    if not rgb[id] then
        local q = K.circleOf[id]
        if q then rgb[id] = q.rgbOf[id]; return rgb[id] end
        local i = K.INDEX[id]
        if not i then return { 1, 1, 1 } end
        -- never % on a negative number: -1 % 33 is -1 in the game's Lua
        local a, b = K.PROFS[i].rgb, K.PROFS[i == 1 and #K.ORDER or i - 1].rgb
        rgb[id] = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2 }
    end
    return rgb[id]
end
function C.profName(i) return K.PROFS[i] and K.T("IGUI_RNR_P_" .. K.PROFS[i].id) or "?" end

function C.handle(command, args)
    args = type(args) == "table" and args or {}
    if command == "state" and type(args.st) == "table" then
        local first = C.st == nil
        K.findCircles()
        C.st = args.st
        C.st.lv, C.st.xp, C.st.ab, C.st.eq = C.st.lv or {}, C.st.xp or {}, C.st.ab or {}, C.st.eq or {}
        -- the numbers an admin changed (the world side has them already)
        if not K.authority() then K.applyTune(args.st.tune) end
        C.gen = C.gen + 1
        if C.H.times then C.H.times(C.st) end
        if first then LOG("state: %d abilities open, %d skill(s) ready to level up", K.openedCount(C.st), #K.readyList(C.st)) end
        C.checkCopy()
    elseif command == "ready" and args.id then
        if C.st then
            C.st.lv[args.id] = args.lv
            C.st.xp[args.id] = args.xp
            C.gen = C.gen + 1
        end
        if not args.quiet then
            local name, to, short = K.skillName(args.id), tostring((tonumber(args.lv) or 0) + 1), tonumber(args.short) or 0
            local text = short > 0 and K.T("IGUI_RNR_Msg_readyAp", name, to, tostring(short), tostring(args.have)) or K.T("IGUI_RNR_Msg_ready", name, to)
            -- a card that opens the right page with a click; the words alone when it can not be shown
            if K.Window and K.Window.instance or not (K.Notice and K.Notice.show(args.id, tonumber(args.lv) or 0, short, tonumber(args.have) or 0)) then C.tell(text) end
        end
    elseif command == "levelled" then
        local names = {}
        for _, id in ipairs(args.list or {}) do names[#names + 1] = K.skillName(id) .. " " .. tostring(K.lv(C.st, id)) end
        C.tell(K.T("IGUI_RNR_Msg_levelled", table.concat(names, ", ")))
        local p = C.me()
        if p and p.playGainExperienceLevelSound then call(p, "playGainExperienceLevelSound") end
    elseif command == "opened" then
        C.tell(K.T("IGUI_RNR_Msg_opened", C.abilityName(args.ab)))
        local p = C.me()
        if p and p.playGainExperienceLevelSound then call(p, "playGainExperienceLevelSound") end
    elseif command == "msg" then
        -- an argument may be a key of ours or "item:<type>"
        local word = K.Box and K.Box.word or tostring
        C.tell(K.T(tostring(args.key), args.a1 ~= nil and word(args.a1) or nil, args.a2 ~= nil and word(args.a2) or nil), args.bad)
    elseif command == "players" then
        C.players = args.list or {}
        C.gen = C.gen + 1
    elseif command == "view" then
        C.view = { who = args.who, st = args.st }
        C.gen = C.gen + 1
    elseif C.H[command] then
        local ok, err = pcall(C.H[command], args)
        if not ok then K.logOnce("answer:" .. tostring(command), "Client", "the answer %s FAILED: %s", tostring(command), tostring(err)) end
    end
end

-- ------------------------------------------------------------------ multiplayer: this computer's own copy of the levels
-- The game sends XP and levels to the player by itself. When its copy is
-- still different two seconds after ours arrived, we correct it here (the
-- log then says so: that is the line to look for in the first server test).
function C.checkCopy()
    if K.authority() or not C.st then return end
    C.copyAt = K.nowMs() + 2000
end
function C.copyTick()
    if not C.copyAt or K.nowMs() < C.copyAt then return end
    C.copyAt = nil
    local p = C.me()
    if not p or not C.st or not p.setPerkLevelDebug then return end
    local n = 0
    for _, id in ipairs(K.ALL) do
        local want, have = K.lv(C.st, id), math.floor(tonumber(call(p, "getPerkLevel", K.perk(id))) or 0)
        if want ~= have and K.locked(id) then
            call(p, "setPerkLevelDebug", K.perk(id), want)
            n = n + 1
            K.logOnce("copy:" .. id .. ":" .. want .. ":" .. have, "Client", "own copy of %s was %d, the server says %d -- corrected here", id, have, want)
        end
    end
    if n == 0 then K.logOnce("copy:ok", "Client", "own copy of the levels matches the server") end
end
-- a level this computer gave itself (XP added on the client)
function C.onLevelPerk(p, perk, level, gain)
    if K.authority() or not gain or p ~= C.me() then return end
    local id = K.idOf(perk)
    if id and not K.mayHave(p, id, level) then C.copyAt = K.nowMs() end
end

-- ------------------------------------------------------------------ the game's own skill page
-- Clicking a full bar there called LevelPerk directly: past the button. It
-- opens our window on that skill instead.
function C.wrapSkillBar()
    if C.barWrapped or type(ISSkillProgressBar) ~= "table" or type(ISSkillProgressBar.onMouseUp) ~= "function" then return end
    local orig = ISSkillProgressBar.onMouseUp
    ISSkillProgressBar.onMouseUp = function(self, x, y)
        local id = self.perk and K.idOf(call(self.perk, "getType") or self.perk)
        if id and K.locked(id) then
            if (tonumber(self.level) or 0) < K.MAX and (tonumber(self.xp) or 0) >= (tonumber(self.xpForLvl) or 1) and K.openWindow then
                K.openWindow("tree", id)
            end
            return
        end
        return orig(self, x, y)
    end
    C.barWrapped = true
    LOG("the game's skill page: a full bar opens the skill tree")
end

-- ------------------------------------------------------------------ start
function C.hello(why)
    if not C.me() then return end
    C.helloAt = K.nowMs() + 4000
    C.helloN = (C.helloN or 0) + 1
    K.toServer(C.me(), "hello", { why = why })
    if C.helloN == 5 and not C.st then LOG("no answer from the server after %d tries -- is the mod on the server too?", C.helloN) end
end
function C.onTick()
    if not C.st and C.started and K.nowMs() >= (C.helloAt or 0) and (C.helloN or 0) < 10 then C.hello("start") end
    C.copyTick()
end
function C.onCreatePlayer(i)
    if (tonumber(i) or 0) ~= 0 then return end
    C.st, C.view, C.helloN, C.started = nil, nil, 0, true
    C.gen = C.gen + 1
    C.helloAt = K.nowMs() + 500
end
if Events then
    if Events.OnServerCommand then
        Events.OnServerCommand.Add(function(module, command, args) if module == K.NET then C.handle(command, args) end end)
    end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) C.onCreatePlayer(i) end) end
    if Events.OnTick then Events.OnTick.Add(function() C.onTick() end) end
    if Events.LevelPerk then Events.LevelPerk.Add(function(p, perk, level, gain) C.onLevelPerk(p, perk, level, gain) end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() C.started = true; C.wrapSkillBar() end) end
end

return C
