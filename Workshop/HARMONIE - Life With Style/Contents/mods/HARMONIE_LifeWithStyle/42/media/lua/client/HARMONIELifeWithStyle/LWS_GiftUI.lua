--[[
    HARMONIE - Life With Style 1.8.0 : opening a Battered Gift Box (client)

    Owner, 2026-12-24: "opens a window like the gem smash, but you choose from 3
    gift boxes ... when chosen, the background goes dark and the chosen box is
    in the middle, shining and shaking; the light and the grandeur differ by
    tier; Christmas music while choosing, suspense music while waiting; sound
    effects; high-detail pixel art".

    Phases: wait (the server rolls) -> choose (three boxes in a Christmas room;
    the glasses look into one) -> lift (the room goes dark, the box comes to the
    middle) -> suspense (it shakes; the light climbs white > blue > purple > red
    as far as the find goes, coal dies out) -> show (the lid flies, the find with
    its rays, a bonus cookie; the two boxes left behind stay shut). What is inside comes from the server
    only with GiftResult (a peeked box: GiftPeeked).

    Art: tools/gen_gift_art.py; sounds: tools/gen_gift_audio.py. The picture is
    960 x 600, drawn in "virtual" pixels and scaled to the screen.
]]
require "ISUI/ISPanel"
require "HARMONIELifeWithStyle/LWS_GiftRules"
require "HARMONIELifeWithStyle/LWS_GiftArt"
require "HARMONIELifeWithStyle/LWS_Client"
require "HARMONIELifeWithStyle/LWS_GachaClient"

local C = LWS.Client
local R = LWS.GiftRules
local T = LWS.T
local GC = LWS.GachaClient
local log = function(...) LWS.log("GiftUI", ...) end
local function now() return getTimestampMs and getTimestampMs() or 0 end

LWSGiftUI = ISPanel:derive("LWSGiftUI")
local W = LWSGiftUI
W.window = nil
W.VW, W.VH = 960, 600
W.SUSPENSE_MS = 6250          -- the music's last beat (LWSGift_Suspense)
W.LIFT_MS = 900
W.STEP_AT = { 900, 2500, 3950, 5150 }
W.ANSWER_MS = 8000
W.PREFS = "HARMONIE_LWS_Gift.txt"
local BOX = 200               -- a box picture in virtual pixels
local FLOOR_Y = 372           -- top of a box standing on the rug
local MID = { x = 480, y = 318 }

-- ------------------------------------------------------------- small helpers
local tex = {}
local function pic(name)
    if tex[name] == nil then
        local ok, t = pcall(getTexture, "media/ui/LWS_Gift/" .. name .. ".png")
        tex[name] = ok and t or false
        if not tex[name] then LWS.logOnce("gift:pic:" .. name, "GiftUI", "picture %s is missing", name) end
    end
    return tex[name] or nil
end
local function boxPic(b)
    if b.t == "coal" then return pic("coal") end
    if b.p == R.BUCK then return pic("buck") end
    local U = LWSWindow and LWSWindow.U
    return U and U.pieceIcon and U.pieceIcon(b.p, b.tex) or nil
end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function ease(u) u = clamp(u, 0, 1); return 1 - (1 - u) ^ 3 end
local function rf(a, b) return a + (b - a) * ZombRand(1000) / 1000 end

-- ------------------------------------------------------------- sounds
local function play(name)
    local ok, id = pcall(function() return getSoundManager():playUISound(name) end)
    if not ok then LWS.logOnce("gift:snd", "GiftUI", "sound %s FAILED: %s", tostring(name), tostring(id)) end
    return ok and id or nil
end
local function stop(id)
    if not id then return end
    pcall(function()
        local sm = getSoundManager()
        if sm.stopUISound then sm:stopUISound(id) end
    end)
end
function W.loadPrefs()
    if W.prefsLoaded then return end
    W.prefsLoaded = true
    if not getFileReader then return end
    pcall(function()
        local r = getFileReader(W.PREFS, true)
        local line = r and r:readLine()
        while line do
            if line:match("^%s*music%s*=%s*0") then W.muted = true end
            line = r:readLine()
        end
        if r then r:close() end
    end)
end
function W:setMusic(name)
    if self.musicName == name then return end
    stop(self.music)
    self.music, self.musicName, self.musicAt = nil, name, now()
    if name and not W.muted then self.music = play(name) end
end
-- the carols go round: started again if the game ended them
function W:keepMusic()
    if W.muted or self.musicName ~= "LWSGift_Carols" or not self.music then return end
    local t = now()
    if t - (self.musicAt or 0) < 5000 or t < (self.musicLook or 0) then return end
    self.musicLook = t + 1000
    local ok, on = pcall(function() return getSoundManager():isPlayingUISound(self.music) end)
    if ok and on == false then self.music, self.musicAt = play(self.musicName), t end
end
function W.toggleMusic()
    W.muted = not W.muted
    local w = W.window
    if w then
        if W.muted then stop(w.music); w.music = nil
        elseif w.musicName then w.music = play(w.musicName); w.musicAt = now() end
    end
    pcall(function()
        local f = getFileWriter(W.PREFS, true, false)
        f:write("music=" .. (W.muted and "0" or "1") .. "\n")
        f:close()
    end)
    log("music %s", W.muted and "off" or "on")
end

-- ------------------------------------------------------------- open / close
function W.open(player, peek)
    player = player or getPlayer()
    if not player or player:isDead() then return end
    if W.window then W.window.peeking = peek == true and W.window:canPeek(); return W.window end
    if GC.count(R.BOX) <= 0 then
        C.say(T(peek and "IGUI_LWSGB_NeedBox" or "IGUI_LWSGB_No_NoBox"))
        log("not opened: no gift box")
        return
    end
    W.loadPrefs()
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local o = ISPanel:new(0, 0, sw, sh)
    setmetatable(o, W)
    W.__index = W
    o.player = player
    o.background = false
    -- whole steps where they fit: a pixel stays a square
    local fitS = math.min((sw - 16) / W.VW, (sh - 16) / W.VH)
    o.sc = fitS >= 2 and 2 or (fitS >= 1.5 and 1.5 or (fitS >= 1 and 1 or fitS))
    o.ox, o.oy = math.floor((sw - W.VW * o.sc) / 2), math.floor((sh - W.VH * o.sc) / 2)
    o.wantPeek = peek == true
    o:initialise()
    o:addToUIManager()
    o:setAlwaysOnTop(true)
    if o.setWantKeyEvents then o:setWantKeyEvents(true) end
    W.window = o
    o:restart()
    return o
