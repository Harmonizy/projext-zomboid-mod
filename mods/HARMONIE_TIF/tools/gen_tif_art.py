#!/usr/bin/env python3.12
"""HARMONIE - TETRIS IS FUN: every picture of the mod, drawn by code (our own art).

python3.12 mods/HARMONIE_TIF/tools/gen_tif_art.py
  -> 42/media/textures/TIF/tif_*.png (32 px; drawn 4x and scaled down)
  -> 42/icon.png, 42/poster.png, Workshop preview (when the folder exists)
Button glyphs are WHITE (the window tints them); the logo and the container
kinds are in colour.
"""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
OUT = os.path.join(MOD, '42', 'media', 'textures', 'TIF')
os.makedirs(OUT, exist_ok=True)
S = 128          # drawing size
W = (255, 255, 255, 255)
TEAL = (92, 219, 189, 255)
ORANGE = (255, 170, 60, 255)
PURPLE = (170, 100, 240, 255)
RED = (235, 90, 80, 255)
BLUE = (80, 160, 255, 255)
YELLOW = (255, 215, 60, 255)
GREEN = (110, 210, 110, 255)
BROWN = (170, 120, 70, 255)
GREY = (170, 175, 185, 255)


def canvas():
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name, size=32):
    im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name + '.png'))


def L(d, pts, col=W, w=12):
    d.line(pts, fill=col, width=w, joint='curve')
    for p in (pts[0], pts[-1]):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=col)


def arrow(d, x1, y1, x2, y2, col=W, w=12, head=26):
    L(d, [(x1, y1), (x2, y2)], col, w)
    a = math.atan2(y2 - y1, x2 - x1)
    for s in (-1, 1):
        hx = x2 - head * math.cos(a + s * 0.6)
        hy = y2 - head * math.sin(a + s * 0.6)
        L(d, [(x2, y2), (hx, hy)], col, w)


def block(d, x, y, s, col):
    d.rounded_rectangle([x + 2, y + 2, x + s - 2, y + s - 2], radius=6, fill=col)
    hl = tuple(min(255, c + 60) for c in col[:3]) + (255,)
    d.rectangle([x + 6, y + 6, x + s - 6, y + 12], fill=hl)


# ---------------------------------------------------------------- logo
def logo():
    im, d = canvas()
    s = 36
    # a T piece and an L piece fitted together
    for (cx, cy, col) in [(10, 18, TEAL), (46, 18, TEAL), (82, 18, TEAL), (46, 54, TEAL),
                          (10, 54, ORANGE), (10, 90, ORANGE), (46, 90, ORANGE), (82, 90, PURPLE), (82, 54, PURPLE)]:
        block(d, cx, cy, s, col)
    return im


save(logo(), 'tif_logo')

# ---------------------------------------------------------------- header / toolbar glyphs
im, d = canvas(); L(d, [(30, 30), (98, 98)]); L(d, [(98, 30), (30, 98)]); save(im, 'tif_close')
im, d = canvas(); L(d, [(28, 82), (100, 82)]); save(im, 'tif_mini')
im, d = canvas(); d.rounded_rectangle([26, 30, 102, 98], radius=8, outline=W, width=12); L(d, [(26, 48), (102, 48)]); save(im, 'tif_expand')
im, d = canvas()  # hide = eye with a slash
d.ellipse([18, 40, 110, 88], outline=W, width=11); d.ellipse([50, 50, 78, 78], fill=W); L(d, [(26, 106), (102, 22)], W, 11); save(im, 'tif_hide')
im, d = canvas()  # pin
d.polygon([(46, 20), (82, 20), (78, 56), (92, 72), (36, 72), (50, 56)], fill=W); L(d, [(64, 72), (64, 110)], W, 10); save(im, 'tif_pin')
im, d = canvas()  # gear
cx = cy = 64
for i in range(8):
    a = i * math.pi / 4
    L(d, [(cx + 30 * math.cos(a), cy + 30 * math.sin(a)), (cx + 46 * math.cos(a), cy + 46 * math.sin(a))], W, 16)
