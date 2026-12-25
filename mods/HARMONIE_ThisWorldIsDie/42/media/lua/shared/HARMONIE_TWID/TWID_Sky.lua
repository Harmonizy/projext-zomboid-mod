--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.2.0: the dark sky (shared, world side)
--
-- Owner 2026-12-25: the sky is always dark. By day like the evening, at
-- night really black. Done with the admin values of the climate manager,
-- set where the world lives; the game itself sends its climate to the
-- players. d.sky remembers that the values are ours, so that they are given
-- back when the option goes off. An admin who changes these three values in
-- the game's climate window is overruled while the option is on.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Sky = K.Sky or {}
local Y = K.Sky
Y.EVERY = 5000
Y.NIGHT, Y.AMBIENT, Y.DAYLIGHT = 2, 9, 11      -- ClimateManager.FLOAT_* (JavaDocs 42.20)

-- 0 = bright day, 1 = black. day = how dark noon is
function Y.dark(hour, day)
    if hour >= 8 and hour <= 16 then return day end
    if hour > 16 and hour < 20 then return day + (1 - day) * (hour - 16) / 4 end
    if hour > 5 and hour < 8 then return 1 - (1 - day) * (hour - 5) / 3 end
    return 1
end
function Y.values(hour, day)
    local k = Y.dark(hour, day)
    return { { Y.NIGHT, k }, { Y.DAYLIGHT, 1 - k }, { Y.AMBIENT, 1 - 0.95 * k } }
end
function Y.tick(d, now)
    if now - (Y.at or -Y.EVERY) < Y.EVERY then return end
    Y.at = now
    local on = K.on("Enabled") and K.on("DarkSky")
    if not on and not d.sky then return end
    local cm = getClimateManager and getClimateManager()
    if not cm then return end
    local hour = tonumber(call(getGameTime and getGameTime(), "getTimeOfDay")) or 12
    for _, q in ipairs(Y.values(hour, K.clamp(K.num("DayDarkness"), 0, 100) / 100)) do
        local f = call(cm, "getClimateFloat", q[1])
        if f and not on then call(f, "setEnableAdmin", false)
        elseif f then
            local v = K.clamp(q[2], tonumber(call(f, "getMin")) or 0, tonumber(call(f, "getMax")) or 1)
            if call(f, "isEnableAdmin") ~= true or math.abs((tonumber(call(f, "getAdminValue")) or -1) - v) > 0.004 then
                call(f, "setAdminValue", v)
                call(f, "setEnableAdmin", true)
            end
        end
    end
    if (d.sky == true) ~= on then K.log("Sky", on and "dark sky on (noon %d of 100 dark)" or "dark sky off: the game's own light again", K.num("DayDarkness")) end
    d.sky = on or nil
end

return Y
