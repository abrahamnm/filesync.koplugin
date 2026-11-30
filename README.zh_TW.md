# FileSync - KOReader 無線檔案管理器

[English](README.md) | [Español](README.es.md) | [Português](README.pt_BR.md) | [简体中文](README.zh_CN.md) | **繁體中文** | [العربية](README.ar.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Русский](README.ru.md) | [日本語](README.ja.md) | [한국어](README.ko.md)

<p align="center">
  <a href="https://ko-fi.com/abrahamnm"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Ko-fi" height="36"></a>
</p>

一款 KOReader 外掛，可在電子閱讀器上啟動本機 Web 伺服器並在螢幕上顯示 QR Code。用手機掃描即可開啟網頁介面，無線管理書籍和檔案。不必傳輸線，不必安裝應用程式，只需瀏覽器即可。

適用於執行 KOReader 的裝置，主要為 **Kindle** 和 **Kobo** 設計。閱讀器上的介面也支援方向鍵和實體按鍵，可在沒有觸控螢幕的機型上操作。

<p align="center">
  <img src="screenshots/qr-screen.png" alt="電子閱讀器上的 QR Code畫面" width="500">
</p>
<p align="center">
  <img src="screenshots/web-home.png" alt="Web 介面 - 首頁" width="250">
  &nbsp;&nbsp;&nbsp;
  <img src="screenshots/web-directory.png" alt="Web 介面 - 目錄" width="250">
  &nbsp;&nbsp;&nbsp;
  <img src="screenshots/web-file-detail.png" alt="Web 介面 - 檔案詳情" width="250">
</p>

## 功能

- **QR Code 連線** — 掃描 QR Code 即可連線，不必手動輸入 URL
- **檔案瀏覽器** — 透過路徑導覽瀏覽書庫
- **上傳檔案和資料夾** — 拖曳或點選即可上傳書籍，也可一次上傳整個資料夾
- **下載檔案** — 一鍵將檔案儲存到手機
- **建立資料夾** — 將書庫整理為不同目錄
- **重新命名與刪除** — 基本檔案管理操作，帶確認對話框
- **搜索與排序** — 按名稱篩選，按名稱/大小/日期/類型排序
- **深色與淺色主題** — 自動檢測或手動切換
- **多種檢視模式** — 列表、網格和大網格檢視
- **多語言支援** — 提供 11 個語系，包括繁體中文及簡體中文
- **RTL 版面支援** — 完整的阿拉伯語從右到左版面
- **防休眠** — 伺服器執行期間保持裝置喚醒狀態和 WiFi 連接
- **安全模式** — 僅顯示書籍和圖片，隱藏系統檔案
- **回應式介面** — 專為智慧型手機設計，適用於各種螢幕尺寸

- **觸控與按鍵操作** — 可透過觸控、方向鍵或實體按鍵操作閱讀器介面

## 使用流程

1. 將電子閱讀器連接到 WiFi
2. 從 KOReader 的網路工具選單中開啟 FileSync 外掛
3. 電子閱讀器螢幕上會顯示一個 QR Code
4. 用手機掃描（需連上同一個 WiFi 網路）
5. 在手機瀏覽器中透過 Web 介面管理書籍

## 安裝

### 安裝需求

