#!/usr/bin/env python3
"""HARMONIE - Mercenary Is Life: the Fitness window's own icons (drawn here,
red theme -- the same badge idea as How to Survive / The Way To Attack / Car
for Crash) and the mod's poster / icon. Writes 42/media/textures/MIL_UI/*.png,
42/poster.png and 42/icon.png (re-run after edits). 2026-12-10: the guns are
gone (owner) -- the emblem is a dumbbell, the tabs fitness + guide."""
import os, shutil, math
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(HERE, "..", "42", "media", "textures", "MIL_UI")
K = 4                     # supersampling
N = 64 * K
RED, DARK, LIGHT, WHITE = (220, 52, 48, 255), (46, 8, 10, 255), (255, 150, 140, 255), (250, 238, 236, 255)


def badge():
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((2 * K, 2 * K, N - 2 * K, N - 2 * K), radius=14 * K, fill=DARK, outline=RED, width=3 * K)
    return im, d


def S(*v): return [x * K for x in v]


def cube(d):
    top = S(32, 12, 50, 21, 32, 30, 14, 21)
    d.polygon(top, fill=LIGHT)
    d.polygon(S(14, 21, 32, 30, 32, 52, 14, 43), fill=RED)
    d.polygon(S(50, 21, 32, 30, 32, 52, 50, 43), fill=(150, 30, 30, 255))
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        pass
    d.line(S(32, 30, 32, 52), fill=WHITE, width=2 * K)


def bars(d):
    for i, h in enumerate((14, 24, 34)):
        x = 15 + i * 13
        d.rectangle(S(x, 50 - h, x + 9, 50), fill=(RED, LIGHT, WHITE)[i])
    d.line(S(12, 52, 52, 52), fill=WHITE, width=2 * K)


def wrench(d):
    d.line(S(20, 44, 40, 24), fill=WHITE, width=7 * K)
    d.ellipse(S(34, 12, 52, 30), fill=WHITE)
    d.ellipse(S(40, 14, 50, 24), fill=DARK)
    d.rectangle(S(44, 10, 54, 18), fill=DARK)
    d.ellipse(S(14, 38, 26, 50), fill=RED)


def bullet(d):
    for i, x in enumerate((18, 30, 42)):
        d.rectangle(S(x - 4, 28, x + 4, 50), fill=(RED if i != 1 else LIGHT))
        d.pieslice(S(x - 4, 16, x + 4, 36), 180, 360, fill=WHITE)
        d.rectangle(S(x - 5, 48, x + 5, 52), fill=(180, 150, 60, 255))


def book(d):
    d.polygon(S(12, 18, 31, 22, 31, 50, 12, 46), fill=WHITE)
    d.polygon(S(52, 18, 33, 22, 33, 50, 52, 46), fill=LIGHT)
    for y in (28, 34, 40):
        d.line(S(16, y, 28, y + 2), fill=RED, width=2 * K)
        d.line(S(36, y + 2, 48, y), fill=RED, width=2 * K)


def dumbbell(d):
    d.rectangle(S(20, 29, 44, 35), fill=WHITE)
    for x in (12, 44):
        d.rounded_rectangle(S(x, 18, x + 8, 46), radius=2 * K, fill=RED)
    for x in (6, 52):
        d.rounded_rectangle(S(x, 23, x + 6, 41), radius=2 * K, fill=LIGHT)


def runner(d):
    # a figure in a squat, arms forward
    d.ellipse(S(26, 8, 38, 20), fill=WHITE)
    d.line(S(32, 20, 30, 36), fill=WHITE, width=6 * K)          # body
    d.line(S(31, 25, 48, 27), fill=LIGHT, width=4 * K)          # arms forward
    d.line(S(30, 36, 42, 42), fill=WHITE, width=5 * K)          # thigh
    d.line(S(42, 42, 38, 54), fill=WHITE, width=5 * K)          # shin
    d.line(S(30, 36, 20, 44), fill=RED, width=5 * K)
    d.line(S(20, 44, 22, 55), fill=RED, width=5 * K)
    d.line(S(10, 56, 54, 56), fill=RED, width=2 * K)


