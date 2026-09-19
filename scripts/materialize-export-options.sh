#!/usr/bin/env bash
# Render ios/App/exportOptions.plist.template → ios/App/exportOptions.plist
# with the real Apple Team ID. The template is tracked; the rendered plist
# is not (it contains your team id, and it's regenerated per release).
set -euo pipefail

cd "$(dirname "$0")/.."

APPLE_TEAM_ID="${APPLE_TEAM_ID:-}"
if [ -z "$APPLE_TEAM_ID" ]; then
  echo "ERROR: APPLE_TEAM_ID is not set." >&2
  echo "Set it in your .env (Apple Developer → Membership → Team ID)." >&2
  exit 1
fi

sed "s/{{APPLE_TEAM_ID}}/$APPLE_TEAM_ID/g" \
  ios/App/exportOptions.plist.template > ios/App/exportOptions.plist

echo "ios: exportOptions.plist rendered (team $APPLE_TEAM_ID)"
