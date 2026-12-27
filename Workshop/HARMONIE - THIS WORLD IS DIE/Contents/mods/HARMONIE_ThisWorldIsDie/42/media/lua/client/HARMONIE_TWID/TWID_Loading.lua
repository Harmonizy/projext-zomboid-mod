--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.6: the loading screen + the small lines
-- on the screen while away (client)
--
-- Pictures: tools/art_twid.py (our own pixel art; frames, no gif). Out: a
-- person with a mask walks through the fog, a small zombie behind. Back:
-- the same person with a full bag, towards the light of the colony.
-- "Ready" -> press anywhere. Own pictures can take the place of ours: same
-- file names in media/textures/HARMONIE_TWID.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C = K.Client
local T = K.T
local P = ISPanel:derive("HARMONIE_TWID_Loading")
K.Loading = K.Loading or {}
local LO = K.Loading
LO.Class = P
LO.TIPS = 10
local function LOG(fmt, ...) K.log("Loading", fmt, ...) end
local S, M, L = UIFont.Small, UIFont.Medium, UIFont.Large
local function fh(f) return getTextManager():getFontHeight(f) end
local function tw(s, f) return getTextManager():MeasureStringX(f, s) end
local texs = {}
local function tex(name)
    if texs[name] == nil then
        texs[name] = getTexture("media/textures/HARMONIE_TWID/" .. name .. ".png") or false
        if not texs[name] then K.logOnce("tex:" .. name, "Loading", "picture %s is missing", name) end
    end
    return texs[name] or nil
end

function LO.open()
    if LO.instance then return end
    local w = P:new(0, 0, getCore():getScreenWidth(), getCore():getScreenHeight())
    w.background, w.moveWithMouse = false, false
    w:initialise()
    w:addToUIManager()
    w:setWantKeyEvents(true)
    if w.setAlwaysOnTop then w:setAlwaysOnTop(true) end
    w.at = K.nowMs()
    LO.instance = w
    LO.tip = K.rand(1, LO.TIPS)
end
function LO.close()
    local w = LO.instance
    if not w then return end
    LO.instance = nil
    w:setVisible(false)
    w:removeFromUIManager()
end

function P:isKeyConsumed(key) return true end
function P:onKeyRelease(key) return true end
function P:onMouseDown(x, y) return true end
function P:onRightMouseDown(x, y) return true end
function P:onRightMouseUp(x, y) return true end
function P:onMouseWheel(d) return true end
function P:onMouseMove(dx, dy) end
-- the button first, everything else is "enter"
function P:onMouseUp(x, y)
    local b = self.cancelBox
    if b and x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then C.cancel() else C.enter() end
    return true
end

function P:mid(s, y, f, r, g, b, a) self:drawText(s, (self.width - tw(s, f)) / 2, y, r, g, b, a or 1, f) end
-- a strip that repeats and moves: speed in picture dots a second
function P:strip(name, y, w, h, speed, a)
    local t = tex(name)
    if not t then return end
    -- own way of every strip: it stops where it is when the walk ends
    self.way = self.way or {}
    self.way[name] = (self.way[name] or 0) + speed * self.dt
    local off = self.way[name]
    off = off - math.floor(off / w) * w
    local x = -off
    while x < self.width do
        self:drawTextureScaled(t, x, y, w + 1, h, a, 1, 1, 1)
        x = x + w
    end
end
function P:sprite(name, x, y, w, h, a)
    local t = tex(name)
    if t then self:drawTextureScaled(t, math.floor(x), math.floor(y), w, h, a, 1, 1, 1) end
