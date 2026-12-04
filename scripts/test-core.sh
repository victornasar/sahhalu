#!/usr/bin/env bash
# Run SahhaluCore Swift Testing suite under Command Line Tools (SDK 26 pin + TestingMacros plugin path).
# usage: ./scripts/test-core.sh [optional-package-dir]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="${1:-$ROOT/SahhaluCore}"

if [[ ! -d "$PKG" || ! -f "$PKG/Package.swift" ]]; then
  echo "test-core: missing Package.swift in $PKG" >&2
  exit 1
fi

CLT="/Library/Developer/CommandLineTools"
CLT_SDKS="$CLT/SDKs"
if [[ -z "${SDKROOT:-}" ]]; then
  if [[ -d "$CLT_SDKS/MacOSX26.sdk" ]]; then
    export SDKROOT="$CLT_SDKS/MacOSX26.sdk"
  else
    FALLBACK="$(ls -d "$CLT_SDKS"/MacOSX26*.sdk 2>/dev/null | sort -V | tail -1 || true)"
    [[ -n "$FALLBACK" ]] && export SDKROOT="$FALLBACK"
  fi
fi

PLUGIN="$CLT/usr/lib/swift/host/plugins/testing"
ARGS=(test)
if [[ -d "$PLUGIN" ]]; then
  ARGS+=(-Xswiftc -plugin-path -Xswiftc "$PLUGIN")
fi

if [[ -n "${SDKROOT:-}" ]]; then
  echo "==> SDKROOT=$SDKROOT"
fi
cd "$PKG"
exec swift "${ARGS[@]}"
