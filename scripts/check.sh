#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FLUTTER="${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/flutter}"
FLUTTER="${FLUTTER:-flutter}"
"$FLUTTER" pub get
"$FLUTTER" analyze
"$FLUTTER" test
