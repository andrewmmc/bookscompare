# AGENTS.md

This file provides context and guidance for AI assistants working in this repository. `CLAUDE.md` is a symlink to this file so agent guidance has one source of truth.

## Project Overview

**BooksCompare** is an npm monorepo for a book price comparison app targeting Taiwan bookstores with:

- `apps/api` — Cloudflare Workers backend (Wrangler, no framework)
- `apps/mobile` — Native iOS app (Swift 6, SwiftUI, Xcode project; no React Native)
- `packages/contracts` — Shared API response contracts (TypeScript types)

## Monorepo Tooling

- **Package manager**: `npm` with workspaces (`apps/*`, `packages/*`)
- **Node**: `>=22` (see `.nvmrc`)
- **Linter**: ESLint (config at `eslint.config.mjs`)
- **Formatter**: Prettier (config at `.prettierrc.json`)
- **Git hooks**: Lefthook runs Prettier + ESLint (and the mobile version check) on pre-commit and typecheck on pre-push
- **iOS**: Xcode 27+; the mobile workspace's npm scripts wrap `apps/mobile/scripts/xcodebuild.sh`

## Common Commands

```bash
# Install dependencies
npm install

# Development
npm run dev:api          # Start Cloudflare Worker locally (port 8787)
npm run open:mobile      # Open apps/mobile/BooksCompare.xcodeproj in Xcode
npm run ios:mobile       # Build, install and launch the iOS app on a simulator

# Type checking (TypeScript packages)
npm run typecheck         # All packages
npm run typecheck -w @bookscompare/api
npm run typecheck -w @bookscompare/contracts

# Linting & formatting
npm run lint
npm run lint:fix
npm run format
npm run format:check

# Testing
npm run test             # API tests
npm run build:mobile     # Build the iOS app for the simulator (xcodebuild)
npm run test:mobile      # iOS unit tests (xcodebuild test on a simulator)
npm run test -w @bookscompare/api
SIMULATOR_NAME="iPhone 18 Pro" npm run test:mobile
apps/mobile/scripts/xcodebuild.sh test -only-testing:BooksCompareTests/ICloudSyncTests

# Full verify pipeline
npm run verify           # typecheck + lint + test + test:mobile + check:api

# Focused audits and assets
npm run audit:privacy
npm run validate:appstore-images
./scripts/generate-appstore-previews.sh

# API deployment
npm run check:api        # Dry-run Wrangler deploy
npm run deploy:api       # Deploy to Cloudflare Workers

# Mobile release: Xcode Cloud builds v* tags for TestFlight (apps/mobile/README.md)
cd apps/mobile && bundle exec fastlane ios beta   # Fallback TestFlight build
```

## Project Map

Use this map to avoid rediscovering common ownership paths.

### Mobile app (`apps/mobile`)

- Xcode project: `BooksCompare.xcodeproj` uses synchronized folders, so new files under `BooksCompare/` or `BooksCompareTests/` are part of the targets without editing `project.pbxproj`
- App entry and app-wide state: `BooksCompare/App/` (`BooksCompareApp.swift`, `AppModel.swift`, `Router.swift`, `RootView.swift`, `RouteDestinations.swift`)
- Home/search flow: `BooksCompare/Features/Home/` (form, two-pane home, results + `SearchResultModel`, scanner, history)
- Favourites: `BooksCompare/Features/Favourites/`; About, Settings and preference screens: `BooksCompare/Features/About/`
- In-app web pages (WKWebView and its navigation policy): `BooksCompare/Features/Web/WebPageView.swift`
- API models (Swift mirror of `packages/contracts`), ISBN helpers, API client, result filtering/sorting: `BooksCompare/Core/`
- Storage, iCloud sync and AsyncStorage migration: `BooksCompare/Storage/`
- Analytics (PostHog): `BooksCompare/Analytics/Analytics.swift`
- Localization: `BooksCompare/Localization/Localizer.swift`, strings in `BooksCompare/Resources/{en,zh-Hant}.lproj/Localizable.strings`
- Theme (brand colors, spacing): `BooksCompare/Theme/Theme.swift`; shared views: `BooksCompare/Components/`
- Build configuration: `Config/` (`App.xcconfig`, `Version.xcconfig`, gitignored `Local.xcconfig`, `Info.plist`, entitlements)
- Unit tests (Swift Testing): `BooksCompareTests/`
- Xcode Cloud scripts: `ci_scripts/` (`ci_pre_xcodebuild.sh` checks the version and writes `Local.xcconfig`; `ci_post_xcodebuild.sh` writes TestFlight notes). Both exit early unless `CI_XCODE_CLOUD=TRUE`. The workflow itself is configured in App Store Connect.

