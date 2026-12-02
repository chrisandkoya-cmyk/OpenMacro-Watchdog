#Requires AutoHotkey v2.0
#SingleInstance Force

; ============================================================================
; OpenMacro Watchdog v1.0
; หน้าที่หลัก:
;   1. เฝ้าดูสถานะของ OpenMacro XTernal ถ้าขึ้น Status: OFF เกินเวลาที่ตั้ง
;      จะกด Numpad3 -> รอหน้าต่าง Main.ahk -> กด OK -> กด Numpad1 อัตโนมัติ
;   2. สลับบัพ Lullaby (Prismatic/Serenity <-> Fortuitous) ทุกๆ 1 ชั่วโมง
;      ทั้งการคลิกเปลี่ยนไอคอนในกระเป๋า Roblox และเปลี่ยนใน Advanced Settings
; ============================================================================

SetTitleMatchMode(2)
CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")

; --- ค่าคงที่และเส้นทางไฟล์ ---
global CONFIG_FILE := A_ScriptDir "\config.ini"
global LOG_FILE := A_ScriptDir "\watchdog.log"
global BAG_IMG_FILE := A_ScriptDir "\assets\equipment_bag.png"
global BAG_OPEN_IMG_FILE := A_ScriptDir "\assets\fishing_rods_header.png"
global BAG_IMG_HALF_W := 30
global BAG_IMG_HALF_H := 20
global MACRO_WIN_TITLE := "OpenMacro XTernal"
global ADV_WIN_TITLE := "Advanced Settings"
global MSG_WIN_TITLE := "Main.ahk"
global ROBLOX_WIN_TITLE := "ahk_exe RobloxPlayerBeta.exe"
global MODE_PRISMATIC := "Prismatic/Serenity"
global MODE_FORTUITOUS := "Fortuitous"

; --- ตัวแปรสถานะการทำงาน ---
global isWatching := false
global isBusy := false
global offStartTick := 0
global lastRecoverTick := 0
global nextBuffSwitchTick := 0
global cachedStatusCtrl := ""
global logLines := []

; --- ตัวแปรค่าตั้งต้น (จะโหลดทับจาก config.ini) ---
global cfgOffDelaySec := 5
global cfgRecoverCooldownSec := 15
global cfgBuffEnabled := 1
global cfgBuffIntervalMin := 60
global cfgCurrentMode := MODE_PRISMATIC
global cfgFortuitousRelX := -1.0
global cfgFortuitousRelY := -1.0
global cfgPrismaticRelX := -1.0
global cfgPrismaticRelY := -1.0
global cfgKeyStart := "Numpad1"
global cfgKeyFix := "Numpad3"
global cfgDelayAfterOkMs := 2000
global cfgBagOpenDelayMs := 2000
global cfgStepDelayMs := 2000
global cfgWaitFishTimeoutSec := 90
global cfgWaitBagTimeoutSec := 20
global cfgBagSearchVariation := 65

; โหลดค่าตั้งค่าจากไฟล์ก่อนสร้างหน้าต่าง
LoadConfig()

; ============================================================================
; สร้างหน้าต่างควบคุมหลัก (Control Panel)
; ============================================================================
global mainGui := Gui("-MaximizeBox", "OpenMacro Watchdog v1.0")
mainGui.BackColor := "181825"
mainGui.SetFont("s9 cCDD6F4", "Segoe UI")

; ส่วนแสดงสถานะหลัก
mainGui.AddGroupBox("x12 y10 w376 h118 c89B4FA", "สถานะระบบ")
mainGui.AddText("x24 y32 w115", "สถานะ Watchdog:")
global txtWatchState := mainGui.AddText("x145 y32 w230 cF9E2AF", "พักอยู่ (กด F8 เพื่อเริ่ม)")

mainGui.AddText("x24 y54 w115", "สถานะ OpenMacro:")
global txtMacroState := mainGui.AddText("x145 y54 w230 cA6ADC8", "กำลังตรวจสอบ...")

mainGui.AddText("x24 y76 w115", "โหมดบัพปัจจุบัน:")
global ddlCurrentMode := mainGui.AddDropDownList("x145 y72 w225 Choose1", [MODE_PRISMATIC, MODE_FORTUITOUS])
ddlCurrentMode.OnEvent("Change", OnModeDropdownChanged)

mainGui.AddText("x24 y102 w115", "เปลี่ยนบัพอีกใน:")
global txtBuffCountdown := mainGui.AddText("x145 y102 w230 cA6E3A1", "--:--")

; ส่วนตั้งค่าเวลาและตัวเลือก
mainGui.AddGroupBox("x12 y136 w376 h92 c89B4FA", "ตั้งค่าเวลา")
mainGui.AddText("x24 y160 w145", "รอ OFF ก่อนกู้คืน (วินาที):")
global edtOffDelay := mainGui.AddEdit("x175 y156 w55 Number c11111B BackgroundCDD6F4", cfgOffDelaySec)

mainGui.AddText("x245 y160 w75", "ทุกกี่นาที:")
global edtBuffMin := mainGui.AddEdit("x322 y156 w50 Number c11111B BackgroundCDD6F4", cfgBuffIntervalMin)

global chkBuffEnabled := mainGui.AddCheckBox("x24 y190 w235 cCDD6F4 Checked" cfgBuffEnabled, "เปิดระบบสลับบัพอัตโนมัติตามเวลา")
global btnSaveCfg := mainGui.AddButton("x272 y186 w100 h26", "บันทึกค่า")
btnSaveCfg.OnEvent("Click", (*) => SaveUiSettings())

; ส่วนตั้งพิกัดไอคอนในกระเป๋า Roblox
mainGui.AddGroupBox("x12 y236 w376 h84 c89B4FA", "พิกัดไอคอนในกระเป๋า Roblox (ชี้เมาส์แล้วกดคีย์ลัด)")
mainGui.AddText("x24 y260 w165", "ปุ่ม Fortuitous (Ctrl+F1):")
global txtPosFort := mainGui.AddText("x195 y260 w180", "")

mainGui.AddText("x24 y286 w165", "ปุ่ม Prismatic (Ctrl+F2):")
global txtPosPris := mainGui.AddText("x195 y286 w180", "")

; ปุ่มควบคุมหลักและปุ่มทดสอบ
global btnToggle := mainGui.AddButton("x12 y328 w184 h34", "▶ เริ่มเฝ้าดู (F8)")
btnToggle.OnEvent("Click", (*) => ToggleWatchdog())

global btnResetTimer := mainGui.AddButton("x204 y328 w184 h34", "รีเซ็ตเวลานับบัพ")
btnResetTimer.OnEvent("Click", (*) => ResetBuffTimer(true))

