# HARMONIE - ROCK N ROLE: the things the ability pictures are made of
# (tools/abilities_rnr.py puts them together). Every thing sits around 0,0 and
# is about 44 wide at s = 1; r turns it, fx = -1 mirrors it. 'P' is the colour
# of the profession: every picture has a little of it.
import math
from pixel_rnr import rgb, mix


def thing(f):
    def g(p, x=0, y=0, s=1.0, r=0, fx=1, **k):
        with p.at(x, y, s, r, fx):
            f(p, **k)
    g.__name__ = f.__name__
    return g


def star_pts(n, R, q, a0=-90):
    return [((R if i % 2 == 0 else q) * math.cos(math.radians(a0 + i * 180 / n)), (R if i % 2 == 0 else q) * math.sin(math.radians(a0 + i * 180 / n))) for i in range(2 * n)]


FL = dict(v='flat', line=False, shadow=False)


# ------------------------------------------------------------------ tools
@thing
def axe(p, grip='P'):
    p.line([(0, -20), (0, 21)], 4.8, 'wood', v='round')
    p.rect(-2.6, 11, 5.2, 8, grip, r=1)
    p.poly([(-4, -18), (4, -18), (4, -7), (-4, -7)], 'iron')
    p.poly([(3, -17), (9, -19), (16, -23), (19, -14), (18, -6), (14, -1), (9, -8), (3, -9)], 'steel', b=4)
    p.poly([(15, -22.5), (17, -22), (20, -14), (19, -6), (14.5, -1), (16.5, -8), (17, -15)], 'steel', add=.5, **FL)


@thing
def hammer(p, grip='P', head='iron'):
    p.line([(0, -14), (0, 21)], 4.6, 'wood', v='round')
    p.rect(-2.6, 11, 5.2, 8, grip, r=1)
    p.rect(-13, -21, 24, 11, head, r=2, b=3.4)
    p.rect(-17, -22, 6, 13, 'steel', r=2)
    p.poly([(10, -20), (18, -17), (20, -14), (10, -11)], head)


@thing
def sledge(p, grip='P'):
    p.line([(0, -12), (0, 23)], 4.6, 'wood', v='round')
    p.rect(-2.6, 13, 5.2, 8, grip, r=1)
    p.rect(-15, -23, 30, 15, 'iron', r=2, b=4)
    p.rect(-18, -24, 6, 17, 'steel', r=2)
    p.rect(12, -24, 6, 17, 'steel', r=2)


@thing
def saw(p):
    p.poly([(-22, -4), (12, -9), (12, 8), (-20, 3)], 'steel', b=3)
    for i in range(8):
        p.poly([(-19 + i * 4, 2.6 + i * .6), (-15 + i * 4, 3.2 + i * .6), (-17 + i * 4, 7 + i * .5)], 'steel', shadow=False)
    p.poly([(9, -11), (22, -9), (23, 8), (14, 13), (9, 9)], 'P', b=3)
    p.rect(13, -4, 5, 8, 'dark', r=2)


@thing
def crowbar(p, mat='P'):
    p.line([(0, 22), (0, -14), (1, -19), (5, -22), (10, -21), (12, -16)], 4.6, mat, v='round')
    p.poly([(9, -17), (14, -17), (13, -10), (10, -10)], 'steel')
    p.poly([(-2.4, 16), (2.4, 16), (4, 24), (-1, 24)], 'steel')


@thing
def wrench(p, grip='P'):
    p.rect(-3.6, -10, 7.2, 26, 'steel', r=2, b=3)
    p.rect(-2, -4, 4, 14, grip, r=1)
    p.poly([(-9, -21), (-4, -23), (-4, -14), (4, -14), (4, -23), (9, -21), (10, -13), (5, -7), (-5, -7), (-10, -13)], 'steel', b=3)
    p.ell(0, 18, 6, 6, 'steel')
    p.ell(0, 18, 2.6, 2.6, 'dark', shadow=False)


@thing
def screwdriver(p, grip='P'):
    p.rect(-1.6, -22, 3.2, 24, 'steel', r=.5)
    p.poly([(-3, -23), (3, -23), (1.6, -18), (-1.6, -18)], 'steel')
    p.rect(-5, 2, 10, 20, grip, r=3.5, v='round')
    p.line([(-1.5, 6), (-1.5, 18)], 1.2, grip, add=-.6, **FL)
    p.line([(2, 6), (2, 18)], 1.2, grip, add=-.6, **FL)


@thing
def chisel(p, grip='P'):
    p.poly([(-4, -23), (4, -21), (4, 0), (-4, 0)], 'steel')
    p.rect(-3.4, -1, 6.8, 4, 'gold')
    p.rect(-4.4, 3, 8.8, 19, 'wood', r=3, v='round')
    p.rect(-4.4, 16, 8.8, 4, grip, r=1)


@thing
def shovel(p):
    p.line([(0, -20), (0, 6)], 3.8, 'wood', v='round')
    p.rect(-6, -23, 12, 4.4, 'P', r=2)
    p.poly([(-9, 4), (9, 4), (9, 14), (0, 23), (-9, 14)], 'steel', b=4)


@thing
def torch(p):
    """a welding torch with its flame"""
    p.line([(20, 20), (6, 8)], 7, 'P', v='round')
    p.line([(8, 10), (-4, -2), (-6, -8)], 3.4, 'copper', v='round')
    flame(p, -8, -16, .42, 0, mat='water')


@thing
def broom(p):
    p.line([(8, -22), (-3, 4)], 3.4, 'wood', v='round')
    p.poly([(-9, 2), (3, 6), (4, 20), (-18, 14)], 'hay', b=3)
    p.line([(-9, 4), (3, 8)], 3, 'P', v='flat')


# ------------------------------------------------------------------ weapons
@thing
def knife(p, grip='P'):
    p.poly([(-3, -23), (4, -13), (4, 5), (-4, 5)], 'steel', b=4)
    p.rect(-7, 5, 14, 3.4, 'gold', r=1)
    p.rect(-3, 8, 6, 13, 'dark', r=1.5)
    for y in (10, 13, 16):
        p.line([(-2.6, y), (2.6, y + 1.6)], 1.4, grip, **FL)
    p.ell(0, 21.5, 3.2, 2.6, 'gold', v='round')


@thing
def sword(p, grip='P', blade='steel'):
    p.poly([(0, -25), (3.6, -19), (3.6, 9), (-3.6, 9), (-3.6, -19)], blade, b=3.4)
    p.line([(0, -18), (0, 7)], 1, blade, add=-.35, **FL)
    p.rect(-10, 9, 20, 4, 'gold', r=1.6)
    p.rect(-2.4, 13, 4.8, 9, 'leather', r=1)
    p.line([(-2, 15), (2, 16.4)], 1.4, grip, **FL)
    p.line([(-2, 19), (2, 20.4)], 1.4, grip, **FL)
    p.ell(0, 23, 3, 2.8, 'gold', v='round')


@thing
def katana(p, grip='P'):
    p.poly([(9, -24), (11, -20), (6, -2), (0, 10), (-4, 8), (1, -4), (5, -16)], 'steel', b=3)
    p.ell(-3, 10.5, 6.5, 3.2, 'gold', rot=28)
    p.line([(-4, 12), (-9, 22)], 4.4, 'dark', v='round')
    for t in (.15, .45, .75):
        p.px([(-4 - 5 * t, 12 + 10 * t), (-3 - 5 * t, 12.6 + 10 * t)], grip)


@thing
def spear(p, head='steel', grip='P'):
    p.line([(0, -10), (0, 25)], 3.6, 'wood', v='round')
    p.poly([(0, -26), (5.4, -14), (2.4, -7), (-2.4, -7), (-5.4, -14)], head, b=3.4)
    p.rect(-2.8, -8, 5.6, 4.6, grip, r=1)
    p.line([(-2, 6), (2, 7.4)], 1.6, grip, **FL)
    p.line([(-2, 10), (2, 11.4)], 1.6, grip, **FL)


@thing
def baton(p):
    p.line([(0, -21), (0, 9)], 6, 'dark', v='round')
    p.rect(-3.6, 8, 7.2, 14, 'dark', r=2)
    p.line([(-2, -17), (-2, 4)], 1.2, 'steel', add=-.2, **FL)
    for y in (10, 14, 18):
        p.line([(-3, y), (3, y)], 1.6, 'P', **FL)


@thing
def bat(p):
    p.line([(0, 22), (0, -20)], 4, 'wood', w1=10, v='round')
    p.rect(-2.8, 10, 5.6, 9, 'P', r=1)
    p.ell(0, 22, 4, 2.4, 'wood')


@thing
def pistol(p, grip='P'):
    p.poly([(-20, -11), (17, -11), (18, -3), (-20, -3)], 'steel', b=3)
    p.rect(-19, -3.4, 25, 4, 'iron')
    p.poly([(5, -1), (17, -3), (22, 17), (11, 19)], 'dark', b=3)
    p.poly([(9, 3), (15, 2), (18, 14), (12.5, 15)], grip, v='flat')
    p.ring(2, 3, 5, 2, 'iron', 0, 180)
    p.rect(-17, -14, 4, 3.4, 'iron')
    for x in (8, 11, 14):
        p.line([(x, -9.6), (x, -5)], 1, 'iron', add=-.4, **FL)


