set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
narrative=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
panel=scripts/ui/witnessed/WitnessedHistory.gd
paths=( "${narrative[@]}" "$panel" )
git diff --quiet HEAD -- "${paths[@]}"
trap 'git restore --source=HEAD --worktree -- "${paths[@]}"' EXIT
git restore --source=bc717c7 --worktree -- "${narrative[@]}"
for pair in 1 2 3 4 5; do
 order='joint experiment'; if [ $((pair%2)) = 0 ]; then order='experiment joint'; fi
 for v in $order; do
  git restore --source=366cd21 --worktree -- "$panel"
  if [ "$v" = experiment ]; then python "$out/change.py" "$panel"; fi
  HISTORY_LANGUAGE=dual bash "$out/../run.sh" 7 "$out/$v-$pair.log"
 done
done
