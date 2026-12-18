#!/usr/bin/env python3.12
"""HARMONIE - Event Nor Eated: the window's PIXEL pictures (owner 2026-12-18:
"draw the extra tab pictures with code, pixel style"). Our own art: small
grids drawn by hand (ASCII maps) or by code, scaled up with NEAREST so the
pixels stay sharp.

python3.12 mods/HARMONIE_EventNorEated/tools/gen_evt_pixel.py
  -> 42/media/textures/HARMONIE_EVT_UI/
     tab_goals / helpers / skins / guide / admin / xmas / template .png   64 px (16 x 4)
     rank_1 / rank_2 / rank_3 / lock / dice .png                        32 px (16 x 2)
     header_xmas.png     1024 x 80  (256 x 20 x 4) -- strip over the goals
     complete.png         512 x 256 (128 x 64 x 4) -- shown when the tree is done
"""
import os, random
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.join(os.path.dirname(HERE), '42', 'media', 'textures', 'HARMONIE_EVT_UI')

PAL = {
    '.': None, 'K': (24, 20, 26), 'W': (245, 245, 240), 'w': (200, 205, 210),
    'G': (52, 160, 74), 'g': (30, 112, 52), 'D': (18, 70, 34),
    'R': (214, 46, 52), 'r': (150, 24, 32), 'B': (70, 128, 236), 'b': (40, 80, 170),
    'Y': (255, 210, 72), 'y': (200, 150, 40), 'O': (240, 130, 40), 'o': (170, 80, 20),
    'S': (255, 212, 170), 's': (214, 160, 116), 'T': (120, 74, 36), 'P': (190, 90, 200),
    'E': (190, 196, 210), 'e': (130, 136, 150), 'C': (205, 120, 60), 'c': (140, 74, 34),
}


def from_map(rows):
    h, w = len(rows), max(len(r) for r in rows)
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = PAL.get(ch)
            if c:
                px[x, y] = c + (255,)
    return im


def save(im, name, scale):
    os.makedirs(UI, exist_ok=True)
    im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(os.path.join(UI, name + '.png'))


