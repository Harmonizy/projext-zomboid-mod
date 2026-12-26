--============================================================================
-- HARMONIE - ROCK N ROLE 1.17.0: Master Edge, three strokes on the stone (client)
--
-- The light runs over the blade; press (click or Space) while it is in the
-- green part. Every good stroke: 10 hits more for the edge (150 up to 180).
-- Closing the window before the last stroke: nothing is used, no cooldown.
-- The server wants the time of the work and counts three strokes at most.
--============================================================================

require "HARMONIE_RNR/RNR_Act"
local K = HARMONIE_RNR
local C, FX, BX, AC = K.Client, K.FX, K.Box, K.Act
local WIN = K.Window
local COL, T = WIN.COL, K.T
local fh = WIN.fh
local S, M = WIN.S, WIN.M
K.Hone = K.Hone or {}
local HO = K.Hone
local V = BX.Class:derive("HARMONIE_RNR_Hone")
HO.Class = V
HO.STROKES, HO.HALF, HO.REST = 3, { 0.11, 0.085, 0.065 }, 450
HO.SPEED = { 1.9, 2.4, 2.9 }
local ID = "bladesmith.master_edge"
local function LOG(fmt, ...) K.log("Hone", fmt, ...) end

function AC.GAME.hone(slot, args, sec)
    if HO.box then return HO.box end
    local o = V:new(460, fh(M) + fh(S) * 3 + 190, C.abilityName(ID))
    o.accent = K.PROFS[K.ABILITY[ID].prof].rgb
    o.args, o.sec, o.at, o.n, o.good, o.marks, o.phase = args, sec, K.nowMs(), 0, 0, {}, "game"
    HO.box = o:show()
    o:spot()
    args.say = FX.poses(C.me())
    C.send("cast", args)
    LOG("three strokes on the stone")
    return o
end
AC.gameNo = function(ab)
    if ab == ID and HO.box then HO.box.phase = "over"; HO.box:close() end
end
function V:spot() self.x0, self.a = 0.2 + FX.rand(61) / 100, FX.rand(628) / 100 end
function V:light(ms)
    local t = ((ms or K.nowMs()) - self.at) / 1000 * HO.SPEED[math.min(self.n + 1, HO.STROKES)]
    return 0.5 + 0.48 * math.sin(t + self.a)
end
function V:stroke()
    local now = K.nowMs()
    if self.phase ~= "game" or now - (self.lastAt or 0) < HO.REST then return end
    self.lastAt = now
    local ok = math.abs(self:light(now) - self.x0) <= HO.HALF[self.n + 1]
    self.n = self.n + 1
    self.marks[self.n] = ok
    if ok then self.good = self.good + 1 end
    AC.sound(ok and "RNR_Hone" or "RNR_Scrape")
    if self.n >= HO.STROKES then self.phase = "send" else self:spot() end
end
function V:onClose()
    if HO.box == self then HO.box = nil end
    if self.phase == "game" or self.phase == "send" then
        C.send("castStop", {})
        C.tell(T("IGUI_RNR_Msg_castStop"), true)
    end
end
function V:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_SPACE end
function V:onKeyRelease(key)
    if key == Keyboard.KEY_SPACE then self:stroke(); return true end
    return BX.Class.onKeyRelease(self, key)
end
-- the stroke counts at the press, not when the button is let go
function V:onMouseDown(x, y)
    local r = self.blade
    if r and self.phase == "game" and x >= r[1] and x < r[1] + r[3] and y >= r[2] and y < r[2] + r[4] then self:bringToTop(); self:stroke(); return true end
    return BX.Class.onMouseDown(self, x, y)
end
function V:body(x, y, w, h)
    local now = K.nowMs()
    -- moved away or the blade is gone from the hand
    if self.phase == "game" and (K.call(C.me(), "isPlayerMoving") == true or #K.Slots.lack(ID) > 0) then return self:close() end
    -- quick hands wait for the end of the work: the server counts the seconds
    if self.phase == "send" and now - self.at >= self.sec * 1000 + 100 then
        self.phase = "over"
        self.args.hits, self.args.say = self.good, FX.poses(C.me())
        C.send("use", self.args)
        return self:close()
    end
    for i = 1, HO.STROKES do
        local m = self.marks[i]
        self:icon(m == nil and "whet" or m and "yes" or "no", x + (i - 1) * 40, y, 34, m == nil and 0.35 or 1)
    end
    self:txtR(T("IGUI_RNR_Ho_uses", tostring(K.Sharpener.EDGE + K.Sharpener.STROKE * self.good)), x + w, y + 8, COL.gold)
    local by, bh = y + 50, 84
    self.blade = { x, by, w, bh }
    self:rect(x, by, w, bh, 1, COL.gap)
    local i = math.min(self.n + 1, HO.STROKES)
    local half, lx = HO.HALF[i] * w, x + self.x0 * w
    local at = self:light(now)
    local inside = math.abs(at - self.x0) <= HO.HALF[i]
    self:rect(math.max(x, lx - half), by, math.min(x + w, lx + half) - math.max(x, lx - half), bh, inside and 0.75 or 0.45, COL.good)
    self:icon("sword", x + w / 2 - 34, by + 8, 68, 0.35)
    if self.phase == "game" then self:rect(x + at * (w - 5), by - 4, 5, bh + 8, 1, COL.gold) end
    self:frame(x, by, w, bh, 1, inside and COL.good or COL.line)
    self:para(T("IGUI_RNR_Ho_how"), x, by + bh + 10, w, COL.dim, S, 3)
end

return HO
