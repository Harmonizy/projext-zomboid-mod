--============================================================================
-- HARMONIE - Event Nor Eated 1.6.0: the admin "Gifts" tab, 1.7.0: the player's
-- "Open gifts" tab (client)
--
-- Owner 2026-12-24: "in the event debug page: give gift boxes -- to everyone,
-- how many; to one player, how many; give peeking glasses". The box and the
-- glasses belong to HARMONIE - Life With Style (its gacha items): this tab
-- only asks its server (LWS_Gift.lua, AdminGift / AdminGiftList), which checks
-- the admin again, gives and answers with the new counts. Without that mod
-- the tab says so.
--============================================================================
require "HARMONIE_EVT/EVT_Window"
local E = HARMONIE_EVT
local WIN = E.Window
local W = WIN.class
if not W then E.log("Gifts", "the event window is missing -- no gifts tab"); return end

local function T(k, ...) return E.T(k, ...) end
local function fh(f) return getTextManager():getFontHeight(f or UIFont.Small) end
local function tw(s, f) return getTextManager():MeasureStringX(f or UIFont.Small, tostring(s)) end
local function fit(s, w)
    s = tostring(s or "")
    if tw(s) <= w then return s end
    while #s > 1 and tw(s .. "..") > w do s = s:sub(1, #s - 1) end
    return s .. ".."
end

local ITEMS = {
    { id = "GiftBox", pic = "media/textures/Item_LWSG_GiftBox.png" },
    { id = "PeekGlasses", pic = "media/textures/Item_LWSG_PeekGlasses.png" },
}
local MAX = 99
local function lws() return LWS and LWS.Client and LWS.Client.send and LWS.GiftRules and LWS or nil end
local function itemName(id) return T("IGUI_LWSG_Name_" .. id) end

function W:giftAsk(why)
    local L = lws()
    if not L then return end
    self.giftAsked = E.nowMs()
    E.log("Gifts", "asked for the player list (%s)", tostring(why))
    L.Client.send("AdminGiftList", {})
end
function W:giftState()
    self.gift = self.gift or { what = "GiftBox", n = 1 }
    return self.gift
end
function W:giftSend(args, name)
    local L, g = lws(), self:giftState()
    if not L then return end
    args.what, args.n = g.what, g.n
    E.log("Gifts", "give %d x %s to %s", g.n, g.what, args.all and (args.offline and "everyone, offline too" or "everyone online") or tostring(args.owner))
    self.giftSeen = L.Client.giftAdminAt
    self.giftTo = name
    L.Client.send("AdminGift", args)
end

