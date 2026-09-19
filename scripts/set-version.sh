#!/usr/bin/env bash
# Single source of truth for versions: package.json `version`.
#
# Propagates to:
#   - iOS:     MARKETING_VERSION + auto-incremented CURRENT_PROJECT_VERSION
#              in ios/App/App.xcodeproj/project.pbxproj
#   - Android: versionName + auto-incremented versionCode
#              in android/app/build.gradle
#
# Graceful on Linux: the file edits work anywhere; only the final
# `agvtool`-style verification is skipped with a note. Version drift once
# cost us a store rejection — the version lives in ONE place now.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="$(node -p "require('./package.json').version")"
echo "version:sync → $VERSION"

# --- Android: build.gradle ---
GRADLE="android/app/build.gradle"
if [ -f "$GRADLE" ]; then
  CODE="$(grep -oP 'versionCode \K\d+' "$GRADLE" | head -1 || echo 0)"
  NEW_CODE=$((CODE + 1))
  # only bump versionName when it differs, but always bump versionCode —
  # Play requires a strictly increasing versionCode per upload
  sed -i -E "s/versionName \"[^\"]+\"/versionName \"$VERSION\"/" "$GRADLE"
  sed -i -E "s/versionCode [0-9]+/versionCode $NEW_CODE/" "$GRADLE"
  echo "android: versionName=$VERSION versionCode=$NEW_CODE ($GRADLE)"
else
  echo "android: skipped — $GRADLE not found (run 'npm run cap:add:android' first)"
fi

# --- iOS: project.pbxproj ---
PBXPROJ="ios/App/App.xcodeproj/project.pbxproj"
if [ -f "$PBXPROJ" ]; then
  # CURRENT_PROJECT_VERSION is numeric in Capacitor projects
  BUILD="$(grep -oP 'CURRENT_PROJECT_VERSION = \K[0-9]+' "$PBXPROJ" | head -1 || echo 0)"
  NEW_BUILD=$((BUILD + 1))
  sed -i -E "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $VERSION;/g" "$PBXPROJ"
  sed -i -E "s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $NEW_BUILD;/g" "$PBXPROJ"
  echo "ios: MARKETING_VERSION=$VERSION CURRENT_PROJECT_VERSION=$NEW_BUILD ($PBXPROJ)"
  if [ "$(uname)" != "Darwin" ]; then
    echo "note: not on macOS — verify in Xcode before archiving (agvtool not available)"
  fi
else
  echo "ios: skipped — $PBXPROJ not found (run 'npm run cap:add:ios' first)"
fi

echo "Done. Commit the result; the next store upload uses these numbers."
