--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: the player's own map and the way to a place (client)
--
--   Route Memory       a dotted line where you ran; from you to the mouse: how
--                      far, and how long at the pace you really run
--   Recon Report       zombies you saw, and how long ago
--   Wildlife Map, Hunting Ground, Alarm System, Geological Survey
--                      pictures and rings; the words when the mouse is on one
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
local ROUTE = "courier.route_memory"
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
    MK.way(map, api, at, W, H)
end
-- from here to the mouse: tiles in a straight line, and the time at your own running pace
function MK.way(map, api, at, W, H)
    local p = C.me()
    if not p or not K.has(p, ROUTE) or not api.uiToWorldX then return end
    local mx, my = call(map, "getMouseX") or -1, call(map, "getMouseY") or -1
    if mx < 0 or my < 0 or mx > W or my > H then return end
    local wx, wy = api:uiToWorldX(mx, my), api:uiToWorldY(mx, my)
    local x, y = FX.pos(p)
    if not wx or not wy then return end
    local d = math.sqrt((wx - x) ^ 2 + (wy - y) ^ 2)
    local s = T("IGUI_RNR_Map_way", string.format("%.0f", d))
    if MK.pace then s = s .. "  " .. T("IGUI_RNR_Map_time", string.format("%d:%02d", math.floor(d / MK.pace / 60), math.floor(d / MK.pace % 60))) end
    local w = tw(s) + 20
    map:drawRect(W - w - 18, 18, w, fh(S) + 10, 0.85, COL.dark[1], COL.dark[2], COL.dark[3])
    map:drawText(s, W - w - 8, 23, COL.gold[1], COL.gold[2], COL.gold[3], 1, S)
end
-- once a second: how fast this player really runs (tiles in a second)
function MK.measure()
    local now, p = K.nowMs(), C.me()
    if now - (MK.paceAt or 0) < 1000 then return end
    local sec = (now - (MK.paceAt or now)) / 1000
    MK.paceAt = now
    if not p or not C.st or not K.has(p, ROUTE) then MK.px = nil; return end
    local x, y = FX.pos(p)
    local run = FX.fast(p) and FX.onFoot(p)
    if run and MK.px and sec > 0 and sec < 3 then
        local v = math.sqrt((x - MK.px) ^ 2 + (y - MK.py) ^ 2) / sec
        if v > 1 and v < 20 then MK.pace = MK.pace and MK.pace * 0.8 + v * 0.2 or v end
    end
    MK.px, MK.py = run and x or nil, y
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

MK.wrap("loading")
if Events then
    if Events.OnGameStart then Events.OnGameStart.Add(function() MK.wrap("game start") end) end
    if Events.OnTick then Events.OnTick.Add(function() MK.measure() end) end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then MK.r, MK.z, MK.m, MK.px, MK.pace = nil, nil, nil, nil, nil end end) end
end

return MK
