set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
git switch --quiet --detach "$(cat "$s/candidate.sha")"
trap 'git switch --quiet perf/backup-mode-details' EXIT
export XDG_DATA_HOME=$(mktemp -d "$s/test-data-XXXX")
export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/quick-poll-XXXX")
for suite in tests/unit/test_production_pause_controller tests/integration/test_scene_pause_quick_load tests/integration/test_narrative_pause_frontier; do
 log="$s/${suite##*/}.log"
 timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$log" 2>&1 || true
 rg 'Passing Tests|Failing Tests|Asserts +[0-9]+|All tests passed' "$log" |tail -5 || true
done
