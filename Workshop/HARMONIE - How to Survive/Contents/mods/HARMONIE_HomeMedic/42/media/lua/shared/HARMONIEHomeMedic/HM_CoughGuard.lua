--[[
    HARMONIE - How to Survive : cough / sneeze guard (HTS 1.3.19, owner
    2026-12-17: "one player coughs and sneezes all the time -- even after
    dying, respawning and taking the illness-prone trait off").

    EHR times coughs and sneezes in GAME hours (a cold at stage 3 sneezes
    every 0.5 game h; TriggerCough's own floor is 0.02 game h). On a server
    whose day lasts one real hour a game hour is 2.5 real minutes, so that is
    a sneeze every ~75 s and a possible cough every 3 s -- and a cold that
    comes back from the weather after a respawn keeps it going.
    HM_CoughGuard.allow(player, kind): at most one cough or sneeze per
    sandbox HomeMedic.CoughMinGapSeconds REAL seconds per player (45; 0 =
    off). Every one, allowed or held back, is counted; a player with any gets
    a console line every 10 real minutes ("[HARMONIE_HM][Cough] X: 14
    coughs, 6 sneezes, 9 held back -- illnesses: common_cold st.3, ...")
    so the cause shows next time.
]]--

HM_CoughGuard = HM_CoughGuard or {}
local G = HM_CoughGuard
G.REPORT_MS = 600000
G.last = G.last or {}     -- name -> ms of the last allowed one
G.count = G.count or {}   -- name -> { cough, sneeze, held, since }

local function now() return getTimestampMs and getTimestampMs() or 0 end
local function name(p) return HMLogName and HMLogName(p) or tostring(p and p.getUsername and p:getUsername() or "?") end

function G.gapMs()
    local t = SandboxVars and SandboxVars.HomeMedic
    local v = t and tonumber(t.CoughMinGapSeconds)
    if v == nil or v ~= v then v = 45 end
    return math.max(0, math.min(600, v)) * 1000
end

local function illnesses(player)
    local out = {}
    local md = player and player.getModData and player:getModData()
    local act = md and md.EHR_Disease and md.EHR_Disease.active
    if type(act) == "table" then
        for id, d in pairs(act) do
            if type(d) == "table" then out[#out + 1] = tostring(id) .. " st." .. tostring(d.stage or "?") end
        end
    end
    local okC, cold = pcall(function() return player:getBodyDamage():getColdStrength() end)
    if okC and tonumber(cold) and tonumber(cold) > 0 then out[#out + 1] = string.format("game cold %.0f", cold) end
    return #out > 0 and table.concat(out, ", ") or "none"
end

local function report(player, key, c, t)
    if t - (c.since or t) < G.REPORT_MS then return end
    if (c.cough or 0) + (c.sneeze or 0) + (c.held or 0) > 0 and HMLog then
        HMLog("Cough", "%s: last %d min %d cough(s), %d sneeze(s), %d held back (min gap %d s) -- illnesses: %s", key,
            math.floor((t - c.since) / 60000), c.cough or 0, c.sneeze or 0, c.held or 0, math.floor(G.gapMs() / 1000), illnesses(player))
    end
    G.count[key] = { cough = 0, sneeze = 0, held = 0, since = t }
end

-- true = let this cough / sneeze happen now
function G.allow(player, kind)
    if not player then return true end
    local key = name(player)
    local t = now()
    local c = G.count[key]
    if not c then c = { cough = 0, sneeze = 0, held = 0, since = t }; G.count[key] = c end
    local gap = G.gapMs()
    local ok = gap <= 0 or t - (G.last[key] or -1e12) >= gap
    if ok then
        G.last[key] = t
        c[kind] = (c[kind] or 0) + 1
    else
        c.held = c.held + 1
    end
    report(player, key, G.count[key], t)
    return ok
end

return G
