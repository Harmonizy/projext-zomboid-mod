# HARMONIE - ROCK N ROLE: the small pixel symbols of the windows.
#   python3 tools/icons_rnr.py          (needs Pillow and numpy)
# writes 42/media/textures/HARMONIE_RNR/ic_<name>.png (64 x 64) and its twin
# ic_<name>_s.png (32 x 32). They stand where a word stood before; the words
# come when the mouse is over them. Drawn by our own painter (pixel_rnr.py)
# with the same things as the ability pictures (things_rnr.py).
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pixel_rnr import N, Pic, INK  # noqa: E402
from things_rnr import *  # noqa: E402,F401,F403
from things_rnr import FL, thing  # noqa: E402
import math  # noqa: E402

OUT = os.path.join(HERE, '..', '42', 'media', 'textures', 'HARMONIE_RNR')


# ------------------------------------------------------------------ things only the windows need
@thing
def sheep(p):
    for x, y, r in ((-13, -8, 8), (13, -8, 8), (-15, 4, 8), (15, 4, 8), (-7, -16, 8), (7, -16, 8), (0, -17, 8), (-10, 13, 8), (10, 13, 8)):
        p.ell(x, y, r, r, 'cloth', v='round', add=.1)
    p.poly([(-14, -4), (-23, -1), (-15, 4)], 'dark', b=2)
    p.poly([(14, -4), (23, -1), (15, 4)], 'dark', b=2)
    p.ell(0, 3, 10, 14, 'dark', v='round', add=.18)
    p.rect(-6, -2, 3.4, 4, 'cloth', add=.4, **FL)
    p.rect(3, -2, 3.4, 4, 'cloth', add=.4, **FL)


@thing
def raccoon(p):
    p.poly([(-15, -6), (-17, -21), (-5, -14)], 'iron', b=2)
    p.poly([(15, -6), (17, -21), (5, -14)], 'iron', b=2)
    p.poly([(-19, 2), (-13, -13), (0, -16), (13, -13), (19, 2), (9, 13), (0, 19), (-9, 13)], 'stone', v='round')
    p.poly([(-17, 0), (-3, -4), (-4, 6), (-13, 8)], 'dark', v='flat', shadow=False)
    p.poly([(17, 0), (3, -4), (4, 6), (13, 8)], 'dark', v='flat', shadow=False)
    p.rect(-10, 0, 3, 3, 'cloth', add=.4, **FL)
    p.rect(7, 0, 3, 3, 'cloth', add=.4, **FL)
    p.ell(0, 15, 3.4, 2.6, 'dark', v='round')


@thing
def mouse(p, mat='stone'):
    p.ell(-13, -11, 9, 9, mat, v='round')
    p.ell(13, -11, 9, 9, mat, v='round')
    p.ell(-13, -11, 5, 5, 'pink', **FL)
    p.ell(13, -11, 5, 5, 'pink', **FL)
    p.poly([(-13, -4), (0, -13), (13, -4), (10, 10), (0, 21), (-10, 10)], mat, v='round')
    p.rect(-7, 0, 3.4, 4, 'dark', **FL)
    p.rect(4, 0, 3.4, 4, 'dark', **FL)
    p.ell(0, 18, 2.6, 2.2, 'pink', **FL)


@thing
def turkey(p):
    for i in range(7):
        a = math.radians(-170 + i * 26.6)
        p.line([(4 * math.cos(a), 4 + 4 * math.sin(a)), (19 * math.cos(a), 2 + 21 * math.sin(a))], 8, ('leather', 'copper')[i % 2])
    p.ell(0, 8, 11, 13, 'bark', v='round')
    p.line([(0, 2), (0, -9)], 6, 'red')
    p.ell(0, -11, 5, 5, 'red', v='round')
    p.poly([(-2, -9), (0, -4), (3, -9)], 'gold', b=1)


