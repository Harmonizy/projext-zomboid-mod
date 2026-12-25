#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: which recipes of the game belong to which work.

    python3 mods/HARMONIE_RockNRole/tools/recipes_rnr.py

Reads mods/_VanillaReference_B42/craftrecipes_index.txt (names only) and writes
42/media/lua/shared/HARMONIE_RNR/RNR_Recipes.lua. Run it after a game update.
"""
import os, re
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', '_VanillaReference_B42', 'craftrecipes_index.txt')
OUT = os.path.join(HERE, '..', '42', 'media', 'lua', 'shared', 'HARMONIE_RNR', 'RNR_Recipes.lua')
TOOLS = ('hammer', 'saw', 'screwdriver', 'wrench', 'pliers')
sets = {k: [] for k in ('pottery', 'mortar', 'tools', 'fuel', 'metal', 'electro', 'fix')}
need = {}
for b in open(SRC, encoding='utf-8').read().split('\n\n'):
    m = re.match(r'\s*([A-Za-z0-9_]+)\s+\[', b)
    if not m:
        continue
    name = m.group(1)
    c = re.search(r'category=([A-Za-z]+)', b)
    cat = c.group(1) if c else ''
    ins = [x for x in b.split('\n') if x.strip().startswith('in ')]
    put = lambda k: sets[k].append(name)
    if cat == 'Pottery': put('pottery')
    if re.match(r'MakeBucketOf(Clay|Conc|Plas)', name): put('mortar')
    if cat in ('Tools', 'Knapping') or name in ('AssembleShortImplement', 'AssembleLongImplement', 'AssembleLongerImplement', 'AssembleBlade', 'MakeCrudeKnife', 'MakeCrudeStoneAxe', 'MakeLargeStoneAxe', 'MakeStoneHammer', 'MakeStoneMaul', 'CarveFleshingTool', 'CarveClaySculptingTool', 'CarveKnappingTools', 'CarveKnittingNeedles', 'CarveTrowel', 'MakeCrudeWoodenTongs', 'MakeBoneAwl', 'MakeBoneSewingNeedle', 'MakeScrewdriver'): put('tools')
    if any('base:charcoal' in x for x in ins): put('fuel')
    if cat in ('Tools', 'Blade') or cat in ('Blacksmithing', 'Weaponry', 'Armor') and name.lower().startswith('forge'): put('metal')
    if name.startswith('Dismantle') and cat == 'Electrical': put('electro')
    if name.startswith('FixWith') or name == 'FixSaw': put('fix')
    t = [k for k in TOOLS if any('mode:keep' in x and re.search(r'base:%s\b' % k, x) for x in ins)]
    if t: need[name] = t
L = ['-- made by tools/recipes_rnr.py from the names in _VanillaReference_B42 -- do not edit',
     'require "HARMONIE_RNR/RNR_Core"', 'local K = HARMONIE_RNR', 'K.RECIPES = {}', 'local function set(s) local t = {}; for w in s:gmatch("%S+") do t[w] = true end return t end']
for k, v in sets.items():
    L.append('K.RECIPES.%s = set("%s")' % (k, ' '.join(sorted(set(v)))))
L.append('-- the basic tools a recipe asks for (kept, not used up)')
L.append('K.RECIPE_TOOLS = {')
for k in sorted(need): L.append('    %s = { %s },' % (k, ', '.join('"%s"' % x for x in need[k])))
L += ['}', '', 'return K.RECIPES', '']
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(L))
print({k: len(set(v)) for k, v in sets.items()}, len(need))
