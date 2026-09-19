#!/usr/bin/env bash
# Swap the per-env Firebase config into the generated Android shell and
# record APP_ENV for the app to read at runtime.
#
# Usage: scripts/android-env.sh dev|prod
#
# Stub discipline: missing google-services.json for the env → exact
# instructions, exit 1. Never silently build against the wrong project.
set -euo pipefail

cd "$(dirname "$0")/.."

ENV="${1:-${APP_ENV:-dev}}"
SRC="config/firebase/android/google-services.$ENV.json"
DEST="android/app/google-services.json"

if [ "$ENV" != "dev" ] && [ "$ENV" != "prod" ]; then
  echo "ERROR: env must be 'dev' or 'prod', got '$ENV'." >&2
  exit 1
fi

if [ ! -f "$SRC" ]; then
  echo "ERROR: missing Firebase config for env '$ENV'." >&2
  echo "" >&2
  echo "Create it at:" >&2
  echo "  $SRC" >&2
  echo "" >&2
  echo "How: Firebase console → project settings (the $ENV project) →" >&2
  echo "  Your apps → Android app → download google-services.json," >&2
  echo "  save it as the path above. See config/README.md." >&2
  exit 1
fi

if [ ! -d "android" ]; then
  echo "ERROR: no android/ shell found. Run 'npm run cap:add:android' first." >&2
  exit 1
fi

cp "$SRC" "$DEST"
echo "android: Firebase config → $DEST (env=$ENV)"

# Record APP_ENV in a resource the app can read via mobileEnvironment.ts.
RES_DIR="android/app/src/main/res/values"
mkdir -p "$RES_DIR"
cat > "$RES_DIR/kita_env.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- written by scripts/android-env.sh; do not hand-edit -->
    <string name="kita_app_env">$ENV</string>
</resources>
EOF
echo "android: APP_ENV=$ENV → $RES_DIR/kita_env.xml"
