set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
mkdir -p "$w/tier-saves";probe=$(mktemp --suffix=.gd "$PWD/tests/integration/bench_reveal_XXXX")
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/tier-saves/display" >"$w/tier-saves/xvfb.log" 2>&1 & pid=$!
trap 'rm -f "$probe" "$probe.uid"; git switch -q "$orig";kill "$pid" || true' EXIT
while [[ ! -s "$w/tier-saves/display" ]];do sleep .1;done
export DISPLAY=":$(cat "$w/tier-saves/display")" LIBGL_ALWAYS_SOFTWARE=1
cp "$w/tiers/save-state.gd" "$probe"
for spec in base-intermediate trial-intermediate trial-expert base-expert; do
 export BOARD_TIER=${spec#*-}
 export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/rng-XXXX")
 for step in create load;do
  ref=86604a57;testfile="tests/integration/${probe##*/}"
  if [[ "$step" == create && "$spec" == trial-* || "$step" == load && "$spec" == base-* ]];then ref=$(cat "$w/trial.sha");fi
  export BOARD_STEP="$step"
  git switch -q --detach "$ref"
  log="$w/tier-saves/$spec-$step.log"
  timeout 180 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$testfile" -gunit_test_name=cross_version_flagged_board -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed' "$log"
 done
done
