#!/usr/bin/env bash
# Build Sahhalu with SwiftPM (no Xcode) and optionally install to /Applications.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
# shellcheck disable=SC1091
source "$ROOT/scripts/sdk.sh"

CONFIG="${1:-release}"
case "$CONFIG" in
  release|Release) SWIFT_CONFIG=release; LABEL=Release ;;
  debug|Debug)     SWIFT_CONFIG=debug;   LABEL=Debug ;;
  *) echo "usage: $0 [release|debug]"; exit 2 ;;
esac

APP_NAME="Sahhalu"
BUNDLE_ID="local.sahhalu.app"
DIST="$ROOT/dist"
APP="$DIST/$APP_NAME.app"
BIN_NAME="Sahhalu"
ENTITLEMENTS="$ROOT/App/Sahhalu.entitlements"

if [[ -n "${SDKROOT:-}" ]]; then
  echo "==> SDKROOT=$SDKROOT"
fi

echo "==> swift build ($SWIFT_CONFIG)"
swift build -c "$SWIFT_CONFIG" --product "$BIN_NAME"

BIN_DIR="$(swift build -c "$SWIFT_CONFIG" --show-bin-path)"
BIN="$BIN_DIR/$BIN_NAME"

echo "==> assemble $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$ROOT/App/Info.plist" "$APP/Contents/Info.plist"
echo -n 'APPL????' > "$APP/Contents/PkgInfo"
cp "$BIN" "$APP/Contents/MacOS/$BIN_NAME"
chmod +x "$APP/Contents/MacOS/$BIN_NAME"

# Bundle.main Resources
shopt -s nullglob
for f in "$ROOT/App/Resources/"*; do
  base="$(basename "$f")"
  [[ "$base" == .gitkeep ]] && continue
  cp "$f" "$APP/Contents/Resources/$base"
done
shopt -u nullglob
echo "    resources: $(ls "$APP/Contents/Resources" 2>/dev/null | tr '\n' ' ')"

echo "==> codesign (ad hoc, hardened runtime)"
codesign --force --sign - --identifier "$BUNDLE_ID" \
  --options runtime \
  --entitlements "$ENTITLEMENTS" \
  "$APP"
codesign --verify --deep --strict "$APP"
echo "    signed OK"

if [[ "${MACSKILLS_SKIP_INSTALL:-}" == "1" ]]; then
  echo "==> skip install (MACSKILLS_SKIP_INSTALL=1); app at $APP"
  exit 0
fi

echo "==> install /Applications/$APP_NAME.app"
if pgrep -xq "$BIN_NAME" >/dev/null 2>&1; then
  osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
  sleep 1
fi
rm -rf "/Applications/$APP_NAME.app"
ditto "$APP" "/Applications/$APP_NAME.app"
echo "==> done ($LABEL). open \"/Applications/$APP_NAME.app\""
