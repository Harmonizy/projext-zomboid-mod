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
t("Tab_body", "Body", "ร่างกาย"); t("Tab_log", "Log", "บันทึก"); t("Tab_guide", "Guide", "คู่มือ"); t("Tab_admin", "Admin", "แอดมิน")
t("Close", "Close", "ปิด"); t("CloseTip", "Close the window (ESC)", "ปิดหน้าต่าง (ESC)")
t("Wait", "Waiting for the server ...", "กำลังรอข้อมูลจากเซิร์ฟเวอร์ ...")
t("DrawError", "Part \"%1\" could not be drawn (the reason is in console.txt)", "วาดส่วน \"%1\" ไม่ได้ (ดูสาเหตุใน console.txt)")
t("FloatHelp", "Click: open. Drag: move.", "คลิก: เปิด  ลาก: ย้ายที่")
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
t("Mis_mine", "My missions: %1", "ภารกิจของฉัน: %1"); t("Mis_board", "Board of the colony", "กระดานงานของ colony"); t("Mis_next", "New board in %1", "งานชุดใหม่ใน %1")
t("Mis_count", "Finished so far: %1", "ทำสำเร็จแล้ว: %1 งาน"); t("Mis_none", "Nothing taken yet. Take one from the board on the right.", "ยังไม่ได้รับงาน เลือกจากกระดานทางขวา")
t("Mis_off", "Missions are switched off on this server.", "เซิร์ฟเวอร์นี้ปิดระบบภารกิจ")
t("Mis_hunt", "Kill %1 zombies", "กำจัดซอมบี้ %1 ตัว"); t("Mis_scout", "Scout %1 marked points", "สำรวจจุดที่กำหนด %1 จุด")
t("Mis_bring", "Bring %1 x %2", "นำ %2 มาส่ง %1 ชิ้น"); t("Mis_time", "Stay inside for %1 min on one trip and come home", "อยู่ในพื้นที่ให้ครบ %1 นาทีในรอบเดียว แล้วกลับบ้าน")
t("Mis_quiet", "Stay inside for %1 min without killing and come home", "อยู่ในพื้นที่ %1 นาทีโดยไม่ฆ่าซอมบี้ แล้วกลับบ้าน")
t("Mis_zone_contaminated", "Come home from a contaminated area after %1 min", "กลับจากพื้นที่ปนเปื้อน หลังอยู่ครบ %1 นาที")
t("Mis_zone_danger", "Come home from a high danger area after %1 min", "กลับจากพื้นที่อันตรายสูง หลังอยู่ครบ %1 นาที")
t("Mis_hunt_t", "In any open area, on as many trips as you need. Kills of your party in the same area count too.", "ในพื้นที่ไหนก็ได้ กี่รอบก็ได้ ซอมบี้ที่ปาร์ตี้ในพื้นที่เดียวกันฆ่าก็นับ")
t("Mis_scout_t", "Blue points on the map, three in every open area. It is enough that one of the party gets there.", "จุดสีฟ้าบนแผนที่ มีพื้นที่ละ 3 จุด คนในปาร์ตี้ไปถึงคนเดียวก็นับให้ทุกคนที่มีงานนี้")
t("Mis_bring_t", "Hand them over here while you carry them. Favourites, things you wear and things more than half used up are never taken.", "พกติดตัวแล้วกดส่งที่นี่ จะไม่หยิบของที่กดถูกใจ สวมอยู่ หรือใช้ไปเกินครึ่ง")
t("Mis_time_t", "Leave through a way out. Being brought back or dying does not count.", "ต้องกลับทางจุดถอนตัว ถ้าถูกพากลับหรือตายจะไม่นับ")
t("Mis_quiet_t", "Only your own kills count against you. Leave through a way out.", "นับเฉพาะซอมบี้ที่คุณฆ่าเอง และต้องกลับทางจุดถอนตัว")
t("Mis_zone_t", "Mind the mask and the filter. Leave through a way out.", "เตรียมหน้ากากกับฟิลเตอร์ให้พร้อม และต้องกลับทางจุดถอนตัว")
for k, a, b in [("hunt", "Zombies", "ซอมบี้"), ("scout", "Scouting", "สำรวจ"), ("time", "Time inside", "อยู่ให้ครบ"), ("quiet", "Quiet", "ลอบเร้น"), ("zone", "Danger zone", "พื้นที่เสี่ยง")]: t("Mshort_" + k, a, b)
for i, (a, b) in enumerate([("Easy", "ง่าย"), ("Medium", "ปานกลาง"), ("Hard", "ยาก")]): t(f"Mlevel_{i + 1}", a, b)
t("Mis_reward", "Reward: %1", "รางวัล: %1"); t("Mis_done", "Done! Get your reward in the colony", "สำเร็จ! รับรางวัลที่ colony"); t("Mis_trip", "Not on a trip", "ยังไม่ได้ออกเดินทาง")
t("Mis_loud", "You have killed: try again on the next trip", "ฆ่าซอมบี้ไปแล้ว: ลองใหม่รอบหน้า"); t("Mis_wrongzone", "Not this kind of area", "ไม่ใช่พื้นที่ประเภทนี้"); t("Mis_gohome", "Long enough: go to a way out", "ครบเวลาแล้ว: ไปจุดถอนตัว")
t("Mis_incolony", "Only in the colony", "ทำได้ใน colony เท่านั้น"); t("Mis_take", "Take it", "รับงาน"); t("Mis_taken", "Taken", "รับไปแล้ว"); t("Mis_claim", "Get the reward", "รับรางวัล")
t("Mis_give", "Hand over", "ส่งของ"); t("Mis_giveTip", "Takes what you carry, in several goes if you like.", "หยิบของที่พกอยู่ ทยอยส่งได้")
t("Mis_drop", "Give up", "ยกเลิกงาน"); t("Mis_dropSure", "Really?", "แน่ใจ?"); t("Mis_dropTip", "It cannot be taken again, and what you handed over is gone.", "รับงานนี้ซ้ำไม่ได้ และของที่ส่งไปแล้วไม่คืน")
t("Mis_roll", "New board", "สุ่มงานใหม่"); t("Mis_rollTip", "Admin: other missions for everybody. Taken ones stay.", "แอดมิน: เปลี่ยนกระดานของทุกคน งานที่รับไปแล้วไม่หาย")
t("Mis_test", "Finish mine", "ทำของฉันให้เสร็จ"); t("Mis_testTip", "Admin, for trying it out: my missions are done at once.", "แอดมิน สำหรับทดสอบ: งานของฉันสำเร็จทันที")
t("Msg_misdone", "Mission done! The reward waits in the colony.", "ภารกิจสำเร็จ! รอรับรางวัลที่ colony"); t("Msg_mispaid", "The reward is in your bag.", "ได้รับรางวัลเข้ากระเป๋าแล้ว")
t("Why_misgone", "This mission is not there any more", "ไม่มีงานนี้แล้ว"); t("Why_mismany", "At most %1 missions at once", "รับได้ไม่เกิน %1 งานพร้อมกัน"); t("Why_misnone", "You carry nothing of that (favourites, worn and used up things do not count)", "ไม่มีของที่ต้องการติดตัว (ไม่นับของที่กดถูกใจ สวมอยู่ หรือใช้ไปเกินครึ่ง)")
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
     ("guard", "4. Protection", "4. ช่วงป้องกัน", "After pressing, nothing can hurt or see you for some seconds. The line at the top counts down. Attacking ends it at once.", "หลังกดออกจากหน้าโหลด คุณจะเป็นอมตะและซอมบี้มองไม่เห็นไม่กี่วินาที มีตัวนับถอยหลังด้านบน ถ้าโจมตีจะหมดทันที"),
     ("search", "5. Search quietly", "5. ค้นหาอย่างเงียบๆ", "Take what you can carry and avoid the zombies. They stand everywhere in the area and do not come in waves. Vehicles of the area disappear with it: leave nothing in them.", "เก็บของเท่าที่ถือไหวและหลบซอมบี้ ซอมบี้กระจายอยู่ทั่วพื้นที่ ไม่ได้บุกมาเป็นระลอก รถของพื้นที่จะหายไปเมื่อพื้นที่ปิด อย่าทิ้งของไว้ในรถ"),
     ("mask", "6. Wear a mask", "6. ใส่หน้ากาก", "The air outside is radioactive. A mask with a filter makes it one step weaker, and the filter is used up while you breathe. Take a spare one. Some places inside an area are stronger than the rest.", "อากาศข้างนอกมีกัมมันตรังสี หน้ากากที่มีฟิลเตอร์ช่วยลดความแรงลงหนึ่งระดับ แต่ฟิลเตอร์หมดไปเรื่อยๆ ระหว่างหายใจ ควรพกสำรองไว้ บางจุดในพื้นที่แรงกว่าที่อื่น"),
     ("home", "8. Reach a way out", "8. ไปที่จุดถอนตัว", "The green squares on the map and the green arrow show the ways out. Stand there and right-click, or press Return on the Map tab. After the time is up you have a few minutes, but the radiation is severe and no mask helps.", "จุดเขียวบนแผนที่และลูกศรเขียวบอกจุดถอนตัว ไปยืนตรงนั้นแล้วคลิกขวา หรือกดกลับ colony ในแท็บแผนที่ เมื่อหมดเวลาจะเหลืออีกไม่กี่นาที แต่รังสีจะรุนแรงและหน้ากากช่วยไม่ได้"),
     ("body", "9. Recover at home", "9. พักฟื้นที่บ้าน", "Two points of radiation take one percent off your highest endurance: at 100 only half is left. It never takes health. It goes down again only in the colony.", "รังสี 2 แต้ม ลดเพดาน endurance ลง 1{pc} ครบ 100 จะเหลือครึ่งเดียว แต่ไม่ลดเลือด ค่ารังสีจะลดลงเมื่ออยู่ใน colony")]
