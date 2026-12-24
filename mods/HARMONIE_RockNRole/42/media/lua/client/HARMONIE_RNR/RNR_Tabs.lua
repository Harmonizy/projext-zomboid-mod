--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the other tabs (client)
--   active  four slots for active abilities and the one of the ultimate
--   char    who this is, every skill with its level, XP and button
--   guide   how it all works
--   debug   (admins) test tools; the server checks the admin again
--============================================================================

require "HARMONIE_RNR/RNR_Tree"
local K = HARMONIE_RNR
local C = K.Client
local WIN = K.Window
local W, COL, T = WIN.Class, WIN.COL, K.T
local call = K.call
local fh, tw, fit, wrap = WIN.fh, WIN.tw, WIN.fit, WIN.wrap
local S, M, L = WIN.S, WIN.M, WIN.L

-- a scrolled area: draw(y) returns the y below its last line
function W:scrolled(id, x, y, w, h, draw)
    local off = self.scroll[id] or 0
    self:setStencilRect(x, y, w, h)
    local n = #self.hits
    local bottom = draw(y - off)
    self:clearStencilRect()
    -- clicks only inside the visible part
    for i = #self.hits, n + 1, -1 do
        local q = self.hits[i]
        if q.y + q.h <= y or q.y >= y + h then table.remove(self.hits, i) end
    end
    local total = bottom + off - y
    local max = math.max(0, total - h)
    if off > max then self.scroll[id] = max end
    if max > 0 then
        local bh = math.max(24, h * h / total)
        self:rect(x + w - 5, y, 4, h, 0.5, COL.dark)
        self:rect(x + w - 5, y + (h - bh) * math.min(1, off / max), 4, bh, 1, COL.line)
    end
end

