#!/usr/bin/env python3
"""HARMONIE - Event Nor Eated: every text (EN / TH) + the sandbox options.

python3 mods/HARMONIE_EventNorEated/tools/texts_evt.py
  -> 42/media/lua/shared/Translate/{EN,TH}/IG_UI.json
  -> 42/media/lua/shared/Translate/{EN,TH}/ItemName.json   (items + 72 trees)
  -> 42/media/lua/shared/Translate/{EN,TH}/Sandbox.json
  -> 42/media/sandbox-options.txt
Rules: every %N the Lua passes is in the text; no bare percent sign anywhere
(the game Java-formats translations). A new event: add its keys and its
sandbox options here (SANDBOX keeps the event's own block together).
"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(os.path.dirname(HERE), '42', 'media')
NS = 'HARMONIE_EVT'
PAGE = 'HARMONIE_EVT'

T = {
 # window frame
 "IGUI_EVT_Title": ("Event", "อีเวนต์"),
 "IGUI_EVT_ModName": ("HARMONIE - Event Nor Eated", "HARMONIE - Event Nor Eated"),
 "IGUI_EVT_Refresh": ("Refresh", "รีเฟรช"),
 "IGUI_EVT_RefreshTip": ("Ask the server again and count what you carry.", "ขอข้อมูลจากเซิร์ฟเวอร์ใหม่ และนับของที่คุณพกอยู่อีกครั้ง"),
 "IGUI_EVT_Tab_goals": ("Decorate", "ตกแต่ง"),
 "IGUI_EVT_Tab_helpers": ("Helpers", "ผู้ร่วมแต่ง"),
 "IGUI_EVT_Tab_guide": ("Guide", "คู่มือ"),
 "IGUI_EVT_Tab_admin": ("Admin", "แอดมิน"),
 "IGUI_EVT_TabTip_goals": ("The object as it looks now and what it still needs. Bring the items here.", "หน้าตาตอนนี้และของที่ยังขาด นำของมาส่งที่นี่"),
 "IGUI_EVT_TabTip_helpers": ("Who brought how much, and the last gifts.", "ใครนำของมาส่งเท่าไร และของที่ส่งล่าสุด"),
 "IGUI_EVT_TabTip_guide": ("How the event works, what each goal needs, which zombies drop what.", "อีเวนต์ทำงานอย่างไร แต่ละเป้าหมายต้องใช้อะไร และซอมบี้ดรอปอะไรบ้าง"),
 "IGUI_EVT_TabTip_admin": ("Admins only: reset, remove, finish a goal, set a count, change the look.", "เฉพาะแอดมิน: รีเซ็ต ลบ จบเป้าหมาย ตั้งจำนวน เปลี่ยนแบบ"),
 # goals tab
 "IGUI_EVT_NoObjectTitle": ("No event object yet", "ยังไม่มีวัตถุอีเวนต์"),
 "IGUI_EVT_NoObject": ("An admin has not placed the event object yet (or it is far away and not known yet: press Refresh). Meanwhile, hunt zombies: they drop the decorations while an event runs.", "แอดมินยังไม่ได้วางวัตถุอีเวนต์ (หรืออยู่ไกลและยังไม่ได้รับข้อมูล ให้กดรีเฟรช) ระหว่างนี้ไปล่าซอมบี้ได้เลย ซอมบี้จะดรอปของประดับระหว่างที่อีเวนต์ทำงานอยู่"),
 "IGUI_EVT_NoObjectAdmin": ("Admin: right-click the ground > Event: place here > the event > its look.", "แอดมิน: คลิกขวาที่พื้น > อีเวนต์: วางที่นี่ > เลือกอีเวนต์ > เลือกแบบ"),
 "IGUI_EVT_NoPicture": ("(no picture)", "(ไม่มีรูป)"),
 "IGUI_EVT_Total": ("All goals: %1 / %2", "รวมทุกเป้าหมาย: %1 / %2"),
 "IGUI_EVT_Complete": ("Complete! Thank you, everyone.", "สำเร็จแล้ว! ขอบคุณทุกคน"),
 "IGUI_EVT_InProgress": ("Still needs help", "ยังต้องการความช่วยเหลือ"),
 "IGUI_EVT_Where": ("At %1, %2 (floor %3)", "ตำแหน่ง %1, %2 (ชั้น %3)"),
 "IGUI_EVT_GoalsTitle": ("Goals: bring these items", "เป้าหมาย: นำของเหล่านี้มาส่ง"),
 "IGUI_EVT_WalkCloser": ("Walk closer to give items (within %1 tiles of it).", "เดินเข้าไปใกล้ก่อนจึงจะส่งของได้ (ไม่เกิน %1 ช่อง)"),
 "IGUI_EVT_State_done": ("Done", "สำเร็จ"),
 "IGUI_EVT_State_open": ("Open", "เปิดรับ"),
 "IGUI_EVT_State_locked": ("Locked", "ล็อก"),
 "IGUI_EVT_StateTip_done": ("This goal is finished: its decoration is on.", "เป้าหมายนี้สำเร็จแล้ว ของประดับถูกติดเรียบร้อย"),
 "IGUI_EVT_StateTip_open": ("Bring the items: every gift counts for everyone.", "นำของมาส่งได้ ทุกชิ้นนับรวมของทุกคน"),
 "IGUI_EVT_LockedTip": ("Opens when \"%1\" is done.", "จะเปิดเมื่อ \"%1\" สำเร็จ"),
 "IGUI_EVT_YouHave": ("You carry %1", "คุณพกอยู่ %1"),
 "IGUI_EVT_KeptTip": ("%1 more are favourites, worn, in your hands or a bag with things inside: never taken.", "มีอีก %1 ชิ้นที่เป็นของโปรด สวมอยู่ ถืออยู่ในมือ หรือเป็นกระเป๋าที่มีของข้างใน จะไม่ถูกนำไปส่ง"),
 "IGUI_EVT_NotEventTip": ("%1 more did not come from an event zombie: they do not count.", "มีอีก %1 ชิ้นที่ไม่ได้มาจากซอมบี้อีเวนต์ จึงไม่นับ"),
 "IGUI_EVT_NoneCarried": ("You carry none of these (inventory and bags). Press Refresh after picking some up.", "คุณไม่มีของชิ้นนี้ (ในตัวและกระเป๋า) หลังเก็บของมาแล้วให้กดรีเฟรช"),
 "IGUI_EVT_Give1": ("Give 1", "ส่ง 1"),
 "IGUI_EVT_Give1Tip": ("Hand one in -- every one counts toward the goal for the whole server.", "ส่งของ 1 ชิ้น -- ทุกชิ้นนับรวมเป้าหมายของทั้งเซิร์ฟเวอร์"),
 "IGUI_EVT_GoalWhy": ("Why: when everyone together brings %1, this decoration goes on the tree and the tree skins that use it unlock for everyone.", "ทำเพื่อ: เมื่อทุกคนรวมกันส่งครบ %1 ชิ้น ของประดับนี้จะขึ้นบนต้นไม้ และสกินต้นไม้ที่ใช้ของชิ้นนี้จะปลดล็อคให้ทุกคน"),
 "IGUI_EVT_GiveAll": ("Give all", "ส่งทั้งหมด"),
 "IGUI_EVT_GiveAllTip": ("Hand in %1 (never more than the goal still needs).", "ส่ง %1 ชิ้น (ไม่เกินจำนวนที่เป้าหมายยังขาด)"),
 # helpers tab
 "IGUI_EVT_HelpersTitle": ("Helpers", "ผู้ร่วมแต่ง"),
 "IGUI_EVT_NoHelpers": ("Nobody has brought anything yet.", "ยังไม่มีใครนำของมาส่ง"),
 "IGUI_EVT_Items": ("%1 items", "%1 ชิ้น"),
 "IGUI_EVT_RecentTitle": ("Last gifts", "ของที่ส่งล่าสุด"),
 "IGUI_EVT_RecentLine": ("%1 gave %2 - %3", "%1 ส่ง %2 ชิ้น - %3"),
 # guide tab
 "IGUI_EVT_GuideTitle": ("How it works", "วิธีการทำงาน"),
 "IGUI_EVT_GuideBody": ("1. An admin places the event object somewhere everyone can reach.\n2. Hunt zombies: while the event runs they sometimes drop its items (chances on the right).\n3. Walk to the object (within %1 tiles), right-click it > open, and give the items on the Decorate tab.\n4. Bring any item, any time, in any order. Each goal reached unlocks the looks that use its item: pick one in the Skins tab, or let it change at random.\n5. Every player's gifts count together; the Helpers tab remembers who helped.\nNothing here can be crafted and nothing is found in the world: only items dropped by event zombies count.", "1. แอดมินวางวัตถุอีเวนต์ไว้ในที่ที่ทุกคนไปถึงได้\n2. ล่าซอมบี้: ระหว่างที่อีเวนต์ทำงาน ซอมบี้จะดรอปของของอีเวนต์เป็นบางครั้ง (ดูโอกาสทางขวา)\n3. เดินไปที่วัตถุ (ไม่เกิน %1 ช่อง) คลิกขวา > เปิด แล้วส่งของในแท็บตกแต่ง\n4. ส่งของชิ้นไหนก่อนก็ได้ ตอนไหนก็ได้ ทุกเป้าหมายที่สำเร็จจะปลดล็อกหน้าตาที่ใช้ของชิ้นนั้น เลือกได้ในแท็บสกิน หรือตั้งให้สุ่มก็ได้\n5. ของที่ทุกคนส่งนับรวมกัน และแท็บผู้ร่วมแต่งจะจำว่าใครช่วยบ้าง\nของในอีเวนต์คราฟต์ไม่ได้และไม่มีเกิดในโลก นับเฉพาะของที่ซอมบี้อีเวนต์ดรอปเท่านั้น"),
 "IGUI_EVT_GoalsAndDrops": ("Goals and zombie drops", "เป้าหมายและของดรอปจากซอมบี้"),
 "IGUI_EVT_GuideGoal": ("%1: %2 items", "%1: %2 ชิ้น"),
 "IGUI_EVT_GuideAfter": ("(after \"%1\")", "(หลัง \"%1\")"),
 "IGUI_EVT_DropsTitle": ("Chance per zombie killed", "โอกาสดรอปต่อซอมบี้ 1 ตัว"),
 "IGUI_EVT_DropsWhenActive": ("Zombies drop these only while an event object is placed and not finished.", "ซอมบี้จะดรอปของเหล่านี้เฉพาะตอนที่มีวัตถุอีเวนต์วางอยู่และยังไม่สำเร็จ"),
 "IGUI_EVT_DropsAlways": ("Zombies drop these all the time (sandbox).", "ซอมบี้ดรอปของเหล่านี้ตลอดเวลา (ตั้งใน Sandbox)"),
 # admin tab
 "IGUI_EVT_AdminList": ("Placed event objects", "วัตถุอีเวนต์ที่วางไว้"),
 "IGUI_EVT_AdminRow": ("%1, %2, %3 - %4 / %5", "%1, %2, %3 - %4 / %5"),
 "IGUI_EVT_AdminPickTip": ("Show this one.", "แสดงอันนี้"),
 "IGUI_EVT_AdminTitle": ("Admin tools", "เครื่องมือแอดมิน"),
 "IGUI_EVT_AdminReset": ("Reset", "รีเซ็ต"),
 "IGUI_EVT_AdminResetTip": ("Every count back to 0 and the bare look (click twice). Can be undone under Bring back.", "ตั้งทุกจำนวนกลับเป็น 0 และกลับเป็นต้นเปล่า (คลิก 2 ครั้ง) ย้อนกลับได้ในช่องกู้คืน"),
 "IGUI_EVT_AdminRemove": ("Remove", "ลบ"),
 "IGUI_EVT_AdminRemoveTip": ("Take the object away (click twice). Can be undone under Bring back.", "เอาวัตถุออก (คลิก 2 ครั้ง) ย้อนกลับได้ในช่องกู้คืน"),
 "IGUI_EVT_AdminConfirm": ("Click again to confirm", "คลิกอีกครั้งเพื่อยืนยัน"),
 "IGUI_EVT_AdminVariant": ("Look", "แบบ"),
 "IGUI_EVT_AdminVariantTip": ("Change the look; the decorations stay.", "เปลี่ยนแบบ โดยของประดับยังอยู่เหมือนเดิม"),
 "IGUI_EVT_AdminGoals": ("Goals", "เป้าหมาย"),
 "IGUI_EVT_AdminSetTip": ("Change the count (testing, or to fix a mistake).", "เปลี่ยนจำนวน (ใช้ทดสอบ หรือแก้ไขเมื่อผิดพลาด)"),
 "IGUI_EVT_AdminFinish": ("Finish", "ทำให้สำเร็จ"),
 "IGUI_EVT_AdminFinishTip": ("Mark this goal done now.", "ทำให้เป้าหมายนี้สำเร็จทันที"),
 "IGUI_EVT_AdminPlaceHint": ("To place another one: right-click the ground > Event: place here. The sandbox decides how many each event may have.", "ถ้าจะวางเพิ่ม: คลิกขวาที่พื้น > อีเวนต์: วางที่นี่ จำนวนสูงสุดของแต่ละอีเวนต์ตั้งได้ใน Sandbox"),
 # 1.5.0: removed objects can come back (EVT_Restore.lua)
 "IGUI_EVT_BinTitle": ("Bring back", "กู้คืน"),
 "IGUI_EVT_BinEmpty": ("Nothing removed. A removed or reset object is kept here (the last 10), with every count and every helper.", "ยังไม่มีอะไรถูกลบ วัตถุที่ถูกลบหรือรีเซ็ตจะเก็บไว้ที่นี่ (10 ครั้งล่าสุด) พร้อมจำนวนและชื่อผู้ร่วมแต่งทุกคน"),
 "IGUI_EVT_BinWhy_removed": ("removed by %1", "%1 ลบ"),
 "IGUI_EVT_BinWhy_reset": ("reset by %1", "%1 รีเซ็ต"),
 "IGUI_EVT_BinWhy_log": ("from the log, read by %1", "จาก log (%1 อ่าน)"),
 "IGUI_EVT_BinRow": ("%1 / %2 items, %3 helpers", "%1 / %2 ชิ้น, ผู้ร่วมแต่ง %3 คน"),
 "IGUI_EVT_BinPlaceTip": ("It stood at %1, %2, %3.", "เคยอยู่ที่ %1, %2, %3"),
 "IGUI_EVT_BinLostTip": ("%1 items have no giver (that part of the log is missing).", "มี %1 ชิ้นที่ไม่รู้ว่าใครส่ง (log ช่วงนั้นหายไป)"),
 "IGUI_EVT_BinBack": ("Put back", "วางกลับที่เดิม"),
 "IGUI_EVT_BinBackTip": ("The same object on the same square, with its counts, helpers and skins. If its place is far away it appears when someone comes near.", "วัตถุเดิม ที่เดิม พร้อมจำนวน ผู้ร่วมแต่ง และสกิน ถ้าอยู่ไกล จะโผล่ขึ้นมาเมื่อมีคนเข้าใกล้"),
 "IGUI_EVT_BinMerge": ("Add to this", "รวมเข้าอันนี้"),
 "IGUI_EVT_BinSure": ("Click again", "คลิกอีกครั้ง"),
 "IGUI_EVT_BinMergeTip": ("Add its counts and helpers to the object chosen above (click twice). For when a new one was already placed.", "เอาจำนวนและผู้ร่วมแต่งไปรวมกับวัตถุที่เลือกด้านบน (คลิก 2 ครั้ง) ใช้เมื่อวางอันใหม่ไปแล้ว"),
 "IGUI_EVT_BinReadLog": ("Read from the server's log", "อ่านจาก log ของเซิร์ฟเวอร์"),
 "IGUI_EVT_BinReadLogTip": ("For an object lost before this version. Put the log lines in Zomboid/Lua/HARMONIE_EVT_Restore.txt on the server first.", "ใช้กับวัตถุที่หายไปก่อนเวอร์ชันนี้ ต้องใส่บรรทัดจาก log ไว้ใน Zomboid/Lua/HARMONIE_EVT_Restore.txt บนเซิร์ฟเวอร์ก่อน"),
 "IGUI_EVT_Restored": ("Brought back: %1 items from %2 helpers.", "กู้คืนแล้ว: %1 ชิ้น จากผู้ร่วมแต่ง %2 คน"),
 "IGUI_EVT_LogRead": ("Found %1 object(s) in the log (%2 lines). Choose what to do with it under Bring back.", "เจอ %1 อันใน log (%2 บรรทัด) เลือกในช่องกู้คืนว่าจะทำอะไร"),
 "IGUI_EVT_Why_noLogFile": ("No file Zomboid/Lua/%1 on the server.", "ไม่มีไฟล์ Zomboid/Lua/%1 บนเซิร์ฟเวอร์"),
 "IGUI_EVT_Why_noLogData": ("The file has nothing to bring back (see the server's console).", "ในไฟล์ไม่มีอะไรให้กู้ (ดูเหตุผลใน console ของเซิร์ฟเวอร์)"),
 "IGUI_EVT_Why_binGone": ("That one is not in the list any more.", "รายการนี้ไม่มีแล้ว"),
 "IGUI_EVT_Why_binNoTarget": ("Choose a standing object of the same event first.", "เลือกวัตถุของอีเวนต์เดียวกันที่ยังตั้งอยู่ก่อน"),
 "IGUI_EVT_Why_binNoPlace": ("Its place is not known. Place a new one and use Add to this.", "ไม่รู้ว่าเคยอยู่ตรงไหน ให้วางอันใหม่แล้วกด รวมเข้าอันนี้"),
 "IGUI_EVT_Why_binMax": ("Another one stands already. Use Add to this, or remove that one first.", "มีอันอื่นตั้งอยู่แล้ว ให้กด รวมเข้าอันนี้ หรือลบอันนั้นก่อน"),
 "IGUI_EVT_AdminFinishAll": ("Finish all", "สำเร็จทั้งหมด"),
 "IGUI_EVT_AdminFinishAllTip": ("Every goal done now: all skins open, all decorations shown (click twice). Zombies then drop no more event items.", "ทำทุกเป้าหมายให้สำเร็จทันที เปิดสกินทุกแบบ และโชว์ของประดับครบ (คลิก 2 ครั้ง) หลังจากนี้ซอมบี้จะไม่ดรอปของอีเวนต์แล้ว"),
 "IGUI_EVT_AdminDone": ("Done.", "เรียบร้อย"),
 # answers
 "IGUI_EVT_Placed": ("%1 placed.", "วาง %1 แล้ว"),
 "IGUI_EVT_Removed": ("The event object was removed.", "ลบวัตถุอีเวนต์แล้ว"),
 "IGUI_EVT_Gave": ("Thank you! %1 given for: %2", "ขอบคุณ! ส่งแล้ว %1 ชิ้น: %2"),
 "IGUI_EVT_GoalDoneAll": ("Goal reached: %1 (last gift by %2)", "เป้าหมายสำเร็จ: %1 (ชิ้นสุดท้ายโดย %2)"),
 "IGUI_EVT_AllDone": ("%1 is complete! Thank you, everyone.", "%1 สำเร็จครบแล้ว! ขอบคุณทุกคน"),
 "IGUI_EVT_Why_notAdmin": ("Admins only.", "เฉพาะแอดมิน"),
 "IGUI_EVT_Why_off": ("Events are switched off (sandbox).", "อีเวนต์ถูกปิดอยู่ (Sandbox)"),
 "IGUI_EVT_Why_noEvent": ("That event object is not there any more.", "ไม่มีวัตถุอีเวนต์นี้แล้ว"),
 "IGUI_EVT_Why_square": ("This square is not free.", "ช่องนี้ไม่ว่าง"),
 "IGUI_EVT_Why_far": ("Too far away.", "อยู่ไกลเกินไป"),
 "IGUI_EVT_Why_max": ("This event already has %1 object(s) placed (sandbox limit).", "อีเวนต์นี้มีวัตถุวางไว้แล้ว %1 อัน (จำนวนสูงสุดใน Sandbox)"),
 "IGUI_EVT_Why_noGoal": ("Unknown goal.", "ไม่พบเป้าหมายนี้"),
 "IGUI_EVT_Why_goalDone": ("That goal is already done.", "เป้าหมายนี้สำเร็จแล้ว"),
 "IGUI_EVT_Why_locked": ("Not yet: \"%1\" comes first.", "ยังไม่ได้ ต้องทำ \"%1\" ให้สำเร็จก่อน"),
 "IGUI_EVT_Why_noObject": ("The object is not loaded here.", "วัตถุยังไม่ถูกโหลดในบริเวณนี้"),
 "IGUI_EVT_Why_noItems": ("You carry none you can give (favourites and worn items are kept).", "คุณไม่มีของที่ส่งได้ (ของโปรดและของที่สวมอยู่จะไม่ถูกนำไปส่ง)"),
 # skins tab
 "IGUI_EVT_Tab_skins": ("Skins", "สกิน"),
 "IGUI_EVT_TabTip_skins": ("Every look of the tree. A finished goal unlocks the looks that use its item; pick one, or let it change at random.", "หน้าตาทุกแบบของต้นไม้ เป้าหมายที่สำเร็จจะปลดล็อกแบบที่ใช้ของชิ้นนั้น เลือกเองหรือให้สุ่มก็ได้"),
 "IGUI_EVT_SkinsTitle": ("Tree skins: %1 / %2 unlocked", "สกินต้นไม้: ปลดล็อกแล้ว %1 / %2"),
 "IGUI_EVT_SkinsHelp": ("Click an unlocked skin to show it on the tree.", "คลิกสกินที่ปลดล็อกแล้วเพื่อให้ต้นไม้แสดงแบบนั้น"),
 "IGUI_EVT_SkinBare": ("Bare tree", "ต้นเปล่า"),
 "IGUI_EVT_SkinNow": ("On the tree now", "ใช้อยู่ตอนนี้"),
 "IGUI_EVT_SkinOpen": ("Unlocked", "ปลดล็อกแล้ว"),
 "IGUI_EVT_SkinLocked": ("Locked", "ยังล็อกอยู่"),
 "IGUI_EVT_SkinNowTip": ("this is what the tree shows now.", "ต้นไม้กำลังแสดงแบบนี้อยู่"),
 "IGUI_EVT_SkinPickTip": ("click to show it on the tree.", "คลิกเพื่อให้ต้นไม้แสดงแบบนี้"),
 "IGUI_EVT_SkinNeeds": ("finish first: %1", "ต้องทำให้สำเร็จก่อน: %1"),
 "IGUI_EVT_SkinSet": ("The tree's skin was changed.", "เปลี่ยนสกินต้นไม้แล้ว"),
 "IGUI_EVT_RandomOnBtn": ("Random: on (every %1 min)", "สุ่ม: เปิด (ทุก %1 นาที)"),
 "IGUI_EVT_RandomOffBtn": ("Random: off", "สุ่ม: ปิด"),
 "IGUI_EVT_RandomTip": ("Turn random skins on / off: the tree shows another unlocked skin every few minutes.", "เปิด/ปิดการสุ่มสกิน: ต้นไม้จะเปลี่ยนเป็นสกินอื่นที่ปลดล็อกแล้วทุกไม่กี่นาที"),
 "IGUI_EVT_RandomOn": ("Random skins on.", "เปิดสุ่มสกินแล้ว"),
 "IGUI_EVT_RandomOff": ("Random skins off.", "ปิดสุ่มสกินแล้ว"),
 "IGUI_EVT_Why_noSkin": ("No such skin for this tree.", "ต้นไม้นี้ไม่มีสกินนี้"),
 "IGUI_EVT_Why_skinLocked": ("That skin is still locked.", "สกินนี้ยังล็อกอยู่"),
 "IGUI_EVT_Why_skinAdmin": ("Only admins may change the skin (sandbox).", "เฉพาะแอดมินที่เปลี่ยนสกินได้ (Sandbox)"),
 "IGUI_EVT_Why_skinWait": ("Wait %1 s before changing the skin again.", "รออีก %1 วินาทีก่อนเปลี่ยนสกินอีกครั้ง"),
 # hub card + admin test (debug menu)
 "IGUI_EVT_Hub_Name": ("Event Nor Eated", "Event Nor Eated"),
 "IGUI_EVT_Hub_Desc": ("Server events for everyone together. Christmas: bring the decorations zombies drop to the tree an admin placed, until it is fully decorated.", "อีเวนต์ที่ทุกคนในเซิร์ฟเวอร์ทำร่วมกัน คริสต์มาส: นำของประดับที่ซอมบี้ดรอปไปส่งที่ต้นไม้ที่แอดมินวางไว้ จนต้นไม้ถูกประดับครบ"),
 "IGUI_EVT_Hub_Want": ("I want to help with the server event", "อยากช่วยอีเวนต์ของเซิร์ฟเวอร์"),
 "IGUI_EVT_Dbg_Open": ("Event: open the window", "อีเวนต์: เปิดหน้าต่าง"),
 # 1.6.0: the admin Gifts tab (EVT_WindowGifts.lua)
 "IGUI_EVT_Tab_gifts": ("Gifts", "แจกของขวัญ"),
 "IGUI_EVT_TabTip_gifts": ("Admins only: give Battered Gift Boxes and Peeking Glasses to everyone or to one player.", "เฉพาะแอดมิน: แจกกล่องของขวัญบู้บี้และแว่นตาแอบดู ให้ทุกคนหรือรายคน"),
 "IGUI_EVT_Dbg_Gifts_GiftBox": ("Event: give gift boxes (everyone / one player)...", "อีเวนต์: แจกกล่องของขวัญ (ทุกคน / รายคน)..."),
 "IGUI_EVT_Dbg_Gifts_PeekGlasses": ("Event: give peeking glasses (everyone / one player)...", "อีเวนต์: แจกแว่นตาแอบดู (ทุกคน / รายคน)..."),
 "IGUI_EVT_Tab_swap": ("Get glasses", "แลกแว่น"),
 "IGUI_EVT_TabTip_swap": ("Trade event items for Peeking Glasses.", "เอาของอีเวนต์มาแลกแว่นตาแอบดู"),
 "IGUI_EVT_SwapTitle": ("Trade event items for Peeking Glasses", "แลกของอีเวนต์เป็นแว่นตาแอบดู"),
 "IGUI_EVT_SwapHint": ("Zombies drop these items during the event. Each line is a trade of its own. One pair looks into %1 gift boxes before you pick.", "ซอมบี้ดรอปของเหล่านี้ช่วงอีเวนต์ แต่ละแถวแลกแยกกัน แว่น 1 อันส่องของในกล่องก่อนเลือกได้ %1 ครั้ง"),
 "IGUI_EVT_SwapHave": ("You have %1 pair(s), %2 look(s)", "มีแว่น %1 อัน ส่องได้ %2 ครั้ง"),
 "IGUI_EVT_SwapCarry": ("you carry %1", "พกอยู่ %1 ชิ้น"),
 "IGUI_EVT_SwapOne": ("Trade once", "แลก 1 ครั้ง"),
 "IGUI_EVT_SwapAll": ("Trade all (%1)", "แลกทั้งหมด (%1)"),
 "IGUI_EVT_SwapTip": ("Takes %1 from your bags, gives %2 pair(s) of glasses.", "ใช้ของในตัว %1 ชิ้น ได้แว่น %2 อัน"),
 "IGUI_EVT_SwapFewTip": ("Needs %1 on you for %2 pair(s) of glasses.", "ต้องพกของ %1 ชิ้น จึงแลกแว่นได้ %2 อัน"),
 "IGUI_EVT_SwapOther": ("(%1 more did not come from an event zombie: they do not count.)", "(อีก %1 ชิ้นไม่ได้มาจากซอมบี้อีเวนต์ จึงไม่นับ)"),
 "IGUI_EVT_SwapDone": ("Traded %1 item(s) for %2 pair(s) of glasses", "แลกของ %1 ชิ้น ได้แว่น %2 อัน"),
 "IGUI_EVT_Why_swapFew": ("Not enough: this trade takes %1.", "ของไม่พอ ต้องใช้ %1 ชิ้น"),
 "IGUI_EVT_Why_noSwap": ("This trade is not open.", "ตอนนี้ไม่เปิดให้แลกรายการนี้"),
 "IGUI_EVT_Tab_mygift": ("Open gifts", "เปิดของขวัญ"),
 "IGUI_EVT_TabTip_mygift": ("Your Battered Gift Boxes: pick one of three, keep what is inside.", "กล่องของขวัญบู้บี้ของคุณ เลือก 1 ใบจาก 3 ใบ แล้วเก็บของข้างในไว้"),
 "IGUI_EVT_MyGiftTitle": ("Battered Gift Box", "กล่องของขวัญบู้บี้"),
 "IGUI_EVT_MyGiftOpen": ("Open a gift box (you have %1)", "เปิดกล่องของขวัญ (มี %1 กล่อง)"),
 "IGUI_EVT_MyGiftOpenTip": ("Three boxes come up; one of them is yours to keep.", "จะมีกล่องมาให้ 3 ใบ เลือกเก็บได้ 1 ใบ"),
 "IGUI_EVT_MyGiftNone": ("You have no gift box yet", "ยังไม่มีกล่องของขวัญ"),
 "IGUI_EVT_MyGiftNoneTip": ("The admins give them out during events.", "แอดมินเป็นผู้แจกตอนมีกิจกรรม"),
 "IGUI_EVT_MyGiftHave": ("You have", "ของที่มี"),
 "IGUI_EVT_MyGiftBoxes": ("%1 to open", "เปิดได้ %1 กล่อง"),
 "IGUI_EVT_MyGiftLooks": ("%1 look(s) left", "ส่องได้อีก %1 ครั้ง"),
 "IGUI_EVT_MyGiftHow": ("Every box also holds a cookie. The Peeking Glasses show what is in a box before you pick: one pair works %1 times. What you win is in Life With Style > Dress.", "ทุกกล่องแถมคุกกี้ 1 ชิ้น แว่นตาแอบดูใช้ส่องของในกล่องก่อนเลือก 1 อันใช้ได้ %1 ครั้ง ของที่ได้อยู่ใน Life With Style > แท็บแต่งตัว"),
 "IGUI_EVT_GiftTitle": ("Give gifts", "แจกของขวัญ"),
 "IGUI_EVT_GiftNoLWS": ("The gift box and the glasses are part of the mod HARMONIE - Life With Style (1.8.0 or newer), which is not running here.", "กล่องของขวัญและแว่นเป็นของม็อด HARMONIE - Life With Style (1.8.0 ขึ้นไป) ซึ่งไม่ได้เปิดอยู่ในเซิร์ฟเวอร์นี้"),
 "IGUI_EVT_GiftWho": ("Players (%1 online, %2 known)", "ผู้เล่น (ออนไลน์ %1 รู้จัก %2)"),
 "IGUI_EVT_GiftHas": ("has: boxes %1, glasses %2", "มีอยู่: กล่อง %1 แว่น %2"),
 "IGUI_EVT_GiftPickTip": ("Pick this player for the button on the right.", "เลือกผู้เล่นนี้ แล้วกดปุ่มแจกรายคนด้านขวา"),
 "IGUI_EVT_GiftOffTip": ("Offline: the gifts wait in the wardrobe until they come back.", "ออฟไลน์: ของจะรออยู่ในตู้เสื้อผ้าจนกว่าจะเข้าเกม"),
 "IGUI_EVT_GiftLoading": ("Asking the server...", "กำลังถามเซิร์ฟเวอร์..."),
 "IGUI_EVT_GiftWhat": ("1. What", "1. แจกอะไร"),
 "IGUI_EVT_GiftWhat_GiftBox": ("pick 1 of 3 boxes", "เลือก 1 จาก 3 ใบ"),
 "IGUI_EVT_GiftWhat_PeekGlasses": ("look before you pick", "แอบดูก่อนเลือก"),
 "IGUI_EVT_GiftHowMany": ("2. How many each", "2. คนละกี่ชิ้น"),
 "IGUI_EVT_GiftAll": ("3. To everyone", "3. แจกทุกคน"),
 "IGUI_EVT_GiftAllBtn": ("%3: %1 each to everyone online (%2)", "แจก%3 คนละ %1 ให้ทุกคนที่ออนไลน์ (%2 คน)"),
 "IGUI_EVT_GiftAllTip": ("%1 x %2 for every player on the server now. Asks for a second click.", "%2 คนละ %1 ให้ทุกคนที่อยู่ในเซิร์ฟเวอร์ตอนนี้ ต้องกดยืนยันอีกครั้ง"),
 "IGUI_EVT_GiftOffBtn": ("%3: %1 each, offline players too (%2)", "แจก%3 คนละ %1 รวมคนออฟไลน์ (%2 คน)"),
 "IGUI_EVT_GiftOffAllTip": ("%1 x %2 for everyone who ever opened the wardrobe here, online or not. Asks for a second click.", "%2 คนละ %1 ให้ทุกคนที่เคยเข้าเซิร์ฟเวอร์นี้ ทั้งออนไลน์และออฟไลน์ ต้องกดยืนยันอีกครั้ง"),
 "IGUI_EVT_GiftSure": ("Sure? Click again", "แน่ใจไหม? กดอีกครั้ง"),
 "IGUI_EVT_GiftOne": ("... or to one player", "... หรือแจกรายคน"),
 "IGUI_EVT_GiftOneBtn": ("%3: give %1 to %2", "แจก%3 %1 ชิ้น ให้ %2"),
 "IGUI_EVT_GiftOneTip": ("To the player picked on the left, right away.", "ให้ผู้เล่นที่เลือกไว้ทางซ้ายทันที"),
 "IGUI_EVT_GiftPickFirst": ("Pick a player on the left first", "เลือกผู้เล่นทางซ้ายก่อน"),
 "IGUI_EVT_GiftDone": ("Gave %1 x %2 to %3", "แจก %2 จำนวน %1 ให้ %3 แล้ว"),
 "IGUI_EVT_GiftPlayers": ("%1 player(s)", "ผู้เล่น %1 คน"),
 "IGUI_EVT_GiftHint": ("They get a line on the screen and find it in this window's Open gifts tab (or Life With Style > Gacha items). The odds are in the sandbox page HARMONIE - Life With Style.", "ผู้รับจะเห็นข้อความบนจอ และของอยู่ที่แท็บเปิดของขวัญในหน้าต่างนี้ (หรือ Life With Style > แท็บไอเท็มกาชา) ปรับโอกาสของในกล่องได้ใน sandbox หน้า HARMONIE - Life With Style"),
 "IGUI_EVT_Dbg_Give": ("Event: give me 5 of every event item (test)", "อีเวนต์: เสกของอีเวนต์ให้ฉันอย่างละ 5 ชิ้น (ทดสอบ)"),
 "IGUI_EVT_Dbg_Place": ("Event: place %1 next to me", "อีเวนต์: วาง%1ข้างตัวฉัน"),
 "IGUI_EVT_TestGiven": ("Test: %1 event items added to your inventory.", "ทดสอบ: เพิ่มของอีเวนต์ %1 ชิ้นเข้ากระเป๋าแล้ว"),
 "IGUI_EVT_TestMode": ("TEST MODE: players cannot see this event (sandbox: Players can see the events).", "โหมดทดสอบ: ผู้เล่นยังมองไม่เห็นอีเวนต์นี้ (Sandbox: ผู้เล่นมองเห็นอีเวนต์)"),
 "IGUI_EVT_TestModeTip": ("Only admins and -debug see the tree's window, the right-clicks, the hub card and the messages; zombies drop nothing. Use the HARMONIE debug menu to test: open the window, get 5 of every item, place a tree.", "เฉพาะแอดมินและ -debug ที่เห็นหน้าต่างของต้นไม้ คลิกขวา การ์ดใน hub และข้อความ ซอมบี้จะไม่ดรอปของ ทดสอบได้จากเมนูดีบัก HARMONIE: เปิดหน้าต่าง รับของอย่างละ 5 ชิ้น วางต้นไม้"),
 # right-clicks
 "ContextMenu_EVT_Open": ("%1: open", "%1: เปิด"),
 "ContextMenu_EVT_Remove": ("%1: remove (admin)", "%1: ลบ (แอดมิน)"),
 "ContextMenu_EVT_RemoveSure": ("Yes, remove it (the admin tab can bring it back)", "ยืนยันลบ (กู้คืนได้ในแท็บแอดมิน)"),
 "ContextMenu_EVT_PlaceFull": ("Already complete", "แบบที่สำเร็จครบแล้ว"),
 "ContextMenu_EVT_Place": ("Event: place here (admin)", "อีเวนต์: วางที่นี่ (แอดมิน)"),
 # the Christmas tree event
 "IGUI_EVT_Xmas_Name": ("Christmas Tree", "ต้นคริสต์มาส"),
 "IGUI_EVT_Xmas_Object": ("The Christmas tree", "ต้นคริสต์มาส"),
 "IGUI_EVT_Xmas_Desc": ("Christmas: the town's tree stands bare. Zombies carry what it needs: garlands for the lights, handmade toys, ornament balls, a Santa hat and a star for the top. Everyone brings them, in any order.", "คริสต์มาส: ต้นไม้ของเมืองยังว่างเปล่า ของที่ต้องใช้อยู่กับซอมบี้ ทั้งไฟประดับ ของเล่นทำมือ ลูกบอลประดับ หมวกซานต้า และดาวบนยอด ทุกคนช่วยกันนำมาส่งได้ตามลำดับที่สะดวก"),
 "IGUI_EVT_Xmas_Var_AHB": ("Tall American Holly", "อเมริกันฮอลลีต้นสูง"),
 "IGUI_EVT_Xmas_Var_CHB": ("Tall Canadian Hemlock", "แคนาเดียนเฮมล็อกต้นสูง"),
 "IGUI_EVT_Xmas_Var_AH": ("American Holly", "อเมริกันฮอลลี"),
 "IGUI_EVT_Xmas_Var_CH": ("Canadian Hemlock", "แคนาเดียนเฮมล็อก"),
 "IGUI_EVT_Xmas_Goal_garland": ("Lights", "ไฟประดับ"),
 "IGUI_EVT_Xmas_Goal_toys": ("Handmade toys", "ของเล่นทำมือ"),
 "IGUI_EVT_Xmas_Goal_balls": ("Ornament balls", "ลูกบอลประดับ"),
 "IGUI_EVT_Xmas_Goal_hat": ("Santa hat on top", "หมวกซานต้าบนยอด"),
 "IGUI_EVT_Xmas_Goal_star": ("Star on top", "ดาวบนยอด"),
 "IGUI_ContainerTitle_Christmas Tree": ("Christmas Tree", "ต้นคริสต์มาส"),
 # the template (switched off; the keys show how)
 "IGUI_EVT_Template_Name": ("Template event", "อีเวนต์ตัวอย่าง"),
 "IGUI_EVT_Template_Object": ("Template object", "วัตถุตัวอย่าง"),
 "IGUI_EVT_Template_Desc": ("A template: copy EVT_Template.lua to make a new event.", "ตัวอย่าง: คัดลอก EVT_Template.lua เพื่อสร้างอีเวนต์ใหม่"),
 "IGUI_EVT_Template_Var_A": ("Look A", "แบบ A"),
 "IGUI_EVT_Template_Goal_pumpkins": ("Pumpkins", "ฟักทอง"),
}

ITEMS = {
 "Garland": ("Garland", "ไฟประดับ"),
 "PresentBoxBeige": ("Present Box (beige)", "กล่องของขวัญ (สีครีม)"),
 "PresentBoxGreen": ("Present Box (green)", "กล่องของขวัญ (สีเขียว)"),
 "PresentBoxBlue": ("Present Box (blue)", "กล่องของขวัญ (สีฟ้า)"),
 "JunkTreeDecorations": ("Box of Handmade Tree Toys", "กล่องของเล่นทำมือสำหรับประดับต้นไม้"),
 "ChristmasToysSet": ("Set of Ornament Balls", "ชุดลูกบอลประดับ"),
 "ChristmasTreeTopper": ("Christmas Tree Topper Star", "ดาวยอดต้นคริสต์มาส"),
}

# sandbox: (key, type, default, min, max, EN name, EN tip, TH name, TH tip)
SANDBOX = [
 ("Enabled", "boolean", True, None, None, "Events on", "Off: no drops, the windows say so, admins cannot place.", "เปิดอีเวนต์", "ปิด: ไม่มีของดรอป หน้าต่างจะแจ้งว่าปิด และแอดมินวางวัตถุไม่ได้"),
 ("OnlyZombieDrops", "boolean", True, None, None, "Only items dropped by event zombies count", "On: a goal takes only the items event zombies dropped (marked when they drop). A Santa hat from a house, a Santa zombie's own hat or an item another mod makes does not count.", "นับเฉพาะของที่ซอมบี้อีเวนต์ดรอป", "เปิด: เป้าหมายรับเฉพาะของที่ซอมบี้อีเวนต์ดรอป (ระบบทำเครื่องหมายไว้ตอนดรอป) หมวกซานต้าจากบ้าน หมวกที่ซอมบี้ซานต้าสวมอยู่ หรือของจากม็อดอื่นจะไม่นับ"),
 ("NoEventItemsInLoot", "boolean", True, None, None, "Event items not in the world loot", "On: every item type an event uses (the vanilla Santa hats too) is taken out of the world's loot tables when the world loads. Off: the game's own loot stays.", "ไม่มีของอีเวนต์เกิดในโลก", "เปิด: ของทุกชนิดที่อีเวนต์ใช้ (รวมหมวกซานต้าของเกม) จะถูกเอาออกจากตารางของที่เกิดในโลกตอนโหลดโลก ปิด: ของที่เกมเกิดเองยังอยู่"),
 ("PlayersChangeSkin", "boolean", True, None, None, "Players may change the skin", "On: anyone who can see the event may pick an unlocked tree skin or turn random skins on / off in its window. Off: admins only.", "ผู้เล่นเปลี่ยนสกินได้", "เปิด: ทุกคนที่เห็นอีเวนต์เลือกสกินต้นไม้ที่ปลดล็อกแล้ว หรือเปิด/ปิดสุ่มสกินในหน้าต่างได้ ปิด: เฉพาะแอดมิน"),
 ("SkinCooldown", "integer", 10, 0, 3600, "Skin change wait (seconds)", "How long one player waits between two skin changes (admins never wait).", "เวลารอเปลี่ยนสกิน (วินาที)", "ผู้เล่นคนเดียวต้องรอกี่วินาทีระหว่างการเปลี่ยนสกินแต่ละครั้ง (แอดมินไม่ต้องรอ)"),
 ("SkinRandomMinutes", "integer", 5, 1, 1440, "Random skin every (real minutes)", "With random skins on, the tree shows another unlocked skin this often.", "สุ่มสกินทุก (นาทีจริง)", "เมื่อเปิดสุ่มสกิน ต้นไม้จะเปลี่ยนเป็นสกินอื่นที่ปลดล็อกแล้วทุกกี่นาที"),
 ("PublicEvent", "boolean", False, None, None, "Players can see the events", "Off (test mode): only admins and -debug see the event objects, windows, hub card and messages, and zombies drop nothing. Tick it when the event starts.", "ผู้เล่นมองเห็นอีเวนต์", "ปิด (โหมดทดสอบ): เฉพาะแอดมินและ -debug เท่านั้นที่เห็นวัตถุอีเวนต์ หน้าต่าง การ์ดใน hub และข้อความ และซอมบี้จะไม่ดรอปของ ให้ติ๊กเมื่อเริ่มอีเวนต์"),
 ("DropsOnlyWhileActive", "boolean", True, None, None, "Drops only while an event runs", "Zombies drop event items only while that event has a placed object that is not finished.", "ดรอปเฉพาะตอนอีเวนต์ทำงาน", "ซอมบี้จะดรอปของอีเวนต์เฉพาะตอนที่มีวัตถุของอีเวนต์นั้นวางอยู่และยังไม่สำเร็จ"),
 ("GiveRange", "integer", 4, 1, 30, "Give range (tiles)", "How close a player must stand to give items.", "ระยะส่งของ (ช่อง)", "ผู้เล่นต้องยืนใกล้แค่ไหนจึงจะส่งของได้"),
 ("PlaceRange", "integer", 3, 1, 50, "Place range (tiles)", "How far from the admin the object may be placed.", "ระยะวางวัตถุ (ช่อง)", "แอดมินวางวัตถุได้ไกลจากตัวเองแค่ไหน"),
 ("MaxPerEvent", "integer", 1, 0, 50, "Objects per event", "How many objects of one event may be placed at once (0 = no limit).", "จำนวนวัตถุต่ออีเวนต์", "วางวัตถุของอีเวนต์เดียวกันได้พร้อมกันกี่อัน (0 = ไม่จำกัด)"),
 # 1.8.0: trades for Peeking Glasses
 ("SwapNeedGarland", "integer", 20, 0, 1000, "Glasses trade: garlands for 1 pair", "How many Garlands one pair of Peeking Glasses costs. 0 = this trade is off.", "แลกแว่น: ไฟประดับต่อ 1 อัน", "ใช้ไฟประดับกี่ชิ้นแลกแว่นตาแอบดู 1 อัน 0 = ปิดรายการนี้"),
 ("SwapNeedToys", "integer", 10, 0, 1000, "Glasses trade: handmade toys for 1 pair", "How many boxes of handmade toys one pair costs. 0 = off.", "แลกแว่น: ของเล่นทำมือต่อ 1 อัน", "ใช้ของเล่นทำมือกี่กล่องแลกแว่น 1 อัน 0 = ปิดรายการนี้"),
 ("SwapNeedBalls", "integer", 5, 0, 1000, "Glasses trade: ornament balls for 1 pair", "How many sets of ornament balls one pair costs. 0 = off.", "แลกแว่น: ลูกบอลประดับต่อ 1 อัน", "ใช้ลูกบอลประดับกี่ชุดแลกแว่น 1 อัน 0 = ปิดรายการนี้"),
 ("SwapNeedHat", "integer", 2, 0, 1000, "Glasses trade: Santa hats for 1 pair", "How many Santa hats (red or green) one pair costs. 0 = off.", "แลกแว่น: หมวกซานตาต่อ 1 อัน", "ใช้หมวกซานตา (แดงหรือเขียว) กี่ใบแลกแว่น 1 อัน 0 = ปิดรายการนี้"),
 ("SwapStarGives", "integer", 10, 0, 100, "Glasses trade: pairs for 1 star", "How many pairs of Peeking Glasses one star gives. 0 = off.", "แลกแว่น: ดาว 1 อันได้กี่อัน", "ดาว 1 อันแลกแว่นได้กี่อัน 0 = ปิดรายการนี้"),
 # Christmas
 ("XmasNeedGarland", "integer", 1000, 1, 10000, "Christmas: garlands for the lights", "How many Garlands the tree needs for its lights.", "คริสต์มาส: จำนวนไฟประดับ", "ต้นไม้ต้องใช้ไฟประดับกี่ชิ้นจึงจะติดไฟ"),
 ("XmasNeedToys", "integer", 500, 1, 10000, "Christmas: handmade toy boxes", "How many boxes of handmade toys for the toys.", "คริสต์มาส: จำนวนกล่องของเล่นทำมือ", "ต้องใช้กล่องของเล่นทำมือกี่กล่องจึงจะติดของเล่น"),
 ("XmasNeedBalls", "integer", 300, 1, 10000, "Christmas: ornament ball sets", "How many sets of ornament balls.", "คริสต์มาส: จำนวนชุดลูกบอลประดับ", "ต้องใช้ชุดลูกบอลประดับกี่ชุด"),
 ("XmasNeedHat", "integer", 150, 1, 10000, "Christmas: Santa hats", "How many Santa hats (red or green) for the top.", "คริสต์มาส: จำนวนหมวกซานต้า", "ต้องใช้หมวกซานต้ากี่ใบ (สีแดงหรือสีเขียว) สำหรับยอดต้น"),
 ("XmasNeedStar", "integer", 7, 1, 10000, "Christmas: topper stars", "How many topper stars.", "คริสต์มาส: จำนวนดาวยอดต้น", "ต้องใช้ดาวยอดต้นกี่ดวง"),
 ("XmasDropGarland", "double", 1.05, 0.0, 100.0, "Christmas: Garland drop chance", "Percent per zombie killed (0.008 = 8 in 100,000 zombies).", "คริสต์มาส: โอกาสดรอปไฟประดับ", "เปอร์เซ็นต์ต่อซอมบี้ 1 ตัว (0.008 = 8 ชิ้นต่อซอมบี้ 100,000 ตัว)"),
 ("XmasDropToys", "double", 0.52, 0.0, 100.0, "Christmas: handmade toys drop chance", "Percent per zombie killed (0.008 = 8 in 100,000 zombies).", "คริสต์มาส: โอกาสดรอปของเล่นทำมือ", "เปอร์เซ็นต์ต่อซอมบี้ 1 ตัว (0.008 = 8 ชิ้นต่อซอมบี้ 100,000 ตัว)"),
 ("XmasDropBalls", "double", 0.31, 0.0, 100.0, "Christmas: ornament balls drop chance", "Percent per zombie killed (0.008 = 8 in 100,000 zombies).", "คริสต์มาส: โอกาสดรอปลูกบอลประดับ", "เปอร์เซ็นต์ต่อซอมบี้ 1 ตัว (0.008 = 8 ชิ้นต่อซอมบี้ 100,000 ตัว)"),
 ("XmasDropHat", "double", 0.16, 0.0, 100.0, "Christmas: Santa hat drop chance", "Percent per zombie killed (0.008 = 8 in 100,000 zombies).", "คริสต์มาส: โอกาสดรอปหมวกซานต้า", "เปอร์เซ็นต์ต่อซอมบี้ 1 ตัว (0.008 = 8 ชิ้นต่อซอมบี้ 100,000 ตัว)"),
 ("XmasDropStar", "double", 0.01, 0.0, 100.0, "Christmas: topper star drop chance", "Percent per zombie killed (0.008 = 8 in 100,000 zombies).", "คริสต์มาส: โอกาสดรอปดาวยอดต้น", "เปอร์เซ็นต์ต่อซอมบี้ 1 ตัว (0.008 = 8 ชิ้นต่อซอมบี้ 100,000 ตัว)"),
]


def tree_names():
    trees = json.load(open(os.path.join(HERE, 'xmas_trees.json')))
    VAR = {'AH': ("American Holly", "อเมริกันฮอลลี"), 'CH': ("Canadian Hemlock", "แคนาเดียนเฮมล็อก")}
    out = {}
    for t in trees:
        en, th = VAR[t['var']]
        if t['big']:
            en, th = "Tall " + en, th + "ต้นสูง"
        de, dt = [], []
        if t['g']:
            de.append("lights"); dt.append("ไฟประดับ")
        if t['orn'] == 'toys':
            de.append("handmade toys"); dt.append("ของเล่นทำมือ")
        if t['orn'] == 'balls':
            de.append("ornament balls"); dt.append("ลูกบอลประดับ")
        if t['top'] == 'hat':
            de.append("a Santa hat"); dt.append("หมวกซานต้า")
        if t['top'] == 'star':
            de.append("a star"); dt.append("ดาว")
        if de:
            en_d = de[0] if len(de) == 1 else ", ".join(de[:-1]) + " and " + de[-1]
            th_d = dt[0] if len(dt) == 1 else " ".join(dt[:-1]) + " และ" + dt[-1]
            en = "%s with %s" % (en, en_d)
            th = "ต้นคริสต์มาส%s ประดับ%s" % (th, th_d)
        else:
            th = "ต้นคริสต์มาส%s" % th
        out[t['name']] = (en, th)
    return out


def check(s):
    import re
    bad = re.sub(r'%\d', '', s)
    assert '%' not in bad, 'bare percent in: ' + s


def main():
    ig = {'EN': {}, 'TH': {}}
    for k, (en, th) in T.items():
        check(en); check(th)
        ig['EN'][k], ig['TH'][k] = en, th
    names = {'EN': {}, 'TH': {}}
    for k, (en, th) in list(ITEMS.items()) + list(tree_names().items()):
        names['EN'][NS + '.' + k], names['TH'][NS + '.' + k] = en, th
    sb = {'EN': {"Sandbox_" + PAGE: "HARMONIE - Event Nor Eated"}, 'TH': {"Sandbox_" + PAGE: "HARMONIE - Event Nor Eated"}}
    opt = ["VERSION = 1,", ""]
    for key, typ, default, lo, hi, en, ten, th, tth in SANDBOX:
        for s in (en, ten, th, tth):
            check(s)
        tr = "EVT_" + key
        sb['EN']["Sandbox_" + tr], sb['TH']["Sandbox_" + tr] = en, th
        sb['EN']["Sandbox_" + tr + "_tooltip"], sb['TH']["Sandbox_" + tr + "_tooltip"] = ten, tth
        lines = ["option %s.%s" % (NS, key), "{", "    type = %s," % typ]
        if typ == 'boolean':
            lines.append("    default = %s," % ('true' if default else 'false'))
        else:
            lines += ["    min = %s," % lo, "    max = %s," % hi, "    default = %s," % default]
        lines += ["    page = %s," % PAGE, "    translation = %s," % tr, "}", ""]
        opt += lines
    for lang in ('EN', 'TH'):
        d = os.path.join(MOD, 'lua', 'shared', 'Translate', lang)
        os.makedirs(d, exist_ok=True)
        for fname, data in (('IG_UI.json', ig[lang]), ('ItemName.json', names[lang]), ('Sandbox.json', sb[lang])):
            json.dump(data, open(os.path.join(d, fname), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    open(os.path.join(MOD, 'sandbox-options.txt'), 'w', encoding='utf-8', newline='\n').write("\n".join(opt))
    print("texts %d, item names %d, sandbox options %d" % (len(T), len(names['EN']), len(SANDBOX)))


if __name__ == '__main__':
    main()
    # ContextMenu_ keys must live in ContextMenu.json (the game picks the
    # table by the key's prefix): mods/split_contextmenu.py moves them there
    import subprocess, sys
    mods = os.path.dirname(os.path.dirname(HERE))
    subprocess.run([sys.executable, os.path.join(mods, 'split_contextmenu.py'), os.path.dirname(HERE)], check=True)
