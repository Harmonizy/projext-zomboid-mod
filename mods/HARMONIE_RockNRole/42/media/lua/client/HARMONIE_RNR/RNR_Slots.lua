--============================================================================
-- HARMONIE - ROCK N ROLE 1.12.0: the four slots on the screen (client)
--
-- Shown when a slot has an ability in it. Click a box or press its key
-- (Options > Mods, first the number pad 1-4) = use; drag = move the bar.
-- Golden corners = an ultimate; any slot takes one.
-- Seconds on a box = cooldown, a gold frame = running. The server decides
-- whether it works; this file also does the parts that need this player's
-- own game: queueing trees, noticing the swing, moving a zombie it owns.
--============================================================================

require "HARMONIE_RNR/RNR_Box"
local K = HARMONIE_RNR
local C, FX = K.Client, K.FX
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, fit, wrap, tex = WIN.fh, WIN.tw, WIN.fit, WIN.wrap, WIN.tex
local S = WIN.S
K.Slots = K.Slots or {}
local SL = K.Slots
SL.BOX, SL.GAP = 54, 5
SL.KEYS = { 79, 80, 81, 75 }   -- number pad 1 2 3 4 (free in the game)
SL.cd, SL.on = {}, {}              -- [ability] = the time on this computer when it ends
local function LOG(fmt, ...) K.log("Slots", fmt, ...) end

-- ------------------------------------------------------------------ times
C.H.times = function(args)
    local now = K.nowMs()
    SL.cd, SL.on = {}, {}
    for ab, ms in pairs(args.cd or {}) do SL.cd[ab] = now + (tonumber(ms) or 0) end
    for ab, ms in pairs(args.on or {}) do SL.on[ab] = now + (tonumber(ms) or 0) end
end
function SL.left(t, ab) return math.max(0, (t[ab] or 0) - K.nowMs()) end

-- ------------------------------------------------------------------ keys (Options > Mods)
if PZAPI and PZAPI.ModOptions and not SL.options then
    local ok, err = pcall(function()
        SL.options = PZAPI.ModOptions:create("HARMONIE_RockNRole", "HARMONIE - ROCK N ROLE")
        SL.opt = {}
        if SL.options.addKeyBind then SL.win = SL.options:addKeyBind("windowN", T("IGUI_RNR_Opt_Window"), Keyboard.KEY_N, T("IGUI_RNR_Opt_WindowTip")) end
        for i = 1, K.SLOTS do
            if SL.options.addKeyBind then
                SL.opt[i] = SL.options:addKeyBind("slot" .. i, T("IGUI_RNR_Opt_Slot", tostring(i)), SL.KEYS[i], T("IGUI_RNR_Opt_SlotTip"))
            end
        end
        if PZAPI.ModOptions.load then PZAPI.ModOptions:load() end
    end)
    LOG(ok and "keys are in Options > Mods" or "the key options could NOT be made (%s): number pad 1-4", tostring(err))
end
function SL.winKey() return tonumber(SL.win and call(SL.win, "getValue")) or 0 end
function SL.key(i)
    local o = SL.opt and SL.opt[i]
    if o and o.getValue then
        local ok, v = pcall(o.getValue, o)
        if ok and tonumber(v) then return tonumber(v) end
    end
    return tonumber(C.loadPrefs()["key" .. i]) or SL.KEYS[i]
end
function SL.keyName(i)
    return SL.nameOf(SL.key(i))
end
-- the game calls the number pad KP_1, KP_2 ...: here it is "Num 1"
local PAD = { [55] = "Num *", [69] = "Num Lock", [71] = "Num 7", [72] = "Num 8", [73] = "Num 9", [74] = "Num -", [75] = "Num 4", [76] = "Num 5", [77] = "Num 6",
    [78] = "Num +", [79] = "Num 1", [80] = "Num 2", [81] = "Num 3", [82] = "Num 0", [83] = "Num .", [156] = "Num Enter", [181] = "Num /" }
