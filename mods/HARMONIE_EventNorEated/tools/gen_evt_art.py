#!/usr/bin/env python3.12
"""HARMONIE - Event Nor Eated: our own pictures (drawn by code, Pillow).

python3.12 mods/HARMONIE_EventNorEated/tools/gen_evt_art.py
  -> 42/media/textures/HARMONIE_EVT_UI/tab_{goals,helpers,guide,admin,xmas,template}.png (64 px)
  -> 42/poster.png (512), 42/icon.png (128), Workshop preview.png (512) when the folder exists
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(os.path.dirname(HERE), '42')
UI = os.path.join(MOD, 'media', 'textures', 'HARMONIE_EVT_UI')
GREEN, DGREEN, RED, GOLD, SNOW, BROWN = (46, 140, 70), (22, 82, 44), (205, 40, 45), (255, 210, 80), (245, 245, 240), (110, 70, 35)


def tree(d, cx, top, h, w, star=True, balls=True, lights=True):
    # three stacked triangles + trunk
    for i in range(3):
        t = top + i * h * 0.24
        b = top + h * (0.42 + i * 0.24)
        ww = w * (0.55 + i * 0.22)
        d.polygon([(cx, t), (cx - ww / 2, b), (cx + ww / 2, b)], fill=GREEN if i % 2 == 0 else (38, 124, 62), outline=DGREEN)
    d.rectangle([cx - w * 0.07, top + h * 0.9, cx + w * 0.07, top + h], fill=BROWN)
    rnd = random.Random(7)
    if lights:
        for i in range(3):
            y0 = top + h * (0.34 + i * 0.22)
            for k in range(7):
                x = cx - w * (0.18 + i * 0.1) + k * w * (0.36 + i * 0.2) / 6
                r = max(1, w * 0.018)
                d.ellipse([x - r, y0 + math.sin(k) * 2 - r, x + r, y0 + math.sin(k) * 2 + r], fill=GOLD)
    if balls:
        for i in range(9):
            x = cx + (rnd.random() - 0.5) * w * 0.55
            y = top + h * (0.3 + rnd.random() * 0.55)
            r = max(1.5, w * 0.03)
            d.ellipse([x - r, y - r, x + r, y + r], fill=RED if i % 2 else (60, 120, 230))
    if star:
        r1, r2 = w * 0.11, w * 0.045
        pts = []
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 5
            r = r1 if k % 2 == 0 else r2
            pts.append((cx + math.cos(a) * r, top + math.sin(a) * r))
        d.polygon(pts, fill=GOLD, outline=(180, 130, 30))


def badge(name, draw):
    s = 8
    im = Image.new('RGBA', (64 * s, 64 * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    draw(d, s)
    im = im.resize((64, 64), Image.LANCZOS)
    os.makedirs(UI, exist_ok=True)
    im.save(os.path.join(UI, 'tab_%s.png' % name))


def t_goals(d, s): tree(d, 32 * s, 6 * s, 54 * s, 46 * s)
def t_xmas(d, s):
    d.ellipse([2 * s, 2 * s, 62 * s, 62 * s], fill=(120, 20, 25), outline=GOLD, width=3 * s)
    tree(d, 32 * s, 12 * s, 42 * s, 34 * s)
def t_helpers(d, s):
    for i, (x, c) in enumerate(((20, RED), (44, GREEN), (32, GOLD))):
        y = 24 if i < 2 else 30
        d.ellipse([(x - 8) * s, (y - 14) * s, (x + 8) * s, (y + 2) * s], fill=SNOW, outline=(60, 60, 60), width=s)
        d.rounded_rectangle([(x - 12) * s, (y + 4) * s, (x + 12) * s, (y + 30) * s], radius=8 * s, fill=c, outline=(60, 60, 60), width=s)
def t_guide(d, s):
    d.rounded_rectangle([8 * s, 8 * s, 56 * s, 56 * s], radius=4 * s, fill=RED, outline=(90, 15, 18), width=2 * s)
    d.rectangle([14 * s, 12 * s, 52 * s, 52 * s], fill=SNOW)
    for k in range(5):
        d.rectangle([18 * s, (18 + k * 7) * s, 48 * s, (20 + k * 7) * s], fill=(120, 120, 120))
    tree(d, 44 * s, 34 * s, 16 * s, 12 * s, balls=False, lights=False)
def t_admin(d, s):
    d.polygon([(10 * s, 46 * s), (14 * s, 18 * s), (24 * s, 32 * s), (32 * s, 12 * s), (40 * s, 32 * s), (50 * s, 18 * s), (54 * s, 46 * s)], fill=GOLD, outline=(160, 110, 20))
    d.rectangle([10 * s, 46 * s, 54 * s, 54 * s], fill=(200, 150, 40), outline=(160, 110, 20))
    for x in (20, 32, 44):
        d.ellipse([(x - 3) * s, 48 * s, (x + 3) * s, 54 * s], fill=RED)
def t_template(d, s):
    d.ellipse([10 * s, 14 * s, 54 * s, 56 * s], fill=(230, 120, 30), outline=(150, 70, 10), width=2 * s)
    d.rectangle([29 * s, 6 * s, 35 * s, 16 * s], fill=(80, 120, 40))


def poster(size, path, title=True):
    s = size / 512
    im = Image.new('RGB', (size, size), (14, 40, 26))
    d = ImageDraw.Draw(im)
    for y in range(size):  # night sky to pine
        t = y / size
        d.line([(0, y), (size, y)], fill=(int(10 + 10 * t), int(22 + 30 * t), int(40 - 10 * t)))
    rnd = random.Random(3)
    for _ in range(int(160 * s * s) + 40):
        x, y, r = rnd.random() * size, rnd.random() * size, 1 + rnd.random() * 2.5 * s
        d.ellipse([x - r, y - r, x + r, y + r], fill=SNOW)
    d.rectangle([0, size * 0.86, size, size], fill=(235, 240, 245))
    tree(d, size / 2, size * (0.22 if title else 0.12), size * (0.64 if title else 0.74), size * 0.56)
    for i, (x, c) in enumerate(((0.26, RED), (0.70, (60, 120, 230)), (0.78, GREEN))):
        bx, by, bw = size * x, size * 0.8, size * 0.09
        d.rectangle([bx - bw / 2, by, bx + bw / 2, by + bw], fill=c, outline=(40, 40, 40))
        d.rectangle([bx - bw * 0.08, by, bx + bw * 0.08, by + bw], fill=GOLD)
    if title:
        try:
            f1 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', int(40 * s))
            f2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', int(22 * s))
        except OSError:
            f1 = f2 = ImageFont.load_default()
        for txt, f, y, c in (("HARMONIE", f2, 0.02, GOLD), ("EVENT NOR EATED", f1, 0.065, SNOW)):
            w = d.textlength(txt, font=f)
            d.text(((size - w) / 2 + 2 * s, size * y + 2 * s), txt, font=f, fill=(0, 0, 0))
            d.text(((size - w) / 2, size * y), txt, font=f, fill=c)
    im.save(path)


SRC = os.path.join(HERE, 'art_src', 'xmas_event.webp')   # the owner's event picture (2026-12-18)


def event_art(ws):
    """Poster / icon / Workshop preview = a square of the owner's picture around
    the tree; the window banner = its title strip."""
    if not os.path.exists(SRC):
        return False
    im = Image.open(SRC).convert('RGB')
    W, H = im.size
    # poster: the whole picture (title kept) on a blurred copy of itself
    from PIL import ImageFilter
    bg = im.crop(((W - H) // 2, 0, (W - H) // 2 + H, H)).resize((512, 512), Image.LANCZOS).filter(ImageFilter.GaussianBlur(14))
    bg = Image.blend(bg, Image.new('RGB', bg.size, (0, 0, 0)), 0.35)
    full = im.resize((512, int(512 * H / W)), Image.LANCZOS)
    bg.paste(full, (0, (512 - full.size[1]) // 2))
    bg.save(os.path.join(MOD, 'poster.png'))
    if os.path.isdir(ws):
        bg.save(os.path.join(ws, 'preview.png'))
    # icon: the tree
    cx, cy, r = int(W * 0.465), int(H * 0.62), int(H * 0.30)
    im.crop((cx - r, cy - r, cx + r, cy + r)).resize((128, 128), Image.LANCZOS).save(os.path.join(MOD, 'icon.png'))
    strip = im.crop((0, int(H * 0.04), W, int(H * 0.36)))
    strip.resize((1024, int(1024 * strip.size[1] / W)), Image.LANCZOS).save(os.path.join(UI, 'banner_xmas.png'))
    return True


def main():
    for name, fn in (('goals', t_goals), ('xmas', t_xmas), ('helpers', t_helpers), ('guide', t_guide), ('admin', t_admin), ('template', t_template)):
        badge(name, fn)
    ws = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), 'Workshop', 'HARMONIE - Event Nor Eated')
    if not event_art(ws):   # no event picture: our drawn poster
        poster(512, os.path.join(MOD, 'poster.png'))
        poster(128, os.path.join(MOD, 'icon.png'), title=False)
        if os.path.isdir(ws):
            poster(512, os.path.join(ws, 'preview.png'))
    print('art written')


if __name__ == '__main__':
    main()
