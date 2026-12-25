--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: the player's own map and the way to a place (client)
--
--   Route Memory       a dotted line where you ran
--   Recon Report       zombies you saw, and how long ago
--   Trail Memory, Predict Movement, Hunting Ground, Geological Survey
--                      pictures and rings; the words when the mouse is on one
--   Delivery Contract  a flag, an arrow on the ground and the time left
-- Only this player sees them. Asked for when the map opens, not all the time.
--============================================================================

require "HARMONIE_RNR/RNR_Hud"
local K = HARMONIE_RNR
local C, FX, WIN, HU = K.Client, K.FX, K.Window, K.Hud
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw = WIN.fh, WIN.tw
local S = WIN.S
K.Marks = K.Marks or {}
local MK = K.Marks
local DEAL = "courier.delivery_contract"
local function LOG(fmt, ...) K.log("Marks", fmt, ...) end

C.H.marks = function(args)
    MK.r, MK.z, MK.m, MK.ago, MK.agoAt = args.r, args.z, args.m, tonumber(args.ago) or 0, K.worldHours()
end

-- ------------------------------------------------------------------ recon: what this player sees at this moment
C.H.recon = function(args)
    local p = C.me()
    if not p then return end
    local out, most = {}, tonumber(args.most) or 60
    for _, q in ipairs(FX.zombies(p, tonumber(args.range) or 45)) do
        local sq = call(q.z, "getCurrentSquare")
        if #out < most and sq and call(sq, "isCanSee", 0) then
            local x, y = FX.pos(q.z)
            out[#out + 1] = { math.floor(x), math.floor(y) }
        end
    end
    C.send("recon", { list = out })
end

-- ------------------------------------------------------------------ the map
local function dot(map, x, y, n, c, a) map:drawRect(math.floor(x - n / 2), math.floor(y - n / 2), n, n, a or 1, c[1], c[2], c[3]) end
-- a picture on the map: ring (r tiles), symbol, the way it went, how many
local function mark(map, at, q, W, H)
    local x, y = at(q.x + 0.5, q.y + 0.5)
    local a = K.ABILITY[q.ab]
    local c = a and K.PROFS[a.prof].rgb or COL.gold
    if q.r then
        local ex = at(q.x + 0.5 + q.r, q.y + 0.5)
        local rad = math.abs(ex - x)
        local n = math.max(12, math.min(72, math.floor(rad / 2)))
        for i = 1, n do
            local w = i / n * math.pi * 2
            local px, py = x + math.cos(w) * rad, y + math.sin(w) * rad
            if px > 0 and py > 0 and px < W and py < H then dot(map, px, py, 3, c, 0.95) end
        end
    end
    if x < 0 or y < 0 or x > W or y > H then return nil end
    local t = WIN.tex(tostring(q.ic) .. "_s")
    local d = 22
    map:drawRect(math.floor(x - d / 2) - 2, math.floor(y - d / 2) - 2, d + 4, d + 4, 0.80, COL.dark[1], COL.dark[2], COL.dark[3])
    local al = q.ago and not q.r and math.max(0.45, 1 - q.ago / 100) or 1
    if t then map:drawTextureScaled(t, math.floor(x - d / 2), math.floor(y - d / 2), d, d, al, 1, 1, 1) end
    local kt = q.k and q.ic == "ic_trail" and WIN.tex(K.Nature.icon(q.k) .. "_s")
    if kt then map:drawTextureScaled(kt, math.floor(x + d / 2) + 2, math.floor(y - d / 2), 16, 16, al, 1, 1, 1) end
    local wt = q.way and WIN.tex("ic_to_" .. q.way .. "_s")
    if wt then map:drawTextureScaled(wt, math.floor(x + d / 2) + 2, math.floor(y - d / 2) + 14, 14, 14, al, 1, 1, 1) end
    if (tonumber(q.n) or 0) > 1 then map:drawText("x" .. q.n, x + d / 2 + 4, y - fh(S) / 2, COL.dark[1], COL.dark[2], COL.dark[3], 1, S) end
    local mx, my = call(map, "getMouseX") or -99, call(map, "getMouseY") or -99
    if math.abs(mx - x) <= d / 2 + 2 and math.abs(my - y) <= d / 2 + 2 then
        local s = C.abilityName(q.ab)
        if q.k then s = s .. ": " .. T("IGUI_RNR_An_" .. (K.Nature.kind(q.k) or "other")) .. ((tonumber(q.n) or 0) > 1 and " x" .. q.n or "") end
        if q.way then s = s .. ", " .. T("IGUI_RNR_Way_" .. q.way) end
        if q.ago then s = s .. ", " .. T("IGUI_RNR_Map_hour", string.format("%.0f", q.ago)) end
        return s, x, y
    end
end
function MK.draw(map)
    local api = map.mapAPI
    if not api or not C.st then return end
    local now = K.nowMs()
    if now - (MK.seenAt or 0) > 3000 then C.send("marks", {}) end      -- just opened
    MK.seenAt = now
    local at = function(x, y) return api:worldToUIX(x, y), api:worldToUIY(x, y) end
    local W, H = map.width, map.height
    if MK.r and #MK.r > 0 then
        local lx, ly, wx, wy
        for _, q in ipairs(MK.r) do
            local x, y = at(q[1], q[2])
            -- a new run starts far from the last point: no line across the map
            if lx and (q[1] - wx) ^ 2 + (q[2] - wy) ^ 2 < 1600 then
                local n = math.min(60, math.floor(math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2) / 7))
                for i = 1, n - 1 do
                    local px, py = lx + (x - lx) * i / n, ly + (y - ly) * i / n
                    if px > 0 and py > 0 and px < W and py < H then dot(map, px, py, 2, { 0.45, 0.36, 0.95 }, 0.9) end
                end
            end
            if x > 0 and y > 0 and x < W and y < H then dot(map, x, y, 5, { 0.30, 0.22, 0.80 }) end
            lx, ly, wx, wy = x, y, q[1], q[2]
        end
    end
    if MK.z and #MK.z > 0 then
        for _, q in ipairs(MK.z) do
            local x, y = at(q[1] + 0.5, q[2] + 0.5)
            if x > 0 and y > 0 and x < W and y < H then dot(map, x, y, 7, { 0.10, 0.05, 0.05 }); dot(map, x, y, 5, { 0.90, 0.16, 0.14 }) end
        end
        local h = MK.ago + math.max(0, K.worldHours() - (MK.agoAt or 0))
        local s = T("IGUI_RNR_Map_recon", tostring(#MK.z), h < 1 and T("IGUI_RNR_Map_min", string.format("%.0f", h * 60)) or T("IGUI_RNR_Map_hour", string.format("%.0f", h)))
        map:drawRect(18, 18, tw(s) + 20, fh(S) + 10, 0.85, COL.dark[1], COL.dark[2], COL.dark[3])
        map:drawText(s, 28, 23, 0.98, 0.62, 0.56, 1, S)
    end
    local s, sx, sy
    for _, q in ipairs(MK.m or {}) do
        local a, b, c = mark(map, at, q, W, H)
        if a then s, sx, sy = a, b, c end
    end
    if s then
        local bw = tw(s) + 16
        sx = math.min(sx + 18, W - bw - 6)
        map:drawRect(sx, sy + 16, bw, fh(S) + 8, 0.95, COL.dark[1], COL.dark[2], COL.dark[3])
        map:drawText(s, sx + 8, sy + 20, COL.gold[1], COL.gold[2], COL.gold[3], 1, S)
    end
    local d = MK.deal
    if d then
        local x, y = at(d.x, d.y)
        if x > 0 and y > 0 and x < W and y < H then
            map:drawRect(x - 1, y - 18, 3, 19, 1, 0.1, 0.1, 0.1)
            map:drawRect(x + 2, y - 18, 14, 10, 1, COL.gold[1], COL.gold[2], COL.gold[3])
            map:drawText(T("IGUI_RNR_Map_deal"), x + 20, y - 22, 0.15, 0.10, 0.05, 1, S)
        end
    end
end
function MK.wrap(why)
    if MK.wrapped or type(ISWorldMap) ~= "table" or type(ISWorldMap.render) ~= "function" then return end
    MK.wrapped = true
    local orig = ISWorldMap.render
    ISWorldMap.render = function(self, ...)
        orig(self, ...)
        if (tonumber(self.playerNum) or 0) ~= 0 then return end
        local ok, err = pcall(MK.draw, self)
        if not ok then K.logOnce("map", "Marks", "the map marks FAILED: %s", tostring(err)) end
    end
    LOG("the map shows this player's marks (%s)", why)
end

-- ------------------------------------------------------------------ the contract
function MK.arrow(on)
    if MK.pointer then pcall(function() MK.pointer:remove() end); MK.pointer = nil end
    if not on or not getWorldMarkers then return end
    local m = getWorldMarkers()
    if m and m.addPlayerHomingPoint then
        local ok, q = pcall(function() return m:addPlayerHomingPoint(C.me(), on.x, on.y, COL.gold[1], COL.gold[2], COL.gold[3], 1) end)
        if ok then MK.pointer = q end
    end
end
C.H.deal = function(args)
    MK.deal = args.x and { x = tonumber(args.x), y = tonumber(args.y), till = K.nowMs() + (tonumber(args.ms) or 0) } or nil
    MK.arrow(MK.deal)
    LOG(MK.deal and "a delivery to %d, %d" or "no delivery any more", args.x or 0, args.y or 0)
end
HU.add(DEAL, 2, function(p)
    local d = MK.deal
    if not d then return nil end
    local left = (d.till - K.nowMs()) / 1000
    if left <= -3 then C.H.deal({}); return nil end
    local x, y = FX.pos(p)
    left = math.max(0, left)
    local tiles, time = string.format("%.0f", math.sqrt((x - d.x) ^ 2 + (y - d.y) ^ 2)), string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60))
    local dx, dy = d.x - x, d.y - y
    return tiles .. "   " .. time, left < 60 and COL.bad or COL.gold, { "gift", "to_" .. K.Nature.way(dx, dy) }, T("IGUI_RNR_Hud_deal", tiles, time)
end)

MK.wrap("loading")
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() MK.wrap("game start") end) end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then MK.r, MK.z, MK.m = nil, nil, nil; MK.deal = nil; MK.arrow(nil) end end) end
end

return MK
