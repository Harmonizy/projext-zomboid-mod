--============================================================================
-- HARMONIE - Lifestyle Audio Tune 1.1.0: the LAT window (client)
--
-- Opened by right-clicking a Lifestyle jukebox (or the HARMONIE debug menu
-- for admins). Tabs:
--   sound   the three volumes of the Options -> Mods page (same values)
--   songs   the songs this mod adds: instruments, length, on/off, preview
--   guide   what each volume covers, how to add your own song (.ogg)
--   admin   (admins) switch added songs off for everyone, cap the
--           instrument / added-song volumes for everyone
-- Admin changes go to the server (HARMONIE_LAT_Config.lua), which sends
-- them to every player.
--============================================================================

require "ISUI/ISPanel"
HARMONIE_LAT = HARMONIE_LAT or {}
local LAT = HARMONIE_LAT
LAT.Window = LAT.Window or {}
local WIN = LAT.Window
local W = ISPanel:derive("HARMONIE_LAT_Window")

-- console.txt: "[HARMONIE_LAT][Window][SP|client|server]" lines
local function log(fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    local side = (isServer and isServer()) and "server" or ((isClient and isClient()) and "client" or "SP")
    print("[HARMONIE_LAT][Window][" .. side .. "] " .. (ok and msg or tostring(fmt)))
end
local logSeen = {}
local function logOnce(key, fmt, ...)
    if logSeen[key] then return end
    logSeen[key] = true
    log(fmt, ...)
end

WIN.TABS = { "sound", "songs", "guide", "admin" }
local WW, WH = 720, 520
local HEAD, TABH = 34, 30
local TH = {
    bg = { 0.07, 0.06, 0.10 }, head = { 0.22, 0.14, 0.30 }, card = { 0.12, 0.10, 0.16 }, line = { 0.50, 0.42, 0.62 },
    accent = { 0.98, 0.62, 0.85 }, accent2 = { 0.45, 0.85, 0.95 }, text = { 0.96, 0.95, 0.98 }, dim = { 0.66, 0.62, 0.72 },
    good = { 0.50, 0.92, 0.55 }, bad = { 1.0, 0.45, 0.42 }, bar = { 0.62, 0.38, 0.90 }, barBg = { 0.03, 0.02, 0.05 },
}

local function T(k, ...)
    local args = { ... }
    for i = 1, #args do args[i] = tostring(args[i]) end
    return getText(k, unpack(args))
end
local function fh(f) return getTextManager():getFontHeight(f or UIFont.Small) end
local function tw(s, f) return getTextManager():MeasureStringX(f or UIFont.Small, tostring(s)) end
local function fit(s, w, f)
    s = tostring(s or "")
    if tw(s, f) <= w then return s end
    while #s > 1 and tw(s .. "..", f) > w do s = s:sub(1, #s - 1) end
    return s .. ".."
end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function pct(v) return tostring(math.floor((tonumber(v) or 0) * 100 + 0.5)) end
local function mmss(sec)
    sec = math.floor(tonumber(sec) or 0)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- ------------------------------------------------------------------ open / close
function WIN.open(player, tab)
    player = player or (getSpecificPlayer and getSpecificPlayer(0))
    local w = WIN.instance
    if not w then
        local x = math.floor((getCore():getScreenWidth() - WW) / 2)
        local y = math.floor((getCore():getScreenHeight() - WH) / 2)
        w = W:new(x, y, WW, WH, player)
        w:initialise()
        w:addToUIManager()
        WIN.instance = w
    end
    w.player = player or w.player
    if tab then w:setTab(tab) end
    w:resetDraft()
    w:setVisible(true)
    w:bringToTop()
    log("opened (tab %s)", tostring(w.tab))
    return w
end
LAT.openWindow = WIN.open

function WIN.close()
    local w = WIN.instance
    if not w then return end
    w:stopPreview("window closed")
    w:setVisible(false)
    w:removeFromUIManager()
    WIN.instance = nil
    log("closed")
end

-- new server settings arrived while open: the admin draft starts again from them
function WIN.onConfig()
    local w = WIN.instance
    if w then w:resetDraft(); w:say(T("IGUI_LAT_Saved"), false) end
end

function W:new(x, y, w, h, player)
    local o = ISPanel.new(self, x, y, w, h)
    o.player = player
    o.tab = "sound"
    o.scroll = {}
    o.hits = {}
    o.moveWithMouse = true
    o.background = false
    return o
end

function W:setTab(id)
    for _, t in ipairs(WIN.TABS) do
        if t == id then
            if id == "admin" and not LAT.isAdmin(self.player) then return end
            self.tab = id
            log("tab %s", id)
            return
        end
    end
end

function W:say(text, bad) self.note = { text = text, bad = bad, at = nowMs() } end

-- admin draft = a copy of the server settings to change before Save
function W:resetDraft()
    local c = LAT.cfg and LAT.cfg() or { off = {} }
    local off = {}
    for k, v in pairs(c.off or {}) do if v then off[k] = true end end
    self.draft = { off = off, capSongs = LAT.capFor and LAT.capFor("songs") or 2, capInst = LAT.capFor and LAT.capFor("instruments") or 2 }
end

-- ------------------------------------------------------------------ preview
function W:stopPreview(why)
    local pv = self.preview
    if not pv then return end
    self.preview = nil
    pcall(function() pv.em:stopSound(pv.id) end)
    log("preview of %s stopped (%s)", tostring(pv.name), tostring(why))
end

function W:startPreview(name)
    self:stopPreview("another song")
    local p = self.player
    local em = p and p.getEmitter and p:getEmitter()
    if not em or not em.playSound then log("preview of %s not played: no emitter", tostring(name)); return end
    local ok, id = pcall(function() return em:playSound(name) end)
    if ok and id and id ~= 0 then
        self.preview = { id = id, name = name, em = em }
        log("preview of %s started", tostring(name))
    else
        self:say(T("IGUI_LAT_PreviewFail"), true)
        log("preview of %s failed: %s", tostring(name), tostring(id))
    end
end

-- ------------------------------------------------------------------ drawing kit
function W:rect(x, y, w, h, a, c) self:drawRect(x, y, w, h, a, c[1], c[2], c[3]) end
function W:frame(x, y, w, h, a, c) self:drawRectBorder(x, y, w, h, a, c[1], c[2], c[3]) end
function W:txt(s, x, y, c, f) self:drawText(tostring(s), x, y, c[1], c[2], c[3], 1, f or UIFont.Small) end
function W:txtC(s, x, y, c, f) self:drawTextCentre(tostring(s), x, y, c[1], c[2], c[3], 1, f or UIFont.Small) end
function W:txtR(s, x, y, c, f) self:drawTextRight(tostring(s), x, y, c[1], c[2], c[3], 1, f or UIFont.Small) end
function W:hit(x, y, w, h, fn, tip, drag) self.hits[#self.hits + 1] = { x = x, y = y, w = w, h = h, fn = fn, tip = tip, drag = drag } end
function W:over(x, y, w, h)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= x and mx < x + w and my >= y and my < y + h
end
function W:button(x, y, label, fn, enabled, tip, wide)
    local w = wide or (tw(label) + 22)
    local h = fh() + 10
    local on = enabled ~= false
    local over = on and self:over(x, y, w, h)
    self:rect(x, y, w, h, on and (over and 0.98 or 0.85) or 0.35, on and TH.head or TH.card)
    self:frame(x, y, w, h, on and 1 or 0.4, TH.accent)
    self:txtC(label, x + w / 2, y + 5, on and TH.text or TH.dim)
    if on then self:hit(x, y, w, h, fn, tip) elseif tip then self:hit(x, y, w, h, nil, tip) end
    return w, h
end
function W:card(x, y, w, h, title)
    self:rect(x, y, w, h, 0.92, TH.card)
    self:frame(x, y, w, h, 0.8, TH.line)
    if title then
        self:txt(fit(title, w - 14), x + 7, y + 5, TH.accent)
        self:rect(x + 6, y + fh() + 8, w - 12, 1, 0.5, TH.line)
        return y + fh() + 13
    end
    return y + 6
end
function W:wrap(s, x, y, w, c, maxY)
    local lh = fh()
    for para in (tostring(s) .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in para:gmatch("%S+") do
            local test = line == "" and word or (line .. " " .. word)
            if tw(test) > w and line ~= "" then
                if not maxY or y < maxY then self:txt(line, x, y, c) end
                y = y + lh
                line = word
            else line = test end
        end
        if line ~= "" then
            if not maxY or y < maxY then self:txt(line, x, y, c) end
            y = y + lh
        end
    end
    return y
end

-- a 0..2 volume bar: click / drag sets it, - / + step 0.05
-- get() -> value, set(v, final), cap = a line where the admin cap sits
function W:slider(x, y, w, label, tip, get, set, cap)
    local lh = fh()
    local v = get()
    self:txt(fit(label, w - 70), x, y, TH.text)
    self:txtR(pct(v) .. " / 100", x + w, y, TH.accent2)
    self:hit(x, y, w, lh, nil, tip)
    y = y + lh + 4
    local bx, bw, bh = x + 30, w - 60, 16
    self:button(x, y - 2, "-", function() set(math.max(0, v - 0.05), true) end, true, tip, 24)
    self:button(x + w - 24, y - 2, "+", function() set(math.min(2, v + 0.05), true) end, true, tip, 24)
    self:rect(bx, y, bw, bh, 0.95, TH.barBg)
    local used = math.min(v, cap or 2)
    self:rect(bx + 1, y + 1, math.max(1, (bw - 2) * used / 2), bh - 2, 0.95, TH.bar)
    if cap and cap < v then
        self:rect(bx + 1 + (bw - 2) * cap / 2, y + 1, (bw - 2) * (v - cap) / 2, bh - 2, 0.35, TH.bad)
    end
    self:rect(bx + bw / 2, y - 2, 1, bh + 4, 0.8, TH.text) -- 1.0 = default
    if cap and cap < 2 then self:rect(bx + (bw - 2) * cap / 2, y - 3, 2, bh + 6, 1, TH.bad) end
    self:frame(bx, y, bw, bh, 0.9, TH.line)
    local function at(mx, final)
        local nv = math.max(0, math.min(2, (mx - bx) / bw * 2))
        set(math.floor(nv * 20 + 0.5) / 20, final)
    end
    self:hit(bx, y - 3, bw, bh + 6, function(win) at(win:getMouseX(), false) end, tip, at)
    return y + bh + 10
end

-- ------------------------------------------------------------------ frame
function W:prerender()
    self.hits = {}
    self.tip = nil
    self:rect(0, 0, self.width, self.height, 0.97, TH.bg)
    self:frame(0, 0, self.width, self.height, 1, TH.line)
    self:rect(1, 1, self.width - 2, HEAD, 0.97, TH.head)
    self:rect(1, HEAD, self.width - 2, 2, 0.9, TH.accent)
    local title = T("IGUI_LAT_Title")
    self:txt(title, 14, 7, TH.text, UIFont.Medium)
    self:txt(T("IGUI_LAT_Sub"), 24 + tw(title, UIFont.Medium), 11, TH.accent)
    self:button(self.width - 32, 5, "X", function() WIN.close() end, true, nil, 24)
    local x, y = 10, HEAD + 6
    for _, id in ipairs(WIN.TABS) do
        if id ~= "admin" or LAT.isAdmin(self.player) then
            local label = T("IGUI_LAT_Tab_" .. id)
            local w = tw(label) + 24
            local sel = self.tab == id
            local over = self:over(x, y, w, TABH - 4)
            self:rect(x, y, w, TABH - 4, sel and 0.98 or (over and 0.8 or 0.6), sel and TH.head or TH.card)
            self:frame(x, y, w, TABH - 4, sel and 1 or 0.6, sel and TH.accent or TH.line)
            self:txt(label, x + 12, y + 5, sel and TH.text or TH.dim)
            self:hit(x, y, w, TABH - 4, function(win) win:setTab(id) end, T("IGUI_LAT_TabTip_" .. id))
            x = x + w + 6
        end
    end
end

function W:render()
    local x, y = 10, HEAD + TABH + 10
    local w, h = self.width - 20, self.height - y - 10
    local ok, err = pcall(function()
        if self.tab == "sound" then self:renderSound(x, y, w, h)
        elseif self.tab == "songs" then self:renderSongs(x, y, w, h)
        elseif self.tab == "guide" then self:renderGuide(x, y, w, h)
        elseif self.tab == "admin" then self:renderAdmin(x, y, w, h) end
    end)
    if not ok then logOnce("draw:" .. tostring(self.tab), "draw error on %s: %s", tostring(self.tab), tostring(err)) end
    if self.note and nowMs() - (self.note.at or 0) < 5000 then
        local s = self.note.text
        local nw = math.min(self.width - 40, tw(s) + 24)
        local nx = (self.width - nw) / 2
        self:rect(nx, self.height - 40, nw, fh() + 12, 0.96, TH.bg)
        self:frame(nx, self.height - 40, nw, fh() + 12, 1, self.note.bad and TH.bad or TH.good)
        self:txtC(fit(s, nw - 12), self.width / 2, self.height - 34, self.note.bad and TH.bad or TH.good)
    end
    for _, hh in ipairs(self.hits) do
        if hh.tip and self:over(hh.x, hh.y, hh.w, hh.h) then self.tip = hh.tip end
    end
    if self.tip then
        local mx, my = self:getMouseX(), self:getMouseY()
        local tWide = math.min(340, tw(self.tip) + 18)
        local lines = 1 + math.floor(tw(self.tip) / 310)
        local bx = math.min(mx + 14, self.width - tWide - 4)
        local by = math.min(my + 18, self.height - lines * fh() - 16)
        self:rect(bx, by, tWide, lines * fh() + 12, 0.97, TH.bg)
        self:frame(bx, by, tWide, lines * fh() + 12, 1, TH.accent)
        self:wrap(self.tip, bx + 9, by + 6, tWide - 18, TH.text)
    end
end

function W:onMouseDown(x, y)
    for i = #self.hits, 1, -1 do
        local hh = self.hits[i]
        if x >= hh.x and x < hh.x + hh.w and y >= hh.y and y < hh.y + hh.h then
            if hh.drag then self.dragFn = hh.drag end
            if hh.fn then
                local ok, err = pcall(hh.fn, self)
                if not ok then log("click failed: %s", tostring(err)) end
            end
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end
function W:onMouseMove(dx, dy)
    if self.dragFn then pcall(self.dragFn, self:getMouseX(), false); return true end
    return ISPanel.onMouseMove(self, dx, dy)
end
function W:onMouseMoveOutside(dx, dy)
    if self.dragFn then pcall(self.dragFn, self:getMouseX(), false); return true end
    return ISPanel.onMouseMoveOutside(self, dx, dy)
end
local function endDrag(self)
    if self.dragFn then
        local fn = self.dragFn
        self.dragFn = nil
        pcall(fn, self:getMouseX(), true)
        return true
    end
end
function W:onMouseUp(x, y)
    if endDrag(self) then return true end
    return ISPanel.onMouseUp(self, x, y)
end
function W:onMouseUpOutside(x, y)
    if endDrag(self) then return true end
    return ISPanel.onMouseUpOutside(self, x, y)
end
function W:onMouseWheel(del)
    local key = self.tab
    self.scroll[key] = math.max(0, (self.scroll[key] or 0) + del * 36)
    return true
end

-- ------------------------------------------------------------------ sound tab
function W:renderSound(x, y, w, h)
    local yy = self:card(x, y, w, h, T("IGUI_LAT_Sound_Title"))
    yy = self:wrap(T("IGUI_LAT_Sound_Why"), x + 12, yy + 2, w - 24, TH.dim) + 10
    local sw = w - 24
    yy = self:slider(x + 12, yy, sw, T("UI_options_HARMONIE_LAT_volume"), T("UI_options_HARMONIE_LAT_volume_tooltip"),
        function() return LAT.mainValue and LAT.mainValue() or 1 end,
        function(v, final) if LAT.setMain then LAT.setMain(v, final) end end) + 6
    local capI = LAT.capFor and LAT.capFor("instruments") or 2
    yy = self:slider(x + 12, yy, sw, T("UI_options_HARMONIE_LAT_instruments"), T("UI_options_HARMONIE_LAT_instruments_tooltip"),
        function() return (LAT.groupValue and LAT.groupValue.instruments) or 1 end,
        function(v, final) if LAT.setGroup then LAT.setGroup("instruments", v, final) end end, capI) + 6
    local capS = LAT.capFor and LAT.capFor("songs") or 2
    yy = self:slider(x + 12, yy, sw, T("UI_options_HARMONIE_LAT_songs"), T("UI_options_HARMONIE_LAT_songs_tooltip"),
        function() return (LAT.groupValue and LAT.groupValue.songs) or 1 end,
        function(v, final) if LAT.setGroup then LAT.setGroup("songs", v, final) end end, capS) + 6
    if capI < 2 or capS < 2 then
        yy = self:wrap(T("IGUI_LAT_CapNote", pct(capI), pct(capS)), x + 12, yy, w - 24, TH.bad) + 4
    end
    if not (LAT.setGroup and LAT.groupValue and LAT.groupValue.instruments) then
        self:wrap(T("IGUI_LAT_NoGroups"), x + 12, yy, w - 24, TH.bad)
    end
end

-- ------------------------------------------------------------------ songs tab
local function instNames(song)
    local out = {}
    for _, id in ipairs(song.inst or {}) do out[#out + 1] = T("IGUI_LAT_Inst_" .. id) end
    return table.concat(out, ", ")
end
function W:renderSongs(x, y, w, h)
    local yy = self:card(x, y, w, h, T("IGUI_LAT_Songs_Title"))
    yy = self:wrap(T("IGUI_LAT_Songs_Why"), x + 12, yy + 2, w - 24, TH.dim) + 6
    local off = (LAT.cfg and LAT.cfg().off) or {}
    local rowH = fh() * 2 + 12
    local top, bottom = yy, y + h - 6
    local sy = yy - (self.scroll.songs or 0)
    self:setStencilRect(x + 2, top, w - 4, bottom - top)
    for _, song in ipairs(LAT.SONGS or {}) do
        if sy + rowH > top and sy < bottom then
            local isOff = off[song.sound]
            self:rect(x + 8, sy, w - 16, rowH - 4, 0.6, TH.bg)
            self:frame(x + 8, sy, w - 16, rowH - 4, 0.6, isOff and TH.bad or TH.line)
            self:txt(fit(song.name, w - 260), x + 16, sy + 4, isOff and TH.dim or TH.text)
            self:txt(fit(T("IGUI_LAT_Song_Inst", instNames(song)), w - 260), x + 16, sy + 4 + fh(), TH.dim)
            self:txtR(mmss(song.length), x + w - 196, sy + 4, TH.accent2)
            local stateKey = isOff and "IGUI_LAT_Song_Off" or "IGUI_LAT_Song_On"
            self:txtR(T(stateKey), x + w - 196, sy + 4 + fh(), isOff and TH.bad or TH.good)
            local playing = self.preview and self.preview.name == song.sound
            if sy >= top and sy + rowH <= bottom then
                if playing then
                    self:button(x + w - 180, sy + 6, T("IGUI_LAT_Stop"), function(win) win:stopPreview("Stop pressed") end, true, T("IGUI_LAT_StopTip"), 160)
                else
                    self:button(x + w - 180, sy + 6, T("IGUI_LAT_Preview"), function(win) win:startPreview(song.sound) end, true, T("IGUI_LAT_PreviewTip"), 160)
                end
            end
        end
        sy = sy + rowH
    end
    self:clearStencilRect()
    local total = #(LAT.SONGS or {}) * rowH
    local maxScroll = math.max(0, total - (bottom - top))
    if (self.scroll.songs or 0) > maxScroll then self.scroll.songs = maxScroll end
    if not LAT.SONGS then self:wrap(T("IGUI_LAT_NoSongs"), x + 12, yy, w - 24, TH.bad) end
end

-- ------------------------------------------------------------------ guide tab
function W:renderGuide(x, y, w, h)
    local yy = self:card(x, y, w, h, T("IGUI_LAT_Guide_Title")) - (self.scroll.guide or 0)
    local bottom = y + h - 6
    self:setStencilRect(x + 2, y + fh() + 12, w - 4, bottom - y - fh() - 12)
    for i = 1, 6 do
        local head = T("IGUI_LAT_Guide_H" .. i)
        self:txt(head, x + 12, yy + 4, TH.accent2)
        yy = self:wrap(T("IGUI_LAT_Guide_" .. i), x + 12, yy + 4 + fh(), w - 24, TH.text) + 8
    end
    self:clearStencilRect()
end

-- ------------------------------------------------------------------ admin tab
function W:renderAdmin(x, y, w, h)
    if not LAT.isAdmin(self.player) then self.tab = "sound"; return end
    local d = self.draft or {}
    local half = math.floor((w - 10) / 2)
    -- left: songs on / off for everyone
    local yy = self:card(x, y, half, h, T("IGUI_LAT_Admin_Songs"))
    yy = self:wrap(T("IGUI_LAT_Admin_SongsWhy"), x + 10, yy + 2, half - 20, TH.dim) + 6
    for _, song in ipairs(LAT.SONGS or {}) do
        local isOff = d.off and d.off[song.sound]
        local bw = 70
        self:button(x + 10, yy, isOff and T("IGUI_LAT_Off") or T("IGUI_LAT_On"), function(win)
            win.draft.off = win.draft.off or {}
            if win.draft.off[song.sound] then win.draft.off[song.sound] = nil else win.draft.off[song.sound] = true end
            log("admin draft: %s %s", song.sound, win.draft.off[song.sound] and "off" or "on")
        end, true, T("IGUI_LAT_Admin_ToggleTip"), bw)
        self:txt(fit(song.name, half - bw - 30), x + 18 + bw, yy + 5, isOff and TH.bad or TH.text)
        yy = yy + fh() + 14
    end
    -- right: caps + save
    local rx = x + half + 10
    local ry = self:card(rx, y, half, h, T("IGUI_LAT_Admin_Caps"))
    ry = self:wrap(T("IGUI_LAT_Admin_CapsWhy"), rx + 10, ry + 2, half - 20, TH.dim) + 8
    ry = self:slider(rx + 10, ry, half - 20, T("UI_options_HARMONIE_LAT_instruments"), T("IGUI_LAT_Admin_CapTip"),
        function() return d.capInst or 2 end, function(v) d.capInst = v end) + 6
    ry = self:slider(rx + 10, ry, half - 20, T("UI_options_HARMONIE_LAT_songs"), T("IGUI_LAT_Admin_CapTip"),
        function() return d.capSongs or 2 end, function(v) d.capSongs = v end) + 12
    local bw = self:button(rx + 10, ry, T("IGUI_LAT_Admin_Save"), function(win)
        local sent = LAT.sendSet and LAT.sendSet(win.player, { off = win.draft.off, capSongs = win.draft.capSongs, capInst = win.draft.capInst })
        win:say(sent and T("IGUI_LAT_Admin_Sent") or T("IGUI_LAT_Admin_NotSent"), not sent)
    end, true, T("IGUI_LAT_Admin_SaveTip"))
    self:button(rx + 20 + bw, ry, T("IGUI_LAT_Admin_Undo"), function(win)
        win:resetDraft()
        log("admin draft reset to the server's settings")
    end, true, T("IGUI_LAT_Admin_UndoTip"))
end

-- ------------------------------------------------------------------ right-click
-- A Lifestyle jukebox: Lifestyle itself checks the sprite property
-- CustomName == "Jukebox" (LSJukeboxReplace / LSservercmdhandler /
-- ContextSelfNames, read from the owner's copy 2026-12-19; the gramophone is
-- a Jukebox with GroupName "Gramophone"). Kept: a looser "jukebox" in the
-- sprite name / GroupName as a fallback. The first match is logged.
local function propVal(props, k)
    if not props then return nil end
    local ok, v = pcall(function() return props:has(k) and props:get(k) or nil end)
    if ok then return v end
    return nil
end
function WIN.isJukebox(obj)
    if not obj then return false end
    local sp = obj.getSprite and obj:getSprite()
    local name = sp and sp.getName and sp:getName() or ""
    local props = sp and sp.getProperties and sp:getProperties()
    local cn, gn = propVal(props, "CustomName"), propVal(props, "GroupName")
    if cn == "Jukebox" then
        logOnce("juke:" .. tostring(name), "jukebox found: sprite %s, GroupName %s", tostring(name), tostring(gn))
        return true
    end
    local all = (tostring(name) .. " " .. tostring(cn or "") .. " " .. tostring(gn or "")):lower()
    if all:find("jukebox", 1, true) then
        logOnce("juke:" .. tostring(name), "jukebox found: sprite %s, CustomName %s, GroupName %s", tostring(name), tostring(cn), tostring(gn))
        return true
    end
    return false
end
local function findJukebox(worldobjects)
    for _, o in ipairs(worldobjects or {}) do
        if WIN.isJukebox(o) then return o end
        local sq = o and o.getSquare and o:getSquare()
        local objs = sq and sq:getObjects()
        if objs then
            for i = 0, objs:size() - 1 do
                local so = objs:get(i)
                if WIN.isJukebox(so) then return so end
            end
        end
    end
    return nil
end
local function onWorldMenu(playerNum, context, worldobjects, test)
    if test then return end
    local juke = findJukebox(worldobjects)
    if not juke then return end
    local player = getSpecificPlayer(playerNum)
    context:addOption(T("ContextMenu_HARMONIE_LAT_Open"), player, function(p) WIN.open(p, "sound") end)
end
Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(onWorldMenu, "LAT"))

-- admins: open from the HARMONIE debug menu too (only when another HARMONIE
-- mod brought the hub; LAT does not carry it)
local function debugMenu(add, player, target)
    if target or not LAT.isAdmin(player) then return end
    add(T("IGUI_LAT_Debug_Open"), function(p) WIN.open(p, "admin") end)
end
local function registerDebug()
    if HARMONIE_RegisterDebug then
        HARMONIE_RegisterDebug("LAT", debugMenu)
        logOnce("dbg", "added to the HARMONIE debug menu")
    end
end
Events.OnGameBoot.Add(registerDebug)
Events.OnGameStart.Add(registerDebug)