@thing
def squirrel(p):
    p.poly([(4, 20), (18, 16), (23, 0), (19, -15), (8, -21), (3, -14), (11, -9), (12, 2), (4, 10)], 'copper', v='round')
    p.ell(-3, 11, 10, 12, 'bark', v='round')
    p.ell(-10, -6, 9, 8, 'bark', v='round')
    p.poly([(-11, -12), (-9, -21), (-4, -12)], 'bark', b=1)
    p.rect(-14, -8, 3.4, 4, 'dark', **FL)
    p.ell(-5, 13, 5, 8, 'pale', **FL)
    p.ell(-14, 7, 4, 4, 'gold', v='round')


@thing
def bird(p):
    p.poly([(8, 2), (24, -6), (22, 6), (10, 12)], 'water', b=2)
    p.ell(0, 4, 14, 11, 'water', v='round')
    p.ell(-10, -9, 9, 8, 'water', v='round', add=.08)
    p.poly([(-17, -11), (-26, -7), (-17, -5)], 'gold', b=1)
    p.rect(-14, -12, 3.4, 4, 'dark', **FL)
    p.poly([(-4, 0), (13, 0), (4, 11)], 'ice', b=1)
    p.line([(-3, 14), (-4, 22)], 2.4, 'gold')
    p.line([(4, 14), (5, 22)], 2.4, 'gold')


@thing
def lid(p):
    p.ell(0, 0, 20, 20, 'gold', v='round')
    p.ell(0, 0, 14, 14, 'gold', add=-.15, **FL)
    p.ell(0, 0, 11, 11, 'gold', v='round', add=.05)


@thing
def feather(p, mat='cloth'):
    p.poly([(-14, 20), (-13, 4), (-4, -10), (13, -23), (14, -6), (6, 8), (-7, 14)], mat, b=5)
    p.line([(-19, 24), (-6, 6), (9, -14)], 1.8, mat, add=-.4, **FL)


@thing
def egg(p):
    p.poly([(0, -20), (9, -13), (14, 1), (11, 13), (0, 19), (-11, 13), (-14, 1), (-9, -13)], 'fat', v='round')


@thing
def wool(p):
    for x, y, r in ((-10, 3, 10), (10, 3, 10), (0, -7, 11), (0, 9, 11), (-6, -4, 8), (7, -4, 8)):
        p.ell(x, y, r, r, 'cloth', v='round', add=.12)


@thing
def dna(p):
    a, b = [], []
    for i in range(17):
        y = -22 + i * 2.75
        a.append((12 * math.sin(i * .42), y))
        b.append((-12 * math.sin(i * .42), y))
    for i in (2, 4, 9, 11, 13):
        p.line([a[i], b[i]], 2, 'cloth', line=False)
    p.line(a, 4, 'P')
    p.line(b, 4, 'water')


@thing
def male(p):
    p.ring(-5, 5, 11, 4.6, 'water')
    p.line([(4, -4), (17, -17)], 4.6, 'water')
    p.line([(7, -18), (18, -18), (18, -7)], 4.6, 'water')


@thing
def female(p):
    p.ring(0, -7, 11, 4.6, 'pink')
    p.line([(0, 5), (0, 22)], 4.6, 'pink')
    p.line([(-8, 14), (8, 14)], 4.6, 'pink')


@thing
def baby(p):
    p.ell(0, -8, 9, 8, 'skin', v='round')
    p.poly([(-13, 2), (13, 2), (17, 14), (9, 21), (-9, 21), (-17, 14)], 'cloth', v='round')
    p.rect(-5, -9, 2.6, 3, 'dark', **FL)
    p.rect(3, -9, 2.6, 3, 'dark', **FL)
    p.curve((0, -15), (3, -20), (6, -17), 2, 'leather')


@thing
def trough(p):
    p.poly([(-22, -5), (22, -5), (17, 13), (-17, 13)], 'wood')
    p.poly([(-19, -6), (-9, -15), (3, -17), (13, -13), (19, -6)], 'hay', v='round')
    p.line([(-14, 13), (-16, 21)], 3.4, 'wood')
    p.line([(14, 13), (16, 21)], 3.4, 'wood')


@thing
def sprout(p):
    p.poly([(-20, 22), (-12, 13), (0, 11), (12, 13), (20, 22)], 'bark', v='round')
    p.curve((0, 14), (-1, 0), (0, -8), 3, 'green')
    leaf(p, -9, -9, .52, -52)
    leaf(p, 10, -13, .60, 48)