global btnTestRecover := mainGui.AddButton("x12 y368 w184 h30", "ทดสอบ: 3 -> OK -> 1")
btnTestRecover.OnEvent("Click", (*) => RunManualRecover())

global btnTestBuff := mainGui.AddButton("x204 y368 w184 h30", "ทดสอบ: สลับบัพตอนนี้")
btnTestBuff.OnEvent("Click", (*) => RunManualBuffSwitch())

; กล่องบันทึกเหตุการณ์ (Log)
mainGui.AddGroupBox("x12 y406 w376 h140 c89B4FA", "ประวัติการทำงานล่าสุด (F9 = ปิดโปรแกรม)")
global edtLog := mainGui.AddEdit("x22 y426 w356 h110 ReadOnly Multi VScroll cCDD6F4 Background11111B", "")

mainGui.OnEvent("Close", (*) => ExitApp())

; อัปเดตค่าเริ่มต้นลง UI
SyncUiFromConfig()
mainGui.Show("w400 h558")

AddLog("เปิดโปรแกรมพร้อมใช้งาน (กด F8 เพื่อเริ่มเฝ้าดู)")

; เริ่มตัวจับเวลาตรวจสอบทุก 1 วินาที
SetTimer(WatchdogTick, 1000)

; ============================================================================
; คีย์ลัดควบคุมโปรแกรม (Hotkeys)
; ============================================================================
F8::ToggleWatchdog()
F9::ExitApp()
^F1::CalibrateIconPosition("Fortuitous")
^F2::CalibrateIconPosition("Prismatic")

; ============================================================================
; ลูปหลักทำงานทุก 1 วินาที
; ============================================================================
WatchdogTick() {
    global isWatching, isBusy, offStartTick, lastRecoverTick
    global nextBuffSwitchTick, cfgOffDelaySec, cfgRecoverCooldownSec, cfgBuffEnabled

    ; อ่านสถานะ OpenMacro ปัจจุบันมาแสดงบนหน้าจอตลอดเวลา
    macroStatus := GetMacroStatus()
    UpdateMacroStatusLabel(macroStatus)

    ; อัปเดตตัวเลขนับถอยหลังเปลี่ยนบัพ
    UpdateBuffCountdownLabel()

    ; ถ้าพักระบบอยู่ หรือกำลังทำงานขั้นตอนอัตโนมัติอยู่ ให้ข้ามรอบนี้
    if (!isWatching || isBusy) {
        return
    }

    now := A_TickCount

    ; 1) ตรวจสอบว่าถึงเวลาสลับบัพหรือยัง
    if (cfgBuffEnabled && nextBuffSwitchTick > 0 && now >= nextBuffSwitchTick) {
        DoHourlyBuffSwitch()
        return
    }

    ; 2) ตรวจสอบสถานะ OFF ของ OpenMacro
    if (StrLower(macroStatus) == "off") {
        if (offStartTick == 0) {
            offStartTick := now
            AddLog("ตรวจพบ Status: OFF — เริ่มนับถอยหลังกู้คืน " cfgOffDelaySec " วินาที")
        }

        elapsedOffSec := (now - offStartTick) / 1000.0
        elapsedCooldownSec := (now - lastRecoverTick) / 1000.0

        if (elapsedOffSec >= cfgOffDelaySec && elapsedCooldownSec >= cfgRecoverCooldownSec) {
            DoAutoRecover()
        }
    } else {
        ; ถ้าไม่ได้ OFF แล้ว ให้ล้างตัวจับเวลา OFF
        if (offStartTick != 0) {
            offStartTick := 0
        }
    }
}

; ============================================================================
; ฟีเจอร์ที่ 1: กู้คืนมาโครเมื่อขึ้น Status: OFF (3 -> OK -> 1)
; ============================================================================
DoAutoRecover() {
    global isBusy, offStartTick, lastRecoverTick

    isBusy := true
    offStartTick := 0
    lastRecoverTick := A_TickCount

    try {
        AddLog("เริ่มกู้คืนมาโคร: กด Fix -> OK -> Start")
        ok := DoFixAndStart()
        if (ok) {
            AddLog("กู้คืนมาโครสำเร็จ!")
        } else {
            AddLog("กู้คืนไม่สมบูรณ์ — จะลองใหม่อีกครั้งเมื่อครบคูลดาวน์")
        }
    } catch as err {
        AddLog("เกิดข้อผิดพลาดตอนกู้คืน: " err.Message)
    } finally {
        isBusy := false
    }
}

; ฟังก์ชันกลางสำหรับกด Numpad3 -> รอ Main.ahk -> กด OK -> กด Numpad1
DoFixAndStart() {
    global cfgKeyFix, cfgKeyStart, cfgDelayAfterOkMs, cfgStepDelayMs, MSG_WIN_TITLE

    ; ขั้นที่ 1: กดปุ่ม Fix Roblox (Numpad3)
    AddLog("กำลังกด " cfgKeyFix " (Fix Roblox)...")
    SendMacroKey(cfgKeyFix)

    ; ขั้นที่ 2: รอหน้าต่างแจ้งเตือน Main.ahk เด้งขึ้นมา
    msgHwnd := WinWait(MSG_WIN_TITLE " ahk_class #32770", "", 10)
    if (!msgHwnd) {
        msgHwnd := WinWait(MSG_WIN_TITLE, "", 2)
    }

    if (msgHwnd) {
        Sleep(250)
        AddLog("พบหน้าต่าง Main.ahk — กำลังกดปุ่ม OK")
        try {
            ControlClick("Button1", msgHwnd)
        }
        Sleep(300)
        ; ถ้าหน้าต่างยังไม่ปิด ให้โฟกัสแล้วกด Enter ซ้ำ
        if (WinExist("ahk_id " msgHwnd)) {
            try {
                WinActivate(msgHwnd)
                WinWaitActive(msgHwnd, "", 2)
                SendEvent("{Enter}")
            }
        }
        WinWaitClose("ahk_id " msgHwnd, "", 5)
    } else {
        AddLog("ไม่พบหน้าต่าง Main.ahk ภายใน 12 วินาที (ข้ามไปกด Start)")
    }

    ; ขั้นที่ 3: คลิกโฟกัสในหน้า Roblox ก่อน แล้วเว้น 2 วิ ค่อยกด Start Macro (Numpad1)
    Sleep(cfgDelayAfterOkMs)
    FocusAndClickRoblox()
    Sleep(cfgStepDelayMs)
    AddLog("กำลังกด " cfgKeyStart " (Start Macro)...")
    SendMacroKey(cfgKeyStart)

    ; ขั้นที่ 4: ตรวจสอบผลลัพธ์ว่าสถานะเปลี่ยนจาก OFF แล้วหรือยัง
    Sleep(cfgStepDelayMs)
    afterStatus := GetMacroStatus()
    AddLog("สถานะหลังเริ่มใหม่: " afterStatus)
    return (StrLower(afterStatus) != "off" && afterStatus != "ไม่พบหน้าต่าง")
}