Useful focused checks:

```bash
npm run build:mobile
npm run test:mobile
```

### API (`apps/api`)

- Worker entry/router: `src/index.ts`
- Response helpers: `src/lib/responses.ts`
- ISBN helpers: `src/lib/isbn.ts`
- Provider registry: `src/providers/registry.ts`
- Provider implementations: `src/providers/`
- Source adapters/scrapers: `src/sources/`
- Fan-out services: `src/services/`
- Tests: `test/*.test.ts`

Useful focused checks:

```bash
npm run typecheck -w @bookscompare/api
npm run test -w @bookscompare/api
```

### Shared contracts (`packages/contracts`)

- Public API types and source IDs: `src/index.ts`
- Put shared API response/request types here instead of duplicating them in apps.

Useful focused check:

```bash
npm run typecheck -w @bookscompare/contracts
```

### App Store preview assets

- Generator: `scripts/generate-appstore-previews.sh`
- Raw screenshots input: `assets/screenshot-*.png`
- Generated output: `appstore-previews/preview-*.png`
- iPhone Duo: capture raw inputs from an iPhone Duo simulator with `./scripts/capture-duo-screenshot.sh inner|outer N` (clean 9:41 status bar; saves to `assets/iphone-duo-inner|outer/`; rejects a display that is off), then `./scripts/generate-appstore-previews.sh --device duo-inner|duo-outer` (outputs `appstore-previews/iphone-duo-inner|outer/`). Sizes: inner 2853x2007 / 2007x2853, outer 1398x2034 / 2034x1398. The simulator's displays already have these sizes. Opening or closing the device needs the Simulator window; deep links (`bookscompare:///?title=...`, `&pageTitle=...&pageUrl=...` where `pageUrl` must be an https bookstore page, `bookscompare:///about`) set app state without taps; in Debug builds `xcrun simctl launch <device> com.andrewmmc.BookPriceApp -openURL '<link>'` skips the system's open-link prompt. Fastlane skips screenshots, so upload Duo sets in App Store Connect.
- App Store PNGs must be RGB with no alpha channel. The generator intentionally uses `-alpha remove -alpha off -define png:color-type=2`.

Useful checks:

```bash
./scripts/generate-appstore-previews.sh
./scripts/generate-appstore-previews.sh --device duo-inner
./scripts/generate-appstore-previews.sh --device duo-outer
npm run validate:appstore-images
```

### Release and privacy scripts

- Release notes validation: `scripts/validate-release-notes.sh`
- Privacy audit: `scripts/audit-privacy.sh`

## Architecture Notes

### API (`apps/api`)

- Runtime: **Cloudflare Workers** via Wrangler (no Hono/framework; plain `fetch` handler in `src/index.ts`)
- Language: TypeScript (ESM)
- Tests: Node.js native test runner via `tsx` (`test/*.test.ts`)
- Endpoints:
  - `GET /` — service banner
  - `GET /health` — health check
  - `GET /isbn/:id` and `GET /book/isbn/:id` — ISBN lookup (validates ISBN-10 / ISBN-13)
  - `GET /search?q=<title>` — title search (max 100 chars)
  - `GET /book/by-title?title=&author=` — non-ISBN detail lookup API used by backend clients if needed
  - `HEAD` on a lookup route only reports whether the result is cached (`HIT`, or `204` with `MISS`) and never runs a lookup.
- Rate limiting: on a cache miss, lookups are limited per client IP and route by the `LOOKUP_RATE_LIMITER` binding (30 per minute); over the limit returns `429` `RATE_LIMITED` with `retry-after`.
- Caching: successful lookups are stored in the Workers default cache with `cache-control: public, max-age=0, s-maxage=1800`; responses set `x-bookscompare-cache: HIT|MISS`. Responses with any source `status === 'error'` are not cached.
- Source adapters live in `src/sources/`; per-source providers live in `src/providers/`; service-level fan-out lives in `src/services/`.
- Store requests go through `fetchHtml` / `fetchJson` (`src/lib/fetch-html.ts`). A provider's `timeoutMs` covers all retries and must stay well below the app's 15 s request timeout; 429s are not retried. Request header defaults (user agents, `accept-language`) live in `src/lib/http-defaults.ts`.
- One bad listing must not fail a response: parsers log and skip rows they can't parse (a store fails only when no row parses), optional fields such as `publicationDate` are omitted when missing or invalid, and the fan-out drops offers that fail `isBookOffer`.
- Supported sources: 博客來 (`books-com-tw`), 金石堂 (`kingstone`), 城邦讀書花園 (`cite`), 誠品線上 (`eslite`).

