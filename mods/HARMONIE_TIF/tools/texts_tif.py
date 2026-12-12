#!/usr/bin/env python3
"""HARMONIE - TETRIS IS FUN: every text (EN / TH) + the sandbox options.

python3 mods/HARMONIE_TIF/tools/texts_tif.py
  -> 42/media/lua/shared/Translate/{EN,TH}/IG_UI.json
  -> 42/media/lua/shared/Translate/{EN,TH}/Sandbox.json
  -> 42/media/sandbox-options.txt
Rules: every %N the Lua passes is in the text; no bare percent sign anywhere
(the game Java-formats translations).
"""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(os.path.dirname(HERE), '42', 'media')

T = {
 # window
 "IGUI_TIF_Title": ("TETRIS IS FUN", "TETRIS IS FUN"),
 "IGUI_TIF_Source": ("From", "ต้นทาง"),
 "IGUI_TIF_Target": ("To", "ปลายทาง"),
 "IGUI_TIF_None": ("none", "ยังไม่ได้เลือก"),
 "IGUI_TIF_Cells": ("cells", "ช่อง"),
 "IGUI_TIF_Where_Me": ("On me", "ตัวฉัน"),
 "IGUI_TIF_Where_Floor": ("Floor", "พื้น"),
 "IGUI_TIF_ClickChoose": ("Click: choose another container", "คลิก: เลือกกล่องอื่น"),
 "IGUI_TIF_ListHelp": ("Left click: From  -  Right click: To", "คลิกซ้าย: ต้นทาง  -  คลิกขวา: ปลายทาง"),
 "IGUI_TIF_Distance": ("%1 tiles away", "ห่าง %1 ช่อง"),
 "IGUI_TIF_ItemsN": ("%1 item(s)", "%1 ชิ้น"),
 "IGUI_TIF_Unsearched": ("Not searched yet", "ยังไม่ได้ค้น"),
 "IGUI_TIF_UnsearchedTip": ("Search it first (Inventory Tetris): its items stay hidden until then.", "ต้องค้นกล่องนี้ก่อน (Inventory Tetris) ของข้างในจะซ่อนอยู่จนกว่าจะค้น"),
 "IGUI_TIF_FarTip": ("Too far to move items: walk to it first.", "ไกลเกินกว่าจะย้ายของได้ ต้องเดินไปใกล้ก่อน"),
 "IGUI_TIF_Results": ("Search results: %1", "ผลการค้นหา: %1"),
 "IGUI_TIF_NoMatch": ("Nothing matches.", "ไม่พบของที่ตรงกับคำค้น"),
 "IGUI_TIF_Empty": ("Empty.", "ว่างเปล่า"),
 "IGUI_TIF_In": ("In %1, %2 tiles away", "อยู่ใน %1 ห่าง %2 ช่อง"),
 "IGUI_TIF_Cond": ("condition %1/100", "สภาพ %1/100"),
 "IGUI_TIF_Uses": ("left %1/100", "เหลือ %1/100"),
 "IGUI_TIF_Fresh": ("fresh", "สด"),
 "IGUI_TIF_Stale": ("not fresh", "ไม่สด"),
 "IGUI_TIF_Protected": ("Protected:", "ถูกป้องกัน:"),
 "IGUI_TIF_UniqueTip": ("Has data of its own (grade, gems, upgrades...): never grouped or moved by Matching / Quick Stack.", "มีข้อมูลเฉพาะตัว (เกรด อัญมณี อัปเกรด...) ไม่ถูกรวมกลุ่มและไม่ถูกย้ายด้วย ย้ายของที่มี / Quick Stack"),
 "IGUI_TIF_RowHelp": ("Click: select (Ctrl / Shift: more)  -  Right click: lock, locate", "คลิก: เลือก (Ctrl / Shift: เลือกหลายรายการ)  -  คลิกขวา: ล็อก, ระบุตำแหน่ง"),
 "IGUI_TIF_MoveAll": ("All", "ทั้งหมด"),
 "IGUI_TIF_Matching": ("Matching", "ของที่มี"),
 "IGUI_TIF_Selected": ("Selected", "ที่เลือก"),
 "IGUI_TIF_Quick": ("Quick stack", "เก็บเข้ากล่อง"),
 "IGUI_TIF_FillOnly": ("Fill stacks only", "เติม Stack เท่านั้น"),
 "IGUI_TIF_Moving": ("Moving: %1 / %2 done, %3 waiting", "กำลังย้าย: เสร็จ %1 / %2 รอ %3"),
 "IGUI_TIF_Scanning": ("Looking around...", "กำลังตรวจสอบรอบตัว..."),
 "IGUI_TIF_Summary": ("%1 containers, %2 items, range %3", "%1 กล่อง %2 ชิ้น ระยะ %3"),
 "IGUI_TIF_Started": ("Moving %1 item(s)...", "เริ่มย้าย %1 ชิ้น..."),
 "IGUI_TIF_Done": ("Moved %1 of %2. No room: %3, protected: %4, too far: %5", "ย้ายแล้ว %1 จาก %2 ที่ไม่พอ: %3 ถูกป้องกัน: %4 ไกลเกิน: %5"),
 "IGUI_TIF_NothingToMove": ("Nothing to move.", "ไม่มีของที่ย้ายได้"),
 "IGUI_TIF_CanMove": ("Can move", "ย้ายได้"),
 "IGUI_TIF_NoRoom": ("No room", "พื้นที่ไม่พอ"),
 "IGUI_TIF_Guarded": ("Protected", "ถูกป้องกัน"),
 "IGUI_TIF_WeightLine": ("Weight: from %1 -> %2 kg, to %3 -> %4 kg", "น้ำหนัก: ต้นทาง %1 -> %2 kg ปลายทาง %3 -> %4 kg"),
 "IGUI_TIF_CellsLine": ("Tetris cells at the target: %1 -> %2 / %3 (estimate)", "ช่อง Tetris ปลายทาง: %1 -> %2 / %3 (ประมาณ)"),
 "IGUI_TIF_Confirm": ("Move", "ย้าย"),
 "IGUI_TIF_Cancel": ("Cancel", "ยกเลิก"),
 "IGUI_TIF_Close": ("Close", "ปิด"),
 "IGUI_TIF_CantNow": ("Not now:", "ใช้ไม่ได้ตอนนี้:"),
 "IGUI_TIF_LockItem": ("Lock this item", "ล็อกชิ้นนี้"),
 "IGUI_TIF_UnlockItem": ("Unlock this item", "ปลดล็อกชิ้นนี้"),
 "IGUI_TIF_LockType": ("Lock every item of this type", "ล็อกของชนิดนี้ทั้งหมด"),
 "IGUI_TIF_UnlockType": ("Unlock this type", "ปลดล็อกของชนิดนี้"),
 "IGUI_TIF_Locate": ("Locate", "ระบุตำแหน่ง"),
 "IGUI_TIF_UseAsSource": ("Use its container as From", "ใช้กล่องนี้เป็นต้นทาง"),
 "IGUI_TIF_Located": ("%1 is %2 tiles away.", "%1 อยู่ห่าง %2 ช่อง"),
 "IGUI_TIF_Dir": ("(%1 %2, %3 %4)", "(%1 ช่องทาง%2 %3 ช่องทาง%4)"),
 "IGUI_TIF_East": ("east", "ตะวันออก"), "IGUI_TIF_West": ("west", "ตะวันตก"),
 "IGUI_TIF_North": ("north", "เหนือ"), "IGUI_TIF_South": ("south", "ใต้"),
 "IGUI_TIF_Never": ("never", "ไม่ถาม"), "IGUI_TIF_Always": ("always", "ถามทุกครั้ง"), "IGUI_TIF_Max": ("max", "สูงสุด"),
 # buttons
 "IGUI_TIF_Tip_Open": ("TETRIS IS FUN: find and move items (Ctrl + I)", "TETRIS IS FUN: ค้นหาและย้ายของ (Ctrl + I)"),
 "IGUI_TIF_Tip_Close": ("Close: stops looking around and the moves not started", "ปิด: หยุดตรวจสอบรอบตัวและยกเลิกคิวที่ยังไม่เริ่ม"),
 "IGUI_TIF_Tip_Hide": ("Hide for now: moves already queued go on (open again with the button or Ctrl + I)", "ซ่อนชั่วคราว: คิวที่สั่งไว้ยังทำต่อ (เปิดอีกครั้งด้วยปุ่มหรือ Ctrl + I)"),
 "IGUI_TIF_Tip_Mini": ("Mini: only From -> To and the move buttons (stops looking around)", "ย่อ: เหลือแค่ต้นทาง -> ปลายทาง และปุ่มย้าย (หยุดตรวจสอบรอบตัว)"),
 "IGUI_TIF_Tip_Restore": ("Back to the full window", "กลับเป็นหน้าต่างเต็ม"),
 "IGUI_TIF_Tip_Pin": ("Pin: the window stays where it is (no drag, no resize)", "ปักหมุด: ล็อกตำแหน่งและขนาดหน้าต่าง"),
 "IGUI_TIF_Tip_Settings": ("Settings", "ตั้งค่า"),
 "IGUI_TIF_Tip_Search": ("Search everything found around you. Words or filters: type:Base.Hammer tier:rare+ mod:TWA size:2x3 weight:>2 condition:>80 category:food fresh:true favorite:true equipped:true distance:<=2", "ค้นหาของทั้งหมดที่ตรวจพบรอบตัว พิมพ์คำหรือเงื่อนไข: type:Base.Hammer tier:rare+ mod:TWA size:2x3 weight:>2 condition:>80 category:food fresh:true favorite:true equipped:true distance:<=2"),
 "IGUI_TIF_Tip_Range": ("Look-around range in tiles (click: next). Seeing a box is not reaching it.", "ระยะตรวจสอบ (คลิก: เปลี่ยน) ตรวจพบไม่ได้แปลว่าย้ายของได้"),
 "IGUI_TIF_Tip_Refresh": ("Look again now", "ตรวจสอบใหม่ตอนนี้"),
 "IGUI_TIF_Tip_Swap": ("Swap From and To", "สลับต้นทางและปลายทาง"),
 "IGUI_TIF_Tip_Stop": ("Stop the moves (the one in progress finishes)", "หยุดคิวการย้าย (ชิ้นที่กำลังย้ายจะทำจนเสร็จ)"),
 "IGUI_TIF_Tip_Sort": ("Sort the lists (click: next, right click: reverse). Items do not move.", "เรียงรายการ (คลิก: เปลี่ยน คลิกขวา: กลับด้าน) ไม่ย้ายของจริง"),
 "IGUI_TIF_Tip_Compact": ("Compact: From and To only", "แบบกระชับ: แสดงต้นทางและปลายทาง"),
 "IGUI_TIF_Tip_Expanded": ("Expanded: + every container found, with distance and reach", "แบบขยาย: เพิ่มรายการกล่องทั้งหมดพร้อมระยะและการเข้าถึง"),
 "IGUI_TIF_Tip_MoveAll": ("Move everything from From to To. Stacks first, then free space (rotating when it helps); what does not fit stays.", "ย้ายทุกอย่างจากต้นทางไปปลายทาง เติม Stack ก่อน แล้วหาที่ว่าง (หมุนได้) ของที่ใส่ไม่ได้จะอยู่ที่เดิม"),
 "IGUI_TIF_Tip_Matching": ("Move only the types To already holds. With 'Fill stacks only': only into its existing stacks, never new cells.", "ย้ายเฉพาะชนิดที่ปลายทางมีอยู่แล้ว ถ้าติ๊ก 'เติม Stack เท่านั้น' จะเติมแค่ Stack ที่มี ไม่ใช้ช่องเพิ่ม"),
 "IGUI_TIF_Tip_Selected": ("Move the rows you picked (search results too) to To", "ย้ายรายการที่เลือก (รวมผลการค้นหา) ไปปลายทาง"),
 "IGUI_TIF_Tip_Quick": ("Quick stack: everything you carry goes to the NEAREST box that already holds its type. Locked, favourite, worn and equipped items stay.", "เก็บเข้ากล่องอัตโนมัติ: ของที่พกอยู่จะไปยังกล่องที่ใกล้ที่สุดซึ่งมีของชนิดเดียวกัน ของที่ล็อก ของโปรด และของที่สวมใส่จะไม่ถูกย้าย"),
 "IGUI_TIF_Tip_FillOnly": ("Matching / Quick stack only top up stacks already in the target: no new stack, no new Tetris cells", "ย้ายของที่มี / เก็บเข้ากล่อง จะเติมเฉพาะ Stack ที่มีอยู่ ไม่สร้าง Stack ใหม่ ไม่ใช้ช่อง Tetris เพิ่ม"),
 "IGUI_TIF_Tip_Locate": ("Locate: mark this container in the list and say where it is", "ระบุตำแหน่ง: ไฮไลต์กล่องในรายการและบอกทิศทาง"),
 "IGUI_TIF_Tip_Resize": ("Drag to resize", "ลากเพื่อปรับขนาด"),
 "IGUI_TIF_Tip_Confirm": ("Start moving", "เริ่มย้าย"),
 "IGUI_TIF_Tip_Cancel": ("Do nothing", "ยกเลิก"),
 # why not
 "IGUI_TIF_Why_Off": ("TIF is off on this server.", "แอดมินปิด TIF ในเซิร์ฟเวอร์นี้"),
 "IGUI_TIF_Why_AdminOff": ("Turned off by the server's admin (sandbox).", "แอดมินปิดไว้ (Sandbox)"),
 "IGUI_TIF_Why_Busy": ("Moves are already running (Stop first).", "กำลังย้ายของอยู่ (กดหยุดก่อน)"),
 "IGUI_TIF_Why_Scanning": ("Still looking around.", "กำลังตรวจสอบรอบตัว"),
 "IGUI_TIF_Why_NoSelection": ("Pick rows first (click a row).", "เลือกรายการก่อน (คลิกที่แถว)"),
 "IGUI_TIF_Why_NoSource": ("Choose a From container.", "เลือกกล่องต้นทางก่อน"),
 "IGUI_TIF_Why_NoTarget": ("Choose a To container.", "เลือกกล่องปลายทางก่อน"),
 "IGUI_TIF_Why_Same": ("From and To are the same container.", "ต้นทางและปลายทางเป็นกล่องเดียวกัน"),
 "IGUI_TIF_Why_Unsearched": ("Search that container first (Inventory Tetris).", "ต้องค้นกล่องนั้นก่อน (Inventory Tetris)"),
 "IGUI_TIF_Why_NoTetris": ("Needs Inventory Tetris' stack data for this container.", "ต้องมีข้อมูล Stack ของ Inventory Tetris สำหรับกล่องนี้"),
 "IGUI_TIF_Why_NoEnds": ("Choose From and To first.", "เลือกต้นทางและปลายทางก่อน"),
 "IGUI_TIF_Why_NothingRunning": ("Nothing is moving.", "ไม่มีการย้ายที่กำลังทำ"),
 "IGUI_TIF_Why_noEnds": ("Choose From and To first.", "เลือกต้นทางและปลายทางก่อน"),
 "IGUI_TIF_Why_same": ("From and To are the same container.", "ต้นทางและปลายทางเป็นกล่องเดียวกัน"),
 "IGUI_TIF_Why_unsearched": ("Search that container first (Inventory Tetris).", "ต้องค้นกล่องนั้นก่อน (Inventory Tetris)"),
 # protection / no-room reasons
 "IGUI_TIF_Prot_equipped": ("worn / in hand / hotbar", "สวมใส่ / ถือ / อยู่ใน Hotbar"),
 "IGUI_TIF_Prot_favorite": ("favourite", "ของโปรด"),
 "IGUI_TIF_Prot_locked": ("locked", "ล็อกไว้"),
 "IGUI_TIF_Prot_bagFull": ("a bag with items inside", "กระเป๋าที่มีของอยู่ข้างใน"),
 "IGUI_TIF_Prot_legendary": ("Legendary or better", "ระดับ Legendary ขึ้นไป"),
 "IGUI_TIF_Prot_fresh": ("fresh food", "อาหารสด"),
 "IGUI_TIF_Prot_key": ("a key", "กุญแจ"),
 "IGUI_TIF_Prot_gone": ("no longer there", "ไม่อยู่แล้ว"),
 "IGUI_TIF_Prot_unique": ("one of a kind", "มีข้อมูลเฉพาะตัว"),
 "IGUI_TIF_Prot_weight": ("too heavy for the target", "น้ำหนักเกิน"),
 "IGUI_TIF_Prot_noStack": ("no stack room", "Stack เต็ม"),
 "IGUI_TIF_Prot_cells": ("no Tetris space", "ช่อง Tetris ไม่พอ"),
 "IGUI_TIF_Prot_noTarget": ("no box holds it", "ไม่มีกล่องที่เก็บชนิดนี้"),
 # previews
 "IGUI_TIF_Preview_all": ("Move all", "ย้ายทั้งหมด"),
 "IGUI_TIF_Preview_matching": ("Move matching", "ย้ายเฉพาะของที่มี"),
 "IGUI_TIF_Preview_selected": ("Move selected", "ย้ายรายการที่เลือก"),
 "IGUI_TIF_Preview_quick": ("Quick stack nearby", "เก็บเข้ากล่องใกล้ตัว"),
 # container kinds
 "IGUI_TIF_Kind_inv": ("Your inventory", "Inventory ตัวละคร"),
 "IGUI_TIF_Kind_worn": ("Worn bag", "กระเป๋าที่สวมใส่"),
 "IGUI_TIF_Kind_held": ("Bag in hand", "กระเป๋าที่ถือ"),
 "IGUI_TIF_Kind_bag": ("Bag", "กระเป๋า"),
 "IGUI_TIF_Kind_box": ("Container", "กล่อง / ตู้"),
 "IGUI_TIF_Kind_fridge": ("Fridge / freezer", "ตู้เย็น / ตู้แช่"),
 "IGUI_TIF_Kind_floor": ("Floor", "พื้น"),
 "IGUI_TIF_Kind_vehicle": ("Vehicle", "รถยนต์"),
 "IGUI_TIF_Kind_corpse": ("Zombie corpse", "ศพซอมบี้"),
 "IGUI_TIF_Kind_pcorpse": ("Player corpse", "ศพผู้เล่น"),
 # sorting
 "IGUI_TIF_Sort_distance": ("Distance", "ระยะ"), "IGUI_TIF_Sort_name": ("Name", "ชื่อ"), "IGUI_TIF_Sort_weight": ("Weight", "น้ำหนัก"),
 "IGUI_TIF_Sort_size": ("Size", "ขนาด"), "IGUI_TIF_Sort_tier": ("Tier", "ระดับ"), "IGUI_TIF_Sort_condition": ("Condition", "สภาพ"),
 "IGUI_TIF_Sort_quantity": ("Quantity", "จำนวน"), "IGUI_TIF_Sort_uses": ("Left", "คงเหลือ"), "IGUI_TIF_Sort_freshness": ("Freshness", "ความสด"),
 "IGUI_TIF_Sort_category": ("Category", "หมวด"), "IGUI_TIF_Sort_mod": ("Mod", "ม็อด"), "IGUI_TIF_Sort_recent": ("Newest", "ล่าสุด"),
 "IGUI_TIF_Sort_favorite": ("Favourites", "ของโปรด"),
 # settings
 "IGUI_TIF_Set_Interface": ("Window", "หน้าต่าง"),
 "IGUI_TIF_Set_Sources": ("Look in", "แหล่งที่ตรวจสอบ"),
 "IGUI_TIF_Set_Behaviour": ("Moving", "การย้ายของ"),
}
SET = {
 "showNames": ("Show item names", "แสดงชื่อไอเท็ม", "Names next to the pictures.", "แสดงชื่อข้างรูปไอเท็ม"),
 "showCounts": ("Show counts (xN)", "แสดงจำนวน (xN)", "How many of the same item a row holds.", "จำนวนของชนิดเดียวกันในแถว"),
 "tierColours": ("Tier colours", "สีตามระดับ", "A coloured edge by tier (TWA's scale).", "แถบสีตามระดับไอเท็ม (มาตรฐานของ TWA)"),
 "rememberPos": ("Remember window place", "จดจำตำแหน่งหน้าต่าง", "Open where it was last time.", "เปิดที่ตำแหน่งเดิม"),
 "hotkey": ("Hotkey Ctrl + I", "คีย์ลัด Ctrl + I", "Open / close with Ctrl + I.", "เปิด / ปิดด้วย Ctrl + I"),
 "vanillaButton": ("Button on the inventory", "ปุ่มบน Inventory", "The TIF button in the inventory (next to Dress up).", "ปุ่ม TIF ใน Inventory (ข้างปุ่มแต่งตัว)"),
 "iconSize": ("Item picture size", "ขนาดรูปไอเท็ม", "Pixels (click: bigger, right click: smaller).", "พิกเซล (คลิก: ใหญ่ขึ้น คลิกขวา: เล็กลง)"),
 "scanInv": ("My inventory", "Inventory ตัวละคร", "Items in your main inventory.", "ของใน Inventory หลัก"),
 "scanWorn": ("Worn bags", "กระเป๋าที่สวมใส่", "Backpacks, satchels, belts you wear.", "เป้ กระเป๋าสะพาย เข็มขัดที่สวมอยู่"),
 "scanHeld": ("Bags in hand", "กระเป๋าที่ถือ", "A bag held in a hand.", "กระเป๋าที่ถืออยู่ในมือ"),
 "scanNested": ("Bags inside bags", "กระเป๋าซ้อนในกระเป๋า", "Also bags carried inside other bags.", "รวมกระเป๋าที่อยู่ในกระเป๋าอีกที"),
 "scanBoxes": ("Boxes, shelves, cupboards", "ตู้ กล่อง ชั้นวาง", "World containers.", "ภาชนะในโลก"),
 "scanFridges": ("Fridges and freezers", "ตู้เย็นและตู้แช่", "Cold storage.", "ตู้เย็นและตู้แช่"),
 "scanFloor": ("Items on the floor", "สิ่งของบนพื้น", "What lies on the ground near you.", "ของที่วางบนพื้นใกล้ตัว"),
 "scanVehicles": ("Vehicle storage", "ช่องเก็บของรถยนต์", "Seats, glove box, trunk.", "ที่นั่ง ช่องเก็บของ ท้ายรถ"),
 "scanZombieCorpses": ("Zombie corpses", "ศพซอมบี้", "Look in zombie corpses too.", "ตรวจสอบศพซอมบี้ด้วย"),
 "scanPlayerCorpses": ("Player corpses", "ศพผู้เล่น", "Look in player corpses too.", "ตรวจสอบศพผู้เล่นด้วย"),
 "range": ("Look-around range", "ระยะตรวจสอบ", "Tiles around you (the admin sets the most).", "จำนวนช่องรอบตัว (แอดมินกำหนดค่าสูงสุด)"),
 "fillStackOnly": ("Fill stacks only", "เติม Stack เท่านั้น", "Matching / Quick stack never start a new stack.", "ย้ายของที่มี / เก็บเข้ากล่อง ไม่สร้าง Stack ใหม่"),
 "protectFavorite": ("Protect favourites", "ป้องกันของโปรด", "Automatic moves leave favourites alone.", "การย้ายอัตโนมัติจะไม่แตะของโปรด"),
 "protectLegendary": ("Protect Legendary and better", "ป้องกันของระดับ Legendary ขึ้นไป", "Automatic moves leave Legendary / Prototype items alone.", "การย้ายอัตโนมัติจะไม่แตะของระดับ Legendary / Prototype"),
 "protectFreshFood": ("Protect fresh food", "ป้องกันอาหารสด", "Automatic moves leave fresh food alone.", "การย้ายอัตโนมัติจะไม่แตะอาหารสด"),
 "protectKeys": ("Protect keys", "ป้องกันกุญแจ", "Automatic moves leave keys alone.", "การย้ายอัตโนมัติจะไม่แตะกุญแจ"),
 "stopOnWalk": ("Stop when I walk away", "หยุดเมื่อเดินออก", "Moves stop if you walk off.", "หยุดย้ายเมื่อเดินออกจากจุดเดิม"),
 "stopOnCombat": ("Stop in a fight", "หยุดเมื่อเข้าสู่การต่อสู้", "Moves stop when you aim, attack or are chased.", "หยุดย้ายเมื่อเล็ง โจมตี หรือถูกไล่"),
 "autoWalk": ("Walk to far containers", "เดินไปหากล่องอัตโนมัติ", "Walk to a container that is too far, then move (if the admin allows).", "เดินไปยังกล่องที่ไกลแล้วจึงย้าย (ถ้าแอดมินอนุญาต)"),
 "previewOver": ("Ask before moving more than", "ถามก่อนย้ายเมื่อเกิน", "Show the preview first when a move has more items than this.", "แสดงสรุปก่อนย้ายเมื่อจำนวนชิ้นเกินค่านี้"),
}
for k, (en, th, ten, tth) in SET.items():
    T["IGUI_TIF_Set_" + k] = (en, th)
    T["IGUI_TIF_SetTip_" + k] = (ten, tth)

