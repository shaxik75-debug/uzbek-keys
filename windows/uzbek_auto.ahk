#NoEnv
#Persistent
#SingleInstance Force

; Uzbek Keys for Windows (AutoHotkey v1.1). Built into uzbek_auto.exe by .github/workflows/windows.yml,
; which also sets AppVersion below and publishes the update. Saved as UTF-8. Author: işax.

; ==================== SETTINGS ====================
AppVersion := "1.0"
VersionURL := "https://raw.githubusercontent.com/shaxik75-debug/uzbek-keys/main/version.txt"
ExeURL := "https://github.com/shaxik75-debug/uzbek-keys/releases/latest/download/uzbek_auto.exe"
; ==================================================

; Letters (fire immediately):
;   o'  -> o-umlaut     O'  -> capital
;   g'  -> g-breve      G'  -> capital
;   sh  -> s-cedilla    Sh, SH -> capital
;   ch  -> c-cedilla    Ch, CH -> capital
;   Backspace right after a replacement brings back what was typed (as on the phone keyboards).
; Phrases (fire after Space, Enter or punctuation, whole word only):
;   aa  -> Assalomu Alaykum
;   vv  -> Va Alaykum Assalom
;   rr  -> Rahmat
;   (also Aa / AA, Vv / VV, Rr / RR)
; ScrollLock or Ctrl+Alt+U: switch everything off / on.
; Nothing is applied in terminals and code editors (list below).

GroupAdd, NoUzbek, ahk_exe WindowsTerminal.exe
GroupAdd, NoUzbek, ahk_exe cmd.exe
GroupAdd, NoUzbek, ahk_exe powershell.exe
GroupAdd, NoUzbek, ahk_exe pwsh.exe
GroupAdd, NoUzbek, ahk_exe conhost.exe
GroupAdd, NoUzbek, ahk_exe Code.exe
GroupAdd, NoUzbek, ahk_exe devenv.exe
GroupAdd, NoUzbek, ahk_exe pycharm64.exe
GroupAdd, NoUzbek, ahk_exe idea64.exe

; ---- Saved settings ----
SettingsDir := A_AppData "\UzbekKeys"
FileCreateDir, %SettingsDir%
SettingsIni := SettingsDir "\settings.ini"
IniRead, PhrasesOn, %SettingsIni%, main, phrases, 1
PhrasesOn := PhrasesOn ? 1 : 0
SettingsOpen := false

; ---- Tray menu (in Russian) ----
StartupLink := A_Startup "\Uzbek Keys.lnk"
TitleItem := "Uzbek Keys " AppVersion
AuthorItem := "by işax"
SettingsItem := "Настройки…"
EnabledItem := "Автозамена включена"
HelpItem := "Инструкция"
WhatsNewItem := "Что нового"
CheckItem := "Проверить обновления"
StartupItem := "Запускать вместе с Windows"
ExitItem := "Выход"
TipText := TitleItem " — " AuthorItem
Menu, Tray, NoStandard
Menu, Tray, Tip, %TipText%
Menu, Tray, Add, %TitleItem%, TrayNoop
Menu, Tray, Disable, %TitleItem%
Menu, Tray, Add, %AuthorItem%, TrayNoop
Menu, Tray, Disable, %AuthorItem%
Menu, Tray, Add
Menu, Tray, Add, %SettingsItem%, TraySettings
Menu, Tray, Default, %SettingsItem%
Menu, Tray, Add, %EnabledItem%, TrayToggle
Menu, Tray, Check, %EnabledItem%
Menu, Tray, Add
Menu, Tray, Add, %HelpItem%, TrayHelp
Menu, Tray, Add, %WhatsNewItem%, TrayWhatsNew
Menu, Tray, Add, %CheckItem%, TrayCheck
Menu, Tray, Add, %StartupItem%, TrayStartup
Menu, Tray, Add
Menu, Tray, Add, %ExitItem%, TrayExit
if FileExist(StartupLink)
    Menu, Tray, Check, %StartupItem%

; First update check 5 seconds after start, then every 6 hours.
SetTimer, AutoCheck, -5000

