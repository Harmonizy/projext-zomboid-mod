--============================================================================
-- HARMONIE - Life With Style 1.6.0: player vending machines -- the window and
-- the right-clicks (client). Shared rules / server: LWS_Vending.lua.
--   right-click the ground: "Place my vending machine here" (1 per player,
--   sandbox VendingPerPlayer); right-click a placed machine: its shop window
--   (owner: price editor; others: the offers and every way to pay), "Take
--   the vending machine away" (owner / admin, empty machines only); admins on
--   any vending machine: "Placed machines look like this one".
--============================================================================

require "ISUI/ISPanel"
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
    self.tip = nil
    self:rect(0, 0, self.width, self.height, 0.97, C.bg)
    self:frame(0, 0, self.width, self.height, 1, C.line)
    self:rect(1, 1, self.width - 2, HEAD, 0.95, { 0.16, 0.12, 0.06 })
    self:txt(T("IGUI_LWSV_Title"), 12, 6, C.accent, UIFont.Medium)
    if V.pointsOn() then
        local ptxt = T("IGUI_LWSV_MyPoints", tostring(V.myPoints()))
        self:txt(ptxt, self.width - 150 - tw(ptxt), 8, C.gold)
    end
    self:button(self.width - 130, 3, T("IGUI_LWSV_Refresh"), function(win) win:lookAgain("Refresh") end, true, T("IGUI_LWSV_RefreshTip"), 90)
    self:button(self.width - 30, 4, "X", function() WIN.close() end, true, nil, 24)
end

function W:render()
    if V.gen ~= self.lookGen then self:lookAgain("changed") end
    local x, y, w, h = 10, HEAD + 8, self.width - 20, self.height - HEAD - 18
    local ok, err = pcall(function() self:renderShop(x, y, w, h) end)
    if not ok then LWS.logOnce("vdraw", "Vending", "window draw error: %s", tostring(err)) end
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
            for _, e in ipairs(a) do opt[#opt + 1] = { k = e.k, t = e.t, n = e.n } end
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
        elseif e.k == "p" then parts[#parts + 1] = T("IGUI_LWSV_PricePoints", tostring(e.n))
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
            local label = (e.k == "i" and V.typeName(e.t)) or (e.k == "p" and T("IGUI_LWSV_SurvivalPoints")) or V.currencyName()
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
            if V.pointsOn() then bx = bx + self:button(bx, ey, T("IGUI_LWSV_AddPoints"), function() a[#a + 1] = { k = "p", n = 5 } end, true) + 6 end
            if V.Currency then bx = bx + self:button(bx, ey, T("IGUI_LWSV_AddCurrency", V.currencyName()), function() a[#a + 1] = { k = "c", n = 10 } end, true) + 6 end
        end
        self:button(rx + rw - 120, ey, T("IGUI_LWSV_RemoveOption"), function() table.remove(o.alts, ai) end, #o.alts > 1, nil, 110)
        yy = ey + fh() + 18
    end
    if #o.alts < 5 then
        self:button(rx + 10, yy, T("IGUI_LWSV_AddOption"), function() o.alts[#o.alts + 1] = {} end, true, T("IGUI_LWSV_AddOptionTip"))
        yy = yy + fh() + 16
    end
    -- the picker: what the owner carries
    if self.pickFor and self.pickFor.oi == oi then
        self:txt(T("IGUI_LWSV_PickHead"), rx + 10, yy, C.accent)
        yy = yy + fh() + 4
        local types2 = {}
        for t in pairs(self.carriedN or {}) do types2[#types2 + 1] = t end
        table.sort(types2, function(a2, b2) return V.typeName(a2) < V.typeName(b2) end)
        local cell = 36
        local cols = math.max(1, math.floor((rw - 20) / (cell + 4)))
        local maxRows = math.max(1, math.floor((y + h - yy - 6) / (cell + 4)))
        for i, t in ipairs(types2) do
            if math.floor((i - 1) / cols) < maxRows then
                local cxx = rx + 10 + ((i - 1) % cols) * (cell + 4)
                local cyy = yy + math.floor((i - 1) / cols) * (cell + 4)
                self:rect(cxx, cyy, cell, cell, 0.8, C.bg)
                local tex = typeTex(t)
                if tex then self:drawTextureScaled(tex, cxx + 3, cyy + 3, cell - 6, cell - 6, 1, 1, 1, 1) end
                self:frame(cxx, cyy, cell, cell, 0.5, C.line)
                self:hit(cxx, cyy, cell, cell, function(win)
                    local a = o.alts[win.pickFor.ai]
                    if a and #a < 5 then a[#a + 1] = { k = "i", t = t, n = 1 } end
                    win.pickFor = nil
                end, V.typeName(t))
            end
        end
        if #types2 == 0 then self:txt(T("IGUI_LWSV_PickNone"), rx + 10, yy, C.dim) end
    end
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
local function worldMenu(playerNum, context, worldObjects, test)
    if test or not V.on("VendingEnabled") then return end
    local p = getSpecificPlayer(playerNum)
    if not p then return end
    local m = machineIn(worldObjects)
    local u = V.userOf(p)
    if m then
        local key = V.machineKey(m)
        if not key or key.i == nil then return end
        local sh = V.shopOf(m)
        if sh and sh.owner then
            local label = sh.owner == u and LWS.T("ContextMenu_LWSV_MyShop") or LWS.T("ContextMenu_LWSV_Shop", tostring(sh.owner))
            context:addOption(label, nil, function() WIN.open(p, key) end)
            if sh.owner == u or LWS.isAdmin(p) then
                context:addOption(LWS.T("ContextMenu_LWSV_Remove"), nil, function()
                    log("take away the machine at %s,%s,%s", tostring(key.x), tostring(key.y), tostring(key.z))
                    LWS.toServer(p, "vRemove", key)
                end)
            end
        end
        if LWS.isAdmin(p) then
            context:addOption(LWS.T("ContextMenu_LWSV_Look"), nil, function() LWS.toServer(p, "vLook", key) end)
        end
        return
    end
    -- the ground: place my machine (the server checks the count again)
    local sq = squareOf(worldObjects)
    if not sq then return end
    local max = math.floor(V.svNum("VendingPerPlayer", 0, 20))
    local opt = context:addOption(LWS.T("ContextMenu_LWSV_Place"), nil, function()
        log("place my vending machine at %s,%s,%s", tostring(sq:getX()), tostring(sq:getY()), tostring(sq:getZ()))
        LWS.toServer(p, "vPlace", { x = sq:getX(), y = sq:getY(), z = sq:getZ() })
    end)
    if max > 0 and myCount(u) >= max and not LWS.isAdmin(p) then
        opt.notAvailable = true
        local tip = ISToolTip and ISToolTip:new()
        if tip then tip:initialise(); tip.description = LWS.T("IGUI_LWSV_Why_haveOne"); opt.toolTip = tip end
    end
end
if Events and Events.OnFillWorldObjectContextMenu then
    Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(worldMenu, "LWS"))
end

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
