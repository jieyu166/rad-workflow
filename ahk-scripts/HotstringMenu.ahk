/*
Hotstring Menu Function HotstringMenu(TextList) and Subroutine HotstringMenuAction:
=============================================
Found at:
http://www.computoredge.com/AutoHotkey/Free_AutoHotkey_Scripts_and_Apps_for_Learning_and_Generating_Ideas.html#HotstringMenu

Originally, discussed the in the book, "Beginning AutoHotkey Hotstrings: 
A Practical Guide for Creative AutoCorrection, Text Expansion and Text Replacement", found at:
https://www.computoredgebooks.com/Beginning-AutoHotkey-Hotstrings-All-File-Formats_c40.htm?sourceCode=AHKScript

The following function and subroutine creates a menu of replacement option when
activating the a Hotstring. Call the function in the form:
:x:flux::TextMenu("Flux | &0,Flux #&1,Flux #&2")
The vertical bar delimiter | allows the addition of descriptive tags and single-key
shortcuts (e.g. &0 for the zero key) which will not appear in the replacement text.

November 22, 2019, Now includes the three-parameter variadic function 
HotstringMenuV(MenuType,Handle,MenuArray*) for using simple and associative
arrays.
*/

; Examples of arrays set up in the auto-execute section:

; Original HotstringMenu() function:

; 全域變數用於儲存項目文字
;global MenuItemTexts := {}
;global CurrentTextForMenu := ""

; 擴展版的 HotstringMenuV - 支援子選單和選擇標記

; Variadic function HotstringMenuV(MenuType,Handle,MenuArray*)
; 修改 HotstringMenuV 函數以支援選擇標記
HotstringMenuV(MenuType,Handle,MenuArray*)
{
  global MenuItemTexts := {}  ; 儲存原始文字
  submen := 0
  cnt := 1
  
  For Each, Item in MenuArray
  {
    ; 檢查特殊標記
    hasLtRt := InStr(Item, "{LtRt}")
    hasLungSel := InStr(Item, "{LungSel}")
    hasLungDxSel := InStr(Item, "{LungDxSel}")
    hasSelection := hasLtRt || hasLungSel || hasLungDxSel
    
    If InStr(Item,"BRK",true){
      Menu, MyMenu, Add  ; 添加分隔线
      Continue 
    }
    Else if InStr(Item,"SUBMENU",true)
    {
        submen := mod(submen + 1,2)
        Continue 
    }
    Else if InStr(Item,"SUBNAME",true)
    {   
        Item := SubStr(Item,8)
        If (MenuType = "A")
            Menu, MyMenu, Add, % "&" Chr(cnt+96) " " Item, :MySub
        Else If (MenuType = "N")
            Menu, MyMenu, Add, % "&" cnt " " Item, :MySub
        Else
            Menu, MySub, Add, % Item, % Handle
        cnt := cnt +1
        Continue
    }
    
    ; 根據是否有選擇標記決定使用哪個處理器
    handlerLabel := hasSelection ? "MenuItemWithSelection" : Handle
    
    ; 如果有選擇標記，儲存原始文字
    if (hasSelection) {
        menuKey := "Item_" . cnt
        MenuItemTexts[menuKey] := Item
        
        ; 移除標記用於顯示
        displayItem := Item
        displayItem := StrReplace(displayItem, "{LtRt}", "[選擇]")
        displayItem := StrReplace(displayItem, "{LungSel}", "[肺葉]")
        displayItem := StrReplace(displayItem, "{LungDxSel}", "[診斷]")
    } else {
        displayItem := Item
    }
    
    If(submen){
        If (MenuType = "A")
            Menu, MySub, Add, % "&" Chr(cnt+96) " " displayItem, % handlerLabel
        Else If (MenuType = "N")
            Menu, MySub, Add, % "&" cnt "  " displayItem, % handlerLabel
        Else
            Menu, MySub, Add, % displayItem , % handlerLabel
    }Else{
        If (MenuType = "A")
            Menu, MyMenu, Add, % "&" Chr(cnt+96) " " displayItem, % handlerLabel
        Else If (MenuType = "N")
            Menu, MyMenu, Add, % "&" cnt "  " displayItem, % handlerLabel
        Else
            Menu, MyMenu, Add, % displayItem , % handlerLabel
    }
    cnt := cnt +1
  }
  
  Menu, MyMenu, Show
  Menu, MyMenu, DeleteAll
  Try Menu, MySub, DeleteAll
}

