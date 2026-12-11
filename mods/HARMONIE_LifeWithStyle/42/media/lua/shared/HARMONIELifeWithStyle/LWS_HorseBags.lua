--[[
    HARMONIE - Life With Style : horse saddlebags hold very little (shared)

    LWS 1.5.6 (owner 2026-12-10: "the saddlebags must hold very little, and
    remember the server runs Inventory Tetris"). Horse Mod's saddlebags
    (HorseMod.HorseSaddlebags_*, 22 kinds) and the hidden world container that
    stands for them on the horse (HorseMod.HorseSaddlebagsContainer) hold 40.
    Every one of them gets the capacity LifeWithStyle.HorseBagCapacity
    (default 4; the bag and its world container stay equal -- Horse Mod checks
    that) by the item scripts' DoParam, at load, boot, world start and game
    start (the server's sandbox value is known by then). Nothing of Horse Mod is
    copied; only its script values are changed while it runs.

    Inventory Tetris (the owner's server): its grid for a container is the
    definition keyed "<container type>_<capacity>"; a key it does not know is
    calculated (about 2 cells per capacity point). So, on a player's game
    with Tetris loaded, each saddlebag kind gets its own small grid registered
    for its new key: one cell per capacity point, as square as it goes (4 =
    2 x 2). Logged once.
]]--

require "HARMONIELifeWithStyle/LWS_Core"

LWS.HorseBags = LWS.HorseBags or {}
local HB = LWS.HorseBags
local log = function(...) LWS.log("HorseBags", ...) end

HB.PREFIX = "HorseMod.HorseSaddlebags"
HB.DEFAULT = 4

function HB.capacity()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    local v = sv and tonumber(sv.HorseBagCapacity)
    if not v then return HB.DEFAULT end
    return math.max(1, math.min(40, math.floor(v)))
end

-- every saddlebag script (the bags and the hidden world container)
function HB.scripts()
    local out = {}
    local sm = getScriptManager and getScriptManager()
    local items
    if not sm or not pcall(function() items = sm:getAllItems() end) or not items then return out end
    for i = 0, items:size() - 1 do
        local si = items:get(i)
        local ok, name = pcall(function() return si:getFullName() end)
        if ok and name and tostring(name):sub(1, #HB.PREFIX) == HB.PREFIX then out[#out + 1] = { si = si, name = tostring(name) } end
    end
    return out
end

HB.applied = nil
function HB.apply(why)
    local cap = HB.capacity()
    local list = HB.scripts()
    if #list == 0 then return 0 end
    if HB.applied == cap then return 0 end
    local n, bad = 0, {}
    for _, e in ipairs(list) do
        if e.si.DoParam and pcall(e.si.DoParam, e.si, "Capacity = " .. tostring(cap)) then n = n + 1 else bad[#bad + 1] = e.name end
    end
    HB.applied = cap
    log("saddlebags hold %d (%s): %d script(s) changed%s", cap, tostring(why), n,
        #bad > 0 and (" -- NOT changed: " .. table.concat(bad, ", ")) or "")
    pcall(HB.tetris, why)
    return n
end

-- ------------------------------------------------------------ Inventory Tetris
local function gridFor(cap)
    local w = math.max(1, math.ceil(math.sqrt(cap)))
    local h = math.max(1, math.ceil(cap / w))
    return w, h
end

HB.tetrisDone = HB.tetrisDone or {}
function HB.tetris(why)
    if isServer and isServer() then return 0 end
    local CD = rawget(_G, "TetrisContainerData")
    if type(CD) ~= "table" or type(CD.registerContainerDefinitions) ~= "function" then
        LWS.logOnce("hb:notetris", "HorseBags", "Inventory Tetris container data not here -- saddlebag grids left to Tetris (%s)", tostring(why))
        return 0
    end
    local cap = HB.capacity()
    local w, h = gridFor(cap)
    local pack, keys = {}, {}
    for _, e in ipairs(HB.scripts()) do
        -- the container's type as the game names it (Tetris keys on it), else the short type
        local typ
        pcall(function()
            local it = instanceItem(e.name)
            local inv = it and it.getInventory and it:getInventory()
            typ = inv and inv:getType()
        end)
        typ = typ and tostring(typ) or e.name:match("%.(.+)$")
        local key = typ .. "_" .. tostring(cap)
        if not HB.tetrisDone[key] then
            HB.tetrisDone[key] = true
            pack[key] = { gridDefinitions = { { size = { width = w, height = h }, position = { x = 0, y = 0 } } } }
            keys[#keys + 1] = key
        end
    end
    if #keys == 0 then return 0 end
    local ok, err = pcall(CD.registerContainerDefinitions, pack)
    log("Inventory Tetris: %d saddlebag grid(s) of %d x %d %s (%s)", #keys, w, h, ok and "registered" or ("FAILED: " .. tostring(err)), tostring(why))
    return ok and #keys or 0
end

pcall(HB.apply, "load")
if Events then
    for _, ev in ipairs({ "OnGameBoot", "OnInitWorld", "OnGameStart", "OnServerStarted" }) do
        local name = ev
        if Events[name] then
            Events[name].Add(function()
                -- the sandbox value may have arrived since: apply again when it differs
                local okA, errA = pcall(HB.apply, name)
                if not okA then log("saddlebag capacity FAILED at %s: %s", name, tostring(errA)) end
                if name == "OnGameStart" then pcall(HB.tetris, name) end
            end)
        end
    end
end

return HB
