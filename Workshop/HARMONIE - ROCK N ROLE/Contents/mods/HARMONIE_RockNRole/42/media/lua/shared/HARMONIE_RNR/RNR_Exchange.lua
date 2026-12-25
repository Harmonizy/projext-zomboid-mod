--============================================================================
-- HARMONIE - ROCK N ROLE 1.14.0: things or values for AP
-- (shared file; the offers for both sides, the deciding part for the server)
--
-- An OFFER is a list of what it takes and the AP it pays, for one lot:
--   HARMONIE_RNR.addExchange({
--       id = "money", order = 1,
--       needs = { { kind = "item", type = "Base.Money", n = 10 } },   -- all of them at the same time
--       ap = 1,                      -- n and ap may be functions: asked each time (sandbox)
--       icon = "trade", name = "IGUI_...", tip = "IGUI_...",          -- texts are optional
--       on = function() return true end,                              -- optional: not offered now
--   })
-- A KIND is something that can be paid with. "item" is here. A value (points,
-- money on an account, reputation ...) is one more kind:
--   HARMONIE_RNR.addExchangeKind("points", {
--       have = function(p, q) return number end,         -- server: how much there is
--       take = function(p, q, n) return true end,        -- server: take n; anything but true = nothing was taken
--       back = function(p, q, n) end,                    -- server: give n back (a later need of the same offer failed)
--       name = function(q) return "Points" end,          -- both: its words
--       icon = "gem", tex = function(q) return texture end,    -- client: its picture
--   })
-- An offer may mix kinds: { kind = "item", ... } and { kind = "points", ... }.
-- Register on BOTH sides (a shared file). The server counts and takes; what a
-- client sends is only the offer and the number of lots.
--============================================================================

require "HARMONIE_RNR/RNR_AP"
require "HARMONIE_RNR/RNR_Nature"
local K = HARMONIE_RNR
local S = K.Server
local function LOG(fmt, ...) K.log("Exchange", fmt, ...) end
K.Exchange = K.Exchange or { KINDS = {}, OFFERS = {} }
local X = K.Exchange
X.MOST = 500             -- pieces of one kind with one press (each one is taken out by itself)
X.DAY = 24 * 3600 * 1000 -- the limit counts from the first exchange, real time

