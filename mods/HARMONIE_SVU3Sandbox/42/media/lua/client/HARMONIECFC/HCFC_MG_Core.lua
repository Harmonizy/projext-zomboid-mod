--[[
    HARMONIE - Car for Crash 2.1: minigame core (client).

    Shared pieces of the "interactive mechanic simulator":
      * palette (industrial; a colour-blind variant) and quality grades;
      * player preferences (colour-blind, reduced motion, volume, tutorials
        seen) kept in Zomboid/Lua/HARMONIE_CFC_Minigame.ini;
      * textures from media/ui/HCFC (cached; a missing one is logged once and
        drawn as a plain shape);
      * sounds (tools/gen_cfc_sounds.py): one-shots and "keep" loops that play
        only while the interaction goes on;
      * workshop registry: HCFCMG.JOBS[job] = function(game) -> stages.
    Stage lifecycle (driven by HCFCGame): build -> enter -> update / draw /
    panel / input ... -> done or fail -> dispose.
]]--

require "HARMONIECFC/HCFC_Data"
require "HARMONIECFC/HCFC_Session"
require "HARMONIECFC/HCFC_MG_SoundLengths"

HCFCMG = HCFCMG or {}
local M = HCFCMG
local H = HCFC

M.JOBS = M.JOBS or {}
M.PREFS_FILE = "HARMONIE_CFC_Minigame.ini"

function M.now() return getTimestampMs and getTimestampMs() or 0 end
function M.clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
function M.lerp(a, b, f) return a + (b - a) * f end
function M.rnd(a, b) return a + (ZombRandFloat and ZombRandFloat(0, 1) or 0.5) * (b - a) end
function M.irnd(n) return (ZombRand and ZombRand(n) or 0) end
-- Kahlua has math.atan2; plain Lua 5.3+ (the mock tests) has math.atan(y, x)
M.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
function M.dist(x1, y1, x2, y2) local dx, dy = x2 - x1, y2 - y1; return math.sqrt(dx * dx + dy * dy) end
function M.T(key, ...)
    local ok, s = pcall(getText, key, ...)
    return ok and s or key
end
-- distance from point to segment and the 0..1 position on it
function M.segDist(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local l2 = dx * dx + dy * dy
    local f = 0
    if l2 > 0 then f = M.clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0, 1) end
    local qx, qy = ax + dx * f, ay + dy * f
    return M.dist(px, py, qx, qy), f
end
-- signed smallest angle difference (radians)
function M.angDiff(a, b)
    local d = a - b
    while d > math.pi do d = d - 2 * math.pi end
    while d < -math.pi do d = d + 2 * math.pi end
    return d
end

-- a stage object from its prototype
function M.new(proto, t)
    t = t or {}
    return setmetatable(t, { __index = proto })
end

-- ------------------------------------------------------------ paths (lists of {x, y} in pixels)
function M.pathScale(norm, W, H)
    local out = {}
    for i, p in ipairs(norm) do out[i] = { p[1] * W, p[2] * H } end
    return out
end
function M.pathLen(pts)
    local L = 0
    for i = 1, #pts - 1 do L = L + M.dist(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]) end
    return L
end
-- point at length s along the path -> x, y
function M.pathAt(pts, s)
    if s <= 0 then return pts[1][1], pts[1][2] end
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        local l = M.dist(a[1], a[2], b[1], b[2])
        if s <= l then
            local f = l > 0 and s / l or 0
            return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
        end
        s = s - l
    end
    local p = pts[#pts]
    return p[1], p[2]
end
-- nearest point of the path -> distance, length along the path
function M.pathProject(pts, x, y)
    local best, bestS, acc = 1e9, 0, 0
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        local d, f = M.segDist(x, y, a[1], a[2], b[1], b[2])
        local l = M.dist(a[1], a[2], b[1], b[2])
        if d < best then best, bestS = d, acc + f * l end
        acc = acc + l
    end
    return best, bestS
end

-- ------------------------------------------------------------ palette
local function hex(s)
    return { tonumber(s:sub(2, 3), 16) / 255, tonumber(s:sub(4, 5), 16) / 255, tonumber(s:sub(6, 7), 16) / 255 }
end
M.BASE = {
    bg = hex("#101419"), panel = hex("#1A222B"), surface = hex("#26333F"), steel = hex("#536575"),
    primary = hex("#6D9DB8"), hi = hex("#80C7E8"), text = hex("#E5EDF4"), dim = hex("#91A0AD"),
    good = hex("#76C893"), warn = hex("#E5B567"), bad = hex("#D96161"), heat = hex("#FF9745"),
    black = { 0, 0, 0 }, white = { 1, 1, 1 }, copper = hex("#C9844A"), rust = hex("#8C4A1F"),
}
-- colour-blind: blue / yellow / orange instead of green / red (Okabe-Ito)
M.CB = { good = hex("#56B4E9"), warn = hex("#F0E442"), bad = hex("#E69F00"), heat = hex("#D55E00") }
M.C = {}
function M.applyPalette()
    for k, v in pairs(M.BASE) do M.C[k] = v end
    if M.prefs.cb then for k, v in pairs(M.CB) do M.C[k] = v end end
end

-- ------------------------------------------------------------ quality
M.GRADES = { { 98, "Masterwork" }, { 90, "Excellent" }, { 75, "Good" }, { 60, "Acceptable" }, { 0, "Poor" } }
function M.grade(q)
    q = tonumber(q) or 0
    for _, g in ipairs(M.GRADES) do if q >= g[1] then return g[2] end end
    return "Poor"
end

-- ------------------------------------------------------------ preferences
M.prefs = M.prefs or { cb = false, calm = false, vol = 100, tut = {} }
function M.loadPrefs()
    if M.prefsLoaded then return end
    M.prefsLoaded = true
    if getFileReader then
        local ok, reader = pcall(getFileReader, M.PREFS_FILE, true)
        if ok and reader then
            pcall(function()
                local line = reader:readLine()
                while line do
                    local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)")
                    if k == "cb" then M.prefs.cb = v == "1"
                    elseif k == "calm" then M.prefs.calm = v == "1"
                    elseif k == "vol" then M.prefs.vol = M.clamp(math.floor(tonumber(v) or 100), 0, 100)
                    elseif k and k:sub(1, 4) == "tut_" then M.prefs.tut[k:sub(5)] = v == "1" end
                    line = reader:readLine()
                end
            end)
            pcall(function() reader:close() end)
        end
    end
    M.applyPalette()
