#!/usr/bin/python3
"""GTP 1.14.0: tab pictures for the Survivor Collection pages (our own art):
tab_collection.png = a display case with a gold star, tab_exchange.png = a
coin and a crate with arrows. Same size as tab_cook.png."""
import os, math
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '42', 'media', 'textures', 'GTP_UI')
ref = Image.open(os.path.join(OUT, 'tab_cook.png'))
S = 512
GOLD, DARK, LEAF, CREAM = (245, 195, 80, 255), (30, 44, 30, 255), (128, 230, 133, 255), (236, 245, 230, 255)
def star(d, cx, cy, R, r, col):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = R if i % 2 == 0 else r
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=col, outline=(110, 75, 20, 255))
im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.rounded_rectangle([40, 70, 472, 470], radius=40, fill=DARK, outline=LEAF, width=18)
cols = [(120, 200, 100, 255), (100, 160, 230, 255), (235, 130, 95, 255), (210, 170, 235, 255)]
for r in range(2):
    for c in range(3):
        x, y = 80 + c * 125, 110 + r * 160
        d.rounded_rectangle([x, y, x + 105, y + 135], radius=14, outline=LEAF, width=8)
        if (r * 3 + c) != 4:
            d.ellipse([x + 22, y + 32, x + 83, y + 93], fill=cols[(r * 3 + c) % 4])
star(d, 380, 380, 95, 42, GOLD)
im.resize(ref.size, Image.LANCZOS).save(os.path.join(OUT, 'tab_collection.png'))
im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.ellipse([40, 60, 250, 270], fill=GOLD, outline=(120, 80, 20, 255), width=12)
d.ellipse([90, 110, 200, 220], outline=(150, 100, 30, 255), width=10)
d.rectangle([270, 260, 470, 450], fill=(150, 105, 60, 255), outline=(80, 55, 30, 255), width=12)
d.line([(270, 355), (470, 355)], fill=(80, 55, 30, 255), width=10); d.line([(370, 260), (370, 450)], fill=(80, 55, 30, 255), width=10)
d.line([(250, 130), (420, 130), (420, 220)], fill=LEAF, width=26); d.polygon([(380, 210), (460, 210), (420, 260)], fill=LEAF)
d.line([(270, 400), (110, 400), (110, 300)], fill=CREAM, width=26); d.polygon([(70, 310), (150, 310), (110, 260)], fill=CREAM)
im.resize(ref.size, Image.LANCZOS).save(os.path.join(OUT, 'tab_exchange.png'))
print('tab pictures written', ref.size)
