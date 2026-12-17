#!/usr/bin/env python3
"""HARMONIE - Survivor Collection: texts (EN / TH) + sandbox options.
Writes 42/media/lua/shared/Translate/{EN,TH}/{IG_UI,ContextMenu,Sandbox}.json and
42/media/sandbox-options.txt. Edit here, run it."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
M = os.path.join(HERE, '..', '42', 'media')
TR = os.path.join(M, 'lua', 'shared', 'Translate')

CATS = {
 'insects': ('Insects', 'แมลง', 'Bugs and grubs found by foraging.', 'แมลงและตัวอ่อนที่หาได้จากการหาของ', 'boredom goes down', 'ความเบื่อลดลง'),
 'fish': ('Fish', 'ปลา', 'Every kind of fish you can catch whole.', 'ปลาทุกชนิดที่ตกได้ทั้งตัว', 'stress goes down', 'ความเครียดลดลง'),
 'animal': ('Animal products', 'ผลิตภัณฑ์จากสัตว์', 'Feathers, eggs, milk, wool, bones and teeth.', 'ขนนก ไข่ นม ขนแกะ กระดูก ฟัน', 'tiredness goes down slowly', 'ความเหนื่อยล้าลดลงช้าๆ'),
 'skulls': ('Skulls', 'หัวกะโหลก', 'The skull of every animal you can hunt or raise.', 'หัวกะโหลกของสัตว์ทุกชนิดที่ล่าหรือเลี้ยงได้', 'unhappiness goes down', 'ความไม่มีความสุขลดลง'),
 'herbs': ('Herbs', 'สมุนไพร', 'Fresh herbs from foraging and gardens.', 'สมุนไพรสดจากการหาของและแปลงผัก', 'pain goes down a little', 'ความเจ็บปวดลดลงเล็กน้อย'),
 'wild': ('Wild food', 'อาหารป่า', 'Berries, mushrooms, rose hips, acorns, pine cones.', 'เบอร์รี่ เห็ด ผลกุหลาบ ลูกโอ๊ก ลูกสน', 'boredom and unhappiness go down', 'ความเบื่อและความไม่มีความสุขลดลง'),
 'ground': ('Ground resources', 'ทรัพยากรตามพื้น', 'Stones, flint, branches, twigs, clay, logs.', 'หิน หินเหล็กไฟ กิ่งไม้ กิ่งเล็ก ดินเหนียว ท่อนซุง', 'tiredness goes down slowly', 'ความเหนื่อยล้าลดลงช้าๆ'),
 'toys': ("Kids' toys", 'ของเล่นเด็ก', 'Dice, dolls, toy cars, yo-yos, crayons and more.', 'ลูกเต๋า ตุ๊กตา รถของเล่น โยโย่ สีเทียน และอื่นๆ', 'boredom goes down fast', 'ความเบื่อลดลงเร็ว'),
 'plush': ('Plushies', 'ตุ๊กตาผ้า', 'Spiffo, teddy bears and every plush friend.', 'สปิฟโฟ หมีเท็ดดี้ และตุ๊กตาผ้าทุกตัว', 'stress and unhappiness go down', 'ความเครียดและความไม่มีความสุขลดลง'),
 'keyrings': ('Key rings', 'พวงกุญแจ', 'Every decorated key ring.', 'พวงกุญแจลายต่างๆ ทุกแบบ', 'unhappiness goes down', 'ความไม่มีความสุขลดลง'),
 'junk': ('Useless things', 'ของไร้ประโยชน์', 'Things that do nothing for survival.', 'ของที่ไม่ช่วยอะไรในการเอาชีวิตรอด', 'boredom goes down', 'ความเบื่อลดลง'),
 'watches': ('Watches', 'นาฬิกา', 'Every wrist and pocket watch (either hand counts).', 'นาฬิกาข้อมือและนาฬิกาพกทุกแบบ (ข้างไหนก็ได้)', 'tiredness goes down slowly', 'ความเหนื่อยล้าลดลงช้าๆ'),
 'jewelry': ('Jewellery', 'เครื่องประดับ', 'Rings, necklaces, earrings, bracelets, piercings.', 'แหวน สร้อยคอ ต่างหู กำไล เครื่องประดับเจาะ', 'unhappiness goes down fast', 'ความไม่มีความสุขลดลงเร็ว'),
 'underwear': ('Underwear', 'ชุดชั้นใน', 'Every kind of underwear.', 'ชุดชั้นในทุกแบบ', 'discomfort goes down', 'ความอึดอัดลดลง'),
}
EN = {
 'IGUI_COL_Title': 'Survivor Collection', 'IGUI_COL_Points': 'Survival points: %1',
 'IGUI_COL_Tab_collection': 'Collection', 'IGUI_COL_Tab_exchange': 'Exchange', 'IGUI_COL_Tab_shop': 'Vending machine', 'IGUI_COL_Tab_guide': 'Guide',
 'IGUI_COL_Refresh': 'Refresh', 'IGUI_COL_RefreshTip': 'Look again at what you carry (the lists do not refresh by themselves).',
 'IGUI_COL_Group_all': 'All', 'IGUI_COL_Group_nature': 'Nature', 'IGUI_COL_Group_forage': 'Foraging', 'IGUI_COL_Group_keepsake': 'Keepsakes', 'IGUI_COL_Group_wear': 'Wearables',
 'IGUI_COL_Filter_all': 'All', 'IGUI_COL_Filter_missing': 'Missing', 'IGUI_COL_Filter_have': 'Have', 'IGUI_COL_Filter_new': 'Can hand in',
 'IGUI_COL_Categories': 'Categories', 'IGUI_COL_CatHead': '%1 (%2 / %3)',
 'IGUI_COL_HandInAll': 'Hand in all new (%1)', 'IGUI_COL_HandInAllTip': 'Every carried item that fills an empty slot goes in at once (favourites, worn and equipped items stay).',
 'IGUI_COL_SlotHave': 'in your collection', 'IGUI_COL_SlotCan': 'you carry one: click to hand it in (+1 survival point)', 'IGUI_COL_SlotMissing': 'not found yet',
 'IGUI_COL_NoneShown': 'Nothing to show with this filter.',
 'IGUI_COL_BuffLine': 'Full category: %1', 'IGUI_COL_BuffLocked': '%1 more to go', 'IGUI_COL_BuffForever': 'Complete: the buff stays with you.',
 'IGUI_COL_BuffOnFor': 'Working: %1 real minute(s) left', 'IGUI_COL_BuffCooldown': 'Resting: ready again in %1 real minute(s)', 'IGUI_COL_BuffReady': 'Complete: ready to use.',
 'IGUI_COL_UseBuff': 'Use buff', 'IGUI_COL_UseBuffTip': 'Starts this category\'s buff for a while; then it rests before it can be used again.',
 'IGUI_COL_ExchangeHead': 'Exchange -- you have %1 survival point(s) (%2 earned in all)', 'IGUI_COL_Cost': '%1 point(s)', 'IGUI_COL_Get': 'Get',
 'IGUI_COL_ExchangeEmpty': 'The server has no exchange list.',
 'IGUI_COL_ShopFree': 'A free vending machine', 'IGUI_COL_ShopFreeText': 'Make it your shop: put the things you want to sell into it, then set what each one trades for -- any items, how many, several ways to pay, bundles, or survival points. Only you can take items out; buyers pay through this window and their payment lands in the machine.',
 'IGUI_COL_ShopOf': "%1's vending machine", 'IGUI_COL_OfferHead': '%1x %2', 'IGUI_COL_InStock': 'In stock: %1', 'IGUI_COL_PayWith': 'Pay with: %1', 'IGUI_COL_Pay': 'Pay',
 'IGUI_COL_NoOffers': 'Nothing on sale yet.', 'IGUI_COL_PricePoints': '%1 survival point(s)', 'IGUI_COL_Currency': 'Currency', 'IGUI_COL_SurvivalPoints': 'Survival points',
 'IGUI_COL_InMachine': 'In the machine', 'IGUI_COL_Count': '%1 in it', 'IGUI_COL_OnSale': 'on sale', 'IGUI_COL_MachineEmpty': 'Empty. Put things into the machine (like any container), then press Refresh.',
 'IGUI_COL_Save': 'Save prices', 'IGUI_COL_SaveTip': 'Nothing changes for buyers until you save.', 'IGUI_COL_GiveUp': 'Give it up', 'IGUI_COL_GiveUpTip': 'The machine is free again (its items stay in it).',
 'IGUI_COL_Editor': 'Prices', 'IGUI_COL_EditorHelp': 'Pick an item on the left to sell it. Each offer can have up to 5 ways to pay; each way can ask for up to 5 things at once (a bundle).',
 'IGUI_COL_EditorFor': 'Prices: %1', 'IGUI_COL_Sell': 'Sell this', 'IGUI_COL_PerSale': 'Per sale: %1', 'IGUI_COL_StopSelling': 'Stop selling',
 'IGUI_COL_Options': 'Ways to pay (the buyer picks one)', 'IGUI_COL_OptionN': 'Option %1', 'IGUI_COL_AddItem': '+ item', 'IGUI_COL_AddItemTip': 'Pick an item you carry as part of this price.',
 'IGUI_COL_AddPoints': '+ points', 'IGUI_COL_AddCurrency': '+ %1', 'IGUI_COL_RemoveOption': 'Remove option', 'IGUI_COL_AddOption': '+ another way to pay', 'IGUI_COL_AddOptionTip': 'For example 3 nails OR 1 tape.',
 'IGUI_COL_PickHead': 'Pick an item (from what you carry):', 'IGUI_COL_PickNone': 'You carry nothing to pick.',
 'IGUI_COL_HandedIn': '%1 added to the collection (+%2)', 'IGUI_COL_HandedInAll': '%1 item(s) added to the collection (+%2)', 'IGUI_COL_NothingNew': 'Nothing new to hand in',
 'IGUI_COL_CatDone': 'Category complete: %1', 'IGUI_COL_Got': 'Got %1 (-%2 points)', 'IGUI_COL_BuffOn': '%1 buff on for %2 min',
 'IGUI_COL_Claimed': 'This vending machine is your shop now', 'IGUI_COL_Unclaimed': 'The vending machine is free again', 'IGUI_COL_OffersSaved': '%1 offer(s) saved',
 'IGUI_COL_Bought': 'Bought %1x %2', 'IGUI_COL_Sold': '%1 bought %2 from your machine',
 'IGUI_COL_Why_gone': 'That item is not on you any more', 'IGUI_COL_Why_notCollect': 'That is not a collection item', 'IGUI_COL_Why_have': 'Already in your collection',
 'IGUI_COL_Why_fav': 'Favourite items are kept', 'IGUI_COL_Why_equipped': 'Equipped items are kept', 'IGUI_COL_Why_worn': 'Worn items are kept', 'IGUI_COL_Why_attached': 'Items on the hotbar are kept',
 'IGUI_COL_Why_remove': 'Could not take the item', 'IGUI_COL_Why_points': 'Not enough survival points', 'IGUI_COL_Why_notDone': 'The category is not complete yet',
 'IGUI_COL_Why_cooldown': 'The buff is still resting', 'IGUI_COL_Why_off': 'The server has vending machines switched off', 'IGUI_COL_Why_noMachine': 'The vending machine is not there',
 'IGUI_COL_Why_far': 'Stand next to the machine', 'IGUI_COL_Why_owned': 'This machine belongs to %1', 'IGUI_COL_Why_maxShops': 'You already run %1 machine(s)',
 'IGUI_COL_Why_notOwner': 'Only the owner can do that', 'IGUI_COL_Why_noOffer': 'That offer is gone', 'IGUI_COL_Why_own': 'This is your own machine',
 'IGUI_COL_Why_sold': 'Not enough left in the machine', 'IGUI_COL_Why_price': 'You do not carry that price', 'IGUI_COL_Why_currency': 'Not enough money',
 'IGUI_COL_Guide_1': 'Collection: 14 categories of vanilla items -- insects, fish, animal products, skulls, herbs, wild food, ground resources, toys, plushies, key rings, useless things, watches, jewellery and underwear. Each slot is one kind of item.',
 'IGUI_COL_Guide_2': 'Hand an item in from the Collection tab (a gold frame = you carry one), with "Hand in all new", or from the item\'s right-click. The item is used up. Favourite, worn, equipped and hotbar items are never taken.',
 'IGUI_COL_Guide_3': 'Every item handed in gives survival points (1 each by default). Spend them in the Exchange tab, as a price in a player\'s vending machine, or in any other mod that uses them.',
 'IGUI_COL_Guide_4': 'A complete category gives a small buff (shown under its slots). By default it stays with you for good; a server can make it a buff you start yourself, which then rests for a while.',
 'IGUI_COL_Guide_5': 'Vending machines: right-click a vending machine to make it your shop. Fill it like a container, set the prices in this window (items, several ways to pay, bundles, survival points), Save. Only you can take items out; buyers pay here and their payment goes into the machine.',
 'IGUI_COL_Guide_6': 'The collection belongs to your username on this server. The lists do not refresh by themselves: press Refresh after you pick things up.',
 'IGUI_COL_GuideMode2': 'On this server a category buff lasts %1 real minutes, then rests %2 real minutes.',
}
TH = {
 'IGUI_COL_Title': 'คอลเลกชันผู้รอดชีวิต', 'IGUI_COL_Points': 'แต้มเอาชีวิตรอด: %1',
 'IGUI_COL_Tab_collection': 'คอลเลกชัน', 'IGUI_COL_Tab_exchange': 'แลกของ', 'IGUI_COL_Tab_shop': 'ตู้ขายของ', 'IGUI_COL_Tab_guide': 'คู่มือ',
 'IGUI_COL_Refresh': 'รีเฟรช', 'IGUI_COL_RefreshTip': 'ดูของที่พกอยู่อีกครั้ง (รายการไม่รีเฟรชเอง)',
 'IGUI_COL_Group_all': 'ทั้งหมด', 'IGUI_COL_Group_nature': 'ธรรมชาติ', 'IGUI_COL_Group_forage': 'หาของ', 'IGUI_COL_Group_keepsake': 'ของสะสม', 'IGUI_COL_Group_wear': 'ของสวมใส่',
 'IGUI_COL_Filter_all': 'ทั้งหมด', 'IGUI_COL_Filter_missing': 'ยังไม่มี', 'IGUI_COL_Filter_have': 'มีแล้ว', 'IGUI_COL_Filter_new': 'ส่งได้',
 'IGUI_COL_Categories': 'หมวด', 'IGUI_COL_CatHead': '%1 (%2 / %3)',
 'IGUI_COL_HandInAll': 'ส่งของใหม่ทั้งหมด (%1)', 'IGUI_COL_HandInAllTip': 'ของที่พกอยู่ทุกชิ้นที่ช่องยังว่างจะถูกส่งทีเดียว (ของโปรด ของที่สวมและที่ถืออยู่จะไม่ถูกส่ง)',
 'IGUI_COL_SlotHave': 'อยู่ในคอลเลกชันแล้ว', 'IGUI_COL_SlotCan': 'คุณพกอยู่: คลิกเพื่อส่ง (+1 แต้ม)', 'IGUI_COL_SlotMissing': 'ยังหาไม่เจอ',
 'IGUI_COL_NoneShown': 'ไม่มีอะไรตรงกับตัวกรองนี้',
 'IGUI_COL_BuffLine': 'ครบหมวด: %1', 'IGUI_COL_BuffLocked': 'อีก %1 ชิ้น', 'IGUI_COL_BuffForever': 'ครบแล้ว: บัฟติดตัวตลอด',
 'IGUI_COL_BuffOnFor': 'กำลังทำงาน: เหลือ %1 นาทีจริง', 'IGUI_COL_BuffCooldown': 'กำลังพัก: ใช้ได้อีกใน %1 นาทีจริง', 'IGUI_COL_BuffReady': 'ครบแล้ว: พร้อมใช้',
 'IGUI_COL_UseBuff': 'ใช้บัฟ', 'IGUI_COL_UseBuffTip': 'เปิดบัฟของหมวดนี้ช่วงหนึ่ง แล้วต้องพักก่อนจะใช้ได้อีก',
 'IGUI_COL_ExchangeHead': 'แลกของ -- คุณมี %1 แต้ม (ได้มาทั้งหมด %2)', 'IGUI_COL_Cost': '%1 แต้ม', 'IGUI_COL_Get': 'แลก',
 'IGUI_COL_ExchangeEmpty': 'เซิร์ฟเวอร์ไม่มีรายการแลกของ',
 'IGUI_COL_ShopFree': 'ตู้ขายของที่ยังว่าง', 'IGUI_COL_ShopFreeText': 'ทำให้เป็นร้านของคุณ: ใส่ของที่จะขายลงในตู้ แล้วตั้งว่าแต่ละชิ้นแลกด้วยอะไร -- ของอะไรก็ได้ กี่ชิ้น จ่ายได้หลายแบบ เป็นชุด หรือแต้มเอาชีวิตรอด มีแค่คุณที่หยิบของออกได้ ผู้ซื้อจ่ายผ่านหน้าต่างนี้ และของที่จ่ายจะเข้าไปอยู่ในตู้',
 'IGUI_COL_ShopOf': 'ตู้ขายของของ %1', 'IGUI_COL_OfferHead': '%1x %2', 'IGUI_COL_InStock': 'มีในตู้: %1', 'IGUI_COL_PayWith': 'จ่ายด้วย: %1', 'IGUI_COL_Pay': 'จ่าย',
 'IGUI_COL_NoOffers': 'ยังไม่มีของขาย', 'IGUI_COL_PricePoints': '%1 แต้ม', 'IGUI_COL_Currency': 'เงิน', 'IGUI_COL_SurvivalPoints': 'แต้มเอาชีวิตรอด',
 'IGUI_COL_InMachine': 'ของในตู้', 'IGUI_COL_Count': 'มี %1', 'IGUI_COL_OnSale': 'วางขาย', 'IGUI_COL_MachineEmpty': 'ว่างอยู่ ใส่ของลงในตู้ (เหมือนกล่องทั่วไป) แล้วกดรีเฟรช',
 'IGUI_COL_Save': 'บันทึกราคา', 'IGUI_COL_SaveTip': 'ผู้ซื้อจะเห็นราคาใหม่หลังกดบันทึก', 'IGUI_COL_GiveUp': 'เลิกเป็นเจ้าของ', 'IGUI_COL_GiveUpTip': 'ตู้จะว่างอีกครั้ง (ของข้างในยังอยู่)',
 'IGUI_COL_Editor': 'ราคา', 'IGUI_COL_EditorHelp': 'เลือกของทางซ้ายเพื่อวางขาย ของแต่ละชิ้นตั้งวิธีจ่ายได้ถึง 5 แบบ แต่ละแบบขอของได้ถึง 5 อย่างพร้อมกัน (เป็นชุด)',
 'IGUI_COL_EditorFor': 'ราคา: %1', 'IGUI_COL_Sell': 'วางขายชิ้นนี้', 'IGUI_COL_PerSale': 'ต่อการขาย: %1', 'IGUI_COL_StopSelling': 'เลิกขาย',
 'IGUI_COL_Options': 'วิธีจ่าย (ผู้ซื้อเลือกได้ 1 แบบ)', 'IGUI_COL_OptionN': 'แบบที่ %1', 'IGUI_COL_AddItem': '+ ของ', 'IGUI_COL_AddItemTip': 'เลือกของที่คุณพกอยู่มาเป็นส่วนหนึ่งของราคานี้',
 'IGUI_COL_AddPoints': '+ แต้ม', 'IGUI_COL_AddCurrency': '+ %1', 'IGUI_COL_RemoveOption': 'ลบแบบนี้', 'IGUI_COL_AddOption': '+ วิธีจ่ายอีกแบบ', 'IGUI_COL_AddOptionTip': 'เช่น ตะปู 3 ตัว หรือ เทป 1 ม้วน',
 'IGUI_COL_PickHead': 'เลือกของ (จากที่คุณพกอยู่):', 'IGUI_COL_PickNone': 'คุณไม่ได้พกอะไรให้เลือก',
 'IGUI_COL_HandedIn': 'เพิ่ม %1 เข้าคอลเลกชันแล้ว (+%2)', 'IGUI_COL_HandedInAll': 'เพิ่ม %1 ชิ้นเข้าคอลเลกชันแล้ว (+%2)', 'IGUI_COL_NothingNew': 'ไม่มีของใหม่ให้ส่ง',
 'IGUI_COL_CatDone': 'ครบหมวด: %1', 'IGUI_COL_Got': 'ได้ %1 (-%2 แต้ม)', 'IGUI_COL_BuffOn': 'บัฟ %1 ทำงาน %2 นาที',
 'IGUI_COL_Claimed': 'ตู้นี้เป็นร้านของคุณแล้ว', 'IGUI_COL_Unclaimed': 'ตู้ว่างอีกครั้ง', 'IGUI_COL_OffersSaved': 'บันทึก %1 รายการแล้ว',
 'IGUI_COL_Bought': 'ซื้อ %1x %2 แล้ว', 'IGUI_COL_Sold': '%1 ซื้อ %2 จากตู้ของคุณ',
 'IGUI_COL_Why_gone': 'ของชิ้นนั้นไม่อยู่กับคุณแล้ว', 'IGUI_COL_Why_notCollect': 'ของชิ้นนี้ไม่ใช่ของในคอลเลกชัน', 'IGUI_COL_Why_have': 'มีในคอลเลกชันแล้ว',
 'IGUI_COL_Why_fav': 'ของโปรดจะไม่ถูกส่ง', 'IGUI_COL_Why_equipped': 'ของที่ถืออยู่จะไม่ถูกส่ง', 'IGUI_COL_Why_worn': 'ของที่สวมอยู่จะไม่ถูกส่ง', 'IGUI_COL_Why_attached': 'ของบนฮอตบาร์จะไม่ถูกส่ง',
 'IGUI_COL_Why_remove': 'หยิบของไม่ได้', 'IGUI_COL_Why_points': 'แต้มไม่พอ', 'IGUI_COL_Why_notDone': 'หมวดนี้ยังไม่ครบ',
 'IGUI_COL_Why_cooldown': 'บัฟยังพักอยู่', 'IGUI_COL_Why_off': 'เซิร์ฟเวอร์ปิดระบบตู้ขายของ', 'IGUI_COL_Why_noMachine': 'ไม่เจอตู้ขายของ',
 'IGUI_COL_Why_far': 'ยืนใกล้ตู้ก่อน', 'IGUI_COL_Why_owned': 'ตู้นี้เป็นของ %1', 'IGUI_COL_Why_maxShops': 'คุณมีตู้อยู่แล้ว %1 ตู้',
 'IGUI_COL_Why_notOwner': 'เจ้าของเท่านั้นที่ทำได้', 'IGUI_COL_Why_noOffer': 'รายการนั้นไม่มีแล้ว', 'IGUI_COL_Why_own': 'นี่คือตู้ของคุณเอง',
 'IGUI_COL_Why_sold': 'ของในตู้เหลือไม่พอ', 'IGUI_COL_Why_price': 'คุณไม่มีของที่ใช้จ่าย', 'IGUI_COL_Why_currency': 'เงินไม่พอ',
 'IGUI_COL_Guide_1': 'คอลเลกชัน: ไอเท็ม vanilla 14 หมวด -- แมลง ปลา ผลิตภัณฑ์จากสัตว์ หัวกะโหลก สมุนไพร อาหารป่า ทรัพยากรตามพื้น ของเล่นเด็ก ตุ๊กตาผ้า พวงกุญแจ ของไร้ประโยชน์ นาฬิกา เครื่องประดับ และชุดชั้นใน แต่ละช่องคือของ 1 ชนิด',
 'IGUI_COL_Guide_2': 'ส่งของได้จากแท็บคอลเลกชัน (กรอบสีทอง = คุณพกอยู่) ปุ่ม "ส่งของใหม่ทั้งหมด" หรือคลิกขวาที่ของ ของที่ส่งจะหายไป ของโปรด ของที่สวม ที่ถือ และบนฮอตบาร์จะไม่ถูกเอาไป',
 'IGUI_COL_Guide_3': 'ส่งของแต่ละชิ้นได้แต้มเอาชีวิตรอด (ค่าเริ่มต้นชิ้นละ 1) ใช้แลกของในแท็บแลกของ ใช้จ่ายในตู้ขายของของผู้เล่น หรือในม็อดอื่นที่ใช้แต้มนี้',
 'IGUI_COL_Guide_4': 'หมวดที่ครบให้บัฟเล็กๆ (บอกไว้ใต้ช่อง) ค่าเริ่มต้นติดตัวตลอด เซิร์ฟเวอร์ตั้งให้เป็นบัฟที่กดใช้เองแล้วต้องพักก็ได้',
 'IGUI_COL_Guide_5': 'ตู้ขายของ: คลิกขวาที่ตู้ขายของเพื่อทำเป็นร้านของคุณ ใส่ของเหมือนกล่อง ตั้งราคาในหน้าต่างนี้ (ของ วิธีจ่ายหลายแบบ เป็นชุด แต้ม) แล้วกดบันทึก มีแค่คุณที่หยิบของออกได้ ผู้ซื้อจ่ายที่นี่และของที่จ่ายจะเข้าไปอยู่ในตู้',
 'IGUI_COL_Guide_6': 'คอลเลกชันผูกกับชื่อผู้ใช้ของคุณบนเซิร์ฟเวอร์นี้ รายการไม่รีเฟรชเอง: กดรีเฟรชหลังเก็บของ',
 'IGUI_COL_GuideMode2': 'บนเซิร์ฟเวอร์นี้ บัฟหมวดทำงาน %1 นาทีจริง แล้วพัก %2 นาทีจริง',
}
for cid, (en, th, tipE, tipT, buffE, buffT) in CATS.items():
    EN['IGUI_COL_Cat_' + cid] = en; TH['IGUI_COL_Cat_' + cid] = th
    EN['IGUI_COL_CatTip_' + cid] = tipE; TH['IGUI_COL_CatTip_' + cid] = tipT
    EN['IGUI_COL_Buff_' + cid] = buffE; TH['IGUI_COL_Buff_' + cid] = buffT
CM = {'EN': {'ContextMenu_COL_HandIn': 'Hand in to the collection (%1)', 'ContextMenu_COL_Shop': "%1's vending machine", 'ContextMenu_COL_MyShop': 'My vending machine', 'ContextMenu_COL_Claim': 'Make this vending machine my shop'},
      'TH': {'ContextMenu_COL_HandIn': 'ส่งเข้าคอลเลกชัน (%1)', 'ContextMenu_COL_Shop': 'ตู้ขายของของ %1', 'ContextMenu_COL_MyShop': 'ตู้ขายของของฉัน', 'ContextMenu_COL_Claim': 'ทำตู้นี้เป็นร้านของฉัน'}}
B, I, D, S = 'boolean', 'integer', 'double', 'string'
OPTS = [
 ('Enabled', B, True, None, None, 'On', 'เปิดใช้', 'Switch the collection, the exchange and the vending machines on.', 'เปิดคอลเลกชัน การแลกของ และตู้ขายของ'),
 ('PointsPerItem', I, 1, 0, 100, 'Survival points per item handed in', 'แต้มต่อของที่ส่ง 1 ชิ้น', 'Each new slot filled gives this many survival points.', 'ช่องใหม่ที่ส่งของเข้าแต่ละช่องได้แต้มเท่านี้'),
 ('BuffMode', I, 1, 1, 2, 'Category buff: 1 = for good, 2 = start it yourself', 'บัฟหมวด: 1 = ติดตัวตลอด, 2 = กดใช้เอง', '1: a complete category\'s buff stays on for good. 2: the player starts it (Use buff), it lasts Buff minutes, then rests Cooldown minutes.', '1: หมวดที่ครบให้บัฟติดตัวตลอด 2: ผู้เล่นกดใช้เอง ทำงานตามนาทีบัฟ แล้วพักตามนาทีคูลดาวน์'),
 ('BuffStrength', D, 1.0, 0.0, 5.0, 'Category buff strength', 'ความแรงของบัฟหมวด', 'Multiplies every category buff. 0 = no buffs.', 'คูณบัฟทุกหมวด 0 = ไม่มีบัฟ'),
 ('BuffMinutes', I, 30, 1, 600, 'Buff length (mode 2, real minutes)', 'ระยะเวลาบัฟ (แบบ 2, นาทีจริง)', 'How long a started buff lasts in mode 2.', 'บัฟที่กดใช้ในแบบ 2 อยู่ได้นานเท่านี้'),
 ('BuffCooldownMinutes', I, 120, 0, 6000, 'Buff rest (mode 2, real minutes)', 'เวลาพักบัฟ (แบบ 2, นาทีจริง)', 'After a buff ends it rests this long before it can be started again.', 'หลังบัฟหมด ต้องพักเท่านี้ก่อนจะกดใช้ได้อีก'),
 ('ExchangeList', S, 'Base.Bandage 3/Base.Pills 5/Base.Disinfectant 6/Base.Antibiotics 15/Base.Battery 4/Base.Matches 2/Base.Lighter 6/Base.WaterBottle 2/Base.TinnedBeans 3/Base.CannedCorn 3/Base.Needle 4/Base.Thread 3/Base.SewingKit 10/Base.DuctTape 5/Base.Nails 2/Base.Screws 2/Base.Torch 8/Base.Hammer 12/Base.Saw 12/Base.Axe 25', None, None,
  'Exchange list', 'รายการแลกของ', 'What survival points buy: the item type, a space, the cost; "/" between items. Example: Base.Bandage 3/Base.Axe 25', 'ของที่แลกด้วยแต้มได้: ชนิดไอเท็ม เว้นวรรค ราคา คั่นแต่ละรายการด้วย "/" เช่น Base.Bandage 3/Base.Axe 25'),
 ('VendingEnabled', B, True, None, None, 'Player vending machines', 'ตู้ขายของของผู้เล่น', 'Players may make a vending machine their shop.', 'ผู้เล่นทำตู้ขายของเป็นร้านของตัวเองได้'),
 ('VendingPoints', B, True, None, None, 'Vending: survival points as a price', 'ตู้ขายของ: ใช้แต้มเป็นราคาได้', 'Shop owners may ask for survival points.', 'เจ้าของร้านขอแต้มเอาชีวิตรอดเป็นราคาได้'),
 ('VendingMaxOffers', I, 20, 1, 100, 'Vending: offers per machine', 'ตู้ขายของ: จำนวนรายการต่อตู้', 'How many items one machine may sell.', 'ตู้หนึ่งตู้ขายของได้กี่รายการ'),
 ('VendingMaxPerMachine', I, 1, 0, 50, 'Vending: machines per player', 'ตู้ขายของ: จำนวนตู้ต่อผู้เล่น', 'How many machines one player may own. 0 = no limit. Admins have no limit.', 'ผู้เล่นหนึ่งคนเป็นเจ้าของตู้ได้กี่ตู้ 0 = ไม่จำกัด แอดมินไม่จำกัด'),
]
NS = 'HARMONIE_Collection'
lines = ['VERSION = 1,', '']
sbE, sbT = {}, {}
for name, typ, dflt, lo, hi, nE, nT, tE, tT in OPTS:
    lines.append('option %s.%s' % (NS, name)); lines.append('{')
    lines.append('    type = %s,' % typ)
    if typ == B: lines.append('    default = %s,' % ('true' if dflt else 'false'))
    else:
        lines.append('    default = %s,' % dflt)
        if lo is not None: lines.append('    min = %s,' % lo); lines.append('    max = %s,' % hi)
    lines.append('    page = %s,' % NS); lines.append('    translation = %s_%s,' % (NS, name))
    lines.append('}'); lines.append('')
    sbE['Sandbox_%s_%s' % (NS, name)] = nE; sbT['Sandbox_%s_%s' % (NS, name)] = nT
    sbE['Sandbox_%s_%s_tooltip' % (NS, name)] = tE; sbT['Sandbox_%s_%s_tooltip' % (NS, name)] = tT
sbE['Sandbox_' + NS] = 'HARMONIE - Survivor Collection'; sbT['Sandbox_' + NS] = 'HARMONIE - คอลเลกชันผู้รอดชีวิต'
open(os.path.join(M, 'sandbox-options.txt'), 'w', encoding='utf-8').write('\n'.join(lines))
assert set(EN) == set(TH), set(EN) ^ set(TH)
for lang, ig, sb in (('EN', EN, sbE), ('TH', TH, sbT)):
    d = os.path.join(TR, lang); os.makedirs(d, exist_ok=True)
    json.dump(ig, open(os.path.join(d, 'IG_UI.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    json.dump(CM[lang], open(os.path.join(d, 'ContextMenu.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
    json.dump(sb, open(os.path.join(d, 'Sandbox.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=4)
print('texts', len(EN), 'options', len(OPTS))
