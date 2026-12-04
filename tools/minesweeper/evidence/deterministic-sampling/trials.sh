set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/opening-XXXX")
for spec in base-1 parent-1 trial-1 trial-2 parent-2 base-2 parent-3 base-3 trial-3; do
 case "$spec" in base-*) ref=86604a57;;parent-*) ref=6cbccdfb;;trial-*) ref=$(cat "$w/trial.sha");;esac
 git switch -q --detach "$ref"
 timeout 200 "$GODOT_BIN" --headless --audio-driver Dummy --path "$PWD" -s "$w/public.gd" >"$w/$spec.log" 2>&1
 test "$(rg -c '^PUBLIC_TIME ' "$w/$spec.log")" = 6
done
for version in base trial; do
 ref=86604a57;[[ "$version" = trial ]] && ref=$(cat "$w/trial.sha")
 git switch -q --detach "$ref"
 timeout 240 "$GODOT_BIN" --headless --audio-driver Dummy --path "$PWD" -s "$w/parity.gd" > "$w/$version-parity.log" 2>&1
 test "$(rg -c '^PROOF ' "$w/$version-parity.log")" = 22
done
diff <(rg '^PROOF ' "$w/base-parity.log") <(rg '^PROOF ' "$w/trial-parity.log")
for suite in test_minesweeper_no_guess_verifier test_minesweeper_generator_kernel test_minesweeper_board_generator;do
 timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/unit/$suite.gd" -gexit -glog=1 >"$w/$suite.log" 2>&1
 rg -q 'All tests passed' "$w/$suite.log"
done
