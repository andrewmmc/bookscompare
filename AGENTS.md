# AGENTS.md

This file provides context and guidance for AI assistants working in this repository. `CLAUDE.md` is a symlink to this file so agent guidance has one source of truth.

## Project Overview

**BooksCompare** is an npm monorepo for a book price comparison app targeting Taiwan bookstores with:

- `apps/api` — Cloudflare Workers backend (Wrangler, no framework)
- `apps/mobile` — Expo SDK 58 React Native mobile app (iOS-first)
- `packages/contracts` — Shared API response contracts (TypeScript types)

## Monorepo Tooling

- **Package manager**: `npm` with workspaces (`apps/*`, `packages/*`)
- **Node**: `>=22` (see `.nvmrc`)
- **Linter**: ESLint (config at `eslint.config.mjs`)
- **Formatter**: Prettier (config at `.prettierrc.json`)
- **Git hooks**: Lefthook runs Prettier + ESLint on pre-commit and typecheck on pre-push

## Common Commands

```bash
# Install dependencies
npm install

# Development
npm run dev:api          # Start Cloudflare Worker locally (port 8787)
npm run dev:mobile       # Start Expo dev server (expo start --clear)

# Type checking
npm run typecheck         # All packages
npm run typecheck -w @bookscompare/api
npm run typecheck -w @bookscompare/mobile
npm run typecheck -w @bookscompare/contracts

# Linting & formatting
npm run lint
npm run lint:fix
npm run format
npm run format:check

# Testing
npm run test             # API tests
npm run test:mobile      # Mobile Jest tests
npm run test -w @bookscompare/api
npm run test -w @bookscompare/mobile -- -- HomeScreen.test.tsx SearchResultScreen.test.tsx

# Full verify pipeline
npm run verify           # typecheck + lint + test + test:mobile + check:api

# Focused audits and assets
npm run audit:privacy
npm run validate:appstore-images
./scripts/generate-appstore-previews.sh

# API deployment
npm run check:api        # Dry-run Wrangler deploy
npm run deploy:api       # Deploy to Cloudflare Workers

# Mobile native
npm run ios:mobile       # expo run:ios
npm run android:mobile   # expo run:android
```

## Project Map

Use this map to avoid rediscovering common ownership paths.

### Mobile app (`apps/mobile`)

- App entry: `expo-router/entry`; root layout (providers, startup gate) in `src/App.tsx`, re-exported by `src/app/_layout.tsx`
- Routes: `src/app/` — `(home)/` (the `/` tab), `favourites/`, `about/`. Each route file wraps a screen from `src/screens/` with `routeScreen()`
- Home/search flow: `src/screens/home/`
- Barcode scanning: `src/screens/home/BarcodeScannerScreen.tsx`
- Search results and ISBN/title branching: `src/screens/home/SearchResultScreen.tsx`
- Navigation (NativeTabs in `RootNavigator.tsx`, per-tab `Stack` options, params, `routeScreen`): `src/navigation/`
- Feature flags: `src/config/featureFlags.ts`
- API client/hooks: `src/api/`
- Localization strings: `src/i18n/`
- Analytics: `src/analytics/`
- Theme tokens: `src/theme/`
- Adaptive layout (iPhone Duo fold, side rail, regular width): `src/layout/`
- Test utilities: `src/test/test-utils.tsx`, window sizes in `src/test/windowSize.ts`

Useful focused checks:

