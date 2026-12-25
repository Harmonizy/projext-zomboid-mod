--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: spear fishing (client)
--
-- The fish swims to and fro; strike (click the water or Space) while it is
-- in the light. The server chose the fish before and gives it after; closing
-- the window lets it go.
--   C.H.spear     a fish: { big, need, tries, size, kind, len, w, goes }
--   C.H.spearEnd  how it ended: { ok, t, len, w }
--============================================================================

require "HARMONIE_RNR/RNR_Bench"
local K = HARMONIE_RNR
local C, FX, BX, N = K.Client, K.FX, K.Box, K.Nature
local WIN = K.Window
local COL, T = WIN.COL, K.T
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M = WIN.S, WIN.M
K.Spear = K.Spear or {}
local SP = K.Spear
local V = BX.Class:derive("HARMONIE_RNR_Spear")
SP.Class = V
SP.MIN_MS, SP.MAX_MS, SP.REST = 1700, 60000, 350      -- the server wants 1.5 .. 90 seconds
SP.SPEED = { 1.55, 1.2, 1.0, 1.35 }                   -- small, medium, big, monster
SP.HALF = { 0.080, 0.090, 0.105, 0.075 }
local function LOG(fmt, ...) K.log("Spear", fmt, ...) end
local WATER, DEEP = { 0.10, 0.27, 0.38 }, { 0.06, 0.17, 0.26 }

function SP.show(q)
    local o = SP.box
    if not o then
        o = V:new(560, fh(M) + fh(S) * 2 + 360, "")
        SP.box = o:show()
    end
    o.q, o.phase, o.hitN, o.used, o.at, o.pop, o.got, o.lastAt = q, "game", 0, 0, K.nowMs(), nil, nil, nil
    o.title = C.abilityName(q.big and "spearfisher.river_monster" or "spearfisher.spearfishing")
    o.accent = K.PROFS[K.ABILITY["spearfisher.spearfishing"].prof].rgb
    o.kind = q.big and 4 or math.max(1, math.min(3, math.floor(tonumber(q.size) or 1)))
    o.a, o.b = FX.rand(628) / 100, FX.rand(628) / 100
    o:newLight()
    LOG("a fish: size %d, %s hit(s) in %s", o.kind, tostring(q.need), tostring(q.tries))
    return o
end
function V:newLight() self.light, self.lightAt = 0.22 + FX.rand(57) / 100, K.nowMs() end
-- where the fish is, 0 .. 1, and which way it looks
function V:fishAt(ms)
    local t = ((ms or K.nowMs()) - self.at) / 1000 * SP.SPEED[self.kind]
    local f = function(u) return 0.5 + 0.30 * math.sin(u + self.a) + 0.15 * math.sin(2.3 * u + self.b) end
    return f(t), f(t + 0.02) > f(t), 0.5 + 0.22 * math.sin(1.7 * t + self.b)
end
function V:strike()
    if self.phase ~= "game" or K.nowMs() - (self.lastAt or 0) < SP.REST then return end
    self.lastAt = K.nowMs()
    local x, _, y = self:fishAt()
    local ok = math.abs(x - self.light) <= SP.HALF[self.kind]
    self.used = self.used + 1
    if ok then self.hitN = self.hitN + 1 end
    self.pop = { ok = ok, at = self.lastAt, x = self.light, y = y }
    if self.hitN >= self.q.need or self.used >= self.q.tries or self.hitN + self.q.tries - self.used < self.q.need then self.phase = "send"
    elseif ok then self:newLight() end
end
function V:finish()
    if self.phase == "wait" or self.phase == "done" then return end
    self.phase, self.sentAt = "wait", K.nowMs()
    C.send("spearDone", { hits = self.hitN })
end
function V:letGo()
    if self.phase ~= "game" or self.q.big or (tonumber(self.q.goes) or 0) <= 0 then return end
    self.phase, self.sentAt = "wait", K.nowMs()
    C.send("spearNext", {})
end
function V:onClose()
    if SP.box == self then SP.box = nil end
    if self.phase == "game" or self.phase == "send" then self.hitN = 0; self:finish() end
end
function V:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE or (key == Keyboard.KEY_SPACE and self.phase == "game") end
function V:onKeyRelease(key)
    if key == Keyboard.KEY_SPACE and self.phase == "game" then self:strike(); return true end
    return BX.Class.onKeyRelease(self, key)
end
-- the strike counts at the press, not when the button is let go
function V:onMouseDown(x, y)
    local w = self.tank
    if w and self.phase == "game" and x >= w[1] and x < w[1] + w[3] and y >= w[2] and y < w[2] + w[4] then self:bringToTop(); self:strike(); return true end
    return BX.Class.onMouseDown(self, x, y)
end
C.H.spear = function(args) if tonumber(args.need) and tonumber(args.tries) then SP.show(args) end end
C.H.spearEnd = function(args)
    local o = SP.box
    if not o then return end
    if not args.t then o.phase = "done"; return o:close() end
    o.phase, o.got, o.doneAt = "done", args, K.nowMs()
end