# an AP coin: the two letters are cut into it
@thing
def apcoin(p):
    coin(p, 0, 0, 1.22)
    for q in ([(-13, 9), (-7.5, -9), (-2, 9)], [(-10.6, 4), (-4.4, 4)], [(3, 9), (3, -9), (9, -9), (12, -6), (12, -2.5), (9, 0.5), (3, 0.5)]):
        p.line(q, 3.4, 'dark', v='flat', shadow=False)


@thing
def calendar(p):
    p.rect(-19, -16, 38, 36, 'paper', r=3)
    p.rect(-19, -16, 38, 10, 'red', r=2)
    for x in (-10, 10):
        p.line([(x, -21), (x, -12)], 3.4, 'steel')
    for j in range(2):
        for i in range(3):
            p.rect(-13 + i * 10, 0 + j * 9, 6, 5, 'dark', **FL)


@thing
def house(p):
    p.rect(-14, -2, 28, 22, 'pale')
    p.poly([(-22, 0), (0, -21), (22, 0)], 'red', b=3)
    p.rect(-4, 7, 9, 13, 'wood')


@thing
def flint(p):
    p.poly([(-2, -23), (9, -12), (12, 6), (4, 22), (-7, 20), (-13, 5), (-10, -12)], 'dark', b=6, add=.18)
    p.line([(-2, -20), (1, -2), (3, 19)], 1.6, 'steel', **FL)
    p.line([(1, -2), (9, -9)], 1.4, 'steel', **FL)
    p.line([(1, -2), (-9, 5)], 1.4, 'steel', **FL)


@thing
def whetstone(p):
    p.poly([(-22, 3), (12, -12), (22, -5), (-12, 11)], 'stone', add=.15)
    p.poly([(-22, 3), (-12, 11), (-12, 19), (-22, 11)], 'stone', add=-.15)
    p.poly([(-12, 11), (22, -5), (22, 3), (-12, 19)], 'stone', add=-.05)


@thing
def ore(p, vein='copper'):
    p.poly([(-21, 8), (-16, -9), (-3, -18), (12, -14), (21, 2), (17, 16), (0, 20), (-15, 18)], 'stone', b=6)
    for x, y, r in ((-9, -4, 4.4), (4, -9, 3.4), (9, 5, 4.8), (-4, 9, 3.8)):
        p.ell(x, y, r, r * .8, vein, v='round')


@thing
def salt(p):
    p.rect(-10, -9, 20, 29, 'cloth', r=3)
    p.rect(-10, -19, 20, 11, 'steel', r=4)
    for x in (-5, 0, 5):
        p.rect(x - 1, -16, 2.4, 2.4, 'dark', **FL)
    p.rect(-6, 0, 12, 9, 'water', line=False)


@thing
def spearfish(p):
    fish(p, -1, 5, .92)
    p.line([(18, -24), (-4, 6)], 3, 'wood')
    p.poly([(-3, 1), (-9, 12), (2, 7)], 'steel', b=1.5)


@thing
def lance(p):
    p.line([(-20, 21), (9, -10)], 4, 'wood')
    p.line([(3, -9), (10, -3)], 3.4, 'leather')
    p.poly([(5, -9), (8, -19), (21, -22), (18, -9), (9, -5)], 'steel', b=2)


@thing
def radio(p):
    p.line([(8, -12), (8, -24)], 3.4, 'dark', add=.2)
    p.rect(-12, -13, 24, 36, 'iron', b=2)
    p.rect(-8, -9, 16, 9, 'gold', add=.1, **FL)
    for y in (5, 10, 15):
        p.rect(-8, y, 16, 2.4, 'dark', **FL)


@thing
def fishrack(p):
    p.line([(-20, 22), (-20, -18)], 3.4, 'wood')
    p.line([(20, 22), (20, -18)], 3.4, 'wood')
    p.line([(-23, -15), (23, -15)], 3.4, 'wood')
    for x in (-10, 0, 10):
        fish(p, x, 3, .44, 90, mat='copper')


@thing
def arrow8(p):
    p.poly([(0, -22), (15, -2), (6, -2), (6, 21), (-6, 21), (-6, -2), (-15, -2)], 'P', b=3)