-- ------------------------------------------------------------------ active abilities
local actives
local function activeList(st)
    if not actives then
        actives = {}
        for _, pr in ipairs(K.PROFS) do for _, a in ipairs(pr.abilities) do if K.isHotbar(a) then actives[#actives + 1] = a end end end
    end
    if actives.gen ~= C.gen then
        actives.gen = C.gen
        local rank = { on = 1, paused = 2, ready = 3, locked = 4 }
        for _, a in ipairs(actives) do a.rank = rank[C.abilityState(st, a.id)] * 10000 + (K.works(a.id) and 0 or 5000) + a.prof * 10 + a.step end
        table.sort(actives, function(p, q) return p.rank < q.rank end)
    end
    return actives
end
function W:drawActive(x, y, w, h)
    local st = C.st
    local lw = math.floor(w * 0.52)
    self:card(x, y, lw, h)
    self:txt(T("IGUI_RNR_Act_List"), x + 14, y + 10, COL.gold, M)
    self:txt(fit(T("IGUI_RNR_Act_ListTip"), lw - 28), x + 14, y + 12 + fh(M), COL.dim)
    local ty = y + fh(M) + fh(S) + 24
    local rh = fh(S) * 2 + 10
    local slotOf = {}
    for s = 1, K.ULT do if st.eq[s] then slotOf[st.eq[s]] = s end end
    self:scrolled("active", x + 8, ty, lw - 16, y + h - ty - 8, function(cy)
        for _, a in ipairs(activeList(st)) do
            if cy + rh > ty - rh and cy < y + h then
                local state, sel = self:abilityState(st, a.id), self.pick == a.id
                local pr = K.PROFS[a.prof]
                local over = self:over(x + 8, math.max(cy, ty), lw - 24, rh - 3)
                self:rect(x + 8, cy, lw - 24, rh - 3, sel and 1 or (over and 0.8 or 0.45), COL.gap)
                if sel then self:frame(x + 8, cy, lw - 24, rh - 3, 1, COL.gold) end
                local tc = state == "on" and pr.rgb or COL.dim
                self:rect(x + 8, cy, 3, rh - 3, 1, tc)
                local fd = rh - 9
                self:pic(WIN.artOf(a), x + 15, cy + 3, fd, fd, 1, WIN.tintOf(state))
                self:pic("p_" .. pr.id, x + 19 + fd, cy + 3, fd, fd, state == "on" and 1 or 0.45)
                local ax = x + 27 + fd * 2
                local s = T("IGUI_RNR_State_" .. state)
                if not K.works(a.id) then s = T("IGUI_RNR_Act_NoEffect") end
                if slotOf[a.id] then s = slotOf[a.id] == K.ULT and T("IGUI_RNR_Act_InUlt") or T("IGUI_RNR_Act_InSlot", tostring(slotOf[a.id])) end
                self:txtR(s, x + lw - 28, cy + 4, slotOf[a.id] and COL.gold or (not K.works(a.id) and COL.sub or state == "on" and COL.good or (state == "ready" and COL.gold or COL.dim)))
                local room = x + lw - 28 - tw(s) - 12 - ax
                self:txt(fit(C.abilityName(a.id) .. (K.isUlt(a) and "  (" .. T("IGUI_RNR_Ult") .. ")" or ""), room), ax, cy + 4, K.isUlt(a) and state == "on" and COL.gold or (state == "on" and COL.text or COL.dim))
                self:txt(fit(C.profName(a.prof) .. "  Lv." .. a.lv .. "  -  " .. T("IGUI_RNR_D_" .. a.id:gsub("%.", "_")), x + lw - 28 - ax), ax, cy + 4 + fh(S), COL.sub)
                local aid = a.id
                self:hit(x + 8, cy, lw - 24, rh - 3, function()
                    if state == "on" then self.pick = self.pick ~= aid and aid or nil
                    else self:selectJob(a.prof, aid); self:setTab("tree") end
                end, state == "on" and T("IGUI_RNR_Act_PickTip") or T("IGUI_RNR_Act_GoTip"))
                self.hits[#self.hits].art = WIN.artOf(a)
            end
            cy = cy + rh
        end
        return cy
    end)
    -- the four slots, then the ultimate's own
    local sx, sw = x + lw + 16, w - lw - 16
    self:card(sx, y, sw, h)
    self:txt(T("IGUI_RNR_Act_Slots"), sx + 14, y + 10, COL.gold, M)
    local cy = y + fh(M) + 22
    local note = fh(S) * 4 + 20
    local bh = math.min(math.floor((h - fh(M) * 2 - 38 - note) / K.ULT) - 8, fh(M) + fh(S) * 3 + 34)
    local held = C.ultHeld and C.ultHeld() or 0
    for s = 1, K.ULT do
        if s == K.ULT then
            self:txt(T("IGUI_RNR_Act_UltSlot"), sx + 14, cy, COL.gold, M)
            if held > 0 then self:txtR(T("IGUI_RNR_Act_UltHeld", tostring(math.ceil(held / 1000))), sx + sw - 14, cy + (fh(M) - fh(S)) / 2, COL.bad) end
            cy = cy + fh(M) + 6
        end
        local slot, abId = s, st.eq[s]
        local a = abId and K.ABILITY[abId]
        local can, why = false, nil
        if self.pick then can, why = K.equipCheck(st, slot, self.pick) end
        if can and s == K.ULT and held > 0 and abId ~= self.pick then can, why = false, "IGUI_RNR_Why_ultHeld" end
        why = why and T(why, tostring(math.ceil(held / 1000)))
        local over = self:over(sx + 14, cy, sw - 28, bh)
        self:rect(sx + 14, cy, sw - 28, bh, over and 1 or 0.7, COL.gap)
        self:frame(sx + 14, cy, sw - 28, bh, 1, self.pick and (can and COL.gold or COL.bad) or (s == K.ULT and COL.gold or COL.line))
        self:hit(sx + 14, cy, sw - 28, bh, self.pick and function()
            if can then C.send("equip", { slot = slot, ab = self.pick }); self.pick = nil
            else C.tell(why, true) end
        end or nil, self.pick and (can and (s == K.ULT and T("IGUI_RNR_Act_PutUltTip", C.abilityName(self.pick)) or T("IGUI_RNR_Act_PutTip", C.abilityName(self.pick), tostring(slot))) or why) or (not a and T(s == K.ULT and "IGUI_RNR_Act_EmptyUltTip" or "IGUI_RNR_Act_EmptyTip") or nil))
        if s == K.ULT then self:pic("type_U", sx + 24, cy + (bh - 28) / 2, 28, 28, 1, COL.gold)
        else self:txt(tostring(slot), sx + 28, cy + (bh - fh(L)) / 2, COL.gold, L) end
        local tx = sx + 28 + tw("4", L) + 18
        if a then
            local on = K.active(st, abId)
            local fd = bh >= 136 and 128 or (bh >= 68 and 64 or bh - 6)
            self:pic(WIN.artOf(a), tx - 6, cy + (bh - fd) / 2, fd, fd, 1, WIN.tintOf(on and "on" or "paused"))
            tx = tx + fd + 4
            if bh >= 54 and sw >= 480 then
                local pd = math.min(bh - 14, 64)
                self:pic("p_" .. K.PROFS[a.prof].id, tx - 4, cy + (bh - pd) / 2, pd, pd, on and 1 or 0.45)
                tx = tx + pd + 4
            end
            local lb = T("IGUI_RNR_Act_Clear")
            local bw = tw(lb) + 22
            local stay = s == K.ULT and held > 0
            self:button(sx + sw - 26 - bw, cy + 8, lb, not stay and function() C.send("equip", { slot = slot }) end or nil, { w = bw, tip = stay and T("IGUI_RNR_Why_ultHeld", tostring(math.ceil(held / 1000))) or T("IGUI_RNR_Act_ClearTip") })
            local room = sx + sw - 36 - bw - tx
            self:txt(fit(C.abilityName(abId), room, M), tx, cy + 8, on and COL.text or COL.dim, M)
            self:txt(fit(C.profName(a.prof) .. "  Lv." .. a.lv .. (on and "" or "  " .. T("IGUI_RNR_State_paused")), room), tx, cy + 9 + fh(M), on and K.PROFS[a.prof].rgb or COL.bad)
            local n = math.floor((bh - 14 - fh(M) - fh(S)) / (fh(S) + 1))
            if n > 0 then self:para(T("IGUI_RNR_D_" .. abId:gsub("%.", "_")), tx, cy + 11 + fh(M) + fh(S), sx + sw - 30 - tx, COL.dim, S, n) end
        else
            self:txt(fit(T("IGUI_RNR_Act_Empty"), sx + sw - 30 - tx, M), tx, cy + (bh - fh(M)) / 2, COL.sub, M)
        end
        cy = cy + bh + 8
    end
    cy = self:para(T("IGUI_RNR_Act_Rule"), sx + 14, cy + 2, sw - 28, COL.dim, S, 2)
    local keys = {}
    for i = 1, K.ULT do keys[i] = K.Slots and K.Slots.keyName(i) or tostring(i) end
    local lb = T(C.loadPrefs().bar == "0" and "IGUI_RNR_Act_BarOn" or "IGUI_RNR_Act_BarOff")
    local bw = tw(lb) + 24
    if K.Slots then self:button(sx + sw - bw - 14, cy + 2, lb, K.Slots.toggle, { w = bw, tip = T("IGUI_RNR_Act_BarTip") }) end
    if K.Hud then
        local lh = T(K.Hud.off() and "IGUI_RNR_Act_HudOn" or "IGUI_RNR_Act_HudOff")
        local hw = tw(lh) + 24
        self:button(sx + sw - bw - hw - 20, cy + 2, lh, K.Hud.toggle, { w = hw, tip = T("IGUI_RNR_Act_HudTip") })
        bw = bw + hw + 6
    end
    self:para(T("IGUI_RNR_Act_Keys", table.concat(keys, ", ")), sx + 14, cy + 2, sw - bw - 44, COL.extra, S, 2)
end

-- ------------------------------------------------------------------ the character
local function who()
    local p = C.me()
    local out = { name = tostring(call(p, "getFullName") or "?"), prof = "-", traits = {}, hours = tonumber(call(p, "getHoursSurvived")) or 0, kills = tonumber(call(p, "getZombieKills")) or 0 }
    local prof = call(call(p, "getDescriptor"), "getCharacterProfession")
    if prof and CharacterProfessionDefinition then
        local ok, def = pcall(CharacterProfessionDefinition.getCharacterProfessionDefinition, prof)
        if ok and def then out.prof = tostring(call(def, "getUIName") or "-") end
    end
    local known = call(call(p, "getCharacterTraits"), "getKnownTraits")
    if CharacterTraitDefinition then
        for i = 0, (tonumber(call(known, "size")) or 0) - 1 do
            local ok, def = pcall(CharacterTraitDefinition.getCharacterTraitDefinition, known:get(i))
            local label = ok and call(def, "getLabel")
            if label then out.traits[#out.traits + 1] = tostring(label) end
        end
    end
    return out
end
function W:drawChar(x, y, w, h)
    local st = C.st
    if not self.who or self.whoGen ~= C.gen then self.who, self.whoGen = who(), C.gen end
    local q = self.who
    local lw = math.floor(math.max(270, w * 0.24))
    self:card(x, y, lw, h)
    self:pic("tab_char", x + 14, y + 14, 44, 44, 1, COL.gold)
    self:txt(fit(q.name, lw - 84, M), x + 68, y + 14, COL.text, M)
    self:txt(fit(q.prof, lw - 84), x + 68, y + 15 + fh(M), COL.dim)
    local cy = y + 24 + math.max(44, fh(M) + fh(S))
    local days = math.floor(q.hours / 24)
    for _, r in ipairs({
        { "IGUI_RNR_Char_Survived", T("IGUI_RNR_Char_Days", tostring(days), tostring(math.floor(q.hours - days * 24))) },
        { "IGUI_RNR_Char_Kills", tostring(q.kills) },
        { "IGUI_RNR_Char_Abilities", C.calc().openN .. " / " .. K.countOf(K.ABILITY) },
        { "IGUI_RNR_Char_CanOpen", tostring(C.calc().canN) },
    }) do
        self:txt(T(r[1]), x + 14, cy, COL.dim)
        self:txtR(r[2], x + lw - 14, cy, COL.text)
        cy = cy + fh(S) + 5
    end
    cy = cy + 6
    self:rect(x + 14, cy, lw - 28, 1, 1, COL.line)
    cy = cy + 8
    self:txt(T("IGUI_RNR_Char_Best"), x + 14, cy, COL.gold)
    cy = cy + fh(S) + 4
    -- the best five professions
    local best = {}
    for i in ipairs(K.PROFS) do best[i] = i end
    table.sort(best, function(a, b)
        local p, r = K.profLevel(st, a), K.profLevel(st, b)
        if p ~= r then return p > r end
        return a < b
    end)
    for n = 1, 5 do
        local i = best[n]
        local fd = fh(S) + 9
        self:pic("p_" .. K.PROFS[i].id, x + 14, cy, fd, fd)
        self:txt(fit(C.profName(i), lw - 90 - fd), x + 14 + fd + 8, cy + 4, COL.text)
        self:txtR(T("IGUI_RNR_LvN", tostring(K.profLevel(st, i))), x + lw - 14, cy + 4, K.PROFS[i].rgb)
        self:hit(x + 8, cy, lw - 16, fd, function() self:selectJob(i); self:setTab("tree") end, T("IGUI_RNR_Char_GoTip"))
        cy = cy + fd + 3
    end
    cy = cy + 6
    self:rect(x + 14, cy, lw - 28, 1, 1, COL.line)
    cy = cy + 8
    self:txt(T("IGUI_RNR_Char_Traits"), x + 14, cy, COL.gold)
    cy = cy + fh(S) + 4
    local maxLines = math.max(1, math.floor((y + h - cy - 10) / (fh(S) + 1)))
    self:para(#q.traits > 0 and table.concat(q.traits, ", ") or T("IGUI_RNR_Char_NoTraits"), x + 14, cy, lw - 28, COL.dim, S, maxLines)

    -- all 35 skills
    local tx, tw2 = x + lw + 16, w - lw - 16
    self:card(tx, y, tw2, h)
    self:txt(T("IGUI_RNR_Char_Skills"), tx + 14, y + 12, COL.gold, M)
    local ready = C.calc().readyN
    local lb = T("IGUI_RNR_LevelAll", tostring(ready))
    local bw = tw(lb) + fh(S) + 32
    self:button(tx + tw2 - bw - 14, y + 9, lb, ready > 0 and function() C.send("levelAll") end or nil, { w = bw, gold = true, icon = "up", tip = T("IGUI_RNR_LevelAllTip") })
    local top = y + math.max(fh(M), fh(S) + 10) + 22
    local cols = tw2 > 980 and 3 or 2
    local cwid = math.floor((tw2 - 28) / cols)
    local rows = math.ceil(#K.ALL / cols)
    local rh = math.max(fh(S) * 2 + 10, math.min(58, math.floor((y + h - top - 8) / rows)))
    self:scrolled("char", tx + 8, top, tw2 - 16, y + h - top - 8, function(sy)
        for n, id in ipairs(K.ALL) do
            local col, row = math.floor((n - 1) / rows), (n - 1) % rows
            local rx, ry = tx + 14 + col * cwid, sy + row * rh
            if ry + rh > top - rh and ry < y + h then
                local lv, rd = K.lv(st, id), C.isReady(st, id)
                local c = C.rgbOf(id)
                local ww = cwid - 14
                self:rect(rx, ry, ww, rh - 4, 0.45, COL.gap)
                if rd then self:frame(rx, ry, ww, rh - 4, 1, c) end
                self:pic("sk_" .. id, rx + 6, ry + (rh - 4 - 24) / 2, 24, 24, 1, c)
                local right = rx + ww - 6
                if rd then
                    local s = T("IGUI_RNR_LevelTo", tostring(lv + 1))
                    local b = math.min(tw(s) + 18, ww * 0.42)
                    self:button(right - b, ry + (rh - 4 - fh(S) - 6) / 2, s, function() C.send("level", { id = id, to = lv + 1 }) end, { w = b, h = fh(S) + 6, gold = true, col = c, tip = T("IGUI_RNR_LevelTip", K.skillName(id), tostring(lv + 1)) })
                    right = right - b - 6
                else
                    self:txtR(tostring(lv), right, ry + (rh - 4 - fh(M)) / 2, lv > 0 and COL.text or COL.sub, M)
                    right = right - tw("10", M) - 8
                end
                local px = rx + 36
                self:txt(fit(K.skillName(id), right - px), px, ry + 3, COL.text)
                local have, need, extra = K.progress(st, id)
                local s = lv >= K.MAX and T("IGUI_RNR_MaxLevel") or string.format("%.0f / %.0f", math.floor(have + 0.001), need)
                if extra >= 1 then s = s .. "  +" .. string.format("%.0f", math.floor(extra)) end
                self:txt(fit(s, right - px), px, ry + 3 + fh(S), rd and COL.white or COL.dim)
                self:hit(rx, ry, ww - (rd and 90 or 0), rh - 4, function() if K.INDEX[id] then self:focusSkill(id) end; self:setTab("tree") end,
                    T("IGUI_RNR_Char_SkillTip", K.skillName(id), tostring(K.lv({ lv = st.start }, id))))
            end
        end
        return sy + rows * rh
    end)
end

-- ------------------------------------------------------------------ guide
WIN.GUIDE = { "lock", "press", "extra", "wheel", "ability", "active", "use", "lines", "works", "start", "passive", "icon", "next" }
-- the professions whose five abilities all work
function WIN.working()
    local out = {}
    for i, pr in ipairs(K.PROFS) do
        local all = true
        for _, a in ipairs(pr.abilities) do if not K.works(a.id) then all = false end end
        if all then out[#out + 1] = i end
    end
    return out
end
function W:drawGuide(x, y, w, h)
    self:card(x, y, w, h)
    self:scrolled("guide", x + 6, y + 8, w - 12, h - 16, function(sy)
        local cols = w > 1000 and 2 or 1
        local cw = math.floor((w - 40 - (cols - 1) * 30) / cols)
        local cy = { sy + 6, sy + 6 }
        local jobs = {}
        for _, i in ipairs(WIN.working()) do jobs[#jobs + 1] = C.profName(i) end
        for n, id in ipairs(WIN.GUIDE) do
            local c = cols == 1 and 1 or (n - 1) % 2 + 1
            local cx = x + 20 + (c - 1) * (cw + 30)
            self:rect(cx, cy[c] + 2, 4, fh(M) - 2, 1, COL.gold)
            self:txt(T("IGUI_RNR_G_" .. id), cx + 12, cy[c], COL.gold, M)
            cy[c] = self:para(T("IGUI_RNR_G_" .. id .. "_t", id == "works" and table.concat(jobs, ", ") or nil), cx + 12, cy[c] + fh(M) + 4, cw - 20, COL.text) + 18
        end
        return math.max(cy[1], cy[2])
    end)
end

-- ------------------------------------------------------------------ debug (admins)
function W:drawDebug(x, y, w, h)
    local me = K.nameOf(C.me())
    local target = self.target or me
    local st = (target ~= me and C.view and C.view.who == target and C.view.st) or (target == me and C.st) or nil
    self:card(x, y, w, h)
    self:txt(T("IGUI_RNR_Dbg_Title"), x + 14, y + 10, COL.gold, M)
    self:txt(fit(T("IGUI_RNR_Dbg_Help"), w - 28), x + 14, y + 12 + fh(M), COL.dim)
    local cy = y + fh(M) + fh(S) + 26
    -- who
    local bx = x + 14
    self:txt(T("IGUI_RNR_Dbg_Player"), bx, cy + 5, COL.dim)
    bx = bx + tw(T("IGUI_RNR_Dbg_Player")) + 12
    local bw = self:button(bx, cy, T("IGUI_RNR_Dbg_List"), function() C.send("admin", { op = "players" }) end, { icon = "refresh", tip = T("IGUI_RNR_Dbg_ListTip") })
    bx = bx + bw + 10
    local list = #C.players > 0 and C.players or { me }
    for _, name in ipairs(list) do
        local pw = tw(name) + 24
        if bx + pw > x + w - 14 then bx = x + 14; cy = cy + fh(S) + 16 end
        self:button(bx, cy, name, function() self.target = name; C.send("admin", { op = "dump", who = name }) end, { w = pw, gold = name == target, tip = T("IGUI_RNR_Dbg_PickTip") })
        bx = bx + pw + 6
    end
    cy = cy + fh(S) + 22
    -- which skill
    local cols = math.max(4, math.floor((w - 28) / 190))
    local cw = math.floor((w - 28) / cols)
    self.dbgSkill = self.dbgSkill or "Axe"
    for n, id in ipairs(K.ALL) do
        local cx, ry = x + 14 + ((n - 1) % cols) * cw, cy + math.floor((n - 1) / cols) * (fh(S) + 12)
        local s = K.skillName(id) .. (st and "  " .. K.lv(st, id) or "")
        self:button(cx, ry, s, function() self.dbgSkill = id end, { w = cw - 6, h = fh(S) + 8, gold = self.dbgSkill == id })
        if st and C.isReady(st, id) then self:pic("badge", cx + cw - 18, ry - 3, 11, 11, 1, { 0.93, 0.18, 0.18 }) end
    end
    cy = cy + math.ceil(#K.ALL / cols) * (fh(S) + 12) + 8
    local id = self.dbgSkill
    if st then
        local lv = K.lv(st, id)
        self:txt(T("IGUI_RNR_Dbg_Now", target, K.skillName(id), tostring(lv), string.format("%.1f", K.xp(st, id))) .. "   " .. T("IGUI_RNR_Dbg_Next", string.format("%.0f", K.total(id, math.min(10, lv + 1)))), x + 14, cy, COL.text)
    end
    cy = cy + fh(S) + 10
    local function op(name, args)
        args = args or {}
        args.op, args.who, args.id = name, target, id
        return function() C.send("admin", args) end
    end
    local lv = st and K.lv(st, id) or 0
    local rows = {
        { { "Fill", op("fill"), true }, { "Xp10", op("addXp", { n = 10 }) }, { "Xp500", op("addXp", { n = 500 }) }, { "Up", op("setLevel", { n = lv + 1 }) }, { "Down", op("setLevel", { n = lv - 1 }) }, { "Lv0", op("setLevel", { n = 0 }) }, { "Lv10", op("setLevel", { n = 10 }) } },
        { { "FillAll", op("fillAll"), true }, { "OpenAll", op("openAll") }, { "ClearAb", op("clearAbilities") } },
        { { "Restart", op("restart") }, { "Restore", op("restore") }, { "Dump", op("dump") }, { "IconPlace", function() K.Float.resetPlace() end }, { "BarPlace", function() K.Slots.resetPlace() end } },
        { { "Cooldowns", op("cooldowns"), true }, { "Herbs", op("herbs") } },
    }
    for _, i in ipairs(WIN.working()) do table.insert(rows[4], { "Job", op("job", { n = i }), false, C.profName(i) }) end
    for _, row in ipairs(rows) do
        local rx = x + 14
        for _, b in ipairs(row) do
            local label = T("IGUI_RNR_Dbg_" .. b[1], b[4])
            local ww = tw(label) + 26
            if rx + ww > x + w - 14 then rx = x + 14; cy = cy + fh(S) + 16 end
            self:button(rx, cy, label, b[2], { w = ww, gold = b[3], tip = T("IGUI_RNR_Dbg_" .. b[1] .. "Tip") })
            rx = rx + ww + 8
        end
        cy = cy + fh(S) + 18
    end
    local sv = {}
    for _, k in ipairs({ "Enabled", "LockPassive", "KeepExtraXP", "ResetOldCharacters", "AbilityInOrder", "ReadyNotice", "AbilityEffects" }) do sv[#sv + 1] = k .. " = " .. tostring(K.on(k)) end
    sv[#sv + 1] = "CooldownPercent = " .. tostring(K.num("CooldownPercent"))
    self:para(T("IGUI_RNR_Dbg_Sandbox") .. " " .. table.concat(sv, ", "), x + 14, cy + 4, w - 28, COL.dim, S, 3)
end

return W
