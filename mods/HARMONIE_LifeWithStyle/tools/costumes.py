#!/usr/bin/env python3
"""HARMONIE - Life With Style 1.8.0: the costume pieces of the Battered Gift Box.

Owner 2026-12-24: "a gacha item, the battered gift box, that rolls between these
VANILLA costume parts made into fashion: bunnies, witches, wizards, mummies,
hockey-mask killers, doctors, police officers, football players, hippies, Santa
outfits, Spiffo, chickens; coal 1 percent; a pet buck that glows red 5 percent".

One row per piece: id, slot of ours, the VANILLA item it copies, EN, TH. The
clothing model, the icon(s) and the number of colours are read from the game's
own item scripts (mods/scripts.zip) by load(), so no name is guessed. Nothing of
the game is copied: a piece names the game's model and picture.

SETS: set id -> (tier, EN, TH). Tiers: common / rare / epic (the buck is
"legend", coal is "coal" -- shared/HARMONIELifeWithStyle/LWS_GiftData.lua).
"""
import os, re, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS_ZIP = os.path.join(HERE, "..", "..", "scripts.zip")

SETS = {
    "police":   ("common", "Police officer", "ตำรวจ"),
    "doctor":   ("common", "Doctor", "หมอ"),
    "football": ("common", "Football player", "นักอเมริกันฟุตบอล"),
    "hippie":   ("common", "Hippie", "ฮิปปี้"),
    "bunny":    ("rare", "Bunny", "บันนี่"),
    "witch":    ("rare", "Witch", "แม่มด"),
    "wizard":   ("rare", "Wizard", "พ่อมด"),
    "mummy":    ("rare", "Mummy", "มัมมี่"),
    "killer":   ("rare", "Hockey-mask killer", "ฆาตกรหน้ากากฮอกกี้"),
    "santa":    ("epic", "Santa", "ซานตา"),
    "spiffo":   ("epic", "Spiffo", "สปิฟโฟ"),
    "chicken":  ("epic", "Chicken", "ไก่"),
}

