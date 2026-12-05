#!/usr/bin/env python3
"""HARMONIE - LWS: Frockin -- generated files.

Reads the item scripts and zombie outfits of Frockin Splendor volumes (by
GanydeBielovzki, used with the author's permission; Vol.6 = Workshop
3798149669, mod id "GanydeBielovzki's Frockin Splendor! Vol.6", which needs
"GanydeBielovzki's Frockin Backstage!" = Workshop 3798146388) and writes the
Life With Style fashion pieces made from their clothes. Nothing of Frockin is
copied: our pieces only NAME its ClothingItem and icon textures, which the
game finds because the volume is loaded (require= in mod.info).

    python3 tools/gen_lws_frockin.py "<...>/Frockin Splendor! Vol.6/42/media" [more volumes' media ...]

Owner 2026-12-05: every look is its own piece (Frockin's open / closed, hood
up / down, waist high / low ... variants -- the name says which), a LEFT +
RIGHT pair (tube socks, arm warmers, arm guards) is ONE piece that wears both
(LWS 1.4.0 pair pieces), one add-on for every Frockin volume.

writes
  42/media/scripts/HARMONIE_LWS_frockin_items.txt     items per piece, module HARMONIE_LWS:
        Frk_<Type>             lws:<slot>             (hides the real clothes of the slot)
        Frk_<Type>_Over        lws:<slot>_over        (drawn over them)
        Frk_<Type>_Pair[_Over] lws:<slot>_pair[_over] (a pair's right-hand item)
  42/media/lua/shared/HARMONIELWSFrockin/LWSF_Data.lua  the pieces (LWS.addPieces), every Frockin
        item type (loot / zombies / conversion), the zombie outfits
  42/media/lua/shared/Translate/{EN,TH}/ItemName.json   the pieces' names (TH: tools/frockin_names_th.py)
  FROCKIN_PIECES.txt (mod folder)                       the list for the Discord gacha
  42/poster.png, 42/icon.png, Workshop preview.png
The pieces weigh nothing and protect nothing, like every Life With Style piece.
"""
import collections, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
ROOT = os.path.join(MOD, "42", "media")
MODULE = "HARMONIE_LWS"
PREFIX = "Frk_"
sys.path.insert(0, HERE)
from frockin_names_th import TH, LOOK, STYLE  # noqa: E402

# the slots of Life With Style that may hold a pair (gen_lws.py PAIR_SLOTS)
PAIR_SLOTS = {"legs", "wrist"}

# Frockin body location (lower case) -> our fashion slot (Life With Style SLOTS)
SLOT_OF = {
    # jackets, coats, vests (Frockin's own open / short / long-coat locations too)
    "fcknspldr:jacketshort": "outer", "fcknspldr:jacketopen": "outer", "fcknspldr:bathrobecoat": "outer",
    "base:bathrobe": "outer", "base:jacket": "outer", "base:jackethat": "outer", "base:jacket_down": "outer",
    "base:torsoextravest": "outer",
    # tops (Frockin's knitted tops / bandeaus sit on base:vesttexture; bodysuits on FcknSpldr:KIUA)
    "base:vesttexture": "top", "base:tshirt": "top", "base:tanktop": "top", "base:sweater": "top",
    "base:jersey": "top", "base:shortsleeveshirt": "top", "base:underweartop": "top", "base:sweaterhat": "top",
    "fcknspldr:sweatershort": "top", "fcknspldr:sweaterhatshort": "top", "fcknspldr:kiua": "top",
    # bottoms
    "base:skirt": "bottom", "base:pants": "bottom", "base:shortsshort": "bottom", "base:underwearbottom": "bottom",
    # belts
    "base:belt": "waist", "fcknspldr:belt_low": "waist",
    # legwear: tube socks (pairs), knee braces, rubber tights
    "fcknspldr:leftleg": "legs", "fcknspldr:rightleg": "legs", "base:underwearextra2": "legs",
    # arms: arm warmers and arm guards (pairs), elbow / wrist braces
    "base:leftarm": "wrist", "base:rightarm": "wrist", "base:forearm_left": "wrist", "base:forearm_right": "wrist",
    "fcknspldr:kiu1": "wrist", "fcknspldr:kiuc": "wrist",
    "base:hands": "hands",
}

