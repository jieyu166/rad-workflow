#include d8888basic.ahk
; BMD相關全局變數
global useChinese := 0
global BMDStyle:=1
global StoredText

; BMD比較資料全局變數（自動從DICOM ResultsTable2擷取）
global CompHip_Total_Change := ""
global CompHip_Neck_Change := ""
global CompHip_PrevDate := ""
global CompSpine_Change := ""
global CompSpine_PrevDate := ""
global HasComparison := 0

;============================================================================================
; Mammo
;============================================================================================

:*:bd::
Input, key, L1 T2
if (key == "a")
    SendInput, BIRADS density A - The breasts are almost entirely fatty.
else if (key == "b" )
    SendInput, BIRADS density B - There are scattered areas of fibroglandular density.
else if (key == "c")
    SendInput, BIRADS density C - heterogeneously dense breasts, which may obscure small masses.
else if (key == "d" )
    SendInput, BIRADS density D - The breasts are extremely dense, which lowers the sensitivity of mammography.
else
    SendInput, %key%
return


:O:mca;::
HotstringMenuV("A","MenuShortcut"
    ,"Benign calcification of _ breast_s."
    ,"Round calcifications with lucent center of _ breast_s, typically mammographic benign due to fat necrosis."
    ,"Scattered microcalcifications of bilateral breasts, relatively monomorphic pattern, concluded as benign finding.`r_Benign scattered microcalcifications of bilateral breasts."
    ,"BRK"
    ,"Benign vascular calcifications of _ breast_s."
    ,"_ vascular calcifications, concluded as benign."
    ,"Benign coarse calcifications of _ breast_s, concluded as benign fat necrosis calcifications."
    ,"_ benign skin calcifications."
    ,"BRK"
    ,"Grouped amorphous microcalcifications in _ breast, concluded as suspicious microcalcifications."
    ,"Coarse heterogenous microcalcifications in _ breast, concluded as suspicious microcalcifications.")
return


:O:mno;::
HotstringMenuV("A","MenuShortcut"
    ,"Multiple equal density circumscribed masses of both breasts, typical mammographic appearance of cysts, fibroadenomas, asymmetric glands, concluded as benign."
    ,"_However, some lesion may have normal mammographic appearance, regular follow up is still suggested.")
return

:O:madds;::
HotstringMenuMulti("A","MenuShortcut"
    ,"Stable focal asymmetry in _ breast, concluded as benign."
    ,"Stable focal asymmetry in _UOQ _medial _outer breast, concluded as benign."
    ,"Global asymmetry in _ breast, favor asymmetric gland, concluded as benign."
    ,"Stable global asymmetry of both breasts, concluded as asymmetric glands, concluded as benign."
    ,"BRK"
    ,"Benign scattered microcalcifications of bilateral breasts."
    ,"Benign scattered microcalcifications of _ breast."
    ,"Round calcifications with lucent center of _ breast, typically mammographic benign due to fat necrosis."
    ,"Coarse calcifications of both breasts, concluded as benign fat necrosis calcifications."
    ,"BRK"
    ,"Stable multiple equal density circumscribed masses of both breasts, typical mammographic appearance of cysts, fibroadenomas, asymmetric glands, concluded as benign."
    ,"Multiple equal density circumscribed masses of _ breast, typical mammographic appearance of cysts, fibroadenomas, asymmetric glands, concluded as benign."
    ,"BRK"
    ,"New grouped amorphous microcalcifications in _ breast, concluded as suspicious microcalcifications."
    ,"New segmental coarse heterogeneous and linear branching microcalcifications in _ breast, concluded as suspicious microcalcifications."
    ,"Interval increased amount regional amorphous microcalcifications in _ breast, nature to be determined."
    ,"BRK"
    ,"However, some lesion may have normal mammographic appearance, regular follow up is still suggested."
    ,"No corresponding lesion found at breast US.")
return

:O:mic::microcalcification
:O:fcc;::fibrocystic changes.

;=====================================================================
; 日期格式轉換功能
; 將選取的 2021-9-2 轉換為 2021.9.2.
;=====================================================================
^!d::  ; 熱鍵: Ctrl + Alt + D
    ; 1. 備份目前的剪貼簿內容，以免覆蓋掉原本複製的東西
    ClipboardBackup := ClipboardAll
    Clipboard := "" ; 清空剪貼簿以進行檢測

    ; 2. 送出複製指令 (Ctrl+C)
    Send, ^c
    ClipWait, 5 ; 等待複製完成，最多等 5 秒
    if ErrorLevel ; 如果複製失敗(沒選到字)，就結束
    {
        Clipboard := ClipboardBackup
        return
    }

    ; 3. 取得文字並進行處理
    CurrentText := Clipboard
    
    ; --- 正規表示式說明 ---
    ; (\d{4})   : 抓取 4 個數字 (年份)，存為變數 $1
    ; -         : 抓取連字號
    ; (\d{1,2}) : 抓取 1 到 2 個數字 (月份)，存為變數 $2
    ; -         : 抓取連字號
    ; (\d{1,2}) : 抓取 1 到 2 個數字 (日期)，存為變數 $3
    ; 替換成    : $1.$2.$3. (注意最後面有點)
    
    NewText := RegExReplace(CurrentText, "(\d{4})-(\d{1,2})-(\d{1,2})", "$1.$2.$3.")

    ; 4. 將處理好的文字放入剪貼簿並貼上
    Clipboard := NewText
    Send, ^v
    
    ; 等待一下確保貼上完成，再還原剪貼簿
    Sleep, 200
    Clipboard := ClipboardBackup
return


:O:mammo;::
WinGet, ActiveId, ID, A ;紀錄目前視窗
Gui Font, s12
Gui Add, GroupBox, x20 y15 w150 h100, Title

Gui Add, Radio, xp+15 yp+20 w130 h23 vmammoT1 checked1, Screening(&S)
Gui Add, Radio, xp yp+25 w130 h23 vmammoT2, Diagnostic(&X)
Gui Add, Radio, xp yp+25 w130 h23 vmammoT3, S+D

Gui Add, GroupBox, x20 y120 w150 h100, 舊片
Gui Add, Radio, xp+15 yp+20 w130 h23 vmammoO1, Not(&First)
Gui Add, Radio, xp yp+25 w130 h23 vmammoO2, Not(&Other)
Gui Add, Radio, xp yp+25 w130 h23 vmammoO3 checked1, 有舊片(&Z)

Gui Add, GroupBox, x180 y15 w170 h108, Density

Gui Add, Radio, xp+15 yp+20 w150 h23 vmammoD1, Density &A
Gui Add, Radio, xp yp+20 w150 h23 vmammoD2, Density &B
Gui Add, Radio, xp yp+20 w150 h23 vmammoD3 checked1, Density &C
Gui Add, Radio, xp yp+20 w150 h23 vmammoD4, Density &D


Gui Add, GroupBox, x180 y125 w170 h180, BI-RADS
Gui Add, Radio, xp+15 yp+20 w150 h23 vmammoB0, BI-RADS &0
Gui Add, Radio, xp yp+20 w150 h23 vmammoB1 checked1, BI-RADS &1
Gui Add, Radio, xp yp+20 w150 h23 vmammoB2, BI-RADS &2
Gui Add, Radio, xp yp+20 w150 h23 vmammoB3, BI-RADS &3
Gui Add, Radio, xp yp+20 w150 h23 vmammoB4, BI-RADS &4_
Gui Add, Radio, xp yp+20 w150 h23 vmammoB5, BI-RADS &5
Gui Add, Radio, xp yp+20 w150 h23 vmammoB6, BI-RADS &6


