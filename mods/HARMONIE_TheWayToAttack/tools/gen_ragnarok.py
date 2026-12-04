#!/usr/bin/env python3
"""TWA 1.8.0 (owner 2026-12-04): "Ragnarok Weapons" (Workshop 3845934624, by
Fen -- the owner says reuse was allowed) brought into TWA: its models, icons,
sounds, stats and features. Its weapons are made ONLY by TWA's own crafting:
no loot, no vanilla forge recipes, no Smithing Manual.

Usage: python3 tools/gen_ragnarok.py <path to RagnarokWeapons/42/media>

What it writes (rerunning replaces all of it):
  * models_X/weapons/TWA_Rok/*.x and textures/weapons/TWA_Rok/*.png (model
    skins) -- copied as they are;
  * textures/Item_TWA_Rok*.png -- the icons, renamed;
  * scripts/TWA_models_Rok.txt (module Base, models TWA_Rok_*),
    scripts/TWA_sounds_Rok.txt (module Base, sounds TWARok*, the game's own
    FMOD events), scripts/TWA_weapons_Rok.txt (module HARMONIE_TheWayToAttack,
    items TWA_Rok*), scripts/TWA_repair_Rok.txt (the weld repair recipes --
    repair only, they make nothing);
  * RecipeData: 27 recipes + Stats between the "Ragnarok weapons" markers.
    A plain weapon starts from a Material Lump; a Damascus weapon starts from
    its plain weapon (the original "fold Damascus" step). base2 = the tier's
    Material Bar. Procedures by the rules engine (gen_new_weapons.procedures).
  * Translate EN/TH Tooltip.json, Recipes.json (the repair recipes) and TH
    ItemName.json (EN names are the scripts' DisplayName, like every TWA item).

Stats are the original mod's, except the two katanas (owner: "Legendary
cap"): 8 / 8.8 damage x speed 1.2 = DPS 9.6 / 10.56 (above the vanilla
Katana) -> 4.67 / 5.0 = DPS 5.6 / 6.0, the top of Legendary.
Item keys are clearer than the original's: the plain weapon is TWA_RokX and
the Damascus one TWA_RokXDamascus (the original called the Damascus knife /
bowie / katana RokKnife and the plain ones RokKnifeSteel).
"""
import json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_new_weapons as G  # procedures(), replace_block(), fmt()

MEDIA = os.path.join(HERE, "..", "42", "media")
MOD = "HARMONIE_TheWayToAttack"

# original item key -> our key (TWA_ is added in front)
KEYS = {
    "RokKnifeSteel": "RokKnife", "RokKnife": "RokKnifeDamascus",
    "RokBowieSteel": "RokBowie", "RokBowie": "RokBowieDamascus",
    "RokKatanaSteel": "RokKatana", "RokKatana": "RokKatanaDamascus",
}
for k in ("Hatchet", "FrostAxe", "WarAxe", "Sword", "Longsword", "Spear", "Poleaxe", "Kukri"):
    KEYS["Rok" + k] = "Rok" + k
    KEYS["Rok" + k + "Damascus"] = "Rok" + k + "Damascus"
for k in ("Breaker", "SmithingHammer", "Mace", "SpikedClub", "Halligan"):
    KEYS["Rok" + k] = "Rok" + k

# our key -> (English name, Thai name)
NAMES = {
    "RokKnife": ("Rok Knife", "มีดร็อก"),
    "RokBowie": ("Rok Bowie", "มีดโบวี่ร็อก"),
    "RokHatchet": ("Rok Hatchet", "ขวานมือร็อก"),
    "RokFrostAxe": ("Rok Frost Axe", "ขวานรูนน้ำแข็งร็อก"),
    "RokWarAxe": ("Rok War Axe", "ขวานศึกร็อก"),
    "RokBreaker": ("Rok Breaker", "ค้อนขวานทลายร็อก"),
    "RokSmithingHammer": ("Rok Smithing Hammer", "ค้อนตีเหล็กร็อก"),
    "RokMace": ("Rok Mace", "กระบองครีบร็อก"),
    "RokSpikedClub": ("Rok Spiked Club", "กระบองหนามร็อก"),
    "RokSpear": ("Rok Spear", "หอกร็อก"),
    "RokPoleaxe": ("Rok Poleaxe", "ง้าวขวานร็อก"),
    "RokSword": ("Rok Sword", "ดาบร็อก"),
    "RokLongsword": ("Rok Longsword", "ดาบยาวร็อก"),
    "RokKatana": ("Rok Katana", "คาตานะร็อก"),
    "RokKukri": ("Rok Kukri", "มีดคุกรีร็อก"),
    "RokHalligan": ("Rok Halligan", "ชะแลงฮัลลิแกนร็อก"),
}
for k in list(NAMES):
    if k not in ("RokBreaker", "RokSmithingHammer", "RokMace", "RokSpikedClub", "RokHalligan"):
        en, th = NAMES[k]
        NAMES[k + "Damascus"] = ("Damascus " + en, th + "ดามัสกัส")