@thing
def hand1(p):
    """a pointing finger: press"""
    p.poly([(-5, -21), (1, -21), (1, -3), (11, -1), (15, 4), (13, 19), (-6, 19), (-15, 5), (-12, 1), (-5, 6)], 'skin', b=3)


@thing
def steps(p, n=3):
    for i in range(n):
        h = 12 + i * 12
        p.rect(-20 + i * 14, 21 - h, 12, h, 'P')


@thing
def fence(p):
    for y in (-6, 8):
        p.line([(-23, y), (23, y)], 4, 'wood')
    for x in (-16, 0, 16):
        p.poly([(x - 4, 21), (x - 4, -14), (x, -20), (x + 4, -14), (x + 4, 21)], 'pale')


@thing
def bugs(p):
    p.ell(0, 5, 11, 13, 'dark', v='round', add=.2)
    p.line([(0, -6), (0, 17)], 1.6, 'red', **FL)
    p.ell(0, -11, 7, 6, 'dark', v='round')
    for k in (-1, 1):
        for y in (0, 7, 14):
            p.line([(k * 9, y), (k * 19, y - 4 + (y - 7) * .6)], 2.4, 'dark')
        p.line([(k * 3, -15), (k * 9, -22)], 2, 'dark')


@thing
def dotted(p):
    p.line([(-20, 20), (-12, 12)], 3, 'P')
    p.line([(-5, 8), (3, 4)], 3, 'P')
    p.line([(8, -3), (12, -12)], 3, 'P')