Gui Add, Button, x25 y230 w140 h60 gMammo Default, 輸出(&`)
Gui Add, Button, x25 y310 w140 h38 gMammoSilicone, 小針美容
Gui Add, Button, x25 y355 w140 h38 gMammoSuspiciousForm, 疑陽表單

Gui Show, w380 h400, Mammo

SetTimer, WriteStudyID, 1000

return


MammoSilicone:
; 套用固定的 D / 2；檢查類型、舊片與 addendum 沿用原組套。
Loop, 4 {
    GuiControl,, mammoD%A_Index%, % A_Index = 4
}
Loop, 7 {
    mammoCategory := A_Index - 1
    GuiControl,, mammoB%mammoCategory%, % mammoCategory = 2
}
mammoSiliconePreset := true
Gosub, MammoBuildReport
return

Mammo:
mammoSiliconePreset := false
MammoBuildReport:
Gui, Submit, NoHide
desc := ""

If (mammoT1){
	desc .= "Screening mammography of bilateral breast with CC and MLO views:"
}else if (mammoT2){
	desc .= "Diagnostic mammography of _ breast with spot magnification ML, CC views:"
}else if (mammoT3){
	desc .= "Screening with subsequently immediate diagnostic mammography of bilateral breasts with CC, MLO, spot magnification views:"
}else{
	desc .= "Special screening mammography of _bilateral breast with CC and MLO views:`rScreening 3D mammography (DBT) of bilateral breasts with CC and MLO views:\nBoth 2D (synthesized) images and 3D thin slices are reviewed."
}
desc .= "`r`rComparison of previous mammography(date): "
If (mammoO1){
	desc .= "not available(first mammogram)."
}else if (mammoO2){
	desc .= "not available(other hospital)."
}else{
	desc .= "__"
}
desc .= "`r`rBreast composition: "
If (mammoD1){
	desc .= "BIRADS density A - The breasts are almost entirely fatty."
}else if (mammoD2){
	desc .= "BIRADS density B - There are scattered areas of fibroglandular density."
}else if (mammoD3){
	desc .= "BIRADS density C - heterogeneously dense breasts, which may obscure small masses."
}else{
	desc .= "BIRADS density D - The breasts are extremely dense, which lowers the sensitivity of mammography."
}
desc .= "`r`rFindings:`r"

If (mammoSiliconePreset){
    desc .= "s/p bilateral multifocal liquid silicone injection throughout both breasts with`r"
    desc .= "the presence of multiple silicone cysts of various sizes.`r"
    desc .= "The normal fibroglandular tissue is obscured and cannot be well evaluated.`r"
    desc .= "Fibrotic changes are also noted in the breast parenchyma. No visible mass lesions`r"
    desc .= "could be identified.`r`r"
    desc .= "BI-RADS assessment:`r(BI-RADS category 2, benign)`r`r"
    desc .= "Recommendation: Annual screening mammography`r`r"
    desc .= "IMP: Bilateral silicone injection mammoplasty with poor visualization of the`r"
    desc .= "     breast parenchyma and architectural structures.`r`r"
}else If (mammoB1){
	If (mammoT2){ 
		desc .= "There is no visible lesion corresponding to the clinically mentioned location at __.`r"
		desc .= "The study is thus concluded as normal, there is no clustered microcalcification, nor architectural distortion noted by this study.`r`r"
	}else{
		desc .= "The screen is normal, there is no clustered microcalcification, nor `rarchitectural distortion noted by this study.`r`r"
	}
	desc .= "BI-RADS assessment:`rCategory 1, negative`r`r"
	desc .= "Recommendation: Annual screening mammography`r`rIMP: No mammographic evidence of malignancy`r`r"
}else if(mammoB2){
	desc .= "___`rThere is no clustered microcalcification, nor architectural distortion `rbilaterally.`r`r"
	desc .= "BI-RADS assessment:`r(BI-RADS category 2, benign)`r`rRecommendation: Annual screening mammography`r`rIMP: __`r`r"
}else if(mammoB3){
	If (mammoT1){ 
		desc .= "Screening mammo is not suitable for BI-RADS3."
	}else{
		desc .= "___`r`rBI-RADS assessment:`r(BI-RADS category 3, probably benign, suggest 6 months follow up)`r`r"
		desc .= "Recommendation: 6-months follow up with mammography.`r`r"
		desc .= "IMP: Probably benign lesion of __ breast, suggest short-interval follow `r     up with mammogram (6 months).`r`r"
	}
}else if(mammoB4){
	If (mammoT1){ 
		desc .= "Screening mammo is not suitable for BI-RADS4."
	}else{
		desc .= "___`r`rBI-RADS assessment:`r__`r`r"
		desc .= "Recommendation: tissue proof by __`r`r"
		desc .= "IMP: Lesion of __ breast, the possibility of malignancy is suspected, `r     suggest tissue proof.`r`r"
	}
}else if(mammoB5){
	If (mammoT1){ 
		desc .= "Screening mammo is not suitable for BI-RADS5."
	}else{
		desc .= "___`r`rBI-RADS assessment:`r(BI-RADS category 5, highly suggestive of malignancy, recommend tissue proof)`r`r"
		desc .= "Recommendation: tissue proof by __`r`r"
		desc .= "IMP: Lesion of __ breast, highly suspected as malignancy, suggest tissue proof.`r`r"
	}
}else if(mammoB6){
	If (mammoT1 OR mammoT3){ 
		desc .= "Screening mammo is not suitable for BI-RADS6."
	}else{
		desc .= "___, compatible with ___ by previous core biopsy.`r___`r`rBI-RADS assessment:`r(BI-RADS category 6, known biopsy proven cancer)`r`r"
		desc .= "Recommendation: appropriate treatment should be taken`r`r"
		desc .= "IMP: __ `r`r"
	}
}else if(mammoB0){
	If (mammoT1){
		desc .= "The screen is not normal, and I strongly suggest further diagnostic `rexamination. Additional recommended imaging studies are listed below.`rAbnormalities:`r__`r`r"
		desc .= "Recommended additional studies: __`r`r"
		desc .= "BI-RADS assessment:`r(BI-RADS category 0, need additional imaging evaluation)`r`r"
		desc .= "IMP: Abnormal screening mammography on __ breast, suggest __."
	}else{
		desc .= "Diagnostic mammo is not suitable for BI-RADS0."
	}
}

If (mammoB1 OR mammoB2 OR mammoB3){
	desc .= "Addendum: Although this report follows the standard lexicon of ACR BI-RADS, `r          small cancers maybe invisible within dense fibroglandular tissue, `r          Adjunct ultrasound screening is always recommended for dense breast."
}

CopyCXRtoHISWithParam(2)
return

; "疑陽表單" button. The capture code lives at the end of this file; it is called
; dynamically so this GUI block has no load-time references outside the mammo; section.
MammoSuspiciousForm:
mammoFormFn := Func("MammoFormCapture")
if (mammoFormFn)
    mammoFormFn.Call()
else
    MsgBox, 16, 疑陽表單, 找不到 MammoFormCapture，請確認 Mammo.ahk 完整載入。
return


;============================================================================================
; BMD
;============================================================================================


