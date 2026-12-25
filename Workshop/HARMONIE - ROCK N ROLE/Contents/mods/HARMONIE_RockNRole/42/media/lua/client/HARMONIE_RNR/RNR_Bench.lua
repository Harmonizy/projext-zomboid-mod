--============================================================================
-- HARMONIE - ROCK N ROLE 1.4.0: the work bench (client)
--
-- One window for everything an ability makes or repairs (N.CRAFT, N.WORK):
-- left what you can make, right what it takes (green = you have it), below
-- the button and the time. The server takes the material and gives the
-- result; closing the window or walking away stops the work, nothing is lost.
-- Lists are read on opening, after a piece of work and with Refresh.
--   BN.open(ability, item id)   BN.OPEN[ability] = other windows by ability
--============================================================================

require "HARMONIE_RNR/RNR_Cards"
local K = HARMONIE_RNR
local C, FX, N, BX, LK = K.Client, K.FX, K.Nature, K.Box, K.Look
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
function BN.has(abId) return N.CRAFT[abId] ~= nil or N.WORK[abId] ~= nil or BN.OPEN[abId] ~= nil end
function BN.openAny(abId)
    if BN.OPEN[abId] then return BN.OPEN[abId]() end
    return BN.open(abId)
end

function BN.open(abId, itemId)
    local p = C.me()
    if not p or not C.st or not (N.CRAFT[abId] or N.WORK[abId]) then return end
    if not K.has(p, abId) then return C.tell(T("IGUI_RNR_Why_notOpen"), true) end
    if BN.box then BN.box:close() end
    local o = V:new(600, fh(M) + fh(S) * 3 + 14 + 330, C.abilityName(abId))
    o.ab, o.accent, o.phase = abId, K.PROFS[K.ABILITY[abId].prof].rgb, "pick"
    BN.box = o:show()
    o:read(itemId)
    LOG("%s opened, %d thing(s)", abId, #o.list)
    return o
end
function V:onClose() if BN.box == self then BN.box = nil end end
-- what can be made or worked on now
function V:read(itemId)
    local p = C.me()
    local keep = itemId or (self.list and self.list[self.sel] and self.list[self.sel].id)
    self.list = {}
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

function V:body(x, y, w, h)
    self:step()
    if self.again and K.nowMs() > self.again then self.again = nil; self:read() end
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
function BN.uses(abId, item, t)
    for _, q in ipairs(N.CRAFT[abId]) do
        for _, w in ipairs(q.needs) do if N.fits(w.types, item, t) then return true end end
        if q.tool and N.fits(q.tool.types, item, t) then return true end
    end
    return false
end
function BN.items(context, p, item, t)
    for abId in pairs(N.CRAFT) do if K.has(p, abId) and BN.uses(abId, item, t) then BN.option(context, abId, nil, false) end end
    for abId, q in pairs(N.WORK) do
        if q.item and K.has(p, abId) and q.test(p, item) then BN.option(context, abId, tonumber(call(item, "getID")), false)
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
        if q.at and K.has(p, abId) then
            local ok, id = pcall(q.at, p, objects)
            if ok and id then BN.option(context, abId, id, true)
            elseif not ok then K.logOnce("at:" .. abId, "Bench", "%s could not look: %s", abId, tostring(id)) end
        end
    end
end

return BN
