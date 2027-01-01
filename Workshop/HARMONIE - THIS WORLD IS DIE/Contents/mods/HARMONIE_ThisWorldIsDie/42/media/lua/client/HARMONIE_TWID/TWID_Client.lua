--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.9: this player's side (client)
--
-- C.st is the last state of the server. Times come as "left" in ms and are
-- counted from the moment they arrived (the clocks of two computers differ).
-- The teleport itself is done here: the server only says where to, and sees
-- by our position that we came.
--============================================================================

require "HARMONIE_TWID/TWID_Core"
require "HARMONIE_TWID/TWID_Server"
local K = HARMONIE_TWID
local call = K.call
K.Client = K.Client or {}
local C = K.Client
local function LOG(fmt, ...) K.log("Client", fmt, ...) end
C.gen = C.gen or 0
C.presets = C.presets or {}
C.others = C.others or {}       -- other players who are protected now
C.H = C.H or {}

function C.me() return getSpecificPlayer and getSpecificPlayer(0) or nil end
function C.send(command, args)
    local p = C.me()
    if p then K.toServer(p, command, args or {}) end
end
function C.admin()
    if not C.adminAt or K.nowMs() - C.adminAt > 3000 then C.adminAt, C.adminIs = K.nowMs(), K.isAdmin(C.me()) end
    return C.adminIs
end
function C.left(ms) return ms and math.max(0, ms - (K.nowMs() - (C.stAt or K.nowMs()))) or 0 end
function C.area(id)
    for _, a in ipairs(C.st and C.st.areas or {}) do if a.id == id then return a end end
    return nil
end
function C.colonies() return C.st and C.st.colonies or {} end
-- outside of every colony, where it matters (there is one, and I am no admin)
function C.outside()
    local p = C.me()
    return p ~= nil and #C.colonies() > 0 and not C.admin() and not K.colonyAt(C.colonies(), p:getX(), p:getY())
end
function C.away() return C.st and C.st.me ~= nil end

-- ------------------------------------------------------------------ small settings of this computer (place of the icon)
C.PREFS_FILE = "HARMONIE_TWID_ui.txt"
function C.loadPrefs()
    if C.prefs then return C.prefs end
    C.prefs = {}
    if getFileReader then
        local ok, r = pcall(getFileReader, C.PREFS_FILE, false)
        if ok and r then
            for _ = 1, 20 do
                local line = r:readLine()
                if not line then break end
                local k, v = tostring(line):match("^(%w+)=(.*)$")
                if k then C.prefs[k] = v end
            end
            pcall(function() r:close() end)
        end
    end
    return C.prefs
end
function C.setPref(k, v)
    C.loadPrefs()[k] = v ~= nil and tostring(v) or nil
    if not getFileWriter then return end
    local ok, w = pcall(getFileWriter, C.PREFS_FILE, true, false)
    if not ok or not w then return end
    for _, key in ipairs({ "fx", "fy", "vtravel", "vrad", "vfx", "vscreen", "hx", "hy", "hmin", "hbg", "fav" }) do if C.prefs[key] then w:write(key .. "=" .. C.prefs[key] .. "\n") end end
    pcall(function() w:close() end)
end

-- the message line of the window, over the head when it is closed
function C.tell(text, bad)
    C.message = { text = tostring(text), bad = bad == true, at = K.nowMs() }
    if K.Window and K.Window.instance then return end
    local p = C.me()
    if p and HaloTextHelper then
        if bad and HaloTextHelper.addBadText then pcall(HaloTextHelper.addBadText, p, tostring(text))
        elseif HaloTextHelper.addGoodText then pcall(HaloTextHelper.addGoodText, p, tostring(text)) end
    end
end

-- ------------------------------------------------------------------ single player: a paused game does not load
-- In a pause the game's clock (OnTick) stands still, and with it the jump,
-- the ground and our own steps; only the screen is still drawn. Found
-- 2026-12-25: "loading" for 13 minutes. So the loading screen (it is drawn
-- in a pause too) lets the game run again. In multiplayer there is no pause.
function C.unpause()
    if (isClient and isClient()) or K.nowMs() - (C.pauseAt or 0) < 500 then return false end
    C.pauseAt = K.nowMs()
    local paused = isGamePaused and isGamePaused() == true
    local speed = getGameSpeed and tonumber(getGameSpeed())
    if not paused and speed ~= 0 then return false end
    -- the game's own menu is open: leave it alone
    local menu = MainScreen and MainScreen.instance
    if menu and call(menu, "isReallyVisible") == true then return false end
    local sc = UIManager and UIManager.getSpeedControls and UIManager.getSpeedControls()
    if setGameSpeed then pcall(setGameSpeed, 1) elseif sc then call(sc, "SetCurrentGameSpeed", 1) end
    if isGamePaused and isGamePaused() == true and sc then call(sc, "SetCurrentGameSpeed", 1) end
    LOG("the game was paused behind the loading screen: running again (paused now: %s)", tostring(isGamePaused and isGamePaused()))
    return true
