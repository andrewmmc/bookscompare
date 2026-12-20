#!/bin/bash
# Xcode Cloud: runs after every xcodebuild action, even a failed one.
#
# For App Store archives, uses the App Store release notes as TestFlight's "What to Test" notes.
# Xcode Cloud reads them from TestFlight/WhatToTest.<locale>.txt next to the Xcode project.
set -euo pipefail

[[ "${CI_XCODE_CLOUD:-}" == "TRUE" ]] || exit 0

[[ -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ]] || exit 0

MOBILE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$MOBILE_DIR/TestFlight"
for notes in "$MOBILE_DIR"/fastlane/metadata/*/release_notes.txt; do
  locale="$(basename "$(dirname "$notes")")"
  cp "$notes" "$MOBILE_DIR/TestFlight/WhatToTest.$locale.txt"
  echo "What to Test ($locale) from $notes"
done
