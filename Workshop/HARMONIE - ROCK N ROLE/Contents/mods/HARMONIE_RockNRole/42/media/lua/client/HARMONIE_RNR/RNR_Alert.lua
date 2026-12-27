--============================================================================
-- HARMONIE - ROCK N ROLE 1.17.1: the alarm around the character (client)
--
-- A line at the edge of the screen is easy to miss. What is dangerous also
-- shows where you look: a big arrow beside your character that points at it,
-- with its picture and the distance, red light at that side of the screen
-- and a sound when it begins. Every player switches each of these for
-- themselves, together with the size of the lines (AL.settings).
--
-- A line of RNR_Hud.lua asks for it with a fifth answer:
--   { kind = "danger" | "guide", z = zombie  or  x =, y = (place)  or none,
--     icon = "skull", d = tiles }
--   danger = arrow, light, sound; guide = a gold arrow only; no place = the
--   light on all four sides
-- The panel is one point in the corner that draws outside itself: it can
-- never take a click away from the game.
--============================================================================

require "HARMONIE_RNR/RNR_Hud"
require "HARMONIE_RNR/RNR_Box"
local K = HARMONIE_RNR
local C, FX, WIN, HU, BX = K.Client, K.FX, K.Window, K.Hud, K.Box
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, tex = WIN.fh, WIN.tw, WIN.tex
local S, M, L = WIN.S, WIN.M, WIN.L
K.Alert = K.Alert or {}
local AL = K.Alert
AL.AGAIN = 6000          -- the same alarm sounds again after so long (ms)
AL.RED, AL.GOLD = { 1, 0.20, 0.14 }, { 1, 0.80, 0.36 }
local function LOG(fmt, ...) K.log("Alert", fmt, ...) end

-- ------------------------------------------------------------------ what the player wants
AL.SWITCH = { arrow = "aar", edge = "aed", sound = "asn" }
function AL.on(what) return C.loadPrefs()[AL.SWITCH[what]] ~= "0" end
function AL.flip(what)
    C.setPref(AL.SWITCH[what], AL.on(what) and "0" or "1")
    LOG("%s %s", what, AL.on(what) and "on" or "off")
end

-- ------------------------------------------------------------------ where on the screen
-- the tiles lie turned: east is down right, south is down left
function AL.turn(dx, dy)
    local sx, sy = dx - dy, (dx + dy) / 2
    local n = math.sqrt(sx * sx + sy * sy)
    if n < 0.001 then return nil end
    return sx / n, sy / n
end
function AL.centre(p)
    local x, y
    local ok = pcall(function()
        local zoom = tonumber(call(getCore(), "getZoom", 0)) or 1
        x = isoToScreenX(0, p:getX(), p:getY(), p:getZ()) - getPlayerScreenLeft(0)
        y = isoToScreenY(0, p:getX(), p:getY(), p:getZ()) - getPlayerScreenTop(0) - 50 / math.max(0.25, zoom)
    end)
    if ok and x and y then return x, y end
    -- the character is in the middle unless the view was moved
    return getCore():getScreenWidth() / 2, getCore():getScreenHeight() / 2 - 40
end

local P = ISPanel:derive("HARMONIE_RNR_Alert")
AL.Panel = P
function P:new()
    local o = ISPanel.new(self, 0, 0, 1, 1)
    o.background = false
    o.moveWithMouse = false
    return o
end
function P:prerender() end
function P:onMouseDown() return false end
function P:onMouseUp() return false end
function P:turned(t, cx, cy, hw, hh, ux, uy, a, c)
    -- half width along (ux, uy), half height across it
    local ax, ay, bx, by = ux * hw, uy * hw, -uy * hh, ux * hh
    self.javaObject:DrawTexture(t, cx - ax - bx, cy - ay - by, cx + ax - bx, cy + ay - by, cx + ax + bx, cy + ay + by, cx - ax + bx, cy - ay + by, c[1], c[2], c[3], a)
end
function P:light(sw, sh, ux, uy, a, c)
    local t = tex("al_edge")
    if not t then return end
    local deep = math.floor(math.min(sw, sh) * 0.17)
    for _, q in ipairs({ { deep / 2, sh / 2, 1, 0, sh }, { sw - deep / 2, sh / 2, -1, 0, sh }, { sw / 2, deep / 2, 0, 1, sw }, { sw / 2, sh - deep / 2, 0, -1, sw } }) do
        local share = ux and math.max(0, -(q[3] * ux + q[4] * uy)) or 0.8
        if share > 0.15 then self:turned(t, q[1], q[2], deep / 2, q[5] / 2, q[3], q[4], a * share, c) end
    end
