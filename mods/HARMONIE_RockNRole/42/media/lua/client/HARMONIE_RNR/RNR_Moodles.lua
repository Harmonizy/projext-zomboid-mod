--============================================================================
-- HARMONIE - ROCK N ROLE 1.5.0: buffs as moodles (client)
--
-- Every buff of K.MOODLES (tools/rnr_moodles.json) is a moodle of its own in
-- the game's row, made with MoodleFramework (Workshop 3396446795, required in
-- mod.info). It shows while the buff runs and is gone with it.
--   ab    an ability: its running time (Slots.on), or with num a number the
--         server sent (rhythm, calm by the water, surveyed ground)
--   meal  a good meal (Hud.buffs)
-- Only shown here, nothing is decided. Without the framework the same buffs
-- stay in the short lines on the screen (RNR_Hud), as before 1.5.0.
--============================================================================

require "HARMONIE_RNR/RNR_Hud"
pcall(require, "MF_ISMoodle")
local K = HARMONIE_RNR
local C, HU, SL, T = K.Client, K.Hud, K.Slots, K.T
K.Moodles = K.Moodles or {}
local M = K.Moodles
M.EVERY = 500
M.VALUE = { 0.65, 0.75, 0.85, 0.95 }          -- good side, level 1 - 4 (0.5 = nothing, hidden)
M.shown = M.shown or {}
local limits = setmetatable({}, { __mode = "k" })     -- by the moodle itself: a new character gets new ones
local function LOG(fmt, ...) K.log("Moodles", fmt, ...) end

function M.make(why)
    if M.ready or type(MF) ~= "table" or not MF.createMoodle or not MF.getMoodle then return M.ready == true end
    for _, q in ipairs(K.MOODLES) do
        local ok, err = pcall(MF.createMoodle, q.id)
        if not ok then LOG("%s was NOT made (%s) -- the buffs stay in the lines on the screen", q.id, tostring(err)); return false end
    end
    M.ready = true
    LOG("%d buff moodles made (%s)", #K.MOODLES, why)
    return true
end
-- a line on the screen that is a moodle now (RNR_Hud leaves it out)
function M.has(id)
    if not M.ready then return false end
    for _, q in ipairs(K.MOODLES) do if q.ab == id or (q.meal and "buff:" .. q.meal == id) then return true end end
    return false
end

local function clock(ms)
    local s = math.ceil(ms / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
-- what a buff says now -> title, words | nil when it does not run
function M.look(p, q)
    if q.meal then
        local left = (HU.buffs[q.meal] or 0) - K.nowMs()
        if left <= 0 then return nil end
        return T("IGUI_RNR_Mo_" .. q.meal), T("IGUI_RNR_Hud_buff_" .. q.meal) .. "\n" .. T("IGUI_RNR_Mo_left", clock(left))
    end
    local n = tonumber(HU.num[q.ab]) or 0
    if q.num then
        if n <= 0 or not K.has(p, q.ab) then return nil end
    elseif SL.left(SL.on, q.ab) <= 0 then return nil end
    local said = M.SAYS[q.ab] and M.SAYS[q.ab](n)
    local words = said or T("IGUI_RNR_D_" .. q.ab:gsub("%.", "_"))
    if not q.num then words = words .. "\n" .. T("IGUI_RNR_Mo_left", clock(SL.left(SL.on, q.ab))) end
    return C.abilityName(q.ab), words
end
local function whole(n) return string.format("%.0f", n) end
-- the ones with something to count
M.SAYS = {
    ["courier.travel_rhythm"] = function(n) return T("IGUI_RNR_Hud_rhythm", whole(n)) end,
    ["blade_instructor.blade_dance"] = function(n) return T("IGUI_RNR_Hud_dance", whole(n)) end,
    ["assassin.chain_execution"] = function(n) return T("IGUI_RNR_Hud_chain", whole(n)) end,
    ["spearfisher.patient_fisher"] = function() return T("IGUI_RNR_Hud_patient") end,
    ["stone_knapper.geological_survey"] = function() return T("IGUI_RNR_Hud_survey") end,
    ["blade_instructor.combat_stance"] = function(n)
        local id = K.Blade.PICKS[n]
        return id and T("IGUI_RNR_Pick_" .. id) .. "\n" .. T("IGUI_RNR_Pick_" .. id .. "_t") or nil
    end,
}

function M.tick()
    local now = K.nowMs()
    if not M.ready or now < (M.at or 0) then return end
    M.at = now + M.EVERY
    local p = C.me()
    if not p then return end
    local live = C.st and K.on("AbilityEffects") and K.call(p, "isDead") ~= true
    local num = tonumber(K.call(p, "getPlayerNum")) or 0
    for _, q in ipairs(K.MOODLES) do
        local m = MF.getMoodle(q.id, num)
        if m then
            if not limits[m] then
                -- the bad side is never reached
                K.call(m, "setThresholds", -1, -1, -1, -1, 0.6, 0.7, 0.8, 0.9)
                limits[m] = true
            end
            local title, words
            if live then
                local ok, a, b = pcall(M.look, p, q)
                if ok then title, words = a, b else K.logOnce("moodle:" .. q.id, "Moodles", "%s FAILED: %s", q.id, tostring(a)) end
            end
            if title then
                K.call(m, "setTitle", 1, q.good, title)
                K.call(m, "setDescription", 1, q.good, words)
            end
            K.call(m, "setValue", title and M.VALUE[q.good] or 0.5)
            if (M.shown[q.id] == true) ~= (title ~= nil) then
                M.shown[q.id] = title ~= nil
                K.logOnce("moodle:" .. q.id .. tostring(title ~= nil), "Moodles", "%s %s (logged once)", q.id, title and "is shown" or "is gone")
            end
        end
    end
end

if not M.make("at load") and Events and Events.OnGameBoot then
    Events.OnGameBoot.Add(function()
        pcall(require, "MF_ISMoodle")
        if not M.make("at start") then LOG("MoodleFramework is not there: the buffs are in the lines on the screen") end
    end)
end
if Events and Events.OnTick then Events.OnTick.Add(function() M.tick() end) end

return M