; ============================================================================
; ฟีเจอร์ที่ 2: สลับบัพทุกๆ 1 ชม. (Prismatic/Serenity <-> Fortuitous)
; ============================================================================
DoHourlyBuffSwitch() {
    global isBusy, cfgCurrentMode, MODE_PRISMATIC, MODE_FORTUITOUS, BAG_IMG_FILE, BAG_OPEN_IMG_FILE
    global cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY
    global cfgKeyStart, cfgWaitFishTimeoutSec, cfgStepDelayMs, offStartTick, lastRecoverTick

    ; กำหนดโหมดเป้าหมายที่จะสลับไป
    targetMode := (cfgCurrentMode == MODE_PRISMATIC) ? MODE_FORTUITOUS : MODE_PRISMATIC

    ; ตรวจสอบว่ามีไฟล์รูปกระเป๋าและรูปหน้าต่าง Fishing Rods ครบหรือไม่
    if (!FileExist(BAG_IMG_FILE)) {
        AddLog("ไม่พบไฟล์รูปกระเป๋า: " BAG_IMG_FILE)
        ResetBuffTimer(false)
        return
    }
    if (!FileExist(BAG_OPEN_IMG_FILE)) {
        AddLog("ไม่พบไฟล์รูปหน้าต่างกระเป๋า: " BAG_OPEN_IMG_FILE)
        ResetBuffTimer(false)
        return
    }

    ; ตรวจสอบว่าตั้งพิกัดไอคอนเป้าหมายไว้แล้วหรือยัง
    if (targetMode == MODE_FORTUITOUS && (cfgFortuitousRelX < 0 || cfgFortuitousRelY < 0)) {
        AddLog("ยังไม่ได้ตั้งพิกัดปุ่ม Fortuitous! (กด Ctrl+F1 เพื่อตั้งค่า)")
        ResetBuffTimer(false)
        return
    }
    if (targetMode == MODE_PRISMATIC && (cfgPrismaticRelX < 0 || cfgPrismaticRelY < 0)) {
        AddLog("ยังไม่ได้ตั้งพิกัดปุ่ม Prismatic! (กด Ctrl+F2 เพื่อตั้งค่า)")
        ResetBuffTimer(false)
        return
    }

    isBusy := true
    offStartTick := 0

    try {
        AddLog("=== เริ่มสลับบัพเป็น: " targetMode " ===")

        ; ขั้นที่ 1: รอให้ตกปลาตัวปัจจุบันเสร็จก่อน (ถ้ามาโครกำลังรันอยู่)
        curStatus := GetMacroStatus()
        if (StrLower(curStatus) != "off" && curStatus != "ไม่พบหน้าต่าง") {
            WaitForCurrentFishToFinish(cfgWaitFishTimeoutSec)

            ; ขั้นที่ 2: คลิกหน้า Roblox ก่อน แล้วกด Numpad1 เพื่อสั่งหยุดมาโครให้เป็น Status: OFF
            if (StrLower(GetMacroStatus()) != "off") {
                FocusAndClickRoblox()
                Sleep(cfgStepDelayMs)
                AddLog("กด " cfgKeyStart " เพื่อหยุดมาโครให้เป็น Status: OFF...")
                SendMacroKey(cfgKeyStart)
                if (!WaitUntilMacroOff(5000)) {
                    ; ลองกดซ้ำอีก 1 ครั้งถ้ายังไม่ OFF
                    FocusAndClickRoblox()
                    Sleep(cfgStepDelayMs)
                    AddLog("ยังไม่ OFF — ลองกด " cfgKeyStart " ซ้ำอีกครั้ง...")
                    SendMacroKey(cfgKeyStart)
                    if (!WaitUntilMacroOff(3000)) {
                        AddLog("ไม่สามารถทำให้มาโครเป็น Status: OFF ได้ — ยกเลิกรอบนี้")
                        ResetBuffTimer(false)
                        return
                    }
                }
            }
            AddLog("ยืนยันสถานะเป็น Status: OFF แล้ว")
            Sleep(cfgStepDelayMs)
        }

        ; ขั้นที่ 3: มองหารูปกระเป๋าใน Roblox -> กดจนเจอหน้า Fishing Rods -> คลิกเปลี่ยนไอคอนบัพ
        if (!ClickRodBuffInRoblox(targetMode)) {
            AddLog("สลับไอคอนใน Roblox ไม่สำเร็จ — ยกเลิกรอบนี้")
            ResetBuffTimer(false)
            return
        }

        ; ขั้นที่ 4: เปลี่ยน Lullaby Mode ใน Advanced Settings ของ OpenMacro
        if (!SwitchLullabyModeInMacro(targetMode)) {
            AddLog("เปลี่ยนโหมดใน Advanced Settings ไม่สำเร็จ — ยกเลิกรอบนี้")
            ResetBuffTimer(false)
            return
        }

        ; บันทึกโหมดปัจจุบันใหม่ลง config และ UI
        cfgCurrentMode := targetMode
        SaveConfig()
        SyncModeDropdown()

        ; ขั้นที่ 5: กด Numpad3 -> OK -> คลิก Roblox -> กด Numpad1 เพื่อเริ่มตกปลาต่อ
        Sleep(cfgStepDelayMs)
        DoFixAndStart()
        lastRecoverTick := A_TickCount
        ResetBuffTimer(false)
        AddLog("=== สลับบัพเป็น " targetMode " เสร็จสมบูรณ์ ===")
    } catch as err {
        AddLog("เกิดข้อผิดพลาดตอนสลับบัพ: " err.Message)
        ResetBuffTimer(false)
    } finally {
        isBusy := false
    }
}

; รอจนกว่าตกปลาตัวปัจจุบันจะเสร็จ (ตรวจจากยอด Caught + Lost เพิ่มขึ้น หรือ Status เป็น OFF)
WaitForCurrentFishToFinish(timeoutSec := 90) {
    initialTotal := GetCaughtLostTotal()
    if (initialTotal < 0) {
        AddLog("อ่านยอด Caught/Lost ไม่ได้ — ข้ามไปหยุดมาโครทันที")
        return
    }

    AddLog("กำลังรอให้ตกปลาตัวปัจจุบันเสร็จก่อน (ยอดปัจจุบัน: " initialTotal ")...")
    startTick := A_TickCount
    timeoutMs := timeoutSec * 1000

    while ((A_TickCount - startTick) < timeoutMs) {
        curStatus := GetMacroStatus()
        if (StrLower(curStatus) == "off" || curStatus == "ไม่พบหน้าต่าง") {
            AddLog("มาโครหยุดเองระหว่างรอตกปลาเสร็จ")
            return
        }

        curTotal := GetCaughtLostTotal()
        if (curTotal > initialTotal) {
            AddLog("ตกปลาตัวปัจจุบันเสร็จแล้ว (ยอดรวม: " curTotal ")!")
            Sleep(350)
            return
        }
        Sleep(200)
    }

    AddLog("รอตกปลาครบ " timeoutSec " วินาทีแล้วยังไม่จบ — ดำเนินการหยุดมาโครต่อ")
}

