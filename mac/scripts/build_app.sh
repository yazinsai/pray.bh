#!/usr/bin/env bash
set -euo pipefail

# Builds dist/pray.bh.app (universal), signed with a Developer ID if one is in the keychain.
#   ./scripts/build_app.sh
#   SKIP_SIGN=1 ./scripts/build_app.sh
#   CODESIGN_IDENTITY="Developer ID Application: …" ./scripts/build_app.sh

cd "$(dirname "$0")/.."
ROOT_DIR="$(pwd)"
APP_NAME="pray.bh"
SKIP_SIGN="${SKIP_SIGN:-0}"

ENV_FILE="${ENV_FILE:-$ROOT_DIR/.env}"
if [[ -f "$ENV_FILE" ]]; then set -a; source "$ENV_FILE"; set +a; fi

# SwiftPM and clang want writable caches; keep them out of $HOME when sandboxed.
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/praybh-module-cache}"

echo "=== Building $APP_NAME ==="
swift build -c release --arch arm64 --arch x86_64 --disable-sandbox --cache-path "${TMPDIR:-/tmp}/praybh-spm"
BINARY_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/PrayBH"
[[ -f "$BINARY_PATH" ]] || { echo "Build failed: no binary at $BINARY_PATH"; exit 1; }

APP_DIR="$ROOT_DIR/dist/$APP_NAME.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BINARY_PATH" "$APP_DIR/Contents/MacOS/PrayBH"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
echo -n "APPL????" > "$APP_DIR/Contents/PkgInfo"
echo "App bundle: $APP_DIR"

if [[ "$SKIP_SIGN" == "1" ]]; then
  codesign --force --sign - --entitlements "$ROOT_DIR/PrayBH.entitlements" "$APP_DIR"
  echo "Ad-hoc signed (SKIP_SIGN=1)"
  exit 0
fi

if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
  CODESIGN_IDENTITY=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | sed 's/.*"\(.*\)"/\1/' || true)
fi
if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
  echo "ERROR: no Developer ID Application identity found. Use SKIP_SIGN=1 for a local build." >&2
  exit 1
fi

echo "Signing with: $CODESIGN_IDENTITY"
codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY" \
  --entitlements "$ROOT_DIR/PrayBH.entitlements" "$APP_DIR"
codesign --verify --deep --strict --verbose=2 "$APP_DIR"
echo "=== Build complete ==="
