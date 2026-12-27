--============================================================================
-- HARMONIE - ROCK N ROLE 1.18.0: quick crafting in the field is an Active (shared)
--
-- Five crafts are done on the spot, without a window: press the slot, the
-- character works a few seconds, done. What they need and do stays where it
-- was written (N.WORK, N.CRAFT in the files of the professions); here they
-- only get the shape of an Active: what is missing, choices, the use.
-- Everything else an ability can make is in the crafting window (RNR_Bench.lua).
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Cast"
require "HARMONIE_RNR/RNR_Job_Livestock"
require "HARMONIE_RNR/RNR_Job_Rancher"
require "HARMONIE_RNR/RNR_Job_Inventor"
require "HARMONIE_RNR/RNR_Job_Mechanic"
require "HARMONIE_RNR/RNR_Job_Engineer"
local K = HARMONIE_RNR
local S, FX, N = K.Server, K.FX, K.Nature
N.QUICK = N.QUICK or {}
local function LOG(fmt, ...) K.log("Quick", fmt, ...) end

-- the first thing here it can be done to -> thing, there is one
local function target(p, w)
    if not w.list then return nil, w.test == nil or w.test(p) == true end
    local first = w.list(p)[1]
    if not first then return nil, false end
    local it, pick = w.find(p, first.id)
    return it, it ~= nil, pick
end
-- needs = { icon, word }: said when nothing of that kind is here
-- works = { [choice] = work }: several things one press can do
function N.quick(abId, cd, needs, works)
    local craft = N.CRAFT[abId]
    local d = { cd = cd }
    local function workOf(pick) return works and works[pick] or N.WORK[abId] end
    if craft then
        d.picks = {}
        local by = {}
        for i, q in ipairs(craft) do d.picks[i] = q.id; by[q.id] = q end
        d.pickOf = function(id) return by[id] end
        d.lack = function(p, pick)
            local _, _, _, out = N.stock(p, by[pick] or craft[1])
            return out
        end
        d.use = function(p, e, args)
            local q = by[args.pick]
            if not q then return false, "IGUI_RNR_Why_notOpen" end
            N.pay(p, q)
            local new = {}
            for _ = 1, q.n do
                local it = N.give(p, q.out, q.made and function(it) q.made(p, it) end or nil)
                if it then new[#new + 1] = it end
            end
            if #new == 0 then return false, "IGUI_RNR_Why_craftNeeds" end
            N.run("crafted", p, "RNR:" .. q.id, new)
            if q.xp then FX.xp(p, q.xp[1], q.xp[2]) end
            LOG("%s made %d x %s on the spot", K.nameOf(p), #new, q.out)
            return true, "IGUI_RNR_Msg_quick"
        end
    else
        d.picks = works and FX.keys(works) or nil
        if d.picks then table.sort(d.picks, function(a, b) return a > b end) end
        d.lack = function(p, pick)
            local w = workOf(pick)
            local _, there = target(p, w)
            local _, _, _, out = N.stock(p, w)
            if not there then table.insert(out, 1, { ic = needs[1], key = "IGUI_RNR_Need_" .. needs[2] }) end
            return out
        end
        d.use = function(p, e, args)
            local w = workOf(args.pick)
            if not w or works and not works[args.pick] then return false, "IGUI_RNR_Why_notOpen" end
            local it, there, pick = target(p, w)
            if not there then return false, "IGUI_RNR_Why_lack", FX.lackWord({ { key = "IGUI_RNR_Need_" .. needs[2] } }) end
            local ok, key, a1, a2 = w.run(p, e, it, pick)
            if ok then N.pay(p, w) end
            return ok == true, key, a1, a2
        end
    end
    FX.def(abId, d)
    N.QUICK[abId] = true
end

N.quick("livestock_producer.special_cuts", 30, { "ic_steak", "carcass" })
N.quick("rancher.farm_feed", 30, { "ic_paw", "tame" })
N.quick("toolmaker.makeshift_tools", 60)
N.quick("bodywork_mechanic.body_plates", 30, { "ic_car", "panel" })
N.quick("auto_electrician.power_efficiency", 30, { "ic_energy", "gen" }, { tune = N.WORK["auto_electrician.power_efficiency"], link = N.WORK["auto_electrician.power_distribution"] })
LOG("%d crafts are done by a press", K.countOf(N.QUICK))

return N
