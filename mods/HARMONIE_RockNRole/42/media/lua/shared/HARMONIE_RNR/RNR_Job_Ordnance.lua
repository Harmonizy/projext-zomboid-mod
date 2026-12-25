--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 25 Ordnance Specialist (Maintenance + Smithing)
--
--   Weapon Inspection   right-click a weapon: state, how often it was mended,
--                       how much the next repair gives (client/RNR_Things.lua)
--   Upkeep              a repair of a weapon gives 15 percent more
--   Part Salvage        a broken weapon becomes material
--   Weapon Balance      lighter in the hand (10 percent less endurance) or
--                       sturdier (15 percent less wear); can be done again
--   Reforge             ULTIMATE: the melee weapon in your hand back to 90
--                       percent, and one repair less in its history
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Ordnance = K.Ordnance or {}
local J = K.Ordnance
local function LOG(fmt, ...) K.log("Ordnance", fmt, ...) end
local ID = "weaponsmith."
local UPKEEP, PARTS, BALANCE, FORGE = ID .. "efficient_repair", ID .. "part_salvage", ID .. "weapon_balance", ID .. "reforge"
J.MORE, J.TO = 0.15, 0.90
local function num(o, m) return tonumber(call(o, m)) end
local function gun(it) return call(it, "isRanged") == true end

FX.def(ID .. "damage_analysis", {})

-- ------------------------------------------------------------------ repairs give more
FX.def(UPKEEP, {})
function J.better(p, it, before)
    local c, m = num(it, "getCondition"), num(it, "getConditionMax")
    if not c or not before or c <= before or not m then return end
    local want = (c - before) * J.MORE
    -- a repair of 4 gives 0.6: 60 times out of 100 one more
    local n = math.floor(want)
    if FX.rand(100) < (want - n) * 100 then n = n + 1 end
    n = math.min(n, m - c)
    if n <= 0 then return end
    call(it, "setCondition", c + n)
    N.sync(p, it)
    LOG("%s: a repair gave %d more", K.nameOf(p), n)
    FX.tell(p, "IGUI_RNR_Msg_upkeep", tostring(n))
end
FX.finished("ISFixAction", UPKEEP, function(a, before) if instanceof(a.item, "HandWeapon") then J.better(a.character, a.item, before) end end, function(a) return num(a.item, "getCondition") end)
-- the repairs of the crafting window: which weapon got better?
N.LOOK_RECIPES[#N.LOOK_RECIPES + 1] = function(p, name, look)
    if not K.RECIPES.fix[name] or not K.has(p, UPKEEP) then return end
    look.cond = {}
    N.walk(p, function(it) if instanceof(it, "HandWeapon") then look.cond[#look.cond + 1] = { it, num(it, "getCondition") } end end)
end
N.on("recipe", UPKEEP, function(p, name, new, used, action, look)
    for _, q in ipairs(look.cond or {}) do J.better(p, q[1], q[2]) end
end)

-- ------------------------------------------------------------------ material from a broken one
FX.def(PARTS, {})
function J.broken(it) return it ~= nil and instanceof(it, "HandWeapon") and (num(it, "getCondition") or 1) <= 0 end
-- what comes out: by its weight, metal or wood
function J.salvage(it)
    local n = math.max(1, math.min(4, math.floor((num(it, "getActualWeight") or 1) + 0.5)))
    if gun(it) then return { { "Base.ScrapMetal", n }, { "Base.Screws", 3 } } end
    if M.metal(it) then return { { "Base.ScrapMetal", n } } end
    return { { "Base.UnusableWood", math.min(2, n) } }
end
M.itemWork(PARTS, {
    sec = 5, tool = M.tool("hammer"),
    test = function(p, it)
        if not J.broken(it) then return false, "IGUI_RNR_Why_notBroken" end
        if call(it, "isFavorite") == true then return false, "IGUI_RNR_Why_star" end
        return true
    end,
    run = function(p, e, it)
        local list, all = J.salvage(it), 0
        local name = N.name(it)
        if it == call(p, "getPrimaryHandItem") or it == call(p, "getSecondaryHandItem") then call(p, "removeFromHands", it) end
        N.remove(p, it)
        for _, q in ipairs(list) do for _ = 1, q[2] do if N.give(p, q[1]) then all = all + 1 end end end
        FX.xp(p, "Maintenance", 5)
        LOG("%s took %s apart: %d piece(s)", K.nameOf(p), name, all)
        return true, "IGUI_RNR_Msg_salvage", tostring(all)
    end,
})

-- ------------------------------------------------------------------ balance
FX.def(BALANCE, {})
M.itemWork(BALANCE, {
    sec = 7, picks = { "swift", "sturdy" }, tool = M.tool("hammer"), needs = { M.need("strips", "strong", "LeatherStrips", 2), M.need("tape", "needle", "DuctTape", 1, true, { "base:tape" }) },
    test = function(p, it, pick)
        if not M.melee(it) or (num(it, "getCondition") or 0) <= 0 then return false, "IGUI_RNR_Why_noMelee" end
        if pick and (M.note(it) or {}).bal == (pick == "swift" and "light" or "sturdy") then return false, "IGUI_RNR_Why_sameChoice" end
        return true
    end,
    run = function(p, e, it, pick)
        if pick ~= "swift" and pick ~= "sturdy" then return false, "IGUI_RNR_Why_craftNeeds" end
        M.setNote(p, it, function(n) n.bal, n.by = pick == "swift" and "light" or "sturdy", K.nameOf(p) end)
        FX.xp(p, "Maintenance", 10)
        LOG("%s balanced %s: %s", K.nameOf(p), N.name(it), pick)
        return true, "IGUI_RNR_Msg_bal_" .. pick
    end,
})

-- ------------------------------------------------------------------ reforge
J.FORGE = { needs = { M.need("scrap", "gear", "ScrapMetal", 3) }, tool = M.tool("hammer") }
FX.def(FORGE, {
    cd = 1800, lack = N.lacks(J.FORGE, { { "ic_sword", "melee", function(p) return M.held(p) ~= nil end } }),
    use = function(p)
        local w = M.held(p)
        if not w then return false, "IGUI_RNR_Why_noMelee" end
        local max, c = num(w, "getConditionMax") or 0, num(w, "getCondition") or 0
        local want = math.floor(max * J.TO + 0.5)
        if c >= want then return false, "IGUI_RNR_Why_whole" end
        if not N.stock(p, J.FORGE) then return false, "IGUI_RNR_Why_forgeNeeds" end
        N.pay(p, J.FORGE)
        call(w, "setCondition", want)
        local hm = call(w, "hasHeadCondition") == true and num(w, "getHeadConditionMax") or nil
        if hm and (num(w, "getHeadCondition") or hm) < hm * J.TO then call(w, "setHeadCondition", math.floor(hm * J.TO + 0.5)) end
        local r = num(w, "getHaveBeenRepaired") or 0
        call(w, "setHaveBeenRepaired", math.max(0, r - 1))
        N.sync(p, w)
        LOG("%s reforged %s: %.0f -> %d, repairs %.0f -> %.0f", K.nameOf(p), N.name(w), c, want, r, math.max(0, r - 1))
        return true, "IGUI_RNR_Msg_reforge", string.format("%.0f", c), tostring(want)
    end,
})

return J
