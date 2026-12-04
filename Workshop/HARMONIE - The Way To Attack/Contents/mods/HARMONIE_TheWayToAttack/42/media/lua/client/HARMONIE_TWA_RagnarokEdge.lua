-- TWA 1.8.0: Damascus Rok blades hold their edge -- they lose sharpness at a
-- fraction of the normal rate (TWARok.DamascusEdge, shared/HARMONIE_TWA_Ragnarok.lua).
-- From "Ragnarok Weapons" by Fen (reused with permission).
require "HARMONIE_TWA_Ragnarok"

local last = {}

local function check(player)
    if not player or player:isDead() then return end
    local w = player:getPrimaryHandItem()
    if not w or not instanceof(w, "HandWeapon") then return end
    local keep = TWARok.DamascusEdge[w:getFullType()]
    if not keep or not w.getSharpness then return end
    local id = w:getID()
    local sh = w:getSharpness()
    local prev = last[id]
    if prev and sh < prev - 0.00001 and sh > 0 then
        sh = sh + (prev - sh) * (1 - keep)
        w:setSharpness(sh)
        if isClient() and syncHandWeaponFields then pcall(syncHandWeaponFields, player, w) end
    end
    last[id] = sh
end
Events.OnPlayerUpdate.Add(check)
