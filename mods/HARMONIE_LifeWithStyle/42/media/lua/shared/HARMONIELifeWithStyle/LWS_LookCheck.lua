--[[
    HARMONIE - Life With Style 1.8.0: our costume pieces wear the vanilla models.

    A piece with `like` (LWS_Data.lua: the gift box's costumes, the Santa suit)
    names a vanilla item. Its two item scripts (<id>, <id>_Over) say NOTHING
    about a clothing model, on purpose: the game keeps one item type per model
    (the last script loaded wins) and would dress its zombies -- police, doctors
    -- in OUR protect-nothing piece. Here the model the game loaded for the
    vanilla item is put on our scripts (setClothingItemAsset): the picture is
    the vanilla one, the zombies keep their real clothes.
    Run at boot and again when a world starts (the scripts may be loaded again
    when a server's mods are); the server runs it before it makes a piece.
]]
LWS = LWS or {}
local K = {}
LWS.LookCheck = K

local function log(fmt, ...) LWS.log("LookCheck", fmt, ...) end

local function assetOf(script)
    if not script or not script.getClothingItemAsset then return nil end
    local ok, a = pcall(function() return script:getClothingItemAsset() end)
    return ok and a or nil
end

K.last = nil
function K.run(why)
    local sm = (ScriptManager and ScriptManager.instance) or (getScriptManager and getScriptManager())
    if not sm or not sm.FindItem then log("no ScriptManager:FindItem -- looks not set"); return end
    local set, had, bad, badList = 0, 0, 0, {}
    for _, c in ipairs(LWS.CATALOG) do
        if c.like then
            local want = assetOf(sm:FindItem(c.like))
            for _, suffix in ipairs({ "", "_Over" }) do
                local full = LWS.MODULE .. "." .. c.id .. suffix
                local script = sm:FindItem(full)
                if not script or not want or not script.setClothingItemAsset then
                    bad = bad + 1
                    badList[#badList + 1] = full .. (script and (want and " (no setter)" or (" (no model on " .. c.like .. ")")) or " (no item script)")
                elseif assetOf(script) == want then
                    had = had + 1
                else
                    local ok = pcall(function() script:setClothingItemAsset(want) end)
                    if ok and assetOf(script) ~= nil then set = set + 1
                    else bad = bad + 1; badList[#badList + 1] = full .. " (could not set)" end
                end
            end
        end
    end
    local line = string.format("vanilla models on our pieces: %d set now, %d already there, %d wrong%s", set, had, bad,
        bad > 0 and (": " .. table.concat(badList, ", ")) or "")
    if set > 0 or bad > 0 or not K.last then
        if line ~= K.last then log("%s (%s)", line, tostring(why)) end
        K.last = line
    end
    return set, had, bad
end

-- before one piece is made (LWS_Server ensure): is its model there?
function K.ready(fullType)
    local id, over = LWS.parseType(fullType)
    local c = id and LWS.PIECE[id]
    if not c or not c.like then return end
    local sm = (ScriptManager and ScriptManager.instance) or (getScriptManager and getScriptManager())
    if sm and sm.FindItem and assetOf(sm:FindItem(fullType)) == nil then K.run("before making " .. tostring(fullType)) end
end

if Events then
    for _, ev in ipairs({ "OnGameBoot", "OnInitWorld", "OnGameStart", "OnServerStarted" }) do
        if Events[ev] then Events[ev].Add(function() K.run(ev) end) end
    end
end

return K
