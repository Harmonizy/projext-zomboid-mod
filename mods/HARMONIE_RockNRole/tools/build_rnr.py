#!/usr/bin/env python3
"""HARMONIE - ROCK N ROLE: writes every generated file of the mod.

    python3 mods/HARMONIE_RockNRole/tools/build_rnr.py

From tools/rnr_data.json (33 professions, 165 abilities) and the texts below:
  42/media/lua/shared/HARMONIE_RNR/RNR_Data.lua
  42/media/lua/shared/Translate/{EN,TH}/IG_UI.json + Sandbox.json
  42/media/lua/shared/Translate/{EN,TH}/ItemName.json + Tooltip.json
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
 'Type_U': ("Ultimate", "Ultimate"),
 'Ult': ("Ultimate", "Ultimate"),
 'Fact_cd': ("cooldown %1", "คูลดาวน์ %1"),
 'Fact_dur': ("lasts %1", "นาน %1"),
 'Fact_sec': ("%1 s", "%1 วิ"),
 'Fact_min': ("%1 min", "%1 นาที"),
 'Act_InUlt': ("In use", "ใส่อยู่"),
 'Act_UltSlot': ("Ultimate: 1 only", "ช่อง Ultimate: ใส่ได้ 1 อัน"),
 'Act_UltHeld': ("Cannot be changed for %1 s", "เปลี่ยนได้ในอีก %1 วิ"),
 'Act_PutUltTip': ("Make %1 your ultimate", "ใช้ %1 เป็น Ultimate"),
 'Act_EmptyUltTip': ("Only an ultimate (level 10 ability) goes in here. Choose it on the left first.", "ใส่ได้เฉพาะ Ultimate (ความสามารถเลเวล 10) เลือกทางซ้ายก่อน"),
 'Why_ultOnly': ("An ultimate goes only into the ultimate slot", "Ultimate ใส่ได้เฉพาะช่อง Ultimate"),
 'Why_ultSlot': ("Only an ultimate goes into this slot", "ช่องนี้ใส่ได้เฉพาะ Ultimate"),
 'Why_ultHeld': ("The ultimate cannot be changed for another %1 s", "ยังเปลี่ยน Ultimate ไม่ได้ อีก %1 วินาที"),
 'Slot_EmptyUlt': ("No ultimate chosen. Click: choose one", "ยังไม่ได้เลือก Ultimate คลิกเพื่อเลือก"),
 'Opt_Ult': ("Use the ultimate", "ใช้ Ultimate"),
 'About_Strength': ("Weapon damage, carry weight, tree cutting. Falls when you do not use it.", "ดาเมจอาวุธ น้ำหนักที่แบกได้ การตัดไม้ ลดลงได้ ถ้าไม่ได้ใช้"),
 'About_Fitness': ("Endurance and how fast it comes back. Falls when you do not train.", "ความอึด และการฟื้นแรง ลดลงได้ ถ้าไม่ได้ฝึก"),

 'Act_List': ("Active abilities", "ความสามารถแบบกดใช้"),
 'Act_ListTip': ("Click an opened one, then click a slot on the right.", "คลิกอันที่เปิดแล้ว จากนั้นคลิกช่องทางขวา"),
 'Act_PickTip': ("Click, then choose a slot.", "คลิก แล้วเลือกช่องที่จะใส่"),
 'Act_GoTip': ("Not open yet. Click to see it in the skill tree.", "ยังไม่ได้เปิด คลิกเพื่อดูในผังสกิล"),
 'Act_InSlot': ("Slot %1", "ช่อง %1"),
 'Act_Slots': ("Your 4 slots", "4 ช่องของคุณ"),
 'Act_PutTip': ("Put %1 into slot %2", "ใส่ %1 ลงช่อง %2"),
 'Act_EmptyTip': ("Choose an ability on the left first.", "เลือกความสามารถทางซ้ายก่อน"),
 'Act_Empty': ("Empty", "ว่าง"),
 'Act_Clear': ("Take out", "เอาออก"),
 'Act_ClearTip': ("Empty this slot. The ability stays open.", "ทำให้ช่องว่าง ความสามารถยังเปิดอยู่เหมือนเดิม"),
 'Act_Rule': ("Slots 1-4 can be changed any time. The ultimate stays in its slot until its cooldown is over.", "ช่อง 1-4 เปลี่ยนได้ตลอด ส่วน Ultimate เปลี่ยนไม่ได้จนกว่าจะหมดคูลดาวน์"),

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
 'Lk_size': ("Size", "ขนาด"), 'Lk_sizeOf': ("%1 (more = more logs)", "%1 (ยิ่งมากยิ่งได้ไม้เยอะ)"),
 'Lk_health': ("Health", "ความแข็งแรง"), 'Lk_hits': ("Hits with this axe", "ฟันด้วยขวานที่ถืออยู่"), 'Lk_about': ("about %1", "ประมาณ %1 ครั้ง"),
 'Lk_noAxe': ("Hold an axe to see how many hits it needs", "ถือขวานไว้จะเห็นว่าต้องฟันกี่ครั้ง"),
 'Lk_logs': ("Logs from this size so far", "ต้นขนาดนี้เคยได้ไม้"), 'Lk_logsOf': ("%1 to %2 (%3 trees)", "%1 ถึง %2 ท่อน (จาก %3 ต้น)"),
 'Lk_logsNone': ("Nobody has cut a tree of this size yet: log number unknown", "ยังไม่มีใครตัดต้นขนาดนี้ จึงยังไม่รู้จำนวนท่อนไม้"),
 'Lk_strength': ("Trap strength", "ความแข็งแรงของกับดัก"), 'Lk_caught': ("Caught", "จับได้"), 'Lk_bait': ("Bait", "เหยื่อ"),
 'Lk_fresh': ("fresh", "สด"), 'Lk_stale': ("no longer fresh: nothing comes", "ไม่สดแล้ว: สัตว์จะไม่มา"), 'Lk_noBait': ("none: nothing comes", "ไม่มี: สัตว์จะไม่มา"),
 'Lk_owner': ("Baited by", "คนใส่เหยื่อ"), 'Lk_hours': ("(%1:00 to %2:00)", "(%1:00 ถึง %2:00)"), 'Lk_allDay': ("(all day)", "(ทั้งวัน)"),
 'Lk_chance': ("%1{pc} per hour", "%1{pc} ต่อชั่วโมง"), 'Lk_notHere': ("does not live here", "ไม่มีในพื้นที่นี้"), 'Lk_wants': ("likes %1", "ชอบ %1"),
 'Lk_away': ("Animals only come while nobody is near the trap", "สัตว์จะมาเฉพาะตอนไม่มีใครอยู่ใกล้กับดัก"),
 'Lk_door': ("Door", "ประตู"), 'Lk_window': ("Window", "หน้าต่าง"), 'Lk_open': ("Open", "เปิดอยู่"), 'Lk_locked': ("Locked", "ล็อกอยู่"), 'Lk_unlocked': ("Not locked", "ไม่ได้ล็อก"), 'Lk_smashed': ("Smashed", "กระจกแตกแล้ว"),
 'Lk_barHere': ("Barricade on your side", "มีไม้กั้นฝั่งคุณ"), 'Lk_barThere': ("Barricade on the other side", "มีไม้กั้นอีกฝั่ง"), 'Lk_planks': ("%1 plank(s)", "ไม้ %1 แผ่น"), 'Lk_metal': ("metal", "เหล็ก"),
 'Lk_needHammer': ("Tool: crowbar or claw hammer", "เครื่องมือ: ชะแลงหรือค้อนหงอน"), 'Lk_needTorch': ("Tool: blow torch", "เครื่องมือ: หัวพ่นไฟเชื่อม"),
 'Lk_crowbar': ("Crowbar", "ใช้ชะแลง"), 'Lk_perTry': ("opens %1{pc} of the tries", "เปิดได้ %1{pc} ต่อการงัดหนึ่งครั้ง"),
 'Lk_herbFor': ("Remedy for", "ใช้ทำยา"), 'Lk_state': ("State", "สภาพ"), 'Lk_usable': ("still usable", "ยังใช้ได้"), 'Lk_rotten': ("rotten: useless", "เน่าแล้ว ใช้ไม่ได้"),
 'Lk_herbNeed': ("%1 of them and a mortar make one remedy", "ใช้ %1 ชิ้นกับครกทำยาได้ 1 ขวด"),
 'Lk_quality': ("Quality", "คุณภาพ"), 'Lk_for': ("Made for", "ปรุงให้"), 'Lk_by': ("Made by", "ผู้ปรุง"), 'Lk_power': ("Strength for you", "ความแรงสำหรับคุณ"),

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
 'G_use_t': ("Passive ones work by themselves. Some open with a right-click on the thing itself (tree, trap, door, herb). Pressed ones go into your 4 slots: click the box on the screen or press its key. The number is the time until it is ready again, a gold frame means it is running. If it is done to another player, that player is asked first.", "แบบติดตัวทำงานเอง บางอันใช้โดยคลิกขวาที่ของชิ้นนั้น (ต้นไม้ กับดัก ประตู สมุนไพร) แบบกดใช้ให้ใส่ลง 4 ช่อง แล้วคลิกกล่องบนจอหรือกดปุ่มของช่องนั้น ตัวเลขคือเวลาที่ต้องรอ กรอบทองคือกำลังทำงาน ถ้าทำกับผู้เล่นคนอื่น เขาจะถูกถามก่อนเสมอ"),
 'G_works': ("What works now", "ตอนนี้อันไหนใช้ได้แล้ว"),
 'G_works_t': ("These professions work with all five abilities: %1. The others can be opened, but have no effect yet; they say so on their card.", "อาชีพที่ใช้ได้ครบ 5 ความสามารถ: %1 อาชีพอื่นกดเปิดได้แต่ยังไม่มีผลในเกม และจะบอกไว้บนการ์ดของมัน"),
 'Dbg_Cooldowns': ("Reset cooldowns", "ล้างเวลารอ"), 'Dbg_CooldownsTip': ("All abilities of this player are ready again, the massage too.", "ทุกความสามารถของผู้เล่นนี้ใช้ได้ทันที รวมถึงการนวด"),
 'Dbg_Herbs': ("Give herbs", "แจกสมุนไพร"), 'Dbg_HerbsTip': ("A mortar and 4 of each herb of the herb table.", "ครกและสมุนไพรทุกชนิดของโต๊ะสมุนไพรอย่างละ 4"),
 'Dbg_Job': ("Try: %1", "ลอง: %1"), 'Dbg_JobTip': ("Both skills to 10, all five abilities open, the pressed ones in the slots.", "ตั้งสองสกิลเป็น 10 เปิดครบ 5 ความสามารถ และใส่แบบกดใช้ลงช่องให้"),
 'Dbg_BarPlace': ("Bar back to its place", "ย้ายแถบ 4 ช่องกลับที่เดิม"), 'Dbg_BarPlaceTip': ("When the 4 boxes got lost.", "ใช้ตอนหาแถบ 4 ช่องไม่เจอ"),
}

ITEMS = {'RNR_HerbRemedy': ("Herbal Remedy", "ยาสมุนไพร")}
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
    for i, lang in enumerate(('EN', 'TH')):
        d = os.path.join(MEDIA, 'lua/shared/Translate', lang)
        os.makedirs(d, exist_ok=True)
        for fname, data in (('IG_UI.json', out[lang]), ('Sandbox.json', sb[lang]), ('ItemName.json', items[i]), ('Tooltip.json', tips[i])):
            json.dump(data, open(os.path.join(d, fname), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    print('texts %d per language, %d professions, %d abilities, %d options' % (len(out['EN']), len(DATA), sum(len(p['abilities']) for p in DATA), len(OPTIONS)))


if __name__ == '__main__':
    main()