GOLD = '#FCBF57'
# name -> (colour of the 'P' parts, what is drawn)
IC = {
    # a person
    'health': ('#E0483F', lambda p: heart(p, 0, 0, 1.0)),
    'energy': (GOLD, lambda p: bolt(p, 0, 0, 1.0)),
    'tired': ('#8FA6E8', lambda p: moon(p, 0, 0, 1.0)),
    'hunger': (GOLD, lambda p: knifefork(p, 0, 0, .98)),
    'water': ('#58B8E8', lambda p: drop(p, 0, 0, 1.0)),
    'stress': ('#EE6A55', lambda p: pulse(p, 0, 0, 1.0, mat='red')),
    'pain': ('#EE6A55', lambda p: burst(p, 0, 0, .95, mat='red')),
    'mood': (GOLD, lambda p: sun(p, 0, 0, .98)),
    'person': (GOLD, lambda p: person(p, 0, 0, 1.0)),
    'people': (GOLD, lambda p: (person(p, -9, -2, .78), person(p, 10, 3, .84, mat='water'))),
    'fist': (GOLD, lambda p: fist(p, 0, 0, 1.0)),
    'run': (GOLD, lambda p: runner(p, 0, 0, 1.0)),
    'skull': (GOLD, lambda p: skull(p, 0, 0, 1.0)),
    'days': (GOLD, lambda p: calendar(p, 0, 0, 1.0)),
    'trait': (GOLD, lambda p: medal(p, 0, 0, 1.0)),
    # how it works
    'press': (GOLD, lambda p: (burst(p, -4, -14, .46, mat='gold'), hand1(p, 2, 4, .92))),
    'lock': (GOLD, lambda p: lock(p, 0, 0, 1.0)),
    'unlock': ('#74BF5C', lambda p: lock(p, 0, 0, 1.0, shut=False)),
    'yes': (GOLD, lambda p: check(p, 0, 0, 1.0)),
    'no': (GOLD, lambda p: cross(p, 0, 0, .95, 45)),
    'ban': (GOLD, lambda p: ban(p, 0, 0, 1.0)),
    'warn': (GOLD, lambda p: bang(p, 0, 0, 1.0, mat='gold')),
    'wait': (GOLD, lambda p: hourglass(p, 0, 0, 1.0)),
    'clock': (GOLD, lambda p: clock(p, 0, 0, 1.0)),
    'level': ('#74BF5C', lambda p: arrow8(p, 0, 0, 1.0)),
    'xp': (GOLD, lambda p: star(p, 0, 0, 1.0)),
    'more': (GOLD, lambda p: (star(p, -7, 4, .74), plus(p, 13, -11, .56, mat='green'))),
    'steps': (GOLD, lambda p: steps(p, 0, 0, 1.0)),
    'crown': (GOLD, lambda p: crown(p, 0, 0, 1.0)),
    'gear': (GOLD, lambda p: gear(p, 0, 0, 1.0)),
    'book': (GOLD, lambda p: book(p, 0, 0, 1.0)),
    'list': (GOLD, lambda p: clipboard(p, 0, 0, 1.0)),
    'chart': (GOLD, lambda p: bars(p, 0, 0, 1.0)),
    'gauge': (GOLD, lambda p: gauge(p, 0, 0, 1.0)),
    'eye': ('#58B8E8', lambda p: eye(p, 0, 0, 1.0)),
    'look': (GOLD, lambda p: magnifier(p, 0, 0, 1.0)),
    'aim': ('#EE6A55', lambda p: crosshair(p, 0, 0, 1.0)),
    'map': (GOLD, lambda p: map_(p, 0, 0, 1.0)),
    'pin': ('#EE6A55', lambda p: pin(p, 0, 0, 1.0)),
    'way': (GOLD, lambda p: compass(p, 0, 0, 1.0)),
    'trail': (GOLD, lambda p: (dotted(p, 0, 0, 1.0), pin(p, 12, -13, .5, mat='red'))),
    'tree': (GOLD, lambda p: tree(p, 0, 0, 1.0)),
    'home': (GOLD, lambda p: house(p, 0, 0, 1.0)),
    'shield': (GOLD, lambda p: shield(p, 0, 0, 1.0)),
    'tool': (GOLD, lambda p: hammer(p, 0, 0, 1.0, 35)),
    'axe': (GOLD, lambda p: axe(p, 0, 0, 1.0, 30)),
    'lance': (GOLD, lambda p: lance(p, 0, 0, 1.0)),
    'radio': (GOLD, lambda p: radio(p, 0, 0, 1.0)),
    'note': (GOLD, lambda p: note(p, 0, 0, 1.15)),
    'sword': (GOLD, lambda p: sword(p, 0, 0, 1.0, 40)),
    'key': (GOLD, lambda p: switch(p, 0, 0, 1.0)),
    'door': (GOLD, lambda p: door(p, 0, 0, 1.0)),
    'wall': (GOLD, lambda p: wall(p, 0, 0, .95)),
    'gift': (GOLD, lambda p: parcel(p, 0, 0, 1.0)),
    # one arrow for each way, seen from the player
    'to_N': (GOLD, lambda p: arrow8(p, 0, 0, .95, 0)),
    'to_NE': (GOLD, lambda p: arrow8(p, 0, 0, .95, 45)),
    'to_E': (GOLD, lambda p: arrow8(p, 0, 0, .95, 90)),
    'to_SE': (GOLD, lambda p: arrow8(p, 0, 0, .95, 135)),
    'to_S': (GOLD, lambda p: arrow8(p, 0, 0, .95, 180)),
    'to_SW': (GOLD, lambda p: arrow8(p, 0, 0, .95, 225)),
    'to_W': (GOLD, lambda p: arrow8(p, 0, 0, .95, 270)),
    'to_NW': (GOLD, lambda p: arrow8(p, 0, 0, .95, 315)),
    # animals
    'an_deer': ('#8ECA40', lambda p: deer(p, 0, 1, .98)),
    'an_rabbit': ('#8ECA40', lambda p: rabbit(p, 0, 2, 1.0)),
    'an_cow': ('#8ECA40', lambda p: cow(p, 0, 1, .98)),
    'an_pig': ('#8ECA40', lambda p: pig(p, 0, 1, 1.0)),
    'an_chicken': ('#8ECA40', lambda p: chicken(p, 0, 0, 1.0)),
    'an_sheep': ('#8ECA40', lambda p: sheep(p, 0, 1, .95)),
    'an_raccoon': ('#8ECA40', lambda p: raccoon(p, 0, 1, 1.0)),
    'an_mouse': ('#8ECA40', lambda p: mouse(p, 0, 0, 1.0)),
    'an_rat': ('#8ECA40', lambda p: mouse(p, 0, 0, 1.0, mat='bark')),
    'an_turkey': ('#8ECA40', lambda p: turkey(p, 0, 1, 1.0)),
    'an_squirrel': ('#8ECA40', lambda p: squirrel(p, 0, 0, 1.0)),
    'an_bird': ('#8ECA40', lambda p: bird(p, 0, 1, 1.0)),
    'trap': (GOLD, lambda p: jaw(p, 0, 0, 1.0)),
    'disc': (GOLD, lambda p: lid(p, 0, 0, 1.0)),
    'paw': ('#8ECA40', lambda p: paw(p, 0, -1, 1.0)),
    'hoof': ('#8ECA40', lambda p: hoof(p, 0, 0, 1.0)),
    'male': (GOLD, lambda p: male(p, 0, 0, 1.0)),
    'female': (GOLD, lambda p: female(p, 0, 0, 1.0)),
    'baby': (GOLD, lambda p: baby(p, 0, 0, 1.0)),
    'dna': ('#B7E04A', lambda p: dna(p, 0, 0, 1.0)),
    'weight': (GOLD, lambda p: anvil(p, 0, 0, 1.0)),
    'fence': (GOLD, lambda p: fence(p, 0, 0, 1.0)),
    'trough': (GOLD, lambda p: trough(p, 0, 0, 1.0)),
    'cage': (GOLD, lambda p: cage(p, 0, 0, 1.0)),
    # what an animal gives
    'meat': (GOLD, lambda p: meat(p, 0, 0, 1.0)),
    'steak': (GOLD, lambda p: steak(p, 0, 0, 1.0)),
    'fat': (GOLD, lambda p: drop(p, 0, 0, 1.0, mat='hay')),
    'hide': (GOLD, lambda p: hide(p, 0, 0, 1.0)),
    'bone': (GOLD, lambda p: bone(p, 0, 0, 1.0)),
    'sinew': (GOLD, lambda p: knot(p, 0, 0, 1.0, mat='meat')),
    'feather': (GOLD, lambda p: feather(p, 0, 0, 1.0)),
    'wool': (GOLD, lambda p: wool(p, 0, 0, 1.0)),
    'milk': (GOLD, lambda p: bottle(p, 0, 0, 1.0, fill='cloth')),
    'egg': (GOLD, lambda p: egg(p, 0, 0, 1.0)),
    # plants and food
    'plant': (GOLD, lambda p: sprout(p, 0, 0, 1.0)),
    'leaf': (GOLD, lambda p: leaf(p, 0, 0, 1.0)),
    'wheat': (GOLD, lambda p: wheat(p, 0, 0, 1.0)),
    'carrot': (GOLD, lambda p: carrot(p, 0, 0, 1.0)),
    'bugs': (GOLD, lambda p: bugs(p, 0, 0, 1.0)),
    'dung': (GOLD, lambda p: sack(p, 0, 0, 1.0)),
    'fire': (GOLD, lambda p: flame(p, 0, 0, 1.0)),
    'cold': (GOLD, lambda p: snow(p, 0, 0, 1.0)),
    'pot': (GOLD, lambda p: pot(p, 0, 0, 1.0)),
    'dish': (GOLD, lambda p: cloche(p, 0, 0, 1.0)),
    'knife': (GOLD, lambda p: cleaver(p, 0, 0, 1.0)),
    'jar': ('#58B8E8', lambda p: jar(p, 0, 0, 1.0)),
    'smoke': (GOLD, lambda p: (fish(p, 0, 11, .78, mat='copper'), smoke(p, 0, -10, .62))),
    'dry': (GOLD, lambda p: fishrack(p, 0, 0, 1.0)),
    'salt': (GOLD, lambda p: salt(p, 0, 0, 1.0)),
    'fish': (GOLD, lambda p: fish(p, 0, 0, 1.0)),
    'fish2': (GOLD, lambda p: (fish(p, -5, -8, .66), fish(p, 6, 10, .70, 0, -1))),
    'fish3': (GOLD, lambda p: (fish(p, -6, -14, .54), fish(p, 8, 0, .58, 0, -1), fish(p, -4, 14, .56))),
    'bigfish': (GOLD, lambda p: (fish(p, 0, 5, 1.0, mat='green'), crown(p, -9, -16, .40))),
    'fillet': (GOLD, lambda p: fillet(p, 0, 0, 1.0)),
    'spear': (GOLD, lambda p: spearfish(p, 0, 0, 1.0)),
    'river': (GOLD, lambda p: ripples(p, 0, 0, 1.0)),
    # stones
    'stone': (GOLD, lambda p: stone(p, 0, 0, 1.0)),
    'flake': (GOLD, lambda p: shard(p, 0, 0, 1.0)),
    'flint': (GOLD, lambda p: flint(p, 0, 0, 1.0)),
    'whet': (GOLD, lambda p: whetstone(p, 0, 0, 1.0)),
    'iron': (GOLD, lambda p: ore(p, 0, 0, 1.0, vein='brick')),
    'copper': (GOLD, lambda p: ore(p, 0, 0, 1.0, vein='copper')),
    'ap': (GOLD, lambda p: apcoin(p, 0, 0, 1.0)),
    'apback': ('#EE6A55', lambda p: (coin(p, 8, -9, .72), p.poly([(-23, 7), (-6, -8), (-6, 0), (21, 0), (21, 14), (-6, 14), (-6, 22)], 'red', b=3))),
    'trade': (GOLD, lambda p: (p.poly([(-20, -14), (4, -14), (4, -21), (21, -9), (4, 3), (4, -4), (-20, -4)], 'green', b=2.4), p.poly([(20, 4), (-4, 4), (-4, -3), (-21, 9), (-4, 21), (-4, 14), (20, 14)], 'gold', b=2.4))),
    'bar_v': (GOLD, lambda p: [p.rect(-6, -23 + i * 12, 12, 10, m, b=2) for i, m in enumerate(('gold', 'steel', 'steel', 'steel'))]),
    'bar_h': (GOLD, lambda p: [p.rect(-23 + i * 12, -6, 10, 12, m, b=2) for i, m in enumerate(('gold', 'steel', 'steel', 'steel'))]),
    'gem': ('#58B8E8', lambda p: gem(p, 0, 0, 1.0)),
    'rock': (GOLD, lambda p: mountain(p, 0, 0, 1.0)),
    # leather
    'bag': (GOLD, lambda p: backpack(p, 0, 0, 1.0)),
    'shoe': (GOLD, lambda p: boot(p, 0, 0, 1.0)),
    'needle': ('#EE6A55', lambda p: needle(p, 0, 0, 1.0)),
    'light': (GOLD, lambda p: (backpack(p, -5, 4, .80), feather(p, 13, -11, .56))),
    'room': (GOLD, lambda p: (backpack(p, -4, 4, .80), plus(p, 13, -13, .54, mat='green'))),
    'strong': (GOLD, lambda p: (backpack(p, -4, 4, .80), shield(p, 12, -8, .50))),
    'belt': (GOLD, lambda p: belt(p, 0, 0, 1.0)),
    # houses, cars, electricity
    'log': (GOLD, lambda p: log(p, 0, 0, 1.0)),
    'car': (GOLD, lambda p: car(p, 0, 0, 1.0)),
    'bulb': (GOLD, lambda p: bulb(p, 0, 0, 1.0)),
    'chair': (GOLD, lambda p: chair(p, 0, 0, 1.0)),
    'bed': (GOLD, lambda p: bed(p, 0, 0, 1.0)),
}


