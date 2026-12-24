-- TWA 1.8.23 (owner 2026-12-24: "the condition differs between held and put
-- down"): a weapon in the inventory / loot window shows its real condition.
-- The game makes a new object of a dropped / boxed weapon at the script's max;
-- TWAWeaponState.ensure puts the gems' values back on it. The tooltip does the
-- same for the one weapon it shows (HARMONIE_TWA_TierTooltip.lua).
require "HARMONIE_TWA_WeaponState"

local WS = TWAWeaponState
local AGAIN_MS = 3000   -- the same container with the same number of items is not walked again before this
local seen, nSeen = {}, 0

local function look(inv)
    local items = inv and inv.getItems and inv:getItems()
    if not items then return 0 end
    local size = items:size()
    if size == 0 then return 0 end
    local now = getTimestampMs()
    local s = seen[inv]
    if s and s.n == size and now - s.t < AGAIN_MS then return 0 end
    if not s then
        if nSeen >= 200 then seen = {}; nSeen = 0 end
        nSeen = nSeen + 1
    end
    seen[inv] = { n = size, t = now }
    local n = 0
    for i = 0, size - 1 do
        local it = items:get(i)
        if it and instanceof(it, "HandWeapon") and WS.ensure(it) then n = n + 1 end
    end
    return n
end

if Events and Events.OnRefreshInventoryWindowContainers then
    Events.OnRefreshInventoryWindowContainers.Add(function(page, state)
        if state ~= "end" or not page or not page.backpacks then return end
        for _, bp in ipairs(page.backpacks) do
            local ok, n = pcall(look, bp.inventory)
            if not ok then
                TWALogOnce("view:fail", "State", "weapons in the window could not be looked at: %s", tostring(n))
            elseif n > 0 then
                TWALogOnce("view:first", "State", "inventory window: %d weapon(s) got their gems' condition back before being shown (later ones not logged)", n)
            end
        end
    end)
end

-- MP: the game's syncItemFields sends THIS client's condition and head to the
-- server (taking a weapon off the hotbar does it). A copy still at the script's
-- max would overwrite the real values with the cut ones: put them back first.
-- Forwarded with varargs (Java picks the overload by the argument count).
local function wrapSync()
    if TWA_SYNC_FIELDS_WRAPPED or not (isClient and isClient()) or not syncItemFields then return end
    TWA_SYNC_FIELDS_WRAPPED = true
    local orig = syncItemFields
    syncItemFields = function(...)
        local a = { ... }
        if a[2] then pcall(WS.seen, a[2]) end
        return orig(...)
    end
    TWALog("State", "syncItemFields: a weapon gets its gems' condition back before it is sent")
end
wrapSync()
if Events and Events.OnGameStart then Events.OnGameStart.Add(wrapSync) end
