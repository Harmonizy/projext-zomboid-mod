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
t("Soon", "Comes in phase %1", "มาในเฟส %1")
t("Soon_missions", "Missions given by the colony, with rewards when you return.", "ภารกิจจาก colony พร้อมรางวัลเมื่อกลับมา")
t("Soon_body", "Radiation in your body, your mask and its filter. In this version there is no radiation yet.", "ค่ารังสีในร่างกาย หน้ากาก และฟิลเตอร์ ในเวอร์ชันนี้ยังไม่มีผลของรังสี")
# log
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
     ("search", "5. Search quietly", "5. ค้นหาอย่างเงียบๆ", "Take what you can carry and avoid the zombies. They stand everywhere in the area and do not come in waves.", "เก็บของเท่าที่ถือไหวและหลบซอมบี้ ซอมบี้กระจายอยู่ทั่วพื้นที่ ไม่ได้บุกมาเป็นระลอก"),
     ("home", "6. Return in time", "6. กลับให้ทันเวลา", "Press Return on the Map tab. When the time is up the area closes, its zombies disappear and everybody left inside is brought back.", "กดกลับ colony ในแท็บแผนที่ เมื่อหมดเวลาพื้นที่จะปิด ซอมบี้ของพื้นที่หายไป และคนที่ยังอยู่จะถูกพากลับ")]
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
# messages
t("Msg_adminOk", "Done.", "เรียบร้อย"); t("Msg_home", "Back safely.", "กลับมาแล้ว"); t("Msg_backfail", "The way back took too long; the screen was closed.", "ขากลับโหลดนานเกินไป จึงปิดหน้าโหลดให้")
t("Msg_invited", "Invitation sent to %1.", "ส่งคำเชิญให้ %1 แล้ว"); t("Msg_invite", "%1 invites you to a party (THIS WORLD IS DIE, Party tab)", "%1 เชิญคุณเข้าปาร์ตี้ (THIS WORLD IS DIE แท็บปาร์ตี้)")
t("Msg_joined", "%1 joined your party.", "%1 เข้าปาร์ตี้แล้ว"); t("Msg_kicked", "You were taken out of the party.", "คุณถูกเอาออกจากปาร์ตี้")
t("Msg_silent", "No word from the server for too long; the loading screen was closed.", "เซิร์ฟเวอร์ไม่ตอบนานเกินไป จึงปิดหน้าโหลดให้")
t("Note_open", "Area open: %1 (%2 min)", "เปิดพื้นที่: %1 (%2 นาที)"); t("Note_warn", "%1 closes in %2 min", "%1 จะปิดในอีก %2 นาที"); t("Note_closed", "Area closed: %1", "ปิดพื้นที่แล้ว: %1")
for k, a, b in [
    ("off", "The mod is switched off in the sandbox.", "ม็อดถูกปิดไว้ใน sandbox"), ("closed", "This area is closed.", "พื้นที่นี้ปิดแล้ว"), ("late", "Closing now, too late to travel", "กำลังจะปิด เดินทางไม่ทันแล้ว"),
    ("leader", "Only the leader (%1) can start", "ให้หัวหน้า (%1) เป็นคนกดเดินทาง"), ("offline", "%1 is not online.", "%1 ไม่ได้ออนไลน์"), ("dead", "%1 is dead.", "%1 เสียชีวิตแล้ว"),
    ("away", "%1 is already travelling", "%1 กำลังเดินทางอยู่แล้ว"), ("vehicle", "%1 sits in a vehicle", "%1 อยู่ในรถ ต้องลงก่อน"), ("notcolony", "%1 is not in the colony", "%1 ไม่ได้อยู่ใน colony"),
    ("notready", "%1 is not ready", "%1 ยังไม่กดพร้อม"), ("partybig", "At most %1 in a party here", "ที่นี่รับปาร์ตี้ไม่เกิน %1 คน"), ("full", "Not enough room (%1 free)", "ที่ว่างไม่พอ (เหลือ %1)"),
    ("place", "Choose a place on the map first.", "เลือกจุดบนแผนที่ก่อน"), ("name", "Give it a name first.", "ตั้งชื่อก่อน"), ("many", "At most %1 areas at the same time.", "เปิดพร้อมกันได้ไม่เกิน %1 พื้นที่"),
    ("touch", "It touches \"%1\". Move it or make it smaller.", "ซ้อนกับ \"%1\" ให้ย้ายหรือลดขนาด"), ("touchcolony", "It touches the colony. Move it or make it smaller.", "ซ้อนกับ colony ให้ย้ายหรือลดขนาด"),
    ("manypresets", "At most %1 saved settings. Delete one first.", "เก็บได้ไม่เกิน %1 ชุด ลบของเก่าก่อน"), ("hasparty", "%1 is in a party already.", "%1 มีปาร์ตี้อยู่แล้ว"), ("invite", "This invitation is no longer valid.", "คำเชิญนี้หมดอายุแล้ว"),
    ("notin", "You are not in an area.", "คุณไม่ได้อยู่ในพื้นที่"), ("admin", "Only for admins.", "เฉพาะแอดมิน"), ("unknown", "That did not work (see the server log).", "ทำไม่สำเร็จ (ดู log ของเซิร์ฟเวอร์)")]: t("Why_" + k, a, b)
