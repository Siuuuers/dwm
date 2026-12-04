set -eu
cd "$(dirname "$0")/.."
desk=$PWD
cd "$HISTORY_GAME"
narrative=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
panel=scripts/ui/witnessed/WitnessedHistory.gd
layer=scripts/ui/witnessed/WitnessedCaptionLayer.gd
paths=( "${narrative[@]}" "$panel" "$layer" scripts/application/lifecycle/ProductionPauseController.gd )
git diff --quiet HEAD -- "${paths[@]}"
trap 'git restore --source=HEAD --worktree -- "${paths[@]}"' EXIT
python "$desk/phases/instrument.py" "$PWD"
for pair in 1 2 3; do
 order='base reuse'
 if [ "$pair" = 2 ]; then order='reuse base'; fi
 for v in $order; do
  if [ "$v" = base ]; then git restore --source=86604a57 --worktree -- "${narrative[@]}" "$panel"; else
   git restore --source=bc717c7 --worktree -- "${narrative[@]}"
   git restore --source=366cd21 --worktree -- "$panel"
  fi
  HISTORY_LANGUAGE=dual bash "$desk/run.sh" 7 "$desk/phases/$v-$pair.log"
 done
done
