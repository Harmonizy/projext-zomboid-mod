#!/usr/bin/env python3
"""TWA 1.8.2 (owner 2026-12-04: "หอกพังง่ายเกินไป อยากให้เท่าคนอื่นๆใน tier
เดียวกัน"): every spear TWA makes lasts like the other weapons of its tier.

The other weapons' typical durability (median of every non-spear weapon
recipe, by tier -- SPEAR_FLOOR in gen_new_weapons.py) is a floor for each
spear: ConditionMax and ConditionLowerChanceOneIn (the wear 1:N) are raised to
it, never lowered; a spear with a head (HeadCondition, which broke long before
the rest: 10 on every spear) gets a head as strong as its ConditionMax. The
FoldDamascus line stays: a non-Damascus spear never goes above 25.

It changes (rerunning is safe -- values only go up to the floor):
  * our spear item scripts (TWA_weapons_spears / MWP1 / MWP2 / r23; the Rok
    spears are done by gen_ragnarok.py with the same floor);
  * RecipeData: each spear's Stats (conditionMax / conditionLowerChanceOneIn)
    and its Toughness / Wear Resistance steps (rules F / G of the rules
    engine), vanilla spears included;
  * lua/shared/HARMONIE_TWA_SpearData.lua: the table for every spear, read by
    HARMONIE_TWA_SpearDurability.lua -- the vanilla ones get their script
    fields by DoParam at boot, and a spear made before (any of them) is raised
    when it is equipped.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_new_weapons as G

MEDIA = os.path.join(HERE, "..", "42", "media")
MOD = "HARMONIE_TheWayToAttack"
FILES = ["TWA_weapons_spears.txt", "TWA_weapons_MWP1.txt", "TWA_weapons_MWP2.txt", "TWA_weapons_r23.txt"]
TOUGH = ["WrapCloth", "WrapLeather", "StringSinew", "WeaveWire", "FoldDamascus"]
WEAR = ["CoatMud", "CoatWax", "FireTreat", "SurfaceCoating"]


def tough_step(cond):
    if cond > G.FOLD_LINE: return "FoldDamascus"
    if cond > 20: return "WeaveWire"
    if cond > 15: return "StringSinew"
    if cond > 10: return "WrapLeather"
    if cond > 5: return "WrapCloth"
    return None


def wear_step(lower):
    if lower > 40: return "SurfaceCoating"
    if lower > 30: return "FireTreat"
    if lower > 20: return "CoatWax"
    if lower > 10: return "CoatMud"
    return None


def target(tier, cond, lower, damascus):
    fc, fl = G.SPEAR_FLOOR.get(tier, (0, 0))
    nc = max(cond, fc)
    if not damascus and cond <= G.FOLD_LINE:
        nc = min(nc, G.FOLD_LINE)   # never over the FoldDamascus line
    return nc, max(lower, fl)


def blocks(text):
    for m in re.finditer(r'\bitem\s+(\w+)\s*\{', text):
        i, d = m.end(), 1
        while d:
            d += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
        yield m.group(1), m.end(), i - 1


def setf(body, name, value):
    pat = re.compile(r'(\b' + name + r'(\s*)=(\s*))([^,\n]+)')
    if not pat.search(body):
        return body, False
    return pat.sub(lambda m: m.group(1) + str(value), body, count=1), True


def main():
    rp = os.path.join(MEDIA, "lua", "shared", "HARMONIE_TWA_RecipeData.lua")
    rd = open(rp, encoding="utf-8").read()
    recipes = {}
    for m in re.finditer(r'\{ id = "([^"]+)", result = "([^"]+)"[^\n]*?category = "([^"]+)", procedures = \{ ([^}]*) \} \}', rd):
        recipes[m.group(2)] = (m.group(1), m.group(3))
    spears = [r for r, (_, c) in recipes.items() if c == "Spear"]
    table, changed = {}, []
    for full in spears:
        key = '    ["%s"] = {' % full
        if key not in rd:
            continue
        a = rd.index(key); b = rd.index("\n", a); line = rd[a:b]
        tier = int(re.search(r"tier = (\d+)", line).group(1))
        cond = int(re.search(r"conditionMax = (\d+)", line).group(1))
        lower = int(re.search(r"conditionLowerChanceOneIn = (\d+)", line).group(1))
        dam = "amascus" in full.lower()
        nc, nl = target(tier, cond, lower, dam)
        table[full] = (nc, nl)
        if (nc, nl) != (cond, lower):
            nline = re.sub(r"conditionMax = \d+", "conditionMax = %d" % nc, line)
            nline = re.sub(r"conditionLowerChanceOneIn = \d+", "conditionLowerChanceOneIn = %d" % nl, nline)
            rd = rd[:a] + nline + rd[b:]
            changed.append((full, tier, cond, nc, lower, nl))
        # the recipe's Toughness / Wear steps follow the stats
        rid = recipes[full][0]
        ra = rd.index('{ id = "%s"' % rid); rb = rd.index("\n", ra); rline = rd[ra:rb]
        pm = re.search(r"procedures = \{ ([^}]*) \}", rline)
        procs = [p.strip().strip('"') for p in pm.group(1).split(",") if p.strip()]
        keep = [p for p in procs if p not in TOUGH and p not in WEAR]
        new = keep + [p for p in (tough_step(nc), wear_step(nl)) if p]
        if new != procs:
            rline2 = rline[:pm.start(1)] + ", ".join('"%s"' % p for p in new) + rline[pm.end(1):]
            rd = rd[:ra] + rline2 + rd[rb:]
    open(rp, "w", encoding="utf-8").write(rd)

    # our scripts (Rok: gen_ragnarok.py)
    nscript = 0
    for f in FILES:
        p = os.path.join(MEDIA, "scripts", f)
        s = open(p, encoding="utf-8", errors="replace").read()
        out, pos = [], 0
        for name, i, j in blocks(s):
            full = "%s.%s" % (MOD, name)
            if full not in table:
                continue
            nc, nl = table[full]
            body = s[i:j]
            body, _ = setf(body, "ConditionMax", nc)
            body, _ = setf(body, "ConditionLowerChanceOneIn", nl)
            body, h1 = setf(body, "HeadCondition", nc)
            body, h2 = setf(body, "HeadConditionMax", nc)
            out.append(s[pos:i]); out.append(body); pos = j
            nscript += 1
        out.append(s[pos:])
        open(p, "w", encoding="utf-8").write("".join(out))

    # the Lua table (vanilla DoParam + old items raised on equip)
    lua = ["-- GENERATED by tools/fix_spears.py -- do not edit. TWA 1.8.2 (owner 2026-12-04:",
           "-- \"spears break too easily -- like the others of their tier\"): each spear's floor",
           "-- { ConditionMax, ConditionLowerChanceOneIn } (the other weapons' median of its tier).",
           "TWASpearDurability = TWASpearDurability or {}",
           "TWASpearDurability.T = {"]
    for full in sorted(table):
        lua.append('    ["%s"] = { %d, %d },' % (full, table[full][0], table[full][1]))
    lua.append("}")
    lp = os.path.join(MEDIA, "lua", "shared", "HARMONIE_TWA_SpearData.lua")
    open(lp, "w", encoding="utf-8").write("\n".join(lua) + "\n")
    for c in changed:
        print("%-55s tier %d  cond %2d -> %2d  1:%2d -> 1:%2d" % c)
    print("spears %d, raised %d, our scripts %d" % (len(table), len(changed), nscript))


if __name__ == "__main__":
    main()