end

-- ------------------------------------------------------------------ hold still while the loading screen is up
function C.lock(on)
    local p = C.me()
    if not p then return end
    call(p, "setIgnoreMovement", on)
    call(p, "setBlockMovement", on)
    if on and ISTimedActionQueue and ISTimedActionQueue.clear then pcall(ISTimedActionQueue.clear, p) end
    C.locked = on
end
function C.near(p, l) return K.dist(p:getX(), p:getY(), l.x + 0.5, l.y + 0.5) < 1 and math.abs(p:getZ() - l.z) < 0.9 end
function C.move(l)
    local p = C.me()
    if not p or C.near(p, l) then return end
    -- the game has to know that there is something below or above
    local map = l.z ~= 0 and getCell and call(getCell(), "getChunkMap", 0)
    if map then call(map, "calculateZExtentsForChunkMap") end
    local car = call(p, "getVehicle")
    if car then
        call(car, "exit", p)
        if triggerEvent then pcall(triggerEvent, "OnExitVehicle", p) end
    end
    l.moves = (l.moves or 0) + 1
    local how
    if isClient and isClient() and SendCommandToServer and K.isAdmin(p) then
        how = "/teleportto"
        SendCommandToServer(string.format("/teleportto %d,%d,%d", l.x, l.y, l.z))
    elseif p.teleportTo then
        how = "teleportTo"
        local ok, err = pcall(p.teleportTo, p, l.x + 0.5, l.y + 0.5, l.z)
        if not ok then K.logOnce("teleport", "Client", "teleportTo failed: %s", tostring(err)) end
    else
        how = "setX"
        for _, m in ipairs({ "setX", "setLastX", "setLx" }) do call(p, m, l.x + 0.5) end
        for _, m in ipairs({ "setY", "setLastY", "setLy" }) do call(p, m, l.y + 0.5) end
        for _, m in ipairs({ "setZ", "setLastZ", "setLz" }) do call(p, m, l.z) end
    end
    LOG("moving to %d,%d,%d with %s (try %d)", l.x, l.y, l.z, how, l.moves)
end
function C.freeNow(why)
    C.lock(false)
    C.load, C.guardUntil = nil, nil
    if K.Loading and K.Loading.close then K.Loading.close() end
    LOG("free to move (%s)", tostring(why))
end

-- ------------------------------------------------------------------ answers of the server
function C.H.state(a)
    C.st, C.stAt = a.st, K.nowMs()
    C.gen = C.gen + 1
end
function C.H.presets(a)
    C.presets = a.list or {}
    C.presetGen = (C.presetGen or 0) + 1
    if a.chosen and K.AdminPage then K.AdminPage.chosen(a.chosen) end
end
function C.H.missions(a) if K.MissionPage then K.MissionPage.got(a) end end
function C.H.shop(a) if K.ShopPage then K.ShopPage.got(a) end end
function C.H.balance(a) if K.BalancePage then K.BalancePage.got(a) end end
-- standing at a way out: C.homeUntil = when the way home begins
function C.H.homing(a) C.homeUntil, C.homeMs = a.ms and K.nowMs() + a.ms or nil, a.ms end
function C.H.go(a)
    C.homeUntil = nil
    local l = C.load
    local now = K.nowMs()
    if not l or l.dir ~= a.dir then
        l = { dir = a.dir, at = now }
        C.load = l
        C.guardUntil = nil
        if K.closeWindow then K.closeWindow() end
        if K.Loading and K.Loading.open then K.Loading.open() end
        LOG("loading screen: %s, %s (%s)", tostring(a.dir), tostring(a.name), tostring(a.why))
    end
    l.name, l.why, l.heard = a.name, a.why, now
    if l.n ~= a.n then
        l.n, l.x, l.y, l.z, l.ready, l.hereAt = a.n, a.x, a.y, a.z or 0, false, nil
        l.moveAt = now + (l.moves and 0 or 700)       -- first the picture, then the jump
    elseif not l.moveAt then l.moveAt = now end
    C.lock(true)
end
-- straight to a place without the loading screen: a hatch, an admin's teleport.
-- Below the ground there is nothing until the ground above it is loaded.
function C.H.jump(a)
    if C.load then return end
    C.jump = { x = a.x, y = a.y, z = a.z or 0, at = K.nowMs(), far = a.far }
    C.jumpTick()
