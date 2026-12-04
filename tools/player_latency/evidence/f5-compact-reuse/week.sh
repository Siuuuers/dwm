set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";initial=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$initial"' EXIT
git switch --quiet --detach "$(cat "$s/candidate.sha")"
export XDG_DATA_HOME=$(mktemp -d "$s/journey-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/compactweek-XXXX") DWM_BENCHMARK_REVISION=$(git rev-parse HEAD)
timeout 220 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/manual/benchmark_player_latency.gd -gunit_test_name=test_player_latency -gexit -glog=1 >"$s/journey.log" 2>&1
rg -q 'All tests passed!' "$s/journey.log"
