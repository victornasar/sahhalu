#!/usr/bin/env bash
# Single verification gate for agents and humans: core tests + release bundle + codesign + resource check.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "==> 1/3 SahhaluCore tests"
./scripts/test-core.sh

echo "==> 2/3 Release build (no /Applications install)"
MACSKILLS_SKIP_INSTALL=1 ./scripts/build-app.sh release

echo "==> 3/3 Bundle & resource check"
APP="$ROOT/dist/Sahhalu.app"
for res in AppIcon.icns MenuBarIcon.pdf SahhaluMark-ink.pdf SahhaluMark-paper.pdf; do
  if [[ ! -f "$APP/Contents/Resources/$res" ]]; then
    echo "check: missing bundled resource $res" >&2
    exit 1
  fi
done
if [[ ! -f "$APP/Contents/Resources/NotoNaskhArabic.ttf" ]]; then
  echo "check: missing bundled font NotoNaskhArabic.ttf" >&2
  exit 1
fi
codesign --verify --deep --strict "$APP"

echo "==> ALL CHECKS PASSED"
