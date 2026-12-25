--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.7.0: admins make missions (client)
--
-- Left: own missions, the book, the board of today. Middle: the form.
-- Right: look for a thing of the game (reward, or what is wanted), and the
-- card as players will see it. The draft lives here only; the server checks
-- everything again (M.clean).
--============================================================================

require "HARMONIE_TWID/TWID_Window"
require "HARMONIE_TWID/TWID_Pages"
local K = HARMONIE_TWID
local C, call = K.Client, K.call
local T = K.T
local WIN = K.Window
local W, COL, S, M = WIN.Class, WIN.COL, WIN.S, WIN.M
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local MM = K.Missions
K.MissionPage = K.MissionPage or {}
local Q = K.MissionPage
Q.list = Q.list or "own"        -- own | book | board
Q.own, Q.off = Q.own or {}, Q.off or {}
local LV = { COL.good, COL.gold, COL.bad }
local function num(n) return string.format("%.0f", n or 0) end

function Q.fresh() return { title = "", story = "", kind = "hunt", n = MM.FORM.hunt[4], lv = 1, zone = "any", max = 30, rew = {} } end
function Q.get() if not Q.draft then Q.draft = Q.fresh() end; return Q.draft end
local function show()
    local w = WIN.instance
    if w and w.mbox then w.mbox:setText(Q.draft.title); w.mbox2:setText(Q.draft.story) end
end
-- into the form; one of the book becomes an own one, in the words of this admin's language
function Q.load(m, id)
    Q.draft = { id = id, title = WIN.misName(m), story = WIN.misStory(m), kind = m.kind, n = m.n, lv = m.lv, zone = m.zone or "any", place = m.place, night = m.night, solo = m.solo,
        max = m.max or 30, item = m.item, rew = MM.parse(m.reward) }
    show()
end
function Q.pack()
    local d, w = Q.get(), WIN.instance
    if w and w.mbox then d.title, d.story = K.cleanName(w.mbox:getInternalText()), K.cleanDesc(w.mbox2:getInternalText()) end
    return { title = d.title, story = d.story, kind = d.kind, n = d.n, lv = d.lv, zone = d.zone, place = d.place, night = d.night == true, solo = d.solo == true, max = d.max, item = d.item, reward = MM.pack(d.rew) }
end
function Q.got(a)
    Q.own, Q.off = a.own or {}, {}
    for _, id in ipairs(a.off or {}) do Q.off[id] = true end
    if a.chosen and Q.draft then Q.draft.id = a.chosen; Q.list = "own" end
end
local function saved(id) for _, m in ipairs(Q.own) do if m.id == id then return m end end return nil end
-- nil, or what is still missing
function Q.missing(d)
    if d.title == "" then return T("IGUI_TWID_Why_name") end
    if d.kind == "bring" and not d.item then return T("IGUI_TWID_Make_noitem") end
    return nil
end

-- ------------------------------------------------------------------ all things of the game, once
-- the game's display categories in a few groups; a word found in the category
-- decides, the first group wins; what fits nowhere (other mods too) is "other"
Q.CATS = { "all", "food", "weapon", "ammo", "clothes", "gear", "medical", "tool", "material", "book", "electric", "bag", "car", "home", "other", "mods" }
local WORDS = { { "Weapon", "weapon" }, { "Explosives", "weapon" }, { "Ammo", "ammo" }, { "Food", "food" }, { "Cooking", "home" }, { "Water", "food" },
    { "Clothing", "clothes" }, { "Accessory", "clothes" }, { "Appearance", "clothes" }, { "ProtectiveGear", "gear" }, { "FirstAid", "medical" }, { "Bandage", "medical" },
    { "Tool", "tool" }, { "Fishing", "tool" }, { "Trapping", "tool" }, { "Camping", "tool" }, { "Gardening", "tool" }, { "FireSource", "tool" }, { "LightSource", "tool" },
    { "Material", "material" }, { "Paint", "material" }, { "AnimalPart", "material" }, { "Literature", "book" }, { "Book", "book" }, { "Recipe", "book" }, { "Cartography", "book" },
    { "Electronics", "electric" }, { "Communications", "electric" }, { "Bag", "bag" }, { "Container", "bag" }, { "Vehicle", "car" }, { "Furniture", "home" }, { "Household", "home" } }
