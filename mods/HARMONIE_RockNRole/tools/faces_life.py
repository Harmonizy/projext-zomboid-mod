#!/usr/bin/env python3
"""The portraits of the five professions of the Lifestyle circle, cut from the owner's sheet.

    python3 tools/faces_life.py <the sheet with 34 - 38, 1536 x 1024>

(needs Pillow). The sheet itself is not in the repo. Same two pictures as
faces_rnr.py makes for the 33 of the wheel:
  p_<profession>.png    96 px: the round face with a ring in its colour
  pic_<profession>.png  256 px: head and shoulders, fading out to the left and down
"""
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from faces_rnr import BIG, FACE, OUT, SS, clamp  # noqa: E402

# left and right edge of the panel, middle of the face, side of the round picture
WHERE = {
    'performer': (7, 298, 148, 112, 216),
    'housekeeper': (308, 612, 462, 112, 216),
    'temple_kid': (622, 918, 768, 112, 216),
    'therapist': (928, 1230, 1080, 146, 226),
    'artist': (1240, 1530, 1408, 118, 216),
}
TOP = 5


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sheet = Image.open(sys.argv[1]).convert('RGB')
    if sheet.size != (1536, 1024):
        sys.exit('not the sheet the places were made for: %s' % (sheet.size,))
    big = FACE * SS
    mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(mask).ellipse((SS, SS, big - SS - 1, big - SS - 1), fill=255)
    fade = Image.new('L', (BIG, BIG))
    fade.putdata([int(255 * clamp(x / (BIG * 0.45), 0, 1) ** 1.4 * clamp((BIG - y) / (BIG * 0.22), 0, 1) ** 0.8)
                  for y in range(BIG) for x in range(BIG)])
    for p in json.load(open(os.path.join(HERE, 'rnr_life.json'), encoding='utf-8')):
        left, right, fx, fy, side = WHERE[p['id']]
        a, b = clamp(fx - side // 2, left, right - side), max(TOP, fy - side // 2)
        im = sheet.crop((a, b, a + side, b + side)).resize((big, big), Image.LANCZOS).convert('RGBA')
        ImageDraw.Draw(im).ellipse((SS, SS, big - SS - 1, big - SS - 1), outline=p['hex'], width=5 * SS)
        im.putalpha(mask)
        im.resize((FACE, FACE), Image.LANCZOS).save(os.path.join(OUT, 'p_%s.png' % p['id']), optimize=True)
        w = right - left
        im = sheet.crop((left, TOP, right, TOP + w)).resize((BIG, BIG), Image.LANCZOS).convert('RGBA')
        im.putalpha(ImageChops.multiply(im.getchannel('A'), fade))
        im.save(os.path.join(OUT, 'pic_%s.png' % p['id']), optimize=True)
    print('faces:', len(WHERE))


if __name__ == '__main__':
    main()
