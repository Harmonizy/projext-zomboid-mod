--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 02 Furniture Maker (Carpentry + Short Blunt)
--
--   Appraisal             right-click furniture: state, room, what taking it
--                         apart gives and how often (client/RNR_Things.lua)
--   Careful Hands         furniture breaks 20 percent less often when you pick
--                         it up
--   Interior Design       cupboards and crates you build hold 10 percent more
--   Restoration           mends furniture; a bad bed becomes a normal one
--   Masterpiece           ULTIMATE: one cupboard holds 25 percent more (in
--                         place of the 10), or one bed gets a step better
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Furniture = K.Furniture or {}
local J = K.Furniture
local function LOG(fmt, ...) K.log("Furniture", fmt, ...) end
local ID = "furniture_maker."
local CARE, DESIGN, FIX, MASTER = ID .. "careful_removal", ID .. "interior_design", ID .. "restoration", ID .. "masterpiece"
J.CARE, J.ROOM, J.MORE = 0.80, 0.10, 0.25
local function num(o, m) return tonumber(call(o, m)) end

FX.def(ID .. "appraisal", {})

-- ------------------------------------------------------------------ what it is
-- the game's three kinds of bed; ours is written on the bed itself
J.BEDS = { "badBed", "averageBed", "goodBed" }
function J.bedOf(o)
    local t = M.prop(o, "BedType")
    local bed = t ~= nil or (IsoFlagType and IsoFlagType.bed ~= nil and call(call(o, "getProperties"), "has", IsoFlagType.bed) == true)
    if not bed then return nil end
    local n = M.has(o)
    local now, own = 2, 2
    for i, b in ipairs(J.BEDS) do
        if t == b then own = i end
        if n and n.bed == b then now = i end
    end
    if t and t:find("Chair", 1, true) then return nil end
    return math.max(own, n and n.bed and now or 0), own
end
function J.isWood(o)
    for _, k in ipairs({ "Material", "Material2", "Material3" }) do
        local v = M.prop(o, k)
        if v and v:find("Wood", 1, true) then return true end
    end
    return false
end
function J.box(o)
    return call(o, "getContainer") ~= nil and (instanceof(o, "IsoThumpable") or J.isWood(o)) and not instanceof(o, "IsoStove")
end
function J.hurt(o)
    if not instanceof(o, "IsoThumpable") then return false end
    local h, m = num(o, "getHealth"), num(o, "getMaxHealth")
    return h ~= nil and m ~= nil and m > 0 and h < m
end
function J.fits(o) return o ~= nil and (J.bedOf(o) ~= nil or J.box(o) or J.hurt(o)) end

