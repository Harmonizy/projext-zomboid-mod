#!/usr/bin/env python3
"""TWA 1.8.11 (owner 2026-12-09: "the bag crafting still uses the same
pictures in each step"): one picture per bag step and tier, our own art.
  10 step families (cut, sew, fit + the 7 add-on kind steps) x 5 tiers:
    the family's own shape, drawn in the tier's material (cloth, denim,
    tan leather, dark leather, aramid) with the tier's thread colour, and
    1..5 gold pips at the bottom
  5 bag tier recipes: a pack in the tier's material with its pips
Writes ../42/media/textures/Item_TWA_Step_<Id><tier>.png and
Item_TWA_BagTier<tier>.png (32x32, drawn 8x). Needs Pillow."""
import os
from PIL import Image, ImageDraw, ImageFilter

S, N = 32, 8
W = S * N
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "42", "media", "textures")

# tier: material, its dark edge, thread
MAT = {
    1: ((206, 196, 178), (120, 110, 96), (245, 245, 240)),   # cloth / rags
    2: ((86, 124, 176), (40, 62, 100), (240, 236, 220)),     # denim
    3: ((196, 140, 84), (110, 72, 38), (238, 222, 190)),     # tan leather
    4: ((122, 78, 46), (60, 36, 20), (214, 186, 140)),       # dark leather + sinew
    5: ((176, 168, 70), (92, 88, 30), (250, 220, 60)),       # aramid
}
STEEL, STEEL_D = (196, 204, 214), (90, 98, 110)
GOLD = (236, 188, 70)
INK = (30, 26, 24)


def P(pts):
    return [(x * N, y * N) for x, y in pts]


CUR = {}


def new():
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    CUR["img"] = img
    return img, ImageDraw.Draw(img)


def finish(img, name):
    a = img.split()[3]
    ol = a.filter(ImageFilter.MaxFilter(2 * N - 3))
    bg = Image.new("RGBA", (W, W), (18, 16, 22, 0))
    bg.putalpha(ol.point(lambda v: int(v * 0.9)))
    bg.alpha_composite(img)
    os.makedirs(OUT, exist_ok=True)
    bg.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "Item_%s.png" % name))


