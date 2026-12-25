--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 16 Inventor (Carving + Knapping)
--
--   Tool Analysis     right-click a tool: which jobs it does and what else can
--                     stand in for it (client/RNR_Things.lua)
--   Modification      making tools takes 20 percent less time
--   Makeshift Tools   hammer, screwdriver, saw, knife and tongs from sticks,
--                     stones and scrap
--   Multi-Tool        one tool that is hammer, saw, screwdriver and pliers
--   Master Toolkit    ULTIMATE: a kit for five kinds of tools, 25 jobs
--
-- "Stands in" is for recipes: the game asks them for a kind of tool. Moving
-- furniture asks for tools by name and does not take these.
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Inventor = K.Inventor or {}
local J = K.Inventor
local function LOG(fmt, ...) K.log("Inventor", fmt, ...) end
local ID = "toolmaker."
local FAST, SHIFT, MULTI, KIT = ID .. "modification", ID .. "makeshift_tools", ID .. "multi_tool", ID .. "master_toolkit"
J.FASTER, J.USES = 0.20, 25
local function recipe(action)
    local n = tostring(call(action.craftRecipe, "getName") or "")
    return (n:gsub("^.*%.", ""))
end
J.recipe = recipe
FX.def(ID .. "tool_inspection", {})
FX.def(FAST, {})
FX.work({ "ISHandcraftAction" }, FAST, function(p, a) return K.RECIPES.tools[recipe(a)] and J.FASTER or 0 end)

local STICK = M.need("stick", "wood", { "TreeBranch2", "WoodenStick2", "Handle", "LongStick" }, 1)
STICK.ic = "ic_log"
local STONE, TWINE = M.need("stone", "stone", { "Stone2", "FlatStone" }, 1), M.need("twine", "needle", "Twine", 1, true, { "base:twine" })
local SCRAP, FLINT = M.need("scrap", "gear", "ScrapMetal", 1), M.need("flint", "flint", { "FlintNodule", "SharpedStone" }, 1, nil, { "base:flintpiece" })
local KNIFE = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }
FX.def(SHIFT, {})
N.craft(SHIFT, {
    { id = "hammer", out = "Base.HammerStone", ic = "ic_tool", sec = 5, needs = { STICK, STONE, TWINE }, xp = { "Carving", 8 } },
    { id = "driver", out = "Base.Screwdriver_Improvised", ic = "ic_tool", sec = 4, needs = { STICK, SCRAP }, tool = M.tool("hammer"), xp = { "Carving", 8 } },
    { id = "saw", out = "Base.Saw_Flint", ic = "ic_tool", sec = 6, needs = { STICK, FLINT, TWINE }, tool = KNIFE, xp = { "FlintKnapping", 10 } },
    { id = "knife", out = "Base.CrudeKnife", ic = "ic_knife", sec = 5, needs = { STICK, FLINT, TWINE }, xp = { "FlintKnapping", 8 } },
    { id = "tongs", out = "Base.CrudeWoodenTongs", ic = "ic_tool", sec = 4, needs = { { types = STICK.types, n = 2, ic = "ic_log", key = STICK.key } }, tool = KNIFE, xp = { "Carving", 8 } },
})

FX.def(MULTI, {})
-- a tool that is used up: not one that does several jobs
local MANY = N.set({ "RNR_MultiTool", "RNR_ToolKit", "Multitool", "Handiknife" })
local function used(k)
    local t = {}
    for x in pairs(M.TOOLS[k]) do if not MANY[x] then t[x] = true end end
    return { types = N.tag(t, M.TOOLTAGS[k], MANY), n = 1, ic = "ic_tool", key = "IGUI_RNR_Need_t_" .. k }
end
N.craft(MULTI, {
    { id = "multi", out = "Base.RNR_MultiTool", ic = "ic_tool", sec = 8, needs = { used("hammer"), used("saw"), used("screwdriver"), used("pliers"), M.need("tape", "needle", "DuctTape", 2, true, { "base:tape" }) }, xp = { "Carving", 25 } },
})

-- ------------------------------------------------------------------ the kit: a job is counted when nothing else you carry does it
J.KIT = { needs = { M.need("toolbox", "bag", { "Toolbox", "Toolbox_Wooden", "Toolbox_Farming", "Toolbox_Fishing", "Toolbox_Gardening", "Toolbox_Mechanic" }, 1), M.need("scrap", "gear", "ScrapMetal", 5), M.need("screws", "pin", "Screws", 10) }, tool = M.tool("hammer") }
FX.def(KIT, {
    cd = 1800, lack = N.lacks(J.KIT),
    use = function(p)
        if N.has(p, { [M.KIT] = true }) then return false, "IGUI_RNR_Why_kitHave" end
        local ok = N.stock(p, J.KIT)
        if not ok then return false, "IGUI_RNR_Why_kitNeeds" end
        N.pay(p, J.KIT)
        local it = N.give(p, M.KIT, function(q) call(q, "getModData").RNR_kit = J.USES end)
        if not it then return false, "IGUI_RNR_Why_kitNeeds" end
        LOG("%s made a master toolkit", K.nameOf(p))
        return true, "IGUI_RNR_Msg_kit", tostring(J.USES)
    end,
})
-- before the work: does it need the kit?
N.LOOK_RECIPES[#N.LOOK_RECIPES + 1] = function(p, name, look)
    local wants = K.RECIPE_TOOLS[name]
    local kit = wants and N.find(p, { [M.KIT] = true }, true)[1]
    if not kit then return end
    for _, k in ipairs(wants) do
        local other = false
        N.walk(p, function(it, t) if t ~= M.KIT and (M.TOOLS[k][t] or N.hasTag(it, M.TOOLTAGS[k][1])) and call(it, "isBroken") ~= true then other = true; return false end end)
        if not other then look.kit = kit end
    end
end
function J.count(p, kit)
    local md = call(kit, "getModData")
    md.RNR_kit = (tonumber(md.RNR_kit) or J.USES) - 1
    if md.RNR_kit <= 0 then
        N.remove(p, kit)
        LOG("%s: the toolkit is used up", K.nameOf(p))
        return FX.tell(p, "IGUI_RNR_Msg_kitGone", nil, nil, true)
    end
    N.sync(p, kit)
    K.toClient(p, "kit", { id = tonumber(call(kit, "getID")), n = md.RNR_kit })
    if md.RNR_kit % 5 == 0 or md.RNR_kit <= 3 then FX.tell(p, "IGUI_RNR_Msg_kitLeft", tostring(md.RNR_kit)) end
end
N.GUEST_RECIPES[#N.GUEST_RECIPES + 1] = function(p, name, new, used_, action, look) if look and look.kit then J.count(p, look.kit) end end

return J
