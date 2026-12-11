--[[
    HARMONIE - Mercenary Is Life: Fitness pixel drawing (client).

    Owner 2026-12-11: "pictures instead of text, pixel art is fine; the muscle
    view not blocky". Everything here draws our own art (tools/gen_fit_pixel.py):
      D.icon(ui, name, x, y, size)      32 px interface icons (ic_<name>.png)
      D.exIcon(ui, exId, x, y, size)    64 px exercise pictures (ex_<id>.png)
      D.figure(ui, exId, t, x, y, s)    the LIVE pixel character of an exercise,
                                        t = 0 start pose .. 1 the hard end of a rep
                                        (HMLFitArt.POSES), s = screen px per art px
      D.bodyMap(ui, view, x, y, k, colorOf, sel)  the body (front "f" / back "b")
                                        with each muscle tinted (180 x 360 at k = 1)
      D.muscleAt(view, x, y, k, mx, my) which muscle is under the mouse (the
                                        generated click grid), or nil
      D.tip(ui, tip, C, font)           a hover box (tip = { text, x, y })
    The figure is drawn with rectangles on an art grid (no rotation primitive in
    the UI), the outline first, then the limbs, then the head.
]]--

require "HARMONIE_MIL_FitArt"

HMLFitDraw = HMLFitDraw or {}
local D = HMLFitDraw
local A = HMLFitArt

local cache = {}
function D.tex(name)
    if cache[name] == nil then
        cache[name] = (getTexture and getTexture("media/textures/MIL_UI/fit/" .. name .. ".png")) or false
    end
    return cache[name] or nil
end

function D.icon(ui, name, x, y, size, a, col)
    local t = D.tex("ic_" .. tostring(name))
    if not t then return false end
    col = col or { 1, 1, 1 }
    ui:drawTextureScaled(t, x, y, size, size, a or 1, col[1], col[2], col[3])
    return true
end
function D.exIcon(ui, exId, x, y, size, a)
    local t = D.tex("ex_" .. tostring(exId))
    if not t then return false end
    ui:drawTextureScaled(t, x, y, size, size, a or 1, 1, 1, 1)
    return true
end

-- ----------------------------------------------------------------- the live figure
-- the joints between pose a and pose b
function D.pose(exId, t)
    local p = A and A.POSES and A.POSES[exId]
    if not p then return nil end
    t = math.max(0, math.min(1, tonumber(t) or 0))
    local out = {}
    for k, va in pairs(p.a) do
        local vb = p.b[k] or va
        out[k] = { va[1] + (vb[1] - va[1]) * t, va[2] + (vb[2] - va[2]) * t }
    end
    for k, vb in pairs(p.b) do
        if not out[k] then out[k] = { vb[1], vb[2] } end
    end
    return out, p
end

local function rect(ui, ox, oy, s, x, y, w, h, col, a)
    ui:drawRect(ox + x * s, oy + y * s, w * s, h * s, a or 1, col[1], col[2], col[3])
end
local function stamp(ui, ox, oy, s, x, y, th, col)
    local r = math.floor(th / 2)
    ui:drawRect(ox + (x - r) * s, oy + (y - r) * s, th * s, th * s, 1, col[1], col[2], col[3])
end
local function seg(ui, ox, oy, s, a, b, th, col)
    local n = math.max(1, math.floor(math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2])) * 1.5 + 0.5))
    local lx, ly
    for i = 0, n do
        local t = i / n
        local x = math.floor(a[1] + (b[1] - a[1]) * t + 0.5)
        local y = math.floor(a[2] + (b[2] - a[2]) * t + 0.5)
        if x ~= lx or y ~= ly then
            stamp(ui, ox, oy, s, x, y, th, col)
            lx, ly = x, y
        end
    end
end
-- head rows: dy, x from, x to
local HEAD_OUT = { { -4, -2, 2 }, { -3, -3, 3 }, { -2, -4, 4 }, { -1, -4, 4 }, { 0, -4, 4 }, { 1, -4, 4 }, { 2, -4, 4 }, { 3, -3, 3 }, { 4, -2, 2 } }
local HEAD_IN = { { -3, -1, 1 }, { -2, -2, 2 }, { -1, -3, 3 }, { 0, -3, 3 }, { 1, -3, 3 }, { 2, -2, 2 }, { 3, -1, 1 } }

