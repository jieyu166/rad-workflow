; ============================================================================
; usbatch; 整批影像分析：裁掉整個資料夾影像的上方病人資訊 -> 選 prompt -> 一次送 LLM
;
; Independent from usaigui (US.ahk): own window, state and timer. Only pure helpers are
; shared (B64EncodeFile, ActivateHIS). GDI+ is called directly because Gdip.ahk passes
; pointers as 32-bit values, which can fail at random in 64-bit AutoHotkey. Included after the auto-execute section
; has ended, so nothing may rely on top-level assignments; state is set in USB_NewState().
;
; Privacy rules: only files cropped by this window are uploaded, a crop failure stops the
; run, and original file names never enter the request.
; ============================================================================

::usbatch::
ShowUSBatch:
    Gui, USB:+LastFoundExist        ; also finds the window while it is hidden after an insert
    if (WinExist()) {
        Gui, USB:Show
        return
    }
    USB_NewState()
    Gui, USB:New,, 整批影像分析 (usbatch)
    Gui, USB:Font, s10

    Gui, USB:Add, GroupBox, x10 y5 w500 h120, 1. 裁切病人資訊
    Gui, USB:Add, Edit, x20 y28 w370 h24 vUSB_Folder ReadOnly
    Gui, USB:Add, Button, x395 y27 w105 h26 gUSB_PickFolder vUSB_BtnPick, 選擇資料夾
    Gui, USB:Add, Text, x20 y65 w95 h22, 切除上方 (`%):
    Gui, USB:Add, Edit, x115 y62 w50 h24 vUSB_TopPct Number, % USB_DefaultTopPct()
    Gui, USB:Add, Button, x180 y60 w110 h28 gUSB_Crop vUSB_BtnCrop, 整批裁切
    Gui, USB:Add, Button, x300 y60 w120 h28 gUSB_OpenOut vUSB_BtnOpen Disabled, 開啟裁切資料夾
    Gui, USB:Add, Text, x20 y96 w480 h22 vUSB_CropInfo, 原圖不會更動；裁切圖存到該資料夾下的新子資料夾

    Gui, USB:Add, GroupBox, x10 y130 w500 h500, 2. 逐張確認沒有病人資訊
    Gui, USB:Add, Picture, x20 y152 w480 h380 vUSB_Pic
    Gui, USB:Add, Button, x20 y540 w60 h28 gUSB_Prev vUSB_BtnPrev Disabled, 上一張
    Gui, USB:Add, Button, x85 y540 w60 h28 gUSB_Next vUSB_BtnNext Disabled, 下一張
    Gui, USB:Add, Text, x155 y545 w345 h20 vUSB_PicInfo
    Gui, USB:Font, s10 bold
    Gui, USB:Add, CheckBox, x20 y578 w470 h40 vUSB_Confirmed gUSB_ConfirmChanged Disabled, 我已確認全部裁切圖都沒有姓名、病歷號等病人資訊
    Gui, USB:Font, s10 norm

    Gui, USB:Add, GroupBox, x520 y5 w470 h295, 3. 選擇 prompt 並送出（可直接修改內容）
    Gui, USB:Add, DropDownList, x530 y28 w290 vUSB_Prompt gUSB_LoadPromptText
    Gui, USB:Add, Button, x830 y27 w150 h26 gUSB_OpenPromptDir, 開啟 prompt 資料夾
    Gui, USB:Add, Edit, x530 y60 w450 h160 vUSB_PromptText Multi WantReturn VScroll
    Gui, USB:Add, Text, x530 y232 w45 h20, 模型:
    Gui, USB:Add, DropDownList, x575 y228 w200 vUSB_Model Choose1, % USB_ModelList()
    Gui, USB:Add, Button, x785 y226 w120 h28 gUSB_Send vUSB_BtnSend Disabled, 送出分析
    Gui, USB:Add, Button, x910 y226 w70 h28 gUSB_Cancel vUSB_BtnCancel Disabled, 取消
    Gui, USB:Add, Text, x530 y266 w450 h24 vUSB_SendInfo

    Gui, USB:Add, GroupBox, x520 y305 w470 h325, 4. 結果（AI 草稿，須由醫師核對）
    Gui, USB:Add, Edit, x530 y328 w450 h255 vUSB_Result Multi WantReturn VScroll
    Gui, USB:Add, Button, x530 y592 w110 h28 gUSB_Insert, 插入報告
    Gui, USB:Add, Button, x650 y592 w110 h28 gUSB_Copy, 複製結果

    Gui, USB:Add, Text, x10 y638 w980 h20 vUSB_Status, 請先選擇 PACS 匯出的影像資料夾
    USB_FillPromptList()
    Gui, USB:Show, w1000 h665
return

USBGuiClose:
USBGuiEscape:
    USB_StopRequest()
    USB_NewState()
    Gui, USB:Destroy
return

; ---- 1. 裁切 ---------------------------------------------------------------
USB_PickFolder:
    if (USB_IsActive())
        return
    Gui, USB:+OwnDialogs
    FileSelectFolder, USB_Picked, , 2, 選擇 PACS 匯出的影像資料夾（請確認只有同一位病人的影像）
    if (USB_Picked = "")
        return
    USB_ClearCropped()
    USB_State.folder := RTrim(USB_Picked, "\")
    GuiControl, USB:, USB_Folder, % USB_State.folder
    USB_Count := USB_ListImages(USB_State.folder).Length()
    if (USB_Count)
        USB_SetStatus("找到 " . USB_Count . " 張影像，請按「整批裁切」")
    else
        USB_SetStatus("這一層資料夾沒有 JPG／PNG／BMP，若影像在子資料夾，請直接選那個子資料夾")
return

USB_Crop:
    USB_DoCrop()
return

USB_OpenOut:
    if (USB_State.outDir != "")
        Run, % "explorer.exe """ . USB_State.outDir . """"
return

USB_Prev:
    USB_ShowImage(USB_State.index - 1)
return

USB_Next:
    USB_ShowImage(USB_State.index + 1)
return

USB_ConfirmChanged:
    Gui, USB:Submit, NoHide
    USB_UpdateSendButton()
return

; ---- 2. 送出 ---------------------------------------------------------------
USB_LoadPromptText:
    Gui, USB:Submit, NoHide
    USB_Text := USB_ReadPrompt(USB_Prompt, USB_Err)
    GuiControl, USB:, USB_PromptText, %USB_Text%
    if (USB_Err != "")
        USB_SetStatus("錯誤：" . USB_Err)
return

USB_OpenPromptDir:
    Run, % "explorer.exe """ . USB_PromptDir() . """"
return

USB_Send:
    USB_DoSend()
return

USB_Poll:
    Critical        ; closing or cancelling must not slip in while the reply is being handled
    if (!IsObject(USB_State.whr)) {
        SetTimer, USB_Poll, Off
        return
    }
    USB_Elapsed := Round((A_TickCount - USB_State.start) / 1000)
    USB_Done := false
    USB_Err := ""
    try
        USB_Done := USB_State.whr.WaitForResponse(0)
    catch USB_Ex
        USB_Err := "連線失敗：" . SubStr(USB_Ex.Message, 1, 160)
    if (USB_Err = "" && !USB_Done) {
        if (USB_Elapsed > 330)
            USB_Err := "逾時（超過 330 秒）"
        else {
            USB_SetStatus(USB_State.model . " 分析中... " . USB_Elapsed . " 秒")
            return
        }
    }
    USB_Text := ""
    if (USB_Err = "")
        USB_Text := USB_ReadResponse(USB_State.whr, USB_State.model, USB_Err)
    USB_Used := USB_State.model
    USB_StopRequest()
    USB_State.partial := USB_Err != ""
    if (USB_State.partial && USB_Text != "")
        USB_Text := "【不完整，請勿直接使用】" . USB_Err . "`n`n" . USB_Text
    GuiControl, USB:, USB_Result, %USB_Text%
    if (USB_Err != "")
        USB_SetStatus("錯誤：" . USB_Err)
    else
        USB_SetStatus("完成（" . USB_Used . "，" . USB_Elapsed . " 秒）。AI 草稿，請逐項核對影像")
return

USB_Cancel:
    USB_State.cancelled := true
    USB_StopRequest()
    USB_SetStatus("已取消")
return

USB_Copy:
    Gui, USB:Submit, NoHide
    if (USB_Result != "") {
        Clipboard := USB_Result
        USB_SetStatus("結果已複製到剪貼簿")
    }
return

USB_Insert:
    Gui, USB:Submit, NoHide
    USB_Text := USB_ReportPart(USB_Result)
    if (USB_Text = "")
        return
    if (USB_State.partial) {
        USB_SetStatus("錯誤：結果不完整，不能插入報告，請重新分析")
        return
    }
    if (!WinExist("ahk_exe chk060.exe")) {
        USB_SetStatus("錯誤：找不到 chk060 報告視窗，可改按「複製結果」")
        return
    }
    Gui, USB:Hide
    ActivateHIS()
    WinWaitActive, ahk_exe chk060.exe,, 2
    if (ErrorLevel) {
        Gui, USB:Show
        USB_SetStatus("錯誤：chk060 沒有切到前景，尚未插入，請再試一次或改按「複製結果」")
        return
    }
    Sleep, 100
    ; {Raw}: model output may contain # ! + ^ { } which are modifier keys otherwise.
    SendInput, {Raw}%USB_Text%
return

; ============================================================================
; Functions
; ============================================================================
USB_NewState() {
    global USB_State
    USB_State := {folder: "", outDir: "", outName: "", files: [], index: 0, busy: false, cancelled: false, partial: false, whr: "", start: 0, model: ""}
}

; Cropping, building the request, or waiting for the reply.
USB_IsActive() {
    global USB_State
    return USB_State.busy || IsObject(USB_State.whr)
}

; A click can interrupt a running crop or send. Each run keeps the state object it started
; with; once the window was closed (new object) or cancelled, that run must stop.
USB_Stopped(job) {
    global USB_State
    return job != USB_State || job.cancelled
}

USB_DoCrop() {
    global USB_State, USB_TopPct
    if (USB_IsActive())
        return
    job := USB_State
    Gui, USB:Submit, NoHide
    job.busy := true, job.cancelled := false
    error := USB_CropFolder(job, USB_TopPct)
    job.busy := false
    if (job != USB_State)
        return
    USB_UpdateSendButton()
    if (error != "") {
        USB_SetStatus(job.cancelled ? "已取消" : "錯誤：" . error)
        return
    }
    GuiControl, USB:Enable, USB_BtnOpen
    GuiControl, USB:Enable, USB_BtnPrev
    GuiControl, USB:Enable, USB_BtnNext
    GuiControl, USB:, USB_CropInfo, % "已裁切 " . job.files.Length() . " 張 → " . job.outName
    GuiControl, USB:, USB_SendInfo, % USB_SizeText()
    USB_SetStatus("裁切完成，請逐張確認後勾選，再送出")
    USB_ShowImage(1)
}

USB_DoSend() {
    global USB_State, USB_Confirmed, USB_PromptText, USB_Model, API_KEY, API_KEY3
    if (USB_IsActive())
        return
    job := USB_State
    Gui, USB:Submit, NoHide
    if (!USB_Confirmed || !job.files.Length())
        return
    if (Trim(USB_PromptText, " `t`r`n") = "") {
        USB_SetStatus("錯誤：prompt 是空白的")
        return
    }
    key := USB_IsClaude(USB_Model) ? API_KEY3 : API_KEY
    if (key = "") {
        USB_SetStatus("錯誤：尚未設定 " . (USB_IsClaude(USB_Model) ? "Claude" : "GPT") . " Key，請按 Win+\ 開啟設定管理器")
        return
    }
    job.busy := true, job.cancelled := false, job.partial := false
    USB_UpdateSendButton()
    GuiControl, USB:, USB_Result,
    USB_SetStatus("正在準備 " . job.files.Length() . " 張影像...")
    error := USB_StartRequest(job, USB_Model, USB_PromptText, key)
    job.busy := false
    if (job != USB_State)
        return
    USB_UpdateSendButton()
    if (error != "")
        USB_SetStatus(job.cancelled ? "已取消" : "錯誤：" . error)
    else if (IsObject(job.whr))
        SetTimer, USB_Poll, 500
}

