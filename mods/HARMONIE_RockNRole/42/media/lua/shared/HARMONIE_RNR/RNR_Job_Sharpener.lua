--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 24 Blade Sharpener (Long Blade + Maintenance)
--
--   Edge Inspection   right-click a blade: sharpness, state, what was done to
--                     it (client/RNR_Things.lua)
--   Edge Retention    the sharpness of your weapons lasts 15 percent longer
--   Fine Sharpening   a whetstone: 5 percent more damage for 100 hits
--   Edge Angle        for good: a cutting edge (8 percent more damage) or a
--                     lasting one (15 percent less wear); can be done again
--   Master Edge       ULTIMATE: the blade in your hand, 15 percent more damage
--                     and 25 percent less wear for 150 hits
--
-- All of it is a note on the weapon (RNR_Make): it works for anyone.
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Sharpener = K.Sharpener or {}
local J = K.Sharpener
local function LOG(fmt, ...) K.log("Sharpener", fmt, ...) end
local ID = "bladesmith."
local FINE, ANGLE, EDGE = ID .. "precision_sharpening", ID .. "edge_angle", ID .. "master_edge"
J.FINE, J.EDGE, J.STROKE = 100, 150, 10
-- a weapon with an edge that is not broken
function J.edged(it) return M.melee(it) and M.sharp(it) and (tonumber(call(it, "getCondition")) or 0) > 0 end

FX.def(ID .. "edge_inspection", {})
FX.def(M.KEEP, {})
FX.def(FINE, {})
local STONE = M.tool("whetstone")
M.itemWork(FINE, {
    sec = 6, tool = STONE, needs = { M.need("cloth", "wool", { "RippedSheets", "DenimStrips", "LeatherStrips" }, 1) },
    test = function(p, it)
        if not J.edged(it) then return false, "IGUI_RNR_Why_noEdge" end
        if ((M.note(it) or {}).fine or 0) > J.FINE / 2 then return false, "IGUI_RNR_Why_fineAlready" end
        return true
    end,
    run = function(p, e, it)
        M.setNote(p, it, function(n) n.fine, n.by = J.FINE, K.nameOf(p) end)
        FX.xp(p, "Maintenance", 5)
        LOG("%s sharpened %s finely", K.nameOf(p), N.name(it))
        return true, "IGUI_RNR_Msg_fine", tostring(J.FINE)
    end,
})
FX.def(ANGLE, {})
M.itemWork(ANGLE, {
    sec = 8, tool = STONE, picks = { "cut", "last" }, needs = { M.need("cloth", "wool", { "RippedSheets", "DenimStrips", "LeatherStrips" }, 2) },
    test = function(p, it, pick)
        if not J.edged(it) then return false, "IGUI_RNR_Why_noEdge" end
        if pick and (M.note(it) or {}).angle == pick then return false, "IGUI_RNR_Why_sameChoice" end
        return true
    end,
    run = function(p, e, it, pick)
        if pick ~= "cut" and pick ~= "last" then return false, "IGUI_RNR_Why_craftNeeds" end
        M.setNote(p, it, function(n) n.angle, n.by = pick, K.nameOf(p) end)
        FX.xp(p, "Maintenance", 10)
        LOG("%s gave %s another edge: %s", K.nameOf(p), N.name(it), pick)
        return true, "IGUI_RNR_Msg_angle_" .. pick
    end,
})
FX.def(EDGE, {
    cd = 1200,
    lack = N.lacks({ tool = STONE }, { { "ic_sword", "edged", function(p) local w = M.held(p); return w ~= nil and J.edged(w) end } }),
    use = function(p, e, args)
        local w = M.held(p)
        if not w or not J.edged(w) then return false, "IGUI_RNR_Why_noEdge" end
        if not N.has(p, M.TOOLS.whetstone) then return false, "IGUI_RNR_Why_noStone" end
        -- strokes at the right moment (client/RNR_Hone.lua): ten hits more each, three at most
        local good = FX.castSec(EDGE) > 0 and math.max(0, math.min(3, math.floor(tonumber(args.hits) or 0))) or 0
        local uses = J.EDGE + J.STROKE * good
        M.setNote(p, w, function(n) n.edge, n.by = uses, K.nameOf(p) end)
        LOG("%s gave %s a master edge, %d good stroke(s)", K.nameOf(p), N.name(w), good)
        return true, "IGUI_RNR_Msg_edge", tostring(uses)
    end,
})

return J
