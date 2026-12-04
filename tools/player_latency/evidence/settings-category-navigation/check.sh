set -eu
w=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD)
: > "$w/number"
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/number" >"$w/xvfb.log" 2>&1 & pid=$!
trap 'git switch -q "$orig"; kill "$pid" || true' EXIT
while [[ ! -s "$w/number" ]]; do sleep .1; done
export DISPLAY=":$(cat "$w/number")" LIBGL_ALWAYS_SOFTWARE=1
for spec in base trial; do
  ref=86604a57
  if [[ "$spec" == trial ]];then ref=$(cat "$w/rail.sha");fi
  git switch -q --detach "$ref"
  export XDG_DATA_HOME=$(mktemp -d "$w/reg-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/reg-XXXX")
  "$GODOT_BIN" --headless --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/scene/test_settings_folio.gd -gtest=res://tests/scene/test_settings_palettes.gd -gtest=res://tests/scene/test_settings_localization_scene.gd -gtest=res://tests/scene/test_settings_host_geometry.gd -gtest=res://tests/unit/test_settings_panel_resize.gd -gtest=res://tests/integration/test_settings_shared_hosts.gd -gexit -glog=1 >"$w/check-$spec.log" 2>&1
  rg -q 'All tests passed' "$w/check-$spec.log"
done
