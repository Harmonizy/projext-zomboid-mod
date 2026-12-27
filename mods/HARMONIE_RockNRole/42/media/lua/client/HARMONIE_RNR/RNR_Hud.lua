--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: short lines on the screen (client)
--
-- What an open ability has to say right now: a zombie behind you, rounds in
-- the magazines, how far your steps are heard ... one line each, with the
-- ability's own picture. Nothing to say = nothing on the screen.
-- Drag it anywhere to move it (not while aiming), click it for size, darkness,
-- which lines, its place and the alarm (RNR_Alert.lua). Looked up a few times a second, drawn from memory.
--   HU.add(ability, order, fn(p) -> text, colour, icons, tip, alert)   nil = no line
--   alert = { kind = "danger" | "guide", ... } also shows around the character
--   icons = { "an_deer", "to_NW" } before the text; tip = the long words,
--   shown while the mouse is on the line. Pictures first, few words.
--============================================================================

require "HARMONIE_RNR/RNR_Slots"
require "HARMONIE_RNR/RNR_Kit"
local K = HARMONIE_RNR
local C, FX, WIN = K.Client, K.FX, K.Window
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, tex = WIN.fh, WIN.tw, WIN.tex
local S, M, L = WIN.S, WIN.M, WIN.L
K.Hud = K.Hud or {}
local HU = K.Hud
HU.LIST = HU.LIST or {}
HU.num = HU.num or {}           -- numbers the server sent: [ability] = n
HU.EVERY, HU.GRIP = 300, 7
local function LOG(fmt, ...) K.log("Hud", fmt, ...) end