local function val(v, ...) if type(v) == "function" then return v(...) end return v end
function K.exchangeOn() return K.apOn() and K.on("ExchangeOn") end
function K.addExchangeKind(id, t) X.KINDS[id] = t end
function K.addExchange(o)
    if type(o) ~= "table" or type(o.id) ~= "string" or type(o.needs) ~= "table" or #o.needs == 0 then LOG("an offer without id or needs -- left out"); return false end
    for _, q in ipairs(o.needs) do
        if not X.KINDS[q.kind] then LOG("offer %s: nobody knows the kind %s -- left out", o.id, tostring(q.kind)); return false end
    end
    for i, x in ipairs(X.OFFERS) do if x.id == o.id then X.OFFERS[i] = o; return true end end
    X.OFFERS[#X.OFFERS + 1] = o
    table.sort(X.OFFERS, function(a, b) return (a.order or 99) < (b.order or 99) end)
    return true
end
function X.offer(id) for _, o in ipairs(X.OFFERS) do if o.id == id then return o end end end
function X.isOn(o) return K.exchangeOn() and (o.on == nil or val(o.on) == true) and X.ap(o) > 0 end
function X.ap(o) return math.max(0, math.floor(tonumber(val(o.ap)) or 0)) end
function X.need(q) return math.max(1, math.floor(tonumber(val(q.n)) or 1)) end
function X.nameOf(q)
    local k = X.KINDS[q.kind]
    local ok, s = pcall(k.name, q)
    return ok and s and tostring(s) or tostring(q.type or q.kind)
end
-- the most lots: what is there, one press, the day
function X.most(o, have, left)
    local n = nil
    for i, q in ipairs(o.needs) do
        local one = X.need(q)
        local m = math.floor((tonumber(have and have[i]) or 0) / one)
        if q.kind == "item" then m = math.min(m, math.max(1, math.floor(X.MOST / one))) end
        n = n and math.min(n, m) or m
    end
    if left then n = math.min(n or 0, math.floor(left / math.max(1, X.ap(o)))) end
    return math.max(0, n or 0)
end

-- ------------------------------------------------------------------ paid with an item
local function find(p, q) return K.Nature.find(p, { [q.type] = true }) end
K.addExchangeKind("item", {
    have = function(p, q) return #find(p, q) end,
    take = function(p, q, n)
        local list = find(p, q)
        if #list < n then return false end
        for i = 1, n do K.Nature.remove(p, list[i]) end
        return true
    end,
    back = function(p, q, n) for _ = 1, n do K.Nature.give(p, q.type) end end,
    name = function(q) return K.Box and K.Box.itemName and K.Box.itemName(q.type) or q.type end,
    tex = function(q) return K.Window and K.Window.itemTex and K.Window.itemTex(q.type) or nil end,
    icon = "bag",
})
-- the first offer: loose Money (Base.Money, items_index.txt). A bundle has to be opened first
K.addExchange({ id = "money", order = 1, name = "IGUI_RNR_Ex_money", tip = "IGUI_RNR_Ex_money_t",
    needs = { { kind = "item", type = "Base.Money", n = function() return K.on("BetaTest") and 1 or K.num("ExchangeMoney") end } },
    -- while the beta test is on: one Money, BetaAP
    ap = function() return K.num(K.on("BetaTest") and "BetaAP" or "ExchangeAP") end })

-- ------------------------------------------------------------------ the server decides
-- AP this account may still get by exchange (nil: no limit)
function S.exLeft(p)
    local most = math.floor(K.num("ExchangeDay") or 0)
    if most <= 0 then return nil end
    local b, now = S.apOf(p), K.nowMs()
    if not b.ex or now - (b.ex.at or 0) >= X.DAY or now < (b.ex.at or 0) then return most, 0 end
    return math.max(0, most - (b.ex.n or 0)), X.DAY - (now - b.ex.at)
end
function S.exHave(p, o)
    local out = {}
    for i, q in ipairs(o.needs) do
        local ok, n = pcall(X.KINDS[q.kind].have, p, q)
        if not ok then K.logOnce("ex:" .. q.kind, "Exchange", "kind %s can NOT be counted: %s", q.kind, tostring(n)) end
        out[i] = ok and math.max(0, math.floor(tonumber(n) or 0)) or 0
    end
    return out
end
function S.exPush(p, done)
    local out = {}
    for _, o in ipairs(X.OFFERS) do if X.isOn(o) then out[o.id] = S.exHave(p, o) end end
    local left, wait = S.exLeft(p)
    K.toClient(p, "exchange", { have = out, left = left, wait = wait, done = done })
end
function S.exchange(p, id, lots)
    local o = X.offer(id)
    lots = math.floor(tonumber(lots) or 0)
    if not o or not X.isOn(o) then return false, "IGUI_RNR_Why_exOff" end
    if lots < 1 or lots > 100000 then return false, "IGUI_RNR_Why_unknown" end
    local have, left = S.exHave(p, o), S.exLeft(p)
    if lots > X.most(o, have, nil) then return false, "IGUI_RNR_Why_exNeeds" end
    local ap = X.ap(o) * lots
    if left and ap > left then return false, "IGUI_RNR_Why_exDay", left end
    -- all needs or none: what was taken goes back when a later one fails
    local words = {}
    for i, q in ipairs(o.needs) do
        local n = X.need(q) * lots
        local ok, good = pcall(X.KINDS[q.kind].take, p, q, n)
        if not ok or good ~= true then
            LOG("%s: %s: %d x %s could NOT be taken (%s) -- the rest goes back", S.key(p), id, n, tostring(q.type or q.kind), tostring(good))
            for k = 1, i - 1 do
                local b = o.needs[k]
                if X.KINDS[b.kind].back then pcall(X.KINDS[b.kind].back, p, b, X.need(b) * lots) end
            end
            return false, "IGUI_RNR_Why_failed"
        end
        words[i] = n .. " x " .. tostring(q.type or q.kind)
    end
    if left then
        local b, now = S.apOf(p), K.nowMs()
        if not b.ex or now - (b.ex.at or 0) >= X.DAY or now < (b.ex.at or 0) then b.ex = { at = now, n = 0 } end
        b.ex.n = b.ex.n + ap
    end
    LOG("%s gave %s for %d AP (%s, %d lots)", S.key(p), table.concat(words, " + "), ap, id, lots)
    K.ev("trade", p, id, lots, nil, table.concat(words, " + "))
    K.addAP(p, ap, "exchange")
    return true, nil, ap
end
S.H.exAsk = function(p) S.exPush(p) end
S.H.exchange = function(p, e, args)
    local ok, why, a1 = S.exchange(p, args.id, args.lots)
    if not ok then K.toClient(p, "msg", { key = why, a1 = a1 ~= nil and tostring(a1) or nil, bad = true }) end
    S.exPush(p, ok and a1 or nil)
end

return X
