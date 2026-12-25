--============================================================================
-- How to Survive LITE: the moodles (MoodleFramework, required in mod.info).
-- One bad moodle per illness, one good moodle per medicine course. They only
-- SHOW the state; nothing is decided here.
-- Pictures: tools/gen_htsl_art.py -> media/ui/<name>.png + Moodles/128/
--============================================================================
require "HARMONIE_HTSL/HTSL_Client"
pcall(require, "MF_ISMoodle")
local H = HARMONIE_HTSL
local E, C, T = H.Engine, H.Client, H.T
H.Moodles = H.Moodles or {}
local M = H.Moodles
M.EVERY = 1000
local GOOD, BAD, HIDDEN = 1, 2, 0.5
local BAD_VALUE = { 0.30, 0.20, 0.10, 0.02 }
local GOOD_VALUE = { 0.65, 0.75, 0.85, 0.95 }
local function LOG(fmt, ...) H.log("Moodles", fmt, ...) end

local function whole(h) return string.format("%.0f", math.max(1, math.ceil(h))) end
function M.courseMoodle(g) return "HTSL_Course_" .. g end

local function names(set)
    local out = {}
    for _, g in ipairs(H.MED_ORDER) do if set[g] then out[#out + 1] = T("IGUI_HTSL_Med_" .. g) end end
    return table.concat(out, " / ")
end
-- -> level, title, words | nil when the player is well
function M.ill(st, id)
    local stage, ill = E.stage(st, id)
    if not stage then return nil end
    local key = "IGUI_HTSL_Ill_" .. id .. "_" .. ill.s
    local L = { T(key .. "_desc"), "" }
    local cure = names(stage.cure)
    if cure ~= "" then L[#L + 1] = T("IGUI_HTSL_Cure", cure) end
    if stage.rest then L[#L + 1] = T("IGUI_HTSL_Rest_" .. (stage.how or "sleep"), whole(stage.rest - ill.r)) end
    if stage.aid then L[#L + 1] = T("IGUI_HTSL_Aid", names(stage.aid)) end
    local held = E.heldBy(st, id)
    if held then L[#L + 1] = T("IGUI_HTSL_Held", T("IGUI_HTSL_Med_" .. held))
    elseif stage.worsen then L[#L + 1] = T("IGUI_HTSL_Worse") end
    return stage.level, T(key), table.concat(L, "\n")
end
function M.course(st, g)
    local name, c = T("IGUI_HTSL_Med_" .. g), st.course[g]
    if st.done[g] then
        return 4, T("IGUI_HTSL_DoneTitle", name), T("IGUI_HTSL_DoneDesc", whole(st.done[g]))
    end
    if not c then return nil end
    local need, every = E.need(g), H.MEDS[g].course.every
    local left = every - c.t
    local when = left > 0 and T("IGUI_HTSL_NextIn", whole(left)) or T("IGUI_HTSL_NextNow", whole(every * 2 - c.t))
    return math.max(1, math.min(3, math.ceil(c.n / need * 3))), T("IGUI_HTSL_CourseTitle", name, c.n .. "/" .. need),
        when .. "\n" .. T("IGUI_HTSL_CourseDesc")
end

M.DEFS = {}
for _, id in ipairs(H.ILL_ORDER) do
    M.DEFS[#M.DEFS + 1] = { name = H.ILLS[id].moodle, side = BAD, fn = function(st) return M.ill(st, id) end }
end
for _, g in ipairs(H.MED_ORDER) do
    if H.MEDS[g].course then
        M.DEFS[#M.DEFS + 1] = { name = M.courseMoodle(g), side = GOOD, fn = function(st) return M.course(st, g) end }
    end
end

function M.make(why)
    if M.ready then return true end
    if type(MF) ~= "table" or not MF.createMoodle or not MF.getMoodle then return false end
    for _, d in ipairs(M.DEFS) do
        local ok, err = pcall(MF.createMoodle, d.name)
        if not ok then LOG("%s was NOT made: %s", d.name, tostring(err)) end
    end
    M.ready = true
    LOG("%d moodles made (%s)", #M.DEFS, why)
    return true
end

local kept = {}        -- [moodle object] = last level + texts (a new character gets new ones)
function M.show(p, st)
    local num = p:getPlayerNum()
    for _, d in ipairs(M.DEFS) do
        local okM, m = pcall(MF.getMoodle, d.name, num)
        if okM and m then
            local k = kept[m]
            if not k then
                if d.side == BAD then m:setThresholds(0.05, 0.15, 0.25, 0.35, 2, 2, 2, 2)
                else m:setThresholds(-1, -1, -1, -1, 0.6, 0.7, 0.8, 0.9) end
                k = {}
                kept[m] = k
            end
            local level, title, words
            if st then level, title, words = d.fn(st) end
            local sig = level and level .. title .. words or ""
            if k.sig ~= sig then
                k.sig = sig
                if level then
                    m:setTitle(d.side, level, title)
                    m:setDescription(d.side, level, words)
                end
                m:setValue(level and (d.side == BAD and BAD_VALUE or GOOD_VALUE)[level] or HIDDEN)
                if k.level ~= level then LOG("%s: %s", d.name, level and "level " .. level or "gone") end
                k.level = level
            end
        end
    end
end
function M.tick()
    if not M.ready then return end
    local now = getTimestampMs()
    if not C.changed and now < (M.at or 0) then return end
    M.at, C.changed = now + M.EVERY, false
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p and not p:isDead() then
            local ok, err = pcall(function() M.show(p, H.on() and C.state(p) or nil) end)
            if not ok then H.logOnce("show:" .. tostring(err), "Moodles", "FAILED: %s", tostring(err)) end
        end
    end
end
if not M.make("at load") then
    Events.OnGameBoot.Add(function()
        pcall(require, "MF_ISMoodle")
        if not M.make("at start") then LOG("MoodleFramework is not there: NO moodles") end
    end)
end
Events.OnCreatePlayer.Add(function() kept = {} end)
Events.OnTick.Add(M.tick)
return M
