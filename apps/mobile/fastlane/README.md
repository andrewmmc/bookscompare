# Fastlane

TestFlight builds and App Store Connect metadata releases for BooksCompare iOS.

Xcode Cloud builds release tags and uploads them to TestFlight (see
[`../README.md`](../README.md#xcode-cloud)). Fastlane handles the App Store version + localized
release notes, and `fastlane ios beta`
([`.github/workflows/appstore-mobile.yml`](../../../.github/workflows/appstore-mobile.yml)) remains
as a manual fallback for TestFlight builds.

## Lanes

- `fastlane ios beta` — archive `BooksCompare.xcodeproj` (Release) with cloud-managed automatic
  signing through the App Store Connect API key, using the next TestFlight build number for the
  `package.json` version (or `IOS_BUILD_NUMBER`), and upload it to TestFlight. Needs
  `EXPO_ASC_API_KEY_PATH`, `EXPO_ASC_KEY_ID`, `EXPO_ASC_ISSUER_ID` and `EXPO_APPLE_TEAM_ID`;
  `BOOKSCOMPARE_API_BASE_URL`, `BOOKSCOMPARE_POSTHOG_KEY`, `BOOKSCOMPARE_POSTHOG_HOST` and
  `WHAT_TO_TEST` are optional.
- `fastlane ios release_appstore` — create the App Store version for the current
  `package.json` version, attach the latest processed TestFlight build, and
  upload `metadata/<locale>/release_notes.txt` for every supported locale.
  Does **not** submit for review by default.
- `fastlane ios release_appstore_dry_run` — `deliver --verify-only`, useful
  locally without an App Store Connect key.

### Options

```bash
bundle exec fastlane ios release_appstore \
  version:2.0.1 \
  build_number:42 \
  release_type:manual \
  submit_for_review:false
```

| Option              | Default                           | Notes                                     |
| ------------------- | --------------------------------- | ----------------------------------------- |
| `version`           | `package.json` version            | App Store version to create / update.     |
| `build_number`      | latest processed TestFlight build | Override when multiple builds exist.      |
| `release_type`      | `manual`                          | `manual` \| `automatic` \| `phased`.      |
| `submit_for_review` | `false`                           | Set `true` to also submit for App Review. |

## Metadata layout

```
metadata/
├── en-US/release_notes.txt
└── zh-Hant/release_notes.txt
```

Keep each `release_notes.txt` ≤ 4000 chars (App Store hard limit). The CI
workflow runs [`scripts/validate-release-notes.sh`](../../../scripts/validate-release-notes.sh)
on every PR.

## Required environment

The variable names predate the native app; they are kept so existing GitHub secrets and
variables keep working.

- `EXPO_ASC_API_KEY_PATH` — path to the `.p8` key file (the CI workflow
  decodes `EXPO_ASC_API_KEY_BASE64` into `apps/mobile/.tmp/AuthKey.p8`).
- `EXPO_ASC_KEY_ID`
- `EXPO_ASC_ISSUER_ID`
- `EXPO_APPLE_TEAM_ID` (required by `beta`, which signs with this team)
- `APP_IDENTIFIER` (optional, defaults to `com.andrewmmc.BookPriceApp`)
