--[[
    HARMONIE - How to Survive : Surgery 2.0 phase 9 -- assisting a surgery (client, MP)

    The server tells the players around when someone starts / ends an
    operation ("OpBusy"). Right-click near that surgeon -> "Assist <name>'s
    surgery" -> "JoinAssist". The assistant's own small window shows the
    patient monitor and three jobs, each a real effect the server applies:
      * Hold the patient -- keep pressing (every few seconds): the patient
        moves half as much on the surgeon's board;
      * Suction -- the field gets clearer (visibility), once every 3 s;
      * Stop the bleeding -- when bleeding runs, play the hemostasis game
        here: the surgeon goes on with the step.
    First Aid XP at the end only for work really done (server).
]]--

require "ISUI/ISPanel"
require "ISUI/ISButton"
require "HARMONIEHomeMedic/Surgery/HM_SurgeryUI"

local S = HM_Surgery
local C = S.Client
local G = HM_SurgeryGames
local MODULE = "HARMONIE_HM_Surgery"
local FONT, FONT_M = UIFont.Small, UIFont.Medium
local function nowMs() return getTimestampMs and getTimestampMs() or 0 end
local function fh(f) return getTextManager():getFontHeight(f or FONT) end
local function tw(t, f) return getTextManager():MeasureStringX(f or FONT, t or "") end
local function log(fmt, ...) if HMLog then HMLog("SurgeryAssist", fmt, ...) end end

C.busy = C.busy or {}           -- surgeon online id -> { sid, name, at }
C.BUSY_TTL_MS = 25 * 60 * 1000
C.ASSIST_RANGE = 3

local function enabled() return not (S.Live and S.Live.opt) or S.Live.opt("SurgeryAssistants", true) ~= false end
local function me() return getSpecificPlayer and getSpecificPlayer(0) or (getPlayer and getPlayer()) end
local function send(command, args) local p = me(); if p and sendClientCommand then sendClientCommand(p, MODULE, command, args) end end

-- ============================================================= assistant window
HM_SurgeryAssistUI = ISPanel:derive("HM_SurgeryAssistUI")
local A = HM_SurgeryAssistUI

function A:new(info)
    local w, h = math.min(620, getCore():getScreenWidth() - 40), math.min(470, getCore():getScreenHeight() - 40)
    local o = ISPanel.new(self, getCore():getScreenWidth() - w - 30, 120, w, h)
    o.info, o.permit, o.doctor, o.sid = info, info.permit, info.doctor, info.sid
    o.scene = S.Live.fromSnapshot(info.sid, info.scene)
    o.emergencyOn = info.emergency == true
    o.backgroundColor = { r = 0.012, g = 0.05, b = 0.068, a = 0.96 }
    o.borderColor = { r = 0.22, g = 0.72, b = 0.95, a = 1 }
    o.moveWithMouse = true
    o.monY, o.monH = 14 + fh(FONT_M) + 8, fh() * 2 + 8
    o.board = { x = 16, y = o.monY + o.monH + 10, w = w - 32, h = h - (o.monY + o.monH + 10) - 60 }
    o.last = nowMs()
    return o
end

function A:createChildren()
    ISPanel.createChildren(self)
    local bh = fh() + 12
    local y = self.height - bh - 10
    local function btn(x, label, fn, tip)
        local b = ISButton:new(x, y, tw(label) + 24, bh, label, self, fn)
        b.tooltip = tip
        b:initialise(); self:addChild(b)
        return b
    end
    self.holdBtn = btn(16, S.T("Assist_Hold", "Hold the patient"), A.onHold, S.T("Assist_HoldTip", "Keep pressing every few seconds: the patient moves half as much on the surgeon's board."))
    self.suctionBtn = btn(self.holdBtn.x + self.holdBtn.width + 8, S.T("Assist_Suction", "Suction"), A.onSuction, S.T("Assist_SuctionTip", "Clear the blood from the field (once every 3 seconds): the surgeon sees better."))
    self.bleedBtn = btn(self.suctionBtn.x + self.suctionBtn.width + 8, S.T("Assist_Bleed", "Stop the bleeding"), A.onBleed, S.T("Assist_BleedTip", "When bleeding runs: stop it here while the surgeon goes on with the step."))
    self.leaveBtn = btn(self.width - 116, S.T("Assist_Leave", "Leave"), A.onLeave)