; อ่านผลรวมของ Caught + Lost จากหน้าต่าง OpenMacro XTernal
GetCaughtLostTotal() {
    global MACRO_WIN_TITLE
    macroHwnd := WinExist(MACRO_WIN_TITLE)
    if (!macroHwnd) {
        return -1
    }

    caught := -1
    lost := -1
    try {
        for ctrl in WinGetControls(macroHwnd) {
            try {
                txt := ControlGetText(ctrl, macroHwnd)
                if (RegExMatch(txt, "i)^Caught:\s*(\d+)", &m)) {
                    caught := Integer(m[1])
                } else if (RegExMatch(txt, "i)^Lost:\s*(\d+)", &m)) {
                    lost := Integer(m[1])
                }
            }
        }
    }

    if (caught < 0 && lost < 0) {
        return -1
    }
    return Max(0, caught) + Max(0, lost)
}

; มองหารูปกระเป๋าใน Roblox -> กดจนกว่าจะเจอหน้า Fishing Rods -> คลิกไอคอนบัพ -> กด 1 ถือเบ็ดคืน
ClickRodBuffInRoblox(targetMode) {
    global cfgBagOpenDelayMs, cfgStepDelayMs, cfgWaitBagTimeoutSec, MODE_FORTUITOUS
    global cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY

    robloxHwnd := FindRobloxWindow()
    if (!robloxHwnd) {
        AddLog("ไม่พบหน้าต่าง Roblox!")
        return false
    }

    WinActivate(robloxHwnd)
    if (!WinWaitActive(robloxHwnd, "", 3)) {
        AddLog("ไม่สามารถโฟกัสหน้าต่าง Roblox ได้")
        return false
    }
    Sleep(cfgStepDelayMs)

    ; วนกดกระเป๋าจนกว่าจะเจอหน้า Fishing Rods (ลองสูงสุด 5 ครั้ง)
    bagOpened := false
    loop 5 {
        if (WaitForBagOpened(robloxHwnd, 400)) {
            bagOpened := true
            break
        }

        AddLog("รอบที่ " A_Index "/5: ค้นหาและคลิกกระเป๋า Equipment Bag...")
        if (!WaitAndClickEquipmentBag(robloxHwnd, cfgWaitBagTimeoutSec)) {
            return false
        }

        Sleep(cfgBagOpenDelayMs)
        if (WaitForBagOpened(robloxHwnd, 2500)) {
            bagOpened := true
            break
        }

        AddLog("ยังไม่พบหน้าต่าง Fishing Rods — รอ 2 วิ แล้วกดกระเป๋าใหม่...")
        Sleep(cfgStepDelayMs)
    }

    if (!bagOpened) {
        AddLog("เปิดหน้าต่างกระเป๋า Fishing Rods ไม่สำเร็จหลังลอง 5 ครั้ง")
        return false
    }

    AddLog("พบหน้าต่าง Fishing Rods แล้ว! รอ 2 วิ ก่อนคลิกไอคอนบัพ")
    Sleep(cfgStepDelayMs)

    ; คำนวณพิกัดจริงบนหน้าจอจากสัดส่วนหน้าต่าง Roblox
    WinGetClientPos(&cx, &cy, &cw, &ch, robloxHwnd)
    if (cw <= 0 || ch <= 0) {
        AddLog("อ่านขนาดหน้าต่าง Roblox ไม่สำเร็จ")
        return false
    }

    relX := (targetMode == MODE_FORTUITOUS) ? cfgFortuitousRelX : cfgPrismaticRelX
    relY := (targetMode == MODE_FORTUITOUS) ? cfgFortuitousRelY : cfgPrismaticRelY
    clickX := Round(cx + (cw * relX))
    clickY := Round(cy + (ch * relY))

    ; ขยับเมาส์พร้อมเขย่า 1px เพื่อให้ Roblox จับ Hover ก่อนคลิก
    AddLog("คลิกไอคอน " targetMode " ที่พิกัด (" clickX ", " clickY ")")
    RobloxClickAt(clickX, clickY)
    Sleep(cfgStepDelayMs)

    ; กด 1 เพื่อปิดกระเป๋าและถือเบ็ดคืน
    AddLog("ปิดกระเป๋าและถือเบ็ดคืน (กด 1)...")
    SendMacroKey("1")
    Sleep(cfgStepDelayMs)
    return true
}

; ตรวจสอบว่าหน้าต่างกระเป๋า Fishing Rods เปิดขึ้นมาแล้วหรือยังด้วย ImageSearch
WaitForBagOpened(robloxHwnd, timeoutMs := 2500) {
    global BAG_OPEN_IMG_FILE, cfgBagSearchVariation

    startTick := A_TickCount
    while ((A_TickCount - startTick) < timeoutMs) {
        if (!WinExist("ahk_id " robloxHwnd)) {
            return false
        }
        WinGetClientPos(&cx, &cy, &cw, &ch, robloxHwnd)
        if (cw > 0 && ch > 0) {
            foundX := 0
            foundY := 0
            try {
                if (ImageSearch(&foundX, &foundY, cx, cy, cx + cw, cy + ch, "*" cfgBagSearchVariation " " BAG_OPEN_IMG_FILE)) {
                    return true
                }
            }
        }
        Sleep(250)
    }
    return false
}

