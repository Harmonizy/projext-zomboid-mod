# HARMONIE - ROCK N ROLE: the pixel painter (used by abilities_rnr.py)
#
# Every picture is drawn by code, nothing is copied from anywhere. A picture is
# a pile of parts on a 64 x 64 grid. A part is a flat outline in a material;
# the painter gives it volume: distance to its edge -> height -> direction of
# the surface -> light from the top left -> one of six shades, dithered.
import math
import numpy as np
from PIL import Image, ImageDraw

N, SS = 64, 8
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
YY, XX = np.mgrid[0:N, 0:N]
DITHER = BAYER[YY % 4, XX % 4]
INK = (9, 12, 18)


def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def mix(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# six shades, dark to light; the dark ones lean to blue, the light ones to yellow
RAMP = {k: [rgb(c) for c in v.split()] for k, v in {
    'steel': '#1f2735 #3b475a #64738a #93a3b8 #c2cfdd #f4f9ff',
    'iron': '#14181f #262d38 #3d4654 #5a6474 #7f8a9b #b3bdcb',
    'wood': '#2b1810 #4d2c1a #754627 #9f6636 #c78a4c #ecb878',
    'pale': '#4a3423 #77583a #a88257 #cfab78 #ead09f #fff0cc',
    'bark': '#1d1512 #35271e #51392a #6e5039 #8d6b4d #ab8a68',
    'leather': '#26140f #47251a #6d3b26 #935535 #b9764a #dda271',
    'gold': '#3f2208 #74430f #ad6f18 #dea22a #f8cf52 #fff3b0',
    'red': '#2f0b12 #5e1420 #93212c #c93b3a #ec6a55 #ffb196',
    'meat': '#3a0f18 #6b1f2b #a13a43 #cf6162 #ea9088 #ffc9ba',
    'fat': '#6b4a3a #a3806a #cfb196 #ecd6bb #fbeedb #ffffff',
    'green': '#0b2218 #164229 #26683a #41934a #74bf5c #bfe98a',
    'leaf': '#142a12 #26481b #3f6d27 #639637 #93bf4e #d2ea88',
    'water': '#08203c #0f3d66 #1a6595 #2f94c2 #66c4e2 #c8f3fb',
    'ice': '#24405a #44708f #72a5c2 #a6d2e4 #d3eff7 #ffffff',
    'glass': '#1b3a47 #2f6272 #4f93a2 #83c4cc #b9e8e8 #f3ffff',
    'stone': '#1e2129 #373c47 #565d6a #7c8491 #a6aeb8 #d6dce2',
    'brick': '#34120e #5f231a #8f3b28 #b95a3a #db8258 #f7b88c',
    'clay': '#3b1a10 #693220 #985033 #c4754c #e29f70 #f9cda1',
    'bone': '#4b4032 #7d6c54 #ada083 #d4caab #eee7cf #ffffff',
    'skin': '#3f1f19 #74402f #a9674a #d2936b #efbe94 #ffe3c4',
    'paper': '#57452f #8a7352 #b9a279 #dccaa0 #f2e6c5 #fffbea',
    'cloth': '#363c4a #5f6779 #8e97a8 #bcc4d0 #e2e7ee #ffffff',
    'fire': '#5a1206 #a62a08 #e0560d #fb8d1c #ffc63c #fff6b4',
    'violet': '#1c1034 #362059 #573787 #8059b6 #ae8bdc #e2cbfb',
    'dark': '#07090d #10141b #1b212b #2a323f #3d4757 #5b677a',
    'zed': '#18231d #2d4034 #4a6350 #6d8a6c #97b08a #c9d9b2',
    'copper': '#351408 #692d12 #a14e20 #cf7836 #efa75e #ffdba6',
    'blood': '#26050a #4f0a12 #840f19 #b71f22 #df4438 #ff8d74',
    'hay': '#40300f #705517 #a28024 #cfab3c #ecd067 #fff2ae',
    'pink': '#43182c #7a2f4b #b0506d #d97f93 #f3b0b8 #ffdfdf',
}.items()}


def job_ramp(hexa):
    c = rgb(hexa)
    d, l = (12, 14, 40), (255, 252, 226)
    return [mix(c, d, .80), mix(c, d, .56), mix(c, d, .28), c, mix(c, l, .40), mix(c, l, .76)]


def inside(mask):
    """distance of every pixel of the mask to the nearest pixel outside"""
    p = np.pad(mask, 1)
    edge = ~p & (np.roll(p, 1, 0) | np.roll(p, -1, 0) | np.roll(p, 1, 1) | np.roll(p, -1, 1))
    ey, ex = np.nonzero(edge)
    iy, ix = np.nonzero(p)
    d = np.zeros(p.shape)
    if len(iy) and len(ey):
        d[iy, ix] = np.sqrt(((iy[:, None] - ey[None]) ** 2 + (ix[:, None] - ex[None]) ** 2).min(1))
    return d[1:-1, 1:-1]


class Pic:
    def __init__(self, hexa):
        self.ramp = dict(RAMP, P=job_ramp(hexa))
        self.rgb = np.zeros((N, N, 3))
        self.on = np.zeros((N, N), bool)
        self.m = [(1, 0, 0, 1, N / 2, N / 2)]

    # -------------------------------------------------------------- places
    def at(self, x=0, y=0, s=1.0, r=0, fx=1):
        """a smaller / turned / mirrored place: with p.at(8, 4, .5, 45): ..."""
        a, b, c, d, e, f = self.m[-1]
        t = math.radians(r)
        A, B, C, D = s * fx * math.cos(t), s * fx * math.sin(t), -s * math.sin(t), s * math.cos(t)
        self.m.append((a * A + c * B, b * A + d * B, a * C + c * D, b * C + d * D, a * x + c * y + e, b * x + d * y + f))
        return self

    def __enter__(self): return self

    def __exit__(self, *_): self.m.pop()

    def scale(self):
        a, b, _, _, _, _ = self.m[-1]
        return math.hypot(a, b)

    def tr(self, pts):
        a, b, c, d, e, f = self.m[-1]
        return [(a * x + c * y + e, b * x + d * y + f) for x, y in pts]

    # -------------------------------------------------------------- outlines -> masks
    def _mask(self, draw):
        im = Image.new('L', (N * SS, N * SS), 0)
        draw(ImageDraw.Draw(im))
        a = np.asarray(im, dtype=np.float32).reshape(N, SS, N, SS).mean((1, 3))
        return a > 118

    def poly(self, pts, mat='steel', **k):
        q = [(x * SS, y * SS) for x, y in self.tr(pts)]
        return self.part(self._mask(lambda d: d.polygon(q, fill=255)), mat, **k)

    def ell(self, cx, cy, rx, ry=None, mat='steel', a0=0, a1=360, rot=0, **k):
        ry = rx if ry is None else ry
        t = math.radians(rot)
        n = 48
        pts = []
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            x, y = rx * math.cos(a), ry * math.sin(a)
            pts.append((cx + x * math.cos(t) - y * math.sin(t), cy + x * math.sin(t) + y * math.cos(t)))
        return self.poly(pts, mat, **k)

    def rect(self, x, y, w, h, mat='steel', r=0, **k):
        if r <= 0:
            return self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], mat, **k)
        pts = []
        for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
            pts += [(cx + r * math.cos(math.radians(a + i * 15)), cy + r * math.sin(math.radians(a + i * 15))) for i in range(7)]
        return self.poly(pts, mat, **k)

    def line(self, pts, w=3, mat='steel', w1=None, **k):
        """a thick path with round ends; w1: width at its end"""
        q, s = self.tr(pts), self.scale()

        def draw(d):
            L = [0]
            for a, b in zip(q, q[1:]):
                L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
            tot = L[-1] or 1
            for (a, b), l0, l1 in zip(zip(q, q[1:]), L, L[1:]):
                n = max(2, int((l1 - l0) * 2.5))
                for i in range(n + 1):
                    t = i / n
                    wd = (w + ((w1 if w1 is not None else w) - w) * (l0 + (l1 - l0) * t) / tot) * s / 2
                    x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    d.ellipse([(x - wd) * SS, (y - wd) * SS, (x + wd) * SS, (y + wd) * SS], fill=255)
        return self.part(self._mask(draw), mat, **k)

    def curve(self, p0, p1, p2, w=3, mat='steel', **k):
        pts = [((1 - t) ** 2 * p0[0] + 2 * t * (1 - t) * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * t * (1 - t) * p1[1] + t * t * p2[1]) for t in [i / 14 for i in range(15)]]
        return self.line(pts, w, mat, **k)

    def ring(self, cx, cy, r, w=3, mat='steel', a0=0, a1=360, **k):
        return self.line([(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / 40)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / 40))) for i in range(41)], w, mat, **k)

    # -------------------------------------------------------------- one part
    def part(self, mask, mat, v='bevel', b=2.6, amp=1.0, add=0.0, line=True, shadow=True, dith=0.55, clip=None, over=False):
        """v: round / bevel / flat; b: width of the bevel; add: lighter or darker; over: only on what is there"""
        if clip is not None:
            mask = mask & clip
        if over:
            mask = mask & self.on
        if not mask.any():
            return mask
        d = inside(mask)
        if v == 'round':
            r = max(d.max(), 1.5)
            h = np.sqrt(np.clip(1 - (1 - np.minimum(d, r) / r) ** 2, 0, 1)) * r * .95
        elif v == 'bevel':
            h = np.minimum(d, b) * .85
        else:
            h = np.zeros_like(d)
        gy, gx = np.gradient(h)
        nz = 1 / np.sqrt(gx * gx + gy * gy + 1)
        lum = (gx * .56 + gy * .66) * nz * .72 + nz * .60
        # a slow fall from the top left to the bottom right of the part
        ys, xs = np.nonzero(mask)
        t = ((XX - xs.min()) / max(6, xs.max() - xs.min()) + (YY - ys.min()) / max(6, ys.max() - ys.min())) / 2
        lum = lum + (.5 - t) * .30 + add
        q = np.clip((lum - .02) * 5.2 * amp + (1 - amp) * 2.6 + DITHER * dith, 1 if line else 0, 5)
        idx = np.rint(q).astype(int)
        if line:                                    # its own dark edge, lighter where the light falls
            e = mask & (d <= 1.0)
            idx[e] = np.where(lum[e] > .74, 2, 0)
        col = np.array(self.ramp[mat])[idx]
        if shadow and self.on.any():
            s = np.zeros_like(mask)
            for dx, dy in ((1, 1), (2, 2), (1, 2)):
                s[dy:, dx:] |= mask[:N - dy, :N - dx]
            s &= self.on & ~mask
            self.rgb[s] = self.rgb[s] * .58 + np.array(INK) * .08
        self.rgb[mask] = col[mask]
        self.on |= mask
        return mask

    def px(self, pts, mat='P', shade=5):
        """single pixels: sparks, glints"""
        c = self.ramp[mat][shade]
        for x, y in self.tr(pts):
            x, y = int(x), int(y)
            if 0 <= x < N and 0 <= y < N:
                self.rgb[y, x] = c
                self.on[y, x] = True

    def spark(self, x, y, r=4, mat='P'):
        """a four-pointed glint"""
        k = r * .22
        self.poly([(x, y - r), (x + k, y - k), (x + r, y), (x + k, y + k), (x, y + r), (x - k, y + k), (x - r, y), (x - k, y - k)], mat, v='flat', add=.45, line=False, shadow=False)

    # -------------------------------------------------------------- the finished tile
    def outline(self):
        o = np.zeros((N, N), bool)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            o |= np.roll(np.roll(self.on, dy, 0), dx, 1)
        return o & ~self.on