# admin
t("Presets", "Saved settings", "ชุดที่เซฟไว้"); t("SaveNew", "Save new", "เซฟชุดใหม่"); t("SaveNewTip", "Save as new|Keeps all values, locks, ranges and the place. Every admin sees it.", "เซฟเป็นชุดใหม่|เก็บทุกค่า ตัวล็อก ช่วงสุ่ม และตำแหน่ง แอดมินทุกคนเห็นร่วมกัน")
t("SaveOver", "Overwrite", "เซฟทับ"); t("SaveOverTip", "Save changes|Writes over the chosen one.", "เซฟทับ|เขียนทับชุดที่เลือกอยู่")
t("NoPresets", "Nothing saved yet.", "ยังไม่มีชุดที่เซฟไว้"); t("PresetTip", "Click to load. Saved by %1.", "คลิกเพื่อโหลด เซฟโดย %1")
t("Copy", "Copy", "คัดลอก"); t("Delete", "Delete (press twice)", "ลบ (กดสองครั้ง)"); t("DeleteSure", "Press again to delete", "กดอีกครั้งเพื่อลบ")
t("NoneOpen", "Nothing is open.", "ยังไม่มีพื้นที่เปิดอยู่"); t("OpenLine", "%1 people, zombies %2 (%3)", "คน %1  ซอมบี้ %2 (%3)")
t("OpenLineTip", "People / most people. Zombies made so far (in brackets: loaded now, near players).", "คนตอนนี้ / รับสูงสุด  ซอมบี้ที่สร้างแล้ว (ในวงเล็บ: ตัวที่โหลดอยู่ใกล้ผู้เล่น)"); t("Less10", "-10", "-10"); t("More10", "+10", "+10"); t("CloseArea", "Close", "ปิด"); t("MinTip", "Ten minutes less or more", "ลดหรือเพิ่มเวลา 10 นาที"); t("CloseSure", "Sure?", "แน่ใจ?"); t("CloseAreaTip", "Close now (press twice)|Everybody inside is brought back, its zombies disappear.", "ปิดทันที (กดสองครั้ง)|ทุกคนข้างในถูกพากลับ ซอมบี้ของพื้นที่หายไป")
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
t("NotYet", "Saved, but has no effect in this version yet.", "บันทึกได้ แต่ยังไม่ทำงานในเวอร์ชันนี้")
for k, a, b in [("size", "Shape and size", "รูปทรงและขนาด"), ("time", "Time", "เวลา"), ("people", "People", "ผู้เล่น"), ("zombies", "Zombies", "ซอมบี้"), ("type", "Kind of area", "ประเภทพื้นที่"), ("loot", "Things to find", "ปริมาณของ"), ("cars", "Vehicles", "รถยนต์")]: t("G_" + k, a, b)
for k, n in [("type", 2), ("loot", 3), ("cars", 3)]: t("Phase_" + k, f"not working yet (phase {n})", f"ยังไม่ทำงาน (เฟส {n})"); t("Phase_short_" + k, f"phase {n}", f"เฟส {n}")
F = [("shape", "Shape", "รูปทรง", "Circle or rectangle.", "วงกลมหรือสี่เหลี่ยม"), ("w", "Width", "กว้าง", "In tiles, from edge to edge. Shift: ten steps at once.", "หน่วยเป็นช่อง จากขอบถึงขอบ กด Shift เพื่อเพิ่มทีละ 10 ขั้น"), ("h", "Height", "สูง", "In tiles. A circle uses only the width.", "หน่วยเป็นช่อง วงกลมใช้แค่ความกว้าง"),
     ("minutes", "Open for (min)", "เปิดนาน (นาที)", "Real minutes.", "นาทีจริง"), ("warn", "Warn before (min)", "เตือนก่อนปิด (นาที)", "Everybody is told this long before the end.", "แจ้งทุกคนก่อนหมดเวลา"),
     ("people", "Most people", "รับสูงสุด (คน)", "How many can be in the area at the same time.", "จำนวนคนที่อยู่ในพื้นที่พร้อมกันได้"), ("party", "Biggest party", "ปาร์ตี้สูงสุด (คน)", "A bigger party cannot travel here.", "ปาร์ตี้ที่ใหญ่กว่านี้เดินทางมาไม่ได้"),
     ("zdens", "Density", "ความหนาแน่น", "Zombies on 100 x 100 tiles.", "จำนวนซอมบี้ต่อ 100 x 100 ช่อง"), ("zmax", "At most in all", "รวมสูงสุด", "The whole area never gets more than this at the start.", "ตอนเปิดพื้นที่ จะไม่เกินจำนวนนี้"), ("zhealth", "Health", "เลือด", "100{pc} = as usual.", "100{pc} = ปกติ"),
     ("zsprint", "Sprinters", "ซอมบี้วิ่ง", "How many of them run.", "สัดส่วนตัวที่วิ่ง"), ("zback", "Come back", "เกิดเพิ่มระหว่างรอบ", "New ones appear, out of sight, where they were killed.", "จุดที่ถูกฆ่าไปแล้วจะมีตัวใหม่เกิดนอกสายตา"), ("zbackmin", "Come back after (min)", "เกิดเพิ่มทุก (นาที)", "Only when \"Come back\" is on.", "ใช้เมื่อเปิด \"เกิดเพิ่มระหว่างรอบ\""),
     ("kind", "Kind", "ประเภท", "Decides how strong the radiation is, with and without a mask.", "กำหนดความแรงของรังสีตอนใส่และไม่ใส่หน้ากาก"), ("hot", "Hot spots", "จุดเข้มข้น", "Small places inside that are one step stronger.", "จุดเล็กๆ ในพื้นที่ที่แรงกว่าหนึ่งระดับ"),
     ("loot", "All things", "ของทั้งหมด", "Amount against the normal game.", "ปริมาณเทียบกับเกมปกติ"), ("lfood", "Food", "อาหาร", "Multiplies the amount above.", "คูณกับปริมาณรวม"), ("lmed", "Medicine", "ยา", "Multiplies the amount above.", "คูณกับปริมาณรวม"), ("lweapon", "Weapons", "อาวุธ", "Multiplies the amount above.", "คูณกับปริมาณรวม"), ("lammo", "Ammo", "กระสุน", "Multiplies the amount above.", "คูณกับปริมาณรวม"),
     ("ltool", "Tools", "เครื่องมือ", "Multiplies the amount above.", "คูณกับปริมาณรวม"), ("lwear", "Clothes", "เสื้อผ้า", "Multiplies the amount above.", "คูณกับปริมาณรวม"), ("lother", "Other", "อื่นๆ", "Multiplies the amount above.", "คูณกับปริมาณรวม"),
     ("cars", "Vehicles", "จำนวนรถ", "They disappear with the area.", "หายไปพร้อมพื้นที่"), ("ccond", "Condition", "สภาพรถ", "Average condition.", "สภาพโดยเฉลี่ย"), ("cfuel", "Fuel", "น้ำมัน", "Average fuel.", "น้ำมันโดยเฉลี่ย")]
