#!/usr/bin/env python3
"""HARMONIE - Life With Style: generated files (run after editing SLOTS / CATALOG).

One source for the fashion slots and the catalog. Writes:
  42/media/registries.lua                                  the lws:<slot> and lws:<slot>_over body locations
                                                           (+ lws:<slot>_pair[_over] for PAIR_SLOTS)
  42/media/scripts/HARMONIE_LWS_items.txt                  two items per fashion piece:
        <Id>       worn in lws:<slot>       -- hides the vanilla clothes of that slot (BodyLocations.setHideModel)
        <Id>_Over  worn in lws:<slot>_over  -- drawn over them ("show my real clothes" in the window)
  42/media/lua/shared/HARMONIELifeWithStyle/LWS_Data.lua   slots, what each hides, the catalog
  42/media/lua/shared/Translate/{EN,TH}/ItemName.json      the pieces' names
The pieces weigh nothing and protect nothing: only the picture.
Pieces of our own: the costumes (tools/costumes.py); add-ons add theirs with LWS.addPieces.
"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(os.path.dirname(HERE), "42", "media")
MODULE = "HARMONIE_LWS"

# slot id, vanilla body locations it hides (base:<x>), window order = list order
SLOTS = [
    ("hat",    ["hat", "fullhat", "jackethat", "jackethat_bulky", "sweaterhat", "fullsuithead"]),
    ("mask",   ["mask", "maskeyes", "maskfull"]),
    ("eyes",   ["eyes", "lefteye", "righteye"]),
    ("ears",   ["ears", "eartop"]),
    ("neck",   ["necklace", "necklace_long", "neck", "neck_texture", "scarf", "gorget"]),
    ("top",    ["tshirt", "shirt", "shortsleeveshirt", "tanktop", "sweater", "jersey"]),
    ("outer",  ["jacket", "jacketsuit", "jacket_bulky", "jacket_down", "torsoextra", "torsoextravest",
                "torsoextravestbullet", "vesttexture", "cuirass", "fulltop", "shoulderpadleft", "shoulderpadright",
                "sportshoulderpad", "sportshoulderpadontop", "webbing", "ammostrap", "forearm_left", "forearm_right",
                "elbow_left", "elbow_right"]),
    # 1.4.0: legwear (tube socks, tights, knee braces) -- before "full" / "bottom",
    # so a dress or pants piece is drawn over it
    ("legs",   ["socks"]),
    ("full",   ["dress", "longdress", "boilersuit", "fullsuit", "bathrobe",
                "tshirt", "shirt", "shortsleeveshirt", "tanktop", "sweater", "jersey",
                "pants", "pants_skinny", "shortpants", "shortsshort", "skirt", "longskirt", "pantsextra"]),
    ("bottom", ["pants", "pants_skinny", "shortpants", "shortsshort", "skirt", "longskirt", "pantsextra",
                "codpiece", "knee_left", "knee_right", "thigh_left", "thigh_right", "calf_left", "calf_right",
                "calf_left_texture", "calf_right_texture"]),
    ("hands",  ["hands", "handsleft", "handsright"]),
    ("shoes",  ["shoes", "socks", "gaiter_left", "gaiter_right"]),
    ("wrist",  ["leftwrist", "rightwrist"]),
    ("rings",  ["left_ringfinger", "left_middlefinger", "right_ringfinger", "right_middlefinger"]),
    ("waist",  ["belt", "beltextra", "fannypackfront", "fannypackback"]),
    ("back",   ["back", "satchel"]),
    ("makeup", ["makeup_fullface", "makeup_eyesshadow", "makeup_eyes", "makeup_lips"]),
    ("tail",   ["tail"]),
    ("extra",  []),
    ("pet",    []),   # not a body location: the pet walks beside the owner (PETS below)
]
# slots that are not worn on the body: no body location, no item
NON_BODY = {"pet"}
# 1.4.0: slots whose pieces may be a PAIR (a left and a right item worn together,
# e.g. Frockin's tube socks / arm warmers): a second body location
# lws:<slot>_pair (+ _pair_over) for the second item "<Id>_Pair[_Over]"
PAIR_SLOTS = ["legs", "wrist"]

SLOT_NAMES = {  # EN, TH
    "hat": ("Hat", "หมวก"), "mask": ("Mask", "หน้ากาก"), "eyes": ("Glasses", "แว่นตา"), "ears": ("Ears", "หู / ต่างหู"),
    "neck": ("Neck", "คอ / สร้อย"), "top": ("Top", "เสื้อตัวใน"), "outer": ("Outerwear", "เสื้อนอก"),
    "full": ("Full outfit", "ชุดเต็มตัว"), "bottom": ("Bottoms", "กางเกง / กระโปรง"), "hands": ("Gloves", "ถุงมือ"),
    "shoes": ("Shoes", "รองเท้า"), "wrist": ("Wrists", "ข้อมือ"), "rings": ("Rings", "แหวน"),
    "waist": ("Waist", "เข็มขัด / เอว"), "back": ("Back", "หลัง / กระเป๋า"), "makeup": ("Make-up", "แต่งหน้า"),
    "tail": ("Tail", "หาง"), "legs": ("Legwear", "ถุงเท้ายาว / ถุงน่อง"), "extra": ("Special", "ของพิเศษ"), "pet": ("Pet", "สัตว์เลี้ยง"),
}

# id (our item), slot, vanilla ClothingItem, icon, EN name, TH name
# 1.1.1 (owner 2026-11-20: "the old vanilla test pieces confuse people, take
# them out"): no fashion pieces of our own any more -- the 25 "Test_*" pieces
# made from vanilla clothes are gone. Fashion comes from add-ons
# (LWS.addPieces, e.g. HARMONIE_LWS_Tomb). Old wardrobe entries are pruned at
# load (not in the catalog). Row: (id, slot, ClothingItem, icon, EN, TH).
# 1.7.1 the Santa suit, 1.8.0 every costume of the Battered Gift Box: vanilla
# clothes as fashion, listed in tools/costumes.py (model, pictures and colours
# are read from the game's own item scripts). `like` = the vanilla item. The
# item script has NO ClothingItem: the game keeps one item type per clothing
# model (the last one loaded wins) and would dress its zombies in OUR
# protect-nothing piece -- LWS_LookCheck.lua copies the vanilla item's loaded
# model onto our two scripts instead.
from costumes import load as load_costumes, SETS as COSTUME_SETS
COSTUMES = load_costumes()
CATALOG = [(c["id"], c["slot"], None, c["icon"], c["en"], c["th"]) for c in COSTUMES]
COSTUME = {c["id"]: c for c in COSTUMES}
LIKE = {c["id"]: c["like"] for c in COSTUMES}


# pets (owner, 2026-10-23): Companion Dogs' dogs and its "CD: Cats" add-on's cats,
# used with the author's permission (tools/import_pets.py copies the assets,
# CREDITS_PETS.txt). One adult animal type per dog breed and one for all cats
# (a coat = a breed of it), all ours ("lwspet_*"), never in the world on their own.
#   id, kind (dog / cat: voice, animations), animal type, breed (in the type),
#   model / texture / icon = our asset names (LWSPet_<name>), their files, size, EN, TH
def _dog(pid, breed, their_mesh, their_texture, their_portrait, size, en, th):
    return {"id": pid, "kind": "dog", "type": "lwspet_" + breed.lower(), "breed": breed,
            "model": breed, "texture": breed, "icon": breed, "src": "dogs",
            "their_mesh": their_mesh, "their_texture": their_texture, "their_portrait": their_portrait,
            "size": size, "en": en, "th": th}


def _cat(coat, their_texture, en, th):
    return {"id": "Pet_Cat" + coat, "kind": "cat", "type": "lwspet_cat", "breed": coat,
            "model": "Cat", "texture": "Cat_" + coat, "icon": "Cat_" + coat, "src": "cats",
            "their_mesh": "Cat_Body", "their_texture": their_texture, "their_portrait": "CDPortrait_cat",
            "size": 2.9, "en": en, "th": th}


PETS = [
    _dog("Pet_Caramelo", "Caramelo", "Caramelo_Body", "Caramelo", "CDPortrait_caramelo", 1.45, "Caramelo (street dog)", "คาราเมโล (หมาจร)"),
    _dog("Pet_GermanShepherd", "GermanShepherd", "GermanShepherd_Body", "GermanShepherd", "CDPortrait_germanshepherd", 2.05, "German Shepherd", "เยอรมันเชพเพิร์ด"),
    _dog("Pet_Retriever", "Retriever", "Retriever_Body", "RetrieverPoly", "CDPortrait_retriever", 1.85, "Golden Retriever", "โกลเด้นรีทรีฟเวอร์"),
    _dog("Pet_Husky", "Husky", "Husky_Body", "Husky", "CDPortrait_husky", 1.85, "Husky", "ไซบีเรียนฮัสกี้"),
    _dog("Pet_BorderCollie", "BorderCollie", "BorderCollie_Body", "BorderCollie", "CDPortrait_bordercollie", 1.8, "Border Collie", "บอร์เดอร์คอลลี่"),
    _cat("Black", "Cat", "Black Cat", "แมวดำ"),
    _cat("White", "Cat_White", "White Cat", "แมวขาว"),
    _cat("Orange", "Cat_Orange", "Orange Cat", "แมวส้ม"),
    _cat("Calico", "Cat_Calico", "Calico Cat", "แมวสามสี"),
    _cat("Tuxedo", "Cat_Tuxedo", "Tuxedo Cat", "แมวทักซิโด้ (ขาวดำ)"),
    _cat("BrownTabby", "Cat_BrownTabby", "Brown Tabby Cat", "แมวลายสลิดน้ำตาล"),
    _cat("GreyTabby", "Cat_GreyTabby", "Grey Tabby Cat", "แมวลายสลิดเทา"),
    _cat("OrangeTabby", "Cat_OrangeTabby", "Orange Tabby Cat", "แมวส้มลายสลิด"),
    _cat("Barley", "Cat_Barley", "Barley Cat", "แมวสีข้าวบาร์เลย์"),
    _cat("Cow", "Cat_Cow", "Cow Cat", "แมวลายวัว"),
    _cat("Tortie", "Cat_Tortie", "Tortoiseshell Cat", "แมวกระดองเต่า"),
]
# 1.8.0 (owner 2026-12-24): the red-glowing buck of the Battered Gift Box. The
# game's own stag (model, texture, animations, sounds): nothing is copied. Its
# light is client/HARMONIELifeWithStyle/LWS_PetGlow.lua.
PETS.append({"id": "Pet_RedBuck", "kind": "deer", "type": "lwspet_buck", "breed": "RedGlow", "icon": "RedBuck",
             "src": "vanilla", "glow": True, "en": "Red-Glow Buck", "th": "กวางตัวผู้เรืองแสงแดง"})
# horses (LWS 1.3.0, owner 2026-12-04: "ม้า ... ขี่ได้ 16 ลาย 1 ลายคือ 1 ตัว ลูกม้าก็คือ
# อีก 1 ประเภท แต่ขี่ไม่ได้", as an ADD-ON of "Horse Mod" -- Workshop 3661336777,
# by the Horse Team; its licence allows add-ons that need the unmodified mod and
# ship none of its files). Each piece brings out a REAL Horse Mod animal
# (stallion = a rideable adult, filly = a foal) of that coat, so Horse Mod does
# the riding, gear and animations. Nothing of Horse Mod is copied: the icon is
# its own file (media/textures/Item_body/Horse_<id>_Foal.png) read at run time.
# Without Horse Mod a horse piece can not come out (logged, the owner is told).
#   (Horse Mod breed id, EN coat, TH coat, EN breed, TH breed)
HORSE_COATS = [
    ("AmericanQuarterPalomino", "Palomino", "พาโลมิโน", "Quarter Horse", "ม้าควอเตอร์"),
    ("AmericanQuarterBlueRoan", "Blue Roan", "บลูโรน", "Quarter Horse", "ม้าควอเตอร์"),
    ("AmericanQuarterStrawberryRoan", "Strawberry Roan", "สตรอว์เบอร์รีโรน", "Quarter Horse", "ม้าควอเตอร์"),
    ("AmericanQuarterSealBay", "Seal Bay", "ซีลเบย์", "Quarter Horse", "ม้าควอเตอร์"),
    ("AmericanPaintTobiano", "Tobiano", "โทบิอาโน", "Paint Horse", "ม้าเพนต์"),
    ("AmericanPaintOvero", "Overo", "โอเวโร", "Paint Horse", "ม้าเพนต์"),
    ("AppaloosaGrullaBlanket", "Grulla Blanket", "กรูลลาแบลงเก็ต", "Appaloosa", "ม้าแอปพาลูซา"),
    ("AppaloosaLeopard", "Leopard", "ลายเสือดาว", "Appaloosa", "ม้าแอปพาลูซา"),
    ("ThoroughbredBay", "Bay", "เบย์", "Thoroughbred", "ม้าธอโรเบรด"),
    ("ThoroughbredFleaBittenGrey", "Flea-bitten Grey", "เทาจุดเห็บ", "Thoroughbred", "ม้าธอโรเบรด"),
    ("ThoroughbredCricket", "Cricket", "คริกเก็ต", "Thoroughbred", "ม้าธอโรเบรด"),
    ("ThoroughbredReverseBrindle", "Reverse Brindle", "รีเวิร์สบรินเดิล", "Thoroughbred", "ม้าธอโรเบรด"),
    ("MustangBuckskinDun", "Buckskin Dun", "บักสกินดัน", "Mustang", "ม้ามัสแตง"),
    ("MustangGrullaDun", "Grulla Dun", "กรูลลาดัน", "Mustang", "ม้ามัสแตง"),
    ("CamarilloWhite", "White", "ขาว", "Camarillo", "ม้าคามาริลโล"),
    ("RockyMountainLiverChestnut", "Liver Chestnut", "ลิเวอร์เชสต์นัท", "Rocky Mountain Horse", "ม้าร็อกกีเมาน์เทน"),
]


def _horse(bid, coat_en, coat_th, breed_en, breed_th, foal):
    return {"id": ("Pet_Foal" if foal else "Pet_Horse") + bid, "kind": "foal" if foal else "horse",
            "type": "filly" if foal else "stallion", "breed": bid, "src": "horsemod",
            "icon_raw": "media/textures/Item_body/Horse_%s_Foal.png" % bid,
            "en": ("%s Foal (%s)" if foal else "%s (%s)") % (breed_en, coat_en),
            "th": ("ลูก%s (%s)" if foal else "%s (%s)") % (breed_th, coat_th)}


PETS += [_horse(*c, foal=False) for c in HORSE_COATS] + [_horse(*c, foal=True) for c in HORSE_COATS]

# per model: the head attachment (their numbers)
PET_MODELS = {"Cat": "-0.0060 0.1619 0.0491"}
PET_HEAD_DEFAULT = "-0.0106 0.2881 0.0874"


# the numbers are the vanilla buck's (DeerDefinitions.lua); the behaviour our pets'
BUCK = """
-- 1.8.0: the red-glowing buck -- the game's own stag as a pet
pet("lwspet_buck", "dog", "Buck", 1.0, { { "RedGlow", "RedBuck", "RedBuck" } })
do
    local b = AnimalDefinitions.animals["lwspet_buck"]
    b.bodyModel, b.bodyModelSkel, b.bodyModelSkelNoHead = "DeerStag", "Deer_StagSkeleton", "DeerStag_Skeleton_NoHead"
    b.textureSkeleton, b.textureSkeletonBloody = "DeerStag_Skeleton", "DeerStag_Skeleton_Butchered"
    b.animset = "buck"
    b.modelscript = "DeerStag"
    b.feedByHandAnim = "AnimalLureHigh"
    b.animalSize, b.collisionSize = 0.3, 0.32
    b.shadoww, b.shadowfm, b.shadowbm = 0.7, 1.5, 1.5
    b.minWeight, b.maxWeight, b.trailerBaseSize = 110, 110, 300
    b.idleTypeNbr, b.wanderMul = 3, 600
    local br = b.breeds["RedGlow"]
    br.texture, br.textureMale, br.rottenTexture = "DeerStag", "DeerStag", "DeerStag_Rotting"
    br.sounds = {
        pain = { name = "AnimalVoiceBuckPain", slot = "voice", priority = 50 },
        death = { name = "AnimalVoiceBuckDeath", slot = "voice", priority = 100 },
        fallover = { name = "AnimalFoleyBuckBodyfall" },
        run = { name = "AnimalFootstepsBuckRun" },
        walkBack = { name = "AnimalFootstepsBuckWalkBack" },
        walkFront = { name = "AnimalFootstepsBuckWalkFront" },
    }
