set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";initial=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$initial"' EXIT
git switch --quiet --detach "$(cat "$s/parenttrace.sha")";for day in 1 7;do DWM_RECEIPT="$s/parent/day-$day" bash "$s/parent/run.sh" "$day" "$s/parent/day-$day.log";done
for spec in base-1 trial-1 trial-2 base-2;do
 ref=2a2141fc;[[ "$spec" == trial-* ]] && ref=$(cat "$s/candidate.sha");git switch --quiet --detach "$ref";bash "$s/validity/run.sh" 7 "$s/validity/$spec.log"
done
git switch --quiet --detach "$(cat "$s/candidate.sha")"
export XDG_DATA_HOME=$(mktemp -d "$s/gut-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/expanded-XXXX")
for suite in tests/unit/test_scene_save_schema tests/unit/test_scene_initial_frozen tests/unit/test_scene_terminal_snapshot tests/unit/test_scene_content_recovery tests/integration/test_scene_day_reading tests/integration/test_scene_saved_event_anchor tests/integration/test_scene_pause_quick_load;do
 log="$s/${suite##*/}.log";timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$log" 2>&1 || true;rg 'Passing Tests|Failing Tests|Asserts +[0-9]+|All tests passed' "$log"|tail -4 || true
done
