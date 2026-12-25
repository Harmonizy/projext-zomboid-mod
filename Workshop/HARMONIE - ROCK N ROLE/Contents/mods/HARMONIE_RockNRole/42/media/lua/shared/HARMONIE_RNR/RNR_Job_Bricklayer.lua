--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 31 Bricklayer (Pottery + Masonry)
--
--   Material Estimate   what you carry for walls, and what it is enough for
--                       (client/RNR_Things.lua)
--   Mortar Mixing       clay cement, concrete and plaster: 20 percent less time
--   Fire Bricks         bricks that stand heat, for the Industrial Furnace
--   Reinforced Wall     walls you build with Masonry stand 20 percent more
--   Industrial Furnace  ULTIMATE: one furnace, kiln or forge for good: 25
--                       percent of the fuel is left over and the work there
--                       takes 20 percent less time, for everyone
--============================================================================

require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Job_Inventor"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Bricklayer = K.Bricklayer or {}
local J = K.Bricklayer
local function LOG(fmt, ...) K.log("Bricklayer", fmt, ...) end
local ID = "kiln_builder."
local MIX, FIRE, WALL, OVEN = ID .. "mortar_mixing", ID .. "fire_bricks", ID .. "reinforced_wall", ID .. "industrial_furnace"
J.FASTER, J.STRONG, J.FUEL, J.QUICK, J.BRICK = 0.20, 0.20, 0.25, 0.20, "Base.RNR_FireBrick"
J.FUELS = N.set({ "Charcoal", "CharcoalCrafted", "Coke", "Log" })

FX.def(ID .. "material_estimate", {})
FX.def(MIX, {})
FX.work({ "ISHandcraftAction" }, MIX, function(p, a) return K.RECIPES.mortar[K.Inventor.recipe(a)] and J.FASTER or 0 end)

FX.def(FIRE, {})
N.craft(FIRE, {
    { id = "firebrick", out = J.BRICK, n = 2, ic = "ic_wall", sec = 5, xp = { "Masonry", 10 },
        needs = { M.need("brick", "wall", "ClayBrick", 2), M.need("clay", "jar", "Clay", 2), M.need("lime", "stone", { "Quicklime", "Limestone" }, 1, nil, { "base:limestone" }) } },
})

FX.def(WALL, {})
M.built(WALL, function(p, made, recipe)
    if not M.wants(recipe, "Masonry") then return end
    local n = 0
    for _, o in ipairs(made) do
        local max = instanceof(o, "IsoThumpable") and tonumber(call(o, "getMaxHealth")) or nil
        if max and max > 0 and not (M.has(o) or {}).wall then
            local to = math.floor(max * (1 + J.STRONG) + 0.5)
            call(o, "setMaxHealth", to)
            call(o, "setHealth", to)
            M.mark(o, function(q) q.wall = J.STRONG end)
            call(o, "sync")
            n = n + 1
        end
    end
    if n > 0 then
        LOG("%s built %d stronger wall(s)", K.nameOf(p), n)
        FX.tell(p, "IGUI_RNR_Msg_wall")
    end
end)

-- ------------------------------------------------------------------ a place where people work with fire: its own list of recipes says so
function J.isOven(o)
    if not o or not ComponentType or not ComponentType.CraftBench or not o.getComponent then return false end
    local list = call(call(o, "getComponent", ComponentType.CraftBench), "getRecipes")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local n = tostring(call(list:get(i), "getName") or ""):gsub("^.*%.", "")
        if K.RECIPES.fuel[n] then return true end
    end
    return false
end
J.TAKES = { needs = { M.need("firebrick", "wall", "RNR_FireBrick", 6), M.need("mortar", "jar", { "BucketClayCement", "BucketCarvedClayCement", "BucketConcreteFull", "BucketCarvedConcreteFull" }, 1, true, { "base:concrete" }) } }
local function plain(p) return M.nearest(p, M.REACH, function(q) return J.isOven(q) and not (M.has(q) or {}).oven and M.allowed(p, call(q, "getSquare")) end) end
FX.def(OVEN, {
    cd = 3600, lack = N.lacks(J.TAKES, { { "ic_fire", "oven", function(p) return plain(p) ~= nil end } }),
    use = function(p)
        local o = plain(p)
        if not o then return false, "IGUI_RNR_Why_noOven" end
        if not N.stock(p, J.TAKES) then return false, "IGUI_RNR_Why_ovenNeeds" end
        N.pay(p, J.TAKES)
        M.mark(o, function(n) n.oven, n.by = true, K.nameOf(p) end)
        LOG("%s made %s an industrial furnace", K.nameOf(p), M.nameOf(o))
        return true, "IGUI_RNR_Msg_oven"
    end,
})
local function oven(action) return action ~= nil and action.isoObject ~= nil and (M.has(action.isoObject) or {}).oven == true end
FX.GUEST_WORK.ISHandcraftAction = FX.GUEST_WORK.ISHandcraftAction or {}
FX.GUEST_WORK.ISHandcraftAction[#FX.GUEST_WORK.ISHandcraftAction + 1] = function(p, a) return oven(a) and J.QUICK or 0 end
N.GUEST_RECIPES[#N.GUEST_RECIPES + 1] = function(p, name, new, used, action)
    if oven(action) and K.RECIPES.fuel[name] then M.fuelBack(p, used, J.FUEL, "industrial furnace", J.FUELS) end
end

return J