:O:tba;::
WinGet, ActiveId, ID, A ;紀錄目前視窗
Gui Font, s16
Gui Add, Radio, x20 y25 w80 h23 vS1, 男性(&M)
Gui Add, Radio, xp yp+30 w80 h23 vS2, 女性(&F)
Gui Add, Text, x120 y25 w180 h30 +0x200, Total body fat (`%)
Gui Add, Text, xp yp+40 w180 h30 +0x200, Est. VAT area (cm2)
Gui Add, Text, xp yp+40 w180 h30 +0x200, Appen. Lean/Height
Gui Add, Edit, x310 y25 w80 h30 vtbaf
Gui Add, Edit, xp yp+40 w80 h30 vtbavat
Gui Add, Edit, xp yp+40 w80 h30 vtbaa

Gui Add, Button, xp-60 yp+50 w140 h60 gTBA Default, 身體組成分析
Gui Show, w410 h235, Body Composition Assessment
return

TBA:
Gui, Submit, NoHide
tba_m_ob := 35 ;mcufob
tba_m_ow := 23
tba_f_ob := tba_m_ob+3 ;Female: Normal:<25%; Overweight: 25%-38%; Obesity: >38%
tba_f_ow := tba_m_ow+2
tba_m_lean := 7.0
tba_f_lean := 5.4

desc := ""
desc .= "Body Composition Assessment:`r"
if(S1){ ;男性 Male: Normal:<23%; Overweight: 23%-35%; Obesity: >35%
	if(tbaf>tba_m_ob){
		desc .= ". Obesity `r"
	}else if(tbaf>tba_m_ow or tbaf = tba_m_ow){
		desc .= ". Overweight (according to body fat percentage)`r"
	}else{
		desc .= ". Normal body fat percentage`r"
	}
}
else{ ;女性
	if(tbaf>tba_f_ob){
		desc .= ". Obesity `r"
	}else if(tbaf>tba_f_ow or tbaf = tba_f_ow){
		desc .= ". Overweight (according to body fat percentage)`r"
	}else{
		desc .= ". Normal body fat percentage`r"
	}
}
desc .= "     # According to 2018成人肥胖防治實證指引(台灣衛福部): `r"
desc .= "       Male: Normal:<23%; Overweight: 23%-35%; Obesity: >35%`r"
desc .= "       Female: Normal:<25%; Overweight: 25%-38%; Obesity: >38%`r`r"


if(S1){
	if(tbaa<tba_m_lean){
		desc .= ". Low Lean Mass`r"
	}else{
		desc .= ". Normal Lean Mass`r"
	}
}else{
	if(tbaa<tba_f_lean){
		desc .= ". Low Lean Mass`r"
	}else{
		desc .= ". Normal Lean Mass`r"
	}
}
desc .= "      # According to 2019 Asia Sarcopenia Guideline:`r"
desc .= "        Male: 7.0kg/m2`r"
desc .= "        Female: 5.4 kg/m2`r`r"
desc .= "------------------------------------------------------------------------------`r"
desc .= "Body Composition Assessment:`r`r"
desc .= "TECHNIQUE:`r  The examination was performed of the total body composition using the dual x-ray technique (HOLOGIC, Horizon W).`r`r"
desc .= "COMPARISON:`r  None.`r`r"
desc .= "Body Composition Results:`r"
desc .= "  Total body fat percentage: "
desc .= tbaf
desc .= " %`r  Estimated visceral adipose tissue: "
desc .= tbavat
desc .= " cm2`r  Appendicular muscle mass index: "
desc .= tbaa
desc .= " kg/m2`r"

CopyCXRtoHISWithParam(2)
return


:O:bmd;::
WinGet, ActiveId, ID, A ;紀錄目前視窗
Gui Font, s12
Gui Add, GroupBox, x20 y15 w340 h100, T-score

Gui Add, Radio, xp+15 yp+20 w300 h23 vbmdT1, Normal bone density(&1)
Gui Add, Radio, xp yp+25 w300 h23 vbmdT2, Low bone density (osteopenia)(&2)
Gui Add, Radio, xp yp+25 w300 h23 vbmdT3, Osteoporosis(&3)

Gui Add, Radio, xp yp+55 w300 h23 vbmdZ1, Within the expected range for age(&4)
Gui Add, Radio, xp yp+25 w300 h23 vbmdZ2, Below the expected range for age(&5)

Gui Add, GroupBox, x20 y120 w340 h80, Z-score

Gui Add, GroupBox, x20 y205 w340 h80, 性別
Gui Add, Radio, xp+15 yp+20 w300 h23 vS1 checked1, 男性(&M)
Gui Add, Radio, xp yp+25 w300 h23 vS2, 女性(&F)

Gui Add, CheckBox, xp yp+40 w100 h23 vbmdold, 比較舊片(&C)
Gui Add, CheckBox, xp yp+25 w150 h23 vbmdex, Spine有排除(&S)
Gui Add, CheckBox, xp yp+25 w100 h23 vbmdf, Forearm

Gui Add, Button, xp+180 yp-20 w140 h60 gBMD Default, 輸出範本(&G)

Gui Show, w380 h400, BMD
return

BMD:
Gui, Submit, NoHide
desc := ""

If (bmdold){
		desc .= "Serial Densitometric assessment:`r"
}else{
		desc .= "Baseline Densitometric assessment:`r"
}

desc .= "Based on the WHO densitometric classification, the BMD is "

	IF(bmdT1){
		desc .= """Normal bone density"""
	} else if (bmdT2) {
		desc .= """Low bone density (osteopenia)"""
	} else if (bmdT3) {
		desc .= """Osteoporosis"""
	} else if (bmdZ1) {
		desc .= """Within the expected range for age"""
	} else if (bmdZ2) {
		desc .= """Below the expected range for age"""
	}

If (bmdold){
	desc .= ".`rThe interval change of BMD is statistically stationary.`rThe interval change of BMD is statistically significantly increased at __.`rThe interval change of BMD is statistically significantly decreased at __"
}

	desc .=  ".`r`r"
	desc .= "# According to 2019 ISCD Official Position`r==============================================================================`rINDICATION and HISTORY: `rThe patient is a _ year old asian "

If(S1){
	IF(bmdT1 OR bmdT2 OR bmdT3){
		desc .= "male with risk factors for low bone mineral density.`r"
	} else if (bmdZ1 OR bmdZ2) {
		desc .= "male.`r"
	}
} else {
	IF(bmdT1 OR bmdT2 OR bmdT3){
		desc .= "female with risk factors for low bone mineral density including post-menopausal status.`r"
	} else if (bmdZ1 OR bmdZ2) {
		desc .= "female before menopause.`r"
	}
}
	desc .= "`rTECHNIQUE:`rThe examination was performed of the lumbar spine (L1-4) and left proximal femur " 
	if (bmdf){
		desc .= "and _ forearm "
	}
	desc .= "using the dual x-ray technique (Hologic, Horizon W). `r`rCOMPARISON:`r"
if(bmdold){
	desc .= "Previous BMD: 20__/__/__.`r"
}else{
	desc .= "None.`r"
}
	desc .= "`rBMD results:`r"
if (bmdex){
	desc .= "Spine: `r- The mean BMD measurement in the lumbar spine, L_, is _ g/cm2.`r"
	desc .= "* L_ is excluded because T-score >1SD different from adjacent vertebra.`r* L_ is excluded because severe osteophyte.`r* L_ is excluded because compression fracture.`r"
}else{
	desc .= "Spine: `r- The mean BMD measurement in the lumbar spine, L1-L4, is _ g/cm2.`r"
}
	desc .= "Hip: `r- The BMD measurement in the femoral neck is _ g/cm2.`r- The BMD measurement in the total proximal femur is _ g/cm2.`r"
if (bmdf){
	desc .= "Forearm: `r- The BMD measurement in the distal 33% radius is _ g/cm2.`r"
}
	
	IF(bmdT1 OR bmdT2 OR bmdT3){
		desc .= "`rThe lowest T-score: _`r- compared to the expected BMD for young adult (BMDCS/NHANES White Female).`r"
	} else if (bmdZ1 OR bmdZ2) {
		desc .= "`rThe lowest Z-score: _`r- compared to the expected BMD for age and gender matched asian adult.`r"
	}

CopyCXRtoHISWithParam(2)
return




; ============================================================================================
; BMD 整合部分 - 從 autobmdv2.ahk
; ============================================================================================

factor()
{
	global useChinese
	if(useChinese=0)
	{
		return 1
	}else
	{
		return 2
	}
}

Translate(english)
{
	global useChinese
	
	if(useChinese=0)
	{
		if(english="lspine")
		{		   
			return "Lumbar spine"
		}
		if(english="fneck")
		{
			return "Femoral neck"
		}
		if(english="thip")
		{
			return "Total hip"
		}
		if(english="bmdlh")
		{
			return "Bone Mineral Density (BMD) of lumbar spine and hip was performed by Dual-energy`nX-ray Absorptiometry (DXA)"
		}
		if(english="bmdl")
		{
			return "Bone Mineral Density (BMD) of lumbar spine was performed by Dual-energy`nX-ray Absorptiometry (DXA)"
		}
		if(english="bmdh")
		{
			return "Bone Mineral Density (BMD) of hip was performed by Dual-energy`nX-ray Absorptiometry (DXA)"
		}
		if(english="t0m")
		{
			return "Assessment: Based on ISCD criteria, the BMD of the patient is normal (T >= -1)"
		}
		if(english="t1m")
		{
			return "Assessment: Based on ISCD criteria, the patient has low bone mass (osteopenia) (-2.5<T<-1)"
		}
		if(english="t2m")
		{
			return "Assessment: Based on ISCD criteria, the patient has osteoporosis (T <= -2.5)."
		}
		
		if(english="t0f")
		{
			return "Assessment: Based on WHO criteria, the BMD of the patient is normal (T >= -1)."
		}
		if(english="t1f")
		{
			return "Assessment: Based on WHO criteria, the patient has low bone mass (osteopenia) (-2.5<T<-1)."
		}
		if(english="t2f")
		{
			return "Assessment: Based on WHO criteria, the patient has osteoporosis (T <= -2.5)."
		}
		if(english="z0")
		{
			return "Assessment: Based on ISCD criteria, the BMD is within the expected range of age (Z >-2)."
		}
		if(english="z1")
		{
			return "Assessment: Based on ISCD criteria, the BMD is below the expected range of age (Z <= -2)."
		}
		
		if(english="tfx")
		{
			return "Note: Although the T score is not within range of 'osteoporosis', however osteoporosis is still favored due to presence of compression fracture."
		}
		if(english="zfx")
		{
			return "Note: Although the Z score is not within range of 'osteoporosis', however BMD below normal range is still favored due to presence of compression fracture."
		}
		
		
		if(english="thead")
		{
			return "                   BMD(g/cm2)      T-score"
		}
		if(english="zhead")
		{
			return "                   BMD(g/cm2)      Z-score"
		}
		if(english="finding")
		{
			return "Findings:"
		}
	}else
	{
		if(english="lspine")
		{		   
			return "腰椎"
		}
		if(english="fneck")
		{
			return "股骨頸"
		}
		if(english="thip")
		{
			return "髖部"
		}
		if(english="bmdlh")
		{
			return "雙能量 X 光吸收儀腰椎及髖部骨質密度檢查"
		}
		if(english="bmdl")
		{
			return "雙能量 X 光吸收儀腰椎骨質密度檢查"
		}
		if(english="bmdh")
		{
			return "雙能量 X 光吸收儀髖部骨質密度檢查"
		}
		if(english="t0m")
		{
			return "評估結果：根據國際臨床骨密度學會（ISCD）診斷標準：此骨質與一般人無異 (T 值 >= -1)"
		}
		if(english="t1m")
		{
			return "評估結果：根據國際臨床骨密度學會（ISCD）診斷標準：骨質缺乏症 (-2.5<T 值<-1)"
		}
		if(english="t2m")
		{
			return "評估結果：根據國際臨床骨密度學會（ISCD）診斷標準：骨質疏鬆症 (T 值 <= -2.5)"
		}
		
		if(english="t0f")
		{
			return "評估結果：根據世界衛生組織（WHO）診斷標準：此骨質與一般人無異 (T 值 >= -1)"
		}
		if(english="t1f")
		{
			return "評估結果：根據世界衛生組織（WHO）診斷標準：骨質缺乏症 (-2.5<T 值<-1)"
		}
		if(english="t2f")
		{
			return "評估結果：根據世界衛生組織（WHO）診斷標準：骨質疏鬆症 (T 值 <= -2.5)"
		}
		if(english="z0")
		{
			return "評估結果：根據國際臨床骨密度學會（ISCD）診斷標準：此骨質與同年齡一般人無異 (Z 值>-2)"
		}
		if(english="z1")
		{
			return "評估結果：根據國際臨床骨密度學會（ISCD）診斷標準：此骨質低於同年齡一般人 (Z 值<= -2)."
		}
		
		if(english="tfx")
		{
			return "附註：雖然 T 值未到達「骨質疏鬆症」之診斷標準，但由於腰椎出現疑似壓迫性骨折，所以診斷應為「骨質疏鬆症」"
		}
		if(english="zfx")
		{
			return "附註：雖然 Z 值未到達「骨質疏鬆症」之診斷標準，但由於腰椎出現疑似壓迫性骨折，所以診斷應為「骨質疏鬆症」"
		}
		
		if(english="thead")
		{
			return "            骨密度（公克/平方公分）  T 值"
		}
		if(english="zhead")
		{
			return "            骨密度（公克/平方公分）  Z 值"
		}
		if(english="finding")
		{
			return "影像檢查發現："
		}
	}
	

	msg:="參數錯誤：" english
	MsgBox %msg%
}

; BMD熱鍵 - 英文版
::bmd2::
useChinese:=0
GetBMD()
return

; BMD熱鍵 - 中文版 (如需要可以取消註解)
::bmd3::
useChinese:=1
GetBMD()
return

GetBMD()
{
	;global BMDStyle:=1. ; 用舊版還是新版的 BMD form，全部改為新版 已不需要 全設為1 新版代表nloop=5 有5張影像 舊版nloop=2
	global StoredText
	
	; Global initialize
	StoredTextClear()
	InitComparisonData()
	Hip_Z:=100
	Hip_T:=100
	Lspine_Z:=100
	Lspine_T:=100
	Neck_Z:=100
	Neck_T:=100
	Radius_Z:=100
	Radius_T:=100
	Radius_BMD:=99999
	ScannerModel:=""

	; Click the DICOM button in G3
	ActivatePACS()
	gosub PosDICOMLU  ; 使用 PosDICOMRU 替換原本的 MouseMove 500,1000
	Send {LButton}
	
	nloop:=5  ;新版代表nloop=5 有5張影像
	
	Loop,%nloop%
	{
		data := GetClipBoardData()
		sleep 700
		gosub PosDICOMLU  ; 使用 PosDICOMRU 替換原本的 MouseMove 500,1000
		Send {LButton}
		Send {Down}
		sleep 1000
		
		if(ScannerModel = "")
			ScannerModel := GetScannerModel(data)

		GetResultsTable(data, "Neck", z, t, bmd)
		GetResultsTable(data, "L1-L4", z2, t2, bmd2)
		GetResultsTable(data, "1/3", z5, t5, bmd5)
		
		if(z!=100) ; 代表Neck有取得資料，影像包含hip
		{
			Neck_Z:=z
			Neck_T:=t
			Neck_BMD:=bmd
			GetResultsTable(data, "Total", Hip_Z, Hip_T, Hip_BMD) ;取得hip的total
			ParseTable2Data(data, "hip")  ; 自動擷取 hip 比較資料
		}else if(z5!=100){ ; Radius 有成功取得資料
			Radius_Z:=z5
			Radius_T:=t5
			Radius_BMD:=bmd5

		}else{
			; L spine total or L spine 各測量值
			GetResultsTable(data, "Total", lz, lt, lbmd)
			if(lbmd!=99999)
			{
				Lspine_Z:=lz
				Lspine_T:=lt
				Lspine_BMD:=lbmd

				GetResultsTable(data, "L1", z1, t1, bmd1)
				GetResultsTable(data, "L2", z2, t2, bmd2)
				GetResultsTable(data, "L3", z3, t3, bmd3)
				GetResultsTable(data, "L4", z4, t4, bmd4)

				LspineStr:=GetLSpineStr2(t1, t2, t3, t4) ;輸出共有哪幾節spine
				;desc .= "* L_ is excluded because T-score >1SD different from adjacent vertebra.`r* L_ is excluded because severe osteophyte.`r* L_ is excluded because compression fracture.`r"
				ParseTable2Data(data, "spine")  ; 自動擷取 spine 比較資料
			}
		}
	
		;ActivatePACS()
	}
	
	Gender:=""
	MP:=0		; MenoPause
	PtAge:=0
	PtGender=""
	useT := CheckUseTScore(Gender, data, MP, PtAge, PtGender)
	
	; Send Data
	ActivateHISLight()
	sleep 200
	
	haslspine:=0
	hasfneck:=0
	hasthip:=0
	hasrad:=0
	if(Lspine_Z!=100 and Lspine_T!=100)
	{
		haslspine:=1
	}
	if(Neck_T!=100 and Neck_Z!=100)
	{
		hasfneck:=1
	}
	if(Hip_Z!=100 and Hip_T!=100)
	{
		hasthip:=1
	}
	if(Radius_Z!=100 and Radius_T!=100)
	{
		hasrad:=1
	}
	
	; Title + classification first, then the comparison result (if a previous scan exists)
	SendBMDJudge2(Gender, useT, Lspine_Z, Lspine_T, Neck_Z, Neck_T, Hip_Z, Hip_T, Radius_Z, Radius_T)
	StoredTextAdd(GenerateComparisonText())
	SendBMDFormHead2(useT, PtAge, PtGender, MP, haslspine, hasfneck, hasthip, hasrad, ScannerModel)
	SendBMDResult2(PtGender, useT, LspineStr, Lspine_Z, Lspine_T, Lspine_BMD, Neck_Z, Neck_T, Neck_BMD, Hip_Z, Hip_T, Hip_BMD, Radius_Z, Radius_T, Radius_BMD, haslspine, hasfneck, hasthip, hasrad)  ; 傳入 has 變數

	; Send output
	ActivateHISLight()
	SetReportHIS(StoredText)  ;some hacks
	StoredTextClear()
}

; 修改後的 GetClipBoardData 函數
GetClipBoardData()
{
	;ActivatePACS()
	
	; 使用 PosDICOMButton 替換原本的 MouseMove Panel_X, Panel_Y
	gosub CallDICOMWinL
	
	c1 = %clipboard%
	if (c1 = "")  ; 檢查剪貼簿是否有內容
    {
        MsgBox, 錯誤：無法取得 DICOM 資料
        return ""
    }
	p1 := InStr(c1, "0019,1000")
	p2 := InStr(c1, "0020,000D")
	
	raw := SubStr(c1, p1, p2 - p1)
		
	data := MergeStr(raw)
	
	return data
}

; 其他 BMD 相關函數
GetLSpineStr2(t1, t2, t3, t4)  ;產生腰椎測量範圍的文字描述，將有測量數據的腰椎編號轉換成易讀的字串格式。
{
	Array := Object()
	now:=0

	if(t1!=100)
	{
		Array[now]:=1
		now:=now+1
	}
	if(t2!=100)
	{
		Array[now]:=2
		now:=now+1
	}
	if(t3!=100)
	{
		Array[now]:=3
		now:=now+1
	}
	if(t4!=100)
	{
		Array[now]:=4
		now:=now+1
	}
	
	;只有 T-score 不等於 100（初始值）的腰椎會被加入陣列Array
	str:=""
	iter:=0
	flag:=0
	while(iter<now)
	{
		if(str!="")
		{
			if(flag=1)
			{
				str:=str "-" ;連續的腰椎：使用連字號 - 連接
			}else
			{
				str:=str "," ;不連續的腰椎：使用逗號 , 分隔
			}
			flag:=0
		}		
		str:= str "L" Array[iter]
		
		iter:=iter+1
		
		while(iter>0 && iter<now && Array[iter]-Array[iter-1]=1) ;連續性檢測
		{
			flag:=1
			iter:=iter+1
		}
		if(flag=1)
		{
			iter:=iter-1
		}
	}
	return str
}


GetLow3(scores*)
{
    low := 100
    for index, score in scores
    {
        if(score != 100 and score < low)
            low := score
    }
    return low
}

SendBMDResult2(Gender, useT, LspineStr, Lspine_Z, Lspine_T, Lspine_BMD, Neck_Z, Neck_T, Neck_BMD, Hip_Z, Hip_T, Hip_BMD,Radius_Z, Radius_T, Radius_BMD, haslspine, hasfneck, hasthip, hasrad)  ; 傳入 has 變數
{
	StoredTextAdd("BMD results:")
	StoredTextNewLine()
	; 腰椎結果（如果有）
    if(haslspine)  ; 直接使用 has 變數
    {
        StoredTextAdd("Spine:")
        StoredTextNewLine()
        StoredTextAdd("- The mean BMD measurement in the lumbar spine, " LspineStr ", is " Lspine_BMD " g/cm2.")
        StoredTextNewLine()
		if(LspineStr !="L1-L4"){
			StoredTextAdd("* L_ is excluded because T-score >1SD different from adjacent vertebra.")
			StoredTextNewLine()
			StoredTextAdd("* L_ is excluded because severe osteophyte.")
			StoredTextNewLine()
			StoredTextAdd("* L_ is excluded because compression fracture.")
			StoredTextNewLine()
		}
    }
    
    ;髖部結果
    if(hasfneck or hasthip)  ;直接使用 has 變數
    {
        StoredTextAdd("Hip:")
        StoredTextNewLine()
        if(hasfneck)
        {
            StoredTextAdd("- The BMD measurement in the femoral neck is " Neck_BMD " g/cm2.")
            StoredTextNewLine()
        }
        if(hasthip)
        {
            StoredTextAdd("- The BMD measurement in the total proximal femur is " Hip_BMD " g/cm2.")
            StoredTextNewLine()
        }
    }
    
    ; 橈骨結果（新增）
    if(hasrad)  ; 直接使用 has 變數
    {
        StoredTextAdd("Forearm:")
        StoredTextNewLine()
        StoredTextAdd("- The BMD measurement in the 1/3 radius is " Radius_BMD " g/cm2.")
        StoredTextNewLine()
    }
	
	StoredTextNewLine()
	if(useT)
	{
		low:=GetLow3(Lspine_T, Neck_T, Hip_T, Radius_T)		
		StoredTextAdd("The lowest T-score: ")
		StoredTextAdd(Round(low, 1))
		StoredTextNewLine()
		StoredTextAdd("- compared to the expected BMD for young adult (BMDCS/NHANES White Female).")
		StoredTextNewLine()
	}else
	{
		low:=GetLow3(Lspine_Z, Neck_Z, Hip_Z, Radius_Z)
		StoredTextAdd("The lowest Z-score: ")
		StoredTextAdd(Round(low, 1))
		StoredTextNewLine()
		StoredTextAdd("- compared to the expected BMD for age and gender matched Asian adult.")
		StoredTextNewLine()
	}
}

SendBMDJudge2(Gender, useT, Lspine_Z, Lspine_T, Neck_Z, Neck_T, Hip_Z, Hip_T, Radius_Z, Radius_T)
{
	global HasComparison
	; ScoreRange: T 0: normal, 1: -1.0~-2.5 2: <-2.5 Z: 0: >-2 1:<=-2
    ScoreRange := 0
    
    if(useT)
    {
        ; 檢查腰椎
        if(Lspine_T!=100)
        {
            if(Lspine_T <= -2.5)
            {
                if(ScoreRange < 2)
                    ScoreRange := 2
            }
            else if(Lspine_T < -1.0)
            {
                if(ScoreRange < 1)
                    ScoreRange := 1
            }
        }
        
        ; 檢查股骨頸
        if(Neck_T!=100)
        {
            if(Neck_T <= -2.5)
            {
                if(ScoreRange < 2)
                    ScoreRange := 2
            }
            else if(Neck_T < -1.0)
            {
                if(ScoreRange < 1)
                    ScoreRange := 1
            }
        }
        
        ; 檢查髖部
        if(Hip_T!=100)
        {
            if(Hip_T <= -2.5)
            {
                if(ScoreRange < 2)
                    ScoreRange := 2
            }
            else if(Hip_T < -1.0)
            {
                if(ScoreRange < 1)
                    ScoreRange := 1
            }
        }
        
        ; 檢查橈骨
        if(Radius_T!=100)
        {
            if(Radius_T <= -2.5)
            {
                if(ScoreRange < 2)
                    ScoreRange := 2
            }
            else if(Radius_T < -1.0)
            {
                if(ScoreRange < 1)
                    ScoreRange := 1
            }
        }
    }
    else
    {
        ; Z-score 的判斷
        if(Lspine_Z!=100 and Lspine_Z <= -2.0)
        {
            if(ScoreRange < 1)
                ScoreRange := 1
        }
        if(Neck_Z!=100 and Neck_Z <= -2.0)
        {
            if(ScoreRange < 1)
                ScoreRange := 1
        }
        if(Hip_Z!=100 and Hip_Z <= -2.0)
        {
            if(ScoreRange < 1)
                ScoreRange := 1
        }
        if(Radius_Z!=100 and Radius_Z <= -2.0)
        {
            if(ScoreRange < 1)
                ScoreRange := 1
        }
    }
	
	; One title only: Serial when a previous scan exists, otherwise Baseline
	StoredTextAdd(HasComparison ? "Serial Densitometric assessment:" : "Baseline Densitometric assessment:")
	StoredTextNewLine()
	if(useT)
	{
		if(Gender = "Male")
		{
			if(ScoreRange = 0)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Normal bone density"".")
				StoredTextNewLine()
				
				return
			}
			if(ScoreRange = 1)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Low bone density (Osteopenia)"".")
				StoredTextNewLine()
				
				return
			}
			if(ScoreRange = 2)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Osteoporosis"".")
				StoredTextNewLine()
				return
			}
		}else
		{
			if(ScoreRange = 0)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Normal bone density"".")
				StoredTextNewLine()
				
				return
			}
			if(ScoreRange = 1)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Low bone density (Osteopenia)"".")
				StoredTextNewLine()
				
				return
			}
			if(ScoreRange = 2)
			{
				StoredTextAdd("Based on the WHO densitometric classification, the BMD is ""Osteoporosis"".")
				StoredTextNewLine()
				return
			}
		}
	}else
	{
		if(ScoreRange = 0)
		{
			StoredTextAdd("Based on the ISCD densitometric classification, the BMD is ""Within the expected range for age"".")
			StoredTextNewLine()
			return
		}else
		{
			StoredTextAdd("Based on the ISCD densitometric classification, the BMD is ""Below the expected range for age"".")
			StoredTextNewLine()
			return
		}
	}
	
	return
}