end
function P:scene(l, a)
    -- the pictures are drawn 6 times as big as their dots, for a height of 1080
    local f = math.max(0.5, self.height / 1080)
    local top, h = math.floor(self.height * 0.24), math.floor(360 * f)
    local w = math.floor(960 * f)
    local t = K.nowMs() - self.at
    local back = l.dir == "back"
    local going = not l.ready
    local sky = back and "sky_back" or "sky_out"
    self:strip(sky, top, w, h, going and 12 * f or 4 * f, a)
    self:strip("ruins", top, w, h, going and 40 * f or 0, a)
    local ground = top + h - math.floor(60 * f)
    self:strip("ground", ground, w, math.floor(60 * f), going and 110 * f or 0, a)
    local step = math.floor(t / 150)
    local fr = step - math.floor(step / 4) * 4 + 1
    local sw, sh = math.floor(144 * f), math.floor(192 * f)
    local px = self.width / 2 - sw / 2
    local py = ground - sh + math.floor(12 * f)
    if back then
        if l.ready then self:sprite("house", self.width / 2 + 90 * f, ground - 282 * f, math.floor(288 * f), math.floor(288 * f), a) end
        local slow = math.floor(t / 320)
        self:sprite(l.ready and "wave_back_" .. (slow - math.floor(slow / 2) * 2 + 1) or "walk_back_" .. fr, px - (l.ready and 60 * f or 0), py, sw, sh, a)
    else
        local slow = math.floor(t / 320)
        self:sprite(l.ready and "wave_out_" .. (slow - math.floor(slow / 2) * 2 + 1) or "walk_out_" .. fr, px, py, sw, sh, a)
        local zx = px - 260 * f + math.sin(t / 900) * 26 * f
        self:sprite("zombie_" .. fr, zx, py + 24 * f, math.floor(120 * f), math.floor(168 * f), a)
    end
    self:strip("fog", top + math.floor(120 * f), w, math.floor(240 * f), 70 * f, a * (back and 0.45 or 0.85))
    self:drawRect(0, top - 3, self.width, 3, a, 0.90, 0.72, 0.26)
    self:drawRect(0, top + h, self.width, 3, a, 0.90, 0.72, 0.26)
    return top + h