end

function A:act(kind, extra)
    local args = { doctor = self.doctor, kind = kind }
    for k, v in pairs(extra or {}) do args[k] = v end
    send("AssistAct", args)
end
function A:onHold() self.holdUntil = nowMs() + 5000; self:act("hold") end
function A:onSuction() self:act("suction") end
-- 1.3.19: the button handles the most urgent complication -- bleeding as
-- before, or the patient crashing, waking up, the drip bag empty, a field
-- full of blood -- with its own minigame, while the surgeon goes on
function A:onBleed()
    if self.game or self.ended or not self.emergencyOn then return end
    local kind = S.Live.alert(self.scene)
    if not kind then return end
    local def = S.Live.COMPLICATIONS and S.Live.COMPLICATIONS[kind] or { game = "pulse" }
    self.game = G.new(def.game, { skill = 0.5, shake = 0.1, tool = 1, k = 1, under = 0, emergency = true, scene = self.scene })
    if self.game then
        self.gameKind = kind
        self:act("emStart", { ek = HM_SurgeryOpUI.emCode and HM_SurgeryOpUI.emCode(kind) or nil })
        log("assistant: handling %s (game %s)", kind, tostring(def.game))
    end
end
function A:onLeave()
    if not self.ended then send("LeaveAssist", { doctor = self.doctor }) end
    self:close()
end
function A:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if C.assist == self then C.assist = nil end
end
function A:onState(snap) self.scene = S.Live.fromSnapshot(self.sid, snap) end
function A:onEnd(args)
    self.ended = args or {}
    self.game = nil
    log("assistant: the operation ended (%s, XP %s)", tostring(self.ended.state), tostring(self.ended.xp))
end

function A:update()
    ISPanel.update(self)
    local t = nowMs()
    local dt = math.min(100, t - self.last)
    self.last = t
    if self.scene and not self.ended then S.Live.advance(self.scene, dt / 1000, 0) end
    if self.game then
        self.game:update(dt)
        if self.game.done then
            local sc = self.game:score()
            self.game = nil
            self:act("emEnd", { score = sc })
        end
    end
    local kind = self.scene and S.Live.alert(self.scene)
    self.bleedBtn:setEnable(self.emergencyOn and kind ~= nil and not self.game and not self.ended)
    local label = kind and (kind == "bleeding" and S.T("Assist_Bleed", "Stop the bleeding") or S.T("Assist_Fix_" .. kind, kind)) or S.T("Assist_Bleed", "Stop the bleeding")
    if self.bleedBtn.title ~= label then self.bleedBtn:setTitle(label); if self.bleedBtn.setWidth then self.bleedBtn:setWidth(tw(label) + 24) end end
    self.holdBtn:setEnable(not self.ended)
    self.suctionBtn:setEnable(not self.ended)
end

