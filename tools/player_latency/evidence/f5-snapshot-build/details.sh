set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
initial=$(git symbolic-ref --short HEAD)
trap 'git switch --quiet "$initial"' EXIT
for variant in base trial;do
  git switch --quiet --detach "$(cat "$s/$variant-trace.sha")"
  for day in 1 7;do DWM_RECEIPT="$s/detail/$variant-$day" bash "$s/detail/run.sh" "$day" "$s/detail/$variant-$day.log";done
  ref=86604a57; [[ "$variant" == trial ]] && ref=$(cat "$s/candidate.sha")
  git switch --quiet --detach "$ref";export XDG_DATA_HOME=$(mktemp -d "$s/test-profile-XXXX")
  timeout 75 "$GODOT_BIN" --headless --audio-driver Dummy --path "$HISTORY_GAME" -s "$s/primitive.gd" >"$s/$variant-cases.log" 2>&1
done
export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/build-save-XXXX")
for suite in tests/unit/test_save_document_schema tests/unit/test_production_pause_controller tests/integration/test_scene_pause_quick_load;do
 log="$s/${suite##*/}.log"
 timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$suite.gd" -gexit -glog=1 >"$log" 2>&1 || true
 rg 'Passing Tests|Failing Tests|Asserts +[0-9]+|All tests passed' "$log"|tail -4 || true
done