d.ellipse([28, 28, 100, 100], outline=W, width=14); d.ellipse([54, 54, 74, 74], fill=W)
save(im, 'tif_settings')
im, d = canvas(); d.ellipse([20, 20, 84, 84], outline=W, width=12); L(d, [(78, 78), (108, 108)], W, 14); save(im, 'tif_search')
im, d = canvas()  # compact = two panes
d.rounded_rectangle([18, 26, 60, 102], radius=6, outline=W, width=10); d.rounded_rectangle([68, 26, 110, 102], radius=6, outline=W, width=10); save(im, 'tif_compact')
im, d = canvas()  # expanded = list + two panes
d.rounded_rectangle([12, 26, 40, 102], radius=5, fill=W); d.rounded_rectangle([48, 26, 82, 102], radius=5, outline=W, width=8); d.rounded_rectangle([88, 26, 118, 102], radius=5, outline=W, width=8); save(im, 'tif_expanded')
im, d = canvas(); d.rounded_rectangle([34, 34, 94, 94], radius=8, fill=W); save(im, 'tif_stop')
im, d = canvas(); arrow(d, 24, 44, 104, 44); arrow(d, 104, 84, 24, 84); save(im, 'tif_swap')
im, d = canvas()  # refresh
d.arc([22, 22, 106, 106], start=40, end=330, fill=W, width=12)
arrow(d, 100, 50, 104, 30, W, 12, 18); save(im, 'tif_refresh')
im, d = canvas()  # sort bars
for i, ww in enumerate((80, 60, 40)):
    L(d, [(24, 34 + i * 30), (24 + ww, 34 + i * 30)])
save(im, 'tif_sort')
im, d = canvas()  # range = radar rings
for r in (14, 32, 50):
    d.ellipse([64 - r, 64 - r, 64 + r, 64 + r], outline=W, width=8)
d.ellipse([58, 58, 70, 70], fill=W); save(im, 'tif_range')
im, d = canvas(); L(d, [(28, 66), (54, 92), (102, 36)], W, 14); save(im, 'tif_check')
im, d = canvas(); arrow(d, 20, 64, 108, 64, W, 14); save(im, 'tif_arrow')
im, d = canvas()  # far: walking feet
d.ellipse([30, 20, 58, 60], fill=W); d.ellipse([70, 56, 98, 96], fill=W); d.ellipse([34, 64, 52, 80], fill=W); d.ellipse([74, 100, 92, 116], fill=W); save(im, 'tif_far')
im, d = canvas()  # lock
d.rounded_rectangle([28, 58, 100, 112], radius=10, fill=W); d.arc([40, 18, 88, 74], start=180, end=360, fill=W, width=12); L(d, [(40, 46), (40, 60)], W, 12); L(d, [(88, 46), (88, 60)], W, 12); save(im, 'tif_lock')
im, d = canvas()  # star
pts = []
for i in range(10):
    r = 52 if i % 2 == 0 else 22
    a = -math.pi / 2 + i * math.pi / 5
    pts.append((64 + r * math.cos(a), 66 + r * math.sin(a)))
d.polygon(pts, fill=W); save(im, 'tif_star')
im, d = canvas()  # worn: a shirt
d.polygon([(40, 24), (88, 24), (112, 48), (96, 62), (90, 56), (90, 108), (38, 108), (38, 56), (32, 62), (16, 48)], fill=W); save(im, 'tif_worn')
im, d = canvas()  # locate: crosshair
d.ellipse([28, 28, 100, 100], outline=W, width=10)
for (a, b) in [((64, 12), (64, 40)), ((64, 88), (64, 116)), ((12, 64), (40, 64)), ((88, 64), (116, 64))]:
    L(d, [a, b], W, 10)
d.ellipse([56, 56, 72, 72], fill=W); save(im, 'tif_locate')

# ---------------------------------------------------------------- move buttons (white)
im, d = canvas()  # move all: three blocks + arrow
for i in range(3):
    d.rounded_rectangle([14, 18 + i * 32, 44, 44 + i * 32], radius=5, fill=W)