@thing
def rifle(p):
    p.poly([(-24, -4), (2, -6), (2, 0), (-24, -1)], 'iron')
    p.poly([(0, -8), (13, -8), (24, -4), (24, 7), (14, 3), (0, 2)], 'wood', b=3)
    p.rect(-9, -13, 14, 4.4, 'dark', r=2, v='round')
    p.rect(-6, -9, 2, 3, 'iron')
    p.rect(1, -9, 2, 3, 'iron')
    p.poly([(1, 1), (7, 1), (6, 12), (1, 12)], 'iron')
    p.rect(16, -2, 6, 5, 'P', r=1)


@thing
def smg(p):
    p.rect(-22, -9, 34, 9, 'iron', r=2, b=3)
    p.rect(-24, -6, 6, 3, 'dark')
    p.poly([(-7, 0), (0, 0), (-1, 18), (-7, 17)], 'P', b=2.4)
    p.poly([(6, -1), (13, -1), (16, 13), (9, 14)], 'dark')
    p.line([(12, -6), (22, -6), (22, 5)], 3, 'dark')
    p.rect(-14, -13, 12, 4, 'dark', r=1)


@thing
def magazine(p, body='iron'):
    p.poly([(-7, -12), (7, -12), (10, 21), (-3, 23)], body, b=3)
    for i in range(3):
        p.line([(-3 + i, -5 + i * 8), (6 + i, -6 + i * 8)], 1.3, body, add=-.5, **FL)
    p.poly([(-6, -15), (6, -15), (7, -11), (-7, -11)], 'P')
    bullet(p, -1, -18, .42, 90)


@thing
def bullet(p, case='gold'):
    p.rect(-6.6, -4, 13.2, 24, case, r=1.6, v='round')
    p.poly([(-6, -5), (-5.4, -13), (-2.4, -20), (0, -22), (2.4, -20), (5.4, -13), (6, -5)], 'copper', v='round')
    p.rect(-7.6, 18, 15.2, 4, case, r=1)
    p.rect(-6.6, 12, 13.2, 2.4, 'P', v='flat', shadow=False)


@thing
def crosshair(p, mat='P'):
    p.ring(0, 0, 17, 3, mat)
    for a, b, c, d in ((0, -24, 0, -10), (0, 24, 0, 10), (-24, 0, -10, 0), (24, 0, 10, 0)):
        p.line([(a, b), (c, d)], 2.8, mat)
    p.ell(0, 0, 2.4, 2.4, 'red', v='round')


@thing
def shield(p, mat='steel', mark=True):
    pts = [(0, -22), (9, -18), (19, -17), (18, 2), (12, 14), (0, 23), (-12, 14), (-18, 2), (-19, -17), (-9, -18)]
    p.poly(pts, mat, b=4)
    p.poly([(x * .72, y * .72) for x, y in pts], 'P', b=3, shadow=False)
    if mark:
        p.poly([(-2.2, -11), (2.2, -11), (2.2, -3), (9, -3), (9, 1.4), (2.2, 1.4), (2.2, 11), (-2.2, 11), (-2.2, 1.4), (-9, 1.4), (-9, -3), (-2.2, -3)], mat, b=1.5)


# ------------------------------------------------------------------ signs
@thing
def eye(p, iris='P'):
    p.poly([(-23, 0), (-14, -9), (-5, -13), (5, -13), (14, -9), (23, 0), (14, 9), (5, 13), (-5, 13), (-14, 9)], 'cloth', v='round', amp=.7, add=.1)
    p.ell(0, 0, 10, 10, iris, v='round')
    p.ell(0, 0, 4.6, 4.6, 'dark', shadow=False)
    p.rect(-6, -6, 3, 3, 'cloth', add=.6, **FL)


@thing
def ear(p):
    p.poly([(-4, -20), (6, -22), (14, -15), (15, -4), (9, 4), (6, 13), (0, 20), (-7, 18), (-6, 8), (-9, -6), (-9, -14)], 'skin', b=4)
    p.curve((-3, -12), (6, -19), (9, -8), 2.4, 'skin', add=-.5, v='flat', line=False, shadow=False)
    p.curve((9, -8), (8, 0), (0, 4), 2.4, 'skin', add=-.5, v='flat', line=False, shadow=False)


@thing
def waves(p, mat='P', n=3):
    for i in range(n):
        p.ring(0, 0, 8 + i * 7, 3, mat, -42, 42)


@thing
def note(p, mat='P'):
    p.line([(6, 12), (6, -16)], 3.6, mat)
    p.poly([(5, -18), (16, -13), (16, -5), (5, -11)], mat)
    p.ell(1, 13, 7, 5, mat, v='round', rot=-20)


@thing
def arrow(p, mat='P'):
    """points up"""
    p.poly([(0, -21), (15, -4), (6.4, -4), (6.4, 20), (-6.4, 20), (-6.4, -4), (-15, -4)], mat, b=3)


@thing
def chevrons(p, mat='P', n=3):
    """points up"""
    for i in range(n):
        y = 13 - i * 11
        p.poly([(0, y - 13), (16, y), (16, y + 7), (0, y - 6), (-16, y + 7), (-16, y)], mat, b=2)


@thing
def turn(p, mat='P', a0=-150, a1=120):
    """an arrow that goes round"""
    p.ring(0, 0, 16, 5, mat, a0, a1)
    a = math.radians(a1)
    x, y = 16 * math.cos(a), 16 * math.sin(a)
    t = a + math.pi / 2
    q = lambda f, s: (x + f * math.cos(t) + s * math.cos(a), y + f * math.sin(t) + s * math.sin(a))
    p.poly([q(10, 0), q(-1, 8), q(-1, -8)], mat, b=2)


@thing
def star(p, mat='gold'):
    p.poly(star_pts(5, 22, 9.4), mat, b=5)


@thing
def burst(p, mat='gold', n=9, q=11):
    p.poly(star_pts(n, 23, q), mat, b=5)


@thing
def cross(p, mat='red'):
    p.poly([(-7, -20), (7, -20), (7, -7), (20, -7), (20, 7), (7, 7), (7, 20), (-7, 20), (-7, 7), (-20, 7), (-20, -7), (-7, -7)], mat, b=3.4)


@thing
def check(p, mat='green'):
    p.line([(-15, 1), (-5, 12), (15, -13)], 7, mat)


@thing
def ban(p, mat='red'):
    p.ring(0, 0, 17, 5, mat)
    p.line([(-11, -11), (11, 11)], 5, mat)


@thing
def bang(p, mat='red'):
    p.poly([(-5, -21), (5, -21), (3.4, 6), (-3.4, 6)], mat, b=3)
    p.ell(0, 15, 5, 5, mat, v='round')


@thing
def plus(p, mat='P'):
    p.poly([(-5, -16), (5, -16), (5, -5), (16, -5), (16, 5), (5, 5), (5, 16), (-5, 16), (-5, 5), (-16, 5), (-16, -5), (-5, -5)], mat, b=2.6)


@thing
def crown(p):
    p.poly([(-20, -10), (-10, 0), (0, -17), (10, 0), (20, -10), (16, 14), (-16, 14)], 'gold', b=3.4)
    p.rect(-16, 9, 32, 6, 'gold', add=-.1, b=2)
    for x, m in ((-9, 'P'), (0, 'red'), (9, 'P')):
        p.ell(x, 12, 2.4, 2.4, m, v='round')
    for x, y in ((-20, -11), (0, -18), (20, -11)):
        p.ell(x, y, 3, 3, 'P', v='round')


@thing
def medal(p):
    p.poly([(-12, -23), (-4, -23), (3, -4), (-4, -1)], 'P')
    p.poly([(12, -23), (4, -23), (-3, -4), (4, -1)], 'P')
    p.ell(0, 8, 14, 14, 'gold', b=4)
    p.poly([(x * .4, y * .4 + 8) for x, y in star_pts(5, 22, 9.4)], 'gold', add=.35, b=2)


@thing
def ribbon(p):
    p.poly([(-9, 4), (-2, 6), (-8, 23), (-11, 17), (-17, 18)], 'P')
    p.poly([(9, 4), (2, 6), (8, 23), (11, 17), (17, 18)], 'P')
    p.poly(star_pts(12, 17, 13.4), 'gold', b=4)
    p.ell(0, 0, 8, 8, 'P', b=3)


@thing
def clock(p, h=-60, m=-90):
    p.ell(0, 0, 20, 20, 'gold', b=3.4)
    p.ell(0, 0, 15.5, 15.5, 'paper', v='flat', add=.1)
    for i in range(12):
        a = math.radians(i * 30)
        p.px([(12.6 * math.cos(a), 12.6 * math.sin(a))], 'dark', 1)
    for a, l, w in ((h, 7, 2.6), (m, 11, 2)):
        p.line([(0, 0), (l * math.cos(math.radians(a)), l * math.sin(math.radians(a)))], w, 'dark', v='flat', shadow=False)
    p.ell(0, 0, 2.2, 2.2, 'P', shadow=False)


