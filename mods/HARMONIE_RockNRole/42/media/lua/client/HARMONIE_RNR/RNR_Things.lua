--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: cards of things people build and mend (client)
--
-- A right-click on the thing opens a card: zones of pictures, the words come
-- with the mouse.
--   furniture, walls   Appraisal, Site Survey
--   a tool             Tool Analysis
--   a weapon           Edge Inspection, Weapon Inspection, metal
--   metal              Metal Analysis
--   a car              Car Diagnosis
--   a generator        Power Check
--   a device           Circuit Check
--   clay, a jar        Clay Check
--   brick and mortar   Material Estimate
-- Also here: the spear line and the sensor line on the screen, and what the
-- server says about things you carry (notes on weapons, jars, the toolkit).
--============================================================================

require "HARMONIE_RNR/RNR_Cards"
require "HARMONIE_RNR/RNR_Hud"
local K = HARMONIE_RNR
local C, FX, N, M, CD, HU, LK, BX = K.Client, K.FX, K.Nature, K.Make, K.Cards, K.Hud, K.Look, K.Box
local WIN = K.Window
local COL, T, call = WIN.COL, K.T, K.call
local tile, zone = CD.tile, CD.zone
K.Things = K.Things or {}
local TH = K.Things
local function LOG(fmt, ...) K.log("Things", fmt, ...) end
local function num(o, m, ...) return tonumber(call(o, m, ...)) end
local function r0(n) return string.format("%.0f", tonumber(n) or 0) end
local function r1(n) return string.format("%.1f", tonumber(n) or 0) end
local function share(n) return math.max(0, math.min(1, tonumber(n) or 0)) end
local function pc(n) return T("IGUI_RNR_Pc", r0(n)) end
local function rgb(abId) return K.PROFS[K.ABILITY[abId].prof].rgb end
-- a picture of an item with a number
local function thing(t, v, o)
    o = o or {}
    o.tex, o.v, o.ic = WIN.itemTex(t), v, o.ic or "gear"
    o.tip = BX.itemName(t) .. (o.say and ": " .. o.say or "")
    return o
end
local function bar(ic, key, v, o)
    o = o or {}
    o.bar = share(v)
    o.bc = o.bc or WIN.toneOf(o.bar)
    return tile(ic, key, "", o)
end