-- free = icon: a line that needs no ability (a meal somebody made for you)
function HU.add(abId, order, fn, free)
    for _, q in ipairs(HU.LIST) do if q.ab == abId then q.fn, q.order = fn, order; return end end
    HU.LIST[#HU.LIST + 1] = { ab = abId, order = order, fn = fn, free = free }
    table.sort(HU.LIST, function(a, b) return a.order < b.order end)
end
C.H.num = function(args) if args.ab then HU.num[args.ab] = tonumber(args.n) or 0 end; HU.at = 0 end
function HU.off() return C.loadPrefs().hud == "0" end
function HU.toggle()
    C.setPref("hud", HU.off() and "1" or "0")
    HU.at = 0
end

-- size, darkness, which lines: kept on this computer
HU.SIZES = { { font = S, row = 22, icon = 20, arrow = 40 }, { font = M, row = 36, icon = 32, arrow = 56 }, { font = L, row = 48, icon = 44, arrow = 74 }, { font = L, row = 64, icon = 60, arrow = 96 } }
HU.BACK = { 0, 35, 62, 90 }
function HU.sizeNo() return math.max(1, math.min(#HU.SIZES, math.floor(tonumber(C.loadPrefs().hsz) or 1))) end
function HU.size() return HU.SIZES[HU.sizeNo()] end
function HU.back() return tonumber(C.loadPrefs().hbg) or 62 end
function HU.set(k, v)
    C.setPref(k, tostring(v))
    HU.at = 0
    LOG("%s = %s", k, tostring(v))
end
-- back to the middle, lower part of the screen
function HU.home()
    C.setPref("hx", "0.5")
    C.setPref("hy", "0.8")
    if HU.panel then HU.panel.replace = true end
end
-- one of nine places: x, y as parts of the screen
function HU.put(x, y)
    C.setPref("hx", tostring(x))
    C.setPref("hy", tostring(y))
    LOG("the lines stand at %s, %s", tostring(x), tostring(y))
    if HU.panel then HU.panel.replace = true end
end
function HU.hidden(abId) return ("," .. (C.loadPrefs().hno or "") .. ","):find("," .. abId .. ",", 1, true) ~= nil end
function HU.hide(abId, off)
    local out = {}
    for w in (C.loadPrefs().hno or ""):gmatch("[^,]+") do if w ~= abId then out[#out + 1] = w end end
    if off then out[#out + 1] = abId end
    HU.set("hno", table.concat(out, ","))
end
-- the lines that belong to an ability there is
function HU.known()
    local out = {}
    for _, q in ipairs(HU.LIST) do if K.ABILITY[q.ab] then out[#out + 1] = q end end
    return out
end

-- ------------------------------------------------------------------ the lines now
function HU.look(p)
    local out = {}
    for _, q in ipairs(HU.LIST) do
        local asMoodle = K.Moodles ~= nil and K.Moodles.has ~= nil and K.Moodles.has(q.ab)       -- a buff: in the game's own row
        if not asMoodle and (q.free or K.has(p, q.ab)) and not HU.hidden(q.ab) then
            local ok, text, col, ics, tip, alert = pcall(q.fn, p)
            if ok and text then
                local a = K.ABILITY[q.ab]
                out[#out + 1] = { ab = q.ab, text = tostring(text), c = col or COL.text, art = a and WIN.artOf(a) or q.free, ics = ics or {}, tip = tip, alert = alert, name = a and C.abilityName(q.ab) or nil }
            elseif not ok then K.logOnce("hud:" .. q.ab, "Hud", "%s FAILED: %s", q.ab, tostring(text)) end
        end
    end
    -- the settings are open: two examples, so that every change is seen
    if HU.demo then
        local x, y = FX.pos(p)
        local fx, fy = tonumber(call(p, "getForwardDirectionX")) or 0, tonumber(call(p, "getForwardDirectionY")) or 1
        if fx == 0 and fy == 0 then fy = 1 end
        out = { { ab = "security_guard.alertness", text = "4", c = COL.bad, art = WIN.artOf(K.ABILITY["security_guard.alertness"]), ics = { "skull", "warn" }, tip = T("IGUI_RNR_Hs_demo"),
            alert = { kind = "danger", x = x - fx * 4, y = y - fy * 4, icon = "skull" } },
            { ab = "scout.noise_awareness", text = "6", c = COL.text, art = WIN.artOf(K.ABILITY["scout.noise_awareness"]), ics = { "steps" }, tip = T("IGUI_RNR_Hs_demo") } }
    end
    -- a line that just came lights up for a moment
    local now, seen = K.nowMs(), {}
    for _, l in ipairs(out) do
        local b = HU.born[l.ab]
        if not b or now - b.last > 3000 then b = { at = now } end
        b.last = now
        seen[l.ab], l.born = b, b.at
    end
    for ab, b in pairs(HU.born) do if not seen[ab] and now - b.last <= 3000 then seen[ab] = b end end
    HU.born = seen
    return out
end
HU.born = HU.born or {}

local P = ISPanel:derive("HARMONIE_RNR_Hud")
HU.Panel = P
function P:new()
    local o = ISPanel.new(self, 0, 0, 200, 30)
    o.background = false
    o.moveWithMouse = false
    return o
end
function P:place()
    local pr = C.loadPrefs()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    self.sw, self.sh = sw, sh
    local fx, fy = tonumber(pr.hx) or 0.5, tonumber(pr.hy) or 0.80
    self:setX(math.floor(math.max(0, math.min(1, fx)) * math.max(1, sw - self.width)))
    self:setY(math.floor(math.max(0, math.min(1, fy)) * math.max(1, sh - self.height)))
end
function P:prerender()
    if self.drag then return end
    local lines, w = HU.lines or {}, 60
    local z = HU.size()
    local rh = math.max(z.row, fh(z.font) + 4)
    for _, l in ipairs(lines) do w = math.max(w, (l.text ~= "" and tw(l.text, z.font) + 10 or 4) + 15 + (#l.ics + 1) * (z.icon + 4)) end
    if w ~= self.width or #lines * rh + 4 ~= self.height or getCore():getScreenWidth() ~= self.sw or getCore():getScreenHeight() ~= self.sh or self.replace then
        self.replace = nil
        self:setWidth(w)
        self:setHeight(#lines * rh + 4)
        self:place()
    end
end
function P:render()
    local z = HU.size()
    local rh, d = math.max(z.row, fh(z.font) + 4), z.icon
    local now = K.nowMs()
    self:drawRect(0, 0, self.width, self.height, HU.back() / 100, COL.dark[1], COL.dark[2], COL.dark[3])
    local over = self.drag or self:isMouseOver()
    self:drawRect(0, 0, over and HU.GRIP or 3, self.height, 1, COL.gold[1], COL.gold[2], COL.gold[3])
    if over then self:drawRectBorder(0, 0, self.width, self.height, 1, COL.gold[1], COL.gold[2], COL.gold[3]) end
    for i, l in ipairs(HU.lines or {}) do
        local y = 2 + (i - 1) * rh
        -- danger beats in its colour, a new line lights up once
        local danger = l.alert and (l.alert.kind == "danger" or l.alert.kind == "row")
        local a = danger and 0.22 + 0.28 * (0.5 + 0.5 * math.sin(now / 150)) or math.max(0, 0.4 * (1 - (now - (l.born or 0)) / 1200))
        if a > 0.01 then
            self:drawRect(8, y, self.width - 9, rh - 1, a, l.c[1], l.c[2], l.c[3])
            self:drawRectBorder(8, y, self.width - 9, rh - 1, danger and 1 or math.min(1, a * 1.6), l.c[1], l.c[2], l.c[3])
        end
        local small = d <= 24 and "_s" or ""
        local t = l.art and tex(l.art .. small)
        if t then self:drawTextureScaled(t, 11, y + (rh - d) / 2, d, d, 1, 1, 1, 1) end
        local x = 11 + d + 4
        for _, ic in ipairs(l.ics) do
            local k = tex("ic_" .. tostring(ic):gsub("^ic_", "") .. small)
            if k then self:drawTextureScaled(k, x, y + (rh - d) / 2, d, d, 1, 1, 1, 1) end
            x = x + d + 4
        end
        -- on its own colour the words are white
        local c = danger and COL.white or l.c
        self:drawText(l.text, x + 2, y + (rh - fh(z.font)) / 2, c[1], c[2], c[3], 1, z.font)
    end
    -- the long words, beside the line
    if self.drag or not self:isMouseOver() then return end
    local l = (HU.lines or {})[math.floor((self:getMouseY() - 2) / rh) + 1]
    if not l or not (l.tip or l.name) then return end
    local ls = WIN.wrap((l.name or "") .. (l.tip and (l.name and "|" or "") .. l.tip or ""), 320, S)
    local w, lh = 0, fh(S) + 1
    for _, s in ipairs(ls) do w = math.max(w, tw(s)) end
    local x = self:getX() + self.width + w + 24 < (self.sw or 1920) and self.width + 6 or -w - 22
    local y = math.min(0, (self.sh or 1080) - self:getY() - #ls * lh - 14)
    self:drawRect(x, y, w + 16, #ls * lh + 10, 0.95, COL.dark[1], COL.dark[2], COL.dark[3])
    self:drawRectBorder(x, y, w + 16, #ls * lh + 10, 1, COL.gold[1], COL.gold[2], COL.gold[3])
    for i, s in ipairs(ls) do
        local c = i == 1 and COL.gold or COL.text
        self:drawText(s, x + 8, y + 5 + (i - 1) * lh, c[1], c[2], c[3], 1, S)
    end
end
-- the whole panel can be held; while aiming every click belongs to the game
function P:onMouseDown(x, y)
    if call(C.me(), "isAiming") == true then return false end
    self.down, self.drag, self.moved = true, true, 0
    self:setCapture(true)
    return true
end
function P:onMouseMove(dx, dy)
    if not self.drag then return false end
    self.moved = (self.moved or 0) + math.abs(dx) + math.abs(dy)
    self:setX(math.max(0, math.min((self.sw or 1920) - self.width, self:getX() + dx)))
    self:setY(math.max(0, math.min((self.sh or 1080) - self.height, self:getY() + dy)))
end
function P:onMouseMoveOutside(dx, dy) return self:onMouseMove(dx, dy) end
function P:onMouseUp(x, y)
    if not self.drag then return false end
    self:setCapture(false)
    self.down, self.drag = nil, nil
    -- hardly moved: a click, the settings
    if (self.moved or 0) < 5 then
        self.replace = true
        if K.Alert then K.Alert.settings() end
        return true
    end
    C.setPref("hx", string.format("%.4f", self:getX() / math.max(1, (self.sw or 1920) - self.width)))
    C.setPref("hy", string.format("%.4f", self:getY() / math.max(1, (self.sh or 1080) - self.height)))
    LOG("the lines were moved to %.0f, %.0f", self:getX(), self:getY())
    return true
end
function P:onMouseUpOutside(x, y) return self:onMouseUp(x, y) end

function HU.sync()
    local want = #(HU.lines or {}) > 0
    if want and not HU.panel then
        local ok, err = pcall(function()
            local p = P:new()
            p:initialise()
            p:addToUIManager()
            HU.panel = p
        end)
        K.logOnce("hud", "Hud", ok and "lines are on the screen (logged once)" or "the lines were NOT shown: %s", tostring(err))
    elseif not want and HU.panel and not HU.panel.drag then
        HU.panel:setVisible(false)
        HU.panel:removeFromUIManager()
        HU.panel = nil
    end
end
function HU.tick()
    local now = K.nowMs()
    if now < (HU.at or 0) then return end
    HU.at = now + HU.EVERY
    local p = C.me()
    if not C.st or not p or call(p, "isDead") or (HU.off() and not HU.demo) or not K.on("AbilityEffects") then HU.lines = {}
    else HU.lines = HU.look(p) end
    HU.sync()
    if K.Alert then K.Alert.take(HU.lines) end
end

-- ------------------------------------------------------------------ 03 Alertness: behind, nearer than before, nothing in between
local GUARD = "security_guard.alertness"
HU.add(GUARD, 1, function(p)
    local J = K.Guard.WATCH
    local was, now, best = HU.behind or {}, {}, nil
    for _, q in ipairs(FX.zombies(p, J.range)) do
        if q.front < J.behind then
            local id = tostring(q.z)
            now[id] = q.d
            if not best and (q.d < 2.5 or (was[id] and q.d < was[id] - 0.05) or (was[id] and HU.warned == id)) and call(p, "CanSee", q.z) then best = q; HU.warned = id end
        end
    end
    HU.behind = now
    if not best then HU.warned = nil; return nil end
    local d = string.format("%.0f", math.max(1, best.d))
    return "! " .. d, COL.bad, { "skull", "warn" }, T("IGUI_RNR_Hud_behind", d), { kind = "danger", z = best.z, icon = "skull" }
end)

-- ------------------------------------------------------------------ 04 Magazine Awareness, 05 Ballistics Check
-- the bags are walked every two seconds, only with a gun in hand
function HU.mags(p, kind)
    local now = K.nowMs()
    if HU.magKind == kind and now < (HU.magAt or 0) then return HU.magList end
    HU.magKind, HU.magAt = kind, now + 2000
    local list = {}
    local function walk(c, depth)
        local items = call(c, "getItems")
        for i = 0, (tonumber(call(items, "size")) or 0) - 1 do
            local it = items:get(i)
            if it and call(it, "getFullType") == kind then list[#list + 1] = tonumber(call(it, "getCurrentAmmoCount")) or 0
            elseif it and depth < 2 and instanceof(it, "InventoryContainer") then walk(call(it, "getInventory"), depth + 1) end
        end
    end
    walk(call(p, "getInventory"), 0)
    table.sort(list, function(a, b) return a > b end)
    HU.magList = list
    return list
end
HU.add("assault.magazine_awareness", 4, function(p)
    local gun = FX.gun(p)
    local kind = gun and call(gun, "getMagazineType")
    if not kind then return nil end
    kind = tostring(kind)
    if not kind:find(".", 1, true) then kind = "Base." .. kind end
    local list = HU.mags(p, kind)
    if #list == 0 then return "0", COL.bad, { "ban" }, T("IGUI_RNR_Hud_noMags"), { kind = "row" } end
    local s = {}
    for i = 1, math.min(6, #list) do s[i] = tostring(list[i]) end
    if #list > 6 then s[7] = "+" .. (#list - 6) end
    return table.concat(s, "  "), list[1] > 0 and COL.text or COL.bad, nil, T("IGUI_RNR_Hud_mags", table.concat(s, "  "))
end)
-- the reach of this gun, and the nearest zombie in front
HU.add("gunner.ballistics_check", 3, function(p)
    local gun = FX.gun(p)
    if not gun then return nil end
    local near, far = K.Gunner.reach(p, gun)
    if far <= 0 then return nil end
    local reach = string.format("%.0f-%.0f", near, far)
    for _, q in ipairs(FX.zombies(p, math.min(30, far + 8))) do
        if q.front > 0.7 and call(p, "CanSee", q.z) then
            local d, ok = string.format("%.0f", q.d), q.d >= near and q.d <= far
            return d .. "   " .. reach, ok and COL.good or COL.bad, { "aim", ok and "yes" or "no" }, T(ok and "IGUI_RNR_Hud_inReach" or (q.d < near and "IGUI_RNR_Hud_tooNear" or "IGUI_RNR_Hud_tooFar"), d, reach)
        end
    end
    return reach, COL.text, { "aim" }, T("IGUI_RNR_Hud_reach", reach)
end)

-- ------------------------------------------------------------------ 21 Noise Awareness: the game's own calculation of a step
-- loudness of the kind of step x 1.4 x traits x shoes x skills, x 10 = tiles, half in a room
local STEP = { sneak = 0.25, walk = 0.5, run = 0.75, sprint = 1 }
function HU.noise(p)
    if not FX.onFoot(p) or not call(p, "isPlayerMoving") then return 0 end
    local sneak = call(p, "isSneaking") == true
    local v = (sneak and STEP.sneak or (call(p, "isSprinting") and STEP.sprint or (call(p, "isRunning") and STEP.run or STEP.walk))) * 1.4
    if CharacterTrait then
        if CharacterTrait.GRACEFUL and call(p, "hasTrait", CharacterTrait.GRACEFUL) then v = v * 0.6 end
        if CharacterTrait.CLUMSY and call(p, "hasTrait", CharacterTrait.CLUMSY) then v = v * 1.2 end
    end
    if ItemBodyLocation and ItemBodyLocation.SHOES and p.getWornItem and not call(p, "getWornItem", ItemBodyLocation.SHOES) then v = v * 0.5 end
    v = v * (tonumber(call(p, "getLightfootMod")) or 1) * (2 - (tonumber(call(p, "getNimbleMod")) or 1))
    if sneak then v = v * (tonumber(call(p, "getSneakSpotMod")) or 1) end
    local r = math.ceil(v * 10)
    if call(call(p, "getCurrentSquare"), "getRoom") then r = math.ceil(r * 0.5) end
    return math.max(0, r)
end
HU.add("scout.noise_awareness", 5, function(p)
    local r = HU.noise(p)
    if r <= 0 then return nil end
    return tostring(r), r <= 3 and COL.good or (r <= 6 and COL.text or COL.bad), { "steps" }, T("IGUI_RNR_Hud_noise", tostring(r))
end)

-- ------------------------------------------------------------------ 22 Blind Spot: the nearest zombie in front
HU.add("assassin.blind_spot", 2, function(p)
    for _, q in ipairs(FX.zombies(p, 10)) do
        if q.front > 0.5 and call(p, "CanSee", q.z) then
            if FX.hunts(q.z, p) then return "!", COL.bad, { "skull", "eye" }, T("IGUI_RNR_Hud_seen"), { kind = "row" } end
            local back = FX.faces(q.z, p) < K.Assassin.BEHIND
            return "", COL.good, { "skull", back and "yes" or "wait" }, T(back and "IGUI_RNR_Hud_back" or "IGUI_RNR_Hud_unseen")
        end
    end
    return nil
end)

-- ------------------------------------------------------------------ 19 Emergency Sense: only while you bleed
HU.add("paramedic.emergency_sense", 1, function(p)
    local n = 0
    for _, w in ipairs(FX.bleeding(p)) do if not call(w.part, "bandaged") then n = n + 1 end end
    return n > 0 and tostring(n) or nil, COL.bad, { "health", "warn" }, T("IGUI_RNR_Hud_bleed", tostring(n)), { kind = "danger" }
end)

-- ------------------------------------------------------------------ numbers the server sends
local function number(abId, order, key, runs, ic, form)
    HU.add(abId, order, function(p)
        local n = HU.num[abId] or 0
        if n <= 0 or (runs and not K.runs(p, abId)) then return nil end
        n = string.format("%.0f", n)
        return string.format(form, n), COL.gold, { ic }, T(key, n)
    end)
end
number("assassin.quick_recovery", 6, "IGUI_RNR_Hud_quick", false, "energy", "+")
number("blade_instructor.flowing_cuts", 6, "IGUI_RNR_Hud_flow", false, "sword", "+%s%%")
number("blade_instructor.blade_rhythm", 7, "IGUI_RNR_Hud_rhythm", false, "sword", "!")
number("assassin.chain_execution", 6, "IGUI_RNR_Hud_chain", true, "skull", "%s")

-- ------------------------------------------------------------------ 33 Fire Assessment: the nearest burning square
function HU.fire(p)
    local R = K.Rescue.RANGE
    local cell = getCell and getCell()
    local x, y, z = FX.pos(p)
    local px, py, n, best, bx, by = math.floor(x), math.floor(y), 0, nil, nil, nil
    if not cell or not IsoFlagType or not IsoFlagType.burning then return nil end
    for sx = px - R, px + R do
        for sy = py - R, py + R do
            local sq = cell:getGridSquare(sx, sy, z)
            if sq and sq:has(IsoFlagType.burning) then
                n = n + 1
                local d = (sx + 0.5 - x) ^ 2 + (sy + 0.5 - y) ^ 2
                if not best or d < best then best, bx, by = d, sx + 0.5 - x, sy + 0.5 - y end
            end
        end
    end
    if not best then return nil end
    best = math.sqrt(best)
    -- how hot: how near, and how much burns
    return { d = best, n = n, x = x + bx, y = y + by, way = K.Nature.way(bx, by), heat = math.max(1, math.min(4, (best < 2 and 3 or best < 5 and 2 or 1) + (n >= 12 and 1 or 0))) }
end
HU.add("rescue_specialist.fire_assessment", 1, function(p)
    if K.nowMs() > (HU.fireAt or 0) then HU.fireAt = K.nowMs() + 1000; HU.burns = HU.fire(p) end
    local f = HU.burns
    if not f then return nil end
    local ics = {}
    for i = 1, f.heat do ics[i] = "fire" end
    ics[#ics + 1] = "to_" .. f.way
    local d = string.format("%.0f", f.d)
    return d, f.heat >= 3 and COL.bad or COL.gold, ics, T("IGUI_RNR_Hud_fire", T("IGUI_RNR_Heat_" .. f.heat), d, tostring(f.n)), f.heat >= 3 and { kind = "danger", x = f.x, y = f.y, icon = "fire" } or nil
end)

-- ------------------------------------------------------------------ 06 Hunter: the followed animal; 17 Geologist: the surveyed place
local function clock(sec) sec = math.max(0, sec); return string.format("%d:%02d", math.floor(sec / 60), math.floor(sec % 60)) end
HU.prey = HU.prey or {}
C.H.prey = function(args)
    if not args.ab then return end
    HU.prey[args.ab] = args.x and { x = tonumber(args.x), y = tonumber(args.y), t = args.t, till = K.nowMs() + (tonumber(args.left) or 0) } or nil
    HU.at = 0
end
for _, ab in ipairs({ "hunter.trophy_hunt", "stone_knapper.geological_survey" }) do
    HU.add(ab, 2, function(p)
        local q = HU.prey[ab]
        if not q or K.nowMs() > q.till + 3000 then HU.prey[ab] = nil; return nil end
        local x, y = FX.pos(p)
        local dx, dy = q.x - x, q.y - y
        local kind = K.Nature.kind(q.t)
        local d, left = string.format("%.0f", math.sqrt(dx * dx + dy * dy)), clock((q.till - K.nowMs()) / 1000)
        if not q.t then return d, COL.gold, { "gem", "to_" .. K.Nature.way(dx, dy) }, T("IGUI_RNR_Hud_spot", d), { kind = "guide", x = q.x, y = q.y, icon = "gem" } end
        return d .. "   " .. left, COL.gold, { kind and "an_" .. kind or "paw", "to_" .. K.Nature.way(dx, dy) }, T("IGUI_RNR_Hud_prey", T("IGUI_RNR_An_" .. (kind or "other")), d, left), { kind = "guide", x = q.x, y = q.y, icon = kind and "an_" .. kind or "paw" }
    end)
end
-- 06, 07 the last sign you found: kind and age, kind and way
local function sign()
    local q = K.Cards and K.Cards.last
    if not q or K.nowMs() - q.at > K.Cards.SHOW_MS then return nil end
    local ics = { "trail", q.ic }
    if q.way ~= "" then ics[3] = "to_" .. q.way end
    return q.age, COL.text, ics, T("IGUI_RNR_Hud_sign", T("IGUI_RNR_An_" .. (q.kind or "other")), q.way ~= "" and T("IGUI_RNR_Way_" .. q.way) or "?")
end
HU.add("hunter.sign_reading", 7, sign)
HU.add("tracker.footprint_reading", 7, function(p)
    if K.has(p, "hunter.sign_reading") then return nil end
    return sign()
end)
-- 14 calm by the water
HU.add("spearfisher.water_reading", 8, function()
    if (HU.num["spearfisher.water_reading"] or 0) <= 0 then return nil end
    return "+", COL.good, { "water", "energy" }, T("IGUI_RNR_Hud_patient")
end)
-- a good meal: yours or one a cook made for you
HU.buffs = HU.buffs or {}
C.H.buff = function(args)
    if args.kind then HU.buffs[args.kind] = K.nowMs() + (tonumber(args.ms) or 0) end
    HU.at = 0
end
for kind, ic in pairs({ fed = "steak", balance = "level", feast = "dish" }) do
    HU.add("buff:" .. kind, 9, function()
        local left = ((HU.buffs[kind] or 0) - K.nowMs()) / 1000
        if left <= 0 then return nil end
        return clock(left), COL.good, { ic }, T("IGUI_RNR_Hud_buff_" .. kind)
    end, "ic_dish")
end

if Events then
    if Events.OnTick then Events.OnTick.Add(function() HU.tick() end) end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then HU.num, HU.lines, HU.prey, HU.buffs, HU.burns = {}, {}, {}, {}, nil; HU.sync() end end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then HU.lines = {}; HU.sync(); if K.Alert then K.Alert.take({}) end end end) end
end

return HU
