set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$s/terminal/display" >"$s/terminal/xvfb.log" 2>&1 & pid=$!
trap 'git switch "$orig"; kill "$pid" || true' EXIT
for i in {1..70}; do [[ ! -s "$s/terminal/display" ]] || break; sleep .1; done
export DISPLAY=":$(cat "$s/terminal/display")" LIBGL_ALWAYS_SOFTWARE=1
for v in candidate; do
 rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
 git switch --detach "$rev"
 export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/livecomputer-XXXX") XDG_DATA_HOME=$(mktemp -d "$s/terminal/data-XXXX")
 for phase in create load; do
  log="$s/terminal/$v-$phase.log"
  timeout 180 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://tests/integration/test_scene_completion_$phase.gd" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed!' "$log"
  cp ".godot/ci/scene-completion-$phase-proof.json" "$s/terminal/$v-$phase.json"
 done
done