arrow(d, 58, 64, 112, 64, W, 12); save(im, 'tif_moveall')
im, d = canvas()  # matching: block = block
d.rounded_rectangle([12, 40, 46, 74], radius=5, fill=W); L(d, [(56, 50), (72, 50)], W, 9); L(d, [(56, 66), (72, 66)], W, 9)
d.rounded_rectangle([82, 40, 116, 74], radius=5, fill=W); L(d, [(30, 92), (98, 92)], W, 8); save(im, 'tif_matching')
im, d = canvas()  # selected: checked block + arrow
d.rounded_rectangle([12, 34, 58, 80], radius=6, outline=W, width=9); L(d, [(22, 58), (32, 68), (50, 44)], W, 9); arrow(d, 68, 58, 116, 58, W, 11); save(im, 'tif_selected')
im, d = canvas()  # quick stack: bolt into a box
d.rounded_rectangle([20, 70, 108, 112], radius=6, outline=W, width=10)
d.polygon([(70, 10), (40, 54), (62, 54), (52, 84), (88, 38), (66, 38)], fill=W); save(im, 'tif_quick')

# ---------------------------------------------------------------- Tetris tools (white, 1.1.0)
im, d = canvas()  # grid view: a 3 x 3 grid
for i in range(4):
    L(d, [(20 + i * 29, 20), (20 + i * 29, 108)], W, 8)
    L(d, [(20, 20 + i * 29), (108, 20 + i * 29)], W, 8)
save(im, 'tif_grid')
im, d = canvas()  # list view: three rows with a dot
for i in range(3):
    d.ellipse([16, 26 + i * 32, 32, 42 + i * 32], fill=W); L(d, [(46, 34 + i * 32), (110, 34 + i * 32)], W, 10)
save(im, 'tif_list')
im, d = canvas()  # auto pack: a big block, two small ones pushed into the corner by an arrow
d.rounded_rectangle([14, 14, 62, 62], radius=6, fill=W)
d.rounded_rectangle([68, 14, 94, 40], radius=5, fill=W)
d.rounded_rectangle([14, 68, 40, 94], radius=5, fill=W)
arrow(d, 112, 112, 66, 66, W, 11, 22)
save(im, 'tif_pack')
im, d = canvas()  # refill: a drop pouring into a half-full jar
d.polygon([(40, 10), (26, 36), (54, 36)], fill=W); d.ellipse([26, 24, 54, 52], fill=W)
d.rounded_rectangle([46, 52, 110, 118], radius=10, outline=W, width=10)
d.rectangle([54, 86, 102, 110], fill=W)
save(im, 'tif_refill')
im, d = canvas()  # position lock: a push pin over a cell
d.rectangle([16, 72, 112, 112], outline=W, width=8)
d.ellipse([42, 12, 86, 56], fill=W); L(d, [(64, 50), (64, 96)], W, 10)
save(im, 'tif_pinpos')

# ---------------------------------------------------------------- warehouse (white, 1.2.0)
im, d = canvas()  # label: a tag with a hole
d.polygon([(14, 64), (50, 22), (112, 22), (112, 106), (50, 106)], fill=W); d.ellipse([46, 54, 66, 74], fill=(0, 0, 0, 0)); save(im, 'tif_label')
im, d = canvas()  # stock: three stacked crates + a number line
for i, (x0, y0) in enumerate([(16, 70), (62, 70), (39, 26)]):
    d.rounded_rectangle([x0, y0, x0 + 42, y0 + 40], radius=5, outline=W, width=9)
save(im, 'tif_stock')
im, d = canvas()  # rules: a list with arrows
for i in range(3):
    L(d, [(14, 30 + i * 34), (54, 30 + i * 34)], W, 10); arrow(d, 66, 30 + i * 34, 110, 30 + i * 34, W, 8, 14)
save(im, 'tif_rules')
im, d = canvas()  # route: one arrow splitting into three boxes
L(d, [(16, 64), (54, 64)], W, 11)
for ty in (24, 64, 104):
    arrow(d, 54, 64, 94, ty, W, 9, 16)
