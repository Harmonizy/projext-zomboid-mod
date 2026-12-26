--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.0: what the player sees (client)
--
-- Light at the edges of the screen, specks like on a film in bad air, a ring
-- round the feet that fills while a count runs, sparks when a mission is
-- done, black that opens after the loading screen. Pictures fx_* from
-- tools/art_twid.py. The panel is one dot big and draws beside itself: it
-- can never take a click. Strength: sandbox x the player's own.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_TWID/TWID_Client"
require "HARMONIE_TWID/TWID_Sound"
require "HARMONIE_TWID/TWID_Loading"
local K = HARMONIE_TWID
local C = K.Client
local P = ISPanel:derive("HARMONIE_TWID_FX")
K.FX = K.FX or {}
local FX = K.FX
FX.GREEN, FX.GOLD, FX.RED = { 0.52, 0.90, 0.46 }, { 1, 0.82, 0.34 }, { 1, 0.30, 0.22 }
FX.RAD = { { 0.80, 0.90, 0.30 }, { 1, 0.66, 0.22 }, { 1, 0.28, 0.18 } }
-- how strong the edge is at most: light, dense, severe
FX.EDGE = { 0.09, 0.19, 0.31 }
FX.SPECKS = { 5, 14, 30 }
FX.list = {}

local texs = {}
local function tex(n)
    if texs[n] == nil then texs[n] = getTexture("media/textures/HARMONIE_TWID/" .. n .. ".png") or false end
    return texs[n] or nil
end
-- the same "chance" for the same number: nothing to remember
local function dice(n) local v = math.sin(n * 12.9898 + 4.1) * 43758.5453; return v - math.floor(v) end

