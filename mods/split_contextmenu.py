#!/usr/bin/env python3
"""Move ContextMenu_* (and UI_ / Tooltip_ / Sandbox_) texts out of IG_UI.json.

The game picks the translation table by the key's PREFIX: getText of a
"ContextMenu_..." key looks only in ContextMenu.json, so a ContextMenu_ key
kept in IG_UI.json shows as its raw key in the right-click menu (owner's
screenshot 2026-12-18: "ContextMenu_LWSV_Look").

    python3 mods/split_contextmenu.py mods/<Mod> [mods/<Mod> ...]

For every language folder of 42/media/lua/shared/Translate it merges the
ContextMenu_ keys into ContextMenu.json (existing keys there kept unless the
IG_UI copy differs -- then IG_UI's wins) and removes them from IG_UI.json.
Text generators that write IG_UI.json call it at their end.
"""
import json, os, sys


# key prefix -> the file the game reads it from
TABLES = {'ContextMenu_': 'ContextMenu.json', 'UI_': 'UI.json', 'Tooltip_': 'Tooltip.json', 'Sandbox_': 'Sandbox.json'}


def split(mod):
    base = os.path.join(mod, '42', 'media', 'lua', 'shared', 'Translate')
    moved = 0
    if not os.path.isdir(base):
        return 0
    for lang in sorted(os.listdir(base)):
        ig = os.path.join(base, lang, 'IG_UI.json')
        if not os.path.isfile(ig):
            continue
        data = json.load(open(ig, encoding='utf-8'))
        changed = False
        for prefix, fname in TABLES.items():
            keys = [k for k in data if k.startswith(prefix)]
            if not keys:
                continue
            cp = os.path.join(base, lang, fname)
            other = json.load(open(cp, encoding='utf-8')) if os.path.isfile(cp) else {}
            for k in keys:
                other[k] = data.pop(k)
            open(cp, 'w', encoding='utf-8').write(json.dumps(other, ensure_ascii=False, indent=4) + '\n')
            moved += len(keys)
            changed = True
            print('%s %s: %d %s key(s) -> %s' % (os.path.basename(mod.rstrip('/')), lang, len(keys), prefix, fname))
        if changed:
            open(ig, 'w', encoding='utf-8').write(json.dumps(data, ensure_ascii=False, indent=4) + '\n')
    return moved


if __name__ == '__main__':
    for m in sys.argv[1:]:
        split(m)
