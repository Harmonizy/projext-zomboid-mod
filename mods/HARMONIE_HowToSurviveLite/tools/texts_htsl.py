"""How to Survive LITE: every text and the sandbox page. Edit here, then run
    python3 mods/HARMONIE_HowToSurviveLite/tools/texts_htsl.py
Writes sandbox-options.txt and Translate/{EN,TH}/*.json. The game picks the
file by the key's prefix, so each key goes to its own file."""
import json, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "42", "media")
T = {  # key: (EN, TH)
 "ContextMenu_HTSL_Use": ("Use as medicine", "ใช้รักษา"),
 "IGUI_HTSL_Med_antibiotic": ("Antibiotics", "ยาปฏิชีวนะ"),
 "IGUI_HTSL_Med_garlic": ("Garlic", "กระเทียม"),
 "IGUI_HTSL_Med_mallow": ("Common mallow", "คอมมอนมัลโลว์"),
 "IGUI_HTSL_Med_warmcup": ("Hot drink, soup, honey, lemon, orange", "เครื่องดื่มร้อน ซุป น้ำผึ้ง เลมอน ส้ม"),
 "IGUI_HTSL_Menu_garlic": ("One dose of a garlic course. A slow herbal stand-in for antibiotics.", "1 โดสของคอร์สกระเทียม ใช้แทนยาปฏิชีวนะได้ แต่ใช้เวลานานกว่า"),
 "IGUI_HTSL_Menu_mallow": ("Heals a cold at once. Too weak for pneumonia.", "รักษาหวัดหายทันที แต่แรงไม่พอสำหรับปอดบวม"),
 "IGUI_HTSL_Ill_respiratory_1": ("Cold", "หวัด"),
 "IGUI_HTSL_Ill_respiratory_1_desc": ("Less stamina, tired sooner. Your sneezes can be heard.", "แรงสูงสุดลดลง เหนื่อยเร็วขึ้น และจามเสียงดังจนซอมบี้ได้ยิน"),
 "IGUI_HTSL_Ill_respiratory_2": ("Pneumonia", "ปอดบวม"),
 "IGUI_HTSL_Ill_respiratory_2_desc": ("Half your stamina, always tired, loud coughs. Health slowly falls.", "แรงเหลือราวครึ่งเดียว เหนื่อยตลอด ไอเสียงดัง และเลือดค่อยๆ ลด"),
 "IGUI_HTSL_Cure": ("Heals it (any one): %1", "รักษาด้วย (อย่างใดอย่างหนึ่ง): %1"),
 "IGUI_HTSL_Rest": ("Or rest, warm and dry: about %1 h of sleep to go", "หรือพักในที่แห้งและอุ่น: เหลือนอนอีกราว %1 ชม."),
 "IGUI_HTSL_Aid": ("Gets well sooner with: %1", "หายเร็วขึ้นด้วย: %1"),
 "IGUI_HTSL_Held": ("The %1 course is holding it: it will not get worse.", "คอร์ส%1คุมอาการไว้อยู่ จะไม่แย่ลง"),
 "IGUI_HTSL_Worse": ("Gets worse if left alone, twice as fast while wet and cold.", "ปล่อยไว้จะแย่ลง ถ้ายังตัวเปียกและหนาวจะแย่ลงเร็ว 2 เท่า"),
 "IGUI_HTSL_CourseTitle": ("%1 %2", "%1 %2"),
 "IGUI_HTSL_CourseDesc": ("Too early does not count. Too late loses one dose.", "กินก่อนเวลาจะไม่นับ กินช้าเกินไปจะเสีย 1 โดส"),
 "IGUI_HTSL_NextIn": ("Next dose in %1 h", "โดสถัดไปในอีก %1 ชม."),
 "IGUI_HTSL_NextNow": ("Take the next dose now (within %1 h)", "กินโดสถัดไปได้แล้ว (ภายใน %1 ชม.)"),
 "IGUI_HTSL_DoneTitle": ("%1: course complete", "%1: ครบคอร์ส"),
 "IGUI_HTSL_DoneDesc": ("Heals every illness it works on. Lasts %1 h more.", "รักษาทุกโรคที่ใช้ยานี้ได้ ออกฤทธิ์อีก %1 ชม."),
 "IGUI_HTSL_No_wait": ("One moment, waiting for the server.", "รอข้อมูลจากเซิร์ฟเวอร์สักครู่"),
 "IGUI_HTSL_No_rotten": ("It is rotten.", "เน่าแล้ว ใช้ไม่ได้"),
 "IGUI_HTSL_No_done": ("The course is complete already.", "ครบคอร์สแล้ว"),
 "IGUI_HTSL_No_well": ("Nothing this would treat.", "ไม่มีโรคที่ต้องใช้สิ่งนี้"),
 "IGUI_HTSL_Say_warn_respiratory": ("Wet and freezing... I will catch a cold.", "ทั้งเปียกทั้งหนาว... เดี๋ยวได้เป็นหวัดแน่"),
 "IGUI_HTSL_Say_ill_respiratory": ("I have caught a cold.", "เป็นหวัดเข้าแล้ว"),
 "IGUI_HTSL_Say_worse_respiratory": ("My chest hurts... this is more than a cold.", "เจ็บหน้าอก... นี่ไม่ใช่แค่หวัดแล้ว"),
 "IGUI_HTSL_Say_well_respiratory": ("I can breathe again.", "หายใจโล่งแล้ว"),
 "IGUI_HTSL_Say_noise_respiratory": ("*cough*", "แค่กๆ"),
 "IGUI_HTSL_Say_missed": ("I am late with my medicine (%1).", "กินยาช้าไป เสียไป 1 โดส (%1)"),
 "IGUI_HTSL_Say_dose": ("%1: dose %2", "%1: โดสที่ %2"),
 "IGUI_HTSL_Say_course": ("%1: that was the last dose.", "%1: ครบคอร์สแล้ว"),
 "IGUI_HTSL_Say_cured": ("%1 did it.", "%1ได้ผล"),
 "IGUI_HTSL_Say_early": ("Too early, that dose does not count (%1).", "ยังไม่ถึงเวลา โดสนี้ไม่นับ (%1)"),
 "IGUI_HTSL_Say_already": ("I have finished that course already (%1).", "ครบคอร์สอยู่แล้ว (%1)"),
 "IGUI_HTSL_Say_aid": ("That feels better.", "ค่อยยังชั่วขึ้นหน่อย"),
 "IGUI_HTSL_Say_aidWait": ("Another one so soon does not help.", "กินซ้ำเร็วไปก็ไม่ช่วยเพิ่ม"),
 "IGUI_HTSL_Say_weak": ("%1 is not strong enough for this.", "%1แรงไม่พอสำหรับอาการนี้"),
 "IGUI_HTSL_Say_useless": ("%1 does nothing for me now.", "%1ไม่ช่วยอะไรตอนนี้"),
 "Sandbox_HARMONIE_HTSL": ("HARMONIE - How to Survive LITE", "HARMONIE - How to Survive LITE"),
}
SB = [  # name, type, default, min, max, EN, TH, EN tip, TH tip
 ("Enabled", "boolean", True, 0, 0, "Mod on", "เปิดม็อด", "Off: no illness, no medicine moodles.", "ปิด: ไม่มีโรคและไม่มี moodle ยา"),
 ("Respiratory", "boolean", True, 0, 0, "Cold and pneumonia", "หวัดและปอดบวม", "Off: the game's own cold is left as it is.", "ปิด: ใช้หวัดของเกมเดิม"),
 ("HealthFloor", "integer", 40, 0, 60, "Illness: health stops falling at", "โรคลดเลือดต่ำสุดถึง", "0: an illness can kill.", "0: โรคทำให้ตายได้"),
 ("CauseSpeed", "integer", 100, 10, 500, "Falling ill: speed (percent)", "ความเร็วในการป่วย (เปอร์เซ็นต์)", "Lower: you can stay in the cause longer.", "น้อยลง: ทนอยู่กับสาเหตุได้นานขึ้น"),
 ("WorsenSpeed", "integer", 100, 0, 500, "Getting worse: speed (percent)", "ความเร็วที่อาการแย่ลง (เปอร์เซ็นต์)", "0: an illness never gets worse.", "0: อาการไม่แย่ลงเลย"),
 ("DoseCount", "integer", 100, 25, 300, "Doses in a course (percent)", "จำนวนโดสต่อคอร์ส (เปอร์เซ็นต์)", "100: antibiotics 4 doses, garlic 6.", "100: ยาปฏิชีวนะ 4 โดส กระเทียม 6 โดส"),
]
o = "VERSION = 1,\n"
for n, ty, d, lo, hi, en, th, ten, tth in SB:
    rng = "" if ty == "boolean" else f"    min = {lo},\n    max = {hi},\n"
    o += f"\noption HARMONIE_HTSL.{n}\n{{\n    type = {ty},\n{rng}    default = {str(d).lower()},\n    page = HARMONIE_HTSL,\n    translation = HTSL_{n},\n}}\n"
    T["Sandbox_HTSL_" + n] = (en, th); T["Sandbox_HTSL_" + n + "_tooltip"] = (ten, tth)
