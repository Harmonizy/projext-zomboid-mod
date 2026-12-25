#!/usr/bin/env python3
"""HARMONIE - THIS WORLD IS DIE: our own pixel pictures (Pillow).
Run: python3 tools/art_twid.py   -> 42/media/textures/HARMONIE_TWID/*.png
Everything is drawn dot by dot and enlarged 6 times without smoothing.
To use other pictures: keep the file names and sizes."""
import os, random
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "42", "media", "textures", "HARMONIE_TWID")
os.makedirs(OUT, exist_ok=True)
Z = 6
def save(im, name, z=Z): im.resize((im.width * z, im.height * z), Image.NEAREST).save(os.path.join(OUT, name + ".png"), optimize=True)
def new(w, h, c=(0, 0, 0, 0)): im = Image.new("RGBA", (w, h), c); return im, ImageDraw.Draw(im)

INK = (22, 26, 24, 255); COAT = (196, 148, 52, 255); COAT_D = (146, 104, 36, 255); COAT_L = (228, 186, 88, 255)
MASK = (62, 72, 68, 255); GLASS = (150, 226, 190, 255); GLASS_L = (226, 255, 240, 255); BOOT = (52, 44, 40, 255); PANTS = (70, 82, 98, 255); PANTS_D = (50, 60, 74, 255)
BAG = (92, 122, 74, 255); BAG_D = (66, 90, 54, 255); BAG_L = (126, 158, 100, 255); FILT = (188, 70, 52, 255); ROPE = (214, 196, 150, 255)
SKIN = (138, 168, 116, 255); SKIN_D = (102, 130, 88, 255); SHIRT = (128, 92, 100, 255); SHIRT_D = (98, 68, 78, 255)
LEGS = [((-3, 0), (3, 0)), ((-1, 1), (1, 0)), ((3, 0), (-3, 0)), ((1, 0), (-1, 1))]     # left foot, right foot: x, lift

def outline(im):
    """a dark line round everything: reads well on any background"""
    src = im.load(); o = im.copy(); d = o.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3] == 0 and any(0 <= x + a < im.width and 0 <= y + b < im.height and src[x + a, y + b][3] > 200 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): d[x, y] = INK
    return o

