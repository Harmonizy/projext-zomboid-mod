--[[
    HARMONIE - From Garden to Plate: the Cooking tab's dish page and the
    Recipes tab (GTP 1.11.0, owner 2026-11-29: "the cooking tab must be
    easy -- choose what to use and with which method, simple slots, the
    explanations on hover").

    Cooking tab, page "dish":
      left   the dishes at hand (vanilla evolved recipes: a pot with water, a
             pan, bread ...), as before;
      right  1. the dish (and its base when there are several),
             2. a recipe of ours for it, or "no recipe",
             3. one SLOT per ingredient of the recipe: what it takes, the
                method (minigame icon) and its state -- in the dish already /
                ready (a prepared food at hand: click to add it) / needs
                preparing (click: the Prepare tab starts that minigame) /
                nothing at hand. Every slot explains itself on hover;
             4. other ingredients the dish takes (they do not break a recipe);
             5. the dish score now, its level and the buffs it gives.
    Recipes tab: every recipe, what each slot takes and how, its extra buff
    and minutes at each level, and what is at hand for it.
    Adding still goes through vanilla's own
    ISInventoryPaneContextMenu.onAddItemInEvoRecipe (nothing is forced in).
    Lists follow the hub's Refresh rule: worked out once per scan
    (HARMONIE_Refresh "GTP"), never by time.
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookTab"
require "HARMONIEGardenToPlate/HARMONIE_CookRecipes"

local H = GTPGuide
local Win = GTPGuideWindow
local K = HARMONIE_GTP.Cook
local R = HARMONIE_GTP.Prep
local Q = HARMONIE_GTP.Recipes
local U = H.util
local T, shadowText, fit, inside, clickable, lineH, fh, tw, texture =
    U.T, U.shadowText, U.fit, U.inside, U.clickable, U.lineH, U.fh, U.tw, U.texture
local CU = H.cookUtil
local call, itemName, procName, procIcon, scoreCol, infoMark =
    CU.call, CU.itemName, CU.procName, CU.procIcon, CU.scoreCol, CU.infoMark
local log = function(fmt, ...) R.log(fmt, ...) end

local function hovered(self, r)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h
end
local function recipeName(r) return T("IGUI_GTPR_" .. tostring(r and r.id or r)) end
local function slotName(sl) return T("IGUI_GTPR_Slot_" .. tostring(sl.id)) end
local function selName(sel) return T("IGUI_GTPR_Sel_" .. tostring(sel)) end
local function famName(f) return T("IGUI_GTPR_Fam_" .. tostring(f)) end
local function optText(op)
    if op.proc == false then return T("IGUI_GTPR_OptNoPrep", selName(op.sel)) end
    return T("IGUI_GTPR_Opt", selName(op.sel), procName(op.proc))
end
-- "takes: ... or ..." for a slot (hover text)
local function slotHelp(sl)
    local lines = { T("IGUI_GTPR_SlotTakes", slotName(sl)) }
    for _, op in ipairs(sl.opts) do lines[#lines + 1] = "- " .. optText(op) end
    return table.concat(lines, "\n")
end
-- what a recipe gives, in words (hover / detail)
local function recipeSummary(r, lvl)
    local lines = { T("IGUI_GTPR_Gives", T("IGUI_GTPC_Buff_" .. r.buff)), K.buffEffectLine(r.buff) }
    lines[#lines + 1] = T("IGUI_GTPR_Minutes", K.minutesText(K.extraMinutes(r.id, 1)), K.minutesText(K.extraMinutes(r.id, 2)), K.minutesText(K.extraMinutes(r.id, 3)))
    if lvl then
        lines[#lines + 1] = T("IGUI_GTPR_MainMinutes", tostring(lvl), K.minutesText(K.mainMinutes(lvl, 1)), K.minutesText(K.mainMinutes(lvl, 2)), K.minutesText(K.mainMinutes(lvl, 3)))
    end
    return table.concat(lines, "\n")
end
H.recipeSummary = recipeSummary

-- ------------------------------------------------------------ what is at hand
-- the foods at hand that a recipe option could use, once per scan:
-- byOpt[recipe id][slot i] = { ready = {items}, raw = {items} }
-- ready = prepared with the option's method; raw = could still be prepared that way
function Win:recipeStock()
    local sc = self:cookScan()
    if self.recipeStockCache and self.recipeStockCache.gen == sc.gen and not self.prepDirty then return self.recipeStockCache end
    local out = { gen = sc.gen, byRec = {} }
    local entries = {}
    for _, it in ipairs(sc.items) do
        if R.isFood(it) and not R.dishOf(it) and not R.isRotten(it) then
            local e = Q.entryOf(it)
            if e then entries[#entries + 1] = { it = it, e = e, can = R.whyNot(it) == nil } end
        end
    end
    for _, r in ipairs(Q.LIST) do
        local slots = {}
        for i, sl in ipairs(r.slots) do
            local st = { ready = {}, raw = {} }
            for _, x in ipairs(entries) do
                for _, op in ipairs(sl.opts) do
                    if Q.optFits(op, x.e) then st.ready[#st.ready + 1] = x.it; break end
                    if op.proc and x.can and Q.selFits(op.sel, x.e) and R.allows(x.it, op.proc) then
                        st.raw[#st.raw + 1] = { it = x.it, proc = op.proc }
                        break
                    end
                end
            end
            slots[i] = st
        end
        out.byRec[r.id] = slots
    end
    self.recipeStockCache = out
    return out
end

-- the ingredients vanilla accepts for one dish base now (rows), once per scan
function Win:dishRows(e, opt, list)
    local key = tostring(list.gen) .. "|" .. tostring(e.key) .. "|" .. tostring(call(opt.base, "getID"))
    local c = self.dishRowsCache
    if c and c.key == key and not self.evoDirty then return c.rows end
    local rows = {}
    local okI, items = pcall(function() return opt.recipe:getItemsCanBeUse(self.player, opt.base, list.containers) end)
    local lvl = K.level(self.player)
    local d = R.dishOf(opt.base)
    local fam = K.familyOf(opt.recipe)
    if okI and items and items.size then
        local seenType = {}
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it and it ~= opt.base then
                local tkey = tostring(call(it, "getFullType")) .. "|" .. tostring(R.scoreOf(it)) .. "|" .. tostring((R.prepOf(it) or {}).p)
                if not seenType[tkey] then
                    seenType[tkey] = true
                    local needCooked = call(opt.recipe, "needToBeCooked", it) == false
                    local frozen = call(it, "isFrozen") == true and call(opt.recipe, "isAllowFrozenItem") ~= true
                    local isFoodItem = instanceof(it, "Food") and it.getHungerChange ~= nil
                    local use = isFoodItem and ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.getRealEvolvedItemUse
                        and select(2, pcall(ISInventoryPaneContextMenu.getRealEvolvedItemUse, it, opt.recipe, lvl))
                    use = type(use) == "number" and use or nil
                    rows[#rows + 1] = { it = it, ok = not needCooked and not frozen, needCooked = needCooked, frozen = frozen, use = use,
                        after = R.previewDish(d, opt.base, it, use, fam), score = R.scoreOf(it), counts = R.counts(it), e = Q.entryOf(it) }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.ok ~= b.ok then return a.ok end
        if a.score ~= b.score then return a.score > b.score end
        return itemName(a.it) < itemName(b.it)
    end)
    self.dishRowsCache = { key = key, rows = rows }
    return rows
end

-- add one ingredient through vanilla
function Win:dishAdd(e, opt, row, why)
    log("cooking: add %s (score %+.2f, dish would be %.2f) to %s%s", itemName(row.it), row.score or 0, row.after or 0, itemName(opt.base), why and (" -- " .. why) or "")
    local pn = call(self.player, "getPlayerNum") or 0
    local okC, err = pcall(ISInventoryPaneContextMenu.onAddItemInEvoRecipe, opt.recipe, opt.base, row.it, pn)
    if not okC then log("adding through vanilla FAILED: %s", tostring(err)) end
    if not e.started then self.evoFollow = e.name end
    self.evoDirty = true
    H.lookAgainAfter(self.player, "add to a dish")
end

-- open the Prepare tab on this food and start the method
function Win:prepFor(item, proc)
    self.tab = "prep"
    self.prepPage = "list"
    self.prepSelKey, self.prepSel, self.prepRedoSel = tostring(call(item, "getFullType")), nil, nil
    log("cooking: %s needs %s first -- Prepare tab", itemName(item), tostring(proc))
    local p = K.PROCS[proc] or {}
    local group = p.tools and p.tools[1]
    local toolItem, grade = nil, "best"
    if group then toolItem, grade = K.findTool(K.scan(self.player), group) end
    if group and not toolItem and grade ~= "bare" then
        log("cooking: no %s tool at hand for %s -- the Prepare tab shows what is missing", tostring(group), tostring(proc))
        return
    end
    if self.startPrep then self:startPrep(item, proc, toolItem, grade, group, nil) end
end

-- ------------------------------------------------------------ one slot box
-- state: "done" / "ready" / "raw" / "none"
function Win:drawSlot(r, sl, state, info)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local over = hovered(self, r)
    local col = ({ done = C.good, ready = C.accent, raw = C.warn, none = C.borderDim })[state] or C.borderDim
    self:drawRect(r.x, r.y, r.w, r.h, over and 0.95 or 0.75, C.card[1] + 0.03, C.card[2] + 0.05, C.card[3] + 0.03)
    self:drawRectBorder(r.x, r.y, r.w, r.h, 1, col[1], col[2], col[3])
    if state == "done" then self:drawRect(r.x + 1, r.y + 1, r.w - 2, 3, 0.9, C.good[1], C.good[2], C.good[3]) end
    -- the slot's name
    shadowText(self, fit(slotName(sl), r.w - 10, sf), r.x + 6, r.y + 5, C.text, 1, sf)
    -- the method: the minigame icons of its options (or the food's own picture when one is ready)
    local isz = math.min(36, r.h - lh * 3 - 14)
    local iy = r.y + lh + 9
    local shownTex = info and info.item and (call(info.item, "getTex") or call(info.item, "getTexture"))
    if shownTex and (state == "ready" or state == "raw") then
        self:drawTextureScaled(shownTex, r.x + 6, iy, isz, isz, 1, 1, 1, 1)
    end
    local px = r.x + r.w - 6
    local seen = {}
    for i = #sl.opts, 1, -1 do
        local op = sl.opts[i]
        if op.proc and not seen[op.proc] then
            seen[op.proc] = true
            local pic = procIcon(op.proc)
            if pic then px = px - isz; self:drawTextureScaled(pic, px, iy, isz, isz, 1, 1, 1, 1); px = px - 4 end
        end
    end
    -- the method in words, then the state
    local procs = {}
    local seenP = {}
    for _, op in ipairs(sl.opts) do
        local name = op.proc and procName(op.proc) or T("IGUI_GTPR_NoPrep")
        if not seenP[name] then seenP[name] = true; procs[#procs + 1] = name end
    end
    shadowText(self, fit(table.concat(procs, " / "), r.w - 10, sf), r.x + 6, iy + isz + 4, C.textDim, 1, sf)
    local line
    if state == "done" then line = T("IGUI_GTPR_State_done")
    elseif state == "ready" then line = T("IGUI_GTPR_State_ready", itemName(info.item))
    elseif state == "raw" then line = T("IGUI_GTPR_State_raw", procName(info.proc))
    else line = T("IGUI_GTPR_State_none") end
    shadowText(self, fit(line, r.w - 10, sf), r.x + 6, r.y + r.h - lh - 5, col, 1, sf)
    if over then
        -- each text gets exactly its own arguments (42.20.1 checks them)
        local stTip
        if state == "ready" then stTip = T("IGUI_GTPR_StateTip_ready", itemName(info.item))
        elseif state == "raw" then stTip = T("IGUI_GTPR_StateTip_raw", itemName(info.item), procName(info.proc))
        else stTip = T("IGUI_GTPR_StateTip_" .. state) end
        local tip = slotHelp(sl) .. "\n\n" .. stTip
        self.hoverTip = { text = tip, x = r.x, y = r.y + r.h + 2 }
        if info and info.item then self.cookHoverItem = nil end
    end
end

-- ------------------------------------------------------------ the dish page
function Win:renderCookDish(x, y, w, h)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local leftW = math.floor(w * 0.30)
    local list = self:evoList()
    local q = self:query()
    local shown = {}
    for _, e in ipairs(list.entries) do
        local hit = q == "" or e.name:lower():find(q, 1, true)
        if not hit then for _, o in ipairs(e.options) do if itemName(o.base):lower():find(q, 1, true) then hit = true break end end end
        if hit then shown[#shown + 1] = e end
    end
    local cx, cy, cw, ch = self:drawCard(x, y, leftW, h, T("IGUI_GTPR_Card_Dishes", tostring(#list.entries)))
    local used = self:placeSearch(cx, cy, cw - 4, true)
    cy, ch = cy + used + 6, ch - used - 6
    local rowH = math.max(40, lh * 2 + 10)
    local cur
    for _, e in ipairs(list.entries) do if e.key == self.evoSelKey then cur = e break end end
    if not cur and self.evoFollow then
        local best
        for _, e in ipairs(list.entries) do
            if e.started and e.name == self.evoFollow then
                local id = call(e.options[1].base, "getID") or 0
                if not best or id > (call(best.options[1].base, "getID") or 0) then best = e end
            end
        end
        if best then cur = best; self.evoSelKey = best.key; self.evoFollow = nil end
    end
    local boxTop, boxBottom = cy, cy + ch
    self:scrolled("evoList", cx, cy, cw, ch, function(yy)
        local start = yy
        for _, e in ipairs(shown) do
            local base = e.options[1].base
            local fam = K.familyOf(e.options[1].recipe)
            local n = fam and Q.BY_FAM[fam] and #Q.BY_FAM[fam] or 0
            local d = R.dishOf(base)
            local l2, c2 = (n > 0) and T("IGUI_GTPR_RowRecipes", tostring(n)) or T("IGUI_GTPR_RowNoRecipes"), C.textDim
            if d then
                l2 = T("IGUI_GTPP_RowDish", string.format("%.2f", tonumber(d.avg) or 0), tostring(tonumber(d.n) or 0))
                if d.rec then l2 = l2 .. "  " .. recipeName(d.rec) end
                c2 = scoreCol(d.avg)
            elseif #e.options > 1 then
                l2 = l2 .. "  " .. T("IGUI_GTPP_EvoBases", tostring(#e.options))
            end
            local r = self:cookItemRow(cx, yy, cw - 10, rowH, base, e.name, l2, c2, cur == e, "evoList")
            r.action = function(win) win.evoSelKey = e.key; win.evoOpt = 1; win.scroll.dishOther = 0; log("cooking: chose %s", e.name) end
            if r.y + r.h > boxTop and r.y < boxBottom then clickable(self, r) end
            yy = yy + rowH + 4
        end
        if #shown == 0 then yy = yy + self:paragraphs(T("IGUI_GTPP_NoEvo"), cx, yy, cw - 12, C.textDim, sf) end
        return yy - start
    end)
    self:renderDishDetail(x + leftW + 8, y, w - leftW - 8, h, cur, list)
end

function Win:renderDishDetail(x, y, w, h, e, list)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, e and e.name or T("IGUI_GTPR_Card_Pick"))
    if not e then
        self:paragraphs(T("IGUI_GTPR_Pick"), cx, cy, cw - 8, C.textDim, sf)
        return
    end
    local bottom = y + h - 6
    -- which base (pot, bucket, ...) when there are several
    local oi = math.max(1, math.min(#e.options, tonumber(self.evoOpt) or 1))
    if #e.options > 1 then
        local chips = {}
        for i, o in ipairs(e.options) do
            chips[#chips + 1] = { label = itemName(o.base), tip = T("IGUI_GTPR_BaseTip"), on = i == oi, action = function(win) win.evoOpt = i; log("cooking: base %s", itemName(o.base)) end }
        end
        cy = cy + self:cookChips(chips, cx, cy, cw - 8) + 4
    end
    local opt = e.options[oi]
    local fam = K.familyOf(opt.recipe)
    local d = R.dishOf(opt.base)
    local recipes = fam and Q.BY_FAM[fam] or {}
    local ing = d and Q.copy(d.ing) or {}
    if not d and R.counts(opt.base) then Q.addEntries(ing, opt.base) end
    -- the recipe chosen: the player's pick, else the one the dish follows,
    -- else the one it is closest to
    self.dishRecipe = self.dishRecipe or {}
    local pick = self.dishRecipe[e.key]
    local chosen
    if pick ~= "none" then
        chosen = pick and Q.BY_ID[pick] or (d and d.rec and Q.BY_ID[d.rec]) or nil
        if not chosen then
            local best, bestN = nil, -1
            for _, r in ipairs(recipes) do
                local n = Q.filled(r, ing)
                if n > bestN then best, bestN = r, n end
            end
            chosen = best
        end
    end
    -- 2. recipe chips
    local lvl = K.level(self.player)
    shadowText(self, T("IGUI_GTPR_Step2"), cx, cy + 3, C.accent, 1, sf)
    local stepW = tw(sf, T("IGUI_GTPR_Step2")) + 10
    local chips = {}
    for _, r in ipairs(recipes) do
        local n = Q.filled(r, ing)
        chips[#chips + 1] = { label = recipeName(r) .. string.format(" %d/%d", n, #r.slots), on = chosen == r,
            tip = recipeSummary(r, lvl), action = function(win) win.dishRecipe[e.key] = r.id; log("cooking: recipe %s for %s", r.id, e.name) end }
    end
    chips[#chips + 1] = { label = T("IGUI_GTPR_NoRecipe"), on = chosen == nil, tip = T("IGUI_GTPR_NoRecipeTip"),
        action = function(win) win.dishRecipe[e.key] = "none"; log("cooking: no recipe for %s", e.name) end }
    cy = cy + self:cookChips(chips, cx + stepW, cy, cw - 8 - stepW) + 6
    local rows = self:dishRows(e, opt, list)
    -- 3. the slots
    local usedRows = {}
    if chosen then
        shadowText(self, T("IGUI_GTPR_Step3"), cx, cy, C.accent, 1, sf)
        cy = cy + lh + 4
        local _, map = Q.filled(chosen, ing)
        local stock = self:recipeStock().byRec[chosen.id] or {}
        local n = #chosen.slots
        local gap = 8
        local perRow = math.max(1, math.min(n, math.floor((cw - 8 + gap) / (130 + gap))))
        local sw = math.floor((cw - 8 - gap * (perRow - 1)) / perRow)
        local sh = lh * 4 + 30
        for i, sl in ipairs(chosen.slots) do
            local col, rowI = (i - 1) % perRow, math.floor((i - 1) / perRow)
            local r = { x = cx + col * (sw + gap), y = cy + rowI * (sh + gap), w = sw, h = sh }
            local state, info = "none", nil
            if map[i] then
                state = "done"
            else
                -- a prepared food vanilla takes now
                for _, row in ipairs(rows) do
                    if row.ok and row.e and not usedRows[row] and Q.slotFits(sl, row.e) then state, info = "ready", { item = row.it, row = row }; break end
                end
                if state == "none" then
                    local st = stock[i]
                    local raw = st and st.raw[1]
                    if raw and K.allowed(opt.recipe, raw.it) ~= false then state, info = "raw", { item = raw.it, proc = raw.proc } end
                end
            end
            if info and info.row then usedRows[info.row] = true end
            self:drawSlot(r, sl, state, info)
            if state == "ready" then
                r.action = function(win) win:dishAdd(e, opt, info.row, "slot " .. sl.id .. " of " .. chosen.id) end
                clickable(self, r)
            elseif state == "raw" and not self.prepRun then
                r.action = function(win) win:prepFor(info.item, info.proc) end
                clickable(self, r)
            end
        end
        cy = cy + math.ceil(n / perRow) * (sh + gap) + 2
    end
    -- 5. the dish now (bottom line), drawn first so the list knows where to stop
    local foot = lh * 2 + 10
    local fy = bottom - foot
    self:drawRect(cx - 4, fy, cw + 8, foot, 0.5, C.accentDark[1], C.accentDark[2], C.accentDark[3])
    local avg = d and tonumber(d.avg) or nil
    local tier = avg and R.tierOf(avg) or 0
    local l1
    if avg then
        l1 = T("IGUI_GTPR_Now", string.format("%.2f", avg), tier > 0 and K.tierName(tier) or T("IGUI_GTPR_NoLevel"))
    else
        l1 = T("IGUI_GTPR_NowEmpty")
    end
    local l2
    if d and d.rec then l2 = T("IGUI_GTPR_NowRecipe", recipeName(d.rec))
    elseif chosen then l2 = T("IGUI_GTPR_NowRecipeLeft", recipeName(chosen), tostring(#chosen.slots - (Q.filled(chosen, ing))))
    else l2 = T("IGUI_GTPR_NowNoRecipe") end
    shadowText(self, fit(l1, cw - 30, sf), cx, fy + 4, avg and scoreCol(avg) or C.textDim, 1, sf)
    shadowText(self, fit(l2, cw - 30, sf), cx, fy + 4 + lh, C.textDim, 1, sf)
    do
        local tipLines = { T("IGUI_GTPR_NowTip", tostring(lvl)) }
        if tier > 0 then
            tipLines[#tipLines + 1] = T("IGUI_GTPP_TipMain", K.tierName(tier), K.minutesText(K.mainMinutes(math.max(lvl, tonumber(d and d.lvl) or 0), tier)))
            local rr = d and d.rec and Q.BY_ID[d.rec]
            if rr then tipLines[#tipLines + 1] = T("IGUI_GTPP_TipExtra", T("IGUI_GTPC_Buff_" .. rr.buff), K.minutesText(K.extraMinutes(rr.id, tier))) end
        end
        infoMark(self, cx + cw - 20, fy + 6, lh + 2, table.concat(tipLines, "\n"))
    end
    -- 4. other ingredients (and every slot food again, for a second portion)
    local lt = T("IGUI_GTPR_Step4")
    shadowText(self, lt, cx, cy, C.accent, 1, sf)
    if hovered(self, { x = cx, y = cy, w = tw(sf, lt), h = lh }) then self.hoverTip = { text = T("IGUI_GTPR_Step4Tip"), x = cx, y = cy + lh + 2 } end
    cy = cy + lh + 4
    local rowH = math.max(36, lh * 2 + 8)
    local boxTop, boxBottom = cy, fy - 6
    if boxBottom - boxTop < rowH then return end
    self:scrolled("dishOther", cx, cy, cw, boxBottom - cy, function(yy)
        local start = yy
        for _, row in ipairs(rows) do
            local it = row.it
            local l2b, c2b = CU.scoreLine(it)
            if call(it, "isSpice") == true then l2b = T("IGUI_GTPP_Spice"); c2b = C.textDim
            elseif not row.counts then l2b = T("IGUI_GTPP_Minor"); c2b = C.textDim end
            if row.needCooked then l2b = T("IGUI_GTPP_NeedCooked"); c2b = C.bad
            elseif row.frozen then l2b = T("IGUI_GTPP_Frozen"); c2b = C.bad
            elseif row.counts then l2b = l2b .. "  " .. T("IGUI_GTPP_After", string.format("%.2f", row.after)) end
            local bw = tw(sf, T("IGUI_GTPP_Add")) + 24
            self:cookItemRow(cx, yy, cw - 14 - bw, rowH, it, itemName(it), l2b, c2b, false, "dishOther")
            local bx, by = cx + cw - 10 - bw, yy + math.floor((rowH - (lh + 12)) / 2)
            if by + lh + 12 > boxTop and by < boxBottom then
                self:cookButton(bx, by, T("IGUI_GTPP_Add"), row.ok, function(win) win:dishAdd(e, opt, row, nil) end, bw, T("IGUI_GTPR_AddTip"))
            end
            yy = yy + rowH + 4
        end
        if #rows == 0 then yy = yy + self:paragraphs(T("IGUI_GTPP_EvoNothing"), cx, yy, cw - 12, C.textDim, sf) end
        return yy - start
    end)
end

-- ------------------------------------------------------------ the Recipes tab
function Win:renderRecipeBook(x, y, w, h)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local leftW = math.floor(w * 0.34)
    local stock = self:recipeStock()
    local q = self:query()
    local cx, cy, cw, ch = self:drawCard(x, y, leftW, h, T("IGUI_GTPR_Card_Book", tostring(#Q.LIST)))
    local used = self:placeSearch(cx, cy, cw - 4, true)
    cy, ch = cy + used + 6, ch - used - 6
    local rowH = math.max(40, lh * 2 + 10)
    local cur = Q.BY_ID[tostring(self.recipeSel)] or Q.LIST[1]
    local boxTop, boxBottom = cy, cy + ch
    -- ready slots per recipe (from what is at hand)
    local function readyCount(r)
        local n = 0
        for i in ipairs(r.slots) do
            local st = stock.byRec[r.id] and stock.byRec[r.id][i]
            if st and #st.ready > 0 then n = n + 1 end
        end
        return n
    end
    self:scrolled("recipeList", cx, cy, cw, ch, function(yy)
        local start = yy
        for _, r in ipairs(Q.LIST) do
            local name = recipeName(r)
            if q == "" or name:lower():find(q, 1, true) or famName(r.fams[1]):lower():find(q, 1, true) then
                local rr = { x = cx, y = yy, w = cw - 10, h = rowH }
                local sel = cur == r
                local over = hovered(self, rr) and inside(self.scrollBox and self.scrollBox.recipeList, self:getMouseX(), self:getMouseY())
                self:drawRect(rr.x, rr.y, rr.w, rr.h, sel and 0.95 or (over and 0.8 or 0.55), C.card[1] + 0.02, C.card[2] + 0.04, C.card[3] + 0.02)
                local bc = sel and C.accent or (over and C.border or C.borderDim)
                self:drawRectBorder(rr.x, rr.y, rr.w, rr.h, 0.8, bc[1], bc[2], bc[3])
                local icon = K.FAMILIES[r.fams[1]] and K.FAMILIES[r.fams[1]].icon
                local info = icon and H.item and H.item(icon)
                local tex = info and info.icon
                local isz = rowH - 8
                if tex then self:drawTextureScaled(tex, rr.x + 5, rr.y + 4, isz, isz, 1, 1, 1, 1) end
                local tx = rr.x + isz + 12
                shadowText(self, fit(name, rr.w - isz - 18, sf), tx, rr.y + 4, C.text, 1, sf)
                local rc = readyCount(r)
                local l2 = T("IGUI_GTPR_RowBook", famName(r.fams[1]), T("IGUI_GTPC_Buff_" .. r.buff), tostring(rc), tostring(#r.slots))
                shadowText(self, fit(l2, rr.w - isz - 18, sf), tx, rr.y + 4 + lh, rc == #r.slots and C.good or C.textDim, 1, sf)
                rr.action = function(win) win.recipeSel = r.id; log("recipes: chose %s", r.id) end
                if rr.y + rr.h > boxTop and rr.y < boxBottom then clickable(self, rr) end
                yy = yy + rowH + 4
            end
        end
        return yy - start
    end)
    -- detail
    local dx, dw = x + leftW + 8, w - leftW - 8
    local ax, ay, aw = self:drawCard(dx, y, dw, h, recipeName(cur))
    local lvl = K.level(self.player)
    local fams = {}
    for _, f in ipairs(cur.fams) do fams[#fams + 1] = famName(f) end
    ay = ay + self:paragraphs(T("IGUI_GTPR_DishKind", table.concat(fams, " / ")), ax, ay, aw - 8, C.text, sf) + 4
    ay = ay + self:paragraphs(recipeSummary(cur, lvl), ax, ay, aw - 8, C.good, sf) + 8
    shadowText(self, T("IGUI_GTPR_Slots"), ax, ay, C.accent, 1, sf)
    ay = ay + lh + 4
    local st = stock.byRec[cur.id] or {}
    for i, sl in ipairs(cur.slots) do
        local s = st[i] or { ready = {}, raw = {} }
        local state = #s.ready > 0 and "ready" or (#s.raw > 0 and "raw" or "none")
        local col = ({ ready = C.good, raw = C.warn, none = C.textDim })[state]
        local r = { x = ax, y = ay, w = aw - 8, h = lh * (#sl.opts + 2) + 8 }
        self:drawRect(r.x, r.y, r.w, r.h, 0.5, C.card[1] + 0.03, C.card[2] + 0.05, C.card[3] + 0.03)
        self:drawRectBorder(r.x, r.y, r.w, r.h, 0.8, col[1], col[2], col[3])
        shadowText(self, fit(slotName(sl), r.w - 12, sf), r.x + 6, r.y + 4, C.text, 1, sf)
        local oy = r.y + 4 + lh
        for _, op in ipairs(sl.opts) do
            local pic = op.proc and procIcon(op.proc)
            if pic then self:drawTextureScaled(pic, r.x + 8, oy, lh, lh, 1, 1, 1, 1) end
            shadowText(self, fit(optText(op), r.w - lh - 20, sf), r.x + lh + 14, oy, C.textDim, 1, sf)
            oy = oy + lh
        end
        local sline
        if state == "ready" then sline = T("IGUI_GTPR_HaveReady", itemName(s.ready[1]), tostring(#s.ready))
        elseif state == "raw" then sline = T("IGUI_GTPR_HaveRaw", itemName(s.raw[1].it), procName(s.raw[1].proc))
        else sline = T("IGUI_GTPR_HaveNone") end
        shadowText(self, fit(sline, r.w - 12, sf), r.x + 6, oy, col, 1, sf)
        if hovered(self, r) then self.hoverTip = { text = slotHelp(sl), x = r.x, y = r.y + r.h + 2 } end
        if state == "raw" and not self.prepRun then
            r.action = function(win) win:prepFor(s.raw[1].it, s.raw[1].proc) end
            clickable(self, r)
        end
        ay = ay + r.h + 6
        if ay > y + h - lh * 3 then break end
    end
    -- go and cook it
    local bl = T("IGUI_GTPR_GoCook")
    self:cookButton(ax, math.min(ay + 4, y + h - lh - 22), bl, true, function(win)
        win.tab = "cook"
        -- GTP 1.12.2: the recipe step by step (ingredients and tools first)
        if win.wizStart then
            win.cookPage = "wizard"
            win:wizStart(cur.id, "Recipes tab")
            return
        end
        win.cookPage = "dish"
        -- pick a dish of this kind at hand, with this recipe chosen
        for _, en in ipairs(win:evoList().entries) do
            local f = K.familyOf(en.options[1].recipe)
            for _, ff in ipairs(cur.fams) do
                if f == ff then
                    win.evoSelKey = en.key
                    win.dishRecipe = win.dishRecipe or {}
                    win.dishRecipe[en.key] = cur.id
                    log("recipes: go cook %s with %s", en.name, cur.id)
                    return
                end
            end
        end
        log("recipes: go cook %s -- no dish of that kind at hand", cur.id)
    end, nil, T("IGUI_GTPR_GoCookTip"))
end

log("Cooking dish page and Recipes tab loaded (%d recipes)", #Q.LIST)
