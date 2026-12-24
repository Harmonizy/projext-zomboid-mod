#!/usr/bin/env python3
"""The 33 profession pictures of the skill tree, cut from the owner's wheel.

    python3 tools/faces_rnr.py <wheel source>/dist/assets/survivors.webp

(needs Pillow). The sheet itself is not in the repo. Where each face is comes
from tools/rnr_data.json ("face" = its middle, "crop" = left, top, width,
height on the sheet), the same numbers the wheel page uses.
  p_<profession>.png    96 px: the round face with a ring in its colour
  pic_<profession>.png  256 px: head and shoulders, fading out to the left and down
"""
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '42', 'media', 'textures', 'HARMONIE_RNR')
FACE, BIG, SS = 96, 256, 4


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sheet = Image.open(sys.argv[1]).convert('RGB')
    if sheet.size != (1774, 887):
        sys.exit('not the sheet the places were made for: %s' % (sheet.size,))
    big = FACE * SS
    mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(mask).ellipse((SS, SS, big - SS - 1, big - SS - 1), fill=255)
    fade = Image.new('L', (BIG, BIG))
    fade.putdata([int(255 * clamp(x / (BIG * 0.45), 0, 1) ** 1.4 * clamp((BIG - y) / (BIG * 0.22), 0, 1) ** 0.8)
                  for y in range(BIG) for x in range(BIG)])
    data = json.load(open(os.path.join(HERE, 'rnr_data.json'), encoding='utf-8'))
    for p in data:
        (fx, fy), (left, top, w, h) = p['face'], p['crop']
        side = min(w, 128)
        a, b = clamp(fx - side / 2, left, left + w - side), clamp(fy - side * 0.44, top, top + 60)
        im = sheet.crop((round(a), round(b), round(a) + side, round(b) + side)).resize((big, big), Image.LANCZOS).convert('RGBA')
        ImageDraw.Draw(im).ellipse((SS, SS, big - SS - 1, big - SS - 1), outline=p['hex'], width=5 * SS)
        im.putalpha(mask)
        im.resize((FACE, FACE), Image.LANCZOS).save(os.path.join(OUT, 'p_%s.png' % p['id']), optimize=True)
        side = min(w, 166)
        a = clamp(fx - side / 2, left, left + w - side)
        im = sheet.crop((round(a), top, round(a) + side, top + side)).resize((BIG, BIG), Image.LANCZOS).convert('RGBA')
        im.putalpha(ImageChops.multiply(im.getchannel('A'), fade))
        im.save(os.path.join(OUT, 'pic_%s.png' % p['id']), optimize=True)
    print('faces:', len(data))


if __name__ == '__main__':
    main()