TREE = [
    ".......Y........",
    "......YYY.......",
    ".......G........",
    "......GGG.......",
    ".....GGRGG......",
    "....GGGGGGG.....",
    "......GgG.......",
    ".....GGBGGG.....",
    "....GGGGGRGG....",
    "...GGYGgGGGGG...",
    ".....GGGGGG.....",
    "....GGGGRGGGG...",
    "...GGgGGGGGBGG..",
    "..GGRGGGGYGGgGG.",
    ".......TT.......",
    "......TTTT......",
]
HELPERS = [
    "................",
    "...ss......ss...",
    "..SSSS....SSSS..",
    "..SKSK....SKSK..",
    "..SSSS....SSSS..",
    "...SS..ss..SS...",
    ".RRRRRSSSSGGGGG.",
    ".RRRRRSKSKGGGGG.",
    ".RRRRRSSSSGGGGG.",
    ".RRRRRRSSGGGGGG.",
    ".RRRRYYYYYYGGGG.",
    ".RRRYYYYYYYYGGG.",
    "....YYYYYYYY....",
    "....YYYYYYYY....",
    "....YYYYYYYY....",
    "................",
]
GUIDE = [
    "................",
    "..rRRRRRRRRRRR..",
    "..rWWWWWWWWWWR..",
    "..rWKKKKKKKKWR..",
    "..rWWWWWWWWWWR..",
    "..rWKKKKKKWWWR..",
    "..rWWWWWWWWWWR..",
    "..rWKKKKKKKKWR..",
    "..rWWWWWWWGWWR..",
    "..rWKKKKWGGGWR..",
    "..rWWWWWWGYGWR..",
    "..rWWWWWGGGGGR..",
    "..rWWWWWWWTWWR..",
    "..rRRRRRRRRRRR..",
    "...rrrrrrrrrrr..",
    "................",
]
ADMIN = [
    "................",
    "................",
    "................",
    ".Y.....Y.....Y..",
    ".YY...YYY...YY..",
    ".YYY..YYY..YYY..",
    ".YYYY.YYY.YYYY..",
    ".YYYYYYYYYYYYY..",
    ".YYYYYYYYYYYYY..",
    ".YRYYYYBYYYYRY..",
    ".YYYYYYYYYYYYY..",
    ".yyyyyyyyyyyyy..",
    ".yYyYyYyYyYyYy..",
    ".yyyyyyyyyyyyy..",
    "................",
    "................",
]
SKINS = [
    "................",
    ".....WWWWWW.....",
    "...WWWWWWWWWW...",
    "..WWRRWWWWBBWW..",
    ".WWWRRWWWWBBWWw.",
    ".WWWWWWWWWWWWWw.",
    ".WYYWWWWWWWWWWw.",
    ".WYYWWWW..WGGWw.",
    ".WWWWWW....GGWw.",
    ".WWWWWWW..WWWWw.",
    ".WWPPWWWWWWWWw..",
    "..WPPWWWWOOWWw..",
    "...WWWWWWOOWw...",
    "....wwwwwwww....",
    "................",
    "................",
]
TEMPLATE = [
    "................",
    ".......gg.......",
    "........g.......",
    "....OOOOOOOO....",
    "...OOOoOOoOOO...",
    "..OOOOoOOoOOOO..",
    "..OOKKoOOoKKOO..",
    "..OOKKoOOoKKOO..",
    "..OOOOoOOoOOOO..",
    "..OOOOoKKoOOOO..",
    "..OKOOoOOoOOKO..",
    "..OOKKKKKKKKOO..",
    "...OOoOOoOOOO...",
    "....OOOOOOOO....",
    "................",
    "................",
]
LOCK = [
    "................",
    ".....EEEEEE.....",
    "....EE....EE....",
    "....E......E....",
    "....E......E....",
    "....E......E....",
    "...YYYYYYYYYY...",
    "...YyyyyyyyyY...",
    "...YyyyKKyyyY...",
    "...YyyyKKyyyY...",
    "...YyyyyKyyyY...",
    "...YyyyyKyyyY...",
    "...YyyyyyyyyY...",
    "...YYYYYYYYYY...",
    "................",
    "................",
]
DICE = [
    "................",
    "..KKKKKKKKKKKK..",
    "..KWWWWWWWWWWK..",
    "..KWRRWWWWWWWK..",
    "..KWRRWWWWWWWK..",
    "..KWWWWWWWWWWK..",
    "..KWWWWRRWWWWK..",
    "..KWWWWRRWWWWK..",
    "..KWWWWWWWWWWK..",
    "..KWWWWWWWWRRK..",
    "..KWWWWWWWWRRK..",
    "..KWWWWWWWWWWK..",
    "..KwwwwwwwwwwK..",
    "..KKKKKKKKKKKK..",
    "................",
    "................",
]


def medal(n, face, edge):
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(4, 0), (7, 0), (8, 5), (5, 5)], fill=PAL['R'] + (255,))
    d.polygon([(9, 0), (12, 0), (11, 5), (8, 5)], fill=PAL['B'] + (255,))
    d.ellipse([2, 4, 13, 15], fill=edge + (255,))
    d.ellipse([3, 5, 12, 14], fill=face + (255,))
    digits = {1: ["..K", ".KK", "..K", "..K", ".KKK"], 2: [".KK.", "K..K", "..K.", ".K..", "KKKK"], 3: ["KKK.", "...K", ".KK.", "...K", "KKK."]}
    rows = digits[n]
    ox = 8 - (len(rows[0]) + 1) // 2
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == 'K':
                im.putpixel((ox + x, 7 + y), PAL['K'] + (255,))
    return im


def xmas_badge():
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, 15, 15], fill=PAL['y'] + (255,))
    d.ellipse([1, 1, 14, 14], fill=PAL['r'] + (255,))
    tree = from_map(TREE).resize((12, 12), Image.NEAREST)
    im.alpha_composite(tree, (2, 2))
    return im


