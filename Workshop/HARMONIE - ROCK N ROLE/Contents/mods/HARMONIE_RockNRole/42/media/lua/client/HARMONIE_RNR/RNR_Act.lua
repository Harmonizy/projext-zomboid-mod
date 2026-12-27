--============================================================================
-- HARMONIE - ROCK N ROLE 1.17.0: working, sounds and gestures of an Active (client)
--
--   AC.go(slot, args)    from a slot (or a craft ability by its name, from the crafting window): asks the server at once, or first lets
--                        the character work (a real action with its bar)
--   C.H.fx               it happened: its sound, its gesture
--   C.H.castNo           the server says it could not work: the action stops
--   AC.tick              tells when a slot is ready again
-- Table and seconds: FX.CAST (shared/RNR_Cast.lua). The server tells everybody
-- within hearing (FX.HEAR), and each computer plays the sound at the one who
-- did it; none of it is a noise of the world, so no zombie hears it (1.18.0).
--============================================================================

require "HARMONIE_RNR/RNR_Box"
require "HARMONIE_RNR/RNR_Slots"
pcall(require, "TimedActions/ISBaseTimedAction")
pcall(require, "TimedActions/ISTimedActionQueue")
local K = HARMONIE_RNR
local C, FX, SL = K.Client, K.FX, K.Slots
local T, call = K.T, K.call
K.Act = K.Act or {}
local AC = K.Act
AC.TICKS = 50            -- the game's time of an action: about 50 for a second
AC.GAME = AC.GAME or {}  -- small games in place of the work: fn(slot, args, seconds)
local function LOG(fmt, ...) K.log("Act", fmt, ...) end

-- ------------------------------------------------------------------ sounds
function AC.mute() return C.loadPrefs().snd == "0" or not K.on("AbilitySounds") end
function AC.sound(name)
    local p = C.me()
    if not name or not p or AC.mute() then return nil end
    local ok, id = pcall(function() return p:getEmitter():playSound(name) end)
    if not ok then K.logOnce("snd:" .. name, "Act", "the sound %s was not played: %s", name, tostring(id)); return nil end
    return id
end
-- of an ability somebody used, from where that character stands; only this computer plays it
function AC.hear(q, name)
    if not name or not q or AC.mute() then return false end
    local ok, err = pcall(function() q:playSoundLocal(name) end)
    if not ok then K.logOnce("at:" .. name, "Act", "the sound %s was not played there: %s", name, tostring(err)) end
    return ok
end
function AC.quiet(id)
    local p = C.me()
    if id and p then pcall(function() p:getEmitter():stopSound(id) end) end
end
-- only for this player's ears
function AC.ui(name)
    if AC.mute() or not getSoundManager then return end
    pcall(function() getSoundManager():playUISound(name) end)
end
function AC.toggle()
    C.setPref("snd", C.loadPrefs().snd == "0" and "1" or "0")
    AC.ui("RNR_Ready")
    LOG("sounds of abilities %s", C.loadPrefs().snd == "0" and "off" or "on")
end

-- ------------------------------------------------------------------ the work: an action of the character
local A = ISBaseTimedAction and ISBaseTimedAction:derive("HARMONIE_RNR_CastAction") or nil
AC.Action = A
local function anim(name)
    if name:sub(1, 1) == "@" then return CharacterActionAnims and CharacterActionAnims[name:sub(2)] or nil end
    return name
end
if A then
    -- show = only for the eye (it already happened)
    function A:make(p, abId, sec, args, name, loop, show)
        local o = ISBaseTimedAction.new(self, p)
        o.ab, o.sec, o.args, o.anim, o.loop, o.show = abId, sec, args, name, loop, show
        o.maxTime = math.max(1, math.floor(sec * AC.TICKS))
        if call(p, "isTimedActionInstant") == true then o.maxTime = 1 end
        return o
    end
    -- moods and sore hands do not change it: the server counts the same seconds
    function A:adjustMaxTime(t) return t end
    function A:isValid()
        local p = self.character
        if self.no or not p or call(p, "isDead") then return false end
        if self.show then return true end
        local now = K.nowMs()
        if now < (self.lookAt or 0) then return true end
        self.lookAt = now + 700
        local lack = FX.lack(p, self.ab, self.args.pick)
        if #lack > 0 and not self.said then self.said = true; C.tell(T("IGUI_RNR_Why_lack", K.Box.lackText(lack)), true) end
        return #lack == 0
    end
    function A:start()
        local name = self.anim and anim(self.anim)
        if name then self:setActionAnim(name) end
        self.snd = AC.sound(self.loop)
        self.on = true
        if not self.show then
            self.args.say = FX.poses(self.character)
            C.send("cast", self.args)
            LOG("%s: %.1f s of work", self.ab, self.sec)
        end
    end
    function A:update()
        if not self.loop or not self.snd or AC.mute() then return end
        -- a short sound again and again
        local now = K.nowMs()
        if now < (self.sndAt or 0) then return end
        self.sndAt = now + 300
        local ok, on = pcall(function() return self.character:getEmitter():isPlaying(self.snd) end)
        if ok and on == false then self.snd = AC.sound(self.loop) end
    end
    function A:close()
        AC.quiet(self.snd)
        self.snd = nil
        if AC.now == self then AC.now = nil end
    end
    function A:stop()
        self:close()
        if not self.show then
            C.send("castStop", {})
            if not self.no and not self.said then C.tell(T("IGUI_RNR_Msg_castStop"), true) end
        end
        ISBaseTimedAction.stop(self)
    end
    function A:forceCancel() self:close() end
    function A:perform()
        self:close()
        if not self.show then
            self.args.say = FX.poses(self.character)
            C.send("use", self.args)
        end
        ISBaseTimedAction.perform(self)
    end
