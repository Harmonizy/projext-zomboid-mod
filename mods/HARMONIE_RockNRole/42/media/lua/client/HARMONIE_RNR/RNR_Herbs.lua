--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the herb table (client)
--
-- Herbal Formulation: one effect. Grandmaster of Herbs (ultimate, ready): up
-- to three, for one named person, with a name of its own. Pick -> grind (press when the pestle
-- is in the green, five times) -> the server takes the herbs and gives the
-- remedy. The list of herbs is read on opening, after a remedy and with the
-- Refresh button.
--============================================================================

require "HARMONIE_RNR/RNR_Look"
local K = HARMONIE_RNR
local C, FX, BX, J = K.Client, K.FX, K.Box, K.Healer
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M, L = WIN.S, WIN.M, WIN.L
K.Herbs = K.Herbs or {}
local HB = K.Herbs
local H = BX.Class:derive("HARMONIE_RNR_Herbs")
HB.Class = H
HB.HITS, HB.SWEEP = 5, 1500            -- presses, ms for one way
local function LOG(fmt, ...) K.log("Herbs", fmt, ...) end
local GREEN = { 0.36, 0.68, 0.99 }

function HB.open()
    if HB.box then HB.box:close() end
    local p = C.me()
    if not p or not C.st then return end
    if J.maxEffects(p) == 0 then return C.tell(T("IGUI_RNR_Why_notOpen"), true) end
    local o = H:new(600, fh(M) + fh(S) * 4 + 414, T("IGUI_RNR_Hb_Title"))
    o.accent, o.phase, o.sel = GREEN, "pick", {}
    HB.box = o:show()
    o:read()
    LOG("herb table opened")
end
function H:onClose() if HB.box == self then HB.box = nil end end
function H:read()
    local p = C.me()
    self.have, self.mortar = J.carried(p)
    self.max = J.maxEffects(p)
    self.near = self.max == 3 and K.Slots.near(12) or {}
    HB.icons = HB.icons or {}
    for _, x in ipairs(J.EFFECTS) do
        if HB.icons[x.id] == nil then
            local ok, it = pcall(instanceItem, x.herbs[1])
            HB.icons[x.id] = ok and it and (call(it, "getTex") or call(it, "getTexture")) or false
        end
    end
