#!/usr/bin/env bash
#
# Progression system tests (unlocks, records, challenges, rewards, progress.json).
#
# usage: Test/progression/run_progression_tests.sh [unit|suite|rhino|klaw|menu|all]...
#        (default: unit)
#
# Environment:
#   GODOT             the Godot 3.5.x binary (default: godot). The editor binary
#                     is needed for the developer tool tests.
#   WC_TEST_PROFILE   the isolated user data folder (default: $TMPDIR or /tmp,
#                     wc_progression_tests). Kept between runs (card cache); its
#                     settings / progress files are reset before each run.
#   WC_TEST_TIMEOUT   seconds per run (default 600)
#
# The tests never use the player's own user data: Godot is started with the
# user data folder moved (APPDATA / XDG_DATA_HOME) into the test profile, and
# the test scene refuses to run without the marker file written here.
# Results: <profile>/.../WC/progression_test_results/<mode>[_<scenario>].log
#
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "$HERE/../.." && pwd)"
GODOT="${GODOT:-godot}"
PROFILE="${WC_TEST_PROFILE:-${TMPDIR:-/tmp}/wc_progression_tests}"
TIMEOUT="${WC_TEST_TIMEOUT:-600}"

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
else
	REAL_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}"
	PROFILE_NATIVE="$PROFILE"
	USER_DIR="$PROFILE/godot/app_userdata/WC"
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
	local mode=$1 scenario=${2:-}
	local name=$mode${scenario:+_$scenario}
	mkdir -p "$USER_DIR"
	# a fresh progress for each run (test profile only)
	rm -rf "$USER_DIR"/progress.json* "$USER_DIR"/settings.pre_progress_v1.json "$USER_DIR"/settings.json \
		"$USER_DIR"/progression_test_tmp "$USER_DIR"/Test "$USER_DIR"/Saves/progression_test_save.json \
		"$USER_DIR/progression_test_results/$name.log"
	cp "$HERE/fixtures/legacy_settings.json" "$USER_DIR/settings.json"
	echo "isolated progression test profile" > "$USER_DIR/wc_progression_test_profile.txt"
	mkdir -p "$USER_DIR/progression_test_results"
	local log="$USER_DIR/progression_test_results/$name.godot.log"
	echo "== $mode${scenario:+ ($scenario)}"
	( cd "$PROJECT" && APPDATA="$PROFILE_NATIVE" XDG_DATA_HOME="$PROFILE_NATIVE" \
		WC_PROGRESSION_TEST=1 WC_PROGRESSION_DEV=1 WC_PROGRESSION_TEST_MODE="$mode" \
		WC_PROGRESSION_TEST_SCENARIO="$scenario" \
		timeout "$TIMEOUT" "$GODOT" --path . -w --resolution 1600x900 \
		res://Test/progression/ProgressionTestRunner.tscn > "$log" 2>&1 )
	local results="$USER_DIR/progression_test_results/$name.log"
	local errors
	errors=$(grep -ac "SCRIPT ERROR\|Parse Error" "$log")
	grep -a "^FAIL" "$results" 2>/dev/null
	local summary
	summary=$(grep -a "^finished:" "$results" 2>/dev/null)
	echo "   ${summary:-did not finish (see $log)}, script errors: $errors"
	[ -n "$summary" ] && ! grep -aq "^FAIL" "$results"
}

status=0
modes=("$@")
[ ${#modes[@]} -eq 0 ] && modes=(unit)
for m in "${modes[@]}"; do
	case "$m" in
		all) for a in unit suite; do run_mode "$a" || status=1; done
			run_mode realgame rhino || status=1
			run_mode realgame klaw || status=1
			run_mode menu || status=1 ;;
		rhino|klaw) run_mode realgame "$m" || status=1 ;;
		unit|suite|menu) run_mode "$m" || status=1 ;;
		*) echo "unknown mode $m"; status=2 ;;
	esac
done
exit $status