### Mobile (`apps/mobile`)

- Native iOS app: Swift 6 (default MainActor isolation, approachable concurrency), SwiftUI, iOS 17.0+, iPhone only (`TARGETED_DEVICE_FAMILY = 1`), portrait. Do not reintroduce React Native/Expo.
- Bundle ID `com.andrewmmc.BookPriceApp`, iCloud container `iCloud.com.andrewmmc.BookPriceApp`, URL scheme `bookscompare`. These match the former RN app and must not change.
- Navigation: system `TabView` (Liquid Glass on iOS 26+, side rail on iPhone Duo) with a `NavigationStack` per tab driven by `Router` paths of `Route` values. Push screens by appending a `Route`; add new destinations in `RouteDestinations.swift`. Do not build custom tab bars or navigation bars.
- State: `AppModel` (`@Observable`, in the environment) owns preferences, history and favourites. Every mutation saves to `LocalStore` (UserDefaults, JSON string values under the RN AsyncStorage keys) and then syncs through `ICloudSync` (NSUbiquitousKeyValueStore). Keep the JSON shapes and keys compatible with the RN app (`bookscompare:*:v1`, iCloud `{ schemaVersion, updatedAt, value, deleted }` payloads with millisecond timestamps).
- `LegacyStorageMigration` copies the RN app's AsyncStorage (`Application Support/<bundle id>/RCTAsyncLocalStorage_V1`) into UserDefaults once on first launch.
- API: `APIClient` (URLSession, 15 s timeout, `Accept-Language` from the app language). Decoding drops offers, title-search books and sources it can't decode (such as a store added later) or that fail `isValid` (same rules as the TypeScript validators in `packages/contracts`), and the rest of the response must pass `isValid`; when the contracts change, update `Core/Contracts.swift` and `ContractsTests`.
- Localization: call `L("<namespace>.<key>")` / `LPlural`, never `NSLocalizedString`, so the in-app language preference applies. Add every key to both `en.lproj` and `zh-Hant.lproj` `Localizable.strings` (a test checks they match). Format arguments are `%@` strings.
- Theme: brand colors in `Theme`; structural colors use system colors. Orange is the app-wide tint: `Assets.xcassets/AccentColor` (the global accent color, matching `Theme.accent`) and `RootView`'s `.tint(Theme.accent)` color the tab bar, bar and back buttons, toggles, checkmarks, spinners, alerts and menus. Use `.tint(.primary)` for toolbar icons that should stay neutral. Inside buttons, use `Color.primary` / `Color.secondary` rather than `.primary` / `.secondary`, which resolve against the button's tint. Apply `Theme.accent` explicitly to brand elements (primary buttons, prices, badges, active-state icons); use `ContentUnavailableView` (via `EmptyStateView`) and system `ProgressView` rather than custom variants. `WindowAppearance` applies the light/dark preference to all windows.
- Wide windows (open iPhone Duo, `horizontalSizeClass == .regular`): `HomeTab` shows the form and the result side by side (`SplitHome`), each pane in its own `NavigationStack` so both get native navigation bars (the leading one is bound to `homePath`). The tab rail's trailing inset reaches both stacks, so `SplitHome` ignores the trailing safe area for the leading pane; `NavigationSplitView` was tried and caps the sidebar at 320 pt and restyles its controls. Opening a store page moves the result to the leading pane. `Router.setHomeSplit` moves results between the stack and the panes when the window changes.
- Analytics: `Analytics.track(event, properties)` with the event names used before the rewrite. PostHog is set up only when `BOOKSCOMPARE_POSTHOG_KEY` is set and the user opted in.
- Build settings: `Config/App.xcconfig` (API URL, PostHog, team) and `Config/Version.xcconfig` (`MARKETING_VERSION`, which must equal `apps/mobile/package.json` `version`). In xcconfig, write `//` as `/$()/`.
- Tests: Swift Testing in `BooksCompareTests/`, hosted in the app, run with `npm run test:mobile`. Prefer testing logic in `Core/`, `Storage/` and `Router` with `InMemoryKeyValueStore` and `TestClock`.

### Contracts (`packages/contracts`)

