--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.5: no sledgehammer and no fire in a colony (shared)
--
-- The game's own action for destroying (ISDestroyStuffAction) is refused for
-- everything that stands in a colony, by the client and by the server; the
-- cursor of the sledgehammer shows it before. Admins may, so that they can
-- build the colony.
-- Fire: twice a second the world side looks through the list of all fires of
-- the game and puts out those in a colony, before they burn walls or spread.
-- Campfires and other lasting fires stay.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
local K = HARMONIE_TWID
local call = K.call
K.Protect = K.Protect or {}
local P = K.Protect
P.wrapped = P.wrapped or {}

function P.colonies()
    if K.authority() then return K.Server and K.Server.store().colonies end
    return K.Client and K.Client.colonies()
end
-- may this person not destroy anything on this square?
function P.refused(p, sq)
    if not p or not sq or not K.on("Enabled") or not K.on("ProtectColony") then return false end
    local x, y = tonumber(call(sq, "getX")), tonumber(call(sq, "getY"))
    return x ~= nil and y ~= nil and K.colonyAt(P.colonies(), x + 0.5, y + 0.5) ~= nil and not K.isAdmin(p)
end
function P.action(a)
    local o = a.item or a.object or a.thumpable
    local no = P.refused(a.character, o and call(o, "getSquare"))
    if no then
        K.logOnce("sledge" .. K.nameOf(a.character), "Protect", "%s wanted to destroy something in a colony: refused", K.nameOf(a.character))
        local C = K.Client
        if C and C.me and a.character == C.me() and K.nowMs() - (P.toldAt or -9999) > 3000 then
            P.toldAt = K.nowMs()
            C.tell(K.T("IGUI_TWID_Msg_nosledge"), true)
        end
    end
    return no
end
function P.wrap(class, method, check)
    local t, key = _G[class], class .. "." .. method
    if P.wrapped[key] or type(t) ~= "table" or type(t[method]) ~= "function" then return end
    P.wrapped[key] = true
    local orig = t[method]
    t[method] = function(self, ...)
        local ok, no = pcall(check, self, ...)
        if not ok then K.logOnce("protect" .. key, "Protect", "%s cannot be checked: %s", key, tostring(no)) end
        if ok and no then return false end
        return orig(self, ...)
    end
    K.log("Protect", "%s is watched", key)
end
-- ------------------------------------------------------------------ fire
P.EVERY = 500
function P.each(list, fn)
    local all = {}
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do all[#all + 1] = list:get(i) end
    for _, o in ipairs(all) do fn(o) end      -- a copy: putting out changes the list
end
function P.inColony(sq)
    local x, y = tonumber(call(sq, "getX")), tonumber(call(sq, "getY"))
    return x and y and K.colonyAt(P.colonies(), x + 0.5, y + 0.5) or nil
end
function P.putOut(fire)
    local sq = call(fire, "getSquare")
    if not sq or call(fire, "isCampfire") == true or call(fire, "isPermanent") == true then return end
    local c = P.inColony(sq)
    if not c then return end
    call(sq, "stopFire")
    if isServer and isServer() then call(sq, "transmitStopFire") end
    if K.nowMs() - (P.saidAt or -60000) >= 60000 then
        P.saidAt = K.nowMs()
        K.log("Protect", "fire in \"%s\" put out at %.0f,%.0f (told once a minute)", tostring(c.name), call(sq, "getX"), call(sq, "getY"))
    end
end
-- a new fire is looked at in the next moment (it is not on its square yet)
P.fresh = {}
function P.newFire(fire) if K.authority() and fire and #P.fresh < 200 then P.fresh[#P.fresh + 1] = fire end end
function P.tick()
    local now = K.nowMs()
    if #P.fresh > 0 then
        local l = P.fresh
        P.fresh = {}
        if K.on("Enabled") and K.on("NoFireInColony") then for _, f in ipairs(l) do P.putOut(f) end end
    end
    if now - (P.at or -P.EVERY) < P.EVERY then return end
    P.at = now
    if not K.on("Enabled") or not K.on("NoFireInColony") or K.countOf(P.colonies() or {}) == 0 then return end
    -- people who burn, on both sides: the client moves its own player
    local function person(p)
        if p and call(p, "isOnFire") == true and K.colonyAt(P.colonies(), p:getX(), p:getY()) then call(p, "StopBurning") end
    end
    if not K.authority() then return person(K.Client and K.Client.me()) end
    local _, list = K.Server.online()
    for _, p in ipairs(list) do person(p) end
    local fires = IsoFireManager and IsoFireManager.FireStack
    if not fires then return K.logOnce("firestack", "Protect", "the list of fires cannot be read: only new fires are put out in colonies") end
    P.each(fires, P.putOut)
end
function P.start()
    P.wrap("ISDestroyStuffAction", "isValid", P.action)
    P.wrap("ISDestroyStuffAction", "complete", P.action)
    P.wrap("ISDestroyCursor", "isValid", function(self, sq) return P.refused(self.character, sq) end)
end
if ISDestroyStuffAction == nil then pcall(require, "TimedActions/ISDestroyStuffAction") end
P.start()
for _, name in ipairs({ "OnGameStart", "OnServerStarted" }) do if Events and Events[name] then Events[name].Add(P.start) end end
if Events and Events.OnNewFire then Events.OnNewFire.Add(P.newFire) end
if Events and Events.OnTick then
    Events.OnTick.Add(function()
        local ok, err = pcall(P.tick)
        if not ok then P.at = K.nowMs() + 10000; K.logOnce("fire" .. tostring(err), "Protect", "ERROR with fire: %s", tostring(err)) end
    end)
end

return P
