--[[
    HARMONIE - Life With Style 1.7.1: do our pieces look like the vanilla
    clothes they copy? A piece with `like` (LWS_Data.lua, the Santa suit)
    names a vanilla item; both item scripts must use the same ClothingItem.
    A different name would make the piece invisible, so at boot the vanilla
    one is written into our two scripts (<id>, <id>_Over) and logged.
]]
LWS = LWS or {}
local K = {}
LWS.LookCheck = K

local function log(fmt, ...) LWS.log("LookCheck", fmt, ...) end

local function clothingOf(script)
    if not script or not script.getClothingItem then return nil end
    local ok, ci = pcall(function() return script:getClothingItem() end)
    ci = ok and ci and tostring(ci) or ""
    return ci ~= "" and ci or nil
end

function K.run()
    local sm = (ScriptManager and ScriptManager.instance) or (getScriptManager and getScriptManager())
    if not sm or not sm.FindItem then log("no ScriptManager:FindItem -- looks not checked"); return end
    local good, fixed, bad = 0, 0, 0
    for _, c in ipairs(LWS.CATALOG) do
        if c.like then
            local want = clothingOf(sm:FindItem(c.like))
            for _, suffix in ipairs({ "", "_Over" }) do
                local full = LWS.MODULE .. "." .. c.id .. suffix
                local script = sm:FindItem(full)
                local have = clothingOf(script)
                if not script or not want then
                    bad = bad + 1
                    log("%s: %s", full, not script and "no item script" or ("vanilla item " .. c.like .. " has no clothing model"))
                elseif have == want then
                    good = good + 1
                else
                    local ok = script.DoParam and pcall(script.DoParam, script, "ClothingItem = " .. want)
                    if ok and clothingOf(script) == want then fixed = fixed + 1 else bad = bad + 1 end
                    log("%s: clothing model %s -> %s (%s)", full, tostring(have), want, ok and "written" or "could not write")
                end
            end
        end
    end
    log("pieces copied from vanilla clothes: %d right, %d corrected, %d wrong", good, fixed, bad)
    return good, fixed, bad
end

if Events and Events.OnGameBoot then Events.OnGameBoot.Add(K.run) end

return K
