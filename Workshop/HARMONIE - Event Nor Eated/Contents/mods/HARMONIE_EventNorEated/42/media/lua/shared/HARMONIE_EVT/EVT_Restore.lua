--============================================================================
-- HARMONIE - Event Nor Eated 1.5.0: bring a removed event object back
--
-- Owner 2026-12-24: "an admin pressed remove on the tree by mistake -- is
-- there any way to get it back as it was?" Until 1.4.2 a removed instance was
-- simply gone. Now (deciding side only: single player / the server):
--   * the BIN: remove, and a reset of an object that had progress, keep the
--     whole record in store.bin (the last R.KEEP); the admin tab puts it back
--     where it stood ("back") or adds its gifts to the object standing now
--     ("merge"), helpers included;
--   * the LOG: every gift is in the server's log, so an object lost before
--     1.5.0 can be rebuilt from it. The [HARMONIE_EVT] lines go in
--     Zomboid/Lua/HARMONIE_EVT_Restore.txt on the server; "readLog" turns
--     them into bin entries. Lines written twice count once; a count is the
--     running total of its last line, so with part of the log missing the
--     total is still right and only the givers of that part are unknown.
-- Commands (admins): bin {}, readLog {}, restore {b, mode = "back" | "merge",
--   id = the object to merge into}. Answer: "bin" {list} (summaries).
--============================================================================

require "HARMONIE_EVT/EVT_Core"
local E = HARMONIE_EVT
E.Restore = E.Restore or {}
local R = E.Restore
R.KEEP = 10
R.FILE = "HARMONIE_EVT_Restore.txt"
local function LOG(fmt, ...) E.log("Restore", fmt, ...) end

local function say(p, key, a1, a2, bad)
    E.toClient(p, "msg", { key = key, a1 = a1 ~= nil and tostring(a1) or nil, a2 = a2 ~= nil and tostring(a2) or nil, bad = bad == true })
