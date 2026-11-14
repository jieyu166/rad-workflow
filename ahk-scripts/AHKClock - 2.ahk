#SingleInstance force
#include d8888basic.ahk

;
; Global
;

TotalFilms := 0
TotalTimepassed := 0
TotalIdle := 0
TotalFilmsToolong := 0 ; 幾片超時
ExceedTime := 150 ; 超過幾秒不行
ExceedIdleTime := 600 ; idle超過幾秒不行

TimerOn := 1

; Automatic idle detection
IdleAfterSecs := 30       ; no keyboard/mouse input for this long = idle
SwitchGraceSecs := 5      ; allowance per exam switch
BreakEverySecs := 1800    ; every 30 min of active time ...
BreakAllowSecs := 300     ; ... earns 5 min of break
ActiveTotal := 0          ; active seconds (all exams)
RawIdle := 0              ; idle seconds before allowances
SwitchCount := 0          ; exam switches (each earns SwitchGraceSecs)

; Small goal (N exams per round)
GoalTarget := 0           ; 0 = off
GoalCount := 0
GoalRounds := 0
GoalStartTick := A_TickCount

LastStudyID := 0

NowText := ""

LastTick := A_TickCount

;
; Creating GUI
;

IfWinExist ahk_id %MyGuiHwnd%
{
    gosub move_GUI
    return
}

Gui +HwndMyGuiHwnd
initSecs := 0 ; number of seconds
idleSecs := 0 ; number of idle seconds
HelpMsg := "Ready to engage" ; Messages

Gui, +AlwaysOnTop +Resize

; Row 1
Gui, font, s09 normal, Verdana
Gui, Add, Progress, x53 y8 w170 h43 vExamColorIndicator, 100
Gui, Add, Progress, x285 y8 w170 h43 vColorIndicator, 100
Gui, Add, Text, x10 y10 w180 h40 BackgroundTrans, Active`rTime
Gui, Add, Text, x245 y10 w180 h40 BackgroundTrans, Idle`rTime

; Row 2
Gui, font, s24 bold, Verdana
Gui, Add, Text, x58 y10 w170 h35 BackgroundTrans vActiveTime, 00:00:00
Gui, Add, Text, x290 y10 w170 h35 BackgroundTrans vIdleTime, 00:00:00

; Row 3
Gui, font, s12 normal, Verdana
Gui, Add, Button, x10 y57 w95 h30 vButton gSwitchTimer, Start/Stop
Gui, Add, Button, x115 yp w90 h30 vButton2 gResetCal, Reset
Gui, Add, Button, x215 yp w90 h30 vButton3 gChangeToIdle, Idle
Gui, Add, Button, x315 yp w100 h30 vButton4 gChangeExceedTime, Limit: %ExceedTime%
Gui, Add, Button, x425 yp w100 h30 vButton5 gChangeGoal, Goal: off
Gui, Add, Slider, x10 y90 w390 h15 vTransparencySlider gUpdateTransparency Range0-255 TickInterval10, 255


Gui, Show, w535 h105 x1150 y0, %HelpMsg%

SetTimer, TimerCountDown, 1000
SetTimer, DetectXRayChange, 1000
WinSet, Transparent, 255, ahk_id %MyGuiHwnd%

return

DetectXRayChange:
    ; Detect text input
    ControlGetText, nowreport, ThunderRT6TextBox14, ahk_exe chk060.exe
    if (NowText <> nowreport)
    {
        TimerOn := 1
        NowText := nowreport
    }

    ; Detect change in patient ID
    ControlGetText, text, ThunderRT6TextBox12, ahk_exe chk060.exe
    FoundPos := RegExMatch(text, "[a-zA-Z0-9][0-9]{14}", StudyID)
    if (FoundPos = 0)
    {
        return
    }

    ; Special fix for barcode machine
    ControlGetText, nowPatientId, ThunderRT6TextBox9, ahk_exe chk060.exe
    if (SubStr(nowPatientId, 1, 8) != SubStr(StudyID, 1, 8))
    {
        return
    }

    if (LastStudyID <> StudyID && initSecs > 2)
    {
        TimerOn := 1
    }

    if (LastStudyID <> StudyID && initSecs > 5)
    {
        SwitchCount++
        TotalTimepassed += initSecs  ; Update TotalTimepassed here
        OldTime%LastStudyID% := initSecs

        if (OldTime%StudyID%)
        {
            initSecs := OldTime%StudyID%
        }
        else
        {
            TotalFilms++
            GoalAdvance()
            if (initSecs > ExceedTime) {
                TotalFilmsToolong++
            }
            initSecs := 0
        }

        LastStudyID := StudyID
    }
    return