# the things only our professions make: item pictures of the bags
ITEMS = {
    'RNR_DriedFish': lambda p: (fish(p, 0, -8, .92, mat='pale'), fish(p, 0, 12, .80, 0, -1, mat='hay')),
    'RNR_SmokedFish': lambda p: (fish(p, 0, 0, 1.05, mat='copper'), smoke(p, 8, -16, .42)),
    'RNR_PickledFish': lambda p: (jar(p, 0, 0, 1.0), fish(p, 0, 7, .48, 90)),
    'RNR_FineLeather': lambda p: (hide(p, 0, 0, 1.0, 0, mat='hay'), star(p, 11, 11, .40)),
    'RNR_TrailMap': lambda p: (map_(p, 0, 0, 1.05, mark=False), paw(p, -6, 5, .40), paw(p, 7, -5, .40)),
    'RNR_TrapAlarm': lambda p: (p.line([(-22, -12), (22, -12)], 2, 'hay'), jar(p, -9, 5, .56, fill='steel', lid='steel'), jar(p, 10, 5, .56, fill='steel', lid='steel')),
    'RNR_MultiTool': lambda p: (screwdriver(p, -10, -5, .66, -38), saw(p, 9, -7, .62, 30), p.rect(-7, 0, 14, 20, 'red', b=3)),
    'RNR_ToolKit': lambda p: (hammer(p, -9, -9, .52, -24), wrench(p, 9, -9, .52, 24), toolbox(p, 0, 7, .96)),
    'RNR_Alloy': lambda p: (ingot(p, 0, 2, 1.0, mat='copper'),),
    'RNR_AlloyLight': lambda p: (ingot(p, 0, 4, .96, mat='ice'), feather(p, 9, -11, .50)),
    'RNR_AlloyStrong': lambda p: (ingot(p, 0, 4, .96, mat='gold'), sword(p, 9, -10, .46, 40)),
    'RNR_AlloyTough': lambda p: (ingot(p, 0, 4, .96, mat='iron'), shield(p, 10, -9, .50)),
    'RNR_BatteryPack': lambda p: (battery(p, -7, 0, .74), battery(p, 8, 3, .74), bolt(p, 12, -13, .44)),
    'RNR_Sensor': lambda p: (p.rect(-11, 2, 22, 17, 'steel', b=3), eye(p, 0, -2, .78)),
    'RNR_SealedJar': lambda p: (vase(p, 0, 2, .96), p.rect(-10, -21, 20, 6, 'wood', b=2)),
    'RNR_FireBrick': lambda p: (p.rect(-20, 1, 40, 17, 'brick', b=3), flame(p, 0, -10, .50)),
    'RNR_FeastPlate': lambda p: (plate(p, 0, 7, 1.0), steak(p, -5, 2, .56), carrot(p, 8, -2, .50, 20)),
}


