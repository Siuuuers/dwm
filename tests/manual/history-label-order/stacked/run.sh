set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
panel=scripts/ui/witnessed/WitnessedHistory.gd
git diff --quiet HEAD
test "$(git rev-parse HEAD)" = "$(cat "$out/../pr-sha")"
trap 'git restore --source=HEAD --worktree -- "$panel"' EXIT
XDG_DATA_HOME="$(mktemp -d)" timeout 90 "$GODOT_BIN" --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig= "-gpre_run_script=$out/../checks/runtime-hook.gd" -gtest=res://tests/unit/test_witnessed_reading_rail.gd -gtest=res://tests/unit/test_scene_day_history_session.gd -gexit -glog=1 >"$out/focused.log" 2>&1
for n in 1 2 3 4 5 6; do
 order='joint experiment'; if [ $((n%2)) = 0 ]; then order='experiment joint'; fi
 for v in $order; do
  rev=366cd21; if [ "$v" = experiment ]; then rev=HEAD; fi
  git restore --source="$rev" --worktree -- "$panel"
  for lang in en dual; do
   HISTORY_LANGUAGE=$lang bash "$out/../run.sh" 7 "$out/$v-$lang-$n.log"
  done
 done
done
