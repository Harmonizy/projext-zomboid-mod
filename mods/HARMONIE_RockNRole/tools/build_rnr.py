#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: writes every generated file of the mod.

    python3 mods/HARMONIE_RockNRole/tools/build_rnr.py

From tools/rnr_data.json (33 professions, 165 abilities) and the texts below:
  42/media/lua/shared/HARMONIE_RNR/RNR_Data.lua
  42/media/lua/shared/Translate/{EN,TH}/IG_UI.json + Sandbox.json
  42/media/lua/shared/Translate/{EN,TH}/ItemName.json + Tooltip.json
  42/media/lua/shared/Translate/{EN,TH}/Moodles.json (tools/rnr_moodles.json)
  42/media/sandbox-options.txt
The pictures come from tools/art_rnr.cjs. A percent sign is written {pc}
(K.T puts it back): a bare one breaks the game's translation.
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, '..', '42', 'media')
DATA = json.load(open(os.path.join(HERE, 'rnr_data.json'), encoding='utf-8'))
PAGE = 'HARMONIE_RNR'
MOODLES = json.load(open(os.path.join(HERE, 'rnr_moodles.json'), encoding='utf-8'))

# key (without IGUI_RNR_): (English, Thai)
T = {
 'Tab_tree': ("Skill tree", "ผังสกิล"),
 'Tab_active': ("Active abilities", "ความสามารถกดใช้"),
 'Tab_char': ("Character", "ตัวละคร"),
 'Tab_guide': ("Guide", "คู่มือ"),
 'Tab_debug': ("Debug", "ดีบัก"),
 'TabTip_tree': ("33 skills, 33 professions.|Raise a level, open an ability.", "33 สกิล 33 อาชีพ|กดอัพเลเวลและเปิดความสามารถที่นี่"),
 'TabTip_active': ("Put opened active abilities into your 4 slots and one ultimate into its own.", "ใส่ความสามารถแบบกดใช้ลงใน 4 ช่อง และ Ultimate 1 อันลงในช่องของมัน"),
 'TabTip_char': ("Every skill of your character with its level and XP.", "ดูทุกสกิลของตัวละคร ทั้งเลเวลและ XP"),
 'TabTip_guide': ("How levels and abilities work.", "วิธีการทำงานของเลเวลและความสามารถ"),
 'TabTip_debug': ("Test tools, admins only.", "เครื่องมือทดสอบ เฉพาะแอดมิน"),
 'Close': ("Close (ESC)", "ปิด (ESC)"),
 'CloseTip': ("Close this window. The ESC key does the same.", "ปิดหน้าต่างนี้ กดปุ่ม ESC ก็ได้"),
 'Refresh': ("Refresh", "รีเฟรช"),
 'RefreshTip': ("Read your levels and XP again.", "อ่านเลเวลและ XP ล่าสุดอีกครั้ง"),
 'Refreshed': ("Refreshed", "รีเฟรชแล้ว"),
 'Wait': ("Waiting for the server...", "กำลังรอข้อมูลจากเซิร์ฟเวอร์..."),

 'LvOf': ("Lv. %1 / 10", "เลเวล %1 / 10"),
 'LvN': ("Lv. %1", "เลเวล %1"),
 'MaxLevel': ("Highest level", "เลเวลสูงสุดแล้ว"),
 'XpOf': ("XP %1 / %2", "XP %1 / %2"),
 'Extra': ("+%1 extra", "เกินมา +%1"),
 'LevelTo': ("Raise to Lv. %1", "อัพเป็นเลเวล %1"),
 'LevelTip': ("%1 goes to level %2.|Extra XP stays and counts for the level after it.", "%1 จะขึ้นเป็นเลเวล %2|XP ที่เกินมายังอยู่ และนับต่อให้เลเวลถัดไป"),
 'LevelTipNo': ("Not yet. Needed:", "ยังอัพไม่ได้ ต้องมี:"),
 'NotHeld': ("Goes up by itself (sandbox)", "ขึ้นเองตามเกม (ตั้งใน sandbox)"),
 'LevelAll': ("Raise all ready (%1)", "อัพทุกสกิลที่พร้อม (%1)"),
 'LevelAllTip': ("One level for every skill whose XP is full.", "อัพให้ทุกสกิลที่ XP เต็ม สกิลละ 1 เลเวล"),
 'CanLevel': ("XP full: press to raise the level", "XP เต็มแล้ว กดอัพเลเวลได้"),
 
 'GainNone': ("No new ability at the next level", "เลเวลถัดไปยังไม่มีความสามารถใหม่"),
 'GainNeeds': ("%1 also needs %2 level %3", "%1 ต้องมี %2 เลเวล %3 ด้วย"),

 'Cond_xp': ("XP %1 / %2", "XP %1 / %2"),
 'Cond_skill': ("%1 level %2 (now %3)", "%1 เลเวล %2 (ตอนนี้ %3)"),
 'Cond_before': ("Open first: %1", "เปิดก่อน: %1"),

 'OpenOf': ("%1 / %2", "%1 / %2"),
 'OpenLabel': ("abilities open", "ความสามารถ"),
 'ReadyN': ("%1 skill(s) ready", "พร้อมอัพ %1 สกิล"),
 'ReadyNone': ("no skill ready", "ยังไม่มีสกิลพร้อมอัพ"),
 'WhoAge': ("%1, %2", "%1 อายุ %2"),
 'FaceReady': ("Gold dot: an ability here can be opened now", "จุดทอง: มีความสามารถที่กดเปิดได้ตอนนี้"),
 'WheelHint': ("Mouse wheel: zoom|Drag: move|Click a point: raise it", "ลูกกลิ้งเมาส์: ซูม|ลาก: เลื่อนภาพ|คลิกจุด: อัพ"),
 'Legend_on': ("Raised / open", "อัพแล้ว / เปิดแล้ว"),
 'Legend_ready': ("Click it now", "กดได้ตอนนี้"),
 'Sent': ("Pressed: %1", "กดแล้ว: %1"),
 'LvDone': ("Raised", "อัพแล้ว"),
 'LvPress': ("XP full: click to raise the skill to this level", "XP เต็มแล้ว คลิกเพื่ออัพเป็นเลเวลนี้"),
 'LvFirst': ("Raise level %1 first", "ต้องอัพเลเวล %1 ก่อน"),
 'LvOpens': ("Leads to: %1", "โยงไปหา: %1"),
 'NodeOpen': ("Click to open it", "คลิกเพื่อเปิด"),
 'ZoomIn': ("Closer (mouse wheel)", "ซูมเข้า (ลูกกลิ้งเมาส์)"),
 'ZoomOut': ("Further away (mouse wheel)", "ซูมออก (ลูกกลิ้งเมาส์)"),
 'ZoomFit': ("The whole wheel", "ดูทั้งวงล้อ"),
 'ZoomAim': ("Go to the chosen profession", "ซูมไปที่อาชีพที่เลือก"),
 'Legend_locked': ("Locked", "ยังล็อก"),
 'State_on': ("Open", "เปิดแล้ว"),
 'State_ready': ("Can be opened", "กดเปิดได้"),
 'State_paused': ("Paused", "หยุดชั่วคราว"),
 'State_locked': ("Locked", "ยังล็อก"),
 'PausedWhy': ("A skill fell below level %1: works again when it is back", "มีสกิลต่ำกว่าเลเวล %1 จะกลับมาใช้ได้เมื่อเลเวลกลับมา"),
 'Open': ("Open", "เปิด"),
 'OpenTip': ("Open this ability for good.", "เปิดความสามารถนี้ถาวร"),
 'ProfLevel': ("Profession level %1", "เลเวลอาชีพ %1"),
 'NextTip': ("Next profession", "อาชีพถัดไป"),
 'PrevTip': ("Previous profession", "อาชีพก่อนหน้า"),
 'PinTip': ("Pin as your goal.|The small icon on the screen then tells what is still missing.", "ปักหมุดเป็นเป้าหมาย|ไอคอนเล็กบนจอจะบอกว่ายังขาดอะไร"),
 'Pinned': ("Goal: %1", "ตั้งเป้าหมาย: %1"),
 'Unpinned': ("Goal removed: %1", "เอาเป้าหมายออก: %1"),
 'NoEffectYet': ("Effect not in the game yet (this version: levels and opening)", "ยังไม่มีผลในเกม (รุ่นนี้มีแค่ระบบเลเวลและการเปิด)"),
 'Type_P': ("Passive", "ติดตัว"),
 'Type_A': ("Active", "กดใช้"),
 'Type_C': ("Crafting", "คราฟต์"),
 'Type_S': ("Support", "ช่วยเหลือ"),
 'Type_U': ("Ultimate", "Ultimate"),
 'Ult': ("Ultimate", "Ultimate"),
 'Fact_cd': ("cooldown %1", "คูลดาวน์ %1"),
 'Fact_dur': ("lasts %1", "นาน %1"),
 'Fact_sec': ("%1 s", "%1 วิ"),
 'Fact_min': ("%1 min", "%1 นาที"),
 
 'Act_UltSlot': ("Ultimate: 1 only", "ช่อง Ultimate: ใส่ได้ 1 อัน"),
 
 'Act_PutUltTip': ("Make %1 your ultimate", "ใช้ %1 เป็น Ultimate"),
 'Act_EmptyUltTip': ("Only an ultimate (level 10 ability) goes in here. Choose it on the left first.", "ใส่ได้เฉพาะ Ultimate (ความสามารถเลเวล 10) เลือกทางซ้ายก่อน"),
 'Why_ultOnly': ("An ultimate goes only into the ultimate slot", "Ultimate ใส่ได้เฉพาะช่อง Ultimate"),
 'Why_ultSlot': ("Only an ultimate goes into this slot", "ช่องนี้ใส่ได้เฉพาะ Ultimate"),
 'Why_ultHeld': ("The ultimate cannot be changed for another %1 s", "ยังเปลี่ยน Ultimate ไม่ได้ อีก %1 วินาที"),
 'Slot_EmptyUlt': ("No ultimate chosen. Click: choose one", "ยังไม่ได้เลือก Ultimate คลิกเพื่อเลือก"),
 'Opt_Ult': ("Use the ultimate", "ใช้ Ultimate"),
 'About_Strength': ("Weapon damage, carry weight, tree cutting. Falls when you do not use it.", "ดาเมจอาวุธ น้ำหนักที่แบกได้ การตัดไม้ ลดลงได้ ถ้าไม่ได้ใช้"),
 'About_Fitness': ("Endurance and how fast it comes back. Falls when you do not train.", "ความอึด และการฟื้นแรง ลดลงได้ ถ้าไม่ได้ฝึก"),

 
 
 'Act_PickTip': ("Click, then choose a slot.", "คลิก แล้วเลือกช่องที่จะใส่"),
 'Act_GoTip': ("Not open yet. Click to see it in the skill tree.", "ยังไม่ได้เปิด คลิกเพื่อดูในผังสกิล"),
 
 'Act_Slots': ("Your 4 slots", "4 ช่องของคุณ"),
 'Act_PutTip': ("Put %1 into slot %2", "ใส่ %1 ลงช่อง %2"),
 'Act_EmptyTip': ("Choose an ability on the left first.", "เลือกความสามารถทางซ้ายก่อน"),
 
 
 'Act_ClearTip': ("Empty this slot. The ability stays open.", "ทำให้ช่องว่าง ความสามารถยังเปิดอยู่เหมือนเดิม"),
 'Act_Rule': ("Slots 1-4 can be changed any time. The ultimate stays in its slot until its cooldown is over.", "ช่อง 1-4 เปลี่ยนได้ตลอด ส่วน Ultimate เปลี่ยนไม่ได้จนกว่าจะหมดคูลดาวน์"),

 'Char_Survived': ("Survived", "รอดมาแล้ว"),
 'Char_Days': ("%1 d %2 h", "%1 วัน %2 ชม."),
 
 
 
 'Char_Best': ("Best professions", "อาชีพที่สูงสุด"),
 'Char_Traits': ("Traits", "Trait"),
 'Char_NoTraits': ("none", "ไม่มี"),
 'Char_Skills': ("All 35 skills", "สกิลทั้งหมด 35 สกิล"),
 'Char_GoTip': ("Show in the skill tree", "ดูในผังสกิล"),
 'Char_SkillTip': ("%1|Began at level %2 (profession and traits). Click: show in the skill tree.", "%1|เริ่มต้นที่เลเวล %2 (จากอาชีพและ Trait) คลิกเพื่อดูในผังสกิล"),

 'Msg_ready': ("%1: XP full, can go to level %2", "%1: XP เต็มแล้ว อัพเป็นเลเวล %2 ได้"),
 'Msg_levelled': ("Level up: %1", "อัพเลเวลแล้ว: %1"),
 'Msg_opened': ("Ability opened: %1", "เปิดความสามารถแล้ว: %1"),
 'Msg_reset': ("New skill system: your levels start again from your profession and traits", "ระบบสกิลใหม่: เลเวลเริ่มใหม่ตามอาชีพและ Trait ของคุณ"),
 'Msg_adminOk': ("Done for %1", "ทำให้ %1 แล้ว"),
 'Msg_adminNo': ("Did not work for %1 (see the log)", "ทำให้ %1 ไม่สำเร็จ (ดูใน log)"),
 'Why_slot': ("There is no such slot", "ไม่มีช่องนี้"),
 'Why_unknown': ("Not found", "ไม่พบรายการนี้"),
 'Why_notActive': ("Only active abilities go into a slot", "ใส่ช่องได้เฉพาะความสามารถแบบกดใช้"),
 'Why_notOpen': ("Open this ability first", "ต้องเปิดความสามารถนี้ก่อน"),
 'Why_paused': ("Paused: a skill is too low", "หยุดชั่วคราว: เลเวลสกิลต่ำเกินไป"),
 'Why_max': ("Already at the highest level", "เลเวลสูงสุดแล้ว"),
 'Why_stale': ("The level changed meanwhile. Look again and press once more", "เลเวลเปลี่ยนไปแล้ว ดูใหม่แล้วกดอีกครั้ง"),
 'Why_xp': ("Not enough XP yet", "XP ยังไม่ครบ"),
 'Why_failed': ("The game did not accept the level (see the log)", "เกมไม่รับเลเวลนี้ (ดูใน log)"),
 'Why_already': ("Already open", "เปิดไปแล้ว"),
 'Why_conds': ("The conditions are not met yet", "เงื่อนไขยังไม่ครบ"),
 'Why_admin': ("Admins only", "เฉพาะแอดมิน"),

 'Float_Title': ("ROCK N ROLE", "ROCK N ROLE"),
 'Float_Ready': ("%1 skill(s) can go up", "มี %1 สกิลที่อัพได้"),
 'Float_None': ("No skill ready yet", "ยังไม่มีสกิลที่อัพได้"),
 'Float_Abil': ("%1 ability(ies) can be opened", "เปิดความสามารถได้ %1 อัน"),
 'Float_Miss': ("%1 +%2 level(s)", "%1 อีก %2 เลเวล"),
 'Float_GoalReady': ("The goal can be opened now", "เป้าหมายกดเปิดได้แล้ว"),
 'Float_GoalDone': ("all five open", "เปิดครบทั้ง 5 แล้ว"),
 'Float_Help': ("Click: open   Drag: move", "คลิก: เปิด   ลาก: ย้ายที่"),

 'Hub_Name': ("ROCK N ROLE", "ROCK N ROLE"),
 'Hub_Desc': ("Raise your skills yourself and open profession abilities.", "กดอัพสกิลเอง และเปิดความสามารถของอาชีพ"),
 'Hub_Want': ("raise my skills", "อัพสกิล"),

 'G_lock': ("Levels wait for you", "เลเวลรอให้คุณกด"),
 'G_lock_t': ("You earn XP as always. When it reaches the number the game asks for, the level does not go up by itself: it waits until you press the button.", "คุณได้ XP ตามปกติ แต่เมื่อถึงจำนวนที่เกมกำหนด เลเวลจะไม่ขึ้นเอง จะรอจนกว่าคุณกดปุ่มอัพ"),
 'G_press': ("Raising a level", "วิธีอัพเลเวล"),
 'G_press_t': ("Every skill is a line with 10 round points, I to X. When the XP is full the line lights up to the next point and the point glows: click it. A level can only be raised after the one before it. The panel on the right has the same button; the Character tab raises every ready skill at once.", "สกิล 1 อย่างคือ 1 เส้น มีจุดกลม 10 จุด (I ถึง X) เมื่อ XP เต็ม เส้นจะสว่างไปถึงจุดถัดไปและจุดนั้นจะเรืองแสง ให้คลิกที่จุด ต้องอัพเลเวลก่อนหน้าก่อนเสมอ แผงทางขวามีปุ่มเดียวกัน และแท็บตัวละครมีปุ่มอัพทุกสกิลที่พร้อม"),
 'G_extra': ("Extra XP is kept", "XP ที่เกินไม่หาย"),
 'G_extra_t': ("XP above the line goes on counting (shown in blue) up to the total of level 10. After you press, it counts for the next level at once.", "XP ที่เกินเส้นยังนับต่อ (ตัวเลขสีฟ้า) ได้สูงสุดเท่ากับยอดรวมของเลเวล 10 พอกดอัพแล้วจะนับให้เลเวลถัดไปทันที"),
 'G_wheel': ("The wheel", "วงล้อสกิล"),
 'G_wheel_t': ("33 lines, one for each skill. Between two lines is a profession that uses both, with its character outside. Its level is the lower one of the two. Mouse wheel: zoom, drag: move.", "มี 33 เส้น เส้นละ 1 สกิล ระหว่างสองเส้นคืออาชีพที่ใช้ทั้งสองสกิล มีรูปตัวละครประจำอาชีพอยู่ด้านนอก เลเวลอาชีพคือเลเวลที่ต่ำกว่าของสองสกิล ลูกกลิ้งเมาส์ใช้ซูม ลากเพื่อเลื่อนภาพ"),
 'G_ability': ("Profession abilities", "ความสามารถของอาชีพ"),
 'G_ability_t': ("Each profession has five, where the two lines meet: a square at level 2, then 5, 6, 8 and 12 corners at levels 4, 6, 8 and 10. Both skills must be that high and the one before must be open. Then click it. It stays open; if a skill falls below, it only pauses. An ability without an effect yet says so on its card.", "แต่ละอาชีพมี 5 อัน อยู่ตรงที่เส้นสองฝั่งโยงมาเจอกัน: สี่เหลี่ยม (เลเวล 2) ห้าเหลี่ยม (4) หกเหลี่ยม (6) แปดเหลี่ยม (8) และสิบสองเหลี่ยม (10) ทั้งสองสกิลต้องถึงเลเวลนั้น และต้องเปิดอันก่อนหน้าก่อน จากนั้นคลิกเพื่อเปิด เปิดแล้วอยู่ถาวร ถ้าสกิลลดต่ำกว่าเกณฑ์จะแค่หยุดชั่วคราว อันที่ยังไม่มีผลในเกมจะบอกไว้บนการ์ด"),
 'G_active': ("Slots and the ultimate", "ช่องความสามารถและ Ultimate"),
 'G_active_t': ("Active and support ones go into 4 slots in their own tab. The fifth ability of every profession (level 10) is its ultimate: strong, pressed, with a long cooldown. It has a slot of its own that takes only one. While it runs or cools down you cannot take it out or put another in.", "แบบกดใช้ต้องใส่ลง 4 ช่องในแท็บของมัน ความสามารถที่ 5 ของทุกอาชีพ (เลเวล 10) คือ Ultimate: แรง กดใช้ และคูลดาวน์นาน มีช่องของตัวเองที่ใส่ได้อันเดียว ระหว่างทำงานหรือติดคูลดาวน์จะถอดหรือเปลี่ยนเป็นอันอื่นไม่ได้"),
 'G_start': ("Starting levels", "เลเวลเริ่มต้น"),
 'G_start_t': ("Levels from your profession and traits count from the beginning. A character made before this system starts again from those levels once.", "เลเวลที่ได้จากอาชีพและ Trait ตอนสร้างตัวละครนับให้ตั้งแต่แรก ตัวละครที่สร้างก่อนมีระบบนี้จะเริ่มใหม่จากเลเวลนั้นหนึ่งครั้ง"),
 'G_passive': ("Strength and Fitness", "Strength และ Fitness"),
 'G_passive_t': ("They stand left and right of the wheel, start at 5 and are raised with the button too. As in the game they can fall again when you do not use them; then the level goes down with them.", "อยู่ซ้ายและขวาของวงล้อ เริ่มที่ 5 และต้องกดอัพเหมือนกัน ถ้าไม่ได้ใช้จะลดลงได้ตามระบบเดิมของเกม เลเวลก็จะลดตาม"),
 'G_icon': ("The small icon", "ไอคอนเล็กบนจอ"),
 'G_icon_t': ("It is always on the screen. The red number says how many skills can go up, a gold dot that an ability can be opened. Drag it anywhere, the place is remembered. Pin a profession to see there what is still missing.", "อยู่บนจอตลอด เลขสีแดงคือจำนวนสกิลที่อัพได้ จุดสีทองคือมีความสามารถที่เปิดได้ ลากไปวางตรงไหนก็ได้ เกมจะจำที่ไว้ ปักหมุดอาชีพแล้วชี้ที่ไอคอนจะเห็นว่ายังขาดอะไร"),
 'G_next': ("After death", "เมื่อตาย"),
 'G_next_t': ("A new character starts with new levels and no opened abilities.", "ตัวละครใหม่เริ่มเลเวลใหม่ และยังไม่มีความสามารถที่เปิดไว้"),

 'Dbg_Title': ("Test tools", "เครื่องมือทดสอบ"),
 'Dbg_Help': ("Choose a player and a skill, then a tool. The server checks the admin again and writes every use into the log.", "เลือกผู้เล่นและสกิล แล้วเลือกเครื่องมือ เซิร์ฟเวอร์ตรวจสิทธิ์แอดมินซ้ำ และเขียน log ทุกครั้งที่ใช้"),
 'Dbg_Player': ("Player:", "ผู้เล่น:"),
 'Dbg_List': ("Player list", "รายชื่อผู้เล่น"),
 'Dbg_ListTip': ("Ask who is online.", "ถามว่าใครออนไลน์อยู่"),
 'Dbg_PickTip': ("Use the tools on this player (also writes a dump into the log).", "ใช้เครื่องมือกับผู้เล่นคนนี้ (เขียนข้อมูลลง log ให้ด้วย)"),
 'Dbg_Now': ("%1: %2 level %3, XP %4", "%1: %2 เลเวล %3, XP %4"),
 'Dbg_Next': ("next level at %1", "เลเวลถัดไปที่ %1"),
 'Dbg_Sandbox': ("Sandbox:", "Sandbox:"),
 'Dbg_Open': ("ROCK N ROLE: test tools", "ROCK N ROLE: เครื่องมือทดสอบ"),
 'Dbg_Fill': ("Fill XP", "เติม XP ให้เต็ม"),
 'Dbg_FillTip': ("Adds XP up to the next level. The level must stay and the red number must appear.", "เติม XP จนถึงเลเวลถัดไป เลเวลต้องไม่ขึ้นเอง และเลขแดงต้องขึ้น"),
 'Dbg_Xp10': ("+10 XP", "+10 XP"),
 'Dbg_Xp10Tip': ("Adds 10 XP to this skill.", "เพิ่ม 10 XP ให้สกิลนี้"),
 'Dbg_Xp500': ("+500 XP", "+500 XP"),
 'Dbg_Xp500Tip': ("Adds 500 XP: also tests extra XP.", "เพิ่ม 500 XP ใช้ทดสอบ XP ส่วนเกินด้วย"),
 'Dbg_Up': ("Level +1", "เลเวล +1"),
 'Dbg_UpTip': ("Sets the level one higher without conditions.", "ตั้งเลเวลขึ้น 1 โดยไม่ดูเงื่อนไข"),
 'Dbg_Down': ("Level -1", "เลเวล -1"),
 'Dbg_DownTip': ("Sets the level one lower. Tests paused abilities.", "ตั้งเลเวลลง 1 ใช้ทดสอบความสามารถที่หยุดชั่วคราว"),
 'Dbg_Lv0': ("Level 0", "เลเวล 0"),
 'Dbg_Lv0Tip': ("Sets this skill to 0.", "ตั้งสกิลนี้เป็น 0"),
 'Dbg_Lv10': ("Level 10", "เลเวล 10"),
 'Dbg_Lv10Tip': ("Sets this skill to 10.", "ตั้งสกิลนี้เป็น 10"),
 'Dbg_FillAll': ("Fill XP of all skills", "เติม XP ทุกสกิล"),
 'Dbg_FillAllTip': ("Every skill reaches its next level line.", "ทุกสกิลมี XP ถึงเลเวลถัดไป"),
 'Dbg_OpenAll': ("Open all abilities", "เปิดความสามารถทั้งหมด"),
 'Dbg_OpenAllTip': ("All 165, without conditions. They stay paused while the skills are too low.", "ทั้ง 165 อันโดยไม่ดูเงื่อนไข ถ้าสกิลยังต่ำจะเป็นสถานะหยุดชั่วคราว"),
 'Dbg_ClearAb': ("Close all abilities", "ปิดความสามารถทั้งหมด"),
 'Dbg_ClearAbTip': ("Closes all abilities and empties the slots.", "ปิดความสามารถทั้งหมดและทำให้ช่องว่าง"),
 'Dbg_Restart': ("Start again", "เริ่มใหม่"),
 'Dbg_RestartTip': ("Back to the levels of the profession and traits, no abilities.", "กลับไปเลเวลตามอาชีพและ Trait และไม่มีความสามารถ"),
 'Dbg_Restore': ("Give back old levels", "คืนเลเวลเดิม"),
 'Dbg_RestoreTip': ("Only for a character that was set back when this mod came.", "ใช้ได้กับตัวละครที่ถูกตั้งใหม่ตอนลงม็อดนี้เท่านั้น"),
 'Dbg_Dump': ("Write state to the log", "เขียนข้อมูลลง log"),
 'Dbg_DumpTip': ("All levels, XP and lines into console.txt.", "เขียนเลเวล XP และเส้นถัดไปทั้งหมดลง console.txt"),
 'Dbg_IconPlace': ("Icon back to its place", "ย้ายไอคอนกลับที่เดิม"),
 'Dbg_IconPlaceTip': ("When the small icon got lost.", "ใช้ตอนหาไอคอนเล็กไม่เจอ"),

 # ---- 1.1.0: abilities that work
 'Pc': ("%1{pc}", "%1{pc}"),
 'Why_emptySlot': ("This slot is empty", "ช่องนี้ยังว่าง"),
 'Why_effectsOff': ("Abilities are switched off on this server", "เซิร์ฟเวอร์นี้ปิดผลของความสามารถไว้"),
 'Why_notNow': ("Not possible right now", "ตอนนี้ยังใช้ไม่ได้"),
 'Why_running': ("It is already running", "กำลังทำงานอยู่แล้ว"),
 'Why_cooldown': ("Ready again in %1 s", "ใช้ได้อีกครั้งใน %1 วินาที"),
 'Why_noPerson': ("That person is not here", "ไม่พบคนนั้น"),
 'Why_far': ("%1 is too far away", "%1 อยู่ไกลเกินไป"),
 'Why_noTraps': ("None of your baited traps is within %1 tiles", "ไม่มีกับดักของคุณที่ใส่เหยื่อแล้วในระยะ %1 ช่อง"),
 'Why_treated': ("Massaged already. Again in %1 game hours", "นวดไปแล้ว ทำได้อีกใน %1 ชั่วโมงในเกม"),
 'Why_notStiff': ("No stiff muscles to massage", "ไม่มีกล้ามเนื้อที่ตึง"),
 'Why_tired': ("Too tired for that", "เหนื่อยเกินไป"),
 'Why_notSurrounded': ("Needs at least %1 zombies close to you", "ต้องมีซอมบี้ประชิดอย่างน้อย %1 ตัว"),
 'Why_noTree': ("No tree within reach", "ไม่มีต้นไม้ในระยะ"),
 'Why_timberStop': ("Not started: no axe, too tired, or you walked away", "ยังไม่ได้ตัด: ไม่มีขวาน เหนื่อยเกินไป หรือเดินออกมา"),
 'Why_herbTime': ("The grinding did not count. Try again", "การบดรอบนี้ไม่นับ ลองใหม่อีกครั้ง"),
 'Why_herbPick': ("Choose an effect first", "เลือกผลของยาก่อน"),
 'Why_mortar': ("Needs a mortar and pestle on you", "ต้องมีครกและสากติดตัว"),
 'Why_herbs': ("Not enough herbs on you", "สมุนไพรที่ติดตัวไม่พอ"),
 'Why_herbItem': ("The remedy could not be made (see the log)", "ทำยาไม่สำเร็จ (ดูใน log)"),

 'Msg_learned': ("New recipes from your abilities: %1", "ได้สูตรใหม่จากความสามารถ %1 สูตร"),
 'Msg_asked': ("Waiting for %1 to agree", "กำลังรอ %1 ตอบรับ"),
 'Msg_saidNo': ("%1 did not agree", "%1 ไม่ตอบรับ"),
 'Msg_extraLog': ("%1 extra log(s)", "ได้ไม้เพิ่ม %1 ท่อน"),
 'Msg_prime': ("Prime timber: build and chop for 3 minutes", "ไม้คัดพิเศษ: สร้างและตัดไม้ได้เต็มที่ 3 นาที"),
 'Msg_live': ("%1 of %2 traps caught something. Animals come out unharmed for 10 minutes", "กับดักจับได้ %1 จาก %2 อัน อีก 10 นาทีเอาสัตว์ออกได้โดยไม่เจ็บ"),
 'Msg_timber': ("Timber line: %1 trees", "แนวโค่นไม้: %1 ต้น"),
 'Msg_timberDone': ("Timber line finished: %1 trees cut", "ตัดครบแล้ว %1 ต้น"),
 'Msg_timberStop': ("Timber line stopped: %1 trees cut", "หยุดตัด ได้ %1 ต้น"),
 'Msg_massageStart': ("Massage: stay close for %1 seconds", "กำลังนวด อยู่ใกล้กันไว้ %1 วินาที"),
 'Msg_massage': ("Massage done: %1 body parts eased", "นวดเสร็จ คลายไป %1 ส่วน"),
 'Msg_massaged': ("%1 massaged you: your muscles feel better", "%1 นวดให้คุณ กล้ามเนื้อคลายตัวแล้ว"),
 'Msg_massageLeft': ("Too far apart: the massage stopped", "อยู่ห่างกันเกินไป การนวดหยุดลง"),
 'Msg_drank': ("The remedy works (strength %1{pc})", "ยาออกฤทธิ์ (ความแรง %1{pc})"),
 'Msg_swingReady': ("Swing now: 10 seconds", "เหวี่ยงได้เลย มีเวลา 10 วินาที"),
 'Msg_swing': ("%1 zombies thrown back", "ซอมบี้ผงะ %1 ตัว"),
 'Msg_escort': ("You keep %1 going for 60 seconds", "คุณช่วยพยุง %1 เป็นเวลา 60 วินาที"),
 'Msg_escortAlone': ("Nobody hurt nearby: you catch your own breath", "ไม่มีคนเจ็บใกล้ๆ คุณค่อยๆ ฟื้นแรงเอง"),
 'Msg_escorted': ("%1 helps you: your strength comes back", "%1 กำลังช่วยพยุงคุณ แรงของคุณค่อยๆ กลับมา"),
 'Msg_stand': ("You stand your ground: 20 seconds", "ยืนหยัด 20 วินาที"),

 'Slot_Me': ("Myself", "ตัวเอง"),
 'Slot_Empty': ("Slot %1 is empty. Click: choose an ability", "ช่อง %1 ว่าง คลิกเพื่อเลือกความสามารถ"),
 'Slot_On': ("Running: %1 s left", "กำลังทำงาน เหลือ %1 วินาที"),
 'Slot_Use': ("Click or press %1 to use it. Drag: move the bar", "คลิกหรือกด %1 เพื่อใช้ ลากเพื่อย้ายแถบ"),
 'Slot_UseClick': ("Click to use it. Drag: move the bar", "คลิกเพื่อใช้ ลากเพื่อย้ายแถบ"),
 'Opt_Slot': ("Use ability slot %1", "ใช้ความสามารถช่อง %1"),
 'Opt_SlotTip': ("Uses the ability in this slot. First set to the number pad.", "ใช้ความสามารถที่ใส่ในช่องนี้ ค่าเริ่มต้นคือปุ่มตัวเลขด้านขวาของคีย์บอร์ด"),
 'Act_Keys': ("Use them from the bar on your screen: click, or press %1. Change the keys in Options > Mods.", "ใช้จากแถบ 5 ช่องบนจอ: คลิก หรือกด %1 เปลี่ยนปุ่มได้ที่ Options > Mods"),
 'Act_BarOff': ("Hide the bar", "ซ่อนแถบบนจอ"),
 'Act_BarOn': ("Show the bar", "แสดงแถบบนจอ"),
 'Act_BarTip': ("The 5 boxes on the screen. The keys work either way.", "กล่อง 5 ช่องบนจอ ถึงซ่อนไว้ก็ยังกดปุ่มใช้ได้"),
 'Act_NoEffect': ("no effect yet", "ยังไม่มีผล"),
 'Ask': ("%1 would like to do this for you: %2", "%1 ขอทำสิ่งนี้ให้คุณ: %2"),
 'Ask_Yes': ("Yes, please", "ตกลง"),
 'Ask_No': ("No (%1)", "ไม่ (%1)"),

 'Way_N': ("north", "ทิศเหนือ"), 'Way_NE': ("north-east", "ทิศตะวันออกเฉียงเหนือ"), 'Way_E': ("east", "ทิศตะวันออก"), 'Way_SE': ("south-east", "ทิศตะวันออกเฉียงใต้"),
 'Way_S': ("south", "ทิศใต้"), 'Way_SW': ("south-west", "ทิศตะวันตกเฉียงใต้"), 'Way_W': ("west", "ทิศตะวันตก"), 'Way_NW': ("north-west", "ทิศตะวันตกเฉียงเหนือ"),
 'An_rabbit': ("Rabbit", "กระต่าย"), 'An_squirrel': ("Squirrel", "กระรอก"), 'An_bird': ("Bird", "นก"), 'An_mouse': ("Mouse", "หนูตัวเล็ก"), 'An_rat': ("Rat", "หนูตัวใหญ่"), 'An_raccoon': ("Raccoon", "แรคคูน"),
 'Tn_sub': ("%1 of your traps within %2 tiles", "กับดักของคุณ %1 อันในระยะ %2 ช่อง"),
 'Tn_animal': ("%1, %2 tiles %3: %4", "%1 ห่าง %2 ช่อง %3: จับ %4 ได้"),
 'Tn_hours': ("caught %1 h ago", "ติดมา %1 ชม."),
 'Tn_wait': ("%1, %2 tiles %3: waiting, bait %4", "%1 ห่าง %2 ช่อง %3: รอสัตว์ เหยื่อคือ %4"),
 'Tn_empty': ("%1, %2 tiles %3: no bait", "%1 ห่าง %2 ช่อง %3: ไม่มีเหยื่อ"),

 'El_earth': ("Earth", "ธาตุดิน"), 'El_earth_t': ("Muscles and pain", "กล้ามเนื้อและอาการปวด"),
 'El_water': ("Water", "ธาตุน้ำ"), 'El_water_t': ("Thirst, hunger and the stomach", "ความหิว ความกระหาย และท้อง"),
 'El_wind': ("Wind", "ธาตุลม"), 'El_wind_t': ("Breath, stress and mood", "ลมหายใจ ความเครียด และอารมณ์"),
 'El_fire': ("Fire", "ธาตุไฟ"), 'El_fire_t': ("Sleep, warmth and colds", "การนอน ความอบอุ่น และหวัด"),
 'Dg_sub': ("Elements of %1", "ตรวจธาตุของ %1"),
 'Dg_foot': ("Hover a line to see what helps. Zombie infection cannot be read this way.", "ชี้ที่แต่ละแถวเพื่อดูว่าอะไรช่วยได้ วิธีนี้ตรวจการติดเชื้อซอมบี้ไม่ได้"),
 'Dg_g0': ("balanced", "ปกติ"), 'Dg_g1': ("a little", "เล็กน้อย"), 'Dg_g2': ("clear", "ชัดเจน"), 'Dg_g3': ("strong", "รุนแรง"),
 'Dg_pain': ("Pain", "อาการปวด"), 'Dg_stiff': ("Stiff muscles", "กล้ามเนื้อตึง"), 'Dg_part': ("%1", "%1"),
 'Dg_thirst': ("Thirst", "กระหายน้ำ"), 'Dg_hunger': ("Hunger", "หิว"), 'Dg_stomach': ("Upset stomach", "ท้องไม่ดี"),
 'Dg_breath': ("Out of breath", "หมดแรง หายใจไม่ทัน"), 'Dg_stress': ("Stress", "เครียด"), 'Dg_mood': ("Low mood", "ซึมเศร้าหรือเบื่อ"),
 'Dg_tired': ("Tiredness", "ง่วง อ่อนล้า"), 'Dg_cold': ("Cold", "เป็นหวัด"), 'Dg_heat': ("Body heat out of balance", "อุณหภูมิร่างกายไม่ปกติ"),
 'Dh_pain': ("Painkillers or a pain remedy (black sage).", "ยาแก้ปวด หรือยาสมุนไพรแก้ปวด (Black Sage)"),
 'Dh_muscle': ("A massage or a muscle remedy (comfrey), and rest.", "นวด หรือยาสมุนไพรคลายกล้ามเนื้อ (Comfrey) และพัก"),
 'Dh_drink': ("Drink water.", "ดื่มน้ำ"), 'Dh_eat': ("Eat something.", "กินอาหาร"),
 'Dh_stomach': ("A stomach remedy (lemon grass), and time.", "ยาสมุนไพรแก้ท้อง (ตะไคร้) และเวลา"),
 'Dh_rest': ("Sit down and rest, or an energy remedy (ginseng).", "นั่งพัก หรือยาสมุนไพรบำรุงแรง (โสม)"),
 'Dh_calm': ("Quiet, a good book, or a calming remedy (chamomile).", "พักเงียบๆ อ่านหนังสือ หรือยาสมุนไพรคลายเครียด (คาโมมายล์)"),
 'Dh_sleep': ("Sleep.", "นอนพัก"), 'Dh_cold': ("Keep warm, rest, or a cold remedy (common mallow).", "ทำตัวให้อุ่น พัก หรือยาสมุนไพรแก้หวัด (Common Mallow)"),
 'Dh_warm': ("Warm clothes, a fire, dry off.", "ใส่เสื้อผ้าอุ่น ผิงไฟ เช็ดตัวให้แห้ง"), 'Dh_cool': ("Shade, water, lighter clothes.", "เข้าร่ม ดื่มน้ำ ใส่เสื้อผ้าบางลง"),

 'Lk_optTree': ("Read the wood: %1", "อ่านเนื้อไม้: %1"), 'Lk_optTrap': ("Inspect the trap: %1", "ตรวจกับดัก: %1"),
 'Lk_optDoor': ("Assess the way in: %1", "ประเมินทางเข้า: %1"), 'Lk_optHerb': ("What is this herb for: %1", "สมุนไพรนี้ใช้ทำอะไร: %1"), 'Lk_optRemedy': ("Read the remedy: %1", "อ่านฉลากยา: %1"),
 'Sp_americanholly': ("American holly", "ต้นฮอลลี่อเมริกัน"), 'Sp_americanlinden': ("American linden", "ต้นลินเดนอเมริกัน"), 'Sp_canadianhemlock': ("Canadian hemlock", "ต้นเฮมล็อกแคนาดา"),
 'Sp_carolinasilverbell': ("Carolina silverbell", "ต้นซิลเวอร์เบลล์"), 'Sp_cockspurhawthorn': ("Cockspur hawthorn", "ต้นฮอว์ธอร์น"), 'Sp_dogwood': ("Dogwood", "ต้นด็อกวูด"),
 'Sp_easternredbud': ("Eastern redbud", "ต้นเรดบัด"), 'Sp_redmaple': ("Red maple", "ต้นเมเปิลแดง"), 'Sp_riverbirch': ("River birch", "ต้นเบิร์ช"), 'Sp_virginiapine': ("Virginia pine", "ต้นสนเวอร์จิเนีย"),
 'Sp_yellowwood': ("Yellowwood", "ต้นเยลโลว์วูด"), 'Sp_other': ("Tree", "ต้นไม้"),
 'Lk_sizeOf': ("%1 (more = more logs)", "%1 (ยิ่งมากยิ่งได้ไม้เยอะ)"),
 'Lk_about': ("about %1", "ประมาณ %1 ครั้ง"),
 
 'Lk_logsOf': ("%1 to %2 (%3 trees)", "%1 ถึง %2 ท่อน (จาก %3 ต้น)"),
 
 
 'Lk_fresh': ("fresh", "สด"), 'Lk_stale': ("no longer fresh: nothing comes", "ไม่สดแล้ว: สัตว์จะไม่มา"), 'Lk_noBait': ("none: nothing comes", "ไม่มี: สัตว์จะไม่มา"),
 'Lk_hours': ("(%1:00 to %2:00)", "(%1:00 ถึง %2:00)"), 'Lk_allDay': ("(all day)", "(ทั้งวัน)"),
 'Lk_chance': ("%1{pc} per hour", "%1{pc} ต่อชั่วโมง"), 'Lk_notHere': ("does not live here", "ไม่มีในพื้นที่นี้"), 'Lk_wants': ("likes %1", "ชอบ %1"),
 
 'Lk_door': ("Door", "ประตู"), 'Lk_window': ("Window", "หน้าต่าง"), 'Lk_locked': ("Locked", "ล็อกอยู่"), 'Lk_unlocked': ("Not locked", "ไม่ได้ล็อก"), 
 'Lk_barHere': ("Barricade on your side", "มีไม้กั้นฝั่งคุณ"), 'Lk_barThere': ("Barricade on the other side", "มีไม้กั้นอีกฝั่ง"), 'Lk_planks': ("%1 plank(s)", "ไม้ %1 แผ่น"), 'Lk_metal': ("metal", "เหล็ก"),
 'Lk_needHammer': ("Tool: crowbar or claw hammer", "เครื่องมือ: ชะแลงหรือค้อนหงอน"), 'Lk_needTorch': ("Tool: blow torch", "เครื่องมือ: หัวพ่นไฟเชื่อม"),
 'Lk_perTry': ("opens %1{pc} of the tries", "เปิดได้ %1{pc} ต่อการงัดหนึ่งครั้ง"),
 'Lk_usable': ("still usable", "ยังใช้ได้"), 'Lk_rotten': ("rotten: useless", "เน่าแล้ว ใช้ไม่ได้"),
 'Lk_herbNeed': ("%1 of them and a mortar make one remedy", "ใช้ %1 ชิ้นกับครกทำยาได้ 1 ขวด"),
 

 'Fx_pain': ("Pain", "แก้ปวด"), 'Fx_pain_t': ("Less pain, works on like a painkiller", "ลดความปวดและออกฤทธิ์ต่อเหมือนยาแก้ปวด"),
 'Fx_muscle': ("Muscles", "คลายกล้ามเนื้อ"), 'Fx_muscle_t': ("30{pc} off every stiff muscle", "กล้ามเนื้อที่ตึงดีขึ้น 30{pc}"),
 'Fx_cold': ("Cold", "แก้หวัด"), 'Fx_cold_t': ("A cold gets much weaker", "อาการหวัดเบาลงมาก"),
 'Fx_stomach': ("Stomach", "แก้ท้อง"), 'Fx_stomach_t': ("Less food sickness", "ลดอาการป่วยจากอาหาร"),
 'Fx_energy': ("Energy", "บำรุงแรง"), 'Fx_energy_t': ("Endurance back, a little less tired", "ฟื้น Endurance และง่วงน้อยลงเล็กน้อย"),
 'Fx_calm': ("Calm", "คลายเครียด"), 'Fx_calm_t': ("Less stress, panic and sadness", "ลดความเครียด ตื่นตระหนก และเศร้า"),
 'Hb_Title': ("Herb table", "โต๊ะสมุนไพร"), 'Hb_Open': ("Open the herb table", "เปิดโต๊ะสมุนไพร"), 'Hb_OpenTip': ("Grind herbs into a remedy", "บดสมุนไพรเป็นยา"),
 'Hb_Pick1': ("Choose what the remedy should do", "เลือกผลของยา 1 อย่าง"), 'Hb_Pick3': ("Choose up to 3 effects", "เลือกผลของยาได้สูงสุด 3 อย่าง"),
 'Hb_Max': ("Not more than %1 effects", "เลือกได้ไม่เกิน %1 อย่าง"), 'Hb_Uses': ("Uses %1 of: %2", "ใช้ %1 ชิ้น: %2"),
 'Hb_Mortar': ("Mortar and pestle ready (kept)", "มีครกและสากแล้ว (ไม่หายไป)"), 'Hb_RefreshTip': ("Look for herbs on you again", "หาสมุนไพรที่ติดตัวอีกครั้ง"),
 'Hb_For': ("For:", "ปรุงให้:"), 'Hb_Anyone': ("anyone", "ใครก็ได้"), 'Hb_ForTip': ("25{pc} stronger for this person, half as strong for others", "คนนี้ได้ผลแรงขึ้น 25{pc} คนอื่นได้ผลครึ่งเดียว"),
 'Hb_Rename': ("Name it", "ตั้งชื่อ"), 'Hb_RenameTip': ("Name of this remedy", "ชื่อยาขวดนี้"), 'Hb_Name': ("Remedy: %1", "ยาสมุนไพร: %1"),
 'Hb_Start': ("Grind", "เริ่มบด"), 'Hb_StartTip': ("Five strokes. The closer to the middle of the green, the stronger the remedy", "ตำ 5 ครั้ง ยิ่งตรงกลางแถบเขียว ยายิ่งแรง"),
 'Hb_Game': ("Strike when the line is in the green", "ตำตอนเส้นอยู่ในแถบเขียว"), 'Hb_GameTip': ("Click or press Space, five times", "คลิกหรือกด Space ทั้งหมด 5 ครั้ง"),
 'Hb_Perfect': ("Perfect!", "เป๊ะ!"), 'Hb_Hit': ("Good", "ดี"), 'Hb_Miss': ("Missed", "พลาด"), 'Hb_Wait': ("Straining the remedy...", "กำลังกรองยา..."),
 'Hb_NoAnswer': ("No answer from the server. Look in your bag before you try again", "เซิร์ฟเวอร์ยังไม่ตอบ ตรวจในกระเป๋าก่อนทำใหม่"),
 'Hb_Done': ("Remedy made: %1", "ปรุงยาสำเร็จ: %1"), 'Hb_w_poor': ("weak", "อ่อน"), 'Hb_w_fair': ("fair", "พอใช้"), 'Hb_w_good': ("good", "ดี"), 'Hb_w_fine': ("excellent", "ยอดเยี่ยม"),
 'Hb_Drink': ("It is in your bag. Drink it with a right-click. The same effect again within 2 game hours helps only a quarter.", "ยาอยู่ในกระเป๋าแล้ว คลิกขวาเพื่อดื่ม ถ้าดื่มผลเดิมซ้ำภายใน 2 ชั่วโมงในเกม จะได้ผลแค่ 1 ใน 4"),
 'Hb_Again': ("Make another", "ปรุงอีก"),

 'G_use': ("Using abilities", "วิธีใช้ความสามารถ"),
 'G_use_t': ("Passive ones work by themselves. Some open with a right-click on the thing itself (tree, trap, door, herb, blade, wound, animal, food, leather, water). Pressed ones go into your 4 slots: click the box on the screen or press its key. The number is the time until it is ready again, a gold frame means it is running. If it is done to another player, that player is asked first.", "แบบติดตัวทำงานเอง บางอันใช้โดยคลิกขวาที่ของชิ้นนั้น (ต้นไม้ กับดัก ประตู สมุนไพร มีดดาบ แผลของคน สัตว์ อาหาร เครื่องหนัง น้ำ) แบบกดใช้ให้ใส่ลง 4 ช่อง แล้วคลิกกล่องบนจอหรือกดปุ่มของช่องนั้น ตัวเลขคือเวลาที่ต้องรอ กรอบทองคือกำลังทำงาน ถ้าทำกับผู้เล่นคนอื่น เขาจะถูกถามก่อนเสมอ"),
 'G_lines': ("Lines and marks", "บรรทัดบนจอและจุดบนแผนที่"),
 'G_lines_t': ("Some passive ones write a short line on the screen, only while there is something to say: a zombie behind you, the rounds in your magazines, how far your steps are heard. Drag the gold bar on their left to move them; the active tab has a button to hide them. The Courier and the Scout draw on your own map: the way you came, zombies you saw, a delivery.", "ความสามารถติดตัวบางอันจะขึ้นบรรทัดสั้นๆ บนจอเฉพาะตอนที่มีเรื่องต้องบอก เช่น มีซอมบี้ข้างหลัง กระสุนที่เหลือในแม็กกาซีน เสียงฝีเท้าดังไปไกลแค่ไหน ลากแถบทองทางซ้ายเพื่อย้ายที่ และซ่อนได้ด้วยปุ่มในแท็บกดใช้ พลส่งสารกับหน่วยสอดแนมจะวาดบนแผนที่ของคุณเอง: ทางที่เดินมา ซอมบี้ที่เห็น และจุดส่งของ"),
 'G_caps': ("Buffs and limits", "บัฟและเพดาน"),
 'G_caps_t': ("A buff that runs stands with the game's own moodles, with the picture of its ability: point at it for what it does and how long it lasts. The bonuses of all your abilities add up, but only to the limits below. The game's own traits are not counted.", "บัฟที่กำลังทำงานจะอยู่ในแถว moodle ของเกม ใช้รูปของความสามารถนั้น ชี้เพื่อดูว่าได้อะไรและเหลือเวลาเท่าไร โบนัสจากทุกความสามารถรวมกันได้ แต่ไม่เกินเพดานด้านล่าง ไม่นับ trait เดิมของเกม"),
 'Cap_Endurance': ("Endurance saved", "ประหยัด Endurance"), 'Cap_WorkTime': ("Time saved: reload, draw", "ลดเวลา: บรรจุ หยิบอาวุธ"), 'Cap_Damage': ("Extra damage", "ดาเมจเพิ่ม"), 'Cap_Yield': ("Extra meat and finds", "เนื้อและของป่าเพิ่ม"),
 'Cap_ultOn': ("Ultimates add on top", "Ultimate บวกเกินได้"), 'Cap_ultOff': ("Ultimates stop there too", "Ultimate ก็หยุดที่เพดาน"),
 'G_works': ("What works now", "ตอนนี้อันไหนใช้ได้แล้ว"),
 'G_works_t': ("%1 professions have all five abilities working: their faces are below. The others can be opened but do nothing in the game yet, and their cards say so.", "ตอนนี้ %1 อาชีพใช้ได้ครบทั้งห้าความสามารถ ดูหน้าตัวละครด้านล่าง อาชีพอื่นกดเปิดได้แต่ยังไม่มีผลในเกม และจะบอกไว้บนการ์ดของมัน"),
 'Dbg_Cooldowns': ("Reset cooldowns", "ล้างเวลารอ"), 'Dbg_CooldownsTip': ("All abilities of this player are ready again, the massage too.", "ทุกความสามารถของผู้เล่นนี้ใช้ได้ทันที รวมถึงการนวด"),
 'Dbg_Herbs': ("Give herbs", "แจกสมุนไพร"), 'Dbg_HerbsTip': ("A mortar and 4 of each herb of the herb table.", "ครกและสมุนไพรทุกชนิดของโต๊ะสมุนไพรอย่างละ 4"),
 'Dbg_Job': ("Try: %1", "ลอง: %1"), 'Dbg_JobTip': ("Both skills to 10, all five abilities open, the pressed ones in the slots.", "ตั้งสองสกิลเป็น 10 เปิดครบ 5 ความสามารถ และใส่แบบกดใช้ลงช่องให้"),
 'Dbg_BarPlace': ("Bar back to its place", "ย้ายแถบ 4 ช่องกลับที่เดิม"), 'Dbg_BarPlaceTip': ("When the 4 boxes got lost.", "ใช้ตอนหาแถบ 4 ช่องไม่เจอ"),
 # ---- 1.3.0: security guard, assault, gunner, paramedic, courier, scout, assassin, blade instructor
 'Act_HudOff': ("Hide the lines", "ซ่อนบรรทัดบอกข้อมูล"),
 'Act_HudOn': ("Show the lines", "แสดงบรรทัดบอกข้อมูล"),
 'Act_HudTip': ("Short lines from your abilities on the screen: a zombie behind you, rounds, noise ... Drag the gold bar on their left to move them.", "บรรทัดสั้นๆ จากความสามารถบนจอ เช่น ซอมบี้ข้างหลัง กระสุนที่เหลือ เสียงฝีเท้า ลากแถบสีทองด้านซ้ายเพื่อย้ายที่"),
 'Hud_behind': ("Behind you! %1 tiles", "ข้างหลัง! %1 ช่อง"),
 'Hud_mags': ("Magazines: %1", "แม็กกาซีน: %1"),
 'Hud_noMags': ("No magazine for this gun on you", "ไม่มีแม็กกาซีนของปืนนี้ติดตัว"),
 'Hud_gun': ("%1  %2 rounds  condition %3{pc}", "%1  กระสุน %2  สภาพ %3{pc}"),
 'Hud_gunReady': ("Ready", "พร้อมยิง"), 'Hud_empty': ("Empty", "กระสุนหมด"), 'Hud_jammed': ("Jammed", "ปืนขัดลำ"),
 'Hud_noise': ("Steps heard %1 tiles away", "เสียงฝีเท้าดังไป %1 ช่อง"),
 'Hud_seen': ("It is after you", "มันเห็นคุณแล้ว"),
 'Hud_unseen': ("It has not noticed you", "มันยังไม่เห็นคุณ"),
 'Hud_back': ("Its back is turned, not noticed", "มันหันหลังอยู่ ยังไม่เห็นคุณ"),
 'Hud_bleed': ("Bleeding wounds: %1", "แผลเลือดออก %1 จุด"),
 'Hud_rhythm': ("Rhythm: %1{pc} effort saved", "จังหวะวิ่ง: ประหยัดแรง %1{pc}"),
 'Hud_dance': ("Dance: +%1{pc} damage, less effort", "ระบำดาบ: ดาเมจ +%1{pc} และเหนื่อยน้อยลง"),
 'Hud_chain': ("Silent kills left: %1", "กำจัดเงียบได้อีก %1 ตัว"),
 'Hud_deal': ("Delivery: %1 tiles, %2 left", "ส่งของ: อีก %1 ช่อง เหลือเวลา %2"),
 'Map_recon': ("%1 zombies seen, %2", "เห็นซอมบี้ %1 ตัว เมื่อ %2"),
 'Map_min': ("%1 game min ago", "%1 นาทีในเกมก่อน"), 'Map_hour': ("%1 game h ago", "%1 ชั่วโมงในเกมก่อน"),
 'Map_deal': ("Delivery", "จุดส่งของ"),
 'Td_help': ("Click or press Space while the light is in the green part", "คลิกหรือกด Space ตอนที่เส้นอยู่ในช่องสีเขียว"),
 'Td_miss': ("Hit: it falls without a sound. Miss: it turns on you", "ตรง: ล้มเงียบๆ พลาด: มันหันมาหาคุณ"),
 'Pick_edge': ("Edge", "คมดาบ"), 'Pick_edge_t': ("20{pc} more blade damage, 30{pc} more effort, 2 minutes", "ดาเมจอาวุธมีคม +20{pc} แต่เหนื่อยเพิ่ม 30{pc} นาน 2 นาที"),
 'Pick_flow': ("Flow", "ลื่นไหล"), 'Pick_flow_t': ("25{pc} less effort, a little thirstier, 2 minutes", "เหนื่อยน้อยลง 25{pc} แต่กระหายน้ำขึ้นเล็กน้อย นาน 2 นาที"),
 'Pick_guard': ("Guard", "ตั้งการ์ด"), 'Pick_guard_t': ("Blade hits stagger 20{pc} more often, 10{pc} more effort, 2 minutes", "ฟันแล้วซอมบี้ผงะบ่อยขึ้น 20{pc} แต่เหนื่อยเพิ่ม 10{pc} นาน 2 นาที"),
 'Es_sub': ("Wounds of %1", "แผลของ %1"), 'Es_health': ("Health", "เลือด"), 'Es_wound': ("%1", "%1"),
 'Es_bound': ("bandaged", "พันแผลแล้ว"), 'Es_g1': ("bleeds a little", "เลือดซึม"), 'Es_g2': ("bleeds: bandage soon", "เลือดออก ควรรีบพัน"), 'Es_g3': ("bleeds badly: bandage first", "เลือดออกมาก พันก่อนเลย"),
 'Es_none': ("Nothing bleeds", "ไม่มีแผลเลือดออก"),
 'Es_tip': ("A bandage on this part stops it", "พันแผลที่จุดนี้เพื่อหยุดเลือด"),
 'Es_foot': ("The worst wound is at the top", "แผลที่ด่วนที่สุดอยู่บนสุด"),
 'Es_opt': ("Check the wounds of %1", "ดูแผลของ %1"), 'Es_optMe': ("Check my wounds", "ดูแผลของตัวเอง"),
 'Es_optTip': ("Which wounds bleed, how badly, and what to bandage first", "แผลไหนเลือดออก หนักแค่ไหน และควรพันจุดไหนก่อน"),
 'Lk_optBlade': ("Look at the blade", "ดูคมดาบ"), 'Lk_long': ("Long blade", "ดาบ (Long Blade)"), 'Lk_short': ("Short blade", "มีด (Short Blade)"),
 
 'Lk_oneIn': ("1 hit in %1", "1 ใน %1 ครั้งที่ฟัน"), 
 'Msg_stance': ("Defensive stance: zombies fall more easily for one minute", "ตั้งรับ: ผลักแล้วซอมบี้ล้มง่ายขึ้น 1 นาที"),
 'Msg_line': ("Hold the line: 15 seconds", "ยืนหยัดรักษาแนว 15 วินาที"),
 'Msg_tactical': ("The fullest magazine goes in: %1 rounds", "ใส่แม็กกาซีนที่กระสุนเยอะที่สุด: %1 นัด"),
 'Msg_breach': ("Go: 12 seconds of faster hands", "ลุย! มือไวขึ้น 12 วินาที"),
 'Msg_deadeye': ("Deadeye: 10 seconds", "สมาธิมือปืน 10 วินาที"),
 'Msg_deadeyeOut': ("Out of breath: Deadeye is over", "หมดแรง สมาธิหลุดแล้ว"),
 'Msg_stabilize': ("The worst bleeding stops for %1 seconds. Bandage it now", "หยุดเลือดแผลที่หนักสุดได้ %1 วินาที รีบพันแผล"),
 'Msg_stabilized': ("%1 holds your wound: bandage it now", "%1 ช่วยกดแผลไว้ให้ รีบพันแผล"),
 'Msg_carry': ("You support %1 for 40 seconds: stay close", "คุณพยุง %1 นาน 40 วินาที อยู่ใกล้กันไว้"),
 'Msg_carrySelf': ("You pull yourself together: 40 seconds", "คุณพยุงตัวเอง 40 วินาที"),
 'Msg_carried': ("%1 supports you: get away together", "%1 พยุงคุณอยู่ รีบหนีไปด้วยกัน"),
 'Msg_golden': ("Golden minute: %1 wounds held for 60 seconds", "นาทีชีวิต: หยุดเลือด %1 แผล นาน 60 วินาที"),
 'Msg_goldenFor': ("%1 gives you a golden minute: get bandaged", "%1 ใช้นาทีชีวิตกับคุณ รีบพันแผล"),
 'Msg_wind': ("Second wind: endurance is back", "แรงฮึด: แรงกลับมาแล้ว"),
 'Msg_deal': ("Delivery: %1 tiles from here, %2 minutes, on foot. See the arrow and the map", "ส่งของ: ห่างไป %1 ช่อง มีเวลา %2 นาที ไปด้วยเท้า ดูลูกศรและแผนที่"),
 'Msg_dealDone': ("Delivered in time: +%1 XP Sprinting and Lightfoot", "ส่งทันเวลา: +%1 XP วิ่งเร็วและย่องเบา"),
 'Msg_dealLate': ("Too late: the delivery is off", "ไม่ทันเวลา งานส่งของยกเลิก"),
 'Msg_dealCar': ("Deliveries are on foot: this one is off", "ต้องไปด้วยเท้า งานนี้ยกเลิก"),
 'Msg_recon': ("%1 zombies marked on your map", "ปักซอมบี้ %1 ตัวบนแผนที่ของคุณ"),
 'Msg_ghost': ("Ghost route: 60 seconds. Zombies that lost you: %1", "เส้นทางเงา 60 วินาที ซอมบี้เลิกตามแล้ว %1 ตัว"),
 'Msg_ghostRun': ("You ran: ghost route is over", "คุณวิ่ง เส้นทางเงาจบแล้ว"),
 'Msg_ghostHit': ("You attacked: ghost route is over", "คุณโจมตี เส้นทางเงาจบแล้ว"),
 'Msg_takedown': ("Silent takedown", "กำจัดเงียบสำเร็จ"),
 'Msg_takedownMiss': ("Missed: it noticed you", "พลาด มันรู้ตัวแล้ว"),
 'Msg_chain': ("Chain execution: %1 silent kills in 15 seconds", "ต่อเนื่องไร้เสียง: กำจัดเงียบได้ %1 ตัวใน 15 วินาที"),
 'Msg_stance_edge': ("Stance: Edge", "ท่า: คมดาบ"), 'Msg_stance_flow': ("Stance: Flow", "ท่า: ลื่นไหล"), 'Msg_stance_guard': ("Stance: Guard", "ท่า: ตั้งการ์ด"),
 'Msg_train': ("Training: %1 players near you learn blades faster for 10 minutes", "เริ่มฝึก: ผู้เล่นใกล้คุณ %1 คนได้ XP มีดและดาบเร็วขึ้น 10 นาที"),
 'Msg_trainAlone': ("Training alone: you learn blades a little faster for 10 minutes", "ฝึกคนเดียว: คุณได้ XP มีดและดาบเร็วขึ้นเล็กน้อย 10 นาที"),
 'Msg_trained': ("%1 trains you: blade XP comes faster while you stay near", "%1 กำลังสอนคุณ อยู่ใกล้ๆ แล้ว XP มีดและดาบจะขึ้นเร็วกว่าเดิม"),
 'Msg_dance': ("Blade dance: keep hitting", "ระบำดาบ: ฟันต่อเนื่องไว้"),
 'Why_noGun': ("Hold a gun first", "ต้องถือปืนก่อน"),
 'Why_noMagGun': ("This gun has no magazine", "ปืนนี้ไม่ใช้แม็กกาซีน"),
 'Why_noMag': ("No loaded magazine for this gun on you", "ไม่มีแม็กกาซีนที่มีกระสุนของปืนนี้ติดตัว"),
 'Why_magFull': ("The magazine in the gun is already the fullest", "แม็กกาซีนในปืนกระสุนเยอะที่สุดอยู่แล้ว"),
 'Why_noBlood': ("No open wound that bleeds", "ไม่มีแผลเปิดที่เลือดออก"),
 'Why_notHurt': ("%1 is not badly hurt", "%1 ไม่ได้บาดเจ็บหนัก"),
 'Why_notDying': ("Only below %1{pc} health", "ใช้ได้เมื่อเลือดต่ำกว่า %1{pc}"),
 'Why_notTired': ("Only below %1{pc} endurance", "ใช้ได้เมื่อแรงต่ำกว่า %1{pc}"),
 'Why_onFoot': ("On foot only", "ใช้ได้ตอนเดินเท้าเท่านั้น"),
 'Why_noPlace': ("No town or road at the right distance. Try somewhere else", "ไม่มีเมืองหรือถนนในระยะที่เหมาะ ลองจากที่อื่น"),
 'Why_seeNone': ("You see no zombie from here", "มองไม่เห็นซอมบี้จากตรงนี้"),
 'Why_running2': ("Stop running first", "หยุดวิ่งก่อน"),
 'Why_noShortBlade': ("Hold a knife first (short blade)", "ต้องถือมีดก่อน (Short Blade)"),
 'Why_noBlade': ("Hold a knife or a sword first", "ต้องถือมีดหรือดาบก่อน"),
 'Why_noBack': ("Stand right behind a zombie, facing it", "ต้องยืนประชิดหลังซอมบี้และหันหน้าไปหามัน"),
 'Why_sawYou': ("It has noticed you already", "มันรู้ตัวแล้ว"),
 'Why_pick': ("Choose a stance", "เลือกท่าก่อน"),
 # ---- 1.4.0: pictures instead of words, nature and food
 'Type_P_t': ("Works by itself while both skills are high enough.", "ทำงานเองตราบที่สกิลทั้งสองยังถึงเลเวล"),
 'Type_A_t': ("Put it in a slot, then press its key.", "ใส่ลงช่องแล้วกดปุ่มของช่องนั้น"),
 'Type_C_t': ("Used with a right-click on the thing, or in its own window.", "ใช้โดยคลิกขวาที่ของชิ้นนั้น หรือเปิดหน้าต่างของมัน"),
 'Type_S_t': ("Put it in a slot, then press its key.", "ใส่ลงช่องแล้วกดปุ่มของช่องนั้น"),
 'Type_U_t': ("Has a slot of its own. It cannot be changed while it is waiting.", "มีช่องของตัวเอง เปลี่ยนไม่ได้ขณะติดคูลดาวน์"),
 'OpenWindow': ("Open its window", "เปิดหน้าต่าง"), 'OpenWindowTip': ("Click: opens the window of this ability", "คลิก: เปิดหน้าต่างของความสามารถนี้"),
 'ToSlot': ("Put in a slot", "ใส่ลงช่อง"), 'ToSlotTip': ("Choose a slot for it", "ไปเลือกช่องให้มัน"),
 'GainTip': ("The next level counts for these", "เลเวลถัดไปนับให้ความสามารถเหล่านี้"),
 'RefreshTip2': ("Look again", "ดูใหม่อีกครั้ง"),
 'Act_None': ("Nothing open yet. Open abilities in the skill tree.", "ยังไม่ได้เปิดความสามารถ ไปเปิดในแท็บ Skill Tree"),
 'Zp_press': ("Pressed", "กดใช้"), 'Zp_press_t': ("Open abilities that go into a slot. Click one, then a slot on the right.", "ความสามารถที่เปิดแล้วและต้องใส่ช่อง คลิกหนึ่งอันแล้วคลิกช่องทางขวา"),
 'Zp_always': ("Always on", "ทำงานเอง"), 'Zp_always_t': ("Open and working by themselves. Those with the tool sign have a window: click.", "เปิดแล้วและทำงานเอง อันที่มีรูปเครื่องมือคลิกเพื่อเปิดหน้าต่างได้"),
 'Zp_open': ("Can be opened", "เปิดได้แล้ว"), 'Zp_open_t': ("Both skills are high enough. Click to open it in the skill tree.", "สกิลทั้งสองถึงแล้ว คลิกเพื่อไปเปิดในแท็บ Skill Tree"),
 'Zp_later': ("Later", "ยังล็อค"), 'Zp_later_t': ("Point at one to see what it needs.", "ชี้เพื่อดูว่าต้องการอะไร"),
 'Z_switches': ("Switches", "ปุ่มเปิดปิด"), 'Z_how': ("How", "วิธีใส่"), 'Z_topics': ("Topics", "หัวข้อ"), 'Z_facts': ("Found out", "สิ่งที่พบ"),
 'How_pick': ("Pick", "เลือก"), 'How_pick_t': ("Click an ability on the left.", "คลิกความสามารถทางซ้าย"),
 'How_put': ("Slot", "ใส่ช่อง"), 'How_put_t': ("Click a slot with a gold frame.", "คลิกช่องที่มีกรอบทอง"),
 'How_use': ("Use", "ใช้"), 'How_use_t': ("Press the key written under the slot, also with this window closed.", "กดปุ่มที่เขียนใต้ช่อง ใช้ได้ตอนปิดหน้าต่างนี้แล้ว"),
 'Char_Skills_t': ("Click a glowing skill to raise it, any other to see it in the skill tree.", "คลิกสกิลที่เรืองแสงเพื่ออัพ คลิกสกิลอื่นเพื่อไปดูในแท็บ Skill Tree"),
 'Zd_skill': ("This skill", "สกิลนี้"), 'Zd_char': ("This character", "ตัวละครนี้"), 'Zd_jobs': ("Try a profession", "ลองอาชีพ"),
 # the work window
 'Z_make': ("Make", "ทำ"), 'Z_work': ("Work on", "ทำกับ"), 'Z_needs': ("Needs", "ต้องใช้"),
 'Bn_carcass': ("Dead animal beside you", "ซากสัตว์ข้างตัว"), 'Bn_none_item': ("Nothing on you can be worked on.", "ไม่มีของติดตัวที่ทำได้"), 'Bn_none_body': ("No fresh dead animal beside you.", "ไม่มีซากสัตว์สดอยู่ข้างตัว"),
 'Bn_have': ("You have %1 of %2", "มี %1 จาก %2"), 'Bn_uses': ("Counted in uses", "นับเป็นครั้งที่ใช้"), 'Bn_tool': ("You have it. It is not used up.", "มีแล้ว และไม่หายไป"), 'Bn_noTool': ("You do not have it with you.", "ไม่มีติดตัว"),
 'Bn_nothing': ("Nothing to work on", "ไม่มีอะไรให้ทำ"), 'Bn_start': ("Stand still until the bar is full", "ยืนนิ่งจนแถบเต็ม"), 'Bn_stop': ("Stop", "หยุด"), 'Bn_moved': ("Stopped: you moved. Nothing was used.", "หยุดแล้วเพราะคุณขยับ ของยังอยู่ครบ"),
 'Need_strips': ("Leather strips", "แถบหนัง"), 'Need_thread': ("Thread", "ด้าย"), 'Need_needle': ("Needle", "เข็ม"), 'Need_knife': ("A sharp knife", "มีดคม"), 'Need_dung': ("Dung", "มูลสัตว์"), 'Need_sack': ("Empty sandbag", "ถุงทรายเปล่า"),
 'Need_fillet': ("Fish fillet", "เนื้อปลาแล่"), 'Need_salt': ("Salt", "เกลือ"), 'Need_charcoal': ("Charcoal", "ถ่าน"), 'Need_vinegar': ("Vinegar", "น้ำส้มสายชู"), 'Need_jar': ("Empty jar", "โหลเปล่า"), 'Need_lid': ("Jar lid", "ฝาโหล"),
 'Need_hammer': ("A hammer or a hammer stone", "ค้อนหรือหินทุบ"), 'Need_flint': ("Flint nodule", "ก้อนหินเหล็กไฟ"), 'Need_flake': ("Stone flake", "สะเก็ดหิน"), 'Need_large': ("Large stone", "หินก้อนใหญ่"), 'Need_stone': ("Stone", "หิน"),
 # right-click entries and cards
 'Co_animal': ("Look", "ดูข้อมูล"), 'Co_dead': ("Look", "ดูข้อมูล"), 'Co_food': ("Look", "ดูข้อมูล"), 'Co_leather': ("Look", "ดูข้อมูล"), 'Co_water': ("Look", "ดูข้อมูล"),
 'Z_animal': ("Animal", "สัตว์"), 'Z_meat': ("Yield", "ผลผลิต"), 'Z_meat_t': ("An estimate for your Butchering level.", "ค่าประมาณตามเลเวล Butchering ของคุณ"), 'Z_genes': ("Genes", "พันธุกรรม"), 'Z_genes_t': ("Full bar = best. Young ones get theirs from both parents.", "แถบเต็มคือดีที่สุด ลูกได้จากพ่อและแม่"),
 'Z_mate': ("Best partner", "คู่ที่ดีที่สุด"), 'Z_nutrition': ("Nutrition", "โภชนาการ"), 'Z_inside': ("Ingredients", "วัตถุดิบ"), 'Z_inside_t': ("What was cooked into it. The number: different kinds.", "ของที่ใส่ลงไป ตัวเลขคือจำนวนชนิด"),
 'Z_keeps': ("Freshness", "ความสด"), 'Z_marks': ("Made by a cook", "ฝีมือพ่อครัว"), 'Z_leather': ("Leather", "หนัง"), 'Z_bag': ("Bag", "กระเป๋า"), 'Z_water': ("Water", "แหล่งน้ำ"),
 'Z_odds': ("Right now", "ตอนนี้"), 'Z_odds_t': ("More than 1 = fish bite better than usual.", "มากกว่า 1 คือปลากินดีกว่าปกติ"), 'Z_fishKinds': ("Fish here", "ปลาที่นี่"),
 'Z_animals': ("Animals", "สัตว์"), 'Z_animals_t': ("Tame animals within 40 tiles, the worst off first. Bar: how well. Click: its card.", "สัตว์เลี้ยงในระยะ 40 ช่อง ตัวที่แย่สุดขึ้นก่อน แถบคือความเป็นอยู่ คลิกเพื่อดูการ์ด"),
 'Z_troughs': ("Troughs", "รางอาหาร"), 'Z_troughs_t': ("Troughs of the animal areas near you. Bar: how full.", "รางในเขตเลี้ยงสัตว์ใกล้ตัว แถบคือความเต็ม"),
 'Z_plants': ("Plants", "พืช"), 'Z_plants_t': ("Plants within 40 tiles: ripe, dry and sick ones first. Bar: health.", "พืชในระยะ 40 ช่อง ต้นที่สุก แห้ง หรือป่วยขึ้นก่อน แถบคือสุขภาพ"),
 'Z_eatFirst': ("Eat first", "กินก่อน"), 'Z_eatFirst_t': ("Days until it is rotten, the soonest first.", "จำนวนวันก่อนเน่า อันที่เน่าก่อนขึ้นก่อน"), 'Z_total': ("All of it", "รวมทั้งหมด"), 'Z_body': ("You", "ร่างกายคุณ"),
 'Ca_kind': ("Kind", "ชนิด"), 'Ca_sex': ("Sex", "เพศ"), 'Ca_female': ("female", "ตัวเมีย"), 'Ca_male': ("male", "ตัวผู้"), 'Ca_age': ("Age", "อายุ"), 'Ca_young': ("young", "ยังเด็ก"), 'Ca_grown': ("grown up", "โตเต็มวัย"), 'Ca_stage': ("Growth stage", "ระยะเติบโต"),
 'Ca_health': ("Health", "สุขภาพ"), 'Ca_weight': ("Weight", "น้ำหนัก"), 'Ca_stress': ("Stress", "ความเครียด"), 'Ca_stress_t': ("A stressed animal runs away or attacks.", "สัตว์ที่เครียดจะหนีหรือทำร้าย"),
 'Ca_wild': ("Lives", "การใช้ชีวิต"), 'Ca_isWild': ("wild", "สัตว์ป่า"), 'Ca_isTame': ("tame", "สัตว์เลี้ยง"), 'Ca_size': ("Size", "ขนาด"), 'Ca_size_t': ("Of the largest this one can become.", "เทียบกับขนาดใหญ่สุดที่ตัวนี้โตได้"),
 'Ca_pregnant': ("Pregnant", "ตั้งท้อง"), 'Ca_milk': ("Milk", "นม"), 'Ca_wool': ("Wool", "ขน"),
 'Ca_ground': ("Meat, cut on the ground", "เนื้อ ถ้าชำแหละบนพื้น"), 'Ca_ground_t': ("Pieces", "จำนวนชิ้น"), 'Ca_hook': ("Meat, cut on a hook", "เนื้อ ถ้าชำแหละบนตะขอ"), 'Ca_hook_t': ("Pieces", "จำนวนชิ้น"),
 'Ca_hide': ("Hide", "หนัง"), 'Ca_bones': ("Bones", "กระดูก"), 'Ca_feather': ("Feathers", "ขนนก"), 'Ca_yes': ("yes", "มี"), 'Ca_no': ("no", "ไม่มี"),
 'Ca_gene_maxSize': ("Size", "ขนาดตัว"), 'Ca_gene_meatRatio': ("Meat", "ปริมาณเนื้อ"), 'Ca_gene_strength': ("Strength", "ความแข็งแรง"), 'Ca_gene_resistance': ("Resistance", "ความทนทานโรค"), 'Ca_gene_fertility': ("Fertility", "การมีลูก"),
 'Ca_gene_lifeExpectancy': ("Life span", "อายุขัย"), 'Ca_gene_hungerResistance': ("Eats little", "ทนหิว"), 'Ca_gene_thirstResistance': ("Drinks little", "ทนกระหาย"), 'Ca_gene_ageToGrow': ("Growing", "การเติบโต"),
 'Ca_gene_maxMilk': ("Milk", "ปริมาณนม"), 'Ca_gene_milkInc': ("Milk speed", "ความเร็วการให้นม"), 'Ca_gene_maxWool': ("Wool", "ปริมาณขน"), 'Ca_gene_woolInc': ("Wool speed", "ความเร็วขนขึ้น"), 'Ca_gene_eggSize': ("Egg size", "ขนาดไข่"), 'Ca_gene_eggClutch': ("Eggs at once", "จำนวนไข่ต่อครั้ง"),
 'Ca_gene_stress': ("Calm", "ความสงบ"), 'Ca_gene_aggressiveness': ("Gentle", "ความอ่อนโยน"),
 'Ca_mate': ("Partner", "คู่"), 'Ca_mate_t': ("The number: how good its genes are.", "ตัวเลขคือความดีของพันธุกรรม"), 'Ca_mateWay': ("Distance", "ระยะห่าง"), 'Ca_noMate': ("No partner within", "ไม่มีคู่ในระยะ"), 'Ca_tiles': ("%1 tiles", "%1 ช่อง"),
 'Ca_dead': ("Dead: %1", "ซาก: %1"), 'Ca_trophy': ("Trophy of", "ถ้วยรางวัลของ"), 'Ca_cuts': ("Special cuts by", "เตรียมชิ้นส่วนโดย"), 'Ca_cuts_t': ("Its meat will fill 25{pc} more.", "เนื้อจะอิ่มขึ้น 25{pc}"),
 'Ca_rotten': ("Rotten", "เน่าแล้ว"), 'Ca_forever': ("does not spoil", "ไม่เน่า"), 'Ca_freshFor': ("Fresh for", "สดอีก"), 'Ca_days': ("%1 days", "%1 วัน"), 'Ca_rottenIn': ("Rotten in", "เน่าในอีก"), 'Ca_frozen': ("Frozen", "แช่แข็ง"), 'Ca_frozen_t': ("Does not get older now.", "ตอนนี้ไม่แก่ลง"),
 'Ca_burnt': ("Burnt", "ไหม้"), 'Ca_raw': ("Raw", "ดิบ"), 'Ca_raw_t': ("Can make you ill. Cook it first.", "กินแล้วอาจป่วย ควรทำให้สุกก่อน"), 'Ca_safe': ("Safe to eat", "กินได้ปลอดภัย"),
 'Ca_filling': ("Fills", "ความอิ่ม"), 'Ca_filling_t': ("100 = from starving to full.", "100 คือจากหิวสุดจนอิ่ม"), 'Ca_energy': ("Energy", "พลังงาน"), 'Ca_energyDay_t': ("An active survivor needs about 2500 a day.", "คนที่เคลื่อนไหวมากใช้ราว 2500 ต่อวัน"), 'Ca_protein': ("Protein", "โปรตีน"), 'Ca_carbs': ("Carbohydrates", "คาร์โบไฮเดรต"), 'Ca_fat': ("Fat", "ไขมัน"),
 'Ca_thirst': ("Thirst quenched", "แก้กระหาย"), 'Ca_thirstNow': ("Thirst", "ความกระหาย"), 'Ca_hunger': ("Hunger", "ความหิว"), 'Ca_mood': ("Mood", "อารมณ์"), 'Ca_mood_t': ("More than 0 makes you happier.", "มากกว่า 0 ทำให้อารมณ์ดีขึ้น"),
 'Ca_noFood': ("No food on you", "ไม่มีอาหารติดตัว"), 'Ca_nothing': ("Nothing within", "ไม่มีในระยะ"), 'Ca_bodyWeight': ("Body weight", "น้ำหนักตัว"), 'Ca_bodyWeight_t': ("75 to 85 is healthy. Arrow: which way it goes.", "75 ถึง 85 คือปกติ ลูกศรคือกำลังขึ้นหรือลง"), 'Ca_store': ("Energy in the body", "พลังงานในร่างกาย"), 'Ca_store_t': ("Below 0 you get thinner.", "ต่ำกว่า 0 น้ำหนักจะลด"),
 'Ca_trough': ("Trough", "ราง"), 'Ca_water': ("Water", "น้ำ"), 'Ca_feed': ("Feed", "อาหาร"), 'Ca_guests': ("Animals using it", "จำนวนสัตว์ที่ใช้"), 'Ca_ripe': ("Ripe", "เก็บเกี่ยวได้"), 'Ca_sick': ("Illness and pests", "โรคและแมลง"), 'Ca_weeds': ("Weeds", "วัชพืช"),
 'Ca_mark_fresh': ("Fresh dish", "จานสด"), 'Ca_mark_fresh_t': ("Better mood and some endurance for whoever eats it.", "คนกินอารมณ์ดีขึ้นและได้ Endurance คืนบางส่วน"), 'Ca_mark_sea': ("Fine fish dish", "จานปลาชั้นดี"), 'Ca_mark_sea_t': ("Calms and gives back some endurance.", "คลายเครียดและได้ Endurance คืนบางส่วน"),
 'Ca_mark_prem': ("Premium meat", "เนื้อเกรดสูง"), 'Ca_mark_prem_t': ("Endurance now and 15{pc} less effort for 10 minutes.", "ได้ Endurance ทันที และเหนื่อยน้อยลง 15{pc} นาน 10 นาที"), 'Ca_mark_vigor': ("Diet: vigor", "สูตร: อึด"), 'Ca_mark_vigor_t': ("25{pc} less effort for 30 minutes. Eat at least half.", "เหนื่อยน้อยลง 25{pc} นาน 30 นาที ต้องกินอย่างน้อยครึ่งจาน"),
 'Ca_mark_power': ("Diet: power", "สูตร: กล้ามเนื้อ"), 'Ca_mark_power_t': ("25{pc} more Strength and Fitness XP for 30 minutes. Eat at least half.", "ได้ XP Strength และ Fitness เพิ่ม 25{pc} นาน 30 นาที ต้องกินอย่างน้อยครึ่งจาน"),
 'Ca_hideSize': ("Size", "ขนาด"), 'Ca_hide_Large': ("Large", "ใหญ่"), 'Ca_hide_Medium': ("Medium", "กลาง"), 'Ca_hide_Small': ("Small", "เล็ก"), 'Ca_strips': ("Leather strips", "แถบหนัง"), 'Ca_strips_t': ("As many as it can be cut into once tanned.", "จำนวนที่ตัดได้หลังฟอก"), 'Ca_tanned': ("Tanned", "ฟอกแล้ว"), 'Ca_tanned_t': ("Dry and tan it before it can be used.", "ต้องตากและฟอกก่อนจึงใช้ได้"),
 'Ca_condition': ("Condition", "สภาพ"), 'Ca_bite': ("Against bites", "กันกัด"), 'Ca_scratch': ("Against scratches", "กันข่วน"), 'Ca_bullet': ("Against bullets", "กันกระสุน"), 'Ca_warm': ("Warmth", "ความอบอุ่น"), 'Ca_wind': ("Against wind", "กันลม"), 'Ca_material': ("Material", "วัสดุ"),
 'Ca_room': ("Room", "ความจุ"), 'Ca_reduction': ("Weight carried for you", "ลดน้ำหนักของข้างใน"), 'Ca_reduction_t': ("While it is worn.", "ขณะสวมใส่"), 'Ca_fitted': ("Fitted to its wearer", "ปรับพอดีตัวแล้ว"), 'Ca_fitted_t': ("5 more weight reduction. Once per bag.", "ลดน้ำหนักเพิ่ม 5 ทำได้ครั้งเดียวต่อใบ"),
 'Ca_master': ("Masterwork of", "ฝีมือชั้นครูของ"), 'Ca_master_room': ("8 more room", "ความจุเพิ่ม 8"), 'Ca_master_light': ("10 more weight reduction", "ลดน้ำหนักเพิ่ม 10"),
 'Ca_fishN': ("Fish", "จำนวนปลา"), 'Ca_fishN_t': ("How many are left here. It fills up again by itself.", "จำนวนที่เหลือที่นี่ จะเพิ่มกลับเอง"), 'Ca_waterKind': ("Water", "แหล่งน้ำ"), 'Ca_river': ("river", "แม่น้ำ"), 'Ca_lake': ("lake", "ทะเลสาบ"), 'Ca_shore': ("Depth", "ความลึก"), 'Ca_near': ("near the shore", "ใกล้ฝั่ง"), 'Ca_deep': ("deep", "น้ำลึก"),
 'Ca_near_t': ("Smaller fish.", "ปลาตัวเล็กกว่า"), 'Ca_deep_t': ("Larger fish.", "ปลาตัวใหญ่กว่า"), 'Ca_hour': ("Hour", "เวลา"), 'Ca_hour_t': ("Best from 4 to 6 and from 18 to 20.", "ดีที่สุดช่วง 4 ถึง 6 และ 18 ถึง 20 นาฬิกา"), 'Ca_temp': ("Temperature", "อุณหภูมิ"), 'Ca_temp_t': ("Best from 15 to 30 degrees.", "ดีที่สุดช่วง 15 ถึง 30 องศา"),
 'Ca_sky': ("Weather", "อากาศ"), 'Ca_sky_t': ("Rain helps, fog and wind do not.", "ฝนช่วย หมอกกับลมไม่ช่วย"), 'Ca_fog': ("fog", "หมอก"), 'Ca_rain': ("rain", "ฝน"), 'Ca_clear': ("clear", "แจ่มใส"), 'Ca_fishMax': ("Up to %1 cm, %2 kg", "ใหญ่สุด %1 ซม. %2 กก."), 'Ca_predator': ("Hunts other fish", "ปลานักล่า"),
 # spear fishing
 'Sg_how': ("Click the water or press Space while the fish is in the light", "คลิกที่น้ำหรือกด Space ตอนปลาอยู่ในแถบแสง"), 'Sg_need': ("Hits: %1 of %2", "แทงโดน %1 จาก %2"), 'Sg_tries': ("Strikes left: %1", "เหลือแทงได้ %1 ครั้ง"),
 'Sg_letGo': ("Let it go (%1)", "ปล่อยตัวนี้ (%1)"), 'Sg_letGoTip': ("Waits for another fish. The number: how often you still can.", "รอปลาตัวใหม่ ตัวเลขคือจำนวนครั้งที่ปล่อยได้"), 'Sg_unknown': ("Selective Catch shows what it is", "ต้องมี Selective Catch จึงรู้ว่าเป็นปลาอะไร"), 'MonsterName': ("River Monster: %1", "ยักษ์แห่งสายน้ำ: %1"),
 # lines on the screen
 'Hud_wild': ("Nearest wild animal: %1, %2 tiles", "สัตว์ป่าที่ใกล้ที่สุด: %1 ห่าง %2 ช่อง"), 'Hud_prey': ("Marked: %1, %2 tiles, %3 left", "เป้าหมาย: %1 ห่าง %2 ช่อง เหลือ %3"), 'Hud_sign': ("Track: %1, towards %2", "ร่องรอย: %1 ไป%2"), 'Hud_patient': ("Patient Fisher: endurance comes back", "ยืนรอจังหวะ: Endurance กำลังฟื้น"),
 'Hud_stones0': ("No stone here", "ไม่มีหินแถวนี้"), 'Hud_stones1': ("Few stones here", "หินน้อย"), 'Hud_stones2': ("Some stones here", "หินพอมี"), 'Hud_stones3': ("Many stones here", "หินเยอะ"), 'Hud_stones4': ("Full of stone", "หินเต็มพื้นที่"), 'Hud_survey': ("Surveyed ground: stone found twice as often", "พื้นที่สำรวจแล้ว: พบหินบ่อยขึ้นสองเท่า"),
 'Hud_buff_vigor': ("Vigor: less effort", "อึด: เหนื่อยน้อยลง"), 'Hud_buff_fed': ("Premium meat: less effort", "เนื้อเกรดสูง: เหนื่อยน้อยลง"), 'Hud_buff_power': ("Power: more Strength and Fitness XP", "กล้ามเนื้อ: ได้ XP Strength และ Fitness เพิ่ม"),
 # buffs as moodles
 'Mo_vigor': ("Vigor", "อึด"), 'Mo_fed': ("Premium meat", "เนื้อเกรดสูง"), 'Mo_power': ("Power", "กล้ามเนื้อ"), 'Mo_left': ("%1 left", "เหลือ %1"),
 # choices
 'Pick_vigor': ("Vigor", "อึด"), 'Pick_vigor_t': ("25{pc} less effort for 30 minutes", "เหนื่อยน้อยลง 25{pc} นาน 30 นาที"), 'Pick_power': ("Power", "กล้ามเนื้อ"), 'Pick_power_t': ("25{pc} more Strength and Fitness XP for 30 minutes", "XP Strength และ Fitness เพิ่ม 25{pc} นาน 30 นาที"),
 'Pick_room': ("More room", "จุมากขึ้น"), 'Pick_room_t': ("8 more room", "ความจุเพิ่ม 8"), 'Pick_light': ("Lighter", "เบาขึ้น"), 'Pick_light_t': ("10 more weight reduction", "ลดน้ำหนักเพิ่ม 10"),
 # reports
 'Ta_sub': ("Baited or not: what a trap here would catch", "ถ้าวางกับดักตรงนี้จะได้อะไร"), 'Ta_tip': ("The bar: how good this place is for it.", "แถบคือความเหมาะของที่นี่"), 'Pm_sub': ("%1 area(s), on your map for 10 minutes", "%1 บริเวณ อยู่บนแผนที่ 10 นาที"), 'Pm_row': ("%1 tiles, %2 animal(s)", "ห่าง %1 ช่อง %2 ตัว"),
 'Lv_high': ("good", "ดี"), 'Lv_mid': ("fair", "พอใช้"), 'Lv_low': ("poor", "น้อย"),
 # what happened
 'Msg_prey': ("Marked: %1, %2 tiles away", "ทำเครื่องหมายแล้ว: %1 ห่าง %2 ช่อง"), 'Msg_trophy': ("Trophy: %1, %2 tiles away. Bring it down within 10 minutes", "เป้าหมายพิเศษ: %1 ห่าง %2 ช่อง ต้องล้มให้ได้ใน 10 นาที"), 'Msg_trophyDown': ("Trophy! More meat and a second hide", "ได้ Trophy! เนื้อมากขึ้นและได้หนังเพิ่มอีกผืน"), 'Msg_clean': ("Clean kill: more meat", "ล่าอย่างประณีต: ได้เนื้อมากขึ้น"), 'Msg_secondHide': ("A second hide", "ได้หนังเพิ่มอีกผืน"),
 'Msg_ground': ("Your hunting ground: %1 trap(s) of yours inside", "เขตล่าสัตว์ของคุณ: มีกับดักของคุณ %1 อัน"), 'Msg_reinforced': ("Condition +%1", "สภาพ +%1"), 'Msg_bagFit': ("Fitted: %1 more weight reduction", "ปรับพอดีแล้ว: ลดน้ำหนักเพิ่ม %1"), 'Msg_bagRoom': ("Masterwork: %1 more room", "ชั้นครู: ความจุเพิ่ม %1"), 'Msg_bagLight': ("Masterwork: %1 more weight reduction", "ชั้นครู: ลดน้ำหนักเพิ่ม %1"),
 'Msg_cuts': ("Special cuts: butcher it now", "เตรียมชิ้นส่วนแล้ว ชำแหละได้เลย"), 'Msg_harvest': ("Complete harvest: %1 more", "ใช้ประโยชน์ครบส่วน: ได้เพิ่ม %1 ชิ้น"), 'Msg_premium': ("For 5 minutes the meat you cut is premium", "5 นาทีนี้ เนื้อที่คุณชำแหละเป็นเกรดสูง"), 'Msg_pregnant': ("The young will come sooner", "ลูกจะเกิดเร็วขึ้น"), 'Msg_fertile': ("%1: young of the best male are on the way", "%1: กำลังจะมีลูกจากพ่อพันธุ์ที่ดีที่สุด"),
 'Msg_waste': ("Zero waste: some %1 is left", "ใช้ทุกส่วน: เหลือ %1"), 'Msg_fresh': ("Fresh dish!", "จานสดใหม่!"), 'Msg_diet': ("Perfect diet: %1", "อาหารเฉพาะบุคคล: %1"), 'Msg_sea': ("Fine fish dish!", "จานปลาชั้นดี!"), 'Msg_feast': ("Feast for %1", "เสิร์ฟให้ %1 คน"), 'Msg_feastGuest': ("%1 shares a feast with you", "%1 แบ่งสำรับให้คุณ"),
 'Msg_speared': ("Caught: %1", "ได้ปลา: %1"), 'Msg_fishGone': ("It got away", "ปลาหนีไปแล้ว"), 'Msg_gem': ("Found besides: %1", "พบเพิ่ม: %1"), 'Msg_survey': ("Surveyed: stones here are found twice as often for %1 hours", "สำรวจแล้ว: พบหินแถวนี้บ่อยขึ้นสองเท่า นาน %1 ชั่วโมง"),
 'Msg_dish_fresh': ("A fresh dish by %1", "จานสดฝีมือ %1"), 'Msg_dish_sea': ("A fine fish dish by %1", "จานปลาชั้นดีฝีมือ %1"), 'Msg_dish_prem': ("Premium meat by %1", "เนื้อเกรดสูงฝีมือ %1"), 'Msg_diet_vigor': ("Vigor by %1: less effort for 30 minutes", "สูตรอึดของ %1: เหนื่อยน้อยลง 30 นาที"), 'Msg_diet_power': ("Power by %1: more Strength and Fitness XP for 30 minutes", "สูตรกล้ามเนื้อของ %1: XP Strength และ Fitness เพิ่ม 30 นาที"),
 # why not
 'Why_noWild': ("No wild animal within %1 tiles", "ไม่มีสัตว์ป่าในระยะ %1 ช่อง"), 'Why_noTrapZone': ("Nothing can be trapped here", "ที่นี่ไม่มีสัตว์ให้ดัก"), 'Why_craftTime': ("The work was not finished", "ยังทำไม่เสร็จ"), 'Why_craftNeeds': ("Something is missing: look at the red numbers", "ของไม่ครบ ดูตัวเลขสีแดง"), 'Why_notLeather': ("That is not leather", "ชิ้นนั้นไม่ใช่หนัง"), 'Why_notWorn': ("It is in perfect condition", "สภาพสมบูรณ์อยู่แล้ว"),
 'Why_noBag': ("Wear a bag on your back first", "ต้องสะพายกระเป๋าก่อน"), 'Why_bagFitted': ("This bag is fitted already", "กระเป๋าใบนี้ปรับไปแล้ว"), 'Why_bagMaster': ("This bag is a masterwork already", "กระเป๋าใบนี้เป็นชั้นครูแล้ว"), 'Why_bagNeeds': ("Needs %1 leather strips, thread and a needle", "ต้องมีแถบหนัง %1 ชิ้น ด้าย และเข็ม"), 'Why_noCarcass': ("No fresh dead animal beside you", "ไม่มีซากสัตว์สดข้างตัว"), 'Why_noKnife': ("You need a sharp knife", "ต้องมีมีดคม"),
 'Why_noFemale': ("No grown tame female within %1 tiles", "ไม่มีตัวเมียโตเต็มวัยในระยะ %1 ช่อง"), 'Why_noMale': ("No male of the same kind within %1 tiles", "ไม่มีตัวผู้ชนิดเดียวกันในระยะ %1 ช่อง"), 'Why_noDish': ("You carry no cooked dish", "ไม่มีอาหารปรุงติดตัว"), 'Why_rottenDish': ("It is rotten", "เน่าแล้ว"), 'Why_noSea': ("You carry no fish or seafood dish", "ไม่มีจานปลาหรืออาหารทะเลติดตัว"),
 'Why_noSpear': ("Hold a spear first", "ต้องถือหอกก่อน"), 'Why_noWater': ("No water within %1 tiles", "ไม่มีน้ำในระยะ %1 ช่อง"), 'Why_noFish': ("No fish here", "ที่นี่ไม่มีปลา"), 'Why_spot': ("The monster of this water is gone. Again in %1 hours", "ยักษ์ของน้ำแถวนี้ไปแล้ว มาใหม่ในอีก %1 ชั่วโมง"), 'Why_surveyed': ("Surveyed already. Again in %1 hours", "สำรวจไปแล้ว ทำใหม่ได้ในอีก %1 ชั่วโมง"), 'Why_noStones': ("No stone to be found here", "ที่นี่หาหินไม่ได้"),
 'An_deer': ("Deer", "กวาง"), 'An_cow': ("Cow", "วัว"), 'An_sheep': ("Sheep", "แกะ"), 'An_turkey': ("Turkey", "ไก่งวง"), 'An_pig': ("Pig", "หมู"), 'An_chicken': ("Chicken", "ไก่"), 'An_other': ("Animal", "สัตว์"),
 # looked up by their short name
 'Char_Kills': ("Zombies killed", "ซอมบี้ที่ฆ่า"),
 'Char_Abilities': ("Abilities open", "ความสามารถที่เปิด"),
 'Char_CanOpen': ("Can be opened now", "กดเปิดได้ตอนนี้"),
 'Lk_size': ("Size", "ขนาด"),
 'Lk_health': ("Health", "ความแข็งแรง"),
 'Lk_hits': ("Hits with this axe", "ฟันด้วยขวานที่ถืออยู่"),
 'Lk_noAxe': ("Hold an axe to see how many hits it needs", "ถือขวานไว้จะเห็นว่าต้องฟันกี่ครั้ง"),
 'Lk_logs': ("Logs from this size so far", "ต้นขนาดนี้เคยได้ไม้"),
 'Lk_logsNone': ("Nobody has cut a tree of this size yet: log number unknown", "ยังไม่มีใครตัดต้นขนาดนี้ จึงยังไม่รู้จำนวนท่อนไม้"),
 'Lk_strength': ("Trap strength", "ความแข็งแรงของกับดัก"),
 'Lk_caught': ("Caught", "จับได้"),
 'Lk_bait': ("Bait", "เหยื่อ"),
 'Lk_owner': ("Baited by", "คนใส่เหยื่อ"),
 'Lk_away': ("Animals only come while nobody is near the trap", "สัตว์จะมาเฉพาะตอนไม่มีใครอยู่ใกล้กับดัก"),
 'Lk_open': ("Open", "เปิดอยู่"),
 'Lk_smashed': ("Smashed", "กระจกแตกแล้ว"),
 'Lk_crowbar': ("Crowbar", "ใช้ชะแลง"),
 'Lk_herbFor': ("Remedy for", "ใช้ทำยา"),
 'Lk_state': ("State", "สภาพ"),
 'Lk_quality': ("Quality", "คุณภาพ"),
 'Lk_for': ("Made for", "ปรุงให้"),
 'Lk_by': ("Made by", "ผู้ปรุง"),
 'Lk_power': ("Strength for you", "ความแรงสำหรับคุณ"),
 'Lk_kind': ("Kind", "ชนิด"),
 'Lk_damage': ("Damage", "ดาเมจ"),
 'Lk_speed': ("Speed", "ความเร็ว"),
 'Lk_dps': ("Damage x speed", "ดาเมจ x ความเร็ว"),
 'Lk_crit': ("Critical chance", "โอกาสคริติคอล"),
 'Lk_reach': ("Reach (tiles)", "ระยะ (ช่อง)"),
 'Lk_cond': ("Condition", "สภาพ"),
 'Lk_wear': ("Wears down", "สึกหรอ"),
 'Lk_sharp': ("Sharpness", "ความคม"),
}

