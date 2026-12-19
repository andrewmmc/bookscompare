<p align="center">
  <img src="./assets/logo.png" alt="BooksCompare logo" width="128" />
</p>

<h1 align="center">BooksCompare</h1>

<p align="center">
  <strong>An iOS app for one-click price comparison across Taiwan's four major online bookstores.</strong>
</p>

<p align="center">
  Scan ISBN barcodes to compare prices, discounts, and eBook versions across Books.com.tw, Kingstone, Cite, and Eslite Online all at once, finding the best deal for your purchase.
</p>

<p align="center">
  <a href="./LICENSE.md">
    <img alt="License: MIT" src="https://img.shields.io/github/license/andrewmmc/bookscompare" />
  </a>
  <a href="https://bookscompare.mmc.dev">
    <img alt="Official Website" src="https://img.shields.io/badge/website-bookscompare.mmc.dev-0a7cff" />
  </a>
</p>

BooksCompare is a price comparison app built specifically for readers in Taiwan. No account registration required, no redirects to confusing ad pages—it does one thing: helps you find the cheapest copy across Books.com.tw, Kingstone, Eslite Online, and Cite.

The entire project is managed as a monorepo, containing the native iOS app (Swift / SwiftUI), a Cloudflare Workers API that provides price comparison results, and the shared TypeScript API contracts.

## Why BooksCompare

- **Compare four major bookstores at once** — No need to open four separate pages to check prices; see physical and eBook versions in seconds.
- **ISBN barcode scanning** — See a book you like on a shelf? Open the camera, scan the barcode, and instantly check the latest prices across all platforms.
- **Traditional Chinese & Taiwan-first** — The interface, data sources, and pricing are tailored for readers in Taiwan, with all amounts displayed in New Taiwan Dollars (TWD).
- **Privacy-first** — No registration required, no collection of personally identifiable information. Only anonymous analytics are used to improve the experience.

## Preview

Screenshots of the actual app to give you a quick look at BooksCompare before downloading.

<table>
  <tr>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-1.png" alt="BooksCompare home screen: Scanning ISBN barcode" />
      <p>
        <strong>Instant price comparison via barcode scan</strong><br />
        Open the camera to scan a book's ISBN barcode and instantly get prices from all platforms.
      </p>
    </td>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-2.png" alt="BooksCompare search results: Price comparison across four bookstores" />
      <p>
        <strong>Prices across four platforms at a glance</strong><br />
        Lists both physical and eBook versions simultaneously, clearly showing original prices, discounts, and final prices.
      </p>
    </td>
    <td width="33%" valign="top">
      <img src="./assets/screenshot-3.png" alt="BooksCompare about page and version info" />
      <p>
        <strong>Clean and focused on comparison</strong><br />
        A minimalist about page with links to terms, privacy policy, and feedback.
      </p>
    </td>
  </tr>
</table>

## Download

