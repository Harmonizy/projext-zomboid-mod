--[[
    HARMONIE - Car for Crash 2.0: the crafting minigames (client).

    Owner 2026-12-02: "our own minigames, detailed, with a principle, several
    steps and a tool per step, step by step; not TWA's". A craft plays the
    jobs of its recipe in order (welding / engine work / bending / wiring /
    coating); each job is 3-4 STAGES, each stage names the tool it uses and
    is one small game built from a few kinds:
      timing    a marker sweeps a bar: click (or Space) inside the green
      hold      hold the mouse, a gauge fills: let go inside the green; full = fail
      sequence  bolts in a ring flash their order: click them in that order
      follow    hold the mouse on the moving spark along the seam
      scrub     hold and rub over every patch until it is gone
      whack     click each spot before it fades
      drag      drag the part onto its outline
      match     click a wire on the left, then its colour on the right
    Harder with the tier (narrower bands, more bolts / seams / spots, less
    time). 3 failures in one stage = the craft fails (nothing is taken: the
    materials are used only by the timed action that follows a success).

    HCFCGame.play(player, jobs, tier, title, onDone(ok))
]]--

require "ISUI/ISPanel"
require "HARMONIECFC/HCFC_Data"

local H = HCFC

HCFCGame = ISPanel:derive("HCFCGame")
local G = HCFCGame

G.MAX_FAILS = 3
local function now() return getTimestampMs and getTimestampMs() or 0 end
local function T(key, ...)
    local ok, s = pcall(getText, key, ...)
    return ok and s or key
end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function rnd(a, b) return a + ZombRandFloat(0, 1) * (b - a) end
local function itemTex(fullType)
    local ok, tex = pcall(function()
        local it = getScriptManager():FindItem(fullType)
        local icon = it and it:getIcon()
        return icon and (getTexture("Item_" .. icon) or getTexture("media/textures/Item_" .. icon .. ".png"))
    end)
    return ok and tex or nil
end
local function itemName(fullType)
    local ok, n = pcall(function() return getScriptManager():FindItem(fullType):getDisplayName() end)
    return ok and n or tostring(fullType)
end

local C = {
    bg = { 0.012, 0.022, 0.058 }, panel = { 0.03, 0.055, 0.125 }, border = { 0.32, 0.50, 0.88 },
    accent = { 0.45, 0.68, 1.0 }, text = { 0.93, 0.95, 1.0 }, dim = { 0.62, 0.70, 0.85 },
    good = { 0.45, 0.90, 0.50 }, bad = { 1.0, 0.46, 0.40 }, warn = { 1.0, 0.80, 0.32 }, spark = { 1.0, 0.85, 0.45 },
}

-- ------------------------------------------------------------ stage kinds
-- each kind: init(st, game), update(st, game, dt), draw(st, game, x, y, w, h),
-- down(st, game, mx, my), up(st, game, mx, my); calls game:pass() / game:fail()
local K = {}