end

function W:restart()
    self.phase, self.at, self.last = "wait", now(), now()
    self.seen, self.sel, self.hoverBox, self.peeking, self.err = {}, nil, nil, false, nil
    self.stepTried, self.rattleAt, self.peekAt, self.peekBusy, self.skip = nil, nil, nil, nil, nil
    self.landed1, self.landed2, self.landed3 = nil, nil, nil
    self.result, self.pickI, self.step, self.fizzled, self.wore = nil, nil, 0, nil, nil
    self.parts, self.hits, self.swing = {}, {}, {}
    self.flash, self.quake = 0, 0
    self:setMusic("LWSGift_Carols")
    C.send("GiftOpen", {})
    log("asked the server for three boxes")
end

function W:close(why)
    log("closed (%s, phase %s)", tostring(why), tostring(self.phase))
    self:setMusic(nil)
    stop(self.sting)
    if self.setWantKeyEvents then self:setWantKeyEvents(false) end
    self:setVisible(false)
    self:removeFromUIManager()
    if W.window == self then W.window = nil end
end

function W:canPeek()
    return self.phase == "choose" and self:looksLeft() > 0 and (self.peeksLeft or 0) > 0
end
-- how many looks the player's glasses still have (the pair in use + whole ones)
function W:looksLeft()
    return (self.spare or 0) + GC.count(R.GLASSES) * R.glassesUses()
end
function W:to(phase)
    self.phase, self.at = phase, now()
    log("phase %s", phase)
end

-- ------------------------------------------------------------- server answers
function W.handle(command, args)
    if command == "GiftGot" then
        C.say(T("IGUI_LWSGB_Got", tostring(args.n or 1), T("IGUI_LWSG_Name_" .. tostring(args.id))))
        play("LWSGift_Got")
        log("got %s x %s", tostring(args.n), tostring(args.id))
        return true
    elseif command == "AdminGiftData" then
        C.giftAdmin = args
        C.giftAdminAt = now()
        return true
    end
    if command ~= "GiftOpen" and command ~= "GiftPeeked" and command ~= "GiftResult" and command ~= "GiftNo" then return false end
    local w = W.window
    if not w then
        if command == "GiftResult" and args.box then C.say(T("IGUI_LWSGB_YouGot", R.nameOf(args.box))) end
        return true
    end
    if command == "GiftOpen" then
        w.seen = {}
        for _, s in ipairs(args.seen or {}) do w.seen[tonumber(s.i)] = s.box end
        w.peeksLeft = tonumber(args.peeksLeft) or 0
        w.spare = tonumber(args.spare) or 0
        w.looks = args.looks
        w:to("choose")
        w.peeking = w.wantPeek and w:canPeek()
        w.wantPeek = false
        play("LWSGift_Rattle1")
    elseif command == "GiftPeeked" then
        w.seen[tonumber(args.i)] = args.box
        w.peeksLeft = tonumber(args.peeksLeft) or 0
        w.spare = tonumber(args.spare) or 0
        w.peeking, w.peekBusy = false, nil
        w.peekAt = { i = tonumber(args.i), t = now() }
        play("LWSGift_Peek")
        log("looked into box %s: %s", tostring(args.i), R.nameOf(args.box))
    elseif command == "GiftResult" then
        w.result = args
        log("result: box %s, %s", tostring(args.i), R.nameOf(args.box))
    elseif command == "GiftNo" then
        log("the server said no: %s", tostring(args.why))
        w.peekBusy, w.peeking = nil, false
        w.err = "IGUI_LWSGB_No_" .. tostring(args.why)
        w.errAt = now()
        if w.phase ~= "choose" then w:setMusic(nil); w:to("error") end
    end
    return true
end

-- ------------------------------------------------------------- acting
function W:pick(i)
    if self.phase ~= "choose" then return end
    self.pickI = i
    log("picks box %d", i)
    play("LWSGift_Pick")
    C.send("GiftPick", { i = i })
    self:setMusic(nil)
    self:to("lift")
end

function W:clickBox(i)
    if self.peeking then
        if self.seen[i] or self.peekBusy then return end
        self.peekBusy = now()
        log("looks into box %d", i)
        C.send("GiftPeek", { i = i })
        return
    end
    if self.sel == i then self:pick(i); return end
    self.sel = i
    play("LWSGift_Pick")
end

function W:won()
    local r = self.result
    return r and r.box or nil
end
-- how many light steps a tier climbs (coal only looks like it will)
local CLIMB = { coal = 2, common = 1, rare = 2, epic = 3, legend = 4 }
local LIGHT = { R.TIER.common.c, R.TIER.rare.c, R.TIER.epic.c, R.TIER.legend.c }

function W:burst()
    local b = self:won()
    local tier = b and b.t or "common"
    self:to("show")
    self:setMusic(nil)
    self.flash = tier == "coal" and 0.25 or 1
    self.quake = tier == "legend" and 900 or (tier == "epic" and 600 or 300)
    play("LWSGift_Lid")
    self.sting = play("LWSGift_Win_" .. tier)
    local n = ({ coal = 40, common = 45, rare = 80, epic = 140, legend = 220 })[tier] or 45
    local col = R.TIER[tier].c
    for i = 1, n do
        local a, v = rf(-2.9, -0.25), rf(0.10, 0.52)
        local c = col
        if tier == "coal" then local g = rf(0.10, 0.30); c = { g, g, g }
        elseif i % 3 == 0 then c = { 1, 0.85, 0.35 } elseif i % 5 == 0 then c = { 0.35, 0.9, 0.5 } end
        self.parts[#self.parts + 1] = { x = MID.x + rf(-60, 60), y = MID.y - 10, vx = math.cos(a) * v, vy = math.sin(a) * v,
            g = tier == "coal" and 0.0002 or 0.00055, ttl = rf(900, tier == "legend" and 3600 or 2100), age = 0, s = (i % 4 == 0) and 6 or 4, c = c, flip = rf(0, 6) }
    end
    log("shows %s (%s)", b and R.nameOf(b) or "?", tier)
