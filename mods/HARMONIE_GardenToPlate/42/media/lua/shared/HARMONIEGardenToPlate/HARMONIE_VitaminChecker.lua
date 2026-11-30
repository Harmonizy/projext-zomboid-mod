--[[
    HARMONIE - From Garden to Plate
    Periodic self-check, every 10 REAL seconds (getTimestampMs-based, so
    it's not affected by game-speed multipliers or pause), that keeps the
    critical-effect system honest without waiting for the next in-game
    day. Specifically corrects:

      1. A vitamin that just crossed into Critical gets its penalty
         applied within seconds, instead of whenever the next calendar
         day happens to roll over (which could be a long real-world wait
         at a high game-speed multiplier, or short at 1x -- either way,
         not responsive).
      2. A vitamin whose banked pause days (HARMONIE_VitaminData.lua's
         GetPauseDays -- gained from eating, or from this mod's own
         crafted Multivitamin pill via HARMONIE_PillsHook.lua) just ran
         out resumes its penalty right away if still afflicted, instead
         of silently staying quiet until the next day tick.
      3. The "afflicted" flag itself catches up to Reserve climbing back
         above Sufficient just as quickly (VitData.RefreshAffliction),
         instead of lagging up to a full day behind the real Reserve
         value -- and the character says an in-character "feeling
         better" line the moment that happens (VitEffects.SayRecovered),
         capped at one per character per tick.
      4. Once every Config.symptomReminderHours game hours (default 6,
         sandbox/admin-adjustable), if the character has at least one
         vitamin currently Critical (and not pause-day-shielded), says
         ONE random one of their symptom lines (VitEffects.
         MaybeSaySymptomReminder) -- entirely decoupled from the effect
         maintenance below, specifically so several vitamins crossing
         into Critical on the same day don't all say their line back to
         back.
      5. Every vitamin applies its own direct stat penalty (see
         HARMONIE_VitaminEffects.lua's header for the full mapping and
         API citations): A night blindness (0.13.2; was an Intoxication floor), B Stress
         floor, C a random Head-scratch check (its own 1-game-hour block,
         separate from the 6-hour symptom block above), D muscle-strain
         (Stiffness) floor on every body part, E unhappiness floor, K a
         flat -10 overall-health ceiling -- plus the universal
         per-affliction Endurance ceiling (MaintainEnduranceCap).
      6. Every vitamin also gets a permanent console.txt confirmation
         (VitEffects.LogEffectStateChange) the moment its Critical-band
         effect actually gets applied/cleared -- fires once per
         transition, not every tick.
      7. Once per character (idempotent, a no-op after the first pass),
         VitEffects.MigrateAwayFromRealTraits revokes any real vanilla
         CharacterTrait an EARLIER version of this mod granted, so a save
         upgrading from that design doesn't end up with a trait
         permanently stuck on the character now that nothing maintains it
         anymore.

    Effect APPLICATION timing lives here, not in HARMONIE_VitaminDecay.lua's
    daily tick -- that file only owns the day-based Reserve decay /
    pauseDays / afflictedDays bookkeeping. Every vitamin's effect is a
    continuous, idempotent re-enforcement (no once-per-day dose), so
    there's no "already applied today" state to track here -- every
    Maintain*/MaybeTrigger* function is safe to call every single tick.
]]--

require "HARMONIEGardenToPlate/HARMONIE_VitaminConfig"
require "HARMONIEGardenToPlate/HARMONIE_VitaminData"
require "HARMONIEGardenToPlate/HARMONIE_VitaminEffects"
require "HARMONIEGardenToPlate/HARMONIE_VitaminRest"

local CHECK_INTERVAL_MS = 10000
local lastCheckMs = 0

-- worldAgeHours is a continuously-running hour count since world start;
-- dividing by Config.symptomReminderHours (sandbox/admin-adjustable, see
-- HARMONIE_VitaminConfig.lua) gives a number that increments exactly
-- once per that many game hours, for the symptom-reminder dialogue
-- (VitEffects.MaybeSaySymptomReminder). Read fresh every call (not
-- cached) so an admin changing the interval live takes effect
-- immediately, same as every other sandbox-backed value here.
local function getSymptomBlockIndex()
    local hours = HARMONIE_GTP.Config.symptomReminderHours
    if not hours or hours <= 0 then hours = 6 end
    return math.floor(getGameTime():getWorldAgeHours() / hours)
end

-- Same worldAgeHours source as above, fixed 1-game-hour granularity (not
-- sandbox-adjustable, unlike the symptom block) -- see
-- HARMONIE_VitaminEffects.lua's MaybeTriggerScratch. Tracked in its own
-- ModData field (VitData.GetLastScratchBlock) so it never interferes with
-- the 6-hour symptom block above.
local function getScratchBlockIndex()
    return math.floor(getGameTime():getWorldAgeHours())
end

--[[
    0.13.1 (owner: "การลด endurance ของวิตามินเด้งขึ้นลง มันปรับไปจุดที่ควรเป็น แล้วก็
    เด้งกลับมาจุดปัจจุบันก่อนลด ใน MP"): the effects that set a character
    stat (Endurance, Stress, Unhappiness, Intoxication, Stiffness, overall
    health) run where the stat really lives -- in single player on this
    machine, in multiplayer on the server, every 10 s for every online
    player, from the vitamins the client already sends there
    (VitData "sync"). The client in MP no longer touches them.
]]--
local STAT_EFFECTS = { "MaintainDrunkFloor", "MaintainStressFloor", "MaintainMuscleStrain",
    "MaintainUnhappinessFloor", "MaintainKHealthCap", "MaintainEnduranceCap", "MaintainRestBuffs" }

local function applyStatEffects(character)
    for _, fn in ipairs(STAT_EFFECTS) do
        local ok, err = pcall(HARMONIE_GTP.VitEffects[fn], character)
        if not ok and HARMONIE_GTP.LogOnce then
            HARMONIE_GTP.LogOnce("statfx:" .. fn, "Checker", "%s FAILED: %s", fn, tostring(err))
        end
    end
end
HARMONIE_GTP.ApplyVitaminStatEffects = applyStatEffects

local function checkCharacter(character, symptomBlock, scratchBlock)
    HARMONIE_GTP.VitEffects.MigrateAwayFromRealTraits(character)

    -- At most one "feeling better" line per character per tick, even if
    -- several vitamins recover in the same 10 seconds (e.g. right after
    -- a big varied meal) -- see VitEffects.SayRecovered.
    local recoveredAlready = false

    for _, vit in ipairs(HARMONIE_GTP.Vitamins) do
        local justRecovered = HARMONIE_GTP.VitData.RefreshAffliction(character, vit)
        if justRecovered and not recoveredAlready then
            HARMONIE_GTP.VitEffects.SayRecovered(character)
            recoveredAlready = true
        end

        HARMONIE_GTP.VitEffects.LogEffectStateChange(character, vit)
    end

    HARMONIE_GTP.VitEffects.MaybeTriggerScratch(character, scratchBlock)
    -- the stat floors / caps: here in single player only. In multiplayer the
    -- server owns these stats and runs them itself (serverTick below) -- set
    -- here, they were put back by the server's next sync, so Endurance
    -- jumped down to the cap and back up again over and over.
    if not (isClient and isClient()) then applyStatEffects(character) end

    HARMONIE_GTP.VitEffects.MaybeSaySymptomReminder(character, symptomBlock)
end

local function onCheckerTick()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastCheckMs < CHECK_INTERVAL_MS then return end
    lastCheckMs = now

    HARMONIE_GTP.RefreshFromSandbox()
    local symptomBlock = getSymptomBlockIndex()
    local scratchBlock = getScratchBlockIndex()

    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then
            checkCharacter(player, symptomBlock, scratchBlock)
        end
    end
end

Events.OnTick.Add(onCheckerTick)

-- multiplayer server: the stat effects for every online player
local lastServerMs = 0
local serverPlayersLogged = {}
local function serverTick()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastServerMs < CHECK_INTERVAL_MS then return end
    lastServerMs = now
    HARMONIE_GTP.RefreshFromSandbox()
    local online = getOnlinePlayers and getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do
        local p = online:get(i)
        if p and not p:isDead() then
            local md = p:getModData()
            -- nothing until that player's client has sent its vitamins
            if type(md.HARMONIE_Vitamins) == "table" then
                applyStatEffects(p)
                local name = tostring(p:getUsername())
                if not serverPlayersLogged[name] then
                    serverPlayersLogged[name] = true
                    if HARMONIE_GTP.Log then HARMONIE_GTP.Log("Checker", "server now keeps %s's vitamin stat effects (Endurance cap etc.)", name) end
                end
            end
        end
    end
end
if isServer and isServer() then
    Events.OnTick.Add(serverTick)
    if HARMONIE_GTP.Log then HARMONIE_GTP.Log("Checker", "multiplayer server: vitamin stat effects run here every %d s", CHECK_INTERVAL_MS / 1000) end
end