; ค้นหารูป Equipment Bag ในโซนแถบล่างของหน้าต่าง Roblox พอเจอจึงคลิก
WaitAndClickEquipmentBag(robloxHwnd, timeoutSec := 20) {
    global BAG_IMG_FILE, BAG_IMG_HALF_W, BAG_IMG_HALF_H, cfgBagSearchVariation

    AddLog("กำลังมองหารูปกระเป๋า Equipment Bag ใน Roblox...")
    startTick := A_TickCount
    timeoutMs := timeoutSec * 1000

    while ((A_TickCount - startTick) < timeoutMs) {
        if (!WinExist("ahk_id " robloxHwnd)) {
            AddLog("หน้าต่าง Roblox หายไประหว่างค้นหากระเป๋า")
            return false
        }

        WinGetClientPos(&cx, &cy, &cw, &ch, robloxHwnd)
        if (cw > 0 && ch > 0) {
            ; ค้นหาเฉพาะโซนล่าง 30% ของหน้าต่าง Roblox เพื่อให้เร็วและแม่นยำ
            searchX1 := cx
            searchY1 := cy + Round(ch * 0.70)
            searchX2 := cx + cw
            searchY2 := cy + ch

            foundX := 0
            foundY := 0
            try {
                if (ImageSearch(&foundX, &foundY, searchX1, searchY1, searchX2, searchY2, "*" cfgBagSearchVariation " " BAG_IMG_FILE)) {
                    bagCenterX := foundX + BAG_IMG_HALF_W
                    bagCenterY := foundY + BAG_IMG_HALF_H
                    AddLog("เจอกระเป๋าแล้วที่ (" bagCenterX ", " bagCenterY ") — กำลังคลิกเปิดกระเป๋า")
                    RobloxClickAt(bagCenterX, bagCenterY)
                    return true
                }
            } catch as err {
                AddLog("ImageSearch เกิดข้อผิดพลาด: " err.Message)
                return false
            }
        }
        Sleep(300)
    }

    AddLog("มองหากระเป๋าไม่เจอภายใน " timeoutSec " วินาที (ลองปรับ BagSearchVariation ใน config.ini)")
    return false
}

; คลิกเมาส์ใน Roblox พร้อมขยับ 1px เพื่อกระตุ้น Hover ให้รับคลิกได้ชัวร์
RobloxClickAt(x, y) {
    MouseMove(x, y, 4)
    Sleep(120)
    MouseMove(x + 1, y, 0)
    Sleep(80)
    Click("Down")
    Sleep(70)
    Click("Up")
}

; โฟกัสหน้าต่าง Roblox และคลิกกลางหน้าต่าง (หลบโซนเมนูด้านบนและแถบบัพ/กระเป๋าด้านล่าง)
FocusAndClickRoblox() {
    global cfgKeyStart
    robloxHwnd := FindRobloxWindow()
    if (!robloxHwnd) {
        AddLog("ไม่พบหน้าต่าง Roblox ก่อนกด " cfgKeyStart)
        return false
    }

    WinActivate(robloxHwnd)
    WinWaitActive(robloxHwnd, "", 2)
    Sleep(150)

    WinGetClientPos(&cx, &cy, &cw, &ch, robloxHwnd)
    if (cw > 0 && ch > 0) {
        ; คลิกพื้นที่กลางจอ (50%, 45%) หลบโซนสีแดงด้านบนและด้านล่างทั้งหมด
        safeX := Round(cx + (cw * 0.5))
        safeY := Round(cy + (ch * 0.45))
        AddLog("คลิกโฟกัสกลางหน้าต่าง Roblox (" safeX ", " safeY ")")
        RobloxClickAt(safeX, safeY)
        Sleep(250)
    }
    return true
}

; เปิด Advanced Settings -> เปลี่ยน Lullaby Mode -> กด Save -> ปิดหน้าต่าง
SwitchLullabyModeInMacro(targetMode) {
    global MACRO_WIN_TITLE, ADV_WIN_TITLE, cfgStepDelayMs

    macroHwnd := WinExist(MACRO_WIN_TITLE)
    if (!macroHwnd) {
        AddLog("ไม่พบหน้าต่าง OpenMacro XTernal!")
        return false
    }

    WinActivate(macroHwnd)
    WinWaitActive(macroHwnd, "", 3)
    Sleep(cfgStepDelayMs)

    ; เปิดหน้าต่าง Advanced Settings (ถ้ายังไม่เปิด)
    advHwnd := WinExist(ADV_WIN_TITLE)
    if (!advHwnd) {
        advCtrl := FindControlByText(macroHwnd, "Advanced Settings")
        if (!advCtrl) {
            AddLog("หาปุ่ม Advanced Settings ไม่เจอ")
            return false
        }

        AddLog("กำลังเปิด Advanced Settings...")
        try {
            ControlClick(advCtrl, macroHwnd)
        }
        advHwnd := WinWait(ADV_WIN_TITLE, "", 2)

        ; แผนสำรอง: ถ้า ControlClick ไม่เปิด ให้คลิกเมาส์ตรงตำแหน่งปุ่มแทน
        if (!advHwnd) {
            ClickControlByMouse(macroHwnd, advCtrl)
            advHwnd := WinWait(ADV_WIN_TITLE, "", 4)
        }
    }

    if (!advHwnd) {
        AddLog("เปิดหน้าต่าง Advanced Settings ไม่สำเร็จ")
        return false
    }

    WinActivate(advHwnd)
    WinWaitActive(advHwnd, "", 3)
    Sleep(cfgStepDelayMs)

    ; หา ComboBox ของ Lullaby Mode (ตัวที่มีตัวเลือก Fortuitous)
    lullabyCombo := FindLullabyComboBox(advHwnd)
    if (!lullabyCombo) {
        AddLog("หาช่องเลือก Lullaby Mode ไม่เจอ")
        return false
    }

    ; เลือกโหมดเป้าหมายใน ComboBox
    AddLog("เปลี่ยน Lullaby Mode เป็น: " targetMode)
    try {
        ControlChooseString(targetMode, lullabyCombo, advHwnd)
    } catch as err {
        AddLog("เลือกโหมดใน ComboBox ไม่สำเร็จ: " err.Message)
        return false
    }
    Sleep(cfgStepDelayMs)

    ; หาปุ่ม Save ด้านล่าง (ใต้กลุ่ม Fishing — รองรับทั้ง Button และปุ่มโหมดมืด Static)
    bottomSaveCtrl := FindBottomSaveButton(advHwnd)
    if (!bottomSaveCtrl) {
        AddLog("หาปุ่ม Save ใต้ Lullaby Mode ไม่เจอ")
        return false
    }

    AddLog("กำลังคลิกปุ่ม Save (" bottomSaveCtrl ")...")
    WinActivate(advHwnd)
    WinWaitActive(advHwnd, "", 2)
    ; ใช้คลิกเมาส์จริงที่กึ่งกลางปุ่ม Save เพื่อให้ปุ่มโหมดมืดใน AHK รับคลิก 100%
    ClickControlByMouse(advHwnd, bottomSaveCtrl)
    Sleep(cfgStepDelayMs)

    ; เผื่อมีหน้าต่างแจ้งเตือนหลังกด Save เด้งขึ้นมา ให้กดปิดอัตโนมัติ
    popupHwnd := WinExist("ahk_class #32770")
    if (popupHwnd) {
        try {
            ControlClick("Button1", popupHwnd)
            Sleep(400)
        }
    }

    ; ปิดหน้าต่าง Advanced Settings (ใช้ทั้ง WinClose และคลิกปุ่ม X สำรอง)
    AddLog("กำลังปิดหน้าต่าง Advanced Settings...")
    try {
        WinClose(advHwnd)
    }
    if (!WinWaitClose("ahk_id " advHwnd, "", 2)) {
        if (WinExist("ahk_id " advHwnd)) {
            WinActivate(advHwnd)
            Sleep(200)
            WinGetPos(&wx, &wy, &ww, &wh, advHwnd)
            closeX := Round(wx + ww - 22)
            closeY := Round(wy + 15)
            AddLog("คลิกปุ่ม X ปิด Advanced Settings (" closeX ", " closeY ")")
            MouseMove(closeX, closeY, 3)
            Sleep(100)
            Click()
            WinWaitClose("ahk_id " advHwnd, "", 3)
        }
    }
    Sleep(cfgStepDelayMs)
    return true
}

