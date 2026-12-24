"""Texts of the Battered Gift Box, its glasses and the red-glow buck (1.8.0).
exec'd by texts_lws.py: adds to T and SANDBOX. (EN, TH)"""
from costumes import SETS as _SETS

T.update({
 "IGUI_LWSGB_OpenBtn": ("Open", "เปิดกล่อง"),
 "IGUI_LWSGB_Wait": ("The boxes are coming...", "กำลังยกกล่องมา..."),
 "IGUI_LWSGB_Title": ("Pick ONE battered box", "เลือกกล่องบู้บี้ 1 ใบ"),
 "IGUI_LWSGB_Hint": ("Click a box to choose it. You keep only what is in that one.", "คลิกกล่องที่อยากได้ ได้ของเฉพาะในกล่องที่เลือก"),
 "IGUI_LWSGB_Sure": ("Sure? Click it again, or press Open this one.", "แน่ใจไหม? คลิกซ้ำ หรือกดปุ่มเปิดใบนี้"),
 "IGUI_LWSGB_PeekTitle": ("Which box do you peek into?", "จะแอบดูกล่องไหน?"),
 "IGUI_LWSGB_PeekHint": ("Click a box: the glasses spend one look.", "คลิกกล่องที่จะดู ใช้แว่นไป 1 ครั้ง"),
 "IGUI_LWSGB_Looks": ("%1 uses", "%1 ครั้ง"),
 "IGUI_LWSGB_PeekStop": ("Put the glasses away", "เก็บแว่น"),
 "IGUI_LWSGB_Pick": ("Open this one!", "เปิดใบนี้!"),
 "IGUI_LWSGB_MusicOn": ("Music: on", "เพลง: เปิด"),
 "IGUI_LWSGB_MusicOff": ("Music: off", "เพลง: ปิด"),
 "IGUI_LWSGB_Later": ("Later", "ไว้ทีหลัง"),
 "IGUI_LWSGB_Close": ("Close", "ปิด"),
 "IGUI_LWSGB_Again": ("Open another (%1)", "เปิดอีกกล่อง (%1)"),
 "IGUI_LWSGB_Wear": ("Wear it now", "สวมเลย"),
 "IGUI_LWSGB_CallBuck": ("Call it out", "เรียกออกมาเลย"),
 "IGUI_LWSGB_Odds": ("In each box", "โอกาสในแต่ละกล่อง"),
 "IGUI_LWSGB_Shake": ("What is in there...?", "ข้างในมีอะไรน้า...?"),
 "IGUI_LWSGB_Skip": ("Click to open it now", "คลิกเพื่อเปิดทันที"),
 "IGUI_LWSGB_Cookie": ("Bonus: 1 cookie", "ของแถม: คุกกี้ 1 ชิ้น"),
 "IGUI_LWSGB_Coal": ("A lump of coal", "ถ่าน 1 ก้อน"),
 "IGUI_LWSGB_Where_piece": ("In your wardrobe now (Dress tab). It stays yours after death.", "อยู่ในตู้เสื้อผ้าแล้ว (แท็บแต่งตัว) ตายแล้วไม่หาย"),
 "IGUI_LWSGB_Where_buck": ("Your new pet: it follows you and lights the dark red around it.", "สัตว์เลี้ยงตัวใหม่ของคุณ เดินตามและส่องแสงสีแดงรอบตัวในที่มืด"),
 "IGUI_LWSGB_Where_coal": ("Somebody was naughty this year. It is in your inventory.", "ปีนี้ใครดื้อกันนะ ถ่านอยู่ในตัวคุณแล้ว เอาไปใช้กับเตาหลอมได้"),
 "IGUI_LWSGB_YouGot": ("From the gift box: %1", "ได้จากกล่องของขวัญ: %1"),
 "IGUI_LWSGB_Got": ("You got %1 x %2 (event window > Open gifts)", "ได้รับ %2 จำนวน %1 (หน้าต่างกิจกรรม > แท็บเปิดของขวัญ)"),
 "IGUI_LWSGB_NeedBox": ("The glasses look into a gift box: you have no gift box to open.", "แว่นนี้ไว้ส่องกล่องของขวัญ ตอนนี้คุณไม่มีกล่องให้เปิด"),
 "IGUI_LWSGB_No_NoBox": ("You have no gift box.", "คุณไม่มีกล่องของขวัญ"),
 "IGUI_LWSGB_No_NoGlasses": ("You have no peeking glasses.", "คุณไม่มีแว่นตาแอบดู"),
 "IGUI_LWSGB_No_PeekLimit": ("You may not look into any more of these three.", "กล่องชุดนี้แอบดูเพิ่มไม่ได้แล้ว"),
 "IGUI_LWSGB_No_NoSession": ("These boxes are gone. Open the gift box again.", "กล่องชุดนี้หมดอายุแล้ว เปิดใหม่อีกครั้ง"),
 "IGUI_LWSGB_No_Failed": ("It could not be opened. Your gift box is still there.", "เปิดไม่สำเร็จ กล่องของขวัญยังอยู่ครบ"),
 "IGUI_LWSGB_No_NoAnswer": ("The server does not answer. Your gift box is safe: try again.", "เซิร์ฟเวอร์ไม่ตอบ กล่องของขวัญยังอยู่ ลองใหม่อีกครั้ง"),
 "IGUI_LWSGB_Tip_Peek": ("Peeking Glasses: click them, then a box, to see what is inside. Up to %1 of these three. One pair works %2 times.", "แว่นตาแอบดู: คลิกแว่น แล้วคลิกกล่องที่อยากดู ชุดนี้ดูได้ไม่เกิน %1 ใบ แว่น 1 อันใช้ได้ %2 ครั้ง"),
 "IGUI_LWSGB_Tip_NoGlasses": ("Needs the Peeking Glasses (from the admins, or traded for event items in the event window).", "ต้องมีแว่นตาแอบดู (แอดมินแจก หรือแลกด้วยของอีเวนต์ในหน้าต่างกิจกรรม)"),
 "IGUI_LWSGB_Tip_PeekDone": ("You already looked into as many of these as you may.", "ชุดนี้แอบดูครบจำนวนแล้ว"),
 "IGUI_LWSGB_Tip_Pick": ("Uses up one gift box. The other two boxes are lost.", "ใช้กล่องของขวัญ 1 กล่อง อีก 2 ใบจะหายไป"),
 "IGUI_LWSGB_Tip_Music": ("The Christmas and suspense music, on this computer only.", "เพลงคริสต์มาสและเพลงระทึก เฉพาะเครื่องนี้"),
 "IGUI_LWSGB_Tip_Later": ("Nothing is used up. The same three boxes wait for you.", "ยังไม่เสียกล่อง กล่อง 3 ใบเดิมจะรออยู่"),
 "IGUI_LWSGB_Tip_Wear": ("Puts it on right away.", "ใส่ให้ทันที"),
 "IGUI_LWSGB_Tip_Again": ("Three new boxes.", "กล่องชุดใหม่ 3 ใบ"),
 "IGUI_LWSGB_Tier_common": ("Common", "ธรรมดา"),
 "IGUI_LWSGB_Tier_rare": ("Rare", "หายาก"),
 "IGUI_LWSGB_Tier_epic": ("Epic", "สุดหายาก"),
 "IGUI_LWSGB_Tier_legend": ("LEGENDARY", "ตำนาน"),
 "IGUI_LWSGB_Tier_coal": ("Naughty list", "เด็กดื้อ"),
 "IGUI_LWSGB_TierShort_common": ("Common", "ธรรมดา"),
 "IGUI_LWSGB_TierShort_rare": ("Rare", "หายาก"),
 "IGUI_LWSGB_TierShort_epic": ("Epic", "สุดหายาก"),
 "IGUI_LWSGB_TierShort_legend": ("Glow buck", "กวางเรืองแสง"),
 "IGUI_LWSGB_TierShort_coal": ("Coal", "ถ่าน"),
 "IGUI_LWS_DeerFoodInfo": ("The buck eats plants: fruit, berries, vegetables and greens, not rotten.", "กวางกินพืช: ผลไม้ เบอร์รี่ ผัก และผักใบ ที่ยังไม่เน่า"),
 "IGUI_LWS_Msg_DeerNoPlant": ("You carry no fruit or vegetable the buck can eat.", "คุณไม่มีผลไม้หรือผักที่กวางกินได้"),
 "IGUI_LWS_PetAbility_deer": ("Glows red: it lights the dark around it for you and your friends.", "เรืองแสงแดง: ส่องที่มืดรอบตัวให้คุณและเพื่อนเห็นทาง"),
})
_by = {}
for _s, (_t, _en, _th) in _SETS.items():
    _by.setdefault(_t, []).append((_en, _th))