```bash
npm run typecheck -w @bookscompare/mobile
npm run test -w @bookscompare/mobile -- -- HomeScreen.test.tsx SearchResultScreen.test.tsx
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
- iPhone Duo: capture raw inputs from an iPhone Duo simulator with `./scripts/capture-duo-screenshot.sh inner|outer N` (clean 9:41 status bar; saves to `assets/iphone-duo-inner|outer/`; rejects a display that is off), then `./scripts/generate-appstore-previews.sh --device duo-inner|duo-outer` (outputs `appstore-previews/iphone-duo-inner|outer/`). Sizes: inner 2853x2007 / 2007x2853, outer 1398x2034 / 2034x1398. The simulator's displays already have these sizes. Opening or closing the device needs the Simulator window; deep links (`bookscompare:///?title=...`, `&pageTitle=...&pageUrl=...`, `bookscompare:///about`) set app state without taps. Fastlane skips screenshots, so upload Duo sets in App Store Connect.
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
- Caching: successful lookups are stored in the Workers default cache with `cache-control: public, max-age=0, s-maxage=1800`; responses set `x-bookscompare-cache: HIT|MISS`. Responses with any source `status === 'error'` are not cached.
- Source adapters live in `src/sources/`; per-source providers live in `src/providers/`; service-level fan-out lives in `src/services/`.
- Supported sources: 博客來 (`books-com-tw`), 金石堂 (`kingstone`), 城邦讀書花園 (`cite`), 誠品線上 (`eslite`).

### Mobile (`apps/mobile`)

