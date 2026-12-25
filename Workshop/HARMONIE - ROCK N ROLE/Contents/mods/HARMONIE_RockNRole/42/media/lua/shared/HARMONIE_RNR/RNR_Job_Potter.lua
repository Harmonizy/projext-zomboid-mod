--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 30 Potter (Glassmaking + Pottery)
--
--   Clay Check      right-click clay or a vessel: what it makes, how much it
--                   holds, how fast food ages in it (client/RNR_Things.lua)
--   Shaping         pottery takes 20 percent less time
--   Glazing         a clay vessel holds 15 percent more
--   Sealed Jar      a clay jar with a lid: food in it ages 30 percent slower
--   Eternal Seal    ULTIMATE: one jar with food is sealed for good: 80 percent
--                   slower, until somebody puts something in or takes it out
--
-- The age is put back when somebody with the jar, or near it, is looked at;
-- the jar remembers how old each thing was, so nothing is lost in between.
--============================================================================

require "HARMONIE_RNR/RNR_Make"
require "HARMONIE_RNR/RNR_Job_Inventor"
local K = HARMONIE_RNR
local S, FX, N, M, call = K.Server, K.FX, K.Nature, K.Make, K.call
K.Potter = K.Potter or {}
local J = K.Potter
local function LOG(fmt, ...) K.log("Potter", fmt, ...) end
local ID = "vessel_artisan."
local SHAPE, GLAZE, SEAL, FOREVER = ID .. "shaping", ID .. "glazing", ID .. "sealed_container", ID .. "eternal_seal"
J.FASTER, J.MORE, J.JAR, J.SLOW, J.SLOWEST = 0.20, 0.15, "Base.RNR_SealedJar", 0.30, 0.80
local function num(o, m) return tonumber(call(o, m)) end

FX.def(ID .. "clay_check", {})
FX.def(SHAPE, {})
FX.work({ "ISHandcraftAction" }, SHAPE, function(p, a) return K.RECIPES.pottery[K.Inventor.recipe(a)] and J.FASTER or 0 end)

-- ------------------------------------------------------------------ glazing
function J.vessel(it, t)
    t = t or tostring(call(it, "getFullType"))
    return (t:find("^Base%.Clay") ~= nil or t:find("^Base%.Ceramic") ~= nil) and call(it, "getFluidContainer") or nil
end
FX.def(GLAZE, {})
M.itemWork(GLAZE, {
    sec = 6, needs = { M.need("clay", "jar", "Clay", 1), M.need("lime", "stone", { "Quicklime", "Limestone" }, 1, nil, { "base:limestone" }) },
    test = function(p, it)
        local f = J.vessel(it)
        if not f or (num(f, "getCapacity") or 0) <= 0 then return false, "IGUI_RNR_Why_noVessel" end
        if call(it, "getModData").RNR_glaze then return false, "IGUI_RNR_Why_glazed" end
        return true
    end,
    run = function(p, e, it)
        local f = J.vessel(it)
        local was = num(f, "getCapacity")
        call(f, "setCapacity", was * (1 + J.MORE))
        call(it, "getModData").RNR_glaze = was
        N.sync(p, it)
        K.toClient(p, "glaze", { id = tonumber(call(it, "getID")), was = was, now = was * (1 + J.MORE) })
        FX.xp(p, "Pottery", 8)
        LOG("%s glazed %s: %.2f -> %.2f", K.nameOf(p), N.name(it), was, was * (1 + J.MORE))
        return true, "IGUI_RNR_Msg_glaze"
    end,
})

-- ------------------------------------------------------------------ jars that keep food
FX.def(SEAL, {})
N.craft(SEAL, {
    { id = "jar", out = J.JAR, ic = "ic_jar", sec = 6, xp = { "Pottery", 15 },
        needs = { M.need("clayjar", "jar", { "ClayJar", "ClayJarGlazed", "ClayPot" }, 1), M.need("strips", "strong", "LeatherStrips", 2), M.need("candle", "fire", "Candle", 1) } },
})
function J.food(jar)
    local out = {}
    local list = call(call(jar, "getInventory"), "getItems")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local it = list:get(i)
        if it and instanceof(it, "Food") and num(it, "getAge") then out[#out + 1] = it end
    end
    return out, tonumber(call(list, "size")) or 0
end
-- what is in it, as one word: another word = it was opened
function J.word(jar)
    local ids = {}
    local list = call(call(jar, "getInventory"), "getItems")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do ids[#ids + 1] = string.format("%.0f", num(list:get(i), "getID") or 0) end
    table.sort(ids)
    return table.concat(ids, ",")
end
function J.keep(jar, p)
    local md = call(jar, "getModData")
    if md.RNR_seal and md.RNR_seal ~= J.word(jar) then
        md.RNR_seal = nil
        if K.authority() then
            LOG("a seal was opened")
            FX.tell(p, "IGUI_RNR_Msg_sealOpen")
        end
    end
    local slow = md.RNR_seal and J.SLOWEST or J.SLOW
    local was, now = type(md.RNR_ages) == "table" and md.RNR_ages or {}, {}
    for _, it in ipairs(J.food(jar)) do
        local id, age = string.format("i%.0f", num(it, "getID") or 0), num(it, "getAge")
        local old = tonumber(was[id])
        if old and age > old and it.setAge then
            age = old + (age - old) * (1 - slow)
            call(it, "setAge", age)
        end
        now[id] = age
    end
    md.RNR_ages = now
end
-- jars carried, and jars in or on what stands close by
function J.sweep(p)
    N.walk(p, function(it, t) if t == J.JAR then J.keep(it, p) end end)
    local function box(inv)
        local list = call(inv, "getItems")
        for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
            local it = list:get(i)
            if tostring(call(it, "getFullType")) == J.JAR then J.keep(it, p) end
        end
    end
    M.objects(p, M.SWEEP_R, function(o)
        local c = call(o, "getContainer")
        if c then box(c) end
        if instanceof(o, "IsoWorldInventoryObject") then
            local it = call(o, "getItem")
            if it and tostring(call(it, "getFullType")) == J.JAR then J.keep(it, p) end
        end
        return false
    end)
end
if Events and Events.OnTick then
    Events.OnTick.Add(function()
        local now = K.nowMs()
        if now < (J.at or 0) then return end
        J.at = now + 5000
        if K.authority() then for _, p in ipairs(S.players()) do pcall(J.sweep, p) end
        elseif K.Client and K.Client.me() then pcall(J.sweep, K.Client.me()) end
    end)
end
J.WAX = { needs = { M.need("candle", "fire", "Candle", 1) } }
local function full(p)
    local jar
    N.walk(p, function(it, t) if t == J.JAR and not call(it, "getModData").RNR_seal and #J.food(it) > 0 then jar = it; return false end end)
    return jar
end
FX.def(FOREVER, {
    cd = 1800, lack = N.lacks(J.WAX, { { "ic_jar", "jarfood", function(p) return full(p) ~= nil end } }),
    use = function(p)
        local jar = full(p)
        if not jar then return false, "IGUI_RNR_Why_noJar" end
        if not N.stock(p, J.WAX) then return false, "IGUI_RNR_Why_noWax" end
        N.pay(p, J.WAX)
        J.keep(jar, p)
        call(jar, "getModData").RNR_seal = J.word(jar)
        N.sync(p, jar)
        K.toClient(p, "seal", { id = tonumber(call(jar, "getID")), word = J.word(jar) })
        LOG("%s sealed a jar with %d thing(s)", K.nameOf(p), #J.food(jar))
        return true, "IGUI_RNR_Msg_seal", tostring(#J.food(jar))
    end,
})

return J