# Frockin Backstage!'s body locations, hidden by our slots too (LWS.addHides) -- a
# real Frockin item of a volume this add-on does not convert (yet) is not drawn
# under a fashion piece of that slot
HIDES = {
    "outer": ["FcknSpldr:JacketShort", "FcknSpldr:JacketOpen", "FcknSpldr:BathRobeCoat"],
    "top": ["FcknSpldr:SweaterShort", "FcknSpldr:SweaterHatShort"],
    "waist": ["FcknSpldr:Belt_Low"],
    "legs": ["FcknSpldr:LeftLeg", "FcknSpldr:RightLeg"],
}


def read_items(folder):
    items = {}
    for root, _, files in os.walk(folder):
        for f in sorted(files):
            if not f.lower().endswith(".txt"):
                continue
            text = open(os.path.join(root, f), encoding="utf-8-sig", errors="replace").read().replace("\r", "")
            for m in re.finditer(r"\bitem\s+(\w+)\s*\{(.*?)\n\s*\}", text, re.S):
                kv = {}
                for k, v in re.findall(r"^\s*(\w+)\s*=\s*(.*?)\s*,?\s*$", m.group(2), re.M):
                    kv.setdefault(k, v.rstrip(",").strip())
                kv["_file"] = f
                items[m.group(1)] = kv
    return items


def read_outfits(media):
    path = os.path.join(media, "clothing", "clothing.xml")
    if not os.path.exists(path):
        return []
    text = open(path, encoding="utf-8-sig", errors="replace").read()
    out = []
    for n in re.findall(r"<m_Name>\s*([^<\s]+)\s*</m_Name>", text):
        if n not in out:
            out.append(n)
    return out


def icons_of(kv):
    icons = [i.strip() for i in kv.get("IconsForTexture", "").split(";") if i.strip()]
    return icons, (icons[0] if icons else kv.get("Icon", ""))


def options_of(kv):
    return [o.strip() for o in kv.get("ClothingItemExtraOption", "").split(";") if o.strip()]


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote", os.path.relpath(path, MOD))