- 已安裝 [KOReader](https://github.com/koreader/koreader) 的 Kindle 或 Kobo 電子閱讀器
- 電子閱讀器和手機需連上同一個 WiFi 網路

### 方式一：下載發行套件（建議）

1. 從[發行頁面](https://github.com/abrahamnm/filesync.koplugin/releases)下載最新的 `.zip` 檔案
2. 解壓縮檔案
3. 將 `filesync.koplugin` 資料夾複製到裝置上的 KOReader 外掛目錄（路徑見下方）
4. 重新啟動 KOReader

### 方式二：直接複製

1. 透過 USB 將電子閱讀器連接到電腦

2. 找到 KOReader 外掛目錄：
   - **Kindle：** `/mnt/us/koreader/plugins/`
   - **Kobo：** `.adds/koreader/plugins/`（位於 SD 卡根目錄）

3. 將整個 `filesync.koplugin` 資料夾複製到外掛目錄中：
   ```
   plugins/
   ├── filesync.koplugin/
   │   ├── _meta.lua
   │   ├── main.lua
   │   └── filesync/
   │       ├── filesyncmanager.lua
   │       ├── httpserver.lua
   │       ├── fileops.lua
   │       ├── filesync_i18n.lua
   │       ├── json.lua
   │       ├── mobi.lua
   │       ├── utils.lua
   │       ├── static/
   │       │   └── index.html
   │       └── i18n/
   │           ├── en.po
   │           ├── es.po
   │           ├── pt_BR.po
   │           ├── zh_CN.po
   │           ├── zh_TW.po
   │           ├── ar.po
   │           ├── fr.po
   │           └── ...
   ├── other.koplugin/
   └── ...
   ```

4. 安全彈出裝置並重新啟動 KOReader

### 驗證安裝

重新啟動 KOReader 後，開啟頂部選單並前往：

**網路 → FileSync**

如果能看到該選單項目，說明外掛已正確安裝。

## 使用方法

### 啟動伺服器

0. 確保裝置已連接到 WiFi
1. 開啟 KOReader 頂部選單
2. 前往 **網路 → FileSync**
3. 點選 **啟動檔案伺服器**
4. 螢幕上將顯示帶有連接 URL 的 QR Code

<p align="center">
  <img src="screenshots/menu.png" alt="KOReader 中的 FileSync 選單" width="350">
  &nbsp;&nbsp;&nbsp;
  <img src="screenshots/qr-screen.png" alt="QR Code畫面" width="350">
</p>

### 從手機連接

1. 確保手機與電子閱讀器連接到**同一個 WiFi 網路**
2. 開啟手機相機掃描 QR Code
3. 點選連結在瀏覽器中開啟 Web 介面
4. 也可以手動輸入 QR Code下方顯示的 URL

### 管理檔案

連線後，Web 介面提供以下功能：

- **瀏覽** — 點選資料夾瀏覽書庫。使用頂部的路徑導覽列可快速返回任意上層目錄。
- **上傳** — 點選頂欄的 **上傳** 按鈕，然後選擇檔案或將檔案拖到上傳區域。支援同時上傳多個檔案。若要上傳整個資料夾，請使用 **選擇資料夾** 或直接拖入資料夾——子資料夾會在裝置上重建。
- **檔案詳情** — 點選任意檔案開啟詳情檢視，可進行 **下載**、**重新命名** 或 **刪除** 操作。
- **建立資料夾** — 點選頂欄的 **資料夾** 按鈕並輸入名稱。
- **搜索** — 使用搜索欄按檔名篩選目前目錄中的檔案。
- **排序** — 使用下拉選單按名稱、日期、大小或類型進行遞增或遞減排列。

<p align="center">
  <img src="screenshots/web-home.png" alt="檔案瀏覽器 - 首頁" width="250">
  &nbsp;&nbsp;
  <img src="screenshots/web-directory.png" alt="檔案瀏覽器 - 帶上傳功能的目錄" width="250">
  &nbsp;&nbsp;
  <img src="screenshots/web-file-detail.png" alt="檔案詳情檢視" width="250">
</p>

### 防休眠

檔案伺服器執行期間，外掛會自動阻止裝置進入休眠或待機狀態。這確保伺服器始終可存取，WiFi 連接不會中斷。具體來說：

- **待機** 和 **休眠** 被阻止，裝置保持喚醒狀態
- **自動休眠** 和 **自動待機** 計時器被臨時停用
- 啟用 **保持 WiFi 連線** 以維持網路連接

伺服器停止時，所有設定都會恢復為之前的值。如果裝置因某些原因進入休眠（例如電量極低），裝置喚醒後伺服器將自動重新啟動。

### 停止伺服器

- 在外掛選單中點選 **停止檔案伺服器**，或
- 退出 KOReader 時伺服器會自動停止

### Simple UI 快速操作

如果也安裝了 [Simple UI](https://github.com/doctorhetfield-cmd/simpleui.koplugin)，你可以從快速操作清單選擇 **檔案伺服器**，將它加入底部列或主畫面。按鈕會依伺服器狀態顯示 **啟動檔案伺服器** 或 **停止檔案伺服器**。

你也可以在 **設定 → 點按與手勢 → 手勢管理員 → 一般 → 切換 FileSync 伺服器** 設定手勢。

### 變更連接埠

1. 開啟外掛選單
2. 點選 **伺服器連接埠**
3. 輸入 1 到 65535 之間的連接埠號（預設值：80）
4. 重新啟動伺服器以使變更生效

> **注意：** 預設連接埠 80 讓你只需輸入裝置 IP（`http://192.168.1.5`）即可存取伺服器，不必 `:連接埠` 後綴。低於 1024 的連接埠是特權連接埠，僅在 KOReader 以 root 身份執行時（如 Kobo 和 Kindle）可用。在 Android 和桌面平台繫結會失敗，伺服器會自動改用到連接埠 8080，此時位址為 `http://192.168.1.5:8080`。

### 使用主機名稱連線

除 IP 位址外，伺服器還會透過多點傳送 DNS（mDNS/Bonjour）在區域網路中公告服務，因此你也可以用 **`http://filesync.local`** 開啟它（連接埠不是 80 時加上 `:連接埠`）。QR Code 頁面會先顯示 `.local` 位址，其下方顯示 IP 位址作為備用；QR Code 本身仍然編碼 IP 位址，任何手機相機都能開啟。

平台支援：

- **macOS、iOS 和 Windows 10+** 不必額外設定即可解析 `.local` 名稱。
- **Linux** 需要安裝 `avahi-daemon` 和 `libnss-mdns`（大多數桌面發行版本已內建）。
- **Android**：大多數 Android 瀏覽器無法解析 `.local` 名稱，請繼續使用 IP 位址或掃描 QR Code。

裝置還會以 **"FileSync on filesync"**（`_http._tcp`）的名稱出現在 Bonjour/DNS-SD 服務瀏覽器中。

要變更名稱，開啟外掛選單並點選 **主機名稱**。只需輸入名稱部分（小寫字母、數字和連字號），`.local` 會自動加入。如果同時在多台裝置上執行 FileSync，請為每台裝置設定不同的主機名稱。如果 mDNS 無法啟動（例如其他應用程式已佔用連接埠 5353），伺服器仍可透過 IP 正常工作，只是不會顯示 `.local` 這一行。

### 安全模式

安全模式**預設開啟**，會限制 Web 介面僅顯示與閱讀相關的檔案。啟用後：

- 僅顯示 **電子書**（EPUB、PDF、MOBI、AZW3、FB2、DJVU、CBZ 等）、**文件**（TXT、DOC、RTF、HTML 等）和 **圖片**（JPG、PNG、GIF、WebP）
- 系統檔案、設定檔案及其他非書籍類檔案將被隱藏
- 名稱以 `.` 開頭的隱藏檔案及資料夾不會顯示
- KOReader 中繼資料目錄（`.sdr` 資料夾）將被隱藏，刪除書籍時也會自動清理
- 上傳的資料夾會完整儲存，但其中非書籍、文件或圖片類的檔案（例如外掛的 `.lua` 檔案）在關閉安全模式前不會顯示

要切換安全模式，請開啟外掛選單並點選 **安全模式**。關閉後會顯示裝置上的所有檔案，隱藏檔案和資料夾在清單中會以較淡的顏色顯示。

## 故障排除

**外掛未出現在選單中**
- 確保資料夾名稱為 `filesync.koplugin`（區分大小寫）
- 檢查 `_meta.lua` 和 `main.lua` 是否直接位於該資料夾內（非嵌套子目錄）
- 完全重新啟動 KOReader

**"WiFi 未啟用" 錯誤**
- 在啟動伺服器之前，請先將電子閱讀器連接到 WiFi 網路
- 部分裝置需要在 KOReader 的網路設定中手動啟用 WiFi

**手機無法連線**
- 確認兩台裝置在同一個 WiFi 網路上
- 嘗試手動輸入 URL，而不是掃描 QR Code
- 檢查路由器是否啟用了用戶端隔離功能（會阻止裝置之間互相連線）
- Kindle 使用者：外掛會自動管理防火牆規則，但如果規則出現異常，重新啟動裝置可能有幫助

**上傳失敗**
- 檢查裝置的可用儲存空間
- 過大的檔案可能導致逾時——請嘗試分批上傳較小的檔案
- 確保目標目錄具有寫入權限
- 單個檔案最大上傳大小為 1 GB

**上傳大檔案會導致裝置變慢**
- 上傳超過 100 MB 的檔案可能會導致電子閱讀器介面在傳輸期間暫時無回應。這是正常現象——裝置的處理能力有限。上傳完成後介面將恢復正常。

## 貢獻

歡迎參與貢獻！

1. Fork 本儲存庫
2. 建立功能分支
3. 進行修改
4. 執行測試套件（見下文）
5. 盡可能在實機上測試
6. 提交 Pull Request

### 執行測試

本專案使用 [busted](https://lunarmodules.github.io/busted/) 進行單元測試。測試覆蓋了純邏輯函數（JSON 編碼與解碼、路徑驗證、版本解析等），不必 KOReader 執行環境。

**安裝 busted**（如尚未安裝）：

```bash
luarocks install busted
```

**執行全部測試：**

```bash
busted
```

這將執行 6 個測試檔中的 208+ 項測試。你應該會看到類似以下的輸出：

```
208 successes / 0 failures / 0 errors / 0 pending : 0.04 seconds
```

**執行特定測試檔案：**

```bash
busted spec/json_spec.lua
```

**測試檔案：**

| 檔案 | 覆蓋範圍 |
|------|----------|
| `spec/json_spec.lua` | JSON 編碼與解碼往返測試、邊界條件、錯誤處理 |
| `spec/fileops_spec.lua` | 路徑遍歷防護、檔名驗證、大小格式化、MIME 類型 |
| `spec/updater_spec.lua` | 版本解析、版本比較、更新日誌提取 |
| `spec/utils_spec.lua` | 外掛目錄解析、Shell 轉義 |
| `spec/httpserver_spec.lua` | URL 解碼、查詢字元串解析 |

加入新功能時，請為純邏輯函數編寫相應的測試。

## 貢獻者

<a href="https://github.com/abrahamnm/filesync.koplugin/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=abrahamnm/filesync.koplugin" />
</a>

## 支援

如果 FileSync 為你節省了時間，歡迎請我喝杯咖啡。心意隨緣，絕不強求。

<a href="https://ko-fi.com/abrahamnm">
  <img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Ko-fi" />
</a>

## 授權條款

本專案依 [AGPLv3](https://www.gnu.org/licenses/agpl-3.0.html) 授權條款發布，與 KOReader 專案保持一致。
