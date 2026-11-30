#!/bin/bash
# Regenerate Resources/AppIcon.icns from the Mochi logo (needs a built app; no Xcode).
set -euo pipefail
cd "$(dirname "$0")/.."
SET="$(mktemp -d)/AppIcon.iconset"
"build/Mochi Time.app/Contents/MacOS/MochiTime" --icon "$SET"
iconutil -c icns "$SET" -o Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"