-- ------------------------------------------------------------------ careful hands
FX.def(CARE, {})
M.WRAPS[#M.WRAPS + 1] = function(why)
    local P = ISMoveableSpriteProps
    if J.wrapped or type(P) ~= "table" or type(P.getBreakChance) ~= "function" then return end
    J.wrapped = true
    local orig = P.getBreakChance
    P.getBreakChance = function(self, p, ...)
        local v = orig(self, p, ...)
        if tonumber(v) and v > 0 and K.has(p, CARE) then return v * J.CARE end
        return v
    end
    LOG("picking furniture up is watched (%s)", why)
end

-- ------------------------------------------------------------------ more room
FX.def(DESIGN, {})
M.built(DESIGN, function(p, made)
    for _, o in ipairs(made) do
        local was, now = nil, nil
        if J.box(o) then was, now = M.giveRoom(o, J.ROOM, K.nameOf(p)) end
        if was then
            LOG("%s built %s: room %.0f -> %s", K.nameOf(p), M.nameOf(o), was, tostring(now))
            FX.tell(p, "IGUI_RNR_Msg_room", string.format("%.0f", was), string.format("%.0f", now or was))
        end
    end
end)

-- ------------------------------------------------------------------ mending
local PLANK, NAILS, CLOTH = M.need("plank", "log", "Plank", 1), M.need("nails", "pin", "Nails", 4), M.need("sheet", "wool", "Sheet", 2, nil, { "base:sheet" })
FX.def(FIX, {})
function J.setBed(o, step, p) M.mark(o, function(n) n.bed, n.by = J.BEDS[step], K.nameOf(p) end) end
M.placeWork(FIX, {
    fits = J.fits, picks = { "mend", "bedfix" },
    icon = function(o, pick) return pick == "bedfix" and "ic_bed" or "ic_tool" end,
    sub = {
        mend = { sec = 6, needs = { PLANK, NAILS }, tool = M.tool("hammer") },
        bedfix = { sec = 6, needs = { CLOTH, { types = N.THREAD, n = 2, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } }, tool = { types = N.NEEDLE, ic = "ic_needle", key = "IGUI_RNR_Need_needle" } },
    },
    test = function(p, o, pick)
        if not M.allowed(p, call(o, "getSquare")) then return false, "IGUI_RNR_Why_safehouse" end
        if pick == "bedfix" then
            if J.bedOf(o) ~= 1 then return false, "IGUI_RNR_Why_bedFine" end
            return true
        end
        if not J.hurt(o) then return false, "IGUI_RNR_Why_whole" end
        return true
    end,
    run = function(p, e, o, pick)
        if pick == "bedfix" then
            J.setBed(o, 2, p)
            LOG("%s made a bad bed a normal one", K.nameOf(p))
            return true, "IGUI_RNR_Msg_bed", "IGUI_RNR_Ca_averageBed"
        end
        call(o, "setHealth", num(o, "getMaxHealth"))
        call(o, "sync")
        FX.xp(p, "Woodwork", 10)
        LOG("%s mended %s", K.nameOf(p), M.nameOf(o))
        return true, "IGUI_RNR_Msg_mended"
    end,
})

-- ------------------------------------------------------------------ one masterpiece
J.MASTER = {
    big = { needs = { M.need("plank", "log", "Plank", 2), M.need("screws", "pin", "Screws", 6) }, tool = M.tool("screwdriver") },
    sleep = { needs = { M.need("plank", "log", "Plank", 2), CLOTH, M.need("pillow", "feather", { "Pillow", "Pillow_Crafted" }, 1, nil, { "base:pillow" }) }, tool = M.tool("hammer") },
}
local function target(p, bed)
    return M.nearest(p, M.REACH, function(q)
        if not M.allowed(p, call(q, "getSquare")) then return false end
        if bed then return (J.bedOf(q) or 3) < 3 and not (M.has(q) or {}).crown end
        return J.box(q) and ((M.has(q) or {}).room or 0) < J.MORE and (num(call(q, "getContainer"), "getCapacity") or 100) < M.ROOM_TOP
    end)
end
local boxLack = N.lacks(J.MASTER.big, { { "ic_chair", "box", function(p) return target(p, false) ~= nil end } })
local bedLack = N.lacks(J.MASTER.sleep, { { "ic_bed", "bed", function(p) return target(p, true) ~= nil end } })
FX.def(MASTER, {
    cd = 1800, picks = { "big", "sleep" },
    lack = function(p, pick) return (pick == "sleep" and bedLack or boxLack)(p) end,
    use = function(p, e, args)
        local pick = args.pick == "sleep" and "sleep" or "big"
        local bed = pick == "sleep"
        local o = target(p, bed)
        if not o then return false, bed and "IGUI_RNR_Why_noBed" or "IGUI_RNR_Why_noBox" end
        local q = J.MASTER[pick]
        if not N.stock(p, q) then return false, bed and "IGUI_RNR_Why_bedNeeds" or "IGUI_RNR_Why_boxNeeds" end
        N.pay(p, q)
        if bed then
            local step = J.bedOf(o) + 1
            J.setBed(o, step, p)
            M.mark(o, function(n) n.crown = true end)
            LOG("%s: a bed is %s now", K.nameOf(p), J.BEDS[step])
            return true, "IGUI_RNR_Msg_bed", "IGUI_RNR_Ca_" .. J.BEDS[step]
        end
        local was, now = M.giveRoom(o, J.MORE, K.nameOf(p))
        LOG("%s: %s holds %s instead of %s", K.nameOf(p), M.nameOf(o), tostring(now), tostring(was))
        return true, "IGUI_RNR_Msg_room", string.format("%.0f", was or 0), string.format("%.0f", now or 0)
    end,
})
-- asked by the sleeper's own game when somebody lies down (client/RNR_Things.lua)
function J.quality(bed, was)
    local n = bed and M.has(bed)
    if not n or not n.bed or type(was) ~= "string" then return was end
    local pillow = was:find("Pillow", 1, true) and "Pillow" or ""
    local step = J.bedOf(bed)
    return step and J.BEDS[step] .. pillow or was
end

return J
