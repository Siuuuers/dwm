set -eu
cd "$(dirname "$0")"
desk=$PWD
cd "$HISTORY_GAME"
panel=scripts/ui/witnessed/WitnessedHistory.gd
schema=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd tests/unit/test_scene_reading_history.gd)
git diff --quiet HEAD -- "$panel" "${schema[@]}"
trap 'git restore --worktree --source=HEAD -- "$panel" "${schema[@]}"' EXIT
git restore --worktree --source=bc717c7 -- "${schema[@]}"
for v in joint experiment; do
 if [ "$v" = experiment ]; then python "$desk/change.py" "$panel"; fi
 XDG_DATA_HOME="$(mktemp -d)" timeout 90 "$GODOT_BIN" --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig= "-gpre_run_script=$HOOK" -gtest=res://tests/unit/test_scene_reading_history.gd -gtest=res://tests/unit/test_witnessed_reading_rail.gd -gtest=res://tests/unit/test_scene_day_history_session.gd -gexit -glog=1 >"$desk/test-$v.log" 2>&1
done
git diff -- "$panel" >"$desk/experiment.patch"
