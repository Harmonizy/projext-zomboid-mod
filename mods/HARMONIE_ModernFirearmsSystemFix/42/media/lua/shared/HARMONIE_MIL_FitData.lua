--[[
    HARMONIE - Mercenary Is Life: Fitness 2.0 data and rules (shared, pure Lua).

    Owner, 2026-12-10 ("HARMONIE Fitness 2.0 -- Muscle Targeting, Posture
    Control & XP Rotation"): the POSTURE decides which muscles get the XP.
    40 muscle targets (M01..M40), each with its own XP cap per recovery
    cycle, cooldown and fatigue; a shared fatigue per muscle group; levels
    0..10 from permanent XP; exercises with an activation profile that the
    posture controls bend; XP that a muscle can not take (cap / cooldown) is
    LOST, never moved to another one (sandbox MuscleXPOverflow can allow it).

    Everything here is data + math with no game calls except the sandbox
    read, so the server (authority) and the client (what the window shows)
    use the same rules, and the lupa tests can run it.

    Times are ABSOLUTE game hours (getWorldAgeHours), so a cooldown keeps
    running while the player is away.

    All numbers (XP, weights, caps, cooldowns, bonuses) are game-design values
    from the owner's document -- not measured muscle activity.
]]--

HMLFit = HMLFit or {}
local F = HMLFit
F.VERSION = 1
F.NET = "HARMONIE_MIL"
F.SANDBOX = "HARMONIE_ModernFirearmsSystemFix"

-- ----------------------------------------------------------------- sandbox
F.DEFAULTS = {
    DetailedMuscleSystem = true, PostureEditorEnabled = true, MuscleTargetingEnabled = true,
    MuscleCooldownEnabled = true, MuscleXPCapEnabled = true, SharedMuscleFatigueEnabled = true,
    MuscleXPOverflow = false, MuscleXPOnCooldown = 0, MuscleXPMultiplier = 1.0,
    MuscleXPCapMultiplier = 1.0, MuscleCooldownMultiplier = 1.0,
    LargeMuscleCooldownHours = 8, MediumMuscleCooldownHours = 6, SmallMuscleCooldownHours = 4,
    StabilizerCooldownHours = 3, EnduranceDrainMultiplier = 1.0, PostureDifficultyMultiplier = 1.0,
    PostureDriftEnabled = true, MusclePermanentBonusEnabled = true, MuscleRecommendationEnabled = true,
    SaveCustomPostures = true, UnlimitedWorkoutDuration = true,
    VanillaXPEfficiency = 1.7, StiffnessMultiplier = 1.0,
}
function F.sv(name)
    local sv = SandboxVars and SandboxVars[F.SANDBOX]
    local v = sv and sv[name]
    if v == nil then return F.DEFAULTS[name] end
    return v
end
function F.on(name) return F.sv(name) == true end
function F.num(name) return tonumber(F.sv(name)) or tonumber(F.DEFAULTS[name]) or 0 end

-- ----------------------------------------------------------------- the game's own exercise (the yardstick)
-- Owner 2026-12-11: "more efficient than vanilla when done fully in the same
-- time". Read from the game (42.20.2): Fitness.incStats gives a push-up
-- 6 Strength XP (arms 4 + chest 2, x xpMod 1; the level bonus there is an
-- integer division that is always 0), Fitness.reduceEndurance takes 0.015
-- endurance a rep (x1.3 for the heavy ones), ISFitnessAction.serverStart
-- loops a push-up every 1.3 real seconds, and the exercise stops at the
-- endurance moodle 3 (endurance under 0.25). The push-up is the game's best
-- XP per endurance (400; burpees 410 split over both skills, curls 369,
-- squats 267, sit-ups 133) and endurance is what limits training in real
-- time -- resting takes longer than the set.
-- Here every exercise spends endurance as fast as a push-up per second
-- (x its cost, 1 = a push-up), so a full set lasts as long as a vanilla one,
-- and gives VanillaXPEfficiency x the push-up's XP for that time when every
-- rep is perfect, split between Strength and Fitness by the exercise.
F.VANILLA_XP_PER_SEC = 6 / 1.3
F.VANILLA_END_PER_SEC = 0.015 / 1.3
F.VANILLA_STOP_ENDURANCE = 0.25
F.REF_REP_SEC = 2.6           -- one rep at the Normal tempo (1.6 s down + 1.0 s up) = scale 1
F.HOLD_UNIT_SEC = 10          -- a hold's base XP is per 10 s
F.REP_MAX_SEC = 5.5           -- a rep never counts for more than this (Slow tempo 5 s + a little)
-- STIFFNESS like the game's own exercise (owner 2026-12-11). The game adds
-- "future stiffness" with Fitness.incFutureStiffness() once per rep: a timer
-- of 12 game hours on each body area the exercise uses (arms / legs / chest /
-- abs), then +2.5 stiffness on those parts every 10 game minutes for as long
-- as it piled up (less with regularity, more when tired). We call the SAME
-- game functions (HMLFitServer.addStiffness), once per 0.015 endurance spent
-- (0.0195 for the heavy ones) -- what one vanilla rep costs -- so a set as
-- tiring as a vanilla set leaves the same aches. The game's exercise type
-- decides the areas: the exercise's animation, or STIFF_TYPE when the
-- animation is on the wrong body part.
F.STIFF_TYPE = {
    YRaise = "pushups", TRaise = "pushups", WRaise = "pushups", ReverseSnowAngel = "pushups", ReverseFly = "pushups",
    GluteBridge = "squats", SideLegRaise = "squats", HipAdduction = "squats",
}
F.VANILLA_AREAS = { squats = "legs", situp = "abs", pushups = "arms,chest", burpees = "legs,arms,chest",
    barbellcurl = "arms,chest", dumbbellpress = "arms", bicepscurl = "arms" }
F.VANILLA_HEAVY = { burpees = true, barbellcurl = true, dumbbellpress = true, bicepscurl = true }
function F.stiffTypeOf(exId)
    local e = F.EXERCISE and F.EXERCISE[exId]
    if not e then return nil end
    return F.STIFF_TYPE[exId] or e.anim
end
-- endurance one vanilla rep of that type costs = one stiffness step
function F.stiffStepOf(ty) return F.VANILLA_HEAVY[ty] and 0.0195 or 0.015 end

-- real seconds a rep / hold slice of this scale stands for
function F.secondsOf(exId, scale)
    local e = F.EXERCISE and F.EXERCISE[exId]
    local unit = (e and e.kind == "hold") and F.HOLD_UNIT_SEC or F.REF_REP_SEC
    return math.max(0, tonumber(scale) or 1) * unit
end

-- ----------------------------------------------------------------- muscles
-- class: L large 150 / M medium 100 / S small 75 / T stabilizer 60 (cap per
-- cycle); cap = a muscle's own cap when the document gave one
F.CLASS = {
    L = { cap = 150, hours = "LargeMuscleCooldownHours" },
    M = { cap = 100, hours = "MediumMuscleCooldownHours" },
    S = { cap = 75, hours = "SmallMuscleCooldownHours" },
    T = { cap = 60, hours = "StabilizerCooldownHours" },
}
F.MUSCLES = {
    { id = "M01", name = "UpperChest", group = "Chest", class = "M", cap = 120 },
    { id = "M02", name = "MiddleChest", group = "Chest", class = "L" },
    { id = "M03", name = "LowerChest", group = "Chest", class = "M", cap = 120 },
    { id = "M04", name = "SerratusAnterior", group = "Shoulders", class = "T" },
    { id = "M05", name = "AnteriorDeltoid", group = "Shoulders", class = "M" },
    { id = "M06", name = "LateralDeltoid", group = "Shoulders", class = "M" },
    { id = "M07", name = "PosteriorDeltoid", group = "Shoulders", class = "M" },
    { id = "M08", name = "UpperTrapezius", group = "Back", class = "M" },
    { id = "M09", name = "MiddleTrapezius", group = "Back", class = "M" },
    { id = "M10", name = "LowerTrapezius", group = "Back", class = "S" },
    { id = "M11", name = "LatissimusDorsi", group = "Back", class = "L" },
    { id = "M12", name = "Rhomboids", group = "Back", class = "M" },
    { id = "M13", name = "ErectorSpinae", group = "Back", class = "M" },
    { id = "M14", name = "RotatorCuff", group = "Shoulders", class = "T" },
    { id = "M15", name = "BicepsLong", group = "Biceps", class = "M" },
    { id = "M16", name = "BicepsShort", group = "Biceps", class = "M" },
    { id = "M17", name = "Brachialis", group = "Biceps", class = "S" },
    { id = "M18", name = "TricepsLong", group = "Triceps", class = "M" },
    { id = "M19", name = "TricepsLateral", group = "Triceps", class = "M" },
    { id = "M20", name = "TricepsMedial", group = "Triceps", class = "S" },
    { id = "M21", name = "ForearmFlexors", group = "Forearms", class = "S" },
    { id = "M22", name = "ForearmExtensors", group = "Forearms", class = "S" },
    { id = "M23", name = "UpperAbs", group = "Abs", class = "M" },
    { id = "M24", name = "LowerAbs", group = "Abs", class = "M" },
    { id = "M25", name = "ExternalObliques", group = "Abs", class = "M" },
    { id = "M26", name = "InternalObliques", group = "Abs", class = "S" },
    { id = "M27", name = "TransversusAbdominis", group = "Abs", class = "T" },
    { id = "M28", name = "GluteusMaximus", group = "Glutes", class = "L" },
    { id = "M29", name = "GluteusMedius", group = "Glutes", class = "M" },
    { id = "M30", name = "GluteusMinimus", group = "Glutes", class = "S" },
    { id = "M31", name = "RectusFemoris", group = "Quads", class = "L" },
    { id = "M32", name = "VastusLateralis", group = "Quads", class = "L" },
    { id = "M33", name = "VastusMedialis", group = "Quads", class = "M" },
    { id = "M34", name = "VastusIntermedius", group = "Quads", class = "M" },
    { id = "M35", name = "BicepsFemoris", group = "Hamstrings", class = "L" },
    { id = "M36", name = "MedialHamstrings", group = "Hamstrings", class = "M" },
    { id = "M37", name = "HipAdductors", group = "Adductors", class = "M" },
    { id = "M38", name = "Gastrocnemius", group = "Calves", class = "M" },
    { id = "M39", name = "Soleus", group = "Calves", class = "S" },
    { id = "M40", name = "TibialisAnterior", group = "Tibialis", class = "S" },
}
F.MUSCLE = {}
for i, m in ipairs(F.MUSCLES) do m.index = i; F.MUSCLE[m.id] = m end

-- the groups (shared fatigue) and the body areas of the window
F.GROUPS = { "Chest", "Shoulders", "Back", "Biceps", "Triceps", "Forearms", "Abs", "Glutes", "Quads", "Hamstrings", "Adductors", "Calves", "Tibialis" }
F.AREAS = {
    { id = "chest", groups = { "Chest", "Shoulders" } },
    { id = "back", groups = { "Back" } },
    { id = "arms", groups = { "Biceps", "Triceps", "Forearms" } },
    { id = "core", groups = { "Abs" } },
    { id = "legs", groups = { "Glutes", "Quads", "Hamstrings", "Adductors", "Calves", "Tibialis" } },
}

function F.capOf(id)
    local m = F.MUSCLE[id]
    if not m then return 0 end
    local base = m.cap or F.CLASS[m.class].cap
    return base * math.max(0.05, F.num("MuscleXPCapMultiplier"))
end
function F.cooldownHoursOf(id)
    local m = F.MUSCLE[id]
    if not m then return 0 end
    return math.max(0, F.num(F.CLASS[m.class].hours)) * math.max(0, F.num("MuscleCooldownMultiplier"))
end

-- ----------------------------------------------------------------- levels
-- cumulative permanent XP for level 1..10 (the document's table)
F.LEVEL_XP = { 100, 300, 600, 1050, 1650, 2400, 3400, 4600, 6100, 8100 }
function F.levelOf(perm)
    perm = tonumber(perm) or 0
    local lv = 0
    for i, need in ipairs(F.LEVEL_XP) do if perm >= need then lv = i end end
    return lv
end
-- -> level, xp into this level, xp this level needs (nil at 10)
function F.levelProgress(perm)
    perm = tonumber(perm) or 0
    local lv = F.levelOf(perm)
    if lv >= #F.LEVEL_XP then return lv, 0, nil end
    local from = lv == 0 and 0 or F.LEVEL_XP[lv]
    return lv, perm - from, F.LEVEL_XP[lv + 1] - from
end

-- ----------------------------------------------------------------- permanent bonuses (12.1)
-- the bonus of a group at full level, what it does (`kind`, read by the server
-- tick / the exercise cost) and the groups it is averaged over (weights = caps)
F.BONUS = {
    { id = "chest", groups = { "Chest" }, max = 0.10, kind = "push" },
    { id = "shoulders", groups = { "Shoulders" }, max = 0.08, kind = "arms" },
    { id = "back", groups = { "Back" }, max = 0.10, kind = "load" },
    { id = "biceps", groups = { "Biceps" }, max = 0.08, kind = "pull" },
    { id = "triceps", groups = { "Triceps" }, max = 0.08, kind = "push" },
    { id = "forearms", groups = { "Forearms" }, max = 0.08, kind = "arms" },
    { id = "abs", groups = { "Abs" }, max = 0.08, kind = "core" },
    { id = "glutes", groups = { "Glutes", "Adductors" }, max = 0.06, kind = "move" },
    { id = "quads", groups = { "Quads" }, max = 0.08, kind = "run" },
    { id = "hamstrings", groups = { "Hamstrings" }, max = 0.06, kind = "move" },
    { id = "calves", groups = { "Calves" }, max = 0.05, kind = "walk" },
    { id = "tibialis", groups = { "Tibialis" }, max = 0.05, kind = "walk" },
}
-- weighted average level (0..10) of the muscles of some groups
function F.groupLevel(state, groups)
    local set = {}
    for _, g in ipairs(groups) do set[g] = true end
    local sum, w = 0, 0
    for _, m in ipairs(F.MUSCLES) do
        if set[m.group] then
            local cap = m.cap or F.CLASS[m.class].cap
            local e = state and state.m and state.m[m.id]
            sum = sum + F.levelOf(e and e.p or 0) * cap
            w = w + cap
        end
    end
    return w > 0 and sum / w or 0
end
function F.bonus(state, id)
    if not F.on("MusclePermanentBonusEnabled") then return 0 end
    for _, b in ipairs(F.BONUS) do
        if b.id == id then return b.max * F.groupLevel(state, b.groups) / 10 end
    end
    return 0
end

-- ----------------------------------------------------------------- posture controls
-- a control is a 0..1 value (0.5 = neutral). `view` = where its green handle
-- sits in the editor (front / side) and what moving it means.
F.CONTROLS = {
    HandWidth = { view = "front" }, HandPosition = { view = "side" }, ElbowAlignment = { view = "front" },
    ShoulderAlignment = { view = "side" }, TorsoAngle = { view = "side" }, HipPosition = { view = "side" },
    KneeAngle = { view = "side" }, FootWidth = { view = "front" }, FootPosition = { view = "side" },
    CoreBrace = { view = "side" }, ArmAngle = { view = "front" }, WristTurn = { view = "front" },
}
-- the controls of each family: ideal range + how the activation bends
-- (shift = RELATIVE change of that muscle's weight at the slider's end:
-- +0.4 = up to 40 % more at 1, 40 % less at 0; only muscles the exercise
-- already uses can change -- a posture never makes an unrelated muscle work)
F.FAMILY = {
    push = {
        { id = "HandWidth", ideal = { 0.25, 0.80 }, shift = { M02 = 0.35, M01 = 0.10, M18 = -0.45, M19 = -0.40, M20 = -0.40 } },
        { id = "TorsoAngle", ideal = { 0.15, 0.85 }, shift = { M01 = 0.55, M05 = 0.40, M03 = -0.60 } },
        { id = "ElbowAlignment", ideal = { 0.20, 0.65 }, shift = { M02 = 0.20, M05 = 0.25, M18 = -0.30, M19 = -0.30, M20 = -0.25 } },
        { id = "CoreBrace", ideal = { 0.40, 0.95 }, shift = { M27 = 0.60, M04 = 0.20 } },
    },
    prone = {
        { id = "ArmAngle", ideal = { 0.10, 0.90 }, shift = { M10 = 0.50, M14 = 0.20, M09 = -0.30, M07 = -0.30 } },
        { id = "ShoulderAlignment", ideal = { 0.40, 0.90 }, shift = { M12 = 0.45, M09 = 0.25, M08 = -0.50 } },
        { id = "CoreBrace", ideal = { 0.35, 0.95 }, shift = { M13 = 0.30 } },
    },
    armres = {
        { id = "ElbowAlignment", ideal = { 0.25, 0.75 }, shift = { M18 = 0.30, M15 = 0.20, M06 = 0.20, M05 = -0.20 } },
        { id = "WristTurn", ideal = { 0.10, 0.90 }, shift = { M15 = 0.40, M16 = 0.35, M17 = -0.40, M22 = -0.50, M21 = 0.30 } },
        { id = "ShoulderAlignment", ideal = { 0.35, 0.85 }, shift = { M14 = 0.30, M08 = -0.40 } },
    },
    core = {
        { id = "TorsoAngle", ideal = { 0.20, 0.80 }, shift = { M23 = 0.50, M24 = -0.40 } },
        { id = "HipPosition", ideal = { 0.25, 0.85 }, shift = { M24 = 0.50, M31 = -0.50, M23 = -0.20 } },
        { id = "CoreBrace", ideal = { 0.40, 0.95 }, shift = { M27 = 0.60, M26 = 0.20 } },
    },
    squat = {
        { id = "FootWidth", ideal = { 0.15, 0.90 }, shift = { M37 = 0.70, M28 = 0.25, M29 = 0.20, M31 = -0.30, M32 = -0.20 } },
        { id = "KneeAngle", ideal = { 0.35, 0.90 }, shift = { M28 = 0.40, M34 = 0.20, M33 = 0.20, M38 = -0.30 } },
        { id = "TorsoAngle", ideal = { 0.15, 0.60 }, shift = { M28 = 0.30, M13 = 0.50, M35 = 0.30, M31 = -0.35 } },
        { id = "CoreBrace", ideal = { 0.40, 0.95 }, shift = { M27 = 0.60, M13 = -0.20 } },
    },
    hinge = {
        { id = "KneeAngle", ideal = { 0.15, 0.70 }, shift = { M28 = 0.40, M35 = -0.35, M36 = -0.30 } },
        { id = "HipPosition", ideal = { 0.30, 0.90 }, shift = { M28 = 0.35, M13 = -0.30 } },
        { id = "CoreBrace", ideal = { 0.40, 0.95 }, shift = { M27 = 0.60, M13 = -0.20 } },
    },
    calf = {
        { id = "KneeAngle", ideal = { 0.00, 1.00 }, shift = { M39 = 0.80, M38 = -0.60 } },
        { id = "FootPosition", ideal = { 0.20, 0.80 }, shift = { M40 = 0.30, M38 = 0.10 } },
    },
    hold = {
        { id = "HipPosition", ideal = { 0.35, 0.75 }, shift = { M28 = 0.30, M24 = 0.30, M13 = -0.20 } },
        { id = "CoreBrace", ideal = { 0.45, 1.00 }, shift = { M27 = 0.60, M26 = 0.20 } },
    },
    side = {
        { id = "HipPosition", ideal = { 0.30, 0.80 }, shift = { M29 = 0.40, M30 = 0.30, M25 = -0.20 } },
        { id = "FootPosition", ideal = { 0.20, 0.80 }, shift = { M37 = 0.30, M30 = 0.20 } },
        { id = "CoreBrace", ideal = { 0.40, 0.95 }, shift = { M27 = 0.50 } },
    },
}

-- ----------------------------------------------------------------- exercises
-- kind: reps (F03/F04 + F05), hold (F02 + F06, XP per second) or selfres
-- (two force bars, section 10). anim = the game's fitness animation used for
-- the character (FitnessExercises type). base = XP budget per full rep (per 10 s
-- for holds); sf / ff = share turned into Strength / Fitness XP; cost =
-- endurance per rep relative to a push-up; act = activation weights.
local E = {}
local function ex(id, area, fam, kind, anim, base, sf, ff, cost, act, primary)
    E[#E + 1] = { id = id, area = area, family = fam, kind = kind, anim = anim, base = base,
        sf = sf, ff = ff, cost = cost, act = act, primary = primary }
end
-- chest and shoulders
ex("PushUp", "chest", "push", "reps", "pushups", 10, 0.7, 0.3, 1.0,
    { M01 = 0.20, M02 = 0.35, M03 = 0.15, M05 = 0.10, M18 = 0.05, M19 = 0.06, M20 = 0.04, M04 = 0.03, M27 = 0.02 }, "Chest")
ex("DeclinePushUp", "chest", "push", "reps", "pushups", 11, 0.7, 0.3, 1.15,
    { M01 = 0.35, M05 = 0.20, M02 = 0.20, M18 = 0.05, M19 = 0.06, M20 = 0.04, M04 = 0.05, M27 = 0.05 }, "Chest")
ex("InclinePushUp", "chest", "push", "reps", "pushups", 8, 0.7, 0.3, 0.8,
    { M03 = 0.35, M02 = 0.25, M18 = 0.07, M19 = 0.08, M20 = 0.05, M05 = 0.10, M04 = 0.05, M27 = 0.05 }, "Chest")
ex("WidePushUp", "chest", "push", "reps", "pushups", 10, 0.7, 0.3, 1.0,
    { M02 = 0.45, M01 = 0.20, M03 = 0.15, M05 = 0.10, M19 = 0.03, M20 = 0.02, M04 = 0.03, M27 = 0.02 }, "Chest")
ex("DiamondPushUp", "chest", "push", "reps", "pushups", 10, 0.75, 0.25, 1.05,
    { M01 = 0.10, M02 = 0.25, M03 = 0.10, M05 = 0.05, M18 = 0.15, M19 = 0.18, M20 = 0.12, M04 = 0.03, M27 = 0.02 }, "Triceps")
ex("PikePushUp", "chest", "push", "reps", "pushups", 10, 0.75, 0.25, 1.05,
    { M05 = 0.50, M06 = 0.05, M01 = 0.10, M02 = 0.05, M18 = 0.08, M19 = 0.10, M20 = 0.07, M08 = 0.03, M04 = 0.02 }, "Shoulders")
ex("ScapularPushUp", "chest", "push", "reps", "pushups", 6, 0.5, 0.5, 0.6,
    { M04 = 0.55, M14 = 0.10, M12 = 0.05, M01 = 0.05, M02 = 0.05, M03 = 0.05, M05 = 0.05, M27 = 0.10 }, "Shoulders")
ex("LateralRaise", "chest", "armres", "selfres", "bicepscurl", 7, 0.7, 0.3, 0.7,
    { M06 = 0.60, M08 = 0.15, M05 = 0.10, M14 = 0.10, M22 = 0.05 }, "Shoulders")
ex("ReverseFly", "chest", "prone", "reps", "situp", 7, 0.6, 0.4, 0.7,
    { M07 = 0.50, M12 = 0.20, M09 = 0.15, M14 = 0.10, M10 = 0.05 }, "Shoulders")
-- back
ex("YRaise", "back", "prone", "reps", "situp", 6, 0.5, 0.5, 0.6, { M10 = 0.45, M14 = 0.20, M09 = 0.15, M07 = 0.10, M13 = 0.10 }, "Back")
ex("TRaise", "back", "prone", "reps", "situp", 6, 0.5, 0.5, 0.6, { M09 = 0.45, M07 = 0.20, M12 = 0.20, M10 = 0.10, M14 = 0.05 }, "Back")
ex("WRaise", "back", "prone", "reps", "situp", 6, 0.5, 0.5, 0.6, { M14 = 0.45, M12 = 0.20, M09 = 0.15, M07 = 0.10, M10 = 0.10 }, "Shoulders")
ex("ReverseSnowAngel", "back", "prone", "reps", "situp", 7, 0.5, 0.5, 0.7,
    { M09 = 0.20, M10 = 0.20, M12 = 0.20, M07 = 0.15, M11 = 0.10, M14 = 0.10, M13 = 0.05 }, "Back")
ex("Pulldown", "back", "armres", "selfres", "bicepscurl", 9, 0.75, 0.25, 0.9,
    { M11 = 0.50, M15 = 0.10, M16 = 0.10, M17 = 0.08, M12 = 0.10, M10 = 0.07, M21 = 0.05 }, "Back")
ex("SupermanHold", "back", "hold", "hold", "situp", 7, 0.5, 0.5, 0.8,
    { M13 = 0.50, M28 = 0.20, M35 = 0.10, M36 = 0.05, M09 = 0.05, M10 = 0.10 }, "Back")
ex("Shrug", "back", "armres", "selfres", "bicepscurl", 7, 0.7, 0.3, 0.6, { M08 = 0.65, M14 = 0.10, M21 = 0.15, M09 = 0.10 }, "Back")
-- arms
ex("BicepsCurl", "arms", "armres", "selfres", "bicepscurl", 8, 0.8, 0.2, 0.7, { M15 = 0.38, M16 = 0.32, M17 = 0.15, M21 = 0.10, M22 = 0.05 }, "Biceps")
ex("HammerCurl", "arms", "armres", "selfres", "bicepscurl", 8, 0.8, 0.2, 0.7, { M17 = 0.40, M15 = 0.20, M16 = 0.15, M21 = 0.15, M22 = 0.10 }, "Biceps")
ex("ReverseCurl", "arms", "armres", "selfres", "bicepscurl", 8, 0.8, 0.2, 0.7, { M17 = 0.35, M22 = 0.35, M15 = 0.10, M16 = 0.10, M21 = 0.10 }, "Forearms")
ex("CloseGripPushUp", "arms", "push", "reps", "pushups", 10, 0.75, 0.25, 1.0,
    { M18 = 0.18, M19 = 0.22, M20 = 0.15, M02 = 0.20, M01 = 0.07, M03 = 0.08, M05 = 0.05, M04 = 0.03, M27 = 0.02 }, "Triceps")
ex("OverheadExtension", "arms", "armres", "selfres", "dumbbellpress", 8, 0.8, 0.2, 0.7, { M18 = 0.55, M19 = 0.20, M20 = 0.15, M05 = 0.05, M14 = 0.05 }, "Triceps")
ex("WristFlexion", "arms", "armres", "selfres", "bicepscurl", 5, 0.8, 0.2, 0.3, { M21 = 0.80, M22 = 0.10, M17 = 0.10 }, "Forearms")
ex("WristExtension", "arms", "armres", "selfres", "bicepscurl", 5, 0.8, 0.2, 0.3, { M22 = 0.80, M21 = 0.10, M17 = 0.10 }, "Forearms")
-- core
ex("Crunch", "core", "core", "reps", "situp", 7, 0.5, 0.5, 0.6, { M23 = 0.55, M24 = 0.20, M25 = 0.10, M26 = 0.05, M27 = 0.10 }, "Abs")
ex("ReverseCrunch", "core", "core", "reps", "situp", 7, 0.5, 0.5, 0.65, { M24 = 0.55, M23 = 0.15, M25 = 0.10, M26 = 0.05, M27 = 0.15 }, "Abs")
ex("LegRaise", "core", "core", "reps", "situp", 8, 0.5, 0.5, 0.75, { M24 = 0.45, M23 = 0.10, M31 = 0.20, M27 = 0.15, M25 = 0.05, M26 = 0.05 }, "Abs")
ex("BicycleCrunch", "core", "core", "reps", "situp", 8, 0.45, 0.55, 0.8, { M25 = 0.40, M26 = 0.20, M23 = 0.20, M24 = 0.10, M27 = 0.10 }, "Abs")
ex("SidePlank", "core", "side", "hold", "situp", 7, 0.5, 0.5, 0.7, { M25 = 0.30, M26 = 0.30, M29 = 0.20, M27 = 0.10, M30 = 0.10 }, "Abs")
ex("DeadBug", "core", "core", "reps", "situp", 6, 0.4, 0.6, 0.6, { M27 = 0.40, M24 = 0.20, M23 = 0.15, M26 = 0.15, M25 = 0.10 }, "Abs")
ex("HollowHold", "core", "hold", "hold", "situp", 7, 0.5, 0.5, 0.8, { M23 = 0.30, M24 = 0.30, M27 = 0.25, M31 = 0.10, M25 = 0.05 }, "Abs")
ex("Plank", "core", "hold", "hold", "pushups", 7, 0.5, 0.5, 0.75, { M27 = 0.35, M23 = 0.15, M24 = 0.15, M25 = 0.10, M04 = 0.10, M05 = 0.05, M28 = 0.10 }, "Abs")
ex("AbdominalBracing", "core", "hold", "hold", "situp", 5, 0.4, 0.6, 0.4, { M27 = 0.55, M26 = 0.20, M25 = 0.10, M23 = 0.08, M24 = 0.07 }, "Abs")
-- hips and legs
ex("Squat", "legs", "squat", "reps", "squats", 10, 0.7, 0.3, 1.0,
    { M31 = 0.14, M32 = 0.16, M33 = 0.14, M34 = 0.12, M28 = 0.22, M35 = 0.05, M36 = 0.04, M37 = 0.05, M13 = 0.04, M38 = 0.02, M39 = 0.02 }, "Quads")
ex("NarrowSquat", "legs", "squat", "reps", "squats", 10, 0.7, 0.3, 1.0,
    { M31 = 0.17, M32 = 0.18, M33 = 0.17, M34 = 0.15, M28 = 0.12, M27 = 0.08, M13 = 0.05, M38 = 0.04, M39 = 0.04 }, "Quads")
ex("SumoSquat", "legs", "squat", "reps", "squats", 10, 0.7, 0.3, 1.0,
    { M37 = 0.30, M28 = 0.28, M29 = 0.07, M31 = 0.08, M33 = 0.12, M32 = 0.05, M34 = 0.05, M36 = 0.05 }, "Glutes")
ex("ForwardLunge", "legs", "squat", "reps", "squats", 10, 0.65, 0.35, 1.05,
    { M31 = 0.18, M32 = 0.18, M33 = 0.16, M34 = 0.12, M28 = 0.16, M29 = 0.08, M35 = 0.04, M38 = 0.04, M40 = 0.04 }, "Quads")
ex("ReverseLunge", "legs", "squat", "reps", "squats", 10, 0.65, 0.35, 1.05,
    { M28 = 0.28, M29 = 0.08, M31 = 0.14, M32 = 0.14, M33 = 0.12, M34 = 0.08, M35 = 0.08, M36 = 0.04, M30 = 0.04 }, "Glutes")
ex("GluteBridge", "legs", "hinge", "reps", "situp", 8, 0.7, 0.3, 0.7, { M28 = 0.50, M35 = 0.15, M36 = 0.10, M13 = 0.10, M29 = 0.05, M27 = 0.05, M30 = 0.05 }, "Glutes")
ex("SideLegRaise", "legs", "side", "reps", "situp", 6, 0.6, 0.4, 0.5, { M29 = 0.45, M30 = 0.35, M25 = 0.10, M27 = 0.10 }, "Glutes")
ex("SingleLegBalance", "legs", "side", "hold", "squats", 5, 0.4, 0.6, 0.4, { M29 = 0.30, M30 = 0.25, M38 = 0.15, M39 = 0.15, M40 = 0.10, M27 = 0.05 }, "Glutes")
ex("GoodMorning", "legs", "hinge", "reps", "squats", 8, 0.7, 0.3, 0.75, { M35 = 0.30, M36 = 0.25, M13 = 0.25, M28 = 0.15, M27 = 0.05 }, "Hamstrings")
ex("SingleLegHinge", "legs", "hinge", "reps", "squats", 9, 0.65, 0.35, 0.85,
    { M35 = 0.25, M36 = 0.20, M28 = 0.25, M29 = 0.10, M13 = 0.10, M39 = 0.05, M40 = 0.05 }, "Hamstrings")
ex("HipAdduction", "legs", "side", "reps", "situp", 6, 0.6, 0.4, 0.5, { M37 = 0.70, M27 = 0.15, M25 = 0.10, M24 = 0.05 }, "Adductors")
ex("CalfRaise", "legs", "calf", "reps", "squats", 6, 0.6, 0.4, 0.5, { M38 = 0.70, M39 = 0.25, M40 = 0.05 }, "Calves")
ex("BentKneeCalfRaise", "legs", "calf", "reps", "squats", 6, 0.6, 0.4, 0.5, { M39 = 0.70, M38 = 0.25, M40 = 0.05 }, "Calves")
ex("ToeRaise", "legs", "calf", "reps", "squats", 5, 0.5, 0.5, 0.35, { M40 = 0.85, M38 = 0.05, M39 = 0.10 }, "Tibialis")
ex("WallSit", "legs", "hold", "hold", "squats", 8, 0.6, 0.4, 0.9, { M31 = 0.18, M32 = 0.20, M33 = 0.18, M34 = 0.20, M28 = 0.14, M27 = 0.05, M37 = 0.05 }, "Quads")
ex("Burpee", "legs", "squat", "reps", "burpees", 12, 0.4, 0.6, 1.6,
    { M02 = 0.10, M05 = 0.08, M18 = 0.05, M19 = 0.05, M31 = 0.12, M32 = 0.12, M33 = 0.08, M28 = 0.12, M27 = 0.08, M23 = 0.08, M38 = 0.08, M04 = 0.04 }, "Quads")
F.EXERCISES = E
F.EXERCISE = {}
for i, e in ipairs(E) do e.index = i; F.EXERCISE[e.id] = e end

-- the controls of an exercise
function F.controlsOf(exId)
    local e = F.EXERCISE[exId]
    return e and F.FAMILY[e.family] or {}
end

-- a posture made safe: every control of the exercise, 0..1 (default 0.5)
function F.cleanPosture(exId, posture)
    local out = {}
    for _, c in ipairs(F.controlsOf(exId)) do
        local v = type(posture) == "table" and tonumber(posture[c.id]) or nil
        if v == nil or v ~= v then v = 0.5 end
        out[c.id] = math.max(0, math.min(1, v))
    end
    return out
end

-- where the handles START (owner 2026-12-11: "the posture should not start in
-- the green"): every control a little OUTSIDE its safe range -- below it when
-- there is room, else above it, alternating -- so a good posture is the
-- player's own work. A control whose safe range is the whole track stays at 0.5.
F.START_OFFSET = 0.18
function F.startPosture(exId)
    local out = {}
    for i, c in ipairs(F.controlsOf(exId)) do
        local lo, hi = c.ideal[1], c.ideal[2]
        local below, above = lo >= 0.1, hi <= 0.9
        local v = 0.5
        if below and (not above or i % 2 == 1) then v = math.max(0, lo - F.START_OFFSET)
        elseif above then v = math.min(1, hi + F.START_OFFSET) end
        out[c.id] = v
    end
    return out
end

-- ----------------------------------------------------------------- activation + posture quality
-- the activation of every muscle for this exercise and posture, summing to 1
function F.activation(exId, posture)
    local e = F.EXERCISE[exId]
    if not e then return {} end
    local w = {}
    for id, v in pairs(e.act) do w[id] = v end
    if F.on("PostureEditorEnabled") then
        posture = F.cleanPosture(exId, posture)
        for _, c in ipairs(F.controlsOf(exId)) do
            local d = (posture[c.id] - 0.5) * 2
            for id, s in pairs(c.shift) do
                if w[id] then w[id] = math.max(0, w[id] * (1 + d * s)) end
            end
        end
    end
    local sum = 0
    for _, v in pairs(w) do sum = sum + v end
    if sum <= 0 then return {} end
    for id, v in pairs(w) do w[id] = v / sum end
    return w
end

-- 0..1: how sound the posture is (every control inside its ideal range = 1)
function F.postureQuality(exId, posture)
    if not F.on("PostureEditorEnabled") then return 1 end
    posture = F.cleanPosture(exId, posture)
    local diff = math.max(0.1, F.num("PostureDifficultyMultiplier"))
    local q = 1
    for _, c in ipairs(F.controlsOf(exId)) do
        local v = posture[c.id]
        local lo, hi = c.ideal[1], c.ideal[2]
        local dist = v < lo and (lo - v) or (v > hi and (v - hi) or 0)
        if dist > 0 then q = q * (1 - math.min(0.6, 0.6 * diff * dist / 0.35)) end
    end
    return math.max(0.2, q)
end

-- 0..1: how much of the activation goes to the target (its share against
-- the best share any muscle of the exercise could take = 1)
function F.targetAccuracy(exId, posture, target)
    if not target or not F.on("MuscleTargetingEnabled") then return nil end
    local a = F.activation(exId, posture)
    local mine = a[target] or 0
    local best = 0
    for _, v in pairs(a) do if v > best then best = v end end
    if best <= 0 then return 0 end
    return math.min(1, mine / best)
end

-- ----------------------------------------------------------------- state
-- state = { m = { [id] = { p = permanent, c = cycle, f = fatigue 0..100,
-- cd = cooldown end (game h) or nil, lt = last trained (game h) } },
-- g = { [group] = shared fatigue 0..100 }, hr = last decay (game h) }
function F.newState() return { v = F.VERSION, m = {}, g = {}, hr = nil } end
function F.entry(state, id)
    state.m = state.m or {}
    local e = state.m[id]
    if not e then e = { p = 0, c = 0, f = 0 }; state.m[id] = e end
    return e
end

F.FATIGUE_DECAY = 15        -- muscle fatigue lost per game hour
F.GROUP_DECAY = 10          -- shared fatigue lost per game hour
F.READY_FATIGUE = 30        -- the cycle resets only at or below this
F.FATIGUE_PER_REP = 4       -- muscle fatigue of a weight-1 rep (scaled by activation)
F.GROUP_FATIGUE_PER_REP = 2

-- time passing: fatigue goes down, finished cycles reset. -> true when anything changed
function F.decay(state, now)
    now = tonumber(now) or 0
    local last = tonumber(state.hr) or now
    local dt = math.max(0, now - last)
    state.hr = now
    local changed = false
    for id, e in pairs(state.m or {}) do
        if dt > 0 and (e.f or 0) > 0 then e.f = math.max(0, e.f - F.FATIGUE_DECAY * dt); changed = true end
        local cdH = F.cooldownHoursOf(id)
        local over = e.cd and now >= e.cd
        local rested = (not e.cd) and (e.c or 0) > 0 and e.lt and (now - e.lt) >= cdH
        if (over or rested) and (e.f or 0) <= F.READY_FATIGUE then
            e.c, e.cd = 0, nil
            changed = true
        end
    end
    for g, v in pairs(state.g or {}) do
        if dt > 0 and v > 0 then state.g[g] = math.max(0, v - F.GROUP_DECAY * dt); changed = true end
    end
    return changed
end

-- READY / TRAINING / NEAR / SATURATED / RECOVERING
function F.status(state, id, now)
    local e = state and state.m and state.m[id]
    if not e then return "READY" end
    now = tonumber(now) or 0
    if e.cd and now < e.cd then
        local started = e.cd - F.cooldownHoursOf(id)
        if now - started < 0.25 then return "SATURATED" end
        return "RECOVERING"
    end
    if e.cd and (e.f or 0) > F.READY_FATIGUE then return "RECOVERING" end
    local c = e.c or 0
    if c <= 0 then return "READY" end
    local cap = F.capOf(id)
    if F.on("MuscleXPCapEnabled") and cap - c <= cap * 0.25 then return "NEAR" end
    return "TRAINING"
end

-- the fatigue a rep feels for this activation (0..1, 1 = fresh)
function F.fatigueEfficiency(state, act)
    local sum, w = 0, 0
    for id, a in pairs(act) do
        local e = state.m and state.m[id]
        local f = e and e.f or 0
        local m = F.MUSCLE[id]
        if F.on("SharedMuscleFatigueEnabled") and m then f = math.max(f, (state.g and state.g[m.group]) or 0) end
        sum = sum + a * math.min(100, f)
        w = w + a
    end
    if w <= 0 then return 1 end
    return math.max(0.3, 1 - 0.5 * (sum / w) / 100)
end

-- ----------------------------------------------------------------- one rep
-- q = { pq, mq, rq } (0..1). scale = 1 for a rep, seconds / 10 for a hold.
-- -> result { xp = { [id] = awarded }, lost = n, total = awarded sum, requested,
-- saturated = { ids that just hit their cap }, str, fit (vanilla XP) }
function F.applyRep(state, exId, posture, q, now, scale)
    local e = F.EXERCISE[exId]
    local res = { xp = {}, lost = 0, total = 0, requested = 0, saturated = {}, str = 0, fit = 0 }
    if not e then return res end
    now = tonumber(now) or 0
    scale = math.max(0, tonumber(scale) or 1)
    F.decay(state, now)
    local act = F.activation(exId, posture)
    local pq = math.max(0, math.min(1, tonumber(q and q.pq) or F.postureQuality(exId, posture)))
    local mq = math.max(0, math.min(1, tonumber(q and q.mq) or 1))
    local rq = math.max(0, math.min(1, tonumber(q and q.rq) or 1))
    local fe = F.fatigueEfficiency(state, act)
    local repXP = e.base * pq * mq * rq * fe * scale * math.max(0, F.num("MuscleXPMultiplier"))
    local capOn, cdOn = F.on("MuscleXPCapEnabled"), F.on("MuscleCooldownEnabled")
    local onCd = math.max(0, math.min(100, F.num("MuscleXPOnCooldown"))) / 100
    local overflow = 0
    for id, a in pairs(act) do
        local m = F.entry(state, id)
        local want = repXP * a
        res.requested = res.requested + want
        local cooling = cdOn and m.cd and now < m.cd
        local give = want
        if cooling then give = want * onCd end
        if capOn and not cooling then give = math.min(give, math.max(0, F.capOf(id) - (m.c or 0))) end
        give = math.max(0, give)
        overflow = overflow + (want - give)
        if give > 0 then
            m.p = (m.p or 0) + give
            m.c = (m.c or 0) + give
            res.xp[id] = give
            res.total = res.total + give
            if capOn and not m.cd and m.c >= F.capOf(id) - 1e-6 then
                m.cd = now + F.cooldownHoursOf(id)
                res.saturated[#res.saturated + 1] = id
            end
        end
        -- fatigue grows whether or not XP was given (the muscle still works)
        m.f = math.min(100, (m.f or 0) + F.FATIGUE_PER_REP * a * scale * 2.5)
        m.lt = now
        local mm = F.MUSCLE[id]
        if mm then
            state.g = state.g or {}
            state.g[mm.group] = math.min(100, (state.g[mm.group] or 0) + F.GROUP_FATIGUE_PER_REP * a * scale * 2.5)
        end
    end
    -- MuscleXPOverflow: what the full / resting muscles could not take goes to the others of the same exercise
    if F.on("MuscleXPOverflow") and overflow > 0 then
        local open, sumA = {}, 0
        for id, a in pairs(act) do
            local m = state.m[id]
            local cooling = cdOn and m.cd and now < m.cd
            if not cooling and (not capOn or (m.c or 0) < F.capOf(id)) then open[id] = a; sumA = sumA + a end
        end
        local pool = overflow
        for id, a in pairs(open) do
            local m = state.m[id]
            local give = pool * a / sumA
            if capOn then give = math.min(give, math.max(0, F.capOf(id) - (m.c or 0))) end
            if give > 0 then
                m.p, m.c = m.p + give, m.c + give
                res.xp[id] = (res.xp[id] or 0) + give
                res.total = res.total + give
                overflow = overflow - give
                if capOn and not m.cd and m.c >= F.capOf(id) - 1e-6 then
                    m.cd = now + F.cooldownHoursOf(id)
                    res.saturated[#res.saturated + 1] = id
                end
            end
        end
    end
    res.lost = math.max(0, overflow)
    -- Strength / Fitness XP: the push-up yardstick for the seconds this took,
    -- x cost x quality x the share the muscles could still take (caps and
    -- cooldowns cut it too -- rotate muscles to keep it) x VanillaXPEfficiency.
    -- Muscle fatigue lowers the muscle XP only, not this.
    local taken = res.requested > 0 and math.min(1, res.total / res.requested) or 1
    local sec = F.secondsOf(exId, scale)
    local skill = F.VANILLA_XP_PER_SEC * sec * e.cost * pq * mq * rq * taken * math.max(0, F.num("VanillaXPEfficiency"))
    res.sec = sec
    res.vanilla = F.VANILLA_XP_PER_SEC * sec    -- what vanilla push-ups give in the same time
    res.str = skill * e.sf
    res.fit = skill * e.ff
    return res
end

-- what a rep would give now (the simulator / the workout panel), without changing the state
local function copyState(s)
    local c = { v = s.v, m = {}, g = {}, hr = s.hr }
    for id, e in pairs(s.m or {}) do c.m[id] = { p = e.p, c = e.c, f = e.f, cd = e.cd, lt = e.lt } end
    for g, v in pairs(s.g or {}) do c.g[g] = v end
    return c
end
F.copyState = copyState
function F.preview(state, exId, posture, q, now)
    return F.applyRep(copyState(state or F.newState()), exId, posture, q, now, 1)
end

-- endurance (0..1) a rep / hold slice costs: a push-up's endurance per second
-- (F.VANILLA_END_PER_SEC) x the seconds it stands for x the exercise's cost,
-- +-15 percent for the core brace, less with the bonus of its primary group
F.PRIMARY_BONUS = { Chest = "chest", Shoulders = "shoulders", Back = "back", Biceps = "biceps", Triceps = "triceps",
    Forearms = "forearms", Abs = "abs", Glutes = "glutes", Quads = "quads", Hamstrings = "hamstrings",
    Adductors = "glutes", Calves = "calves", Tibialis = "tibialis" }
function F.enduranceCost(state, exId, posture, scale)
    local e = F.EXERCISE[exId]
    if not e then return 0 end
    posture = F.cleanPosture(exId, posture)
    local brace = posture.CoreBrace or 0.5
    local c = F.VANILLA_END_PER_SEC * F.secondsOf(exId, scale) * e.cost * (1 + 0.3 * (brace - 0.5))
        * math.max(0, F.num("EnduranceDrainMultiplier"))
    local b = F.PRIMARY_BONUS[e.primary or ""]
    if b then c = c * (1 - F.bonus(state, b)) end
    return c
end

-- ----------------------------------------------------------------- recommendation (14)
-- every exercise ranked by the XP a good rep would really give now per endurance
function F.recommend(state, now, limit)
    local out = {}
    for _, e in ipairs(F.EXERCISES) do
        local r = F.preview(state, e.id, nil, { pq = 1, mq = 1, rq = 1 }, now)
        local cost = F.enduranceCost(state, e.id, nil, 1)
        out[#out + 1] = { id = e.id, xp = r.total, lost = r.lost, score = cost > 0 and r.total / cost or r.total }
    end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.id < b.id end)
    if limit then while #out > limit do table.remove(out) end end
    return out
end

-- the exercises that train a muscle best (its share of a rep), for the dashboard
function F.bestFor(muscleId, limit)
    local out = {}
    for _, e in ipairs(F.EXERCISES) do
        local a = F.activation(e.id, nil)[muscleId]
        if a and a > 0 then out[#out + 1] = { id = e.id, share = a } end
    end
    table.sort(out, function(a, b) if a.share ~= b.share then return a.share > b.share end return a.id < b.id end)
    if limit then while #out > limit do table.remove(out) end end
    return out
end

-- ----------------------------------------------------------------- serialise (net / modData)
-- plain numbers only, rounded, so the packet stays small
function F.pack(state)
    local m = {}
    for id, e in pairs(state.m or {}) do
        m[id] = { p = math.floor((e.p or 0) * 100 + 0.5) / 100, c = math.floor((e.c or 0) * 100 + 0.5) / 100,
            f = math.floor((e.f or 0) * 10 + 0.5) / 10, cd = e.cd, lt = e.lt }
    end
    local g = {}
    for k, v in pairs(state.g or {}) do g[k] = math.floor(v * 10 + 0.5) / 10 end
    return { v = F.VERSION, m = m, g = g, hr = state.hr }
end
function F.unpack(t)
    local s = F.newState()
    if type(t) ~= "table" then return s end
    for id, e in pairs(type(t.m) == "table" and t.m or {}) do
        if F.MUSCLE[id] and type(e) == "table" then
            s.m[id] = { p = tonumber(e.p) or 0, c = tonumber(e.c) or 0, f = tonumber(e.f) or 0, cd = tonumber(e.cd), lt = tonumber(e.lt) }
        end
    end
    for k, v in pairs(type(t.g) == "table" and t.g or {}) do s.g[k] = tonumber(v) or 0 end
    s.hr = tonumber(t.hr)
    return s
end

return F
