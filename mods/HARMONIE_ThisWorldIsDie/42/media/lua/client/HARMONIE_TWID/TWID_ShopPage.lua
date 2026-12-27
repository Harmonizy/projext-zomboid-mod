--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.7: the Exchange tab (client)
--
-- Points for things. Everybody: the list in groups, what one can pay for is
-- bright. Admins also: a form for one line of the list, and the search of
-- things. The server checks everything again (TWID_Shop).
--============================================================================

require "HARMONIE_TWID/TWID_MissionPage"
local K = HARMONIE_TWID
local C, T, call = K.Client, K.T, K.call
local WIN = K.Window
local W, COL, S, M, L = WIN.Class, WIN.COL, WIN.S, WIN.M, WIN.L
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local Q = K.MissionPage
K.ShopPage = K.ShopPage or {}
local P = K.ShopPage
P.cat = P.cat or "all"
local function num(n) return string.format("%.0f", n or 0) end
local function shift() return isShiftKeyDown and isShiftKeyDown() or false end

function P.got(a) P.list = a.list or {} end
-- the game's picture and group of a thing
local info = {}
function P.info(ft)
    local q = info[ft]
    if not q then
        local sm = getScriptManager and getScriptManager()
        local it = sm and call(sm, "FindItem", ft)
        q = { group = Q.groupOf(tostring(it and call(it, "getDisplayCategory") or "")), pic = it and call(it, "getNormalTexture") or nil }
        info[ft] = q
    end
    return q
end
-- favourites: kept on this computer, by the type of the thing
function P.favs()
    local s = C.loadPrefs().fav or ""
    if P.favOf ~= s then
        P.favOf, P.favSet = s, {}
        for ft in s:gmatch("[^,]+") do P.favSet[ft] = true end
    end
    return P.favSet
