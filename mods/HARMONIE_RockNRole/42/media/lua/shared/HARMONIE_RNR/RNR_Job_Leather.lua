--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: 09 Leatherworker (Tailoring + Butchering)
--
--   Leather Grading     right-click a hide, leather or a leather piece: a card
--                       with what it is good for (client/RNR_Cards.lua)
--   Careful Skinning    one hide in five comes off as two pieces
--   Reinforced Leather  4 leather strips give a worn leather piece half of its
--                       lost condition back
--   Custom Fitting      the bag on your back, fitted: 5 points more weight
--                       taken off, once per bag
--   Masterwork Backpack one bag, one lasting perk: room or light to carry
--
-- The game saves a bag's weight reduction, but not its room: the item keeps
-- a note (modData RNR_bag) and gets it back every few seconds on the world
-- side and on its carrier's game.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Leather = K.Leather or {}
local J = K.Leather
local function LOG(fmt, ...) K.log("Leather", fmt, ...) end
local ID = "leatherworker."
local SKIN, REINF, FIT, MASTER = ID .. "careful_skinning", ID .. "reinforced_leather", ID .. "custom_fitting", ID .. "masterwork_backpack"
J.SECOND, J.FIT_WR, J.ROOM, J.LIGHT, J.WR_TOP, J.CAP_TOP = 20, 5, 8, 10, 95, 50
local STRIPS = N.set({ "LeatherStrips" })
local THREAD = N.set({ "Thread" })
local TOOL = { types = N.NEEDLE, ic = "ic_needle", key = "IGUI_RNR_Need_needle" }

FX.def(ID .. "leather_grading", {})
FX.def(SKIN, {})
N.on("hide", SKIN, function(p, body, how)
    local md = call(body, "getModData")
    if how == "cut" and not (md and md.babyLeather) then return end
    if FX.rand(100) >= J.SECOND then return end
    local t = N.hideOf(body, how)
    if t and N.give(p, t) then
        LOG("%s: a second hide (%s)", K.nameOf(p), t)
        FX.tell(p, "IGUI_RNR_Msg_secondHide")
    end
end)

-- how many leather strips the game's own cutting gives
J.PIECES = { Large = 25, Medium = 12, Small = 6 }
function J.isLeather(it)
    if not it or not instanceof(it, "Clothing") and not instanceof(it, "InventoryContainer") then return false end
    if call(it, "getFabricType") == "Leather" then return true end
    local t = tostring(call(it, "getFullType"))
    return t:find("Leather", 1, true) ~= nil or t:find("Hide", 1, true) ~= nil
end
function J.worn(it)
    local c, m = tonumber(call(it, "getCondition")), tonumber(call(it, "getConditionMax"))
    return c, m, c ~= nil and m ~= nil and c < m
end
FX.def(REINF, {})
N.work(REINF, {
    sec = 5, item = true,
    needs = { { types = STRIPS, n = 4, ic = "ic_strong", key = "IGUI_RNR_Need_strips" }, { types = THREAD, n = 2, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } },
    tool = TOOL,
    test = function(p, it)
        if not J.isLeather(it) then return false, "IGUI_RNR_Why_notLeather" end
        local _, _, low = J.worn(it)
        if not low then return false, "IGUI_RNR_Why_notWorn" end
        return true
    end,
    run = function(p, e, it)
        local c, m = J.worn(it)
        local add = math.max(1, math.floor((m - c) / 2 + 0.5))
        call(it, "setCondition", math.min(m, c + add))
        N.sync(p, it)
        FX.xp(p, "Tailoring", 10)
        LOG("%s reinforced %s: %s -> %s of %s", K.nameOf(p), N.name(it), tostring(c), tostring(call(it, "getCondition")), tostring(m))
        return true, "IGUI_RNR_Msg_reinforced", tostring(add)
    end,
})

-- ------------------------------------------------------------------ bags
-- the bag on the back, else one in hand
function J.bag(p)
    local worn = call(p, "getClothingItem_Back")
    if worn and instanceof(worn, "InventoryContainer") then return worn end
    for _, f in ipairs({ "getPrimaryHandItem", "getSecondaryHandItem" }) do
        local it = call(p, f)
        if it and instanceof(it, "InventoryContainer") then return it end
    end
    return nil
