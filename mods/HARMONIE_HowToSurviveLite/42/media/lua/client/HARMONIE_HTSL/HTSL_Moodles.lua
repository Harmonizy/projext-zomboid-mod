--============================================================================
-- How to Survive LITE: the moodles (MoodleFramework, required in mod.info).
-- They only SHOW the state; nothing is decided here.
--   bad side   one per illness (HTSL_<option>)
--   bad side   HTSL_Cool<n>: one per treatment that cools down
--   good side  HTSL_Ease<n>: one per treatment / rest that works right now
-- Cool and Ease are places, not items: each gets the item's own picture and
-- words while it is needed, so there are not a hundred moodles.
-- Pictures: tools/gen_htsl_art.py -> media/ui/<name>.png + Moodles/128/
--============================================================================
require "HARMONIE_HTSL/HTSL_Client"
pcall(require, "MF_ISMoodle")
local H = HARMONIE_HTSL
local E, C, T, call = H.Engine, H.Client, H.T, H.call
H.Moodles = H.Moodles or {}
local M = H.Moodles
M.EVERY = 1000
M.COOL, M.EASE = 14, 12         -- places
local GOOD, BAD, HIDDEN = 1, 2, 0.5
local BAD_VALUE = { 0.30, 0.20, 0.10, 0.02 }
local GOOD_VALUE = { 0.65, 0.75, 0.85, 0.95 }
local function LOG(fmt, ...) H.log("Moodles", fmt, ...) end

local function n0(h) return string.format("%.0f", h) end
-- hours left: never "0 h"
local function left(h) return n0(math.max(1, math.ceil(h - 0.001))) end
-- 12, 1.5 ... without a useless ".0"
local function num(h) return math.abs(h - math.floor(h + 0.5)) < 0.05 and n0(h) or string.format("%.1f", h) end
local function pc(x) return n0(x * 100) .. "%" end
local function med(g) return T("IGUI_HTSL_Med_" .. g) end
local function illName(d) return T("IGUI_HTSL_Ill_" .. d.id) end
local function sym(s) return T("IGUI_HTSL_Sym_" .. s) end
M.num, M.pc, M.med, M.illName, M.sym = num, pc, med, illName, sym     -- HTSL_Guide
-- three on a line
local function list(L, items)
    for i = 1, #items, 3 do L[#L + 1] = "  " .. table.concat(items, " | ", i, math.min(i + 2, #items)) end
end