; ============================================================================
; ฟังก์ชันช่วยเหลือสำหรับอ่าน/คุมหน้าต่าง Win32
; ============================================================================

; อ่านข้อความ Status: จากหน้าต่าง OpenMacro XTernal โดยตรง
GetMacroStatus() {
    global MACRO_WIN_TITLE, cachedStatusCtrl

    macroHwnd := WinExist(MACRO_WIN_TITLE)
    if (!macroHwnd) {
        cachedStatusCtrl := ""
        return "ไม่พบหน้าต่าง"
    }

    ; ลองอ่านจาก Control ที่แคชไว้ก่อนเพื่อความเร็ว
    if (cachedStatusCtrl != "") {
        try {
            txt := ControlGetText(cachedStatusCtrl, macroHwnd)
            if (RegExMatch(txt, "i)^Status:\s*(.+)$", &m)) {
                return Trim(m[1])
            }
        }
        cachedStatusCtrl := ""
    }

    ; สแกนหา Control ที่มีข้อความขึ้นต้นด้วย Status:
    try {
        for ctrl in WinGetControls(macroHwnd) {
            try {
                txt := ControlGetText(ctrl, macroHwnd)
                if (RegExMatch(txt, "i)^Status:\s*(.+)$", &m)) {
                    cachedStatusCtrl := ctrl
                    return Trim(m[1])
                }
            }
        }
    }

    return "ไม่พบสถานะ"
}

; รอจนกว่าสถานะ OpenMacro จะกลายเป็น OFF ภายในเวลาที่กำหนด
WaitUntilMacroOff(timeoutMs := 5000) {
    startTick := A_TickCount
    while ((A_TickCount - startTick) < timeoutMs) {
        if (StrLower(GetMacroStatus()) == "off") {
            return true
        }
        Sleep(250)
    }
    return false
}

; ค้นหาหน้าต่าง Roblox
FindRobloxWindow() {
    global ROBLOX_WIN_TITLE
    hwnd := WinExist(ROBLOX_WIN_TITLE)
    if (!hwnd) {
        hwnd := WinExist("Roblox")
    }
    return hwnd
}

; หา Control ที่มีข้อความตรงกับที่ระบุ
FindControlByText(hwnd, needle) {
    try {
        for ctrl in WinGetControls(hwnd) {
            try {
                txt := ControlGetText(ctrl, hwnd)
                if (InStr(txt, needle)) {
                    return ctrl
                }
            }
        }
    }
    return ""
}

; หา ComboBox ของ Lullaby Mode โดยเช็กรายการข้างใน
FindLullabyComboBox(advHwnd) {
    global MODE_FORTUITOUS, MODE_PRISMATIC
    try {
        for ctrl in WinGetControls(advHwnd) {
            if (!InStr(ctrl, "ComboBox")) {
                continue
            }
            try {
                items := ControlGetItems(ctrl, advHwnd)
                for item in items {
                    if (InStr(item, MODE_FORTUITOUS) || InStr(item, MODE_PRISMATIC)) {
                        return ctrl
                    }
                }
            }
        }
    }
    return ""
}

; หาปุ่ม Save ตัวล่างสุดที่มองเห็นอยู่จริงบนแท็บปัจจุบัน (ใต้หมวด Fishing)
FindBottomSaveButton(advHwnd) {
    bestCtrl := ""
    bestY := -1
    try {
        for ctrl in WinGetControls(advHwnd) {
            try {
                ; ข้ามปุ่มที่ซ่อนอยู่ในแท็บอื่น (Auto Totem / Webhook / ฯลฯ)
                if (!ControlGetVisible(ctrl, advHwnd)) {
                    continue
                }
                txt := Trim(ControlGetText(ctrl, advHwnd))
                if (StrLower(txt) == "save") {
                    ControlGetPos(&bx, &by, &bw, &bh, ctrl, advHwnd)
                    if (by > bestY) {
                        bestY := by
                        bestCtrl := ctrl
                    }
                }
            }
        }
    }
    return bestCtrl
}

; คลิก Control ด้วยเมาส์จริงโดยอ้างอิง Client Area ของหน้าต่าง (ตรงพิกัด AHK v2 100%)
ClickControlByMouse(hwnd, ctrl) {
    try {
        WinGetClientPos(&wx, &wy, , , hwnd)
        ControlGetPos(&cx, &cy, &cw, &ch, ctrl, hwnd)
        targetX := Round(wx + cx + (cw / 2))
        targetY := Round(wy + cy + (ch / 2))
        AddLog("คลิกเมาส์ที่ " ctrl " พิกัด (" targetX ", " targetY ")")
        MouseMove(targetX, targetY, 3)
        Sleep(100)
        Click("Down")
        Sleep(70)
        Click("Up")
    }
}

; ส่งปุ่มคีย์บอร์ดแบบมีระยะกด-ปล่อย เพื่อให้อีกสคริปต์และเกมรับสัญญาณได้ชัวร์
SendMacroKey(keyName) {
    SendEvent("{" keyName " down}")
    Sleep(85)
    SendEvent("{" keyName " up}")
    Sleep(60)
}

; ============================================================================
; การตั้งพิกัดไอคอนและการควบคุมผ่าน UI
; ============================================================================

