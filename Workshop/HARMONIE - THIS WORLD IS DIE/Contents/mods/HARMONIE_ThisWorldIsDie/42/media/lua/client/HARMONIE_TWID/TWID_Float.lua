--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.9: the small icon that is always there
-- Click = open / close the window, drag = move it (the place is kept).
-- Yellow number = areas that are open now.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_TWID/TWID_Client"
local K = HARMONIE_TWID
local C, call = K.Client, K.call
local F = ISPanel:derive("HARMONIE_TWID_Float")
K.Float = K.Float or {}
local FL = K.Float
FL.SIZE = 46

function FL.place()
    local pr = C.loadPrefs()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local fx, fy = K.clamp(tonumber(pr.fx) or 0.985, 0, 1), K.clamp(tonumber(pr.fy) or 0.48, 0, 1)
    return math.floor(fx * (sw - FL.SIZE)), math.floor(fy * (sh - FL.SIZE)), sw, sh
end
function F:prerender()
    if self.drag then return end
    local x, y, sw, sh = FL.place()
    if sw ~= self.sw or sh ~= self.sh or self.replace then
        self.sw, self.sh, self.replace = sw, sh, nil
        self:setX(x); self:setY(y)
    end
end
function F:render()
    local s = FL.SIZE
    local over = self:isMouseOver() or self.drag
    local n = C.st and #C.st.areas or 0
    if self.icon then self:drawTextureScaled(self.icon, 0, 0, s, s, (over or n > 0) and 1 or 0.72, 1, 1, 1) else self:drawRect(0, 0, s, s, 0.8, 0.1, 0.12, 0.1) end
    local tm, f = getTextManager(), UIFont.Small
    if n > 0 then
        local w = math.max(18, tm:MeasureStringX(f, tostring(n)) + 10)
        self:drawRect(s - w + 5, -5, w, 18, 1, 0.96, 0.78, 0.30)
        self:drawTextCentre(tostring(n), s - w / 2 + 5, -5 + (18 - tm:getFontHeight(f)) / 2, 0.03, 0.04, 0.04, 1, f)
    end
    if over and not self.drag then
        local lines = { "THIS WORLD IS DIE", n > 0 and K.T("IGUI_TWID_OpenAreas", tostring(n)) or K.T("IGUI_TWID_NoneOpen"), K.T("IGUI_TWID_FloatHelp") }
        local fh, w = tm:getFontHeight(f), 0
        for _, l in ipairs(lines) do w = math.max(w, tm:MeasureStringX(f, l)) end
        w = w + 16
        local x = self:getX() + s + w + 8 > (self.sw or 1920) and -w - 8 or s + 8
        self:drawRect(x, 0, w, #lines * (fh + 2) + 12, 0.94, 0.035, 0.045, 0.04)
        self:drawRectBorder(x, 0, w, #lines * (fh + 2) + 12, 1, 0.96, 0.78, 0.30)
        for i, l in ipairs(lines) do self:drawText(l, x + 8, 6 + (i - 1) * (fh + 2), i == 1 and 0.96 or 0.9, i == 1 and 0.78 or 0.92, i == 1 and 0.30 or 0.88, 1, f) end
    end
end
function F:onMouseDown(x, y)
    self.down, self.moved, FL.hitAt = true, 0, K.nowMs()
    self:setCapture(true)
    self:bringToTop()
    return true
end
function F:onMouseMove(dx, dy)
    if not self.down then return end
    self.moved = self.moved + math.abs(dx) + math.abs(dy)
    if self.moved > 5 or self.drag then
        self.drag = true
        self:setX(K.clamp(self:getX() + dx, 0, (self.sw or 1920) - FL.SIZE))
        self:setY(K.clamp(self:getY() + dy, 0, (self.sh or 1080) - FL.SIZE))
    end
end
function F:onMouseMoveOutside(dx, dy) self:onMouseMove(dx, dy) end
function F:onMouseUp(x, y)
    if not self.down then return end
    self:setCapture(false)
    local dragged = self.drag
    self.down, self.drag = false, nil
    if dragged then
        C.setPref("fx", string.format("%.4f", self:getX() / math.max(1, (self.sw or 1920) - FL.SIZE)))
        C.setPref("fy", string.format("%.4f", self:getY() / math.max(1, (self.sh or 1080) - FL.SIZE)))
    else K.toggleWindow() end
    return true
end
function F:onMouseUpOutside(x, y) return self:onMouseUp(x, y) end

function FL.hide()
    if not FL.panel then return end
    FL.panel:setVisible(false)
    FL.panel:removeFromUIManager()
    FL.panel = nil
end
function FL.show()
    FL.hide()
    if not K.on("Enabled") then return end
    local x, y = FL.place()
    local f = F:new(x, y, FL.SIZE, FL.SIZE)
    f.background, f.moveWithMouse = false, false
    f.icon = getTexture("media/textures/HARMONIE_TWID/logo.png")
    f:initialise()
    f:addToUIManager()
    FL.panel = f
    K.log("Icon", "shown at %d, %d", x, y)
end
function FL.resetPlace()
    C.setPref("fx", nil); C.setPref("fy", nil)
    if FL.panel then FL.panel.replace = true end
end
-- 2026-12-27: a player could not open the window any more, without any error.
-- When something lies over the icon and takes its clicks: say in the log what
-- it is, and put the icon on top again. The window also has a key and a line in
-- the right-click menu.
function FL.over(x, y)
    local l = UIManager and UIManager.getUI and UIManager.getUI()
    local out = {}
    for i = (l and l:size() or 0) - 1, 0, -1 do
        local u = l:get(i)
        local ux, uy, w, h = tonumber(call(u, "getX")), tonumber(call(u, "getY")), tonumber(call(u, "getWidth")), tonumber(call(u, "getHeight"))
        if ux and uy and w and h and call(u, "isVisible") ~= false and x >= ux and y >= uy and x < ux + w and y < uy + h and #out < 6 then
            local t = call(u, "getTable")
            out[#out + 1] = string.format("%s at %.0f, %.0f size %.0f x %.0f", tostring(t and t.Type or "?"), ux, uy, w, h)
        end
    end
    return table.concat(out, " | ")
end
function FL.watch()
    local f = FL.panel
    if not f or not isMouseButtonDown then return end
    local down, now = isMouseButtonDown(0) == true, K.nowMs()
    if down and not FL.wasDown then
        local x, y = getMouseX(), getMouseY()
        if not (K.Window and K.Window.instance) and x >= f:getX() and y >= f:getY() and x < f:getX() + FL.SIZE and y < f:getY() + FL.SIZE then FL.press = { x = x, y = y, at = now } end
    end
    FL.wasDown = down
    local q = FL.press
    if q and now - q.at >= 200 then
        FL.press = nil
        -- the game may tell the icon a moment before or after this tick
        if math.abs((FL.hitAt or 0) - q.at) > 400 then
            FL.told = (FL.told or 0) + 1
            if FL.told <= 5 then
                local ok, s = pcall(FL.over, q.x, q.y)
                K.log("Icon", "a click at %.0f, %.0f did not reach the icon. On top of each other there: %s", q.x, q.y, tostring(s))
            end
            f:bringToTop()
        end
    end
end
-- Options > Mods: J until the player picks another. Not the name "window" of
-- 0.9.8: its saved 0 would win over the J.
if PZAPI and PZAPI.ModOptions and not FL.options then
    local ok, err = pcall(function()
        FL.options = PZAPI.ModOptions:create("HARMONIE_ThisWorldIsDie", "HARMONIE - THIS WORLD IS DIE")
        FL.key = FL.options:addKeyBind("windowJ", K.T("IGUI_TWID_OpenKey"), Keyboard.KEY_J, K.T("IGUI_TWID_OpenKeyTip"))
        if PZAPI.ModOptions.load then PZAPI.ModOptions:load() end
    end)
    if not ok then K.log("Icon", "the key could not be offered in the options: %s", tostring(err)) end
end
-- a text box has the keyboard: the chat, or one of our own
function FL.typing()
    if ISChat and ISChat.instance and ISChat.instance.textEntry and call(ISChat.instance.textEntry, "isFocused") == true then return true end
    local w = K.Window and K.Window.instance
    for _, k in ipairs(w and K.Window.BOXES or {}) do if w[k] and call(w[k], "isFocused") == true then return true end end
    return false
end
function FL.onKey(key)
    local mine = tonumber(call(FL.key, "getValue")) or 0
    if mine ~= 0 and key == mine and K.on("Enabled") and C.me() and not call(C.me(), "isDead") and not FL.typing() then K.toggleWindow() end
end
function FL.menu(num, context, _, test)
    if test or (tonumber(num) or 0) ~= 0 or not K.on("Enabled") then return end
    context:addOption(K.T("IGUI_TWID_OpenMenu"), nil, function() K.openWindow() end)
end
if Events then
    if Events.OnTick then Events.OnTick.Add(FL.watch) end
    if Events.OnKeyPressed then Events.OnKeyPressed.Add(FL.onKey) end
    if Events.OnFillWorldObjectContextMenu then
        local ours = HARMONIE_Ours or function(f) return f end
        Events.OnFillWorldObjectContextMenu.Add(ours(FL.menu, "TWID window"))
    end
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then FL.show() end end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then FL.hide() end end) end
end

return FL
