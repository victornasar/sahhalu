#!/usr/bin/env bash
# Pin SDKROOT so SwiftUI builds with Command Line Tools alone.
# macOS 27+ SDK declares @State as a macro; SwiftUIMacros ships only with Xcode.
# Source this file:  source "$(dirname "$0")/sdk.sh"
set -euo pipefail

CLT_SDKS="/Library/Developer/CommandLineTools/SDKs"
if [[ -z "${SDKROOT:-}" ]]; then
  if [[ -d "$CLT_SDKS/MacOSX26.sdk" ]]; then
    export SDKROOT="$CLT_SDKS/MacOSX26.sdk"
  elif [[ -d "$CLT_SDKS/MacOSX26.5.sdk" ]]; then
    export SDKROOT="$CLT_SDKS/MacOSX26.5.sdk"
  else
    FALLBACK="$(ls -d "$CLT_SDKS"/MacOSX26*.sdk 2>/dev/null | sort -V | tail -1 || true)"
    if [[ -n "$FALLBACK" ]]; then
      export SDKROOT="$FALLBACK"
    fi
  fi
fi