# ---------------------------------------------------------------- sandbox
NS, PAGE = "HARMONIE_TIF", "HARMONIE_TIF"
SANDBOX = [
 ("EnableTIF", "boolean", True, None, None, "TETRIS IS FUN on", "เปิดใช้ TETRIS IS FUN", "Off: the window does not open for anyone.", "ปิด: ไม่มีใครเปิดหน้าต่างได้"),
 ("MaxScanRadius", "integer", 8, 1, 8, "Most look-around range (tiles)", "ระยะตรวจสอบสูงสุด (ช่อง)", "The farthest a player may set the range (square area, same floor).", "ระยะสูงสุดที่ผู้เล่นตั้งได้ (พื้นที่สี่เหลี่ยม ชั้นเดียวกัน)"),
 ("MaxScannedContainers", "integer", 100, 5, 1000, "Most containers looked at", "จำนวนกล่องสูงสุดที่ตรวจสอบ", "Containers found beyond this are left out of one look-around.", "กล่องที่เกินจำนวนนี้จะไม่ถูกตรวจสอบในแต่ละรอบ"),
 ("AllowQuickStackNearby", "boolean", True, None, None, "Allow Quick stack nearby", "อนุญาต เก็บเข้ากล่องใกล้ตัว", None, None),
 ("AllowAutoWalk", "boolean", False, None, None, "Allow walking to far containers", "อนุญาตให้เดินไปหากล่องอัตโนมัติ", "A player may let TIF walk them to a container that is too far, then move.", "ผู้เล่นตั้งให้ TIF เดินไปยังกล่องที่ไกลแล้วจึงย้ายได้"),
 ("AllowCorpseScanning", "boolean", True, None, None, "Allow looking in corpses", "อนุญาตให้ตรวจสอบศพ", "Players still choose for themselves (off by default).", "ผู้เล่นยังเลือกเปิดเองได้ (ค่าเริ่มต้นปิด)"),
 ("AllowVehicleScanning", "boolean", True, None, None, "Allow looking in vehicles", "อนุญาตให้ตรวจสอบรถยนต์", None, None),
 ("AllowNestedContainerScanning", "boolean", True, None, None, "Allow looking in bags inside bags", "อนุญาตให้ตรวจสอบกระเป๋าซ้อน", None, None),
 ("MaxNestedDepth", "integer", 2, 1, 4, "Bags inside bags: how deep", "ความลึกของกระเป๋าซ้อน", None, None),
 ("AllowAutoPacking", "boolean", True, None, None, "Allow Auto packing (later version)", "อนุญาตการจัดตำแหน่ง Tetris อัตโนมัติ (เวอร์ชันถัดไป)", None, None),
 ("AllowSmartRouting", "boolean", True, None, None, "Allow Smart routing (later version)", "อนุญาต Smart Routing (เวอร์ชันถัดไป)", None, None),
 ("AllowDrainableRefill", "boolean", True, None, None, "Allow Smart refill (later version)", "อนุญาตการเทรวมของใช้ไม่หมด (เวอร์ชันถัดไป)", None, None),
 ("RespectSafehousePermissions", "boolean", True, None, None, "Respect safehouses", "เคารพสิทธิ์ Safehouse", "Moves go through the game's own transfer, which keeps its safehouse rules.", "การย้ายใช้ระบบย้ายของเกม ซึ่งเคารพกฎ Safehouse อยู่แล้ว"),
 ("EnableSharedContainerLabels", "boolean", False, None, None, "Shared container labels (later version)", "ป้ายชื่อกล่องที่ใช้ร่วมกัน (เวอร์ชันถัดไป)", None, None),
 ("EnableDebugLog", "boolean", False, None, None, "Debug log", "Log แบบละเอียด", "Write every scan / search / move step to console.txt.", "บันทึกทุกขั้นตอนลง console.txt"),
]


