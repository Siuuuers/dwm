set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$orig"' EXIT
for v in parent trial;do git switch --quiet --detach "$(cat "$s/$v.sha")"
 for n in 1 4 7;do SLOT_COUNT=$n bash "$s/trace/run.sh" 7 "$s/trace/$v-$n.log";done
 SLOT_COUNT=7 bash "$s/revision/run.sh" 7 "$s/revision/$v.log"
done
export XDG_DATA_HOME=$(mktemp -d "$s/test-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/occupancy-XXXX")
for suite in tests/unit/test_save_manager_parse_cache tests/unit/test_checkpoint_journal tests/unit/test_backup_presentation tests/integration/test_scene_pause_quick_load;do log="$s/${suite##*/}.log";timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$log" 2>&1 || true;rg 'Passing Tests|Failing Tests|Asserts +[0-9]+|All tests passed' "$log"|tail -4 || true;done
