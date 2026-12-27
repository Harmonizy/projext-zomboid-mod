--============================================================================
-- HARMONIE - ROCK N ROLE 1.18.0: how far it reaches, and what others do to you (client)
--
--   AU.show(ability, ring, args)   a border on the ground around who used it
--   AU.preview(ability)            the same, thin, while the mouse is on its slot
--   C.H.got / gotOff               somebody's ability reached you: its picture,
--                                  who it is from and how long it lasts
-- A tile is wider than high on the screen, so the border is an ellipse; three
-- places asked from the game are enough to know every point of it. One panel
-- of one point draws all of it: it never takes a click from the game.
--============================================================================

require "HARMONIE_RNR/RNR_Alert"
require "HARMONIE_RNR/RNR_Act"
local K = HARMONIE_RNR
local C, FX, WIN, AL, AC, SL = K.Client, K.FX, K.Window, K.Alert, K.Act, K.Slots
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, tex = WIN.fh, WIN.tw, WIN.tex
local S, M = WIN.S, WIN.M
K.Aura = K.Aura or {}
local AU = K.Aura
AU.PARTS = 48            -- pieces of a border
AU.ONCE = 6000           -- how long something that is over at once stays to be read (ms)
AU.rings, AU.got = AU.rings or {}, AU.got or {}
local function LOG(fmt, ...) K.log("Aura", fmt, ...) end
local function rgb(abId)
    local a = K.ABILITY[abId]
    return a and K.PROFS[a.prof].rgb or COL.gold
end

-- ------------------------------------------------------------------ borders
function AU.on() return C.loadPrefs().arn ~= "0" end
function AU.flip()
    C.setPref("arn", AU.on() and "0" or "1")
    LOG("borders on the ground %s", AU.on() and "on" or "off")
end
function AU.show(abId, ring, args)
    local r = ring and tonumber(ring.r)
    if not r or r <= 0 then return end
    local now = K.nowMs()
    AU.rings[tostring(args.who or "me") .. ":" .. abId] = { ab = abId, r = r, hold = ring.hold == true, at = now, till = now + math.max(1500, tonumber(ring.ms) or 3000),
        x = tonumber(args.x) or 0, y = tonumber(args.y) or 0, z = tonumber(args.z) or 0, who = args.who, by = args.by }
    AU.sync()
end
function AU.preview(abId)
    if not FX.ringOf(abId) then return end
    AU.pre = { ab = abId, at = K.nowMs() }
    AU.sync()
end
-- where it is now: with its owner, or where it was laid
local function place(q)
    if q.hold then return q.x, q.y, q.z end
    local p = C.me()
    if q.who then p = getPlayerByOnlineID and getPlayerByOnlineID(q.who) or nil end
    if p and not call(p, "isDead") then q.x, q.y, q.z = FX.pos(p) end
    return q.x, q.y, q.z
end
-- the middle and what one tile east and one tile south are on the screen
local function screen(x, y, z)
    local ok, cx, cy, ex, ey, sx, sy = pcall(function()
        local l, t = getPlayerScreenLeft(0), getPlayerScreenTop(0)
        local a, b = isoToScreenX(0, x, y, z) - l, isoToScreenY(0, x, y, z) - t
        return a, b, (isoToScreenX(0, x + 10, y, z) - l - a) / 10, (isoToScreenY(0, x + 10, y, z) - t - b) / 10, (isoToScreenX(0, x, y + 10, z) - l - a) / 10, (isoToScreenY(0, x, y + 10, z) - t - b) / 10
    end)
    if ok then return cx, cy, ex, ey, sx, sy end
    K.logOnce("iso", "Aura", "the border could not be placed: %s", tostring(cx))
    return nil
end
-- the points of a border are worked out once
local COS, SIN = {}, {}
for i = 0, AU.PARTS do COS[i], SIN[i] = math.cos(2 * math.pi * i / AU.PARTS), math.sin(2 * math.pi * i / AU.PARTS) end

local P = ISPanel:derive("HARMONIE_RNR_Aura")
AU.Panel = P
function P:new()
    local o = ISPanel.new(self, 0, 0, 1, 1)
    o.background = false
    o.moveWithMouse = false
    return o
end
function P:prerender() end
function P:onMouseDown() return false end
function P:onMouseUp() return false end
function P:ring(x, y, z, r, a, c)
    local t = tex("al_ring")
    local cx, cy, ex, ey, sx, sy = screen(x, y, z)
    if not t or not cx then return end
    local inner = r - math.min(1.1, r * 0.3)
    local ax, ay, bx, by           -- the outer and the inner point before
    for i = 0, AU.PARTS do
        local u, v = COS[i], SIN[i]
        local dx, dy = u * ex + v * sx, u * ey + v * sy
        local ox, oy, ix, iy = cx + dx * r, cy + dy * r, cx + dx * inner, cy + dy * inner
        -- the picture is clear at its top and bright at its lower edge: that is the border
        if i > 0 then self.javaObject:DrawTexture(t, bx, by, ix, iy, ox, oy, ax, ay, c[1], c[2], c[3], a) end
        ax, ay, bx, by = ox, oy, ix, iy
    end
