-- TWA 1.8.1 (owner 2026-12-04): the Ragnarok weapons' weld repair is a GEM
-- ability now -- any finished TWA weapon with a Topaz (Refined or better) in
-- a socket can be weld-repaired from its right-click menu
-- (client/HARMONIE_TWA_GemWeldMenu.lua -> TWA_GemWeldAction).
--   needs: Welding 3, a welding mask, a blowtorch with N uses and N pieces of
--          metal (Steel Piece / Quarter Steel Rod, or Iron / Steel / Scrap
--          metal); N = 1 / 2 / 3 by the weapon's weight (<= 1.2 / <= 1.8 /
--          heavier) -- the original small / medium / large recipes;
--   gives: the original amount (25 percent of max condition at Welding 3, +3
--          per level, max 40; each earlier repair -10 percent, never below 40
--          percent of it; steel stock x1.5 and only -5 percent per earlier
--          repair) times the Topaz's step (Refined 20 ... Pure 100 percent).
-- Bag, nearby containers and the floor count (TWASources), like crafting.
require "HARMONIE_TWA_GemSocket"
require "HARMONIE_TWA_Procedures"
require "HARMONIE_TWA_Sources"

TWAGemWeld = TWAGemWeld or {}
local W = TWAGemWeld

W.SKILL = 3
W.XP = 12
W.MASKS = { "Base.WeldingMask" }
W.TORCHES = { "Base.BlowTorch" }
W.STEEL = { "Base.SteelPiece", "Base.SteelRodQuarter" }
W.SCRAP = { "Base.IronScrap", "Base.SteelScrap", "Base.ScrapMetal" }
W.F = { base = 0.25, cap = 0.40, perLevel = 0.03, perRepair = 0.10, floor = 0.40, steelBonus = 0.5, steelPerRepair = 0.05 }

-- The Topaz's share (0 = none / Raw).
function W.factor(weapon)
    if not weapon or not TWAGemSocket.canUse(weapon) then return 0 end
    return TWAGemSocket.totalBonus(weapon).Weld or 0
end

function W.size(weapon)
    local w = weapon.getActualWeight and weapon:getActualWeight() or 1
    if w <= 1.2 then return 1 elseif w <= 1.8 then return 2 end
    return 3
end

-- How much one repair gives back.
function W.amount(weapon, weldLevel, steelShare, factor)
    local F = W.F
    local pct = math.min(F.cap, F.base + F.perLevel * math.max(0, (weldLevel or 0) - W.SKILL))
    local n = weapon:getHaveBeenRepaired() or 0
    local share = steelShare or 0
    local per = F.perRepair + (F.steelPerRepair - F.perRepair) * share
    local mult = math.max(F.floor, 1 - per * n) * (1 + F.steelBonus * share)
    return math.max(1, math.floor(weapon:getConditionMax() * pct * mult * (factor or 0) + 0.5))
end

local function countTypes(src, types)
    local n = 0
    for _, t in ipairs(types) do n = n + src:getItemCountRecurse(t) end
    return n
end

-- Can `player` weld-repair `weapon` now? -> ok, reason text key, size
function W.check(player, weapon)
    if not player or not weapon then return false, "IGUI_TWA_Weld_NoTopaz" end
    if W.factor(weapon) <= 0 then return false, "IGUI_TWA_Weld_NoTopaz" end
    if weapon:getCondition() >= weapon:getConditionMax() then return false, "IGUI_TWA_Weld_Full" end
    if player:getPerkLevel(Perks.MetalWelding) < W.SKILL then return false, "IGUI_TWA_Weld_Skill" end
    local src = TWASources.get(player)
    local n = W.size(weapon)
    if countTypes(src, W.MASKS) < 1 then return false, "IGUI_TWA_Weld_Mask", n end
    if (TWAProcedures.CountUses(src, W.TORCHES) or 0) < n then return false, "IGUI_TWA_Weld_Torch", n end
    if countTypes(src, W.STEEL) + countTypes(src, W.SCRAP) < n then return false, "IGUI_TWA_Weld_Metal", n end
    return true, nil, n
end

-- Server in multiplayer, local in single player: take the torch uses and the
-- metal (steel first -- it repairs more), mend the weapon. -> added or nil
function W.doRepair(player, weapon)
    local ok, why, n = W.check(player, weapon)
    if not ok then
        TWALog("Weld", "%s: weld repair of %s REFUSED (%s)", TWALogName(player), TWALogType(weapon), tostring(why))
        return nil
    end
    local src = TWASources.get(player)
    TWAProcedures.ConsumeUses(src, W.TORCHES, n, player)
    local steel = 0
    for i = 1, n do
        local it, isSteel
        for _, t in ipairs(W.STEEL) do
            it = src:getFirstTypeEvalRecurse(t)
            if it then isSteel = true break end
        end
        if not it then
            for _, t in ipairs(W.SCRAP) do
                it = src:getFirstTypeEvalRecurse(t)
                if it then break end
            end
        end
        if it then
            TWAProcedures.RemoveOne(src, it)
            if isSteel then steel = steel + 1 end
        end
    end
    local lvl = player:getPerkLevel(Perks.MetalWelding)
    local add = W.amount(weapon, lvl, steel / n, W.factor(weapon))
    local before = weapon:getCondition()
    weapon:setCondition(math.min(weapon:getConditionMax(), before + add))
    weapon:setHaveBeenRepaired((weapon:getHaveBeenRepaired() or 0) + 1)
    if addXp then addXp(player, Perks.MetalWelding, W.XP) else player:getXp():AddXP(Perks.MetalWelding, W.XP) end
    if syncItemFields then pcall(syncItemFields, player, weapon) end
    if syncHandWeaponFields then pcall(syncHandWeaponFields, player, weapon) end
    TWALog("Weld", "%s weld-repaired %s: %s -> %s (+%s, %d metal, %d steel, Welding %d, Topaz x%.1f)", TWALogName(player),
        TWALogType(weapon), tostring(before), tostring(weapon:getCondition()), tostring(add), n, steel, lvl, W.factor(weapon))
    return add
end