-- ------------------------------------------------------------------ furniture and walls
local WORTH, SITE = "furniture_maker.appraisal", "demolition_worker.structural_inspection"
function TH.scrap(p, o)
    if not ISMoveableSpriteProps or not ISMoveableSpriteProps.fromObject then return nil end
    local ok, props = pcall(ISMoveableSpriteProps.fromObject, o)
    if not ok or not props or type(props.canScrapObject) ~= "function" then return nil end
    local good, r, chance = pcall(props.canScrapObject, props, p)
    if not good or type(r) ~= "table" then return nil end
    local list, seen = {}, {}
    local defs = ISMoveableDefinitions and ISMoveableDefinitions.getInstance and ISMoveableDefinitions:getInstance()
    for _, k in ipairs({ "material", "material2", "material3" }) do
        local d = props[k] and defs and defs.getScrapDefinition and defs.getScrapDefinition(props[k]) or nil
        for _, q in ipairs(d and ((d.returnItemsStatic and #d.returnItemsStatic > 0 and d.returnItemsStatic) or d.returnItems) or {}) do
            local n = tonumber(q.maxAmount) or 1
            n = math.max(1, math.floor(props.scrapSize == "Large" and n * 2 or props.scrapSize == "Small" and n / 2 or n))
            if not seen[q.returnItem] then
                seen[q.returnItem] = true
                list[#list + 1] = { t = tostring(q.returnItem), n = n, c = share((tonumber(q.chancePerRoll) or 0) * (tonumber(chance) or 0) / 10000) }
            end
        end
    end
    return { can = r.canScrap == true, chance = tonumber(chance) or 0, list = list }
end
function TH.structure(p, o)
    local ab = K.has(p, SITE) and SITE or WORTH
    local J, zones, list = K.Furniture, {}, {}
    local note = M.has(o) or {}
    local h, max = num(o, "getHealth"), num(o, "getMaxHealth")
    local thump = instanceof(o, "IsoThumpable")
    if thump and h and max and max > 0 then list[#list + 1] = bar("wall", "strength", h / max, { say = r0(h) .. " / " .. r0(max) }) end
    local box = call(o, "getContainer")
    if box then list[#list + 1] = tile("bag", "room", r0(num(box, "getCapacity")), { c = (note.room or 0) > 0 and COL.good or nil }) end
    local bed, own = J.bedOf(o)
    if bed then list[#list + 1] = tile("bed", "bed", "", { say = T("IGUI_RNR_Ca_" .. J.BEDS[bed]), bar = bed / 3, c = bed > (own or bed) and COL.good or nil }) end
    if note.by then list[#list + 1] = tile("crown", "master", "", { say = tostring(note.by) }) end
    if note.wall then list[#list + 1] = tile("shield", "strongWall", "", { badge = "yes", say = pc(note.wall * 100) }) end
    local s = TH.scrap(p, o)
    local mats = {}
    if thump then
        for raw, n in pairs(call(o, "getBuildMaterials") or {}) do
            local t = tostring(raw)
            if t:find(".", 1, true) then mats[#mats + 1] = thing(t, r0(n), { say = r0(n) }) end
        end
    end
    if s and #mats == 0 then for _, q in ipairs(s.list) do mats[#mats + 1] = thing(q.t, r0(q.n), { bar = q.c, bc = WIN.toneOf(q.c), say = pc(q.c * 100) }) end end
    if s then list[#list + 1] = s.can and bar("tool", "scrap", s.chance / 100, { say = pc(s.chance) }) or tile("ban", "scrap", "", { say = T("IGUI_RNR_Ca_no"), dim = true }) end
    if #list > 0 then zones[1] = zone("chair", "thing", list, { col = rgb(ab) }) end
    if #mats > 0 then zones[#zones + 1] = zone("gear", "gives", mats, { col = rgb(ab), tip = T("IGUI_RNR_Z_gives_t") }) end
    if #zones == 0 or (not thump and #mats == 0 and not box and not bed) then return nil end
    return { title = M.nameOf(o), zones = zones, w = 440, col = rgb(ab) }
end

-- ------------------------------------------------------------------ a tool: what it does, what else does it
local TOOL = "toolmaker.tool_inspection"
function TH.tool(p, it, t)
    local zones = {}
    for _, k in ipairs(M.KINDS) do
        if M.TOOLS[k][t] then
            local list = {}
            for _, x in ipairs(FX.keys(M.TOOLS[k])) do
                local have = N.has(p, { [x] = true })
                list[#list + 1] = thing(x, "", { badge = have and "yes" or nil, dim = not have, say = have and T("IGUI_RNR_Ca_have") or nil, have = have and 1 or 0 })
            end
            table.sort(list, function(a, b) if a.have ~= b.have then return a.have > b.have end return a.tip < b.tip end)
            zones[#zones + 1] = zone("tool", "tool_" .. k, list, { col = rgb(TOOL), tip = T("IGUI_RNR_Z_tool_t"), tw = 54, th = 54 })
        end
    end
    if #zones == 0 then return nil end
    local kit = tonumber((call(it, "getModData") or {}).RNR_kit)
    if t == M.KIT then
        zones = { zone("tool", "kit", { tile("tool", "kitLeft", r0(kit or K.Inventor.USES), { bar = share((kit or K.Inventor.USES) / K.Inventor.USES), help = "kitLeft_t" }) }, { col = rgb(TOOL) }), zones[1], zones[2], zones[3], zones[4], zones[5] }
    end
    return { title = N.name(it), zones = zones, w = 460, col = rgb(TOOL) }
end

-- ------------------------------------------------------------------ a weapon: edge, state, what somebody did to it
local EDGE, ARMS = "bladesmith.edge_inspection", "weaponsmith.damage_analysis"
function TH.notes(it)
    local n, W, list = M.note(it), M.W, {}
    if not n then return list end
    local function add(ic, key, v, badge) list[#list + 1] = tile(ic, key, v or "", { help = key .. "_t", badge = badge or "yes", c = COL.good }) end
    if (tonumber(n.fine) or 0) > 0 then add("whet", "nFine", r0(n.fine)) end
    if (tonumber(n.edge) or 0) > 0 then add("sword", "nEdge", r0(n.edge), "crown") end
    if n.angle then add("knife", "nAngle_" .. n.angle) end
    if n.bal then add("level", "nBal_" .. n.bal) end
    if n.alloy then add("iron", "nAlloy_" .. n.alloy) end
    if n.hard then add("fire", "nHard") end
    if n.by and #list > 0 then list[#list + 1] = tile("people", "by", "", { say = tostring(n.by) }) end
    return list
end
-- what the next repairs give: the game's own sum
function TH.repairs(p, it)
    local out = {}
    if not FixingManager or not FixingManager.getFixes then return out end
    pcall(function()
        local list = FixingManager.getFixes(it)
        for i = 0, math.min(2, list:size()) - 1 do
            local fix = list:get(i)
            local fixers = fix:getFixers()
            for j = 0, math.min(4, fixers:size()) - 1 do
                local f = fixers:get(j)
                local t = tostring(f:getFixerName())
                if not t:find(".", 1, true) then t = "Base." .. t end
                local n = math.ceil(FixingManager.getCondRepaired(it, p, fix, f))
                local ok = 100 - math.ceil(FixingManager.getChanceOfFail(it, p, fix, f))
                out[#out + 1] = thing(t, r0(n), { bar = share(ok / 100), bc = WIN.toneOf(share(ok / 100)), say = T("IGUI_RNR_Ca_repair", pc(n), pc(ok)) })
            end
        end
    end)
    return out
end
function TH.weapon(p, it)
    local edge, arms = K.has(p, EDGE), K.has(p, ARMS)
    local col = rgb(edge and EDGE or ARMS)
    local list = {}
    local c, max = num(it, "getCondition") or 0, num(it, "getConditionMax") or 0
    if max > 0 then list[#list + 1] = bar("shield", "condition", c / max, { say = r0(c) .. " / " .. r0(max) }) end
    if call(it, "hasHeadCondition") == true then
        local h, hm = num(it, "getHeadCondition"), num(it, "getHeadConditionMax")
        if h and hm and hm > 0 then list[#list + 1] = bar("tool", "head", h / hm, { say = r0(h) .. " / " .. r0(hm) }) end
    end
    if M.sharp(it) then list[#list + 1] = bar("whet", "sharp", num(it, "getSharpness") or 0, { help = "sharp_t" }) end
    if arms then
        local r = num(it, "getHaveBeenRepaired") or 0
        list[#list + 1] = tile("gear", "repaired", r0(r), { help = "repaired_t", c = r > 2 and COL.bad or nil })
    end
    if #list == 0 then return nil end
    local zones = { zone("sword", "weapon", list, { col = col }) }
    local notes = TH.notes(it)
    if #notes > 0 then zones[#zones + 1] = zone("crown", "worked", notes, { col = col }) end
    if arms and c < max then
        local fix = TH.repairs(p, it)
        if #fix > 0 then zones[#zones + 1] = zone("tool", "fixes", fix, { col = col, tip = T("IGUI_RNR_Z_fixes_t") }) end
    end
    if arms and K.Ordnance.broken(it) then
        local got = {}
        for _, q in ipairs(K.Ordnance.salvage(it)) do got[#got + 1] = thing(q[1], r0(q[2]), { say = r0(q[2]) }) end
        zones[#zones + 1] = zone("gear", "gives", got, { col = col, tip = T("IGUI_RNR_Z_gives_t") })
    end
    return { title = N.name(it), zones = zones, w = 440, col = col }
end

-- ------------------------------------------------------------------ metal
local METAL = "metalsmith.metal_identification"
TH.METALS = { "Steel", "Iron", "Copper", "Brass", "Aluminum", "Silver", "Gold", "Lead" }
TH.SHAPES = { "Bar", "Chunk", "Ingot", "Ore", "Sheet", "Scrap", "Bloom", "Rod", "Band", "Piece", "Fragment", "Slug", "Block", "Pipe" }
function TH.metalOf(t)
    local s = t:gsub("^Base%.", "")
    if s == "ScrapMetal" or s == "SheetMetal" or s == "SmallSheetMetal" or s == "MetalPipe" or s == "MetalBar" then return "Steel" end
    if s:find("^RNR_Alloy") then return "Alloy" end
    for _, m in ipairs(TH.METALS) do
        if s:find(m, 1, true) then for _, x in ipairs(TH.SHAPES) do if s:find(x, 1, true) then return m end end end
    end
    return nil
end
function TH.metal(p, it, t, kind)
    local J = K.Smith
    local kg = num(it, "getActualWeight") or 0
    local list = {
        thing(t, "", { ic = "iron" }),
        tile("iron", "metal", "", { say = T("IGUI_RNR_Me_" .. kind), help = "metal_" .. kind }),
        tile("weight", "weight", r1(kg)),
        tile("fire", "heat", "", { say = T("IGUI_RNR_Ca_heat_" .. ((kind == "Steel" or kind == "Iron" or kind == "Alloy") and "high" or "low")) }),
    }
    if J.IRON[t] or J.STEEL[t] then list[#list + 1] = tile("crown", "forAlloy", "", { badge = "yes", help = "forAlloy_t" }) end
    return { title = N.name(it), zones = { zone("iron", "metal", list, { col = rgb(METAL) }) }, w = 420, col = rgb(METAL) }
end

-- ------------------------------------------------------------------ a car
local CAR = "bodywork_mechanic.vehicle_diagnosis"
function TH.car(p, v)
    local J = K.Mechanic
    local bad, gone, plates, all, sum = {}, {}, 0, 0, 0
    for _, part in ipairs(M.parts(v)) do
        local q = M.partState(part)
        if q then
            all = all + 1
            local t = q.item and tostring(call(q.item, "getFullType")) or nil
            if q.gone then gone[#gone + 1] = tile("ban", "gone", "", { say = J.partName(q.id), dim = true })
            else
                sum = sum + q.c
                if J.plated(part) then plates = plates + 1 end
                if q.c < 60 then
                    local o = { ic = q.id == "Engine" and "gear" or "tool", tex = t and WIN.itemTex(t) or nil, v = r0(q.c), bar = share(q.c / 100), bc = WIN.toneOf(share(q.c / 100)), c0 = q.c }
                    local need = {}
                    for _, x in ipairs(FX.keys(J.takes(q))) do need[#need + 1] = BX.itemName(x) end
                    table.sort(need)
                    o.tip = J.partName(q.id) .. ": " .. pc(q.c) .. "|" .. T("IGUI_RNR_Ca_takes", table.concat(need, ", "))
                    bad[#bad + 1] = o
                end
            end
        end
    end
    if all == 0 then return nil end
    table.sort(bad, function(a, b) return a.c0 < b.c0 end)
    local col = rgb(CAR)
    local top = { bar("health", "carState", sum / math.max(1, all - #gone) / 100) }
    local eng = num(v, "getEngineQuality")
    if eng then top[#top + 1] = bar("gear", "engine", eng / 100) end
    local bat = num(v, "getBatteryCharge")
    if bat then top[#top + 1] = bar("energy", "battery", bat) end
    local fuel = num(v, "getRemainingFuelPercentage")
    if fuel then top[#top + 1] = bar("fire", "fuel", fuel / 100) end
    if plates > 0 then top[#top + 1] = tile("shield", "plates", tostring(plates), { c = COL.good }) end
    local zones = { zone("car", "car", top, { col = col }) }
    local function cut(list) local out = {}; for i = 1, math.min(12, #list) do out[i] = list[i] end return out end
    if #bad > 0 then zones[#zones + 1] = zone("tool", "carBad", cut(bad), { col = col, right = tostring(#bad), tip = T("IGUI_RNR_Z_carBad_t"), tw = 58, th = 58 }) end
    if #gone > 0 then zones[#zones + 1] = zone("ban", "carGone", cut(gone), { col = col, right = tostring(#gone), tw = 46, th = 46 }) end
    return { title = C.abilityName(CAR), zones = zones, w = 480, col = col }
end

-- ------------------------------------------------------------------ a generator
local POWER = "auto_electrician.electrical_diagnosis"
function TH.generator(p, o)
    local note = M.has(o) or {}
    local fuel, cond = num(o, "getFuel") or 0, num(o, "getCondition") or 0
    local top = num(o, "getMaxFuel") or 10
    local on = call(o, "isActivated") == true
    local col = rgb(POWER)
    local use = tonumber(tostring(call(o, "getTotalPowerUsingString") or ""):match("[%d%.]+"))
    local list = {
        tile("energy", "running", "", { badge = on and "yes" or "no", say = T(on and "IGUI_RNR_Ca_on" or "IGUI_RNR_Ca_off") }),
        bar("fire", "fuel", fuel / math.max(1, top), { say = r1(fuel) .. " / " .. r0(top) }),
        bar("shield", "condition", cond / 100),
        use and tile("gauge", "using", string.format("%.2f", use), { help = "using_t" }) or tile("gauge", "using", "?", { help = "using_t" }),
    }
    if on and use and use > 0 then list[#list + 1] = tile("clock", "lasts", r0(fuel / use), { say = T("IGUI_RNR_Ca_hours", r0(fuel / use)), help = "lasts_t" }) end
    if note.save then list[#list + 1] = tile("crown", "tuned", "", { badge = "yes", say = tostring(note.by), help = "tuned_t" }) end
    if (note.back or 0) > 0 then list[#list + 1] = tile("energy", "backup", r1(note.back), { bar = share(note.back / K.Engineer.PER), help = "backup_t" }) end
    if note.grid then list[#list + 1] = tile("warn", "grid", "", { say = tostring(note.by) }) end
    local zones = { zone("energy", "power", list, { col = col }) }
    local items = call(o, "getItemsPowered")
    local uses = {}
    for i = 0, math.min(12, num(items, "size") or 0) - 1 do uses[#uses + 1] = { ic = "bulb", tip = tostring(items:get(i)):gsub("<[^>]*>", "") } end
    if #uses > 0 then zones[2] = zone("bulb", "powered", uses, { col = col, tw = 46, th = 46 }) end
    return { title = C.abilityName(POWER), zones = zones, w = 460, col = col }
end

-- ------------------------------------------------------------------ electronics: what comes out (from the game's own recipes)
local CIRCUIT = "lighting_artisan.circuit_check"
TH.DEVICES = N.set({ "CDplayer", "HomeAlarm", "Remote", "Speaker", "TvAntique", "TvWideScreen", "TvBlack", "RadioRed", "RadioBlack", "WalkieTalkie1", "WalkieTalkie2", "WalkieTalkie3", "WalkieTalkie4", "WalkieTalkie5", "ManPackRadio", "HamRadio1", "HamRadio2", "WalkieTalkieMakeShift", "HamRadioMakeShift", "RadioMakeShift" })
TH.OUT = { ["Base.PowerBar"] = { "Base.ElectricWire" }, ["Base.Lighter_Battery"] = { "Base.Battery", "Base.ElectricWire" }, ["Base.HomeAlarm"] = { "Base.ElectronicsScrap", "Base.MotionSensor" } }
function TH.takesApart(it, t)
    if TH.OUT[t] then return TH.OUT[t] end
    if TH.DEVICES[t] then return { "Base.ElectronicsScrap" } end
    if ItemTag and ItemTag.get and ResourceLocation and ResourceLocation.of then
        for _, tag in ipairs({ "base:miscelectronic", "base:digital", "base:camera", "base:flashlight" }) do
            local ok, has = pcall(function() return it:hasTag(ItemTag.get(ResourceLocation.of(tag))) end)
            if ok and has == true then return { "Base.ElectronicsScrap" } end
        end
    end
    return nil
end
function TH.circuit(p, it, t)
    local list, out = TH.takesApart(it, t), {}
    if not list then return nil end
    for _, x in ipairs(list) do out[#out + 1] = thing(x, "1", { say = "1" }) end
    if K.has(p, "lighting_artisan.part_extraction") then out[#out + 1] = thing("Base.ElectronicsScrap", pc(K.capped("Yield", K.Electronics.MORE) * 100), { badge = "more", say = T("IGUI_RNR_Ca_moreParts") }) end
    out[#out + 1] = tile("tool", "driver", "", { badge = N.has(p, M.TOOLS.screwdriver) and "yes" or "no", say = T(N.has(p, M.TOOLS.screwdriver) and "IGUI_RNR_Ca_have" or "IGUI_RNR_Ca_no") })
    return { title = N.name(it), zones = { zone("energy", "circuit", out, { col = rgb(CIRCUIT) }) }, w = 420, col = rgb(CIRCUIT) }
end

-- ------------------------------------------------------------------ clay and jars
local CLAY = "vessel_artisan.clay_check"
function TH.isClay(it, t) return t == K.Potter.JAR or t:find("^Base%.Clay") ~= nil or t:find("^Base%.Ceramic") ~= nil end
function TH.clay(p, it, t)
    local J, list = K.Potter, {}
    local md = call(it, "getModData") or {}
    list[1] = thing(t, "", { ic = "jar" })
    local raw = t == "Base.Clay" or t == "Base.Claybag"
    if raw then
        local n = 0
        for _, x in ipairs(N.find(p, N.set({ "Clay" }))) do n = n + 1 end
        list[#list + 1] = tile("jar", "clayHave", tostring(n), { help = "clayHave_t" })
        list[#list + 1] = tile("wall", "clayBricks", tostring(n), { help = "clayBricks_t" })
    else
        local unfired = t:find("Unfired", 1, true) ~= nil
        list[#list + 1] = tile("fire", "fired", "", { badge = unfired and "no" or "yes", say = T(unfired and "IGUI_RNR_Ca_no" or "IGUI_RNR_Ca_yes"), help = unfired and "fired_t" or nil })
        local f = J.vessel(it, t)
        local cap = f and num(f, "getCapacity")
        if cap then
            list[#list + 1] = tile("water", "holds", r1(cap), { say = T("IGUI_RNR_Ca_litres", string.format("%.2f", cap)), bar = share((num(f, "getAmount") or 0) / math.max(0.01, cap)), bc = COL.extra, c = md.RNR_glaze and COL.good or nil })
            list[#list + 1] = tile("shield", "glazed", "", { badge = md.RNR_glaze and "yes" or "no", say = T(md.RNR_glaze and "IGUI_RNR_Ca_yes" or "IGUI_RNR_Ca_no") })
        end
    end
    if t == J.JAR then
        local foods = J.food(it)
        list[#list + 1] = tile("meat", "inJar", tostring(#foods))
        list[#list + 1] = tile("clock", "slower", pc((md.RNR_seal and J.SLOWEST or J.SLOW) * 100), { help = "slower_t", c = COL.good })
        list[#list + 1] = tile(md.RNR_seal and "crown" or "lock", "sealed", "", { badge = md.RNR_seal and "yes" or "no", say = T(md.RNR_seal and "IGUI_RNR_Ca_yes" or "IGUI_RNR_Ca_no"), help = "sealed_t" })
    end
    return { title = N.name(it), zones = { zone("jar", "clay", list, { col = rgb(CLAY) }) }, w = 420, col = rgb(CLAY) }
end

-- ------------------------------------------------------------------ what your bricks and mortar are enough for
local COUNT = "kiln_builder.material_estimate"
TH.BRICKS = N.set({ "ClayBrick", "ClayBrickUnfired", "StoneBlock", "Stone2", "FlatStone", "Limestone", "Quicklime", "ConcretePowder", "BucketConcreteFull", "BucketPlasterFull", "BucketClayCement", "BucketCarvedClayCement", "BucketCarvedConcreteFull", "BucketCarvedPlasterFull", "MasonsTrowel", "MasonsTrowel_Wood", "RNR_FireBrick" })
-- the game's own list of what can be built, with Masonry in it: how often have I got it?
function TH.walls(p)
    local out = {}
    if not BuildLogic or not BuildLogic.new then return out end
    local have = {}
    N.walk(p, function(it, t)
        have[t] = have[t] or { n = 0, uses = 0 }
        have[t].n = have[t].n + 1
        have[t].uses = have[t].uses + (instanceof(it, "DrainableComboItem") and num(it, "getCurrentUses") or 1)
    end)
    local ok, err = pcall(function()
        local list = BuildLogic.new(p, nil, nil):getAllBuildableRecipes()
        for i = 0, list:size() - 1 do
            local r = list:get(i)
            local recipe = r.getCraftRecipe and r:getCraftRecipe() or r
            if M.wants(recipe, "Masonry") then
                local ins, times, needs = recipe:getInputs(), 99, {}
                for j = 0, ins:size() - 1 do
                    local q = ins:get(j)
                    if call(q, "isKeep") ~= true then
                        local all, first, items = 0, nil, q:getPossibleInputItems()
                        local count = call(q, "isItemCount") == true
                        local want = count and num(q, "getIntAmount") or num(q, "getAmount") or 1
                        for m = 0, items:size() - 1 do
                            local t = tostring(items:get(m):getFullName())
                            first = first or t
                            if have[t] then all = all + (count and have[t].n or have[t].uses) end
                        end
                        if want > 0 and first then
                            times = math.min(times, math.floor(all / want))
                            needs[#needs + 1] = r0(want) .. " " .. BX.itemName(first)
                        end
                    end
                end
                if #needs > 0 then out[#out + 1] = { name = tostring(call(recipe, "getTranslationName") or call(recipe, "getName")), n = times, needs = needs } end
            end
        end
    end)
    if not ok then K.logOnce("walls", "Things", "the build list could not be read: %s", tostring(err)) end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    return out
end
function TH.estimate(p)
    local list, n = {}, {}
    N.walk(p, function(it, t) if TH.BRICKS[t] then n[t] = (n[t] or 0) + (instanceof(it, "DrainableComboItem") and num(it, "getCurrentUses") or 1) end end)
    for _, t in ipairs(FX.keys(n)) do list[#list + 1] = thing(t, r0(n[t]), { say = r0(n[t]) }) end
    table.sort(list, function(a, b) return a.tip < b.tip end)
    local col = rgb(COUNT)
    local zones = { zone("bag", "carried", list, { col = col }) }
    local walls = {}
    for i, q in ipairs(TH.walls(p)) do
        if i <= 10 then walls[i] = { ic = "wall", v = tostring(q.n), c = q.n > 0 and COL.good or COL.dim, dim = q.n == 0, tip = q.name .. ": " .. q.n .. "|" .. T("IGUI_RNR_Ca_takes", table.concat(q.needs, ", ")) } end
    end
    if #walls > 0 then zones[2] = zone("wall", "enough", walls, { col = col, tip = T("IGUI_RNR_Z_enough_t") }) end
    return { title = C.abilityName(COUNT), zones = zones, w = 460, col = col }
end

-- ------------------------------------------------------------------ the right-click entries
local function try(what, context, world, make)
    local ok, d = pcall(make)
    if not ok then return K.logOnce("card:" .. what, "Things", "the card %s FAILED: %s", what, tostring(d)) end
    if d then LK.option(context, T("IGUI_RNR_Co_" .. what), d.title, d, world) end
end
function TH.world(context, p, objects)
    local done = {}
    for _, o in ipairs(objects or {}) do
        if not done.gen and K.has(p, POWER) and K.Engineer.isGen(o) then
            done.gen = true
            try("generator", context, true, function() return TH.generator(p, o) end)
        end
        if not done.thing and (K.has(p, WORTH) or K.has(p, SITE)) and not K.Engineer.isGen(o) then
            local ok, d = pcall(TH.structure, p, o)
            if ok and d then done.thing = true; try("structure", context, true, function() return d end)
            elseif not ok then K.logOnce("card:structure", "Things", "a structure could not be read: %s", tostring(d)) end
        end
    end
    local v = K.has(p, CAR) and M.vehicle(p)
    if v then try("car", context, true, function() return TH.car(p, v) end) end
    if K.Bench then
        K.Bench.world(context, p, objects)
        if K.has(p, "bodywork_mechanic.body_plates") and M.vehicle(p) then K.Bench.option(context, "bodywork_mechanic.body_plates", nil, true) end
    end
end
function TH.item(context, p, it, t)
    if K.has(p, TOOL) then try("tool", context, false, function() return TH.tool(p, it, t) end) end
    if (K.has(p, EDGE) or K.has(p, ARMS)) and instanceof(it, "HandWeapon") and (K.has(p, ARMS) or M.sharp(it)) then try("weapon", context, false, function() return TH.weapon(p, it) end) end
    local metal = K.has(p, METAL) and TH.metalOf(t)
    if metal then try("metal", context, false, function() return TH.metal(p, it, t, metal) end) end
    if K.has(p, CIRCUIT) then try("circuit", context, false, function() return TH.circuit(p, it, t) end) end
    if K.has(p, CLAY) and TH.isClay(it, t) then try("clay", context, false, function() return TH.clay(p, it, t) end) end
    if K.has(p, COUNT) and TH.BRICKS[t] then try("estimate", context, false, function() return TH.estimate(p) end) end
    if K.has(p, "lighting_artisan.sensor_assembly") then CD.thing(context, it, t, K.Electronics.ITEM, "IGUI_RNR_Msg_sensorUse", "IGUI_RNR_Msg_sensorUse_t", "sensorSet") end
end

-- ------------------------------------------------------------------ lines on the screen
-- 15 Spear Reach: the nearest zombie in front against the spear's own reach
HU.add("spear_maker.spear_reach", 3, function(p)
    if not FX.holds(p, "SPEAR") then return nil end
    local J = K.Spearman
    local far = J.reach(call(p, "getPrimaryHandItem"))
    local reach = r1(far)
    for _, q in ipairs(FX.zombies(p, far + 4)) do
        if q.front > 0.5 and call(p, "CanSee", q.z) then
            local best, ok, d = q.d >= far * J.FAR and q.d <= far, q.d <= far, r1(q.d)
            return d .. " / " .. reach, best and COL.good or ok and COL.gold or COL.text, { "spear", best and "yes" or ok and "aim" or "wait" }, T(best and "IGUI_RNR_Hud_spearBest" or ok and "IGUI_RNR_Hud_spearNear" or "IGUI_RNR_Hud_spearFar", d, reach)
        end
    end
    return nil
end)
-- 29 Surveillance Network: way and number per sensor
HU.add("lighting_artisan.surveillance_network", 2, function(p)
    if not K.runs(p, "lighting_artisan.surveillance_network") then return nil end
    local net = TH.net or {}
    if net.none then return "", COL.bad, { "ban" }, T("IGUI_RNR_Why_noRadio") end
    local s, ics, tips, all = {}, { "eye" }, {}, 0
    for _, q in ipairs(net.list or {}) do
        local n = tonumber(q.n) or -1
        local way = T("IGUI_RNR_Way_" .. tostring(q.way))
        s[#s + 1] = way .. " " .. (n < 0 and "?" or tostring(n))
        tips[#tips + 1] = way .. ": " .. (n < 0 and T("IGUI_RNR_Hud_netFar") or tostring(n))
        all = all + math.max(0, n)
    end
    if #s == 0 then return nil end
    return table.concat(s, "   "), all > 0 and COL.bad or COL.good, ics, T("IGUI_RNR_Hud_net") .. "|" .. table.concat(tips, "|")
end)

-- ------------------------------------------------------------------ what the server says about things you carry
local function mine(id) local it = N.byId(C.me(), id); return it, it and call(it, "getModData") end
C.H.wnote = function(args) local it, md = mine(args.id); if md and type(args.n) == "table" then md.RNR_w = args.n end end
C.H.kit = function(args) local it, md = mine(args.id); if md then md.RNR_kit = tonumber(args.n) end end
C.H.seal = function(args) local it, md = mine(args.id); if md then md.RNR_seal = args.word end end
C.H.glaze = function(args)
    local it, md = mine(args.id)
    if not md then return end
    md.RNR_glaze = tonumber(args.was)
    local f = K.Potter.vessel(it)
    if f and tonumber(args.now) then call(f, "setCapacity", tonumber(args.now)) end
end
C.H.net = function(args) TH.net = args; HU.at = 0 end
C.H.blast = function(args) K.Contractor.area = args.x and args or nil end

-- the sleeper's own game asks how good a bed is
function TH.wrap()
    local W = ISWorldObjectContextMenu
    if TH.wrapped or type(W) ~= "table" or type(W.getBedQuality) ~= "function" then return end
    TH.wrapped = true
    local orig = W.getBedQuality
    W.getBedQuality = function(p, bed, ...)
        local was = orig(p, bed, ...)
        local ok, now = pcall(K.Furniture.quality, bed, was)
        return ok and now or was
    end
    LOG("the quality of beds is watched")
end
if Events and Events.OnGameStart then Events.OnGameStart.Add(TH.wrap) end
LOG("cards of things are ready")

return TH
