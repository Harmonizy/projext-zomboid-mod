--[[
    HARMONIE - TETRIS IS FUN: Auto Packing, Position Lock, Grid Preview data
    and Space Finder (client only, 1.1.0).

    Read from Inventory Tetris 42.20 (owner's zip, NOT in the repo):
      * ItemGrid:getStacks() -> { x, y, isRotated, itemType, count, itemIDs }
        (persistentData.stacks, saved in the container parent's modData);
        width / height include the sandbox BonusGridSize.
      * ItemGrid:moveStack(stack, x, y, isRotated) is what Tetris' own drag
        and drop calls inside one grid: it checks the area is free (the
        stack itself ignored), moves it, sets the items' tetrisLockTime in
        MP and queues Tetris' own modData sync (TetrisClient.queueModDataSync;
        skipped while TetrisClient.suppressSync).
      * _removeStack / _insertStack_premade are the two halves of moveStack.
      * ItemContainerGrid:isItemAllowed(item) = the container's own rules
        (holsters, key rings...); canAddItem tries both rotations, so Tetris
        always lets an item turn.

    Auto Packing PLANS on a copy (plain tables, nothing of Tetris touched):
    the stacks of each grid are placed again in an order chosen by the mode,
    each at the first free place (top-left first; bottom-up when Tetris
    gravity is on), turned when that fits better (setting rotateToFit). A
    plan is used only when it is not worse than now (largest free rectangle,
    then fewer separate free areas). Applying it = moveStack for every stack
    whose new place is free already, repeated while that helps, then the
    rest are lifted out (_removeStack) and put down (_insertStack_premade) --
    the same calls moveStack makes, in two steps so stacks can swap places.
    One Tetris sync at the end. Before anything moves the grid is checked
    to be exactly as planned (else "changed", nothing done); after, every
    stack is checked to be where planned (logged).

    Position Lock: pos=<item id> in the locks file; a stack holding a locked
    item is never moved by Auto Packing (its cells count as taken).

    No grid is ever BUILT for a container: only containers whose grid Tetris
    already has (open in the inventory / loot window) can be packed, shown
    as a grid or searched for space.
]]--

require "HARMONIE_TIF/TIF_Transfer"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.Pack = TIF.Pack or {}
local PK = TIF.Pack

PK.MODES = { "compact", "large", "small", "category", "heavy", "merge", "preserve" }
PK.BUDGET_MS = 12          -- time for trying more orders in Compact (the first order always runs)
PK.gen = PK.gen or 0       -- goes up after a pack / a position lock (grid view cache)

local modCache = {}
local function req(name)
    if modCache[name] == nil then
        local ok, m = pcall(require, name)
        modCache[name] = (ok and type(m) == "table") and m or false
    end
    return modCache[name] or nil
end

-- ------------------------------------------------------------------ position locks
local function locks()
    local LK = TIF.Locks
    if not LK.loaded then LK.load() end
    LK.pos = LK.pos or {}
    return LK
end
function PK.posLocked(id)
    id = tonumber(id)
    return id ~= nil and locks().pos[id] == true
end
-- a stack (its item ids): locked when any of them is
function PK.stackLocked(ids)
    for _, id in ipairs(ids or {}) do if PK.posLocked(id) then return true end end
    return false
end
-- lock every item of the stack, or unlock them all; returns the new state
function PK.togglePos(ids, why)
    local LK = locks()
    local on = not PK.stackLocked(ids)
    for _, id in ipairs(ids or {}) do
        id = tonumber(id)
        if id then LK.pos[id] = on or nil end
    end
    LK.save()
    PK.gen = PK.gen + 1
    TIF.log("Pack", "position %s for %d item(s) (%s)", on and "LOCKED" or "unlocked", #(ids or {}), tostring(why))
    return on
end

-- ------------------------------------------------------------------ reading a layout
local function dims(s, rot)
    if rot then return s.ih, s.iw end
    return s.iw, s.ih
end
PK.dims = dims

-- the Tetris methods packing needs; false + the missing one
function PK.api(grid)
    for _, k in ipairs({ "getStacks", "moveStack", "containsStack", "_removeStack", "_insertStack_premade" }) do
        if type(grid[k]) ~= "function" then return false, k end
    end
    return true
end

local function gravityOn()
    local tv = SandboxVars and SandboxVars.InventoryTetris
    return tv ~= nil and tv.EnableGravity == true
end
PK.gravityOn = gravityOn

-- one container's Tetris layout, READ ONLY:
-- { grids = { { grid, W, H, idx, stacks = { s }, floor, prox, unsearched, stale } }, cells }
-- s = { ref (the Tetris stack), x, y, rot, iw, ih, n, ft, ids, front, cat, weight, name, fixed, stale }
-- nil + why when there is nothing to read ("noTetris", "noGrid", "readFail")
function PK.layout(container, playerNum)
    if not TIF.Tetris.on() then return nil, "noTetris" end
    local cg = TIF.Tetris.grid(container, playerNum, false)
    if not cg then return nil, "noGrid" end
    local D = TIF.tetrisItemData()
    local S = req("InventoryTetris/Model/ItemStack")
    local out = { grids = {}, cells = 0, cg = cg, container = container }
    local ok, err = pcall(function()
        local list = {}
        for _, g in ipairs(cg.grids or {}) do list[#list + 1] = g end
        for _, gl in pairs(cg.secondaryGrids or {}) do
            for _, g in ipairs(gl) do list[#list + 1] = g end
        end
        for gi, grid in ipairs(list) do
            local L = { grid = grid, W = tonumber(grid.width) or 0, H = tonumber(grid.height) or 0, idx = gi, stacks = {},
                floor = grid.isFloor == true, prox = grid.isProxInv == true }
            L.unsearched = (grid.isUnsearched and grid:isUnsearched(playerNum)) and true or false
            local inv = grid.inventory or container
            for _, st in ipairs((grid.getStacks and grid:getStacks()) or {}) do
                local front = S and S.getFrontItem and S.getFrontItem(st, inv) or nil
                local s = { ref = st, x = tonumber(st.x) or 0, y = tonumber(st.y) or 0, rot = st.isRotated == true,
                    n = tonumber(st.count) or 0, ft = st.itemType, ids = {}, front = front }
                for id in pairs(st.itemIDs or {}) do s.ids[#s.ids + 1] = id end
                table.sort(s.ids, function(a, b) return tostring(a) < tostring(b) end)
                s.iw, s.ih = 1, 1
                if front then
                    if D and D.getItemSize then
                        local ok2, a, b = pcall(D.getItemSize, front, false)
                        if ok2 and tonumber(a) and tonumber(b) then s.iw, s.ih = a, b end
                    end
                    s.cat = tostring(call(front, "getDisplayCategory") or st.category or "")
                    s.weight = (tonumber(call(front, "getUnequippedWeight") or call(front, "getActualWeight")) or 0) * math.max(1, s.n)
                    s.name = tostring(call(front, "getDisplayName") or s.ft or "?")
                else
                    -- the item left the container but Tetris has not cleaned the stack yet
                    s.stale = true
                    L.stale = true
                    s.cat, s.weight, s.name = tostring(st.category or ""), 0, tostring(s.ft or "?")
                end
                s.fixed = PK.stackLocked(s.ids)
                L.stacks[#L.stacks + 1] = s
            end
            out.cells = out.cells + L.W * L.H
            out.grids[#out.grids + 1] = L
        end
    end)
    if not ok then
        TIF.logOnce("pk:layout", "Pack", "reading a Tetris layout FAILED: %s", tostring(err))
        return nil, "readFail"
    end
    return out
end

-- ------------------------------------------------------------------ cells
local function newOcc(W)
    local o = {}
    for x = 0, W - 1 do o[x] = {} end
    return o
end
local function isFree(o, W, H, x, y, w, h)
    if x < 0 or y < 0 or x + w > W or y + h > H then return false end
    for xx = x, x + w - 1 do
        local col = o[xx]
        for yy = y, y + h - 1 do
            if col[yy] then return false end
        end
    end
    return true
end
local function mark(o, W, H, x, y, w, h, v)
    for xx = math.max(0, x), math.min(W - 1, x + w - 1) do
        local col = o[xx]
        for yy = math.max(0, y), math.min(H - 1, y + h - 1) do col[yy] = v end
    end
end
-- the cells taken now (pos = nil) or in a plan (pos[s] = { x, y, rot })
function PK.occupancy(L, pos)
    local o = newOcc(L.W)
    for _, s in ipairs(L.stacks) do
        local p = pos and pos[s]
        local x, y, rot = s.x, s.y, s.rot
        if p then x, y, rot = p.x, p.y, p.rot end
        local w, h = dims(s, rot)
        mark(o, L.W, L.H, x, y, w, h, s)
    end
    return o
end

-- the largest empty rectangle (cells)
function PK.maxFreeRect(o, W, H)
    local hgt, best = {}, 0
    for x = 0, W - 1 do hgt[x] = 0 end
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            if o[x][y] then hgt[x] = 0 else hgt[x] = hgt[x] + 1 end
        end
        local st = {}
        for x = 0, W do
            local h = (x < W) and hgt[x] or 0
            local start = x
            while #st > 0 and st[#st][2] >= h do
                local top = table.remove(st)
                local area = top[2] * (x - top[1])
                if area > best then best = area end
                start = top[1]
            end
            st[#st + 1] = { start, h }
        end
    end
    return best
end

-- free cells and how many separate free areas they make
function PK.freeAreas(o, W, H)
    local seen, areas, free = newOcc(W), 0, 0
    for x = 0, W - 1 do
        for y = 0, H - 1 do
            if not o[x][y] then
                free = free + 1
                if not seen[x][y] then
                    areas = areas + 1
                    local todo = { { x, y } }
                    seen[x][y] = true
                    while #todo > 0 do
                        local c = table.remove(todo)
                        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                            local nx, ny = c[1] + d[1], c[2] + d[2]
                            if nx >= 0 and ny >= 0 and nx < W and ny < H and not o[nx][ny] and not seen[nx][ny] then
                                seen[nx][ny] = true
                                todo[#todo + 1] = { nx, ny }
                            end
                        end
                    end
                end
            end
        end
    end
    return free, areas
end

function PK.score(L, pos)
    local o = PK.occupancy(L, pos)
    local free, areas = PK.freeAreas(o, L.W, L.H)
    return { rect = PK.maxFreeRect(o, L.W, L.H), free = free, areas = areas }
end
-- a better than b? (bigger empty rectangle, then fewer separate free areas)
local function better(a, b)
    if a.rect ~= b.rect then return a.rect > b.rect end
    return a.areas < b.areas
end
PK.better = better

-- the first free place: rows from the top (from the bottom with gravity), left to right
local function firstPlace(o, W, H, w, h, up)
    if w > W or h > H then return nil end
    if up then
        for y = H - h, 0, -1 do
            for x = 0, W - w do
                if isFree(o, W, H, x, y, w, h) then return x, y end
            end
        end
    else
        for y = 0, H - h do
            for x = 0, W - w do
                if isFree(o, W, H, x, y, w, h) then return x, y end
            end
        end
    end
    return nil
end
PK.firstPlace = firstPlace

local function earlier(up, ax, ay, bx, by)
    if ay ~= by then
        if up then return ay > by end
        return ay < by
    end
    return ax < bx
end

-- place the movable stacks in this order; nil when one does not fit
local function packOrder(L, order, rotateOK, up)
    local o = newOcc(L.W)
    for _, s in ipairs(L.stacks) do
        if s.fixed or s.stale then
            local w, h = dims(s, s.rot)
            mark(o, L.W, L.H, s.x, s.y, w, h, s)
        end
    end
    local pos = {}
    for _, s in ipairs(order) do
        local best
        local rots = { s.rot }
        if rotateOK and s.iw ~= s.ih then rots[2] = not s.rot end
        for _, r in ipairs(rots) do
            local w, h = dims(s, r)
            local x, y = firstPlace(o, L.W, L.H, w, h, up)
            if x and (not best or earlier(up, x, y, best.x, best.y)) then best = { x = x, y = y, rot = r, w = w, h = h } end
        end
        if not best then return nil end
        mark(o, L.W, L.H, best.x, best.y, best.w, best.h, s)
        pos[s] = best
    end
    return pos
end

-- Preserve: keep the layout, slide each stack to the first free place that
-- comes BEFORE where it is now (same turn), until nothing moves
local function nudge(L, up)
    local pos, o = {}, PK.occupancy(L)
    for _, s in ipairs(L.stacks) do pos[s] = { x = s.x, y = s.y, rot = s.rot } end
    local movable = {}
    for _, s in ipairs(L.stacks) do if not s.fixed and not s.stale then movable[#movable + 1] = s end end
    for _ = 1, 10 do
        table.sort(movable, function(a, b)
            local pa, pb = pos[a], pos[b]
            if pa.y ~= pb.y then if up then return pa.y > pb.y end return pa.y < pb.y end
            if pa.x ~= pb.x then return pa.x < pb.x end
            return tostring(a.ids[1]) < tostring(b.ids[1])
        end)
        local changed = false
        for _, s in ipairs(movable) do
            local p = pos[s]
            local w, h = dims(s, p.rot)
            mark(o, L.W, L.H, p.x, p.y, w, h, nil)
            local x, y = firstPlace(o, L.W, L.H, w, h, up)
            if x and earlier(up, x, y, p.x, p.y) then
                p.x, p.y = x, y
                changed = true
            end
            mark(o, L.W, L.H, p.x, p.y, w, h, s)
        end
        if not changed then break end
    end
    return pos
end

local function area(s) return s.iw * s.ih end
local function tie(a, b)
    if tostring(a.ft) ~= tostring(b.ft) then return tostring(a.ft) < tostring(b.ft) end
    return tostring(a.ids[1]) < tostring(b.ids[1])
end
PK.ORDERS = {
    area = function(a, b)
        if area(a) ~= area(b) then return area(a) > area(b) end
        local ma, mb = math.max(a.iw, a.ih), math.max(b.iw, b.ih)
        if ma ~= mb then return ma > mb end
        return tie(a, b)
    end,
    small = function(a, b)
        if area(a) ~= area(b) then return area(a) < area(b) end
        return tie(a, b)
    end,
    tall = function(a, b)
        local ha, hb = math.max(a.iw, a.ih), math.max(b.iw, b.ih)
        if ha ~= hb then return ha > hb end
        if area(a) ~= area(b) then return area(a) > area(b) end
        return tie(a, b)
    end,
    wide = function(a, b)
        if a.iw ~= b.iw then return a.iw > b.iw end
        if area(a) ~= area(b) then return area(a) > area(b) end
        return tie(a, b)
    end,
    now = function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        if a.x ~= b.x then return a.x < b.x end
        return tie(a, b)
    end,
    category = function(a, b)
        if a.cat ~= b.cat then return tostring(a.cat) < tostring(b.cat) end
        if area(a) ~= area(b) then return area(a) > area(b) end
        return tie(a, b)
    end,
    heavy = function(a, b)
        if math.abs((a.weight or 0) - (b.weight or 0)) > 0.0001 then return (a.weight or 0) > (b.weight or 0) end
        if area(a) ~= area(b) then return area(a) > area(b) end
        return tie(a, b)
    end,
}
local MODE_ORDERS = {
    compact = { "area", "tall", "wide", "now" },
    large = { "area" }, small = { "small" }, category = { "category" }, heavy = { "heavy" },
}

-- the stacks of one grid that may move
local function movables(L)
    local list = {}
    for _, s in ipairs(L.stacks) do if not s.fixed and not s.stale then list[#list + 1] = s end end
    return list
end

local function samePos(L, pos)
    for _, s in ipairs(L.stacks) do
        local p = pos[s]
        if p and (p.x ~= s.x or p.y ~= s.y or p.rot ~= s.rot) then return false end
    end
    return true
end

-- the best positions for one grid in this mode -> pos, triedOrders
function PK.packGrid(L, mode, rotateOK, up)
    if mode == "preserve" then return nudge(L, up), 1 end
    local names = MODE_ORDERS[mode] or MODE_ORDERS.compact
    local t0 = TIF.now()
    local bestPos, bestScore, tried = nil, nil, 0
    for i, name in ipairs(names) do
        if i > 1 and TIF.now() - t0 > PK.BUDGET_MS then break end
        local order = movables(L)
        table.sort(order, PK.ORDERS[name])
        local pos = packOrder(L, order, rotateOK, up)
        tried = tried + 1
        if pos then
            for _, s in ipairs(L.stacks) do if not pos[s] then pos[s] = { x = s.x, y = s.y, rot = s.rot } end end
            local sc = PK.score(L, pos)
            if not bestScore or better(sc, bestScore) then bestPos, bestScore = pos, sc end
        end
    end
    return bestPos, tried
end

-- types in this grid that sit in more stacks than they need (Merge Stack)
local function mergeGroups(L)
    local by = {}
    for _, s in ipairs(L.stacks) do
        if s.front and not s.stale and s.ft then
            local g = by[s.ft]
            if not g then g = { ft = s.ft, stacks = {}, n = 0, fixed = false }; by[s.ft] = g end
            g.stacks[#g.stacks + 1] = s
            g.n = g.n + s.n
            if s.fixed then g.fixed = true end
        end
    end
    local out = {}
    for _, g in pairs(by) do
        if #g.stacks > 1 and not g.fixed then
            local mx = TIF.maxStack(g.stacks[1].front)
            local need = math.ceil(g.n / math.max(1, mx))
            if need < #g.stacks then
                g.max, g.need = mx, need
                out[#out + 1] = g
            end
        end
    end
    table.sort(out, function(a, b) return tostring(a.ft) < tostring(b.ft) end)
    return out
end

-- ------------------------------------------------------------------ plan
-- PK.plan(entry, playerNum, mode) -> plan { mode, entry, grids = { g }, moved, merges, err, worse, same }
-- g = { L, pos, moves = { { s, x, y, rot } }, before, after, merges }
function PK.whyNot(e)
    if not TIF.sv("AllowAutoPacking") then return "AdminOff" end
    if not e then return "NoSource" end
    if e.kind == "floor" then return "Floor" end
    if e.unsearched then return "Unsearched" end
    if not (e.carried or e.reach) then return "Far" end
    if TIF.Queue.running then return "Busy" end
    return nil
end

function PK.plan(e, playerNum, mode)
    mode = mode or "compact"
    local plan = { mode = mode, entry = e, grids = {}, moved = 0, merges = 0 }
    local why = PK.whyNot(e)
    if why then plan.err = why; return plan end
    local lay, lwhy = PK.layout(e.c, playerNum)
    if not lay then plan.err = (lwhy == "noGrid") and "NoGrid" or (lwhy == "noTetris" and "NoTetris" or "ReadFail"); return plan end
    plan.layout = lay
    local rotateOK = TIF.get("rotateToFit") ~= false
    local up = gravityOn()
    local worse, any = false, false
    for _, L in ipairs(lay.grids) do
        local g = { L = L, moves = {}, merges = {} }
        g.before = PK.score(L)
        if L.floor or L.prox then g.skip = "Floor"
        elseif L.unsearched then g.skip = "Unsearched"
        elseif L.stale then g.skip = "Stale"
        else
            local okApi, missing = PK.api(L.grid)
            if not okApi then
                g.skip = "Api"
                TIF.logOnce("pk:api:" .. tostring(missing), "Pack", "this Inventory Tetris has no ItemGrid:%s -- Auto Packing is off", tostring(missing))
            end
        end
        if not g.skip then
            if mode == "merge" then
                g.merges = mergeGroups(L)
                for _, m in ipairs(g.merges) do plan.merges = plan.merges + (#m.stacks - m.need) end
                g.after = g.before
                if #g.merges > 0 then any = true end
            elseif #movables(L) > 0 then
                local pos = PK.packGrid(L, mode, rotateOK, up)
                if not pos then
                    g.skip = "NoFit"
                else
                    g.after = PK.score(L, pos)
                    if samePos(L, pos) then
                        g.same = true
                    elseif better(g.before, g.after) then
                        -- the plan would leave less room in one piece than now
                        g.worse = true
                        worse = true
                        g.pos = pos
                    else
                        g.pos = pos
                    end
                    if g.pos then
                        for _, s in ipairs(L.stacks) do
                            local p = g.pos[s]
                            if p and (p.x ~= s.x or p.y ~= s.y or p.rot ~= s.rot) then
                                g.moves[#g.moves + 1] = { s = s, x = p.x, y = p.y, rot = p.rot }
                            end
                        end
                        if #g.moves > 0 then any = true end
                        plan.moved = plan.moved + #g.moves
                    end
                end
            else
                g.same = true
            end
        end
        g.after = g.after or g.before
        plan.grids[#plan.grids + 1] = g
    end
    plan.worse = worse
    if not any then
        local skip, usable = nil, false
        for _, g in ipairs(plan.grids) do
            if g.skip then skip = skip or g.skip else usable = true end
        end
        if #plan.grids == 0 then plan.err = "NoGrid"
        elseif usable or not skip then plan.err = (mode == "merge") and "NothingToMerge" or "AlreadyPacked"
        else plan.err = skip end
    end
    -- strict modes never make the layout worse; ordering modes (category /
    -- heavy) may, the preview says so
    if worse and mode ~= "category" and mode ~= "heavy" then
        for _, g in ipairs(plan.grids) do
            if g.worse then
                plan.moved = plan.moved - #g.moves
                g.moves, g.pos, g.skip = {}, nil, "Worse"
            end
        end
        plan.worse = false
        local left = 0
        for _, g in ipairs(plan.grids) do left = left + #g.moves end
        if left == 0 and not plan.err then plan.err = "Worse" end
    end
    TIF.log("Pack", "plan %s for %s: %d grid(s), %d stack(s) to move, %d merge(s)%s%s", mode, tostring(e.name),
        #plan.grids, plan.moved, plan.merges, plan.worse and ", WORSE (asked)" or "", plan.err and (" -- " .. plan.err) or "")
    return plan
end

-- ------------------------------------------------------------------ apply
local function setLockTime(grid, st)
    if not (isClient and isClient()) then return end
    local inv = grid.inventory
    for id in pairs(st.itemIDs or {}) do
        local it = inv and call(inv, "getItemWithID", id)
        local md = it and call(it, "getModData")
        if type(md) == "table" then md.tetrisLockTime = TIF.now() + 400 end
    end
end

local function stillAsPlanned(g)
    local grid = g.L.grid
    for _, mv in ipairs(g.moves) do
        local st = mv.s.ref
        if not grid:containsStack(st) then return false end
        if (tonumber(st.x) or -1) ~= mv.s.x or (tonumber(st.y) or -1) ~= mv.s.y or (st.isRotated == true) ~= mv.s.rot then return false end
    end
    return true
end

-- -> moved stacks, failed stacks
local function applyGrid(g)
    local grid = g.L.grid
    local TC = TetrisClient
    local was = TC and TC.suppressSync
    if TC then TC.suppressSync = true end
    local pending, lifted = {}, {}
    for _, mv in ipairs(g.moves) do pending[#pending + 1] = mv end
    local direct = 0
    local ok, err = pcall(function()
        -- 1. Tetris' own drag move for every stack whose new place is free already
        local progress = true
        while progress and #pending > 0 do
            progress = false
            local rest = {}
            for _, mv in ipairs(pending) do
                if grid:moveStack(mv.s.ref, mv.x, mv.y, mv.rot) then
                    direct = direct + 1
                    progress = true
                else
                    rest[#rest + 1] = mv
                end
            end
            pending = rest
        end
        -- 2. the rest block each other (they swap places): lift them all, put them down
        for _, mv in ipairs(pending) do
            grid:_removeStack(mv.s.ref)
            lifted[#lifted + 1] = mv
        end
        for _, mv in ipairs(lifted) do
            grid:_insertStack_premade(mv.s.ref, mv.x, mv.y, mv.rot)
            mv.down = true
            setLockTime(grid, mv.s.ref)
        end
    end)
    if TC then TC.suppressSync = was end
    if not ok then
        TIF.log("Pack", "applying a layout FAILED (%s) -- stacks put back", tostring(err))
        for _, mv in ipairs(lifted) do
            if not mv.down and not grid:containsStack(mv.s.ref) then
                pcall(grid._insertStack_premade, grid, mv.s.ref, mv.s.x, mv.s.y, mv.s.rot)
            end
        end
    end
    -- check every stack is where planned
    local bad = 0
    for _, mv in ipairs(g.moves) do
        local st = mv.s.ref
        if not (grid:containsStack(st) and tonumber(st.x) == mv.x and tonumber(st.y) == mv.y and (st.isRotated == true) == mv.rot) then bad = bad + 1 end
    end
    pcall(function() grid:_sendModData() end)
    TIF.debug("Pack", "grid %d: %d moved with Tetris' drag move, %d lifted and put down, %d not where planned",
        g.L.idx or 0, direct, #lifted, bad)
    return #g.moves - bad, bad
end

local function mergeGrid(g)
    local grid = g.L.grid
    if type(grid.gatherSameItems) ~= "function" then
        TIF.logOnce("pk:gather", "Pack", "this Inventory Tetris has no ItemGrid:gatherSameItems -- Merge Stack is off")
        return 0, #g.merges
    end
    local done, failed = 0, 0
    for _, m in ipairs(g.merges) do
        -- into the fullest stack (Tetris takes from the smallest first)
        local into = m.stacks[1]
        for _, s in ipairs(m.stacks) do if s.n > into.n then into = s end end
        local before = 0
        for _, s in ipairs(m.stacks) do if grid:containsStack(s.ref) then before = before + 1 end end
        local ok, err = pcall(grid.gatherSameItems, grid, into.ref)
        if ok then
            local after = 0
            for _, s in ipairs(m.stacks) do if grid:containsStack(s.ref) then after = after + 1 end end
            done = done + math.max(0, before - after)
        else
            failed = failed + 1
            TIF.logOnce("pk:gatherfail", "Pack", "merging stacks FAILED: %s", tostring(err))
        end
    end
    return done, failed
end

-- -> ok, why, result { moved, bad, merged }
function PK.apply(plan)
    if not plan or plan.err then return false, plan and plan.err or "NoPlan" end
    if TIF.Queue.running then return false, "Busy" end
    local r = { moved = 0, bad = 0, merged = 0, grids = 0 }
    for _, g in ipairs(plan.grids) do
        if plan.mode == "merge" and #g.merges > 0 then
            local d, f = mergeGrid(g)
            r.merged, r.bad = r.merged + d, r.bad + f
            r.grids = r.grids + 1
        elseif #g.moves > 0 then
            if not stillAsPlanned(g) then
                TIF.log("Pack", "%s changed since the plan -- nothing moved, plan again", tostring(plan.entry and plan.entry.name))
                return false, "Changed", r
            end
            local m, b = applyGrid(g)
            r.moved, r.bad = r.moved + m, r.bad + b
            r.grids = r.grids + 1
        end
    end
    PK.gen = PK.gen + 1
    TIF.log("Pack", "%s packed (%s): %d stack(s) moved, %d merged away, %d not as planned", tostring(plan.entry and plan.entry.name),
        plan.mode, r.moved, r.merged, r.bad)
    if TIF.Scan and TIF.Scan.dirty then TIF.Scan.dirty("packed", 100) end
    return r.bad == 0, (r.bad > 0) and "NotAsPlanned" or nil, r
end

-- ------------------------------------------------------------------ space finder
-- where could this item go in that container's grid?
-- -> { kind = "stack" | "spot" | "afterPack", gi, x, y, rot, w, h } or nil, why
function PK.findSpot(lay, item, playerNum)
    if not lay then return nil, "NoGrid" end
    local cg = lay.cg
    if cg and cg.isItemAllowed then
        local ok, allowed = pcall(cg.isItemAllowed, cg, item)
        if ok and allowed == false then return nil, "NotAllowed" end
    end
    local S = req("InventoryTetris/Model/ItemStack")
    local own = call(item, "getContainer") == lay.container
    -- 1. a stack of the same type with room (costs no cell)
    if S and S.canAddItem then
        for gi, L in ipairs(lay.grids) do
            if not L.unsearched and not L.prox then
                for _, s in ipairs(L.stacks) do
                    local mine = S.containsItem and S.containsItem(s.ref, item)
                    if not mine and s.n > 0 then
                        local ok, can = pcall(S.canAddItem, s.ref, item)
                        if ok and can then
                            local w, h = dims(s, s.rot)
                            return { kind = "stack", gi = gi, x = s.x, y = s.y, w = w, h = h, rot = s.rot, s = s }
                        end
                    end
                end
            end
        end
    end
    -- 2. a free place (both turns, like Tetris)
    local iw, ih = TIF.itemSize(item)
    local up = gravityOn()
    for gi, L in ipairs(lay.grids) do
        if not L.unsearched and not L.prox and not L.floor then
            local o = PK.occupancy(L)
            if own then
                for _, s in ipairs(L.stacks) do
                    if S and S.containsItem and S.containsItem(s.ref, item) and s.n <= 1 then
                        local w, h = dims(s, s.rot)
                        mark(o, L.W, L.H, s.x, s.y, w, h, nil)
                    end
                end
            end
            local best
            for _, r in ipairs({ false, true }) do
                local w, h = r and ih or iw, r and iw or ih
                if not (r and iw == ih) then
                    local x, y = firstPlace(o, L.W, L.H, w, h, up)
                    if x and (not best or earlier(up, x, y, best.x, best.y)) then best = { kind = "spot", gi = gi, x = x, y = y, rot = r, w = w, h = h } end
                end
            end
            if best then return best end
        end
    end
    -- 3. only after Auto Packing (Compact) that grid
    for gi, L in ipairs(lay.grids) do
        if not L.unsearched and not L.prox and not L.floor and not L.stale then
            local free = PK.score(L).free
            if free >= iw * ih then
                local ghost = { iw = iw, ih = ih, rot = false, x = 0, y = 0, ids = { "ghost" }, ft = "~", n = 1, cat = "", weight = 0 }
                local copy = { W = L.W, H = L.H, stacks = {} }
                for _, s in ipairs(L.stacks) do copy.stacks[#copy.stacks + 1] = s end
                copy.stacks[#copy.stacks + 1] = ghost
                local order = movables(copy)
                table.sort(order, PK.ORDERS.area)
                local pos = packOrder(copy, order, true, up)
                if pos and pos[ghost] then
                    local p = pos[ghost]
                    return { kind = "afterPack", gi = gi, x = p.x, y = p.y, rot = p.rot, w = p.w, h = p.h }
                end
            end
        end
    end
    return nil, "NoRoom"
end

-- every container found that could take the item, best first
-- -> list of { e, spot, why }   (why = no grid open / weight / no room)
function PK.spaceFor(item, player)
    local playerNum = tonumber(call(player, "getPlayerNum")) or 0
    local weight = tonumber(call(item, "getUnequippedWeight") or call(item, "getActualWeight")) or 0
    local here = call(item, "getContainer")
    local out = {}
    for _, e in ipairs(TIF.Scan.list or {}) do
        if e.c ~= here and e.kind ~= "floor" and not e.unsearched then
            local r = { e = e }
            if (e.cap or 0) > 0 and (e.weight or 0) + weight > (e.cap or 0) + 0.0001 then
                r.why = "Weight"
            else
                local lay, lwhy = PK.layout(e.c, playerNum)
                if not lay then
                    r.why = (lwhy == "noGrid") and "NoGridOpen" or "NoTetris"
                    -- cells only as an estimate from the scan
                    if e.cells and e.cells > 0 then r.est = (e.cells - (e.used or 0)) >= (TIF.itemSize(item)) end
                else
                    r.spot, r.why = PK.findSpot(lay, item, playerNum)
                end
            end
            out[#out + 1] = r
        end
    end
    local rank = { stack = 1, spot = 2, afterPack = 3 }
    table.sort(out, function(a, b)
        local ra = a.spot and rank[a.spot.kind] or (a.why == "NoGridOpen" and 4 or 9)
        local rb = b.spot and rank[b.spot.kind] or (b.why == "NoGridOpen" and 4 or 9)
        if ra ~= rb then return ra < rb end
        if (a.e.carried and 1 or 0) ~= (b.e.carried and 1 or 0) then return a.e.carried == true end
        return (a.e.dist or 0) < (b.e.dist or 0)
    end)
    local fits = 0
    for _, r in ipairs(out) do if r.spot then fits = fits + 1 end end
    TIF.log("Space", "space for %s: %d container(s) checked, %d can take it", tostring(call(item, "getFullType")), #out, fits)
    return out
end

return PK
