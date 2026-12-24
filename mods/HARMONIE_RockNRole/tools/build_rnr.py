#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: writes every generated file of the mod.

    python3 mods/HARMONIE_RockNRole/tools/build_rnr.py

From tools/rnr_data.json (33 professions, 165 abilities) and the texts below:
  42/media/lua/shared/HARMONIE_RNR/RNR_Data.lua
  42/media/lua/shared/Translate/{EN,TH}/IG_UI.json + Sandbox.json
  42/media/sandbox-options.txt
The pictures come from tools/art_rnr.cjs. A percent sign is written {pc}
(K.T puts it back): a bare one breaks the game's translation.
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, '..', '42', 'media')
DATA = json.load(open(os.path.join(HERE, 'rnr_data.json'), encoding='utf-8'))
PAGE = 'HARMONIE_RNR'

# key (without IGUI_RNR_): (English, Thai)
T = {
 'Tab_tree': ("Skill tree", "ผังสกิล"),
 'Tab_active': ("Active abilities", "ความสามารถกดใช้"),
 'Tab_char': ("Character", "ตัวละคร"),
 'Tab_guide': ("Guide", "คู่มือ"),
 'Tab_debug': ("Debug", "ดีบัก"),
 'TabTip_tree': ("33 skills, 33 professions.|Raise a level, open an ability.", "33 สกิล 33 อาชีพ|กดอัพเลเวลและเปิดความสามารถที่นี่"),
 'TabTip_active': ("Put opened active abilities into your 4 slots.", "ใส่ความสามารถแบบกดใช้ที่เปิดแล้วลงใน 4 ช่อง"),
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
 'Gain': ("Next level: %1", "เลเวลถัดไป: %1"),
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
 'Master': ("Master", "มาสเตอร์"),
 'About_Strength': ("Weapon damage, carry weight, tree cutting. Falls when you do not use it.", "ดาเมจอาวุธ น้ำหนักที่แบกได้ การตัดไม้ ลดลงได้ ถ้าไม่ได้ใช้"),
 'About_Fitness': ("Endurance and how fast it comes back. Falls when you do not train.", "ความอึด และการฟื้นแรง ลดลงได้ ถ้าไม่ได้ฝึก"),

 'Act_List': ("Active abilities", "ความสามารถแบบกดใช้"),
 'Act_ListTip': ("Click an opened one, then click a slot on the right.", "คลิกอันที่เปิดแล้ว จากนั้นคลิกช่องทางขวา"),
 'Act_PickTip': ("Click, then choose a slot.", "คลิก แล้วเลือกช่องที่จะใส่"),
 'Act_GoTip': ("Not open yet. Click to see it in the skill tree.", "ยังไม่ได้เปิด คลิกเพื่อดูในผังสกิล"),
 'Act_InSlot': ("Slot %1", "ช่อง %1"),
 'Act_Slots': ("Your 4 slots", "4 ช่องของคุณ"),
 'Act_Masters': ("Masters %1 / %2", "มาสเตอร์ %1 / %2"),
 'Act_PutTip': ("Put %1 into slot %2", "ใส่ %1 ลงช่อง %2"),
 'Act_EmptyTip': ("Choose an ability on the left first.", "เลือกความสามารถทางซ้ายก่อน"),
 'Act_Empty': ("Empty", "ว่าง"),
 'Act_Clear': ("Take out", "เอาออก"),
 'Act_ClearTip': ("Empty this slot. The ability stays open.", "ทำให้ช่องว่าง ความสามารถยังเปิดอยู่เหมือนเดิม"),
 'Act_Rule': ("At most 2 level 10 abilities (Master) at a time.", "ใส่ความสามารถเลเวล 10 (มาสเตอร์) ได้พร้อมกันไม่เกิน 2 อัน"),

 'Char_Survived': ("Survived", "รอดมาแล้ว"),
 'Char_Days': ("%1 d %2 h", "%1 วัน %2 ชม."),
 'Char_Kills': ("Zombies killed", "ซอมบี้ที่ฆ่า"),
 'Char_Abilities': ("Abilities open", "ความสามารถที่เปิด"),
 'Char_CanOpen': ("Can be opened now", "กดเปิดได้ตอนนี้"),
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
 'Why_masters': ("Only 2 Masters at a time", "ใส่มาสเตอร์ได้พร้อมกันแค่ 2 อัน"),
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
 'G_ability_t': ("Each profession has five, where the two lines meet: a square at level 2, then 5, 6, 8 and 12 corners at levels 4, 6, 8 and 10. Both skills must be that high and the one before must be open. Then click it. It stays open; if a skill falls below, it only pauses. This version has no effects yet: they come in the next versions.", "แต่ละอาชีพมี 5 อัน อยู่ตรงที่เส้นสองฝั่งโยงมาเจอกัน: สี่เหลี่ยม (เลเวล 2) ห้าเหลี่ยม (4) หกเหลี่ยม (6) แปดเหลี่ยม (8) และสิบสองเหลี่ยม (10) ทั้งสองสกิลต้องถึงเลเวลนั้น และต้องเปิดอันก่อนหน้าก่อน จากนั้นคลิกเพื่อเปิด เปิดแล้วอยู่ถาวร ถ้าสกิลลดต่ำกว่าเกณฑ์จะแค่หยุดชั่วคราว รุ่นนี้ยังไม่มีผลในเกม จะมาในรุ่นถัดไป"),
 'G_active': ("Active abilities", "ความสามารถแบบกดใช้"),
 'G_active_t': ("Active ones go into 4 slots in their own tab. At most 2 of them may be level 10 (Master).", "แบบกดใช้ต้องใส่ลง 4 ช่องในแท็บของมัน ใส่อันที่เป็นเลเวล 10 (มาสเตอร์) ได้ไม่เกิน 2 อัน"),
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
}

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
    lua += ["}", "-- the wheel's places as parts of its radius (tools/rnr_wheel.json; the pictures use the same)", "K.WHEEL = { " + ", ".join('%s = %s' % (k, '{ %s }' % ', '.join(map(str, v)) if isinstance(v, list) else v) for k, v in q.items()) + " }", "", "return K", ""]
    for i, p in enumerate(DATA):
        if p['right'] != DATA[(i + 1) % len(DATA)]['left']:
            sys.exit('the wheel does not close at ' + p['id'])
    open(os.path.join(MEDIA, 'lua/shared/HARMONIE_RNR/RNR_Data.lua'), 'w', encoding='utf-8', newline='\n').write("\n".join(lua))
    sb = {'EN': {"Sandbox_" + PAGE: "HARMONIE - ROCK N ROLE"}, 'TH': {"Sandbox_" + PAGE: "HARMONIE - ROCK N ROLE"}}
    opt = ["VERSION = 1,", ""]
    for name, default, title, tip in OPTIONS:
        tr = 'RNR_' + name
        opt += ["option %s.%s" % (PAGE, name), "{", "    type = boolean,", "    default = %s," % str(default).lower(),
                "    page = %s," % PAGE, "    translation = %s," % tr, "}", ""]
        for i, lang in enumerate(('EN', 'TH')):
            sb[lang]["Sandbox_" + tr], sb[lang]["Sandbox_" + tr + "_tooltip"] = check(title[i]), check(tip[i])
    open(os.path.join(MEDIA, 'sandbox-options.txt'), 'w', encoding='utf-8', newline='\n').write("\n".join(opt))
    for lang in ('EN', 'TH'):
        d = os.path.join(MEDIA, 'lua/shared/Translate', lang)
        os.makedirs(d, exist_ok=True)
        for fname, data in (('IG_UI.json', out[lang]), ('Sandbox.json', sb[lang])):
            json.dump(data, open(os.path.join(d, fname), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    print('texts %d per language, %d professions, %d abilities, %d options' % (len(out['EN']), len(DATA), sum(len(p['abilities']) for p in DATA), len(OPTIONS)))


if __name__ == '__main__':
    main()
