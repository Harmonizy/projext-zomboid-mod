--============================================================================
-- HARMONIE - ROCK N ROLE 1.15.0: the Lifestyle professions on this player's side (client)
--
-- Tells the world side what this player does (music, dance, clean, zen, art):
-- at a change and every few seconds while it goes on, never more.
--============================================================================

require "HARMONIE_RNR/RNR_Client"
local K = HARMONIE_RNR
local C, J = K.Client, K.Life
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

return L
