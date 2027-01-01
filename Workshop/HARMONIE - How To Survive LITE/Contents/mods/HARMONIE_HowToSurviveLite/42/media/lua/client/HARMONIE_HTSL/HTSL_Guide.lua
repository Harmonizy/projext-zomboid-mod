--============================================================================
-- How to Survive LITE: the guide window (the icon, right-click the world, or a
-- key from Options > Mods). Pages: the state of you and of players near you,
-- illnesses, symptoms and their relief, treatments, the rules. Everything is read from H.ILLS / H.MEDS and the sandbox, so the
-- guide never says something else than the mod does; no numbers in the texts.
--
-- build() makes a list of things to draw (self.right / self.left) once a
-- second or after a click; render() only draws the part you can see.
--============================================================================
require "ISUI/ISPanel"
require "HARMONIE_HTSL/HTSL_Moodles"
local H = HARMONIE_HTSL
local E, C, T, M = H.Engine, H.Client, H.T, H.Moodles
local num, pc = M.num, M.pc
H.Guide = H.Guide or {}
local G = H.Guide
G.PAGES = { "me", "ills", "syms", "meds", "rules" }
G.KINDS = { "modern", "skin", "fresh", "trad", "poultice", "food", "care" }
local W = ISPanel:derive("HARMONIE_HTSL_Guide")
G.Class = W
local function LOG(fmt, ...) H.log("Guide", fmt, ...) end

local COL = { bg = { 0.05, 0.06, 0.08 }, bar = { 0.10, 0.12, 0.16 }, line = { 0.26, 0.30, 0.38 }, sel = { 0.20, 0.30, 0.44 }, over = { 0.15, 0.19, 0.26 },
    text = { 0.92, 0.93, 0.95 }, dim = { 0.62, 0.67, 0.75 }, head = { 1.0, 0.78, 0.36 }, good = { 0.50, 0.88, 0.55 }, bad = { 1.0, 0.50, 0.44 } }
local S, L = UIFont.Small, UIFont.Medium
local function fh(f) return getTextManager():getFontHeight(f or S) end
local function tw(s, f) return getTextManager():MeasureStringX(f or S, s) end

-- one letter with its Thai vowel and tone marks. In the game a Thai letter is
-- one char with its code point; plain Lua (tests) has UTF-8 bytes
local function letters(word)
    local out, i, lead = {}, 1, false
    while i <= #word do
        local b, n = word:byte(i), 1
        local cp = b
        if b >= 194 and b <= 244 and (word:byte(i + 1) or 0) >= 128 and (word:byte(i + 1) or 0) <= 191 then
            n = b >= 240 and 4 or b >= 224 and 3 or 2
            cp = b % (n == 2 and 32 or n == 3 and 16 or 8)
            for k = 1, n - 1 do cp = cp * 64 + (word:byte(i + k) or 128) - 128 end
        end
        local ch = word:sub(i, i + n - 1)
        i = i + n
        local mark = cp == 0x0E31 or cp >= 0x0E33 and cp <= 0x0E3A or cp >= 0x0E47 and cp <= 0x0E4E
        if (mark or lead) and #out > 0 then out[#out] = out[#out] .. ch else out[#out + 1] = ch end
        lead = cp >= 0x0E40 and cp <= 0x0E44
    end
    return out