-- kind: "flash" (edge), "burst" (sparks from the player), "open" (black that goes away)
function FX.add(kind, ms, c, text)
    if #FX.list >= 6 then table.remove(FX.list, 1) end
    FX.list[#FX.list + 1] = { kind = kind, at = K.nowMs(), ms = ms, c = c, text = text }
end
function FX.message(key, text)
    if key == "IGUI_TWID_Msg_misdone" or key == "IGUI_TWID_Msg_misall" or key == "IGUI_TWID_Note_core" then FX.add("burst", 2600, FX.GOLD, text)
    elseif key == "IGUI_TWID_Msg_mispaid" then FX.add("burst", 1600, FX.GREEN)
    elseif key == "IGUI_TWID_Msg_burn" or key == "IGUI_TWID_Msg_burnbad" then FX.add("flash", 1100, FX.RED)
    elseif key == "IGUI_TWID_Note_over" or key == "IGUI_TWID_Msg_rad_100" or key == "IGUI_TWID_Msg_filterEmpty" then FX.add("flash", 1500, FX.RED) end
end
-- a step of the radiation has come: a short light in the colour of the level
function FX.rad(old, new)
    if not old or not new or (new.v or 0) <= (old.v or 0) or (new.lv or 0) < 1 then return end
    FX.add("flash", 900, FX.RAD[math.min(3, new.lv)])
    K.Sound.play("Dose", "rad")
end

function P:edge(c, a)
    local t = tex("fx_edge")
    if t and a > 0.005 then self:drawTextureScaled(t, 0, 0, self.sw, self.sh, math.min(1, a), c[1], c[2], c[3]) end
end
-- where the feet are, and how many dots one tile is
function P:feet(p)
    if not isoToScreenX then return nil end
    local x, y, z = p:getX(), p:getY(), p:getZ()
    local cx, cy = isoToScreenX(0, x, y, z), isoToScreenY(0, x, y, z)
    return cx, cy, math.abs(isoToScreenX(0, x + 1, y, z) - cx), math.abs(isoToScreenY(0, x + 1, y, z) - cy)
end
-- a ring of dots on the ground; part = how much of it is lit
function P:ring(cx, cy, dx, dy, r, part, c, a)
    local n = 44
    -- a circle on the ground is an ellipse on the screen
    local rx, ry = r * dx * 1.414, r * dy * 1.414
    for i = 0, n - 1 do
        local w = i / n * 6.28318 - 1.5708
        local on = i / n < part
        local s = on and 4 or 2
        self:drawRect(cx + math.cos(w) * rx - s / 2, cy + math.sin(w) * ry - s / 2, s, s, on and a or a * 0.35, c[1], c[2], c[3])
    end
end
-- sparks that rise inside the ring
function P:motes(cx, cy, dx, dy, r, n, now, c, a)
    for i = 1, n do
        local t = now / (1100 + dice(i) * 900) + dice(i + 50)
        local turn = math.floor(t)
        t = t - turn
        local w = dice(i * 7 + turn) * 6.28318
        local far = math.sqrt(dice(i * 13 + turn)) * r * 1.3
        self:drawRect(cx + math.cos(w) * far * dx, cy + math.sin(w) * far * dy - t * dx * 1.9, 3, 3 + 5 * (1 - t), a * (1 - t), c[1], c[2], c[3])
    end
end
function P:count(cx, cy, s, c, a)
    local f = UIFont.Large
    local w = getTextManager():MeasureStringX(f, s)
    self:drawText(s, cx - w / 2 + 2, cy + 2, 0, 0, 0, a * 0.8, f)
    self:drawText(s, cx - w / 2, cy, c[1], c[2], c[3], a, f)
end
function P:specks(lv, now, pow)
    local slot = math.floor(now / 90)
    for i = 1, FX.SPECKS[lv] do
        local k = slot * 31 + i
        local s = dice(k + 3) > 0.8 and 3 or 2
        self:drawRect(dice(k) * self.sw, dice(k + 1000) * self.sh, s, s, (0.12 + 0.12 * lv) * pow, 0.92, 1, 0.80)
    end
end
function P:draw()
    local pow = K.Sound.vol("screen")
    if pow <= 0 or K.Loading.instance then return end
    local now = K.nowMs()
    local p = C.me()
    if not p then return end
    self.sw, self.sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local open = K.Window and K.Window.instance
    local cx, cy, dx, dy = self:feet(p)
    if not open then
        -- bad air
        local q = C.rad
        local lv = q and not q.safe and not C.load and not C.homeAir() and math.min(3, q.lv) or 0
        local want = lv > 0 and FX.EDGE[lv] or 0
        local dt = math.min(0.2, (now - (self.at or now)) / 1000)
        self.e = (self.e or 0) + (want - (self.e or 0)) * math.min(1, dt * 1.6)
        if lv > 0 then self.ec = FX.RAD[lv] end
        if self.ec then self:edge(self.ec, self.e * (C.homeUntil and 0.35 or 1) * (0.86 + 0.14 * math.sin(now / 520)) * pow) end
        if lv > 0 then self:specks(lv, now, pow) end
        -- the counts
        if cx and C.homeUntil then
            local left = math.max(0, C.homeUntil - now)
            local part = 1 - left / math.max(1, C.homeMs or 10000)
            local beam = tex("fx_beam")
            if beam then self:drawTextureScaled(beam, cx - dx * 1.2, cy - dx * 5, dx * 2.4, dx * 5.2, (0.12 + 0.5 * part) * pow, 0.62, 1, 0.55) end
            self:ring(cx, cy, dx, dy, 1.1, part, FX.GREEN, pow)
            self:motes(cx, cy, dx, dy, 1.1, 8 + math.floor(part * 16), now, FX.GREEN, 0.9 * pow)
            self:edge(FX.GREEN, (0.06 + 0.40 * part * part) * pow)
            self:count(cx, cy - dx * 4.4, tostring(math.ceil(left / 1000)), FX.GREEN, pow)
        elseif cx and C.guardUntil and now < C.guardUntil then
            local part = (C.guardUntil - now) / math.max(1, C.guardMs or 10000)
            self:ring(cx, cy, dx, dy, 0.8, part, FX.GOLD, 0.9 * pow)
            self:motes(cx, cy, dx, dy, 0.8, 6, now, FX.GOLD, 0.5 * pow)
            self:edge(FX.GOLD, 0.14 * part * pow)
        end
        local b = not C.load and K.Raid and K.Raid.now()
        if cx and b and b.core and b.core.here then
            self:ring(cx, cy, dx, dy, 1.1, 1 - C.left(b.core.left) / K.Bunker.HOLD_MS, FX.RED, pow)
            self:edge(FX.RED, (0.16 + 0.10 * math.sin(now / 260)) * pow)
        end
    end
    self.at = now
    -- the short ones
    for i = #FX.list, 1, -1 do
        local q = FX.list[i]
        local t = (now - q.at) / q.ms
        if t >= 1 then table.remove(FX.list, i)
        elseif q.kind == "open" then self:drawRect(0, 0, self.sw, self.sh, (1 - t) * (1 - t) * pow, 0.03, 0.04, 0.035)
        elseif open then -- the window tells it itself
        elseif q.kind == "flash" then self:edge(q.c, 0.55 * (1 - t) * pow)
        elseif cx then
            local glow = tex("fx_glow")
            local g = dx * (3 + 5 * t)
            if glow then self:drawTextureScaled(glow, cx - g, cy - dx * 1.6 - g, g * 2, g * 2, 0.45 * (1 - t) * pow, q.c[1], q.c[2], q.c[3]) end
            for n = 1, 26 do
                local w, v = dice(n + q.at) * 6.28318, (0.4 + dice(n * 3)) * dx * 5
                local out = 1 - (1 - t) * (1 - t)
                self:drawRect(cx + math.cos(w) * v * out, cy - dx * 1.6 + math.sin(w) * v * out * 0.7 + t * t * dx * 2, 4, 4, (1 - t) * pow, q.c[1], q.c[2], q.c[3])
            end
            if q.text then self:count(self.sw / 2, self.sh * 0.66, q.text, q.c, math.min(1, (1 - t) * 3) * pow) end
        end
    end
end
function P:render()
    if self.broken then return end
    local ok, err = pcall(self.draw, self)
    if not ok then self.broken = true; K.log("FX", "DRAW ERROR: %s", tostring(err)) end
end
function FX.show()
    if FX.panel then FX.panel:removeFromUIManager() end
    local w = P:new(0, 0, 1, 1)
    w.background, w.moveWithMouse = false, false
    w:initialise()
    w:addToUIManager()
    if w.javaObject and w.javaObject.setConsumeMouseEvents then w.javaObject:setConsumeMouseEvents(false) end
    FX.panel, FX.list = w, {}
end
if Events and Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then FX.show() end end) end

return FX
