#!/usr/bin/env python3
"""HARMONIE - Car for Crash 2.1: the crafting minigames' textures.

Everything is drawn here with Pillow (no third-party art). The game's UI can
scale and tint a texture but not rotate it, so turning things (bolt heads,
screw slots) are pre-rendered frames: bolt_00..bolt_11 = a hex head turned
0..55 degrees (a hex repeats every 60), screw_0..screw_5 = a slotted head
turned 0..150 degrees (a slot repeats every 180).

White shapes (disc, ring, glow, sym_*) are tinted in game.
Writes PNGs to ../42/media/ui/HCFC/.
Run with the system python (needs Pillow): /usr/bin/python3 gen_cfc_minigame_art.py
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "42", "media", "ui", "HCFC")
os.makedirs(OUT, exist_ok=True)
SS = 4  # supersampling
rnd = random.Random(42)


def save(img, name, size=None):
    if size:
        img = img.resize(size, Image.LANCZOS)
    img.save(os.path.join(OUT, name + ".png"))


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def down(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


# ------------------------------------------------------------ white shapes
def disc():
    im = canvas(64, 64); d = ImageDraw.Draw(im)
    d.ellipse([2 * SS, 2 * SS, 62 * SS, 62 * SS], fill=(255, 255, 255, 255))
    save(down(im, 64, 64), "disc")


def ring():
    im = canvas(64, 64); d = ImageDraw.Draw(im)
    d.ellipse([2 * SS, 2 * SS, 62 * SS, 62 * SS], outline=(255, 255, 255, 255), width=5 * SS)
    save(down(im, 64, 64), "ring")


def glow():
    n = 128
    im = Image.new("RGBA", (n, n))
    px = im.load()
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2)
            a = max(0.0, 1 - r) ** 1.8
            px[x, y] = (255, 255, 255, int(255 * a))
    save(im, "glow")


def symbols():
    shapes = {
        "circle": lambda d, s: d.ellipse([4 * s, 4 * s, 28 * s, 28 * s], fill="white"),
        "square": lambda d, s: d.rectangle([5 * s, 5 * s, 27 * s, 27 * s], fill="white"),
        "triangle": lambda d, s: d.polygon([(16 * s, 3 * s), (29 * s, 28 * s), (3 * s, 28 * s)], fill="white"),
        "diamond": lambda d, s: d.polygon([(16 * s, 2 * s), (30 * s, 16 * s), (16 * s, 30 * s), (2 * s, 16 * s)], fill="white"),
        "star": lambda d, s: d.polygon([(16 * s + math.cos(math.radians(-90 + i * 36)) * (14 if i % 2 == 0 else 6) * s,
                                         16 * s + math.sin(math.radians(-90 + i * 36)) * (14 if i % 2 == 0 else 6) * s) for i in range(10)], fill="white"),
        "hex": lambda d, s: d.polygon([(16 * s + math.cos(math.radians(i * 60)) * 13 * s, 16 * s + math.sin(math.radians(i * 60)) * 13 * s) for i in range(6)], fill="white"),
    }
    for name, fn in shapes.items():
        im = canvas(32, 32); fn(ImageDraw.Draw(im), SS)
        save(down(im, 32, 32), "sym_" + name)


def cursor():
    im = canvas(32, 32); d = ImageDraw.Draw(im)
    pts = [(3, 2), (3, 25), (9, 19), (13, 29), (17, 27), (13, 18), (21, 18)]
    pts = [(x * SS, y * SS) for x, y in pts]
    d.polygon(pts, fill=(255, 255, 255, 255), outline=(16, 20, 25, 255))
    d.line(pts + [pts[0]], fill=(16, 20, 25, 255), width=2 * SS)
    save(down(im, 32, 32), "cursor")


# ------------------------------------------------------------ metal
def steel_noise(w, h, base=(83, 101, 117), streak=True, seed=1):
    r = random.Random(seed)
    im = Image.new("RGB", (w, h), base)
    px = im.load()
    rows = [r.uniform(-9, 9) for _ in range(h)]
    for y in range(h):
        for x in range(w):
            n = rows[y] * (1 if streak else 0) + r.uniform(-6, 6)
            px[x, y] = tuple(max(0, min(255, int(c + n))) for c in base)
    return im.filter(ImageFilter.GaussianBlur(0.6))


def plate():
    im = steel_noise(256, 128, (96, 112, 126), seed=3).convert("RGBA")
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 255, 127], outline=(60, 72, 84, 255), width=2)
    save(im, "plate")
    im2 = steel_noise(256, 128, (58, 70, 82), seed=4).convert("RGBA")
    save(im2, "plate_dark")


def rust():
    n = 48
    im = Image.new("RGBA", (n, n))
    px = im.load()
    r = random.Random(9)
    blobs = [(r.uniform(10, 38), r.uniform(10, 38), r.uniform(8, 18)) for _ in range(6)]
    for y in range(n):
        for x in range(n):
            v = 0
            for bx, by, br in blobs:
                v = max(v, 1 - math.hypot(x - bx, y - by) / br)
            v = max(0, min(1, v * 1.6 + r.uniform(-0.15, 0.15)))
            c = (int(140 + r.uniform(-25, 25)), int(70 + r.uniform(-20, 15)), int(28 + r.uniform(-10, 10)))
            px[x, y] = c + (int(255 * v),)
    save(im, "rust")


def bead():
    im = canvas(16, 16); d = ImageDraw.Draw(im)
    d.ellipse([1 * SS, 2 * SS, 15 * SS, 14 * SS], fill=(176, 186, 196, 255), outline=(110, 118, 128, 255), width=SS)
    d.arc([3 * SS, 4 * SS, 13 * SS, 12 * SS], 200, 340, fill=(235, 240, 245, 255), width=SS)
    save(down(im, 16, 16), "bead")


def dent():
    n = 64
    im = Image.new("RGBA", (n, n))
    px = im.load()
    for y in range(n):
        for x in range(n):
            dx, dy = (x - n / 2) / (n / 2), (y - n / 2) / (n / 2)
            r = math.hypot(dx, dy)
            if r >= 1:
                px[x, y] = (0, 0, 0, 0); continue
            shade = (dx * 0.7 + dy * 0.7)  # light from top-left: inside of a dent darker top-left
            a = (1 - r) ** 0.8
            if shade < 0:
                px[x, y] = (10, 14, 18, int(200 * a * min(1, -shade + 0.2)))
            else:
                px[x, y] = (230, 238, 245, int(150 * a * min(1, shade)))
    save(im, "dent")


def bolt_frames():
    for i in range(12):
        ang = i * 5
        im = canvas(64, 64); d = ImageDraw.Draw(im)
        c = 32 * SS
        d.ellipse([4 * SS, 4 * SS, 60 * SS, 60 * SS], fill=(54, 64, 74, 255))  # washer
        d.ellipse([7 * SS, 7 * SS, 57 * SS, 57 * SS], fill=(120, 132, 144, 255))
        pts = [(c + math.cos(math.radians(ang + k * 60)) * 22 * SS, c + math.sin(math.radians(ang + k * 60)) * 22 * SS) for k in range(6)]
        d.polygon(pts, fill=(150, 162, 174, 255), outline=(70, 80, 90, 255))
        for k in range(6):  # facet shading
            a1, a2 = pts[k], pts[(k + 1) % 6]
            mid = math.radians(ang + k * 60 + 30)
            light = 0.5 + 0.5 * math.cos(mid - math.radians(225))
            col = tuple(int(110 + 90 * light) for _ in range(3)) + (255,)
            inner = [(c + (p[0] - c) * 0.72, c + (p[1] - c) * 0.72) for p in (a1, a2)]
            d.polygon([a1, a2, inner[1], inner[0]], fill=col)
        d.ellipse([c - 6 * SS, c - 6 * SS, c + 6 * SS, c + 6 * SS], fill=(98, 108, 118, 255))
        save(down(im, 64, 64), "bolt_%02d" % i)


def screw_frames():
    for i in range(6):
        ang = math.radians(i * 30)
        im = canvas(48, 48); d = ImageDraw.Draw(im)
        c = 24 * SS
        d.ellipse([3 * SS, 3 * SS, 45 * SS, 45 * SS], fill=(186, 160, 92, 255), outline=(110, 92, 50, 255), width=2 * SS)
        d.ellipse([9 * SS, 7 * SS, 30 * SS, 22 * SS], fill=(222, 200, 140, 120))
        dx, dy = math.cos(ang) * 17 * SS, math.sin(ang) * 17 * SS
        nx, ny = -math.sin(ang) * 2.6 * SS, math.cos(ang) * 2.6 * SS
        d.polygon([(c - dx + nx, c - dy + ny), (c + dx + nx, c + dy + ny), (c + dx - nx, c + dy - ny), (c - dx - nx, c - dy - ny)], fill=(48, 38, 20, 255))
        save(down(im, 48, 48), "screw_%d" % i)


# ------------------------------------------------------------ engine parts
def part(name, w, h, body, holes, extra=None):
    for flip in (0, 1):
        im = canvas(w, h); d = ImageDraw.Draw(im)
        body(d, w, h)
        for hx, hy in holes:
            d.ellipse([(hx - 4) * SS, (hy - 4) * SS, (hx + 4) * SS, (hy + 4) * SS], fill=(26, 34, 43, 255), outline=(150, 160, 170, 255), width=SS)
        if extra:
            extra(d, w, h)
        img = down(im, w, h)
        if flip:
            img = img.rotate(180)
        save(img, "part_%s_%d" % (name, flip))


def engine_parts():
    def block(d, w, h):
        d.rounded_rectangle([2 * SS, 10 * SS, (w - 2) * SS, (h - 2) * SS], 8 * SS, fill=(70, 82, 94, 255), outline=(30, 38, 46, 255), width=2 * SS)
        for k in range(4):
            x = 22 + k * 30
            d.ellipse([(x - 11) * SS, 18 * SS, (x + 11) * SS, 40 * SS], fill=(40, 48, 56, 255), outline=(130, 140, 150, 255), width=SS)
        d.rectangle([2 * SS, 4 * SS, (w - 2) * SS, 12 * SS], fill=(90, 104, 118, 255))
    part("block", 140, 70, block, [(8, 8), (132, 8)])

    def gasket(d, w, h):
        d.rounded_rectangle([2 * SS, 2 * SS, (w - 2) * SS, (h - 2) * SS], 6 * SS, fill=(150, 112, 60, 255), outline=(90, 62, 30, 255), width=2 * SS)
        for k in range(4):
            x = 22 + k * 30
            d.ellipse([(x - 10) * SS, 5 * SS, (x + 10) * SS, (h - 5) * SS], fill=(0, 0, 0, 0), outline=(90, 62, 30, 255), width=SS)
        d.polygon([(w - 14) * SS, 3 * SS, (w - 4) * SS, 3 * SS, (w - 4) * SS, 13 * SS], fill=(230, 181, 103, 255))  # notch = orientation
    part("gasket", 140, 24, gasket, [])

    def head(d, w, h):
        d.rounded_rectangle([2 * SS, 2 * SS, (w - 2) * SS, (h - 2) * SS], 6 * SS, fill=(104, 118, 132, 255), outline=(40, 48, 56, 255), width=2 * SS)
        for k in range(6):
            d.rectangle([(14 + k * 20) * SS, 10 * SS, (22 + k * 20) * SS, (h - 10) * SS], fill=(80, 92, 104, 255))
        d.polygon([4 * SS, 4 * SS, 16 * SS, 4 * SS, 4 * SS, 16 * SS], fill=(229, 181, 103, 255))
    part("head", 140, 44, head, [(10, 22), (130, 22)])

    def manifold(d, w, h):
        d.rectangle([4 * SS, 6 * SS, (w - 4) * SS, 20 * SS], fill=(92, 80, 70, 255), outline=(40, 34, 28, 255), width=2 * SS)
        for k in range(4):
            x = 22 + k * 30
            d.rectangle([(x - 7) * SS, 18 * SS, (x + 7) * SS, (h - 2) * SS], fill=(92, 80, 70, 255), outline=(40, 34, 28, 255), width=SS)
        d.polygon([(w - 16) * SS, 6 * SS, (w - 4) * SS, 6 * SS, (w - 4) * SS, 18 * SS], fill=(229, 181, 103, 255))
    part("manifold", 140, 36, manifold, [])

    def scoop(d, w, h):
        d.polygon([6 * SS, (h - 4) * SS, (w - 6) * SS, (h - 4) * SS, (w - 26) * SS, 6 * SS, 34 * SS, 6 * SS], fill=(54, 66, 78, 255), outline=(20, 26, 32, 255))
        d.rectangle([40 * SS, 10 * SS, (w - 40) * SS, 20 * SS], fill=(16, 20, 25, 255))
        d.polygon([34 * SS, 6 * SS, 46 * SS, 6 * SS, 34 * SS, 18 * SS], fill=(229, 181, 103, 255))
    part("scoop", 140, 40, scoop, [])

    def bracket(d, w, h):
        d.rectangle([4 * SS, 4 * SS, (w - 4) * SS, 14 * SS], fill=(120, 128, 136, 255), outline=(50, 56, 62, 255), width=SS)
        d.rectangle([4 * SS, 4 * SS, 18 * SS, (h - 4) * SS], fill=(120, 128, 136, 255), outline=(50, 56, 62, 255), width=SS)
        d.polygon([(w - 14) * SS, 4 * SS, (w - 4) * SS, 4 * SS, (w - 4) * SS, 14 * SS], fill=(229, 181, 103, 255))
    part("bracket", 100, 30, bracket, [(30, 9), (80, 9)])


# ------------------------------------------------------------ dial face
def dial():
    n = 160
    im = canvas(n, n); d = ImageDraw.Draw(im)
    c = n / 2 * SS
    d.ellipse([3 * SS, 3 * SS, (n - 3) * SS, (n - 3) * SS], fill=(26, 34, 43, 255), outline=(83, 101, 117, 255), width=4 * SS)
    for k in range(28):
        a = math.radians(135 + k * 10)
        big = k % 3 == 0
        r1 = (n / 2 - 10) * SS
        r2 = (n / 2 - (22 if big else 16)) * SS
        d.line([(c + math.cos(a) * r1, c + math.sin(a) * r1), (c + math.cos(a) * r2, c + math.sin(a) * r2)],
               fill=(229, 237, 244, 255) if big else (145, 160, 173, 255), width=(3 if big else 2) * SS)
    d.ellipse([c - 8 * SS, c - 8 * SS, c + 8 * SS, c + 8 * SS], fill=(83, 101, 117, 255))
    save(down(im, n, n), "dial")


if __name__ == "__main__":
    disc(); ring(); glow(); symbols(); cursor()
    plate(); rust(); bead(); dent(); bolt_frames(); screw_frames()
    engine_parts(); dial()
    print("wrote", len(os.listdir(OUT)), "files to", os.path.normpath(OUT))
