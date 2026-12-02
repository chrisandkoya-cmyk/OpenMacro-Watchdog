# PROJECT_STATUS.md — OpenMacro-Watchdog

## สถานะปัจจุบัน
สร้างสคริปต์ AutoHotkey v2 (`OpenMacroWatchdog.ahk`), ไฟล์ตั้งค่าเริ่มต้น (`config.ini`), คู่มือ (`README.md`) และอัปขึ้น GitHub Repo `chrisandkoya-cmyk/OpenMacro-Watchdog` เรียบร้อยแล้ว รอคริสโหลดไปทดสอบบนเครื่อง Windows จริง

## บันทึกการทำงาน (ล่าสุดอยู่บนสุด)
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
