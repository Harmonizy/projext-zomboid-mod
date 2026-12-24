--============================================================================
-- HARMONIE_TheWayToAttack 1.8.23 -- a weapon's condition, head and sharpness
--
-- Owner 2026-12-24: "the condition differs between held and put down; gems
-- raise the capacity but not the amount (sharpness, head and handle low when
-- made); after this update every weapon is full again, once".
--
-- What the game does (read from B42.20.2's InventoryItem / HandWeapon /
-- SyncItemFieldsPacket / AttributeContainer):
--   * ConditionMax is NEVER saved nor sent. A weapon that is dropped, put in a
--     box, picked up or loaded is a new object at its SCRIPT's max, and its
--     condition is cut to that max (a full weapon does not even write it).
--   * The highest possible sharpness is condition / max condition (head / max
--     head on a weapon with a head), and getSharpness() -- every tooltip,
--     every crit chance -- CUTS the sharpness to it for good. So a max that
--     goes up without the condition ruins the edge at the next look.
--   * There is no setHeadConditionMax. The head's max is the item attribute
--     HeadConditionMax (saved and sent), or the ConditionMax without one.
--   * In MP the server wears the weapon down; but a client that takes a
--     weapon off the hotbar sends ITS condition (and ModData) to the server.
--
-- So: the max and the amount always move together (settle), a new object gets
-- its values back before anyone looks at it (ensure), the authority keeps the
-- last true values in ModData (md.TWA_GemCond = { c, cm, h, hm, s }), and only
-- the authority (single player, the MP server) writes them.
--============================================================================

TWAWeaponState = TWAWeaponState or {}
local WS = TWAWeaponState
local MODULE = "HARMONIE_TWA"

WS.MARK = "TWA_Full1823"   -- ModData: this weapon already had its one free restore
WS.HAND_MS = 1000          -- the weapon in hand is looked at this often (authority)
WS.CLAMP_JUMP = 3          -- a drop of this much, exactly onto the script's max = a cut, not wear
WS.PACKET = 40             -- weapons per network message
WS.KEEP = 400              -- objects remembered at most (applied / sharp / done)

local OUR_PREFIX = "HARMONIE_TheWayToAttack."

local function mpClient() return isClient ~= nil and isClient() == true end
local function mpServer() return isServer ~= nil and isServer() == true end
local function log(fmt, ...) if TWALog then TWALog("State", fmt, ...) end end
local function logOnce(key, fmt, ...) if TWALogOnce then TWALogOnce("state:" .. key, "State", fmt, ...) end end
local function round(x) return math.floor(x + 0.5) end

-- a small memory by item id that can never grow without end
local function memory()
    local m = { n = 0, t = {} }
    function m.get(id) return m.t[id] end
    function m.set(id, v)
        if m.t[id] == nil then
            if m.n >= WS.KEEP then m.t = {}; m.n = 0 end
            m.n = m.n + 1
        end
        m.t[id] = v
    end
    return m
end
WS.applied = memory()  -- id -> { o = object, s = gems, cm = max } our values are on
WS.sharp = memory()    -- id -> last sharpness (server, Jade's edge)
WS.done = memory()     -- id -> restored in this session
WS.ready = memory()    -- MP server: username -> that player's game is up (it can take the new values)

-- ------------------------------------------------------------ reading an item

-- the item's own max condition (the part system's getter bonus taken off --
-- the game cuts the condition to the raw one)
function WS.rawMax(item)
    local v = item:getConditionMax()
    if TWAPartSystem and TWAPartSystem.GetBonus then
        local ok, b = pcall(TWAPartSystem.GetBonus, item, "conditionMax")
        if ok and type(b) == "number" then v = v - b end
    end
    return v
end

