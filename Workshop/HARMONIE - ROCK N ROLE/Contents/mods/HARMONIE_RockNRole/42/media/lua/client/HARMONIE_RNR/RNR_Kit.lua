--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: pictures first (client)
--
-- The owner's rule for every window: pixel pictures and symbols do the
-- talking, words stay short, the long words come when the mouse is on a
-- thing, and a page is cut into zones.
--   W:icon(name, x, y, size)            a symbol (tools/icons_rnr.py)
--   W:zone(x, y, w, h, icon, title, o)  a zone with its head -> the room inside
--   W:tile(x, y, w, h, icon, value, o)  a symbol with a value, words on hover
--   W:meter(x, y, w, h, share, colour)  a bar of blocks
--   W:chip(x, y, icon, text, o)         a small one in a row -> its width
--   W:artTile(x, y, size, ability, state, o)   a picture of an ability
--============================================================================

require "HARMONIE_RNR/RNR_Window"
local K = HARMONIE_RNR
local C = K.Client
local WIN = K.Window
local W, COL, T, call = WIN.Class, WIN.COL, K.T, K.call
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M = WIN.S, WIN.M

function W:icon(name, x, y, s, a, c) self:pic(name:sub(1, 3) == "ic_" and name or "ic_" .. name, x, y, s, s, a, c) end

-- o = { col, tip, right = text, rcol, ricon }  -> x, y, w, h of the room inside
function W:zone(x, y, w, h, icon, title, o)
    o = o or {}
    local c = o.col or COL.gold
    local hh = fh(S) + 12
    self:rect(x, y, w, h, 0.96, COL.panel)
    self:rect(x, y, w, hh, 0.95, COL.dark)
    self:rect(x, y, w, hh, 0.13, c)
    self:rect(x, y + hh, w, 2, 0.9, c)
    self:frame(x, y, w, h, 1, COL.line)
    local tx = x + 8
    if icon then
        local d = hh - 4
        self:icon(icon, x + 5, y + 2, d)
        tx = x + d + 11
    end
    local right = x + w - 9
    if o.right then
        self:txtR(o.right, right, y + 6, o.rcol or COL.dim)
        right = right - tw(o.right) - 6
        if o.ricon then self:icon(o.ricon, right - fh(S) - 2, y + 5, fh(S) + 2); right = right - fh(S) - 8 end
    end
    if title and title ~= "" then self:txt(fit(title, right - tx - 4), tx, y + 6, c) end
    if o.tip then self:hit(x, y, w, hh, nil, (title or "") .. "|" .. o.tip) end
    return x + 9, y + hh + 9, w - 18, h - hh - 17
end
WIN.ZONE = function() return fh(S) + 12 + 17 end      -- what a zone needs around its room

-- a bar made of blocks, like the rest of the pixel pictures
function W:meter(x, y, w, h, share, c, mark)
    share = math.max(0, math.min(1, tonumber(share) or 0))
    local n = math.max(4, math.floor(w / 7))
    local bw = w / n
    local on = share > 0 and math.max(1, math.floor(share * n + 0.5)) or 0
    for i = 1, n do
        local bx = math.floor(x + (i - 1) * bw)
        self:rect(bx, y, math.max(2, math.floor(bw) - 1), h, 1, i <= on and (c or COL.good) or COL.dark)
    end
    if mark then self:rect(math.floor(x + w * mark), y - 2, 2, h + 4, 1, COL.white) end
end
-- good = much of it: green, gold, red
function WIN.toneOf(share, turned)
    share = tonumber(share) or 0
    if turned then share = 1 - share end
    return share >= 0.6 and COL.good or share >= 0.3 and COL.gold or COL.bad
end

