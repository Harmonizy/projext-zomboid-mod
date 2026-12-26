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
 "IGUI_HTSL_Rest_warm": ("Warm and dry (body 35.5 or more): %1 h more off every hour", "ทำตัวให้อุ่นและแห้ง (ร่างกาย 35.5 องศาขึ้นไป): ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_warm": ("Getting warm", "ร่างกายกำลังอุ่นขึ้น"),
 "IGUI_HTSL_Rest_cool": ("Indoors, or below 28 degrees: %1 h more off every hour", "อยู่ในอาคาร หรือที่ที่ต่ำกว่า 28 องศา: ลดเพิ่มอีก %1 ชม. ทุกชั่วโมง"),
 "IGUI_HTSL_RestTitle_cool": ("Cooling down", "ร่างกายกำลังเย็นลง"),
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
 "nettle": ("Nettles", "ตำแย"), "rosehip": ("Rose hips", "ผลกุหลาบป่า"), "mintF": ("Fresh mint", "มินต์สด"), "thymeF": ("Fresh thyme", "ไทม์สด"),
 "garlicD": ("Dried garlic", "กระเทียมแห้ง"), "mallowD": ("Dried common mallow", "คอมมอนมัลโลว์แห้ง"), "sageD": ("Dried sage", "เซจแห้ง"), "oreganoD": ("Dried oregano", "ออริกาโนแห้ง"),
 "chamomileD": ("Dried chamomile", "คาโมมายล์แห้ง"), "lavenderD": ("Dried lavender", "ลาเวนเดอร์แห้ง"), "mintD": ("Dried mint", "มินต์แห้ง"), "thymeD": ("Dried thyme", "ไทม์แห้ง"), "charcoal": ("Charcoal", "ถ่าน"),
 "garlicP": ("Wild garlic poultice", "ยาพอกกระเทียมป่า"), "plantainP": ("Plantain poultice", "ยาพอกแพลนเทน"), "comfreyP": ("Comfrey poultice", "ยาพอกคอมฟรีย์"),
 "honey": ("Honey", "น้ำผึ้ง"), "hotdrink": ("Hot drink", "เครื่องดื่มร้อน"), "soup": ("Soup", "ซุป"), "citrus": ("Lemon or orange", "เลมอนหรือส้ม"), "rice": ("Bowl of rice", "ข้าว"),
 "crackers": ("Crackers", "แครกเกอร์"), "banana": ("Banana", "กล้วย"), "yoghurt": ("Yogurt", "โยเกิร์ต"), "ginger": ("Ginger", "ขิง"), "juice": ("Juice or watermelon", "น้ำผลไม้หรือแตงโม"),
 "milk": ("Milk", "นม"), "pumpkinseed": ("Pumpkin seeds", "เมล็ดฟักทอง"), "onion": ("Onion", "หัวหอม"), "seaweed": ("Seaweed", "สาหร่าย"), "chocolate": ("Chocolate", "ช็อกโกแลต"),
 "coffee": ("Coffee", "กาแฟ"), "liquor": ("Strong liquor", "เหล้าแรงๆ"), "tobacco": ("Tobacco", "บุหรี่หรือยาเส้น"), "soap": ("Soap", "สบู่"), "vinegar": ("Vinegar", "น้ำส้มสายชู"),
 "bakingsoda": ("Baking soda", "เบกกิ้งโซดา"), "coldpack": ("Cold pack", "โคลด์แพ็ก"), "maggots": ("Maggots", "หนอนแมลงวัน"), "plush": ("Hugging a soft toy", "กอดตุ๊กตา"),
}
# illnesses: option, name (English in every language: owner 2026-12-26),
# sandbox tip, what it does, warn (bar at 60), ill, noise
ILL = {
 "common_cold": ("CommonCold", "Common Cold", ("From being wet in the frost, or soaked to the skin. Leads to Pneumonia.", "จากตัวเปียกตอนอากาศติดลบ หรือเปียกโชก ปล่อยไว้จะเป็น Pneumonia"),
   ("Less stamina, tired sooner. Your sneezes can be heard.", "แรงสูงสุดลดลง เหนื่อยเร็วขึ้น และจามเสียงดังจนซอมบี้ได้ยิน"),
   ("Wet and freezing... I will catch a cold.", "ทั้งเปียกทั้งหนาว... เดี๋ยวได้เป็นหวัดแน่"), ("I have caught a cold.", "เป็นหวัดเข้าแล้ว"), ("*sneezes*", "ฮัดเช้ย!")),
 "pneumonia": ("Pneumonia", "Pneumonia", ("From an untreated Common Cold, or getting wet and cold again with one.", "จาก Common Cold ที่ไม่รักษา หรือตากหนาวซ้ำตอนเป็นหวัด"),
   ("Half your stamina, chest pain, always tired, loud coughs. Health slowly falls.", "แรงเหลือราวครึ่งเดียว เจ็บหน้าอก เหนื่อยตลอด ไอเสียงดัง และเลือดค่อยๆ ลด"),
   ("I must get warm, my chest feels tight.", "ต้องทำตัวให้อุ่น แน่นหน้าอกแล้ว"), ("My chest hurts... this is more than a cold.", "เจ็บหน้าอก... นี่ไม่ใช่แค่หวัดแล้ว"), ("*cough*", "แค่กๆ")),
 "tuberculosis": ("Tuberculosis", "Tuberculosis", ("From being near 5 or more corpses for a long time. A mask helps.", "จากอยู่ใกล้ศพ 5 ศพขึ้นไปเป็นเวลานาน ใส่หน้ากากช่วยได้"),
   ("A cough that never stops. Losing weight, tired, less stamina. Health slowly falls.", "ไอเรื้อรัง หิวเร็ว เหนื่อย แรงลดลง และเลือดค่อยๆ ลด"),
   ("I have been around the dead for too long.", "อยู่กับศพนานเกินไปแล้ว"), ("There is blood when I cough...", "ไอมีเลือดปนออกมา..."), ("*coughs and coughs*", "แค่กๆๆๆ")),
 "aspergillosis": ("Aspergillosis", "Cadaveric Aspergillosis", ("Mould from corpses older than a day, where it is damp or cold. A mask helps.", "เชื้อราจากศพที่ตายเกิน 1 วัน ในที่ชื้นหรือเย็น ใส่หน้ากากช่วยได้"),
   ("Hard to breathe, less stamina, coughing. Health slowly falls.", "หายใจลำบาก แรงลดลง ไอ และเลือดค่อยๆ ลด"),
   ("This damp corpse air gets into my lungs.", "อากาศชื้นๆ กลิ่นศพเข้าปอดหมดแล้ว"), ("I can hardly breathe. It is the mould.", "หายใจไม่ค่อยออก โดนเชื้อราเข้าแล้ว"), ("*wheezing cough*", "แค่ก... ฮืด...")),
 "corpse_sickness": ("CorpseSickness", "Corpse Exposure Illness", ("From being near corpses (the older the worse, worst indoors) or in a place full of blood. A mask helps.", "จากอยู่ใกล้ศพ (ยิ่งเก่ายิ่งแรง ในอาคารแรงสุด) หรือในที่เต็มไปด้วยเลือด ใส่หน้ากากช่วยได้"),
   ("Nauseous and gloomy, less stamina.", "คลื่นไส้ หดหู่ แรงลดลง"),
   ("The smell of the dead is getting to me.", "กลิ่นศพเริ่มทำให้ไม่ไหวแล้ว"), ("I have breathed too much of this.", "สูดกลิ่นศพมากเกินไปแล้ว"), None),
 "food_poisoning": ("FoodPoisoning", "Food Poisoning", ("From rotten, burnt, stale or raw food.", "จากอาหารเน่า ไหม้ ค้าง หรือดิบ"),
   ("Weak stomach: hungry and thirsty sooner, less stamina.", "ท้องไส้ปั่นป่วน หิวและกระหายน้ำเร็วขึ้น แรงลดลง"),
   ("My stomach does not like that.", "ท้องเริ่มปั่นป่วนแล้ว"), ("That food was bad. I feel sick.", "อาหารเมื่อกี้ไม่ดีแน่ คลื่นไส้แล้ว"), None),
 "gastroenteritis": ("Gastroenteritis", "Gastroenteritis", ("From eating with dirty or bloody hands, and rubbish around. Leads to Dysentery.", "จากกินอาหารด้วยมือสกปรกหรือเปื้อนเลือด และขยะรอบตัว ปล่อยไว้จะเป็น Dysentery"),
   ("Belly pain, hungry and thirsty sooner, less stamina.", "ปวดท้อง หิวและกระหายน้ำเร็วขึ้น แรงลดลง"),
   ("I should wash my hands before eating.", "ควรล้างมือก่อนกินนะ"), ("I need a toilet. Now.", "ท้องเสียแล้ว ต้องหาห้องน้ำด่วน"), None),
 "dysentery": ("Dysentery", "Dysentery", ("From dirty water that was not boiled, or an untreated Gastroenteritis.", "จากดื่มน้ำสกปรกที่ไม่ได้ต้ม หรือ Gastroenteritis ที่ไม่รักษา"),
   ("Very thirsty, stomach cramps, weak. Health slowly falls.", "กระหายน้ำมาก ปวดบิด อ่อนแรง และเลือดค่อยๆ ลด"),
   ("I should have boiled that water.", "น่าจะต้มน้ำก่อนดื่ม"), ("These cramps are killing me.", "ปวดบิดจนจะไม่ไหวแล้ว"), None),
 "toxin_poisoning": ("ToxinPoisoning", "Toxin Poisoning", ("From poisonous berries, mushrooms and food, and generator fumes indoors.", "จากเบอร์รี เห็ด และอาหารมีพิษ และควันเครื่องปั่นไฟในอาคาร"),
   ("Weak, thirsty and tired. Health slowly falls.", "อ่อนแรง กระหายน้ำ เหนื่อย และเลือดค่อยๆ ลด"),
   ("The air in here is bad.", "อากาศในนี้ไม่ดีเลย"), ("I have been poisoned.", "โดนพิษเข้าแล้ว"), None),
 "trichinosis": ("Trichinosis", "Trichinosis", ("From raw rat, pork, bear, boar, fox, wolf or raccoon meat.", "จากเนื้อดิบของหนู หมู หมี หมูป่า จิ้งจอก หมาป่า หรือแรคคูน"),
   ("Muscle pain, hungry, weak. Health slowly falls.", "ปวดกล้ามเนื้อ หิวบ่อย อ่อนแรง และเลือดค่อยๆ ลด"),
   ("I should have cooked that.", "น่าจะทำให้สุกก่อน"), ("My muscles are on fire. It is worms.", "ปวดกล้ามเนื้อไปหมด มีพยาธิแน่ๆ"), None),
 "hypothermia": ("Hypothermia", "Hypothermia", ("From a body temperature of 35 degrees or less.", "จากอุณหภูมิร่างกาย 35 องศาหรือต่ำกว่า"),
   ("Freezing: hardly any strength, sleepy. Health falls fast.", "หนาวสั่น แทบไม่มีแรง ง่วง และเลือดลดเร็ว"),
   ("I am getting much too cold.", "หนาวเกินไปแล้ว"), ("I cannot feel my hands...", "มือชาจนไม่รู้สึกแล้ว..."), None),
 "heat_stroke": ("HeatStroke", "Heat Stroke", ("From 30 degrees or more outdoors between 9 and 20 h. Drink, wear a hat, go inside.", "จากอยู่กลางแจ้งที่ร้อน 30 องศาขึ้นไป ช่วง 9 - 20 น. ให้ดื่มน้ำ ใส่หมวก และเข้าร่ม"),
   ("Burning hot and very thirsty, hardly any strength. Health falls fast.", "ตัวร้อนจัด กระหายน้ำมาก แทบไม่มีแรง และเลือดลดเร็ว"),
   ("I must get out of this sun.", "ต้องหลบแดดแล้ว"), ("My head spins... too hot...", "หน้ามืด... ร้อนเกินไปแล้ว..."), None),
 "wound_infection": ("WoundInfection", "Wound Infection", ("From wounds without a clean bandage. Leads to Cellulitis.", "จากแผลที่ไม่ได้พันผ้าสะอาด ปล่อยไว้จะเป็น Cellulitis"),
   ("The wound throbs with pain.", "แผลปวดตุบๆ ตลอดเวลา"),
   ("This wound needs a clean bandage.", "แผลนี้ต้องพันผ้าสะอาดแล้ว"), ("The wound is hot and red.", "แผลแดงและร้อน ติดเชื้อแล้ว"), None),
 "cellulitis": ("Cellulitis", "Cellulitis", ("From stitched wounds not kept clean, or an untreated Wound Infection. Leads to Sepsis.", "จากแผลเย็บที่ไม่รักษาความสะอาด หรือ Wound Infection ที่ไม่รักษา ปล่อยไว้จะเป็น Sepsis"),
   ("Pain, tired, less stamina. Health slowly falls.", "ปวดมากขึ้น เหนื่อย แรงลดลง และเลือดค่อยๆ ลด"),
   ("These stitches need a clean bandage.", "แผลเย็บนี้ต้องพันผ้าสะอาด"), ("The redness is spreading...", "รอยแดงลามออกไปเรื่อยๆ..."), None),
 "sepsis": ("Sepsis", "Sepsis", ("From an untreated Cellulitis, or an infected wound left dirty for days.", "จาก Cellulitis ที่ไม่รักษา หรือแผลติดเชื้อที่ปล่อยให้สกปรกหลายวัน"),
   ("Strong pain, half your stamina, tired. Health falls fast.", "ปวดมาก แรงเหลือครึ่งเดียว เหนื่อย และเลือดลดเร็ว"),
   ("This infection is going to kill me if I do nothing.", "ถ้าไม่ทำอะไร แผลนี้เอาชีวิตแน่"), ("The infection is in my blood...", "เชื้อเข้ากระแสเลือดแล้ว..."), None),
 "tetanus": ("Tetanus", "Tetanus", ("From deep wounds nobody disinfected, worst with glass or a bullet inside.", "จากแผลลึกที่ไม่ได้ฆ่าเชื้อ แรงสุดเมื่อมีเศษแก้วหรือกระสุนฝังอยู่"),
   ("Cramps and terrible pain, less than half your stamina. Health slowly falls.", "กล้ามเนื้อเกร็ง ปวดมาก แรงเหลือไม่ถึงครึ่ง และเลือดค่อยๆ ลด"),
   ("I should disinfect this deep wound.", "แผลลึกแบบนี้ต้องฆ่าเชื้อก่อน"), ("My jaw is stiff... I cannot open it.", "ขากรรไกรแข็ง... อ้าปากไม่ขึ้น"), None),
 "scabies": ("Scabies", "Hyperkeratotic Scabies", ("From sitting on grass or earth, being dirty for days, or living in rubbish.", "จากนั่งบนหญ้าหรือดิน ตัวสกปรกหลายวัน หรืออยู่ในที่เต็มไปด้วยขยะ"),
   ("Itching day and night: stressed, sleepless, sore. Health falls very slowly.", "คันทั้งวันทั้งคืน เครียด นอนไม่พอ แสบผิว และเลือดลดช้ามาก"),
   ("I really need a wash.", "ต้องอาบน้ำแล้วจริงๆ"), ("It itches everywhere!", "คันไปทั้งตัวเลย!"), None),
 "concussion": ("Concussion", "Concussion", ("From falls and car crashes.", "จากตกที่สูงและรถชน"),
   ("Headache, tired, less stamina.", "ปวดหัว ง่วง แรงลดลง"),
   ("My head is ringing.", "หัวอื้อไปหมด"), ("I hit my head hard.", "หัวกระแทกแรงมาก"), None),
 "delirium": ("Delirium", "Delirium", ("From about 12 hours of the highest stress.", "จากเครียดระดับสูงสุดต่อเนื่องราว 12 ชม."),
   ("Stress, sadness and panic. You talk aloud and zombies hear it.", "เครียด หดหู่ ตื่นตระหนก และพูดคนเดียวเสียงดังจนซอมบี้ได้ยิน"),
   ("I cannot take much more of this.", "จะทนไม่ไหวแล้ว"), ("They are talking about me.", "พวกมันกำลังพูดถึงฉันอยู่"), ("Who is there?!", "ใครอยู่ตรงนั้น?!")),
 "insomnia": ("Insomnia", "Insomnia", ("From about 12 hours awake while exhausted, and caffeine.", "จากฝืนตื่นตอนล้ามากราว 12 ชม. และคาเฟอีน"),
   ("Always tired, stressed, less stamina.", "อ่อนเพลียตลอด เครียด แรงลดลง"),
   ("I should have gone to bed long ago.", "ควรเข้านอนไปนานแล้ว"), ("I am tired but I cannot sleep.", "ง่วงแต่นอนไม่หลับ"), None),
 "addiction": ("DrugAddiction", "Drug Addiction", ("From taking a pill again before its cooldown is over.", "จากกินยาแผนปัจจุบันซ้ำก่อนครบคูลดาวน์"),
   ("Craving: pain, stress, sadness, thirst, less stamina.", "อยากยา ปวด เครียด หดหู่ กระหายน้ำ แรงลดลง"),
   ("I am taking a lot of these.", "กินยานี้เยอะไปแล้วนะ"), ("I need another pill.", "อยากได้ยาอีกเม็ด"), None),
 "radiation": ("Radiation", "Radiation Sickness", ("Only with THIS WORLD IS DIE: radiation in the body, or dust on the skin without a suit.", "ใช้กับม็อด THIS WORLD IS DIE เท่านั้น: จากรังสีในร่างกาย หรือฝุ่นรังสีบนตัวเมื่อไม่ใส่ชุดป้องกัน"),
   ("Sick, thirsty, tired, sore, less stamina. Health slowly falls.", "คลื่นไส้ กระหายน้ำ เหนื่อย ปวดตัว แรงลดลง และเลือดค่อยๆ ลด"),
   ("I taste metal...", "รู้สึกเหมือนมีรสโลหะในปาก..."), ("It is the radiation. I feel sick.", "คลื่นไส้... โดนรังสีเข้าแล้ว"), None),
}
for g, v in MED.items(): T["IGUI_HTSL_Med_" + g] = v
SB = [  # name, type, default, min, max, EN, TH, EN tip, TH tip
 ("Enabled", "boolean", True, 0, 0, "Mod on", "เปิดม็อด", "Off: no illness, no moodles, no bars.", "ปิด: ไม่มีโรค ไม่มี moodle และไม่มีหลอด"),
 ("HealthFloor", "integer", 40, 0, 60, "Illness: health stops falling at", "โรคลดเลือดต่ำสุดถึง", "0: an illness can kill.", "0: โรคทำให้ตายได้"),
 ("IllnessTime", "integer", 100, 10, 500, "How long illnesses last (percent)", "ระยะเวลาของโรค (เปอร์เซ็นต์)", "100: a cold lasts 48 h.", "100: หวัดนาน 48 ชม."),
 ("TreatedAt", "integer", 50, 5, 100, "Treated at (percent of the time)", "ถือว่ารักษาแล้วเมื่อลดเวลาได้ (เปอร์เซ็นต์)", "Treatment must take off this much, or the next illness follows.", "การรักษาต้องลดเวลาโรคได้เท่านี้ ไม่อย่างนั้นโรคที่ตามมาจะเกิดขึ้น"),
 ("TreatPower", "integer", 100, 10, 500, "Treatment: strength (percent)", "แรงของการรักษา (เปอร์เซ็นต์)", "Hours taken off and bar taken off.", "ชั่วโมงที่ลดได้และค่าที่ลดจากหลอด"),
 ("ReliefPower", "integer", 100, 0, 200, "Relief: strength (percent)", "แรงของการบรรเทา (เปอร์เซ็นต์)", "0: nothing makes symptoms weaker.", "0: ไม่มีอะไรบรรเทาอาการได้"),
 ("CooldownTime", "integer", 100, 10, 500, "Treatment: cooldown (percent)", "คูลดาวน์การรักษา (เปอร์เซ็นต์)", "100: pills 4 - 12 h, dried herbs 8 h, fresh herbs 12 h.", "100: ยาแผนปัจจุบัน 4 - 12 ชม. สมุนไพรแห้ง 8 ชม. สมุนไพรสด 12 ชม."),
 ("CauseSpeed", "integer", 100, 10, 500, "Falling ill: speed (percent)", "ความเร็วในการป่วย (เปอร์เซ็นต์)", "Lower: you can stay in the cause longer.", "น้อยลง: ทนอยู่กับสาเหตุได้นานขึ้น"),
]
for i, (opt, name, tip, desc, warn, fell, noise) in ILL.items():
    SB.append((opt, "boolean", True, 0, 0, name, name, tip[0], tip[1]))
    T["IGUI_HTSL_Bar_" + i] = T["IGUI_HTSL_Ill_" + i] = (name, name)
    T[f"IGUI_HTSL_Ill_{i}_desc"] = desc
    for what, v in (("warn", warn), ("ill", fell), ("noise", noise)):
        if v: T[f"IGUI_HTSL_Say_{what}_{i}"] = v
o = "VERSION = 1,\n"
for n, ty, d, lo, hi, en, th, ten, tth in SB:
    rng = "" if ty == "boolean" else f"    min = {lo},\n    max = {hi},\n"
    o += f"\noption HARMONIE_HTSL.{n}\n{{\n    type = {ty},\n{rng}    default = {str(d).lower()},\n    page = HARMONIE_HTSL,\n    translation = HTSL_{n},\n}}\n"
    T["Sandbox_HTSL_" + n] = (en, th); T["Sandbox_HTSL_" + n + "_tooltip"] = (ten, tth)
open(os.path.join(OUT, "sandbox-options.txt"), "w").write(o)
# MoodleFramework asks for these names; the real texts are set while playing
for m, side, key in [(f"HTSL_{v[0]}", "Bad", f"Ill_{i}") for i, v in ILL.items()] + [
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
