#!/bin/bash
# Publish a build to the public releases repo. Usage: scripts/release.sh <version> ["notes vi" ["notes en" ["zh" "ko" "ja" "th"]]]
# RELEASE_BODY=<markdown> sets the text of the GitHub release page (default: the English note).
# Sets the version in Info.plist.in (build number +1), builds, packs a .dmg, uploads a GitHub Release and updates latest.json.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD_ONLY=0; [ "${1:-}" = "--build-only" ] && { BUILD_ONLY=1; shift; }   # build + dmg into build/, publish nothing
VER="${1:?usage: scripts/release.sh <version> [notes_vi] [notes_en] [notes_zh] [notes_ko] [notes_ja] [notes_th]}"
NOTES_VI="${2:-Cải thiện và sửa lỗi.}"
NOTES_EN="${3:-Improvements and bug fixes.}"
NOTES_ZH="${4:-}"; NOTES_KO="${5:-}"; NOTES_JA="${6:-}"; NOTES_TH="${7:-}"   # short one-liners shown in About; a missing one reads the English note
RELEASE_BODY="${RELEASE_BODY:-$NOTES_EN}"   # text of the GitHub release page (markdown); the one-liners above stay short
export VER NOTES_VI NOTES_EN NOTES_ZH NOTES_KO NOTES_JA NOTES_TH
REPO_NAME="mochi-time-releases"
REPO_DIR="$HOME/$REPO_NAME"
OWNER="carterariane20"

BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" Info.plist.in)
[ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist.in)" = "$VER" ] || BUILD=$((BUILD + 1))
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VER" Info.plist.in
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" Info.plist.in

scripts/build.sh
ZIP="$REPO_DIR/MochiTime-$VER.dmg"
[ "$BUILD_ONLY" = 1 ] && ZIP="build/MochiTime-$VER.dmg"
rm -f "$ZIP"
STAGE="$(mktemp -d)"
ditto "build/Mochi Time.app" "$STAGE/Mochi Time.app"
ln -s /Applications "$STAGE/Applications"   # drag-and-drop target inside the disk image
hdiutil create -quiet -volname "Mochi Time" -srcfolder "$STAGE" -ov -format UDZO "$ZIP"
rm -rf "$STAGE"
if [ "$BUILD_ONLY" = 1 ]; then echo "Built $ZIP (build $BUILD), nothing published"; exit 0; fi
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)

export BUILD SHA OWNER REPO_NAME
python3 - "$REPO_DIR/latest.json" <<'PY'
import json, os, sys
e = os.environ
d = {"version": e["VER"], "build": int(e["BUILD"]), "minOS": "14.0",
     "url": f"https://github.com/{e['OWNER']}/{e['REPO_NAME']}/releases/download/v{e['VER']}/MochiTime-{e['VER']}.dmg",
     "sha256": e["SHA"], "notes_vi": e["NOTES_VI"], "notes_en": e["NOTES_EN"]}
for lang in ("zh", "ko", "ja", "th"):
    if e.get("NOTES_" + lang.upper()):
        d["notes_" + lang] = e["NOTES_" + lang.upper()]
open(sys.argv[1], "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
PY

cd "$REPO_DIR"
gh release create "v$VER" "$ZIP" --repo "$OWNER/$REPO_NAME" --title "Mochi Time $VER" --notes "$RELEASE_BODY"
git add latest.json
git commit -q -m "Release $VER"
git push -q
rm -f "$ZIP"
echo "Released $VER (build $BUILD)"
