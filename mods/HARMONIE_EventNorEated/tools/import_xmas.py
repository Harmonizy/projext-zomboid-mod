#!/usr/bin/env python3
"""HARMONIE - Event Nor Eated: bring the "Christmas Time" assets in.

Source: the Workshop mod "Christmas Time" (2903870217), its 42.13 folder --
the owner has the author's permission to use it. NOT in the repo; unpack the
zip into an empty folder and point this script at <...>/ChristmasTime/42.13:

    python3 -I mods/HARMONIE_EventNorEated/tools/import_xmas.py <ChristmasTime/42.13>

It only COPIES files (models, textures, the tile sheet pack and tile
definitions) under our own names and writes the item scripts and the tree
look table from the original's scripts. No Lua of the original is used:
no crafting, no loot tables, no dig / decorate right-clicks.

Writes (rerun replaces them):
  42/media/models_x/HARMONIE_EVT/*.fbx
  42/media/textures/HARMONIE_EVT/*.png        (model textures)
  42/media/textures/Item_HEVT_*.png          (inventory icons)
  42/media/texturepacks/HARMONIE_EVT_xmas.pack
  42/media/HARMONIE_EVT_xmas.tiles (+ .tiles.txt for TileZed)
  42/media/scripts/HARMONIE_EVT_xmas_items.txt
  42/media/lua/shared/HARMONIE_EVT/Events/EVT_XmasLooks.lua
  tools/xmas_trees.json (names for texts_evt.py)
"""
import json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(os.path.dirname(HERE), '42')
MEDIA = os.path.join(MOD, 'media')
MODULE = 'HARMONIE_EVT'


