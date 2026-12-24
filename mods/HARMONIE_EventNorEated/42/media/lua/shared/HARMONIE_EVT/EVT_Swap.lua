--============================================================================
-- HARMONIE - Event Nor Eated 1.8.0: trade event items for Peeking Glasses
--
-- Owner 2026-12-24: "1 pair for 20 garlands, 10 handmade toys, 5 ornament
-- balls or 2 Santa hats; and 10 pairs for 1 star". Each line is a trade of
-- its own (def.swaps of the event); how many it asks / gives is a sandbox
-- option, 0 = that trade is off. The same items count as for the tree: only
-- those event zombies dropped (OnlyZombieDrops), never favourites or worn
-- ones. Works anywhere, no tree needed. The glasses belong to Life With
-- Style (LWS.Gift.give); without it nothing can be traded.
--   client -> server: "swap" { ev, id, n = how many times }
--============================================================================
require "HARMONIE_EVT/EVT_Core"
require "HARMONIE_EVT/EVT_Server"
local E = HARMONIE_EVT
local S = E.Server
local SW = {}
E.Swap = SW
SW.MAX = 50        -- trades in one click
SW.last = {}
local function LOG(fmt, ...) E.log("Swap", fmt, ...) end

-- the event whose items can be traded (the first with def.swaps)
function SW.def()
    for _, d in ipairs(E.list()) do if type(d.swaps) == "table" then return d end end
    return nil
end
-- the trades now open: { id, name, items, need, gives }
function SW.rows(def)
    local out = {}
    for _, r in ipairs(def and def.swaps or {}) do
        local g = def.goalById[r.goal]
        local need = r.needKey and math.floor(E.svNum(r.needKey, 0, 1000)) or 1
        local gives = r.giveKey and math.floor(E.svNum(r.giveKey, 0, 100)) or 1
        if g and need > 0 and gives > 0 then
            out[#out + 1] = { id = r.id, name = g.name, items = g.items, need = need, gives = gives }
        end
    end
    return out
end

function SW.run(p, args)
    local function no(key, a1) S.say(p, key, a1, nil, true) end
    if not E.on("Enabled") then no("IGUI_EVT_Why_off"); return end
    if not E.visibleTo(p) then return end
    local u = E.userOf(p)
    local now = E.nowMs()
    if now - (SW.last[u] or 0) < 300 then E.logOnce("fastswap:" .. u, "Swap", "%s trades faster than 3 a second -- extra ones dropped (logged once)", u); return end
    SW.last[u] = now
    local def = E.def(tostring(args.ev or ""))
    local row
    for _, r in ipairs(SW.rows(def)) do if r.id == tostring(args.id or "") then row = r end end
    if not row then no("IGUI_EVT_Why_noSwap"); return end
    local key = LWS and LWS.ownerKey and LWS.ownerKey(p)
    if not (key and LWS.Gift and LWS.Gift.give and LWS.GiftRules) then no("IGUI_EVT_GiftNoLWS"); LOG("refused: Life With Style's gift box is not running"); return end
    local free = {}
    for _, e in ipairs(E.carried(p, row.items)) do if not e.kept then free[#free + 1] = e end end
    local times = math.max(1, math.min(SW.MAX, math.floor(tonumber(args.n) or 1)))
    times = math.min(times, math.floor(#free / row.need))
    if times < 1 then no("IGUI_EVT_Why_swapFew", tostring(row.need)); return end
    local took = {}
    for i = 1, times * row.need do
        if S.removeItem(free[i].cont, free[i].it) then took[#took + 1] = free[i] end
    end
    local done = math.floor(#took / row.need)
    -- an item that could not be taken: whatever does not make a full trade goes back
    for i = done * row.need + 1, #took do S.putBack(took[i].cont, took[i].it) end
    if done < 1 then no("IGUI_EVT_Why_swapFew", tostring(row.need)); return end
    local n = done * row.gives
    LWS.Gift.give(key, LWS.GiftRules.GLASSES, n)
    LOG("%s traded %d x %s for %d pair(s) of peeking glasses", u, done * row.need, row.id, n)
    S.say(p, "IGUI_EVT_SwapDone", tostring(done * row.need), tostring(n))
end

return SW
