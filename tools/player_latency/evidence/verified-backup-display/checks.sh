set -eu
d=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
orig=$(git symbolic-ref --short HEAD)
trap 'git switch --quiet "$orig"' EXIT
for v in baseline trial; do
 ref=55a9f9a8; [[ "$v" = trial ]] && ref=$(cat "$d/trial.sha")
 git switch --quiet --detach "$ref"
 SLOT_COUNT=7 bash "$d/verify/run.sh" 7 "$d/verify/$v.log"
done
export XDG_DATA_HOME=$(mktemp -d "$d/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/written-XXXX")
for suite in unit/test_save_manager_parse_cache unit/test_backup_presentation unit/test_backup_quick_actions integration/test_scene_backup_inspection integration/test_scene_pause_quick_load;do
 log="$d/${suite##*/}.log"
 timeout 120 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/$suite.gd" -gexit -glog=1 >"$log" 2>&1
 rg -q 'All tests passed' "$log"
done
