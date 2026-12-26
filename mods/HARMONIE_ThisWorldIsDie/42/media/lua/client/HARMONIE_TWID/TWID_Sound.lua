--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.8.1: what the player hears (client)
--
-- Only for the ears of this player: played on the own character with
-- playSoundImpl (never sent to others) and without addSound, so no zombie
-- comes because of it. Sounds: tools/sounds_twid.py; each file is as loud as
-- it may ever get. volume = sandbox (server) x the player's own (Sound tab),
-- both 0 - 100, so it can only get quieter.
--============================================================================

require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C, call = K.Client, K.call
K.Sound = K.Sound or {}
local SND = K.Sound
-- group -> sandbox option and the name in the player's file
SND.GROUPS = { "travel", "rad", "fx", "screen" }
SND.OPT = { travel = "SoundTravel", rad = "SoundRadiation", fx = "SoundEffects", screen = "ScreenEffects" }
SND.PREF = { travel = "vtravel", rad = "vrad", fx = "vfx", screen = "vscreen" }
SND.TRY = { travel = "Leave", rad = "Rad1a", fx = "Done" }
SND.LENGTH = { Rad = 3000, Walk = 4800 }
-- message of the server -> sound
SND.ON = {
    IGUI_TWID_Msg_misdone = "Done", IGUI_TWID_Msg_misall = "Done", IGUI_TWID_Msg_misday = "Paid", IGUI_TWID_Msg_bought = "Paid", IGUI_TWID_Msg_mispaid = "Paid", IGUI_TWID_Note_core = "Done", IGUI_TWID_Note_open = "Paid",
    IGUI_TWID_Msg_burn = "Burn", IGUI_TWID_Msg_burnbad = "Burn", IGUI_TWID_Msg_burnsoon = "Warn", IGUI_TWID_Msg_filterEmpty = "Warn", IGUI_TWID_Msg_filter = "Warn",
    IGUI_TWID_Msg_rad_50 = "Warn", IGUI_TWID_Msg_rad_75 = "Warn", IGUI_TWID_Msg_rad_100 = "Warn", IGUI_TWID_Note_warn = "Warn", IGUI_TWID_Note_over = "Warn", IGUI_TWID_Msg_core = "Warn",
}

function SND.mine(group) return K.clamp(tonumber(C.loadPrefs()[SND.PREF[group]]) or 100, 0, 100) end
function SND.server(group) return K.clamp(K.num(SND.OPT[group]), 0, 100) end
-- -> 0 .. 1
function SND.vol(group) return SND.mine(group) * SND.server(group) / 10000 end
function SND.set(group, v)
    C.setPref(SND.PREF[group], math.floor(K.clamp(v, 0, 100) + 0.5))
    K.log("Sound", "%s set to %s (server allows %.0f)", group, tostring(C.prefs[SND.PREF[group]]), SND.server(group))
    if group == "rad" and SND.radH then SND.level(SND.radH, "rad") end
    if group == "travel" and SND.walkH then SND.level(SND.walkH, "travel") end
end
local function emitter() return call(C.me(), "getEmitter") end
function SND.level(h, group) call(emitter(), "setVolume", h, SND.vol(group)) end
-- -> handle, or nil when it is silent
function SND.play(name, group)
    local v = SND.vol(group)
    local e = v > 0.004 and emitter()
    if not e then return nil end
    local ok, h = pcall(function() return e:playSoundImpl("TWID_" .. name, nil) end)
    if not ok or not h or h == 0 then K.logOnce("snd:" .. name, "Sound", "could not play %s: %s", name, tostring(h)); return nil end
    if v < 0.995 then call(e, "setVolume", h, v) end
    return h
end
function SND.stop(h) if h then call(emitter(), "stopSoundLocal", h) end end

function SND.message(key)
    local s = SND.ON[key]
    -- several people finish at once: one sound
    if not s or K.nowMs() - ((SND.saidAt or {})[s] or 0) < 1500 then return end
    SND.saidAt = SND.saidAt or {}
    SND.saidAt[s] = K.nowMs()
    SND.play(s, "fx")
end
-- a beep for every second of a count, a brighter one at the end
function SND.count(id, left)
    SND.counts = SND.counts or {}
    local n = left and math.ceil(left / 1000) or nil
    if n and n > 0 and n ~= SND.counts[id] then SND.play(n == 1 and "BeepLast" or "Beep", "fx") end
    SND.counts[id] = n
end
-- the counter in the hand: quiet ticks in light air, many in severe
function SND.radTick(now)
    local q = C.rad
    local lv = q and not C.load and not q.safe and not C.homeAir() and q.lv or 0
    if lv < 1 then
        SND.stop(SND.radH)
        SND.radH, SND.radLv, SND.radAt = nil, nil, nil
        return
    end
    if lv ~= SND.radLv then SND.stop(SND.radH); SND.radAt = nil end
    if SND.radAt and now < SND.radAt then return end
    SND.radLv, SND.radAt, SND.turn = lv, now + SND.LENGTH.Rad - 60, not SND.turn
    SND.radH = SND.play("Rad" .. math.min(3, lv) .. (SND.turn and "a" or "b"), "rad")
end
function SND.walkTick(now)
    local l = C.load
    if l and l ~= SND.trip then
        SND.trip, SND.told = l, false
        SND.play("Leave", "travel")
        SND.walkAt = now + 900
    elseif not l and SND.trip then
        SND.trip = nil
    end
    if l and l.ready and not SND.told then SND.told = true; SND.play("Ready", "travel") end
    if not l or l.ready then
        SND.stop(SND.walkH)
        SND.walkH = nil
    elseif now >= (SND.walkAt or 0) then
        SND.walkAt = now + SND.LENGTH.Walk - 60
        SND.walkH = SND.play("Walk", "travel")
    end
end
function SND.tick()
    local now = K.nowMs()
    if now - (SND.at or 0) < 100 then return end
    SND.at = now
    if not C.me() then return end
    SND.walkTick(now)
    SND.radTick(now)
    SND.count("home", C.homeUntil and C.homeUntil - now or nil)
    local b = not C.load and K.Raid and K.Raid.now()
    local left = b and b.core and b.core.here and C.left(b.core.left) or nil
    SND.count("core", left and left <= 5500 and left or nil)
    local guard = C.guardUntil ~= nil and now < C.guardUntil
    if guard ~= (SND.guard == true) then SND.play(guard and "Shield" or "ShieldEnd", "fx") end
    SND.guard = guard
end
if Events then
    if Events.OnTick then Events.OnTick.Add(function() SND.tick() end) end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i)
        if (tonumber(i) or 0) == 0 then SND.radH, SND.radLv, SND.radAt, SND.walkH, SND.trip, SND.guard, SND.counts = nil, nil, nil, nil, nil, nil, nil end
    end) end
end

return SND
