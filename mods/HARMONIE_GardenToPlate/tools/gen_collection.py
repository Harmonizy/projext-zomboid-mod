#!/usr/bin/env python3
"""GTP Survivor Collection tab: build the collection categories from the
vanilla B42 reference lists (mods/_VanillaReference_B42) -> COL_Data.lua.
Rerun after a game update (the reference is rebuilt with build_index.py).
A slot = one kind of item; Left / Right variants of a watch or a piece of
jewellery share one slot (either hand fills it)."""
import os, re
HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.join(HERE, '..', '..', '_VanillaReference_B42')
OUT = os.path.join(HERE, '..', '42', 'media', 'lua', 'shared', 'HARMONIEGardenToPlate', 'Collection', 'COL_Data.lua')

items = {}
for line in open(os.path.join(REF, 'items_index.txt'), encoding='utf-8'):
    if line.startswith('#'): continue
    p = [x.strip() for x in line.split(' | ')]
    if len(p) < 4: continue
    items[p[0]] = {'name': p[1], 'cat': p[3]}
food = {}
for line in open(os.path.join(REF, 'food_index.txt'), encoding='utf-8'):
    if line.startswith('#'): continue
    p = [x.strip() for x in line.split(' | ')]
    if len(p) < 13: continue
    food[p[0]] = p[12].replace('FoodType=', '')
tags = {}
cur = None
for line in open(os.path.join(REF, 'tags_index.txt'), encoding='utf-8'):
    m = re.match(r'^\[(.+?)\]', line)
    if m: cur = m.group(1); tags[cur] = []; continue
    if line.startswith('  ') and cur: tags[cur].append(line.strip())

def short(t): return t.split('.', 1)[1]
COOKED = re.compile(r'(Poached|Cooked|Boiled|Fried|Scrambled|Omelette|Dried|Seasoning_|Seed|Canned|Open|Rotten|Burnt|Bag)')

def cat_insects():
    return [t for t, ft in food.items() if ft == 'Insect']
def cat_fish():
    return list(tags.get('base:uncutfish', []))
def cat_animal():
    out = [t for t, d in items.items() if d['cat'] == 'AnimalPart' and not re.search(r'(Head|Skull|Brain)', t)]
    out += [t for t, ft in food.items() if ft == 'Egg' and not COOKED.search(t)]
    out += [t for t in ('Base.Wool', 'Base.WoolRaw', 'Base.Leather', 'Base.Milk', 'Base.Honey', 'Base.Beeswax') if t in items]
    return out
def cat_skulls():
    return [t for t, d in items.items() if d['cat'] == 'AnimalPart' and 'Skull' in t]
def cat_herbs():
    out = [t for t, ft in food.items() if ft == 'Herb' and not COOKED.search(t)
           and t not in ('Base.Cinnamon', 'Base.Garlic', 'Base.GreenOnions')]
    out += [t for t in ('Base.Plantain', 'Base.Comfrey', 'Base.Ginseng') if t in items]
    return out
def cat_wild():
    return [t for t, ft in food.items() if ft in ('Mushroom', 'Berry') and not COOKED.search(t)] + \
           [t for t in ('Base.Acorn', 'Base.Pinecone') if t in items]
def cat_ground():
    return [t for t in ('Base.Stone2', 'Base.SharpedStone', 'Base.FlintNodule', 'Base.Twigs', 'Base.TreeBranch2',
                        'Base.Clay', 'Base.Log', 'Base.Charcoal', 'Base.Limestone') if t in items] + list(tags.get('base:stone', []))
def cat_toys():
    pat = re.compile(r'^Base\.(Dice(_\w+)?|Doll|Crayons|CatToy|Rubberducky|ToyCar\w*|Yoyo|Kazoo|Marbles?|PlayingCards?\w*|CardDeck|Frisbee|Jacks|ToyRobot|Rubiks\w*|ActionFigure\w*|Kite)$')
    return [t for t in items if pat.match(t)]
