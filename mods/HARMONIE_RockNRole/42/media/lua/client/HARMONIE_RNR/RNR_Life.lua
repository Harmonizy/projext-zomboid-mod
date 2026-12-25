--============================================================================
-- HARMONIE - ROCK N ROLE 1.15.0: the Lifestyle professions on this player's side (client)
--
-- Tells the world side what this player does (music, dance, clean, zen, art):
-- at a change and every few seconds while it goes on, never more. And the
-- line of the Therapist: stress, boredom, unhappiness as numbers.
--============================================================================

require "HARMONIE_RNR/RNR_Hud"
local K = HARMONIE_RNR
local C, HU, FX, J = K.Client, K.Hud, K.FX, K.Life
local COL, T = K.Window.COL, K.T
K.LifeClient = K.LifeClient or {}
local L = K.LifeClient

function L.tick()
    local now = K.nowMs()
    if now < (L.at or 0) then return end
    L.at = now + 500
    local p = C.me()
    if not p or not C.st or #K.circles() == 0 then return end
    local k = J.look(p)
    if k == L.k and (k == nil or now - (L.told or 0) < J.TELL_MS) then return end
    L.k, L.told = k, now
    C.send("doing", { k = k })
end
if Events and Events.OnTick then Events.OnTick.Add(function() L.tick() end) end

HU.add("therapist.read_mood", 8, function(p)
    local function n(name, k) return math.floor((FX.stat(p, name) or 0) * k + 0.5) end
    local s, b, u = n("STRESS", 100), n("BOREDOM", 1), n("UNHAPPINESS", 1)
    if s + b + u == 0 then return nil end
    return T("IGUI_RNR_Hud_mood", tostring(s), tostring(b), tostring(u)), math.max(s, b, u) >= 50 and COL.bad or COL.text, { "mood" }, T("IGUI_RNR_Hud_mood_t")
end)

return L
