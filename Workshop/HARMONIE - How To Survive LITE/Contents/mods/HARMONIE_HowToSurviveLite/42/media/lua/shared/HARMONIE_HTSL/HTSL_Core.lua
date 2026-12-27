--============================================================================
-- HARMONIE - How to Survive LITE: helpers (shared)
--
-- Owner 2026-12-26: gauges fill, illnesses last a fixed time, treatments take
-- hours off and cool down, relief stops a symptom (rules: HTSL_Engine.lua).
-- Keep it simple, treat with vanilla items.
--
--   HTSL_Data.lua    illnesses and medicines: a new one is a row there
--   HTSL_Engine.lua  the rules on plain tables (no game calls)
--   HTSL_Server.lua  SP / MP server: causes, effects, doses, sync
--   client/          moodles, Modern Status bars, right-click, guide window, icon, debug -- they only show
--============================================================================
HARMONIE_HTSL = HARMONIE_HTSL or {}
local H = HARMONIE_HTSL
H.VERSION = "0.8.3"
H.NET = "HARMONIE_HTSL"
H.KEY = "HARMONIE_HTSL"     -- player modData

local function side()
    if isServer and isServer() then return "server" end
    if isClient and isClient() then return "client" end
    return "SP"
end
function H.log(tag, fmt, ...)
    local ok, msg = pcall(string.format, tostring(fmt), ...)
    print("[HARMONIE_HTSL][" .. tostring(tag) .. "][" .. side() .. "] " .. (ok and msg or tostring(fmt)))
end
local seen = {}
function H.logOnce(key, tag, fmt, ...)
    if seen[key] then return end
    seen[key] = true
    H.log(tag, fmt, ...)
end

-- a Java method, tested first (calling a missing one is logged by the game)
function H.call(o, m, ...)
    if not o or not o[m] then return nil end
    local ok, v = pcall(o[m], o, ...)
    if ok then return v end
    return nil
end
function H.nameOf(p) return tostring(H.call(p, "getUsername") or "?") end
-- the same word for a player on the server and on every client
function H.idOf(p)
    local mp = (isClient and isClient()) or (isServer and isServer())
    return H.nameOf(p) .. "#" .. tostring(H.call(p, mp and "getOnlineID" or "getPlayerNum") or "")
end
function H.typeOf(item) return H.call(item, "getFullType") end
function H.T(key, ...)
    local ok, s = pcall(getText, key, ...)
    return ok and s or key
end
-- a bottle: litres for one use; empty or refilled with water = no medicine
H.SIP = 0.1
function H.unfit(item)
    if H.call(item, "isRotten") then return "rotten" end
    local fc = H.call(item, "getFluidContainer")
    if not fc then return nil end
    if (tonumber(H.call(fc, "getAmount")) or 0) < H.SIP * 0.9 then return "empty" end
    if tostring(H.call(H.call(fc, "getPrimaryFluid"), "getFluidTypeString") or ""):find("Water", 1, true) then return "empty" end
    return nil
end
-- true where the state is decided: single player or the MP server
function H.authority() return not (isClient and isClient()) end

-- keep in step with sandbox-options.txt
H.DEFAULTS = { Enabled = true, HealthFloor = 50, CauseSpeed = 100, IllnessTime = 100, TreatedAt = 50, TreatPower = 100, CooldownTime = 100, ReliefTime = 100, StatusRange = 3,
    CommonCold = true, Pneumonia = true, Tuberculosis = true, Aspergillosis = true, CorpseSickness = true, FoodPoisoning = true, Gastroenteritis = true, Dysentery = true,
    ToxinPoisoning = true, Trichinosis = true, Hypothermia = true, HeatStroke = true, WoundInfection = true, Cellulitis = true, Sepsis = true, Tetanus = true,
    Scabies = true, Concussion = true, Delirium = true, Insomnia = true, DrugAddiction = true, Radiation = true }
function H.sv(name)
    local t = SandboxVars and SandboxVars.HARMONIE_HTSL
    local v = t and t[name]
    if v == nil then return H.DEFAULTS[name] end
    return v
end
-- the full mod does the same job: never both
function H.on() return H.sv("Enabled") == true and EHR == nil end

function H.isAdmin(p)
    if isDebugEnabled then
        local ok, d = pcall(isDebugEnabled)
        if ok and d then return true end
    end
    if not ((isClient and isClient()) or (isServer and isServer())) then return false end
    local lvl = tostring(H.call(p, "getAccessLevel") or "none"):lower()
    if lvl == "admin" or lvl == "moderator" or lvl == "overseer" then return true end
    local role = H.call(p, "getRole")
    return tostring(role and H.call(role, "getName") or ""):lower() == "admin"
end
return H