end
function M.savePrefs()
    M.applyPalette()
    if not getFileWriter then return end
    local ok, w = pcall(getFileWriter, M.PREFS_FILE, true, false)
    if not ok or not w then H.log("could not write %s", M.PREFS_FILE); return end
    pcall(function()
        w:write("cb=" .. (M.prefs.cb and "1" or "0") .. "\n")
        w:write("calm=" .. (M.prefs.calm and "1" or "0") .. "\n")
        w:write("vol=" .. tostring(M.prefs.vol) .. "\n")
        for id, seen in pairs(M.prefs.tut) do if seen then w:write("tut_" .. id .. "=1\n") end end
    end)
    pcall(function() w:close() end)
end
M.applyPalette()

-- ------------------------------------------------------------ textures
M.texCache = M.texCache or {}
function M.tex(name)
    local t = M.texCache[name]
    if t == nil then
        local ok, tex = pcall(getTexture, "media/ui/HCFC/" .. name .. ".png")
        t = (ok and tex) or false
        M.texCache[name] = t
        if not t then H.logOnce("mgtex:" .. name, "minigame texture %s missing (drawn as a plain shape)", name) end
    end
    return t or nil
end
M.BOLT_FRAMES, M.SCREW_FRAMES = {}, {}
for i = 0, 11 do M.BOLT_FRAMES[i] = string.format("bolt_%02d", i) end
for i = 0, 5 do M.SCREW_FRAMES[i] = "screw_" .. i end
-- frame name for a hex head at angle (radians)
function M.boltFrame(a)
    local deg = math.deg(a) % 60
    return M.BOLT_FRAMES[math.floor(deg / 5) % 12]
end
function M.screwFrame(a)
    local deg = math.deg(a) % 180
    return M.SCREW_FRAMES[math.floor(deg / 30) % 6]
end

-- ------------------------------------------------------------ sound
function M.soundOn() return H.mgOpt("MinigameSound", true) and (M.prefs.vol or 100) > 0 end
function M.play(name)
    if not name or not M.soundOn() then return end
    local v = M.prefs.vol or 100
    local best, bestD = 100, 1000
    for _, lvl in ipairs(HCFC_SOUND_LEVELS or { 100 }) do
        local d = math.abs(lvl - v)
        if d < bestD then best, bestD = lvl, d end
    end
    local full = "HCFC_" .. name .. (best ~= 100 and ("_v" .. best) or "")
    local sm = getSoundManager and getSoundManager()
    if sm and sm.playUISound then
        local ok, err = pcall(sm.playUISound, sm, full)
        if not ok then H.logOnce("mgsnd:" .. full, "could not play %s: %s", full, tostring(err)) end
    end
end
-- call every frame while the interaction lasts; stops by itself when not called
function M.keep(state, name)
    local t = M.now()
    if t >= (state[name] or 0) then
        M.play(name)
        local len = (HCFC_SOUND_LENGTH or {})["HCFC_" .. name] or 200
        state[name] = t + math.max(60, len - 20)
    end
end

-- ------------------------------------------------------------ difficulty / skill
-- complexity 0 (tier I) .. 4 (tier V) x the sandbox multiplier; electrical and
-- coating stay at 0 unless MinigameScaleFlatJobs is on
M.FLAT = { circuit = true, coat = true }
function M.complexity(job, tier)
    if M.FLAT[job] and not H.mgOpt("MinigameScaleFlatJobs", false) then return 0 end
    local mult = M.clamp(H.mgOpt("MinigameDifficulty", 1.0), 0.25, 3)
    return M.clamp(((tonumber(tier) or 1) - 1) * mult, 0, 6)
end
-- 0..1: sandbox strength x how far the skill is above the job's need
function M.assist(player, job, tier)
    local pct = M.clamp(H.mgOpt("MinigameSkillAssist", 50), 0, 100) / 100
    local j = H.JOBS[job]
    if not j or pct <= 0 then return 0 end
    local lvl = player and H.perk(player, j.skill) or 0
    local need = H.jobLevel(job, tier)
    return pct * M.clamp((lvl - need + 1) / 5, 0, 1)
end

return M
