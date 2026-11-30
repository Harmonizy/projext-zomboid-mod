--[[
    HARMONIE - From Garden to Plate
    One moodle per vitamin (6 total: VitaminA..VitaminE, VitaminK), built on
    MoodleFramework (Workshop 3396446795, id=MoodleFramework). Hard dependency
    via require=MoodleFramework in mod.info (see mods/workflow.txt section 8.2
    for the framework API this file relies on) -- confirmed real/tested in
    this repo (workflow.txt section 1) that require= orders the WHOLE requiring
    mod's Lua after the required mod's, so by the time this file's top level
    runs, MoodleFramework's own files (including MF_ISMoodle.lua) have already
    executed. No getActivatedMods()/pcall gating needed, matching every other
    HARMONIE mod's hard-require= files (HomeMedic, LifestyleAudioTune, etc.) --
    that pattern is only for a genuinely optional/soft dependency.

    Read-only presentation on top of the existing, unmodified vitamin system --
    this file never writes to VitData, never grants/revokes anything. All the
    real effect logic stays exactly where it already lives, in
    HARMONIE_VitaminEffects.lua / HARMONIE_VitaminChecker.lua.

    One moodle, four MoodleFramework severity levels, deliberately collapsed
    onto this mod's own two real bands (not four invented ones) rather than
    the other way around:
      - levels 1-2 = "Low" band (value < sufficientThreshold) -- title/desc
        warn what happens if it keeps dropping (Moodles.json lvl1/lvl2, same
        text for both).
      - levels 3-4 = "Critical" band (value < criticalThreshold) -- title/desc
        say what's actually wrong right now, and how to clear it (Moodles.json
        lvl3/lvl4, same text for both).
      - Good side (levels 1-4) is set to unreachable values via nil so the
        moodle only ever shows Bad or is hidden entirely at Sufficient --
        there's no "your vitamins are amazing" moodle, only "something's
        wrong" feedback.
    Thresholds are read from HARMONIE_GTP.Config every time they change (see
    onMoodleTick below) so a live sandbox/admin-panel edit to
    criticalThreshold/sufficientThreshold is reflected here too, not just in
    the Reserve/effect logic.

    BOUNDARY NOTE (confirmed the hard way from a real user report -- setting
    Reserve to exactly 20 via the admin panel showed the moodle as Critical
    while the actual penalty/band logic still read Low): MoodleFramework's
    own MF_ISMoodle.lua:getLevel() compares with "value <= threasholdBad3"
    (INCLUSIVE), while HARMONIE_GTP.GetBand compares with
    "value < criticalThreshold" (EXCLUSIVE) -- both read the exact same
    live Config.criticalThreshold/sufficientThreshold, there is no separate
    hardcoded copy anywhere, but the two systems disagree right AT the
    threshold value itself because of the different comparison operator.
    Fixed by feeding MoodleFramework a threshold ratio nudged down by a
    tiny BOUNDARY_EPSILON, so its inclusive "<=" only ever fires for the
    same values our own exclusive "<" already would -- imperceptible for
    real Reserve values (which only ever move by real food amounts, never
    by 0.01), but makes an admin-panel test landing on the exact integer
    threshold agree between moodle and actual effect.
]]--

require "HARMONIEGardenToPlate/HARMONIE_VitaminConfig"
require "HARMONIEGardenToPlate/HARMONIE_VitaminData"
require "MF_ISMoodle"

local MOODLE_NAMES = {
    A = "VitaminA",
    B = "VitaminB",
    C = "VitaminC",
    D = "VitaminD",
    E = "VitaminE",
    K = "VitaminK",
}

-- See the header's BOUNDARY NOTE -- MoodleFramework's own threshold check
-- is "<=" (inclusive), ours is "<" (exclusive); nudging the ratio fed to
-- MoodleFramework down by this amount makes the two agree everywhere it
-- actually matters, without visibly shifting the real threshold (0.0001
-- of the 0-1 ratio scale = 0.01 out of a 0-100 Reserve value).
local BOUNDARY_EPSILON = 0.0001
-- above any value the moodle is ever given (0..1): the Good side never shows
local NO_GOOD = 2.0

-- Applies (or re-applies, on a live threshold change) this mod's own band
-- boundaries onto the moodle's 4 MoodleFramework levels, per the header note.
local function applyThresholds(moodle)
    local sufficientRatio = HARMONIE_GTP.Config.sufficientThreshold / HARMONIE_GTP.Config.maxValue - BOUNDARY_EPSILON
    local criticalRatio = HARMONIE_GTP.Config.criticalThreshold / HARMONIE_GTP.Config.maxValue - BOUNDARY_EPSILON
    moodle:setThresholds(
        criticalRatio, criticalRatio, sufficientRatio, sufficientRatio, -- bad4, bad3, bad2, bad1
        -- good1..good4: UNREACHABLE (the value is 0..1). 0.7.5 fix: these used
        -- to be nil, which MoodleFramework does NOT read as "off" -- a nil
        -- falls back to its defaults (0.6/0.7/0.8/0.9), so a full reserve
        -- showed a "Good" level-4 moodle with no text (the raw key
        -- Moodles_VitaminA_Good_lvl4 on screen, reported on a server).
        NO_GOOD, NO_GOOD, NO_GOOD, NO_GOOD
    )
end

