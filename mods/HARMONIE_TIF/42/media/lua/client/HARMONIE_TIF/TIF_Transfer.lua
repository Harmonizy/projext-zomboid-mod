--[[
    HARMONIE - TETRIS IS FUN: item protection, the transfer planner and the
    transfer queue (client only).

    Protection (TIF.protectedWhy, TIF_Meta) + the player's LOCKS: one item
    (by id) or a whole type, saved in Zomboid/Lua/HARMONIE_TIF_Locks.txt
    (id= / type= lines; pos= = a Tetris POSITION lock of TIF_Pack: the stack
    holding that item keeps its place when Auto Packing).

    Planner -- TIF.Plan.make(op, args) -> plan, nothing moves yet:
      all       every item of the source (Move All)
      matching  only types the target already holds (Move Matching);
                fillOnly = only into the target's existing Tetris stacks,
                never a new stack / new cells
      selected  the items the player picked (Transfer Filtered)
      quick     Quick Stack Nearby: every carried item goes to the NEAREST
                reachable container that already holds its type
    The plan says what would move, what is protected (and why), and what
    would not fit (weight, an estimate of Tetris cells: a copy that tops up
    an existing stack costs no cell, else w x h). Items with data of their
    own (a crafted weapon's grade / gems, an upgraded bag, a dish's score)
    never join "matching" / "quick": TIF does not decide they are the same.

    Queue -- ONE transfer at a time per player: the next item is checked
    again just before (still in the source? still not protected? Tetris
    still has room: ItemContainerGrid:canAddItem), then a plain
    ISInventoryTransferAction goes on the game's action queue. Waiting for
    the queue to be empty before the next one matters: the game CLEARS the
    whole action queue when one action turns invalid, so many queued moves
    would all be lost after the first that no longer fits. Stops when the
    player walks away / fights (settings), or on Stop. MP: the game and
    Tetris check every transfer on the server; TIF sends no command.
]]--

require "HARMONIE_TIF/TIF_Scan"
local TIF = HARMONIE_TIF
local call = TIF.call

-- ------------------------------------------------------------------ locks
TIF.LOCK_FILE = "HARMONIE_TIF_Locks.txt"
TIF.Locks = TIF.Locks or { ids = {}, types = {}, pos = {}, loaded = false }
local LK = TIF.Locks

function LK.load()
    LK.ids, LK.types, LK.pos = {}, {}, {}
    local n = 0
    pcall(function()
        local r = getFileReader and getFileReader(TIF.LOCK_FILE, false)
        if not r then return end
        local line = r:readLine()
        while line do
            local k, v = tostring(line):match("^%s*(%a+)=(.-)%s*$")
            if k == "id" and tonumber(v) then LK.ids[tonumber(v)] = true; n = n + 1
            elseif k == "type" and v ~= "" then LK.types[v] = true; n = n + 1
            elseif k == "pos" and tonumber(v) then LK.pos[tonumber(v)] = true; n = n + 1 end
            line = r:readLine()
        end
        r:close()
    end)
    LK.loaded = true
    TIF.log("Locks", "%d lock(s) loaded from Zomboid/Lua/%s", n, TIF.LOCK_FILE)
end
function LK.save()
    pcall(function()
        local w = getFileWriter and getFileWriter(TIF.LOCK_FILE, true, false)
        if not w then return end
        for id in pairs(LK.ids) do w:write("id=" .. tostring(id) .. "\n") end
        for t in pairs(LK.types) do w:write("type=" .. tostring(t) .. "\n") end
        for id in pairs(LK.pos or {}) do w:write("pos=" .. tostring(id) .. "\n") end
        w:close()
    end)
end
function TIF.locked(m)
    if not LK.loaded then LK.load() end
    if not m then return false end
    return (m.id and LK.ids[tonumber(m.id)]) or LK.types[m.ft] or false
end
-- byType: lock / unlock every copy of the type; returns the new state
function LK.toggle(m, byType)
    if not LK.loaded then LK.load() end
    local on
    if byType then
        on = not LK.types[m.ft]
        LK.types[m.ft] = on or nil
    else
        local id = tonumber(m.id)
        if not id then return false end
        on = not LK.ids[id]
        LK.ids[id] = on or nil
    end
    LK.save()
    TIF.log("Locks", "%s %s %s", on and "locked" or "unlocked", byType and "type" or "item", byType and m.ft or tostring(m.id))
    return on
