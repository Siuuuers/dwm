set -eu
cd "$(dirname "$0")"
desk=$PWD
cd "$HISTORY_GAME"
panel=scripts/ui/witnessed/WitnessedHistory.gd
schema=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
git diff --quiet HEAD -- "$panel" "${schema[@]}"
trap 'git restore --worktree --source=HEAD -- "$panel" "${schema[@]}"' EXIT
git restore --worktree --source=bc717c7 -- "${schema[@]}"
if [ "$1" = profile ]; then
 python "$desk/probe.py" "$panel"
 for n in 1 2 3; do
  for lang in en dual; do
   HISTORY_LANGUAGE=$lang bash "$desk/run.sh" 7 "$desk/profile-$lang-$n.log"
  done
 done
else
 for n in 1 2 3 4 5 6; do
  order="joint experiment"; if [ $((n%2)) = 0 ]; then order="experiment joint"; fi
  for v in $order; do
   git restore --source=366cd21 --worktree -- "$panel"
   if [ "$v" = experiment ]; then python "$desk/change.py" "$panel"; fi
   for lang in en dual; do
    HISTORY_LANGUAGE=$lang bash "$desk/run.sh" 7 "$desk/$v-$lang-$n.log"
   done
  done
 done
fi
