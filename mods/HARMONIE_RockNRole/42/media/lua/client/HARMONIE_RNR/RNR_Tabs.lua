--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: the other tabs (client)
--   active  every ability by kind, the four slots, their keys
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
        if q.y + q.h <= y or q.y >= y + h then table.remove(self.hits, i)
        else
            local top, bot = math.max(q.y, y), math.min(q.y + q.h, y + h)
            q.y, q.h = top, bot - top
        end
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

-- ------------------------------------------------------------------ abilities: all 165 by kind, the slots, the switches
-- P = works by itself, A = pressed (all that go into a slot), C = made or worked with
local KINDS = { { "P", "eye", COL.good }, { "A", "press", COL.extra }, { "C", "tool", COL.sub } }
function WIN.kindOf(a)
    return K.isHotbar(a) and "A" or a.type:sub(1, 1)
end
local ORDER = { on = 0, paused = 1, ready = 2, locked = 3 }
local groups
local function abilityGroups(st)
    if groups and groups.gen == C.gen then return groups end
    groups = { gen = C.gen, open = {} }
    for _, q in ipairs(KINDS) do groups[q[1]], groups.open[q[1]] = {}, 0 end
    local rank = {}
    for _, pr in ipairs(K.PROFS) do
        for _, a in ipairs(pr.abilities) do
            local s, k = C.abilityState(st, a.id), WIN.kindOf(a)
            groups[k][#groups[k] + 1] = { a = a, s = s }
            if s == "on" or s == "paused" then groups.open[k] = groups.open[k] + 1 end
            rank[a.id] = (ORDER[s] or 3) * 10000 + a.prof * 10 + a.step
        end
    end
    for _, q in ipairs(KINDS) do table.sort(groups[q[1]], function(p, r) return rank[p.a.id] < rank[r.a.id] end) end
    return groups
end
-- the tick "only the abilities I have" (kept on this computer, ticked at first)
function WIN.onlyMine() return C.loadPrefs().mine ~= "0" end
local function shown(show, s) return show == "all" or show == "ready" and s == "ready" or show == "mine" and (s == "on" or s == "paused") end
function W:drawActive(x, y, w, h)
    local st = C.st
    local g = abilityGroups(st)
    local lw = math.floor(w * 0.52)
    local slotOf = {}
    for s = 1, K.SLOTS do if st.eq[s] then slotOf[st.eq[s]] = s end end
    -- what is shown: the kind; then only what this player has (the tick), or only what can be opened now
    self.abKind = self.abKind or "all"
    local show = self.abReady and "ready" or WIN.onlyMine() and "mine" or "all"
    local bh = fh(S) + 14
    local n = #KINDS + 1
    local bw = math.floor((lw - 12 - (bh + 4) - 4 - (n - 1) * 4) / n)
    local bx = x
    for i = 0, #KINDS do
        local q = KINDS[i] or { "all", "gem", COL.white }
        local on = self.abKind == q[1]
        self:button(bx, y, T("IGUI_RNR_Kd_" .. q[1]), function() self.abKind = q[1]; self.scroll.active = 0 end, { w = bw, h = bh, icon = "ic_" .. q[2], gold = on, col = q[3], tip = T("IGUI_RNR_Kd_" .. q[1]) .. "|" .. T("IGUI_RNR_Kd_" .. q[1] .. "_t") })
        bx = bx + bw + 4
    end
    bx = bx + 4
    self:iconButton(bx, y, bh, "unlock", function() self.abReady = not self.abReady; self.scroll.active = 0 end, T("IGUI_RNR_Sh_ready"), { on = self.abReady })
    local cb = fh(S) + 4
    local cy0, label = y + bh + 7, T("IGUI_RNR_Sh_mine")
    local cw0 = cb + 8 + tw(label)
    local hot = self:over(x, cy0, cw0, cb)
    self:rect(x, cy0, cb, cb, 1, COL.gap)
    self:frame(x, cy0, cb, cb, 1, (hot or show == "mine") and COL.gold or COL.line)
    if show == "mine" then self:icon("yes", x + 2, cy0 + 2, cb - 4) end
    self:txt(label, x + cb + 8, cy0 + 2, hot and COL.white or COL.text)
    self:hit(x, cy0, cw0, cb, function()
        -- while "can be opened" is on, the tick is off: a click then comes back to what the player has
        C.setPref("mine", show == "mine" and "0" or "1")
        self.abReady, self.scroll.active = nil, 0
        K.log("Window", "ability list: %s", WIN.onlyMine() and "only the opened ones" or "all")
    end, T("IGUI_RNR_Sh_mineTip"), true)
    local top = cy0 + cb + 8
    -- left: a zone of pictures for each kind, one under the other
    self:scrolled("active", x, top, lw, y + h - top, function(cy)
        local foot = y + h
        for _, z in ipairs(KINDS) do
            if self.abKind == "all" or self.abKind == z[1] then
                local list = {}
                for _, q in ipairs(g[z[1]]) do if shown(show, q.s) then list[#list + 1] = q end end
                local per, cw = WIN.grid(lw - 30, 56, 6)
                local zh = #list == 0 and WIN.ZONE() + 40 or WIN.ZONE() + math.ceil(#list / per) * (cw + 6) - 6
                local ix, iy, iw = self:zone(x, cy, lw - 12, zh, z[2], T("IGUI_RNR_Kd_" .. z[1]), { col = z[3], right = g.open[z[1]] .. " / " .. #g[z[1]], ricon = "yes", tip = T("IGUI_RNR_Kd_" .. z[1] .. "_t") })
                if #list == 0 then
                    self:icon("lock", ix, iy, 32, 0.7)
                    self:para(T(show == "ready" and "IGUI_RNR_Sh_noReady" or "IGUI_RNR_Act_None"), ix + 42, iy + 4, iw - 46, COL.dim, S, 2)
                end
                for i, q in ipairs(list) do
                    local tx, ty = ix + ((i - 1) % per) * (cw + 6), iy + math.floor((i - 1) / per) * (cw + 6)
                    if ty + cw > top and ty < foot then
                        local a, state = q.a, q.s
                        local slots = state == "on" and K.isHotbar(a)
                        self:artTile(tx, ty, cw, a, state, { sel = self.abSel == a.id, slot = slotOf[a.id], face = true, quiet = true,
                            fn = function()
                                -- a second click puts it away; after it went into a slot the click takes it up again
                                local away = self.abSel == a.id and (not slots or self.pick == a.id)
                                self.abSel = not away and a.id or nil
                                self.pick = slots and self.abSel or nil
                            end,
                            tip = function() return C.abilityTip(a.id, state) .. "|" .. T(slots and "IGUI_RNR_Act_PickTip" or "IGUI_RNR_Act_SeeTip") end })
                    end
                end
                cy = cy + zh + 10
            end
        end
        return cy
    end)
    if self.pick and not self.abSel then self.abSel = self.pick end
    if self.pick and not K.active(st, self.pick) then self.pick = nil end
    -- right: four slots side by side
    local sx, sw = x + lw + 6, w - lw - 6
    local function slot(s, tx, ty, d)
        local abId = st.eq[s]
        local a = abId and K.ABILITY[abId]
        local can, why = false, nil
        if self.pick then can, why = K.equipCheck(st, s, self.pick) end
        why = why and T(why)
        local tip = self.pick and (can and T("IGUI_RNR_Act_PutTip", C.abilityName(self.pick), tostring(s)) or why)
            or not a and T("IGUI_RNR_Act_EmptyTip") or nil
        local fn = self.pick and function()
            if can then C.send("equip", { slot = s, ab = self.pick }); self.pick = nil
            else C.tell(why, true) end
        end or nil
        if a then self:artTile(tx, ty, d, a, K.active(st, abId) and "on" or "paused", { slot = s, grey = true, face = true, fn = fn, tip = tip })
        else
            self:rect(tx, ty, d, d, self:over(tx, ty, d, d) and 1 or 0.7, COL.dark)
            self:icon("press", tx + d * 0.25, ty + d * 0.25, d * 0.5, 0.35)
            self:hit(tx, ty, d, d, fn, tip, true)
        end
        if self.pick then
            local c = can and COL.gold or COL.bad
            self:frame(tx - 2, ty - 2, d + 4, d + 4, 1, c)
            if can then self:frame(tx - 3, ty - 3, d + 6, d + 6, 0.4 + 0.6 * self.pulse, c) end
        elseif a and K.isUlt(a) then self:frame(tx - 2, ty - 2, d + 4, d + 4, 1, COL.gold) end
        if a then
            local b = math.max(20, math.floor(d * 0.26))
            self:iconButton(tx + d - b, ty + d - b, b, "ban", function() C.send("equip", { slot = s }) end, T("IGUI_RNR_Act_ClearTip"))
        end
        return a
    end
    local ks = K.Slots and K.Slots.keyName or tostring
    -- the key of a slot: press this, then the new key
    local kh = fh(S) + 10
    local function keyButton(s, tx, ty, tw3)
        local wait = self.keyFor == s
        local name = tostring(ks(s))
        self:button(tx, ty, wait and T("IGUI_RNR_Key_wait") or name ~= "" and name or T("IGUI_RNR_Key_no"), function()
            self.keyFor = not wait and s or nil
            if self.keyFor then C.tell(T("IGUI_RNR_Key_ask")) end
        end, { w = tw3, h = kh, icon = "ic_key", tip = T("IGUI_RNR_Key_tip") })
        if wait then self:frame(tx - 1, ty - 1, tw3 + 2, kh + 2, 0.4 + 0.6 * self.pulse, COL.gold) end
    end
    local d = math.floor(math.min(150, (sw - 18 - 30) / 4, h * 0.2))
    local zh = WIN.ZONE() + d + kh + 6
    local ix, iy, iw = self:zone(sx, y, sw, zh, "press", T("IGUI_RNR_Act_Slots"), { tip = T("IGUI_RNR_Act_Rule") })
    local gap = math.min(16, math.floor((iw - d * 4) / 3))
    for s = 1, K.SLOTS do
        local tx = ix + (s - 1) * (d + gap)
        slot(s, tx, iy, d)
        keyButton(s, tx, iy + d + 6, d)
    end
    local cy = y + zh + 10
    -- the switches at the bottom
    local sh = WIN.ZONE() + 40
    local by = y + h - sh
    ix, iy, iw = self:zone(sx, by, sw, sh, "gear", T("IGUI_RNR_Z_switches"), {})
    local bx = ix
    local bar = C.loadPrefs().bar ~= "0"
    if K.Slots then self:iconButton(bx, iy, 40, "press", K.Slots.toggle, T(bar and "IGUI_RNR_Act_BarOff" or "IGUI_RNR_Act_BarOn") .. "|" .. T("IGUI_RNR_Act_BarTip"), { on = bar, off = not bar }); bx = bx + 48
        local flat = K.Slots.flat()
        self:iconButton(bx, iy, 40, flat and "bar_h" or "bar_v", K.Slots.turn, T(flat and "IGUI_RNR_Act_BarV" or "IGUI_RNR_Act_BarH") .. "|" .. T("IGUI_RNR_Act_BarTurn"), {}); bx = bx + 48
    end
    if K.Hud then
        local off = K.Hud.off()
        self:iconButton(bx, iy, 40, "list", K.Hud.toggle, T(off and "IGUI_RNR_Act_HudOn" or "IGUI_RNR_Act_HudOff") .. "|" .. T("IGUI_RNR_Act_HudTip"), { on = not off, off = off })
        bx = bx + 48
    end
    if K.Alert then
        self:iconButton(bx, iy, 40, "warn", K.Alert.settings, T("IGUI_RNR_Hs_title") .. "|" .. T("IGUI_RNR_Hs_open"), {})
        bx = bx + 48
    end
    if K.Act and K.on("AbilitySounds") then
        local off = C.loadPrefs().snd == "0"
        self:iconButton(bx, iy, 40, "note", K.Act.toggle, T(off and "IGUI_RNR_Act_SndOn" or "IGUI_RNR_Act_SndOff") .. "|" .. T("IGUI_RNR_Act_SndTip"), { on = not off, off = off })
        bx = bx + 48
    end
    local keys = {}
    for i = 1, K.SLOTS do keys[i] = tostring(ks(i)) end
    if K.Slots then self:iconButton(bx, iy, 40, "key", K.Slots.resetKeys, T("IGUI_RNR_Key_back") .. "|" .. T("IGUI_RNR_Act_Keys", table.concat(keys, ", "))) end
    -- between: the one picked, or how it works in three pictures
    local mh = by - cy - 10
    if mh >= WIN.ZONE() + 50 then
        local a = self.abSel and K.ABILITY[self.abSel]
        if a then
            self:drawAbility(sx + 6, cy, sw - 12, mh - 34, st, a, K.PROFS[a.prof].rgb)
            self:button(sx, cy + mh - 28, T("IGUI_RNR_Act_ToTree"), function() self:selectJob(a.prof, a.id); self.sel = { ab = a.id }; self:setTab("tree") end, { w = sw, h = 28, icon = "ic_way", tip = T("IGUI_RNR_Act_ToTreeTip") })
        else
            ix, iy, iw = self:zone(sx, cy, sw, mh, "book", T("IGUI_RNR_Z_how"), {})
            local n = 3
            local cw = math.floor((iw - 12) / n)
            for i, q in ipairs({ { "look", "pick" }, { "press", "put" }, { "key", "use" } }) do
                self:tile(ix + (i - 1) * (cw + 6), iy, cw, math.min(110, mh - WIN.ZONE()), q[1], i .. ". " .. T("IGUI_RNR_How_" .. q[2]), { tip = T("IGUI_RNR_How_" .. q[2] .. "_t") })
            end
        end
    end
end

-- ------------------------------------------------------------------ the character
local function who()
    local p = C.me()
    local out = { name = tostring(call(p, "getFullName") or "?"), prof = "-", traits = {}, hours = tonumber(call(p, "getHoursSurvived")) or 0, kills = tonumber(call(p, "getZombieKills")) or 0 }
    local prof = call(call(p, "getDescriptor"), "getCharacterProfession")
    if prof and CharacterProfessionDefinition then
        local ok, def = pcall(CharacterProfessionDefinition.getCharacterProfessionDefinition, prof)
        if ok and def then out.prof, out.tex = tostring(call(def, "getUIName") or "-"), call(def, "getTexture") end
    end
    local known = call(call(p, "getCharacterTraits"), "getKnownTraits")
    if CharacterTraitDefinition then
        for i = 0, (tonumber(call(known, "size")) or 0) - 1 do
            local ok, def = pcall(CharacterTraitDefinition.getCharacterTraitDefinition, known:get(i))
            local label = ok and call(def, "getLabel")
            if label then out.traits[#out.traits + 1] = { name = tostring(label), tex = call(def, "getTexture"), tip = call(def, "getDescription") } end
        end
    end
    return out
end
function W:drawChar(x, y, w, h)
    local st = C.st
    if not self.who or self.whoGen ~= C.gen then self.who, self.whoGen = who(), C.gen end
    local q = self.who
    local lw = math.floor(math.max(290, w * 0.26))
    -- who
    local th = fh(S) * 2 + 44
    local ix, iy, iw = self:zone(x, y, lw, WIN.ZONE() + 54 + th + 6, "person", q.name, { right = T("IGUI_RNR_Char_Days", tostring(math.floor(q.hours / 24)), tostring(math.floor(q.hours % 24))), ricon = "days", tip = T("IGUI_RNR_Char_Survived") })
    if q.tex then self:drawTextureScaled(q.tex, ix, iy, 46, 46, 1, 1, 1, 1) else self:icon("person", ix, iy, 46) end
    self:txt(fit(q.prof, iw - 58, M), ix + 56, iy + (46 - fh(M)) / 2, COL.text, M)
    local cw = math.floor((iw - 12) / 3)
    local openN, all = C.calc().openN, K.countOf(K.ABILITY)
    for i, t in ipairs({
        { "skull", tostring(q.kills), "Char_Kills" },
        { "gem", openN .. "/" .. all, "Char_Abilities", openN / all },
        { "unlock", tostring(C.calc().canN), "Char_CanOpen" },
    }) do self:tile(ix + (i - 1) * (cw + 6), iy + 54, cw, th, t[1], t[2], { tip = T("IGUI_RNR_" .. t[3]) .. ": " .. t[2], bar = t[4], bc = COL.gold, c = i == 3 and C.calc().canN > 0 and COL.gold or nil }) end
    local cy = y + WIN.ZONE() + 54 + th + 16
    -- the best professions, as faces
    local best = {}
    for i in ipairs(K.PROFS) do best[i] = i end
    table.sort(best, function(a, b)
        local p, r = K.profLevel(st, a), K.profLevel(st, b)
        if p ~= r then return p > r end
        return a < b
    end)
    local per, bw = WIN.grid(lw - 18, 56, 6, 6)
    ix, iy, iw = self:zone(x, cy, lw, WIN.ZONE() + bw + fh(S) + 8, "crown", T("IGUI_RNR_Char_Best"), {})
    for n = 1, per do
        local i = best[n]
        local pr = K.PROFS[i]
        local tx = ix + (n - 1) * (bw + 6)
        local over = self:over(tx, iy, bw, bw)
        self:rect(tx, iy, bw, bw, over and 0.5 or 0.25, pr.rgb)
        self:pic("p_" .. pr.id, tx + 2, iy + 2, bw - 4, bw - 4)
        self:frame(tx, iy, bw, bw, 1, over and COL.white or pr.rgb)
        self:txtC(tostring(K.profLevel(st, i)), tx + bw / 2, iy + bw + 4, pr.rgb)
        self:hit(tx, iy, bw, bw, function() self:selectJob(i); self:setTab("tree") end, C.profName(i) .. "|" .. T("IGUI_RNR_LvN", tostring(K.profLevel(st, i))) .. "|" .. T("IGUI_RNR_Char_GoTip"), true)
    end
    cy = cy + WIN.ZONE() + bw + fh(S) + 18
    -- traits
    if y + h - cy > WIN.ZONE() + 30 then
        ix, iy, iw = self:zone(x, cy, lw, y + h - cy, "trait", T("IGUI_RNR_Char_Traits"), { right = tostring(#q.traits) })
        if #q.traits == 0 then self:txt(fit(T("IGUI_RNR_Char_NoTraits"), iw), ix, iy + 4, COL.dim) end
        self:scrolled("traits", ix, iy, iw, y + h - iy - 8, function(sy)
            local n, tcw = WIN.grid(iw - 8, 128, 6)
            for i, t in ipairs(q.traits) do
                self:tile(ix + ((i - 1) % n) * (tcw + 6), sy + math.floor((i - 1) / n) * 36, tcw, 32, "trait", t.name, { tex = t.tex, tip = t.name .. (t.tip and "|" .. tostring(t.tip) or "") })
            end
            return sy + math.ceil(#q.traits / n) * 36
        end)
    end

    -- all 35 skills
    local tx, tw2 = x + lw + 10, w - lw - 10
    local ready = C.calc().allN
    local lb = T("IGUI_RNR_LevelAll", tostring(ready))
    local bh = fh(S) + 12
    ix, iy, iw = self:zone(tx, y, tw2, h, "level", T("IGUI_RNR_Char_Skills"), { tip = T("IGUI_RNR_Char_Skills_t"), right = ready > 0 and T("IGUI_RNR_ReadyN", tostring(ready)) or nil, rcol = COL.gold })
    local foot = iy + (h - WIN.ZONE()) - bh
    self:button(ix, foot, lb, ready > 0 and function() C.send("levelAll") end or nil, { w = math.min(iw, tw(lb) + fh(S) + 60), h = bh, gold = true, icon = "up", tip = T("IGUI_RNR_LevelAllTip") })
    local vh = foot - 8 - iy
    local cols = WIN.grid(iw - 8, 96, 8, 9)
    -- as large as the zone allows
    local rows = math.ceil(#K.ALL / cols)
    local cwid = math.floor((iw - 8 - (cols - 1) * 8) / cols)
    local rh = math.max(fh(S) * 2 + 46, math.min(130, math.floor((vh + 8) / rows) - 8))
    self:scrolled("char", ix, iy, iw, vh, function(sy)
        for n, id in ipairs(K.ALL) do
            local rx, ry = ix + ((n - 1) % cols) * (cwid + 8), sy + math.floor((n - 1) / cols) * (rh + 8)
            if ry + rh > iy and ry < iy + vh then
                local lv, rd = K.lv(st, id), C.isReady(st, id)
                local c = C.rgbOf(id)
                local have, need, extra = K.progress(st, id)
                local s = lv >= K.MAX and T("IGUI_RNR_MaxLevel") or T("IGUI_RNR_XpOf", string.format("%.0f", math.floor(have + 0.001)), string.format("%.0f", need))
                if extra >= 1 then s = s .. "|" .. T("IGUI_RNR_Extra", string.format("%.0f", math.floor(extra))) end
                local tip = K.skillName(id) .. "  " .. T("IGUI_RNR_LvOf", tostring(lv)) .. "|" .. s .. "|" .. (rd and T("IGUI_RNR_LevelTip", K.skillName(id), tostring(lv + 1)) or T("IGUI_RNR_Char_SkillTip", K.skillName(id), tostring(K.lv({ lv = st.start }, id))))
                if rd then self:rect(rx - 2, ry - 2, cwid + 4, rh + 4, 0.35 + 0.45 * self.pulse, c) end
                self:tile(rx, ry, cwid, rh, nil, tostring(lv), { pic = "sk_" .. id, tint = c, badge = rd and "level" or nil, c = rd and COL.white or lv > 0 and COL.text or COL.sub, sub = K.skillName(id),
                    bar = lv >= K.MAX and 1 or have / math.max(1, need), bc = rd and COL.white or c, tip = tip,
                    fn = function()
                        if rd then return C.send("level", { id = id, to = lv + 1 }) end
                        self:focusSkill(id)
                        self:setTab("tree")
                    end })
            end
        end
        return sy + rows * (rh + 8)
    end)
end

-- ------------------------------------------------------------------ guide: a picture for every topic, the words of the chosen one beside it
WIN.GUIDE = { "lock", "press", "ap", "trade", "extra", "wheel", "ability", "active", "use", "lines", "caps", "works", "start", "passive", "circle", "icon", "next" }
local TOPIC = { ap = "ap", trade = "trade", circle = "mood", lock = "lock", press = "level", extra = "xp", wheel = "map", ability = "gem", active = "crown", use = "press", lines = "list", caps = "gauge", works = "yes", start = "baby", passive = "fist", icon = "aim", next = "skull" }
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
    local topic = self.topic or WIN.GUIDE[1]
    local lw = math.floor(w * 0.56)
    local ix, iy, iw, ih = self:zone(x, y, lw, h, "book", T("IGUI_RNR_Z_topics"), {})
    self:scrolled("guide", ix, iy, iw, ih, function(sy)
        local cols, cw = WIN.grid(iw - 8, 150, 8)
        local ch = 64 + fh(S) + 14
        for n, id in ipairs(WIN.GUIDE) do
            self:tile(ix + ((n - 1) % cols) * (cw + 8), sy + math.floor((n - 1) / cols) * (ch + 8), cw, ch, TOPIC[id], T("IGUI_RNR_G_" .. id), { sel = topic == id, fn = function() self.topic = id end, c = topic == id and COL.gold or nil })
        end
        return sy + math.ceil(#WIN.GUIDE / cols) * (ch + 8)
    end)
    local rx = x + lw + 10
    ix, iy, iw, ih = self:zone(rx, y, w - lw - 10, h, TOPIC[topic], T("IGUI_RNR_G_" .. topic), {})
    self:icon(TOPIC[topic], ix + (iw - 96) / 2, iy + 6, 96)
    local jobs = WIN.working()
    local cy = iy + 116
    local a1 = topic == "works" and tostring(#jobs) or topic == "ap" and T("IGUI_RNR_Pc", string.format("%.0f", K.num("APRefund"))) or nil
    cy = self:para(T("IGUI_RNR_G_" .. topic .. "_t", a1), ix + 4, cy, iw - 8, COL.text) + 10
    if topic == "ap" and not K.apOn() then self:para(T("IGUI_RNR_Ap_off"), ix + 4, cy, iw - 8, COL.bad)
    elseif topic == "ap" then
        -- the price of every point up to the highest price; gold = the next one
        local cols, cw = WIN.grid(iw, 74, 6)
        local n0, sum = K.apCount(C.st), 0
        -- first the five steps of a profession
        local ab = {}
        for step, a in ipairs(K.PROFS[self.job or 1].abilities) do ab[step] = { WIN.typeIcon(a), T("IGUI_RNR_LvN", tostring(a.lv)) .. ": " .. T("IGUI_RNR_Ap_n", tostring(K.abPrice(a))), { c = COL.extra, tip = T("IGUI_RNR_Ap_stepTip", tostring(step)) } } end
        cy = self:chips(ix, cy, iw, ab) + 8
        for n = 1, 24 do
            local price = K.apPrice(n)
            sum = sum + price
            local tx, ty = ix + ((n - 1) % cols) * (cw + 6), cy + math.floor((n - 1) / cols) * (fh(S) * 2 + 14)
            if ty + fh(S) * 2 + 8 < y + h - 6 then
                self:rect(tx, ty, cw, fh(S) * 2 + 8, n <= n0 and 0.9 or 0.45, n <= n0 and COL.line or COL.gap)
                self:frame(tx, ty, cw, fh(S) * 2 + 8, 1, n == n0 + 1 and COL.gold or COL.line)
                self:txtC(tostring(n), tx + cw / 2, ty + 2, COL.sub)
                self:txtC(tostring(price), tx + cw / 2, ty + fh(S) + 3, n == n0 + 1 and COL.gold or COL.text)
                self:hit(tx, ty, cw, fh(S) * 2 + 8, nil, T("IGUI_RNR_Ap_sum", tostring(n), tostring(price), tostring(sum)), true)
            end
        end
    end
    if topic == "caps" and not K.on("UseCaps") then self:para(T("IGUI_RNR_Cap_off"), ix + 4, cy, iw - 8, COL.gold)
    elseif topic == "caps" then
        local cols, cw = WIN.grid(iw, 200, 8)
        local CAPS = { { "Endurance", "energy" }, { "WorkTime", "wait" }, { "Damage", "fist" }, { "Yield", "meat" }, { "AttackSpeed", "sword" }, { "MoveSpeed", "run" }, { "Wear", "whet" } }
        for n, q in ipairs(CAPS) do
            self:tile(ix + ((n - 1) % cols) * (cw + 8), cy + math.floor((n - 1) / cols) * 58, cw, 50, q[2], T("IGUI_RNR_Cap_" .. q[1]) .. "  " .. T("IGUI_RNR_Pc", string.format("%.0f", K.cap(q[1]) * 100)), {})
        end
        cy = cy + math.ceil(#CAPS / cols) * 58
        self:para(T(K.on("UltimateAboveCaps") and "IGUI_RNR_Cap_ultOn" or "IGUI_RNR_Cap_ultOff"), ix + 4, cy, iw - 8, COL.gold)
    end
    if topic == "works" then
        local cols, cw = WIN.grid(iw, 52, 6)
        for n, i in ipairs(jobs) do
            local tx, ty = ix + ((n - 1) % cols) * (cw + 6), cy + math.floor((n - 1) / cols) * (cw + 6)
            if ty + cw < y + h - 6 then
                self:rect(tx, ty, cw, cw, 0.3, K.PROFS[i].rgb)
                self:pic("p_" .. K.PROFS[i].id, tx + 2, ty + 2, cw - 4, cw - 4)
                self:hit(tx, ty, cw, cw, function() self:selectJob(i); self:setTab("tree") end, C.profName(i) .. "|" .. T("IGUI_RNR_Char_GoTip"), true)
            end
        end
    end
end

-- ------------------------------------------------------------------ debug (admins)
local TOOL = { Fill = "xp", Xp10 = "more", Xp500 = "more", Xp5000 = "more", XpAll500 = "xp", Ap100 = "ap", Up = "level", Down = "to_S", Lv0 = "ban", Lv10 = "crown", FillAll = "xp", OpenAll = "unlock", ClearAb = "lock", Restart = "baby", Restore = "gift", Dump = "list", IconPlace = "aim", BarPlace = "press", Ap500 = "ap", Ap5000 = "ap", ApClear = "apback", Cooldowns = "wait", Herbs = "leaf" }
function W:drawDebug(x, y, w, h)
    local me = K.nameOf(C.me())
    local everyone = self.target == "*"
    local target = everyone and me or self.target or me
    local st = (target ~= me and C.view and C.view.who == target and C.view.st) or (target == me and C.st) or nil
    local bh = fh(S) + 10
    self:scrolled("debug", x, y, w, h, function(cy)
        w = w - 10
        -- who
        local list = #C.players > 0 and C.players or { me }
        local ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + bh, "people", T("IGUI_RNR_Dbg_Player"), { tip = T("IGUI_RNR_Dbg_Help"), right = T("IGUI_RNR_Dbg_Title"), rcol = COL.sub })
        local bx = ix + self:button(ix, iy, T("IGUI_RNR_Dbg_List"), function() C.send("admin", { op = "players" }) end, { icon = "refresh", tip = T("IGUI_RNR_Dbg_ListTip") }) + 10
        local ew = tw(T("IGUI_RNR_Dbg_All")) + fh(S) + 34
        self:button(bx, iy, T("IGUI_RNR_Dbg_All"), function() self.target = "*" end, { w = ew, gold = everyone, icon = "ic_people", tip = T("IGUI_RNR_Dbg_AllTip") })
        bx = bx + ew + 6
        for _, name in ipairs(list) do
            local pw = tw(name) + 24
            if bx + pw <= ix + iw then self:button(bx, iy, name, function() self.target = name; C.send("admin", { op = "dump", who = name }) end, { w = pw, gold = name == target and not everyone, tip = T("IGUI_RNR_Dbg_PickTip") }) end
            bx = bx + pw + 6
        end
        cy = cy + WIN.ZONE() + bh + 8
        -- which skill
        self.dbgSkill = self.dbgSkill or "Axe"
        local id = self.dbgSkill
        local lv = st and K.lv(st, id) or 0
        local cols, cw = WIN.grid(w - 18, 74, 5)
        local rows = math.ceil(#K.ALL / cols)
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + rows * 45 - 5, "level", K.skillName(id), { right = st and T("IGUI_RNR_Dbg_Now", target, K.skillName(id), tostring(lv), string.format("%.1f", K.xp(st, id))) .. "   " .. T("IGUI_RNR_Dbg_Next", string.format("%.0f", K.total(id, math.min(10, lv + 1)))) or nil })
        for n, sid in ipairs(K.ALL) do
            self:tile(ix + ((n - 1) % cols) * (cw + 5), iy + math.floor((n - 1) / cols) * 45, cw, 40, nil, st and tostring(K.lv(st, sid)) or "-", { pic = "sk_" .. sid, tint = C.rgbOf(sid), sel = id == sid, badge = st and C.isReady(st, sid) and "level" or nil, tip = K.skillName(sid), fn = function() self.dbgSkill = sid end })
        end
        cy = cy + WIN.ZONE() + rows * 45 + 3
        local function op(name, args)
            args = args or {}
            args.op, args.who, args.id = name, target, id
            if everyone then
                if not K.Server.FOR_ALL[name] then return nil end
                args.all, args.who = true, nil
            end
            return function() C.send("admin", args) end
        end
        local function tools(zx, zy, zw, zh, icon, key, set, right)
            local jx, jy, jw = self:zone(zx, zy, zw, zh, icon, T("IGUI_RNR_Zd_" .. key), { right = right, rcol = COL.gold })
            local n, tcw = WIN.grid(jw, 150, 6)
            for i, b in ipairs(set) do
                self:button(jx + ((i - 1) % n) * (tcw + 6), jy + math.floor((i - 1) / n) * (bh + 6), T("IGUI_RNR_Dbg_" .. b[1]), b[2], { w = tcw, h = bh, icon = "ic_" .. TOOL[b[1]], tip = T("IGUI_RNR_Dbg_" .. b[1]) .. "|" .. T("IGUI_RNR_Dbg_" .. b[1] .. "Tip") })
            end
        end
        -- gifts: AP and XP, for the chosen player or for everyone who is online
        local give = { { "Ap100", op("addAp", { n = 100 }) }, { "Ap500", op("addAp", { n = 500 }) }, { "Ap5000", op("addAp", { n = 5000 }) }, { "Xp10", op("addXp", { n = 10 }) }, { "Xp500", op("addXp", { n = 500 }) }, { "Xp5000", op("addXp", { n = 5000 }) }, { "XpAll500", op("addXpAll", { n = 500 }) }, { "Fill", op("fill") }, { "FillAll", op("fillAll") } }
        local gn = WIN.grid(w - 18, 150, 6)
        local gh = WIN.ZONE() + math.ceil(#give / gn) * (bh + 6) - 6
        tools(x, cy, w, gh, "gift", "give", give, everyone and T("IGUI_RNR_Dbg_All") or target)
        cy = cy + gh + 8
        local half = math.floor((w - 8) / 2)
        local n = WIN.grid(half - 18, 150, 6)
        local one = { { "Up", op("setLevel", { n = lv + 1 }) }, { "Down", op("setLevel", { n = lv - 1 }) }, { "Lv0", op("setLevel", { n = 0 }) }, { "Lv10", op("setLevel", { n = 10 }) } }
        local all = { { "ApClear", op("clearAp") }, { "OpenAll", op("openAll") }, { "ClearAb", op("clearAbilities") }, { "Restart", op("restart") }, { "Restore", op("restore") }, { "Dump", op("dump") }, { "Cooldowns", op("cooldowns") }, { "Herbs", op("herbs") }, { "IconPlace", function() K.Float.resetPlace() end }, { "BarPlace", function() K.Slots.resetPlace() end } }
        local zh = WIN.ZONE() + math.ceil(#all / n) * (bh + 6) - 6
        tools(x, cy, half, zh, "tool", "skill", one)
        tools(x + w - half, cy, half, zh, "person", "char", all)
        cy = cy + zh + 8
        -- try a profession: its face
        local jobs = WIN.working()
        cols, cw = WIN.grid(w - 18, 50, 5)
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + math.ceil(#jobs / cols) * (cw + 5) - 5, "crown", T("IGUI_RNR_Zd_jobs"), { tip = T("IGUI_RNR_Dbg_JobTip"), right = tostring(#jobs) })
        for i, j in ipairs(jobs) do
            local tx, ty = ix + ((i - 1) % cols) * (cw + 5), iy + math.floor((i - 1) / cols) * (cw + 5)
            local over = self:over(tx, ty, cw, cw)
            self:rect(tx, ty, cw, cw, over and 0.7 or 0.3, K.PROFS[j].rgb)
            self:pic("p_" .. K.PROFS[j].id, tx + 2, ty + 2, cw - 4, cw - 4)
            self:frame(tx, ty, cw, cw, 1, over and COL.white or K.PROFS[j].rgb)
            self:hit(tx, ty, cw, cw, op("job", { n = j }), T("IGUI_RNR_Dbg_Job", C.profName(j)) .. "|" .. T("IGUI_RNR_Dbg_JobTip"), true)
        end
        cy = cy + WIN.ZONE() + math.ceil(#jobs / cols) * (cw + 5) + 3
        -- sandbox
        local sv = {}
        for _, k in ipairs({ "Enabled", "LockPassive", "KeepExtraXP", "ResetOldCharacters", "AbilityInOrder", "ReadyNotice", "AbilityEffects", "APSystem" }) do local on = K.on(k) == true; sv[#sv + 1] = { on and "yes" or "no", k, { c = on and COL.good or COL.dim } } end
        sv[#sv + 1] = { "wait", "CooldownPercent " .. tostring(K.num("CooldownPercent")), {} }
        ix, iy, iw = self:zone(x, cy, w, WIN.ZONE() + (bh + 4) * 2, "gear", T("IGUI_RNR_Dbg_Sandbox"), {})
        self:chips(ix, iy, iw, sv)
        return cy + WIN.ZONE() + (bh + 4) * 2 + 6
    end)
end

return W