def library(d):
    # three exercise cards
    for i, y in enumerate((14, 28, 42)):
        d.rounded_rectangle(S(12, y, 52, y + 10), radius=2 * K, fill=(WHITE, LIGHT, RED)[i])
        d.ellipse(S(15, y + 2, 21, y + 8), fill=DARK)


def posture(d):
    # a stick figure with green handles
    G = (70, 230, 110, 255)
    d.ellipse(S(28, 8, 36, 16), fill=WHITE)
    d.line(S(32, 16, 32, 36), fill=WHITE, width=3 * K)
    d.line(S(32, 22, 16, 30), fill=WHITE, width=3 * K)
    d.line(S(32, 22, 48, 30), fill=WHITE, width=3 * K)
    d.line(S(32, 36, 22, 54), fill=WHITE, width=3 * K)
    d.line(S(32, 36, 42, 54), fill=WHITE, width=3 * K)
    for cx, cy in ((16, 30), (48, 30), (32, 36), (22, 54), (42, 54)):
        d.ellipse(S(cx - 4, cy - 4, cx + 4, cy + 4), fill=G)


def muscles(d):
    # a torso with coloured muscle blocks
    d.rounded_rectangle(S(18, 10, 46, 54), radius=6 * K, outline=WHITE, width=2 * K)
    d.rectangle(S(22, 16, 31, 24), fill=RED)
    d.rectangle(S(33, 16, 42, 24), fill=(70, 230, 110, 255))
    d.rectangle(S(24, 28, 31, 34), fill=LIGHT)
    d.rectangle(S(33, 28, 40, 34), fill=(250, 200, 80, 255))
    d.rectangle(S(24, 37, 31, 43), fill=(70, 230, 110, 255))
    d.rectangle(S(33, 37, 40, 43), fill=RED)


def close(d):
    d.line(S(20, 20, 44, 44), fill=WHITE, width=6 * K)
    d.line(S(44, 20, 20, 44), fill=WHITE, width=6 * K)


def crosshair(d):
    d.ellipse(S(14, 14, 50, 50), outline=WHITE, width=4 * K)
    d.ellipse(S(26, 26, 38, 38), fill=RED)
    for a, b, c, e in ((32, 6, 32, 20), (32, 44, 32, 58), (6, 32, 20, 32), (44, 32, 58, 32)):
        d.line(S(a, b, c, e), fill=WHITE, width=3 * K)


def plus(d):
    d.line(S(18, 32, 46, 32), fill=WHITE, width=6 * K)
    d.line(S(32, 18, 32, 46), fill=WHITE, width=6 * K)


def minus(d):
    d.line(S(18, 32, 46, 32), fill=WHITE, width=6 * K)


def pin(on):
    def f(d):
        col = WHITE if on else (150, 110, 108, 255)
        d.ellipse(S(22, 12, 42, 30), fill=RED if on else (110, 30, 30, 255))
        d.polygon(S(26, 26, 38, 26, 35, 38, 29, 38), fill=col)
        d.line(S(32, 38, 32 if on else 22, 54), fill=col, width=3 * K)
    return f


ICONS = {"tab_fitness": runner, "tab_library": library, "tab_posture": posture, "tab_muscles": muscles, "tab_guide": book, "icon_close": close, "emblem": dumbbell,
         "icon_plus": plus, "icon_minus": minus, "pin_on": pin(True), "pin_off": pin(False)}

def poster(size, path):
    im, d = badge()
    dumbbell(d)
    im = im.resize((size, size), Image.LANCZOS)
    im.save(path, optimize=True)
    print(path)


if __name__ == "__main__":
    os.makedirs(MOD, exist_ok=True)
    for name, fn in ICONS.items():
        im, d = badge()
        fn(d)
        im = im.resize((64, 64), Image.LANCZOS)
        im.save(os.path.join(MOD, name + ".png"), optimize=True)
        print(name)
    poster(512, os.path.join(HERE, "..", "42", "poster.png"))
    poster(64, os.path.join(HERE, "..", "42", "icon.png"))
