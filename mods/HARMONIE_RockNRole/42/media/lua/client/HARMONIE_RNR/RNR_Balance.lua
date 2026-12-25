--============================================================================
-- HARMONIE - ROCK N ROLE 1.10.0: the Balance tab (client, admins only)
--
-- Left: who the ability belongs to, a ranking of all abilities by one counter
-- and what was done last. Right: the five abilities of the profession, the
-- counters of the chosen one (small: before its last change) and its numbers
-- with - and +. The world side decides (S.RAW in RNR_Tune / RNR_Log) and keeps
-- all of it; the counters are asked for with the button.
--============================================================================

require "HARMONIE_RNR/RNR_Tabs"
require "HARMONIE_RNR/RNR_Tune"
local K = HARMONIE_RNR
local C, WIN = K.Client, K.Window
local W, COL, T = WIN.Class, WIN.COL, K.T
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M = WIN.S, WIN.M

local function num(v, digits) return string.format("%." .. (digits or 0) .. "f", tonumber(v) or 0) end
local function perHour(b, f)
    local held = (b.held or 0) / 3600
    return held > 0 and (b[f] or 0) / held or 0
end
-- counter, symbol, how it is written, its value (b = counters, a = ability, s = everything)
local STATS = {
    { "own", "people", function(v) return num(v) end, function(b, id, s) return s.own[id] or 0 end },
    { "held", "clock", function(v) return T("IGUI_RNR_Ba_h", num(v, 1)) end, function(b) return (b.held or 0) / 3600 end },
    { "open", "unlock", num, function(b) return b.open or 0 end },
    { "back", "apback", num, function(b) return b.back or 0 end },
    { "use", "press", num, function(b) return b.use or 0 end },
    { "rate", "gauge", function(v) return num(v, 1) end, function(b) return perHour(b, "use") end },
    { "no", "ban", num, function(b) return b.no or 0 end },
    { "hit", "yes", num, function(b) return b.hit or 0 end },
    { "dmg", "fist", function(v) return num(v, 1) end, function(b) return b.dmg or 0 end },
    { "save", "energy", function(v) return T("IGUI_RNR_Pc", num(v)) end, function(b) return b.save or 0 end },
    { "kill", "skull", num, function(b) return b.kill or 0 end },
    { "die", "bone", num, function(b) return b.die or 0 end },
}
WIN.STATS = STATS
for _, q in ipairs(STATS) do if q[3] == num then q[3] = function(v) return num(v) end end end

C.H.stats = function(args)
    C.stats = { list = args.list or {}, old = args.old or {}, own = args.own or {}, chars = args.chars or 0, recent = args.recent or {}, at = args.at or 0, file = args.file }
    C.gen = C.gen + 1
    WIN.rankOf = nil
end
function WIN.askStats() C.send("admin", { op = "stats" }) end

-- ------------------------------------------------------------------ changing one number
-- presses faster than the answer: count on from what was asked last
local want = {}
local function wantKey(what, abId, where) return what .. "|" .. (where or abId) end
function WIN.tuneNow(what, abId, where)
    local q = want[wantKey(what, abId, where)]
    if q and K.nowMs() < q.till then return q.n end
    return K.tuneNow(what, abId, where)
end
function WIN.tune(what, abId, where, n)
    local min, max = K.tuneSpan(what, abId, where)
    if n ~= nil and min then
        n = math.max(min, math.min(max, n))
        want[wantKey(what, abId, where)] = { n = n, till = K.nowMs() + 1500 }
    else want = {} end
    C.send("admin", { op = "tune", what = what, ab = abId, where = where, n = n })
