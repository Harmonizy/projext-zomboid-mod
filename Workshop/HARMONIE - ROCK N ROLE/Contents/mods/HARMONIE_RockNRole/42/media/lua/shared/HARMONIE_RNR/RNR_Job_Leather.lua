--============================================================================
-- HARMONIE - ROCK N ROLE 1.6.0: 09 Tanner (Tailoring + Butchering)
--
--   Leather Grading     right-click a hide, leather or a leather piece: a card
--                       with what it is good for (client/RNR_Cards.lua)
--   Careful Skinning    15 times out of 100 a hide comes off as two pieces
--   Fine Tanning        tanned hide and lard become fine leather, for the work
--                       below or for many strips
--   Leather Lining      a piece of clothing of leather or with a leather patch
--                       gets a lining: more against bites and scratches, once
--   Master Leatherwork  ULTIMATE: one bag, 15 percent more room or 5 points
--                       more weight taken off, once per bag
--
-- The game saves a bag's weight reduction, but not its room, and nothing of
-- a changed defence: the item keeps a note (modData RNR_bag, RNR_line) and
-- gets it back every few seconds on the world side and on its carrier's game.
--============================================================================

require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S, FX, N, call = K.Server, K.FX, K.Nature, K.call
K.Leather = K.Leather or {}
local J = K.Leather
local function LOG(fmt, ...) K.log("Leather", fmt, ...) end
local ID = "leatherworker."
local SKIN, TAN, LINE, MASTER = ID .. "careful_skinning", ID .. "fine_tanning", ID .. "leather_lining", ID .. "masterwork_backpack"
J.SECOND, J.ROOM, J.LIGHT, J.WR_TOP, J.CAP_TOP = 15, 0.15, 5, 95, 50
J.FINE, J.BITE, J.SCRATCH, J.DEF_TOP = "Base.RNR_FineLeather", 8, 15, 100
local STRIPS = N.set({ "LeatherStrips" })
local THREAD = N.THREAD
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
-- ------------------------------------------------------------------ fine leather
local FAT = { types = N.tag(N.set({ "Lard", "Butter" }), { "base:bakingfat" }), n = 1, ic = "ic_fat", key = "IGUI_RNR_Need_fat" }
local function hide(size, n) return { types = N.tag(N.set({ "Leather_Crude_" .. size .. "_Tan" }), { "base:leathercrudetanned" .. size:lower() }), n = n or 1, ic = "ic_hide", key = "IGUI_RNR_Need_hide_" .. size } end
FX.def(TAN, {})
N.craft(TAN, {
    { id = "small", out = J.FINE, ic = "ic_hide", sec = 5, needs = { hide("Small", 2), FAT }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Tailoring", 10 } },
    { id = "medium", out = J.FINE, n = 2, ic = "ic_hide", sec = 6, needs = { hide("Medium"), FAT }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Tailoring", 15 } },
    { id = "large", out = J.FINE, n = 4, ic = "ic_hide", sec = 7, needs = { hide("Large"), FAT }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" }, xp = { "Tailoring", 25 } },
    { id = "strips", out = "Base.LeatherStrips", n = 8, ic = "ic_strong", sec = 3, needs = { { types = N.set({ "RNR_FineLeather" }), n = 1, ic = "ic_hide", key = "IGUI_RNR_Need_fine" } }, tool = { types = N.KNIFE, ic = "ic_knife", key = "IGUI_RNR_Need_knife" } },
})

-- ------------------------------------------------------------------ a lining
-- leather itself, or a leather patch somewhere on it
function J.patched(it)
    if not instanceof(it, "Clothing") then return false end
    if J.isLeather(it) then return true end
    local parts = BloodClothingType and it.getBloodClothingType and call(it, "getBloodClothingType")
    local ok, list = pcall(function() return BloodClothingType.getCoveredParts(parts) end)
    for i = 0, (ok and tonumber(call(list, "size")) or 0) - 1 do
        local patch = call(it, "getPatchType", list:get(i))
        local kind = patch and call(patch, "getFabricType")
        if kind ~= nil and (tostring(kind) == "Leather" or tonumber(kind) == 3) then return true end
    end
    return false
end
-- note = { b, s = first defence, by }
function J.lined(it)
    local md = call(it, "getModData")
    local n = md and md.RNR_line
    if type(n) ~= "table" or not it.setBiteDefense or not it.setScratchDefense then return false end
    local b, c = math.min(J.DEF_TOP, (tonumber(n.b) or 0) + J.BITE), math.min(J.DEF_TOP, (tonumber(n.s) or 0) + J.SCRATCH)
    local did = false
    if (tonumber(call(it, "getBiteDefense")) or b) < b then call(it, "setBiteDefense", b); did = true end
    if (tonumber(call(it, "getScratchDefense")) or c) < c then call(it, "setScratchDefense", c); did = true end
    return did
end
FX.def(LINE, {})
N.work(LINE, {
    sec = 5, item = true,
    needs = { { types = N.set({ "RNR_FineLeather" }), n = 1, ic = "ic_hide", key = "IGUI_RNR_Need_fine" }, { types = THREAD, n = 2, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } },
    tool = TOOL,
    test = function(p, it)
        if not it or not J.patched(it) then return false, "IGUI_RNR_Why_notLeather" end
        local md = call(it, "getModData")
        if md and type(md.RNR_line) == "table" then return false, "IGUI_RNR_Why_lined" end
        return true
    end,
    run = function(p, e, it)
        local md = call(it, "getModData")
        md.RNR_line = { b = tonumber(call(it, "getBiteDefense")) or 0, s = tonumber(call(it, "getScratchDefense")) or 0, by = K.nameOf(p) }
        J.lined(it)
        N.sync(p, it)
        K.toClient(p, "lined", { id = tonumber(call(it, "getID")), n = K.copy(md.RNR_line) })
        FX.xp(p, "Tailoring", 15)
        LOG("%s lined %s: bite %.0f -> %s, scratch %.0f -> %s", K.nameOf(p), N.name(it), md.RNR_line.b, tostring(call(it, "getBiteDefense")), md.RNR_line.s, tostring(call(it, "getScratchDefense")))
        return true, "IGUI_RNR_Msg_lined", tostring(J.BITE), tostring(J.SCRATCH)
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
function J.note(it)
    local md = call(it, "getModData")
    if type(md.RNR_bag) ~= "table" then
        md.RNR_bag = { b = tonumber(call(it, "getCapacity")) or 0, w = tonumber(call(it, "getWeightReduction")) or 0, cap = 0, wr = 0 }
    end
    return md.RNR_bag
end
function J.show(p, it)
    J.apply(it)
    N.sync(p, it)
    local n = call(it, "getModData").RNR_bag
    K.toClient(p, "bag", { id = tonumber(call(it, "getID")), n = { b = n.b, w = n.w, cap = n.cap, wr = n.wr, perk = n.perk, fit = n.fit, tied = n.tied, by = n.by } })
end
local MASTER_NEEDS = { { types = STRIPS, n = 6, ic = "ic_strong", key = "IGUI_RNR_Need_strips" }, { types = THREAD, n = 4, uses = true, ic = "ic_needle", key = "IGUI_RNR_Need_thread" } }
J.MASTER = { needs = MASTER_NEEDS, tool = TOOL }
FX.def(MASTER, {
    cd = 1800,
    picks = { "room", "light" }, lack = N.lacks(J.MASTER, { { "ic_bag", "bag", function(p) local n = J.bag(p); n = n and call(n, "getModData"); return n ~= nil and not (type(n.RNR_bag) == "table" and n.RNR_bag.perk) end } }),
    use = function(p, e, args)
        local it = J.bag(p)
        if not it then return false, "IGUI_RNR_Why_noBag" end
        local pick = args.pick == "light" and "light" or "room"
        local md = call(it, "getModData")
        if md and type(md.RNR_bag) == "table" and md.RNR_bag.perk then return false, "IGUI_RNR_Why_bagMaster" end
        if not N.stock(p, J.MASTER) then return false, "IGUI_RNR_Why_bagNeeds", "6" end
        N.pay(p, J.MASTER)
        local n = J.note(it)
        n.perk, n.by = pick, K.nameOf(p)
        local room = math.max(1, math.ceil((tonumber(n.b) or 0) * J.ROOM))
        if pick == "room" then n.cap = n.cap + room else n.wr = n.wr + J.LIGHT end
        J.show(p, it)
        LOG("%s made %s a masterwork (%s)", K.nameOf(p), N.name(it), pick)
        return true, pick == "room" and "IGUI_RNR_Msg_bagRoom" or "IGUI_RNR_Msg_bagLight", tostring(pick == "room" and room or J.LIGHT)
    end,
})
-- things on a character (main inventory only): what the game forgot comes back
function J.sweep(p)
    local list = call(call(p, "getInventory"), "getItems")
    local n = 0
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local it = list:get(i)
        if it and (instanceof(it, "InventoryContainer") and J.apply(it) or instanceof(it, "Clothing") and J.lined(it)) then n = n + 1 end
    end
    if n > 0 then K.logOnce("sweep:" .. K.nameOf(p), "Leather", "%s: %d worked-on thing(s) got their values back after loading (logged once)", K.nameOf(p), n) end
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
