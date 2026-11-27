#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FLUTTER="${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/flutter}"
FLUTTER="${FLUTTER:-flutter}"
MODE="debug"
SPLIT=()
if [[ "${1:-}" == "--release" ]]; then
  MODE="release"
  [[ -f android/key.properties ]] || { echo "Release signing requires android/key.properties. Use --debug for an installable test APK." >&2; exit 1; }
fi
if [[ "${2:-}" == "--split-per-abi" ]]; then SPLIT=(--split-per-abi); fi
"$FLUTTER" pub get
"$FLUTTER" build apk --"$MODE" "${SPLIT[@]}"
mkdir -p dist/android
if [[ ${#SPLIT[@]} -gt 0 ]]; then
  cp build/app/outputs/flutter-apk/app-*-"$MODE".apk dist/android/
else
  cp "build/app/outputs/flutter-apk/app-$MODE.apk" "dist/android/FrameOne-1.0.0-android-$MODE.apk"
fi
ls -lh dist/android/*.apk
