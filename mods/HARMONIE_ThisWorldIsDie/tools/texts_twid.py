#!/usr/bin/env python3
"""HARMONIE - THIS WORLD IS DIE: every text (EN + TH) and the sandbox file.
Run: python3 tools/texts_twid.py   (writes Translate/*/IG_UI.json, Sandbox.json, sandbox-options.txt)
"{pc}" = the percent sign (the game formats translations). "|" = new line in a tip.
"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "42", "media")
X = {}
def t(k, en, th): assert k not in X, k; X[k] = (en, th)

# window
t("Tab_map", "Map", "แผนที่"); t("Tab_party", "Party", "ปาร์ตี้"); t("Tab_missions", "Missions", "ภารกิจ")
t("Tab_body", "Body", "ร่างกาย"); t("Tab_log", "Log", "บันทึก"); t("Tab_guide", "Guide", "คู่มือ"); t("Tab_admin", "Admin", "แอดมิน"); t("Tab_explore", "Areas", "สร้างจุดสำรวจ"); t("Tab_make", "Make missions", "สร้างภารกิจ"); t("Tab_balance", "Balance", "บาลานซ์")
t("Tab_sound", "Sound", "เสียง"); t("Tab_shop", "Exchange", "แลกเปลี่ยน"); t("Close", "Close", "ปิด"); t("CloseTip", "Close the window (ESC)", "ปิดหน้าต่าง (ESC)")
t("Wait", "Waiting for the server ...", "กำลังรอข้อมูลจากเซิร์ฟเวอร์ ...")
t("DrawError", "Part \"%1\" could not be drawn (the reason is in console.txt)", "วาดส่วน \"%1\" ไม่ได้ (ดูสาเหตุใน console.txt)")
t("Hud_drag", "Drag: move", "ลาก: ย้ายที่"); t("Hud_fold", "Fold", "ย่อ"); t("Hud_unfold", "Unfold", "ขยาย"); t("Hud_clear", "Background %1{pc}. Click or turn the wheel", "พื้นหลัง %1{pc} คลิกหรือหมุนล้อเมาส์"); t("FloatHelp", "Click: open. Drag: move.", "คลิก: เปิด  ลาก: ย้ายที่")
# map
t("OpenAreas", "Open areas: %1", "พื้นที่ที่เปิดอยู่: %1"); t("Colony", "Colony", "Colony")
t("Jump_me", "Where I am", "ตำแหน่งของฉัน"); t("OnWayBack", "You are on the way back.", "คุณกำลังเดินทางกลับ")
t("NoAreas", "No area is open right now. When an admin opens one, it appears here and on the map.", "ตอนนี้ยังไม่มีพื้นที่เปิด เมื่อแอดมินเปิดพื้นที่ จะขึ้นที่นี่และบนแผนที่")
t("Seats", "%1 / %2 people", "%1 / %2 คน"); t("CardParty", "Party of up to %1", "ปาร์ตี้ได้ไม่เกิน %1 คน")
for i, (a, b) in enumerate([("No zombies", "ไม่มีซอมบี้"), ("Few zombies", "ซอมบี้น้อย"), ("Some zombies", "ซอมบี้ปานกลาง"), ("Many zombies", "ซอมบี้เยอะ"), ("Swarming", "ซอมบี้แน่นมาก")]): t(f"Zlevel_{i}", a, b)
t("Travel", "Travel", "เดินทาง"); t("TravelParty", "Travel with the party", "เดินทางทั้งปาร์ตี้")
t("TravelTip", "Travel|You land at a random place inside the area. A party lands together.", "เดินทาง|ไปลงจุดสุ่มในพื้นที่ ถ้ามีปาร์ตี้จะลงใกล้กันทั้งหมด")
t("GoHome", "Return to the colony", "กลับ colony"); t("GoHomeTip", "Return|You keep everything you carry.", "กลับ colony|ของที่ถืออยู่ติดตัวกลับมาด้วย")
# party
t("Party_mine", "My party", "ปาร์ตี้ของฉัน"); t("Party_online", "Players online", "ผู้เล่นออนไลน์")
t("Party_none", "You are not in a party. Invite somebody from the list on the right, or travel alone.", "คุณยังไม่มีปาร์ตี้ กดเชิญจากรายชื่อด้านขวา หรือจะเดินทางคนเดียวก็ได้")
t("Party_alone", "Nobody else is online.", "ไม่มีผู้เล่นคนอื่นออนไลน์")
t("Party_help", "Press \"I am ready\". The leader then starts the trip for everybody.", "กด \"พร้อมแล้ว\" จากนั้นหัวหน้าปาร์ตี้จะเป็นคนกดเดินทางให้ทุกคน")
t("Party_helplead", "You lead this party. When everybody is ready, choose an area on the Map tab and press Travel. Either all go or nobody.", "คุณเป็นหัวหน้าปาร์ตี้ เมื่อทุกคนพร้อม ให้เลือกพื้นที่ในแท็บแผนที่แล้วกดเดินทาง ถ้าที่ว่างไม่พอทั้งปาร์ตี้ จะไม่มีใครถูกส่งไป")
t("Party_offline", "offline", "ออฟไลน์"); t("Party_inarea", "in the area", "อยู่ในพื้นที่"); t("Party_travel", "travelling", "กำลังเดินทาง")
t("Party_leader", "leader", "หัวหน้า"); t("Party_isready", "ready", "พร้อม"); t("Party_waiting", "not ready", "ยังไม่พร้อม")
t("Party_ready", "ready", "พร้อมแล้ว"); t("Party_loading", "loading", "กำลังโหลด")
t("Accept", "Accept", "รับ"); t("Decline", "Decline", "ปฏิเสธ"); t("Kick", "Remove", "เอาออก"); t("Leave", "Leave the party", "ออกจากปาร์ตี้")
t("Ready", "I am ready", "พร้อมแล้ว"); t("NotReady", "Not ready yet", "ยังไม่พร้อม"); t("Invite", "Invite", "เชิญ"); t("InParty", "In a party", "มีปาร์ตี้แล้ว")
# later
# log
# missions
t("Mis_mine", "My missions: %1", "ภารกิจของฉัน: %1"); t("Mis_board", "Board of the colony (%1)", "กระดานกลาง (%1)"); t("Mis_next", "All new at %2, in %1", "สุ่มใหม่ทั้งหมดเวลา %2 (อีก %1)")
t("Mis_count", "Finished so far: %1", "ทำสำเร็จแล้ว: %1 งาน"); t("Mis_none", "Nothing to do right now. Take one from the board on the right.", "ตอนนี้ไม่มีงานค้าง เลือกเพิ่มจากกระดานทางขวาได้")
t("Mis_off", "Missions are switched off on this server.", "เซิร์ฟเวอร์นี้ปิดระบบภารกิจ")
t("Mis_hunt", "Kill %1 zombies", "กำจัดซอมบี้ %1 ตัว"); t("Mis_scout", "Scout %1 marked points", "สำรวจจุดที่กำหนด %1 จุด")
t("Mis_bring", "Bring %1 x %2", "นำ %2 มาส่ง %1 ชิ้น"); t("Mis_time", "Stay inside for %1 min on one trip and come home", "อยู่ในพื้นที่ให้ครบ %1 นาทีในรอบเดียว แล้วกลับบ้าน")
t("Mis_quiet", "Stay inside for %1 min without killing and come home", "อยู่ในพื้นที่ %1 นาทีโดยไม่ฆ่าซอมบี้ แล้วกลับบ้าน")
t("Mis_spree", "Kill %1 zombies on one trip", "กำจัดซอมบี้ %1 ตัวในรอบเดียว"); t("Mis_clean", "Stay inside for %1 min and come home with at most %2 radiation", "อยู่ในพื้นที่ให้ครบ %1 นาที แล้วกลับบ้านโดยมีกัมมันตรังสีไม่เกิน %2")
t("Mis_trips", "Go out and come home %1 times", "ออกเดินทางแล้วกลับบ้านได้ %1 รอบ"); t("Mis_core", "Be there when %1 gas machines are switched off", "ปิดเครื่องปล่อยก๊าซ %1 เครื่อง"); t("Mis_deep", "Reach floor B%1 of a bunker", "ลงไปให้ถึงชั้น B%1 ของบังเกอร์")
t("Mis_hunt_t", "In any open area, on as many trips as you need. Kills of your party in the same area count too.", "ในพื้นที่ไหนก็ได้ กี่รอบก็ได้ ซอมบี้ที่ปาร์ตี้ในพื้นที่เดียวกันฆ่าก็นับ")
t("Mis_scout_t", "Blue points on the map, three in every open area. It is enough that one of the party gets there.", "จุดสีฟ้าบนแผนที่ มีพื้นที่ละ 3 จุด คนในปาร์ตี้ไปถึงคนเดียวก็นับให้ทุกคนที่มีงานนี้")
t("Mis_bring_t", "Hand them over here while you carry them. Favourites, things you wear and things more than half used up are never taken.", "พกติดตัวแล้วกดส่งที่นี่ จะไม่หยิบของที่กดถูกใจ สวมอยู่ หรือใช้ไปเกินครึ่ง")
t("Mis_time_t", "Leave through a way out. Being brought back or dying does not count.", "ต้องกลับทางจุดถอนตัว ถ้าถูกพากลับหรือตายจะไม่นับ")
t("Mis_quiet_t", "Only your own kills count against you. Leave through a way out.", "นับเฉพาะซอมบี้ที่คุณฆ่าเอง และต้องกลับทางจุดถอนตัว")
t("Mis_spree_t", "All on the same trip: going home or dying starts the count again. Kills of your party in the same area count too.", "ต้องครบในรอบเดียว ถ้ากลับบ้านหรือตายจะเริ่มนับใหม่ ซอมบี้ที่ปาร์ตี้ในพื้นที่เดียวกันฆ่าก็นับ")
t("Mis_clean_t", "Mask, filter and roofs keep the number low. Leave through a way out.", "หน้ากาก ฟิลเตอร์ และการหลบในอาคารช่วยให้ค่าต่ำ ต้องกลับทางจุดถอนตัว")
t("Mis_trips_t", "Every return through a way out counts, when you were inside for 3 minutes or more.", "นับทุกครั้งที่กลับทางจุดถอนตัว โดยต้องอยู่ในพื้นที่อย่างน้อย 3 นาที")
t("Mis_core_t", "Everybody who is below when the machine stops gets it.", "ทุกคนที่อยู่ในบังเกอร์ตอนเครื่องหยุดจะได้นับ"); t("Mis_deep_t", "Only the floor counts. How you come home is your own business.", "นับแค่ว่าลงไปถึงชั้นนั้น จะกลับขึ้นมายังไงก็แล้วแต่คุณ")
t("Mis_waitnight", "(waiting for the night)", "(รอกลางคืน)"); t("Mis_make", "Make missions", "สร้างภารกิจ"); t("Mis_makeTip", "Admin: own missions, and which ones the board may draw.", "แอดมิน: สร้างภารกิจเอง และเลือกว่ากระดานจะสุ่มงานไหนได้บ้าง")
t("Cond", "Only: %1", "เงื่อนไข: %1"); t("Cond_bunker", "in a bunker", "ในบังเกอร์"); t("Cond_night", "at night (21:00 - 5:00)", "ตอนกลางคืน (21:00 - 5:00)"); t("Cond_team", "at most %1 of your party there, you too", "ปาร์ตี้ในพื้นที่ไม่เกิน %1 คนรวมตัวเอง"); t("Cond_limit", "within %1 min after arriving", "ภายใน %1 นาทีหลังถึงพื้นที่"); t("Cond_melee", "without guns", "ห้ามใช้ปืน"); t("Cond_bare", "without a working mask", "ไม่ใส่หน้ากากที่ใช้งานได้"); t("Mis_lefttime", "%1 left", "เหลือ %1"); t("Cond_solo", "without your party", "ไปคนเดียว ไม่มีปาร์ตี้")
for k, a, b in [("hunt", "Zombies", "ซอมบี้"), ("scout", "Scouting", "สำรวจ"), ("time", "Time inside", "อยู่ให้ครบ"), ("quiet", "Quiet", "ลอบเร้น"), ("spree", "One trip hunt", "ล่ารอบเดียว"), ("clean", "Clean lungs", "ปอดสะอาด"), ("trips", "Trips home", "กลับบ้านให้ได้"), ("core", "Gas machine", "ปิดเครื่องก๊าซ"), ("deep", "Go deep", "ลงให้ลึก"), ("bring", "Bring things", "หาของมาส่ง")]: t("Mshort_" + k, a, b)
t("Mis_reward", "Reward: %1", "รางวัล: %1"); t("Mis_done", "Done! Get your reward in the colony", "สำเร็จ! รับรางวัลที่ colony"); t("Mis_trip", "Not on a trip", "ยังไม่ได้ออกเดินทาง")
for k, a, b in [("loud", "You have killed: try again on the next trip", "ฆ่าซอมบี้ไปแล้ว: ลองใหม่รอบหน้า"), ("zone", "Not this kind of area", "ไม่ใช่พื้นที่ประเภทนี้"), ("bunker", "Only in a bunker", "ต้องอยู่ในบังเกอร์"), ("comp", "Too many of your party were there: try again on the next trip", "ปาร์ตี้ในพื้นที่เกินจำนวน: ลองใหม่รอบหน้า"), ("late", "Too late: try again on the next trip", "เกินเวลาแล้ว: ลองใหม่รอบหน้า"), ("mask", "You wear a mask", "ใส่หน้ากากอยู่ จึงไม่นับ"), ("rad", "Too much radiation in the body", "กัมมันตรังสีในตัวเกินกำหนดแล้ว")]: t("Mbad_" + k, a, b)
t("Mis_gohome", "Long enough: go to a way out", "ครบเวลาแล้ว: ไปจุดถอนตัว")
t("Mis_incolony", "Only in the colony", "ทำได้ใน colony เท่านั้น"); t("Mis_take", "Take it", "รับงาน"); t("Mis_full", "All places are taken: finish one first", "ช่องเต็ม: ทำงานให้เสร็จก่อนจึงมีช่องว่าง"); t("Mis_cool", "Next one in %1", "รับใบต่อไปได้ในอีก %1"); t("Mis_today", "Until the next change", "ทำได้จนถึงรอบสุ่มใหม่"); t("Mis_fromboard", "From the board", "งานจากกระดานกลาง"); t("Mis_free", "%1 free: take one from the board", "ว่าง %1 ช่อง: รับเพิ่มจากกระดานกลางได้"); t("Mode_low", "Low risk", "เสี่ยงต่ำ"); t("Mode_normal", "Normal", "ปกติ"); t("Mode_high", "High risk", "เสี่ยงสูง"); t("Mode_tip", "How dangerous your missions of the day are|Below: how likely 1 to 5 skulls are. A change counts from the next draw at %1.", "ความเสี่ยงของภารกิจส่วนตัว|ด้านล่างคือโอกาสได้ภารกิจ 1 ถึง 5 กะโหลก เปลี่ยนแล้วมีผลตอนสุ่มรอบถัดไป %1"); t("Mode_next", "This mode counts from the next draw at %1", "โหมดนี้เริ่มใช้ตอนสุ่มรอบถัดไป %1"); t("Mis_empty", "The board is empty. New missions come with the next change.", "กระดานว่างแล้ว รองานชุดใหม่รอบถัดไป"); t("Mis_claim", "Get the reward", "รับรางวัล")
t("Mis_give", "Hand over", "ส่งของ"); t("Mis_giveTip", "Takes what you carry, in several goes if you like.", "หยิบของที่พกอยู่ ทยอยส่งได้")
t("Mis_drop", "Give up", "ยกเลิกงาน"); t("Mis_dropSure", "Really?", "แน่ใจ?"); t("Mis_dropTip", "It cannot be taken again, and what you handed over is gone.", "รับงานนี้ซ้ำไม่ได้ และของที่ส่งไปแล้วไม่คืน")
t("Mis_roll", "New board", "สุ่มงานใหม่"); t("Mis_rollTip", "Admin: other cards on the board. Missions of players stay.", "แอดมิน: เปลี่ยนงานบนกระดานกลาง งานของผู้เล่นไม่เปลี่ยน"); t("Mis_day", "New day", "เริ่มวันใหม่"); t("Mis_dayTip", "Admin: as at the daily change. New board, and new missions for everybody; unfinished ones of the day are gone.", "แอดมิน: เหมือนถึงเวลารีเซ็ตประจำวัน กระดานและภารกิจประจำวันของทุกคนถูกสุ่มใหม่ งานประจำวันที่ยังไม่เสร็จจะหายไป")
t("Mis_test", "Finish mine", "ทำของฉันให้เสร็จ"); t("Mis_testTip", "Admin, for trying it out: my missions are done at once.", "แอดมิน สำหรับทดสอบ: งานของฉันสำเร็จทันที")
t("Msg_misdone", "Mission done! The reward waits in the colony, and one place is free.", "ภารกิจสำเร็จ! รอรับรางวัลที่ colony และมีช่องว่างเพิ่ม 1 ช่อง"); t("Msg_misall", "All missions of today are done!", "ทำภารกิจวันนี้ครบแล้ว!"); t("Msg_misday", "New missions for today: %1", "ได้ภารกิจของวันนี้แล้ว %1 งาน"); t("Why_miscool", "You can take the next one in %1", "รับใบต่อไปได้ในอีก %1"); t("Why_misdaily", "Missions of the day cannot be given up.", "ยกเลิกภารกิจประจำวันไม่ได้"); t("Msg_mispaid", "+%1 QP! You have %2 QP.", "ได้ %1 QP! ตอนนี้มี %2 QP"); t("Msg_bought", "It is in your bag. -%1 QP, %2 QP left.", "ของอยู่ในกระเป๋าแล้ว ใช้ %1 QP เหลือ %2 QP"); t("Points", "%1 QP", "%1 QP"); t("Why_points", "%1 QP are missing", "QP ไม่พอ ขาดอีก %1 QP"); t("Why_shopgone", "The list has just changed. Look again.", "รายการเพิ่งเปลี่ยน ดูใหม่อีกครั้ง"); 
t("Why_misgone", "This mission is not there any more", "ไม่มีงานนี้แล้ว"); t("Why_mismany", "All %1 places are taken. Finish one first.", "ช่องเต็มแล้ว (%1) ทำงานให้เสร็จก่อน"); t("Why_misnone", "You carry nothing of that (favourites, worn, used up and exchanged things do not count)", "ไม่มีของที่ต้องการติดตัว (ไม่นับของที่กดถูกใจ สวมอยู่ ใช้ไปเกินครึ่ง หรือแลกมาด้วย QP)")
t("Hud_mis", "Mission, %1: %2", "งาน %1: %2"); t("Hud_mark", "nearest %1 tiles, %2", "ใกล้สุด %1 ช่อง ทาง%2")
for k, a, b in [("trips", "Trips", "ออกเดินทาง"), ("home", "Came home", "กลับเองได้"), ("dead", "Died", "เสียชีวิต"), ("kills", "Zombies killed", "ฆ่าซอมบี้"), ("time", "Time inside", "เวลาในพื้นที่"), ("missions", "Missions", "ภารกิจ")]: t("Stat_" + k, a, b)
t("Log_more", "Zombies killed: %1   radiation: %2   missions done on return: %3", "ฆ่าซอมบี้: %1   กัมมันตรังสี: %2   ภารกิจที่สำเร็จตอนกลับ: %3")
t("Log_title", "My trips", "การเดินทางของฉัน"); t("Log_none", "No trips yet.", "ยังไม่เคยเดินทาง")
t("Log_inside", "%1 inside", "อยู่ในพื้นที่ %1"); t("Log_never", "never got in", "ไม่ได้เข้าพื้นที่")
t("Log_minago", "%1 min ago", "%1 นาทีที่แล้ว"); t("Log_hourago", "%1 hours ago", "%1 ชั่วโมงที่แล้ว")
for k, a, b in [("home", "Returned by yourself", "กลับมาเอง"), ("closed", "The area closed, you were brought back", "พื้นที่ปิด คุณถูกพากลับ"), ("idle", "Nobody pressed on the loading screen, the seat was freed", "ไม่ได้กดที่หน้าโหลดนานเกินไป ที่ว่างถูกคืน"),
                ("loadfail", "The area could not be loaded in time, you are back where you were", "โหลดพื้นที่ไม่สำเร็จในเวลาที่กำหนด พากลับจุดเดิม"), ("relog", "The connection was lost while travelling", "หลุดระหว่างเดินทาง"), ("admin", "An admin brought you back", "แอดมินพากลับ"), ("dead", "Died in the area", "เสียชีวิตในพื้นที่")]: t("Back_" + k, a, b)
# guide
G = [("open", "1. An area opens", "1. พื้นที่เปิด", "An admin opens a part of the map for a limited time. The Map tab shows the time left, how many people fit, and how many zombies to expect.", "แอดมินเปิดพื้นที่บนแผนที่ในเวลาจำกัด แท็บแผนที่บอกเวลาที่เหลือ จำนวนคนที่รับได้ และซอมบี้มากน้อยแค่ไหน"),
     ("travel", "2. Travel", "2. เดินทาง", "Press Travel in the colony. Alone you land at a random place. A party lands together: everybody presses ready, then the leader starts.", "กดเดินทางตอนอยู่ใน colony ไปคนเดียวจะลงจุดสุ่ม ไปเป็นปาร์ตี้จะลงใกล้กัน โดยทุกคนกดพร้อม แล้วหัวหน้าเป็นคนกดเดินทาง"),
     ("load", "3. The loading screen", "3. หน้าโหลด", "When it says ready, press anywhere. If loading fails you are put back where you were. If you never press, you return to the colony and somebody else gets the seat.", "เมื่อขึ้นว่าพร้อมแล้ว กดตรงไหนก็ได้ ถ้าโหลดไม่สำเร็จจะพากลับจุดเดิม ถ้าไม่กดนานเกินไปจะกลับ colony และคืนที่ว่างให้คนอื่น"),
     ("guard", "4. Protection", "4. ช่วงป้องกัน", "After pressing, nothing can hurt or see you for some seconds. The small window counts down. Attacking ends it at once.", "หลังกดออกจากหน้าโหลด คุณจะเป็นอมตะและซอมบี้มองไม่เห็นไม่กี่วินาที หน้าต่างเล็กจะนับถอยหลังให้ ถ้าโจมตีจะหมดทันที"),
     ("search", "5. Search quietly", "5. ค้นหาอย่างเงียบๆ", "Take what you can carry and avoid the zombies. They stand everywhere in the area and do not come in waves. Vehicles of the area disappear with it: leave nothing in them.", "เก็บของเท่าที่ถือไหวและหลบซอมบี้ ซอมบี้กระจายอยู่ทั่วพื้นที่ ไม่ได้บุกมาเป็นระลอก รถของพื้นที่จะหายไปเมื่อพื้นที่ปิด อย่าทิ้งของไว้ในรถ"),
     ("mask", "6. Wear a mask", "6. ใส่หน้ากาก", "The air outside is radioactive. A mask with a filter makes it one step weaker, and the filter is used up while you breathe. Take a spare one. Any building makes it one step weaker again. Some places inside an area are stronger than the rest.", "อากาศข้างนอกมีกัมมันตรังสี หน้ากากที่มีฟิลเตอร์ช่วยลดความแรงลงหนึ่งระดับ แต่ฟิลเตอร์หมดไปเรื่อยๆ ระหว่างหายใจ ควรพกสำรองไว้ การอยู่ในอาคารช่วยลดลงได้อีกหนึ่งระดับ บางจุดในพื้นที่แรงกว่าที่อื่น"),
     ("home", "8. Reach a way out", "8. ไปที่จุดถอนตัว", "The green squares on the map and the green arrow show the ways out. Just stand in the green ring: after 10 seconds you travel home. Leaving the ring stops the count. After the time is up you have a few minutes, but the radiation is severe and no mask helps.", "จุดเขียวบนแผนที่และลูกศรเขียวบอกจุดถอนตัว แค่ไปยืนในวงสีเขียว นับครบ 10 วินาทีก็จะเดินทางกลับเอง ถ้าเดินออกจากวงจะหยุดนับ เมื่อหมดเวลาจะเหลืออีกไม่กี่นาที แต่รังสีจะรุนแรงและหน้ากากช่วยไม่ได้"),
     ("body", "9. Recover at home", "9. พักฟื้นที่บ้าน", "Two points of radiation take one percent off your highest endurance: at 100 only half is left. It never takes health. It changes every 30 seconds: safe -1, light +1, dense +5, severe +20. No place is free of it: in the colony the air is light, and only in a building it is safe and goes down.", "รังสี 2 แต้ม ลดเพดาน endurance ลง 1{pc} ครบ 100 จะเหลือครึ่งเดียว แต่ไม่ลดเลือด ค่าจะเปลี่ยนทุก 30 วินาที: ปลอดภัย -1 บางเบา +1 หนาแน่น +5 รุนแรง +20 ไม่มีที่ไหนบนโลกที่ไม่มีรังสี แม้ใน colony ก็บางเบา ต้องเข้าไปอยู่ในอาคารจึงจะปลอดภัยและค่าลดลง")]
G.append(("suit", "10. Wear a suit", "10. ใส่ชุดป้องกัน", "Every 30 seconds without a protective suit adds one more point wherever it is not safe. With more than 50 in the body the air can also burn your skin at each of these checks, every wound deeper than the last. The mask protects the lungs alone.", "ทุก 30 วินาทีที่ไม่ใส่ชุดป้องกันในที่ที่ไม่ปลอดภัย กัมมันตรังสีจะเพิ่มอีก 1 แต้ม ถ้าในตัวเกิน 50 จะมีโอกาสเกิดแผลไหม้ทุกครั้งที่เช็ค และแผลจะหนักขึ้นเรื่อยๆ หน้ากากป้องกันแค่ปอด"))
G.append(("bunker", "11. Bunker raids", "11. บุกบังเกอร์", "A bunker lies under the ground. Right-click at the hatches to go down floor by floor. On the deepest floor switch the gas machine off and stay close for a minute: it is loud. Then the air is light, the strong box is full and a second way out opens. What you leave down there is lost when the bunker closes.", "บังเกอร์อยู่ใต้ดิน คลิกขวาที่ช่องเพื่อลงไปทีละชั้น ชั้นลึกสุดให้ปิดเครื่องปล่อยก๊าซแล้วอยู่ใกล้เครื่องหนึ่งนาที เสียงจะดังมาก เสร็จแล้วอากาศจะเหลือแค่บางเบา กล่องเสบียงจะเต็ม และมีทางออกที่สองเปิด ของที่ทิ้งไว้ข้างล่างจะหายเมื่อบังเกอร์ปิด"))
G.append(("missions", "7. Missions", "7. ภารกิจ", "You have five places for missions, and every day they are filled with missions of your own. Choose low, normal or high risk for the next day. A finished mission leaves its place free, and you may fill it from the board of the colony. A card goes to one player only, and after each you wait an hour. Everything is drawn again at 6:00. Skulls show the danger, not the reward. In the colony you get QP (QuestPoint), and exchange them for things on the Exchange tab.", "แต่ละคนมีช่องภารกิจ 5 ช่อง ทุกวันจะสุ่มภารกิจส่วนตัวมาให้จนเต็ม เลือกโหมดเสี่ยงต่ำ ปกติ หรือเสี่ยงสูงสำหรับรอบถัดไปได้ ทำเสร็จหนึ่งงานก็มีช่องว่างให้รับเพิ่มจากกระดานกลาง ใบที่ถูกหยิบไปแล้วจะหายจากกระดาน และต้องรอ 1 ชั่วโมงก่อนหยิบใบต่อไป ทุกอย่างสุ่มใหม่ตอน 06:00 หัวกะโหลกบอกความอันตราย ไม่ได้บอกรางวัล รางวัลเป็น QP (QuestPoint) กดรับที่ colony แล้วนำไปแลกของได้ที่แท็บแลกเปลี่ยน"))
for k, a, b, c, d in G: t("Guide_" + k, a, b); t("Guide_" + k + "_t", c, d)
# loading screen
t("Load_out", "To: %1", "ไปที่: %1"); t("Load_back", "Back from: %1", "กลับจาก: %1")
t("Load_going", "Travelling", "กำลังเดินทาง"); t("Load_prep", "Getting the place ready", "กำลังเตรียมพื้นที่")
t("Load_press", "Ready. Press anywhere.", "พร้อมแล้ว กดตรงไหนก็ได้"); t("Load_guard", "After pressing you are protected for %1 seconds.", "หลังกดจะเป็นอมตะและล่องหน %1 วินาที")
t("Load_idle", "You go back to the colony in %1", "จะถูกส่งกลับ colony ใน %1"); t("Load_idleback", "This screen closes in %1", "หน้านี้จะปิดเองใน %1")
t("Load_long", "Still loading: %1", "ยังโหลดอยู่: %1")
t("Step_1", "Travel", "เดินทาง"); t("Step_2", "Prepare", "เตรียมพื้นที่"); t("Step_3", "Ready", "พร้อม")
for i, (a, b) in enumerate([
    ("Walk crouched: zombies hear running from far away.", "ย่องไว้ก่อน เสียงวิ่งดังไปไกลกว่าที่คิด"),
    ("Close curtains before you search a house.", "ปิดม่านก่อนค้นบ้าน"),
    ("Look for a second way out before you go in.", "มองหาทางออกที่สองก่อนเข้าอาคาร"),
    ("Leave some room in your bag: the best things are found last.", "เหลือที่ว่างในกระเป๋าไว้ ของดีมักเจอทีหลัง"),
    ("A gun solves one problem and calls ten more.", "ปืนแก้ปัญหาได้หนึ่ง แต่เรียกมาอีกสิบ"),
    ("Watch the time. The way back is always longer.", "ดูเวลาไว้เสมอ ขากลับยาวกว่าขาไปทุกครั้ง"),
    ("Tired arms hit weakly. Rest before a fight.", "แขนล้าตีไม่แรง พักก่อนสู้"),
    ("Bandages first, food second.", "ผ้าพันแผลมาก่อน อาหารมาทีหลัง"),
    ("Stay close to your party: one watches, one searches.", "อยู่ใกล้ปาร์ตี้ไว้ คนหนึ่งเฝ้า คนหนึ่งค้น"),
    ("Small bites of the map: one street is enough for a trip.", "เอาทีละนิด หนึ่งรอบเก็บถนนเส้นเดียวก็พอ")], 1): t(f"Tip_{i}", a, b)
t("Hud_guard", "Protected: %1 s (attacking ends it)", "อมตะและล่องหน: %1 วิ (โจมตีแล้วหมดทันที)")
t("Hud_area", "%1   time left %2", "%1   เหลือเวลา %2"); t("Hud_outside", "You are outside the open area", "คุณอยู่นอกพื้นที่ที่เปิด")
# phase 2: radiation, mask, ways out
for i, (a, b) in enumerate([("Safe", "ปลอดภัย"), ("Light", "บางเบา"), ("Dense", "หนาแน่น"), ("Severe", "รุนแรง")]): t(f"Level_{i}", a, b)
t("Rate_0", "no change", "ไม่เปลี่ยน"); t("Rate", "%1 every %2 s", "%1 ทุก %2 วิ"); t("Rate_next", "(in %1 s)", "(อีก %1 วิ)")
for k, a, b in [("colony", "Colony", "Colony"), ("normal", "Area: normal", "พื้นที่ปกติ"), ("contaminated", "Area: contaminated", "พื้นที่ปนเปื้อน"), ("danger", "Area: high danger", "พื้นที่อันตรายสูง"), ("outside", "Outside of every area", "นอกพื้นที่ที่เปิด"),
                ("expired", "Area whose time is up", "พื้นที่ที่หมดเวลาแล้ว"), ("none", "Ordinary air", "อากาศทั่วไป"), ("safehouse", "A safehouse", "เซฟเฮาส์"), ("travel", "Travelling", "กำลังเดินทาง")]: t("Zone_" + k, a, b)
for k, a, b in [("gasmask", "Gas mask", "หน้ากากกันแก๊ส"), ("respirator", "Half mask respirator", "หน้ากากครึ่งหน้า"), ("rag", "Improvised gas mask", "หน้ากากทำเอง"), ("tank", "Suit or mask with a tank", "ชุดหรือหน้ากากแบบใช้ถัง"), ("empty", "Mask without a filter", "หน้ากากไม่มีฟิลเตอร์"), ("none", "No mask", "ไม่ได้ใส่หน้ากาก")]: t("Mask_" + k, a, b)
t("Mask_help", "The filter is used up while there is radiation, faster where it is strong. Homemade ones do not last long.", "ฟิลเตอร์หมดไปเรื่อยๆ เมื่ออยู่ในรังสี ยิ่งแรงยิ่งหมดเร็ว แบบทำเองใช้ได้ไม่นาน")
t("Mask_need", "Wear a gas mask or a respirator with a filter. Put a new filter in with the game's own recipe (take the mask off first if needed).", "ใส่หน้ากากกันแก๊สหรือหน้ากากครึ่งหน้าที่มีฟิลเตอร์ เปลี่ยนฟิลเตอร์ด้วยสูตรของเกม (ถ้าทำไม่ได้ให้ถอดหน้ากากก่อน)")
t("Body_rad", "Radiation in the body", "กัมมันตรังสีในร่างกาย"); t("Body_now", "The air here", "อากาศตรงนี้"); t("Body_place", "Place: %1", "ที่: %1"); t("Body_hot", "(hot spot)", "(จุดเข้มข้น)")
t("Body_cap", "Highest endurance: %1{pc}", "เพดาน endurance: %1{pc}"); t("Body_help", "Two points take one percent off the highest endurance. It goes down where it is safe: in a building in light air.", "2 แต้ม ลดเพดาน endurance 1{pc} ค่านี้จะลดลงเมื่ออยู่ในที่ปลอดภัย คือในอาคารที่ข้างนอกบางเบา")
t("Body_full", "Full: only half of your endurance is left. Go back and rest in a building of the colony.", "เต็มแล้ว: endurance เหลือครึ่งเดียว กลับไปพักในอาคารที่ colony"); t("Body_inside", "In a building: one level less", "อยู่ในอาคาร: ลดลง 1 ระดับ"); t("Body_outside", "Under the open sky. A building makes it one level less", "อยู่กลางแจ้ง เข้าอาคารจะลดลง 1 ระดับ"); t("Body_off", "Radiation is switched off in the sandbox.", "ปิดระบบกัมมันตรังสีไว้ใน sandbox")
t("Table", "How strong it is", "ความแรงของแต่ละที่"); t("Table_mask", "With a mask and filter", "ใส่หน้ากากมีฟิลเตอร์"); t("Table_nomask", "Without", "ไม่ใส่")
t("KindTip", "With a mask: %1. Without: %2.", "ใส่หน้ากาก: %1  ไม่ใส่: %2")
t("Hud_rad", "Radiation %1   now: %2", "กัมมันตรังสี %1   ตอนนี้: %2"); t("Hud_filter", "Filter %1{pc}", "ฟิลเตอร์ %1{pc}"); t("Hud_nomask", "No mask!", "ไม่ได้ใส่หน้ากาก!"); t("Hud_nofilter", "The mask has no filter left!", "หน้ากากไม่มีฟิลเตอร์แล้ว!")
t("Hud_exit", "Way out: %1 tiles, %2", "จุดถอนตัว: %1 ช่อง ทาง%2"); t("Hud_atexit", "Way out: stay in the ring", "ถึงจุดถอนตัวแล้ว: ยืนอยู่ในวง")
t("Hud_homing", "Returning to the colony in %1 s. Stay in the ring", "กำลังกลับ colony ใน %1 วิ ยืนอยู่ในวง"); t("Hud_justhere", "Way out. You just came through it: walk away once to use it", "จุดถอนตัว คุณเพิ่งมาถึงตรงนี้ เดินออกไปก่อนหนึ่งครั้งจึงจะใช้ได้"); t("Hud_inside", "(in a building: -1 level)", "(ในอาคาร: ลด 1 ระดับ)")
t("Hud_over", "TIME IS UP! Reach a way out: %1", "หมดเวลาแล้ว! รีบไปจุดถอนตัว: %1"); t("TimeUp", "time is up", "หมดเวลา")
for i, (a, b) in enumerate([("north", "เหนือ"), ("north-east", "ตะวันออกเฉียงเหนือ"), ("east", "ตะวันออก"), ("south-east", "ตะวันออกเฉียงใต้"), ("south", "ใต้"), ("south-west", "ตะวันตกเฉียงใต้"), ("west", "ตะวันตก"), ("north-west", "ตะวันตกเฉียงเหนือ")], 1): t(f"Dir_{i}", a, b)
for i, (a, b) in enumerate([("Nothing to find", "ไม่มีของ"), ("Little to find", "ของน้อย"), ("Loot as usual", "ของปกติ"), ("Plenty to find", "ของเยอะ")]): t(f"Loot_{i}", a, b)
t("CardCars", "Vehicles: %1", "รถ %1 คัน"); t("CardExits", "%1 ways out", "จุดถอนตัว %1"); t("CardAnywhere", "leave anywhere", "กลับได้ทุกที่")
t("ToExit", "Way out: %1 tiles away", "ต้องไปจุดถอนตัว อีก %1 ช่อง"); t("GoExitTip", "Return to the colony|Only at a way out (green on the map). It counts down there by itself; pressing is not needed.", "กลับ colony|ใช้ได้ที่จุดถอนตัว (สีเขียวบนแผนที่) แค่ยืนอยู่ก็นับถอยหลังเอง ไม่ต้องกด")
t("Moodle_title", "Radiation: %1", "กัมมันตรังสี: %1"); t("Moodle_text", "In the body: %1 of 100", "ในร่างกาย: %1 จาก 100"); t("Bar", "Radiation (THIS WORLD IS DIE)", "กัมมันตรังสี (THIS WORLD IS DIE)")
t("Msg_rad_25", "Radiation 25: you tire sooner.", "กัมมันตรังสี 25: เหนื่อยเร็วขึ้น"); t("Msg_rad_50", "Radiation 50: a quarter of your endurance is gone.", "กัมมันตรังสี 50: เพดาน endurance หายไปหนึ่งในสี่")
t("Msg_rad_75", "Radiation 75: go home soon!", "กัมมันตรังสี 75: ควรรีบกลับ!"); t("Msg_rad_100", "Radiation 100: only half your endurance is left!", "กัมมันตรังสี 100: เหลือ endurance แค่ครึ่งเดียว!")
t("Msg_filter", "Filter: %1{pc} left.", "ฟิลเตอร์เหลือ %1{pc}"); t("Msg_filterEmpty", "The filter is used up!", "ฟิลเตอร์หมดแล้ว!")
# messages
t("Msg_adminOk", "Done.", "เรียบร้อย"); t("Msg_home", "Back safely.", "กลับมาแล้ว"); t("Msg_backfail", "The way back took too long; the screen was closed.", "ขากลับโหลดนานเกินไป จึงปิดหน้าโหลดให้")
t("Msg_invited", "Invitation sent to %1.", "ส่งคำเชิญให้ %1 แล้ว"); t("Msg_invite", "%1 invites you to a party (THIS WORLD IS DIE, Party tab)", "%1 เชิญคุณเข้าปาร์ตี้ (THIS WORLD IS DIE แท็บปาร์ตี้)")
t("Msg_joined", "%1 joined your party.", "%1 เข้าปาร์ตี้แล้ว"); t("Msg_kicked", "You were taken out of the party.", "คุณถูกเอาออกจากปาร์ตี้")
t("Msg_silent", "No word from the server for too long; the loading screen was closed.", "เซิร์ฟเวอร์ไม่ตอบนานเกินไป จึงปิดหน้าโหลดให้")
t("Note_open", "Area open: %1 (%2 min)", "เปิดพื้นที่: %1 (%2 นาที)"); t("Note_warn", "%1 closes in %2 min", "%1 จะปิดในอีก %2 นาที"); t("Note_over", "%1: time is up! %2 min to reach a way out.", "%1: หมดเวลาแล้ว! เหลือ %2 นาทีให้ไปจุดถอนตัว"); t("Note_closed", "Area closed: %1", "ปิดพื้นที่แล้ว: %1")
for k, a, b in [
    ("off", "The mod is switched off in the sandbox.", "ม็อดถูกปิดไว้ใน sandbox"), ("closed", "This area is closed.", "พื้นที่นี้ปิดแล้ว"), ("late", "Closing now, too late to travel", "กำลังจะปิด เดินทางไม่ทันแล้ว"),
    ("leader", "Only the leader (%1) can start", "ให้หัวหน้า (%1) เป็นคนกดเดินทาง"), ("offline", "%1 is not online.", "%1 ไม่ได้ออนไลน์"), ("dead", "%1 is dead.", "%1 เสียชีวิตแล้ว"),
    ("away", "%1 is already travelling", "%1 กำลังเดินทางอยู่แล้ว"), ("vehicle", "%1 sits in a vehicle", "%1 อยู่ในรถ ต้องลงก่อน"), ("notcolony", "%1 is not in the colony", "%1 ไม่ได้อยู่ใน colony"),
    ("notready", "%1 is not ready", "%1 ยังไม่กดพร้อม"), ("partybig", "At most %1 in a party here", "ที่นี่รับปาร์ตี้ไม่เกิน %1 คน"), ("full", "Not enough room (%1 free)", "ที่ว่างไม่พอ (เหลือ %1)"),
    ("place", "Choose a place on the map first.", "เลือกจุดบนแผนที่ก่อน"), ("name", "Give it a name first.", "ตั้งชื่อก่อน"), ("many", "At most %1 areas at the same time.", "เปิดพร้อมกันได้ไม่เกิน %1 พื้นที่"),
    ("touch", "It touches \"%1\". Move it or make it smaller.", "ซ้อนกับ \"%1\" ให้ย้ายหรือลดขนาด"), ("touchcolony", "It touches the colony. Move it or make it smaller.", "ซ้อนกับ colony ให้ย้ายหรือลดขนาด"),
    ("manypresets", "At most %1 saved settings. Delete one first.", "เก็บได้ไม่เกิน %1 ชุด ลบของเก่าก่อน"), ("hasparty", "%1 is in a party already.", "%1 มีปาร์ตี้อยู่แล้ว"), ("invite", "This invitation is no longer valid.", "คำเชิญนี้หมดอายุแล้ว"),
    ("noexit", "Go to a way out first (%1 tiles away).", "ต้องไปที่จุดถอนตัวก่อน (อีก %1 ช่อง)"), ("notin", "You are not in an area.", "คุณไม่ได้อยู่ในพื้นที่"), ("admin", "Only for admins.", "เฉพาะแอดมิน"), ("unknown", "That did not work (see the server log).", "ทำไม่สำเร็จ (ดู log ของเซิร์ฟเวอร์)")]: t("Why_" + k, a, b)
# admin
t("Presets", "Saved settings", "ชุดที่เซฟไว้"); t("SaveNew", "Save new", "เซฟชุดใหม่"); t("SaveNewTip", "Save as new|Keeps all values, locks, ranges and the place. Every admin sees it.", "เซฟเป็นชุดใหม่|เก็บทุกค่า ตัวล็อก ช่วงสุ่ม และตำแหน่ง แอดมินทุกคนเห็นร่วมกัน")
t("SaveOver", "Overwrite", "เซฟทับ"); t("SaveOverTip", "Save changes|Writes over the chosen one.", "เซฟทับ|เขียนทับชุดที่เลือกอยู่")
t("NoPresets", "Nothing saved yet.", "ยังไม่มีชุดที่เซฟไว้"); t("PresetTip", "Click to load. Saved by %1.", "คลิกเพื่อโหลด เซฟโดย %1")
t("Copy", "Copy", "คัดลอก"); t("Delete", "Delete (press twice)", "ลบ (กดสองครั้ง)"); t("DeleteSure", "Press again to delete", "กดอีกครั้งเพื่อลบ")
t("NoneOpen", "Nothing is open.", "ยังไม่มีพื้นที่เปิดอยู่"); t("OpenLine", "%1 people, zombies %2 (%3)", "คน %1  ซอมบี้ %2 (%3)")
t("OpenLineTip", "People / most people. Zombies made so far (in brackets: loaded now, near players).", "คนตอนนี้ / รับสูงสุด  ซอมบี้ที่สร้างแล้ว (ในวงเล็บ: ตัวที่โหลดอยู่ใกล้ผู้เล่น)"); t("OpenLineMore", "Containers filled: %1 (%2 things). Vehicles: %3", "เติมตู้แล้ว: %1 ตู้ (%2 ชิ้น)  รถ: %3 คัน"); t("Less10", "-10", "-10"); t("More10", "+10", "+10"); t("CloseArea", "Close", "ปิด"); t("MinTip", "Ten minutes less or more", "ลดหรือเพิ่มเวลา 10 นาที"); t("CloseSure", "Sure?", "แน่ใจ?"); t("CloseAreaTip", "Close now (press twice)|Everybody inside is brought back, its zombies disappear.", "ปิดทันที (กดสองครั้ง)|ทุกคนข้างในถูกพากลับ ซอมบี้ของพื้นที่หายไป")
t("ModeColony", "Colony", "ตั้ง colony"); t("PickArea", "Click the map: centre of the area", "คลิกแผนที่: จุดกลางพื้นที่"); t("PickColony", "Click the map: centre of the colony", "คลิกแผนที่: จุดกลาง colony")
t("Jump_town", "Go to a town", "ไปที่เมือง"); t("Jump_townTip", "Press again for the next town", "กดซ้ำเพื่อไปเมืองถัดไป")
t("PlaceIs", "Centre: %1, %2", "จุดกลาง: %1, %2"); t("PlaceNone", "No place chosen yet", "ยังไม่ได้เลือกตำแหน่ง")
t("Open", "OPEN THE AREA", "เปิดพื้นที่"); t("OpenTip", "Open|Opens with the values you see now. Everybody online is told.", "เปิดพื้นที่|เปิดด้วยค่าที่เห็นตอนนี้ และแจ้งทุกคนที่ออนไลน์")
t("SpawnIs", "Return point: %1, %2", "จุดกลับมาเกิด: %1, %2"); t("SpawnHere", "Return point here", "ให้กลับมาที่นี่"); t("SpawnHereTip", "Return point|Players come back to where you stand now.", "จุดกลับ|ผู้เล่นจะกลับมาที่จุดที่คุณยืนอยู่ตอนนี้")
t("ColonySave", "Save colony", "บันทึก colony"); t("ColonyClear", "Remove", "ยกเลิก colony")
t("Name", "Name", "ชื่อ"); t("NewName", "New area", "พื้นที่ใหม่")
t("Roll", "Throw the dice", "สุ่มค่า"); t("RollTip", "Random|Every value without a lock is taken by chance from its range. You see the result before anything opens.", "สุ่มค่า|ทุกค่าที่ไม่ได้ล็อกจะสุ่มใหม่ตามช่วงที่ตั้งไว้ เห็นผลก่อนเปิดจริง"); t("Rolled", "New values. Nothing is open yet.", "สุ่มค่าใหม่แล้ว ยังไม่ได้เปิดพื้นที่")
t("LookValue", "Showing: values", "กำลังดู: ค่า"); t("LookRange", "Showing: ranges", "กำลังดู: ช่วงสุ่ม"); t("LookTip", "Values or ranges|Ranges: the least and the most the dice may give.", "ค่า / ช่วงสุ่ม|ช่วงสุ่มคือค่าต่ำสุดและสูงสุดที่จะสุ่มได้")
t("LockAll", "Lock all", "ล็อกทั้งหมด"); t("UnlockAll", "Unlock all", "ปลดล็อกหมด"); t("Reset", "Start over", "เริ่มใหม่"); t("ResetTip", "All values back to normal", "คืนทุกค่าเป็นค่าเริ่มต้น")
t("Locked", "Locked: the dice leave it alone", "ล็อกอยู่: การสุ่มจะไม่เปลี่ยนค่านี้"); t("Unlocked", "The dice may change it", "การสุ่มเปลี่ยนค่านี้ได้")
t("AsWidth", "same as width", "เท่าความกว้าง"); t("AnyOf", "any of them", "สุ่มจากทุกแบบ"); t("Budget", "Zombies for the whole area: up to %1.  Size: %2 tiles.", "ซอมบี้ทั้งพื้นที่: สูงสุด %1 ตัว  ขนาด: %2 ช่อง")
for k, a, b in [("size", "Shape and size", "รูปทรงและขนาด"), ("time", "Time", "เวลา"), ("people", "People", "ผู้เล่น"), ("zombies", "Zombies", "ซอมบี้"), ("type", "Kind of area", "ประเภทพื้นที่"), ("loot", "Things to find", "ปริมาณของ"), ("cars", "Vehicles", "รถยนต์")]: t("G_" + k, a, b)
F = [("mode", "Place", "สถานที่", "Bunker: rooms under the ground that are built for this raid, with a gas machine on the deepest floor. Size, vehicles and hot spots are fixed.", "บังเกอร์: ห้องใต้ดินที่สร้างขึ้นเพื่อการบุก มีเครื่องปล่อยก๊าซอยู่ชั้นลึกสุด ขนาด รถ และจุดเข้มข้นจะถูกกำหนดให้เอง"), ("floors", "Bunker floors", "จำนวนชั้นบังเกอร์", "Only for a bunker. More zombies on every deeper floor.", "ใช้กับบังเกอร์เท่านั้น ยิ่งลึกซอมบี้ยิ่งเยอะ"), ("delay", "Opens after (min)", "เปิดให้เดินทางในอีก (นาที)", "The area is shown with a countdown first. 0 = open at once.", "ประกาศพื้นที่พร้อมนับถอยหลังก่อน  0 = เปิดทันที"), ("entry", "Gate stays open (min)", "รับเดินทางนาน (นาที)", "After that nobody can travel there any more; who is inside stays. 0 = the whole time.", "หลังจากนี้จะเดินทางเข้าไม่ได้ คนที่อยู่ข้างในยังอยู่ต่อ  0 = ตลอดเวลา"),
     ("shape", "Shape", "รูปทรง", "Circle or rectangle.", "วงกลมหรือสี่เหลี่ยม"), ("w", "Width", "กว้าง", "In tiles, from edge to edge. Shift: ten steps at once.", "หน่วยเป็นช่อง จากขอบถึงขอบ กด Shift เพื่อเพิ่มทีละ 10 ขั้น"), ("h", "Height", "สูง", "In tiles. A circle uses only the width.", "หน่วยเป็นช่อง วงกลมใช้แค่ความกว้าง"),
     ("minutes", "Open for (min)", "เปิดนาน (นาที)", "Real minutes.", "นาทีจริง"), ("warn", "Warn before (min)", "เตือนก่อนปิด (นาที)", "Everybody is told this long before the end.", "แจ้งทุกคนก่อนหมดเวลา"), ("exits", "Ways out", "จุดถอนตัว", "Random places; one can only return from there. 0 = from anywhere.", "สุ่มตำแหน่ง ต้องไปที่จุดนี้ถึงจะกลับได้  0 = กลับได้จากทุกที่"),
     ("people", "Most people", "รับสูงสุด (คน)", "How many can be in the area at the same time.", "จำนวนคนที่อยู่ในพื้นที่พร้อมกันได้"), ("party", "Biggest party", "ปาร์ตี้สูงสุด (คน)", "A bigger party cannot travel here.", "ปาร์ตี้ที่ใหญ่กว่านี้เดินทางมาไม่ได้"),
     ("zdens", "Density", "ความหนาแน่น", "Zombies on 100 x 100 tiles.", "จำนวนซอมบี้ต่อ 100 x 100 ช่อง"), ("zmax", "At most in all", "รวมสูงสุด", "The whole area never gets more than this at the start.", "ตอนเปิดพื้นที่ จะไม่เกินจำนวนนี้"), ("zhealth", "Health", "เลือด", "100{pc} = as usual.", "100{pc} = ปกติ"),
     ("zsprint", "Sprinters", "ซอมบี้วิ่ง", "How many of them run.", "สัดส่วนตัวที่วิ่ง"), ("zback", "Come back", "เกิดเพิ่มระหว่างรอบ", "New ones appear, out of sight, where they were killed.", "จุดที่ถูกฆ่าไปแล้วจะมีตัวใหม่เกิดนอกสายตา"), ("zbackmin", "Come back after (min)", "เกิดเพิ่มทุก (นาที)", "Only when \"Come back\" is on.", "ใช้เมื่อเปิด \"เกิดเพิ่มระหว่างรอบ\""),
     ("kind", "Kind", "ประเภท", "Decides how strong the radiation is, with and without a mask.", "กำหนดความแรงของรังสีตอนใส่และไม่ใส่หน้ากาก"), ("hot", "Hot spots", "จุดเข้มข้น", "Small places inside that are one step stronger. Only admins see them on the map.", "จุดเล็กๆ ในพื้นที่ที่แรงกว่าหนึ่งระดับ เห็นบนแผนที่เฉพาะแอดมิน"),
     ("loot", "All things", "ของทั้งหมด", "Against the server's own loot settings. Containers are filled again every time an area opens; things that players put there stay. Safehouses are left alone.", "เทียบกับค่า loot ของเซิร์ฟเวอร์ ตู้ถูกเติมใหม่ทุกครั้งที่เปิดพื้นที่ ของที่ผู้เล่นเอาไปใส่ไว้ไม่หาย และไม่แตะ safehouse"), ("lfood", "Food", "อาหาร", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"), ("lmed", "Medicine", "ยา", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"), ("lweapon", "Weapons", "อาวุธ", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"), ("lammo", "Ammo", "กระสุน", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"),
     ("ltool", "Tools", "เครื่องมือ", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"), ("lwear", "Clothes", "เสื้อผ้า", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"), ("lother", "Other", "อื่นๆ", "Multiplies \"All things\", ten times at most.", "คูณกับ \"ของทั้งหมด\" รวมแล้วไม่เกิน 10 เท่า"),
     ("cars", "Vehicles", "จำนวนรถ", "On roads and parking places. They disappear with the area, with everything in them.", "อยู่ตามถนนและที่จอดรถ หายไปพร้อมพื้นที่รวมถึงของในรถ"), ("ccond", "Condition", "สภาพรถ", "Average condition.", "สภาพโดยเฉลี่ย"), ("cfuel", "Fuel", "น้ำมัน", "Average fuel.", "น้ำมันโดยเฉลี่ย")]
for k, a, b, c, d in F: t("F_" + k, a, b); t("F_" + k + "_t", c, d)
for k, a, b in [("mode_field", "Map area", "พื้นที่บนแผนที่"), ("mode_bunker", "Bunker raid", "บุกบังเกอร์"), ("shape_circle", "Circle", "วงกลม"), ("shape_box", "Rectangle", "สี่เหลี่ยม"), ("zback_off", "No", "ไม่"), ("zback_on", "Yes", "ใช่"), ("kind_normal", "Normal", "ปกติ"), ("kind_contaminated", "Contaminated", "ปนเปื้อน"), ("kind_danger", "High danger", "อันตรายสูง")]: t("Opt_" + k, a, b)
t("Hub_Name", "THIS WORLD IS DIE", "THIS WORLD IS DIE"); t("Hub_Desc", "Open areas, travel, party", "พื้นที่ที่เปิด เดินทาง ปาร์ตี้"); t("Hub_Want", "go out and search", "ออกไปหาของ")
t("Dbg_Explore", "Open the page for areas", "เปิดหน้าสร้างจุดสำรวจ"); t("Dbg_Open", "Open the admin page", "เปิดหน้าแอดมิน"); t("Dbg_Rad", "My radiation: %1", "ตั้งรังสีของฉัน: %1"); t("Dbg_Dump", "Write everything to the server log", "เขียนสถานะทั้งหมดลง log ของเซิร์ฟเวอร์"); t("Dbg_Icon", "Icon back to its first place", "ย้ายไอคอนกลับที่เดิม")

# ready made settings: name + story (same ids as TWID_Templates.lua)
TPL = [
("echo", "Echo Creek, the last calm", "Echo Creek ที่ยังเงียบอยู่", "The people of Echo Creek left with the lights on. The wind blows the gas past the valley most days, and the few who stayed behind walk slowly. A good place to learn how to come home.", "คนที่ Echo Creek ทิ้งบ้านไปทั้งที่ไฟยังเปิดอยู่ ลมพัดก๊าซผ่านหุบเขาไปแทบทุกวัน ส่วนพวกที่ไม่ได้ไปก็เดินช้าลงทุกที ที่นี่เหมาะจะหัดเอาตัวรอดกลับบ้าน"),
("pholas", "Farms by the lake", "ฟาร์มริมทะเลสาบ", "Old Pholas wrote in his diary that the fish died first, then the birds, and that his cellar was still full. The diary ends in the middle of a word.", "ลุง Pholas เขียนในสมุดว่าปลาตายก่อน แล้วก็นก แต่ห้องเก็บอาหารยังเต็มอยู่ บันทึกหน้าสุดท้ายจบกลางคำ"),
("camp", "Camp that never woke", "ค่ายพักแรมที่ไม่มีใครตื่น", "Forty tents, one fire place and a list of names for breakfast. Nobody crossed out a single name. Their gear still hangs on the lines.", "เต็นท์สี่สิบหลัง กองไฟหนึ่งกอง และรายชื่อคนกินข้าวเช้าที่ไม่มีใครถูกขีดออกเลย อุปกรณ์ของพวกเขายังแขวนอยู่บนราว"),
("coalfield", "Coalfield, shift 3", "Coalfield กะที่สาม", "The siren called the third shift up, and the gas came up with them. The tool sheds are locked from the inside.", "เสียงหวูดเรียกคนงานกะที่สามขึ้นมา แล้วก๊าซก็ตามขึ้นมาด้วย โรงเก็บเครื่องมือถูกล็อกจากข้างใน"),
("estate", "The McCoy estate", "คฤหาสน์ตระกูล McCoy", "The family invited the whole county to one last dinner. The table is still laid, and the guests are still there.", "ตระกูล McCoy เชิญคนทั้งเมืองมากินมื้อสุดท้าย โต๊ะยังจัดอยู่เหมือนเดิม แขกก็ยังอยู่ครบ"),
("riverside", "Riverside, no boat came", "Riverside ที่ไม่มีเรือมารับ", "They waited at the river for boats that were promised on the radio. The radio still says: tomorrow.", "ทุกคนไปรอที่ริมน้ำเพราะวิทยุบอกว่าจะมีเรือมารับ จนถึงวันนี้วิทยุยังพูดประโยคเดิม: พรุ่งนี้"),
("ekron", "Ekron, open for business", "Ekron ยังเปิดร้านอยู่", "The shop keeper left a sign: take what you need, pay when it is over. Somebody has written under it: it is over.", "เจ้าของร้านแขวนป้ายไว้ว่า หยิบไปก่อน จบเรื่องแล้วค่อยมาจ่าย มีคนเขียนต่อข้างล่างว่า มันจบแล้ว"),
("irvington", "Irvington and its doctor", "หมอแห่ง Irvington", "One doctor treated the whole town and wrote every name on the wall. The last name on the wall is the doctor's own.", "หมอคนเดียวรักษาคนทั้งเมือง แล้วเขียนชื่อคนไข้ทุกคนไว้บนกำแพง ชื่อสุดท้ายคือชื่อของหมอเอง"),
("brandenburg", "Brandenburg bridge town", "Brandenburg เมืองปลายสะพาน", "The army closed the bridge at noon. At one o'clock there was no army any more. A pocket of gas still lies where the lorries stand.", "ทหารปิดสะพานตอนเที่ยง พอบ่ายโมงก็ไม่มีทหารเหลือแล้ว ก๊าซยังขังอยู่ตรงที่รถบรรทุกจอดทิ้งไว้"),
("rosewood", "Rosewood, sirens off", "Rosewood หลังเสียงไซเรนเงียบ", "The fire station rang its bell for two days. On the third day the bell stopped, and the town came to see why.", "สถานีดับเพลิงตีระฆังอยู่สองวัน พอวันที่สามระฆังเงียบ ทั้งเมืองเลยเดินมาดูว่าเพราะอะไร"),
("marchridge", "March Ridge, families of soldiers", "March Ridge บ้านของทหาร", "The soldiers were sent away to save others. Their families got a leaflet: stay indoors. Under many beds there is still a box with a lock.", "ทหารถูกส่งไปช่วยเมืองอื่น ครอบครัวที่รออยู่ได้แค่ใบปลิวว่าให้อยู่แต่ในบ้าน ใต้เตียงหลายหลังยังมีกล่องล็อกกุญแจอยู่"),
("muldraugh", "Muldraugh, the main street", "Muldraugh ถนนสายหลัก", "Everybody who fled from the north came through this street, and most of them came no further.", "ทุกคนที่หนีมาจากทางเหนือต้องผ่านถนนเส้นนี้ และส่วนใหญ่ไปไม่ถึงปลายถนน"),
("westpoint", "West Point, market day", "West Point วันตลาดนัด", "It happened on market day. The stalls are rotten, the crowd is still shopping.", "มันเกิดขึ้นในวันตลาดนัด แผงขายของผุไปหมดแล้ว แต่ฝูงชนยังเดินตลาดอยู่"),
("logging", "McCoy logging yard", "ลานไม้ McCoy", "The saws ran until the fuel was gone. That noise brought every dead thing in the forest here, and they have not found a reason to leave.", "เลื่อยเดินเครื่องอยู่จนน้ำมันหมด เสียงของมันเรียกทุกอย่างที่ตายแล้วในป่ามารวมกัน และพวกมันยังไม่มีเหตุผลจะไปไหน"),
("dixie", "Dixie trailer park", "Dixie บ้านรถเทรลเลอร์", "People here never trusted the news, so they stored food for years. They were right about everything but the air.", "คนที่นี่ไม่เคยเชื่อข่าว เลยตุนอาหารไว้เป็นปี พวกเขาเดาถูกทุกเรื่อง ยกเว้นเรื่องอากาศ"),
("station", "The last fuel station", "ปั๊มน้ำมันแห่งสุดท้าย", "There is still fuel below, and a tank beside it that leaks something else. Do not light anything.", "ใต้ดินยังมีน้ำมันเหลือ ข้างๆ มีอีกถังที่รั่วอย่างอื่นออกมา อย่าจุดไฟเด็ดขาด"),
("gunstore", "Gun shop, one per customer", "ร้านปืน จำกัดคนละกระบอก", "The queue went round the corner. The queue is still there. The shutters held, so most of it must still be inside.", "วันนั้นคนต่อคิวยาวไปถึงหัวมุมถนน คิวนั้นยังอยู่ ประตูเหล็กไม่พัง ของข้างในจึงน่าจะยังเหลือ"),
("police", "Police district 5", "สถานีตำรวจเขต 5", "The last call in the log book: \"They are not breathing, and they are coming in.\"", "สายสุดท้ายในสมุดบันทึก: \"พวกเขาไม่หายใจแล้ว แต่กำลังเดินเข้ามา\""),
("crossroads", "Crossroads mall", "ห้าง Crossroads", "The loudspeaker still welcomes its guests every hour. Each time, all of them turn their heads.", "ลำโพงยังกล่าวต้อนรับลูกค้าทุกชั่วโมง และทุกครั้งที่มันดัง ทุกหัวจะหันไปพร้อมกัน"),
("peregrin", "Saint Peregrin", "Saint Peregrin", "They carried the sick to the church, because the hospital was full. The candles are long gone; somebody still kneels.", "คนป่วยถูกหามมาที่โบสถ์เพราะโรงพยาบาลเต็ม เทียนดับไปนานแล้ว แต่ยังมีใครบางคนคุกเข่าอยู่"),
("race", "Race track, final lap", "สนามแข่ง รอบสุดท้าย", "Cars with full tanks, a yellow fog over the track, and runners who do not know that the race is over.", "รถน้ำมันเต็มถัง หมอกเหลืองคลุมสนาม กับนักวิ่งที่ไม่รู้ว่าการแข่งจบไปแล้ว"),
("university", "University, block C", "มหาวิทยาลัย ตึก C", "Block C wrote to the ministry about the gas four months before it came. The answer lies unopened on the desk.", "ตึก C ส่งจดหมายเตือนเรื่องก๊าซถึงกระทรวงตั้งแต่สี่เดือนก่อนเกิดเหตุ จดหมายตอบกลับยังวางอยู่บนโต๊ะ ไม่มีใครได้เปิดอ่าน"),
("baseball", "The stadium shelter", "ศูนย์พักพิงในสนามเบสบอล", "Eleven thousand beds were set up on the grass. The gates were closed so that nobody could get in. Nobody got out either.", "เตียงหนึ่งหมื่นหนึ่งพันเตียงถูกตั้งบนสนามหญ้า แล้วปิดประตูไม่ให้ใครเข้า สุดท้ายก็ไม่มีใครได้ออกเช่นกัน"),
("expo", "Expo hall: a better tomorrow", "งานแสดงสินค้า: พรุ่งนี้ที่ดีกว่า", "The banner promises a better tomorrow. Under it stand the visitors, waiting for it.", "ป้ายใหญ่เขียนว่า พรุ่งนี้ที่ดีกว่า ผู้ชมงานยังยืนรอมันอยู่ข้างใต้"),
("ohiomall", "Mall across the river", "ห้างฝั่งโน้นของแม่น้ำ", "From our side of the river you could see its lights for weeks. Then one floor after another went dark, from the bottom up.", "เรามองเห็นไฟของห้างนี้จากอีกฝั่งอยู่หลายสัปดาห์ แล้วมันก็ดับไปทีละชั้น จากล่างขึ้นบน"),
("prison", "Rosewood prison", "เรือนจำ Rosewood", "The guards opened every cell before they ran. It was meant kindly. The armoury is behind the third gate.", "ผู้คุมเปิดห้องขังทุกห้องก่อนหนี พวกเขาหวังดี คลังอาวุธอยู่หลังประตูที่สาม"),
("hospital", "Central hospital, ward zero", "โรงพยาบาลกลาง วอร์ดศูนย์", "The first patient lay here. So did the second, and the four hundred after them. The medicine is on the top shelves, out of their reach.", "คนไข้คนแรกนอนอยู่ที่นี่ คนที่สองก็ด้วย และอีกสี่ร้อยคนหลังจากนั้น ยาอยู่บนชั้นสูงสุด ตรงที่พวกเขาเอื้อมไม่ถึง"),
("bigmall", "Louisville mall", "ห้างใหญ่ Louisville", "Six hundred people decided to live here. They had food for ten years and air for nine days.", "คนหกร้อยคนตัดสินใจอยู่ที่นี่ พวกเขามีอาหารพอสำหรับสิบปี และมีอากาศพอสำหรับเก้าวัน"),
("airport", "Airport, gate 14", "สนามบิน ประตู 14", "Flight 14 has been boarding since July. The fog on the runway is so thick that the planes look like whales.", "เที่ยวบินที่ 14 เรียกผู้โดยสารขึ้นเครื่องมาตั้งแต่เดือนกรกฎาคม หมอกบนรันเวย์หนาจนเครื่องบินดูเหมือนฝูงวาฬ"),
("ruins", "The bombed quarter", "ย่านที่ถูกทิ้งระเบิด", "They bombed the quarter to burn the gas away. The gas does not burn. People do.", "กองทัพทิ้งระเบิดหวังจะเผาก๊าซให้หมด ก๊าซไม่ติดไฟ แต่คนติด"),
("tower", "The tower", "หอคอย", "The rich went up, floor by floor, away from the gas. There is only one way down.", "คนรวยหนีก๊าซขึ้นไปทีละชั้น ทางลงมีอยู่ทางเดียว"),
("checkpoint", "Checkpoint Louisville", "ด่านตรวจ Louisville", "Orders: nobody passes. The order was never taken back, and the soldiers still stand their watch.", "คำสั่งคือห้ามใครผ่าน ไม่เคยมีใครยกเลิกคำสั่งนั้น ทหารจึงยังยืนยามอยู่"),
("b_shelter", "Bunker: shelter 12", "บังเกอร์: หลุมหลบภัย 12", "Built for forty people and stocked for a year. The door was closed in time. One of them had been bitten on the way.", "สร้างไว้สำหรับสี่สิบคน เสบียงหนึ่งปี ประตูปิดทันเวลา แต่มีคนหนึ่งถูกกัดมาระหว่างทาง"),
("b_clinic", "Bunker: the quiet clinic", "บังเกอร์: คลินิกไร้เสียง", "A hidden clinic for people with money. The patients paid to be forgotten here, and they were.", "คลินิกลับใต้ดินสำหรับคนมีเงิน คนไข้จ่ายเพื่อให้โลกลืมว่าพวกเขาอยู่ที่นี่ แล้วโลกก็ลืมจริงๆ"),
("b_works", "Bunker: pump station", "บังเกอร์: สถานีสูบ", "The pumps should have kept the gas out of the mine. Somebody turned them round.", "เครื่องสูบมีไว้ไล่ก๊าซออกจากเหมือง แต่มีใครบางคนกลับทิศทางของมัน"),
("b_metro", "Bunker: under Louisville", "บังเกอร์: ใต้เมือง Louisville", "They say that a line runs under the city which is on no map. The last train arrived full.", "ว่ากันว่ามีรถไฟสายหนึ่งใต้เมืองที่ไม่มีอยู่ในแผนที่ ขบวนสุดท้ายมาถึงพร้อมผู้โดยสารเต็มคัน"),
("b_army", "Bunker: depot K", "บังเกอร์: คลัง K", "Depot K does not exist. That is what the papers say which we found next to its door.", "คลัง K ไม่มีอยู่จริง เอกสารที่เราเจอหน้าประตูคลังเขียนไว้แบบนั้น"),
("b_zero", "Bunker: where it began", "บังเกอร์: จุดเริ่มต้น", "Five floors down stands the machine that made the first cloud. It is still running. Whoever built it is still there too.", "ลึกลงไปห้าชั้น มีเครื่องที่ปล่อยก๊าซกลุ่มแรกออกมา มันยังทำงานอยู่ และคนที่สร้างมันก็ยังอยู่ที่นั่น"),
]
for k, a, b, c, d in TPL: t("Tpl_" + k, a, b); t("Tpl_" + k + "_t", c, d)
# 0.6.0: cancel, the gate, stories, bunker, burns, teleport
t("Cancel", "Cancel the trip", "ยกเลิกการเดินทาง"); t("Back_cancel", "Trip cancelled", "ยกเลิกการเดินทางแล้ว")
t("Desc", "Story", "คำบอกเล่า"); t("DescTip", "Story|What people tell about this place. Players read it on the map page and on the loading screen.", "คำบอกเล่า|เรื่องเล่าเกี่ยวกับที่นี่ ผู้เล่นจะเห็นในหน้าแผนที่และหน้าโหลด")
t("PresetsMine", "My own", "ที่เซฟไว้"); t("PresetsReady", "Ready: %1", "แม่แบบ: %1"); t("TplTip", "Click to load. Nothing opens yet.", "คลิกเพื่อโหลดค่า ยังไม่เปิดพื้นที่")
t("Gate_soon", "Opens in %1", "เปิดให้เดินทางในอีก %1"); t("Gate_open", "Travelling is open", "เปิดให้เดินทางอยู่"); t("Gate_openleft", "Gate closes in %1", "ปิดรับเดินทางในอีก %1"); t("Gate_shut", "Travelling is closed", "ปิดรับเดินทางแล้ว")
t("GateOpen", "Open", "รับ"); t("GateShut", "Shut", "ไม่รับ"); t("GateAuto", "Auto", "ตามเวลา"); t("GateTip", "Travelling|Open or shut the way in by hand; Auto follows the clock. People inside are not touched.", "การเดินทาง|รับหรือไม่รับคนเข้าพื้นที่ด้วยมือ หรือให้เป็นไปตามเวลา คนที่อยู่ข้างในไม่กระทบ")
t("Why_soon", "Travelling is not open yet", "ยังไม่ถึงเวลาเปิดให้เดินทาง"); t("Why_shut", "Travelling is closed", "ปิดรับเดินทางแล้ว"); t("Why_nobunker", "No bunker could be built here", "สร้างบังเกอร์ตรงนี้ไม่ได้"); t("Why_hatch", "Go closer", "ต้องเข้าไปใกล้กว่านี้"); t("Why_bkexit", "The way out is on another floor", "ทางออกอยู่อีกชั้นหนึ่ง")
t("Note_soon", "New area: %1. Travelling opens in %2 min.", "พื้นที่ใหม่: %1 เปิดให้เดินทางในอีก %2 นาที"); t("Note_gateshut", "Travelling to %1 is closed now.", "ปิดรับเดินทางไป %1 แล้ว")
t("Note_nobunker", "%1: a bunker cannot be built here. Choose another place.", "%1: สร้างบังเกอร์ตรงนี้ไม่ได้ ต้องเลือกจุดอื่น"); t("Note_core", "%1: the gas machine is off!", "%1: ปิดเครื่องปล่อยก๊าซสำเร็จแล้ว!")
t("NoDice", "not by dice", "ไม่สุ่มค่านี้")
t("Bk_card", "Bunker, %1 floors deep", "บังเกอร์ ลึก %1 ชั้น"); t("Bk_label", "Bunker", "บังเกอร์")
t("Bk_down", "Down the hatch to floor B%1", "ลงช่องไปชั้น B%1"); t("Bk_up", "Up the hatch to floor B%1", "ขึ้นช่องไปชั้น B%1"); t("Bk_core", "Switch the gas machine off", "ปิดเครื่องปล่อยก๊าซ")
t("Bk_hud", "Floor B%1 of %2", "ชั้น B%1 จาก %2"); t("Bk_huddown", "hatch down: %1 tiles, %2", "ช่องลง: %1 ช่อง ทาง%2"); t("Bk_hudcore", "gas machine: %1 tiles, %2", "เครื่องปล่อยก๊าซ: %1 ช่อง ทาง%2"); t("Bk_hudup", "hatch up: %1 tiles, %2", "ช่องขึ้น: %1 ช่อง ทาง%2")
t("Bk_here", "Right-click here", "คลิกขวาตรงนี้"); t("Bk_hold", "Machine is stopping: %1. Stay close!", "เครื่องกำลังหยุด: %1 อย่าออกห่าง!"); t("Bk_holdaway", "Machine is waiting (%1 left): somebody has to stay close", "เครื่องค้างอยู่ (เหลือ %1) ต้องมีคนอยู่ใกล้เครื่อง"); t("Bk_done", "Machine off: open the strong box, a way out is open next to it", "ปิดเครื่องแล้ว: เปิดกล่องเสบียงข้างเครื่อง มีทางออกอยู่ตรงนั้น")
t("Msg_core", "%1 is switching the machine off. It is loud. Stay close to it!", "%1 กำลังปิดเครื่อง เสียงดังมาก อยู่ใกล้เครื่องไว้!")
t("Msg_burnsoon", "Radiation over %1: without a protective suit your skin can burn.", "กัมมันตรังสีเกิน %1: ถ้าไม่ใส่ชุดป้องกัน ผิวอาจไหม้ได้"); t("Msg_burn", "The air burns your skin!", "อากาศที่นี่กัดผิวจนไหม้!"); t("Msg_burnbad", "Your burns get worse and worse. Get out of here!", "แผลไหม้หนักขึ้นเรื่อยๆ รีบออกไปจากที่นี่!")
t("Hud_skin", "No protective suit: your skin can burn", "ไม่มีชุดป้องกัน: ผิวอาจไหม้ได้"); t("Hud_nosuit", "No protective suit: +%1 every 30 s", "ไม่มีชุดป้องกัน: +%1 ทุก 30 วิ"); t("Body_skin", "No protective suit: +%1. Burns: %2", "ไม่มีชุดป้องกัน: +%1  แผลไหม้ %2 แผล"); t("Body_burns", "Burns: %1", "แผลไหม้ %1 แผล")
t("ModeTp", "Teleport", "เทเลพอร์ต"); t("PickTp", "Click the map: go there at once", "คลิกแผนที่: ไปที่นั่นทันที"); t("Tp_go", "Go", "ไป"); t("Tp_exit", "%1: way out %2", "%1: จุดถอนตัว %2"); t("Tp_floor", "%1: floor B%2", "%1: ชั้น B%2"); t("Tp_help", "For admins. No loading screen, no protection.", "สำหรับแอดมิน ไม่มีหน้าโหลดและไม่มีช่วงอมตะ")
t("Tp_point", "%1, %2", "%1, %2"); t("Dbg_Tp", "Teleport: %1", "เทเลพอร์ต: %1"); t("Dbg_TpMore", "Teleport to ...", "เทเลพอร์ตไปที่อื่น ...")
# the book of missions
BOOK = [
("h1", 'Make some room', 'เคลียร์ทางหน่อย', 'The scouts cannot get through any more. Every dead one that lies down is one less in their way.', 'หน่วยสำรวจเดินผ่านไม่ได้แล้ว ล้มได้ตัวหนึ่ง ทางก็โล่งขึ้นตัวหนึ่ง'),
("h2", 'Keep the quiet places quiet', 'รักษาที่เงียบให้เงียบต่อไป', 'The villages were safe last month. We would like to say that next month too.', 'เดือนก่อนหมู่บ้านแถวนี้ยังปลอดภัย เราอยากพูดประโยคนี้ได้อีกในเดือนหน้า'),
("h3", 'Shadows in the fog', 'เงาในหมอก', 'They stand in the yellow fog and do not cough. That is how you tell them from us.', 'พวกมันยืนอยู่ในหมอกเหลืองโดยไม่ไอสักครั้ง นั่นคือวิธีแยกพวกมันออกจากเรา'),
("h4", 'The red line', 'เส้นสีแดง', 'Where the map is red nobody has cleaned up since July. Somebody has to begin.', 'ตรงที่แผนที่เป็นสีแดง ไม่มีใครเข้าไปเก็บกวาดตั้งแต่เดือนกรกฎาคม ต้องมีคนเริ่ม'),
("h5", 'Pest control', 'กำจัดสัตว์รบกวน', 'Something knocks on the pipes under us. It knocks in no rhythm at all.', 'มีบางอย่างเคาะท่ออยู่ใต้เท้าเรา และมันเคาะไม่เป็นจังหวะเลย'),
("h6", 'Night shift', 'กะกลางคืน', 'At night they come closer to the fence. Go out and meet them before they arrive.', 'ตกกลางคืนพวกมันจะขยับเข้ามาใกล้รั้ว ออกไปรับพวกมันก่อนที่มันจะมาถึง'),
("h7", 'One against many', 'หนึ่งต่อหลายสิบ', 'The old hunter says that company makes you careless. The old hunter is still alive.', 'นายพรานเฒ่าบอกว่ายิ่งมีเพื่อนยิ่งประมาท และนายพรานเฒ่าก็ยังมีชีวิตอยู่'),
("m1", 'Warm hands', 'วอร์มมือ', 'One trip, fifteen of them. It is the training that nobody tells you about.', 'รอบเดียว สิบห้าตัว นี่คือบทฝึกที่ไม่มีใครบอกล่วงหน้า'),
("m2", 'Forty names', 'สี่สิบชื่อ', 'There is a list of forty names from the ward. Their families want them to rest.', 'มีรายชื่อสี่สิบคนจากวอร์ดนั้น ครอบครัวอยากให้พวกเขาได้พักเสียที'),
("m3", 'Without the sun', 'เมื่อไม่มีตะวัน', 'Twenty in one night. Do not use the torch more than you must.', 'ยี่สิบตัวในคืนเดียว อย่าเปิดไฟฉายนานเกินจำเป็น'),
("m4", 'The bet', 'คำท้า', 'Somebody in the kitchen bet a week of food that nobody can do it alone.', 'มีคนในโรงครัวเดิมพันอาหารหนึ่งสัปดาห์ ว่าไม่มีใครทำได้ด้วยตัวคนเดียว'),
("m5", 'Room by room', 'ทีละห้อง', 'The plan is easy: open a door, count, close it again. Do that thirty times.', 'แผนง่ายมาก เปิดประตู นับ แล้วปิด ทำแบบนั้นสามสิบครั้ง'),
("s1", 'Three pins on the map', 'หมุดสามตัวบนแผนที่', 'Our map is a school map. Go and look what is really there.', 'แผนที่ของเราคือแผนที่จากโรงเรียน ช่วยไปดูทีว่าของจริงเป็นยังไง'),
("s2", 'Measuring the cloud', 'วัดขนาดเมฆ', 'The doctor wants to know where the fog ends. Bring five answers.', 'หมออยากรู้ว่าหมอกสิ้นสุดตรงไหน ขอคำตอบห้าจุด'),
("s3", 'Where maps are white', 'ตรงที่แผนที่ว่างเปล่า', 'Two teams went there to draw it. We have one pencil back.', 'เราส่งไปวาดแผนที่แล้วสองทีม ได้กลับมาแค่ดินสอหนึ่งแท่ง'),
("s4", 'Lights in the windows', 'แสงไฟในหน้าต่าง', 'Somebody sees lights out there after dark. Go and see if they are people.', 'มีคนเห็นแสงไฟข้างนอกหลังฟ้ามืด ไปดูให้ทีว่าใช่คนหรือเปล่า'),
("s5", 'Light feet', 'ฝีเท้าเบา', 'A group is seen. One person is only a shadow.', 'ไปเป็นกลุ่มยังไงก็มีคนเห็น แต่ไปคนเดียวจะเป็นได้แค่เงา'),
("t1", 'Get used to it', 'ทำตัวให้ชิน', 'Fifteen minutes outside, then home. Everybody here had to do it once.', 'อยู่ข้างนอกสิบห้านาทีแล้วกลับบ้าน ทุกคนที่นี่เคยผ่านมาแล้วคนละครั้ง'),
("t2", 'A long breath', 'ลมหายใจยาวๆ', 'We must know how long a filter lasts in real air. You will count the minutes.', 'เราต้องรู้ว่าฟิลเตอร์หนึ่งชิ้นอยู่ได้นานแค่ไหนในอากาศจริง คุณมีหน้าที่นับนาที'),
("t3", 'Twenty minutes in red', 'ยี่สิบนาทีในเขตแดง', 'The radio needs twenty minutes to find a signal there. Somebody has to hold it.', 'วิทยุต้องใช้เวลายี่สิบนาทีกว่าจะจับสัญญาณในนั้นได้ ต้องมีคนถือมันไว้'),
("t4", 'Afraid of the dark', 'กลัวความมืด', 'Ten minutes in the dark are longer than an hour at noon. Tell us we are wrong.', 'สิบนาทีในความมืดนานกว่าหนึ่งชั่วโมงตอนเที่ยง กลับมาบอกทีว่าเราคิดผิด'),
("t5", 'Listening below', 'ฟังเสียงข้างล่าง', 'Sit down there and listen. We want to know what the machine sounds like when it thinks it is alone.', 'ลงไปนั่งฟังเฉยๆ เราอยากรู้ว่าเครื่องนั้นส่งเสียงแบบไหนตอนที่มันคิดว่าอยู่ตัวเดียว'),
("t6", 'Nobody to talk to', 'ไม่มีใครให้คุยด้วย', 'Half an hour with your own thoughts. Some come back with better ones.', 'ครึ่งชั่วโมงกับความคิดของตัวเอง บางคนกลับมาพร้อมความคิดที่ดีขึ้น'),
("q1", 'Like a cat', 'เหมือนแมว', 'Go in, take a look, come home. Wake nobody.', 'เข้าไป ดูรอบๆ แล้วกลับบ้าน อย่าปลุกใคร'),
("q2", 'Tiptoe in the fog', 'ย่องในหมอก', 'The fog hides you. It hides them as well. Nobody has to find anybody.', 'หมอกช่วยซ่อนคุณไว้ และซ่อนพวกมันด้วย ไม่จำเป็นต้องมีใครเจอใคร'),
("q3", 'The ward sleeps', 'วอร์ดกำลังหลับ', 'One shot in there and four hundred beds stand up.', 'ยิงแค่นัดเดียวในนั้น เตียงสี่ร้อยเตียงจะลุกขึ้นพร้อมกัน'),
("q4", 'Moon walker', 'คนเดินใต้แสงจันทร์', 'The best thief of the county worked only at night. We have kept the shoes.', 'หัวขโมยที่เก่งที่สุดในเขตนี้ทำงานเฉพาะกลางคืน เรายังเก็บรองเท้าคู่นั้นไว้'),
("q5", 'Ghost of the bunker', 'ผีประจำบังเกอร์', 'Every sound down there comes back three times. Do not make the first one.', 'เสียงข้างล่างนั่นสะท้อนกลับมาสามรอบ อย่าเป็นคนเริ่มเสียงแรก'),
("r1", 'The postman', 'บุรุษไปรษณีย์', 'Go out and come home, three times. A colony lives from people who come home.', 'ออกไปแล้วกลับมาสามรอบ colony อยู่ได้เพราะคนที่กลับมา'),
("r2", 'The yellow road', 'ถนนสีเหลือง', 'Three times through the bad air. After that you may call it a road.', 'เดินฝ่าอากาศพิษสามรอบ หลังจากนั้นค่อยเรียกมันว่าถนนได้'),
("r3", 'Three times lucky', 'โชคดีสามครั้ง', 'Once is luck. Twice is luck too. We would like to see the third time.', 'ครั้งแรกคือโชค ครั้งที่สองก็ยังเป็นโชค เราอยากเห็นครั้งที่สาม'),
("r4", 'Down and up again', 'ลงไปแล้วขึ้นมา', 'Anyone can go down. We count the ones who come up.', 'ใครๆ ก็ลงไปได้ เรานับเฉพาะคนที่ขึ้นมา'),
("r5", 'The lone wolf', 'หมาป่าเดียวดาย', 'Three trips without a party. The wolf eats last, but he eats all of it.', 'สามรอบโดยไม่มีปาร์ตี้ หมาป่ากินทีหลังสุด แต่ได้กินทั้งหมด'),
("c1", 'Clean lungs', 'ปอดสะอาด', 'Come home from ten minutes outside with next to nothing in your body. Show that it can be done.', 'อยู่ข้างนอกสิบนาทีแล้วกลับมาโดยแทบไม่มีรังสีในตัว พิสูจน์ให้เห็นว่าทำได้'),
("c2", 'House to house', 'จากบ้านสู่บ้าน', 'Walls help against the bad air. The one who uses roofs well comes home healthy.', 'กำแพงช่วยกันอากาศพิษได้ คนที่ใช้หลังคาเป็นจะกลับบ้านแบบแข็งแรง'),
("c3", 'Dance on the edge', 'เต้นรำบนขอบเหว', 'The doctor calls fifty the edge. Dance as close as you like.', 'หมอบอกว่าห้าสิบคือขอบเหว จะเต้นใกล้แค่ไหนก็เชิญ'),
("k1", 'Turn it off', 'ปิดมันซะ', 'There is a machine under the earth that makes the sky yellow. It has a switch.', 'มีเครื่องอยู่ใต้ดินที่ทำให้ฟ้าเป็นสีเหลือง และมันมีสวิตช์'),
("k2", 'The heart of the cloud', 'หัวใจของเมฆพิษ', 'The biggest of them stands where the air is worst. That is no accident.', 'เครื่องใหญ่ที่สุดตั้งอยู่ตรงที่อากาศแย่ที่สุด นั่นไม่ใช่เรื่องบังเอิญ'),
("k3", 'One hand on the switch', 'มือเดียวบนสวิตช์', 'Sixty seconds, all that noise, and nobody behind you.', 'หกสิบวินาที เสียงดังขนาดนั้น และไม่มีใครอยู่ข้างหลังคุณ'),
("k4", 'Three clouds less', 'เมฆหายไปสามก้อน', 'Three machines off and maybe the children will see a blue sky.', 'ปิดได้สามเครื่อง บางทีเด็กๆ อาจได้เห็นฟ้าสีฟ้า'),
("d1", 'The second hatch', 'ช่องที่สอง', 'Behind the first hatch there is a second one. That is all we know.', 'ใต้ช่องแรกมีช่องที่สอง เรารู้แค่นั้น'),
("d2", 'Below the pipes', 'ใต้แนวท่อ', 'On floor three the paint is fresh. Who paints a bunker?', 'ชั้นที่สามสียังใหม่อยู่ ใครกันมาทาสีบังเกอร์'),
("d3", 'No signal', 'ไม่มีสัญญาณ', 'The last thing we heard on the radio from floor four was breathing.', 'เสียงสุดท้ายที่ได้ยินจากวิทยุที่ชั้นสี่คือเสียงหายใจ'),
("b1", 'Soup kitchen', 'โรงครัวซุปร้อน', 'The pot is big and the water is hot. Something is missing in it.', 'หม้อใบใหญ่ น้ำก็เดือดแล้ว ขาดแค่ของที่จะใส่ลงไป'),
("b2", 'Clean hands', 'มือสะอาด', 'More of us fall ill from dirt than from gas. Nobody writes songs about soap.', 'พวกเราป่วยเพราะความสกปรกมากกว่าเพราะก๊าซ แต่ไม่มีใครแต่งเพลงให้สบู่'),
("b3", 'Keep the lights on', 'อย่าให้ไฟดับ', 'The children sleep only with a lamp. There are eleven children.', 'เด็กๆ จะหลับก็ต่อเมื่อมีไฟ และเรามีเด็กอยู่สิบเอ็ดคน'),
("b4", 'Something to burn', 'ประกายไฟ', 'Wood we have. What we do not have is the first spark.', 'ฟืนน่ะมี สิ่งที่ไม่มีคือประกายไฟแรก'),
("b5", 'The tailor waits', 'ช่างเย็บรออยู่', 'A torn suit is a coffin with sleeves. The tailor can help if there is thread.', 'ชุดที่ขาดก็คือโลงศพมีแขน ช่างเย็บช่วยได้ถ้ามีด้าย'),
("b6", 'The chronicle', 'บันทึกของพวกเรา', 'Somebody has to write down that we were here.', 'ต้องมีใครสักคนจดไว้ว่าพวกเราเคยอยู่ที่นี่'),
("b7", 'The well', 'บ่อน้ำ', 'The bucket went down yesterday. The rope did not come up.', 'เมื่อวานถังตกลงไปในบ่อ ส่วนเชือกก็ไม่กลับขึ้นมา'),
("b8", 'The new nurse', 'พยาบาลคนใหม่', 'She is fifteen and wants to learn. The only book we had burned.', 'เธออายุสิบห้าและอยากเรียน แต่หนังสือเล่มเดียวที่เรามีไหม้ไปแล้ว'),
("b9", 'Before it spreads', 'ก่อนมันจะลาม', 'Three people in room four have a fever. We say it is the flu. We say it loudly.', 'คนในห้องสี่มีไข้สามคน เราบอกกันว่าแค่หวัด บอกกันเสียงดังด้วย'),
("b10", 'The fence hums', 'รั้วที่ส่งเสียงหึ่ง', 'A fence that hums is a fence that nobody touches. Ours is silent.', 'รั้วที่ส่งเสียงหึ่งไม่มีใครกล้าแตะ แต่รั้วของเราเงียบสนิท'),
("b11", 'It holds everything', 'ยึดได้ทุกอย่าง', 'Half of the colony is held together by hope, the other half by this.', 'colony ครึ่งหนึ่งอยู่ได้ด้วยความหวัง อีกครึ่งอยู่ได้ด้วยสิ่งนี้'),
("b12", 'Boards on the windows', 'ไม้ตอกหน้าต่าง', 'Boards we took from the church. For nails we could not pray.', 'แผ่นไม้เราถอดมาจากโบสถ์ แต่ตะปูสวดขอไม่ได้'),
("b13", 'The gate', 'ประตูใหญ่', 'The gate has a hole the size of a hand. A hand has already come through it.', 'ประตูมีรูขนาดเท่าฝ่ามือ และมีมือยื่นเข้ามาแล้วครั้งหนึ่ง'),
("b14", 'The green barrel', 'ถังสีเขียว', 'The rain barrel turned green. We are thirsty enough to think about it.', 'ถังรองน้ำฝนกลายเป็นสีเขียว และเราหิวน้ำพอที่จะเริ่มลังเล'),
("b15", 'Steady hands', 'มือที่นิ่ง', 'The doctor has steady hands and one bent needle.', 'หมอมือนิ่งมาก แต่มีเข็มงอๆ อยู่เล่มเดียว'),
("b16", 'Fell off the roof', 'ตกหลังคา', 'Two of us went up to fix the roof. Now we fix the two of them.', 'สองคนขึ้นไปซ่อมหลังคา ตอนนี้เราต้องมาซ่อมสองคนนั้นแทน'),
("b17", 'The voice of the colony', 'เสียงของ colony', 'The transmitter can be saved. Somebody out there must know that we are here.', 'เครื่องส่งยังซ่อมได้ ข้างนอกนั่นต้องมีใครสักคนรู้ว่าเรายังอยู่'),
("b18", 'Second channel', 'ช่องสัญญาณที่สอง', 'A radio alone is only a box. With two of them it is company.', 'วิทยุเครื่องเดียวก็แค่กล่อง แต่ถ้ามีสองเครื่อง มันคือเพื่อน'),
("b19", 'Room four', 'ห้องสี่', 'It was not the flu.', 'มันไม่ใช่แค่หวัด'),
("b20", 'The old bus', 'รถบัสคันเก่า', 'One day we may have to leave, all of us, in one bus. It should start.', 'สักวันเราอาจต้องย้ายหนีกันทั้งหมดในรถบัสคันเดียว มันควรจะสตาร์ตติด'),
("b21", 'Winter is long', 'ฤดูหนาวยาวนาน', 'Last winter we burned the chairs. We would like to sit this time.', 'หนาวก่อนเราเผาเก้าอี้ไปหมด ปีนี้เราอยากมีที่นั่ง'),
("b22", 'Sealed for good', 'ปิดตายถาวร', 'There is a door in our own cellar which we want to weld. Do not ask.', 'มีประตูบานหนึ่งในห้องใต้ดินของเราเองที่เราอยากเชื่อมปิดตาย อย่าถามเลย'),
("b23", 'Air for the little ones', 'อากาศสำหรับเด็กๆ', 'The masks for children are here. They are only masks without this.', 'หน้ากากเด็กมีแล้ว แต่ถ้าขาดสิ่งนี้มันก็เป็นแค่หน้ากาก'),
("b24", 'The next team', 'ทีมถัดไป', 'The next team leaves at dawn. The last one left without a kit.', 'ทีมถัดไปออกเดินทางตอนฟ้าสาง ทีมก่อนหน้านี้ออกไปโดยไม่มีกระเป๋ายา'),
("h8", 'Night shift in hell', 'กะดึกในนรก', 'The red quarter is loudest after dark. Somebody has to turn the volume down.', 'ย่านสีแดงเสียงดังที่สุดหลังมืด ต้องมีใครสักคนเข้าไปลดเสียงลง'),
("h9", 'Nobody will come', 'ไม่มีใครตามไปช่วย', 'No party, no light, no radio. Come back and we will put your name on the wall. The good wall.', 'ไม่มีทีม ไม่มีแสง ไม่มีวิทยุ ถ้ากลับมาได้ เราจะสลักชื่อไว้บนกำแพง กำแพงฝั่งคนเป็น'),
("m6", 'One against all', 'หนึ่งต่อทั้งเมือง', 'The last one who tried this left a very short diary.', 'คนล่าสุดที่ลองงานนี้ทิ้งสมุดบันทึกที่สั้นมากไว้ให้เรา'),
("m7", 'The bottom of the night', 'ก้นบึ้งของราตรี', 'It is always dark in a bunker. At night it is darker, and they know it.', 'ในบังเกอร์มืดเสมอ แต่กลางคืนมืดกว่านั้น และพวกมันก็รู้ดี'),
("s6", 'Stars over the red zone', 'ดาวเหนือเขตแดง', 'By day the gas hides the marks. At night the marks hide everything else.', 'กลางวันก๊าซบังจุดหมาย กลางคืนมีแต่จุดหมายที่มองเห็น'),
("t7", 'Forty minutes of silence', 'สี่สิบนาทีที่เงียบงัน', 'The instruments need forty minutes. Nobody else wants to carry them in.', 'เครื่องวัดต้องใช้เวลาสี่สิบนาที และไม่มีใครอื่นยอมแบกมันเข้าไป'),
("q6", 'Barefoot in the dark', 'เท้าเปล่าในความมืด', 'Take off everything that rattles. Then take off your fear.', 'ถอดทุกอย่างที่ส่งเสียงออก แล้วถอดความกลัวออกด้วย'),
("r6", 'Five times through the gate', 'ผ่านประตูห้าครั้ง', 'Once is luck. Five times is a trade.', 'ครั้งเดียวคือโชค ห้าครั้งคืออาชีพ'),
("c4", 'White as snow', 'ขาวราวหิมะ', 'Go where the air kills, at the hour it kills best, and come home clean.', 'ไปในที่ที่อากาศฆ่าคน ในเวลาที่มันฆ่าเก่งที่สุด แล้วกลับมาอย่างสะอาด'),
("k5", 'The engineer who stayed', 'วิศวกรที่อยู่จนสุดท้าย', 'He built two of the machines and wrote down how to stop them. He asked that only one person reads it.', 'เขาสร้างเครื่องไว้สองเครื่องและจดวิธีหยุดมันเอาไว้ เขาขอให้มีคนอ่านแค่คนเดียว'),
("t8", 'Toe in the water', 'แหย่เท้าลงน้ำ', 'Five minutes outside. Long enough to know if you can do this.', 'ห้านาทีข้างนอก นานพอให้รู้ว่าคุณทำงานนี้ไหวหรือเปล่า'),
("t9", 'A short walk', 'เดินเล่นสั้นๆ', 'Fresh air is a figure of speech these days. Take some anyway.', 'อากาศบริสุทธิ์เป็นแค่คำเปรียบเปรยแล้วในยุคนี้ แต่ก็ออกไปเดินบ้างเถอะ'),
("s7", 'One pin on the map', 'หมุดเดียวบนแผนที่', 'One place, one look, one line in the notebook.', 'หนึ่งจุด หนึ่งสายตา หนึ่งบรรทัดในสมุดจด'),
("s8", 'Two chimneys', 'ปล่องไฟสองต้น', 'We saw smoke at two places. Go and see who is still cooking.', 'เราเห็นควันจากสองจุด ไปดูหน่อยว่าใครยังทำกับข้าวอยู่'),
("r7", 'There and back', 'ไปแล้วกลับ', 'The first thing we teach is the way home.', 'สิ่งแรกที่เราสอนทุกคนคือทางกลับบ้าน'),
("h10", 'Curfew', 'เคอร์ฟิว', 'Seventy of them walk the red streets after dark. Tell them it is late.', 'หลังมืดมีพวกมันเจ็ดสิบตัวเดินอยู่บนถนนสีแดง ไปบอกพวกมันทีว่าดึกแล้ว'),
("h11", 'The last name on the list', 'ชื่อสุดท้ายในรายการ', 'Everybody who could have gone with you has already been.', 'ทุกคนที่ควรจะไปกับคุณ ล้วนเคยไปมาแล้ว'),
("m8", 'Red dawn', 'รุ่งอรุณสีแดง', 'Go in at night and do not come out before it is quiet.', 'เข้าไปตอนกลางคืน และอย่าออกมาจนกว่ามันจะเงียบ'),
("m9", 'Alone with the choir', 'ลำพังกับคณะประสานเสียง', 'You will hear them sing. Thirty five voices, and none of them breathes.', 'คุณจะได้ยินพวกมันร้องเพลง สามสิบห้าเสียง และไม่มีเสียงไหนที่ยังหายใจ'),
("q7", 'Ghost', 'ผี', 'If anybody ever saw you there, the job was not done.', 'ถ้ามีใครเคยเห็นคุณที่นั่น แปลว่างานนี้ยังไม่สำเร็จ'),
("c5", 'The filter test', 'บททดสอบฟิลเตอร์', 'The maker promised forty minutes in the worst of it. The maker is dead.', 'ผู้ผลิตรับประกันไว้สี่สิบนาทีในที่ที่แย่ที่สุด ผู้ผลิตตายไปแล้ว'),
("h12", 'Quiet hands', 'มือเปื้อนเงียบๆ', 'Bullets are counted here. Hammers are not.', 'ที่นี่นับกระสุนทุกนัด แต่ไม่มีใครนับค้อน'),
("h13", 'Old school', 'แบบโบราณ', 'The armoury is closed today. Take whatever has a handle.', 'วันนี้คลังอาวุธปิด หยิบอะไรก็ได้ที่มีด้าม'),
("h14", 'Back to back', 'หลังชนหลัง', 'Two people, two axes, one yellow street.', 'คนสองคน ขวานสองเล่ม ถนนสีเหลืองหนึ่งสาย'),
("m10", 'Before the tea is cold', 'ก่อนชาจะเย็น', 'Ten of them in twenty minutes. The kettle is on.', 'สิบตัวในยี่สิบนาที เราตั้งกาน้ำรอไว้แล้ว'),
("m11", 'Rush hour', 'ชั่วโมงเร่งด่วน', 'They come out all at once, and so do you.', 'พวกมันกรูออกมาพร้อมกัน คุณก็เช่นกัน'),
("m12", "Butcher's round", 'รอบของคนขายเนื้อ', 'He was in and out before the gas knew he was there. Beat his time.', 'เขาเข้าออกก่อนที่ก๊าซจะรู้ตัวเสียอีก ลองทำลายสถิติเขาดู'),
("s9", 'Two letters', 'จดหมายสองฉบับ', 'Two addresses. Nobody has answered the door for a while.', 'สองที่อยู่ ไม่มีใครมาเปิดประตูนานแล้ว'),
("s10", 'Quick look', 'แวะดูแวบเดียว', 'Three places before anybody notices you are gone.', 'สามจุด ก่อนที่ใครจะรู้ว่าคุณหายไป'),
("s11", 'Holding your breath', 'กลั้นหายใจ', 'The filter lasts longer when you run. Nobody has proved it yet.', 'เขาว่าวิ่งแล้วฟิลเตอร์อยู่ได้นานกว่า ยังไม่มีใครพิสูจน์'),
("s12", 'Two pencils', 'ดินสอสองแท่ง', 'One draws, one watches. Change when the hand shakes.', 'คนหนึ่งวาด อีกคนเฝ้า มือสั่นเมื่อไรก็สลับกัน'),
("s13", 'The map nobody signs', 'แผนที่ที่ไม่มีใครเซ็นชื่อ', 'Nine marks in the red dark, never longer than six minutes. We do not ask how.', 'เก้าจุดในความมืดสีแดง ครั้งละไม่เกินหกนาที เราจะไม่ถามว่าทำได้อย่างไร'),
("t10", 'A walk for two', 'เดินเล่นสองคน', 'Some things are easier to say when nobody from the colony hears them.', 'บางเรื่องพูดง่ายกว่าเมื่อไม่มีคนใน colony ได้ยิน'),
("t11", 'The smell of rain', 'กลิ่นฝน', 'Ten minutes with your own face. You will remember it for longer.', 'สิบนาทีด้วยใบหน้าของตัวเอง แล้วคุณจะจำมันไปอีกนาน'),
("t12", 'Buried alive', 'ฝังทั้งเป็น', 'An hour below the red zone, alone, at night. The door is only a door.', 'หนึ่งชั่วโมงใต้เขตแดง คนเดียว กลางดึก ประตูก็เป็นแค่ประตู'),
("t13", 'Breathe in', 'หายใจเข้า', 'The doctor needs to know what it does to us. You know what she is asking.', 'หมออยากรู้ว่ามันทำอะไรกับเรา คุณรู้ดีว่าเธอกำลังขออะไร'),
("q8", 'Tiptoe', 'ย่องเบา', 'Five minutes, nobody hurt, nobody woken.', 'ห้านาที ไม่มีใครเจ็บ ไม่มีใครตื่น'),
("q9", 'Whisper', 'กระซิบ', 'Three people can be quiet. We have seen it once.', 'คนสามคนก็เงียบได้ เราเคยเห็นมาแล้วครั้งหนึ่ง'),
("q10", 'Two shadows', 'เงาสองเงา', 'Do not talk, do not fight, do not cough.', 'ห้ามคุย ห้ามสู้ ห้ามไอ'),
("r8", 'Home for supper', 'กลับมาทันมื้อเย็น', 'Half an hour. We keep a plate warm.', 'ครึ่งชั่วโมง เราจะอุ่นข้าวไว้ให้หนึ่งจาน'),
("r9", 'In and out', 'เข้าไวออกไว', 'Twice, and never longer than a cigarette or five.', 'สองรอบ รอบละไม่นานกว่าบุหรี่ห้ามวน'),
("r10", 'Yellow relay', 'วิ่งผลัดสีเหลือง', 'In, touch something, out. Three times.', 'เข้าไป แตะอะไรสักอย่าง แล้วออกมา สามรอบ'),
("r11", 'The couple from hut nine', 'คู่รักจากกระท่อมเก้า', 'They did it for the exercise. They still do, we think.', 'พวกเขาทำเพื่อออกกำลังกาย เราเชื่อว่าตอนนี้ก็ยังทำอยู่'),
("r12", 'Eight candles', 'เทียนแปดเล่ม', 'We light one every time you leave. Bring us back all eight.', 'เราจุดเทียนหนึ่งเล่มทุกครั้งที่คุณออกไป กลับมาให้ครบทั้งแปดเล่ม'),
("c6", 'Clean boots', 'รองเท้าสะอาด', 'A small lesson in not touching things.', 'บทเรียนเล็กๆ ว่าด้วยการไม่แตะต้องอะไรเลย'),
("c7", 'Good lungs', 'ปอดดี', 'Some houses keep the air out. Find one before you need one.', 'บ้านบางหลังกันอากาศพิษได้ หาให้เจอก่อนที่จะต้องใช้'),
("k6", 'One holds the lamp', 'คนหนึ่งถือตะเกียง', 'One turns the wheel, one holds the lamp. Do not both hold the lamp.', 'คนหนึ่งหมุนวาล์ว อีกคนถือตะเกียง อย่าถือตะเกียงกันทั้งคู่'),
("k7", 'Fifteen minutes to silence', 'สิบห้านาทีสู่ความเงียบ', 'The pressure rises. You have until the needle touches the red.', 'แรงดันกำลังสูงขึ้น คุณมีเวลาจนกว่าเข็มจะแตะขีดแดง'),
("k8", 'The man who hated machines', 'คนที่เกลียดเครื่องจักร', 'Three machines, no help, no time. He would have liked you.', 'สามเครื่อง ไม่มีคนช่วย ไม่มีเวลา เขาคงชอบคุณ'),
("d4", 'Lift the hatch', 'เปิดฝาดู', 'Only the first floor. Everybody says that.', 'แค่ชั้นแรกเท่านั้น ใครๆ ก็พูดแบบนี้'),
("d5", 'Falling stone', 'หินที่ร่วงลง', 'Do not search, do not stop. Just down.', 'ไม่ต้องค้น ไม่ต้องหยุด ลงอย่างเดียว'),
("d6", 'What the drill heard', 'เสียงที่หัวเจาะได้ยิน', 'Five floors down something knocks. Go and tell it that we are not at home.', 'ใต้ดินห้าชั้นมีอะไรบางอย่างเคาะอยู่ ลงไปบอกมันทีว่าเราไม่อยู่บ้าน'),
("b25", 'Beans for everybody', 'ถั่วสำหรับทุกคน', 'Ten tins, and for one evening nobody counts.', 'ถั่วสิบกระป๋อง กับหนึ่งค่ำคืนที่ไม่ต้องมีใครนับอะไร'),
("b26", 'The north fence', 'รั้วด้านเหนือ', 'It leans. So does everybody who stands next to it.', 'รั้วมันเอียง คนที่ยืนเฝ้าข้างรั้วก็เอียงตามกันไปหมด'),
("b27", 'White flags', 'ธงขาว', 'Not to give up. To tie around arms, and doors, and people.', 'ไม่ได้เอาไว้ยอมแพ้ เอาไว้พันแขน พันประตู และพันคน'),
]
for k, a, b, c, d in BOOK: t("Book_" + k, a, b); t("Book_" + k + "_t", c, d)
# page: make missions
t("Opt_kind_any", "any area", "พื้นที่ไหนก็ได้")
t("Make_lists", "Missions", "รายการภารกิจ"); t("Make_own", "Own (%1)", "สร้างเอง (%1)"); t("Make_book", "Book (%1)", "แม่แบบ (%1)"); t("Make_board", "Board now (%1)", "บนกระดาน (%1)")
t("Make_ownHelp", "Click one to change it. \"In\" = the board may draw it.", "คลิกเพื่อแก้ไข \"สุ่มเจอ\" คือกระดานสุ่มงานนี้ได้"); t("Make_bookHelp", "Click one to make your own from it.", "คลิกเพื่อใช้เป็นต้นแบบสร้างงานของตัวเอง"); t("Make_boardHelp", "What players see right now.", "งานที่ผู้เล่นเห็นอยู่ตอนนี้")
t("Make_on", "In", "สุ่มเจอ"); t("Make_off", "Out", "ปิดไว้"); t("Make_onTip", "New boards|In: may be drawn. Out: never drawn, but you can still put it on the board by hand.", "กระดานชุดใหม่|สุ่มเจอ: มีโอกาสขึ้นกระดาน  ปิดไว้: ไม่ถูกสุ่ม แต่ยังกดวางบนกระดานเองได้")
t("Make_loadTip", "Click to change it. Made by %1.", "คลิกเพื่อแก้ไข สร้างโดย %1"); t("Make_copyTip", "Click to copy it into the form.", "คลิกเพื่อคัดลอกมาใส่ในฟอร์ม"); t("Make_delTip", "Delete (press twice)|Players who took it keep it.", "ลบ (กดสองครั้ง)|คนที่รับงานไปแล้วยังทำต่อได้"); t("Make_pullTip", "Take it off the board|Players who took it keep it.", "เอาออกจากกระดาน|คนที่รับงานไปแล้วยังทำต่อได้")
t("Make_new", "New mission", "ภารกิจใหม่"); t("Make_edit", "Change a mission", "แก้ไขภารกิจ"); t("Make_kind", "What to do", "ประเภทงาน"); t("Make_level", "Level", "ระดับ"); t("Lvp_kind", "job", "ประเภทงาน"); t("Lvp_n", "amount", "จำนวน"); t("Lvp_zone", "area", "พื้นที่"); t("Lvp_place", "bunker", "บังเกอร์"); t("Lvp_night", "night", "กลางคืน"); t("Lvp_team", "party size", "ขนาดปาร์ตี้"); t("Lvp_limit", "time limit", "จำกัดเวลา"); t("Lvp_melee", "no guns", "ห้ามใช้ปืน"); t("Lvp_bare", "no mask", "ไม่ใส่หน้ากาก"); t("Lvp_sum", "Danger 1 - 5: %1, mean %2", "ความอันตราย 1 - 5: %1 เฉลี่ย %2")
t("Make_zone", "Kind of area", "ประเภทพื้นที่"); t("Make_max", "Radiation at most", "กัมมันตรังสีไม่เกิน"); t("Make_place", "In a bunker", "ในบังเกอร์"); t("Make_night", "At night", "กลางคืน"); t("Make_team", "Party there at most", "ปาร์ตี้ที่ไปด้วยไม่เกิน"); t("Make_limit", "Within (min)", "ภายในกี่นาทีหลังถึง"); t("Make_any", "Any", "ไม่จำกัด"); t("Make_melee", "No guns", "ห้ามใช้ปืน"); t("Make_bare", "No mask", "ไม่ใส่หน้ากาก"); t("Make_teamTip", "You count too. 1 = alone.", "นับรวมตัวเอง 1 = ไปคนเดียว"); t("Make_limitTip", "Counts only in the first minutes after arriving.", "นับเฉพาะช่วงนาทีแรกๆ หลังถึงพื้นที่"); t("Make_condTip", "Condition|Gold = it must be met.", "เงื่อนไข|สีทอง = ต้องทำตามเงื่อนไขนี้")
for k, a, b in [("hunt", "Zombies", "จำนวนซอมบี้"), ("spree", "Zombies on one trip", "ซอมบี้ในรอบเดียว"), ("scout", "Points", "จำนวนจุด"), ("time", "Minutes", "นาที"), ("quiet", "Minutes", "นาที"), ("clean", "Minutes", "นาที"), ("trips", "Trips", "จำนวนรอบ"), ("core", "Machines", "จำนวนเครื่อง"), ("deep", "Floor", "ชั้นที่"), ("bring", "Pieces", "จำนวนชิ้น")]: t("Munit_" + k, a, b)
t("Make_wanted", "Wanted: %1", "ของที่ต้องการ: %1"); t("Make_noitem", "Choose the wanted thing on the right", "เลือกของที่ต้องการจากช่องค้นหาด้านขวา")
t("Make_points", "Reward (QP)", "รางวัล (QP)"); t("Make_pointsTip", "Skulls and QP have nothing to do with each other: you decide. Shift: 50 at once.", "จำนวนหัวกะโหลกไม่ได้กำหนด QP ตั้งได้ตามใจ กด Shift: ทีละ 50"); 
t("Make_put", "Put it on the board now", "วางบนกระดานตอนนี้"); t("Make_putTip", "Everybody can take it at once|It stays until the next new board. Saving is not needed.", "ทุกคนรับงานได้ทันที|อยู่จนกว่ากระดานจะเปลี่ยนชุด ไม่ต้องเซฟก่อนก็ได้"); t("Make_saveTip", "Save|New boards may draw it from now on.", "เซฟ|กระดานชุดต่อไปจะสุ่มเจองานนี้ได้")
t("Make_things", "Find a thing", "ค้นหาไอเทม"); t("Make_search", "Type a part of the name or of the type, for example \"filter\" or \"Base.Axe\". Things of other mods are here too.", "พิมพ์บางส่วนของชื่อหรือรหัสไอเทม เช่น \"filter\" หรือ \"Base.Axe\" ไอเทมจากม็อดอื่นก็ค้นได้"); t("Make_nothing", "Nothing found.", "ไม่พบไอเทม")
t("Make_aswanted", "wanted", "ต้องการ"); t("Make_card", "What players see", "ที่ผู้เล่นจะเห็น")
t("Why_misitem", "The game does not know this thing: %1", "ไม่มีไอเทมนี้ในเกม: %1"); t("Why_misfull", "No room: at most %1", "เต็มแล้ว: ไม่เกิน %1"); t("Why_mistwice", "It is on the board already", "งานนี้อยู่บนกระดานแล้ว")
t("Make_more", "The first %1 of %2. Type more letters or choose a group.", "แสดง %1 จาก %2 รายการ พิมพ์เพิ่มหรือเลือกหมวด")
for k, a, b in [("all", "All", "ทั้งหมด"), ("food", "Food", "อาหาร"), ("weapon", "Weapons", "อาวุธ"), ("ammo", "Ammo", "กระสุน"), ("clothes", "Clothes", "เสื้อผ้า"), ("gear", "Protection", "ชุดป้องกัน"), ("medical", "Medical", "ยา"), ("tool", "Tools", "เครื่องมือ"), ("material", "Materials", "วัสดุ"), ("book", "Books", "หนังสือ"), ("electric", "Electronics", "อิเล็กทรอนิกส์"), ("bag", "Bags", "กระเป๋า"), ("car", "Vehicles", "รถ"), ("home", "Home", "ของในบ้าน"), ("other", "Other", "อื่นๆ"), ("mods", "From mods", "จากม็อด")]: t("Cat_" + k, a, b)
# page: exchange
t("Shop_goods", "Exchange", "แลกเปลี่ยน"); t("Shop_mine", "I have", "QP ของฉัน"); t("Shop_help", "Missions pay QP (QuestPoint). They stay yours when you die. Exchanged things do not count for missions.", "ได้ QP (QuestPoint) จากการทำภารกิจ ตายแล้วไม่หาย ของที่แลกไปใช้ส่งภารกิจไม่ได้"); t("Shop_buy", "Exchange", "แลก"); t("Shop_short", "%1 QP are missing", "ขาดอีก %1 QP")
t("Shop_empty", "Nothing to exchange here yet.", "ยังไม่มีของให้แลก"); t("Shop_wait", "Loading...", "กำลังโหลด..."); t("Shop_new", "Add a thing", "เพิ่มของ"); t("Shop_edit", "Change this line", "แก้ไขรายการนี้"); t("Shop_pick", "Admin: choose a thing below, or press the pencil in the list.", "แอดมิน: เลือกไอเทมจากช่องค้นหาด้านล่าง หรือกดปุ่มดินสอในรายการ")
t("Shop_n", "How many", "จำนวนที่ได้"); t("Shop_price", "Price (QP)", "ราคา (QP)"); t("Shop_shift", "Shift: 25 at once.", "กด Shift: ทีละ 25"); t("Shop_add", "Add", "เพิ่ม"); t("Shop_delete", "Delete", "ลบ"); t("Shop_cancel", "Cancel", "ยกเลิก")
# page: admin
t("Tool_points", "+50 QP", "+50 QP"); t("Tool_pointsTip", "Gives 50 QP. With Shift: takes 50 away.", "ให้ 50 QP กด Shift ค้าง: หัก 50 QP")
t("Tool_people", "Players (%1)", "ผู้เล่น (%1)"); t("Tool_small", "Tools", "เครื่องมือ"); t("Tool_bring", "Bring back", "พากลับ"); t("Tool_bringTip", "Ends the trip of this player: back to the colony.", "จบการเดินทางของผู้เล่นคนนี้ แล้วพากลับ colony")
t("Tool_heal", "Radiation 0", "ล้างรังสี"); t("Tool_healTip", "Sets the radiation in the body of this player to 0.", "ตั้งกัมมันตรังสีในร่างกายของผู้เล่นคนนี้เป็น 0"); t("Tool_rad", "%1 (%2)", "รังสี %1 (%2)")
t("Tool_off", "Left the game on a trip", "ออกจากเกมระหว่างเดินทาง"); t("Tool_out", "in %1", "อยู่ที่ %1"); t("Tool_back", "on the way home from %1", "กำลังกลับจาก %1"); t("Tool_home", "not on a trip", "ไม่ได้เดินทาง")
t("Tool_myrad", "My radiation", "รังสีของฉัน"); t("Tool_system", "System", "ระบบ"); t("Tool_dump", "Write log", "เขียน log"); t("Tool_icon", "Reset places", "รีเซ็ตตำแหน่ง"); t("Tool_iconTip", "The icon and the small window go back to their first places.", "ย้ายไอคอนและหน้าต่างเล็กกลับที่เดิม")
# page: sound
t("Snd_title", "Sound and effects (only for you)", "เสียงและเอฟเฟกต์ (เฉพาะเครื่องของคุณ)"); t("Snd_try", "Try", "ลอง"); t("Snd_server", "The server allows %1{pc}.", "เซิร์ฟเวอร์ให้ดังได้ไม่เกิน %1{pc}")
t("Snd_help", "Click on a bar or use - and +. It is kept on this computer. Zombies and other players hear none of these sounds.", "คลิกที่แถบหรือกด - และ + ค่าจะถูกจำไว้ในเครื่องนี้ ซอมบี้และผู้เล่นคนอื่นไม่ได้ยินเสียงเหล่านี้")
for k, a, b, c, d in [("travel", "Travel", "เสียงเดินทาง", "Setting off, steps on the loading screen, ready, home again", "ออกเดินทาง เสียงเท้าในหน้าโหลด พร้อมแล้ว และถึงบ้าน"),
                      ("rad", "Radiation", "เสียงกัมมันตรังสี", "The counter ticks: very quiet in light air, more in dense, most in severe", "เสียงเครื่องวัดรังสี เบามากเมื่อบางเบา และชัดขึ้นตามความหนาแน่น"),
                      ("fx", "Events", "เสียงเหตุการณ์", "Countdown, protection, missions, burns, warnings", "นับถอยหลัง ช่วงป้องกัน ภารกิจ แผลไหม้ และคำเตือน"),
                      ("screen", "Effects on the screen", "เอฟเฟกต์บนหน้าจอ", "Light at the edges, rings on the ground, sparks", "แสงขอบจอ วงแหวนที่พื้น และประกายไฟ")]: t("Snd_" + k, a, b); t("Snd_" + k + "_t", c, d)
# page: balance
t("Bal_pc", "%1{pc}", "%1{pc}"); t("Bal_bunker", "Bunker", "บังเกอร์"); t("Bal_none", "Nothing yet.", "ยังไม่มีข้อมูล"); t("Bal_sums", "All trips", "ภาพรวมทุกรอบ"); t("Bal_since", "counted since %1", "เริ่มนับเมื่อ %1")
for k, a, b in [("trips", "trips", "รอบทั้งหมด"), ("home", "came home", "กลับเองได้"), ("dead", "died", "เสียชีวิต"), ("time", "time*", "เวลาเฉลี่ย"), ("kills", "kills*", "ฆ่าเฉลี่ย"), ("rad", "rad.*", "รังสีเฉลี่ย"), ("kg", "kg gained*", "กก. ที่ได้กลับ"), ("filters", "filters used", "ฟิลเตอร์ที่หมด"), ("burns", "burns", "แผลไหม้"), ("pts", "QP paid", "QP ที่จ่าย")]: t("Bal_s_" + k, a.replace("*", " (mean)"), b)
for k, a, b in [("zone", "By area", "ตามพื้นที่"), ("mis", "Missions", "ภารกิจ"), ("people", "Players", "ผู้เล่น"), ("given", "Exchanged", "ของที่แลก")]: t("Bal_t_" + k, a, b)
for k, a, b in [("all", "All", "ทั้งหมด"), ("trips", "Trips", "เดินทาง"), ("areas", "Areas", "พื้นที่"), ("missions", "Missions", "ภารกิจ"), ("admin", "Admins", "แอดมิน")]: t("Bal_v_" + k, a, b)
for k, a, b in [("zone", "Kind of area", "ประเภทพื้นที่"), ("trips", "trips", "รอบ"), ("home", "home", "กลับได้"), ("dead", "died", "ตาย"), ("time", "time", "เวลา"), ("kills", "kills", "ฆ่า"), ("rad", "rad.", "รังสี"), ("kg", "kg", "กก."), ("mis", "Mission", "ภารกิจ"), ("taken", "taken", "รับ"), ("done", "done", "สำเร็จ"), ("drop", "given up", "ยกเลิก"), ("paid", "paid", "จ่ายแล้ว"),
                ("who", "Player", "ผู้เล่น"), ("deaths", "deaths", "ตาย"), ("alltime", "time", "เวลารวม"), ("allkills", "kills", "ฆ่ารวม"), ("item", "Thing", "ไอเทม"), ("count", "pieces", "จำนวน")]: t("Bal_h_" + k, a, b)
t("Bal_log", "Log (%1)", "บันทึกการใช้งาน (%1)"); t("Bal_reset", "Empty all", "ล้างข้อมูล"); t("Bal_resetTip", "Empty the log and the sums (press twice)|The table of players stays.", "ล้างบันทึกและตัวเลขสรุป (กดสองครั้ง)|ตารางผู้เล่นยังอยู่")
t("Bal_trip", "%1   inside %2   kills %3", "%1   อยู่ %2   ฆ่า %3"); t("Bal_trip2", "radiation %1   missions %2   +%3 kg", "รังสี %1   ภารกิจ %2   ได้ของ +%3 กก.")
t("Bal_open", "%1 opened %2", "%1 เปิดพื้นที่ %2"); t("Bal_open2", "%1, %2 min", "%1, %2 นาที"); t("Bal_close", "%1 closed", "ปิดพื้นที่ %1"); t("Bal_close2", "trips %1   deaths %2   kills %3", "เข้า %1 รอบ   ตาย %2   ฆ่า %3"); t("Bal_close3", "zombies made %1   open for %2", "ซอมบี้ที่เกิด %1   เปิดอยู่ %2")
t("Bal_core", "%1: gas machine off in %2", "%1 ปิดเครื่องก๊าซที่ %2"); t("Bal_take", "%1 took: %2", "%1 รับงาน: %2"); t("Bal_drop", "%1 gave up: %2", "%1 ยกเลิกงาน: %2"); t("Bal_done", "%1 finished: %2", "%1 ทำสำเร็จ: %2"); t("Bal_paid", "%1 was paid for: %2", "%1 รับรางวัล: %2"); t("Bal_buy", "%1 exchanged QP for: %2", "%1 ใช้ QP แลก: %2"); t("Bal_admin", "Admin %1: %2", "แอดมิน %1: %2")
for k, a, b in [("close", "closed an area", "ปิดพื้นที่"), ("extend", "changed the time of an area", "ปรับเวลาพื้นที่"), ("gate", "changed the gate", "ปรับการเปิดรับเดินทาง"), ("tp", "teleported", "เทเลพอร์ต"), ("presetSave", "saved settings", "เซฟชุดตั้งค่า"), ("presetCopy", "copied settings", "คัดลอกชุดตั้งค่า"), ("presetDelete", "deleted settings", "ลบชุดตั้งค่า"),
                ("colony", "set the colony", "ตั้ง colony"), ("colonyClear", "cleared the colony", "ล้าง colony"), ("bring", "brought back", "พาผู้เล่นกลับ"), ("rad", "set own radiation", "ตั้งค่ารังสีของตัวเอง"), ("missionRoll", "new mission board", "สุ่มกระดานใหม่"), ("sSave", "changed the exchange list", "แก้รายการแลกเปลี่ยน"), ("sDelete", "took a thing off the exchange list", "ลบของออกจากรายการแลกเปลี่ยน"), ("sPoints", "changed the QP of", "ปรับ QP ของ"), ("missionDay", "started a new day of missions", "เริ่มวันใหม่ของภารกิจ"), ("missionDone", "finished own missions (test)", "ทำงานของตัวเองให้เสร็จ (ทดสอบ)"),
                ("mSave", "saved a mission", "เซฟภารกิจ"), ("mDelete", "deleted a mission", "ลบภารกิจ"), ("mToggle", "switched a mission in or out", "เปิด/ปิดภารกิจในการสุ่ม"), ("mPut", "put a mission on the board", "วางภารกิจบนกระดาน"), ("mPull", "took a mission off the board", "เอาภารกิจออกจากกระดาน"), ("balReset", "emptied the log", "ล้างข้อมูลบาลานซ์"), ("dump", "wrote the state into the log", "เขียนสถานะลง log")]: t("Bal_op_" + k, a, b)

SB = [("Enabled", "boolean", True, None, "Mod on", "เปิดใช้ม็อด", "Off: nobody can travel.", "ปิด: เดินทางไม่ได้"),
      ("LoadTimeoutMinutes", "integer", 5, (1, 30), "Loading: give up after (min)", "โหลดไม่สำเร็จ ให้พากลับใน (นาที)", "The player is put back where the trip began.", "ผู้เล่นถูกพากลับจุดที่เดินทางมา"),
      ("IdleTimeoutMinutes", "integer", 10, (1, 60), "Ready but nobody presses (min)", "พร้อมแล้วแต่ไม่กด (นาที)", "The player goes back to the colony and the seat is free.", "ผู้เล่นกลับ colony และคืนที่ว่าง"),
      ("ProtectSeconds", "integer", 10, (0, 60), "Protection after the loading screen (s)", "อมตะและล่องหนหลังหน้าโหลด (วินาที)", "Starts when the player presses. Attacking ends it.", "เริ่มนับเมื่อผู้เล่นกด ถ้าโจมตีจะหมดทันที"),
      ("ReturnSeconds", "integer", 10, (1, 120), "Standing at a way out: travel home after (s)", "ยืนที่จุดถอนตัวกี่วินาทีจึงกลับ", "Leaving the ring stops the count.", "เดินออกจากวงจะหยุดนับ"),
      ("TravelFromColonyOnly", "boolean", True, None, "Travel only from the colony", "เดินทางได้จาก colony เท่านั้น", "Has effect once an admin has set the colony. Admins may always travel.", "มีผลเมื่อแอดมินตั้ง colony แล้ว แอดมินเดินทางได้จากทุกที่"),
      ("ZombiesPerSecond", "integer", 20, (1, 100), "Zombies made in a second", "สร้างซอมบี้ต่อวินาที", "Lower it when the server stutters.", "ลดลงถ้าเซิร์ฟเวอร์กระตุก"),
      ("OvertimeMinutes", "integer", 5, (0, 30), "Extra minutes after the time is up", "เวลาเพิ่มหลังหมดเวลา (นาที)", "For the people still inside, with severe radiation. Then they are brought back. 0: brought back at once.", "ให้คนที่ยังอยู่ข้างในหนีไปจุดถอนตัว ระหว่างนั้นรังสีรุนแรง แล้วจึงพากลับ 0 = พากลับทันที"),
      ("Radiation", "boolean", True, None, "Radiation", "กัมมันตรังสี", "Off: no radiation, filters are not used up.", "ปิด: ไม่มีรังสี และฟิลเตอร์ไม่หมด"),
      ("RadiationOutside", "boolean", True, None, "Severe radiation outside the colony", "รังสีรุนแรงนอก colony", "Starts once an admin has set the colony. Off: only light radiation outside.", "มีผลเมื่อแอดมินตั้ง colony แล้ว ปิด: นอก colony มีแค่ระดับบางเบา"),
      ("RadRecover", "integer", 1, (0, 100), "Safe: points down every 30 s", "ปลอดภัย: ลดกี่แต้มทุก 30 วิ", "In a building where the air outside is light, or in light air with a mask.", "ในอาคารที่ข้างนอกบางเบา หรือที่บางเบาเมื่อใส่หน้ากาก"),
      ("RadLight", "integer", 1, (0, 100), "Light radiation: points every 30 s", "รังสีบางเบา: เพิ่มกี่แต้มทุก 30 วิ", "The colony, a safehouse or a normal area, under the open sky without a mask.", "เช่น colony เซฟเฮาส์ หรือพื้นที่ปกติ เมื่ออยู่กลางแจ้งและไม่ใส่หน้ากาก"),
      ("RadDense", "integer", 5, (0, 100), "Dense radiation: points every 30 s", "รังสีหนาแน่น: เพิ่มกี่แต้มทุก 30 วิ", "A contaminated area without a mask, a high danger area with one.", "เช่น พื้นที่ปนเปื้อนเมื่อไม่ใส่หน้ากาก หรือพื้นที่อันตรายสูงเมื่อใส่"),
      ("RadSevere", "integer", 20, (0, 100), "Severe radiation: points every 30 s", "รังสีรุนแรง: เพิ่มกี่แต้มทุก 30 วิ", "A high danger area without a mask, and every area after its time.", "เช่น พื้นที่อันตรายสูงเมื่อไม่ใส่หน้ากาก และทุกพื้นที่หลังหมดเวลา"),
      ("RadNoSuit", "integer", 1, (0, 100), "No protective suit: more points every 30 s", "ไม่ใส่ชุดป้องกัน: เพิ่มอีกกี่แต้มทุก 30 วิ", "On top of the level, wherever it is not safe. A mask does not help.", "บวกเพิ่มจากระดับความหนาแน่น ในทุกที่ที่ไม่ปลอดภัย หน้ากากช่วยไม่ได้"),
      ("SoundTravel", "integer", 100, (0, 100), "Loudest travel sounds (percent)", "เสียงเดินทางดังสุด (เปอร์เซ็นต์)", "Every player can make it quieter in the Sound tab. Zombies do not hear it.", "ผู้เล่นแต่ละคนลดเองได้ที่แท็บเสียง ซอมบี้ไม่ได้ยิน"),
      ("SoundRadiation", "integer", 100, (0, 100), "Loudest radiation sounds (percent)", "เสียงกัมมันตรังสีดังสุด (เปอร์เซ็นต์)", "Very quiet in light radiation, never loud in severe. Every player can make it quieter in the Sound tab. Zombies do not hear it.", "บางเบาจะเบามาก รุนแรงก็ไม่ดังเกิน ผู้เล่นแต่ละคนลดเองได้ที่แท็บเสียง ซอมบี้ไม่ได้ยิน"),
      ("SoundEffects", "integer", 100, (0, 100), "Loudest event sounds (percent)", "เสียงเหตุการณ์ดังสุด (เปอร์เซ็นต์)", "Countdown, missions, burns, warnings. Every player can make it quieter in the Sound tab. Zombies do not hear it.", "นับถอยหลัง ภารกิจ แผลไหม้ คำเตือน ผู้เล่นแต่ละคนลดเองได้ที่แท็บเสียง ซอมบี้ไม่ได้ยิน"),
      ("ScreenEffects", "integer", 100, (0, 100), "Effects on the screen (percent)", "เอฟเฟกต์บนหน้าจอ (เปอร์เซ็นต์)", "0 = none. Every player can make them weaker in the Sound tab.", "0 = ปิด ผู้เล่นแต่ละคนลดเองได้ที่แท็บเสียง"),
      ("Burns", "boolean", True, None, "Burns without a protective suit", "แผลไหม้เมื่อไม่ใส่ชุดป้องกัน", "Only with much radiation in the body, and where it is not safe.", "เกิดเฉพาะเมื่อรังสีในร่างกายสูง และอยู่ในที่ที่ไม่ปลอดภัย"),
      ("BurnRadiation", "integer", 50, (0, 99), "Burns start over this radiation", "เริ่มมีโอกาสไหม้เมื่อรังสีเกิน", "In the body, 0 - 100. Under it nothing is checked.", "ค่าในร่างกาย 0 - 100 ถ้าต่ำกว่านี้ระบบจะไม่เช็ค"),
      ("BurnChance", "integer", 20, (0, 100), "Chance of a burn every 30 s (percent)", "โอกาสไหม้ทุก 30 วิ (เปอร์เซ็นต์)", "Without a protective suit. Every wound is deeper than the last.", "เมื่อไม่ใส่ชุดป้องกัน แผลต่อไปจะหนักขึ้น"),
      ("FilterMinutes", "integer", 30, (1, 600), "A gas mask filter lasts (min)", "ฟิลเตอร์หน้ากากใช้ได้นาน (นาที)", "In dense radiation. Twice as long in light, half in severe. Respirators and homemade masks last less.", "เมื่ออยู่ในรังสีหนาแน่น บางเบานานเป็นสองเท่า รุนแรงเหลือครึ่งเดียว หน้ากากครึ่งหน้าและแบบทำเองใช้ได้สั้นกว่า"),
      ("DarkSky", "boolean", True, None, "Dark sky", "ท้องฟ้ามืดตลอดเวลา", "Day like the night of the game, night without any light.", "กลางวันมืดเหมือนกลางคืนของเกม กลางคืนมองไม่เห็นอะไรเลยถ้าไม่มีไฟ"),
      ("DayLight", "integer", 20, (0, 100), "Light by day", "แสงตอนกลางวัน", "100 = a normal day, about 15 = the night of the game, 0 = black.", "100 = สว่างปกติ, ประมาณ 15 = กลางคืนของเกม, 0 = มืดสนิท"),
      ("NightLight", "integer", 0, (0, 100), "Light at night", "แสงตอนกลางคืน", "0 = nothing can be seen without a lamp.", "0 = มองไม่เห็นอะไรเลยถ้าไม่มีไฟ"),
      ("AreaLoot", "boolean", True, None, "Fill containers when an area opens", "เติมของในตู้เมื่อเปิดพื้นที่", "Off: containers stay as the game has them.", "ปิด: ตู้เป็นไปตามเกมปกติ"),
      ("ContainersPerSecond", "integer", 60, (4, 400), "Containers filled in a second", "เติมตู้ต่อวินาที", "Lower it when the server stutters.", "ลดลงถ้าเซิร์ฟเวอร์กระตุก"),
      ("AreaCars", "boolean", True, None, "Vehicles in areas", "มีรถในพื้นที่", "Only vehicles made for an area are ever taken away.", "ม็อดจะลบเฉพาะรถที่สร้างให้พื้นที่เท่านั้น"),
      ("Missions", "boolean", True, None, "Missions", "ระบบภารกิจ", "A board of missions with rewards.", "กระดานงานพร้อมรางวัล"),
      ("MissionSlots", "integer", 5, (1, 10), "Missions at once, for every player", "ช่องภารกิจต่อผู้เล่น", "Of the day and from the board together. A finished one leaves its place free.", "รวมภารกิจส่วนตัวและจากกระดานกลาง งานที่เสร็จแล้วคืนช่องว่างทันที"),
      ("MissionDaily", "integer", 5, (0, 10), "Missions of the day", "ภารกิจส่วนตัวประจำวัน", "For every player, never more than there are free places. 0: only the board.", "ต่อผู้เล่นหนึ่งคน ไม่เกินจำนวนช่องที่ว่าง 0: มีแค่กระดานกลาง"),
      ("MissionChance", "string", "35/30/20/10/5", None, "Chances of 1 to 5 skulls: board and normal mode", "โอกาสได้ 1-5 กะโหลก: กระดานกลางและโหมดปกติ", "Five numbers with / between.", "ตัวเลข 5 ค่า คั่นด้วย /"),
      ("MissionChanceLow", "string", "50/30/13/5/2", None, "Chances of 1 to 5 skulls: low risk", "โอกาสได้ 1-5 กะโหลก: โหมดเสี่ยงต่ำ", "Missions of the day of players who chose it.", "ภารกิจส่วนตัวของผู้เล่นที่เลือกโหมดนี้"),
      ("MissionChanceHigh", "string", "5/10/20/30/35", None, "Chances of 1 to 5 skulls: high risk", "โอกาสได้ 1-5 กะโหลก: โหมดเสี่ยงสูง", "Missions of the day of players who chose it.", "ภารกิจส่วนตัวของผู้เล่นที่เลือกโหมดนี้"),
      ("MissionBoard", "integer", 8, (1, 20), "Cards on the board", "จำนวนใบบนกระดานกลาง", "For the whole server. A card that is taken is gone.", "ใช้ร่วมกันทั้งเซิร์ฟเวอร์ ใบที่ถูกหยิบไปแล้วจะหายไป"),
      ("MissionCooldown", "integer", 60, (0, 1440), "Wait after taking a card (min)", "คูลดาวน์หลังหยิบ 1 ใบ (นาที)", "Real minutes, for the player who took it.", "นาทีจริง นับเฉพาะคนที่หยิบ"),
      ("MissionHour", "integer", 6, (0, 23), "Everything new at (hour)", "สุ่มใหม่ทั้งหมดเวลา (นาฬิกา)", "Board and missions of the day.", "ทั้งกระดานกลางและภารกิจประจำวัน"),
      ("MissionZone", "integer", 7, (-12, 14), "Time zone of that hour (UTC +)", "เขตเวลาของชั่วโมงนั้น (UTC +)", "Thailand is 7.", "ประเทศไทยคือ 7"),
      ("MissionGameDay", "boolean", False, None, "Use the clock of the game", "ใช้เวลาในเกมแทนเวลาจริง", "On: new at that hour of every day in the game.", "เปิด: สุ่มใหม่เมื่อถึงชั่วโมงนั้นของทุกวันในเกม"),
      ("MissionPoints", "integer", 40, (0, 5000), "Usual QP (QuestPoint) of a mission", "QP (QuestPoint) มาตรฐานของภารกิจ", "For missions without a number of their own.", "ใช้กับภารกิจที่ไม่ได้ตั้ง QP เอง"),
      ("BunkerReward", "string", "Base.GasmaskFilter 2/Base.Antibiotics 1/Base.FirstAidKit 1/Base.Bullets9mmBox 2/Base.ShotgunShellsBox 2", None, "Strong box of a bunker, for each player", "กล่องเสบียงในบังเกอร์ ต่อผู้เล่นหนึ่งคน", "Item type and how many, with / between.", "ชื่อไอเทมกับจำนวน คั่นด้วย /")]

def dump(path, d):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    json.dump(d, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=4)
for i, lang in enumerate(("EN", "TH")):
    base = os.path.join(MEDIA, "lua", "shared", "Translate", lang)
    for k, v in X.items(): assert "%" not in v[i].replace("%1", "").replace("%2", "").replace("%3", ""), k
    for k, v in X.items(): assert ("%1" in v[0]) == ("%1" in v[1]) and ("%2" in v[0]) == ("%2" in v[1]) and ("%3" in v[0]) == ("%3" in v[1]), k
    dump(os.path.join(base, "IG_UI.json"), {"IGUI_TWID_" + k: v[i] for k, v in X.items()})
    s = {"Sandbox_HARMONIE_TWID": "HARMONIE - THIS WORLD IS DIE"}
    for n, _, _, _, en, th, ten, tth in SB: s["Sandbox_TWID_" + n] = (en, th)[i]; s["Sandbox_TWID_" + n + "_tooltip"] = (ten, tth)[i]
    dump(os.path.join(base, "Sandbox.json"), s)
    m = {}
    for n in range(1, 5):
        m[f"Moodles_TWID_Radiation_Bad_lvl{n}"] = ("Radiation: ", "กัมมันตรังสี: ")[i] + X[f"Level_{min(n, 3)}"][i]
        m[f"Moodles_TWID_Radiation_Bad_desc_lvl{n}"] = "HARMONIE - THIS WORLD IS DIE"
    dump(os.path.join(base, "Moodles.json"), m)
o = "VERSION = 1,\n"
for n, ty, d, r, *_ in SB:
    o += f"\noption HARMONIE_TWID.{n}\n{{\n    type = {ty},\n" + (f"    min = {r[0]},\n    max = {r[1]},\n" if r else "") + f"    default = {str(d).lower() if isinstance(d, bool) else d},\n    page = HARMONIE_TWID,\n    translation = TWID_{n},\n}}\n"
open(os.path.join(MEDIA, "sandbox-options.txt"), "w").write(o)
print(len(X), "texts,", len(SB), "sandbox options")