@thing
def hourglass(p):
    p.poly([(-11, -17), (11, -17), (10, -8), (2, 0), (10, 8), (11, 17), (-11, 17), (-10, 8), (-2, 0), (-10, -8)], 'glass', b=3)
    p.poly([(-8, -8), (8, -8), (1, 0), (-1, 0)], 'P', **FL)
    p.poly([(-8, 15), (8, 15), (6, 9), (0, 5), (-6, 9)], 'P', **FL)
    p.rect(-14, -22, 28, 5.4, 'wood', r=1.5)
    p.rect(-14, 17, 28, 5.4, 'wood', r=1.5)


@thing
def magnifier(p, glass='glass'):
    p.line([(8, 8), (20, 20)], 6, 'P', v='round')
    p.ell(-5, -5, 16, 16, 'gold', b=3)
    p.ell(-5, -5, 12, 12, glass, v='round', add=-.05)
    p.curve((-13, -7), (-11, -13), (-5, -14), 2, 'ice', add=.6, v='flat', line=False, shadow=False)


@thing
def map_(p, mark=True):
    p.poly([(-21, -14), (-8, -18), (7, -13), (21, -17), (21, 13), (7, 17), (-8, 12), (-21, 16)], 'paper', b=2.4)
    p.poly([(-8, -17), (7, -12.5), (7, 16.4), (-8, 11.6)], 'paper', add=-.22, **FL)
    p.line([(-16, 8), (-9, 2), (-1, 5), (4, -3), (12, -6)], 1.7, 'P', **FL)
    if mark:
        p.line([(10, -10), (16, -4)], 2.4, 'red', shadow=False)
        p.line([(16, -10), (10, -4)], 2.4, 'red', shadow=False)


@thing
def pin(p, mat='P'):
    p.poly([(0, 21), (-12, 0), (-14, -8), (-9, -18), (0, -22), (9, -18), (14, -8), (12, 0)], mat, v='round')
    p.ell(0, -8, 5.4, 5.4, 'cloth', b=2)


@thing
def compass(p):
    p.ell(0, 0, 21, 21, 'gold', b=3.4)
    p.ell(0, 0, 16, 16, 'dark', v='flat')
    p.poly([(7, -13), (3, 3), (-3, -3)], 'red', b=2)
    p.poly([(-7, 13), (3, 3), (-3, -3)], 'P', b=2)
    p.ell(0, 0, 2, 2, 'gold', shadow=False)


@thing
def clipboard(p, lines='dark'):
    p.rect(-15, -18, 30, 40, 'wood', r=2)
    p.rect(-12, -14, 24, 33, 'paper', v='flat', add=.1)
    p.rect(-7, -22, 14, 7, 'steel', r=2)
    for i, w in enumerate((18, 13, 17, 10)):
        p.line([(-6, -7 + i * 7), (-9 + w, -7 + i * 7)], 1.8, lines, **FL)
        p.rect(-10.5, -8.4 + i * 7, 2.8, 2.8, 'P', **FL)


@thing
def book(p):
    p.poly([(-22, -13), (-10, -16), (0, -12), (10, -16), (22, -13), (22, 14), (10, 11), (0, 15), (-10, 11), (-22, 14)], 'P', b=2)
    p.poly([(-19, -14), (-10, -17), (0, -12), (0, 12), (-10, 8), (-19, 11)], 'paper', b=2)
    p.poly([(19, -14), (10, -17), (0, -12), (0, 12), (10, 8), (19, 11)], 'paper', b=2, add=-.06)
    for i in range(3):
        p.line([(-15, -8 + i * 5), (-4, -6 + i * 5)], 1.3, 'dark', add=.4, **FL)
        p.line([(4, -6 + i * 5), (15, -8 + i * 5)], 1.3, 'dark', add=.4, **FL)


@thing
def scroll(p):
    p.rect(-14, -17, 28, 34, 'paper', b=2)
    p.rect(-18, -21, 36, 7, 'paper', r=3.4, v='round')
    p.rect(-18, 14, 36, 7, 'paper', r=3.4, v='round')
    for i, w in enumerate((18, 14, 17)):
        p.line([(-9, -8 + i * 6), (-9 + w, -8 + i * 6)], 1.8, 'dark', add=.2, **FL)
    p.ell(8, 11, 4.6, 4.6, 'P', v='round')


@thing
def lock(p, shut=True):
    p.line([(-8, -4), (-8, -13), (-4, -19), (4, -19), (8, -13), (8, -4 if shut else -10)], 4.4, 'steel', v='round')
    p.rect(-14, -5, 28, 25, 'gold', r=3, b=4)
    p.ell(0, 5, 3.6, 3.6, 'dark', shadow=False)
    p.poly([(-1.8, 6), (1.8, 6), (3, 14), (-3, 14)], 'dark', shadow=False)
    p.rect(-14, 15, 28, 2.4, 'P', **FL)


@thing
def gear(p, mat='steel', hole='P', n=8):
    pts = []
    for i in range(n):
        a = i * 360 / n
        for d, r in ((-15, 16), (-10, 21.5), (10, 21.5), (15, 16)):
            pts.append((r * math.cos(math.radians(a + d)), r * math.sin(math.radians(a + d))))
    p.poly(pts, mat, b=3.6)
    p.ell(0, 0, 8.4, 8.4, hole, b=2)
    p.ell(0, 0, 4, 4, 'dark', shadow=False)


@thing
def bolt(p, mat='gold'):
    p.poly([(5, -24), (-13, 3), (-2, 3), (-6, 24), (14, -6), (2, -6)], mat, b=3)


@thing
def gauge(p, a=-40, mat='P'):
    p.ell(0, 4, 21, 21, 'iron', a0=180, a1=360, b=3)
    p.rect(-21, 3, 42, 6, 'iron', r=2)
    for i, m in enumerate(('green', 'gold', 'red')):
        p.ring(0, 4, 14.5, 4, m, 182 + i * 60, 236 + i * 60, v='flat', shadow=False)
    p.line([(0, 4), (13 * math.cos(math.radians(a)), 4 + 13 * math.sin(math.radians(a)))], 2.6, 'cloth')
    p.ell(0, 4, 4, 4, mat, v='round')


@thing
def bars(p, vals=(8, 14, 21, 28), mat='P'):
    for i, h in enumerate(vals):
        p.rect(-20 + i * 10.4, 18 - h, 8.4, h, mat, b=2)


@thing
def coin(p):
    p.ell(0, 0, 18, 18, 'gold', b=3.4)
    p.ring(0, 0, 12, 1.4, 'gold', add=-.4, **FL)
    p.poly([(x * .42, y * .42) for x, y in star_pts(5, 22, 9.4)], 'P', b=2, shadow=False)


@thing
def person(p, mat='P', skin='skin'):
    p.poly([(-17, 22), (-15, 6), (-8, 0), (8, 0), (15, 6), (17, 22)], mat, b=4)
    p.ell(0, -10, 9.6, 10.6, skin, v='round')
    p.poly([(-10, -11), (-8, -20), (0, -23), (8, -20), (10, -11), (5, -15), (-5, -15)], 'dark', b=2)


@thing
def zombie(p):
    """the head of a zombie"""
    p.poly([(-15, -10), (-11, -20), (0, -23), (11, -20), (15, -10), (15, 4), (10, 9), (9, 20), (-9, 20), (-10, 9), (-15, 4)], 'zed', v='round')
    p.ell(-6.5, -4, 4.4, 4.8, 'dark', shadow=False)
    p.ell(6.5, -4, 4.4, 4.8, 'dark', shadow=False)
    p.rect(-7.6, -5, 2.4, 2.4, 'red', add=.3, **FL)
    p.rect(5.6, -5, 2.4, 2.4, 'red', add=.3, **FL)
    p.poly([(-1.6, 3), (1.6, 3), (0, 6.6)], 'dark', **FL)
    p.poly([(-7, 10), (7, 9), (6, 16), (-6, 16)], 'blood', shadow=False)
    for x in (-4, 0, 4):
        p.rect(x - 1, 10, 2, 2.6, 'bone', add=.2, **FL)
    p.poly([(6, -21), (12, -17), (9, -13), (6, -16)], 'blood', **FL)


@thing
def skull(p):
    p.poly([(-16, -8), (-12, -19), (0, -23), (12, -19), (16, -8), (14, 4), (9, 8), (8, 18), (-8, 18), (-9, 8), (-14, 4)], 'bone', v='round')
    p.ell(-6.5, -4, 4.8, 5.2, 'dark', shadow=False)
    p.ell(6.5, -4, 4.8, 5.2, 'dark', shadow=False)
    p.poly([(-2, 5), (2, 5), (0, 1)], 'dark', **FL)
    for x in (-4, 0, 4):
        p.line([(x, 12), (x, 18)], 1.3, 'dark', **FL)


@thing
def hand(p, mat='skin'):
    """an open hand from below"""
    p.poly([(-11, 2), (11, 2), (10, 14), (6, 23), (-6, 23), (-10, 14)], mat, b=4)
    for x, h in ((-8.4, 13), (-2.8, 18), (2.8, 17), (8.4, 12)):
        p.line([(x, 5), (x * 1.12, 4 - h)], 5, mat, v='round', shadow=False)
    p.line([(9, 12), (18, 3)], 5, mat, v='round', shadow=False)
    p.rect(-7, 19, 14, 5, 'P', r=1)