def pips(d, t):
    """1..5 gold dots along the bottom"""
    w = 3.2
    x0 = 16 - (t * w) / 2 + 0.2
    for i in range(t):
        x = x0 + i * w
        d.ellipse(P([(x, 27.6), (x + 2.6, 30.2)]), fill=GOLD, outline=INK, width=N // 2)


def fabric(d, t, box=(5, 6, 25, 22), zig=True):
    m, e, _ = MAT[t]
    x0, y0, x1, y1 = box
    pts = [(x0, y0), (x1, y0), (x1, y1)]
    if zig:
        n = 6
        for i in range(n + 1):
            x = x1 - (x1 - x0) * i / n
            pts.append((x, y1 + (1.4 if i % 2 else 0)))
    else:
        pts.append((x0, y1))
    d.polygon(P(pts), fill=m, outline=e, width=N)


def stitch(d, t, a, b, n=5):
    th = MAT[t][2]
    (ax, ay), (bx, by) = a, b
    for i in range(n):
        f0, f1 = i / n, (i + 0.55) / n
        d.line(P([(ax + (bx - ax) * f0, ay + (by - ay) * f0), (ax + (bx - ax) * f1, ay + (by - ay) * f1)]), fill=th, width=int(N * 1.2))


def scissors(d, x, y, s=1.0):
    def q(px, py): return (x + px * s, y + py * s)
    d.line(P([q(0, 0), q(9, 9)]), fill=STEEL, width=int(N * 1.6))
    d.line(P([q(9, 0), q(0, 9)]), fill=STEEL, width=int(N * 1.6))
    for cx, cy in ((-1.2, 9.6), (10.2, 9.6)):
        d.ellipse(P([q(cx - 2, cy - 2), q(cx + 2, cy + 2)]), outline=(200, 60, 50), width=int(N * 1.3))


def needle(d, a, b):
    d.line(P([a, b]), fill=STEEL, width=int(N * 1.3))
    d.ellipse(P([(a[0] - 1, a[1] - 1), (a[0] + 1, a[1] + 1)]), outline=STEEL_D, width=N // 2)


def bag(d, t, box=(7, 7, 25, 25), straps=True):
    m, e, _ = MAT[t]
    x0, y0, x1, y1 = box
    d.rounded_rectangle(P([(x0, y0 + 3), (x1, y1)]), radius=3 * N, fill=m, outline=e, width=N)
    d.arc(P([(x0 + 4, y0 - 2), (x1 - 4, y0 + 7)]), 180, 360, fill=e, width=int(N * 1.4))
    if straps:
        d.line(P([(x0 + 4, y0 + 4), (x0 + 4, y1 - 1)]), fill=e, width=N)
        d.line(P([(x1 - 4, y0 + 4), (x1 - 4, y1 - 1)]), fill=e, width=N)


def arrow(d, a, b, col=GOLD):
    d.line(P([a, b]), fill=col, width=int(N * 1.6))
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    ln = max(0.01, (dx * dx + dy * dy) ** 0.5)
    ux, uy = dx / ln, dy / ln
    d.polygon(P([(bx + ux * 2, by + uy * 2), (bx - uy * 2, by + ux * 2), (bx + uy * 2, by - ux * 2)]), fill=col)


# ---------------------------------------------------------------- families
def f_cut(d, t):
    fabric(d, t, (3, 4, 23, 20))
    d.line(P([(5, 23), (27, 9)]), fill=MAT[t][2], width=N // 2)
    scissors(d, 15, 10, 1.0)


def f_sew(d, t):
    fabric(d, t, (4, 5, 26, 22), zig=False)
    stitch(d, t, (6, 14), (24, 14), 6)
    needle(d, (20, 4), (27, 12))
    d.line(P([(20, 4), (16, 9), (12, 13)]), fill=MAT[t][2], width=N)


def f_fit(d, t):
    bag(d, t)
    m, e, th = MAT[t]
    d.rectangle(P([(6, 15), (26, 18)]), fill=e)
    d.rectangle(P([(13, 13.5), (19, 19.5)]), outline=STEEL, width=int(N * 1.2))


def f_pocket(d, t):
    bag(d, t, straps=False)
    m, e, th = MAT[t]
    d.rounded_rectangle(P([(10, 15), (22, 24)]), radius=N, fill=tuple(min(255, v + 25) for v in m), outline=e, width=N)
    d.polygon(P([(10, 15), (22, 15), (16, 19)]), fill=e)
    stitch(d, t, (11, 22.5), (21, 22.5), 4)


def f_compress(d, t):
    bag(d, t, box=(9, 8, 23, 25), straps=False)
    m, e, th = MAT[t]
    for y in (13, 19):
        d.line(P([(8, y), (24, y)]), fill=INK, width=N)
    arrow(d, (2, 16), (7, 16))
    arrow(d, (30, 16), (25, 16))


def f_pad(d, t):
    m, e, th = MAT[t]
    box = P([(5, 7), (27, 24)])
    d.rounded_rectangle(box, radius=4 * N, fill=m, outline=e, width=N)
    # quilting, kept inside the cushion (drawn on a layer, masked)
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    for i in range(-2, 4):
        ld.line(P([(5 + i * 5, 24), (5 + i * 5 + 17, 7)]), fill=th, width=N // 2)
        ld.line(P([(5 + i * 5, 7), (5 + i * 5 + 17, 24)]), fill=th, width=N // 2)
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).rounded_rectangle(P([(6, 8), (26, 23)]), radius=3 * N, fill=255)
    alpha = Image.composite(layer.split()[3], Image.new("L", (W, W), 0), mask)
    layer.putalpha(alpha)
    CUR["img"].alpha_composite(layer)
    d.rounded_rectangle(box, radius=4 * N, outline=e, width=N)


def f_rivet(d, t):
    m, e, th = MAT[t]
    d.rounded_rectangle(P([(3, 12), (29, 19)]), radius=N, fill=m, outline=e, width=N)
    for x in (8, 16, 24):
        d.ellipse(P([(x - 2, 13.5), (x + 2, 17.5)]), fill=STEEL, outline=STEEL_D, width=N // 2)
    d.line(P([(18, 3), (26, 10)]), fill=(140, 96, 60), width=int(N * 1.8))
    d.rectangle(P([(23, 3), (29, 7)]), fill=STEEL, outline=STEEL_D, width=N // 2)


def f_trim(d, t):
    """lighter: a feather over a thin strip, an arrow down"""
    m, e, th = MAT[t]
    d.rounded_rectangle(P([(3, 20), (22, 24)]), radius=N, fill=m, outline=e, width=N)
    d.polygon(P([(9, 18), (13, 9), (19, 3), (21, 5), (17, 12), (11, 19)]), fill=(246, 244, 236), outline=(150, 146, 140), width=N // 2)
    d.line(P([(8, 21), (19, 4)]), fill=(150, 146, 140), width=N // 2)
    for k in range(3):
        d.line(P([(12 + k * 2, 14 - k * 3), (16 + k * 2, 15 - k * 3)]), fill=(190, 186, 178), width=N // 2)
    arrow(d, (26, 8), (26, 20))


def f_loop(d, t):
    m, e, th = MAT[t]
    d.rounded_rectangle(P([(4, 15), (28, 21)]), radius=N, fill=m, outline=e, width=N)
    for x in (9, 23):
        d.ellipse(P([(x - 4, 5), (x + 4, 17)]), outline=e, width=int(N * 2.2))
        d.ellipse(P([(x - 4, 5), (x + 4, 17)]), outline=m, width=int(N * 1.1))
    stitch(d, t, (6, 18), (26, 18), 6)


def f_holster(d, t):
    m, e, th = MAT[t]
    d.polygon(P([(9, 4), (21, 4), (23, 12), (19, 27), (13, 27), (9, 12)]), fill=m, outline=e, width=N)
    d.rectangle(P([(8, 4), (22, 8)]), fill=e)
    d.ellipse(P([(14, 5), (16, 7)]), fill=STEEL)
    stitch(d, t, (10.5, 12), (15, 25), 4)
    stitch(d, t, (21.5, 12), (17, 25), 4)


FAMILIES = {
    "BagCut": f_cut, "BagSew": f_sew, "BagFit": f_fit,
    "BagPocket": f_pocket, "BagCompress": f_compress, "BagPad": f_pad, "BagRivet": f_rivet,
    "BagTrim": f_trim, "BagLoop": f_loop, "BagHolster": f_holster,
}


def tier_bag(t):
    img, d = new()
    m, e, th = MAT[t]
    d.rounded_rectangle(P([(7, 6), (25, 26)]), radius=4 * N, fill=m, outline=e, width=N)
    d.rounded_rectangle(P([(10, 15), (22, 24)]), radius=2 * N, fill=tuple(min(255, v + 22) for v in m), outline=e, width=N)
    d.arc(P([(11, 1), (21, 10)]), 180, 360, fill=e, width=int(N * 1.6))
    d.line(P([(9, 11), (23, 11)]), fill=e, width=N)
    stitch(d, t, (11, 19), (21, 19), 4)
    for i in range(t):  # one more buckle per tier on the flap
        x = 16 - (t - 1) * 1.6 + i * 3.2
        d.rectangle(P([(x - 1, 9.6), (x + 1, 12.4)]), fill=GOLD)
    pips(d, t)
    finish(img, "TWA_BagTier%d" % t)


def main():
    n = 0
    for fam, fn in FAMILIES.items():
        for t in range(1, 6):
            img, d = new()
            fn(d, t)
            pips(d, t)
            finish(img, "TWA_Step_%s%d" % (fam, t))
            n += 1
    for t in range(1, 6):
        tier_bag(t)
        n += 1
    print("wrote %d icons" % n)


if __name__ == "__main__":
    main()
