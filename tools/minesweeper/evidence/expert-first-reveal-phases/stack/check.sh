set -eu
w=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD)
: > "$w/number"
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/number" >"$w/xvfb.log" 2>&1 & pid=$!
trap 'git switch -q "$orig"; kill "$pid" || true' EXIT
while [[ ! -s "$w/number" ]]; do sleep .1; done
export DISPLAY=":$(cat "$w/number")" LIBGL_ALWAYS_SOFTWARE=1
for spec in trial; do
  ref=86604a57
  if [[ "$spec" == trial ]];then ref=$(cat "$w/trial.sha");fi
  git switch -q --detach "$ref"
  export XDG_DATA_HOME=$(mktemp -d "$w/reg-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/reg-XXXX")
  "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/test_minesweeper_cell.gd -gtest=res://tests/unit/test_deterministic_rng32.gd -gtest=res://tests/unit/test_minesweeper_panel.gd -gtest=res://tests/unit/test_desktop_board_state.gd -gtest=res://tests/unit/test_minesweeper_presentation_port.gd -gtest=res://tests/unit/test_minesweeper_round_coordinator.gd -gexit -glog=1 >"$w/check-$spec.log" 2>&1
  rg -q 'All tests passed' "$w/check-$spec.log"
done