ChangeToIdle:
    RawIdle += initSecs
    ActiveTotal -= initSecs
    initSecs := 0
    idleSecs := ClockCountedIdle(RawIdle, ClockAllowance(SwitchCount, ActiveTotal))
    GuiControl,, ActiveTime, 00:00:00
    GuiControl,, IdleTime, % Frmt(idleSecs)
    return

TimerCountDown:
    elapsedTime := (A_TickCount - LastTick) / 1000
    inactive := A_TimeIdlePhysical >= IdleAfterSecs * 1000
    if (TimerOn == 1 && !inactive)
    {
        initSecs += elapsedTime
        ActiveTotal += elapsedTime
    }
    else
    {
        RawIdle += elapsedTime  ; stopped manually, or no input for IdleAfterSecs
    }
    idleSecs := ClockCountedIdle(RawIdle, ClockAllowance(SwitchCount, ActiveTotal))

    LastTick := A_TickCount

    if (initSecs > ExceedTime) {
        GuiControl, +c0xEEAA99, ExamColorIndicator
    } else {
        GuiControl, +c0xEEEEEE, ExamColorIndicator
    }
    if (idleSecs > 0) {
        GuiControl, +c0xEEAA00, ColorIndicator   ; allowance used up: real idle
    } else if (inactive || TimerOn != 1) {
        GuiControl, +c0xFFF2AA, ColorIndicator   ; resting within allowance
    } else {
        GuiControl, +c0xEEEEEE, ColorIndicator
    }
    GuiControl,, ActiveTime, % Frmt(initSecs)
    GuiControl,, IdleTime, % Frmt(idleSecs)
    HelpMsg := GetMsg(initSecs)
    WinSetTitle, ahk_id %MyGuiHwnd%,, %HelpMsg%
    return

move_gui:
    i++
    if (i = 1)
        GUI, show, x0 y0
    else if (i = 2)
        GUI, show, % "x" A_ScreenWidth - 410 "y" 0
    else if (i = 3)
        GUI, show, % "x" A_ScreenWidth - 410 "y" A_ScreenHeight - 140
    else if (i = 4)
        GUI, show, % "x" 0 "y" A_ScreenHeight - 140
    else
    {
        GUI, show, center
        i := 0	; reset the counter
    }
    return

GuiClose:
    ExitApp
    return

SwitchTimer:
    TimerOn := !TimerOn
    return

ResetCal:
    TotalFilms := 0
    TotalTimepassed := 0
    TimerOn := 1
    initSecs := 0
    idleSecs := 0
    TotalFilmsToolong := 0
    ActiveTotal := 0
    RawIdle := 0
    SwitchCount := 0
    GoalCount := 0
    GoalRounds := 0
    GoalStartTick := A_TickCount
    GuiControl,, ActiveTime, 00:00:00
    GuiControl,, IdleTime, 00:00:00
    return

ChangeExceedTime:
    InputBox, NewExceedTime, "Change Time Limit", "New time limit (seconds)",, 400, 150, , , , , %ExceedTime%
    if (NewExceedTime != "")
    {
        ExceedTime := NewExceedTime
        GuiControl,, Button4, Limit: %ExceedTime%
    }
    return

ChangeGoal:
    InputBox, NewGoal, 小目標, 連續完成幾件算一個小目標？（0 = 關閉）,, 320, 140, , , , , %GoalTarget%
    if (ErrorLevel || !RegExMatch(NewGoal, "^\d+$"))
        return
    GoalTarget := NewGoal + 0
    GoalCount := 0
    GoalStartTick := A_TickCount
    GuiControl,, Button5, % GoalTarget ? "Goal: " GoalTarget : "Goal: off"
    return

UpdateTransparency:
    GuiControlGet, TransparencyValue,, TransparencySlider
    WinSet, Transparent, %TransparencyValue%, ahk_id %MyGuiHwnd%
