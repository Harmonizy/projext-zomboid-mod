--============================================================================
-- HARMONIE - ROCK N ROLE 1.18.0: the crafting window (client)
--
-- One window for everything abilities make, upgrade, change, mend or take
-- apart. A right-click on the ground opens it (BN.ground). On the left the
-- abilities by what they do, in the middle what you can make or work on, right
-- what it takes (green = you have it), below the button and the time.
-- Quick crafts of the field are Actives instead (shared/RNR_Quick.lua). The server takes the material and gives the
-- result; closing the window or walking away stops the work, nothing is lost.
-- Lists are read on opening, after a piece of work and with Refresh.
--   BN.open(ability, item id)   BN.OPEN[ability] = other windows by ability
-- Four kinds of ability in here: a list to make (N.CRAFT), a work on something
-- (N.WORK), a craft with a cooldown (FX.DEF.use, asked by its name), and one
-- with a window of its own (the herb table).
--============================================================================

require "HARMONIE_RNR/RNR_Cards"
local K = HARMONIE_RNR
local C, FX, N, BX, LK, SL = K.Client, K.FX, K.Nature, K.Box, K.Look, K.Slots
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M = WIN.S, WIN.M
K.Bench = K.Bench or {}
local BN = K.Bench
local V = BX.Class:derive("HARMONIE_RNR_Bench")
BN.Class = V
local function LOG(fmt, ...) K.log("Bench", fmt, ...) end

-- which abilities have a window of their own, and how it opens
BN.OPEN = BN.OPEN or {}
-- what kind of crafting it is: the groups on the left
BN.GROUPS = { { "make", "tool" }, { "upgrade", "more" }, { "change", "level" }, { "mend", "whet" }, { "apart", "bone" } }
BN.KIND = {
    ["furniture_maker.masterpiece"] = "upgrade", ["leatherworker.leather_lining"] = "upgrade", ["leatherworker.masterwork_backpack"] = "upgrade",
    ["garden_chef.perfect_diet"] = "upgrade", ["courier.parcel_packing"] = "upgrade", ["bladesmith.precision_sharpening"] = "upgrade", ["bladesmith.master_edge"] = "upgrade",
    ["metalsmith.master_alloy"] = "upgrade", ["vessel_artisan.glazing"] = "upgrade", ["vessel_artisan.eternal_seal"] = "upgrade", ["kiln_builder.industrial_furnace"] = "upgrade",
    ["garden_chef.diet_cooking"] = "change", ["bladesmith.edge_angle"] = "change", ["weaponsmith.weapon_balance"] = "change",
    ["furniture_maker.restoration"] = "mend", ["weaponsmith.reforge"] = "mend",
    ["weaponsmith.part_salvage"] = "apart", ["bodywork_mechanic.part_recovery"] = "apart",
}
function BN.has(abId)
    local a, d = K.ABILITY[abId], FX.DEF[abId]
    if BN.OPEN[abId] then return true end
    if not a or K.isHotbar(a) then return false end
    return N.CRAFT[abId] ~= nil or N.WORK[abId] ~= nil or d ~= nil and a.type == "C" and (d.use ~= nil or d.window ~= nil)
end
function BN.way(abId)
    local d = FX.DEF[abId] or {}
    return N.CRAFT[abId] and "craft" or N.WORK[abId] and "work" or d.window and "window" or "use"
end
-- one of them can do both: a craft with a cooldown makes the material, a work puts it in (master alloy)
function BN.both(abId)
    local d = FX.DEF[abId]
    return N.WORK[abId] ~= nil and d ~= nil and d.use ~= nil
end
function BN.openAny(abId)
    if BN.OPEN[abId] then return BN.OPEN[abId]() end
    return BN.open(abId)
