#!/usr/bin/env bash
# Build the kita-web app as a static bundle and sync it into the native shells.
#
# Usage: scripts/build-mobile.sh [ios|android|both]   (default: both)
# Env:   KITA_WEB_DIR (default ../kita-web), APP_ENV (default dev)
#
# Flow:  1. run ios-env.sh/android-env.sh for APP_ENV (swaps Firebase configs)
#        2. MOBILE_BUILD=1 nuxi generate inside $KITA_WEB_DIR  (kita-web convention:
#           MOBILE_BUILD=1 skips the heavy prerender paths that don't matter in a
#           native shell, APP_ENV is baked at build time)
#        3. npx cap sync copies $KITA_WEB_DIR/dist into the native projects
#
# INCIDENT: we once synced a stale dist/ and spent a release debugging the app
# instead of the build. generate and sync are one command now — never separate.
set -euo pipefail

cd "$(dirname "$0")/.."

TARGET="${1:-both}"
APP_ENV="${APP_ENV:-dev}"
KITA_WEB_DIR="${KITA_WEB_DIR:-../kita-web}"

if [ ! -d "$KITA_WEB_DIR" ]; then
  echo "ERROR: KITA_WEB_DIR does not exist: $KITA_WEB_DIR" >&2
  echo "Set KITA_WEB_DIR to your kita-web checkout (default: ../kita-web)." >&2
  exit 1
fi

if [ "$TARGET" = "ios" ] || [ "$TARGET" = "both" ]; then
  APP_ENV="$APP_ENV" scripts/ios-env.sh "$APP_ENV"
fi
if [ "$TARGET" = "android" ] || [ "$TARGET" = "both" ]; then
  APP_ENV="$APP_ENV" scripts/android-env.sh "$APP_ENV"
fi

echo "==> Generating kita-web static bundle (APP_ENV=$APP_ENV)..."
(
  cd "$KITA_WEB_DIR"
  MOBILE_BUILD=1 APP_ENV="$APP_ENV" npx nuxi generate
)

echo "==> Syncing into native shells..."
npx cap sync

echo "Done. dist/ from $KITA_WEB_DIR is now in the native project(s)."