def header():
    """256 x 20: night sky, falling snow, a sagging garland with bulbs, pine at both ends"""
    W, H = 256, 20
    im = Image.new('RGBA', (W, H))
    px = im.load()
    for y in range(H):
        t = y / (H - 1)
        c = (int(10 + 8 * t), int(26 + 18 * t), int(22 + 6 * t))
        for x in range(W):
            px[x, y] = c + (255,)
    rnd = random.Random(25)
    for _ in range(90):
        x, y = rnd.randrange(W), rnd.randrange(H)
        px[x, y] = PAL['W'] + (255,) if rnd.random() < 0.6 else PAL['w'] + (255,)
    # garland: three sagging loops
    bulbs = [PAL['R'], PAL['Y'], PAL['B'], PAL['G'], PAL['O']]
    k = 0
    for x in range(W):
        u = (x % 86) / 86
        y = int(4 + 9 * (4 * u * (1 - u)))
        px[x, y] = PAL['D'] + (255,)
        if x % 7 == 3:
            c = bulbs[k % len(bulbs)]
            k += 1
            for dx, dy in ((0, 1), (0, 2), (-1, 2), (1, 2), (0, 3)):
                if 0 <= x + dx < W and y + dy < H:
                    px[x + dx, y + dy] = c + (255,)
    # pine branches in the corners
    for side in (0, 1):
        for y in range(H):
            n = max(0, 14 - abs(y - 6) * 2)
            for i in range(n):
                x = i if side == 0 else W - 1 - i
                px[x, y] = (PAL['G'] if (i + y) % 3 else PAL['g']) + (255,)
        for (bx, by, c) in ((5, 4, PAL['R']), (9, 8, PAL['Y']), (3, 10, PAL['B'])):
            x = bx if side == 0 else W - 1 - bx
            px[x, by] = c + (255,)
    return im


FONT = {  # 5 x 7
    'C': ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    'M': ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    'P': ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    'L': ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    'E': ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    'T': ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    '!': ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
}


def complete():
    """128 x 64: a red ribbon banner with a gold edge, COMPLETE! and stars"""
    W, H = 128, 64
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # ribbon tails
    d.polygon([(2, 30), (16, 30), (16, 48), (9, 42), (2, 48)], fill=PAL['r'] + (255,))
    d.polygon([(125, 30), (111, 30), (111, 48), (118, 42), (125, 48)], fill=PAL['r'] + (255,))
    d.rectangle([10, 18, 117, 44], fill=PAL['y'] + (255,))
    d.rectangle([12, 20, 115, 42], fill=PAL['R'] + (255,))
    d.line([(12, 41), (115, 41)], fill=PAL['r'] + (255,))
    text = "COMPLETE!"
    sc = 2
    tw = len(text) * 11 - 1
    x0, y0 = (W - tw) // 2, 24
    for i, ch in enumerate(text):
        g = FONT[ch]
        for y, row in enumerate(g):
            for x, bit in enumerate(row):
                if bit == '1':
                    X, Y = x0 + i * 11 + x * sc, y0 + y * sc
                    d.rectangle([X + 1, Y + 1, X + sc, Y + sc], fill=PAL['r'] + (255,))  # shadow
                    d.rectangle([X, Y, X + sc - 1, Y + sc - 1], fill=PAL['W'] + (255,))
    def star(cx, cy, c):
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (0, -2), (0, 2), (2, 0), (-2, 0)):
            im.putpixel((cx + dx, cy + dy), c + (255,))
    for cx, cy in ((22, 8), (64, 6), (106, 8), (40, 54), (88, 54), (8, 14), (120, 14)):
        star(cx, cy, PAL['Y'])
    for cx, cy in ((30, 12), (98, 12), (64, 56)):
        im.putpixel((cx, cy), PAL['W'] + (255,))
    return im


def main():
    for name, rows in (('goals', TREE), ('helpers', HELPERS), ('guide', GUIDE), ('admin', ADMIN), ('skins', SKINS), ('template', TEMPLATE)):
        save(from_map(rows), 'tab_' + name, 4)
    save(xmas_badge(), 'tab_xmas', 4)
    save(medal(1, PAL['Y'], PAL['y']), 'rank_1', 2)
    save(medal(2, PAL['E'], PAL['e']), 'rank_2', 2)
    save(medal(3, PAL['C'], PAL['c']), 'rank_3', 2)
    save(from_map(LOCK), 'lock', 2)
    save(from_map(DICE), 'dice', 2)
    save(header(), 'header_xmas', 4)
    save(complete(), 'complete', 4)
    print('pixel art written to', UI)


if __name__ == '__main__':
    main()
