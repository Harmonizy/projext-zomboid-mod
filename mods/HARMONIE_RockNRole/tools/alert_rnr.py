# HARMONIE - ROCK N ROLE: the two pictures of the alarm around the character.
#   python3 tools/alert_rnr.py          (needs Pillow and numpy)
# al_arrow.png: an arrow head pointing right, white (the game colours it).
# al_edge.png:  light that is strong on its left side and fades to the right.
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '42', 'media', 'textures', 'HARMONIE_RNR')
N = 128
big = Image.new('L', (N * 4, N * 4), 0)
d = ImageDraw.Draw(big)
s = N * 4 / 32
shape = [(8, 5), (15, 5), (26, 16), (15, 27), (8, 27), (17, 16)]      # a wide chevron
d.polygon([(x * s, y * s) for x, y in shape], fill=255)
core = big.resize((N, N), Image.LANCZOS)
glow = np.asarray(core.filter(ImageFilter.GaussianBlur(9)), float)
rim = np.asarray(core.filter(ImageFilter.MaxFilter(7)), float)
c = np.asarray(core, float)
alpha = np.maximum(np.maximum(c, rim * .85), np.minimum(255, glow * 1.1) * .55)
light = np.where(rim > 40, c, 255)          # dark rim, white core, white glow
a = np.dstack([light, light, light, alpha]).clip(0, 255).astype('uint8')
Image.fromarray(a, 'RGBA').save(os.path.join(OUT, 'al_arrow.png'), optimize=True)
w, h = 64, 128
x = 1 - np.arange(w) / (w - 1)
y = np.sin(np.pi * (np.arange(h) + .5) / h) ** .7
al = (x ** 2)[None, :] * y[:, None] * 255
Image.fromarray(np.dstack([np.full((h, w), 255.)] * 3 + [al]).astype('uint8'), 'RGBA').save(os.path.join(OUT, 'al_edge.png'), optimize=True)
print('al_arrow, al_edge')
# al_ring.png: a piece of a border; clear at its top (inside), bright at its lower edge (1.18.0)
w, h = 16, 64
y = np.arange(h) / (h - 1)
al = np.where(y > .86, 1, .42 * (y / .86) ** 2.2)
al[-1] = al[-2] = .55          # the outer edge is soft
Image.fromarray(np.dstack([np.full((h, w), 255.)] * 3 + [np.repeat(al[:, None], w, 1) * 255]).astype('uint8'), 'RGBA').save(os.path.join(OUT, 'al_ring.png'), optimize=True)
print('al_ring')