-- The attributes a new item of this type is made with (the script's template;
-- DoParam no longer changes it once the scripts are loaded, so a head's values
-- are written here). nil: none / this game version has no such thing.
function WS.template(script)
    if not script or not script.getComponentScriptFor or not ComponentType or not ComponentType.Attributes then return nil end
    local ok, at = pcall(function()
        local c = script:getComponentScriptFor(ComponentType.Attributes)
        return c and c.getTemplateContainer and c:getTemplateContainer() or nil
    end)
    return ok and at or nil
end

local function scriptOf(ft)
    local sm = ScriptManager and ScriptManager.instance
    return sm and sm.getItem and sm:getItem(ft) or nil
end

-- what a brand new item of this type has: { c, head, h, hm } (nil: unknown)
WS.types = {}
function WS.pristine(ft)
    local p = WS.types[ft]
    if p ~= nil then return p or nil end
    WS.types[ft] = false
    local script = scriptOf(ft)
    if script and script.getConditionMax and script.getComponentScriptFor and Attribute then
        local ok, err = pcall(function()
            local r = { c = script:getConditionMax(), head = false }
            local at = WS.template(script)
            if at and Attribute.HeadCondition and at:contains(Attribute.HeadCondition) then
                r.head = true
                r.h = at:getAttribute(Attribute.HeadCondition):getIntValue()
                r.hm = r.c
                if at:contains(Attribute.HeadConditionMax) then r.hm = at:getAttribute(Attribute.HeadConditionMax):getIntValue() end
            end
            p = r
        end)
        if ok and p then
            WS.types[ft] = p
            return p
        end
        logOnce("pristinefail", "reading the head condition of %s's script FAILED: %s", tostring(ft), tostring(err))
        return nil
    end
    logOnce("pristine", "the item scripts' head condition can not be read in this game version (first: %s)", tostring(ft))
    return nil
end

-- new items of this type get a head of `v` / `v`
function WS.setScriptHead(ft, v)
    local at = WS.template(scriptOf(ft))
    if not at or not at.putFromScript then return false end
    local txt = string.format("%d", round(v))
    local ok, err = pcall(function()
        at:putFromScript(Attribute.HeadConditionMax, txt)
        at:putFromScript(Attribute.HeadCondition, txt)
    end)
    WS.types[ft] = nil
    if not ok then logOnce("scripthead", "a script's head could not be raised: %s", tostring(err)) end
    return ok
end

-- a head's max without gems (nil: this type has none / unknown)
function WS.headBase(item)
    local p = WS.pristine(item:getFullType())
    if p and p.head and type(p.hm) == "number" and p.hm > 0 then return p.hm end
    return nil
end

function WS.hasHeadAttr(item)
    local ok, has = pcall(function()
        local at = item.getAttributes and item:getAttributes()
        if not at or not at.contains or not Attribute or not Attribute.HeadConditionMax then return false end
        return at:contains(Attribute.HeadConditionMax)
    end)
    return ok and has == true
end

-- The head's max is an item attribute; putFromScript adds it when missing.
function WS.setHeadMax(item, v)
    v = round(v)
    if item.setHeadConditionMax then item:setHeadConditionMax(v) return true end -- (no such method in 42.20)
    local at = item.getAttributes and item:getAttributes()
    if at and at.putFromScript and Attribute and Attribute.HeadConditionMax then
        local ok, err = pcall(function() at:putFromScript(Attribute.HeadConditionMax, string.format("%d", v)) end)
        if ok then return true end
        logOnce("headmax", "setting a head's max FAILED: %s", tostring(err))
        return false
    end
    logOnce("noattr", "this game version has no way to set a head's max condition -- Diamond adds only the handle's")
    return false
end

-- setCondition without the "damaged" sound
local function quiet(item, v)
    if item.setConditionNoSound then item:setConditionNoSound(v) else item:setCondition(v) end
end
WS.quiet = quiet

-- { c, cm, h, hm, s } as they are now
function WS.stateOf(item)
    local st = { c = item:getCondition(), cm = WS.rawMax(item) }
    if TWAGemSocket.hasHead(item) then st.h, st.hm = item:getHeadCondition(), item:getHeadConditionMax() end
    if item.hasSharpness and item:hasSharpness() and item.getSharpness then st.s = item:getSharpness() end
    return st
