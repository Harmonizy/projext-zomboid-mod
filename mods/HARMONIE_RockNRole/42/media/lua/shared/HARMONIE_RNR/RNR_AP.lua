--============================================================================
-- HARMONIE - ROCK N ROLE 1.9.0: AP, the points that fill the skill points
-- (shared file; the numbers for both sides, the deciding part for the server)
--
-- A level needs two things: its XP (the game's own, gone with the character)
-- and AP. AP put into a point STAYS when the character dies: the account
-- keeps it, the next character only needs the XP again.
--   * price: counted over all skills together (the 1st point 100, the 2nd
--     110, ... the 20th 490, then the highest price). The first 20 = 5000.
--   * points can be filled before their XP is there, in order inside a skill
--   * giving a point back pays a part of the price of the last one filled, so
--     filling and giving back always loses the same part
--   * an ability has a fixed price for its step (100, 200, 400, 800, 2000);
--     it stays filled after death too, the next character opens it for nothing
--   * levels from the profession and traits need no AP (st.start); Strength and
--     Fitness cost AP like every skill since 1.14.0 (sandbox PassiveAP)
--
-- Store (server): global ModData "HARMONIE_RNR".ap = { [user] = {
--   have, n (points filled), got (all AP ever), paid = { [skill] = { [level] = true } }, ab = { [ability] = true },
--   seen = { ids of rewards already paid } } }
--
-- FOR OTHER MODS (server or single player only):
--   local ok, have = HARMONIE_RNR.addAP(player or username, 150, "quest", "unique id")
--   The id is optional; the same id is paid once for each account.
--============================================================================

require "HARMONIE_RNR/RNR_Core"
require "HARMONIE_RNR/RNR_Data"
require "HARMONIE_RNR/RNR_Server"
local K = HARMONIE_RNR
local S = K.Server
local call = K.call
local function LOG(fmt, ...) K.log("AP", fmt, ...) end
S.H = S.H or {}
K.AP_SOFT = 10          -- so many points go up by the small step, the rest by the large one
S.AP_SEEN = 200         -- reward ids remembered for each account

-- ------------------------------------------------------------------ numbers (both sides)
function K.apOn() return K.on("Enabled") and K.on("APSystem") end
function K.apFor(id) return K.apOn() and K.KNOWN[id] == true and K.locked(id) and (not K.isPassive[id] or K.on("PassiveAP")) end
-- a level the character began with never costs AP, also when it was lost and comes back (Strength, Fitness)
function K.apFree(st, id, lv) return lv <= math.floor(tonumber(st and st.start and st.start[id]) or 0) end
-- the price of the n-th point filled (all skills together)
function K.apPrice(n)
    n = math.floor(tonumber(n) or 0)
    if n < 1 then return 0 end
    local late = math.max(0, n - K.AP_SOFT)
    local v = K.num("APFirst") + K.num("APStep") * (n - late - 1) + K.num("APStepLate") * late
    return math.max(0, math.floor(math.min(v, K.num("APMost"))))
end
function K.apHave(st) return math.floor(tonumber(st and st.ap and st.ap.have) or 0) end
function K.apCount(st) return math.floor(tonumber(st and st.ap and st.ap.n) or 0) end
function K.apNext(st) return K.apPrice(K.apCount(st) + 1) end
-- what giving back one point pays now
function K.apBack(st) return math.floor(K.apPrice(K.apCount(st)) * math.max(0, math.min(100, K.num("APRefund"))) / 100) end
function K.apPaid(st, id, lv)
    local t = st and st.ap and st.ap.paid and st.ap.paid[id]
    return t ~= nil and t[lv] == true
end
-- the lowest point above the level that is not filled / the highest filled one
function K.apFill(st, id)
    for k = K.lv(st, id) + 1, K.MAX do if not K.apPaid(st, id, k) and not K.apFree(st, id, k) then return k end end
    return nil
end
function K.apTop(st, id)
    for k = K.MAX, 1, -1 do if K.apPaid(st, id, k) then return k end end
    return nil
end
function K.abPrice(a) return a and K.apOn() and math.max(0, math.floor(K.tune.ap[a.id] or K.num("APAbility" .. a.step))) or 0 end
function K.abPaid(st, abId) return st ~= nil and st.ap ~= nil and st.ap.ab ~= nil and st.ap.ab[abId] ~= nil and st.ap.ab[abId] ~= false end
-- a share of what was PAID (kept with the ability; 1.9.0 kept only "true"), so a
-- new price never makes AP. All of it when the admin has switched the ability off
function K.abBack(a, st)
    local paid = st and st.ap and st.ap.ab and tonumber(st.ap.ab[a.id]) or K.abPrice(a)
    if K.abOff(a.id) then return math.floor(paid) end
    return math.floor(paid * math.max(0, math.min(100, K.num("APRefund"))) / 100)
end
-- goes up without spending AP now
function K.apSettled(st, id) return not K.apFor(id) or K.apFree(st, id, K.lv(st, id) + 1) or K.apPaid(st, id, K.lv(st, id) + 1) end
K.addLevelCondition({ id = "ap", text = "IGUI_RNR_Cond_ap", check = function(st, id, lv)
    if not K.apFor(id) or K.apFree(st, id, lv + 1) then return nil end
    if K.apPaid(st, id, lv + 1) then return true, nil, nil, "paid" end
    return K.apHave(st) >= K.apNext(st), K.apHave(st), K.apNext(st)
end })
K.addAbilityCondition({ id = "ap", text = "IGUI_RNR_Cond_ap", check = function(st, a)
    if not K.apOn() then return nil end
    if K.abPaid(st, a.id) then return true, nil, nil, "paid" end
    return K.apHave(st) >= K.abPrice(a), K.apHave(st), K.abPrice(a)
end })

-- ------------------------------------------------------------------ items a point asks for: EMPTY today, ready for later
-- K.ITEMS.level["Axe:5"] or ["*:5"] (that level of every skill), K.ITEMS.ability["lumberjack.wood_sense"]
-- or ["*:5"] (that step of every profession) = { { type = "Base.Nails", n = 5 }, ... }
-- One entry is all it takes: both windows show it, the server checks it again and takes the items.
K.ITEMS = K.ITEMS or { level = {}, ability = {} }
function K.itemNeeds(kind, id, step)
    local t = K.ITEMS[kind]
    if kind == "level" then return t[tostring(id) .. ":" .. step] or t["*:" .. step] end
    return t[id] or t["*:" .. step]
end
local function itemsOf(st, list)
    if not list then return nil end
    local p = st.p or K.Client and K.Client.me and K.Client.me()
    local all, out = true, {}
    for i, q in ipairs(list) do
        local have = p and #K.Nature.find(p, { [q.type] = true }) or 0
        out[i] = { type = q.type, n = q.n, have = have }
        if have < q.n then all = false end
    end
    return all, nil, nil, out
end
K.addLevelCondition({ id = "items", text = "IGUI_RNR_Cond_items", check = function(st, id, lv) return itemsOf(st, K.itemNeeds("level", id, lv + 1)) end })
K.addAbilityCondition({ id = "items", text = "IGUI_RNR_Cond_items", check = function(st, a) return itemsOf(st, K.itemNeeds("ability", a.id, a.step)) end })
function S.payItems(p, list)
    if not list then return end
    local needs = {}
    for i, q in ipairs(list) do needs[i] = { types = { [q.type] = true }, n = q.n } end
    K.Nature.pay(p, { needs = needs })
end

-- ------------------------------------------------------------------ the account (server)
function S.apBook(key)
    local d = S.store()
    d.ap = d.ap or {}
    local b = d.ap[key]
    if not b then b = { have = 0, n = 0, got = 0, paid = {}, seen = {}, jobs = S.JOBS }; d.ap[key] = b end
    b.ab = b.ab or {}
    if (tonumber(b.jobs) or 0) < 18 then S.newPaid(b, key) end
    return b
end
function S.apOf(p) return S.apBook(S.key(p)) end
-- for the state a client gets: never the list of reward ids
function S.apState(p)
    local b = S.apOf(p)
    return { have = b.have, n = b.n, got = b.got, paid = K.copy(b.paid), ab = K.copy(b.ab) }
end
local function pay(p, id, k)
    local b = S.apOf(p)
    local price = K.apPrice(b.n + 1)
    if b.have < price then return false, "IGUI_RNR_Why_ap", price end
    b.have, b.n = b.have - price, b.n + 1
    b.paid[id] = b.paid[id] or {}
    b.paid[id][k] = true
    LOG("%s: %s %d filled for %d AP (point %d, %d AP left)", S.key(p), id, k, price, b.n, b.have)
    K.ev("fill", p, id, k, -price)
    return true, nil, price
end
-- the level button: the point is filled with the same press when it is not yet
function S.apForLevel(p, e, id, k)
    if not K.apFor(id) or K.apFree(e, id, k) or K.apPaid({ ap = S.apOf(p) }, id, k) then return true end
    return pay(p, id, k)
end
-- fill the next point before its XP is there
function S.apFillNext(p, e, id, to)
    if not K.apFor(id) then return false, "IGUI_RNR_Why_unknown" end
    S.guard(p, e, id)
    local k = K.apFill({ lv = e.lv, ap = S.apOf(p), start = e.start }, id)
    if not k then return false, "IGUI_RNR_Why_apFull" end
    if math.floor(tonumber(to) or -1) ~= k then return false, "IGUI_RNR_Why_stale" end
    local ok, why, price = pay(p, id, k)
    return ok, why, price
end
-- an ability: with the Open button, or before its levels are there
function S.apForAbility(p, abId)
    local a, b = K.ABILITY[abId], S.apOf(p)
    if not K.apOn() or b.ab[abId] then return true end
    local price = K.abPrice(a)
    if b.have < price then return false, "IGUI_RNR_Why_ap", price end
    b.have = b.have - price
    b.ab[abId] = price
    K.ev("fill", p, abId, a.lv, -price)
    LOG("%s: %s filled for %d AP (%d AP left)", S.key(p), abId, price, b.have)
    return true, nil, price
end
function S.apBackAbility(p, e, abId)
    local a, b = K.ABILITY[abId], S.apOf(p)
    if not a or not K.apOn() then return false, "IGUI_RNR_Why_unknown" end
    if not b.ab[abId] then return false, "IGUI_RNR_Why_apNone" end
    -- one that runs or an ultimate that cools down stays where it is
    if K.FX and K.FX.running and K.FX.running(p, abId) then return false, "IGUI_RNR_Why_apRuns" end
    local wait = K.isBig(a) and K.FX and K.FX.left and K.FX.left(e, abId) or 0
    if wait > 0 then return false, "IGUI_RNR_Why_ultHeld", math.ceil(wait / 1000) end
    local back = K.abBack(a, { ap = b })
    b.have = b.have + back
    b.ab[abId], e.ab[abId] = nil, nil
    for s = 1, K.SLOTS do if e.eq[s] == abId then e.eq[s] = nil end end
    LOG("%s: %s given back for %d AP (%d AP)", S.key(p), abId, back, b.have)
    K.tally(abId, "back")
    K.ev("back", p, abId, a.lv, back)
    return true, nil, back
end
-- take the AP out of the highest filled point. When it carries the level the
-- character has now, that level goes down by one; the XP stays as it is
function S.apTakeBack(p, e, id, to)
    if not K.apOn() or not K.KNOWN[id] then return false, "IGUI_RNR_Why_unknown" end
    S.guard(p, e, id)
    local b = S.apOf(p)
    local k = K.apTop({ ap = b }, id)
    if not k then return false, "IGUI_RNR_Why_apNone" end
    if math.floor(tonumber(to) or -1) ~= k then return false, "IGUI_RNR_Why_stale" end
    local lv, down = e.lv[id] or 0, false
    if k == lv and k > (e.start[id] or 0) then
        if not S.setLevel(p, id, lv - 1) then return false, "IGUI_RNR_Why_failed" end
        e.lv[id], e.note[id], down = lv - 1, lv, true
        S.nudge(p, id)
    end
    local back = K.apBack({ ap = b })
    b.have, b.n = b.have + back, math.max(0, b.n - 1)
    b.paid[id][k] = nil
    LOG("%s: %s %d given back for %d AP%s (%d points filled, %d AP)", S.key(p), id, k, back, down and ", level " .. (lv - 1) or "", b.n, b.have)
    K.ev("back", p, id, k, back, down and "level down" or nil)
    return true, nil, back
end

-- ------------------------------------------------------------------ AP comes from other mods
local function online(name)
    for _, p in ipairs(S.players()) do if S.key(p) == name then return p end end
    return nil
end
-- who: a player object, or a username (also of somebody who is not there now).
-- -> true, AP they have now / false, "client" | "who" | "amount" | "again"
function K.addAP(who, amount, source, id)
    if not K.authority() then
        K.logOnce("ap:client", "AP", "addAP was called on a client -- nothing given (only the server may)")
        return false, "client"
    end
    local p = K.isPlayer(who) and who or nil
    local key = p and S.key(p) or type(who) == "string" and who ~= "" and who or nil
    if not key then return false, "who" end
    amount = math.floor(tonumber(amount) or 0)
    if amount < 1 or amount > 1000000 then return false, "amount" end
    local b = S.apBook(key)
    if id ~= nil then
        id = tostring(source or "?") .. ":" .. tostring(id)
        for _, x in ipairs(b.seen) do
            if x == id then LOG("%s: reward %s was already paid -- nothing given", key, id); return false, "again" end
        end
        b.seen[#b.seen + 1] = id
        while #b.seen > S.AP_SEEN do table.remove(b.seen, 1) end
    end
    b.have, b.got = b.have + amount, b.got + amount
    LOG("%s: +%d AP from %s%s (now %d)", key, amount, tostring(source or "?"), id and " [" .. id .. "]" or "", b.have)
    K.ev("ap", p or key, tostring(source or "?"), nil, amount, id)
    p = p or online(key)
    if p and not call(p, "isDead") then
        local e = S.ensure(p, "ap")
        -- skills that only waited for AP: one message about the AP, not one for each skill
        for _, s in ipairs(K.ALL) do
            if K.ready(S.condState(p, e, s), s) then e.note[s] = (e.lv[s] or 0) + 1 end
        end
        S.push(p, e)
        K.toClient(p, "msg", { key = "IGUI_RNR_Msg_apGot", a1 = tostring(amount), a2 = tostring(b.have) })
    end
    return true, b.have
end

-- ------------------------------------------------------------------ buttons
local function abilityName(abId) return "IGUI_RNR_A_" .. tostring(K.MERGED[abId] or abId):gsub("%.", "_") end
S.H.apFill = function(p, e, args)
    if args.ab ~= nil then
        local ok, why, a1
        if not K.ABILITY[args.ab] or not K.apOn() then ok, why = false, "IGUI_RNR_Why_unknown"
        elseif S.apOf(p).ab[args.ab] or e.ab[args.ab] then ok, why = false, "IGUI_RNR_Why_already"
        else ok, why, a1 = S.apForAbility(p, args.ab) end
        S.push(p, e)
        return K.toClient(p, "msg", ok and { key = "IGUI_RNR_Msg_apFilledAb", a1 = abilityName(args.ab) } or { key = why, a1 = a1 and tostring(a1) or nil, bad = true })
    end
    local ok, why, a1 = S.apFillNext(p, e, args.id, args.to)
    S.push(p, e)
    if ok then K.toClient(p, "msg", { key = "IGUI_RNR_Msg_apFilled", a1 = "skill:" .. args.id, a2 = tostring(args.to) })
    else K.toClient(p, "msg", { key = why, a1 = a1 and tostring(a1) or nil, bad = true }) end
end
S.H.apBack = function(p, e, args)
    local ok, why, a1
    if args.ab ~= nil then ok, why, a1 = S.apBackAbility(p, e, args.ab) else ok, why, a1 = S.apTakeBack(p, e, args.id, args.to) end
    S.push(p, e)
    if ok then K.toClient(p, "msg", { key = "IGUI_RNR_Msg_apBack", a1 = tostring(a1) })
    else K.toClient(p, "msg", { key = why, a1 = a1 and tostring(a1) or nil, bad = true }) end
end

-- ------------------------------------------------------------------ admin tools
S.ADMIN.addAp = function(p, e, id, n) return K.addAP(p, n, "admin") end
S.ADMIN.clearAp = function(p, e)
    S.store().ap[S.key(p)] = nil
    S.apBook(S.key(p))
    return true
end
local dump = S.ADMIN.dump
S.ADMIN.dump = function(p, e)
    local b = S.apOf(p)
    LOG("dump %s: %d AP, %d points filled, %d AP ever, %d reward ids", S.key(p), b.have, b.n, b.got, #b.seen)
    return dump(p, e)
end
-- the sandbox is only read once a game runs
local function start()
    if not K.authority() then return end
    local t = 0
    for i = 1, 20 do t = t + K.apPrice(i) end
    LOG("%s: first point %d, the first 20 together %d, highest price %d, %d percent back", K.apOn() and "on" or "OFF", K.apPrice(1), t, K.num("APMost"), K.num("APRefund"))
end
if Events and Events.OnGameStart then Events.OnGameStart.Add(start) end
if Events and Events.OnServerStarted then Events.OnServerStarted.Add(start) end

return S