end

-- ------------------------------------------------------------- time
function W:update()
    ISPanel.update(self)
    local p = self.player
    if not p or p:isDead() then self:close("the player died"); return end
    local t = now()
    local dt = clamp(t - (self.last or t), 0, 80)
    self.last = t
    local since = t - self.at
    self:keepMusic()
    self.flash = math.max(0, self.flash - dt / 700)
    self.quake = math.max(0, self.quake - dt)
    for i = #self.parts, 1, -1 do
        local q = self.parts[i]
        q.age = q.age + dt
        q.vy = q.vy + q.g * dt
        q.x, q.y = q.x + q.vx * dt, q.y + q.vy * dt
        if q.age > q.ttl or q.y > W.VH then table.remove(self.parts, i) end
    end
    if self.phase == "wait" and since > W.ANSWER_MS then
        self.err = "IGUI_LWSGB_No_NoAnswer"; self:setMusic(nil); self:to("error")
    elseif self.phase == "lift" and since >= W.LIFT_MS then
        self:to("suspense")
        self:setMusic("LWSGift_Suspense")
        if W.muted then self.quiet = true end
    elseif self.phase == "suspense" then
        local b = self:won()
        local climb = b and CLIMB[b.t] or 1
        for k, at in ipairs(W.STEP_AT) do
            if since >= at and (self.stepTried or 0) < k and (b or k == 1) then
                self.stepTried = k
                if k <= climb then
                    self.step = k
                    self.stepT = t
                    self.quake = 180 + 60 * k
                    play("LWSGift_Step" .. k)
                    for _ = 1, 10 + 8 * k do self:mote(LIGHT[k], 0.16) end
                else
                    self.fizzled = t       -- "will it go up?" -- no
                    if b and b.t == "coal" then self.step = 0 end
                    play("LWSGift_Rattle2")
                end
            end
        end
        if t > (self.rattleAt or 0) then
            self.rattleAt = t + math.max(260, 950 - since * 0.11)
            play("LWSGift_Rattle" .. (ZombRand(3) + 1))
        end
        if self.step > 0 and ZombRand(3) == 0 then self:mote(LIGHT[self.step], 0.05) end
        if since >= W.SUSPENSE_MS or (self.skip and b) then
            if b then self.skip = nil; self:burst()
            elseif since > W.SUSPENSE_MS + W.ANSWER_MS then self.err = "IGUI_LWSGB_No_NoAnswer"; self:to("error") end
        end
    elseif self.phase == "show" then
        local b = self:won()
        if b and b.t ~= "coal" and b.t ~= "common" and since < 9000 and ZombRand(b.t == "legend" and 2 or 5) == 0 then
            self.parts[#self.parts + 1] = { x = rf(60, 900), y = -8, vx = rf(-0.02, 0.02), vy = rf(0.05, 0.13), g = 0, ttl = 6000, age = 0,
                s = ZombRand(3) == 0 and 6 or 4, c = ({ R.TIER[b.t].c, { 1, 0.85, 0.35 }, { 0.95, 0.95, 1 } })[ZombRand(3) + 1], flip = rf(0, 6) }
        end
    end
end
function W:mote(c, v)
    local a = rf(0, 6.28)
    self.parts[#self.parts + 1] = { x = MID.x + rf(-90, 90), y = MID.y + rf(-60, 70), vx = math.cos(a) * v * rf(0.3, 1), vy = -math.abs(math.sin(a)) * v - 0.03,
        g = -0.00002, ttl = rf(500, 1100), age = 0, s = 4, c = c, flip = 0 }
end

-- ------------------------------------------------------------- drawing (virtual pixels)
function W:X(x) return self.ox + math.floor(x * self.sc + 0.5) end
function W:Y(y) return self.oy + math.floor(y * self.sc + 0.5) end
function W:img(t, x, y, w, h, a, c)
    if not t then return end
    self:drawTextureScaled(t, self:X(x), self:Y(y), math.floor(w * self.sc + 0.5), math.floor(h * self.sc + 0.5), a or 1, c and c[1] or 1, c and c[2] or 1, c and c[3] or 1)
end
function W:rect(x, y, w, h, a, r, g, b)
    self:drawRect(self:X(x), self:Y(y), math.ceil(w * self.sc), math.ceil(h * self.sc), a, r, g, b)
end
function W:font(big)
    if self.sc >= 1.5 then return big and (UIFont.Massive or UIFont.Large) or UIFont.Large end
    if self.sc < 0.8 then return big and UIFont.Medium or UIFont.Small end
    return big and UIFont.Large or UIFont.Medium
end
-- the small print: readable on a big screen too
function W:sf() return self.sc >= 1.5 and UIFont.Medium or UIFont.Small end
function W:words(s, x, y, c, font, centre, a)
    font = font or self:font()
    local px, py = self:X(x), self:Y(y)
    if centre then px = px - math.floor(getTextManager():MeasureStringX(font, s) / 2) end
    self:drawText(s, px + 1, py + 2, 0, 0, 0, (a or 1) * 0.85, font)
    self:drawText(s, px, py, c[1], c[2], c[3], a or 1, font)
end
function W:fitted(s, w, font)
    local U = LWSWindow and LWSWindow.U
    return U and U.fit and U.fit(s, w * self.sc, font or self:font()) or s
