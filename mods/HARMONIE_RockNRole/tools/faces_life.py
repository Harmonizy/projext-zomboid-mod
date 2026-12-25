#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: stand-in portraits for the professions of the Lifestyle circle.

    python3 mods/HARMONIE_RockNRole/tools/faces_life.py          (all that are not made from a photo yet)

The 33 of the wheel are cut from the owner's own sheet (faces_rnr.py). These five
have no portrait yet: a pixel person with the thing of the trade stands in.
A real portrait later: save p_<id>.png (96 x 96, round) and pic_<id>.png
(256 x 256, faded on the left) over them and do not run this again.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pixel_rnr import Pic, INK, mix, rgb  # noqa: E402
from abilities_rnr import bucket, brush, guitar, lotus, mic, palette, bubble, rays  # noqa: E402
from things_rnr import broom, heart, note  # noqa: E402

OUT = os.path.join(HERE, '..', '42', 'media', 'textures', 'HARMONIE_RNR')


def bust(p, hair, cloth='P', style=0):
    p.poly([(-23, 33), (-21, 15), (-10, 8), (10, 8), (21, 15), (23, 33)], cloth, b=5)
    if style == 1:                                                  # long hair behind the head
        p.poly([(-14, -10), (-15, 13), (-8, 15), (8, 15), (15, 13), (14, -10)], hair, b=4)
    p.rect(-4.5, 4, 9, 8, 'skin', b=2)
    p.ell(0, -5, 11.5, 13, 'skin', v='round')
    p.ell(-4.4, -4, 1.7, 2.1, 'dark', v='flat', line=False)
    p.ell(4.4, -4, 1.7, 2.1, 'dark', v='flat', line=False)
    p.line([(-3, 3), (0, 4.4), (3, 3)], 1.6, 'red', v='flat', line=False)
    if style == 0:
        p.poly([(-12, -4), (-13, -15), (-5, -22), (7, -21), (13, -13), (12, -4), (8, -12), (-6, -13)], hair, b=3)
    elif style == 1:
        p.poly([(-13, 0), (-14, -14), (-5, -21), (6, -21), (14, -13), (13, 0), (9, -11), (0, -14), (-8, -10)], hair, b=3)
    elif style == 2:                                                # a bun
        p.ell(0, -23, 6, 5, hair, v='round')
        p.poly([(-12, -4), (-13, -13), (-6, -20), (6, -20), (13, -13), (12, -4), (7, -13), (-7, -13)], hair, b=3)
    elif style == 3:                                                # cut short
        p.poly([(-12, -8), (-11, -16), (0, -19), (11, -16), (12, -8), (6, -13), (-6, -13)], hair, b=2)


WHO = {
    'performer': lambda p: (rays(p, 0, -4, 25, 34, 12, 'gold', 2.4), bust(p, 'violet', 'P', 1), mic(p, 12, 16, .74, 24)),
    'housekeeper': lambda p: (broom(p, -20, 2, 1.1, -8), bust(p, 'cloth', 'P', 2), bucket(p, 17, 20, .66)),
    'temple_kid': lambda p: (rays(p, 0, -5, 22, 29, 14, 'gold', 2), bust(p, 'dark', 'cloth', 3), lotus(p, 0, 23, .74)),
    'therapist': lambda p: (bust(p, 'copper', 'P', 1), bubble(p, 19, -17, .58), heart(p, 19, -18, .34)),
    'artist': lambda p: (bust(p, 'bark', 'dark', 0), guitar(p, -17, 17, .72, -28), brush(p, 19, 14, .74, 24), note(p, 20, -17, .50)),
}


def picture(hexa, key):
    p = Pic(hexa)
    p.m = [(.86, 0, 0, .86, 32, 34)]
    WHO[key](p)
    o = p.outline()
    a = np.zeros((64, 64, 4), np.uint8)
    a[o] = (*INK, 255)
    a[p.on] = np.dstack([np.clip(p.rgb, 0, 255), np.full((64, 64), 255)])[p.on].astype(np.uint8)
    return Image.fromarray(a, 'RGBA')


def main():
    for q in json.load(open(os.path.join(HERE, 'rnr_life.json'), encoding='utf-8')):
        im = picture(q['hex'], q['id'])
        c = rgb(q['hex'])
        # the round face
        big = 384
        back = Image.new('RGBA', (big, big), tuple(int(v) for v in mix((14, 19, 28), c, .30)) + (255,))
        back.alpha_composite(im.resize((big, big), Image.NEAREST))
        ImageDraw.Draw(back).ellipse((4, 4, big - 5, big - 5), outline=q['hex'], width=20)
        mask = Image.new('L', (big, big), 0)
        ImageDraw.Draw(mask).ellipse((4, 4, big - 5, big - 5), fill=255)
        back.putalpha(mask)
        back.resize((96, 96), Image.LANCZOS).save(os.path.join(OUT, 'p_%s.png' % q['id']), optimize=True)
        im.resize((256, 256), Image.NEAREST).save(os.path.join(OUT, 'pic_%s.png' % q['id']), optimize=True)
    print('stand-in portraits:', len(WHO))


if __name__ == '__main__':
    main()
