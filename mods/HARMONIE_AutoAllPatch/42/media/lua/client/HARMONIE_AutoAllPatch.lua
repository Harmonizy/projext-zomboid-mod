--[[
    HARMONIE - Auto All Patch (1.0.0, owner 2026-12-17: "Auto All must work even
    with zombies near and while taking damage").

    Auto All (Workshop 3777237134) ends a job in AutoAll.checkSafety when
    AutoAll.opt("stopZombie") or AutoAll.opt("stopDamage") is true (player
    tick boxes, on by default); its Muscle Manager asks the same keys
    (MuscleManager.opt, then AutoAll.opt). This patch answers false for those
    two keys while the sandbox switches below are on, so nothing else of the
    mod changes: movement keys, aiming, ESC and dying still stop a job.
    Sandbox (page HARMONIE_AutoAllPatch): IgnoreZombies, IgnoreDamage (both on).
    Our own code only -- none of Auto All's files are in this mod.
]]--

HARMONIE_AutoAllPatch = HARMONIE_AutoAllPatch or {}
local P = HARMONIE_AutoAllPatch

local function log(fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    print("[HARMONIE_AAPatch] " .. (ok and s or tostring(fmt)))
end

local function sv(name)
    local t = SandboxVars and SandboxVars.HARMONIE_AutoAllPatch
    if not t or t[name] == nil then return true end
    return t[name] == true
end

-- the keys this patch turns off -> the sandbox switch that decides
P.KEYS = { stopZombie = "IgnoreZombies", stopDamage = "IgnoreDamage" }
P.told = {}

local function wrapOpt(tbl, name)
    if type(tbl) ~= "table" or type(tbl.opt) ~= "function" or tbl.hmlPatched then return false end
    local orig = tbl.opt
    tbl.opt = function(key, ...)
        local sw = P.KEYS[key]
        if sw and sv(sw) then
            if not P.told[name .. key] then
                P.told[name .. key] = true
                log("%s.opt(%s) answered false (sandbox %s on) -- jobs do not stop for %s", name, key, sw, key == "stopZombie" and "zombies" or "damage")
            end
            return false
        end
        return orig(key, ...)
    end
    tbl.hmlPatched = true
    return true
end

function P.install(why)
    local a = wrapOpt(AutoAll, "AutoAll")
    local m = wrapOpt(MuscleManager, "MuscleManager")
    if a or m then
        log("installed (%s): AutoAll %s, MuscleManager %s; ignore zombies %s, ignore damage %s", tostring(why),
            tostring(a or (AutoAll and AutoAll.hmlPatched) or false), tostring(m or (MuscleManager and MuscleManager.hmlPatched) or false),
            tostring(sv("IgnoreZombies")), tostring(sv("IgnoreDamage")))
    elseif not AutoAll then
        log("Auto All is not loaded (%s) -- nothing to patch", tostring(why))
    end
end

P.install("load")
if Events then
    if Events.OnGameBoot then Events.OnGameBoot.Add(function() P.install("boot") end) end
    if Events.OnGameStart then Events.OnGameStart.Add(function() P.install("game start") end) end
end