end
function G.wrap(s, w, f)
    local lines, cur = {}, ""
    for word in s:gmatch("%S+%s*") do
        if tw(cur .. word, f) <= w then cur = cur .. word
        elseif tw(word, f) <= w then
            lines[#lines + 1] = cur
            cur = word
        else
            for _, ch in ipairs(letters(word)) do
                if cur ~= "" and tw(cur .. ch, f) > w then lines[#lines + 1] = cur; cur = ch else cur = cur .. ch end
            end
        end
    end
    lines[#lines + 1] = cur
    return lines
end

-- ------------------------------------------------------------------ a page
-- things to draw: { x, y, w, h, s = text, c = colour, f = font, t = picture,
-- fn = click, box = true }
local P = {}
P.__index = P
local function page(w) return setmetatable({ w = w, y = 0, n = 0 }, P) end
function P:put(o) self.n = self.n + 1; self[self.n] = o; return o end
function P:gap(k) self.y = self.y + math.floor(fh() * (k or 0.5)) end
function P:text(s, c, f, x)
    x = x or 0
    for _, line in ipairs(G.wrap(s, self.w - x, f)) do
        self:put({ x = x, y = self.y, w = self.w - x, h = fh(f), s = line, c = c or COL.text, f = f or S })
        self.y = self.y + fh(f) + 1
    end
end
function P:head(s)
    self:gap(0.6)
    self:text(s, COL.head)
    self:put({ x = 0, y = self.y, w = self.w, h = 1, c = COL.line, line = true })
    self.y = self.y + 4
end
-- picture + text buttons, as many on a line as fit
function P:chips(list, x0)
    local size = fh() + 6
    local x = x0
    for _, k in ipairs(list) do
        local w = size + tw(k.s) + 12
        if x > x0 and x + w > self.w then x = x0; self.y = self.y + size + 3 end
        self:put({ x = x, y = self.y, w = w, h = size, s = k.s, c = k.c or COL.text, f = S, t = k.t, fn = k.fn, box = true })
        x = x + w + 6
    end
    if #list > 0 then self.y = self.y + size + 5 end
end
-- a table row: picture, name, words on the right
function P:row(t, s, right, fn, c, sel, x)
    local size = fh() + 8
    x = x or 0
    self:put({ x = x, y = self.y, w = self.w - x, h = size, s = s, c = c or COL.text, f = S, t = t, right = right, fn = fn, sel = sel, box = fn ~= nil and sel == nil })
    self.y = self.y + size + (sel == nil and 3 or 0)
end

local function illPic(id) return getTexture("media/ui/Moodles/128/HTSL_" .. H.ILLS[id].option .. ".png") end
local function medPic(g) return M.picture(H.MEDS[g].items[1]) end
local function on(id) return H.sv(H.ILLS[id].option) == true end
function G.symText(s, d)
    local fx = d.fx
    if s == "stamina" then return T("IGUI_HTSL_G_Stamina", pc(fx.stamina)) end
    if s == "bleed" then return T("IGUI_HTSL_G_Bleed", num(fx.health), num(tonumber(H.sv("HealthFloor")) or 50) .. "%") end
    if fx.noise and fx.noise.kind == s then return T("IGUI_HTSL_G_Noise", num(fx.noise.every), num(fx.noise.radius)) end
    for stat, name in pairs(H.SYMPTOM) do
        if name == s then
            local more, least = fx.more and fx.more[stat], fx.least and fx.least[stat]
            local whole = stat == "PAIN" or stat == "UNHAPPINESS" or stat == "PANIC"
            if more then return T("IGUI_HTSL_G_More", num(more * (whole and 1 or 100)) .. "%") end
            return T("IGUI_HTSL_G_Least", num(least * (whole and 1 or 100)) .. "%")
        end
    end
    return ""
end
local function byHours(d)
    local out = {}
    for _, g in ipairs(H.MED_ORDER) do if E.healOf(g, d) > 0 then out[#out + 1] = { g = g, h = E.healOf(g, d) } end end
    table.sort(out, function(a, b) if a.h ~= b.h then return a.h > b.h end return a.g < b.g end)
    return out
end
local function relief(w, s)
    local out = {}
    for _, g in ipairs(H.MED_ORDER) do
        local x = E.easeHours(g)
        if E.easesSym(g, s) then out[#out + 1] = { x = x, g = g, t = medPic(g), s = M.med(g) .. "  " .. T("IGUI_HTSL_G_H", num(x)), fn = function() w:go("meds", g) end } end
    end
    table.sort(out, function(a, b) if a.x ~= b.x then return a.x > b.x end return a.g < b.g end)
    return out
end

-- how somebody is now: you, or a player near you
function G.statusPage(w, b, who)
    b:text(who.name, COL.head, L)
    local st = who.st
    if not st then b:text(T("IGUI_HTSL_No_server"), COL.dim); return end
    local function open(name, id) return function() w:go(name, id) end end
    local first, any = true, false
    for _, id in ipairs(H.ILL_ORDER) do
        local ill, d = st.sick[id], H.ILLS[id]
        if ill and on(id) then
            if first then b:head(T("IGUI_HTSL_S_Ills")); first = false end
            any = true
            b:row(illPic(id), M.illName(d), T("IGUI_HTSL_S_Left", num(math.max(1, math.ceil(ill.t))), num(E.hours(d))), open("ills", id), COL.bad)
            local after, x = E.nextOf(d), fh()
            if not after then b:text(T("IGUI_HTSL_G_NoAfter"), COL.good, nil, x)
            elseif E.treated(st, d) then b:text(T("IGUI_HTSL_Treated"), COL.good, nil, x)
            else
                b:text(T("IGUI_HTSL_Untreated", num(ill.c or 0), num(E.goal(d))), nil, nil, x)
                b:text(T("IGUI_HTSL_Next", M.illName(after)), COL.head, nil, x)
            end
            if st.on[id] then b:text(T("IGUI_HTSL_S_Rest", num(st.on[id])), COL.good, nil, x) end
            b:gap(0.3)
        end
    end
    local sym = {}
    for id in pairs(st.sick) do if on(id) then for s in pairs(E.symptoms(H.ILLS[id])) do sym[s] = true end end end
    first = true
    for _, s in ipairs(H.SYMPTOMS) do
        if sym[s] then
            if first then b:head(T("IGUI_HTSL_S_Syms")); first = false end
            local h = 0
            for g, left in pairs(st.ease) do if E.easesSym(g, s) then h = math.max(h, left) end end
            b:row(nil, M.sym(s), h > 0 and T("IGUI_HTSL_S_Stopped", num(math.ceil(h))) or T("IGUI_HTSL_S_Active"), open("syms", s), h > 0 and COL.good or COL.bad)
        end
    end
    first = true
    for _, id in ipairs(H.ILL_ORDER) do
        local v = st.gauge[id]
        if v and on(id) then
            if first then b:head(T("IGUI_HTSL_S_Bars")); first = false end
            any = true
            b:row(illPic(id), M.illName(H.ILLS[id]), num(v) .. "%", open("ills", id), v >= 60 and COL.head or nil)
        end
    end
    if not any then b:gap(0.5); b:text(T("IGUI_HTSL_G_Healthy"), COL.good) end
    first = true
    for _, g in ipairs(H.MED_ORDER) do
        if st.cd[g] then
            if first then b:head(T("IGUI_HTSL_S_Wait")); first = false end
            b:row(medPic(g), M.med(g), T("IGUI_HTSL_G_Wait", num(math.ceil(st.cd[g]))), open("meds", g))
        end
    end
end
function G.illPage(w, b, id, st)
    local d = H.ILLS[id]
    local top, big = b.y, fh() * 3
    b:put({ x = b.w - big, y = top, w = big, h = big, t = illPic(id), pic = true })
    b.w = b.w - big - 10
    b:text(M.illName(d), COL.head, L)
    b:text(T("IGUI_HTSL_Ill_" .. id .. "_desc"))
    b.w = b.w + big + 10
    b.y = math.max(b.y, top + big)
    local ill = st and st.sick[id]
    if ill then
        b:text(T("IGUI_HTSL_G_Have", num(ill.t)) .. "  " .. T("IGUI_HTSL_G_Done", num(ill.c or 0), num(E.goal(d))), COL.bad)
    elseif st and st.gauge[id] then b:text(T("IGUI_HTSL_G_Gauge", num(st.gauge[id])), COL.head) end
    b:head(T("IGUI_HTSL_G_Cause"))
    b:text(T("IGUI_HTSL_Ill_" .. id .. "_cause"))
    b:head(T("IGUI_HTSL_G_Time"))
    b:text(T("IGUI_HTSL_G_Hours", num(E.hours(d)), num(E.goal(d))))
    local after = E.nextOf(d)
    if after then
        b:text(T("IGUI_HTSL_G_After"), COL.bad)
        b:chips({ { t = illPic(after.id), s = M.illName(after), fn = function() w:go("ills", after.id) end } }, 0)
    else b:text(T("IGUI_HTSL_G_NoAfter"), COL.good) end
    b:head(T("IGUI_HTSL_G_Syms"))
    local mine = E.symptoms(d)
    for _, s in ipairs(H.SYMPTOMS) do
        if mine[s] then
            b:text(M.sym(s) .. ": " .. G.symText(s, d))
            b:chips(relief(w, s), fh())
        end
    end
    b:head(T("IGUI_HTSL_G_Cures"))
    if (d.rest or 0) > 0 then b:text(T("IGUI_HTSL_Rest_" .. d.how, num(d.rest * (tonumber(H.sv("TreatPower")) or 100) / 100)), COL.good)
    else b:text(T("IGUI_HTSL_G_NoRest"), COL.dim) end
    b:gap(0.2)
    for _, k in ipairs(byHours(d)) do
        local wait = st and st.cd[k.g]
        b:row(medPic(k.g), M.med(k.g), T("IGUI_HTSL_G_Off", num(k.h)) .. "   " .. (wait and T("IGUI_HTSL_G_Wait", num(math.ceil(wait))) or T("IGUI_HTSL_G_Cd", num(E.cooldown(k.g)))),
            function() w:go("meds", k.g) end, wait and COL.dim or nil)
    end
end
function G.symPage(w, b, s)
    b:text(M.sym(s), COL.head, L)
    b:text(T("IGUI_HTSL_G_SymHow"), COL.dim)
    b:head(T("IGUI_HTSL_G_Relief"))
    b:chips(relief(w, s), 0)
    b:head(T("IGUI_HTSL_G_From"))
    for _, id in ipairs(H.ILL_ORDER) do
        local d = H.ILLS[id]
        if on(id) and E.symptoms(d)[s] then b:row(illPic(id), M.illName(d), G.symText(s, d), function() w:go("ills", id) end) end
    end
end
function G.medPage(w, b, g, st)
    local m = H.MEDS[g]
    b:text(M.med(g), COL.head, L)
    b:text(T("IGUI_HTSL_Kind_" .. m.kind), COL.dim)
    b:text(T("IGUI_HTSL_G_Cd", num(E.cooldown(g))))
    if st and st.cd[g] then b:text(T("IGUI_HTSL_G_Wait", num(math.ceil(st.cd[g]))), COL.bad) end
    if m.kind == "modern" and on("addiction") then b:text(T("IGUI_HTSL_CoolAbuse", num(H.ABUSE)), COL.bad) end
    b:text(T(m.menu and "IGUI_HTSL_G_UseMenu" or "IGUI_HTSL_G_UseEat"))
    local items = {}
    for _, ft in ipairs(m.items) do
        local sc = ScriptManager and ScriptManager.instance and H.call(ScriptManager.instance, "getItem", ft)
        local name = H.call(sc, "getDisplayName")
        if name then items[#items + 1] = { t = M.picture(ft), s = tostring(name) } end
    end
    if #items > 0 then b:head(T("IGUI_HTSL_G_Items")); b:chips(items, 0) end
    local first = true
    for _, id in ipairs(H.ILL_ORDER) do
        local h = E.healOf(g, H.ILLS[id])
        if h > 0 and on(id) then
            if first then b:head(T("IGUI_HTSL_G_Treats")); first = false end
            b:row(illPic(id), M.illName(H.ILLS[id]), T("IGUI_HTSL_G_Off", num(h)), function() w:go("ills", id) end)
        end
    end
    first = true
    for _, s in ipairs(H.SYMPTOMS) do
        if E.easesSym(g, s) then
            if first then b:head(T("IGUI_HTSL_G_Eases")); first = false end
            b:row(nil, M.sym(s), T("IGUI_HTSL_G_EaseFor", num(E.easeHours(g))), function() w:go("syms", s) end)
        end
    end
end
function G.rulesPage(w, b)
    b:text(T("IGUI_HTSL_G_Page_rules"), COL.head, L)
    local arg = { [3] = pc((tonumber(H.sv("TreatedAt")) or 50) / 100), [6] = num(H.ABUSE), [8] = num(tonumber(H.sv("HealthFloor")) or 50) .. "%" }
    for i = 1, 9 do
        b:gap(0.4)
        local text = arg[i] and T("IGUI_HTSL_G_Rule" .. i, arg[i]) or T("IGUI_HTSL_G_Rule" .. i)
        b:text(string.format("%d. ", i) .. text)
    end
    b:head(T("IGUI_HTSL_G_Kinds"))
    for _, k in ipairs(G.KINDS) do b:text(T("IGUI_HTSL_Kind_" .. k)) end
end

-- admins and -debug only (owner 2026-12-26): the same options as the right-click
-- debug menu, as buttons, and below them what they did. The server checks again.
function G.debugPage(w, b, who)
    local me, st = who.id == "me", who.st
    b:text(T("IGUI_HTSL_G_Page_debug") .. ": " .. who.name, COL.head, L)
    b:text(T("IGUI_HTSL_D_Note"), COL.dim)
    if me and H.call(w.player, "isGodMod") == true then b:text(T("IGUI_HTSL_Say_god"), COL.bad)
    elseif who.god then b:text(T("IGUI_HTSL_Say_godOther"), COL.bad) end
    local function go(fn) return function() fn(w.player); w.at = 0 end end
    local ills, other = {}, {}
    if H.Menu and H.Menu.options then
        H.Menu.options(function(label, fn, folder, id)
            local list = folder and ills or other
            if not id or on(id) then list[#list + 1] = { s = label, t = id and illPic(id) or nil, c = id and st and st.sick[id] and COL.bad or nil, fn = go(fn) } end
        end, w.player, not me and who.id or nil)
    end
    b:head(T("IGUI_HTSL_Dbg_Ills"))
    b:chips(ills, 0)
    b:head(T("IGUI_HTSL_D_Other"))
    b:chips(other, 0)
    b:gap(1)
    G.statusPage(w, b, who)
end

-- ------------------------------------------------------------------ window
function W:new(x, y, w, h, p)
    local o = ISPanel.new(self, x, y, w, h)
    o.background = false
    o.moveWithMouse = true
    o.player = p
    o.scroll = { left = 0, right = 0 }
    o.people = {}
    o.page, o.pick = G.page or "me", G.pick or {}
    return o
end
-- the list on the left: ids of this page
function W:ids()
    local out = {}
    if self.page == "me" or self.page == "debug" then for _, o in ipairs(self.people) do out[#out + 1] = o.id end
    elseif self.page == "ills" then for _, id in ipairs(H.ILL_ORDER) do if on(id) then out[#out + 1] = id end end
    elseif self.page == "syms" then
        for _, s in ipairs(H.SYMPTOMS) do out[#out + 1] = s end
    elseif self.page == "meds" then
        for _, k in ipairs(G.KINDS) do for _, g in ipairs(H.MED_ORDER) do if H.MEDS[g].kind == k then out[#out + 1] = g end end end
    end
    return out
end
function W:go(name, id)
    local same = self.page == name
    self.page, G.page = name, name
    if id then self.pick[name] = id; G.pick = self.pick end
    self.scroll.right = 0
    if not same then self.scroll.left = 0 end
    self.show = id ~= nil and not same      -- the list moves to it
    self.at = 0
end
function W:sizes()
    local f = fh()
    self.titleH, self.tabH, self.pad = f + 10, f + 12, 10
    self.top = self.titleH + self.tabH + self.pad
    self.bodyH = self.height - self.top - self.pad
    self.leftW = self.page == "rules" and 0 or math.floor(self.width * 0.32)
    self.rx = self.leftW > 0 and self.pad * 2 + self.leftW or self.pad
    self.rw = self.width - self.rx - self.pad
end
function W:build()
    self.admin = H.on() and H.isAdmin(self.player)
    if self.page == "debug" and not self.admin then self.page, G.page = "me", "me" end
    self:sizes()
    local st = H.on() and C.state(self.player) or nil
    self.people = { { id = "me", name = T("IGUI_HTSL_S_You"), st = st } }
    if (self.page == "me" or self.page == "debug") and H.on() then for _, o in ipairs(C.near(self.player, self.page == "debug")) do self.people[#self.people + 1] = o end end
    local ids = self:ids()
    local pick, there = self.pick[self.page], false
    for _, id in ipairs(ids) do there = there or id == pick end
    if not there then
        pick = ids[1]
        -- the first time: what you have now
        if self.page == "ills" and st then for _, id in ipairs(ids) do if st.sick[id] then pick = id; break end end end
        self.pick[self.page] = pick
    end
    local l, r = page(self.leftW - 12), page(self.rw - 14)
    local kind
    for i, id in ipairs(ids) do
        local s, t, c, right
        if self.page == "me" or self.page == "debug" then
            local o, n = self.people[i], 0
            for _ in pairs(o.st and o.st.sick or {}) do n = n + 1 end
            s = o.name
            if n > 0 then c, right = COL.bad, T("IGUI_HTSL_S_N", tostring(n)) end
            if id == pick then (self.page == "debug" and G.debugPage or G.statusPage)(self, r, o) end
        elseif self.page == "ills" then
            s, t = M.illName(H.ILLS[id]), illPic(id)
            if st and st.sick[id] then c, right = COL.bad, T("IGUI_HTSL_G_Now")
            elseif st and st.gauge[id] then c, right = COL.head, num(st.gauge[id]) .. "%" end
        elseif self.page == "meds" then
            s, t = M.med(id), medPic(id)
            if H.MEDS[id].kind ~= kind then kind = H.MEDS[id].kind; l:gap(0.3); l:text(T("IGUI_HTSL_G_Kind_" .. kind), COL.head) end
            if st and st.cd[id] then c, right = COL.dim, T("IGUI_HTSL_G_H", num(math.ceil(st.cd[id]))) end
        else s = M.sym(id) end
        if id == pick and self.show then
            if l.y < self.scroll.left or l.y > self.scroll.left + self.bodyH - 40 then self.scroll.left = l.y - self.bodyH / 3 end
            self.show = false
        end
        l:row(t, s, right, function() self:go(self.page, id) end, c, id == pick)
    end
    if self.page == "me" then
        local range = tonumber(H.sv("StatusRange")) or 0
        l:gap(0.5)
        l:text(range > 0 and T(#ids > 1 and "IGUI_HTSL_S_Range" or "IGUI_HTSL_S_Alone", num(range)) or T("IGUI_HTSL_S_Off"), COL.dim)
    elseif self.page == "ills" and pick then G.illPage(self, r, pick, st)
    elseif self.page == "syms" then G.symPage(self, r, pick)
    elseif self.page == "meds" then G.medPage(self, r, pick, st)
    elseif self.page == "rules" then G.rulesPage(self, r)
    elseif self.page == "debug" then
        l:gap(0.5)
        l:text(T("IGUI_HTSL_D_All"), COL.dim)
    end
    r:gap(1)
    self.left, self.right = l, r
end
function W:area(side)
    if side == "left" then return self.pad, self.leftW end
    return self.rx, self.rw
end
function W:max(side) return math.max(0, self[side].y - self.bodyH) end
local function inside(x, y, ax, ay, aw, ah) return x >= ax and x < ax + aw and y >= ay and y < ay + ah end

function W:drawSide(side, mx, my)
    local b, x0, w = self[side], self:area(side)
    if w <= 0 then return end
    self.scroll[side] = math.max(0, math.min(self:max(side), self.scroll[side]))
    local off = self.top - math.floor(self.scroll[side])
    self:setStencilRect(x0, self.top, w, self.bodyH)
    for _, o in ipairs(b) do
        local x, y = x0 + o.x, off + o.y
        if y + o.h > self.top and y < self.top + self.bodyH then
            local c = o.c or COL.text
            local over = o.fn and inside(mx, my, x, math.max(y, self.top), o.w, o.h) and my < self.top + self.bodyH
            if o.line then self:drawRect(x, y, o.w, 1, 1, c[1], c[2], c[3])
            elseif o.pic then
                if o.t then self:drawTextureScaled(o.t, x, y, o.w, o.h, 1, 1, 1, 1) end
            else
                local back = o.sel and COL.sel or over and COL.over or o.box and COL.bar
                if back then self:drawRect(x, y, o.w, o.h, 1, back[1], back[2], back[3]) end
                local tx, ty = x, y + math.floor((o.h - fh(o.f)) / 2)
                if o.t then self:drawTextureScaledAspect(o.t, x + 3, y + 2, o.h - 4, o.h - 4, 1, 1, 1, 1); tx = x + o.h + 4
                elseif o.box or o.fn then tx = x + 6 end
                local s = o.s or ""
                if o.right then
                    local rw = tw(o.right)
                    self:drawText(o.right, x + o.w - rw - 6, ty, COL.dim[1], COL.dim[2], COL.dim[3], 1, S)
                    s = o.cut or G.wrap(s, math.max(40, o.w - rw - (tx - x) - 14), o.f)[1]
                    o.cut = s
                end
                self:drawText(s, tx, ty, c[1], c[2], c[3], 1, o.f)
            end
        end
    end
    self:clearStencilRect()
    local max = self:max(side)
    if max > 0 then
        local h = math.max(24, self.bodyH * self.bodyH / b.y)
        self:drawRect(x0 + w - 7, self.top, 7, self.bodyH, 0.5, COL.bar[1], COL.bar[2], COL.bar[3])
        self:drawRect(x0 + w - 6, self.top + (self.bodyH - h) * self.scroll[side] / max, 5, h, 1, COL.line[1], COL.line[2], COL.line[3])
    end
end
function W:tabs()
    local out, x = {}, self.pad
    for i = 1, #G.PAGES + (self.admin and 1 or 0) do
        local id = G.PAGES[i] or "debug"
        local s = T("IGUI_HTSL_G_Page_" .. id)
        out[#out + 1] = { id = id, s = s, x = x, y = self.titleH + 4, w = tw(s) + 24, h = self.tabH - 2 }
        x = x + tw(s) + 28
    end
    return out
end
function W:render()
    local now = getTimestampMs()
    if not self.left or now >= (self.at or 0) then
        self.at = now + 1000
        local ok, err = pcall(self.build, self)
        if not ok then
            H.logOnce("guide:" .. tostring(err), "Guide", "page %s FAILED: %s", tostring(self.page), tostring(err))
            if not self.left or not self.right then G.close(); return end
        end
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    self:drawRect(0, 0, self.width, self.height, 0.95, COL.bg[1], COL.bg[2], COL.bg[3])
    self:drawRect(0, 0, self.width, self.titleH, 1, COL.bar[1], COL.bar[2], COL.bar[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, COL.line[1], COL.line[2], COL.line[3])
    self:drawText(T("IGUI_HTSL_G_Title"), self.pad, 5, COL.head[1], COL.head[2], COL.head[3], 1, S)
    local q = self.titleH
    local c = inside(mx, my, self.width - q, 0, q, q) and COL.bad or COL.dim
    self:drawText("X", self.width - q / 2 - tw("X") / 2, 5, c[1], c[2], c[3], 1, S)
    for _, t in ipairs(self:tabs()) do
        local back = t.id == self.page and COL.sel or inside(mx, my, t.x, t.y, t.w, t.h) and COL.over or COL.bar
        self:drawRect(t.x, t.y, t.w, t.h, 1, back[1], back[2], back[3])
        self:drawText(t.s, t.x + 12, t.y + (t.h - fh()) / 2, COL.text[1], COL.text[2], COL.text[3], 1, S)
    end
    self:drawSide("left", mx, my)
    self:drawSide("right", mx, my)
end
-- what is under the mouse: a function | nil
function W:hit(x, y)
    if not self.left then return nil end
    if inside(x, y, self.width - self.titleH, 0, self.titleH, self.titleH) then return G.close, "x" end
    for _, t in ipairs(self:tabs()) do if inside(x, y, t.x, t.y, t.w, t.h) then return function() self:go(t.id) end, t.id end end
    if y < self.top or y >= self.top + self.bodyH then return nil end
    for _, side in ipairs({ "left", "right" }) do
        local x0, w = self:area(side)
        for i, o in ipairs(w > 0 and self[side] or {}) do
            if o.fn and inside(x, y, x0 + o.x, self.top - math.floor(self.scroll[side]) + o.y, o.w, o.h) then return o.fn, side .. i end
        end
    end
    return nil
end
function W:barAt(x, y)
    if not self.left or y < self.top then return nil end
    for _, side in ipairs({ "left", "right" }) do
        local x0, w = self:area(side)
        if w > 0 and self:max(side) > 0 and x >= x0 + w - 9 and x < x0 + w + 2 then return side end
    end
    return nil
end
function W:pull(y) self.scroll[self.bar] = self:max(self.bar) * math.max(0, math.min(1, (y - self.top) / self.bodyH)) end
function W:onMouseDown(x, y)
    self:bringToTop()
    self.bar = self:barAt(x, y)
    if self.bar then self:pull(y); return true end
    local _, word = self:hit(x, y)
    self.press = word
    -- the title moves the window
    if not word and self.titleH and y < self.titleH then ISPanel.onMouseDown(self, x, y) end
    return true
end
function W:onMouseUp(x, y)
    ISPanel.onMouseUp(self, x, y)
    local press = self.press
    self.bar, self.press = nil, nil
    local fn, word = self:hit(x, y)
    if fn and word == press then fn() end
    return true
end
function W:onMouseMove(dx, dy)
    if self.bar then self:pull(self:getMouseY()) else ISPanel.onMouseMove(self, dx, dy) end
end
function W:onMouseMoveOutside(dx, dy)
    if self.bar then self:pull(self:getMouseY()) else ISPanel.onMouseMoveOutside(self, dx, dy) end
end
function W:onMouseUpOutside(x, y)
    self.bar, self.press = nil, nil
    ISPanel.onMouseUpOutside(self, x, y)
end
function W:onRightMouseDown() return true end
function W:onRightMouseUp() return true end
function W:onMouseWheel(del)
    local side = self.leftW and self.leftW > 0 and self:getMouseX() < self.rx - 4 and "left" or "right"
    self.scroll[side] = self.scroll[side] + del * fh() * 3
    return true
end
function W:isKeyConsumed(key) return key == Keyboard.KEY_ESCAPE end
function W:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then G.close(); return true end
end

function G.open(p, name, id)
    if not p then return end
    local w = G.window
    if not w then
        local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
        local k = math.max(1, fh() / 18)
        local ww, wh = math.min(sw - 40, math.floor(900 * k)), math.min(sh - 40, math.floor(660 * k))
        w = W:new(math.floor((sw - ww) / 2), math.floor((sh - wh) / 2), ww, wh, p)
        w:initialise()
        w:addToUIManager()
        w:setWantKeyEvents(true)
        G.window = w
        LOG("opened (%s)", tostring(name or w.page))
    end
    if name then w:go(name, id) end
    w:bringToTop()
    return w
end
function G.close()
    local w = G.window
    if not w then return end
    G.window = nil
    w:setVisible(false)
    w:removeFromUIManager()
    LOG("closed")
end
function G.toggle(p) if G.window then G.close() else G.open(p) end end

-- ------------------------------------------------------------------ how to open it
function G.onWorld(playerNum, context, _, test)
    if test or not H.on() then return end
    local p = getSpecificPlayer(playerNum)
    if p then context:addOption(T("ContextMenu_HTSL_Guide"), p, G.open) end
end
-- Options > Mods: H until the player picks another. Not the old name "guide":
-- its saved 0 would win over the H.
if PZAPI and PZAPI.ModOptions and not G.options then
    local ok, err = pcall(function()
        G.options = PZAPI.ModOptions:create("HARMONIE_HowToSurviveLite", "HARMONIE - How to Survive LITE")
        G.key = G.options:addKeyBind("guideH", T("IGUI_HTSL_G_Key"), Keyboard.KEY_H, T("IGUI_HTSL_G_KeyTip"))
        G.iconOn = G.options:addTickBox("icon", T("IGUI_HTSL_I_Option"), true, T("IGUI_HTSL_I_OptionTip"))
        if PZAPI.ModOptions.load then PZAPI.ModOptions:load() end
    end)
    LOG(ok and "key and icon: Options > Mods" or "the options could NOT be made (%s): icon and right-click only", tostring(err))
end
function G.onKey(key)
    local mine = tonumber(H.call(G.key, "getValue")) or 0
    if mine == 0 or key ~= mine or not H.on() then return end
    -- writing in the chat
    if ISChat and ISChat.instance and ISChat.instance.textEntry and H.call(ISChat.instance.textEntry, "isFocused") == true then return end
    local p = getSpecificPlayer(0)
    if p and not p:isDead() then G.toggle(p) end
end
Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(G.onWorld, "HTSL guide"))
Events.OnKeyPressed.Add(G.onKey)
Events.OnPlayerDeath.Add(function() G.close() end)
return G
