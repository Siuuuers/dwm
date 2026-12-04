set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
schema=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
git diff --quiet HEAD -- "${schema[@]}" scripts/ui/witnessed/WitnessedHistory.gd
trap 'git restore --source=HEAD --worktree -- "${schema[@]}"' EXIT
git restore --source=bc717c7 --worktree -- "${schema[@]}"
for i in 1 2 3 4 5 6; do
 order="a b"; if [ $((i%2)) = 0 ]; then order="b a"; fi
 for v in $order; do
  for lang in en dual; do
   HISTORY_LANGUAGE=$lang bash "$out/../run.sh" 7 "$out/$v-$lang-$i.log"
  done
 done
done