def build(volumes):
    """volumes: list of media folders -> pieces, every source type, outfits"""
    all_items, outfits = {}, []
    for media in volumes:
        found = read_items(os.path.join(media, "Scripts")) if os.path.isdir(os.path.join(media, "Scripts")) \
            else read_items(os.path.join(media, "scripts"))
        if not found:
            sys.exit("no item scripts in %s" % media)
        for t, kv in found.items():
            kv["_vol"] = media
            all_items[t] = kv
        for o in read_outfits(media):
            if o not in outfits:
                outfits.append(o)
    # Frockin's items are module Base: a name that is ALSO a vanilla item would
    # have its vanilla loot / zombie clothes removed by LWSF_NoDrop -- refuse
    vanilla_index = os.path.join(os.path.dirname(MOD), "_VanillaReference_B42", "items_index.txt")
    if os.path.exists(vanilla_index):
        vanilla = set(re.findall(r"^Base\.(\w+) \|", open(vanilla_index, encoding="utf-8", errors="replace").read(), re.M))
        clash = sorted(t for t in all_items if t in vanilla)
        if clash:
            sys.exit("Frockin types that are also vanilla items (their vanilla loot would be removed): %s" % clash)
        print("checked against %d vanilla items: no Frockin type is a vanilla one" % len(vanilla))
    else:
        print("WARNING: no %s -- Frockin types not checked against vanilla items" % vanilla_index)
    clothes = {t: kv for t, kv in all_items.items()
               if kv.get("ItemType", "").lower() == "base:clothing" and kv.get("ClothingItem")}

    # left + right pairs: <a>_L<b> with <a>_R<b>
    pair_of = {}
    for t in clothes:
        m = re.match(r"^(.*)_L((?:_.*)?)$", t)
        if m and (m.group(1) + "_R" + m.group(2)) in clothes:
            pair_of[t] = m.group(1) + "_R" + m.group(2)
    rights = set(pair_of.values())

    pieces, unmapped, missing_th = [], [], []
    for t, kv in clothes.items():
        if t in rights:
            continue
        slot = SLOT_OF.get(kv.get("BodyLocation", "").lower())
        if not slot:
            unmapped.append((t, kv.get("BodyLocation")))
            continue
        icons, icon = icons_of(kv)
        en = kv.get("DisplayName", t)
        if en not in TH:
            missing_th.append(en)
        p = {"type": t, "id": PREFIX + t, "src": "Base." + t, "slot": slot, "clothing": kv["ClothingItem"],
             "icon": icon, "icons": icons, "en": en, "th": TH.get(en, en), "options": options_of(kv)}
        if t in pair_of:
            r = pair_of[t]
            rkv = clothes[r]
            if slot not in PAIR_SLOTS:
                sys.exit("pair %s / %s is in slot %s, which has no pair location (PAIR_SLOTS)" % (t, r, slot))
            ricons, _ = icons_of(rkv)
            if max(1, len(ricons)) != max(1, len(icons)):
                sys.exit("pair %s / %s: %d and %d colours" % (t, r, len(icons), len(ricons)))
            p["id"] = PREFIX + re.sub(r"_L((?:_.*)?)$", r"\1", t)
            p["pair"] = {"type": r, "src": "Base." + r, "clothing": rkv["ClothingItem"]}
            # the side switch is not a look of a pair
            p["options"] = [o for o in p["options"] if o not in ("Left", "Right", "OtherSide")]
        pieces.append(p)
    if unmapped:
        sys.exit("no slot for: %s -- add them to SLOT_OF" % unmapped)
    if missing_th:
        sys.exit("no Thai name for: %s -- add them to tools/frockin_names_th.py" % sorted(set(missing_th)))

    # the same name for several looks: the look goes in brackets
    by_name = collections.defaultdict(list)
    for p in pieces:
        by_name[p["en"]].append(p)
    for name, group in by_name.items():
        if len(group) < 2:
            continue
        for p in group:
            p["look"] = [LOOK[o] for o in p["options"] if o in LOOK]
        labels = collections.Counter(tuple(x[0] for x in p["look"]) for p in group)
        n = 0
        for p in sorted(group, key=lambda q: q["type"]):
            key = tuple(x[0] for x in p["look"])
            if not key or labels[key] > 1:
                n += 1
                p["look"] = p["look"] + [(STYLE[0] % n, STYLE[1] % n)]
        for p in group:
            p["en"] = "%s (%s)" % (p["en"], ", ".join(x[0] for x in p["look"]))
            p["th"] = "%s (%s)" % (p["th"], ", ".join(x[1] for x in p["look"]))
    names = collections.Counter(p["en"] for p in pieces)
    dup = [n for n, c in names.items() if c > 1]
    if dup:
        sys.exit("two pieces with one name: %s" % dup)
    ids = collections.Counter(p["id"] for p in pieces)
    if any(c > 1 for c in ids.values()):
        sys.exit("two pieces with one id: %s" % [i for i, c in ids.items() if c > 1])
    pieces.sort(key=lambda p: (p["slot"], p["en"]))
    return pieces, sorted(all_items), outfits


def item_block(name, loc, kv_icon, clothing):
    out = ["    item %s" % name, "    {",
           "        DisplayCategory = Fashion,",
           "        ItemType = base:clothing,",
           "        Weight = 0,"]
    out.append(kv_icon)
    out += ["        BodyLocation = %s," % loc,
            "        ClothingItem = %s," % clothing,
            "        CanHaveHoles = false,",
            "        ChanceToFall = 0,",
            "        Insulation = 0,",
            "        WindResistance = 0,",
            "        WaterResistance = 0,",
            "        BiteDefense = 0,",
            "        ScratchDefense = 0,",
            "        BulletDefense = 0,",
            "        RunSpeedModifier = 1.0,",
            "        CombatSpeedModifier = 1.0,",
            "        DiscomfortModifier = 0,",
            "    }", ""]
    return out


