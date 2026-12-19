--[[
    HARMONIE - Car for Crash 2.0: the blue window's Craft and Install tabs.

    Owner 2026-12-02: "fit the blue tab to the new data -- proportions,
    filter, search, scroll bar, tooltips, buttons, clean and easy; everyone
    may use the craft page; the install page only near a car as before, and
    a choice when there are several cars".

    Craft (anywhere): chips for the group and the tier, a search box, the
    kit list on the left (ready = green tick), the chosen kit on the right:
    what it does, which looks it puts on a car, the jobs (skill level, tools,
    torch uses), materials, ores (The Way To Attack on), a "clean finish"
    tick (adds the coating job; else the Rusted look comes out) and Craft ->
    the minigames (HCFCGame) -> HCFC_CraftAction (the server takes and gives).
    Install (cars within HCFC.LIST_RADIUS): a chip per car (nearest first),
    the car's upgrade slots on the left (installed tier / condition), the
    chosen slot on the right: Remove, and one Install button per kit you
    carry that fits (walk to the part, HCFC_TuneAction).
    Lists are read on open / car change / Refresh / after our actions (the
    Refresh rule); drawn buttons live in self.cfcHits (cleared each frame).
]]--

require "HARMONIESVU3PartWear/HARMONIE_SVU3_Window"
require "HARMONIECFC/HCFC_Install"
require "HARMONIECFC/HCFC_Minigame"
require "TimedActions/HCFC_Actions"

local H = HSVU
local D = HCFC
local Win = HSVUWindow
local U = H.UI
local T, shadowText, fit, wrap, tw, lineH, inside, texture = U.T, U.shadowText, U.fit, U.wrap, U.tw, U.lineH, U.inside, U.texture
local log, logOnce = U.log, U.logOnce

local itemNames, itemTex = {}, {}
local function itemName(fullType)
    if itemNames[fullType] then return itemNames[fullType] end
    local n = tostring(fullType):match("([^%.]+)$") or tostring(fullType)
    pcall(function()
        local it = getScriptManager():FindItem(fullType)
        if it then n = it:getDisplayName() end
    end)
    itemNames[fullType] = n
    return n
end
local function itemTexture(fullType)
    if itemTex[fullType] ~= nil then return itemTex[fullType] or nil end
    local tex = false
    pcall(function()
        local it = getScriptManager():FindItem(fullType)
        local icon = it and it:getIcon()
        if icon then tex = getTexture("Item_" .. icon) or getTexture("media/textures/Item_" .. icon .. ".png") or false end
    end)
    itemTex[fullType] = tex
    return tex or nil
end
local function readable(s) return (tostring(s or ""):gsub("^ATA2", ""):gsub("(%l)(%u)", "%1 %2")) end
local function roman(t) return D.ROMAN[t] or tostring(t or "?") end

H.CRAFT_GROUPS = { "all", "armor", "bullbar", "engine", "chain", "rack", "rackLight", "decor" }

