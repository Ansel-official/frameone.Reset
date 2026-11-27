#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FLUTTER="${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/flutter}"
FLUTTER="${FLUTTER:-flutter}"
"$FLUTTER" config --enable-windows-desktop
"$FLUTTER" pub get
"$FLUTTER" build windows --release
PACKAGE="dist/windows/FrameOne-1.0.0-windows"
mkdir -p "$PACKAGE"
cp -R build/windows/x64/runner/Release/. "$PACKAGE/"
cp LICENSE "$PACKAGE/"
if command -v zip >/dev/null; then
  (cd "$PACKAGE" && zip -qr ../FrameOne-1.0.0-windows.zip .)
else
  echo "Built portable EXE at $PACKAGE/frameone.exe; install zip to create an archive."
fi
ls -lh "$PACKAGE/frameone.exe"
