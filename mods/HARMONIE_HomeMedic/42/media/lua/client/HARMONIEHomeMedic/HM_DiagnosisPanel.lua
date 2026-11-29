--[[
    HARMONIE - Home Medic : "Diagnosis" tab of the medical window (client)

    Request 2026-10-01 -- a diagnosis game: the doctor ticks the signs the
    patient shows; the candidate list shows every illness that causes any of
    them, the most matching first (2026-11-07; it was: only those causing all
    of them) (HM_Diagnosis.DISEASES, built from what each illness really
    does in game). Illnesses the doctor does not know stay "Unknown" and
    cannot be picked. Picking one the patient really has records the
    diagnosis (server-checked); from then on the medical window names it.
    Until then every illness shows as Unknown, on every tab.

    The right column, "Findings", shows what each DIAGNOSED illness is doing
    to the body now (its own stage effects) and blood loss. Works for
    another player too (EHR's remote exam snapshot). Both columns scroll
    with the wheel; hover tests use the drawn (scrolled) coordinates.
]]--

require "HARMONIEHomeMedic/HM_Text"
require "ExtensiveHealth/EHR_HealthPanelUI"
require "HARMONIEHomeMedic/Surgery/HM_Surgery"
require "HARMONIEHomeMedic/HM_Diagnosis"
require "HARMONIEHomeMedic/HM_Stats"
require "HARMONIEHomeMedic/HM_DiagnoseResultUI"
require "HARMONIEHomeMedic/HM_MedPick"
pcall(require, "HARMONIE_UIKit")
local S = HM_Surgery
local D = HM_Diagnosis
D.Client = D.Client or {}
local C = D.Client

local FONT, FONT_M = UIFont.Small, UIFont.Medium
local function fh(f) return getTextManager():getFontHeight(f or FONT) end
local function tw(t, f) return getTextManager():MeasureStringX(f or FONT, t or "") end
local function L(key, fallback, ...)
    return HM_Text("UI_HomeMedic_Diag_" .. key, fallback or key, ...)
end
local function pct(v) return math.floor((tonumber(v) or 0) * 100 + 0.5) end
local function num(v) return string.format("%.1f", tonumber(v) or 0) end
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end

local function wrap(text, width) return S.wrap(text, width, FONT) end

-- ------------------------------------------------------------- effects
-- stage-effect field -> readable line (nil = not shown)
local FIELD = {
    staminaPenalty = function(v) return v > 0 and L("Stamina", "Endurance -%1%", pct(v)) end,
    enduranceCap = function(v) return v > 0 and v < 1 and L("EnduranceCap", "Endurance capped at %1%", pct(v)) end,
    fatigueDrain = function(v) return v > 0 and L("Fatigue", "Tiring faster") end,
    fatigueCap = function(v) return v > 0 and L("FatigueCap", "Tiredness up to %1%", pct(v)) end,
    fatigueTarget = function(v) return v > 0 and L("FatigueCap", "Tiredness up to %1%", pct(v)) end,
    movementPenalty = function(v) return v > 0 and L("Movement", "Movement -%1%", pct(v)) end,
    canSprint = function(v) return v == false and L("NoSprint", "Cannot sprint") end,
    thirstDrain = function(v) return v > 0 and L("Thirst", "Thirst rises faster") end,
    hungerDrain = function(v) return v > 0 and L("Hunger", "Hunger rises faster") end,
    vomitChance = function(v) return v > 0 and L("Vomit", "Vomiting") end,
    coughingChance = function(v) return v > 0 and L("Cough", "Coughing (the noise draws zombies)") end,
    coughIntervalHours = function(v) return v > 0 and L("Cough", "Coughing (the noise draws zombies)") end,
    coughBlood = function(v) return v and L("CoughBlood", "Coughing up blood") end,
    sneezeIntervalHours = function(v) return v > 0 and L("Sneeze", "Sneezing (noise)") end,
    healthDrainPerHour = function(v) return v > 0 and L("HealthDrain", "Health -%1 per hour", num(v)) end,
    healthDamagePerHour = function(v) return v > 0 and L("HealthDrain", "Health -%1 per hour", num(v)) end,
    healthCap = function(v) return v > 0 and L("HealthCap", "Health capped at %1", math.floor(v <= 1 and v * 100 or v)) end,
    minHealth = function(v) return v < 100 and L("MinHealth", "Can bring health down to %1", math.floor(v)) end,
    confusionChance = function(v) return v > 0 and L("Confusion", "Confusion") end,
    dizzinessChance = function(v) return v > 0 and L("Dizziness", "Dizziness") end,
    painLevel = function(v) return v > 0 and L("Pain", "Pain %1", math.floor(v <= 1 and v * 100 or v)) end,
    painBonus = function(v) return v > 0 and L("PainPlus", "Pain +%1", math.floor(v)) end,
    chestPain = function(v) return v and v ~= 0 and L("ChestPain", "Chest pain") end,
    abdominalPain = function(v) return v and v ~= 0 and L("AbdominalPain", "Abdominal pain") end,
    bloodLoss = function(v) return v and v ~= 0 and L("BloodLoss", "Losing blood") end,
    collapseChance = function(v) return v > 0 and L("Collapse", "May collapse") end,
    jawStiffness = function(v) return v and v ~= 0 and L("Jaw", "Lockjaw: hard to eat") end,
    feverLevel = function(v) return v > 0 and L("Fever", "Fever") end,
    feverTemp = function(v) return v > 0 and L("FeverTemp", "Fever %1 C", num(v)) end,
    feverTarget = function(v) return v > 0 and L("FeverTemp", "Fever %1 C", num(v)) end,
    feverBonus = function(v) return v > 0 and L("FeverPlus", "Fever +%1%", pct(v)) end,
    coldStrength = function(v) return v > 0 and L("Cold", "Cold symptoms") end,
    breathingDifficulty = function(v) return v and v ~= 0 and L("Breath", "Short of breath") end,
    meleePenalty = function(v) return v > 0 and L("Melee", "Melee -%1%", pct(v)) end,
    spasmChance = function(v) return v > 0 and L("Spasm", "Muscle spasms") end,
    blackoutChance = function(v) return v > 0 and L("Blackout", "Blackouts") end,
    healingPenalty = function(v) return v > 0 and L("Healing", "Wound healing -%1%", pct(v)) end,
}
local ORDER = {
    "healthDrainPerHour", "healthDamagePerHour", "healthCap", "minHealth", "bloodLoss", "staminaPenalty", "enduranceCap",
    "movementPenalty", "canSprint", "meleePenalty", "fatigueDrain", "fatigueCap", "fatigueTarget", "feverLevel", "feverTemp",
    "feverTarget", "feverBonus", "painLevel", "painBonus", "chestPain", "abdominalPain", "healingPenalty", "breathingDifficulty",
    "coughingChance", "coughIntervalHours", "coughBlood", "sneezeIntervalHours", "vomitChance", "thirstDrain", "hungerDrain",
    "confusionChance", "dizzinessChance", "collapseChance", "blackoutChance", "spasmChance", "jawStiffness", "coldStrength",
}

local function effectLines(eff)
    local out, seen = {}, {}
    if type(eff) ~= "table" then return out end
    for _, k in ipairs(ORDER) do
        local v = eff[k]
        if v ~= nil and FIELD[k] then
            local ok, line = pcall(FIELD[k], type(v) == "number" and v or v)
            if ok and line and not seen[line] then seen[line] = true; out[#out + 1] = line end
        end
    end
    return out
end

local function codex(id, field)
    local k = "UI_EHR_Codex_" .. tostring(id):gsub("[^%w_]", "_") .. "_" .. field
    local t = getText and getText(k)
    if t and t ~= k then return t end
    return nil
end

local function statusFor(panel, id, exam, treating)
    if S.isHeld(panel.player, id, exam) then return L("Held", "AWAITING SURGERY"), { 0.45, 0.70, 1.0 } end
    if treating then return L("Treating", "TREATING"), { 0.35, 0.85, 0.45 } end
    if S.needsSurgery(panel.player, id, exam) then return L("NeedsSurgery", "NEEDS SURGERY"), { 0.95, 0.45, 0.25 } end
    return L("Untreated", "UNTREATED"), { 0.95, 0.75, 0.25 }
end

local function surgeryHint(id)
    local list = S.surgeriesFor(id)
    if #list == 0 then return nil end
    local names = {}
    for _, sid in ipairs(list) do names[#names + 1] = S.T("Name_" .. sid, sid) end
    local from = S.SURGICAL[id]
    if from then return L("SurgeryFrom", "Surgery needed from stage %1: %2", from, table.concat(names, ", ")) end
    return L("SurgeryOption", "Surgery option: %1", table.concat(names, ", "))
end

-- ------------------------------------------------------------- data
local function source(panel)
    local exam = panel.isRemoteHealthPanel and panel.remoteExamData or nil
    local md = panel.player and panel.player.getModData and panel.player:getModData() or {}
    local function get(key)
        if exam then return exam[key] end
        return md[key]
    end
    return get, exam
end

-- doctor, patient, exam snapshot of this panel
local function parties(panel)
    local exam = panel.isRemoteHealthPanel and panel.remoteExamData or nil
    local doctor = panel.isRemoteHealthPanel and panel.remoteDoctor or panel.player
    return doctor, panel.player, exam
end

local function diseaseName(id)
    local t = codex(id, "Name")
    if t then return t end
    local F = EHR and EHR.DiseaseFlyers
    if F and F.GetDiseaseFriendlyName then
        local ok, n = pcall(F.GetDiseaseFriendlyName, id)
        if ok and n and n ~= "" and n ~= id then return n end
    end
    return S.T("Cond_" .. id, id)
end
C.diseaseName = diseaseName

local function tagName(tag) return L("Tag_" .. tag, tag) end
C.tagName = tagName
C.effectLines = effectLines

-- R59: what an illness does at a stage, in the diagnosis chips' words
-- (HM_Diagnosis.STAGE_SIGNS) + the real numbers of its stage table
-- -> { "Signs: a, b, c", "Health -1 per hour", ... }
function C.signText(id, tags)
    local names = {}
    local notes = D.SIGN_NOTES and D.SIGN_NOTES[id] or {}
    for _, t in ipairs(tags or {}) do
        local n = tagName(t)
        if notes[t] then n = n .. " (" .. HM_Text("UI_HomeMedic_Hb_Note_" .. notes[t], notes[t]) .. ")" end
        names[#names + 1] = n
    end
    return table.concat(names, " / ")   -- (sign names have commas in them)
end
function C.stageLines(id, stage)
    local out = {}
    local tags = D.stageSigns(id, stage)
    if #tags > 0 then
        out[#out + 1] = L("SignsNow", "Signs: %1", C.signText(id, tags))
    else
        out[#out + 1] = L("NoSignsYet", "No signs yet (it is still incubating)")
    end
    local tbl, fields = D.realEffects(id, stage)
    if tbl then
        local seen = {}
        for _, k in ipairs(fields) do
            local v = tbl[k]
            if v ~= nil and FIELD[k] then
                local ok, line = pcall(FIELD[k], v)
                if ok and line and not seen[line] then seen[line] = true; out[#out + 1] = line end
            end
        end
    end
    return out
end

-- the card's tooltip: the handbook's treatment text (real medicines and
-- care, R59), else EHR's codex note
local function treatTip(id)
    local H = HM_Handbook
    if H and H.treatment then
        local ok, t = pcall(H.treatment, id)
        if ok and t and t ~= "" then return t end
    end
    return codex(id, "Treatment") or ""
end

-- -> cards { title, stage, status, statusColor, lines, tip } of DIAGNOSED
-- illnesses (+ blood loss), and how many illnesses are still undiagnosed
function EHR_HealthPanelUI:collectDiagnosis()
    local get, exam = source(self)
    local _, patient = parties(self)
    local cards, unknown = {}, 0
    local med = get("EHR_Medication")
    local treatments = type(med) == "table" and med.activeTreatments or {}
    local function seen(id)
        if D.isDiagnosed(patient, id, exam) then return true end
        unknown = unknown + 1
        -- HTS 1.3.6: say why (once per illness and record state)
        local data = exam and exam[D.KEY] or D.store(patient)
        local rec = type(data) == "table" and data[id] or nil
        if HMLogOnce then
            HMLogOnce("dxunk:" .. tostring(id) .. ":" .. tostring(rec), "DiagnoseUI", "%s: %s counted as undiagnosed (record %s, %s)", HMLogName(patient), tostring(id),
                tostring(rec), exam and "remote exam" or "own data")
        end
        return false
    end

    -- EHR diseases
    local dis = get("EHR_Disease")
    local active = type(dis) == "table" and dis.active or {}
    local ids = {}
    for id in pairs(active) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, rawId in ipairs(ids) do
        local e = active[rawId]
        local id = D.normalize(rawId)
        if type(e) == "table" and (not D.gated(id) or seen(id)) then
            local stage = tonumber(e.stage) or 1
            local lines = D.STAGE_SIGNS[id] and C.stageLines(id, stage) or {}
            local status, col = statusFor(self, id, exam, treatments[rawId] ~= nil or treatments[id] ~= nil)
            local hint = surgeryHint(id)
            if hint then lines[#lines + 1] = hint end
            cards[#cards + 1] = { id = id, title = diseaseName(id), stage = stage, status = status, statusColor = col, lines = lines,
                tip = treatTip(id) }
        end
    end

    -- sepsis (own module)
    local sep = get("EHR_Sepsis")
    if type(sep) == "table" and (tonumber(sep.stage) or 0) > 0 and seen("sepsis") then
        local st = tonumber(sep.stage)
        local lines = C.stageLines("sepsis", st)
        local hint = surgeryHint("sepsis")
        if hint then lines[#lines + 1] = hint end
        local status, col = statusFor(self, "sepsis", exam, treatments.sepsis ~= nil)
        cards[#cards + 1] = { id = "sepsis", title = diseaseName("sepsis"), stage = st, status = status, statusColor = col,
            lines = lines, tip = treatTip("sepsis") }
    end

    -- infected wounds (per body part; one diagnosis covers them all)
    local wi = get("EHR_WoundInfection")
    if type(wi) == "table" and type(wi.parts) == "table" and D.isActive(get, "wound_infection", patient, exam)
            and seen("wound_infection") then
        for part, pd in pairs(wi.parts) do
            local st = type(pd) == "table" and tonumber(pd.stage) or 0
            if st > 0 then
                local lines = C.stageLines("wound_infection", st)
                lines[#lines + 1] = surgeryHint("wound_infection")
                local where = part
                if BodyPartType and BodyPartType.FromString and BodyPartType.getDisplayName then
                    local okT, t = pcall(BodyPartType.FromString, part)
                    if okT and t then where = BodyPartType.getDisplayName(t) or part end
                end
                cards[#cards + 1] = { id = "wound_infection", title = diseaseName("wound_infection") .. " - " .. tostring(where), stage = st,
                    status = treatments.wound_infection and L("Treating", "TREATING") or L("Untreated", "UNTREATED"),
                    statusColor = treatments.wound_infection and { 0.35, 0.85, 0.45 } or { 0.95, 0.75, 0.25 },
                    lines = lines, tip = treatTip("wound_infection") }
            end
        end
    end

    -- blood loss
    local B = HARMONIE_HomeMedic_BloodImpact
    local blood = get("EHR_Blood")
    if type(blood) == "table" and tonumber(blood.currentVolume) and tonumber(blood.maxVolume) and blood.maxVolume > 0 then
        local f = blood.currentVolume / blood.maxVolume
        local t = EHR and EHR.Blood and EHR.Blood.GetThresholds and EHR.Blood.GetThresholds() or {}
        local healthy = tonumber(t.healthy) or 0.85
        if f < healthy then
            local lines = { L("BloodLevel", "Blood %1% (%2 mL)", pct(f), math.floor(blood.currentVolume)) }
            if B and B.enduranceCap then
                local ok, cap = pcall(B.enduranceCap, f)
                if ok and cap and cap < 1 then lines[#lines + 1] = L("EnduranceCap", "Endurance capped at %1%", pct(cap)) end
            end
            if f < (tonumber(t.moderate) or 0.70) then lines[#lines + 1] = L("Vision", "Vision darkens and throbs") end
            cards[#cards + 1] = { title = L("BloodLoss_Title", "Blood loss"), status = L("Untreated", "UNTREATED"),
                statusColor = { 0.95, 0.30, 0.28 }, lines = lines,
                tip = L("BloodTip", "Stop the bleeding, then transfuse or rest; blood slowly regenerates.") }
        end
    end

    -- Knox
    if D.isActive(get, "knox_infection", patient, exam) and seen("knox_infection") then
        cards[#cards + 1] = { id = "knox_infection", title = diseaseName("knox_infection"), status = L("Untreated", "UNTREATED"),
            statusColor = { 0.95, 0.30, 0.28 }, lines = { C.stageLines("knox_infection")[1], surgeryHint("knox") or "", surgeryHint("knox_bite") or "" },
            tip = codex("knox_infection", "Treatment") or "" }
    end
    return cards, unknown
end

-- ------------------------------------------------------------- requests
function C.send(panel, id)
    local doctor, patient = parties(panel)
    if not doctor or not patient then HMLog("DiagnoseUI", "diagnose %s: no doctor/patient", tostring(id)); return end
    HMLog("DiagnoseUI", "%s tries diagnosis %s on %s", HMLogName(doctor), tostring(id), HMLogName(patient))
    local args = { id = id }
    C.lastPanel = panel
    if isClient and isClient() then
        if patient ~= doctor then args.patientOnline = patient:getOnlineID() end
        sendClientCommand(doctor, D.MODULE, "Diagnose", args)
    else
        args.patientNum = patient.getPlayerNum and patient:getPlayerNum() or 0
        D.Server.Diagnose(doctor, args)
    end
end

function C.onServerCommand(module, command, args)
    if module ~= D.MODULE then return end
    args = args or {}
    if command == "Sync" then
        local p = getPlayer and getPlayer()
        local md = p and p:getModData()
        if md then md[D.KEY] = args.data or {} end
        HMLog("DiagnoseUI", "my diagnoses synced from the server")
        return
    end
    if command ~= "Result" then return end
    HMLog("DiagnoseUI", "diagnosis %s: %s%s", tostring(args.id), args.ok and "confirmed" or "denied", args.reason and (" (" .. tostring(args.reason) .. ")") or "")
    local panel = C.lastPanel
    local st = panel and panel.dxState
    if not st then HMLog("DiagnoseUI", "result arrived but the window is gone"); return end
    local name = diseaseName(args.id)
    if panel.hmDxResult and panel.hmDxResult.setResult then
        panel.hmDxResult:setResult(args.ok, args.reason, name)
    end
    if args.ok then
        if panel.isRemoteHealthPanel and type(panel.remoteExamData) == "table" then
            panel.remoteExamData[D.KEY] = args.data or {}
        elseif panel.player and panel.player.getModData then
            panel.player:getModData()[D.KEY] = args.data or {}
        end
        st.msg, st.msgColor = L("Confirmed", "Diagnosis: %1", name), { 0.35, 0.90, 0.45 }
        st.tags = {}
        panel.diagCacheAt = nil
    else
        local r = tostring(args.reason or "Wrong")
        st.msg = L("Denied_" .. r, "%1 does not fit this patient.", name)
        st.msgColor = { 0.95, 0.40, 0.30 }
        if r == "Wrong" then st.lockUntil = nowMs() + D.WRONG_LOCK_MS end
    end
end

if Events and Events.OnServerCommand and not C.registered then
    C.registered = true
    Events.OnServerCommand.Add(C.onServerCommand)
end

-- ------------------------------------------------------------- drawing
local function inside(mx, my, x, y, w, h) return mx >= x and mx <= x + w and my >= y and my <= y + h end

local function drawScrollbar(self, x, top, viewH, contentH, scroll, key, set)
    local maxScroll = math.max(0, contentH - viewH)
    if HARMONIE_Scroll and key then
        local c = EHR_HealthPanelUI.Colors
        -- HARMONIE (2026-10-11): the shared scroll bar -- drag it or the wheel
        HARMONIE_Scroll.bar(self, key, x - 1, top, 5, viewH, math.min(scroll, maxScroll), maxScroll, set,
            { c.accent.r, c.accent.g, c.accent.b }, { c.borderDim.r, c.borderDim.g, c.borderDim.b })
        return maxScroll
    end
    if maxScroll <= 0 then return 0 end
    local c = EHR_HealthPanelUI.Colors
    local barH = math.max(24, viewH * viewH / contentH)
    local barY = top + (viewH - barH) * (math.min(scroll, maxScroll) / maxScroll)
    self:drawRect(x, barY, 3, barH, 0.8, c.accent.r, c.accent.g, c.accent.b)
    return maxScroll
end

-- findings cards (right column)
-- ------------------------------------------------------------- shortcut buttons
-- A diagnosed illness gets "Handbook" and (when an operation treats it)
-- "Surgery" buttons, on the first tab's rows and on the Diagnosis cards.
-- -> list of { label, action, sid, id, hot }
function C.shortcuts(panel, id)
    local _, patient, exam = parties(panel)
    local out = { { label = L("Btn_Handbook", "Handbook"), action = "handbook", id = id } }
    -- 2026-11-16 (owner): a diagnosed illness goes straight on to its medicine
    if HM_MedPick then out[#out + 1] = { label = L("Btn_Medicine", "Use medicine"), action = "medicine", id = id, hot = true } end
    local list = S.surgeriesFor(id)
    if #list > 0 then
        local hot = S.needsSurgery(patient, id, exam) or S.isHeld(patient, id, exam)
        out[#out + 1] = { label = S.T("Btn_Surgery", "Surgery"), action = "surgery", sid = list[1], id = id, hot = hot }
    end
    return out
end

-- draw buttons right-aligned ending at rightX; -> hit boxes
function C.drawButtons(panel, list, rightX, by)
    local c = EHR_HealthPanelUI.Colors
    local bh = fh() + 8
    local mx, my = panel:getLocalMousePosition()
    local hits = {}
    local x = rightX
    for i = #list, 1, -1 do
        local b = list[i]
        local bw = tw(b.label) + 20
        x = x - bw
        local hov = mx >= x and mx <= x + bw and my >= by and my <= by + bh
        local bg = b.hot and c.accent or c.accentDark
        panel:drawRect(x, by, bw, bh, hov and 0.95 or (b.hot and 0.55 or 0.75), bg.r * (b.hot and 0.45 or 1), bg.g * (b.hot and 0.45 or 1), bg.b * (b.hot and 0.45 or 1))
        panel:drawRectBorder(x, by, bw, bh, 1, c.accent.r, c.accent.g, c.accent.b)
        panel:drawText(b.label, x + 10, by + 4, c.text.r, c.text.g, c.text.b, 1, FONT)
        hits[#hits + 1] = { x = x, y = by, w = bw, h = bh, action = b.action, sid = b.sid, id = b.id }
        x = x - 6
    end
    return hits
end

-- go where a button points
function C.go(panel, b)
    if b.action == "medicine" then
        if HM_MedPick then HM_MedPick.open(panel, b.id) end
        return
    end
    if b.action == "surgery" then panel.hmSurgerySelect = { sid = b.sid, id = b.id } end
    if b.action == "handbook" then
        panel.hmBookSelect = panel.hmBookSelect or {}
        panel.hmBookSelect.hmJournal = b.id
    end
    panel:setActiveTab(b.action)
end

local function drawCards(self, st, cards, x, w, top, viewH, mx, my)
    local c = EHR_HealthPanelUI.Colors
    local y = top - st.scrollR
    for _, card in ipairs(cards) do
        local lines = {}
        for _, l in ipairs(card.lines or {}) do
            if l and l ~= "" then for _, wl in ipairs(wrap("- " .. l, w - 24)) do lines[#lines + 1] = wl end end
        end
        local btns = card.id and C.shortcuts(self, card.id) or nil
        local h = 12 + fh(FONT_M) + 6 + #lines * (fh() + 2) + 10 + (btns and (fh() + 14) or 0)
        if y + h >= top and y <= top + viewH then
            local hovered = inside(mx, my, x, math.max(y, top), w, math.min(y + h, top + viewH) - math.max(y, top))
            self:drawRect(x, y, w, h - 6, hovered and 0.55 or 0.4, c.panelSoft.r, c.panelSoft.g, c.panelSoft.b)
            self:drawRectBorder(x, y, w, h - 6, 0.8, c.borderDim.r, c.borderDim.g, c.borderDim.b)
            local status = tostring(card.status or "")
            local sc = card.statusColor or { 1, 1, 1 }
            local statusW = tw(status, FONT)
            local title = tostring(card.title) .. (card.stage and ("  -  " .. L("Stage", "Stage %1", card.stage)) or "")
            title = S.fitText(title, w - statusW - 36, function(t) return tw(t, FONT_M) end, "")
            self:drawText(title, x + 10, y + 8, c.text.r, c.text.g, c.text.b, 1, FONT_M)
            self:drawText(status, x + w - 12 - statusW, y + 8 + (fh(FONT_M) - fh()) / 2, sc[1], sc[2], sc[3], 1, FONT)
            local ly = y + 12 + fh(FONT_M) + 4
            for _, l in ipairs(lines) do
                self:drawText(l, x + 14, ly, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT)
                ly = ly + fh() + 2
            end
            if btns then
                local by = y + h - 6 - (fh() + 8) - 8
                for _, hb in ipairs(C.drawButtons(self, btns, x + w - 10, by)) do
                    if hb.y + hb.h >= top and hb.y <= top + viewH then
                        hb.kind = "goto"
                        st.hits[#st.hits + 1] = hb
                    end
                end
            end
            if hovered and card.tip and card.tip ~= "" then st.tip = card.tip end
        end
        y = y + h
    end
    return y + st.scrollR - top
end

function EHR_HealthPanelUI:drawDiagnosisPanel()
    local c = EHR_HealthPanelUI.Colors
    local b = self:getTabContentBounds()
    local doctor, patient, exam = parties(self)
    local st = self.dxState
    if not st or st.patient ~= patient then
        st = { tags = {}, scrollL = 0, scrollR = 0, patient = patient }
        self.dxState = st
    end
    self:drawPanelFrame(b.x, b.y, b.w, b.h, L("Title", "DIAGNOSIS"), nil)
    if st.msg then
        local m = S.fitText(st.msg, b.w * 0.55, function(t) return tw(t, FONT) end)
        local mc = st.msgColor or { 1, 1, 1 }
        self:drawText(m, b.x + b.w - 16 - tw(m), b.y + 9, mc[1], mc[2], mc[3], 1, FONT)
    end

    local top, viewH = b.y + 48, b.h - 56
    -- HM 1.0.9 (owner 2026-11-18): three columns -- the signs (and first
    -- the causes) on the left, the likely illnesses in the MIDDLE, the
    -- findings on the right. Each column scrolls and is clipped on its own.
    local avail = b.w - 56
    local leftW = math.floor(avail * 0.37)
    local midW = math.floor(avail * 0.32)
    local lx = b.x + 14
    local cx0 = lx + leftW + 14
    local rx = cx0 + midW + 14
    local rw = b.x + b.w - 16 - rx
    local mx, my = self:getLocalMousePosition()
    local inView = my >= top and my <= top + viewH
    st.scrollM = st.scrollM or 0
    st.hits, st.tip, st.leftEdge, st.midEdge = {}, nil, rx - 7, cx0 - 7
    local function hit(x, y, w, h, kind, id)
        if y + h >= top and y <= top + viewH then st.hits[#st.hits + 1] = { x = x, y = y, w = w, h = h, kind = kind, id = id } end
    end
    local chipH = fh() + 8

    -- ---- left: causes, then signs
    self:setStencilRect(lx - 2, top, leftW + 4, viewH)
    local y = top - st.scrollL
    if not D.enabled() then
        for _, l in ipairs(wrap(L("Off", "Diagnosis is switched off on this server: every illness is named."), leftW)) do
            self:drawText(l, lx, y, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT); y = y + fh() + 2
        end
    end
    for _, l in ipairs(wrap(L("Intro", "Tick the signs the patient shows. The list shows every illness that causes any of them, the most matching first."), leftW)) do
        self:drawText(l, lx, y, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT); y = y + fh() + 2
    end

    y = y + 8
    local selected = 0
    local groups = { D.CAUSE_GROUP }
    for _, g in ipairs(D.GROUPS) do groups[#groups + 1] = g end
    for _, g in ipairs(groups) do
        if g and g.tags then
            self:drawText(L("Group_" .. g.id, g.id), lx, y, c.accent.r, c.accent.g, c.accent.b, 1, FONT)
            y = y + fh() + 4
            local x = lx
            for _, tag in ipairs(g.tags) do
                local label = tagName(tag)
                local w = math.min(leftW, tw(label) + 18)
                if x > lx and x + w > lx + leftW then x = lx; y = y + chipH + 6 end
                local on = st.tags[tag] == true
                if on then selected = selected + 1 end
                local hov = inView and inside(mx, my, x, y, w, chipH)
                local bg = on and c.accentDark or c.panelSoft
                local bd = on and c.accent or c.borderDim
                self:drawRect(x, y, w, chipH, on and 0.95 or (hov and 0.7 or 0.45), bg.r, bg.g, bg.b)
                self:drawRectBorder(x, y, w, chipH, on and 1 or 0.8, bd.r, bd.g, bd.b)
                local tc = on and c.text or (hov and c.text or c.textDim)
                self:drawText(S.fitText(label, w - 12, function(t) return tw(t) end), x + 9, y + 4, tc.r, tc.g, tc.b, 1, FONT)
                if hov then
                    -- a sign: where it is read; a cause: what it means
                    local key = (D.CAUSE_TAG and D.CAUSE_TAG[tag]) and ("UI_HomeMedic_Diag_CauseTip_" .. tag) or ("UI_HomeMedic_SignWhere_" .. tag)
                    local where = HM_Text(key, "")
                    st.tip = label .. (where ~= "" and ("\n" .. where) or "")
                end
                hit(x, y, w, chipH, "tag", tag)
                x = x + w + 6
            end
            y = y + chipH + 12
        end
    end
    local contentL = y + st.scrollL - top + 8
    self:clearStencilRect()
    st.maxL = drawScrollbar(self, lx + leftW + 4, top, viewH, contentL, st.scrollL, "dxL", function(v) st.scrollL = v end)
    if st.scrollL > st.maxL then st.scrollL = st.maxL end
    self:drawRect(cx0 - 8, top, 1, viewH, 0.5, c.borderDim.r, c.borderDim.g, c.borderDim.b)

    -- ---- middle: the likely illnesses
    self:setStencilRect(cx0 - 2, top, midW + 4, viewH)
    y = top - st.scrollM
    local head = L("Candidates", "Possible illnesses")
    self:drawText(S.fitText(head, midW - 70, function(t) return tw(t, FONT_M) end), cx0, y, c.text.r, c.text.g, c.text.b, 1, FONT_M)
    if selected > 0 then
        local clear = L("Clear", "Clear")
        local cw = tw(clear) + 16
        local ccx = cx0 + midW - cw
        local hov = inView and inside(mx, my, ccx, y, cw, chipH)
        self:drawRectBorder(ccx, y, cw, chipH, hov and 1 or 0.7, c.border.r, c.border.g, c.border.b)
        self:drawText(clear, ccx + 8, y + 4, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT)
        hit(ccx, y, cw, chipH, "clear")
    end
    y = y + math.max(fh(FONT_M), chipH) + 6
    if selected == 0 then
        for _, l in ipairs(wrap(L("PickSigns", "Pick at least one sign."), midW)) do
            self:drawText(l, cx0, y, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT); y = y + fh() + 2
        end
    else
        local list, hits, picked = D.candidates(st.tags)
        if st.loggedPick ~= picked .. ":" .. #list then
            st.loggedPick = picked .. ":" .. #list
            HMLog("Diagnosis", "%d signs / causes ticked: %d possible illnesses (any of them)", picked, #list)
        end
        if #list == 0 then
            for _, l in ipairs(wrap(L("NoMatch", "No illness causes these signs."), midW)) do
                self:drawText(l, cx0, y, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT); y = y + fh() + 2
            end
        end
        local locked = (st.lockUntil or 0) > nowMs()
        -- two lines a row: the name, then the matches and the button
        local rowH = fh(FONT_M) + chipH + 14
        for _, id in ipairs(list) do
            local known = D.knows(doctor, id)
            local done = known and D.isDiagnosed(patient, id, exam) and D.isActive(D.getter(patient, exam), id, patient, exam)
            local hov = inView and inside(mx, my, cx0, y, midW, rowH)
            self:drawRect(cx0, y, midW, rowH - 4, hov and 0.55 or 0.35, c.panelSoft.r, c.panelSoft.g, c.panelSoft.b)
            self:drawRectBorder(cx0, y, midW, rowH - 4, 0.7, c.borderDim.r, c.borderDim.g, c.borderDim.b)
            local btn, btnColor
            if done then
                btn, btnColor = L("Done", "DIAGNOSED"), c.green
            elseif not known then
                btn, btnColor = "?", c.textDim
            elseif locked then
                btn, btnColor = L("Wait", "Wait %1s", math.ceil(((st.lockUntil or 0) - nowMs()) / 1000)), c.textDim
            else
                btn, btnColor = L("Diagnose", "Diagnose"), c.yellow
            end
            local name = known and diseaseName(id) or L("Unknown", "Unknown illness")
            local nc = known and c.text or c.textDim
            self:drawText(S.fitText(name, midW - 20, function(t) return tw(t, FONT_M) end), cx0 + 10, y + 4, nc.r, nc.g, nc.b, 1, FONT_M)
            local mt = L("Matches", "%1/%2 signs", (hits and hits[id]) or 0, picked or 0)
            local full = hits and picked and hits[id] == picked
            local mc = full and c.green or c.textDim
            local ly2 = y + fh(FONT_M) + 8
            self:drawText(mt, cx0 + 10, ly2 + 4, mc.r, mc.g, mc.b, 1, FONT)
            local bw = tw(btn) + 16
            local bx = cx0 + midW - bw - 6
            local canPick = known and not done and not locked
            local bh = canPick and inView and inside(mx, my, bx, ly2, bw, chipH)
            if canPick then
                self:drawRect(bx, ly2, bw, chipH, bh and 0.9 or 0.6, c.accentDark.r, c.accentDark.g, c.accentDark.b)
                self:drawRectBorder(bx, ly2, bw, chipH, 1, c.accent.r, c.accent.g, c.accent.b)
                hit(bx, ly2, bw, chipH, "pick", id)
            end
            self:drawText(btn, bx + 8, ly2 + 4, btnColor.r, btnColor.g, btnColor.b, 1, FONT)
            if hov then
                st.tip = known and ((HM_Handbook and HM_Handbook.symptoms(id)) or codex(id, "Symptoms") or "") or L("UnknownTip", "You do not know this illness yet: read its flyer or reach First Aid 8.")
            end
            y = y + rowH
        end
    end
    local contentM = y + st.scrollM - top + 8
    self:clearStencilRect()
    st.maxM = drawScrollbar(self, cx0 + midW + 4, top, viewH, contentM, st.scrollM, "dxM", function(v) st.scrollM = v end)
    if st.scrollM > st.maxM then st.scrollM = st.maxM end
    self:drawRect(rx - 8, top, 1, viewH, 0.5, c.borderDim.r, c.borderDim.g, c.borderDim.b)

    -- ---- right: findings
    if self.diagCacheAt == nil or (nowMs() - self.diagCacheAt) > 500 then
        self.diagCards, self.diagUnknown = self:collectDiagnosis()
        self.diagCacheAt = nowMs()
    end
    self:setStencilRect(rx, top, rw, viewH)
    self:drawText(L("Findings", "Findings"), rx, top - st.scrollR, c.text.r, c.text.g, c.text.b, 1, FONT_M)
    local cards = {}
    if (self.diagUnknown or 0) > 0 then
        cards[1] = { title = L("Undiagnosed", "Undiagnosed illness x%1", self.diagUnknown), status = "?",
            statusColor = { 0.95, 0.75, 0.25 }, lines = { L("UndiagnosedHint", "Find it with the signs on the left.") } }
    end
    for _, card in ipairs(self.diagCards or {}) do cards[#cards + 1] = card end
    if #cards == 0 then
        self:drawText(L("Healthy", "No active conditions."), rx, top + fh(FONT_M) + 8 - st.scrollR, c.textDim.r, c.textDim.g, c.textDim.b, 1, FONT)
    end
    st.scrollR = st.scrollR or 0
    local saved = st.scrollR
    st.scrollR = saved - (fh(FONT_M) + 8)
    local contentR = drawCards(self, st, cards, rx, rw - 8, top, viewH, mx, my) + fh(FONT_M) + 8
    st.scrollR = saved
    self:clearStencilRect()
    st.maxR = drawScrollbar(self, b.x + b.w - 7, top, viewH, contentR, st.scrollR, "dxR", function(v) st.scrollR = v end)
    if st.scrollR > st.maxR then st.scrollR = st.maxR end
end

function EHR_HealthPanelUI:onDiagnosisWheel(del)
    local st = self.dxState
    if not st then return false end
    local mx = self:getLocalMousePosition()
    if mx < (st.midEdge or 0) then
        if (st.maxL or 0) <= 0 then return false end
        st.scrollL = math.max(0, math.min(st.maxL, st.scrollL + del * 40))
    elseif mx < (st.leftEdge or 0) then
        if (st.maxM or 0) <= 0 then return false end
        st.scrollM = math.max(0, math.min(st.maxM, (st.scrollM or 0) + del * 40))
    else
        if (st.maxR or 0) <= 0 then return false end
        st.scrollR = math.max(0, math.min(st.maxR, st.scrollR + del * 40))
    end
    return true
end

function EHR_HealthPanelUI:onDiagnosisMouseDown(x, y)
    local st = self.dxState
    if not st or not st.hits then return false end
    local b = self:getTabContentBounds()
    if y < b.y + 48 or y > b.y + b.h - 8 then return false end
    for i = #st.hits, 1, -1 do
        local h = st.hits[i]
        if inside(x, y, h.x, h.y, h.w, h.h) then
            if h.kind == "tag" then
                st.tags[h.id] = not st.tags[h.id] or nil
            elseif h.kind == "goto" then
                C.go(self, h)
            elseif h.kind == "clear" then
                st.tags = {}
            elseif h.kind == "pick" then
                st.msg = nil
                local picked = {}
                for _, g in ipairs(D.GROUPS) do
                    for _, t in ipairs(g.tags) do if st.tags[t] then picked[#picked + 1] = t end end
                end
                if HM_DiagnoseResultUI then HM_DiagnoseResultUI.open(self, h.id, picked) end
                C.send(self, h.id)
            end
            if getSoundManager then pcall(function() getSoundManager():playUISound("UISelectListItem") end) end
            return true
        end
    end
    return false
end

function EHR_HealthPanelUI:drawDiagnosisTooltip()
    local st = self.dxState
    local text = st and st.tip
    if not text or text == "" then return end
    local c = EHR_HealthPanelUI.Colors
    local lines = wrap(text, 320)
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, tw(l)) end
    w = w + 16
    local h = #lines * (fh() + 2) + 12
    local mx, my = self:getLocalMousePosition()
    local x, y = mx + 16, my + 16
    if x + w > self.width - 4 then x = mx - w - 12 end
    if y + h > self.height - 4 then y = my - h - 12 end
    self:drawRect(x, y, w, h, 0.96, 0.015, 0.012, 0.012)
    self:drawRectBorder(x, y, w, h, 0.88, c.border.r, c.border.g, c.border.b)
    for i, l in ipairs(lines) do
        self:drawText(l, x + 8, y + 6 + (i - 1) * (fh() + 2), c.text.r, c.text.g, c.text.b, 1, FONT)
    end
end

EHR_HealthPanelUI.ExtraTabs = EHR_HealthPanelUI.ExtraTabs or {}
EHR_HealthPanelUI.ExtraTabs.diagnosis = {
    draw = function(panel) panel:drawDiagnosisPanel() end,
    render = function(panel) panel:drawDiagnosisTooltip() end,
    wheel = function(panel, del) return panel:onDiagnosisWheel(del) end,
    mouseDown = function(panel, x, y) return panel:onDiagnosisMouseDown(x, y) end,
}

-- ------------------------------------------------------------- names in the EHR windows
-- every gated illness reads "Unknown" until it is diagnosed
-- Two different states:
--   "Undiagnosed" -- the doctor knows this illness, nobody has diagnosed it
--                    yet: go to the Diagnosis tab.
--   "Unknown"     -- the doctor does not know this illness at all (no flyer,
--                    First Aid < 8): even the Diagnosis tab cannot name it.
local function unknownInfo(panel, info, id)
    local copy = {}
    for k, v in pairs(info) do copy[k] = v end
    local doctor = parties(panel)
    local known = doctor and D.knows(doctor, id)
    local name, detail
    if known then
        name = L("Undiagnosed_Name", "Undiagnosed illness")
        detail = L("UndiagnosedDetail", "Not diagnosed yet: use the Diagnosis tab.")
        copy.hmState = "undiagnosed"
    else
        local u = panel.getUnknownDiseaseInfo and panel:getUnknownDiseaseInfo(id) or {}
        name = u.displayName or L("Unknown", "Unknown illness")
        detail = L("UnknownDetail", "You do not know this illness (disease flyer or First Aid 8).")
        copy.hmState = "unknown"
    end
    copy.displayName, copy.realName, copy.sortName = name, name, name
    copy.canIdentify = false
    copy.iconKey = "unknown"
    copy.showStageSeverity, copy.showProgress, copy.showTreatmentStatus = false, false, false
    copy.statusText, copy.statusColor = nil, nil
    copy.detailText = detail
    copy.detailColor = known and EHR_HealthPanelUI.Colors.yellow or EHR_HealthPanelUI.Colors.textDim
    copy.hideProgressBar, copy.progressText = true, ""
    return copy
end
C.unknownInfo = unknownInfo

-- ------------------------------------------------------------- buttons on the first tab's illness rows
-- Undiagnosed -> "Diagnose" (Diagnosis tab). Diagnosed and at a stage that
-- needs surgery -> "Surgery" (Surgery tab, that operation selected).
local function rowButton(panel, diseaseId, disease, x, y, w, rowH)
    if type(disease) == "table" and (disease.isCorpseExposure or disease.isExposureCondition) then return end
    local id = D.normalize(type(disease) == "table" and disease.isKnox and "knox_infection" or diseaseId)
    if not D.gated(id) then return end
    local doctor, patient, exam = parties(panel)
    local list
    if D.enabled() and not D.isDiagnosed(patient, id, exam) then
        if not D.knows(doctor, id) then return end
        list = { { label = L("Btn_Diagnose", "Diagnose"), action = "diagnosis", id = id } }
    else
        list = C.shortcuts(panel, id)
    end
    local by = y + rowH - (fh() + 8) - 8
    panel.hmRowButtons = panel.hmRowButtons or {}
    for _, b in ipairs(C.drawButtons(panel, list, x + w - 12, by)) do table.insert(panel.hmRowButtons, b) end
end

local function installRowButtons()
    if EHR_HealthPanelUI.hmRowButtonsInstalled or not EHR_HealthPanelUI.drawDiseaseRow then return end
    EHR_HealthPanelUI.hmRowButtonsInstalled = true
    local origRow = EHR_HealthPanelUI.drawDiseaseRow
    function EHR_HealthPanelUI:drawDiseaseRow(diseaseId, disease, x, y, w)
        local used = origRow(self, diseaseId, disease, x, y, w)
        local rowH = (tonumber(used) or 98) - 10
        pcall(rowButton, self, diseaseId, disease, x, y, w, rowH)
        return used
    end
    local origPre = EHR_HealthPanelUI.prerender
    function EHR_HealthPanelUI:prerender()
        self.hmRowButtons = {}
        return origPre(self)
    end
    local origDown = EHR_HealthPanelUI.onMouseDown
    function EHR_HealthPanelUI:onMouseDown(x, y)
        if self.activeTab == "ehr" and not self.hmCollapsed then
            for _, b in ipairs(self.hmRowButtons or {}) do
                if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h and y >= self:getEHRContentTop() then
                    C.go(self, b)
                    return true
                end
            end
        end
        return origDown(self, x, y)
    end
end

local function install()
    if not EHR_HealthPanelUI or EHR_HealthPanelUI.harmonieDiagInstalled then return end
    EHR_HealthPanelUI.harmonieDiagInstalled = true
    local origInfo = EHR_HealthPanelUI.getDiseaseDisplayInfo
    if origInfo then
        function EHR_HealthPanelUI:getDiseaseDisplayInfo(diseaseId, disease)
            local info = origInfo(self, diseaseId, disease)
            if type(info) ~= "table" then return info end
            if type(disease) == "table" and (disease.isCorpseExposure or disease.isExposureCondition) then return info end
            local id = D.normalize(type(disease) == "table" and disease.isKnox and "knox_infection" or diseaseId)
            local _, patient, exam = parties(self)
            if D.gated(id) and not D.isDiagnosed(patient, id, exam) then return unknownInfo(self, info, id) end
            -- 2026-11-22 (owner: "why ??? for stage and severity when it is
            -- diagnosed"): a diagnosed illness shows its name, stage, severity,
            -- progress and treatment whatever the Doctor level (EHR: stage and
            -- severity from Doctor 4, progress from 6). Rows with their own
            -- detail (Knox, delirium, concussion) keep it.
            if D.enabled() and D.gated(id) and not (type(disease) == "table" and disease.isKnox) and not info.detailText then
                local copy = {}
                for k, v in pairs(info) do copy[k] = v end
                if not copy.canIdentify then
                    copy.canIdentify = true
                    copy.displayName, copy.sortName = copy.realName, copy.realName
                end
                copy.showStageSeverity = true
                if not copy.hideProgressBar then copy.showProgress = true end
                copy.showTreatmentStatus = true
                info = copy
            end
            if info.statusText then return info end
            if S.isHeld(self.player, id, exam) then
                local copy = {}
                for k, v in pairs(info) do copy[k] = v end
                copy.statusText = L("HeldShort", "AWAIT SURGERY")
                copy.statusColor = EHR_HealthPanelUI.Colors.blue
                return copy
            end
            return info
        end
    end
    -- a surgical treatment has no medicine item: EHR fell back to a "+" or to
    -- whatever item happened to match the operation's name. Draw the Surgery
    -- tab's own icon (square, made for this) instead.
    local origIcon = EHR_HealthPanelUI.drawMedicationIcon
    if origIcon then
        function EHR_HealthPanelUI:drawMedicationIcon(treatment, x, y, size)
            if type(treatment) == "table" and treatment.source == S.TREATMENT_SOURCE then
                self.hmSurgeryIcon = self.hmSurgeryIcon or (getTexture and getTexture("media/textures/HARMONIE_HomeMedic/tab_surgery.png")) or false
                if self.hmSurgeryIcon and self.drawTextureScaled then
                    self:drawTextureScaled(self.hmSurgeryIcon, x, y, size, size, 1, 1, 1, 1)
                    return
                end
            end
            return origIcon(self, treatment, x, y, size)
        end
    end
    local origName = EHR_HealthPanelUI.getTreatmentName
    if origName then
        function EHR_HealthPanelUI:getTreatmentName(treatment)
            if type(treatment) == "table" and treatment.source == S.TREATMENT_SOURCE and treatment.surgery then
                return S.T("Name_" .. treatment.surgery, treatment.surgery)
            end
            return origName(self, treatment)
        end
    end
end

install()
installRowButtons()
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(install)
    Events.OnGameStart.Add(installRowButtons)
end