G.append(("suit", "10. Wear a suit where it is dense", "10. ใส่ชุดในที่รังสีหนาแน่น", "In a contaminated or a high danger area the air burns bare skin. The first wound comes after some minutes, the next ones faster and deeper. Only a protective suit helps; the mask protects the lungs alone.", "ในพื้นที่ปนเปื้อนหรืออันตรายสูง อากาศจะกัดผิวจนไหม้ แผลแรกมาหลังผ่านไปไม่กี่นาที แผลต่อไปมาเร็วและหนักขึ้น มีแค่ชุดป้องกันที่ช่วยได้ หน้ากากป้องกันแค่ปอด"))
G.append(("bunker", "11. Bunker raids", "11. บุกบังเกอร์", "A bunker lies under the ground. Right-click at the hatches to go down floor by floor. On the deepest floor switch the gas machine off and stay close for a minute: it is loud. Then the air is clean, the strong box is full and a second way out opens. What you leave down there is lost when the bunker closes.", "บังเกอร์อยู่ใต้ดิน คลิกขวาที่ช่องเพื่อลงไปทีละชั้น ชั้นลึกสุดให้ปิดเครื่องปล่อยก๊าซแล้วอยู่ใกล้เครื่องหนึ่งนาที เสียงจะดังมาก เสร็จแล้วอากาศจะสะอาด กล่องเสบียงจะเต็ม และมีทางออกที่สองเปิด ของที่ทิ้งไว้ข้างล่างจะหายเมื่อบังเกอร์ปิด"))
G.append(("missions", "7. Missions", "7. ภารกิจ", "Take missions in the colony: hunting, scouting, bringing things, or getting home from a bad place. The reward is paid in the colony.", "รับงานที่ colony เช่น ล่าซอมบี้ สำรวจ หาของมาส่ง หรือเอาตัวรอดกลับจากที่อันตราย รับรางวัลเมื่อกลับมาที่ colony"))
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
for i, (a, b) in enumerate([("None", "ไม่มี"), ("Light", "บางเบา"), ("Dense", "หนาแน่น"), ("Severe", "รุนแรง")]): t(f"Level_{i}", a, b)
t("Rate_0", "no change", "ไม่เพิ่ม"); t("Rate_min", "+1 in %1 min", "+1 ทุก %1 นาที"); t("Rate_s", "+1 in %1 s", "+1 ทุก %1 วิ")
for k, a, b in [("colony", "Colony", "Colony"), ("normal", "Area: normal", "พื้นที่ปกติ"), ("contaminated", "Area: contaminated", "พื้นที่ปนเปื้อน"), ("danger", "Area: high danger", "พื้นที่อันตรายสูง"), ("outside", "Outside of every area", "นอกพื้นที่ที่เปิด"),
                ("expired", "Area whose time is up", "พื้นที่ที่หมดเวลาแล้ว"), ("none", "No radiation here", "ไม่มีรังสีที่นี่"), ("travel", "Travelling", "กำลังเดินทาง")]: t("Zone_" + k, a, b)