def check(t):
    t2 = re.sub(r'%\d', '', t)
    assert '%' not in t2, 'bare percent: ' + t


def main():
    ig = {'EN': {}, 'TH': {}}
    for k, (en, th) in T.items():
        check(en); check(th)
        ig['EN'][k], ig['TH'][k] = en, th
        assert set(re.findall(r'%\d', en)) == set(re.findall(r'%\d', th)), k
    sb = {'EN': {"Sandbox_" + PAGE: "HARMONIE - TETRIS IS FUN"}, 'TH': {"Sandbox_" + PAGE: "HARMONIE - TETRIS IS FUN"}}
    opts = ["VERSION = 1,", ""]
    for key, typ, default, lo, hi, en, th, ten, tth in SANDBOX:
        tr = "TIF_" + key
        sb['EN']["Sandbox_" + tr], sb['TH']["Sandbox_" + tr] = en, th
        if ten:
            sb['EN']["Sandbox_" + tr + "_tooltip"], sb['TH']["Sandbox_" + tr + "_tooltip"] = ten, tth
        lines = ["option %s.%s" % (NS, key), "{", "    type = %s," % typ]
        if typ == "integer":
            lines += ["    min = %d," % lo, "    max = %d," % hi, "    default = %d," % default]
        else:
            lines += ["    default = %s," % ("true" if default else "false")]
        lines += ["    page = %s," % PAGE, "    translation = %s," % tr, "}", ""]
        opts += lines
    for lang in ('EN', 'TH'):
        d = os.path.join(MOD, 'lua', 'shared', 'Translate', lang)
        os.makedirs(d, exist_ok=True)
        json.dump(ig[lang], open(os.path.join(d, 'IG_UI.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
        json.dump(sb[lang], open(os.path.join(d, 'Sandbox.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    open(os.path.join(MOD, 'sandbox-options.txt'), 'w', encoding='utf-8').write("\n".join(opts))
    print('EN %d keys, TH %d keys, %d sandbox options' % (len(ig['EN']), len(ig['TH']), len(SANDBOX)))


main()
