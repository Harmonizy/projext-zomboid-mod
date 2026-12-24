--============================================================================
-- HARMONIE - ROCK N ROLE 1.1.0: 18 Traditional Healer (Foraging + First Aid)
--
--   Herbal Knowledge       herbs are found 20 percent better, all herbs are
--                          known, right-click a herb: what it is for
--   Traditional Diagnosis  a report about a willing person (or oneself)
--   Herbal Formulation     the herb table (client/RNR_Herbs.lua): one effect
--   Therapeutic Treatment  massage: 30 percent off every stiff muscle, once
--                          per 12 game hours and person
--   Grandmaster of Herbs   ULTIMATE: the same table for one remedy with up to
--                          three effects, made for one named person, with a
--                          name of your own; the cooldown starts when it is made
--
-- A remedy is a real item (Base.RNR_HerbRemedy, a drink). What it does is
-- written on the item by the server when it is made and read by the server
-- when it is drunk; the client only sends which effects and how well the
-- small game went (0 .. 1, not before it can have been played).
--============================================================================

require "HARMONIE_RNR/RNR_Effects"
pcall(require, "Foraging/forageSystem")
pcall(require, "TimedActions/ISEatFoodAction")
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
K.Healer = K.Healer or {}
local J = K.Healer
local function LOG(fmt, ...) K.log("Healer", fmt, ...) end
J.ITEM = "Base.RNR_HerbRemedy"
J.NEED = 2                 -- herbs per effect
J.REACH = 2.5
J.MASSAGE, J.MASSAGE_HOURS, J.MASSAGE_SEC = 0.30, 12, 6
J.AGAIN_HOURS = 2          -- the same effect sooner than this helps a quarter
J.GAME_SEC = 3             -- the small game cannot be over before
J.FIND = 1.20
J.MORTARS = { "Base.MortarPestle", "Base.CeramicMortarandPestle" }
-- every effect uses the plant that the game itself uses for it
J.EFFECTS = {
    { id = "pain", herbs = { "Base.BlackSage", "Base.BlackSageDried" } },
    { id = "muscle", herbs = { "Base.Comfrey", "Base.ComfreyDried" } },
    { id = "cold", herbs = { "Base.CommonMallow", "Base.CommonMallowDried" } },
    { id = "stomach", herbs = { "Base.LemonGrass" } },
    { id = "energy", herbs = { "Base.Ginseng" } },
    { id = "calm", herbs = { "Base.Chamomile", "Base.ChamomileDried" } },
}
J.BY, J.HERB = {}, {}
for _, x in ipairs(J.EFFECTS) do
    J.BY[x.id] = x
    for _, t in ipairs(x.herbs) do J.HERB[t] = x.id end
end
-- how well the small game went -> the word and the strength
J.WORDS = { { "poor", 0, 0.6 }, { "fair", 0.35, 0.8 }, { "good", 0.60, 1.0 }, { "fine", 0.85, 1.25 } }
function J.wordOf(score)
    local w = J.WORDS[1]
    for _, x in ipairs(J.WORDS) do if score >= x[2] then w = x end end
    return w[1], w[3]
end

FX.def("traditional_healer.herbal_knowledge", { learn = { "Herbalist" } })
FX.def("traditional_healer.herbal_formulation", { window = "herbs" })

-- ------------------------------------------------------------------ finding herbs
local HERB_CATS = { MedicinalPlants = true, WildPlants = true, WildHerbs = true }
function J.wrapForage(why)
    if J.forage or type(forageSystem) ~= "table" or type(forageSystem.getCategoryBonus) ~= "function" then return end
    J.forage = true
    local orig = forageSystem.getCategoryBonus
    forageSystem.getCategoryBonus = function(character, cat, ...)
        local v = orig(character, cat, ...)
        if type(cat) == "table" and HERB_CATS[cat.name] and tonumber(v) and K.has(character, "traditional_healer.herbal_knowledge") then return v * J.FIND end
        return v
    end
    LOG("foraging is watched (%s)", why)
end

-- ------------------------------------------------------------------ diagnosis
-- a value -> 0 none, 1 a little, 2 clear, 3 strong
local function grade(v, a, b, c)
    v = tonumber(v) or 0
    return v >= c and 3 or (v >= b and 2 or (v >= a and 1 or 0))