; 12% of the 960x720 INFINITT export (87 px) removes name, chart number, date and the
; accession number (its first 8 digits are the chart number) but keeps Srs/Img and the
; whole ultrasound field, which starts at row 86. 10% leaves the accession number readable.
USB_DefaultTopPct() {
    return 12
}

USB_SetStatus(text) {
    GuiControl, USB:, USB_Status, %text%
}

USB_ModelList() {
    return "gpt-6-astra|gpt-5.6-terra|gpt-5.6-luna|claude-opus-5-6|claude-sonnet-5-6"
}

USB_IsClaude(model) {
    return SubStr(model, 1, 7) = "claude-"
}

USB_UpdateSendButton() {
    global USB_State, USB_Confirmed
    active := USB_IsActive()
    ready := USB_Confirmed && USB_State.files.Length() && !active
    GuiControl, % "USB:" . (ready ? "Enable" : "Disable"), USB_BtnSend
    GuiControl, % "USB:" . (active ? "Enable" : "Disable"), USB_BtnCancel
    ; Re-cropping during an upload would change what the reader is checking.
    GuiControl, % "USB:" . (active ? "Disable" : "Enable"), USB_BtnCrop
    GuiControl, % "USB:" . (active ? "Disable" : "Enable"), USB_BtnPick
    GuiControl, % "USB:" . (USB_State.files.Length() && !active ? "Enable" : "Disable"), USB_Confirmed
}