for k, a, b, c, d in F: t("F_" + k, a, b); t("F_" + k + "_t", c, d)
for k, a, b in [("shape_circle", "Circle", "วงกลม"), ("shape_box", "Rectangle", "สี่เหลี่ยม"), ("zback_off", "No", "ไม่"), ("zback_on", "Yes", "ใช่"), ("kind_normal", "Normal", "ปกติ"), ("kind_contaminated", "Contaminated", "ปนเปื้อน"), ("kind_danger", "High danger", "อันตรายสูง")]: t("Opt_" + k, a, b)
t("Hub_Name", "THIS WORLD IS DIE", "THIS WORLD IS DIE"); t("Hub_Desc", "Open areas, travel, party", "พื้นที่ที่เปิด เดินทาง ปาร์ตี้"); t("Hub_Want", "go out and search", "ออกไปหาของ")
t("Dbg_Open", "Open the admin page", "เปิดหน้าแอดมิน"); t("Dbg_Dump", "Write everything to the server log", "เขียนสถานะทั้งหมดลง log ของเซิร์ฟเวอร์"); t("Dbg_Icon", "Icon back to its first place", "ย้ายไอคอนกลับที่เดิม")

SB = [("Enabled", "boolean", True, None, "Mod on", "เปิดใช้ม็อด", "Off: nobody can travel.", "ปิด: เดินทางไม่ได้"),
      ("LoadTimeoutMinutes", "integer", 5, (1, 30), "Loading: give up after (min)", "โหลดไม่สำเร็จ ให้พากลับใน (นาที)", "The player is put back where the trip began.", "ผู้เล่นถูกพากลับจุดที่เดินทางมา"),
      ("IdleTimeoutMinutes", "integer", 10, (1, 60), "Ready but nobody presses (min)", "พร้อมแล้วแต่ไม่กด (นาที)", "The player goes back to the colony and the seat is free.", "ผู้เล่นกลับ colony และคืนที่ว่าง"),
      ("ProtectSeconds", "integer", 10, (0, 60), "Protection after the loading screen (s)", "อมตะและล่องหนหลังหน้าโหลด (วินาที)", "Starts when the player presses. Attacking ends it.", "เริ่มนับเมื่อผู้เล่นกด ถ้าโจมตีจะหมดทันที"),
      ("TravelFromColonyOnly", "boolean", True, None, "Travel only from the colony", "เดินทางได้จาก colony เท่านั้น", "Has effect once an admin has set the colony. Admins may always travel.", "มีผลเมื่อแอดมินตั้ง colony แล้ว แอดมินเดินทางได้จากทุกที่"),
      ("ZombiesPerSecond", "integer", 20, (1, 100), "Zombies made in a second", "สร้างซอมบี้ต่อวินาที", "Lower it when the server stutters.", "ลดลงถ้าเซิร์ฟเวอร์กระตุก")]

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
o = "VERSION = 1,\n"
for n, ty, d, r, *_ in SB:
    o += f"\noption HARMONIE_TWID.{n}\n{{\n    type = {ty},\n" + (f"    min = {r[0]},\n    max = {r[1]},\n" if r else "") + f"    default = {str(d).lower()},\n    page = HARMONIE_TWID,\n    translation = TWID_{n},\n}}\n"
open(os.path.join(MEDIA, "sandbox-options.txt"), "w").write(o)
print(len(X), "texts,", len(SB), "sandbox options")
