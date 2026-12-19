--[[
    HARMONIE - Home Medic : surgery windows (client)

    Body-part menu (vanilla health window, the EHR medical window, and the
    EHR window for another player) -> "Surgery" -> the PRE-OP window: one
    row per check with a short value; the explanation is a tooltip on hover
    (request: "คำอธิบายต่างๆปรากฏขึ้นเป็น tooltip เมื่อชี้ จะได้มีคำน้อยๆ").
    Start -> (below the recommended First Aid level: Start once more to
    confirm) -> the CONSENT form for the patient with every risk (on
    yourself / single player here, another player on their own screen,
    HM_SurgeryConsent.lua) -> the server re-checks and uses up the
    consumables -> the OPERATING window plays the procedures one after
    another while the doctor works (HM_SurgeryAction), sends the step
    scores and side effects, and shows the server's result.
]]--

require "ISUI/ISPanel"
require "ISUI/ISButton"
require "TimedActions/ISBaseTimedAction"
require "HARMONIEHomeMedic/Surgery/HM_Surgery"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryGames"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryGamesPrep"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryConsent"
pcall(require, "HARMONIE_UIKit")

local S = HM_Surgery
local G = HM_SurgeryGames
S.Client = S.Client or {}
local C = S.Client
local MODULE = "HARMONIE_HM_Surgery"
local FONT = UIFont.Small
local FONT_M = UIFont.Medium

local COL = {
    bg = { 0.012, 0.05, 0.068 }, panel = { 0.025, 0.085, 0.115 }, border = { 0.22, 0.72, 0.95 },  -- HM_Theme blue
    text = { 0.90, 0.93, 0.97 }, dim = { 0.60, 0.67, 0.74 },
    ok = { 0.35, 0.85, 0.45 }, warn = { 0.95, 0.75, 0.25 }, fail = { 0.95, 0.30, 0.28 }, info = { 0.45, 0.70, 1.0 },
    accent = { 0.3, 0.84, 1.0 },
}
local STATE_MARK = { ok = "+", warn = "!", fail = "x", info = "i" }

local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function fh(font) return getTextManager():getFontHeight(font or FONT) end
local function tw(text, font) return getTextManager():MeasureStringX(font or FONT, text or "") end

local function fit(text, maxW, font)
    return S.fitText(text, maxW, function(t) return tw(t, font) end)
end
C.fit = fit

local function send(command, args)
    if isClient and isClient() then
        sendClientCommand(C.doctor or getPlayer(), MODULE, command, args)
    elseif S.Server and S.Server[command] then
        S.Server[command](C.doctor or getPlayer(), args)
    end
end

-- ------------------------------------------------------------- tooltip
local function wrap(text, width) return S.wrap(text, width, FONT) end

local function drawTooltip(ui, text)
    if not text or text == "" then return end
    local lines = wrap(text, 300)
    if #lines == 0 then return end
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, tw(l)) end
    w = w + 16
    local h = #lines * fh() + 12
    local mx, my = ui:getMouseX() + 16, ui:getMouseY() + 16
    local sw = getCore():getScreenWidth()
    local sh = getCore():getScreenHeight()
    if ui:getAbsoluteX() + mx + w > sw then mx = mx - w - 24 end
    if ui:getAbsoluteY() + my + h > sh then my = my - h - 24 end
    ui:drawRect(mx, my, w, h, 0.96, 0.03, 0.03, 0.04)
    ui:drawRectBorder(mx, my, w, h, 1, COL.accent[1], COL.accent[2], COL.accent[3])
    for i, l in ipairs(lines) do
        ui:drawText(l, mx + 8, my + 6 + (i - 1) * fh(), COL.text[1], COL.text[2], COL.text[3], 1, FONT)
    end
end

-- ============================================================= PRE-OP
-- Layout is measured from the fonts (Thai lines are taller), the row list
-- scrolls with the wheel when it does not fit, and every hover test uses the
-- same scrolled coordinates as the drawing -- the tooltip always sits at the
-- mouse, scrolled or not.
-- illustration of each operation (tools/gen_surgery_cards.py), 256 x 144
local cardTex = {}
function C.cardTexture(sid)
    if not sid or not getTexture then return nil end
    if cardTex[sid] == nil then
        cardTex[sid] = getTexture("media/textures/HARMONIE_HomeMedic/surg/card_" .. sid .. ".png") or false
    end
    return cardTex[sid] or nil
end

HM_SurgeryPrepUI = ISPanel:derive("HM_SurgeryPrepUI")
local Prep = HM_SurgeryPrepUI

