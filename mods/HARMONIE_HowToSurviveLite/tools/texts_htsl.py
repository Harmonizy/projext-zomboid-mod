"""How to Survive LITE: every text and the sandbox page. Edit here, then run
    python3 mods/HARMONIE_HowToSurviveLite/tools/texts_htsl.py
Writes sandbox-options.txt and Translate/{EN,TH}/*.json. The game picks the
file by the key's prefix, so each key goes to its own file."""
import json, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "42", "media")
T = {  # key: (EN, TH)
 "ContextMenu_HTSL_Use": ("Use as medicine", "ใช้รักษา"),
 "IGUI_HTSL_Cure": ("Heals it (any one): %1", "รักษาด้วย (อย่างใดอย่างหนึ่ง): %1"),
 "IGUI_HTSL_Aid": ("Gets well sooner with: %1", "หายเร็วขึ้นด้วย: %1"),
 "IGUI_HTSL_Held": ("The course (%1) is holding it: it will not get worse.", "คอร์สยา (%1) คุมอาการไว้อยู่ จะไม่แย่ลง"),
 "IGUI_HTSL_CourseTitle": ("%1 %2", "%1 %2"),
 "IGUI_HTSL_CourseDesc": ("Too early does not count. Too late loses one dose.", "กินก่อนเวลาจะไม่นับ กินช้าเกินไปจะเสีย 1 โดส"),
 "IGUI_HTSL_NextIn": ("Next dose in %1 h", "โดสถัดไปในอีก %1 ชม."),
 "IGUI_HTSL_NextNow": ("Take the next dose now (within %1 h)", "กินโดสถัดไปได้แล้ว (ภายใน %1 ชม.)"),
 "IGUI_HTSL_DoneTitle": ("%1: course complete", "%1: ครบคอร์ส"),
 "IGUI_HTSL_DoneDesc": ("Heals every illness it works on. Lasts %1 h more.", "รักษาทุกโรคที่ใช้ยานี้ได้ ออกฤทธิ์อีก %1 ชม."),
 "IGUI_HTSL_Rest_sleep": ("Or rest, warm and dry: about %1 h of sleep to go", "หรือพักในที่แห้งและอุ่น: เหลือนอนอีกราว %1 ชม."),
 "IGUI_HTSL_Rest_air": ("Or get away from it into fresh air: about %1 h to go", "หรือออกห่างจากต้นเหตุ ไปอยู่ที่อากาศบริสุทธิ์: อีกราว %1 ชม."),
 "IGUI_HTSL_Rest_clean": ("Or wash and stay clean: about %1 h to go", "หรืออาบน้ำและรักษาตัวให้สะอาด: อีกราว %1 ชม."),
 "IGUI_HTSL_Rest_nocaf": ("Or no coffee or caffeine pills: about %1 h to go", "หรืองดกาแฟและยาคาเฟอีน: อีกราว %1 ชม."),
 "IGUI_HTSL_Rest_nopills": ("Or no painkillers: about %1 h to go", "หรืองดยาแก้ปวด: อีกราว %1 ชม."),
 "IGUI_HTSL_Rest_aid": ("Or bit by bit with the home remedies: about %1 h to go", "หรือค่อยๆ รักษาด้วยของใกล้ตัว: อีกราว %1 ชม."),
 "IGUI_HTSL_Worse": ("Gets worse if left alone, twice as fast while the cause goes on.", "ปล่อยไว้จะแย่ลง ถ้ายังอยู่กับต้นเหตุจะแย่ลงเร็ว 2 เท่า"),
 "IGUI_HTSL_Rest_rad": ("Or wash the dust off, stay away from radiation and let the body clear: about %1 h to go", "หรือล้างตัว ออกห่างจากรังสี และรอรังสีในตัวลด: อีกราว %1 ชม."),
 "IGUI_HTSL_Tip_dust": ("Washes the radioactive dust off", "ล้างฝุ่นกัมมันตรังสีออกจากตัว"),
 "IGUI_HTSL_Say_dust": ("Radioactive dust all over me. I must wash.", "ฝุ่นรังสีเกาะเต็มตัว ต้องรีบล้างตัว"),
 "IGUI_HTSL_Say_dustoff": ("The dust is off.", "ล้างฝุ่นรังสีออกหมดแล้ว"),
 "IGUI_HTSL_Say_hands": ("I should have washed my hands first.", "น่าจะล้างมือก่อนกิน"),
 "IGUI_HTSL_Say_bloody": ("Blood everywhere. Someone should clean this.", "เลือดเต็มไปหมด ต้องทำความสะอาดแล้ว"),
 "IGUI_HTSL_Say_filthy": ("What a filthy place.", "ที่นี่สกปรกมาก"),
 "IGUI_HTSL_Tip_Heals": ("Heals: %1", "รักษาหาย: %1"),
 "IGUI_HTSL_Tip_Helps": ("Gets well sooner: %1", "ช่วยให้หายเร็วขึ้น: %1"),
 "IGUI_HTSL_Tip_Course": ("One dose of a course against: %1", "1 โดสของคอร์สรักษา: %1"),
 "IGUI_HTSL_No_rotten": ("It is rotten.", "เน่าแล้ว ใช้ไม่ได้"),
 "IGUI_HTSL_No_empty": ("Not enough of it left.", "เหลือไม่พอใช้"),
 "IGUI_HTSL_No_weak": ("Not strong enough for this stage.", "แรงไม่พอสำหรับอาการระยะนี้"),
 "IGUI_HTSL_No_wait": ("Used one not long ago. Wait a few hours.", "เพิ่งใช้ไปไม่นาน รออีกสักไม่กี่ชั่วโมง"),
 "IGUI_HTSL_No_server": ("One moment, waiting for the server.", "รอข้อมูลจากเซิร์ฟเวอร์สักครู่"),
 "IGUI_HTSL_Say_well": ("I am over it (%1).", "หายดีแล้ว (%1)"),
 "IGUI_HTSL_Say_cured": ("%1: that worked.", "%1: ได้ผล"),
 "IGUI_HTSL_No_done": ("The course is complete already.", "ครบคอร์สแล้ว"),
 "IGUI_HTSL_No_well": ("Nothing this would treat.", "ไม่มีโรคที่ต้องใช้สิ่งนี้"),
 "IGUI_HTSL_Say_missed": ("I am late with my medicine (%1).", "กินยาช้าไป เสียไป 1 โดส (%1)"),
 "IGUI_HTSL_Say_dose": ("%1: dose %2", "%1: โดสที่ %2"),
 "IGUI_HTSL_Say_course": ("%1: that was the last dose.", "%1: ครบคอร์สแล้ว"),
 "IGUI_HTSL_Say_early": ("Too early, that dose does not count (%1).", "ยังไม่ถึงเวลา โดสนี้ไม่นับ (%1)"),
 "IGUI_HTSL_Say_already": ("I have finished that course already (%1).", "ครบคอร์สอยู่แล้ว (%1)"),
 "IGUI_HTSL_Say_aid": ("That feels better.", "ค่อยยังชั่วขึ้นหน่อย"),
 "IGUI_HTSL_Say_aidWait": ("Another one so soon does not help.", "กินซ้ำเร็วไปก็ไม่ช่วยเพิ่ม"),
 "IGUI_HTSL_Say_weak": ("%1 is not strong enough for this.", "%1แรงไม่พอสำหรับอาการนี้"),
 "IGUI_HTSL_Say_useless": ("%1 does nothing for me now.", "%1ไม่ช่วยอะไรตอนนี้"),
 "Sandbox_HARMONIE_HTSL": ("HARMONIE - How to Survive LITE", "HARMONIE - How to Survive LITE"),
}
# medicines: group: (EN, TH)
MED = {
 "antibiotic": ("Antibiotics", "ยาปฏิชีวนะ"), "garlic": ("Garlic", "กระเทียม"), "antidep": ("Antidepressants", "ยาต้านซึมเศร้า"),
 "sleeping": ("Sleeping pills", "ยานอนหลับ"), "beta": ("Beta blockers", "เบต้าบล็อกเกอร์"), "mallow": ("Common mallow", "คอมมอนมัลโลว์"),
 "lemongrass": ("Lemongrass", "ตะไคร้"), "charcoal": ("Charcoal", "ถ่าน"), "disinfect": ("Disinfectant", "น้ำยาฆ่าเชื้อ"),
 "wipes": ("Alcohol wipes", "แผ่นเช็ดแอลกอฮอล์"), "poultice": ("Wild garlic poultice", "ยาพอกกระเทียมป่า"),
 "warmcup": ("Hot drink, soup, lemon, orange", "เครื่องดื่มร้อน ซุป เลมอน ส้ม"), "honey": ("Honey", "น้ำผึ้ง"), "liquor": ("Strong liquor", "เหล้าแรงๆ"),
 "maggots": ("Maggots on the wound", "หนอนแมลงวันกินเนื้อตาย"), "bland": ("Rice, banana, crackers, yogurt, ginger, mint", "ข้าว กล้วย แครกเกอร์ โยเกิร์ต ขิง มินต์"),
 "milk": ("Milk", "นม"), "pumpkinseed": ("Pumpkin seeds", "เมล็ดฟักทอง"), "onion": ("Onion", "หัวหอม"), "soap": ("Soap or vinegar", "สบู่หรือน้ำส้มสายชู"),
 "coldpack": ("Cold pack", "โคลด์แพ็ก"), "chocolate": ("Chocolate", "ช็อกโกแลต"), "plush": ("Hug a Spiffo", "กอดตุ๊กตา Spiffo"),
 "calmherb": ("Chamomile or lavender", "คาโมมายล์หรือลาเวนเดอร์"), "seaweed": ("Seaweed", "สาหร่าย"), "coffee": ("Coffee", "กาแฟ"), "tobacco": ("Cigarette or chewing tobacco", "บุหรี่หรือยาเส้นเคี้ยว"),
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
 "painkiller": ("Painkiller", ("Painkiller addiction", "ติดยาแก้ปวด"), ("From many painkillers in a short time.", "จากกินยาแก้ปวดถี่เกินไป"), [
   (("Painkiller addiction", "ติดยาแก้ปวด"), ("Aching and restless without the pills.", "ไม่ได้ยาแล้วปวดและกระวนกระวาย")),
   (("Withdrawal", "ลงแดง"), ("Pain, stress, sadness, weak.", "ปวด เครียด หดหู่ และอ่อนแรง"))],
   ("I am taking a lot of these.", "กินยานี้เยอะไปแล้วนะ"), ("I need another pill.", "อยากได้ยาอีกเม็ด"), ("I am shaking all over.", "ตัวสั่นไปหมดแล้ว"), None),
 "radiation": ("Radiation", ("Radiation sickness", "ป่วยจากกัมมันตรังสี"), ("Only with THIS WORLD IS DIE: radiation in the body, or dust on the skin without a suit.", "ใช้กับม็อด THIS WORLD IS DIE เท่านั้น: จากรังสีในร่างกาย หรือฝุ่นรังสีบนตัวเมื่อไม่ใส่ชุดป้องกัน"), [
   (("Radiation sickness", "ป่วยจากกัมมันตรังสี"), ("Sick, thirsty and tired, less stamina.", "คลื่นไส้ กระหายน้ำ เหนื่อย แรงลดลง")),
   (("Severe radiation sickness", "ป่วยจากกัมมันตรังสีรุนแรง"), ("Half your stamina, pain. The body cannot fight germs. Health falls fast.", "แรงเหลือไม่ถึงครึ่ง ปวดตามตัว ภูมิคุ้มกันพัง และเลือดลดเร็ว"))],
   ("I taste metal...", "รู้สึกเหมือนมีรสโลหะในปาก..."), ("It is the radiation. I feel sick.", "คลื่นไส้... โดนรังสีเข้าแล้ว"), ("My hair is coming out.", "ผมเริ่มร่วงเป็นกำแล้ว"), None),
}
for g, v in MED.items(): T["IGUI_HTSL_Med_" + g] = v
SB = [  # name, type, default, min, max, EN, TH, EN tip, TH tip
 ("Enabled", "boolean", True, 0, 0, "Mod on", "เปิดม็อด", "Off: no illness, no medicine moodles.", "ปิด: ไม่มีโรคและไม่มี moodle ยา"),
 ("HealthFloor", "integer", 40, 0, 60, "Illness: health stops falling at", "โรคลดเลือดต่ำสุดถึง", "0: an illness can kill.", "0: โรคทำให้ตายได้"),
 ("CauseSpeed", "integer", 100, 10, 500, "Falling ill: speed (percent)", "ความเร็วในการป่วย (เปอร์เซ็นต์)", "Lower: you can stay in the cause longer.", "น้อยลง: ทนอยู่กับสาเหตุได้นานขึ้น"),
 ("WorsenSpeed", "integer", 100, 0, 500, "Getting worse: speed (percent)", "ความเร็วที่อาการแย่ลง (เปอร์เซ็นต์)", "0: an illness never gets worse.", "0: อาการไม่แย่ลงเลย"),
 ("DoseCount", "integer", 100, 25, 300, "Doses in a course (percent)", "จำนวนโดสต่อคอร์ส (เปอร์เซ็นต์)", "100: antibiotics 4 doses, garlic, antidepressants and beta blockers 6, sleeping pills 3.", "100: ยาปฏิชีวนะ 4 โดส กระเทียม ยาต้านซึมเศร้า และเบต้าบล็อกเกอร์ 6 โดส ยานอนหลับ 3 โดส"),
]
for i, (opt, name, tip, stages, warn, fell, worse, noise) in ILL.items():
    SB.append((opt, "boolean", True, 0, 0, name[0], name[1], tip[0], tip[1]))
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
for m, side, key in [("HTSL_" + v[0], "Bad", f"Ill_{i}_1") for i, v in ILL.items()] + [
        ("HTSL_Course_" + g, "Good", "Med_" + g) for g in ("antibiotic", "garlic", "antidep", "sleeping", "beta")]:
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
