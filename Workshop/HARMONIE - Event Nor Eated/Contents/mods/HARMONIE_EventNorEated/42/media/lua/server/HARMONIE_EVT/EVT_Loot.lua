--============================================================================
-- HARMONIE - Event Nor Eated 1.4.0: event items are NOT in the world's loot
--
-- Owner 2026-12-18: "the Santa hat still spawns in the game's holiday boxes
-- -- cut every other source: everything comes only from zombie drops (maybe
-- other sources later, not now)". After every mod has added its loot
-- (OnPostDistributionMerge), every item type an event uses (its goals' items
-- and its drops -- the vanilla Santa hats too) is taken out of
-- ProceduralDistributions, SuburbsDistributions, Distributions and
-- VehicleDistributions: each "type", weight pair in any `items` list.
-- Sandbox NoEventItemsInLoot (true) switches it off. console.txt lists what
-- was taken out. The other half of the rule is in EVT_Server.lua: a goal
-- takes only items an event zombie dropped (marked HEVT_src).
--============================================================================

require "HARMONIE_EVT/EVT_Core"
local E = HARMONIE_EVT
E.Loot = E.Loot or {}
local L = E.Loot
local function LOG(fmt, ...) E.log("Loot", fmt, ...) end

-- every full type and short name the events use
function L.types()
    local set = {}
    for _, def in ipairs(E.list()) do
        local function add(t)
            if type(t) ~= "string" then return end
            set[t] = true
            local short = t:match("^[^%.]+%.(.+)$")
            if short then set[short] = true end
        end
        for _, g in ipairs(def.goals) do for _, t in ipairs(g.items) do add(t) end end
        for _, d in ipairs(def.drops) do add(d.item) end
    end
    return set
end

-- remove matching "type", weight pairs from every `items` list under root
function L.strip(root, set, rootName, found)
    local seen = {}
    local function walk(t, path, depth)
        if type(t) ~= "table" or seen[t] or depth > 8 then return end
        seen[t] = true
        local items = rawget(t, "items")
        if type(items) == "table" then
            local i = 1
            while i <= #items do
                local name = items[i]
                if type(name) == "string" and set[name] and type(items[i + 1]) == "number" then
                    found[#found + 1] = path .. ": " .. name
                    table.remove(items, i + 1)
                    table.remove(items, i)
                else
                    i = i + 2
                end
            end
        end
        for k, v in pairs(t) do
            if type(v) == "table" and k ~= "items" then walk(v, path .. "." .. tostring(k), depth + 1) end
        end
    end
    walk(root, rootName, 0)
end

function L.run(why)
    if L.done then return end
    L.done = true
    if E.sv("NoEventItemsInLoot") == false then
        LOG("sandbox NoEventItemsInLoot is off: event items stay in the world loot (%s)", tostring(why))
        return
    end
    local set = L.types()
    local found = {}
    local roots = { ProceduralDistributions = ProceduralDistributions and ProceduralDistributions.list,
        SuburbsDistributions = SuburbsDistributions, Distributions = Distributions, VehicleDistributions = VehicleDistributions }
    for _, name in ipairs({ "ProceduralDistributions", "SuburbsDistributions", "Distributions", "VehicleDistributions" }) do
        if type(roots[name]) == "table" then L.strip(roots[name], set, name, found) end
    end
    table.sort(found)
    LOG("event items taken out of the world loot (%s): %d entr%s%s", tostring(why), #found, #found == 1 and "y" or "ies",
        #found > 0 and (": " .. table.concat(found, ", ")) or "")
end

if Events then
    if Events.OnPostDistributionMerge then
        Events.OnPostDistributionMerge.Add(function() L.run("after the distribution merge") end)
    elseif Events.OnPreDistributionMerge then
        Events.OnPreDistributionMerge.Add(function() L.run("before the distribution merge (no post event)") end)
    end
end

return L
