--[[
    HARMONIE - Home Medic : surgery system core (shared: client + server)

    * Sources   -- supplies are found on the doctor (bags too), on the floor
                   and in any container within S.REACH tiles (request: "การใช้
                   อุปกรณ์หรือวัตถุดิบให้สามารถดูบนพื้นหรือในกล่องรอบตัวและใน
                   inventory ได้"). Containers: the whole room (HM_Reach, 0.33.12);
                   loose floor items: S.REACH tiles. The server consumes from
                   wherever they are.
    * Unlocks   -- a procedure needs First Aid at its tier and, if it lists
                   diseases, EHR knowledge of one of them.
    * Indication-- what the operation would treat on this body part.
    * Readiness -- one row per check (indication, skill, each supply,
                   asepsis, anesthesia, blood, distance, cooldown) for the
                   "pre-op" window; the server runs the same checks again.
    * Quality   -- step scores (0..1 from the minigames) x tool quality.
    Pure data / questions only; changes happen in server/HARMONIEHomeMedic/HM_SurgeryServer.lua.
]]--

require "HARMONIEHomeMedic/HM_Text"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryData"
require "HARMONIEHomeMedic/Surgery/HM_SurgicalState"

local S = HM_Surgery

-- ---------------------------------------------------------------- text
function S.T(key, fallback, ...)
    return HM_Text("UI_HomeMedic_Surg_" .. key, fallback or key, ...)
end

local function now() return getGameTime and getGameTime():getWorldAgeHours() or 0 end

local function call(obj, method, ...)
    if not obj or not obj[method] then return nil end
    local ok, v = pcall(obj[method], obj, ...)
    if ok then return v end
    return nil
end

-- ---------------------------------------------------------------- text wrap (client)
-- Wraps at spaces, and inside a "word" wider than the line at character
-- boundaries -- Thai writes whole sentences without spaces.
-- Honours "\n" and EHR's "<LINE>". -> list of lines
--
-- Kahlua strings are Java strings: there string.byte returns the UTF-16
-- code (a Thai letter is ONE char, code ~3600), while plain Lua sees the
-- UTF-8 bytes (three). Byte-class patterns like "[\194-\244][\128-\191]*"
-- never match in Kahlua, so a "drop the last char" gsub would not shorten
-- the text and a truncation loop would never end (game freeze). These
-- helpers work in both.

-- length of the character starting at i
local function charLen(s, i)
    local b = s:byte(i)
    if not b or b < 192 or b > 247 then return 1 end
    local n = b >= 240 and 4 or (b >= 224 and 3 or 2)
    for k = 1, n - 1 do
        local c = s:byte(i + k)
        if not c or c < 128 or c > 191 then return 1 end
    end
    return n
end

-- the text without its last character; always shorter (never loops)
function S.dropLast(text)
    text = tostring(text or "")
    local len = #text
    if len <= 1 then return "" end
    local cut = len
    while cut > 1 do
        local b = text:byte(cut)
        if not b or b < 128 or b >= 192 then break end
        cut = cut - 1
    end
    if cut < len and charLen(text, cut) ~= len - cut + 1 then cut = len end
    return text:sub(1, cut - 1)
end

-- text cut to maxW pixels with "..." (measure(text) -> width)
function S.fitText(text, maxW, measure, suffix)
    text = tostring(text or "")
    suffix = suffix or "..."
    if measure(text) <= maxW then return text end
    local guard = #text + 1
    while #text > 0 and guard > 0 and measure(text .. suffix) > maxW do
        text = S.dropLast(text)
        guard = guard - 1
    end
    return text .. suffix
end

local function codepoint(ch)
    local a, b, c = ch:byte(1, 3)
    if not a then return 0 end
    if a > 255 then return a end                       -- Kahlua: already a code
    if a >= 224 and a < 240 and b and c then
        return (a - 224) * 4096 + (b - 128) * 64 + (c - 128)
    end
    return a
end
-- Thai marks that sit on the previous letter (U+0E31, U+0E33-0E3A, U+0E47-0E4E)
local function attaches(ch)
    local cp = codepoint(ch)
    return cp == 0x0E31 or (cp >= 0x0E33 and cp <= 0x0E3A) or (cp >= 0x0E47 and cp <= 0x0E4E)
end
-- iterator over display clusters (a letter plus its marks)
function S.clusters(word)
    local list = {}
    local i, n = 1, #word
    while i <= n do
        local l = charLen(word, i)
        local ch = word:sub(i, i + l - 1)
        if #list > 0 and attaches(ch) then list[#list] = list[#list] .. ch else list[#list + 1] = ch end
        i = i + l
    end
    local k = 0
    return function() k = k + 1; return list[k] end
end

function S.wrap(text, width, font)
    local tm = getTextManager()
    local function w(t) return tm:MeasureStringX(font or UIFont.Small, t) end
    local lines = {}
    text = tostring(text or ""):gsub("<LINE>", "\n"):gsub("\r\n", "\n")
    for para in (text .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in para:gmatch("%S+") do
            local test = line == "" and word or (line .. " " .. word)
            if w(test) <= width then
                line = test
            else
                if line ~= "" then lines[#lines + 1] = line; line = "" end
                if w(word) <= width then
                    line = word
                else
                    for ch in S.clusters(word) do
                        if line ~= "" and w(line .. ch) > width then lines[#lines + 1] = line; line = ch
                        else line = line .. ch end
                    end
                end
            end
        end
        lines[#lines + 1] = line
    end
    while #lines > 0 and lines[#lines] == "" do lines[#lines] = nil end
    return lines
end

-- ---------------------------------------------------------------- sources
S.Sources = S.Sources or {}
local Src = S.Sources

local function collect(player)
    local conts, floor = {}, {}
    local seenC = {}
    if HM_Reach and HM_Reach.containers then
        -- the inventory + every box / floor bag in the same room (HM_Reach)
        for _, e in ipairs(HM_Reach.containers(player)) do
            seenC[e.c] = true
            conts[#conts + 1] = { c = e.c, where = e.where == "inv" and "inv" or "box" }
        end
    else
        local inv = call(player, "getInventory")
        if inv then seenC[inv] = true; conts[#conts + 1] = { c = inv, where = "inv" } end
    end
    local sq = call(player, "getCurrentSquare")
    local cell = getCell and getCell()
    if sq and cell and S.REACH > 0 then
        local x, y, z = sq:getX(), sq:getY(), sq:getZ()
        for dx = -S.REACH, S.REACH do
            for dy = -S.REACH, S.REACH do
                local s = cell:getGridSquare(x + dx, y + dy, z)
                if s then
                    local objs = s:getObjects()
                    for i = 0, objs:size() - 1 do
                        local o = objs:get(i)
                        local n = o and call(o, "getContainerCount") or 0
                        for k = 0, n - 1 do
                            local c = call(o, "getContainerByIndex", k)
                            if c and not seenC[c] then seenC[c] = true; conts[#conts + 1] = { c = c, where = "box" } end
                        end
                    end
                    local w = call(s, "getWorldObjects")
                    if w then
                        for i = 0, w:size() - 1 do
                            local it = call(w:get(i), "getItem")
                            if it then floor[#floor + 1] = it end
                        end
                    end
                end
            end
        end
    end
    return { conts = conts, floor = floor }
end

local cache = {}
function Src.get(player)
    local client = not (isServer and isServer())
    local t = getTimestampMs and getTimestampMs() or 0
    local c = client and cache[player]
    if c and t - c.at < 500 then return c.src end
    local src = collect(player)
    if client then cache[player] = { at = t, src = src } end
    return src
end
function Src.forget(player) if player then cache[player] = nil else cache = {} end end

-- every item: fn(item, where) -- bags inside containers too (3 deep); stop when fn returns true
function Src.each(src, fn)
    local function walk(cont, where, depth)
        local items = cont and call(cont, "getItems")
        if not items then return false end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if it then
                if fn(it, where) then return true end
                if depth < 3 and instanceof and instanceof(it, "InventoryContainer") then
                    if walk(it:getInventory(), where, depth + 1) then return true end
                end
            end
        end
        return false
    end
    for _, c in ipairs(src.conts) do
        if walk(c.c, c.where, 0) then return end
    end
    for _, it in ipairs(src.floor) do
        if fn(it, "floor") then return end
    end
end

-- ---------------------------------------------------------------- item tests
local function fullType(it) return call(it, "getFullType") or "" end
local function isBroken(it) return call(it, "isBroken") == true end

local function hasUses(it)
    if call(it, "IsDrainable") then
        local u = call(it, "getCurrentUsesFloat")
        if u ~= nil then return u > 0.001 end
        u = call(it, "getCurrentUses")
        if u ~= nil then return u > 0 end
    end
    return true
end

local function lowType(it) return (call(it, "getType") or ""):lower() end
local function has(it, word) return lowType(it):find(word, 1, true) ~= nil end

local MATCH = {
    scalpel = function(it) return has(it, "scalpel") end,
    razor = function(it) return has(it, "razor") end,
    blade = function(it) return has(it, "blade") and not has(it, "saw") end,
    tweezers = function(it) return has(it, "tweezer") end,
    pliers = function(it) return has(it, "pliers") end,
    suture = function(it) return has(it, "sutureneedle") and not has(it, "holder") end,
    thread = function(it) return has(it, "thread") end,
    rag = function(it) local t = lowType(it); return t == "rippedsheets" or t == "rag" or t == "denimstrips" end,
    syringe = function(it) return has(it, "syringe") and not has(it, "empty") end,
    saline = function(it) return has(it, "saline") end,
    bloodbag = function(it)
        local B = EHR and EHR.Blood
        if B and B.BloodBagTypes and B.BloodBagTypes[call(it, "getFullType") or ""] then return true end
        return has(it, "bloodbag") and not has(it, "empty")
    end,
    knife = function(it)
        local ty = (call(it, "getType") or ""):lower()
        return ty:find("knife", 1, true) ~= nil and not ty:find("butter", 1, true)
    end,
    bandage = function(it)
        return call(it, "isCanBandage") == true or (tonumber(call(it, "getBandagePower")) or 0) > 0
    end,
    disinfectant = function(it)
        -- same test as EHR's health panel: a fluid that is >= 40% alcohol, or an old-style alcohol drainable
        local fc = call(it, "getFluidContainer")
        if fc then
            local amount = tonumber(call(fc, "getAmount")) or 0
            if amount <= 0.15 then return false end
            local props = call(fc, "getProperties")
            local alcohol = tonumber(props and call(props, "getAlcohol")) or 0
            return (alcohol / amount + 0.001) >= 0.4
        end
        return call(it, "IsDrainable") == true and tonumber(call(it, "getAlcoholPower")) == 4.0
    end,
}

local function optionMatches(opt, it)
    if isBroken(it) or not hasUses(it) then return false end
    if opt.type then return fullType(it) == opt.type end
    return opt.match and MATCH[opt.match] and MATCH[opt.match](it) or false
end

local function findType(src, t)
    local found, where
    Src.each(src, function(it, w)
        if fullType(it) == t and not isBroken(it) then found, where = it, w; return true end
    end)
    return found, where
end

-- Best option for a supply slot: { slot, opt, item, where, need, needWhere, q } or nil
function S.donorType(it)
    local B = EHR and EHR.Blood
    return B and B.BloodBagTypes and B.BloodBagTypes[fullType(it)] or nil
end

function S.compatible(donor, recipient)
    local B = EHR and EHR.Blood
    if not donor or not recipient or not B or not B.IsCompatible then return false end
    local ok, r = pcall(B.IsCompatible, donor, recipient)
    return ok and r == true
end

function S.fillSlot(src, slotId, recipientType)
    local slot = S.Supplies[slotId]
    if not slot then return nil end
    if slot.transfusion == "blood" then
        -- prefer a bag the patient can take
        local any
        local best
        Src.each(src, function(it, w)
            if optionMatches(slot.options[1], it) then
                local f = { slot = slotId, opt = slot.options[1], item = it, where = w, q = 1, donor = S.donorType(it) }
                f.compatible = S.compatible(f.donor, recipientType)
                any = any or f
                if f.compatible then best = f; return true end
            end
        end)
        return best or any
    end
    -- sandbox SurgeryAllowImprovisedTools (default on): off = only proper
    -- (q 1) instruments and supplies count
    local improv = not (S.Live and S.Live.opt) or S.Live.opt("SurgeryAllowImprovisedTools", true) ~= false
    for _, opt in ipairs(slot.options) do
        if improv or (opt.q or 1) >= 1 then
        local item, where
        Src.each(src, function(it, w)
            if optionMatches(opt, it) then item, where = it, w; return true end
        end)
        if item then
            local need, needWhere
            if opt.needs then need, needWhere = findType(src, opt.needs) end
            if not opt.needs or need then
                local q = opt.q or 1
                -- worn instruments handle worse (sandbox SurgeryInstrumentWear)
                if slot.kind == "tool" and (not (S.Live and S.Live.opt) or S.Live.opt("SurgeryInstrumentWear", true) ~= false) then
                    local c, m = tonumber(call(item, "getCondition")), tonumber(call(item, "getConditionMax"))
                    if c and m and m > 0 then q = q * (0.6 + 0.4 * math.max(0, math.min(1, c / m))) end
                end
                return { slot = slotId, opt = opt, item = item, where = where, need = need, needWhere = needWhere, q = q }
            end
        end
        end
    end
    return nil
end

-- ---------------------------------------------------------------- people
function S.firstAid(player)
    if not player or not Perks or not Perks.Doctor then return 0 end
    return tonumber(call(player, "getPerkLevel", Perks.Doctor)) or 0
end

-- 1.3.21 MASTERY (owner 2026-12-19: "mastery in surgery, bags, cars and
-- cooking" -- like TWA's): each First Aid level ABOVE 5 is one mastery
-- level (0..5). Per level, sandbox (page HomeMedic):
--   SurgeryMasterySavePerLevel (5): chance a supply a step uses is NOT
--     used up (level 10 = 25 in 100);
--   SurgeryMasteryCalmPerLevel (6): a serious complication is that much
--     rarer (x (1 - 0.06 x level), level 10 = 30 in 100 fewer).
S.MASTERY_FROM, S.MASTERY_MAX = 5, 5
function S.mastery(doctor)
    return math.max(0, math.min(S.MASTERY_MAX, S.firstAid(doctor) - S.MASTERY_FROM))
end
local function mPer(key, default)
    local v = S.Live and S.Live.opt and tonumber(S.Live.opt(key, default)) or default
    if not v or v ~= v then v = default end
    return math.max(0, math.min(20, v))
end
function S.masterySave(level) return math.min(1, (level or 0) * mPer("SurgeryMasterySavePerLevel", 5) / 100) end
function S.masteryCalm(level) return math.min(0.9, (level or 0) * mPer("SurgeryMasteryCalmPerLevel", 6) / 100) end

function S.knows(player, diseaseId)
    local F = EHR and EHR.DiseaseFlyers
    if F and F.HasMedicalKnowledge then
        local ok, r = pcall(F.HasMedicalKnowledge, player, diseaseId, 8)
        if ok then return r == true end
    end
    return S.firstAid(player) >= 8
end

-- Request 2026-10-10: no skill locks. A procedure is always available;
-- -> true, recommended First Aid, missingKnowledge (list or nil)
function S.procedureUnlocked(doctor, pid)
    local p = S.Procedures[pid]
    if not p or p.planned then return false, 99, nil end
    local need = S.TIERS[p.tier].firstAid
    local knowOk = true
    if p.knowledge then
        knowOk = false
        for _, id in ipairs(p.knowledge) do
            if S.knows(doctor, id) then knowOk = true; break end
        end
    end
    return true, need, (not knowOk) and p.knowledge or nil
end

-- does the surgeon know one of the operation's diseases? (true when it lists none)
function S.knowsOperation(doctor, sid)
    local s = S.Surgeries[sid]
    if not s or not s.knowledge then return true end
    for _, id in ipairs(s.knowledge) do
        if S.knows(doctor, id) then return true end
    end
    return false
end

-- First Aid against the recommended level of the operation:
-- -> gap (levels, negative = below), firstAid, recommended, knowsDisease
-- Not knowing the disease counts as S.KNOWLEDGE_GAP levels below.
function S.skillGap(doctor, sid)
    local s = S.Surgeries[sid]
    local rec = s and S.TIERS[s.tier] and S.TIERS[s.tier].firstAid or 0
    local fa = S.firstAid(doctor)
    local know = S.knowsOperation(doctor, sid)
    local gap = fa - rec - (know and 0 or S.KNOWLEDGE_GAP)
    return gap, fa, rec, know
end

function S.tocAvailable()
    return SetHealthPanelTOC ~= nil or (TOC_DEBUG ~= nil)
end

-- -> ok, reasonKey ("TOC" | "Unknown"). Skill and knowledge no longer lock
-- (S.skillGap makes the operation harder instead).
function S.hiddenUnknown(doctor, sid)
    local s = S.Surgeries[sid]
    if not s or not s.hideUntilKnown then return false end
    if S.Live and S.Live.opt and S.Live.opt("SurgeryHideUnknownKnox", true) == false then return false end
    return not S.knowsOperation(doctor, sid)
end

-- the operations this surgeon may see, in order
function S.visibleOrder(doctor)
    local out = {}
    for _, sid in ipairs(S.SURGERY_ORDER) do
        if not S.hiddenUnknown(doctor, sid) then out[#out + 1] = sid end
    end
    return out
end

function S.surgeryUnlocked(doctor, sid)
    local s = S.Surgeries[sid]
    if not s or s.planned then return false, "Unknown" end
    if s.needsTOC and not S.tocAvailable() then return false, "TOC" end
    if S.hiddenUnknown(doctor, sid) then return false, "Knowledge" end
    return true
end

-- ---------------------------------------------------------------- body part
function S.partName(bodyPart)
    local t = call(bodyPart, "getType")
    if not t then return nil end
    if BodyPartType and BodyPartType.ToString then
        local ok, s = pcall(BodyPartType.ToString, t)
        if ok and s then return s end
    end
    return tostring(t)
end

function S.partByName(patient, name)
    local bd = call(patient, "getBodyDamage")
    if not bd or not name or not BodyPartType or not BodyPartType.FromString then return nil end
    local ok, t = pcall(BodyPartType.FromString, name)
    if not ok or not t then return nil end
    return call(bd, "getBodyPart", t)
end

function S.hasWound(bodyPart)
    for _, m in ipairs(S.WOUND_METHODS) do
        if call(bodyPart, m) == true then return true end
    end
    return false
end

-- Surgery 2.0: an OPEN wound (a stitched or only bandaged one is closed)
S.OPEN_WOUND_METHODS = { "isInfectedWound", "deepWounded", "isCut", "scratched", "bitten", "haveBullet", "haveGlass" }
function S.woundOpen(bodyPart)
    if call(bodyPart, "stitched") == true then return false end
    for _, m in ipairs(S.OPEN_WOUND_METHODS) do
        if call(bodyPart, m) == true then return true end
    end
    return false
end

-- ---------------------------------------------------------------- indication
-- `exam` (optional): the snapshot EHR's remote health panel keeps for a
-- patient on another machine (their ModData is not synced to our client).
local function modData(patient, exam, key)
    if exam and exam[key] ~= nil then return exam[key] end
    local md = call(patient, "getModData")
    return md and md[key]
end

-- the patient's blood type (EHR), from the exam snapshot for another player
function S.bloodType(patient, exam)
    local b = modData(patient, exam, "EHR_Blood")
    local t = type(b) == "table" and b.bloodType or nil
    if t == "PENDING" then return nil end
    return t
end


-- Stage of a disease (0 = not active). Sepsis lives in its own module.
function S.stageOf(patient, id, exam)
    if id == "sepsis" then
        local d = modData(patient, exam, "EHR_Sepsis")
        if type(d) == "table" and (d.active == true or (tonumber(d.stage) or 0) > 0) then return tonumber(d.stage) or 0 end
        return 0
    end
    local data = modData(patient, exam, "EHR_Disease")
    local d = type(data) == "table" and data.active and data.active[id]
    return d and (tonumber(d.stage) or 1) or 0
end

-- The table holding a disease's state (where the hold flag lives).
function S.diseaseEntry(patient, id)
    local md = call(patient, "getModData")
    if not md then return nil end
    if id == "sepsis" then
        local d = md.EHR_Sepsis
        if type(d) == "table" and (tonumber(d.stage) or 0) > 0 then return d end
        return nil
    end
    return md.EHR_Disease and md.EHR_Disease.active and md.EHR_Disease.active[id] or nil
end

function S.isHeld(patient, id, exam)
    if id == "sepsis" then
        local d = modData(patient, exam, "EHR_Sepsis")
        return type(d) == "table" and d.harmonieHold ~= nil
    end
    local data = modData(patient, exam, "EHR_Disease")
    local d = type(data) == "table" and data.active and data.active[id]
    return type(d) == "table" and d.harmonieHold ~= nil
end

-- owner's doc section 7: sandbox SurgeryClinicalMode (default off = the
-- classic HARMONIE rule). On: no illness NEEDS an operation -- its medicine
-- cures it as in EHR; an operation still starts TREATING (sooner).
function S.clinicalMode() return S.Live and S.Live.opt and S.Live.opt("SurgeryClinicalMode", false) == true end
function S.needsSurgery(patient, id, exam)
    if S.clinicalMode() then return false end
    local from = S.SURGICAL[id]
    return from ~= nil and S.stageOf(patient, id, exam) >= from
end

local function woundInfectionStage(patient, bodyPart, exam)
    local name = S.partName(bodyPart)
    local data = modData(patient, exam, "EHR_WoundInfection")
    local pd = type(data) == "table" and data.parts and data.parts[name]
    local stage = pd and tonumber(pd.stage) or 0
    if stage <= 0 and call(bodyPart, "isInfectedWound") == true then stage = 1 end
    return stage
end

local function inList(list, v)
    for _, x in ipairs(list or {}) do if x == v then return true end end
    return false
end

-- TOC limb name of a body part (nil if not an arm part TOC handles)
function S.tocLimb(bodyPart)
    local ok, SD = pcall(require, "TOC/StaticData")
    local name = S.partName(bodyPart)
    return ok and SD and SD.LIMBS_IND_STR and name and SD.LIMBS_IND_STR[name] or nil
end

local function tocIsCut(patient, limb)
    local ok, DC = pcall(require, "TOC/Controllers/DataController")
    local inst = ok and DC and DC.GetInstance and DC.GetInstance(call(patient, "getUsername") or "")
    return inst and inst.getIsCut and inst:getIsCut(limb) == true or false
end

-- Special targets
local SPECIAL = {}
function SPECIAL.wound_infection(patient, part, exam)
    local st = woundInfectionStage(patient, part, exam)
    return st > 0 and st or nil
end
function SPECIAL.foreign_body(patient, part)
    if call(part, "haveBullet") == true or call(part, "haveGlass") == true then return 1 end
    return nil
end
function SPECIAL.knox(patient)
    local K = EHR and EHR.KnoxCure
    if K and K.IsInfected then
        local ok, r = pcall(K.IsInfected, patient)
        if ok and r then return 1 end
    end
    return nil
end
function SPECIAL.knox_bite(patient, part)
    local limb = S.tocLimb(part)
    if not limb or tocIsCut(patient, limb) then return nil end
    local ok, SD = pcall(require, "TOC/StaticData")
    local parts = { part }
    local deps = ok and SD and SD.LIMBS_DEPENDENCIES_IND_STR and SD.LIMBS_DEPENDENCIES_IND_STR[limb] or {}
    for _, d in ipairs(deps) do parts[#parts + 1] = S.partByName(patient, d) end
    for _, p in ipairs(parts) do
        if p and (call(p, "bitten") == true or call(p, "IsInfected") == true) then return 1 end
    end
    return nil
end
function SPECIAL.necrosis(patient, part, exam)
    local limb = S.tocLimb(part)
    if not limb or tocIsCut(patient, limb) then return nil end
    if woundInfectionStage(patient, part, exam) >= 3 then return 3 end
    return nil
end

-- HTS 1.3.19 (owner 2026-12-17: "tetanus could not be operated on although
-- the player had it -- never again"): an illness that needs a wound to be
-- operated through (debridement of tetanus...) was only offered on a body
-- part with a wound NOW, so once the wound had healed the illness was still
-- there but no part qualified. Now: tetanus may go through any part, and any
-- such illness goes through any part when the patient has no wound at all.
function S.anyWound(patient)
    local bd = call(patient, "getBodyDamage")
    local parts = bd and call(bd, "getBodyParts")
    if not parts then return true end
    for i = 0, parts:size() - 1 do
        if S.hasWound(parts:get(i)) then return true end
    end
    return false
end

-- Conditions this operation would treat through this body part.
-- -> list of { id, stage, cool = hours left or nil, held = bool, needs = bool }
function S.indications(patient, bodyPart, sid, exam)
    local s = S.Surgeries[sid]
    local out = {}
    if not s or not patient or not bodyPart then return out end
    local pname = S.partName(bodyPart)
    if s.parts and not inList(s.parts, pname) then return out end
    local wound = S.hasWound(bodyPart)
    local noWoundAnywhere
    for id, t in pairs(s.targets) do
        local stage
        if SPECIAL[id] then
            stage = SPECIAL[id](patient, bodyPart, exam)
        else
            if not wound and not t.anyPart and noWoundAnywhere == nil then noWoundAnywhere = not S.anyWound(patient) end
            if wound or t.anyPart or noWoundAnywhere then
                stage = S.stageOf(patient, id, exam)
                if stage <= 0 then stage = nil end
            end
        end
        if stage then
            -- no operation for an illness nobody has diagnosed yet (HM_Diagnosis)
            local D = HM_Diagnosis
            local did = (id == "knox") and "knox_infection" or id
            local undiagnosed = D and D.gated and D.gated(did) and not D.isDiagnosed(patient, did, exam) or nil
            out[#out + 1] = { id = id, stage = stage, cool = S.cooldownLeft(patient, id, bodyPart, exam),
                held = S.isHeld(patient, id, exam), needs = S.needsSurgery(patient, id, exam),
                undiagnosed = undiagnosed }
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- A patient on another machine whose data we cannot see: the server checks.
function S.isRemote(doctor, patient)
    return doctor ~= patient and isClient and isClient() and call(patient, "isLocalPlayer") ~= true
end

-- ---------------------------------------------------------------- cooldown
function S.coolKey(id, bodyPart)
    if id == "wound_infection" then return id .. ":" .. tostring(S.partName(bodyPart)) end
    return id
end

-- HTS 1.3.12: a remote patient's record comes in the exam snapshot (the
-- doctor's game has no copy of another player's modData)
function S.cooldownLeft(patient, id, bodyPart, exam)
    local rec = modData(patient, exam, "HARMONIE_Surgery")
    local c = type(rec) == "table" and rec.cool or nil
    local last = c and tonumber(c[S.coolKey(id, bodyPart)])
    if not last then return nil end
    local left = S.COOLDOWN_HOURS - (now() - last)
    if left > 0 then return left end
    return nil
end

-- ---------------------------------------------------------------- asepsis / anesthesia
local function wearsGloves(player)
    local worn = call(player, "getWornItems")
    if not worn then return false end
    for i = 0, worn:size() - 1 do
        local w = worn:get(i)
        local it = w and call(w, "getItem")
        local ty = (it and call(it, "getType") or ""):lower()
        if ty:find("glove", 1, true) and (ty:find("surg", 1, true) or ty:find("latex", 1, true) or ty:find("medical", 1, true)) then
            return true
        end
    end
    return false
end

local function handsClean(player)
    local W = EHR and EHR.WashHands
    if W and W.GetDirtyPartCount then
        local ok, n = pcall(W.GetDirtyPartCount, player)
        if ok then return (tonumber(n) or 0) == 0 end
    end
    return false
end

-- -> value 0..1, list of { key, ok, weight }
function S.asepsis(doctor, antisepticFound)
    local parts = {
        { key = "Antiseptic", ok = antisepticFound == true, weight = 0.45 },
        { key = "Gloves", ok = wearsGloves(doctor), weight = 0.25 },
        { key = "CleanHands", ok = handsClean(doctor), weight = 0.20 },
        { key = "Indoors", ok = call(call(doctor, "getCurrentSquare"), "isOutside") == false, weight = 0.10 },
    }
    local v = 0
    for _, p in ipairs(parts) do if p.ok then v = v + p.weight end end
    return v, parts
end

-- -> value 0..1, list of { key, ok }
function S.anesthesia(patient)
    local asleep = call(patient, "isAsleep") == true
    local analgesic = false
    local M = EHR and EHR.Medication
    if M and M.IsAnalgesicActive then
        local ok, r = pcall(M.IsAnalgesicActive, patient)
        analgesic = ok and r == true
    end
    if not analgesic then
        local bd = call(patient, "getBodyDamage")
        analgesic = (tonumber(call(bd, "getPainReduction")) or 0) > 0
    end
    local drunk = false
    local stats = call(patient, "getStats")
    if stats and CharacterStat and CharacterStat.INTOXICATION then
        drunk = (tonumber(call(stats, "get", CharacterStat.INTOXICATION)) or 0) >= 30
    end
    -- Surgery 2.0 (owner 2026-12-09, "drunk is a risk, not an anaesthetic"):
    -- with sandbox SurgeryDrunkIsRisk (default on) alcohol no longer adds to
    -- the pain relief; it thins the blood and raises the aspiration risk
    -- (HM_SurgicalState / S.fasting) and shows as a risk on the consent form.
    local drunkRisk = S.Live and S.Live.drunkIsRisk and S.Live.drunkIsRisk()
    local v = asleep and 1 or math.min(1, (analgesic and 0.7 or 0) + ((drunk and not drunkRisk) and 0.3 or 0))
    local info = { analgesic = analgesic, asleep = asleep, drunk = drunk, drunkRisk = drunkRisk == true,
        -- the live scene keeps them apart: relief vs being awake
        analgesia = math.min(1, (analgesic and 0.7 or 0) + (asleep and 0.3 or 0) + ((drunk and not drunkRisk) and 0.3 or 0)),
        consciousness = asleep and 0.15 or 1 }
    return v, {
        { key = drunkRisk and "AlcoholRisk" or "Alcohol", ok = drunk and not drunkRisk, risk = drunk and drunkRisk },
        { key = "Analgesic", ok = analgesic },
        { key = "Asleep", ok = asleep },
    }, info
end

-- -debug game or a server admin: may bypass the "not on yourself" lock
function S.privileged(player)
    if isDebugEnabled and isDebugEnabled() then return true end
    local level = call(player, "getAccessLevel")
    return level == "admin" or level == "Admin"
end

-- has the patient eaten recently (full stomach)? -> full, hunger, risk %
-- HTS 1.3.19 (owner 2026-12-17: "medicine and alcohol must not count as
-- eating -- choking in surgery"): alcohol no longer adds aspiration risk
-- (was 10 / 5), and "ate recently" needs a REAL meal within
-- HM_MealClock.FULL_HOURS (pills, medicine, alcohol never count) AND a full
-- hunger stat -- not the hunger stat alone.
S.ASPIRATION_DRUNK = 0
S.ASPIRATION_DRUNK_EMPTY = 0
function S.fasting(patient, anesthesia, drunk)
    local hunger
    local stats = call(patient, "getStats")
    if stats and CharacterStat and CharacterStat.HUNGER then
        hunger = tonumber(call(stats, "get", CharacterStat.HUNGER))
    end
    local drunkRisk = false
    if not hunger then return false, nil, 0 end
    local ate = HM_MealClock and HM_MealClock.ateWithin and HM_MealClock.ateWithin(patient) or false
    local full = ate and hunger < S.FULL_STOMACH_HUNGER
    if not full then return false, hunger, 0 end
    local sedated = (anesthesia or 0) >= 0.6
    return true, hunger, (sedated and S.ASPIRATION_CHANCE_SEDATED or S.ASPIRATION_CHANCE) + (drunkRisk and S.ASPIRATION_DRUNK or 0)
end

function S.bloodFraction(patient)
    local B = HARMONIE_HomeMedic_BloodImpact
    if B and B.bloodFraction then
        local ok, f = pcall(B.bloodFraction, patient)
        if ok and f then return f end
    end
    return nil
end

function S.distance(a, b)
    if a == b then return 0 end
    local dx = (call(a, "getX") or 0) - (call(b, "getX") or 0)
    local dy = (call(a, "getY") or 0) - (call(b, "getY") or 0)
    if math.abs((call(a, "getZ") or 0) - (call(b, "getZ") or 0)) > 0.1 then return 99 end
    return math.sqrt(dx * dx + dy * dy)
end

-- Generated description of what an operation does to each condition.
function S.targetsTip(sid)
    local s = S.Surgeries[sid]
    if not s then return "" end
    local ids = {}
    for id in pairs(s.targets) do ids[#ids + 1] = id end
    table.sort(ids)
    local lines = {}
    for _, id in ipairs(ids) do
        local t = s.targets[id]
        local what
        if t.treat then
            what = S.T("Eff_Treat", "treatment, clears in ~%1h (%2h if excellent)", t.treat, math.floor(t.treat * S.EXCELLENT_TREAT + 0.5))
        elseif t.cure then
            what = S.T("Eff_Cure", "cured at once")
        else
            what = S.T("Eff_" .. id, id)
        end
        lines[#lines + 1] = "- " .. S.T("Cond_" .. id, id) .. ": " .. what
    end
    return table.concat(lines, "\n")
end

-- Handbook text: which operations treat a disease and when they are needed.
function S.handbookText(id)
    id = tostring(id or ""):lower()
    if id == "knox_infection" or id == "knox" then
        return S.T("Hb_knox", "Amputate the bitten arm in time (Amputation), or try Experimental surgery with a Gene Therapy Kit.")
    end
    local list = S.surgeriesFor(id)
    if #list == 0 then return nil end
    local names = {}
    local treat, cure
    for _, sid in ipairs(list) do
        names[#names + 1] = S.T("Name_" .. sid, sid) .. " (" .. S.T("Tier_" .. S.Surgeries[sid].tier, S.Surgeries[sid].tier) .. ")"
        local t = S.Surgeries[sid].targets[id]
        if t and t.treat then treat = math.min(treat or t.treat, t.treat) end
        if t and t.cure then cure = true end
    end
    local lines = { table.concat(names, ", ") }
    if id == "wound_infection" then
        lines[#lines + 1] = S.T("Hb_Clear", "A successful operation clears the infected wound at once.")
    elseif cure then
        lines[#lines + 1] = S.T("Hb_Cure", "It heals by itself in time; a successful operation ends it at once, with all its symptoms.")
    elseif treat then
        lines[#lines + 1] = S.T("Hb_Treat", "Success starts treatment: it clears in about %1 hours (%2 if excellent).", treat, math.floor(treat * S.EXCELLENT_TREAT + 0.5))
    end
    if S.SURGICAL[id] then
        lines[#lines + 1] = S.T("Hb_Required", "Surgery is needed: its medicine only holds it (Awaiting surgery); the operation starts the treatment.")
    elseif not cure then
        lines[#lines + 1] = S.T("Hb_Optional", "Optional: medicine alone can still cure it.")
    end
    return table.concat(lines, " ")
end

-- ---------------------------------------------------------------- readiness
-- -> { rows = {...}, canStart, slots = {slotId = fill}, indications, asepsis, anesthesia, toolQ }
-- row = { key, state = "ok"|"warn"|"fail"|"info", required, label, value, tip }
-- Surgery 2.0 phase 6: the steps of THIS operation on THIS patient
-- (S.FLOWS + conditions; the old fixed list with sandbox SurgeryWorkflow2 off)
function S.workflow2() return not (S.Live and S.Live.opt) or S.Live.opt("SurgeryWorkflow2", true) ~= false end
function S.prepGames() return not (S.Live and S.Live.opt) or S.Live.opt("SurgeryPrepGames", true) ~= false end
function S.flowFor(sid, patient, bodyPart, exam)
    local s = S.Surgeries[sid]
    if not s then return {} end
    if not S.workflow2() or not S.FLOWS or not S.FLOWS[sid] then
        local out = {}
        for i, pid in ipairs(s.steps) do out[i] = pid end
        return out
    end
    local open = bodyPart and S.woundOpen(bodyPart) == true
    local switch = S.Live and S.Live.emergencySwitch and S.Live.emergencySwitch()
    local an, _, info = 1, nil, nil
    if patient then an, _, info = S.anesthesia(patient) end
    local awake = info and not info.asleep and (tonumber(an) or 0) < 0.6
    local out = {}
    if S.prepGames() then
        out[#out + 1] = "P16"
        out[#out + 1] = "P17"
        local tier = S.TIERS[s.tier] and S.TIERS[s.tier].order or 1
        if tier >= 3 or awake then out[#out + 1] = "P18" end
    end
    for _, e in ipairs(S.FLOWS[sid]) do
        local pid, when = e, nil
        if type(e) == "table" then pid, when = e[1], e.when end
        local ok = true
        if when == "closed" then ok = not open
        elseif when == "noSwitch" then ok = not switch
        elseif when == "awake" then ok = awake == true end
        if ok then out[#out + 1] = pid end
    end
    return out
end

-- ---------------------------------------------------------------- environment (Surgery 2.0 phase 8)
-- Owner's doc: where you operate matters -- a field, an improvised room, a
-- clinic, an operating theatre. Read from what is really around the
-- surgeon: the room's squares (<= 6 tiles, same floor; 3 tiles outdoors).
-- Every Java call is guarded; a getter that failed once is never called
-- again (Known traps: a wrong argument count logs even inside pcall).
S.ENV = { RADIUS = 6, RADIUS_OUT = 3, TIERS = { { "Field", 0 }, { "Improvised", 35 }, { "Clinic", 60 }, { "Theatre", 85 } } }
local envBroken = {}
local function envCall(o, m, ...)
    if envBroken[m] or not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if not ok then envBroken[m] = true; if HMLog then HMLog("Surgery", "environment: %s() failed once -- not used again", m) end return nil end
    return v
end
local function spriteName(o)
    local sp = envCall(o, "getSprite")
    local n = sp and envCall(sp, "getName")
    return type(n) == "string" and n:lower() or ""
end
-- -> score 0..100, tier name, found { bed, table, sink, power, light, medical, corpses, blood, outdoors }
function S.environment(player)
    local f = { bed = false, table = false, sink = false, power = false, light = false, medical = false, corpses = 0, blood = 0, outdoors = true }
    local sq = call(player, "getCurrentSquare")
    local cell = getCell and getCell()
    if not sq or not cell then return 25, "Field", f end
    f.outdoors = call(sq, "isOutside") ~= false
    local room = envCall(sq, "getRoom")
    local rname = room and envCall(room, "getName")
    rname = type(rname) == "string" and rname:lower() or ""
    if rname:find("medical", 1, true) or (rname:find("hospital", 1, true) and not rname:find("hospitality", 1, true)) or rname:find("clinic", 1, true)
            or rname:find("operat", 1, true) or rname:find("pharmac", 1, true) or rname:find("dentist", 1, true) then f.medical = true end
    local w = getWorld and getWorld()
    f.power = (envCall(sq, "haveElectricity") == true) or (w and envCall(w, "isHydroPowerOn") == true) or false
    local r = f.outdoors and S.ENV.RADIUS_OUT or S.ENV.RADIUS
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    for dx = -r, r do
        for dy = -r, r do
            local s2 = cell:getGridSquare(x + dx, y + dy, z)
            if s2 and (f.outdoors or (room and envCall(s2, "getRoom") == room)) then
                local objs = envCall(s2, "getObjects")
                if objs then
                    for i = 0, objs:size() - 1 do
                        local n = spriteName(objs:get(i))
                        if n ~= "" then
                            if n:find("bedding", 1, true) or n:find("_bed", 1, true) then f.bed = true end
                            if n:find("table", 1, true) or n:find("counter", 1, true) then f.table = true end
                            if n:find("sink", 1, true) then f.sink = true end
                            -- "hospital" but not "hospitality" (bars, kitchens, counters)
                            if n:find("medical", 1, true) or (n:find("hospital", 1, true) and not n:find("hospitality", 1, true)) then f.medical = true end
                            if n:find("lighting", 1, true) or n:find("lamp", 1, true) then f.lamp = true end
                        end
                    end
                end
                local bodies = envCall(s2, "getDeadBodys")
                if bodies and bodies.size then f.corpses = f.corpses + (tonumber(bodies:size()) or 0) end
                if envCall(s2, "haveBlood") == true then f.blood = f.blood + 1 end
            end
        end
    end
    f.light = (f.power and (f.lamp or not f.outdoors)) or false
    local score = f.outdoors and 5 or 15
    if f.bed then score = score + 15 end
    if f.table then score = score + 10 end
    if f.sink then score = score + 10 end
    if f.power then score = score + 10 end
    if f.light then score = score + 10 end
    if f.medical then score = score + 30 end
    score = score - math.min(30, f.corpses * 10) - math.min(15, f.blood * 3)
    if f.outdoors then score = math.min(score, 30) end
    score = math.max(0, math.min(100, score))
    local tier = "Field"
    for _, t in ipairs(S.ENV.TIERS) do if score >= t[2] then tier = t[1] end end
    return score, tier, f
end

-- Surgery 2.0: blood left after a clean operation (percent) and what one
-- minute of a heavy bleeder costs (percent), from the patient's EHR blood
function S.liveBloodEstimate(patient, sid, exam, bf)
    local s = S.Surgeries[sid]
    local bv = modData(patient, exam, "EHR_Blood")
    local max = type(bv) == "table" and tonumber(bv.maxVolume) or 5000
    if not max or max <= 0 then max = 5000 end
    local expect = (s and tonumber(s.bloodLoss) or 200) * ((S.Live and S.Live.bleedMult and S.Live.bleedMult()) or 1)
    local cfg = S.Live and S.Live.CFG or { BLEED_PER_EFFECT = 14 }
    local cleanAt = math.max(0, math.floor(((tonumber(bf) or 1) - expect / max) * 100 + 0.5))
    local minute = math.floor(cfg.BLEED_PER_EFFECT * 0.6 * 60 / max * 100 + 0.5)
    return cleanAt, minute
end

function S.evaluate(doctor, patient, bodyPart, sid, exam)
    local s = S.Surgeries[sid]
    local r = { rows = {}, slots = {}, canStart = true }
    if not s then r.canStart = false; return r end
    local function row(t)
        r.rows[#r.rows + 1] = t
        if t.required and t.state == "fail" then r.canStart = false end
    end

    -- indication
    local ind = S.indications(patient, bodyPart, sid, exam)
    r.indications = ind
    local remoteUnknown = #ind == 0 and not exam and S.isRemote(doctor, patient)
    local usable = 0
    local names = {}
    local undiagnosed = 0
    for _, i in ipairs(ind) do
        if i.undiagnosed then
            undiagnosed = undiagnosed + 1
        else
            if not i.cool then usable = usable + 1 end
            local special = i.id == "wound_infection" or i.id == "foreign_body" or i.id == "knox" or i.id == "knox_bite" or i.id == "necrosis"
            names[#names + 1] = S.T("Cond_" .. i.id, i.id)
                .. ((not special) and (" " .. S.T("Stage", "St.%1", i.stage)) or "")
                .. (i.held and (" - " .. S.T("HeldShort", "awaiting")) or "")
                .. (i.cool and (" (" .. S.T("CoolShort", "%1h", math.ceil(i.cool)) .. ")") or "")
        end
    end
    -- the name stays hidden until someone diagnoses it
    if undiagnosed > 0 then names[#names + 1] = S.T("Ind_Undiagnosed", "Undiagnosed illness - diagnose it first") end
    -- 1.3.19: when nothing qualifies, say in the console what the patient has
    if usable == 0 and HMLogOnce then
        local have = {}
        for id in pairs(s.targets) do
            local st = (not SPECIAL[id]) and S.stageOf(patient, id, exam) or 0
            if st > 0 then have[#have + 1] = id .. " st." .. st end
        end
        if #have > 0 then
            HMLogOnce("noind:" .. tostring(sid) .. ":" .. table.concat(have, ","), "Surgery",
                "%s on %s: no usable indication on %s although the patient has %s (undiagnosed %d, cooling %d)", tostring(sid),
                HMLogName and HMLogName(patient) or "?", tostring(S.partName(bodyPart)), table.concat(have, ", "), undiagnosed, #ind - undiagnosed)
        end
    end
    row({ key = "indication", required = not remoteUnknown,
          state = usable > 0 and "ok" or (remoteUnknown and "info" or "fail"),
          label = S.T("Row_Indication", "Indication"),
          value = #names > 0 and table.concat(names, ", ")
              or (remoteUnknown and S.T("ServerChecks", "Checked when you start") or S.T("None", "None")),
          tip = S.T("Tip_Indication", "What this operation treats through this body part.")
              .. (undiagnosed > 0 and ("\n\n" .. S.T("Tip_Undiagnosed", "An illness must be diagnosed (Diagnosis tab) before it can be operated on.")) or "")
              .. "\n\n" .. S.targetsTip(sid) })

    -- the operation itself: only The Only Cure can block it now
    local sok, why = S.surgeryUnlocked(doctor, sid)
    if not sok then
        row({ key = "operation", required = true, state = "fail",
              label = S.T("Row_Operation", "Operation"), value = S.T("Lock_" .. tostring(why), "Locked"),
              tip = S.T("Tip_Lock_" .. tostring(why), "") })
    end

    -- skill against the recommended level (a warning, never a lock)
    local gap, fa, rec, know = S.skillGap(doctor, sid)
    r.gap, r.firstAid, r.recommended, r.knowsDisease = gap, fa, rec, know
    local kn = {}
    for _, id in ipairs(s.knowledge or {}) do kn[#kn + 1] = S.T("Cond_" .. id, id) end
    local skillValue
    if gap >= 0 then
        skillValue = S.T("Skill_Ok", "First Aid %1 / recommended %2", fa, rec)
    else
        skillValue = S.T("Skill_Below", "First Aid %1 / recommended %2 - DANGER", fa, rec)
    end
    row({ key = "skill", state = gap >= 0 and "ok" or (gap >= -2 and "warn" or "fail"),
          label = S.T("Row_Skill", "Surgeon's skill"), value = skillValue,
          tip = S.T("Tip_Skill", "Anyone may try any operation. Below the recommended First Aid level every step is much harder, mistakes cost far more blood, and a serious complication is far more likely: it can kill the patient. Above it, every step gets easier.")
              .. (know and "" or ("\n\n" .. S.T("Tip_SkillNoKnow", "You do not know this disease (%1): it counts as %2 levels lower.", table.concat(kn, " / "), S.KNOWLEDGE_GAP)))
              .. "\n\n" .. S.T("Tip_SkillComplication", "Chance of a serious complication: %1%.", math.floor(S.complicationChance(gap) + 0.5)) })

    -- 1.3.21 mastery: what First Aid above 5 gives in this operation
    do
        local lvl = S.mastery(doctor)
        local pc = function(v) return tostring(math.floor(v * 100 + 0.5)) end
        row({ key = "mastery", state = "ok",
              label = S.T("Row_Mastery", "Mastery"),
              value = lvl > 0 and S.T("Mastery_On", "First Aid %1 (%2 above 5)", fa, lvl) or S.T("Mastery_Off", "First Aid %1 -- from 6", fa),
              tip = lvl > 0 and S.T("Tip_MasteryOn", "Mastery %1: %2 in 100 chance a step's supply is not used up, and serious complications %3 in 100 rarer.", lvl, pc(S.masterySave(lvl)), pc(S.masteryCalm(lvl)))
                  or S.T("Tip_MasteryOff", "First Aid 6 to 10 gives mastery: a chance that a step's supplies are not used up, and fewer serious complications.") })
    end

    -- steps: the recommended level of each (a warning, never a lock);
    -- Surgery 2.0: the workflow for this patient (S.flowFor)
    r.steps = S.flowFor(sid, patient, bodyPart, exam)
    for n, pid in ipairs(r.steps) do
        local _, needFa, missing = S.procedureUnlocked(doctor, pid)
        local tip = S.T("Tip_" .. pid, "") .. "\n\n" .. S.T("Tip_RecFA", "Recommended First Aid %1.", needFa)
        if S.Procedures[pid].knowledge then
            local k = {}
            for _, id in ipairs(S.Procedures[pid].knowledge) do k[#k + 1] = S.T("Cond_" .. id, id) end
            tip = tip .. "\n" .. S.T("Tip_RecKnow", "Easier if you know: %1.", table.concat(k, " / "))
        end
        local okStep = fa >= needFa and not missing
        row({ key = "step" .. n, state = okStep and "ok" or "warn",
              label = n .. ". " .. S.T("Proc_" .. pid, pid),
              value = okStep and S.T("Ready", "Ready") or S.T("Harder", "Harder (FA %1)", needFa),
              tip = tip })
    end

    -- supplies
    local startQ, improvised = 1, {}
    -- transfusion: needed when the operation would leave the patient low on blood
    local ptype = S.bloodType(patient, exam)
    local bv = modData(patient, exam, "EHR_Blood")
    local cur = type(bv) == "table" and tonumber(bv.currentVolume) or nil
    local max = type(bv) == "table" and tonumber(bv.maxVolume) or nil
    local raw = (cur and max and max > 0) and (cur - (s.bloodLoss or 0)) / max or nil
    -- every operation costs blood by its grade (S.GRADES: -10% at best)
    local after = (cur and max and max > 0) and math.max(0, cur / max - S.gradeLoss("Excellent")) or nil
    local worth = false
    local must = false   -- no transfusion in surgery any more (request 2026-10-02)
    r.bloodAfter, r.mustTransfuse = after, must
    local function optionNames(slot, n)
        local out = {}
        for _, o in ipairs(slot.options) do
            if #out >= n then break end
            out[#out + 1] = o.type and (getItemNameFromFullType and getItemNameFromFullType(o.type) or o.type) or S.T("Match_" .. o.match, o.match)
        end
        return table.concat(out, " / ")
    end
    for _, slotId in ipairs(s.supplies) do
        local slot = S.Supplies[slotId]
        local fill
        local value, state
        if slot.transfusion and not worth then
            value = after and S.T("Transfuse_NotNeeded", "Not needed (blood after ~%1%)", math.floor(after * 100 + 0.5)) or S.T("Optional", "optional")
            state = "info"
        elseif slot.transfusion == "saline" and r.slots.blood and r.slots.blood.compatible then
            value, state = S.T("Transfuse_UseBlood", "Not used: the blood bag goes in"), "info"
        else
            fill = S.fillSlot(Src.get(doctor), slotId, ptype)
            r.slots[slotId] = fill
            if fill then
                value = (call(fill.item, "getDisplayName") or fullType(fill.item)) .. " - " .. S.T("Where_" .. fill.where, fill.where)
                state = fill.q >= 0.8 and "ok" or "warn"
                if not slot.transfusion and fill.q < 1 then
                    local f = 1 - (1 - fill.q) * S.IMPROVISED_COST
                    startQ = startQ * f
                    improvised[#improvised + 1] = (call(fill.item, "getDisplayName") or fullType(fill.item))
                        .. " -" .. math.floor((1 - f) * 100 + 0.5) .. "%"
                end
                if slot.transfusion == "blood" then
                    value = value .. "  [" .. tostring(fill.donor or "?") .. " -> " .. tostring(ptype or "?") .. "] "
                        .. (fill.compatible and S.T("Compatible", "compatible") or S.T("Incompatible", "INCOMPATIBLE"))
                    state = fill.compatible and "ok" or "warn"
                end
            else
                value = S.T("MissingNeed", "Missing: %1", optionNames(slot, 2))
                state = slot.required and "fail" or (slot.transfusion and must and "warn" or "warn")
            end
        end
        local opts = {}
        for _, o in ipairs(slot.options) do
            local nm = o.type and (getItemNameFromFullType and getItemNameFromFullType(o.type) or o.type) or S.T("Match_" .. o.match, o.match)
            opts[#opts + 1] = nm .. (o.needs and (" + " .. (getItemNameFromFullType and getItemNameFromFullType(o.needs) or o.needs)) or "")
        end
        row({ key = "slot_" .. slotId, required = slot.required, state = state,
              label = S.T("Slot_" .. slotId, slotId) .. (slot.kind == "use" and (" " .. ((S.Live and S.Live.consumePerStep and S.Live.consumePerStep())
                  and S.T("ConsumedStep", "(used when its step starts)") or S.T("Consumed", "(used up)"))) or ""),
              value = value,
              tip = S.T("Tip_Slot_" .. slotId, "") .. "\n\n" .. S.T("Tip_Options", "Accepts: %1", table.concat(opts, ", "))
                  .. "\n" .. S.T("Tip_Sources", "Found in your inventory, on the floor or in containers next to you.") })
    end
    -- starting quality: 100% with proper instruments, less per improvised one
    r.toolQ = startQ
    row({ key = "startq", state = startQ >= 0.999 and "ok" or "warn",
          label = S.T("Row_StartQ", "Starting quality"),
          value = math.floor(startQ * 100 + 0.5) .. "%",
          tip = S.T("Tip_StartQ", "Proper instruments start the operation at 100%. Each improvised one lowers it, and they stack.")
              .. (#improvised > 0 and ("\n\n" .. table.concat(improvised, "\n")) or "") })

    -- phase 8: the place (sandbox SurgeryEnvironment, default on)
    local envOn = not (S.Live and S.Live.opt) or S.Live.opt("SurgeryEnvironment", true) ~= false
    local envScore, envTier, envF = 50, "Improvised", {}
    if envOn then
        envScore, envTier, envF = S.environment(doctor)
        local have = {}
        for _, k in ipairs({ "bed", "table", "sink", "power", "light", "medical" }) do
            have[#have + 1] = (envF[k] and "+ " or "- ") .. S.T("Env_" .. k, k)
        end
        if (envF.corpses or 0) > 0 then have[#have + 1] = "! " .. S.T("Env_corpses", "Corpses nearby: %1", envF.corpses) end
        if (envF.blood or 0) > 0 then have[#have + 1] = "! " .. S.T("Env_blood", "Blood on the floor") end
        row({ key = "environment", state = envScore >= 60 and "ok" or (envScore >= 35 and "warn" or "fail"),
              label = S.T("Row_Environment", "Place"),
              value = S.T("EnvTier_" .. envTier, envTier) .. " (" .. envScore .. "/100)",
              tip = S.T("Tip_Environment", "Where you operate: a bed, an instrument table, a sink, power and light, a medical room help; corpses and blood hurt. Better places are cleaner (asepsis), easier to see in, and have fewer complications.") .. "\n" .. table.concat(have, "\n") })
    end
    r.envScore, r.envTier = envScore, envTier

    -- asepsis
    local asep, parts = S.asepsis(doctor, r.slots.antiseptic ~= nil)
    if envOn then asep = math.max(0, math.min(1, asep + (envScore - 50) / 250)) end
    r.asepsis = asep
    local lines = {}
    for _, p in ipairs(parts) do lines[#lines + 1] = (p.ok and "+ " or "- ") .. S.T("Asep_" .. p.key, p.key) end
    row({ key = "asepsis", state = asep >= 0.6 and "ok" or (asep >= 0.3 and "warn" or "fail"),
          label = S.T("Row_Asepsis", "Asepsis"), value = math.floor(asep * 100 + 0.5) .. "%",
          tip = S.T("Tip_Asepsis", "Low asepsis = risk of a surgical-site infection (Cellulitis).") .. "\n" .. table.concat(lines, "\n") })

    -- anesthesia
    local an, aparts, ainfo = S.anesthesia(patient)
    r.anesthesia = an
    ainfo = ainfo or {}
    r.analgesia, r.consciousness, r.drunk = ainfo.analgesia, ainfo.consciousness, ainfo.drunk == true
    r.drunkRisk = ainfo.drunk == true and ainfo.drunkRisk == true
    lines = {}
    for _, p in ipairs(aparts) do lines[#lines + 1] = (p.risk and "! " or (p.ok and "+ " or "- ")) .. S.T("Anes_" .. p.key, p.key) end
    row({ key = "anesthesia", state = an >= 0.6 and "ok" or "warn",
          label = S.T("Row_Anesthesia", "Anesthesia"), value = math.floor(an * 100 + 0.5) .. "%",
          tip = S.T("Tip_Anesthesia", "Without pain relief the patient flinches: the steps shake and hurt more.") .. "\n" .. table.concat(lines, "\n") })

    -- fasting (NPO): a full stomach can be breathed in during the operation
    local full, _, risk = S.fasting(patient, an, r.drunk)
    r.aspiration = risk
    row({ key = "fasting", state = (full or risk > 0) and "warn" or "ok",
          label = S.T("Row_Fasting", "Fasting (NPO)"),
          value = full and S.T("Fasting_Full", "Ate recently - aspiration %1%", risk)
              or (risk > 0 and S.T("Fasting_Drunk", "Drunk - aspiration %1%", risk) or S.T("Fasting_Ok", "Empty stomach")),
          tip = S.T("Tip_Fasting", "A patient who has just eaten may vomit and breathe it in during the operation (aspiration pneumonia), more so when asleep or sedated. Wait a few hours after a meal.") })

    -- blood: where the patient ends up, by result
    local bf = S.bloodFraction(patient)
    r.bloodNow = bf
    local live = S.Live and S.Live.dynamicBleeding and S.Live.dynamicBleeding()
    if bf and live then
        -- Surgery 2.0: blood goes WHILE operating -- a clean operation costs
        -- its own amount, every bleeder left open costs more each second
        local cleanAt, minute = S.liveBloodEstimate(patient, sid, exam, bf)
        row({ key = "blood", state = (cleanAt >= 50 and gap >= 0) and "warn" or "fail",
              label = S.T("Row_Blood", "Blood volume"),
              value = S.T("Blood_RangeLive", "%1% now -> about %2% if nothing bleeds", math.floor(bf * 100 + 0.5), cleanAt),
              tip = S.T("Tip_BloodLive", "Blood is lost while you operate. A clean operation leaves about %2% of the %1% the patient has now. Every bleeder a step leaves open costs more each second (one minute of a heavy one: about %3% more) until you control it -- the monitor warns you and you can switch to stopping the bleeding at any time. Under 20% the heart can stop.",
                  math.floor(bf * 100 + 0.5), cleanAt, minute) })
    elseif bf then
        local function at(id) return math.max(0, math.floor((bf - S.gradeLoss(id)) * 100 + 0.5)) end
        local failedAt = at("Failed")
        row({ key = "blood", state = (failedAt >= 50 and gap >= 0) and "warn" or "fail",
              label = S.T("Row_Blood", "Blood volume"),
              value = S.T("Blood_Range", "%1% now -> %2% / %3% / %4%", math.floor(bf * 100 + 0.5), at("Excellent"), at("Fair"), failedAt),
              tip = S.T("Tip_BloodGrades", "Every operation costs blood by how well it goes: excellent -10%, good -20%, fair -30%, poor -40%, failed -50% (of full volume). From the %1% the patient has now: %2% after an excellent one, %3% after a fair one, %4% after a failure. Under 20% the heart can stop. Several operations in a row add up.",
                  math.floor(bf * 100 + 0.5), at("Excellent"), at("Fair"), failedAt) })
    end

    -- some operations cannot be done on yourself
    if doctor == patient and S.NO_SELF[sid] then
        local bypass = S.privileged(doctor)
        row({ key = "self", required = true, state = bypass and "warn" or "fail",
              label = S.T("Row_Self", "On yourself"),
              value = bypass and S.T("Self_Bypass", "Allowed (debug / admin)") or S.T("Self_No", "Not possible"),
              tip = S.T("Tip_Self", "Nobody can open their own chest, abdomen or skull, run their own dialysis or gene therapy. Another player has to operate.") })
    end

    -- position
    local dist = S.distance(doctor, patient)
    row({ key = "distance", required = true, state = dist <= S.MAX_DISTANCE and "ok" or "fail",
          label = S.T("Row_Patient", "Patient"),
          value = doctor == patient and S.T("Self", "Yourself (harder)") or (call(patient, "getDisplayName") or call(patient, "getUsername") or "?"),
          tip = S.T("Tip_Patient", "Stay next to the patient. Operating on yourself makes every step shakier.") })
    return r
end

-- ---------------------------------------------------------------- quality
-- steps: { [n] = score 0..1 }; returns 0..1
function S.quality(sid, scores, toolQ, steps)
    local s = S.Surgeries[sid]
    if not s then return 0 end
    local sum, wsum = 0, 0
    for n, pid in ipairs(steps or s.steps) do
        local w = S.Procedures[pid].weight or 1
        local v = tonumber(scores and scores[n]) or 0
        if v < 0 then v = 0 elseif v > 1 then v = 1 end
        sum = sum + v * w
        wsum = wsum + w
    end
    local q = wsum > 0 and sum / wsum or 0
    -- toolQ = the starting quality (S.evaluate: improvised instruments)
    return q * math.max(0, math.min(1, toolQ or 1))
end

-- Difficulty knobs for the minigames (client) from who operates and how.
-- Round 2026-10-10: the RECOMMENDED level of the operation is the middle
-- (skill 0.5). Every level above makes it easier, every level below much
-- harder: narrower windows (k < 1), shakier hands, less time.
--   skill -- 0..1, the games' old knob (windows, timers)
--   k     -- multiplier on every tolerance / target band (0.35 .. 1.5)
--   under -- levels below the recommended one (0 when at or above)
--   tools -- { slot = quality 0..1 } of the instruments found (S.evaluate);
--            each game reads the one of its own step (Procedures[].tool)
function S.difficulty(doctor, patient, anesthesia, toolQ, sid, slots)
    local gap = sid and S.skillGap(doctor, sid) or (S.firstAid(doctor) - 4)
    local skill
    if gap >= 0 then skill = 0.5 + 0.1 * gap else skill = 0.5 + 0.17 * gap end
    skill = math.max(0, math.min(1, skill))
    local under = math.max(0, -gap)
    local over = math.max(0, gap)
    local k = math.max(0.35, math.min(1.5, (1 + 0.08 * over) / (1 + 0.22 * under)))
    -- sandbox SurgeryDifficultyMultiplier: 2 = every window half as wide
    local dm = S.Live and S.Live.opt and tonumber(S.Live.opt("SurgeryDifficultyMultiplier", 1.0)) or 1
    if dm and dm > 0 then k = math.max(0.25, math.min(1.6, k / dm)) end
    local shake = (1 - (anesthesia or 0)) * 0.8 + ((doctor == patient) and 0.5 or 0) + 0.12 * under
    local tools = {}
    for slotId, f in pairs(slots or {}) do
        if type(f) == "table" and tonumber(f.q) then tools[slotId] = tonumber(f.q) end
    end
    return {
        skill = skill,                                   -- 0..1 wider windows / slower timers
        shake = math.min(1.6, shake),                    -- patient movement + unsure hands
        tool = toolQ or 1,
        k = k, under = under, gap = gap,
        tools = tools,
    }
end

-- ---------------------------------------------------------------- risks (consent form)
-- What can go wrong, why, and how badly -- shown to the PATIENT before they
-- agree (owner, 2026-10-10). Sent over the network as keys and numbers, so
-- each client shows it in its own language:
--   { k = key, lv = 1 low | 2 moderate | 3 high | 4 life-threatening, a = { n1, n2, n3 } }
-- Text: UI_HomeMedic_Surg_Risk_<k> (what, how much) and
--       UI_HomeMedic_Surg_RiskWhy_<k> (why) -- both take exactly 3 arguments.
S.RISK_SPECIFIC = {
    amputation = 4, experimental = 4, neurosurgery = 4,
    thoracic = 3, organ_salvage = 3, blood_purification = 2,
    parasite_extraction = 2, debridement = 1, abscess_drainage = 1, foreign_body = 1,
}
function S.risks(doctor, patient, sid, ev)
    local s = S.Surgeries[sid]
    local out = {}
    if not s then return out end
    ev = ev or {}
    local function add(k, lv, a1, a2, a3)
        out[#out + 1] = { k = k, lv = lv, a = { tonumber(a1) or 0, tonumber(a2) or 0, tonumber(a3) or 0 } }
    end
    local gap, fa, rec, know = S.skillGap(doctor, sid)
    local pct = function(v) return math.floor((tonumber(v) or 0) * 100 + 0.5) end
    -- what this operation is
    add("op_" .. sid, S.RISK_SPECIFIC[sid] or 2, 0, 0, 0)
    -- the surgeon
    if gap < 0 then add("skill", gap >= -2 and 3 or 4, fa, rec, -gap) end
    if not know then add("knowledge", 3, S.KNOWLEDGE_GAP, 0, 0) end
    -- blood
    local bf = ev.bloodNow or S.bloodFraction(patient)
    if bf and S.Live and S.Live.dynamicBleeding and S.Live.dynamicBleeding() then
        local cleanAt, minute = S.liveBloodEstimate(patient, sid, nil, bf)
        add("bloodlive", (cleanAt < 50 or gap < 0) and 4 or 3, cleanAt, minute, pct(bf))
        if bf < 0.75 then add("lowblood", 4, pct(bf), 0, 0) end
    elseif bf then
        local function left(id) return math.max(0, bf - S.gradeLoss(id)) end
        local lv = (left("Failed") < 0.35 or gap < 0) and 4 or 3
        add("blood", lv, pct(left("Excellent")), pct(left("Fair")), pct(left("Failed")))
        if bf < 0.75 then add("lowblood", 4, pct(bf), 0, 0) end
    end
    -- phase 8: a poor place
    if ev.envScore and ev.envScore < 35 then add("environment", 2, ev.envScore, 0, 0) end
    -- Surgery 2.0: alcohol is a risk (thin blood, aspiration), not pain relief
    if ev.drunkRisk then add("alcohol", 3, math.floor(((S.Live and S.Live.CFG.DRUNK_BLEED or 1.25) - 1) * 100 + 0.5), 0, 0) end
    -- a serious complication, whoever operates
    local comp = S.complicationChance(gap)
    add("complication", comp >= 15 and 4 or (comp >= 6 and 3 or 2), math.floor(comp + 0.5), pct(S.COMPLICATION_COST), 0)
    -- infection
    local asep = tonumber(ev.asepsis) or 0
    local needle = s.steps[1] ~= "P01"
    local ssi = (1 - asep) * 60 * (needle and 0.5 or 1)
    add("infection", ssi >= 25 and 3 or (ssi >= 10 and 2 or 1), math.floor(ssi + 0.5), pct(asep), 0)
    -- pain
    local an = tonumber(ev.anesthesia) or 0
    if an < 0.6 then add("pain", an < 0.3 and 3 or 2, pct(an), s.pain or 0, 0) end
    -- a full stomach
    if (tonumber(ev.aspiration) or 0) > 0 then add("aspiration", 3, ev.aspiration, 0, 0) end
    -- improvised instruments
    if (tonumber(ev.toolQ) or 1) < 0.999 then add("tools", 2, pct(ev.toolQ), 0, 0) end
    -- on yourself
    if doctor == patient then add("self", 2, 0, 0, 0) end
    table.sort(out, function(x, y) if x.lv ~= y.lv then return x.lv > y.lv end return x.k < y.k end)
    return out
end

function S.riskLevel(list)
    local m = 1
    for _, r in ipairs(list or {}) do if (tonumber(r.lv) or 1) > m then m = tonumber(r.lv) end end
    return m
end

return S
