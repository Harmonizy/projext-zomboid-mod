--============================================================================
-- HARMONIE - Life With Style 1.6.0: player vending machines -- the window and
-- the right-clicks (client). Shared rules / server: LWS_Vending.lua.
--   ONE right-click entry "Vending machine" (1.7.0, owner) with a submenu:
--   on the ground "Place my vending machine here" (1 per player, sandbox
--   VendingPerPlayer); on a placed machine its shop window (owner: price
--   editor; others: the offers and every way to pay) and "Take the vending
--   machine away" (owner, empty machines only). Admin tools (look of placed
--   machines, take anyone's machine away) are in the HARMONIE debug menu.
--   Pointing at a player machine shows its owner's name (both yours and
--   others'). A price may be ANY item of the game: the picker searches by
--   the Thai or English name or the item id.
--============================================================================

require "ISUI/ISPanel"
require "ISUI/ISTextEntryBox"
require "HARMONIELifeWithStyle/LWS_Vending"
local V = LWSV
local call = V.call
local log = function(fmt, ...) LWS.log("Vending", fmt, ...) end
local W = ISPanel:derive("LWSVendingWindow")
V.Window = V.Window or {}
local WIN = V.Window
local WW, WH = 780, 540
local HEAD, TABH = 30, 28
local C = {
    bg = { 0.07, 0.06, 0.05 }, card = { 0.12, 0.10, 0.08 }, line = { 0.55, 0.45, 0.28 }, accent = { 0.95, 0.75, 0.35 },
    text = { 0.95, 0.92, 0.86 }, dim = { 0.66, 0.62, 0.55 }, good = { 0.45, 0.88, 0.48 }, bad = { 1.0, 0.45, 0.40 }, gold = { 1.0, 0.82, 0.30 },
}
local function T(k, ...) return LWS.T(k, ...) end
local function SF() return UIFont.Small end
local function fh(f) return getTextManager():getFontHeight(f or UIFont.Small) end
local function tw(s, f) return getTextManager():MeasureStringX(f or UIFont.Small, tostring(s)) end
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    while #s > 1 and tw(s .. "..", f) > w do s = s:sub(1, #s - 1) end
    return s .. ".."
end
local texCache = {}
local function typeTex(ft)
    if texCache[ft] ~= nil then return texCache[ft] or nil end
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    local t = nil
    if sc then
        local icon = call(sc, "getIcon")
        if icon then t = getTexture("Item_" .. tostring(icon)) end
        if not t and sc.getNormalTexture then t = call(sc, "getNormalTexture") end
    end
    texCache[ft] = t or false
    return t
end


-- ------------------------------------------------------------------ open / close
function WIN.open(player, key)
    local w = WIN.instance
    if not w then
        local x = math.floor((getCore():getScreenWidth() - WW) / 2)
        local y = math.floor((getCore():getScreenHeight() - WH) / 2)
        w = W:new(x, y, WW, WH, player)
        w:initialise()
        w:addToUIManager()
        WIN.instance = w
    end
    w.player = player or w.player
    if key then w.machine = key; w.draft = nil end
    w:setVisible(true)
    w:bringToTop()
    w:lookAgain("open")
    log("window opened for the machine at %s,%s,%s", tostring(key and key.x), tostring(key and key.y), tostring(key and key.z))
    return w
end
function WIN.close()
    local w = WIN.instance
    if not w then return end
    w:setVisible(false)
    w:removeFromUIManager()
    WIN.instance = nil
end
function W:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.tab = "shop"
    o.scroll = {}
    o.hits = {}
    o.moveWithMouse = true
    o.background = false
    return o
end
-- what the player carries, by type (the price picker)
function W:lookAgain(why)
    self.carriedN = {}
    local p = self.player
    if not p then return end
    V.eachCarried(p, function(it)
        local ft = call(it, "getFullType")
        if ft and not call(it, "isFavorite") then self.carriedN[ft] = (self.carriedN[ft] or 0) + 1 end
    end)
    self.lookGen = V.gen
