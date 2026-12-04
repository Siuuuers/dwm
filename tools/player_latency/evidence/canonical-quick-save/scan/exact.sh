set -eu
w=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
for spec in baseline-1 trial-1 trial-2 baseline-2 baseline-3 trial-3; do
 ref=86604a57; [[ "$spec" = trial-* ]] && ref=$(cat "$w/final.sha")
 git switch -q --detach "$ref"
 SLOT_COUNT=7 bash "$w/exact/run.sh" 7 "$w/exact/$spec.log"
 SLOT_COUNT=7 bash "$w/condition/run.sh" 7 "$w/condition/$spec.log"
done
git switch -q --detach "$(cat "$w/final.sha")"
export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/writer-XXXX")
for suite in test_canonical_writer_compatibility test_strict_json test_scene_event_contract test_backup_quick_actions test_checkpoint_journal test_save_document_schema test_minesweeper_board_generator;do
 log="$w/$suite.log";timeout 120 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/unit/$suite.gd" -gexit -glog=1 >"$log" 2>&1;rg -q 'All tests passed' "$log"
done