K.timing = {
    init = function(st, g) st.pos, st.dir = 0, 1; st.done = st.done or 0
        local c = rnd(0.25, 0.75); st.lo, st.hi = c - st.band / 2, c + st.band / 2 end,
    update = function(st, g, dt)
        st.pos = st.pos + st.dir * st.speed * dt
        if st.pos > 1 then st.pos, st.dir = 1, -1 elseif st.pos < 0 then st.pos, st.dir = 0, 1 end
    end,
    draw = function(st, g, x, y, w, h)
        local by, bh = y + h / 2 - 14, 28
        g:drawRect(x, by, w, bh, 0.9, 0.05, 0.08, 0.16)
        g:drawRect(x + st.lo * w, by, (st.hi - st.lo) * w, bh, 0.85, C.good[1], C.good[2], C.good[3])
        g:drawRect(x + st.pos * w - 2, by - 8, 4, bh + 16, 1, C.spark[1], C.spark[2], C.spark[3])
        g:drawRectBorder(x, by, w, bh, 1, C.border[1], C.border[2], C.border[3])
        g:drawTextCentre(string.format("%d / %d", st.done, st.reps), x + w / 2, by + bh + 14, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
    end,
    down = function(st, g)
        if st.pos >= st.lo and st.pos <= st.hi then
            st.done = st.done + 1
            g:flash(T("IGUI_HCFC_Good"), C.good)
            if st.done >= st.reps then g:pass() else K.timing.init(st, g) end
        else g:fail() end
    end,
}

K.hold = {
    init = function(st, g) st.v, st.held, st.done = 0, false, st.done or 0
        local c = rnd(0.45, 0.8); st.lo, st.hi = c - st.band / 2, c + st.band / 2 end,
    update = function(st, g, dt)
        if st.held then
            st.v = st.v + st.speed * dt
            if st.v >= 1 then st.held = false; st.v = 0; g:fail() end
        end
    end,
    draw = function(st, g, x, y, w, h)
        local gx, gw = x + w / 2 - 30, 60
        local gy, gh = y + 10, h - 40
        g:drawRect(gx, gy, gw, gh, 0.9, 0.05, 0.08, 0.16)
        g:drawRect(gx, gy + gh * (1 - st.hi), gw, gh * (st.hi - st.lo), 0.85, C.good[1], C.good[2], C.good[3])
        g:drawRect(gx + 4, gy + gh * (1 - st.v), gw - 8, gh * st.v, 0.8, C.spark[1], C.spark[2], C.spark[3])
        g:drawRectBorder(gx, gy, gw, gh, 1, C.border[1], C.border[2], C.border[3])
        if st.angle then
            -- bending: show the angle the pipe has reached
            local a = math.floor(st.v * 90)
            g:drawText(string.format("%d / %d", a, math.floor((st.lo + st.hi) / 2 * 90)), gx + gw + 14, gy + gh * (1 - st.v) - 8, C.text[1], C.text[2], C.text[3], 1, UIFont.Medium)
        end
        g:drawTextCentre(string.format("%d / %d", st.done, st.reps), x + w / 2, gy + gh + 8, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
    end,
    down = function(st, g) st.held = true end,
    up = function(st, g)
        if not st.held then return end
        st.held = false
        if st.v >= st.lo and st.v <= st.hi then
            st.done = st.done + 1
            g:flash(T("IGUI_HCFC_Good"), C.good)
            if st.done >= st.reps then g:pass() else K.hold.init(st, g) end
        else st.v = 0; g:fail() end
    end,
}

K.sequence = {
    init = function(st, g)
        st.order, st.next, st.shownAt = {}, 1, now()
        local ids = {}
        for i = 1, st.n do ids[i] = i end
        for i = st.n, 2, -1 do local j = ZombRand(i) + 1; ids[i], ids[j] = ids[j], ids[i] end
        st.order = ids
    end,
    pos = function(st, i, x, y, w, h)
        local a = (i - 1) / st.n * math.pi * 2 - math.pi / 2
        local r = math.min(w, h) * 0.36
        return x + w / 2 + math.cos(a) * r, y + h / 2 + math.sin(a) * r
    end,
    draw = function(st, g, x, y, w, h)
        local showing = now() - st.shownAt < st.showMs
        local r = math.min(w, h) * 0.36
        g:drawRectBorder(x + w / 2 - r, y + h / 2 - r, r * 2, r * 2, 0.4, C.border[1], C.border[2], C.border[3])
        for i = 1, st.n do
            local bx, by = K.sequence.pos(st, i, x, y, w, h)
            local rank
            for k, id in ipairs(st.order) do if id == i then rank = k end end
            local done = rank < st.next
            local col = done and C.good or C.accent
            g:drawRect(bx - 14, by - 14, 28, 28, 0.95, col[1] * 0.4, col[2] * 0.4, col[3] * 0.4)
            g:drawRectBorder(bx - 14, by - 14, 28, 28, 1, col[1], col[2], col[3])
            if showing or done then g:drawTextCentre(tostring(rank), bx, by - 8, C.text[1], C.text[2], C.text[3], 1, UIFont.Small) end
        end
        if showing then g:drawTextCentre(T("IGUI_HCFC_Remember"), x + w / 2, y + h / 2 - 8, C.warn[1], C.warn[2], C.warn[3], 1, UIFont.Small) end
        st.area = { x, y, w, h }
    end,
    down = function(st, g, mx, my)
        if now() - st.shownAt < st.showMs or not st.area then return end
        local x, y, w, h = st.area[1], st.area[2], st.area[3], st.area[4]
        for i = 1, st.n do
            local bx, by = K.sequence.pos(st, i, x, y, w, h)
            if math.abs(mx - bx) <= 16 and math.abs(my - by) <= 16 then
                if st.order[st.next] == i then
                    st.next = st.next + 1
                    if st.next > st.n then g:pass() end
                else
                    g:fail(); K.sequence.init(st, g)
                end
                return
            end
        end
    end,
}

K.follow = {
    init = function(st, g) st.t, st.off, st.held, st.done, st.path = 0, 0, false, st.done or 0, nil end,
    makePath = function(st, x, y, w, h)
        local pts = {}
        local n = 7
        for i = 0, n do pts[#pts + 1] = { x + 20 + (w - 40) * i / n, y + h / 2 + rnd(-h * 0.32, h * 0.32) } end
        st.path = pts
    end,
    at = function(st, t)
        local p = st.path
        local seg = clamp(t, 0, 0.9999) * (#p - 1)
        local i = math.floor(seg) + 1
        local f = seg - math.floor(seg)
        return p[i][1] + (p[i + 1][1] - p[i][1]) * f, p[i][2] + (p[i + 1][2] - p[i][2]) * f
    end,
    update = function(st, g, dt)
        if not st.path or not st.held then return end
        st.t = st.t + st.speed * dt
        local sx, sy = K.follow.at(st, st.t)
        local mx, my = g:getMouseX(), g:getMouseY()
        if (mx - sx) ^ 2 + (my - sy) ^ 2 > st.radius ^ 2 then st.off = st.off + dt end
        if st.off > st.allow then st.held = false; g:fail(); K.follow.init(st, g); return end
        if st.t >= 1 then
            st.done = st.done + 1
            g:flash(T("IGUI_HCFC_Good"), C.good)
            if st.done >= st.reps then g:pass() else K.follow.init(st, g) end
        end
    end,
    draw = function(st, g, x, y, w, h)
        if not st.path then K.follow.makePath(st, x, y, w, h) end
        local p = st.path
        for i = 1, #p - 1 do
            local steps = 12
            for s = 0, steps do
                local f = s / steps
                local px, py = p[i][1] + (p[i + 1][1] - p[i][1]) * f, p[i][2] + (p[i + 1][2] - p[i][2]) * f
                local done = ((i - 1) + f) / (#p - 1) <= st.t
                local col = done and C.spark or C.dim
                g:drawRect(px - 2, py - 2, 4, 4, done and 1 or 0.5, col[1], col[2], col[3])
            end
        end
        local sx, sy = K.follow.at(st, st.t)
        g:drawRectBorder(sx - st.radius, sy - st.radius, st.radius * 2, st.radius * 2, 0.9, C.good[1], C.good[2], C.good[3])
        g:drawRect(sx - 4, sy - 4, 8, 8, 1, C.spark[1], C.spark[2], C.spark[3])
        g:drawText(string.format("%d / %d", st.done, st.reps), x + 4, y + 4, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
        local frac = clamp(1 - st.off / st.allow, 0, 1)
        g:drawRect(x + w - 104, y + 6, 100 * frac, 6, 0.9, C.warn[1], C.warn[2], C.warn[3])
    end,
    down = function(st, g) st.held = true end,
    up = function(st, g) if st.held and st.t > 0 then st.held = false end end,
}

K.scrub = {
    init = function(st, g) st.patches, st.left, st.held = nil, st.time, false end,
    update = function(st, g, dt)
        st.left = st.left - dt
        if st.left <= 0 then g:fail(); K.scrub.init(st, g); return end
        if not st.held or not st.patches then return end
        local mx, my = g:getMouseX(), g:getMouseY()
        local all = true
        for _, p in ipairs(st.patches) do
            if p.hp > 0 and math.abs(mx - p.x) <= p.r and math.abs(my - p.y) <= p.r then p.hp = p.hp - dt / st.per end
            if p.hp > 0 then all = false end
        end
        if all then g:pass() end
    end,
    draw = function(st, g, x, y, w, h)
        if not st.patches then
            st.patches = {}
            for i = 1, st.n do st.patches[i] = { x = rnd(x + 30, x + w - 30), y = rnd(y + 30, y + h - 30), r = st.size, hp = 1 } end
        end
        g:drawRect(x, y, w, h, 0.5, 0.25, 0.27, 0.3)
        for _, p in ipairs(st.patches) do
            if p.hp > 0 then
                local col = st.col or { 0.55, 0.3, 0.12 }
                g:drawRect(p.x - p.r, p.y - p.r, p.r * 2, p.r * 2, 0.4 + 0.6 * p.hp, col[1], col[2], col[3])
            end
        end
        g:drawText(string.format("%.1f s", math.max(0, st.left)), x + 4, y + 4, C.warn[1], C.warn[2], C.warn[3], 1, UIFont.Small)
    end,
    down = function(st, g) st.held = true end,
    up = function(st, g) st.held = false end,
}

K.whack = {
    init = function(st, g) st.hit, st.missed, st.cur = 0, 0, nil end,
    spawn = function(st, x, y, w, h) st.cur = { x = rnd(x + 24, x + w - 24), y = rnd(y + 24, y + h - 24), born = now() } end,
    update = function(st, g)
        if st.cur and now() - st.cur.born > st.life then
            st.cur = nil
            st.missed = st.missed + 1
            if st.missed > st.allowMiss then g:fail(); K.whack.init(st, g) end
        end
    end,
    draw = function(st, g, x, y, w, h)
        if not st.cur then K.whack.spawn(st, x, y, w, h) end
        local c = st.cur
        local f = clamp(1 - (now() - c.born) / st.life, 0, 1)
        local r = 10 + 10 * f
        g:drawRect(c.x - r, c.y - r, r * 2, r * 2, 0.9, C.warn[1], C.warn[2] * f, 0.2)
        g:drawRectBorder(c.x - 20, c.y - 20, 40, 40, 0.6, C.text[1], C.text[2], C.text[3])
        g:drawText(string.format("%d / %d   x%d", st.hit, st.n, st.missed), x + 4, y + 4, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
    end,
    down = function(st, g, mx, my)
        local c = st.cur
        if c and math.abs(mx - c.x) <= 20 and math.abs(my - c.y) <= 20 then
            st.hit = st.hit + 1
            st.cur = nil
            if st.hit >= st.n then g:pass() end
        end
    end,
}

K.drag = {
    init = function(st, g) st.piece, st.target, st.grab = nil, nil, nil end,
    draw = function(st, g, x, y, w, h)
        if not st.piece then
            st.piece = { x = x + 40, y = y + h / 2, w = 70, h = 50 }
            st.target = { x = rnd(x + w * 0.5, x + w - 60), y = rnd(y + 50, y + h - 50) }
        end
        local t, p = st.target, st.piece
        g:drawRectBorder(t.x - p.w / 2, t.y - p.h / 2, p.w, p.h, 1, C.good[1], C.good[2], C.good[3])
        g:drawRectBorder(t.x - p.w / 2 - st.tol, t.y - p.h / 2 - st.tol, p.w + st.tol * 2, p.h + st.tol * 2, 0.3, C.good[1], C.good[2], C.good[3])
        local px, py = p.x, p.y
        if st.grab then px, py = g:getMouseX() - st.grab[1], g:getMouseY() - st.grab[2] end
        g:drawRect(px - p.w / 2, py - p.h / 2, p.w, p.h, 0.9, 0.35, 0.4, 0.5)
        g:drawRectBorder(px - p.w / 2, py - p.h / 2, p.w, p.h, 1, C.accent[1], C.accent[2], C.accent[3])
    end,
    down = function(st, g, mx, my)
        local p = st.piece
        if p and math.abs(mx - p.x) <= p.w / 2 and math.abs(my - p.y) <= p.h / 2 then st.grab = { mx - p.x, my - p.y } end
    end,
    up = function(st, g, mx, my)
        if not st.grab then return end
        local px, py = mx - st.grab[1], my - st.grab[2]
        st.grab = nil
        if math.abs(px - st.target.x) <= st.tol and math.abs(py - st.target.y) <= st.tol then g:pass()
        else st.piece.x, st.piece.y = px, py; g:fail() end
    end,
}

local WIRE_COLS = { { 0.9, 0.2, 0.2 }, { 0.2, 0.5, 1.0 }, { 0.2, 0.85, 0.3 }, { 0.95, 0.85, 0.2 }, { 0.9, 0.9, 0.9 }, { 0.75, 0.3, 0.9 } }
K.match = {
    init = function(st, g)
        st.right, st.linked, st.pick = {}, {}, nil
        for i = 1, st.n do st.right[i] = i end
        for i = st.n, 2, -1 do local j = ZombRand(i) + 1; st.right[i], st.right[j] = st.right[j], st.right[i] end
    end,
    pos = function(st, side, i, x, y, w, h)
        local gap = h / (st.n + 1)
        return side == 1 and (x + 60) or (x + w - 60), y + gap * i
    end,
    draw = function(st, g, x, y, w, h)
        st.area = { x, y, w, h }
        for i = 1, st.n do
            local lx, ly = K.match.pos(st, 1, i, x, y, w, h)
            local col = WIRE_COLS[i]
            g:drawRect(lx - 12, ly - 8, 24, 16, 1, col[1], col[2], col[3])
            if st.pick == i then g:drawRectBorder(lx - 15, ly - 11, 30, 22, 1, C.text[1], C.text[2], C.text[3]) end
            local rx, ry = K.match.pos(st, 2, i, x, y, w, h)
            local rc = WIRE_COLS[st.right[i]]
            g:drawRectBorder(rx - 12, ry - 8, 24, 16, 1, rc[1], rc[2], rc[3])
            g:drawRect(rx - 4, ry - 4, 8, 8, 1, rc[1], rc[2], rc[3])
        end
        for l, r in pairs(st.linked) do
            local lx, ly = K.match.pos(st, 1, l, x, y, w, h)
            local rx, ry = K.match.pos(st, 2, r, x, y, w, h)
            local col = WIRE_COLS[l]
            for s = 0, 20 do
                local f = s / 20
                g:drawRect(lx + (rx - lx) * f - 2, ly + (ry - ly) * f - 2, 4, 4, 1, col[1], col[2], col[3])
            end
        end
    end,
    down = function(st, g, mx, my)
        if not st.area then return end
        local x, y, w, h = st.area[1], st.area[2], st.area[3], st.area[4]
        for i = 1, st.n do
            local lx, ly = K.match.pos(st, 1, i, x, y, w, h)
            if not st.linked[i] and math.abs(mx - lx) <= 14 and math.abs(my - ly) <= 10 then st.pick = i; return end
            local rx, ry = K.match.pos(st, 2, i, x, y, w, h)
            if st.pick and math.abs(mx - rx) <= 14 and math.abs(my - ry) <= 10 then
                if st.right[i] == st.pick then
                    st.linked[st.pick] = i
                    st.pick = nil
                    local n = 0
                    for _ in pairs(st.linked) do n = n + 1 end
                    if n >= st.n then g:pass() end
                else
                    st.pick = nil; g:fail()
                end
                return
            end
        end
    end,
}

-- ------------------------------------------------------------ jobs = stages
-- d = 0 (tier I) .. 1 (tier V); each stage: { kind, tool = full type, opts }
local function stagesFor(job, tier)
    local d = (clamp(tier, 1, 5) - 1) / 4
    local hammer = "Base.BallPeenHammer"
    if job == "weld" then
        return {
            { kind = "timing", tool = "Base.BlowTorch", band = 0.24 - 0.12 * d, speed = 0.9 + 0.6 * d, reps = 1 },
            { kind = "timing", tool = "Base.WeldingMask", band = 0.20 - 0.08 * d, speed = 1.4 + 0.8 * d, reps = 1 },
            { kind = "follow", tool = "Base.BlowTorch", speed = 0.14 + 0.08 * d, radius = 26 - 10 * d, allow = 1.2 - 0.6 * d, reps = 1 + math.floor(tier / 2) },
            { kind = "whack", tool = "Base.WeldingMask", n = 3 + tier, life = 1700 - 700 * d, allowMiss = 2 },
        }
    elseif job == "engine" then
        return {
            { kind = "sequence", tool = "Base.Ratchet", n = 4 + tier, showMs = 2600 - 1000 * d },
            { kind = "drag", tool = "Base.Wrench", tol = 22 - 10 * d },
            { kind = "hold", tool = "Base.Wrench", band = 0.20 - 0.09 * d, speed = 0.55 + 0.35 * d, reps = 3 + math.floor(tier / 2) },
            { kind = "timing", tool = "Base.Ratchet", band = 0.22 - 0.1 * d, speed = 1.0 + 0.6 * d, reps = 1 },
        }
    elseif job == "bend" then
        return {
            { kind = "timing", tool = "Base.PipeWrench", band = 0.24 - 0.1 * d, speed = 0.9 + 0.5 * d, reps = 1 },
            { kind = "hold", tool = "Base.PipeWrench", band = 0.18 - 0.08 * d, speed = 0.45 + 0.3 * d, reps = 1 + math.floor(tier / 2), angle = true },
            { kind = "whack", tool = hammer, n = 3 + tier, life = 1600 - 600 * d, allowMiss = 2 },
        }
    elseif job == "coat" then
        return {
            { kind = "scrub", tool = "Base.Paintbrush", n = 6, size = 22, per = 0.6, time = 14, col = { 0.55, 0.3, 0.12 } },
            { kind = "scrub", tool = "Base.Paintbrush", n = 10, size = 26, per = 0.45, time = 16, col = { 0.35, 0.38, 0.42 } },
            { kind = "whack", tool = "Base.Paintbrush", n = 4, life = 1500, allowMiss = 2 },
        }
    elseif job == "circuit" then
        return {
            { kind = "hold", tool = "Base.Screwdriver", band = 0.18, speed = 0.6, reps = 2 },
            { kind = "match", tool = "Base.Screwdriver", n = 4 },
            { kind = "hold", tool = "Base.Screwdriver", band = 0.2, speed = 0.55, reps = 3 },
            { kind = "timing", tool = "Base.Screwdriver", band = 0.22, speed = 1.0, reps = 1 },
        }
    end
    return {}
end
G.stagesFor = stagesFor

-- ------------------------------------------------------------ panel
function G:new(player, jobs, tier, title, onDone)
    local core = getCore()
    local w, h = 660, 480
    local o = ISPanel:new((core:getScreenWidth() - w) / 2, (core:getScreenHeight() - h) / 2, w, h)
    setmetatable(o, self)
    self.__index = self
    o.player, o.jobs, o.tier, o.title, o.onDone = player, jobs, tier, title, onDone
    o.jobIdx, o.stageIdx, o.fails = 1, 1, 0
    o.moveWithMouse = true
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    return o
end

function G:job() return self.jobs[self.jobIdx] end
function G:startStage()
    self.stages = self.stages or stagesFor(self:job(), self.tier)
    local st = self.stages[self.stageIdx]
    if not st then return end
    self.fails = 0
    local k = K[st.kind]
    if k and k.init then k.init(st, self) end
    self.last = now()
    H.log("minigame %s stage %d/%d (%s)", tostring(self:job()), self.stageIdx, #self.stages, st.kind)
end

function G:flash(text, col) self.msg = { text = text, col = col or C.text, at = now() } end

function G:pass()
    self:flash(T("IGUI_HCFC_StageDone"), C.good)
    self.stageIdx = self.stageIdx + 1
    if self.stageIdx > #self.stages then
        self.jobIdx = self.jobIdx + 1
        self.stageIdx = 1
        self.stages = nil
        if self.jobIdx > #self.jobs then return self:finish(true) end
    end
    self:startStage()
end

function G:fail()
    self.fails = self.fails + 1
    self:flash(T("IGUI_HCFC_Miss", tostring(self.fails), tostring(G.MAX_FAILS)), C.bad)
    pcall(function() getSoundManager():playUISound("UIActivateButton") end)
    if self.fails >= G.MAX_FAILS then self:finish(false) end
end

function G:finish(ok)
    if self.closed then return end
    self.closed = true
    H.log("minigames %s (%s, tier %d)", ok and "PASSED" or "FAILED", table.concat(self.jobs, "+"), self.tier)
    self:setVisible(false)
    self:removeFromUIManager()
    G.instance = nil
    if self.onDone then pcall(self.onDone, ok) end
end

function G:area() return 20, 150, self.width - 40, self.height - 210 end

function G:prerender()
    self:drawRect(0, 0, self.width, self.height, 0.97, C.bg[1], C.bg[2], C.bg[3])
    self:drawRectBorder(0, 0, self.width, self.height, 1, C.border[1], C.border[2], C.border[3])
    self:drawRect(1, 1, self.width - 2, 40, 0.98, 0.018, 0.036, 0.10)
end

function G:render()
    if self.closed then return end
    local t = now()
    local dt = clamp((t - (self.last or t)) / 1000, 0, 0.1)
    self.last = t
    local st = self.stages and self.stages[self.stageIdx]
    if not st then return end
    local k = K[st.kind]
    if k and k.update then k.update(st, self, dt) end
    if self.closed then return end
    st = self.stages and self.stages[self.stageIdx]
    if not st then return end
    -- header: craft name, job, stage
    self:drawText(tostring(self.title or ""), 12, 10, C.accent[1], C.accent[2], C.accent[3], 1, UIFont.Medium)
    local jobLine = T("IGUI_HCFC_JobLine", T("IGUI_HCFC_Job_" .. self:job()), tostring(self.jobIdx), tostring(#self.jobs))
    self:drawText(jobLine, 12, 48, C.text[1], C.text[2], C.text[3], 1, UIFont.Medium)
    local stageName = T("IGUI_HCFC_Stage_" .. self:job() .. "_" .. self.stageIdx)
    self:drawText(T("IGUI_HCFC_StageLine", tostring(self.stageIdx), tostring(#self.stages), stageName), 12, 74, C.text[1], C.text[2], C.text[3], 1, UIFont.Small)
    -- the tool of this stage
    local tex = itemTex(st.tool)
    local tx = self.width - 230
    if tex then self:drawTextureScaled(tex, tx, 48, 40, 40, 1, 1, 1, 1) end
    self:drawText(T("IGUI_HCFC_Tool", itemName(st.tool)), tx + 46, 58, C.dim[1], C.dim[2], C.dim[3], 1, UIFont.Small)
    -- how to play
    self:drawText(T("IGUI_HCFC_Hint_" .. st.kind), 12, 96, C.warn[1], C.warn[2], C.warn[3], 1, UIFont.Small)
    -- failures
    local fx = 12
    for i = 1, G.MAX_FAILS do
        local col = i <= self.fails and C.bad or C.dim
        self:drawRect(fx, 122, 14, 14, i <= self.fails and 1 or 0.35, col[1], col[2], col[3])
        fx = fx + 18
    end
    -- play area
    local x, y, w, h = self:area()
    self:drawRect(x, y, w, h, 0.9, C.panel[1], C.panel[2], C.panel[3])
    self:drawRectBorder(x, y, w, h, 0.8, C.border[1], C.border[2], C.border[3])
    if k and k.draw then k.draw(st, self, x + 8, y + 8, w - 16, h - 16) end
    -- message
    if self.msg and t - self.msg.at < 900 then
        self:drawTextCentre(self.msg.text, self.width / 2, y - 22, self.msg.col[1], self.msg.col[2], self.msg.col[3], 1, UIFont.Medium)
    end
    -- cancel
    local bw = 120
    self.cancelRect = { x = self.width - bw - 16, y = self.height - 44, w = bw, h = 30 }
    local b = self.cancelRect
    self:drawRect(b.x, b.y, b.w, b.h, 0.85, 0.2, 0.05, 0.05)
    self:drawRectBorder(b.x, b.y, b.w, b.h, 1, C.bad[1], C.bad[2], C.bad[3])
    self:drawTextCentre(T("IGUI_HCFC_Cancel"), b.x + b.w / 2, b.y + 7, C.text[1], C.text[2], C.text[3], 1, UIFont.Small)
end

local function inRect(r, x, y) return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end

function G:onMouseDown(x, y)
    if inRect(self.cancelRect, x, y) then H.log("minigame cancelled by the player"); self:finish(false); return true end
    local st = self.stages and self.stages[self.stageIdx]
    local k = st and K[st.kind]
    local ax, ay, aw, ah = self:area()
    if k and k.down and x >= ax and x <= ax + aw and y >= ay and y <= ay + ah then k.down(st, self, x, y); return true end
    return ISPanel.onMouseDown(self, x, y)
end
function G:onMouseUp(x, y)
    local st = self.stages and self.stages[self.stageIdx]
    local k = st and K[st.kind]
    if k and k.up then k.up(st, self, x, y) end
    return ISPanel.onMouseUp(self, x, y)
end
function G:onMouseUpOutside(x, y)
    local st = self.stages and self.stages[self.stageIdx]
    local k = st and K[st.kind]
    if k and k.up then k.up(st, self, x, y) end
end
function G:isKeyConsumed(key) return key == Keyboard.KEY_SPACE or key == Keyboard.KEY_ESCAPE end
function G:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:finish(false); return end
    if key == Keyboard.KEY_SPACE then
        local st = self.stages and self.stages[self.stageIdx]
        if st and st.kind == "timing" then K.timing.down(st, self) end
    end
end

function G.play(player, jobs, tier, title, onDone)
    if G.instance then G.instance:finish(false) end
    local g = G:new(player, jobs, tier, title, onDone)
    g:initialise()
    g:addToUIManager()
    g:setWantKeyEvents(true)
    g:bringToTop()
    G.instance = g
    g:startStage()
    H.log("minigames start: %s (tier %d)", table.concat(jobs, "+"), tier)
    return g
end

G.K = K
return G