end
local TONE = { [0] = "good", "text", "gold", "bad" }
function J.diagnose(target)
    local rows, worst = {}, { earth = 0, water = 0, wind = 0, fire = 0 }
    local st = function(n) return FX.stat(target, n) or 0 end
    local function add(el, key, g, help)
        worst[el] = math.max(worst[el], g)
        rows[#rows + 1] = { el = el, key = "IGUI_RNR_Dg_" .. key, b = { "IGUI_RNR_Dg_g" .. g }, tone = TONE[g], tip = g > 0 and help and "IGUI_RNR_Dh_" .. help or nil }
    end
    -- earth: the body
    add("earth", "pain", grade(st("PAIN"), 5, 25, 55), "pain")
    local stiff = {}
    for i, part in ipairs(FX.parts(target)) do
        local v = tonumber(call(part, "getStiffness")) or 0
        if v >= 5 then stiff[#stiff + 1] = { i = i - 1, v = v } end
    end
    table.sort(stiff, function(a, b) return a.v > b.v end)
    add("earth", "stiff", stiff[1] and grade(stiff[1].v, 5, 25, 50) or 0, "muscle")
    for i = 1, math.min(4, #stiff) do
        rows[#rows + 1] = { el = "earth", key = "IGUI_RNR_Dg_part", a = { "part:" .. stiff[i].i }, b = { "IGUI_RNR_Dg_g" .. grade(stiff[i].v, 5, 25, 50) }, tone = "dim" }
    end
    -- water: what goes in
    add("water", "thirst", grade(st("THIRST"), 0.12, 0.25, 0.70), "drink")
    add("water", "hunger", grade(st("HUNGER"), 0.15, 0.25, 0.45), "eat")
    add("water", "stomach", grade(st("FOOD_SICKNESS"), 5, 25, 60), "stomach")
    -- wind: breath and mind
    add("wind", "breath", grade(1 - st("ENDURANCE"), 0.25, 0.5, 0.75), "rest")
    add("wind", "stress", grade(st("STRESS"), 0.25, 0.5, 0.75), "calm")
    add("wind", "mood", grade(math.max(st("UNHAPPINESS"), st("BOREDOM")), 20, 45, 70), "calm")
    -- fire: warmth and strength
    add("fire", "tired", grade(st("FATIGUE"), 0.30, 0.60, 0.80), "sleep")
    local bd = call(target, "getBodyDamage")
    add("fire", "cold", call(bd, "isHasACold") and grade(call(bd, "getColdStrength"), 1, 30, 60) or 0, "cold")
    local t = FX.stat(target, "TEMPERATURE") or 37
    add("fire", "heat", grade(math.abs(t - 37), 0.6, 1.2, 2), t < 37 and "warm" or "cool")
    return rows, worst
end
FX.def("traditional_healer.traditional_diagnosis", {
    cd = 30, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            local rows, worst = J.diagnose(target)
            K.toClient(p, "report", { title = "IGUI_RNR_A_traditional_healer_traditional_diagnosis", sub = "IGUI_RNR_Dg_sub", subA = { K.nameOf(target) }, rows = rows, elements = worst, foot = "IGUI_RNR_Dg_foot" })
            return true
        end)
    end,
})

-- ------------------------------------------------------------------ massage
FX.def("traditional_healer.therapeutic_treatment", {
    cd = 60, dur = J.MASSAGE_SEC, person = J.REACH,
    use = function(p, e, args, abId)
        return FX.person(p, e, args, abId, J.REACH, function(_, _, target)
            local te = S.ensure(target, "massage")
            local wait = J.MASSAGE_HOURS - (K.worldHours() - (tonumber(te.treated) or -999))
            if wait > 0 then return false, "IGUI_RNR_Why_treated", math.ceil(wait) end
            local stiff = 0
            for _, part in ipairs(FX.parts(target)) do stiff = math.max(stiff, tonumber(call(part, "getStiffness")) or 0) end
            if stiff < 1 then return false, "IGUI_RNR_Why_notStiff" end
            FX.start(p, abId)
            FX.after(J.MASSAGE_SEC, function()
                if call(target, "isDead") or call(p, "isDead") then return end
                if target ~= p and FX.dist(p, target) > J.REACH + 0.5 then
                    FX.tell(p, "IGUI_RNR_Msg_massageLeft", nil, nil, true)
                    if e.cd then e.cd[abId] = nil end
                    return FX.pushTimes(p, e)
                end
                local n = FX.ease(target, J.MASSAGE)
                te.treated = K.worldHours()
                FX.tell(p, "IGUI_RNR_Msg_massage", tostring(n))
                if target ~= p then FX.tell(target, "IGUI_RNR_Msg_massaged", K.nameOf(p)) end
                LOG("%s massaged %s: %d body part(s) eased", K.nameOf(p), K.nameOf(target), n)
            end)
            return true, "IGUI_RNR_Msg_massageStart", J.MASSAGE_SEC
        end)
    end,
})

-- ------------------------------------------------------------------ the herb table
local GRAND = "traditional_healer.grandmaster_of_herbs"
FX.def(GRAND, {
    window = "herbs", cd = 900,
    use = function(p)
        K.toClient(p, "herbs", {})
        return nil         -- S.herbMake starts the cooldown
    end,
})
-- the ultimate is in its slot and ready (both sides)
function J.masterReady(p)
    if not K.has(p, GRAND) then return false end
    if K.authority() then
        local e = S.entry(p)
        return e ~= nil and e.eq[K.ULT] == GRAND and FX.left(e, GRAND) <= 0
    end
    local C = K.Client
    return C.st.eq[K.ULT] == GRAND and C.ultHeld() <= 0
end
-- how many effects may this character put into one remedy?
function J.maxEffects(p)
    if J.masterReady(p) then return 3 end
    return K.has(p, "traditional_healer.herbal_formulation") and 1 or 0
end
-- usable herbs carried (bags too): { [effect] = { items } }, mortar?
function J.carried(p)
    local out, mortar = {}, false
    local isMortar = {}
    for _, t in ipairs(J.MORTARS) do isMortar[t] = true end
    local function walk(inv, depth)
        local list = call(inv, "getItems")
        for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
            local it = list:get(i)
            local t = tostring(call(it, "getFullType"))
            local fx = J.HERB[t]
            if fx then
                if not call(it, "isRotten") then
                    out[fx] = out[fx] or {}
                    table.insert(out[fx], it)
                end
            elseif isMortar[t] then mortar = true
            elseif depth < 3 and instanceof(it, "InventoryContainer") then walk(call(it, "getInventory"), depth + 1) end
        end
    end
    walk(call(p, "getInventory"), 0)
    return out, mortar
end
local function clean(s, max)
    s = tostring(s or ""):gsub("[%c%%<>|]", "")
    if #s > max then return "" end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
J.began = J.began or {}
S.H.herbBegin = function(p, e, args) J.began[S.key(p)] = K.nowMs() end
-- { fx = { ids }, score = 0..1, who = name or nil, name = text or nil }
S.H.herbMake = function(p, e, args)
    local function no(key, a1)
        LOG("%s: no remedy (%s)", S.key(p), key)
        K.toClient(p, "herbMade", { ok = false })
        return FX.tell(p, key, a1, nil, true)
    end
    local max = J.maxEffects(p)
    if max == 0 then return no("IGUI_RNR_Why_notOpen") end
    local at = J.began[S.key(p)]
    J.began[S.key(p)] = nil
    if not at or K.nowMs() - at < J.GAME_SEC * 1000 or K.nowMs() - at > 300000 then return no("IGUI_RNR_Why_herbTime") end
    local list, seen = {}, {}
    for i = 1, 3 do
        local id = type(args.fx) == "table" and args.fx[i]
        if id and J.BY[id] and not seen[id] then seen[id] = true; list[#list + 1] = id end
    end
    if #list == 0 or #list > max then return no("IGUI_RNR_Why_herbPick") end
    local have, mortar = J.carried(p)
    if not mortar then return no("IGUI_RNR_Why_mortar") end
    for _, id in ipairs(list) do if #(have[id] or {}) < J.NEED then return no("IGUI_RNR_Why_herbs") end end
    local item = instanceItem and instanceItem(J.ITEM)
    if not item then return no("IGUI_RNR_Why_herbItem") end
    for _, id in ipairs(list) do
        for n = 1, J.NEED do
            local it = have[id][n]
            local box = call(it, "getContainer") or call(p, "getInventory")
            call(box, "Remove", it)
            if isServer and isServer() and sendRemoveItemFromContainer then pcall(sendRemoveItemFromContainer, box, it) end
        end
    end
    local score = math.max(0, math.min(1, tonumber(args.score) or 0))
    local word, power = J.wordOf(score)
    local master = max == 3 and (#list > 1 or (args.who and args.who ~= "") or (args.name and args.name ~= ""))
    if master then
        FX.startCd(e, GRAND)
        FX.pushTimes(p, e)
        LOG("%s used %s", S.key(p), GRAND)
    end
    local md = call(item, "getModData")
    md.RNR_fx, md.RNR_q, md.RNR_word, md.RNR_by = table.concat(list, ";"), power, word, K.nameOf(p)
    if master and args.who and args.who ~= "" then md.RNR_for = clean(args.who, 60) end
    local name = master and clean(args.name, 200) or ""
    if name ~= "" then
        call(item, "setName", name)
        call(item, "setCustomName", true)
    end
    local inv = call(p, "getInventory")
    call(inv, "AddItem", item)
    if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, item) end
    LOG("%s made a remedy: %s, %s (%.2f)%s", S.key(p), md.RNR_fx, word, score, md.RNR_for and " for " .. md.RNR_for or "")
    K.toClient(p, "herbMade", { ok = true, word = word, fx = list })
end

-- ------------------------------------------------------------------ drinking it
J.DO = {
    pain = function(p, m)
        call(p, "PainMeds", 0.45 * m)
        FX.stats(p, { PAIN = -20 * m })
    end,
    muscle = function(p, m) FX.ease(p, math.min(0.6, 0.30 * m)) end,
    cold = function(p, m)
        local bd = call(p, "getBodyDamage")
        local v = tonumber(call(bd, "getColdStrength")) or 0
        if v > 0 then call(bd, "setColdStrength", math.max(0, v - 35 * m)) end
    end,
    stomach = function(p, m) FX.stats(p, { FOOD_SICKNESS = -35 * m }) end,
    energy = function(p, m) FX.stats(p, { ENDURANCE = 0.35 * m, FATIGUE = -0.10 * m }) end,
    calm = function(p, m) FX.stats(p, { STRESS = -0.35 * m, PANIC = -40 * m, UNHAPPINESS = -12 * m }) end,
}
-- the strength for this person: { fx ids }, multiplier
function J.power(md, user)
    local list = {}
    for id in tostring(md and md.RNR_fx or ""):gmatch("[^;]+") do if J.BY[id] then list[#list + 1] = id end end
    local m = tonumber(md and md.RNR_q) or 1
    if md and md.RNR_for then m = m * (md.RNR_for == user and 1.25 or 0.5) end
    return list, math.max(0, math.min(1.6, m))
end
-- the item's OnEat (RNR_items.txt): the game calls it on both sides
function HARMONIE_RNR_OnDrink(food, character, percent)
    if not K.authority() or not K.isPlayer(character) then return end
    J.did = food
    local ok, err = pcall(function()
        local e = S.ensure(character, "remedy")
        local list, m = J.power(call(food, "getModData"), K.nameOf(character))
        local part = math.max(0, math.min(1, tonumber(percent) or 1))
        e.drunk = e.drunk or {}
        for _, id in ipairs(list) do
            local soon = K.worldHours() - (tonumber(e.drunk[id]) or -999) < J.AGAIN_HOURS
            J.DO[id](character, m * part * (soon and 0.25 or 1))
            e.drunk[id] = K.worldHours()
        end
        if isServer and isServer() and sendPlayerEffects then pcall(sendPlayerEffects, character) end
        LOG("%s drank a remedy (%s) at %.2f", S.key(character), table.concat(list, ", "), m * part)
        FX.tell(character, "IGUI_RNR_Msg_drank", tostring(math.floor(m * part * 100 + 0.5)))
    end)
    if not ok then K.logOnce("drink", "Healer", "drinking a remedy FAILED: %s", tostring(err)) end
end
-- the game's own eating action, in case the item's OnEat did not come
function J.wrapEat(why)
    local A = ISEatFoodAction
    if J.eat or type(A) ~= "table" or type(A.complete) ~= "function" then return end
    J.eat = true
    local orig = A.complete
    A.complete = function(self, ...)
        local it = self.item
        if not K.authority() or tostring(call(it, "getFullType")) ~= J.ITEM then return orig(self, ...) end
        J.did = nil
        local r = orig(self, ...)
        local by = J.did == it and "the item's OnEat" or "the eating action"
        if J.did ~= it then HARMONIE_RNR_OnDrink(it, self.character, self.percentage) end
        K.logOnce("drankby", "Healer", "a remedy works through %s", by)
        return r
    end
    LOG("drinking is watched (%s)", why)
end

-- herbs and a mortar to try it with
S.ADMIN.herbs = function(p)
    local inv = call(p, "getInventory")
    local function give(t)
        local it = instanceItem and instanceItem(t)
        if not it then return LOG("the game has no item %s", t) end
        call(inv, "AddItem", it)
        if isServer and isServer() and sendAddItemToContainer then pcall(sendAddItemToContainer, inv, it) end
    end
    give(J.MORTARS[1])
    for _, x in ipairs(J.EFFECTS) do for _ = 1, 4 do give(x.herbs[1]) end end
    return true
end

J.wrapForage("loading")
J.wrapEat("loading")
if Events then
    local function all(why) J.wrapForage(why); J.wrapEat(why) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() all("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() all("server started") end) end
end

return J
