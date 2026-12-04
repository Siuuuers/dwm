set -eu
cd "$(dirname "$0")"
out=$PWD
cd "$HISTORY_GAME"
panel=scripts/ui/witnessed/WitnessedHistory.gd
schema=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd)
git diff --quiet HEAD -- "$panel" "${schema[@]}"
trap 'git restore --worktree --source=HEAD -- "$panel" "${schema[@]}"' EXIT
git restore --worktree --source=bc717c7 -- "${schema[@]}"
python "$out/probe.py" "$panel"
for pair in 1 2 3; do
 for lang in en dual; do
  HISTORY_LANGUAGE=$lang bash "$out/../run.sh" 7 "$out/$lang-$pair.log"
 done
done
