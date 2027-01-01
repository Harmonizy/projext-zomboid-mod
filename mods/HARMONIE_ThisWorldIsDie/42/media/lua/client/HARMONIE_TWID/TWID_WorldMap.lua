--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.9: the colony on the game's own map (client)
--
-- Owner 2026-12-25: "a sign of the colony for everybody who opens the
-- vanilla map". Drawn over the M map (and the small one, where the game has
-- it) after the game itself: nothing is written into the player's map, so
-- it moves with the colony and leaves nothing behind when it is removed.
-- When the colony is outside the visible part, the sign waits at the edge.
--============================================================================

require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C, call = K.Client, K.call
K.WorldMap = K.WorldMap or {}
local WM = K.WorldMap
local function LOG(fmt, ...) K.log("WorldMap", fmt, ...) end
WM.wrapped = WM.wrapped or {}

function WM.draw(map, small)
    if not map.mapAPI then return false end
    for _, c in ipairs(C.colonies()) do WM.sign(map, small, c) end
    for _, m in ipairs(K.Party and K.Party.spots() or {}) do WM.mate(map, small, m) end
    return true
end
-- somebody of the party: a dot and the name (the small map: only the dot)
function WM.mate(map, small, m)
    local x, y = map.mapAPI:worldToUIX(m.x, m.y), map.mapAPI:worldToUIY(m.x, m.y)
    local w, h, c = map:getWidth(), map:getHeight(), K.Party.COL
    if x < 4 or y < 4 or x > w - 4 or y > h - 4 then return end
    map:drawRect(x - 5, y - 5, 10, 10, 0.95, 0.03, 0.04, 0.04)
    map:drawRect(x - 3, y - 3, 6, 6, 1, c[1], c[2], c[3])
    if small then return end
    local tm, f = getTextManager(), UIFont.Small
    local tw, th = tm:MeasureStringX(f, m.n), tm:getFontHeight(f)
    local tx, ty = K.clamp(x - tw / 2, 6, math.max(6, w - tw - 6)), y + 9
    if ty + th > h - 4 then ty = y - 11 - th end
    map:drawRect(tx - 5, ty, tw + 10, th + 2, 0.86, 0.05, 0.08, 0.06)
    map:drawText(m.n, tx, ty + 1, c[1], c[2], c[3], 1, f)
end
function WM.sign(map, small, c)
    local api = map.mapAPI
    local ox, oy = 0, 0
    -- the small map: its part inside a frame has its own numbers, the same for both calls
    local x, y = api:worldToUIX(c.x, c.y) + ox, api:worldToUIY(c.x, c.y) + oy
    local w, h = map:getWidth(), map:getHeight()
    local size = small and 16 or 32
    local half = size / 2
    local px, py = K.clamp(x, half + 4, w - half - 4), K.clamp(y, half + 4, h - half - 4)
    local out = px ~= x or py ~= y
    -- the border, where it is big enough to be seen
    if not small then
        local pts = {}
        for i, q in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
            local bx, by = c.x + q[1] * c.w / 2, c.y + q[2] * c.h / 2
            pts[i] = { api:worldToUIX(bx, by), api:worldToUIY(bx, by) }
        end
        for i = 1, 4 do
            local a, b = pts[i], pts[i < 4 and i + 1 or 1]
            local len = K.dist(a[1], a[2], b[1], b[2])
            if len > 12 and len < 4000 then
                for d = 0, len, 8 do
                    local dx, dy = a[1] + (b[1] - a[1]) * d / len, a[2] + (b[2] - a[2]) * d / len
                    if dx > 0 and dy > 0 and dx < w and dy < h then map:drawRect(dx - 1, dy - 1, 3, 3, 0.9, 0.16, 0.52, 0.30) end
                end
            end
        end
    end
    map:drawRect(px - half - 3, py - half - 3, size + 6, size + 6, 0.92, 0.05, 0.08, 0.06)
    map:drawRectBorder(px - half - 3, py - half - 3, size + 6, size + 6, 1, 0.52, 0.86, 0.46)
    if WM.tex == nil then WM.tex = getTexture("media/textures/HARMONIE_TWID/ic_house.png") or false end
    if WM.tex then map:drawTextureScaled(WM.tex, px - half, py - half, size, size, out and 0.6 or 1, 0.62, 1, 0.56) end
    if small then return end
    local s, f = c.name, UIFont.Small
    local tm = getTextManager()
    local tw, th = tm:MeasureStringX(f, s), tm:getFontHeight(f)
    local ty = py + half + 6
    if ty + th > h - 4 then ty = py - half - 8 - th end
    local tx = K.clamp(px - tw / 2, 6, math.max(6, w - tw - 6))
    map:drawRect(tx - 5, ty, tw + 10, th + 2, 0.86, 0.05, 0.08, 0.06)
    map:drawText(s, tx, ty + 1, 0.80, 1, 0.74, 1, f)
end
function WM.wrap(name, small, why)
    local class = _G[name]
    if WM.wrapped[name] or type(class) ~= "table" or type(class.render) ~= "function" then return end
    WM.wrapped[name] = true
    local orig = class.render
    class.render = function(self, ...)
        orig(self, ...)
        if (tonumber(self.playerNum) or 0) ~= 0 then return end
        local ok, err = pcall(WM.draw, self, small)
        if not ok then K.logOnce("draw" .. name, "WorldMap", "the sign on %s FAILED: %s", name, tostring(err)) end
    end
    LOG("%s shows the colony (%s)", name, why)
end
function WM.start(why)
    WM.wrap("ISWorldMap", false, why)
    WM.wrap("ISMiniMapInner", true, why)
end
WM.start("loading")
if Events and Events.OnGameStart then Events.OnGameStart.Add(function() WM.start("game start") end) end

return WM