; 確保所有需要的標籤都存在且正確定義

; MenuShortcut 標籤
MenuShortcut:
  TextOut := SubStr(A_ThisMenuItem, 4)
  SendInput {raw}%TextOut%
Return

; MenuShortcut2 標籤 - 用 | 分隔簡寫跟輸入文字
MenuShortcut2:
  TextOut := SubStr(A_ThisMenuItem, 4)
  If(InStr(TextOut,"|")){
    InsertText := StrSplit(TextOut, "|") 
    TextOut:= StrReplace(RTrim(InsertText[2]), "&")
  }
  SendInput {raw}%TextOut%
Return

; HotstringMenuAction 標籤
HotstringMenuAction:
  InsertText := StrSplit(A_ThisMenuItem, "|")
  TextOut := StrReplace(RTrim(InsertText[1]), "&")
  SendInput {raw}%TextOut%
Return

; 處理包含選擇標記的項目
MenuItemWithSelection:
    ; 從點擊的項目找回原始文字
    clickedItem := A_ThisMenuItem
    originalText := ""
    
    ; 移除快捷鍵前綴
    cleanText := RegExReplace(clickedItem, "^&[a-zA-Z0-9]\s+", "")
    
    ; 在儲存的文字中尋找
    for key, value in MenuItemTexts {
        testValue := value
        testValue := StrReplace(testValue, "{LtRt}", "[選擇]")
        testValue := StrReplace(testValue, "{LungSel}", "[肺葉]")
        testValue := StrReplace(testValue, "{LungDxSel}", "[診斷]")
        
        if (testValue = cleanText) {
            originalText := value
            break
        }
    }
    
    ; 根據標記類型顯示子選單
    if (InStr(originalText, "{LtRt}")) {
        ShowLtRtSubMenu(originalText)
    }
    else if (InStr(originalText, "{LungSel}")) {
        ShowLungSubMenu(originalText)
    }
    else if (InStr(originalText, "{LungDxSel}")) {
        ShowDxSubMenu(originalText)
    }
    else {
        ; 沒有找到標記，直接輸出
        SendInput {raw}%originalText%%A_EndChar%
    }
Return

; LtRt 子選單
ShowLtRtSubMenu(text) {
    global SelectedMenuText := text
    
    Menu, LtRtSub, Add, &Left, LtRtSubHandler
    Menu, LtRtSub, Add, &Right, LtRtSubHandler  
    Menu, LtRtSub, Add, &Bilateral, LtRtSubHandler
    Menu, LtRtSub, Show
    Menu, LtRtSub, Delete
}

LtRtSubHandler:
    selection := RegExReplace(A_ThisMenuItem, "&", "")
    output := StrReplace(SelectedMenuText, "{LtRt}", selection)
    SendInput {raw}%output%%A_EndChar%
Return

; Lung 子選單
ShowLungSubMenu(text) {  ; 右側 REW 左側 UIO 雙側 BN
    global SelectedMenuText := text

    ; Same lobes again under "&a": output "<lobe> and other lobes" (appended last so existing keys keep their order)
    for i, lobe in ["righ&t upper lung(RUL)", "right middl&e lung(RML)", "right lo&wer lung(RLL)", "&right lung"
        , "left &upper lung(LUL)", "left upper lung(LUL) l&ingula", "left l&ower lung(LLL)", "&left lung"
        , "&both lungs", "both u&pper lungs", "both &middle lungs", "both lower lu&ngs"]
        Menu, LungSubOther, Add, %lobe%, LungSubOtherHandler
    
    Menu, LungSub, Add, righ&t upper lung(RUL), LungSubHandler
    Menu, LungSub, Add, right middl&e lung(RML), LungSubHandler
    Menu, LungSub, Add, right lo&wer lung(RLL), LungSubHandler
	Menu, LungSub, Add, &right lung, LungSubHandler
    Menu, LungSub, Add, left &upper lung(LUL), LungSubHandler
    Menu, LungSub, Add, left upper lung(LUL) l&ingula, LungSubHandler
    Menu, LungSub, Add, left l&ower lung(LLL), LungSubHandler
    Menu, LungSub, Add, &left lung, LungSubHandler
	Menu, LungSub, Add, &both lungs, LungSubHandler
	Menu, LungSub, Add, both u&pper lungs, LungSubHandler
	Menu, LungSub, Add, both &middle lungs, LungSubHandler
    Menu, LungSub, Add, both lower lu&ngs, LungSubHandler
    Menu, LungSub, Add, 右側 TREW 左側 UIOL 雙側 BPMN, LungSubHandler
    Menu, LungSub, Add, _, LungSubHandler
    Menu, LungSub, Add, &a ... and other lobes, :LungSubOther
    Menu, LungSub, Show
    Menu, LungSub, Delete
    Menu, LungSubOther, Delete
}

