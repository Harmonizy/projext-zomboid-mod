"""How to Survive LITE: every text and the sandbox page. Edit here, then run
    python3 mods/HARMONIE_HowToSurviveLite/tools/texts_htsl.py
Writes sandbox-options.txt and Translate/{EN,TH}/*.json. The game picks the
file by the key's prefix, so each key goes to its own file."""
import json, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "42", "media")
T = {  # key: (EN, TH)
 "ContextMenu_HTSL_Use": ("Use as medicine", "ใช้รักษา"),
 "IGUI_HTSL_Tip_dust": ("Washes the radioactive dust off", "ล้างฝุ่นกัมมันตรังสีออกจากตัว"),
 "IGUI_HTSL_Say_dust": ("Radioactive dust all over me. I must wash.", "ฝุ่นรังสีเกาะเต็มตัว ต้องรีบล้างตัว"),
 "IGUI_HTSL_Say_dustoff": ("The dust is off.", "ล้างฝุ่นรังสีออกหมดแล้ว"),
 "IGUI_HTSL_Say_hands": ("I should have washed my hands first.", "น่าจะล้างมือก่อนกิน"),
 "IGUI_HTSL_Say_bloody": ("Blood everywhere. Someone should clean this.", "เลือดเต็มไปหมด ต้องทำความสะอาดแล้ว"),
 "IGUI_HTSL_Say_filthy": ("What a filthy place.", "ที่นี่สกปรกมาก"),
 "IGUI_HTSL_No_rotten": ("It is rotten.", "เน่าแล้ว ใช้ไม่ได้"),
 "IGUI_HTSL_No_empty": ("Not enough of it left.", "เหลือไม่พอใช้"),
 "IGUI_HTSL_No_weak": ("Not strong enough for this stage.", "แรงไม่พอสำหรับอาการระยะนี้"),
 "IGUI_HTSL_No_server": ("One moment, waiting for the server.", "รอข้อมูลจากเซิร์ฟเวอร์สักครู่"),
 "IGUI_HTSL_Say_well": ("I am over it (%1).", "หายดีแล้ว (%1)"),
 "IGUI_HTSL_No_well": ("Nothing this would treat.", "ไม่มีโรคที่ต้องใช้สิ่งนี้"),
 "Sandbox_HARMONIE_HTSL": ("HARMONIE - How to Survive LITE", "HARMONIE - How to Survive LITE"),
 "IGUI_HTSL_Left": ("Time left: %1 h of %2 h", "เวลาที่เหลือ: %1 จาก %2 ชม."),
 "IGUI_HTSL_LastOne": ("Goes away when the time is over. Treatment makes it shorter.", "ครบเวลาแล้วหาย การรักษาช่วยให้หายเร็วขึ้น"),
 "IGUI_HTSL_Treated": ("Status: TREATED. It goes away when the time is over.", "สถานะ: รักษาแล้ว ครบเวลาแล้วหาย"),
 "IGUI_HTSL_Untreated": ("Status: NOT TREATED. Treatment so far %1 h, needed %2 h.", "สถานะ: ยังไม่ได้รักษา รักษาไปแล้ว %1 จากที่ต้องการ %2 ชม."),
 "IGUI_HTSL_Next": ("If the time runs out like this you also get: %1", "ถ้าหมดเวลาทั้งแบบนี้ จะเป็นโรคนี้เพิ่ม: %1"),
 "IGUI_HTSL_Heals": ("Treatment (hours off each time):", "การรักษา (ลดเวลาโรคต่อครั้ง):"),
 "IGUI_HTSL_HealItem": ("%1 -%2 h", "%1 -%2 ชม."),
 "IGUI_HTSL_HealCool": ("%1 -%2 h (wait %3 h)", "%1 -%2 ชม. (รอ %3 ชม.)"),
 "IGUI_HTSL_Eases": ("Relief:", "บรรเทาอาการ:"),
 "IGUI_HTSL_EaseBy": ("%1: %2", "%1: %2"),
 "IGUI_HTSL_Again": ("If its bar fills up again the time starts over.", "ถ้าหลอดของโรคนี้เต็มอีกครั้ง เวลาจะเริ่มนับใหม่"),
 "IGUI_HTSL_DoesHeal": ("%1: -%2 h", "%1: ลดเวลา %2 ชม."),
 "IGUI_HTSL_DoesGauge": ("Bar of %1: -%2", "หลอด%1: ลด %2"),
 "IGUI_HTSL_DoesEase": ("%1: -%2 for %3 h", "%1: ลด %2 นาน %3 ชม."),
 "IGUI_HTSL_CoolTitle": ("Wait: %1", "รอใช้ซ้ำ: %1"),
 "IGUI_HTSL_CoolLeft": ("Works again in %1 h (cooldown %2 h)", "ใช้ได้ผลอีกครั้งใน %1 ชม. (คูลดาวน์ %2 ชม.)"),
 "IGUI_HTSL_CoolNext": ("Next time it does:", "ครั้งหน้าจะได้ผล:"),
 "IGUI_HTSL_CoolAbuse": ("Swallowed before that: no effect, and addiction +%1", "ถ้ากินก่อนครบเวลา: ไม่ได้ผล และหลอดติดยา +%1"),
 "IGUI_HTSL_Kind_modern": ("Modern medicine: strong, short wait, cannot be made", "ยาแผนปัจจุบัน: แรง รอสั้น แต่สร้างเองไม่ได้"),
 "IGUI_HTSL_Kind_skin": ("Modern medicine for the skin: strong, short wait", "ยาแผนปัจจุบันใช้ภายนอก: แรง รอสั้น"),
 "IGUI_HTSL_Kind_fresh": ("Fresh herb: strong, longest wait, can be grown", "สมุนไพรสด: แรง แต่รอนานที่สุด ปลูกหรือเก็บเองได้"),
 "IGUI_HTSL_Kind_trad": ("Traditional medicine: weaker, medium wait, keeps for long", "ยาแผนโบราณ: อ่อนกว่าแบบสด รอปานกลาง เก็บได้นาน"),
 "IGUI_HTSL_Kind_poultice": ("Poultice: made by hand, long wait", "ยาพอก: ทำเองได้ รอนาน"),
 "IGUI_HTSL_Kind_food": ("Food: weak, easy to find", "อาหารและเครื่องดื่ม: อ่อน แต่หาง่าย"),
 "IGUI_HTSL_Kind_care": ("Care: not something you eat", "การบำบัด: ไม่ใช่การกิน"),
 "IGUI_HTSL_EaseTitle": ("Working: %1", "กำลังออกฤทธิ์: %1"),
 "IGUI_HTSL_EaseLeft": ("%1 h left of %2 h", "เหลือ %1 จาก %2 ชม."),
 "IGUI_HTSL_EaseSym": ("%1: -%2", "%1: ลดลง %2"),
 "IGUI_HTSL_RestDesc": ("Counts as treatment while it lasts:", "นับเป็นการรักษาตลอดเวลาที่ทำอยู่:"),
 "IGUI_HTSL_RestIll": ("%1: -%2 h more every hour", "%1: ลดเพิ่มอีก %2 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_No_cool": ("Used not long ago. Works again in %1 h.", "เพิ่งใช้ไป ใช้ได้ผลอีกครั้งใน %1 ชม."),
 "IGUI_HTSL_Tip_cd": ("Then wait %1 h", "ใช้แล้วต้องรอ %1 ชม."),
 "IGUI_HTSL_Say_heal": ("%1: %2 hours less to be ill.", "%1: ลดเวลาป่วยไป %2 ชม."),
 "IGUI_HTSL_Say_ease": ("%1: that is better.", "%1: ค่อยยังชั่วขึ้นหน่อย"),
 "IGUI_HTSL_Say_abuse": ("Too soon for another one (%1). This gets to be a habit...", "กินซ้ำเร็วเกินไป (%1) แบบนี้จะติดยาเอานะ..."),
 "IGUI_HTSL_Say_again": ("It starts all over again (%1).", "อาการกลับมาเริ่มใหม่อีกแล้ว (%1)"),
 "IGUI_HTSL_Rest_sleep": ("Sleep, warm and dry: %1 h more off every hour", "นอนพักในที่แห้งและอุ่น: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_sleep": ("Resting", "กำลังพักผ่อน"),
 "IGUI_HTSL_Rest_dressed": ("All wounds clean and bandaged: %1 h more off every hour", "ฆ่าเชื้อหรือพันผ้าสะอาดทุกแผล: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_dressed": ("Wounds are clean", "แผลสะอาดดี"),
 "IGUI_HTSL_Rest_air": ("Fresh air, away from corpses, blood and fumes: %1 h more off every hour", "อยู่ในอากาศบริสุทธิ์ ห่างจากศพ เลือด และควัน: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_air": ("Fresh air", "อากาศบริสุทธิ์"),
 "IGUI_HTSL_Rest_clean": ("Washed and clean: %1 h more off every hour", "อาบน้ำและรักษาตัวให้สะอาด: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_clean": ("Clean body", "ตัวสะอาด"),
 "IGUI_HTSL_Rest_nocaf": ("No coffee or caffeine for 12 h: %1 h more off every hour", "งดกาแฟและคาเฟอีน 12 ชม. ขึ้นไป: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_nocaf": ("No caffeine", "งดคาเฟอีนอยู่"),
 "IGUI_HTSL_Rest_nopills": ("No pill too soon for 12 h: %1 h more off every hour", "ไม่กินยาก่อนครบคูลดาวน์ 12 ชม. ขึ้นไป: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_nopills": ("Staying off the pills", "กำลังเลิกยา"),
 "IGUI_HTSL_Rest_rad": ("Dust washed off, away from radiation: %1 h more off every hour", "ล้างฝุ่นรังสีออกและอยู่ห่างจากรังสี: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_rad": ("Away from radiation", "ปลอดรังสี"),
 "IGUI_HTSL_Sym_pain": ("Pain", "ปวด"),
 "IGUI_HTSL_Sym_stamina": ("Weakness", "แรงลด"),
 "IGUI_HTSL_Sym_tired": ("Tiredness", "ง่วง เหนื่อย"),
 "IGUI_HTSL_Sym_thirst": ("Thirst", "กระหายน้ำ"),
 "IGUI_HTSL_Sym_hunger": ("Hunger", "หิวเร็ว"),
 "IGUI_HTSL_Sym_stress": ("Stress", "เครียด"),
 "IGUI_HTSL_Sym_sad": ("Sadness", "หดหู่"),
 "IGUI_HTSL_Sym_panic": ("Panic", "ตื่นตระหนก"),
 "IGUI_HTSL_Sym_cough": ("Loud coughs", "เสียงไอจาม"),
 "IGUI_HTSL_Sym_talk": ("Talking aloud", "เสียงเพ้อ"),
 "IGUI_HTSL_Sym_bleed": ("Falling health", "เลือดลด"),
}
# treatments: id: (EN, TH)
MED = {
 "antibiotic": ("Antibiotics", "ยาปฏิชีวนะ"), "painkiller": ("Painkillers", "ยาแก้ปวด"), "antidep": ("Antidepressants", "ยาต้านซึมเศร้า"), "sleeping": ("Sleeping pills", "ยานอนหลับ"),
 "beta": ("Beta blockers", "เบต้าบล็อกเกอร์"), "caffeine": ("Caffeine pills", "ยาคาเฟอีน"), "disinfect": ("Disinfectant", "น้ำยาฆ่าเชื้อ"), "wipes": ("Alcohol wipes", "แผ่นเช็ดแอลกอฮอล์"),
 "garlicF": ("Fresh garlic", "กระเทียมสด"), "mallowF": ("Fresh common mallow", "คอมมอนมัลโลว์สด"), "sageF": ("Fresh sage", "เซจสด"), "lemongrass": ("Lemongrass", "ตะไคร้"),
 "oreganoF": ("Fresh oregano", "ออริกาโนสด"), "chamomileF": ("Fresh chamomile", "คาโมมายล์สด"), "lavenderF": ("Fresh lavender", "ลาเวนเดอร์สด"), "ginseng": ("Ginseng", "โสม"),
 "nettle": ("Nettles", "ตำแย"), "rosehip": ("Rose hips", "ผลกุหลาบป่า"), "mintF": ("Fresh mint", "มินต์สด"),
 "garlicD": ("Dried garlic", "กระเทียมแห้ง"), "mallowD": ("Dried common mallow", "คอมมอนมัลโลว์แห้ง"), "sageD": ("Dried sage", "เซจแห้ง"), "oreganoD": ("Dried oregano", "ออริกาโนแห้ง"),
 "chamomileD": ("Dried chamomile", "คาโมมายล์แห้ง"), "lavenderD": ("Dried lavender", "ลาเวนเดอร์แห้ง"), "mintD": ("Dried mint", "มินต์แห้ง"), "charcoal": ("Charcoal", "ถ่าน"),
 "garlicP": ("Wild garlic poultice", "ยาพอกกระเทียมป่า"), "plantainP": ("Plantain poultice", "ยาพอกแพลนเทน"), "comfreyP": ("Comfrey poultice", "ยาพอกคอมฟรีย์"),
 "honey": ("Honey", "น้ำผึ้ง"), "hotdrink": ("Hot drink", "เครื่องดื่มร้อน"), "soup": ("Soup", "ซุป"), "citrus": ("Lemon or orange", "เลมอนหรือส้ม"), "rice": ("Bowl of rice", "ข้าว"),
 "crackers": ("Crackers", "แครกเกอร์"), "banana": ("Banana", "กล้วย"), "yoghurt": ("Yogurt", "โยเกิร์ต"), "ginger": ("Ginger", "ขิง"), "juice": ("Juice or watermelon", "น้ำผลไม้หรือแตงโม"),
 "milk": ("Milk", "นม"), "pumpkinseed": ("Pumpkin seeds", "เมล็ดฟักทอง"), "onion": ("Onion", "หัวหอม"), "seaweed": ("Seaweed", "สาหร่าย"), "chocolate": ("Chocolate", "ช็อกโกแลต"),
 "coffee": ("Coffee", "กาแฟ"), "liquor": ("Strong liquor", "เหล้าแรงๆ"), "tobacco": ("Tobacco", "บุหรี่หรือยาเส้น"), "soap": ("Soap", "สบู่"), "vinegar": ("Vinegar", "น้ำส้มสายชู"),
 "bakingsoda": ("Baking soda", "เบกกิ้งโซดา"), "coldpack": ("Cold pack", "โคลด์แพ็ก"), "maggots": ("Maggots", "หนอนแมลงวัน"), "plush": ("Hugging a soft toy", "กอดตุ๊กตา"),
}
# illnesses: option, sandbox tip, stages [(name, what it does)], warn, ill, worse, noise
ILL = {
 "respiratory": ("Respiratory", ("Cold and pneumonia", "หวัดและปอดบวม"), ("From being wet in the cold.", "จากตัวเปียกในที่หนาว"), [
   (("Cold", "หวัด"), ("Less stamina, tired sooner. Your sneezes can be heard.", "แรงสูงสุดลดลง เหนื่อยเร็วขึ้น และจามเสียงดังจนซอมบี้ได้ยิน")),
   (("Pneumonia", "ปอดบวม"), ("Half your stamina, always tired, loud coughs. Health slowly falls.", "แรงเหลือราวครึ่งเดียว เหนื่อยตลอด ไอเสียงดัง และเลือดค่อยๆ ลด"))],
   ("Wet and freezing... I will catch a cold.", "ทั้งเปียกทั้งหนาว... เดี๋ยวได้เป็นหวัดแน่"), ("I have caught a cold.", "เป็นหวัดเข้าแล้ว"),
   ("My chest hurts... this is more than a cold.", "เจ็บหน้าอก... นี่ไม่ใช่แค่หวัดแล้ว"), ("*cough*", "แค่กๆ")),
 "wound": ("Wound", ("Wound infection", "แผลติดเชื้อ"), ("From wounds without a clean bandage.", "จากแผลที่ไม่ได้พันผ้าสะอาด"), [
   (("Infected wound", "แผลติดเชื้อ"), ("The wound throbs with pain.", "แผลปวดตุบๆ ตลอดเวลา")),
   (("Spreading infection", "แผลอักเสบลุกลาม"), ("Pain, less stamina. Health slowly falls.", "ปวดมากขึ้น แรงลดลง และเลือดค่อยๆ ลด")),
   (("Blood poisoning", "ติดเชื้อในกระแสเลือด"), ("Strong pain, half your stamina. Health falls fast.", "ปวดมาก แรงเหลือครึ่งเดียว และเลือดลดเร็ว"))],
   ("This wound needs a clean bandage.", "แผลนี้ต้องพันผ้าสะอาดแล้ว"), ("The wound is hot and red.", "แผลแดงและร้อน ติดเชื้อแล้ว"),
   ("The redness is spreading...", "รอยแดงลามออกไปเรื่อยๆ..."), None),
 "gut": ("Gut", ("Stomach infection", "ท้องเสีย"), ("From rotten or raw food, dirty water, dirty hands and rubbish around.", "จากอาหารเน่า อาหารดิบ น้ำสกปรก มือสกปรก และขยะรอบตัว"), [
   (("Upset stomach", "ท้องเสีย"), ("Thirsty and hungry sooner, less stamina.", "หิวและกระหายน้ำเร็วขึ้น แรงลดลง")),
   (("Enteritis", "ลำไส้อักเสบ"), ("Belly pain, thirst, less stamina. Health slowly falls.", "ปวดท้อง กระหายน้ำ แรงลดลง และเลือดค่อยๆ ลด")),
   (("Dysentery", "บิด"), ("Very thirsty, stomach cramps, weak. Health slowly falls.", "กระหายน้ำมาก ปวดบิด อ่อนแรง และเลือดค่อยๆ ลด"))],
   ("My stomach does not like that.", "ท้องเริ่มปั่นป่วนแล้ว"), ("I need a toilet. Now.", "ท้องเสียแล้ว ต้องหาห้องน้ำด่วน"),
   ("These cramps are getting bad.", "ปวดบิดหนักขึ้นเรื่อยๆ"), None),
 "toxin": ("Toxin", ("Poisoning", "ได้รับสารพิษ"), ("From poisonous food and generator fumes indoors.", "จากอาหารมีพิษ และควันเครื่องปั่นไฟในอาคาร"), [
   (("Poisoned", "ได้รับสารพิษ"), ("Weak and thirsty.", "อ่อนแรงและกระหายน้ำ")),
   (("Severe poisoning", "พิษรุนแรง"), ("Hardly any strength. Health falls fast.", "แทบไม่มีแรง และเลือดลดเร็ว"))],
   ("The air in here is bad.", "อากาศในนี้ไม่ดีเลย"), ("I have been poisoned.", "โดนพิษเข้าแล้ว"), ("I can hardly stand...", "แทบยืนไม่ไหวแล้ว..."), None),
 "corpse": ("Corpse", ("Corpse sickness", "ป่วยจากศพ"), ("From staying near corpses or in a place full of blood. A mask helps.", "จากการอยู่ใกล้ศพหรือในที่เต็มไปด้วยเลือด ใส่หน้ากากช่วยได้"), [
   (("Corpse sickness", "ป่วยจากกลิ่นศพ"), ("Nauseous and gloomy, less stamina.", "คลื่นไส้ หดหู่ แรงลดลง")),
   (("Corpse fever", "ไข้จากศพ"), ("Fever, weak and tired. Health slowly falls.", "มีไข้ อ่อนแรง เหนื่อย และเลือดค่อยๆ ลด"))],
   ("The smell of the dead is getting to me.", "กลิ่นศพเริ่มทำให้ไม่ไหวแล้ว"), ("I have breathed too much of this.", "สูดกลิ่นศพมากเกินไปแล้ว"),
   ("I am burning up.", "ตัวร้อนไปหมดแล้ว"), None),
 "parasite": ("Parasite", ("Parasites", "พยาธิ"), ("From raw meat and fish.", "จากเนื้อและปลาดิบ"), [
   (("Worms", "พยาธิ"), ("Hungry again much sooner.", "หิวเร็วกว่าปกติมาก")),
   (("Heavy worm infection", "พยาธิรุนแรง"), ("Always hungry, weak and tired. Health slowly falls.", "หิวตลอดเวลา อ่อนแรง เหนื่อย และเลือดค่อยๆ ลด"))],
   ("I should have cooked that.", "น่าจะทำให้สุกก่อน"), ("I eat and eat and stay hungry.", "กินเท่าไหร่ก็ไม่อิ่ม สงสัยมีพยาธิ"),
   ("Something is eating me from the inside.", "เหมือนมีอะไรกินอยู่ข้างใน"), None),
 "scabies": ("Scabies", ("Scabies", "หิด"), ("From staying dirty for days, or living in rubbish.", "จากตัวสกปรกหลายวัน หรืออยู่ในที่เต็มไปด้วยขยะ"), [
   (("Scabies", "หิด"), ("The itching puts you on edge.", "คันจนหงุดหงิด")),
   (("Severe scabies", "หิดรุนแรง"), ("Itching day and night: stressed, sad, sleepless, sore.", "คันทั้งวันทั้งคืน เครียด หดหู่ นอนไม่พอ และแสบผิว"))],
   ("I really need a wash.", "ต้องอาบน้ำแล้วจริงๆ"), ("It itches everywhere!", "คันไปทั้งตัวเลย!"), ("I have scratched myself raw.", "เกาจนถลอกไปหมดแล้ว"), None),
 "tetanus": ("Tetanus", ("Tetanus", "บาดทะยัก"), ("From deep wounds nobody disinfected.", "จากแผลลึกที่ไม่ได้ฆ่าเชื้อ"), [
   (("Tetanus: stiff jaw", "บาดทะยัก: ขากรรไกรแข็ง"), ("Sore muscles, less stamina.", "ปวดเมื่อยกล้ามเนื้อ แรงลดลง")),
   (("Tetanus: cramps", "บาดทะยัก: กล้ามเนื้อเกร็ง"), ("Painful cramps, weak. Health slowly falls.", "กล้ามเนื้อเกร็งเจ็บปวด อ่อนแรง และเลือดค่อยๆ ลด")),
   (("Tetanus: seizures", "บาดทะยัก: ชักเกร็ง"), ("Terrible pain, no strength. Health falls fast.", "ปวดแสนสาหัส ไม่มีแรง และเลือดลดเร็ว"))],
   ("I should disinfect this deep wound.", "แผลลึกแบบนี้ต้องฆ่าเชื้อก่อน"), ("My jaw feels stiff.", "ขากรรไกรเริ่มแข็ง"),
   ("My muscles cramp by themselves!", "กล้ามเนื้อเกร็งเองคุมไม่ได้!"), None),
 "concussion": ("Concussion", ("Concussion", "สมองกระทบกระเทือน"), ("From falls and car crashes.", "จากตกที่สูงและรถชน"), [
   (("Concussion", "สมองกระทบกระเทือน"), ("Headache, tired, less stamina.", "ปวดหัว ง่วง แรงลดลง")),
   (("Severe concussion", "สมองกระทบกระเทือนรุนแรง"), ("Bad headache, very tired, weak.", "ปวดหัวหนัก ง่วงมาก และอ่อนแรง"))],
   ("My head is ringing.", "หัวอื้อไปหมด"), ("I hit my head hard.", "หัวกระแทกแรงมาก"), ("My head is splitting. I must rest.", "ปวดหัวแทบระเบิด ต้องพักแล้ว"), None),
 "delirium": ("Delirium", ("Delirium", "เพ้อ หลอน"), ("From heavy stress or sadness for a long time.", "จากเครียดหรือซึมเศร้าหนักเป็นเวลานาน"), [
   (("Hearing things", "หูแว่ว"), ("Never calm. You hear voices.", "เครียดตลอดเวลา และได้ยินเสียงแว่ว")),
   (("Delirium", "เพ้อหลอน"), ("Panic and stress. You talk aloud and zombies hear it.", "ตื่นตระหนกและเครียด พูดคนเดียวเสียงดังจนซอมบี้ได้ยิน"))],
   ("I cannot take much more of this.", "จะทนไม่ไหวแล้ว"), ("Did you hear that too?", "ได้ยินเสียงนั้นไหม?"), ("They are talking about me.", "พวกมันกำลังพูดถึงฉันอยู่"),
   ("Who is there?!", "ใครอยู่ตรงนั้น?!")),
 "insomnia": ("Insomnia", ("Insomnia", "นอนไม่หลับ"), ("From staying awake exhausted, and caffeine.", "จากฝืนตื่นทั้งที่ง่วงมาก และคาเฟอีน"), [
   (("Insomnia", "นอนไม่หลับ"), ("Tired sooner, on edge.", "ง่วงเร็วขึ้นและหงุดหงิด")),
   (("Chronic insomnia", "นอนไม่หลับเรื้อรัง"), ("Always exhausted, stressed, less stamina.", "อ่อนเพลียตลอด เครียด แรงลดลง"))],
   ("I should have gone to bed long ago.", "ควรเข้านอนไปนานแล้ว"), ("I am tired but I cannot sleep.", "ง่วงแต่นอนไม่หลับ"), ("I have forgotten what sleep is.", "ลืมไปแล้วว่าการนอนเป็นยังไง"), None),
 "painkiller": ("Painkiller", ("Pill addiction", "ติดยา"), ("From taking a pill again before its cooldown is over.", "จากกินยาแผนปัจจุบันซ้ำก่อนครบคูลดาวน์"), [
   (("Pill addiction", "ติดยา"), ("Aching and restless without the pills.", "ไม่ได้ยาแล้วปวดและกระวนกระวาย")),
   (("Withdrawal", "ลงแดง"), ("Pain, stress, sadness, weak.", "ปวด เครียด หดหู่ และอ่อนแรง"))],
   ("I am taking a lot of these.", "กินยานี้เยอะไปแล้วนะ"), ("I need another pill.", "อยากได้ยาอีกเม็ด"), ("I am shaking all over.", "ตัวสั่นไปหมดแล้ว"), None),
 "radiation": ("Radiation", ("Radiation sickness", "ป่วยจากกัมมันตรังสี"), ("Only with THIS WORLD IS DIE: radiation in the body, or dust on the skin without a suit.", "ใช้กับม็อด THIS WORLD IS DIE เท่านั้น: จากรังสีในร่างกาย หรือฝุ่นรังสีบนตัวเมื่อไม่ใส่ชุดป้องกัน"), [
   (("Radiation sickness", "ป่วยจากกัมมันตรังสี"), ("Sick, thirsty and tired, less stamina.", "คลื่นไส้ กระหายน้ำ เหนื่อย แรงลดลง")),
   (("Severe radiation sickness", "ป่วยจากกัมมันตรังสีรุนแรง"), ("Half your stamina, pain. The body cannot fight germs. Health falls fast.", "แรงเหลือไม่ถึงครึ่ง ปวดตามตัว ภูมิคุ้มกันพัง และเลือดลดเร็ว"))],
   ("I taste metal...", "รู้สึกเหมือนมีรสโลหะในปาก..."), ("It is the radiation. I feel sick.", "คลื่นไส้... โดนรังสีเข้าแล้ว"), ("My hair is coming out.", "ผมเริ่มร่วงเป็นกำแล้ว"), None),
}
for g, v in MED.items(): T["IGUI_HTSL_Med_" + g] = v
SB = [  # name, type, default, min, max, EN, TH, EN tip, TH tip
 ("Enabled", "boolean", True, 0, 0, "Mod on", "เปิดม็อด", "Off: no illness, no moodles, no bars.", "ปิด: ไม่มีโรค ไม่มี moodle และไม่มีหลอด"),
 ("HealthFloor", "integer", 40, 0, 60, "Illness: health stops falling at", "โรคลดเลือดต่ำสุดถึง", "0: an illness can kill.", "0: โรคทำให้ตายได้"),
 ("IllnessTime", "integer", 100, 10, 500, "How long illnesses last (percent)", "ระยะเวลาของโรค (เปอร์เซ็นต์)", "100: a cold lasts 48 h.", "100: หวัดนาน 48 ชม."),
 ("TreatedAt", "integer", 50, 5, 100, "Treated at (percent of the time)", "ถือว่ารักษาแล้วเมื่อลดเวลาได้ (เปอร์เซ็นต์)", "Treatment must take off this much, or the next illness follows.", "การรักษาต้องลดเวลาโรคได้เท่านี้ ไม่อย่างนั้นโรคขั้นต่อไปจะตามมา"),
 ("TreatPower", "integer", 100, 10, 500, "Treatment: strength (percent)", "แรงของการรักษา (เปอร์เซ็นต์)", "Hours taken off and bar taken off.", "ชั่วโมงที่ลดได้และค่าที่ลดจากหลอด"),
 ("ReliefPower", "integer", 100, 0, 200, "Relief: strength (percent)", "แรงของการบรรเทา (เปอร์เซ็นต์)", "0: nothing makes symptoms weaker.", "0: ไม่มีอะไรบรรเทาอาการได้"),
 ("CooldownTime", "integer", 100, 10, 500, "Treatment: cooldown (percent)", "คูลดาวน์การรักษา (เปอร์เซ็นต์)", "100: pills 4 - 12 h, dried herbs 8 h, fresh herbs 12 h.", "100: ยาแผนปัจจุบัน 4 - 12 ชม. สมุนไพรแห้ง 8 ชม. สมุนไพรสด 12 ชม."),
 ("CauseSpeed", "integer", 100, 10, 500, "Falling ill: speed (percent)", "ความเร็วในการป่วย (เปอร์เซ็นต์)", "Lower: you can stay in the cause longer.", "น้อยลง: ทนอยู่กับสาเหตุได้นานขึ้น"),
]
for i, (opt, name, tip, stages, warn, fell, worse, noise) in ILL.items():
    SB.append((opt, "boolean", True, 0, 0, name[0], name[1], tip[0], tip[1]))
    T["IGUI_HTSL_Bar_" + i] = name
    for n, (nm, desc) in enumerate(stages, 1):
        T[f"IGUI_HTSL_Ill_{i}_{n}"], T[f"IGUI_HTSL_Ill_{i}_{n}_desc"] = nm, desc
    for what, v in (("warn", warn), ("ill", fell), ("worse", worse), ("noise", noise)):
        if v: T[f"IGUI_HTSL_Say_{what}_{i}"] = v
o = "VERSION = 1,\n"
for n, ty, d, lo, hi, en, th, ten, tth in SB:
    rng = "" if ty == "boolean" else f"    min = {lo},\n    max = {hi},\n"
    o += f"\noption HARMONIE_HTSL.{n}\n{{\n    type = {ty},\n{rng}    default = {str(d).lower()},\n    page = HARMONIE_HTSL,\n    translation = HTSL_{n},\n}}\n"
    T["Sandbox_HTSL_" + n] = (en, th); T["Sandbox_HTSL_" + n + "_tooltip"] = (ten, tth)
open(os.path.join(OUT, "sandbox-options.txt"), "w").write(o)
# MoodleFramework asks for these names; the real texts are set while playing
for m, side, key in [(f"HTSL_{v[0]}_{n}", "Bad", f"Ill_{i}_{n}") for i, v in ILL.items() for n in range(1, len(v[3]) + 1)] + [
        (f"HTSL_Cool{n}", "Bad", "CoolNext") for n in range(1, 15)] + [(f"HTSL_Ease{n}", "Good", "Eases") for n in range(1, 13)]:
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