end
function P.toggle(ft)
    local f, l = P.favs(), {}
    for k in pairs(f) do if k ~= ft then l[#l + 1] = k end end
    if not f[ft] then l[#l + 1] = ft end
    table.sort(l)
    C.setPref("fav", #l > 0 and table.concat(l, ",") or nil)
end
-- favourites first, then cheap ones first
function P.shown()
    local l, f = {}, P.favs()
    for _, q in ipairs(P.list or {}) do if P.cat == "all" or P.cat == "fav" and f[q.item] or P.info(q.item).group == P.cat then l[#l + 1] = q end end
    table.sort(l, function(a, b)
        if (f[a.item] == true) ~= (f[b.item] == true) then return f[a.item] == true end
        if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
    return l
end
function W:shopRow(q, x, y, w, why)
    local h = fh(S) * 2 + 18
    local pts = C.st.pts or 0
    local can = pts >= q.price
    local admin = C.admin()
    self:rect(x, y, w, h, 1, COL.gap)
    if admin and P.draft and P.draft.id == q.id then self:frame(x, y, w, h, 1, COL.gold) end
    self:hit(x, y, w, h, nil, WIN.itemName(q.item) .. "|" .. q.item, false)
    local pic = P.info(q.item).pic
    if pic then self:drawTextureScaled(pic, x + 8, y + (h - 32) / 2, 32, 32, can and 1 or 0.45, 1, 1, 1) end
    local label = T("IGUI_TWID_Shop_buy")
    local bw, bx = tw(label) + 24, x + w - 8
    bx = bx - bw
    local bh = fh(S) + 12
    local no = why or not can and T("IGUI_TWID_Shop_short", num(q.price - pts)) or nil
    self:button(bx, y + (h - bh) / 2, label, not no and function() C.send("sBuy", { id = q.id, price = q.price }) end or nil, { w = bw, h = bh, gold = true, off = no ~= nil, tip = no })
    if admin then
        bx = bx - 38
        self:button(bx, y + (h - bh) / 2, "", function() P.draft = { id = q.id, item = q.item, n = q.n, price = q.price } end, { w = 34, h = bh, icon = "tab_make", tip = T("IGUI_TWID_Shop_edit") })
    end
    bx = bx - 38
    local fav = P.favs()[q.item] == true
    self:button(bx, y + (h - bh) / 2, "", function() P.toggle(q.item) end, { w = 34, h = bh, icon = "ic_star", gold = fav, tip = T(fav and "IGUI_TWID_Shop_unfav" or "IGUI_TWID_Shop_fav") })
    local room = bx - x - 58
    self:txt(fit((q.n > 1 and num(q.n) .. " x " or "") .. WIN.itemName(q.item), room), x + 48, y + 6, can and COL.text or COL.dim)
    self:txt(T("IGUI_TWID_Points", num(q.price)), x + 48, y + 10 + fh(S), can and COL.gold or COL.off)
    return y + h + 5
end
function W:shopList(x, y, w, h)
    local why = WIN.misWhy()
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_Shop_goods"), "tab_shop")
    local pts = T("IGUI_TWID_Points", num(C.st.pts))
    self:txtR(pts, x + w - 16, y + 7, COL.good, M)
    self:txtR(T("IGUI_TWID_Shop_mine"), x + w - 24 - tw(pts, M), y + 7 + (fh(M) - fh(S)) / 2, COL.dim)
    self:txt(fit(why or T("IGUI_TWID_Shop_help"), w - 28), x + 14, yy, why and COL.bad or COL.dim)
    yy = yy + fh(S) + 8
    -- only groups that have something in them
    local has = { all = true }
    for _, q in ipairs(P.list or {}) do has[P.info(q.item).group] = true; if P.favs()[q.item] then has.fav = true end end
    if not has[P.cat] then P.cat = "all" end
    local cx, ch = x + 12, fh(S) + 8
    local cats = { "all", "fav" }
    for i = 2, #Q.CATS do cats[#cats + 1] = Q.CATS[i] end
    for _, k in ipairs(cats) do
        if has[k] then
            local label = T("IGUI_TWID_Cat_" .. k)
            local cw = tw(label) + 18
            if cx + cw > x + w - 12 then cx, yy = x + 12, yy + ch + 4 end
            self:button(cx, yy, label, function() P.cat = k; self.scroll.shop = 0 end, { w = cw, h = ch, gold = P.cat == k })
            cx = cx + cw + 4
        end
    end
    yy = yy + ch + 10
    local l = P.shown()
    if #l == 0 then self:para(T(P.list and "IGUI_TWID_Shop_empty" or "IGUI_TWID_Shop_wait"), x + 14, yy, w - 28, COL.dim) return end
    self:scrolled("shop", x + 8, yy, w - 16, y + h - yy - 8, function(ly)
        local cols = math.max(1, math.floor((w - 30) / 330))
        local cw = math.floor((w - 34 - (cols - 1) * 8) / cols)
        local to = ly
        for i, q in ipairs(l) do
            local c = (i - 1) % cols
            to = self:shopRow(q, x + 12 + c * (cw + 8), ly, cw, why)
            if c == cols - 1 then ly = to end
        end
        return to
    end)
end
-- admins: one line of the list
function W:shopForm(x, y, w, h)
    local d = P.draft
    local yy = self:zone(x, y, w, h, T(d and d.id and "IGUI_TWID_Shop_edit" or "IGUI_TWID_Shop_new"), "ic_save")
    if not d then self:para(T("IGUI_TWID_Shop_pick"), x + 14, yy, w - 28, COL.dim) return end
    local name = fit(WIN.itemName(d.item), (w - 28) * 0.6)
    self:txt(name, x + 14, yy + 2, COL.text)
    self:txt(fit(d.item, w - 40 - tw(name)), x + 26 + tw(name), yy + 2, COL.dim)
    yy = yy + fh(S) + 10
    yy = self:makeStep(x + 10, yy, w - 20, T("IGUI_TWID_Shop_n"), num(d.n), function(dir) d.n = K.clamp(d.n + dir * (shift() and 10 or 1), 1, K.Shop.MAX_N) end)
    yy = self:makeStep(x + 10, yy, w - 20, T("IGUI_TWID_Shop_price"), num(d.price), function(dir) d.price = K.clamp(d.price + dir * (shift() and 25 or 1), 1, K.Shop.MAX_PRICE) end, nil, T("IGUI_TWID_Shop_shift"))
    yy = yy + 6
    local bw = math.floor((w - 40) / 3)
    self:button(x + 14, yy, T(d.id and "IGUI_TWID_SaveOver" or "IGUI_TWID_Shop_add"), function()
        C.send("admin", { op = "sSave", id = d.id, item = d.item, n = d.n, price = d.price })
        P.draft = nil
    end, { w = bw, gold = true })
    self:button(x + 20 + bw, yy, T("IGUI_TWID_Shop_delete"), d.id and function() C.send("admin", { op = "sDelete", id = d.id }); P.draft = nil end or nil, { w = bw, off = not d.id })
    self:button(x + 26 + bw * 2, yy, T("IGUI_TWID_Shop_cancel"), function() P.draft = nil end, { w = bw })
end
function W:page_shop(x, y, w, h)
    -- asked once for every window; changes come by themselves
    if P.askedBy ~= self then P.askedBy = self; C.send("shop") end
    if not C.admin() then self:part("shopList", self.shopList, x, y, w, h) return end
    local rw = math.floor(w * 0.33)
    local fhh = fh(M) + fh(S) * 4 + 88
    self:part("shopList", self.shopList, x, y, w - rw - 12, h)
    self:part("shopForm", self.shopForm, x + w - rw, y, rw, fhh)
    self:part("shopFind", self.itemFinder, x + w - rw, y + fhh + 12, rw, h - fhh - 12, function(ft)
        return { { T("IGUI_TWID_Shop_add"), function() P.draft = { item = ft, n = 1, price = K.Shop.worth({ { ft, 1 } }) } end, P.draft ~= nil and P.draft.item == ft } }
    end)
end

return P