COSTUMES = [  # id, set, slot, vanilla item, EN, TH
    ("Police_Hat", "police", "hat", "Hat_Police", "Deputy Hat", "หมวกตำรวจ"),
    ("Police_HatGrey", "police", "hat", "Hat_Police_Grey", "Trooper Hat", "หมวกตำรวจทางหลวง"),
    ("Police_Helmet", "police", "hat", "Hat_CrashHelmet_Police", "Police Crash Helmet", "หมวกกันน็อกตำรวจ"),
    ("Police_Shades", "police", "eyes", "Glasses_Aviators", "Aviator Shades", "แว่นนักบิน"),
    ("Police_Shirt", "police", "top", "Shirt_PoliceBlue", "Deputy Shirt", "เสื้อเชิ้ตตำรวจ"),
    ("Police_ShirtGrey", "police", "top", "Shirt_PoliceGrey", "Trooper Shirt", "เสื้อเชิ้ตตำรวจทางหลวง"),
    ("Police_Jacket", "police", "outer", "Jacket_Police", "Police Jacket", "แจ็กเกตตำรวจ"),
    ("Police_Vest", "police", "outer", "Vest_BulletPolice", "Police Vest", "เสื้อเกราะตำรวจ"),
    ("Police_Pants", "police", "bottom", "Trousers_Police", "Deputy Pants", "กางเกงตำรวจ"),
    ("Police_PantsGrey", "police", "bottom", "Trousers_PoliceGrey", "Trooper Pants", "กางเกงตำรวจทางหลวง"),
    ("Sheriff_Hat", "police", "hat", "Hat_Sheriff", "Sheriff Hat", "หมวกนายอำเภอ"),
    ("Sheriff_Shirt", "police", "top", "Shirt_Sheriff", "Sheriff Shirt", "เสื้อเชิ้ตนายอำเภอ"),
    ("Sheriff_Jacket", "police", "outer", "Jacket_Sheriff", "Sheriff Jacket", "แจ็กเกตนายอำเภอ"),
    ("Sheriff_Pants", "police", "bottom", "Trousers_Sheriff", "Sheriff Pants", "กางเกงนายอำเภอ"),

    ("Doctor_Coat", "doctor", "outer", "JacketLong_Doctor", "Medical Coat", "เสื้อกาวน์"),
    ("Doctor_Scrubs", "doctor", "top", "Shirt_Scrubs", "Medical Scrubs", "เสื้อสครับ"),
    ("Doctor_Pants", "doctor", "bottom", "Trousers_Scrubs", "Medical Pants", "กางเกงสครับ"),
    ("Doctor_Cap", "doctor", "hat", "Hat_SurgicalCap", "Surgical Cap", "หมวกผ่าตัด"),
    ("Doctor_Mask", "doctor", "mask", "Hat_SurgicalMask", "Surgical Mask", "หน้ากากผ่าตัด"),
    ("Doctor_Gloves", "doctor", "hands", "Gloves_Surgical", "Surgical Gloves", "ถุงมือผ่าตัด"),

    ("Football_Helmet", "football", "hat", "Hat_FootballHelmet", "Football Helmet", "หมวกอเมริกันฟุตบอล"),
    ("Football_Pads", "football", "outer", "Shoulderpads_FootballOnTop", "Football Shoulder Pads", "เกราะไหล่อเมริกันฟุตบอล"),
    ("Football_JerseyWhite", "football", "top", "Football_Jersey_White", "Football Jersey, white", "เสื้อแข่งอเมริกันฟุตบอล สีขาว"),
    ("Football_JerseyBlack", "football", "top", "Football_Jersey_Black", "Football Jersey, black", "เสื้อแข่งอเมริกันฟุตบอล สีดำ"),
    ("Football_JerseyBlue", "football", "top", "Football_Jersey_Blue", "Football Jersey, blue", "เสื้อแข่งอเมริกันฟุตบอล สีน้ำเงิน"),
    ("Football_Pants", "football", "bottom", "Shorts_FootballPants", "Padded Football Pants", "กางเกงอเมริกันฟุตบอล"),
    ("Football_Paint", "football", "makeup", "MakeUp_Football", "Football Eye Black", "แต้มดำใต้ตานักกีฬา"),

    ("Hippie_Shirt", "hippie", "top", "Tshirt_TieDye", "Tie-Dye T-shirt", "เสื้อยืดมัดย้อม"),
    ("Hippie_Headband", "hippie", "hat", "Hat_BandanaTied", "Tied Headband", "ผ้าคาดหัว"),
    ("Hippie_Glasses", "hippie", "eyes", "Glasses_Round_Shades", "Round Shades", "แว่นกันแดดทรงกลม"),
    ("Hippie_Necklace", "hippie", "neck", "Necklace_YingYang", "Yin and Yang Necklace", "สร้อยหยินหยาง"),
    ("Hippie_Jeans", "hippie", "bottom", "Trousers_JeanBaggy", "Baggy Jeans", "ยีนส์ขากว้าง"),
    ("Hippie_Sandals", "hippie", "shoes", "Shoes_Sandals", "Sandals", "รองเท้าแตะหนัง"),

    ("Bunny_EarsWhite", "bunny", "hat", "Hat_BunnyEarsWhite", "Bunny Ears, white", "หูกระต่าย สีขาว"),
    ("Bunny_EarsBlack", "bunny", "hat", "Hat_BunnyEarsBlack", "Bunny Ears, black", "หูกระต่าย สีดำ"),
    ("Bunny_SuitPink", "bunny", "full", "BunnySuitPink", "Bunny Suit, pink", "ชุดกระต่าย สีชมพู"),
    ("Bunny_SuitBlack", "bunny", "full", "BunnySuitBlack", "Bunny Suit, black", "ชุดกระต่าย สีดำ"),
    ("Bunny_Tail", "bunny", "tail", "BunnyTail", "Bunny Tail", "หางกระต่าย"),

    ("Witch_Hat", "witch", "hat", "Hat_Witch", "Witch Hat", "หมวกแม่มด"),
    ("Witch_Mask", "witch", "mask", "Hat_HalloweenMaskWitch", "Witch Mask", "หน้ากากแม่มด"),
    ("Witch_Robe", "witch", "outer", "BlackRobe", "Witch Robe", "เสื้อคลุมแม่มด"),

    ("Wizard_Hat", "wizard", "hat", "Hat_Wizard", "Wizard Hat", "หมวกพ่อมด"),
    ("Wizard_Robe", "wizard", "outer", "LongCoat_Hide", "Wizard Robe", "เสื้อคลุมพ่อมด"),
    ("Wizard_Amulet", "wizard", "neck", "NecklaceLong_Amber", "Amber Amulet", "เครื่องรางอำพัน"),

    ("Mummy_Head", "mummy", "hat", "Hat_ShemaghFull_Cotton", "Mummy Head Wraps", "ผ้าพันหัวมัมมี่"),
    ("Mummy_Neck", "mummy", "neck", "Gorget_Rag", "Mummy Neck Wraps", "ผ้าพันคอมัมมี่"),
    ("Mummy_Body", "mummy", "full", "LongJohns_Crafted_Cotton", "Mummy Body Wraps", "ผ้าพันตัวมัมมี่"),
    ("Mummy_Hands", "mummy", "hands", "Gloves_RagWrap", "Mummy Hand Wraps", "ผ้าพันมือมัมมี่"),
    ("Mummy_Feet", "mummy", "shoes", "Shoes_RagWrap", "Mummy Foot Wraps", "ผ้าพันเท้ามัมมี่"),

    ("Killer_Mask", "killer", "mask", "Hat_HockeyMask", "Killer's Hockey Mask", "หน้ากากฮอกกี้ฆาตกร"),
    ("Killer_Coveralls", "killer", "full", "Boilersuit_BlueRed", "Killer's Coveralls", "ชุดหมีฆาตกร"),
    ("Killer_Coat", "killer", "outer", "JacketLong_Black", "Killer's Leather Coat", "โค้ตหนังฆาตกร"),
    ("Killer_Gloves", "killer", "hands", "Gloves_LeatherGlovesBlack", "Killer's Gloves", "ถุงมือหนังฆาตกร"),
    ("Killer_Boots", "killer", "shoes", "Shoes_BlackBoots", "Killer's Boots", "บูตฆาตกร"),

    ("Santa_HatRed", "santa", "hat", "Hat_SantaHat", "Santa Hat, red", "หมวกซานตา สีแดง"),
    ("Santa_JacketRed", "santa", "outer", "JacketLong_Santa", "Santa Jacket, red", "เสื้อซานตา สีแดง"),
    ("Santa_PantsRed", "santa", "bottom", "Trousers_Santa", "Santa Pants, red", "กางเกงซานตา สีแดง"),
    ("Santa_HatGreen", "santa", "hat", "Hat_SantaHatGreen", "Santa Hat, green", "หมวกซานตา สีเขียว"),
    ("Santa_JacketGreen", "santa", "outer", "JacketLong_SantaGreen", "Santa Jacket, green", "เสื้อซานตา สีเขียว"),
    ("Santa_PantsGreen", "santa", "bottom", "Trousers_SantaGreen", "Santa Pants, green", "กางเกงซานตา สีเขียว"),
    ("Santa_Antlers", "santa", "hat", "Hat_Antlers", "Reindeer Antlers", "ที่คาดผมเขากวาง"),

    ("Spiffo_Head", "spiffo", "hat", "Hat_Spiffo", "Spiffo Head", "หัวสปิฟโฟ"),
    ("Spiffo_Suit", "spiffo", "full", "SpiffoSuit", "Spiffo Suit", "ชุดสปิฟโฟ"),
    ("Spiffo_Tail", "spiffo", "tail", "SpiffoTail", "Spiffo Tail", "หางสปิฟโฟ"),
    ("Spiffo_Hat", "spiffo", "hat", "Hat_FastFood_Spiffo", "Spiffo's Server Hat", "หมวกพนักงานสปิฟโฟ"),
    ("Spiffo_Apron", "spiffo", "outer", "Apron_Spiffos", "Spiffo's Apron", "ผ้ากันเปื้อนสปิฟโฟ"),
    ("Spiffo_Tie", "spiffo", "neck", "Tie_Full_Spiffo", "Spiffo Tie", "เนกไทสปิฟโฟ"),
    ("Spiffo_Shirt", "spiffo", "top", "Tshirt_SpiffoDECAL", "Spiffo T-shirt", "เสื้อยืดสปิฟโฟ"),

    ("Chicken_Hat", "chicken", "hat", "Hat_Jay", "Chicken Hat", "หมวกไก่"),
    ("Chicken_Apron", "chicken", "outer", "Apron_Jay", "Chicken Shop Apron", "ผ้ากันเปื้อนร้านไก่"),
    ("Chicken_Cap", "chicken", "hat", "Hat_BaseballCap_JaysChicken", "Chicken Shop Cap", "หมวกแก๊ปร้านไก่"),
]
# pieces whose vanilla item has no picture: ours (tools/gen_gift_art.py)
OWN_ICON = {"Football_Paint": "LWS_FootballPaint"}