-- -> level, title, words | nil when the player does not have it
function M.ill(st, id)
    local d, ill = H.ILLS[id], st.sick[id]
    if not ill then return nil end
    local L = { T("IGUI_HTSL_Ill_" .. id .. "_desc"), "" }
    L[#L + 1] = T("IGUI_HTSL_Left", left(ill.t), n0(E.hours(d)))
    local after = E.nextOf(d)
    if not after then L[#L + 1] = T("IGUI_HTSL_LastOne")
    elseif E.treated(st, d) then L[#L + 1] = T("IGUI_HTSL_Treated")
    else
        L[#L + 1] = T("IGUI_HTSL_Untreated", num(ill.c or 0), num(E.goal(d)))
        L[#L + 1] = T("IGUI_HTSL_Next", illName(after))
    end
    local heals = {}
    for _, g in ipairs(H.MED_ORDER) do
        local h = E.healOf(g, d)
        if h > 0 then
            heals[#heals + 1] = st.cd[g] and T("IGUI_HTSL_HealCool", med(g), num(h), left(st.cd[g])) or T("IGUI_HTSL_HealItem", med(g), num(h))
        end
    end
    if #heals > 0 then L[#L + 1] = T("IGUI_HTSL_Heals"); list(L, heals) end
    if (d.rest or 0) > 0 then L[#L + 1] = T("IGUI_HTSL_Rest_" .. d.how, num(d.rest * (tonumber(H.sv("TreatPower")) or 100) / 100)) end
    local mine, first = E.symptoms(d), true
    for _, s in ipairs(H.SYMPTOMS) do
        if mine[s] then
            local out = {}
            for _, g in ipairs(H.MED_ORDER) do if E.easeOf(g, s) > 0 then out[#out + 1] = med(g) end end
            if #out > 0 then
                if first then L[#L + 1] = T("IGUI_HTSL_Eases"); first = false end
                L[#L + 1] = "  " .. T("IGUI_HTSL_EaseBy", sym(s), table.concat(out, ", "))
            end
        end
    end
    L[#L + 1] = T("IGUI_HTSL_Again")
    return d.level, illName(d), table.concat(L, "\n")
end
-- what a treatment does for the illnesses you have now (also the right-click)
function M.does(st, g)
    local L, u, m = {}, E.uses(st, g), H.MEDS[g]
    for _, d in ipairs(u.heals) do L[#L + 1] = T("IGUI_HTSL_DoesHeal", illName(d), num(E.healOf(g, d))) end
    for _, id in ipairs(u.gauges) do L[#L + 1] = T("IGUI_HTSL_DoesGauge", T("IGUI_HTSL_Ill_" .. id), num(m.gauge * (tonumber(H.sv("TreatPower")) or 100) / 100)) end
    for _, s in ipairs(u.eases) do L[#L + 1] = T("IGUI_HTSL_DoesEase", sym(s), pc(E.easeOf(g, s)), n0(m.easeH)) end
    return L
end
function M.cool(st, g)
    local m = H.MEDS[g]
    local L = { T("IGUI_HTSL_CoolLeft", left(st.cd[g]), num(E.cooldown(g))), T("IGUI_HTSL_Kind_" .. m.kind) }
    local does = M.does(st, g)
    if #does > 0 then L[#L + 1] = T("IGUI_HTSL_CoolNext") end
    for _, x in ipairs(does) do L[#L + 1] = "  " .. x end
    if m.kind == "modern" then L[#L + 1] = T("IGUI_HTSL_CoolAbuse", n0(H.ABUSE)) end
    return { title = T("IGUI_HTSL_CoolTitle", med(g)), words = table.concat(L, "\n"), ft = st.used[g] or m.items[1], level = 1 }
end
function M.ease(st, g)
    local L = { T("IGUI_HTSL_EaseLeft", left(st.ease[g]), n0(H.MEDS[g].easeH)) }
    for _, s in ipairs(H.SYMPTOMS) do
        local x = E.easeOf(g, s)
        if x > 0 then L[#L + 1] = "  " .. T("IGUI_HTSL_EaseSym", sym(s), pc(x)) end
    end
    return { title = T("IGUI_HTSL_EaseTitle", med(g)), words = table.concat(L, "\n"), ft = st.used[g] or H.MEDS[g].items[1], level = 1 }
end
-- rest that works: one moodle per kind of rest
function M.rests(st, out)
    local by, order = {}, {}
    for _, id in ipairs(H.ILL_ORDER) do
        local d = H.ILLS[id]
        if st.on[id] and st.sick[id] then
            local how = d.how
            if not by[how] then by[how] = {}; order[#order + 1] = how end
            by[how][#by[how] + 1] = "  " .. T("IGUI_HTSL_RestIll", illName(d), num(st.on[id]))
        end
    end
    for _, how in ipairs(order) do
        out[#out + 1] = { title = T("IGUI_HTSL_RestTitle_" .. how), words = T("IGUI_HTSL_RestDesc") .. "\n" .. table.concat(by[how], "\n"), level = 2 }
    end
end
function M.coolList(st)
    local out = {}
    for _, g in ipairs(H.MED_ORDER) do if st.cd[g] then out[#out + 1] = M.cool(st, g) end end
    return out
end
function M.easeList(st)
    local out = {}
    M.rests(st, out)
    for _, g in ipairs(H.MED_ORDER) do if st.ease[g] then out[#out + 1] = M.ease(st, g) end end
    return out
end

M.DEFS = {}
for _, id in ipairs(H.ILL_ORDER) do M.DEFS[#M.DEFS + 1] = { name = "HTSL_" .. H.ILLS[id].option, side = BAD, key = id } end
for i = 1, M.COOL do M.DEFS[#M.DEFS + 1] = { name = "HTSL_Cool" .. i, side = BAD, list = "cool", i = i } end
for i = 1, M.EASE do M.DEFS[#M.DEFS + 1] = { name = "HTSL_Ease" .. i, side = GOOD, list = "ease", i = i } end

-- the item's own picture
local pics = {}
function M.picture(ft)
    if pics[ft] == nil then
        local sc = ScriptManager and ScriptManager.instance and call(ScriptManager.instance, "getItem", ft)
        local icon = call(sc, "getIcon")
        local t = icon and tostring(icon) ~= "" and getTexture("Item_" .. tostring(icon)) or nil
        t = t or call(sc, "getNormalTexture")
        if not t then LOG("no picture for %s: the plain one is shown", ft) end
        pics[ft] = t or false
    end
    return pics[ft] or nil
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
    local num_ = p:getPlayerNum()
    local lists = { cool = st and M.coolList(st) or {}, ease = st and M.easeList(st) or {} }
    if #lists.cool > M.COOL or #lists.ease > M.EASE then H.logOnce("places", "Moodles", "more treatments (%d / %d) than places for moodles", #lists.cool, #lists.ease) end
    for _, d in ipairs(M.DEFS) do
        local okM, m = pcall(MF.getMoodle, d.name, num_)
        if okM and m then
            local k = kept[m]
            if not k then
                if d.side == BAD then m:setThresholds(0.05, 0.15, 0.25, 0.35, 2, 2, 2, 2)
                else m:setThresholds(-1, -1, -1, -1, 0.6, 0.7, 0.8, 0.9) end
                k = {}
                kept[m] = k
            end
            local level, title, words, ft
            if d.key then
                if st then level, title, words = M.ill(st, d.key) end
            else
                local x = lists[d.list][d.i]
                if x then level, title, words, ft = x.level, x.title, x.words, x.ft end
            end
            local sig = level and level .. title .. words .. tostring(ft) or ""
            if k.sig ~= sig then
                k.sig = sig
                if level then
                    if d.list and m.setPicture then
                        local t = ft and M.picture(ft) or getTexture("media/ui/Moodles/128/" .. d.name .. ".png")
                        if t then m:setPicture(d.side, level, t) end
                    end
                    m:setTitle(d.side, level, title)
                    m:setDescription(d.side, level, words)
                end
                m:setValue(level and (d.side == BAD and BAD_VALUE or GOOD_VALUE)[level] or HIDDEN)
                if d.key and k.level ~= level then LOG("%s: %s", d.name, level and "level " .. level or "gone") end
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
