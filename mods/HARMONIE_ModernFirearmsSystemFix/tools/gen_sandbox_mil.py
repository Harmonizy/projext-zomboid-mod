#!/usr/bin/env python3
"""HARMONIE - Mercenary Is Life 2.0: Fitness 2.0 sandbox options (owner's design,
section 16) -> 42/media/sandbox-options.txt + Translate EN/TH Sandbox.json.
Defaults must match HMLFit.DEFAULTS (HARMONIE_MIL_FitData.lua). Re-runnable."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(os.path.dirname(HERE), "42", "media")
NS, PAGE = "HARMONIE_ModernFirearmsSystemFix", "HARMONIE_MILFitness"
B, I, D = "boolean", "integer", "double"
OPTS = [
 ("DetailedMuscleSystem", B, True, None, None, "Detailed muscle system", "ระบบกล้ามเนื้อแบบละเอียด",
  "On: the 40-muscle system (postures, caps, cooldowns, minigames). Off: the window starts the game's own exercises instead.",
  "เปิด: ระบบกล้ามเนื้อ 40 จุด (จัดท่า เพดาน cooldown มินิเกม) ปิด: หน้าต่างจะเริ่มท่าออกกำลังกายเดิมของเกมแทน"),
 ("PostureEditorEnabled", B, True, None, None, "Posture editor", "ตัวจัดท่าทาง",
  "On: the posture changes which muscles work and the posture quality. Off: every exercise uses its standard posture.",
  "เปิด: ท่าทางเปลี่ยนกล้ามเนื้อที่ทำงานและคุณภาพท่า ปิด: ทุกท่าใช้ท่ามาตรฐาน"),
 ("MuscleTargetingEnabled", B, True, None, None, "Target muscle", "เลือกกล้ามเนื้อเป้าหมาย",
  "Lets the player pick a target muscle and see how accurately the posture hits it.", "ให้ผู้เล่นเลือกกล้ามเนื้อเป้าหมายและดูว่าท่าทางตรงเป้าแค่ไหน"),
 ("MuscleCooldownEnabled", B, True, None, None, "Muscle cooldowns", "Cooldown ของกล้ามเนื้อ",
  "A full muscle rests before it takes XP again.", "กล้ามเนื้อที่ได้ XP เต็มต้องพักก่อนจะรับ XP ใหม่"),
 ("MuscleXPCapEnabled", B, True, None, None, "Muscle XP caps", "เพดาน XP ของกล้ามเนื้อ",
  "Each muscle takes at most its cap per recovery cycle.", "กล้ามเนื้อแต่ละจุดรับ XP ได้ไม่เกินเพดานต่อรอบการฟื้นตัว"),
 ("SharedMuscleFatigueEnabled", B, True, None, None, "Shared group fatigue", "ความล้าร่วมของกลุ่มกล้ามเนื้อ",
  "Muscles of one group (upper / middle / lower chest...) share a fatigue, so changing the posture is not a fresh muscle.",
  "กล้ามเนื้อกลุ่มเดียวกัน (อกบน กลาง ล่าง ...) มีความล้าร่วมกัน การเปลี่ยนท่าจึงไม่ได้กล้ามเนื้อสดใหม่"),
 ("MuscleXPOverflow", B, False, None, None, "Pass on XP of full muscles", "โอน XP ของกล้ามเนื้อที่เต็ม",
  "Off (recommended): the XP a full or resting muscle can not take is lost. On: it goes to the other muscles of the exercise.",
  "ปิด (แนะนำ): XP ที่กล้ามเนื้อเต็มหรือกำลังพักรับไม่ได้จะหายไป เปิด: ส่งต่อให้กล้ามเนื้ออื่นของท่านั้น"),
 ("MuscleXPOnCooldown", I, 0, 0, 100, "XP while resting (percent)", "XP ระหว่างพัก (เปอร์เซ็นต์)",
  "How much XP a resting muscle still takes, in percent (0 = none).", "กล้ามเนื้อที่กำลังพักยังได้ XP กี่เปอร์เซ็นต์ (0 = ไม่ได้เลย)"),
 ("MuscleXPMultiplier", D, 1.0, 0.0, 10.0, "Muscle XP multiplier", "ตัวคูณ XP กล้ามเนื้อ", "Multiplies every rep's XP.", "คูณ XP ของทุกครั้งที่ทำ"),
 ("MuscleXPCapMultiplier", D, 1.0, 0.1, 10.0, "Muscle cap multiplier", "ตัวคูณเพดาน XP", "Multiplies every muscle's cap per cycle.", "คูณเพดาน XP ต่อรอบของกล้ามเนื้อทุกจุด"),
 ("MuscleCooldownMultiplier", D, 1.0, 0.0, 10.0, "Cooldown multiplier", "ตัวคูณเวลาพัก", "Multiplies every cooldown.", "คูณเวลาพักของทุกกล้ามเนื้อ"),
 ("LargeMuscleCooldownHours", I, 8, 0, 72, "Large muscle cooldown (game hours)", "เวลาพักกล้ามเนื้อใหญ่ (ชั่วโมงในเกม)", "Middle chest, lats, gluteus maximus, quads, biceps femoris.", "อกกลาง ปีกหลัง สะโพกมัดใหญ่ ต้นขาหน้า ต้นขาหลังด้านนอก"),
 ("MediumMuscleCooldownHours", I, 6, 0, 72, "Medium muscle cooldown (game hours)", "เวลาพักกล้ามเนื้อกลาง (ชั่วโมงในเกม)", "Most muscles.", "กล้ามเนื้อส่วนใหญ่"),
 ("SmallMuscleCooldownHours", I, 4, 0, 72, "Small muscle cooldown (game hours)", "เวลาพักกล้ามเนื้อเล็ก (ชั่วโมงในเกม)", "Forearms, brachialis, small heads, calves (soleus), shins.", "แขนท่อนล่าง กล้ามเนื้อมัดเล็ก น่องชั้นลึก หน้าแข้ง"),
 ("StabilizerCooldownHours", I, 3, 0, 72, "Stabiliser cooldown (game hours)", "เวลาพักกล้ามเนื้อพยุง (ชั่วโมงในเกม)", "Serratus, rotator cuff, transversus abdominis.", "กล้ามเนื้อด้านข้างซี่โครง รอบข้อไหล่ หน้าท้องชั้นลึก"),
 ("EnduranceDrainMultiplier", D, 1.0, 0.0, 10.0, "Endurance cost multiplier", "ตัวคูณความอึดที่เสีย", "Multiplies the endurance each rep or hold costs (1 = as fast as the game's push-ups, per second).", "คูณความอึดที่เสียในแต่ละครั้งหรือแต่ละช่วงที่ค้างท่า (1 = เร็วเท่าวิดพื้นของเกม ต่อวินาที)"),
 ("PostureDifficultyMultiplier", D, 1.0, 0.1, 5.0, "Posture strictness", "ความเข้มงวดของท่าทาง", "How much a posture outside its safe range lowers the posture quality.", "ท่าที่เกินช่วงปลอดภัยทำให้คุณภาพท่าลดลงมากแค่ไหน"),
 ("PostureDriftEnabled", B, True, None, None, "Form drift", "ฟอร์มเคลื่อนตามความล้า", "The form slowly drifts with fatigue and must be corrected.", "ฟอร์มค่อยๆ เคลื่อนตามความล้า และต้องคอยแก้"),
 ("MusclePermanentBonusEnabled", B, True, None, None, "Muscle bonuses", "โบนัสจากกล้ามเนื้อ", "Muscle levels give small endurance bonuses.", "เลเวลกล้ามเนื้อให้โบนัสความอึดเล็กน้อย"),
 ("MuscleRecommendationEnabled", B, True, None, None, "Recommended exercises", "แนะนำท่าออกกำลังกาย", "The exercise list can show the exercises that give the most XP now.", "รายการท่าแสดงท่าที่ได้ XP มากที่สุดตอนนี้"),
 ("SaveCustomPostures", B, True, None, None, "Saved postures", "บันทึกท่าทางเอง", "Players may save 3 postures per exercise (on their computer).", "ผู้เล่นบันทึกท่าได้ 3 ท่าต่อการออกกำลังกาย (เก็บในเครื่องของผู้เล่น)"),
 ("UnlimitedWorkoutDuration", B, True, None, None, "Unlimited workout", "ออกกำลังกายได้ไม่จำกัดเวลา", "Off: an exercise ends after 60 game minutes.", "ปิด: การออกกำลังกายจบเองเมื่อครบ 60 นาทีในเกม"),
 ("StiffnessMultiplier", D, 1.0, 0.0, 10.0, "Stiffness after exercise", "ความปวดเมื่อยหลังออกกำลังกาย",
  "The game's own stiffness: 1 = as much as a vanilla set that tires you as much (aches start about 12 game hours later). 0 = none.",
  "ความปวดเมื่อยแบบของเกม: 1 = เท่ากับเซ็ตของเกมที่เหนื่อยเท่ากัน (เริ่มปวดราว 12 ชั่วโมงในเกมหลังฝึก) 0 = ไม่ปวด"),
 ("VanillaXPEfficiency", D, 1.7, 0.0, 10.0, "Strength / Fitness XP against the game's push-ups", "XP ความแข็งแรง / ความฟิต เทียบกับวิดพื้นของเกม",
  "A set spends endurance as fast as the game's push-ups and stops at the same tiredness (it lasts as long). Done perfectly it gives this many times the push-ups' XP for the same time, split by the exercise. 1 = the same as the game.",
  "หนึ่งเซ็ตใช้ความอึดเร็วเท่าวิดพื้นของเกม และหยุดที่ระดับเหนื่อยเดียวกัน (ใช้เวลาเท่ากัน) ถ้าทำได้สมบูรณ์จะได้ XP เป็นกี่เท่าของวิดพื้นของเกมในเวลาเท่ากัน แบ่งให้สองสกิลตามท่า 1 = เท่ากับเกม"),
]
lines = ["VERSION = 1,", ""]
for name, typ, dflt, lo, hi, *_ in OPTS:
    lines.append("option %s.%s" % (NS, name))
    lines.append("{")
    lines.append("    type = %s," % typ)
    if typ != B:
        lines.append("    min = %s," % lo)
        lines.append("    max = %s," % hi)
    lines.append("    default = %s," % (("true" if dflt else "false") if typ == B else dflt))
    lines.append("    page = %s," % PAGE)
    lines.append("    translation = %s_%s," % (NS, name))
    lines.append("}")
    lines.append("")
open(os.path.join(MOD, "sandbox-options.txt"), "w", encoding="utf-8").write("\n".join(lines))
for i, lang in enumerate(("EN", "TH")):
    d = {"Sandbox_" + PAGE: ("Mercenary Is Life: Fitness", "Mercenary Is Life: ฟิตเนส")[i]}
    for name, typ, dflt, lo, hi, en, th, ten, tth in OPTS:
        d["Sandbox_%s_%s" % (NS, name)] = (en, th)[i]
        d["Sandbox_%s_%s_tooltip" % (NS, name)] = (ten, tth)[i]
    p = os.path.join(MOD, "lua", "shared", "Translate", lang, "Sandbox.json")
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=4)
        f.write("\n")
print(len(OPTS), "options")