SendBMDFormHead2(useT, PtAge, gender, MP, haslspine, hasfneck, hasthip, hasrad, model)
{
	StoredTextNewLine()
	StoredTextAdd("# According to 2019 ISCD Official Position")
	StoredTextNewLine()
	StoredTextAdd("==============================================================================")
	StoredTextNewLine()
	StoredTextAdd("INDICATION and HISTORY:")
	StoredTextNewLine()
	
	str:="The patient is a "
	str:=str PtAge
	str:=str " year old Asian "
	StringLower, gender, gender
	str:=str gender
	
	if(gender="female")
	{
		if(MP=1)
		{
			str:=str " with risk factors for low bone mineral density"
			str:=str " including post-menopausal status"
		}else
		{
			str:=str " before menopause"
		}
	}else
	{
		if(PtAge>=50)
		{
			str:=str " with risk factors for low bone mineral density"
		}
	}
	str:= str "."
	StoredTextAdd(str)
	StoredTextNewLine()
	StoredTextNewLine()
	
	StoredTextAdd("TECHNIQUE:")
	StoredTextNewLine()
	StoredTextAdd("The examination was performed of the ")
	parts := ""
    if(haslspine)
        parts := parts . "lumbar spine (L1-4)"
    
    if(hasfneck or hasthip)
    {
        if(parts != "")
            parts := parts . ", "
        parts := parts . "proximal femur"
    }
    
    if(hasrad)  ; 新增
    {
        if(parts != "")
            parts := parts . ", "
        parts := parts . "forearm"
    }
	techniqueStr := techniqueStr . parts
    StoredTextAdd(techniqueStr)
	StoredTextNewLine()
	StoredTextAdd("using the dual x-ray technique (Hologic" (model != "" ? ", " model : "") ").")
	StoredTextNewLine()
	StoredTextNewLine()
	
	StoredTextAdd("COMPARISON:")
	StoredTextNewLine()
	; 自動偵測是否有前次比較資料
	global HasComparison, CompSpine_PrevDate, CompHip_PrevDate
	if(HasComparison)
	{
		compDate := ""
		if(CompSpine_PrevDate != "")
			compDate := FormatDICOMDate(CompSpine_PrevDate)
		else if(CompHip_PrevDate != "")
			compDate := FormatDICOMDate(CompHip_PrevDate)
		StoredTextAdd("Previous BMD: " compDate ".")
	}
	else
	{
		StoredTextAdd("None.")
	}
	StoredTextNewLine()
	StoredTextNewLine()
}