HelpText =
(
Özbek harflari / Узбекские буквы

Odatdagidek yozing — harflar özi almaşadi.
Пишите как обычно — буквы меняются сами.

o'  →  ö          g'  →  ğ
sh  →  ş          ch  →  ç
aa + probel / пробел  →  Assalomu Alaykum
vv + probel / пробел  →  Va Alaykum Assalom
rr + probel / пробел  →  Rahmat
(Aa, AA ham işlaydi / работают и Aa, AA)

⌫ darhol bossangiz — almaşiş bekor böladi.
⌫ сразу после замены — вернуть как было (например, для английского «sh»).

Scroll Lock yoki Ctrl+Alt+U — öçiriş / yoqiş.
Scroll Lock или Ctrl+Alt+U — выключить / включить.

Terminal va kod muharrirlarida almaşmaydi.
В терминалах и редакторах кода замена не работает.

Yangilanişlar özi örnatiladi. / Обновления ставятся сами.

by işax
)

; What this version adds or fixes. build.py puts the text of whatsnew.txt in place of the marker line.
WhatsNew =
(
@@WHATSNEW@@
)

; Show the instructions once, on the first start on this computer.
FileCreateDir, %A_AppData%\UzbekKeys
HelpSeen := A_AppData "\UzbekKeys\help-shown"
FirstRun := !FileExist(HelpSeen)
if (FirstRun) {
    FileAppend, 1, %HelpSeen%
    SetTimer, TrayHelp, -1500
}

; After an update, show once what is new (not on the very first start).
LastVerFile := A_AppData "\UzbekKeys\last-version"
LastSeen := ""
if FileExist(LastVerFile)
    FileRead, LastSeen, %LastVerFile%
LastSeen := Trim(LastSeen)
if ("v" LastSeen != "v" AppVersion) {
    FileDelete, %LastVerFile%
    FileAppend, %AppVersion%, %LastVerFile%
    if (!FirstRun && !InStr(WhatsNew, "@@WHATSNEW@@"))
        SetTimer, TrayWhatsNew, -2500
}

ScrollLock::
^!u::
    Suspend, Toggle
    Gosub, StateChanged
return

HideTip:
    ToolTip
return

AutoCheck:
    SetTimer, AutoCheck, 21600000
    CheckUpdate(false)
return

TrayNoop:
return

TrayHelp:
    MsgBox, 64, Uzbek Keys %AppVersion% — by işax, %HelpText%
return

TrayWhatsNew:
    if InStr(WhatsNew, "@@WHATSNEW@@")
        MsgBox, 64, Uzbek Keys %AppVersion%, Yangiliklar yöq. / Нет описания изменений.
    else
        MsgBox, 64, Uzbek Keys %AppVersion% — Что нового, %WhatsNew%
return

TrayCheck:
    CheckUpdate(true)
return

TrayStartup:
    if FileExist(StartupLink) {
        FileDelete, %StartupLink%
        Menu, Tray, Uncheck, %StartupItem%
    } else {
        FileCreateShortcut, %A_ScriptFullPath%, %StartupLink%, %A_ScriptDir%
        Menu, Tray, Check, %StartupItem%
    }
    if (SettingsOpen)
        GuiControl, S:, Cb5, % FileExist(StartupLink) ? 1 : 0
return

TrayToggle:
    Suspend, Toggle
    Gosub, StateChanged
return

StateChanged:
    if (A_IsSuspended)
        Menu, Tray, Uncheck, %EnabledItem%
    else
        Menu, Tray, Check, %EnabledItem%
    if (SettingsOpen)
        GuiControl, S:, Cb4, % A_IsSuspended ? 0 : 1
    ToolTip, % A_IsSuspended ? "Uzbek Keys: автозамена выключена" : "Uzbek Keys: автозамена включена"
    SetTimer, HideTip, -1500
return

TrayExit:
    ExitApp
return