def finish(pic):
    """the thing with its dark outline on nothing -> RGBA"""
    out = np.zeros((N, N, 4))
    o = pic.outline()
    out[o, :3] = INK
    out[o, 3] = 235
    out[pic.on, :3] = pic.rgb[pic.on]
    out[pic.on, 3] = 255
    return np.clip(out, 0, 255).astype(np.uint8)


def small(arr, n=32):
    a = arr.astype(np.float64)
    pre = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]])
    s = [np.asarray(Image.fromarray(pre[..., i].astype(np.float32), 'F').resize((n, n), Image.BOX)) for i in range(4)]
    al = np.clip(s[3], 1, 255)
    return np.dstack([np.clip(s[i] / al * 255, 0, 255) for i in range(3)] + [np.clip(s[3], 0, 255)]).astype(np.uint8)


def draw():
    done, seen = {}, {}
    for name, (hexa, f) in IC.items():
        p = Pic(hexa)
        f(p)
        arr = finish(p)
        h = arr.tobytes()
        if h in seen:
            sys.exit('%s looks exactly like %s' % (name, seen[h]))
        seen[h] = name
        done[name] = arr
    return done


if __name__ == '__main__':
    for f in os.listdir(OUT):
        if f.startswith('ic_') and f.endswith('.png'):
            os.remove(os.path.join(OUT, f))
    done = draw()
    for name, arr in done.items():
        Image.fromarray(arr, 'RGBA').quantize(128, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(os.path.join(OUT, 'ic_%s.png' % name), optimize=True)
        Image.fromarray(small(arr), 'RGBA').save(os.path.join(OUT, 'ic_%s_s.png' % name), optimize=True)
    for name, f in ITEMS.items():
        p = Pic('#58B8E8')
        f(p)
        Image.fromarray(small(finish(p)), 'RGBA').save(os.path.join(OUT, '..', 'Item_%s.png' % name), optimize=True)
    size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.startswith('ic_'))
    print('window symbols: %d x 2 sizes, %d KB' % (len(done), size // 1024))
