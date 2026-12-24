-- TWA 1.8.2 (owner 2026-12-04: "หอกพังง่ายเกินไป อยากให้เท่าคนอื่นๆใน tier เดียวกัน"):
-- every spear TWA makes lasts like the other weapons of its tier. The floors
-- are in HARMONIE_TWA_SpearData.lua (tools/fix_spears.py; our own spears' item
-- scripts already carry them).
--   * the VANILLA spears' scripts get them by DoParam at boot and per world
--     (only ever raised: a script that already has more keeps it);
--   * a spear made before (any of them) is raised when it is equipped: max
--     condition and its head keep the same share of wear, the wear 1:N goes up.
require "HARMONIE_TWA_SpearData"
require "HARMONIE_TWA_WeaponState"

local D = TWASpearDurability
local function log(fmt, ...)
    if TWALog then TWALog("Spear", fmt, ...) end
end

function D.applyScripts(why)
    local sm = ScriptManager and ScriptManager.instance
    if not sm then return end
    local n, failed, heads = 0, 0, 0
    for full, v in pairs(D.T) do
        if full:sub(1, 5) == "Base." then
            local it = sm:getItem(full)
            if it then
                local cur = it.getConditionMax and it:getConditionMax() or 0
                local ok1 = true
                if cur < v[1] then ok1 = pcall(function() it:DoParam("ConditionMax = " .. tostring(v[1])) end) end
                local ok2 = true
                local curL = it.getConditionLowerChance and it:getConditionLowerChance() or nil
                if type(curL) ~= "number" or curL < v[2] then
                    ok2 = pcall(function() it:DoParam("ConditionLowerChanceOneIn = " .. tostring(v[2])) end)
                end
                -- its head too, when it has one below the floor (a head that stays
                -- low breaks before the rest and caps the sharpness). 1.8.23: the
                -- 1.8.3 way never worked -- the script has no getter for a head, and
                -- DoParam does not reach the attributes once the scripts are loaded
                local ok3 = true
                TWAWeaponState.types[full] = nil
                local p = TWAWeaponState.pristine(full)
                if p and p.head and (p.h < v[1] or p.hm < v[1] or p.h < p.hm) then
                    ok3 = TWAWeaponState.setScriptHead(full, math.max(v[1], p.hm))
                    if ok3 then heads = heads + 1 end
                end
                if ok1 and ok2 and ok3 then n = n + 1 else failed = failed + 1 end
            end
        end
    end
    log("vanilla spears given their tier's durability (%s): %d (heads raised %d), failed %d", tostring(why), n, heads, failed)
end

-- keep the same share when a maximum goes up
local function raiseMax(item, getMax, setMax, getCur, setCur, want)
    if not (item[getMax] and item[setMax]) then return false end
    local mx = item[getMax](item)
    if type(mx) ~= "number" or mx >= want then return false end
    local cur = item[getCur] and item[getCur](item) or mx
    item[setMax](item, want)
    if item[setCur] then item[setCur](item, math.min(want, math.ceil(cur * want / math.max(1, mx)))) end
    return true
end

function D.raise(item)
    if not item or not item.getFullType then return end
    local v = D.T[item:getFullType()]
    if not v then return end
    local did = false
    local ok, err = pcall(function()
        local head = item.hasHeadCondition and item:hasHeadCondition()
        local hMax, hCur = head and item:getHeadConditionMax() or nil, head and item:getHeadCondition() or nil
        if raiseMax(item, "getConditionMax", "setConditionMax", "getCondition", "setCondition", v[1]) then did = true end
        -- 1.8.23: read before the condition max goes up (without an attribute of
        -- its own a head's max IS the condition max)
        if hMax and hMax > 0 and hMax < v[1] and TWAWeaponState.setHeadMax(item, v[1]) then
            item:setHeadCondition(math.min(v[1], math.ceil(hCur * v[1] / hMax)))
            did = true
        end
        if item.getConditionLowerChance and item.setConditionLowerChance and item:getConditionLowerChance() < v[2] then
            item:setConditionLowerChance(v[2])
            did = true
        end
    end)
    if not ok then
        log("raising %s FAILED: %s", tostring(item:getFullType()), tostring(err))
    elseif did then
        log("%s raised to its tier's durability (max %d, 1:%d)", tostring(item:getFullType()), v[1], v[2])
    end
end

if Events and not D.registered then
    D.registered = true
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() D.applyScripts("boot") end) end
    if Events.OnInitWorld then Events.OnInitWorld.Add(function() D.applyScripts("world") end) end
    if Events.OnEquipPrimary then Events.OnEquipPrimary.Add(function(character, item) D.raise(item) end) end
end