end
function H:count(id) return #(self.have[id] or {}) end
function H:chosen()
    local out = {}
    for _, x in ipairs(J.EFFECTS) do if self.sel[x.id] then out[#out + 1] = x.id end end
    return out
end
function H:toggle(id)
    if self.sel[id] then self.sel[id] = nil; return end
    if #self:chosen() >= self.max then
        if self.max > 1 then return C.tell(T("IGUI_RNR_Hb_Max", tostring(self.max)), true) end
        self.sel = {}
    end
    self.sel[id] = true
end
-- why it cannot start, or nil
function H:why()
    local list = self:chosen()
    if #list == 0 then return T("IGUI_RNR_Why_herbPick") end
    if not self.mortar then return T("IGUI_RNR_Why_mortar") end
    for _, id in ipairs(list) do if self:count(id) < J.NEED then return T("IGUI_RNR_Why_herbs") end end
    return nil
end
function H:autoName()
    local names = {}
    for _, id in ipairs(self:chosen()) do names[#names + 1] = T("IGUI_RNR_Fx_" .. id) end
    return T("IGUI_RNR_Hb_Name", table.concat(names, " + "))
end

-- ------------------------------------------------------------------ the small game
function H:begin()
    self.phase, self.n, self.sum, self.pops = "game", 0, 0, {}
    self:newSweep()
    C.send("herbBegin", {})
end
function H:newSweep()
    self.at0 = K.nowMs()
    self.zone = 0.48 + FX.rand(38) / 100
    self.half = 0.125 - 0.012 * self.n
end
-- there and back: 0 .. 1 .. 0
function H:marker()
    local t = (K.nowMs() - self.at0) / HB.SWEEP
    return t <= 1 and t or math.max(0, 2 - t), t
end
function H:strike(missed)
    if self.phase ~= "game" then return end
    local d = math.abs(self:marker() - self.zone)
    local v = 0
    if not missed and d <= self.half then v = 1 - 0.6 * math.max(0, d - 0.02) / self.half end
    self.sum, self.n = self.sum + v, self.n + 1
    self.pop = { v = v, at = K.nowMs() }
    self.pops[self.n] = v
    if self.n < HB.HITS then return self:newSweep() end
    self.phase, self.score, self.sentAt = "wait", self.sum / HB.HITS, K.nowMs()
    local args = { fx = self:chosen(), score = self.score }
    -- one plain effect does not spend the ultimate
    if self.max == 3 and (#args.fx > 1 or self.who or self.name) then args.who, args.name = self.who, self.name or self:autoName() end
    C.send("herbMake", args)
end
C.H.herbMade = function(args)
    local o = HB.box
    if not o then return end
    o:read()
    if args.ok then o.phase, o.word, o.made = "done", tostring(args.word), args.fx or {} else o.phase = "pick" end
end
C.H.herbs = function() HB.open() end
function H:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE or (key == Keyboard.KEY_SPACE and self.phase == "game") end
function H:onKeyRelease(key)
    if key == Keyboard.KEY_SPACE and self.phase == "game" then self:strike(); return true end
    return BX.Class.onKeyRelease(self, key)
end

-- ------------------------------------------------------------------ drawing
function H:drawGame(x, y, w, h)
    local mid = y + math.floor(h * 0.42)
    self:txtC(T("IGUI_RNR_Hb_Game"), x + w / 2, y + 10, COL.text, M)
    self:txtC(fit(T("IGUI_RNR_Hb_GameTip"), w), x + w / 2, y + 16 + fh(M), COL.dim)
    local bx, bw, bh = x + 30, w - 60, 34
    self:rect(bx, mid, bw, bh, 1, COL.dark)
    self:frame(bx, mid, bw, bh, 1, COL.line)
    if self.phase == "game" then
        local at, t = self:marker()
        if t >= 2 then self:strike(true); return end
        local zx = bx + (self.zone - self.half) * bw
        self:rect(zx, mid + 1, self.half * 2 * bw, bh - 2, 0.55, COL.good)
        self:rect(bx + self.zone * bw - 0.02 * bw, mid + 1, 0.04 * bw, bh - 2, 0.9, COL.good)
        self:rect(bx + at * bw - 2, mid - 6, 5, bh + 12, 1, COL.white)
        self:hit(x, y, w, h, function() self:strike() end, nil, true)
    else
        self:txtC(T("IGUI_RNR_Hb_Wait"), x + w / 2, mid + (bh - fh(S)) / 2, COL.dim)
        if K.nowMs() - self.sentAt > 6000 then self.phase = "pick"; C.tell(T("IGUI_RNR_Hb_NoAnswer"), true) end
    end
    for i = 1, HB.HITS do
        local v = self.pops[i]
        local c = v == nil and COL.gap or (v >= 0.85 and COL.gold or (v > 0 and COL.good or COL.bad))
        self:rect(x + w / 2 - HB.HITS * 15 + (i - 1) * 30, mid + bh + 22, 24, 10, 1, c)
    end
    if self.pop and K.nowMs() - self.pop.at < 600 then
        local v = self.pop.v
        self:txtC(T(v >= 0.85 and "IGUI_RNR_Hb_Perfect" or (v > 0 and "IGUI_RNR_Hb_Hit" or "IGUI_RNR_Hb_Miss")), x + w / 2, mid - 14 - fh(M), v >= 0.85 and COL.gold or (v > 0 and COL.good or COL.bad), M)
    end
end
function H:drawDone(x, y, w, h)
    local cy = y + 14
    self:txtC(T("IGUI_RNR_Hb_Done", T("IGUI_RNR_Hb_w_" .. self.word)), x + w / 2, cy, COL.gold, M)
    cy = cy + fh(M) + 14
    for _, id in ipairs(self.made) do
        self:txt(T("IGUI_RNR_Fx_" .. id), x + 30, cy, COL.good)
        cy = self:para(T("IGUI_RNR_Fx_" .. id .. "_t"), x + 30, cy + fh(S) + 1, w - 60, COL.dim, S, 2) + 8
    end
    self:para(T("IGUI_RNR_Hb_Drink"), x + 30, cy + 4, w - 60, COL.text, S, 3)
    local lb = T("IGUI_RNR_Hb_Again")
    local bw = tw(lb) + 40
    self:button(x + (w - bw) / 2, y + h - fh(S) - 14, lb, function() self.phase, self.sel = "pick", {}; self:read() end, { w = bw, h = fh(S) + 14, gold = true, col = GREEN })
end
function H:body(x, y, w, h)
    if self.phase == "game" or self.phase == "wait" then return self:drawGame(x, y, w, h) end
    if self.phase == "done" then return self:drawDone(x, y, w, h) end
    local bh = fh(S) + 16
    local list = self:chosen()
    -- the six effects
    local cols = 3
    local th = 104
    local zh = WIN.ZONE() + th * 2 + 6
    local ix, iy, iw = self:zone(x, y, w, zh, "leaf", T(self.max == 3 and "IGUI_RNR_Hb_Pick3" or "IGUI_RNR_Hb_Pick1"), { col = GREEN, right = #list .. " / " .. self.max })
    local cw = math.floor((iw - 12) / cols)
    for i, q in ipairs(J.EFFECTS) do
        local n = self:count(q.id)
        local ok = n >= J.NEED
        local names = {}
        for k, t in ipairs(q.herbs) do names[k] = BX.itemName(t) end
        self:tile(ix + ((i - 1) % cols) * (cw + 6), iy + math.floor((i - 1) / cols) * (th + 6), cw, th, "leaf", T("IGUI_RNR_Fx_" .. q.id), { tex = HB.icons[q.id] or nil, sub = n .. " / " .. J.NEED, sel = self.sel[q.id] == true, dim = not ok, badge = ok and (self.sel[q.id] and "yes" or nil) or "no", c = self.sel[q.id] and COL.gold or nil,
            fn = function() self:toggle(q.id) end, tip = T("IGUI_RNR_Fx_" .. q.id) .. "|" .. T("IGUI_RNR_Fx_" .. q.id .. "_t") .. "|" .. T("IGUI_RNR_Hb_Uses", tostring(J.NEED), table.concat(names, " / ")) })
    end
    y = y + zh + 8
    -- the tool, and for whom
    local mw = self.max == 3 and 96 or w
    zh = WIN.ZONE() + 46
    ix, iy, iw = self:zone(x, y, mw, zh, "pot", mw > 200 and T("IGUI_RNR_Z_needs") or "", { col = GREEN })
    self:tile(ix, iy, math.min(iw, 78), 46, "pot", "", { badge = self.mortar and "yes" or "no", tip = T(self.mortar and "IGUI_RNR_Hb_Mortar" or "IGUI_RNR_Why_mortar") })
    if self.max == 3 then
        ix, iy, iw = self:zone(x + mw + 8, y, w - mw - 8, zh, "person", T("IGUI_RNR_Hb_For"), { col = GREEN, tip = T("IGUI_RNR_Hb_ForTip") })
        local bx = ix
        local folk = { { nil, T("IGUI_RNR_Hb_Anyone"), "people" }, { K.nameOf(C.me()), T("IGUI_RNR_Slot_Me"), "person" } }
        for i = 1, math.min(4, #self.near) do folk[#folk + 1] = { self.near[i].name, self.near[i].name, "person" } end
        for _, q in ipairs(folk) do
            local s = fit(q[2], 110)
            if bx + tw(s) + 44 > ix + iw then break end
            bx = bx + self:chip(bx, iy + 8, q[3], s, { h = 30, sel = self.who == q[1], tip = q[2] .. "|" .. T("IGUI_RNR_Hb_ForTip"), fn = function() self.who = q[1] end }) + 6
        end
    end
    y = y + zh + 8
    if self.max == 3 and #list > 0 then
        self:chip(x, y, "book", fit(self.name or self:autoName(), w - 60), { h = 28, c = COL.gold, fn = function() self:rename() end, tip = T("IGUI_RNR_Hb_Rename") .. "|" .. T("IGUI_RNR_Hb_RenameTip") })
    end
    local why = self:why()
    local by = self.height - bh - 12
    if why then self:txtC(fit(why, w), x + w / 2, by - fh(S) - 6, COL.bad) end
    self:button(x, by, T("IGUI_RNR_Hb_Start"), not why and function() self:begin() end or nil, { w = w - bh - 10, h = bh, gold = true, col = GREEN, icon = "ic_pot", off = why ~= nil, tip = why or T("IGUI_RNR_Hb_StartTip") })
    self:button(x + w - bh - 4, by, "", function() self:read() end, { w = bh + 4, h = bh, icon = "refresh", tip = T("IGUI_RNR_Hb_RefreshTip") })
end
function H:rename()
    if not ISTextBox then return end
    local o = self
    local box = ISTextBox:new(0, 0, 320, 160, T("IGUI_RNR_Hb_RenameTip"), self.name or self:autoName(), nil, function(_, button)
        if button and button.internal == "OK" then
            local s = tostring(button.parent.entry:getText() or ""):gsub("[%c%%<>|]", "")
            if #s > 60 then s = s:sub(1, 60) end      -- letters: the game's strings count a Thai letter as one
            o.name = s ~= "" and s or nil
        end
    end, 0)
    box:initialise()
    box:addToUIManager()
    box:setX((getCore():getScreenWidth() - box.width) / 2)
    box:setY((getCore():getScreenHeight() - box.height) / 2)
    box:bringToTop()
end

return HB
