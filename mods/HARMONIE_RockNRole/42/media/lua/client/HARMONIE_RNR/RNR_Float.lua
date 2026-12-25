--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the small icon that is always there
--
-- Click = open / close the skill tree, drag = move it (the place is kept).
-- Red number = skills whose XP is full; a gold dot = an ability can be opened.
--============================================================================

require "ISUI/ISPanel"
require "HARMONIE_RNR/RNR_Client"
local K = HARMONIE_RNR
local C = K.Client
local F = ISPanel:derive("HARMONIE_RNR_Float")
K.Float = K.Float or {}
local FL = K.Float
FL.Panel = F
FL.SIZE = 46
local function LOG(fmt, ...) K.log("Icon", fmt, ...) end

local function tex(name) return getTexture("media/textures/HARMONIE_RNR/" .. name .. ".png") end

function F:new(x, y)
    local o = ISPanel.new(self, x, y, FL.SIZE, FL.SIZE)
    o.background = false
    o.moveWithMouse = false
    o.icon, o.red = tex("float"), tex("badge")
    return o
end
-- kept as a part of the free screen, so another resolution still shows it
function FL.place()
    local pr = C.loadPrefs()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local fx, fy = tonumber(pr.fx) or 0.985, tonumber(pr.fy) or 0.40
    fx, fy = math.max(0, math.min(1, fx)), math.max(0, math.min(1, fy))
    return math.floor(fx * (sw - FL.SIZE)), math.floor(fy * (sh - FL.SIZE)), sw, sh
end
function F:recount()
    if self.gen == C.gen then return end
    self.gen = C.gen
    local o = C.calc()
    self.ready, self.abil, self.full = o.readyN, o.canN, o.fullN
    -- words beside the icon until the window was opened: only when more came
    local n = o.readyN + o.fullN
    if n > (self.told or 0) then self.call = true elseif n == 0 then self.call = nil end
    self.told = n