; ---- Settings window ----
; Opens like the settings on the phones: the window fades in, a coloured glow runs around its frame
; with little sparkles, and the rows appear one after another in a blue wave.
TraySettings:
    DetectHiddenWindows, On
    SetTimer, SAnim, Off
    Gui, S:Destroy
    SettingsOpen := false
    SW := 396, SH := 480, SegW := 66, SegH := 80, SegN := 0
    SPal := StrSplit("0A84FF,2F78F5,5E5CE6,8A5BEC,BF5AF2,DF4BA8,FF375F,FF6B35,FF9F0A,B5B85A,64D2FF,37ABFF", ",")
    Gui, S:New, -MaximizeBox -MinimizeBox +HwndSHwnd, Uzbek Keys — Настройки
    Gui, S:Color, FFFFFF
    Gui, S:Margin, 0, 0
    ; Frame: 24 short pieces around the window (top, right, bottom, left, clockwise).
    Loop, 6 {
        SegN++
        x := (A_Index - 1) * SegW
        Gui, S:Add, Progress, x%x% y0 w%SegW% h4 -E0x20000 c0A84FF Background0A84FF vSeg%SegN%, 100
    }
    Loop, 6 {
        SegN++
        x := SW - 4
        y := (A_Index - 1) * SegH
        Gui, S:Add, Progress, x%x% y%y% w4 h%SegH% -E0x20000 c0A84FF Background0A84FF vSeg%SegN%, 100
    }
    Loop, 6 {
        SegN++
        x := SW - A_Index * SegW
        y := SH - 4
        Gui, S:Add, Progress, x%x% y%y% w%SegW% h4 -E0x20000 c0A84FF Background0A84FF vSeg%SegN%, 100
    }
    Loop, 6 {
        SegN++
        y := SH - A_Index * SegH
        Gui, S:Add, Progress, x0 y%y% w4 h%SegH% -E0x20000 c0A84FF Background0A84FF vSeg%SegN%, 100
    }
    ; Sparkles near the frame (shown and hidden at random while the glow runs).
    SparkN := 10
    Gui, S:Font, s12, Segoe UI Symbol
    Loop, %SparkN% {
        side := Mod(A_Index, 4)
        if (side = 0) {
            Random, sx, 14, 360
            sy := 7
        } else if (side = 1) {
            Random, sx, 14, 360
            sy := SH - 26
        } else if (side = 2) {
            Random, sy, 30, 440
            sx := 7
        } else {
            Random, sy, 30, 440
            sx := SW - 25
        }
        Gui, S:Add, Text, x%sx% y%sy% w18 h22 Center Hidden c0A84FF vSpark%A_Index%, ✦
    }
    ; Rows (hidden until the animation shows them).
    Gui, S:Font, s18 w700 c111111, Segoe UI
    Gui, S:Add, Text, x28 y30 w340 h32 Hidden vRow1, Uzbek Keys
    Gui, S:Font, s9 w400 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y64 w340 h18 Hidden vRow2, by işax  ·  версия %AppVersion%
    Gui, S:Font, s8 w600 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y104 w340 h16 Hidden vRow3, ОСНОВНОЕ
    Gui, S:Font, s11 w400 c111111, Segoe UI
    Gui, S:Add, Checkbox, x28 y128 w18 h22 Hidden vCb4 gSOpt4
    Gui, S:Add, Text, x54 y129 w314 h22 Hidden vRow4 gSText4, Автозамена букв (ö ğ ş ç)
    Gui, S:Add, Checkbox, x28 y160 w18 h22 Hidden vCb5 gSOpt5
    Gui, S:Add, Text, x54 y161 w314 h22 Hidden vRow5 gSText5, Запускать вместе с Windows
    Gui, S:Add, Checkbox, x28 y192 w18 h22 Hidden vCb6 gSOpt6
    Gui, S:Add, Text, x54 y193 w314 h22 Hidden vRow6 gSText6, Быстрые фразы: aa, vv, rr
    Gui, S:Font, s8 w600 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y238 w340 h16 Hidden vRow7, ПОМОЩЬ
    Gui, S:Font, s10 w400 c111111, Segoe UI
    Gui, S:Add, Button, x28 y262 w340 h34 Hidden vRow8 gTrayHelp, Инструкция
    Gui, S:Add, Button, x28 y302 w340 h34 Hidden vRow9 gTrayWhatsNew, Что нового
    Gui, S:Add, Button, x28 y342 w340 h34 Hidden vRow10 gTrayCheck, Проверить обновления
    Gui, S:Font, s9 w400 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y390 w340 h36 Hidden vRow11, Scroll Lock или Ctrl+Alt+U — быстро выключить или включить автозамену.
    Gui, S:Add, Text, x28 y436 w340 h18 Center Hidden vRow12, by işax
    RowCount := 12
    RowCol1 := "111111", RowCol2 := "8E8E93", RowCol3 := "8E8E93", RowCol4 := "111111"
    RowCol5 := "111111", RowCol6 := "111111", RowCol7 := "8E8E93", RowCol8 := ""
    RowCol9 := "", RowCol10 := "", RowCol11 := "8E8E93", RowCol12 := "8E8E93"
    GuiControl, S:, Cb4, % A_IsSuspended ? 0 : 1
    GuiControl, S:, Cb5, % FileExist(StartupLink) ? 1 : 0
    GuiControl, S:, Cb6, %PhrasesOn%
    AnimT := 0
    SettingsOpen := true
    WinSet, Transparent, 0, ahk_id %SHwnd%
    Gui, S:Show, w%SW% h%SH% Center
    SetTimer, SAnim, 30
