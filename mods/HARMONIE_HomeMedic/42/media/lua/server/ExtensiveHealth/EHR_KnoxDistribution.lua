--[[
    Extensive Health Rework B42
    Knox Cure Item Distribution

    These ultra-rare items ONLY spawn in the Military Research Facility
    near Rosewood (X: 5564, Y: 12476) - specifically in the basements.

    Spawn Tiers by Depth:
    - Basement Level 1 (z=-1): Phalanx Pills, Antibody Test, Immunobooster
    - Basement Level 2+ (z<=-2): Gene Therapy Kit (rarest)

    v1.0.0
]]--

EHR = EHR or {}
EHR.KnoxDistribution = {}

-- ============================================
-- MILITARY RESEARCH FACILITY BOUNDS
-- ============================================

-- Facility location bounds (generous padding)
EHR.KnoxDistribution.FacilityBounds = {
    minX = 5480,
    maxX = 5660,
    minY = 12390,
    maxY = 12560,
}

-- ============================================
-- SPAWN CONFIGURATION
-- ============================================

-- Items that can spawn at basement level 1 (z = -1)
EHR.KnoxDistribution.Basement1Items = {
    { item = "ExtensiveHealth.PhalanxPills", chance = 3 },
    { item = "ExtensiveHealth.AntibodyTestKit", chance = 4 },
    { item = "ExtensiveHealth.ImmunoboosterShot", chance = 2 },
}

-- Items that can spawn at basement level 2+ (z <= -2)
EHR.KnoxDistribution.Basement2Items = {
    { item = "ExtensiveHealth.GeneTherapyKit", chance = 1 },  -- Ultra rare
    { item = "ExtensiveHealth.PhalanxPills", chance = 5 },
    { item = "ExtensiveHealth.AntibodyTestKit", chance = 6 },
    { item = "ExtensiveHealth.ImmunoboosterShot", chance = 4 },
}

-- Container types that can hold Knox items
EHR.KnoxDistribution.ValidContainers = {
    ["crate"] = true,
    ["metal_shelves"] = true,
    ["shelves"] = true,
    ["counter"] = true,
    ["desk"] = true,
    ["filingcabinet"] = true,
    ["locker"] = true,
    ["militarycrate"] = true,
    ["medicalcabinet"] = true,
    ["militarylocker"] = true,
    ["cardboardbox"] = true,
    ["bin"] = true,
    ["wardrobe"] = true,
    ["dresser"] = true,
}

-- ============================================
-- UTILITY FUNCTIONS
-- ============================================

--[[
    Check if coordinates are within the Military Research Facility
]]--
function EHR.KnoxDistribution.IsInFacility(x, y)
    local bounds = EHR.KnoxDistribution.FacilityBounds
    return x >= bounds.minX and x <= bounds.maxX and
           y >= bounds.minY and y <= bounds.maxY
end

--[[
    Check if a container type is valid for Knox item spawns
]]--
function EHR.KnoxDistribution.IsValidContainer(containerType)
    if not containerType then return false end
    local lowerType = string.lower(containerType)

    -- Check exact match
    if EHR.KnoxDistribution.ValidContainers[lowerType] then
        return true
    end

    -- Check partial match (for variations like "metal_shelves_2")
    for validType, _ in pairs(EHR.KnoxDistribution.ValidContainers) do
        if string.find(lowerType, validType) then
            return true
        end
    end

    return false
end

--[[
    Roll for item spawn based on chance (out of 100)
]]--
function EHR.KnoxDistribution.RollSpawn(chance)
    -- 1.3.19: hundredths, so a chance like 0.5 percent works
    local roll = ZombRand(10000) + 1
    return roll <= math.floor((tonumber(chance) or 0) * 100 + 0.5)
end

function EHR.KnoxDistribution.GeneChance()
    local t = SandboxVars and SandboxVars.ExtensiveHealthRework
    local v = t and tonumber(t.GeneTherapyChance)
    if not v or v ~= v then v = 1 end
    return math.max(0, math.min(100, v))
end

-- ============================================
-- CONTAINER FILL HANDLER
-- ============================================

--[[
    Check if Knox Cure items are enabled in sandbox settings
]]--
function EHR.KnoxDistribution.IsEnabled()
    if SandboxVars and SandboxVars.ExtensiveHealthRework then
        return SandboxVars.ExtensiveHealthRework.KnoxCureItemsEnabled ~= false
    end
    return true  -- Default enabled
end

--[[
    Called when a container is filled with loot
    Adds Knox cure items to containers in the Military Research Facility basements
]]--
function EHR.KnoxDistribution.OnFillContainer(roomName, containerType, container)
    -- Check if Knox items are enabled
    if not EHR.KnoxDistribution.IsEnabled() then return end

    -- B42.19 can invoke OnFillContainer with the distribution descriptor
    -- ItemPickerJava$ItemPickerContainer in some UI-driven refill paths. That
    -- object is not an inventory ItemContainer and exposes neither getParent()
    -- nor AddItem(). Never index it as though it were one.
    if not container or not instanceof or not instanceof(container, "ItemContainer") then
        return
    end

    -- Reject corpses, bags, and unrelated inventory containers before touching
    -- their world position.
    if not EHR.KnoxDistribution.IsValidContainer(containerType) then
        return
    end

    -- World loot containers expose their owning square directly. This is safer
    -- than assuming every possible parent implements getX/getY/getZ.
    local square = container:getSourceGrid()
    if not square then return end

    local x, y, z = square:getX(), square:getY(), square:getZ()
    if x == nil or y == nil or z == nil then return end

    -- Must be in the facility
    if not EHR.KnoxDistribution.IsInFacility(x, y) then
        return
    end

    -- Must be in a basement (z < 0)
    if z >= 0 then
        return
    end

    -- Select item list based on depth
    local itemList
    if z <= -2 then
        -- Deep basement - all items including Gene Therapy
        itemList = EHR.KnoxDistribution.Basement2Items
    else
        -- First basement - common Knox items only
        itemList = EHR.KnoxDistribution.Basement1Items
    end

    -- Roll for each item
    -- HTS 1.3.19 (owner 2026-12-17: "does gene therapy drop, is it bugged?"):
    -- it does (facility basement 2 only, rare); its chance is sandbox
    -- GeneTherapyChance (percent, default 1, decimals allowed) and every
    -- Knox item that spawns is logged with where it went.
    for _, itemData in ipairs(itemList) do
        local chance = itemData.chance
        if itemData.item == "ExtensiveHealth.GeneTherapyKit" then chance = EHR.KnoxDistribution.GeneChance() end
        if EHR.KnoxDistribution.RollSpawn(chance) then
            local ok = pcall(function()
                container:AddItem(itemData.item)
            end)
            print(string.format("[EHR][KnoxLoot] %s spawned in %s at %d,%d,%d (chance %.2f%%)%s", tostring(itemData.item), tostring(containerType),
                x, y, z, chance, ok and "" or " -- AddItem FAILED"))
        end
    end
end

-- ============================================
-- EVENT REGISTRATION
-- ============================================

if not EHR.KnoxDistribution._registered then
    EHR.KnoxDistribution._registered = true

    -- Register container fill event
    Events.OnFillContainer.Add(EHR.KnoxDistribution.OnFillContainer)

    print("[EHR] Knox Cure distribution registered for Military Research Facility")
    print("[EHR] Knox items spawn location: X:5480-5660, Y:12390-12560 (basements)")
    print("[EHR] Knox items can be disabled via sandbox setting: EHR: Knox Virus Cure")
end
