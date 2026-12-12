--[[
    HARMONIE - TETRIS IS FUN: the Tetris compatibility layer.

    Read from Inventory Tetris 42.20's own source (owner's zip, Workshop
    3775513231, NOT in the repo):
      * ItemContainerGrid.FindInstance(inv, playerNum) -- the grid Tetris
        already has for a container (inventory page / loot page / cache);
        CreateTemp(inv, playerNum) -- a throw-away one (one per player);
        GetOrCreate is what its transfer check (ISInventoryTransferAction
        :isValid) uses, so asking canAddItem through it is what the move
        itself will be judged by.
      * containerGrid.grids / .secondaryGrids[target] = ItemGrid; an ItemGrid
        has width / height and getStacks() -> { x, y, isRotated, itemType,
        count, itemIDs }; ItemStack.getFrontItem(stack, inv).
      * Stacks are of ONE FullType (ItemStack.isSameType) up to
        TetrisItemData.getMaxStackSize(item).
      * ItemGrid:isUnsearched(playerNum): Tetris' "search the container"
        rule -- TIF never shows what an unsearched container holds.
    TIF only READS these: it never writes gridContainers / stacks and never
    calls an insert / remove. Every call is pcall'd; a missing piece turns
    only its own feature off (logged once).
]]--

require "HARMONIE_TIF/TIF_Meta"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.Tetris = TIF.Tetris or {}
local TT = TIF.Tetris

local mods = {}
local function req(name)
    if mods[name] == nil then
        local ok, m = pcall(require, name)
        mods[name] = (ok and type(m) == "table") and m or false
        if not mods[name] then TIF.logOnce("tt:" .. name, "Tetris", "%s not available -- its part of TIF is off", name) end
    end
    return mods[name] or nil
end
function TT.on()
    return TIF.tetrisOn() and req("InventoryTetris/Model/ItemContainerGrid") ~= nil
end

-- the grid Tetris ALREADY has for this container (inventory / loot page,
-- its cache); with create = true the one its transfer check would use
-- (GetOrCreate). Never a temporary grid for a container nobody opened:
-- building one makes Tetris lay out and save that container's items.
function TT.grid(container, playerNum, create)
    if not container or not TT.on() then return nil end
    local G = req("InventoryTetris/Model/ItemContainerGrid")
    local ok, g = pcall(function()
        local found = G.FindInstance and G.FindInstance(container, playerNum)
        if found then return found end
        if create and G.GetOrCreate then return G.GetOrCreate(container, playerNum) end
        return nil
    end)
    if ok then return g end
    TIF.logOnce("tt:gridfail", "Tetris", "getting a container grid FAILED: %s", tostring(g))
    return nil
end

local function eachGrid(cg, f)
    for _, grid in ipairs(cg.grids or {}) do f(grid) end
    for _, list in pairs(cg.secondaryGrids or {}) do
        for _, grid in ipairs(list) do f(grid) end
    end
end

-- cells / stacks / search state of a container:
-- { cells, used, unsearched, stacks = { [fullType] = { n = items, stacks = k, free = room in those stacks } } }
function TT.info(container, playerNum)
    local out = { cells = 0, used = 0, unsearched = false, stacks = {}, ok = false }
    local cg = TT.grid(container, playerNum, false)
    if not cg then return out end
    local S = req("InventoryTetris/Model/ItemStack")
    local ok, err = pcall(function()
        eachGrid(cg, function(grid)
            out.cells = out.cells + (tonumber(grid.width) or 0) * (tonumber(grid.height) or 0)
            if grid.isUnsearched and grid:isUnsearched(playerNum) then out.unsearched = true end
            local stacks = grid.getStacks and grid:getStacks() or {}
            for _, st in ipairs(stacks) do
                local item = S and S.getFrontItem and S.getFrontItem(st, grid.inventory or container)
                local w, h = 1, 1
                if item then
                    w, h = TIF.itemSize(item)
                    if st.isRotated then w, h = h, w end
                end
                out.used = out.used + w * h
                local ft = st.itemType or (item and call(item, "getFullType"))
                if ft then
                    local e = out.stacks[ft]
                    if not e then e = { n = 0, stacks = 0, free = 0 }; out.stacks[ft] = e end
                    local count = tonumber(st.count) or 0
                    e.n = e.n + count
                    e.stacks = e.stacks + 1
                    local mx = item and TIF.maxStack(item) or 1
                    if mx > count then e.free = e.free + (mx - count) end
                end
            end
        end)
    end)
    if not ok then
        TIF.logOnce("tt:info", "Tetris", "reading a container's grid FAILED (shown without cells): %s", tostring(err))
        return out
    end
    out.ok = true
    return out
end

-- would Tetris (and the container's own rules) take this item right now?
-- nil = unknown (no Tetris): the game's own transfer check decides
function TT.canAdd(container, item, playerNum)
    local cg = TT.grid(container, playerNum, true)
    if not cg or not cg.canAddItem then return nil end
    local ok, r = pcall(cg.canAddItem, cg, item)
    if ok then return r == true end
    TIF.logOnce("tt:canadd", "Tetris", "canAddItem FAILED: %s", tostring(r))
    return nil
end

-- is the container one the player still has to search (Tetris rule)?
-- With no grid built yet it is read from the container's saved Tetris
-- data WITHOUT writing anything: modData.gridContainers[type][index]
-- .searchLog[<the player's TetrisUUID>].
function TT.unsearchedSaved(container, playerNum)
    local tv = SandboxVars and SandboxVars.InventoryTetris
    if not tv or not tv.EnableSearch then return false end
    if call(container, "getType") == "floor" then return false end
    local parent = call(container, "getParent")
    if instanceof(parent, "IsoDeadBody") and tonumber(tv.SearchBodies) == 1 then return false end
    if call(container, "getContainingItem") then return false end
    local player = getSpecificPlayer and getSpecificPlayer(playerNum)
    local pmd = player and call(player, "getModData")
    local uuid = type(pmd) == "table" and pmd.TetrisUUID or nil
    if not uuid then return true end
    if instanceof(parent, "VehiclePart") then parent = call(parent, "getVehicle") end
    local md = parent and call(parent, "getModData")
    local gc = type(md) == "table" and md.gridContainers or nil
    if type(gc) ~= "table" then return true end
    local entry = gc[tostring(call(container, "getType") or "")]
    local function searchedIn(e)
        if type(e) ~= "table" then return false end
        if type(e.searchLog) == "table" and e.searchLog[uuid] then return true end
        for _, g in pairs(e) do
            if type(g) == "table" and type(g.searchLog) == "table" and g.searchLog[uuid] then return true end
        end
        return false
    end
    if entry ~= nil then return not searchedIn(entry) end
    for _, e in pairs(gc) do if searchedIn(e) then return false end end
    return true
end

function TT.unsearched(container, playerNum)
    local cg = TT.grid(container, playerNum, false)
    if not cg then return TT.on() and TT.unsearchedSaved(container, playerNum) or false end
    local ok, r = pcall(function()
        local any = false
        eachGrid(cg, function(grid)
            if grid.isUnsearched and grid:isUnsearched(playerNum) then any = true end
        end)
        return any
    end)
    return ok and r == true
end

return TT