save(im, 'tif_route')
im, d = canvas()  # learn: a light bulb
d.ellipse([34, 12, 94, 72], fill=W); d.rectangle([48, 70, 80, 92], fill=W); L(d, [(50, 104), (78, 104)], W, 9); save(im, 'tif_learn')
im, d = canvas(); arrow(d, 64, 108, 64, 24, W, 14, 30); save(im, 'tif_up')
im, d = canvas(); arrow(d, 64, 20, 64, 104, W, 14, 30); save(im, 'tif_down')
im, d = canvas(); L(d, [(64, 24), (64, 104)], W, 16); L(d, [(24, 64), (104, 64)], W, 16); save(im, 'tif_plus')
im, d = canvas()  # trash can
d.rectangle([36, 40, 92, 110], outline=W, width=10); L(d, [(26, 32), (102, 32)], W, 10); L(d, [(54, 20), (74, 20)], W, 10)
L(d, [(54, 54), (54, 96)], W, 7); L(d, [(74, 54), (74, 96)], W, 7); save(im, 'tif_trash')
im, d = canvas()  # edit: a pencil
d.polygon([(30, 98), (36, 74), (88, 22), (106, 40), (54, 92)], fill=W); d.polygon([(22, 106), (30, 98), (36, 104)], fill=W); save(im, 'tif_edit')
# label icons (tinted by the label colour)
im, d = canvas(); d.rectangle([18, 40, 110, 108], outline=W, width=10); L(d, [(18, 56), (110, 56)], W, 9); save(im, 'tif_lbl_box')
im, d = canvas(); d.rectangle([50, 18, 78, 110], fill=W); d.rectangle([18, 50, 110, 78], fill=W); save(im, 'tif_lbl_med')
im, d = canvas(); d.ellipse([22, 34, 106, 112], fill=W); L(d, [(64, 34), (70, 14)], W, 8); d.ellipse([70, 12, 98, 30], fill=W); save(im, 'tif_lbl_food')
im, d = canvas()  # cold: snowflake
for k in range(3):
    a_ = k * math.pi / 3
    L(d, [(64 - 48 * math.cos(a_), 64 - 48 * math.sin(a_)), (64 + 48 * math.cos(a_), 64 + 48 * math.sin(a_))], W, 9)
save(im, 'tif_lbl_cold')
im, d = canvas(); L(d, [(30, 98), (100, 28)], W, 12); L(d, [(22, 78), (50, 106)], W, 10); L(d, [(18, 110), (32, 96)], W, 12); save(im, 'tif_lbl_weapon')
im, d = canvas()  # wrench
d.ellipse([70, 14, 112, 56], outline=W, width=14); L(d, [(78, 50), (24, 104)], W, 16); save(im, 'tif_lbl_tool')
im, d = canvas(); d.polygon([(18, 96), (34, 50), (64, 34), (96, 44), (112, 88), (84, 110), (40, 112)], fill=W); save(im, 'tif_lbl_ore')
im, d = canvas(); d.polygon([(64, 112), (14, 52), (36, 22), (92, 22), (114, 52)], fill=W); save(im, 'tif_lbl_gem')
im, d = canvas()
d.rounded_rectangle([10, 56, 118, 96], radius=12, fill=W); d.polygon([(30, 58), (44, 32), (88, 32), (102, 58)], fill=W)
d.ellipse([22, 84, 50, 112], fill=(0, 0, 0, 0), outline=W, width=8); d.ellipse([78, 84, 106, 112], fill=(0, 0, 0, 0), outline=W, width=8); save(im, 'tif_lbl_car')
im, d = canvas(); d.polygon([(40, 24), (88, 24), (112, 48), (96, 62), (90, 56), (90, 108), (38, 108), (38, 56), (32, 62), (16, 48)], fill=W); save(im, 'tif_lbl_cloth')
im, d = canvas(); d.rounded_rectangle([26, 18, 102, 110], radius=6, fill=W); d.rectangle([38, 18, 46, 110], fill=(0, 0, 0, 0)); save(im, 'tif_lbl_book')
im, d = canvas()
pts = []
for i in range(10):
    r = 52 if i % 2 == 0 else 22
    a_ = -math.pi / 2 + i * math.pi / 5
    pts.append((64 + r * math.cos(a_), 66 + r * math.sin(a_)))
d.polygon(pts, fill=W); save(im, 'tif_lbl_star')

# ---------------------------------------------------------------- container kinds (colour)
def kind_inv():
    im, d = canvas()  # a person
    d.ellipse([46, 10, 82, 46], fill=TEAL); d.rounded_rectangle([30, 52, 98, 118], radius=18, fill=TEAL)
    return im
def kind_bag():
    im, d = canvas()
    d.rounded_rectangle([24, 36, 104, 116], radius=16, fill=BROWN); d.arc([42, 10, 86, 56], start=180, end=360, fill=BROWN, width=10)
    d.rounded_rectangle([40, 64, 88, 92], radius=6, fill=(120, 80, 45, 255))
    return im