ITEMS = {'RNR_HerbRemedy': ("Herbal Remedy", "ยาสมุนไพร"), 'RNR_DriedFish': ("Dried Fish", "ปลาแห้ง"), 'RNR_SmokedFish': ("Smoked Fish", "ปลารมควัน"), 'RNR_PickledFish': ("Jar of Pickled Fish", "ปลาดองในโหล")}
TIPS = {'Tooltip_RNR_HerbRemedy': ("Made at the herb table. Right-click: what it does and how strong it is for you.", "ปรุงจากโต๊ะสมุนไพร คลิกขวาเพื่อดูว่ามีผลอะไรและแรงแค่ไหนสำหรับคุณ")}

# option, default, (EN, TH), (EN tooltip, TH tooltip): keep in step with K.svDefaults in RNR_Core.lua
OPTIONS = [
 ('Enabled', True, ("Levels wait for the button", "เลเวลต้องกดอัพเอง"),
  ("On: a skill stops at the XP line until the player raises it in the skill tree. Off: levels go up by themselves as in the game.", "เปิด: สกิลจะหยุดที่เส้น XP จนกว่าผู้เล่นกดอัพในผังสกิล ปิด: เลเวลขึ้นเองตามเกม")),
 ('LockPassive', True, ("Strength and Fitness too", "ล็อก Strength และ Fitness ด้วย"),
  ("On: these two also wait for the button. Off: they go up by themselves.", "เปิด: สองสกิลนี้ต้องกดอัพเหมือนกัน ปิด: ขึ้นเองตามเกม")),
 ('KeepExtraXP', True, ("Keep extra XP", "เก็บ XP ส่วนเกิน"),
  ("On: XP earned above the line counts for the following levels. Off: XP stops at the line until the level is raised.", "เปิด: XP ที่เกินเส้นนับต่อให้เลเวลถัดไป ปิด: XP หยุดที่เส้นจนกว่าจะกดอัพ")),
 ('ResetOldCharacters', True, ("Old characters start again", "ตัวละครเดิมเริ่มใหม่"),
  ("On: a character made before this mod goes back once to the levels of its profession and traits. The old levels are kept for the admin. Off: it keeps its levels.", "เปิด: ตัวละครที่สร้างก่อนลงม็อดจะกลับไปเลเวลตามอาชีพและ Trait หนึ่งครั้ง เลเวลเดิมเก็บไว้ให้แอดมินคืนได้ ปิด: ใช้เลเวลเดิมต่อ")),
 ('AbilityInOrder', True, ("Abilities in order", "เปิดความสามารถตามลำดับ"),
  ("On: the ability before must be open first. Off: only the two skill levels count.", "เปิด: ต้องเปิดอันก่อนหน้าก่อน ปิด: ดูแค่เลเวลของสองสกิล")),
 ('ReadyNotice', True, ("Tell when XP is full", "แจ้งเมื่อ XP เต็ม"),
  ("On: a line over the head, once per level. Off: only the red number on the small icon.", "เปิด: มีข้อความเหนือหัวหนึ่งครั้งต่อเลเวล ปิด: มีแค่เลขแดงบนไอคอนเล็ก")),
 ('AbilityEffects', True, ("Abilities have effects", "ความสามารถมีผลในเกม"),
  ("On: opened abilities do what they say. Off: they can be opened but do nothing.", "เปิด: ความสามารถที่เปิดแล้วทำงานตามที่เขียน ปิด: กดเปิดได้แต่ไม่มีผล")),
 ('CooldownPercent', 100, ("Waiting time of abilities (percent)", "เวลารอของความสามารถ (เปอร์เซ็นต์)"),
  ("100 = as written, 50 = half the wait, 200 = double, 0 = none.", "100 = ตามปกติ, 50 = รอครึ่งเดียว, 200 = รอสองเท่า, 0 = ไม่ต้องรอ"), 0, 500),
 ('CapEndurance', 40, ("Limit: endurance saved (percent)", "เพดาน: ประหยัด Endurance (เปอร์เซ็นต์)"),
  ("The most that all everyday abilities of one character save together. 0 = none.", "ความสามารถทั่วไปทุกอันของตัวละครหนึ่งตัวรวมกันประหยัดแรงได้ไม่เกินเท่านี้ 0 = ไม่ได้เลย"), 0, 90),
 ('CapWorkTime', 40, ("Limit: time saved with the hands (percent)", "เพดาน: ลดเวลาทำงานของมือ (เปอร์เซ็นต์)"),
  ("Reloading and taking a weapon in hand: the most time all everyday abilities save together.", "บรรจุกระสุนและหยิบอาวุธ: ความสามารถทั่วไปรวมกันลดเวลาได้ไม่เกินเท่านี้"), 0, 90),
 ('CapDamage', 40, ("Limit: extra damage (percent)", "เพดาน: ดาเมจเพิ่ม (เปอร์เซ็นต์)"),
  ("The most extra damage all everyday abilities give one hit together. A rare double hit counts with its chance.", "ความสามารถทั่วไปรวมกันเพิ่มดาเมจต่อการโจมตีได้ไม่เกินเท่านี้ การโจมตีแรงสองเท่าที่สุ่มได้ นับตามโอกาสที่เกิด"), 0, 300),
 ('CapYield', 30, ("Limit: extra yield (percent)", "เพดาน: ผลผลิตเพิ่ม (เปอร์เซ็นต์)"),
  ("Meat, fillets and what is found while foraging: the most everyday abilities add together, also when a hunter and a butcher work on the same animal.", "เนื้อสัตว์ เนื้อปลา และของที่พบตอนหาของป่า: ความสามารถทั่วไปรวมกันเพิ่มได้ไม่เกินเท่านี้ แม้นายพรานกับพ่อค้าเนื้อทำสัตว์ตัวเดียวกัน"), 0, 300),
 ('UltimateAboveCaps', True, ("Ultimates may go above the limits", "Ultimate เกินเพดานได้"),
  ("On: what a running ultimate gives is added on top of the limits. Off: it is counted in and stops there too.", "เปิด: ผลของ Ultimate ที่กำลังทำงานบวกเพิ่มจากเพดาน ปิด: นับรวมและหยุดที่เพดานเหมือนกัน")),
]