LungSubOtherHandler:
    selection := RegExReplace(A_ThisMenuItem, "&", "") . " and other lobes"
    output := StrReplace(SelectedMenuText, "{LungSel}", selection)
    SendInput {raw}%output%%A_EndChar%
Return

LungSubHandler:
    selection := RegExReplace(A_ThisMenuItem, "&", "")
    output := StrReplace(SelectedMenuText, "{LungSel}", selection)
    SendInput {raw}%output%%A_EndChar%
Return

; Dx 子選單
ShowDxSubMenu(text) {
    global SelectedMenuText := text
    
    Menu, DxSub, Add, DDx: &pneumonia, DxSubHandler
    Menu, DxSub, Add, DDx: pulmonary &edema, DxSubHandler
    Menu, DxSub, Add, DDx: &atelectasis, DxSubHandler
    Menu, DxSub, Add, DDx: &tumor, DxSubHandler
    Menu, DxSub, Add, &Clinical correlation is needed, DxSubHandler
    Menu, DxSub, Show
    Menu, DxSub, Delete
}

DxSubHandler:
    selection := RegExReplace(A_ThisMenuItem, "&", "")
    output := StrReplace(SelectedMenuText, "{LungDxSel}", selection)
    SendInput {raw}%output%%A_EndChar%
Return


; =============================================================================
; HotstringMenuMulti — 多選版 hotstring menu (2026-05-03 新增)
; =============================================================================
; 用法（簽名相容於 HotstringMenuV）：
;   HotstringMenuMulti("A", "MenuShortcut", "item1", "item2", "BRK", "item3", ...)
;
; - MenuType: "A"=字母 mnemonic (a,b,c,...) / "N"=數字 mnemonic (1,2,3,...)
; - Handle:   "MenuShortcut"  → 項目即顯示文字也是輸出文字
;             "MenuShortcut2" → 項目以 "顯示|輸出" 區隔（與 V 版一致）
; - 後續為項目；"BRK" 為水平分隔線
; - "LINES"（單獨一項）：改為每個勾選項目自成一行（不加 ", " 與結尾 "."）
; - 項目開頭 "[x]"：預設打勾
;
; 輸出格式：勾選項目按 MenuArray 順序串接，分隔字 ", "，結尾自動補 "."
; 操作：
;   Space   切換目前焦點 checkbox
;   Enter   確認送出
;   Esc     取消（不送任何字）
;   Alt+x   切換對應 mnemonic 項目（x = a/b/c... 或 1/2/3...）
;
; 注意：
; - 不支援 SUBMENU/SUBNAME/{LtRt}/{LungSel}/{LungDxSel} 子選單（多選模式不適合）
; - 設計目標為「可同時並存」的事實列表（如 s/p ...、多重肺所見），
;   互斥型選單（如 cardiomegaly vs normal heart）請繼續用 HotstringMenuV。
; =============================================================================