end
function P:draw()
    local l = C.load
    if not l then return end
    C.unpause()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if sw ~= self.width or sh ~= self.height then self:setWidth(sw); self:setHeight(sh) end
    local now = K.nowMs()
    self.dt = math.min(0.2, (now - (self.drawnAt or now)) / 1000)
    self.drawnAt = now
    local a = math.min(1, (now - self.at) / 450)
    self:drawRect(0, 0, self.width, self.height, a, 0.035, 0.045, 0.040)
    local y = self:scene(l, a) + 28
    local back = l.dir == "back"
    self:mid(T(back and l.why ~= "born" and l.why ~= "colony" and l.why ~= "rescue" and "IGUI_TWID_Load_back" or "IGUI_TWID_Load_out", l.name or ""), math.max(16, self.height * 0.12 - fh(L) / 2), L, 0.96, 0.95, 0.88, a)
    local calm = l.why == "born" or l.why == "colony" or l.why == "rescue"
    if l.why and l.why ~= "home" and back then self:mid(T("IGUI_TWID_Back_" .. l.why), self.height * 0.12 + fh(L) / 2 + 4, M, 1, calm and 0.86 or 0.55, calm and 0.36 or 0.42, a) end
    -- three steps
    local at = l.ready and 3 or (l.hereAt and 2 or 1)
    local names = {}
    local total = 0
    for i = 1, 3 do names[i] = T("IGUI_TWID_Step_" .. i); total = total + tw(names[i], S) + 46 end
    local x = (self.width - total) / 2
    for i = 1, 3 do
        local r, g, b = 0.45, 0.48, 0.45
        if i < at or (i == 3 and at == 3) then r, g, b = 0.52, 0.86, 0.46 elseif i == at then r, g, b = 0.96, 0.78, 0.30 end
        self:drawRect(x, y + fh(S) / 2 - 5, 10, 10, a, r, g, b)
        self:drawText(names[i], x + 18, y, r, g, b, a, S)
        x = x + tw(names[i], S) + 46
    end
    y = y + fh(S) + 26
    if l.ready then
        local pulse = 0.62 + 0.38 * math.sin(now / 280)
        self:mid(T("IGUI_TWID_Load_press"), y, L, 1, 0.86, 0.36, pulse)
        if not back then self:mid(T("IGUI_TWID_Load_guard", string.format("%.0f", K.num("ProtectSeconds"))), y + fh(L) + 6, S, 0.72, 0.76, 0.70, a) end
        local left = K.num("IdleTimeoutMinutes") * 60000 - (now - (l.readyAt or now))
        if left < 120000 then self:mid(T(back and "IGUI_TWID_Load_idleback" or "IGUI_TWID_Load_idle", K.clock(left)), y + fh(L) + fh(S) + 12, S, 1, 0.55, 0.42, a) end
    else
        local dots = math.floor(now / 400)
        dots = dots - math.floor(dots / 4) * 4
        self:mid(T(at == 1 and "IGUI_TWID_Load_going" or "IGUI_TWID_Load_prep") .. string.rep(".", dots), y, M, 0.90, 0.90, 0.84, a)
        if now - self.at > 20000 then self:mid(T("IGUI_TWID_Load_long", K.clock(now - l.at)), y + fh(M) + 8, S, 0.72, 0.76, 0.70, a) end
    end
    -- what people tell about the place
    local st = C.st
    local ar = not back and st and st.me and C.area(st.me.area) or nil
    local story = ar and K.Templates.storyOf(ar) or ""
    if story ~= "" and K.Window and K.Window.wrap then
        local sy = y + fh(L) + fh(S) * 2 + 24
        for i, s in ipairs(K.Window.wrap(story, math.min(820, self.width - 520), S)) do
            if sy + fh(S) > self.height - fh(S) * 2 - 30 or i > 6 then break end
            self:mid(s, sy, S, 0.80, 0.82, 0.74, a)
            sy = sy + fh(S) + 3
        end
    end
    -- out of here again
    self.cancelBox = nil
    if C.canCancel() then
        local s = T(back and "IGUI_TWID_CancelBack" or "IGUI_TWID_Cancel")
        local bw, bh = tw(s, S) + 40, fh(S) + 18
        local bx, by = self.width - bw - 28, self.height - bh - 24
        local mx, my = self:getMouseX(), self:getMouseY()
        local over = mx >= bx and mx < bx + bw and my >= by and my < by + bh
        self:drawRect(bx, by, bw, bh, a, over and 0.62 or 0.16, over and 0.20 or 0.10, over and 0.16 or 0.09)
        self:drawRectBorder(bx, by, bw, bh, a, 1, 0.47, 0.38)
        self:drawText(s, bx + 20, by + 9, 1, over and 0.95 or 0.62, over and 0.90 or 0.52, a, S)
        self.cancelBox = { x = bx, y = by, w = bw, h = bh }
    end
    -- the others of the party
    local q = C.st and C.st.party
    if q and #q.list > 1 and not back then
        -- a big party: as many as fit in a third of the screen
        local most = math.min(#q.list, math.max(3, math.floor(self.height / 3 / (fh(S) + 4))))
        local py = self.height - 40 - most * (fh(S) + 4)
        for i, m in ipairs(q.list) do
            if i > most then break end
            local ok = m.stage == "ready" or m.stage == "guard" or m.stage == "in"
            self:drawRect(28, py + 4, 8, 8, a, ok and 0.52 or 0.96, ok and 0.86 or 0.78, ok and 0.46 or 0.30)
            self:drawText(m.name .. "  " .. T(ok and "IGUI_TWID_Party_ready" or "IGUI_TWID_Party_loading"), 44, py, 0.86, 0.87, 0.82, a, S)
            py = py + fh(S) + 4
        end
    end
    -- a hint, another one every 9 seconds
    local i = LO.tip + math.floor((now - self.at) / 9000)
    i = i - math.floor(i / LO.TIPS) * LO.TIPS + 1
    self:mid(T("IGUI_TWID_Tip_" .. i), self.height - fh(S) - 24, S, 0.66, 0.70, 0.64, a)
end
function P:render()
    if self.broken then return end
    local ok, err = pcall(self.draw, self)
    if not ok then
        -- a broken picture must not hide the way out: black, and a press still works
        self.broken = true
        LOG("DRAW ERROR: %s", tostring(err))
    end
end

-- ------------------------------------------------------------------ what the small window says while away (drawn by TWID_Hud)
-- the colours of the radiation levels 0 - 3
LO.LEVEL = { { 0.52, 0.86, 0.46 }, { 0.96, 0.86, 0.36 }, { 1, 0.62, 0.28 }, { 1, 0.36, 0.30 } }
function LO.lines()
    local out = {}
    local now = K.nowMs()
    if C.guardUntil and now < C.guardUntil then
        out[#out + 1] = { T("IGUI_TWID_Hud_guard", tostring(math.ceil((C.guardUntil - now) / 1000))), 1, 0.86, 0.36, (C.guardUntil - now) / math.max(1, C.guardMs or 10000), top = true }
    end
    local me = C.st and C.st.me
    if me and me.dir == "out" and not C.load then
        local a = C.area(me.area)
        if a then
            local left = C.left(a.left)
            local late = left < a.cfg.warn * 60000
            if a.over then out[#out + 1] = { T("IGUI_TWID_Hud_over", K.clock(C.left(a.overLeft))), 1, 0.36, 0.30 }
            else out[#out + 1] = { T("IGUI_TWID_Hud_area", a.name, K.clock(left)), late and 1 or 0.92, late and 0.45 or 0.93, late and 0.36 or 0.88 } end
            local p = C.me()
            local e, far = nil, 0
            if p then e, far = K.nearExit(a, p:getX(), p:getY(), p:getZ()) end
            if far >= 99999 then e = nil end
            for _, q in ipairs(a.bk and K.Raid and K.Raid.lines(a, p) or {}) do out[#out + 1] = q end
            if C.homeUntil then out[#out + 1] = { T("IGUI_TWID_Hud_homing", string.format("%.0f", math.max(0, math.ceil((C.homeUntil - now) / 1000)))), 0.52, 0.86, 0.46, (C.homeUntil - now) / math.max(1, C.homeMs or 10000), top = true }
            elseif e and far <= K.EXIT_REACH then out[#out + 1] = { T(me.arm and "IGUI_TWID_Hud_atexit" or "IGUI_TWID_Hud_justhere"), 0.52, 0.86, 0.46 }
            elseif e then out[#out + 1] = { T("IGUI_TWID_Hud_exit", string.format("%.0f", far), T("IGUI_TWID_Dir_" .. K.compass(e.x - p:getX(), e.y - p:getY()))), 0.62, 0.84, 1 } end
            -- missions that can move on here, then what is done, then what cannot; four at most
            local go, done, no = {}, {}, {}
            for _, m in ipairs(C.st.mis and K.Window and K.Window.misProgress and C.st.mis.active or {}) do
                if m.kind ~= "bring" then
                    local _, s, bad = K.Window.misProgress(m)
                    local more = ""
                    if m.kind == "scout" and not m.done and p then
                        local q, d = K.nearExit({ exits = a.marks }, p:getX(), p:getY())
                        if q then more = "   " .. T("IGUI_TWID_Hud_mark", string.format("%.0f", d), T("IGUI_TWID_Dir_" .. K.compass(q.x - p:getX(), q.y - p:getY()))) end
                    end
                    local to = bad and no or m.done and done or go
                    to[#to + 1] = { T("IGUI_TWID_Hud_mis", T("IGUI_TWID_Mshort_" .. m.kind), s) .. more, bad and 1 or m.done and 0.52 or 0.96, bad and 0.55 or m.done and 0.86 or 0.78, bad and 0.42 or m.done and 0.46 or 0.30 }
                end
            end
            local n = 0
            for _, list in ipairs({ go, done, no }) do for _, q in ipairs(list) do if n < 4 then n = n + 1; out[#out + 1] = q end end end
            if p and not K.inArea(a, p:getX(), p:getY()) then out[#out + 1] = { T("IGUI_TWID_Hud_outside"), 1, 0.55, 0.42 } end
        end
    end
    -- the emergency way home, without a trip
    if not me and not C.load and C.homeUntil then
        out[#out + 1] = { T("IGUI_TWID_Hud_rescue", string.format("%.0f", math.max(0, math.ceil((C.homeUntil - now) / 1000)))), 0.52, 0.86, 0.46, (C.homeUntil - now) / math.max(1, C.homeMs or 10000), top = true }
    end
    if K.Party then for _, q in ipairs(K.Party.lines()) do out[#out + 1] = q end end
    local r = C.rad
    if r and not C.load and (r.lv > 0 and not C.homeAir() or r.v >= 1) then
        local c = LO.LEVEL[r.lv + 1]
        out[#out + 1] = { T("IGUI_TWID_Hud_rad", string.format("%.0f", math.floor(r.v)), T("IGUI_TWID_Level_" .. r.lv)) .. (r.inside and "   " .. T("IGUI_TWID_Hud_inside") or ""), c[1], c[2], c[3], r.v / 100 }
    end
    if r and not C.load and r.raw > 0 and not C.homeAir() then
        if not r.mask then out[#out + 1] = { T("IGUI_TWID_Hud_nomask"), 1, 0.55, 0.42 }
        elseif r.left <= 0 then out[#out + 1] = { T("IGUI_TWID_Hud_nofilter"), 1, 0.45, 0.36 }
        else local low = r.left <= 0.25; out[#out + 1] = { T("IGUI_TWID_Hud_filter", string.format("%.0f", math.ceil(r.left * 100 - 0.001))), low and 1 or 0.72, low and 0.55 or 0.76, low and 0.42 or 0.70 } end
    end
    if r and not C.load and r.raw > 0 and not r.safe and C.bare() then
        local limit, more = K.num("BurnRadiation"), K.num("RadNoSuit")
        if K.on("Burns") and r.v > limit then out[#out + 1] = { T("IGUI_TWID_Hud_skin"), 1, 0.45, 0.36 }
        elseif more > 0 and not C.homeAir() then out[#out + 1] = { T("IGUI_TWID_Hud_nosuit", string.format("%.0f", more)), 1, 0.62, 0.28 } end
    end
    return out
end
return LO
