#!/usr/bin/env bash
set -euo pipefail

# Packages dist/pray.bh.app into a signed, notarized, stapled dist/pray.bh.dmg.
# Notarization credentials come from .env (or ENV_FILE=…):
#   APPLE_API_KEY_PATH, APPLE_API_KEY_ID, APPLE_API_ISSUER
#   or APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD

cd "$(dirname "$0")/.."
ENV_FILE="${ENV_FILE:-$(pwd)/.env}"
if [[ -f "$ENV_FILE" ]]; then set -a; source "$ENV_FILE"; set +a; fi

APP_PATH="dist/pray.bh.app"
DMG_PATH="dist/pray.bh.dmg"
VOLUME="pray.bh"
[[ -d "$APP_PATH" ]] || { echo "Run ./scripts/build_app.sh first"; exit 1; }

hdiutil_retry() {
  for attempt in 1 2 3 4 5; do
    hdiutil "$@" && return 0
    echo "hdiutil $1 failed (attempt $attempt/5), retrying..." >&2
    sleep $((attempt * 3))
  done
  return 1
}

STAGING="dist/dmg_staging"
TEMP_DMG="dist/praybh_temp.dmg"
rm -rf "$STAGING" "$TEMP_DMG" "$DMG_PATH"
mkdir -p "$STAGING"
cp -R "$APP_PATH" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

hdiutil_retry create -volname "$VOLUME" -srcfolder "$STAGING" -ov -format UDRW "$TEMP_DMG"
MOUNT_POINT=$(hdiutil_retry attach "$TEMP_DMG" -readwrite -noverify | grep -o '/Volumes/.*' | head -1)
sleep 3
osascript <<APPLESCRIPT || echo "Finder layout skipped"
tell application "Finder"
  tell disk "$VOLUME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {100, 100, 640, 400}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set position of item "pray.bh.app" of container window to {130, 150}
    set position of item "Applications" of container window to {410, 150}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
sync
hdiutil_retry detach "$MOUNT_POINT" -quiet
hdiutil_retry convert "$TEMP_DMG" -format UDZO -ov -o "$DMG_PATH"
rm -rf "$STAGING" "$TEMP_DMG"

if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
  CODESIGN_IDENTITY=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | sed 's/.*"\(.*\)"/\1/' || true)
fi
[[ -n "$CODESIGN_IDENTITY" ]] || { echo "ERROR: no Developer ID identity" >&2; exit 1; }
codesign --force --sign "$CODESIGN_IDENTITY" "$DMG_PATH"

NOTARY_AUTH=()
if [[ -n "${APPLE_API_KEY_PATH:-}" && -n "${APPLE_API_KEY_ID:-}" && -n "${APPLE_API_ISSUER:-}" ]]; then
  NOTARY_AUTH=(--key "$APPLE_API_KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER")
elif [[ -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_PASSWORD:-}" ]]; then
  NOTARY_AUTH=(--apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD")
fi
if [[ ${#NOTARY_AUTH[@]} -eq 0 ]]; then
  echo "ERROR: notarization credentials missing (see header of this script)" >&2
  exit 1
fi

echo "Submitting for notarization..."
OUT=$(mktemp)
xcrun notarytool submit "$DMG_PATH" "${NOTARY_AUTH[@]}" --wait 2>&1 | tee "$OUT"
if ! grep -q "status: Accepted" "$OUT"; then
  ID=$(grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "$OUT" | head -1)
  [[ -n "$ID" ]] && xcrun notarytool log "$ID" "${NOTARY_AUTH[@]}" || true
  exit 1
fi
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"
spctl -a -t open --context context:primary-signature -v "$DMG_PATH"
echo "=== $DMG_PATH: signed, notarized, stapled ==="
