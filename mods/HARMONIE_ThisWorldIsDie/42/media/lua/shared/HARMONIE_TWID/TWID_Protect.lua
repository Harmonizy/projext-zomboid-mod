--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: no sledgehammer in a colony (shared)
--
-- The game's own action for destroying (ISDestroyStuffAction) is refused for
-- everything that stands in a colony, by the client and by the server; the
-- cursor of the sledgehammer shows it before. Admins may, so that they can
-- build the colony.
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
function P.start()
    P.wrap("ISDestroyStuffAction", "isValid", P.action)
    P.wrap("ISDestroyStuffAction", "complete", P.action)
    P.wrap("ISDestroyCursor", "isValid", function(self, sq) return P.refused(self.character, sq) end)
end
if ISDestroyStuffAction == nil then pcall(require, "TimedActions/ISDestroyStuffAction") end
P.start()
for _, name in ipairs({ "OnGameStart", "OnServerStarted" }) do if Events and Events[name] then Events[name].Add(P.start) end end

return P