end
function F:tooltipLines()
    local out = { K.T("IGUI_RNR_Float_Title") }
    if not C.st then
        out[#out + 1] = K.T("IGUI_RNR_Wait")
        return out
    end
    out[#out + 1] = self.ready > 0 and K.T("IGUI_RNR_Float_Ready", tostring(self.ready)) or K.T("IGUI_RNR_Float_None")
    if self.full > 0 then out[#out + 1] = K.T("IGUI_RNR_Float_Full", tostring(self.full)) end
    if self.abil > 0 then out[#out + 1] = K.T("IGUI_RNR_Float_Abil", tostring(self.abil)) end
    local i = C.pin()
    if i then
        local pr = K.PROFS[i]
        local goal
        for _, a in ipairs(pr.abilities) do if not goal and not K.opened(C.st, a.id) then goal = a end end
        if goal then
            local parts = {}
            for _, s in ipairs({ pr.left, pr.right }) do
                local miss = goal.lv - K.lv(C.st, s)
                if miss > 0 then parts[#parts + 1] = K.T("IGUI_RNR_Float_Miss", K.skillName(s), tostring(miss)) end
            end
            out[#out + 1] = C.profName(i) .. ": " .. C.abilityName(goal.id)
            out[#out + 1] = #parts > 0 and table.concat(parts, ", ") or K.T("IGUI_RNR_Float_GoalReady")
        else
            out[#out + 1] = C.profName(i) .. ": " .. K.T("IGUI_RNR_Float_GoalDone")
        end
    end
    out[#out + 1] = K.T("IGUI_RNR_Float_Help")
    return out
end
function F:prerender()
    if not self.drag then
        local x, y, sw, sh = FL.place()
        if sw ~= self.sw or sh ~= self.sh or self.replace then
            self.sw, self.sh, self.replace = sw, sh, nil
            self:setX(x); self:setY(y)
        end
    end
    self:recount()
end
function F:render()
    local s = FL.SIZE
    local over = self:isMouseOver() or self.drag
    local ready = (self.ready or 0) > 0
    local a = over and 1 or (ready and 0.95 or 0.72)
    if self.icon then self:drawTextureScaled(self.icon, 0, 0, s, s, a, 1, 1, 1) else self:drawRect(0, 0, s, s, a, 0.1, 0.12, 0.16) end
    if (self.abil or 0) > 0 and self.red then self:drawTextureScaled(self.red, 1, s - 14, 13, 13, 1, 0.99, 0.80, 0.30) end
    if ready then
        local n = self.ready > 99 and "99" or tostring(self.ready)
        local f = UIFont.Small
        local tm = getTextManager()
        local d = math.max(20, tm:MeasureStringX(f, n) + 10)
        local pulse = 0.85 + 0.15 * math.sin(K.nowMs() / 260)
        if self.red then self:drawTextureScaled(self.red, s - d + 5, -5, d, d, 1, 0.93 * pulse, 0.18, 0.18) else self:drawRect(s - d + 5, -5, d, d, 1, 0.9, 0.15, 0.15) end
        self:drawTextCentre(n, s - d / 2 + 5, -5 + (d - tm:getFontHeight(f)) / 2, 1, 1, 1, 1, f)
    end
    if K.Window and K.Window.instance then self.call = nil end
    if self.call and C.st and not over then
        local f, tm = UIFont.Small, getTextManager()
        local text = ready and K.T("IGUI_RNR_Float_Call") or K.T("IGUI_RNR_Float_CallAp")
        local w, h = tm:MeasureStringX(f, text) + 16, tm:getFontHeight(f) + 8
        local x = self:getX() + s + w + 8 > (self.sw or 1920) and -w - 6 or s + 8
        local p = 0.55 + 0.45 * math.sin(K.nowMs() / 300)
        self:drawRect(x, (s - h) / 2, w, h, 0.90, 0.05, 0.07, 0.10)
        self:drawRectBorder(x, (s - h) / 2, w, h, p, 0.99, 0.75, 0.34)
        self:drawText(text, x + 8, (s - h) / 2 + 4, 0.99, 0.80, 0.42, 1, f)
    end
    if over and not self.drag then
        local lines, f, tm = self:tooltipLines(), UIFont.Small, getTextManager()
        local fh, w = tm:getFontHeight(f), 0
        for _, l in ipairs(lines) do w = math.max(w, tm:MeasureStringX(f, l)) end
        w = w + 16
        local h = #lines * (fh + 2) + 12
        local x = self:getX() + s + w + 8 > (self.sw or 1920) and -w - 8 or s + 8
        local y = math.min(0, (self.sh or 1080) - self:getY() - h - 4)
        self:drawRect(x, y, w, h, 0.94, 0.05, 0.07, 0.10)
        self:drawRectBorder(x, y, w, h, 1, 0.99, 0.75, 0.34)
        for i, l in ipairs(lines) do
            local c = i == 1 and { 0.99, 0.78, 0.40 } or (i == #lines and { 0.60, 0.66, 0.74 } or { 0.95, 0.96, 0.97 })
            self:drawText(l, x + 8, y + 6 + (i - 1) * (fh + 2), c[1], c[2], c[3], 1, f)
        end
    end
end
function F:onMouseDown(x, y)
    self.down, self.moved = true, 0
    self:setCapture(true)
    self:bringToTop()
    return true
end
function F:onMouseMove(dx, dy)
    if not self.down then return end
    self.moved = self.moved + math.abs(dx) + math.abs(dy)
    if self.moved > 5 or self.drag then
        self.drag = true
        self:setX(math.max(0, math.min((self.sw or 1920) - FL.SIZE, self:getX() + dx)))
        self:setY(math.max(0, math.min((self.sh or 1080) - FL.SIZE, self:getY() + dy)))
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
        LOG("moved to %d, %d", self:getX(), self:getY())
    elseif K.toggleWindow then
        K.toggleWindow()
    end
    return true
end
function F:onMouseUpOutside(x, y) return self:onMouseUp(x, y) end

function FL.show()
    if FL.panel then FL.hide() end
    local x, y = FL.place()
    local ok, err = pcall(function()
        local f = F:new(x, y)
        f:initialise()
        f:addToUIManager()
        FL.panel = f
    end)
    LOG(ok and "shown at %d, %d" or ("NOT shown: " .. tostring(err)), x, y)
end
function FL.hide()
    if not FL.panel then return end
    FL.panel:setVisible(false)
    FL.panel:removeFromUIManager()
    FL.panel = nil
end
function FL.resetPlace()
    C.setPref("fx", nil); C.setPref("fy", nil)
    if FL.panel then FL.panel.replace = true end
    LOG("back to its first place")
end
if Events then
    if Events.OnCreatePlayer then Events.OnCreatePlayer.Add(function(i) if (tonumber(i) or 0) == 0 then FL.show() end end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then FL.hide(); if K.closeWindow then K.closeWindow() end end end) end
end

return FL