end
"""


def pet_definitions():
    """shared/Definitions/animal/LWS_PetDefinitions.lua: the AnimalDefinitions of our pets
    (the fields Companion Dogs' tested definitions use; animset = vanilla raccoon)"""
    L = ["-- GENERATED by tools/gen_lws.py -- do not edit.",
         "-- HARMONIE - Life With Style: the pets' animal types. One adult per dog breed, one for",
         "-- the cats (a coat = a breed), our own names (lwspet_*) so Companion Dogs can run on the",
         "-- same server. A pet never fights, never runs away, never starves the vanilla way",
         "-- (LWS_Pets.lua keeps it).",
         "AnimalDefinitions = AnimalDefinitions or {}",
         "AnimalDefinitions.stages = AnimalDefinitions.stages or {}",
         "AnimalDefinitions.breeds = AnimalDefinitions.breeds or {}",
         "AnimalDefinitions.genome = AnimalDefinitions.genome or {}",
         "AnimalDefinitions.animals = AnimalDefinitions.animals or {}",
         "",
         "local genes = {}",
         "for _, g in ipairs({ \"maxSize\", \"meatRatio\", \"maxWeight\", \"lifeExpectancy\", \"resistance\", \"strength\",",
         "        \"hungerResistance\", \"thirstResistance\", \"aggressiveness\", \"ageToGrow\", \"fertility\", \"stress\" }) do genes[g] = g end",
         "AnimalDefinitions.genome[\"lwspet\"] = AnimalDefinitions.genome[\"lwspet\"] or { genes = genes }",
         "",
         "local SOUNDS = {}",
         "for kind, pain in pairs({ dog = \"LWSPetWhine\", cat = \"LWSPetHiss\" }) do",
         "    SOUNDS[kind] = {",
         "        pain = { name = pain, slot = \"voice\", priority = 50 },",
         "        death = { name = pain, slot = \"voice\", priority = 100 },",
         "        fallover = { name = \"AnimalFoleyRaccoonBodyfall\" },",
         "        runloop = { name = \"AnimalFootstepsRaccoonRun\", slot = \"runloop\" },",
         "        walkBack = { name = \"AnimalFootstepsRaccoonWalkBack\" },",
         "        walkFront = { name = \"AnimalFootstepsRaccoonWalkFront\" },",
         "    }",
         "end",
         "",
         "-- coats = { { breed, texture, icon }, ... }",
         "local function pet(atype, kind, model, size, coats)",
         "    AnimalDefinitions.stages[atype] = { stages = { [atype] = { ageToGrow = 100000 } } }",
         "    local breeds = {}",
         "    for _, c in ipairs(coats) do",
         "        local icon = \"Item_LWSPet_\" .. c[3]",
         "        breeds[c[1]] = {",
         "            name = c[1], texture = \"LWSPet_\" .. c[2], textureMale = \"LWSPet_\" .. c[2],",
         "            rottenTexture = \"Raccoon_Rotting\",",
         "            invIconMale = icon, invIconFemale = icon, invIconBaby = icon,",
         "            invIconMaleDead = icon, invIconFemaleDead = icon, invIconBabyDead = icon,",
         "            invIconMaleSkel = \"Item_Skeleton_Raccoon\", invIconFemaleSkel = \"Item_Skeleton_Raccoon\", invIconBabySkel = \"Item_Skeleton_Raccoon\",",
         "            sounds = SOUNDS[kind],",
         "        }",
         "    end",
         "    AnimalDefinitions.breeds[atype] = { breeds = breeds }",
         "    AnimalDefinitions.animals[atype] = {",
         "        bodyModel = \"LWSPet_\" .. model, bodyModelSkel = \"Raccoon_Skeleton\", bodyModelSkelNoHead = \"Raccoon_Skeleton_NoHead\",",
         "        textureSkeleton = \"RaccoonSkeleton\", textureSkeletonBloody = \"RaccoonSkeleton_Butchered\",",
         "        animset = \"raccoon\",           -- the meshes are rigged to it (a renamed animset does not load)",
         "        feedByHandAnim = \"AnimalLureLow\",",
         "        group = \"lwspet\", male = true, wild = false,",
         "        alwaysFleeHumans = false, fleeHumansMod = 0, fleeZombies = false, canBeAlerted = false,",
         "        attackBack = false, dontAttackOtherMale = true,  -- owner: a pet never attacks",
         "        canBeDomesticated = true, canBePet = true, canBePicked = false, canClimbStairs = true, canClimbFences = false,",
         "        canBeKilledWithoutWeapon = false, collidable = false,",
         "        healthLossMultiplier = 0, hungerMultiplier = 0.0001, thirstMultiplier = 0.0001, thirstHungerTrigger = 0,",
         "        idleTypeNbr = 2, idleEmoteChance = 450, sitRandomly = false, turnDelta = 0.95,",
         "        animalSize = 0.25,               -- the path's arrival margin (0 = never arrives)",
         "        addTrackingXp = false, corpseSize = 0, dung = \"Dung_Raccoon\",",
         "        shadoww = 0.3, shadowfm = 0.5, shadowbm = 0.5,",
         "        minSize = size, maxSize = size, minWeight = 12, maxWeight = 12, wanderMul = 600,",
         "        minAge = 3 * 30, maxAgeGeriatric = 100000, baseEncumbrance = 20, trailerBaseSize = 50, minEnclosureSize = 40,",
         "        wildFleeTimeUntilDeadTimer = 1000000,",
         "        breeds = breeds, stages = AnimalDefinitions.stages[atype].stages,",
         "        genes = AnimalDefinitions.genome[\"lwspet\"].genes,",
         "    }",
         "end",
         ""]
    types = []
    for p in PETS:
        if p.get("src") in ("horsemod", "vanilla"):
            continue  # Horse Mod's own animal types; the buck: BUCK below
        if p["type"] not in [t["type"] for t in types]:
            types.append({"type": p["type"], "kind": p["kind"], "model": p["model"], "size": p["size"], "coats": []})
        t = [t for t in types if t["type"] == p["type"]][0]
        t["coats"].append("{ %s, %s, %s }" % (lua_str(p["breed"]), lua_str(p["texture"]), lua_str(p["icon"])))
    for t in types:
        L.append("pet(%s, %s, %s, %s, {" % (lua_str(t["type"]), lua_str(t["kind"]), lua_str(t["model"]), t["size"]))
        for c in t["coats"]:
            L.append("    %s," % c)
        L.append("})")
    L += BUCK.strip("\n").split("\n")
    return "\n".join(L) + "\n"


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote", os.path.relpath(path, os.path.dirname(HERE)))


def main():
    slot_ids = [s for s, _ in SLOTS]
    for _, slot, *_ in CATALOG:
        assert slot in slot_ids, slot
    # registries.lua -- read by the game before everything else
    reg = ["-- GENERATED by tools/gen_lws.py -- do not edit.",
           "-- HARMONIE - Life With Style: one body location per fashion slot, and an _over twin",
           "LWS_Registries = LWS_Registries or {}",
           "LWS_Registries.bodylocations = {"]
    for s in slot_ids:
        if s in NON_BODY:
            continue
        reg.append('    %s = ItemBodyLocation.register("lws:%s"),' % (s, s))
        reg.append('    %s_over = ItemBodyLocation.register("lws:%s_over"),' % (s, s))
        if s in PAIR_SLOTS:
            reg.append('    %s_pair = ItemBodyLocation.register("lws:%s_pair"),' % (s, s))
            reg.append('    %s_pair_over = ItemBodyLocation.register("lws:%s_pair_over"),' % (s, s))
    # the gacha Guardian Capsule's invisible armour (scripts/HARMONIE_LWS_gacha.txt)
    reg.append('    gacha_guardian = ItemBodyLocation.register("lws:gacha_guardian"),')
    reg.append("}")
    write(os.path.join(ROOT, "registries.lua"), "\n".join(reg) + "\n")

    # item scripts
    out = ["/* GENERATED by tools/gen_lws.py -- do not edit. */",
           "/* HARMONIE - Life With Style: fashion pieces. They only exist while worn (the wardrobe lives",
           "   on the server), weigh nothing, warm nothing, protect nothing and change no speed -- the picture",
           "   only (LWS.plainClothes sets the same again on the real item). */",
           "module %s" % MODULE, "{", "    imports", "    {", "        Base", "    }", ""]
    for cid, slot, clothing, icon, _, _ in CATALOG:
        for suffix, loc in (("", "lws:%s" % slot), ("_Over", "lws:%s_over" % slot)):
            out += ["    item %s%s" % (cid, suffix), "    {",
                    "        DisplayCategory = Fashion,",
                    "        ItemType = base:clothing,",
                    "        Weight = 0,",
                    "        Icon = %s," % icon,
                    "        BodyLocation = %s," % loc,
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
    out.append("}")
    write(os.path.join(ROOT, "scripts", "HARMONIE_LWS_items.txt"), "\n".join(out) + "\n")

    # Lua data
    lua = ["-- GENERATED by tools/gen_lws.py -- do not edit.",
           "-- HARMONIE - Life With Style: the fashion slots (window order), the vanilla body",
           "-- locations each one hides, and the catalog of pieces.",
           "LWS = LWS or {}",
           "LWS.MODULE = %s" % lua_str(MODULE),
           "LWS.SLOTS = {"]
    for s, hides in SLOTS:
        extra = ", body = false" if s in NON_BODY else (", pair = true" if s in PAIR_SLOTS else "")
        lua.append("    { id = %s, hides = { %s }%s }," % (lua_str(s), ", ".join(lua_str(h) for h in hides), extra))
    lua.append("}")
    lua.append("-- 1.8.0: the Battered Gift Box's costume sets: set -> how rare (LWS_Gift.lua)")
    lua.append("LWS.COSTUME_SETS = {")
    for sid, (tier, _, _) in COSTUME_SETS.items():
        lua.append("    { id = %s, tier = %s }," % (lua_str(sid), lua_str(tier)))
    lua.append("}")
    lua.append("LWS.CATALOG = {")
    for cid, slot, clothing, icon, _, _ in CATALOG:
        c = COSTUME[cid]
        colours = (", icons = { %s }" % ", ".join(lua_str(x) for x in c["icons"]) if c["icons"] else "") + (", tex = %d" % c["tex"] if c["tex"] > 1 else "")
        lua.append("    { id = %s, slot = %s, icon = %s%s, like = %s, costume = %s }," % (
            lua_str(cid), lua_str(slot), lua_str(icon), colours, lua_str(LIKE[cid]), lua_str(c["set"])))
    for p in PETS:
        icon = p.get("icon_raw") or ("LWSPet_" + p["icon"])
        lua.append("    { id = %s, slot = \"pet\", icon = %s, pet = { type = %s, breed = %s, kind = %s%s } }," % (
            lua_str(p["id"]), lua_str(icon), lua_str(p["type"]), lua_str(p["breed"]), lua_str(p["kind"]),
            ", mod = \"HorseMod\"" if p.get("src") == "horsemod" else (", glow = true" if p.get("glow") else "")))
    lua.append("}")
    write(os.path.join(ROOT, "lua", "shared", "HARMONIELifeWithStyle", "LWS_Data.lua"), "\n".join(lua) + "\n")

    # item names (both variants share a name) + slot names
    for i, lang in enumerate(("EN", "TH")):
        names = {}
        for cid, slot, clothing, icon, en, th in CATALOG:
            n = (en, th)[i]
            names["%s.%s" % (MODULE, cid)] = n
            names["%s.%s_Over" % (MODULE, cid)] = n
        # the gacha items' item types (tools/gen_gacha.py writes their scripts)
        from gen_gacha import ITEMS as GACHA_ITEMS, TEXTS as GACHA_TEXTS
        for g in GACHA_ITEMS:
            names["HARMONIE_LWSG.%s" % g["id"]] = GACHA_TEXTS["IGUI_LWSG_Name_" + g["id"]][i]
        write(os.path.join(ROOT, "lua", "shared", "Translate", lang, "ItemName.json"),
              json.dumps(names, indent=4, ensure_ascii=False) + "\n")
    write(os.path.join(ROOT, "lua", "shared", "Definitions", "animal", "LWS_PetDefinitions.lua"), pet_definitions())
    # slot names go to IG_UI.json together with the window texts (texts.py), printed for reference
    print("slots:", len(SLOTS), "pieces:", len(CATALOG), "items:", 2 * len(CATALOG), "pets:", len(PETS))


if __name__ == "__main__":
    main()
