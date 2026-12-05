--============================================================================
-- HARMONIE - Life With Style -- the Index tab (1.5.0, admins and -debug only)
--
-- Owner, 2026-12-05: "ทำให้มีแท็บสารบัญของ admin ที่ดูได้ว่าชุดไหนไอดีอะไร
-- ชื่ออะไร ลองใส่ เสก และอื่นๆ สามารถ select หลายอัน selectall เพื่อให้ print
-- รายการเหล่านี้ในคอนโซล ... มีค้นหา มี filter".
--
-- One row for every fashion piece (base and add-ons), pet and gacha item:
--   tick | icon | id | name | slot (gacha: category) | colours | source | check
-- Filters: kind, source, slot, check (all / OK / problem / selected) and a
-- search box (id, name, slot, source, the item it was made from).
-- Click a row to tick it, Shift+click ticks the range from the last click.
-- Buttons:
--   Select shown / Clear   tick every row the filters show / untick all
--   Print                  every ticked row, tab separated, to the console
--                          (LWS.log "Index") AND Zomboid/Lua/HARMONIE_LWS_Index.txt;
--                          the last column is the Discord inbox target
--                          (piece Id#colour, pet Id, gacha Id)
--   Copy ids               the ticked ids on the clipboard, one per line
--   Try on                 the ticked clothes on yourself for 10 minutes
--                          (server AdminTry: one per slot, nothing goes in
--                          the wardrobe; dying or Take off tried ends it)
--   Give                   the ticked pieces / items to the owner picked on the
--                          Give tab (or yourself), in the colour shown
--   Colour n               the colour used by Try on / Give / Print (a piece
--                          with fewer colours uses its first one)
--   Check again            re-runs the check
-- The check (no server needed): the worn item scripts of a piece
-- (HARMONIE_LWS.<id>, _Over, _Pair, _Pair_Over), the item it was made from
-- (its source mod is on), its icon, its clothing model when the game can
-- say; a horse pet needs Horse Mod. A row that fails says why in its tip.
--============================================================================

require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Client"
require "HARMONIELifeWithStyle/LWS_GachaData"
require "HARMONIELifeWithStyle/LWS_Window"

local H = LWSWindow
local Win = LWSWindowPanel
local C = LWS.Client
local T = LWS.T
local function log(...) LWS.log("Index", ...) end

H.IDX_FILE = "HARMONIE_LWS_Index.txt"
H.IDX_BATCH = 200   -- the server's S.GRANT_MAX

-- ------------------------------------------------------------ the entries
local function sourceOf(c)
    local from = c.from or (c.pet and c.pet.mod) or "LifeWithStyle"
    return (tostring(from):gsub("^HARMONIE_", ""))
end

local function findItem(fullType)
    if not (getScriptManager and fullType) then return nil end
    local ok, it = pcall(function() return getScriptManager():FindItem(fullType) end)
    return ok and it or nil
end

-- the health check of one entry: ok, why (a short English reason, for the log)
local function check(e)
    local why = {}
    if e.kind == "gacha" then
        if not H.U.texture(e.icon) then why[#why + 1] = "no icon " .. tostring(e.icon) end
        return #why == 0, table.concat(why, "; ")
    end
    local c = LWS.PIECE[e.id]
    if not c then return false, "not in the catalog" end
    if c.pet then
        if not LWS.pieceAvailable(e.id) then why[#why + 1] = "needs Horse Mod" end
        if not H.U.pieceIcon(e.id, 0) then why[#why + 1] = "no icon" end
        return #why == 0, table.concat(why, "; ")
    end
    local types = { LWS.carrierType(e.id, false), LWS.carrierType(e.id, true) }
    if LWS.pairType(e.id, false) then
        types[#types + 1] = LWS.pairType(e.id, false)
        types[#types + 1] = LWS.pairType(e.id, true)
    elseif c.pair then
        why[#why + 1] = "pair piece, but slot " .. tostring(c.slot) .. " has no pair location"
    end
    local main
    for i, t in ipairs(types) do
        local it = findItem(t)
        if not it then why[#why + 1] = "no item script " .. t
        elseif i == 1 then main = it end
    end
    if not LWS.isOurPiece(e.id) then why[#why + 1] = "not in module " .. tostring(LWS.MODULE) end
    if c.src and not findItem(c.src) then why[#why + 1] = "source item " .. tostring(c.src) .. " missing (mod off?)" end
    if c.src2 and not findItem(c.src2) then why[#why + 1] = "source item " .. tostring(c.src2) .. " missing" end
    if not H.U.pieceIcon(e.id, 0) then why[#why + 1] = "no icon" end
    -- the clothing model: only when this game's item script can say
    if main and main.getClothingItemAsset then
        local ok, asset = pcall(function() return main:getClothingItemAsset() end)
        if ok and asset == nil then e.noModel = true; why[#why + 1] = "no clothing model (ClothingItem)" end
    end
    return #why == 0, table.concat(why, "; ")
end

function H.indexBuild()
    local list, sources, seen = {}, {}, {}
    for _, c in ipairs(LWS.CATALOG or {}) do
        local kind = c.pet and "pet" or "clothes"
        local e = { key = kind .. ":" .. c.id, kind = kind, id = c.id, name = LWS.pieceName(c.id), slot = c.slot,
                    group = LWS.slotName(c.slot), tex = LWS.texCount(c.id), from = sourceOf(c), src = c.src }
        list[#list + 1] = e
    end
    for _, gi in ipairs(LWS.GACHA_ITEMS or {}) do
        list[#list + 1] = { key = "gacha:" .. gi.id, kind = "gacha", id = gi.id, name = T("IGUI_LWSG_Name_" .. gi.id),
                            slot = "gacha_" .. tostring(gi.cat), group = T("IGUI_LWSG_Cat_" .. tostring(gi.cat)),
                            tex = 1, from = "LifeWithStyle", icon = gi.icon }
    end
    local clothes, noModel = 0, 0
    for i, e in ipairs(list) do
        e.n = i
        local ok, okCheck, why = pcall(check, e)
        if not ok then okCheck, why = false, "check FAILED: " .. tostring(okCheck) end
        e.ok, e.why = okCheck, why
        if e.kind == "clothes" then clothes = clothes + 1 end
        if e.noModel then noModel = noModel + 1 end
        if not seen[e.from] then seen[e.from] = true; sources[#sources + 1] = e.from end
    end
    -- every piece "without a model": this game loads them later, it can not say -- not a problem
    local trustModel = not (clothes > 0 and noModel == clothes)
    if not trustModel then log("clothing models: none loaded yet for any piece -- not checked") end
    local bad = 0
    for _, e in ipairs(list) do
        if e.noModel and not trustModel then
            local rest = {}
            for part in (tostring(e.why) .. "; "):gmatch("(.-); ") do
                if part ~= "" and part ~= "no clothing model (ClothingItem)" then rest[#rest + 1] = part end
            end
            e.ok, e.why = #rest == 0, table.concat(rest, "; ")
        end
        if not e.ok then
            bad = bad + 1
            log("PROBLEM %s %s: %s", e.kind, e.id, tostring(e.why))
        end
    end
    table.sort(sources)
    H.idx = { list = list, sources = sources, bad = bad }
    log("index built: %d entries (%d clothes and pets in the catalog, %d gacha items), %d with a problem, sources: %s",
        #list, #(LWS.CATALOG or {}), #(LWS.GACHA_ITEMS or {}), bad, table.concat(sources, ", "))
    return H.idx
end

-- ------------------------------------------------------------ helpers
local function selCount(self)
    local n = 0
    for _ in pairs(self.idxSel or {}) do n = n + 1 end
    return n
end

-- the ticked entries, in the index order
local function selected(self)
    local out = {}
    for _, e in ipairs(H.idx and H.idx.list or {}) do
        if self.idxSel and self.idxSel[e.key] then out[#out + 1] = e end
    end
    return out
end

-- the colour (0-based) a piece gets: the chosen one, or its first if it has fewer
local function texFor(self, e)
    local t = self.idxTex or 0
    if e.kind ~= "clothes" or t >= (e.tex or 1) then return 0 end
    return t
end

local function giveTarget(self)
    local key = self.adminOwner or LWS.ownerKey(self.player)
    local name = key
    for _, o in ipairs(C.admin and C.admin.owners or {}) do if o.key == key then name = o.name end end
    if key and key == LWS.ownerKey(self.player) then name = T("IGUI_LWS_Me") end
    return key, tostring(name or "-")
end

local function inboxTarget(self, e)
    if e.kind == "gacha" then return "gacha\t" .. e.id end
    if e.kind == "pet" then return "pet\t" .. e.id end
    local t = texFor(self, e)
    return "piece\t" .. e.id .. (t > 0 and ("#" .. (t + 1)) or "")
end

-- what the filters show
function Win:indexShown(q)
    local out = {}
    local kind, src, slot, st = self.idxKind or "all", self.idxSrc or "all", self.idxSlot or "all", self.idxState or "all"
    for _, e in ipairs(H.idx.list) do
        local okKind = kind == "all" or e.kind == kind
        local okSrc = src == "all" or e.from == src
        local okSlot = slot == "all" or e.slot == slot
        local okSt = st == "all" or (st == "ok" and e.ok) or (st == "bad" and not e.ok) or (st == "sel" and self.idxSel[e.key])
        if okKind and okSrc and okSlot and okSt and H.U.matches(q, e.id, e.name, e.group, e.from, e.src) then
            out[#out + 1] = e
        end
    end
    return out
end

-- the slot filter: every slot (and gacha category) the kind shown has
function Win:indexSlots()
    local list, seen = { { id = "all", label = T("IGUI_LWS_Idx_All") } }, {}
    for _, e in ipairs(H.idx.list) do
        if (self.idxKind or "all") == "all" or e.kind == self.idxKind then
            if not seen[e.slot] then seen[e.slot] = true; list[#list + 1] = { id = e.slot, label = e.group } end
        end
    end
    return list
end

-- ------------------------------------------------------------ drawing
local COLS = {
    { key = "IGUI_LWS_Idx_ColId", w = 0.22 },
    { key = "IGUI_LWS_Idx_ColName", w = 0.30 },
    { key = "IGUI_LWS_Idx_ColSlot", w = 0.15 },
    { key = "IGUI_LWS_Idx_ColTex", w = 0.07 },
    { key = "IGUI_LWS_Idx_ColFrom", w = 0.14 },
    { key = "IGUI_LWS_Idx_ColCheck", w = 0.12 },
}

function Win:renderIndex(x, y, w, h)
    local U = H.U
    local c = H.C
    local sf = H.small()
    local lh = U.lineH(sf)
    self.idxSel = self.idxSel or {}
    if not H.idx then H.indexBuild() end
    local idx = H.idx
    local bh = lh + 8

    -- the filters
    local fx, fy, fw, fh = self:drawCard(x, y, w, h, T("IGUI_LWS_Idx_Title", tostring(#idx.list), tostring(idx.bad)))
    local q = self:searchBox("index", fx + fw - math.min(260, math.floor(fw * 0.3)), fy, math.min(260, math.floor(fw * 0.3)), bh)
    local chipW = fw - math.min(260, math.floor(fw * 0.3)) - 8
    local yy = self:chips("idx:kind:", {
        { id = "all", label = T("IGUI_LWS_Idx_All") }, { id = "clothes", label = T("IGUI_LWS_Idx_Clothes") },
        { id = "pet", label = T("IGUI_LWS_Idx_Pets") }, { id = "gacha", label = T("IGUI_LWS_Idx_Gacha") },
    }, self.idxKind or "all", fx, fy, chipW, bh)
    yy = self:chips("idx:state:", {
        { id = "all", label = T("IGUI_LWS_Idx_All") }, { id = "ok", label = T("IGUI_LWS_Idx_OK") },
        { id = "bad", label = T("IGUI_LWS_Idx_Bad", tostring(idx.bad)) },
        { id = "sel", label = T("IGUI_LWS_Idx_Ticked", tostring(selCount(self))) },
    }, self.idxState or "all", fx, yy, fw, bh)
    local srcChips = { { id = "all", label = T("IGUI_LWS_Idx_AllSources") } }
    for _, s in ipairs(idx.sources) do srcChips[#srcChips + 1] = { id = s, label = s } end
    yy = self:chips("idx:src:", srcChips, self.idxSrc or "all", fx, yy, fw, bh)
    -- the slot: one button that steps through them (21 slots + categories do not fit as chips)
    local slots = self:indexSlots()
    local curSlot = slots[1]
    for _, s in ipairs(slots) do if s.id == (self.idxSlot or "all") then curSlot = s end end
    if curSlot == slots[1] then self.idxSlot = "all" end
    self:button("idx:slot:prev", "<", fx, yy, bh, bh, false, true)
    self:button("idx:slot:pick", T("IGUI_LWS_Idx_Slot", curSlot.label), fx + bh + 4, yy, 220, bh, self.idxSlot ~= "all", true)
    self:button("idx:slot:next", ">", fx + bh + 228, yy, bh, bh, false, true)
    yy = yy + bh + 6

    -- the actions
    local shown = self:indexShown(q)
    self.idxShownList = shown
    local nSel = selCount(self)
    local key, targetName = giveTarget(self)
    local maxTex = 1
    for _, e in ipairs(nSel > 0 and selected(self) or shown) do
        if e.kind == "clothes" and (e.tex or 1) > maxTex then maxTex = e.tex end
    end
    if (self.idxTex or 0) >= maxTex then self.idxTex = 0 end
    local tried = 0
    for _ in pairs(C.state and C.state.try or {}) do tried = tried + 1 end
    yy = self:chips("idx:act:", {
        { id = "all", label = T("IGUI_LWS_Idx_SelectShown", tostring(#shown)), enabled = #shown > 0 },
        { id = "none", label = T("IGUI_LWS_Idx_Clear"), enabled = nSel > 0 },
        { id = "print", label = T("IGUI_LWS_Idx_Print", tostring(nSel)), enabled = nSel > 0 },
        { id = "copy", label = T("IGUI_LWS_Idx_Copy"), enabled = nSel > 0 and Clipboard ~= nil and Clipboard.setClipboard ~= nil },
        { id = "tex", label = T("IGUI_LWS_Idx_Colour", tostring((self.idxTex or 0) + 1), tostring(maxTex)), enabled = maxTex > 1 },
        { id = "try", label = T("IGUI_LWS_Idx_Try"), enabled = nSel > 0 },
        { id = "untry", label = T("IGUI_LWS_Idx_Untry", tostring(tried)), enabled = tried > 0 },
        { id = "give", label = T("IGUI_LWS_Idx_Give", targetName), enabled = nSel > 0 and key ~= nil },
        { id = "check", label = T("IGUI_LWS_Idx_Recheck") },
    }, nil, fx, yy, fw, bh)

    -- what is being tried on
    if tried > 0 then
        local parts = {}
        for slot, t in pairs(C.state.try) do
            parts[#parts + 1] = LWS.slotName(slot) .. ": " .. LWS.pieceName(t.p) .. " (" .. math.ceil((tonumber(t.left) or 0) / 60) .. " min)"
        end
        table.sort(parts)
        U.text(self, U.fit(T("IGUI_LWS_Idx_Trying", table.concat(parts, ", ")), fw, sf), fx, yy, c.accent, 1, sf)
        yy = yy + lh + 4
    end

    -- the header of the list
    local listX, listW = fx, fw - 10
    local fixed = 26 + 28   -- tick, icon
    local colX, cx = {}, listX + fixed
    for i, col in ipairs(COLS) do
        colX[i] = cx
        cx = cx + math.floor((listW - fixed) * col.w)
    end
    self:drawRect(listX, yy, listW, lh + 6, 1, c.accentSoft[1], c.accentSoft[2], c.accentSoft[3])
    for i, col in ipairs(COLS) do
        local cw = (COLS[i + 1] and colX[i + 1] or listX + listW) - colX[i] - 6
        U.text(self, U.fit(T(col.key), cw, sf), colX[i], yy + 3, c.accent, 1, sf)
    end
    yy = yy + lh + 8

    -- the rows (only the ones in view are drawn)
    local rowH = math.max(lh + 8, 30)
    local boxH = fy + fh - yy
    if #shown == 0 then U.text(self, T("IGUI_LWS_Idx_None"), listX + 4, yy + 6, c.textDim, 1, sf) end
    local mx, my = self:getMouseX(), self:getMouseY()
    self.clip = { x = listX, y = yy, w = listW + 10, h = boxH }
    self:scrolled("index", listX, yy, listW + 10, boxH, function(top)
        local first = math.max(1, math.floor((yy - top) / rowH))
        local last = math.min(#shown, first + math.ceil(boxH / rowH) + 1)
        for i = first, last do
            local e = shown[i]
            local ry = top + (i - 1) * rowH
            local r = { x = listX, y = ry, w = listW, h = rowH - 2, idxKey = e.key, i = i }
            local on = self.idxSel[e.key]
            local over = U.inside(r, mx, my) and U.inside(self.clip, mx, my)
            local bg = on and c.accentSoft or (over and c.hover or (i % 2 == 0 and c.card or c.panel))
            self:drawRect(r.x, r.y, r.w, r.h, 1, bg[1], bg[2], bg[3])
            -- the tick box
            local bx, by = r.x + 6, r.y + math.floor((r.h - 14) / 2)
            self:drawRect(bx, by, 14, 14, 1, 1, 1, 1)
            self:drawRectBorder(bx, by, 14, 14, 1, c.border[1], c.border[2], c.border[3])
            if on then self:drawRect(bx + 3, by + 3, 8, 8, 1, c.accent[1], c.accent[2], c.accent[3]) end
            local icon = e.kind == "gacha" and U.texture(e.icon) or U.pieceIcon(e.id, texFor(self, e))
            if icon then self:drawTextureScaled(icon, r.x + 26, r.y + math.floor((r.h - 24) / 2), 24, 24, 1, 1, 1, 1) end
            local ty = r.y + math.floor((r.h - U.fh(sf)) / 2)
            local cells = { e.id, e.name, e.group, e.kind == "clothes" and tostring(e.tex) or "-", e.from,
                            e.ok and T("IGUI_LWS_Idx_OK") or T("IGUI_LWS_Idx_Problem") }
            for k, s in ipairs(cells) do
                local cw = (COLS[k + 1] and colX[k + 1] or listX + listW) - colX[k] - 6
                local col = (k == 6 and not e.ok) and c.bad or ((k == 1 or k == 5) and c.textDim or c.text)
                U.text(self, U.fit(s, cw, sf), colX[k], ty, col, 1, sf)
            end
            if over then
                local tip = e.id .. "\n" .. e.name .. "\n" .. e.group .. " - " .. e.from
                if e.src then tip = tip .. "\n" .. T("IGUI_LWS_Idx_MadeFrom", tostring(e.src)) end
                if not e.ok then tip = tip .. "\n" .. T("IGUI_LWS_Idx_Why", tostring(e.why)) end
                self.hoverTip = { text = tip, x = r.x + 40, y = r.y + r.h + 4 }
            end
            self.rows[#self.rows + 1] = r
        end
        return #shown * rowH
    end)
end

-- ------------------------------------------------------------ clicks
function Win:onIndexRow(r)
    local list = self.idxShownList or {}
    local shift = isShiftKeyDown and isShiftKeyDown()
    if shift and self.idxLast and list[self.idxLast] then
        local a, b = math.min(self.idxLast, r.i), math.max(self.idxLast, r.i)
        local on = not self.idxSel[r.idxKey]
        for i = a, b do self.idxSel[list[i].key] = on or nil end
        log("rows %d-%d %s", a, b, on and "ticked" or "unticked")
    else
        self.idxSel[r.idxKey] = (not self.idxSel[r.idxKey]) or nil
    end
    self.idxLast = r.i
end

function Win:indexPrint()
    local sel = selected(self)
    local lines = { "kind\tid\tname\tslot\tcolours\tfrom\tmade from\tcheck\tinbox kind\tinbox target" }
    for _, e in ipairs(sel) do
        lines[#lines + 1] = table.concat({ e.kind, e.id, e.name, e.slot, tostring(e.tex), e.from, tostring(e.src or "-"),
            e.ok and "OK" or ("PROBLEM: " .. tostring(e.why)), inboxTarget(self, e) }, "\t")
    end
    log("---- %d ticked entries (colour %d) ----", #sel, (self.idxTex or 0) + 1)
    for _, l in ipairs(lines) do log("%s", l) end
    log("---- end of the list ----")
    local where = "the console"
    if getFileWriter then
        local ok, err = pcall(function()
            local wr = getFileWriter(H.IDX_FILE, true, false)
            for _, l in ipairs(lines) do wr:write(l .. "\r\n") end
            wr:close()
        end)
        if ok then where = "the console and Zomboid/Lua/" .. H.IDX_FILE
        else log("writing %s FAILED: %s", H.IDX_FILE, tostring(err)) end
    end
    C.say(T("IGUI_LWS_Idx_Printed", tostring(#sel)))
    log("printed %d entries to %s", #sel, where)
end

function Win:indexGive()
    local key, name = giveTarget(self)
    if not key then return end
    local pieces, gacha = {}, 0
    for _, e in ipairs(selected(self)) do
        if e.kind == "gacha" then
            C.send("AdminGachaGrant", { owner = key, id = e.id, n = 1 })
            gacha = gacha + 1
        else
            pieces[#pieces + 1] = { p = e.id, tex = texFor(self, e) }
        end
    end
    local batches = 0
    for i = 1, #pieces, H.IDX_BATCH do
        local part = {}
        for k = i, math.min(#pieces, i + H.IDX_BATCH - 1) do part[#part + 1] = pieces[k] end
        C.send("AdminGrant", { owner = key, pieces = part })
        batches = batches + 1
    end
    log("give to %s (%s): %d pieces in %d message(s), %d gacha items, colour %d", tostring(name), tostring(key), #pieces, batches, gacha, (self.idxTex or 0) + 1)
end

function Win:indexTry()
    -- one piece per slot (the server keeps the last one anyway): the last ticked wins
    local bySlot, order, skipped = {}, {}, 0
    for _, e in ipairs(selected(self)) do
        if e.kind == "clothes" then
            if bySlot[e.slot] then
                log("try on: %s and %s are both %s -- %s wins", bySlot[e.slot].p, e.id, e.slot, e.id)
            else
                order[#order + 1] = e.slot
            end
            bySlot[e.slot] = { p = e.id, tex = texFor(self, e) }
        else
            skipped = skipped + 1
        end
    end
    local pieces = {}
    for _, slot in ipairs(order) do pieces[#pieces + 1] = bySlot[slot] end
    if #pieces == 0 then C.say(T("IGUI_LWS_Idx_NoClothes")); return end
    log("try on %d pieces (%d pets / gacha items skipped), colour %d", #pieces, skipped, (self.idxTex or 0) + 1)
    C.send("AdminTry", { pieces = pieces })
end

function Win:onIndexButton(id)
    local function reset() self.scroll.index = 0; self.idxLast = nil end
    if id:sub(1, 5) == "kind:" then self.idxKind = id:sub(6); self.idxSlot = "all"; reset()
    elseif id:sub(1, 6) == "state:" then self.idxState = id:sub(7); reset()
    elseif id:sub(1, 4) == "src:" then self.idxSrc = id:sub(5); reset()
    elseif id == "slot:prev" or id == "slot:next" or id == "slot:pick" then
        local slots = self:indexSlots()
        local cur = 1
        for i, s in ipairs(slots) do if s.id == (self.idxSlot or "all") then cur = i end end
        local step = id == "slot:prev" and -1 or 1
        self.idxSlot = slots[((cur - 1 + step) % #slots) + 1].id
        reset()
    elseif id == "act:all" then
        for _, e in ipairs(self.idxShownList or {}) do self.idxSel[e.key] = true end
        log("ticked the %d rows shown (%d ticked now)", #(self.idxShownList or {}), selCount(self))
    elseif id == "act:none" then
        self.idxSel = {}
        self.idxLast = nil
        log("all rows unticked")
    elseif id == "act:print" then self:indexPrint()
    elseif id == "act:copy" then
        local ids = {}
        for _, e in ipairs(selected(self)) do ids[#ids + 1] = e.id end
        local ok, err = pcall(function() Clipboard.setClipboard(table.concat(ids, "\n")) end)
        log("copy %d ids to the clipboard: %s", #ids, ok and "ok" or ("FAILED " .. tostring(err)))
        if ok then C.say(T("IGUI_LWS_Idx_Copied", tostring(#ids))) end
    elseif id == "act:tex" then
        self.idxTex = (self.idxTex or 0) + 1   -- wraps to 1 in render when past the most colours
        log("colour -> %d", self.idxTex + 1)
    elseif id == "act:try" then self:indexTry()
    elseif id == "act:untry" then log("take off tried pieces"); C.send("AdminTryClear", {})
    elseif id == "act:give" then self:indexGive()
    elseif id == "act:check" then H.indexBuild()
    end
end

log("Index tab ready (admins and -debug)")
