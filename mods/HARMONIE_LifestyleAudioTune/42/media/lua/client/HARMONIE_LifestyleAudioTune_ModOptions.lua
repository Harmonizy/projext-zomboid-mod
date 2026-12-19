--[[
    Replaces this mod's earlier SandboxVars-based volume slider (which only
    took effect on world load/reload, since sandbox vars are a fixed
    snapshot for the life of a save -- confirmed the hard way after the
    user reported the old slider not doing anything without a restart).

    This uses Project Zomboid's own PZAPI.ModOptions + GameSounds
    category-volume API instead -- the same mechanism ModernFirearmsSystem's
    own media/lua/client/EFK_Mod_Options.lua uses for its "Weapon Shot
    Volume"/"Weapon Reload Volume" sliders (read directly while patching
    that mod). It creates a real page under Options -> Mods, and
    GameSounds.getSoundsInCategory + sound:setUserVolume() apply live,
    per-player, with no restart.

    This only works for a mod's sounds when their sound scripts declare an
    exclusive `category` value vanilla doesn't already use for something
    else -- confirmed by grepping every vanilla media/scripts file for
    `category = X` and counting: "Item" (1521 uses) and "Object" (351
    uses) are shared with huge amounts of vanilla content, so scaling
    those categories would affect the whole game, not just this mod.
    "DJ", "Oldies" and "SFX", however, have zero vanilla usage and are
    exclusive to Lifestyle: Hobbies' own DJ Booth, Jukebox/genre-track and
    general equipment sound scripts respectively (confirmed the same way)
    -- safe to scale directly.

    Instruments and Effects_sounds_player.txt use the shared "Item"
    category, so they're NOT covered here; HARMONIE_LifestyleAudioTune_Hooks.lua
    still handles those individually, but now reads the same live
    multiplier this file sets (HARMONIE_LifestyleAudioTune_LiveMultiplier,
    declared in HARMONIE_LifestyleAudioTune_Volumes.lua) instead of a
    sandbox var, so everything moves together and updates live.

    Does NOT touch the Jukebox's own actual song playback -- that already
    has its own native, working right-click "Jukebox Volume" menu in
    Lifestyle itself (JukeboxContextMenu.lua), set via an explicit
    emitter:setVolume() call that overrides whatever category user-volume
    says. This slider still correctly covers the Jukebox's idle hum and
    turn-on/off/switch chimes (plain playSoundImpl/playSound, no override).

    Does NOT and cannot adjust hearing distance/range live -- confirmed
    (again) no Lua API exists for that; distance stays at this mod's
    static 25-tile override in the HARMONIE_AudioTune_*.txt sound scripts.
]]--

