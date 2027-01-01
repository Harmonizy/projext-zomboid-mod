--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.9: where the others of the party are (client)
--
-- The server tells it once a second ("mates", S.matesTick): name, place on the
-- map, and what that place is. Shown in the small window of the trip, on the
-- Party tab, on both maps, and as a small arrow at the edge of the screen for
-- everybody who is near but not on the screen.
--============================================================================

require "HARMONIE_TWID/TWID_Loading"
local K = HARMONIE_TWID
local C, T = K.Client, K.T
K.Party = K.Party or {}
local PA = K.Party
PA.NEAR = 120          -- tiles: farther away there is no arrow
PA.ARROWS = 8          -- the nearest ones
PA.LINES = 5
PA.COL = { 0.45, 0.86, 1 }
local S = UIFont.Small
local function LOG(fmt, ...) K.log("Party", fmt, ...) end

function C.H.mates(a) PA.list, PA.at = a.l or {}, K.nowMs() end
-- everybody else of the party who is online; nothing when the news is old
function PA.mates()
    if not PA.list or K.nowMs() - (PA.at or 0) > 6000 or not C.st or not C.st.party then return {} end
    return PA.list
end
function PA.of(name)
    for _, m in ipairs(PA.mates()) do if m.n == name then return m end end
    return nil
end
-- the place in words
function PA.where(m)
    if m.w == "area" or m.w == "colony" then return tostring(m.a) end
    return T("IGUI_TWID_Mate_" .. (m.w == "travel" and "travel" or "out"))
end
-- once every frame is enough: the person itself, when the game shows it here, moves smoothly
function PA.spots()
    local now = K.nowMs()
    if PA.seen and now - PA.seenAt < 15 then return PA.seen end
    local l = {}
    for _, m in ipairs(PA.mates()) do
        if m.w ~= "travel" then
            local x, y, z = m.x, m.y, m.z
            local o = C.find(m.n)
            if o and K.dist(o:getX(), o:getY(), x, y) < 40 then x, y, z = o:getX(), o:getY(), o:getZ() end
            l[#l + 1] = { n = m.n, x = x, y = y, z = z }
        end
    end
    PA.seen, PA.seenAt = l, now
    return l
end
-- for the small window (TWID_Loading, LO.lines)
function PA.lines()
    local out, l = {}, PA.mates()
    if C.load then return out end
    for i, m in ipairs(l) do
        if i > PA.LINES then out[#out + 1] = { T("IGUI_TWID_Mate_more", tostring(#l - PA.LINES)), 0.62, 0.72, 0.76 }; break end
        out[#out + 1] = { m.n .. ": " .. PA.where(m), PA.COL[1], PA.COL[2], PA.COL[3] }
    end
    return out
end

-- ------------------------------------------------------------------ arrows at the edge of the screen
local A = ISPanel:derive("HARMONIE_TWID_Party")
function A:words(s, x, y)
    for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do self:drawText(s, x + o[1], y + o[2], 0, 0, 0, 0.8, S) end
    self:drawText(s, x, y, PA.COL[1], PA.COL[2], PA.COL[3], 1, S)
end
-- a small triangle of squares, its point at x, y; ux, uy = where it points
function A:arrow(x, y, ux, uy)
    for pass = 1, 2 do
        local big = pass == 1 and 2 or 0
        for i = 0, 22, 2 do
            local half = i * 0.34
            for j = -half, half, 2 do
                local px, py = x - ux * i - uy * j, y - uy * i + ux * j
                if pass == 1 then self:drawRect(px - 1 - big, py - 1 - big, 3 + big * 2, 3 + big * 2, 0.55, 0, 0, 0)
                else self:drawRect(px - 1, py - 1, 3, 3, 1, PA.COL[1], PA.COL[2], PA.COL[3]) end
            end
        end
    end
end
function A:draw()
    if K.Loading.instance or (K.Window and K.Window.instance) or C.load or not isoToScreenX then return end
    local p = C.me()
    if not p then return end
    local near = {}
    local x0, y0 = p:getX(), p:getY()
    for _, m in ipairs(PA.spots()) do
        local d = K.dist(x0, y0, m.x, m.y)
        if d <= PA.NEAR then near[#near + 1] = { m = m, d = d } end
    end
    if #near == 0 then return end
    table.sort(near, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.m.n < b.m.n end)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local cx, cy, edge = sw / 2, sh / 2, 34
    local tm = getTextManager()
    local th = tm:getFontHeight(S)
    for i = 1, math.min(#near, PA.ARROWS) do
        local m = near[i].m
        -- the middle of the body, not the feet
        local x, y = isoToScreenX(0, m.x, m.y, m.z), isoToScreenY(0, m.x, m.y, m.z + 0.3)
        if x < 0 or y < 0 or x > sw or y > sh then
            local dx, dy = x - cx, y - cy
            local k = math.min((cx - edge) / math.max(0.01, math.abs(dx)), (cy - edge) / math.max(0.01, math.abs(dy)))
            local len = math.sqrt(dx * dx + dy * dy)
            local ax, ay, ux, uy = cx + dx * k, cy + dy * k, dx / len, dy / len
            self:arrow(ax, ay, ux, uy)
            local s = m.n .. "  " .. string.format("%.0f", near[i].d)
            local tw = tm:MeasureStringX(S, s)
            -- the words stand behind the arrow, towards the middle
            local tx = K.clamp(ax - ux * (32 + tw / 2) - tw / 2, 6, sw - tw - 6)
            local ty = K.clamp(ay - uy * (32 + th / 2) - th / 2, 6, sh - th - 6)
            self:words(s, tx, ty)
        end
    end
end
function A:render()
    if self.broken then return end
    local ok, err = pcall(self.draw, self)
    if not ok then self.broken = true; LOG("DRAW ERROR: %s", tostring(err)) end
end
function PA.show()
    if PA.panel then PA.panel:removeFromUIManager() end
    local w = A:new(0, 0, 1, 1)
    w.background, w.moveWithMouse = false, false
    w:initialise()
    w:addToUIManager()
    if w.javaObject and w.javaObject.setConsumeMouseEvents then w.javaObject:setConsumeMouseEvents(false) end
    PA.panel = w
end
if Events and Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then PA.list = nil; PA.show() end end) end

return PA