function Q.groupOf(cat)
    for _, q in ipairs(WORDS) do if cat:find(q[1], 1, true) then return q[2] end end
    return "other"
end
function Q.things()
    if Q.all then return Q.all end
    local l = {}
    local sm = getScriptManager and getScriptManager()
    local items = sm and call(sm, "getAllItems")
    for i = 0, (items and items:size() or 0) - 1 do
        local it = items:get(i)
        if call(it, "getObsolete") ~= true and call(it, "isHidden") ~= true then
            local ft, name = tostring(call(it, "getFullName") or ""), tostring(call(it, "getDisplayName") or "")
            if ft ~= "" then
                if name == "" then name = ft end
                l[#l + 1] = { ft, name, (name .. " " .. ft):lower(), Q.groupOf(tostring(call(it, "getDisplayCategory") or "")) }
            end
        end
    end
    table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
    K.log("Make", "%d things of the game to choose from", #l)
    Q.all = l
    return l
end
Q.SHOW = 100
Q.cat = Q.cat or "all"
-- -> the first ones that fit the words and the group, how many there are in all
function Q.find(s)
    s = tostring(s or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if Q.found and Q.foundFor == s and Q.foundCat == Q.cat then return Q.found, Q.foundAll end
    local out, all, cat = {}, 0, Q.cat
    if s ~= "" or cat ~= "all" then
        for _, q in ipairs(Q.things()) do
            if (cat == "all" or q[4] == cat or cat == "mods" and q[1]:sub(1, 5) ~= "Base.") and (s == "" or q[3]:find(s, 1, true)) then
                all = all + 1
                if all <= Q.SHOW then out[all] = q end
            end
        end
    end
    Q.found, Q.foundFor, Q.foundCat, Q.foundAll = out, s, cat, all
    return out, all
end
function Q.addReward(ft)
    local l = Q.get().rew
    for _, q in ipairs(l) do if q[1] == ft then q[2] = math.min(100, q[2] + 1) return end end
    if #l < MM.MAX_REWARD then l[#l + 1] = { ft, 1 } else C.tell(T("IGUI_TWID_Make_full", num(MM.MAX_REWARD)), true) end
end

-- ------------------------------------------------------------------ left: the lists
function W:makeRow(x, y, w, m, on, tip, click, buttons, dim)
    local h = fh(S) * 2 + 16
    local bw = 0
    for _, b in ipairs(buttons) do bw = bw + b.w + 4 end
    self:rect(x, y, w, h, 1, COL.gap)
    self:rect(x, y, 4, h, dim and 0.35 or 1, LV[m.lv] or COL.gold)
    if on then self:frame(x, y, w, h, 1, COL.gold) end
    self:hit(x, y, w, h, click, tip, true)
    self:txt(fit(WIN.misName(m), w - bw - 22), x + 12, y + 6, dim and COL.off or COL.text)
    self:txt(fit(WIN.misTitle(m), w - bw - 22), x + 12, y + 8 + fh(S), dim and COL.off or COL.dim)
    local bx = x + w - bw - 2
    for _, b in ipairs(buttons) do
        self:button(bx, y + (h - fh(S) - 10) / 2, b.label, b.fn, { w = b.w, h = fh(S) + 10, bad = b.bad, gold = b.gold, tip = b.tip, icon = b.icon })
        bx = bx + b.w + 4
    end
    return y + h + 5
end
local function toggle(id)
    local off = Q.off[id] == true
    return { label = T(off and "IGUI_TWID_Make_off" or "IGUI_TWID_Make_on"), w = math.max(tw(T("IGUI_TWID_Make_off")), tw(T("IGUI_TWID_Make_on"))) + 14, gold = not off, tip = T("IGUI_TWID_Make_onTip"), fn = function() C.send("admin", { op = "mToggle", id = id }) end }
end
function W:makeLeft(x, y, w, h)
    local board = C.st.mis and C.st.mis.list or {}
    local yy = self:zone(x, y, w, h, T("IGUI_TWID_Make_lists"), "tab_missions")
    yy = self:chips(x + 10, yy, w - 20, { { "own", T("IGUI_TWID_Make_own", num(#Q.own)) }, { "book", T("IGUI_TWID_Make_book", num(#MM.BOOK)) }, { "board", T("IGUI_TWID_Make_board", num(#board)) } }, Q.list, function(id) Q.list = id end)
    for _, l in ipairs(WIN.wrap(T(Q.list == "own" and "IGUI_TWID_Make_ownHelp" or Q.list == "book" and "IGUI_TWID_Make_bookHelp" or "IGUI_TWID_Make_boardHelp"), w - 28)) do self:txt(l, x + 14, yy, COL.dim); yy = yy + fh(S) + 2 end
    yy = yy + 6
    local d = Q.get()
    self:scrolled("make_" .. Q.list, x + 6, yy, w - 12, h - (yy - y) - 8, function(ly)
        local rw = w - 28
        if Q.list == "own" then
            for _, m in ipairs(Q.own) do
                local id = m.id
                local sure = Q.sure == id and K.nowMs() - (Q.sureAt or 0) < 3000
                ly = self:makeRow(x + 10, ly, rw, m, d.id == id, T("IGUI_TWID_Make_loadTip", tostring(m.by or "-")), function() Q.load(m, id) end, { toggle(id), { label = sure and "?" or "", icon = "ic_delete", w = 34, bad = sure, tip = T("IGUI_TWID_Make_delTip"), fn = function()
                    if sure then C.send("admin", { op = "mDelete", id = id }); Q.sure = nil; if d.id == id then d.id = nil end else Q.sure, Q.sureAt = id, K.nowMs() end
                end } }, Q.off[id])
            end
        elseif Q.list == "book" then
            for _, q in ipairs(MM.BOOK) do
                Q.cards = Q.cards or {}
                local m = Q.cards[q.id]
                if not m then m = K.copy(q); m.tpl = q.id; Q.cards[q.id] = m end
                ly = self:makeRow(x + 10, ly, rw, m, false, T("IGUI_TWID_Make_copyTip"), function() Q.load(m, nil) end, { toggle(q.id) }, Q.off[q.id])
            end
        else
            for _, m in ipairs(board) do
                local id = m.id
                ly = self:makeRow(x + 10, ly, rw, m, false, WIN.misStory(m), nil, { { label = "", icon = "ic_delete", w = 34, tip = T("IGUI_TWID_Make_pullTip"), fn = function() C.send("admin", { op = "mPull", id = id }) end } })
            end
        end
        return ly
    end)
end

-- ------------------------------------------------------------------ middle: the form
local function shift() return isShiftKeyDown and isShiftKeyDown() or false end
function Q.setKind(dir)
    local d = Q.get()
    local at = 1
    for i, k in ipairs(MM.KINDS) do if k == d.kind then at = i end end
    at = at + dir
    if at < 1 then at = #MM.KINDS elseif at > #MM.KINDS then at = 1 end
    d.kind = MM.KINDS[at]
    d.n = MM.FORM[d.kind][4]
end
function Q.setZone(dir)
    local d = Q.get()
    local at = 1
    for i, k in ipairs(MM.ZONES) do if k == d.zone then at = i end end
    at = at + dir
    if at < 1 then at = #MM.ZONES elseif at > #MM.ZONES then at = 1 end
    d.zone = MM.ZONES[at]
end
function W:makeStep(x, y, w, label, value, fn, c, tip)
    local h = fh(S) + 10
    if self:over(x, y, w, h) then self:rect(x, y, w, h, 0.6, COL.gap) end
    if tip then self:hit(x, y, w, h, nil, label .. "|" .. tip, false) end
    local vw = math.floor(w * 0.56)
    self:txt(fit(label, w - vw - 12), x + 6, y + 5, COL.text)
    local vx = x + w - vw
    self:button(vx, y + 1, "-", function() fn(-1) end, { w = 26, h = h - 2, quick = true })
    self:button(vx + vw - 26, y + 1, "+", function() fn(1) end, { w = 26, h = h - 2, quick = true })
    self:txtC(fit(value, vw - 56), vx + vw / 2, y + 5, c or COL.gold)
    self:wheel(vx, y, vw, h, function(del) fn(del > 0 and -1 or 1) end)
    return y + h + 3
end
function W:makeForm(x, y, w, h)
    local d = Q.get()
    local f = MM.FORM[d.kind]
    local bh = fh(S) + 14
    local lw = math.max(tw(T("IGUI_TWID_Name")), tw(T("IGUI_TWID_Desc"))) + 12
    local by = y + fh(WIN.M) + 18
    local yy = self:zone(x, y, w, h, T(d.id and "IGUI_TWID_Make_edit" or "IGUI_TWID_Make_new"), "ic_save",
        { { x = x + 14 + lw, y = by, w = w - lw - 28, h = bh }, { x = x + 14 + lw, y = by + bh + 6, w = w - lw - 28, h = bh } })
    self:txt(T("IGUI_TWID_Name"), x + 14, yy + 7, COL.dim)
    self:place(self.mbox, x + 14 + lw, yy, w - lw - 28, bh)
    yy = yy + bh + 6
    self:txt(T("IGUI_TWID_Desc"), x + 14, yy + 7, COL.dim)
    self:place(self.mbox2, x + 14 + lw, yy, w - lw - 28, bh)
    yy = yy + bh + 10
    Q.pack()
    local foot = bh * 2 + 24
    self:scrolled("make_form", x + 8, yy, w - 16, h - (yy - y) - foot, function(ly)
        local fx, fw = x + 10, w - 28
        ly = self:makeStep(fx, ly, fw, T("IGUI_TWID_Make_kind"), T("IGUI_TWID_Mshort_" .. d.kind), Q.setKind, nil, T("IGUI_TWID_Mis_" .. d.kind .. "_t"))
        ly = self:makeStep(fx, ly, fw, T("IGUI_TWID_Munit_" .. d.kind), num(d.n), function(dir)
            local n = f[3] * (shift() and 10 or 1)
            -- 1, 5, 10 ... and not 1, 6, 11
            local v = d.n + dir * n
            if f[3] > 1 and d.n == 1 and dir > 0 then v = n end
            d.n = K.clamp(v, f[1], f[2])
        end)
        ly = self:makeStep(fx, ly, fw, T("IGUI_TWID_Make_level"), T("IGUI_TWID_Mlevel_" .. num(d.lv)), function(dir) d.lv = K.clamp(d.lv + dir, 1, 3) end, LV[d.lv], T("IGUI_TWID_Make_levelTip"))
        if f.zone then ly = self:makeStep(fx, ly, fw, T("IGUI_TWID_Make_zone"), T("IGUI_TWID_Opt_kind_" .. d.zone), Q.setZone) end
        if f.max then ly = self:makeStep(fx, ly, fw, T("IGUI_TWID_Make_max"), num(d.max), function(dir) d.max = K.clamp(d.max + dir * 5, 0, 100) end) end
        local marks = {}
        if f.place then marks[#marks + 1] = { "place", T("IGUI_TWID_Make_place"), d.place == "bunker" } end
        if f.night then marks[#marks + 1] = { "night", T("IGUI_TWID_Make_night"), d.night == true } end
        if f.solo then marks[#marks + 1] = { "solo", T("IGUI_TWID_Make_solo"), d.solo == true } end
        if #marks > 0 then
            local cw = math.floor((fw - (#marks - 1) * 6) / #marks)
            for i, e in ipairs(marks) do
                local k, on = e[1], e[3]
                self:button(fx + (i - 1) * (cw + 6), ly + 2, e[2], function() if k == "place" then d.place = not on and "bunker" or nil else d[k] = not on or nil end end, { w = cw, gold = on, tip = T("IGUI_TWID_Make_condTip") })
            end
            ly = ly + fh(S) + 20
        end
        if f.item then
            self:rect(fx, ly, fw, fh(S) + 12, 1, COL.gap)
            self:txt(fit(d.item and T("IGUI_TWID_Make_wanted", WIN.itemName(d.item)) or T("IGUI_TWID_Make_noitem"), fw - 16), fx + 8, ly + 6, d.item and COL.text or COL.bad)
            ly = ly + fh(S) + 20
        end
        -- what it pays
        self:txt(T("IGUI_TWID_Make_reward", num(#d.rew), num(MM.MAX_REWARD)), fx + 6, ly + 2, COL.gold)
        ly = ly + fh(S) + 8
        if #d.rew == 0 then
            for _, l in ipairs(WIN.wrap(T("IGUI_TWID_Make_noreward", WIN.misReward({ lv = d.lv })), fw - 12)) do self:txt(l, fx + 6, ly, COL.dim); ly = ly + fh(S) + 2 end
        end
        for i, r in ipairs(d.rew) do
            local rh = fh(S) + 10
            self:rect(fx, ly, fw, rh, 1, COL.gap)
            self:txt(fit(WIN.itemName(r[1]), fw - 160), fx + 8, ly + 5, COL.text)
            self:hit(fx, ly, fw - 150, rh, nil, WIN.itemName(r[1]) .. "|" .. r[1], false)
            local function step(dir) r[2] = K.clamp(r[2] + dir * (shift() and 10 or 1), 1, 100) end
            self:button(fx + fw - 146, ly + 1, "-", function() step(-1) end, { w = 26, h = rh - 2, quick = true })
            self:txtC(num(r[2]), fx + fw - 96, ly + 5, COL.gold)
            self:button(fx + fw - 72, ly + 1, "+", function() step(1) end, { w = 26, h = rh - 2, quick = true })
            self:button(fx + fw - 36, ly + 1, "", function() table.remove(d.rew, i) end, { w = 34, h = rh - 2, icon = "ic_delete" })
            ly = ly + rh + 4
        end
        return ly + 4
    end)
    -- the buttons
    local by = y + h - foot + 6
    local no = Q.missing(d)
    local on = C.st.mis ~= nil
    self:button(x + 14, by, T("IGUI_TWID_Make_put"), not no and on and function()
        local a = Q.pack()
        a.op = "mPut"
        -- as it was saved: the same source; changed or new: the form
        a.id = d.id
        C.send("admin", a)
    end or nil, { w = w - 28, h = bh, gold = true, off = no ~= nil or not on, tip = no or T(on and "IGUI_TWID_Make_putTip" or "IGUI_TWID_Mis_off") })
    by = by + bh + 6
    local w3 = math.floor((w - 40) / 3)
    local function save(id) local a = Q.pack(); a.op, a.id = "mSave", id; C.send("admin", a) end
    self:button(x + 14, by, T("IGUI_TWID_SaveNew"), not no and function() save(nil) end or nil, { w = w3, h = bh, off = no ~= nil, tip = no or T("IGUI_TWID_Make_saveTip") })
    local own = d.id and saved(d.id)
    self:button(x + 20 + w3, by, T("IGUI_TWID_SaveOver"), own and not no and function() save(d.id) end or nil, { w = w3, h = bh, off = not own or no ~= nil })
    self:button(x + 26 + w3 * 2, by, T("IGUI_TWID_Reset"), function() Q.draft = Q.fresh(); show() end, { w = w3, h = bh })
end

-- ------------------------------------------------------------------ right: things of the game, and the card
function W:makeRight(x, y, w, h)
    local d = Q.get()
    local card = Q.pack()
    if card.zone == "any" then card.zone = nil end
    if not MM.FORM[card.kind].zone then card.zone = nil end
    if not MM.FORM[card.kind].place then card.place = nil end
    if not MM.FORM[card.kind].night then card.night = nil end
    if not MM.FORM[card.kind].solo then card.solo = nil end
    if card.reward == "" then card.reward = nil end
    card.item = card.item or "?"
    local ch = math.floor(h * 0.34)
    local yy = self:zone(x, y, w, h - ch - 12, T("IGUI_TWID_Make_things"), "g_loot", { { x = x + 12, y = y + fh(WIN.M) + 18, w = w - 24, h = fh(S) + 14 } })
    local bh = fh(S) + 14
    self:place(self.ibox, x + 12, yy, w - 24, bh)
    yy = yy + bh + 6
    -- the groups, as many in a row as fit
    local cx, ch2 = x + 12, fh(S) + 8
    for _, k in ipairs(Q.CATS) do
        local label = T("IGUI_TWID_Cat_" .. k)
        local cw = tw(label) + 14
        if cx + cw > x + w - 12 then cx, yy = x + 12, yy + ch2 + 4 end
        self:button(cx, yy, label, function() Q.cat = k; self.scroll.make_things = 0 end, { w = cw, h = ch2, gold = Q.cat == k })
        cx = cx + cw + 4
    end
    yy = yy + ch2 + 6
    local l, all = Q.find(self.ibox:getInternalText())
    if #l == 0 then self:para(T(Q.foundFor == "" and Q.cat == "all" and "IGUI_TWID_Make_search" or "IGUI_TWID_Make_nothing"), x + 14, yy, w - 28, COL.dim)
    else
        local want = MM.FORM[d.kind].item == true
        self:scrolled("make_things", x + 6, yy, w - 12, y + h - ch - 12 - yy - 8, function(ly)
            for _, q in ipairs(l) do
                local rh = fh(S) + 12
                local ft = q[1]
                self:rect(x + 10, ly, w - 28, rh, 1, COL.gap)
                local b1, b2 = T("IGUI_TWID_Make_asreward"), T("IGUI_TWID_Make_aswanted")
                local w1, w2 = tw(b1) + 16, want and tw(b2) + 16 or 0
                -- name and id in one line; the id gets what the name leaves, half at least
                local room = w - 50 - w1 - w2
                local idw = q[2] == ft and 0 or math.min(tw(ft), math.floor(room / 2))
                local name = fit(q[2], room - idw - 10)
                self:txt(name, x + 18, ly + 6, COL.text)
                if idw > 0 then self:txt(fit(ft, room - tw(name) - 10), x + 28 + tw(name), ly + 6, COL.dim) end
                self:hit(x + 10, ly, w - 28, rh, nil, q[2] .. "|" .. ft, false)
                self:button(x + w - 20 - w1, ly + 2, b1, function() Q.addReward(ft) end, { w = w1, h = rh - 4, quick = true })
                if want then self:button(x + w - 24 - w1 - w2, ly + 2, b2, function() d.item = ft end, { w = w2, h = rh - 4, gold = d.item == ft }) end
                ly = ly + rh + 3
            end
            if all > #l then self:txt(fit(T("IGUI_TWID_Make_more", num(#l), num(all)), w - 40), x + 18, ly + 4, COL.dim); ly = ly + fh(S) + 10 end
            return ly
        end)
    end
    local cy = y + h - ch
    yy = self:zone(x, cy, w, ch, T("IGUI_TWID_Make_card"), "tab_guide")
    self:scrolled("make_card", x + 6, yy, w - 12, cy + ch - yy - 8, function(ly) return self:misCard(card, x + 10, ly, w - 28, false, nil, true) end)
end

function W:page_make(x, y, w, h)
    local lw = math.floor(w * 0.31)
    local rw = math.floor(w * 0.31)
    self:part("makeLeft", self.makeLeft, x, y, lw, h)
    self:part("makeForm", self.makeForm, x + lw + 12, y, w - lw - rw - 24, h)
    self:part("makeRight", self.makeRight, x + w - rw, y, rw, h)
end

return Q