local LIVE_CATEGORIES = {"DJ", "Oldies", "SFX"}
HARMONIE_LAT = HARMONIE_LAT or {}
local LAT = HARMONIE_LAT
-- console.txt: "[HARMONIE_LAT][Options][SP|client|server]" lines
local function log(fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    local side = (isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")
    print("[HARMONIE_LAT][Options][" .. side .. "] " .. (ok and msg or tostring(fmt)))
end
local logSeen = {}
local function logOnce(key, fmt, ...)
    if logSeen[key] then return end
    logSeen[key] = true
    log(fmt, ...)
end

local function getStartingVolume()
    local sounds = GameSounds.getSoundsInCategory("DJ")
    if sounds and sounds:size() > 0 then
        local sound = sounds:get(0)
        if sound then return sound:getUserVolume() end
    end
    return 1.0
end

local function applyVolume(volume)
    HARMONIE_LifestyleAudioTune_LiveMultiplier = volume

    local counts = {}
    for _, category in ipairs(LIVE_CATEGORIES) do
        local sounds = GameSounds.getSoundsInCategory(category)
        counts[#counts + 1] = category .. "=" .. (sounds and sounds:size() or 0)
        if sounds then
            for i = 1, sounds:size() do
                local sound = sounds:get(i - 1)
                if sound then sound:setUserVolume(volume) end
            end
        end
    end

    GameSounds.saveINI()
    return table.concat(counts, ", ")
end

-- 1.0.1: per-sound groups. GameSound:setUserVolume is what the game's own
-- sound options use; it is applied whenever that sound plays on this client,
-- so it also covers OTHER players' instruments (the old hook only reached
-- the local player's own emitter).
local function addonSet()
    local set = {}
    for _, n in ipairs(HARMONIE_LifestyleAudioTune_AddonSongs or {}) do set[n] = true end
    return set
end

local function groupNames(which)
    local names, addon = {}, addonSet()
    if which == "songs" then
        for _, n in ipairs(HARMONIE_LifestyleAudioTune_AddonSongs or {}) do names[#names + 1] = n end
    else
        for n, _ in pairs(HARMONIE_LifestyleAudioTune_OriginalInstrumentVolumes or {}) do
            if not addon[n] then names[#names + 1] = n end
        end
        table.sort(names)
    end
    return names
end

local function findSound(name)
    if not (GameSounds and GameSounds.getSound) then return nil end
    local ok, sound = pcall(GameSounds.getSound, name)
    if ok and sound and sound.setUserVolume then return sound end
    return nil
end

-- 1.1.0: an admin may cap a group for the whole server (LAT.capFor);
-- the player's own wish is kept and the lower of the two is used.
local function capOf(which)
    return (LAT.capFor and LAT.capFor(which)) or 2
end

-- returns found, missing, the volume used
local function applyGroup(which, volume)
    local found, missing = 0, 0
    volume = math.min(tonumber(volume) or 1, capOf(which))
    for _, name in ipairs(groupNames(which)) do
        local sound = findSound(name)
        if sound then
            sound:setUserVolume(volume)
            HARMONIE_LifestyleAudioTune_PerSound[name] = true
            found = found + 1
        else
            missing = missing + 1
        end
    end
    return found, missing, volume
end

local function groupStart(which)
    for _, name in ipairs(groupNames(which)) do
        local sound = findSound(name)
        if sound and sound.getUserVolume then return sound:getUserVolume() end
    end
    return 1.0
end

local groupValue = {}
LAT.groupValue = groupValue
LAT.groupNames = groupNames
LAT.optSliders = LAT.optSliders or {}

local function addGroupSlider(options, which, id)
    local start = groupStart(which)
    groupValue[which] = start
    local f, m = applyGroup(which, start)
    log("%s: starting volume %.2f (%d sounds found, %d not loaded)", which, start, f, m)
    local slider = options:addSlider(id, getText("UI_options_HARMONIE_LAT_" .. id), 0, 2, 0.01,
        start, getText("UI_options_HARMONIE_LAT_" .. id .. "_tooltip"))
    LAT.optSliders[which] = slider
    slider.onChange = function(_, value) groupValue[which] = value; applyGroup(which, value) end
    slider.onChangeApply = function(_, value)
        groupValue[which] = value
        local found, missing = applyGroup(which, value)
        GameSounds.saveINI()
        log("%s volume applied: %.2f (%d sounds, %d not loaded)", which, value, found, missing)
    end
end

local function Init()
    local options = PZAPI.ModOptions:create("HARMONIE_LifestyleAudioTune", getText("UI_options_HARMONIE_LAT_title"))

    options:addTitle(getText("UI_options_HARMONIE_LAT_section"))
    options:addDescription(getText("UI_options_HARMONIE_LAT_desc"))

    local startingVolume = getStartingVolume()
    HARMONIE_LifestyleAudioTune_LiveMultiplier = startingVolume

    local volumeSlider = options:addSlider("volume", getText("UI_options_HARMONIE_LAT_volume"), 0, 2, 0.01,
        startingVolume, getText("UI_options_HARMONIE_LAT_volume_tooltip"))

    LAT.optSliders.volume = volumeSlider
    volumeSlider.onChange = function(_, value) applyVolume(value) end
    volumeSlider.onChangeApply = function(_, value)
        -- logged on Apply only (onChange fires for every slider step)
        log("volume applied: %.2f (sounds per category: %s)", value, applyVolume(value))
    end

    -- 1.0.1: separate live sliders for instruments (everyone) and the added songs
    if GameSounds and GameSounds.getSound then
        addGroupSlider(options, "instruments", "instruments")
        addGroupSlider(options, "songs", "songs")
    else
        log("GameSounds.getSound missing -- instrument / added-song sliders not made (main slider still scales your own playing)")
    end
    log("options page made, starting volume %.2f", startingVolume)
end

Init()

-- Sounds can be (re)loaded after the main menu; apply the group volumes again
-- once a game starts so every instrument sound has its per-sound volume.
local function reapplyOnGameStart()
    for which, value in pairs(groupValue) do
        local found, missing = applyGroup(which, value)
        log("game start: %s volume %.2f re-applied (%d sounds, %d not loaded)", which, value, found, missing)
    end
end
Events.OnGameStart.Add(reapplyOnGameStart)

-- 1.1.0: the LAT window uses the same settings as this page.
local function showOnPage(id, v)
    local sl = LAT.optSliders[id]
    if sl and sl.setValue then pcall(sl.setValue, sl, v) end
end
function LAT.mainValue() return HARMONIE_LifestyleAudioTune_LiveMultiplier or 1 end
function LAT.setMain(v, save)
    v = math.max(0, math.min(2, tonumber(v) or 1))
    local counts = applyVolume(v)
    showOnPage("volume", v)
    if save then log("window: main volume %.2f (%s)", v, counts) end
end
function LAT.setGroup(which, v, save)
    v = math.max(0, math.min(2, tonumber(v) or 1))
    groupValue[which] = v
    local found, missing, used = applyGroup(which, v)
    showOnPage(which, v)
    if save then
        GameSounds.saveINI()
        log("window: %s volume %.2f, used %.2f (%d sounds, %d not loaded)", which, v, used, found, missing)
    end
    return used
end
function LAT.usedVolume(which)
    return math.min(groupValue[which] or 1, capOf(which))
end
function LAT.reapplyVolumes(why)
    for which, value in pairs(groupValue) do
        local found, missing, used = applyGroup(which, value)
        log("%s: %s volume %.2f, used %.2f (%d sounds, %d not loaded)", tostring(why), which, value, used, found, missing)
    end
end
