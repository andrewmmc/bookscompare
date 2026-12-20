#!/bin/bash
# Xcode Cloud: runs before every xcodebuild action.
#
# Checks the app version and writes Config/Local.xcconfig from the workflow's environment
# variables: BOOKSCOMPARE_DEVELOPMENT_TEAM (required to archive), BOOKSCOMPARE_POSTHOG_KEY (secret),
# BOOKSCOMPARE_POSTHOG_HOST and BOOKSCOMPARE_API_BASE_URL (optional). Archives must start from the
# v<version> tag, like the former GitHub Actions release.
set -euo pipefail

# Never overwrite a developer's Local.xcconfig or notes outside Xcode Cloud.
[[ "${CI_XCODE_CLOUD:-}" == "TRUE" ]] || exit 0

MOBILE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$MOBILE_DIR"

version="$(plutil -extract version raw -o - package.json)"
xcconfig_version="$(sed -n 's/^MARKETING_VERSION *= *//p' Config/Version.xcconfig)"
if [[ "$version" != "$xcconfig_version" ]]; then
  echo "Version mismatch: package.json has $version, Config/Version.xcconfig has $xcconfig_version." >&2
  exit 1
fi
echo "Version $version"

if [[ "${CI_XCODEBUILD_ACTION:-}" == "archive" ]]; then
  if [[ "${CI_TAG:-}" != "v$version" ]]; then
    echo "Archives must start from the v$version tag, got '${CI_TAG:-no tag}'." >&2
    exit 1
  fi
  if [[ -z "${BOOKSCOMPARE_DEVELOPMENT_TEAM:-}" ]]; then
    echo "Set BOOKSCOMPARE_DEVELOPMENT_TEAM in the Xcode Cloud workflow environment." >&2
    exit 1
  fi
fi

# `//` starts a comment in xcconfig files, so URLs need `/$()/`.
: > Config/Local.xcconfig
for name in BOOKSCOMPARE_DEVELOPMENT_TEAM BOOKSCOMPARE_POSTHOG_KEY BOOKSCOMPARE_POSTHOG_HOST BOOKSCOMPARE_API_BASE_URL; do
  value="${!name:-}"
  [[ -n "$value" ]] || continue
  printf '%s = %s\n' "$name" "$(printf '%s' "$value" | sed 's|//|/$()/|g')" >> Config/Local.xcconfig
  echo "Set $name"
done
