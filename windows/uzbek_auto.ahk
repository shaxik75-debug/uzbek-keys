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
; Caps Lock switched off (the key does nothing). Works even when the replacements are turned off.
IniRead, CapsOff, %SettingsIni%, main, capsoff, 0
CapsOff := CapsOff ? 1 : 0
if (CapsOff)
    SetCapsLockState, AlwaysOff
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
CapsItem := "Отключить Caps Lock"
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
Menu, Tray, Add, %CapsItem%, TrayCaps
if (CapsOff)
    Menu, Tray, Check, %CapsItem%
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

TrayCaps:
    CapsOff := CapsOff ? 0 : 1
    Gosub, ApplyCaps
return

ApplyCaps:
    IniWrite, %CapsOff%, %SettingsIni%, main, capsoff
    if (CapsOff) {
        SetCapsLockState, AlwaysOff
        Menu, Tray, Check, %CapsItem%
    } else {
        SetCapsLockState, Off
        Menu, Tray, Uncheck, %CapsItem%
    }
    if (SettingsOpen)
        GuiControl, S:, Cb13, %CapsOff%
    ToolTip, % CapsOff ? "Uzbek Keys: Caps Lock отключён" : "Uzbek Keys: Caps Lock работает"
    SetTimer, HideTip, -1500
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

; ---- Settings window (opens from the tray: "Настройки…" or a double click on the icon) ----
TraySettings:
    Gui, S:Destroy
    SettingsOpen := false
    SW := 396, SH := 512
    Gui, S:New, -MaximizeBox -MinimizeBox +HwndSHwnd, Uzbek Keys — Настройки
    Gui, S:Color, FFFFFF
    Gui, S:Margin, 0, 0
    Gui, S:Font, s18 w700 c111111, Segoe UI
    Gui, S:Add, Text, x28 y30 w340 h32 vRow1, Uzbek Keys
    Gui, S:Font, s9 w400 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y64 w340 h18 vRow2, by işax  ·  версия %AppVersion%
    Gui, S:Font, s8 w600 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y104 w340 h16 vRow3, ОСНОВНОЕ
    Gui, S:Font, s11 w400 c111111, Segoe UI
    Gui, S:Add, Checkbox, x28 y128 w18 h22 vCb4 gSOpt4
    Gui, S:Add, Text, x54 y129 w314 h22 vRow4 gSText4, Автозамена букв (ö ğ ş ç)
    Gui, S:Add, Checkbox, x28 y160 w18 h22 vCb5 gSOpt5
    Gui, S:Add, Text, x54 y161 w314 h22 vRow5 gSText5, Запускать вместе с Windows
    Gui, S:Add, Checkbox, x28 y192 w18 h22 vCb6 gSOpt6
    Gui, S:Add, Text, x54 y193 w314 h22 vRow6 gSText6, Быстрые фразы: aa, vv, rr
    Gui, S:Add, Checkbox, x28 y224 w18 h22 vCb13 gSOpt13
    Gui, S:Add, Text, x54 y225 w314 h22 vRow13 gSText13, Отключить Caps Lock
    Gui, S:Font, s8 w600 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y270 w340 h16 vRow7, ПОМОЩЬ
    Gui, S:Font, s10 w400 c111111, Segoe UI
    Gui, S:Add, Button, x28 y294 w340 h34 vRow8 gTrayHelp, Инструкция
    Gui, S:Add, Button, x28 y334 w340 h34 vRow9 gTrayWhatsNew, Что нового
    Gui, S:Add, Button, x28 y374 w340 h34 vRow10 gTrayCheck, Проверить обновления
    Gui, S:Font, s9 w400 c8E8E93, Segoe UI
    Gui, S:Add, Text, x28 y422 w340 h36 vRow11, Scroll Lock или Ctrl+Alt+U — быстро выключить или включить автозамену.
    Gui, S:Add, Text, x28 y468 w340 h18 Center vRow12, by işax
    GuiControl, S:, Cb4, % A_IsSuspended ? 0 : 1
    GuiControl, S:, Cb5, % FileExist(StartupLink) ? 1 : 0
    GuiControl, S:, Cb6, %PhrasesOn%
    GuiControl, S:, Cb13, %CapsOff%
    SettingsOpen := true
    Gui, S:Show, w%SW% h%SH% Center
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

SText13:
    GuiControlGet, v, S:, Cb13
    GuiControl, S:, Cb13, % v ? 0 : 1
SOpt13:
    GuiControlGet, v, S:, Cb13
    CapsOff := v ? 1 : 0
    Gosub, ApplyCaps
return

SGuiClose:
SGuiEscape:
    SettingsOpen := false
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
