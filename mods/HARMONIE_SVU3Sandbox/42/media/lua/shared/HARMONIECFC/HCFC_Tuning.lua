--[[
    HARMONIE - Car for Crash 2.0: put the tier stats into SVU3's tuning table.

    Runs right after the vehicle-tier pass of HARMONIE_SVU3PW_SkillCap (which
    gives every car its own copy of parts / models / install tables), from
    its applyTiers -- so it runs at OnInitGlobalModData, OnGameStart,
    OnServerStarted and for cars added later, on the client and the server
    alike (same numbers on both sides).

    Per model of one of our groups (HCFC.groupOfPart):
      * install.skills = {} (the craft had the skills -- owner 2026-12-02)
      * install.use = { the kit = 1 } (tsarslib's own window would ask for it)
      * uninstall.result = {} (a kit comes back from OUR removal instead)
      * armor / bullbar: protectionHealthDelta = HCFC.WEAR[tier]
      * engine: powerIncrease = HCFC.POWER[tier] (snorkel: HCFC.SNORKEL_POWER)
      * rack: containerCapacity = the tier V size (the real tier's size is
        set after the install, HCFC_Install)
      * model.__hcfc = { group, tier }
    Parts of other mods stay as they are.
]]--

require "HARMONIECFC/HCFC_Data"

local H = HCFC
local log = H.log

local function shallow(t)
    local o = {}
    for k, v in pairs(t or {}) do o[k] = v end
    return o
end

-- -> models changed
function H.applyTuning()
    if not ATA2TuningTable then H.logOnce("noTable", "ATA2TuningTable not found -- SVU3 / tsarslib missing, nothing tiered"); return 0 end
    local n, cars, skipped = 0, 0, {}
    for carName, car in pairs(ATA2TuningTable) do
        if type(car) == "table" and type(car.parts) == "table" then
            cars = cars + 1
            for partName, models in pairs(car.parts) do
                local g = H.groupOfPart(partName)
                if g and type(models) == "table" then
                    for modelName, model in pairs(models) do
                        if type(model) == "table" and type(model.install) == "table" then
                            local tier = H.tierOf(partName, modelName)
                            if (g == "armor" or g == "bullbar" or g == "engine") and not tier then
                                skipped[partName .. "/" .. modelName] = true
                            else
                                model.install = shallow(model.install)
                                model.install.skills = {}
                                local kit = H.kitForModel(partName, modelName, tier or 1)
                                model.install.use = kit and { [(kit:gsub("%.", "__"))] = 1 } or {}
                                if type(model.uninstall) == "table" then
                                    model.uninstall = shallow(model.uninstall)
                                    model.uninstall.result = {}
                                    model.uninstall.skills = {}
                                end
                                -- 2.2.0: a broken part stays on the car (HCFC_Break.lua)
                                model.removeIfBroken = false
                                if g == "armor" or g == "bullbar" then
                                    model.protectionHealthDelta = H.WEAR[tier]
                                elseif g == "engine" then
                                    model.powerIncrease = (partName == "ATA2Snorkel") and H.SNORKEL_POWER or H.POWER[tier]
                                elseif g == "rack" or g == "rackLight" then
                                    model.containerCapacity = H.CAPACITY[H.TIERS]
                                end
                                model.__hcfc = { group = g, tier = tier }
                                n = n + 1
                            end
                        end
                    end
                end
            end
        end
    end
    H.tuningGen = (H.tuningGen or 0) + 1   -- 2.0.4: kit -> car counts read again (HCFC.carsFor)
    local list = {}
    for k in pairs(skipped) do list[#list + 1] = k end
    table.sort(list)
    local key = string.format("%d|%d|%d", cars, n, #list)
    if H.lastTuningLog ~= key then
        H.lastTuningLog = key
        log("tier stats put on %d models of %d cars%s", n, cars,
            #list > 0 and (" -- no tier for (left as SVU3 has them): " .. table.concat(list, ", ")) or "")
    end
    return n
end

return H