end

-- ------------------------------------------------------------ max and amount

-- The amount after the max went from `now` to `want`. `sc` / `scm` = the kept
-- amount and the max it was kept at.
function WS.follow(cur, now, want, sc, scm)
    if cur <= 0 then return 0 end                     -- broken stays broken
    if cur > now then return math.min(cur, want) end  -- the max was lowered by hand, the amount was not cut
    if want > now then
        if sc and scm == want then
            -- a new object of the same weapon: it was cut to `now`; what it lost
            -- (or gained) since then still counts
            return math.max(1, math.min(want, sc + (cur - math.min(sc, now))))
        end
        -- kept by 1.8.9-1.8.22 (no max noted): the old rule
        if sc and scm == nil and cur == now and sc > cur then return math.min(want, sc) end
        return math.min(want, cur + (want - now))     -- a gem: as much more as the max
    end
    return math.min(cur, want)
end

-- Put the max condition (and the head's) at script + gems, the amounts with
-- them. A weapon without gems: only its head's max. Never reads the sharpness
-- in between (that would cut it).
function WS.settle(item, md)
    local g = TWAGemSocket
    local gems = md.TWA_Gems ~= nil
    local bonus = gems and g.totalBonus(item, nil, true) or {}
    local snap = type(md.TWA_GemCond) == "table" and md.TWA_GemCond or {}
    local sc, scm, sh, shm = tonumber(snap.c), tonumber(snap.cm), tonumber(snap.h), tonumber(snap.hm)
    local head = g.hasHead(item)
    -- everything is read before anything is set: without its own attribute a
    -- head's max IS the condition max
    local cBase = gems and item.setConditionMax and g.baseOf(item, "ConditionMax", true) or nil
    local hBase = head and g.baseOf(item, "HeadConditionMax", gems) or nil
    local cNow, cCur = WS.rawMax(item), item:getCondition()
    local hNow, hCur = head and item:getHeadConditionMax() or nil, head and item:getHeadCondition() or nil
    local text = nil
    local broken = cCur <= 0
    if cBase then
        local want = round(cBase + (bonus.ConditionMax or 0))
        if want ~= cNow then item:setConditionMax(want) end
        local v = WS.follow(cCur, cNow, want, sc, scm)
        if v ~= cCur then quiet(item, v) end
        if want ~= cNow then text = string.format("condition %s/%s -> %s/%s", tostring(cCur), tostring(cNow), tostring(v), tostring(want)) end
    end
    if hBase then
        local want = round(hBase + (bonus.HeadConditionMax or 0))
        if want ~= hNow or (gems and not WS.hasHeadAttr(item)) then WS.setHeadMax(item, want) end
        want = item:getHeadConditionMax()
        local v = WS.follow(hCur, hNow, want, sh, shm)
        if v ~= hCur and not broken then item:setHeadCondition(v) end
        if want ~= hNow then text = (text and text .. ", " or "") .. string.format("head %s/%s -> %s/%s", tostring(hCur), tostring(hNow), tostring(v), tostring(want)) end
    end
    if text then
        logOnce("settle:" .. tostring(item.getID and item:getID() or item), "%s (id %s): %s%s", TWALogType(item), tostring(item.getID and item:getID() or "?"), text,
            (scm and scm ~= cNow) and " (a new copy of the weapon: its values are back)" or "")
    end
    return text ~= nil
end

-- ------------------------------------------------------------ new objects

local SOCKETS = { "1", "2", "3", "4", "5", "sp", "spState" }
local function gemSig(md)
    local parts = {}
    for _, k in ipairs(SOCKETS) do parts[#parts + 1] = tostring(md.TWA_Gems[k] or "") end
    return table.concat(parts, ",") .. "/" .. tostring(md.TWA_Grade)
end

-- our values are on this very object (end of TWAGemSocket.applyDamage)
function WS.noteApplied(item, md)
    if not item.getID then return end
    WS.applied.set(item:getID(), { o = item, s = gemSig(md), cm = WS.rawMax(item) })
end

-- A weapon with gems that does not have its gems' values (dropped, taken out
-- of a box, loaded, sent by the server) gets them back. Cheap when it does.
function WS.ensure(item)
    if not item or not item.getModData or (item.hasModData and not item:hasModData()) then return false end
    local md = item:getModData()
    if not md.TWA_Gems or md.TWA_Incomplete then return false end
    local r = item.getID and WS.applied.get(item:getID()) or nil
    if r and r.o == item and r.cm == WS.rawMax(item) and r.s == gemSig(md) then return false end
    if md.TWA_StatOverride and TWAWeaponDebug and TWAWeaponDebug.reapply then
        TWAWeaponDebug.reapply(item)
    else
        TWAGemSocket.applyDamage(item)
    end
    return true
end

-- an item somebody is about to look at (tooltip, inventory window)
function WS.seen(item)
    if not item or not instanceof(item, "HandWeapon") then return false end
    return WS.ensure(item)
end

-- ------------------------------------------------------------ the authority

-- MP server: a client whose copy still had the script's max pushed its cut
-- condition here (hotbar, favourite). A drop of CLAMP_JUMP or more that ends
-- exactly on the script's max is that, not wear: the kept values come back.
function WS.guard(item, md)
    local s = md.TWA_GemCond
    if type(s) ~= "table" or not s.cm or s.cm ~= WS.rawMax(item) then return false end
    local g, fixed = TWAGemSocket, false
    local base = g.baseOf(item, "ConditionMax")
    local c = item:getCondition()
    if s.c and base and s.cm > base and c == base and s.c - c >= WS.CLAMP_JUMP then
        quiet(item, s.c)
        fixed = true
    end
    if g.hasHead(item) and s.h and s.hm == item:getHeadConditionMax() then
        local hb, h = g.baseOf(item, "HeadConditionMax"), item:getHeadCondition()
        if hb and s.hm > hb and h == hb and s.h - h >= WS.CLAMP_JUMP then
            item:setHeadCondition(s.h)
            fixed = true
        end
    end
    if fixed then
        if s.s and item.setSharpness and item.hasSharpness and item:hasSharpness() then
            item:setSharpness(math.max(tonumber(s.s) or 0, item:getSharpness()))
        end
        log("%s (id %s): a client sent a condition cut to the script's max -- %s/%s kept", TWALogType(item), tostring(item:getID()), tostring(s.c), tostring(s.cm))
    end
    return fixed
end

-- everything full
function WS.fill(item, md)
    local before = WS.stateOf(item)
    WS.settle(item, md)
    quiet(item, WS.rawMax(item))
    if TWAGemSocket.hasHead(item) then item:setHeadCondition(item:getHeadConditionMax()) end
    if item.hasSharpness and item:hasSharpness() and item.setSharpness then item:setSharpness(1) end
    TWAGemSocket.snapshot(item)
    local a = WS.stateOf(item)
    local rose = a.c > before.c or a.cm > before.cm or (a.h or 0) > (before.h or 0) or (a.s or 0) > (before.s or 0) + 0.0001
    return rose, before, a
end

function WS.isOurs(item, md)
    if md and (md.TWA_Grade or md.TWA_CraftedBy) then return true end
    local ok, ft = pcall(function() return item:getFullType() end)
    return ok and type(ft) == "string" and ft:sub(1, #OUR_PREFIX) == OUR_PREFIX
end

-- One look at a player's things: begin -> carried(weapon) for each -> finish
-- (TWABagUp.maintain walks the inventory anyway, every 5 s).
local batch = nil
function WS.begin(player) batch = { p = player, list = {}, full = 0 } end

local function share(c, m) return tostring(c) .. "/" .. tostring(m) end

function WS.carried(item)
    local has = not item.hasModData or item:hasModData()
    local md = has and item:getModData() or nil
    if not WS.isOurs(item, md) then return end
    if mpClient() then WS.ensure(item) return end
    md = md or item:getModData()
    if md.TWA_Incomplete then return end
    WS.ensure(item)
    if not md[WS.MARK] then
        -- not while that player's game is still loading: the message would be lost
        if mpServer() and not WS.ready.get(TWALogName(batch and batch.p)) then return end
        -- the one free restore (owner: "full again after this update, once")
        md[WS.MARK] = true
        local id = item:getID()
        if WS.done.get(id) then
            if batch then batch.list[#batch.list + 1] = item end -- the mark was lost with an old ModData copy: only put it back
            return
        end
        WS.done.set(id, true)
        local rose, b, a = WS.fill(item, md)
        if batch then
            batch.list[#batch.list + 1] = item
            if rose then batch.full = batch.full + 1 end
        end
        if rose then
            log("%s (id %s) of %s full again, once: condition %s -> %s%s%s", TWALogType(item), tostring(id), TWALogName(batch and batch.p), share(b.c, b.cm), share(a.c, a.cm),
                a.h and (", head " .. share(b.h, b.hm) .. " -> " .. share(a.h, a.hm)) or "",
                a.s and string.format(", sharpness %.2f -> %.2f", b.s or 0, a.s) or "")
        end
        return
    end
    if md.TWA_Gems then
        if mpServer() and WS.guard(item, md) and batch then batch.list[#batch.list + 1] = item end
        TWAGemSocket.snapshot(item)
    end
end

-- MP server -> the owner's client: the true values of these weapons
function WS.push(player, items, full)
    if not mpServer() or not sendServerCommand or not player then return end
    local rows, n = {}, #items
    for i, it in ipairs(items) do
        local st = WS.stateOf(it)
        st.id = it:getID()
        st.m = it:getModData()[WS.MARK] and true or nil
        rows[#rows + 1] = st
        if #rows >= WS.PACKET or i == n then
            sendServerCommand(player, MODULE, "weaponState", { list = rows, full = (i == n and full and full > 0) and full or nil })
            rows = {}
        end
    end
end

-- "N weapon(s) full again", over the player -- not while the game is still
-- fading in (the restore happens the moment the character is there)
WS.TELL_MS = 8000
WS.toTell = 0
local firstTick = nil
local function tellFull(n)
    if n and n > 0 then WS.toTell = WS.toTell + n end
end
function WS.tellNow(now)
    firstTick = firstTick or now
    if WS.toTell <= 0 or now - firstTick < WS.TELL_MS then return end
    local p = getPlayer and getPlayer()
    if not p then return end
    local n = WS.toTell
    WS.toTell = 0
    if HaloTextHelper and HaloTextHelper.addText and getText then
        pcall(HaloTextHelper.addGoodText or HaloTextHelper.addText, p, getText("IGUI_TWA_WeaponsFull", tostring(n)))
    end
end

function WS.finish()
    local b = batch
    batch = nil
    if not b or #b.list == 0 then return end
    if mpServer() then WS.push(b.p, b.list, b.full) else tellFull(b.full) end
end

-- client: put the server's values on its copy (max first, then the amounts)
function WS.applyState(item, st)
    local md = item:getModData()
    if st.m then md[WS.MARK] = true end
    if md.TWA_Gems and not md.TWA_Incomplete then
        md.TWA_GemCond = { c = st.c, cm = st.cm, h = st.h, hm = st.hm, s = st.s }
        TWAGemSocket.applyDamage(item)
    else
        WS.settle(item, md)
    end
    if st.c then quiet(item, st.c) end
    if st.h and TWAGemSocket.hasHead(item) then
        if st.hm and item:getHeadConditionMax() ~= st.hm then WS.setHeadMax(item, st.hm) end
        item:setHeadCondition(st.h)
    end
    if st.s and item.setSharpness and item.hasSharpness and item:hasSharpness() then item:setSharpness(st.s) end
end

function WS.onServerCommand(module, command, args)
    if module ~= MODULE or command ~= "weaponState" or type(args) ~= "table" or type(args.list) ~= "table" then return end
    local player = getPlayer and getPlayer()
    if not player then log("weapon values from the server came before the character -- skipped") return end
    local n, missing = 0, 0
    for _, st in pairs(args.list) do
        local w = type(st) == "table" and st.id and TWAGemSocket.findWeapon(player, st.id) or nil
        if w then WS.applyState(w, st); n = n + 1 else missing = missing + 1 end
    end
    log("the server's condition / head / sharpness put on %d weapon(s)%s", n, missing > 0 and (", " .. missing .. " not here") or "")
    tellFull(tonumber(args.full))
end

-- Jade in MP (server): that share of each sharpness loss comes back. (Single
-- player: client/HARMONIE_TWA_GemEdge.lua, every update. Before 1.8.23 an MP
-- client did it to its own copy only: the edge shown in hand was not the real
-- one.)
function WS.edge(item)
    if not item.hasSharpness or not item:hasSharpness() or not item.setSharpness then return false end
    local id, sh = item:getID(), item:getSharpness()
    local prev = WS.sharp.get(id)
    local back = false
    if prev and sh > 0 and sh < prev - 0.00001 and TWAGemSocket.canUse(item) then
        local e = TWAGemSocket.totalBonus(item).Edge or 0
        if e > 0 then
            item:setSharpness(math.min(prev, sh + (prev - sh) * e))
            sh = item:getSharpness()
            back = true
        end
    end
    WS.sharp.set(id, sh)
    return back
end

-- the weapon in a player's hand: its true values kept, once a second
function WS.hand(player)
    local w = player and player.getPrimaryHandItem and player:getPrimaryHandItem()
    if not w or not instanceof(w, "HandWeapon") or (w.hasModData and not w:hasModData()) then return end
    local md = w:getModData()
    if not md.TWA_Gems or md.TWA_Incomplete then return end
    WS.ensure(w)
    if mpServer() then
        local fixed = WS.guard(w, md)
        if WS.edge(w) or fixed then
            TWAGemSocket.snapshot(w)
            WS.push(player, { w })
            return
        end
    end
    TWAGemSocket.snapshot(w)
end

if Events and not WS.registered then
    WS.registered = true
    local nextAt = 0
    if Events.OnTick then
        Events.OnTick.Add(function()
            local t = getTimestampMs and getTimestampMs() or 0
            if t < nextAt then return end
            nextAt = t + WS.HAND_MS
            if not mpServer() then WS.tellNow(t) end
            if mpClient() then
                local p = not WS.saidReady and getPlayer and getPlayer() or nil
                if p and sendClientCommand then
                    WS.saidReady = true
                    sendClientCommand(p, MODULE, "weaponReady", {})
                end
                return
            end
            if mpServer() then
                local list = getOnlinePlayers and getOnlinePlayers()
                for i = 0, (list and list:size() or 0) - 1 do
                    local ok, err = pcall(WS.hand, list:get(i))
                    if not ok then logOnce("hand", "the weapon in hand could not be looked at: %s", tostring(err)) end
                end
            else
                for i = 0, 3 do
                    local p = getSpecificPlayer and getSpecificPlayer(i)
                    if p then
                        local ok, err = pcall(WS.hand, p)
                        if not ok then logOnce("hand", "the weapon in hand could not be looked at: %s", tostring(err)) end
                    end
                end
            end
        end)
    end
    if Events.OnServerCommand then Events.OnServerCommand.Add(WS.onServerCommand) end
    if Events.OnClientCommand then
        Events.OnClientCommand.Add(function(module, command, player)
            if module == MODULE and command == "weaponReady" and player then WS.ready.set(TWALogName(player), true) end
        end)
    end
end
return WS
