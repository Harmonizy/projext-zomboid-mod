--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: short lines on the screen (client)
--
-- What an open ability has to say right now: a zombie behind you, rounds in
-- the magazines, how far your steps are heard ... one line each, with the
-- ability's own picture. Nothing to say = nothing on the screen.
-- Drag the gold bar on its left to move it; the switch is in the tab
-- "Active abilities". Looked up a few times a second, drawn from memory.
--   HU.add(ability, order, fn(p) -> text, colour)   nil = no line
--============================================================================

require "HARMONIE_RNR/RNR_Slots"
local K = HARMONIE_RNR
local C, FX, WIN = K.Client, K.FX, K.Window
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, tex = WIN.fh, WIN.tw, WIN.tex
local S = WIN.S
K.Hud = K.Hud or {}
local HU = K.Hud
HU.LIST = HU.LIST or {}
HU.num = HU.num or {}           -- numbers the server sent: [ability] = n
HU.EVERY, HU.GRIP = 300, 7
local function LOG(fmt, ...) K.log("Hud", fmt, ...) end

function HU.add(abId, order, fn)
    for _, q in ipairs(HU.LIST) do if q.ab == abId then q.fn, q.order = fn, order; return end end
    HU.LIST[#HU.LIST + 1] = { ab = abId, order = order, fn = fn }
    table.sort(HU.LIST, function(a, b) return a.order < b.order end)
end
C.H.num = function(args) if args.ab then HU.num[args.ab] = tonumber(args.n) or 0 end; HU.at = 0 end
function HU.off() return C.loadPrefs().hud == "0" end
function HU.toggle()
    C.setPref("hud", HU.off() and "1" or "0")
    HU.at = 0
end

-- ------------------------------------------------------------------ the lines now
function HU.look(p)
    local out = {}
    for _, q in ipairs(HU.LIST) do
        if K.has(p, q.ab) then
            local ok, text, col = pcall(q.fn, p)
            if ok and text then
                local a = K.ABILITY[q.ab]
                out[#out + 1] = { ab = q.ab, text = tostring(text), c = col or COL.text, art = a and WIN.artOf(a) }
            elseif not ok then K.logOnce("hud:" .. q.ab, "Hud", "%s FAILED: %s", q.ab, tostring(text)) end
        end
    end
    return out
end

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
    local rh = math.max(22, fh(S) + 4)
    for _, l in ipairs(lines) do w = math.max(w, tw(l.text) + 44) end
    if w ~= self.width or #lines * rh + 4 ~= self.height or getCore():getScreenWidth() ~= self.sw or getCore():getScreenHeight() ~= self.sh or self.replace then
        self.replace = nil
        self:setWidth(w)
        self:setHeight(#lines * rh + 4)
        self:place()
    end
end
function P:render()
    local rh = math.max(22, fh(S) + 4)
    self:drawRect(0, 0, self.width, self.height, 0.62, COL.dark[1], COL.dark[2], COL.dark[3])
    local over = self.drag or (self:isMouseOver() and self:getMouseX() <= HU.GRIP + 3)
    self:drawRect(0, 0, over and HU.GRIP or 3, self.height, 1, COL.gold[1], COL.gold[2], COL.gold[3])
    for i, l in ipairs(HU.lines or {}) do
        local y = 2 + (i - 1) * rh
        local t = l.art and tex(l.art .. "_s")
        if t then self:drawTextureScaled(t, 10, y + (rh - 20) / 2, 20, 20, 1, 1, 1, 1) end
        self:drawText(l.text, 35, y + (rh - fh(S)) / 2, l.c[1], l.c[2], l.c[3], 1, S)
    end
end
-- only the bar on the left takes the mouse; a click on a line goes to the game
function P:onMouseDown(x, y)
    if x > HU.GRIP + 3 then return false end
    self.down, self.drag = true, true
    self:setCapture(true)
    return true
end
function P:onMouseMove(dx, dy)
    if not self.drag then return false end
    self:setX(math.max(0, math.min((self.sw or 1920) - self.width, self:getX() + dx)))
    self:setY(math.max(0, math.min((self.sh or 1080) - self.height, self:getY() + dy)))
end
function P:onMouseMoveOutside(dx, dy) return self:onMouseMove(dx, dy) end
function P:onMouseUp(x, y)
    if not self.drag then return false end
    self:setCapture(false)
    self.down, self.drag = nil, nil
    C.setPref("hx", string.format("%.4f", self:getX() / math.max(1, (self.sw or 1920) - self.width)))
    C.setPref("hy", string.format("%.4f", self:getY() / math.max(1, (self.sh or 1080) - self.height)))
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
    if not C.st or not p or call(p, "isDead") or HU.off() or not K.on("AbilityEffects") then HU.lines = {}
    else HU.lines = HU.look(p) end
    HU.sync()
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
    return T("IGUI_RNR_Hud_behind", string.format("%.0f", math.max(1, best.d))), COL.bad
end)

-- ------------------------------------------------------------------ 04 Magazine Awareness, 05 Weapon Familiarity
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
    if #list == 0 then return T("IGUI_RNR_Hud_noMags"), COL.bad end
    local s = {}
    for i = 1, math.min(6, #list) do s[i] = tostring(list[i]) end
    if #list > 6 then s[7] = "+" .. (#list - 6) end
    return T("IGUI_RNR_Hud_mags", table.concat(s, "  ")), list[1] > 0 and COL.text or COL.bad
end)
HU.add("gunner.weapon_familiarity", 3, function(p)
    local gun = FX.gun(p)
    if not gun then return nil end
    local n, max = tonumber(call(gun, "getCurrentAmmoCount")) or 0, tonumber(call(gun, "getMaxAmmo")) or 0
    local cond = (tonumber(call(gun, "getCondition")) or 0) / math.max(1, tonumber(call(gun, "getConditionMax")) or 1) * 100
    local jam = call(gun, "isJammed") == true
    local empty = n <= 0 and call(gun, "isRoundChambered") ~= true
    local word = T(jam and "IGUI_RNR_Hud_jammed" or (empty and "IGUI_RNR_Hud_empty" or "IGUI_RNR_Hud_gunReady"))
    return T("IGUI_RNR_Hud_gun", word, n .. "/" .. max, string.format("%.0f", cond)), (jam or empty) and COL.bad or (cond < 30 and COL.gold or COL.text)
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
    return T("IGUI_RNR_Hud_noise", tostring(r)), r <= 3 and COL.good or (r <= 6 and COL.text or COL.bad)
end)

-- ------------------------------------------------------------------ 22 Blind Spot: the nearest zombie in front
HU.add("assassin.blind_spot", 2, function(p)
    for _, q in ipairs(FX.zombies(p, 10)) do
        if q.front > 0.5 and call(p, "CanSee", q.z) then
            if FX.hunts(q.z, p) then return T("IGUI_RNR_Hud_seen"), COL.bad end
            local back = FX.faces(q.z, p) < K.Assassin.BEHIND
            return T(back and "IGUI_RNR_Hud_back" or "IGUI_RNR_Hud_unseen"), COL.good
        end
    end
    return nil
end)

-- ------------------------------------------------------------------ 19 Emergency Sense: only while you bleed
HU.add("paramedic.emergency_sense", 1, function(p)
    local n = 0
    for _, w in ipairs(FX.bleeding(p)) do if not call(w.part, "bandaged") then n = n + 1 end end
    return n > 0 and T("IGUI_RNR_Hud_bleed", tostring(n)) or nil, COL.bad
end)

-- ------------------------------------------------------------------ numbers the server sends
local function number(abId, order, key, runs)
    HU.add(abId, order, function(p)
        local n = HU.num[abId] or 0
        if n <= 0 or (runs and not K.runs(p, abId)) then return nil end
        return T(key, string.format("%.0f", n)), COL.gold
    end)
end
number("courier.travel_rhythm", 6, "IGUI_RNR_Hud_rhythm")
number("blade_instructor.blade_dance", 6, "IGUI_RNR_Hud_dance", true)
number("assassin.chain_execution", 6, "IGUI_RNR_Hud_chain", true)
HU.add("blade_instructor.combat_stance", 6, function(p)
    local id = K.Blade.PICKS[HU.num["blade_instructor.combat_stance"] or 0]
    if not id or not K.runs(p, "blade_instructor.combat_stance") then return nil end
    return T("IGUI_RNR_Pick_" .. id), COL.gold
end)

if Events then
    if Events.OnTick then Events.OnTick.Add(function() HU.tick() end) end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then HU.num, HU.lines = {}, {}; HU.sync() end end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then HU.lines = {}; HU.sync() end end) end
end

return HU