**[Download BooksCompare on the App Store](https://apps.apple.com/tw/app/%E5%A5%BD%E6%9B%B8%E5%83%B9-bookscompare/id1398410339)**

- Compatible with iPhones running iOS 17 and above
- iPad version is planned
- Free for a limited time, with all features included and lifetime updates

For more details and FAQs, visit **[bookscompare.mmc.dev](https://bookscompare.mmc.dev)**.

## Key Features

- **Compare prices across four major bookstores** — Simultaneously searches Books.com.tw, Kingstone, Cite, and Eslite Online.
- **ISBN barcode scanning** — Built-in camera scanner eliminates manual entry of long numbers.
- **eBook version display** — Shows both physical and eBook formats simultaneously, marked with an "eBook" badge.
- **Native purchase redirect** — Find a price you like? Directly jump to the bookstore's original page within the app to complete your purchase.
- **Traditional Chinese interface** — Automatically switches between Traditional Chinese and English based on system language.
- **Dark mode** — Adapts to your system theme.

## Technical Overview

The BooksCompare codebase uses a monorepo structure:

```txt
apps/
  api/        # Cloudflare Worker (Wrangler), handles scraping and comparison API
    src/
      lib/        # ISBN, HTML, fetch, response, log, etc. helpers
      providers/  # Query providers and registry for each bookstore
      services/   # Service layer for ISBN/title queries, handles fan-out
      sources/    # Scrapers and source adapters for each bookstore
      index.ts
  mobile/     # Native iOS app (Swift, SwiftUI)
    BooksCompare/
      App/          # App entry, app-wide state, router, tabs, deep links
      Core/         # ISBN, API contracts (Swift mirror of packages/contracts), API client
      Storage/      # Preferences, history, favourites, iCloud sync, AsyncStorage migration
      Features/     # Home/search, results, scanner, history, favourites, about/settings, web pages
      Components/   # Shared SwiftUI views
      Localization/ # Runtime language switching
      Resources/    # Assets, zh-Hant / en strings, privacy manifest
    BooksCompareTests/  # Swift Testing unit tests
    Config/       # xcconfig, Info.plist, entitlements
packages/
  contracts/  # Shared TypeScript types for both ends (BookOffer, SearchResponse, BookDetailResponse, ...)
```

### API

- **Runtime**: Cloudflare Workers (deployed via Wrangler, no framework, pure `fetch` handler).
- **Supported sources**: Books.com.tw (`books-com-tw`), Kingstone (`kingstone`), Cite (`cite`), Eslite Online (`eslite`).
- **Endpoints**:
  - `GET /` — Service info
  - `GET /health` — Health check
  - `GET /isbn/:id`, `GET /book/isbn/:id` — ISBN lookup
  - `GET /search?q=<title>` — Title search (max 100 characters)
- **Caching**: Successful query results are written to the default Workers cache (`s-maxage=1800`). Responses indicate the cache source via `x-bookscompare-cache: HIT|MISS`; caching is skipped if any source has `status === 'error'`.
- **Testing**: Runs using Node.js's built-in test runner with `tsx`.

### Mobile

- **Stack**: Swift 6, SwiftUI (UIKit / AVFoundation / WebKit where needed); no React Native.
- **Minimum iOS**: 17.0, iPhone only. Built with Xcode 27.
- **Navigation**: System `TabView` (Liquid Glass on iOS 26+) with a `NavigationStack` per tab; on wide windows (such as an open iPhone Duo) the search form and result sit side by side.
- **Camera / Barcode**: `AVCaptureMetadataOutput` (EAN-13, Code 128, Code 39).
- **WebView**: `WKWebView`.
- **Localization**: `Localizable.strings` in Traditional Chinese and English, switchable in the app.
- **Storage / Sync**: `UserDefaults` plus iCloud key-value store, compatible with data from the previous React Native app.
- **Analytics**: `posthog-ios` (Swift Package), opt-in.
- **Testing**: Swift Testing (`xcodebuild test`).
- **Configuration**: `apps/mobile/Config/App.xcconfig`; override locally in `Config/Local.xcconfig` (for example `BOOKSCOMPARE_API_BASE_URL`).

### Contracts

- Pure TypeScript type package with zero runtime dependencies.
- Main exports: `BOOK_SOURCES`, `BookSourceId`, `BookOffer`, `BookSummary`, `BookDetail`, `SourceState`, `SearchResponse`, `BookDetailResponse`, `ApiErrorResponse`.
- Error codes: `INVALID_ISBN | INVALID_QUERY | METHOD_NOT_ALLOWED | RATE_LIMITED | NOT_FOUND`.

## Development

> **Note**: This section is for those who want to contribute to development. If you just want to use BooksCompare, please [download the app](#download) directly.

### Prerequisites

- Node.js 22 or above (see `.nvmrc`)
- npm (this project uses npm workspaces, scoped to `apps/*` and `packages/*`)
- Xcode 27 or later (for the iOS app)

### Install Dependencies

```bash
npm install
```

### Local Development

Start the Cloudflare Worker in one terminal:

```bash
npm run dev:api          # http://localhost:8787
```

Open the iOS app in Xcode and run it (to use the local API, copy `apps/mobile/Config/Local.xcconfig.example` to `Local.xcconfig` and set `BOOKSCOMPARE_API_BASE_URL`):

```bash
npm run open:mobile
```

Or build and launch it on an iOS Simulator from the terminal:

```bash
npm run ios:mobile
```

### Common Commands

```bash
npm run typecheck        # Typecheck all workspaces
npm run lint             # ESLint
npm run lint:fix         # ESLint auto-fix
npm run format           # Prettier
npm run test             # API tests (tsx --test)
npm run build:mobile     # Build the iOS app (xcodebuild)
npm run test:mobile      # iOS unit tests (xcodebuild test)
npm run check:api        # Wrangler deploy dry-run
npm run verify           # typecheck + lint + tests + worker check
npm run deploy:api       # Deploy API to Cloudflare Workers
```

## Development Guidelines

- TypeScript packages use strict mode; the iOS app uses Swift 6.
- Shared API response types are always placed in `packages/contracts` to avoid duplicate definitions across apps.
- Source IDs must align with `BOOK_SOURCES` (`books-com-tw`, `kingstone`, `cite`, `eslite`).
- The API supports `GET` and `HEAD`; all other methods return `METHOD_NOT_ALLOWED`.
- The mobile app prioritizes iOS.

For more architecture and contribution details, refer to [CLAUDE.md](./CLAUDE.md).

## Contributing

Contributions via issues and pull requests are welcome. If you want to propose a new feature, report a bug, or improve the scraping logic for a specific bookstore, please start by providing sufficient reproduction details in [GitHub issues](https://github.com/andrewmmc/bookscompare/issues).

## Author

Made by **Andrew Mok** ([@andrewmmc](https://github.com/andrewmmc)).

## Disclaimer

BooksCompare is an independent open-source project and has no affiliation, partnership, or sponsorship with any online bookstores including Books.com.tw, Kingstone, Cite, or Eslite Online. All trademarks belong to their respective owners and are used here solely for descriptive purposes. Prices are subject to the official websites of each bookstore; the app only aggregates publicly available data for reference.

## License

[MIT License](./LICENSE.md).