end
function P:render()
    local p = C.me()
    local list = AL.list or {}
    if not p or not self.javaObject or #list == 0 then return end
    local now = K.nowMs()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local size = HU.size().arrow
    local cx, cy, px, py
    local lit = false
    for _, q in ipairs(list) do
        local danger = q.kind == "danger"
        local c = danger and AL.RED or AL.GOLD
        local ux, uy, d = nil, nil, q.d
        if q.z or q.x then
            if not px then px, py = FX.pos(p) end
            local x, y = q.x, q.y
            if q.z then x, y = FX.pos(q.z) end
            if not (q.z and call(q.z, "isDead")) then
                ux, uy = AL.turn(x - px, y - py)
                d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
            end
        end
        -- the nearer, the faster it beats
        local beat = 0.5 + 0.5 * math.sin(now / (d and d < 3 and 75 or 150))
        if not danger then beat = 0.6 end
        if danger and not lit and AL.on("edge") and (ux or not (q.z or q.x)) then
            lit = true
            self:light(sw, sh, ux, uy, 0.35 + 0.45 * beat, c)
        end
        if ux and AL.on("arrow") then
            if not cx then cx, cy = AL.centre(p) end
            local r = size * 1.9 + (danger and 6 * beat or 0)
            local ax, ay = cx + ux * r, cy + uy * r * 0.8
            local t = tex("al_arrow")
            if t then self:turned(t, ax, ay, size / 2, size / 2, ux, uy, 0.65 + 0.35 * beat, c) end
            -- its picture and how far, further out
            local far = r + size * 1.05
            local ix, iy = cx + ux * far, cy + uy * far * 0.8
            local s = math.floor(size * 0.85)
            local k = q.icon and tex("ic_" .. q.icon)
            if k then self:drawTextureScaled(k, ix - s / 2, iy - s / 2, s, s, 1, 1, 1, 1) end
            if d then
                local f = HU.size().font
                local w = string.format("%.0f", math.max(1, d))
                local tx, ty = ix - tw(w, f) / 2, iy + s / 2
                self:drawRect(tx - 5, ty, tw(w, f) + 10, fh(f), 0.7, 0, 0, 0)
                self:drawText(w, tx, ty, c[1], danger and 0.75 or c[2], danger and 0.7 or c[3], 1, f)
            end
        end
    end
end