SendSpace(n)
{
	loop ,%n%
	{
		StoredTextAdd(" ")
	}
}

CheckUseTScore(byref Gender, data, byref MP, byref PtAge, byref PtGender)
{
	; return 1 if use T score
	str = PatientSex = "
	p1:= InStr(data, str)
	Gender := GetBetweenQuote(data, p1 + 13)
	PtGender:=Gender
	
	str = MenopauseAge = "
	p1:= InStr(data, str)
	MenoPause := GetBetweenQuote(data, p1 + 15)
	
	str = Age = "
	p1:= InStr(data, str)
	PatientAge := GetBetweenQuote(data, p1 + 6)
	PtAge:=PatientAge
	
	if (Gender = "Male" ){
		if(PatientAge < 50){
			return 0
		}else{
			return 1
		}
	}else if(Gender = "Female")
	{
		if(Trim(MenoPause) != "" and MenoPause != " "){
			MP:=1
		}else{
			MP:=0
		}
		if(MP=1){
			;menopause female
			return 1
		}else{
			return 0
		}
		
	}
	; Shouldn't reach here
	return 0
}

MoveMouseScr( x,y ) {
	return DllCall( "SetCursorPos", Int,x, Int,y )
}

KillScript()
{
	msg=
(
Atypical DICOM tag detected. This may due to patient-related personalized BMD DICOM settings. The execution of this script for this patient cannot be continued. Advise sent the Chart No. of patient to Kung Hsun, Weng if clinically indicated.
)
	MsgBox %msg%
	Reload
}