DAMASCUS_TH = " เหล็กดามัสกัสพับซ้อน: คมกว่ารุ่นธรรมดา และรักษาความคมกับสภาพได้นานราวสองเท่า"
DAMASCUS_EN = " Folded Damascus steel: sharper than the regular version, and it holds its edge and condition about twice as long."
# our key (plain) -> (English tooltip, Thai tooltip)
TIPS = {
    "RokKnife": ("A forged steel hunting knife with a gut hook. Butchers, skins and counts as a sharp knife.",
                 "มีดล่าสัตว์เหล็กกล้าตีขึ้นรูป มีขอเกี่ยวผ่าท้อง ใช้ชำแหละ ถลกหนัง และนับเป็นมีดคม"),
    "RokBowie": ("A big forged steel Bowie with a clipped point and an S-guard. Counts as a sharp knife.",
                 "มีดโบวี่เหล็กกล้าเล่มใหญ่ ปลายตัดเฉียง กันมือรูปตัว S นับเป็นมีดคม"),
    "RokHatchet": ("A bearded Viking hatchet. Chops trees and butchers like a hand axe.",
                   "ขวานมือไวกิ้งใบมีดเครา ตัดต้นไม้และชำแหละได้เหมือนขวานมือ"),
    "RokFrostAxe": ("A one-handed rune axe with a back spike. Chops trees.",
                    "ขวานรูนมือเดียว มีหนามด้านหลัง ตัดต้นไม้ได้"),
    "RokWarAxe": ("A two-handed double-bitted war axe. Chops trees.",
                  "ขวานศึกสองมือใบมีดสองด้าน ตัดต้นไม้ได้"),
    "RokBreaker": ("A two-handed hammer-axe. Works as a sledgehammer and chops trees.",
                   "ค้อนขวานสองมือ ใช้แทนค้อนปอนด์ได้ และตัดต้นไม้ได้"),
    "RokSmithingHammer": ("A rune-forged smithing hammer. Counts as a smithing and ball-peen hammer at the anvil.",
                          "ค้อนตีเหล็กสลักรูน ใช้เป็นค้อนตีเหล็กและค้อนหัวกลมที่ทั่งได้"),
    "RokMace": ("A flanged mace with sharpened flanges.", "กระบองหัวครีบ ครีบลับคม"),
    "RokSpikedClub": ("A two-handed iron-bound club studded with spikes.", "กระบองสองมือรัดเหล็ก ปักหนามรอบหัว"),
    "RokSpear": ("A long spear with a leaf blade. Can be used for spear fishing.",
                 "หอกยาวใบมีดรูปใบไม้ ใช้แทงปลาได้"),
    "RokPoleaxe": ("A spear-length poleaxe: a diamond point, a crescent axe blade and a back blade. Fights with the Spear skill.",
                   "ง้าวขวานยาวเท่าหอก: ปลายแหลมทรงเพชร ใบขวานเสี้ยวจันทร์ และใบมีดด้านหลัง ใช้ทักษะหอก"),
    "RokSword": ("A one-handed Viking sword with a fullered blade.", "ดาบไวกิ้งมือเดียว ใบดาบมีร่องเลือด"),
    "RokLongsword": ("A two-handed longsword with a long fullered blade.", "ดาบยาวสองมือ ใบดาบยาวมีร่องเลือด"),
    "RokKatana": ("The Ragnarok showpiece: a katana carried in the jaws of a wolf.",
                  "ชิ้นเอกของแร็กนาร็อก: คาตานะที่ด้ามคาบอยู่ในปากหมาป่า"),
    "RokKukri": ("A heavy kukri machete. Cuts plants and counts as a sharp knife.",
                 "มีดคุกรีหนัก ตัดพืชได้ และนับเป็นมีดคม"),
    "RokHalligan": ("A forcible-entry bar with a fork, adze and pick. Works as a crowbar: pries doors and windows and pulls barricades.",
                    "ชะแลงเจาะทางเข้า มีง่าม ใบสกัด และปลายแหลม ใช้แทนชะแลง: งัดประตูหน้าต่างและรื้อสิ่งกีดขวางได้"),
}
REPAIR_TIP = {
    "en": "Restores 25 percent of max condition at Welding 3, plus 3 percent per level above that (up to 40 percent). Each earlier repair lowers the amount by 10 percent. Steel pieces and quarter steel rods repair 50 percent more than scrap metal, and each earlier repair lowers the amount by only 5 percent.",
    "th": "คืนสภาพ 25 เปอร์เซ็นต์ของสภาพสูงสุดที่การเชื่อมโลหะ 3 บวก 3 เปอร์เซ็นต์ต่อเลเวลที่เกิน (สูงสุด 40 เปอร์เซ็นต์) ซ่อมครั้งก่อน ๆ แต่ละครั้งลดลง 10 เปอร์เซ็นต์ ชิ้นเหล็กกล้าและแท่งเหล็กกล้าสั้นซ่อมได้มากกว่าเศษโลหะ 50 เปอร์เซ็นต์ และซ่อมครั้งก่อน ๆ ลดลงเพียง 5 เปอร์เซ็นต์",
}
REPAIR_TIP_D = {
    "en": REPAIR_TIP["en"].replace("25 percent", "20 percent").replace("Welding 3", "Welding 5").replace("40 percent", "35 percent"),
    "th": REPAIR_TIP["th"].replace("25 เปอร์เซ็นต์", "20 เปอร์เซ็นต์").replace("การเชื่อมโลหะ 3", "การเชื่อมโลหะ 5").replace("สูงสุด 40", "สูงสุด 35"),
}
REPAIR_NAMES = {
    "Small": ("Weld Repair Rok Weapon (Small)", "เชื่อมซ่อมอาวุธร็อก (เล็ก)"),
    "Medium": ("Weld Repair Rok Weapon (Medium)", "เชื่อมซ่อมอาวุธร็อก (กลาง)"),
    "Large": ("Weld Repair Rok Weapon (Large)", "เชื่อมซ่อมอาวุธร็อก (ใหญ่)"),
}

