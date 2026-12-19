#!/usr/bin/env bash
# Builds, tests or runs the native iOS app on a simulator.
#
# Usage: apps/mobile/scripts/xcodebuild.sh build|test|run|check-version
#
# SIMULATOR_NAME picks the simulator (default: the newest available iPhone). Extra arguments are
# passed to xcodebuild, e.g. `BOOKSCOMPARE_API_BASE_URL=http://localhost:8787`.
set -euo pipefail

MOBILE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$MOBILE_DIR"

ACTION="${1:-build}"
shift || true

PROJECT=BooksCompare.xcodeproj
SCHEME=BooksCompare
DERIVED_DATA="${DERIVED_DATA_PATH:-$MOBILE_DIR/build/DerivedData}"
BUNDLE_ID=com.andrewmmc.BookPriceApp

check_version() {
  local package_version xcconfig_version
  package_version="$(node -p "require('./package.json').version")"
  xcconfig_version="$(sed -n 's/^MARKETING_VERSION *= *//p' Config/Version.xcconfig)"
  if [[ "$package_version" != "$xcconfig_version" ]]; then
    echo "Version mismatch: package.json has $package_version, Config/Version.xcconfig has $xcconfig_version." >&2
    exit 1
  fi
  echo "✓ Version $package_version"
}

simulator_id() {
  if [[ -n "${SIMULATOR_ID:-}" ]]; then
    echo "$SIMULATOR_ID"
    return
  fi
  xcrun simctl list devices available --json | SIMULATOR_NAME="${SIMULATOR_NAME:-}" node -e '
    const { devices } = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const wanted = process.env.SIMULATOR_NAME;
    const runtimeVersion = (key) => (key.match(/iOS-(\d+)-(\d+)/) || []).slice(1).map(Number);
    const candidates = Object.entries(devices)
      .filter(([runtime]) => runtime.includes("iOS"))
      .sort(([a], [b]) => {
        const [am, an] = runtimeVersion(a), [bm, bn] = runtimeVersion(b);
        return bm - am || bn - an;
      })
      .flatMap(([, list]) => list)
      .filter((device) => (wanted ? device.name === wanted : /^iPhone \d+( Pro)?$/.test(device.name)));
    if (!candidates.length) {
      console.error(`No available simulator${wanted ? ` named "${wanted}"` : ""}.`);
      process.exit(1);
    }
    console.log(candidates[0].udid);
  '
}

xcodebuild_cmd() {
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -derivedDataPath "$DERIVED_DATA" "$@"
}

case "$ACTION" in
  check-version)
    check_version
    ;;
  build)
    xcodebuild_cmd -destination 'generic/platform=iOS Simulator' build "$@"
    ;;
  test)
    check_version
    xcodebuild_cmd -destination "platform=iOS Simulator,id=$(simulator_id)" test "$@"
    ;;
  run)
    device="$(simulator_id)"
    xcodebuild_cmd -destination "platform=iOS Simulator,id=$device" build "$@"
    xcrun simctl boot "$device" 2>/dev/null || true
    # Show the simulator: Simulator.app, or DeviceHub in Xcode versions that replaced it.
    developer_dir="$(xcode-select -p)"
    for app in "$developer_dir/Applications/Simulator.app" "$developer_dir/../Applications/DeviceHub.app"; do
      if [[ -d "$app" ]]; then
        open "$app"
        break
      fi
    done
    xcrun simctl install "$device" "$DERIVED_DATA/Build/Products/Debug-iphonesimulator/BooksCompare.app"
    xcrun simctl launch "$device" "$BUNDLE_ID"
    ;;
  *)
    echo "Usage: $0 build|test|run|check-version [xcodebuild args…]" >&2
    exit 1
    ;;
esac