def kind_box():
    im, d = canvas()
    d.rectangle([18, 36, 110, 112], fill=(190, 140, 80, 255)); d.rectangle([18, 36, 110, 52], fill=(150, 105, 55, 255)); L(d, [(64, 36), (64, 112)], (130, 90, 45, 255), 8)
    return im
def kind_fridge():
    im, d = canvas()
    d.rounded_rectangle([32, 10, 96, 118], radius=8, fill=(200, 225, 240, 255)); L(d, [(32, 52), (96, 52)], (120, 150, 170, 255), 6); L(d, [(84, 22), (84, 40)], GREY, 6); L(d, [(84, 64), (84, 90)], GREY, 6)
    return im
def kind_floor():
    im, d = canvas()
    d.polygon([(10, 96), (64, 70), (118, 96), (64, 122)], fill=(140, 120, 95, 255)); d.rounded_rectangle([44, 40, 84, 84], radius=6, fill=GREEN)
    return im
def kind_car():
    im, d = canvas()
    d.rounded_rectangle([10, 56, 118, 98], radius=14, fill=BLUE); d.polygon([(30, 58), (44, 30), (88, 30), (102, 58)], fill=BLUE)
    d.ellipse([22, 84, 50, 112], fill=(40, 40, 50, 255)); d.ellipse([78, 84, 106, 112], fill=(40, 40, 50, 255))
    return im
def kind_corpse():
    im, d = canvas()
    d.rounded_rectangle([14, 64, 114, 98], radius=16, fill=(140, 160, 120, 255)); d.ellipse([88, 52, 120, 84], fill=(140, 160, 120, 255)); L(d, [(30, 40), (50, 56)], RED, 8); L(d, [(50, 40), (30, 56)], RED, 8)
    return im
for name, fn in [('tif_k_inv', kind_inv), ('tif_k_bag', kind_bag), ('tif_k_box', kind_box), ('tif_k_fridge', kind_fridge),
                 ('tif_k_floor', kind_floor), ('tif_k_car', kind_car), ('tif_k_corpse', kind_corpse)]:
    save(fn(), name)

# ---------------------------------------------------------------- mod icon / poster
lg = logo()
icon = Image.new('RGBA', (128, 128), (14, 22, 26, 255))
icon.alpha_composite(lg.resize((112, 112), Image.LANCZOS), (8, 8))
icon.convert('RGB').save(os.path.join(MOD, '42', 'icon.png'))


def poster(size):
    w, h = size
    im = Image.new('RGBA', (w, h), (12, 18, 22, 255))
    d = ImageDraw.Draw(im)
    cell = w // 16
    import random
    rnd = random.Random(7)
    cols = [TEAL, ORANGE, PURPLE, BLUE, YELLOW, GREEN, RED]
    for row in range(h // cell - 5, h // cell):
        for c in range(16):
            if rnd.random() < 0.82:
                block(d, c * cell, row * cell, cell, cols[rnd.randrange(len(cols))])
    big = lg.resize((w // 3, w // 3), Image.LANCZOS)
    im.alpha_composite(big, (w // 2 - big.width // 2, h // 10))
    try:
        f1 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', w // 11)
        f2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', w // 26)
    except OSError:
        f1 = f2 = ImageFont.load_default()
    for text, font, y, col in [('TETRIS IS FUN', f1, h // 10 + big.height + 10, TEAL),
                               ('HARMONIE', f2, h // 10 + big.height + 10 + w // 9, (220, 225, 230, 255)),
                               ('Less sorting. More surviving.', f2, h // 10 + big.height + 10 + w // 9 + w // 20, (200, 205, 210, 255))]:
        tw = d.textlength(text, font=font)
        d.text(((w - tw) / 2, y), text, font=font, fill=col)
    return im.convert('RGB')


poster((512, 512)).save(os.path.join(MOD, '42', 'poster.png'))
ws = os.path.join(os.path.dirname(os.path.dirname(MOD)), 'Workshop', 'HARMONIE - TETRIS IS FUN')
if os.path.isdir(ws):
    poster((256, 256)).save(os.path.join(ws, 'preview.png'))
print('pictures written to', OUT)