GetResultsTable(input, key, ByRef z_score, ByRef t_score, ByRef bmd)
{
	z_score:=100
	t_score:=100
	bmd:=99999
	
	while(PeekNext(input, row, col, val)>0)
	{
		if(val=key)
		{
			PeekNext(input, r, c, v) 		; Area
			PeekNext(input, r, c, v) 		; BMC
			PeekNext(input, r, c, bmd) 		; BMD
			PeekNext(input, r, c, t_score) 	; T score
			PeekNext(input, r, c, v)	 	; PR
			PeekNext(input, r, c, z_score)	; Z score
		}
	}
}

PeekNext(ByRef input, ByRef row, ByRef col, ByRef val)
{
	r=ResultsTable1\[\s*(\d+)\]\[\s*(\d+)\]\s*=\s*"([^"]*)"
	FoundPos := RegExMatch(input, r , match)
	if(FoundPos=0)
	{
		return 0
	}else
	{
		; match is found
		; truncate input
		input:=SubStr(input, FoundPos+StrLen(match))
		
		row:=match1
		col:=match2
		val:=match3
		
		dbg:= FoundPos ":" row ":" col ":" val 
		;MsgBox %dbg%
		
		return FoundPos
	}
}

; 從 DICOM 取得機型，如 Model = "Horizon C (S/N000000X)" → Horizon C（去掉序號）；找不到則回傳空字串
GetScannerModel(data)
{
	if(!RegExMatch(data, "Model = ""([^""]*)""", m))
		return ""
	return Trim(RegExReplace(m1, "\s*\(S/N.*$"))
}

GetBetweenQuote(str, pos)
{
	; pos MUST points to "
	q = "
	p2 := InStr(str,q,false,pos+1)
	rst :=SubStr(str, pos+1, p2-pos-1)
	return rst
}

MergeStr(raw)
{
	StringSplit, dataray, raw , |
	Loop, %dataray0%
	{
		if Mod(a_index, 2) = 0
		{
			rst.=dataray%a_index%
		}
	}
	return rst
}

; ============================================================
; BMD 比較功能 - 自動從 DICOM ResultsTable2 擷取比較資料
; ============================================================

; 解析 ResultsTable2 中的下一筆資料（類似 PeekNext 但針對 Table2）
PeekNextTable2(ByRef input, ByRef row, ByRef col, ByRef val)
{
	r=ResultsTable2\[\s*(\d+)\]\[\s*(\d+)\]\s*=\s*"([^"]*)"
	FoundPos := RegExMatch(input, r, match)
	if(FoundPos=0)
	{
		return 0
	}else
	{
		input:=SubStr(input, FoundPos+StrLen(match))
		row:=match1
		col:=match2
		val:=match3
		return FoundPos
	}
}

