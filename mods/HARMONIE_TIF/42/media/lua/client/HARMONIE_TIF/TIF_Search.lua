--[[
    HARMONIE - TETRIS IS FUN: Smart Search + List Sorting (client only, on
    the last scan -- never asks the game again).

    A query is words separated by spaces; every word must match (AND):
      hammer / ค้อน        the name (Thai or English) or the FullType
      type:Base.Hammer     the FullType (part of it is enough)
      tier:legendary       TWA tier; tier:rare+ = Rare or better, tier:epic-
      mod:TWA              the source mod (Vanilla, TWA, HTS, GTP, CFC, LWS...)
      size:2x3             Tetris size (either way round)
      weight:>2            also <, >=, <=, = ; condition:>80 (percent)
      category:food        the display category (part of it)
      fresh:true           food still fresh (false = stale / rotten)
      favorite:true        equipped:true      distance:<=2 (tiles)
      uses:<50             percent left in a drainable
      in:fridge            the container it lies in (its name or TIF label)
    Unknown keys are matched against the name, so nothing is ever "an error".
    TIF.Search.parse(text) -> filter; TIF.Search.match(filter, meta) -> bool.
    TIF.Search.sort(list, by, desc) sorts meta records in place.
]]--

require "HARMONIE_TIF/TIF_Meta"
local TIF = HARMONIE_TIF

TIF.Search = TIF.Search or {}
local SE = TIF.Search

local function num(s) return tonumber(s) end

-- "<=2" -> "<=", 2
local function cmpOf(v)
    local op, rest = tostring(v):match("^([<>]=?)(.+)$")
    if not op then op, rest = tostring(v):match("^(=)(.+)$") end
    if not op then return "=", v end
    return op, rest
end
local function compare(a, op, b)
    a, b = tonumber(a), tonumber(b)
    if not a or not b then return false end
    if op == ">" then return a > b elseif op == "<" then return a < b
    elseif op == ">=" then return a >= b elseif op == "<=" then return a <= b end
    return math.abs(a - b) < 0.0001
end
local function bool(v)
    v = TIF.lower(v)
    if v == "true" or v == "yes" or v == "1" or v == "y" or v == "ใช่" then return true end
    if v == "false" or v == "no" or v == "0" or v == "n" or v == "ไม่" then return false end
    return nil
end

local KEYS = {
    type = true, tier = true, mod = true, size = true, weight = true, condition = true, cond = true,
    category = true, cat = true, fresh = true, favorite = true, fav = true, equipped = true,
    distance = true, dist = true, uses = true, name = true, ["in"] = true,
}
SE.KEYS = KEYS