for k, a, b in [("gasmask", "Gas mask", "หน้ากากกันแก๊ส"), ("respirator", "Half mask respirator", "หน้ากากครึ่งหน้า"), ("rag", "Improvised gas mask", "หน้ากากทำเอง"), ("tank", "Suit or mask with a tank", "ชุดหรือหน้ากากแบบใช้ถัง"), ("empty", "Mask without a filter", "หน้ากากไม่มีฟิลเตอร์"), ("none", "No mask", "ไม่ได้ใส่หน้ากาก")]: t("Mask_" + k, a, b)
t("Mask_help", "The filter is used up while there is radiation, faster where it is strong. Homemade ones do not last long.", "ฟิลเตอร์หมดไปเรื่อยๆ เมื่ออยู่ในรังสี ยิ่งแรงยิ่งหมดเร็ว แบบทำเองใช้ได้ไม่นาน")
t("Mask_need", "Wear a gas mask or a respirator with a filter. Put a new filter in with the game's own recipe (take the mask off first if needed).", "ใส่หน้ากากกันแก๊สหรือหน้ากากครึ่งหน้าที่มีฟิลเตอร์ เปลี่ยนฟิลเตอร์ด้วยสูตรของเกม (ถ้าทำไม่ได้ให้ถอดหน้ากากก่อน)")
t("Body_rad", "Radiation in the body", "กัมมันตรังสีในร่างกาย"); t("Body_now", "The air here", "อากาศตรงนี้"); t("Body_place", "Place: %1", "ที่: %1"); t("Body_hot", "(hot spot)", "(จุดเข้มข้น)")
t("Body_cap", "Highest endurance: %1{pc}", "เพดาน endurance: %1{pc}"); t("Body_help", "Two points take one percent off the highest endurance. It goes down in the colony.", "2 แต้ม ลดเพดาน endurance 1{pc} ค่านี้จะลดลงเมื่ออยู่ใน colony")
t("Body_full", "Full: only half of your endurance is left. Go back to the colony.", "เต็มแล้ว: endurance เหลือครึ่งเดียว กลับไปพักที่ colony"); t("Body_off", "Radiation is switched off in the sandbox.", "ปิดระบบกัมมันตรังสีไว้ใน sandbox")
t("Table", "How strong it is", "ความแรงของแต่ละที่"); t("Table_mask", "With a mask and filter", "ใส่หน้ากากมีฟิลเตอร์"); t("Table_nomask", "Without", "ไม่ใส่")
t("KindTip", "With a mask: %1. Without: %2.", "ใส่หน้ากาก: %1  ไม่ใส่: %2")
t("Hud_rad", "Radiation %1   now: %2", "กัมมันตรังสี %1   ตอนนี้: %2"); t("Hud_filter", "Filter %1{pc}", "ฟิลเตอร์ %1{pc}"); t("Hud_nomask", "No mask!", "ไม่ได้ใส่หน้ากาก!"); t("Hud_nofilter", "The mask has no filter left!", "หน้ากากไม่มีฟิลเตอร์แล้ว!")
t("Hud_exit", "Way out: %1 tiles, %2", "จุดถอนตัว: %1 ช่อง ทาง%2"); t("Hud_atexit", "Way out: right-click to return to the colony", "ถึงจุดถอนตัวแล้ว: คลิกขวาเพื่อกลับ colony")
t("Hud_over", "TIME IS UP! Reach a way out: %1", "หมดเวลาแล้ว! รีบไปจุดถอนตัว: %1"); t("TimeUp", "time is up", "หมดเวลา")
for i, (a, b) in enumerate([("north", "เหนือ"), ("north-east", "ตะวันออกเฉียงเหนือ"), ("east", "ตะวันออก"), ("south-east", "ตะวันออกเฉียงใต้"), ("south", "ใต้"), ("south-west", "ตะวันตกเฉียงใต้"), ("west", "ตะวันตก"), ("north-west", "ตะวันตกเฉียงเหนือ")], 1): t(f"Dir_{i}", a, b)
for i, (a, b) in enumerate([("Nothing to find", "ไม่มีของ"), ("Little to find", "ของน้อย"), ("Loot as usual", "ของปกติ"), ("Plenty to find", "ของเยอะ")]): t(f"Loot_{i}", a, b)
t("CardCars", "Vehicles: %1", "รถ %1 คัน"); t("CardExits", "%1 ways out", "จุดถอนตัว %1"); t("CardAnywhere", "leave anywhere", "กลับได้ทุกที่")
t("ToExit", "Way out: %1 tiles away", "ต้องไปจุดถอนตัว อีก %1 ช่อง"); t("GoExitTip", "Return to the colony|Only at a way out (green on the map).", "กลับ colony|กดได้เมื่ออยู่ที่จุดถอนตัว (สีเขียวบนแผนที่)")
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
t("ModeArea", "Place of the area", "ตำแหน่งพื้นที่"); t("ModeColony", "Colony", "ตั้ง colony"); t("PickArea", "Click the map: centre of the area", "คลิกแผนที่: จุดกลางพื้นที่"); t("PickColony", "Click the map: centre of the colony", "คลิกแผนที่: จุดกลาง colony")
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
t("Dbg_Open", "Open the admin page", "เปิดหน้าแอดมิน"); t("Dbg_Rad", "My radiation: %1", "ตั้งรังสีของฉัน: %1"); t("Dbg_Dump", "Write everything to the server log", "เขียนสถานะทั้งหมดลง log ของเซิร์ฟเวอร์"); t("Dbg_Icon", "Icon back to its first place", "ย้ายไอคอนกลับที่เดิม")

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
# 0.5.0: cancel, the gate, stories, bunker, burns, teleport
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
t("Msg_burnsoon", "Your skin burns. You need a protective suit here.", "ผิวเริ่มแสบ ที่นี่ต้องใส่ชุดป้องกัน"); t("Msg_burn", "The air burns your skin!", "อากาศที่นี่กัดผิวจนไหม้!"); t("Msg_burnbad", "Your burns get worse and worse. Get out of here!", "แผลไหม้หนักขึ้นเรื่อยๆ รีบออกไปจากที่นี่!")
t("Hud_skin", "No protective suit: your skin burns here", "ไม่มีชุดป้องกัน: ผิวจะไหม้เมื่ออยู่ที่นี่"); t("Body_skin", "Skin: no suit, burns so far: %1", "ผิว: ไม่มีชุดป้องกัน แผลไหม้แล้ว %1 แผล")
t("ModeTp", "Teleport", "เทเลพอร์ต"); t("PickTp", "Click the map: go there at once", "คลิกแผนที่: ไปที่นั่นทันที"); t("Tp_go", "Go", "ไป"); t("Tp_exit", "%1: way out %2", "%1: จุดถอนตัว %2"); t("Tp_floor", "%1: floor B%2", "%1: ชั้น B%2"); t("Tp_help", "For admins. No loading screen, no protection.", "สำหรับแอดมิน ไม่มีหน้าโหลดและไม่มีช่วงอมตะ")
t("Tp_point", "%1, %2", "%1, %2"); t("Dbg_Tp", "Teleport: %1", "เทเลพอร์ต: %1"); t("Dbg_TpMore", "Teleport to ...", "เทเลพอร์ตไปที่อื่น ...")