-- o = { c = colour of the value, bar = 0..1, bc = colour of the bar, tip, fn, sel, dim, badge = icon, pic = full picture name, tex = texture, sub }
function W:tile(x, y, w, h, icon, value, o)
    o = o or {}
    local over = (o.fn or o.tip) and self:over(x, y, w, h)
    self:rect(x, y, w, h, o.sel and 1 or over and 0.95 or 0.62, COL.gap)
    self:frame(x, y, w, h, 1, o.sel and COL.gold or over and COL.sub or COL.line)
    local bar = o.bar ~= nil and 7 or 0
    local a = o.dim and 0.35 or 1
    value = value ~= nil and tostring(value) or ""
    local function draw(px, py, d)
        if o.tex then self:drawTextureScaled(o.tex, px, py, d, d, a, 1, 1, 1)
        elseif o.pic then self:pic(o.pic, px, py, d, d, a, o.tint)
        elseif icon then self:icon(icon, px, py, d, a) end
        if o.badge then local b = math.max(14, math.floor(d * 0.45)); self:icon(o.badge, px + d - b + 3, py + d - b + 3, b) end
    end
    local c = o.dim and COL.sub or o.c or COL.text
    if w >= h * 1.6 or value == "" then
        local d = math.min(h - 8 - bar, 64)
        local px = value == "" and x + (w - d) / 2 or x + 5
        draw(px, y + (h - bar - d) / 2, d)
        if value ~= "" then
            local tx, tw2 = x + d + 11, w - d - 16
            local f = tw(value, M) <= tw2 and h >= fh(M) + 8 + bar and M or S
            local ls = not o.sub and tw(value, f) > tw2 and WIN.wrap(value, tw2, f) or { value }
            local most = math.max(1, math.floor((h - bar - 6) / fh(f)))
            if #ls > most then ls = { value } end
            local ty = y + (h - bar - fh(f) * #ls - (o.sub and fh(S) or 0)) / 2
            for i, l in ipairs(ls) do self:txt(fit(l, tw2, f), tx, ty + (i - 1) * fh(f), c, f) end
            if o.sub then self:txt(fit(o.sub, tw2), tx, ty + fh(f), COL.sub) end
        end
    else
        local d = math.min(w - 10, h - fh(S) - 8 - bar - (o.sub and fh(S) or 0), 64)
        draw(x + (w - d) / 2, y + 4, d)
        local ty = y + 5 + d
        self:txtC(fit(value, w - 6), x + w / 2, ty, c)
        if o.sub then self:txtC(fit(o.sub, w - 6), x + w / 2, ty + fh(S), COL.sub) end
    end
    if bar > 0 then self:meter(x + 5, y + h - 8, w - 10, 4, o.bar, o.bc or WIN.toneOf(o.bar)) end
    if o.fn or o.tip then self:hit(x, y, w, h, o.fn, o.tip, true) end
end
-- o = { c, tip, fn, sel, off }
function W:chip(x, y, icon, text, o)
    o = o or {}
    local h = o.h or fh(S) + 8
    local d = h - 4
    text = tostring(text or "")
    local w = (icon and d + 5 or 6) + (text ~= "" and tw(text) + 8 or 0)
    local over = o.fn and self:over(x, y, w, h)
    self:rect(x, y, w, h, o.sel and 1 or over and 0.95 or 0.6, COL.gap)
    self:frame(x, y, w, h, 1, o.sel and COL.gold or over and COL.sub or COL.line)
    if icon then self:icon(icon, x + 3, y + 2, d, o.off and 0.35 or 1) end
    if text ~= "" then self:txt(text, x + (icon and d + 6 or 7), y + 4, o.off and COL.sub or o.c or COL.text) end
    if o.fn or o.tip then self:hit(x, y, w, h, o.fn, o.tip, true) end
    return w
end
-- how an ability is used, as a symbol: ultimate, press, work, always on
function WIN.typeIcon(a)
    if K.isUlt(a) then return "crown" end
    if K.isHotbar(a) then return "press" end
    return a.type:sub(1, 1) == "C" and "tool" or "eye"
end
local MARK = { on = "yes", paused = "wait", locked = "lock" }
-- why an opened ability does nothing now
function WIN.pausedWhy(a) return K.abOff(a.id) and T("IGUI_RNR_Cond_off") or T("IGUI_RNR_PausedWhy", tostring(a.lv)) end
-- the grey of a thing that cannot be used for now
WIN.GREY = { 0.45, 0.45, 0.45 }
-- "Missing:" and a line for each thing
function C.lackTip(list)
    local s = T("IGUI_RNR_Lack")
    for _, m in ipairs(list) do s = s .. "|- " .. T(m.key) .. (m.n and " x " .. tostring(m.n) or "") end
    return s
end
-- what an ability IN A SLOT misses now ({} = can be used, or it is in no slot)
function C.lackOf(abId, state)
    if state ~= "on" or not K.Slots or not K.isHotbar(K.ABILITY[abId]) or K.Slots.left(K.Slots.on, abId) > 0 then return {} end
    for s = 1, K.SLOTS do if C.st.eq[s] == abId then return K.Slots.lack(abId) end end
    return {}
end
-- everything about an ability, for the mouse: name, facts, what it does, where it stands
function C.abilityTip(abId, state)
    local a = K.ABILITY[abId]
    local lack = C.lackOf(abId, state)
    local s = C.abilityName(abId) .. (K.isUlt(a) and "  (" .. T("IGUI_RNR_Ult") .. ")" or "") .. (#lack > 0 and "|" .. C.lackTip(lack) or "") .. "|" .. C.profName(a.prof) .. ", Lv." .. a.lv .. ", " .. C.abilityFacts(a) .. "|" .. K.desc(abId) .. "|" .. C.quote(abId)
    if state then s = s .. "|" .. T("IGUI_RNR_State_" .. state) end
    if not K.works(abId) then s = s .. "|" .. T("IGUI_RNR_NoEffectYet") end
    return s
end
-- the person of the profession and what they say -> the y below; max = lines at most
function W:quote(x, y, w, a, max)
    local pr, d = K.PROFS[a.prof], fh(S) * 2 + 4
    self:pic("p_" .. pr.id, x, y, d, d)
    self:hit(x, y, d, d, nil, C.whoTip(a.prof), true)
    local ls = WIN.wrap(C.quote(a.id), w - d - 10, S)
    local yy = #ls == 1 and y + (d - fh(S)) / 2 or y
    return math.max(y + d, self:para(C.quote(a.id), x + d + 10, yy, w - d - 10, pr.rgb, S, max))
end
function W:quoteH(w, a) return math.max(fh(S) * 2 + 4, #WIN.wrap(C.quote(a.id), w - fh(S) * 2 - 14, S) * (fh(S) + 1)) end
-- o = { fn, sel, tip, slot = number, face = true (whose it is), type = true }
function W:artTile(x, y, d, a, state, o)
    o = o or {}
    local pr = K.PROFS[a.prof]
    local over = self:over(x, y, d, d)
    if state == "ready" then self:pic("glow", x - d * 0.2, y - d * 0.2, d * 1.4, d * 1.4, 0.45 + 0.4 * self.pulse, pr.rgb) end
    -- only the four slots turn grey (o.grey), never the lists
    local lack = o.grey and C.lackOf(a.id, state) or {}
    local grey = #lack > 0
    self:pic(WIN.artOf(a), x, y, d, d, 1, grey and WIN.GREY or WIN.tintOf(state))
    if grey then self:rect(x, y, d, d, 0.5, WIN.GREY) end
    if not K.works(a.id) then self:rect(x, y, d, d, 0.45, COL.dark) end
    local c = o.sel and COL.gold or over and COL.white or grey and WIN.GREY or state == "on" and pr.rgb or state == "ready" and COL.white or COL.line
    self:frame(x, y, d, d, 1, c)
    if o.sel or state == "ready" then self:frame(x + 1, y + 1, d - 2, d - 2, 1, c) end
    local b = math.max(14, math.floor(d * 0.32))
    if o.face then self:pic("p_" .. pr.id, x + 2, y + d - b - 4, b + 2, b + 2, state == "on" and 1 or 0.6) end
    if grey then self:icon(lack[1].ic, x + (d - b * 1.3) / 2, y + (d - b * 1.3) / 2, b * 1.3) end
    if o.slot then
        self:rect(x + d - b - 1, y + 1, b, b, 0.92, COL.dark)
        self:frame(x + d - b - 1, y + 1, b, b, 1, COL.gold)
        self:txtC(tostring(o.slot), x + d - b / 2 - 1, y + 1 + (b - fh(S)) / 2, COL.gold)
    elseif MARK[state] and not (state == "on" and o.quiet) then self:icon(MARK[state], x + d - b - 1, y + 1, b) end
    if o.type then self:icon(WIN.typeIcon(a), x + d - b - 1, y + d - b - 1, b) end
    self:hit(x, y, d, d, o.fn, o.tip or function() return C.abilityTip(a.id, state) end, true)
    self.hits[#self.hits].art = WIN.artOf(a)
end
-- a picture button of the size of the others
function W:iconButton(x, y, d, icon, fn, tip, o)
    o = o or {}
    local over = fn and self:over(x, y, d, d)
    self:rect(x, y, d, d, fn and (over and 1 or 0.85) or 0.35, o.on and COL.line or COL.gap)
    self:frame(x, y, d, d, 1, o.on and COL.gold or over and COL.gold or COL.line)
    self:icon(icon, x + 3, y + 3, d - 6, fn and 1 or 0.35)
    if o.off then self:icon("no", x + d * 0.45, y + d * 0.45, d * 0.55) end
    self:hit(x, y, d, d, fn, tip, true)
end
-- the window an opened ability works in, or nil
function C.windowOf(abId)
    local d = K.FX.DEF[abId]
    if not d or not K.has(C.me(), abId) then return nil end
    if K.ABILITY[abId].type ~= "C" and d.window == "herbs" and K.Herbs then return function() K.closeWindow(); K.Herbs.open() end end
    if K.Bench and not K.isHotbar(K.ABILITY[abId]) and K.Bench.has(abId) then return function() K.closeWindow(); K.Bench.openAny(abId) end end
    return nil
end
-- chips in rows: list of { icon, text, o } -> y below them
function W:chips(x, y, w, list)
    local cx, h = x, fh(S) + 8
    for _, q in ipairs(list) do
        local cw = (q[1] and h + 1 or 6) + (q[2] ~= "" and tw(q[2]) + 8 or 0)
        if cx > x and cx + cw > x + w then cx, y = x, y + h + 4 end
        cx = cx + self:chip(cx, y, q[1], fit(q[2], w - h - 10), q[3]) + 5
    end
    return #list > 0 and y + h + 4 or y
end
-- how high they get (the same steps, nothing drawn)
function W:chipsH(w, list)
    local cx, rows, h = 0, 1, fh(S) + 8
    for _, q in ipairs(list) do
        local text = fit(q[2], w - h - 10)
        local cw = (q[1] and h + 1 or 6) + (q[2] ~= "" and tw(q[2]) + 8 or 0)
        if cx > 0 and cx + cw > w then cx, rows = 0, rows + 1 end
        cx = cx + (q[1] and h + 1 or 6) + (text ~= "" and tw(text) + 8 or 0) + 5
    end
    return #list > 0 and rows * (h + 4) or 0
end
-- how many tiles fit beside each other, and how wide they get
function WIN.grid(w, want, gap, most)
    gap = gap or 6
    local n = math.max(1, math.floor((w + gap) / (want + gap)))
    if most then n = math.min(n, most) end
    return n, math.floor((w - gap * (n - 1)) / n)
end
-- the picture of an item of the game (kept), for tiles
local texOf = {}
function WIN.itemTex(t)
    if texOf[t] == nil then
        local ok, it = pcall(instanceItem, t)
        local x = ok and it and (call(it, "getTex") or call(it, "getTexture")) or nil
        texOf[t] = x or false
        if not x then K.logOnce("itex:" .. tostring(t), "Kit", "no picture for %s", tostring(t)) end
    end
    return texOf[t] or nil
end

return W