KATANA = {"RokKatana": 4.67, "RokKatanaDamascus": 5.0}
CAT = {"base:smallblade": "SmallBlade", "base:longblade": "LongBlade", "base:axe": "Axe", "base:blunt": "Blunt",
       "base:smallblunt": "SmallBlunt", "base:spear": "Spear"}
BAR = {4: "TWA_MaterialBar_Rare", 5: "TWA_MaterialBar_Epic", 6: "TWA_MaterialBar_Elite", 7: "TWA_MaterialBar_Legendary"}
CUTS = [0.25, 0.5, 1, 2, 3.5, 5]


def tier_of(dps):  # TWATier.fromDps (TierTooltip)
    for i, c in enumerate(CUTS):
        if dps < c - 1e-6:
            return i + 1
    return 7 if dps <= 6 + 1e-6 else 8


def parse_blocks(text, kind):
    out = []
    for m in re.finditer(r'\b' + kind + r'\s+(\w+)\s*\{', text):
        depth, i = 1, m.end()
        while depth:
            depth += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
        out.append((m.group(1), text[m.end():i - 1]))
    return out


def field(body, name):
    m = re.search(r'^\s*' + name + r'\s*=\s*([^\n]*?)\s*,?\s*$', body, re.M)
    return m.group(1).strip().rstrip(",") if m else None


def set_field(body, name, value):
    pat = re.compile(r'^(\s*' + name + r'\s*=\s*)[^\n]*$', re.M)
    assert pat.search(body), name
    return pat.sub(lambda m: m.group(1) + str(value) + ",", body, count=1)


