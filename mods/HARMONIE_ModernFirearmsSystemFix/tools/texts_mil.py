#!/usr/bin/env python3
"""HARMONIE - Mercenary Is Life: IG_UI.json (EN/TH) for the Fitness window.
2026-12-10 (owner: the guns are gone, a Fitness tab instead): rewrites the
file with the Hub's keys (IGUI_HUB_*, kept as they are -- install.sh merges
them) plus ours below. Re-runnable."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
DST = os.path.join(os.path.dirname(HERE), "42", "media", "lua", "shared", "Translate", "%s", "IG_UI.json")

T = {
 "IGUI_MIL_Title": ("Mercenary Is Life - Fitness", "Mercenary Is Life - ฟิตเนส"),
 "IGUI_MIL_Close": ("Close", "ปิด"),
 "IGUI_MIL_Pin": ("Pin (keep open)", "ปักหมุด (ค้างไว้)"),
 "IGUI_MIL_Unpin": ("Unpin (fold up when the mouse leaves)", "เลิกปักหมุด (พับเก็บเมื่อเมาส์ออก)"),
 "IGUI_MIL_TextBigger": ("Bigger text", "ตัวอักษรใหญ่ขึ้น"),
 "IGUI_MIL_TextSmaller": ("Smaller text", "ตัวอักษรเล็กลง"),
 "IGUI_MIL_Settings": ("Settings", "ตั้งค่า"),
 "IGUI_MIL_Set_Title": ("Mercenary Is Life - settings", "Mercenary Is Life - ตั้งค่า"),
 "IGUI_MIL_Tab_fitness": ("Fitness", "ฟิตเนส"),
 "IGUI_MIL_Tab_fitness_Tip": ("Every exercise of the game with a Start button, and how your body is doing.", "ท่าออกกำลังกายทั้งหมดของเกม กดเริ่มได้เลย และดูสภาพร่างกายของคุณ"),
 "IGUI_MIL_Tab_guide": ("Guide", "คู่มือ"),
 "IGUI_MIL_Tab_guide_Tip": ("How exercising works.", "การออกกำลังกายทำงานยังไง"),
 "IGUI_MIL_Next_fitness_busy": ("Exercising now -- Stop ends it early.", "กำลังออกกำลังกาย กด \"หยุด\" เพื่อเลิกก่อนเวลา"),
 "IGUI_MIL_Next_guide": ("Pick a page on the left.", "เลือกหัวข้อทางซ้าย"),
 "IGUI_MIL_Next_library_v1": ("Pick the minutes, then Start an exercise.", "เลือกจำนวนนาที แล้วกด \"เริ่ม\" ที่ท่าที่ต้องการ"),
 "IGUI_MIL_Next_fitness": ("Pick the minutes, then Start an exercise.", "เลือกจำนวนนาที แล้วกด \"เริ่ม\" ที่ท่าที่ต้องการ"),
 "IGUI_MIL_Fit_Body": ("Your body", "ร่างกายของคุณ"),
 "IGUI_MIL_Fit_Strength": ("Strength", "ความแข็งแรง (Strength)"),
 "IGUI_MIL_Fit_Fitness": ("Fitness", "ความฟิต (Fitness)"),
 "IGUI_MIL_Fit_Endurance": ("Endurance", "ความอึด (Endurance)"),
 "IGUI_MIL_Fit_Stiffness": ("Stiffness (0 = none, 100 = worst)", "ความปวดเมื่อย (0 = ไม่มี, 100 = มากสุด)"),
 "IGUI_MIL_Fit_Part_legs": ("legs", "ขา"),
 "IGUI_MIL_Fit_Part_arms": ("arms", "แขน"),
 "IGUI_MIL_Fit_Part_chest": ("chest", "อก"),
 "IGUI_MIL_Fit_Part_abs": ("belly", "หน้าท้อง"),
 "IGUI_MIL_Fit_Time": ("How long", "ระยะเวลา"),
 "IGUI_MIL_Fit_Minutes": ("%1 game minutes", "%1 นาทีในเกม"),
 "IGUI_MIL_Fit_Now": ("Now: %1", "กำลังทำ: %1"),
 "IGUI_MIL_Fit_Stop": ("Stop", "หยุด"),
 "IGUI_MIL_Fit_StopTip": ("Not exercising now.", "ตอนนี้ไม่ได้ออกกำลังกายอยู่"),
 "IGUI_MIL_Fit_Exercises": ("Exercises", "ท่าออกกำลังกาย"),
 "IGUI_MIL_Fit_Trains": ("Trains: %1", "ฝึก: %1"),
 "IGUI_MIL_Fit_Regularity": ("Regularity %1/100", "ความสม่ำเสมอ %1/100"),
 "IGUI_MIL_Fit_Start": ("Start", "เริ่ม"),
 "IGUI_MIL_Fit_Busy": ("Already exercising -- Stop first.", "กำลังออกกำลังกายอยู่ กดหยุดก่อน"),
 "IGUI_MIL_Fit_NeedItem": ("Needs a %1 with you.", "ต้องมี %1 ติดตัว"),
 "IGUI_MIL_Fit_NoExercise": ("The game has no such exercise.", "เกมไม่มีท่านี้"),
 "IGUI_MIL_Fit_Climbing": ("Not while climbing.", "ทำตอนปีนไม่ได้"),
 "IGUI_MIL_GuideTitle": ("Guide", "คู่มือ"),
 "IGUI_MIL_Guide_1_Title": ("Start an exercise", "เริ่มออกกำลังกาย"),
 "IGUI_MIL_Guide_1_Body": ("Pick how many game minutes (10 to 60), then press Start on an exercise. It is the game's own exercise: the barbell or dumbbell goes into your hands, other hand items and worn bags come off, and they go back on when you finish. Stop ends it early; walking also stops it.", "เลือกจำนวนนาทีในเกม (10 ถึง 60) แล้วกด \"เริ่ม\" ที่ท่าที่ต้องการ เป็นการออกกำลังกายของเกมเอง ถ้าท่านั้นใช้บาร์เบลหรือดัมเบลจะหยิบขึ้นมือให้ ของในมืออื่นๆ และกระเป๋าที่สะพายจะถูกถอดออก แล้วใส่กลับให้เมื่อออกกำลังเสร็จ กด \"หยุด\" เพื่อเลิกก่อน การเดินก็ทำให้หยุดเช่นกัน"),
 "IGUI_MIL_Guide_2_Title": ("What it gives", "ได้อะไร"),
 "IGUI_MIL_Guide_2_Body": ("Exercising gives Strength and Fitness XP (barbell and dumbbell exercises give the most). It uses endurance and makes the trained parts stiff for a while -- stiff parts give less XP and hurt.", "การออกกำลังกายให้ XP ความแข็งแรง (Strength) และความฟิต (Fitness) ท่าบาร์เบลและดัมเบลให้มากที่สุด ระหว่างทำจะใช้ความอึด และส่วนที่ฝึกจะปวดเมื่อยไปสักพัก ส่วนที่ปวดเมื่อยจะได้ XP น้อยลงและเจ็บ"),
 "IGUI_MIL_Guide_3_Title": ("Regularity", "ความสม่ำเสมอ"),
 "IGUI_MIL_Guide_3_Body": ("Each exercise has its own regularity bar: doing it often fills it, and a full bar gives more XP and less stiffness. Skipping it for days empties it.", "แต่ละท่ามีแถบความสม่ำเสมอของตัวเอง ทำบ่อยแถบจะเต็มขึ้น แถบที่เต็มทำให้ได้ XP มากขึ้นและปวดเมื่อยน้อยลง ถ้าเว้นหลายวันแถบจะลดลง"),
 "IGUI_MIL_Guide_4_Title": ("When you can not", "เมื่อออกกำลังกายไม่ได้"),
 "IGUI_MIL_Guide_4_Body": ("The game does not let you exercise while too tired, carrying too much, in too much pain, in a car or climbing. A Start button that is grey says why when you point at it.", "เกมไม่ให้ออกกำลังกายตอนเหนื่อยเกินไป แบกของหนักเกินไป เจ็บมากเกินไป อยู่ในรถ หรือกำลังปีน ปุ่ม \"เริ่ม\" ที่เป็นสีเทาจะบอกเหตุผลเมื่อเอาเมาส์ไปชี้"),
 "IGUI_MIL_Test_Gear": ("Give a barbell and a dumbbell", "ให้บาร์เบลและดัมเบล"),
 "IGUI_MIL_Test_Skills": ("Strength and Fitness to 10", "ความแข็งแรงและความฟิตเป็น 10"),
 "IGUI_MIL_Test_Rest": ("Endurance full, no stiffness", "ความอึดเต็ม ไม่ปวดเมื่อย"),
 "IGUI_MIL_Test_Free": ("Debug: exercise without equipment or limits (on / off)", "ดีบัก: ออกกำลังกายได้ทุกท่าโดยไม่ต้องมีอุปกรณ์และไม่ติดเงื่อนไข (เปิด / ปิด)"),
 "IGUI_MIL_Fit_DebugOn": ("Admin debug ON: every exercise, no equipment, no limits, no endurance used", "เปิดดีบักแอดมิน: เล่นได้ทุกท่า ไม่ต้องมีอุปกรณ์ ไม่ติดเงื่อนไข ไม่เสียความอึด"),
 "IGUI_MIL_Fit_DebugOff": ("Admin debug off", "ปิดดีบักแอดมินแล้ว"),
 "IGUI_MIL_Fit_DebugTag": ("ADMIN DEBUG", "ดีบักแอดมิน"),
}


# ---------------------------------------------------------------- Fitness 2.0 (owner 2026-12-10)
MUSCLES = {
 "M01": ("Upper Chest", "หน้าอกส่วนบน"), "M02": ("Middle Chest", "หน้าอกส่วนกลาง"), "M03": ("Lower Chest", "หน้าอกส่วนล่าง"),
 "M04": ("Serratus Anterior", "กล้ามเนื้อด้านข้างซี่โครง"), "M05": ("Front Deltoid", "ไหล่ด้านหน้า"), "M06": ("Side Deltoid", "ไหล่ด้านข้าง"),
 "M07": ("Rear Deltoid", "ไหล่ด้านหลัง"), "M08": ("Upper Trapezius", "บ่าด้านบน"), "M09": ("Middle Trapezius", "กลางหลังส่วนบน"),
 "M10": ("Lower Trapezius", "กล้ามเนื้อบ่าส่วนล่าง"), "M11": ("Latissimus Dorsi", "กล้ามเนื้อปีกหลัง"), "M12": ("Rhomboids", "กล้ามเนื้อระหว่างสะบัก"),
 "M13": ("Erector Spinae", "กล้ามเนื้อแนวกระดูกสันหลัง"), "M14": ("Rotator Cuff", "กลุ่มกล้ามเนื้อรอบข้อไหล่"),
 "M15": ("Biceps Long Head", "ต้นแขนด้านหน้า หัวยาว"), "M16": ("Biceps Short Head", "ต้นแขนด้านหน้า หัวสั้น"), "M17": ("Brachialis", "กล้ามเนื้องอข้อศอกชั้นลึก"),
 "M18": ("Triceps Long Head", "ต้นแขนด้านหลัง หัวยาว"), "M19": ("Triceps Lateral Head", "ต้นแขนด้านหลัง หัวด้านข้าง"), "M20": ("Triceps Medial Head", "ต้นแขนด้านหลัง หัวด้านใน"),
 "M21": ("Forearm Flexors", "กลุ่มกล้ามเนื้องอข้อมือและนิ้ว"), "M22": ("Forearm Extensors", "กลุ่มกล้ามเนื้อเหยียดข้อมือและนิ้ว"),
 "M23": ("Upper Abs", "หน้าท้องส่วนบน"), "M24": ("Lower Abs", "หน้าท้องส่วนล่าง"), "M25": ("External Obliques", "หน้าท้องด้านข้างชั้นนอก"),
 "M26": ("Internal Obliques", "หน้าท้องด้านข้างชั้นใน"), "M27": ("Transversus Abdominis", "กล้ามเนื้อหน้าท้องชั้นลึก"),
 "M28": ("Gluteus Maximus", "สะโพกมัดใหญ่"), "M29": ("Gluteus Medius", "สะโพกมัดกลาง"), "M30": ("Gluteus Minimus", "สะโพกมัดเล็ก"),
 "M31": ("Rectus Femoris", "ต้นขาด้านหน้าส่วนกลาง"), "M32": ("Vastus Lateralis", "ต้นขาด้านหน้าส่วนด้านนอก"), "M33": ("Vastus Medialis", "ต้นขาด้านหน้าส่วนด้านใน"),
 "M34": ("Vastus Intermedius", "ต้นขาด้านหน้าชั้นลึก"), "M35": ("Biceps Femoris", "ต้นขาด้านหลังส่วนด้านนอก"), "M36": ("Medial Hamstrings", "ต้นขาด้านหลังส่วนด้านใน"),
 "M37": ("Hip Adductors", "กลุ่มกล้ามเนื้อหุบสะโพก"), "M38": ("Gastrocnemius", "น่องส่วนหลัก"), "M39": ("Soleus", "น่องชั้นลึก"), "M40": ("Tibialis Anterior", "กล้ามเนื้อหน้าแข้ง"),
}
EXERCISES = {
 "PushUp": ("Standard Push-up", "วิดพื้นมาตรฐาน"), "DeclinePushUp": ("Decline Push-up", "วิดพื้นยกเท้าสูง"), "InclinePushUp": ("Incline Push-up", "วิดพื้นมือบนที่สูง"),
 "WidePushUp": ("Wide Push-up", "วิดพื้นกางมือกว้าง"), "DiamondPushUp": ("Diamond Push-up", "วิดพื้นมือชิดรูปเพชร"), "PikePushUp": ("Pike Push-up", "วิดพื้นยกสะโพก (ไพค์)"),
 "ScapularPushUp": ("Scapular Push-up", "วิดพื้นเฉพาะสะบัก"), "LateralRaise": ("Self-resisted Lateral Raise", "ยกแขนด้านข้าง ใช้แรงต้านตัวเอง"),
 "ReverseFly": ("Prone Reverse Fly", "นอนคว่ำกางแขนไปด้านหลัง"), "YRaise": ("Prone Y Raise", "นอนคว่ำยกแขนรูปตัว Y"), "TRaise": ("Prone T Raise", "นอนคว่ำยกแขนรูปตัว T"),
 "WRaise": ("Prone W Raise", "นอนคว่ำยกแขนรูปตัว W"), "ReverseSnowAngel": ("Reverse Snow Angel", "นอนคว่ำวาดแขนแบบนางฟ้าหิมะ"),
 "Pulldown": ("Self-resisted Pulldown", "ดึงลงใช้แรงต้านตัวเอง"), "SupermanHold": ("Superman Hold", "นอนคว่ำยกแขนขาค้าง (ซูเปอร์แมน)"),
 "Shrug": ("Self-resisted Shrug", "ยักไหล่ใช้แรงต้านตัวเอง"), "BicepsCurl": ("Self-resisted Biceps Curl", "งอแขนใช้แรงต้านตัวเอง"),
 "HammerCurl": ("Self-resisted Hammer Curl", "งอแขนท่าค้อนใช้แรงต้านตัวเอง"), "ReverseCurl": ("Self-resisted Reverse Curl", "งอแขนคว่ำมือใช้แรงต้านตัวเอง"),
 "CloseGripPushUp": ("Close-grip Push-up", "วิดพื้นมือแคบ"), "OverheadExtension": ("Self-resisted Overhead Extension", "เหยียดแขนเหนือศีรษะใช้แรงต้านตัวเอง"),
 "WristFlexion": ("Wrist Flexion", "งอข้อมือ"), "WristExtension": ("Wrist Extension", "เหยียดข้อมือ"),
 "Crunch": ("Crunch", "ครันช์"), "ReverseCrunch": ("Reverse Crunch", "ครันช์ย้อน (ยกสะโพก)"), "LegRaise": ("Leg Raise", "นอนยกขา"),
 "BicycleCrunch": ("Bicycle Crunch", "ครันช์ปั่นจักรยาน"), "SidePlank": ("Side Plank", "แพลงก์ด้านข้าง"), "DeadBug": ("Dead Bug", "เดดบั๊ก"),
 "HollowHold": ("Hollow Hold", "ฮอลโลว์โฮลด์"), "Plank": ("Plank", "แพลงก์"), "AbdominalBracing": ("Abdominal Bracing", "เกร็งหน้าท้อง"),
 "Squat": ("Standard Squat", "สควอตมาตรฐาน"), "NarrowSquat": ("Narrow Squat", "สควอตเท้าแคบ"), "SumoSquat": ("Sumo Squat", "สควอตซูโม่"),
 "ForwardLunge": ("Forward Lunge", "ลันจ์ก้าวหน้า"), "ReverseLunge": ("Reverse Lunge", "ลันจ์ก้าวถอยหลัง"), "GluteBridge": ("Glute Bridge", "สะพานก้น (ยกสะโพก)"),
 "SideLegRaise": ("Side-lying Leg Raise", "นอนตะแคงยกขา"), "SingleLegBalance": ("Single-leg Balance", "ยืนขาเดียวทรงตัว"),
 "GoodMorning": ("Bodyweight Good Morning", "กู๊ดมอร์นิ่ง (ก้มหลังตรง)"), "SingleLegHinge": ("Single-leg Hip Hinge", "ก้มพับสะโพกขาเดียว"),
 "HipAdduction": ("Side-lying Hip Adduction", "นอนตะแคงหุบขา"), "CalfRaise": ("Straight-leg Calf Raise", "เขย่งเท้าขาตรง"),
 "BentKneeCalfRaise": ("Bent-knee Calf Raise", "เขย่งเท้างอเข่า"), "ToeRaise": ("Toe Raise", "กระดกปลายเท้า"), "WallSit": ("Wall Sit", "นั่งพิงกำแพง"),
 "Burpee": ("Burpee", "เบอร์พี"),
}
CONTROLS = {
 "HandWidth": ("Hand width", "ระยะห่างมือ", "Narrow puts more on the triceps, wide more on the middle chest.", "มือแคบเน้นต้นแขนด้านหลัง มือกว้างเน้นหน้าอกส่วนกลาง"),
 "HandPosition": ("Hand position", "ตำแหน่งมือ", "Where the hands rest, forward or back.", "มือวางไปข้างหน้าหรือถอยหลัง"),
 "ElbowAlignment": ("Elbows", "แนวข้อศอก", "Tucked elbows work the triceps; flared ones the chest and shoulders, but too wide is unsafe.", "หนีบศอกเน้นต้นแขนด้านหลัง กางศอกเน้นอกและไหล่ แต่กางมากเกินไม่ปลอดภัย"),
 "ShoulderAlignment": ("Shoulder blades", "การจัดสะบัก", "Squeezed shoulder blades work the middle back, shrugged ones the upper trapezius.", "บีบสะบักเน้นกลางหลัง ยักไหล่เน้นบ่าด้านบน"),
 "TorsoAngle": ("Torso angle", "มุมลำตัว", "How the body is tilted -- feet higher or lower, leaning forward or upright.", "มุมเอียงของลำตัว เท้าสูงหรือต่ำ โน้มตัวหรือตั้งตรง"),
 "HipPosition": ("Hips", "ตำแหน่งสะโพก", "Hip height / tilt: the core and the lower back.", "ความสูงและการเอียงของสะโพก ส่งผลต่อแกนกลางและหลังล่าง"),
 "KneeAngle": ("Knees", "มุมเข่า", "Depth or knee bend: more bend works the glutes (and the soleus on calf raises).", "ความลึกหรือการงอเข่า งอมากเน้นสะโพก (และน่องชั้นลึกในท่าเขย่ง)"),
 "FootWidth": ("Foot width", "ระยะห่างเท้า", "Wide feet work the adductors and glutes, narrow the front of the thighs.", "เท้ากว้างเน้นหุบสะโพกและก้น เท้าแคบเน้นต้นขาด้านหน้า"),
 "FootPosition": ("Feet", "ตำแหน่งเท้า", "Where the feet are placed for balance and support.", "ตำแหน่งวางเท้าเพื่อทรงตัวและรับน้ำหนัก"),
 "CoreBrace": ("Core brace", "การเกร็งลำตัว", "How hard you brace: steadier, but it costs more endurance.", "ระดับการเกร็งลำตัว มั่นคงขึ้นแต่เสียความอึดมากขึ้น"),
 "ArmAngle": ("Arm angle", "มุมแขน", "Arms overhead (Y) work the lower trapezius, out to the side (T) the middle back.", "ยกแขนเหนือศีรษะ (Y) เน้นบ่าล่าง กางออกข้าง (T) เน้นกลางหลัง"),
 "WristTurn": ("Wrist turn", "การหมุนข้อมือ", "Palms up work the biceps, thumbs up the brachialis, palms down the forearm extensors.", "หงายมือเน้นต้นแขนด้านหน้า ตั้งนิ้วโป้งเน้นกล้ามเนื้อชั้นลึก คว่ำมือเน้นกล้ามเนื้อเหยียดข้อมือ"),
}
UI = {
 "IGUI_MIL_Tab_library": ("Exercises", "คลังท่า"),
 "IGUI_MIL_Tab_library_Tip": ("Every exercise by body area, and the recommended ones for the muscles that can still grow.", "ท่าออกกำลังกายทั้งหมดตามส่วนของร่างกาย และท่าที่แนะนำสำหรับกล้ามเนื้อที่ยังพัฒนาได้"),
 "IGUI_MIL_Tab_posture": ("Posture", "จัดท่า"),
 "IGUI_MIL_Tab_posture_Tip": ("Drag the green handles to set the posture: it decides which muscles get the XP.", "ลากจุดสีเขียวเพื่อจัดท่า ท่าทางเป็นตัวกำหนดว่ากล้ามเนื้อส่วนไหนได้ XP"),
 "IGUI_MIL_Tab_muscles": ("Muscles", "กล้ามเนื้อ"),
 "IGUI_MIL_Tab_muscles_Tip": ("All 40 muscles: XP this cycle, cooldown, fatigue, level, and the bonuses.", "กล้ามเนื้อทั้ง 40 จุด: XP รอบนี้, cooldown, ความล้า, เลเวล และโบนัส"),
 "IGUI_MIL_Next_library": ("Pick an exercise: Posture to set it up, or Start right away.", "เลือกท่า: กด \"จัดท่า\" เพื่อปรับก่อน หรือกด \"เริ่ม\" ได้เลย"),
 "IGUI_MIL_Next_posture": ("Drag the green handles, pick a target muscle if you like, then Start.", "ลากจุดสีเขียว เลือกกล้ามเนื้อเป้าหมายถ้าต้องการ แล้วกด \"เริ่ม\""),
 "IGUI_MIL_Next_muscles": ("Green = ready, blue = growing, yellow = nearly full, orange / red = full or resting.", "เขียว = พร้อมฝึก, ฟ้า = กำลังพัฒนา, เหลือง = ใกล้เต็ม, ส้ม/แดง = เต็มหรือกำลังพัก"),
 "IGUI_MIL_Fit_Area_recommended": ("Recommended", "แนะนำ"), "IGUI_MIL_Fit_Area_all": ("All", "ทั้งหมด"),
 "IGUI_MIL_Fit_Area_chest": ("Chest and shoulders", "อกและไหล่"), "IGUI_MIL_Fit_Area_back": ("Back", "หลัง"),
 "IGUI_MIL_Fit_Area_arms": ("Arms", "แขน"), "IGUI_MIL_Fit_Area_core": ("Core", "แกนกลาง"), "IGUI_MIL_Fit_Area_legs": ("Hips and legs", "สะโพกและขา"),
 "IGUI_MIL_Fit_Kind_reps": ("reps", "นับครั้ง"), "IGUI_MIL_Fit_Kind_hold": ("hold", "ค้างท่า"), "IGUI_MIL_Fit_Kind_selfres": ("self-resistance", "แรงต้านตัวเอง"),
 "IGUI_MIL_Fit_NowGives": ("A good rep now: +%1 XP (%2 lost to full / resting muscles)", "ทำดีหนึ่งครั้งตอนนี้: +%1 XP (เสีย %2 เพราะกล้ามเนื้อเต็มหรือพักอยู่)"),
 "IGUI_MIL_Fit_PostureBtn": ("Posture", "จัดท่า"),
 "IGUI_MIL_Fit_View_front": ("Front", "ด้านหน้า"), "IGUI_MIL_Fit_View_side": ("Side", "ด้านข้าง"), "IGUI_MIL_Fit_View_back": ("Back", "ด้านหลัง"),
 "IGUI_MIL_Fit_DragHelp": ("Drag a green handle along its line. Its bright part is the safe range.", "ลากจุดสีเขียวไปตามเส้นของมัน ช่วงที่สว่างคือช่วงที่ปลอดภัย"),
 "IGUI_MIL_Fit_EditorOff": ("The posture editor is off in the sandbox: every exercise uses its standard posture.", "ปิดตัวจัดท่าไว้ใน sandbox ทุกท่าใช้ท่ามาตรฐาน"),
 "IGUI_MIL_Fit_Presets": ("Saved postures", "ท่าที่บันทึกไว้"),
 "IGUI_MIL_Fit_SavePreset": ("Save %1", "บันทึก %1"), "IGUI_MIL_Fit_LoadPreset": ("Load %1", "โหลด %1"),
 "IGUI_MIL_Fit_ResetPosture": ("Standard", "ท่ามาตรฐาน"),
 "IGUI_MIL_Fit_Quality": ("Posture", "ท่าทาง"),
 "IGUI_MIL_Fit_PostureQuality": ("Posture quality: %1/100", "คุณภาพท่าทาง: %1/100"),
 "IGUI_MIL_Fit_TargetAccuracy": ("Target %1: accuracy %2/100", "เป้าหมาย %1: ตรงเป้า %2/100"),
 "IGUI_MIL_Fit_NoTarget": ("No target muscle -- click one in the list below to aim at it.", "ยังไม่ได้เลือกกล้ามเนื้อเป้าหมาย คลิกในรายการด้านล่างเพื่อเลือก"),
 "IGUI_MIL_Fit_InRange": ("good", "ดี"), "IGUI_MIL_Fit_OutRange": ("outside the safe range", "เกินช่วงที่ปลอดภัย"),
 "IGUI_MIL_Fit_Simulator": ("What one good rep gives now", "ทำดีหนึ่งครั้งตอนนี้ได้อะไร"),
 "IGUI_MIL_Fit_RepTotal": ("Per rep: +%1 XP, lost %2 (full or resting muscles never pass their XP on)", "ต่อครั้ง: +%1 XP, เสีย %2 (กล้ามเนื้อที่เต็มหรือพักอยู่ไม่โอน XP ไปให้ส่วนอื่น)"),
 "IGUI_MIL_Fit_CooldownLeft": ("cooldown %1", "พักอีก %1"),
 "IGUI_MIL_Fit_Primary": ("Primary: %1", "เป้าหลัก: %1"),
 "IGUI_MIL_Fit_PanelTitle": ("HARMONIE FITNESS", "HARMONIE FITNESS"),
 "IGUI_MIL_Fit_Active": ("ACTIVE", "กำลังฝึก"), "IGUI_MIL_Fit_Resting": ("RESTING", "พักอยู่"),
 "IGUI_MIL_Fit_Reps": ("REPS", "จำนวนครั้ง"), "IGUI_MIL_Fit_Held": ("HELD", "ค้างไว้"), "IGUI_MIL_Fit_Form": ("FORM", "ฟอร์ม"), "IGUI_MIL_Fit_Elapsed": ("ELAPSED", "เวลาที่ผ่านไป"),
 "IGUI_MIL_Fit_FormBar": ("Form: drag the dot back to the green", "ฟอร์ม: ลากจุดกลับเข้าช่องสีเขียว"),
 "IGUI_MIL_Fit_Continue": ("Continue", "ทำต่อ"), "IGUI_MIL_Fit_Rest": ("Rest", "พัก"), "IGUI_MIL_Fit_Adjust": ("Adjust posture", "ปรับท่า"),
 "IGUI_MIL_Fit_Finish": ("Finish", "จบ"),
 "IGUI_MIL_Fit_RepsHelp": ("Drag the green bar down and back up with the grey line.", "ลากแถบเขียวลงแล้วกลับขึ้น ตามเส้นสีเทา"),
 "IGUI_MIL_Fit_Tempo_slow": ("Tempo: slow", "จังหวะ: ช้า"), "IGUI_MIL_Fit_Tempo_normal": ("Tempo: normal", "จังหวะ: ปกติ"), "IGUI_MIL_Fit_Tempo_explosive": ("Tempo: explosive", "จังหวะ: ระเบิดแรง"),
 "IGUI_MIL_Fit_LastRep": ("Last rep: range %1/100, tempo %2/100", "ครั้งล่าสุด: ระยะ %1/100, จังหวะ %2/100"),
 "IGUI_MIL_Fit_HoldHelp": ("Keep the dot inside the green ring with the mouse.", "ใช้เมาส์รักษาจุดให้อยู่ในวงสีเขียว"),
 "IGUI_MIL_Fit_ResHelp": ("Left button = the working side, Space or right button = the resisting side.", "คลิกซ้ายค้าง = ฝั่งที่ออกแรง, Space หรือคลิกขวาค้าง = ฝั่งที่ต้าน"),
 "IGUI_MIL_Fit_Work": ("Work", "ออกแรง"), "IGUI_MIL_Fit_Resist": ("Resist", "ต้าน"),
 "IGUI_MIL_Fit_PhaseLift": ("Lift: work high, resist medium", "ยก: ออกแรงมาก ต้านปานกลาง"),
 "IGUI_MIL_Fit_PhaseLower": ("Lower: work medium, resist high", "ลง: ออกแรงปานกลาง ต้านมาก"),
 "IGUI_MIL_Fit_LastRes": ("Last rep: balance %1/100", "ครั้งล่าสุด: สมดุล %1/100"),
 "IGUI_MIL_Fit_Saturated": ("%1 is full (%2 XP) -- train another muscle while it recovers.", "%1 ได้ XP ครบ %2 แล้ว แนะนำให้เปลี่ยนไปฝึกส่วนอื่นระหว่างรอฟื้นตัว"),
 "IGUI_MIL_Fit_TooTired": ("Too tired to go on -- rest first.", "เหนื่อยเกินกว่าจะทำต่อ พักก่อน"),
 "IGUI_MIL_Fit_StiffIn": ("Stiffness like the game's own exercise: %2 start aching in %1 game h, for about %3 game h", "ปวดเมื่อยแบบการออกกำลังกายของเกม: %2 จะเริ่มปวดในอีก %1 ชม.ในเกม นานราว %3 ชม.ในเกม"),
 "IGUI_MIL_Fit_StiffNow": ("Stiffness like the game's own exercise: %1 aching now, about %2 game h still to come", "ปวดเมื่อยแบบการออกกำลังกายของเกม: %1 กำลังปวด อีกราว %2 ชม.ในเกม"),
 "IGUI_MIL_Fit_Area_arms": ("arms", "แขน"), "IGUI_MIL_Fit_Area_legs": ("legs", "ขา"),
 "IGUI_MIL_Fit_Area_chest": ("chest and upper back", "อกและหลังส่วนบน"), "IGUI_MIL_Fit_Area_abs": ("belly and lower back", "ท้องและหลังส่วนล่าง"),
 "IGUI_MIL_Fit_Gained": ("This workout: Strength +%1, Fitness +%2 (the game's push-ups in the same time: +%3)", "รอบนี้: ความแข็งแรง +%1 ความฟิต +%2 (วิดพื้นของเกมในเวลาเท่ากัน: +%3)"),
 "IGUI_MIL_Fit_SystemOff": ("The muscle system is off in the sandbox (DetailedMuscleSystem).", "ปิดระบบกล้ามเนื้อไว้ใน sandbox (DetailedMuscleSystem)"),
 "IGUI_MIL_Fit_NoAction": ("The game's exercise action is missing.", "ไม่พบท่าออกกำลังกายของเกม"),
 "IGUI_MIL_Fit_Status_all": ("All", "ทั้งหมด"), "IGUI_MIL_Fit_Status_READY": ("Ready", "พร้อมฝึก"), "IGUI_MIL_Fit_Status_TRAINING": ("Training", "กำลังพัฒนา"),
 "IGUI_MIL_Fit_Status_NEAR": ("Near limit", "ใกล้เต็ม"), "IGUI_MIL_Fit_Status_SATURATED": ("Saturated", "ได้ XP เต็ม"), "IGUI_MIL_Fit_Status_RECOVERING": ("Recovering", "กำลังฟื้นตัว"),
 "IGUI_MIL_Fit_Lv": ("Lv %1", "เลเวล %1"),
 "IGUI_MIL_Fit_CycleXP": ("This cycle: %1/%2 XP (room for %3)", "รอบนี้: %1/%2 XP (รับได้อีก %3)"),
 "IGUI_MIL_Fit_CooldownNone": ("No cooldown", "ไม่ได้พักอยู่"),
 "IGUI_MIL_Fit_Fatigue": ("Fatigue %1/100 (its group %2/100)", "ความล้า %1/100 (ทั้งกลุ่ม %2/100)"),
 "IGUI_MIL_Fit_LevelLine": ("Level %1: %2/%3 XP to the next", "เลเวล %1: %2/%3 XP ถึงระดับถัดไป"),
 "IGUI_MIL_Fit_LevelMax": ("Level 10 (max)", "เลเวล 10 (สูงสุด)"),
 "IGUI_MIL_Fit_BestFor": ("Trains it best:", "ท่าที่ฝึกส่วนนี้ได้ดีที่สุด:"),
 "IGUI_MIL_Fit_Bonuses": ("Permanent bonuses (from muscle levels)", "โบนัสถาวร (จากเลเวลกล้ามเนื้อ)"),
 "IGUI_MIL_Fit_BonusOff": ("Bonuses are off in the sandbox.", "ปิดโบนัสไว้ใน sandbox"),
 "IGUI_MIL_Fit_Bonus_chest": ("Chest: push exercises cost %1 percent less endurance", "อก: ท่าผลักเสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_shoulders": ("Shoulders: shoulder exercises cost %1 percent less endurance", "ไหล่: ท่าฝึกไหล่เสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_back": ("Back: %1 percent of the endurance spent walking with a heavy load comes back", "หลัง: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนเดินแบกของหนัก"),
 "IGUI_MIL_Fit_Bonus_biceps": ("Biceps: pull exercises cost %1 percent less endurance", "ต้นแขนหน้า: ท่าดึงเสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_triceps": ("Triceps: triceps exercises cost %1 percent less endurance", "ต้นแขนหลัง: ท่าฝึกต้นแขนหลังเสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_forearms": ("Forearms: forearm exercises cost %1 percent less endurance", "แขนท่อนล่าง: ท่าฝึกข้อมือเสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_abs": ("Abs: core exercises cost %1 percent less endurance", "หน้าท้อง: ท่าแกนกลางเสียความอึดน้อยลง %1 เปอร์เซ็นต์"),
 "IGUI_MIL_Fit_Bonus_glutes": ("Glutes: %1 percent of the endurance spent moving comes back", "สะโพก: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนเคลื่อนที่"),
 "IGUI_MIL_Fit_Bonus_quads": ("Quads: %1 percent of the endurance spent running or climbing comes back", "ต้นขาหน้า: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนวิ่งหรือปีน"),
 "IGUI_MIL_Fit_Bonus_hamstrings": ("Hamstrings: %1 percent of the endurance spent moving comes back", "ต้นขาหลัง: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนเคลื่อนที่"),
 "IGUI_MIL_Fit_Bonus_calves": ("Calves: %1 percent of the endurance spent walking comes back", "น่อง: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนเดิน"),
 "IGUI_MIL_Fit_Bonus_tibialis": ("Shins: %1 percent of the endurance spent walking comes back", "หน้าแข้ง: ได้ความอึดคืน %1 เปอร์เซ็นต์ตอนเดิน"),
}
GUIDE = [
 (("The idea", "แนวคิด"), ("The posture decides which muscles get the XP. 40 muscle targets each have their own XP limit per recovery cycle and their own cooldown: when one is full, change the posture or train another part while it recovers.", "ท่าทางเป็นตัวกำหนดว่ากล้ามเนื้อส่วนไหนได้ XP กล้ามเนื้อทั้ง 40 จุดมีเพดาน XP ต่อรอบและ cooldown ของตัวเอง เมื่อส่วนไหนเต็มแล้ว ให้ปรับท่าหรือไปฝึกส่วนอื่นระหว่างรอมันฟื้นตัว")),
 (("Set the posture", "จัดท่า"), ("In the Posture tab drag the green handles (front and side view). Each handle moves only along its own line; its bright part is safe. The list on the right shows at once how a good rep spreads its XP and what is lost to full or resting muscles. Click a muscle to make it your target.", "ในแท็บจัดท่า ลากจุดสีเขียว (มุมมองด้านหน้าและด้านข้าง) แต่ละจุดเลื่อนได้ตามเส้นของมันเท่านั้น ช่วงที่สว่างคือช่วงที่ปลอดภัย รายการทางขวาจะบอกทันทีว่าทำดีหนึ่งครั้งได้ XP ไปที่ไหนบ้าง และเสียไปเท่าไรเพราะกล้ามเนื้อเต็มหรือพักอยู่ คลิกที่กล้ามเนื้อเพื่อตั้งเป็นเป้าหมาย")),
 (("Rep exercises", "ท่านับครั้ง"), ("Drag the green bar down the track and back up, following the grey line. A deep, steady rep gives the most; a half rep counts by its depth. Pick the tempo on the right.", "ลากแถบเขียวลงตามราง แล้วกลับขึ้น ตามเส้นสีเทา ลงลึกและสม่ำเสมอได้มากที่สุด ทำครึ่งเดียวก็นับตามความลึก เลือกจังหวะได้ทางขวา")),
 (("Holds and self-resistance", "ท่าค้างและแรงต้านตัวเอง"), ("Holds (plank, wall sit...): keep the dot in the green ring with the mouse; XP comes per second really held. Self-resistance: hold the left button for the working side and Space (or the right button) for the resisting side, and keep both bars in their green zones.", "ท่าค้าง (แพลงก์ นั่งพิงกำแพง ...): ใช้เมาส์รักษาจุดให้อยู่ในวงสีเขียว ได้ XP ตามวินาทีที่ค้างได้จริง ท่าแรงต้านตัวเอง: กดคลิกซ้ายค้างสำหรับฝั่งที่ออกแรง และ Space (หรือคลิกขวา) สำหรับฝั่งที่ต้าน รักษาทั้งสองแถบให้อยู่ในช่องสีเขียว")),
 (("Form", "ฟอร์ม"), ("While you exercise the form dot slowly drifts off the line -- faster when the working muscles are tired. Drag it back to the green; bad form lowers the posture quality and the XP.", "ระหว่างออกกำลังกาย จุดฟอร์มจะค่อยๆ เลื่อนออกจากแนว ยิ่งกล้ามเนื้อล้ายิ่งเลื่อนเร็ว ลากกลับเข้าช่องสีเขียว ฟอร์มที่เสียทำให้คุณภาพท่าและ XP ลดลง")),
 (("Caps, cooldowns, fatigue", "เพดาน cooldown และความล้า"), ("Large muscles take 150 XP a cycle (8 game h cooldown), medium 100 (6 h), small 75 (4 h), stabilisers 60 (3 h). A full muscle gets nothing until it has rested and its fatigue is low -- it still tires, and its XP is never moved to other muscles. Muscles of one group share a fatigue, so changing the posture does not give a fresh muscle.", "กล้ามเนื้อใหญ่รับได้ 150 XP ต่อรอบ (พัก 8 ชั่วโมงในเกม) ขนาดกลาง 100 (6 ชม.) ขนาดเล็ก 75 (4 ชม.) กล้ามเนื้อพยุง 60 (3 ชม.) กล้ามเนื้อที่เต็มแล้วจะไม่ได้อะไรจนกว่าจะพักครบและความล้าลดลง มันยังล้าเพิ่มได้ และ XP ของมันจะไม่ถูกโอนไปให้ส่วนอื่น กล้ามเนื้อกลุ่มเดียวกันมีความล้าร่วมกัน การเปลี่ยนท่าจึงไม่ได้ให้กล้ามเนื้อสดใหม่")),
 (("Levels, skills, bonuses", "เลเวล สกิล และโบนัส"), ("Every muscle has its own level 0 to 10 from all the XP it ever got. Strength and Fitness XP: a set spends endurance as fast as the game's push-ups and stops at the same tiredness, so it lasts as long; done perfectly it gives 1.7 times (by default) the push-ups' XP for that time, split between the two skills by the exercise. Bad form, a missed tempo or full muscles give less. The workout panel shows both numbers. As with the game's own exercise, the worked parts get stiff about 12 game hours later -- as much as a vanilla set that tired you as much, less once you train regularly. Muscle levels give small bonuses: the Muscles tab lists them.", "กล้ามเนื้อทุกจุดมีเลเวล 0 ถึง 10 ของตัวเอง จาก XP ทั้งหมดที่เคยได้ ส่วน XP ความแข็งแรง (Strength) และความฟิต (Fitness): หนึ่งเซ็ตใช้ความอึดเร็วเท่าวิดพื้นของเกม และหยุดที่ระดับเหนื่อยเดียวกัน จึงใช้เวลาเท่ากัน ถ้าทำได้สมบูรณ์ทุกครั้งจะได้ XP มากกว่าวิดพื้นของเกมในเวลาเท่ากัน 1.7 เท่า (ค่าเริ่มต้น) แบ่งให้สองสกิลตามท่า ฟอร์มไม่ดี จังหวะไม่ตรง หรือกล้ามเนื้อเต็ม จะได้น้อยลง หน้าต่างระหว่างฝึกแสดงทั้งสองตัวเลข เหมือนการออกกำลังกายของเกม ส่วนที่ฝึกจะปวดเมื่อยหลังจากนั้นราว 12 ชั่วโมงในเกม ปวดเท่ากับเซ็ตของเกมที่เหนื่อยเท่ากัน และปวดน้อยลงเมื่อฝึกสม่ำเสมอ เลเวลกล้ามเนื้อให้โบนัสเล็กน้อย ดูได้ในแท็บกล้ามเนื้อ")),
 (("When you can not", "เมื่อออกกำลังกายไม่ได้"), ("The game does not let you exercise while too tired, carrying too much, in too much pain, in a car or climbing; a grey Start button says why. Walking off ends the exercise. Your hand items and worn bags come off for it and go back on afterwards.", "เกมไม่ให้ออกกำลังกายตอนเหนื่อยเกินไป แบกของหนักเกินไป เจ็บมากเกินไป อยู่ในรถ หรือกำลังปีน ปุ่ม \"เริ่ม\" สีเทาจะบอกเหตุผล การเดินออกไปทำให้จบการออกกำลังกาย ของในมือและกระเป๋าที่สะพายจะถูกถอดออกระหว่างฝึก แล้วใส่กลับให้หลังจบ")),
]
for k, v in MUSCLES.items(): T["IGUI_MIL_M_" + k] = v
for k, v in EXERCISES.items(): T["IGUI_MIL_Ex_" + k] = v
for k, v in CONTROLS.items():
    T["IGUI_MIL_Ctl_" + k] = (v[0], v[1])
    T["IGUI_MIL_CtlTip_" + k] = (v[2], v[3])
T.update(UI)
for i, (t, b) in enumerate(GUIDE, 1):
    T["IGUI_MIL_Guide_%d_Title" % i] = t
    T["IGUI_MIL_Guide_%d_Body" % i] = b
# keys of the first version that are gone
for k in ("IGUI_MIL_Tab_fitness", "IGUI_MIL_Tab_fitness_Tip", "IGUI_MIL_Next_fitness"):
    pass

for i, lang in enumerate(("EN", "TH")):
    p = DST % lang
    old = json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {}
    out = {k: v for k, v in old.items() if k.startswith("IGUI_HUB_")}
    for k, v in T.items():
        out[k] = v[i]
    with open(p, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=4)
        f.write("\n")
    print(lang, len(out), "keys")