function SL.nameOf(key)
    if not key or key == 0 then return "" end
    if PAD[key] then return PAD[key] end
    if SL.names and SL.names[key] then return SL.names[key] end
    local ok, s = pcall(function() return getKeyName and getKeyName(key) or Keyboard.getKeyName(key) end)
    s = ok and s and s ~= "" and tostring(s) or ("#" .. key)
    s = s:gsub("^KP_", "Num "):gsub("NUMPAD%s*", "Num "):gsub("_", " ")
    SL.names = SL.names or {}
    SL.names[key] = s
    return s
end
-- a new key for slot i (0 = none), kept in Options > Mods like a change made there
local function put(i, key)
    local o = SL.opt and SL.opt[i]
    if not o then return C.setPref("key" .. i, tostring(key)) end
    o.key = key
    if o.setValue then pcall(o.setValue, o, key) end
end
local function keep()
    if SL.opt and PZAPI and PZAPI.ModOptions and PZAPI.ModOptions.save then
        local ok, err = pcall(PZAPI.ModOptions.save, PZAPI.ModOptions)
        if not ok then LOG("the keys could NOT be saved: %s", tostring(err)) end
    end
end
-- what the game itself does with this key, or nil
function SL.gameUse(key)
    for _, b in ipairs(type(keyBinding) == "table" and keyBinding or {}) do
        local name = type(b) == "table" and b.value
        if type(name) == "string" and name:sub(1, 1) ~= "[" and tonumber(call(getCore(), "getKey", name)) == key then
            local s = getText("UI_optionscreen_binding_" .. name)
            return s ~= "UI_optionscreen_binding_" .. name and s or name
        end
    end
    return nil
end
function SL.setKey(i, key)
    if key == 14 or key == 211 then key = 0 end       -- Backspace, Delete: no key
    local old, other = SL.key(i), nil
    for s = 1, K.SLOTS do if s ~= i and key ~= 0 and SL.key(s) == key then other = s end end
    put(i, key)
    if other then put(other, old) end                 -- it was another slot's key: they change places
    keep()
    LOG("key of slot %d: %s (%d)%s", i, SL.nameOf(key), key, other and ", changed places with slot " .. other or "")
    local who = T("IGUI_RNR_Key_slot", tostring(i))
    local used = key ~= 0 and SL.gameUse(key)
    if key == 0 then C.tell(T("IGUI_RNR_Key_none", who))
    elseif used then C.tell(T("IGUI_RNR_Key_game", who, SL.nameOf(key), used), true)
    elseif other then C.tell(T("IGUI_RNR_Key_swap", who, SL.nameOf(key)))
    else C.tell(T("IGUI_RNR_Key_set", who, SL.nameOf(key))) end
end
function SL.resetKeys()
    for i = 1, K.SLOTS do put(i, SL.KEYS[i]) end
    keep()
    LOG("keys back to the number pad 1-4")
    C.tell(T("IGUI_RNR_Key_reset"))
end
function SL.onKey(key)
    if not key or key == 0 or not C.st or not C.me() then return end
    local w = K.Window.instance
    if w and w:takeKey(key) then return end
    if SL.typing() then return end
    if not w then for i = 1, K.SLOTS do if SL.key(i) == key and C.st.eq[i] then return SL.press(i) end end end
    -- the window. In a vehicle N is the engine
    if SL.winKey() == key and not call(C.me(), "isDead") and not call(C.me(), "getVehicle") then K.toggleWindow() end
end
-- a text box has the keyboard (chat)
function SL.typing() return ISChat and ISChat.instance and ISChat.instance.textEntry and call(ISChat.instance.textEntry, "isFocused") == true end

