#!/usr/bin/env python3.12
"""HARMONIE - Mercenary Is Life: Fitness pixel art (our own, drawn by code).
Writes media/textures/MIL_UI/fit/:
  ex_<Exercise>.png   64 x 64 exercise pictures (fit_poses.py, the hard end of a rep)
  body_<f|b>.png      180 x 360 body (front / back), 90 x 180 art pixels x 2
  m_<Mxx>_<f|b>.png   the muscle's shape on that view, white (tinted in game)
  lines_<f|b>.png     the muscle borders, drawn on top
  ic_<name>.png       32 x 32 interface icons (16 art pixels x 2)
and media/lua/shared/HARMONIE_MIL_FitArt.lua (HMLFitArt: poses for the live
figure, the body map's click grid). Run with python3.12 (Pillow)."""
import os, sys, math
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from fit_poses import POSES
MEDIA = os.path.join(os.path.dirname(HERE), "42", "media")
OUT = os.path.join(MEDIA, "textures", "MIL_UI", "fit")
os.makedirs(OUT, exist_ok=True)

# ------------------------------------------------------------------ palette
OUTL = (24, 12, 12, 255)
SKIN = (226, 170, 132, 255); SKIN_D = (182, 128, 98, 255)
SHIRT = (214, 58, 48, 255); SHIRT_D = (150, 36, 32, 255)
SHORT = (52, 56, 72, 255); SHORT_D = (36, 38, 50, 255)
SHOE = (238, 238, 238, 255); HAIR = (60, 36, 26, 255)
FLOOR = (110, 70, 62, 255); BOX = (120, 92, 64, 255); BOX_D = (84, 62, 42, 255)

def stamp(px, x, y, th, col, W, H):
    r = th // 2
    for yy in range(int(round(y)) - r, int(round(y)) - r + th):
        for xx in range(int(round(x)) - r, int(round(x)) - r + th):
            if 0 <= xx < W and 0 <= yy < H: px[xx, yy] = col
def seg(px, a, b, th, col, W, H):
    n = max(1, int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) * 2))
    for i in range(n + 1):
        t = i / n
        stamp(px, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, th, col, W, H)

# the drawing order of a figure: (from, to, thickness, colour, far?) -- shared with the Lua figure
LIMBS = [
    ("hp", "k2", 3, SHORT_D, 1), ("k2", "f2", 2, SKIN_D, 1), ("f2", "o2", 2, SHOE, 1),
    ("nk", "e2", 2, SHIRT_D, 1), ("e2", "h2", 2, SKIN_D, 1), ("h2", "t2", 1, SKIN_D, 1),
    ("nk", "hp", 4, SHIRT, 0),
    ("hp", "k1", 3, SHORT, 0), ("k1", "f1", 2, SKIN, 0), ("f1", "o1", 2, SHOE, 0),
    ("nk", "e1", 2, SHIRT, 0), ("e1", "h1", 2, SKIN, 0), ("h1", "t1", 1, SKIN, 0),
]
HEAD = [(-1, 2), (-2, 3), (-3, 3), (-3, 3), (-3, 3), (-2, 3), (-1, 2)]   # rows dy=-3..3: x from, x to (exclusive end +1)

def draw_figure(img, pose, ox=0, oy=0, outline=True):
    W, H = img.size
    px = img.load()
    j = {k: (v[0] + ox, v[1] + oy) for k, v in pose.items()}
    if outline:
        for a, b, th, col, far in LIMBS:
            if a in j and b in j: seg(px, j[a], j[b], th + 2, OUTL, W, H)
        hx, hy = j["hd"]
        for dy, (x0, x1) in zip(range(-4, 5), [(-2, 2), (-3, 3), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-3, 3), (-2, 2)]):
            for dx in range(x0, x1 + 1):
                xx, yy = int(round(hx)) + dx, int(round(hy)) + dy
                if 0 <= xx < W and 0 <= yy < H: px[xx, yy] = OUTL
    for a, b, th, col, far in LIMBS:
        if a in j and b in j: seg(px, j[a], j[b], th, col, W, H)
    hx, hy = j["hd"]
    for dy, (x0, x1) in zip(range(-3, 4), HEAD):
        for dx in range(x0, x1 + 1):
            xx, yy = int(round(hx)) + dx, int(round(hy)) + dy
            if 0 <= xx < W and 0 <= yy < H: px[xx, yy] = HAIR if dy <= -2 else SKIN