SIDES, TURN, GROW = [4, 5, 6, 8, 12], [45, 0, 0, 22.5, 15], [1.16, 1.06, 1.03, 1.01, 1]


def corner(n, r):
    return [(N / 2 + r * GROW[n] * math.cos(math.radians(-90 + TURN[n] + i * 360 / SIDES[n])),
             N / 2 + (r * .06 if n == 1 else 0) + r * GROW[n] * math.sin(math.radians(-90 + TURN[n] + i * 360 / SIDES[n]))) for i in range(SIDES[n])]


def tile(pic, n):
    """the plate of ability n (0-4) in its shape, the picture on it -> RGBA array"""
    P = pic.ramp['P']
    ult = n == 4
    base = Pic('#000000')
    m = base._mask(lambda d: d.polygon([(x * SS, y * SS) for x, y in corner(n, 30.6)], fill=255))
    d = inside(m)
    out = np.zeros((N, N, 4))
    r = np.hypot(XX - 31.5, YY - 31.5) / 31
    if ult:                                         # rays behind the ultimate
        a = np.arctan2(YY - 31.5, XX - 31.5)
        r = r + .16 * np.sign(np.sin(a * 12))
    g = np.clip((1.02 - r) * 3.6 + DITHER * .9, 0, 3).round().astype(int)
    back = np.array([(13, 17, 25), mix((17, 22, 32), P[1], .22), mix((21, 27, 39), P[2], .26), mix((27, 34, 48), P[2], .40)])
    col = back[g]
    lit = ((31.5 - XX) + (31.5 - YY)) / 44
    k = np.clip(3.0 + lit * 2.1 + DITHER * .5, 1, 5).round().astype(int)
    rim = np.array(RAMP['gold'] if ult else P)[k]
    col[d <= 1.0] = INK
    col[(d > 1.0) & (d <= (3.7 if ult else 3.0))] = rim[(d > 1.0) & (d <= (3.7 if ult else 3.0))]
    a, b = (3.7, 4.7) if ult else (3.0, 4.0)
    col[(d > a) & (d <= b)] = INK
    if ult:
        col[(d > 4.7) & (d <= 5.7)] = np.array(P)[2]
    o = pic.outline()
    # a soft shadow under the thing, then its outline, then the thing
    sh = np.zeros((N, N), bool)
    sh[2:, 1:] = (pic.on | o)[:-2, :-1]
    sh &= m & (d > a)
    col[sh] = col[sh] * .45
    keep = m & (d > 1.0)
    col[o & keep] = INK
    col[pic.on & keep] = pic.rgb[pic.on & keep]
    out[..., :3] = col
    out[..., 3] = m * 255
    return np.clip(out, 0, 255).astype(np.uint8)


def save(arr, path, middle, small):
    """128 px (every dot twice as big), 64 px (as drawn) and 36 px (averaged)"""
    im = Image.fromarray(arr, 'RGBA')
    few = im.quantize(200, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    few.save(middle, optimize=True)
    few.resize((N * 2, N * 2), Image.NEAREST).save(path, optimize=True)
    # the small twin is averaged, with the colours weighted by what is solid
    a = np.asarray(im, dtype=np.float64)
    pre = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]])
    s = [np.asarray(Image.fromarray(pre[..., i].astype(np.float32), 'F').resize((36, 36), Image.LANCZOS)) for i in range(4)]
    al = np.clip(s[3], 1, 255)
    q = np.dstack([np.clip(s[i] / al * 255, 0, 255) for i in range(3)] + [np.clip(s[3], 0, 255)]).astype(np.uint8)
    Image.fromarray(q, 'RGBA').save(small, optimize=True)
