--============================================================================
-- HARMONIE - ROCK N ROLE 1.14.0: the card "XP full" (client)
--
-- When the XP of a skill reaches its line a small card comes at the top of
-- the screen: the symbol of the skill, that its XP is full and what to do.
-- Click = the skill tree opens on that skill, x = away. It leaves by itself
-- after a while; several at once wait behind each other. Once per level (the
-- server says it once), and never while the window is open.
--============================================================================

require "HARMONIE_RNR/RNR_Kit"
local K = HARMONIE_RNR
local C, WIN = K.Client, K.Window
local COL, T = WIN.COL, K.T
local fh, tw, tex = WIN.fh, WIN.tw, WIN.tex
local S, M = WIN.S, WIN.M
K.Notice = K.Notice or {}
local NO = K.Notice
NO.MS = 20000            -- how long a card stays
NO.NEXT = 8000           -- each one that waited behind it
NO.list = {}
local function LOG(fmt, ...) K.log("Notice", fmt, ...) end

local P = ISPanel:derive("HARMONIE_RNR_Notice")
NO.Panel = P
function P:new()
    local o = ISPanel.new(self, 0, 0, 320, 64)
    o.background = false
    o.moveWithMouse = false
    return o
end
local function words(q)
    -- what is true now, not when the card came
    local st = C.st
    if st then
        local have, cost = K.apHave(st), K.apSettled(st, q.id) and 0 or K.apNext(st)
        q.short, q.have = cost > have and cost or 0, have
    end
    local line1 = T("IGUI_RNR_No_full", q.name)
    local line2 = q.short > 0 and T("IGUI_RNR_No_ap", tostring(q.lv + 1), tostring(q.short), tostring(q.have)) or T("IGUI_RNR_No_up", tostring(q.lv + 1))
    return line1, line2
end
function P:prerender()
    local q = NO.list[1]
    if not q then return end
    local a, b = words(q)
    local h = math.max(60, fh(M) + fh(S) + 18)
    local w = math.floor(math.max(tw(a, M), tw(b)) + h + 48)
    if w ~= self.width or h ~= self.height or self.sw ~= getCore():getScreenWidth() then
        self.sw = getCore():getScreenWidth()
        self:setWidth(w); self:setHeight(h)
        self:setX(math.floor((self.sw - w) / 2)); self:setY(math.floor(getCore():getScreenHeight() * 0.09))
    end
end
function P:render()
    local q = NO.list[1]
    if not q then return end
    local w, h = self.width, self.height
    local c, over = C.rgbOf(q.id), self:isMouseOver()
    local p = 0.5 + 0.5 * math.sin(K.nowMs() / 260)
    self:drawRect(0, 0, w, h, 0.93, COL.dark[1], COL.dark[2], COL.dark[3])
    self:drawRect(0, 0, h, h, 0.22, c[1], c[2], c[3])
    self:drawRectBorder(0, 0, w, h, over and 1 or 0.55 + 0.45 * p, COL.gold[1], COL.gold[2], COL.gold[3])
    local t = tex("sk_" .. q.id)
    if t then self:drawTextureScaled(t, 8, 8, h - 16, h - 16, 1, c[1], c[2], c[3]) end
    local a, b = words(q)
    self:drawText(a, h + 10, 7, 1, 1, 1, 1, M)
    self:drawText(b, h + 10, 9 + fh(M), COL.gold[1], COL.gold[2], COL.gold[3], 1, S)
    local x = tex("close")
    local near = over and self:getMouseX() >= w - 28
    if x then self:drawTextureScaled(x, w - 22, 6, 14, 14, near and 1 or 0.6, 1, 1, 1) end
    if #NO.list > 1 then
        local n = "+" .. (#NO.list - 1)
        self:drawText(n, w - 8 - tw(n), h - fh(S) - 4, COL.dim[1], COL.dim[2], COL.dim[3], 1, S)
    end
    -- how long it still stays
    self:drawRect(0, h - 2, w * math.max(0, math.min(1, (q.till - K.nowMs()) / q.ms)), 2, 0.9, c[1], c[2], c[3])
end
function P:onMouseDown(x, y) self.down = true; return true end
function P:onMouseUp(x, y)
    if not self.down then return true end
    self.down = nil
    local q = NO.list[1]
    if not q then return true end
    if x >= self.width - 28 and y <= 28 then return NO.next() or true end
    NO.clear()
    LOG("pressed: %s", q.id)
    K.openWindow("tree", q.id)
    return true
end
function P:onMouseUpOutside(x, y) self.down = nil end

function NO.next()
    table.remove(NO.list, 1)
    local q = NO.list[1]
    if q then q.ms = NO.NEXT; q.till = K.nowMs() + q.ms else NO.clear() end
end
function NO.clear()
    NO.list = {}
    if not NO.panel then return end
    NO.panel:setVisible(false)
    NO.panel:removeFromUIManager()
    NO.panel = nil
end
-- -> true when the card is on the screen. short = AP it costs when AP is what is missing
function NO.show(id, lv, short, have)
    if not K.KNOWN[id] or not C.me() then return false end
    for i = #NO.list, 1, -1 do if NO.list[i].id == id then table.remove(NO.list, i) end end
    NO.list[#NO.list + 1] = { id = id, lv = lv, short = short or 0, have = have or 0, name = K.skillName(id), ms = NO.MS, till = K.nowMs() + NO.MS }
    if NO.panel then return true end
    local ok, err = pcall(function()
        local p = P:new()
        p:initialise()
        p:addToUIManager()
        NO.panel = p
    end)
    if not ok then K.logOnce("notice", "Notice", "the card was NOT shown: %s", tostring(err)); NO.list = {}; NO.panel = nil end
    return ok
end
function NO.tick()
    local q = NO.list[1]
    if not q then return end
    -- the window tells the same, and a level that was raised needs no card
    if WIN.instance or C.st and K.lv(C.st, q.id) > q.lv then
        if WIN.instance then NO.clear() else NO.next() end
    elseif K.nowMs() >= q.till then NO.next() end
end
if Events then
    if Events.OnTick then Events.OnTick.Add(function() NO.tick() end) end
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then NO.clear() end end) end
end

return NO