- Framework: **Expo SDK 58** / React Native 0.88 / React 19.3 (New Architecture)
- Navigation: **Expo Router** with `NativeTabs` (system tab bar: Liquid Glass on iOS 26+, side rail on iPhone Duo) and a native `Stack` per tab. Import navigation APIs and types from `expo-router` (it bundles its own React Navigation); do not add `@react-navigation/*` packages, and do not build JS tab bars or headers. Screens keep `navigation`/`route` props via `routeScreen()`; stack route names match the files in `src/app/` (each tab's first screen is `index`).
- Data fetching: TanStack React Query
- UI: React Native Paper + `@expo/vector-icons` + `@expo/react-native-action-sheet`
- Camera/barcode: `expo-camera`
- Web views: `react-native-webview`
- Localization: `expo-localization` (zh-TW / en strings under `src/i18n/`)
- Analytics: `posthog-react-native`, initialized in `App.tsx` via `src/analytics/`
- Tests: Jest + jest-expo + `@testing-library/react-native`
- Env: reads `apps/mobile/.env`; `EXPO_PUBLIC_API_BASE_URL` points at the API (defaults to `http://localhost:8787`)
- iOS-first; Android scaffolding is present but not the priority
- iOS 27: `ios/` is generated by prebuild (gitignored). SDK 58 adopts the UIScene life cycle by default; `expo-build-properties` sets a 17.0 deployment target; EAS profiles pin an Xcode 27.1 image in `eas.json`. Do not add `UIRequiresFullScreen`.
- iPhone Duo / wide windows: `ReservedRegionsProvider` (`react-native-reserved-regions`) wraps the app in `App.tsx`. Screens get horizontal padding from `useReadablePadding()` (safe area + side rail + fold) and lists use `AdaptiveList` (one column, or two columns split at the fold/center) instead of fixed `paddingHorizontal` or raw `FlatList`. Full-bleed native views (web views, camera previews) use `usePaneMargins()` to stay beside an active fold. Jest mocks reserved regions to `[]` and resets the window to a phone size after each test; use `setTestWindowSize`, `setTestFold` (`src/test/reservedRegions.ts`) and the `safeAreaInsets` render option to test wide, folded or rail layouts. Never add a fixed tab bar height: scroll views use `contentInsetAdjustmentBehavior="automatic"` (NativeTabs insets them on iOS and pads Android tab content), and non-scrolling views such as snackbars or web views use `useBottomBarInset()`. Use `renderRouter` from `expo-router/testing-library` (see `src/App.test.tsx`) to test routing.
- Two-pane home (iPhone Duo open): when `useSplitPaneLayouts()` returns layouts, `HomeScreen` renders the search form and the result for its `index` route params side by side with `SplitPanes` (placeholder until a search), and searches, History and the scanner set those params instead of pushing `SearchResult`. Inside a pane, `useAdaptiveLayout`/`useReadablePadding` are pane-relative; use `useWindowLayout`/`useSplitPaneLayouts` for window-level decisions. While split, the stack header is hidden and each pane shows a `PaneHeader` (history button on the left; the result's `headerRight` actions in `SearchResultPane`). Opening a store from the split result sets flat `pageTitle`/`pageUrl` index params: the result moves to the left pane and the page shows on the right, all in the index screen. `SplitPane` slots keep keys stable so the result moves without remounting (no refetch or scroll reset). Expo Router params must stay flat strings. Do not change `RootNavigator` tab placement for the Duo.

### Contracts (`packages/contracts`)

- Pure TypeScript types shared between API and mobile (no runtime deps)
- Key exports include `BOOK_SOURCES`, `BookSourceId`, `BookOffer`, `BookSummary`, `BookDetail`, `SourceState`, `SearchResponse`, `BookDetailResponse`, and `ApiErrorResponse`
- Error codes: `INVALID_ISBN | INVALID_QUERY | METHOD_NOT_ALLOWED | NOT_FOUND`

## Key Conventions

- All packages use TypeScript; strict mode is expected.
- Shared types always go in `packages/contracts`, not duplicated across apps.
- Source IDs must match `BOOK_SOURCES` in the contracts package.
- `EXPO_PUBLIC_API_BASE_URL` points the mobile app at a local or deployed API.
- Only `GET` is supported by the API; non-GET requests return `METHOD_NOT_ALLOWED`.
- API changes must remain backward-compatible with previously released mobile versions whenever possible. Do not remove fields, rename fields, or change response shapes/semantics in a way that could break older mobile clients. If a breaking API change is truly needed, warn the user and get explicit confirmation before continuing.

## Verification Tiers

Prefer the narrowest check that meaningfully validates the change:

- **Docs/content only**: inspect `git diff`; no typecheck unless code changed.
- **Root scripts/config**: run the affected script/command plus `npm run format:check` when formatting may be affected.
- **API-only change**: run `npm run typecheck -w @bookscompare/api` and `npm run test -w @bookscompare/api`.
- **Mobile localized change**: run `npm run typecheck -w @bookscompare/mobile` and the nearest focused Jest test(s).
- **Shared contracts/navigation/cross-package change**: run `npm run typecheck` plus relevant API/mobile tests.
- **Before push**: Lefthook runs Prettier/ESLint on commit and typecheck on push; avoid duplicating the full pipeline unless the change is broad or a focused check failed earlier.

## Services

| Service                 | Command              | Port | Notes                                                                                  |
| ----------------------- | -------------------- | ---- | -------------------------------------------------------------------------------------- |
| API (Cloudflare Worker) | `npm run dev:api`    | 8787 | Stateless; no DB or external secrets needed locally. Wrangler simulates rate-limiting. |
| Mobile (Expo)           | `npm run dev:mobile` | 8081 | Requires iOS Simulator or physical device; not runnable headlessly in Cloud Agent VMs. |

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
- Mobile simulators/emulators are not available in headless cloud VMs. Mobile Jest tests run headlessly.
- `apps/mobile/.env` must exist before running mobile commands; copy from `apps/mobile/.env.example` if needed.
- Editing Traditional Chinese text can fail if a patch relies on brittle exact multi-byte matches. Prefer smaller hunks with nearby ASCII anchors or inspect bytes/line content before retrying.
- App Store preview PNGs with alpha channels are rejected. Use `npm run validate:appstore-images` after regenerating previews.
- Node.js >=22 is required (see `.nvmrc`).
- Bookstore scrapers break when stores change markup or bot rules. To debug, compare `/isbn/9789861755267` on `npm run dev:api` with production, then run the `parse*SearchResults` functions on saved live pages. Store sites (Cloudflare WAF, Cite 429s, Books.com.tw managed challenges) block plain `curl`/Node and rate-limit repeated probes, so space requests and fetch through workerd (`wrangler dev`) rather than Node. Production Workers can still be blocked when local runs pass.