-- ------------------------------------------------------------ data
function Win:refreshCFC()
    local p = self.player
    -- craft rows: every recipe, ready or not (filters / search at draw time)
    self.craftList = {}
    for _, r in ipairs(D.RECIPES) do
        local _, ok = D.craftRows(p, r, self.coat and r.rustable)
        self.craftList[#self.craftList + 1] = { r = r, ok = ok, name = itemName(D.fullType(r.id)) }
    end
    if self.craftSel and not D.RECIPE[self.craftSel] then self.craftSel = nil end
    -- install: cars near the player
    self.cars = D.nearbyVehicles(p, D.LIST_RADIUS)
    local still = false
    for _, c in ipairs(self.cars) do if c.vehicle == self.installCar then still = true end end
    if not still then self.installCar = self.cars[1] and self.cars[1].vehicle or nil end
    self.slots = self:slotRows(self.installCar)
    -- "This car" tab: what is installed on the window's car
    self.installedRows = {}
    for _, s in ipairs(self:slotRows(self.vehicle)) do
        if s.model then
            self.installedRows[#self.installedRows + 1] = { name = s.name .. " - " .. readable(s.model) .. " (" .. roman(s.tier) .. ")",
                condition = s.cond, icon = s.icon }
        end
    end
end

function Win:slotRows(vehicle)
    local out = {}
    local car = vehicle and D.carTable(vehicle)
    if not car then return out end
    for partId, models in pairs(car.parts) do
        local g = D.groupOfPart(partId)
        if g and vehicle:getPartById(partId) then
            local model, tier, cond = D.installedOn(vehicle, partId)
            -- 2.0.4: a rack fitted before the new capacities gets them (server)
            if model and (g == "rack" or g == "rackLight") and D.requestRackFix then pcall(D.requestRackFix, self.player, vehicle, partId) end
            local icon
            for _, info in pairs(models) do if type(info) == "table" and info.icon then icon = info.icon; break end end
            out[#out + 1] = { part = partId, group = g, name = H.modelName(nil, partId), model = model, tier = tier, cond = cond,
                icon = model and models[model] and models[model].icon or icon,
                choices = D.installChoices(self.player, vehicle, partId) }
        end
    end
    local order = {}
    for i, g in ipairs(D.GROUPS) do order[g] = i end
    table.sort(out, function(a, b)
        if a.group ~= b.group then return (order[a.group] or 99) < (order[b.group] or 99) end
        return a.name < b.name
    end)
    return out
end

-- ------------------------------------------------------------ small widgets
function Win:hit(r) self.cfcHits[#self.cfcHits + 1] = r; return r end

function Win:chip(x, y, label, active, onClick, tip)
    local C, sf = H.C, H.small()
    local b = { x = x, y = y, w = tw(sf, label) + 20, h = lineH(sf) + 6, fn = onClick }
    local over = inside(b, self:getMouseX(), self:getMouseY())
    local bg = active and C.accentDark or { 0.03, 0.06, 0.14 }
    self:drawRect(b.x, b.y, b.w, b.h, active and 0.95 or (over and 0.9 or 0.75), bg[1], bg[2], bg[3])
    local bd = active and C.accent or C.borderDim
    self:drawRectBorder(b.x, b.y, b.w, b.h, active and 1 or 0.6, bd[1], bd[2], bd[3])
    shadowText(self, label, b.x + 10, b.y + 3, active and C.text or C.textDim, 1, sf)
    if over and tip then self.hoverTip = { text = tip, x = b.x, y = b.y + b.h + 4 } end
    self:hit(b)
    return b.w
end

function Win:button(x, y, w, label, enabled, onClick, tip, col)
    local C, sf = H.C, H.small()
    local b = { x = x, y = y, w = w, h = lineH(sf) + 10, fn = enabled and onClick or nil, deny = not enabled }
    local over = inside(b, self:getMouseX(), self:getMouseY())
    col = col or C.good
    self:drawRect(b.x, b.y, b.w, b.h, enabled and (over and 0.95 or 0.8) or 0.35, 0.04, 0.09, 0.2)
    self:drawRectBorder(b.x, b.y, b.w, b.h, enabled and 1 or 0.4, col[1], col[2], col[3])
    local lbl = fit(label, w - 12, sf)
    shadowText(self, lbl, b.x + math.floor((w - tw(sf, lbl)) / 2), b.y + 5, enabled and C.text or C.textDim, enabled and 1 or 0.6, sf)
    if over and tip then self.hoverTip = { text = tip, x = b.x, y = b.y + b.h + 4 } end
    self:hit(b)
    return b
end

-- the search box (the window's only child widget, shown on the Craft tab)
function Win:searchBox(x, y, w, h)
    if not self.cfcSearch then
        local e = ISTextEntryBox:new("", x, y, w, h)
        e:initialise()
        e:instantiate()
        e.backgroundColor = { r = 0.02, g = 0.04, b = 0.1, a = 0.95 }
        e.borderColor = { r = 0.32, g = 0.5, b = 0.88, a = 0.9 }
        self:addChild(e)
        self.cfcSearch = e
        log("craft search box made")
    end
    local e = self.cfcSearch
    e:setX(x); e:setY(y); e:setWidth(w); e:setHeight(h)
    e:setVisible(true)
    local ok, txt = pcall(function() return e:getInternalText() end)
    if not ok then ok, txt = pcall(function() return e:getText() end) end
    self.searchText = ok and tostring(txt or "") or ""
    if self.searchText == "" then
        shadowText(self, T("IGUI_HCFC_Search"), x + 6, y + 3, H.C.textDim, 0.7, H.small())
    end
end

local baseRender = Win.render
function Win:render()
    self.cfcHits = {}
    if self.cfcSearch then self.cfcSearch:setVisible(false) end
    baseRender(self)
end

-- ------------------------------------------------------------ craft tab
-- 2.1.2 (owner 2026-12-08: "คำอธิบายที่เข้าใจง่ายของค่าที่แต่งรถ อ่านแล้วรู้เลย"):
-- what a kit does in plain words -- armour as the hits it takes (100
-- condition / wear per hit, with the server's multiplier), engine in hp,
-- racks in capacity -- and a paragraph in the kit's detail.
local function wearMult()
    local t = SandboxVars and SandboxVars.HARMONIE_SVU3PartWear
    local m = t and tonumber(t.ProtectionDamageMultiplier) or 1
    return (m and m > 0) and m or 1
end
local function wearOf(r) return (D.WEAR[r.tier] or 1) * wearMult() end
-- saves until it reaches 0 (the 15th save of a tier I part takes it to 0) -- the guide says the same
local function hitsOf(r) return math.max(1, math.ceil(100 / math.max(0.01, wearOf(r)) - 1e-9)) end
local function num(v)
    if math.abs(v - math.floor(v + 0.5)) < 0.01 then return tostring(math.floor(v + 0.5)) end
    return string.format("%.1f", v)
end
local function statLine(r)
    if r.group == "armor" or r.group == "bullbar" or r.group == "chain" then return T("IGUI_HCFC_Stat_wear", tostring(hitsOf(r))) end
    if r.group == "engine" then return T("IGUI_HCFC_Stat_power", tostring(D.hp(D.POWER[r.tier])), tostring(D.hp(D.SNORKEL_POWER))) end
    if r.group == "rack" or r.group == "rackLight" then return T("IGUI_HCFC_Stat_capacity", tostring(D.CAPACITY[r.tier])) end
    return T("IGUI_HCFC_Stat_decor")
end
local function plainText(r)
    local g = r.group
    if g == "armor" or g == "bullbar" or g == "chain" then
        local s = T("IGUI_HCFC_Plain_" .. g, num(wearOf(r)), tostring(hitsOf(r)))
        if wearMult() ~= 1 then s = s .. " " .. T("IGUI_HCFC_Plain_Mult", num(wearMult())) end
        return s
    end
    if g == "engine" then return T("IGUI_HCFC_Plain_engine", tostring(D.hp(D.POWER[r.tier])), tostring(D.hp(D.SNORKEL_POWER))) end
    if g == "rack" or g == "rackLight" then return T("IGUI_HCFC_Plain_" .. g, tostring(D.CAPACITY[r.tier])) end
    return T("IGUI_HCFC_Plain_decor")
end
H.cfcPlainText, H.cfcStatLine = plainText, statLine

-- the looks a kit puts on a car
local function looksOf(r, rusted)
    local map = ({ armor = D.ARMOR, bullbar = D.BULLBAR, engine = D.ENGINE })[r.group]
    if not map then
        if r.group == "decor" then return T("IGUI_HCFC_Looks_decor") end
        return T("IGUI_HCFC_Looks_one")
    end
    local out = {}
    for m, t in pairs(map) do
        if t == r.tier and D.isRusted(m) == (rusted == true) and not m:find("Paper", 1, true) then out[#out + 1] = readable(m) end
    end
    table.sort(out)
    return table.concat(out, ", ")
end

function Win:passesCraft(row)
    local r = row.r
    if self.craftGroup ~= "all" and r.group ~= self.craftGroup then return false end
    if (self.craftTier or 0) > 0 and r.tier ~= self.craftTier then return false end
    local q = tostring(self.searchText or ""):lower()
    if q ~= "" and not row.name:lower():find(q, 1, true) then return false end
    return true
end

function Win:renderCraft(x, y, w, h)
    local C, sf = H.C, H.small()
    local lh = lineH(sf)
    -- filter row: groups, tiers, search
    local cx = x
    for _, g in ipairs(H.CRAFT_GROUPS) do
        cx = cx + self:chip(cx, y, T("IGUI_HCFC_Group_" .. g), self.craftGroup == g, function()
            self.craftGroup = g; self.scroll.craftList = 0; log("craft filter group: %s", g)
        end, T("IGUI_HCFC_GroupTip_" .. g)) + 4
    end
    local y2 = y + lh + 12
    cx = x
    for t = 0, D.TIERS do
        cx = cx + self:chip(cx, y2, t == 0 and T("IGUI_HCFC_TierAll") or ("Tier " .. roman(t)), (self.craftTier or 0) == t, function()
            self.craftTier = t; self.scroll.craftList = 0; log("craft filter tier: %d", t)
        end) + 4
    end
    local sw = math.min(240, math.floor(w * 0.3))
    self:searchBox(x + w - sw, y2, sw, lh + 6)
    local top = y2 + lh + 14
    local listW = math.floor(w * 0.42)
    local bh = y + h - top
    -- list
    local lx, ly, lw = self:drawCard(x, top, listW, bh, T("IGUI_HCFC_Card_Kits"))
    local rows = {}
    for _, row in ipairs(self.craftList or {}) do if self:passesCraft(row) then rows[#rows + 1] = row end end
    local box = { x = lx, y = ly, w = lw, h = top + bh - 6 - ly }
    self:scrolled("craftList", lx, ly, lw, box.h, function(yy)
        local start = yy
        local rowH = lh * 2 + 8
        if #rows == 0 then shadowText(self, T("IGUI_HCFC_NoKits"), lx, yy, C.textDim, 1, sf); return lh end
        for _, row in ipairs(rows) do
            local r = row.r
            local b = { x = lx, y = yy, w = lw - 10, h = rowH - 2, clip = box }
            local sel = self.craftSel == r.id
            local over = inside(b, self:getMouseX(), self:getMouseY()) and inside(box, self:getMouseX(), self:getMouseY())
            self:drawRect(b.x, b.y, b.w, b.h, sel and 0.9 or (over and 0.7 or 0.45), sel and C.accentDark[1] or 0.03, sel and C.accentDark[2] or 0.06, sel and C.accentDark[3] or 0.15)
            if sel then self:drawRect(b.x, b.y, 3, b.h, 1, C.accent[1], C.accent[2], C.accent[3]) end
            local tex = itemTexture(D.fullType(r.id))
            if tex then self:drawTextureScaled(tex, b.x + 6, b.y + 4, rowH - 10, rowH - 10, 1, 1, 1, 1) end
            local tx = b.x + rowH + 2
            shadowText(self, fit(row.name, b.w - (tx - b.x) - 60, sf), tx, b.y + 3, C.text, 1, sf)
            shadowText(self, fit(T("IGUI_HCFC_Group_" .. r.group) .. "  -  " .. statLine(r), b.w - (tx - b.x) - 10, sf), tx, b.y + 3 + lh, C.textDim, 1, sf)
            local badge = "Tier " .. roman(r.tier)
            shadowText(self, badge, b.x + b.w - tw(sf, badge) - 8, b.y + 3, C.accent, 1, sf)
            local mark = row.ok and T("IGUI_HCFC_Ready") or T("IGUI_HCFC_NotReady")
            shadowText(self, mark, b.x + b.w - tw(sf, mark) - 8, b.y + 3 + lh, row.ok and C.good or C.bad, 1, sf)
            b.fn = function() self.craftSel = r.id; log("craft picked %s", r.id) end
            self:hit(b)
            yy = yy + rowH
        end
        return yy - start
    end)
    -- detail
    local dx = x + listW + 8
    self:renderCraftDetail(dx, top, x + w - dx, bh)
end

function Win:renderCraftDetail(x, y, w, h)
    local C, sf, mf = H.C, H.small(), H.medium()
    local lh = lineH(sf)
    local r = self.craftSel and D.RECIPE[self.craftSel]
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, r and itemName(D.fullType(r.id)) or T("IGUI_HCFC_Card_Detail"))
    if not r then
        for i, l in ipairs(wrap(T("IGUI_HCFC_PickKit"), cw, sf)) do shadowText(self, l, cx, cy + (i - 1) * lh, C.textDim, 1, sf) end
        return
    end
    local coat = self.coat and r.rustable
    local rows, ok = D.craftRows(self.player, r, coat)
    local btnH = lh + 10
    local box = { x = cx, y = cy, w = cw, h = ch - btnH - 10 }
    self:scrolled("craftDetail", cx, cy, cw, box.h, function(yy)
        local start = yy
        local iw = cw - 12
        shadowText(self, "Tier " .. roman(r.tier) .. "  -  " .. T("IGUI_HCFC_Group_" .. r.group), cx, yy, C.accent, 1, mf)
        yy = yy + lineH(mf) + 2
        shadowText(self, statLine(r), cx, yy, C.good, 1, sf); yy = yy + lh
        -- 2.1.2: what it does, in plain words
        yy = yy + 2
        shadowText(self, T("IGUI_HCFC_Plain_Title"), cx, yy, C.accent, 1, sf); yy = yy + lh
        for _, l in ipairs(wrap(plainText(r), iw, sf)) do shadowText(self, l, cx, yy, C.text, 1, sf); yy = yy + lh end
        -- 2.3.0 mastery: what the main job skill above 5 gives this craft
        if D.mastery then
            local mLvl, skill, have = D.mastery(self.player, r)
            if skill then
                local sname = (PerkFactory and Perks and Perks[skill] and PerkFactory.getPerk and PerkFactory.getPerk(Perks[skill])) and PerkFactory.getPerk(Perks[skill]):getName() or skill
                local pc = function(v) return tostring(math.floor(v * 100 + 0.5)) end
                local mt = mLvl > 0 and T("IGUI_HCFC_MasteryOn", tostring(sname), tostring(have), pc(D.masterySave(mLvl)), pc(r.rustable and D.masteryClean(mLvl) or 0))
                    or T("IGUI_HCFC_MasteryOff", tostring(sname), tostring(have))
                yy = yy + 2
                for _, l in ipairs(wrap(mt, iw, sf)) do shadowText(self, l, cx, yy, mLvl > 0 and C.accent or C.textDim, 1, sf); yy = yy + lh end
            end
        end
        yy = yy + 4
        for _, l in ipairs(wrap(T("IGUI_HCFC_Looks", looksOf(r, r.rustable and not coat)), iw, sf)) do shadowText(self, l, cx, yy, C.textDim, 1, sf); yy = yy + lh end
        -- clean finish tick
        if r.rustable then
            yy = yy + 4
            local b = { x = cx, y = yy, w = iw, h = lh + 4, clip = box }
            self:drawRectBorder(cx, yy + 2, lh - 2, lh - 2, 1, C.accent[1], C.accent[2], C.accent[3])
            if self.coat then self:drawRect(cx + 3, yy + 5, lh - 8, lh - 8, 1, C.good[1], C.good[2], C.good[3]) end
            shadowText(self, T("IGUI_HCFC_Coat"), cx + lh + 6, yy + 1, C.text, 1, sf)
            b.fn = function() self.coat = not self.coat; log("clean finish %s", tostring(self.coat)); self:refreshCFC() end
            if inside(b, self:getMouseX(), self:getMouseY()) then self.hoverTip = { text = T("IGUI_HCFC_CoatTip"), x = cx, y = yy + lh + 6 } end
            self:hit(b)
            yy = yy + lh + 6
        else
            shadowText(self, T("IGUI_HCFC_NoRust"), cx, yy, C.textDim, 1, sf); yy = yy + lh
        end
        -- jobs
        yy = yy + 6
        local job
        for _, row in ipairs(rows) do
            if row.job and row.job ~= job then
                job = row.job
                yy = yy + 2
                self:drawRect(cx, yy + lh - 1, iw, 1, 0.6, C.border[1], C.border[2], C.border[3])
                shadowText(self, T("IGUI_HCFC_Job_" .. job), cx, yy, C.accent, 1, sf)
                yy = yy + lh + 3
            elseif not row.job and job ~= "_mats" then
                job = "_mats"
                yy = yy + 2
                self:drawRect(cx, yy + lh - 1, iw, 1, 0.6, C.border[1], C.border[2], C.border[3])
                shadowText(self, T("IGUI_HCFC_Materials"), cx, yy, C.accent, 1, sf)
                yy = yy + lh + 3
            end
            local text, tip
            if row.kind == "skill" then
                text = T("IGUI_HCFC_Row_skill", H.perkName(row.skill), tostring(row.need), tostring(row.have))
            elseif row.kind == "tool" then
                local names = {}
                for _, t in ipairs(row.slot) do names[#names + 1] = itemName(t) end
                text = T("IGUI_HCFC_Row_tool", itemName(row.item))
                tip = T("IGUI_HCFC_AnyOf", table.concat(names, ", "))
            elseif row.kind == "torch" then
                text = T("IGUI_HCFC_Row_torch", tostring(row.need), tostring(row.have))
            elseif row.kind == "cars" then
                -- 2.0.4: how many car types of this server have a slot for it
                text = row.ok and T("IGUI_HCFC_Row_cars", tostring(row.have)) or T("IGUI_HCFC_Row_carsNone")
                tip = T("IGUI_HCFC_Row_carsTip")
            else
                text = T("IGUI_HCFC_Row_item", itemName(row.item), tostring(row.have), tostring(row.need))
            end
            local tex = row.item and itemTexture(row.item)
            local tx = cx + 4
            if tex then self:drawTextureScaled(tex, tx, yy, lh, lh, 1, 1, 1, 1); tx = tx + lh + 4 end
            shadowText(self, fit(text, iw - (tx - cx) - 20, sf), tx, yy, row.ok and C.text or C.bad, 1, sf)
            local mark = row.ok and "OK" or "X"
            shadowText(self, mark, cx + iw - tw(sf, mark), yy, row.ok and C.good or C.bad, 1, sf)
            if tip and inside({ x = cx, y = yy, w = iw, h = lh }, self:getMouseX(), self:getMouseY()) and inside(box, self:getMouseX(), self:getMouseY()) then
                self.hoverTip = { text = tip, x = cx, y = yy + lh + 4 }
            end
            yy = yy + lh + 2
        end
        if not D.twaOn() and r.tier >= 3 then
            yy = yy + 4
            for _, l in ipairs(wrap(T("IGUI_HCFC_NoOre"), iw, sf)) do shadowText(self, l, cx, yy, C.textDim, 1, sf); yy = yy + lh end
        end
        return yy - start
    end)
    local busy = HCFCGame.instance ~= nil
    -- 2.1: a Practice button beside Craft (sandbox Practice Mode): plays the
    -- same minigames with nothing needed and nothing made
    local practice = D.mgOn() and D.mgOpt("MinigamePractice", true)
    local pw = practice and math.min(140, math.floor(cw * 0.3)) or 0
    self:button(cx, cy + ch - btnH - 2, cw - (practice and (pw + 6) or 0), T(ok and "IGUI_HCFC_Craft" or "IGUI_HCFC_CraftMissing"), ok and not busy, function()
        self:startCraft(r, coat)
    end, T("IGUI_HCFC_CraftTip"))
    if practice then
        self:button(cx + cw - pw, cy + ch - btnH - 2, pw, T("IGUI_HCFC_Practice"), not busy, function()
            self:startCraft(r, coat, true)
        end, T("IGUI_HCFC_PracticeTip"), C.accent)
    end
end

-- 2.1: the minigame passes -> the timed action with the minigame's session id
-- (the server checks it: HCFC_Session.lua). Minigames off (sandbox) or an
-- admin with Quick Craft on: straight to the timed action.
function Win:startCraft(r, coat, practice)
    local p = self.player
    local jobs = D.jobsFor(r, coat)
    local title = itemName(D.resultOf(r, coat))
    if practice then
        log("practice %s: minigames %s", r.id, table.concat(jobs, "+"))
        HCFCGame.play(p, jobs, r.tier, title, function() end, { practice = true })
        return
    end
    local _, ok = D.craftRows(p, r, coat)
    if not ok then H.tell(p, T("IGUI_HCFC_CraftMissing")); return end
    local function queue(sid)
        ISTimedActionQueue.add(HCFC_CraftAction:new(p, r.id, coat, sid))
        if HARMONIE_Refresh and HARMONIE_Refresh.afterActions then pcall(HARMONIE_Refresh.afterActions, "SVU", p, "kit crafted") end
    end
    if not D.mgOn() then log("craft %s: minigames are off (sandbox)", r.id); queue("off"); return end
    if D.quickCraftFor(p) then log("craft %s: quick craft (admin)", r.id); H.tell(p, T("IGUI_HCFC_QuickCraft")); queue("quick"); return end
    log("craft %s: minigames %s", r.id, table.concat(jobs, "+"))
    HCFCGame.play(p, jobs, r.tier, title, function(passed, sid, quality)
        if not passed then H.tell(p, T("IGUI_HCFC_GameFailed")); return end
        H.tell(p, T("IGUI_HCFC_GamePassed", tostring(quality or 0)))
        queue(sid)
    end, { recipeId = r.id, coat = coat == true })
end

-- ------------------------------------------------------------ install tab
-- 2.0.3 (owner 2026-12-04: "show the message in the tab too -- with the tab
-- open the text over the head is not seen"): the last install / remove
-- result or refusal (HCFC.lastTune, set where it is said over the head) in a
-- bar at the top of the tab, green done / red not done, for TUNE_BAR_MS
-- (fading out over the last 10 s). -> the height it took (0 = none)
H.TUNE_BAR_MS = 60000
function Win:tuneBar(x, y, w)
    local t = D.lastTune
    if not t or not t.text then return 0 end
    local now = getTimestampMs and getTimestampMs() or 0
    local age = now - (t.at or 0)
    if age < 0 or age > H.TUNE_BAR_MS then return 0 end
    local a = math.min(1, (H.TUNE_BAR_MS - age) / 10000)
    local C, sf = H.C, H.small()
    local lh = lineH(sf)
    local col = t.ok and C.good or C.bad
    local lines = wrap(t.text, w - 24, sf)
    local bh = #lines * lh + 10
    self:drawRect(x, y, w, bh, 0.85 * a, 0.03, 0.06, 0.14)
    self:drawRect(x, y, 4, bh, a, col[1], col[2], col[3])
    self:drawRectBorder(x, y, w, bh, 0.8 * a, col[1], col[2], col[3])
    for i, l in ipairs(lines) do shadowText(self, l, x + 12, y + 5 + (i - 1) * lh, col, a, sf) end
    return bh + 6
end

function Win:renderInstall(x, y, w, h)
    local C, sf, mf = H.C, H.small(), H.medium()
    local lh = lineH(sf)
    local barH = self:tuneBar(x, y, w)
    y, h = y + barH, h - barH
    if not self.cars or #self.cars == 0 then
        for i, l in ipairs(wrap(T("IGUI_HCFC_NoCarNear", tostring(D.LIST_RADIUS)), w - 40, mf)) do
            shadowText(self, l, x + 20, y + 20 + (i - 1) * lineH(mf), C.text, 1, mf)
        end
        return
    end
    -- car chips
    local cx = x
    shadowText(self, T("IGUI_HCFC_Cars"), cx, y + 3, C.textDim, 1, sf)
    cx = cx + tw(sf, T("IGUI_HCFC_Cars")) + 8
    for _, c in ipairs(self.cars) do
        local label = H.carName(D.scriptName(c.vehicle)) .. string.format(" (%.0f m)", c.dist)
        if cx + tw(sf, label) + 24 > x + w then break end
        cx = cx + self:chip(cx, y, label, c.vehicle == self.installCar, function()
            self.installCar = c.vehicle; self.slotSel = nil; self.scroll.slots = 0; self:refreshCFC()
            log("install car picked: %s", tostring(D.scriptName(c.vehicle)))
        end, T("IGUI_HCFC_CarTip")) + 4
    end
    local top = y + lh + 14
    local listW = math.floor(w * 0.42)
    local bh = y + h - top
    local lx, ly, lw = self:drawCard(x, top, listW, bh, T("IGUI_HCFC_Card_Slots"))
    local box = { x = lx, y = ly, w = lw, h = top + bh - 6 - ly }
    local slots = self.slots or {}
    self:scrolled("slots", lx, ly, lw, box.h, function(yy)
        local start = yy
        local rowH = lh * 2 + 8
        local grp
        for _, s in ipairs(slots) do
            if s.group ~= grp then
                grp = s.group
                yy = yy + 2
                self:drawRect(lx, yy + lh - 1, lw - 10, 1, 0.6, C.border[1], C.border[2], C.border[3])
                shadowText(self, T("IGUI_HCFC_Group_" .. grp), lx, yy, C.accent, 1, sf)
                yy = yy + lh + 4
            end
            local b = { x = lx, y = yy, w = lw - 10, h = rowH - 2, clip = box }
            local sel = self.slotSel == s.part
            local over = inside(b, self:getMouseX(), self:getMouseY()) and inside(box, self:getMouseX(), self:getMouseY())
            self:drawRect(b.x, b.y, b.w, b.h, sel and 0.9 or (over and 0.7 or 0.45), sel and C.accentDark[1] or 0.03, sel and C.accentDark[2] or 0.06, sel and C.accentDark[3] or 0.15)
            if sel then self:drawRect(b.x, b.y, 3, b.h, 1, C.accent[1], C.accent[2], C.accent[3]) end
            local tex = s.icon and texture(s.icon)
            if tex then self:drawTextureScaled(tex, b.x + 6, b.y + 4, rowH - 10, rowH - 10, 1, 1, 1, 1) end
            local tx = b.x + rowH + 2
            shadowText(self, fit(s.name, b.w - (tx - b.x) - 70, sf), tx, b.y + 3, C.text, 1, sf)
            local sub, col
            if s.model and (tonumber(s.cond) or 0) <= 0 then
                -- 2.2.0: broken -- stays on the car until it is removed
                sub = readable(s.model) .. "  Tier " .. roman(s.tier) .. "  " .. T("IGUI_HCFC_BrokenSlot")
                col = C.bad
            elseif s.model then
                sub = readable(s.model) .. "  Tier " .. roman(s.tier) .. "  " .. tostring(s.cond or "?") .. "%"
                col = (s.cond or 0) >= 50 and C.good or ((s.cond or 0) >= 20 and C.warn or C.bad)
            else
                sub = #s.choices > 0 and T("IGUI_HCFC_KitsHere", tostring(#s.choices)) or T("IGUI_HCFC_EmptySlot")
                col = #s.choices > 0 and C.good or C.textDim
            end
            shadowText(self, fit(sub, b.w - (tx - b.x) - 10, sf), tx, b.y + 3 + lh, col, 1, sf)
            -- 2.2.0: the durability bar
            if s.model then
                local frac = math.max(0, math.min(1, (tonumber(s.cond) or 0) / 100))
                local bw = b.w - (tx - b.x) - 10
                self:drawRect(tx, b.y + b.h - 6, bw, 3, 0.7, 0.1, 0.1, 0.12)
                if frac > 0 then self:drawRect(tx, b.y + b.h - 6, bw * frac, 3, 1, col[1], col[2], col[3]) end
            end
            b.fn = function() self.slotSel = s.part; log("install slot picked: %s", s.part) end
            self:hit(b)
            yy = yy + rowH
        end
        if #slots == 0 then shadowText(self, T("IGUI_HCFC_NoSlots"), lx, yy, C.textDim, 1, sf); yy = yy + lh end
        return yy - start
    end)
    local dx = x + listW + 8
    self:renderSlotDetail(dx, top, x + w - dx, bh)
end

function Win:slotByPart(part)
    for _, s in ipairs(self.slots or {}) do if s.part == part then return s end end
    return nil
end

-- 2.3.0 (owner 2026-12-19: "not only in the guide -- say it when making and
-- fitting, short: what it is good for"): the car parts an upgrade guards,
-- read from the installed part (SVU3 copies tuning2.protection) or the
-- car's tuning table for that look; names from the game's own
-- IGUI_VehiclePart<id> texts
local function partName(id)
    local t = getTextOrNull and getTextOrNull("IGUI_VehiclePart" .. tostring(id))
    return t or readable(id)
end
local function guardList(vehicle, part, model)
    local list
    local vp = vehicle and part and vehicle.getPartById and vehicle:getPartById(part)
    local md = vp and vp:getModData()
    if md and md.tuning2 and md.tuning2.model == model and type(md.tuning2.protection) == "table" then list = md.tuning2.protection end
    if not list and D.carTable and vehicle then
        local car = D.carTable(vehicle)
        local info = car and car.parts and car.parts[part] and car.parts[part][model]
        if info and type(info.protection) == "table" then list = info.protection end
    end
    local names = {}
    for _, id in ipairs(list or {}) do if id ~= "Engine" then names[#names + 1] = partName(id) end end
    return names
end
-- one short "what it does" text for a slot + look + tier
function Win:slotUse(vehicle, s, model, tier)
    local r = { group = s.group, tier = tier }
    if s.group == "armor" or s.group == "bullbar" or s.group == "chain" then
        local names = guardList(vehicle, s.part, model)
        local what = #names > 0 and table.concat(names, ", ") or T("IGUI_HCFC_Group_" .. s.group)
        return T("IGUI_HCFC_Use_guard", what, num(wearOf(r)), tostring(hitsOf(r)))
    end
    return statLine(r)
end
H.cfcGuardList = guardList

function Win:renderSlotDetail(x, y, w, h)
    local C, sf, mf = H.C, H.small(), H.medium()
    local lh = lineH(sf)
    local s = self.slotSel and self:slotByPart(self.slotSel)
    local cx, cy, cw, ch = self:drawCard(x, y, w, h, s and s.name or T("IGUI_HCFC_Card_Slot"))
    if not s then
        for i, l in ipairs(wrap(T("IGUI_HCFC_PickSlot"), cw, sf)) do shadowText(self, l, cx, cy + (i - 1) * lh, C.textDim, 1, sf) end
        return
    end
    local v = self.installCar
    local p = self.player
    local yy = cy
    if s.model then
        shadowText(self, readable(s.model) .. "  -  Tier " .. roman(s.tier), cx, yy, C.accent, 1, mf); yy = yy + lineH(mf) + 2
        local cnd = tonumber(s.cond) or 0
        shadowText(self, T("IGUI_HCFC_Condition", tostring(s.cond or "?")), cx, yy, cnd <= 0 and C.bad or C.text, 1, sf); yy = yy + lh + 2
        -- 2.2.0: durability bar; broken = protects nothing, remove it first
        local barCol = cnd >= 50 and C.good or (cnd >= 20 and C.warn or C.bad)
        self:drawRect(cx, yy, math.min(cw, 260), 8, 0.8, 0.1, 0.1, 0.12)
        if cnd > 0 then self:drawRect(cx, yy, math.min(cw, 260) * math.min(1, cnd / 100), 8, 1, barCol[1], barCol[2], barCol[3]) end
        self:drawRectBorder(cx, yy, math.min(cw, 260), 8, 0.6, C.border[1], C.border[2], C.border[3])
        yy = yy + 14
        shadowText(self, T("IGUI_HCFC_Plain_Title"), cx, yy, C.accent, 1, sf); yy = yy + lh
        for _, l in ipairs(wrap(self:slotUse(v, s, s.model, s.tier), cw, sf)) do shadowText(self, l, cx, yy, C.text, 1, sf); yy = yy + lh end
        yy = yy + 4
        if cnd <= 0 then
            for _, l in ipairs(wrap(T("IGUI_HCFC_BrokenNote"), cw, sf)) do shadowText(self, l, cx, yy, C.bad, 1, sf); yy = yy + lh end
            yy = yy + 4
        end
        local okU, why, arg = D.checkUninstall(p, v, s.part)
        local tip = okU and T("IGUI_HCFC_RemoveTip", tostring(D.RETURN_AT)) or T("IGUI_HCFC_No_" .. tostring(why), readable(arg or ""))
        self:button(cx, yy, math.min(cw, 220), T("IGUI_HCFC_Remove"), okU, function() self:queueTune(s, nil, nil, "uninstall") end, tip, C.warn)
        yy = yy + lh + 18
        for _, l in ipairs(wrap(T("IGUI_HCFC_RemoveFirstNote"), cw, sf)) do shadowText(self, l, cx, yy, C.textDim, 1, sf); yy = yy + lh end
        return
    end
    shadowText(self, T("IGUI_HCFC_EmptySlot"), cx, yy, C.textDim, 1, mf); yy = yy + lineH(mf) + 4
    if #s.choices == 0 then
        for _, l in ipairs(wrap(T("IGUI_HCFC_NoKitFor", T("IGUI_HCFC_Group_" .. s.group)), cw, sf)) do shadowText(self, l, cx, yy, C.textDim, 1, sf); yy = yy + lh end
        return
    end
    -- what fitting it gives (the first look's tier; each button names its own)
    local c1 = s.choices[1]
    shadowText(self, T("IGUI_HCFC_Plain_Title"), cx, yy, C.accent, 1, sf); yy = yy + lh
    for _, l in ipairs(wrap(self:slotUse(v, s, c1.model, c1.tier), cw, sf)) do shadowText(self, l, cx, yy, C.text, 1, sf); yy = yy + lh end
    yy = yy + 6
    local box = { x = cx, y = yy, w = cw, h = cy + ch - yy }
    self:scrolled("slotDetail", cx, yy, cw, box.h, function(y0)
        local start = y0
        for _, c in ipairs(s.choices) do
            local okI, why, arg = D.checkInstall(p, v, s.part, c.model, c.kit)
            local label = T("IGUI_HCFC_InstallWith", readable(c.model), roman(c.tier), itemName(c.kit), tostring(c.count))
            local tip = okI and T("IGUI_HCFC_InstallTip") or T("IGUI_HCFC_No_" .. tostring(why), readable(arg or ""))
            local b = self:button(cx, y0, cw - 12, label, okI, function() self:queueTune(s, c.model, c.kit, "install") end, tip)
            b.clip = box
            if not okI then
                shadowText(self, fit(T("IGUI_HCFC_No_" .. tostring(why), readable(arg or "")), cw - 12, sf), cx + 4, y0 + b.h + 2, C.bad, 1, sf)
                y0 = y0 + lh + 2
            end
            y0 = y0 + b.h + 6
        end
        return y0 - start
    end)
end

function Win:queueTune(slot, model, kit, mode)
    local p, v = self.player, self.installCar
    if not v then return end
    local part = v:getPartById(slot.part)
    if not part then return end
    if p:getVehicle() and ISVehicleMenu and ISVehicleMenu.onExit then ISVehicleMenu.onExit(p) end
    local car = D.carTable(v)
    local info = car and car.parts[slot.part] and car.parts[slot.part][model or slot.model]
    local area = (info and info.install and info.install.area) or part:getArea()
    -- 2.0.2: no walk when the car is already within reach (the reach is from
    -- the car's body): a walk to a part's area that cannot be reached (a wall,
    -- another car behind it) cleared the whole queue -- the install never
    -- started and nothing was said
    local d = D.dist(p, v)
    if d > D.REACH - 0.5 then
        local okW = pcall(function() ISTimedActionQueue.add(ISPathFindAction:pathToVehicleArea(p, v, area)) end)
        if okW then log("walking to the car's %s area first (%.1f tiles from its body)", tostring(area), d)
        else log("walk to the car's %s area could not be queued -- doing it from here", tostring(area)) end
    else
        log("within reach of the car (%.1f tiles from its body) -- no walk", d)
    end
    local id
    pcall(function() id = v:getId() end)
    ISTimedActionQueue.add(HCFC_TuneAction:new(p, id, slot.part, model or slot.model, kit or "", mode))
    log("%s %s / %s on %s queued (kit %s)", mode, slot.part, tostring(model or slot.model), tostring(D.scriptName(v)), tostring(kit))
    if HARMONIE_Refresh and HARMONIE_Refresh.afterActions then pcall(HARMONIE_Refresh.afterActions, "SVU", p, "part " .. mode) end
end

-- ------------------------------------------------------------ mouse
function Win:mouseCFC(x, y)
    if self.tab ~= "craft" and self.tab ~= "install" then return false end
    local hits = self.cfcHits or {}
    for i = #hits, 1, -1 do
        local b = hits[i]
        if inside(b, x, y) and (not b.clip or inside(b.clip, x, y)) then
            if b.fn then
                H.sound("UISelectListItem")
                local ok, err = pcall(b.fn)
                if not ok then log("button FAILED: %s", tostring(err)) end
            elseif b.deny then
                H.sound("UIActivateButton")
            end
            return true
        end
    end
    return false
end

log("craft / install tabs ready")
