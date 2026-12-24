#!/usr/bin/env python3
"""HARMONIE - Life With Style 1.8.0: pixel art of the Battered Gift Box window.

Everything is drawn here by code (numpy + Pillow; nothing copied). Art is made
on a 1x pixel grid and saved doubled, so a "pixel" is a crisp 2 x 2 block in
the 960 x 600 window. Shading = few light steps with an ordered (Bayer) dither.

Writes 42/media/ui/LWS_Gift/*.png and the item icons in 42/media/textures:
  Item_LWSG_GiftBox, Item_LWSG_PeekGlasses, Item_LWSPet_RedBuck, Item_LWS_FootballPaint
    /usr/bin/python3 tools/gen_gift_art.py [--sheet out.png]
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(os.path.dirname(HERE), "42", "media")
UI = os.path.join(MEDIA, "ui", "LWS_Gift")
TEX = os.path.join(MEDIA, "textures")
os.makedirs(UI, exist_ok=True)
MADE = {}

B4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32


def bayer(h, w):
    return np.tile(B4, (h // 4 + 1, w // 4 + 1))[:h, :w]


def steps(v, n):
    """0..1 -> n steps, dithered"""
    h, w = v.shape
    return np.floor(np.clip(v, 0, 1) * n + bayer(h, w) * 0.98) / n


def hexc(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def save(name, rgba, folder=UI, k=2, colors=None):
    a = np.clip(rgba * 255 + 0.5, 0, 255).astype(np.uint8)
    im = Image.fromarray(a, "RGBA")
    if k > 1:
        im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    if colors:
        im = im.convert("RGB").quantize(colors, dither=Image.NONE)
    path = os.path.join(folder, name + ".png")
    im.save(path, optimize=True)
    MADE[name] = im.convert("RGBA")
    return im


def grid(h, w):
    y, x = np.mgrid[0:h, 0:w]
    return x + 0.5, y + 0.5


def rng(seed):
    return np.random.RandomState(seed)


def noise(h, w, cell, seed):
    r = rng(seed).rand(h // cell + 2, w // cell + 2)
    y, x = np.mgrid[0:h, 0:w] / cell
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return ((r[yi, xi] * (1 - fx) + r[yi, xi + 1] * fx) * (1 - fy) + (r[yi + 1, xi] * (1 - fx) + r[yi + 1, xi + 1] * fx) * fy)


# ------------------------------------------------------------------- the box
BOXES = [
    dict(paper="b3202c", paper2="d8424a", pat="stars", ribbon="e8b53a", ribbon2="fbe08a", tape=(0.70, 0.62), tear=(0.92, 0.95), seed=3),
    dict(paper="1f6b45", paper2="38925f", pat="stripes", ribbon="c92a34", ribbon2="f0656c", tape=(0.22, 0.30), tear=(0.06, 0.92), seed=8),
    dict(paper="2b4a9a", paper2="4a72c8", pat="flakes", ribbon="c9d4e6", ribbon2="ffffff", tape=(0.76, 0.28), tear=(0.55, 1.0), seed=14),
]
DENTS = {   # centre, radius, push (art px): crushed corners and a caved-in side
    3: [((17, 40), 13, (7, 6)), ((90, 60), 11, (-6, 1)), ((52, 92), 10, (1, -4)), ((78, 34), 9, (-2, 5))],
    8: [((90, 36), 14, (-8, 6)), ((16, 74), 12, (6, 0)), ((40, 38), 9, (0, 5)), ((72, 95), 9, (-3, -4))],
    14: [((50, 33), 13, (0, 7)), ((15, 88), 12, (6, -4)), ((90, 80), 12, (-6, -3)), ((14, 44), 8, (4, 2))],
}


def face(x, y, o, u, v):
    """affine coordinates of a point in a parallelogram face"""
    det = u[0] * v[1] - u[1] * v[0]
    dx, dy = x - o[0], y - o[1]
    return (dx * v[1] - dy * v[0]) / det, (dy * u[0] - dx * u[1]) / det


def pattern(kind, s, t, seed):
    if kind == "stripes":
        return ((s * 6 + t * 5) % 2) < 0.8
    if kind == "stars":
        a, b = (s * 5 + (np.floor(t * 4) % 2) * 0.5) % 1 - 0.5, (t * 4) % 1 - 0.5
        return (np.abs(a) + np.abs(b) < 0.17) | ((np.abs(a) < 0.045) & (np.abs(b) < 0.32)) | ((np.abs(b) < 0.05) & (np.abs(a) < 0.3))
    a, b = (s * 4 + (np.floor(t * 3) % 2) * 0.5) % 1 - 0.5, (t * 3) % 1 - 0.5
    r = np.hypot(a, b)
    an = np.arctan2(b, a)
    return ((np.abs(np.sin(an * 3)) < 0.35) & (r < 0.33)) | (r < 0.08)


def box(cfg, size=100, tilt=0.0, part="all", scale=1.0, off=(0, 0), squash=0.0):
    """part: all / body (open, no lid) / lid"""
    gx, gy = grid(size, size)
    x, y = (gx - off[0]) / scale, (gy - off[1]) / scale
    # tilt about the bottom middle
    c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    px, py = 53, 93
    dx, dy = x - px, y - py
    x, y = px + dx * c + dy * s, py - dx * s + dy * c
    y = 93 + (y - 93) * (1 + squash)
    xs, ys = x.copy(), y.copy()
    for (cx, cy), r, (ax, ay) in DENTS[cfg["seed"]]:
        g = np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / (r * r)))
        xs -= ax * g
        ys -= ay * g
    H, W = x.shape
    rgb = np.zeros((H, W, 3))
    lit = np.zeros((H, W))
    a = np.zeros((H, W), bool)
    crumple = noise(H, W, max(2, int(9 * scale)), cfg["seed"]) + 0.6 * noise(H, W, max(2, int(4 * scale)), cfg["seed"] + 1)
    gyy, gxx = np.gradient(crumple)
    crease = np.clip((gxx * 2.2 + gyy * 1.6) * 2.0 * scale, -0.2, 0.2)
    card = hexc("a9794a")

    def put(m, col, l):
        rgb[m] = col[m] if getattr(col, "ndim", 1) == 3 else col
        lit[m] = (l[m] if isinstance(l, np.ndarray) else l)
        a[m] = True

    def paper(S, T, m, light, su=1.0):
        base = np.where(pattern(cfg["pat"], S * su, T, cfg["seed"])[..., None], hexc(cfg["paper2"]), hexc(cfg["paper"]))
        put(m, base, light + crease)

    def ribbon(m, light, shade=0.0):
        base = np.where((((x + y) % 5) < 1.4)[..., None], hexc(cfg["ribbon2"]), hexc(cfg["ribbon"]))
        put(m, base, light + shade + crease * 0.5)

    if part in ("all", "body"):
        S, T = face(xs, ys, (16, 44), (54, 5), (0, 46))
        m = (S >= 0) & (S <= 1) & (T >= 0) & (T <= 1)
        if part == "body":       # the open top: dark inside, its back wall
            Si, Ti = face(xs, ys, (16, 44), (54, 5), (18, -8))
            mi = (Si >= 0) & (Si <= 1) & (Ti >= 0) & (Ti <= 1)
            put(mi, card * 0.45, 0.35 + 0.3 * Ti)
        paper(S, T, m, 0.80 - 0.22 * T)
        ribbon(m & (np.abs(S - 0.5) < 0.085), 0.86 - 0.22 * T)
        # a torn corner: cardboard under the paper
        tx, ty = cfg["tear"]
        r = np.hypot((S - tx) * 1.2, T - ty) + 0.10 * noise(H, W, 3, cfg["seed"] + 7)
        put(m & (r < 0.26), np.where((r < 0.21)[..., None], card, hexc("f2e6d2")), 0.72 + crease)
        put(m & (r < 0.09), hexc("3a2718"), 0.5)
        # duct tape, a cross of it
        ax, ay = cfg["tape"]
        for ang in (0.5, -0.7):
            ca, sa = math.cos(ang), math.sin(ang)
            p, q = (S - ax) * 54 * ca + (T - ay) * 46 * sa, -(S - ax) * 54 * sa + (T - ay) * 46 * ca
            put(m & (np.abs(p) < 9) & (np.abs(q) < 2.6), hexc("a7adb5"), 0.78 + 0.14 * np.sin(p * 2.2) + crease * 0.6)
        # mud splashes at the bottom
        put(m & (T > 0.86 - 0.16 * noise(H, W, 5, cfg["seed"] + 9)) & (noise(H, W, 3, cfg["seed"] + 4) > 0.52), hexc("5a4230"), 0.6)
        S, T = face(xs, ys, (70, 49), (18, -8), (0, 46))
        m = (S >= 0) & (S <= 1) & (T >= 0) & (T <= 1)
        paper(S, T, m, 0.46 - 0.14 * T, 0.45)
        ribbon(m & (np.abs(S - 0.5) < 0.13), 0.50 - 0.14 * T)
    if part in ("all", "lid"):
        # top
        S, T = face(xs, ys, (12, 34), (59, 5), (20, -9))
        m = (S >= 0) & (S <= 1) & (T >= 0) & (T <= 1)
        paper(S, T, m, 0.98 - 0.08 * S, 1.0)
        ribbon(m & ((np.abs(S - 0.5) < 0.085) | (np.abs(T - 0.5) < 0.16)), 1.0)
        # front band, side band
        S, T = face(xs, ys, (12, 34), (59, 5), (0, 13))
        m = (S >= 0) & (S <= 1) & (T >= 0) & (T <= 1)
        paper(S, T * 0.3, m, 0.90 - 0.2 * T)
        ribbon(m & (np.abs(S - 0.5) < 0.085), 0.95 - 0.2 * T)
        S, T = face(xs, ys, (71, 39), (20, -9), (0, 13))
        m = (S >= 0) & (S <= 1) & (T >= 0) & (T <= 1)
        paper(S, T * 0.3, m, 0.54 - 0.12 * T, 0.45)
        ribbon(m & (np.abs(S - 0.5) < 0.13), 0.58)
        # the bow, one loop crushed
        bx, by = 52, 29
        for sx, ang, rx, ry in ((-1, -0.42, 12, 7.5), (1, 0.30, 11, 5.4)):
            ca, sa = math.cos(ang), math.sin(ang)
            ex, ey = x - (bx + sx * 12.5), y - (by - (7 if sx < 0 else 5))
            p, q = ex * ca - ey * sa * -1, -ex * sa * 1 + ey * ca
            d = (p / rx) ** 2 + (q / ry) ** 2
            m = d <= 1
            ribbon(m, 0.95 - 0.35 * (q / ry))
            put(m & ((p / (rx * 0.55)) ** 2 + ((q + 0.4) / (ry * 0.45)) ** 2 <= 1), hexc(cfg["ribbon"]) * 0.45, 0.62)
        for sx, lx, ly in ((-1, -13, 10), (1, 15, 8)):
            t = np.clip(((x - bx) * lx + (y - by) * ly) / (lx * lx + ly * ly), 0, 1.15)
            d = np.hypot(x - (bx + lx * t), y - (by + ly * t + 2.2 * np.sin(t * 5)))
            ribbon((d < 2.6) & (t > 0.05) & (t < 1.12), 0.84)
        ribbon(np.hypot((x - bx) / 5.2, (y - by + 1) / 4.4) <= 1, 1.0 - 0.05 * (y - by))
    out = np.zeros((H, W, 4))
    L = 0.30 + 0.80 * steps(np.clip(lit, 0, 1), 7)
    cool = np.stack([L ** 1.15, L ** 1.22, L ** 0.95], -1)
    out[..., :3] = np.clip(rgb * cool, 0, 1)
    out[..., 3] = a
    outline(out, (0.09, 0.05, 0.08))
    return out


def outline(img, col, a=1.0):
    m = img[..., 3] > 0
    e = np.zeros_like(m)
    e[1:] |= m[:-1]; e[:-1] |= m[1:]; e[:, 1:] |= m[:, :-1]; e[:, :-1] |= m[:, 1:]
    e &= ~m
    img[e, :3] = col
    img[e, 3] = a


# ------------------------------------------------------------------- the room
W0, H0 = 480, 300
WIN = (196, 34, 284, 116)     # the window's glass (Lua lets it snow in there)
FIRE = (366, 150, 430, 210)   # the fireplace opening
BULBS = []                    # tree + garland light bulbs: x, y, colour index
BCOL = [hexc("ff4a3c"), hexc("ffc83c"), hexc("4ce07a"), hexc("4ab4ff")]


def poly(shape, pts, k=1):
    im = Image.new("1", (shape[1], shape[0]))
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
    return np.array(im)


def line(shape, pts, w):
    im = Image.new("1", (shape[1], shape[0]))
    ImageDraw.Draw(im).line([tuple(p) for p in pts], fill=1, width=w, joint="curve")
    return np.array(im)


def room():
    """the still room (its window is a hole), and the parts that move: the night
    outside, the zombie, the tree, the stockings, the candle flames"""
    LAY = {}
    def mark(name, al, em):           # -> what changed since the last mark
        now = np.concatenate([al, em], -1)
        if name:
            LAY[name] = (np.abs(now - LAY["_"]) > 1e-9).any(-1)
        LAY["_"] = now
    sh = (H0, W0)
    x, y = grid(H0, W0)
    al = np.zeros((H0, W0, 3))
    em = np.zeros((H0, W0, 3))            # gives its own light
    sd = np.ones(sh)                      # own shading
    FL = 200
    # wallpaper: damask on deep green
    al[:] = hexc("4d7060")
    u, v = (x + 12 * (np.floor(y / 24) % 2)) % 24 - 12, y % 24 - 12
    dam = (np.abs(u) / 5 + np.abs(v) / 9 < 1) & ~(np.abs(u) / 3 + np.abs(v) / 6 < 1)
    al[dam | (np.hypot(u, v) < 1.6)] = hexc("6b9178")
    al[(noise(H0, W0, 14, 5) > 0.74) & (y < 160)] *= 0.86     # damp spots: two years after
    # a crack in the plaster
    al[line(sh, [(312, 0), (308, 14), (316, 26), (311, 40), (318, 52)], 1)] = hexc("1f2f2a")
    # wainscot
    m = y > 150
    al[m] = hexc("7a4a2c")
    al[m & ((x % 40) < 2)] = hexc("4a2a18")
    al[(y > 150) & (y < 156)] = hexc("a3683c")
    al[(y > 190) & (y < FL)] = hexc("8a5632")
    al[(y > 162) & (y < 184) & ((x % 40) > 8) & ((x % 40) < 34)] = hexc("8d5735")
    sd[(y > 162) & (y < 164) & ((x % 40) > 8) & ((x % 40) < 34)] = 0.7
    # floor planks in perspective
    m = y >= FL
    t = (y - FL) / (H0 - FL)
    rows = np.floor(np.sqrt(np.clip(t, 0, 1)) * 7)
    al[m] = hexc("8a5a36")
    px = (x - 240) / (0.55 + 0.75 * t)
    al[m & (rows % 2 == 0)] = hexc("7c4f2f")
    seam = (np.abs(((px + rows * 57) % 110)) < 1.2) | (np.abs(np.sqrt(np.clip(t, 0, 1)) * 7 - np.round(np.sqrt(np.clip(t, 0, 1)) * 7)) < 0.045)
    al[m & seam] = hexc("3f2617")
    al[m] *= (0.86 + 0.28 * noise(H0, W0, 3, 21))[m][:, None]
    sd[(y >= FL) & (y < FL + 3)] = 0.55
    # rug
    e = ((x - 240) / 196) ** 2 + ((y - 256) / 41) ** 2
    for lim, col in ((1.0, "e8d3a8"), (0.93, "8e1f2a"), (0.72, "e8d3a8"), (0.68, "a92a34"), (0.30, "e8d3a8"), (0.26, "8e1f2a")):
        al[e < lim] = hexc(col)
    an = np.arctan2((y - 256) / 41, (x - 240) / 196)
    al[(e < 0.90) & (e > 0.75) & ((an * 14 / math.pi) % 1 < 0.35)] = hexc("e0b75a")
    al[(e < 0.62) & (e > 0.40) & (np.abs((an * 8 / math.pi) % 1 - 0.5) < (e - 0.40) * 1.6)] = hexc("6f1620")
    al[(e < 1.0) & (((x + y) % 3) < 1)] *= 0.93
    # ---- window: a snowy night, a zombie in a Santa hat walks by, boards on it
    wx0, wy0, wx1, wy1 = WIN
    m = (x > wx0 - 8) & (x < wx1 + 8) & (y > wy0 - 8) & (y < wy1 + 8)
    al[m] = hexc("b98a5a")
    sd[m & ((x > wx1 + 4) | (y > wy1 + 4))] = 0.7
    g = (x > wx0) & (x < wx1) & (y > wy0) & (y < wy1)
    k = steps((y - wy0) / (wy1 - wy0), 8)
    sky = hexc("131b45") * (1 - k[..., None]) + hexc("4c5f9c") * k[..., None]
    al[g] = 0
    em[g] = sky[g]
    r = rng(4)
    for _ in range(26):
        sx, sy = r.randint(wx0 + 2, wx1 - 2), r.randint(wy0 + 2, wy0 + 46)
        em[sy, sx] = hexc("e9efff") * (0.5 + 0.5 * r.rand())
    md = np.hypot(x - 262, y - 54)
    em[g & (md < 9)] = hexc("f7f1d2")
    em[g & (md < 9) & (np.hypot(x - 266, y - 51) < 8)] = hexc("e3dcb6")
    em[g & (md >= 9) & (steps(np.clip(1.5 - md / 14, 0, 1), 3) > 0.3)] = hexc("36447e")
    for cx, h, c in ((206, 40, "1c2a4a"), (222, 30, "24365a"), (240, 36, "1c2a4a"), (276, 44, "1a2644")):
        for i in range(4):
            top = wy1 - 6 - h + i * h / 4.5
            t0 = poly(sh, [(cx, top), (cx - 5 - i * 3, top + h / 2.6), (cx + 5 + i * 3, top + h / 2.6)]) & g
            em[t0] = hexc(c)
            em[t0 & (np.roll(~t0, 2, 0))] = hexc("9fb2dc")
    em[g & (y > wy1 - 9 + 2 * np.sin(x / 9))] = hexc("c8d6f4")
    night = em.copy()
    # zombie outside
    z = np.zeros(sh, bool)
    for p in ([(250, 84), (257, 84), (258, 101), (249, 101)], [(250, 100), (253, 100), (252, 111), (249, 111)], [(255, 100), (258, 100), (260, 111), (257, 111)],
              [(256, 86), (268, 84), (268, 87), (257, 90)], [(255, 90), (266, 92), (266, 94), (255, 94)]):
        z |= poly(sh, p)
    z |= np.hypot(x - 254.5, y - 79) < 4.6
    em[z & g] = hexc("0d1428")
    em[poly(sh, [(250, 77), (259, 77), (247, 68)]) & g] = hexc("9a2430")
    em[g & (y > 76) & (y < 78.5) & (x > 249.5) & (x < 259.5)] = hexc("cdd6ea")
    em[g & (np.hypot(x - 247, y - 68) < 1.8)] = hexc("cdd6ea")
    em[79, 256] = em[79, 253] = hexc("ff5040")
    em[g] = night[g]                  # he walks: zombie_frames()
    hole = g.copy()
    # frost, mullions, boards
    fr = g & ((x - wx0 < 7 * noise(H0, W0, 5, 2)) | (wx1 - x < 7 * noise(H0, W0, 5, 3)) | (wy1 - y < 8 * noise(H0, W0, 5, 6)))
    em[fr] = hexc("a9bde6")
    hole &= ~fr
    m = g & ((np.abs(x - 240) < 2) | (np.abs(y - 72) < 1.6))
    em[m] = 0
    al[m] = hexc("a87a4c")
    hole &= ~m
    for (ax, ay), (bx, by) in (((186, 56), (296, 42)), ((184, 92), (297, 104))):
        d = np.array([bx - ax, by - ay], float)
        n = np.array([-d[1], d[0]]) / np.hypot(*d)
        b = poly(sh, [(ax - n[0] * 5, ay - n[1] * 5), (bx - n[0] * 5, by - n[1] * 5), (bx + n[0] * 5, by + n[1] * 5), (ax + n[0] * 5, ay + n[1] * 5)])
        em[b] = 0
        al[b] = hexc("8d6844")
        hole &= ~b
        gr = ((x - ax) * n[0] + (y - ay) * n[1])
        al[b & (np.abs((gr + 1.5 * np.sin(x / 11)) % 3.3) < 0.8)] = hexc("6c4c30")
        sd[b & (gr > 3.6)] = 0.55
        sd[b & (gr < -3.8)] = 1.25
        for nx in (ax + 5, bx - 5):
            ny = ay + (by - ay) * (nx - ax) / (bx - ax)
            al[np.hypot(x - nx, y - ny) < 1.4] = hexc("d2d6da")
    m = (x > wx0 - 13) & (x < wx1 + 13) & (y > wy1 + 7) & (y < wy1 + 13)
    al[m] = hexc("c89a66")
    al[(x > wx0 - 10) & (x < wx1 + 8) & (y > wy1 + 5 - 2 * noise(H0, W0, 9, 9)) & (y < wy1 + 8)] = hexc("eef4ff")
    # ---- fireplace
    fx0, fy0, fx1, fy1 = FIRE
    m = (x > 344) & (x < 452) & (y > 122) & (y < 214)
    row = np.floor(y / 6)
    bx_ = (x + 6 * (row % 2)) % 13
    al[m] = hexc("9a5140")
    bn = rng(6).rand(80, 60)
    al[m] *= (0.82 + 0.36 * bn[row.astype(int) % 80, ((x + 6 * (row % 2)) / 13).astype(int) % 60])[m][:, None]
    al[m & ((bx_ < 1) | (y % 6 < 1))] = hexc("5a4038")
    chim = (x > 356) & (x < 440) & (y <= 122)
    al[chim] = hexc("8a4a3b")
    al[chim] *= (0.80 + 0.34 * bn[row.astype(int) % 80, ((x + 6 * (row % 2)) / 13).astype(int) % 60])[chim][:, None]
    al[chim & ((bx_ < 1) | (y % 6 < 1))] = hexc("4d3630")
    o = (x > fx0) & (x < fx1) & (y > fy0 + 12) & (y < fy1) | (((x - 398) / 32) ** 2 + ((y - fy0 - 12) / 13) ** 2 < 1)
    al[o] = hexc("2a1814")
    sd[o] = 0.8
    ar = (((x - 398) / 38) ** 2 + ((y - fy0 - 12) / 19) ** 2 < 1) & ~o & (y < fy0 + 12)
    al[ar] = hexc("c9b8a4")
    al[ar & ((np.arctan2(y - fy0 - 12, x - 398) * 9 / math.pi) % 1 < 0.12)] = hexc("6d5c50")
    for cx, cy, w in ((384, 205, 15), (411, 205, 15), (398, 200, 17)):
        lg = (np.abs(x - cx) < w) & (np.abs(y - cy) < 4)
        al[lg] = hexc("6a4022")
        al[lg & (np.abs(y - cy) < 1)] = hexc("8d5a30")
        en = np.hypot((x - cx - w) / 0.7, y - cy) < 4
        al[en] = hexc("d2a36a")
        al[en & (np.hypot((x - cx - w) / 0.7, y - cy) < 2)] = hexc("8d5a30")
    m = (x > 338) & (x < 458) & (y > 208) & (y < 218)
    al[m] = hexc("8f8780")
    sd[m & (y > 214)] = 0.6
    # mantel
    m = (x > 334) & (x < 462) & (y > 112) & (y < 123)
    al[m] = hexc("a3683c")
    sd[m & (y > 119)] = 0.55
    sd[m & (y < 114)] = 1.3
    # candles, clock, a framed photo
    for cx, h in ((346, 16), (354, 11), (446, 14)):
        m = (np.abs(x - cx) < 3) & (y > 112 - h) & (y <= 112)
        al[m] = hexc("f1e4c6")
        sd[m & (x > cx + 1)] = 0.7
    m = np.hypot(x - 398, y - 98) < 13
    al[m] = hexc("7a4a2c")
    m = np.hypot(x - 398, y - 98) < 10.5
    al[m] = hexc("f3ead2")
    al[line(sh, [(398, 98), (398, 90)], 1) | line(sh, [(398, 98), (394, 92)], 1)] = hexc("2a1c18")
    for i in range(12):
        an = i * math.pi / 6
        al[int(98 + 9 * math.sin(an)), int(398 + 9 * math.cos(an))] = hexc("2a1c18")
    # stockings
    mark(None, al, em)
    al0, sd0 = al.copy(), sd.copy()
    for cx, c in ((358, "b3202c"), (376, "1f6b45"), (421, "b3202c"), (439, "2b4a9a")):
        s = (np.abs(x - cx) < 4.5) & (y > 124) & (y < 142) | (((x - cx + 3) / 8.5) ** 2 + ((y - 143) / 4.6) ** 2 < 1)
        al[s] = hexc(c)
        sd[s & (x > cx + 2)] = 0.72
        al[s & (((x - cx + 9) / 4) ** 2 + ((y - 144) / 4.6) ** 2 < 1)] = hexc("f1ece2")
        al[(np.abs(x - cx) < 5.5) & (y > 122) & (y < 128)] = hexc("f5f1ea")
        al[(np.abs(x - cx) < 5.5) & (y > 122) & (y < 128) & ((x + y) % 3 < 1)] = hexc("d6cfc4")
    mark("socks", al, em)
    al1, sd1, em1 = al.copy(), sd.copy(), em.copy()
    # ---- the tree
    trunk = (np.abs(x - 88) < 7) & (y > 196) & (y < 216)
    al[trunk] = hexc("5d3b22")
    pot = poly(sh, [(68, 208), (108, 208), (103, 228), (73, 228)])
    al[pot] = hexc("a3372c")
    al[pot & (y < 212)] = hexc("d2a24a")
    sd[pot & (x > 94)] = 0.6
    r = rng(12)
    tree = np.zeros(sh, bool)
    for i in range(9):
        cy = 44 + i * 18.5
        hw = 10 + i * 7.4
        for q in range(int(hw * 3.4)):
            bx = r.uniform(-1, 1)
            x0, y0 = 88 + bx * hw * 0.25, cy - 12 + abs(bx) * 6
            x1, y1 = 88 + bx * hw, cy + 8 + 7 * abs(bx) ** 1.5 + r.uniform(-2, 3)
            b = line(sh, [(x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2 - 1), (x1, y1)], 2)
            tone = r.choice(["1d5238", "266646", "2f7a53", "184630"], p=[.33, .33, .18, .16])
            al[b] = hexc(tone)
            em[b] = 0
            sd[b] = 0.78 + 0.35 * r.rand() + (0.15 if bx < 0 else -0.1)
            tree |= b
    # snow-like tinsel swags and baubles
    for i in range(1, 8):
        cy, hw = 50 + i * 19, (10 + i * 7.4) * 0.80
        t = (x - (88 - hw)) / (2 * hw)
        sw = (t > 0) & (t < 1) & (np.abs(y - (cy + 7 * 4 * t * (1 - t) - 4 * (0.5 - t) * (1 if i % 2 else -1))) < 1.3) & tree
        al[sw] = hexc("e6bf58")
        sd[sw] = 0.9 + 0.5 * (((x + y) % 3) < 1)[sw]
    cols = ["d2303a", "e8b53a", "4a72c8", "c9d4e6", "a63ab0"]
    for i in range(34):
        lv = r.uniform(1, 8.6)
        hw = (10 + lv * 7.4) * 0.82
        cx, cy = 88 + r.uniform(-1, 1) * hw, 48 + lv * 18.5 + r.uniform(-3, 5)
        if i % 2 == 0:
            BULBS.append((int(cx), int(cy), i // 2 % 4))
            continue
        d = np.hypot(x - cx, y - cy)
        al[d < 3.6] = hexc(cols[i % 5])
        em[d < 3.6] = 0
        sd[d < 3.6] = (1.15 - 0.16 * ((x - cx) + (y - cy)))[d < 3.6]
        al[int(cy - 1), int(cx - 1)] = hexc("ffffff")
        sd[int(cy - 1), int(cx - 1)] = 1.6
    star = np.zeros(sh, bool)
    pts = []
    for i in range(10):
        an = -math.pi / 2 + i * math.pi / 5
        rr = 11 if i % 2 == 0 else 4.6
        pts.append((88 + rr * math.cos(an), 30 + rr * math.sin(an)))
    star = poly(sh, pts)
    em[star] = hexc("ffd84e")
    em[star & (x > 89)] = hexc("eaa52c")
    em[np.hypot(x - 86, y - 28) < 2] = hexc("fff6c4")
    mark("tree", al, em)
    al2, sd2, em2 = al.copy(), sd.copy(), em.copy()
    al, sd, em = al1, sd1, em1        # the room goes on without the tree ...
    s_ = LAY["socks"]
    al3, sd3 = al.copy(), sd.copy()
    al[s_], sd[s_] = al0[s_], sd0[s_]   # ... and without the stockings
    n_tree = len(BULBS)
    # garland along the ceiling
    for i in range(6):
        x0 = i * 80
        t = (x - x0) / 80
        yy = 3 + 17 * 4 * t * (1 - t) * 0.8
        n = 3.2 + 2.2 * noise(H0, W0, 2, 33)
        g0 = (t >= 0) & (t < 1) & (np.abs(y - yy) < n)
        al[g0] = hexc("24603f")
        em[g0] = 0
        al[g0 & (noise(H0, W0, 2, 35) > 0.62)] = hexc("3a8a5c")
        sd[g0] = 0.95
        for j in range(5):
            tt = (j + 0.5) / 5
            BULBS.append((int(x0 + 80 * tt), int(3 + 17 * 4 * tt * (1 - tt) * 0.8 + 4), (i * 5 + j) % 4))
    for bx, by, c in BULBS[n_tree:]:
        al[by - 1:by + 1, bx - 1:bx + 1] = BCOL[c] * 0.6
    TREE_BULBS[:] = BULBS[:n_tree]
    del BULBS[:n_tree]
    # ---- light: cool night + warm fire + tree glow
    df = np.hypot((x - 398) / 1.25, y - 190)
    fire = steps(np.clip(1.10 - df / 215, 0, 1) ** 1.7, 9)
    tr = steps(np.clip(1 - np.hypot(x - 88, y - 110) / 150, 0, 1) ** 1.4, 7)
    cn = sum(np.clip(1 - np.hypot(x - cx, y - 92) / 60, 0, 1) for cx in (348, 446))
    cn = steps(np.clip(cn, 0, 1) ** 1.5, 5)
    moon = steps(np.clip(1 - np.hypot((x - 236) / 1.3, (y - 238) / 0.9) / 100, 0, 1), 5) * (y > FL)
    L = np.zeros((H0, W0, 3))
    L[:] = (0.33, 0.33, 0.47)
    L += fire[..., None] * np.array([1.22, 0.66, 0.30])
    L += tr[..., None] * np.array([0.34, 0.30, 0.14])
    L += cn[..., None] * np.array([0.42, 0.28, 0.10])
    L += moon[..., None] * np.array([0.10, 0.13, 0.22])
    vig = 1 - 0.36 * steps(np.clip((np.hypot((x - 240) / 300, (y - 160) / 200) - 0.55) * 1.5, 0, 1), 6)
    def lit(al, sd, em):
        img = np.clip(al * L * sd[..., None] * vig[..., None], 0, 1)
        e = em.sum(-1) > 0
        img[e] = em[e]
        o = np.ones((H0, W0, 4))
        o[..., :3] = np.clip(img, 0, 1)
        return o
    out = lit(al, sd, em)
    out[hole, 3] = 0
    save("room", out)
    # the night outside, a little wider than the glass so it can drift
    n0 = np.ones((wy1 - wy0, wx1 - wx0 + 16, 4))
    c0 = night[wy0:wy1, wx0 + 1:wx1 - 1]
    c0 = np.where((c0.sum(-1) > 0)[..., None], c0, hexc("131b45"))
    n0[:, 9:9 + c0.shape[1], :3] = c0
    n0[:, :9, :3] = c0[:, 8::-1][:, :9]
    k0 = n0.shape[1] - 9 - c0.shape[1]
    n0[:, -k0:, :3] = c0[:, ::-1][:, :k0]
    save("night", n0)
    # the tree sways: its rows lean, more towards the top (5 frames)
    o = lit(al2, sd2, em2)
    o[~LAY["tree"], 3] = 0
    x0, y0, x1, y1 = TREE_BOX
    for f in range(5):
        q = np.zeros((y1 - y0, x1 - x0, 4))
        for r_ in range(y1 - y0):
            q[r_] = np.roll(o[y0 + r_, x0:x1], lean(f, y0 + r_), 0)
        save("tree%d" % f, q)
    # stockings: swing from the mantel (3 frames)
    o = lit(al3, sd3, em1)
    o[~s_, 3] = 0
    for i, cx in enumerate((358, 376, 421, 439)):
        for f in range(3):
            q = np.zeros((28, 30, 4))
            for r_ in range(28):
                q[r_] = np.roll(o[121 + r_, cx - 15:cx + 15], int(round((f - 1) * r_ / 10.0)), 0)
            save("sock%d_%d" % (i, f), q)


TREE_BULBS = []
TREE_BOX = (10, 14, 172, 232)         # x0, y0, x1, y1 of the tree's picture


def lean(f, y):
    """how far a row of the tree leans in frame f (Lua uses the same for its bulbs)"""
    return int(round((f - 2) * 1.6 * max(0.0, (205 - y) / 190.0) ** 1.4))


def small_movers():
    # candle flames, 4 frames
    x, y = grid(14, 9)
    for f in range(4):
        o = np.zeros((14, 9, 4))
        dx = (0, 0.7, 0, -0.7)[f]
        h = (5.2, 4.6, 5.6, 4.8)[f]
        cx = 4.5 + dx * (12 - y) / 5
        m = (np.abs(x - cx) < 2.2 * np.clip((y - (12 - 2 * h)) / h, 0, 1)) & (y < 12.5)
        o[m] = (*hexc("ffb43c"), 1)
        o[m & (np.abs(x - cx) < 1.2) & (y > 7)] = (*hexc("fff3b8"), 1)
        save("flame%d" % f, o)
    # the zombie in the Santa hat shuffles by, 4 steps
    for f in range(4):
        sh = (50, 34)
        x, y = grid(*sh)
        o = np.zeros((*sh, 4))
        a = (3, 0, -3, 0)[f]
        b = (0, -1, 0, -1)[f]
        z = np.zeros(sh, bool)
        for p in ([(11, 18), (18, 18), (19, 35), (10, 35)], [(11, 34), (14, 34), (13 + a, 48), (10 + a, 48)], [(16, 34), (19, 34), (20 - a, 48), (17 - a, 48)],
                  [(17, 20), (30, 17 - b), (30, 20 - b), (18, 24)], [(16, 24), (28, 25 + b), (28, 28 + b), (16, 28)]):
            z |= poly(sh, [(px, py + b) for px, py in p])
        z |= np.hypot(x - 15.5, y - 13 - b) < 4.8
        o[z] = (*hexc("0d1428"), 1)
        o[z & np.roll(~z, 1, 1)] = (*hexc("2a3a66"), 1)
        o[poly(sh, [(11, 11 + b), (20, 11 + b), (8, 2 + b)])] = (*hexc("9a2430"), 1)
        o[(np.abs(y - 11 - b) < 1) & (np.abs(x - 15.5) < 5.4)] = (*hexc("cdd6ea"), 1)
        o[np.hypot(x - 8, y - 3 - b) < 1.9] = (*hexc("cdd6ea"), 1)
        o[13 + b, 17] = o[13 + b, 14] = (*hexc("ff5040"), 1)
        save("walker%d" % f, o)
    # the cookie that comes with every box
    x, y = grid(24, 24)
    o = np.zeros((24, 24, 4))
    d = np.hypot(x - 12, y - 12.5) + 0.9 * noise(24, 24, 4, 3)
    m = (d < 10.6) & (np.hypot(x - 21.5, y - 5) > 4.6)
    l = steps(np.clip(1.05 - ((x - 6) + (y - 5)) / 40 + 0.25 * (noise(24, 24, 3, 8) - 0.5), 0, 1), 6)
    o[m, :3] = np.clip(hexc("d99a4e") * (0.5 + 0.6 * l)[..., None], 0, 1)[m]
    for cx, cy in ((8, 8), (14, 7), (6.5, 14), (12.5, 13), (17.5, 14.5), (10.5, 18.5), (16, 19)):
        o[m & (np.hypot(x - cx, y - cy) < 1.9), :3] = hexc("4a2616")
        o[int(cy) - 1, int(cx) - 1, :3] = hexc("8a5236")
    o[m, 3] = 1
    outline(o, (0.22, 0.10, 0.05))
    save("cookie", o)


def positions():
    """where the moving parts are, for the window (client/.../LWS_GiftArt.lua)"""
    L = ["-- GENERATED by tools/gen_gift_art.py -- do not edit.",
         "-- HARMONIE - Life With Style: the moving parts of the gift box room (window pixels).",
         "LWS = LWS or {}", "LWS.GiftArt = {",
         "    tree = { x = %d, y = %d, w = %d, h = %d }," % (TREE_BOX[0] * 2, TREE_BOX[1] * 2, (TREE_BOX[2] - TREE_BOX[0]) * 2, (TREE_BOX[3] - TREE_BOX[1]) * 2),
         "    -- the tree's bulbs: x, y, colour 1..4, how far each leans per frame step",
         "    bulbs = {"]
    for x, y, c in TREE_BULBS:
        L.append("        { %d, %d, %d, { %s } }," % (x * 2, y * 2, c + 1, ", ".join(str(lean(f, y) * 2) for f in range(5))))
    L += ["    },", "    socks = { 358, 376, 421, 439 },", "    flames = { { 346, 16 }, { 354, 11 }, { 446, 14 } },", "}", "return LWS.GiftArt"]
    open(os.path.join(MEDIA, "lua", "client", "HARMONIELifeWithStyle", "LWS_GiftArt.lua"), "w", newline="\n").write("\n".join(L) + "\n")


def fire_frames():
    fx0, fy0, fx1, fy1 = FIRE
    w, h = fx1 - fx0, fy1 - fy0
    x, y = grid(h, w)
    for f in range(6):
        o = np.zeros((h, w, 4))
        n = noise(h * 3, w, 7, 40)
        roll = (y[:, 0].astype(int) + f * h // 6 * 1) % (h * 3 - 1)
        nn = n[(np.arange(h) + int(f * 10)) % (h * 2)]
        nn2 = noise(h * 3, w, 4, 41)[(np.arange(h) + int(f * 16)) % (h * 2)]
        t = 1 - y / h
        shape = np.zeros((h, w))
        for cx, hh, ww, ph in ((32, 0.92, 13, 0), (19, 0.66, 9, 2), (45, 0.70, 9, 4), (27, 0.80, 8, 1), (38, 0.80, 8, 3)):
            sway = 3.2 * np.sin(t * 5 + ph + f * math.pi / 3)
            hh2 = hh * (0.88 + 0.12 * math.sin(ph * 2 + f * math.pi / 3))
            shape = np.maximum(shape, 1.25 - np.abs(x - cx - sway * t) / (ww * np.clip(1 - t / hh2, 0.0, 1) ** 0.75 + 0.01) * 0.9 - np.clip(t / hh2, 0, 2) * 0.35)
        v = shape - 0.38 * nn - 0.22 * nn2 + 0.08
        for lim, c in ((0.22, "b32a16"), (0.40, "ee5a1c"), (0.58, "ff9a2a"), (0.74, "ffd252"), (0.90, "fff6c0")):
            m = (v > lim) & (y > 6) & (y < h - 5)
            o[m, :3] = hexc(c)
            o[m, 3] = 1
        save("fire%d" % f, o)


def lights():
    """4 twinkle frames over the whole room: only the lit bulbs and their glow"""
    x, y = grid(H0, W0)
    for f in range(4):
        o = np.zeros((H0, W0, 4))
        for i, (bx, by, c) in enumerate(BULBS):
            if (c + f) % 4 == 3:
                continue
            d = np.hypot(x - bx, y - by)
            m = (d < 7) & (steps(np.clip(1 - d / 7, 0, 1), 4) > 0.3)
            o[m, :3] = BCOL[c]
            o[m, 3] = np.maximum(o[m, 3], 0.26)
            m = d < 2.1
            o[m, :3] = np.clip(BCOL[c] * 0.6 + 0.5, 0, 1)
            o[m, 3] = 1
        save("lights%d" % f, o)


def fx():
    n = 170
    x, y = grid(n, n)
    d = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    o = np.ones((n, n, 4))
    o[..., 3] = steps(np.clip(1 - d, 0, 1) ** 1.6, 12)
    save("glow", o)
    n = 300
    x, y = grid(n, n)
    dx, dy = x - n / 2, y - n / 2
    d = np.hypot(dx, dy) / (n / 2)
    for f in range(8):
        an = np.arctan2(dy, dx) + f / 8 * (2 * math.pi / 12)
        q = (an * 12 / (2 * math.pi)) % 1
        q2 = (an * 12 / (2 * math.pi)) % 2
        wide = np.where(q2 < 1, 0.30, 0.16)
        ray = np.clip(1 - np.abs(q - 0.5) / wide, 0, 1)
        a = np.minimum(1, ray * 1.7) * np.clip(1 - d, 0, 1) ** 0.75 * np.clip(d * 9, 0, 1)
        o = np.ones((n, n, 4))
        o[..., 3] = steps(a, 5)
        save("rays%d" % f, o)
    # a round shadow under a box
    x, y = grid(24, 100)
    e = ((x - 50) / 48) ** 2 + ((y - 12) / 10) ** 2
    o = np.zeros((24, 100, 4))
    o[..., 3] = steps(np.clip(1.25 - e, 0, 1), 4) * 0.62
    save("shadow", o)
    # sparkle
    x, y = grid(15, 15)
    a = np.clip(1 - np.abs(x - 7.5) * np.abs(y - 7.5) / 1.6 - np.hypot(x - 7.5, y - 7.5) / 8, 0, 1)
    o = np.ones((15, 15, 4))
    o[..., 3] = steps(a, 4)
    save("spark", o)
    # x-ray bubble
    x, y = grid(76, 92)
    o = np.zeros((76, 92, 4))
    r = ((x - 46) / 44) ** 2 + ((y - 32) / 30) ** 2
    m = (r < 1) | (np.hypot(x - 40, y - 65) < 4.5) | (np.hypot(x - 35, y - 72) < 2.5)
    o[m] = (*hexc("123b3f"), 0.93)
    o[m & (((x + y) % 4) < 1)] = (*hexc("1b5458"), 0.93)
    outline(o, hexc("7ff5e0"))
    save("bubble", o)


def coal():
    n = 64
    x, y = grid(n, n)
    o = np.zeros((n, n, 4))
    r = rng(5)
    cen = [(r.uniform(12, 52), r.uniform(18, 50)) for _ in range(17)]
    d = np.stack([np.hypot(x - a, y - b) for a, b in cen])
    idx = d.argmin(0)
    an = np.arctan2(y - 34, x - 32)
    rad = 24 + 3 * np.sin(an * 3 + 1) + 2 * np.sin(an * 7)
    m = np.hypot(x - 32, (y - 34) * 1.18) < rad
    tone = r.uniform(0.10, 0.34, 17)[idx] + 0.22 * np.clip((44 - x - y * 0.7 + 20) / 60, -0.4, 1)
    t = steps(np.clip(tone, 0, 1), 9)
    o[m, :3] = (t[..., None] * np.array([0.92, 0.95, 1.15]) + 0.05)[m]
    ds = np.sort(d, 0)
    o[m & (ds[1] - ds[0] < 0.8), :3] = (0.05, 0.05, 0.07)
    for a, b in ((20, 24), (30, 19), (43, 30), (24, 40)):
        o[int(b), int(a), :3] = 0.95
        o[int(b), int(a) + 1, :3] = 0.6
    o[m, 3] = 1
    outline(o, (0.02, 0.02, 0.03))
    save("coal", o)
    return o


def buck(n, scale, ox, oy, halo=True):
    """a stag looking back at you; glowing red antlers and eyes"""
    S = 8
    im = {k: Image.new("L", (n * S, n * S)) for k in ("body", "belly", "ant", "dark", "ear")}
    dr = {k: ImageDraw.Draw(v) for k, v in im.items()}

    def P(pts):
        return [((px * scale + ox) * S, (py * scale + oy) * S) for px, py in pts]

    def L(k, pts, w):
        q = P(pts)
        dr[k].line(q, fill=255, width=int(w * scale * S), joint="curve")
        for p in q:
            rr = w * scale * S / 2
            dr[k].ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=255)
    # legs
    L("dark", [(24, 62), (22, 76), (25, 92)], 4.4)
    L("dark", [(60, 60), (62, 76), (60, 92)], 4.4)
    L("body", [(18, 58), (15, 72), (18, 93)], 5.2)
    L("body", [(66, 58), (69, 75), (67, 93)], 5.2)
    # body, chest, neck, head
    dr["body"].polygon(P([(12, 47), (20, 41), (40, 43), (58, 40), (68, 42), (73, 52), (70, 64), (56, 66), (36, 66), (20, 65), (12, 58)]), fill=255)
    dr["body"].polygon(P([(56, 44), (62, 28), (70, 20), (78, 24), (77, 40), (73, 56), (62, 60)]), fill=255)
    dr["body"].polygon(P([(66, 18), (76, 15), (82, 20), (92, 27), (91, 32), (82, 32), (73, 31), (67, 27)]), fill=255)
    dr["belly"].polygon(P([(24, 62), (56, 62), (54, 67), (28, 67)]), fill=255)
    dr["belly"].polygon(P([(72, 32), (78, 33), (76, 44), (72, 54), (68, 52)]), fill=255)
    dr["belly"].ellipse(P([(8, 45)])[0] + P([(15, 57)])[0], fill=255)
    dr["dark"].ellipse(P([(89, 26)])[0] + P([(94, 31)])[0], fill=255)
    dr["ear"].polygon(P([(67, 20), (56, 15), (60, 22), (66, 25)]), fill=255)
    for (a, w) in (([(70, 17), (62, 8), (58, -6), (64, -18)], 3), ([(61, 6), (52, 0), (48, -8)], 2.4), ([(59, -4), (50, -13)], 2.2), ([(60, -10), (68, -20)], 2),
                   ([(76, 16), (82, 6), (82, -8), (76, -19)], 3), ([(82, 4), (90, -2), (93, -11)], 2.4), ([(82, -6), (90, -15)], 2.2)):
        L("ant", a, w)
    lay = {k: np.array(v.resize((n, n), Image.BOX)) > 110 for k, v in im.items()}
    x, y = grid(n, n)
    X, Y = (x - ox) / scale, (y - oy) / scale
    o = np.zeros((n, n, 4))
    if halo:
        d = np.hypot((X - 50) / 62, (Y - 40) / 66)
        a = steps(np.clip(1 - d, 0, 1) ** 0.9 * 0.95, 7) * 0.8
        o[..., :3] = hexc("ff2416")
        o[..., 3] = a
    fur = lay["body"] | lay["belly"] | lay["dark"] | lay["ear"]
    nz = noise(n, n, 2, 9)
    lt = steps(np.clip(0.95 - (Y - 15) / 95 + 0.20 * (nz - 0.5) + 0.18 * (X > 60), 0, 1), 7)
    col = np.zeros((n, n, 3))
    col[:] = hexc("9a5c36")
    col[lay["dark"]] = hexc("4c2b1c")
    col[lay["body"]] = hexc("9a5c36")
    col[lay["belly"]] = hexc("e6d0b2")
    col[lay["ear"]] = hexc("7a4528")
    spots = (np.hypot((X % 9) - 4.5, (Y % 8) - 4) < 1.1) & (Y > 44) & (Y < 57) & (X > 16) & (X < 56) & lay["body"]
    col[spots] = hexc("e0b68c")
    L3 = (0.42 + 0.72 * lt)[..., None] * np.array([1.08, 0.86, 0.84])
    o[fur, :3] = np.clip(col * L3, 0, 1)[fur]
    o[fur, 3] = 1
    # red rim light from above
    up = fur & ~np.roll(fur, 1, 0)
    o[up, :3] = np.clip(o[up, :3] * 0.5 + hexc("ff4a30") * 0.6, 0, 1)
    fo = np.zeros((n, n, 4))
    fo[..., 3] = fur | lay["ant"]
    fo2 = fo.copy()
    outline(fo2, (0, 0, 0))
    e = (fo2[..., 3] > 0) & (fo[..., 3] == 0)
    o[e] = (0.16, 0.03, 0.04, 1)
    o[lay["ant"], :3] = hexc("ff5a3c")
    o[lay["ant"] & ((X + Y) % 6 < 2.4), :3] = hexc("ffc09a")
    o[lay["ant"], 3] = 1
    # the eye, the nose (Rudolph)
    m = np.hypot(X - 77, Y - 21.5) < 1.9
    o[m] = (*hexc("fff0b0"), 1)
    m = np.hypot(X - 92, Y - 28.5) < 3.2
    o[m] = (*hexc("ff3020"), 1)
    m = np.hypot(X - 91.4, Y - 27.6) < 1.1
    o[m] = (*hexc("ffd0c0"), 1)
    return o


def glasses(n=64):
    x, y = grid(n, n)
    o = np.zeros((n, n, 4))

    def put(m, c):
        o[m, :3] = c[m] if getattr(c, "ndim", 1) == 3 else c
        o[m, 3] = 1
    # arms folded back
    put(line((n, n), [(6, 30), (12, 20), (24, 15)], 3), hexc("7a1620"))
    put(line((n, n), [(58, 30), (53, 20), (42, 15)], 3), hexc("7a1620"))
    for cx in (18, 46):
        d = np.hypot(x - cx, y - 35)
        put(d < 14.5, hexc("d2303a"))
        put((d < 14.5) & (y - 35 + (x - cx) > 9), hexc("9a1f2a"))
        put((d < 14.5) & (y - 35 + (x - cx) < -14), hexc("ff8a80"))
        an = np.arctan2(y - 35, x - cx)
        sw = ((d / 5.2 - an / (2 * math.pi)) % 1) < 0.5
        put(d < 11, np.where(sw[..., None], hexc("eafff6"), hexc("1d9c86")))
        put((d < 11) & (d > 9.6), hexc("0f5a50"))
        put(np.hypot(x - cx + 4.5, y - 29.5) < 1.8, hexc("ffffff"))
    put((np.abs(x - 32) < 4.5) & (np.abs(y - 32 + 1.5 * np.cos((x - 32) / 3)) < 2.2), hexc("d2303a"))
    outline(o, (0.13, 0.03, 0.05))
    for a, b in ((8, 14), (55, 52), (33, 50)):
        for k in range(-3, 4):
            for (p, q) in ((a + k, b), (a, b + k)):
                if 0 <= p < n and 0 <= q < n:
                    o[q, p] = (*hexc("9ffbe8"), 1 if abs(k) < 2 else 0.6)
    return o


def paint_icon():
    n = 32
    x, y = grid(n, n)
    o = np.zeros((n, n, 4))
    m = ((x - 16) / 11.5) ** 2 + ((y - 16) / 14) ** 2 < 1
    l = steps(np.clip(1.0 - (x - 8) / 34 - (y - 6) / 70, 0, 1), 5)
    o[m, :3] = (hexc("e0ab84") * (0.5 + 0.55 * l)[..., None])[m]
    o[m, 3] = 1
    for cx in (11, 21):
        o[(np.abs(x - cx) < 2.6) & (np.abs(y - 14) < 1.6), :3] = hexc("f6f2ea")
        o[(np.abs(x - cx) < 1) & (np.abs(y - 14) < 1.6), :3] = hexc("3a2418")
        o[(np.abs(x - cx) < 4) & (y > 17) & (y < 20.5), :3] = hexc("15151a")
    o[(np.abs(x - 16) < 3.4) & (np.abs(y - 25) < 0.9), :3] = hexc("7a3a30")
    outline(o, (0.13, 0.07, 0.05))
    return o


def main():
    room(); small_movers(); positions(); fire_frames(); lights(); fx(); coal()
    for i, cfg in enumerate(BOXES, 1):
        for f, t in enumerate((-9, -4.5, 0, 4.5, 9)):
            save("box%d_%d" % (i, f), box(cfg, tilt=t))
        save("box%d_flat" % i, box(cfg, squash=0.13))      # squeezed, before it bursts
        save("box%d_body" % i, box(cfg, part="body"))
        save("box%d_lid" % i, box(cfg, part="lid"))
    save("buck", buck(110, 0.86, 12, 23, halo=False))
    save("Item_LWSPet_RedBuck", buck(64, 0.50, 7, 14), TEX)
    save("Item_LWSG_GiftBox", box(BOXES[0], size=64, scale=0.68, off=(-3.5, -3)), TEX)
    save("Item_LWSG_PeekGlasses", glasses(), TEX)
    save("Item_LWS_FootballPaint", paint_icon(), TEX, k=1)
    # Event Nor Eated's admin tab "Gifts" wears the same box
    evt = os.path.join(os.path.dirname(HERE), "..", "HARMONIE_EventNorEated", "42", "media", "textures", "HARMONIE_EVT_UI")
    if os.path.isdir(evt):
        save("tab_gifts", box(BOXES[0], size=32, scale=0.34, off=(-1.8, -1.5)), evt)
    tot = sum(os.path.getsize(os.path.join(UI, f)) for f in os.listdir(UI))
    print("pictures:", len(MADE), "UI folder %.0f KB" % (tot / 1024))
    if "--sheet" in sys.argv:
        out = sys.argv[sys.argv.index("--sheet") + 1]
        sh = Image.new("RGBA", MADE["room"].size)
        sh.alpha_composite(MADE["night"], (WIN[0] * 2 - 16, WIN[1] * 2)); sh.alpha_composite(MADE["walker0"], (480, 134))
        sh.alpha_composite(MADE["room"]); sh.alpha_composite(MADE["tree4"], (TREE_BOX[0] * 2, TREE_BOX[1] * 2))
        for i_, cx in enumerate((358, 376, 421, 439)): sh.alpha_composite(MADE["sock%d_%d" % (i_, i_ % 3)], (cx * 2 - 30, 242))
        sh.alpha_composite(MADE["cookie"], (700, 500))
        for n_, p in (("lights0", (0, 0)), ("fire0", (FIRE[0] * 2, FIRE[1] * 2))):
            sh.alpha_composite(MADE[n_], p)
        for i in (1, 2, 3):
            sh.alpha_composite(MADE["shadow"], (240 * i - 100, 545))
            sh.alpha_composite(MADE["box%d_2" % i], (240 * i - 100, 372))
        sh.convert("RGB").save(out + "_room.png")
        s2 = Image.new("RGBA", (1000, 700), (40, 30, 60, 255))
        gl = MADE["rays0"].copy()
        s2.alpha_composite(gl.resize((500, 500)), (0, 100))
        s2.alpha_composite(MADE["box1_body"], (150, 330)); s2.alpha_composite(MADE["box1_lid"], (130, 200))
        s2.alpha_composite(MADE["buck"], (480, 20)); s2.alpha_composite(MADE["coal"], (720, 40))
        s2.alpha_composite(MADE["bubble"], (480, 260))
        for i, k in enumerate(("Item_LWSPet_RedBuck", "Item_LWSG_GiftBox", "Item_LWSG_PeekGlasses", "Item_LWS_FootballPaint")):
            s2.alpha_composite(MADE[k], (480 + i * 130, 440))
        for i in range(5):
            s2.alpha_composite(MADE["box%d_%d" % (i % 3 + 1, i)].resize((140, 140)), (440 + i * 110, 560))
        s2.convert("RGB").save(out + "_parts.png")


if __name__ == "__main__":
    main()