-- ox, oy = top left of the 32 x 32 art box; s = screen px per art px;
-- opts: shake (art px, x), glow (a colour drawn behind the body), floor (false = none)
function D.figure(ui, exId, t, ox, oy, s, opts)
    local j, p = D.pose(exId, t)
    if not j then return false end
    opts = opts or {}
    local C = A.COL
    local sx = opts.shake or 0
    if sx ~= 0 then
        for k, v in pairs(j) do j[k] = { v[1] + sx, v[2] } end
    end
    if opts.floor ~= false then rect(ui, ox, oy, s, 0, 31, 32, 1, C.floor, 0.9) end
    if p.prop == "box_feet" then rect(ui, ox, oy, s, 0, 21, 7, 10, C.box)
    elseif p.prop == "box_hands" then rect(ui, ox, oy, s, 18, 24, 10, 7, C.box)
    elseif p.prop == "wall" then rect(ui, ox, oy, s, 3, 0, 3, 31, C.box) end
    local limbs = A.LIMBS
    for _, l in ipairs(limbs) do
        local a, b = j[l[1]], j[l[2]]
        if a and b then seg(ui, ox, oy, s, a, b, l[3] + 2, C.outline) end
    end
    local hx, hy = math.floor(j.hd[1] + 0.5), math.floor(j.hd[2] + 0.5)
    for _, r in ipairs(HEAD_OUT) do rect(ui, ox, oy, s, hx + r[2], hy + r[1], r[3] - r[2] + 1, 1, C.outline) end
    for _, l in ipairs(limbs) do
        local a, b = j[l[1]], j[l[2]]
        if a and b then seg(ui, ox, oy, s, a, b, l[3], C[l[4]] or C.skin) end
    end
    for _, r in ipairs(HEAD_IN) do
        rect(ui, ox, oy, s, hx + r[2], hy + r[1], r[3] - r[2] + 1, 1, r[1] <= -2 and C.hair or C.skin)
    end
    return true
end

-- ----------------------------------------------------------------- body map
function D.mapSize(k) return A.MAP_W * A.MAP_SCALE * k, A.MAP_H * A.MAP_SCALE * k end
-- colorOf(muscleId) -> colour, alpha (nil = not drawn); sel = a muscle to outline
function D.bodyMap(ui, view, x, y, k, colorOf, sel, time)
    local W, H = D.mapSize(k)
    local base = D.tex("body_" .. view)
    if base then ui:drawTextureScaled(base, x, y, W, H, 1, 1, 1, 1) end
    local list = view == "f" and A.MUSCLES_F or A.MUSCLES_B
    for _, mid in ipairs(list) do
        local col, a = colorOf(mid)
        if col then
            local t = D.tex("m_" .. mid .. "_" .. view)
            if t then ui:drawTextureScaled(t, x, y, W, H, a or 0.85, col[1], col[2], col[3]) end
        end
    end
    if sel then
        local t = D.tex("m_" .. sel .. "_" .. view)
        if t then
            local pulse = 0.35 + 0.35 * (0.5 + 0.5 * math.sin((time or 0) * 6))
            ui:drawTextureScaled(t, x, y, W, H, pulse, 1, 1, 1)
        end
    end
    local ln = D.tex("lines_" .. view)
    if ln then ui:drawTextureScaled(ln, x, y, W, H, 1, 1, 1, 1) end
    return W, H
end
function D.muscleAt(view, x, y, k, mx, my)
    local px = A.MAP_SCALE * k
    local cx, cy = math.floor((mx - x) / px), math.floor((my - y) / px)
    if cx < 0 or cy < 0 or cx >= A.MAP_W or cy >= A.MAP_H then return nil end
    local s = view == "f" and A.MAP_F or A.MAP_B
    local i = cy * A.MAP_W + cx + 1
    local ch = s:sub(i, i)
    if ch == "" or ch == "." then return nil end
    return A.CODE[ch]
end
function D.onView(mid, view)
    local list = view == "f" and A.MUSCLES_F or A.MUSCLES_B
    for _, m in ipairs(list) do if m == mid then return true end end
    return false
end

-- ----------------------------------------------------------------- hover box
function D.tip(ui, tip, C, font, wrapFn)
    if not tip or not tip.text or tip.text == "" or tostring(tip.text):find("IGUI_", 1, true) then return end
    font = font or UIFont.Small
    local tm = getTextManager()
    local lines = wrapFn and wrapFn(tip.text, 320, font) or { tip.text }
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, tm:MeasureStringX(font, l)) end
    w = w + 16
    local lh = tm:getFontHeight(font) + 2
    local h = #lines * lh + 10
    local x = math.max(4, math.min(ui.width - w - 4, tip.x))
    local y = tip.y
    if y + h > ui.height - 4 then y = math.max(4, tip.y - h - 30) end
    ui:drawRect(x, y, w, h, 0.97, C.header[1], C.header[2], C.header[3])
    ui:drawRectBorder(x, y, w, h, 1, C.border[1], C.border[2], C.border[3])
    for i, l in ipairs(lines) do
        ui:drawText(l, x + 9, y + 6 + (i - 1) * lh, 0, 0, 0, 0.8, font)
        ui:drawText(l, x + 8, y + 5 + (i - 1) * lh, C.text[1], C.text[2], C.text[3], 1, font)
    end
end

return D