end

-- ------------------------------------------------------------------ planner
TIF.Plan = TIF.Plan or {}
local PL = TIF.Plan

local function newBudget(e)
    local b = {
        e = e, weight = tonumber(e.weight) or 0, cap = tonumber(e.cap) or 0,
        cellsFree = (e.cells and e.cells > 0) and math.max(0, e.cells - (e.used or 0)) or nil,
        stackFree = {},
    }
    for ft, st in pairs(e.stacks or {}) do b.stackFree[ft] = st.free or 0 end
    return b
end

-- would it fit the target as planned so far? -> ok, why; books the space
local function book(b, m, fillOnly)
    local weightOn = b.cap > 0 and not (b.e.kind == "floor")
    if weightOn and b.weight + (m.weight or 0) > b.cap + 0.0001 then return false, "weight" end
    local freeInStack = b.stackFree[m.ft] or 0
    if freeInStack > 0 then
        b.stackFree[m.ft] = freeInStack - 1
    elseif fillOnly then
        return false, "noStack"
    elseif b.cellsFree then
        local need = (m.w or 1) * (m.h or 1)
        if need > b.cellsFree then return false, "cells" end
        b.cellsFree = b.cellsFree - need
        -- a new stack of this type: its other places become free stack room
        local mx = TIF.maxStack(m.item)
        if mx > 1 then b.stackFree[m.ft] = (b.stackFree[m.ft] or 0) + mx - 1 end
    end
    b.weight = b.weight + (m.weight or 0)
    return true
end

local function holds(e, ft)
    if e.stacks and e.stacks[ft] then return true end
    for _, m in ipairs(e.items or {}) do if m.ft == ft then return true end end
    return false
end
PL.newBudget, PL.book, PL.holds = newBudget, book, holds

