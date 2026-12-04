set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD)
probe=$(mktemp --suffix=.gd "$PWD/tests/unit/bench_panel_cold_XXXX")
trap 'rm -f "$probe" "$probe.uid";git switch -q "$orig"' EXIT
git switch -q --detach "$(cat "$w/combined.sha")"
cp "$w/cold.gd" "$probe"
export XDG_DATA_HOME=$(mktemp -d "$w/cold-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/cold-XXXX")
"$GODOT_BIN" --headless -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/unit/${probe##*/}" -gexit -glog=1 >"$w/cold.log" 2>&1
rg 'ACCEPTED_COMPARISONS|All tests passed' "$w/cold.log"