end
-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f, a) self:drawText(tostring(s), x, y, c[1], c[2], c[3], a or 1, f or SF()) end
function W:txtC(s, x, y, c, f) self:drawTextCentre(tostring(s), x, y, c[1], c[2], c[3], 1, f or SF()) end
function W:hit(x, y, w, h, fn, tip) self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip } end
function W:over(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end
function W:button(x, y, label, fn, enabled, tip, wide)
    local w = wide or (tw(label) + 22)
    local h = fh() + 10
    local on = enabled ~= false
    local over = on and self:over(x, y, w, h)
    self:rect(x, y, w, h, on and (over and 0.95 or 0.8) or 0.35, { 0.30, 0.22, 0.10 })
    self:frame(x, y, w, h, on and 1 or 0.4, C.accent)
    self:txtC(label, x + w / 2, y + 5, on and C.text or C.dim)
    if on then self:hit(x, y, w, h, fn, tip) elseif tip then self:hit(x, y, w, h, nil, tip) end
    return w, h
end
function W:chip(x, y, label, sel, fn, tip)
    local w, h = tw(label) + 16, fh() + 6
    self:rect(x, y, w, h, sel and 0.95 or 0.5, sel and { 0.42, 0.30, 0.12 } or C.card)
    self:frame(x, y, w, h, sel and 1 or 0.5, sel and C.gold or C.line)
    self:txtC(label, x + w / 2, y + 3, sel and C.text or C.dim)
    self:hit(x, y, w, h, fn, tip)
    return w
end
function W:card(x, y, w, h, title)
    self:rect(x, y, w, h, 0.9, C.card)
    self:frame(x, y, w, h, 0.7, C.line)
    if title then self:txt(fit(title, w - 12), x + 6, y + 4, C.accent); return y + fh() + 8 end
    return y + 6
end
function W:wrapText(s, x, y, w, c)
    local line = ""
    local lh = fh()
    for word in tostring(s):gmatch("%S+") do
        local test = line == "" and word or (line .. " " .. word)
        if tw(test) > w and line ~= "" then
            self:txt(line, x, y, c); y = y + lh; line = word
        else line = test end
    end
    if line ~= "" then self:txt(line, x, y, c); y = y + lh end
    return y
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    self.hits = {}
    self.pickShown = false
    self.tip = nil
    self:rect(0, 0, self.width, self.height, 0.97, C.bg)
    self:frame(0, 0, self.width, self.height, 1, C.line)
    self:rect(1, 1, self.width - 2, HEAD, 0.95, { 0.16, 0.12, 0.06 })
    self:txt(T("IGUI_LWSV_Title"), 12, 6, C.accent, UIFont.Medium)
    self:button(self.width - 130, 3, T("IGUI_LWSV_Refresh"), function(win) win:lookAgain("Refresh") end, true, T("IGUI_LWSV_RefreshTip"), 90)
    self:button(self.width - 30, 4, "X", function() WIN.close() end, true, nil, 24)
end

function W:render()
    if V.gen ~= self.lookGen then self:lookAgain("changed") end
    local x, y, w, h = 10, HEAD + 8, self.width - 20, self.height - HEAD - 18
    local ok, err = pcall(function() self:renderShop(x, y, w, h) end)
    if not ok then LWS.logOnce("vdraw", "Vending", "window draw error: %s", tostring(err)) end
    if self.pickEntry and not self.pickShown and self.pickEntry:getIsVisible() then self.pickEntry:setVisible(false) end
    -- a note from the last answer, 4 s
    if self.note and (getTimestampMs and getTimestampMs() or 0) - self.note.at < 4000 then
        local s = self.note.text
        local nw = tw(s) + 20
        self:rect((self.width - nw) / 2, self.height - 34, nw, fh() + 10, 0.95, { 0.10, 0.08, 0.05 })
        self:frame((self.width - nw) / 2, self.height - 34, nw, fh() + 10, 1, self.note.bad and C.bad or C.good)
        self:txtC(s, self.width / 2, self.height - 29, self.note.bad and C.bad or C.good)
    end
    -- hover text
    for _, hh in ipairs(self.hits) do
        if hh.tip and self:over(hh.x, hh.y, hh.w, hh.h) then self.tip = hh.tip end
    end
    if self.tip then
        local mx, my = self:getMouseX(), self:getMouseY()
        local tWide = math.min(320, tw(self.tip) + 16)
        local lines = 1 + math.floor(tw(self.tip) / 300)
        local bx = math.min(mx + 14, self.width - tWide - 4)
        local by = math.min(my + 16, self.height - lines * fh() - 14)
        self:rect(bx, by, tWide, lines * fh() + 10, 0.96, { 0.04, 0.03, 0.02 })
        self:frame(bx, by, tWide, lines * fh() + 10, 1, C.line)
        self:wrapText(self.tip, bx + 8, by + 5, tWide - 16, C.text)
    end
end

function W:onMouseDown(x, y)
    for i = #self.hits, 1, -1 do
        local hh = self.hits[i]
        if x >= hh.x and x < hh.x + hh.w and y >= hh.y and y < hh.y + hh.h then
            if hh.fn then hh.fn(self) end
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end
function W:onMouseWheel(del)
    local key = self.tab .. ":" .. tostring(self.wheelKey or "")
    self.scroll[key] = math.max(0, (self.scroll[key] or 0) + del * 40)
    return true
end
function W:scrollOf(key) return self.scroll[self.tab .. ":" .. key] or 0 end

-- ------------------------------------------------------------------ shop tab
local function copyOffers(list)
    local out = {}
    for _, o in ipairs(list or {}) do
        local alts = {}
        for _, a in ipairs(o.alts or {}) do
            local opt = {}
            -- only item / server-money prices (an older saved kind is dropped)
            for _, e in ipairs(a) do if e.k == "i" or e.k == "c" then opt[#opt + 1] = { k = e.k, t = e.t, n = e.n } end end
            alts[#alts + 1] = opt
        end
        out[#out + 1] = { t = o.t, q = o.q, alts = alts }
    end
    return out
end
local function priceText(a)
    local parts = {}
    for _, e in ipairs(a or {}) do
        if e.k == "i" then parts[#parts + 1] = tostring(e.n) .. "x " .. V.typeName(e.t)
        elseif e.k == "c" then parts[#parts + 1] = tostring(e.n) .. " " .. V.currencyName() end
    end
    return table.concat(parts, " + ")
end
WIN.priceText = priceText

function W:renderShop(x, y, w, h)
    local k = self.machine
    local obj = k and V.findMachine(k.x, k.y, k.z, k.i)
    if not obj then
        self:card(x, y, w, h, T("IGUI_LWSV_Tab_shop"))
        self:txt(T("IGUI_LWSV_Why_noMachine"), x + 12, y + 30, C.bad)
        return
    end
    local sh = V.shopOf(obj)
    local me = V.userOf(self.player)
    if not sh or not sh.owner then
        local top = self:card(x, y, w, h, T("IGUI_LWSV_Title"))
        self:wrapText(T("IGUI_LWSV_NotPlayers"), x + 12, top, w - 24, C.dim)
        return
    end
    if sh.owner == me then return self:renderShopOwner(x, y, w, h, obj, sh, k) end
    return self:renderShopBuyer(x, y, w, h, obj, sh, k)
end

function W:renderShopBuyer(x, y, w, h, obj, sh, k)
    local top = self:card(x, y, w, h, T("IGUI_LWSV_ShopOf", tostring(sh.owner)))
    local cont = V.machineContainer(obj)
    local bottom = y + h - 6
    if self:over(x, top, w, bottom - top) then self.wheelKey = "buy" end
    local sy = top - self:scrollOf("buy")
    self:setStencilRect(x + 2, top, w - 4, bottom - top)
    local shown = 0
    for oi, o in ipairs(sh.offers or {}) do
        local stock = #V.stockOf(cont, o.t)
        local blockH = 46 + #o.alts * (fh() + 14)
        if sy + blockH > top and sy < bottom then
            self:rect(x + 6, sy, w - 12, blockH - 6, 0.6, C.bg)
            local tex = typeTex(o.t)
            if tex then self:drawTextureScaled(tex, x + 10, sy + 4, 36, 36, 1, 1, 1, 1) end
            self:txt(T("IGUI_LWSV_OfferHead", tostring(o.q), V.typeName(o.t)), x + 52, sy + 4, C.text)
            self:txt(T("IGUI_LWSV_InStock", tostring(stock)), x + 52, sy + 4 + fh(), stock >= o.q and C.good or C.bad)
            local ay = sy + 44
            for ai, a in ipairs(o.alts) do
                local ok, why = V.canPay(self.player, a)
                local enough = stock >= o.q
                self:txt(fit(T("IGUI_LWSV_PayWith", priceText(a)), w - 140), x + 20, ay + 4, ok and C.text or C.dim)
                if ay >= top and ay + fh() + 10 <= bottom then
                    self:button(x + w - 100, ay, T("IGUI_LWSV_Pay"), function()
                        log("Window", "buy offer %d option %d at %s's machine", oi, ai, tostring(sh.owner))
                        LWS.toServer(self.player, "vBuy", { x = k.x, y = k.y, z = k.z, i = k.i, o = oi, a = ai })
                    end, ok and enough, (not enough and T("IGUI_LWSV_Why_sold")) or (not ok and T("IGUI_LWSV_Why_" .. tostring(why))) or nil, 86)
                end
                ay = ay + fh() + 14
            end
        end
        sy = sy + blockH
        shown = shown + 1
    end
    self:clearStencilRect()
    if shown == 0 then self:txt(T("IGUI_LWSV_NoOffers"), x + 12, top + 4, C.dim) end
end

-- the owner: items in the machine (left), the offer being edited (right)
function W:renderShopOwner(x, y, w, h, obj, sh, k)
    if not self.draft or self.draftFor ~= (k.x .. "," .. k.y .. "," .. k.z .. "," .. tostring(k.i)) then
        self.draft = copyOffers(sh.offers)
        self.draftFor = k.x .. "," .. k.y .. "," .. k.z .. "," .. tostring(k.i)
        self.editType, self.pickFor = nil, nil
    end
    local cont = V.machineContainer(obj)
    local leftW = 240
    local top = self:card(x, y, leftW, h, T("IGUI_LWSV_InMachine"))
    -- distinct types in the machine
    local types, counts = {}, {}
    local items = cont and call(cont, "getItems")
    if items then
        for i = 0, items:size() - 1 do
            local ft = call(items:get(i), "getFullType")
            if ft then
                if not counts[ft] then types[#types + 1] = ft; counts[ft] = 0 end
                counts[ft] = counts[ft] + 1
            end
        end
    end
    table.sort(types, function(a, b) return V.typeName(a) < V.typeName(b) end)
    local offerOf = {}
    for oi, o in ipairs(self.draft) do offerOf[o.t] = oi end
    local rowH = 34
    local bottom = y + h - 40
    if self:over(x, top, leftW, bottom - top) then self.wheelKey = "mach" end
    local sy = top - self:scrollOf("mach")
    self:setStencilRect(x + 2, top, leftW - 4, bottom - top)
    for _, ft in ipairs(types) do
        if sy + rowH > top and sy < bottom then
            local sel = self.editType == ft
            self:rect(x + 4, sy, leftW - 8, rowH - 2, sel and 0.95 or 0.5, sel and { 0.30, 0.22, 0.10 } or C.bg)
            local tex = typeTex(ft)
            if tex then self:drawTextureScaled(tex, x + 6, sy + 2, rowH - 6, rowH - 6, 1, 1, 1, 1) end
            self:txt(fit(V.typeName(ft), leftW - rowH - 50), x + rowH + 4, sy + 2, C.text)
            self:txt(T("IGUI_LWSV_Count", tostring(counts[ft])) .. (offerOf[ft] and ("  " .. T("IGUI_LWSV_OnSale")) or ""), x + rowH + 4, sy + 2 + fh(), offerOf[ft] and C.good or C.dim)
            if sy >= top and sy + rowH <= bottom then
                self:hit(x + 4, sy, leftW - 8, rowH - 2, function(win) win.editType = ft; win.pickFor = nil end)
            end
        end
        sy = sy + rowH
    end
    self:clearStencilRect()
    if #types == 0 then self:wrapText(T("IGUI_LWSV_MachineEmpty"), x + 10, top + 2, leftW - 20, C.dim) end
    -- bottom buttons
    self:button(x + 4, y + h - 34, T("IGUI_LWSV_Save"), function(win)
        log("Window", "save %d offer(s)", #win.draft)
        LWS.toServer(win.player, "vOffers", { x = k.x, y = k.y, z = k.z, i = k.i, offers = win.draft })
    end, true, T("IGUI_LWSV_SaveTip"))
    self:button(x + leftW - 100, y + h - 34, T("IGUI_LWSV_TakeAway"), function() LWS.toServer(self.player, "vRemove", k) end, true, T("IGUI_LWSV_TakeAwayTip"), 96)
    -- the editor
    local rx, rw = x + leftW + 8, w - leftW - 8
    local ft = self.editType
    if not ft then
        local t2 = self:card(rx, y, rw, h, T("IGUI_LWSV_Editor"))
        self:wrapText(T("IGUI_LWSV_EditorHelp"), rx + 10, t2, rw - 20, C.dim)
        return
    end
    local oi = offerOf[ft]
    local et = self:card(rx, y, rw, h, T("IGUI_LWSV_EditorFor", V.typeName(ft)))
    if not oi then
        self:button(rx + 10, et, T("IGUI_LWSV_Sell"), function(win)
            win.draft[#win.draft + 1] = { t = ft, q = 1, alts = { {} } }
        end, true)
        return
    end
    local o = self.draft[oi]
    local yy = et
    self:txt(T("IGUI_LWSV_PerSale", tostring(o.q)), rx + 10, yy + 4, C.text)
    self:button(rx + 200, yy, "-", function() o.q = math.max(1, o.q - 1) end, true, nil, 26)
    self:button(rx + 230, yy, "+", function() o.q = math.min(100, o.q + 1) end, true, nil, 26)
    self:button(rx + rw - 120, yy, T("IGUI_LWSV_StopSelling"), function(win) table.remove(win.draft, oi); win.pickFor = nil end, true, nil, 110)
    yy = yy + fh() + 18
    self:txt(T("IGUI_LWSV_Options"), rx + 10, yy, C.accent)
    yy = yy + fh() + 4
    for ai, a in ipairs(o.alts) do
        self:rect(rx + 8, yy, rw - 16, 6 + (#a + 1) * (fh() + 12), 0.5, C.bg)
        self:txt(T("IGUI_LWSV_OptionN", tostring(ai)), rx + 14, yy + 4, C.dim)
        local ey = yy + fh() + 8
        for ei, e in ipairs(a) do
            local label = (e.k == "i" and V.typeName(e.t)) or V.currencyName()
            self:txt(fit(label, rw - 200), rx + 20, ey + 4, C.text)
            self:txt("x" .. tostring(e.n), rx + rw - 150, ey + 4, C.gold)
            local step = (e.k == "i") and 1 or 5
            self:button(rx + rw - 110, ey, "-", function() e.n = math.max(1, e.n - step) end, true, nil, 24)
            self:button(rx + rw - 84, ey, "+", function() e.n = math.min(1000, e.n + step) end, true, nil, 24)
            self:button(rx + rw - 54, ey, "x", function() table.remove(a, ei) end, true, nil, 24)
            ey = ey + fh() + 12
        end
        -- add to this option
        local bx = rx + 20
        if #a < 5 then
            bx = bx + self:button(bx, ey, T("IGUI_LWSV_AddItem"), function(win) win.pickFor = { oi = oi, ai = ai } end, true, T("IGUI_LWSV_AddItemTip")) + 6
            if V.Currency then bx = bx + self:button(bx, ey, T("IGUI_LWSV_AddCurrency", V.currencyName()), function() a[#a + 1] = { k = "c", n = 10 } end, true) + 6 end
        end
        self:button(rx + rw - 120, ey, T("IGUI_LWSV_RemoveOption"), function() table.remove(o.alts, ai) end, #o.alts > 1, nil, 110)
        yy = ey + fh() + 18
    end
    if #o.alts < 5 then
        self:button(rx + 10, yy, T("IGUI_LWSV_AddOption"), function() o.alts[#o.alts + 1] = {} end, true, T("IGUI_LWSV_AddOptionTip"))
        yy = yy + fh() + 16
    end
    -- the picker (1.7.0): ANY item of the game, searched by its Thai or
    -- English name or its id; with nothing typed, what the owner carries
    if self.pickFor and self.pickFor.oi == oi then
        self:txt(T("IGUI_LWSV_PickHead"), rx + 10, yy, C.accent)
        yy = yy + fh() + 4
        local q = self:pickBox(rx + 10, yy, rw - 20, fh() + 8)
        yy = yy + fh() + 14
        local list = WIN.searchItems(q, self.carriedN)
        local rowH = 30
        local bottom = y + h - 6
        if self:over(rx, yy, rw, bottom - yy) then self.wheelKey = "pick" end
        local sy = yy - self:scrollOf("pick")
        self:setStencilRect(rx + 2, yy, rw - 4, bottom - yy)
        for _, it in ipairs(list) do
            if sy + rowH > yy and sy < bottom then
                local over = self:over(rx + 8, sy, rw - 16, rowH - 2)
                self:rect(rx + 8, sy, rw - 16, rowH - 2, over and 0.9 or 0.5, over and { 0.30, 0.22, 0.10 } or C.bg)
                local tex = typeTex(it.t)
                if tex then self:drawTextureScaled(tex, rx + 10, sy + 2, rowH - 6, rowH - 6, 1, 1, 1, 1) end
                local carried = self.carriedN and self.carriedN[it.t]
                self:txt(fit(it.name, rw - 230), rx + rowH + 12, sy + 2, C.text)
                self:txt(fit(it.t, rw - 230), rx + rowH + 12, sy + 2 + fh() - 2, C.dim)
                if carried then self:txt(T("IGUI_LWSV_Carried", tostring(carried)), rx + rw - 110, sy + 7, C.good) end
                if sy >= yy and sy + rowH <= bottom then
                    self:hit(rx + 8, sy, rw - 16, rowH - 2, function(win)
                        local a = o.alts[win.pickFor.ai]
                        if a and #a < 5 then a[#a + 1] = { k = "i", t = it.t, n = 1 } end
                        log("price item picked: %s", tostring(it.t))
                        win.pickFor = nil
                    end, it.name .. " (" .. it.t .. ")")
                end
            end
            sy = sy + rowH
        end
        self:clearStencilRect()
        if #list == 0 then self:txt(T(q == "" and "IGUI_LWSV_PickNone" or "IGUI_LWSV_PickNoMatch"), rx + 10, yy, C.dim) end
    end
end

-- the picker's text box (the window's one child widget), shown only while picking
function W:pickBox(x, y, w, h)
    local b = self.pickEntry
    if not b then
        b = ISTextEntryBox:new("", x, y, w, h)
        b.font = UIFont.Small
        b:initialise()
        b:instantiate()
        if b.setPlaceholderText then pcall(function() b:setPlaceholderText(T("IGUI_LWSV_PickSearch")) end) end
        b.backgroundColor = { r = 0.16, g = 0.13, b = 0.09, a = 1 }
        b.borderColor = { r = C.accent[1], g = C.accent[2], b = C.accent[3], a = 1 }
        local win = self
        b.onTextChange = function() win.scroll[win.tab .. ":pick"] = 0 end
        self:addChild(b)
        self.pickEntry = b
        log("price picker: search box made")
    end
    if b.x ~= x or b.y ~= y then b:setX(x); b:setY(y) end
    if b.width ~= w then b:setWidth(w) end
    if not b:getIsVisible() then b:setVisible(true) end
    self.pickShown = true
    local ok, txt = pcall(function() return b:getText() end)
    return ok and string.lower(tostring(txt or "")) or ""
end

-- every item of the game, once: { t = full type, name, keys = lower-case
-- words to match }. English: the type's own words ("WaterBottle" -> "water
-- bottle") and, when the game has one, the untranslated display name.
local ENGLISH_GETTERS = { "getDisplayNameOriginal", "getOriginalName", "getScriptDisplayName" }
function WIN.itemIndex()
    if WIN.index then return WIN.index end
    local out = {}
    local sm = getScriptManager and getScriptManager() or (ScriptManager and ScriptManager.instance)
    local all = sm and call(sm, "getAllItems")
    local n = all and all:size() or 0
    local engVia
    for i = 0, n - 1 do
        local sc = all:get(i)
        local ft = sc and (call(sc, "getFullName") or nil)
        local hidden = sc and (call(sc, "getObsolete") == true or call(sc, "isHidden") == true)
        if ft and not hidden then
            ft = tostring(ft)
            local name = tostring(call(sc, "getDisplayName") or ft)
            local short = ft:match("%.(.+)$") or ft
            local words = short:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2")
            local eng = ""
            for _, g in ipairs(ENGLISH_GETTERS) do
                if sc[g] then
                    local v = call(sc, g)
                    if v and tostring(v) ~= "" then eng = tostring(v); engVia = engVia or g; break end
                end
            end
            out[#out + 1] = { t = ft, name = name, keys = string.lower(name .. "|" .. ft .. "|" .. words .. "|" .. eng) }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    WIN.index = out
    log("price picker: %d items indexed (English names from %s)", #out, tostring(engVia or "the item ids"))
    return out
end
-- what matches q (lower case), carried first; nothing typed = carried only
WIN.MAX_RESULTS = 200
function WIN.searchItems(q, carriedN)
    q = tostring(q or "")
    WIN.searchCache = WIN.searchCache or {}
    local key = q .. "#" .. tostring(carriedN)
    if WIN.searchCache.key == key then return WIN.searchCache.list end
    local carried, rest = {}, {}
    local seen = 0
    for _, it in ipairs(WIN.itemIndex()) do
        local inBag = carriedN and carriedN[it.t]
        if q == "" then
            if inBag then carried[#carried + 1] = it end
        elseif string.find(it.keys, q, 1, true) then
            if inBag then carried[#carried + 1] = it else rest[#rest + 1] = it end
            seen = seen + 1
            if seen >= WIN.MAX_RESULTS then break end
        end
    end
    for _, it in ipairs(rest) do carried[#carried + 1] = it end
    WIN.searchCache = { key = key, list = carried }
    return carried
end

-- ------------------------------------------------------------------ answers from the server
function V.onClient(command, args)
    if command == "vMsg" then
        local key = tostring(args.key or "")
        local text = LWS.T(key, tostring(args.a1 or ""), tostring(args.a2 or ""))
        local p = getPlayer and getPlayer()
        local bad = key:find("_Why_", 1, true) ~= nil
        if p and HaloTextHelper then
            local fn = bad and (HaloTextHelper.addBadText or HaloTextHelper.addText) or (HaloTextHelper.addGoodText or HaloTextHelper.addText)
            if fn then pcall(fn, p, text) end
        end
        if WIN.instance then WIN.instance.note = { text = text, at = getTimestampMs and getTimestampMs() or 0, bad = bad } end
        return true
    elseif command == "vShop" then
        V.gen = (V.gen or 0) + 1
        return true
    end
    return false
end

-- ------------------------------------------------------------------ right-clicks
local function machineIn(worldObjects)
    for _, o in ipairs(worldObjects or {}) do
        if V.machineContainer(o) then return o end
        local sq = call(o, "getSquare")
        local objs = sq and call(sq, "getObjects")
        if objs then
            for i = 0, objs:size() - 1 do
                local x = objs:get(i)
                if V.machineContainer(x) then return x end
            end
        end
    end
    return nil
end
local function squareOf(worldObjects)
    for _, o in ipairs(worldObjects or {}) do
        local sq = call(o, "getSquare")
        if sq then return sq end
    end
    return nil
end
local function myCount(u)
    local st = ModData and ModData.exists and ModData.exists("LWS_Vending") and ModData.get("LWS_Vending")
    local mine = st and st.players and st.players[u]
    return type(mine) == "table" and #mine or (mine and 1 or 0)
end
local function sayLocal(p, key, bad)
    local text = LWS.T(key)
    if p and HaloTextHelper then
        local fn = bad and (HaloTextHelper.addBadText or HaloTextHelper.addText) or (HaloTextHelper.addGoodText or HaloTextHelper.addText)
        if fn then pcall(fn, p, text) end
    end
end
-- 1.7.0 (owner): ONE entry "Vending machine" with everything under it
local function worldMenu(playerNum, context, worldObjects, test)
    if test then return end
    local p = getSpecificPlayer(playerNum)
    if not p then return end
    local m = machineIn(worldObjects)
    -- remembered for the HARMONIE debug menu's vending tools (filled by the
    -- same right-click; read when one of them is clicked)
    WIN.menuMachine = m and V.machineKey(m) or nil
    if not V.on("VendingEnabled") then return end
    local u = V.userOf(p)
    local rows = {}
    if m then
        local key = WIN.menuMachine
        local sh = V.shopOf(m)
        if not key or key.i == nil or not (sh and sh.owner) then return end
        local label = sh.owner == u and LWS.T("ContextMenu_LWSV_MyShop") or LWS.T("ContextMenu_LWSV_Shop", tostring(sh.owner))
        rows[#rows + 1] = { label = label, fn = function() WIN.open(p, key) end }
        if sh.owner == u then
            rows[#rows + 1] = { label = LWS.T("ContextMenu_LWSV_Remove"), fn = function()
                log("take away the machine at %s,%s,%s", tostring(key.x), tostring(key.y), tostring(key.z))
                LWS.toServer(p, "vRemove", key)
            end }
        end
    else
        -- the ground: place my machine (the server checks the count again)
        local sq = squareOf(worldObjects)
        if not sq then return end
        local max = math.floor(V.svNum("VendingPerPlayer", 0, 20))
        rows[#rows + 1] = { label = LWS.T("ContextMenu_LWSV_Place"), fn = function()
            log("place my vending machine at %s,%s,%s", tostring(sq:getX()), tostring(sq:getY()), tostring(sq:getZ()))
            LWS.toServer(p, "vPlace", { x = sq:getX(), y = sq:getY(), z = sq:getZ() })
        end, off = max > 0 and myCount(u) >= max and not LWS.isAdmin(p) and LWS.T("IGUI_LWSV_Why_haveOne") or nil }
    end
    local parent = context:addOption(LWS.T("ContextMenu_LWSV_Menu"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    for _, r in ipairs(rows) do
        local opt = sub:addOption(r.label, nil, r.fn)
        if r.off then
            opt.notAvailable = true
            local tip = ISToolTip and ISToolTip:new()
            if tip then tip:initialise(); tip.description = r.off; opt.toolTip = tip end
        end
    end
end
if Events and Events.OnFillWorldObjectContextMenu then
    Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(worldMenu, "LWS"))
end

-- admin tools in the HARMONIE debug menu (1.7.0, owner): they act on the
-- machine under the same right-click (WIN.menuMachine)
local function debugMenu(add, player, target)
    if target or not LWS.isAdmin(player) then return end
    add(LWS.T("IGUI_LWSV_Debug_Look"), function(p)
        local key = WIN.menuMachine
        if not key then sayLocal(p, "IGUI_LWSV_Debug_NoMachine", true); log("debug look: no vending machine under the click"); return end
        log("debug: placed machines look like the one at %s,%s,%s", tostring(key.x), tostring(key.y), tostring(key.z))
        LWS.toServer(p, "vLook", key)
    end)
    add(LWS.T("IGUI_LWSV_Debug_Remove"), function(p)
        local key = WIN.menuMachine
        if not key then sayLocal(p, "IGUI_LWSV_Debug_NoMachine", true); log("debug remove: no vending machine under the click"); return end
        log("debug: take away the machine at %s,%s,%s", tostring(key.x), tostring(key.y), tostring(key.z))
        LWS.toServer(p, "vRemove", key)
    end)
end
WIN.debugMenu = debugMenu
local function registerDebug()
    if HARMONIE_RegisterDebug then HARMONIE_RegisterDebug("LWSV", debugMenu) end
end
registerDebug()
if Events and Events.OnGameStart then Events.OnGameStart.Add(registerDebug) end

-- the owner's name when the mouse points at a player machine (1.7.0,
-- owner: "a name when pointing at a machine, mine and others'"). The square
-- under the mouse and the two in front of it (a machine is drawn tall) are
-- looked at every 150 ms; the text is drawn every frame.
local hover = { at = 0, text = nil }
WIN.hover = hover
function WIN.hoverText(p)
    if not (p and V.on("VendingEnabled") and ISCoordConversion and getMouseXScaled) then return nil end
    local z = math.floor(call(p, "getZ") or 0)
    local wx, wy = ISCoordConversion.ToWorld(getMouseXScaled(), getMouseYScaled(), z)
    if not wx then return nil end
    wx, wy = math.floor(wx), math.floor(wy)
    local cell = getCell and getCell()
    if not cell then return nil end
    local me = V.userOf(p)
    for d = 0, 2 do
        local sq = call(cell, "getGridSquare", wx + d, wy + d, z)
        local objs = sq and call(sq, "getObjects")
        if objs then
            for i = 0, objs:size() - 1 do
                local o = objs:get(i)
                local sh = V.machineContainer(o) and V.shopOf(o)
                if sh and sh.owner then
                    if sh.owner == me then return LWS.T("ContextMenu_LWSV_MyShop") end
                    return LWS.T("IGUI_LWSV_ShopOf", tostring(sh.owner))
                end
            end
        end
    end
    return nil
end
local function onHoverDraw()
    local now = getTimestampMs and getTimestampMs() or 0
    if now >= hover.at then
        hover.at = now + 150
        local p = getSpecificPlayer and getSpecificPlayer(0)
        local ok, t = pcall(WIN.hoverText, p)
        if not ok then LWS.logOnce("vhover", "Vending", "hover name failed: %s", tostring(t)); t = nil end
        if t ~= hover.text and t then LWS.logOnce("vhoverOn", "Vending", "pointing at a player machine shows its name (%s)", tostring(t)) end
        hover.text = t
    end
    if hover.text and getMouseX then
        local tm = getTextManager()
        local x, y = getMouseX(), getMouseY() - 28
        pcall(function()
            tm:DrawStringCentre(UIFont.Small, x + 1, y + 1, hover.text, 0, 0, 0, 0.9)
            tm:DrawStringCentre(UIFont.Small, x, y, hover.text, 1.0, 0.85, 0.40, 1)
        end)
    end
end
WIN.onHoverDraw = onHoverDraw
if Events and Events.OnPostUIDraw then Events.OnPostUIDraw.Add(onHoverDraw) end

-- the loot window: a player machine's button says whose it is (owner
-- 2026-12-18: "other people's machines must show the owner's name"). The
-- game titles it from IGUI_ContainerTitle_<type> ("Vending Machine"); we
-- only change the text of OUR machines' buttons -- display only.
local function shopTitle(container)
    if not (container and V.on("VendingEnabled")) then return nil end
    local obj = V.call(container, "getParent")
    local sh = obj and V.shopOf(obj)
    if not (sh and sh.owner) then return nil end
    local p = getSpecificPlayer and getSpecificPlayer(0)
    if p and sh.owner == V.userOf(p) then return LWS.T("ContextMenu_LWSV_MyShop"), sh.owner end
    return LWS.T("IGUI_LWSV_ShopOf", tostring(sh.owner)), sh.owner
end
WIN.shopTitle = shopTitle
local function hookLootTitle()
    if not ISInventoryPage or not ISInventoryPage.addContainerButton or ISInventoryPage.lwsvTitleHooked then return end
    ISInventoryPage.lwsvTitleHooked = true
    local orig = ISInventoryPage.addContainerButton
    ISInventoryPage.addContainerButton = function(self, container, texture, name, tooltip, ...)
        local ok, title, owner = pcall(shopTitle, container)
        if ok and title then
            name, tooltip = title, title
            LWS.logOnce("vtitle" .. tostring(owner), "Vending", "loot window shows %s's machine by its owner's name", tostring(owner))
        elseif not ok then
            LWS.logOnce("vtitleErr", "Vending", "loot window title failed: %s", tostring(title))
        end
        return orig(self, container, texture, name, tooltip, ...)
    end
    log("loot window: player machines are titled with their owner's name")
end
hookLootTitle()
if Events and Events.OnGameStart then Events.OnGameStart.Add(hookLootTitle) end

return WIN
