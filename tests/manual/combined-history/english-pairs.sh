set -eu
cd "$(dirname "$0")"
dest=$PWD/english
runner=$PWD/run.sh
cd "${HISTORY_GAME:?}"
base=86604a57b7b52f82a42046539766ea36ff4fe3f6
project=bc717c770abe963f06b114f3e1c23c7e1c6853ef
rows=366cd218cf402d4e9f7979d18ccbfc137e1c1550
test "$(git rev-parse HEAD)" = "$rows"
paths=(scripts/narrative/SceneReadingHistory.gd scripts/narrative/SoloReadingSession.gd scripts/ui/witnessed/WitnessedHistory.gd)
git diff --quiet HEAD -- "${paths[@]}"
trap 'git restore --source=HEAD --worktree -- "${paths[@]}"' EXIT
for pair in 1 2 3 4 5 6 7 8; do
 order="base reuse"; if [ $((pair%2)) = 0 ]; then order="reuse base"; fi
 for v in $order; do
  if [ "$v" = base ]; then git restore --source="$base" --worktree -- "${paths[@]}"; else
   git restore --source="$project" --worktree -- "${paths[@]:0:2}"
   git restore --source="$rows" --worktree -- "${paths[2]}"
  fi
  for route in day7; do
   day=7; lang=en
   if [ "$route" = day1 ]; then day=1; fi
   if [ "$route" = dual ]; then lang=dual; fi
   HISTORY_LANGUAGE=$lang bash "$runner" "$day" "$dest/$v-$route-$pair.log"
  done
 done
done
python "$dest/report.py" "$dest" >"$dest/results.md"
