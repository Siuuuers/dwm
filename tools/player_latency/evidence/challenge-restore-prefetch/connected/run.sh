set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$s/connected/display" >"$s/connected/xvfb.log" 2>&1 & pid=$!
trap 'git switch "$orig"; kill "$pid" || true' EXIT
for i in {1..70}; do [[ ! -s "$s/connected/display" ]] || break; sleep .1; done
export DISPLAY=":$(cat "$s/connected/display")" LIBGL_ALWAYS_SOFTWARE=1
for v in base candidate; do
 rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
 git switch --detach "$rev"
 export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/livecomputer-XXXX") XDG_DATA_HOME=$(mktemp -d "$s/connected/data-XXXX")
 for phase in create load; do
  log="$s/connected/$v-$phase.log"
  timeout 120 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://tests/integration/test_scene_computer_$phase.gd" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed!' "$log"
  cp ".godot/ci/computer-$phase-proof.json" "$s/connected/$v-$phase.json"
 done
done