end
function C.jumpTick()
    local j, p, now = C.jump, C.me(), K.nowMs()
    if not j or not p then return end
    if C.near(p, j) or C.load or now - j.at > 30000 then
        if now - j.at > 30000 then LOG("the way to %d,%d,%d did not work", j.x, j.y, j.z) end
        C.jump = nil
        return
    end
    if j.tryAt and now < j.tryAt then return end
    j.tryAt = now + 1000
    if j.z < 0 and not K.Zombies.square(j.x, j.y, j.z) then
        if K.dist(p:getX(), p:getY(), j.x, j.y) > 30 then C.move({ x = j.x, y = j.y, z = 0 }) end
        return
    end
    C.move(j)
end
-- the way back can be stopped too, when it does not work (the server checks it)
function C.canCancel()
    local l = C.load
    if not l then return false end
    return l.dir == "out" or not l.ready and K.nowMs() - l.at >= K.BACK_CANCEL_MS + 1000
end
-- away from the loading screen, back to where the trip began
function C.cancel()
    local l = C.load
    if not l or not C.canCancel() or K.nowMs() - (l.cancelAt or 0) < 1500 then return end
    l.cancelAt = K.nowMs()
    LOG("trip cancelled by the player")
    C.send("cancel")
end
function C.H.ready(a)
    local l = C.load
    if l and l.n == a.n then l.ready, l.readyAt, l.heard = true, K.nowMs(), K.nowMs() end
end
function C.H.entered(a)
    if K.FX then K.FX.add("open", 900) end
    C.freeNow("entered")
    if (a.ms or 0) > 0 then C.guardUntil, C.guardMs = K.nowMs() + a.ms, a.ms end
end
function C.H.freed(a)
    C.homeUntil = nil
    -- the end of the way home
    if C.load and C.load.dir == "back" and C.load.ready and not a.dead then
        if K.FX then K.FX.add("open", 900) end
        if K.Sound then K.Sound.play("Home", "travel") end
    end
    if C.load or C.locked or C.guardUntil then C.freeNow(a.dead and "dead" or "trip over") end
end
function C.H.shield(a)
    local p = C.me()
    if p and a.who == K.nameOf(p) then
        C.mine = a.on == true
        K.setShield(p, C.mine)
        if not C.mine then C.guardUntil = nil end
    else
        C.others[a.who] = a.on and true or nil
        local o = C.find(a.who)
        if o then K.setShield(o, a.on == true) end
    end
end
function C.H.rad(a)
    if a.off then C.rad = nil; return end
    if K.FX then K.FX.rad(C.rad, a) end
    C.rad = a
    a.at = K.nowMs()
    -- the filter in our own bag shows the same as on the server
    local p = C.me()
    if a.item and a.left and isClient and isClient() then
        local it = call(call(p, "getWornItems"), "getItemById", a.item)
        if it then call(it, "setUsedDelta", a.left) end
    end
end
-- no protective suit on? looked at once a second at most, only for the screen
function C.bare()
    local now = K.nowMs()
    if now - (C.bareAt or 0) >= 1000 then C.bareAt = now; C.isBare = not K.Rad.suit(C.me()) end
    return C.isBare
end
-- light air as it is everywhere at home: nothing to warn about
function C.homeAir()
    local z = C.rad and C.rad.zone
    return z == "colony" or z == "safehouse" or z == "none"
end
function C.H.drop() K.dropShield(C.me()) end
function C.H.msg(a)
    local text = K.T(a.key, a.a1, a.a2)
    C.tell(text, a.bad)
    if K.Sound then K.Sound.message(a.key) end
    if K.FX then K.FX.message(a.key, text) end
end
C.H.note = C.H.msg
-- names of ready made places come as keys: everybody reads them in their own language
local function names(t, deep)
    for k, v in pairs(t) do
        if type(v) == "string" then
            if v:sub(1, 14) == "IGUI_TWID_Tpl_" then t[k] = K.T(v) end
        elseif type(v) == "table" and deep < 8 then names(v, deep + 1) end
    end
end
function C.handle(command, args)
    local fn = C.H[command]
    if type(args) == "table" and isClient and isClient() then names(args, 0) end
    if fn then fn(type(args) == "table" and args or {}) end
end
function C.find(name)
    if not getOnlinePlayers then return nil end
    local ps = getOnlinePlayers()
    for i = 0, (ps and ps:size() or 0) - 1 do
        local o = ps:get(i)
        if o and K.nameOf(o) == name then return o end
    end
    return nil