-- ------------------------------------------------------------------ using a slot
-- other players close enough for something done to a person
function SL.near(range)
    local out, me = {}, C.me()
    local list = getOnlinePlayers and getOnlinePlayers()
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local p = list:get(i)
        if p and p ~= me and not call(p, "isDead") then
            local d = FX.dist(me, p)
            if d <= range then out[#out + 1] = { p = p, d = d, name = K.nameOf(p) } end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end
-- what is missing to use it now; looked up again after a moment, not with every picture
SL.LOOK = 700
SL.lacks = {}
function SL.lack(ab, now)
    local q = SL.lacks[ab]
    if not q or now or K.nowMs() - q.at > SL.LOOK or q.at > K.nowMs() then
        q = { at = K.nowMs(), list = FX.lack(C.me(), ab) }
        SL.lacks[ab] = q
    end
    return q.list
end
-- to the server, or first the work of it (RNR_Act.lua)
function SL.go(i, args)
    if K.Act then return K.Act.go(i, args) end
    args = args or {}
    args.slot = i
    C.send("use", args)
end
-- a choice: its own words, or the thing that is made (N.quick)
function SL.pickName(d, id)
    local q = d.pickOf and d.pickOf(id)
    return q and K.Box.itemName(q.out) or T("IGUI_RNR_Pick_" .. id)
end
function SL.pickTip(d, ab, id) return d.pickOf and K.desc(ab) or T("IGUI_RNR_Pick_" .. id .. "_t") end
function SL.press(i)
    local ab = C.st and C.st.eq[i]
    if not ab then return end
    if not K.works(ab) then return C.tell(T("IGUI_RNR_NoEffectYet"), true) end
    if K.nowMs() - (SL.pressedAt or 0) < 350 then return end
    SL.pressedAt = K.nowMs()
    local left = SL.left(SL.cd, ab)
    if left > 0 then return C.tell(T("IGUI_RNR_Why_cooldown", tostring(math.ceil(left / 1000))), true) end
    -- grey: it cannot be pressed
    local lack = SL.lack(ab, true)
    if #lack > 0 then return C.tell(T("IGUI_RNR_Why_lack", K.Box.lackText(lack)), true) end
    local d = FX.DEF[ab]
    -- one of several (Combat Stance): picked here, the server checks it again
    if d.picks and ISContextMenu then
        local m = ISContextMenu.get(0, getMouseX(), getMouseY())
        if m then
            for _, id in ipairs(d.picks) do
                local o = m:addOption(SL.pickName(d, id), i, function(s) SL.go(s, { pick = id }) end)
                local tt = ISWorldObjectContextMenu and ISWorldObjectContextMenu.addToolTip and ISWorldObjectContextMenu.addToolTip()
                local out = FX.lack(C.me(), ab, id)
                if o and #out > 0 then o.notAvailable, o.onSelect = true, nil end
                if tt and o then tt.description = #out > 0 and T("IGUI_RNR_Why_lack", K.Box.lackText(out)) or SL.pickTip(d, ab, id); o.toolTip = tt end
            end
            return
        end
    end
    local near = d.person and SL.near(d.person) or {}
    if #near == 0 or not ISContextMenu then return SL.go(i) end
    local m = ISContextMenu.get(0, getMouseX(), getMouseY())
    if not m then return SL.go(i) end
    m:addOption(T("IGUI_RNR_Slot_Me"), i, function(s) SL.go(s) end)
    for _, q in ipairs(near) do
        m:addOption(q.name, i, function(s) SL.go(s, { to = q.name }) end)
    end
end

-- ------------------------------------------------------------------ the bar
local P = ISPanel:derive("HARMONIE_RNR_Slots")
SL.Panel = P
-- the boxes stand one under the other, or side by side (1.14.0, kept on this computer)
function SL.flat() return C.loadPrefs().barh == "1" end
function SL.size()
    local long = K.SLOTS * (SL.BOX + SL.GAP) - SL.GAP
    if SL.flat() then return long, SL.BOX end
    return SL.BOX, long
end
-- where box i is: x, y, side
function SL.boxOf(i)
    local at = (i - 1) * (SL.BOX + SL.GAP)
    if SL.flat() then return at, 0, SL.BOX end
    return 0, at, SL.BOX
end
function P:new()
    local w, h = SL.size()
    local o = ISPanel.new(self, 0, 0, w, h)
    o.background = false
    o.moveWithMouse = false
    o.replace = true
    return o
end
function SL.wanted()
    if not C.st or C.loadPrefs().bar == "0" or not C.me() or call(C.me(), "isDead") then return false end
    for i = 1, K.SLOTS do if C.st.eq[i] then return true end end
    return false
end
function P:prerender()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    if not self.drag and (self.replace or sw ~= self.sw or sh ~= self.sh) then
        local pr = C.loadPrefs()
        local fx, fy = tonumber(pr.sx) or 0.985, tonumber(pr.sy) or 0.62
        self.sw, self.sh, self.replace = sw, sh, nil
        self:setX(math.floor(math.max(0, math.min(1, fx)) * (sw - self.width)))
        self:setY(math.floor(math.max(0, math.min(1, fy)) * (sh - self.height)))
    end
end
function P:at(x, y)
    for i = 1, K.SLOTS do
        local bx, by, b = SL.boxOf(i)
        if x >= bx and x < bx + b and y >= by and y < by + b then return i end
    end
    return nil
end
local function corners(self, x, y, b, a)
    local n, c = 13, COL.gold
    for _, q in ipairs({ { 0, 0, n, 3 }, { 0, 0, 3, n }, { b - n, 0, n, 3 }, { b - 3, 0, 3, n }, { 0, b - 3, n, 3 }, { 0, b - n, 3, n }, { b - n, b - 3, n, 3 }, { b - 3, b - n, 3, n } }) do
        self:drawRect(x + q[1], y + q[2], q[3], q[4], a, c[1], c[2], c[3])
    end
end
local function drawBox(self, i, over)
    local x, y, b = SL.boxOf(i)
    local ab = C.st.eq[i]
    self:drawRect(x, y, b, b, ab and 0.78 or 0.35, COL.dark[1], COL.dark[2], COL.dark[3])
    if not ab then
        self:drawRectBorder(x, y, b, b, 0.5, COL.line[1], COL.line[2], COL.line[3])
        return
    end
    local a = K.ABILITY[ab]
    local pr = K.PROFS[a.prof]
    local ok = K.works(ab) and K.active(C.st, ab)
    local left, on = SL.left(SL.cd, ab), SL.left(SL.on, ab)
    -- something is missing: grey, with the pictures of what it is
    local lack = ok and on <= 0 and SL.lack(ab) or {}
    local grey = #lack > 0
    local t, q = tex(WIN.artOf(a) .. "_m"), grey and 0.3 or ok and 1 or 0.42
    if t then self:drawTextureScaled(t, x, y, b, b, 1, q, q, q) end
    if grey then self:drawRect(x + 1, y + 1, b - 2, b - 2, 0.5, 0.42, 0.42, 0.42) end
    local c = grey and WIN.GREY or over and COL.white or pr.rgb
    if on > 0 then
        local p = 0.6 + 0.4 * math.sin(K.nowMs() / 200)
        self:drawRectBorder(x, y, b, b, 1, COL.gold[1], COL.gold[2], COL.gold[3])
        self:drawRectBorder(x + 1, y + 1, b - 2, b - 2, p, COL.gold[1], COL.gold[2], COL.gold[3])
        self:drawRect(x + 3, y + b - 15, b - 6, 13, 0.75, COL.dark[1], COL.dark[2], COL.dark[3])
        self:drawTextCentre(tostring(math.ceil(on / 1000)), x + b / 2, y + b - 3 - fh(S), COL.gold[1], COL.gold[2], COL.gold[3], 1, S)
    else
        self:drawRectBorder(x, y, b, b, 1, c[1], c[2], c[3])
        if left > 0 then
            local full = math.max(1, FX.cooldown(ab) * 1000)
            local h = math.floor((b - 2) * math.min(1, left / full))
            self:drawRect(x + 1, y + b - 1 - h, b - 2, h, 0.72, COL.dark[1], COL.dark[2], COL.dark[3])
            self:drawTextCentre(tostring(math.ceil(left / 1000)), x + b / 2, y + (b - fh(WIN.M)) / 2, 1, 1, 1, 1, WIN.M)
        end
    end
    if grey and left <= 0 then
        local n = math.min(3, #lack)
        local s = n == 1 and 28 or n == 2 and 22 or 16
        for k = 1, n do
            local ic = tex(lack[k].ic)
            if ic then self:drawTextureScaled(ic, x + (b - n * s) / 2 + (k - 1) * s, y + b - s - 4, s, s, 1, 1, 1, 1) end
        end
    end
    -- ready again: it lights up for a moment
    local fresh = SL.freshAt and SL.freshAt[ab] and K.nowMs() - SL.freshAt[ab] or 9999
    if fresh < 1500 and left <= 0 and on <= 0 then
        local f = 1 - fresh / 1500
        self:drawRect(x, y, b, b, 0.45 * f, 1, 1, 0.85)
        self:drawRectBorder(x - 2, y - 2, b + 4, b + 4, f, COL.gold[1], COL.gold[2], COL.gold[3])
    end
    if K.isUlt(a) then corners(self, x, y, b, (left > 0 or grey) and 0.45 or 1) end
    local k = SL.keyName(i)
    if k ~= "" and not grey and left <= 0 and on <= 0 then
        self:drawRect(x + b - tw(k) - 7, y + 1, tw(k) + 6, fh(S), 0.75, COL.dark[1], COL.dark[2], COL.dark[3])
        self:drawText(k, x + b - tw(k) - 4, y + 1, 1, 1, 1, 1, S)
    end
end
function SL.tip(i)
    local ab = C.st.eq[i]
    if not ab then return T("IGUI_RNR_Slot_Empty", tostring(i)) end
    -- grey: its name and what is missing, nothing else
    if K.works(ab) and K.active(C.st, ab) and SL.left(SL.on, ab) <= 0 then
        local lack = SL.lack(ab)
        if #lack > 0 then return C.abilityName(ab) .. "|" .. C.lackTip(lack) end
    end
    local s = C.abilityName(ab) .. (K.isUlt(K.ABILITY[ab]) and "  (" .. T("IGUI_RNR_Ult") .. ")" or "") .. "|" .. C.abilityFacts(K.ABILITY[ab]) .. "|" .. K.desc(ab) .. "|" .. C.quote(ab)
    if not K.works(ab) then return s .. "|" .. T("IGUI_RNR_NoEffectYet") end
    if not K.active(C.st, ab) then return s .. "|" .. T(K.abOff(ab) and "IGUI_RNR_Cond_off" or "IGUI_RNR_Why_paused") end
    local left, on = SL.left(SL.cd, ab), SL.left(SL.on, ab)
    if on > 0 then s = s .. "|" .. T("IGUI_RNR_Slot_On", tostring(math.ceil(on / 1000)))
    elseif left > 0 then s = s .. "|" .. T("IGUI_RNR_Why_cooldown", tostring(math.ceil(left / 1000)))
    else s = s .. "|" .. T(SL.key(i) ~= 0 and "IGUI_RNR_Slot_Use" or "IGUI_RNR_Slot_UseClick", SL.key(i) ~= 0 and SL.keyName(i) or nil) end
    return s
end
function P:render()
    if not C.st then return end
    local over = self:isMouseOver() and not self.drag and self:at(self:getMouseX(), self:getMouseY()) or nil
    for i = 1, K.SLOTS do drawBox(self, i, over == i) end
    if not over then return end
    if C.st.eq[over] and K.Aura then K.Aura.preview(C.st.eq[over]) end      -- how far it reaches, on the ground
    local ls = wrap(SL.tip(over), 300, S)
    local bad = C.st.eq[over] and SL.left(SL.on, C.st.eq[over]) <= 0 and #SL.lack(C.st.eq[over]) > 0
    local w, lh = 0, fh(S) + 1
    for _, l in ipairs(ls) do w = math.max(w, tw(l)) end
    w = w + 18
    local h = #ls * lh + 12
    local x, y = SL.boxOf(over)
    if SL.flat() then
        -- under the bar, or above it when there is no room
        x = math.max(-self:getX() + 4, math.min(x, (self.sw or 1920) - self:getX() - w - 6))
        y = self:getY() + self.height + h + 10 > (self.sh or 1080) and -h - 8 or self.height + 8
    else
        x = self:getX() + self.width + w + 10 > (self.sw or 1920) and -w - 8 or self.width + 8
        y = math.min(y, (self.sh or 1080) - self:getY() - h - 6)
    end
    self:drawRect(x, y, w, h, 0.97, COL.dark[1], COL.dark[2], COL.dark[3])
    self:drawRectBorder(x, y, w, h, 1, COL.gold[1], COL.gold[2], COL.gold[3])
    for n, l in ipairs(ls) do
        local c = n == 1 and COL.gold or bad and n == 2 and COL.bad or COL.text
        self:drawText(l, x + 9, y + 6 + (n - 1) * lh, c[1], c[2], c[3], 1, S)
    end
end
function P:onMouseDown(x, y)
    self.down, self.moved, self.box = true, 0, self:at(x, y)
    self:setCapture(true)
    return true
end
function P:onMouseMove(dx, dy)
    if not self.down then return end
    self.moved = self.moved + math.abs(dx) + math.abs(dy)
    if self.moved > 6 or self.drag then
        self.drag = true
        self:setX(math.max(0, math.min((self.sw or 1920) - self.width, self:getX() + dx)))
        self:setY(math.max(0, math.min((self.sh or 1080) - self.height, self:getY() + dy)))
    end
end
function P:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function P:onMouseUp(x, y)
    if not self.down then return end
    self:setCapture(false)
    local dragged = self.drag
    self.down, self.drag = false, nil
    if dragged then
        C.setPref("sx", string.format("%.4f", self:getX() / math.max(1, (self.sw or 1920) - self.width)))
        C.setPref("sy", string.format("%.4f", self:getY() / math.max(1, (self.sh or 1080) - self.height)))
    elseif self.box and self.box == self:at(x, y) then
        if C.st and C.st.eq[self.box] then SL.press(self.box) else K.openWindow("active") end
    end
    return true
end
function P:onMouseUpOutside(x, y) return self:onMouseUp(x, y) end
-- right button: the settings of the lines, the alarm and the borders
function P:onRightMouseDown() if call(C.me(), "isAiming") == true then return false end; return true end
function P:onRightMouseUp()
    if K.Alert then K.Alert.settings() end
    return true
end
function SL.sync()
    local want = SL.wanted()
    if want and not SL.panel then
        local ok, err = pcall(function()
            local p = P:new()
            p:initialise()
            p:addToUIManager()
            SL.panel = p
        end)
        LOG(ok and "the bar is on the screen" or ("the bar was NOT shown: " .. tostring(err)))
    elseif not want and SL.panel then
        SL.panel:setVisible(false)
        SL.panel:removeFromUIManager()
        SL.panel = nil
    end
end
function SL.toggle()
    C.setPref("bar", C.loadPrefs().bar == "0" and "1" or "0")
    SL.sync()
end
function SL.turn()
    C.setPref("barh", not SL.flat() and "1" or nil)
    local p = SL.panel
    if p then
        local w, h = SL.size()
        p:setWidth(w); p:setHeight(h)
        p.replace = true
    end
    LOG("the bar stands %s", SL.flat() and "side by side" or "one under the other")
    C.tell(T(SL.flat() and "IGUI_RNR_Act_BarIsH" or "IGUI_RNR_Act_BarIsV"))
end
function SL.resetPlace()
    C.setPref("sx", nil); C.setPref("sy", nil)
    if SL.panel then SL.panel.replace = true end
end

-- ------------------------------------------------------------------ Timber Line: the game's own "chop tree", one tree after another
C.H.timber = function(args)
    local p = C.me()
    if not p then return end
    local r = tonumber(args.range) or 10
    local list = {}
    local px, py, pz = FX.pos(p)
    px, py = math.floor(px), math.floor(py)
    local cell = getCell()
    for x = px - r, px + r do
        for y = py - r, py + r do
            local sq = cell and cell:getGridSquare(x, y, pz)
            local tree = sq and call(sq, "HasTree") and call(sq, "getTree")
            if tree then list[#list + 1] = { tree = tree, d = (x - px) ^ 2 + (y - py) ^ 2 } end
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local t = { list = {}, i = 0, cut = 0 }
    for i = 1, math.min(#list, tonumber(args.n) or 5) do t.list[i] = list[i].tree end
    SL.timber = t
    LOG("timber line: %d tree(s) within %d tiles", #t.list, r)
    if #t.list == 0 then return SL.timberEnd("IGUI_RNR_Why_noTree", true) end
    C.tell(T("IGUI_RNR_Msg_timber", tostring(#t.list)))
    SL.timberNext()
end
function SL.timberEnd(key, bad)
    local t = SL.timber
    SL.timber = nil
    C.send("timberEnd", { cut = t and t.cut or 0 })
    if key then C.tell(T(key, t and tostring(t.cut) or nil), bad) end
    LOG("timber line over: %d cut (%s)", t and t.cut or 0, tostring(key))
end
function SL.standing(tree) return (tonumber(call(tree, "getObjectIndex")) or -1) >= 0 end
function SL.timberNext()
    local t = SL.timber
    t.i = t.i + 1
    while t.list[t.i] and not SL.standing(t.list[t.i]) do t.i = t.i + 1 end
    local tree = t.list[t.i]
    if not tree then return SL.timberEnd("IGUI_RNR_Msg_timberDone") end
    t.at, t.idle = K.nowMs(), nil
    ISWorldObjectContextMenu.doChopTree(C.me(), tree)
end
-- twice a second while it runs
function SL.timberTick()
    local t, p = SL.timber, C.me()
    if not p or call(p, "isDead") then SL.timber = nil; return end
    local q = ISTimedActionQueue.getTimedActionQueue(p)
    if q and q.queue and #q.queue > 0 then t.idle = nil; return end
    if not SL.standing(t.list[t.i]) then t.cut = t.cut + 1; return SL.timberNext() end
    -- nothing to do and the tree still stands: walked away, too tired, no axe
    t.idle = t.idle or K.nowMs()
    if K.nowMs() - t.idle > 1800 then SL.timberEnd(t.cut > 0 and "IGUI_RNR_Msg_timberStop" or "IGUI_RNR_Why_timberStop", t.cut == 0) end
end

-- ------------------------------------------------------------------ a swing at a door or barricade (33): only this game knows what it was for
local SMASH = { "rescue_specialist.demolition", "rescue_specialist.escape_route", "rescue_specialist.last_stand" }
function SL.onSwing(p, weapon)
    if p ~= C.me() or not C.st or call(weapon, "isRanged") == true then return end
    local any = false
    for _, ab in ipairs(SMASH) do any = any or K.has(p, ab) end
    if any and K.Rescue.inFront(p) then C.send("smash", {}) end
end
-- the server threw zombies back: the same here
C.H.shove = function(args)
    local want = {}
    for _, q in ipairs(args.list or {}) do if q.id then want[q.id] = q end end
    local list = call(getCell and getCell(), "getZombieList")
    local n = 0
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local z = list:get(i)
        local q = z and want[tonumber(call(z, "getOnlineID"))]
        if q then FX.shove(z, q.down); n = n + 1 end
    end
    K.logOnce("shove", "Slots", "zombies thrown back on this computer too: %d of %d (logged once)", n, #(args.list or {}))
end

-- a hit of an ability, or a zombie that lost interest: the same here
C.H.zed = function(args)
    local want = {}
    for _, q in ipairs(args.list or {}) do if q.id then want[q.id] = q end end
    local by = args.by and getPlayerByOnlineID and getPlayerByOnlineID(args.by) or nil
    local list = call(getCell and getCell(), "getZombieList")
    local n = 0
    for i = (tonumber(call(list, "size")) or 0) - 1, 0, -1 do
        local z = list:get(i)
        local q = z and want[tonumber(call(z, "getOnlineID"))]
        if q then FX.zedDo(z, q, by); n = n + 1 end
    end
    K.logOnce("zed", "Slots", "zombies hit by abilities on this computer too: %d of %d (logged once)", n, #(args.list or {}))
end

if Events then
    if Events.OnKeyPressed then Events.OnKeyPressed.Add(function(key) SL.onKey(key) end) end
    if Events.OnWeaponSwingHitPoint then Events.OnWeaponSwingHitPoint.Add(function(p, weapon) SL.onSwing(p, weapon) end) end
    if Events.OnTick then
        Events.OnTick.Add(function()
            if SL.gen ~= C.gen then SL.gen = C.gen; SL.sync() end
            if SL.timber and K.nowMs() >= (SL.timberAt or 0) then
                SL.timberAt = K.nowMs() + 500
                local ok, err = pcall(SL.timberTick)
                if not ok then LOG("timber line FAILED: %s", tostring(err)); SL.timber = nil end
            end
        end)
    end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then SL.timber = nil; SL.sync() end end) end
end

return SL
