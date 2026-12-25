--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: what a trained eye sees (client)
--
-- Right-click a tree (Wood Sense), a placed trap (Trap Inspection), a door,
-- window or barricade (Rescue Assessment), a herb (Herbal Knowledge): one
-- line; hover = the facts, click = the same in a window. Only reads.
-- 1.3.0: a blade (Blade Knowledge); wounds, yours or of a player next to you
-- (Emergency Sense: the server answers, see RNR_Job_Paramedic).
--============================================================================

require "HARMONIE_RNR/RNR_Slots"
local K = HARMONIE_RNR
local C, FX, BX = K.Client, K.FX, K.Box
local COL, T, call = K.Window.COL, K.T, K.call
K.Look = K.Look or {}
local LK = K.Look
local function LOG(fmt, ...) K.log("Look", fmt, ...) end
local function row(l, r, c, ic) return { l = l, r = r ~= nil and tostring(r) or nil, c = c or COL.text, ic = ic } end
-- the same with the symbol of the fact (BX.ICON)
local function rk(key, r, c)
    local q = row(T("IGUI_RNR_" .. key), r, c)
    q.ic = BX.ICON[key]
    return q
end
local function round(n) return string.format("%.0f", tonumber(n) or 0) end
local function pc(n) return T("IGUI_RNR_Pc", round(n)) end

