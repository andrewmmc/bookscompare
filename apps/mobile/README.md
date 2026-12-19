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
fastlane/         # TestFlight builds and App Store metadata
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
(`CURRENT_PROJECT_VERSION`) to the next TestFlight build.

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

1. `npm run bump` (creates the version commit and `v*` tag), update
   `fastlane/metadata/zh-Hant/release_notes.txt`.
2. The **App Store Mobile Release** workflow runs `fastlane ios beta` on the tag: archive with
   cloud-managed signing via the App Store Connect API key, upload to TestFlight.
3. The **App Store Release Metadata** workflow (`fastlane ios release_appstore`) creates the App
   Store version and uploads release notes.