; บันทึกพิกัดเมาส์ปัจจุบันเป็นสัดส่วนของหน้าต่าง Roblox
CalibrateIconPosition(iconName) {
    global cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY

    robloxHwnd := FindRobloxWindow()
    if (!robloxHwnd) {
        MsgBox("ไม่พบหน้าต่าง Roblox กรุณาเปิดเกมก่อนตั้งพิกัด", "OpenMacro Watchdog", "Icon!")
        return
    }

    MouseGetPos(&mx, &my)
    WinGetClientPos(&cx, &cy, &cw, &ch, robloxHwnd)

    if (cw <= 0 || ch <= 0 || mx < cx || mx > (cx + cw) || my < cy || my > (cy + ch)) {
        MsgBox("กรุณาวางเมาส์ให้อยู่บนไอคอนภายในหน้าต่าง Roblox แล้วกดคีย์ลัดอีกครั้ง", "OpenMacro Watchdog", "Icon!")
        return
    }

    relX := Round((mx - cx) / cw, 4)
    relY := Round((my - cy) / ch, 4)

    if (iconName == "Fortuitous") {
        cfgFortuitousRelX := relX
        cfgFortuitousRelY := relY
    } else {
        cfgPrismaticRelX := relX
        cfgPrismaticRelY := relY
    }

    SaveConfig()
    UpdatePositionLabels()
    AddLog("บันทึกพิกัดปุ่ม " iconName " แล้ว (" relX ", " relY ")")
    ToolTip("บันทึกพิกัด " iconName " สำเร็จ!")
    SetTimer(() => ToolTip(), -1500)
}

; เปิดหรือพักการทำงานของ Watchdog
ToggleWatchdog() {
    global isWatching, offStartTick, txtWatchState, btnToggle, nextBuffSwitchTick

    isWatching := !isWatching
    offStartTick := 0

    if (isWatching) {
        if (nextBuffSwitchTick == 0) {
            ResetBuffTimer(false)
        }
        txtWatchState.SetFont("cA6E3A1")
        txtWatchState.Value := "กำลังเฝ้าดู (กด F8 เพื่อพัก)"
        btnToggle.Text := "⏸ พักเฝ้าดู (F8)"
        AddLog("เริ่มทำงาน Watchdog แล้ว")
    } else {
        txtWatchState.SetFont("cF9E2AF")
        txtWatchState.Value := "พักอยู่ (กด F8 เพื่อเริ่ม)"
        btnToggle.Text := "▶ เริ่มเฝ้าดู (F8)"
        AddLog("พักการทำงาน Watchdog ชั่วคราว")
    }
}

; รีเซ็ตตัวนับเวลาเปลี่ยนบัพ
ResetBuffTimer(showLog := true) {
    global nextBuffSwitchTick, cfgBuffIntervalMin
    nextBuffSwitchTick := A_TickCount + (cfgBuffIntervalMin * 60 * 1000)
    if (showLog) {
        AddLog("รีเซ็ตเวลานับถอยหลังเปลี่ยนบัพเป็น " cfgBuffIntervalMin " นาที")
    }
    UpdateBuffCountdownLabel()
}

; กดทดสอบกู้คืนด้วยตัวเอง
RunManualRecover() {
    global isBusy
    if (isBusy) {
        AddLog("กำลังทำงานอื่นอยู่ กรุณารอสักครู่")
        return
    }
    DoAutoRecover()
}

; กดทดสอบสลับบัพทันที
RunManualBuffSwitch() {
    global isBusy
    if (isBusy) {
        AddLog("กำลังทำงานอื่นอยู่ กรุณารอสักครู่")
        return
    }
    DoHourlyBuffSwitch()
}

; เมื่อคริสเปลี่ยนโหมดปัจจุบันใน Dropdown
OnModeDropdownChanged(*) {
    global cfgCurrentMode, ddlCurrentMode
    cfgCurrentMode := ddlCurrentMode.Text
    SaveConfig()
    AddLog("ตั้งโหมดบัพปัจจุบันเป็น: " cfgCurrentMode)
}

; บันทึกค่าเวลาจากหน้า UI ลงไฟล์ config.ini
SaveUiSettings() {
    global cfgOffDelaySec, cfgBuffIntervalMin, cfgBuffEnabled
    global edtOffDelay, edtBuffMin, chkBuffEnabled

    newOff := IsNumber(edtOffDelay.Value) ? Integer(edtOffDelay.Value) : 5
    newMin := IsNumber(edtBuffMin.Value) ? Integer(edtBuffMin.Value) : 60
    if (newOff < 1)
        newOff := 1
    if (newMin < 1)
        newMin := 1

    cfgOffDelaySec := newOff
    cfgBuffIntervalMin := newMin
    cfgBuffEnabled := chkBuffEnabled.Value

    edtOffDelay.Value := cfgOffDelaySec
    edtBuffMin.Value := cfgBuffIntervalMin

    SaveConfig()
    ResetBuffTimer(false)
    AddLog("บันทึกตั้งค่าแล้ว: รอ OFF " cfgOffDelaySec " วิ | สลับบัพทุก " cfgBuffIntervalMin " นาที")
}

; ============================================================================
; อัปเดตการแสดงผลบนหน้าต่างและระบบบันทึก Log
; ============================================================================
UpdateMacroStatusLabel(statusText) {
    global txtMacroState
    static lastDisplayed := ""
    if (statusText == lastDisplayed) {
        return
    }
    lastDisplayed := statusText

    if (StrLower(statusText) == "off") {
        txtMacroState.SetFont("cF38BA8")
    } else if (statusText == "ไม่พบหน้าต่าง" || statusText == "ไม่พบสถานะ") {
        txtMacroState.SetFont("cA6ADC8")
    } else {
        txtMacroState.SetFont("cA6E3A1")
    }
    txtMacroState.Value := statusText
}

UpdateBuffCountdownLabel() {
    global txtBuffCountdown, cfgBuffEnabled, isWatching, nextBuffSwitchTick

    if (!cfgBuffEnabled) {
        txtBuffCountdown.Value := "ปิดใช้งาน"
        return
    }
    if (!isWatching || nextBuffSwitchTick == 0) {
        txtBuffCountdown.Value := "รอเริ่มเฝ้าดู (" cfgBuffIntervalMin " นาที)"
        return
    }

    remainSec := Max(0, Floor((nextBuffSwitchTick - A_TickCount) / 1000))
    mins := Floor(remainSec / 60)
    secs := Mod(remainSec, 60)
    txtBuffCountdown.Value := Format("{:02d}:{:02d}", mins, secs)
}

UpdatePositionLabels() {
    global txtPosFort, txtPosPris
    global cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY

    if (cfgFortuitousRelX >= 0 && cfgFortuitousRelY >= 0) {
        txtPosFort.SetFont("cA6E3A1")
        txtPosFort.Value := "ตั้งแล้ว (" cfgFortuitousRelX ", " cfgFortuitousRelY ")"
    } else {
        txtPosFort.SetFont("cF38BA8")
        txtPosFort.Value := "ยังไม่ตั้ง (ชี้แล้วกด Ctrl+F1)"
    }

    if (cfgPrismaticRelX >= 0 && cfgPrismaticRelY >= 0) {
        txtPosPris.SetFont("cA6E3A1")
        txtPosPris.Value := "ตั้งแล้ว (" cfgPrismaticRelX ", " cfgPrismaticRelY ")"
    } else {
        txtPosPris.SetFont("cF38BA8")
        txtPosPris.Value := "ยังไม่ตั้ง (ชี้แล้วกด Ctrl+F2)"
    }
}

