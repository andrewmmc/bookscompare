<p align="center">
  <img src="./assets/logo.png" alt="好書價 BooksCompare logo" width="128" />
</p>

<h1 align="center">好書價 BooksCompare</h1>

<p align="center">
  <strong>一鍵比價台灣四大網路書店的 iOS App。</strong>
</p>

<p align="center">
  掃描 ISBN 條碼，一次比較博客來、金石堂、城邦讀書花園、誠品線上的售價、折扣與電子書版本，挑出最划算的購書選擇。
</p>

<p align="center">
  <a href="./LICENSE.md">
    <img alt="License: MIT" src="https://img.shields.io/github/license/andrewmmc/bookscompare" />
  </a>
  <a href="https://bookscompare.mmc.dev">
    <img alt="官方網站" src="https://img.shields.io/badge/website-bookscompare.mmc.dev-0a7cff" />
  </a>
</p>

好書價是專為台灣讀者打造的書本比價 App。不需要註冊帳號、不會把你導到莫名其妙的廣告頁，只做一件事：在博客來、金石堂、誠品線上、城邦讀書花園之間，幫你找出最便宜的那一本書。

整個專案以 monorepo 形式管理，包含原生 iOS App（Swift / SwiftUI）、提供比價結果的 Cloudflare Workers API，以及共用的 TypeScript API 合約。

## 為什麼要做好書價

- **四大書店一次比完** — 不必再開四個網頁慢慢翻價錢，幾秒內看到實體書與電子書版本。
- **ISBN 條碼掃描** — 在書店架上看到喜歡的書，打開鏡頭掃條碼就能查到所有通路的最新售價。
- **中英文介面、台灣優先** — 預設跟隨裝置語言，也可在設定中切換繁體中文或英文；資料來源與售價仍以台灣讀者為中心。
- **隱私為先** — 不需要註冊，不收集個人可識別資料，只使用匿名分析來改善體驗。

## 介面預覽

實際 App 的截圖，幫助你在下載前快速感受好書價的樣貌。

<table>
  <tr>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-1.png" alt="好書價首頁：掃描 ISBN 條碼" />
      <p>
        <strong>掃條碼即時比價</strong><br />
        開啟相機掃描書本 ISBN 條碼，立即取得各通路售價。
      </p>
    </td>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-2.png" alt="好書價搜尋結果：四大書店售價比較" />
      <p>
        <strong>四大通路售價一目了然</strong><br />
        一次列出實體書與電子書版本，清楚標示原價、折扣與最終售價。
      </p>
    </td>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-3.png" alt="好書價關於頁面與版本資訊" />
      <p>
        <strong>清爽乾淨，專注比價</strong><br />
        簡潔的關於頁面，提供條款、隱私政策與意見回饋入口。
      </p>
    </td>
  </tr>
</table>

## 下載

