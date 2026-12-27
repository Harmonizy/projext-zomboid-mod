# Test server ผ่าน ZeroTier (Windows)

## เจ้าของ server

1. ดับเบิลคลิก `1-setup-zerotier.bat` (ครั้งแรกครั้งเดียว) แล้วใส่ Network ID
   ถ้าขึ้น `ACCESS_DENIED` ให้กด Authorize เครื่องนี้ใน ZeroTier Central
2. ดับเบิลคลิก `2-start-server.bat` ครั้งแรกจะโหลดหลาย GB
   และถามให้ตั้งรหัส **admin** (ห้ามแจก)
   ถ้า Windows Firewall ถามเรื่อง Java ให้กด **Allow** (กด Cancel จะบล็อกคนอื่น)
3. รอ `SERVER STARTED` แล้วส่ง IP / Port / Server password ที่ script แสดงให้คนเทส
4. หยุด server: พิมพ์ `quit` ในหน้าต่าง server (อย่ากดปิดหน้าต่าง เพราะเซฟอาจหาย)

เครื่องนี้ต้องเปิดไว้ตลอดเวลาที่มีคนเล่น

## คนเทส

1. ลง ZeroTier แล้ว Join ด้วย Network ID จากเจ้าของ server
2. รอเจ้าของกด Authorize
3. ใช้เกมเวอร์ชันเดียวกับ server
4. ในเกม: Join > ใส่ IP, Port `16261`, Server password และตั้ง username / password ของตัวเอง
   เกมจะโหลด mod จาก Workshop ให้

## ปรับแต่ง

- เลือก mod: แก้ `mods.txt`
- RAM / จำนวนคน: `2-start-server.bat -MemoryGB 6 -MaxPlayers 12`
- ไม่ต้องเช็กอัปเดต: `2-start-server.bat -SkipUpdate`
- ทุกอย่างอยู่ใน `C:\PZTestServer` (เซฟและ log อยู่ใน `data`) แยกจาก `Zomboid` ปกติ

## เข้าไม่ได้

| อาการ | เช็ก |
|---|---|
| ต่อไม่ติด | ping IP ของ ZeroTier, ทั้งสองเครื่องต้อง Authorized |
| version ไม่ตรง | Steam > Betas ของทุกคนต้องเหมือนกัน แล้วเปิด server ใหม่ให้อัปเดต |
| checksum / ไฟล์ไม่ตรง | ไฟล์ใน `Zomboid\mods` ของคนที่เข้าไม่ตรงกับบน Workshop: อัปโหลดให้ตรงกัน หรือย้าย mod ตัวนั้นออกชั่วคราว |
