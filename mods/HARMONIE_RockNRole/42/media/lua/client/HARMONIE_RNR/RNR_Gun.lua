--============================================================================
-- HARMONIE - ROCK N ROLE 1.3.0: this player's own gun (client)
--
-- The game keeps three numbers on the shooter and lowers them frame by frame:
-- the time until the aim is full, the time until the gun is back on target,
-- and how much moving has spoiled the aim. The abilities let the first two
-- fall faster and the third rise slower. FX.GUN (in the job files) says by
-- how much. Nothing on the gun is changed.
--
-- The server counts shots: single shots under 150 ms apart are "attack rate
-- is too high" (AntiCheatHitWeapon) and can throw a player out. So we never
-- make a gun ready sooner than G.SHOT_MS after the last shot; a gun that is
-- faster by itself stays as the game has it.
--============================================================================

require "HARMONIE_RNR/RNR_Slots"
local K = HARMONIE_RNR
local C, FX = K.Client, K.FX
local call = K.call
K.Gun = K.Gun or {}
local G = K.Gun
local function LOG(fmt, ...) K.log("Gun", fmt, ...) end

-- what is on right now, looked up four times a second
function G.look(p)
    if not FX.gun(p) then return nil end
    local o, any = { aim = 1, recoil = 1, move = 1 }, false
    for abId, q in pairs(FX.GUN or {}) do
        if K.has(p, abId) and (not q.run or K.runs(p, abId)) then
            for k in pairs(o) do if q[k] then o[k] = o[k] * (1 - q[k]); any = true end end
        end
    end
    return any and o or nil
end
G.SHOT_MS = 300
-- a number that falls: "left" of the time = it falls 1 / left times as fast,
-- but never below "line" unless the game itself is there already
local function quicker(p, get, set, last, left, line)
    local v = tonumber(call(p, get))
    if not v then return nil end
    if last and v < last and v > 0 and left < 1 then
        v = math.max(0, math.min(v, line or 0), v - (last - v) * (1 / math.max(0.1, left) - 1))
        call(p, set, v)
    end
    return v
end
function G.tick()
    local p = C.me()
    if not p or not C.st then return end
    local now = K.nowMs()
    if now >= (G.at or 0) then
        G.at = now + 250
        G.now = G.look(p)
        if G.now then K.logOnce("gun", "Gun", "gun abilities at work (logged once)") end
    end
    local o = G.now
    if not o then G.a, G.r, G.m = nil, nil, nil; return end
    if o.aim < 1 then G.a = quicker(p, "getAimingDelay", "setAimingDelay", G.a, o.aim) end
    if o.recoil < 1 then
        local v = tonumber(call(p, "getRecoilDelay"))
        if v and v > (G.r or 0) then G.shotAt, G.shotV = now, v end      -- a shot
        local line = (G.shotV or 0) * (1 - (now - (G.shotAt or 0)) / G.SHOT_MS)
        G.r = quicker(p, "getRecoilDelay", "setRecoilDelay", G.r, o.recoil, line)
    end
    if o.move < 1 then
        local v = tonumber(call(p, "getBeenMovingFor"))
        if v and G.m and v > G.m then
            v = G.m + (v - G.m) * o.move
            call(p, "setBeenMovingFor", v)
        end
        G.m = v
    end
end

-- ------------------------------------------------------------------ Tactical Reload: the game's own actions with the fullest magazine
C.H.tactical = function()
    local p = C.me()
    local gun = p and FX.gun(p)
    local mag = gun and call(gun, "getBestMagazine", p)
    if not mag or not ISInsertMagazine or not ISEjectMagazine then return end
    -- the server just said it runs; the first action asks before the next message comes
    local SL, ab = K.Slots, "assault.tactical_reload"
    SL.on[ab] = math.max(SL.on[ab] or 0, K.nowMs() + (FX.DEF[ab].dur or 0) * 1000)
    if ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.transferIfNeeded then ISInventoryPaneContextMenu.transferIfNeeded(p, mag) end
    if call(gun, "isContainsClip") then ISTimedActionQueue.add(ISEjectMagazine:new(p, gun)) end
    ISTimedActionQueue.add(ISInsertMagazine:new(p, gun, mag))
    LOG("tactical reload: a magazine with %d round(s)", tonumber(call(mag, "getCurrentAmmoCount")) or 0)
end

if Events and Events.OnTick then Events.OnTick.Add(function() G.tick() end) end

return G