; 從 DICOM 資料中解析 Table2 比較資料
; bodyPart: "hip" 或 "spine"
; 欄位依表頭（row 0）名稱尋找，區域依 "Region" 欄名稱尋找，不寫死列號：
; 每個區域的列數 = 本次 + 所有舊片，舊片越多，Neck 的起始列越後面
;   Hip 例（兩次舊片）: Row 1-3 = Total（本次、前次、更早）, Row 4-6 = Neck
;   Spine 沒有 Region 欄，整張表視為同一區域
; 每個區域第 1 列 = 本次（取 vs Previous），第 2 列 = 前次（取日期）
ParseTable2Data(data, bodyPart)
{
	global CompHip_Total_Change, CompHip_Neck_Change, CompHip_PrevDate
	global CompSpine_PrevDate, CompSpine_Change
	global HasComparison

	; 檢查 Table2 是否存在
	if(!InStr(data, "IncludeTable2 = true"))
		return

	cells := {}
	maxRow := 0
	regionCol := -1
	dateCol := -1
	changePrevCol := -1
	t2data := data
	while(PeekNextTable2(t2data, row, col, val) > 0)
	{
		row += 0
		col += 0
		cells[row, col] := Trim(val)
		if(row > maxRow)
			maxRow := row
		if(row = 0)
		{
			if(Trim(val) = "Region")
				regionCol := col
			else if(InStr(val, "Scan Date"))
				dateCol := col
			else if(InStr(val, "vs Previous"))
				changePrevCol := col
		}
	}
	if(changePrevCol < 0 or dateCol < 0)
		return

	; 依區域收集：本次變化與前次日期
	change := {}
	prevDate := {}
	region := "all"
	n := 0
	Loop, %maxRow%
	{
		if(regionCol >= 0 and cells[A_Index, regionCol] != "")
		{
			region := cells[A_Index, regionCol]
			n := 0
		}
		n += 1
		if(n = 1)
			change[region] := cells[A_Index, changePrevCol]
		else if(n = 2)
			prevDate[region] := cells[A_Index, dateCol]
	}

	if(bodyPart = "hip")
	{
		hipDate := prevDate["Total"] != "" ? prevDate["Total"] : prevDate["Neck"]
		if(hipDate != "" and (change["Total"] != "" or change["Neck"] != ""))
		{
			HasComparison := 1
			CompHip_Total_Change := change["Total"]
			CompHip_Neck_Change := change["Neck"]
			CompHip_PrevDate := hipDate
		}
	}
	else if(bodyPart = "spine")
	{
		key := regionCol >= 0 ? "Total" : "all"
		if(change[key] != "" and prevDate[key] != "")
		{
			HasComparison := 1
			CompSpine_Change := change[key]
			CompSpine_PrevDate := prevDate[key]
		}
	}
}

; 從 BMD 變化字串中擷取數值（如 "-0.027 (-3.1%)" → -0.027）
GetBMDChangeValue(changeStr)
{
	changeStr := Trim(changeStr)
	if(changeStr = "" or changeStr = " ")
		return 0
	if(RegExMatch(changeStr, "^([+-]?\d+\.?\d*)", numMatch))
		return numMatch1 + 0
	return 0
}

; 將 DICOM 日期格式 DD.MM.YYYY 轉換為 YYYY/MM/DD
FormatDICOMDate(dateStr)
{
	dateStr := Trim(dateStr)
	if(RegExMatch(dateStr, "(\d{2})\.(\d{2})\.(\d{4})", m))
		return m3 "/" m2 "/" m1
	return dateStr
}

; 產生自動比較文字（只有比較結果，不含標題；標題由 SendBMDJudge2 輸出）
; 以 "BMD Change vs Previous" 尾端是否有 "*" 判斷顯著性
; Hip 有 Total 和 Neck 兩個區域分別判斷
; 有 "*" 且數值為負 → significantly decreased
; 有 "*" 且數值為正 → significantly increased
; 全部都沒有 "*" → statistically stationary
GenerateComparisonText()
{
	global CompHip_Total_Change, CompHip_Neck_Change, CompHip_PrevDate
	global CompSpine_PrevDate, CompSpine_Change
	global HasComparison

	if(!HasComparison)
		return ""

	text := ""

	increasedRegions := ""
	decreasedRegions := ""
	prevDate := ""
	anySignificant := 0

	; 檢查 Spine — 以 "*" 判斷顯著
	if(Trim(CompSpine_Change) != "")
	{
		if(InStr(CompSpine_Change, "*"))
		{
			anySignificant := 1
			spineVal := GetBMDChangeValue(CompSpine_Change)
			if(spineVal > 0)
				increasedRegions .= (increasedRegions != "" ? ", " : "") "L-spine"
			else
				decreasedRegions .= (decreasedRegions != "" ? ", " : "") "L-spine"
		}
		if(prevDate = "" and CompSpine_PrevDate != "")
			prevDate := CompSpine_PrevDate
	}

	; 檢查 Hip Total — 以 "*" 判斷顯著
	if(Trim(CompHip_Total_Change) != "")
	{
		if(InStr(CompHip_Total_Change, "*"))
		{
			anySignificant := 1
			totalVal := GetBMDChangeValue(CompHip_Total_Change)
			if(totalVal > 0)
				increasedRegions .= (increasedRegions != "" ? ", " : "") "total hip"
			else
				decreasedRegions .= (decreasedRegions != "" ? ", " : "") "total hip"
		}
		if(prevDate = "" and CompHip_PrevDate != "")
			prevDate := CompHip_PrevDate
	}

	; 檢查 Hip Neck — 以 "*" 判斷顯著（報告為 femoral neck）
	if(Trim(CompHip_Neck_Change) != "")
	{
		if(InStr(CompHip_Neck_Change, "*"))
		{
			anySignificant := 1
			neckVal := GetBMDChangeValue(CompHip_Neck_Change)
			if(neckVal > 0)
				increasedRegions .= (increasedRegions != "" ? ", " : "") "femoral neck"
			else
				decreasedRegions .= (decreasedRegions != "" ? ", " : "") "femoral neck"
		}
		if(prevDate = "" and CompHip_PrevDate != "")
			prevDate := CompHip_PrevDate
	}

	; 產生文字
	if(!anySignificant)
		text .= "The interval change of BMD is statistically stationary.`r`n"
	if(increasedRegions != "")
		text .= "The interval change of BMD is statistically significantly increased at " increasedRegions ".`r`n"
	if(decreasedRegions != "")
		text .= "The interval change of BMD is statistically significantly decreased at " decreasedRegions ".`r`n"
	; 加入比較日期
	;if(prevDate != ""){
	;	formattedDate := FormatDICOMDate(prevDate)
	;	text .= "`nCOMPARISON: " formattedDate ".`n"
	;}

	return text
}

; 比較舊片的三列手動編輯文字
GetCompareTemplateLines()
{
	text := "The interval change of BMD is statistically stationary.`r"
	text .= "_The interval change of BMD is statistically significantly increased at __.`r"
	text .= "_The interval change of BMD is statistically significantly decreased at __.`r"
	return text
}

; 初始化比較資料全局變數
InitComparisonData()
{
	global CompHip_Total_Change, CompHip_Neck_Change, CompHip_PrevDate
	global CompSpine_PrevDate, CompSpine_Change
	global HasComparison

	CompHip_Total_Change := ""
	CompHip_Neck_Change := ""
	CompHip_PrevDate := ""
	CompSpine_PrevDate := ""
	CompSpine_Change := ""
	HasComparison := 0
}

