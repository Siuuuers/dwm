set -eu
w=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD)
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/number" >"$w/xvfb.log" 2>&1 & pid=$!
trap 'git switch -q "$orig"; kill "$pid" || true' EXIT
while [[ ! -s "$w/number" ]]; do sleep .1; done
export DISPLAY=":$(cat "$w/number")" LIBGL_ALWAYS_SOFTWARE=1
for spec in unfixed combined; do
  ref=$(cat "$w/$spec.sha")
  git switch -q --detach "$ref"
  export XDG_DATA_HOME=$(mktemp -d "$w/reg-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/reg-XXXX")
  status=0; "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/test_minesweeper_panel.gd -gtest=res://tests/unit/test_minesweeper_register.gd -gexit -glog=1 >"$w/check-$spec.log" 2>&1 || status=$?
  if [[ "$spec" == unfixed ]];then test "$status" != 0;rg -q "Failing Tests" "$w/check-$spec.log"; else test "$status" = 0;rg -q "All tests passed" "$w/check-$spec.log";fi
done