**[在 App Store 下載好書價](https://apps.apple.com/tw/app/%E5%A5%BD%E6%9B%B8%E5%83%B9-bookscompare/id1398410339)**

- 支援 iOS 17 以上的 iPhone
- iPad 版本規劃中
- 限時免費，下載即可使用全部功能，終身享有後續更新

更多介紹與常見問題請參考 **[bookscompare.mmc.dev](https://bookscompare.mmc.dev)**。

## 主要功能

- **四大書店比價** — 同步搜尋博客來、金石堂、城邦讀書花園、誠品線上。
- **ISBN 條碼掃描** — 內建相機掃描，免去手動輸入長串數字。
- **電子書版本顯示** — 同時呈現實體書與電子書，並標註「電子書」徽章。
- **原生跳轉購買** — 看到中意的價格，可直接在 App 內跳到該書店原始頁面下單。
- **繁體中文與英文介面** — 預設跟隨裝置語言，也可在設定頁指定語言。
- **暗色模式** — 跟隨系統主題切換。

## 技術概觀

好書價的程式碼採用 monorepo 結構：

```txt
apps/
  api/        # Cloudflare Worker(Wrangler)，負責爬資料與比價 API
    src/
      lib/        # ISBN、HTML、fetch、回應、log 等 helpers
      providers/  # 各書店查詢 provider 與註冊表
      services/   # 以 ISBN / 書名查詢的服務層,負責 fan-out
      sources/    # 各書店的爬蟲與來源轉接器
      index.ts
  mobile/     # 原生 iOS App（Swift、SwiftUI）
    BooksCompare/
      App/          # App 進入點、全域狀態、路由、分頁、深層連結
      Core/         # ISBN、API 合約（packages/contracts 的 Swift 版本）、API client
      Storage/      # 偏好設定、搜尋記錄、收藏、iCloud 同步、AsyncStorage 資料轉移
      Features/     # 搜尋、結果、掃描、記錄、收藏、關於／設定、網頁
      Components/   # 共用 SwiftUI 元件
      Localization/ # App 內切換語言
      Resources/    # 素材、zh-Hant / en 字串、隱私清單
    BooksCompareTests/  # Swift Testing 單元測試
    Config/       # xcconfig、Info.plist、entitlements
packages/
  contracts/  # 兩端共用 TypeScript 型別 (BookOffer, SearchResponse, BookDetailResponse, ...)
```

### API

- **執行環境**：Cloudflare Workers（透過 Wrangler 部署，無框架，純 `fetch` handler）。
- **支援來源**：博客來（`books-com-tw`）、金石堂（`kingstone`）、城邦讀書花園（`cite`）、誠品線上（`eslite`）。
- **端點**：
  - `GET /` — 服務簡介
  - `GET /health` — 健康檢查
  - `GET /isbn/:id`、`GET /book/isbn/:id` — ISBN 查詢
  - `GET /search?q=<title>` — 書名搜尋（最多 100 字）
- **快取**：成功的查詢結果會寫入 Workers 預設快取（`s-maxage=1800`），回應透過 `x-bookscompare-cache: HIT|MISS` 表示來源；任一來源 `status === 'error'` 時不會快取。
- **測試**：使用 Node.js 內建 test runner 搭配 `tsx` 執行。

### Mobile

- **技術**：Swift 6、SwiftUI（需要時使用 UIKit / AVFoundation / WebKit），不使用 React Native。
- **最低版本**：iOS 17.0，僅支援 iPhone；使用 Xcode 27 建置。
- **導覽**：系統 `TabView`（iOS 26+ 為 Liquid Glass），每個分頁使用 `NavigationStack`；寬螢幕（例如展開的 iPhone Duo）會並排顯示搜尋欄與結果。
- **相機 / 條碼**：`AVCaptureMetadataOutput`（EAN-13、Code 128、Code 39）。
- **WebView**：`WKWebView`。
- **多語系**：`Localizable.strings`，繁體中文與英文，可在 App 內切換。
- **儲存 / 同步**：`UserDefaults` 與 iCloud key-value store，相容舊版 React Native App 的資料。
- **分析**：`posthog-ios`（Swift Package），需使用者同意。
- **測試**：Swift Testing（`xcodebuild test`）。
- **設定**：`apps/mobile/Config/App.xcconfig`；本機可在 `Config/Local.xcconfig` 覆寫（例如 `BOOKSCOMPARE_API_BASE_URL`）。

### Contracts

- 純 TypeScript 型別套件，沒有任何 runtime 相依。
- 主要匯出：`BOOK_SOURCES`、`BookSourceId`、`BookOffer`、`BookSummary`、`BookDetail`、`SourceState`、`SearchResponse`、`BookDetailResponse`、`ApiErrorResponse`。
- 錯誤代碼：`INVALID_ISBN | INVALID_QUERY | METHOD_NOT_ALLOWED | RATE_LIMITED | NOT_FOUND`。

## 開發

> **注意**：本段適用於想參與開發的人，只想使用好書價請直接[下載 App](#下載)。

### 環境需求

- Node.js 22 以上（請參考 `.nvmrc`）
- npm（本專案使用 npm workspaces，workspace 範圍為 `apps/*` 與 `packages/*`）
- Xcode 27 或以上（開發 iOS App 時需要）

### 安裝相依

```bash
npm install
```

### 本機開發

在一個終端機啟動 Cloudflare Worker：

```bash
npm run dev:api          # http://localhost:8787
```

用 Xcode 開啟並執行 iOS App（如要連到本機 API，先複製 `apps/mobile/Config/Local.xcconfig.example` 為 `Local.xcconfig` 並設定 `BOOKSCOMPARE_API_BASE_URL`）：

```bash
npm run open:mobile
```

或在終端機建置並於 iOS 模擬器啟動：

```bash
npm run ios:mobile
```

### 常用指令

```bash
npm run typecheck        # 全 workspace 型別檢查
npm run lint             # ESLint
npm run lint:fix         # ESLint 自動修正
npm run format           # Prettier
npm run test             # API 測試 (tsx --test)
npm run build:mobile     # 建置 iOS App (xcodebuild)
npm run test:mobile      # iOS 單元測試 (xcodebuild test)
npm run check:api        # Wrangler 部署 dry-run
npm run verify           # typecheck + lint + tests + worker check
npm run deploy:api       # 部署 API 到 Cloudflare Workers
```

## 開發守則

- TypeScript 套件皆啟用 strict mode；iOS App 使用 Swift 6。
- 共用的 API 回應型別一律放在 `packages/contracts`，避免在 app 之間重複定義。
- 來源 ID 必須對齊 `BOOK_SOURCES`（`books-com-tw`、`kingstone`、`cite`、`eslite`）。
- API 支援 `GET` 與 `HEAD`，其他方法一律回傳 `METHOD_NOT_ALLOWED`。
- 行動 App 以 iOS 為優先。

更多架構與貢獻細節請參考 [CLAUDE.md](./CLAUDE.md)。

## 貢獻

歡迎提交 issue 與 pull request。如果想提案新功能、回報問題或改善某個書店的擷取邏輯，請先到 [GitHub issues](https://github.com/andrewmmc/bookscompare/issues) 提供足夠的重現資訊。

## 作者

由 **Andrew Mok** 製作（[@andrewmmc](https://github.com/andrewmmc)）。

## 免責聲明

好書價是獨立的開源專案，與博客來、金石堂、城邦讀書花園、誠品線上等網路書店均無任何隸屬、合作或贊助關係。所有商標屬於其原始持有者，引用僅為描述用途。售價以各書店官方網站為準，App 僅彙整公開資料供讀者參考。

## 授權

[MIT License](./LICENSE.md)。