open(os.path.join(OUT, "sandbox-options.txt"), "w").write(o)
# MoodleFramework asks for these names; the real texts are set while playing
for m, side, key in (("HTSL_Respiratory", "Bad", "Ill_respiratory_1"), ("HTSL_Course_antibiotic", "Good", "Med_antibiotic"), ("HTSL_Course_garlic", "Good", "Med_garlic")):
    for lv in range(1, 5):
        T[f"Moodles_{m}_{side}_lvl{lv}"] = T["IGUI_HTSL_" + key]
        T[f"Moodles_{m}_{side}_desc_lvl{lv}"] = ("HARMONIE - How to Survive LITE",) * 2
FILE = {"ContextMenu": "ContextMenu", "IGUI": "IG_UI", "Sandbox": "Sandbox", "Moodles": "Moodles"}
for i, lang in enumerate(("EN", "TH")):
    d = os.path.join(OUT, "lua", "shared", "Translate", lang); os.makedirs(d, exist_ok=True)
    for pre, f in FILE.items():
        rows = {k: v[i] for k, v in T.items() if k.split("_")[0] == pre}
        open(os.path.join(d, f + ".json"), "w", encoding="utf-8").write(json.dumps(rows, ensure_ascii=False, indent=4) + "\n")
print(len(T), "texts,", len(SB), "options")
