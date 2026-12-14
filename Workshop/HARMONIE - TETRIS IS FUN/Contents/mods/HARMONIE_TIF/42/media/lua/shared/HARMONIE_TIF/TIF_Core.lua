--[[
    HARMONIE - TETRIS IS FUN (TIF)  --  core: logging, texts, sandbox, the
    player's own settings.

    Owner 2026-12-12 (design document "HARMONIE - TETRIS IS FUN"): a mod of
    its own, on top of Inventory Tetris, that makes moving / finding /
    storing items quicker WITHOUT breaking Tetris' rules (space, weight,
    item size, bag shapes). "Less sorting. More surviving."

    Every heavy step (scan, search, sort, planning) runs on the client and
    only while the window is open; an item really moves only through the
    game's own ISInventoryTransferAction, which Inventory Tetris checks
    (grid space) and the server checks (MP) -- TIF never writes Tetris'
    grid data and never makes or deletes an item.

    Logs: [HARMONIE_TIF][tag] ... (console.txt).
]]--

HARMONIE_TIF = HARMONIE_TIF or {}
local TIF = HARMONIE_TIF
if TIF.coreLoaded then return TIF end
TIF.coreLoaded = true
TIF.VERSION = "1.3.0"
TIF.NS = "HARMONIE_TIF"          -- sandbox namespace
TIF.SETTINGS_FILE = "HARMONIE_TIF_Settings.txt"

-- ------------------------------------------------------------------ logging
function TIF.log(tag, fmt, ...)
    local ok, s = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_TIF][" .. tostring(tag) .. "] " .. (ok and s or tostring(fmt)))
end
local once = {}
function TIF.logOnce(key, tag, fmt, ...)
    if once[key] then return end
    once[key] = true
    TIF.log(tag, fmt, ...)
end
function TIF.debug(tag, fmt, ...)
    if TIF.sv("EnableDebugLog") then TIF.log(tag, fmt, ...) end
end

-- ------------------------------------------------------------------ helpers
-- a Java method called only when the object has it (a missing method is
-- logged by the game even inside pcall)
function TIF.call(o, m, ...)
    if o == nil then return nil end
    local okF, f = pcall(function() return o[m] end)
    if not okF or type(f) ~= "function" then return nil end
    local ok, v = pcall(f, o, ...)
    if ok then return v end
    return nil
end
function TIF.T(key, ...)
    if not getText then return key end
    local ok, s = pcall(getText, key, ...)
    if ok and s and s ~= key then return s end
    return key
end
function TIF.now()
    return getTimestampMs and getTimestampMs() or 0
end
function TIF.lower(s)
    local ok, r = pcall(string.lower, tostring(s or ""))
    return ok and r or tostring(s or "")
