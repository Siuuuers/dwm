set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); suite=tests/scene/test_scene_challenge_panel.gd
git diff --quiet HEAD -- "$suite"; trap 'git restore --worktree -- "$suite"; git switch "$orig"' EXIT
for i in 1 2 3 4; do
 order='base candidate'; ((i%2)) || order='candidate base'
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"
  cat "$s/checks/benchmark.gdpart" >>"$suite"
  export XDG_DATA_HOME=$(mktemp -d "$s/checks/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/computer-XXXX")
  log="$s/checks/$v-$i.log"; filter=(); [[ $i == 1 ]] || filter=(-gunit_test_name=time_refresh_of_live_challenge)
  timeout 70 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://$suite" "${filter[@]}" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed!' "$log"
  git restore --worktree -- "$suite"
 done
done