end
-- note = { b = first room, w = first reduction, cap = room to add, wr = reduction to add }
function J.apply(it)
    local md = call(it, "getModData")
    local n = md and md.RNR_bag
    if type(n) ~= "table" then return false end
    local cap = math.min(J.CAP_TOP, (tonumber(n.b) or 0) + (tonumber(n.cap) or 0))
    local wr = math.min(J.WR_TOP, (tonumber(n.w) or 0) + (tonumber(n.wr) or 0))
    local did = false
    if (tonumber(n.cap) or 0) > 0 and it.setCapacity and (tonumber(call(it, "getCapacity")) or cap) < cap then call(it, "setCapacity", cap); did = true end
    if (tonumber(n.wr) or 0) > 0 and it.setWeightReduction and (tonumber(call(it, "getWeightReduction")) or wr) < wr then call(it, "setWeightReduction", wr); did = true end
    return did
end
local function note(it)
    local md = call(it, "getModData")
    if type(md.RNR_bag) ~= "table" then
        md.RNR_bag = { b = tonumber(call(it, "getCapacity")) or 0, w = tonumber(call(it, "getWeightReduction")) or 0, cap = 0, wr = 0 }
    end
    return md.RNR_bag
end
local function show(p, it)
    J.apply(it)
    N.sync(p, it)
    local n = call(it, "getModData").RNR_bag
    K.toClient(p, "bag", { id = tonumber(call(it, "getID")), n = { b = n.b, w = n.w, cap = n.cap, wr = n.wr, perk = n.perk, fit = n.fit, by = n.by } })
end
local FIT_NEEDS = { { types = STRIPS, n = 2, ic = "ic_strong", key = "IGUI_RNR_Need_strips" }, { types = THREAD, n = 2, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } }
local MASTER_NEEDS = { { types = STRIPS, n = 6, ic = "ic_strong", key = "IGUI_RNR_Need_strips" }, { types = THREAD, n = 4, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } }
J.FIT = { needs = FIT_NEEDS, tool = TOOL }
J.MASTER = { needs = MASTER_NEEDS, tool = TOOL }
FX.def(FIT, {
    cd = 300,
    use = function(p)
        local it = J.bag(p)
        if not it then return false, "IGUI_RNR_Why_noBag" end
        local md = call(it, "getModData")
        if md and type(md.RNR_bag) == "table" and md.RNR_bag.fit then return false, "IGUI_RNR_Why_bagFitted" end
        if not N.stock(p, J.FIT) then return false, "IGUI_RNR_Why_bagNeeds", "2" end
        N.pay(p, J.FIT)
        local n = note(it)
        n.fit, n.wr = true, n.wr + J.FIT_WR
        show(p, it)
        LOG("%s fitted %s: %d points more off its weight", K.nameOf(p), N.name(it), J.FIT_WR)
        return true, "IGUI_RNR_Msg_bagFit", tostring(J.FIT_WR)
    end,
})
FX.def(MASTER, {
    cd = 1800,
    picks = { { "room", "IGUI_RNR_Pick_room" }, { "light", "IGUI_RNR_Pick_light" } },
    use = function(p, e, args)
        local it = J.bag(p)
        if not it then return false, "IGUI_RNR_Why_noBag" end
        local pick = args.pick == "light" and "light" or "room"
        local md = call(it, "getModData")
        if md and type(md.RNR_bag) == "table" and md.RNR_bag.perk then return false, "IGUI_RNR_Why_bagMaster" end
        if not N.stock(p, J.MASTER) then return false, "IGUI_RNR_Why_bagNeeds", "6" end
        N.pay(p, J.MASTER)
        local n = note(it)
        n.perk, n.by = pick, K.nameOf(p)
        if pick == "room" then n.cap = n.cap + J.ROOM else n.wr = n.wr + J.LIGHT end
        show(p, it)
        LOG("%s made %s a masterwork (%s)", K.nameOf(p), N.name(it), pick)
        return true, pick == "room" and "IGUI_RNR_Msg_bagRoom" or "IGUI_RNR_Msg_bagLight", tostring(pick == "room" and J.ROOM or J.LIGHT)
    end,
})
-- bags on a character (main inventory only): the room the game forgot comes back
function J.sweep(p)
    local list = call(call(p, "getInventory"), "getItems")
    local n = 0
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local it = list:get(i)
        if it and instanceof(it, "InventoryContainer") and J.apply(it) then n = n + 1 end
    end
    if n > 0 then K.logOnce("sweep:" .. K.nameOf(p), "Leather", "%s: %d worked-on bag(s) got their values back after loading (logged once)", K.nameOf(p), n) end
end
J.SWEEP_MS = 10000
if Events and Events.OnTick then
    Events.OnTick.Add(function()
        local now = K.nowMs()
        if now < (J.at or 0) then return end
        J.at = now + J.SWEEP_MS
        if K.authority() then for _, p in ipairs(S.players()) do J.sweep(p) end
        elseif K.Client and K.Client.me() then J.sweep(K.Client.me()) end
    end)
end

return J
