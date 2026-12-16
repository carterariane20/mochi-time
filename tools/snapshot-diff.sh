#!/bin/bash
# Renders the dev snapshots (every tab, quit dialog, About) from two app builds and reports which pixels differ.
# Usage: tools/snapshot-diff.sh <base.app> <head.app> <out-dir>
set -euo pipefail
BASE="$1"; HEAD="$2"; OUT="$3"
mkdir -p "$OUT"
shot() {   # shot <app> <name> VAR=value...
  local app="$1" name="$2"; shift 2
  env "$@" MOCHI_LANG=vi perl -e 'alarm 60; exec @ARGV' "$app/Contents/MacOS/MochiTime" >/dev/null 2>&1 || echo "  $name: exit $?"
}
for side in base head; do
  app=$([ $side = base ] && echo "$BASE" || echo "$HEAD")
  for tab in world countdown timer alarm; do
    shot "$app" "$side-$tab" MOCHI_TAB=$tab MOCHI_SNAPSHOT="$OUT/$side-$tab.png" MOCHI_SNAPSHOT_DELAY=2
  done
  shot "$app" "$side-quit" MOCHI_QUIT_SNAPSHOT="$OUT/$side-quit.png"
  shot "$app" "$side-about" MOCHI_ABOUT_SNAPSHOT="$OUT/$side-about.png"
  shot "$app" "$side-quitdesign" MOCHI_QUIT_DESIGN="$OUT/$side-quitdesign"
done
python3 - "$OUT" <<'PY'
import sys, os, glob
from PIL import Image, ImageChops
out = sys.argv[1]
for b in sorted(glob.glob(out + "/base-*.png")) + sorted(glob.glob(out + "/base-quitdesign/*.png")):
    h = b.replace("/base-", "/head-")
    name = os.path.relpath(b, out)
    if not os.path.exists(h): print(f"{name}: MISSING head image"); continue
    A, B = Image.open(b).convert("RGBA"), Image.open(h).convert("RGBA")
    if A.size != B.size: print(f"{name}: SIZE {A.size} vs {B.size}"); continue
    box = ImageChops.difference(A, B).getbbox()
    print(f"{name}: {'identical' if box is None else f'differs in box {box} of {A.size}'}")
PY