end
function P:rings(now, z0)
    for k, q in pairs(AU.rings) do
        if now >= q.till then AU.rings[k] = nil
        else
            local x, y, z = place(q)
            if math.floor(z) == z0 then
                -- it opens, stays, beats faster in its last three seconds
                local grow = math.min(1, (now - q.at) / 260)
                local left = q.till - now
                local a = 0.74 + 0.16 * math.sin(now / (left < 3000 and 90 or 320))
                self:ring(x, y, z, q.r * (0.35 + 0.65 * grow), a * math.min(1, left / 500), rgb(q.ab))
            end
        end
    end
    local v = AU.pre
    if v and now - v.at < 250 then
        local p = C.me()
        local q = FX.ringOf(v.ab)
        local x, y, z = FX.pos(p)
        local ok, r = pcall(q.r, p)
        if ok and tonumber(r) then self:ring(x, y, z, r, 0.5, rgb(v.ab)) end
    elseif v then AU.pre = nil end
end

-- ------------------------------------------------------------------ what reached you
C.H.got = function(args)
    local a = K.ABILITY[tostring(args.ab)]
    if not a then return end
    local now, ms = K.nowMs(), tonumber(args.ms)
    for i = #AU.got, 1, -1 do if AU.got[i].ab == a.id then table.remove(AU.got, i) end end
    table.insert(AU.got, 1, { ab = a.id, from = tostring(args.from or "?"), at = now, till = now + (ms or AU.ONCE), lasts = ms ~= nil, all = ms or AU.ONCE,
        say = args.key and K.Box.line(args.key, { args.a1 }) or T("IGUI_RNR_Got_from", tostring(args.from or "?")) })
    while #AU.got > 5 do table.remove(AU.got) end
    AC.ui("RNR_Got")
    LOG("%s of %s reached you%s", a.id, tostring(args.from), ms and string.format(" for %.0f s", ms / 1000) or "")
    AU.sync()
end
C.H.gotOff = function(args)
    for i = #AU.got, 1, -1 do if AU.got[i].ab == args.ab then AU.got[i].till = math.min(AU.got[i].till, K.nowMs() + 400) end end
end
function P:cards(now)
    local sw = getCore():getScreenWidth()
    local h, y = 48, math.floor(getCore():getScreenHeight() * 0.17)
    for i = #AU.got, 1, -1 do if now >= AU.got[i].till then table.remove(AU.got, i) end end
    for _, q in ipairs(AU.got) do
        local a, c, age, left = K.ABILITY[q.ab], rgb(q.ab), now - q.at, q.till - now
        local name = C.abilityName(q.ab)
        local time = q.lasts and tostring(math.ceil(left / 1000)) or ""
        local w = math.floor(math.max(tw(name, M) + (time ~= "" and tw(time, M) + 18 or 0), tw(q.say)) + h + 22)
        local x = math.floor((sw - w) / 2)
        local show = math.min(1, age / 180) * math.min(1, left / 350)
        self:drawRect(x, y, w, h, 0.90 * show, COL.dark[1], COL.dark[2], COL.dark[3])
        -- it lights up when it comes
        local lit = math.max(0, 1 - age / 1400)
        self:drawRect(x, y, w, h, (0.12 + 0.45 * lit) * show, c[1], c[2], c[3])
        self:drawRectBorder(x, y, w, h, show, c[1], c[2], c[3])
        local t = tex(WIN.artOf(a) .. "_m")
        if t then self:drawTextureScaled(t, x + 4, y + 4, h - 8, h - 8, show, 1, 1, 1) end
        self:drawText(name, x + h + 4, y + 4, c[1], c[2], c[3], show, M)
        self:drawText(q.say, x + h + 4, y + h - fh(S) - 6, 1, 1, 1, show, S)
        if time ~= "" then self:drawText(time, x + w - tw(time, M) - 8, y + 4, 1, 1, 1, show, M) end
        self:drawRect(x + 1, y + h - 3, (w - 2) * math.max(0, math.min(1, left / q.all)), 2, show, c[1], c[2], c[3])
        y = y + h + 5
    end
    -- and your own character shines for a moment
    local q = AU.got[1]
    if q and now - q.at < 900 then
        local x, y2, z = FX.pos(C.me())
        self:ring(x, y2, z, 0.4 + 1.1 * (now - q.at) / 900, 1 - (now - q.at) / 900, rgb(q.ab))
    end
end
function P:render()
    local p = C.me()
    if not p or not self.javaObject then return end
    local now = K.nowMs()
    if AU.on() then
        local _, _, z = FX.pos(p)
        self:rings(now, math.floor(z))
    else AU.rings, AU.pre = {}, nil end
    self:cards(now)
end
function AU.sync()
    local want = #AU.got > 0 or AU.pre ~= nil or K.countOf(AU.rings) > 0
    if want and not AU.panel then
        local ok, err = pcall(function()
            local p = P:new()
            p:initialise()
            p:addToUIManager()
            AU.panel = p
        end)
        K.logOnce("panel", "Aura", ok and "borders and received effects can be drawn (logged once)" or "borders were NOT shown: %s", tostring(err))
    elseif not want and AU.panel then
        AU.panel:setVisible(false)
        AU.panel:removeFromUIManager()
        AU.panel = nil
    end
end
function AU.clear() AU.rings, AU.got, AU.pre = {}, {}, nil; AU.sync() end
if Events then
    if Events.OnTick then Events.OnTick.Add(function()
        if not AU.panel or K.nowMs() < (AU.at or 0) then return end
        AU.at = K.nowMs() + 500
        if AU.pre and K.nowMs() - AU.pre.at > 250 then AU.pre = nil end
        AU.sync()
    end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then AU.clear() end end) end
end

return AU
