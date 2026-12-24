--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: Silent Takedown, the small timing game (client)
--
-- A light runs along a bar; click or press Space while it is in the green
-- part. The server picked the zombie and does the rest: a hit kills it, a
-- miss (too early, too late, ESC, no press) wakes it.
--============================================================================

require "HARMONIE_RNR/RNR_Hud"
local K = HARMONIE_RNR
local C, WIN, BX = K.Client, K.Window, K.Box
local COL, T = WIN.COL, K.T
local fh = WIN.fh
local S, M = WIN.S, WIN.M
K.Takedown = K.Takedown or {}
local TD = K.Takedown
TD.LAP = 1150          -- ms from one end to the other
local G = BX.Class:derive("HARMONIE_RNR_Takedown")
TD.Class = G

C.H.takedown = function(args)
    if TD.box then TD.box:close() end
    local o = G:new(380, fh(M) + fh(S) * 2 + 92, T("IGUI_RNR_A_assassin_silent_takedown"))
    o.wide = math.max(0.1, math.min(0.6, tonumber(args.wide) or 0.24))
    o.from = 0.30 + (ZombRand and ZombRand(100) or 50) / 100 * (0.92 - 0.30 - o.wide)
    o.start, o.ms = K.nowMs(), tonumber(args.ms) or 3500
    o.accent = COL.bad
    TD.box = o:show()
    local y, hud = math.floor(getCore():getScreenHeight() * 0.62), K.Hud and K.Hud.panel
    if hud and hud:getY() < y + o.height + 8 and hud:getY() + hud.height > y then      -- not over the lines on the screen
        y = hud:getY() - o.height - 8
        if y < 0 then y = hud:getY() + hud.height + 8 end
    end
    o:setY(y)
end
-- where the light is: 0 .. 1, there and back
function G:light()
    local t = (K.nowMs() - self.start) / TD.LAP
    local n = math.floor(t)
    return n % 2 == 0 and t - n or 1 - (t - n)
end
function G:press()
    if self.done then return end
    local v = self:light()
    self:finish(v >= self.from and v <= self.from + self.wide)
end
function G:finish(ok)
    if self.done then return end
    self.done = true
    C.send("takedown", { ok = ok == true })
    self:close()
end
function G:onClose()
    if TD.box == self then TD.box = nil end
    if not self.done then self.done = true; C.send("takedown", { ok = false }) end
end
function G:onKeyRelease(key)
    if key == Keyboard.KEY_SPACE then self:press(); return true end
    return BX.Class.onKeyRelease(self, key)
end
function G:isKeyConsumed(key) return key == Keyboard.KEY_SPACE or key == Keyboard.KEY_ESCAPE end
function G:body(x, y, w, h)
    if K.nowMs() - self.start > self.ms then return self:finish(false) end
    self:txt(T("IGUI_RNR_Td_help"), x, y, COL.text)
    self:txt(T("IGUI_RNR_Td_miss"), x, y + fh(S) + 2, COL.dim)
    local by = y + fh(S) * 2 + 16
    self:rect(x, by, w, 26, 1, COL.panel)
    self:rect(x + w * self.from, by, w * self.wide, 26, 1, { 0.20, 0.62, 0.34 })
    self:rect(x + w * (self.from + self.wide * 0.38), by, w * self.wide * 0.24, 26, 1, { 0.36, 0.86, 0.48 })
    self:rect(x + (w - 4) * self:light(), by - 4, 4, 34, 1, COL.text)
    self:rect(x, by + 38, w * math.max(0, 1 - (K.nowMs() - self.start) / self.ms), 3, 1, COL.bad)
    self:hit(x, y, w, h, function() self:press() end)
end

return TD
