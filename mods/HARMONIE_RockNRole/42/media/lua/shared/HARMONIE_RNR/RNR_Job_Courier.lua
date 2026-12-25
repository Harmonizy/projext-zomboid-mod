--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 20 Postman (Sprinting + Lightfoot)
--
--   Route Memory    the way you ran on your own map, and from you to the mouse:
--                   how far, how long on foot (client/RNR_Marks.lua)
--   Long Distance   running uses 12 percent less endurance
--   Parcel Packing  right-click a parcel, tie it well (twine): what is in it
--                   weighs 10 percent less, once per parcel
--   Loaded Run      a heavy load slows you 25 percent less
--   Second Wind     ULTIMATE, when tired: 40 percent endurance back, 20
--                   seconds with 60 percent less effort when running
--============================================================================

require "HARMONIE_RNR/RNR_Work"
require "HARMONIE_RNR/RNR_Job_Leather"
local K = HARMONIE_RNR
local FX, N, call = K.FX, K.Nature, K.call
K.Courier = K.Courier or {}
local J = K.Courier
local function LOG(fmt, ...) K.log("Courier", fmt, ...) end
local ID = "courier."
local ROUTE, FAR, PACK, LOAD, WIND = ID .. "route_memory", ID .. "long_distance", ID .. "parcel_packing", ID .. "loaded_run", ID .. "second_wind"
J.POINTS, J.STEP = 60, 10
J.SAVE, J.LIGHTER, J.LESS = 0.12, 10, 0.25
J.WIND = { need = 0.60, back = 0.40, save = 0.60 }

-- ------------------------------------------------------------------ the way run
FX.def(ROUTE, {})
FX.eachSecond(ROUTE, function(p, e, mem)
    if not FX.fast(p) or not FX.onFoot(p) then return end
    local x, y = FX.pos(p)
    x, y = math.floor(x), math.floor(y)
    e.marks = e.marks or {}
    local r = e.marks.r or {}
    e.marks.r = r
    local last = r[#r]
    if last and (last[1] - x) ^ 2 + (last[2] - y) ^ 2 < J.STEP * J.STEP then return end
    r[#r + 1] = { x, y }
    while #r > J.POINTS do table.remove(r, 1) end
end)

FX.def(FAR, {})
FX.saver(FAR, function(p) return FX.fast(p) and FX.onFoot(p) and J.SAVE or 0 end)

-- ------------------------------------------------------------------ parcels: the note and its way back after loading are the Tanner's (RNR_bag)
J.PARCELS = N.set({ "Parcel_ExtraSmall", "Parcel_Small", "Parcel_Medium", "Parcel_Large", "Parcel_ExtraLarge" })
FX.def(PACK, {})
N.work(PACK, {
    sec = 4, item = true,
    needs = { { types = N.tag(N.set({ "Twine" }), { "base:twine" }), n = 1, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_twine" } },
    test = function(p, it)
        if not it or not J.PARCELS[tostring(call(it, "getFullType"))] then return false, "IGUI_RNR_Why_noParcel" end
        local md = call(it, "getModData")
        if md and type(md.RNR_bag) == "table" and md.RNR_bag.tied then return false, "IGUI_RNR_Why_tied" end
        return true
    end,
    run = function(p, e, it)
        local n = K.Leather.note(it)
        n.tied, n.wr, n.by = true, n.wr + J.LIGHTER, K.nameOf(p)
        K.Leather.show(p, it)
        LOG("%s tied a parcel: %d points less of its weight", K.nameOf(p), J.LIGHTER)
        return true, "IGUI_RNR_Msg_tied", tostring(J.LIGHTER)
    end,
})

-- ------------------------------------------------------------------ a heavy load
-- the game: speed x (0.8 - 0.15 x level of the moodle). A quarter of the loss back.
FX.def(LOAD, {})
FX.MOVE[LOAD] = function(p)
    local level = MoodleType and MoodleType.HEAVY_LOAD and tonumber(call(call(p, "getMoodles"), "getMoodleLevel", MoodleType.HEAVY_LOAD)) or 0
    if level <= 0 then return 0 end
    return 0.15 * J.LESS * level / math.max(0.2, 0.8 - 0.15 * level)
end

-- ------------------------------------------------------------------ second wind
FX.def(WIND, {
    cd = 300, dur = 20,
    use = function(p)
        local v = FX.stat(p, "ENDURANCE") or 1
        if v > J.WIND.need then return false, "IGUI_RNR_Why_notTired", string.format("%.0f", J.WIND.need * 100) end
        FX.stats(p, { ENDURANCE = J.WIND.back })
        FX.start(p, WIND)
        return true, "IGUI_RNR_Msg_wind"
    end,
})
FX.saver(WIND, function(p) return FX.running(p, WIND) and FX.fast(p) and J.WIND.save or 0 end)

return J