; Forget the current crop and its result (it may be another patient's): nothing can be sent until a new crop is made and confirmed.
USB_ClearCropped() {
    global USB_State, USB_Confirmed
    USB_State.files := []
    USB_State.outDir := ""
    USB_State.outName := ""
    USB_State.index := 0
    USB_State.partial := false
    USB_Confirmed := 0
    GuiControl, USB:, USB_Result,
    GuiControl, USB:, USB_Confirmed, 0
    GuiControl, USB:, USB_Pic,
    GuiControl, USB:, USB_PicInfo,
    GuiControl, USB:, USB_SendInfo,
    for _, ctrl in ["USB_BtnOpen", "USB_BtnPrev", "USB_BtnNext"]
        GuiControl, USB:Disable, %ctrl%
    USB_UpdateSendButton()
}

USB_NaturalCompare(a, b) {
    return DllCall("shlwapi\StrCmpLogicalW", "WStr", a, "WStr", b, "Int")
}

; This folder level only: subfolders may belong to other patients or to an earlier crop.
USB_ListImages(folder) {
    list := ""
    Loop, Files, %folder%\*.*, F
    {
        if A_LoopFileExt in jpg,jpeg,png,bmp
            list .= (list = "" ? "" : "`n") . A_LoopFileName
    }
    Sort, list, F USB_NaturalCompare
    names := []
    Loop, Parse, list, `n
        names.Push(A_LoopField)
    return names
}

; Crops every image; returns "" or an error. Any failure discards the whole run.
USB_CropFolder(job, topPct) {
    USB_ClearCropped()
    folder := job.folder
    if (folder = "" || !InStr(FileExist(folder), "D"))
        return "請先選擇資料夾"
    if topPct is not integer
        return "切除比例請填 1 到 50"
    if (topPct < 1 || topPct > 50)
        return "切除比例請填 1 到 50"
    names := USB_ListImages(folder)
    imgCount := names.Length()
    if (!imgCount)
        return "資料夾內沒有 JPG／PNG／BMP 影像"
    if (imgCount > 100)
        return "共 " . imgCount . " 張，超過一次 100 張的上限，請分批"
    outName := "_deid_" . A_Now
    outDir := folder . "\" . outName
    FileCreateDir, %outDir%
    if (ErrorLevel)
        return "無法建立資料夾：" . outDir
    token := USB_GdipStart()
    if (!token)
        return "無法啟動 GDI+"
    files := []
    error := ""
    for i, name in names {
        if (USB_Stopped(job)) {
            error := "已取消"
            break
        }
        USB_SetStatus("裁切中 " . i . " / " . imgCount)
        outPath := outDir . "\" . Format("{:03}", i) . ".jpg"
        if (!USB_CropTop(folder . "\" . name, outPath, topPct, w, h)) {
            error := "第 " . i . " 張裁切失敗（" . name . "），已停止，沒有任何影像可送出"
            break
        }
        if (USB_Stopped(job)) {
            error := "已取消"
            break
        }
        FileGetSize, bytes, %outPath%
        files.Push({path: outPath, source: name, w: w, h: h, bytes: bytes})
    }
    DllCall("gdiplus\GdiplusShutdown", "Ptr", token)
    if (error != "")
        return error
    job.files := files
    job.outDir := outDir
    job.outName := outName
    return ""
}

; Writes a new JPEG without the top strip; re-encoding also drops EXIF metadata.
; Returns true only after the written file was reopened and has the expected size.
USB_CropTop(src, dst, topPct, ByRef outW, ByRef outH) {
    maxEdge := 2000     ; readable on-screen text, below the 3000 px many-image API limit
    if (!USB_LoadBitmap(src, bitmap, w, h))
        return false
    top := Ceil(h * topPct / 100)
    keep := h - top
    if (w < 1 || keep < 1) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap)
        return false
    }
    scale := USB_Max(w, keep) > maxEdge ? maxEdge / USB_Max(w, keep) : 1
    outW := USB_Max(1, Round(w * scale)), outH := USB_Max(1, Round(keep * scale))
    canvas := 0, g := 0, saved := -1
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", outW, "Int", outH, "Int", 0, "Int", 0x21808, "Ptr", 0, "Ptr*", canvas) = 0
        && DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", canvas, "Ptr*", g) = 0) {
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", 0xFFFFFFFF)
        if (scale != 1)
            DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", g, "Int", 7)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", g, "Int", 2)
        if (DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", g, "Ptr", bitmap, "Int", 0, "Int", 0, "Int", outW, "Int", outH
            , "Int", 0, "Int", top, "Int", w, "Int", keep, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0) = 0)
            saved := USB_SaveJpeg(canvas, dst, 92)
    }
    if (g)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    if (canvas)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", canvas)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap)
    if (saved != 0 || !USB_LoadBitmap(dst, check, checkW, checkH))
        return false
    DllCall("gdiplus\GdipDisposeImage", "Ptr", check)
    return checkW = outW && checkH = outH
}

USB_GdipStart() {
    DllCall("LoadLibrary", "Str", "gdiplus.dll", "Ptr")
    VarSetCapacity(input, 8 + 2 * A_PtrSize, 0)
    NumPut(1, input, 0, "UInt")
    token := 0
    return DllCall("gdiplus\GdiplusStartup", "Ptr*", token, "Ptr", &input, "Ptr", 0) = 0 ? token : 0
}

USB_LoadBitmap(path, ByRef bitmap, ByRef w, ByRef h) {
    bitmap := 0, w := 0, h := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", path, "Ptr*", bitmap) != 0 || !bitmap)
        return false
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", bitmap, "UInt*", w)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", bitmap, "UInt*", h)
    return true
}

USB_SaveJpeg(bitmap, path, quality) {
    VarSetCapacity(clsid, 16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF401-1A04-11D3-9A73-0000F81EF32E}", "Ptr", &clsid)
    ; EncoderParameters { UINT Count; EncoderParameter { GUID; ULONG Number; ULONG Type; void* Value } }
    VarSetCapacity(params, 24 + 2 * A_PtrSize, 0)
    NumPut(1, params, 0, "UInt")
    DllCall("ole32\CLSIDFromString", "WStr", "{1D5BE4B5-FA4A-452D-9CDD-5DB35105E7EB}", "Ptr", &params + A_PtrSize)
    NumPut(1, params, A_PtrSize + 16, "UInt")
    NumPut(4, params, A_PtrSize + 20, "UInt")
    VarSetCapacity(value, 4, 0)
    NumPut(quality, value, 0, "UInt")
    NumPut(&value, params, A_PtrSize + 24, "Ptr")
    return DllCall("gdiplus\GdipSaveImageToFile", "Ptr", bitmap, "WStr", path, "Ptr", &clsid, "Ptr", &params)
}

USB_ShowImage(index) {
    global USB_State
    imgCount := USB_State.files.Length()
    if (!imgCount)
        return
    index := index < 1 ? imgCount : (index > imgCount ? 1 : index)
    USB_State.index := index
    f := USB_State.files[index]
    ; Picture sizes set by GuiControl are raw pixels, unlike the DPI-scaled Gui, Add sizes.
    scale := USB_Min(480 / f.w, 380 / f.h) * A_ScreenDPI / 96
    w := Round(f.w * scale), h := Round(f.h * scale)
    GuiControl, USB:, USB_Pic, % "*w" . w . " *h" . h . " " . f.path
    GuiControl, USB:, USB_PicInfo, % index . " / " . imgCount . "　" . f.source
}

; Max()/Min() are missing in the AutoHotkey 1.1.26 used here.
USB_Max(a, b) {
    return a > b ? a : b
}

USB_Min(a, b) {
    return a < b ? a : b
}

USB_TotalBytes(files) {
    n := 0
    for _, f in files
        n += f.bytes
    return n
}

USB_SizeText() {
    global USB_State
    tokens := 0
    for _, f in USB_State.files
        tokens += Ceil(f.w / 28) * Ceil(f.h / 28)
    return USB_State.files.Length() . " 張，" . Round(USB_TotalBytes(USB_State.files) / 1048576, 1) . " MB，影像約 " . Round(tokens / 1000) . "k tokens（概估）"
}

; ---- Prompts ----
USB_PromptDir() {
    SplitPath, A_LineFile,, dir
    return dir . "\usai-prompts\batch"
}

; Every .md in the folder is one choice; names starting with "_" are shared text.
USB_FillPromptList() {
    list := ""
    Loop, Files, % USB_PromptDir() . "\*.md", F
    {
        if (SubStr(A_LoopFileName, 1, 1) != "_")
            list .= "|" . SubStr(A_LoopFileName, 1, -3)
    }
    if (list = "") {
        USB_SetStatus("錯誤：找不到 prompt 檔，請確認 " . USB_PromptDir())
        return
    }
    GuiControl, USB:, USB_Prompt, %list%
    GuiControl, USB:Choose, USB_Prompt, 1
    GuiControl, USB:ChooseString, USB_Prompt, 腹部超音波     ; no effect if that file is gone
    Gosub, USB_LoadPromptText
}

USB_ReadPrompt(name, ByRef error) {
    error := "", prompt := ""
    if (name = "")
        return ""
    for _, file in ["_common.md", name . ".md"] {
        path := USB_PromptDir() . "\" . file
        FileRead, text, *P65001 %path%
        text := Trim(StrReplace(text, "`r"), " `t`n" . Chr(0xFEFF))
        if (text = "") {
            error := "無法讀取 prompt：" . path
            return ""
        }
        prompt .= (prompt = "" ? "" : "`n`n") . text
    }
    return prompt
}

