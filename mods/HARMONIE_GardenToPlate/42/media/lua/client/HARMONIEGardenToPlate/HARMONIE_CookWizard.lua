--[[
    HARMONIE - From Garden to Plate: cooking a recipe step by step
    (GTP 1.12.2, owner 2026-12-08: "start cooking; first put in the
    ingredients and the tools, Next = the first ingredient's method, Next =
    the second, until all are done; then which buff, what quality, what it
    gives, how long; the note last, before Finish. Cooking can be started any
    time, but it stops at the tools step when something is missing").

    The Cooking tab's first page ("wizard"). Steps (self.wiz.step):
      1        Recipe       pick one of our recipes; "Start cooking" always works
      2        Gather       what to cook it in (a dish base at hand of the
                            recipe's kind), one ingredient per slot (click a
                            slot to use another one at hand) and the tools /
                            heat their methods need. Next only when nothing
                            is missing -- the missing list says what to get.
      3..2+n   Slot i       prepare it (the slot's minigame, Win:startPrep),
                            then put it in (vanilla onAddItemInEvoRecipe via
                            Win:dishAdd); Next when it is in the dish
      3+n      Result       the dish: quality (score + level), recipe followed
                            or not, the main buff and the recipe's extra buff,
                            what they do and for how long (eat it to get them)
      4+n      Note         write a note for whoever eats it (optional), Finish
    Nothing new happens underneath: the same minigames, the same vanilla add,
    the same dish record and buffs as the Dishes page (which stays, for
    cooking without a recipe). Lists follow the Refresh rule (once per scan).
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookSlots"

local H = GTPGuide
local Win = GTPGuideWindow
local K = HARMONIE_GTP.Cook
local R = HARMONIE_GTP.Prep
local Q = HARMONIE_GTP.Recipes
local U = H.util
local T, shadowText, fit, inside, clickable, lineH, tw, texture =
    U.T, U.shadowText, U.fit, U.inside, U.clickable, U.lineH, U.tw, U.texture
local CU = H.cookUtil
local call, itemName, procName, procIcon, scoreCol, wordName, wordCol =
    CU.call, CU.itemName, CU.procName, CU.procIcon, CU.scoreCol, CU.wordName, CU.wordCol
local log = function(fmt, ...) R.log(fmt, ...) end

H.WIZ_ADD_WAIT_MS = 15000

local function recipeName(r) return T("IGUI_GTPR_" .. tostring(r and r.id or r)) end
local function slotName(sl) return T("IGUI_GTPR_Slot_" .. tostring(sl.id)) end
local function famName(f) return T("IGUI_GTPR_Fam_" .. tostring(f)) end
local function toolName(g) return T("IGUI_GTPC_Tool_" .. tostring(g)) end
local function hovered(self, r)
    local mx, my = self:getMouseX(), self:getMouseY()
    return mx >= r.x and mx < r.x + r.w and my >= r.y and my < r.y + r.h
end
local function visibleIn(r, box)
    return box == nil or (r.y + r.h > box.y and r.y < box.y + box.h)
end
local function nowMs() return CU.nowMs and CU.nowMs() or (getTimestampMs and getTimestampMs() or 0) end

-- ------------------------------------------------------------ state
function Win:wizState()
    self.wiz = self.wiz or { step = 1 }
    local w = self.wiz
    if w.rec and not Q.BY_ID[w.rec] then w.rec = nil end
    if not w.rec then w.step = 1 end
    w.pick = w.pick or {}
    return w
end
function Win:wizRecipe() return self.wiz and Q.BY_ID[tostring(self.wiz.rec)] or nil end

-- start (or restart) a recipe; step 2 = gather
function Win:wizStart(recId, why)
    self.wiz = { step = 2, rec = recId, pick = {} }
    log("cooking wizard: start %s (%s)", tostring(recId), tostring(why))
end

-- the steps of a recipe: { kind, i (slot), label }
function Win:wizSteps(r)
    local out = { { kind = "recipe", label = T("IGUI_GTPW_Step_recipe") }, { kind = "gather", label = T("IGUI_GTPW_Step_gather") } }
    for i, sl in ipairs(r and r.slots or {}) do out[#out + 1] = { kind = "slot", i = i, label = slotName(sl) } end
    out[#out + 1] = { kind = "result", label = T("IGUI_GTPW_Step_result") }
    out[#out + 1] = { kind = "note", label = T("IGUI_GTPW_Step_note") }
    return out
end

-- ------------------------------------------------------------ the dish base
-- the dish entries at hand of this recipe's kind (started ones first)
function Win:wizBases(r)
    local out = {}
    if not r then return out end
    local list = self:evoList()
    for _, e in ipairs(list.entries) do
        local fam = K.familyOf(e.options[1].recipe)
        for _, f in ipairs(r.fams) do
            if fam == f then out[#out + 1] = e break end
        end
    end
    return out
end

-- the base the wizard cooks in now -> entry, option (nil when none)
function Win:wizBase()
    local w = self.wiz
    local r = self:wizRecipe()
    if not w or not r then return nil end
    local bases = self:wizBases(r)
    -- after an add the dish item can change: the started dish of that name
    -- that holds the most of this recipe (then the newest)
    if w.follow then
        local best, bestN, bestId
        for _, e in ipairs(bases) do
            if e.started and e.name == w.follow then
                local d = R.dishOf(e.options[1].base)
                local n = d and (Q.filled(r, d.ing)) or 0
                local id = tonumber(call(e.options[1].base, "getID")) or 0
                if not best or n > bestN or (n == bestN and id > bestId) then best, bestN, bestId = e, n, id end
            end
        end
        if best then
            w.baseKey, w.oi = best.key, 1
            if not w.adding then w.follow = nil end
            return best, best.options[1]
        end
    end
    for _, e in ipairs(bases) do
        if e.key == w.baseKey then
            local oi = math.max(1, math.min(#e.options, tonumber(w.oi) or 1))
            return e, e.options[oi]
        end
    end
    -- none chosen yet (or gone): the first one
    local e = bases[1]
    if e then
        w.baseKey, w.oi = e.key, 1
        return e, e.options[1]
    end
    return nil
end

-- the ingredient list the dish holds now (a fresh base: none)
local function dishIng(opt)
    local d = opt and R.dishOf(opt.base)
    local ing = d and Q.copy(d.ing) or {}
    if not d and opt and R.counts(opt.base) then Q.addEntries(ing, opt.base) end
    return ing, d
end

-- ------------------------------------------------------------ gathering
-- what can fill slot i: ready ones (prepared the slot's way) first, then raw
-- ones that can still be prepared; never an item another slot uses
function Win:wizCandidates(r, i, opt, taken)
    local st = (self:recipeStock().byRec[r.id] or {})[i] or { ready = {}, raw = {} }
    local out = {}
    for _, it in ipairs(st.ready) do
        local id = call(it, "getID")
        if not taken[id] and (not opt or K.allowed(opt.recipe, it) ~= false) then
            out[#out + 1] = { it = it, id = id, ready = true, score = R.scoreOf(it) }
        end
    end
    table.sort(out, function(a, b) return (a.score or 0) > (b.score or 0) end)
    for _, x in ipairs(st.raw) do
        local id = call(x.it, "getID")
        if not taken[id] and (not opt or K.allowed(opt.recipe, x.it) ~= false) then
            out[#out + 1] = { it = x.it, id = id, ready = false, proc = x.proc }
        end
    end
    return out
end

-- the whole picture for the recipe now (once per scan + picks):
-- { e, opt, ing, d, map, slots = { [i] = { inDish, cands, pick, k, tool, grade, group, heatNeed } },
--   missing = { lines }, ok }
function Win:wizGather()
    local w = self.wiz
    local r = self:wizRecipe()
    if not r then return nil end
    local sc = self:cookScan()
    local e, opt = self:wizBase()
    local picks = {}
    for i = 1, #r.slots do picks[#picks + 1] = tostring(w.pick[i]) end
    local key = table.concat({ tostring(sc.gen), r.id, tostring(e and e.key), tostring(w.oi), table.concat(picks, ","),
        tostring(self.prepDirty), tostring(self.evoDirty) }, "|")
    if self.wizCache and self.wizCache.key == key then return self.wizCache.g end
    local ing, d = dishIng(opt)
    local _, map = Q.filled(r, ing)
    local g = { e = e, opt = opt, ing = ing, d = d, map = map, slots = {}, missing = {} }
    if not e then
        local need = K.baseNeed and K.baseNeed(r.fams[1]) or { types = {} }
        local names = {}
        for j, t in ipairs(need.types or {}) do
            if j > 4 then break end
            local info = H.item and H.item(t)
            names[#names + 1] = info and info.name or t
        end
        local what = #names > 0 and table.concat(names, ", ") or famName(r.fams[1])
        g.missing[#g.missing + 1] = need.water and T("IGUI_GTPW_NeedBaseWater", famName(r.fams[1]), what) or T("IGUI_GTPW_NeedBase", famName(r.fams[1]), what)
    end
    local scan = K.scan(self.player)
    local taken = {}
    local heatAsked = false
    for i, sl in ipairs(r.slots) do
        local s = { inDish = map[i] ~= nil, cands = {} }
        g.slots[i] = s
        if not s.inDish then
            s.cands = self:wizCandidates(r, i, opt, taken)
            local k = 1
            for j, c in ipairs(s.cands) do if tostring(c.id) == tostring(w.pick[i]) then k = j break end end
            s.k, s.pick = k, s.cands[k]
            if s.pick then
                taken[s.pick.id] = true
                w.pick[i] = s.pick.id
                if not s.pick.ready and s.pick.proc then
                    local p = K.PROCS[s.pick.proc] or {}
                    local group = p.tools and p.tools[1]
                    if group then
                        local toolItem, grade = K.findTool(scan, group)
                        s.tool, s.grade, s.group = toolItem, grade, group
                        if not toolItem and grade ~= "bare" then
                            g.missing[#g.missing + 1] = T("IGUI_GTPW_NeedTool", toolName(group), procName(s.pick.proc), slotName(sl))
                        end
                    end
                    if p.heat then
                        if not heatAsked then heatAsked = true; g.heat = K.findHeat(self.player) ~= nil end
                        s.heatNeed = true
                        if not g.heat then g.missing[#g.missing + 1] = T("IGUI_GTPW_NeedHeat", procName(s.pick.proc), slotName(sl)) end
                    end
                end
            else
                w.pick[i] = nil
                g.missing[#g.missing + 1] = T("IGUI_GTPW_NeedFood", slotName(sl))
            end
        end
    end
    g.ok = #g.missing == 0
    self.wizCache = { key = key, g = g }
    return g
end

-- ------------------------------------------------------------ actions
function Win:wizPrepare(i, s)
    local r = self:wizRecipe()
    if not r or not s or not s.pick or s.pick.ready or self.prepRun then return end
    log("cooking wizard: %s step %d (%s) -- prepare %s with %s, tool %s", r.id, i, r.slots[i].id, itemName(s.pick.it), tostring(s.pick.proc),
        s.tool and K.typeOf(s.tool) or tostring(s.grade))
    self:startPrep(s.pick.it, s.pick.proc, s.tool, s.grade or "best", s.group, nil)
end

function Win:wizPutIn(i, s, g)
    local r = self:wizRecipe()
    if not r or not s or not s.pick or not g.e then return end
    local row = { it = s.pick.it, score = R.scoreOf(s.pick.it), after = 0 }
    self.wiz.adding = { i = i, at = nowMs() }
    self.wiz.follow = g.e.name
    self:dishAdd(g.e, g.opt, row, "wizard " .. r.id .. " slot " .. r.slots[i].id)
end

-- ------------------------------------------------------------ drawing helpers
function Win:wizStepBar(steps, cur, x, y, w)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local n = #steps
    local gap = 4
    local pw = math.floor((w - gap * (n - 1)) / n)
    for j, st in ipairs(steps) do
        local r = { x = x + (j - 1) * (pw + gap), y = y, w = pw, h = lh + 8 }
        local col = j < cur and C.good or (j == cur and C.accent or C.borderDim)
        self:drawRect(r.x, r.y, r.w, r.h, j == cur and 0.95 or 0.6, C.accentDark[1], C.accentDark[2], C.accentDark[3])
        self:drawRectBorder(r.x, r.y, r.w, r.h, 1, col[1], col[2], col[3])
        local label = tostring(j) .. ". " .. st.label
        shadowText(self, fit(label, r.w - 8, sf), r.x + 4, r.y + 4, j <= cur and C.text or C.textDim, 1, sf)
        if hovered(self, r) then self.hoverTip = { text = label, x = r.x, y = r.y + r.h + 2 } end
    end
    return lh + 14
end

-- the footer: the reason on the left, Back / main button on the right
function Win:wizFooter(x, y, w, back, main)
    local C = H.C
    local sf = H.small()
    local bx = x + w
    if main then
        local bw = tw(sf, main.label) + 36
        bx = bx - bw
        self:cookButton(bx, y, main.label, main.enabled ~= false, main.action, bw, main.tip)
        bx = bx - 8
    end
    if back then
        local bl = T("IGUI_GTPW_Back")
        local bw = tw(sf, bl) + 30
        bx = bx - bw
        self:cookButton(bx, y, bl, true, back, bw)
        bx = bx - 8
    end
    if main and main.why then shadowText(self, fit(main.why, bx - x - 6, sf), x, y + 6, main.whyCol or C.warn, 1, sf) end
end

-- ------------------------------------------------------------ the page
function Win:renderCookWizard(x, y, w, h)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local wz = self:wizState()
    local r = self:wizRecipe()
    local steps = self:wizSteps(r)
    wz.step = math.max(1, math.min(#steps, tonumber(wz.step) or 1))
    local st = steps[wz.step]
    y = y + self:wizStepBar(steps, wz.step, x, y, w)
    h = h - (lh + 14)
    local footH = lh + 16
    local bodyH = h - footH - 6
    local fy = y + bodyH + 6
    if st.kind == "recipe" then return self:wizRecipePage(x, y, w, bodyH, fy) end
    local g = self:wizGather()
    if st.kind == "gather" then return self:wizGatherPage(x, y, w, bodyH, fy, r, g) end
    if st.kind == "slot" then return self:wizSlotPage(x, y, w, bodyH, fy, r, g, st.i) end
    if st.kind == "result" then return self:wizResultPage(x, y, w, bodyH, fy, r, g) end
    return self:wizNotePage(x, y, w, bodyH, fy, r, g)
end

-- step 1: the recipe
function Win:wizRecipePage(x, y, w, h, fy)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local wz = self.wiz
    local leftW = math.floor(w * 0.36)
    local cur = self:wizRecipe() or Q.BY_ID[tostring(wz.sel)] or Q.LIST[1]
    wz.sel = cur and cur.id
    local stock = self:recipeStock()
    local q = self:query()
    local cx, cy, cw, ch = self:drawCard(x, y, leftW, h, T("IGUI_GTPW_Card_Recipes", tostring(#Q.LIST)))
    local used = self:placeSearch(cx, cy, cw - 4, true)
    cy, ch = cy + used + 6, ch - used - 6
    local rowH = math.max(40, lh * 2 + 10)
    local box = { x = cx, y = cy, w = cw, h = ch }
    -- 1.13.0 (owner: "cooking is far too hard to use"): recipes whose every
    -- slot has something at hand come first, then by how many slots do
    local sorted = {}
    for k, rr in ipairs(Q.LIST) do
        local have = 0
        for i in ipairs(rr.slots) do
            local s = stock.byRec[rr.id] and stock.byRec[rr.id][i]
            if s and (#s.ready > 0 or #s.raw > 0) then have = have + 1 end
        end
        sorted[#sorted + 1] = { r = rr, k = k, full = have == #rr.slots and 1 or 0, share = have / math.max(1, #rr.slots) }
    end
    table.sort(sorted, function(a, b)
        if a.full ~= b.full then return a.full > b.full end
        if a.share ~= b.share then return a.share > b.share end
        return a.k < b.k
    end)
    self:scrolled("wizRecipes", cx, cy, cw, ch, function(yy)
        local start = yy
        for _, sr in ipairs(sorted) do
            local rr = sr.r
            local name = recipeName(rr)
            if q == "" or name:lower():find(q, 1, true) or famName(rr.fams[1]):lower():find(q, 1, true) then
                local ready = 0
                for i in ipairs(rr.slots) do
                    local s = stock.byRec[rr.id] and stock.byRec[rr.id][i]
                    if s and (#s.ready > 0 or #s.raw > 0) then ready = ready + 1 end
                end
                local row = { x = cx, y = yy, w = cw - 10, h = rowH }
                local sel = cur == rr
                local over = hovered(self, row) and inside(box, self:getMouseX(), self:getMouseY())
                self:drawRect(row.x, row.y, row.w, row.h, sel and 0.95 or (over and 0.8 or 0.55), C.card[1] + 0.02, C.card[2] + 0.04, C.card[3] + 0.02)
                local bc = sel and C.accent or (over and C.border or C.borderDim)
                self:drawRectBorder(row.x, row.y, row.w, row.h, 0.8, bc[1], bc[2], bc[3])
                local icon = K.FAMILIES[rr.fams[1]] and K.FAMILIES[rr.fams[1]].icon
                local info = icon and H.item and H.item(icon)
                local isz = rowH - 8
                if info and info.icon then self:drawTextureScaled(info.icon, row.x + 5, row.y + 4, isz, isz, 1, 1, 1, 1) end
                local tx = row.x + isz + 12
                shadowText(self, fit(name, row.w - isz - 18, sf), tx, row.y + 4, C.text, 1, sf)
                local l2 = T("IGUI_GTPW_RowRecipe", T("IGUI_GTPC_Buff_" .. rr.buff), tostring(ready), tostring(#rr.slots))
                shadowText(self, fit(l2, row.w - isz - 18, sf), tx, row.y + 4 + lh, ready == #rr.slots and C.good or C.textDim, 1, sf)
                row.action = function(win) win.wiz.sel = rr.id; win.wiz.rec = nil; log("cooking wizard: looking at %s", rr.id) end
                if visibleIn(row, box) then clickable(self, row) end
                yy = yy + rowH + 4
            end
        end
        return yy - start
    end)
    -- the recipe: what it gives, what it takes
    local dx, dw = x + leftW + 8, w - leftW - 8
    local ax, ay, aw, ah = self:drawCard(dx, y, dw, h, recipeName(cur))
    local lvl = K.level(self.player)
    local abox = { x = ax, y = ay, w = aw, h = ah }
    self:scrolled("wizRecipeInfo", ax, ay, aw, ah, function(yy)
        local start = yy
        yy = yy + self:paragraphs(T("IGUI_GTPR_DishKind", famName(cur.fams[1])), ax, yy, aw - 12, C.text, sf) + 4
        yy = yy + self:paragraphs(H.recipeSummary(cur, lvl), ax, yy, aw - 12, C.good, sf) + 8
        shadowText(self, T("IGUI_GTPW_Takes"), ax, yy, C.accent, 1, sf)
        yy = yy + lh + 2
        for _, sl in ipairs(cur.slots) do
            local procs, seen = {}, {}
            for _, op in ipairs(sl.opts) do
                local n = op.proc and procName(op.proc) or T("IGUI_GTPR_NoPrep")
                if not seen[n] then seen[n] = true; procs[#procs + 1] = n end
            end
            shadowText(self, fit("- " .. slotName(sl) .. "  (" .. table.concat(procs, " / ") .. ")", aw - 12, sf), ax, yy, C.textDim, 1, sf)
            yy = yy + lh
        end
        yy = yy + 6
        yy = yy + self:paragraphs(T("IGUI_GTPW_StartHint"), ax, yy, aw - 12, C.textDim, sf)
        return yy - start
    end)
    self:wizFooter(x, fy, w, nil, { label = T("IGUI_GTPW_Start"), enabled = cur ~= nil, tip = T("IGUI_GTPW_StartTip"),
        action = function(win) win:wizStart(cur.id, "Start button") end })
end

-- step 2: what to cook it in, the ingredients, the tools
function Win:wizGatherPage(x, y, w, h, fy, r, g)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local wz = self.wiz
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, T("IGUI_GTPW_Card_Gather", recipeName(r)))
    local box = { x = cx, y = cy, w = cw, h = ch }
    self:scrolled("wizGather", cx, cy, cw, ch, function(yy)
        local start = yy
        -- what to cook it in
        shadowText(self, T("IGUI_GTPW_CookIn"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 4
        local bases = self:wizBases(r)
        if #bases == 0 then
            shadowText(self, fit(g.missing[1] or "", cw - 12, sf), cx, yy, C.bad, 1, sf)
            yy = yy + lh + 4
        else
            local chips = {}
            for _, e in ipairs(bases) do
                for oi, o in ipairs(e.options) do
                    local on = g.e == e and g.opt == o
                    local label = itemName(o.base)
                    if e.started then label = label .. " (" .. T("IGUI_GTPW_Started") .. ")" end
                    chips[#chips + 1] = { label = label, on = on, tip = T("IGUI_GTPW_BaseTip"), action = function(win)
                        win.wiz.baseKey, win.wiz.oi, win.wiz.follow = e.key, oi, nil
                        log("cooking wizard: cook in %s", itemName(o.base))
                    end }
                end
            end
            -- chips handle their own clicks; only when visible
            if yy + lh + 6 > box.y and yy < box.y + box.h then
                yy = yy + self:cookChips(chips, cx, yy, cw - 12) + 4
            else
                yy = yy + lh + 10
            end
        end
        -- the ingredients
        yy = yy + 4
        shadowText(self, T("IGUI_GTPW_Ingredients"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 4
        local n = #r.slots
        local gap = 8
        local perRow = math.max(1, math.min(n, math.floor((cw - 8 + gap) / (140 + gap))))
        local sw = math.floor((cw - 12 - gap * (perRow - 1)) / perRow)
        local sh = lh * 4 + 30
        for i, sl in ipairs(r.slots) do
            local s = g.slots[i] or {}
            local col, rowI = (i - 1) % perRow, math.floor((i - 1) / perRow)
            local rr = { x = cx + col * (sw + gap), y = yy + rowI * (sh + gap), w = sw, h = sh }
            local state, info = "none", nil
            if s.inDish then state = "done"
            elseif s.pick and s.pick.ready then state, info = "ready", { item = s.pick.it }
            elseif s.pick then state, info = "raw", { item = s.pick.it, proc = s.pick.proc } end
            self:drawSlot(rr, sl, state, info)
            if hovered(self, rr) and #s.cands > 1 and self.hoverTip then
                self.hoverTip.text = self.hoverTip.text .. "\n\n" .. T("IGUI_GTPW_ClickChange", tostring(s.k or 1), tostring(#s.cands))
            end
            if #s.cands > 1 and visibleIn(rr, box) then
                rr.action = function(win)
                    local nx = s.cands[(s.k or 1) % #s.cands + 1]
                    win.wiz.pick[i] = nx and nx.id or nil
                    win.wizCache = nil
                    log("cooking wizard: slot %s uses %s", sl.id, nx and itemName(nx.it) or "?")
                end
                clickable(self, rr)
            end
        end
        yy = yy + math.ceil(n / perRow) * (sh + gap) + 2
        -- the tools (and heat) the methods need
        shadowText(self, T("IGUI_GTPW_Tools"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 4
        local any = false
        for i, sl in ipairs(r.slots) do
            local s = g.slots[i] or {}
            if s.pick and not s.pick.ready and s.pick.proc then
                any = true
                local line, col
                if s.group and s.tool then
                    line, col = T("IGUI_GTPW_ToolHave", procName(s.pick.proc), T("IGUI_GTPP_Tool_" .. tostring(s.grade), itemName(s.tool))), C.good
                elseif s.group and s.grade == "bare" then
                    line, col = T("IGUI_GTPW_ToolBare", procName(s.pick.proc), toolName(s.group)), C.warn
                elseif s.group then
                    line, col = T("IGUI_GTPW_ToolMissing", procName(s.pick.proc), toolName(s.group)), C.bad
                else
                    line, col = T("IGUI_GTPW_ToolNone", procName(s.pick.proc)), C.textDim
                end
                local pic = procIcon(s.pick.proc)
                if pic then self:drawTextureScaled(pic, cx, yy, lh, lh, 1, 1, 1, 1) end
                shadowText(self, fit(slotName(sl) .. ": " .. line, cw - lh - 16, sf), cx + lh + 6, yy, col, 1, sf)
                yy = yy + lh + 2
                if s.heatNeed then
                    shadowText(self, fit(g.heat and T("IGUI_GTPW_HeatHave") or T("IGUI_GTPW_HeatMissing"), cw - lh - 16, sf), cx + lh + 6, yy, g.heat and C.good or C.bad, 1, sf)
                    yy = yy + lh + 2
                end
            end
        end
        if not any then shadowText(self, T("IGUI_GTPW_ToolsNone"), cx, yy, C.textDim, 1, sf); yy = yy + lh + 2 end
        -- what is missing, all of it
        if not g.ok then
            yy = yy + 6
            shadowText(self, T("IGUI_GTPW_Missing"), cx, yy, C.bad, 1, sf)
            yy = yy + lh + 2
            for _, m in ipairs(g.missing) do
                yy = yy + self:paragraphs("- " .. m, cx, yy, cw - 12, C.bad, sf)
            end
        end
        return yy - start
    end)
    self:wizFooter(x, fy, w, function(win) win.wiz.step = 1 end, {
        label = T("IGUI_GTPW_Next"), enabled = g.ok,
        why = (not g.ok) and T("IGUI_GTPW_WhyMissing", tostring(#g.missing)) or T("IGUI_GTPW_AllHere"),
        whyCol = g.ok and C.good or C.bad,
        action = function(win) win.wiz.step = 3; log("cooking wizard: %s -- everything at hand, preparing", r.id) end })
end

-- one ingredient: prepare it, put it in
function Win:wizSlotPage(x, y, w, h, fy, r, g, i)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local wz = self.wiz
    local sl = r.slots[i]
    local s = g.slots[i] or { cands = {} }
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, T("IGUI_GTPW_Card_Slot", tostring(i), tostring(#r.slots), slotName(sl)))
    -- an add that never landed (the action was dropped): free the button again
    if wz.adding and (s.inDish or nowMs() - (wz.adding.at or 0) > H.WIZ_ADD_WAIT_MS) then
        if not s.inDish then log("cooking wizard: putting %s in did not show up in the dish -- try again", slotName(sl)) end
        wz.adding = nil
    end
    local it = s.pick and s.pick.it
    local isz = math.min(96, ch - lh * 6)
    if it then
        local tex = call(it, "getTex") or call(it, "getTexture")
        if tex then self:drawTextureScaled(tex, cx, cy, isz, isz, 1, 1, 1, 1) end
    end
    local tx = cx + isz + 14
    local ty = cy
    local state, main
    if s.inDish then
        state = "done"
        ty = ty + self:paragraphs(T("IGUI_GTPW_SlotInDish", slotName(sl)), tx, ty, cw - (tx - cx) - 8, C.good, sf)
        main = { label = T("IGUI_GTPW_Next"), enabled = true, action = function(win) win.wiz.step = win.wiz.step + 1 end }
        -- 1.13.0: the one-press chain goes on to the next step by itself
        if wz.auto == i then
            wz.auto = nil
            wz.step = wz.step + 1
            log("cooking wizard: %s slot %d in the dish -- next step by itself", r.id, i)
        end
    elseif not it then
        state = "none"
        ty = ty + self:paragraphs(T("IGUI_GTPW_SlotNothing", slotName(sl)), tx, ty, cw - (tx - cx) - 8, C.bad, sf)
        main = { label = T("IGUI_GTPW_Next"), enabled = false, why = T("IGUI_GTPW_WhyNothing") }
    elseif s.pick.ready then
        state = "ready"
        local pr = R.prepOf(it)
        shadowText(self, fit(itemName(it), cw - (tx - cx) - 8, sf), tx, ty, C.text, 1, sf)
        ty = ty + lh + 2
        if pr and pr.w then
            shadowText(self, fit(T("IGUI_GTPW_Prepared", procName(pr.p), wordName(pr.w)), cw - (tx - cx) - 8, sf), tx, ty, wordCol(pr.w), 1, sf)
            ty = ty + lh + 2
        end
        ty = ty + self:paragraphs(T("IGUI_GTPW_PutHint", itemName(g.opt and g.opt.base or it)), tx, ty, cw - (tx - cx) - 8, C.textDim, sf)
        if wz.adding then
            main = { label = T("IGUI_GTPW_Adding"), enabled = false, why = T("IGUI_GTPW_WhyAdding"), whyCol = C.accent }
        elseif wz.auto == i and g.e then
            -- 1.13.0: prepared through "Prepare and put in" -> put in at once
            log("cooking wizard: %s slot %d prepared -- putting it in by itself", r.id, i)
            self:wizPutIn(i, s, g)
            main = { label = T("IGUI_GTPW_Adding"), enabled = false, why = T("IGUI_GTPW_WhyAdding"), whyCol = C.accent }
        else
            main = { label = T("IGUI_GTPW_PutIn"), enabled = g.e ~= nil, why = (not g.e) and T("IGUI_GTPW_WhyNoBase") or nil,
                tip = T("IGUI_GTPW_PutInTip"), action = function(win) win:wizPutIn(i, s, g) end }
        end
    else
        state = "raw"
        local p = K.PROCS[s.pick.proc] or {}
        shadowText(self, fit(itemName(it), cw - (tx - cx) - 8, sf), tx, ty, C.text, 1, sf)
        ty = ty + lh + 2
        local pic = procIcon(s.pick.proc)
        if pic then self:drawTextureScaled(pic, tx, ty, lh * 2, lh * 2, 1, 1, 1, 1) end
        shadowText(self, fit(T("IGUI_GTPW_Method", procName(s.pick.proc)), cw - (tx - cx) - lh * 2 - 16, sf), tx + lh * 2 + 8, ty, C.accent, 1, sf)
        local toolLine
        if s.group and s.tool then toolLine = T("IGUI_GTPP_Tool_" .. tostring(s.grade), itemName(s.tool))
        elseif s.group and s.grade == "bare" then toolLine = T("IGUI_GTPP_Tool_bare")
        elseif s.group then toolLine = T("IGUI_GTPW_ToolMissing", procName(s.pick.proc), toolName(s.group)) end
        if toolLine then shadowText(self, fit(toolLine, cw - (tx - cx) - lh * 2 - 16, sf), tx + lh * 2 + 8, ty + lh, C.textDim, 1, sf) end
        ty = ty + lh * 2 + 6
        ty = ty + self:paragraphs(T("IGUI_GTPW_PrepHint"), tx, ty, cw - (tx - cx) - 8, C.textDim, sf)
        local last = self.prepLast
        if last and last.why and last.name == itemName(it) then
            ty = ty + self:paragraphs(T("IGUI_GTPW_PrepStopped"), tx, ty, cw - (tx - cx) - 8, C.warn, sf)
            -- the minigame stopped: the one-press chain stops too
            if wz.auto == i and not self.prepRun then wz.auto = nil end
        end
        local blocked = (s.group and not s.tool and s.grade ~= "bare") or (s.heatNeed and not g.heat)
        if self.prepRun then
            main = { label = T("IGUI_GTPW_Preparing"), enabled = false, why = T("IGUI_GTPW_WhyPreparing"), whyCol = C.accent }
        else
            -- 1.13.0: one press = the minigame, then put in, then the next step
            main = { label = T("IGUI_GTPW_PrepareAll", procName(s.pick.proc)), enabled = not blocked,
                why = blocked and T("IGUI_GTPW_WhyTool") or nil, tip = T("IGUI_GTPW_PrepareAllTip"),
                action = function(win) win.wiz.auto = i; win:wizPrepare(i, s) end }
            -- or put it in as it is (no minigame: scores as Poor, 0)
            if g.e and not wz.adding then
                local lab = T("IGUI_GTPW_SkipPrep")
                local bw = tw(sf, lab) + 30
                self:cookButton(tx, ty + 4, lab, true, function(win)
                    log("cooking wizard: %s slot %d -- put in without preparing", r.id, i)
                    win.wiz.auto = i
                    win:wizPutIn(i, s, g)
                end, bw, T("IGUI_GTPW_SkipPrepTip"))
                ty = ty + lineH(sf) + 18
            end
        end
        if p.heat and not g.heat then main.why = T("IGUI_GTPW_HeatMissing") end
    end
    -- the other slots, small, under it
    local sy = math.max(ty, cy + isz) + 10
    shadowText(self, T("IGUI_GTPW_Progress"), cx, sy, C.accent, 1, sf)
    sy = sy + lh + 2
    for j, sj in ipairs(r.slots) do
        local o = g.slots[j] or {}
        local done = o.inDish
        local line = tostring(j) .. ". " .. slotName(sj) .. "  " .. (done and T("IGUI_GTPW_SlotDone") or (j == i and T("IGUI_GTPW_SlotNow") or T("IGUI_GTPW_SlotLater")))
        if sy + lh > cy + ch then break end
        shadowText(self, fit(line, cw - 8, sf), cx, sy, done and C.good or (j == i and C.text or C.textDim), 1, sf)
        sy = sy + lh
    end
    self:wizFooter(x, fy, w, function(win) win.wiz.step = math.max(1, win.wiz.step - 1); win.wiz.adding = nil; win.wiz.auto = nil end, main)
end

-- the result: quality, buffs, how long
function Win:wizResultPage(x, y, w, h, fy, r, g)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, T("IGUI_GTPW_Card_Result", g.e and g.e.name or recipeName(r)))
    local d = g.d
    local lvl = K.level(self.player)
    self:scrolled("wizResult", cx, cy, cw, ch, function(yy)
        local start = yy
        if not d then
            yy = yy + self:paragraphs(T("IGUI_GTPW_ResultEmpty"), cx, yy, cw - 12, C.bad, sf)
            return yy - start
        end
        local avg = tonumber(d.avg) or 0
        local tier = K.dishTier and K.dishTier(d, g.opt and g.opt.base) or R.tierOf(avg)
        if type(tier) ~= "number" then tier = R.tierOf(avg) end
        local follows = d.rec == r.id
        -- quality
        shadowText(self, T("IGUI_GTPW_Quality"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 2
        local q = tier > 0 and T("IGUI_GTPW_QualityLine", K.tierName(tier), string.format("%.2f", avg)) or T("IGUI_GTPW_QualityNone", string.format("%.2f", avg))
        yy = yy + self:paragraphs(q, cx, yy, cw - 12, tier > 0 and scoreCol(avg) or C.bad, sf)
        yy = yy + self:paragraphs(follows and T("IGUI_GTPW_Follows", recipeName(r), string.format("%+.0f", Q.bonus())) or T("IGUI_GTPW_NotFollows", recipeName(r)),
            cx, yy, cw - 12, follows and C.good or C.warn, sf) + 6
        -- the buffs
        shadowText(self, T("IGUI_GTPW_Buffs"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 2
        if tier <= 0 then
            yy = yy + self:paragraphs(T("IGUI_GTPW_NoBuff"), cx, yy, cw - 12, C.bad, sf)
        else
            local mainMin = K.mainMinutes(math.max(lvl, tonumber(d.lvl) or 0), tier)
            yy = yy + self:paragraphs(T("IGUI_GTPW_MainBuff", K.tierName(tier), K.minutesText(mainMin)), cx, yy, cw - 12, C.good, sf)
            if follows then
                local kind = r.buff
                yy = yy + self:paragraphs(T("IGUI_GTPW_ExtraBuff", T("IGUI_GTPC_Buff_" .. kind), K.tierName(tier), K.minutesText(K.extraMinutes(r.id, tier))), cx, yy, cw - 12, C.good, sf)
                yy = yy + self:paragraphs(K.buffEffectLine(kind), cx, yy, cw - 12, C.text, sf)
            else
                yy = yy + self:paragraphs(T("IGUI_GTPW_NoExtra"), cx, yy, cw - 12, C.textDim, sf)
            end
        end
        yy = yy + 6
        yy = yy + self:paragraphs(T("IGUI_GTPW_EatHint"), cx, yy, cw - 12, C.textDim, sf)
        return yy - start
    end)
    self:wizFooter(x, fy, w, function(win) win.wiz.step = math.max(1, win.wiz.step - 1) end, {
        label = T("IGUI_GTPW_Next"), enabled = true, action = function(win) win.wiz.step = win.wiz.step + 1 end })
end

-- the note, then Finish
function Win:wizNotePage(x, y, w, h, fy, r, g)
    local C = H.C
    local sf = H.small()
    local lh = lineH(sf)
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, T("IGUI_GTPW_Card_Note"))
    local N = HARMONIE_GTP.CookNotes
    local NU = HARMONIE_GTP.CookNoteUI
    local item = g.opt and g.opt.base
    local note = item and N and N.noteOf and N.noteOf(item)
    local yy = cy
    yy = yy + self:paragraphs(T("IGUI_GTPW_NoteHint"), cx, yy, cw - 12, C.textDim, sf) + 6
    if note then
        shadowText(self, T("IGUI_GTPW_NoteNow"), cx, yy, C.accent, 1, sf)
        yy = yy + lh + 2
        yy = yy + self:paragraphs(tostring(note.t), cx, yy, cw - 12, C.text, sf) + 6
    end
    local can = item and g.d and N and N.canWrite and N.canWrite(self.player, item)
    if can and NU and NU.openWrite then
        self:cookButton(cx, yy, note and T("IGUI_GTPW_NoteEdit") or T("IGUI_GTPW_NoteWrite"), true, function(win)
            log("cooking wizard: write a note on %s", itemName(item))
            NU.openWrite(win.player, item)
        end)
    else
        self:paragraphs(g.d and T("IGUI_GTPW_NoteCannot") or T("IGUI_GTPW_ResultEmpty"), cx, yy, cw - 12, C.textDim, sf)
    end
    self:wizFooter(x, fy, w, function(win) win.wiz.step = math.max(1, win.wiz.step - 1) end, {
        label = T("IGUI_GTPW_Finish"), enabled = true, tip = T("IGUI_GTPW_FinishTip"), action = function(win)
            log("cooking wizard: %s finished (%s)", r.id, g.d and string.format("score %.2f, recipe %s", tonumber(g.d.avg) or 0, tostring(g.d.rec)) or "empty")
            win.wiz = { step = 1, sel = r.id }
            win.wizCache = nil
        end })
end

log("Cooking wizard loaded (recipe step by step)")
