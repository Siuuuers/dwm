set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); helper=tests/integration/scene_computer_child.gd
git diff --quiet HEAD -- "$helper"
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$s/cross/display" >"$s/cross/xvfb.log" 2>&1 & pid=$!
trap 'git restore --worktree -- "$helper"; git switch "$orig"; kill "$pid" || true' EXIT
for i in {1..70}; do [[ ! -s "$s/cross/display" ]] || break; sleep .1; done
export DISPLAY=":$(cat "$s/cross/display")" LIBGL_ALWAYS_SOFTWARE=1
run_suite() {
 local phase=$1 label=$2
 export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/livecross-XXXX")
 local log="$s/cross/$label.log"
 timeout 100 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://tests/integration/test_scene_computer_$phase.gd" -gexit -glog=1 >"$log" 2>&1
 rg -q 'All tests passed!' "$log"
 cp ".godot/ci/computer-$phase-proof.json" "$s/cross/$label.json"
}
git switch --detach 86604a57
export XDG_DATA_HOME=$(mktemp -d "$s/cross/creator-XXXX"); seed=$XDG_DATA_HOME
run_suite create seed
for v in base candidate; do
 rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
 git switch --detach "$rev"; python "$s/cross/probe.py"
 export XDG_DATA_HOME=$(mktemp -d "$s/cross/data-XXXX"); cp -a "$seed/." "$XDG_DATA_HOME/"
 run_suite load "$v"
 git restore --worktree -- "$helper"
done