; ---- Request ----
USB_JsonString(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, """", "\""")
    s := StrReplace(s, "`r`n", "\n")
    s := StrReplace(s, "`n", "\n")
    s := StrReplace(s, "`r", "\n")
    s := StrReplace(s, "`t", "\t")
    return """" . RegExReplace(s, "[\x00-\x1F]", " ") . """"
}

; Returns the UTF-8 request body as a byte array. Built in a COM stream so that no image
; data is written to disk and no single AHK string has to hold all images.
USB_BuildBody(model, prompt, files) {
    claude := USB_IsClaude(model)
    s := ComObjCreate("ADODB.Stream")
    s.Type := 2, s.Charset := "utf-8"
    s.Open()
    if (claude)
        s.WriteText("{""model"":" . USB_JsonString(model) . ",""max_tokens"":16000,""output_config"":{""effort"":""medium""},""messages"":[{""role"":""user"",""content"":[")
    else
        s.WriteText("{""model"":" . USB_JsonString(model) . ",""max_output_tokens"":16000,""reasoning"":{""effort"":""medium""},""store"":false,""input"":[{""role"":""user"",""content"":[")
    textType := claude ? "text" : "input_text"
    for i, f in files {
        data := B64EncodeFile(f.path)
        if (data = "") {
            s.Close()
            return ""
        }
        s.WriteText("{""type"":""" . textType . """,""text"":""Image " . i . ":""},")
        if (claude)
            s.WriteText("{""type"":""image"",""source"":{""type"":""base64"",""media_type"":""image/jpeg"",""data"":""")
        else
            s.WriteText("{""type"":""input_image"",""detail"":""high"",""image_url"":""data:image/jpeg;base64,")
        s.WriteText(data)
        s.WriteText(claude ? """}}," : """},")
    }
    s.WriteText("{""type"":""" . textType . """,""text"":" . USB_JsonString(prompt) . "}]}]}")
    s.Position := 0
    s.Type := 1
    s.Position := 3     ; skip the UTF-8 BOM
    body := s.Read()
    s.Close()
    return body
}

USB_Endpoint(model) {
    return USB_IsClaude(model) ? "https://api.anthropic.com/v1/messages" : "https://api.openai.com/v1/responses"
}

USB_StartRequest(job, model, prompt, apiKey) {
    if (USB_TotalBytes(job.files) * 4 / 3 > 100 * 1048576)
        return "影像總量超過 100 MB，請分批"
    try {
        body := USB_BuildBody(model, prompt, job.files)
        if (!IsObject(body))
            return "無法讀取裁切圖"
        whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(30000, 60000, 300000, 300000)
        whr.Open("POST", USB_Endpoint(model), true)
        whr.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        if (USB_IsClaude(model)) {
            whr.SetRequestHeader("x-api-key", apiKey)
            whr.SetRequestHeader("anthropic-version", "2026-10-21")
        } else {
            whr.SetRequestHeader("Authorization", "Bearer " . apiKey)
        }
        Critical        ; no click may come between this check and the job owning the request
        if (USB_Stopped(job)) {
            Critical, Off
            return "已取消"
        }
        whr.Send(body)
        job.whr := whr
        job.model := model
        job.start := A_TickCount
        Critical, Off
    } catch e {
        Critical, Off
        return "無法送出：" . SubStr(e.Message, 1, 160)
    }
    return ""
}

USB_StopRequest() {
    global USB_State
    SetTimer, USB_Poll, Off
    if (IsObject(USB_State.whr)) {
        try
            USB_State.whr.Abort()
        USB_State.whr := ""
    }
    USB_UpdateSendButton()
}

USB_ReadResponse(whr, model, ByRef error) {
    error := ""
    try {
        status := whr.Status
        ; Decode as UTF-8 explicitly: ResponseText guesses when no charset is given.
        s := ComObjCreate("ADODB.Stream")
        s.Type := 1
        s.Open()
        s.Write(whr.ResponseBody)
        s.Position := 0
        s.Type := 2
        s.Charset := "utf-8"
        resp := s.ReadText()
        s.Close()
    } catch e {
        error := "讀取回應失敗：" . SubStr(e.Message, 1, 160)
        return ""
    }
    if (status != 200) {
        detail := USB_JsonValues(resp, "message")
        error := "HTTP " . status . "：" . SubStr(detail != "" ? detail : resp, 1, 200)
        return ""
    }
    text := USB_JsonValues(resp, "text")
    if (RegExMatch(resp, """stop_reason""\s*:\s*""refusal""") || RegExMatch(resp, """type""\s*:\s*""refusal"""))
        error := "模型拒絕回答"
    else if (RegExMatch(resp, """stop_reason""\s*:\s*""max_tokens""") || RegExMatch(resp, """status""\s*:\s*""incomplete"""))
        error := "回答被截斷，內容不完整，請勿直接使用"
    else if (text = "")
        error := "模型沒有回傳文字"
    else if (!USB_IsComplete(resp, model))
        error := "回答沒有正常結束，內容可能不完整，請勿直接使用"
    return text
}

; Only a normal end counts as complete, so stop reasons added later are not taken for success.
USB_IsComplete(resp, model) {
    if (USB_IsClaude(model))
        return RegExMatch(resp, """stop_reason""\s*:\s*""end_turn""") > 0
    return RegExMatch(resp, """status""\s*:\s*""completed""") && !RegExMatch(resp, """status""\s*:\s*""(?!completed"")")
}