def check(s, args=None):
    if re.search(r'%(?![1-4])', s):
        sys.exit('bare percent sign in: ' + s)
    return s


def main():
    out = {'EN': {}, 'TH': {}}
    for k, (en, th) in T.items():
        if sorted(re.findall(r'%\d', en)) != sorted(re.findall(r'%\d', th)):
            sys.exit('EN and TH take different values: ' + k)
        out['EN']['IGUI_RNR_' + k], out['TH']['IGUI_RNR_' + k] = check(en), check(th)
    pc = lambda s: check(s.replace('%', '{pc}'))
    lua = ["-- GENERATED by tools/build_rnr.py from tools/rnr_data.json -- do not edit here",
           "HARMONIE_RNR = HARMONIE_RNR or {}", "local K = HARMONIE_RNR",
           "K.ORDER = { " + ", ".join('"%s"' % p['left'] for p in DATA) + " }", "K.PROFS = {"]
    for p in DATA:
        out['EN']['IGUI_RNR_P_' + p['id']], out['TH']['IGUI_RNR_P_' + p['id']] = pc(p['en']), pc(p['th'])
        out['EN']['IGUI_RNR_W_' + p['id']], out['TH']['IGUI_RNR_W_' + p['id']] = pc(p['who']), pc('%s (%s)' % (p['whoth'], p['who']))
        out['EN']['IGUI_RNR_Y_' + p['id']], out['TH']['IGUI_RNR_Y_' + p['id']] = pc(p['sen']), pc(p['sth'])
        r, g, b = (int(p['hex'][i:i + 2], 16) / 255 for i in (1, 3, 5))
        lua.append('    { id = "%s", en = "%s", left = "%s", right = "%s", age = %d, rgb = { %.3f, %.3f, %.3f }, abilities = {' % (p['id'], p['en'], p['left'], p['right'], p['age'], r, g, b))
        for a in p['abilities']:
            key = a['id'].replace('.', '_')
            for lang, name, desc in (('EN', a['en'], a['den']), ('TH', a['th'], a['dth'])):
                out[lang]['IGUI_RNR_A_' + key], out[lang]['IGUI_RNR_D_' + key] = pc(name), pc(desc)
            lua.append('        { id = "%s", lv = %d, type = "%s", en = "%s" },' % (a['id'], a['lv'], a['type'], a['en'].replace('"', '\\"')))
        lua.append('    } },')
    q = json.load(open(os.path.join(HERE, 'rnr_wheel.json'), encoding='utf-8'))
    lua += ["}", "-- the wheel's places as parts of its radius (tools/rnr_wheel.json; the pictures use the same)", "K.WHEEL = { " + ", ".join('%s = %s' % (k, '{ %s }' % ', '.join(map(str, v)) if isinstance(v, list) else v) for k, v in q.items()) + " }",
            "-- a buff that runs is a moodle: its picture is media/ui/<id>.png, good = how strong its background is (1 - 4)", "K.MOODLES = {"]
    for m in MOODLES:
        lua.append('    { id = "%s", %s = "%s", good = %d%s },' % (m['id'], 'ab' if 'ab' in m else 'meal', m.get('ab') or m['meal'], m['good'], ', num = true' if m.get('num') else ''))
    lua += ["}", "", "return K", ""]
    for i, p in enumerate(DATA):
        if p['right'] != DATA[(i + 1) % len(DATA)]['left']:
            sys.exit('the wheel does not close at ' + p['id'])
    open(os.path.join(MEDIA, 'lua/shared/HARMONIE_RNR/RNR_Data.lua'), 'w', encoding='utf-8', newline='\n').write("\n".join(lua))
    sb = {'EN': {"Sandbox_" + PAGE: "HARMONIE - ROCK N ROLE"}, 'TH': {"Sandbox_" + PAGE: "HARMONIE - ROCK N ROLE"}}
    opt = ["VERSION = 1,", ""]
    for name, default, title, tip, *span in OPTIONS:
        tr = 'RNR_' + name
        opt += ["option %s.%s" % (PAGE, name), "{"]
        opt += ["    type = integer,", "    min = %d," % span[0], "    max = %d," % span[1], "    default = %d," % default] if span else ["    type = boolean,", "    default = %s," % str(default).lower()]
        opt += [
                "    page = %s," % PAGE, "    translation = %s," % tr, "}", ""]
        for i, lang in enumerate(('EN', 'TH')):
            sb[lang]["Sandbox_" + tr], sb[lang]["Sandbox_" + tr + "_tooltip"] = check(title[i]), check(tip[i])
    open(os.path.join(MEDIA, 'sandbox-options.txt'), 'w', encoding='utf-8', newline='\n').write("\n".join(opt))
    items = [{'Base.' + k: v[i] for k, v in ITEMS.items()} for i in (0, 1)]
    tips = [{k: check(v[i]) for k, v in TIPS.items()} for i in (0, 1)]
    # the words MoodleFramework looks up by itself; RNR_Moodles.lua puts the full ones over them
    mood = [{}, {}]
    for m in MOODLES:
        for i, lang in enumerate(('EN', 'TH')):
            name = out[lang]['IGUI_RNR_A_' + m['ab'].replace('.', '_')] if 'ab' in m else T['Mo_' + m['meal']][i]
            for n in range(1, 5):
                mood[i]['Moodles_%s_Good_lvl%d' % (m['id'], n)] = name
                mood[i]['Moodles_%s_Good_desc_lvl%d' % (m['id'], n)] = 'HARMONIE - ROCK N ROLE'
    for i, lang in enumerate(('EN', 'TH')):
        d = os.path.join(MEDIA, 'lua/shared/Translate', lang)
        os.makedirs(d, exist_ok=True)
        for fname, data in (('IG_UI.json', out[lang]), ('Sandbox.json', sb[lang]), ('ItemName.json', items[i]), ('Tooltip.json', tips[i]), ('Moodles.json', mood[i])):
            json.dump(data, open(os.path.join(d, fname), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    print('texts %d per language, %d professions, %d abilities, %d options' % (len(out['EN']), len(DATA), sum(len(p['abilities']) for p in DATA), len(OPTIONS)))


if __name__ == '__main__':
    main()
