# BooksCompare iOS

The native iOS app: Swift 6 and SwiftUI, iOS 17+, iPhone only. It replaced the former Expo /
React Native app and keeps its bundle ID, iCloud container, URL scheme and stored data.

## Features

- ISBN search by typing or by scanning the barcode (AVFoundation)
- Title search
- Results from the BooksCompare API, filtered and sorted by the user's bookstore and book-type preferences
- Bookstore pages in an in-app `WKWebView` or the browser
- Search history and favourites with swipe to delete, shake to undo (system-style alert), and sorting
- iCloud key-value sync of preferences, history and favourites (payloads compatible with the RN app)
- Traditional Chinese and English, switchable in the app; light, dark or system appearance
- Two-pane search on wide windows (such as an open iPhone Duo)
- Optional PostHog analytics, off unless a key is configured and the user opts in

## Layout

```text
BooksCompare.xcodeproj   # Synchronized folders: new files in BooksCompare/ are picked up automatically
BooksCompare/
  App/            # @main app, AppModel (state + persistence), Router, tabs, deep links
  Core/           # ISBN, API contracts + validation (mirror of packages/contracts), API client, result logic
  Storage/        # Preferences, history, favourites, iCloud sync, AsyncStorage migration
  Features/       # Home (form, results, scanner, history), Favourites, About (settings), Web
  Components/     # Shared views (empty state, loading, price tag, toast, pane header, …)
  Localization/   # Localizer: runtime language switching, `L("namespace.key")`
  Theme/          # Brand colors, spacing, window appearance
  Resources/      # Assets, en / zh-Hant Localizable.strings + InfoPlist.strings, PrivacyInfo.xcprivacy
BooksCompareTests/ # Swift Testing unit tests
Config/           # App.xcconfig, Version.xcconfig, Local.xcconfig.example, Info.plist, entitlements
ci_scripts/       # Xcode Cloud build scripts (version check, Local.xcconfig, TestFlight notes)
fastlane/         # App Store metadata, fallback TestFlight builds
scripts/xcodebuild.sh
```

## Commands

From the repository root:

```bash
npm run open:mobile      # Open the project in Xcode
npm run build:mobile     # Build for the iOS Simulator
npm run test:mobile      # Run the unit tests on a simulator
npm run ios:mobile       # Build, install and launch on a simulator
```

Or from `apps/mobile/`: `./scripts/xcodebuild.sh build|test|run|check-version`. Set
`SIMULATOR_NAME="iPhone 18 Pro"` to pick a simulator.

## Configuration

Build settings live in `Config/App.xcconfig` and reach the app through `Config/Info.plist`:

| Setting                         | Purpose                                                   |
| ------------------------------- | --------------------------------------------------------- |
| `BOOKSCOMPARE_API_BASE_URL`     | API base URL (default `https://bookscompare-api.mmc.dev`) |
| `BOOKSCOMPARE_POSTHOG_KEY`      | PostHog project key; empty disables analytics             |
| `BOOKSCOMPARE_POSTHOG_HOST`     | PostHog host (default `https://us.i.posthog.com`)         |
| `BOOKSCOMPARE_DEVELOPMENT_TEAM` | Apple team for signing on a device                        |

Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored) to override them. In
xcconfig files `//` starts a comment, so write URLs as `http:/$()/localhost:8787`.

To use the local API (`npm run dev:api`), set `BOOKSCOMPARE_API_BASE_URL = http:/$()/localhost:8787`
(or your Mac's LAN IP on a device).

## Versions

`package.json` `version` and `Config/Version.xcconfig` `MARKETING_VERSION` must match;
`npm run bump` updates both, and CI checks them. Release builds set the build number
(`CURRENT_PROJECT_VERSION`): Xcode Cloud uses its own counter, fastlane the next TestFlight build.

## Deep links

`bookscompare:///?isbn=…`, `bookscompare:///?title=…` (optionally with `&pageTitle=…&pageUrl=…`),
`bookscompare:///history`, `bookscompare:///favourites` and `bookscompare:///about`. `pageUrl` must be an
https page on a bookstore site (books.com.tw, kingstone.com.tw, cite.com.tw or eslite.com, including
subdomains); other URLs are ignored.

In Debug builds, a launch argument opens a link without the system confirmation, which helps with
screenshots:

```bash
xcrun simctl launch booted com.andrewmmc.BookPriceApp -openURL 'bookscompare:///?isbn=9789861755267'
```

## Data compatibility with the React Native app

- On first launch the app copies the RN app's AsyncStorage values
  (`Application Support/<bundle id>/RCTAsyncLocalStorage_V1`) into `UserDefaults`, under the same keys.
- iCloud uses the same key-value store keys and `{ schemaVersion, updatedAt, value, deleted }`
  payloads, so devices on either version sync with each other.

## Releasing

1. `npm run bump` (creates the version commit and `v*` tag). The release notes in
   `fastlane/metadata/{en-US,zh-Hant}/release_notes.txt` are generic and ship unchanged; edit
   them before the bump only for version-specific notes.
2. Xcode Cloud builds the tag and uploads it to TestFlight (see below). The release notes become
   TestFlight's "What to Test" notes.
3. The **App Store Release Metadata** workflow (`fastlane ios release_appstore`) creates the App
   Store version and uploads release notes.

### Xcode Cloud

The workflow lives in App Store Connect, not in the repository. Set it up once in Xcode
(**Product › Xcode Cloud › Create Workflow**):

- **Start condition**: tag changes, tags beginning with `v`.
- **Environment**: the latest release Xcode; variables `BOOKSCOMPARE_DEVELOPMENT_TEAM`,
  `BOOKSCOMPARE_POSTHOG_KEY` (secret) and `BOOKSCOMPARE_POSTHOG_HOST`. Optional:
  `BOOKSCOMPARE_API_BASE_URL`.
- **Action**: Archive, iOS, distribution preparation **App Store Connect**.
- **Post-action**: TestFlight Internal Testing.
- **Build number** (App Store Connect › Xcode Cloud › Settings): start above the highest build
  number already uploaded.

`ci_scripts/ci_pre_xcodebuild.sh` checks the version, requires the `v<version>` tag and the team
for archives, and writes `Config/Local.xcconfig` from the variables. `ci_post_xcodebuild.sh` copies
`fastlane/metadata/<locale>/release_notes.txt` to `TestFlight/WhatToTest.<locale>.txt`. Both
scripts do nothing outside Xcode Cloud.

The **App Store Mobile Release** GitHub workflow (`fastlane ios beta`) remains as a manual fallback;
run it from the tag only if Xcode Cloud didn't upload that version.