end
-- is it really still in the queue? (something else may have emptied it)
function AC.working()
    local a = AC.now
    if not a then return nil end
    local ok, q = pcall(ISTimedActionQueue.getTimedActionQueue, a.character)
    for _, x in ipairs(ok and type(q) == "table" and type(q.queue) == "table" and q.queue or {}) do if x == a then return a end end
    AC.now = nil
    return nil
end
function AC.work(abId, sec, args, name, loop, show)
    local p = C.me()
    if not A or not ISTimedActionQueue or not ISTimedActionQueue.add then return false end
    local a = A:make(p, abId, sec, args, name, loop, show)
    if not show then AC.now = a end
    ISTimedActionQueue.add(a)
    return true
end

function AC.go(slot, args)
    local byName = type(slot) == "string"
    local ab = byName and slot or C.st and C.st.eq[slot]
    local p = C.me()
    if not ab or not p then return end
    args = args or {}
    if byName then args.ab = ab else args.slot = slot end
    if AC.working() then return C.tell(T("IGUI_RNR_Why_casting"), true) end
    local q, sec = FX.CAST[ab], FX.castSec(ab)
    if sec > 0 then
        if call(p, "getVehicle") ~= nil then return C.tell(T("IGUI_RNR_Why_inCar"), true) end
        if q.game and AC.GAME[q.game] then return AC.GAME[q.game](slot, args, sec) end
        if AC.work(ab, sec, args, q.anim, q.loop) then return end
    end
    args.say = FX.poses(p)
    C.send("use", args)
end

-- ------------------------------------------------------------------ answers of the server
C.H.fx = function(args)
    local a = K.ABILITY[tostring(args.ab)]
    local q = a and FX.CAST[a.id]
    local p = C.me()
    if not q or not p then return end
    if args.ring and K.Aura then K.Aura.show(a.id, args.ring, args) end
    -- somebody else: heard from there; the gesture is theirs
    local who = p
    if args.who then
        who = getPlayerByOnlineID and getPlayerByOnlineID(args.who) or nil
        K.logOnce("ears", "Act", "abilities of others are heard: %s used %s, %s (logged once)", tostring(args.by), a.id, who and "in sight of the game" or "not known here")
    end
    AC.hear(who, K.isUlt(a) and "RNR_Ult" or "RNR_Use")
    AC.hear(who, q.go)
    if args.who then return end
    if K.Bench then K.Bench.used(a.id) end
    if q.emote and p.playEmote and call(p, "isAiming") ~= true and call(p, "getVehicle") == nil then call(p, "playEmote", q.emote) end
    if q.after and K.num("CastPercent") > 0 then AC.work(args.ab, q.after[1], {}, q.after[2], nil, true) end
end
C.H.castNo = function(args)
    local a = AC.working()
    if a and a.ab == args.ab then a.no = true end      -- not valid any more: the game stops it
    if AC.gameNo then AC.gameNo(args.ab) end
end

-- ------------------------------------------------------------------ ready again
AC.was = AC.was or {}
function AC.tick()
    local now = K.nowMs()
    if now < (AC.at or 0) then return end
    AC.at = now + 500
    if not C.st then return end
    local ring = false
    for i = 1, K.SLOTS do
        local ab = C.st.eq[i]
        if ab then
            local wait = SL.left(SL.cd, ab) > 0
            if AC.was[ab] and not wait then ring = true; SL.freshAt = SL.freshAt or {}; SL.freshAt[ab] = now end
            AC.was[ab] = wait or nil
        end
    end
    if ring then AC.ui("RNR_Ready") end
end
if Events and Events.OnTick then Events.OnTick.Add(function() AC.tick() end) end

return AC
