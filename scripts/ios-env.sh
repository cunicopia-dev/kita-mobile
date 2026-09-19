#!/usr/bin/env bash
# Swap the per-env Firebase config into the generated iOS shell and stamp
# APP_ENV + app-bound domains where the native project expects them.
#
# Usage: scripts/ios-env.sh dev|prod
#
# Stub discipline: if the Firebase plist for the requested env doesn't exist,
# we print EXACTLY what to create and where, then exit 1. No silent fallback
# to the wrong project's config — that incident is why this script exists.
set -euo pipefail

cd "$(dirname "$0")/.."

ENV="${1:-${APP_ENV:-dev}}"
SRC="config/firebase/ios/GoogleService-Info.$ENV.plist"
DEST="ios/App/App/GoogleService-Info.plist"
PLIST="ios/App/App/Info.plist"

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
  echo "  Your apps → iOS app → download GoogleService-Info.plist," >&2
  echo "  save it as the path above. See config/README.md." >&2
  exit 1
fi

if [ ! -d "ios" ]; then
  echo "ERROR: no ios/ shell found. Run 'npm run cap:add:ios' first." >&2
  exit 1
fi

cp "$SRC" "$DEST"
echo "ios: Firebase config → $DEST (env=$ENV)"

# Bake APP_ENV where the app can read it at runtime (see
# src/utils/mobileEnvironment.ts). Also stamp the WKAppBoundDomains allowlist
# from APP_BOUND_DOMAINS — limitsNavigationsToAppBoundDomains without this
# plist key silently broke OAuth/API calls (docs/gotchas.md).
APP_ENV="$ENV" APP_BOUND_DOMAINS="${APP_BOUND_DOMAINS:-}" python3 - "$PLIST" <<'EOF'
import os, plistlib, sys

path = sys.argv[1]
with open(path, 'rb') as f:
    plist = plistlib.load(f)

plist['APP_ENV'] = os.environ.get('APP_ENV', 'dev')

domains = [d.strip() for d in os.environ.get('APP_BOUND_DOMAINS', '').split(',') if d.strip()]
if domains:
    plist['WKAppBoundDomains'] = domains

with open(path, 'wb') as f:
    plistlib.dump(plist, f)
print(f"ios: Info.plist stamped (APP_ENV={plist['APP_ENV']}, WKAppBoundDomains={domains or 'unchanged'})")
EOF
