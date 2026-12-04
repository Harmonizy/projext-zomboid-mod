-- TWA 1.8.0: the Ragnarok weapons' own features (from "Ragnarok Weapons" by
-- Fen, Workshop 3845934624, reused with permission). The weapons themselves
-- are TWA recipes (HARMONIE_TWA_RecipeData.lua, tools/gen_ragnarok.py).
--   * Damascus edge: a Damascus weapon keeps only this share of each
--     sharpness loss (0.5 = it dulls half as fast). Its slower CONDITION loss
--     is in the item scripts (ConditionLowerChanceOneIn doubled). The
--     sharpness part runs in client/HARMONIE_TWA_RagnarokEdge.lua.
--   * Weld repair (scripts/TWA_repair_Rok.txt, OnCreate TWARok.OnWeldRepair):
--       plain:    25 percent at Welding 3, +3 per level above, max 40
--       Damascus: 20 percent at Welding 5, +3 per level above, max 35
--       each earlier repair lowers it by 10 percent (never below 40 percent
--       of the full amount); steel stock (Steel Piece, Quarter Steel Rod)
--       repairs 1.5 times as much and each earlier repair costs only 5
--       percent (both scaled by the share of steel stock used).
TWARok = TWARok or {}

local MOD = "HARMONIE_TheWayToAttack."

TWARok.DamascusEdge = {}
for _, id in ipairs({ "RokKnifeDamascus", "RokBowieDamascus", "RokKatanaDamascus", "RokKukriDamascus",
                      "RokHatchetDamascus", "RokFrostAxeDamascus", "RokWarAxeDamascus", "RokSwordDamascus",
                      "RokLongswordDamascus", "RokSpearDamascus", "RokPoleaxeDamascus" }) do
    TWARok.DamascusEdge[MOD .. "TWA_" .. id] = 0.5
end

TWARok.Weld = { base = 0.25, req = 3, cap = 0.40, dBase = 0.20, dReq = 5, dCap = 0.35, perLevel = 0.03,
                perRepair = 0.10, floor = 0.40, steelBonus = 0.5, steelPerRepair = 0.05 }
TWARok.WeldSteel = { ["Base.SteelPiece"] = true, ["Base.SteelRodQuarter"] = true }
TWARok.WeldScrap = { ["Base.IronScrap"] = true, ["Base.SteelScrap"] = true, ["Base.ScrapMetal"] = true }

function TWARok.isRok(fullType)
    return type(fullType) == "string" and string.find(fullType, "^HARMONIE_TheWayToAttack%.TWA_Rok") ~= nil
end

function TWARok.WeldRepairAmount(weapon, weldLevel, steelShare)
    local W = TWARok.Weld
    local base, req, cap = W.base, W.req, W.cap
    if TWARok.DamascusEdge[weapon:getFullType()] then base, req, cap = W.dBase, W.dReq, W.dCap end
    local pct = math.min(cap, base + W.perLevel * math.max(0, (weldLevel or 0) - req))
    local n = weapon:getHaveBeenRepaired() or 0
    local share = steelShare or 0
    local per = W.perRepair + (W.steelPerRepair - W.perRepair) * share
    local mult = math.max(W.floor, 1 - per * n) * (1 + W.steelBonus * share)
    return math.max(1, math.floor(weapon:getConditionMax() * pct * mult + 0.5))
end

function TWARok.OnWeldRepair(craftRecipeData, character)
    if not craftRecipeData then return end
    local list = craftRecipeData.getAllInputItems and craftRecipeData:getAllInputItems()
    if (not list or list:isEmpty()) and craftRecipeData.getAllKeepInputItems then list = craftRecipeData:getAllKeepInputItems() end
    if not list then return end
    local weapon
    for i = 0, list:size() - 1 do
        local it = list:get(i)
        if it and instanceof(it, "HandWeapon") and TWARok.isRok(it:getFullType()) then weapon = it end
    end
    if not weapon then return end
    local steel, metal = 0, 0
    local used = craftRecipeData.getAllConsumedItems and craftRecipeData:getAllConsumedItems()
    if used then
        for i = 0, used:size() - 1 do
            local t = used:get(i) and used:get(i):getFullType()
            if TWARok.WeldSteel[t] then steel = steel + 1; metal = metal + 1
            elseif TWARok.WeldScrap[t] then metal = metal + 1 end
        end
    end
    local share = metal > 0 and steel / metal or 0
    local lvl = character and character:getPerkLevel(Perks.MetalWelding) or 0
    local add = TWARok.WeldRepairAmount(weapon, lvl, share)
    weapon:setCondition(math.min(weapon:getConditionMax(), weapon:getCondition() + add))
    weapon:setHaveBeenRepaired((weapon:getHaveBeenRepaired() or 0) + 1)
    if syncItemFields and character then pcall(syncItemFields, character, weapon) end
    if syncHandWeaponFields and character then pcall(syncHandWeaponFields, character, weapon) end
end