def rename_refs(body, models, sounds):
    def mod(m):
        return m.group(1) + ";".join(("TWA_" + x) if x in models else x for x in m.group(2).split(";")) + ","
    body = re.sub(r'^(\s*(?:WeaponSprite|WeaponSpritesByIndex|WorldStaticModel|StaticModel)\s*=\s*)([^,\n]+),', mod, body, flags=re.M)
    def snd(m):
        v = m.group(2)
        return m.group(1) + (("TWA" + v) if v in sounds else v) + ","
    body = re.sub(r'^(\s*\w*Sound\s*=\s*)([^,\n]+),', snd, body, flags=re.M)
    return body


def main(src):
    src = os.path.abspath(src)
    S = lambda *p: os.path.join(src, *p)
    items_txt = open(S("scripts", "items", "RagnarokWeapons_items.txt"), encoding="utf-8").read()
    models_txt = open(S("scripts", "models", "RagnarokWeapons_models.txt"), encoding="utf-8").read()
    sounds_txt = open(S("scripts", "sounds", "RagnarokWeapons_sounds.txt"), encoding="utf-8").read()
    recipes_txt = open(S("scripts", "recipes", "RagnarokWeapons_recipes.txt"), encoding="utf-8").read()

    # ---- models + their files ----------------------------------------------
    mdst = os.path.join(MEDIA, "models_X", "weapons", "TWA_Rok")
    tdst = os.path.join(MEDIA, "textures", "weapons", "TWA_Rok")
    for d in (mdst, tdst):
        if os.path.isdir(d):
            shutil.rmtree(d)
        os.makedirs(d)
    models, mout, skins = set(), [], set()
    for name, body in parse_blocks(models_txt, "model"):
        if "Manual" in name:
            continue
        models.add(name)
        mesh = field(body, "mesh")
        tex = field(body, "texture")
        assert mesh.startswith("RagnarokWeapons/"), mesh
        shutil.copyfile(S("models_X", mesh + ".x"), os.path.join(mdst, mesh.split("/")[1] + ".x"))
        skins.add(tex)
        body = set_field(body, "mesh", "weapons/TWA_Rok/" + mesh.split("/")[1])
        body = set_field(body, "texture", "weapons/TWA_Rok/" + tex)
        mout.append("    model TWA_%s\n    {%s}\n" % (name, body))
    for tex in sorted(skins):
        shutil.copyfile(S("textures", tex + ".png"), os.path.join(tdst, tex + ".png"))

    # ---- sounds (the game's FMOD events, renamed) ---------------------------
    sounds, sout = set(), []
    for name, body in parse_blocks(sounds_txt, "sound"):
        sounds.add(name)
        sout.append("    sound TWA%s\n    {%s}\n" % (name, body))

    # ---- items -------------------------------------------------------------
    for f in os.listdir(os.path.join(MEDIA, "textures")):
        if f.startswith("Item_TWA_Rok"):
            os.remove(os.path.join(MEDIA, "textures", f))
    rows, iout = {}, []
    for name, body in parse_blocks(items_txt, "item"):
        if name not in KEYS:
            assert name == "RokSmithingManual", name
            continue
        key = KEYS[name]
        icons = field(body, "IconsForTexture") or field(body, "Icon")
        new_icons = []
        for ic in icons.split(";"):
            # named after OUR key (the original's names swap plain / Damascus);
            # the second picture of a knife / bowie is its black-handle look
            nic = "TWA_" + key + ("Black" if ic.endswith("Black") else "")
            shutil.copyfile(S("textures", "Item_%s.png" % ic), os.path.join(MEDIA, "textures", "Item_%s.png" % nic))
            new_icons.append(nic)
        body = set_field(body, "IconsForTexture" if field(body, "IconsForTexture") else "Icon", ";".join(new_icons))
        body = rename_refs(body, models, sounds)
        plain = key.replace("Damascus", "")
        body = set_field(body, "Tooltip", "Tooltip_TWA_" + key)
        note = ""
        if key in KATANA:
            note = "        /* TWA: was %s-%s; owner 2026-12-04 Legendary cap */\n" % (field(body, "MinDamage"), field(body, "MaxDamage"))
            body = set_field(body, "MinDamage", G.fmt(KATANA[key]))
            body = set_field(body, "MaxDamage", G.fmt(KATANA[key]))
        body = "\n        DisplayName = %s,%s" % (NAMES[key][0], body)
        iout.append("    /* from Ragnarok Weapons %s */\n%s    item TWA_%s\n    {%s}\n" % (name, note, key, body))
        num = lambda f, d=0.0: float(field(body, f)) if field(body, f) is not None else d
        mn, mx, spd = num("MinDamage"), num("MaxDamage"), num("BaseSpeed", 1.0)
        dps = (mn + mx) / 2 * spd
        rows[key] = dict(
            min=mn, max=mx, speed=spd, dps=dps, tier=tier_of(dps), cond=int(num("ConditionMax")),
            lower=int(num("ConditionLowerChanceOneIn")), crit=num("CriticalChance"), range=num("MaxRange"),
            push=num("PushBackMod"), knock=num("KnockdownMod"), weight=num("Weight"),
            two=(field(body, "TwoHandWeapon") or "").lower() == "true", dmg=field(body, "DamageCategory") or "Slash",
            sub=field(body, "SubCategory") or "Swinging", cat=CAT[field(body, "Categories")], icon=new_icons[0],
            plain=plain)

    # ---- weld repair recipes (repair only) ----------------------------------
    rout = []
    for name, body in parse_blocks(recipes_txt, "craftRecipe"):
        if not name.startswith("WeldRepair"):
            continue  # Forge / Fold recipes: TWA crafting only
        def ren(m):
            return "[" + ";".join("%s.TWA_%s" % (MOD, KEYS[x.split(".")[1]]) for x in m.group(1).split(";")) + "]"
        body = re.sub(r'\[((?:RagnarokWeapons\.\w+;?)+)\]', ren, body)
        body = body.replace("RagnarokWeapons.OnWeldRepair", "TWARok.OnWeldRepair")
        body = body.replace("Tooltip_RagnarokWeapons_WeldRepair", "Tooltip_TWA_RokWeldRepair")
        assert "RagnarokWeapons" not in body, name
        rout.append("    craftRecipe TWA_%s\n    {%s}\n" % (name, body))

    head = "/* GENERATED by mods/HARMONIE_TheWayToAttack/tools/gen_ragnarok.py from \"Ragnarok Weapons\"\n   (Workshop 3845934624, by Fen, reused with permission). Do not hand-edit; rerun the tool. */\n"
    W = lambda f, s: open(os.path.join(MEDIA, "scripts", f), "w", encoding="utf-8").write(s)
    W("TWA_models_Rok.txt", head + "module Base\n{\n" + "\n".join(mout) + "}\n")
    W("TWA_sounds_Rok.txt", head + "module Base\n{\n" + "\n".join(sout) + "}\n")
    W("TWA_weapons_Rok.txt", head + "module %s\n{\n    imports { Base }\n\n%s}\n" % (MOD, "\n".join(iout)))
    W("TWA_repair_Rok.txt", head + "module %s\n{\n    imports { Base }\n\n%s}\n" % (MOD, "\n".join(rout)))

    # ---- RecipeData ----------------------------------------------------------
    order = list(rows)
    order.sort(key=lambda k: (k.endswith("Damascus"), list(NAMES).index(k)))
    recipes, stats = [], []
    for k in order:
        r = rows[k]
        assert r["tier"] in BAR, (k, r["dps"])
        base = "%s.TWA_%s" % (MOD, r["plain"]) if k.endswith("Damascus") else "%s.TWA_MaterialLump" % MOD
        procs = G.procedures(r["sub"], r["crit"], r["range"], r["push"], r["knock"], r["cond"], r["lower"])
        full = "%s.TWA_%s" % (MOD, k)
        recipes.append('    { id = "Make_%s", result = "%s", base = "%s", base2 = "%s.%s", category = "%s", procedures = { %s } },'
                       % (k, full, base, MOD, BAR[r["tier"]], r["cat"], ", ".join('"%s"' % p for p in procs)))
        stats.append('    ["%s"] = { maxDamage = %s, minDamage = %s, conditionMax = %d, weight = %s, critChance = %s, maxRange = %s, baseSpeed = %s, knockdownMod = %s, damageType = "%s", twoHanded = %s, icon = "%s", tier = %d, dps = %s, categories = "%s", subCategory = "%s", conditionLowerChanceOneIn = %d, pushBackMod = %s },'
                     % (full, G.fmt(r["max"]), G.fmt(r["min"]), r["cond"], G.fmt(r["weight"]), G.fmt(r["crit"]), G.fmt(r["range"]),
                        G.fmt(r["speed"]), G.fmt(r["knock"]), r["dmg"], "true" if r["two"] else "nil", r["icon"], r["tier"],
                        ("%.3f" % r["dps"]).rstrip("0").rstrip("."), r["cat"], r["sub"], r["lower"], G.fmt(r["push"])))
    rp = os.path.join(MEDIA, "lua", "shared", "HARMONIE_TWA_RecipeData.lua")
    s = open(rp, encoding="utf-8").read()
    s = G.replace_block(s, "    -- >>> Ragnarok weapons (GENERATED by tools/gen_ragnarok.py) -- recipes",
                        "    -- <<< Ragnarok weapons -- recipes", "\n".join(recipes), "    -- <<< round 23 weapons -- recipes")
    s = G.replace_block(s, "    -- >>> Ragnarok weapons (GENERATED by tools/gen_ragnarok.py) -- stats",
                        "    -- <<< Ragnarok weapons -- stats", "\n".join(stats), "    -- <<< round 23 weapons -- stats")
    open(rp, "w", encoding="utf-8").write(s)

    # ---- texts ---------------------------------------------------------------
    tr = os.path.join(MEDIA, "lua", "shared", "Translate")
    for lang, i in (("EN", 0), ("TH", 1)):
        tips = {}
        for k in order:
            base_tip = TIPS[rows[k]["plain"]][i]
            tips["Tooltip_TWA_" + k] = base_tip + ((DAMASCUS_EN if i == 0 else DAMASCUS_TH) if k.endswith("Damascus") else "")
        tips["Tooltip_TWA_RokWeldRepair"] = REPAIR_TIP[lang.lower()]
        tips["Tooltip_TWA_RokWeldRepairDamascus"] = REPAIR_TIP_D[lang.lower()]
        rec = {}
        for size, nm in REPAIR_NAMES.items():
            rec["TWA_WeldRepairRok" + size] = nm[i]
            rec["TWA_WeldRepairRok" + size + "Damascus"] = nm[i] + (" Damascus" if i == 0 else " ดามัสกัส")
        for fname, data in (("Tooltip.json", tips), ("Recipes.json", rec)):
            open(os.path.join(tr, lang, fname), "w", encoding="utf-8").write(json.dumps(data, ensure_ascii=False, indent=4) + "\n")
    tp = os.path.join(tr, "TH", "ItemName.json")
    t = open(tp, encoding="utf-8").read()
    have = json.loads(t)
    add = []
    for k in order:
        full, v = "%s.TWA_%s" % (MOD, k), NAMES[k][1]
        if full in have:
            old = '    %s: %s' % (json.dumps(full), json.dumps(have[full], ensure_ascii=False))
            t = t.replace(old, '    %s: %s' % (json.dumps(full), json.dumps(v, ensure_ascii=False)))
        else:
            add.append('    %s: %s' % (json.dumps(full), json.dumps(v, ensure_ascii=False)))
    if add:
        t = t.rstrip()[:-1].rstrip() + ",\n" + ",\n".join(add) + "\n}\n"
    json.loads(t)
    open(tp, "w", encoding="utf-8").write(t)

    for k in order:
        r = rows[k]
        print("%-22s %-10s %5s-%-5s x%-4s DPS %-6s tier %d  %s" % (k, r["cat"], G.fmt(r["min"]), G.fmt(r["max"]), G.fmt(r["speed"]),
                                                               "%.2f" % r["dps"], r["tier"], ",".join(G.procedures(r["sub"], r["crit"], r["range"], r["push"], r["knock"], r["cond"], r["lower"]))))
    print("models %d, sounds %d, items %d, repair recipes %d" % (len(mout), len(sout), len(iout), len(rout)))


if __name__ == "__main__":
    main(sys.argv[1])
