#!/usr/bin/env bash
# iOS release: xcodebuild archive → export → TestFlight.
#
# Usage: scripts/release/release-ios.sh [--dry-run]
#
# --dry-run runs everything up to (but not including) the TestFlight upload:
# archive + export the IPA locally so a human can inspect it. The upload is
# the human gate — nothing leaves this machine without an explicit run.
#
# Prerequisites, all fail-fast:
#   macOS with Xcode (refuses elsewhere — xcodebuild doesn't exist on Linux)
#   APPLE_TEAM_ID set (for the export plist)
#   config Firebase plist for the prod env (via ios-env.sh)
#
# INCIDENTS encoded here:
#   - CocoaPods' Ruby breaks on non-UTF8 locales → LANG/LC_ALL pinned.
#   - Xcode and `cap sync` fight over the build dir (stale extended attrs) →
#     xattr cleared before archiving.
#   - Exporting with an un-rendered exportOptions.plist → materialized here,
#     never hand-edited.
set -euo pipefail

cd "$(dirname "$0")/../.."

DRY_RUN=0
if [ "${1:-}" = "--dry-run" ]; then DRY_RUN=1; fi

if [ "$(uname)" != "Darwin" ]; then
  echo "ERROR: iOS release requires macOS with Xcode (xcodebuild not available here)." >&2
  exit 1
fi
command -v xcodebuild >/dev/null || { echo "ERROR: xcodebuild not found. Install Xcode." >&2; exit 1; }

# CocoaPods Ruby locale bug: without a UTF-8 locale, pod install can crash
# mid-archive on perfectly healthy projects. Pin it, don't debug it again.
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

APP_NAME="$(node -p "require('./package.json').name")"
SCHEME="App"
ARCHIVE="build/ios/App.xcarchive"
IPA_DIR="build/ios/ipa"

# Xcode vs cap sync build-dir fight: stale com.apple.FinderInfo xattrs on the
# build dir made xcodebuild fail with inscrutable errors. Clear them.
if [ -d "ios/App/build" ]; then
  xattr -cr "ios/App/build" 2>/dev/null || true
  echo "ios: cleared extended attributes on ios/App/build"
fi

echo "==> [1/4] prod env swap"
APP_ENV=prod scripts/ios-env.sh prod

echo "==> [2/4] prod bundle + sync"
APP_ENV=prod scripts/build-mobile.sh ios

echo "==> [3/4] archive"
xcodebuild -workspace ios/App/App.xcworkspace \
  -scheme "$SCHEME" \
  -configuration Release \
  -archivePath "$ARCHIVE" \
  archive

echo "==> [4/4] export"
scripts/materialize-export-options.sh
mkdir -p "$IPA_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$IPA_DIR" \
  -exportOptionsPlist ios/App/exportOptions.plist

IPA="$(ls "$IPA_DIR"/*.ipa 2>/dev/null | head -1 || true)"
echo "ios: IPA at ${IPA:-$IPA_DIR}"

if [ "$DRY_RUN" = "1" ]; then
  echo ""
  echo "DRY RUN complete — IPA exported, nothing uploaded."
  echo "Re-run without --dry-run to upload to TestFlight."
  exit 0
fi

echo ""
echo "==> uploading to TestFlight"
xcrun altool --upload-app -f "$IPA" -t ios \
  --apiKey "${APP_STORE_API_KEY:?set APP_STORE_API_KEY}" \
  --apiIssuer "${APP_STORE_API_ISSUER:?set APP_STORE_API_ISSUER}"
echo "ios: uploaded. Check TestFlight for processing status."