; Joins every "key":"string" value. Possessive groups keep PCRE from overflowing on long text.
USB_JsonValues(json, key) {
    out := "", pos := 1
    while (pos := RegExMatch(json, """" . key . """\s*:\s*""((?:[^""\\]++|\\.)*+)""", m, pos)) {
        out .= (out = "" ? "" : "`n") . USB_JsonDecode(m1)
        pos += StrLen(m)
    }
    return out
}

; The part above the =====CHECK===== line; the checklist below it is never put in a report.
; Tabs become spaces because a typed Tab would move the focus to another field.
USB_ReportPart(text) {
    return Trim(RegExReplace(StrReplace(text, "`t", " "), "s)\R?=+[ \t]*CHECK[ \t]*=+.*$"), " `t`r`n")
}

USB_JsonDecode(s) {
    s := StrReplace(s, "\\", Chr(1))
    s := StrReplace(s, "\""", """")
    s := StrReplace(s, "\/", "/")
    s := StrReplace(s, "\n", "`n")
    s := StrReplace(s, "\r")
    s := StrReplace(s, "\t", "`t")
    while (RegExMatch(s, "\\u([0-9A-Fa-f]{4})", m))
        s := StrReplace(s, m, Chr("0x" . m1))
    return StrReplace(s, Chr(1), "\")
}