def draw_prop(img, prop):
    d = ImageDraw.Draw(img)
    if prop == "box_feet": d.rectangle([0, 21, 6, 30], fill=BOX, outline=BOX_D)
    if prop == "box_hands": d.rectangle([18, 24, 27, 30], fill=BOX, outline=BOX_D)
    if prop == "wall": d.rectangle([3, 0, 5, 30], fill=BOX, outline=BOX_D)

MARK_COL = (255, 214, 90, 255)
def draw_mark(img, mark):
    d = ImageDraw.Draw(img)
    c = MARK_COL
    if mark == "wide": d.line([(22, 3), (30, 3)], fill=c); d.point([(23, 2), (23, 4), (29, 2), (29, 4)], fill=c)
    if mark == "close": d.line([(22, 3), (24, 3)], fill=c); d.line([(28, 3), (30, 3)], fill=c); d.point([(25, 2), (25, 4), (27, 2), (27, 4)], fill=c)
    if mark == "diamond": d.polygon([(26, 0), (29, 3), (26, 6), (23, 3)], outline=c)
    if mark == "hammer": d.rectangle([23, 1, 29, 3], fill=c); d.line([(26, 3), (26, 7)], fill=c)
    if mark == "reverse": d.arc([22, 0, 30, 8], 200, 520, fill=c); d.point([(23, 6), (22, 5)], fill=c)
    if mark == "core": d.ellipse([23, 0, 29, 6], outline=c); d.point([(26, 3)], fill=c)
    if mark == "back": d.line([(23, 3), (30, 3)], fill=c); d.point([(24, 2), (24, 4)], fill=c)

def exercise_icons():
    for ex, p in POSES.items():
        img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.line([(0, 31), (31, 31)], fill=FLOOR)
        draw_prop(img, p.get("prop"))
        pose = p.get("b") or p["a"]
        draw_figure(img, pose)
        if p.get("mark"): draw_mark(img, p["mark"])
        img.resize((64, 64), Image.NEAREST).save(os.path.join(OUT, "ex_%s.png" % ex))