-- one option: hover = the lines with their pictures, click = the card
-- facts = rows, or a card { title, zones = ... } of its own (RNR_Cards.lua)
local PIC = " <IMAGE:media/textures/HARMONIE_RNR/%s_s.png,18,18> "
function LK.option(context, label, title, facts, world)
    local card = facts.zones and facts or nil
    local opt = context:addOption(label, nil, function() if card then BX.card(card) else BX.open({ title = title }, facts) end end)
    local menu = world and ISWorldObjectContextMenu or ISInventoryPaneContextMenu
    local tt = menu and menu.addToolTip and menu.addToolTip()
    if tt then
        local ls = {}
        local function line(ic, c, s)
            if #ls >= 12 then return end
            ls[#ls + 1] = (ic and string.format(PIC, "ic_" .. tostring(ic):gsub("^ic_", "")) or "") .. string.format(" <RGB:%.2f,%.2f,%.2f> ", c[1], c[2], c[3]) .. s
        end
        if card then
            for _, z in ipairs(card.zones) do
                for _, t in ipairs(z.tiles) do
                    local name = type(t.tip) == "string" and t.tip:match("^[^|]*") or ""
                    line(t.ic, t.c or COL.text, name .. ((tostring(t.v or "") == "" or name:find(tostring(t.v), 1, true)) and "" or ":  " .. tostring(t.v)))
                end
            end
        else
            for _, q in ipairs(facts) do line(q.ic, q.c or COL.text, q.l .. (q.r and ":  " .. q.r or "")) end
        end
        tt:setName(title)
        tt.description = table.concat(ls, " <LINE> ")
        opt.toolTip = tt
    end
    return opt
end

-- ------------------------------------------------------------------ a tree
local SPECIES = { "americanholly", "americanlinden", "canadianhemlock", "carolinasilverbell", "cockspurhawthorn", "dogwood", "easternredbud", "redmaple", "riverbirch", "virginiapine", "yellowwood" }
function LK.species(tree)
    local n = tostring(call(tree, "getTextureName") or call(call(tree, "getSprite"), "getName") or ""):lower()
    for _, s in ipairs(SPECIES) do if n:find(s, 1, true) then return T("IGUI_RNR_Sp_" .. s) end end
    return T("IGUI_RNR_Sp_other")
end
function LK.tree(p, tree)
    local size = tonumber(call(tree, "getSize")) or 0
    local rows = { rk("Lk_size", T("IGUI_RNR_Lk_sizeOf", tostring(size))) }
    local hp = tonumber(call(tree, "getHealth"))
    if hp then rows[#rows + 1] = rk("Lk_health", round(hp)) end
    local axe = call(p, "getPrimaryHandItem")
    local dmg = axe and axe.getTreeDamage and tonumber(call(axe, "getTreeDamage")) or 0
    if hp and dmg > 0 then rows[#rows + 1] = rk("Lk_hits", T("IGUI_RNR_Lk_about", tostring(math.max(1, math.ceil(hp / dmg)))), COL.good)
    else rows[#rows + 1] = rk("Lk_noAxe", nil, COL.dim) end
    local q = C.st and C.st.logs and C.st.logs["s" .. math.floor(size)]
    if q then rows[#rows + 1] = rk("Lk_logs", T("IGUI_RNR_Lk_logsOf", tostring(q.min), tostring(q.max), tostring(q.n)), COL.gold)
    else rows[#rows + 1] = rk("Lk_logsNone", nil, COL.dim) end
    return LK.species(tree), rows
end

-- ------------------------------------------------------------------ a trap
function LK.trapAt(sq)
    local sys = CTrapSystem and CTrapSystem.instance
    if not sys or not sq then return nil end
    local x, y, z = FX.pos(sq)
    local ok, t = pcall(function() return sys:getLuaObjectAt(x, y, z) end)
    return ok and t or nil
end
local function best(list, n)
    local out = {}
    for t, v in pairs(list or {}) do out[#out + 1] = { t = t, v = tonumber(v) or 0 } end
    table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end; return a.t < b.t end)
    local names = {}
    for i = 1, math.min(n, #out) do names[i] = BX.itemName(out[i].t) end
    return table.concat(names, ", ")
end
function LK.trap(p, trap)
    local rows = {}
    local kind = trap.trapType
    for _, d in ipairs(Traps or {}) do if d.type == kind then rows[#rows + 1] = rk("Lk_strength", tostring(d.trapStrength)) end end
    local bait = trap.trapBait ~= "" and (trap.bait or trap.trapBait) or nil
    if trap.animal and trap.animal.type then
        rows[#rows + 1] = rk("Lk_caught", T("IGUI_RNR_An_" .. trap.animal.type), COL.good)
    end
    if bait then
        local fresh = true
        if type(isItemFresh) == "function" then
            local ok, v = pcall(isItemFresh, bait, trap.trapBaitDay)
            fresh = not ok or v ~= false
        end
        rows[#rows + 1] = rk("Lk_bait", BX.itemName(bait) .. "  " .. T(fresh and "IGUI_RNR_Lk_fresh" or "IGUI_RNR_Lk_stale"), fresh and COL.good or COL.bad)
    else rows[#rows + 1] = rk("Lk_bait", T("IGUI_RNR_Lk_noBait"), COL.bad) end
    if trap.player then rows[#rows + 1] = rk("Lk_owner", tostring(trap.player)) end
    local skill = (tonumber(trap.trappingSkill) or 0) * 1.5
    for _, a in ipairs(TrapAnimals or {}) do
        local base = a.traps and tonumber(a.traps[kind])
        if base then
            local name = T("IGUI_RNR_An_" .. tostring(a.type))
            local hours = a.minHour and a.maxHour and a.minHour ~= a.maxHour and T("IGUI_RNR_Lk_hours", tostring(a.minHour), tostring(a.maxHour)) or T("IGUI_RNR_Lk_allDay")
            local b = bait and a.baits and tonumber(a.baits[bait])
            if b then
                local zone = 0
                if type(trap.zones) == "table" then for z in pairs(trap.zones) do zone = math.max(zone, tonumber(a.zone and a.zone[z]) or 0) end
                else zone = tonumber(a.zone and a.zone[trap.zone]) or 0 end
                local ch = zone > 0 and math.min(100, base + b + skill) * math.min(100, zone + skill) / 100 or 0
                rows[#rows + 1] = row(name .. "  " .. hours, zone > 0 and T("IGUI_RNR_Lk_chance", round(ch)) or T("IGUI_RNR_Lk_notHere"), zone > 0 and COL.good or COL.dim, K.Nature.icon(a.type))
                rows[#rows].v = zone > 0 and pc(ch) or "-"
            else
                rows[#rows + 1] = row(name .. "  " .. hours, T("IGUI_RNR_Lk_wants", best(a.baits, 2)), COL.dim, K.Nature.icon(a.type))
                rows[#rows].v, rows[#rows].ic2 = "-", "carrot"
            end
        end
    end
    rows[#rows + 1] = rk("Lk_away", nil, COL.dim)
    return BX.itemName(kind), rows
end

-- ------------------------------------------------------------------ a door, a window, a barricade
function LK.isPortal(o)
    if instanceof(o, "IsoDoor") then return "door" end
    if instanceof(o, "IsoWindow") then return "window" end
    if instanceof(o, "IsoThumpable") and call(o, "isDoor") then return "door" end
    return nil
end
function LK.portal(p, o, kind)
    local rows = {}
    local breach = K.has(p, "rescue_specialist.emergency_breach")
    local open = call(o, "IsOpen")
    local locked = call(o, "isLocked")
    if kind == "window" and call(o, "isSmashed") then rows[#rows + 1] = rk("Lk_smashed", nil, COL.dim)
    elseif open then rows[#rows + 1] = rk("Lk_open", nil, COL.good)
    elseif locked ~= nil then rows[#rows + 1] = row(T(locked and "IGUI_RNR_Lk_locked" or "IGUI_RNR_Lk_unlocked"), nil, locked and COL.bad or COL.good, locked and "lock" or "unlock") end
    local hp, max = tonumber(call(o, "getHealth")), tonumber(call(o, "getMaxHealth"))
    if hp then rows[#rows + 1] = rk("Lk_health", max and max > 0 and round(hp) .. " / " .. round(max) or round(hp)) end
    local plank = false
    for _, get in ipairs({ "getBarricadeForCharacter", "getBarricadeOppositeCharacter" }) do
        local b = call(o, get, p)
        if b then
            plank = true
            local n = tonumber(call(b, "getNumPlanks")) or 0
            local metal = call(b, "isMetal") or call(b, "isMetalBar")
            rows[#rows + 1] = row(T(get == "getBarricadeForCharacter" and "IGUI_RNR_Lk_barHere" or "IGUI_RNR_Lk_barThere"), metal and T("IGUI_RNR_Lk_metal") or T("IGUI_RNR_Lk_planks", tostring(n)), COL.bad, "wall")
            rows[#rows].v = not metal and tostring(n) or nil
            rows[#rows + 1] = row(T(metal and "IGUI_RNR_Lk_needTorch" or "IGUI_RNR_Lk_needHammer"), nil, COL.dim, metal and "fire" or "tool")
        end
    end
    if locked and not open and not plank and o.getBaseForceOpenChance and p.getBaseForceOpenChance then
        local ch = math.max(math.max(1, tonumber(call(p, "getPerkLevel", Perks.Strength)) or 0), (tonumber(call(p, "getBaseForceOpenChance")) or 0) + (tonumber(call(o, "getBaseForceOpenChance", p)) or 0))
        ch = math.min(100, ch)
        if breach then ch = ch + (100 - ch) * K.Rescue.EXTRA / 100 end
        rows[#rows + 1] = rk("Lk_crowbar", T("IGUI_RNR_Lk_perTry", round(ch)), COL.gold)
    end
    return T(kind == "window" and "IGUI_RNR_Lk_window" or "IGUI_RNR_Lk_door"), rows
end

-- ------------------------------------------------------------------ a herb
function LK.herb(item)
    local fx = K.Healer.HERB[tostring(call(item, "getFullType"))]
    if not fx then return nil end
    local rotten, fresh = call(item, "isRotten"), call(item, "isFresh")
    return tostring(call(item, "getDisplayName") or call(item, "getName")), {
        rk("Lk_herbFor", T("IGUI_RNR_Fx_" .. fx), COL.good),
        row(T("IGUI_RNR_Fx_" .. fx .. "_t"), nil, COL.dim, "book"),
        rk("Lk_state", T(rotten and "IGUI_RNR_Lk_rotten" or (fresh and "IGUI_RNR_Lk_fresh" or "IGUI_RNR_Lk_usable")), rotten and COL.bad or COL.good),
        row(T("IGUI_RNR_Lk_herbNeed", tostring(K.Healer.NEED)), "x" .. K.Healer.NEED, COL.dim, "list"),
    }
end

-- a remedy: what its maker put in, and how strong it is for this player
function LK.remedy(item)
    local md = call(item, "getModData")
    local list, m = K.Healer.power(md, K.nameOf(C.me()))
    local rows, names = {}, {}
    for i, id in ipairs(list) do
        names[i] = T("IGUI_RNR_Fx_" .. id)
        rows[i] = row(names[i], T("IGUI_RNR_Fx_" .. id .. "_t"), COL.good, "plant")
        rows[i].v = names[i]
    end
    if md.RNR_word then rows[#rows + 1] = rk("Lk_quality", T("IGUI_RNR_Hb_w_" .. tostring(md.RNR_word))) end
    rows[#rows + 1] = rk("Lk_power", pc(m * 100), m >= 1 and COL.gold or COL.text)
    if md.RNR_for then rows[#rows + 1] = rk("Lk_for", tostring(md.RNR_for)) end
    if md.RNR_by then rows[#rows + 1] = rk("Lk_by", tostring(md.RNR_by), COL.dim) end
    return tostring(call(item, "getDisplayName") or call(item, "getName")), rows, table.concat(names, " + ")
end

-- ------------------------------------------------------------------ a blade
function LK.blade(item)
    local function num(m) return tonumber(call(item, m)) end
    local a, b, sp = num("getMinDamage") or 0, num("getMaxDamage") or 0, num("getBaseSpeed") or 1
    local cond, max = num("getCondition") or 0, num("getConditionMax") or 0
    local rows = {
        rk("Lk_kind", T(FX.weaponIs(item, "LONG_BLADE") and "IGUI_RNR_Lk_long" or "IGUI_RNR_Lk_short"), COL.gold),
        rk("Lk_damage", string.format("%.1f - %.1f", a, b)),
        rk("Lk_speed", string.format("%.2f", sp)),
        rk("Lk_dps", string.format("%.1f", (a + b) / 2 * sp), COL.good),
        rk("Lk_crit", pc(num("getCriticalChance"))),
        rk("Lk_reach", string.format("%.2f", num("getMaxRange") or 0)),
        rk("Lk_cond", round(cond) .. " / " .. round(max), cond < max * 0.3 and COL.bad or COL.text),
    }
    local wear = num("getConditionLowerChance")
    if wear and wear > 0 then rows[#rows + 1] = rk("Lk_wear", T("IGUI_RNR_Lk_oneIn", round(wear))) end
    if call(item, "hasSharpness") then
        local s = num("getSharpness")
        if s then rows[#rows + 1] = rk("Lk_sharp", pc(s * 100), s < 0.3 and COL.bad or COL.text) end
    end
    return tostring(call(item, "getDisplayName") or call(item, "getName")), rows
end

-- ------------------------------------------------------------------ wounds: one line for you when you are hurt, one per player next to you
function LK.sense(context, p)
    if not K.has(p, "paramedic.emergency_sense") then return end
    local function add(label, name)
        local opt = context:addOption(label, nil, function() C.send("sense", { to = name }) end)
        local tt = ISWorldObjectContextMenu and ISWorldObjectContextMenu.addToolTip and ISWorldObjectContextMenu.addToolTip()
        if tt and opt then tt.description = T("IGUI_RNR_Es_optTip"); opt.toolTip = tt end
    end
    if FX.health(p) < 99 or #FX.bleeding(p) > 0 then add(T("IGUI_RNR_Es_optMe"), nil) end
    for i, q in ipairs(K.Slots.near(K.Paramedic.REACH)) do if i <= 4 then add(T("IGUI_RNR_Es_opt", q.name), q.name) end end
end

-- ------------------------------------------------------------------ right-click
function LK.world(playerNum, context, objects, test)
    if test or (tonumber(playerNum) or 0) ~= 0 or not C.st then return end
    local p = C.me()
    if not p or call(p, "getVehicle") then return end
    LK.sense(context, p)
    local wood, trapEye, rescue = K.has(p, "lumberjack.wood_sense"), K.has(p, "trapmaker.trap_inspection"), K.has(p, "rescue_specialist.rescue_assessment")
    local tree, trap, portal, kind
    for _, o in ipairs(objects or {}) do
        local sq = call(o, "getSquare")
        if wood and not tree and sq and call(sq, "HasTree") then tree = call(sq, "getTree") end
        if trapEye and not trap then trap = LK.trapAt(sq) end
        if rescue and not portal then
            kind = LK.isPortal(o)
            if kind then portal = o end
        end
    end
    local function add(key, make)
        local ok, title, rows = pcall(make)
        if ok and rows then LK.option(context, T(key, title), title, rows, true)
        elseif not ok then K.logOnce("look:" .. key, "Look", "%s FAILED: %s", key, tostring(title)) end
    end
    if K.Cards then K.Cards.world(context, p, objects) end
    if tree then add("IGUI_RNR_Lk_optTree", function() return LK.tree(p, tree) end) end
    if trap then add("IGUI_RNR_Lk_optTrap", function() return LK.trap(p, trap) end) end
    if portal then add("IGUI_RNR_Lk_optDoor", function() return LK.portal(p, portal, kind) end) end
end
function LK.items(playerNum, context, items)
    if (tonumber(playerNum) or 0) ~= 0 or not C.st then return end
    local p = C.me()
    if not p then return end
    local first = items and items[1]
    local item = first and (instanceof(first, "InventoryItem") and first or (type(first) == "table" and first.items and first.items[1])) or nil
    if not item then return end
    local t = tostring(call(item, "getFullType"))
    if K.Cards then K.Cards.item(context, p, item, t) end
    if t == K.Healer.ITEM then
        local ok, title, rows, short = pcall(LK.remedy, item)
        if ok then LK.option(context, T("IGUI_RNR_Lk_optRemedy", short), title, rows, false) end
        return
    end
    if K.has(p, "blade_instructor.blade_knowledge") and K.Blade.blade(item) then
        local ok, title, rows = pcall(LK.blade, item)
        if ok then LK.option(context, T("IGUI_RNR_Lk_optBlade"), title, rows, false)
        else K.logOnce("look:blade", "Look", "a blade could not be read: %s", tostring(title)) end
        return
    end
    local mortar = false
    for _, m in ipairs(K.Healer.MORTARS) do if m == t then mortar = true end end
    if not mortar and not K.Healer.HERB[t] then return end
    if not mortar and K.has(p, "traditional_healer.herbal_knowledge") then
        local ok, title, rows = pcall(LK.herb, item)
        if ok and rows then LK.option(context, T("IGUI_RNR_Lk_optHerb", T("IGUI_RNR_Fx_" .. K.Healer.HERB[t])), title, rows, false) end
    end
    if K.Healer.maxEffects(p) > 0 and K.Herbs then
        local opt = context:addOption(T("IGUI_RNR_Hb_Open"), nil, function() K.Herbs.open() end)
        local tt = ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.addToolTip and ISInventoryPaneContextMenu.addToolTip()
        if tt then tt.description = T("IGUI_RNR_Hb_OpenTip"); opt.toolTip = tt end
    end
end
if Events then
    local ours = HARMONIE_Ours or function(f) return f end
    if Events.OnFillWorldObjectContextMenu then Events.OnFillWorldObjectContextMenu.Add(ours(function(...) return LK.world(...) end, "RNR")) end
    if Events.OnFillInventoryObjectContextMenu then Events.OnFillInventoryObjectContextMenu.Add(ours(function(...) return LK.items(...) end, "RNR")) end
end
LOG("right-click facts are ready")

return LK