def person(frame, big_bag, wave=None):
    """24 x 32, a small person with a hooded coat and a gas mask, walks to the right"""
    im, d = new(24, 32)
    bob = 0 if wave is not None else (1 if frame % 2 else 0)
    (lx, ll), (rx, rl) = LEGS[frame] if wave is None else ((-2, 0), (2, 0))
    d.rectangle((10 + lx, 23, 12 + lx, 28 - ll), fill=PANTS_D); d.rectangle((10 + lx, 28 - ll, 13 + lx, 30 - ll), fill=BOOT)
    d.rectangle((11 + rx, 23, 13 + rx, 28 - rl), fill=PANTS); d.rectangle((11 + rx, 28 - rl, 14 + rx, 30 - rl), fill=BOOT)
    y = bob
    if big_bag:
        d.rectangle((1, 9 + y, 8, 23 + y), fill=BAG); d.rectangle((1, 9 + y, 2, 23 + y), fill=BAG_D); d.rectangle((3, 10 + y, 7, 11 + y), fill=BAG_L)
        d.rectangle((2, 16 + y, 6, 21 + y), fill=BAG_D); d.rectangle((3, 17 + y, 5, 18 + y), fill=BAG_L)
        d.rectangle((1, 5 + y, 8, 8 + y), fill=(176, 96, 74, 255)); d.rectangle((1, 5 + y, 2, 8 + y), fill=(136, 70, 56, 255)); d.line((4, 5 + y, 4, 8 + y), fill=ROPE)
        d.point((8, 24 + y), fill=ROPE); d.rectangle((6, 24 + y, 7, 26 + y), fill=(160, 166, 170, 255))
    else:
        d.rectangle((4, 13 + y, 8, 21 + y), fill=BAG); d.rectangle((4, 13 + y, 4, 21 + y), fill=BAG_D); d.rectangle((5, 14 + y, 7, 14 + y), fill=BAG_L)
    d.rectangle((8, 13 + y, 16, 23 + y), fill=COAT); d.rectangle((8, 13 + y, 9, 23 + y), fill=COAT_D); d.rectangle((8, 23 + y, 16, 23 + y), fill=COAT_D); d.rectangle((14, 15 + y, 15, 15 + y), fill=COAT_L); d.line((9, 13 + y, 12, 19 + y), fill=BAG_D)
    # hood and mask
    d.rectangle((7, 2 + y, 16, 13 + y), fill=COAT); d.rectangle((8, 1 + y, 15, 1 + y), fill=COAT_L); d.rectangle((7, 3 + y, 7, 12 + y), fill=COAT_D)
    d.rectangle((10, 4 + y, 17, 11 + y), fill=MASK)
    blink = wave == 1
    for ex in (11, 15):
        d.rectangle((ex, 6 + y, ex + 1, 8 + y), fill=GLASS)
        if blink: d.rectangle((ex, 6 + y, ex + 1, 7 + y), fill=MASK)
        else: d.point((ex, 6 + y), fill=GLASS_L)
    d.rectangle((16, 9 + y, 19, 11 + y), fill=FILT); d.rectangle((19, 9 + y, 19, 11 + y), fill=(236, 116, 86, 255))
    # arm
    if wave is None:
        a = (-2, 0, 2, 0)[frame]
        d.rectangle((11 + a, 15 + y, 13 + a, 20 + y), fill=COAT_L); d.rectangle((11 + a, 20 + y, 13 + a, 21 + y), fill=BOOT)
    else:
        a = 1 if wave else -1
        d.rectangle((16, 13 + y, 18, 15 + y), fill=COAT_L); d.rectangle((18 + (a > 0), 8 + y, 20 + (a > 0), 14 + y), fill=COAT_L); d.rectangle((18 + a, 6 + y, 20 + a, 8 + y), fill=BOOT)
    return outline(im)