end
-- the characters of a string: in the game a Lua string is a Java string (a
-- Thai letter is ONE char, s:byte gives its code point); plain Lua sees UTF-8
-- bytes. Both are handled, so a cut never splits a letter.
function TIF.chars(s)
    s = tostring(s or "")
    local out, i, n = {}, 1, #s
    while i <= n do
        local b = s:byte(i) or 0
        local len = 1
        if b < 256 then
            if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
        end
        out[#out + 1] = s:sub(i, i + len - 1)
        i = i + len
    end
    return out
end
-- the code point of one character from TIF.chars
local function codeOf(ch)
    local b1 = ch:byte(1) or 0
    if #ch == 1 then return b1 end
    local b2, b3, b4 = ch:byte(2) or 0, ch:byte(3) or 0, ch:byte(4) or 0
    if #ch == 2 then return (b1 - 0xC0) * 64 + (b2 - 0x80) end
    if #ch == 3 then return (b1 - 0xE0) * 4096 + (b2 - 0x80) * 64 + (b3 - 0x80) end
    return (b1 - 0xF0) * 262144 + (b2 - 0x80) * 4096 + (b3 - 0x80) * 64 + (b4 - 0x80)
end
-- Thai: above / below vowels and tone marks stay on their letter, the
-- leading vowels (เ แ โ ใ ไ) go with the next letter -- a line is never cut
-- between them
local function isMark(c) return c == 0x0E31 or (c >= 0x0E34 and c <= 0x0E3A) or (c >= 0x0E47 and c <= 0x0E4E) end
local function isLead(c) return c >= 0x0E40 and c <= 0x0E44 end
function TIF.clusters(s)
    local out, pendingLead = {}, nil
    for _, ch in ipairs(TIF.chars(s)) do
        local c = codeOf(ch)
        if isMark(c) and #out > 0 and not pendingLead then
            out[#out] = out[#out] .. ch
        elseif isLead(c) then
            pendingLead = (pendingLead or "") .. ch
        else
            out[#out + 1] = (pendingLead or "") .. ch
            pendingLead = nil
        end
    end
    if pendingLead then out[#out + 1] = pendingLead end
    return out
end
function TIF.trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- ------------------------------------------------------------------ sandbox
-- the admin's ceiling (SandboxVars.HARMONIE_TIF); defaults = sandbox-options.txt
TIF.SV_DEFAULTS = {
    EnableTIF = true,
    MaxScanRadius = 8,
    MaxScannedContainers = 100,
    AllowQuickStackNearby = true,
    AllowAutoWalk = false,
    AllowCorpseScanning = true,
    AllowVehicleScanning = true,
    AllowNestedContainerScanning = true,
    MaxNestedDepth = 2,
    AllowAutoPacking = true,
    AllowSmartRouting = true,
    AllowDrainableRefill = true,
    RespectSafehousePermissions = true,
    EnableSharedContainerLabels = false,
    EnableDebugLog = false,
}
function TIF.sv(key)
    local t = SandboxVars and SandboxVars[TIF.NS]
    local v = t and t[key]
    if v == nil then return TIF.SV_DEFAULTS[key] end
    return v
end
function TIF.svNum(key, lo, hi)
    local v = tonumber(TIF.sv(key)) or tonumber(TIF.SV_DEFAULTS[key]) or 0
    if lo and v < lo then v = lo end
    if hi and v > hi then v = hi end
    return v
end

-- ------------------------------------------------------------------ settings
-- the player's own choices (this computer): Zomboid/Lua/HARMONIE_TIF_Settings.txt
TIF.DEFAULTS = {
    -- interface
    mode = "compact",          -- mini | compact | expanded
    showNames = true,
    showCounts = true,
    tierColours = true,
    rememberPos = true,
    rememberEnds = true,
    iconSize = 24,
    hotkey = true,
    vanillaButton = true,
    barButtons = true,         -- TIF buttons in the game's bar under the inventory / loot windows (1.3.0)
    -- what the scanner looks at
    scanInv = true, scanWorn = true, scanHeld = true, scanBoxes = true,
    scanFridges = true, scanFloor = true, scanVehicles = true,
    scanZombieCorpses = false, scanPlayerCorpses = false, scanNested = false,
    range = 2,                 -- 2 / 4 / 6 / 8 tiles (capped by the sandbox)
    -- behaviour
    fillStackOnly = false,
    protectFavorite = true,
    protectLegendary = true,
    protectFreshFood = false,
    protectKeys = true,
    stopOnWalk = true,
    stopOnCombat = true,
    autoWalk = false,          -- only with sandbox AllowAutoWalk
    showWhy = true,
    previewOver = 10,          -- ask first when a move has more items than this (0 = always, -1 = never)
    packMode = "compact",      -- Auto Packing: compact | large | small | category | heavy | merge | preserve (1.1.0)
    rotateToFit = true,        -- Auto Packing / Space Finder may turn items
    refillFluids = true,       -- Smart Refill also pours fluid containers (same single fluid)
    routeFallback = true,      -- Smart Routing: an item no rule takes goes to the nearest box holding its type (1.2.0)
    stockSort = "name",        -- Stock view: name | count
    sortBy = "distance",
    sortDesc = false,
    -- window
    x = -1, y = -1, w = 560, h = 430,
    pinned = false,
}
TIF.RANGES = { 2, 4, 6, 8 }
TIF.settings = TIF.settings or {}

local function parseValue(def, raw)
    if type(def) == "boolean" then return raw == "1" or raw == "true" end
    if type(def) == "number" then return tonumber(raw) or def end
    return raw
end
function TIF.loadSettings()
    local s = {}
    for k, v in pairs(TIF.DEFAULTS) do s[k] = v end
    local n = 0
    pcall(function()
        local r = getFileReader and getFileReader(TIF.SETTINGS_FILE, false)
        if not r then return end
        local line = r:readLine()
        while line do
            local k, v = tostring(line):match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
            if k and TIF.DEFAULTS[k] ~= nil then s[k] = parseValue(TIF.DEFAULTS[k], v); n = n + 1 end
            line = r:readLine()
        end
        r:close()
    end)
    TIF.settings = s
    TIF.log("Settings", "loaded %d saved setting(s) from Zomboid/Lua/%s", n, TIF.SETTINGS_FILE)
    return s
end
function TIF.saveSettings()
    local ok, err = pcall(function()
        local w = getFileWriter and getFileWriter(TIF.SETTINGS_FILE, true, false)
        if not w then return end
        local keys = {}
        for k in pairs(TIF.DEFAULTS) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            local v = TIF.settings[k]
            if type(v) == "boolean" then v = v and "1" or "0" end
            w:write(k .. "=" .. tostring(v) .. "\n")
        end
        w:close()
    end)
    if not ok then TIF.logOnce("savefail", "Settings", "saving the settings FAILED: %s", tostring(err)) end
end
function TIF.get(key)
    local v = TIF.settings[key]
    if v == nil then v = TIF.DEFAULTS[key] end
    return v
end
function TIF.set(key, value)
    if TIF.DEFAULTS[key] == nil then return end
    if TIF.settings[key] == value then return end
    TIF.settings[key] = value
    TIF.saveSettings()
    TIF.log("Settings", "%s = %s", key, tostring(value))
end

-- the scan radius in tiles: the player's choice capped by the sandbox
function TIF.radius()
    local r = tonumber(TIF.get("range")) or 2
    return math.max(1, math.min(r, TIF.svNum("MaxScanRadius", 1, 8)))
end

-- a source the player turned on AND the admin allows
function TIF.sourceOn(key)
    if not TIF.get(key) then return false end
    if key == "scanVehicles" then return TIF.sv("AllowVehicleScanning") == true end
    if key == "scanZombieCorpses" or key == "scanPlayerCorpses" then return TIF.sv("AllowCorpseScanning") == true end
    if key == "scanNested" then return TIF.sv("AllowNestedContainerScanning") == true end
    return true
end

-- Inventory Tetris is the main dependency; TIF still runs without it (no
-- grid / stack data -- logged once)
function TIF.tetrisOn()
    local mods = getActivatedMods and getActivatedMods()
    local ok, on = pcall(function() return mods and mods:contains("INVENTORY_TETRIS") end)
    return ok and on == true
end

return TIF
