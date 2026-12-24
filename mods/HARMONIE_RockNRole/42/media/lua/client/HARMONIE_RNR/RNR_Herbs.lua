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
    local o = H:new(640, fh(M) + fh(S) * 17 + 200, T("IGUI_RNR_Hb_Title"))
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
    local lb = T("IGUI_RNR_Refresh")
    local rw = tw(lb) + 24
    self:button(x + w - rw, y, lb, function() self:read() end, { w = rw, tip = T("IGUI_RNR_Hb_RefreshTip") })
    self:txt(fit(T(self.max == 3 and "IGUI_RNR_Hb_Pick3" or "IGUI_RNR_Hb_Pick1"), w - rw - 12), x, y + 5, COL.text)
    y = y + fh(S) + 18
    -- six effects, two in a row
    local cw, ch = math.floor((w - 10) / 2), fh(S) * 3 + 16
    for i, q in ipairs(J.EFFECTS) do
        local cx, cy = x + ((i - 1) % 2) * (cw + 10), y + math.floor((i - 1) / 2) * (ch + 8)
        local sel, n = self.sel[q.id], self:count(q.id)
        local ok = n >= J.NEED
        self:rect(cx, cy, cw, ch, sel and 1 or (self:over(cx, cy, cw, ch) and 0.95 or 0.75), sel and COL.gap or COL.panel)
        self:frame(cx, cy, cw, ch, 1, sel and GREEN or COL.line)
        local ic = HB.icons[q.id]
        if ic then self:drawTextureScaled(ic, cx + 8, cy + (ch - 32) / 2, 32, 32, ok and 1 or 0.45, 1, 1, 1) end
        local tx = cx + 48
        local s = n .. " / " .. J.NEED
        self:txtR(s, cx + cw - 10, cy + 5, ok and COL.good or COL.bad)
        self:txt(fit(T("IGUI_RNR_Fx_" .. q.id), cw - 66 - tw(s)), tx, cy + 5, ok and COL.text or COL.dim)
        self:txt(fit(BX.itemName(q.herbs[1]), cw - 58), tx, cy + 6 + fh(S), ok and COL.gold or COL.sub)
        self:txt(fit(T("IGUI_RNR_Fx_" .. q.id .. "_t"), cw - 58), tx, cy + 7 + fh(S) * 2, COL.sub)
        local names = {}
        for k, t in ipairs(q.herbs) do names[k] = BX.itemName(t) end
        self:hit(cx, cy, cw, ch, function() self:toggle(q.id) end, T("IGUI_RNR_Fx_" .. q.id) .. "|" .. T("IGUI_RNR_Fx_" .. q.id .. "_t") .. "|" .. T("IGUI_RNR_Hb_Uses", tostring(J.NEED), table.concat(names, " / ")))
    end
    y = y + 3 * (ch + 8) + 4
    self:pic(self.mortar and "check" or "lock", x, y + 1, fh(S) - 2, fh(S) - 2, 1, self.mortar and COL.good or COL.bad)
    self:txt(T(self.mortar and "IGUI_RNR_Hb_Mortar" or "IGUI_RNR_Why_mortar"), x + fh(S) + 4, y, self.mortar and COL.good or COL.bad)
    y = y + fh(S) + 10
    if self.max == 3 then
        self:txt(T("IGUI_RNR_Hb_For"), x, y + 5, COL.dim)
        local bx = x + tw(T("IGUI_RNR_Hb_For")) + 12
        local list = { { nil, T("IGUI_RNR_Hb_Anyone") }, { K.nameOf(C.me()), T("IGUI_RNR_Slot_Me") } }
        for i = 1, math.min(4, #self.near) do list[#list + 1] = { self.near[i].name, self.near[i].name } end
        for _, q in ipairs(list) do
            local bw = math.min(150, tw(q[2]) + 20)
            if bx + bw > x + w then break end
            self:button(bx, y, q[2], function() self.who = q[1] end, { w = bw, gold = self.who == q[1], col = GREEN, tip = T("IGUI_RNR_Hb_ForTip") })
            bx = bx + bw + 6
        end
        y = y + fh(S) + 18
        local ln = T("IGUI_RNR_Hb_Rename")
        local bw = tw(ln) + 24
        self:button(x + w - bw, y, ln, function() self:rename() end, { w = bw, tip = T("IGUI_RNR_Hb_RenameTip") })
        self:txt(fit(self.name or self:autoName(), w - bw - 14), x, y + 5, COL.gold)
    end
    local why = self:why()
    local bh = fh(S) + 16
    local by = self.height - bh - 12
    if why then self:txtC(fit(why, w), x + w / 2, by - fh(S) - 6, COL.bad) end
    self:button(x + w * 0.25, by, T("IGUI_RNR_Hb_Start"), not why and function() self:begin() end or nil, { w = w * 0.5, h = bh, gold = true, col = GREEN, off = why ~= nil, tip = why or T("IGUI_RNR_Hb_StartTip") })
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
