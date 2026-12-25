--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 26 Blacksmith (Smithing + Welding)
--
--   Metal Analysis   right-click metal: iron or steel, how much, what it is
--                    good for (client/RNR_Things.lua)
--   Heat Control     15 of 100 pieces of coal are left over when you work with
--                    fire
--   Alloying         steel from iron, and alloy for the work of others
--   Forged Parts     weapons and heads you forge wear 15 percent less, also in
--                    the weapon made of them
--   Master Alloy     ULTIMATE: one piece of special metal, light, strong or
--                    tough: work it into a metal weapon
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Smith = K.Smith or {}
local J = K.Smith
local function LOG(fmt, ...) K.log("Smith", fmt, ...) end
local ID = "metalsmith."
local HEAT, ALLOY, PARTS, MASTER = ID .. "heat_control", ID .. "advanced_alloy", ID .. "reinforced_components", ID .. "master_alloy"
J.FUEL, J.ALLOY = 0.15, "Base.RNR_Alloy"
J.KINDS = { light = "Base.RNR_AlloyLight", strong = "Base.RNR_AlloyStrong", tough = "Base.RNR_AlloyTough" }
J.IRON = N.set({ "IronBarQuarter", "IronChunk" })
J.STEEL = N.set({ "SteelBarQuarter", "SteelChunk" })

FX.def(ID .. "metal_identification", {})
FX.def(HEAT, {})
N.on("recipe", HEAT, function(p, name, new, used) if K.RECIPES.fuel[name] then M.fuelBack(p, used, J.FUEL, "heat control") end end)

local function coal(n) return { types = M.COAL, n = n, ic = "ic_fire", key = "IGUI_RNR_Need_coal" } end
local IRON, STEEL = { types = J.IRON, n = 2, ic = "ic_iron", key = "IGUI_RNR_Need_iron" }, { types = J.STEEL, n = 1, ic = "ic_iron", key = "IGUI_RNR_Need_steel" }
FX.def(ALLOY, {})
N.craft(ALLOY, {
    { id = "steel", out = "Base.SteelBarQuarter", ic = "ic_iron", sec = 6, needs = { IRON, coal(2) }, tool = M.tool("tongs"), xp = { "Blacksmith", 10 } },
    { id = "alloy", out = J.ALLOY, ic = "ic_iron", sec = 7, needs = { STEEL, M.need("copper", "copper", { "CopperScrap" }, 1), coal(2) }, tool = M.tool("tongs"), xp = { "Blacksmith", 15 } },
})

FX.def(PARTS, {})
N.on("recipe", PARTS, function(p, name, new)
    if not K.RECIPES.metal[name] then return end
    for _, it in ipairs(new) do
        local t = tostring(call(it, "getFullType"))
        if instanceof(it, "HandWeapon") or t:find("Head", 1, true) or t:find("Blade", 1, true) then
            M.setNote(p, it, function(n) n.hard, n.by = true, K.nameOf(p) end)
            K.logOnce("hard:" .. K.nameOf(p), "Smith", "%s: forged things wear less (logged once)", K.nameOf(p))
        end
    end
end)

-- ------------------------------------------------------------------ master alloy: the metal, then the work with it
J.MASTER = { needs = { M.need("alloy", "iron", "RNR_Alloy", 2), coal(4) }, tool = M.tool("tongs") }
FX.def(MASTER, {
    cd = 1800, picks = { "alloyLight", "alloyStrong", "alloyTough" }, lack = N.lacks(J.MASTER),
    use = function(p, e, args)
        local kind = args.pick == "alloyStrong" and "strong" or args.pick == "alloyTough" and "tough" or "light"
        if not N.stock(p, J.MASTER) then return false, "IGUI_RNR_Why_alloyNeeds" end
        N.pay(p, J.MASTER)
        if not N.give(p, J.KINDS[kind], function(it) call(it, "getModData").RNR_by = K.nameOf(p) end) then return false, "IGUI_RNR_Why_alloyNeeds" end
        LOG("%s made a master alloy (%s)", K.nameOf(p), kind)
        return true, "IGUI_RNR_Msg_alloy", "IGUI_RNR_Pick_" .. (args.pick or "alloyLight")
    end,
})
local function take(kind) return { sec = 8, needs = { { types = { [J.KINDS[kind]] = true }, n = 1, ic = "ic_iron", key = "IGUI_RNR_Need_master" } }, tool = M.tool("hammer") } end
M.itemWork(MASTER, {
    sec = 8, picks = { "alloyLight", "alloyStrong", "alloyTough" },
    sub = { alloyLight = take("light"), alloyStrong = take("strong"), alloyTough = take("tough") },
    test = function(p, it, pick)
        if not M.melee(it) or not M.metal(it) then return false, "IGUI_RNR_Why_noMetal" end
        if (M.note(it) or {}).alloy then return false, "IGUI_RNR_Why_alloyed" end
        local any = false
        for kind, t in pairs(J.KINDS) do if (not pick or pick:gsub("^alloy", ""):lower() == kind) and N.has(p, { [t] = true }) then any = true end end
        if not any then return false, "IGUI_RNR_Why_craftNeeds" end
        return true
    end,
    run = function(p, e, it, pick)
        if not pick then return false, "IGUI_RNR_Why_craftNeeds" end
        local kind = pick:gsub("^alloy", ""):lower()
        M.setNote(p, it, function(n) n.alloy, n.by = kind, K.nameOf(p) end)
        FX.xp(p, "Blacksmith", 25)
        LOG("%s worked %s alloy into %s", K.nameOf(p), kind, N.name(it))
        return true, "IGUI_RNR_Msg_alloyed", "IGUI_RNR_Pick_" .. pick
    end,
})

return J
