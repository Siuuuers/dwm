set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";initial=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$initial"' EXIT
for spec in base-1 trial-1 trial-2 base-2;do
 ref=2a2141fcc5af6e7421c307cbc3042af664ec4436;[[ "$spec" == trial-* ]] && ref=$(cat "$s/candidate.sha");git switch --quiet --detach "$ref";XDG_DATA_HOME=$(mktemp -d "$s/probe-XXXX") DWM_RECEIPT_INPUT="$s/day-7-0.json" timeout 60 "$GODOT_BIN" --headless --path "$HISTORY_GAME" -s "$s/checkpoints.gd" >"$s/$spec-checkpoints.log" 2>&1
done
git switch --quiet --detach "$(cat "$s/candidate.sha")"
export XDG_DATA_HOME=$(mktemp -d "$s/test-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/construct-XXXX")
for suite in tests/unit/test_save_document_schema tests/unit/test_scene_compiler_cache tests/integration/test_scene_day_reading tests/integration/test_scene_pause_quick_load;do
 log="$s/${suite##*/}.log";timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$log" 2>&1 || true; rg 'Passing Tests|Failing Tests|Asserts +[0-9]+|All tests passed' "$log"|tail -4 || true
done
