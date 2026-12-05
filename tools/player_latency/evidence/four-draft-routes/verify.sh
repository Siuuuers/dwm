set -eu
r=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
mapfile -t revisions < "$r/revisions"
for route in fresh restored;do
 day=1
 [[ $route != restored ]] || day=7
 while read -r trial; do
  case "$trial" in base-*) sha=${revisions[0]};; three-*) sha=${revisions[1]};; four-*) sha=${revisions[2]};; esac
  git switch -q --detach "$sha"
  bash "$r/$route/run.sh" "$day" "$r/$route/linux/$trial.log"
  grep -q '^OUTCOME ' "$r/$route/linux/$trial.log"
 done < "$r/order.txt"
done