HotstringMenuMulti(MenuType, Handle, MenuArray*)
{
    global HMM_Items, HMM_Lines
    HMM_Items := []
    HMM_Lines := false

    Gui, HMM:Destroy   ; 防止前次殘留
    Gui, HMM:New, +AlwaysOnTop +ToolWindow +OwnDialogs +LabelHMMGui, HotstringMenuMulti
    Gui, HMM:Font, s11, 微軟正黑體
    Gui, HMM:Margin, 12, 10
    Gui, HMM:Add, Text, xm w560, 多選 — Space=切換  Enter=確認  Esc=取消  (Alt+字母直接切換)

    cnt := 1
    for idx, Item in MenuArray {
        if (Item = "BRK") {
            Gui, HMM:Add, Text, xm w560 h2 0x10
            continue
        }
        if (InStr(Item, "SUBMENU", true) || InStr(Item, "SUBNAME", true))
            continue   ; 多選不支援子選單
        if (Item == "LINES") {
            HMM_Lines := true   ; one checked item per line instead of ", " joined
            continue
        }

        ; "[x]" prefix = checked by default
        checkedOpt := ""
        if (SubStr(Item, 1, 3) = "[x]") {
            checkedOpt := "Checked"
            Item := SubStr(Item, 4)
        }

        displayText := Item
        outputText := Item
        if (Handle = "MenuShortcut2" && InStr(Item, "|")) {
            parts := StrSplit(Item, "|")
            displayText := parts[1]
            outputText := RTrim(parts[2])
        }

        if (MenuType = "A")
            label := "&" . Chr(cnt + 96) . "  " . displayText
        else if (MenuType = "N")
            label := "&" . cnt . "  " . displayText
        else
            label := displayText

        Gui, HMM:Add, CheckBox, xm w560 h22 hwndhCB %checkedOpt%, % label
        HMM_Items.Push({hwnd: hCB, text: outputText})
        cnt += 1
    }

    Gui, HMM:Add, Text, xm w560 h2 0x10
    Gui, HMM:Add, Button, xm w140 h34 gHMM_OK Default, 確定 (Enter)
    Gui, HMM:Add, Button, x+10 yp w140 h34 gHMM_Cancel, 取消 (Esc)

    Gui, HMM:Show,, HotstringMenuMulti
}

HMM_OK:
    HMM_Picked := []
    for i, info in HMM_Items {
        ControlGet, HMM_Val, Checked,,, % "ahk_id " . info.hwnd
        if (HMM_Val)
            HMM_Picked.Push(info.text)
    }
    HMM_N := HMM_Picked.Length()
    Gui, HMM:Destroy
    if (HMM_N > 0) {
        HMM_Out := HMM_Join(HMM_Picked, HMM_Lines)
        ; 解析 {LtRt} / {LungSel} / {LungDxSel} placeholder
        HMM_Out := HMM_ResolvePlaceholders(HMM_Out)
        SendInput {raw}%HMM_Out%
    }
Return

; ==== BEGIN hmm-join (pure function, unit-tested) ====
; Default: "a, b, c."   LINES mode: one item per line, each followed by Enter
; (items keep their own punctuation; in {raw} SendInput `r is sent as Enter).
HMM_Join(texts, lines)
{
    out := ""
    for i, t in texts
        out .= lines ? t . "`r" : (i = 1 ? "" : ", ") . t
    return lines ? out : out . "."
}
; ==== END hmm-join ====

HMM_Cancel:
HMMGuiClose:
HMMGuiEscape:
    Gui, HMM:Destroy
Return