::bmdwin::
ShowBMDWindow:
    WinGet, ActiveId, ID, A ; 記錄目前視窗ID
    
    ; 建立GUI視窗
    Gui, BMDWin:New, +AlwaysOnTop, BMD 工具視窗
    Gui, BMDWin:Font, s12, 微軟正黑體
    
    ; 標題
    Gui, BMDWin:Add, Text, x10 y10 w300 h30 Center, BMD 報告工具
    
    ; 按鈕1: 執行 bmd2
    Gui, BMDWin:Add, Button, x20 y50 w260 h60 gBMDWin_RunBMD2, 執行 BMD 分析`n(自動抓取 DICOM 資料)
    
    ; 按鈕2: 輸出比較舊片文字
    Gui, BMDWin:Add, Button, x20 y120 w260 h60 gBMDWin_CompareOld, 輸出比較舊片文字`n(Serial Densitometric)
    
    ; 按鈕3: L-spine 排除原因
    Gui, BMDWin:Add, Button, x20 y190 w260 h60 gBMDWin_SpineExclusion, L-spine 排除原因`n(未全部納入說明)
    
    ; 分隔線
    Gui, BMDWin:Add, Text, x10 y260 w280 h2 0x10
    
  
    ; 關閉按鈕
    Gui, BMDWin:Add, Button, x20 y320 w260 h40 gBMDWin_Close, 關閉視窗 (ESC)
    
    ; 顯示視窗
    Gui, BMDWin:Show, w300 h380
return

; 按鈕1: 執行 bmd2
BMDWin_RunBMD2:
    Gui, BMDWin:Submit, NoHide
    useChinese := 0
    GetBMD()  ; 呼叫 bmd2 的主要函數
return

; 按鈕2: 輸出比較舊片文字（固定三列供手動編輯，不使用自動解析結果，以便解析錯誤時改正）
BMDWin_CompareOld:
    Gui, BMDWin:Submit, NoHide
    compareText := GetCompareTemplateLines()

    ; 尚未執行 BMD 分析時，報告還沒有標題與比較日期，一併輸出
    if(!HasComparison)
    {
        compareText := "Serial Densitometric assessment:`r" . compareText
        compareText .= "`r"
        compareText .= "COMPARISON:`r"
        compareText .= "Previous BMD: 20__/__/__.`r"
    }

    ; 輸出到 HIS
    ActivateHIS()
    Sleep, 100
    SendInput, %compareText%

    ; 提示訊息
    MsgBox, 64, 完成, 已輸出 stationary／increased／decreased 三列文字。`n請保留正確的列並填入部位。, 3
return

; 按鈕3: L-spine 排除原因
BMDWin_SpineExclusion:
    Gui, BMDWin:Submit, NoHide
    ; 建立子選單視窗
    compareText := "* L_ is excluded because T-score >1SD different from adjacent vertebra.`r"
    compareText .= "* L_ is excluded because severe osteophyte.`r"
    compareText .= "* L_ is excluded because compression fracture.`r"
    
    ; 輸出到 HIS
    ActivateHIS()
    Sleep, 100
    SendInput, %compareText%
    
    ; 提示訊息
    MsgBox, 64, 完成, 已輸出排除原因到報告中, 2
return

; 關閉視窗
BMDWin_Close:
BMDWinGuiClose:
BMDWinGuiEscape:
    Gui, BMDWin:Destroy
return


WriteStudyID:
    ; 讀取 HIS 系統的 Study ID
    ControlGetText, text, ThunderRT6TextBox9, ahk_exe chk060.exe
    
    ; 擷取 Study ID（8位數字）
    FoundPos := RegExMatch(text, "[0-9]{8}", StudyID)
    if (FoundPos = 0)
        return
    
    ; 只有 ID 變更時才寫入，避免頻繁寫檔
    if (StudyID != LastStudyID)
    {
        FileDelete, %RemoteFile%
        FileAppend, %StudyID%, %RemoteFile%
        LastStudyID := StudyID
        
        ; 可選：顯示通知
        ; ToolTip, 已寫入: %StudyID%
        ; SetTimer, RemoveToolTip, -1500
    }
    return

;============================================================================================
; Mammo suspicious-finding form (HPA appendix 4-5) capture
; Collects chk060 report + PACS patient data, puts one JSON object on the clipboard and
; opens tool/mammo-suspicious-form.html in Edge (no query string / fragment).
;============================================================================================

; ==== BEGIN mammo-form-core (sliced by tests/test_mammo_form_capture.py) ====
; Escape a string as a JSON string body per RFC 8259 (non-ASCII is kept as-is).
MammoFormEscapeJSON(str) {
    str := StrReplace(str, "\", "\\")
    str := StrReplace(str, """", "\""")
    str := StrReplace(str, "`r", "\r")
    str := StrReplace(str, "`n", "\n")
    str := StrReplace(str, "`t", "\t")
    Loop, 31
    {
        if (A_Index = 9 || A_Index = 10 || A_Index = 13)
            continue
        if InStr(str, Chr(A_Index))
            str := StrReplace(str, Chr(A_Index), "\u" . Format("{:04X}", A_Index))
    }
    return str
}

; Build the clipboard hand-off JSON with a fixed key order; every value is a string.
MammoFormBuildJSON(fields) {
    keys := ["chartNo", "nameZh", "nameEn", "birthDate", "studyDate", "accession", "reportText"]
    json := "{""source"":""rad-workflow/mammo-form"",""version"":""1"""
    for index, key in keys
    {
        value := (IsObject(fields) && fields.HasKey(key)) ? fields[key] : ""
        if (key = "birthDate" || key = "studyDate")
            value := RegExReplace(value, "\D")
        json .= ",""" . key . """:""" . MammoFormEscapeJSON(value . "") . """"
    }
    return json . "}"
}

; file:/// URL of the form page, resolved from this file's location; path segments are
; percent-encoded (UTF-8) and no query string or fragment is ever appended.
MammoFormPageURL() {
    SplitPath, A_LineFile,, scriptDir
    SplitPath, scriptDir,, repoDir
    path := repoDir . "\tool\mammo-suspicious-form.html"
    url := "file:///"
    for index, segment in StrSplit(path, "\")
    {
        if (index = 1)
            url .= segment
        else
            url .= "/" . LDCTUriEncodeUTF8(segment)
    }
    return url
}

; Collect all fields into `fields`. Returns "" on success or a Traditional Chinese abort message.
MammoFormCollect(ByRef fields) {
    fields := {}
    reportText := MammoFormGetReportText()
    if (Trim(reportText, " `t`r`n") = "")
        return "請先在 chk060 開啟報告，再按「疑陽表單」。"

    examNo := MammoFormGetExamNo()
    if !RegExMatch(examNo, "\d{8}", chartNo)
        return "chk060 檢查單號讀不到 8 碼病歷號，已中止。"

    if !MammoFormPACSExists()
        return "找不到 INFINITT PACS 視窗，請先在 PACS 開啟同一位病人。"

    ActivatePACSForLDCT()
    dicom := GetDICOMData()  ; read the DICOM header exactly once

    ; Look up attributes by exact tag. "Patient ID" would also match the
    ; Other Patient IDs line (0010,1000 = national ID), which must never be read.
    patientId := GetDICOMLineData("0010,0020", dicom)
    RegExMatch(patientId, "\d{8}", dicomChartNo)
    if (dicomChartNo != chartNo) {
        pacsShown := (dicomChartNo = "") ? "讀不到" : dicomChartNo
        return "HIS 與 PACS 病人不同（HIS：" . chartNo . "，PACS：" . pacsShown . "），已中止。`n請確認 PACS 已切換到同一位病人。"
    }

    fields.chartNo := chartNo
    fields.nameZh := Trim(GetPACSPatientChineseName())
    fields.nameEn := Trim(GetDICOMLineData("0010,0010", dicom))
    fields.birthDate := RegExReplace(GetDICOMLineData("0010,0030", dicom), "\D")
    fields.studyDate := RegExReplace(GetDICOMLineData("0008,0020", dicom), "\D")
    fields.accession := GetAccessionNumber(dicom)
    fields.reportText := reportText
    return ""
}

; Main flow. Returns true when the page was opened, false on abort (clipboard restored).
MammoFormCapture() {
    MammoFormClipSave(clipSaved)
    msg := MammoFormCollect(fields)
    if (msg = "") {
        if (MammoFormClipSet(MammoFormBuildJSON(fields))) {
            MammoFormOpenPage(MammoFormPageURL())
            return true
        }
        msg := "無法寫入剪貼簿，請再試一次。"
    }
    MammoFormClipRestore(clipSaved)
    MammoFormAlert(msg)
    return false
}
; ==== END mammo-form-core ====

; System wrappers (replaced by stubs in tests).
; ClipboardAll data must travel ByRef; a by-value copy would be truncated.
MammoFormClipSave(ByRef saved) {
    saved := ""
    try saved := ClipboardAll  ; can fail when another app holds the clipboard
}

MammoFormClipRestore(ByRef saved) {
    try Clipboard := saved
    saved := ""
}

MammoFormClipSet(text) {
    try {
        Clipboard := ""
        Clipboard := text
    } catch {
        return false
    }
    ClipWait, 2
    return !ErrorLevel
}

MammoFormGetReportText() {
    ControlGetText, text, ThunderRT6TextBox14, ahk_exe chk060.exe
    return text
}

MammoFormGetExamNo() {
    ControlGetText, text, ThunderRT6TextBox9, ahk_exe chk060.exe
    return text
}

MammoFormPACSExists() {
    return WinExist("INFINITT PACS") ? true : false
}

MammoFormOpenPage(url) {
    Run, msedge.exe "%url%"
}

MammoFormAlert(msg) {
    MsgBox, 48, 疑陽表單, % msg
}