-- args: { src = entry, dst = entry, items = {meta}, fillOnly = bool, player }
function PL.make(op, args)
    local player = args.player
    local plan = { op = op, moves = {}, prot = {}, nospace = {}, skipped = {}, why = {} }
    local function note(list, m, why)
        list[#list + 1] = { m = m, why = why }
        plan.why[why] = (plan.why[why] or 0) + 1
    end
    local fillOnly = args.fillOnly == true
    -- Minimum Reserve (TIF_Warehouse): a carried copy below "keep N on me"
    -- stays; a move picked by hand ("selected") is the player's own choice
    local reserve = (op ~= "selected" and TIF.Reserve and TIF.Reserve.counter) and TIF.Reserve.counter() or nil
    local function reserved(m, srcE)
        return reserve ~= nil and srcE and srcE.carried and not reserve.can(m)
    end
    if op == "quick" then
        -- every reachable world container that holds the type, nearest first
        local targets = {}
        for _, e in ipairs(TIF.Scan.list) do
            if e.reach and not e.carried and not e.unsearched and e.kind ~= "floor" and e.kind ~= "corpse" and e.kind ~= "pcorpse" then
                targets[#targets + 1] = { e = e, b = newBudget(e) }
            end
        end
        table.sort(targets, function(a, b) return (a.e.dist or 0) < (b.e.dist or 0) end)
        local sources = args.sources or {}
        for _, src in ipairs(sources) do
            for _, m in ipairs(src.items or {}) do
                local why = TIF.protectedWhy(player, m)
                if why then note(plan.prot, m, why)
                elseif reserved(m, src) then note(plan.prot, m, "reserve")
                elseif m.unique then note(plan.skipped, m, "unique")
                else
                    local placed, lastWhy = false, "noTarget"
                    for _, t in ipairs(targets) do
                        if holds(t.e, m.ft) then
                            local ok, w2 = book(t.b, m, fillOnly)
                            if ok then
                                plan.moves[#plan.moves + 1] = { m = m, src = src, dst = t.e }
                                if reserve then reserve.take(m) end
                                placed = true
                                break
                            end
                            lastWhy = w2
                        end
                    end
                    if not placed and lastWhy ~= "noTarget" then note(plan.nospace, m, lastWhy) end
                end
            end
        end
        plan.targets = #targets
        return plan
    end
    local src, dst = args.src, args.dst
    if not src or not dst then plan.err = "noEnds"; return plan end
    if src.c == dst.c then plan.err = "same"; return plan end
    if dst.unsearched then plan.err = "unsearched"; return plan end
    local b = newBudget(dst)
    local list = args.items or src.items or {}
    for _, m in ipairs(list) do
        local why = TIF.protectedWhy(player, m)
        if why and op ~= "selected" then note(plan.prot, m, why)
        elseif why == "equipped" or why == "bagFull" then note(plan.prot, m, why)
        elseif op == "matching" and (m.unique or not holds(dst, m.ft)) then
            -- not the same type: simply not part of this move
        elseif reserved(m, src) then note(plan.prot, m, "reserve")
        else
            local ok, w2 = book(b, m, fillOnly and op == "matching")
            if ok then
                plan.moves[#plan.moves + 1] = { m = m, src = src, dst = dst }
                if reserve then reserve.take(m) end
            else note(plan.nospace, m, w2) end
        end
    end
    plan.weightFrom = { src.weight or 0, (src.weight or 0) }
    plan.weightTo = { dst.weight or 0, b.weight }
    plan.cells = dst.cells and { dst.used or 0, dst.cells - (b.cellsFree or 0), dst.cells } or nil
    for _, mv in ipairs(plan.moves) do plan.weightFrom[2] = plan.weightFrom[2] - (mv.m.weight or 0) end
    return plan
end

-- ------------------------------------------------------------------ queue
TIF.Queue = TIF.Queue or { list = {}, running = false }
local Q = TIF.Queue
Q.TIMEOUT_MS = 20000

local function actionQueueEmpty(player)
    local ok, empty = pcall(function()
        local q = ISTimedActionQueue.getTimedActionQueue(player)
        return not q or not q.queue or #q.queue == 0
    end)
    return ok and empty
end

local function inLootWindow(player, c)
    local playerNum = tonumber(call(player, "getPlayerNum")) or 0
    for _, lc in ipairs(TIF.Scan.lootContainers(playerNum)) do if lc == c then return true end end
    return false
end
local function carried(player, c)
    local inv = call(player, "getInventory")
    if c == inv then return true end
    local holder = call(c, "getContainingItem")
    return holder ~= nil and call(holder, "isInPlayerInventory") == true
end

function Q.start(player, plan)
    if not player or not plan or #plan.moves == 0 then return false end
    Q.list = {}
    for _, mv in ipairs(plan.moves) do Q.list[#Q.list + 1] = mv end
    Q.player = player
    Q.running = true
    Q.result = { moved = 0, nospace = 0, gone = 0, prot = #(plan.prot or {}), far = 0, failed = 0, total = #plan.moves, op = plan.op,
        poured = 0, emptied = 0, used = 0, steps = 0 }
    Q.startX, Q.startY = call(player, "getX"), call(player, "getY")
    Q.walking = false
    Q.waitFor = nil
    TIF.log("Queue", "%s: %d step(s) (%d protected, %d would not fit)", tostring(plan.op), #plan.moves, #(plan.prot or {}), #(plan.nospace or {}))
    return true
end

function Q.stop(why)
    if not Q.running then return end
    Q.running = false
    local r = Q.result or {}
    TIF.log("Queue", "%s stopped (%s): moved %d of %d, no room %d, gone %d, too far %d, failed %d, poured %d, emptied %d, used up %d",
        tostring(r.op), tostring(why), r.moved or 0, r.total or 0, r.nospace or 0, r.gone or 0, r.far or 0, r.failed or 0,
        r.poured or 0, r.emptied or 0, r.used or 0)
    Q.list = {}
    Q.stopWhy = why
    TIF.Scan.dirty("queue done", 100)
    if Q.onDone then pcall(Q.onDone, r, why) end
end

local function usesOf(item)
    return tonumber(call(item, "getCurrentUsesFloat")) or 0
end
local function fluidOf(item)
    return call(item, "getFluidContainer")
end
Q.usesOf, Q.fluidOf = usesOf, fluidOf

-- did the last step land?
local function settle()
    local w = Q.waitFor
    if not w then return end
    if w.kind == "pour" or w.kind == "fluid" then
        Q.result.poured = Q.result.poured + 1
        if w.kind == "pour" then
            -- vanilla uses a drainable up (removes it) when it is poured empty
            if call(w.from, "getContainer") == nil then Q.result.used = Q.result.used + 1
            elseif usesOf(w.from) <= 0.0001 then Q.result.emptied = Q.result.emptied + 1 end
        else
            local fc = fluidOf(w.from)
            if fc and (call(fc, "isEmpty") or (tonumber(call(fc, "getAmount")) or 1) <= 0.0001) then Q.result.emptied = Q.result.emptied + 1 end
        end
    else
        local c = call(w.item, "getContainer")
        if c == w.dst then Q.result.moved = Q.result.moved + 1
        elseif c == w.src then Q.result.failed = Q.result.failed + 1
        elseif not w.optional then Q.result.gone = Q.result.gone + 1 end
    end
    Q.waitFor = nil
end

local function stopNeeded(player)
    if TIF.get("stopOnWalk") and not Q.walking then
        local x, y = call(player, "getX"), call(player, "getY")
        if x and Q.startX and (math.abs(x - Q.startX) > 1.5 or math.abs(y - Q.startY) > 1.5) then return "walked" end
    end
    if TIF.get("stopOnCombat") then
        if call(player, "isAiming") or call(player, "isAttacking") then return "combat" end
        local st = call(player, "getStats")
        if (tonumber(call(st, "getNumChasingZombies")) or 0) > 0 then return "zombies" end
    end
    return nil
end

local function queueAction(a, wait)
    local ok, err = pcall(function() ISTimedActionQueue.add(a) end)
    if ok then
        wait.at = TIF.now()
        Q.waitFor = wait
        Q.startX, Q.startY = call(Q.player, "getX"), call(Q.player, "getY")
        return true
    end
    TIF.logOnce("queueadd:" .. tostring(wait.kind), "Queue", "adding a %s step FAILED: %s", tostring(wait.kind or "move"), tostring(err))
    Q.result.failed = Q.result.failed + 1
    return false
end

-- one step of the list: true = an action is on the game's queue now
local STEP = {}

-- pour one drainable into another of the same type (vanilla
-- ISConsolidateDrainable: both must be in the main inventory)
function STEP.pour(mv, player)
    local inv = call(player, "getInventory")
    local from, into = mv.from, mv.into
    if call(from, "getContainer") ~= inv or call(into, "getContainer") ~= inv then Q.result.gone = Q.result.gone + 1; return false end
    if usesOf(from) <= 0.0001 or usesOf(into) >= 0.9999 then return false end
    if not ISConsolidateDrainable or not ISConsolidateDrainable.new then
        TIF.logOnce("noconsolidate", "Refill", "vanilla ISConsolidateDrainable is missing -- drainables are not merged")
        Q.result.failed = Q.result.failed + 1
        return false
    end
    local ok, a = pcall(ISConsolidateDrainable.new, ISConsolidateDrainable, player, from, into, nil)
    if not ok or not a then
        TIF.logOnce("consolidatenew", "Refill", "making a pour action FAILED: %s", tostring(a))
        Q.result.failed = Q.result.failed + 1
        return false
    end
    return queueAction(a, { kind = "pour", from = from, into = into })
end

-- pour one fluid container into another (vanilla ISFluidTransferAction,
-- the same call as the game's fluid transfer window); the amount is worked
-- out NOW from the live containers
function STEP.fluid(mv, player)
    local inv = call(player, "getInventory")
    local from, into = mv.from, mv.into
    if call(from, "getContainer") ~= inv or call(into, "getContainer") ~= inv then Q.result.gone = Q.result.gone + 1; return false end
    local a, b = fluidOf(from), fluidOf(into)
    if not a or not b or not ISFluidContainer or not ISFluidTransferAction then
        TIF.logOnce("nofluidapi", "Refill", "vanilla fluid classes are missing -- fluids are not merged")
        Q.result.failed = Q.result.failed + 1
        return false
    end
    if TIF.Refill and TIF.Refill.sameFluid and not TIF.Refill.sameFluid(a, b) then
        Q.result.failed = Q.result.failed + 1
        TIF.log("Refill", "not poured: the two containers no longer hold the same single fluid")
        return false
    end
    if FluidContainer and FluidContainer.CanTransfer then
        local okC, can = pcall(FluidContainer.CanTransfer, a, b)
        if okC and not can then return false end
    end
    local amount = math.min(tonumber(call(a, "getAmount")) or 0, tonumber(call(b, "getFreeCapacity")) or 0)
    if amount <= 0.0001 then return false end
    local ok, act = pcall(function()
        local ca, cb = ISFluidContainer:new(a), ISFluidContainer:new(b)
        return ISFluidTransferAction:new(player, ca, ca:getFluidObject(), cb, cb:getFluidObject(), amount)
    end)
    if not ok or not act then
        TIF.logOnce("fluidnew", "Refill", "making a fluid pour action FAILED: %s", tostring(act))
        Q.result.failed = Q.result.failed + 1
        return false
    end
    return queueAction(act, { kind = "fluid", from = from, into = into })
end

-- a plain transfer (Move All / Matching / Selected / Quick Stack and the
-- refill's bring / put back)
function STEP.move(mv, player, playerNum)
    local item, src, dst = mv.m.item, mv.src.c, mv.dst.c
    if call(item, "getContainer") ~= src then
        if not mv.optional then Q.result.gone = Q.result.gone + 1 end
        return false
    end
    local why = (not mv.noProtect) and TIF.protectedWhy(player, TIF.meta(item, player)) or nil
    if why and (Q.result.op ~= "selected" or why == "equipped" or why == "bagFull") then
        Q.result.prot = Q.result.prot + 1
        return false
    end
    if not mv.bring and TIF.Tetris.canAdd(dst, item, playerNum) == false then
        Q.result.nospace = Q.result.nospace + 1
        return false
    end
    local needWalk
    for _, c in ipairs({ src, dst }) do
        if not carried(player, c) and not inLootWindow(player, c) then needWalk = c end
    end
    if needWalk then
        if TIF.sv("AllowAutoWalk") and TIF.get("autoWalk") and luautils and luautils.walkToContainer then
            local ok, walked = pcall(luautils.walkToContainer, needWalk, playerNum)
            if not (ok and walked) then Q.result.far = Q.result.far + 1; return false end
            Q.walking = true
        else
            Q.result.far = Q.result.far + 1
            return false
        end
    end
    local okNew, a = pcall(function() return ISInventoryTransferAction:new(player, item, src, dst) end)
    if not okNew or not a then
        TIF.logOnce("queueadd", "Queue", "making a transfer FAILED: %s", tostring(a))
        Q.result.failed = Q.result.failed + 1
        return false
    end
    return queueAction(a, { kind = "move", item = item, src = src, dst = dst, optional = mv.optional })
end
Q.STEP = STEP

function Q.tick()
    if not Q.running then return end
    local player = Q.player
    if not player or call(player, "isDead") then Q.stop("player gone"); return end
    if not actionQueueEmpty(player) then
        if Q.waitFor and TIF.now() - Q.waitFor.at > Q.TIMEOUT_MS then
            TIF.log("Queue", "a step took over %d s -- stopping", Q.TIMEOUT_MS / 1000)
            Q.stop("timeout")
        end
        return
    end
    settle()
    Q.walking = false
    local why = stopNeeded(player)
    if why then Q.stop(why); return end
    local playerNum = tonumber(call(player, "getPlayerNum")) or 0
    while #Q.list > 0 do
        local mv = table.remove(Q.list, 1)
        Q.result.steps = Q.result.steps + 1
        local f = STEP[mv.kind or "move"] or STEP.move
        if f(mv, player, playerNum) then return end
    end
    Q.stop("done")
end

if Events and Events.OnTick then
    Events.OnTick.Add(function()
        local ok, err = pcall(Q.tick)
        if not ok then
            TIF.logOnce("queuetick", "Queue", "queue step FAILED: %s", tostring(err))
            Q.running = false
        end
    end)
end

return Q
