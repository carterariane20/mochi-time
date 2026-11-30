#!/bin/bash
# Build MochiTime.app with SwiftPM (no Xcode). Usage: scripts/build.sh [--open] [--dev]
# --dev adds the self-tests (--selftest), snapshot hooks and the gallery; the default build ships none of them.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="build/Mochi Time.app"
FLAGS=()
for a in "$@"; do [ "$a" = "--dev" ] && FLAGS+=(-Xswiftc -DDEV); done
swift build -c release ${FLAGS[@]+"${FLAGS[@]}"}
BIN="$(swift build -c release ${FLAGS[@]+"${FLAGS[@]}"} --show-bin-path)/MochiTime"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MochiTime"
strip -x "$APP/Contents/MacOS/MochiTime"   # drop local symbols: smaller binary
cp Info.plist.in "$APP/Contents/Info.plist"
[ -d Resources ] && cp -R Resources/. "$APP/Contents/Resources/" || true
codesign --force --sign - "$APP"
echo "Built $APP"
for a in "$@"; do [ "$a" = "--open" ] && open "$APP"; done; true