def poster(path, size):
    from PIL import Image, ImageDraw, ImageFont
    INK, GOLD, ROSE = (46, 40, 38, 255), (189, 136, 82, 255), (196, 92, 110, 255)

    def font(px):
        for name in ("DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
            try:
                return ImageFont.truetype(name, px)
            except OSError:
                pass
        return ImageFont.load_default()
    w, h = size
    img = Image.new("RGBA", (w, h), (248, 245, 240, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([0, h - h // 4, w, h], fill=(236, 228, 216, 255))
    s = min(w, h) / 128.0 * 0.5
    ox, oy = (w - 128 * s) / 2, h * 0.08

    def Q(pts):
        return [(ox + x * s, oy + y * s) for x, y in pts]
    lw = max(2, int(7 * s))
    # hanger (Life With Style) with a frock coat on it
    d.arc([ox + 54 * s, oy + 16 * s, ox + 74 * s, oy + 36 * s], 180, 90, fill=INK, width=lw)
    d.line(Q([(64, 36), (64, 44)]), fill=INK, width=lw)
    d.line(Q([(64, 44), (16, 86), (112, 86), (64, 44)]), fill=INK, width=lw, joint="curve")
    d.polygon(Q([(30, 88), (98, 88), (110, 150), (64, 140), (18, 150)]), fill=ROSE)
    d.polygon(Q([(52, 88), (76, 88), (64, 120)]), fill=(248, 245, 240, 255))
    for y in (100, 112, 124):
        d.ellipse(Q([(61, y), (67, y + 6)]), fill=GOLD)
    if h >= 128:
        f1, f2, f3 = font(max(12, h // 11)), font(max(10, h // 17)), font(max(9, h // 22))
        t2, t1, t3 = "HARMONIE - Life With Style", "Frockin", "Frockin Splendor fashion pieces"
        d.text(((w - d.textlength(t2, font=f2)) / 2, h * 0.66), t2, fill=GOLD, font=f2)
        d.text(((w - d.textlength(t1, font=f1)) / 2, h * 0.75), t1, fill=INK, font=f1)
        d.text(((w - d.textlength(t3, font=f3)) / 2, h * 0.88), t3, fill=INK, font=f3)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", os.path.relpath(path, os.path.dirname(MOD)))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    volumes = sys.argv[1:]
    pieces, all_types, outfits = build(volumes)

    # item scripts
    out = ["/* GENERATED by tools/gen_lws_frockin.py -- do not edit. */",
           "/* HARMONIE - LWS: Frockin. Life With Style fashion pieces made from the clothes of Frockin Splendor",
           "   (GanydeBielovzki, used with permission; the volumes are required). They name its ClothingItem and",
           "   icons only; weigh nothing, warm nothing, protect nothing, change no speed (LWS.plainClothes). */",
           "module %s" % MODULE, "{", "    imports", "    {", "        Base", "    }", ""]
    for p in pieces:
        icon = ("        IconsForTexture = %s," % ";".join(p["icons"])) if len(p["icons"]) > 1 else ("        Icon = %s," % p["icon"])
        out += item_block(p["id"], "lws:%s" % p["slot"], icon, p["clothing"])
        out += item_block(p["id"] + "_Over", "lws:%s_over" % p["slot"], icon, p["clothing"])
        if p.get("pair"):
            out += item_block(p["id"] + "_Pair", "lws:%s_pair" % p["slot"], icon, p["pair"]["clothing"])
            out += item_block(p["id"] + "_Pair_Over", "lws:%s_pair_over" % p["slot"], icon, p["pair"]["clothing"])
    out.append("}")
    write(os.path.join(ROOT, "scripts", "HARMONIE_LWS_frockin_items.txt"), "\n".join(out) + "\n")

    # Lua data
    lua = ["-- GENERATED by tools/gen_lws_frockin.py -- do not edit.",
           "-- HARMONIE - LWS: Frockin: the fashion pieces made from Frockin Splendor's clothes, every",
           "-- Frockin item type (module Base -- clothes and loot boxes: loot, zombies, conversion), the",
           "-- zombie outfits of the volumes, and the Frockin Backstage! body locations our slots hide.",
           "require \"HARMONIELifeWithStyle/LWS_Core\"",
           "LWSF = LWSF or {}",
           "LWSF.PIECES = {"]
    for p in pieces:
        icons = ", ".join(lua_str(i) for i in p["icons"])
        extra = ""
        if p.get("pair"):
            extra = ", pair = true, src2 = %s" % lua_str(p["pair"]["src"])
        lua.append("    { id = %s, slot = %s, icon = %s, icons = { %s }, tex = %d, src = %s%s }," % (
            lua_str(p["id"]), lua_str(p["slot"]), lua_str(p["icon"]), icons, max(1, len(p["icons"])),
            lua_str(p["src"]), extra))
    lua.append("}")
    lua.append("-- every item type of the volumes (no module: Frockin's loot lists name some without \"Base.\")")
    lua.append("LWSF.TYPES = {")
    for i in range(0, len(all_types), 6):
        lua.append("    " + " ".join(lua_str(t) + "," for t in all_types[i:i + 6]))
    lua.append("}")
    lua.append("LWSF.TYPE = {}")
    lua.append("for _, t in ipairs(LWSF.TYPES) do LWSF.TYPE[t] = true end")
    lua.append("-- zombie outfits (media/clothing/clothing.xml of the volumes)")
    lua.append("LWSF.OUTFITS = { %s }" % ", ".join(lua_str(o) for o in outfits))
    lua.append("LWSF.OUTFIT = {}")
    lua.append("for _, o in ipairs(LWSF.OUTFITS) do LWSF.OUTFIT[o] = true end")
    lua.append("-- Frockin Backstage! body locations each slot hides too (LWS 1.4.0 LWS.addHides)")
    lua.append("LWSF.HIDES = {")
    for slot, locs in HIDES.items():
        lua.append("    %s = { %s }," % (slot, ", ".join(lua_str(l) for l in locs)))
    lua.append("}")
    lua.append("if LWS and LWS.addPieces then")
    lua.append("    LWS.addPieces(LWSF.PIECES, \"HARMONIE_LWS_Frockin\")")
    lua.append("    -- a pair piece is made from two Frockin items: the right-hand one maps to it too")
    lua.append("    for _, c in ipairs(LWSF.PIECES) do")
    lua.append("        if c.src2 and LWS.PIECE_BY_SRC and LWS.PIECE and LWS.PIECE[c.id] == c then LWS.PIECE_BY_SRC[c.src2] = c.id end")
    lua.append("    end")
    lua.append("end")
    write(os.path.join(ROOT, "lua", "shared", "HARMONIELWSFrockin", "LWSF_Data.lua"), "\n".join(lua) + "\n")

    for lang, key in (("EN", "en"), ("TH", "th")):
        n = {}
        for p in pieces:
            for suffix in ("", "_Over") + (("_Pair", "_Pair_Over") if p.get("pair") else ()):
                n["%s.%s%s" % (MODULE, p["id"], suffix)] = p[key]
        write(os.path.join(ROOT, "lua", "shared", "Translate", lang, "ItemName.json"),
              json.dumps(n, indent=4, ensure_ascii=False) + "\n")

    rows = ["# HARMONIE - LWS: Frockin -- fashion pieces for the Discord gacha (GENERATED by tools/gen_lws_frockin.py)",
            "# inbox line: <roll id> TAB <username> TAB piece TAB <piece id or Frockin type>[#colour 1..N]",
            "# piece id\tFrockin type\tslot\tcolours\tpair\tEnglish\tThai"]
    for p in pieces:
        rows.append("\t".join([p["id"], p["src"], p["slot"], str(max(1, len(p["icons"]))),
                               p["pair"]["src"] if p.get("pair") else "-", p["en"], p["th"]]))
    write(os.path.join(MOD, "FROCKIN_PIECES.txt"), "\n".join(rows) + "\n")

    poster(os.path.join(MOD, "42", "poster.png"), (512, 512))
    poster(os.path.join(MOD, "42", "icon.png"), (64, 64))
    ws = os.path.join(os.path.dirname(os.path.dirname(MOD)), "Workshop", "HARMONIE - LWS Frockin", "preview.png")
    poster(ws, (512, 512))

    slots = collections.Counter(p["slot"] for p in pieces)
    print("pieces:", len(pieces), "pairs:", sum(1 for p in pieces if p.get("pair")),
          "colours:", sum(max(1, len(p["icons"])) for p in pieces), "item types:", len(all_types),
          "outfits:", len(outfits), "by slot:", dict(slots))


if __name__ == "__main__":
    main()