end
-- one line, never more: the normal small print, a smaller one if that is too
-- wide, and only then cut (the whole name shows on hover)
function W:line1(s, x, y, w, c, a, centre)
    local f = self:sf()
    if getTextManager():MeasureStringX(f, s) > w * self.sc then
        f = UIFont.Small
        if getTextManager():MeasureStringX(f, s) > w * self.sc then f = UIFont.NewSmall or f end
    end
    self:words(self:fitted(s, w, f), x, y, c, f, centre, a)
end
-- a chunky pixel frame
function W:plate(x, y, w, h, fill, edge, a)
    self:rect(x + 4, y, w - 8, h, a, fill[1], fill[2], fill[3])
    self:rect(x, y + 4, w, h - 8, a, fill[1], fill[2], fill[3])
    self:rect(x + 4, y, w - 8, 2, a, edge[1], edge[2], edge[3])
    self:rect(x + 4, y + h - 2, w - 8, 2, a, edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6)
    self:rect(x, y + 4, 2, h - 8, a, edge[1], edge[2], edge[3])
    self:rect(x + w - 2, y + 4, 2, h - 8, a, edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6)
    self:rect(x + 2, y + 2, 2, 2, a, edge[1], edge[2], edge[3])
    self:rect(x + w - 4, y + 2, 2, 2, a, edge[1], edge[2], edge[3])
    self:rect(x + 2, y + h - 4, 2, 2, a, edge[1], edge[2], edge[3])
    self:rect(x + w - 4, y + h - 4, 2, 2, a, edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6)
end
function W:mouse()
    return (self:getMouseX() - self.ox) / self.sc, (self:getMouseY() - self.oy) / self.sc