def zombie(frame):
    """20 x 28, a small zombie that means well"""
    im, d = new(20, 28)
    (lx, ll), (rx, rl) = LEGS[frame]
    y = frame % 2
    d.rectangle((7 + lx // 2, 19, 9 + lx // 2, 25 - ll), fill=PANTS_D); d.rectangle((7 + lx // 2, 25 - ll, 10 + lx // 2, 26 - ll), fill=SKIN_D)
    d.rectangle((9 + rx // 2, 19, 11 + rx // 2, 25 - rl), fill=PANTS); d.rectangle((9 + rx // 2, 25 - rl, 12 + rx // 2, 26 - rl), fill=SKIN)
    d.rectangle((6, 11 + y, 12, 19 + y), fill=SHIRT); d.rectangle((6, 11 + y, 7, 19 + y), fill=SHIRT_D); d.point((9, 19 + y), fill=(0, 0, 0, 0)); d.point((12, 18 + y), fill=(0, 0, 0, 0)); d.rectangle((10, 14 + y, 11, 15 + y), fill=(214, 174, 90, 255))
    d.rectangle((5, 2 + y, 14, 11 + y), fill=SKIN); d.rectangle((5, 2 + y, 6, 11 + y), fill=SKIN_D); d.rectangle((6, 1 + y, 12, 2 + y), fill=(72, 60, 54, 255)); d.point((13, 1 + y), fill=(72, 60, 54, 255)); d.point((9, 0 + y), fill=(72, 60, 54, 255))
    d.rectangle((9, 5 + y, 10, 7 + y), fill=(250, 250, 236, 255)); d.point((10, 6 + y), fill=INK); d.rectangle((13, 5 + y, 14, 6 + y), fill=(250, 250, 236, 255)); d.point((14, 6 + y), fill=INK)
    d.rectangle((10, 9 + y, 13, 9 + y), fill=(92, 40, 48, 255)); d.point((12, 10 + y), fill=(250, 250, 236, 255)); d.point((7, 8 + y), fill=(214, 140, 130, 255))
    s = 0 if frame < 2 else 1
    d.rectangle((11, 12 + y + s, 17, 13 + y + s), fill=SKIN); d.rectangle((17, 12 + y + s, 18, 14 + y + s), fill=SKIN_D); d.rectangle((9, 14 + y - s, 15, 15 + y - s), fill=SKIN_D); d.rectangle((15, 14 + y - s, 16, 16 + y - s), fill=SKIN)
    return outline(im)

for f in range(4):
    save(person(f, False), f"walk_out_{f+1}"); save(person(f, True), f"walk_back_{f+1}"); save(zombie(f), f"zombie_{f+1}")
for f in range(2):
    save(person(0, False, f), f"wave_out_{f+1}"); save(person(0, True, f), f"wave_back_{f+1}")

W, H = 160, 60
def sky(name, cols, sun):
    im, d = new(W, H)
    for y in range(H):      # bands, no smooth gradient
        d.line((0, y, W, y), fill=cols[min(len(cols) - 1, y * len(cols) // H)] + (255,))
    for i in range(1, len(cols)):   # a dithered edge between two bands
        y = i * H // len(cols)
        for x in range(0, W, 2): d.point((x + i % 2, y - 1), fill=cols[i] + (255,))
    x, y, r, c = sun
    d.ellipse((x - r - 2, y - r - 2, x + r + 2, y + r + 2), fill=tuple(int(c[i] * .55 + cols[1][i] * .45) for i in range(3)) + (255,)); d.ellipse((x - r, y - r, x + r, y + r), fill=c + (255,))
    rnd = random.Random(name)
    for _ in range(9):
        cx, cy = rnd.randrange(8, W - 26), rnd.randrange(3, 24); w = rnd.randrange(8, 18)
        c2 = tuple(min(255, v + 12) for v in cols[max(0, cy * len(cols) // H)]); d.rectangle((cx, cy, cx + w, cy + 1), fill=c2 + (255,)); d.rectangle((cx + 3, cy - 1, cx + w - 3, cy - 1), fill=c2 + (255,))
    save(im, name)
sky("sky_out", [(20, 34, 30), (28, 48, 40), (42, 66, 50), (66, 88, 56), (98, 112, 60), (130, 130, 66)], (118, 26, 7, (222, 214, 122)))
sky("sky_back", [(26, 26, 46), (44, 36, 62), (78, 50, 72), (126, 70, 74), (180, 100, 72), (222, 142, 78)], (116, 38, 9, (255, 214, 128)))

im, d = new(W, H)     # broken houses, the ends fit together
rnd = random.Random(11)
x = 2
while x < W - 16:
    w, h = rnd.randrange(12, 24), rnd.randrange(16, 34)
    w = min(w, W - 3 - x)
    c = rnd.choice([(30, 42, 38), (26, 36, 34), (36, 48, 42)]); top = 50 - h
    d.rectangle((x, top, x + w, 50), fill=c + (255,)); d.rectangle((x, top, x + 1, 50), fill=tuple(v + 12 for v in c) + (255,))
    if rnd.random() < .5: d.polygon((x - 1, top, x + w + 1, top, x + w // 2, top - 7), fill=tuple(v - 6 for v in c) + (255,))
    else:
        for i in range(0, w, 3): d.rectangle((x + i, top, x + i + 1, top + rnd.randrange(0, 5)), fill=(0, 0, 0, 0))
    for wy in range(top + 6, 46, 8):
        for wx in range(x + 4, x + w - 3, 6): d.rectangle((wx, wy, wx + 2, wy + 3), fill=(206, 178, 84, 255) if rnd.random() < .10 else (16, 24, 22, 255))
    x += w + rnd.randrange(2, 9)
for px in (30, 110):   # poles with a wire between them
    d.rectangle((px, 14, px, 50), fill=(20, 26, 24, 255)); d.rectangle((px - 4, 17, px + 4, 17), fill=(20, 26, 24, 255))
for a in range(80):
    s = int(5 * (1 - ((a - 40) / 40) ** 2)); d.point((30 + a, 18 + s), fill=(20, 26, 24, 255)); d.point(((110 + a) % W, 18 + s), fill=(20, 26, 24, 255))
save(im, "ruins")

im, d = new(W, 10)
d.rectangle((0, 0, W, 10), fill=(44, 52, 44, 255)); d.rectangle((0, 0, W, 0), fill=(92, 106, 76, 255)); d.rectangle((0, 1, W, 1), fill=(66, 78, 60, 255))
for x in range(4, W, 20): d.rectangle((x, 5, x + 9, 5), fill=(150, 134, 74, 255))
for _ in range(46): d.point((rnd.randrange(W), rnd.randrange(2, 10)), fill=(60, 70, 58, 255))
for _ in range(14): gx = rnd.randrange(2, W - 2); d.point((gx, 0), fill=(126, 146, 92, 255))
save(im, "ground")

im, d = new(W, 40)     # fog: flat puffs in three strengths, wraps round
for a, n, ymin in ((26, 16, 0), (38, 15, 10), (54, 14, 20)):
    lay, ld = new(W, 40)
    for _ in range(n):
        w, h = rnd.randrange(20, 46), rnd.randrange(5, 12); x, y = rnd.randrange(W), rnd.randrange(ymin, 38)
        for o in (-W, 0, W): ld.rectangle((x + o + 2, y, x + o + w - 2, y + h), fill=(176, 206, 130, a)); ld.rectangle((x + o, y + 2, x + o + w, y + h - 2), fill=(176, 206, 130, a))
    im = Image.alpha_composite(im, lay)
save(im, "fog")

im, d = new(48, 48)    # the colony: a lit house with a flag and a fence
WALL, WALL_D, ROOF = (122, 92, 66, 255), (92, 68, 50, 255), (72, 52, 58, 255)
d.rectangle((8, 22, 40, 46), fill=WALL); d.rectangle((8, 22, 10, 46), fill=WALL_D)
for y in range(26, 46, 4): d.line((11, y, 40, y), fill=WALL_D)
d.polygon((4, 23, 44, 23, 36, 10, 12, 10), fill=ROOF); d.line((12, 10, 36, 10), fill=(104, 78, 80, 255))
for x in (13, 29): d.rectangle((x, 28, x + 6, 34), fill=(255, 222, 122, 255)); d.line((x + 3, 28, x + 3, 34), fill=WALL_D); d.line((x, 31, x + 6, 31), fill=WALL_D)
d.rectangle((21, 34, 27, 46), fill=(255, 238, 170, 255)); d.rectangle((21, 34, 21, 46), fill=(196, 140, 74, 255))
d.rectangle((24, 0, 24, 10), fill=(180, 180, 170, 255)); d.rectangle((25, 1, 33, 6), fill=(236, 190, 78, 255)); d.rectangle((28, 2, 30, 5), fill=INK)
for x in range(0, 8, 3): d.rectangle((x, 38, x + 1, 46), fill=WALL_D); d.rectangle((40 + x, 38, 41 + x, 46), fill=WALL_D)
d.line((0, 41, 8, 41), fill=WALL_D); d.line((40, 41, 47, 41), fill=WALL_D)
save(outline(im), "house")

# ---- signs: 16 x 16 dots, white (the window gives the colour)
SIGNS = {
"tab_map": ["................","......##........",".###.####.##....",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..",".###.####.####..","..##.####.####..",".........###....","................","................"],
"tab_party": ["................","....###.........","...#####...##...","...#####..####..","...#####..####..","....###...####..","...........##...","..#######.......",".#########.###..",".#########.####.",".#########.####.",".#########.####.",".#########.####.","................","................","................"],
"tab_missions": ["................","...###########..","...#.........#..","...#.##.####.#..","...#.........#..","...#.##.####.#..","...#.........#..","...#.##.####.#..","...#.........#..","...#.##.##...#..","...#.........#..","...#.......###..","...#.......#....","...#########....","................","................"],
"tab_body": ["................","......####......","......####......","......####......","....########....","...##########...","...##.####.##...","...##.####.##...","...##.####.##...","......####......","......####......","......#..#......","......#..#......",".....##..##.....","................","................"],
"tab_log": ["................","..############..","..#..........#..","..#.########.#..","..#..........#..","..#.######...#..","..#..........#..","..#.########.#..","..#..........#..","..#.####.....#..","..#..........#..","..############..","................","................","................","................"],
"tab_guide": ["................","....#######.....","...#########....","...###...###....","...###...###....",".........###....","........###.....",".......###......","......###.......","......###.......","................","......###.......","......###.......","................","................","................"],
"tab_admin": ["................","......####......","..##..####..##..","..############..","...##########...","...####..####...",".#####....#####.",".####......####.",".####......####.",".#####....#####.","...####..####...","...##########...","..############..","..##..####..##..","......####......","................"],
"ic_zombie": ["................","....#######.....","...#########....","..###########...","..##...##...#...","..##.#.##.#.#...","..##...##...#...","..###########...","..#####.#####...","...#########....","...#.#.#.#.#....","...#########....","....#######.....","................","................","................"],
"ic_people": ["................","......###.......",".....#####......",".....#####......",".....#####......","......###.......","................","....#######.....","...#########....","..###########...","..###########...","..###########...","..###########...","................","................","................"],
"ic_clock": ["................",".....#####......","...##.....##....","..#....#....#...","..#....#....#...",".#.....#.....#..",".#.....#.....#..",".#.....####..#..",".#...........#..",".#...........#..","..#.........#...","..#.........#...","...##.....##....",".....#####......","................","................"],
"ic_shield": ["................",".......#........","....#######.....","..###########...","..#####.#####...","..#####.#####...","..###.....###...","..#####.#####...","..#####.#####...","...####.####....","...#########....","....#######.....",".....#####......",".......#........","................","................"],
"ic_house": ["................",".......#........","......###.......",".....#####......","....#######.....","...#########....","..###########...",".#############..","...#########....","...###...###....","...###...###....","...###...###....","...###...###....","................","................","................"],
"ic_fog": ["................","................","....#####.......","..#########.....",".############...","................","...###########..",".#########......","................",".####.########..","....#######.....","................","..######.###....","................","................","................"],
"ic_lock": ["................",".....#####......","....##...##.....","....#.....#.....","....#.....#.....","....#.....#.....","..###########...","..###########...","..#####.#####...","..####...####...","..#####.#####...","..#####.#####...","..###########...","................","................","................"],
"ic_dice": ["................","..############..","..############..","..##..####..##..","..##..####..##..","..############..","..############..","..#####..#####..","..#####..#####..","..############..","..############..","..##..####..##..","..##..####..##..","..############..","..############..","................"],
"ic_save": ["................","..############..","..##.......###..","..##.......####.","..##.......####.","..##.......####.","..#############.","..#############.","..###.......###.","..###.#####.###.","..###.......###.","..###.#####.###.","..###.......###.","..#############.","................","................"],
"ic_copy": ["................","..#########.....","..#.......#.....","..#.......#.....","..#..#########..","..#..#.......#..","..#..#.#####.#..","..#..#.......#..","..####.#####.#..",".....#.......#..",".....#.#####.#..",".....#.......#..",".....#########..","................","................","................"],
"ic_delete": ["................",".....#####......","..###########...","................","...#########....","...#.#.#.#.#....","...#.#.#.#.#....","...#.#.#.#.#....","...#.#.#.#.#....","...#.#.#.#.#....","...#.#.#.#.#....","...#########....","....#######.....","................","................","................"],
}
SIGNS.update({"g_size": ["................",".####......####.",".#............#.",".#............#.",".#............#.","................","......####......","......####......","......####......","......####......","................",".#............#.",".#............#.",".#............#.",".####......####.","................"],
"g_type": ["................",".......#........","......###.......","......###.......",".....#####......",".....##.##......","....###.###.....","....###.###.....","...####.####....","...####.####....","..###########...","..#####.#####...",".#############..","................","................","................"],
"g_loot": ["................","................","......####......",".....#....#.....","..############..",".##############.",".##############.",".######..######.",".######..######.",".##############.",".##############.",".##############.","................","................","................","................"],
"g_cars": ["................","................","................",".....######.....","....#..#...#....","...#...#....#...","..############..",".##############.",".##############.",".###..####..###.","....##....##....","....##....##....","................","................","................","................"]})
import math
def blade(x, y):
    dx, dy = x - 7.5, y - 7.5; r = math.hypot(dx, dy); w = math.degrees(math.atan2(dy, dx)) % 360
    return "#" if r < 1.6 or (2.6 < r < 7.8 and any(abs((w - c + 180) % 360 - 180) < 29 for c in (30, 150, 270))) else "."
SIGNS.update({"ic_rad": ["".join(blade(x, y) for x in range(16)) for y in range(16)],
"ic_mask": ["................","....########....","...##########...","..############..","..#...####...#..","..#...####...#..","..#...####...#..","..############..","..############..","...###....###...",".####.####.####.",".####.####.####.",".####.####.####.","......####......","................","................"],
"ic_exit": ["................","..#######.......","..#.....#.......","..#.....#..#....","..#.....#..##...","..#........###..","..#..##########.","..#..###########","..#..##########.","..#........###..","..#.....#..##...","..#.....#..#....","..#.....#.......","..#######.......","................","................"]})
SIGNS["g_time"], SIGNS["g_people"], SIGNS["g_zombies"] = SIGNS["ic_clock"], SIGNS["ic_people"], SIGNS["ic_zombie"]
for n, rows in SIGNS.items():
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), (n, [len(r) for r in rows])
    im, d = new(16, 16)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == "#": im.putpixel((x, y), (255, 255, 255, 255))
    save(im, n, 3)

# ---- the logo: the mask from the front, on a warning sign
im, d = new(32, 32)
d.rounded_rectangle((0, 0, 31, 31), 6, fill=(20, 28, 24, 255)); d.rounded_rectangle((1, 1, 30, 30), 5, outline=(236, 190, 78, 255))
d.rectangle((8, 5, 23, 7), fill=COAT_L); d.rectangle((6, 7, 25, 20), fill=COAT); d.rectangle((6, 7, 7, 20), fill=COAT_D); d.rectangle((9, 9, 22, 21), fill=MASK); d.rectangle((11, 21, 20, 23), fill=MASK)
for x in (10, 17): d.rectangle((x, 11, x + 4, 15), fill=GLASS); d.rectangle((x, 11, x + 1, 12), fill=GLASS_L)
d.rectangle((13, 18, 18, 24), fill=FILT); d.rectangle((14, 19, 17, 19), fill=INK); d.rectangle((14, 21, 17, 21), fill=INK); d.rectangle((14, 23, 17, 23), fill=INK)
for x in (5, 23): d.rectangle((x, 19, x + 4, 23), fill=FILT); d.rectangle((x + 1, 20, x + 3, 22), fill=(236, 116, 86, 255))
save(im, "logo", 4)

# ---- the moodle and the Modern Status bar: media/ui/TWID_Radiation.png (30) and Moodles/128
UI = os.path.join(OUT, "..", "..", "ui"); os.makedirs(os.path.join(UI, "Moodles", "128"), exist_ok=True)
for size, path in ((30, UI), (128, os.path.join(UI, "Moodles", "128"))):
    n = size * 8; im, d = new(n, n); c = n / 2; f = (208, 240, 96, 255)
    q = lambda r: (c - r * n, c - r * n, c + r * n, c + r * n)
    for col, grow in ((INK, 0.035), (f, 0)):
        for at in (30, 150, 270): d.pieslice(q(0.44 + grow), at - 30 - grow * 160 - 0, at + 30 + grow * 160, fill=col)
        if col is INK: d.ellipse(q(0.17), fill=INK)
        else: d.ellipse(q(0.135), fill=INK); d.ellipse(q(0.095), fill=f)
    im.resize((size, size), Image.LANCZOS).save(os.path.join(path, "TWID_Radiation.png"), optimize=True)
print(len(os.listdir(OUT)), "pictures")