def vanilla():
    """item name -> its script lines, from the game's clothing.txt"""
    with zipfile.ZipFile(SCRIPTS_ZIP) as z:
        name = [n for n in z.namelist() if n.endswith("generated/items/clothing.txt")][0]
        t = z.read(name).decode("utf-8", "replace")
    out = {}
    for m in re.finditer(r"\bitem\s+(\w+)\s*\{(.*?)\n\s*\}", t, re.S):
        out[m.group(1)] = {k: v.strip() for k, v in re.findall(r"^\s*(\w+)\s*=\s*([^\n]*?),?\s*$", m.group(2), re.M)}
    return out


def load():
    """-> [{ id, set, tier, slot, like, clothing, icon, icons, tex, en, th }]"""
    v = vanilla()
    out, seen = [], set()
    for pid, sid, slot, item, en, th in COSTUMES:
        assert pid not in seen, pid
        seen.add(pid)
        d = v[item]                     # KeyError = the game has no such item
        icons = [x.strip() for x in d.get("IconsForTexture", "").split(";") if x.strip()]
        icon = OWN_ICON.get(pid) or d.get("Icon") or icons[0]
        out.append({"id": pid, "set": sid, "tier": SETS[sid][0], "slot": slot, "like": "Base." + item,
                    "clothing": d["ClothingItem"], "icon": icon, "icons": icons if len(icons) > 1 else [],
                    "tex": max(1, len(icons)), "en": en + " (fashion)", "th": th + " (แฟชั่น)"})
    return out


if __name__ == "__main__":
    rows = load()
    for r in rows:
        print("%-22s %-9s %-7s %-7s %-30s %-28s %s" % (r["id"], r["set"], r["tier"], r["slot"], r["clothing"], r["icon"], ";".join(r["icons"])))
    print(len(rows), "pieces")