-- operations worth offering for this part: those with an indication (or
-- all of them for a patient whose data only the server can see)
function C.surgeriesFor(doctor, patient, bodyPart, exam)
    local list = {}
    local remote = not exam and S.isRemote(doctor, patient)
    for _, sid in ipairs(S.visibleOrder(doctor)) do
        local sd = S.Surgeries[sid]
        local partOk = not sd.parts
        if sd.parts then
            local pn = S.partName(bodyPart)
            for _, n in ipairs(sd.parts) do if n == pn then partOk = true end end
        end
        if sd.needsTOC and not S.tocAvailable() then partOk = false end
        if partOk and (#S.indications(patient, bodyPart, sid, exam) > 0 or (remote and S.hasWound(bodyPart))) then
            list[#list + 1] = sid
        end
    end
    return list
end

-- opts.embedded: a child view of the medical window's Surgery tab
-- (HM_SurgeryTab.lua): sized by the tab, no Close button, and the chip row
-- picks the body part (opts.parts = { {part=, name=} }) instead of the operation
function Prep:new(doctor, patient, bodyPart, sid, exam, list, opts)
    opts = opts or {}
    local w = opts.w or 620
    local o = ISPanel.new(self, opts.x or 0, opts.y or 0, w, opts.h or 300)
    o.doctor, o.patient, o.bodyPart, o.exam = doctor, patient, bodyPart, exam
    o.embedded = opts.embedded == true
    o.parts = opts.parts
    o.viewOnly = opts.viewOnly == true   -- 1.0.0: the patient does not need it -- look only
    o.partName = S.partName(bodyPart)
    o.list = list or { sid }
    o.sid = sid or o.list[1]
    o.moveWithMouse = not o.embedded
    o.backgroundColor = { r = COL.bg[1], g = COL.bg[2], b = COL.bg[3], a = 0.97 }
    o.borderColor = { r = COL.border[1], g = COL.border[2], b = COL.border[3], a = 1 }
    o.lastEval, o.scroll = 0, 0
    return o
end

function Prep:createChildren()
    ISPanel.createChildren(self)
    local bh = fh() + 12
    self.startBtn = ISButton:new(0, 0, 120, bh, S.T("Start", "Start"), self, Prep.onStart)
    self.startBtn:initialise(); self:addChild(self.startBtn)
    self.closeBtn = ISButton:new(0, 0, 100, bh, S.T("Close", "Close"), self, Prep.close)
    self.closeBtn:initialise(); self:addChild(self.closeBtn)
    -- HTS 1.2.0 (owner 2026-11-21: lists refresh by a button, never by
    -- themselves): the checklist is looked at again only with this button,
    -- a tab / part change or Start (Start always checks again first)
    local rLabel = HARMONIE_Refresh and HARMONIE_Refresh.label() or getText("IGUI_HUB_Refresh")
    self.refreshBtn = ISButton:new(0, 0, getTextManager():MeasureStringX(UIFont.Small, rLabel) + 24, bh, rLabel, self, Prep.onRefresh)
    if HARMONIE_Refresh then self.refreshBtn.tooltip = HARMONIE_Refresh.tip() end
    self.refreshBtn:initialise(); self:addChild(self.refreshBtn)
    -- Hub 5.4: glows while the checklist is out of date
    do
        local btn = self.refreshBtn
        local origRender = btn.render
        btn.render = function(b)
            origRender(b)
            if HARMONIE_Refresh and HARMONIE_Refresh.glow then
                local stale = HARMONIE_Refresh.glow(b, 0, 0, b.width, b.height, "HM")
                if stale ~= b.wasStale then b.wasStale = stale; b.tooltip = HARMONIE_Refresh.tip("HM") end
            end
        end
    end
    if self.embedded then self.closeBtn:setVisible(false) end
    -- Surgery 2.0 phase 10: practise this operation on a dummy patient
    -- (sandbox SurgeryPracticeMode): no supplies, no XP, nobody affected
    if not (S.Live and S.Live.opt) or S.Live.opt("SurgeryPracticeMode", true) ~= false then
        local pl = S.T("Practice", "Practice")
        self.practiceBtn = ISButton:new(0, 0, tw(pl) + 24, bh, pl, self, Prep.onPractice)
        self.practiceBtn.tooltip = S.T("Tip_Practice", "Play this operation on a dummy patient: nothing is used, no First Aid XP, nobody is affected.")
        self.practiceBtn:initialise(); self:addChild(self.practiceBtn)
    end
end

function Prep:onPractice()
    HMLog("SurgeryUI", "practice %s", tostring(self.sid))
    C.practice(self)
end

-- vertical metrics
function Prep:metrics()
    local m = {}
    m.pad = 14
    m.title = m.pad
    m.sub = m.title + fh(FONT_M) + 4
    m.tabsTop = m.sub + fh() + 10
    -- the operation's picture at the top right
    if C.cardTexture(self.sid) and self.width >= 360 then
        m.cardW, m.cardH = 128, 72
        m.tabsTop = math.max(m.tabsTop, m.pad + m.cardH + 8)
    end
    m.textW = self.width - 2 * m.pad - (m.cardW and (m.cardW + 10) or 0)
    m.tabH = fh() + 10
    local rects, x, y = {}, m.pad, m.tabsTop
    local entries = {}
    if self.parts then
        for _, p in ipairs(self.parts) do entries[#entries + 1] = { part = p.part, label = p.name } end
    else
        for _, sid in ipairs(self.list) do entries[#entries + 1] = { sid = sid, label = S.T("Name_" .. sid, sid) } end
    end
    for _, e in ipairs(entries) do
        local w = math.min(self.width - m.pad * 2, tw(e.label) + 28)
        if x + w > self.width - m.pad and x > m.pad then x = m.pad; y = y + m.tabH + 6 end
        rects[#rects + 1] = { sid = e.sid, part = e.part, x = x, y = y, w = w, h = m.tabH, label = e.label }
        x = x + w + 6
    end
    m.tabs = rects
    m.listTop = y + m.tabH + 12
    m.rowH = fh() + 10
    m.footerH = fh() * 2 + 30
    return m
end

-- rows wrap instead of being cut ("..."): label left, value right, each up
-- to a few lines; the row is as tall as its longest side
function Prep:rowLayout(m)
    local labelW = math.floor((self.width - 60) * 0.48)
    local valueW = self.width - 60 - labelW - 16
    local lineH = fh() + 2
    local out, total = {}, 0
    for _, row in ipairs(self.eval and self.eval.rows or {}) do
        local label = row.label .. (row.required and "" or ("  (" .. S.T("Optional", "optional") .. ")"))
        local ll = wrap(label, labelW)
        local vl = S.wrap(tostring(row.value or ""), valueW, FONT)
        while #ll > 3 do ll[#ll] = nil end
        while #vl > 3 do vl[#vl] = nil end
        local h = math.max(m.rowH, math.max(#ll, #vl, 1) * lineH + 8)
        out[#out + 1] = { y = total, h = h, label = ll, value = vl }
        total = total + h
    end
    return out, total, labelW, valueW
end

function Prep:layout()
    local m = self:metrics()
    local rowsL, rowsTotal = self:rowLayout(m)
    self.rowsL, self.rowsTotal, self.rowsW = rowsL, rowsTotal, self.width
    local want = m.listTop + math.max(rowsTotal, m.rowH * 6) + m.footerH + 8
    local maxH = getCore():getScreenHeight() - 40
    local h = math.min(want, maxH)
    if self.embedded then h = self.height end
    if h ~= self.height then self:setHeight(h) end
    if not self.placed and not self.embedded then
        self.placed = true
        self:setX((getCore():getScreenWidth() - self.width) / 2)
        self:setY(math.max(10, (getCore():getScreenHeight() - h) / 2))
    end
    self.listH = self.height - m.listTop - m.footerH
    self.maxScroll = math.max(0, rowsTotal - self.listH)
    if self.scroll > self.maxScroll then self.scroll = self.maxScroll end
    local by = self.height - self.startBtn.height - 10
    self.startBtn:setX(self.width - (self.embedded and 132 or 238)); self.startBtn:setY(by)
    self.closeBtn:setX(self.width - 112); self.closeBtn:setY(by)
    if self.refreshBtn then self.refreshBtn:setX(self.startBtn.x - self.refreshBtn.width - 8); self.refreshBtn:setY(by) end
    if self.practiceBtn then
        local left = self.refreshBtn and self.refreshBtn.x or self.startBtn.x
        self.practiceBtn:setX(left - self.practiceBtn.width - 8); self.practiceBtn:setY(by)
    end
    self.m = m
end

function Prep:onRefresh()
    HMLog("Surgery", "Refresh pressed (%s)", tostring(self.sid))
    if HARMONIE_Refresh then HARMONIE_Refresh.bump("HM", "surgery checklist Refresh") end
    self:reevaluate(true)
end

function Prep:reevaluate(force)
    local t = nowMs()
    local g = HARMONIE_Refresh and HARMONIE_Refresh.gen("HM") or 0
    if not force and self.evalGen == g and self.eval then return end
    self.evalGen = g
    self.lastEval = t
    self.eval = S.evaluate(self.doctor, self.patient, self.bodyPart, self.sid, self.exam)
    self.rowsL = nil
    self:layout()
    local unlocked = S.surgeryUnlocked(self.doctor, self.sid)
    self.startBtn:setEnable(self.eval.canStart and unlocked and not self.waiting and not self.viewOnly)
end

function Prep:prerender()
    ISPanel.prerender(self)
    self:reevaluate(false)
    local m = self.m or self:metrics()
    if m.cardW then
        local tex = C.cardTexture(self.sid)
        local cx = self.width - m.pad - m.cardW
        if tex then self:drawTextureScaled(tex, cx, m.pad, m.cardW, m.cardH, 1, 1, 1, 1) end
        self:drawRectBorder(cx, m.pad, m.cardW, m.cardH, 1, COL.border[1], COL.border[2], COL.border[3])
    end
    self:drawText(fit(S.T("Title_Prep", "Pre-op checklist") .. ": " .. S.T("Name_" .. self.sid, self.sid), m.textW, FONT_M), m.pad, m.title, COL.text[1], COL.text[2], COL.text[3], 1, FONT_M)
    local who = self.doctor == self.patient and S.T("Self", "Yourself")
        or (self.patient.getDisplayName and self.patient:getDisplayName() or "?")
    local part = BodyPartType and BodyPartType.getDisplayName and self.bodyPart and BodyPartType.getDisplayName(self.bodyPart:getType()) or tostring(self.partName)
    self:drawText(fit(who .. "  -  " .. part, m.textW), m.pad, m.sub, COL.dim[1], COL.dim[2], COL.dim[3], 1, FONT)

    self.hoverTip = nil
    local mx, my = self:getMouseX(), self:getMouseY()
    for _, r in ipairs(m.tabs) do
        local active = (r.part and r.part == self.bodyPart) or (not r.part and r.sid == self.sid)
        local unlocked = r.part and true or S.surgeryUnlocked(self.doctor, r.sid)
        local c = active and COL.accent or COL.border
        self:drawRect(r.x, r.y, r.w, r.h, active and 0.35 or 0.15, c[1], c[2], c[3])
        self:drawRectBorder(r.x, r.y, r.w, r.h, 1, c[1], c[2], c[3])
        local tc = unlocked and COL.text or COL.dim
        self:drawText(fit(r.label, r.w - 16), r.x + 8, r.y + 5, tc[1], tc[2], tc[3], 1, FONT)
        if not unlocked then self:drawRect(r.x + r.w - 6, r.y + 2, 4, 4, 1, COL.warn[1], COL.warn[2], COL.warn[3]) end
        if not r.part and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then
            local sd = S.Surgeries[r.sid]
            self.hoverTip = S.T("Tip_Surgery_" .. r.sid, "") .. "\n\n" .. S.targetsTip(r.sid)
                .. "\n\n" .. S.T("Tier_" .. sd.tier, sd.tier)
                .. (unlocked and "" or ("\n" .. S.T("Tip_LockedSurgery", "Locked.")))
        end
    end

    -- rows (scrolled, clipped to the list area)
    local top = m.listTop
    if not self.rowsL or self.rowsW ~= self.width then
        self.rowsL, self.rowsTotal = self:rowLayout(m)
        self.rowsW = self.width
    end
    local lineH = fh() + 2
    self:setStencilRect(0, top, self.width, self.listH)
    for i, row in ipairs(self.eval and self.eval.rows or {}) do
        local L = self.rowsL[i]
        if not L then break end
        local y = top - self.scroll + L.y
        local rowH = L.h
        if y + rowH >= top and y <= top + self.listH then
            local c = COL[row.state] or COL.dim
            local hovered = my >= math.max(y, top) and my < math.min(y + rowH, top + self.listH) and mx >= 8 and mx <= self.width - 8
            if hovered then
                self:drawRect(8, y, self.width - 16, rowH, 0.25, COL.accent[1], COL.accent[2], COL.accent[3])
                self.hoverTip = row.tip
            elseif (i % 2) == 0 then
                self:drawRect(8, y, self.width - 16, rowH, 0.35, COL.panel[1], COL.panel[2], COL.panel[3])
            end
            self:drawRect(16, y + 4, 14, rowH - 8, 0.9, c[1], c[2], c[3])
            self:drawTextCentre(STATE_MARK[row.state] or "?", 23, y + (rowH - fh()) / 2, 0, 0, 0, 1, FONT)
            local ly = y + math.floor((rowH - #L.label * lineH) / 2) + 1
            for _, l in ipairs(L.label) do
                self:drawText(l, 40, ly, COL.text[1], COL.text[2], COL.text[3], 1, FONT)
                ly = ly + lineH
            end
            local vy = y + math.floor((rowH - #L.value * lineH) / 2) + 1
            for _, l in ipairs(L.value) do
                self:drawText(l, self.width - 20 - tw(l), vy, c[1], c[2], c[3], 1, FONT)
                vy = vy + lineH
            end
        end
    end
    self:clearStencilRect()
    -- HARMONIE (2026-10-11): the shared scroll bar -- drag it or the wheel
    if HARMONIE_Scroll then
        HARMONIE_Scroll.bar(self, "prep", self.width - 8, top, 5, self.listH, self.scroll, self.maxScroll,
            function(v) self.scroll = v end, COL.accent)
    elseif self.maxScroll > 0 then
        local barH = math.max(20, self.listH * self.listH / (self.listH + self.maxScroll))
        local barY = top + (self.listH - barH) * (self.scroll / self.maxScroll)
        self:drawRect(self.width - 6, barY, 3, barH, 0.8, COL.accent[1], COL.accent[2], COL.accent[3])
    end

    local status = self.status
    if not status and self.viewOnly then status = S.T("ViewOnly", "View only: the patient has no condition this operation treats.") end
    if not status and self.eval and not self.eval.canStart then status = S.T("NotReady", "Fix the red rows to start.") end
    local fy = self.height - m.footerH + 6
    self:drawText(fit(S.T("HoverHint", "Point at a row for details."), self.width - 260), m.pad, fy, COL.dim[1], COL.dim[2], COL.dim[3], 0.8, FONT)
    if status then self:drawText(fit(status, self.width - 260), m.pad, fy + fh() + 4, COL.warn[1], COL.warn[2], COL.warn[3], 1, FONT) end
end

function Prep:render()
    ISPanel.render(self)
    drawTooltip(self, self.hoverTip)
end

function Prep:onMouseWheel(del)
    if (self.maxScroll or 0) <= 0 then return false end
    self.scroll = math.max(0, math.min(self.maxScroll, self.scroll + del * (self.m and self.m.rowH or 20) * 2))
    return true
end

function Prep:onMouseDown(x, y)
    for _, r in ipairs(self.m and self.m.tabs or {}) do
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            if r.part then
                self.bodyPart = r.part; self.partName = S.partName(r.part)
            else
                self.sid = r.sid
            end
            self.status = nil; self.scroll = 0; self.confirmUnder = nil
            self:reevaluate(true)
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end

function Prep:onStart()
    self:reevaluate(true)
    if self.viewOnly then HMLog("SurgeryUI", "start %s refused: view only (the patient does not need it)", tostring(self.sid)); return end
    if not self.eval.canStart then HMLog("SurgeryUI", "start %s refused: not ready (missing supplies/conditions)", tostring(self.sid)); return end
    -- below the recommended level: say so, and start only on a second press
    if (self.eval.gap or 0) < 0 and not self.confirmUnder then
        self.confirmUnder = true
        self.status = S.T("ConfirmUnder", "Below the recommended First Aid level: this can kill the patient. Press Start again to go on.")
        HMLog("SurgeryUI", "start %s: below the recommended level (gap %s) -- asked to confirm", tostring(self.sid), tostring(self.eval.gap))
        return
    end
    self.confirmUnder = nil
    C.prep = self
    local doctor, patient, part, sid = self.doctor, self.patient, self.partName, self.sid
    if doctor == patient or not (isClient and isClient()) then
        -- the patient is at this screen (yourself, or split screen): the form here
        local risks = S.risks(doctor, patient, sid, self.eval)
        self.status = S.T("ConsentHere", "The patient reads the risks...")
        HMLog("SurgeryUI", "consent form for %s on %s (%d risks)", tostring(sid), HMLogName(patient), #risks)
        C.openConsent({ sid = sid, part = part, risks = risks, self = doctor == patient,
            doctor = doctor.getDisplayName and doctor:getDisplayName() or "?", seconds = S.CONSENT_SECONDS,
            player = patient }, function(yes)
                if not yes then
                    HMLog("SurgeryUI", "%s declined %s", HMLogName(patient), tostring(sid))
                    self.waiting = false
                    self.status = S.T("Denied_ConsentDeclined", "The patient said no.")
                    return
                end
                self.waiting = true
                self.status = S.T("Preparing", "Preparing...")
                C.request(doctor, patient, part, sid, true)
            end)
        return
    end
    self.waiting = true
    self.status = S.T("AskingConsent", "Asking the patient for consent...")
    C.request(doctor, patient, part, sid, false)
end

function Prep:close()
    if self.embedded then
        -- the tab stays; the operating window takes over
        self.waiting = false
        self.status = nil
        if C.prep == self then C.prep = nil end
        return
    end
    self:setVisible(false)
    self:removeFromUIManager()
    if C.prep == self then C.prep = nil end
end

-- the medical window that shows this patient (own window, or the remote one)
local function panelFor(doctor, patient)
    if not EHR or not EHR.UI then return nil end
    if doctor == patient and EHR.UI.ShowHealthPanel then
        EHR.UI.ShowHealthPanel(doctor)
        return EHR.UI.HealthPanelInstance
    end
    for _, p in pairs(EHR.UI.RemoteHealthPanelInstances or {}) do
        if p and p.player == patient and p:isVisible() then return p end
    end
    return nil
end

-- body-part menu "Surgery": the medical window's Surgery tab with this
-- operation and part selected; the old pop-up only when no window fits
function C.openPrep(doctor, patient, bodyPart, sid, exam)
    local panel = panelFor(doctor, patient)
    if panel and panel.setActiveTab and EHR_HealthPanelUI.ExtraTabs and EHR_HealthPanelUI.ExtraTabs.surgery then
        panel.hmSurgerySelect = { sid = sid, part = S.partName(bodyPart) }
        if panel.activeTab == "surgery" then EHR_HealthPanelUI.ExtraTabs.surgery.open(panel)
        else panel:setActiveTab("surgery") end
        return
    end
    C.openPrepWindow(doctor, patient, bodyPart, sid, exam)
end

function C.openPrepWindow(doctor, patient, bodyPart, sid, exam)
    if C.prep then C.prep:close() end
    local list = C.surgeriesFor(doctor, patient, bodyPart, exam)
    if #list == 0 then list = { sid } end
    local ui = Prep:new(doctor, patient, bodyPart, sid or list[1], exam, list)
    ui:initialise()
    ui:addToUIManager()
    ui:reevaluate(true)
    C.prep = ui
end

-- ============================================================= OPERATING
HM_SurgeryOpUI = ISPanel:derive("HM_SurgeryOpUI")
local Op = HM_SurgeryOpUI

function Op:new(doctor, info)
    local w = math.min(780, getCore():getScreenWidth() - 40)
    local h = math.min(620, getCore():getScreenHeight() - 40)
    local x = (getCore():getScreenWidth() - w) / 2
    local y = (getCore():getScreenHeight() - h) / 2
    local o = ISPanel.new(self, x, y, w, h)
    o.doctor, o.info = doctor, info
    o.sid = info.sid
    -- Surgery 2.0 phase 6: the server's workflow for this patient
    o.steps = (type(info.steps) == "table" and #info.steps > 0) and info.steps or S.Surgeries[info.sid].steps
    o.facts = type(info.facts) == "table" and info.facts or {}
    o.stepIndex, o.scores, o.effects = 0, {}, {}
    o.params = { skill = tonumber(info.skill) or 0, shake = tonumber(info.shake) or 0,
                 k = tonumber(info.k) or 1, under = tonumber(info.under) or 0 }
    o.tools = type(info.tools) == "table" and info.tools or {}
    o.startQ = tonumber(info.startQ) or 1
    -- Surgery 2.0: the live scene (server-owned; this is our copy)
    o.live = info.live == true and S.Live ~= nil
    o.liveBlood = info.liveBlood == true
    o.emergencyOn = info.emergency == true
    o.scene = o.live and S.Live.fromSnapshot(info.sid, info.scene) or nil
    o.seq, o.outbox, o.lastBeat = 0, {}, nowMs()
    o.practice = info.practice == true
    o.baseShake = o.params.shake
    o.backgroundColor = { r = COL.bg[1], g = COL.bg[2], b = COL.bg[3], a = 0.97 }
    o.borderColor = { r = COL.border[1], g = COL.border[2], b = COL.border[3], a = 1 }
    o.moveWithMouse = true   -- drag by the title bar / edges (not the board)
    o.last = nowMs()
    -- measured layout: title, chips, instruction, board, timer, footer
    local top = 10 + fh(FONT_M) + 8
    o.chipY, o.chipH = top, fh() + 8
    -- Surgery 2.0: the patient monitor row under the step chips
    o.monY, o.monH = top + o.chipH + 6, fh() * 2 + 8
    o.instrY = (o.live and (o.monY + o.monH + 6)) or (top + o.chipH + 8)
    local boardY = o.instrY + (fh() + 2) * 2 + 6     -- the instruction gets two lines
    local footer = fh() + 14 + 28 + 10
    o.board = { x = 20, y = boardY, w = w - 40, h = h - boardY - footer - 16 }
    return o
end

function Op:createChildren()
    ISPanel.createChildren(self)
    local bh = fh() + 12
    self.abortBtn = ISButton:new(self.width - 112, self.height - bh - 10, 100, bh, S.T("Abort", "Abort"), self, Op.onAbort)
    self.abortBtn:initialise(); self:addChild(self.abortBtn)
    self:nextStep()
end

function Op:nextStep()
    self.stepIndex = self.stepIndex + 1
    if self.stepIndex > #self.steps then self:finish(false); return end
    local proc = S.Procedures[self.steps[self.stepIndex]]
    if not proc then HMLog("SurgeryUI", "step %s has no procedure data!", tostring(self.steps[self.stepIndex])) end
    HMLog("SurgeryUI", "step %d/%d: %s (game %s)", self.stepIndex, #self.steps, tostring(self.steps[self.stepIndex]), tostring(proc and proc.game))
    local p = { variant = proc.variant, tier = S.TIERS[proc.tier].order, sid = self.sid }
    for k, v in pairs(self.params) do p[k] = v end
    -- this step handles like its own instrument (a knife cuts worse than a scalpel)
    p.tool = proc.tool and tonumber(self.tools[proc.tool]) or 1
    -- what the earlier steps left behind (a ragged incision is harder to close)
    local prev = {}
    for _, e in pairs(self.effects) do
        for key, v in pairs(e) do prev[key] = math.max(prev[key] or 0, tonumber(v) or 0) end
    end
    p.prev = prev
    -- Surgery 2.0 phase 6: the live scene and the assessment facts
    p.scene, p.facts = self.scene, self.facts
    self.game = G.new(proc.game, p)
    self.pause = 0
    self:queue({ k = "start", n = self.stepIndex }, true)
end

-- ------------------------------------------------------------ live session (Surgery 2.0)
-- events go to the server in small batches: at once for a step start / end
-- or an emergency switch, else an empty heartbeat every 2 s (the server
-- moves the bleeding on and answers with the scene)
Op.BEAT_MS = 2000
Op.SNOOZE_MS = 12000
function Op:queue(ev, now)
    if not self.live or self.sent then return end
    self.outbox[#self.outbox + 1] = ev
    if now then self:flush() end
end
function Op:flush()
    if not self.live then return end
    if self.practice then return self:practiceApply() end
    self.seq = self.seq + 1
    self.lastBeat = nowMs()
    local events = self.outbox
    self.outbox = {}
    send("Act", { permit = self.info.permit, seq = self.seq, events = events })
end
-- phase 10: practice runs the scene here (no server): the same rules
function Op:practiceApply()
    local Lv = S.Live
    local sc = self.scene
    for _, e in ipairs(self.outbox) do
        local pid = e.n and self.steps[e.n]
        if e.k == "start" and pid then Lv.onStepStart(sc, e.n, pid)
        elseif e.k == "end" and pid then Lv.onStepEnd(sc, e.n, pid, e.score, e.fx)
        elseif e.k == "emEnd" then
            if e.kind == "stab" then Lv.onStabilize(sc, e.score, nowMs())
            elseif e.kind == "waking" or e.kind == "iv" or e.kind == "suction" then Lv.onComplication(sc, e.kind, e.score, true)
            else Lv.onEmergency(sc, e.score) end
        end
    end
    self.outbox = {}
    self.lastBeat = nowMs()
end
function Op:practiceResult(aborted)
    local Lv = S.Live
    local sc = self.scene
    local o = Lv.outcome(sc, self.sid, self.steps, self.scores, self.effects)
    local q = o.q * (tonumber(self.startQ) or 1)
    if aborted then q = math.min(q, S.SUCCESS - 0.01) end
    o.state = Lv.resultState(o, q, S.SUCCESS, aborted, false, false)
    local grade = aborted and "Aborted" or (S.gradeOf(q))
    HMLog("SurgeryUI", "practice %s done: %s (%.2f)", tostring(self.sid), tostring(o.state), q)
    self:showResult({ permit = self.info.permit, sid = self.sid, quality = q, grade = grade, changes = {},
        blood = math.floor(sc.lossMl + 0.5), bloodAfter = Lv.bloodFrac(sc), pain = 0, xp = 0, notes = {}, live = true,
        emergencies = sc.emergencies or 0, outcome = { state = o.state, axes = o.axes, critical = o.critical }, practice = true })
end

function Op:onState(snap)
    if not self.live or type(snap) ~= "table" then return end
    local was = self.scene and S.Live.alert(self.scene)
    self.scene = S.Live.fromSnapshot(self.sid, snap)
    local now = S.Live.alert(self.scene)
    if now and not was then
        HMLog("SurgeryUI", "bleeding alert: %.1f mL/s uncontrolled", S.Live.uncontrolled(self.scene))
        G.sfx("Alarm", 1500)
    end
end
-- the alert band: bleeding nobody controls (or, phase 6, an unstable
-- patient), not already switched, not snoozed -> "bleeding" / "unstable"
-- 1.3.19: also "waking", "iv", "suction"; the step that does the job itself
-- is never interrupted for it
Op.HANDLED_BY = { bleeding = "P02", unstable = "P23", waking = "P18", suction = "P19" }
Op.FORCE_MS = 3000
function Op:alertShown()
    if not (self.live and self.emergencyOn and self.scene and self.game) or self.em or self.pause > 0 then return false end
    local pid = self.steps[self.stepIndex]
    local a
    for _, k in ipairs(S.Live.complications(self.scene)) do
        if Op.HANDLED_BY[k] ~= pid then a = k; break end
    end
    if not a then self.alertSeen = nil; return false end
    if self:forced() then return a end
    if self.snoozeUntil and nowMs() < self.snoozeUntil then return false end
    return a
end
-- 1.3.19 (owner: "with no assistant the surgeon must deal with it first"):
-- no assistant and sandbox SurgeryForceComplications (on) -> no "keep going"
function Op:forced()
    if (self.assistCount or 0) > 0 then return false end
    return S.Live.opt("SurgeryForceComplications", true) ~= false
end
-- switch the current step aside and deal with the emergency; its game keeps
-- its progress (hemostasis for bleeding, stabilisation P23 when unstable)
-- the event code of a complication kind (nil = bleeding, as before 1.3.19)
local function emCode(kind)
    if kind == "unstable" then return "stab" end
    if kind == "waking" or kind == "iv" or kind == "suction" then return kind end
    return nil
end
Op.emCode = emCode
function Op:switchToHemostasis(kind)
    if self.em or not self.game then return end
    kind = kind or "bleeding"
    local stab = kind == "unstable"
    local p = {}
    for k, v in pairs(self.game.p or {}) do p[k] = v end
    p.variant, p.emergency = nil, true
    p.tool = (kind == "bleeding") and (tonumber(self.tools.forceps) or 1) or 1
    local def = S.Live.COMPLICATIONS and S.Live.COMPLICATIONS[kind] or { game = "pulse" }
    local g = G.new(def.game, p)
    if not g then HMLog("SurgeryUI", "emergency game missing (%s)", tostring(def.game)); return end
    self.em = { game = self.game, step = self.stepIndex, stab = stab, kind = kind }
    self.game = g
    self.alertSeen = nil
    HMLog("SurgeryUI", "switched to %s (game %s) during step %d%s", kind, tostring(def.game), self.stepIndex, self:forced() and " -- no assistant, the surgeon must" or "")
    self:queue({ k = "emStart", kind = emCode(kind) }, true)
end
function Op:backFromHemostasis(score)
    local e = self.em
    if not e then return end
    self.em = nil
    self.game = e.game
    self.backUntil = nowMs() + 1800
    HMLog("SurgeryUI", "%s done (%.2f) -- back to step %d", tostring(e.kind or "hemostasis"), tonumber(score) or 0, e.step)
    self:queue({ k = "emEnd", score = score, kind = emCode(e.kind or (e.stab and "unstable" or "bleeding")) }, true)
end

-- chip labels: full names if they fit, else English names only, else numbers
function Op:chips()
    local avail = self.width - 32
    local function build(mode)
        local out, total = {}, 0
        for n, pid in ipairs(self.steps) do
            local label
            if mode == 1 then label = n .. ". " .. S.T("Proc_" .. pid, pid)
            elseif mode == 2 then label = n .. ". " .. S.T("ProcShort_" .. pid, pid)
            else label = tostring(n) end
            local w = tw(label) + 16
            out[n] = { label = label, w = w }
            total = total + w + 4
        end
        return out, total
    end
    for mode = 1, 3 do
        local out, total = build(mode)
        if total <= avail or mode == 3 then return out end
    end
end

function Op:finish(aborted)
    if self.sent then return end
    self.sent = true
    self.game = nil
    self.waiting = true
    self.waitSince = nowMs()
    -- button first: in single player the result arrives inside send()
    -- (and enables it again); disabling it afterwards locked the window
    self.abortBtn:setTitle(S.T("Close", "Close"))
    self.abortBtn:setEnable(false)
    if self.practice then
        self:flush()
        self:practiceResult(aborted == true)
        return
    end
    local args = { permit = self.info.permit, scores = self.scores, effects = self.effects, aborted = aborted == true }
    HMLog("SurgeryUI", "%s %s (%d step scores)", aborted and "aborting" or "finishing", tostring(self.sid), #self.scores)
    send(aborted and "Abort" or "Finish", args)
end

function Op:onAbort()
    if self.result or (self.sent and not self.waiting) then self:close(); return end
    self:finish(true)
end

function Op:showResult(args)
    self.waiting = false
    self.result = args
    self.abortBtn:setEnable(true)
    self.done = true
end

function Op:update()
    ISPanel.update(self)
    local t = nowMs()
    local dt = math.min(100, t - self.last)
    self.last = t
    -- no answer from the server: let the player close the window anyway
    if self.waiting and self.waitSince and t - self.waitSince > 6000 then
        HMLog("SurgeryUI", "no surgery result from the server after 6 s -- the window may be closed")
        self.waiting = false
        self.abortBtn:setEnable(true)
    end
    -- Surgery 2.0: the scene runs on between the server's answers (its
    -- next "State" replaces our guess), the heartbeat, and patient movement
    if self.live and self.scene and not self.sent then
        S.Live.advance(self.scene, dt / 1000, self.liveBlood and nil or 0)
        if self.practice and self.scene.supportUntil and t > self.scene.supportUntil then self.scene.support, self.scene.supportUntil = 0, nil end
        if t - self.lastBeat >= Op.BEAT_MS then self:flush() end
        if self.game and self.game.p then
            self.game.p.shake = (self.baseShake or 0) + 0.5 * S.Live.motion(self.scene)
        end
        -- 1.3.19: alone, a complication takes over after FORCE_MS
        if not self.em and self.game and self.pause <= 0 then
            local a = self:alertShown()
            if a and self:forced() then
                self.alertSeen = self.alertSeen or t
                if t - self.alertSeen >= Op.FORCE_MS then self:switchToHemostasis(a) end
            end
        end
    end
    if self.game and self.em then
        self.game:update(dt)
        if self.game.done then
            local sc = self.game:score()
            G.sfx(sc >= 0.45 and "Good" or "Bad")
            self:backFromHemostasis(sc)
        end
    elseif self.game then
        if self.pause > 0 then
            self.pause = self.pause - dt
            if self.pause <= 0 then self:nextStep() end
        else
            self.game:update(dt)
            if self.game.done then
                local sc = self.game:score()
                self.scores[self.stepIndex] = sc
                local fx = self.game.effects and self.game:effects() or {}
                self.effects[self.stepIndex] = fx
                local parts = {}
                for key, v in pairs(fx) do parts[#parts + 1] = key .. "=" .. string.format("%.2f", tonumber(v) or 0) end
                table.sort(parts)
                HMLog("SurgeryUI", "step %d effects: %s", self.stepIndex, #parts > 0 and table.concat(parts, " ") or "none")
                HMLog("SurgeryUI", "step %d (%s) scored %.2f", self.stepIndex, tostring(self.steps[self.stepIndex]), tonumber(sc) or -1)
                self:queue({ k = "end", n = self.stepIndex, score = sc, fx = fx }, true)
                self.pause = 900
                G.sfx(sc >= 0.45 and "Good" or "Bad")
            end
        end
    end
end

local GRADE_COL = { Excellent = COL.ok, Good = COL.ok, Fair = COL.warn, Poor = COL.fail, Success = COL.ok, Failed = COL.fail, Aborted = COL.warn, Fatal = COL.fail }

function Op:prerender()
    ISPanel.prerender(self)
    local title = S.T("Name_" .. self.sid, self.sid) .. (self.practice and ("  -  " .. S.T("PracticeTitle", "PRACTICE (dummy patient)")) or "")
    self:drawText(fit(title, self.width - 32, FONT_M), 16, 10, COL.text[1], COL.text[2], COL.text[3], 1, FONT_M)
    self.hoverTip = nil
    local mx, my = self:getMouseX(), self:getMouseY()
    local x = 16
    for n, chip in ipairs(self:chips()) do
        local pid = self.steps[n]
        local c = n < self.stepIndex and COL.ok or (n == self.stepIndex and COL.accent or COL.border)
        self:drawRect(x, self.chipY, chip.w, self.chipH, n == self.stepIndex and 0.35 or 0.15, c[1], c[2], c[3])
        self:drawRectBorder(x, self.chipY, chip.w, self.chipH, 1, c[1], c[2], c[3])
        self:drawText(chip.label, x + 8, self.chipY + 4, COL.text[1], COL.text[2], COL.text[3], 1, FONT)
        if mx >= x and mx <= x + chip.w and my >= self.chipY and my <= self.chipY + self.chipH then
            self.hoverTip = S.T("Proc_" .. pid, pid) .. "\n" .. S.T("Tip_" .. pid, "")
        end
        x = x + chip.w + 4
    end
    if self.live and self.scene then self:drawMonitor() end
    local b = self.board
    self.alertHits = nil
    if self.result then
        self:drawResult(b)
    elseif self.waiting then
        self:drawTextCentre(S.T("Waiting", "Waiting for the result..."), self.width / 2, b.y + b.h / 2, COL.dim[1], COL.dim[2], COL.dim[3], 1, FONT_M)
    elseif self.game then
        local proc = S.Procedures[self.steps[self.stepIndex]]
        local key = "Game_" .. proc.game .. (proc.variant and ("_" .. proc.variant) or "")
        local instr = S.T(key, S.T("Game_" .. proc.game, ""))
        local icol = COL.warn
        if self.em and self.em.stab then
            instr = S.T("Em_InstrStab", "EMERGENCY: the patient is unstable -- answer the alarms. The step you left keeps its progress.")
            icol = COL.fail
        elseif self.em and self.em.kind and self.em.kind ~= "bleeding" then
            instr = S.T("Em_Instr_" .. self.em.kind, "COMPLICATION: deal with it -- the step you left keeps its progress.")
            icol = COL.fail
        elseif self.em then
            instr = S.T("Em_Instr", "EMERGENCY: stop the bleeding. The step you left keeps its progress.") .. " " .. S.T("Game_pulse", "")
            icol = COL.fail
        elseif self.backUntil and nowMs() < self.backUntil then
            instr = S.T("Em_Back", "Bleeding handled -- back to the step where you left it.")
            icol = COL.ok
        end
        local lines = wrap(instr, self.width - 32)
        for i = 1, math.min(2, #lines) do
            local l = (i == 2 and #lines > 2) and fit(lines[2] .. " " .. lines[3], self.width - 32) or lines[i]
            self:drawText(l, 16, self.instrY + (i - 1) * (fh() + 2), icol[1], icol[2], icol[3], 1, FONT)
        end
        self:setStencilRect(b.x, b.y, b.w, b.h)   -- blood and the instrument stay on the board
        self.game:render(self, b.x, b.y, b.w, b.h)
        if self.live and self.scene then self:drawVeil(b) end
        self:clearStencilRect()
        local alertKind = self:alertShown()
        if alertKind then self:drawAlert(b, alertKind) end
        -- patient monitor: heart rate climbs with pain and every slip
        if G.drawVitals and not self.live then
            local vx = self.game.vitalsLeft and (b.x + 6) or (b.x + b.w - 168)
            if self.game.vitalsAt == "center" then vx = b.x + (b.w - 162) / 2 end
            G.drawVitals(self, self.game, vx, b.y + 6, 162, 58)
        end
        if self.pause > 0 then
            local sc = math.floor((self.scores[self.stepIndex] or 0) * 100 + 0.5)
            local bandH = fh(FONT_M) + 16
            self:drawRect(b.x, b.y + b.h / 2 - bandH / 2, b.w, bandH, 0.75, 0, 0, 0)
            self:drawTextCentre(S.T("StepScore", "Step score: %1%", sc), self.width / 2, b.y + b.h / 2 - fh(FONT_M) / 2, COL.text[1], COL.text[2], COL.text[3], 1, FONT_M)
        end
        if self.game.limit then
            local f = self.game:timeLeft() / self.game.limit
            self:drawRect(b.x, b.y + b.h + 6, b.w, 8, 0.6, 0.15, 0.15, 0.15)
            local c = f > 0.3 and COL.accent or COL.fail
            self:drawRect(b.x, b.y + b.h + 6, b.w * f, 8, 1, c[1], c[2], c[3])
        end
    end
    local sx = 16
    local sy = self.height - fh() - 18
    if (self.assistCount or 0) > 0 then
        local at = S.T("Assistants", "Assistants: %1", self.assistCount) .. ((self.scene and self.scene.held) and ("  -  " .. S.T("Held", "patient held")) or "")
        self:drawText(at, 16, sy - fh() - 4, COL.info[1], COL.info[2], COL.info[3], 1, FONT)
    end
    -- starting quality (improvised instruments lower it; HM_Surgery.evaluate)
    local sqv = tonumber(self.startQ) or 1
    local sq = S.T("StartQ", "Starting quality: %1%", math.floor(sqv * 100 + 0.5))
    local sqc = sqv >= 0.999 and COL.ok or COL.warn
    self:drawText(sq, self.width - tw(sq) - 16, sy, sqc[1], sqc[2], sqc[3], 1, FONT)
    for n = 1, #self.steps do
        local v = self.scores[n]
        if v then
            local c = v >= 0.75 and COL.ok or (v >= 0.45 and COL.warn or COL.fail)
            local txt = n .. ": " .. math.floor(v * 100 + 0.5) .. "%"
            if sx + tw(txt) < self.width - tw(sq) - 30 then self:drawText(txt, sx, sy, c[1], c[2], c[3], 1, FONT) end
            sx = sx + tw(txt) + 14
        end
    end
end

-- Surgery 2.0: the monitor row (numbers come from the live scene)
function Op:drawMonitor()
    local v = S.Live.vitals(self.scene)
    local x0, y, w, h = 16, self.monY, self.width - 32, self.monH
    self:drawRect(x0, y, w, h, 0.55, 0, 0, 0)
    self:drawRectBorder(x0, y, w, h, 0.6, COL.border[1], COL.border[2], COL.border[3])
    local stateKey = v.stability >= 0.7 and "Stable" or (v.stability >= 0.4 and "Unstable" or "Critical")
    local stateCol = v.stability >= 0.7 and COL.ok or (v.stability >= 0.4 and COL.warn or COL.fail)
    local function col(good, bad) if good then return COL.ok elseif bad then return COL.fail end return COL.warn end
    local cells = {
        { S.T("Mon_State", "Patient"), S.T("Mon_" .. stateKey, stateKey), stateCol },
        { S.T("Mon_HR", "HR"), tostring(v.hr), col(v.hr <= 100, v.hr >= 130) },
        { S.T("Mon_SpO2", "SpO2"), v.spo2 .. "%", col(v.spo2 >= 95, v.spo2 < 90) },
        { S.T("Mon_BP", "BP"), v.sys .. "/" .. v.dia, col(v.sys >= 100, v.sys < 85) },
        { S.T("Mon_Blood", "Blood"), math.floor(v.blood * 100 + 0.5) .. "%", col(v.blood >= 0.7, v.blood < 0.4) },
        { S.T("Mon_Bleed", "Bleeding"), string.format("%.1f", v.rate) .. " mL/s", col(v.uncontrolled < 1, v.uncontrolled >= S.Live.CFG.ALERT_RATE) },
        { S.T("Mon_Sterile", "Sterile"), math.floor(v.sterile * 100 + 0.5) .. "%", col(v.sterile >= 0.6, v.sterile < 0.3) },
        { S.T("Mon_Vision", "Vision"), math.floor(v.visibility * 100 + 0.5) .. "%", col(v.visibility >= 0.7, v.visibility < 0.45) },
        -- 1.3.19: the drip bag and the anaesthetic's time left
        { S.T("Mon_IV", "Drip"), math.floor((tonumber(self.scene.iv) or 1) * 100 + 0.5) .. "%", col((tonumber(self.scene.iv) or 1) >= 0.3, (tonumber(self.scene.iv) or 1) <= 0) },
        { S.T("Mon_Anes", "Anaesthetic"), self.scene.anaLeft and (self.scene.waking and S.T("Mon_Waking", "waking!") or (math.floor(self.scene.anaLeft + 0.5) .. " s")) or "-",
          col(not self.scene.waking and (self.scene.anaLeft or 99) >= 30, self.scene.waking) },
    }
    local cw = w / #cells
    local mx, my = self:getMouseX(), self:getMouseY()
    for i, c in ipairs(cells) do
        local cx = x0 + (i - 1) * cw
        self:drawText(fit(c[1], cw - 8), cx + 6, y + 3, COL.dim[1], COL.dim[2], COL.dim[3], 1, FONT)
        self:drawText(fit(c[2], cw - 8), cx + 6, y + 4 + fh(), c[3][1], c[3][2], c[3][3], 1, FONT)
        if mx >= cx and mx < cx + cw and my >= y and my < y + h then
            self.hoverTip = S.T("MonTip_" .. i, "")
        end
    end
end

-- blood in the field hides it (visibility); pseudo-random pools per step
local VEIL = { { 0.18, 0.30 }, { 0.62, 0.22 }, { 0.40, 0.58 }, { 0.80, 0.66 }, { 0.12, 0.78 }, { 0.55, 0.85 }, { 0.30, 0.12 } }
function Op:drawVeil(b)
    local hide = 1 - (self.scene.visibility or 1)
    if hide <= 0.05 then return end
    self:drawRect(b.x, b.y, b.w, b.h, math.min(0.4, hide * 0.45), 0.35, 0.0, 0.0)
    local shift = (self.stepIndex or 1) * 0.13
    for i, pnt in ipairs(VEIL) do
        if i / #VEIL <= hide * 1.6 then
            local fx, fy = (pnt[1] + shift) % 1, (pnt[2] + shift * 0.7) % 1
            local r = math.min(b.w, b.h) * (0.10 + 0.12 * hide)
            G.img(self, "drop", b.x + fx * b.w - r, b.y + fy * b.h - r, r * 2, r * 2, math.min(0.85, 0.35 + hide), 0.5, 0.02, 0.02)
        end
    end
end

-- the alert band across the top of the board: switch or keep going
function Op:drawAlert(b, kind)
    kind = kind or "bleeding"
    self.alertKind = kind
    local bh = fh() + 10
    local h = fh(FONT_M) + bh + 18
    local y = b.y + 8
    self:drawRect(b.x + 8, y, b.w - 16, h, 0.9, 0.25, 0.02, 0.02)
    self:drawRectBorder(b.x + 8, y, b.w - 16, h, 1, COL.fail[1], COL.fail[2], COL.fail[3])
    local unc = S.Live.uncontrolled(self.scene)
    local title = kind == "unstable" and S.T("Em_AlertStab", "UNSTABLE: the patient is crashing")
        or (kind == "bleeding" and S.T("Em_Alert", "BLEEDING: %1 mL/s nobody controls", string.format("%.1f", unc)))
        or S.T("Em_Alert_" .. kind, kind)
    local forced = self:forced()
    if forced and self.alertSeen then
        title = title .. "  " .. S.T("Em_Forced", "(no assistant: in %1 s)", math.max(0, math.ceil((Op.FORCE_MS - (nowMs() - self.alertSeen)) / 1000)))
    end
    self:drawText(fit(title, b.w - 40, FONT_M), b.x + 18, y + 6, 1, 0.85, 0.85, 1, FONT_M)
    local swText = kind == "unstable" and S.T("Em_SwitchStab", "Stabilise now")
        or (kind == "bleeding" and S.T("Em_Switch", "Stop the bleeding now")) or S.T("Em_Switch_" .. kind, "Deal with it now")
    local labels = { { id = "switch", text = swText } }
    if not forced then labels[#labels + 1] = { id = "keep", text = S.T("Em_Keep", "Keep going") } end
    local bx = b.x + 18
    local by = y + fh(FONT_M) + 12
    local mx, my = self:getMouseX(), self:getMouseY()
    self.alertHits = {}
    for _, l in ipairs(labels) do
        local bw = tw(l.text) + 24
        local hov = mx >= bx and mx <= bx + bw and my >= by and my <= by + bh
        local c = l.id == "switch" and COL.fail or COL.border
        self:drawRect(bx, by, bw, bh, hov and 0.9 or 0.6, c[1] * 0.6, c[2] * 0.6, c[3] * 0.6)
        self:drawRectBorder(bx, by, bw, bh, 1, c[1], c[2], c[3])
        self:drawText(l.text, bx + 12, by + 5, 1, 1, 1, 1, FONT)
        self.alertHits[#self.alertHits + 1] = { x = bx, y = by, w = bw, h = bh, id = l.id }
        if hov then self.hoverTip = S.T("Em_Tip_" .. l.id, "") end
        bx = bx + bw + 10
    end
end

function Op:drawResult(b)
    local r = self.result
    local c = GRADE_COL[r.grade] or COL.text
    local y = b.y + 10
    local maxW = b.w - 20
    self:drawText(S.T("Grade_" .. tostring(r.grade), tostring(r.grade)) .. "  (" .. math.floor((tonumber(r.quality) or 0) * 100 + 0.5) .. "%)",
        b.x + 10, y, c[1], c[2], c[3], 1, FONT_M)
    y = y + fh(FONT_M) + 10
    -- phase 7: the result state, the five axes and the critical objectives
    local oc = r.outcome
    if type(oc) == "table" and oc.state then
        local good = oc.state == "Successful" or oc.state == "AbortedStable"
        local sc = good and COL.ok or ((oc.state == "Partial" or oc.state == "Incomplete") and COL.warn or COL.fail)
        self:drawText(fit(S.T("State_" .. oc.state, oc.state), maxW, FONT), b.x + 10, y, sc[1], sc[2], sc[3], 1, FONT)
        y = y + fh() + 4
        if type(oc.axes) == "table" then
            local names = { "effect", "stability", "tissue", "asepsis", "wound" }
            local cw = maxW / #names
            local mx, my = self:getMouseX(), self:getMouseY()
            for i, k in ipairs(names) do
                local v = tonumber(oc.axes[k]) or 0
                local cx = b.x + 10 + (i - 1) * cw
                local c = v >= 0.7 and COL.ok or (v >= 0.45 and COL.warn or COL.fail)
                self:drawText(fit(S.T("Axis_" .. k, k), cw - 8), cx, y, COL.dim[1], COL.dim[2], COL.dim[3], 1, FONT)
                self:drawRect(cx, y + fh() + 2, cw - 12, 6, 0.6, 0.15, 0.15, 0.15)
                self:drawRect(cx, y + fh() + 2, (cw - 12) * v, 6, 1, c[1], c[2], c[3])
                if mx >= cx and mx < cx + cw and my >= y and my < y + fh() + 10 then self.hoverTip = S.T("AxisTip_" .. k, "") end
            end
            y = y + fh() + 14
        end
        for _, c in ipairs(type(oc.critical) == "table" and oc.critical or {}) do
            if not c.ok then
                self:drawText(fit("x " .. S.T("Crit_" .. tostring(c.key), tostring(c.key)), maxW, FONT), b.x + 10, y, COL.fail[1], COL.fail[2], COL.fail[3], 1, FONT)
                y = y + fh() + 2
            end
        end
        y = y + 4
    end
    local function line(text, col)
        col = col or COL.text
        for _, l in ipairs(wrap(text, maxW)) do
            if y + fh() > b.y + b.h then return end
            self:drawText(l, b.x + 10, y, col[1], col[2], col[3], 1, FONT)
            y = y + fh() + 2
        end
        y = y + 2
    end
    if r.changes and #r.changes > 0 then
        for _, ch in ipairs(r.changes) do
            local name = S.T("Cond_" .. tostring(ch.id), tostring(ch.id))
            local kind = tostring(ch.kind)
            if kind == "treat" then line(S.T("Res_Treat", "%1: treated, clears in ~%2h", name, ch.hours or "?"), COL.ok)
            elseif kind == "rejected" then line(S.T("Res_rejected", "%1: rejected", name), COL.fail)
            elseif kind == "failed" then line(S.T("Res_failed", "%1: no effect", name), COL.warn)
            else line(S.T("Res_" .. kind, "%1: " .. kind, name), COL.ok) end
        end
    else
        line(S.T("Res_NoChange", "Nothing improved."), COL.warn)
    end
    if r.practice then line(S.T("Res_Practice", "Practice: nothing was used, no XP, nobody was affected."), COL.info) end
    if r.complication then line(S.T("Res_Complication", "A serious complication happened during the operation."), COL.fail) end
    for _, n in ipairs(r.notes or {}) do
        local k = tostring(n.k)
        line(S.T("Res_Note_" .. k, k, n.a or 0), (k == "Slow") and COL.warn or COL.fail)
    end
    line(S.T("Res_Blood", "Blood lost: %1 mL", r.blood or 0), COL.dim)
    if r.live and (tonumber(r.emergencies) or 0) > 0 then line(S.T("Res_Emergencies", "Bleeding stopped mid-step: %1 time(s)", r.emergencies), COL.info) end
    if r.bloodAfter then
        local ba = tonumber(r.bloodAfter) or 1
        line(S.T("Res_BloodAfter", "Blood left: %1%", math.floor(ba * 100 + 0.5)), ba < 0.3 and COL.fail or (ba < 0.7 and COL.warn or COL.dim))
    end
    line(S.T("Res_Pain", "Pain: +%1", r.pain or 0), COL.dim)
    if r.infected then line(S.T("Res_Infected", "Surgical-site infection: Cellulitis!"), COL.fail) end
    if r.transfusion then
        local tr = r.transfusion
        if tr.kind == "blood" and tr.ok then line(S.T("Res_TransfusionOk", "Transfusion: +%1 mL of blood (%2)", tr.amount or 0, tostring(tr.donor or "?")), COL.ok)
        elseif tr.kind == "blood" then line(S.T("Res_TransfusionBad", "Wrong blood type (%1): transfusion reaction (AHTR)!", tostring(tr.donor or "?")), COL.fail)
        else line(S.T("Res_Saline", "Saline: +%1 mL of volume (it dilutes the blood)", tr.amount or 0), COL.warn) end
    end
    if r.aspirated then line(S.T("Res_Aspirated", "The patient vomited and breathed it in: aspiration pneumonia!"), COL.fail) end
    if type(r.postop) == "table" and r.postop.hours then
        line(S.T("Res_PostOp", "Recovery: about %1 game hours (moodle on the patient)", r.postop.hours), COL.info)
    end
    line(S.T("Res_XP", "First Aid XP +%1", r.xp or 0), COL.info)
    line(S.T("Res_Aftercare", "Keep the wound dressed."), COL.dim)
end

function Op:render()
    ISPanel.render(self)
    drawTooltip(self, self.hoverTip)
end

local function inBoard(self, x, y)
    local b = self.board
    return x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h
end
function Op:onMouseDown(x, y)
    -- Surgery 2.0: the bleeding alert's buttons come first
    for _, h in ipairs(self.alertHits or {}) do
        if x >= h.x and x <= h.x + h.w and y >= h.y and y <= h.y + h.h then
            if h.id == "switch" then self:switchToHemostasis(self.alertKind)
            else
                self.snoozeUntil = nowMs() + Op.SNOOZE_MS
                HMLog("SurgeryUI", "bleeding alert: keep going (asked again in %d s)", Op.SNOOZE_MS / 1000)
            end
            self.alertHits = nil
            return true
        end
    end
    if self.game and self.pause <= 0 and inBoard(self, x, y) then self.game:mouseDown(x, y); return true end
    return ISPanel.onMouseDown(self, x, y)
end
function Op:onRightMouseDown(x, y)
    if self.game and self.pause <= 0 and inBoard(self, x, y) and self.game.rightDown then self.game:rightDown(x, y); return true end
    return false
end
function Op:onMouseWheel(del)
    if self.game and self.pause <= 0 and self.game.wheel then self.game:wheel(del); return true end
    return false
end
function Op:onMouseUp(x, y)
    if self.game then self.game:mouseUp(x, y) end
    return ISPanel.onMouseUp(self, x, y)
end
function Op:onMouseUpOutside(x, y)
    if self.game then self.game:mouseUp(x, y) end
    return ISPanel.onMouseUpOutside(self, x, y)
end
function Op:onMouseMove(dx, dy)
    if self.moving then return ISPanel.onMouseMove(self, dx, dy) end
    if self.game and self.pause <= 0 then self.game:mouseMove(self:getMouseX(), self:getMouseY()) end
end
function Op:onMouseMoveOutside(dx, dy)
    if self.moving then return ISPanel.onMouseMoveOutside(self, dx, dy) end
    if self.game and self.pause <= 0 then self.game:mouseMove(self:getMouseX(), self:getMouseY()) end
end

function Op:close()
    if not self.sent then self:finish(true) end
    self:setVisible(false)
    self:removeFromUIManager()
    if C.op == self then C.op = nil end
end

-- ============================================================= ACTION
HM_SurgeryAction = ISBaseTimedAction:derive("HM_SurgeryAction")

function HM_SurgeryAction:new(doctor, patient, info)
    local o = ISBaseTimedAction.new(self, doctor)
    o.patient, o.info = patient, info
    o.maxTime = -1
    o.stopOnWalk, o.stopOnRun, o.stopOnAim = true, true, true
    return o
end
function HM_SurgeryAction:isValid()
    local ok = self.patient ~= nil and S.distance(self.character, self.patient) <= S.MAX_DISTANCE + 0.5
    if not ok and not self.hmInvalidLogged then
        self.hmInvalidLogged = true
        HMLog("SurgeryUI", "surgery action no longer valid: patient %s", self.patient and "too far away" or "gone")
    end
    return ok
end
function HM_SurgeryAction:waitToStart()
    if self.patient ~= self.character then self.character:faceThisObject(self.patient) end
    return self.character:shouldBeTurning()
end
function HM_SurgeryAction:start()
    HMLog("SurgeryUI", "operating window opens: %s on %s", tostring(self.info and self.info.sid), HMLogName(self.patient))
    pcall(function()
        self:setActionAnim(CharacterActionAnims and CharacterActionAnims.Bandage or "Loot")
        self:setAnimVariable("BandageType", "UpperBody")
    end)
    if C.op then C.op:close() end
    local ui = Op:new(self.character, self.info)
    ui:initialise()
    ui:addToUIManager()
    C.op = ui
    self.ui = ui
end
function HM_SurgeryAction:update()
    if self.patient ~= self.character then self.character:faceThisObject(self.patient) end
    if self.ui and (self.ui.sent or not self.ui:isVisible()) then self:forceComplete() end
end
function HM_SurgeryAction:stop()
    if self.ui and not self.ui.sent then HMLog("SurgeryUI", "surgery action stopped before the end -- aborting"); self.ui:finish(true) end
    ISBaseTimedAction.stop(self)
end
function HM_SurgeryAction:perform()
    ISBaseTimedAction.perform(self)
end

-- ============================================================= practice (phase 10)
-- a dummy patient: full blood, asleep, relieved; the surgeon's own skill and
-- the instruments the checklist found; this patient's workflow
function C.practice(prep)
    local doctor, sid = prep.doctor, prep.sid
    local ev = prep.eval or {}
    local steps = (type(ev.steps) == "table" and #ev.steps > 0) and ev.steps or S.flowFor(sid, nil, nil)
    local dummy = {}
    local d = S.difficulty(doctor, dummy, 0.8, 1, sid, ev.slots)
    local Lv = S.Live
    local sc = Lv.newScene({ sid = sid, startMl = 5000, maxMl = 5000, asepsis = ev.asepsis or 0.7, analgesia = 0.8,
        consciousness = 0.15, steps = Lv.coreSteps(steps) })
    local facts = { { k = "blood", v = 100 }, { k = "skill", v = d.gap or 0, bad = (d.gap or 0) < 0 },
        { k = "asepsis", v = math.floor((ev.asepsis or 0.7) * 100 + 0.5), bad = (ev.asepsis or 0.7) < 0.6 },
        { k = "tools", v = math.floor((ev.toolQ or 1) * 100 + 0.5), bad = (ev.toolQ or 1) < 0.999 } }
    local info = { permit = "practice-" .. tostring(nowMs()), practice = true, sid = sid, steps = steps, facts = facts,
        skill = d.skill, shake = d.shake, k = d.k, under = d.under, tools = d.tools, startQ = ev.toolQ or 1,
        live = true, liveBlood = Lv.dynamicBleeding(), emergency = Lv.emergencySwitch(), scene = Lv.snapshot(sc) }
    -- never close a REAL operation for a practice one
    if C.op and not C.op.practice and not C.op.result then
        HMLog("SurgeryUI", "practice refused: an operation is under way")
        prep.status = S.T("PracticeBusy", "Finish the operation under way first.")
        return nil
    end
    if C.op then C.op:close() end
    local ui = Op:new(doctor, info)
    ui:initialise()
    ui:addToUIManager()
    C.op = ui
    HMLog("SurgeryUI", "practice window for %s (%d steps)", tostring(sid), #steps)
    return ui
end

-- ============================================================= requests
function C.request(doctor, patient, partName, sid, consent)
    HMLog("SurgeryUI", "asking to begin %s on %s's %s (consent here: %s)", tostring(sid), HMLogName(patient), tostring(partName), tostring(consent))
    C.doctor = doctor
    C.pending = { patient = patient, sid = sid, part = partName }
    local args = { sid = sid, part = partName, consent = consent == true }
    if isClient and isClient() then
        if patient ~= doctor then args.patientOnline = patient:getOnlineID() end
    else
        args.patientNum = patient:getPlayerNum()
    end
    send("Begin", args)
end

-- HTS 1.3.12 (owner 2026-12-09: "the surgery succeeded but the patient's
-- illness does not show TREATING"): the doctor's window shows another
-- player from an exam snapshot that is only read again every 10 s. Ask for
-- a fresh one as soon as the result arrives (EHR does the same after giving
-- a medicine), so TREATING and the new cooldown show at once.
function C.refreshPatientView(patient, why)
    local me = C.doctor or getPlayer()
    if not patient or not me or patient == me then return end
    if not (isClient and isClient()) then return end
    local MP = EHR and EHR.MPExamination
    if not (MP and MP.RequestExamData) then
        HMLog("SurgeryUI", "cannot read %s again after %s: EHR exam request missing", HMLogName(patient), tostring(why))
        return
    end
    HMLog("SurgeryUI", "reading %s again after %s (fresh exam data)", HMLogName(patient), tostring(why))
    HMLogErr("SurgeryUI", "RequestExamData", pcall(MP.RequestExamData, me, patient, true, true))
end

function C.onServerCommand(module, command, args)
    if module ~= MODULE then return end
    args = args or {}
    -- Surgery 2.0 phase 9: assistant commands (HM_SurgeryAssist.lua)
    if C.onAssistCommand and C.onAssistCommand(command, args) then return end
    if command ~= "State" then HMLog("SurgeryUI", "server: %s%s", tostring(command), args.reason and (" (" .. tostring(args.reason) .. ")") or (args.grade and (" " .. tostring(args.grade)) or "")) end
    if command == "AwaitConsent" then
        if C.prep then C.prep.waiting = true; C.prep.status = S.T("AskingConsent", "Asking the patient for consent...") end
        return
    elseif command == "ConsentAsk" then
        -- someone wants to operate on me: the form, then my answer to the server
        local me = getPlayer()
        C.openConsent({ sid = args.sid, part = args.part, risks = args.risks, doctor = args.doctor,
            seconds = tonumber(args.seconds) or S.CONSENT_SECONDS, player = me }, function(yes)
                HMLog("SurgeryUI", "consent to %s by %s: %s", tostring(args.sid), tostring(args.doctor), yes and "YES" or "no")
                sendClientCommand(me, MODULE, "ConsentReply", { id = args.id, yes = yes == true })
            end)
        return
    elseif command == "Denied" then
        local text = S.T("Denied_" .. tostring(args.reason), S.T("Denied_NotReady", "Not ready."))
        if C.prep then C.prep.waiting = false; C.prep.status = text; C.prep:reevaluate(true) end
        local d = C.doctor or getPlayer()
        if d and d.setHaloNote then d:setHaloNote(text, 255, 90, 90, 250) end
    elseif command == "MasterySaved" then
        -- 1.3.21: First Aid above 5 kept a supply
        local d = C.doctor or getPlayer()
        if d and d.setHaloNote then d:setHaloNote(S.T("MasterySaved", "Mastery: supply not used up"), 120, 230, 120, 250) end
        return
    elseif command == "Begin" then
        local p = C.pending
        if not p then HMLog("SurgeryUI", "Begin arrived but nothing is pending -- ignored"); return end
        if C.prep then C.prep:close() end
        S.Sources.forget()
        ISTimedActionQueue.add(HM_SurgeryAction:new(C.doctor or getPlayer(), p.patient, args))
    elseif command == "State" then
        if C.op and C.op.info and C.op.info.permit == args.permit then C.op:onState(args.scene) end
        return
    elseif command == "Result" then
        if C.op and C.op.info and C.op.info.permit == args.permit then C.op:showResult(args)
        else HMLog("SurgeryUI", "Result for permit %s but no matching window open", tostring(args.permit)) end
        S.Sources.forget()
        local p = C.pending
        if p and p.patient then C.refreshPatientView(p.patient, "surgery " .. tostring(args.grade)) end
    end
end

if Events and Events.OnServerCommand and not C.registered then
    C.registered = true
    Events.OnServerCommand.Add(C.onServerCommand)
end

-- ============================================================= menus
-- Request 2026-10-02: no "Surgery" entry in the body-part right-click menu;
-- operations start from the medical window's Surgery tab only (the tab and
-- the first tab's Surgery button). C.install stays for callers.
function C.menuFor() return false end
function C.install() C.installed = true end

if Events and Events.OnGameStart then Events.OnGameStart.Add(C.install) end

-- HARMONIE (2026-10-11): drag the pre-op list's scroll bar (HARMONIE_UIKit)
if HARMONIE_Scroll then HARMONIE_Scroll.install(HM_SurgeryPrepUI) end