return

GetMsg(val)
{
    global TotalFilms, TotalTimepassed, TimerOn, TotalFilmsToolong, TotalIdle, ExceedTime
    global GoalTarget, GoalCount, GoalRounds, RawIdle, SwitchCount, ActiveTotal

    rst := TimerOn ? "Running | " : "Stopped | "
    if (GoalTarget > 0)
        rst .= "Goal " . GoalCount . "/" . GoalTarget . (GoalRounds ? " (x" . GoalRounds . ")" : "") . " | "
    left := ClockAllowance(SwitchCount, ActiveTotal) - RawIdle
    rst .= "Break left " . (left > 0 ? Frmt(left) : "00:00:00") . " | "

    if (TotalFilms > 0)
    {
        Xrate := Round(TotalFilms * 3600 / (TotalTimepassed - TotalIdle), 1)
        rst .= "Rate: " . Xrate . "/h | "
        rst .= "Total: " . TotalFilms . " | "
        rst .= "Exceed: " . TotalFilmsToolong . " | "
    }

    ;rst .= "Limit: " . ExceedTime . "s"
    return rst
}

Frmt(secs) {
    secs := Floor(secs)
    time = 20000101
    time += %secs%, seconds
    FormatTime, mmss, %time%, HH:mm:ss
    return mmss
}


; ==== BEGIN clock-core (pure functions, unit-tested) ====
; Idle allowance: SwitchGraceSecs per exam switch + BreakAllowSecs per BreakEverySecs of active time.
ClockAllowance(switches, activeSecs) {
    global SwitchGraceSecs, BreakEverySecs, BreakAllowSecs
    return switches * SwitchGraceSecs + Floor(activeSecs / BreakEverySecs) * BreakAllowSecs
}

; Idle that still counts after the allowance is used up (never negative).
ClockCountedIdle(rawIdle, allowance) {
    return rawIdle > allowance ? rawIdle - allowance : 0
}

; One more exam finished; returns true when the goal is reached (and starts the next round).
GoalAdvance() {
    global GoalTarget, GoalCount, GoalRounds, GoalStartTick
    if (GoalTarget <= 0)
        return false
    GoalCount++
    if (GoalCount < GoalTarget)
        return false
    mins := Round((A_TickCount - GoalStartTick) / 60000, 1)
    GoalRounds++
    GoalCount := 0
    GoalStartTick := A_TickCount
    ShowCelebration(GoalTarget, GoalRounds, mins)
    return true
}
; ==== END clock-core ====

; Celebration banner: does not take focus from chk060, closes itself after 4 s.
ShowCelebration(target, rounds, mins) {
    global CelebFrame := 0, CelebStar
    Gui, Celeb:Destroy
    Gui, Celeb:+AlwaysOnTop -Caption +ToolWindow +E0x20
    Gui, Celeb:Color, FFD54F
    Gui, Celeb:Font, s36 bold, Microsoft JhengHei
    Gui, Celeb:Add, Text, x0 y25 w560 Center vCelebStar BackgroundTrans, ★ 小目標達成！ ★
    Gui, Celeb:Font, s16 normal, Microsoft JhengHei
    Gui, Celeb:Add, Text, x0 y100 w560 Center BackgroundTrans, % "連續完成 " target " 件　第 " rounds " 輪　用時 " mins " 分"
    Gui, Celeb:Add, Text, x0 y135 w560 Center BackgroundTrans, 繼續保持！
    Gui, Celeb:Show, w560 h180 NoActivate, Goal
    SoundPlay, *64
    SetTimer, CelebAnimate, 250
    SetTimer, CelebClose, -4000
}

CelebAnimate:
    CelebFrame++
    CelebColors := ["FFD54F", "FF8A65", "81C784", "64B5F6", "BA68C8"]
    Gui, Celeb:Color, % CelebColors[Mod(CelebFrame, CelebColors.Length()) + 1]
    GuiControl, Celeb:, CelebStar, % Mod(CelebFrame, 2) ? "☆ 小目標達成！ ☆" : "★ 小目標達成！ ★"
    return

CelebClose:
    SetTimer, CelebAnimate, Off
    Gui, Celeb:Destroy
    return
