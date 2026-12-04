set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
probe=$(mktemp --suffix=.gd "$PWD/tests/unit/bench_atomic_XXXX"); cp "$w/micro/benchmark.gd" "$probe"
trap 'rm -f "$probe" "$probe.uid";git switch -q "$orig"' EXIT
for spec in base-1 trial-1 trial-2 base-2 base-3 trial-3 trial-4 base-4; do
 ref=86604a57; [[ "$spec" != trial-* ]] || ref=$(cat "$w/trial.sha")
 git switch -q --detach "$ref"
 export XDG_DATA_HOME=$(mktemp -d "$w/micro-data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/atomic-XXXX")
 "$GODOT_BIN" --headless -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/unit/${probe##*/}" -gunit_test_name=timed_board_moves -gexit -glog=1 >"$w/micro/$spec.log" 2>&1
 rg -q 'All tests passed' "$w/micro/$spec.log"; test "$(rg -c '^MOVES ' "$w/micro/$spec.log")" = 6
done