end
function W:btn(id, label, x, y, w, col, enabled, tip, on)
    local mx, my = self:mouse()
    local h = 34
    local hot = mx >= x and mx <= x + w and my >= y and my <= y + h
    local k = enabled and (hot and 1.25 or 1) or 0.45
    self:plate(x, y, w, h, { math.min(1, col[1] * k), math.min(1, col[2] * k), math.min(1, col[3] * k) }, on and { 1, 0.9, 0.4 } or { math.min(1, col[1] * k + 0.35), math.min(1, col[2] * k + 0.35), math.min(1, col[3] * k + 0.35) }, 0.95)
    local f = self:sf()
    local fhh = getTextManager():getFontHeight(f)
    local s = self:fitted(label, w - 12, f)
    self:words(s, x + w / 2, y + (h - fhh / self.sc) / 2, enabled and { 1, 1, 1 } or { 0.65, 0.65, 0.65 }, f, true)
    self.hits[#self.hits + 1] = { id = id, x = x, y = y, w = w, h = h, enabled = enabled }
    if hot and tip then self.tip = tip end
end

local COL = { green = { 0.12, 0.42, 0.24 }, red = { 0.58, 0.13, 0.16 }, night = { 0.09, 0.08, 0.16 }, teal = { 0.08, 0.36, 0.36 }, gold = { 0.55, 0.38, 0.08 } }

-- the room is alive: the night drifts, a zombie in a Santa hat walks by, it
-- snows, the tree and the stockings sway, the fire and the candles flicker, the
-- clock ticks; tree, stockings and boxes shift a little with the mouse (depth)
function W:room(t, dark)
    local A = LWS.GiftArt
    local mx, my = self:mouse()
    local px = clamp((mx - 480) / 480, -1, 1)
    self.par = (self.par or 0) + (px - (self.par or 0)) * 0.08
    local par = self.par
    -- outside, seen through the holes of the room's picture
    self:img(pic("night"), 376 - par * 8 + 4 * math.sin(t / 5200), 68, 208, 164)
    local walk = (t % 26000) / 26000
    if walk < 0.72 then
        self:img(pic("walker" .. (math.floor(t / 260) % 4)), 316 + (walk / 0.72) * 300 - par * 6, 132, 68, 100)
    end
    for i = 0, 33 do
        local sy = (t * (0.016 + (i % 5) * 0.005) + i * 37) % 168
        local sx = (i * 53 + 10 * math.sin(t / 800 + i) + t * 0.006) % 180
        local s = i % 4 == 0 and 4 or 2
        self:rect(390 + sx, 66 + sy, s, s, 0.85, 0.95, 0.97, 1)
    end
    self:img(pic("room"), 0, 0, W.VW, W.VH)
    self:img(pic("fire" .. (math.floor(t / 110) % 6)), 732, 300, 128, 120)
    -- the fire's glow breathes over the hearth
    local fl = 0.10 + 0.04 * math.sin(t / 130) + 0.03 * math.sin(t / 47)
    self:img(pic("glow"), 596, 250, 400, 300, fl, { 1, 0.55, 0.2 })
    for i, f in ipairs(A.flames) do
        self:img(pic("flame" .. (math.floor(t / 150 + i * 1.7) % 4)), f[1] * 2 - 9, (112 - f[2]) * 2 - 26, 18, 28)
    end
    for i, cx in ipairs(A.socks) do
        self:img(pic("sock" .. (i - 1) .. "_" .. (math.floor(1.5 + 1.2 * math.sin(t / 700 + i * 1.3)))), cx * 2 - 30, 242, 60, 56)
    end
    -- the clock's second hand
    local an = math.floor(t / 1000) % 60 * math.pi / 30 - math.pi / 2
    for k = 1, 8 do self:rect(795 + math.cos(an) * k * 2, 195 + math.sin(an) * k * 2, 2, 2, 1, 0.75, 0.15, 0.12) end
    self:img(pic("lights" .. (math.floor(t / 620) % 4)), 0, 0, W.VW, W.VH)
    -- the tree leans in a draught, its bulbs with it
    local fr = math.floor(2.5 + 2.1 * math.sin(t / 1150) + 0.35 * math.sin(t / 410))
    fr = clamp(fr, 0, 4)
    local tx = -par * 7
    self:img(pic("tree" .. fr), A.tree.x + tx, A.tree.y, A.tree.w, A.tree.h)
    local tw = math.floor(t / 620) % 4
    for _, b in ipairs(A.bulbs) do
        if (b[3] - 1 + tw) % 4 ~= 3 then
            local c = W.BULB[b[3]]
            local x, y = b[1] + b[4][fr + 1] + tx, b[2]
            self:img(pic("glow"), x - 17, y - 17, 34, 34, 0.55, c)
            self:rect(x - 3, y - 3, 6, 6, 1, 0.5 + c[1] * 0.5, 0.5 + c[2] * 0.5, 0.5 + c[3] * 0.5)
        end
    end
    if dark > 0 then self:rect(0, 0, W.VW, W.VH, dark, 0.02, 0.01, 0.05) end
end
W.BULB = { { 1, 0.29, 0.24 }, { 1, 0.78, 0.24 }, { 0.3, 0.88, 0.48 }, { 0.29, 0.7, 1 } }

-- which of the box designs stands at place i (the server picks three)
function W:design(i)
    local k = self.looks and tonumber(self.looks[i]) or i
    return LWS.GiftArt.boxes[k] and k or i
end
-- a box standing still moves by itself: it blinks, chews, wriggles, drips
local IDLE = { "", "", "b", "b", "", "c", "", "", "b", "" }
function W:boxAt(i, x, y, size, frame, a, c)
    local k = self:design(i)
    if tostring(frame) == "2" and (LWS.GiftArt.boxes[k] or 1) > 1 then
        frame = "2" .. IDLE[math.floor(now() / 380 + i * 3.3) % #IDLE + 1]
    end
    self:img(pic("box" .. k .. "_" .. frame), x - size / 2, y, size, size, a, c)
end

function W:renderChoose(t, since)
    local mx, my = self:mouse()
    local hover = nil
    if self.phase == "choose" and since > 900 then
        for i = 1, 3 do
            local bx = (self.par or 0) * 5 + 240 * i
            if mx > bx - 78 and mx < bx + 82 and my > FLOOR_Y + 20 and my < FLOOR_Y + 196 then hover = i end
        end
    end
    if hover ~= self.hoverBox then
        self.hoverBox = hover
        if hover then play("LWSGift_Hover"); self.swing[hover] = t end
    end
    for i = 1, 3 do
        local x = 240 * i + (self.par or 0) * 5
        local drop = clamp((since - 130 * (i - 1)) / 420, 0, 1)
        local y = FLOOR_Y
        if self.phase == "wait" then y = -260
        elseif drop < 1 then y = FLOOR_Y - (1 - drop * drop) * 420
        else
            local q = since - 130 * (i - 1) - 420
            if q < 260 then y = FLOOR_Y - math.sin(q / 260 * math.pi) * 22 end
            if q > 0 and not self["landed" .. i] then self["landed" .. i] = true; play("LWSGift_Rattle" .. i) end
        end
        local lift = (self.sel == i and 22 or 0) + (hover == i and 8 + 4 * math.sin(t / 120) or 0)
        local frame = 2
        local sw = self.swing[i] and t - self.swing[i] or 9999
        if sw < 420 then frame = ({ 1, 2, 3, 4, 3, 2, 1, 2 })[math.floor(sw / 52) + 1] or 2 end
        local dim = (self.sel and self.sel ~= i) and 0.62 or 1
        if self.sel == i or hover == i then
            local g = self.peeking and { 0.4, 1, 0.9 } or { 1, 0.86, 0.45 }
            self:img(pic("glow"), x - 170, FLOOR_Y - 60 - lift, 340, 300, 0.38 + 0.08 * math.sin(t / 200), g)
        end
        self:img(pic("shadow"), x - 100, FLOOR_Y + 164, 200, 48, y < FLOOR_Y - 100 and 0.3 or 1)
        self:boxAt(i, x, y - lift, BOX, frame, 1, { dim, dim, dim })
        if self.phase == "choose" and drop >= 1 then
            self.hits[#self.hits + 1] = { id = "box", i = i, x = x - 78, y = FLOOR_Y + 20, w = 160, h = 176, enabled = true }
            local s = self.seen[i]
            if s then
                local u = self.peekAt and self.peekAt.i == i and ease((t - self.peekAt.t) / 350) or 1
                local bw, bh = 184 * u, 152 * u
                local by = 236 + 3 * math.sin(t / 420 + i)
                self:img(pic("bubble"), x - bw / 2 + 6, by + 152 - bh, bw, bh)
                if u >= 1 then
                    -- one line only, inside the cloud; its colour is the tier
                    self:img(boxPic(s), x - 26, by + 8, 64, 64)
                    self:line1(R.nameOf(s), x + 6, by + 74, 146, R.TIER[s.t].c, 1, true)
                    if hover == i then self.tip = R.nameOf(s) end
                end
            elseif self.sel == i then
                local ay = FLOOR_Y - 32 + 5 * math.sin(t / 160)
                for k = 0, 5 do self:rect(x - 12 + 2 * k, ay + 4 * k, 24 - 4 * k, 4, 1, 1, 0.85, 0.35) end
            end
        end
    end
    -- title
    self:plate(230, 8, 500, 62, COL.red, { 1, 0.85, 0.45 }, 0.93)
    self:words(self:fitted(T(self.phase == "wait" and "IGUI_LWSGB_Wait" or (self.peeking and "IGUI_LWSGB_PeekTitle" or "IGUI_LWSGB_Title")), 480, self:font(true)), 480, 12, { 1, 0.95, 0.8 }, self:font(true), true)
    self:words(self:fitted(T(self.peeking and "IGUI_LWSGB_PeekHint" or (self.sel and "IGUI_LWSGB_Sure" or "IGUI_LWSGB_Hint")), 484, self:sf()), 480, 44, { 1, 0.86, 0.7 }, self:sf(), true)
    if self.phase ~= "choose" then return end
    -- the odds of one box
    self:plate(10, 84, 178, 134, COL.night, { 0.5, 0.45, 0.7 }, 0.78)
    self:words(self:fitted(T("IGUI_LWSGB_Odds"), 164, self:sf()), 20, 90, { 1, 0.9, 0.6 }, self:sf())
    local yy = 112
    for k = #R.TIERS, 1, -1 do
        local tr = R.TIERS[k]
        self:rect(20, yy + 4, 8, 8, 1, tr.c[1], tr.c[2], tr.c[3])
        local pc = R.percent(tr.id)
        local ps = (pc >= 10 or pc == math.floor(pc)) and string.format("%.0f%%", pc) or string.format("%.1f%%", pc)
        self:words(self:fitted(T("IGUI_LWSGB_TierShort_" .. tr.id), 106, self:sf()), 34, yy, { 0.94, 0.94, 0.96 }, self:sf())
        self:words(ps, 180 - getTextManager():MeasureStringX(self:sf(), ps) / self.sc, yy, tr.c, self:sf())
        yy = yy + 20
    end
    -- buttons
    self:glasses(t)
    if self.sel and not self.peeking then
        self:btn("pick", T("IGUI_LWSGB_Pick"), 370, 560, 220, COL.green, true, T("IGUI_LWSGB_Tip_Pick"))
    end
    self:btn("music", T(W.muted and "IGUI_LWSGB_MusicOff" or "IGUI_LWSGB_MusicOn"), 636, 560, 150, COL.night, true, T("IGUI_LWSGB_Tip_Music"))
    self:btn("close", T("IGUI_LWSGB_Later"), 794, 560, 152, COL.red, true, T("IGUI_LWSGB_Tip_Later"))
    if self.err and t - (self.errAt or 0) < 4000 then
        self:plate(280, 300, 400, 40, COL.red, { 1, 0.6, 0.5 }, 0.95)
        self:words(self:fitted(T(self.err), 384, self:sf()), 480, 311, { 1, 1, 1 }, self:sf(), true)
    end
end

-- the glasses lie on the floor as a picture: click them to put them on
-- (owner: "a picture of the glasses instead of a button")
function W:glasses(t)
    local n, can = self:looksLeft(), self:canPeek()
    local why = n <= 0 and "IGUI_LWSGB_Tip_NoGlasses" or ((self.peeksLeft or 0) <= 0 and "IGUI_LWSGB_Tip_PeekDone" or "IGUI_LWSGB_Tip_Peek")
    local x, y, w = 14, 470, 112
    local mx, my = self:mouse()
    local hot = mx >= x and mx <= x + w and my >= y and my <= y + 112
    local g = getTexture("media/textures/Item_LWSG_PeekGlasses.png") or getTexture("Item_LWSG_PeekGlasses")
    self:img(pic("shadow"), x + 2, y + 78, 108, 26, 0.7)
    if self.peeking then
        self:img(g, x, y, w, w, 0.25)                       -- on your nose now
    elseif can then
        local up = hot and 8 or 3 + 3 * math.sin(t / 380)
        self:img(pic("glow"), x - 34, y - 38, 180, 180, (hot and 0.6 or 0.32) + 0.08 * math.sin(t / 250), { 0.35, 1, 0.88 })
        self:img(g, x - (hot and 5 or 0), y - up - (hot and 5 or 0), w + (hot and 10 or 0), w + (hot and 10 or 0))
        if t % 2600 < 420 then self:img(pic("spark"), x + 70, y + 14 - up, 30, 30, 1 - (t % 2600) / 420) end
    else
        self:img(g, x, y, w, w, 0.55, { 0.35, 0.35, 0.4 })
    end
    -- looks left, one line
    self:plate(x + 6, y + 96, 100, 24, COL.night, can and { 0.4, 0.95, 0.85 } or { 0.4, 0.4, 0.5 }, 0.92)
    self:line1(T("IGUI_LWSGB_Looks", tostring(n)), x + 56, y + 99, 92, can and { 0.75, 1, 0.94 } or { 0.65, 0.65, 0.7 }, 1, true)
    self.hits[#self.hits + 1] = { id = "peek", x = x, y = y, w = w, h = 120, enabled = self.peeking or can }
    if hot then
        self.tip = self.peeking and T("IGUI_LWSGB_PeekStop") or T(why, tostring(R.peekLimit()), tostring(R.glassesUses()))
    end
end

-- the chosen box in the middle: closed, shaking, its light
function W:renderSuspense(t, since)
    local i = self.pickI
    local lift = self.phase == "lift"
    local u = lift and ease(since / W.LIFT_MS) or 1
    local x = 240 * i + (MID.x - 240 * i) * u
    local size = BOX + 120 * u
    local y = FLOOR_Y - 22 + (MID.y - 180 - FLOOR_Y + 22) * u
    if lift then
        for k = 1, 3 do if k ~= i then self:boxAt(k, 240 * k, FLOOR_Y, BOX, 2, 1 - u * 0.75, { 1 - 0.7 * u, 1 - 0.7 * u, 1 - 0.6 * u }) end end
        self:img(pic("glow"), x - 200, y - 40, 400, 400, 0.45, { 1, 0.9, 0.6 })
        self:boxAt(i, x, y, size, 2)
        return
    end
    local pow = clamp(since / W.SUSPENSE_MS, 0, 1)
    local c = self.step > 0 and LIGHT[self.step] or { 0.5, 0.46, 0.42 }
    if self.fizzled and t - self.fizzled < 500 then
        -- the light tries for the next colour and falls back
        local nx = LIGHT[math.min(4, (self.stepTried or 1))]
        if math.floor((t - self.fizzled) / 70) % 2 == 0 then c = nx end
    end
    local beat = 0.5 + 0.5 * math.sin(t / (230 - 150 * pow))
    local gs = 420 + 90 * self.step + 60 * beat
    if self.step > 0 then
        local rs = 420 + 130 * self.step
        self:img(pic("rays" .. (math.floor(t / 70) % 8)), MID.x - rs / 2, MID.y - rs / 2, rs, rs, 0.10 + 0.10 * self.step * (0.6 + 0.4 * beat), c)
    end
    self:img(pic("glow"), MID.x - gs / 2, MID.y - gs / 2, gs, gs, 0.30 + 0.14 * self.step + 0.16 * beat, c)
    -- it hops and shivers, harder and harder
    local amp = 1.5 + 9 * pow * pow
    local jx, jy = rf(-amp, amp), rf(-amp, amp) * 0.6
    local hop = math.abs(math.sin(t / (260 - 120 * pow))) * (4 + 18 * pow)
    local frame = 2 + math.floor(clamp(math.sin(t / (95 - 50 * pow)) * (0.7 + 1.9 * pow), -2, 2) + 0.5)
    local name = tostring(frame)
    if since > W.SUSPENSE_MS - 420 then name = "flat"; hop = 0 end
    self:img(pic("shadow"), MID.x - 160, y + 266, 320, 76, 0.8)
    self:boxAt(i, x + jx, y + jy - hop, size, name)
    self:words(T("IGUI_LWSGB_Shake"), 480, 18, { 1, 0.95, 0.85 }, self:font(true), true, 0.6 + 0.4 * beat)
    if self.result then self:words(T("IGUI_LWSGB_Skip"), 480, 572, { 0.7, 0.7, 0.8 }, self:sf(), true) end
end

function W:renderShow(t, since)
    local b = self:won()
    if not b then return end
    local tier = R.TIER[b.t]
    local c, ord = tier.c, tier.order          -- coal 1 .. legend 5
    local i = self.pickI
    local u = ease(since / 700)
    local beat = 0.5 + 0.5 * math.sin(t / 380)
    -- grandeur grows with the tier
    if ord >= 2 then
        local rs = (440 + 150 * ord) * u
        self:img(pic("rays" .. (math.floor(t / 110) % 8)), 480 - rs / 2, 250 - rs / 2, rs, rs, 0.16 + 0.11 * ord, c)
        if ord >= 4 then
            local r2 = rs * 0.72
            self:img(pic("rays" .. (7 - math.floor(t / 90) % 8)), 480 - r2 / 2, 250 - r2 / 2, r2, r2, 0.5, { 1, 0.85, 0.4 })
        end
        local gs = (300 + 60 * ord + 40 * beat) * u
        self:img(pic("glow"), 480 - gs / 2, 250 - gs / 2, gs, gs, 0.40 + 0.09 * ord, c)
    end
    -- the open box, its lid gone over the edge
    local by = MID.y - 180 + 120 * u
    self:img(pic("shadow"), MID.x - 130, by + 236, 260, 62, 0.8)
    self:img(pic("box" .. self:design(i) .. "_body"), MID.x - 140, by, 280, 280)
    if since < 1100 then
        local q = since / 1100
        self:img(pic("box" .. self:design(i) .. "_lid"), MID.x - 150 + 420 * q, MID.y - 190 - 520 * q + 640 * q * q, 280, 280, 1 - q * 0.5)
    end
    -- the find rises out of it
    local big = b.p == R.BUCK and 240 or (b.t == "coal" and 128 or 160)
    local cy = 262 - (b.p == R.BUCK and 10 or 0) + 6 * math.sin(t / 480)
    local s = big * (0.3 + 0.7 * u)
    local fy = by + 60 + (cy - by - 60) * u
    self:img(boxPic(b), 480 - s / 2, fy - s / 2, s, s, clamp(since / 250, 0, 1))
    if ord >= 3 then
        for k = 1, ord * 3 do
            local a = k * 2.399 + math.floor(t / 900 + k / 7)
            local tw = 0.5 + 0.5 * math.sin(t / 170 + k * 1.7)
            self:img(pic("spark"), 480 + math.cos(a) * (90 + (k * 37) % 90) - 15 * tw, 252 + math.sin(a) * (70 + (k * 23) % 60) - 15 * tw, 30 * tw, 30 * tw, tw, k % 2 == 0 and { 1, 1, 0.85 } or c)
        end
    end
    -- the words
    if since > 350 then
        local a = clamp((since - 350) / 300, 0, 1)
        self:plate(200, 14, 560, 84, { c[1] * 0.28, c[2] * 0.25, c[3] * 0.28 }, c, 0.94 * a)
        self:words(T("IGUI_LWSGB_Tier_" .. b.t), 480, 20, c, UIFont.Medium, true, a)
        self:words(self:fitted(R.nameOf(b), 540, self:font(true)), 480, 42, { 1, 1, 1 }, self:font(true), true, a)
        self:words(self:fitted(T("IGUI_LWSGB_Where_" .. (b.t == "coal" and "coal" or (b.p == R.BUCK and "buck" or "piece"))), 540, self:sf()), 480, 74, { 0.9, 0.88, 0.86 }, self:sf(), true, a)
    end
    if since < 1000 then return end
    -- the bonus: one cookie with every box
    if self.result.cookie then
        local q = ease((since - 1000) / 400)
        self:plate(690, 440, 250, 60, COL.night, { 0.85, 0.6, 0.3 }, 0.9 * q)
        self:img(pic("cookie"), 698, 446, 48, 48, q)
        self:line1(T("IGUI_LWSGB_Cookie"), 754, 459, 178, { 1, 0.88, 0.65 }, q)
    end
    -- buttons
    local left = GC.count(R.BOX)
    local uid = b.p and self:uidOf(b)
    if uid and not self.wore then
        self:btn("wear", T(b.p == R.BUCK and "IGUI_LWSGB_CallBuck" or "IGUI_LWSGB_Wear"), 200, 550, 180, COL.gold, true, T("IGUI_LWSGB_Tip_Wear"))
    end
    self:btn("again", T("IGUI_LWSGB_Again", tostring(left)), 390, 550, 180, COL.green, left > 0, T(left > 0 and "IGUI_LWSGB_Tip_Again" or "IGUI_LWSGB_No_NoBox"))
    self:btn("close", T("IGUI_LWSGB_Close"), 580, 550, 180, COL.red, true)
end
-- the piece just given: the newest of its kind in the wardrobe
function W:uidOf(b)
    local best
    for _, e in ipairs(C.state and C.state.items or {}) do
        if e.p == b.p and (not best or (tonumber(e.uid) or 0) > (tonumber(best) or 0)) then best = e.uid end
    end
    return best
end

function W:render()
    local t = now()
    local since = t - self.at
    self.hits, self.tip = {}, nil
    local ox, oy = self.ox, self.oy
    if self.quake > 0 then
        local q = 1 + self.quake / 130
        self.ox, self.oy = ox + math.floor(rf(-q, q)), oy + math.floor(rf(-q, q))
    end
    local dark = 0
    if self.phase == "lift" then dark = 0.86 * clamp(since / W.LIFT_MS, 0, 1)
    elseif self.phase == "suspense" or self.phase == "show" or self.phase == "error" then dark = self.phase == "show" and 0.80 or 0.88 end
    self:drawRect(0, 0, self.width, self.height, 0.45 + dark * 0.5, 0, 0, 0.02)
    self:room(t, dark)
    if self.phase == "wait" or self.phase == "choose" then self:renderChoose(t, since)
    elseif self.phase == "lift" or self.phase == "suspense" then self:renderSuspense(t, since)
    elseif self.phase == "show" then self:renderShow(t, since)
    else
        self:plate(230, 250, 500, 60, COL.red, { 1, 0.6, 0.5 }, 0.95)
        self:words(self:fitted(T(self.err or "IGUI_LWSGB_No_Failed"), 484, self:sf()), 480, 272, { 1, 1, 1 }, self:sf(), true)
        self:btn("close", T("IGUI_LWSGB_Close"), 390, 330, 180, COL.red, true)
    end
    for _, q in ipairs(self.parts) do
        local k = 1 - q.age / q.ttl
        local s = q.s
        local wv = (q.flip or 0) > 0 and math.abs(math.sin(q.age / 130 + q.flip)) or 1
        self:rect(q.x, q.y, math.max(2, s * wv), s, math.min(1, k * 1.8), q.c[1], q.c[2], q.c[3])
    end
    if self.flash > 0 then self:rect(0, 0, W.VW, W.VH, self.flash * 0.9, 1, 1, 0.96) end
    -- frame round the picture
    for k = 0, 2 do
        local g = 0.75 - 0.2 * k
        self:drawRectBorder(self.ox - 2 * k - 2, self.oy - 2 * k - 2, W.VW * self.sc + 4 * k + 4, W.VH * self.sc + 4 * k + 4, 1, g, g * 0.72, g * 0.35)
        self:drawRectBorder(self.ox - 2 * k - 1, self.oy - 2 * k - 1, W.VW * self.sc + 4 * k + 2, W.VH * self.sc + 4 * k + 2, 1, g, g * 0.72, g * 0.35)
    end
    if self.peeking then
        local mx, my = self:mouse()
        local g = getTexture("Item_LWSG_PeekGlasses") or getTexture("media/textures/Item_LWSG_PeekGlasses.png")
        self:img(g, mx - 32, my - 32, 64, 64)
    end
    if self.tip and not (self.peeking and self.hoverBox) then
        local mx, my = self:mouse()
        local f = self:sf()
        local U = LWSWindow and LWSWindow.U
        local lines = U and U.wrap and U.wrap(self.tip, 300 * self.sc, f) or { self.tip }
        local wdt, lh = 0, getTextManager():getFontHeight(f)
        for _, l in ipairs(lines) do wdt = math.max(wdt, getTextManager():MeasureStringX(f, l)) end
        local vw, vh = (wdt + 20) / self.sc, (#lines * lh + 14) / self.sc
        local x, y = clamp(mx + 14, 4, W.VW - vw - 4), clamp(my - vh - 8, 4, W.VH - vh - 4)
        self:plate(x, y, vw, vh, { 0.05, 0.05, 0.10 }, { 0.8, 0.7, 0.4 }, 0.96)
        for k, l in ipairs(lines) do self:words(l, x + 10 / self.sc, y + (7 + (k - 1) * lh) / self.sc, { 1, 1, 1 }, f) end
    end
    self.ox, self.oy = ox, oy
end

-- ------------------------------------------------------------- input
function W:prerender() end
function W:onMouseMove() return true end
function W:onMouseDown() return true end
function W:onRightMouseDown() return true end
function W:onRightMouseUp()
    if self.phase == "choose" then self.sel, self.peeking = nil, false end
    return true
end
function W:onMouseWheel() return true end
function W:onMouseUp()
    local mx, my = self:mouse()
    if self.phase == "suspense" then if self.result then self.skip = true end; return true end
    for k = #self.hits, 1, -1 do
        local h = self.hits[k]
        if mx >= h.x and mx <= h.x + h.w and my >= h.y and my <= h.y + h.h then
            if h.enabled then self:click(h) end
            return true
        end
    end
    return true
end
function W:click(h)
    if h.id == "box" then self:clickBox(h.i)
    elseif h.id == "pick" then if self.sel then self:pick(self.sel) end
    elseif h.id == "peek" then self.peeking = not self.peeking and self:canPeek(); self.sel = nil
    elseif h.id == "music" then W.toggleMusic()
    elseif h.id == "close" then self:close("button")
    elseif h.id == "again" then
        stop(self.sting)
        self:restart()
    elseif h.id == "wear" then
        local b = self:won()
        local uid = b and self:uidOf(b)
        if uid then
            self.wore = true
            C.wear(LWS.PIECE[b.p].slot, uid)
            play("LWSGift_Pick")
        end
    end
end
function W:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE end
function W:onKeyRelease(key)
    if key ~= Keyboard.KEY_ESCAPE then return end
    if self.peeking then self.peeking = false
    elseif self.phase == "lift" or (self.phase == "suspense" and not self.result) then return
    else self:close("Esc") end
end

return W