local FISH = { "fish", "fish2", "fish3", "bigfish" }
function V:body(x, y, w, h)
    local q, now = self.q, K.nowMs()
    if self.phase == "send" and now - self.at >= SP.MIN_MS then self:finish() end
    if self.phase == "game" and now - self.at > SP.MAX_MS then self:finish() end
    if self.phase == "wait" and now - self.sentAt > 6000 then C.tell(T("IGUI_RNR_Hb_NoAnswer"), true); self.phase = "done"; return self:close() end
    if self.phase == "done" then
        if not self.got then return end
        return self:drawEnd(x, y, w, h)
    end
    local bh = fh(S) + 14
    -- above: hits still needed, strikes left
    local d = 26
    for i = 1, q.need do self:icon("spear", x + (i - 1) * (d + 4), y, d, i <= self.hitN and 1 or 0.25) end
    self:hit(x, y, q.need * (d + 4), d, nil, T("IGUI_RNR_Sg_need", tostring(self.hitN), tostring(q.need)), true)
    for i = 1, q.tries do
        local on = i <= q.tries - self.used
        self:rect(x + w - i * 14, y + 6, 10, 14, 1, on and COL.gold or COL.gap)
    end
    self:hit(x + w - q.tries * 14, y, q.tries * 14, d, nil, T("IGUI_RNR_Sg_tries", tostring(q.tries - self.used)), true)
    -- the water
    local ty, th = y + d + 10, h - d - 20 - bh
    self.tank = { x, ty, w, th }
    self:rect(x, ty, w, th, 1, DEEP)
    for i = 0, 7 do self:rect(x, ty + i * th / 8, w, th / 16, 0.5 - i * 0.05, WATER) end
    for i = 1, 7 do
        local wx = (i * 97 + now / 40) % (w - 30)
        self:rect(x + wx, ty + 12 + (i * 53) % (th - 30), 22, 2, 0.22, COL.white)
    end
    local half = SP.HALF[self.kind] * w
    local lx = x + self.light * w
    local fx, right, fy = self:fishAt(now)
    local inside = math.abs(fx - self.light) <= SP.HALF[self.kind]
    self:rect(lx - half, ty, half * 2, th, inside and 0.42 or 0.24, inside and COL.good or COL.gold)
    self:rect(lx - half, ty, 2, th, 0.9, inside and COL.good or COL.gold)
    self:rect(lx + half - 2, ty, 2, th, 0.9, inside and COL.good or COL.gold)
    local s = ({ 48, 60, 74, 96 })[self.kind]
    local cx, cy = x + fx * w, ty + fy * (th - s) + s / 2
    -- the shadow under it, then the fish; it looks where it swims
    self:rect(cx - s * 0.35, ty + th - 12, s * 0.7, 4, 0.35, COL.dark)
    self:icon(FISH[self.kind], cx - s / 2, cy - s / 2, s)
    self:icon(right and "to_E" or "to_W", cx + (right and s * 0.5 or -s * 0.5 - 14), cy - 7, 14, 0.7)
    local pop = self.pop
    if pop and now - pop.at < 450 then
        local px, py = x + pop.x * w, ty + pop.y * (th - 60)
        self:icon("spear", px - 24, py - (450 - (now - pop.at)) / 20, 48)
        self:icon(pop.ok and "yes" or "no", px + 14, py - 8, 26)
    end
    if now - self.at < 4000 and self.used == 0 then self:txtC(fit(T("IGUI_RNR_Sg_how"), w - 20), x + w / 2, ty + 8, COL.white) end
    self:frame(x, ty, w, th, 1, inside and COL.good or COL.line)
    -- below: what it is, and letting it go
    local by = y + h - bh
    local goes = tonumber(q.goes) or 0
    local bw = goes > 0 and math.floor(w * 0.42) or 0
    if q.kind then self:chip(x, by + 2, FISH[self.kind], fit(BX.itemName(q.kind) .. (q.w and "  " .. string.format("%.1f", q.w) .. " kg" or ""), w - bw - 50), { tip = BX.itemName(q.kind) .. (q.len and "|" .. string.format("%.0f", q.len) .. " cm" or "") })
    else self:chip(x, by + 2, FISH[self.kind], "?", { tip = T("IGUI_RNR_Sg_unknown") }) end
    if goes > 0 then self:button(x + w - bw, by, T("IGUI_RNR_Sg_letGo", tostring(goes)), self.phase == "game" and function() self:letGo() end or nil, { w = bw, h = bh, icon = "ic_water", tip = T("IGUI_RNR_Sg_letGoTip") }) end
end
function V:drawEnd(x, y, w, h)
    local g, now = self.got, K.nowMs()
    local s = 128
    self.tank = nil
    self:rect(x, y, w, h, 1, DEEP)
    self:frame(x, y, w, h, 1, g.ok and COL.good or COL.bad)
    local tex = WIN.itemTex(g.t)
    if tex then self:drawTextureScaled(tex, x + (w - s) / 2, y + 26, s, s, g.ok and 1 or 0.3, 1, 1, 1) else self:icon(FISH[self.kind], x + (w - s) / 2, y + 26, s, g.ok and 1 or 0.3) end
    self:icon(g.ok and "yes" or "no", x + w / 2 + 44, y + 110, 44)
    self:txtC(fit(BX.itemName(g.t), w - 20, M), x + w / 2, y + 34 + s, g.ok and COL.gold or COL.dim, M)
    if g.w then
        local s2 = string.format("%.1f", g.w) .. " kg" .. (g.len and "   " .. string.format("%.0f", g.len) .. " cm" or "")
        self:txtC(s2, x + w / 2, y + 40 + s + fh(M), COL.text)
    end
    if now - self.doneAt > 4000 then self:close() end
end

return SP