end
-- { { "make", icon, { ability ... } } ... }: the craft abilities; all = also those not opened yet
function BN.groups(all)
    local p, by, n = C.me(), {}, 0
    for _, pr in ipairs(K.PROFS) do
        for _, a in ipairs(pr.abilities) do
            if a.type == "C" and BN.has(a.id) and (all or K.has(p, a.id)) then
                local k = BN.KIND[a.id] or "make"
                by[k] = by[k] or {}
                by[k][#by[k] + 1] = a
                if K.has(p, a.id) then n = n + 1 end
            end
        end
    end
    local out = {}
    for _, g in ipairs(BN.GROUPS) do if by[g[1]] then out[#out + 1] = { g[1], g[2], by[g[1]] } end end
    return out, n
end
function BN.first()
    for _, g in ipairs((BN.groups())) do return g[3][1].id end
    return nil
end

function BN.open(abId, itemId)
    local p = C.me()
    abId = abId or BN.last and K.has(p, BN.last) and BN.last or BN.first()
    if not p or not C.st or not abId or not BN.has(abId) then return end
    if not K.has(p, abId) then return C.tell(T("IGUI_RNR_Why_notOpen"), true) end
    if BN.box then BN.box:close() end
    local o = V:new(860, fh(M) + fh(S) * 3 + 14 + 390, T("IGUI_RNR_Bn_title"))
    BN.box = o:show()
    o:take(abId, itemId)
    return o
end
-- one of the abilities on the left
function V:take(abId, itemId, way)
    if self.phase == "work" or self.phase == "wait" then return end
    self.ab, self.accent, self.phase = abId, K.PROFS[K.ABILITY[abId].prof].rgb, "pick"
    self.way, self.list, self.pick, self.scroll.bench = way or BN.both(abId) and not itemId and "use" or BN.way(abId), {}, nil, 0
    BN.last = abId
    self:read(itemId)
    LOG("%s (%s), %d thing(s)", abId, self.way, #self.list)
end
function V:onClose() if BN.box == self then BN.box = nil end end
-- what can be made or worked on now
function V:read(itemId)
    local p = C.me()
    local keep = itemId or (self.list and self.list[self.sel] and self.list[self.sel].id)
    self.list = {}
    self.groups, self.openN = BN.groups(C.loadPrefs().bnall == "1")
    if self.way == "use" or self.way == "window" then return self:look() end
    if N.CRAFT[self.ab] then
        for _, q in ipairs(N.CRAFT[self.ab]) do
            self.list[#self.list + 1] = { id = q.id, q = q, send = "craft", ic = q.ic, tex = WIN.itemTex(q.out), name = BX.itemName(q.out), n = q.n }
        end
    else
        local q = N.WORK[self.ab]
        if q.list then
            -- things around you, or one thing with a choice (RNR_Make)
            for _, o in ipairs(q.list(p)) do
                if #self.list < 36 then self.list[#self.list + 1] = { id = o.id, q = q.sub and q.sub[o.pick] or q, send = "work", ic = o.ic or q.ic or "tool", tex = o.t and WIN.itemTex(o.t) or nil, name = o.name, say = o.say, bar = o.bar } end
            end
        elseif q.item then
            N.walk(p, function(it, t)
                if #self.list < 24 and q.test(p, it) then
                    local c, m = tonumber(call(it, "getCondition")), tonumber(call(it, "getConditionMax"))
                    self.list[#self.list + 1] = { id = tonumber(call(it, "getID")), q = q, send = "work", ic = "shield", tex = WIN.itemTex(t), name = N.name(it), bar = c and m and m > 0 and c / m or nil }
                end
            end)
        elseif q.test(p) then
            local thing = q.name ~= nil           -- a new item comes out, or something here is worked on
            self.list[1] = { q = q, send = "work", ic = q.ic or "paw", tex = thing and WIN.itemTex(q.name) or nil, name = thing and BX.itemName(q.name) or T(q.title or "IGUI_RNR_Bn_carcass"), n = 1 }
        end
    end
    self.sel = 1
    local found = false
    for i, e in ipairs(self.list) do
        e.ok, e.have, e.tool, e.lack = N.stock(p, e.q)
        if keep and (e.id == keep or not found and tostring(e.id):sub(1, #tostring(keep) + 1) == tostring(keep) .. ":") then self.sel, found = i, true end
    end
    -- first one that can be made
    if not keep then for i = #self.list, 1, -1 do if self.list[i].ok then self.sel = i end end end
end
-- a craft with a cooldown: what each choice misses now
function V:look()
    local p, d = C.me(), FX.DEF[self.ab]
    local keep = self.pick
    for i, id in ipairs(d.use and (d.picks or { false }) or {}) do
        self.list[i] = { id = id, lack = FX.lack(p, self.ab, id or nil) }
        self.list[i].ok = #self.list[i].lack == 0
    end
    self.sel = 1
    for i = #self.list, 1, -1 do if keep and self.list[i].id == keep or not keep and self.list[i].ok then self.sel = i end end
end
function V:use()
    local e = self.list[self.sel]
    if not e or not e.ok or SL.left(SL.cd, self.ab) > 0 then return end
    LOG("%s asked from the crafting window%s", self.ab, e.id and ", choice " .. e.id or "")
    K.Act.go(self.ab, { pick = e.id or nil })
end
-- the server did it (or refused): things are counted again
function BN.used(abId)
    local o = BN.box
    if not o or o.ab ~= abId then return end
    o.doneAt, o.again = K.nowMs(), K.nowMs() + 700
end
function V:begin()
    local e = self.list[self.sel]
    if not e or not e.ok or self.phase == "work" then return end
    self.phase, self.at, self.till = "work", K.nowMs(), K.nowMs() + e.q.sec * 1000
    C.send("craftBegin", { ab = self.ab, id = e.id })
end
function V:stop(key)
    self.phase = "pick"
    if key then C.tell(T(key), true) end
end
function V:step()
    local now = K.nowMs()
    if self.phase == "work" then
        if call(C.me(), "isPlayerMoving") == true then return self:stop("IGUI_RNR_Bn_moved") end
        if now >= self.till then
            local e = self.list[self.sel]
            self.phase, self.sentAt = "wait", now
            C.send(e.send, { ab = self.ab, id = e.id })
        end
    elseif self.phase == "wait" and now - self.sentAt > 6000 then self:stop("IGUI_RNR_Hb_NoAnswer") end
end
C.H.crafted = function(args)
    local o = BN.box
    if not o or o.ab ~= args.ab then return end
    o.phase = "pick"
    if args.ok then o.doneAt = K.nowMs() end
    -- the bag changes a moment later in multiplayer
    o:read()
    o.again = K.nowMs() + 700
end

-- the abilities, by what they do
function V:side(x, y, w, h)
    local all = C.loadPrefs().bnall == "1"
    local bh = fh(S) + 12
    local busy = self.phase ~= "pick"
    self:scrolled("side", x, y, w, h - bh - 6, function(cy)
        for _, g in ipairs(self.groups or {}) do
            local c = COL.gold
            self:icon(g[2], x + 2, cy + 1, fh(S) + 2)
            self:txt(T("IGUI_RNR_Bg_" .. g[1]), x + fh(S) + 10, cy + 2, c, S)
            self:hit(x, cy, w - 8, fh(S) + 4, nil, T("IGUI_RNR_Bg_" .. g[1] .. "_t"))
            cy = cy + fh(S) + 7
            local d, gap = 46, 5
            local per = math.max(1, math.floor((w - 8 + gap) / (d + gap)))
            for i, a in ipairs(g[3]) do
                local bx, by = x + ((i - 1) % per) * (d + gap), cy + math.floor((i - 1) / per) * (d + gap)
                local have, sel = K.has(C.me(), a.id), a.id == self.ab
                local col = K.PROFS[a.prof].rgb
                local over = have and not busy and self:over(bx, by, d, d)
                self:rect(bx, by, d, d, 1, COL.gap)
                self:pic(WIN.artOf(a), bx + 2, by + 2, d - 4, d - 4, have and 1 or 0.28)
                self:frame(bx, by, d, d, 1, sel and COL.gold or over and COL.white or have and col or COL.line)
                if sel then self:frame(bx + 1, by + 1, d - 2, d - 2, 1, COL.gold) end
                if not have then self:icon("lock", bx + d - 18, by + d - 18, 16) end
                self:hit(bx, by, d, d, have and not busy and function() self:take(a.id) end or nil, C.abilityName(a.id) .. "|" .. C.profName(a.prof) .. "|" .. K.desc(a.id) .. (have and "" or "|" .. T("IGUI_RNR_Bn_locked")), true)
            end
            cy = cy + math.ceil(#g[3] / per) * (d + gap) + 8
        end
        return cy
    end)
    self:button(x, y + h - bh, T(all and "IGUI_RNR_Bn_mine" or "IGUI_RNR_Bn_all"), function()
        C.setPref("bnall", not all and "1" or nil)
        self.groups, self.openN = BN.groups(not all)
    end, { w = w, h = bh, icon = all and "ic_yes" or "ic_lock", tip = T("IGUI_RNR_Bn_all_t") })
end
function V:body(x, y, w, h)
    self:step()
    if self.again and K.nowMs() > self.again then self.again = nil; self:read() end
    if not self.ab then return end
    local sw = math.min(218, math.floor(w * 0.3))
    self:side(x, y, sw, h)
    self:rect(x + sw + 7, y, 1, h, 1, COL.line)
    x, w = x + sw + 16, w - sw - 16
    -- which ability this is
    local a, d = K.ABILITY[self.ab], 52
    self:rect(x, y, d, d, 1, COL.gap)
    self:pic(WIN.artOf(a), x + 2, y + 2, d - 4, d - 4)
    self:frame(x, y, d, d, 1, self.accent)
    self:hit(x, y, w, d, nil, C.quote(self.ab))
    self:txt(C.abilityName(self.ab), x + d + 10, y, self.accent, M)
    local tw2 = 0
    if BN.both(self.ab) then
        local id = self.ab
        for i, q in ipairs({ { "use", "tool" }, { "work", "more" } }) do
            local on, way = self.way == q[1], q[1]
            self:tile(x + w - (3 - i) * 72 + 6, y, 66, d, q[2], T("IGUI_RNR_Bn_way_" .. way), { sel = on, tip = T("IGUI_RNR_Bn_way_" .. way .. "_t"), fn = not on and self.phase == "pick" and function() self:take(id, nil, way) end or nil })
        end
        tw2 = 146
    end
    self:para(K.desc(self.ab), x + d + 10, y + fh(M) + 1, w - d - 14 - tw2, COL.dim, S, 2)
    local top = d + 8
    if fh(M) + 1 + fh(S) * 2 + 4 > d then top = fh(M) + fh(S) * 2 + 12 end
    y, h = y + top, h - top
    if self.way == "use" or self.way == "window" then return self:power(x, y, w, h) end
    return self:work(x, y, w, h)
end
-- a craft with a cooldown, or one with its own window
function V:power(x, y, w, h)
    local e, id = self.list[self.sel], self.ab
    local dfn = FX.DEF[id]
    local bh = fh(S) + 16
    local top = h - bh - 24
    local lw = math.floor(w * 0.52)
    local ix, iy, iw, ih = self:zone(x, y, lw, top, "tool", T(dfn.picks and "IGUI_RNR_Bn_choice" or "IGUI_RNR_Z_work"), { col = self.accent })
    if dfn.picks then
        for i, q in ipairs(self.list) do
            local pick, th = i, 62
            local ty = iy + (i - 1) * (th + 6)
            self:tile(ix, ty, iw, th, "level", T("IGUI_RNR_Pick_" .. q.id), { sel = i == self.sel, badge = not q.ok and "no" or nil, c = q.ok and COL.text or COL.dim, dim = not q.ok, tip = T("IGUI_RNR_Pick_" .. q.id) .. "|" .. T("IGUI_RNR_Pick_" .. q.id .. "_t"),
                fn = function() self.sel, self.pick = pick, q.id end })
        end
    else
        local s = math.min(128, iw - 20, ih - 10)
        self:pic(WIN.artOf(K.ABILITY[id]), ix + (iw - s) / 2, iy + (ih - s) / 2, s, s, e and not e.ok and 0.4 or 1)
    end
    -- right: only what is missing
    local rx, rw = x + lw + 8, w - lw - 8
    local own = self.way == "window"
    local cd = FX.cooldown(id)
    ix, iy, iw, ih = self:zone(rx, y, rw, top, "list", T("IGUI_RNR_Bn_missing"), { col = self.accent, right = cd > 0 and T("IGUI_RNR_Fact_min", string.format("%.0f", cd / 60)) or nil, ricon = cd > 0 and "wait" or nil })
    if not own and e and #e.lack > 0 then
        local per, cw = WIN.grid(iw, 84, 6)
        for i, m in ipairs(e.lack) do
            self:tile(ix + ((i - 1) % per) * (cw + 6), iy + math.floor((i - 1) / per) * 84, cw, 78, m.ic, m.n and "x" .. m.n or T(m.key), { c = COL.bad, badge = "no", tip = T(m.key) })
        end
    else
        self:icon("yes", ix + iw / 2 - 26, iy + 18, 52)
        self:para(T(own and "IGUI_RNR_Bn_own" or "IGUI_RNR_Bn_ready"), ix + 6, iy + 80, iw - 12, COL.text, S, 4)
    end
    local by = y + h - bh
    local left, full = SL.left(SL.cd, id), math.max(1, cd * 1000)
    local a = K.Act and K.Act.now
    local part = left > 0 and 1 - left / full or 0
    if a and a.ab == id and a.action then part = tonumber(call(a, "getJobDelta")) or 0 end
    self:meter(x, by - 16, w, 8, part, left > 0 and COL.dim or self.accent)
    if self.doneAt and K.nowMs() - self.doneAt < 1600 then self:icon("yes", x + w / 2 - 28, y + top / 2 - 28, 56, 1) end
    local rw2 = bh + 4
    if own then
        self:button(x, by, T("IGUI_RNR_OpenWindow"), function() self:close(); K.Herbs.open() end, { w = w, h = bh, gold = true, col = self.accent, icon = "ic_tool" })
        return
    end
    local why = left > 0 and T("IGUI_RNR_Why_cooldown", tostring(math.ceil(left / 1000))) or not e and T("IGUI_RNR_Bn_nothing") or not e.ok and C.lackTip(e.lack) or nil
    self:button(x, by, left > 0 and T("IGUI_RNR_Why_cooldown", tostring(math.ceil(left / 1000))) or C.abilityName(id), not why and function() self:use() end or nil, { w = w - rw2 - 6, h = bh, gold = true, col = self.accent, icon = left > 0 and "ic_wait" or "ic_tool", off = why ~= nil, tip = why or T("IGUI_RNR_Bn_start") })
    self:button(x + w - rw2, by, "", function() self:read() end, { w = rw2, h = bh, icon = "refresh", tip = T("IGUI_RNR_RefreshTip2") })
end
function V:work(x, y, w, h)
    local e = self.list[self.sel]
    local bh = fh(S) + 16
    local top = h - bh - 24
    local lw = math.floor(w * 0.52)
    -- left: what
    local n = #self.list
    local ix, iy, iw, ih = self:zone(x, y, lw, top, "tool", T(N.CRAFT[self.ab] and "IGUI_RNR_Z_make" or "IGUI_RNR_Z_work"), { col = self.accent, right = tostring(n) })
    if n == 0 then
        self:icon("ban", ix + iw / 2 - 24, iy + 20, 48, 0.8)
        local w = N.WORK[self.ab]
        self:para(T(w and w.none or "IGUI_RNR_Bn_none_" .. (w and (w.item or w.list) and "item" or "body")), ix + 8, iy + 78, iw - 16, COL.dim, S, 4)
    end
    self:scrolled("bench", ix, iy, iw, ih, function(cy)
        local per, cw = WIN.grid(iw - 8, 84, 6)
        for i, q in ipairs(self.list) do
            local tx, ty = ix + ((i - 1) % per) * (cw + 6), cy + math.floor((i - 1) / per) * 88
            local pick = i
            self:tile(tx, ty, cw, 82, q.ic, (q.n or 1) > 1 and "x" .. q.n or q.name, { tex = q.tex, sel = i == self.sel, badge = not q.ok and "no" or nil, bar = q.bar, c = q.ok and COL.text or COL.dim, sub = q.say, tip = q.name .. (q.say and "|" .. q.say or "") .. (not q.ok and "|" .. C.lackTip(q.lack) or ""), dim = not q.ok,
                fn = self.phase == "pick" and function() self.sel = pick end or nil })
        end
        return cy + math.ceil(n / per) * 88
    end)
    -- right: what it takes
    local rx = x + lw + 8
    local rw = w - lw - 8
    ix, iy, iw, ih = self:zone(rx, y, rw, top, "list", T("IGUI_RNR_Z_needs"), { col = self.accent, right = e and T("IGUI_RNR_Fact_sec", tostring(e.q.sec)) or nil, ricon = e and "clock" or nil })
    if e then
        local per, cw = WIN.grid(iw, 70, 6)
        local i = 0
        local function put(ic, v, o)
            self:tile(ix + (i % per) * (cw + 6), iy + math.floor(i / per) * 80, cw, 74, ic, v, o)
            i = i + 1
        end
        for k, q in ipairs(e.q.needs) do
            local ok = e.have[k] >= q.n
            put(q.ic, e.have[k] .. "/" .. q.n, { c = ok and COL.good or COL.bad, badge = ok and "yes" or "no", tip = T(q.key) .. "|" .. T("IGUI_RNR_Bn_have", tostring(e.have[k]), tostring(q.n)) .. (q.uses and "|" .. T("IGUI_RNR_Bn_uses") or "") })
        end
        if e.q.tool then put(e.q.tool.ic, "", { badge = e.tool and "yes" or "no", tip = T(e.q.tool.key) .. "|" .. T(e.tool and "IGUI_RNR_Bn_tool" or "IGUI_RNR_Bn_noTool") }) end
        -- what comes out
        local oy = iy + ih - 58
        if math.ceil(i / per) * 80 <= ih - 62 then
            self:rect(ix, oy - 5, iw, 1, 1, COL.line)
            self:tile(ix, oy, iw, 56, e.ic, e.name, { tex = e.tex, tip = e.name .. "|" .. K.desc(self.ab), sub = (e.n or 1) > 1 and "x" .. e.n or nil, c = COL.gold })
        end
    end
    -- below: time and button
    local by = y + h - bh
    local part = self.phase == "work" and (K.nowMs() - self.at) / math.max(1, self.till - self.at) or self.phase == "wait" and 1 or 0
    self:meter(x, by - 16, w, 8, part, self.accent)
    if self.doneAt and K.nowMs() - self.doneAt < 1600 then self:icon("yes", x + w / 2 - 28, y + top / 2 - 28, 56, 1) end
    local rw2 = bh + 4
    if self.phase == "pick" then
        local why = not e and T("IGUI_RNR_Bn_nothing") or not e.ok and C.lackTip(e.lack) or nil
        self:button(x, by, C.abilityName(self.ab), not why and function() self:begin() end or nil, { w = w - rw2 - 6, h = bh, gold = true, col = self.accent, icon = "ic_tool", off = why ~= nil, tip = why or T("IGUI_RNR_Bn_start") })
    else self:button(x, by, T("IGUI_RNR_Bn_stop"), self.phase == "work" and function() self:stop() end or nil, { w = w - rw2 - 6, h = bh, icon = "ic_ban" }) end
    self:button(x + w - rw2, by, "", self.phase == "pick" and function() self:read() end or nil, { w = rw2, h = bh, icon = "refresh", tip = T("IGUI_RNR_RefreshTip2") })
end

-- ------------------------------------------------------------------ right-click
-- what a work misses now. With choices: nothing as long as one of them can be done.
-- A list of things to make is never closed: it shows what each of them takes.
function BN.lack(abId, itemId)
    local q, p = N.WORK[abId], C.me()
    if not q or not p then return {} end
    -- the thing clicked on: only the choices it has now
    local list, best = {}, nil
    if itemId and q.sub and q.list then
        local id = tostring(itemId)
        for _, o in ipairs(q.list(p)) do if o.id == id or o.id:sub(1, #id + 1) == id .. ":" then list[#list + 1] = q.sub[o.pick] end end
    end
    if #list == 0 then for _, w in pairs(q.sub or { q }) do list[#list + 1] = w end end
    for _, w in ipairs(list) do
        local _, _, _, out = N.stock(p, w)
        if not best or #out < #best then best = out end
    end
    return best or {}
end
function BN.option(context, abId, itemId, world, fn)
    local opt = context:addOption(C.abilityName(abId), nil, fn or function() BN.open(abId, itemId) end)
    local menu = world and ISWorldObjectContextMenu or ISInventoryPaneContextMenu
    local tt = menu and menu.addToolTip and menu.addToolTip()
    -- work on a thing: grey while something is missing, and then only that is said
    local lack = BN.lack(abId, itemId)
    if opt and #lack > 0 then opt.notAvailable, opt.onSelect = true, nil end
    if tt and opt then tt.description = #lack > 0 and T("IGUI_RNR_Why_lack", BX.lackText(lack)) or K.desc(abId); opt.toolTip = tt end
    return opt
end
-- right-click on the ground: one entry, everything is inside
function BN.ground(context)
    local _, n = BN.groups()
    if n == 0 then return end
    local opt = context:addOption(T("IGUI_RNR_Bn_title"), nil, function() BN.open() end)
    if not opt then return end
    local tt = ISWorldObjectContextMenu and ISWorldObjectContextMenu.addToolTip and ISWorldObjectContextMenu.addToolTip()
    if tt then tt.description = T("IGUI_RNR_Bn_title_t", tostring(n)); opt.toolTip = tt end
    opt.iconTexture = WIN.tex("ic_tool_s") or WIN.tex("ic_tool")
end
function BN.uses(abId, item, t)
    for _, q in ipairs(N.CRAFT[abId]) do
        for _, w in ipairs(q.needs) do if N.fits(w.types, item, t) then return true end end
        if q.tool and N.fits(q.tool.types, item, t) then return true end
    end
    return false
end
function BN.items(context, p, item, t)
    for abId in pairs(N.CRAFT) do if not N.isQuick(abId) and K.has(p, abId) and BN.uses(abId, item, t) then BN.option(context, abId, nil, false) end end
    for abId, q in pairs(N.WORK) do
        if N.isQuick(abId) then q = nil end      -- a press of a slot, not here
        if not q then
        elseif q.item and K.has(p, abId) and q.test(p, item) then BN.option(context, abId, tonumber(call(item, "getID")), false)
        elseif not q.item and K.has(p, abId) then
            local hit = false
            for _, u in pairs(q.sub or { q }) do for _, w in ipairs(u.needs) do hit = hit or N.fits(w.types, item, t) end end
            if hit then BN.option(context, abId, nil, false) end
        end
    end
end
-- the thing you clicked on: furniture, a wall, a car ...
function BN.world(context, p, objects)
    for abId, q in pairs(N.WORK) do
        if q.at and not N.isQuick(abId) and K.has(p, abId) then
            local ok, id = pcall(q.at, p, objects)
            if ok and id then BN.option(context, abId, id, true)
            elseif not ok then K.logOnce("at:" .. abId, "Bench", "%s could not look: %s", abId, tostring(id)) end
        end
    end
end

return BN