-- MF.createMoodle() only registers a lazy Events.OnCreatePlayer hook (see
-- MF_ISMoodle.lua) -- the actual per-player moodle instance doesn't exist
-- until that fires, so thresholds can't be set right after createMoodle.
-- Tracked per playerNum+vitamin so a threshold only needs re-applying once
-- right after the moodle first exists, or again later if the sandbox/admin
-- panel changes criticalThreshold/sufficientThreshold live.
-- 0.7.9 (2026-10-03, "ตอนเกิดใหม่ขึ้น moodle แบบนี้" -- Moodles_VitaminD_Good_lvl4
-- on screen after respawning): this used to be keyed by playerNum+vitamin,
-- but a new character gets NEW moodle objects from MoodleFramework, with its
-- default thresholds (Good from 0.6 up) -- the old key said "already done"
-- and the new moodles never got ours. Now keyed by the moodle object itself
-- (weak keys), so every new moodle gets them, and a new character is
-- updated right away (OnCreatePlayer) instead of up to 10 s later.
local appliedThresholdKey = setmetatable({}, { __mode = "k" })

local function updatePlayerMoodles(player)
    local playerNum = player:getPlayerNum()
    local currentKey = HARMONIE_GTP.Config.criticalThreshold .. ":" .. HARMONIE_GTP.Config.sufficientThreshold

    for _, vit in ipairs(HARMONIE_GTP.Vitamins) do
        local moodle = MF.getMoodle(MOODLE_NAMES[vit], playerNum)
        if moodle then
            if appliedThresholdKey[moodle] ~= currentKey then
                applyThresholds(moodle)
                appliedThresholdKey[moodle] = currentKey
            end

            local value = HARMONIE_GTP.VitData.Get(player, vit) / HARMONIE_GTP.Config.maxValue
            moodle:setValue(value)
        end
    end
end

--[[
    GTP 1.12.0 (owner 2026-11-29: "the rest-day buffs together in one
    moodle"): GTPVitRest -- every vitamin whose rest-day buff is on (VitData
    .RestLeft, this player's own vitamins), one block each: name, what it
    does, game hours left (+ real minutes). Good side level 1 (value 0.65),
    0.5 = hidden.
]]--
local REST_MOODLE = "GTPVitRest"
MF.createMoodle(REST_MOODLE)
local restThresholds = setmetatable({}, { __mode = "k" })
local restSig = setmetatable({}, { __mode = "k" })
local function restLog(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("VitRest", fmt, ...) end end
local function realMinutes(hours)
    local ok, mpd = pcall(function() return getGameTime():getMinutesPerDay() end)
    mpd = ok and tonumber(mpd) or 60
    return math.floor(hours * mpd / 24 + 0.5)
end
function HARMONIE_GTP.VitRestMoodleText(player)
    local lines, n = {}, 0
    for _, vit in ipairs(HARMONIE_GTP.Vitamins) do
        local left = HARMONIE_GTP.VitData.RestLeft(player, vit)
        if left > 0 then
            n = n + 1
            lines[#lines + 1] = getText("IGUI_GTPV_RestLine", getText("IGUI_GTPV_RestName_" .. vit), vit,
                tostring(math.floor(left + 0.5)), tostring(realMinutes(left)))
            lines[#lines + 1] = "  " .. getText("IGUI_GTPV_RestDesc_" .. vit)
        end
    end
    return table.concat(lines, "\n"), n
end
local function updateRestMoodle(player)
    local m = MF.getMoodle(REST_MOODLE, player:getPlayerNum())
    if not m then return end
    if not restThresholds[m] then
        pcall(m.setThresholds, m, -1, -1, -1, -1, 0.6, 2.0, 2.0, 2.0)
        restThresholds[m] = true
    end
    local text, n = HARMONIE_GTP.VitRestMoodleText(player)
    if n == 0 then
        if restSig[m] then restSig[m] = nil; restLog("rest-day buff moodle hidden (none on)") end
        pcall(m.setValue, m, 0.5)
        return
    end
    pcall(m.setValue, m, 0.65)
    if m.setTitle then pcall(m.setTitle, m, 1, 1, getText("IGUI_GTPV_RestTitle", tostring(n))) end
    if m.setDescription then pcall(m.setDescription, m, 1, 1, text) end
    if restSig[m] ~= n then restSig[m] = n; restLog("rest-day buff moodle: %d vitamin buff(s) on", n) end
end

local CHECK_INTERVAL_MS = 10000
local lastCheckMs = 0

local function onMoodleTick()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastCheckMs < CHECK_INTERVAL_MS then return end
    lastCheckMs = now

    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then
            updatePlayerMoodles(player)
            local ok, err = pcall(updateRestMoodle, player)
            if not ok and HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("restmoodle", "VitRest", "rest-day buff moodle FAILED: %s", tostring(err)) end
        end
    end
end

for _, vit in ipairs(HARMONIE_GTP.Vitamins) do
    MF.createMoodle(MOODLE_NAMES[vit])
end

Events.OnTick.Add(onMoodleTick)

-- a new character (respawn): its moodles exist now -- set them up at once
-- (registered after MoodleFramework's own OnCreatePlayer, which makes them)
Events.OnCreatePlayer.Add(function(playerNum, player)
    -- and set every moodle's thresholds again, in case MoodleFramework reset
    -- an existing one instead of making a new one
    appliedThresholdKey = setmetatable({}, { __mode = "k" })
    lastCheckMs = 0
    if player and not player:isDead() then pcall(updatePlayerMoodles, player) end
end)
