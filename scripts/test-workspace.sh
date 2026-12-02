#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
mkdir -p "$ROOT/.build"
swiftc -parse-as-library -sdk "$SDK" -target "$(uname -m)-apple-macos13.0" \
  -framework AppKit -framework SwiftUI \
  "$ROOT"/Sources/MussolFeinerCore/*.swift \
  "$ROOT/Sources/MussolFeiner/Theme.swift" \
  "$ROOT/Sources/MussolFeiner/OwlMark.swift" \
  "$ROOT/Sources/MussolFeiner/UIModels.swift" \
  "$ROOT/Sources/MussolFeiner/WorkdayMap.swift" \
  "$ROOT/Sources/MussolFeiner/TrackerViewModel.swift" \
  "$ROOT/scripts/ui-harness.swift" \
  -o "$ROOT/.build/workspace-harness"
"$ROOT/.build/workspace-harness"