SyncModeDropdown() {
    global ddlCurrentMode, cfgCurrentMode, MODE_PRISMATIC
    ddlCurrentMode.Choose((cfgCurrentMode == MODE_PRISMATIC) ? 1 : 2)
}

SyncUiFromConfig() {
    global edtOffDelay, edtBuffMin, chkBuffEnabled
    global cfgOffDelaySec, cfgBuffIntervalMin, cfgBuffEnabled

    edtOffDelay.Value := cfgOffDelaySec
    edtBuffMin.Value := cfgBuffIntervalMin
    chkBuffEnabled.Value := cfgBuffEnabled
    SyncModeDropdown()
    UpdatePositionLabels()
    UpdateBuffCountdownLabel()
}

AddLog(msg) {
    global logLines, edtLog, LOG_FILE

    line := "[" FormatTime(, "HH:mm:ss") "] " msg
    logLines.Push(line)
    ; เก็บในหน้าจอไม่เกิน 60 บรรทัดล่าสุดเพื่อไม่ให้หน่วง
    if (logLines.Length > 60) {
        logLines.RemoveAt(1)
    }

    joined := ""
    for item in logLines {
        joined .= item "`r`n"
    }
    edtLog.Value := joined
    ; เลื่อนกล่อง Log ลงล่างสุดอัตโนมัติ
    SendMessage(0x0115, 7, 0, edtLog.Hwnd)

    try {
        FileAppend(line "`r`n", LOG_FILE, "UTF-8")
    }
}

; ============================================================================
; อ่านและบันทึกไฟล์ config.ini
; ============================================================================
LoadConfig() {
    global CONFIG_FILE, MODE_PRISMATIC
    global cfgOffDelaySec, cfgRecoverCooldownSec, cfgBuffEnabled, cfgBuffIntervalMin
    global cfgCurrentMode, cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY
    global cfgKeyStart, cfgKeyFix, cfgDelayAfterOkMs, cfgBagOpenDelayMs, cfgStepDelayMs
    global cfgWaitFishTimeoutSec, cfgWaitBagTimeoutSec, cfgBagSearchVariation

    cfgOffDelaySec := Integer(IniRead(CONFIG_FILE, "Watchdog", "OffDelaySec", 5))
    cfgRecoverCooldownSec := Integer(IniRead(CONFIG_FILE, "Watchdog", "RecoverCooldownSec", 15))
    cfgKeyStart := IniRead(CONFIG_FILE, "Watchdog", "KeyStart", "Numpad1")
    cfgKeyFix := IniRead(CONFIG_FILE, "Watchdog", "KeyFix", "Numpad3")
    cfgDelayAfterOkMs := Integer(IniRead(CONFIG_FILE, "Watchdog", "DelayAfterOkMs", 2000))

    cfgBuffEnabled := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "Enabled", 1))
    cfgBuffIntervalMin := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "IntervalMin", 60))
    cfgCurrentMode := IniRead(CONFIG_FILE, "BuffSwitch", "CurrentMode", MODE_PRISMATIC)
    cfgBagOpenDelayMs := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "BagOpenDelayMs", 2000))
    cfgStepDelayMs := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "StepDelayMs", 2000))
    cfgWaitFishTimeoutSec := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "WaitFishTimeoutSec", 90))
    cfgWaitBagTimeoutSec := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "WaitBagTimeoutSec", 20))
    cfgBagSearchVariation := Integer(IniRead(CONFIG_FILE, "BuffSwitch", "BagSearchVariation", 65))

    cfgFortuitousRelX := Float(IniRead(CONFIG_FILE, "Positions", "FortuitousRelX", -1.0))
    cfgFortuitousRelY := Float(IniRead(CONFIG_FILE, "Positions", "FortuitousRelY", -1.0))
    cfgPrismaticRelX := Float(IniRead(CONFIG_FILE, "Positions", "PrismaticRelX", -1.0))
    cfgPrismaticRelY := Float(IniRead(CONFIG_FILE, "Positions", "PrismaticRelY", -1.0))
}

SaveConfig() {
    global CONFIG_FILE
    global cfgOffDelaySec, cfgRecoverCooldownSec, cfgBuffEnabled, cfgBuffIntervalMin
    global cfgCurrentMode, cfgFortuitousRelX, cfgFortuitousRelY, cfgPrismaticRelX, cfgPrismaticRelY
    global cfgKeyStart, cfgKeyFix, cfgDelayAfterOkMs, cfgBagOpenDelayMs, cfgStepDelayMs
    global cfgWaitFishTimeoutSec, cfgWaitBagTimeoutSec, cfgBagSearchVariation

    IniWrite(cfgOffDelaySec, CONFIG_FILE, "Watchdog", "OffDelaySec")
    IniWrite(cfgRecoverCooldownSec, CONFIG_FILE, "Watchdog", "RecoverCooldownSec")
    IniWrite(cfgKeyStart, CONFIG_FILE, "Watchdog", "KeyStart")
    IniWrite(cfgKeyFix, CONFIG_FILE, "Watchdog", "KeyFix")
    IniWrite(cfgDelayAfterOkMs, CONFIG_FILE, "Watchdog", "DelayAfterOkMs")

    IniWrite(cfgBuffEnabled, CONFIG_FILE, "BuffSwitch", "Enabled")
    IniWrite(cfgBuffIntervalMin, CONFIG_FILE, "BuffSwitch", "IntervalMin")
    IniWrite(cfgCurrentMode, CONFIG_FILE, "BuffSwitch", "CurrentMode")
    IniWrite(cfgBagOpenDelayMs, CONFIG_FILE, "BuffSwitch", "BagOpenDelayMs")
    IniWrite(cfgStepDelayMs, CONFIG_FILE, "BuffSwitch", "StepDelayMs")
    IniWrite(cfgWaitFishTimeoutSec, CONFIG_FILE, "BuffSwitch", "WaitFishTimeoutSec")
    IniWrite(cfgWaitBagTimeoutSec, CONFIG_FILE, "BuffSwitch", "WaitBagTimeoutSec")
    IniWrite(cfgBagSearchVariation, CONFIG_FILE, "BuffSwitch", "BagSearchVariation")

    IniWrite(cfgFortuitousRelX, CONFIG_FILE, "Positions", "FortuitousRelX")
    IniWrite(cfgFortuitousRelY, CONFIG_FILE, "Positions", "FortuitousRelY")
    IniWrite(cfgPrismaticRelX, CONFIG_FILE, "Positions", "PrismaticRelX")
    IniWrite(cfgPrismaticRelY, CONFIG_FILE, "Positions", "PrismaticRelY")
}