; ----------------------------------------------------------------------
; Placeholder 解析：{LtRt} / {LungSel} / {LungDxSel} 逐一彈窗讓使用者選
; ----------------------------------------------------------------------
HMM_ResolvePlaceholders(text)
{
    global HMM_PickResult, HMM_PickDone
    while (InStr(text, "{LtRt}")) {
        HMM_PickResult := "", HMM_PickDone := false
        Gui, HMMPick:Destroy
        Gui, HMMPick:New, +AlwaysOnTop +ToolWindow +OwnDialogs +LabelHMMPickGui, 選擇
        Gui, HMMPick:Font, s12, 微軟正黑體
        Gui, HMMPick:Margin, 12, 12
        Gui, HMMPick:Add, Text, , {LtRt} 選擇：
        Gui, HMMPick:Add, Button, w110 h40 gHMMPickLtRtL Default, &Left
        Gui, HMMPick:Add, Button, x+5 yp w110 h40 gHMMPickLtRtR, &Right
        Gui, HMMPick:Add, Button, x+5 yp w110 h40 gHMMPickLtRtB, &Bilateral
        Gui, HMMPick:Show, , HMM 選擇
        while (!HMM_PickDone)
            Sleep 30
        choice := (HMM_PickResult = "") ? "_" : HMM_PickResult
        text := StrReplace(text, "{LtRt}", choice, , 1)
    }
    while (InStr(text, "{LungSel}")) {
        HMM_PickResult := "", HMM_PickDone := false
        Gui, HMMPick:Destroy
        Gui, HMMPick:New, +AlwaysOnTop +ToolWindow +OwnDialogs +LabelHMMPickGui, 選擇
        Gui, HMMPick:Font, s12, 微軟正黑體
        Gui, HMMPick:Margin, 12, 12
        Gui, HMMPick:Add, Text, , {LungSel} 選擇肺葉：
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungRUL, righ&t upper lung (RUL)
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungRML, right middl&e lung (RML)
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungRLL, right lo&wer lung (RLL)
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungRT, &right lung
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungLUL, left &upper lung (LUL)
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungLULling, left upper lung l&ingula
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungLLL, left l&ower lung (LLL)
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungLT, &left lung
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungBI, &bilateral lung
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungBL, bilateral lo&wer lung
        Gui, HMMPick:Add, Button, w220 h32 gHMMPickLungUS, _
        Gui, HMMPick:Show, , HMM 選擇
        while (!HMM_PickDone)
            Sleep 30
        choice := (HMM_PickResult = "") ? "_" : HMM_PickResult
        text := StrReplace(text, "{LungSel}", choice, , 1)
    }
    while (InStr(text, "{LungDxSel}")) {
        HMM_PickResult := "", HMM_PickDone := false
        Gui, HMMPick:Destroy
        Gui, HMMPick:New, +AlwaysOnTop +ToolWindow +OwnDialogs +LabelHMMPickGui, 選擇
        Gui, HMMPick:Font, s12, 微軟正黑體
        Gui, HMMPick:Margin, 12, 12
        Gui, HMMPick:Add, Text, , {LungDxSel} 選擇 DDx：
        Gui, HMMPick:Add, Button, w260 h36 gHMMPickDxPna, DDx: &pneumonia
        Gui, HMMPick:Add, Button, w260 h36 gHMMPickDxEdema, DDx: pulmonary &edema
        Gui, HMMPick:Add, Button, w260 h36 gHMMPickDxAtel, DDx: &atelectasis
        Gui, HMMPick:Add, Button, w260 h36 gHMMPickDxTumor, DDx: &tumor
        Gui, HMMPick:Add, Button, w260 h36 gHMMPickDxClin, &Clinical correlation is needed
        Gui, HMMPick:Show, , HMM 選擇
        while (!HMM_PickDone)
            Sleep 30
        choice := (HMM_PickResult = "") ? "_" : HMM_PickResult
        text := StrReplace(text, "{LungDxSel}", choice, , 1)
    }
    return text
}

; --- LtRt buttons ---
HMMPickLtRtL:
    HMM_PickResult := "left", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLtRtR:
    HMM_PickResult := "right", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLtRtB:
    HMM_PickResult := "bilateral", HMM_PickDone := true
    Gui, HMMPick:Destroy
return

; --- Lung buttons ---
HMMPickLungRUL:
    HMM_PickResult := "right upper lung (RUL)", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungRML:
    HMM_PickResult := "right middle lung (RML)", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungRLL:
    HMM_PickResult := "right lower lung (RLL)", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungRT:
    HMM_PickResult := "right lung", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungLUL:
    HMM_PickResult := "left upper lung (LUL)", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungLULling:
    HMM_PickResult := "left upper lung (LUL) lingula", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungLLL:
    HMM_PickResult := "left lower lung (LLL)", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungLT:
    HMM_PickResult := "left lung", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungBI:
    HMM_PickResult := "bilateral lung", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungBL:
    HMM_PickResult := "bilateral lower lung", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickLungUS:
    HMM_PickResult := "_", HMM_PickDone := true
    Gui, HMMPick:Destroy
return

; --- Dx buttons ---
HMMPickDxPna:
    HMM_PickResult := "DDx: pneumonia", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickDxEdema:
    HMM_PickResult := "DDx: pulmonary edema", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickDxAtel:
    HMM_PickResult := "DDx: atelectasis", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickDxTumor:
    HMM_PickResult := "DDx: tumor", HMM_PickDone := true
    Gui, HMMPick:Destroy
return
HMMPickDxClin:
    HMM_PickResult := "Clinical correlation is needed", HMM_PickDone := true
    Gui, HMMPick:Destroy
return

; --- Cancel/Close ---
HMMPickGuiClose:
HMMPickGuiEscape:
    HMM_PickResult := "_", HMM_PickDone := true
    Gui, HMMPick:Destroy
return