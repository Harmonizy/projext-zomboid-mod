--[[
    HARMONIE - TETRIS IS FUN: Smart Refill (client only, 1.1.0).

    Pours part-used items of the SAME kind into each other so fewer
    containers hold the same amount -- a pack at 30 % + one at 50 % becomes
    one at 80 % (and the empty one goes the way the game decides).

    Only the game's own actions, judged by the game and the server:
      * drainables (DrainableComboItem whose canConsolidate() says yes --
        the vanilla right-click "Pour into / Merge" rule, the same FullType):
        vanilla ISConsolidateDrainable. It needs both items in the MAIN
        inventory; the game itself uses a drainable up when it is poured
        empty (some leave an empty container behind, by their script).
      * fluid containers (B42 bottles, cans, jars of the same FullType that
        each hold ONE fluid, the same one -- FluidContainer:isPureFluid of the
        same primary fluid, so tainted water never meets clean water):
        vanilla ISFluidTransferAction, the game's fluid transfer window's
        action; FluidContainer.CanTransfer checked first. Setting refillFluids.
    Never: items of a mod's own data (TIF.isUnique), protected items
    (equipped, favourite, locked, ...), full or empty ones.

    Order: the fullest container is filled first, from the emptiest, so as
    many containers as possible end up empty (two pointers over the amounts
    -- the same min(room, amount) the vanilla actions pour). Items that lie
    in a bag or box are brought to the main inventory first and put back
    where they were afterwards (those still there). One step at a time on
    TIF's queue (TIF_Transfer): each is checked again just before it runs.
]]--

require "HARMONIE_TIF/TIF_Transfer"
local TIF = HARMONIE_TIF
local call = TIF.call

TIF.Refill = TIF.Refill or {}
local RF = TIF.Refill
local EPS = 0.0001

local function fluidKey(fc)
    if not fc then return nil end
    local p = call(fc, "getPrimaryFluid")
    if not p then return nil end
    if call(fc, "isPureFluid", p) ~= true then return nil end
    return tostring(call(p, "getFluidTypeString") or call(p, "getTranslatedName") or p)
end
RF.fluidKey = fluidKey

-- do two fluid containers hold the same single fluid?
function RF.sameFluid(a, b)
    local ka, kb = fluidKey(a), fluidKey(b)
    return ka ~= nil and ka == kb
end

-- what kind of refill an item can take part in -> kind, amount, capacity, key
-- kind "drain" (uses 0..1) or "fluid" (litres); nil when it cannot
function RF.kindOf(m)
    local item = m.item
    if instanceof(item, "DrainableComboItem") then
        if call(item, "canConsolidate") ~= true then return nil end
        local u = tonumber(call(item, "getCurrentUsesFloat"))
        if not u then return nil end
        return "drain", u, 1, m.ft
    end
    if TIF.get("refillFluids") == false then return nil end
    local fc = call(item, "getFluidContainer")
    if not fc then return nil end
    local key = fluidKey(fc)
    if not key then return nil end
    local amount = tonumber(call(fc, "getAmount")) or 0
    local cap = tonumber(call(fc, "getCapacity")) or 0
    if cap <= 0 then return nil end
    return "fluid", amount, cap, m.ft .. "|" .. key
end

function RF.whyNot(e)
    if not TIF.sv("AllowDrainableRefill") then return "AdminOff" end
    if not e then return "NoSource" end
    if e.unsearched then return "Unsearched" end
    if not (e.carried or e.reach) then return "Far" end
    if TIF.Queue.running then return "Busy" end
    return nil
end

local function entryFor(c)
    return (TIF.Scan.entryOf and TIF.Scan.entryOf(c)) or { c = c, name = "?" }
end