PLUSH_CATS = {'Teddy Bear', 'Fox', 'Bunny', 'Duck', 'Bug', 'Raccoon', 'Frog', 'Squirrel', 'Spider', 'Mole', 'Hedgehog',
              'Goblin', 'Dog', 'Beaver', 'Bear', 'Badger'}
def cat_plush():
    return [t for t, d in items.items() if d['cat'] in PLUSH_CATS and not re.search(r'(KeyRing_|Specimen_|Rubberducky|CookieJar|PotScrubber)', t)]
def cat_keyrings():
    return [t for t, d in items.items() if t.startswith('Base.KeyRing_') and d['cat'] != 'Container']
def cat_junk():
    return [t for t, d in items.items() if d['cat'] == 'Junk' and not t.startswith('Base.Dice')]
def cat_watches():
    return [t for t in items if re.match(r'^Base\.(WristWatch_|PocketWatch)', t)]
def cat_jewelry():
    return [t for t in items if re.match(r'^Base\.(Necklace_|Ring_|NoseRing|NoseStud|Earring|BellyButton|Bracelet_)', t)]
def cat_underwear():
    return [t for t in items if re.match(r'^Base\.(Boxers_|Bra_|Briefs_|Underpants_|FrillyUnderpants_|Corset|Garter$|Stockings)', t)]

CATS = [
    ('insects', 'bug', cat_insects), ('fish', 'fish', cat_fish), ('animal', 'feather', cat_animal),
    ('skulls', 'skull', cat_skulls), ('herbs', 'leaf', cat_herbs), ('wild', 'berry', cat_wild),
    ('ground', 'stone', cat_ground), ('toys', 'dice', cat_toys), ('plush', 'bear', cat_plush),
    ('keyrings', 'key', cat_keyrings), ('junk', 'box', cat_junk), ('watches', 'watch', cat_watches),
    ('jewelry', 'gem', cat_jewelry), ('underwear', 'heart', cat_underwear),
]
GROUP = {'insects': 'nature', 'fish': 'nature', 'animal': 'nature', 'skulls': 'nature', 'herbs': 'forage', 'wild': 'forage',
         'ground': 'forage', 'toys': 'keepsake', 'plush': 'keepsake', 'keyrings': 'keepsake', 'junk': 'keepsake',
         'watches': 'wear', 'jewelry': 'wear', 'underwear': 'wear'}

def slot_key(t):
    return t.replace('_Right', '_Left').replace('Right', 'Left') if re.search(r'(WristWatch_|Bracelet_|Earring|Ring_)', t) else t

out = ['-- GENERATED by tools/gen_collection.py from mods/_VanillaReference_B42 -- do not edit by hand',
       'HARMONIE_COL = HARMONIE_COL or {}', 'HARMONIE_COL.DATA = {']
total = 0
seen_types = set()
for cid, icon, fn in CATS:
    slots = {}
    names = {}
    for t in sorted(set(fn())):
        if t not in items or t in seen_types: continue
        k = slot_key(t)
        nm = items[t]['name'] or short(t)
        # the same English name twice (Slug / Slug2): one slot, both fill it
        if k == t and nm in names and not re.search(r'(WristWatch_|Bracelet_|Earring|Ring_)', t):
            k = names[nm]
        names.setdefault(nm, k)
        slots.setdefault(k, []).append(t)
        seen_types.add(t)
    if not slots: continue
    out.append('    { id = "%s", icon = "%s", group = "%s", slots = {' % (cid, icon, GROUP[cid]))
    for k in sorted(slots, key=lambda k: (items.get(k, {}).get('name') or k)):
        alts = [a for a in slots[k] if a != k]
        out.append('        { key = "%s"%s },' % (k, (', alt = { ' + ', '.join('"%s"' % a for a in alts) + ' }') if alts else ''))
    out.append('    } },')
    total += len(slots)
    print('%-10s %3d slots' % (cid, len(slots)))
out.append('}')
out.append('HARMONIE_COL.DATA_SLOTS = %d' % total)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('total', total, '->', OUT)
