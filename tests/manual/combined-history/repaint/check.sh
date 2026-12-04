set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
panel=scripts/ui/witnessed/WitnessedHistory.gd
testfile=tests/unit/test_witnessed_reading_rail.gd
narrative=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd tests/unit/test_scene_reading_history.gd)
paths=( "${narrative[@]}" "$panel" "$testfile" )
git diff --quiet HEAD -- "${paths[@]}"
trap 'git restore --source=HEAD --worktree -- "${paths[@]}"' EXIT
git restore --source=bc717c7 --worktree -- "${narrative[@]}"
cat "$out/extra-test.gd.txt" >>"$testfile"
for v in joint experiment; do
 if [ "$v" = experiment ]; then python "$out/change.py" "$panel"; fi
 XDG_DATA_HOME="$(mktemp -d)" timeout 90 "$GODOT_BIN" --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig= "-gpre_run_script=$HOOK" -gtest=res://tests/unit/test_scene_reading_history.gd -gtest=res://tests/unit/test_witnessed_reading_rail.gd -gtest=res://tests/unit/test_scene_day_history_session.gd -gexit -glog=1 >"$out/test-$v.log" 2>&1
done
git diff -- "$panel" >"$out/repaint.patch"
