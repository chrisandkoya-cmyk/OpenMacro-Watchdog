# PROJECT_STATUS.md — OpenMacro-Watchdog

## สถานะปัจจุบัน
แก้บั๊กคลิกปุ่ม `Save` ไม่โดนใน `Advanced Settings` (กรองเฉพาะปุ่มที่มองเห็นด้วย `ControlGetVisible` + เปลี่ยน `ClickControlByMouse` ไปใช้ `WinGetClientPos` ให้ตรงกึ่งกลางปุ่ม 100%) และ Push ขึ้น GitHub เรียบร้อยแล้ว

## บันทึกการทำงาน (ล่าสุดอยู่บนสุด)
### 2026-12-02 07:05 — Antigravity
- ✅ เสร็จแล้ว:
  - แก้ `FindBottomSaveButton()` ให้เช็ก `ControlGetVisible()` เพื่อไม่ไปเลือกปุ่ม `Save` ที่ซ่อนอยู่บนแท็บอื่น (`Auto Totem`, `Webhook` ฯลฯ)
  - แก้ `ClickControlByMouse()` จาก `WinGetPos` เป็น `WinGetClientPos` เพราะ `ControlGetPos` ใน AHK v2 อ้างอิง Client Area (ของเดิมเลยคลิกสูงกว่าปุ่ม ~31px) พร้อมเพิ่ม Log พิกัดที่คลิกจริง
- 📝 ไฟล์ที่แก้: `OpenMacroWatchdog.ahk`, `PROJECT_STATUS.md`
- ⏳ ค้าง/ขั้นถัดไป: รอคริสโหลดเวอร์ชันล่าสุดไปทดสอบปุ่ม `Save` บน Windows PC

### 2026-12-02 06:57 — Antigravity
- ✅ เสร็จแล้ว:
  - เพิ่มรูปเทมเพลต `assets/fishing_rods_header.png` (82x19px) สำหรับตรวจว่าหน้าต่างกระเป๋าเปิดจริงแล้ว
  - อัปเดต `ClickRodBuffInRoblox()` ให้เรียก `WaitForBagOpened()` หลังคลิกกระเป๋า ถ้ายังไม่เจอหน้า `Fishing Rods` จะวนกดกระเป๋าใหม่สูงสุด 5 ครั้ง
  - แก้ `FindBottomSaveButton()` เอาตัวกรองเฉพาะ `Button` ออก เพื่อให้จับปุ่ม `Save` แบบ `Static` โหมดมืดได้ พร้อมใช้คลิกเมาส์จริงและเพิ่มแผนสำรองคลิกปุ่ม `X` ปิด `Advanced Settings`
  - ตั้งดีเลย์ห่างแต่ละขั้นเป็น `2000ms` (`StepDelayMs=2000`, `BagOpenDelayMs=2000`, `DelayAfterOkMs=2000`) ในทั้งสคริปต์และ `config.ini`
- 📝 ไฟล์ที่แก้: `OpenMacroWatchdog.ahk`, `config.ini`, `assets/fishing_rods_header.png`, `PROJECT_STATUS.md`
- ⏳ ค้าง/ขั้นถัดไป: รอคริสโหลดเวอร์ชันล่าสุดไปทดสอบซ้ำบน Windows PC

### 2026-12-02 06:41 — Antigravity
- ✅ เสร็จแล้ว:
  - เพิ่มฟังก์ชัน `FocusAndClickRoblox()` เพื่อโฟกัสและคลิกกลางหน้าต่าง Roblox (50%, 45%) หลบโซนเมนูด้านบนและแถบด้านล่าง ก่อนกด `Numpad1`
  - เรียกใช้ทั้งใน `DoFixAndStart()` (ก่อนกด `Numpad1` เริ่มมาโคร) และ `DoHourlyBuffSwitch()` (ก่อนกด `Numpad1` หยุดมาโคร)
- 📝 ไฟล์ที่แก้: `OpenMacroWatchdog.ahk`, `PROJECT_STATUS.md`
- ⏳ ค้าง/ขั้นถัดไป: รอคริสดึงอัปเดตล่าสุดไปทดสอบบน Windows PC

### 2026-12-02 06:38 — Antigravity
- ✅ เสร็จแล้ว:
  - เพิ่มรูปเทมเพลตกระเป๋า `assets/equipment_bag.png` (ตัดเฉพาะข้อความ `Equipment Bag` 60x40px จากภาพที่คริสส่งให้)
  - อัปเดต `DoHourlyBuffSwitch()` ให้รอตกปลาตัวปัจจุบันเสร็จก่อน (`WaitForCurrentFishToFinish` ตรวจยอด `Caught + Lost` ใน `OpenMacro XTernal`) แล้วค่อยกด `Numpad1` และยืนยันว่า `Status: OFF` ก่อนทำขั้นต่อไป
  - อัปเดต `ClickRodBuffInRoblox()` ให้ใช้ `ImageSearch` (`WaitAndClickEquipmentBag`) มองหารูปกระเป๋าในโซนแถบล่างของ Roblox พอเจอถึงคลิกเปิดกระเป๋า
  - เพิ่มค่า `WaitFishTimeoutSec`, `WaitBagTimeoutSec`, `BagSearchVariation` ใน `config.ini` และอัปเดต `README.md`
- 📝 ไฟล์ที่แก้: `OpenMacroWatchdog.ahk`, `config.ini`, `README.md`, `assets/equipment_bag.png`, `PROJECT_STATUS.md`
- ⏳ ค้าง/ขั้นถัดไป: รอคริสดึงอัปเดตล่าสุดไปเทสจริงบน Windows PC

### 2026-12-02 06:22 — Antigravity
- ✅ เสร็จแล้ว:
  - สร้าง GitHub Repository ใหม่ `chrisandkoya-cmyk/OpenMacro-Watchdog`
  - เขียนสคริปต์ `OpenMacroWatchdog.ahk` (AutoHotkey v2) รองรับ 2 ระบบหลัก:
    1. เฝ้าดู `Status: OFF` ของ `OpenMacro XTernal` แล้วกด `Numpad3` → รอ `Main.ahk` → กด `OK` → กด `Numpad1`
    2. สลับบัพ `Prismatic/Serenity` ↔ `Fortuitous` ทุก 60 นาที (คลิกไอคอนในกระเป๋า Roblox + เปลี่ยน `Lullaby Mode` ใน `Advanced Settings` + กด Save + ปิด + `3 -> OK -> 1`)
  - เพิ่มหน้าต่าง Control Panel พร้อมปุ่มทดสอบ 2 ระบบ, ตัวนับถอยหลัง, ระบบตั้งพิกัดด้วยคีย์ลัด (`Ctrl+F1`, `Ctrl+F2`) และระบบ Log
  - สร้าง `config.ini`, `.gitignore`, `README.md` และ `PROJECT_STATUS.md`
- 📝 ไฟล์ที่แก้: `OpenMacroWatchdog.ahk`, `config.ini`, `.gitignore`, `README.md`, `PROJECT_STATUS.md`
- ⏳ ค้าง/ขั้นถัดไป: รอคริสโหลดไปรันบน Windows PC, ตั้งพิกัด 2 ไอคอนด้วย `Ctrl+F1` / `Ctrl+F2` และทดสอบปุ่ม `ทดสอบ: 3 -> OK -> 1` กับ `ทดสอบ: สลับบัพตอนนี้` หากมีจุดไหนต้องปรับจังหวะดีเลย์หรือการคลิกให้แจ้งกลับมาปรับแก้ได้ทันที
