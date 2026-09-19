#!/usr/bin/env bash
# Android release: gradlew bundleRelease → signed AAB.
#
# Usage: scripts/release/release-android.sh [--upload]
#
# The Play upload is a separate, explicit, human-gated step (--upload only
# prints the console instructions — pushing a binary to a track is a human
# decision, not a script default).
#
# Prerequisites, all fail-fast:
#   JDK 21 (pinned — AGP/Capacitor 8 builds break on other majors)
#   ANDROID_KEYSTORE_PATH / ANDROID_KEYSTORE_ALIAS set; keystore passwords
#     come from ANDROID_KEYSTORE_PASSWORD / ANDROID_KEY_PASSWORD in the env
#   config Firebase json for the prod env (via android-env.sh)
set -euo pipefail

cd "$(dirname "$0")/../.."

UPLOAD=0
if [ "${1:-}" = "--upload" ]; then UPLOAD=1; fi

# --- JDK 21 pin ---
# INCIDENT: Gradle/AGP silently misbehaves on the wrong JDK major. We pin 21
# and refuse to guess. Point JAVA_21_HOME at your install if auto-detect fails.
if [ -z "${JAVA_HOME:-}" ]; then
  for candidate in "${JAVA_21_HOME:-}" /usr/lib/jvm/java-21-* /opt/java/21* "$HOME/.sdkman/candidates/java/21"*; do
    if [ -n "$candidate" ] && [ -x "$candidate/bin/java" ]; then
      export JAVA_HOME="$candidate"
      break
    fi
  done
fi
if [ -z "${JAVA_HOME:-}" ] || ! "$JAVA_HOME/bin/java" -version 2>&1 | grep -q 'version "21'; then
  echo "ERROR: JDK 21 required (JAVA_HOME=${JAVA_HOME:-unset})." >&2
  echo "Install JDK 21 and set JAVA_HOME or JAVA_21_HOME." >&2
  exit 1
fi
echo "android: JDK 21 → $JAVA_HOME"

# --- signing ---
: "${ANDROID_KEYSTORE_PATH:?set ANDROID_KEYSTORE_PATH in .env}"
: "${ANDROID_KEYSTORE_ALIAS:?set ANDROID_KEYSTORE_ALIAS in .env}"
: "${ANDROID_KEYSTORE_PASSWORD:?set ANDROID_KEYSTORE_PASSWORD in the environment}"
: "${ANDROID_KEY_PASSWORD:?set ANDROID_KEY_PASSWORD in the environment}"
[ -f "$ANDROID_KEYSTORE_PATH" ] || { echo "ERROR: keystore not found: $ANDROID_KEYSTORE_PATH" >&2; exit 1; }

echo "==> [1/3] prod env swap"
APP_ENV=prod scripts/android-env.sh prod

echo "==> [2/3] prod bundle + sync"
APP_ENV=prod scripts/build-mobile.sh android

echo "==> [3/3] bundleRelease (signed)"
(
  cd android
  ./gradlew bundleRelease \
    -Pandroid.injected.signing.store.file="$ANDROID_KEYSTORE_PATH" \
    -Pandroid.injected.signing.store.password="$ANDROID_KEYSTORE_PASSWORD" \
    -Pandroid.injected.signing.key.alias="$ANDROID_KEYSTORE_ALIAS" \
    -Pandroid.injected.signing.key.password="$ANDROID_KEY_PASSWORD"
)

AAB="android/app/build/outputs/bundle/release/app-release.aab"
if [ ! -f "$AAB" ]; then
  echo "ERROR: expected AAB not found at $AAB" >&2
  exit 1
fi
echo "android: signed AAB → $AAB"

if [ "$UPLOAD" = "0" ]; then
  echo ""
  echo "Done — AAB built, nothing uploaded."
  echo "To ship: re-run with --upload for the Play Console instructions,"
  echo "then upload the AAB to your internal track as a DRAFT and promote it by hand."
  exit 0
fi

cat <<'EOF'

Play upload (human step):
  1. Play Console → your app → Release → Internal testing → Create release
  2. Upload the AAB above as a DRAFT.
  3. Review the pre-launch report, then promote to closed/open testing
     or production yourself.

Nothing was uploaded by this script.
EOF