function W:renderGifts(x, y, w, h)
    local th = self.th
    if not E.isAdmin(self.player) then self.tab = "goals"; return end
    local L = lws()
    if not L then
        local yy = self:card(x, y, w, h, T("IGUI_EVT_GiftTitle"))
        self:wrap(T("IGUI_EVT_GiftNoLWS"), x + 12, yy + 4, w - 24, th.bad)
        return
    end
    if not self.giftAsked then self:giftAsk("tab opened") end
    local data = L.Client.giftAdmin
    local g = self:giftState()
    -- an answer to a give: say what happened
    if data and data.note and self.giftSeen ~= nil and L.Client.giftAdminAt ~= self.giftSeen then
        self.giftSeen = nil
        self.note = { at = E.nowMs(), text = T("IGUI_EVT_GiftDone", tostring(data.note.n), itemName(data.note.id), self.giftTo or T("IGUI_EVT_GiftPlayers", tostring(data.note.players))) }
    end
    local list = data and data.players or {}
    local online = 0
    for _, r in ipairs(list) do if r.online then online = online + 1 end end

    -- left: who
    local lw = 330
    local yy = self:card(x, y, lw, h, T("IGUI_EVT_GiftWho", tostring(online), tostring(#list)))
    local rowH = fh() * 2 + 8
    local vh = y + h - yy - 6
    local maxS = math.max(0, #list * (rowH + 4) - vh)
    self.scroll.gifts = math.min(self.scroll.gifts or 0, maxS)
    local sel
    self:setStencilRect(x + 1, yy, lw - 2, vh)
    local ry = yy - self.scroll.gifts
    for _, r in ipairs(list) do
        local on = g.who == r.key
        if on then sel = r end
        if ry + rowH > yy and ry < yy + vh then
            self:rect(x + 6, ry, lw - 12, rowH, on and 0.95 or 0.5, on and th.head or th.bg)
            self:frame(x + 6, ry, lw - 12, rowH, on and 1 or 0.5, on and th.accent or th.line)
            self:rect(x + 13, ry + 9, 7, 7, 1, r.online and th.good or th.dim)
            self:txt(fit(r.name, lw - 44), x + 26, ry + 3, r.online and th.text or th.dim)
            self:txt(fit(T("IGUI_EVT_GiftHas", tostring(r.box or 0), tostring(r.glasses or 0)), lw - 44), x + 26, ry + 3 + fh(), th.dim)
            local top, bot = math.max(ry, yy), math.min(ry + rowH, yy + vh)
            self:hit(x + 6, top, lw - 12, bot - top, function(win) win:giftState().who = r.key end, T(r.online and "IGUI_EVT_GiftPickTip" or "IGUI_EVT_GiftOffTip"))
        end
        ry = ry + rowH + 4
    end
    self:clearStencilRect()
    if #list == 0 then self:txt(T("IGUI_EVT_GiftLoading"), x + 12, yy + 4, th.dim) end

    -- right: what, how many, to whom
    local rx, rw = x + lw + 10, w - lw - 10
    local ty = self:card(rx, y, rw, h, T("IGUI_EVT_GiftTitle"))
    self:txt(T("IGUI_EVT_GiftWhat"), rx + 12, ty, th.accent)
    ty = ty + fh() + 4
    local cw = math.floor((rw - 34) / 2)
    for i, it in ipairs(ITEMS) do
        local cx = rx + 12 + (i - 1) * (cw + 10)
        local on = g.what == it.id
        local over = self:over(cx, ty, cw, 84)
        self:rect(cx, ty, cw, 84, on and 0.95 or (over and 0.75 or 0.5), on and th.head or th.bg)
        self:frame(cx, ty, cw, 84, on and 1 or 0.6, on and th.accent or th.line)
        local ok, pic = pcall(getTexture, it.pic)
        if ok and pic then self:drawTextureScaled(pic, cx + 8, ty + 10, 64, 64, 1, 1, 1, 1) end
        self:txt(fit(itemName(it.id), cw - 88), cx + 80, ty + 14, th.text)
        self:txt(fit(T("IGUI_EVT_GiftWhat_" .. it.id), cw - 88), cx + 80, ty + 18 + fh(), th.dim)
        self:hit(cx, ty, cw, 84, function(win) win:giftState().what = it.id end, T("IGUI_LWSG_Desc_" .. it.id))
    end
    ty = ty + 96
    self:txt(T("IGUI_EVT_GiftHowMany"), rx + 12, ty, th.accent)
    ty = ty + fh() + 4
    local bx = rx + 12
    for _, d in ipairs({ -10, -1, 0, 1, 10 }) do
        if d == 0 then
            self:rect(bx, ty, 64, fh() + 10, 0.95, th.barBg)
            self:frame(bx, ty, 64, fh() + 10, 1, th.accent)
            self:txtC(tostring(g.n), bx + 32, ty + 5, th.text)
            bx = bx + 70
        else
            bx = bx + self:button(bx, ty, (d > 0 and "+" or "") .. d, function(win)
                local s = win:giftState()
                s.n = math.max(1, math.min(MAX, s.n + d))
            end, (d < 0 and g.n > 1) or (d > 0 and g.n < MAX), nil, 44) + 6
        end
    end
    bx = bx + 8
    for _, n in ipairs({ 1, 3, 5, 10 }) do
        bx = bx + self:chip(bx, ty + 2, "x" .. n, g.n == n, function(win) win:giftState().n = n end) + 5
    end
    ty = ty + fh() + 26
    -- to everyone: a second click within 4 s
    local function twice(name, args, label)
        return function(win)
            local c = win.confirm
            if c and c.op == name and c.id == g.what .. g.n and E.nowMs() - c.at < 4000 then
                win.confirm = nil
                win:giftSend(args, label)
            else
                win.confirm = { op = name, id = g.what .. g.n, at = E.nowMs() }
            end
        end
    end
    local function asking(name) local c = self.confirm; return c and c.op == name and c.id == g.what .. g.n and E.nowMs() - c.at < 4000 end
    local n, nm = tostring(g.n), itemName(g.what)
    self:txt(T("IGUI_EVT_GiftAll"), rx + 12, ty, th.accent)
    ty = ty + fh() + 4
    self:button(rx + 12, ty, asking("giftAll") and T("IGUI_EVT_GiftSure") or fit(T("IGUI_EVT_GiftAllBtn", n, tostring(online), nm), rw - 40),
        twice("giftAll", { all = true }), online > 0, T("IGUI_EVT_GiftAllTip", n, nm), rw - 24)
    ty = ty + fh() + 16
    self:button(rx + 12, ty, asking("giftOff") and T("IGUI_EVT_GiftSure") or fit(T("IGUI_EVT_GiftOffBtn", n, tostring(#list), nm), rw - 40),
        twice("giftOff", { all = true, offline = true }), #list > 0, T("IGUI_EVT_GiftOffAllTip", n, nm), rw - 24)
    ty = ty + fh() + 26
    self:txt(T("IGUI_EVT_GiftOne"), rx + 12, ty, th.accent)
    ty = ty + fh() + 4
    self:button(rx + 12, ty, sel and fit(T("IGUI_EVT_GiftOneBtn", n, sel.name, nm), rw - 40) or T("IGUI_EVT_GiftPickFirst"),
        function(win) if sel then win:giftSend({ owner = sel.key }, sel.name) end end, sel ~= nil, T("IGUI_EVT_GiftOneTip"), rw - 24)
    ty = ty + fh() + 20
    if ty < y + h - fh() then self:wrap(T("IGUI_EVT_GiftHint"), rx + 12, ty, rw - 24, th.dim, y + h - 4) end
end

-- ------------------------------------------------------------------ the player's tab
-- Owner 2026-12-24: "a tab to open gifts in the event window, so it can be used
-- instead of LWS". The same boxes, the same window (LWSGiftUI): Life With
-- Style's gacha tab still works too.
function E.giftsOn()
    local L = lws()
    return L ~= nil and LWSGiftUI ~= nil and L.GachaClient ~= nil
end
local function ui(name)
    local ok, t = pcall(getTexture, "media/ui/LWS_Gift/" .. name .. ".png")
    return ok and t or nil
end
function W:renderMyGift(x, y, w, h)
    local th = self.th
    if not E.giftsOn() then self.tab = "goals"; return end
    local L = lws()
    local R, GC = L.GiftRules, L.GachaClient
    local boxes, pairsN = GC.count(R.BOX), GC.count(R.GLASSES)
    local looks = pairsN * R.glassesUses() + (tonumber(L.Client.gacha and L.Client.gacha.looks) or 0)
    -- left: the room with three of the boxes (another trio every few seconds)
    local rw = 300
    local lw = w - rw - 10
    local yy = self:card(x, y, lw, h, T("IGUI_EVT_MyGiftTitle"))
    local pw = math.min(lw - 16, math.floor((h - (yy - y) - 74) * 1.6))
    local ph = math.floor(pw / 1.6)
    local k = pw / 960
    local px = x + math.floor((lw - pw) / 2)
    local t = E.nowMs()
    local function img(name, ix, iy, iw, ih, a)
        local tx = ui(name)
        if tx then self:drawTextureScaled(tx, px + ix * k, yy + iy * k, iw * k, ih * k, a or 1, 1, 1, 1) end
    end
    img("night", 376, 68, 208, 164)
    img("room", 0, 0, 960, 600)
    img("fire" .. (math.floor(t / 110) % 6), 732, 300, 128, 120)
    img("tree" .. math.max(0, math.min(4, math.floor(2.5 + 2 * math.sin(t / 1150)))), 20, 28, 324, 436)
    img("lights" .. (math.floor(t / 620) % 4), 0, 0, 960, 600)
    local trio = math.floor(t / 6000) * 5
    local over = self:over(px, yy, pw, ph)
    for i = 1, 3 do
        local d = (trio + (i - 1) * 4) % (R.LOOKS or 1) + 1
        local hop = over and boxes > 0 and math.abs(math.sin(t / 170 + i * 1.1)) * 14 or 0
        img("shadow", 240 * i - 100, 536, 200, 48)
        img("box" .. d .. "_2", 240 * i - 100, 372 - hop, 200, 200, boxes > 0 and 1 or 0.45)
    end
    self:frame(px, yy, pw, ph, 1, th.accent)
    local function open(win) E.log("Gifts", "opens a gift box from the event window"); LWSGiftUI.open(win.player, false) end
    if boxes > 0 then self:hit(px, yy, pw, ph, open, T("IGUI_EVT_MyGiftOpenTip")) end
    self:button(x + 8, y + h - fh() - 24, boxes > 0 and T("IGUI_EVT_MyGiftOpen", tostring(boxes)) or T("IGUI_EVT_MyGiftNone"),
        open, boxes > 0, T(boxes > 0 and "IGUI_EVT_MyGiftOpenTip" or "IGUI_EVT_MyGiftNoneTip"), lw - 16)
    -- right: what I have, the odds, how it works
    local rx = x + lw + 10
    local ry = self:card(rx, y, rw, h, T("IGUI_EVT_MyGiftHave"))
    for _, it in ipairs({ { ITEMS[1].pic, boxes, itemName("GiftBox"), T("IGUI_EVT_MyGiftBoxes", tostring(boxes)) },
                          { ITEMS[2].pic, looks, itemName("PeekGlasses"), T("IGUI_EVT_MyGiftLooks", tostring(looks)) } }) do
        local ok, pic = pcall(getTexture, it[1])
        local a = it[2] > 0 and 1 or 0.35
        if ok and pic then self:drawTextureScaled(pic, rx + 10, ry, 52, 52, a, 1, 1, 1) end
        self:txt(fit(it[3], rw - 84), rx + 70, ry + 8, it[2] > 0 and th.text or th.dim)
        self:txt(fit(it[4], rw - 84), rx + 70, ry + 10 + fh(), it[2] > 0 and th.good or th.dim)
        ry = ry + 60
    end
    ry = ry + 4
    self:txt(T("IGUI_LWSGB_Odds"), rx + 12, ry, th.accent)
    ry = ry + fh() + 4
    for i = #R.TIERS, 1, -1 do
        local tr = R.TIERS[i]
        self:rect(rx + 14, ry + 5, 8, 8, 1, tr.c)
        self:txt(T("IGUI_LWSGB_TierShort_" .. tr.id), rx + 28, ry, th.text)
        local pc = R.percent(tr.id)
        self:txtR(((pc >= 10 or pc == math.floor(pc)) and string.format("%.0f", pc) or string.format("%.1f", pc)) .. "%", rx + rw - 14, ry, tr.c)
        ry = ry + fh() + 3
    end
    ry = ry + 8
    self:wrap(T("IGUI_EVT_MyGiftHow", tostring(R.glassesUses())), rx + 12, ry, rw - 24, th.dim, y + h - fh())
end

E.log("Gifts", "gifts tab ready (Life With Style %s)", lws() and "loaded" or "not loaded yet")
return W