-- ------------------------------------------------------------------ from the lines: what is an alarm now
AL.rang = AL.rang or {}
function AL.take(lines)
    local list, now = {}, K.nowMs()
    for _, l in ipairs(lines) do
        local q = l.alert
        if q and (q.kind == "danger" or q.kind == "guide") then
            q.ab = l.ab
            if q.kind == "danger" then
                table.insert(list, 1, q)
                -- new, and not only gone for a moment
                if now - (AL.rang[l.ab] or -99999) > AL.AGAIN then
                    if AL.on("sound") and K.Act then K.Act.ui("RNR_Alert") end
                    K.logOnce("alarm:" .. l.ab, "Alert", "alarm of %s (logged once)", l.ab)
                end
                AL.rang[l.ab] = now
            else list[#list + 1] = q end
        end
    end
    AL.list = list
    local want = #list > 0
    if want and not AL.panel then
        local ok, err = pcall(function()
            local p = P:new()
            p:initialise()
            p:addToUIManager()
            if p.backMost then p:backMost() end
            AL.panel = p
        end)
        if not ok then K.logOnce("alarmUi", "Alert", "the alarm was NOT shown: %s", tostring(err)) end
    elseif not want and AL.panel then
        AL.panel:setVisible(false)
        AL.panel:removeFromUIManager()
        AL.panel = nil
    end
end

-- ------------------------------------------------------------------ the settings: change it and see it at once
local V = BX.Class:derive("HARMONIE_RNR_HudSet")
AL.Class = V
function AL.settings()
    if AL.box then return AL.box:close() end
    K.closeWindow()
    local _, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local o = V:new(470, math.min(sh - 40, fh(M) + 32 + WIN.ZONE() * 5 + 20 * 2 + 62 + 44 * 2 + 78 + 150), T("IGUI_RNR_Hs_title"))
    AL.box = o:show()
    -- to the side: the character stays in sight
    o:setX(20)
    HU.demo, HU.at = true, 0
    return o
end
function V:onClose()
    if AL.box == self then AL.box = nil end
    HU.demo, HU.at = nil, 0
end
function V:body(x, y, w, h)
    local function row(n, gap) return math.floor((w - 18 - gap * (n - 1)) / n) end
    local z = WIN.ZONE()
    -- how big
    local ix, iy = self:zone(x, y, w, z + 58, "look", T("IGUI_RNR_Hs_size"), {})
    local now, cw = HU.sizeNo(), row(#HU.SIZES, 6)
    for i = 1, #HU.SIZES do
        local bx = ix + (i - 1) * (cw + 6)
        self:tile(bx, iy, cw, 58, nil, "", { sel = i == now, fn = function() HU.set("hsz", i) end, tip = T("IGUI_RNR_Hs_size_" .. i) })
        local d = 14 + i * 9
        self:icon("skull", bx + (cw - d) / 2, iy + (58 - d) / 2, d)
    end
    y = y + z + 66
    -- how dark behind it
    ix, iy = self:zone(x, y, w, z + 36, "smoke", T("IGUI_RNR_Hs_back"), {})
    cw = row(#HU.BACK, 6)
    for i, a in ipairs(HU.BACK) do
        self:tile(ix + (i - 1) * (cw + 6), iy, cw, 36, nil, a .. "%", { sel = HU.back() == a, fn = function() HU.set("hbg", a) end, tip = T("IGUI_RNR_Hs_back_t") })
    end
    y = y + z + 44
    -- the alarm
    ix, iy = self:zone(x, y, w, z + 44, "warn", T("IGUI_RNR_Hs_alarm"), { tip = T("IGUI_RNR_Hs_alarm_t") })
    for i, q in ipairs({ { "arrow", "way" }, { "edge", "bulb" }, { "sound", "note" }, { "ring", "gauge" } }) do
        local ring = q[1] == "ring"
        local on
        if ring then on = K.Aura and K.Aura.on() else on = AL.on(q[1]) end
        self:iconButton(ix + (i - 1) * 52, iy, 44, q[2], function() if ring then return K.Aura and K.Aura.flip() end; AL.flip(q[1]); if q[1] == "sound" and AL.on("sound") and K.Act then K.Act.ui("RNR_Alert") end end, T("IGUI_RNR_Hs_" .. q[1]) .. "|" .. T(on and "IGUI_RNR_Hs_isOn" or "IGUI_RNR_Hs_isOff"), { on = on, off = not on })
    end
    self:button(ix + 216, iy + 6, T("IGUI_RNR_Hs_place"), HU.home, { w = w - 18 - 216, h = 32, icon = "ic_pin", tip = T("IGUI_RNR_Hs_place_t") })
    y = y + z + 52
    -- where the lines stand: nine places; dragging puts them anywhere
    ix, iy = self:zone(x, y, w, z + 70, "pin", T("IGUI_RNR_Hs_where"), { tip = T("IGUI_RNR_Hs_place_t") })
    local pr = C.loadPrefs()
    local hx, hy = tonumber(pr.hx) or 0.5, tonumber(pr.hy) or 0.8
    for r, py in ipairs({ 0.1, 0.45, 0.8 }) do
        for c, px in ipairs({ 0.02, 0.5, 0.98 }) do
            local bx, by = ix + (c - 1) * 54, iy + (r - 1) * 23
            local sel = math.abs(hx - px) < 0.01 and math.abs(hy - py) < 0.01
            self:rect(bx, by, 50, 20, 1, sel and COL.gold or self:over(bx, by, 50, 20) and COL.line or COL.gap)
            self:frame(bx, by, 50, 20, 1, COL.line)
            self:hit(bx, by, 50, 20, function() HU.put(px, py) end, T("IGUI_RNR_Hs_where_t"), true)
        end
    end
    self:para(T("IGUI_RNR_Hs_place_t"), ix + 172, iy + 4, w - 18 - 176, COL.dim, S, 4)
    y = y + z + 78
    -- which lines: a picture each
    ix, iy = self:zone(x, y, w, self.height - y - 10, "list", T("IGUI_RNR_Hs_lines"), { tip = T("IGUI_RNR_Hs_lines_t") })
    local d, p = 40, C.me()
    local n = math.max(1, math.floor((w - 18 + 6) / (d + 6)))
    for i, q in ipairs(HU.known()) do
        local a, off = K.ABILITY[q.ab], HU.hidden(q.ab)
        local bx, by = ix + ((i - 1) % n) * (d + 6), iy + math.floor((i - 1) / n) * (d + 6)
        local have = K.has(p, q.ab)
        self:rect(bx, by, d, d, 1, COL.gap)
        self:pic(WIN.artOf(a), bx + 2, by + 2, d - 4, d - 4, have and not off and 1 or 0.35)
        self:frame(bx, by, d, d, 1, off and COL.line or COL.gold)
        if off then self:icon("no", bx + d * 0.45, by + d * 0.45, d * 0.55) end
        self:hit(bx, by, d, d, function() HU.hide(q.ab, not off) end, C.abilityName(q.ab) .. "|" .. T(off and "IGUI_RNR_Hs_isOff" or "IGUI_RNR_Hs_isOn") .. (have and "" or "|" .. T("IGUI_RNR_Hs_notYet")), true)
    end
end

return AL