def _names(t, i): return ", ".join(x[i] for x in _by[t])
T["IGUI_LWS_Guide_Gift_Title"] = ("Battered Gift Box", "กล่องของขวัญบู้บี้")
T["IGUI_LWS_Guide_Gift_Body"] = (
 "A gacha item the admins give at events. Event window > Open gifts (or Gacha items tab, pick it, Open): three battered boxes stand before you, already packed. Click the one you want, click it again (or Open this one) and it is yours. The other two are gone and nobody learns what was in them. Every box comes with a cookie. Close the window before that and the same three wait for you: nothing is used up.\n"
 "Inside: costume pieces made from the game's own clothes, as fashion. Common: " + _names("common", 0) + ". Rare: " + _names("rare", 0) + ". Epic: " + _names("epic", 0) + ". Legendary: a pet buck that glows red. And now and then a lump of coal. The window shows the chance of each on this server. While the box shakes, its light tells how good it is: white, blue, purple, red. The same piece can come twice: trade it.\n"
 "Peeking Glasses (also given by admins) look into a box before you choose: click the glasses on the floor, then a box. One pair works twice (sandbox), also over two gift boxes.",
 "ไอเท็มกาชาที่แอดมินแจกตอนมีกิจกรรม เปิดได้ที่หน้าต่างกิจกรรม > แท็บเปิดของขวัญ (หรือแท็บไอเท็มกาชา เลือกกล่อง แล้วกดเปิดกล่อง) จะมีกล่องบู้บี้ 3 ใบที่ใส่ของไว้แล้วมาอยู่ตรงหน้า คลิกใบที่อยากได้ แล้วคลิกซ้ำ (หรือกดเปิดใบนี้) ของในใบนั้นเป็นของคุณ อีก 2 ใบหายไปโดยไม่บอกว่าข้างในคืออะไร ทุกกล่องแถมคุกกี้ 1 ชิ้น ถ้าปิดหน้าต่างก่อนเลือก กล่อง 3 ใบเดิมจะรออยู่ ไม่เสียกล่อง\n"
 "ข้างในมี: ชิ้นส่วนชุดแฟนซีจากเสื้อผ้าของเกม เป็นแฟชั่น ธรรมดา: " + _names("common", 1) + " หายาก: " + _names("rare", 1) + " สุดหายาก: " + _names("epic", 1) + " ตำนาน: กวางตัวผู้เรืองแสงแดง และนานๆ ครั้งเป็นถ่าน 1 ก้อน ในหน้าต่างบอกโอกาสของเซิร์ฟเวอร์นี้ ระหว่างกล่องสั่น สีของแสงบอกระดับของ: ขาว ฟ้า ม่วง แดง ได้ชิ้นซ้ำได้ เอาไปแลกกับเพื่อนได้\n"
 "แว่นตาแอบดู (แอดมินแจกเช่นกัน) ใช้ดูของในกล่องก่อนเลือก คลิกรูปแว่นที่พื้น แล้วคลิกกล่อง แว่น 1 อันใช้ได้ 2 ครั้ง (ปรับใน sandbox) เก็บครั้งที่เหลือไว้ใช้กับกล่องชุดหน้าได้")