# ------------------------------------------------------------------ body map (90 x 180 art, x2)
# smooth (Catmull-Rom) shapes, LEFT half given (x 0..45, the middle at 45), mirrored
BW, BH, BS = 90, 180, 2
def mirror(poly): return [(BW - 1 - x, y) for x, y in poly]
def smooth(pts, n=6):
    out = []
    k = len(pts)
    for i in range(k):
        p0, p1, p2, p3 = pts[(i - 1) % k], pts[i], pts[(i + 1) % k], pts[(i + 2) % k]
        for s in range(n):
            t = s / n
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    return out
FRONT_M = {
    "M01": [(44, 34), (36, 34), (28, 36), (24, 40), (27, 42), (36, 41), (44, 41)],
    "M02": [(44, 42), (36, 42), (27, 43), (23, 46), (25, 49), (34, 50), (44, 49)],
    "M03": [(44, 50), (34, 51), (25, 50), (27, 53), (35, 55), (44, 55)],
    "M05": [(25, 35), (21, 38), (20, 45), (23, 47), (26, 43), (27, 38)],
    "M06": [(19, 36), (15, 39), (13, 46), (15, 50), (18, 47), (19, 40)],
    "M04": [(25, 55), (22, 57), (22, 64), (25, 66), (27, 60)],
    "M15": [(15, 52), (13, 57), (13, 63), (15, 66), (16, 62), (16, 55)],
    "M16": [(17, 52), (17, 56), (17, 63), (18, 66), (20, 62), (20, 55)],
    "M17": [(13, 66), (12, 69), (14, 71), (19, 70), (19, 67), (16, 68)],
    "M21": [(12, 73), (10, 79), (10, 88), (12, 94), (15, 90), (17, 81), (18, 73)],
    "M25": [(28, 58), (36, 58), (36, 76), (31, 81), (28, 72)],
    "M26": [(30, 82), (36, 78), (37, 87), (32, 89)],
    "M30": [(27, 90), (31, 90), (31, 98), (28, 100)],
    "M32": [(28, 101), (32, 101), (34, 118), (32, 130), (29, 127), (28, 112)],
    "M31": [(33, 101), (38, 103), (38, 120), (35, 126), (33, 118)],
    "M33": [(39, 117), (42, 120), (42, 129), (38, 132), (36, 127)],
    "M34": [(32, 129), (35, 128), (35, 133), (32, 133)],
    "M37": [(39, 100), (44, 100), (43, 113), (40, 115)],
    "M40": [(29, 142), (32, 141), (33, 162), (31, 163)],
}
FRONT_C = {
    "M23": [(38, 58), (52, 58), (52, 72), (38, 72)],
    "M24": [(38, 73), (52, 73), (51, 85), (45, 88), (39, 85)],
    "M27": [(37, 89), (53, 89), (51, 93), (39, 93)],
}
BACK_M = {
    "M08": [(44, 27), (40, 30), (32, 34), (24, 36), (30, 38), (40, 38), (44, 39)],
    "M09": [(44, 40), (40, 39), (30, 39), (32, 44), (40, 46), (44, 46)],
    "M12": [(44, 47), (40, 47), (38, 54), (44, 56)],
    "M10": [(44, 57), (42, 57), (40, 61), (43, 68), (44, 70)],
    "M07": [(20, 36), (16, 40), (15, 47), (20, 48), (24, 42)],
    "M14": [(25, 42), (22, 47), (26, 54), (33, 52), (31, 45)],
    "M11": [(24, 54), (22, 59), (26, 70), (32, 80), (38, 76), (37, 62), (33, 55)],
    "M13": [(41, 62), (44, 62), (44, 92), (41, 92), (39, 80)],
    "M19": [(13, 51), (12, 58), (13, 65), (15, 64), (15, 54)],
    "M18": [(16, 50), (16, 60), (17, 65), (20, 62), (20, 52)],
    "M20": [(13, 66), (13, 70), (18, 70), (19, 66)],
    "M22": [(12, 73), (10, 79), (10, 88), (12, 94), (15, 90), (17, 81), (18, 73)],
    "M29": [(28, 88), (36, 86), (42, 90), (38, 96), (29, 96)],
    "M28": [(29, 97), (38, 97), (44, 99), (44, 112), (36, 116), (29, 110)],
    "M35": [(28, 117), (34, 119), (34, 136), (31, 138), (29, 130)],
    "M36": [(36, 119), (43, 117), (42, 134), (37, 138)],
    "M38": [(29, 142), (34, 140), (39, 142), (39, 152), (36, 157), (32, 157), (30, 152)],
    "M39": [(31, 158), (38, 158), (37, 166), (33, 168)],
}
TORSO = [(45, 29), (38, 30), (30, 31), (22, 33), (18, 37), (17, 44), (19, 52), (24, 56), (27, 66), (28, 76), (27, 84), (28, 92), (30, 98), (45, 99)]
ARM = [(18, 35), (14, 39), (12, 49), (11, 61), (12, 68), (10, 76), (9, 88), (10, 96), (14, 96), (16, 88), (18, 77), (20, 68), (21, 60), (21, 49), (21, 40)]
LEG = [(28, 92), (27, 104), (27, 120), (29, 134), (30, 146), (31, 160), (33, 170), (39, 172), (39, 166), (40, 150), (41, 136), (43, 120), (44, 104), (45, 99)]
def silhouette(draw, fill):
    draw.ellipse([36, 4, 54, 27], fill=fill)
    draw.polygon([(40, 24), (50, 24), (51, 33), (39, 33)], fill=fill)
    for side in (0, 1):
        def m(pts): return mirror(pts) if side else pts
        draw.polygon(m(smooth(TORSO)), fill=fill)
        draw.polygon(m(smooth(ARM)), fill=fill)
        draw.polygon(m(smooth(LEG)), fill=fill)
        cx = 12 if not side else BW - 1 - 12
        draw.ellipse([cx - 4, 95, cx + 4, 107], fill=fill)
        fx = 36 if not side else BW - 1 - 36
        draw.ellipse([fx - 5, 170, fx + 5, 176], fill=fill)
