#!/usr/bin/env python3
"""TWA 1.8.23 (owner 2026-12-24: "sharpness, head and handle are low when the
weapon is made"): every weapon of ours with a head starts with a FULL one.

A head without its own HeadConditionMax takes the weapon's ConditionMax as its
maximum (the game's InventoryItem.getHeadConditionMax), and the highest
possible sharpness is head / head max. ConditionMax was raised over time (tiers,
FoldDamascus) but the HeadCondition line stayed, so a new Damascus Rok Hatchet
had a head of 13 out of 26 and could never be sharper than half.

Each item with a HeadCondition line gets HeadCondition = HeadConditionMax = the
highest of the head it had, its own head max, and (when it had no head max) its
ConditionMax. Values only go up. Safe to run again; run it after
gen_ragnarok.py / gen_new_weapons.py / fix_spears.py.
"""
import glob, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.join(HERE, "..", "42", "media", "scripts")


def num(body, name):
    m = re.search(r"^[ \t]*" + name + r"[ \t]*=[ \t]*(\d+)", body, re.M)
    return int(m.group(1)) if m else None


def blocks(text):
    for m in re.finditer(r"\bitem\s+(\w+)\s*\{", text):
        i, d = m.end(), 1
        while d:
            d += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
        yield m.group(1), m.end(), i - 1


def main():
    n = 0
    for path in sorted(glob.glob(os.path.join(SCRIPTS, "TWA_weapons*.txt"))):
        raw = open(path, "rb").read().decode("utf-8")
        out, pos = [], 0
        for name, i, j in blocks(raw):
            body = raw[i:j]
            head, hmax, cond = num(body, "HeadCondition"), num(body, "HeadConditionMax"), num(body, "ConditionMax") or 10
            if head is None:
                continue
            want = max(head, hmax if hmax is not None else cond)
            if head == want and hmax == want:
                continue
            new = re.sub(r"(^[ \t]*HeadCondition[ \t]*=[ \t]*)\d+", lambda m: m.group(1) + str(want), body, count=1, flags=re.M)
            if hmax is None:
                # the same line again, for the max
                new = re.sub(r"^([ \t]*)HeadCondition([ \t]*=[ \t]*\d+[^\r\n]*)(\r?\n)",
                             lambda m: m.group(0) + m.group(1) + "HeadConditionMax" + m.group(2) + m.group(3), new, count=1, flags=re.M)
            else:
                new = re.sub(r"(^[ \t]*HeadConditionMax[ \t]*=[ \t]*)\d+", lambda m: m.group(1) + str(want), new, count=1, flags=re.M)
            out.append(raw[pos:i]); out.append(new); pos = j
            print("%-22s %-42s condition %3d  head %3d/%s -> %d/%d" % (os.path.basename(path), name, cond, head, hmax if hmax is not None else cond, want, want))
            n += 1
        out.append(raw[pos:])
        if len(out) > 1:
            open(path, "wb").write("".join(out).encode("utf-8"))
    print("heads made full: %d" % n)


if __name__ == "__main__":
    main()