def _sb(k, en, th, ten, tth):
    SANDBOX["Sandbox_LifeWithStyle_" + k] = (en, th)
    SANDBOX["Sandbox_LifeWithStyle_" + k + "_tooltip"] = (ten, tth)
_w = ("How often this comes out of a gift box, next to the other four gift numbers (their share of the sum; as they are, the five add up to 100, so each is a percent). 0 = never.",
      "ความถี่ที่จะออกจากกล่องของขวัญ เทียบกับอีก 4 ค่า (คิดเป็นสัดส่วนของผลรวม ค่าเริ่มต้นทั้งห้ารวมกันได้ 100 จึงเท่ากับเปอร์เซ็นต์) 0 = ไม่ออกเลย")
_sb("GiftCommon", "Gift box: common costumes", "กล่องของขวัญ: ชุดธรรมดา", _w[0] + " " + _names("common", 0) + ".", _w[1] + " " + _names("common", 1))
_sb("GiftRare", "Gift box: rare costumes", "กล่องของขวัญ: ชุดหายาก", _w[0] + " " + _names("rare", 0) + ".", _w[1] + " " + _names("rare", 1))
_sb("GiftEpic", "Gift box: epic costumes", "กล่องของขวัญ: ชุดสุดหายาก", _w[0] + " " + _names("epic", 0) + ".", _w[1] + " " + _names("epic", 1))
_sb("GiftBuck", "Gift box: red-glow buck (pet)", "กล่องของขวัญ: กวางเรืองแสงแดง (สัตว์เลี้ยง)", *_w)
_sb("GiftCoal", "Gift box: coal", "กล่องของขวัญ: ถ่าน", *_w)
_sb("GiftPeekBoxes", "Boxes the glasses may look into", "จำนวนกล่องที่แว่นแอบดูได้", "How many of the three boxes a player may look into before choosing. Each look spends one use of the Peeking Glasses. 3 = the player can know them all.", "ในกล่อง 3 ใบ แอบดูก่อนเลือกได้กี่ใบ ดูใบละใช้แว่น 1 ครั้ง 3 = รู้ได้ทุกใบ")
_sb("GiftGlassesUses", "Uses of one pair of Peeking Glasses", "แว่นตาแอบดู 1 อันใช้ได้กี่ครั้ง", "How many looks one pair has before it is used up.", "แว่น 1 อันส่องกล่องได้กี่ครั้งก่อนหมด")
_sb("DeerLight", "The red-glow buck shines", "กวางเรืองแสงส่องแสง", "The gift box's pet buck gives off red light that everyone near it sees. Off: an ordinary buck.", "กวางจากกล่องของขวัญส่องแสงสีแดงที่ทุกคนใกล้ๆ เห็น ปิด: เป็นกวางธรรมดา")
_sb("DeerLightRadius", "The buck's light, radius (tiles)", "รัศมีแสงของกวาง (ช่อง)", "How far its red light reaches.", "แสงสีแดงส่องไกลกี่ช่อง")