-- RF.plan(entry, player) -> plan { op = "refill", moves (queue steps), groups, pours, freed, prot, skipped, err }
function RF.plan(e, player)
    local plan = { op = "refill", moves = {}, groups = {}, prot = {}, nospace = {}, skipped = {}, why = {}, pours = 0, freed = 0, entry = e }
    local why = RF.whyNot(e)
    if why then plan.err = why; return plan end
    local inv = call(player, "getInventory")
    local invEntry = { c = inv, name = "inv" }
    local by, order = {}, {}
    for _, m in ipairs(e.items or {}) do
        local kind, amount, cap, key = RF.kindOf(m)
        if kind and amount > EPS and amount < cap - EPS then
            local pwhy = TIF.protectedWhy(player, m)
            if pwhy then
                plan.prot[#plan.prot + 1] = { m = m, why = pwhy }
                plan.why[pwhy] = (plan.why[pwhy] or 0) + 1
            elseif m.unique then
                plan.skipped[#plan.skipped + 1] = { m = m, why = "unique" }
                plan.why.unique = (plan.why.unique or 0) + 1
            else
                local g = by[key]
                if not g then
                    g = { key = key, kind = kind, name = m.name, ft = m.ft, items = {} }
                    by[key] = g
                    order[#order + 1] = g
                end
                g.items[#g.items + 1] = { m = m, a = amount, a0 = amount, cap = cap }
            end
        end
    end
    for _, g in ipairs(order) do
        if #g.items >= 2 then
            -- fullest first; the emptiest pours into it
            table.sort(g.items, function(x, y)
                if math.abs(x.a - y.a) > EPS then return x.a > y.a end
                return tostring(x.m.id) < tostring(y.m.id)
            end)
            local steps, used = {}, {}
            local i, j = 1, #g.items
            while i < j do
                local into, from = g.items[i], g.items[j]
                local give = math.min(into.cap - into.a, from.a)
                if give <= EPS then
                    i = i + 1
                else
                    steps[#steps + 1] = { from = from, into = into, amount = give }
                    used[from], used[into] = true, true
                    into.a = into.a + give
                    from.a = from.a - give
                    if into.a >= into.cap - EPS then i = i + 1 end
                    if from.a <= EPS then j = j - 1; g.freed = (g.freed or 0) + 1 end
                end
            end
            if #steps > 0 then
                g.steps = steps
                plan.groups[#plan.groups + 1] = g
                plan.pours = plan.pours + #steps
                plan.freed = plan.freed + (g.freed or 0)
                -- bring what is not in the main inventory, pour, put it back
                local away = {}
                for _, x in ipairs(g.items) do
                    if used[x] and call(x.m.item, "getContainer") ~= inv then away[#away + 1] = x end
                end
                for _, x in ipairs(away) do
                    plan.moves[#plan.moves + 1] = { kind = "move", m = x.m, src = entryFor(x.m.cont or call(x.m.item, "getContainer")),
                        dst = invEntry, bring = true }
                end
                for _, st in ipairs(steps) do
                    plan.moves[#plan.moves + 1] = { kind = (g.kind == "drain") and "pour" or "fluid", from = st.from.m.item, into = st.into.m.item,
                        m = st.from.m, amount = st.amount }
                end
                for _, x in ipairs(away) do
                    plan.moves[#plan.moves + 1] = { kind = "move", m = x.m, src = invEntry,
                        dst = entryFor(x.m.cont or e.c), optional = true, noProtect = true }
                end
            end
        end
    end
    if #plan.groups == 0 then plan.err = "NothingToRefill" end
    TIF.log("Refill", "plan for %s: %d group(s), %d pour(s), %d container(s) end empty, %d step(s) in all, %d protected%s",
        tostring(e and e.name), #plan.groups, plan.pours, plan.freed, #plan.moves, #plan.prot, plan.err and (" -- " .. plan.err) or "")
    return plan
end

-- "Bandage 30% + 50% -> 80%" lines for the preview
function RF.groupLine(g)
    local before, after = {}, {}
    local unit = g.kind == "drain"
    local function show(x, v)
        if unit then return tostring(math.floor(100 * v + 0.5)) .. "%" end
        return string.format("%.2fL", v)
    end
    for _, x in ipairs(g.items) do
        before[#before + 1] = show(x, x.a0)
        if x.a > EPS then after[#after + 1] = show(x, x.a) end
    end
    return g.name .. "  " .. table.concat(before, " + ") .. "  ->  " .. (#after > 0 and table.concat(after, " + ") or "0")
end

return RF
