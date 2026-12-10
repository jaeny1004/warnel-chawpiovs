#!/usr/bin/env bash
#
# Content tests (UI 4-2-3 ~ 4-2-5): content lists and states, deck rules,
# team selection, deck editor, collection. UI 4-2-6: settings, developer
# menu, game menu (MenuTests.gd); screenshots (UIShots.gd).
# docs/DECK_SYSTEM.md, docs/COLLECTION_SYSTEM.md, docs/SETTINGS_SYSTEM.md,
# docs/UI_SCREENSHOT_GUIDE.md
#
# usage: Test/content/run_content_tests.sh [mode]...   (default: unit)
#   unit | team | deck | collection | all (= these four)
#   settings | settings_restart (right after settings: the same files)
#   ingame (starts a battle) | deck_return (team selection <-> deck editor)
#   shots_player | shots_dev | shots_ingame | shots_cards | shots_interrupt | shots_defender | shots_payment (WC_CONTENT_SHOTS needed)
#
# Environment:
#   GODOT               the Godot 3.5.x binary (default: godot)
#   WC_TEST_PROFILE     the isolated user data folder (default: $TMPDIR or /tmp,
#                       wc_content_tests). Kept between runs (card cache,
#                       pictures); its settings / progress / decks are reset
#                       before each run.
#   WC_TEST_TIMEOUT     seconds per run (default 600)
#   WC_TEST_RESOLUTION  window size (default 1920x1080)
#   WC_CONTENT_SHOTS    a folder for screenshots (none when unset)
#   WC_TEST_LOCALE      the game language (setting "lang", default: the
#                       fixture's); the checks compare English texts: another
#                       language is for screenshots only
#
# The tests never use the player's own user data: Godot is started with the
# user data folder moved (APPDATA / XDG_DATA_HOME) into the test profile, and
# the test scene refuses to run without the marker file written here.
# Results: <profile>/.../WC/content_test_results/<mode>.log
#
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "$HERE/../.." && pwd)"
GODOT="${GODOT:-godot}"
PROFILE="${WC_TEST_PROFILE:-${TMPDIR:-/tmp}/wc_content_tests}"
TIMEOUT="${WC_TEST_TIMEOUT:-600}"
RESOLUTION="${WC_TEST_RESOLUTION:-1920x1080}"
SHOTS="${WC_CONTENT_SHOTS:-}"

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) WINDOWS=1 ;;
	*) WINDOWS=0 ;;
esac

mkdir -p "$PROFILE" || exit 2
PROFILE="$(cd "$PROFILE" && pwd)"
if [ "$WINDOWS" = 1 ]; then
	REAL_ROOT="${APPDATA:-}"
	PROFILE_NATIVE="$(cygpath -w "$PROFILE")"
	USER_DIR="$PROFILE/Godot/app_userdata/WC"
	[ -n "$SHOTS" ] && mkdir -p "$SHOTS" && SHOTS="$(cygpath -m "$SHOTS")"
else
	REAL_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}"
	PROFILE_NATIVE="$PROFILE"
	USER_DIR="$PROFILE/godot/app_userdata/WC"
	[ -n "$SHOTS" ] && mkdir -p "$SHOTS"
fi
# never the player's own data folder
if [ -n "$REAL_ROOT" ]; then
	REAL_UNIX="$( (cygpath -u "$REAL_ROOT" 2>/dev/null || echo "$REAL_ROOT") | sed 's:/*$::')"
	case "$PROFILE" in
		"$REAL_UNIX"|"$REAL_UNIX"/Godot*|"$REAL_UNIX"/godot*)
			echo "refused: WC_TEST_PROFILE is the real user data folder ($PROFILE)"; exit 2 ;;
	esac
fi

run_mode() {
	local mode=$1
	mkdir -p "$USER_DIR"
	rm -rf "$USER_DIR/content_test_results/$mode.log"
	if [ "$mode" != settings_restart ]; then
		# a fresh progress / settings / deck folder for each run (test profile
		# only). settings_restart reads what "settings" wrote: kept
		rm -rf "$USER_DIR"/progress.json* "$USER_DIR"/settings.pre_progress_v1.json "$USER_DIR"/settings.json \
			"$USER_DIR"/Decks "$USER_DIR"/Saves "$USER_DIR"/Gfx "$USER_DIR"/content_test_tmp
		cp "$PROJECT/Test/content/fixtures/settings.json" "$USER_DIR/settings.json"
		if [ -n "${WC_TEST_LOCALE:-}" ]; then
			sed -i "s/\"lang\": *\"[a-z_A-Z]*\"/\"lang\": \"$WC_TEST_LOCALE\"/" "$USER_DIR/settings.json"
		fi
		case "$mode" in
			shots*)
				# screenshots: the user folder path is never shown
				sed -i 's/^{/{\n\t"hide_folder_label": true,/' "$USER_DIR/settings.json" ;;
		esac
	fi
	# the developer tools: on for the tests, off for the player screenshots
	local dev=1
	[ "$mode" = shots_player ] && dev=0
	echo "isolated content test profile" > "$USER_DIR/wc_content_test_profile.txt"
	mkdir -p "$USER_DIR/content_test_results"
	local log="$USER_DIR/content_test_results/$mode.godot.log"
	echo "== $mode"
	( cd "$PROJECT" && APPDATA="$PROFILE_NATIVE" XDG_DATA_HOME="$PROFILE_NATIVE" \
		WC_CONTENT_TEST=1 WC_PROGRESSION_DEV=$dev WC_CONTENT_TEST_MODE="$mode" \
		WC_TEST_RESOLUTION="$RESOLUTION" WC_CONTENT_SHOTS="$SHOTS" \
		timeout "$TIMEOUT" "$GODOT" --path . -w --resolution "$RESOLUTION" \
		res://Test/content/ContentTestRunner.tscn > "$log" 2>&1 )
	local results="$USER_DIR/content_test_results/$mode.log"
	local errors
	errors=$(grep -ac "SCRIPT ERROR\|Parse Error" "$log")
	grep -a "^FAIL" "$results" 2>/dev/null
	local summary
	summary=$(grep -a "^finished:" "$results" 2>/dev/null)
	echo "   ${summary:-did not finish (see $log)}, script errors: $errors"
	[ -n "$summary" ] && ! grep -aq "^FAIL" "$results" && [ "$errors" = 0 ]
}

status=0
modes=("$@")
[ ${#modes[@]} -eq 0 ] && modes=(unit)
for m in "${modes[@]}"; do
	case "$m" in
		all) for a in unit team deck collection; do run_mode "$a" || status=1; done ;;
		unit|team|deck|collection|settings|settings_restart|ingame|deck_return|shots_player|shots_dev|shots_ingame|shots_cards|shots_interrupt|shots_defender|shots_payment) run_mode "$m" || status=1 ;;
		*) echo "unknown mode $m"; status=2 ;;
	esac
done
exit $status
