set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); suite=tests/integration/test_narrative_pause_frontier.gd
git diff --quiet HEAD -- "$suite"
mkdir -p "$p/checks"
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$p/checks/display" >"$p/checks/xvfb.log" 2>&1 & pid=$!
trap 'git restore --worktree -- "$suite"; git switch "$orig"; kill "$pid" || true' EXIT
for i in {1..50}; do test ! -s "$p/checks/display" || break; sleep .1; done
export DISPLAY=":$(cat "$p/checks/display")" LIBGL_ALWAYS_SOFTWARE=1
for label in parent search; do
 rev=a1199ce8; [[ $label != search ]] || rev=$(cat "$p/sha")
 git switch --detach "$rev"; cat "$p/recovery-test.gdpart" >>"$suite"
 for entry in 'test_narrative_pause_frontier:caption_lookup_skips' 'test_narrative_pause_frontier:later_same_viewport' 'test_narrative_pause_frontier:witnessed_recovery_refuses' 'test_scene_pause_load:' 'test_scene_pause_quick_load:'; do
  name=${entry%:*}; filter=${entry#*:}; more=(); if [[ -n $filter ]]; then more+=("-gunit_test_name=$filter"); fi
  export XDG_DATA_HOME=$(mktemp -d "$p/checks/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/capsearch-XXXX")
  log="$p/checks/$label-$name-$filter.log"
  if ! timeout 100 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://tests/integration/$name.gd" "${more[@]}" -gexit -glog=1 >"$log" 2>&1; then echo "Check status in $log"; fi
 done
 git restore --worktree -- "$suite"
done
