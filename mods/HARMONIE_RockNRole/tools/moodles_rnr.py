#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: the pictures of the buff moodles (after abilities_rnr.py and icons_rnr.py).

    python3 mods/HARMONIE_RockNRole/tools/moodles_rnr.py

One per line of tools/rnr_moodles.json, from the picture the ability or the
meal already has: 42/media/ui/<id>.png (30 x 30) and .../Moodles/128/<id>.png.
"""
import json, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, '..', '42', 'media')
TEX = os.path.join(MEDIA, 'textures', 'HARMONIE_RNR')
STEP = {a['id']: (p['id'], i + 1) for f in ('rnr_data.json', 'rnr_life.json') for p in json.load(open(os.path.join(HERE, f), encoding='utf-8')) for i, a in enumerate(p['abilities'])}


def square(im, n, room):
    """the picture without its empty edge, in the middle of n x n"""
    im = im.crop(im.getbbox())
    k = (n - 2 * room) / max(im.size)
    # premultiplied, so that no dark rim comes in from the clear part
    im = im.convert('RGBa').resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS if k < 1 else Image.NEAREST).convert('RGBA')
    out = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    out.paste(im, ((n - im.width) // 2, (n - im.height) // 2))
    return out


def main():
    ui = os.path.join(MEDIA, 'ui')
    big = os.path.join(ui, 'Moodles', '128')
    os.makedirs(big, exist_ok=True)
    for d in (ui, big):
        for f in os.listdir(d):
            if f.startswith('RNR_') and f.endswith('.png'):
                os.remove(os.path.join(d, f))
    for m in json.load(open(os.path.join(HERE, 'rnr_moodles.json'), encoding='utf-8')):
        pic = 'a_%s_%d' % STEP[m['ab']] if 'ab' in m else m['pic']
        im = Image.open(os.path.join(TEX, pic + '.png')).convert('RGBA')
        if not im.getbbox():
            sys.exit('empty picture: ' + pic)
        square(im, 30, 2).save(os.path.join(ui, m['id'] + '.png'), optimize=True)
        square(im, 128, 8).save(os.path.join(big, m['id'] + '.png'), optimize=True)
        print(m['id'], '<-', pic)


if __name__ == '__main__':
    main()