end
-- everything that is not normal on an ability: { { word, now, normal } }
function C.changes(abId)
    local out = {}
    local function add(word, now, def, pct)
        if now == def then return end
        local a, b = tostring(now), tostring(def)
        if pct then a, b = T("IGUI_RNR_Pc", a), T("IGUI_RNR_Pc", b) end
        out[#out + 1] = { word, a, b }
    end
    for _, w in ipairs({ "ap", "cd", "dur" }) do
        local _, _, _, def = K.tuneSpan(w, abId)
        if def then add(w, K.tuneNow(w, abId), def) end
    end
    for _, d in ipairs(K.dials(abId)) do add(d[3], K.dialNow(d), d.def, d.pct) end
    return out
end
-- the chip players see on an ability whose numbers the server changed
local chips = C.factChips
function C.factChips(a)
    local out = chips(a)
    if K.abOff(a.id) then out[#out + 1] = { "ban", T("IGUI_RNR_Ba_off"), { c = COL.bad, tip = T("IGUI_RNR_Cond_off") } } end
    local list = K.tuned(a.id) and C.changes(a.id) or {}
    if #list > 0 then
        local s = T("IGUI_RNR_Ba_chipTip")
        for _, q in ipairs(list) do s = s .. "|" .. T("IGUI_RNR_Ba_line", T("IGUI_RNR_Dl_" .. q[1]), q[2], q[3]) end
        out[#out + 1] = { "gear", T("IGUI_RNR_Ba_chip"), { c = COL.extra, tip = s } }
    end
    return out
end

-- ------------------------------------------------------------------ the page
local EV = { level = "level", open = "unlock", fill = "ap", back = "apback", ap = "gift", slot = "press", use = "yes", death = "skull", admin = "gear", trade = "trade", balance = "gauge" }
local function eventWord(q)
    if q.a and K.ABILITY[q.a] then return C.abilityName(q.a) end
    if q.a and K.KNOWN[q.a] then return K.skillName(q.a) .. (q.l and " " .. tostring(q.l) or "") end
    return tostring(q.a or "")
end
local function ranking(id, up)
    local key = id .. (up and "+" or "-") .. C.gen
    if WIN.rankKey == key and WIN.rankOf then return WIN.rankOf end
    local s, q = C.stats, nil
    for _, x in ipairs(STATS) do if x[1] == id then q = x end end
    local out = {}
    for abId, a in pairs(K.ABILITY) do out[#out + 1] = { id = abId, v = q[4](s.list[abId] or {}, abId, s), n = a.prof * 10 + a.step } end
    table.sort(out, function(a, b)
        if a.v ~= b.v then
            if up then return a.v < b.v end
            return a.v > b.v
        end
        return a.n < b.n
    end)
    WIN.rankKey, WIN.rankOf = key, out
    return out
end

function W:balLeft(x, y, w, h)
    local bh = fh(S) + 10
    local s = C.stats
    self:scrolled("balance", x, y, w, h, function(cy)
        w = w - 10
        -- the file and its buttons
        local set = {
            { "Refresh", "refresh", WIN.askStats },
            { "Report", "list", function() C.send("admin", { op = "report" }) end },
            { "Clear", "ban", function()
                -- twice, it throws the counting of weeks away
                if self.sureAt and K.nowMs() - self.sureAt < 4000 then self.sureAt = nil; return C.send("admin", { op = "statsClear" }) end
                self.sureAt = K.nowMs()
                C.tell(T("IGUI_RNR_Ba_sure"), true)
            end },
        }
        local bn, bw = WIN.grid(w - 18, 130, 6)
        local rows = math.ceil(#set / bn)
        local ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + rows * (bh + 6) + fh(S), "book", T("IGUI_RNR_Ba_log"), { tip = T("IGUI_RNR_Ba_logTip") })
        for i, b in ipairs(set) do
            self:button(ix + ((i - 1) % bn) * (bw + 6), iy + math.floor((i - 1) / bn) * (bh + 6), T("IGUI_RNR_Ba_" .. b[1]), b[3], { w = bw, h = bh, icon = b[2] == "refresh" and "refresh" or "ic_" .. b[2], tip = T("IGUI_RNR_Ba_" .. b[1]) .. "|" .. T("IGUI_RNR_Ba_" .. b[1] .. "Tip") })
        end
        self:txt(fit(s and s.file and "Zomboid/Lua/" .. s.file or T("IGUI_RNR_Wait"), iw), ix, iy + rows * (bh + 6), COL.sub)
        cy = cy + WIN.ZONE() + rows * (bh + 6) + fh(S) + 8
        -- the professions
        local cols, cw = WIN.grid(w - 18, 42, 4)
        local fr = math.ceil(#K.PROFS / cols)
        ix, iy = self:zone(x, cy, w, WIN.ZONE() + fr * (cw + 4) - 4, "people", T("IGUI_RNR_Ba_jobs"), {})
        for i, pr in ipairs(K.PROFS) do
            local tx, ty = ix + ((i - 1) % cols) * (cw + 4), iy + math.floor((i - 1) / cols) * (cw + 4)
            local over, sel = self:over(tx, ty, cw, cw), self.job == i
            self:rect(tx, ty, cw, cw, sel and 0.95 or over and 0.7 or 0.3, pr.rgb)
            self:pic("p_" .. pr.id, tx + 2, ty + 2, cw - 4, cw - 4)
            self:frame(tx, ty, cw, cw, 1, sel and COL.gold or over and COL.white or pr.rgb)
            local changed = false
            for _, a in ipairs(pr.abilities) do changed = changed or K.tuned(a.id) end
            if changed then self:icon("gear", tx + cw - 17, ty + cw - 17, 16) end
            self:hit(tx, ty, cw, cw, function() self:selectJob(i); self.balAb = pr.abilities[1].id end, C.profName(i) .. (changed and "|" .. T("IGUI_RNR_Ba_chip") or ""), true)
        end
        cy = cy + WIN.ZONE() + fr * (cw + 4) + 4
        if not s then return cy end
        -- the ranking
        local id = self.balStat or "own"
        local list, lh = ranking(id, self.balUp), fh(S) + 7
        local scols, scw = WIN.grid(w - 18, 34, 4)
        local sr = math.ceil(#STATS / scols)
        local show = 12
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + sr * (scw + 4) + bh + 8 + show * lh, "chart", T("IGUI_RNR_Ba_rank", T("IGUI_RNR_St_" .. id)), { tip = T("IGUI_RNR_Ba_rankTip") })
        local write
        for i, q in ipairs(STATS) do
            if q[1] == id then write = q[3] end
            self:iconButton(ix + ((i - 1) % scols) * (scw + 4), iy + math.floor((i - 1) / scols) * (scw + 4), scw, q[2], function() self.balStat = q[1] end, T("IGUI_RNR_St_" .. q[1]) .. "|" .. T("IGUI_RNR_St_" .. q[1] .. "_t"), { on = q[1] == id })
        end
        local ry = iy + sr * (scw + 4) + 2
        self:button(ix, ry, T(self.balUp and "IGUI_RNR_Ba_up" or "IGUI_RNR_Ba_down"), function() self.balUp = not self.balUp end, { w = iw, h = bh, icon = self.balUp and "ic_to_N" or "ic_to_S", tip = T("IGUI_RNR_Ba_turn") })
        ry = ry + bh + 6
        for i = 1, show do
            local q = list[i]
            local a = q and K.ABILITY[q.id]
            if a then
                local v = write(q.v)
                local sel = q.id == self.balAb
                if sel or self:over(ix, ry, iw, lh - 1) then self:rect(ix, ry, iw, lh - 1, 0.9, COL.gap) end
                self:pic("p_" .. K.PROFS[a.prof].id, ix + 2, ry + 1, lh - 3, lh - 3)
                self:txt(fit(C.abilityName(q.id), iw - lh - 14 - tw(v)), ix + lh + 4, ry + 3, sel and COL.gold or COL.text)
                self:txtR(v, ix + iw - 4, ry + 3, COL.dim)
                self:hit(ix, ry, iw, lh - 1, function() self:selectJob(a.prof); self.balAb = q.id end, function() return C.abilityTip(q.id) end, true)
            end
            ry = ry + lh
        end
        cy = cy + WIN.ZONE() + sr * (scw + 4) + bh + 8 + show * lh + 8
        -- what was done last
        local n = math.min(20, #s.recent)
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + math.max(1, n) * lh, "list", T("IGUI_RNR_Ba_recent"), { tip = T("IGUI_RNR_Ba_recentTip") })
        if n == 0 then self:txt(T("IGUI_RNR_Ba_none"), ix, iy, COL.sub) end
        for i = 1, n do
            local q = s.recent[#s.recent + 1 - i]
            local ly = iy + (i - 1) * lh
            self:icon(EV[q.e] or "list", ix, ly, lh - 3)
            local nw = math.min(tw(q.p), math.floor(iw * 0.4))
            self:txt(fit(q.p, nw), ix + lh + 2, ly + 1, COL.sub)
            self:txt(fit(eventWord(q), iw - lh - nw - 14), ix + lh + nw + 10, ly + 1, COL.text)
            self:hit(ix, ly, iw, lh - 1, nil, T("IGUI_RNR_Ev_" .. q.e) .. "|" .. tostring(q.p) .. "|" .. eventWord(q) .. (type(q.n) == "number" and "  " .. num(q.n) or "") .. "|" .. T("IGUI_RNR_Ba_ago", num(math.max(0, s.at - (q.w or 0)), 1)), true)
        end
        return cy + WIN.ZONE() + math.max(1, n) * lh + 6
    end)
end

-- one number: symbol, words, - - value + +
function W:dialRow(x, y, w, icon, word, tip, what, abId, where, pct)
    local min, max, step, def = K.tuneSpan(what, abId, where)
    if not min then return y end
    local h = fh(S) + 14
    local now = WIN.tuneNow(what, abId, where)
    local changed = now ~= def
    self:rect(x, y, w, h, 0.62, COL.gap)
    self:frame(x, y, w, h, 1, changed and COL.gold or COL.line)
    self:icon(icon, x + 4, y + 3, h - 6)
    local b, vw = h - 4, 86
    local right = x + w - 3
    local function put(label, fn, t)
        right = right - b
        self:button(right, y + 2, label, fn, { w = b, h = b, tip = t, off = fn == nil })
        right = right - 3
    end
    local function to(n) return function() WIN.tune(what, abId, where, n) end end
    local big = step * 10
    put("x", changed and to(nil) or nil, T("IGUI_RNR_Ba_one", tostring(def)))
    right = right - 6
    put("++", now < max and to(now + big) or nil, "+" .. big)
    put("+", now < max and to(now + step) or nil, "+" .. step)
    right = right - vw
    local s = pct and T("IGUI_RNR_Pc", tostring(now)) or tostring(now)
    self:txtC(s, right + vw / 2, y + 7, changed and COL.gold or COL.white)
    right = right - 3
    put("-", now > min and to(now - step) or nil, "-" .. step)
    put("--", now > min and to(now - big) or nil, "-" .. big)
    self:txt(fit(word, right - x - h - 6), x + h + 2, y + 7, COL.text)
    self:hit(x, y, right - x, h, nil, word .. "|" .. (tip and tip .. "|" or "") .. T("IGUI_RNR_Ba_span", tostring(min), tostring(max), tostring(def)), true)
    return y + h + 4
end

function W:drawBalance(x, y, w, h)
    if not C.stats and not self.asked then self.asked = true; WIN.askStats() end
    local lw = math.floor(math.max(260, math.min(400, w * 0.30)))
    self:balLeft(x, y, lw, h)
    x, w = x + lw + 10, w - lw - 10
    self.balX = x
    local pr = K.PROFS[self.job]
    local a = K.ABILITY[self.balAb or ""]
    if not a or a.prof ~= self.job then a = pr.abilities[1]; self.balAb = a.id end
    local s = C.stats or { list = {}, old = {}, own = {}, chars = 0 }
    local bh = fh(S) + 10
    -- the five abilities
    local d = 72
    local ix, iy, iw = self:zone(x, y, w, WIN.ZONE() + d, "people", C.profName(self.job), { col = pr.rgb })
    local each = math.floor((iw + 6) / 5)
    for i, q in ipairs(pr.abilities) do
        local tx = ix + (i - 1) * each
        self:artTile(tx, iy, d, q, K.abOff(q.id) and "locked" or "on", { sel = q.id == a.id, quiet = true, fn = function() self.balAb = q.id end })
        if K.tuned(q.id) then self:icon("gear", tx + d - 22, iy + d - 22, 20) end
        local rw = each - d - 14
        if rw > 40 then
            self:txt(fit(C.abilityName(q.id), rw), tx + d + 6, iy + 4, q.id == a.id and COL.gold or COL.text)
            self:txt(fit(T("IGUI_RNR_Ba_owners", num(s.own[q.id] or 0), num(s.chars)), rw), tx + d + 6, iy + 6 + fh(S), COL.sub)
            self:meter(tx + d + 6, iy + 12 + fh(S) * 2, rw, 6, (s.own[q.id] or 0) / math.max(1, s.chars), pr.rgb)
        end
    end
    local top = y
    y = y + WIN.ZONE() + d + 8
    h = h - (y - top)
    self:scrolled("balRight", x, y, w, h, function(cy)
        w = w - 10
        -- what was counted
        local b, o = s.list[a.id] or {}, s.old[a.id]
        local cols, cw = WIN.grid(w - 18, 118, 6)
        if cols < #STATS and cols > 6 then cols, cw = WIN.grid(w - 18, 118, 6, 6) end
        local rows, th = math.ceil(#STATS / cols), fh(M) + fh(S) + 14
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + rows * (th + 6) - 6, "chart", C.abilityName(a.id), { tip = T("IGUI_RNR_Ba_countTip"), right = o and T("IGUI_RNR_Ba_before") or nil, rcol = COL.sub })
        for i, q in ipairs(STATS) do
            local v = q[4](b, a.id, s)
            local was = o and q[1] ~= "own" and q[3](q[4](o, a.id, s)) or nil
            self:tile(ix + ((i - 1) % cols) * (cw + 6), iy + math.floor((i - 1) / cols) * (th + 6), cw, th, q[2], q[3](v), { c = v > 0 and COL.white or COL.sub, sub = was and "(" .. was .. ")" or T("IGUI_RNR_St_" .. q[1]),
                tip = T("IGUI_RNR_St_" .. q[1]) .. "|" .. T("IGUI_RNR_St_" .. q[1] .. "_t") .. (was and "|" .. T("IGUI_RNR_Ba_was", was) or "") })
        end
        cy = cy + WIN.ZONE() + rows * (th + 6) + 2
        -- its numbers
        local dials = K.dials(a.id)
        local n = 0
        for _, k in ipairs({ "ap", "cd", "dur" }) do if K.tuneSpan(k, a.id) then n = n + 1 end end
        n = n + #dials
        local rh = fh(S) + 18
        local dc = w - 18 >= 940 and 2 or 1
        local dw = math.floor((w - 18 - (dc - 1) * 8) / dc)
        local text = WIN.wrap(K.desc(a.id), w - 26, S)
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + #text * (fh(S) + 1) + 6 + bh + 8 + math.ceil(n / dc) * rh, "gear", T("IGUI_RNR_Ba_numbers"), { tip = T("IGUI_RNR_Ba_numbersTip") })
        local ty = iy
        for _, l in ipairs(text) do self:txt(l, ix + 2, ty, COL.text); ty = ty + fh(S) + 1 end
        ty = ty + 6
        local off = K.abOff(a.id)
        local ow = tw(T("IGUI_RNR_Ba_isOff")) + fh(S) + 40
        self:button(ix, ty, T(off and "IGUI_RNR_Ba_isOff" or "IGUI_RNR_Ba_isOn"), function() WIN.tune("off", a.id, nil, not off and 1 or nil) end, { w = ow, h = bh, gold = not off, icon = off and "ic_ban" or "ic_yes", tip = T("IGUI_RNR_Ba_offTip") })
        self:button(ix + ow + 8, ty, T("IGUI_RNR_Ba_reset"), K.tuned(a.id) and function() WIN.tune("reset", a.id) end or nil, { h = bh, icon = "refresh", tip = T("IGUI_RNR_Ba_resetTip"), off = not K.tuned(a.id) })
        ty = ty + bh + 8
        local i = 0
        local function row(icon, word, what, where, pct)
            self:dialRow(ix + (i % dc) * (dw + 8), ty + math.floor(i / dc) * rh, dw, icon, T("IGUI_RNR_Dl_" .. word), nil, what, a.id, where, pct)
            i = i + 1
        end
        if K.tuneSpan("ap", a.id) then row("ap", "ap", "ap") end
        if K.tuneSpan("cd", a.id) then row("wait", "cd", "cd") end
        if K.tuneSpan("dur", a.id) then row("clock", "dur", "dur") end
        for _, q in ipairs(dials) do row("gauge", q[3], "num", q[1], q.pct) end
        return cy + WIN.ZONE() + #text * (fh(S) + 1) + 6 + bh + 8 + math.ceil(n / dc) * rh + 6
    end)
end

return W