def body_map(view):
    base = Image.new("RGBA", (BW, BH), (0, 0, 0, 0))
    d = ImageDraw.Draw(base)
    silhouette(d, (96, 76, 72, 255))
    px = base.load()
    out = base.copy(); po = out.load()
    for y in range(BH):
        for x in range(BW):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < BW and 0 <= yy < BH and px[xx, yy][3] > 0: po[x, y] = OUTL; break
            elif view == "f" and 40 <= x <= 49 and 8 <= y <= 12 and x in (41, 48) and y == 12:
                po[x, y] = (40, 26, 24, 255)   # eyes
    out.resize((BW * BS, BH * BS), Image.NEAREST).save(os.path.join(OUT, "body_%s.png" % view))
    grid = [["." for _ in range(BW)] for _ in range(BH)]
    muscles = FRONT_M if view == "f" else BACK_M
    centre = FRONT_C if view == "f" else {}
    lines = Image.new("RGBA", (BW, BH), (0, 0, 0, 0))
    lp = lines.load()
    shapes = {}
    for mid, poly in muscles.items():
        sp = smooth(poly, 4)
        shapes[mid] = [sp, mirror(sp)]
    for mid, poly in centre.items(): shapes[mid] = [poly]
    codes = {}
    for mid, polys in sorted(shapes.items()):
        m = Image.new("L", (BW, BH), 0)
        md = ImageDraw.Draw(m)
        for poly in polys: md.polygon(poly, fill=255)
        mp = m.load()
        mask = Image.new("RGBA", (BW, BH), (0, 0, 0, 0)); mk = mask.load()
        num = int(mid[1:])
        code = chr(ord("A") + num - 1) if num <= 26 else chr(ord("a") + num - 27)
        codes[code] = mid
        for y in range(BH):
            for x in range(BW):
                if mp[x, y]:
                    edge = any(not (0 <= x + dx < BW and 0 <= y + dy < BH) or not mp[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    mk[x, y] = (255, 255, 255, 255)
                    grid[y][x] = code
                    if edge: lp[x, y] = (30, 14, 14, 170)
        mask.resize((BW * BS, BH * BS), Image.NEAREST).save(os.path.join(OUT, "m_%s_%s.png" % (mid, view)))
    if view == "f":   # the six-pack lines
        for y in (65, 72, 79):
            for x in range(39, 52): lp[x, y] = (30, 14, 14, 150)
        for y in range(58, 86): lp[45, y] = (30, 14, 14, 150)
    lines.resize((BW * BS, BH * BS), Image.NEAREST).save(os.path.join(OUT, "lines_%s.png" % view))
    return "".join("".join(r) for r in grid), sorted(shapes), codes

# ------------------------------------------------------------------ interface icons (16 art px, x2)
Y = (255, 214, 90, 255); G = (110, 232, 110, 255); R = (240, 84, 70, 255); Wt = (240, 236, 232, 255)
B = (110, 180, 255, 255); O = (255, 150, 60, 255); D = (40, 22, 22, 255); Gy = (150, 140, 140, 255)
def icon(name, fn):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    fn(ImageDraw.Draw(img), img)
    img.resize((32, 32), Image.NEAREST).save(os.path.join(OUT, "ic_%s.png" % name))
ICONS = {
 "reps": lambda d, i: (d.arc([2, 2, 13, 13], 30, 330, fill=G, width=2), d.polygon([(12, 1), (15, 5), (10, 5)], fill=G)),
 "hold": lambda d, i: (d.ellipse([2, 3, 13, 14], outline=B, width=2), d.rectangle([6, 0, 9, 1], fill=B), d.line([(7, 8), (7, 5)], fill=Wt), d.line([(7, 8), (10, 9)], fill=Wt)),
 "selfres": lambda d, i: (d.polygon([(1, 8), (6, 3), (6, 13)], fill=O), d.polygon([(14, 8), (9, 3), (9, 13)], fill=B), d.rectangle([6, 7, 9, 9], fill=Wt)),
 "form": lambda d, i: (d.ellipse([1, 1, 14, 14], outline=G, width=2), d.line([(4, 8), (7, 11), (12, 4)], fill=G, width=2)),
 "time": lambda d, i: (d.ellipse([1, 1, 14, 14], fill=(60, 30, 30, 255), outline=Wt), d.line([(7, 8), (7, 3)], fill=Wt), d.line([(7, 8), (11, 8)], fill=Y)),
 "endurance": lambda d, i: d.polygon([(9, 0), (3, 9), (7, 9), (5, 15), (12, 6), (8, 6), (10, 0)], fill=Y),
 "xp": lambda d, i: d.polygon([(7, 0), (9, 5), (15, 5), (10, 9), (12, 15), (7, 11), (3, 15), (5, 9), (0, 5), (6, 5)], fill=Y),
 "strength": lambda d, i: (d.rectangle([4, 7, 11, 8], fill=Gy), d.rectangle([1, 4, 3, 11], fill=Wt), d.rectangle([12, 4, 14, 11], fill=Wt), d.rectangle([0, 6, 0, 9], fill=Wt), d.rectangle([15, 6, 15, 9], fill=Wt)),
 "fitness": lambda d, i: (d.ellipse([1, 2, 7, 8], fill=R), d.ellipse([8, 2, 14, 8], fill=R), d.polygon([(1, 6), (14, 6), (8, 14)], fill=R), d.line([(2, 8), (5, 8), (6, 6), (8, 11), (9, 8), (13, 8)], fill=Wt)),
 "stiff": lambda d, i: (d.line([(1, 3), (5, 7), (3, 9), (8, 14)], fill=O, width=2), d.line([(9, 1), (13, 5), (11, 7), (15, 11)], fill=R, width=2)),
 "cooldown": lambda d, i: (d.polygon([(3, 1), (12, 1), (8, 7), (12, 14), (3, 14), (7, 7)], outline=B), d.polygon([(5, 12), (10, 12), (8, 9)], fill=Y), d.line([(3, 1), (12, 1)], fill=Wt), d.line([(3, 14), (12, 14)], fill=Wt)),
 "level": lambda d, i: (d.line([(2, 9), (7, 4), (12, 9)], fill=Y, width=2), d.line([(2, 13), (7, 8), (12, 13)], fill=Y, width=2)),
 "lost": lambda d, i: (d.line([(3, 3), (12, 12)], fill=R, width=2), d.line([(12, 3), (3, 12)], fill=R, width=2)),
 "play": lambda d, i: d.polygon([(4, 2), (13, 8), (4, 14)], fill=G),
 "pause": lambda d, i: (d.rectangle([3, 2, 6, 13], fill=Y), d.rectangle([9, 2, 12, 13], fill=Y)),
 "posture": lambda d, i: (d.line([(3, 1), (3, 14)], fill=Gy), d.line([(8, 1), (8, 14)], fill=Gy), d.line([(13, 1), (13, 14)], fill=Gy), d.rectangle([1, 9, 5, 11], fill=G), d.rectangle([6, 3, 10, 5], fill=G), d.rectangle([11, 7, 15, 9], fill=G)),
 "finish": lambda d, i: (d.line([(3, 1), (3, 15)], fill=Wt), d.rectangle([4, 1, 13, 8], fill=Wt), d.rectangle([4, 1, 6, 3], fill=D), d.rectangle([10, 1, 12, 3], fill=D), d.rectangle([7, 4, 9, 6], fill=D), d.rectangle([4, 7, 6, 8], fill=D), d.rectangle([10, 7, 12, 8], fill=D)),
 "help": lambda d, i: (d.ellipse([1, 1, 14, 14], fill=(60, 30, 30, 255), outline=Y), d.arc([5, 3, 10, 8], 180, 400, fill=Y), d.line([(8, 8), (8, 10)], fill=Y), d.point([(8, 12)], fill=Y)),
 "slow": lambda d, i: (d.ellipse([2, 4, 12, 12], fill=(90, 150, 80, 255), outline=(40, 80, 40, 255)), d.ellipse([11, 6, 15, 10], fill=(150, 200, 120, 255)), d.line([(4, 12), (4, 14)], fill=(150, 200, 120, 255)), d.line([(10, 12), (10, 14)], fill=(150, 200, 120, 255))),
 "normal": lambda d, i: (d.ellipse([6, 0, 10, 4], fill=SKIN), d.line([(8, 4), (8, 9)], fill=SHIRT, width=2), d.line([(8, 6), (4, 8)], fill=SKIN), d.line([(8, 6), (12, 5)], fill=SKIN), d.line([(8, 9), (5, 14)], fill=SHORT, width=2), d.line([(8, 9), (12, 14)], fill=SHORT, width=2)),
 "fast": lambda d, i: (d.polygon([(10, 0), (4, 8), (8, 8), (6, 15), (13, 6), (9, 6), (11, 0)], fill=O), d.line([(0, 4), (3, 4)], fill=Wt), d.line([(0, 8), (2, 8)], fill=Wt), d.line([(0, 12), (3, 12)], fill=Wt)),
 "target": lambda d, i: (d.ellipse([1, 1, 14, 14], outline=R), d.ellipse([4, 4, 11, 11], outline=R), d.point([(7, 7), (8, 7), (7, 8), (8, 8)], fill=Y)),
 "save": lambda d, i: (d.rectangle([1, 1, 14, 14], fill=B), d.rectangle([4, 1, 11, 5], fill=Wt), d.rectangle([3, 9, 12, 14], fill=D)),
 "load": lambda d, i: (d.polygon([(1, 4), (6, 4), (7, 6), (14, 6), (14, 14), (1, 14)], fill=Y), d.line([(3, 9), (12, 9)], fill=D)),
 "reset": lambda d, i: (d.arc([2, 2, 13, 13], 60, 360, fill=Wt, width=2), d.polygon([(10, 0), (14, 3), (9, 5)], fill=Wt)),
 "mouse": lambda d, i: (d.rounded_rectangle([3, 1, 12, 15], 4, fill=Wt, outline=D), d.line([(7, 1), (7, 6)], fill=D), d.rectangle([4, 2, 6, 6], fill=G)),
 "mousemove": lambda d, i: (d.rounded_rectangle([5, 3, 10, 13], 2, fill=Wt, outline=D), d.polygon([(0, 8), (3, 5), (3, 11)], fill=Y), d.polygon([(15, 8), (12, 5), (12, 11)], fill=Y)),
 "arrow": lambda d, i: d.polygon([(0, 4), (9, 4), (9, 0), (15, 8), (9, 15), (9, 11), (0, 11)], fill=Y),
 "star": lambda d, i: d.polygon([(7, 0), (9, 5), (15, 5), (10, 9), (12, 15), (7, 11), (3, 15), (5, 9), (0, 5), (6, 5)], fill=Y),
 "all": lambda d, i: [d.rectangle([x, y, x + 5, y + 5], fill=Wt) for x in (1, 9) for y in (1, 9)],
 "a_chest": lambda d, i: (d.ellipse([1, 3, 8, 11], fill=SHIRT), d.ellipse([7, 3, 14, 11], fill=SHIRT), d.line([(7, 3), (7, 11)], fill=D)),
 "a_back": lambda d, i: (d.polygon([(2, 2), (13, 2), (11, 14), (4, 14)], fill=SHIRT), d.line([(7, 2), (7, 14)], fill=D), d.line([(4, 5), (6, 8)], fill=SHIRT_D), d.line([(11, 5), (9, 8)], fill=SHIRT_D)),
 "a_arms": lambda d, i: (d.line([(2, 13), (6, 6)], fill=SKIN, width=3), d.line([(6, 6), (12, 9)], fill=SKIN, width=3), d.ellipse([7, 2, 12, 8], fill=SKIN)),
 "a_core": lambda d, i: [d.rectangle([x, y, x + 3, y + 2], fill=SKIN) for x in (4, 9) for y in (2, 6, 10)],
 "a_legs": lambda d, i: (d.line([(5, 1), (5, 14)], fill=SHORT, width=3), d.line([(10, 1), (10, 14)], fill=SHORT, width=3), d.line([(5, 8), (5, 14)], fill=SKIN, width=3), d.line([(10, 8), (10, 14)], fill=SKIN, width=3)),
 "front": lambda d, i: (d.ellipse([5, 0, 10, 5], fill=SKIN), d.rectangle([4, 5, 11, 10], fill=SHIRT), d.rectangle([4, 10, 6, 15], fill=SHORT), d.rectangle([9, 10, 11, 15], fill=SHORT), d.point([(6, 2), (9, 2)], fill=D)),
 "back": lambda d, i: (d.ellipse([5, 0, 10, 5], fill=HAIR), d.rectangle([4, 5, 11, 10], fill=SHIRT_D), d.rectangle([4, 10, 6, 15], fill=SHORT_D), d.rectangle([9, 10, 11, 15], fill=SHORT_D)),
}
def ui_icons():
    for n, fn in ICONS.items(): icon(n, fn)

# ------------------------------------------------------------------ Lua data
def lua_point(p): return "{%g,%g}" % p
def write_lua(maps):
    L = ["-- GENERATED by tools/gen_fit_pixel.py (fit_poses.py) -- do not edit by hand.",
         "-- Fitness pixel art data: the live figure's poses and the body map's click grid.",
         "HMLFitArt = HMLFitArt or {}", "local A = HMLFitArt",
         "-- limbs in drawing order: from, to, thickness (art px), colour key, far limb",
         "A.LIMBS = {"]
    cols = {SHORT_D: "shortD", SKIN_D: "skinD", SHOE: "shoe", SHIRT_D: "shirtD", SHIRT: "shirt", SHORT: "short", SKIN: "skin"}
    for a, b, th, col, far in LIMBS: L.append('    { "%s", "%s", %d, "%s", %s },' % (a, b, th, cols[col], "true" if far else "false"))
    L.append("}")
    L.append("A.COL = { skin = {%s}, skinD = {%s}, shirt = {%s}, shirtD = {%s}, short = {%s}, shortD = {%s}, shoe = {%s}, hair = {%s}, outline = {%s}, floor = {%s}, box = {%s} }" % tuple(
        ",".join("%.3f" % (v / 255) for v in c[:3]) for c in (SKIN, SKIN_D, SHIRT, SHIRT_D, SHORT, SHORT_D, SHOE, HAIR, OUTL, FLOOR, BOX)))
    L.append("A.POSES = {")
    for ex, p in POSES.items():
        def pose(d): return "{ " + ", ".join('%s = %s' % (k, lua_point(v)) for k, v in sorted(d.items())) + " }"
        extra = []
        if p.get("prop"): extra.append('prop = "%s"' % p["prop"])
        if p.get("hold"): extra.append("hold = true")
        if p.get("front"): extra.append("front = true")
        b = p.get("b") or p["a"]
        L.append("    %s = { a = %s, b = %s%s }," % (ex, pose(p["a"]), pose(b), (", " + ", ".join(extra)) if extra else ""))
    L.append("}")
    L.append("A.MAP_W, A.MAP_H, A.MAP_SCALE = %d, %d, %d" % (BW, BH, BS))
    for view, (grid, ids, codes) in maps.items():
        L.append('A.MAP_%s = "%s"' % (view.upper(), grid))
        L.append("A.MUSCLES_%s = { %s }" % (view.upper(), ", ".join('"%s"' % i for i in ids)))
    allcodes = {}
    for _, (_, _, codes) in maps.items(): allcodes.update(codes)
    L.append("A.CODE = { %s }" % ", ".join('%s = "%s"' % (k, v) for k, v in sorted(allcodes.items())))
    L.append("return A")
    p = os.path.join(MEDIA, "lua", "shared", "HARMONIE_MIL_FitArt.lua")
    open(p, "w", encoding="utf-8").write("\n".join(L) + "\n")
    return p

if __name__ == "__main__":
    exercise_icons()
    maps = {v: body_map(v) for v in ("f", "b")}
    ui_icons()
    p = write_lua(maps)
    n = len(os.listdir(OUT))
    print("%d pictures in %s, %s" % (n, OUT, p))
    missing = [m for m in ["M%02d" % i for i in range(1, 41)] if m not in maps["f"][1] and m not in maps["b"][1]]
    print("muscles not on any view:", missing)