end
local function count(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end
local function sum(t)
    local n = 0
    for _, v in pairs(t or {}) do n = n + (tonumber(v) or 0) end
    return n
end

-- ------------------------------------------------------------------ the bin
function R.bin()
    local st = E.store()
    st.bin = st.bin or {}
    return st.bin
end
function R.hasProgress(inst) return sum(inst.given) > 0 or not E.isEmpty(inst.done) end
-- why: removed / reset / log
function R.put(inst, why, by)
    local st, bin = E.store(), R.bin()
    st.nextBin = (tonumber(st.nextBin) or 0) + 1
    bin[#bin + 1] = { b = st.nextBin, why = why, by = by, at = E.nowMs(), inst = E.copy(inst) }
    while #bin > R.KEEP do table.remove(bin, 1) end
    LOG("kept instance %s (%s) as bin entry %d: %s by %s, %d items from %d helpers", tostring(inst.id), tostring(inst.ev), st.nextBin,
        tostring(why), tostring(by), sum(inst.given), count(inst.total))
    return st.nextBin
end
local function find(b)
    for i, e in ipairs(R.bin()) do if tonumber(e.b) == tonumber(b) then return e, i end end
    return nil
end
-- what the admin tab shows of each entry, the newest first
function R.summary()
    local out = {}
    local bin = R.bin()
    for i = #bin, 1, -1 do
        local e = bin[i]
        local inst = e.inst or {}
        local def = E.def(inst.ev)
        local have, want = 0, 0
        if def then have, want = E.progress(def, inst) end
        out[#out + 1] = { b = e.b, why = e.why, by = e.by, id = inst.id, ev = inst.ev, x = inst.x, y = inst.y, z = inst.z,
            have = have, want = want, helpers = count(inst.total), lost = math.max(0, sum(inst.given) - sum(inst.total)) }
    end
    return out
end
function R.send(p) E.toClient(p, "bin", { list = R.summary() }) end

-- ------------------------------------------------------------------ putting it back
local function countOf(evId)
    local n = 0
    for _, inst in pairs(E.instances()) do if inst.ev == evId then n = n + 1 end end
    return n
end
-- the gifts of `from` added to the living instance `to`
function R.merge(def, to, from)
    to.given, to.done, to.by, to.total, to.recent = to.given or {}, to.done or {}, to.by or {}, to.total or {}, to.recent or {}
    for _, g in ipairs(def.goals) do
        local need = E.need(def, g)
        local n = E.given(to, g) + E.given(from, g)
        if E.isDone(to, g) or E.isDone(from, g) or n >= need then
            to.done[g.id] = true
            n = need
        end
        if n > 0 then to.given[g.id] = n end
    end
    for u, goals in pairs(from.by or {}) do
        to.by[u] = to.by[u] or {}
        for g, n in pairs(goals) do to.by[u][g] = (tonumber(to.by[u][g]) or 0) + (tonumber(n) or 0) end
    end
    for u, n in pairs(from.total or {}) do to.total[u] = (tonumber(to.total[u]) or 0) + (tonumber(n) or 0) end
    local rec = {}
    for _, r in ipairs(from.recent or {}) do rec[#rec + 1] = r end
    for _, r in ipairs(to.recent) do rec[#rec + 1] = r end
    while #rec > 20 do table.remove(rec, 1) end
    to.recent = rec
    to.skin = to.skin or from.skin
    if E.allDone(def, to) then to.doneAt = to.doneAt or from.doneAt or E.nowMs() end
end
function R.restore(p, args)
    local u = E.userOf(p)
    local e, at = find(args.b)
    local old = e and e.inst
    local def = old and E.def(old.ev)
    if not def then say(p, "IGUI_EVT_Why_binGone", nil, nil, true); R.send(p); return end
    local insts = E.instances()
    local id = tostring(old.id)
    local to
    if args.mode == "merge" then
        to = E.instance(args.id)
        if not to or to.ev ~= old.ev then say(p, "IGUI_EVT_Why_binNoTarget", nil, nil, true); return end
    else
        to = insts[id]   -- it still stands (a reset): its numbers go back in
    end
    if to then
        R.merge(def, to, old)
        LOG("%s added bin entry %s (instance %s) to the standing instance %s", u, tostring(e.b), id, tostring(to.id))
    else
        if not (tonumber(old.x) and tonumber(old.y) and tonumber(old.z)) then say(p, "IGUI_EVT_Why_binNoPlace", nil, nil, true); return end
        local max = math.floor(E.svNum("MaxPerEvent", 0, 50))
        if max > 0 and countOf(def.id) >= max then say(p, "IGUI_EVT_Why_binMax", nil, nil, true); return end
        for _, o in pairs(insts) do
            if tonumber(o.x) == tonumber(old.x) and tonumber(o.y) == tonumber(old.y) and tonumber(o.z) == tonumber(old.z) then
                say(p, "IGUI_EVT_Why_binMax", nil, nil, true); return
            end
        end
        to = E.copy(old)
        to.id = id
        if to.random then to.nextRand = E.nowMs() end
        for _, g in ipairs(def.goals) do if E.given(to, g) >= E.need(def, g) then to.done[g.id] = true end end
        insts[id] = to
        -- the object now when its square is loaded, else the watchdog makes it
        -- as soon as someone comes near
        local obj, sq = E.findObject(to)
        if sq and not obj then E.Server.makeObject(to, sq) end
        LOG("%s put instance %s (%s) back at %s,%s,%s from bin entry %s (%s)", u, id, def.id, tostring(to.x), tostring(to.y), tostring(to.z),
            tostring(e.b), sq and "square loaded" or "square not loaded: the watchdog makes it")
    end
    table.remove(R.bin(), at)
    -- the same object must not be added a second time from the log
    local st = E.store()
    st.back = st.back or {}
    st.back[id] = true
    E.Server.applyLook(to, "restored")
    say(p, "IGUI_EVT_Restored", tostring(sum(old.given)), tostring(count(old.total)))
    E.toAll("inst", { inst = E.copy(to) })
    R.send(p)
end

-- ------------------------------------------------------------------ the log
-- which event has this goal / this sprite (when the "placed" line is missing)
local function eventOfGoal(goal)
    for _, def in ipairs(E.list()) do if def.goalById[goal] then return def.id end end
    return nil
end
local function keyOfSprite(def, variant, sprite)
    for key, l in pairs(def and def.looks and def.looks[variant] or {}) do
        if l.sprite == sprite then return key end
    end
    return nil
end
-- next() = the next line or nil -> { [id] = inst }, number of our lines
function R.parse(nextLine)
    local out, seen, used = {}, {}, 0
    local function get(id)
        id = tostring(id)
        if not out[id] then
            out[id] = { id = id, given = {}, done = {}, by = {}, total = {}, recent = {} }
            seen[id] = {}
        end
        return out[id], seen[id]
    end
    local line = nextLine()
    while line ~= nil do
        local _, last = line:find("[HARMONIE_EVT][Server][", 1, true)
        local msg = last and line:sub(last + 1):match("^%a+%] (.*)$")
        if msg then
            used = used + 1
            msg = msg:gsub("%s+$", "")
            local u, n, goal, id, a = msg:match("^(.-) gave (%d+) for goal (%S+) of instance (%S+) %((%d+) / %d+%)$")
            if u then
                local inst, done = get(id)
                n, a = tonumber(n), tonumber(a)
                inst.given[goal] = math.max(tonumber(inst.given[goal]) or 0, a)
                -- the running total makes each gift one of a kind: a line that
                -- is in two log files counts once
                local key = u .. "|" .. goal .. "|" .. tostring(n) .. "|" .. tostring(a)
                if not done[key] then
                    done[key] = true
                    inst.by[u] = inst.by[u] or {}
                    inst.by[u][goal] = (inst.by[u][goal] or 0) + n
                    inst.total[u] = (inst.total[u] or 0) + n
                    inst.recent[#inst.recent + 1] = { u = u, g = goal, n = n, t = 0 }
                    if #inst.recent > 20 then table.remove(inst.recent, 1) end
                end
                inst.ev = inst.ev or eventOfGoal(goal)
            else
                local by, ev, variant, pid, x, y, z = msg:match("^(.-) placed event (%S+) %((%S+)%) as instance (%S+) at (%-?%d+),(%-?%d+),(%-?%d+)$")
                local did, dgoal = msg:match("^instance (%S+): goal (%S+) DONE$")
                local lid, lev, lvar, sprite = msg:match("^instance (%S+) %((%S+) (%S+)%) now looks like (%S+)")
                local wid, wev, wx, wy, wz = msg:match("^instance (%S+) %((%S+)%): its object was missing %-%- put back at (%-?%d+),(%-?%d+),(%-?%d+)")
                local op, oid, ogoal, on, ovar = msg:match(": admin (%a+) on instance (%S+) %(goal (%S+), n (%S+), variant (%S+)%)$")
                local rid, rev = msg:match(" removed instance (%S+) %((%S+)%)")
                local how, tid = msg:match(" turned random skins (%a+) for instance (%S+)$")
                if by then
                    local inst = get(pid)
                    inst.ev, inst.variant, inst.x, inst.y, inst.z, inst.placedBy = ev, variant, tonumber(x), tonumber(y), tonumber(z), by
                elseif did then
                    get(did).done[dgoal] = true
                elseif lid then
                    local inst = get(lid)
                    inst.ev, inst.variant = lev, lvar
                    inst.skin = keyOfSprite(E.def(lev), lvar, sprite) or inst.skin
                elseif wid then
                    local inst = get(wid)
                    inst.ev, inst.x, inst.y, inst.z = wev, tonumber(wx), tonumber(wy), tonumber(wz)
                elseif op == "reset" then
                    local inst = get(oid)
                    inst.given, inst.done, inst.by, inst.total, inst.recent, inst.skin, inst.random = {}, {}, {}, {}, {}, nil, nil
                    seen[tostring(oid)] = {}
                elseif op == "set" then
                    local inst = get(oid)
                    inst.given[ogoal] = tonumber(on) or 0
                    inst.done[ogoal] = nil   -- done again when the count reaches the need
                elseif op == "finish" then
                    get(oid).done[ogoal] = true
                elseif op == "finishAll" then
                    local inst = get(oid)
                    local def = E.def(inst.ev)
                    for _, g in ipairs(def and def.goals or {}) do inst.done[g.id] = true end
                elseif op == "variant" then
                    get(oid).variant = ovar
                elseif rid then
                    get(rid).ev = rev
                elseif how then
                    get(tid).random = how == "ON" or nil
                end
            end
        end
        line = nextLine()
    end
    for _, inst in pairs(out) do
        local def = E.def(inst.ev)
        if def then
            if not E.variantOk(def, inst.variant) then inst.variant = def.defaultVariant or (def.variants[1] and def.variants[1].id) end
            for _, g in ipairs(def.goals) do
                if inst.done[g.id] then inst.given[g.id] = math.max(tonumber(inst.given[g.id]) or 0, E.need(def, g)) end
            end
        end
    end
    return out, used
end
function R.readLog(p)
    local u = E.userOf(p)
    local rd = getFileReader and getFileReader(R.FILE, false)
    if not rd then
        LOG("%s: no file Zomboid/Lua/%s on this side", u, R.FILE)
        say(p, "IGUI_EVT_Why_noLogFile", R.FILE, nil, true)
        return
    end
    local ok, found, used = pcall(R.parse, function() return rd:readLine() end)
    pcall(function() rd:close() end)
    if not ok then
        LOG("%s: reading %s FAILED: %s", u, R.FILE, tostring(found))
        say(p, "IGUI_EVT_Why_noLogData", nil, nil, true)
        return
    end
    local back = E.store().back or {}
    local n = 0
    for id, inst in pairs(found) do
        local why
        if not E.def(inst.ev) then why = "its event is unknown"
        elseif E.instance(id) then why = "it still stands"
        elseif back[id] then why = "it was put back before"
        elseif not R.hasProgress(inst) then why = "nothing was given" end
        for i = #R.bin(), 1, -1 do
            local e = R.bin()[i]
            if not why and tostring(e.inst.id) == id then
                -- a record kept by the bin itself is complete; an older reading is replaced
                if e.why == "log" then table.remove(R.bin(), i) else why = "the bin has it" end
            end
        end
        if why then
            LOG("log: instance %s left out: %s", id, why)
        else
            R.put(inst, "log", u)
            n = n + 1
            for g, c in pairs(inst.given) do LOG("log: instance %s: %s %s", id, tostring(g), tostring(c)) end
        end
    end
    LOG("%s read %s: %d of our lines, %d object(s) to bring back", u, R.FILE, used, n)
    if n == 0 then say(p, "IGUI_EVT_Why_noLogData", nil, nil, true) else say(p, "IGUI_EVT_LogRead", tostring(n), tostring(used)) end
    R.send(p)
end

function R.handle(p, command, args)
    if not E.isAdmin(p) then
        LOG("%s is not an admin -- %s refused", E.userOf(p), tostring(command))
        say(p, "IGUI_EVT_Why_notAdmin", nil, nil, true)
        return
    end
    if command == "bin" then R.send(p)
    elseif command == "readLog" then R.readLog(p)
    elseif command == "restore" then R.restore(p, args) end
end

return R
