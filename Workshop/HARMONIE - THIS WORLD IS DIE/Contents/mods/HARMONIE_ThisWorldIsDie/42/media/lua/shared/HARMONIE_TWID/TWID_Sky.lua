--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: the dark sky (shared)
--
-- Owner 2026-12-26: the day looks like the game's night, and at night nothing
-- can be seen without a lamp. LightByDay / NightLight = light of noon and of the
-- night, 0 to 100 (100 = a normal day; the game's own night is about 15).
--
-- World side: the admin values of the climate manager. The game sends its
-- climate to the players only now and then, so in multiplayer every client
-- also sets the values it draws with (Y.draw, only for its own screen).
-- d.sky remembers that the admin values are ours, so that they are given back
-- when the option goes off. An admin who changes these values in the game's
-- climate window is overruled while the option is on.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Sky = K.Sky or {}
local Y = K.Sky
Y.EVERY = 5000
Y.NIGHT, Y.AMBIENT, Y.DAYLIGHT = 2, 9, 11      -- ClimateManager.FLOAT_* (JavaDocs 42.20)
Y.COLOR = 0                                    -- ClimateManager.COLOR_GLOBAL_LIGHT
Y.LIKE_NIGHT = 0.25                            -- up to this much light it is night for the game

function Y.on() return K.on("Enabled") and K.on("DarkSky") end
-- 0 = night, 1 = full day
function Y.sun(hour)
    if hour >= 8 and hour <= 16 then return 1 end
    if hour > 16 and hour < 20 then return (20 - hour) / 4 end
    if hour > 5 and hour < 8 then return (hour - 5) / 3 end
    return 0
end
local function share(name) return K.clamp(K.num(name), 0, 100) / 100 end
function Y.light(hour)
    local day, night = share("LightByDay"), share("NightLight")
    return night + (day - night) * Y.sun(hour)
end
function Y.values(hour)
    local l = Y.light(hour)
    local day = math.max(0, (l - Y.LIKE_NIGHT) / (1 - Y.LIKE_NIGHT))
    return { { Y.NIGHT, 1 - day }, { Y.DAYLIGHT, day }, { Y.AMBIENT, l } }
end
-- the colour of the light too, unless the day is meant to be a day
function Y.nightColor() return share("LightByDay") <= 0.5 end
local function hourNow() return tonumber(call(getGameTime and getGameTime(), "getTimeOfDay")) or 12 end
local function fit(f, v) return K.clamp(v, tonumber(call(f, "getMin")) or 0, tonumber(call(f, "getMax")) or 1) end

function Y.tick(d, now)
    if now - (Y.at or -Y.EVERY) < Y.EVERY then return end
    Y.at = now
    local on = Y.on()
    if not on and not d.sky then return end
    local cm = getClimateManager and getClimateManager()
    if not cm then return end
    for _, q in ipairs(Y.values(hourNow())) do
        local f = call(cm, "getClimateFloat", q[1])
        if f and not on then call(f, "setEnableAdmin", false)
        elseif f then
            local v = fit(f, q[2])
            if call(f, "isEnableAdmin") ~= true or math.abs((tonumber(call(f, "getAdminValue")) or -1) - v) > 0.004 then
                call(f, "setAdminValue", v)
                call(f, "setEnableAdmin", true)
            end
        end
    end
    local c, night = call(cm, "getClimateColor", Y.COLOR), call(cm, "getColNight")
    if c and night and on and Y.nightColor() then
        call(c, "setAdminValue", night)
        call(c, "setEnableAdmin", true)
        d.skyc = true
    elseif c and d.skyc then
        call(c, "setEnableAdmin", false)
        d.skyc = nil
    end
    if (d.sky == true) ~= on then K.log("Sky", on and "dark sky on (light %d of 100 by day, %d at night)" or "dark sky off: the game's own light again", K.num("LightByDay"), K.num("NightLight")) end
    d.sky = on or nil
end

-- a client in multiplayer: what it draws with, after every step of the climate.
-- Nothing to give back: the next step of the game writes its own values
function Y.draw()
    if not Y.on() then return end
    local cm = getClimateManager and getClimateManager()
    if not cm then return end
    local was = not Y.told and {} or nil
    for i, q in ipairs(Y.values(hourNow())) do
        local f = call(cm, "getClimateFloat", q[1])
        if f then
            if was then was[i] = string.format("%.2f", tonumber(call(f, "getFinalValue")) or -1) end
            call(f, "setFinalValue", fit(f, q[2]))
        end
    end
    local c, night = call(cm, "getClimateColor", Y.COLOR), call(cm, "getColNight")
    if c and night and Y.nightColor() then call(c, "setFinalValue", night) end
    if was then Y.told = true; K.log("Sky", "light at %.1f h: night / daylight / ambient came as %s, drawn with light %.2f", hourNow(), table.concat(was, " / "), Y.light(hourNow())) end
end
if isClient and isClient() and Events then
    if Events.OnClimateTick then Events.OnClimateTick.Add(Y.draw) end
    if Events.OnTick then Events.OnTick.Add(Y.draw) end
end

return Y
