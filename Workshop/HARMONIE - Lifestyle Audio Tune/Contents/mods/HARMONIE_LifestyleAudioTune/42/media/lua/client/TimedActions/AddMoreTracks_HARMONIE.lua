--[[
    Registers this mod's added songs into Lifestyle: Hobbies' own instrument
    track lists (require "TimedActions/Play<Instrument>Tracks", entries
    {level, sound, length, name}) -- Lifestyle's addon extension point.

    1.1.0: one table (SONGS) instead of a line per instrument, and every
    entry added is remembered in HARMONIE_LAT.tracks so the LAT window can
    list a song's instruments and an admin can switch a song off for the
    whole server (HARMONIE_LAT.applyTrackSwitches takes the entries out of
    / back into Lifestyle's lists).
]]--

HARMONIE_LAT = HARMONIE_LAT or {}
local LAT = HARMONIE_LAT

-- console.txt: "[HARMONIE_LAT][Tracks][SP|client|server]" lines
local function log(fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    local side = (isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")
    print("[HARMONIE_LAT][Tracks][" .. side .. "] " .. (ok and msg or tostring(fmt)))
end

-- instrument id -> Lifestyle module name
LAT.INSTRUMENTS = {
    GuitarElectric = "TimedActions/PlayGuitarElectricTracks",
    GuitarElectricBass = "TimedActions/PlayGuitarElectricBassTracks",
    GuitarAcoustic = "TimedActions/PlayGuitarAcousticTracks",
    Saxophone = "TimedActions/PlaySaxophoneTracks",
    Trumpet = "TimedActions/PlayTrumpetTracks",
    Keytar = "TimedActions/PlayKeytarTracks",
    Harmonica = "TimedActions/PlayHarmonicaTracks",
    Flute = "TimedActions/PlayFluteTracks",
    Violin = "TimedActions/PlayViolinTracks",
    -- piano AND organ read this one (Lifestyle PlayInstrumentTraining:
    -- "Instruments/Tracks/" for Piano / Organ, read 2026-12-19)
    Piano = "Instruments/Tracks/PlayPianoTracks",
}
LAT.INSTRUMENT_ORDER = { "GuitarElectric", "GuitarElectricBass", "GuitarAcoustic", "Saxophone", "Trumpet", "Keytar", "Harmonica", "Flute", "Violin", "Piano" }

-- the songs: sound name, length (s), name shown in Lifestyle's list, instruments
LAT.SONGS = {
    { sound = "JoJo_SonoChiNoSadame", length = 92, name = "JoJo: Sono Chi no Sadame (Phantom Blood/Battle Tendency OP)",
      inst = { "GuitarElectric", "Saxophone", "Trumpet" } },
    { sound = "JoJo_BloodyStream", length = 90, name = "JoJo: Bloody Stream (Stardust Crusaders OP1)",
      inst = { "GuitarElectricBass", "Saxophone", "Trumpet" } },
    { sound = "JoJo_FightingGold", length = 253, name = "JoJo: Fighting Gold (Golden Wind OP1)",
      inst = { "GuitarElectric", "GuitarElectricBass", "Keytar" } },
    { sound = "JoJo_GiornosTheme", length = 296, name = "JoJo: Giorno's Theme (Golden Wind OP2)",
      inst = { "Saxophone", "Keytar" } },
    { sound = "HeMan_HEYYEYAAEYAAAEYAEYAA", length = 127, name = "HEYYEYAAEYAAAEYAEYAA",
      inst = { "Keytar", "Harmonica", "Flute" } },
    { sound = "Bothnia_SomedayIllWait", length = 193, name = "Bothnia - Someday I'll Wait",
      inst = { "GuitarAcoustic" } },
    { sound = "VioletteWautier_WannaBeYours", length = 230, name = "Violette Wautier - Wanna Be Yours",
      inst = { "Keytar" } },
    { sound = "HSR_WhattheRippleSees", length = 259, name = "Honkai: Star Rail - What the Ripple Sees",
      inst = { "Violin" } },
    -- 1.1.0 (owner): lead + rhythm electric guitar, bass, drums -> Lifestyle
    -- has no drum kit, so electric guitar + bass
    { sound = "SleepingSheep_Fong", length = 320, name = "Sleeping Sheep - Fong",
      inst = { "GuitarElectric", "GuitarElectricBass" } },
    -- owner: electric lead / rhythm, bass, drums, acoustic, slide guitar,
    -- piano, organ, tambourine -> electric (lead, rhythm, slide), bass,
    -- acoustic, piano (Lifestyle's piano and organ share one list), keytar too
    -- (no drums / tambourine in Lifestyle)
    { sound = "DerekDominos_Layla", length = 423, name = "Derek and the Dominos - Layla",
      inst = { "GuitarElectric", "GuitarElectricBass", "GuitarAcoustic", "Keytar", "Piano" } },
}

LAT.lists = LAT.lists or {}   -- instrument id -> Lifestyle's list table
LAT.tracks = LAT.tracks or {} -- { song, inst, entry, inList }

local function listOf(inst)
    if LAT.lists[inst] ~= nil then return LAT.lists[inst] or nil end
    local ok, v = pcall(require, LAT.INSTRUMENTS[inst])
    if not ok or type(v) ~= "table" then
        log("require %s failed: %s -- no %s songs added", tostring(LAT.INSTRUMENTS[inst]), tostring(v), inst)
        LAT.lists[inst] = false
        return nil
    end
    LAT.lists[inst] = v
    return v
end

local function listHas(list, entry)
    for i = 1, #list do if list[i] == entry then return i end end
    return nil
end

local added, missing = 0, 0
if #LAT.tracks == 0 then
    for _, song in ipairs(LAT.SONGS) do
        for _, inst in ipairs(song.inst) do
            local list = listOf(inst)
            if list then
                -- level 0: learnable from the start. Lifestyle B42 plays only
                -- LEARNED songs (player modData <Instrument>LearnedTracks, a copy
                -- of the entry, learned in practice / training); isaddon 1 =
                -- its add-on icon in the song menu.
                local entry = { level = 0, sound = song.sound, length = song.length, name = song.name, isaddon = 1 }
                table.insert(list, entry)
                LAT.tracks[#LAT.tracks + 1] = { song = song.sound, inst = inst, entry = entry, inList = true }
                added = added + 1
            else
                missing = missing + 1
            end
        end
    end
    log("added %d extra instrument tracks for %d songs (%d skipped)", added, #LAT.SONGS, missing)
end

-- off = { [sound] = true }: take those songs out of Lifestyle's lists, put
-- the others back. Called when the server's switches arrive / change.
function LAT.applyTrackSwitches(off)
    off = off or {}
    local outN, inN = 0, 0
    for _, t in ipairs(LAT.tracks) do
        local list = LAT.lists[t.inst]
        if list then
            local at = listHas(list, t.entry)
            if off[t.song] then
                if at then table.remove(list, at); outN = outN + 1 end
                t.inList = false
            else
                if not at then table.insert(list, t.entry); inN = inN + 1 end
                t.inList = true
            end
        end
    end
    if outN > 0 or inN > 0 then log("song switches: %d tracks taken out, %d put back", outN, inN) end
end

function LAT.songInfo(sound)
    for _, s in ipairs(LAT.SONGS) do if s.sound == sound then return s end end
    return nil
end
