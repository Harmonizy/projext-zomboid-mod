--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: hits, zombies that forget, faster hands (shared)
--
--   FX.onHit(ability, fn(p, e, z, w, c, mem))   a hit of its owner on a zombie,
--        before the damage. fn adds to c: add (0.2 = 20 percent more damage),
--        stagger / down (percent chance), kill = true. c.seen = this zombie was
--        already after the player. The sum of add stops at the sandbox limit
--        (CapDamage); what an ultimate adds is counted on its own (K.capped).
--   FX.onShove(ability, fn(p, e, mem, z) -> percent chance that it falls)
--   FX.onKill(ability, fn(p, e, z, w, mem))
--   FX.hand("reload" | "rack" | "equip", ability, fn(p, item) -> speed)   1.15 = 15 percent faster
--        ("rack" = the slide only: that is how a jammed gun is cleared)
--
-- The world side decides (single player, MP the server) and tells every
-- player near, whose game does the same to its copy of that zombie -- the
-- way our gem effects and pets do it. A client never decides a hit.
-- More damage = the damage the hit really did, a share of it again on the
-- next tick; the weapon itself is never changed (nothing to be saved, and
-- nothing for the game's hit check to refuse).
--============================================================================

require "HARMONIE_RNR/RNR_Body"
pcall(require, "TimedActions/ISReloadWeaponAction")
pcall(require, "TimedActions/ISEquipWeaponAction")
local K = HARMONIE_RNR
local S, FX, call = K.Server, K.FX, K.call
local function LOG(fmt, ...) K.log("Fight", fmt, ...) end
FX.HITS, FX.SHOVES, FX.KILLS, FX.HANDS = FX.HITS or {}, FX.SHOVES or {}, FX.KILLS or {}, FX.HANDS or { reload = {}, rack = {}, equip = {} }
FX.pending = FX.pending or {}
FX.GUEST_HITS = FX.GUEST_HITS or {}
FX.WAIT_TICKS, FX.MAX_EXTRA = 5, 20

local function put(list, abId, fn)
    for _, x in ipairs(list) do if x.ab == abId then x.fn = fn; return end end
    list[#list + 1] = { ab = abId, fn = fn }
end
function FX.onHit(abId, fn) put(FX.HITS, abId, fn) end
function FX.onShove(abId, fn) put(FX.SHOVES, abId, fn) end
function FX.onKill(abId, fn) put(FX.KILLS, abId, fn) end
function FX.hand(what, abId, fn) put(FX.HANDS[what], abId, fn) end

-- ------------------------------------------------------------------ one zombie: the deciding side and every player's copy
-- q = { d = extra damage, kill, down, back, forget }
function FX.zedDo(z, q, by)
    if not z or call(z, "isDead") then return false end
    if (q.d or q.kill) and by then call(z, "setAttackedBy", by) end
    if q.d and q.d > 0 then
        call(z, "applyDamage", math.min(FX.MAX_EXTRA, q.d))
        if (tonumber(call(z, "getHealth")) or 1) <= 0 then q.kill = true end
    end
    if q.kill then
        local ok = pcall(function() z:Kill(by) end)
        if not ok then call(z, "setHealth", 0) end
        return true
    end
    if q.forget and z.setTarget then call(z, "setTarget", nil) end
    if q.down then FX.shove(z, true) elseif q.back then FX.shove(z, false) end
    return true
end
function FX.zeds(p, list)
    local send = {}
    for _, q in ipairs(list) do
        if FX.zedDo(q.z, q, p) then send[#send + 1] = { id = tonumber(call(q.z, "getOnlineID")), d = q.d, kill = q.kill, down = q.down, back = q.back, forget = q.forget } end
    end
    if not (isServer and isServer()) or #send == 0 then return #send end
    local px, py = FX.pos(p)
    for _, o in ipairs(S.players()) do
        local x, y = FX.pos(o)
        if math.abs(x - px) <= FX.NEAR and math.abs(y - py) <= FX.NEAR then K.toClient(o, "zed", { list = send, by = tonumber(call(p, "getOnlineID")) }) end
    end
    return #send
end

-- ------------------------------------------------------------------ who is after whom
function FX.hunts(z, p) return call(z, "getTarget") == p end
-- zombies that are after p but do not see p any more lose interest -> how many
function FX.forget(p, range, most)
    local out = {}
    for _, q in ipairs(FX.zombies(p, range)) do
        if #out < (most or 40) and FX.hunts(q.z, p) and not call(q.z, "isTargetVisible") then out[#out + 1] = { z = q.z, forget = true } end
    end
    return FX.zeds(p, out)
end
-- is p at the back of this zombie? (1 = right in front of its face, -1 = right behind)
function FX.faces(z, p)
    local zx, zy = FX.pos(z)
    local x, y = FX.pos(p)
    local dx, dy = x - zx, y - zy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 0.01 then return 0 end
    return (dx * (tonumber(call(z, "getForwardDirectionX")) or 0) + dy * (tonumber(call(z, "getForwardDirectionY")) or 0)) / d
end

-- ------------------------------------------------------------------ a hit
function FX.hitZombie(z, p, w)
    if #FX.HITS == 0 or not K.isPlayer(p) or not w or call(z, "isDead") then return end
    local e = S.entry(p)
    if not e or e.dead then return end
    local mem = FX.memOf(p)
    local c = { add = 0, stagger = 0, down = 0, seen = FX.hunts(z, p), shove = call(p, "isDoShove") == true }
    mem.lastW = w
    local ult, by = 0, {}
    for _, q in ipairs(FX.HITS) do
        if K.has(p, q.ab) then
            local was = c.add
            local s0, d0, k0, l0 = c.stagger, c.down, c.kill, c.line
            local ok, err = pcall(q.fn, p, e, z, w, c, mem)
            if not ok then K.logOnce("hit:" .. q.ab, "Fight", "%s FAILED: %s", q.ab, tostring(err)) end
            if not c.shove and (c.add ~= was or c.stagger ~= s0 or c.down ~= d0 or c.kill ~= k0 or c.line ~= l0) then
                K.tally(q.ab, "hit")
                if c.add > was then by[q.ab] = c.add - was end
            end
            if K.isBig(K.ABILITY[q.ab]) then ult, c.add = ult + c.add - was, was end
        end
    end
    -- what somebody did to the weapon itself counts for whoever swings it (RNR_Make)
    for _, fn in ipairs(FX.GUEST_HITS) do
        local ok, err = pcall(fn, p, z, w, c, mem)
        if not ok then K.logOnce("guesthit", "Fight", "a worked-on weapon FAILED: %s", tostring(err)) end
    end
    c.add = K.capped("Damage", c.add, ult + (c.ult or 0)) + (c.luck or 0)
    if c.shove then c.add, c.kill, c.line = 0, nil, nil end
    local down = c.down > 0 and FX.rand(100) < c.down
    local back = not down and c.stagger > 0 and FX.rand(100) < c.stagger
    if c.add > 0 or c.kill or down or back or c.line then
        FX.pending[#FX.pending + 1] = { z = z, p = p, before = tonumber(call(z, "getHealth")) or 0, add = c.add, kill = c.kill, down = down, back = back, line = c.line, ticks = 0, tell = c.tell, a1 = c.a1, by = by }
    end
end
-- the same hit goes on through the ones behind (c.line = list of zombies)
function FX.through(q, d)
    if not q.line or d <= 0 then return end
    local out = {}
    for _, z in ipairs(q.line) do if not call(z, "isDead") then out[#out + 1] = { z = z, d = math.min(FX.MAX_EXTRA, d), back = true } end end
    if #out > 0 then FX.zeds(q.p, out) end
end
function FX.fightTick()
    if #FX.pending == 0 then return end
    local list = FX.pending
    FX.pending = {}
    for _, q in ipairs(list) do
        if call(q.z, "isDead") then FX.through(q, q.before)
        else
            local need = q.add > 0 or q.line ~= nil
            local d = need and q.before - (tonumber(call(q.z, "getHealth")) or 0) or 0
            if need and d <= 0 and not q.kill and q.ticks < FX.WAIT_TICKS then
                q.ticks = q.ticks + 1
                FX.pending[#FX.pending + 1] = q
            else
                local extra = d > 0 and q.add > 0 and math.min(FX.MAX_EXTRA, d * q.add) or nil
                if extra or q.kill or q.down or q.back then FX.zeds(q.p, { { z = q.z, d = extra, kill = q.kill, down = q.down or nil, back = q.back or nil } }) end
                -- the added damage belongs to the abilities by their shares
                if extra and q.by then
                    local all = 0
                    for _, n in pairs(q.by) do all = all + n end
                    for abId, n in pairs(q.by) do K.tally(abId, "dmg", extra * n / math.max(all, q.add)) end
                end
                FX.through(q, d + (extra or 0))
                if q.tell and (extra or q.kill) then FX.tell(q.p, q.tell, q.a1) end
            end
        end
    end
end
-- fires for every hit of everyone near: the cheap questions first
function FX.shoved(p, z)
    if #FX.SHOVES == 0 or not K.authority() or not K.isPlayer(p) or not instanceof(z, "IsoZombie") then return end
    if not (call(p, "isDoShove") or call(p, "isShoving")) then return end
    local e = S.entry(p)
    if not e then return end
    local ch, mem = 0, FX.memOf(p)
    mem.shoveAt = K.nowMs()
    for _, q in ipairs(FX.SHOVES) do
        if K.has(p, q.ab) then
            local ok, n = pcall(q.fn, p, e, mem, z)
            if ok and tonumber(n) and n > 0 then ch = ch + n; K.tally(q.ab, "hit") end
        end
    end
    if ch > 0 and FX.rand(100) < ch then FX.zeds(p, { { z = z, down = true } }) end
end
function FX.killed(z)
    local p = call(z, "getAttackedBy")
    if not p or not K.isPlayer(p) then return end
    local e = S.entry(p)
    if not e then return end
    for abId in pairs(FX.on[S.key(p)] or {}) do K.tally(abId, "kill") end
    local mem = FX.memOf(p)
    for _, q in ipairs(FX.KILLS) do
        if K.has(p, q.ab) then
            local ok, err = pcall(q.fn, p, e, z, mem.lastW, mem)
            if not ok then K.logOnce("kill:" .. q.ab, "Fight", "%s FAILED: %s", q.ab, tostring(err)) end
        end
    end
end

-- ------------------------------------------------------------------ faster hands: reloading and taking a weapon in hand
function FX.speed(what, p, item)
    local f, ult = 1, 1
    for _, q in ipairs(FX.HANDS[what]) do
        if K.has(p, q.ab) then
            local ok, n = pcall(q.fn, p, item)
            if ok and tonumber(n) and n > 0 then
                if K.isBig(K.ABILITY[q.ab]) then ult = ult * n else f = f * n end
            end
        end
    end
    -- the limit is the time saved: 40 percent less time = 1.67 times as fast
    local most = 1 / (1 - math.min(0.9, K.cap("WorkTime")))
    if K.on("UltimateAboveCaps") then return math.min(what == "rack" and 4 or 3, math.min(most, f) * ult) end
    return math.min(3, most, f * ult)
end
function FX.wrapHands(why)
    local R = ISReloadWeaponAction
    if not FX.reloadWrapped and type(R) == "table" and type(R.setReloadSpeed) == "function" then
        FX.reloadWrapped = true
        local orig = R.setReloadSpeed
        R.setReloadSpeed = function(character, rack, ...)
            orig(character, rack, ...)
            local f = FX.speed("reload", character)
            local gun = rack and FX.gun(character)
            if gun and call(gun, "isJammed") == true then f = math.max(f, FX.speed("rack", character, gun)) end
            if f ~= 1 then
                local v = tonumber(call(character, "getVariableFloat", "ReloadSpeed", 1.0))
                if v and v > 0 then call(character, "setVariable", "ReloadSpeed", v * f) end
            end
        end
        LOG("reloading is watched (%s)", why)
    end
    -- NEVER wrap `new` of an action here: in multiplayer the game reads the NAMES
    -- of the parameters of `new` and sends only those to the server. A wrapper with
    -- "..." lost primary / twoHands: nobody but the host could take a thing in
    -- hand (1.3.0 - 1.18.0). getDuration is asked on both sides, as in RNR_Work.
    local E = ISEquipWeaponAction
    if not FX.equipWrapped and type(E) == "table" and type(E.getDuration) == "function" then
        FX.equipWrapped = true
        local time, begin = E.getDuration, E.start
        E.getDuration = function(self, ...)
            local t = time(self, ...)
            if not tonumber(t) or t <= 1 or not self.item or not self.character then return t end
            local f = FX.speed("equip", self.character, self.item)
            return f ~= 1 and math.max(1, math.floor(t / f + 0.5)) or t
        end
        if type(begin) == "function" then
            E.start = function(self, ...)
                if tonumber(self.animSpeed) and not self.RNR_fast and self.item then
                    self.RNR_fast = true
                    self.animSpeed = self.animSpeed * FX.speed("equip", self.character, self.item)
                end
                return begin(self, ...)
            end
        end
        LOG("taking a weapon in hand is watched (%s)", why)
    end
end
FX.wrapHands("loading")
if Events then
    if Events.OnHitZombie then Events.OnHitZombie.Add(function(z, p, part, w) if K.authority() then FX.hitZombie(z, p, w) end end) end
    if Events.OnWeaponHitCharacter then Events.OnWeaponHitCharacter.Add(function(p, z) FX.shoved(p, z) end) end
    if Events.OnZombieDead then Events.OnZombieDead.Add(function(z) if K.authority() then FX.killed(z) end end) end
    if Events.OnTick then Events.OnTick.Add(function() if K.authority() then FX.fightTick() end end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() FX.wrapHands("game start") end) end
    if Events.OnServerStarted then Events.OnServerStarted.Add(function() FX.wrapHands("server started") end) end
end

return FX
