#!/usr/bin/env python3.12
"""HARMONIE - Survivor Collection: icon / poster / Workshop preview, our own
art drawn by code (a display case of slots, a gold star)."""
import os, math
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(HERE, '..', '42')
GOLD, DARK, BROWN, CREAM = (245, 192, 80), (24, 18, 12), (120, 88, 44), (240, 230, 210)
COLS = [(110, 190, 90), (90, 150, 220), (230, 120, 90), (200, 160, 230), (240, 200, 90), (120, 210, 200)]

def case(size):
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = size / 256.0
    d.rounded_rectangle([12 * s, 22 * s, 244 * s, 234 * s], radius=22 * s, fill=DARK, outline=GOLD, width=max(2, int(8 * s)))
    cell = 58 * s
    for r in range(3):
        for c in range(3):
            x, y = 34 * s + c * (cell + 8 * s), 38 * s + r * (cell + 8 * s)
            got = (r * 3 + c) % 4 != 3
            d.rounded_rectangle([x, y, x + cell, y + cell], radius=8 * s, fill=(46, 36, 22) if got else (30, 24, 16), outline=BROWN, width=max(1, int(3 * s)))
            if got:
                col = COLS[(r * 3 + c) % len(COLS)]
                cx, cy, rr = x + cell / 2, y + cell / 2, cell * 0.28
                d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=col)
    # the star
    cx, cy, R, r2 = 196 * s, 190 * s, 46 * s, 20 * s
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rad = R if i % 2 == 0 else r2
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    d.polygon(pts, fill=GOLD, outline=(120, 80, 20))
    return im

case(256).resize((128, 128), Image.LANCZOS).save(os.path.join(MOD, 'icon.png'))
poster = Image.new('RGBA', (512, 512), (36, 28, 18, 255))
pd = ImageDraw.Draw(poster)
for i in range(0, 512, 32):
    pd.line([(0, i), (512, i)], fill=(44, 34, 22), width=1)
poster.alpha_composite(case(440), (36, 36))
poster.convert('RGB').save(os.path.join(MOD, 'poster.png'))
wp = os.path.join(HERE, '..', '..', '..', 'Workshop', 'HARMONIE - Survivor Collection')
if os.path.isdir(wp):
    poster.convert('RGB').resize((256, 256), Image.LANCZOS).save(os.path.join(wp, 'preview.png'))
print('art written')