- Pure TypeScript types shared between API and mobile (no runtime deps)
- Key exports include `BOOK_SOURCES`, `BookSourceId`, `BookOffer`, `BookSummary`, `BookDetail`, `SourceState`, `SearchResponse`, `BookDetailResponse`, and `ApiErrorResponse`
- Error codes: `INVALID_ISBN | INVALID_QUERY | METHOD_NOT_ALLOWED | RATE_LIMITED | NOT_FOUND`

## Key Conventions

- All packages use TypeScript; strict mode is expected.
- Shared types always go in `packages/contracts`, not duplicated across apps.
- Source IDs must match `BOOK_SOURCES` in the contracts package.
- `BOOKSCOMPARE_API_BASE_URL` (xcconfig) points the iOS app at a local or deployed API.
- The API supports `GET` and `HEAD`; other methods return `405` `METHOD_NOT_ALLOWED`.
- API changes must remain backward-compatible with previously released mobile versions whenever possible. Do not remove fields, rename fields, or change response shapes/semantics in a way that could break older mobile clients. If a breaking API change is truly needed, warn the user and get explicit confirmation before continuing.

## Verification Tiers

Prefer the narrowest check that meaningfully validates the change:

- **Docs/content only**: inspect `git diff`; no typecheck unless code changed.
- **Root scripts/config**: run the affected script/command plus `npm run format:check` when formatting may be affected.
- **API-only change**: run `npm run typecheck -w @bookscompare/api` and `npm run test -w @bookscompare/api`.
- **Mobile change**: run `npm run build:mobile` and `npm run test:mobile` (or `apps/mobile/scripts/xcodebuild.sh test -only-testing:BooksCompareTests/<Suite>`).
- **Shared contracts/navigation/cross-package change**: run `npm run typecheck` plus relevant API/mobile tests.
- **Before push**: Lefthook runs Prettier/ESLint on commit and typecheck on push; avoid duplicating the full pipeline unless the change is broad or a focused check failed earlier.

## Services

| Service                 | Command              | Port | Notes                                                                                  |
| ----------------------- | -------------------- | ---- | -------------------------------------------------------------------------------------- |
| API (Cloudflare Worker) | `npm run dev:api`    | 8787 | Stateless; no DB or external secrets needed locally. Wrangler simulates rate-limiting. |
| Mobile (iOS)            | `npm run ios:mobile` | —    | Requires macOS with Xcode and an iOS Simulator; not runnable in Linux Cloud Agent VMs. |

## Git Workflow Defaults

- All commits **must** follow [Conventional Commits](https://www.conventionalcommits.org/) format: `<type>(<scope>): <description>`. Common types: `feat`, `fix`, `chore`, `ci`, `docs`, `refactor`, `test`, `style`, `perf`.
- After completing non-exploratory changes that modify files, always push the current branch after committing. Skip push only if the user explicitly says not to push or the task was exploratory/aborted.
- For exploratory/read-only tasks, do not commit unless files were intentionally changed.
- Before staging, inspect `git status --short` and the relevant diff; never stage secrets, `.env` files, or unrelated user changes.
- Batch read-only git context when possible:

```bash
{
  echo "## status"; git status --short
  echo "## diff stat"; git diff --stat
  echo "## branch"; git branch --show-current
  echo "## recent"; git log --oneline -5
}
```

## Known Productivity Gotchas

- `npm install` may exit non-zero on first run because `lefthook install` conflicts with existing hook paths. Use `npm install --ignore-scripts` if a clean install exit code is required, then run build-related postinstall scripts separately if required (for example, `npx esbuild --version` or `npx wrangler --version` to trigger lazy native installs).
- The iOS app needs macOS + Xcode; it cannot be built or tested in Linux VMs.
- `simctl openurl` shows a system confirmation prompt; use the Debug `-openURL` launch argument instead when automating.
- Opening or closing the iPhone Duo simulator needs the Simulator window (no `simctl` command).
- Editing Traditional Chinese text can fail if a patch relies on brittle exact multi-byte matches. Prefer smaller hunks with nearby ASCII anchors or inspect bytes/line content before retrying.
- App Store preview PNGs with alpha channels are rejected. Use `npm run validate:appstore-images` after regenerating previews.
- Node.js >=22 is required (see `.nvmrc`).
- Bookstore scrapers break when stores change markup or bot rules. To debug, compare `/isbn/9789861755267` on `npm run dev:api` with production, then run the `parse*SearchResults` functions on saved live pages. Store sites (Cloudflare WAF, Cite 429s, Books.com.tw managed challenges) block plain `curl`/Node and rate-limit repeated probes, so space requests and fetch through workerd (`wrangler dev`) rather than Node. Production Workers can still be blocked when local runs pass.