end
function C.enter()
    local l = C.load
    if not l or not l.ready or K.nowMs() - (l.pressAt or 0) < 1000 then return end
    l.pressAt = K.nowMs()
    C.send("enter")
end

-- ------------------------------------------------------------------ protected, but the game refused ghost mode
-- The zombies this client moves and that are after this player lose their
-- target, again and again until the protection ends. Those of other clients
-- are done there (forced ghost on their copy of this player).
C.FORGET_MS = 200
function C.forget(p, now)
    if now - (C.forgetAt or 0) < C.FORGET_MS then return end
    C.forgetAt = now
    -- me, and the others who are protected now: whoever the game did not hide
    local hide, any = {}, false
    if C.mine and call(p, "isGhostMode") ~= true then hide[p], any = true, true end
    for name in pairs(C.others) do
        local o = C.find(name)
        if o and o ~= p and call(o, "isGhostMode") ~= true then hide[o], any = true, true end
    end
    if not any then return end
    K.logOnce("noghost", "Client", "the game refuses ghost mode for this player: zombies are made to forget instead")
    local list = getCell and call(getCell(), "getZombieList")
    for i = 0, (list and list:size() or 0) - 1 do
        local z = list:get(i)
        local at = z and call(z, "getTarget")
        if at and hide[at] and call(z, "isRemoteZombie") ~= true then
            call(z, "setTarget", nil)
            call(z, "setTargetSeenTime", 0)
        end
    end
end

-- ------------------------------------------------------------------ every moment
function C.onTick()
    local now = K.nowMs()
    if now - (C.tickAt or 0) < 100 then return end
    C.tickAt = now
    local p = C.me()
    if not p then return end
    if C.helloAt and now >= C.helloAt then
        C.helloAt = nil
        C.send("hello", { h = tonumber(call(p, "getHoursSurvived")) })
    end
    local l = C.load
    if l then
        if not C.locked then C.lock(true) end
        if l.moveAt and now >= l.moveAt then
            -- never into the ground before the rooms have arrived here
            if l.z < 0 and not K.Zombies.square(l.x, l.y, l.z) then l.moveAt = now + 500 else l.moveAt = nil; C.move(l) end
        end
        local sq = K.Zombies.square(l.x, l.y, l.z)
        if C.near(p, l) and sq then
            l.hereAt = l.hereAt or now
            -- a second for the picture of the world to be drawn
            if not l.ready and now - l.hereAt > 1200 and now - (l.saidAt or 0) > 2000 then
                l.saidAt = now
                C.send("loaded", { n = l.n })
            end
        else l.hereAt = nil end
        -- the server is silent for far longer than its own limits: never hold a player for ever
        if now - l.heard > (math.max(K.num("LoadTimeoutMinutes"), K.num("IdleTimeoutMinutes")) + 3) * 60000 then
            C.freeNow("no word from the server")
            C.tell(K.T("IGUI_TWID_Msg_silent"), true)
        end
    end
    local q = C.rad
    if q and q.v >= 1 then
        K.Rad.capEndurance(p, q.v, 0)
    end
    if C.jump then C.jumpTick() end
    C.forget(p, now)
    if now - (C.slowAt or 0) >= 1000 then
        C.slowAt = now
        if C.mine then K.setShield(p, true) end
        for name in pairs(C.others) do
            local o = C.find(name)
            if o then K.setShield(o, true) end
        end
    end
end
function C.onSwing(p)
    if p ~= C.me() or not C.guardUntil then return end
    C.guardUntil = nil
    LOG("attacked: protection ends")
    C.send("attacked")
end
if Events then
    if Events.OnTick then Events.OnTick.Add(function() C.onTick() end) end
    if Events.OnServerCommand then Events.OnServerCommand.Add(function(module, command, args) if module == K.NET then C.handle(command, args) end end) end
    if Events.OnCreatePlayer then
        Events.OnCreatePlayer.Add(function(i)
            if (tonumber(i) or 0) ~= 0 then return end
            C.load, C.guardUntil, C.mine, C.locked, C.others, C.rad, C.jump = nil, nil, false, nil, {}, nil, nil
            if K.Loading and K.Loading.close then K.Loading.close() end
            C.helloAt = K.nowMs() + 2500
        end)
    end
    -- the server may not hear of a death outside of an area
    if Events.OnPlayerDeath then Events.OnPlayerDeath.Add(function(p) if p == C.me() then C.send("died") end end) end
    if Events.OnWeaponSwing then Events.OnWeaponSwing.Add(function(p) C.onSwing(p) end) end
end

return C
