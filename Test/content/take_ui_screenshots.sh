#!/usr/bin/env bash
#
# UI screenshots before UI 4-4 (docs/UI_SCREENSHOT_GUIDE.md).
#
# usage: GODOT=<godot 3.5.3> WC_TEST_PROFILE=<isolated profile with card images> \
#        bash Test/content/take_ui_screenshots.sh [output folder]
#
# Default output: _ui_reference/before_ui_44 (project folder; excluded from
# git by _ui_reference/.gitignore, not imported by Godot: _ui_reference/.gdignore).
# Runs one game window at a time, in this order:
#   1. shots_player  1280x720, complex screens only
#   2. shots_dev     1280x720, complex screens only
#   3. shots_player  1920x1080
#   4. shots_dev     1920x1080
#   5. shots_ingame  1920x1080 (a battle)
# Every run rewrites SCREENSHOT_INDEX.md and contact_sheet_*.png from all
# the manifests; the PNGs of the same name are replaced, others are kept.
#
# Environment: GODOT, WC_TEST_PROFILE (required: the real user folder is
# refused by the runner; the profile needs the card images in Sets/, else
# the cards show as text), WC_SHOTS_LOCALE (default ko), WC_TEST_TIMEOUT.
#
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "$HERE/../.." && pwd)"
OUT="${1:-$PROJECT/_ui_reference/before_ui_44}"
: "${WC_TEST_PROFILE:?set WC_TEST_PROFILE to an isolated profile with the card images}"

images=$(find "$WC_TEST_PROFILE" -path "*Sets/images*" -type f 2>/dev/null | head -50 | wc -l)
if [ "$images" -lt 50 ]; then
	echo "refused: no card images in $WC_TEST_PROFILE (Sets/images): the screenshots would show text cards"
	exit 2
fi

mkdir -p "$OUT"
# the reference folder: never in git, never imported by Godot
REF="$(dirname "$OUT")"
[ -f "$REF/.gitignore" ] || printf '*\n' > "$REF/.gitignore"
[ -f "$REF/.gdignore" ] || : > "$REF/.gdignore"
rm -f "$OUT"/manifest_*.json

export WC_CONTENT_SHOTS="$OUT"
export WC_TEST_LOCALE="${WC_SHOTS_LOCALE:-ko}"
export WC_TEST_TIMEOUT="${WC_TEST_TIMEOUT:-900}"
status=0
run() {
	local res=$1 set=$2 mode=$3
	WC_TEST_RESOLUTION="$res" WC_SHOTS_SET="$set" bash "$HERE/run_content_tests.sh" "$mode" || status=1
}
run 1280x720 complex shots_player
run 1280x720 complex shots_dev
run 1920x1080 all shots_player
run 1920x1080 all shots_dev
run 1920x1080 all shots_ingame
echo "index: $OUT/SCREENSHOT_INDEX.md"
exit $status