SB = [("Enabled", "boolean", True, None, "Mod on", "เปิดใช้ม็อด", "Off: nobody can travel.", "ปิด: เดินทางไม่ได้"),
      ("LoadTimeoutMinutes", "integer", 5, (1, 30), "Loading: give up after (min)", "โหลดไม่สำเร็จ ให้พากลับใน (นาที)", "The player is put back where the trip began.", "ผู้เล่นถูกพากลับจุดที่เดินทางมา"),
      ("IdleTimeoutMinutes", "integer", 10, (1, 60), "Ready but nobody presses (min)", "พร้อมแล้วแต่ไม่กด (นาที)", "The player goes back to the colony and the seat is free.", "ผู้เล่นกลับ colony และคืนที่ว่าง"),
      ("ProtectSeconds", "integer", 10, (0, 60), "Protection after the loading screen (s)", "อมตะและล่องหนหลังหน้าโหลด (วินาที)", "Starts when the player presses. Attacking ends it.", "เริ่มนับเมื่อผู้เล่นกด ถ้าโจมตีจะหมดทันที"),
      ("TravelFromColonyOnly", "boolean", True, None, "Travel only from the colony", "เดินทางได้จาก colony เท่านั้น", "Has effect once an admin has set the colony. Admins may always travel.", "มีผลเมื่อแอดมินตั้ง colony แล้ว แอดมินเดินทางได้จากทุกที่"),
      ("ZombiesPerSecond", "integer", 20, (1, 100), "Zombies made in a second", "สร้างซอมบี้ต่อวินาที", "Lower it when the server stutters.", "ลดลงถ้าเซิร์ฟเวอร์กระตุก"),
      ("OvertimeMinutes", "integer", 5, (0, 30), "Extra minutes after the time is up", "เวลาเพิ่มหลังหมดเวลา (นาที)", "For the people still inside, with severe radiation. Then they are brought back. 0: brought back at once.", "ให้คนที่ยังอยู่ข้างในหนีไปจุดถอนตัว ระหว่างนั้นรังสีรุนแรง แล้วจึงพากลับ 0 = พากลับทันที"),
      ("Radiation", "boolean", True, None, "Radiation", "กัมมันตรังสี", "Off: no radiation, filters are not used up.", "ปิด: ไม่มีรังสี และฟิลเตอร์ไม่หมด"),
      ("RadiationOutside", "boolean", True, None, "Radiation everywhere outside the colony", "มีรังสีทุกที่นอก colony", "Starts once an admin has set the colony. Off: only on trips.", "มีผลเมื่อแอดมินตั้ง colony แล้ว ปิด: มีเฉพาะตอนเดินทางไปพื้นที่"),
      ("RadiationPercent", "integer", 100, (10, 500), "Speed of radiation (100 = normal)", "ความเร็วที่รังสีเพิ่ม (100 = ปกติ)", "Light +1 in 2 min, dense +1 in 30 s, severe +1 in 5 s at 100.", "ที่ 100: บางเบา +1 ทุก 2 นาที หนาแน่น +1 ทุก 30 วิ รุนแรง +1 ทุก 5 วิ"),
      ("RecoverSeconds", "integer", 30, (1, 600), "Recovery in the colony: seconds for one point", "ฟื้นตัวใน colony: กี่วินาทีต่อ 1 แต้ม", "At 30, from 100 to 0 takes 50 minutes.", "ที่ 30 วิ จาก 100 ถึง 0 ใช้เวลา 50 นาที"),
      ("Burns", "boolean", True, None, "Burns without a protective suit", "แผลไหม้เมื่อไม่ใส่ชุดป้องกัน", "Where the radiation is dense or severe. More and deeper wounds with time.", "ในที่ที่รังสีหนาแน่นหรือรุนแรง แผลเพิ่มและหนักขึ้นตามเวลา"),
      ("BurnMinutes", "integer", 3, (1, 60), "First burn after (min)", "เริ่มไหม้หลังผ่านไป (นาที)", "In dense radiation; half of it in severe. The next ones come faster.", "เมื่ออยู่ในรังสีหนาแน่น ถ้ารุนแรงจะเร็วเป็นสองเท่า แผลต่อไปจะมาเร็วขึ้น"),
      ("FilterMinutes", "integer", 30, (1, 600), "A gas mask filter lasts (min)", "ฟิลเตอร์หน้ากากใช้ได้นาน (นาที)", "In dense radiation. Twice as long in light, half in severe. Respirators and homemade masks last less.", "เมื่ออยู่ในรังสีหนาแน่น บางเบานานเป็นสองเท่า รุนแรงเหลือครึ่งเดียว หน้ากากครึ่งหน้าและแบบทำเองใช้ได้สั้นกว่า"),
      ("DarkSky", "boolean", True, None, "Dark sky", "ท้องฟ้ามืดตลอดเวลา", "Day like evening, night black.", "กลางวันเหมือนตอนเย็น กลางคืนมืดสนิท"),
      ("DayDarkness", "integer", 55, (0, 100), "How dark the day is", "กลางวันมืดแค่ไหน", "0 = a normal day, 100 = as black as the night.", "0 = สว่างปกติ, 100 = มืดเท่ากลางคืน"),
      ("AreaLoot", "boolean", True, None, "Fill containers when an area opens", "เติมของในตู้เมื่อเปิดพื้นที่", "Off: containers stay as the game has them.", "ปิด: ตู้เป็นไปตามเกมปกติ"),
      ("ContainersPerSecond", "integer", 60, (4, 400), "Containers filled in a second", "เติมตู้ต่อวินาที", "Lower it when the server stutters.", "ลดลงถ้าเซิร์ฟเวอร์กระตุก"),
      ("AreaCars", "boolean", True, None, "Vehicles in areas", "มีรถในพื้นที่", "Only vehicles made for an area are ever taken away.", "ม็อดจะลบเฉพาะรถที่สร้างให้พื้นที่เท่านั้น"),
      ("Missions", "boolean", True, None, "Missions", "ระบบภารกิจ", "A board of missions with rewards.", "กระดานงานพร้อมรางวัล"),
      ("MissionHours", "integer", 12, (1, 168), "New board every (real hours)", "เปลี่ยนงานทุกกี่ชั่วโมงจริง", "Missions already taken stay.", "งานที่รับไปแล้วไม่หาย"),
      ("MissionOffers", "integer", 6, (1, 20), "Missions on the board", "จำนวนงานบนกระดาน", "Easy, medium and hard ones mixed.", "ผสมระดับง่าย ปานกลาง ยาก"),
      ("MissionsActive", "integer", 3, (1, 6), "Missions a player may have at once", "รับงานพร้อมกันได้กี่งาน", "Finished ones count until the reward is taken.", "งานที่เสร็จแล้วยังนับจนกว่าจะรับรางวัล"),
      ("MissionReward1", "string", "Base.TinnedBeans 2/Base.AlcoholBandage 2/Base.RespiratorFilters 1", None, "Reward: easy", "รางวัลงานระดับง่าย", "Item type and how many, with / between: Base.TinnedBeans 2/Base.GasmaskFilter 1. Items of other mods work too.", "ชื่อไอเทมกับจำนวน คั่นด้วย / เช่น Base.TinnedBeans 2/Base.GasmaskFilter 1 ใช้ไอเทมจากม็อดอื่นได้"),
      ("MissionReward2", "string", "Base.GasmaskFilter 1/Base.Disinfectant 1/Base.CannedChili 2/Base.Bullets9mmBox 1", None, "Reward: medium", "รางวัลงานระดับปานกลาง", "Item type and how many, with / between: Base.TinnedBeans 2/Base.GasmaskFilter 1. Items of other mods work too.", "ชื่อไอเทมกับจำนวน คั่นด้วย / เช่น Base.TinnedBeans 2/Base.GasmaskFilter 1 ใช้ไอเทมจากม็อดอื่นได้"),
      ("MissionReward3", "string", "Base.GasmaskFilter 2/Base.Antibiotics 1/Base.FirstAidKit 1/Base.Bullets9mmBox 2/Base.ShotgunShellsBox 2", None, "Reward: hard", "รางวัลงานระดับยาก", "Item type and how many, with / between: Base.TinnedBeans 2/Base.GasmaskFilter 1. Items of other mods work too.", "ชื่อไอเทมกับจำนวน คั่นด้วย / เช่น Base.TinnedBeans 2/Base.GasmaskFilter 1 ใช้ไอเทมจากม็อดอื่นได้"),
      ("MissionWanted1", "string", "Base.TinnedSoup 4/Base.CannedCorn 4/Base.Soap2 2/Base.Battery 4/Base.Thread 3/Base.Matches 3", None, "Wanted things: easy", "ของที่ต้องหามาส่ง ระดับง่าย", "The board picks one of them. Item type and how many, with / between.", "กระดานจะสุ่มมา 1 อย่าง ใส่ชื่อไอเทมกับจำนวน คั่นด้วย /"),
      ("MissionWanted2", "string", "Base.Disinfectant 3/Base.ElectricWire 4/Base.DuctTape 2/Base.NailsBox 1/Base.ScrapMetal 8/Base.WaterPurificationTablets 1", None, "Wanted things: medium", "ของที่ต้องหามาส่ง ระดับปานกลาง", "The board picks one of them. Item type and how many, with / between.", "กระดานจะสุ่มมา 1 อย่าง ใส่ชื่อไอเทมกับจำนวน คั่นด้วย /"),
      ("MissionWanted3", "string", "Base.Antibiotics 3/Base.CarBattery1 1/Base.PropaneTank 1/Base.BlowTorch 2", None, "Wanted things: hard", "ของที่ต้องหามาส่ง ระดับยาก", "The board picks one of them. Item type and how many, with / between.", "กระดานจะสุ่มมา 1 อย่าง ใส่ชื่อไอเทมกับจำนวน คั่นด้วย /")]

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
