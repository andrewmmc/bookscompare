#!/usr/bin/env bash
#
# capture-duo-screenshot.sh
#
# Captures a raw iPhone Duo screenshot from the booted simulator, with a clean status bar, as input
# for ./scripts/generate-appstore-previews.sh --device duo-inner|duo-outer.
#
# The simulator's displays already match App Store Connect's iPhone Duo sizes:
#   inner  2853x2007 open in landscape, or 2007x2853 in portrait -> assets/iphone-duo-inner/
#   outer  1398x2034 closed in portrait, or 2034x1398 in landscape -> assets/iphone-duo-outer/
#
# Usage:
#   ./scripts/capture-duo-screenshot.sh inner 1
#   ./scripts/capture-duo-screenshot.sh outer 2
#   ./scripts/capture-duo-screenshot.sh --clear-status-bar
#
# Set up the app state first (open or close the device in Simulator, then navigate), and run once per
# screenshot. Requires Xcode and ImageMagick 7+.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DEVICE="${SIMULATOR_DEVICE:-booted}"

if [[ "${1:-}" == "--clear-status-bar" ]]; then
  xcrun simctl status_bar "$DEVICE" clear
  echo "Cleared the status bar override."
  exit 0
fi

DISPLAY_NAME="${1:-}"
INDEX="${2:-}"

case "$DISPLAY_NAME" in
  inner) EXPECTED="2853x2007"; FOLDER="iphone-duo-inner" ;;
  outer) EXPECTED="1398x2034"; FOLDER="iphone-duo-outer" ;;
  *)
    echo "Usage: $0 inner|outer N | --clear-status-bar" >&2
    exit 1 ;;
esac

if [[ ! "$INDEX" =~ ^[0-9]+$ ]]; then
  echo "Usage: $0 inner|outer N | --clear-status-bar" >&2
  exit 1
fi

# The inner and outer displays have different IDs; pick the one with the expected size, in either
# orientation, so a rotated capture is still found.
expected_w="${EXPECTED%x*}"
expected_h="${EXPECTED#*x}"
# Without --display, simctl fails and lists the displays.
displays="$(xcrun simctl io "$DEVICE" screenshot /dev/null 2>&1 || true)"
display_id="$(
  awk -v a="${expected_w}x${expected_h}" -v b="${expected_h}x${expected_w}" '
    /--display=/ && ($0 ~ a || $0 ~ b) { sub(/.*--display=/, ""); print $1; exit }' <<< "$displays"
)"
if [[ -z "$display_id" ]]; then
  echo "Could not find the iPhone Duo ${DISPLAY_NAME} display. Is an iPhone Duo simulator booted?" >&2
  exit 1
fi

xcrun simctl status_bar "$DEVICE" override \
  --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiMode active --wifiBars 3 \
  --dataNetwork wifi
sleep 1

out_dir="$REPO_ROOT/assets/$FOLDER"
out="$out_dir/screenshot-${INDEX}.png"
mkdir -p "$out_dir"
xcrun simctl io "$DEVICE" screenshot --display="$display_id" --mask=ignored "$out" >/dev/null 2>&1

# App Store Connect accepts either orientation for both displays.
dims="$(magick identify -format '%wx%h' "$out")"
if [[ "$dims" != "$EXPECTED" && "$dims" != "${expected_h}x${expected_w}" ]]; then
  echo "Captured $dims, expected $EXPECTED or ${expected_h}x${expected_w}." >&2
  rm -f "$out"
  exit 1
fi

# The display that is not in use (outer while open, inner while closed) captures black.
brightness="$(magick "$out" -alpha off -colorspace Gray -format '%[fx:int(mean*1000)]' info:)"
if (( brightness < 5 )); then
  echo "The ${DISPLAY_NAME} display is off: $( [[ "$DISPLAY_NAME" == inner ]] \
    && echo 'open the device' || echo 'close the device' ) in Simulator, then try again." >&2
  rm -f "$out"
  exit 1
fi

# App Store Connect rejects PNGs with alpha.
magick "$out" -alpha remove -alpha off -define png:color-type=2 "$out"
echo "Saved $out ($dims)"