function A:prerender()
    ISPanel.prerender(self)
    self.hoverTip = nil
    local title = S.T("Assist_Title", "Assisting: %1", S.T("Name_" .. tostring(self.sid), tostring(self.sid)))
    self:drawText(C.fit and C.fit(title, self.width - 32, FONT_M) or title, 16, 12, 0.9, 0.93, 0.97, 1, FONT_M)
    if self.scene then HM_SurgeryOpUI.drawMonitor(self) end
    local b = self.board
    if self.ended then
        self:drawTextCentre(S.T("State_" .. tostring(self.ended.state), tostring(self.ended.state)), self.width / 2, b.y + b.h / 2 - 20, 0.9, 0.93, 0.97, 1, FONT_M)
        self:drawTextCentre(S.T("Assist_XP", "First Aid XP for your work: +%1", self.ended.xp or 0), self.width / 2, b.y + b.h / 2 + 10, 0.45, 0.7, 1, 1, FONT)
    elseif self.game then
        self:setStencilRect(b.x, b.y, b.w, b.h)
        self.game:render(self, b.x, b.y, b.w, b.h)
        self:clearStencilRect()
    else
        local held = self.holdUntil and nowMs() < self.holdUntil
        local lines = { S.T("Assist_Help", "Help the surgeon: hold the patient, clear the field, stop bleeding when it runs.") }
        if held then lines[#lines + 1] = S.T("Assist_Holding", "Holding the patient (%1 s)", math.ceil((self.holdUntil - nowMs()) / 1000)) end
        local now = self.scene and S.Live.alert(self.scene)
        if now == "bleeding" then lines[#lines + 1] = S.T("Assist_BleedNow", "BLEEDING -- you can stop it now.")
        elseif now then lines[#lines + 1] = S.T("Assist_Now_" .. now, now) end
        for i, l in ipairs(lines) do self:drawText(l, b.x + 4, b.y + 6 + (i - 1) * (fh() + 4), 0.85, 0.88, 0.92, 1, FONT) end
    end
end

local function inBoard(self, x, y) local b = self.board; return x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h end
function A:onMouseDown(x, y) if self.game and inBoard(self, x, y) then self.game:mouseDown(x, y); return true end return ISPanel.onMouseDown(self, x, y) end
function A:onMouseUp(x, y) if self.game then self.game:mouseUp(x, y) end return ISPanel.onMouseUp(self, x, y) end
function A:onMouseMove(dx, dy)
    if self.moving then return ISPanel.onMouseMove(self, dx, dy) end
    if self.game then self.game:mouseMove(self:getMouseX(), self:getMouseY()) end
end

-- ============================================================= commands (called from HM_SurgeryUI's handler)
function C.onAssistCommand(command, args)
    if command == "OpBusy" then
        local id = tonumber(args.doctor)
        if id then C.busy[id] = args.on and { sid = args.sid, name = args.name, at = nowMs() } or nil end
        return true
    elseif command == "AssistBegin" then
        if C.assist then C.assist:close() end
        local ui = A:new(args)
        ui:initialise(); ui:addToUIManager()
        C.assist = ui
        log("assisting %s (doctor %s)", tostring(args.sid), tostring(args.doctor))
        return true
    elseif command == "AssistDenied" then
        local p = me()
        if p and p.setHaloNote then p:setHaloNote(S.T("AssistNo_" .. tostring(args.reason), tostring(args.reason)), 255, 90, 90, 250) end
        return true
    elseif command == "AssistEnd" then
        if C.assist then C.assist:onEnd(args) end
        return true
    elseif command == "AssistJoined" then
        if C.op then C.op.assistCount = tonumber(args.count) or 0 end
        local p = me()
        if p and p.setHaloNote then
            p:setHaloNote(args.left and S.T("Assist_Left", "%1 stopped assisting", tostring(args.name)) or S.T("Assist_Joined", "%1 is assisting", tostring(args.name)), 120, 200, 255, 250)
        end
        return true
    elseif command == "State" and C.assist and C.assist.permit == args.permit and not (C.op and C.op.info and C.op.info.permit == args.permit) then
        C.assist:onState(args.scene)
        return true
    end
    return false
end

-- ============================================================= right-click
function C.joinAssist(_, id)
    log("asking to assist surgeon %s", tostring(id))
    send("JoinAssist", { doctor = id })
end

local function onFillMenu(playerNum, context)
    if not enabled() or not (isClient and isClient()) then return end
    local p = getSpecificPlayer and getSpecificPlayer(playerNum)
    if not p or not getPlayerByOnlineID then return end
    local t = nowMs()
    for id, b in pairs(C.busy) do
        if t - (b.at or 0) > C.BUSY_TTL_MS then C.busy[id] = nil
        else
            local doc = getPlayerByOnlineID(id)
            if doc and doc ~= p and S.distance(p, doc) <= C.ASSIST_RANGE + 1 then
                context:addOption(S.T("Assist_Menu", "Assist %1's surgery", tostring(b.name or "?")), nil, C.joinAssist, id)
            end
        end
    end
end

if Events and Events.OnFillWorldObjectContextMenu and not C.assistMenuHooked then
    C.assistMenuHooked = true
    Events.OnFillWorldObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(onFillMenu, "HM"))
end