return

SAnim:
    DetectHiddenWindows, On
    if (!SettingsOpen) {
        SetTimer, SAnim, Off
        return
    }
    AnimT++
    ; Fade in.
    if (AnimT <= 8) {
        a := AnimT * 32
        if (AnimT = 8)
            WinSet, Transparent, Off, ahk_id %SHwnd%
        else
            WinSet, Transparent, %a%, ahk_id %SHwnd%
    }
    ; Rows appear one by one; text rows light up blue and then return to their colour.
    Loop, %RowCount% {
        t0 := 3 + A_Index * 2
        ri := A_Index
        if (AnimT = t0) {
            if (RowCol%ri% != "") {
                rc := "0A84FF"
                Gosub, SRowColor
            }
            GuiControl, S:Show, Row%ri%
            if (ri >= 4 && ri <= 6)
                GuiControl, S:Show, Cb%ri%
        } else if (AnimT = t0 + 9 && RowCol%ri% != "") {
            rc := RowCol%ri%
            Gosub, SRowColor
        }
    }
    ; The glow runs around the frame, then settles to a thin grey line.
    if (AnimT <= 100 && Mod(AnimT, 2) = 0) {
        Loop, %SegN% {
            if (AnimT = 100)
                col := "D1D1D6"
            else
                col := SPal[Mod(A_Index + 1200 - AnimT // 2, 12) + 1]
            GuiControl, S:+c%col% +Background%col%, Seg%A_Index%
            GuiControl, S:MoveDraw, Seg%A_Index%
        }
    }
    ; Sparkles.
    if (AnimT < 96 && Mod(AnimT, 3) = 0) {
        Random, sj, 1, %SparkN%
        Random, sk, 1, 12
        col := SPal[sk]
        GuiControlGet, vis, S:Visible, Spark%sj%
        if (vis) {
            GuiControl, S:Hide, Spark%sj%
        } else {
            GuiControl, S:+c%col%, Spark%sj%
            GuiControl, S:Show, Spark%sj%
        }
    }
    if (AnimT = 100) {
        Loop, %SparkN%
            GuiControl, S:Hide, Spark%A_Index%
    }
    if (AnimT > 100)
        SetTimer, SAnim, Off
return

SRowColor:
    GuiControl, S:+c%rc%, Row%ri%
    GuiControl, S:MoveDraw, Row%ri%
return

SText4:
    GuiControlGet, v, S:, Cb4
    GuiControl, S:, Cb4, % v ? 0 : 1
SOpt4:
    GuiControlGet, v, S:, Cb4
    if ((v && A_IsSuspended) || (!v && !A_IsSuspended))
        Gosub, TrayToggle
return

SText5:
SOpt5:
    Gosub, TrayStartup
return

SText6:
    GuiControlGet, v, S:, Cb6
    GuiControl, S:, Cb6, % v ? 0 : 1
SOpt6:
    GuiControlGet, v, S:, Cb6
    PhrasesOn := v ? 1 : 0
    IniWrite, %PhrasesOn%, %SettingsIni%, main, phrases
return

SGuiClose:
SGuiEscape:
    SettingsOpen := false
    SetTimer, SAnim, Off
    Gui, S:Destroy
return

; ---- Update logic ----
CheckUpdate(manual) {
    global AppVersion, VersionURL, ExeURL
    if (!A_IsCompiled) {
        if (manual)
            MsgBox, 48, Uzbek Keys, Обновления работают только в версии .exe.
        return
    }

    tmp := A_Temp "\uzbek_ver.txt"
    FileDelete, %tmp%
    DllCall("wininet\DeleteUrlCacheEntry", "Str", VersionURL)
    UrlDownloadToFile, %VersionURL%, %tmp%
    if (ErrorLevel) {
        if (manual)
            MsgBox, 48, Uzbek Keys, Не удалось связаться с сервером обновлений. Проверьте интернет.
        return
    }
    FileRead, remote, %tmp%
    FileDelete, %tmp%
    remote := Trim(remote, " `t`r`n")
    if !RegExMatch(remote, "^\d+(\.\d+)*$") {
        if (manual)
            MsgBox, 48, Uzbek Keys, Сервер обновлений вернул неожиданный ответ.
        return
    }
    if (VerCmp(remote, AppVersion) <= 0) {
        if (manual)
            MsgBox, 64, Uzbek Keys, У вас самая новая версия (%AppVersion%).
        return
    }
    if (manual) {
        MsgBox, 36, Uzbek Keys, Доступна новая версия %remote% (у вас %AppVersion%).`n`nУстановить сейчас?
        IfMsgBox No
            return
    }

    ToolTip, Обновление Uzbek Keys до %remote%…
    newExe := A_ScriptFullPath ".new"
    FileDelete, %newExe%
    DllCall("wininet\DeleteUrlCacheEntry", "Str", ExeURL)
    UrlDownloadToFile, %ExeURL%, %newExe%
    FileGetSize, sz, %newExe%
    FileRead, hdr, *m2 %newExe%
    if (ErrorLevel || sz < 200000 || hdr != "MZ") {
        FileDelete, %newExe%
        ToolTip
        if (manual)
            MsgBox, 48, Uzbek Keys, Не удалось скачать обновление.
        return
    }

    q := """"
    bat := A_Temp "\uzbek_update.bat"
    FileDelete, %bat%
    script := "@echo off`r`n"
        . "set n=0`r`n"
        . ":retry`r`n"
        . "ping 127.0.0.1 -n 2 >nul`r`n"
        . "set /a n+=1`r`n"
        . "move /y " q newExe q " " q A_ScriptFullPath q " >nul 2>&1`r`n"
        . "if errorlevel 1 if %n% LSS 10 goto retry`r`n"
        . "start " q q " " q A_ScriptFullPath q "`r`n"
        . "del " q "%~f0" q "`r`n"
    FileAppend, %script%, %bat%
    Run, %bat%,, Hide
    ExitApp
}

VerCmp(a, b) {
    pa := StrSplit(a, ".")
    pb := StrSplit(b, ".")
    n := pa.MaxIndex() > pb.MaxIndex() ? pa.MaxIndex() : pb.MaxIndex()
    Loop, %n% {
        x := pa[A_Index] ? pa[A_Index] + 0 : 0
        y := pb[A_Index] ? pb[A_Index] + 0 : 0
        if (x > y)
            return 1
        if (x < y)
            return -1
    }
    return 0
}

; ---- Replacement with undo: Backspace right after it types back the original letters ----
Rep(ch, orig) {
    SendInput %ch%
    ArmUndo(orig)
}

ArmUndo(orig) {
    global UndoHook, UndoText
    if IsObject(UndoHook)
        UndoHook.Stop()
    UndoText := orig
    UndoHook := InputHook("L1 V T10", "{Backspace}")
    UndoHook.MinSendLevel := 1
    UndoHook.KeyOpt("{Backspace}", "+V")
    UndoHook.OnEnd := Func("UndoEnd")
    UndoHook.Start()
}

UndoEnd(ih) {
    global UndoText
    if (ih.EndReason = "EndKey" && ih.EndKey = "Backspace" && !A_IsSuspended) {
        ; The Backspace itself went through and removed the new letter.
        SendInput {Text}%UndoText%
        Hotstring("Reset")
    }
}

; --- Phrases: whole word only; aa, Aa and AA (not aA). Can be switched off in the settings. ---
#If PhrasesOn && !WinActive("ahk_group NoUzbek")
:*0?0C:aa::Assalomu Alaykum
:*0?0C:Aa::Assalomu Alaykum
:*0?0C:AA::Assalomu Alaykum
:*0?0C:vv::Va Alaykum Assalom
:*0?0C:Vv::Va Alaykum Assalom
:*0?0C:VV::Va Alaykum Assalom
:*0?0C:rr::Rahmat
:*0?0C:Rr::Rahmat
:*0?0C:RR::Rahmat

; --- Letters: fire inside words, instantly ---
#If !WinActive("ahk_group NoUzbek")
:*?CX:o'::Rep("{U+00F6}", "o'")
:*?CX:O'::Rep("{U+00D6}", "O'")
:*?CX:g'::Rep("{U+011F}", "g'")
:*?CX:G'::Rep("{U+011E}", "G'")

:*?CX:sh::Rep("{U+015F}", "sh")
:*?CX:Sh::Rep("{U+015E}", "Sh")
:*?CX:SH::Rep("{U+015E}", "SH")

:*?CX:ch::Rep("{U+00E7}", "ch")
:*?CX:Ch::Rep("{U+00C7}", "Ch")
:*?CX:CH::Rep("{U+00C7}", "CH")

#If