@thing
def palm(p):
    """a hand held out flat, seen from the side"""
    p.poly([(-24, 6), (-12, 0), (2, 3), (10, 2), (20, -3), (24, 0), (14, 9), (4, 13), (-12, 13), (-24, 17)], 'skin', b=4)
    p.poly([(-25, 4), (-18, 2), (-17, 17), (-25, 20)], 'P', b=2)


@thing
def fist(p):
    p.poly([(-12, -8), (10, -10), (14, -2), (13, 10), (4, 14), (-12, 12)], 'skin', b=4)
    for x in (-9, -3, 3, 9):
        p.rect(x - 3, -13, 6, 12, 'skin', r=2.6, v='round', shadow=False)
    p.line([(-12, 3), (2, 4)], 5, 'skin', v='round')
    p.rect(-11, 12, 20, 9, 'P', r=1)


@thing
def pulse(p, mat='P'):
    p.line([(-23, 2), (-10, 2), (-6, -9), (0, 13), (5, -4), (8, 2), (23, 2)], 3, mat, v='flat', add=.3)


@thing
def heart(p, mat='red'):
    p.poly([(16 * math.sin(t) ** 3 * 1.3, 2 - 1.3 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in [i * math.pi / 24 for i in range(48)]], mat, v='round')
    p.curve((-14, -7), (-12, -14), (-6, -14), 2.4, mat, add=.5, v='flat', line=False, shadow=False)


@thing
def drop(p, mat='water'):
    p.poly([(0, -23), (6, -12), (13, 0), (14, 9), (9, 18), (0, 22), (-9, 18), (-14, 9), (-13, 0), (-6, -12)], mat, v='round')
    p.curve((-8, 6), (-8, 13), (-2, 15), 2.4, mat, add=.5, v='flat', line=False, shadow=False)


@thing
def flame(p, mat='fire'):
    p.poly([(2, -24), (4, -14), (12, -9), (16, 2), (14, 14), (6, 21), (-6, 21), (-14, 14), (-15, 3), (-10, -5), (-8, -12), (-3, -8)], mat, v='round')
    p.poly([(1, -7), (7, 3), (8, 12), (3, 18), (-4, 18), (-8, 11), (-6, 4), (-2, 2)], mat, v='round', add=.32, line=False, shadow=False)


@thing
def smoke(p, mat='cloth'):
    p.curve((-6, 20), (-14, 6), (-3, -2), 4, mat, amp=.8)
    p.curve((-3, -2), (6, -10), (-2, -21), 3.4, mat, amp=.8)
    p.curve((8, 18), (2, 8), (9, 0), 3.4, mat, amp=.8)
    p.curve((9, 0), (16, -8), (9, -16), 2.8, mat, amp=.8)


@thing
def snow(p, mat='ice'):
    for i in range(3):
        a = math.radians(i * 60 + 30)
        c, s = math.cos(a), math.sin(a)
        p.line([(-20 * c, -20 * s), (20 * c, 20 * s)], 3, mat, shadow=False)
        for k in (-1, 1):
            for d in (-32, 32):
                b = a + math.radians(d)
                p.line([(k * 12 * c, k * 12 * s), (k * 12 * c + k * 7 * math.cos(b), k * 12 * s + k * 7 * math.sin(b))], 2.2, mat, shadow=False)


@thing
def sun(p):
    p.poly(star_pts(10, 22, 13), 'gold', b=2)
    p.ell(0, 0, 12, 12, 'fire', v='round', add=.2)


@thing
def moon(p, mat='hay'):
    p.poly([(4, -20), (-8, -17), (-17, -6), (-17, 6), (-8, 17), (4, 20), (14, 15), (4, 12), (-3, 4), (-3, -5), (4, -13), (13, -16)], mat, b=4)


# ------------------------------------------------------------------ living things and tracks
@thing
def paw(p, mat='P'):
    p.poly([(-11, 8), (-6, 0), (0, -3), (6, 0), (11, 8), (12, 15), (5, 18), (0, 16), (-5, 18), (-12, 15)], mat, v='round')
    for x, y, r in ((-16, -3, -24), (-7, -13, -8), (7, -13, 8), (16, -3, 24)):
        p.ell(x, y, 4.6, 6.6, mat, v='round', rot=r)


@thing
def hoof(p, mat='P'):
    p.poly([(-3, -20), (-2, 16), (-7, 21), (-14, 16), (-15, 2), (-10, -12)], mat, b=4)
    p.poly([(3, -20), (2, 16), (7, 21), (14, 16), (15, 2), (10, -12)], mat, b=4)


@thing
def deer(p):
    """a stag's head"""
    for k in (-1, 1):
        p.line([(k * 5, -9), (k * 14, -16), (k * 17, -25)], 3, 'bone')
        p.line([(k * 12, -14), (k * 21, -15)], 2.6, 'bone')
        p.line([(k * 9, -12), (k * 8, -21)], 2.6, 'bone')
        p.poly([(k * 7, -6), (k * 19, -8), (k * 13, 1)], 'leather', b=2)
    p.poly([(-9, -8), (9, -8), (10, 2), (6, 12), (5, 20), (-5, 20), (-6, 12), (-10, 2)], 'leather', v='round')
    p.poly([(-3, 13), (3, 13), (4, 20), (-4, 20)], 'dark')
    p.rect(-7, 0, 3, 3, 'dark', **FL)
    p.rect(4, 0, 3, 3, 'dark', **FL)


@thing
def rabbit(p):
    p.poly([(-6, -6), (-9, -24), (-3, -23), (0, -7)], 'fat', b=2, add=-.15)
    p.poly([(2, -7), (4, -24), (10, -22), (7, -6)], 'fat', b=2, add=-.15)
    p.ell(0, 5, 14, 13, 'fat', v='round', add=-.15)
    p.rect(-7, 1, 3.4, 4, 'dark', **FL)
    p.rect(4, 1, 3.4, 4, 'dark', **FL)
    p.ell(0, 9, 2, 1.6, 'pink', **FL)
    p.rect(-2, 13, 4, 3.4, 'cloth', add=.4, **FL)


@thing
def cow(p):
    p.poly([(-11, -11), (-23, -14), (-19, -4), (-11, -4)], 'dark', b=2)
    p.poly([(11, -11), (23, -14), (19, -4), (11, -4)], 'dark', b=2)
    p.curve((-9, -13), (-15, -18), (-12, -24), 3.4, 'bone')
    p.curve((9, -13), (15, -18), (12, -24), 3.4, 'bone')
    p.poly([(-12, -13), (12, -13), (12, 2), (9, 14), (-9, 14), (-12, 2)], 'cloth', v='round', add=.05)
    p.poly([(-12, -13), (-2, -13), (-4, 0), (-12, 3)], 'dark', v='flat', shadow=False, clip=None)
    p.ell(0, 14, 11, 8, 'pink', v='round')
    p.ell(-4, 14, 1.8, 2.4, 'dark', **FL)
    p.ell(4, 14, 1.8, 2.4, 'dark', **FL)
    p.rect(5, -4, 3.4, 4, 'dark', **FL)
    p.rect(-9, -4, 3.4, 4, 'cloth', add=.4, **FL)


@thing
def pig(p):
    p.poly([(-15, -8), (-16, -22), (-4, -15)], 'pink', b=2)
    p.poly([(15, -8), (16, -22), (4, -15)], 'pink', b=2)
    p.ell(0, 1, 18, 17, 'pink', v='round')
    p.ell(0, 6, 8.4, 6, 'pink', add=.05)
    p.ell(-3, 6, 1.7, 2.4, 'dark', **FL)
    p.ell(3, 6, 1.7, 2.4, 'dark', **FL)
    p.rect(-10, -5, 3.4, 4, 'dark', **FL)
    p.rect(7, -5, 3.4, 4, 'dark', **FL)


@thing
def chicken(p):
    p.poly([(-18, -4), (-23, -14), (-13, -10), (-4, -4), (3, -14), (9, -17), (15, -11), (14, 0), (10, 12), (0, 17), (-12, 13), (-18, 5)], 'cloth', v='round')
    p.poly([(5, -16), (6, -23), (10, -20), (13, -24), (15, -16)], 'red', b=2)
    p.poly([(15, -12), (22, -9), (15, -6)], 'gold', b=2)
    p.rect(10, -13, 2.6, 2.6, 'dark', **FL)
    p.curve((-10, 2), (-3, 10), (4, 2), 2, 'cloth', add=-.5, v='flat', line=False, shadow=False)
    p.line([(-3, 16), (-3, 23)], 2.4, 'gold')
    p.line([(4, 15), (4, 23)], 2.4, 'gold')


@thing
def fish(p, mat='water'):
    p.poly([(9, 0), (23, -12), (20, 0), (23, 12)], mat, b=2.4)
    p.poly([(-4, -10), (6, -17), (11, -7)], mat, b=2)
    p.poly([(-23, 1), (-15, -8), (-3, -12), (8, -7), (14, 0), (8, 7), (-3, 11), (-15, 8)], mat, v='round')
    p.curve((-10, -8), (-6, 0), (-10, 8), 1.4, mat, add=-.5, v='flat', line=False, shadow=False)
    p.ell(-15.5, -1.6, 2.4, 2.4, 'cloth', b=1, shadow=False)
    p.px([(-15.5, -1.6)], 'dark', 0)


@thing
def crab(p):
    for k in (-1, 1):
        for y in (4, 9, 13):
            p.line([(k * 10, y - 3), (k * 20, y + 4)], 2.8, 'red')
        p.line([(k * 12, -2), (k * 19, -10)], 3.4, 'red')
        p.poly([(k * 15, -9), (k * 14, -20), (k * 19, -16), (k * 23, -21), (k * 24, -9)], 'red', b=2)
    p.ell(0, 3, 15, 10.5, 'red', v='round')
    p.ell(-4.6, -8, 2.4, 2.8, 'dark')
    p.ell(4.6, -8, 2.4, 2.8, 'dark')


@thing
def footprint(p, mat='P'):
    """a boot print"""
    p.poly([(-7, -20), (0, -23), (7, -19), (9, -8), (6, 4), (-5, 4), (-8, -8)], mat, b=2)
    p.poly([(-5, 8), (6, 8), (6, 18), (1, 22), (-5, 18)], mat, b=2)
    for y in (-15, -9, -3):
        p.line([(-5, y), (6, y)], 1.4, mat, add=-.6, **FL)
    p.line([(-4, 13), (5, 13)], 1.4, mat, add=-.6, **FL)


@thing
def boot(p, mat='leather'):
    p.poly([(-10, -21), (6, -21), (6, 0), (12, 5), (22, 8), (23, 16), (-10, 16)], mat, b=4)
    p.poly([(-11, 15), (23.6, 15), (23.6, 20), (-11, 20)], 'dark')
    p.rect(-11, -22, 18, 5.4, 'P', r=1)
    for y in (-10, -5, 0):
        p.line([(0, y), (6, y - 1.4)], 1.6, 'paper', **FL)


@thing
def shoe(p, mat='P'):
    """a running shoe"""
    p.poly([(-21, -8), (-14, -11), (-6, -7), (2, -10), (8, -4), (18, 1), (23, 6), (23, 11), (-21, 11)], mat, b=4)
    p.poly([(-22, 9), (24, 9), (23, 14), (18, 16), (-20, 16)], 'cloth', b=2)
    p.line([(-11, 5), (-1, -2)], 2.4, 'cloth', **FL)
    p.line([(-4, 6), (5, 1)], 2.4, 'cloth', **FL)


@thing
def runner(p, mat='P'):
    """a running figure"""
    p.ell(7, -18, 5.4, 5.8, 'skin', v='round')
    p.line([(1, 2), (-7, 8), (-16, 6)], 5.4, 'dark', v='round')
    p.line([(4, -9), (-7, -9), (-13, -2)], 4.4, 'skin', v='round')
    p.line([(3, -10), (0, 3)], 9, mat, v='round')
    p.line([(1, 3), (10, 8), (8, 21)], 5.6, 'dark', v='round')
    p.line([(4, -8), (11, -1), (19, -4)], 4.4, 'skin', v='round')
    p.line([(8, 21), (13, 21)], 4, mat)
    p.line([(-17, 6), (-19, 1)], 4, mat)


@thing
def speed(p, mat='P'):
    for y, a, b in ((-9, -10, 8), (0, -16, 6), (9, -8, 9)):
        p.line([(a, y), (b, y)], 3, mat, v='flat', line=False, add=.1)


# ------------------------------------------------------------------ nature
@thing
def tree(p, mat='green'):
    p.rect(-3.4, 8, 6.8, 15, 'bark', b=2)
    for y, w in ((11, 17), (2, 14), (-7, 10)):
        p.poly([(0, y - 17), (w, y + 2), (w * .4, y), (0, y + 3), (-w * .4, y), (-w, y + 2)], mat, b=4)


@thing
def logs(p, n=3):
    pos = [(-2, 11), (2, -1), (-1, -13)][:n]
    for x, y in pos:
        p.rect(x - 20, y - 6.4, 36, 13, 'bark', r=5, v='round')
        p.line([(x - 12, y - 2), (x + 3, y - 2)], 1.2, 'bark', add=-.5, **FL)
        p.line([(x - 7, y + 3), (x + 9, y + 3)], 1.2, 'bark', add=-.5, **FL)
        p.ell(x + 15, y, 5, 6.6, 'pale')
        p.ring(x + 15, y, 2.4, 1.1, 'wood', **FL)


@thing
def log(p):
    p.rect(-20, -8, 36, 16, 'bark', r=6, v='round')
    p.line([(-12, -3), (3, -3)], 1.4, 'bark', add=-.5, **FL)
    p.line([(-8, 3), (9, 3)], 1.4, 'bark', add=-.5, **FL)
    p.ell(15, 0, 6, 8.2, 'pale')
    p.ring(15, 0, 3.4, 1.2, 'wood', **FL)


@thing
def plank(p, mat='pale'):
    p.poly([(-23, -5), (21, -7), (23, 5), (-21, 7)], mat, b=2.4)
    p.line([(-17, -1), (3, -2)], 1.2, mat, add=-.5, **FL)
    p.line([(-3, 3), (17, 1.6)], 1.2, mat, add=-.5, **FL)
    for x in (-19, 18):
        p.px([(x, -2), (x, 2)], 'dark', 2)


@thing
def leaf(p, mat='leaf'):
    p.poly([(0, 20), (-10, 12), (-14, 0), (-10, -12), (0, -23), (10, -12), (14, 0), (10, 12)], mat, b=5)
    p.line([(0, 23), (0, -16)], 1.8, mat, add=.35, **FL)
    for y in (-6, 2, 10):
        p.line([(0, y + 3), (-7, y - 3)], 1.2, mat, add=.3, **FL)
        p.line([(0, y + 3), (7, y - 3)], 1.2, mat, add=.3, **FL)


@thing
def herb(p, bloom='P'):
    p.curve((0, 23), (-1, 8), (1, -8), 2.6, 'green')
    for x, y, r, k in ((-8, 8, -58, .42), (9, 4, 60, .42), (-8, -4, -50, .38), (8, -7, 46, .36)):
        leaf(p, x, y, k, r)
    for i in range(6):
        a = math.radians(i * 60)
        p.ell(1 + 5.4 * math.cos(a), -15 + 5.4 * math.sin(a), 3.8, 3.8, bloom, v='round')
    p.ell(1, -15, 3, 3, 'gold', v='round')


@thing
def wheat(p, mat='hay'):
    p.curve((3, 23), (1, 6), (0, -10), 2.4, mat, add=-.2)
    for i in range(5):
        y = -8 + i * 6
        p.ell(-5, y, 3, 5.2, mat, v='round', rot=-32)
        p.ell(6, y, 3, 5.2, mat, v='round', rot=32)
    p.ell(0, -17, 3, 6, mat, v='round')


@thing
def carrot(p):
    for a in (-24, 0, 24):
        leaf(p, 7 * math.sin(math.radians(a)), -17, .32, a, mat='green')
    p.poly([(-9, -9), (0, -12), (9, -9), (7, 4), (1, 22), (-1, 22), (-7, 4)], 'fire', b=5, add=-.12)
    for y, x in ((-4, -6), (3, 1), (10, -4)):
        p.line([(x, y), (x + 5, y)], 1.4, 'fire', add=-.55, **FL)


@thing
def apple(p, mat='red'):
    p.poly([(0, -9), (8, -13), (16, -8), (17, 3), (11, 16), (4, 20), (0, 18), (-4, 20), (-11, 16), (-17, 3), (-16, -8), (-8, -13)], mat, v='round')
    p.line([(0, -9), (2, -19)], 2.6, 'bark')
    leaf(p, 8, -18, .34, 66)


@thing
def stone(p, mat='stone'):
    p.poly([(-19, 8), (-17, -6), (-7, -16), (6, -17), (17, -8), (20, 6), (12, 16), (-10, 17)], mat, b=6)
    p.line([(-7, -15), (-2, -4), (-12, 4)], 1.3, mat, add=-.5, **FL)
    p.line([(-2, -4), (10, -1), (17, -7)], 1.3, mat, add=-.5, **FL)


@thing
def gem(p, mat='P'):
    top = [(-19, -6), (-11, -17), (11, -17), (19, -6)]
    p.poly(top + [(0, 21)], mat, b=2)
    p.poly([(-19, -6), (-11, -17), (-7, -6)], mat, add=.12, **FL)
    p.poly([(-7, -6), (-11, -17), (11, -17), (7, -6)], mat, add=.42, **FL)
    p.poly([(-7, -6), (7, -6), (0, 21)], mat, add=.10, **FL)
    p.poly([(19, -6), (7, -6), (0, 21)], mat, add=-.30, **FL)


@thing
def mountain(p):
    p.poly([(-24, 18), (-9, -8), (-3, -2), (8, -19), (24, 18)], 'stone', b=6)
    p.poly([(8, -19), (14, -6), (9, -9), (6, -5), (2, -9)], 'ice', b=2, shadow=False)
    p.poly([(-9, -8), (-5, -4), (-9, -1), (-13, -2)], 'ice', b=2, shadow=False)


@thing
def ripples(p, mat='water'):
    for i, y in enumerate((-8, 1, 10)):
        x = -3 if i % 2 else 3
        p.line([(x - 20 + k * 2.5, y + 2.6 * math.sin(k * 1.05)) for k in range(16)], 3.6, mat, v='round')


# ------------------------------------------------------------------ traps, cloth, leather
@thing
def cage(p):
    p.poly([(-20, -8), (20, -8), (20, 18), (-20, 18)], 'dark', v='flat')
    for x in (-19, -11.4, -3.8, 3.8, 11.4, 19):
        p.line([(x, -8), (x, 18)], 2, 'steel')
    p.rect(-21, 15, 42, 5, 'wood')
    p.rect(-21, -11, 42, 5, 'wood')
    p.ring(0, -11, 7, 2.6, 'P', 180, 360)


@thing
def jaw(p):
    """a jaw trap, open"""
    for k in (-1, 1):
        for i in range(5):
            a = math.radians(-160 + i * 35) if k < 0 else math.radians(20 + i * 35)
            x, y = 18 * math.cos(a), 12 * math.sin(a)
            p.poly([(x - 2.6, y), (x + 2.6, y), (x * .72, y * .60 - 1)], 'steel', b=1.5, shadow=False)
    p.line([(20 * math.cos(math.radians(a)), 13 * math.sin(math.radians(a))) for a in range(0, 361, 10)], 4, 'iron', v='round')
    p.ell(0, 0, 6, 4, 'P', b=2)
    p.rect(-25, -3, 7, 6, 'iron', r=2)
    p.rect(18, -3, 7, 6, 'iron', r=2)


@thing
def snare(p):
    p.line([(-14, 22), (-14, -10), (-10, -19), (0, -21), (8, -16)], 3.6, 'wood', v='round')
    p.line([(8, -16), (8, -6)], 2.2, 'hay')
    p.ring(8, 4, 10, 2.8, 'P')
    p.line([(-20, 22), (22, 22)], 3, 'bark')


@thing
def knot(p, mat='hay'):
    p.curve((-23, 12), (-4, 14), (2, 0), 5, mat, v='round')
    p.curve((23, -12), (4, -14), (-2, 0), 5, mat, v='round')
    p.ring(-8, -7, 9, 5, mat, v='round')
    p.ring(8, 7, 9, 5, mat, v='round')
    p.line([(-3, -5), (4, 4)], 5, 'P', v='round')


@thing
def net(p, mat='paper'):
    for i in range(5):
        p.curve((-20 + i * 5, -16), (-14 + i * 7, 2), (-4 + i * 2, 20), 1.8, mat, shadow=False, add=-.1)
    for i in range(4):
        y = -9 + i * 7
        w = 17 - i * 4.4
        p.curve((-w, y), (0, y + 6), (w, y), 1.8, mat, shadow=False, add=-.1)
    p.line([(-21, -17), (21, -17)], 4, 'P', v='round')


@thing
def needle(p, thread='P'):
    p.curve((-14, -16), (-24, 10), (-4, 14), 2.2, thread)
    p.curve((-4, 14), (16, 18), (16, 2), 2.2, thread)
    p.poly([(-17, -21), (-12, -20), (20, 20), (-18, -15)], 'steel', b=1.5)


@thing
def spool(p, mat='P'):
    p.rect(-11, -14, 22, 28, mat, v='round', b=4)
    for y in (-9, -4, 1, 6):
        p.line([(-10, y + 2), (10, y - 1)], 1.2, mat, add=-.45, **FL)
    p.rect(-15, -20, 30, 6.4, 'wood', r=2)
    p.rect(-15, 14, 30, 6.4, 'wood', r=2)


@thing
def hide(p, mat='leather'):
    p.poly([(-8, -21), (0, -17), (8, -21), (13, -14), (22, -15), (17, -4), (16, 8), (22, 17), (11, 15), (0, 22), (-11, 15), (-22, 17), (-16, 8), (-17, -4), (-22, -15), (-13, -14)], mat, b=5)
    p.line([(0, -11), (0, 14)], 1.6, mat, add=.35, **FL)


@thing
def backpack(p, mat='leather'):
    p.ring(0, -16, 6, 3, 'dark', 180, 360)
    p.rect(-16, -15, 32, 37, mat, r=8, b=5)
    p.rect(-19, 2, 6, 15, mat, r=2)
    p.rect(13, 2, 6, 15, mat, r=2)
    p.rect(-14, -15, 28, 15, mat, r=6, add=.08, b=3)
    p.rect(-10, 5, 20, 13, mat, r=3, b=3, add=.04)
    for x in (-8, 5):
        p.rect(x, -9, 3.4, 15, 'P', r=1, b=1)
        p.rect(x - .6, 0, 4.6, 4.6, 'gold', r=1, b=1)


@thing
def belt(p):
    p.curve((-23, -5), (0, 9), (23, -5), 9, 'leather', v='bevel')
    p.rect(-8, -6, 16, 14, 'gold', r=2, b=2)
    p.rect(-4, -2, 8, 6, 'leather', add=-.2, shadow=False)
    p.line([(0, 1), (9, 1)], 2, 'P', shadow=False)


# ------------------------------------------------------------------ food
@thing
def meat(p):
    """a joint on its bone"""
    p.line([(8, 8), (18, 18)], 5, 'bone', v='round')
    p.ell(17, 21, 3.6, 3.6, 'bone', v='round')
    p.ell(21, 17, 3.6, 3.6, 'bone', v='round')
    p.ell(-4, -4, 18, 15, 'meat', v='round', rot=42)
    p.ell(-9, -9, 6, 4.6, 'fat', rot=42, b=2)
    p.ell(-9, -9, 2.2, 1.8, 'meat', rot=42, **FL)


@thing
def steak(p):
    p.poly([(-21, -2), (-15, -14), (0, -17), (15, -12), (22, 0), (17, 11), (4, 13), (-4, 17), (-16, 13)], 'fat', b=3)
    p.poly([(-17, -1), (-12, -10), (0, -13), (13, -9), (18, 0), (13, 7), (2, 8), (-5, 12), (-13, 9)], 'meat', b=3, shadow=False)
    p.ell(-7, -2, 3.4, 4.4, 'bone', b=1.6)
    p.curve((2, -6), (8, -2), (4, 4), 1.6, 'fat', **FL)
    p.curve((9, -5), (14, 0), (9, 4), 1.4, 'fat', **FL)


@thing
def bone(p):
    p.line([(-13, 13), (13, -13)], 6.4, 'bone', v='round')
    for x, y in ((-17, 11), (-11, 17), (17, -11), (11, -17)):
        p.ell(x, y, 5, 5, 'bone', v='round')


@thing
def fillet(p):
    p.poly([(-23, 4), (-16, -8), (0, -12), (15, -9), (23, 1), (14, 9), (-4, 12), (-18, 11)], 'pink', b=3)
    for i in range(5):
        x = -13 + i * 7
        p.curve((x, -7 + abs(i - 2)), (x + 4, 1), (x, 8 - abs(i - 2)), 1.6, 'fat', **FL)


@thing
def pot(p, mat='iron', inside='fire'):
    p.rect(-24, -4, 48, 5, mat, r=2)
    p.poly([(-19, -6), (19, -6), (17, 14), (11, 19), (-11, 19), (-17, 14)], mat, b=5)
    p.ell(0, -6, 19, 5, mat, add=.12)
    p.ell(0, -6, 15.4, 3.2, inside, v='flat', shadow=False)
    p.rect(-17, 9, 34, 3, 'P', **FL)


@thing
def pan(p):
    p.line([(8, 8), (22, 22)], 5, 'dark', v='round')
    p.ell(-4, -4, 18, 18, 'iron', b=4)
    p.ell(-4, -4, 13.4, 13.4, 'dark', v='flat')


@thing
def plate(p, mat='cloth'):
    p.ell(0, 4, 23, 13, mat, b=4, add=.05)
    p.ell(0, 3, 15, 7.6, 'P', b=2, shadow=False)


@thing
def cloche(p):
    p.ell(0, 9, 19, 24, 'steel', a0=180, a1=360, v='round')
    p.ell(0, -17, 3.4, 3.4, 'gold', v='round')
    p.rect(-23, 8, 46, 6, 'steel', r=3)
    p.rect(-20, 13, 40, 4, 'P', r=2)
    p.curve((-12, 3), (-12, -7), (-4, -10), 2, 'steel', add=.5, v='flat', line=False, shadow=False)


@thing
def chefhat(p):
    for x, y, r in ((-11, -7, 9), (11, -7, 9), (0, -12, 11)):
        p.ell(x, y, r, r, 'cloth', v='round', add=.08)
    p.rect(-13, -2, 26, 20, 'cloth', b=3, add=.06)
    p.rect(-13.6, 12, 27.2, 7, 'P', r=1)


@thing
def cleaver(p):
    p.poly([(-20, -17), (12, -17), (12, 3), (-17, 5)], 'steel', b=3)
    p.ell(7, -12, 2, 2, 'dark', shadow=False)
    p.rect(11, -15, 13, 7, 'P', r=2.4, v='round')
    p.line([(-19, 3), (11, 1.6)], 1.6, 'steel', add=.5, **FL)


@thing
def knifefork(p):
    p.poly([(9, -23), (15, -16), (15, 0), (9, 0)], 'steel')
    p.rect(9.4, 0, 5, 22, 'P', r=2, v='round')
    p.rect(-14.4, -8, 5, 30, 'P', r=2, v='round')
    for x in (-17, -12, -7):
        p.line([(x, -22), (x, -12)], 2.2, 'steel', shadow=False)
    p.poly([(-18, -13), (-6, -13), (-9, -6), (-15, -6)], 'steel')


# ------------------------------------------------------------------ vessels
@thing
def jar(p, fill='P', lid='gold'):
    p.rect(-14, -13, 28, 35, 'glass', r=6, b=4)
    p.rect(-11, -2, 22, 21, fill, r=4, v='round', shadow=False)
    p.rect(-12, -20, 24, 7, lid, r=2)
    p.line([(-9.5, -7), (-9.5, 12)], 2, 'ice', add=.6, **FL)


@thing
def bottle(p, fill='P', cork='wood'):
    p.poly([(-4, -14), (4, -14), (5, -6), (13, 2), (15, 12), (10, 21), (-10, 21), (-15, 12), (-13, 2), (-5, -6)], 'glass', b=4)
    p.poly([(-11, 4), (11, 4), (12.4, 12), (8.6, 18.6), (-8.6, 18.6), (-12.4, 12)], fill, v='round', shadow=False)
    p.rect(-6, -17, 12, 4, 'glass', r=1.4)
    p.rect(-4, -23, 8, 7, cork, r=1.4)
    p.curve((-9, 7), (-10, 12), (-6, 16), 2, 'ice', add=.6, v='flat', line=False, shadow=False)


@thing
def vase(p, mat='clay'):
    p.poly([(-9, -20), (9, -20), (6, -12), (15, -1), (15, 9), (8, 21), (-8, 21), (-15, 9), (-15, -1), (-6, -12)], mat, v='round')
    p.rect(-10, -22, 20, 4.4, mat, r=2)
    p.line([(-14, 2), (14, 2)], 2.4, 'P', **FL)
    p.line([(-14, 6.4), (14, 6.4)], 1.4, 'paper', **FL)


@thing
def mortar(p, fill='leaf'):
    p.line([(4, -6), (16, -23)], 6, 'stone', v='round')
    p.ell(0, -4, 18, 5.6, 'stone', b=2)
    p.ell(0, -4, 14, 3.4, fill, v='flat', shadow=False)
    p.poly([(-18, -4), (18, -4), (14, 11), (7, 16), (-7, 16), (-14, 11)], 'stone', b=6, clip=None)
    p.rect(-9, 15, 18, 6, 'stone', r=2)
    p.line([(-15, 6), (15, 6)], 2.4, 'P', **FL)


@thing
def sack(p, mark='P', mat='hay'):
    p.poly([(-8, -14), (8, -14), (17, 0), (18, 14), (12, 21), (-12, 21), (-18, 14), (-17, 0)], mat, v='round', add=-.06)
    p.poly([(-11, -23), (-3, -19), (4, -23), (11, -21), (7, -13), (-7, -13)], mat, b=2)
    p.line([(-8, -13), (8, -13)], 3, mark)
    leaf(p, 0, 6, .42, 0, mat=mark)


@thing
def crate(p, mat='wood'):
    p.rect(-20, -18, 40, 38, mat, b=2)
    for y in (-15, -4, 7):
        p.rect(-17, y, 34, 9, mat, b=2, add=.05, shadow=False)
    p.line([(-15, 15), (15, -13)], 5, mat, v='bevel', add=.12)
    for x in (-20, 14):
        p.rect(x, -18, 6, 38, mat, b=2, add=.1)
    for x in (-17, 17):
        for y in (-14, 15):
            p.px([(x, y)], 'P', 4)


# ------------------------------------------------------------------ home and building
@thing
def cabinet(p):
    p.rect(-18, -21, 36, 42, 'wood', r=1, b=3)
    p.rect(-15, -18, 14, 23, 'wood', add=.08, b=2)
    p.rect(1, -18, 14, 23, 'wood', add=.08, b=2)
    p.rect(-15, 8, 30, 10, 'wood', add=.08, b=2)
    p.ell(-4, -6, 1.8, 1.8, 'P', b=1)
    p.ell(4, -6, 1.8, 1.8, 'P', b=1)
    p.rect(-4, 11.6, 8, 3, 'P', r=1, b=1)


@thing
def chair(p):
    p.poly([(-13, -22), (-7, -22), (-6, 22), (-11, 22)], 'wood', b=2)
    p.line([(12, 4), (13, 21)], 4.4, 'wood')
    p.line([(-10, -17), (3, -19)], 5, 'wood')
    p.line([(-9, -8), (3, -10)], 4, 'wood')
    p.line([(4, -21), (4, 2)], 4.4, 'wood')
    p.poly([(-12, 0), (4, -4), (17, 0), (14, 6), (-10, 8)], 'P', b=2)
    p.line([(3, 7), (4, 23)], 4.4, 'wood')


@thing
def bed(p):
    p.rect(-24, -14, 5, 32, 'wood', r=1)
    p.rect(20, -2, 4, 20, 'wood', r=1)
    p.rect(-20, 3, 41, 9, 'cloth', b=3)
    p.rect(-18, -5, 13, 9, 'cloth', r=3, v='round', add=.1)
    p.poly([(-4, 0), (20, 0), (20, 11), (-7, 11)], 'P', b=3)
    p.rect(-20, 11, 41, 4, 'wood')


@thing
def door(p):
    p.rect(-14, -23, 28, 46, 'dark')
    p.rect(-11.4, -21, 22.8, 43, 'wood', b=2)
    p.rect(-8, -17, 16, 14, 'wood', add=-.12, b=2, shadow=False)
    p.rect(-8, 2, 16, 15, 'wood', add=-.12, b=2, shadow=False)
    p.ell(7.6, 0, 2.6, 2.6, 'P', v='round')


@thing
def window(p):
    p.rect(-18, -21, 36, 40, 'wood', b=2)
    for x, y in ((-14, -17), (1.4, -17), (-14, .4), (1.4, .4)):
        p.rect(x, y, 12.6, 15, 'glass', v='flat', add=-.05, shadow=False)
        p.line([(x + 3, y + 9), (x + 8, y + 3)], 1.6, 'ice', add=.4, **FL)
    p.rect(-21, 17, 42, 5, 'wood')


@thing
def wall(p, mat='brick', crack=False):
    p.rect(-22, -17, 44, 34, 'stone', add=-.2)
    for r_ in range(4):
        for c in range(4):
            x = -21 + c * 14 - (7 if r_ % 2 else 0)
            a, b = max(-21, x), min(21, x + 13)
            if b - a > 2:
                p.rect(a, -16 + r_ * 8.2, b - a, 7, mat, b=2, shadow=False, add=.05 * ((c + r_) % 3 - 1))
    if crack:
        p.line([(2, -18), (-3, -8), (4, -1), (-2, 8), (3, 17)], 2.4, 'dark', v='flat')


@thing
def rubble(p, mat='brick'):
    for x, y, k, r in ((-12, 11, .42, 10), (9, 12, .46, -20), (-2, 5, .40, 30)):
        with p.at(x, y, k, r):
            p.rect(-19, -11, 38, 22, mat, b=6)


@thing
def kiln(p, mat='brick'):
    p.poly([(-20, 20), (-19, -2), (-12, -13), (-5, -17), (-5, -23), (5, -23), (5, -17), (12, -13), (19, -2), (20, 20)], mat, b=5)
    for y, w in ((-7, 14), (1, 18), (9, 19), (16, 19)):
        p.line([(-w, y), (w, y)], 1, mat, add=-.5, **FL)
    p.ell(0, 20, 10.4, 16, 'dark', a0=180, a1=360, b=2)
    flame(p, 0, 12, .38)
    p.rect(-22, 18, 44, 4.4, 'stone')
    p.rect(-7, -24, 14, 4, 'P', r=1)


@thing
def furnace(p):
    p.rect(-21, -14, 42, 35, 'iron', r=3, b=4)
    p.rect(-14, -25, 9, 13, 'iron', b=2)
    p.rect(-13, -2, 26, 17, 'dark', r=2)
    p.rect(-11, 0, 22, 13, 'fire', r=1, v='round', shadow=False)
    for x in (-6, 0, 6):
        p.line([(x, 0), (x, 13)], 1.8, 'dark', **FL)
    p.ell(12, -8, 4, 4, 'P', b=2)
    for x in (-18, 18):
        for y in (-11, 18):
            p.px([(x, y)], 'steel', 4)


@thing
def anvil(p):
    p.poly([(-24, -12), (-12, -13), (19, -13), (19, -3), (8, 2), (6, 10), (14, 14), (14, 20), (-13, 20), (-13, 14), (-5, 10), (-6, 2), (-14, -3)], 'iron', b=4)
    p.line([(-20, -11), (18, -11.6)], 2, 'steel', add=.2, **FL)


@thing
def ingot(p, mat='steel'):
    p.poly([(-20, 10), (-13, -6), (13, -6), (20, 10)], mat, b=3)
    p.poly([(-13, -6), (-10, -11), (10, -11), (13, -6)], mat, add=.3, b=2, shadow=False)
    p.poly([(-20, 10), (20, 10), (18, 14), (-18, 14)], mat, add=-.3, b=1, shadow=False)


# ------------------------------------------------------------------ medicine
@thing
def bandage(p):
    with p.at(0, 0, 1, -42):
        p.rect(-23, -8, 46, 16, 'skin', r=7, b=3, add=.12)
        p.rect(-8, -8, 16, 16, 'paper', b=1.4, shadow=False)
        for x, y in ((-3, -3), (3, -3), (0, 1), (-3, 5), (3, 5)):
            p.px([(x, y)], 'P', 3)


@thing
def medkit(p):
    p.ring(0, -11, 7, 3.4, 'dark', 180, 360)
    p.rect(-21, -12, 42, 32, 'cloth', r=3, b=4, add=.05)
    p.rect(-21, 12, 42, 4, 'P', **FL)
    cross(p, 0, 2, .48)


@thing
def pill(p):
    with p.at(0, 0, 1, 40):
        p.rect(-21, -9, 42, 18, 'cloth', r=9, v='round')
        p.poly([(0, -9), (12, -9), (18, -6), (21, 0), (18, 6), (12, 9), (0, 9)], 'P', v='round', shadow=False)


# ------------------------------------------------------------------ cars and electricity
@thing
def car(p, mat='P'):
    p.poly([(-24, 9), (-23, -1), (-13, -3), (-7, -13), (9, -13), (16, -3), (23, 0), (24, 9)], mat, b=4)
    p.poly([(-10, -3), (-5.4, -10.4), (0, -10.4), (0, -3)], 'glass', b=1.6, shadow=False)
    p.poly([(2.6, -3), (2.6, -10.4), (7.6, -10.4), (12, -3)], 'glass', b=1.6, shadow=False)
    p.rect(20, 1, 4, 3.4, 'gold', **FL)
    p.rect(-24, 1, 3, 3.4, 'red', **FL)
    for x in (-13, 13):
        p.ell(x, 9, 6.6, 6.6, 'dark', b=3)
        p.ell(x, 9, 2.8, 2.8, 'steel', b=1, shadow=False)


@thing
def carfront(p, mat='P'):
    p.poly([(-13, -16), (13, -16), (17, -3), (-17, -3)], 'glass', b=2)
    p.poly([(-19, -4), (19, -4), (22, 4), (22, 14), (-22, 14), (-22, 4)], mat, b=4)
    p.rect(-9, 3, 18, 6, 'dark', r=1)
    for x in (-15.4, 15.4):
        p.ell(x, 5, 4, 4, 'gold', v='round')
    p.rect(-23, 11, 46, 5, 'steel', r=2)
    p.rect(-19, 15, 7, 7, 'dark')
    p.rect(12, 15, 7, 7, 'dark')


@thing
def cardoor(p, mat='P'):
    p.poly([(-17, 0), (-6, -21), (17, -21), (18, 0)], mat, b=2.4)
    p.poly([(-11.6, -2), (-3.4, -17), (13.4, -17), (14, -2)], 'glass', b=2, shadow=False)
    p.poly([(-18, -1), (19, -1), (18, 20), (-13, 20), (-18, 12)], mat, b=4)
    p.rect(7, 4, 8, 3.4, 'steel', r=1.4, b=1)


@thing
def plating(p):
    p.poly([(-19, -15), (19, -18), (21, 15), (-21, 18)], 'steel', b=3)
    p.line([(-19, 3), (20, -1)], 4.6, 'P')
    for x, y in ((-15, -11), (15, -13), (-16, 13), (16, 10)):
        p.ell(x, y, 2.4, 2.4, 'iron', v='round')


@thing
def battery(p, fill='P'):
    p.rect(-14, -19, 7, 5, 'steel')
    p.rect(7, -19, 7, 5, 'red')
    p.rect(-20, -15, 40, 34, 'dark', r=2, b=3)
    p.rect(-20, -15, 40, 9, fill, r=2, b=2)
    p.line([(-14, 4), (-6, 4)], 2.6, 'cloth', **FL)
    p.line([(6, 4), (14, 4)], 2.6, 'red', add=.2, **FL)
    p.line([(10, 0), (10, 8)], 2.6, 'red', add=.2, **FL)


@thing
def bulb(p, mat='gold'):
    p.poly([(0, -23), (10, -19), (15, -9), (12, 1), (7, 8), (-7, 8), (-12, 1), (-15, -9), (-10, -19)], mat, v='round', add=.06)
    p.line([(-4, 7), (-5, -4), (0, 0), (5, -4), (4, 7)], 1.6, mat, add=.5, **FL)
    p.rect(-6.6, 8, 13.2, 4.4, 'steel', r=1)
    p.rect(-6.6, 12, 13.2, 4.4, 'P', r=1)
    p.poly([(-5, 16), (5, 16), (2, 21), (-2, 21)], 'iron')


@thing
def lamp(p, mat='P'):
    p.poly([(-9, -20), (9, -20), (17, 1), (-17, 1)], mat, b=4)
    p.line([(0, 1), (0, 16)], 3.6, 'gold')
    p.ell(0, 19, 11, 3.6, 'gold', b=2)
    p.poly([(-14, 2), (14, 2), (12, 5), (-12, 5)], 'gold', add=.4, **FL)


@thing
def switch(p, on=True):
    p.rect(-13, -21, 26, 42, 'cloth', r=3, b=3)
    p.rect(-6, -11, 12, 22, 'dark', r=2)
    p.rect(-5, -10 if on else 0, 10, 10, 'P', r=1.6, b=2)
    p.px([(0, -17), (0, 17)], 'iron', 2)


@thing
def plug(p):
    p.curve((0, 14), (0, 24), (14, 22), 3.4, 'dark')
    p.rect(-8, -23, 4, 12, 'steel')
    p.rect(4, -23, 4, 12, 'steel')
    p.poly([(-13, -12), (13, -12), (13, -1), (7, 9), (4, 15), (-4, 15), (-7, 9), (-13, -1)], 'P', b=4)


@thing
def pump(p):
    """a charging post"""
    p.rect(-14, -21, 23, 40, 'cloth', r=2, b=3)
    p.rect(-10, -17, 15, 11, 'dark', r=1)
    bolt(p, -2.6, -11.6, .20)
    p.rect(-17, 18, 29, 4.4, 'iron')
    p.curve((9, 10), (18, 14), (17, -4), 2.8, 'dark')
    p.rect(14, -12, 6, 10, 'P', r=1.6)
    bolt(p, -2.6, 6, .42)


@thing
def panel(p):
    """a control panel"""
    p.rect(-21, -16, 42, 32, 'iron', r=3, b=3)
    for i in range(3):
        p.rect(-16 + i * 12, -11, 8, 11, 'dark', r=1)
        p.rect(-15 + i * 12, (-10, -5, -10)[i], 6, 4, 'P', b=1, shadow=False)
    for i, m in enumerate(('green', 'gold', 'red', 'green')):
        p.ell(-13 + i * 8.8, 8, 2.8, 2.8, m, v='round')


@thing
def toolbox(p):
    p.ring(0, -7, 10, 3.6, 'dark', 180, 360)
    p.rect(-22, -7, 44, 11, 'P', r=2, b=3)
    p.rect(-21, 3, 42, 17, 'P', r=2, b=3, add=-.08)
    p.rect(-6, -1, 12, 8, 'steel', r=1.4, b=2)


@thing
def parcel(p):
    p.rect(-19, -15, 38, 34, 'pale', b=3, add=-.08)
    p.rect(-3.6, -15, 7.2, 34, 'P', b=1.4, shadow=False)
    p.rect(-19, -2, 38, 6, 'P', b=1.4, shadow=False)
    p.rect(7, 8, 9, 7, 'paper', v='flat')


@thing
def mask(p):
    """a hooded face"""
    p.poly([(0, -24), (13, -17), (19, -2), (18, 16), (8, 22), (-8, 22), (-18, 16), (-19, -2), (-13, -17)], 'P', b=5, add=-.16)
    p.poly([(0, -12), (9, -7), (11, 4), (7, 14), (0, 18), (-7, 14), (-11, 4), (-9, -7)], 'dark', v='flat')
    p.poly([(-8, 0), (-2, 2.4), (-3, 4.6), (-8, 3)], 'cloth', add=.5, **FL)
    p.poly([(8, 0), (2, 2.4), (3, 4.6), (8, 3)], 'cloth', add=.5, **FL)


@thing
def slash(p, mat='P'):
    p.poly([(-20, 15), (-4, 9), (10, -4), (19, -21), (15, 1), (2, 14)], mat, b=3, add=.12)


@thing
def shard(p, mat='stone'):
    """a knapped point"""
    p.poly([(0, -23), (9, -9), (11, 5), (5, 20), (-4, 21), (-10, 7), (-8, -9)], mat, b=6)
    for a, b in (((0, -20), (-2, 18)), ((-2, -4), (-9, 2)), ((-1, 5), (9, 1)), ((-1, 10), (-7, 13)), ((0, -9), (7, -10))):
        p.line([a, b], 1.2, mat, add=-.45, **FL)
