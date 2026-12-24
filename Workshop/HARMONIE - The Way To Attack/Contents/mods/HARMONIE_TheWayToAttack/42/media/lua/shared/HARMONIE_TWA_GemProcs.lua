--============================================================================
-- HARMONIE_TheWayToAttack -- gem chances (1.8.4)
--
-- Owner 2026-12-04: "Peridot: a chance to multi-hit, Pure 100%; one gem a
-- chance to set on fire (fire is weak, so a high chance -- Opal, Pure 100%);
-- one gem a chance to strike twice, Pure 5% (Alexandrite)". The amounts are
-- in G.GEMS ("special" entries MultiHit / Ignite / DoubleHit, each state a
-- fifth of the Pure value like every gem).
--
-- How the game does it (read from its B42 classes, owner's upload):
--   * the ATTACKER's machine picks the zombies a swing hits:
--     CombatManager.attackCollisionCheck (local player only) raises
--     OnWeaponSwingHitPoint, then calculateHitInfoList takes
--     weapon:getMaxHitCount() targets -- 1 for any melee weapon unless the
--     sandbox MultiHitZombies is on. The server only re-rolls each target's
--     hit chance (PlayerHit.rollHits); it does not cut the count.
--   * the SERVER works out each hit's damage with its own copy of the weapon
--     (found by id in the player's inventory -- the gems are there) and
--     every machine then runs zombie:Hit with that damage; OnHitZombie fires
--     inside IsoZombie.Hit, BEFORE the damage.
--   * a burning zombie loses fireKillRate (0.0038) / 20 health per frame
--     (x the game speed): about 0.006 a second, dead in roughly 3-4 real
--     minutes. It lights the ground under it only when the sandbox
--     FireSpread is on (IsoGameCharacter.SpreadFire / SpreadFireMP).
-- So:
--   * Peridot (MultiHit): on the attacker's machine at OnWeaponSwingHitPoint
--     (called from HARMONIE_TWA_WeaponDebug right after its reapply), the
--     chance is rolled and the weapon's MaxHitCount set to its base + 1
--     for this swing (or back to the base). 1.8.6 (owner: "Peridot even
--     with Multi Hit Zombies off"): with the sandbox off, a successful roll
--     turns the game's own MultiHitZombies option ON on THIS machine only
--     (never sent, never saved on purpose) and sets MaxHitCount 2; the very
--     next tick puts both back. The option is read in one place only
--     (calculateHitInfoList, right after this event, same call); between,
--     at most the target outline may show 2 zombies for a frame.
--     1.8.7 (owner: "can this get us kicked?" -- YES as 1.8.6 was): the
--     server's anti-cheat AntiCheatHitWeapon.isRateExceeded allows
--     projectileCount x MaxHitCount hits (at least 3 with MultiHitZombies on)
--     in 400 ms, MaxHitCount read from the SERVER's copy of the weapon;
--     AntiCheatHit defaults to Kick after 2 reports. So the server's copy of
--     a Peridot weapon gets MaxHitCount = base + 1 (P.serverMaxHit: from
--     G.applyDamage, from the owner's client when it equips or starts --
--     command "mh", the server checks its own copy -- and at every hit).
--     The server never picks targets with it; only the rate check reads it.
--   * Opal (Ignite) / Alexandrite (DoubleHit): decided by the SERVER (single
--     player: here) at OnHitZombie with the server's weapon. Its damage is
--     measured on the next tick (health before - after); a double hit deals
--     that again (zombie:applyDamage, capped at MAX_EXTRA), a fire hit calls
--     SetOnFire. The server then tells the players near the zombie
--     (sendServerCommand "HARMONIE_TWA_Proc" / "proc") and each client
--     does the same to its copy of the zombie, as the game does with a hit
--     -- whichever machine runs that zombie agrees. A client never decides.
-- Nothing is written to ModData.
--============================================================================

require "HARMONIE_TWA_GemSocket"

TWAGemProcs = TWAGemProcs or {}
local P = TWAGemProcs
local G = TWAGemSocket

P.NET, P.CMD = "HARMONIE_TWA_Proc", "proc"
P.WAIT_TICKS = 5        -- ticks to wait for the hit's damage to show
P.MAX_EXTRA = 50        -- a double hit never deals more than this (game health units)
P.SEND_RADIUS = 80      -- tiles: players this near the zombie are told
P.pending = {}

local function log(fmt, ...) if TWALog then TWALog("GemProc", fmt, ...) end end
local logged = {}
local function logOnce(key, fmt, ...)
    if logged[key] then return end
    logged[key] = true
    log(fmt, ...)
end

local function call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
local function finite(v)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end
local function mpClient() return isClient and isClient() end
local function mpServer() return isServer and isServer() end
local function nameOf(p) local n = call(p, "getUsername"); return n and tostring(n) or "?" end

-- the weapon's chance for one ability (0..1), from its sockets
function P.chance(weapon, key)
    if not weapon or not G.canUse(weapon) then return 0 end
    local ok, b = pcall(G.totalBonus, weapon)
    if not ok or type(b) ~= "table" then return 0 end
    local c = tonumber(b[key]) or 0
    return math.max(0, math.min(1, c))
end

-- TWA 1.8.18 (owner 2026-12-17: "Legendary weapons get a chance to hit
-- several zombies -- 2 targets -- built in, nothing else"): a weapon whose
-- recipe stats say tier 7 (Legendary: every Ragnarok weapon) has a chance
-- of sandbox LegendaryMultiHitChance percent (50) to hit 2 zombies with a
-- swing, with or without a gem. A Peridot on it adds up (1 - both miss).
P.LEGENDARY_TIER = 7
function P.legendary(weapon)
    if not weapon or not weapon.getFullType then return false end
    local okI, melee = pcall(function() return instanceof(weapon, "HandWeapon") and not weapon:isRanged() end)
    if not okI or not melee then return false end
    local st = TWARecipeData and TWARecipeData.Stats and TWARecipeData.Stats[weapon:getFullType()]
    return st ~= nil and tonumber(st.tier) == P.LEGENDARY_TIER
end
function P.legendaryChance(weapon)
    if not P.legendary(weapon) then return 0 end
    local t = SandboxVars and SandboxVars.TheWayToAttack
    local v = t and tonumber(t.LegendaryMultiHitChance)
    if v == nil or v ~= v then v = 50 end
    return math.max(0, math.min(1, v / 100))
end
-- the swing's chance to hit one more zombie: Peridot sockets + Legendary
function P.multiHitChance(weapon)
    local a = G.canUse(weapon) and P.chance(weapon, "MultiHit") or 0
    local b = P.legendaryChance(weapon)
    return 1 - (1 - a) * (1 - b)
end

P.rand = function() return ZombRand(1000000) / 1000000 end
function P.roll(c)
    if c <= 0 then return false end
    if c >= 1 then return true end
    return P.rand() < c
end

-- ------------------------------------------------------------- Peridot
-- the game's own option (what calculateHitInfoList reads)
local function mhOption()
    local so = getSandboxOptions and getSandboxOptions()
    local opt = so and call(so, "getOptionByName", "MultiHitZombies")
    return opt and (call(opt, "asConfigOption") or opt) or nil
end
local function setBool(co, v)
    if pcall(function() co:setValue(v) end) and call(co, "getValue") == v then return true end
    return pcall(function() co:parse(v and "true" or "false") end) and call(co, "getValue") == v
end
function P.multiHitOn()
    local co = mhOption()
    local v = co and call(co, "getValue")
    if v ~= nil then return v == true end
    local sv = SandboxVars
    return sv ~= nil and sv.MultiHitZombies == true
end
P.undo = nil   -- { co, weapon, base } to put back on the next tick

function P.restore()
    local u = P.undo
    if not u then return end
    P.undo = nil
    if u.co and not setBool(u.co, false) then logOnce("mhundo", "Peridot: could NOT turn Multi Hit Zombies back off on this machine") end
    if u.weapon and u.weapon.setMaxHitCount then pcall(function() u.weapon:setMaxHitCount(u.base) end) end
end

-- attacker's machine, right before the game picks the swing's targets
function P.onSwing(character, weapon)
    if not weapon or not weapon.setMaxHitCount or not weapon.getMaxHitCount then return end
    if not G.canUse(weapon) and not P.legendary(weapon) then return end
    local c = P.multiHitChance(weapon)
    local base = G.baseOf(weapon, "MaxHitCount", true)
    base = tonumber(base) or nil
    if not base then return end
    base = math.max(1, math.floor(base + 0.5))
    P.restore()
    local want = base
    if c > 0 and P.roll(c) then
        if P.multiHitOn() then
            want = base + 1
        else
            -- sandbox off: the game counts 1 per melee swing -> 2, the option on
            -- for this swing only (put back next tick, P.restore)
            local co = mhOption()
            if co and setBool(co, true) then
                want = 2
                P.undo = { co = co, weapon = weapon, base = base }
                logOnce("mhoff", "Peridot: Multi Hit Zombies is off -- turned on on this machine for each lucky swing only (back off the next tick)")
            else
                logOnce("mhfail", "Peridot: Multi Hit Zombies is off and could NOT be turned on for the swing -- no multi-hit")
            end
        end
        logOnce("mh:" .. nameOf(character), "Peridot / Legendary: %s's swing may hit %d zombies (chance %.0f in 100) -- later swings not logged", nameOf(character), want, c * 100)
    end
    if weapon:getMaxHitCount() ~= want then weapon:setMaxHitCount(want) end
end

-- server: its copy of a Peridot weapon allows base + 1 hits (anti-cheat
-- rate check); a weapon without one goes back to its base
function P.serverMaxHit(weapon)
    if not mpServer() or not weapon or not weapon.setMaxHitCount or not weapon.getMaxHitCount then return end
    if not G.canUse(weapon) and not P.legendary(weapon) then return end
    local base = tonumber(G.baseOf(weapon, "MaxHitCount", true))
    if not base then return end
    base = math.max(1, math.floor(base + 0.5))
    local want = P.multiHitChance(weapon) > 0 and base + 1 or base
    if weapon:getMaxHitCount() ~= want then
        weapon:setMaxHitCount(want)
        log("server copy of %s: %d target(s) allowed per swing (Peridot %s) -- the anti-cheat's attack-rate check", TWALogType and TWALogType(weapon) or "?", want,
            want > base and "set" or "gone")
    end
end

-- client: the server's copy of my Peridot weapon must know its extra target
-- before I swing it
function P.tellServer(player, item)
    if not mpClient() or not player or not item or not sendClientCommand then return end
    if P.multiHitChance(item) <= 0 then return end
    local id = call(item, "getID")
    if not id then return end
    pcall(sendClientCommand, player, P.NET, "mh", { id = id })
end

-- ------------------------------------------------------------- Opal / Alexandrite
-- what a decided proc does to one copy of the zombie
function P.apply(zed, extra, fire, who)
    if not zed or call(zed, "isDead") then return false end
    local did = false
    if extra and extra > 0 then
        if who then pcall(function() zed:setAttackedBy(who) end) end
        if pcall(function() zed:applyDamage(extra) end) then did = true end
    end
    if fire and not call(zed, "isOnFire") then
        if pcall(function() zed:SetOnFire() end) then did = true end
    end
    return did
end

-- server / single player: a player's hit, before its damage
function P.onHit(zed, attacker, bodyPart, weapon)
    if mpClient() then return end
    if not zed or not attacker or not weapon then return end
    local okP, isP = pcall(function() return instanceof(attacker, "IsoPlayer") end)
    if not okP or not isP then return end
    if mpServer() then pcall(P.serverMaxHit, weapon) end
    -- 1.8.9: the condition a relog puts back stays current (GemSocket.snapshot)
    -- (1.8.23: ensure first -- never keep the cut values of a new copy)
    if TWAWeaponState then pcall(TWAWeaponState.ensure, weapon) end
    if G.snapshot then pcall(G.snapshot, weapon) end
    local fireC, dblC = P.chance(weapon, "Ignite"), P.chance(weapon, "DoubleHit")
    if fireC <= 0 and dblC <= 0 then return end
    local fire, dbl = P.roll(fireC), P.roll(dblC)
    if not fire and not dbl then return end
    local before = finite(call(zed, "getHealth"))
    if not before then return end
    P.pending[#P.pending + 1] = { zed = zed, who = attacker, before = before, fire = fire, dbl = dbl, ticks = 0 }
end

local function sendNear(zed, args)
    if not mpServer() or not sendServerCommand then return 0 end
    local list = getOnlinePlayers and getOnlinePlayers()
    if not list then return 0 end
    local zx, zy = finite(call(zed, "getX")) or 0, finite(call(zed, "getY")) or 0
    local n = 0
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        local px, py = finite(call(p, "getX")), finite(call(p, "getY"))
        if px and (px - zx) ^ 2 + (py - zy) ^ 2 <= P.SEND_RADIUS * P.SEND_RADIUS then
            pcall(sendServerCommand, p, P.NET, P.CMD, args)
            n = n + 1
        end
    end
    return n
end

function P.tick()
    if P.undo then P.restore() end
    if #P.pending == 0 then return end
    local list = P.pending
    P.pending = {}
    for _, p in ipairs(list) do
        local ok, err = pcall(function()
            local after = finite(call(p.zed, "getHealth")) or 0
            local dead = call(p.zed, "isDead") == true or after <= 0
            if dead then return end
            local dealt = p.before - after
            if dealt <= 0 and p.dbl then
                p.ticks = p.ticks + 1
                if p.ticks < P.WAIT_TICKS then P.pending[#P.pending + 1] = p; return end
            end
            local extra = (p.dbl and dealt > 0) and math.min(dealt, P.MAX_EXTRA) or 0
            local fire = p.fire and not call(p.zed, "isOnFire")
            if extra <= 0 and not fire then return end
            P.apply(p.zed, extra, fire, p.who)
            local sent = sendNear(p.zed, { id = call(p.zed, "getOnlineID"), x = call(p.zed, "getX"), y = call(p.zed, "getY"),
                d = extra, fire = fire, by = call(p.who, "getOnlineID") })
            if extra > 0 then
                logOnce("dbl:" .. nameOf(p.who), "Alexandrite: %s struck twice (%.3f again)%s -- later ones not logged", nameOf(p.who), extra,
                    mpServer() and (", sent to " .. sent .. " player(s)") or "")
            end
            if fire then
                logOnce("fire:" .. nameOf(p.who), "Opal: %s set a zombie on fire (fire spreads to the ground: %s)%s -- later ones not logged", nameOf(p.who),
                    (SandboxVars and SandboxVars.FireSpread) and "yes, FireSpread on" or "no, FireSpread off", mpServer() and (", sent to " .. sent .. " player(s)") or "")
            end
        end)
        if not ok then logOnce("tickfail", "gem chance tick FAILED: %s", tostring(err)) end
    end
end

-- MP client: the server's decision, done to this machine's copy of the zombie
local function findZombie(id, x, y)
    local cell = getCell and getCell()
    local list = cell and call(cell, "getZombieList")
    if not list or not id then return nil end
    for i = 0, list:size() - 1 do
        local z = list:get(i)
        if z and call(z, "getOnlineID") == id then return z end
    end
    return nil
end

function P.onServerCommand(module, command, args)
    if module ~= P.NET or command ~= P.CMD or type(args) ~= "table" then return end
    local id = finite(args.id)
    local zed = findZombie(id, args.x, args.y)
    if not zed then logOnce("nozed", "gem chance from the server: zombie %s not on this client (out of view) -- skipped", tostring(id)); return end
    local d = finite(args.d) or 0
    if d < 0 or d > P.MAX_EXTRA then d = 0 end
    local who = args.by and getPlayerByOnlineID and getPlayerByOnlineID(args.by) or nil
    P.apply(zed, d, args.fire == true, who)
end

-- server: a client says its Peridot weapon is in hand (the server checks its own copy)
P.mhAsked = {}
function P.onClientCommand(module, command, player, args)
    if module ~= P.NET or command ~= "mh" or not player or type(args) ~= "table" then return end
    local key = nameOf(player)
    local now = getTimestampMs and getTimestampMs() or 0
    if P.mhAsked[key] and now - P.mhAsked[key] < 500 then return end
    P.mhAsked[key] = now
    local id = finite(args.id)
    local item = id and TWAWeaponDebug and TWAWeaponDebug.findById and TWAWeaponDebug.findById(player, id)
    if not item then
        local inv = call(player, "getInventory")
        item = inv and id and call(inv, "getItemWithIDRecursiv", id) or (inv and id and call(inv, "getItemWithID", id)) or nil
    end
    if item then P.serverMaxHit(item) else logOnce("mhnoitem:" .. key, "Peridot: %s's weapon id %s not found on the server", key, tostring(id)) end
end

if Events and not P.registered then
    P.registered = true
    if Events.OnClientCommand then Events.OnClientCommand.Add(P.onClientCommand) end
    if Events.OnEquipPrimary then Events.OnEquipPrimary.Add(function(character, item) P.tellServer(character, item) end) end
    if Events.OnGameStart and getPlayer then
        Events.OnGameStart.Add(function()
            local p = getPlayer()
            if p then P.tellServer(p, p:getPrimaryHandItem()) end
        end)
    end
    if Events.OnHitZombie then Events.OnHitZombie.Add(P.onHit) else logOnce("noevent", "OnHitZombie missing -- Opal / Alexandrite chances cannot work") end
    if Events.OnTick then Events.OnTick.Add(P.tick) end
    if Events.OnServerCommand then Events.OnServerCommand.Add(P.onServerCommand) end
end

return P
