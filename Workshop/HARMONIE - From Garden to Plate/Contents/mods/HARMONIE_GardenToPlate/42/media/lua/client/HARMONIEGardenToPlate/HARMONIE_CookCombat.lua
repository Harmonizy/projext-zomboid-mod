--[[
    HARMONIE - From Garden to Plate: the "fury" dish buff (GTP 1.11.3).

    Owner 2026-11-29: "no deep-sleep buff -- can it be one that raises
    DMG / CRIT / MIN / MAX?" -> way A (owner's pick): extra damage on each
    hit, the weapon's own stats are NEVER changed (so it never fights
    Mercenary Is Life, which sets weapon crit / damage from its parts, and
    nothing can stay on a weapon after a save or a crash). Melee only, on
    zombies only (no PvP change). Values are fixed (the dish level only
    multiplies the minutes): K.EXTRA.fury = { "HIT_MELEE", dmg, critPct,
    critMul } -- damage x (1 + dmg) = min and max both up, plus critPct %
    chance that this hit counts as a crit (the hit's damage x critMul in
    all). Both scale with the sandbox extra-buff strength.

    The same way MIL's bayonet does it: on the attacker's own machine,
    OnWeaponHitCharacter lowers the zombie's health by the extra. No crit
    animation for our crit -- the damage is real.
]]--

require "HARMONIEGardenToPlate/HARMONIE_CookBuffs"

HARMONIE_GTP = HARMONIE_GTP or {}
local K = HARMONIE_GTP.Cook

local function log(fmt, ...) if HARMONIE_GTP.Log then HARMONIE_GTP.Log("CookCombat", fmt, ...) end end
local function logOnce(key, fmt, ...) if HARMONIE_GTP.LogOnce then HARMONIE_GTP.LogOnce("CookCombat:" .. key, "CookCombat", fmt, ...) end end

-- tally, one log line a game hour (never per hit)
K.furyTally = K.furyTally or { hits = 0, crits = 0, extra = 0 }

-- is fury on for this local player? -> its entry or nil
local function furyOn(player)
    local b = K.myBuffNow and K.myBuffNow(player)
    if not b then return nil end
    for _, x in ipairs(b.xs or {}) do
        if x.kind == "fury" then return x end
    end
    return nil
end
K.furyOn = furyOn

-- the extra damage for one hit: (extra, crit?)
function K.furyExtra(damage, roll)
    local e = K.EXTRA.fury and K.EXTRA.fury[1]
    damage = tonumber(damage) or 0
    if not e or damage <= 0 then return 0, false end
    local st = K.extraStrength and K.extraStrength() or 1
    local extra = damage * (tonumber(e[2]) or 0) * st
    local chance = (tonumber(e[3]) or 0) * st
    local crit = (roll or ZombRand(100)) < chance
    if crit then extra = extra + damage * ((tonumber(e[4]) or 1) - 1) end
    return math.max(0, extra), crit
end

local function onHit(attacker, target, weapon, damage)
    if not attacker or not target then return end
    if attacker.isLocalPlayer and not attacker:isLocalPlayer() then return end
    if not instanceof(target, "IsoZombie") then return end
    if weapon and weapon.isRanged and weapon:isRanged() then return end
    if not furyOn(attacker) then return end
    local hp = tonumber(target:getHealth()) or 0
    if hp <= 0 then return end
    local extra, crit = K.furyExtra(damage)
    if extra <= 0 then return end
    target:setHealth(math.max(0, hp - extra))
    -- The Way To Attack's damage numbers read the health before the hit
    -- (OnHitZombie) and again a tick later, so the popup already holds our
    -- extra; our crit gets its "!" too (display only -- TWA's damage, gems
    -- and tiers read the weapon, which we never change)
    if crit and TWAZombieHP and type(TWAZombieHP.pending) == "table" then
        for _, c in ipairs(TWAZombieHP.pending) do
            if c.zombie == target then c.crit = true end
        end
    end
    local t = K.furyTally
    t.hits, t.extra = t.hits + 1, t.extra + extra
    if crit then t.crits = t.crits + 1 end
end

if Events then
    if Events.OnWeaponHitCharacter then
        Events.OnWeaponHitCharacter.Add(function(attacker, target, weapon, damage)
            local ok, err = pcall(onHit, attacker, target, weapon, damage)
            if not ok then logOnce("hit", "fury buff on a hit FAILED: %s", tostring(err)) end
        end)
    else
        logOnce("noevent", "OnWeaponHitCharacter does not exist in this game version -- the fury buff does nothing")
    end
    if Events.EveryHours then
        Events.EveryHours.Add(function()
            local t = K.furyTally
            if t.hits > 0 then
                log("last game hour: fury buff on %d melee hit(s), %d crit(s), +%.2f damage in all", t.hits, t.crits, t.extra)
            end
            K.furyTally = { hits = 0, crits = 0, extra = 0 }
        end)
    end
end