function SE.parse(text)
    local f = { words = {}, conds = {}, raw = TIF.trim(text) }
    for word in tostring(text or ""):gmatch("%S+") do
        local k, v = word:match("^([%a_]+):(.+)$")
        k = k and TIF.lower(k)
        if k and KEYS[k] then
            f.conds[#f.conds + 1] = { k = k, v = v }
        else
            f.words[#f.words + 1] = TIF.lower(word)
        end
    end
    f.empty = #f.words == 0 and #f.conds == 0
    return f
end

local function tierMatch(m, v)
    if not m.tier then return false end
    v = TIF.lower(v)
    local plus, minus = v:sub(-1) == "+", v:sub(-1) == "-"
    if plus or minus then v = v:sub(1, -2) end
    local want = TIF.TIER_BY_NAME[v] or tonumber(v)
    if not want then return false end
    if plus then return m.tier >= want end
    if minus then return m.tier <= want end
    return m.tier == want
end

local function condMatch(m, c)
    local k, v = c.k, c.v
    if k == "name" then return m.lname:find(TIF.lower(v), 1, true) ~= nil end
    if k == "type" then return TIF.lower(m.ft):find(TIF.lower(v), 1, true) ~= nil end
    if k == "tier" then return tierMatch(m, v) end
    if k == "mod" then return TIF.lower(m.mod) == TIF.lower(v) or TIF.lower(m.mod):find(TIF.lower(v), 1, true) == 1 end
    if k == "size" then
        local w, h = tostring(v):match("^(%d+)[xX*](%d+)$")
        w, h = num(w), num(h)
        if not w then return false end
        return (m.w == w and m.h == h) or (m.w == h and m.h == w)
    end
    if k == "weight" then local op, b = cmpOf(v); return compare(m.weight, op, b) end
    if k == "condition" or k == "cond" then local op, b = cmpOf(v); return m.cond ~= nil and compare(m.cond, op, b) end
    if k == "uses" then local op, b = cmpOf(v); return m.drain ~= nil and compare(m.drain, op, b) end
    if k == "distance" or k == "dist" then local op, b = cmpOf(v); return compare(m.dist or 0, op, b) end
    if k == "category" or k == "cat" then return TIF.lower(m.cat):find(TIF.lower(v), 1, true) ~= nil end
    if k == "fresh" then local b = bool(v); return b ~= nil and m.fresh == b end
    if k == "favorite" or k == "fav" then local b = bool(v); return b ~= nil and m.fav == b end
    if k == "equipped" then local b = bool(v); return b ~= nil and m.equipped == b end
    if k == "in" then
        local e = m.entry
        local want = TIF.lower(v)
        return e ~= nil and (TIF.lower(e.name):find(want, 1, true) ~= nil or TIF.lower(e.baseName or ""):find(want, 1, true) ~= nil)
    end
    return true
end

function SE.match(f, m)
    if not f or f.empty then return true end
    for _, w in ipairs(f.words) do
        if not (m.lname:find(w, 1, true) or TIF.lower(m.ft):find(w, 1, true)) then return false end
    end
    for _, c in ipairs(f.conds) do
        if not condMatch(m, c) then return false end
    end
    return true
end

function SE.filter(list, text)
    local f = SE.parse(text)
    if f.empty then return list, f end
    local out = {}
    for _, m in ipairs(list) do if SE.match(f, m) then out[#out + 1] = m end end
    return out, f
end

-- ------------------------------------------------------------------ sorting
SE.SORTS = { "distance", "name", "weight", "size", "tier", "condition", "quantity", "uses", "freshness", "category", "mod", "recent", "favorite" }
local function val(m, by)
    if by == "name" then return m.lname end
    if by == "distance" then return m.dist or 0 end
    if by == "weight" then return m.weight or 0 end
    if by == "size" then return (m.w or 1) * (m.h or 1) end
    if by == "tier" then return m.tier or 0 end
    if by == "condition" then return m.cond or 101 end
    if by == "quantity" then return m.count or 1 end
    if by == "uses" then return m.drain or 101 end
    if by == "freshness" then return m.fresh == true and 0 or (m.fresh == false and 2 or 1) end
    if by == "category" then return TIF.lower(m.cat) end
    if by == "mod" then return TIF.lower(m.mod) end
    if by == "recent" then return -(tonumber(m.id) or 0) end
    if by == "favorite" then return m.fav and 0 or 1 end
    return 0
end
function SE.sort(list, by, desc)
    by = by or "distance"
    table.sort(list, function(a, b)
        local va, vb = val(a, by), val(b, by)
        if va == vb then
            if a.lname ~= b.lname then return a.lname < b.lname end
            return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
        end
        if desc then return va > vb end
        return va < vb
    end)
    return list
end

-- group a container's items into rows: one row per groupKey -> { m (first), items, count }
function SE.group(list)
    local rows, byKey = {}, {}
    for _, m in ipairs(list) do
        local r = byKey[m.groupKey]
        if not r then
            r = { m = m, items = {}, count = 0, key = m.groupKey }
            byKey[m.groupKey] = r
            rows[#rows + 1] = r
        end
        r.items[#r.items + 1] = m
        r.count = r.count + 1
        m.count = r.count
    end
    for _, r in ipairs(rows) do r.m.count = r.count end
    return rows
end

return SE
