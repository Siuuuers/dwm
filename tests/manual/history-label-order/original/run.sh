set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
schema=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
panel=scripts/ui/witnessed/WitnessedHistory.gd
paths=( "${schema[@]}" "$panel" )
git diff --quiet HEAD -- "${paths[@]}"
trap 'git restore --source=HEAD --worktree -- "${paths[@]}"' EXIT
orders=('base joint draft' 'joint draft base' 'draft base joint' 'draft joint base' 'joint base draft' 'base draft joint')
for i in "${!orders[@]}"; do
 for v in ${orders[i]}; do
  if [ "$v" = base ]; then git restore --source=86604a57 --worktree -- "${paths[@]}"; else
   git restore --source=bc717c7 --worktree -- "${schema[@]}"
   git restore --source=366cd21 --worktree -- "$panel"
   if [ "$v" = draft ]; then python "$out/../change.py" "$panel"; fi
  fi
  for lang in en dual; do
   HISTORY_LANGUAGE=$lang bash "$out/../run.sh" 7 "$out/$v-$lang-$((i+1)).log"
  done
 done
done
