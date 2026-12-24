--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: 20 Courier (Sprinting + Lightfoot)
--
--   Route Memory       the way you ran, up to 60 points, on your own map
--   Silent Running     the game's trait Graceful while you run
--   Travel Rhythm      running without a stop: up to 25 percent of the
--                      endurance comes back after 20 seconds
--   Delivery Contract  a place in a town or on a road 120 to 250 tiles away:
--                      be there in time, on foot, for XP and a better mood
--   Second Wind        when tired: 40 percent endurance back, 15 seconds with
--                      half the effort
--
-- The first list had a sealed parcel, a receiver and a fee. Items and money
-- that come out of nothing can be farmed on a server, so the contract pays
-- in practice and mood, never in goods.
--============================================================================

require "HARMONIE_RNR/RNR_Fight"
local K = HARMONIE_RNR
local FX, call = K.FX, K.call
K.Courier = K.Courier or {}
local J = K.Courier
local function LOG(fmt, ...) K.log("Courier", fmt, ...) end
local ID = "courier."
local ROUTE, SILENT, RHYTHM, DEAL, WIND = ID .. "route_memory", ID .. "silent_running", ID .. "travel_rhythm", ID .. "delivery_contract", ID .. "second_wind"
J.POINTS, J.STEP = 60, 10
J.SAVE, J.FULL = 0.25, 20
J.WIND = { need = 0.50, back = 0.40, save = 0.50 }
J.DEAL = { near = 120, far = 250, reach = 5, base = 90, per = 1.2, xp = 1.0 }
J.ZONES = { TownZone = true, TrailerPark = true, Nav = true }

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

FX.def(SILENT, {})
FX.trait(SILENT, "GRACEFUL", function(p) return FX.fast(p) and FX.onFoot(p) end)

-- ------------------------------------------------------------------ rhythm
FX.def(RHYTHM, {})
FX.eachSecond(RHYTHM, function(p, e, mem)
    if FX.fast(p) and FX.onFoot(p) then mem.run, mem.still = (mem.run or 0) + 1, 0
    elseif (mem.run or 0) > 0 then
        mem.still = (mem.still or 0) + 1
        if mem.still >= 3 then mem.run = 0 end
    end
    FX.num(p, RHYTHM, math.floor(J.SAVE * 100 * math.min(1, (mem.run or 0) / J.FULL) / 5) * 5)
end)
FX.saver(RHYTHM, function(p, e, mem) return FX.fast(p) and J.SAVE * math.min(1, (mem.run or 0) / J.FULL) or 0 end)

-- ------------------------------------------------------------------ second wind
FX.def(WIND, {
    cd = 300, dur = 15,
    use = function(p)
        local v = FX.stat(p, "ENDURANCE") or 1
        if v > J.WIND.need then return false, "IGUI_RNR_Why_notTired", string.format("%.0f", J.WIND.need * 100) end
        FX.stats(p, { ENDURANCE = J.WIND.back })
        FX.start(p, WIND)
        return true, "IGUI_RNR_Msg_wind"
    end,
})
FX.saver(WIND, function(p) return FX.running(p, WIND) and J.WIND.save or 0 end)

-- ------------------------------------------------------------------ the contract
function J.zoneAt(x, y)
    local list = call(call(getWorld and getWorld(), "getMetaGrid"), "getZonesAt", x, y, 0)
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local t = call(list:get(i), "getType")
        if t and J.ZONES[tostring(t)] then return tostring(t) end
    end
    return nil
end
-- a place people live or drive, in a random direction -> x, y, distance
function J.place(p)
    local px, py = FX.pos(p)
    for _ = 1, 60 do
        local a, d = FX.rand(360) * math.pi / 180, J.DEAL.near + FX.rand(J.DEAL.far - J.DEAL.near)
        local x, y = math.floor(px + math.cos(a) * d), math.floor(py + math.sin(a) * d)
        if J.zoneAt(x, y) then return x, y, d end
    end
    return nil
end
function J.finish(p, e, on, why)
    FX.stop(p, DEAL)
    K.toClient(p, "deal", {})
    if why then
        FX.tell(p, why, nil, nil, true)
        LOG("%s: delivery not done (%s)", K.nameOf(p), why)
    else
        local n = math.floor(on.d * J.DEAL.xp)
        FX.xp(p, "Sprinting", n)
        FX.xp(p, "Lightfoot", n)
        FX.stats(p, { UNHAPPINESS = -25, BOREDOM = -40, STRESS = -0.15 })
        FX.tell(p, "IGUI_RNR_Msg_dealDone", tostring(n))
        LOG("%s: delivery done, %d tiles, %d XP twice", K.nameOf(p), math.floor(on.d), n)
    end
    FX.pushTimes(p, e)
end
FX.def(DEAL, {
    cd = 900, dur = 390, hideDur = true,
    use = function(p)
        if not FX.onFoot(p) then return false, "IGUI_RNR_Why_onFoot" end
        local x, y, d = J.place(p)
        if not x then return false, "IGUI_RNR_Why_noPlace" end
        local sec = math.floor(J.DEAL.base + d * J.DEAL.per)
        local on = FX.start(p, DEAL, { x = x, y = y, d = d })
        on.till = K.nowMs() + sec * 1000
        K.toClient(p, "deal", { x = x, y = y, ms = sec * 1000 })
        LOG("%s: delivery to %d, %d (%d tiles, %d s)", K.nameOf(p), x, y, math.floor(d), sec)
        return true, "IGUI_RNR_Msg_deal", tostring(math.floor(d)), string.format("%.0f", sec / 60)
    end,
    tick = function(p, e, on)
        if not FX.onFoot(p) then return J.finish(p, e, on, "IGUI_RNR_Msg_dealCar") end
        local x, y = FX.pos(p)
        if (x - on.x) ^ 2 + (y - on.y) ^ 2 <= J.DEAL.reach * J.DEAL.reach then J.finish(p, e, on) end
    end,
    done = function(p, e, on) J.finish(p, e, on, "IGUI_RNR_Msg_dealLate") end,
})

return J