def main(src):
    sm = os.path.join(src, 'media')
    if not os.path.isfile(os.path.join(sm, 'scripts', 'Christmas_trees.txt')):
        sys.exit('not a ChristmasTime 42.13 folder: ' + src)

    def cp(a, b):
        os.makedirs(os.path.dirname(b), exist_ok=True)
        shutil.copyfile(a, b)

    # models + their textures
    for f in ('Garland', 'ToppingStar', 'DecoBox', 'PresentBox'):
        cp(os.path.join(sm, 'models_x', 'WorldItems', f + '.fbx'), os.path.join(MEDIA, 'models_x', MODULE, f + '.fbx'))
    for f in ('ToppingStar', 'PresentBoxBeigeTexture', 'PresentBoxBlueTexture', 'PresentBoxGreenTexture', 'JunkDeco',
              'GarlandTexture', 'ChristmasToysSet'):
        cp(os.path.join(sm, 'textures', 'WorldItems', f + '.png'), os.path.join(MEDIA, 'textures', MODULE, f + '.png'))
    # inventory icons: Item_X.png -> Item_HEVT_X.png
    icons = []
    for f in sorted(os.listdir(os.path.join(sm, 'textures'))):
        m = re.match(r'Item_(\w+)\.png$', f)
        if m:
            cp(os.path.join(sm, 'textures', f), os.path.join(MEDIA, 'textures', 'Item_HEVT_' + m.group(1) + '.png'))
            icons.append(m.group(1))
    # tile sheet + tile definitions (sprite names new_christmastree_N stay)
    cp(os.path.join(sm, 'texturepacks', 'christmastree.pack'), os.path.join(MEDIA, 'texturepacks', 'HARMONIE_EVT_xmas.pack'))
    cp(os.path.join(sm, 'christmastreetiledef.tiles'), os.path.join(MEDIA, 'HARMONIE_EVT_xmas.tiles'))
    cp(os.path.join(sm, 'christmastreetiledef.tiles.txt'), os.path.join(MEDIA, 'HARMONIE_EVT_xmas.tiles.txt'))

    # the 72 trees: name -> sprite, layers from the name (checked against the
    # original's GarlandDecorating / BallsDecorating / ToysDecorating tables)
    text = open(os.path.join(sm, 'scripts', 'Christmas_trees.txt'), encoding='utf-8', errors='replace').read()
    trees = []
    for m in re.finditer(r'item\s+(\w+)\s*\{([^}]*)\}', text):
        name, body = m.group(1), m.group(2)
        spr = re.search(r'WorldObjectSprite\s*=\s*(\w+)', body).group(1)
        lit = 'CanBeLightened' in body
        mm = re.match(r'Christmas(Big)?(AH|CH)(\w+)$', name)
        big, var, st = bool(mm.group(1)), mm.group(2), mm.group(3)
        STATES = {
            'Bare': (0, 'none', 'none'), 'Garland': (1, 'none', 'none'), 'Toys': (0, 'toys', 'none'), 'Top': (0, 'none', 'hat'),
            'TopToys': (0, 'toys', 'hat'), 'TopGarland': (1, 'none', 'hat'), 'ToysGarland': (1, 'toys', 'none'), 'Full': (1, 'toys', 'hat'),
            'Star': (0, 'none', 'star'), 'StarGarland': (1, 'none', 'star'), 'StarToys': (0, 'toys', 'star'), 'StarFull': (1, 'toys', 'star'),
            'Balls': (0, 'balls', 'none'), 'BallsGarland': (1, 'balls', 'none'), 'BallsStar': (0, 'balls', 'star'),
            'StarFull1': (1, 'balls', 'star'), 'BallsTop': (0, 'balls', 'hat'), 'FullBalls': (1, 'balls', 'hat'),
        }
        g, orn, top = STATES[st]
        # icon: the small tree's picture of the nearest look (balls -> toys, star -> hat)
        base = {(0, 'none', 'none'): 'Bare', (1, 'none', 'none'): 'Garland', (0, 'toys', 'none'): 'Toys', (0, 'none', 'hat'): 'Top',
                (0, 'toys', 'hat'): 'TopToys', (1, 'none', 'hat'): 'TopGarland', (1, 'toys', 'none'): 'ToysGarland', (1, 'toys', 'hat'): 'Full'}
        key = (g, 'toys' if orn == 'balls' else orn, 'hat' if top == 'star' else top)
        icon = 'HEVT_Christmas' + var + base[key]
        if ('Christmas' + var + base[key]) not in icons:
            icon = 'HEVT_ChristmasAHBare'
        trees.append(dict(name=name, sprite=spr, big=big, var=var, g=g, orn=orn, top=top, lit=lit, icon=icon))
    assert len(trees) == 72, len(trees)
    keys = {(t['big'], t['var'], t['g'], t['orn'], t['top']) for t in trees}
    assert len(keys) == 72, 'two trees share a look'

    # item scripts
    out = ['/* HARMONIE - Event Nor Eated: items and models of "Christmas Time" (Workshop 2903870217),',
           '   used with the author\'s permission. Generated by tools/import_xmas.py -- do not edit by hand.',
           '   No crafting and no loot spawn: decorations come from zombies during an event. */',
           'module ' + MODULE, '{']
    def item(name, lines):
        out.append('    item ' + name)
        out.append('    {')
        out.extend('        ' + l + ',' for l in lines)
        out.append('    }')
    def model(name, mesh, tex, scale=None):
        out.append('    model ' + name)
        out.append('    {')
        out.append('        mesh = %s/%s,' % (MODULE, mesh))
        out.append('        texture = %s/%s,' % (MODULE, tex))
        if scale:
            out.append('        scale = %s,' % scale)
        out.append('    }')
    item('Garland', ['Weight = 0.5', 'ItemType = base:normal', 'DisplayCategory = Electronics', 'Icon = HEVT_Garland',
                     'WorldStaticModel = HEVT_GarlandModel'])
    model('HEVT_GarlandModel', 'Garland', 'GarlandTexture')
    for col, ic in (('Beige', 'HEVT_PresentBox'), ('Green', 'HEVT_PresentBox1'), ('Blue', 'HEVT_PresentBox2')):
        item('PresentBox' + col, ['DisplayCategory = Container', 'WeightReduction = 10', 'Weight = 0.1', 'ItemType = base:container',
                                  'Capacity = 5', 'CloseSound = ClosePresentSmall', 'OpenSound = OpenPresentSmall',
                                  'PutInSound = StoreItemPresentSmall', 'Icon = ' + ic, 'WorldStaticModel = HEVT_PresentBox%sModel' % col])
        model('HEVT_PresentBox%sModel' % col, 'PresentBox', 'PresentBox%sTexture' % col, '0.03')
    item('JunkTreeDecorations', ['Weight = 1.0', 'ItemType = base:normal', 'DisplayCategory = Memento', 'Icon = Candycane',
                                 'WorldStaticModel = HEVT_JunkTreeDecorations', 'Tags = base:ismemento'])
    model('HEVT_JunkTreeDecorations', 'DecoBox', 'JunkDeco')
    item('ChristmasToysSet', ['Weight = 1.0', 'ItemType = base:normal', 'DisplayCategory = Memento', 'Icon = ChristmasOrnament_Red3',
                              'WorldStaticModel = HEVT_ChristmasToysSet', 'Tags = base:ismemento'])
    model('HEVT_ChristmasToysSet', 'DecoBox', 'ChristmasToysSet')
    item('ChristmasTreeTopper', ['Weight = 0.1', 'ItemType = base:normal', 'DisplayCategory = Memento', 'Icon = HEVT_ChristmasTreeTopper',
                                 'WorldStaticModel = HEVT_ToppingStar', 'Tags = base:ismemento'])
    model('HEVT_ToppingStar', 'ToppingStar', 'ToppingStar')
    for t in trees:
        lines = ['Weight = 10.0', 'ItemType = base:moveable', 'DisplayCategory = Furniture', 'WorldObjectSprite = ' + t['sprite'],
                 'Icon = ' + t['icon']]
        if t['lit']:
            lines.append('Tags = CanBeLightened')
        item(t['name'], lines)
    out.append('}')
    p = os.path.join(MEDIA, 'scripts', 'HARMONIE_EVT_xmas_items.txt')
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')

    # Lua look table: LOOKS[variant .. (big and "B" or "")]["g|orn|top"] = sprite
    lua = ['-- HARMONIE - Event Nor Eated: the 72 Christmas tree looks (generated by',
           '-- tools/import_xmas.py from "Christmas Time" -- do not edit by hand).',
           '-- key: variant ("AH" American Holly, "CH" Canadian Hemlock; "B" = the tall',
           '-- tree), then "<garland 0|1>|<ornaments none|toys|balls>|<top none|hat|star>".',
           'HARMONIE_EVT_XmasLooks = {']
    by = {}
    for t in trees:
        by.setdefault(t['var'] + ('B' if t['big'] else ''), []).append(t)
    for k in sorted(by):
        lua.append('    %s = {' % k)
        for t in by[k]:
            lua.append('        ["%d|%s|%s"] = { sprite = "%s", item = "%s.%s" },' % (t['g'], t['orn'], t['top'], t['sprite'], MODULE, t['name']))
        lua.append('    },')
    lua.append('}')
    lua.append('return HARMONIE_EVT_XmasLooks')
    p = os.path.join(MEDIA, 'lua', 'shared', 'HARMONIE_EVT', 'Events', 'EVT_XmasLooks.lua')
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8', newline='\n').write('\n'.join(lua) + '\n')
    json.dump(trees, open(os.path.join(HERE, 'xmas_trees.json'), 'w'), indent=1)
    print('trees %d, icons %d -> %s' % (len(trees), len(icons), MEDIA))


if __name__ == '__main__':
    main(sys.argv[1])
