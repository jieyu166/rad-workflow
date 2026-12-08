# 腹部超音波放射師勾選表（無紙化）設計

## 目的

資訊室推動無紙化：放射師做完腹部超音波（19001-1）後，目前是在紙上手寫自由文字交給醫師。
本工具改成網頁勾選，產出**純文字英文 findings**，讓醫師可以直接複製。
結果最後要顯示在 chk060 還是另開視窗，由資訊室決定；本工具只負責放射師端的輸入介面，以及純文字輸出。

## 目標、非目標與反目標

- **目標**
  - 正常個案幾乎不用動手：每個器官預設為「正常」。
  - 異常項目依 795 份歷史報告的頻率排序，最常用的排在最前面。
  - 輸出格式與現行報告的 findings 一致（`Liver:` 下接 `- ...`），醫師和 AI_FindOpen 的流程都不用改。
  - 底部提供備註欄，讓放射師打勾選以外的內容。
- **非目標**
  - 不產生 impression（那是醫師的判斷）。
  - 不串 HIS/RIS。
  - 不儲存病人資料。
- **反目標**
  - 選項太多、比手寫還慢。
  - 輸出的句子和現行報告用語不一致，導致醫師要逐句改。

## 限制

- 只用一個 HTML 檔，不依賴外部 CDN，方便資訊室搬進 hasWeb（他們用 Bootstrap 加 jQuery），或照著重做。
- 介面使用中文（台灣用語），英文術語放在旁邊；程式碼與註解使用英文。
- 不使用 localStorage 存放個案內容；提供「清除／下一位」按鈕。

## 做法

使用者已選定做法 1。三種做法的比較：

1. **器官逐列，預設正常，點選異常才展開（採用）**
   - 每個器官一列，預設勾「正常」。
   - 勾選異常時才展開需要的參數（左右、大小、segment、Srs/Img）。
   - 右側即時預覽英文 findings，附複製鈕。
2. **照紙本攤平成一整頁表格**：不採用。選項一多就會很擁擠，也很難自動組出英文句子。
3. **自由打字加片語按鈕**：不採用。等於沒有結構化，醫師仍要逐字閱讀。

## 介面與輸出規格

### 版型切換

- **上腹**
  - 標題：`Upper abdominal sonography:`
  - 器官：Liver / Biliary trees / Gallbladder / Pancreas / Spleen / Kidneys
- **Urotract**
  - 標題：`Urotract sonography:`
  - 器官：上腹的六個器官，再加 Urinary bladder 與 Prostate。
  - Prostate 只在選「男」時顯示。

### 各器官選項

下列選項依歷史頻率排列；正常時輸出的句子取自現行報告最常見的寫法。

- **Liver**
  - 正常：`Normal size and echogenicity of the liver parenchyma`
  - 異常選項：
    - 脂肪肝（輕／中／重）
    - coarse echotexture
    - 囊腫（單發／多發，可填最大徑）
    - hyperechoic 或 hypoechoic nodule（填 segment、大小、Srs/Img，可新增多顆）
    - 鈣化（填 segment）
    - 看不清楚（右葉／左葉／兩葉；原因為氣體遮蔽或穿透不足）
- **Biliary trees**
  - 正常：`No evidence of biliary tract dilatation`
  - 異常選項：
    - CBD 擴張（填直徑）
    - IHD 擴張
    - CBD 內結石
- **Gallbladder**
  - 正常：`Well distended with smooth wall`
  - 異常選項：
    - 結石（單顆／多顆，可填大小）
    - polyp（填最大徑）
    - sludge
    - 壁增厚
    - 未脹滿
    - 已切除
    - 看不清楚
- **Pancreas**
  - 正常：`Normal size and echogenicity of the visible pancreas`
  - 異常選項：
    - 氣體遮蔽
    - 囊性病灶（填 head／body／tail 與大小）
    - 胰管擴張（填直徑）
- **Spleen**
  - 正常：`Normal size and echogenicity`
  - 異常選項：
    - 腫大（填長徑，可勾 borderline）
    - 副脾（填大小）
    - 看不清楚
- **Kidneys**
  - 填右、左腎長徑；只輸出數字，不由程式判斷大小是否正常。
  - 異常選項：
    - 水腎（左／右／兩側；輕／中／重）
    - 囊腫（左／右／兩側；單發／多發）
    - 結石（左／右／兩側，填最大徑）
    - 實質回音增加
    - 萎縮（左／右／兩側）
  - 沒勾水腎時，自動加上 `No US evidence of hydronephrosis`。
- **Urinary bladder**
  - 正常：`Well distended with smooth wall`
  - 異常選項：
    - 壁增厚（一般／不規則）
    - 導尿管留置
    - 未脹滿、無法評估
    - 解尿後殘尿
    - 憩室
    - sludge
- **Prostate**
  - 填三軸長度（mm），自動計算體積：L×W×H×0.52，單位 cc。
  - 可勾選：
    - 鈣化
    - 腫大
    - TURP／攝護腺切除術後
- **Others**
  - 預設不輸出；有勾選項目才會出現這一段。
  - 選項：
    - 胸水（左／右／兩側）
    - 腹水（少量／中量／大量）
    - 腹股溝疝氣（左／右／兩側，可選 direct／indirect）
    - 腎上腺病灶
    - 自由輸入一行
- **備註**
  - 位於最底部的多行文字框，原樣輸出在 `Technologist notes:` 之下（中文可）。

### 輸出

- 純文字，用 CRLF 換行。
- 每節標題後接 `- ` 開頭的條列句。
- 「複製」按鈕把整段文字放進剪貼簿。

## 交給實作者決定的部分

- 視覺細節：排版、配色、快捷鍵。
- 每個選項的確切英文句型，依歷史報告最常見寫法微調。

## 檔案與測試

- 主檔：`tool/abd-us-tech-form.html`
- 測試：`tests/test_abd_us_tech_form.cjs`，使用 Playwright 與 Node 內建 test runner，與既有 cjs 測試相同模式。
- 從使用者情境出發的測試案例：
  - 正常個案一鍵複製。
  - 脂肪肝加膽結石。
  - Urotract 男性輸入攝護腺三軸，驗證體積算式。
  - 疝氣與胸水出現在 Others。
  - 備註原樣輸出。
  - 清除後回到預設狀態。
